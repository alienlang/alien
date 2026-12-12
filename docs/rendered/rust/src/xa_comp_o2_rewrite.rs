// [Alien pure view (rust) | 98 fns, 0 structs | 0 effectful]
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
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand

/// Explicit-stack symbol collector gathering all existing names in scope so SRA temporaries never collide.
pub fn xa_o2_sra_used_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            xa_o2_sra_used_loop(rem, xa_avl_put(x.to_string(), true, acc))
        } else if pairp(x) {
            xa_o2_sra_used_loop(cons(head(x), cons(tail(x), rem)), acc)
        } else {
            xa_o2_sra_used_loop(rem, acc)
        }
    }
}

/// Initializes the collision-avoidance symbol set for `-O2` scalar replacement of aggregates (SRA).
pub fn xa_o2_sra_used_init(exprs: Val, bnds: Val, kept: Val) -> Val {
    xa_o2_sra_used_loop(vec![exprs, bnds, kept], None)
}

/// Allocates a fresh `__sra_<n>` temporary symbol disjoint from local names, functions, and globals.
pub fn xa_o2_sra_fresh_sym(ctr: Val, used: Val, eshad: Val, funs: Val, globs: Val) -> Val {
    let nm = concat("__sra_", ctr.to_string());
    if ((!((xa_sb_has_p(nm, used)).is_none())) ||
        (!((xa_sb_has_p(nm, eshad)).is_none())) ||
        (!((xa_sb_get(nm, funs)).is_none())) ||
        (!((xa_sb_get(nm, globs)).is_none())) ||
        (!((xa_sb_get(string_downcase(nm), globs)).is_none()))) {
        xa_o2_sra_fresh_sym((ctr + 1), used, eshad, funs, globs)
    } else {
        cons(string_to_symbol(nm), cons((ctr + 1), xa_avl_put(nm, true, used)))
    }
}

/// Allocates one `__sra_<n>` binding per field of a scalar-replaced `cons`, `vec`, or raw struct constructor.
pub fn xa_o2_sra_mk_syms(elems: Val, ctr: Val, used: Val, eshad: Val, funs: Val, globs: Val, syms_acc: Val, rev_bnds: Val) -> Val {
    if elems.is_none() {
        vec![reverse(syms_acc), rev_bnds, ctr, used]
    } else {
        let fr = xa_o2_sra_fresh_sym(ctr, used, eshad, funs, globs);
        let s = head(fr);
        let nctr = head(tail(fr));
        let nused = tail(tail(fr));
        xa_o2_sra_mk_syms(tail(elems), nctr, nused, eshad, funs, globs, cons(s, syms_acc), cons(vec![s, head(elems)], rev_bnds))
    }
}

/// Runs gradual type inference inside the `-O2` AST rewriter using the current `tenv`, `mset`, and `ctxinfo`.
pub fn xa_o2_rw_infer_typ(expr: Val, tenv: Val, mset: Val, ctxinfo: Val) -> Val {
    let typtbl = nth(3, ctxinfo);
    let ftypes = (if typtbl.is_none() { None } else { head(typtbl) });
    let stypes = (if typtbl.is_none() { None } else { head(tail(typtbl)) });
    xa_typ_infer_val(
        expr,
        tenv,
        vec![nth(0, ctxinfo), ftypes, stypes, mset, sym("sound"), nth(1, ctxinfo)]
    )
}

/// Verifies every field expression of a raw-f64/raw-i64 struct has the exact required element type before
/// SRA eliminates its tag check.
pub fn xa_o2_sra_all_typ_p(es: Val, want: Val, tenv: Val, mset: Val, ctxinfo: Val) -> Val {
    if es.is_none() {
        true
    } else if (xa_o2_rw_infer_typ(head(es), tenv, mset, ctxinfo) == want) {
        xa_o2_sra_all_typ_p(tail(es), want, tenv, mset, ctxinfo)
    } else {
        None
    }
}

/// Verifies slot 0 of a raw struct constructor is a constant quoted symbol or symbol before SRA.
pub fn xa_o2_sra_tag_const_p(e: Val) -> Val {
    ((!xa_o2_eq_sym_q(e).is_none()) || symbolp(e))
}

/// Recognizes an SRA-eligible constructor RHS (`cons`, `vec`, or type-verified raw-f64/raw-i64 struct) and
/// returns its layout spec.
pub fn xa_o2_sra_rhs_spec(rhs: Val, shad: Val, rhs_tenv: Val, mset: Val, ctxinfo: Val) -> Val {
    if (pairp(rhs).is_none() || symbolp(head(rhs)).is_none()) {
        None
    } else {
        let hn = head(rhs).to_string();
        let args = tail(rhs);
        if (!((xa_o2_shadowed_p(hn, shad)).is_none())) {
            None
        } else if ((hn == "cons") && (xa_list_len(args) == 2)) {
            vec![sym("cons"), 0, 2, args]
        } else if (hn == "vec") {
            vec![sym("vec"), 0, xa_list_len(args), args]
        } else if (hn == "__xa_raw_f64_struct") {
            let nlen = xa_list_len(args);
            if ((nlen >= 2) &&
                (nlen <= 7) &&
                al_truthy(&(xa_o2_sra_tag_const_p(head(args)))) &&
                al_truthy(&(xa_o2_sra_all_typ_p(tail(args), "f64", rhs_tenv, mset, ctxinfo)))) {
                vec![sym("__xa_raw_f64_struct"), 0, nlen, args]
            } else {
                None
            }
        } else if (hn == "__xa_raw_i64_struct") {
            let nlen = xa_list_len(args);
            if ((nlen >= 2) &&
                (nlen <= 7) &&
                al_truthy(&(xa_o2_sra_tag_const_p(head(args)))) &&
                al_truthy(&(xa_o2_sra_all_typ_p(tail(args), 1, rhs_tenv, mset, ctxinfo)))) {
                vec![sym("__xa_raw_i64_struct"), 0, nlen, args]
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Checks whether a consumer call on an SRA candidate is a statically in-bounds field read, length, or type predicate.
pub fn xa_o2_sra_valid_read_p(kind: Val, minidx: Val, n: Val, elems_or_cnt: Val, hn: Val, args: Val, argc: Val) -> Val {
    if al_eq(kind, sym("cons")) {
        (
            (argc == 1) &&
            ((hn == "car") || ((hn == "cdr") || ((hn == "pairp") || ((hn == "null") || (hn == "not")))))
        )
    } else if ((argc == 1) && ((hn == "vecp") || (hn == "null") || (hn == "not"))) {
        true
    } else if ((argc == 1) && ((hn == "vec-len") || (hn == "len"))) {
        true
    } else if ((argc == 2) && ((hn == "vec-ref") || (hn == "at"))) {
        let ci = nth(1, args);
        (numberp(ci) && ((ci >= minidx) && (ci < elems_or_cnt)))
    } else {
        if (argc == 2) {
            if ((al_eq(kind, sym("__xa_raw_f64_struct")) && (hn == "__xa_raw_f64_ref")) ||
                    (al_eq(kind, sym("__xa_raw_i64_struct")) && (hn == "__xa_raw_i64_ref"))) {
                {
                    let ci = nth(1, args);
                    (numberp(ci) && ((ci >= 1) && (ci < elems_or_cnt)))
                }
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Pushes expressions with `(imm-shad op-shad in-lam)` onto the `-O2` SRA non-escape verifier stack.
pub fn xa_o2_sra_push_check(es: Val, imm: Val, op: Val, in_lam: Val, stk: Val) -> Val {
    if es.is_none() {
        stk
    } else {
        xa_o2_sra_push_check(tail(es), imm, op, in_lam, cons(vec![head(es), imm, op, in_lam], stk))
    }
}

/// Queues all `cond` test and body expressions onto the SRA non-escape check stack.
pub fn xa_o2_sra_push_cond_chk(cls: Val, imm: Val, op: Val, in_lam: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xa_o2_sra_push_cond_chk(tail(cls), imm, op, in_lam, xa_o2_sra_push_check(cl, imm, op, in_lam, stk))
        } else {
            xa_o2_sra_push_cond_chk(tail(cls), imm, op, in_lam, stk)
        }
    }
}

/// Queues all `case` clause bodies onto the SRA non-escape check stack.
pub fn xa_o2_sra_push_case_chk(cls: Val, imm: Val, op: Val, in_lam: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xa_o2_sra_push_case_chk(tail(cls), imm, op, in_lam, xa_o2_sra_push_check(tail(cl), imm, op, in_lam, stk))
        } else {
            xa_o2_sra_push_case_chk(tail(cls), imm, op, in_lam, stk)
        }
    }
}

/// Queues `let*` initializers and body with incrementally updated shadow sets for SRA non-escape checking.
pub fn xa_o2_sra_letstar_chk(bnds: Val, body: Val, imm: Val, op: Val, in_lam: Val, stk: Val) -> Val {
    if bnds.is_none() {
        cons(true, xa_o2_sra_push_check(body, imm, op, in_lam, stk))
    } else {
        let b0 = head(bnds);
        if (pairp(b0).is_none() || symbolp(head(b0)).is_none() || pairp(tail(b0)).is_none()) {
            None
        } else {
            let bnm = head(b0).to_string();
            let nimm = xa_avl_put(bnm, true, imm);
            let nop = xa_avl_put(bnm, true, op);
            xa_o2_sra_letstar_chk(tail(bnds), body, nimm, nop, in_lam, cons(vec![nth(1, b0), imm, op, in_lam], stk))
        }
    }
}

/// Explicit-stack non-escape check proving an aggregate binding is only used in valid non-escaping reads,
/// predicates, or `if` truthiness.
pub fn xa_o2_sra_check_loop(stk: Val, vname: Val, kind: Val, minidx: Val, nlen: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let expr = nth(0, it);
        let imm = nth(1, it);
        let op = nth(2, it);
        let in_lam = nth(3, it);
        if symbolp(expr) {
            if ((expr.to_string() == vname) && (xa_sb_has_p(vname, imm)).is_none()) {
                None
            } else {
                xa_o2_sra_check_loop(rem, vname, kind, minidx, nlen)
            }
        } else if pairp(expr).is_none() {
            xa_o2_sra_check_loop(rem, vname, kind, minidx, nlen)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_o2_sra_check_loop(xa_o2_sra_push_check(expr, imm, op, in_lam, rem), vname, kind, minidx, nlen)
            } else {
                let hn = hd.to_string();
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_o2_sra_check_loop(rem, vname, kind, minidx, nlen)
                } else if ((hn == vname) && (xa_sb_has_p(vname, imm)).is_none()) {
                    None
                } else if (hn == "lambda") {
                    if (pairp(args).is_none() || xa_o2_sc_all_syms_p(head(args)).is_none()) {
                        None
                    } else {
                        let nimm = xa_sym_set_add_list(head(args), imm);
                        let nop = xa_sym_set_add_list(head(args), op);
                        xa_o2_sra_check_loop(xa_o2_sra_push_check(tail(args), nimm, nop, true, rem), vname, kind, minidx, nlen)
                    }
                } else if (hn == "let") {
                    if (pairp(args).is_none() ||
                        pairp(tail(args)).is_none() ||
                        xa_o2_sc_let_bnds_ok_p(head(args)).is_none()) {
                        None
                    } else {
                        let bnds = head(args);
                        let bnames = xa_o2_let_bnd_names(bnds, None);
                        let nimm = xa_sym_set_add_list(bnames, imm);
                        let nop = xa_sym_set_add_list(bnames, op);
                        let s1 = xa_o2_sra_push_check(tail(args), nimm, nop, in_lam, rem);
                        xa_o2_sra_check_loop(xa_o2_sra_push_check(xa_o2_collect_rhss(bnds, None), imm, op, in_lam, s1), vname, kind, minidx, nlen)
                    }
                } else if (hn == "let*") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else {
                        let lr = xa_o2_sra_letstar_chk(head(args), tail(args), imm, op, in_lam, rem);
                        if lr.is_none() {
                            None
                        } else {
                            xa_o2_sra_check_loop(tail(lr), vname, kind, minidx, nlen)
                        }
                    }
                } else if (hn == "mv-let") {
                    if (pairp(args).is_none() ||
                        pairp(tail(args)).is_none() ||
                        pairp(tail(tail(args))).is_none() ||
                        xa_o2_sc_all_syms_p(head(args)).is_none()) {
                        None
                    } else {
                        let nimm = xa_sym_set_add_list(head(args), imm);
                        let nop = xa_sym_set_add_list(head(args), op);
                        let s1 = xa_o2_sra_push_check(tail(tail(args)), nimm, nop, in_lam, rem);
                        xa_o2_sra_check_loop(cons(vec![nth(1, args), imm, op, in_lam], s1), vname, kind, minidx, nlen)
                    }
                } else if (hn == "cond") {
                    xa_o2_sra_check_loop(xa_o2_sra_push_cond_chk(args, imm, op, in_lam, rem), vname, kind, minidx, nlen)
                } else if (hn == "case") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else {
                        xa_o2_sra_check_loop(cons(vec![head(args), imm, op, in_lam], xa_o2_sra_push_case_chk(tail(args), imm, op, in_lam, rem)), vname, kind, minidx, nlen)
                    }
                } else if (hn == "__xa_setq") {
                    if (pairp(args).is_none() || symbolp(head(args)).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else if ((head(args).to_string() == vname) && (xa_sb_has_p(vname, imm)).is_none()) {
                        None
                    } else {
                        xa_o2_sra_check_loop(xa_o2_sra_push_check(tail(args), imm, op, in_lam, rem), vname, kind, minidx, nlen)
                    }
                } else {
                    let argc = xa_list_len(args);
                    if (in_lam.is_none() &&
                        (xa_sb_has_p(vname, imm)).is_none() &&
                        (hn == "if") &&
                        ((argc == 2) || (argc == 3)) &&
                        al_truthy(&(xa_o2_is_var_p(head(args), vname)))) {
                        xa_o2_sra_check_loop(xa_o2_sra_push_check(tail(args), imm, op, in_lam, rem), vname, kind, minidx, nlen)
                    } else if (in_lam.is_none() &&
                        (xa_sb_has_p(vname, imm)).is_none() &&
                        (xa_o2_shadowed_p(hn, op)).is_none() &&
                        pairp(args) &&
                        al_truthy(&(xa_o2_is_var_p(head(args), vname))) &&
                        al_truthy(&(xa_o2_sra_valid_read_p(kind, minidx, nlen, nlen, hn, args, argc)))) {
                        xa_o2_sra_check_loop(rem, vname, kind, minidx, nlen)
                    } else {
                        xa_o2_sra_check_loop(xa_o2_sra_push_check(args, imm, op, in_lam, rem), vname, kind, minidx, nlen)
                    }
                }
            }
        }
    }
}

/// Maps each SRA-eligible read (`car`/`cdr`/`vec-ref`/`len`/`pairp`/`vecp`/`null`) to its replacement scalar
/// temp or constant.
pub fn xa_o2_sra_repl_val(hn: Val, args: Val, kind: Val, nlen: Val, syms: Val) -> Val {
    if al_eq(kind, sym("cons")) {
        if (hn == "car") {
            nth(0, syms)
        } else if (hn == "cdr") {
            nth(1, syms)
        } else if (hn == "pairp") {
            vec![sym("quote"), true]
        } else {
            None
        }
    } else if (hn == "vecp") {
        vec![sym("quote"), true]
    } else if ((hn == "null") || (hn == "not")) {
        None
    } else if ((hn == "vec-len") || (hn == "len")) {
        nlen
    } else {
        nth(nth(1, args), syms)
    }
}

/// Explicit-stack list rewriter replacing reads of a scalar-replaced aggregate with scalar temps or constants.
pub fn xa_o2_sra_rw_list(xs: Val, imm: Val, op: Val, kstk: Val, vname: Val, kind: Val, minidx: Val, nlen: Val, syms: Val) -> Val {
    if xs.is_none() {
        xa_o2_sra_rw_cont(None, kstk, vname, kind, minidx, nlen, syms)
    } else {
        xa_o2_sra_rw_eval(head(xs), imm, op, cons(vec![0, None, tail(xs), imm, op], kstk), vname, kind, minidx, nlen, syms)
    }
}

