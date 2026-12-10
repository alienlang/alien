// [Alien pure view (rust) | 180 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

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

/// Zero-alloc spine walker for `xa-chk-int-syms-loop`, walking list tails in place and filtering heads by identity
/// and first byte before calling `string-downcase`.
// local
fn xa_chk_int_syms_spine(xs: Val, rem: Val, allow_stash: Val) -> Val {
    if pairp(xs) {
        let e = head(xs);
        let tl = tail(xs);
        if pairp(e) {
            xa_chk_int_syms_loop(cons(e, (if tl.is_none() { rem } else { cons(cons(0, tl), rem) })), allow_stash)
        } else if symbolp(e) {
            let sn = e.to_string();
            if al_truthy(&(xa_chk_bad_val_sym_p(sn))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", sn));
            } else {
                xa_chk_int_syms_spine(tl, rem, allow_stash)
            }
        } else {
            xa_chk_int_syms_spine(tl, rem, allow_stash)
        }
    } else if symbolp(xs) {
        let sn = xs.to_string();
        if al_truthy(&(xa_chk_bad_val_sym_p(sn))) {
            panic!("{}", concat("Forbidden internal compiler op in user code: ", sn));
        } else {
            xa_chk_int_syms_loop(rem, allow_stash)
        }
    } else {
        xa_chk_int_syms_loop(rem, allow_stash)
    }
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
        } else if al_eq(head(e), 0) {
            xa_chk_int_syms_spine(tail(e), rem, allow_stash)
        } else {
            let hd = head(e);
            let tl = tail(e);
            if (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit"))) {
                xa_chk_int_syms_loop(rem, allow_stash)
            } else if al_eq(hd, sym("quasiquote")) {
                if (pairp(tl) && tail(tl).is_none()) {
                    xa_chk_int_syms_loop(xa_chk_push_qq_unq_raw(vec![cons(head(tl), 0)], rem), allow_stash)
                } else {
                    xa_chk_int_syms_loop(rem, allow_stash)
                }
            } else if symbolp(hd) {
                let raw = hd.to_string();
                let n = raw.len();
                let c0 = (if (n > 0) { al_at(raw, 0) } else { 0 });
                if (((n >= 5) && (c0 == 95) && (al_at(raw, 1) == 95)) ||
                    (((n == 5) || (n == 10)) && ((c0 == 113) || (c0 == 81))) ||
                    ((n == 6) && ((c0 == 115) || (c0 == 83))) ||
                    ((n == 9) && ((c0 == 100) || (c0 == 68)))) {
                    let hn = string_downcase(raw);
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
                        xa_chk_int_syms_spine(xa_nt_decl_args(hn, tl), rem, allow_stash)
                    }
                } else {
                    xa_chk_int_syms_spine(tl, rem, allow_stash)
                }
            } else {
                xa_chk_int_syms_spine(e, rem, allow_stash)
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

/// True when raw AST worklist `stk` contains a vector object or `__xa_vec_lit` symbol (failing closed to sandbox
/// so quoted vector literals `'#(1 2)` compile as true vectors rather than lists).
// local
fn xa_fev_has_veclit_p(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if vecp(x) {
            true
        } else if symbolp(x) {
            if (string_downcase(x.to_string()) == "__xa_vec_lit") {
                true
            } else {
                xa_fev_has_veclit_p(rem)
            }
        } else if pairp(x) {
            xa_fev_has_veclit_p(cons(head(x), cons(tail(x), rem)))
        } else {
            xa_fev_has_veclit_p(rem)
        }
    }
}

/// Verify a quasiquote template is structurally valid (and contains no vector literals) before calling `xa-qq-expand-args`.
// local
fn xa_fev_qq_ok_p(stk: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let e = head(it);
        let d = tail(it);
        if vecp(e) {
            None
        } else if (!pairp(e)) {
            xa_fev_qq_ok_p(rem)
        } else {
            let hd = head(e);
            let tl = tail(e);
            if (symbolp(hd) && (string_downcase(hd.to_string()) == "__xa_vec_lit")) {
                None
            } else if (symbolp(hd) && (string_downcase(hd.to_string()) == "unquote")) {
                if (pairp(tl) && tail(tl).is_none()) {
                    if (d == 0) {
                        xa_fev_qq_ok_p(rem)
                    } else {
                        xa_fev_qq_ok_p(cons(cons(head(tl), al_wrap((d - 1))), rem))
                    }
                } else {
                    None
                }
            } else if (symbolp(hd) && (string_downcase(hd.to_string()) == "unquote-splicing")) {
                if (pairp(tl) && tail(tl).is_none() && (d > 0)) {
                    xa_fev_qq_ok_p(cons(cons(head(tl), al_wrap((d - 1))), rem))
                } else {
                    None
                }
            } else if (symbolp(hd) && (string_downcase(hd.to_string()) == "quasiquote")) {
                if (pairp(tl) && tail(tl).is_none()) {
                    xa_fev_qq_ok_p(cons(cons(head(tl), al_wrap((d + 1))), rem))
                } else {
                    None
                }
            } else if ((d == 0) &&
                pairp(hd) &&
                symbolp(head(hd)) &&
                (string_downcase(head(hd).to_string()) == "unquote-splicing")) {
                if (pairp(tail(hd)) && tail(tail(hd)).is_none()) {
                    xa_fev_qq_ok_p(cons(cons(tl, 0), rem))
                } else {
                    None
                }
            } else {
                xa_fev_qq_ok_p(cons(cons(hd, d), cons(cons(tl, d), rem)))
            }
        }
    }
}

/// Lower a `->>` pipeline `(x step1 ...)` into nested calls; returns `(t . lowered)` or `nil` on malformed step.
// local
fn xa_fev_thread_loop(cur: Val, steps: Val) -> Val {
    if steps.is_none() {
        cons(true, cur)
    } else {
        let st = head(steps);
        if (symbolp(st) && (!st.is_none()) && (!(al_eq(st, true)))) {
            xa_fev_thread_loop(vec![st, cur], tail(steps))
        } else if (pairp(st) && (xa_fev_plen(st, 0) >= 1)) {
            xa_fev_thread_loop(xa_append_fast(st, vec![cur]), tail(steps))
        } else {
            None
        }
    }
}

/// True when `hn` is a supported direct-host builtin and `argc` matches its exact arity.
// local
fn xa_fev_bi_arity_ok_p(hn: Val, argc: Val) -> Val {
    if al_truthy(&(xa_str_in(hn, "list", "append", "cat", "string-append"))) {
        true
    } else if al_truthy(&(xa_str_in(
        hn,
        "car",
        "cdr",
        "caar",
        "cadr",
        "cdar",
        "cddr",
        "reverse",
        "null",
        "not",
        "pairp",
        "symbolp",
        "stringp",
        "numberp",
        "f64p",
        "vecp",
        "str",
        "sym",
        "string-to-symbol",
        "string-downcase",
        "len",
        "length",
        "string-length",
        "format-sexp",
        "error",
        "__xam_spl",
        "xa-std-proper-list-p"
    ))) {
        (argc == 1)
    } else if al_truthy(&(xa_str_in(
        hn,
        "cons",
        "nth",
        "eq",
        "equal",
        "member",
        "assoc",
        "char-code-at",
        "at",
        "byte",
        "fx+",
        "fx-",
        "fx*",
        "fx/",
        "fxmod",
        "fx=",
        "fx<",
        "fx>",
        "fx<=",
        "fx>=",
        "+",
        "-",
        "*",
        "/",
        "mod",
        "=",
        "<",
        ">",
        "<=",
        ">=",
        "__xam_mg",
        "__xam_len",
        "__xam_drop"
    ))) {
        (argc == 2)
    } else if al_truthy(&(xa_str_in(hn, "sub", "substring", "string-find", "string-eq-at"))) {
        (argc == 3)
    } else {
        None
    }
}

/// True when every binding in a `let`/`let*` header is a plain `(sym init)` form (rejecting duplicate binders in `let`).
// local
fn xa_fev_let_bnds_ok_p(bs: Val, is_star: Val, seen: Val) -> Val {
    if bs.is_none() {
        true
    } else if (pairp(bs) &&
        pairp(head(bs)) &&
        (xa_fev_plen(head(bs), 0) == 2) &&
        symbolp(head(head(bs))) &&
        (!head(head(bs)).is_none()) &&
        (!(al_eq(head(head(bs)), true)))) {
        let bn = string_downcase(head(head(bs)).to_string());
        if (al_truthy(&(xa_chk_bad_bind_p(bn, None))) ||
            ((!al_truthy(&(is_star))) && seen.contains_key(bn))) {
            None
        } else {
            xa_fev_let_bnds_ok_p(tail(bs), is_star, (if al_truthy(&(is_star)) { seen } else { map_put(seen, bn, true) }))
        }
    } else {
        None
    }
}

/// Insert a list of lowercase variable names into lexical scope map `lex`, returning `nil` on duplicates.
// local
fn xa_fev_put_names(xs: Val, lex: Val) -> Val {
    if xs.is_none() {
        lex
    } else if lex.contains_key(head(xs)) {
        None
    } else {
        xa_fev_put_names(tail(xs), map_put(lex, head(xs), true))
    }
}

/// Record one atomic `case` datum key into `seen`, returning `nil` on duplicate or unsupported key so the sandbox handles it.
// local
fn xa_fev_case_add_atom(k: Val, seen: Val) -> Val {
    if (k.is_none() || pairp(k) || vecp(k)) {
        None
    } else if (symbolp(k) || numberp(k) || f64p(k) || stringp(k)) {
        let nk = (if symbolp(k) { string_to_symbol(string_downcase(k.to_string())) } else { k });
        if seen.contains_key(nk) {
            None
        } else {
            map_put(seen, nk, true)
        }
    } else {
        None
    }
}

/// Record a list of `case` datum keys into `seen`, returning updated `seen` or `nil` on duplicate/malformed key.
// local
fn xa_fev_case_add_list(ks: Val, seen: Val) -> Val {
    if ks.is_none() {
        seen
    } else if (!pairp(ks)) {
        None
    } else {
        let s1 = xa_fev_case_add_atom(head(ks), seen);
        if s1.is_none() {
            None
        } else {
            xa_fev_case_add_list(tail(ks), s1)
        }
    }
}

/// Validate one `case` clause key spec (atom, proper key list, or last-only `t`/`else`) and update duplicate-key set `seen`.
// local
fn xa_fev_case_key_add(k: Val, is_last: Val, seen: Val) -> Val {
    if k.is_none() {
        seen
    } else if (symbolp(k) && (al_eq(k, true) || (string_downcase(k.to_string()) == "else"))) {
        if al_truthy(&(is_last)) {
            seen
        } else {
            None
        }
    } else if pairp(k) {
        xa_fev_case_add_list(k, seen)
    } else {
        xa_fev_case_add_atom(k, seen)
    }
}

/// Pre-pass one expression for the direct host macro evaluator, lowering `quasiquote` and `->>`, checking static lexical
/// bindings, shadowed builtin/helper call heads, duplicate `let`/`case` keys, and exact call arities; returns `(t . expr)` or `nil`.
// local
fn xa_fev_prep_ev(e: Val, lex: Val, harity: Val, kstk: Val) -> Val {
    if (e.is_none() || al_eq(e, true) || numberp(e) || f64p(e) || stringp(e)) {
        xa_fev_prep_co(e, harity, kstk)
    } else if symbolp(e) {
        if lex.contains_key(string_downcase(e.to_string())) {
            xa_fev_prep_co(e, harity, kstk)
        } else {
            None
        }
    } else if (!pairp(e)) {
        None
    } else if ((!symbolp(head(e))) || head(e).is_none() || (xa_fev_plen(e, 0) < 1)) {
        None
    } else {
        let hd = head(e);
        let args = tail(e);
        let hn = string_downcase(head(e).to_string());
        if (hn == "quote") {
            if (pairp(args) && tail(args).is_none() && (!al_truthy(&(xa_fev_has_veclit_p(vec![head(args)]))))) {
                xa_fev_prep_co(e, harity, kstk)
            } else {
                None
            }
        } else if (hn == "quasiquote") {
            if (pairp(args) && tail(args).is_none() && al_truthy(&(xa_fev_qq_ok_p(vec![cons(head(args), 0)])))) {
                xa_fev_prep_ev(xa_qq_expand_args(args), lex, harity, kstk)
            } else {
                None
            }
        } else if (hn == "->>") {
            if pairp(args) {
                let th = xa_fev_thread_loop(head(args), tail(args));
                if th.is_none() {
                    None
                } else {
                    xa_fev_prep_ev(tail(th), lex, harity, kstk)
                }
            } else {
                None
            }
        } else if (hn == "if") {
            let n = xa_fev_plen(args, 0);
            if ((n == 2) || (n == 3)) {
                xa_fev_prep_list(args, lex, harity, cons(vec![1, hd], kstk))
            } else {
                None
            }
        } else if ((hn == "and") || (hn == "or") || (hn == "progn")) {
            xa_fev_prep_list(args, lex, harity, cons(vec![1, hd], kstk))
        } else if ((hn == "let") || (hn == "let*")) {
            let is_st = (hn == "let*");
            if (pairp(args) &&
                pairp(tail(args)) &&
                al_truthy(&(xa_fev_let_bnds_ok_p(head(args), is_st, HashMap::new())))) {
                xa_fev_prep_bnds(head(args), None, tail(args), hd, lex, lex, is_st, harity, kstk)
            } else {
                None
            }
        } else if (hn == "cond") {
            xa_fev_prep_cond(args, None, hd, lex, harity, kstk)
        } else if (hn == "case") {
            if pairp(args) {
                xa_fev_prep_ev(head(args), lex, harity, cons(vec![4, hd, tail(args), lex], kstk))
            } else {
                None
            }
        } else if lex.contains_key(hn) {
            None
        } else if harity.contains_key(hn) {
            if (xa_fev_plen(args, 0) == harity.get(hn)) {
                xa_fev_prep_list(args, lex, harity, cons(vec![1, hd], kstk))
            } else {
                None
            }
        } else if al_truthy(&(xa_fev_bi_arity_ok_p(hn, xa_fev_plen(args, 0)))) {
            xa_fev_prep_list(args, lex, harity, cons(vec![1, hd], kstk))
        } else {
            None
        }
    }
}

/// Pre-pass a list of argument/body expressions under `lex` onto continuation stack `kstk`.
// local
fn xa_fev_prep_list(xs: Val, lex: Val, harity: Val, kstk: Val) -> Val {
    if xs.is_none() {
        xa_fev_prep_co(None, harity, kstk)
    } else {
        xa_fev_prep_ev(head(xs), lex, harity, cons(vec![0, None, tail(xs), lex], kstk))
    }
}

/// Pre-pass `let`/`let*` binding initializers then body expressions tracking static lexical bindings.
// local
fn xa_fev_prep_bnds(bs: Val, done: Val, body: Val, hd: Val, olex: Val, blex: Val, is_st: Val, harity: Val, kstk: Val) -> Val {
    if bs.is_none() {
        xa_fev_prep_list(body, blex, harity, cons(vec![2, hd, reverse(done)], kstk))
    } else {
        let b = head(bs);
        let bn = string_downcase(head(b).to_string());
        let ilev = (if al_truthy(&(is_st)) { blex } else { olex });
        xa_fev_prep_ev(nth(1, b), ilev, harity, cons(vec![3, hd, head(b), done, tail(bs), body, olex, map_put(blex, bn, true), is_st], kstk))
    }
}

/// Pre-pass `cond` clauses validating non-empty clauses and honoring lexical shadowing of `else`.
// local
fn xa_fev_prep_cond(cls: Val, done: Val, hd: Val, lex: Val, harity: Val, kstk: Val) -> Val {
    if cls.is_none() {
        xa_fev_prep_co(cons(hd, reverse(done)), harity, kstk)
    } else {
        let cl = head(cls);
        if (pairp(cl) && (xa_fev_plen(cl, 0) >= 1)) {
            let ct = head(cl);
            if (symbolp(ct) && (string_downcase(ct.to_string()) == "else") && (!lex.contains_key("else"))) {
                if tail(cl).is_none() {
                    None
                } else {
                    xa_fev_prep_list(tail(cl), lex, harity, cons(vec![1, ct], cons(vec![5, hd, done, tail(cls), lex], kstk)))
                }
            } else {
                xa_fev_prep_list(cl, lex, harity, cons(vec![5, hd, done, tail(cls), lex], kstk))
            }
        } else {
            None
        }
    }
}