/// Explicit-stack SRA rewriter processing `case` clause bodies.
pub fn xa_o2_sra_rw_clauses(cls: Val, imm: Val, op: Val, kstk: Val, vname: Val, kind: Val, minidx: Val, nlen: Val, syms: Val) -> Val {
    if cls.is_none() {
        xa_o2_sra_rw_cont(None, kstk, vname, kind, minidx, nlen, syms)
    } else {
        let cl0 = head(cls);
        xa_o2_sra_rw_list(tail(cl0), imm, op, cons(vec![4, None, tail(cls), head(cl0), imm, op], kstk), vname, kind, minidx, nlen, syms)
    }
}

/// Explicit-stack SRA rewriter threading shadow sets across `let*` bindings and body.
pub fn xa_o2_sra_rw_letstar(bnds: Val, body: Val, imm: Val, op: Val, kstk: Val, vname: Val, kind: Val, minidx: Val, nlen: Val, syms: Val) -> Val {
    if bnds.is_none() {
        xa_o2_sra_rw_list(body, imm, op, cons(vec![1, vec![sym("let*"), None]], kstk), vname, kind, minidx, nlen, syms)
    } else {
        let b0 = head(bnds);
        xa_o2_sra_rw_eval(nth(1, b0), imm, op, cons(vec![2, sym("let*"), None, tail(bnds), body, head(b0), imm, op, true], kstk), vname, kind, minidx, nlen, syms)
    }
}

/// Explicit-stack SRA AST rewriter replacing field reads with `__sra_*` temps and `(if v ...)` tests with `(if 't ...)`.
pub fn xa_o2_sra_rw_eval(expr: Val, imm: Val, op: Val, kstk: Val, vname: Val, kind: Val, minidx: Val, nlen: Val, syms: Val) -> Val {
    if pairp(expr).is_none() {
        xa_o2_sra_rw_cont(expr, kstk, vname, kind, minidx, nlen, syms)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd).is_none() {
            xa_o2_sra_rw_list(expr, imm, op, kstk, vname, kind, minidx, nlen, syms)
        } else {
            let hn = hd.to_string();
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_o2_sra_rw_cont(expr, kstk, vname, kind, minidx, nlen, syms)
            } else {
                let argc = xa_list_len(args);
                if ((xa_sb_has_p(vname, imm)).is_none() &&
                    (xa_o2_shadowed_p(hn, op)).is_none() &&
                    pairp(args) &&
                    al_truthy(&(xa_o2_is_var_p(head(args), vname))) &&
                    al_truthy(&(xa_o2_sra_valid_read_p(kind, minidx, nlen, nlen, hn, args, argc)))) {
                    xa_o2_sra_rw_cont(xa_o2_sra_repl_val(hn, args, kind, nlen, syms), kstk, vname, kind, minidx, nlen, syms)
                } else if ((xa_sb_has_p(vname, imm)).is_none() &&
                    (hn == "if") &&
                    ((argc == 2) || (argc == 3)) &&
                    al_truthy(&(xa_o2_is_var_p(head(args), vname)))) {
                    xa_o2_sra_rw_list(tail(args), imm, op, cons(vec![1, vec![sym("if"), vec![sym("quote"), true]]], kstk), vname, kind, minidx, nlen, syms)
                } else if (hn == "let") {
                    let bnds = head(args);
                    if bnds.is_none() {
                        xa_o2_sra_rw_list(tail(args), imm, op, cons(vec![1, vec![hd, None]], kstk), vname, kind, minidx, nlen, syms)
                    } else {
                        let b0 = head(bnds);
                        xa_o2_sra_rw_eval(nth(1, b0), imm, op, cons(vec![2, hd, None, tail(bnds), tail(args), head(b0), imm, op, None], kstk), vname, kind, minidx, nlen, syms)
                    }
                } else if (hn == "let*") {
                    xa_o2_sra_rw_letstar(head(args), tail(args), imm, op, kstk, vname, kind, minidx, nlen, syms)
                } else if (hn == "cond") {
                    if args.is_none() {
                        xa_o2_sra_rw_cont(vec![hd], kstk, vname, kind, minidx, nlen, syms)
                    } else {
                        xa_o2_sra_rw_list(head(args), imm, op, cons(vec![3, None, tail(args), imm, op], cons(vec![1, vec![hd]], kstk)), vname, kind, minidx, nlen, syms)
                    }
                } else if (hn == "case") {
                    xa_o2_sra_rw_eval(head(args), imm, op, cons(vec![5, hd, tail(args), imm, op], kstk), vname, kind, minidx, nlen, syms)
                } else if (hn == "mv-let") {
                    let vars = head(args);
                    let nimm = xa_sym_set_add_list(vars, imm);
                    let nop = xa_sym_set_add_list(vars, op);
                    xa_o2_sra_rw_eval(nth(1, args), imm, op, cons(vec![8, vars, tail(tail(args)), nimm, nop], kstk), vname, kind, minidx, nlen, syms)
                } else if (hn == "lambda") {
                    let nimm = xa_sym_set_add_list(head(args), imm);
                    let nop = xa_sym_set_add_list(head(args), op);
                    xa_o2_sra_rw_list(tail(args), nimm, nop, cons(vec![1, vec![hd, head(args)]], kstk), vname, kind, minidx, nlen, syms)
                } else if (hn == "__xa_setq") {
                    xa_o2_sra_rw_list(tail(args), imm, op, cons(vec![1, vec![hd, head(args)]], kstk), vname, kind, minidx, nlen, syms)
                } else {
                    xa_o2_sra_rw_list(args, imm, op, cons(vec![1, vec![hd]], kstk), vname, kind, minidx, nlen, syms)
                }
            }
        }
    }
}

/// Continuation handler for `xa-o2-sra-rw-eval` rebuilding rewritten forms after scalar replacement.
pub fn xa_o2_sra_rw_cont(val: Val, kstk: Val, vname: Val, kind: Val, minidx: Val, nlen: Val, syms: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let fk = head(fr);
        if (fk == 0) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_o2_sra_rw_cont(reverse(ndone), rem, vname, kind, minidx, nlen, syms)
            } else {
                xa_o2_sra_rw_eval(head(todo), nth(3, fr), nth(4, fr), cons(vec![0, ndone, tail(todo), nth(3, fr), nth(4, fr)], rem), vname, kind, minidx, nlen, syms)
            }
        } else if (fk == 1) {
            xa_o2_sra_rw_cont(xa_append_fast(nth(1, fr), val), rem, vname, kind, minidx, nlen, syms)
        } else if (fk == 2) {
            let hd = nth(1, fr);
            let vsym = nth(5, fr);
            let ndone = cons(vec![vsym, val], nth(2, fr));
            let btodo = nth(3, fr);
            let body = nth(4, fr);
            let cimm = nth(6, fr);
            let cop = nth(7, fr);
            let isstar = nth(8, fr);
            let bnm = (xa_mac_bnd_var(vec![vsym, None])).to_string();
            let nimm = (if al_truthy(&(isstar)) { xa_avl_put(bnm, true, cimm) } else { cimm });
            let nop = (if al_truthy(&(isstar)) { xa_avl_put(bnm, true, cop) } else { cop });
            if btodo.is_none() {
                let rbnds = reverse(ndone);
                let bnames = xa_o2_let_bnd_names(rbnds, None);
                let fimm = (if al_truthy(&(isstar)) { nimm } else { xa_sym_set_add_list(bnames, cimm) });
                let fop = (if al_truthy(&(isstar)) { nop } else { xa_sym_set_add_list(bnames, cop) });
                xa_o2_sra_rw_list(body, fimm, fop, cons(vec![1, vec![hd, rbnds]], rem), vname, kind, minidx, nlen, syms)
            } else {
                let bn = head(btodo);
                xa_o2_sra_rw_eval(nth(1, bn), nimm, nop, cons(vec![2, hd, ndone, tail(btodo), body, head(bn), nimm, nop, isstar], rem), vname, kind, minidx, nlen, syms)
            }
        } else if (fk == 3) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_o2_sra_rw_cont(reverse(ndone), rem, vname, kind, minidx, nlen, syms)
            } else {
                xa_o2_sra_rw_list(head(todo), nth(3, fr), nth(4, fr), cons(vec![3, ndone, tail(todo), nth(3, fr), nth(4, fr)], rem), vname, kind, minidx, nlen, syms)
            }
        } else if (fk == 4) {
            let ncl = cons(nth(3, fr), val);
            let ndone = cons(ncl, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_o2_sra_rw_cont(reverse(ndone), rem, vname, kind, minidx, nlen, syms)
            } else {
                let nxt = head(todo);
                xa_o2_sra_rw_list(tail(nxt), nth(4, fr), nth(5, fr), cons(vec![4, ndone, tail(todo), head(nxt), nth(4, fr), nth(5, fr)], rem), vname, kind, minidx, nlen, syms)
            }
        } else if (fk == 5) {
            xa_o2_sra_rw_clauses(nth(2, fr), nth(3, fr), nth(4, fr), cons(vec![1, vec![nth(1, fr), val]], rem), vname, kind, minidx, nlen, syms)
        } else {
            xa_o2_sra_rw_list(nth(2, fr), nth(3, fr), nth(4, fr), cons(vec![1, vec![sym("mv-let"), nth(1, fr), val]], rem), vname, kind, minidx, nlen, syms)
        }
    }
}

/// Attempts `-O2` SRA on a `cons`/`vec`/raw-struct binding: checks non-escape, allocates scalar temps, and
/// rewrites all reads.
pub fn xa_o2_try_sra(vname: Val, rhs: Val, scope: Val, allb: Val, kept: Val, mset: Val, globs: Val, rhs_shad: Val, body_shad: Val, rhs_tenv: Val, ctxinfo: Val) -> Val {
    if (!((xa_sb_has_p(vname, mset)).is_none())) {
        None
    } else {
        let sp = xa_o2_sra_rhs_spec(rhs, rhs_shad, rhs_tenv, mset, ctxinfo);
        if sp.is_none() {
            None
        } else {
            let kind = nth(0, sp);
            let minidx = nth(1, sp);
            let nlen = nth(2, sp);
            let elems = nth(3, sp);
            if (xa_o2_sra_check_loop(xa_o2_sra_push_check(scope, None, body_shad, None, None), vname, kind, minidx, nlen)).is_none() {
                None
            } else {
                let used = xa_o2_sra_used_init(scope, allb, kept);
                let funs = (if ctxinfo.is_none() { None } else { nth(1, ctxinfo) });
                let mk = xa_o2_sra_mk_syms(elems, 0, used, body_shad, funs, globs, None, None);
                let syms = nth(0, mk);
                let rev_bnds_2 = nth(1, mk);
                let rw = xa_o2_sra_rw_list(scope, None, body_shad, None, vname, kind, minidx, nlen, syms);
                cons(rev_bnds_2, rw)
            }
        }
    }
}

/// Wrapper invoking `xa-o2-strict-fixnum-p` inside the `-O2` AST rewriter from `ctxinfo`.
pub fn xa_o2_rw_strict_fixnum_p(expr: Val, sfenv: Val, shad: Val, tenv: Val, mset: Val, ctxinfo: Val) -> Val {
    let curfn = nth(0, ctxinfo);
    let funs = nth(1, ctxinfo);
    let typtbl = nth(3, ctxinfo);
    let totalset = xa_nth_safe(4, ctxinfo);
    let globs = xa_nth_safe(7, ctxinfo);
    let ftypes = (if typtbl.is_none() { None } else { head(typtbl) });
    let stypes = (if typtbl.is_none() { None } else { head(tail(typtbl)) });
    let tstate = vec![curfn, ftypes, stypes, mset, sym("sound"), funs];
    xa_o2_strict_fixnum_p(expr, sfenv, shad, tenv, tstate, totalset, globs)
}

/// Evaluates sound gradual types for each element of a `(vec ...)` constructor expression.
pub fn xa_o2_rw_elem_types_loop(xs: Val, tenv: Val, mset: Val, ctxinfo: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_o2_rw_elem_types_loop(tail(xs), tenv, mset, ctxinfo, cons(xa_o2_rw_infer_typ(head(xs), tenv, mset, ctxinfo), acc))
    }
}

/// Returns the list of sound element types when `rhs` is an unshadowed `(vec ...)` constructor, else nil.
pub fn xa_o2_rw_vec_elem_types(rhs: Val, shad: Val, tenv: Val, mset: Val, ctxinfo: Val) -> Val {
    if (pairp(rhs) &&
        symbolp(head(rhs)) &&
        (head(rhs).to_string() == "vec") &&
        (xa_o2_shadowed_p("vec", shad)).is_none() &&
        pairp(tail(rhs))) {
        xa_o2_rw_elem_types_loop(tail(rhs), tenv, mset, ctxinfo, None)
    } else {
        None
    }
}

/// Extends `cvenv` across parallel `let` bindings with sound `(vec ...)` element types for unmutated, non-duplicate bindings.
pub fn xa_o2_rw_bind_let_cvenv(rbnds: Val, allb: Val, oshad: Val, otenv: Val, ocv: Val, mset: Val, ctxinfo: Val, acc: Val) -> Val {
    if rbnds.is_none() {
        acc
    } else {
        let b = head(rbnds);
        let bnm = xa_mac_bnd_var(b).to_string();
        let cv = if ((!((xa_sb_has_p(bnm, mset)).is_none())) || (xa_o2_bce_count_bnd(allb, bnm, 0) > 1)) {
            None
        } else {
            xa_o2_rw_vec_elem_types(nth(1, b), oshad, otenv, mset, ctxinfo)
        };
        xa_o2_rw_bind_let_cvenv(tail(rbnds), allb, oshad, otenv, ocv, mset, ctxinfo, xa_avl_put(bnm, cv, acc))
    }
}

/// Extends `tenv` across parallel `let` bindings with inferred types of unmutated RHSs.
pub fn xa_o2_rw_bind_let_tenv(rbnds: Val, otenv: Val, mset: Val, ctxinfo: Val, acc: Val) -> Val {
    if rbnds.is_none() {
        acc
    } else {
        let b = head(rbnds);
        let bnm = xa_mac_bnd_var(b).to_string();
        let bt = if (!((xa_sb_has_p(bnm, mset)).is_none())) {
            0
        } else {
            xa_o2_rw_infer_typ(nth(1, b), otenv, mset, ctxinfo)
        };
        xa_o2_rw_bind_let_tenv(tail(rbnds), otenv, mset, ctxinfo, xa_avl_put(bnm, bt, acc))
    }
}

/// Extends `sfenv` across parallel `let` bindings with strict-fixnum proofs for unmutated, non-duplicate bindings.
pub fn xa_o2_rw_bind_let_sfenv(rbnds: Val, allb: Val, oshad: Val, otenv: Val, osf: Val, mset: Val, ctxinfo: Val, acc: Val) -> Val {
    if rbnds.is_none() {
        acc
    } else {
        let b = head(rbnds);
        let bnm = xa_mac_bnd_var(b).to_string();
        let ok = if ((!((xa_sb_has_p(bnm, mset)).is_none())) || (xa_o2_bce_count_bnd(allb, bnm, 0) > 1)) {
            None
        } else {
            xa_o2_rw_strict_fixnum_p(nth(1, b), osf, oshad, otenv, mset, ctxinfo)
        };
        xa_o2_rw_bind_let_sfenv(tail(rbnds), allb, oshad, otenv, osf, mset, ctxinfo, xa_avl_put(bnm, (if al_truthy(&(ok)) { true } else { None }), acc))
    }
}