/// Pre-pass `case` clauses validating key specs (rejecting duplicates) and pre-passing clause body forms under `lex`.
// local
fn xa_fev_prep_case(cls: Val, done: Val, hd: Val, scrut: Val, lex: Val, harity: Val, seen: Val, kstk: Val) -> Val {
    if cls.is_none() {
        xa_fev_prep_co(cons(hd, cons(scrut, reverse(done))), harity, kstk)
    } else {
        let cl = head(cls);
        let rest = tail(cls);
        if (pairp(cl) && (xa_fev_plen(cl, 0) >= 2)) {
            let s1 = xa_fev_case_key_add(head(cl), rest.is_none(), seen);
            if s1.is_none() {
                None
            } else {
                xa_fev_prep_list(tail(cl), lex, harity, cons(vec![6, hd, scrut, head(cl), done, rest, lex, s1], kstk))
            }
        } else {
            None
        }
    }
}

/// Continuation dispatcher for `xa-fev-prep-ev`.
// local
fn xa_fev_prep_co(val: Val, harity: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        cons(true, val)
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let k = head(fr);
        if (k == 0) {
            let nd = cons(val, nth(1, fr));
            let td = nth(2, fr);
            if td.is_none() {
                xa_fev_prep_co(reverse(nd), harity, rem)
            } else {
                xa_fev_prep_ev(head(td), nth(3, fr), harity, cons(vec![0, nd, tail(td), nth(3, fr)], rem))
            }
        } else if (k == 1) {
            xa_fev_prep_co(cons(nth(1, fr), val), harity, rem)
        } else if (k == 2) {
            xa_fev_prep_co(cons(nth(1, fr), cons(nth(2, fr), val)), harity, rem)
        } else if (k == 3) {
            xa_fev_prep_bnds(nth(4, fr), cons(vec![nth(2, fr), val], nth(3, fr)), nth(5, fr), nth(1, fr), nth(6, fr), nth(7, fr), nth(8, fr), harity, rem)
        } else if (k == 4) {
            xa_fev_prep_case(nth(2, fr), None, nth(1, fr), val, nth(3, fr), harity, HashMap::new(), rem)
        } else if (k == 5) {
            xa_fev_prep_cond(nth(3, fr), cons(val, nth(2, fr)), nth(1, fr), nth(4, fr), harity, rem)
        } else {
            xa_fev_prep_case(nth(5, fr), cons(cons(nth(3, fr), val), nth(4, fr)), nth(1, fr), nth(2, fr), nth(6, fr), harity, nth(7, fr), rem)
        }
    }
}

/// Normalize a simple scalar/list type annotation (`i64`, `str`, `bool`, `sym`, `any`, `list`) to a tag, else `nil`.
// local
fn xa_fev_scalar_ty(rawt: Val) -> Val {
    if (symbolp(rawt) && (!rawt.is_none())) {
        let s = string_downcase(rawt.to_string());
        if ((s == "i64") || (s == "str") || (s == "bool") || (s == "sym") || (s == "any") || (s == "list")) {
            s
        } else {
            None
        }
    } else {
        None
    }
}

/// Parse helper parameter specs (bare symbols or 2-elem `(sym ScalarType)`) into `(names . tys)`, else `nil`.
// local
fn xa_fev_parse_hparams(ps: Val, nacc: Val, tacc: Val) -> Val {
    if ps.is_none() {
        cons(reverse(nacc), reverse(tacc))
    } else if (!pairp(ps)) {
        None
    } else {
        let p = head(ps);
        if (symbolp(p) &&
            (!p.is_none()) &&
            (!(al_eq(p, true))) &&
            (!(string_downcase(p.to_string()) == "&rest"))) {
            let bn = string_downcase(p.to_string());
            if al_truthy(&(xa_chk_bad_bind_p(bn, None))) {
                None
            } else {
                xa_fev_parse_hparams(tail(ps), cons(bn, nacc), cons(None, tacc))
            }
        } else if (pairp(p) &&
            (xa_fev_plen(p, 0) == 2) &&
            symbolp(head(p)) &&
            (!head(p).is_none()) &&
            (!(al_eq(head(p), true)))) {
            let bn = string_downcase(head(p).to_string());
            let ty = xa_fev_scalar_ty(nth(1, p));
            if (ty.is_none() || al_truthy(&(xa_chk_bad_bind_p(bn, None)))) {
                None
            } else {
                xa_fev_parse_hparams(tail(ps), cons(bn, nacc), cons(ty, tacc))
            }
        } else {
            None
        }
    }
}

/// True when helper form head `hhd` is a type/data/struct declaration ignored unless its ops are actually called.
// local
fn xa_fev_type_decl_p(hhd: Val) -> Val {
    ((hhd == "struct") || ((hhd == "defstruct") || ((hhd == "data") || (hhd == "type"))))
}

/// Collect eligible helper names and exact arities into `harity`, recording struct/data generated ops as `-1`
/// (so any call fails closed to sandbox) and returning `nil` on duplicate or malformed helpers.
// local
fn xa_fev_collect_hnames(helpers: Val, harity: Val) -> Val {
    if (helpers.is_none() || harity.is_none()) {
        harity
    } else {
        let hf = head(helpers);
        if (pairp(hf) && symbolp(head(hf))) {
            let hhd = string_downcase(head(hf).to_string());
            if al_truthy(&(xa_fev_type_decl_p(hhd))) {
                xa_fev_collect_hnames(tail(helpers), xa_umac_fev_add_tdecl(hhd, hf, harity))
            } else if ((xa_fev_plen(hf, 0) >= 4) &&
                symbolp(nth(1, hf)) &&
                (!(nth(1, hf)).is_none()) &&
                ((hhd == "def") || (hhd == "defun") || (hhd == "def-") || (hhd == "defun-local"))) {
                let hnm = string_downcase((nth(1, hf)).to_string());
                let np = xa_fev_plen(nth(2, hf), 0);
                if ((np < 0) || harity.contains_key(hnm)) {
                    None
                } else {
                    xa_fev_collect_hnames(tail(helpers), map_put(harity, hnm, np))
                }
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// True when any helper parameter type list contains an explicit non-nil type annotation.
// local
fn xa_fev_any_ty_p(tys: Val) -> Val {
    if tys.is_none() {
        None
    } else if (!head(tys).is_none()) {
        true
    } else {
        xa_fev_any_ty_p(tail(tys))
    }
}

/// Index eligible pure helpers into `(fn-map . has-typed-p)`, checking lexical scope, arity, and rejecting vector literals.
// local
fn xa_fev_index_helpers(helpers: Val, harity: Val, fn_map: Val, typed_p: Val) -> Val {
    if helpers.is_none() {
        cons(fn_map, typed_p)
    } else {
        let hf = head(helpers);
        let hhd = string_downcase(head(hf).to_string());
        if al_truthy(&(xa_fev_type_decl_p(hhd))) {
            xa_fev_index_helpers(tail(helpers), harity, fn_map, typed_p)
        } else {
            let hnm = string_downcase((nth(1, hf)).to_string());
            let pinfo = xa_fev_parse_hparams(nth(2, hf), None, None);
            let lex0 = (if pinfo.is_none() { None } else { xa_fev_put_names(head(pinfo), HashMap::new()) });
            let sig = xa_split_defun_sig(tail(tail(tail(hf))));
            let cs = xa_split_defun_contracts(nth(4, sig), None, None, None);
            let rty = (if al_truthy(&(head(sig))) { xa_fev_scalar_ty(nth(1, sig)) } else { sym("none") });
            let body = nth(4, sig);
            if (lex0.is_none() ||
                rty.is_none() ||
                al_truthy(&(nth(2, sig))) ||
                al_truthy(&(xa_fev_has_veclit_p(body))) ||
                (!(nth(0, cs)).is_none()) ||
                (!(nth(1, cs)).is_none()) ||
                (!(nth(2, cs)).is_none()) ||
                body.is_none()) {
                None
            } else {
                let b0 = (if tail(body).is_none() { head(body) } else { cons(sym("progn"), body) });
                let bp = xa_fev_prep_ev(b0, lex0, harity, None);
                if bp.is_none() {
                    None
                } else {
                    let rty1 = (if al_eq(rty, sym("none")) { None } else { rty });
                    xa_fev_index_helpers(tail(helpers), harity, map_put(fn_map, hnm, vec![head(pinfo), tail(pinfo), rty1, tail(bp)]), if al_truthy(&(typed_p)) {
                        typed_p
                    } else {
                        (if (!rty1.is_none()) { true } else { xa_fev_any_ty_p(tail(pinfo)) })
                    })
                }
            }
        }
    }
}

/// Lower symbolic names in a `defmacro` fixed parameter list to lowercase strings.
// local
fn xa_fev_sym_names(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_fev_sym_names(tail(xs), cons(string_downcase(head(xs).to_string()), acc))
    }
}

/// Index eligible ready `defmacro` definitions into `mac-map`, rejecting empty macro names and vector literals.
// local
fn xa_fev_index_macros(ready: Val, harity: Val, mac_map: Val) -> Val {
    if ready.is_none() {
        mac_map
    } else {
        let mf = head(ready);
        let mname = string_downcase((nth(1, mf)).to_string());
        let ps = xa_umac_parse_params_loop(nth(2, mf), None, None, mname);
        let fixed = xa_fev_sym_names(head(ps), None);
        let rname = (if tail(ps).is_none() { None } else { string_downcase(tail(ps).to_string()) });
        let lex0 = xa_fev_put_names(fixed, if rname.is_none() {
            map_put(HashMap::new(), "__xam_mid", true)
        } else {
            map_put(map_put(HashMap::new(), "__xam_mid", true), rname, true)
        });
        let raw_body = tail(tail(tail(mf)));
        let b0 = (if tail(raw_body).is_none() { head(raw_body) } else { cons(sym("progn"), raw_body) });
        let b1 = xa_umac_rw_gs_eval(b0, None, 0, None);
        let bp = if ((mname.len() == 0) || lex0.is_none() || al_truthy(&(xa_fev_has_veclit_p(raw_body)))) {
            None
        } else {
            xa_fev_prep_ev(b1, lex0, harity, None)
        };
        if bp.is_none() {
            None
        } else {
            xa_fev_index_macros(tail(ready), harity, map_put(mac_map, mname, vec![fixed, rname, xa_fev_plen(fixed, 0), tail(bp)]))
        }
    }
}

/// True when static type `act` is compatible with declared target type `exp` under Alien gradual typing.
// local
fn xa_fev_ty_compat_p(act: Val, exp: Val) -> Val {
    if (exp.is_none() || (exp == "any") || (act == "any") || (act == "bot") || (act == exp)) {
        true
    } else if ((act == "nil") && ((exp == "bool") || (exp == "list"))) {
        true
    } else if ((act == "pair") && (exp == "list")) {
        true
    } else {
        None
    }
}

/// Join two branch static types conservatively.
// local
fn xa_fev_ty_join(t1: Val, t2: Val) -> Val {
    if (t1 == "bot") {
        t2
    } else if (t2 == "bot") {
        t1
    } else if (t1 == t2) {
        t1
    } else if ((t1 == "unk") || (t2 == "unk")) {
        "unk"
    } else if (((t1 == "pair") || (t1 == "list")) && ((t2 == "pair") || (t2 == "list"))) {
        "list"
    } else if ((t1 == "nil") && ((t2 == "bool") || (t2 == "list"))) {
        t2
    } else if ((t2 == "nil") && ((t1 == "bool") || (t1 == "list"))) {
        t1
    } else {
        "any"
    }
}

/// Join a list of branch static types conservatively into `acc`.
// local
fn xa_fev_ty_join_all(ts: Val, acc: Val) -> Val {
    if ts.is_none() {
        acc
    } else {
        xa_fev_ty_join_all(tail(ts), xa_fev_ty_join(acc, head(ts)))
    }
}

/// Check every argument type in `atys` against helper parameter types `ptys`.
// local
fn xa_fev_tchk_args_p(atys: Val, ptys: Val) -> Val {
    if (atys.is_none() && ptys.is_none()) {
        true
    } else if (atys.is_none() || ptys.is_none()) {
        None
    } else if al_truthy(&(xa_fev_ty_compat_p(head(atys), head(ptys)))) {
        xa_fev_tchk_args_p(tail(atys), tail(ptys))
    } else {
        None
    }
}

/// Check every argument type in `atys` against a uniform expected type `exp`.
// local
fn xa_fev_tchk_all_p(atys: Val, exp: Val) -> Val {
    if atys.is_none() {
        true
    } else if al_truthy(&(xa_fev_ty_compat_p(head(atys), exp))) {
        xa_fev_tchk_all_p(tail(atys), exp)
    } else {
        None
    }
}

/// Static type check + result type for builtin `hn` applied to `atys`; returns type string or `nil` on mismatch.
// local
fn xa_fev_bi_tchk(hn: Val, atys: Val) -> Val {
    if (hn == "error") {
        "bot"
    } else if al_truthy(&(xa_str_in(hn, "cat", "string-append", "string-downcase"))) {
        if al_truthy(&(xa_fev_tchk_all_p(atys, "str"))) {
            "str"
        } else {
            None
        }
    } else if al_truthy(&(xa_str_in(hn, "sub", "substring"))) {
        if al_truthy(&(xa_fev_tchk_args_p(atys, vec!["str", "i64", "i64"]))) {
            "str"
        } else {
            None
        }
    } else if (hn == "string-find") {
        if al_truthy(&(xa_fev_tchk_args_p(atys, vec!["str", "str", "i64"]))) {
            "i64"
        } else {
            None
        }
    } else if (hn == "string-eq-at") {
        if al_truthy(&(xa_fev_tchk_args_p(atys, vec!["str", "i64", "str"]))) {
            "bool"
        } else {
            None
        }
    } else if al_truthy(&(xa_str_in(hn, "char-code-at", "byte"))) {
        if al_truthy(&(xa_fev_tchk_args_p(atys, vec!["str", "i64"]))) {
            "i64"
        } else {
            None
        }
    } else if (hn == "string-length") {
        if al_truthy(&(xa_fev_tchk_args_p(atys, vec!["str"]))) {
            "i64"
        } else {
            None
        }
    } else if al_truthy(&(xa_str_in(hn, "len", "length"))) {
        "i64"
    } else if (hn == "at") {
        if al_truthy(&(xa_fev_ty_compat_p(nth(1, atys), "i64"))) {
            if (head(atys) == "str") {
                "i64"
            } else if (head(atys) == "unk") {
                "unk"
            } else {
                "any"
            }
        } else {
            None
        }
    } else if al_truthy(&(xa_str_in(hn, "str", "format-sexp"))) {
        "str"
    } else if al_truthy(&(xa_str_in(hn, "sym", "string-to-symbol"))) {
        "sym"
    } else if al_truthy(&(xa_str_in(hn, "fx+", "fx-", "fx*", "fx/", "fxmod", "+", "-", "*", "/", "mod"))) {
        if al_truthy(&(xa_fev_tchk_args_p(atys, vec!["i64", "i64"]))) {
            "i64"
        } else {
            None
        }
    } else if al_truthy(&(xa_str_in(hn, "fx=", "fx<", "fx>", "fx<=", "fx>=", "=", "<", ">", "<=", ">="))) {
        if al_truthy(&(xa_fev_tchk_args_p(atys, vec!["i64", "i64"]))) {
            "bool"
        } else {
            None
        }
    } else if al_truthy(&(xa_str_in(
        hn,
        "null",
        "not",
        "pairp",
        "symbolp",
        "stringp",
        "numberp",
        "f64p",
        "vecp",
        "eq",
        "equal",
        "xa-std-proper-list-p"
    ))) {
        "bool"
    } else if (hn == "nth") {
        if al_truthy(&(xa_fev_ty_compat_p(head(atys), "i64"))) {
            "any"
        } else {
            None
        }
    } else if (hn == "__xam_mg") {
        if al_truthy(&(xa_fev_tchk_args_p(atys, vec!["i64", "str"]))) {
            "sym"
        } else {
            None
        }
    } else if (hn == "__xam_len") {
        if al_truthy(&(xa_fev_ty_compat_p(nth(1, atys), "i64"))) {
            "i64"
        } else {
            None
        }
    } else if (hn == "__xam_drop") {
        if al_truthy(&(xa_fev_ty_compat_p(head(atys), "i64"))) {
            "any"
        } else {
            None
        }
    } else if al_truthy(&(xa_str_in(hn, "list", "reverse"))) {
        "list"
    } else if (hn == "cons") {
        "pair"
    } else {
        "any"
    }
}

/// Tail-recursive conservative static type checker over pre-passed expressions (invoked only when typed helpers exist
/// so dead-branch call/return mismatches fall back cleanly to the sandbox compiler).
// local
fn xa_fev_tchk_ev(e: Val, tenv: Val, fn_map: Val, req: Val, kstk: Val) -> Val {
    if e.is_none() {
        xa_fev_tchk_co("nil", fn_map, req, kstk)
    } else if al_eq(e, true) {
        xa_fev_tchk_co("bool", fn_map, req, kstk)
    } else if f64p(e) {
        xa_fev_tchk_co("f64", fn_map, req, kstk)
    } else if numberp(e) {
        xa_fev_tchk_co({
            let d = xa_typ_int_lit_type(e);
            if (d == 1) {
                "i64"
            } else if (d == 0) {
                "any"
            } else {
                "int"
            }
        }, fn_map, req, kstk)
    } else if stringp(e) {
        xa_fev_tchk_co("str", fn_map, req, kstk)
    } else if symbolp(e) {
        xa_fev_tchk_co({
            let v = tenv.get(string_downcase(e.to_string()));
            if v.is_none() {
                "any"
            } else {
                v
            }
        }, fn_map, req, kstk)
    } else {
        let hn = string_downcase(head(e).to_string());
        let args = tail(e);
        if (hn == "quote") {
            let q = head(args);
            xa_fev_tchk_co((if q.is_none() { "nil" } else { (if al_eq(q, true) { "bool" } else { (if symbolp(q) { "sym" } else { (if stringp(q) { "str" } else { (if f64p(q) { "f64" } else { (if numberp(q) { {
                let d = xa_typ_int_lit_type(q);
                if (d == 1) {
                    "i64"
                } else if (d == 0) {
                    "any"
                } else {
                    "int"
                }
            } } else { (if pairp(q) { "list" } else { "any" }) }) }) }) }) }) }), fn_map, req, kstk)
        } else if (hn == "if") {
            xa_fev_tchk_ev(head(args), tenv, fn_map, None, cons(
                vec![0, nth(1, args), (if pairp(tail(tail(args))) { nth(2, args) } else { None }), tenv, req],
                kstk
            ))
        } else if (hn == "progn") {
            xa_fev_tchk_seq(args, tenv, fn_map, req, kstk)
        } else if ((hn == "and") || (hn == "or")) {
            if args.is_none() {
                xa_fev_tchk_co("bool", fn_map, req, kstk)
            } else {
                xa_fev_tchk_list(args, tenv, fn_map, cons(vec![7, (hn == "or"), req], kstk))
            }
        } else if ((hn == "let") || (hn == "let*")) {
            let bs = head(args);
            let body = tail(args);
            if bs.is_none() {
                xa_fev_tchk_seq(body, tenv, fn_map, req, kstk)
            } else {
                xa_fev_tchk_ev(nth(1, head(bs)), tenv, fn_map, None, cons(
                    vec![
                        2,
                        string_downcase(head(head(bs)).to_string()),
                        tail(bs),
                        body,
                        tenv,
                        tenv,
                        (hn == "let*"),
                        req
                    ],
                    kstk
                ))
            }
        } else if (hn == "cond") {
            if args.is_none() {
                xa_fev_tchk_co("nil", fn_map, req, kstk)
            } else {
                xa_fev_tchk_cond(args, "bot", None, tenv, fn_map, req, kstk)
            }
        } else if (hn == "case") {
            xa_fev_tchk_ev(head(args), tenv, fn_map, None, cons(vec![4, tail(args), tenv, req], kstk))
        } else if args.is_none() {
            xa_fev_tchk_call(hn, None, fn_map, req, kstk)
        } else {
            xa_fev_tchk_list(args, tenv, fn_map, cons(vec![6, hn, req], kstk))
        }
    }
}

/// Type-check a sequence of body expressions, enforcing `req` only on the tail expression.
// local
fn xa_fev_tchk_seq(xs: Val, tenv: Val, fn_map: Val, req: Val, kstk: Val) -> Val {
    if xs.is_none() {
        xa_fev_tchk_co("nil", fn_map, req, kstk)
    } else if tail(xs).is_none() {
        xa_fev_tchk_ev(head(xs), tenv, fn_map, req, kstk)
    } else {
        xa_fev_tchk_ev(head(xs), tenv, fn_map, None, cons(vec![8, tail(xs), tenv, req], kstk))
    }
}

/// Type-check a list of expressions under `tenv`, delivering reversed types to `kstk`.
// local
fn xa_fev_tchk_list(xs: Val, tenv: Val, fn_map: Val, kstk: Val) -> Val {
    if xs.is_none() {
        xa_fev_tchk_co(None, fn_map, None, kstk)
    } else {
        xa_fev_tchk_ev(head(xs), tenv, fn_map, None, cons(vec![5, None, tail(xs), tenv], kstk))
    }
}

/// Type-check `cond` clauses, checking each clause body against `req` and accounting for implicit nil fallthrough.
// local
fn xa_fev_tchk_cond(cls: Val, acc_ty: Val, has_def: Val, tenv: Val, fn_map: Val, req: Val, kstk: Val) -> Val {
    if cls.is_none() {
        if ((!al_truthy(&(has_def))) &&
            (!req.is_none()) &&
            (!(al_truthy(&(xa_fev_ty_compat_p("nil", req)))))) {
            None
        } else {
            xa_fev_tchk_co(if al_truthy(&(has_def)) {
                (if (acc_ty == "bot") { "nil" } else { acc_ty })
            } else {
                xa_fev_ty_join(acc_ty, "nil")
            }, fn_map, req, kstk)
        }
    } else {
        let cl = head(cls);
        let ct = head(cl);
        let cb = tail(cl);
        if (symbolp(ct) && (string_downcase(ct.to_string()) == "else") && (!tenv.contains_key("else"))) {
            xa_fev_tchk_seq(cb, tenv, fn_map, req, cons(vec![3, tail(cls), acc_ty, true, tenv, req], kstk))
        } else {
            xa_fev_tchk_ev(ct, tenv, fn_map, None, cons(
                vec![
                    9,
                    cb,
                    tail(cls),
                    acc_ty,
                    (if al_truthy(&(has_def)) { has_def } else { al_eq(ct, true) }),
                    tenv,
                    req
                ],
                kstk
            ))
        }
    }
}

/// Type-check `case` clause bodies against `req` and account for implicit nil fallthrough when no default clause exists.
// local
fn xa_fev_tchk_case(cls: Val, acc_ty: Val, has_def: Val, tenv: Val, fn_map: Val, req: Val, kstk: Val) -> Val {
    if cls.is_none() {
        if ((!al_truthy(&(has_def))) &&
            (!req.is_none()) &&
            (!(al_truthy(&(xa_fev_ty_compat_p("nil", req)))))) {
            None
        } else {
            xa_fev_tchk_co(if al_truthy(&(has_def)) {
                (if (acc_ty == "bot") { "nil" } else { acc_ty })
            } else {
                xa_fev_ty_join(acc_ty, "nil")
            }, fn_map, req, kstk)
        }
    } else {
        let cl = head(cls);
        let ck = head(cl);
        let def_p = if al_truthy(&(has_def)) {
            has_def
        } else {
            (symbolp(ck) && (al_eq(ck, true) || (string_downcase(ck.to_string()) == "else")))
        };
        xa_fev_tchk_seq(tail(cl), tenv, fn_map, req, cons(vec![10, tail(cls), acc_ty, def_p, tenv, req], kstk))
    }
}

/// Verify call `(hn . atys)` against helper signature or builtin table.
// local
fn xa_fev_tchk_call(hn: Val, atys: Val, fn_map: Val, req: Val, kstk: Val) -> Val {
    if fn_map.contains_key(hn) {
        let hf = fn_map.get(hn);
        if al_truthy(&(xa_fev_tchk_args_p(atys, nth(1, hf)))) {
            xa_fev_tchk_co({
                let rt = nth(2, hf);
                if rt.is_none() {
                    let it = nth(4, hf);
                    if it.is_none() {
                        "bot"
                    } else {
                        it
                    }
                } else {
                    rt
                }
            }, fn_map, req, kstk)
        } else {
            None
        }
    } else {
        let rt = xa_fev_bi_tchk(hn, atys);
        if rt.is_none() {
            None
        } else {
            xa_fev_tchk_co(rt, fn_map, req, kstk)
        }
    }
}

/// Continuation dispatcher for `xa-fev-tchk-ev`, failing closed (`nil`) on any type mismatch against `req`.
// local
fn xa_fev_tchk_co(ty: Val, fn_map: Val, req: Val, kstk: Val) -> Val {
    if ((!req.is_none()) && (!(al_truthy(&(xa_fev_ty_compat_p(ty, req)))))) {
        None
    } else if kstk.is_none() {
        ty
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let k = head(fr);
        if (k == 0) {
            xa_fev_tchk_ev(nth(1, fr), nth(3, fr), fn_map, nth(4, fr), cons(vec![1, nth(2, fr), nth(3, fr), nth(4, fr)], rem))
        } else if (k == 1) {
            xa_fev_tchk_ev(nth(1, fr), nth(2, fr), fn_map, nth(3, fr), cons(vec![11, ty, nth(3, fr)], rem))
        } else if (k == 2) {
            let is_st = nth(6, fr);
            let td = nth(2, fr);
            let nenv = map_put(nth(5, fr), nth(1, fr), ty);
            if td.is_none() {
                xa_fev_tchk_seq(nth(3, fr), nenv, fn_map, nth(7, fr), rem)
            } else {
                xa_fev_tchk_ev(nth(1, head(td)), (if al_truthy(&(is_st)) { nenv } else { nth(4, fr) }), fn_map, None, cons(
                    vec![
                        2,
                        string_downcase(head(head(td)).to_string()),
                        tail(td),
                        nth(3, fr),
                        nth(4, fr),
                        nenv,
                        is_st,
                        nth(7, fr)
                    ],
                    rem
                ))
            }
        } else if (k == 3) {
            xa_fev_tchk_cond(nth(1, fr), xa_fev_ty_join(nth(2, fr), ty), nth(3, fr), nth(4, fr), fn_map, nth(5, fr), rem)
        } else if (k == 4) {
            xa_fev_tchk_case(nth(1, fr), "bot", None, nth(2, fr), fn_map, nth(3, fr), rem)
        } else if (k == 5) {
            let nd = cons(ty, nth(1, fr));
            let td = nth(2, fr);
            if td.is_none() {
                xa_fev_tchk_co(reverse(nd), fn_map, None, rem)
            } else {
                xa_fev_tchk_ev(head(td), nth(3, fr), fn_map, None, cons(vec![5, nd, tail(td), nth(3, fr)], rem))
            }
        } else if (k == 6) {
            xa_fev_tchk_call(nth(1, fr), ty, fn_map, nth(2, fr), rem)
        } else if (k == 7) {
            xa_fev_tchk_co((if al_truthy(&(nth(1, fr))) { xa_fev_ty_join_all(ty, "bot") } else { (if (head(reverse(ty)) == "bool") { "bool" } else { "any" }) }), fn_map, nth(2, fr), rem)
        } else if (k == 8) {
            xa_fev_tchk_seq(nth(1, fr), nth(2, fr), fn_map, nth(3, fr), rem)
        } else if (k == 9) {
            if (nth(1, fr)).is_none() {
                xa_fev_tchk_cond(nth(2, fr), xa_fev_ty_join(nth(3, fr), ty), nth(4, fr), nth(5, fr), fn_map, nth(6, fr), rem)
            } else {
                xa_fev_tchk_seq(nth(1, fr), nth(5, fr), fn_map, nth(6, fr), cons(vec![3, nth(2, fr), nth(3, fr), nth(4, fr), nth(5, fr), nth(6, fr)], rem))
            }
        } else if (k == 10) {
            xa_fev_tchk_case(nth(1, fr), xa_fev_ty_join(nth(2, fr), ty), nth(3, fr), nth(4, fr), fn_map, nth(5, fr), rem)
        } else {
            xa_fev_tchk_co(xa_fev_ty_join(nth(1, fr), ty), fn_map, nth(2, fr), rem)
        }
    }
}

/// Build initial parameter type map for `xa-fev-tchk-ev`.
// local
fn xa_fev_tchk_penv(pnames: Val, ptys: Val, env: Val) -> Val {
    if pnames.is_none() {
        env
    } else {
        xa_fev_tchk_penv(tail(pnames), (if ptys.is_none() { None } else { tail(ptys) }), map_put(env, head(pnames), (if (ptys.is_none() || head(ptys).is_none()) { "any" } else { head(ptys) })))
    }
}

/// Type-check every indexed helper body in `fn-map`.
// local
fn xa_fev_tchk_helpers(ks: Val, fn_map: Val) -> Val {
    if ks.is_none() {
        true
    } else {
        let hf = fn_map.get(head(ks));
        let tenv = xa_fev_tchk_penv(nth(0, hf), nth(1, hf), HashMap::new());
        if (xa_fev_tchk_ev(nth(3, hf), tenv, fn_map, nth(2, hf), None)).is_none() {
            None
        } else {
            xa_fev_tchk_helpers(tail(ks), fn_map)
        }
    }
}

/// Type-check every indexed macro body in `mac-map` against `fn-map`.
// local
fn xa_fev_tchk_macros(ks: Val, mac_map: Val, fn_map: Val) -> Val {
    if ks.is_none() {
        true
    } else {
        let mf = mac_map.get(head(ks));
        let t0 = map_put(HashMap::new(), "__xam_mid", "i64");
        let t1 = (if (nth(1, mf)).is_none() { t0 } else { map_put(t0, nth(1, mf), "list") });
        let tenv = xa_fev_tchk_penv(nth(0, mf), None, t1);
        if (xa_fev_tchk_ev(nth(3, mf), tenv, fn_map, None, None)).is_none() {
            None
        } else {
            xa_fev_tchk_macros(tail(ks), mac_map, fn_map)
        }
    }
}

/// One untyped-helper inference pass: slot 4 := body type under `src` (`unk` on error; uninferred callees read `bot`).
// local
fn xa_fev_infer_pass(ks: Val, src: Val, fm: Val, chg: Val) -> Val {
    if ks.is_none() {
        cons(fm, chg)
    } else {
        let hf = src.get(head(ks));
        let ty = if (nth(2, hf)).is_none() {
            xa_fev_tchk_ev(nth(3, hf), xa_fev_tchk_penv(nth(0, hf), nth(1, hf), HashMap::new()), src, None, None)
        } else {
            true
        };
        let it = (if ty.is_none() { "unk" } else { ty });
        if al_eq(ty, true) {
            xa_fev_infer_pass(tail(ks), src, fm, chg)
        } else {
            xa_fev_infer_pass(tail(ks), src, map_put(fm, head(ks), vec![nth(0, hf), nth(1, hf), None, nth(3, hf), it]), (if al_truthy(&(chg)) { chg } else { (!(it == nth(4, hf))) }))
        }
    }
}

/// Infer untyped helper result types (the sandbox compiler infers them) to a fixpoint within `n` passes, else `nil`.
// local
fn xa_fev_infer_rtys(fm: Val, n: Val) -> Val {
    let r = xa_fev_infer_pass(map_keys(fm), fm, fm, None);
    if (!al_truthy(&(tail(r)))) {
        head(r)
    } else if (n > 0) {
        xa_fev_infer_rtys(head(r), al_wrap((n - 1)))
    } else {
        None
    }
}

/// Build `(fn-map . mac-map)` for direct host macro evaluation when no builtins are shadowed, all ready macros and
/// helpers lie inside the pure Stage-0 subset, and static checks pass; returns `nil` to fall back to sandbox JIT.
pub fn xa_fev_build_env(ready: Val, helpers: Val, forms: Val) -> Val {
    if (!(xa_prep_shadow_names(forms, None)).is_none()) {
        None
    } else {
        let hset = xa_fev_collect_hnames(helpers, HashMap::new());
        if hset.is_none() {
            None
        } else {
            let hres = xa_fev_index_helpers(helpers, hset, HashMap::new(), None);
            if hres.is_none() {
                None
            } else {
                let typed_p = tail(hres);
                let fn_map = (if al_truthy(&(typed_p)) { xa_fev_infer_rtys(head(hres), 6) } else { head(hres) });
                let mac_map = xa_fev_index_macros(ready, hset, HashMap::new());
                if (fn_map.is_none() || mac_map.is_none()) {
                    None
                } else if (al_truthy(&(typed_p)) &&
                    ((xa_fev_tchk_helpers(map_keys(fn_map), fn_map)).is_none() ||
                        (xa_fev_tchk_macros(map_keys(mac_map), mac_map, fn_map)).is_none())) {
                    None
                } else {
                    cons(fn_map, mac_map)
                }
            }
        }
    }
}

/// Check whether runtime value `v` satisfies scalar/list guard `ty`, charging fuel on `list` checks; returns remaining fuel or -1.
// local
fn xa_fev_val_ty_fuel(v: Val, ty: Val, fuel: Val) -> Val {
    if (ty.is_none() || (ty == "any")) {
        fuel
    } else if (ty == "bool") {
        if (v.is_none() || al_eq(v, true)) {
            fuel
        } else {
            -1
        }
    } else if (ty == "i64") {
        if (numberp(v) && (!f64p(v)) && al_truthy(&(xa_fixnum_fits(v)))) {
            fuel
        } else {
            -1
        }
    } else if (ty == "str") {
        if stringp(v) {
            fuel
        } else {
            -1
        }
    } else if (ty == "sym") {
        if symbolp(v) {
            fuel
        } else {
            -1
        }
    } else if (ty == "list") {
        let pl = xa_fev_plen_lim(v, 0, fuel);
        if (pl >= 0) {
            al_wrap((fuel - al_wrap((pl + 1))))
        } else {
            -1
        }
    } else {
        -1
    }
}

/// Bind helper arguments `vals` to `pnames` checking scalar/list guards and charging fuel; returns `(cons env rem-fuel)` or `nil`.
// local
fn xa_fev_bind_hargs(pnames: Val, ptys: Val, vals: Val, env: Val, fuel: Val) -> Val {
    if (pnames.is_none() && vals.is_none()) {
        cons(env, fuel)
    } else if (pnames.is_none() || vals.is_none()) {
        None
    } else {
        let f1 = xa_fev_val_ty_fuel(head(vals), head(ptys), fuel);
        if (f1 <= 0) {
            None
        } else {
            xa_fev_bind_hargs(tail(pnames), tail(ptys), tail(vals), map_put(env, head(pnames), head(vals)), f1)
        }
    }
}

/// Bind macro call arguments `args` against `(fixed-names rest-name)` plus `__xam_mid`, returning env or `nil` on arity error.
// local
fn xa_fev_bind_margs(fixed: Val, rest_name: Val, args: Val, env: Val) -> Val {
    if fixed.is_none() {
        if (!rest_name.is_none()) {
            map_put(env, rest_name, args)
        } else if args.is_none() {
            env
        } else {
            None
        }
    } else if pairp(args).is_none() {
        None
    } else {
        xa_fev_bind_margs(tail(fixed), rest_name, tail(args), map_put(env, head(fixed), head(args)))
    }
}

/// Fuel-charged `case` key match: returns `(list t matched-bool rem-fuel)` or `nil` on fuel exhaustion (NEVER silently returns miss!).
// local
fn xa_fev_case_match(k: Val, v: Val, fuel: Val) -> Val {
    if (fuel <= 0) {
        None
    } else if k.is_none() {
        vec![true, None, al_wrap((fuel - 1))]
    } else if (symbolp(k) && (al_eq(k, true) || (string_downcase(k.to_string()) == "else"))) {
        vec![true, true, al_wrap((fuel - 1))]
    } else if pairp(k) {
        let m = xa_fev_safe_member(v, k, fuel);
        if m.is_none() {
            None
        } else {
            vec![true, (!(nth(1, m)).is_none()), nth(2, m)]
        }
    } else {
        xa_fev_safe_equal(vec![cons(k, v)], fuel)
    }
}

/// Dispatch a `case` scrutinee value `v` against `clauses` in the CESK evaluator, bailing to sandbox on fuel exhaustion.
// local
fn xa_fev_case_step(v: Val, cls: Val, env: Val, fn_map: Val, fuel: Val, mem: Val, depth: Val, kstk: Val) -> Val {
    if cls.is_none() {
        xa_fev_co(None, fn_map, fuel, mem, depth, kstk)
    } else {
        let cl = head(cls);
        let mr = xa_fev_case_match(head(cl), v, fuel);
        if mr.is_none() {
            None
        } else if al_truthy(&(nth(1, mr))) {
            xa_fev_eval_seq(tail(cl), env, fn_map, nth(2, mr), mem, depth, kstk)
        } else {
            xa_fev_case_step(v, tail(cls), env, fn_map, nth(2, mr), mem, depth, kstk)
        }
    }
}

/// Evaluate a non-empty sequence of body expressions in tail position (only the last expression is in tail position).
// local
fn xa_fev_eval_seq(xs: Val, env: Val, fn_map: Val, fuel: Val, mem: Val, depth: Val, kstk: Val) -> Val {
    if xs.is_none() {
        xa_fev_co(None, fn_map, fuel, mem, depth, kstk)
    } else if tail(xs).is_none() {
        xa_fev_eval(head(xs), env, fn_map, fuel, mem, depth, kstk)
    } else {
        xa_fev_eval(head(xs), env, fn_map, fuel, mem, depth, cons(vec![4, tail(xs), env], kstk))
    }
}

/// Tail-recursive fuel- and memory-bounded CESK expression evaluator for pure Stage-0 macro bodies and helpers.
// local
fn xa_fev_eval(e: Val, env: Val, fn_map: Val, fuel: Val, mem: Val, depth: Val, kstk: Val) -> Val {
    if ((fuel <= 0) || (mem <= 0)) {
        None
    } else {
        let f1 = al_wrap((fuel - 1));
        if (e.is_none() || al_eq(e, true) || numberp(e) || f64p(e) || stringp(e)) {
            xa_fev_co(e, fn_map, f1, mem, depth, kstk)
        } else if symbolp(e) {
            let nm = string_downcase(e.to_string());
            if env.contains_key(nm) {
                xa_fev_co(env.get(nm), fn_map, f1, mem, depth, kstk)
            } else {
                None
            }
        } else if (!pairp(e)) {
            None
        } else {
            let hn = string_downcase(head(e).to_string());
            let args = tail(e);
            if (hn == "quote") {
                xa_fev_co(head(args), fn_map, f1, mem, depth, kstk)
            } else if (hn == "if") {
                xa_fev_eval(head(args), env, fn_map, f1, mem, depth, cons(vec![0, nth(1, args), (if pairp(tail(tail(args))) { nth(2, args) } else { None }), env], kstk))
            } else if (hn == "cond") {
                if args.is_none() {
                    xa_fev_co(None, fn_map, f1, mem, depth, kstk)
                } else {
                    let ct = head(head(args));
                    let cb = tail(head(args));
                    if (symbolp(ct) && (string_downcase(ct.to_string()) == "else") && (!env.contains_key("else"))) {
                        xa_fev_eval_seq(cb, env, fn_map, f1, mem, depth, kstk)
                    } else {
                        xa_fev_eval(ct, env, fn_map, f1, mem, depth, cons(vec![1, cb, tail(args), env], kstk))
                    }
                }
            } else if (hn == "and") {
                if args.is_none() {
                    xa_fev_co(true, fn_map, f1, mem, depth, kstk)
                } else if tail(args).is_none() {
                    xa_fev_eval(head(args), env, fn_map, f1, mem, depth, kstk)
                } else {
                    xa_fev_eval(head(args), env, fn_map, f1, mem, depth, cons(vec![2, tail(args), env], kstk))
                }
            } else if (hn == "or") {
                if args.is_none() {
                    xa_fev_co(None, fn_map, f1, mem, depth, kstk)
                } else if tail(args).is_none() {
                    xa_fev_eval(head(args), env, fn_map, f1, mem, depth, kstk)
                } else {
                    xa_fev_eval(head(args), env, fn_map, f1, mem, depth, cons(vec![3, tail(args), env], kstk))
                }
            } else if (hn == "progn") {
                xa_fev_eval_seq(args, env, fn_map, f1, mem, depth, kstk)
            } else if ((hn == "let") || (hn == "let*")) {
                let bs = head(args);
                let body = tail(args);
                if bs.is_none() {
                    xa_fev_eval_seq(body, env, fn_map, f1, mem, depth, kstk)
                } else {
                    xa_fev_eval(nth(1, head(bs)), env, fn_map, f1, al_wrap((mem - 64)), depth, cons(
                        vec![5, string_downcase(head(head(bs)).to_string()), None, tail(bs), body, env, env, (hn == "let*")],
                        kstk
                    ))
                }
            } else if (hn == "case") {
                xa_fev_eval(head(args), env, fn_map, f1, mem, depth, cons(vec![6, tail(args), env], kstk))
            } else if args.is_none() {
                xa_fev_apply_call(hn, None, fn_map, f1, mem, depth, kstk)
            } else {
                xa_fev_eval(head(args), env, fn_map, f1, mem, depth, cons(vec![7, hn, None, tail(args), env], kstk))
            }
        }
    }
}

/// Bind parallel `let` results `(name . val)` onto `env`.
// local
fn xa_fev_bind_pairs(ps: Val, env: Val) -> Val {
    if ps.is_none() {
        env
    } else {
        xa_fev_bind_pairs(tail(ps), map_put(env, head(head(ps)), tail(head(ps))))
    }
}

/// Apply evaluated call `(hn . vals)` to a pure builtin or helper in `fn-map` with tail-call frame reuse.
// local
fn xa_fev_apply_call(hn: Val, vals: Val, fn_map: Val, fuel: Val, mem: Val, depth: Val, kstk: Val) -> Val {
    if fn_map.contains_key(hn) {
        let hf = fn_map.get(hn);
        let br = xa_fev_bind_hargs(nth(0, hf), nth(1, hf), vals, HashMap::new(), fuel);
        if br.is_none() {
            None
        } else {
            let nenv = head(br);
            let f1 = tail(br);
            let m1 = al_wrap((mem - 64));
            let rty = nth(2, hf);
            let tail_ok = (rty.is_none() || (pairp(kstk) && ((head(head(kstk)) == 8) && (nth(1, head(kstk)) == rty))));
            if (m1 <= 0) {
                None
            } else if (al_truthy(&(tail_ok)) && (kstk.is_none() || (head(head(kstk)) == 8))) {
                xa_fev_eval(nth(3, hf), nenv, fn_map, f1, m1, depth, kstk)
            } else if (depth >= 64) {
                None
            } else {
                xa_fev_eval(nth(3, hf), nenv, fn_map, f1, m1, al_wrap((depth + 1)), cons(vec![8, rty, depth], kstk))
            }
        }
    } else {
        let r = xa_fev_apply_bi(hn, vals, fuel, mem);
        if r.is_none() {
            None
        } else {
            xa_fev_co(nth(1, r), fn_map, nth(2, r), nth(3, r), depth, kstk)
        }
    }
}

/// Continuation dispatcher for `xa-fev-eval`; returns `(list t val rem-fuel rem-mem)` on success or `nil` on fallback.
// local
fn xa_fev_co(val: Val, fn_map: Val, fuel: Val, mem: Val, depth: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        vec![true, val, fuel, mem]
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let k = head(fr);
        if (k == 0) {
            xa_fev_eval((if val.is_none() { nth(2, fr) } else { nth(1, fr) }), nth(3, fr), fn_map, fuel, mem, depth, rem)
        } else if (k == 1) {
            if (!val.is_none()) {
                let cb = nth(1, fr);
                if cb.is_none() {
                    xa_fev_co(val, fn_map, fuel, mem, depth, rem)
                } else {
                    xa_fev_eval_seq(cb, nth(3, fr), fn_map, fuel, mem, depth, rem)
                }
            } else {
                let rc = nth(2, fr);
                if rc.is_none() {
                    xa_fev_co(None, fn_map, fuel, mem, depth, rem)
                } else {
                    let ct = head(head(rc));
                    let cb = tail(head(rc));
                    if (symbolp(ct) &&
                        (string_downcase(ct.to_string()) == "else") &&
                        (!(nth(3, fr)).contains_key("else"))) {
                        xa_fev_eval_seq(cb, nth(3, fr), fn_map, fuel, mem, depth, rem)
                    } else {
                        xa_fev_eval(ct, nth(3, fr), fn_map, fuel, mem, depth, cons(vec![1, cb, tail(rc), nth(3, fr)], rem))
                    }
                }
            }
        } else if (k == 2) {
            if val.is_none() {
                xa_fev_co(None, fn_map, fuel, mem, depth, rem)
            } else {
                let rs = nth(1, fr);
                if tail(rs).is_none() {
                    xa_fev_eval(head(rs), nth(2, fr), fn_map, fuel, mem, depth, rem)
                } else {
                    xa_fev_eval(head(rs), nth(2, fr), fn_map, fuel, mem, depth, cons(vec![2, tail(rs), nth(2, fr)], rem))
                }
            }
        } else if (k == 3) {
            if (!val.is_none()) {
                xa_fev_co(val, fn_map, fuel, mem, depth, rem)
            } else {
                let rs = nth(1, fr);
                if tail(rs).is_none() {
                    xa_fev_eval(head(rs), nth(2, fr), fn_map, fuel, mem, depth, rem)
                } else {
                    xa_fev_eval(head(rs), nth(2, fr), fn_map, fuel, mem, depth, cons(vec![3, tail(rs), nth(2, fr)], rem))
                }
            }
        } else if (k == 4) {
            xa_fev_eval_seq(nth(1, fr), nth(2, fr), fn_map, fuel, mem, depth, rem)
        } else if (k == 5) {
            let is_st = nth(7, fr);
            let td = nth(3, fr);
            let nenv = (if al_truthy(&(is_st)) { map_put(nth(6, fr), nth(1, fr), val) } else { nth(6, fr) });
            let nd = (if al_truthy(&(is_st)) { None } else { cons(cons(nth(1, fr), val), nth(2, fr)) });
            if td.is_none() {
                xa_fev_eval_seq(nth(4, fr), (if al_truthy(&(is_st)) { nenv } else { xa_fev_bind_pairs(reverse(nd), nth(5, fr)) }), fn_map, fuel, mem, depth, rem)
            } else {
                let b = head(td);
                xa_fev_eval(nth(1, b), (if al_truthy(&(is_st)) { nenv } else { nth(5, fr) }), fn_map, fuel, mem, depth, cons(
                    vec![5, string_downcase(head(b).to_string()), nd, tail(td), nth(4, fr), nth(5, fr), nenv, is_st],
                    rem
                ))
            }
        } else if (k == 6) {
            xa_fev_case_step(val, nth(1, fr), nth(2, fr), fn_map, fuel, mem, depth, rem)
        } else if (k == 7) {
            let nd = cons(val, nth(2, fr));
            let td = nth(3, fr);
            if td.is_none() {
                xa_fev_apply_call(nth(1, fr), reverse(nd), fn_map, fuel, mem, depth, rem)
            } else {
                xa_fev_eval(head(td), nth(4, fr), fn_map, fuel, mem, depth, cons(vec![7, nth(1, fr), nd, tail(td), nth(4, fr)], rem))
            }
        } else {
            let f1 = xa_fev_val_ty_fuel(val, nth(1, fr), fuel);
            if (f1 <= 0) {
                None
            } else {
                xa_fev_co(val, fn_map, f1, mem, nth(2, fr), rem)
            }
        }
    }
}

/// Invoke macro `mname` directly on raw unevaluated `args` at gensym id `mid` under step budget `fuel` and allocation
/// byte cap `mem`; returns `(list t expanded-form rem-fuel rem-mem)` on success or `nil` to fall back to sandbox JIT.
pub fn xa_fev_call_macro(mname: Val, args: Val, mid: Val, fenv: Val, fuel: Val, mem: Val) -> Val {
    let fn_map = head(fenv);
    let mac_map = tail(fenv);
    let mspec = mac_map.get(mname);
    if mspec.is_none() {
        None
    } else {
        let menv = xa_fev_bind_margs(nth(0, mspec), nth(1, mspec), args, map_put(HashMap::new(), "__xam_mid", mid));
        if menv.is_none() {
            None
        } else {
            xa_fev_eval(nth(3, mspec), menv, fn_map, fuel, mem, 0, None)
        }
    }
}