/// Bottom-up `-O2` optimizer for parallel `let`: tries SRA, slice sinking, copy prop, CSE, and trap-free DCE
/// per binding.
pub fn xa_o2_simplify_let_loop(bnds: Val, allb: Val, idx: Val, body: Val, mset: Val, globs: Val, shad: Val, bshad: Val, otenv: Val, osf: Val, ctxinfo: Val, kept: Val) -> Val {
    if bnds.is_none() {
        let rk = reverse(kept);
        if rk.is_none() {
            xa_o2_wrap_body_exprs(body)
        } else {
            cons(sym("let"), cons(rk, body))
        }
    } else {
        let b = head(bnds);
        let vname = xa_mac_bnd_var(b).to_string();
        let rhs = nth(1, b);
        let keep = (if pairp(head(b)) { true } else { xa_o2_let_other_binds_p(allb, idx, 0, vname) });
        let sra = if al_truthy(&(keep)) {
            None
        } else {
            xa_o2_try_sra(vname, rhs, body, allb, kept, mset, globs, shad, bshad, otenv, ctxinfo)
        };
        if (!sra.is_none()) {
            xa_o2_simplify_let_loop(tail(bnds), allb, (idx + 1), tail(sra), mset, globs, shad, bshad, otenv, osf, ctxinfo, xa_append_fast(head(sra), kept))
        } else {
            let sl = if (keep.is_none() && al_truthy(&(xa_o2_all_trapfree_pure_rhss_p(tail(bnds), shad)))) {
                xa_o2_slice_call_p(rhs)
            } else {
                None
            };
            let rw = if (sl.is_none() ||
                    al_truthy(&(xa_o2_let_other_binds_p(allb, idx, 0, vname))) ||
                    al_truthy(&(xa_o2_let_other_binds_p(allb, idx, 0, xa_o2_imm_name(nth(0, sl))))) ||
                    al_truthy(&(xa_o2_let_other_binds_p(allb, idx, 0, xa_o2_imm_name(nth(1, sl))))) ||
                    al_truthy(&(xa_o2_let_other_binds_p(allb, idx, 0, xa_o2_imm_name(nth(2, sl)))))) {
                None
            } else {
                xa_o2_try_sink_slice(vname, rhs, body, mset, globs, shad, bshad)
            };
            if (!rw.is_none()) {
                xa_o2_simplify_let_loop(tail(bnds), allb, (idx + 1), rw, mset, globs, shad, bshad, otenv, osf, ctxinfo, kept)
            } else {
                let cp = if (al_truthy(&(keep)) || al_truthy(&(xa_o2_uniq_sym_p(rhs, ctxinfo)))) {
                    None
                } else {
                    xa_o2_try_copy_prop_let(vname, rhs, allb, idx, body, mset, globs, xa_sb_has_p("t", shad), shad)
                };
                if (!cp.is_none()) {
                    xa_o2_simplify_let_loop(tail(bnds), allb, (idx + 1), tail(cp), mset, globs, shad, bshad, otenv, osf, ctxinfo, kept)
                } else {
                    let cse = if al_truthy(&(keep)) {
                        None
                    } else {
                        xa_o2_try_cse_in(vname, rhs, body, allb, idx, None, shad, otenv, mset, globs, ctxinfo)
                    };
                    if (!cse.is_none()) {
                        xa_o2_simplify_let_loop(tail(bnds), allb, (idx + 1), cse, mset, globs, shad, bshad, otenv, osf, ctxinfo, cons(b, kept))
                    } else if (keep.is_none() &&
                        (xa_sb_has_p(vname, mset)).is_none() &&
                        al_truthy(&(xa_o2_tf_pure_in_p(rhs, shad, otenv, osf, mset, ctxinfo))) &&
                        (xa_exprs_use_var_p(body, vname)).is_none()) {
                        xa_o2_simplify_let_loop(tail(bnds), allb, (idx + 1), body, mset, globs, shad, bshad, otenv, osf, ctxinfo, kept)
                    } else {
                        xa_o2_simplify_let_loop(tail(bnds), allb, (idx + 1), body, mset, globs, shad, bshad, otenv, osf, ctxinfo, cons(b, kept))
                    }
                }
            }
        }
    }
}

/// Bottom-up `-O2` optimizer for `let*` (right-to-left): tries SRA, slice sinking, copy prop, CSE, and trap-free DCE.
pub fn xa_o2_simplify_letstar_loop(rbnds: Val, renvs: Val, curbody: Val, kept: Val, mset: Val, globs: Val, ctxinfo: Val) -> Val {
    if rbnds.is_none() {
        if kept.is_none() {
            xa_o2_wrap_body_exprs(curbody)
        } else {
            cons(sym("let*"), cons(kept, curbody))
        }
    } else {
        let b = head(rbnds);
        let env = head(renvs);
        let vname = xa_mac_bnd_var(b).to_string();
        let rhs = nth(1, b);
        let scope = (if kept.is_none() { curbody } else { vec![cons(sym("let*"), cons(kept, curbody))] });
        let shad = nth(0, env);
        let rhs_tenv = nth(1, env);
        let rhs_sfenv = nth(2, env);
        let sra = if pairp(head(b)) {
            None
        } else {
            xa_o2_try_sra(vname, rhs, scope, rbnds, kept, mset, globs, shad, shad, rhs_tenv, ctxinfo)
        };
        if (!sra.is_none()) {
            xa_o2_simplify_letstar_loop(tail(rbnds), tail(renvs), tail(sra), reverse(head(sra)), mset, globs, ctxinfo)
        } else {
            let rw = if pairp(head(b)) {
                None
            } else {
                xa_o2_try_sink_slice(vname, rhs, scope, mset, globs, shad, shad)
            };
            if (!rw.is_none()) {
                xa_o2_simplify_letstar_loop(tail(rbnds), tail(renvs), rw, None, mset, globs, ctxinfo)
            } else {
                let cp = if (pairp(head(b)) || al_truthy(&(xa_o2_uniq_sym_p(rhs, ctxinfo)))) {
                    None
                } else {
                    xa_o2_try_copy_prop_letstar(vname, rhs, scope, mset, globs, xa_sb_has_p("t", shad), shad)
                };
                if (!cp.is_none()) {
                    xa_o2_simplify_letstar_loop(tail(rbnds), tail(renvs), tail(cp), None, mset, globs, ctxinfo)
                } else {
                    let cse = if pairp(head(b)) {
                        None
                    } else {
                        xa_o2_try_cse_in(vname, rhs, scope, rbnds, 0, true, shad, rhs_tenv, mset, globs, ctxinfo)
                    };
                    if (!cse.is_none()) {
                        if kept.is_none() {
                            xa_o2_simplify_letstar_loop(tail(rbnds), tail(renvs), cse, vec![b], mset, globs, ctxinfo)
                        } else {
                            xa_o2_simplify_letstar_loop(tail(rbnds), tail(renvs), tail(tail(head(cse))), cons(b, head(tail(head(cse)))), mset, globs, ctxinfo)
                        }
                    } else if (pairp(head(b)).is_none() &&
                        (xa_sb_has_p(vname, mset)).is_none() &&
                        al_truthy(&(xa_o2_tf_pure_in_p(rhs, shad, rhs_tenv, rhs_sfenv, mset, ctxinfo))) &&
                        (xa_exprs_use_var_p(scope, vname)).is_none()) {
                        xa_o2_simplify_letstar_loop(tail(rbnds), tail(renvs), curbody, kept, mset, globs, ctxinfo)
                    } else {
                        xa_o2_simplify_letstar_loop(tail(rbnds), tail(renvs), curbody, cons(b, kept), mset, globs, ctxinfo)
                    }
                }
            }
        }
    }
}

/// Dispatches `-O2` binding-level simplification for `let` vs `let*`, reusing precomputed reversed `let*` env snapshots.
pub fn xa_o2_simplify_let_with(hd: Val, bnds: Val, rbnds: Val, renvs: Val, body: Val, mset: Val, globs: Val, shad: Val, otenv: Val, osf: Val, ctxinfo: Val) -> Val {
    if (hd.to_string() == "let*") {
        xa_o2_simplify_letstar_loop(rbnds, renvs, body, None, mset, globs, ctxinfo)
    } else {
        let bshad = xa_sym_set_add_list(xa_o2_let_bnd_names(bnds, None), shad);
        xa_o2_simplify_let_loop(bnds, bnds, 0, body, mset, globs, shad, bshad, otenv, osf, ctxinfo, None)
    }
}

/// Explicit-stack list driver for `-O2` bottom-up AST simplification and constructor expansion.
pub fn xa_o2_rw_list(xs: Val, shad: Val, tenv: Val, sfenv: Val, cvenv: Val, kstk: Val, mset: Val, globs: Val, ctxinfo: Val) -> Val {
    if xs.is_none() {
        xa_o2_rw_cont(None, kstk, mset, globs, ctxinfo)
    } else {
        xa_o2_rw_eval(head(xs), shad, tenv, sfenv, cvenv, cons(vec![0, None, tail(xs), shad, tenv, sfenv, cvenv], kstk), mset, globs, ctxinfo)
    }
}

/// Explicit-stack rewriter simplifying `case` clause bodies while preserving key datums.
pub fn xa_o2_rw_clauses(cls: Val, shad: Val, tenv: Val, sfenv: Val, cvenv: Val, kstk: Val, mset: Val, globs: Val, ctxinfo: Val) -> Val {
    if cls.is_none() {
        xa_o2_rw_cont(None, kstk, mset, globs, ctxinfo)
    } else {
        let cl0 = head(cls);
        xa_o2_rw_list(tail(cl0), shad, tenv, sfenv, cvenv, cons(vec![4, None, tail(cls), head(cl0), shad, tenv, sfenv, cvenv], kstk), mset, globs, ctxinfo)
    }
}

/// Explicit-stack `-O2` rewriter evaluating `let`/`let*` RHSs and threading updated `shad`, `tenv`, `sfenv`, and `cvenv`.
pub fn xa_o2_rw_let(hd: Val, args: Val, shad: Val, tenv: Val, sfenv: Val, cvenv: Val, kstk: Val, mset: Val, globs: Val, ctxinfo: Val) -> Val {
    let bnds = head(args);
    let body = tail(args);
    if bnds.is_none() {
        xa_o2_rw_list(body, shad, tenv, sfenv, cvenv, cons(vec![9, hd, None, shad, tenv, sfenv, None, None], kstk), mset, globs, ctxinfo)
    } else {
        let b0 = head(bnds);
        let isstar = al_eq(hd, sym("let*"));
        xa_o2_rw_eval(nth(1, b0), shad, tenv, sfenv, cvenv, cons(
            vec![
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
    }
}

/// Explicit-stack `-O2` rewriter simplifying every test and body expression of a `cond` form.
pub fn xa_o2_rw_cond(hd: Val, args: Val, shad: Val, tenv: Val, sfenv: Val, cvenv: Val, kstk: Val, mset: Val, globs: Val, ctxinfo: Val) -> Val {
    if args.is_none() {
        xa_o2_rw_cont(vec![hd], kstk, mset, globs, ctxinfo)
    } else {
        xa_o2_rw_list(head(args), shad, tenv, sfenv, cvenv, cons(vec![3, None, tail(args), shad, tenv, sfenv, cvenv], kstk), mset, globs, ctxinfo)
    }
}

/// Core explicit-stack `-O2` bottom-up AST rewriter dispatching special forms, shadowing, and simplification.
pub fn xa_o2_rw_eval(expr: Val, shad: Val, tenv: Val, sfenv: Val, cvenv: Val, kstk: Val, mset: Val, globs: Val, ctxinfo: Val) -> Val {
    if pairp(expr).is_none() {
        xa_o2_rw_cont(expr, kstk, mset, globs, ctxinfo)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd).is_none() {
            xa_o2_rw_list(expr, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo)
        } else {
            let __xar_case_k = hd;
            if __xar_case_k == sym("quote") {
                xa_o2_rw_cont(expr, kstk, mset, globs, ctxinfo)
            } else if __xar_case_k == sym("let") || __xar_case_k == sym("let*") {
                xa_o2_rw_let(hd, args, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo)
            } else if __xar_case_k == sym("cond") {
                xa_o2_rw_cond(hd, args, shad, tenv, sfenv, cvenv, kstk, mset, globs, ctxinfo)
            } else if __xar_case_k == sym("mv-let") {
                xa_o2_rw_eval(nth(1, args), shad, tenv, sfenv, cvenv, cons(
                    vec![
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
            } else if __xar_case_k == sym("lambda") {
                let nshad = xa_sym_set_add_list(head(args), shad);
                let ntenv = xa_typ_env_shadow(head(args), tenv);
                let nsf = xa_o2_sfenv_shadow(head(args), sfenv);
                let ncv = xa_o2_sfenv_shadow(head(args), cvenv);
                xa_o2_rw_list(tail(args), nshad, ntenv, nsf, ncv, cons(vec![1, vec![hd, head(args)]], kstk), mset, globs, ctxinfo)
            } else if __xar_case_k == sym("case") {
                xa_o2_rw_eval(head(args), shad, tenv, sfenv, cvenv, cons(vec![5, hd, tail(args), shad, tenv, sfenv, cvenv], kstk), mset, globs, ctxinfo)
            } else {
                let hn = hd.to_string();
                if ((hn.len() > 0) && (al_at(hn, 0) == 95)) {
                    if (hn == "__xa_vec_lit") {
                        xa_o2_rw_cont(expr, kstk, mset, globs, ctxinfo)
                    } else if (hn == "__xa_setq") {
                        xa_o2_rw_list(tail(args), shad, tenv, sfenv, cvenv, cons(vec![1, vec![hd, head(args)]], kstk), mset, globs, ctxinfo)
                    } else {
                        if (args.is_none() ||
                            (pairp(head(args)).is_none() &&
                                (tail(args).is_none() || ((pairp(nth(1, args))).is_none() && tail(tail(args)).is_none())))) {
                            let c1 = xa_o2_simplify_call(hd, args, shad);
                            let exp = if (pairp(c1) && al_eq(head(c1), hd)) {
                                xa_o2_try_expand_ctor_call(hn, args, shad, ctxinfo, tenv, cvenv, mset)
                            } else {
                                None
                            };
                            xa_o2_rw_cont((if exp.is_none() { c1 } else { tail(exp) }), kstk, mset, globs, ctxinfo)
                        } else {
                            xa_o2_rw_list(args, shad, tenv, sfenv, cvenv, cons(vec![8, hd, shad, tenv, cvenv], kstk), mset, globs, ctxinfo)
                        }
                    }
                } else if (args.is_none() ||
                    (pairp(head(args)).is_none() &&
                        (tail(args).is_none() || ((pairp(nth(1, args))).is_none() && tail(tail(args)).is_none())))) {
                    let c1 = xa_o2_simplify_call(hd, args, shad);
                    let exp = if (pairp(c1) && al_eq(head(c1), hd)) {
                        xa_o2_try_expand_ctor_call(hn, args, shad, ctxinfo, tenv, cvenv, mset)
                    } else {
                        None
                    };
                    xa_o2_rw_cont((if exp.is_none() { c1 } else { tail(exp) }), kstk, mset, globs, ctxinfo)
                } else {
                    xa_o2_rw_list(args, shad, tenv, sfenv, cvenv, cons(vec![8, hd, shad, tenv, cvenv], kstk), mset, globs, ctxinfo)
                }
            }
        }
    }
}

/// Continuation handler for `xa-o2-rw-eval` applying call simplification, ctor expansion, `let`/`mv-let`/`case` folding.
pub fn xa_o2_rw_cont(val: Val, kstk: Val, mset: Val, globs: Val, ctxinfo: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = fr[0];
        match kind {
            0 => {
                let ndone = cons(val, fr[1]);
                let todo = fr[2];
                if todo.is_none() {
                    xa_o2_rw_cont(reverse(ndone), rem, mset, globs, ctxinfo)
                } else {
                    xa_o2_rw_eval(head(todo), fr[3], fr[4], fr[5], fr[6], cons(vec![0, ndone, tail(todo), fr[3], fr[4], fr[5], fr[6]], rem), mset, globs, ctxinfo)
                }
            }
            1 => {
                xa_o2_rw_cont(xa_append_fast(fr[1], val), rem, mset, globs, ctxinfo)
            }
            2 => {
                let hd = fr[1];
                let vsym = fr[5];
                let ndone = cons(vec![vsym, val], fr[2]);
                let btodo = fr[3];
                let body = fr[4];
                let cshad = fr[6];
                let isstar = fr[7];
                let oshad = fr[8];
                let ctenv = fr[9];
                let otenv = fr[10];
                let csf = fr[11];
                let osf = fr[12];
                let ccv = fr[13];
                let ocv = fr[14];
                let renvs = fr[15];
                let nrenvs = (if al_truthy(&(isstar)) { cons(vec![cshad, ctenv, csf], renvs) } else { renvs });
                let bnm = (if al_truthy(&(isstar)) { (xa_mac_bnd_var(vec![vsym, None])).to_string() } else { None });
                let inm = (if al_truthy(&(isstar)) { (!((xa_sb_has_p(bnm, mset)).is_none())) } else { None });
                let nshad = (if al_truthy(&(isstar)) { xa_avl_put(bnm, true, cshad) } else { cshad });
                let ntenv = if al_truthy(&(isstar)) {
                    xa_avl_put(
                        bnm,
                        (if al_truthy(&(inm)) { 0 } else { xa_o2_rw_infer_typ(val, ctenv, mset, ctxinfo) }),
                        ctenv
                    )
                } else {
                    ctenv
                };
                let nsf = if al_truthy(&(isstar)) {
                    xa_avl_put(
                        bnm,
                        if (inm.is_none() && al_truthy(&(xa_o2_rw_strict_fixnum_p(val, csf, cshad, ctenv, mset, ctxinfo)))) {
                            true
                        } else {
                            None
                        },
                        csf
                    )
                } else {
                    csf
                };
                let ncv = if al_truthy(&(isstar)) {
                    xa_avl_put(
                        bnm,
                        if al_truthy(&(inm)) {
                            None
                        } else {
                            xa_o2_rw_vec_elem_types(val, cshad, ctenv, mset, ctxinfo)
                        },
                        ccv
                    )
                } else {
                    ccv
                };
                if btodo.is_none() {
                    let rbnds = (if al_truthy(&(isstar)) { None } else { reverse(ndone) });
                    let fshad = if al_truthy(&(isstar)) {
                        nshad
                    } else {
                        xa_sym_set_add_list(xa_o2_let_bnd_names(rbnds, None), cshad)
                    };
                    let ftenv = if al_truthy(&(isstar)) {
                        ntenv
                    } else {
                        xa_o2_rw_bind_let_tenv(rbnds, otenv, mset, ctxinfo, otenv)
                    };
                    let fsf = if al_truthy(&(isstar)) {
                        nsf
                    } else {
                        xa_o2_rw_bind_let_sfenv(rbnds, rbnds, oshad, otenv, osf, mset, ctxinfo, osf)
                    };
                    let fcv = if al_truthy(&(isstar)) {
                        ncv
                    } else {
                        xa_o2_rw_bind_let_cvenv(rbnds, rbnds, oshad, otenv, ocv, mset, ctxinfo, ocv)
                    };
                    xa_o2_rw_list(body, fshad, ftenv, fsf, fcv, cons(vec![9, hd, rbnds, oshad, otenv, osf, ndone, nrenvs], rem), mset, globs, ctxinfo)
                } else {
                    let bn = head(btodo);
                    xa_o2_rw_eval(nth(1, bn), nshad, ntenv, nsf, ncv, cons(
                        vec![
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
                }
            }
            3 => {
                let ndone = cons(val, fr[1]);
                let todo = fr[2];
                if todo.is_none() {
                    xa_o2_rw_cont(cons(sym("cond"), reverse(ndone)), rem, mset, globs, ctxinfo)
                } else {
                    xa_o2_rw_list(head(todo), fr[3], fr[4], fr[5], fr[6], cons(vec![3, ndone, tail(todo), fr[3], fr[4], fr[5], fr[6]], rem), mset, globs, ctxinfo)
                }
            }
            4 => {
                let ncl = cons(fr[3], val);
                let ndone = cons(ncl, fr[1]);
                let todo = fr[2];
                if todo.is_none() {
                    xa_o2_rw_cont(reverse(ndone), rem, mset, globs, ctxinfo)
                } else {
                    let nxt = head(todo);
                    xa_o2_rw_list(tail(nxt), fr[4], fr[5], fr[6], fr[7], cons(vec![4, ndone, tail(todo), head(nxt), fr[4], fr[5], fr[6], fr[7]], rem), mset, globs, ctxinfo)
                }
            }
            5 => {
                xa_o2_rw_clauses(fr[2], fr[3], fr[4], fr[5], fr[6], cons(vec![10, fr[1], val, fr[3]], rem), mset, globs, ctxinfo)
            }
            6 => {
                xa_o2_rw_list(fr[2], fr[3], fr[4], fr[5], fr[6], cons(vec![7, fr[1], val], rem), mset, globs, ctxinfo)
            }
            7 => {
                xa_o2_rw_cont(xa_o2_simplify_mvlet(fr[1], fr[2], val), rem, mset, globs, ctxinfo)
            }
            8 => {
                let hd = fr[1];
                let shad = fr[2];
                let c1 = xa_o2_simplify_call(hd, val, shad);
                let exp = if (pairp(c1) && al_eq(head(c1), hd)) {
                    xa_o2_try_expand_ctor_call(hd.to_string(), val, shad, ctxinfo, fr[3], fr[4], mset)
                } else {
                    None
                };
                xa_o2_rw_cont((if exp.is_none() { c1 } else { tail(exp) }), rem, mset, globs, ctxinfo)
            }
            9 => {
                xa_o2_rw_cont(xa_o2_simplify_let_with(fr[1], fr[2], fr[6], fr[7], val, mset, globs, fr[3], fr[4], fr[5], ctxinfo), rem, mset, globs, ctxinfo)
            }
            _ => {
                xa_o2_rw_cont(xa_o2_simplify_case(fr[1], fr[2], val, fr[3]), rem, mset, globs, ctxinfo)
            }
        }
    }
}

/// Looks up a symbol's 0-based positional index in a constructor/accessor parameter list.
pub fn xa_o2_ctor_param_idx(s: Val, params: Val, idx: Val) -> Val {
    if params.is_none() {
        None
    } else if (s.to_string() == head(params).to_string()) {
        idx
    } else {
        xa_o2_ctor_param_idx(s, tail(params), (idx + 1))
    }
}

/// Explicit-stack parameter-to-argument substitution used when inlining generated struct/ADT constructors
/// and predicates.
pub fn xa_o2_ctor_subst_eval(expr: Val, params: Val, args: Val, kstk: Val) -> Val {
    if symbolp(expr) {
        let pi = xa_o2_ctor_param_idx(expr, params, 0);
        xa_o2_ctor_subst_cont((if pi.is_none() { expr } else { nth(pi, args) }), kstk, params, args)
    } else if pairp(expr).is_none() {
        xa_o2_ctor_subst_cont(expr, kstk, params, args)
    } else {
        let hd = head(expr);
        if (symbolp(hd) && ((hd.to_string() == "quote") || (hd.to_string() == "__xa_vec_lit"))) {
            xa_o2_ctor_subst_cont(expr, kstk, params, args)
        } else {
            xa_o2_ctor_subst_list(expr, kstk, params, args)
        }
    }
}

/// Explicit-stack list helper substituting constructor parameters across subexpressions.
pub fn xa_o2_ctor_subst_list(xs: Val, kstk: Val, params: Val, args: Val) -> Val {
    if xs.is_none() {
        xa_o2_ctor_subst_cont(None, kstk, params, args)
    } else {
        xa_o2_ctor_subst_eval(head(xs), params, args, cons(vec![None, tail(xs)], kstk))
    }
}

/// Continuation step of `xa-o2-ctor-subst-eval` rebuilding substituted lists.
pub fn xa_o2_ctor_subst_cont(val: Val, kstk: Val, params: Val, args: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let ndone = cons(val, head(fr));
        let todo = nth(1, fr);
        if todo.is_none() {
            xa_o2_ctor_subst_cont(reverse(ndone), rem, params, args)
        } else {
            xa_o2_ctor_subst_eval(head(todo), params, args, cons(vec![ndone, tail(todo)], rem))
        }
    }
}

/// Recognizes a 1-arg `(quote sym)` expression (struct tag marker).
pub fn xa_o2_quoted_sym_p(e: Val) -> Val {
    (
        pairp(e) &&
        (
            symbolp(head(e)) &&
            (
                (head(e).to_string() == "quote") &&
                (pairp(tail(e)) && (tail(tail(e)).is_none() && symbolp(nth(1, e))))
            )
        )
    )
}

/// Recognizes a unary call `(fnm pname)` inside generated struct/ADT predicate and accessor bodies.
pub fn xa_o2_var_call1_p(e: Val, fnm: Val, pname: Val) -> Val {
    if pairp(e) {
        if symbolp(head(e)) {
            if (head(e).to_string() == fnm) {
                if pairp(tail(e)) {
                    (if tail(tail(e)).is_none() { xa_o2_is_var_p(nth(1, e), pname) } else { None })
                } else {
                    None
                }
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

/// Recognizes `(vec-ref pname 0)` reading the discriminant tag slot inside generated predicate/accessor bodies.
pub fn xa_o2_vec_ref0_p(e: Val, pname: Val) -> Val {
    if pairp(e) {
        if symbolp(head(e)) {
            if (head(e).to_string() == "vec-ref") {
                if (xa_list_len(tail(e)) == 2) {
                    (if al_truthy(&(xa_o2_is_var_p(nth(1, e), pname))) { (nth(2, e) == 0) } else { None })
                } else {
                    None
                }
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

/// Verifies a struct/ADT constructor body passes tag slot 0 followed by formal parameters in exact order.
pub fn xa_o2_ctor_direct_elems_p(xs: Val, params: Val, idx: Val) -> Val {
    if xs.is_none() {
        params.is_none()
    } else {
        let x = head(xs);
        if ((idx == 0) && (numberp(x) || al_truthy(&(xa_o2_quoted_sym_p(x))))) {
            xa_o2_ctor_direct_elems_p(tail(xs), params, (idx + 1))
        } else if (pairp(params) && symbolp(x) && (x.to_string() == head(params).to_string())) {
            xa_o2_ctor_direct_elems_p(tail(xs), tail(params), (idx + 1))
        } else {
            None
        }
    }
}

/// Verifies a call-site argument statically matches a constructor/accessor parameter's exact gradual type
/// before inlining.
pub fn xa_o2_ctor_arg_match_p(arg: Val, pt: Val, tenv: Val, mset: Val, curfn: Val, ftypes: Val, stypes: Val, funs: Val) -> Val {
    if (pt.is_none() || (pt == 0) || (pt == "bool")) {
        true
    } else {
        let atyp = xa_typ_eval(arg, tenv, None, vec![curfn, ftypes, stypes, mset, sym("sound"), funs]);
        (atyp == pt)
    }
}

/// Verifies every call argument satisfies `xa-o2-ctor-arg-match-p` so inlining skips no required parameter type check.
pub fn xa_o2_ctor_args_ok_p(args: Val, ptypes: Val, tenv: Val, mset: Val, curfn: Val, ftypes: Val, stypes: Val, funs: Val) -> Val {
    if args.is_none() {
        true
    } else {
        let pt = (if ptypes.is_none() { 0 } else { head(ptypes) });
        let rpt = (if ptypes.is_none() { None } else { tail(ptypes) });
        if al_truthy(&(xa_o2_ctor_arg_match_p(head(args), pt, tenv, mset, curfn, ftypes, stypes, funs))) {
            xa_o2_ctor_args_ok_p(tail(args), rpt, tenv, mset, curfn, ftypes, stypes, funs)
        } else {
            None
        }
    }
}

/// Checks that every builtin/special name required by an inlined body is unshadowed at the call site.
pub fn xa_o2_ctor_all_syms_unshad_p(names: Val, shad: Val) -> Val {
    if names.is_none() {
        true
    } else if al_truthy(&(xa_o2_shadowed_p(head(names), shad))) {
        None
    } else {
        xa_o2_ctor_all_syms_unshad_p(tail(names), shad)
    }
}

/// Checks that names are unshadowed in both `shad` and `tenv` before hygiene-sensitive constructor/predicate expansion.
pub fn xa_o2_ctor_syms_unshad_tenv_p(names: Val, shad: Val, tenv: Val) -> Val {
    if names.is_none() {
        true
    } else if (al_truthy(&(xa_o2_shadowed_p(head(names), shad))) ||
        (!((xa_sb_has_p(head(names), tenv)).is_none()))) {
        None
    } else {
        xa_o2_ctor_syms_unshad_tenv_p(tail(names), shad, tenv)
    }
}

/// Ensures none of the callee's own parameter names shadow the primitive ops used in its body.
pub fn xa_o2_ctor_no_param_collide_p(names: Val, params: Val) -> Val {
    if names.is_none() {
        true
    } else if (!((xa_o2_ctor_param_idx(string_to_symbol(head(names)), params, 0)).is_none())) {
        None
    } else {
        xa_o2_ctor_no_param_collide_p(tail(names), params)
    }
}

/// Verifies all free symbols and required ops in a constructor/accessor/predicate body are unshadowed at the call site.
pub fn xa_o2_ctor_body_hygienic_p(b0: Val, params: Val, ops: Val, shad: Val, tenv: Val) -> Val {
    let bnd = xa_sym_set_add_list(params, None);
    let frees = tail(xa_free_vars_loop(vec![cons(b0, bnd)], shad, None, None));
    if al_truthy(&(xa_o2_ctor_no_param_collide_p(ops, params))) {
        if al_truthy(&(xa_o2_ctor_syms_unshad_tenv_p(ops, shad, tenv))) {
            xa_o2_ctor_syms_unshad_tenv_p(frees, shad, tenv)
        } else {
            None
        }
    } else {
        None
    }
}

/// Recognizes the `(and (fx= (vec-len x) k) (eq (vec-ref x 0) tag))` shape generated for struct/ADT predicates.
pub fn xa_o2_pred_tail_match_p(e: Val, pname: Val, numonly: Val) -> Val {
    if (pairp(e).is_none() || symbolp(head(e)).is_none() || (!(head(e).to_string() == "and"))) {
        None
    } else {
        let ea = tail(e);
        if (xa_list_len(ea) == 2) {
            {
                let c1 = nth(0, ea);
                let c2 = nth(1, ea);
                if pairp(c1) {
                    if symbolp(head(c1)) {
                        if (head(c1).to_string() == "fx=") {
                            if (xa_list_len(tail(c1)) == 2) {
                                if al_truthy(&(xa_o2_var_call1_p(nth(1, c1), "vec-len", pname))) {
                                    if numberp(nth(2, c1)) {
                                        if (nth(2, c1) >= 1) {
                                            if pairp(c2) {
                                                if symbolp(head(c2)) {
                                                    if (head(c2).to_string() == "eq") {
                                                        if (xa_list_len(tail(c2)) == 2) {
                                                            if al_truthy(&(xa_o2_vec_ref0_p(nth(1, c2), pname))) {
                                                                (if al_truthy(&(numonly)) { numberp(nth(2, c2)) } else { xa_o2_quoted_sym_p(nth(2, c2)) })
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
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
        } else {
            None
        }
    }
}

/// Recognizes the tag-and-length-checked `if` shape generated for ADT variant field accessors.
pub fn xa_o2_adt_acc_body_p(b0: Val, pname: Val, shad: Val) -> Val {
    if (pairp(b0).is_none() || symbolp(head(b0)).is_none() || (!(head(b0).to_string() == "if"))) {
        None
    } else {
        let args = tail(b0);
        if ((!(xa_list_len(args) == 3)) ||
            (xa_o2_ctor_all_syms_unshad_p(vec!["if", "and", "vecp", "fx=", "vec-len", "eq", "vec-ref"], shad)).is_none()) {
            None
        } else {
            let tst = nth(0, args);
            let thn = nth(1, args);
            let els = nth(2, args);
            let eh = (if (pairp(els) && symbolp(head(els))) { head(els).to_string() } else { "" });
            if pairp(tst) {
                if symbolp(head(tst)) {
                    if (head(tst).to_string() == "and") {
                        if (xa_list_len(tail(tst)) == 2) {
                            if al_truthy(&(xa_o2_var_call1_p(nth(1, tst), "vecp", pname))) {
                                if al_truthy(&(xa_o2_pred_tail_match_p(nth(2, tst), pname, true))) {
                                    if pairp(thn) {
                                        if symbolp(head(thn)) {
                                            if (head(thn).to_string() == "vec-ref") {
                                                if (xa_list_len(tail(thn)) == 2) {
                                                    if al_truthy(&(xa_o2_is_var_p(nth(1, thn), pname))) {
                                                        (
                                                            numberp(nth(2, thn)) &&
                                                            (
                                                                (nth(2, thn) >= 1) &&
                                                                (
                                                                    ((eh == "__xa_b_error") || ((eh == "error") && (xa_o2_shadowed_p("error", shad)).is_none())) &&
                                                                    (
                                                                        (xa_list_len(tail(els)) == 1) &&
                                                                        (
                                                                            stringp(nth(1, els)) &&
                                                                            (
                                                                                ((nth(1, els)).len() >= 27) &&
                                                                                ((&(nth(1, els))[0..27] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "ADT accessor tag mismatch: ")
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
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
    }
}

/// Recognizes generated struct (`__xa_raw_*_struct_p` or `and`) and ADT variant (`if`) predicate bodies eligible for AST-level inlining.
pub fn xa_o2_pred_body_p(b0: Val, pname: Val, shad: Val) -> Val {
    if (pairp(b0).is_none() || symbolp(head(b0)).is_none()) {
        None
    } else {
        let hn = head(b0).to_string();
        if ((hn == "__xa_raw_f64_struct_p") || (hn == "__xa_raw_i64_struct_p")) {
            if (xa_list_len(tail(b0)) == 3) {
                if al_truthy(&(xa_o2_is_var_p(nth(1, b0), pname))) {
                    if numberp(nth(2, b0)) {
                        (if (nth(2, b0) >= 1) { xa_o2_quoted_sym_p(nth(3, b0)) } else { None })
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else if (xa_o2_ctor_all_syms_unshad_p(vec!["and", "if", "vecp", "fx=", "vec-len", "eq", "vec-ref"], shad)).is_none() {
            None
        } else if (hn == "and") {
            if (xa_list_len(tail(b0)) == 2) {
                if al_truthy(&(al_or(
                        xa_o2_var_call1_p(nth(1, b0), "__xa_plain_vec_p", pname),
                        || xa_o2_var_call1_p(nth(1, b0), "vecp", pname)
                    ))) {
                    xa_o2_pred_tail_match_p(nth(2, b0), pname, None)
                } else {
                    None
                }
            } else {
                None
            }
        } else if (hn == "if") {
            if (xa_list_len(tail(b0)) == 3) {
                if al_truthy(&(xa_o2_var_call1_p(nth(1, b0), "vecp", pname))) {
                    if (nth(3, b0)).is_none() {
                        {
                            let sub = nth(2, b0);
                            if pairp(sub) {
                                if symbolp(head(sub)) {
                                    if (head(sub).to_string() == "if") {
                                        if (xa_list_len(tail(sub)) == 3) {
                                            if (nth(3, sub)).is_none() {
                                                {
                                                    let c1 = nth(1, sub);
                                                    let c2 = nth(2, sub);
                                                    if pairp(c1) {
                                                        if symbolp(head(c1)) {
                                                            if (head(c1).to_string() == "fx=") {
                                                                if (xa_list_len(tail(c1)) == 2) {
                                                                    if al_truthy(&(xa_o2_var_call1_p(nth(1, c1), "vec-len", pname))) {
                                                                        if numberp(nth(2, c1)) {
                                                                            if (nth(2, c1) >= 1) {
                                                                                if pairp(c2) {
                                                                                    if symbolp(head(c2)) {
                                                                                        if (head(c2).to_string() == "eq") {
                                                                                            if (xa_list_len(tail(c2)) == 2) {
                                                                                                (if al_truthy(&(xa_o2_vec_ref0_p(nth(1, c2), pname))) { numberp(nth(2, c2)) } else { None })
                                                                                            } else {
                                                                                                None
                                                                                            }
                                                                                        } else {
                                                                                            None
                                                                                        }
                                                                                    } else {
                                                                                        None
                                                                                    }
                                                                                } else {
                                                                                    None
                                                                                }
                                                                            } else {
                                                                                None
                                                                            }
                                                                        } else {
                                                                            None
                                                                        }
                                                                    } else {
                                                                        None
                                                                    }
                                                                } else {
                                                                    None
                                                                }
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
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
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
                    } else {
                        None
                    }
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
}

/// Checks that an argument is an unmutated local variable so expanding a predicate/accessor evaluates it
/// without side effects.
pub fn xa_o2_ctor_local_immut_sym_p(a: Val, tenv: Val, mset: Val) -> Val {
    (
        symbolp(a) &&
        (
            (!((xa_sb_has_p(a.to_string(), tenv)).is_none())) &&
            (xa_sb_has_p(a.to_string(), mset)).is_none()
        )
    )
}

/// Confirms an expanded constructor/accessor expression statically preserves its declared return type
/// under sound type evaluation (never trusting unchecked boxed-struct fields).
pub fn xa_o2_ctor_ret_ok_p(hn: Val, bh: Val, b0: Val, params: Val, ptypes: Val, rtype: Val, ftypes: Val, stypes: Val, funs: Val) -> Val {
    if (rtype.is_none() || (rtype == 0) || (rtype == "bool")) {
        true
    } else if (bh == "vec-ref") {
        None
    } else if ((bh == "__xa_raw_i64_ref") && (rtype == 1)) {
        xa_typ_stypes_has_ri64_ref_p(hn, vec![b0], stypes)
    } else {
        let cenv = xa_typ_env_bind_params(params, ptypes, None);
        (xa_typ_eval(b0, cenv, None, vec![hn, ftypes, stypes, None, sym("sound"), funs]) == rtype)
    }
}

/// Checks whether an accessor's field at `idx` is statically proven to satisfy its declared return type
/// `rtype`, via a trivial return type, an unmutated local constructed via `(vec ...)`, or a direct `(vec ...)`.
pub fn xa_o2_ctor_field_proven_p(arg: Val, idx: Val, rtype: Val, shad: Val, tenv: Val, cvenv: Val, mset: Val, curfn: Val, ftypes: Val, stypes: Val, funs: Val) -> Val {
    if (rtype.is_none() || (rtype == 0) || (rtype == "bool")) {
        true
    } else if symbolp(arg) {
        if (!((xa_sb_has_p(arg.to_string(), mset)).is_none())) {
            None
        } else {
            let ets = xa_sb_get_val(arg.to_string(), cvenv);
            ((!ets.is_none()) && ((idx >= 0) && ((idx < xa_list_len(ets)) && (nth(idx, ets) == rtype))))
        }
    } else if (pairp(arg) &&
        symbolp(head(arg)) &&
        (head(arg).to_string() == "vec") &&
        (xa_o2_shadowed_p("vec", shad)).is_none()) {
        let elems = tail(arg);
        (
            (idx >= 0) &&
            (
                (idx < xa_list_len(elems)) &&
                (xa_typ_eval(nth(idx, elems), tenv, None, vec![curfn, ftypes, stypes, mset, sym("sound"), funs]) == rtype)
            )
        )
    } else {
        None
    }
}

/// Hygienically expands direct calls to generated struct/ADT constructors, accessors, and predicates so
/// `-O2` SRA/CSE can optimize them without dropping required field return guards on forged boxed structs/ADTs.
pub fn xa_o2_try_expand_ctor_call(hn: Val, args: Val, shad: Val, ctxinfo: Val, tenv: Val, cvenv: Val, mset: Val) -> Val {
    let curfn = nth(0, ctxinfo);
    let funs = nth(1, ctxinfo);
    let tfn = nth(2, ctxinfo);
    let typtbl = nth(3, ctxinfo);
    if (typtbl.is_none() ||
        (hn == curfn) ||
        (!((xa_o2_shadowed_p(hn, shad)).is_none())) ||
        (!xa_builtin_info(hn).is_none()) ||
        al_truthy(&(xa_trace_matches_p(tfn, hn)))) {
        None
    } else {
        let frec = xa_sb_get_val(hn, funs);
        if frec.is_none() {
            None
        } else {
            let arity = nth(1, frec);
            let params = nth(2, frec);
            let body = nth(3, frec);
            if (body.is_none() || (!tail(body).is_none()) || (!(xa_list_len(args) == arity))) {
                None
            } else {
                let b0 = head(body);
                if (pairp(b0).is_none() || symbolp(head(b0)).is_none()) {
                    None
                } else {
                    let bh = head(b0).to_string();
                    let ftypes = head(typtbl);
                    let stypes = head(tail(typtbl));
                    let fthit = xa_sb_get_val(hn, ftypes);
                    let ptypes = (if fthit.is_none() { None } else { head(fthit) });
                    let rtype = (if fthit.is_none() { 0 } else { tail(fthit) });
                    if (((bh == "vec") ||
                            (bh == "__xa_raw_f64_struct") ||
                            ((bh == "__xa_raw_i64_struct") && al_truthy(&(xa_typ_stypes_has_ri64_ctor_p(hn, body, stypes))))) &&
                        (!fthit.is_none()) &&
                        (xa_list_len(ptypes) == arity) &&
                        al_truthy(&(xa_o2_ctor_direct_elems_p(tail(b0), params, 0))) &&
                        al_truthy(&(xa_o2_ctor_body_hygienic_p(b0, params, vec![bh], shad, tenv))) &&
                        al_truthy(&(xa_o2_ctor_args_ok_p(args, ptypes, tenv, mset, curfn, ftypes, stypes, funs))) &&
                        al_truthy(&(xa_o2_ctor_ret_ok_p(hn, bh, b0, params, ptypes, rtype, ftypes, stypes, funs)))) {
                        cons(sym("expanded"), xa_o2_ctor_subst_eval(b0, params, args, None))
                    } else if ((arity == 1) &&
                        (!fthit.is_none()) &&
                        (xa_list_len(ptypes) == 1) &&
                        al_truthy(&(xa_o2_ctor_local_immut_sym_p(head(args), tenv, mset))) &&
                        al_truthy(&(xa_o2_adt_acc_body_p(b0, head(params).to_string(), shad))) &&
                        al_truthy(&(xa_o2_ctor_body_hygienic_p(b0, params, if ((head(nth(3, b0))).to_string() == "__xa_b_error") {
                            vec!["if", "and", "vecp", "fx=", "vec-len", "eq", "vec-ref"]
                        } else {
                            vec!["if", "and", "vecp", "fx=", "vec-len", "eq", "vec-ref", "error"]
                        }, shad, tenv))) &&
                        al_truthy(&(xa_o2_ctor_arg_match_p(head(args), head(ptypes), tenv, mset, curfn, ftypes, stypes, funs))) &&
                        al_truthy(&(xa_o2_ctor_field_proven_p(head(args), nth(2, nth(2, b0)), rtype, shad, tenv, cvenv, mset, curfn, ftypes, stypes, funs)))) {
                        cons(sym("expanded"), xa_o2_ctor_subst_eval(b0, params, args, None))
                    } else if ((arity == 1) &&
                        (!fthit.is_none()) &&
                        (xa_list_len(ptypes) == 1) &&
                        (xa_list_len(tail(b0)) == 2) &&
                        ((bh == "vec-ref") || (bh == "__xa_raw_f64_ref") || (bh == "__xa_raw_i64_ref")) &&
                        al_truthy(&(xa_o2_is_var_p(nth(1, b0), head(params).to_string()))) &&
                        numberp(nth(2, b0)) &&
                        (nth(2, b0) >= 1) &&
                        al_truthy(&(xa_o2_ctor_body_hygienic_p(b0, params, vec![bh], shad, tenv))) &&
                        al_truthy(&(xa_o2_ctor_arg_match_p(head(args), head(ptypes), tenv, mset, curfn, ftypes, stypes, funs))) &&
                        (al_truthy(&(xa_o2_ctor_ret_ok_p(hn, bh, b0, params, ptypes, rtype, ftypes, stypes, funs))) ||
                            ((bh == "vec-ref") &&
                                al_truthy(&(xa_o2_ctor_field_proven_p(head(args), nth(2, b0), rtype, shad, tenv, cvenv, mset, curfn, ftypes, stypes, funs)))))) {
                        cons(sym("expanded"), vec![head(b0), head(args), nth(2, b0)])
                    } else if ((arity == 1) &&
                        (fthit.is_none() || (xa_list_len(ptypes) == 1)) &&
                        al_truthy(&(xa_o2_ctor_local_immut_sym_p(head(args), tenv, mset))) &&
                        al_truthy(&(xa_o2_pred_body_p(b0, head(params).to_string(), shad))) &&
                        al_truthy(&(xa_o2_ctor_body_hygienic_p(b0, params, vec![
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
                        ], shad, tenv))) &&
                        al_truthy(&(xa_o2_ctor_arg_match_p(head(args), (if ptypes.is_none() { 0 } else { head(ptypes) }), tenv, mset, curfn, ftypes, stypes, funs)))) {
                        cons(sym("expanded"), xa_o2_ctor_subst_eval(b0, params, args, None))
                    } else {
                        None
                    }
                }
            }
        }
    }
}

/// Iterates `-O2` AST rewriting on one function body up to 5 rounds with precomputed parameter shadow set `pseed`, returning `(body . changed-p)`.
pub fn xa_o2_rw_fixpt_pseed(body: Val, pseed: Val, funs: Val, mset: Val, globs: Val, ctxinfo: Val, tenv0: Val, sfenv0: Val, iter: Val, chg: Val) -> Val {
    let nshad = xa_o2_bshad_loop(body, pseed);
    let nbody = xa_o2_rw_list(body, nshad, tenv0, sfenv0, None, None, mset, globs, ctxinfo);
    if al_truthy(&(xa_ast_equal_p(nbody, body))) {
        cons(nbody, chg)
    } else if (iter >= 4) {
        cons(nbody, true)
    } else {
        xa_o2_rw_fixpt_pseed(nbody, pseed, funs, mset, globs, ctxinfo, tenv0, sfenv0, (iter + 1), true)
    }
}

/// Rewrites every module function under `-O2`, reusing and updating cached `mres-tbl` entries, and returns `(list updated-funs changed-p updated-mres-tbl)`.
pub fn xa_o2_rw_defuns_loop_mres(names: Val, funs: Val, globs: Val, fseed: Val, tfn: Val, typtbl: Val, totaltbl0: Val, noalloc0: Val, fncaps: Val, hasraw: Val, retcnts: Val, mres_tbl: Val, chg: Val, utbl: Val) -> Val {
    if names.is_none() {
        vec![funs, chg, mres_tbl]
    } else {
        let fn_ = head(names);
        let frec = xa_sb_get_val(fn_, funs);
        let params = nth(2, frec);
        let body = nth(3, frec);
        let ft0 = (if typtbl.is_none() { None } else { head(typtbl) });
        let fhit = xa_sb_get_val(fn_, ft0);
        let ptypes = (if fhit.is_none() { None } else { head(fhit) });
        let mhit = xa_sb_get_val(fn_, mres_tbl);
        let mres = (if (!mhit.is_none()) { mhit } else { xa_analyze_fn_body_with(params, body) });
        let mset = nth(2, mres);
        let allowbig = xa_o2_raw_i64_ctor_body_p(fn_, body, typtbl);
        let tenv0 = xa_typ_env_bind_params(params, ptypes, None);
        let sfenv0 = xa_o2_sfenv_init_params(params, ptypes, allowbig, mset, None);
        let ctxinfo = vec![
            fn_,
            funs,
            tfn,
            typtbl,
            totaltbl0,
            noalloc0,
            fncaps,
            globs,
            hasraw,
            retcnts,
            xa_o2_fn_uniq_names(fn_, params, body, utbl)
        ];
        let pseed = xa_o2_bshad_names(params, xa_sym_set_add_list(params, fseed));
        let rw = xa_o2_rw_fixpt_pseed(body, pseed, funs, mset, globs, ctxinfo, tenv0, sfenv0, 0, None);
        let nbody = head(rw);
        let fchg = tail(rw);
        let nfuns = if al_truthy(&(fchg)) {
            xa_sb_put(fn_, vec![nth(0, frec), nth(1, frec), params, nbody], funs)
        } else {
            funs
        };
        let nmres = if al_truthy(&(fchg)) {
            xa_sb_put(fn_, xa_analyze_fn_body_with(params, nbody), mres_tbl)
        } else {
            mres_tbl
        };
        xa_o2_rw_defuns_loop_mres(tail(names), nfuns, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, nmres, (if al_truthy(&(chg)) { chg } else { fchg }), utbl)
    }
}

/// Recognizes `(cdr vname)` when tracking FBIP linear-spine list traversal.
pub fn xa_o2_is_cdr_of_p(expr: Val, vname: Val) -> Val {
    if pairp(expr) {
        if symbolp(head(expr)) {
            if (head(expr).to_string() == "cdr") {
                (if (xa_list_len(tail(expr)) == 1) { xa_o2_is_var_p(nth(1, expr), vname) } else { None })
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

/// Initializes `kenv` (`f64` vs `gpr` register class) and `tenv` from a function's formal parameters.
pub fn xa_o2_f64abi_bind_params(params: Val, ptypes: Val, kenv: Val, tenv: Val) -> Val {
    if params.is_none() {
        cons(kenv, tenv)
    } else {
        let p = head(params).to_string();
        let pt = (if ptypes.is_none() { 0 } else { head(ptypes) });
        let rpt = (if ptypes.is_none() { None } else { tail(ptypes) });
        xa_o2_f64abi_bind_params(tail(params), rpt, xa_avl_put(p, (if (pt == "f64") { sym("f64") } else { sym("gpr") }), kenv), xa_avl_put(p, pt, tenv))
    }
}

/// Returns the field count (1–6) if a concrete struct uses unboxed raw-f64 layout, else `0`.
pub fn xa_o2_f64abi_st_raw_f64_nf(st: Val, stypes: Val) -> Val {
    if al_truthy(&(xa_typ_stypes_generic_p(st, stypes))) {
        0
    } else {
        let rec = xa_typ_stypes_rec(st, stypes);
        if rec.is_none() {
            0
        } else {
            let nf = head(rec);
            if ((nf >= 1) && (nf <= 6) && al_truthy(&(xa_typ_all_f64_fields_p(tail(rec))))) {
                nf
            } else {
                0
            }
        }
    }
}

/// Recognizes 1-arg generated `__xa_raw_f64_ref` struct accessors and returns `(struct-type . field-idx)`
/// for inline `$f64` lowering.
pub fn xa_o2_f64abi_raw_acc_fn_info(hn: Val, funs: Val, ftypes: Val, stypes: Val) -> Val {
    let frec = xa_sb_get_val(hn, funs);
    if frec.is_none() {
        None
    } else {
        let ps = nth(2, frec);
        let bd = nth(3, frec);
        if (pairp(ps) && tail(ps).is_none() && pairp(bd) && tail(bd).is_none()) {
            let b0 = head(bd);
            if (pairp(b0) && symbolp(head(b0)) && (xa_list_len(tail(b0)) == 2)) {
                let bh = head(b0).to_string();
                let ba0 = nth(1, b0);
                let ci = nth(2, b0);
                if ((bh == "__xa_raw_f64_ref") &&
                    symbolp(ba0) &&
                    (ba0.to_string() == head(ps).to_string()) &&
                    numberp(ci) &&
                    (ci >= 1) &&
                    (ci <= 6)) {
                    let fthit = xa_sb_get_val(hn, ftypes);
                    let pt = (if fthit.is_none() { 0 } else { head(fthit) });
                    if (stringp(pt) && (xa_o2_f64abi_st_raw_f64_nf(pt, stypes) >= ci)) {
                        cons(pt, ci)
                    } else {
                        None
                    }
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
}

/// Infers an expression's gradual type during `$f64` dual-entry ABI verification.
pub fn xa_o2_f64abi_expr_typ(expr: Val, tenv: Val, ftypes: Val, stypes: Val, funs: Val, fn_: Val) -> Val {
    xa_typ_eval(expr, tenv, None, vec![fn_, ftypes, stypes, None, sym("sound"), funs])
}

/// Verifies an expression evaluates to a tagged fixnum in a GPR during `$f64` ABI checking.
pub fn xa_o2_f64abi_fixexpr_p(expr: Val, kenv: Val, tenv: Val, ftypes: Val, stypes: Val, funs: Val, fn_: Val) -> Val {
    if (numberp(expr) && al_truthy(&(xa_fixnum_fits(expr)))) {
        true
    } else if symbolp(expr) {
        let nm = expr.to_string();
        ((tail(xa_avl_get(nm, kenv)) == sym("gpr")) && (tail(xa_avl_get(nm, tenv)) == 1))
    } else {
        (xa_o2_f64abi_expr_typ(expr, tenv, ftypes, stypes, funs, fn_) == 1)
    }
}

/// Verifies a GPR argument expression matches a `$f64` callee's non-`f64` parameter type.
pub fn xa_o2_f64abi_gpr_arg_ok_p(arg: Val, pt: Val, kenv: Val, tenv: Val, ftypes: Val, stypes: Val, funs: Val, fn_: Val) -> Val {
    if (pt.is_none() || (pt == 0) || (pt == "bool")) {
        true
    } else if (pt == 1) {
        xa_o2_f64abi_fixexpr_p(arg, kenv, tenv, ftypes, stypes, funs, fn_)
    } else {
        let at = xa_o2_f64abi_expr_typ(arg, tenv, ftypes, stypes, funs, fn_);
        if (pt == "vec") {
            if (at == "vec") {
                true
            } else {
                if al_truthy(&(xa_typ_is_struct_p(at))) {
                    (!((xa_typ_stypes_rec(at, stypes)).is_none()))
                } else {
                    None
                }
            }
        } else if (pt == "list") {
            (
                (at == "list") ||
                (
                    (at == "pair") ||
                    (
                        arg.is_none() ||
                        (
                            pairp(arg) &&
                            (symbolp(head(arg)) && ((head(arg).to_string() == "quote") && (nth(1, arg)).is_none()))
                        )
                    )
                )
            )
        } else {
            (at == pt)
        }
    }
}

/// Pushes a list of subexpressions onto the `$f64` ABI check worklist without native recursion.
pub fn xa_o2_f64abi_push_exprs(xs: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_o2_f64abi_push_exprs(tail(xs), cons(head(xs), stk))
    }
}

/// Explicit-stack verifier confirming every queued expression evaluates to an unboxed `f64` under `$f64` ABI rules.
pub fn xa_o2_f64abi_all_f64_loop(stk: Val, kenv: Val, tenv: Val, ftypes: Val, stypes: Val, funs: Val, fn_: Val, curset: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let expr = head(stk);
        let rem = tail(stk);
        if symbolp(expr) {
            if al_eq(tail(xa_avl_get(expr.to_string(), kenv)), sym("f64")) {
                xa_o2_f64abi_all_f64_loop(rem, kenv, tenv, ftypes, stypes, funs, fn_, curset)
            } else {
                None
            }
        } else if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
            None
        } else {
            let hn = head(expr).to_string();
            let args = tail(expr);
            let argc = xa_list_len(args);
            if (!((xa_sb_has_p(hn, kenv)).is_none())) {
                None
            } else if ((hn == "progn") || (hn == "let") || (hn == "let*") || (hn == "cond")) {
                if (xa_o2_f64abi_expr_typ(expr, tenv, ftypes, stypes, funs, fn_) == "f64") {
                    xa_o2_f64abi_all_f64_loop(rem, kenv, tenv, ftypes, stypes, funs, fn_, curset)
                } else {
                    None
                }
            } else if ((hn == "if") && (argc == 3)) {
                xa_o2_f64abi_all_f64_loop(xa_o2_f64abi_push_exprs(tail(args), rem), kenv, tenv, ftypes, stypes, funs, fn_, curset)
            } else {
                let frec = xa_sb_get_val(hn, funs);
                if (!frec.is_none()) {
                    if ((argc == nth(1, frec)) &&
                        (al_truthy(&(xa_sb_has_p(hn, curset))) ||
                            (!((xa_o2_f64abi_raw_acc_fn_info(hn, funs, ftypes, stypes)).is_none())))) {
                        xa_o2_f64abi_all_f64_loop(rem, kenv, tenv, ftypes, stypes, funs, fn_, curset)
                    } else {
                        None
                    }
                } else if ((argc >= 2) && ((hn == "+") || (hn == "-") || (hn == "*") || (hn == "/"))) {
                    xa_o2_f64abi_all_f64_loop(xa_o2_f64abi_push_exprs(args, rem), kenv, tenv, ftypes, stypes, funs, fn_, curset)
                } else if (((argc == 1) && ((hn == "f64") || (hn == "f64sqrt"))) ||
                    ((argc == 2) && ((hn == "f64+") || (hn == "f64-") || (hn == "f64*") || (hn == "f64/"))) ||
                    ((argc == 2) &&
                        (hn == "__xa_raw_f64_ref") &&
                        numberp(nth(1, args)) &&
                        (nth(1, args) >= 1) &&
                        (nth(1, args) <= xa_o2_f64abi_st_raw_f64_nf(xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn_), stypes))) ||
                    ((argc == 2) &&
                        ((hn == "f64-vec-ref") || (hn == "at")) &&
                        (xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn_) == "f64-vec")) ||
                    ((argc == 2) &&
                        al_truthy(&(xa_word_f64load_p(hn))) &&
                        (xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn_) == "str"))) {
                    xa_o2_f64abi_all_f64_loop(rem, kenv, tenv, ftypes, stypes, funs, fn_, curset)
                } else {
                    None
                }
            }
        }
    }
}

/// Verifies every expression in an argument list evaluates to an unboxed `f64` under `$f64` ABI rules.
pub fn xa_o2_f64abi_all_f64_p(args: Val, kenv: Val, tenv: Val, ftypes: Val, stypes: Val, funs: Val, fn_: Val, curset: Val) -> Val {
    xa_o2_f64abi_all_f64_loop(args, kenv, tenv, ftypes, stypes, funs, fn_, curset)
}

/// Verifies a vector or struct type is boxed (not a raw-f64/raw-i64 struct) so `vec-ref`/`at` stays
/// allocation-free in `$f64` bodies.
pub fn xa_o2_f64abi_nonraw_vec_p(at: Val, stypes: Val, hasraw: Val) -> Val {
    if (at == "vec") {
        hasraw.is_none()
    } else if (stringp(at) && al_truthy(&(xa_typ_is_struct_p(at)))) {
        if al_truthy(&(xa_typ_stypes_generic_p(at, stypes))) {
            true
        } else {
            let rec = xa_typ_stypes_rec(at, stypes);
            if rec.is_none() {
                None
            } else {
                let nf = head(rec);
                if (nf < 0) {
                    true
                } else {
                    (!((nf >= 1) &&
                        (nf <= 6) &&
                        (al_truthy(&(xa_typ_all_f64_fields_p(tail(rec)))) ||
                            al_truthy(&(xa_typ_all_i64_fields_p(tail(rec)))))))
                }
            }
        }
    } else {
        None
    }
}

/// Decides whether an expression produces an unboxed `f64` (`xmm`) value under the `$f64` ABI rules.
pub fn xa_o2_f64abi_is_f64_expr_p(expr: Val, kenv: Val, tenv: Val, ftypes: Val, stypes: Val, funs: Val, fn_: Val, curset: Val) -> Val {
    xa_o2_f64abi_all_f64_loop(vec![expr], kenv, tenv, ftypes, stypes, funs, fn_, curset)
}

/// Builtins that execute strictly in GPRs without boxing or clobbering `$f64` dual-entry invariants.
pub fn xa_o2_f64abi_gpr_bi_p(hn: Val, args: Val, argc: Val, kenv: Val, tenv: Val, ftypes: Val, stypes: Val, funs: Val, fn_: Val, hasraw: Val) -> Val {
    if (argc == 1) {
        xa_str_in(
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
    } else if (argc == 2) {
        al_or(
            xa_word_pure2_p(hn),
            || al_or(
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
                || al_or(
                    if (hn == "vec-ref") {
                        {
                            let at = xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn_);
                            xa_o2_f64abi_nonraw_vec_p(at, stypes, hasraw)
                        }
                    } else {
                        None
                    },
                    || if (hn == "at") {
                        {
                            let at = xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn_);
                            al_or(
                                xa_str_in(at, "u8-vec", "i32-vec", "str", "slice", "list", "pair"),
                                || xa_o2_f64abi_nonraw_vec_p(at, stypes, hasraw)
                            )
                        }
                    } else {
                        None
                    }
                )
            )
        )
    } else {
        ((argc == 3) && (hn == "u8-vec-find"))
    }
}

/// Pushes expressions with uniform demand (`f64`/`gpr`/`cond`/`stmt`) onto the `$f64` ABI body checker stack.
pub fn xa_o2_f64abi_push_all(xs: Val, dem: Val, tail_2: Val, kenv: Val, tenv: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_o2_f64abi_push_all(tail(xs), dem, tail_2, kenv, tenv, cons(vec![head(xs), dem, tail_2, kenv, tenv], stk))
    }
}

/// Pushes a sequence onto the `$f64` ABI stack, demanding `stmt` for intermediate forms and `dem` for the final form.
pub fn xa_o2_f64abi_push_seq(xs: Val, dem: Val, tail_2: Val, kenv: Val, tenv: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else if tail(xs).is_none() {
        cons(vec![head(xs), dem, tail_2, kenv, tenv], stk)
    } else {
        xa_o2_f64abi_push_seq(tail(xs), dem, tail_2, kenv, tenv, cons(vec![head(xs), sym("stmt"), None, kenv, tenv], stk))
    }
}

/// Pushes `and`/`or` operands onto the `$f64` ABI stack with `cond` demand on prefix tests.
pub fn xa_o2_f64abi_push_andor(xs: Val, dem: Val, kenv: Val, tenv: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else if tail(xs).is_none() {
        cons(vec![head(xs), dem, None, kenv, tenv], stk)
    } else {
        xa_o2_f64abi_push_andor(tail(xs), dem, kenv, tenv, cons(vec![head(xs), sym("cond"), None, kenv, tenv], stk))
    }
}

/// Validates `cond` clauses for `$f64` ABI, requiring an unconditional default clause when `dem` is `f64`.
pub fn xa_o2_f64abi_push_cond(cls: Val, dem: Val, tail_2: Val, kenv: Val, tenv: Val, stk: Val, hasdef: Val) -> Val {
    if cls.is_none() {
        if (al_eq(dem, sym("f64")) && hasdef.is_none()) {
            None
        } else {
            cons(true, stk)
        }
    } else {
        let cl = head(cls);
        if (pairp(cl).is_none() || pairp(tail(cl)).is_none()) {
            None
        } else {
            let isdef = xa_cond_is_default_p(head(cl), xa_avl_get("t", kenv));
            let s1 = xa_o2_f64abi_push_seq(tail(cl), dem, tail_2, kenv, tenv, stk);
            let s2 = (if al_truthy(&(isdef)) { s1 } else { cons(vec![head(cl), sym("cond"), None, kenv, tenv], s1) });
            xa_o2_f64abi_push_cond(tail(cls), dem, tail_2, kenv, tenv, s2, if al_truthy(&(hasdef)) {
                hasdef
            } else {
                (if al_truthy(&(isdef)) { tail(cls).is_none() } else { None })
            })
        }
    }
}

/// Classifies parallel `let` bindings into `f64` vs `gpr` register classes and queues their RHSs for `$f64`
/// ABI checking.
pub fn xa_o2_f64abi_bind_let(bnds: Val, okv: Val, otenv: Val, ckv: Val, ctenv: Val, stk: Val, ftypes: Val, stypes: Val, funs: Val, fn_: Val, curset: Val) -> Val {
    if bnds.is_none() {
        vec![ckv, ctenv, stk]
    } else {
        let b = head(bnds);
        if (pairp(b).is_none() ||
            symbolp(head(b)).is_none() ||
            pairp(tail(b)).is_none() ||
            (!tail(tail(b)).is_none())) {
            None
        } else {
            let vnm = head(b).to_string();
            if ((vnm == "nil") || (vnm == "t")) {
                None
            } else {
                let rhs = nth(1, b);
                let isf = xa_o2_f64abi_is_f64_expr_p(rhs, okv, otenv, ftypes, stypes, funs, fn_, curset);
                let rdem = (if al_truthy(&(isf)) { sym("f64") } else { sym("gpr") });
                let rt = if al_truthy(&(isf)) {
                    "f64"
                } else {
                    xa_o2_f64abi_expr_typ(rhs, otenv, ftypes, stypes, funs, fn_)
                };
                xa_o2_f64abi_bind_let(tail(bnds), okv, otenv, xa_avl_put(vnm, rdem, ckv), xa_avl_put(vnm, rt, ctenv), cons(vec![rhs, rdem, None, okv, otenv], stk), ftypes, stypes, funs, fn_, curset)
            }
        }
    }
}

/// Sequentially classifies `let*` bindings into `f64` vs `gpr` register classes and queues their RHSs.
pub fn xa_o2_f64abi_bind_letstar(bnds: Val, ckv: Val, ctenv: Val, stk: Val, ftypes: Val, stypes: Val, funs: Val, fn_: Val, curset: Val) -> Val {
    if bnds.is_none() {
        vec![ckv, ctenv, stk]
    } else {
        let b = head(bnds);
        if (pairp(b).is_none() ||
            symbolp(head(b)).is_none() ||
            pairp(tail(b)).is_none() ||
            (!tail(tail(b)).is_none())) {
            None
        } else {
            let vnm = head(b).to_string();
            if ((vnm == "nil") || (vnm == "t")) {
                None
            } else {
                let rhs = nth(1, b);
                let isf = xa_o2_f64abi_is_f64_expr_p(rhs, ckv, ctenv, ftypes, stypes, funs, fn_, curset);
                let rdem = (if al_truthy(&(isf)) { sym("f64") } else { sym("gpr") });
                let rt = if al_truthy(&(isf)) {
                    "f64"
                } else {
                    xa_o2_f64abi_expr_typ(rhs, ctenv, ftypes, stypes, funs, fn_)
                };
                xa_o2_f64abi_bind_letstar(tail(bnds), xa_avl_put(vnm, rdem, ckv), xa_avl_put(vnm, rt, ctenv), cons(vec![rhs, rdem, None, ckv, ctenv], stk), ftypes, stypes, funs, fn_, curset)
            }
        }
    }
}

/// Validates and queues arguments to a `$f64` ABI callee, demanding `f64` or type-checked `gpr` per parameter.
pub fn xa_o2_f64abi_push_call_args(args: Val, ptypes: Val, kenv: Val, tenv: Val, stk: Val, ftypes: Val, stypes: Val, funs: Val, fn_: Val) -> Val {
    if args.is_none() {
        cons(true, stk)
    } else {
        let pt = (if ptypes.is_none() { 0 } else { head(ptypes) });
        let rpt = (if ptypes.is_none() { None } else { tail(ptypes) });
        if (pt == "f64") {
            xa_o2_f64abi_push_call_args(tail(args), rpt, kenv, tenv, cons(vec![head(args), sym("f64"), None, kenv, tenv], stk), ftypes, stypes, funs, fn_)
        } else if al_truthy(&(xa_o2_f64abi_gpr_arg_ok_p(head(args), pt, kenv, tenv, ftypes, stypes, funs, fn_))) {
            xa_o2_f64abi_push_call_args(tail(args), rpt, kenv, tenv, cons(vec![head(args), sym("gpr"), None, kenv, tenv], stk), ftypes, stypes, funs, fn_)
        } else {
            None
        }
    }
}

/// Dispatches `-O2` `$f64` ABI call-step handling when the callee demands `f64` (no funs entry): recognizes
/// `f64sqrt`/`f64`/`f64[+-*/]`/polymorphic arith/`__xa_raw_f64_ref`/`f64-vec-ref`/`at` on `f64-vec`. Returns
/// `(_ . nstk)` to continue, or nil to fail.
pub fn xa_o2_f64abi_step_call_f64(hn: Val, args: Val, argc: Val, rem: Val, kenv: Val, tenv: Val, ftypes: Val, stypes: Val, funs: Val, fn_: Val, curset: Val) -> Val {
    if ((argc == 1) && (hn == "f64sqrt")) {
        cons(sym("ok"), cons(vec![head(args), sym("f64"), None, kenv, tenv], rem))
    } else if ((argc == 1) && (hn == "f64")) {
        if al_truthy(&(xa_o2_f64abi_is_f64_expr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn_, curset))) {
            cons(sym("ok"), cons(vec![head(args), sym("f64"), None, kenv, tenv], rem))
        } else if al_truthy(&(xa_o2_f64abi_fixexpr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn_))) {
            cons(sym("ok"), cons(vec![head(args), sym("gpr"), None, kenv, tenv], rem))
        } else {
            None
        }
    } else if ((argc == 2) && ((hn == "f64+") || (hn == "f64-") || (hn == "f64*") || (hn == "f64/"))) {
        cons(
            sym("ok"),
            cons(
                vec![head(args), sym("f64"), None, kenv, tenv],
                cons(vec![nth(1, args), sym("f64"), None, kenv, tenv], rem)
            )
        )
    } else if ((argc >= 2) && ((hn == "+") || (hn == "-") || (hn == "*") || (hn == "/"))) {
        if ((argc == 2) || (hn == "+") || (hn == "*")) {
            cons(sym("ok"), xa_o2_f64abi_push_all(args, sym("f64"), None, kenv, tenv, rem))
        } else {
            None
        }
    } else if ((argc == 2) && (hn == "__xa_raw_f64_ref")) {
        let ci = nth(1, args);
        if (numberp(ci) && (ci >= 1) && (ci <= 6)) {
            let at = xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn_);
            if (stringp(at) && (xa_o2_f64abi_st_raw_f64_nf(at, stypes) >= ci)) {
                cons(sym("ok"), cons(vec![head(args), sym("gpr"), None, kenv, tenv], rem))
            } else {
                None
            }
        } else {
            None
        }
    } else if ((argc == 2) &&
        ((hn == "f64-vec-ref") ||
            ((hn == "at") &&
                (xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn_) == "f64-vec"))) &&
        (xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn_) == "f64-vec") &&
        al_truthy(&(xa_o2_f64abi_fixexpr_p(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn_)))) {
        cons(
            sym("ok"),
            cons(
                vec![head(args), sym("gpr"), None, kenv, tenv],
                cons(vec![nth(1, args), sym("gpr"), None, kenv, tenv], rem)
            )
        )
    } else if ((argc == 2) &&
        al_truthy(&(xa_word_f64load_p(hn))) &&
        (xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn_) == "str") &&
        al_truthy(&(xa_o2_f64abi_fixexpr_p(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn_)))) {
        cons(
            sym("ok"),
            cons(
                vec![head(args), sym("gpr"), None, kenv, tenv],
                cons(vec![nth(1, args), sym("gpr"), None, kenv, tenv], rem)
            )
        )
    } else {
        None
    }
}

/// Dispatches `-O2` `$f64` ABI call-step handling when the callee has no funs entry and the demand is not
/// `f64`: covers polymorphic numeric/boolean comparisons and non-allocating GPR builtins. Returns
/// `(_ . nstk)` to continue, or nil to fail.
pub fn xa_o2_f64abi_step_call_gpr(hn: Val, args: Val, argc: Val, rem: Val, kenv: Val, tenv: Val, ftypes: Val, stypes: Val, funs: Val, fn_: Val, curset: Val, hasraw: Val) -> Val {
    if ((argc == 2) && ((hn == "f64<") || (hn == "f64>") || (hn == "f64="))) {
        cons(
            sym("ok"),
            cons(
                vec![head(args), sym("f64"), None, kenv, tenv],
                cons(vec![nth(1, args), sym("f64"), None, kenv, tenv], rem)
            )
        )
    } else if ((argc == 2) && ((hn == "<") || (hn == ">") || (hn == "="))) {
        if (al_truthy(&(xa_o2_f64abi_is_f64_expr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn_, curset))) &&
            al_truthy(&(xa_o2_f64abi_is_f64_expr_p(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn_, curset)))) {
            cons(
                sym("ok"),
                cons(
                    vec![head(args), sym("f64"), None, kenv, tenv],
                    cons(vec![nth(1, args), sym("f64"), None, kenv, tenv], rem)
                )
            )
        } else if (al_truthy(&(xa_o2_f64abi_fixexpr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn_))) &&
            al_truthy(&(xa_o2_f64abi_fixexpr_p(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn_)))) {
            cons(
                sym("ok"),
                cons(
                    vec![head(args), sym("gpr"), None, kenv, tenv],
                    cons(vec![nth(1, args), sym("gpr"), None, kenv, tenv], rem)
                )
            )
        } else {
            None
        }
    } else if ((argc == 2) && ((hn == "<=") || (hn == ">="))) {
        if (al_truthy(&(xa_o2_f64abi_fixexpr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn_))) &&
            al_truthy(&(xa_o2_f64abi_fixexpr_p(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn_)))) {
            cons(
                sym("ok"),
                cons(
                    vec![head(args), sym("gpr"), None, kenv, tenv],
                    cons(vec![nth(1, args), sym("gpr"), None, kenv, tenv], rem)
                )
            )
        } else {
            None
        }
    } else if al_truthy(&(xa_o2_f64abi_gpr_bi_p(hn, args, argc, kenv, tenv, ftypes, stypes, funs, fn_, hasraw))) {
        cons(sym("ok"), xa_o2_f64abi_push_all(args, sym("gpr"), None, kenv, tenv, rem))
    } else {
        None
    }
}

/// Explicit-stack verifier confirming a function body can execute completely unboxed under the `$f64`
/// dual-entry calling convention.
pub fn xa_o2_f64abi_body_loop(stk: Val, fn_: Val, arity: Val, ftypes: Val, stypes: Val, funs: Val, curset: Val, hasraw: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let expr = nth(0, it);
        let dem = nth(1, it);
        let tail_2 = nth(2, it);
        let kenv = nth(3, it);
        let tenv = nth(4, it);
        if (expr.is_none() || al_eq(expr, true)) {
            if al_eq(dem, sym("f64")) {
                None
            } else {
                xa_o2_f64abi_body_loop(rem, fn_, arity, ftypes, stypes, funs, curset, hasraw)
            }
        } else if numberp(expr) {
            if ((!(al_eq(dem, sym("f64")))) && al_truthy(&(xa_fixnum_fits(expr)))) {
                xa_o2_f64abi_body_loop(rem, fn_, arity, ftypes, stypes, funs, curset, hasraw)
            } else {
                None
            }
        } else if symbolp(expr) {
            let nm = expr.to_string();
            let khit = xa_avl_get(nm, kenv);
            if khit.is_none() {
                if ((!(al_eq(dem, sym("f64")))) && ((nm == "t") || (nm == "nil"))) {
                    xa_o2_f64abi_body_loop(rem, fn_, arity, ftypes, stypes, funs, curset, hasraw)
                } else {
                    None
                }
            } else {
                let kd = tail(khit);
                if al_eq(kd, sym("f64")) {
                    if (al_eq(dem, sym("f64")) || al_eq(dem, sym("stmt"))) {
                        xa_o2_f64abi_body_loop(rem, fn_, arity, ftypes, stypes, funs, curset, hasraw)
                    } else {
                        None
                    }
                } else if al_eq(dem, sym("f64")) {
                    None
                } else {
                    xa_o2_f64abi_body_loop(rem, fn_, arity, ftypes, stypes, funs, curset, hasraw)
                }
            }
        } else if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
            None
        } else {
            let hn = head(expr).to_string();
            let args = tail(expr);
            let argc = xa_list_len(args);
            if (hn == "quote") {
                if al_eq(dem, sym("f64")) {
                    None
                } else {
                    let qv = head(args);
                    if (qv.is_none() || symbolp(qv) || (numberp(qv) && al_truthy(&(xa_fixnum_fits(qv))))) {
                        xa_o2_f64abi_body_loop(rem, fn_, arity, ftypes, stypes, funs, curset, hasraw)
                    } else {
                        None
                    }
                }
            } else if (hn == "if") {
                if (al_eq(dem, sym("f64")) && (!(argc == 3))) {
                    None
                } else if ((argc < 2) || (argc > 3)) {
                    None
                } else {
                    let s1 = (if (argc == 3) { cons(vec![nth(2, args), dem, tail_2, kenv, tenv], rem) } else { rem });
                    let s2 = cons(vec![nth(1, args), dem, tail_2, kenv, tenv], s1);
                    let s3 = cons(vec![head(args), sym("cond"), None, kenv, tenv], s2);
                    xa_o2_f64abi_body_loop(s3, fn_, arity, ftypes, stypes, funs, curset, hasraw)
                }
            } else if (hn == "progn") {
                if args.is_none() {
                    if al_eq(dem, sym("f64")) {
                        None
                    } else {
                        xa_o2_f64abi_body_loop(rem, fn_, arity, ftypes, stypes, funs, curset, hasraw)
                    }
                } else {
                    xa_o2_f64abi_body_loop(xa_o2_f64abi_push_seq(args, dem, tail_2, kenv, tenv, rem), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                }
            } else if ((hn == "and") || (hn == "or")) {
                if al_eq(dem, sym("f64")) {
                    None
                } else {
                    let ad = (if al_eq(dem, sym("stmt")) { sym("cond") } else { dem });
                    xa_o2_f64abi_body_loop(xa_o2_f64abi_push_andor(args, ad, kenv, tenv, rem), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                }
            } else if (hn == "cond") {
                let cr = xa_o2_f64abi_push_cond(args, dem, tail_2, kenv, tenv, rem, None);
                if cr.is_none() {
                    None
                } else {
                    xa_o2_f64abi_body_loop(tail(cr), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                }
            } else if (hn == "let") {
                if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                    None
                } else {
                    let lr = xa_o2_f64abi_bind_let(head(args), kenv, tenv, kenv, tenv, rem, ftypes, stypes, funs, fn_, curset);
                    if lr.is_none() {
                        None
                    } else {
                        xa_o2_f64abi_body_loop(xa_o2_f64abi_push_seq(tail(args), dem, tail_2, nth(0, lr), nth(1, lr), nth(2, lr)), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                    }
                }
            } else if (hn == "let*") {
                if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                    None
                } else {
                    let lr = xa_o2_f64abi_bind_letstar(head(args), kenv, tenv, rem, ftypes, stypes, funs, fn_, curset);
                    if lr.is_none() {
                        None
                    } else {
                        xa_o2_f64abi_body_loop(xa_o2_f64abi_push_seq(tail(args), dem, tail_2, nth(0, lr), nth(1, lr), nth(2, lr)), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                    }
                }
            } else if (!((xa_sb_has_p(hn, kenv)).is_none())) {
                None
            } else {
                let cfrec = xa_sb_get_val(hn, funs);
                if (!cfrec.is_none()) {
                    if (!(argc == nth(1, cfrec))) {
                        None
                    } else if (al_truthy(&(xa_sb_has_p(hn, curset))) && (al_eq(dem, sym("f64")) || al_eq(dem, sym("stmt")))) {
                        let cfhit = xa_sb_get_val(hn, ftypes);
                        let cpt = (if cfhit.is_none() { None } else { head(cfhit) });
                        let pr = xa_o2_f64abi_push_call_args(args, cpt, kenv, tenv, rem, ftypes, stypes, funs, fn_);
                        if pr.is_none() {
                            None
                        } else {
                            xa_o2_f64abi_body_loop(tail(pr), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                        }
                    } else {
                        let rai = xa_o2_f64abi_raw_acc_fn_info(hn, funs, ftypes, stypes);
                        if (al_eq(dem, sym("f64")) &&
                            (!rai.is_none()) &&
                            al_truthy(&(xa_o2_f64abi_gpr_arg_ok_p(head(args), head(rai), kenv, tenv, ftypes, stypes, funs, fn_)))) {
                            xa_o2_f64abi_body_loop(cons(vec![head(args), sym("gpr"), None, kenv, tenv], rem), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                        } else {
                            None
                        }
                    }
                } else if al_eq(dem, sym("f64")) {
                    let sr = xa_o2_f64abi_step_call_f64(hn, args, argc, rem, kenv, tenv, ftypes, stypes, funs, fn_, curset);
                    if sr.is_none() {
                        None
                    } else {
                        xa_o2_f64abi_body_loop(tail(sr), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                    }
                } else {
                    let sr = xa_o2_f64abi_step_call_gpr(hn, args, argc, rem, kenv, tenv, ftypes, stypes, funs, fn_, curset, hasraw);
                    if sr.is_none() {
                        None
                    } else {
                        xa_o2_f64abi_body_loop(tail(sr), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                    }
                }
            }
        }
    }
}

/// Checks whether a candidate function body satisfies `$f64` dual-entry ABI rules against `curset`.
pub fn xa_o2_f64abi_fn_ok_p(fn_: Val, ftypes: Val, stypes: Val, funs: Val, curset: Val, hasraw: Val) -> Val {
    let frec = xa_sb_get_val(fn_, funs);
    let arity = nth(1, frec);
    let params = nth(2, frec);
    let body = nth(3, frec);
    let fhit = xa_sb_get_val(fn_, ftypes);
    let ptypes = (if fhit.is_none() { None } else { head(fhit) });
    let ep = xa_o2_f64abi_bind_params(params, ptypes, None, None);
    xa_o2_f64abi_body_loop(xa_o2_f64abi_push_seq(body, sym("f64"), true, head(ep), tail(ep), None), fn_, arity, ftypes, stypes, funs, curset, hasraw)
}

/// Optimistically seeds unmutated, uncaptured `f64`-returning functions (1–6 params, 1–4 `f64` params) for
/// `$f64` ABI fixpoint.
pub fn xa_o2_f64abi_seed(names: Val, funs: Val, ftypes: Val, cands: Val, candlist: Val) -> Val {
    if names.is_none() {
        cons(cands, candlist)
    } else {
        let fn_ = head(names);
        if (fn_.len() == 0) {
            xa_o2_f64abi_seed(tail(names), funs, ftypes, cands, candlist)
        } else {
            let frec = xa_sb_get_val(fn_, funs);
            let arity = nth(1, frec);
            let params = nth(2, frec);
            let body = nth(3, frec);
            let fhit = xa_sb_get_val(fn_, ftypes);
            if ((head(frec) == 0) ||
                body.is_none() ||
                (arity < 1) ||
                (arity > 6) ||
                fhit.is_none() ||
                (!(tail(fhit) == "f64"))) {
                xa_o2_f64abi_seed(tail(names), funs, ftypes, cands, candlist)
            } else if (xa_o2_f64abi_count_f64(params, head(fhit), None, 0)).is_none() {
                xa_o2_f64abi_seed(tail(names), funs, ftypes, cands, candlist)
            } else {
                let mres = xa_analyze_fn_body_with(params, body);
                if (head(mres).is_none() && (nth(1, mres)).is_none() && (nth(2, mres)).is_none()) {
                    xa_o2_f64abi_seed(tail(names), funs, ftypes, xa_sb_put(fn_, true, cands), cons(fn_, candlist))
                } else {
                    xa_o2_f64abi_seed(tail(names), funs, ftypes, cands, candlist)
                }
            }
        }
    }
}

/// Prunes any `$f64` ABI candidate whose body fails verification under the current surviving set.
pub fn xa_o2_f64abi_fixpt_step(todo: Val, ftypes: Val, stypes: Val, funs: Val, curset: Val, hasraw: Val, nextset: Val, nextlist: Val, changed: Val) -> Val {
    if todo.is_none() {
        if al_truthy(&(changed)) {
            xa_o2_f64abi_fixpt(nextlist, ftypes, stypes, funs, nextset, hasraw)
        } else {
            curset
        }
    } else {
        let fn_ = head(todo);
        if al_truthy(&(xa_o2_f64abi_fn_ok_p(fn_, ftypes, stypes, funs, curset, hasraw))) {
            xa_o2_f64abi_fixpt_step(tail(todo), ftypes, stypes, funs, curset, hasraw, xa_sb_put(fn_, true, nextset), cons(fn_, nextlist), changed)
        } else {
            xa_o2_f64abi_fixpt_step(tail(todo), ftypes, stypes, funs, curset, hasraw, nextset, nextlist, true)
        }
    }
}

/// Greatest-fixpoint loop converging on the set of functions eligible for unboxed `$f64` cross-call entry points.
pub fn xa_o2_f64abi_fixpt(candlist: Val, ftypes: Val, stypes: Val, funs: Val, curset: Val, hasraw: Val) -> Val {
    if candlist.is_none() {
        None
    } else {
        xa_o2_f64abi_fixpt_step(candlist, ftypes, stypes, funs, curset, hasraw, None, None, None)
    }
}

/// Computes the `$f64` dual-entry ABI table (when whole-program `-O2`, untraced, non-sandbox, no
/// contracts/retguard) and stores it in `lintbl` slot 7.
pub fn xa_o2_attach_f64abi(mod_: Val) -> Val {
    if (xa_cmod_o2_p(mod_).is_none() ||
        (!(xa_cmod_xcmobjpfx(mod_).len() == 0)) ||
        (!xa_cmod_xcmprof(mod_).is_none()) ||
        al_truthy(&(xa_cmod_sandbox_p(mod_))) ||
        al_truthy(&({
            let tfn = xa_cmod_trace_fn(mod_);
            if tfn.is_none() {
                None
            } else {
                (tfn.len() > 0)
            }
        })) ||
        al_truthy(&(xa_cmod_contracts_p(mod_))) ||
        (!xa_cmod_retguard(mod_).is_none())) {
        mod_
    } else {
        let tt = xa_cmod_typtbl(mod_);
        let ft = (if tt.is_none() { None } else { head(tt) });
        let st = (if tt.is_none() { None } else { head(tail(tt)) });
        let hasraw = xa_o2_mod_has_raw_struct_p(mod_);
        let sr = xa_o2_f64abi_seed(xa_cmod_xcmfunord(mod_), xa_cmod_xcmfuns(mod_), ft, None, None);
        let f64t = xa_o2_f64abi_fixpt(tail(sr), ft, st, xa_cmod_xcmfuns(mod_), head(sr), hasraw);
        if f64t.is_none() {
            mod_
        } else {
            let lt = xa_cmod_lintbl(mod_);
            let nlt = vec![
                xa_lintbl_cons(lt),
                xa_lintbl_vec(lt),
                xa_lintbl_map(lt),
                xa_lintbl_rev(lt),
                xa_lintbl_noalloc(lt),
                xa_lintbl_total(lt),
                xa_lintbl_bce(lt),
                f64t
            ];
            xa_cmod_set_lintbl(mod_, nlt)
        }
    }
}

/// Returns the tail (result-producing) expression of a non-empty sequence for multi-value return analysis.
pub fn xa_o2_mv_last_expr(xs: Val) -> Val {
    if tail(xs).is_none() {
        head(xs)
    } else {
        xa_o2_mv_last_expr(tail(xs))
    }
}

/// Recognizes an unshadowed `t` catch-all test in a `cond` clause.
pub fn xa_cond_is_default_p(test: Val, shadow_t: Val) -> Val {
    ((test == true) && shadow_t.is_none())
}

/// Recognizes an `else` or `t` default arm head in a `case` form.
pub fn xa_case_is_def_head_p(hd: Val) -> Val {
    if symbolp(hd).is_none() {
        None
    } else {
        let nm = hd.to_string();
        ((nm == "else") || (nm == "t"))
    }
}

/// Queues `cond` clause tail expressions for exact multi-value checking, failing if the final clause lacks a
/// `t` default.
pub fn xa_o2_mv_push_cond(cls: Val, curfn: Val, depth: Val, shad: Val, stk: Val) -> Val {
    if cls.is_none() {
        None
    } else {
        let cl = head(cls);
        if (pairp(cl).is_none() || pairp(tail(cl)).is_none()) {
            None
        } else {
            let nstk = cons(vec![xa_o2_mv_last_expr(tail(cl)), curfn, depth, shad], stk);
            if tail(cls).is_none() {
                if al_truthy(&(xa_cond_is_default_p(head(cl), xa_avl_get("t", shad)))) {
                    cons(true, nstk)
                } else {
                    None
                }
            } else {
                xa_o2_mv_push_cond(tail(cls), curfn, depth, shad, nstk)
            }
        }
    }
}

/// Queues `case` clause tail expressions for exact multi-value checking, failing if no `else`/`t` default arm exists.
pub fn xa_o2_mv_push_case(cls: Val, hasdef: Val, curfn: Val, depth: Val, shad: Val, stk: Val) -> Val {
    if cls.is_none() {
        if al_truthy(&(hasdef)) {
            cons(true, stk)
        } else {
            None
        }
    } else {
        let cl = head(cls);
        if (pairp(cl).is_none() || pairp(tail(cl)).is_none()) {
            None
        } else {
            let isdef = (if al_truthy(&(hasdef)) { hasdef } else { xa_case_is_def_head_p(head(cl)) });
            let nstk = cons(vec![xa_o2_mv_last_expr(tail(cl)), curfn, depth, shad], stk);
            xa_o2_mv_push_case(tail(cls), isdef, curfn, depth, shad, nstk)
        }
    }
}

/// Single-value return inference for undeclared callees: true when every tail
/// leaf of the (transitively inlined) body yields exactly one value. Forms that
/// may return several values (funcall, apply, nonlocal returns, ...) and
/// unknown shapes fail closed.
/// Forms (`funcall`, `apply`, `catch-return`, `return-val`) treated as opaque/multi-value in single-return inference.
pub fn xa_o2_single_ret_opaque_p(hn: Val) -> Val {
    let bn = xa_bi_name(hn);
    ((bn == "funcall") || ((bn == "apply") || ((bn == "catch-return") || (bn == "return-val"))))
}

/// Checks whether a direct or known-fn indirect call in tail position provably returns 1 value using
/// declared arity or transitive body inspection with cycle guard.
pub fn xa_o2_single_ret_call_target(hn: Val, check_arity: Val, argc: Val, stk: Val, seen: Val, tables: Val) -> Val {
    let frec = xa_sb_get_val(hn, head(tables));
    let declared = xa_sb_get_val(hn, nth(2, tables));
    if frec.is_none() {
        if (!(al_truthy(&(xa_sb_has_p(string_downcase(hn), nth(1, tables)))))) {
            if al_truthy(&(xa_builtin_info(xa_bi_name(hn)))) {
                xa_o2_single_ret_loop(stk, seen, tables)
            } else {
                None
            }
        } else {
            None
        }
    } else if (!declared.is_none()) {
        if (declared == 1) {
            xa_o2_single_ret_loop(stk, seen, tables)
        } else {
            None
        }
    } else if (!((xa_sb_has_p(hn, seen)).is_none())) {
        xa_o2_single_ret_loop(stk, seen, tables)
    } else if ((check_arity.is_none() || (argc == nth(1, frec))) && pairp(nth(3, frec))) {
        xa_o2_single_ret_loop(cons(vec![xa_o2_mv_last_expr(nth(3, frec)), hn, 0, xa_sym_set_add_list(nth(2, frec), None)], stk), xa_avl_put(hn, true, seen), tables)
    } else {
        None
    }
}

/// Checks whether a direct call in tail position provably returns 1 value using declared arity or transitive
/// body inspection with cycle guard.
pub fn xa_o2_single_ret_call(hn: Val, args: Val, stk: Val, seen: Val, tables: Val) -> Val {
    xa_o2_single_ret_call_target(hn, true, xa_list_len(args), stk, seen, tables)
}

/// Check every operand that short-circuit evaluation may return.
pub fn xa_o2_single_ret_push(args: Val, curfn: Val, shad: Val, stk: Val) -> Val {
    if args.is_none() {
        stk
    } else {
        xa_o2_single_ret_push(tail(args), curfn, shad, cons(vec![head(args), curfn, 0, shad], stk))
    }
}

/// Explicit-stack verifier proving every tail leaf of an undeclared callee returns exactly one value
/// (failing closed on opaque ops).
pub fn xa_o2_single_ret_loop(stk: Val, seen: Val, tables: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let item = head(stk);
        let rem = tail(stk);
        let expr = head(item);
        let curfn = nth(1, item);
        let shad = nth(3, item);
        if pairp(expr).is_none() {
            xa_o2_single_ret_loop(rem, seen, tables)
        } else if symbolp(head(expr)).is_none() {
            None
        } else {
            let hn = head(expr).to_string();
            let bn = xa_bi_name(hn);
            let args = tail(expr);
            if (!((xa_sb_has_p(hn, shad)).is_none())) {
                None
            } else if ((hn == "quote") || (hn == "lambda")) {
                xa_o2_single_ret_loop(rem, seen, tables)
            } else if (hn == "values") {
                if (xa_list_len(args) == 1) {
                    xa_o2_single_ret_loop(rem, seen, tables)
                } else {
                    None
                }
            } else if (hn == "__xa_uniq") {
                if pairp(tail(args)) {
                    xa_o2_single_ret_loop(cons(vec![nth(1, args), curfn, 0, shad], rem), seen, tables)
                } else {
                    None
                }
            } else if (((bn == "funcall") || (bn == "apply")) && (xa_sb_has_p(hn, head(tables))).is_none()) {
                if (pairp(args) && symbolp(head(args)) && (!head(args).is_none()) && (!(al_eq(head(args), true)))) {
                    let tnm = head(args).to_string();
                    let ta = xa_bi_alias_p(tnm);
                    let tb = (if al_truthy(&(ta)) { xa_bi_name(tnm) } else { tnm });
                    if ((tb == "funcall") || (tb == "apply")) {
                        None
                    } else if ((!al_truthy(&(ta))) && (!((xa_sb_has_p(tb, shad)).is_none()))) {
                        None
                    } else if al_truthy(&(ta)) {
                        if (!xa_builtin_info(tb).is_none()) {
                            xa_o2_single_ret_loop(rem, seen, tables)
                        } else {
                            None
                        }
                    } else if al_truthy(&(xa_sb_has_p(tb, head(tables)))) {
                        xa_o2_single_ret_call_target(tb, None, 0, rem, seen, tables)
                    } else if ((!(al_truthy(&(xa_sb_has_p(string_downcase(tb), nth(1, tables)))))) &&
                        (!xa_builtin_info(tb).is_none())) {
                        xa_o2_single_ret_loop(rem, seen, tables)
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else if (al_truthy(&(xa_o2_single_ret_opaque_p(hn))) && (xa_sb_has_p(hn, head(tables))).is_none()) {
                None
            } else if (hn == "if") {
                if pairp(tail(args)).is_none() {
                    None
                } else {
                    let s1 = (if pairp(tail(tail(args))) { cons(vec![nth(2, args), curfn, 0, shad], rem) } else { rem });
                    let s2 = cons(vec![nth(1, args), curfn, 0, shad], s1);
                    xa_o2_single_ret_loop(s2, seen, tables)
                }
            } else if ((hn == "and") || (hn == "or")) {
                xa_o2_single_ret_loop(xa_o2_single_ret_push(args, curfn, shad, rem), seen, tables)
            } else if ((hn == "progn") || (hn == "with-arena")) {
                if pairp(args).is_none() {
                    xa_o2_single_ret_loop(rem, seen, tables)
                } else {
                    xa_o2_single_ret_loop(cons(vec![xa_o2_mv_last_expr(args), curfn, 0, shad], rem), seen, tables)
                }
            } else if ((hn == "let") || (hn == "let*")) {
                if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                    None
                } else {
                    let nshad = xa_sym_set_add_list(xa_o2_let_bnd_names(head(args), None), shad);
                    xa_o2_single_ret_loop(cons(vec![xa_o2_mv_last_expr(tail(args)), curfn, 0, nshad], rem), seen, tables)
                }
            } else if ((hn == "mv-let") || (hn == "bind")) {
                if (pairp(args).is_none() || pairp(tail(args)).is_none() || pairp(tail(tail(args))).is_none()) {
                    None
                } else {
                    let nshad = xa_sym_set_add_list(head(args), shad);
                    xa_o2_single_ret_loop(cons(vec![xa_o2_mv_last_expr(tail(tail(args))), curfn, 0, nshad], rem), seen, tables)
                }
            } else if (hn == "cond") {
                let res = xa_o2_mv_push_cond(args, curfn, 0, shad, rem);
                if res.is_none() {
                    None
                } else {
                    xa_o2_single_ret_loop(tail(res), seen, tables)
                }
            } else if (hn == "case") {
                if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                    None
                } else {
                    let res = xa_o2_mv_push_case(tail(args), None, curfn, 0, shad, rem);
                    if res.is_none() {
                        None
                    } else {
                        xa_o2_single_ret_loop(tail(res), seen, tables)
                    }
                }
            } else if (hn == "->>") {
                if pairp(args).is_none() {
                    None
                } else if tail(args).is_none() {
                    xa_o2_single_ret_loop(cons(vec![head(args), curfn, 0, shad], rem), seen, tables)
                } else {
                    let ls = xa_o2_mv_last_expr(tail(args));
                    if symbolp(ls) {
                        let lhn = ls.to_string();
                        if ((!((xa_sb_has_p(lhn, shad)).is_none())) ||
                            (al_truthy(&(xa_o2_single_ret_opaque_p(lhn))) && (xa_sb_has_p(lhn, head(tables))).is_none())) {
                            None
                        } else {
                            xa_o2_single_ret_call_target(lhn, None, 0, rem, seen, tables)
                        }
                    } else if (pairp(ls) && symbolp(head(ls))) {
                        let lhn = head(ls).to_string();
                        if ((!((xa_sb_has_p(lhn, shad)).is_none())) ||
                            (al_truthy(&(xa_o2_single_ret_opaque_p(lhn))) && (xa_sb_has_p(lhn, head(tables))).is_none())) {
                            None
                        } else {
                            xa_o2_single_ret_call_target(lhn, None, 0, rem, seen, tables)
                        }
                    } else {
                        None
                    }
                }
            } else {
                xa_o2_single_ret_call(hn, args, rem, seen, tables)
            }
        }
    }
}

/// Proves a direct call can replace its primary value with a scalar temporary without losing secondary values.
pub fn xa_o2_function_single_ret_p(callee: Val, funs: Val, globs: Val, retcnts: Val) -> Val {
    let declared = xa_sb_get_val(callee, retcnts);
    let frec = xa_sb_get_val(callee, funs);
    if (declared == 1) {
        true
    } else if (!declared.is_none()) {
        None
    } else if (frec.is_none() || (pairp(nth(3, frec))).is_none()) {
        None
    } else {
        xa_o2_single_ret_loop(vec![vec![xa_o2_mv_last_expr(nth(3, frec)), callee, 0, xa_sym_set_add_list(nth(2, frec), None)]], xa_avl_put(callee, true, None), vec![funs, globs, retcnts])
    }
}

