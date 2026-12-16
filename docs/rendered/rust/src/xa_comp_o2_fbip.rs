// [Alien pure view (rust) | 165 fns, 0 structs | 0 effectful]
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
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Pushes a sequence onto the FBIP linear-spine verifier stack, passing `tail` only to the final expression.
pub fn xa_o2_lin_push_seq(xs: Val, tail_2: Val, active: Val, shad: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else if tail(xs).is_none() {
        cons(vec![head(xs), tail_2, active, shad], stk)
    } else {
        xa_o2_lin_push_seq(tail(xs), tail_2, active, shad, cons(vec![head(xs), None, active, shad], stk))
    }
}

/// Pushes non-tail expressions onto the FBIP linear-spine verifier stack.
pub fn xa_o2_lin_push_all_nontail(xs: Val, active: Val, shad: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_o2_lin_push_all_nontail(tail(xs), active, shad, cons(vec![head(xs), None, active, shad], stk))
    }
}

/// Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP linear-spine verifier stack.
pub fn xa_o2_lin_push_cond(cls: Val, tail_2: Val, active: Val, shad: Val, stk: Val) -> Val {
    if cls.is_none() {
        cons(true, stk)
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            None
        } else if tail(cl).is_none() {
            xa_o2_lin_push_cond(tail(cls), tail_2, active, shad, cons(vec![head(cl), None, active, shad], stk))
        } else {
            xa_o2_lin_push_cond(tail(cls), tail_2, active, shad, cons(vec![head(cl), None, active, shad], xa_o2_lin_push_seq(tail(cl), tail_2, active, shad, stk)))
        }
    }
}

/// Validates and pushes `case` clause bodies onto the FBIP linear-spine verifier stack.
pub fn xa_o2_lin_push_case(cls: Val, tail_2: Val, active: Val, shad: Val, stk: Val) -> Val {
    if cls.is_none() {
        cons(true, stk)
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            None
        } else {
            xa_o2_lin_push_case(tail(cls), tail_2, active, shad, xa_o2_lin_push_seq(tail(cl), tail_2, active, shad, stk))
        }
    }
}

/// Finds a `let` binding `(tl (cdr active))` that transfers linear-spine ownership from `active` to `tl`.
pub fn xa_o2_lin_find_cdr_alias(bnds: Val, active: Val, shad: Val, idx: Val) -> Val {
    if (bnds.is_none() || (!((xa_sb_has_p("cdr", shad)).is_none()))) {
        None
    } else {
        let b = head(bnds);
        if al_truthy(&(xa_o2_is_cdr_of_p(nth(1, b), active))) {
            cons(idx, xa_mac_bnd_var(b).to_string())
        } else {
            xa_o2_lin_find_cdr_alias(tail(bnds), active, shad, (idx + 1))
        }
    }
}

/// Collects all `let` RHSs other than the `cdr`-transfer binding for non-tail linearity checking.
pub fn xa_o2_lin_other_rhss(bnds: Val, skip: Val, idx: Val, acc: Val) -> Val {
    if bnds.is_none() {
        reverse(acc)
    } else if (idx == skip) {
        xa_o2_lin_other_rhss(tail(bnds), skip, (idx + 1), acc)
    } else {
        xa_o2_lin_other_rhss(tail(bnds), skip, (idx + 1), cons(nth(1, head(bnds)), acc))
    }
}

/// FBIP linear-spine step for `let`: handles ownership transfer via `(tl (cdr active))` when `active` is dead afterward.
pub fn xa_o2_lin_let(args: Val, tail_2: Val, active: Val, shad: Val, rem: Val) -> Val {
    if (pairp(args).is_none() ||
        pairp(tail(args)).is_none() ||
        xa_o2_sc_let_bnds_ok_p(head(args)).is_none()) {
        None
    } else {
        let bnds = head(args);
        let lbody = tail(args);
        let nshad = xa_sym_set_add_list(xa_cap_let_names(bnds, None), shad);
        let ahit = (if al_truthy(&(active)) { xa_o2_lin_find_cdr_alias(bnds, active, shad, 0) } else { None });
        if ahit.is_none() {
            let isshad = (if al_truthy(&(active)) { xa_o2_bnd_names_has_p(bnds, active) } else { None });
            let nact = (if al_truthy(&(isshad)) { None } else { active });
            let s1 = xa_o2_lin_push_seq(lbody, tail_2, nact, nshad, rem);
            cons(true, xa_o2_lin_push_all_nontail(xa_o2_collect_rhss(bnds, None), active, shad, s1))
        } else {
            let aidx = head(ahit);
            let aname = tail(ahit);
            if al_truthy(&(xa_o2_let_other_binds_p(bnds, aidx, 0, aname))) {
                None
            } else if ((!(aname == active)) && al_truthy(&(xa_exprs_use_var_p(lbody, active)))) {
                None
            } else {
                let orhs = xa_o2_lin_other_rhss(bnds, aidx, 0, None);
                let s1 = xa_o2_lin_push_seq(lbody, tail_2, aname, nshad, rem);
                cons(true, xa_o2_lin_push_all_nontail(orhs, active, shad, s1))
            }
        }
    }
}

/// FBIP linear-spine step for `let*`: tracks sequential `cdr` ownership transfer and variable shadowing.
pub fn xa_o2_lin_letstar(args: Val, tail_2: Val, active: Val, shad: Val, rem: Val) -> Val {
    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
        None
    } else {
        let bnds = head(args);
        let lbody = tail(args);
        if bnds.is_none() {
            cons(true, xa_o2_lin_push_seq(lbody, tail_2, active, shad, rem))
        } else {
            let b0 = head(bnds);
            if (pairp(b0).is_none() || pairp(tail(b0)).is_none() || symbolp(xa_mac_bnd_var(b0)).is_none()) {
                None
            } else {
                let v0 = xa_mac_bnd_var(b0).to_string();
                let rhs0 = nth(1, b0);
                let rest = tail(bnds);
                let rscope = (if rest.is_none() { lbody } else { vec![cons(sym("let*"), cons(rest, lbody))] });
                let nshad = xa_avl_put(v0, true, shad);
                if (al_truthy(&(active)) &&
                    (xa_sb_has_p("cdr", shad)).is_none() &&
                    al_truthy(&(xa_o2_is_cdr_of_p(rhs0, active)))) {
                    if ((!(v0 == active)) && al_truthy(&(xa_exprs_use_var_p(rscope, active)))) {
                        None
                    } else {
                        cons(true, xa_o2_lin_push_seq(rscope, tail_2, v0, nshad, rem))
                    }
                } else {
                    let nact = (if (al_truthy(&(active)) && (v0 == active)) { None } else { active });
                    let s1 = xa_o2_lin_push_seq(rscope, tail_2, nact, nshad, rem);
                    cons(true, cons(vec![rhs0, None, active, shad], s1))
                }
            }
        }
    }
}

/// Classifies parameter `k` in a self-TCO call as pass-through (`0`), `(cons e active)` (`1`), or reusable
/// `(cons e (cdr active))` (`2`).
pub fn xa_o2_lin_self_arg_k(ak: Val, active: Val, shad: Val) -> Val {
    if al_truthy(&(xa_o2_is_var_p(ak, active))) {
        cons(0, None)
    } else if ((xa_sb_has_p("cdr", shad)).is_none() && al_truthy(&(xa_o2_is_cdr_of_p(ak, active)))) {
        cons(0, None)
    } else if (pairp(ak) &&
        symbolp(head(ak)) &&
        (head(ak).to_string() == "cons") &&
        (xa_sb_has_p("cons", shad)).is_none() &&
        (xa_list_len(tail(ak)) == 2)) {
        let e = nth(1, ak);
        let tl = nth(2, ak);
        if al_truthy(&(xa_o2_is_var_p(tl, active))) {
            cons(1, e)
        } else if ((xa_sb_has_p("cdr", shad)).is_none() && al_truthy(&(xa_o2_is_cdr_of_p(tl, active)))) {
            cons(2, e)
        } else {
            None
        }
    } else {
        None
    }
}

/// Pushes all self-TCO call arguments other than linear parameter `k` as non-tail escape checks.
pub fn xa_o2_lin_push_other_args(args: Val, idx: Val, k: Val, active: Val, shad: Val, stk: Val) -> Val {
    if args.is_none() {
        stk
    } else if (idx == k) {
        xa_o2_lin_push_other_args(tail(args), (idx + 1), k, active, shad, stk)
    } else {
        xa_o2_lin_push_other_args(tail(args), (idx + 1), k, active, shad, cons(vec![head(args), None, active, shad], stk))
    }
}

/// Explicit-stack FBIP linear-spine checker proving a list parameter never escapes and has at least one
/// reusable `(cons e (cdr xs))` self-TCO.
pub fn xa_o2_lin_loop(stk: Val, fname: Val, arity: Val, k: Val, has_reuse: Val) -> Val {
    if stk.is_none() {
        has_reuse
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let expr = nth(0, it);
        let tail_2 = nth(1, it);
        let active = nth(2, it);
        let shad = nth(3, it);
        if symbolp(expr) {
            if (al_truthy(&(active)) && (expr.to_string() == active)) {
                None
            } else {
                xa_o2_lin_loop(rem, fname, arity, k, has_reuse)
            }
        } else if pairp(expr).is_none() {
            xa_o2_lin_loop(rem, fname, arity, k, has_reuse)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_o2_lin_loop(xa_o2_lin_push_all_nontail(expr, active, shad, rem), fname, arity, k, has_reuse)
            } else {
                let hn = hd.to_string();
                if (al_truthy(&(active)) && (hn == active)) {
                    None
                } else if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_o2_lin_loop(rem, fname, arity, k, has_reuse)
                } else if (hn == "with-arena") {
                    if (al_truthy(&(active)) && al_truthy(&(xa_exprs_use_var_p(args, active)))) {
                        None
                    } else {
                        xa_o2_lin_loop(xa_o2_lin_push_all_nontail(args, None, shad, rem), fname, arity, k, has_reuse)
                    }
                } else if (hn == "__xa_uniq") {
                    xa_o2_lin_loop((if pairp(tail(args)) { cons(vec![nth(1, args), tail_2, active, shad], rem) } else { rem }), fname, arity, k, has_reuse)
                } else if (hn == "if") {
                    xa_o2_lin_if(args, tail_2, active, shad, rem, fname, arity, k, has_reuse)
                } else if ((hn == "and") || (hn == "or") || (hn == "progn")) {
                    xa_o2_lin_loop(xa_o2_lin_push_seq(args, tail_2, active, shad, rem), fname, arity, k, has_reuse)
                } else if (hn == "cond") {
                    let cr = xa_o2_lin_push_cond(args, tail_2, active, shad, rem);
                    if cr.is_none() {
                        None
                    } else {
                        xa_o2_lin_loop(tail(cr), fname, arity, k, has_reuse)
                    }
                } else if (hn == "case") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else {
                        let cr = xa_o2_lin_push_case(tail(args), tail_2, active, shad, cons(vec![head(args), None, active, shad], rem));
                        if cr.is_none() {
                            None
                        } else {
                            xa_o2_lin_loop(tail(cr), fname, arity, k, has_reuse)
                        }
                    }
                } else if (hn == "let") {
                    let lr = xa_o2_lin_let(args, tail_2, active, shad, rem);
                    if lr.is_none() {
                        None
                    } else {
                        xa_o2_lin_loop(tail(lr), fname, arity, k, has_reuse)
                    }
                } else if (hn == "let*") {
                    let lr = xa_o2_lin_letstar(args, tail_2, active, shad, rem);
                    if lr.is_none() {
                        None
                    } else {
                        xa_o2_lin_loop(tail(lr), fname, arity, k, has_reuse)
                    }
                } else if (hn == "mv-let") {
                    if (pairp(args).is_none() ||
                        pairp(tail(args)).is_none() ||
                        pairp(tail(tail(args))).is_none() ||
                        xa_o2_sc_all_syms_p(head(args)).is_none()) {
                        None
                    } else {
                        let vars = head(args);
                        let nact = if (al_truthy(&(active)) && al_truthy(&(xa_euv_sym_in_list_p(vars, active)))) {
                            None
                        } else {
                            active
                        };
                        let nshad = xa_sym_set_add_list(vars, shad);
                        let s1 = xa_o2_lin_push_seq(tail(tail(args)), tail_2, nact, nshad, rem);
                        xa_o2_lin_loop(cons(vec![nth(1, args), None, active, shad], s1), fname, arity, k, has_reuse)
                    }
                } else if (hn == "lambda") {
                    if (pairp(args).is_none() || xa_o2_sc_all_syms_p(head(args)).is_none()) {
                        None
                    } else if (al_truthy(&(active)) &&
                        (!(al_truthy(&(xa_euv_sym_in_list_p(head(args), active))))) &&
                        al_truthy(&(xa_exprs_use_var_p(tail(args), active)))) {
                        None
                    } else {
                        let nshad = xa_sym_set_add_list(head(args), shad);
                        xa_o2_lin_loop(xa_o2_lin_push_all_nontail(tail(args), None, nshad, rem), fname, arity, k, has_reuse)
                    }
                } else if (hn == "__xa_setq") {
                    if (pairp(args).is_none() || symbolp(head(args)).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else if (al_truthy(&(active)) && (head(args).to_string() == active)) {
                        None
                    } else {
                        xa_o2_lin_loop(cons(vec![nth(1, args), None, active, shad], rem), fname, arity, k, has_reuse)
                    }
                } else if (al_truthy(&(active)) && al_truthy(&(xa_o2_lin_safe_read_p(hn, args, active, shad)))) {
                    xa_o2_lin_loop(rem, fname, arity, k, has_reuse)
                } else if ((hn == fname) && (xa_sb_has_p(hn, shad)).is_none()) {
                    if (tail_2.is_none() || active.is_none() || (!(xa_list_len(args) == arity))) {
                        None
                    } else {
                        let akres = xa_o2_lin_self_arg_k(nth(k, args), active, shad);
                        if akres.is_none() {
                            None
                        } else {
                            let kind = head(akres);
                            let nreuse = (if (kind == 2) { true } else { has_reuse });
                            let s1 = xa_o2_lin_push_other_args(args, 0, k, active, shad, rem);
                            let s2 = (if (kind == 0) { s1 } else { cons(vec![tail(akres), None, active, shad], s1) });
                            xa_o2_lin_loop(s2, fname, arity, k, nreuse)
                        }
                    }
                } else {
                    xa_o2_lin_loop(xa_o2_lin_push_all_nontail(args, active, shad, rem), fname, arity, k, has_reuse)
                }
            }
        }
    }
}

/// FBIP linear-spine step for 2- and 3-arg `if`, keeping condition non-tail and propagating `tail` to branches.
pub fn xa_o2_lin_if(args: Val, tail_2: Val, active: Val, shad: Val, rem: Val, fname: Val, arity: Val, k: Val, has_reuse: Val) -> Val {
    let argc = xa_list_len(args);
    if (argc == 2) {
        let s1 = cons(vec![nth(1, args), tail_2, active, shad], rem);
        xa_o2_lin_loop(cons(vec![head(args), None, active, shad], s1), fname, arity, k, has_reuse)
    } else if (argc == 3) {
        let s1 = cons(vec![nth(2, args), tail_2, active, shad], rem);
        let s2 = cons(vec![nth(1, args), tail_2, active, shad], s1);
        xa_o2_lin_loop(cons(vec![head(args), None, active, shad], s2), fname, arity, k, has_reuse)
    } else {
        xa_o2_lin_loop(xa_o2_lin_push_all_nontail(args, active, shad, rem), fname, arity, k, has_reuse)
    }
}

/// Whitelist of non-escaping reads (`car`, `null`, `pairp`) permitted on an active FBIP linear-spine variable.
pub fn xa_o2_lin_safe_read_p(hn: Val, args: Val, active: Val, shad: Val) -> Val {
    if ((!((xa_sb_has_p(hn, shad)).is_none())) || (!(xa_list_len(args) == 1))) {
        None
    } else {
        let a0 = head(args);
        if (hn == "car") {
            xa_o2_is_var_p(a0, active)
        } else if ((hn == "null") || (hn == "pairp")) {
            al_or(
                xa_o2_is_var_p(a0, active),
                || (if (xa_sb_has_p("cdr", shad)).is_none() { xa_o2_is_cdr_of_p(a0, active) } else { None })
            )
        } else {
            None
        }
    }
}

/// Verifies whether parameter `k` of a function satisfies FBIP linear-spine ownership across its body.
pub fn xa_o2_check_linear_body(fname: Val, arity: Val, k: Val, pname: Val, params: Val, body: Val) -> Val {
    let shad0 = xa_sym_set_add_list(params, None);
    xa_o2_lin_loop(xa_o2_lin_push_seq(body, true, pname, shad0, None), fname, arity, k, None)
}

/// Ensures `car`, `cdr`, `null`, and `pairp` are unshadowed before certifying a function for FBIP linear-spine reuse.
pub fn xa_o2_lin_reads_unshadowed_p(bs: Val) -> Val {
    (
        (xa_o2_shadowed_p("car", bs)).is_none() &&
        (
            (xa_o2_shadowed_p("cdr", bs)).is_none() &&
            ((xa_o2_shadowed_p("null", bs)).is_none() && (xa_o2_shadowed_p("pairp", bs)).is_none())
        )
    )
}

/// Computes initial per-parameter FBIP linear-spine candidate flags for unmutated, uncaptured parameters.
pub fn xa_o2_lin_init_flags(fname: Val, arity: Val, params: Val, idx: Val, allparams: Val, body: Val, mset: Val, cset: Val, has1: Val, acc: Val, bs: Val) -> Val {
    if params.is_none() {
        if al_truthy(&(has1)) {
            cons(true, reverse(acc))
        } else {
            None
        }
    } else {
        let pn = head(params).to_string();
        let ok = if (xa_sb_has_p(pn, mset)).is_none() {
            if (xa_sb_has_p(pn, cset)).is_none() {
                if al_truthy(&(xa_o2_lin_reads_unshadowed_p(bs))) {
                    xa_o2_check_linear_body(fname, arity, idx, pn, allparams, body)
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        let flg = (if al_truthy(&(ok)) { 1 } else { 0 });
        let nh = (if al_truthy(&(ok)) { true } else { has1 });
        xa_o2_lin_init_flags(fname, arity, tail(params), (idx + 1), allparams, body, mset, cset, nh, cons(flg, acc), bs)
    }
}

/// Spine-walking step for `xa-o2-body-mentions-tbl-loop` pushing only nested compound subforms onto `stk`.
pub fn xa_o2_body_mentions_spine(e: Val, stk: Val, tbl: Val) -> Val {
    if pairp(e) {
        let hd = head(e);
        if symbolp(hd) {
            if al_truthy(&(xa_sb_has_p(hd.to_string(), tbl))) {
                true
            } else {
                xa_o2_body_mentions_spine(tail(e), stk, tbl)
            }
        } else if pairp(hd) {
            xa_o2_body_mentions_spine(tail(e), cons(hd, stk), tbl)
        } else {
            xa_o2_body_mentions_spine(tail(e), stk, tbl)
        }
    } else if (symbolp(e) && al_truthy(&(xa_sb_has_p(e.to_string(), tbl)))) {
        true
    } else {
        xa_o2_body_mentions_tbl_loop(stk, tbl)
    }
}

/// Fast O(AST) membership scan returning true if any symbol in `stk` appears as a key in `tbl`.
pub fn xa_o2_body_mentions_tbl_loop(stk: Val, tbl: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if pairp(e) {
            xa_o2_body_mentions_spine(e, rem, tbl)
        } else if symbolp(e) {
            if al_truthy(&(xa_sb_has_p(e.to_string(), tbl))) {
                true
            } else {
                xa_o2_body_mentions_tbl_loop(rem, tbl)
            }
        } else {
            xa_o2_body_mentions_tbl_loop(rem, tbl)
        }
    }
}

/// Explicit-stack single-pass bitmask scan of a function body for FBIP eligibility:
/// bit 0 = self-call `fname`, bit 1 = `cons`, bit 2 = vector-set/`put`/`axpy`, bit 3 = `map-put`/`put`, bit 4 = `reverse`.
/// Walks all sub-forms without skipping `quote`/`__xa_vec_lit` heads so executable `(case k (quote ...))` /
/// `(let ((quote ...)))` forms are never missed; exact FBIP verifiers run next on matching candidates.
pub fn xa_o2_fbip_body_mask_loop(stk: Val, fname: Val, mask: Val) -> Val {
    if (stk.is_none() || (mask == 31)) {
        mask
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if pairp(e).is_none() {
            xa_o2_fbip_body_mask_loop(rem, fname, mask)
        } else {
            let hd = head(e);
            if symbolp(hd) {
                let hn = hd.to_string();
                let m1 = (if (hn == fname) { (mask | 1) } else { mask });
                let m2 = (if (hn == "cons") { (m1 | 2) } else { (if (hn == "put") { (m1 | 12) } else { (if (hn == "map-put") { (m1 | 8) } else { (if (hn == "reverse") { (m1 | 16) } else { (if ((hn == "i64-vec-set") ||
                    (hn == "vec-set") ||
                    (hn == "f64-vec-set") ||
                    (hn == "f32-vec-set") ||
                    (hn == "i32-vec-set") ||
                    (hn == "u8-vec-set") ||
                    (hn == "u8-vec-set-u16") ||
                    (hn == "u8-vec-set-u32") ||
                    (hn == "u8-vec-set-u56") ||
                    (hn == "f64-vec-axpy")) { (m1 | 4) } else { m1 }) }) }) }) });
                xa_o2_fbip_body_mask_loop(cons(tail(e), rem), fname, m2)
            } else {
                xa_o2_fbip_body_mask_loop(cons(hd, cons(tail(e), rem)), fname, mask)
            }
        }
    }
}

/// Verifies an external call-site argument builds a freshly owned list spine (`nil`, `list`, or nested
/// `cons` ending in fresh spine).
pub fn xa_o2_fresh_spine_p(expr: Val, shad: Val, mod_: Val) -> Val {
    if expr.is_none() {
        true
    } else if symbolp(expr) {
        ((expr.to_string() == "nil") && (xa_sb_has_p("nil", shad)).is_none())
    } else if pairp(expr).is_none() {
        None
    } else {
        let hd = head(expr);
        if symbolp(hd).is_none() {
            None
        } else {
            let hn = hd.to_string();
            if (hn == "list") {
                ((xa_sb_has_p("list", shad)).is_none() && (xa_sb_get("list", xa_cmod_xcmfuns(mod_))).is_none())
            } else if (hn == "cons") {
                if ((xa_sb_has_p("cons", shad)).is_none() &&
                    (xa_sb_get("cons", xa_cmod_xcmfuns(mod_))).is_none() &&
                    pairp(tail(expr)) &&
                    pairp(tail(tail(expr))) &&
                    tail(tail(tail(expr))).is_none()) {
                    xa_o2_fresh_spine_p(nth(2, expr), shad, mod_)
                } else {
                    None
                }
            } else if (hn == "quote") {
                (pairp(tail(expr)) && ((nth(1, expr)).is_none() && tail(tail(expr)).is_none()))
            } else {
                None
            }
        }
    }
}

/// Intersects an external call site's fresh-spine proofs against a callee's FBIP linear-spine parameter flags.
pub fn xa_o2_lin_merge_ext(args: Val, flags: Val, shad: Val, mod_: Val, acc: Val) -> Val {
    if flags.is_none() {
        reverse(acc)
    } else {
        let flg = head(flags);
        if (flg == 0) {
            xa_o2_lin_merge_ext(tail(args), tail(flags), shad, mod_, cons(0, acc))
        } else if al_truthy(&(xa_o2_fresh_spine_p(head(args), shad, mod_))) {
            xa_o2_lin_merge_ext(tail(args), tail(flags), shad, mod_, cons(1, acc))
        } else {
            xa_o2_lin_merge_ext(tail(args), tail(flags), shad, mod_, cons(0, acc))
        }
    }
}

/// Records a direct call site against the FBIP linear-spine table, marking escape on arity mismatch and
/// skipping self-calls.
pub fn xa_o2_lin_record_call(hname: Val, args: Val, curfn: Val, shad: Val, mod_: Val, tbl: Val) -> Val {
    let hit = xa_sb_get(hname, tbl);
    if hit.is_none() {
        tbl
    } else {
        let ent = tail(hit);
        if (nth(1, ent) == 1) {
            tbl
        } else {
            let frec = tail(xa_sb_get(hname, xa_cmod_xcmfuns(mod_)));
            if (!(xa_list_len(args) == nth(1, frec))) {
                xa_fp_mark_escape(hname, tbl)
            } else if (hname == curfn) {
                tbl
            } else {
                let nflags = xa_o2_lin_merge_ext(args, nth(2, ent), shad, mod_, None);
                xa_sb_put(hname, vec![1, 0, nflags], tbl)
            }
        }
    }
}

/// Explicit-stack call-site and escape scanner verifying all external callers pass fresh spines to FBIP
/// linear-spine callees.
pub fn xa_o2_lin_scan_loop(stk: Val, curfn: Val, mod_: Val, tbl: Val) -> Val {
    if stk.is_none() {
        tbl
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let expr = head(top);
        let shad = tail(top);
        if symbolp(expr) {
            let nm = expr.to_string();
            if (xa_sb_has_p(nm, shad)).is_none() {
                xa_o2_lin_scan_loop(rem, curfn, mod_, xa_fp_mark_escape(nm, tbl))
            } else {
                xa_o2_lin_scan_loop(rem, curfn, mod_, tbl)
            }
        } else if pairp(expr).is_none() {
            xa_o2_lin_scan_loop(rem, curfn, mod_, tbl)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_o2_lin_scan_loop(xa_push_exprs_with(shad, rem, expr), curfn, mod_, tbl)
            } else {
                let hn = hd.to_string();
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_o2_lin_scan_loop(rem, curfn, mod_, tbl)
                } else if (hn == "case") {
                    xa_o2_lin_scan_loop(cons(cons(head(args), shad), xa_push_case_clauses(tail(args), shad, rem)), curfn, mod_, tbl)
                } else if (hn == "let") {
                    let bnds = head(args);
                    let s1 = xa_push_let_rhss(bnds, shad, rem);
                    let nshad = xa_sym_set_add_list(xa_cap_let_names(bnds, None), shad);
                    xa_o2_lin_scan_loop(xa_push_exprs_with(nshad, s1, tail(args)), curfn, mod_, tbl)
                } else if (hn == "let*") {
                    let res = xa_o2_ord_push_letstar(head(args), shad, rem);
                    xa_o2_lin_scan_loop(xa_push_exprs_with(head(res), tail(res), tail(args)), curfn, mod_, tbl)
                } else if (hn == "mv-let") {
                    let s1 = cons(cons(nth(1, args), shad), rem);
                    let nshad = xa_sym_set_add_list(head(args), shad);
                    xa_o2_lin_scan_loop(xa_push_exprs_with(nshad, s1, tail(tail(args))), curfn, mod_, tbl)
                } else if (hn == "lambda") {
                    let nshad = xa_sym_set_add_list(head(args), shad);
                    xa_o2_lin_scan_loop(xa_push_exprs_with(nshad, rem, tail(args)), curfn, mod_, tbl)
                } else if (hn == "cond") {
                    xa_o2_lin_scan_loop(xa_push_cond_clauses(args, shad, rem), curfn, mod_, tbl)
                } else if (hn == "__xa_setq") {
                    xa_o2_lin_scan_loop(cons(cons(nth(1, args), shad), rem), curfn, mod_, tbl)
                } else {
                    let tbl2 = if (xa_sb_has_p(hn, shad)).is_none() {
                        xa_o2_lin_record_call(hn, args, curfn, shad, mod_, tbl)
                    } else {
                        tbl
                    };
                    xa_o2_lin_scan_loop(xa_push_exprs_with(shad, rem, args), curfn, mod_, tbl2)
                }
            }
        }
    }
}

/// Scans every function body in the module to validate external callers of FBIP linear-spine candidates.
pub fn xa_o2_lin_scan_defuns(names: Val, mod_: Val, tbl: Val) -> Val {
    if names.is_none() {
        tbl
    } else {
        let fn_ = head(names);
        let frec = tail(xa_sb_get(fn_, xa_cmod_xcmfuns(mod_)));
        let body = nth(3, frec);
        if (xa_o2_body_mentions_tbl_loop(body, tbl)).is_none() {
            xa_o2_lin_scan_defuns(tail(names), mod_, tbl)
        } else {
            let shad0 = xa_sym_set_add_list(nth(2, frec), None);
            let stk0 = xa_push_exprs_with(shad0, None, body);
            let tbl2 = xa_o2_lin_scan_loop(stk0, fn_, mod_, tbl);
            xa_o2_lin_scan_defuns(tail(names), mod_, tbl2)
        }
    }
}

/// Rejects FBIP linear-spine analysis module-wide if any user function redefines `car`, `cdr`, `cons`,
/// `null`, or `pairp`.
pub fn xa_o2_lin_ops_shadowed_p(funs: Val) -> Val {
    (
        (!((xa_sb_get("car", funs)).is_none())) ||
        (
            (!((xa_sb_get("cdr", funs)).is_none())) ||
            (
                (!((xa_sb_get("cons", funs)).is_none())) ||
                ((!((xa_sb_get("null", funs)).is_none())) || (!((xa_sb_get("pairp", funs)).is_none())))
            )
        )
    )
}

/// Collects parameter names whose finalized FBIP linear-ownership flag remained `1`.
pub fn xa_o2_lin_collect_names(params: Val, flags: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else if (head(flags) == 1) {
        xa_o2_lin_collect_names(tail(params), tail(flags), cons(head(params).to_string(), acc))
    } else {
        xa_o2_lin_collect_names(tail(params), tail(flags), acc)
    }
}

/// Extracts proven linear-spine parameter name lists for called, non-escaped functions into the FBIP table.
pub fn xa_o2_lin_finalize(names: Val, funs: Val, rawtbl: Val, out: Val) -> Val {
    if names.is_none() {
        out
    } else {
        let fn_ = head(names);
        let hit = xa_sb_get(fn_, rawtbl);
        if hit.is_none() {
            xa_o2_lin_finalize(tail(names), funs, rawtbl, out)
        } else {
            let ent = tail(hit);
            if ((nth(0, ent) == 1) && (nth(1, ent) == 0)) {
                let params = nth(2, tail(xa_sb_get(fn_, funs)));
                let pnames = xa_o2_lin_collect_names(params, nth(2, ent), None);
                if pnames.is_none() {
                    xa_o2_lin_finalize(tail(names), funs, rawtbl, out)
                } else {
                    xa_o2_lin_finalize(tail(names), funs, rawtbl, xa_sb_put(fn_, pnames, out))
                }
            } else {
                xa_o2_lin_finalize(tail(names), funs, rawtbl, out)
            }
        }
    }
}

/// Verifies an external argument expression allocates a fresh, unaliased vector (`vec`, `vec-make`, `(apply vec ...)`,
/// `*-vec-make`/`from-list`/`set`/`add`/`scale`/`axpy`).
pub fn xa_o2_fresh_vec_p(expr: Val, shad: Val, mod_: Val) -> Val {
    let uexpr = if (pairp(expr) &&
            symbolp(head(expr)) &&
            (head(expr).to_string() == "__xa_uniq") &&
            pairp(tail(tail(expr)))) {
        nth(2, expr)
    } else {
        expr
    };
    if (pairp(uexpr).is_none() || symbolp(head(uexpr)).is_none()) {
        None
    } else {
        let hn = head(uexpr).to_string();
        let funs = xa_cmod_xcmfuns(mod_);
        if ((!((xa_sb_has_p(hn, shad)).is_none())) || (!((xa_sb_get(hn, funs)).is_none()))) {
            None
        } else {
            let argc = xa_list_len(tail(uexpr));
            if (hn == "vec") {
                true
            } else if ((hn == "apply") && (argc >= 2) && symbolp(nth(1, uexpr))) {
                let fnm = (nth(1, uexpr)).to_string();
                (
                    (fnm == "__xa_b_vec") ||
                    ((fnm == "vec") && ((xa_sb_has_p(fnm, shad)).is_none() && (xa_sb_get(fnm, funs)).is_none()))
                )
            } else if (argc == 1) {
                xa_str_in(
                    hn,
                    "i64-vec-from-list",
                    "f64-vec-from-list",
                    "f32-vec-from-list",
                    "i32-vec-from-list",
                    "u8-vec-from-list"
                )
            } else if (argc == 2) {
                xa_str_in(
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
            } else if (argc == 3) {
                xa_str_in(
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
            } else {
                None
            }
        }
    }
}

/// Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP flat-vector linearity stack.
pub fn xa_o2_vlin_push_cond(cls: Val, tail_2: Val, active: Val, shad: Val, stk: Val) -> Val {
    if cls.is_none() {
        cons(true, stk)
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            None
        } else {
            let s1 = (if pairp(tail(cl)) { xa_o2_lin_push_seq(tail(cl), tail_2, active, shad, stk) } else { stk });
            xa_o2_vlin_push_cond(tail(cls), tail_2, active, shad, cons(vec![head(cl), None, active, shad], s1))
        }
    }
}

/// Verifies `let` bindings have bare symbol binders before FBIP flat-vector linearity analysis.
pub fn xa_o2_vlin_let_bnds_ok_p(bnds: Val) -> Val {
    if bnds.is_none() {
        true
    } else {
        let b = head(bnds);
        if (pairp(b) && symbolp(head(b)) && pairp(tail(b))) {
            xa_o2_vlin_let_bnds_ok_p(tail(bnds))
        } else {
            None
        }
    }
}

/// Sequentially queues `let*` RHSs and tracks shadowing of the active FBIP flat-vector variable.
pub fn xa_o2_vlin_letstar_step(bnds: Val, lbody: Val, tail_2: Val, active: Val, shad: Val, rem: Val) -> Val {
    if bnds.is_none() {
        cons(true, xa_o2_lin_push_seq(lbody, tail_2, active, shad, rem))
    } else {
        let b0 = head(bnds);
        if (pairp(b0).is_none() || symbolp(head(b0)).is_none() || pairp(tail(b0)).is_none()) {
            None
        } else {
            let v0 = head(b0).to_string();
            let nact = (if (al_truthy(&(active)) && (v0 == active)) { None } else { active });
            let nshad = xa_avl_put(v0, true, shad);
            xa_o2_vlin_letstar_step(tail(bnds), lbody, tail_2, nact, nshad, cons(vec![nth(1, b0), None, active, shad], rem))
        }
    }
}

/// Whitelist of non-escaping vector reads (`*-vec-len`/`sum`/`ref`/`dot`/`find`/`p`, `at`, `len`) allowed on
/// an active FBIP vector.
pub fn xa_o2_vlin_safe_read_push(hn: Val, args: Val, active: Val, shad: Val, funs: Val, rem: Val) -> Val {
    if ((!((xa_sb_has_p(hn, shad)).is_none())) || (!((xa_sb_get(hn, funs)).is_none()))) {
        None
    } else {
        let argc = xa_list_len(args);
        if (argc == 1) {
            if (al_truthy(&(xa_str_in(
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
                ))) &&
                al_truthy(&(xa_o2_is_var_p(head(args), active)))) {
                cons(true, rem)
            } else {
                None
            }
        } else if (argc == 2) {
            if al_truthy(&(xa_str_in(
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
            ))) {
                if al_truthy(&(xa_o2_is_var_p(head(args), active))) {
                    cons(true, cons(vec![nth(1, args), None, active, shad], rem))
                } else {
                    None
                }
            } else if al_truthy(&(xa_str_in(hn, "f64-vec-dot", "f32-vec-dot", "i32-vec-dot"))) {
                let a0 = head(args);
                let a1 = nth(1, args);
                if al_truthy(&(xa_o2_is_var_p(a0, active))) {
                    if al_truthy(&(xa_o2_is_var_p(a1, active))) {
                        cons(true, rem)
                    } else {
                        cons(true, cons(vec![a1, None, active, shad], rem))
                    }
                } else if al_truthy(&(xa_o2_is_var_p(a1, active))) {
                    cons(true, cons(vec![a0, None, active, shad], rem))
                } else {
                    None
                }
            } else {
                None
            }
        } else if ((argc == 3) && (hn == "u8-vec-find") && al_truthy(&(xa_o2_is_var_p(head(args), active)))) {
            cons(
                true,
                cons(vec![nth(1, args), None, active, shad], cons(vec![nth(2, args), None, active, shad], rem))
            )
        } else if ((argc == 5) && (hn == "u8-vec-eq-range")) {
            let a0 = head(args);
            let a2 = nth(2, args);
            let o1 = vec![nth(1, args), None, active, shad];
            let o3 = vec![nth(3, args), None, active, shad];
            let o4 = vec![nth(4, args), None, active, shad];
            let base = cons(o1, cons(o3, cons(o4, rem)));
            if al_truthy(&(xa_o2_is_var_p(a0, active))) {
                if al_truthy(&(xa_o2_is_var_p(a2, active))) {
                    cons(true, base)
                } else {
                    cons(true, cons(vec![a2, None, active, shad], base))
                }
            } else if al_truthy(&(xa_o2_is_var_p(a2, active))) {
                cons(true, cons(vec![a0, None, active, shad], base))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Recognizes pass-through (`0`) or in-place updatable (`1`: `*-vec-set`, `put`, `f64-vec-axpy`) self-TCO
/// arguments for flat-vector FBIP.
pub fn xa_o2_vlin_self_arg_k(ak: Val, active: Val, shad: Val, funs: Val) -> Val {
    if al_truthy(&(xa_o2_is_var_p(ak, active))) {
        cons(0, None)
    } else if (pairp(ak).is_none() || symbolp(head(ak)).is_none()) {
        None
    } else {
        let op = head(ak).to_string();
        let args = tail(ak);
        if ((!((xa_sb_has_p(op, shad)).is_none())) || (!((xa_sb_get(op, funs)).is_none()))) {
            None
        } else if (!(xa_list_len(args) == 3)) {
            None
        } else if ((op == "i64-vec-set") ||
            (op == "vec-set") ||
            (op == "f64-vec-set") ||
            (op == "put") ||
            (op == "f32-vec-set") ||
            (op == "i32-vec-set") ||
            (op == "u8-vec-set") ||
            (op == "u8-vec-set-u16") ||
            (op == "u8-vec-set-u32") ||
            (op == "u8-vec-set-u56")) {
            if al_truthy(&(xa_o2_is_var_p(head(args), active))) {
                cons(1, vec![nth(1, args), nth(2, args)])
            } else {
                None
            }
        } else if ((op == "f64-vec-axpy") && al_truthy(&(xa_o2_is_var_p(nth(2, args), active)))) {
            cons(1, vec![head(args), nth(1, args)])
        } else {
            None
        }
    }
}

/// Explicit-stack FBIP flat-vector linearity checker proving a vector parameter never escapes and has an
/// in-place self-TCO update.
pub fn xa_o2_vlin_loop(stk: Val, fname: Val, arity: Val, k: Val, funs: Val, has_reuse: Val) -> Val {
    if stk.is_none() {
        has_reuse
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let expr = nth(0, it);
        let tail_2 = nth(1, it);
        let active = nth(2, it);
        let shad = nth(3, it);
        if symbolp(expr) {
            if (al_truthy(&(active)) && (expr.to_string() == active)) {
                if al_truthy(&(tail_2)) {
                    xa_o2_vlin_loop(rem, fname, arity, k, funs, has_reuse)
                } else {
                    None
                }
            } else {
                xa_o2_vlin_loop(rem, fname, arity, k, funs, has_reuse)
            }
        } else if pairp(expr).is_none() {
            xa_o2_vlin_loop(rem, fname, arity, k, funs, has_reuse)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_o2_vlin_loop(xa_o2_lin_push_all_nontail(expr, active, shad, rem), fname, arity, k, funs, has_reuse)
            } else {
                let hn = hd.to_string();
                if (al_truthy(&(active)) && (hn == active)) {
                    None
                } else if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_o2_vlin_loop(rem, fname, arity, k, funs, has_reuse)
                } else if (hn == "with-arena") {
                    if (al_truthy(&(active)) && al_truthy(&(xa_exprs_use_var_p(args, active)))) {
                        None
                    } else {
                        xa_o2_vlin_loop(xa_o2_lin_push_all_nontail(args, None, shad, rem), fname, arity, k, funs, has_reuse)
                    }
                } else if (hn == "__xa_uniq") {
                    xa_o2_vlin_loop((if pairp(tail(args)) { cons(vec![nth(1, args), tail_2, active, shad], rem) } else { rem }), fname, arity, k, funs, has_reuse)
                } else if (hn == "if") {
                    let argc = xa_list_len(args);
                    if (argc == 2) {
                        let s1 = cons(vec![nth(1, args), tail_2, active, shad], rem);
                        xa_o2_vlin_loop(cons(vec![head(args), None, active, shad], s1), fname, arity, k, funs, has_reuse)
                    } else if (argc == 3) {
                        let s1 = cons(vec![nth(2, args), tail_2, active, shad], rem);
                        let s2 = cons(vec![nth(1, args), tail_2, active, shad], s1);
                        xa_o2_vlin_loop(cons(vec![head(args), None, active, shad], s2), fname, arity, k, funs, has_reuse)
                    } else {
                        xa_o2_vlin_loop(xa_o2_lin_push_all_nontail(args, active, shad, rem), fname, arity, k, funs, has_reuse)
                    }
                } else if ((hn == "and") || (hn == "or") || (hn == "progn")) {
                    xa_o2_vlin_loop(xa_o2_lin_push_seq(args, tail_2, active, shad, rem), fname, arity, k, funs, has_reuse)
                } else if (hn == "cond") {
                    let cr = xa_o2_vlin_push_cond(args, tail_2, active, shad, rem);
                    if cr.is_none() {
                        None
                    } else {
                        xa_o2_vlin_loop(tail(cr), fname, arity, k, funs, has_reuse)
                    }
                } else if (hn == "case") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else {
                        let cr = xa_o2_lin_push_case(tail(args), tail_2, active, shad, cons(vec![head(args), None, active, shad], rem));
                        if cr.is_none() {
                            None
                        } else {
                            xa_o2_vlin_loop(tail(cr), fname, arity, k, funs, has_reuse)
                        }
                    }
                } else if (hn == "let") {
                    if (pairp(args).is_none() ||
                        pairp(tail(args)).is_none() ||
                        xa_o2_vlin_let_bnds_ok_p(head(args)).is_none()) {
                        None
                    } else {
                        let bnds = head(args);
                        let nact = if (al_truthy(&(active)) && al_truthy(&(xa_euv_bnds_has_p(bnds, active)))) {
                            None
                        } else {
                            active
                        };
                        let nshad = xa_sym_set_add_list(xa_let_bind_names(bnds, None), shad);
                        let s1 = xa_o2_lin_push_seq(tail(args), tail_2, nact, nshad, rem);
                        xa_o2_vlin_loop(xa_o2_lin_push_all_nontail(xa_o2_collect_rhss(bnds, None), active, shad, s1), fname, arity, k, funs, has_reuse)
                    }
                } else if (hn == "let*") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else {
                        let lr = xa_o2_vlin_letstar_step(head(args), tail(args), tail_2, active, shad, rem);
                        if lr.is_none() {
                            None
                        } else {
                            xa_o2_vlin_loop(tail(lr), fname, arity, k, funs, has_reuse)
                        }
                    }
                } else if (hn == "mv-let") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none() || pairp(tail(tail(args))).is_none()) {
                        None
                    } else {
                        let nact = if (al_truthy(&(active)) && al_truthy(&(xa_euv_sym_in_list_p(head(args), active)))) {
                            None
                        } else {
                            active
                        };
                        let nshad = xa_sym_set_add_list(head(args), shad);
                        let s1 = xa_o2_lin_push_seq(tail(tail(args)), tail_2, nact, nshad, rem);
                        xa_o2_vlin_loop(cons(vec![nth(1, args), None, active, shad], s1), fname, arity, k, funs, has_reuse)
                    }
                } else if (hn == "lambda") {
                    if (pairp(args).is_none() ||
                        (al_truthy(&(active)) &&
                            (!(al_truthy(&(xa_euv_sym_in_list_p(head(args), active))))) &&
                            al_truthy(&(xa_exprs_use_var_p(tail(args), active))))) {
                        None
                    } else {
                        let nshad = xa_sym_set_add_list(head(args), shad);
                        xa_o2_vlin_loop(xa_o2_lin_push_all_nontail(tail(args), None, nshad, rem), fname, arity, k, funs, has_reuse)
                    }
                } else if (hn == "__xa_setq") {
                    if (pairp(args).is_none() || symbolp(head(args)).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else if (al_truthy(&(active)) && (head(args).to_string() == active)) {
                        None
                    } else {
                        xa_o2_vlin_loop(cons(vec![nth(1, args), None, active, shad], rem), fname, arity, k, funs, has_reuse)
                    }
                } else {
                    let sr = if al_truthy(&(active)) {
                        xa_o2_vlin_safe_read_push(hn, args, active, shad, funs, rem)
                    } else {
                        None
                    };
                    if sr.is_none().is_none() {
                        xa_o2_vlin_loop(tail(sr), fname, arity, k, funs, has_reuse)
                    } else if ((hn == fname) && (xa_sb_has_p(hn, shad)).is_none()) {
                        if (tail_2.is_none() || active.is_none() || (!(xa_list_len(args) == arity))) {
                            None
                        } else {
                            let akres = xa_o2_vlin_self_arg_k(nth(k, args), active, shad, funs);
                            if akres.is_none() {
                                None
                            } else {
                                let kind = head(akres);
                                let nreuse = (if (kind == 1) { true } else { has_reuse });
                                let s1 = xa_o2_lin_push_other_args(args, 0, k, active, shad, rem);
                                let s2 = (if (kind == 0) { s1 } else { xa_o2_lin_push_all_nontail(tail(akres), active, shad, s1) });
                                xa_o2_vlin_loop(s2, fname, arity, k, funs, nreuse)
                            }
                        }
                    } else {
                        xa_o2_vlin_loop(xa_o2_lin_push_all_nontail(args, active, shad, rem), fname, arity, k, funs, has_reuse)
                    }
                }
            }
        }
    }
}

/// Verifies whether parameter `k` of a function satisfies FBIP flat-vector linear ownership across its body.
pub fn xa_o2_check_vlin_body(fname: Val, arity: Val, k: Val, pname: Val, params: Val, body: Val, funs: Val) -> Val {
    let shad0 = xa_sym_set_add_list(params, None);
    xa_o2_vlin_loop(xa_o2_lin_push_seq(body, true, pname, shad0, None), fname, arity, k, funs, None)
}

/// Computes initial per-parameter FBIP flat-vector candidate flags for unmutated, uncaptured parameters.
pub fn xa_o2_vlin_init_flags(fname: Val, arity: Val, params: Val, idx: Val, allparams: Val, body: Val, mset: Val, cset: Val, has1: Val, funs: Val, acc: Val) -> Val {
    if params.is_none() {
        if al_truthy(&(has1)) {
            cons(true, reverse(acc))
        } else {
            None
        }
    } else {
        let pn = head(params).to_string();
        let ok = if (xa_sb_has_p(pn, mset)).is_none() {
            if (xa_sb_has_p(pn, cset)).is_none() {
                xa_o2_check_vlin_body(fname, arity, idx, pn, allparams, body, funs)
            } else {
                None
            }
        } else {
            None
        };
        let flg = (if al_truthy(&(ok)) { 1 } else { 0 });
        let nh = (if al_truthy(&(ok)) { true } else { has1 });
        xa_o2_vlin_init_flags(fname, arity, tail(params), (idx + 1), allparams, body, mset, cset, nh, funs, cons(flg, acc))
    }
}

/// Intersects an external call site's fresh-vector proofs against a callee's flat-vector FBIP parameter flags.
pub fn xa_o2_vlin_merge_ext(args: Val, flags: Val, shad: Val, mod_: Val, acc: Val) -> Val {
    if flags.is_none() {
        reverse(acc)
    } else {
        let flg = head(flags);
        if (flg == 0) {
            xa_o2_vlin_merge_ext(tail(args), tail(flags), shad, mod_, cons(0, acc))
        } else if al_truthy(&(xa_o2_fresh_vec_p(head(args), shad, mod_))) {
            xa_o2_vlin_merge_ext(tail(args), tail(flags), shad, mod_, cons(1, acc))
        } else {
            xa_o2_vlin_merge_ext(tail(args), tail(flags), shad, mod_, cons(0, acc))
        }
    }
}

/// Intersects self-call arguments against flat-vector FBIP flags, accepting fresh vectors or unshadowed
/// parameter pass-through/in-place updates.
pub fn xa_o2_vlin_merge_self(args: Val, params: Val, flags: Val, shad: Val, lshad: Val, mod_: Val, acc: Val) -> Val {
    if flags.is_none() {
        reverse(acc)
    } else {
        let flg = head(flags);
        let a0 = head(args);
        let pn = head(params).to_string();
        if (flg == 0) {
            xa_o2_vlin_merge_self(tail(args), tail(params), tail(flags), shad, lshad, mod_, cons(0, acc))
        } else if (al_truthy(&(xa_o2_fresh_vec_p(a0, shad, mod_))) ||
            ((xa_sb_has_p(pn, lshad)).is_none() &&
                (!((xa_o2_vlin_self_arg_k(a0, pn, shad, xa_cmod_xcmfuns(mod_))).is_none())))) {
            xa_o2_vlin_merge_self(tail(args), tail(params), tail(flags), shad, lshad, mod_, cons(1, acc))
        } else {
            xa_o2_vlin_merge_self(tail(args), tail(params), tail(flags), shad, lshad, mod_, cons(0, acc))
        }
    }
}

/// Records a direct call site against the flat-vector FBIP table, marking escape on arity mismatch and
/// validating both external and self-calls.
pub fn xa_o2_vlin_record_call(hname: Val, args: Val, curfn: Val, shad: Val, lshad: Val, mod_: Val, tbl: Val) -> Val {
    let hit = xa_sb_get(hname, tbl);
    if hit.is_none() {
        tbl
    } else {
        let ent = tail(hit);
        if (nth(1, ent) == 1) {
            tbl
        } else {
            let frec = tail(xa_sb_get(hname, xa_cmod_xcmfuns(mod_)));
            if (!(xa_list_len(args) == nth(1, frec))) {
                xa_fp_mark_escape(hname, tbl)
            } else if (hname == curfn) {
                let nflags = xa_o2_vlin_merge_self(args, nth(2, frec), nth(2, ent), shad, lshad, mod_, None);
                xa_sb_put(hname, vec![nth(0, ent), 0, nflags], tbl)
            } else {
                let nflags = xa_o2_vlin_merge_ext(args, nth(2, ent), shad, mod_, None);
                xa_sb_put(hname, vec![1, 0, nflags], tbl)
            }
        }
    }
}

/// Explicit-stack call-site and escape scanner verifying all callers pass fresh or linear vectors to
/// flat-vector FBIP callees.
pub fn xa_o2_vlin_scan_loop(stk: Val, curfn: Val, mod_: Val, tbl: Val) -> Val {
    if stk.is_none() {
        tbl
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let expr = nth(0, top);
        let shad = nth(1, top);
        let lshad = nth(2, top);
        if symbolp(expr) {
            let nm = expr.to_string();
            if (xa_sb_has_p(nm, shad)).is_none() {
                xa_o2_vlin_scan_loop(rem, curfn, mod_, xa_fp_mark_escape(nm, tbl))
            } else {
                xa_o2_vlin_scan_loop(rem, curfn, mod_, tbl)
            }
        } else if pairp(expr).is_none() {
            xa_o2_vlin_scan_loop(rem, curfn, mod_, tbl)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_o2_vlin_scan_loop(xa_pure_push_items(expr, shad, lshad, rem), curfn, mod_, tbl)
            } else {
                let __xar_case_k = hd;
                if __xar_case_k == sym("quote") {
                    xa_o2_vlin_scan_loop(rem, curfn, mod_, tbl)
                } else if __xar_case_k == sym("case") {
                    xa_o2_vlin_scan_loop(cons(vec![head(args), shad, lshad], xa_o2_rlin_push_case3(tail(args), shad, lshad, rem)), curfn, mod_, tbl)
                } else if __xar_case_k == sym("let") {
                    let bnds = head(args);
                    let s1 = xa_o2_rlin_push_rhss3(bnds, shad, lshad, rem);
                    let bnames = xa_cap_let_names(bnds, None);
                    let nshad = xa_sym_set_add_list(bnames, shad);
                    let nlshad = xa_sym_set_add_list(bnames, lshad);
                    xa_o2_vlin_scan_loop(xa_pure_push_items(tail(args), nshad, nlshad, s1), curfn, mod_, tbl)
                } else if __xar_case_k == sym("let*") {
                    let res = xa_o2_rlin_scan_letstar(head(args), shad, lshad, rem);
                    xa_o2_vlin_scan_loop(xa_pure_push_items(tail(args), nth(0, res), nth(1, res), nth(2, res)), curfn, mod_, tbl)
                } else if __xar_case_k == sym("mv-let") {
                    let s1 = cons(vec![nth(1, args), shad, lshad], rem);
                    let nshad = xa_sym_set_add_list(head(args), shad);
                    let nlshad = xa_sym_set_add_list(head(args), lshad);
                    xa_o2_vlin_scan_loop(xa_pure_push_items(tail(tail(args)), nshad, nlshad, s1), curfn, mod_, tbl)
                } else if __xar_case_k == sym("lambda") {
                    let nshad = xa_sym_set_add_list(head(args), shad);
                    let nlshad = xa_sym_set_add_list(head(args), lshad);
                    xa_o2_vlin_scan_loop(xa_pure_push_items(tail(args), nshad, nlshad, rem), curfn, mod_, tbl)
                } else if __xar_case_k == sym("cond") {
                    xa_o2_vlin_scan_loop(xa_o2_rlin_push_cond3(args, shad, lshad, rem), curfn, mod_, tbl)
                } else {
                    let hn = hd.to_string();
                    if ((hn.len() > 0) && (al_at(hn, 0) == 95)) {
                        if (hn == "__xa_vec_lit") {
                            xa_o2_vlin_scan_loop(rem, curfn, mod_, tbl)
                        } else if (hn == "__xa_setq") {
                            xa_o2_vlin_scan_loop(cons(vec![nth(1, args), shad, lshad], rem), curfn, mod_, tbl)
                        } else {
                            let tbl2 = if (xa_sb_has_p(hn, shad)).is_none() {
                                xa_o2_vlin_record_call(hn, args, curfn, shad, lshad, mod_, tbl)
                            } else {
                                tbl
                            };
                            xa_o2_vlin_scan_loop(xa_pure_push_items(args, shad, lshad, rem), curfn, mod_, tbl2)
                        }
                    } else {
                        let tbl2 = if (xa_sb_has_p(hn, shad)).is_none() {
                            xa_o2_vlin_record_call(hn, args, curfn, shad, lshad, mod_, tbl)
                        } else {
                            tbl
                        };
                        xa_o2_vlin_scan_loop(xa_pure_push_items(args, shad, lshad, rem), curfn, mod_, tbl2)
                    }
                }
            }
        }
    }
}

/// Scans every function body in the module to validate callers of flat-vector FBIP candidates.
pub fn xa_o2_vlin_scan_defuns(names: Val, mod_: Val, tbl: Val) -> Val {
    if names.is_none() {
        tbl
    } else {
        let fn_ = head(names);
        let frec = tail(xa_sb_get(fn_, xa_cmod_xcmfuns(mod_)));
        let body = nth(3, frec);
        if (xa_o2_body_mentions_tbl_loop(body, tbl)).is_none() {
            xa_o2_vlin_scan_defuns(tail(names), mod_, tbl)
        } else {
            let shad0 = xa_sym_set_add_list(nth(2, frec), None);
            let stk0 = xa_pure_push_items(body, shad0, None, None);
            let tbl2 = xa_o2_vlin_scan_loop(stk0, fn_, mod_, tbl);
            xa_o2_vlin_scan_defuns(tail(names), mod_, tbl2)
        }
    }
}

/// Extracts the FBIP linear-spine (cons-list) ownership map from slot 0 of `lintbl`.
pub fn xa_lintbl_cons(ltbl: Val) -> Val {
    if pairp(ltbl) {
        head(ltbl)
    } else {
        None
    }
}

/// Extracts the FBIP flat-vector ownership map from slot 1 of `lintbl`.
pub fn xa_lintbl_vec(ltbl: Val) -> Val {
    if (pairp(ltbl) && pairp(tail(ltbl))) {
        head(tail(ltbl))
    } else {
        None
    }
}

/// Extracts the FBIP HAMT map ownership map from slot 2 of `lintbl`.
pub fn xa_lintbl_map(ltbl: Val) -> Val {
    if (pairp(ltbl) && pairp(tail(ltbl)) && pairp(tail(tail(ltbl)))) {
        head(tail(tail(ltbl)))
    } else {
        None
    }
}

/// Extracts the FBIP in-place `reverse` ownership map (`rlin`) from slot 3 of `lintbl`.
pub fn xa_lintbl_rev(ltbl: Val) -> Val {
    if (pairp(ltbl) && pairp(tail(ltbl)) && pairp(tail(tail(ltbl))) && pairp(tail(tail(tail(ltbl))))) {
        head(tail(tail(tail(ltbl))))
    } else {
        None
    }
}

/// Extracts the non-allocating function set (`noalloc`) from slot 4 of `lintbl`.
pub fn xa_lintbl_noalloc(ltbl: Val) -> Val {
    if (pairp(ltbl) &&
        pairp(tail(ltbl)) &&
        pairp(tail(tail(ltbl))) &&
        pairp(tail(tail(tail(ltbl)))) &&
        pairp(tail(tail(tail(tail(ltbl)))))) {
        head(tail(tail(tail(tail(ltbl)))))
    } else {
        None
    }
}

/// Extracts the total/trap-free pure function set (`totaltbl`) from slot 5 of `lintbl`.
pub fn xa_lintbl_total(lt: Val) -> Val {
    xa_nth_safe(5, lt)
}

/// Extracts the inter-procedural bounds-check-elimination table (`bcetbl`) from slot 6 of `lintbl`.
pub fn xa_lintbl_bce(lt: Val) -> Val {
    xa_nth_safe(6, lt)
}

/// Verifies an external call-site argument allocates a fresh empty map (`make-map` or `map`).
pub fn xa_o2_fresh_map_p(expr: Val, shad: Val, mod_: Val) -> Val {
    let uexpr = if (pairp(expr) &&
            symbolp(head(expr)) &&
            (head(expr).to_string() == "__xa_uniq") &&
            pairp(tail(tail(expr)))) {
        nth(2, expr)
    } else {
        expr
    };
    if (pairp(uexpr).is_none() || symbolp(head(uexpr)).is_none() || (!tail(uexpr).is_none())) {
        None
    } else {
        let hn = head(uexpr).to_string();
        let funs = xa_cmod_xcmfuns(mod_);
        if ((!((xa_sb_has_p(hn, shad)).is_none())) || (!((xa_sb_get(hn, funs)).is_none()))) {
            None
        } else {
            ((hn == "make-map") || (hn == "map"))
        }
    }
}

/// Pushes a sequence onto the FBIP HAMT map linearity stack, forwarding `tail` only to the final expression.
pub fn xa_o2_mlin_push_seq(xs: Val, tail_2: Val, active: Val, shad: Val, canread: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else if tail(xs).is_none() {
        cons(vec![head(xs), tail_2, active, shad, canread], stk)
    } else {
        xa_o2_mlin_push_seq(tail(xs), tail_2, active, shad, canread, cons(vec![head(xs), None, active, shad, canread], stk))
    }
}

/// Pushes non-tail expressions onto the FBIP HAMT map linearity stack.
pub fn xa_o2_mlin_push_nontail(xs: Val, active: Val, shad: Val, canread: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_o2_mlin_push_nontail(tail(xs), active, shad, canread, cons(vec![head(xs), None, active, shad, canread], stk))
    }
}

/// Allows returning the active HAMT map at most once inside a tail `(values ...)` form without aliasing.
pub fn xa_o2_mlin_push_values(args: Val, active: Val, shad: Val, stk: Val, seen: Val) -> Val {
    if args.is_none() {
        stk
    } else {
        let a = head(args);
        if (seen.is_none() && al_truthy(&(xa_o2_is_var_p(a, active)))) {
            xa_o2_mlin_push_values(tail(args), active, shad, cons(vec![a, true, active, shad, true], stk), true)
        } else {
            xa_o2_mlin_push_values(tail(args), active, shad, cons(vec![a, None, active, shad, true], stk), seen)
        }
    }
}

/// Pushes non-linear self-TCO arguments with `canread=nil` so the map cannot be read or leaked in sibling args.
pub fn xa_o2_mlin_push_other_args(args: Val, idx: Val, k: Val, active: Val, shad: Val, stk: Val) -> Val {
    if args.is_none() {
        stk
    } else if (idx == k) {
        xa_o2_mlin_push_other_args(tail(args), (idx + 1), k, active, shad, stk)
    } else {
        xa_o2_mlin_push_other_args(tail(args), (idx + 1), k, active, shad, cons(vec![head(args), None, active, shad, None], stk))
    }
}

/// Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP HAMT map linearity stack.
pub fn xa_o2_mlin_push_cond(cls: Val, tail_2: Val, active: Val, shad: Val, canread: Val, stk: Val) -> Val {
    if cls.is_none() {
        cons(true, stk)
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            None
        } else {
            let s1 = if pairp(tail(cl)) {
                xa_o2_mlin_push_seq(tail(cl), tail_2, active, shad, canread, stk)
            } else {
                stk
            };
            xa_o2_mlin_push_cond(tail(cls), tail_2, active, shad, canread, cons(vec![head(cl), None, active, shad, canread], s1))
        }
    }
}

/// Validates and pushes `case` clause bodies onto the FBIP HAMT map linearity stack.
pub fn xa_o2_mlin_push_case(cls: Val, tail_2: Val, active: Val, shad: Val, canread: Val, stk: Val) -> Val {
    if cls.is_none() {
        cons(true, stk)
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            None
        } else {
            xa_o2_mlin_push_case(tail(cls), tail_2, active, shad, canread, xa_o2_mlin_push_seq(tail(cl), tail_2, active, shad, canread, stk))
        }
    }
}

/// Sequentially queues `let*` RHSs and tracks shadowing of the active FBIP HAMT map parameter.
pub fn xa_o2_mlin_letstar_step(bnds: Val, lbody: Val, tail_2: Val, active: Val, shad: Val, canread: Val, rem: Val) -> Val {
    if bnds.is_none() {
        cons(true, xa_o2_mlin_push_seq(lbody, tail_2, active, shad, canread, rem))
    } else {
        let b0 = head(bnds);
        if (pairp(b0).is_none() || symbolp(head(b0)).is_none() || pairp(tail(b0)).is_none()) {
            None
        } else {
            let v0 = head(b0).to_string();
            let nact = (if (al_truthy(&(active)) && (v0 == active)) { None } else { active });
            let nshad = xa_avl_put(v0, true, shad);
            xa_o2_mlin_letstar_step(tail(bnds), lbody, tail_2, nact, nshad, canread, cons(vec![nth(1, b0), None, active, shad, canread], rem))
        }
    }
}

/// Whitelist of non-escaping map reads (`map-len`, `len`, `map-get`, `get`, `map-has`, `has`) allowed when
/// `canread` is true.
pub fn xa_o2_mlin_safe_read_push(hn: Val, args: Val, active: Val, shad: Val, funs: Val, canread: Val, rem: Val) -> Val {
    if (canread.is_none() ||
        (!((xa_sb_has_p(hn, shad)).is_none())) ||
        (!((xa_sb_get(hn, funs)).is_none()))) {
        None
    } else {
        let argc = xa_list_len(args);
        if (argc == 1) {
            if (((hn == "map-len") || (hn == "len")) && al_truthy(&(xa_o2_is_var_p(head(args), active)))) {
                cons(true, rem)
            } else {
                None
            }
        } else if ((argc == 2) &&
            ((hn == "map-get") || (hn == "get") || (hn == "map-has") || (hn == "has")) &&
            al_truthy(&(xa_o2_is_var_p(head(args), active)))) {
            cons(true, cons(vec![nth(1, args), None, active, shad, None], rem))
        } else {
            None
        }
    }
}

/// Explicit-stack walk of a self-call argument of an `-O2` linear candidate `active` over `(expr . shad)` items:
/// accepts the parameter itself, an update chain on it (`mode` `'m`: `put`/`map-put` target slot 0; `'r`: the `cons`
/// tail) and joins of those (`if`, catch-all `cond`/`case`, `let`/`let*`, `progn`, diverging arms). Returns
/// `(kind . checks)`, kind 1 when some arm updates and 0 when every arm passes the parameter through, `checks` every
/// other subexpression (tests, keys, values, binder right-hand sides, diverging arms) the caller's linearity scan
/// proves never mentions `active`; nil when the argument has any other shape.
pub fn xa_o2_join_arg_walk(stk: Val, mode: Val, active: Val, funs: Val, upd: Val, checks: Val) -> Val {
    if stk.is_none() {
        cons((if al_truthy(&(upd)) { 1 } else { 0 }), checks)
    } else {
        let e = head(head(stk));
        let sh = tail(head(stk));
        if symbolp(e) {
            if al_truthy(&(xa_o2_is_var_p(e, active))) {
                xa_o2_join_arg_walk(tail(stk), mode, active, funs, upd, checks)
            } else {
                None
            }
        } else if (!(pairp(e) && symbolp(head(e)) && (!head(e).is_none()) && al_truthy(&(xa_asm_proper_list_p(e))))) {
            None
        } else {
            let r = xa_o2_join_form_step(head(e).to_string(), tail(e), sh, mode, active, funs);
            if r.is_none() {
                None
            } else {
                xa_o2_join_arg_walk(xa_append_fast(head(r), tail(stk)), mode, active, funs, (if al_truthy(&(upd)) { upd } else { nth(1, r) }), xa_append_fast(nth(2, r), checks))
            }
        }
    }
}

/// One xa-o2-join-arg-walk step for the form `(hn . args)`: `(arms upd-p checks)`, or nil for a shape it rejects (a
/// two-armed `if` or a `cond`/`case` without a catch-all falls through to nil, which is no linear value). `funs` is the
/// module function table, or `'none` when unknown, in which case a shadowable `error` never counts as diverging.
pub fn xa_o2_join_form_step(hn: Val, args: Val, sh: Val, mode: Val, active: Val, funs: Val) -> Val {
    let argc = xa_list_len(args);
    if (hn == "if") {
        if (argc == 3) {
            vec![vec![cons(nth(1, args), sh), cons(nth(2, args), sh)], None, vec![head(args)]]
        } else {
            None
        }
    } else if (hn == "progn") {
        if (argc > 0) {
            vec![vec![cons(xa_air_l_last_car(args), sh)], None, xa_o2_join_butlast(args, None)]
        } else {
            None
        }
    } else if (hn == "cond") {
        xa_o2_join_cond(args, sh, funs, None, None)
    } else if (hn == "case") {
        if (argc > 1) {
            xa_o2_join_case(tail(args), sh, None, vec![head(args)])
        } else {
            None
        }
    } else if ((hn == "let") || (hn == "let*")) {
        xa_o2_join_let(args, sh, active)
    } else if ((hn == "return-val") || (hn == "__xa_b_error")) {
        vec![None, None, args]
    } else if (al_truthy(&(xa_sb_has_p(hn, sh))) ||
        al_eq(funs, sym("none")) ||
        (!((xa_sb_get(hn, funs)).is_none()))) {
        if (al_eq(mode, sym("r")) && (hn == "cons") && (argc == 2) && (xa_sb_has_p(hn, sh)).is_none()) {
            vec![vec![cons(nth(1, args), sh)], true, vec![head(args)]]
        } else {
            None
        }
    } else if ((hn == "error") || (hn == "__xa_contract_fail")) {
        vec![None, None, args]
    } else if (al_eq(mode, sym("m")) && (argc == 3) && ((hn == "put") || (hn == "map-put"))) {
        vec![vec![cons(head(args), sh)], true, tail(args)]
    } else if (al_eq(mode, sym("r")) && (argc == 2) && (hn == "cons")) {
        vec![vec![cons(nth(1, args), sh)], true, vec![head(args)]]
    } else {
        None
    }
}

/// `cond` step: every clause needs a body and the last test must be a catch-all, else nil. Returns the last body forms
/// as arms and the tests plus the other body forms as checks.
pub fn xa_o2_join_cond(cls: Val, sh: Val, funs: Val, arms: Val, checks: Val) -> Val {
    if (!(pairp(cls) &&
        pairp(head(cls)) &&
        al_truthy(&(xa_asm_proper_list_p(head(cls)))) &&
        pairp(tail(head(cls))))) {
        None
    } else if pairp(tail(cls)) {
        xa_o2_join_cond(tail(cls), sh, funs, cons(cons(xa_air_l_last_car(tail(head(cls))), sh), arms), cons(head(head(cls)), xa_o2_join_butlast(tail(head(cls)), checks)))
    } else if al_truthy(&(xa_typ_cond_catch_all_p(head(head(cls)), sh, (if al_eq(funs, sym("none")) { None } else { funs })))) {
        vec![
            cons(cons(xa_air_l_last_car(tail(head(cls))), sh), arms),
            None,
            xa_o2_join_butlast(tail(head(cls)), checks)
        ]
    } else {
        None
    }
}

/// `case` step: every clause needs a body and the last head must be a `t`/`else` default, else nil. Clause keys are
/// data, so only the key expression (already in `checks`) and the non-final body forms are checks.
pub fn xa_o2_join_case(cls: Val, sh: Val, arms: Val, checks: Val) -> Val {
    if (!(pairp(cls) &&
        pairp(head(cls)) &&
        al_truthy(&(xa_asm_proper_list_p(head(cls)))) &&
        pairp(tail(head(cls))))) {
        None
    } else if pairp(tail(cls)) {
        xa_o2_join_case(tail(cls), sh, cons(cons(xa_air_l_last_car(tail(head(cls))), sh), arms), xa_o2_join_butlast(tail(head(cls)), checks))
    } else if al_truthy(&(xa_case_is_def_head_p(head(head(cls))))) {
        vec![
            cons(cons(xa_air_l_last_car(tail(head(cls))), sh), arms),
            None,
            xa_o2_join_butlast(tail(head(cls)), checks)
        ]
    } else {
        None
    }
}

/// `let`/`let*` step: the body's last form is the arm (its binders shadow operator names), the right-hand sides and
/// the other body forms are checks; nil for a malformed binding or one that rebinds `active`.
pub fn xa_o2_join_let(args: Val, sh: Val, active: Val) -> Val {
    if (pairp(args) &&
        pairp(tail(args)) &&
        al_truthy(&(xa_asm_proper_list_p(head(args)))) &&
        al_truthy(&(xa_o2_join_bnds_ok_p(head(args), active)))) {
        let nsh = xa_sym_set_add_list(xa_cap_let_names(head(args), None), sh);
        vec![
            vec![cons(xa_air_l_last_car(tail(args)), nsh)],
            None,
            xa_o2_collect_rhss(head(args), xa_o2_join_butlast(tail(args), None))
        ]
    } else {
        None
    }
}

/// True when every binding of a walked `let` is `(name rhs)` with a symbol name other than `active`.
pub fn xa_o2_join_bnds_ok_p(bnds: Val, active: Val) -> Val {
    if bnds.is_none() {
        true
    } else if (pairp(head(bnds)) &&
        symbolp(head(head(bnds))) &&
        (!head(head(bnds)).is_none()) &&
        pairp(tail(head(bnds))) &&
        tail(tail(head(bnds))).is_none() &&
        (!(al_truthy(&(xa_o2_is_var_p(head(head(bnds)), active)))))) {
        xa_o2_join_bnds_ok_p(tail(bnds), active)
    } else {
        None
    }
}

/// Every element but the last of a non-empty proper list, prepended in reverse onto `acc`.
pub fn xa_o2_join_butlast(xs: Val, acc: Val) -> Val {
    if pairp(tail(xs)) {
        xa_o2_join_butlast(tail(xs), cons(head(xs), acc))
    } else {
        acc
    }
}

/// Recognizes a pass-through (`0`) or in-place updating (`1`: a `map-put`/`put` chain) self-TCO argument for HAMT map
/// FBIP, also through joins (xa-o2-join-arg-walk): `(kind . checks)`, `checks` being the expressions that may not
/// mention the map, or nil.
pub fn xa_o2_mlin_self_arg_k(ak: Val, active: Val, shad: Val, funs: Val) -> Val {
    xa_o2_join_arg_walk(vec![cons(ak, shad)], sym("m"), active, funs, None, None)
}

/// Explicit-stack FBIP HAMT map linearity checker proving a map parameter never aliases and has an in-place
/// `map-put` self-TCO.
pub fn xa_o2_mlin_loop(stk: Val, fname: Val, arity: Val, k: Val, funs: Val, has_reuse: Val) -> Val {
    if stk.is_none() {
        has_reuse
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let expr = nth(0, it);
        let tail_2 = nth(1, it);
        let active = nth(2, it);
        let shad = nth(3, it);
        let canread = nth(4, it);
        if symbolp(expr) {
            if (al_truthy(&(active)) && (expr.to_string() == active)) {
                if (al_truthy(&(tail_2)) && al_truthy(&(canread))) {
                    xa_o2_mlin_loop(rem, fname, arity, k, funs, has_reuse)
                } else {
                    None
                }
            } else {
                xa_o2_mlin_loop(rem, fname, arity, k, funs, has_reuse)
            }
        } else if pairp(expr).is_none() {
            xa_o2_mlin_loop(rem, fname, arity, k, funs, has_reuse)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_o2_mlin_loop(xa_o2_mlin_push_nontail(expr, active, shad, canread, rem), fname, arity, k, funs, has_reuse)
            } else {
                let hn = hd.to_string();
                if (al_truthy(&(active)) && (hn == active)) {
                    None
                } else if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_o2_mlin_loop(rem, fname, arity, k, funs, has_reuse)
                } else if (hn == "with-arena") {
                    if (al_truthy(&(active)) && al_truthy(&(xa_exprs_use_var_p(args, active)))) {
                        None
                    } else {
                        xa_o2_mlin_loop(xa_o2_mlin_push_nontail(args, None, shad, canread, rem), fname, arity, k, funs, has_reuse)
                    }
                } else if (hn == "__xa_uniq") {
                    xa_o2_mlin_loop(if pairp(tail(args)) {
                        cons(vec![nth(1, args), tail_2, active, shad, canread], rem)
                    } else {
                        rem
                    }, fname, arity, k, funs, has_reuse)
                } else if (hn == "if") {
                    let argc = xa_list_len(args);
                    if (argc == 2) {
                        let s1 = cons(vec![nth(1, args), tail_2, active, shad, canread], rem);
                        xa_o2_mlin_loop(cons(vec![head(args), None, active, shad, canread], s1), fname, arity, k, funs, has_reuse)
                    } else if (argc == 3) {
                        let s1 = cons(vec![nth(2, args), tail_2, active, shad, canread], rem);
                        let s2 = cons(vec![nth(1, args), tail_2, active, shad, canread], s1);
                        xa_o2_mlin_loop(cons(vec![head(args), None, active, shad, canread], s2), fname, arity, k, funs, has_reuse)
                    } else {
                        xa_o2_mlin_loop(xa_o2_mlin_push_nontail(args, active, shad, canread, rem), fname, arity, k, funs, has_reuse)
                    }
                } else if ((hn == "and") || (hn == "or") || (hn == "progn")) {
                    xa_o2_mlin_loop(xa_o2_mlin_push_seq(args, tail_2, active, shad, canread, rem), fname, arity, k, funs, has_reuse)
                } else if (hn == "values") {
                    if (al_truthy(&(tail_2)) && al_truthy(&(active)) && al_truthy(&(canread))) {
                        xa_o2_mlin_loop(xa_o2_mlin_push_values(args, active, shad, rem, None), fname, arity, k, funs, has_reuse)
                    } else {
                        xa_o2_mlin_loop(xa_o2_mlin_push_nontail(args, active, shad, canread, rem), fname, arity, k, funs, has_reuse)
                    }
                } else if (hn == "cond") {
                    let cr = xa_o2_mlin_push_cond(args, tail_2, active, shad, canread, rem);
                    if cr.is_none() {
                        None
                    } else {
                        xa_o2_mlin_loop(tail(cr), fname, arity, k, funs, has_reuse)
                    }
                } else if (hn == "case") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else {
                        let cr = xa_o2_mlin_push_case(tail(args), tail_2, active, shad, canread, cons(vec![head(args), None, active, shad, canread], rem));
                        if cr.is_none() {
                            None
                        } else {
                            xa_o2_mlin_loop(tail(cr), fname, arity, k, funs, has_reuse)
                        }
                    }
                } else if (hn == "let") {
                    if (pairp(args).is_none() ||
                        pairp(tail(args)).is_none() ||
                        xa_o2_vlin_let_bnds_ok_p(head(args)).is_none()) {
                        None
                    } else {
                        let bnds = head(args);
                        let nact = if (al_truthy(&(active)) && al_truthy(&(xa_euv_bnds_has_p(bnds, active)))) {
                            None
                        } else {
                            active
                        };
                        let nshad = xa_sym_set_add_list(xa_let_bind_names(bnds, None), shad);
                        let s1 = xa_o2_mlin_push_seq(tail(args), tail_2, nact, nshad, canread, rem);
                        xa_o2_mlin_loop(xa_o2_mlin_push_nontail(xa_o2_collect_rhss(bnds, None), active, shad, canread, s1), fname, arity, k, funs, has_reuse)
                    }
                } else if (hn == "let*") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else {
                        let lr = xa_o2_mlin_letstar_step(head(args), tail(args), tail_2, active, shad, canread, rem);
                        if lr.is_none() {
                            None
                        } else {
                            xa_o2_mlin_loop(tail(lr), fname, arity, k, funs, has_reuse)
                        }
                    }
                } else if (hn == "mv-let") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none() || pairp(tail(tail(args))).is_none()) {
                        None
                    } else {
                        let nact = if (al_truthy(&(active)) && al_truthy(&(xa_euv_sym_in_list_p(head(args), active)))) {
                            None
                        } else {
                            active
                        };
                        let nshad = xa_sym_set_add_list(head(args), shad);
                        let s1 = xa_o2_mlin_push_seq(tail(tail(args)), tail_2, nact, nshad, canread, rem);
                        xa_o2_mlin_loop(cons(vec![nth(1, args), None, active, shad, canread], s1), fname, arity, k, funs, has_reuse)
                    }
                } else if (hn == "lambda") {
                    if (pairp(args).is_none() ||
                        (al_truthy(&(active)) &&
                            (!(al_truthy(&(xa_euv_sym_in_list_p(head(args), active))))) &&
                            al_truthy(&(xa_exprs_use_var_p(tail(args), active))))) {
                        None
                    } else {
                        let nshad = xa_sym_set_add_list(head(args), shad);
                        xa_o2_mlin_loop(xa_o2_mlin_push_nontail(tail(args), None, nshad, canread, rem), fname, arity, k, funs, has_reuse)
                    }
                } else if (hn == "__xa_setq") {
                    if (pairp(args).is_none() || symbolp(head(args)).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else if (al_truthy(&(active)) && (head(args).to_string() == active)) {
                        None
                    } else {
                        xa_o2_mlin_loop(cons(vec![nth(1, args), None, active, shad, canread], rem), fname, arity, k, funs, has_reuse)
                    }
                } else {
                    let sr = if al_truthy(&(active)) {
                        xa_o2_mlin_safe_read_push(hn, args, active, shad, funs, canread, rem)
                    } else {
                        None
                    };
                    if sr.is_none().is_none() {
                        xa_o2_mlin_loop(tail(sr), fname, arity, k, funs, has_reuse)
                    } else if ((hn == fname) && (xa_sb_has_p(hn, shad)).is_none()) {
                        if (tail_2.is_none() || active.is_none() || canread.is_none() || (!(xa_list_len(args) == arity))) {
                            None
                        } else {
                            let akres = xa_o2_mlin_self_arg_k(nth(k, args), active, shad, funs);
                            if akres.is_none() {
                                None
                            } else {
                                let kind = head(akres);
                                let nreuse = (if (kind == 1) { true } else { has_reuse });
                                let s1 = xa_o2_mlin_push_other_args(args, 0, k, active, shad, rem);
                                let s2 = xa_o2_mlin_push_nontail(tail(akres), active, shad, None, s1);
                                xa_o2_mlin_loop(s2, fname, arity, k, funs, nreuse)
                            }
                        }
                    } else {
                        xa_o2_mlin_loop(xa_o2_mlin_push_nontail(args, active, shad, canread, rem), fname, arity, k, funs, has_reuse)
                    }
                }
            }
        }
    }
}

/// Verifies whether parameter `k` of a function satisfies FBIP HAMT map linear ownership across its body.
pub fn xa_o2_check_mlin_body(fname: Val, arity: Val, k: Val, pname: Val, params: Val, body: Val, funs: Val) -> Val {
    let shad0 = xa_sym_set_add_list(params, None);
    xa_o2_mlin_loop(xa_o2_mlin_push_seq(body, true, pname, shad0, true, None), fname, arity, k, funs, None)
}

/// Computes initial per-parameter FBIP HAMT map candidate flags for unmutated, uncaptured parameters.
pub fn xa_o2_mlin_init_flags(fname: Val, arity: Val, params: Val, idx: Val, allparams: Val, body: Val, mset: Val, cset: Val, has1: Val, funs: Val, acc: Val) -> Val {
    if params.is_none() {
        if al_truthy(&(has1)) {
            cons(true, reverse(acc))
        } else {
            None
        }
    } else {
        let pn = head(params).to_string();
        let ok = if (xa_sb_has_p(pn, mset)).is_none() {
            if (xa_sb_has_p(pn, cset)).is_none() {
                xa_o2_check_mlin_body(fname, arity, idx, pn, allparams, body, funs)
            } else {
                None
            }
        } else {
            None
        };
        let flg = (if al_truthy(&(ok)) { 1 } else { 0 });
        let nh = (if al_truthy(&(ok)) { true } else { has1 });
        xa_o2_mlin_init_flags(fname, arity, tail(params), (idx + 1), allparams, body, mset, cset, nh, funs, cons(flg, acc))
    }
}

/// Intersects an external call site's fresh-map proofs against a callee's HAMT map FBIP parameter flags.
pub fn xa_o2_mlin_merge_ext(args: Val, flags: Val, shad: Val, mod_: Val, acc: Val) -> Val {
    if flags.is_none() {
        reverse(acc)
    } else {
        let flg = head(flags);
        if (flg == 0) {
            xa_o2_mlin_merge_ext(tail(args), tail(flags), shad, mod_, cons(0, acc))
        } else if al_truthy(&(xa_o2_fresh_map_p(head(args), shad, mod_))) {
            xa_o2_mlin_merge_ext(tail(args), tail(flags), shad, mod_, cons(1, acc))
        } else {
            xa_o2_mlin_merge_ext(tail(args), tail(flags), shad, mod_, cons(0, acc))
        }
    }
}

/// Intersects self-call arguments against HAMT map FBIP flags, accepting fresh maps or unshadowed
/// parameter pass-through/`map-put`/`put` updates.
pub fn xa_o2_mlin_merge_self(args: Val, params: Val, flags: Val, shad: Val, lshad: Val, mod_: Val, acc: Val) -> Val {
    if flags.is_none() {
        reverse(acc)
    } else {
        let flg = head(flags);
        let a0 = head(args);
        let pn = head(params).to_string();
        if (flg == 0) {
            xa_o2_mlin_merge_self(tail(args), tail(params), tail(flags), shad, lshad, mod_, cons(0, acc))
        } else if (al_truthy(&(xa_o2_fresh_map_p(a0, shad, mod_))) ||
            ((xa_sb_has_p(pn, lshad)).is_none() &&
                (!((xa_o2_mlin_self_arg_k(a0, pn, shad, xa_cmod_xcmfuns(mod_))).is_none())))) {
            xa_o2_mlin_merge_self(tail(args), tail(params), tail(flags), shad, lshad, mod_, cons(1, acc))
        } else {
            xa_o2_mlin_merge_self(tail(args), tail(params), tail(flags), shad, lshad, mod_, cons(0, acc))
        }
    }
}

/// Records a direct call site against the HAMT map FBIP table, marking escape on arity mismatch and
/// validating both external and self-calls.
pub fn xa_o2_mlin_record_call(hname: Val, args: Val, curfn: Val, shad: Val, lshad: Val, mod_: Val, tbl: Val) -> Val {
    let hit = xa_sb_get(hname, tbl);
    if hit.is_none() {
        tbl
    } else {
        let ent = tail(hit);
        if (nth(1, ent) == 1) {
            tbl
        } else {
            let frec = tail(xa_sb_get(hname, xa_cmod_xcmfuns(mod_)));
            if (!(xa_list_len(args) == nth(1, frec))) {
                xa_fp_mark_escape(hname, tbl)
            } else if (hname == curfn) {
                let nflags = xa_o2_mlin_merge_self(args, nth(2, frec), nth(2, ent), shad, lshad, mod_, None);
                xa_sb_put(hname, vec![nth(0, ent), 0, nflags], tbl)
            } else {
                let nflags = xa_o2_mlin_merge_ext(args, nth(2, ent), shad, mod_, None);
                xa_sb_put(hname, vec![1, 0, nflags], tbl)
            }
        }
    }
}

/// Explicit-stack call-site and escape scanner verifying all callers pass fresh or linear maps to HAMT map FBIP callees.
pub fn xa_o2_mlin_scan_loop(stk: Val, curfn: Val, mod_: Val, tbl: Val) -> Val {
    if stk.is_none() {
        tbl
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let expr = nth(0, top);
        let shad = nth(1, top);
        let lshad = nth(2, top);
        if symbolp(expr) {
            let nm = expr.to_string();
            if (xa_sb_has_p(nm, shad)).is_none() {
                xa_o2_mlin_scan_loop(rem, curfn, mod_, xa_fp_mark_escape(nm, tbl))
            } else {
                xa_o2_mlin_scan_loop(rem, curfn, mod_, tbl)
            }
        } else if pairp(expr).is_none() {
            xa_o2_mlin_scan_loop(rem, curfn, mod_, tbl)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_o2_mlin_scan_loop(xa_pure_push_items(expr, shad, lshad, rem), curfn, mod_, tbl)
            } else {
                let hn = hd.to_string();
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_o2_mlin_scan_loop(rem, curfn, mod_, tbl)
                } else if (hn == "case") {
                    xa_o2_mlin_scan_loop(cons(vec![head(args), shad, lshad], xa_o2_rlin_push_case3(tail(args), shad, lshad, rem)), curfn, mod_, tbl)
                } else if (hn == "let") {
                    let bnds = head(args);
                    let s1 = xa_o2_rlin_push_rhss3(bnds, shad, lshad, rem);
                    let bnames = xa_cap_let_names(bnds, None);
                    let nshad = xa_sym_set_add_list(bnames, shad);
                    let nlshad = xa_sym_set_add_list(bnames, lshad);
                    xa_o2_mlin_scan_loop(xa_pure_push_items(tail(args), nshad, nlshad, s1), curfn, mod_, tbl)
                } else if (hn == "let*") {
                    let res = xa_o2_rlin_scan_letstar(head(args), shad, lshad, rem);
                    xa_o2_mlin_scan_loop(xa_pure_push_items(tail(args), nth(0, res), nth(1, res), nth(2, res)), curfn, mod_, tbl)
                } else if (hn == "mv-let") {
                    let s1 = cons(vec![nth(1, args), shad, lshad], rem);
                    let nshad = xa_sym_set_add_list(head(args), shad);
                    let nlshad = xa_sym_set_add_list(head(args), lshad);
                    xa_o2_mlin_scan_loop(xa_pure_push_items(tail(tail(args)), nshad, nlshad, s1), curfn, mod_, tbl)
                } else if (hn == "lambda") {
                    let nshad = xa_sym_set_add_list(head(args), shad);
                    let nlshad = xa_sym_set_add_list(head(args), lshad);
                    xa_o2_mlin_scan_loop(xa_pure_push_items(tail(args), nshad, nlshad, rem), curfn, mod_, tbl)
                } else if (hn == "cond") {
                    xa_o2_mlin_scan_loop(xa_o2_rlin_push_cond3(args, shad, lshad, rem), curfn, mod_, tbl)
                } else if (hn == "__xa_setq") {
                    xa_o2_mlin_scan_loop(cons(vec![nth(1, args), shad, lshad], rem), curfn, mod_, tbl)
                } else {
                    let tbl2 = if (xa_sb_has_p(hn, shad)).is_none() {
                        xa_o2_mlin_record_call(hn, args, curfn, shad, lshad, mod_, tbl)
                    } else {
                        tbl
                    };
                    xa_o2_mlin_scan_loop(xa_pure_push_items(args, shad, lshad, rem), curfn, mod_, tbl2)
                }
            }
        }
    }
}

/// Scans every function body in the module to validate callers of HAMT map FBIP candidates.
pub fn xa_o2_mlin_scan_defuns(names: Val, mod_: Val, tbl: Val) -> Val {
    if names.is_none() {
        tbl
    } else {
        let fn_ = head(names);
        let frec = tail(xa_sb_get(fn_, xa_cmod_xcmfuns(mod_)));
        let body = nth(3, frec);
        if (xa_o2_body_mentions_tbl_loop(body, tbl)).is_none() {
            xa_o2_mlin_scan_defuns(tail(names), mod_, tbl)
        } else {
            let shad0 = xa_sym_set_add_list(nth(2, frec), None);
            let stk0 = xa_pure_push_items(body, shad0, None, None);
            let tbl2 = xa_o2_mlin_scan_loop(stk0, fn_, mod_, tbl);
            xa_o2_mlin_scan_defuns(tail(names), mod_, tbl2)
        }
    }
}

/// Disables FBIP in-place `reverse` analysis module-wide if any user function shadows `cons`, `reverse`,
/// `null`, `pairp`, `list`, or `values`.
pub fn xa_o2_rlin_ops_shadowed_p(funs: Val) -> Val {
    (
        (!((xa_sb_get("cons", funs)).is_none())) ||
        (
            (!((xa_sb_get("reverse", funs)).is_none())) ||
            (
                (!((xa_sb_get("null", funs)).is_none())) ||
                (
                    (!((xa_sb_get("pairp", funs)).is_none())) ||
                    ((!((xa_sb_get("list", funs)).is_none())) || (!((xa_sb_get("values", funs)).is_none())))
                )
            )
        )
    )
}

/// Collects all arguments of a self-TCO call except the accumulator at parameter index `k`.
pub fn xa_o2_rlin_other_args(args: Val, idx: Val, k: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else if (idx == k) {
        xa_o2_rlin_other_args(tail(args), (idx + 1), k, acc)
    } else {
        xa_o2_rlin_other_args(tail(args), (idx + 1), k, cons(head(args), acc))
    }
}

/// Recognizes `(reverse active)` in tail position for in-place destructive list reversal.
pub fn xa_o2_rlin_rev_of_p(expr: Val, active: Val, shad: Val) -> Val {
    if pairp(expr) {
        if symbolp(head(expr)) {
            if (head(expr).to_string() == "reverse") {
                if (xa_sb_has_p("reverse", shad)).is_none() {
                    (if (xa_list_len(tail(expr)) == 1) { xa_o2_is_var_p(nth(1, expr), active) } else { None })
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

/// Splits a tail `(values ...)` arg list to verify `(reverse active)` occurs at most once alongside
/// non-aliasing siblings.
pub fn xa_o2_rlin_values_split(args: Val, active: Val, shad: Val, revseen: Val, others: Val) -> Val {
    if args.is_none() {
        cons(revseen, reverse(others))
    } else {
        let a = head(args);
        if (revseen.is_none() && al_truthy(&(xa_o2_rlin_rev_of_p(a, active, shad)))) {
            xa_o2_rlin_values_split(tail(args), active, shad, true, others)
        } else {
            xa_o2_rlin_values_split(tail(args), active, shad, revseen, cons(a, others))
        }
    }
}

/// Whitelist of non-escaping predicates (`null`, `pairp`) permitted on an active `rlin` accumulator.
pub fn xa_o2_rlin_safe_pred_p(hn: Val, args: Val, active: Val, shad: Val) -> Val {
    if (xa_sb_has_p(hn, shad)).is_none() {
        if (xa_list_len(args) == 1) {
            (if ((hn == "null") || (hn == "pairp")) { xa_o2_is_var_p(head(args), active) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Explicit-stack FBIP `rlin` verifier proving an accumulator is only extended via `cons`, never escapes,
/// and ends in tail `reverse`.
pub fn xa_o2_rlin_loop(stk: Val, fname: Val, arity: Val, k: Val, has_rev: Val) -> Val {
    if stk.is_none() {
        has_rev
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let expr = nth(0, it);
        let tail_2 = nth(1, it);
        let active = nth(2, it);
        let shad = nth(3, it);
        if active.is_none() {
            xa_o2_rlin_loop(rem, fname, arity, k, has_rev)
        } else if symbolp(expr) {
            if (expr.to_string() == active) {
                None
            } else {
                xa_o2_rlin_loop(rem, fname, arity, k, has_rev)
            }
        } else if pairp(expr).is_none() {
            xa_o2_rlin_loop(rem, fname, arity, k, has_rev)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_o2_rlin_loop(xa_o2_lin_push_all_nontail(expr, active, shad, rem), fname, arity, k, has_rev)
            } else {
                let hn = hd.to_string();
                if (hn == active) {
                    None
                } else if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_o2_rlin_loop(rem, fname, arity, k, has_rev)
                } else if (hn == "with-arena") {
                    if al_truthy(&(xa_exprs_use_var_p(args, active))) {
                        None
                    } else {
                        xa_o2_rlin_loop(rem, fname, arity, k, has_rev)
                    }
                } else if (hn == "__xa_uniq") {
                    xa_o2_rlin_loop((if pairp(tail(args)) { cons(vec![nth(1, args), tail_2, active, shad], rem) } else { rem }), fname, arity, k, has_rev)
                } else if (hn == "if") {
                    let argc = xa_list_len(args);
                    if (argc == 2) {
                        let s1 = cons(vec![nth(1, args), tail_2, active, shad], rem);
                        xa_o2_rlin_loop(cons(vec![head(args), None, active, shad], s1), fname, arity, k, has_rev)
                    } else if (argc == 3) {
                        let s1 = cons(vec![nth(2, args), tail_2, active, shad], rem);
                        let s2 = cons(vec![nth(1, args), tail_2, active, shad], s1);
                        xa_o2_rlin_loop(cons(vec![head(args), None, active, shad], s2), fname, arity, k, has_rev)
                    } else {
                        None
                    }
                } else if (hn == "progn") {
                    xa_o2_rlin_loop(xa_o2_lin_push_seq(args, tail_2, active, shad, rem), fname, arity, k, has_rev)
                } else if (hn == "cond") {
                    let cr = xa_o2_vlin_push_cond(args, tail_2, active, shad, rem);
                    if cr.is_none() {
                        None
                    } else {
                        xa_o2_rlin_loop(tail(cr), fname, arity, k, has_rev)
                    }
                } else if (hn == "case") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else {
                        let cr = xa_o2_lin_push_case(tail(args), tail_2, active, shad, cons(vec![head(args), None, active, shad], rem));
                        if cr.is_none() {
                            None
                        } else {
                            xa_o2_rlin_loop(tail(cr), fname, arity, k, has_rev)
                        }
                    }
                } else if (hn == "let") {
                    if (pairp(args).is_none() ||
                        pairp(tail(args)).is_none() ||
                        xa_o2_vlin_let_bnds_ok_p(head(args)).is_none()) {
                        None
                    } else {
                        let bnds = head(args);
                        let bnames = xa_cap_let_names(bnds, None);
                        let nact = (if al_truthy(&(xa_euv_sym_in_list_p(bnames, active))) { None } else { active });
                        let nshad = xa_sym_set_add_list(bnames, shad);
                        let s1 = xa_o2_lin_push_seq(tail(args), tail_2, nact, nshad, rem);
                        xa_o2_rlin_loop(xa_o2_lin_push_all_nontail(xa_o2_collect_rhss(bnds, None), active, shad, s1), fname, arity, k, has_rev)
                    }
                } else if (hn == "let*") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else {
                        let lr = xa_o2_vlin_letstar_step(head(args), tail(args), tail_2, active, shad, rem);
                        if lr.is_none() {
                            None
                        } else {
                            xa_o2_rlin_loop(tail(lr), fname, arity, k, has_rev)
                        }
                    }
                } else if (hn == "mv-let") {
                    if (pairp(args).is_none() ||
                        pairp(tail(args)).is_none() ||
                        pairp(tail(tail(args))).is_none() ||
                        xa_o2_sc_all_syms_p(head(args)).is_none()) {
                        None
                    } else {
                        let vars = head(args);
                        let nact = (if al_truthy(&(xa_euv_sym_in_list_p(vars, active))) { None } else { active });
                        let nshad = xa_sym_set_add_list(vars, shad);
                        let s1 = xa_o2_lin_push_seq(tail(tail(args)), tail_2, nact, nshad, rem);
                        xa_o2_rlin_loop(cons(vec![nth(1, args), None, active, shad], s1), fname, arity, k, has_rev)
                    }
                } else if (hn == "lambda") {
                    if (pairp(args).is_none() || xa_o2_sc_all_syms_p(head(args)).is_none()) {
                        None
                    } else if ((!(al_truthy(&(xa_euv_sym_in_list_p(head(args), active))))) &&
                        al_truthy(&(xa_exprs_use_var_p(tail(args), active)))) {
                        None
                    } else {
                        xa_o2_rlin_loop(rem, fname, arity, k, has_rev)
                    }
                } else if (hn == "__xa_setq") {
                    if (pairp(args).is_none() || symbolp(head(args)).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else if (head(args).to_string() == active) {
                        None
                    } else {
                        xa_o2_rlin_loop(cons(vec![nth(1, args), None, active, shad], rem), fname, arity, k, has_rev)
                    }
                } else if (hn == "__xa_while") {
                    if al_truthy(&(xa_exprs_use_var_p(args, active))) {
                        None
                    } else {
                        xa_o2_rlin_loop(rem, fname, arity, k, has_rev)
                    }
                } else if al_truthy(&(xa_o2_rlin_safe_pred_p(hn, args, active, shad))) {
                    xa_o2_rlin_loop(rem, fname, arity, k, has_rev)
                } else if al_truthy(&(xa_o2_rlin_rev_of_p(expr, active, shad))) {
                    if tail_2.is_none() {
                        None
                    } else {
                        xa_o2_rlin_loop(rem, fname, arity, k, true)
                    }
                } else if ((hn == "values") && al_truthy(&(tail_2)) && (xa_sb_has_p("values", shad)).is_none()) {
                    let vr = xa_o2_rlin_values_split(args, active, shad, None, None);
                    if al_truthy(&(head(vr))) {
                        if al_truthy(&(xa_exprs_use_var_p(tail(vr), active))) {
                            None
                        } else {
                            xa_o2_rlin_loop(xa_o2_lin_push_all_nontail(tail(vr), active, shad, rem), fname, arity, k, true)
                        }
                    } else {
                        xa_o2_rlin_loop(xa_o2_lin_push_all_nontail(args, active, shad, rem), fname, arity, k, has_rev)
                    }
                } else if ((hn == fname) && (xa_sb_has_p(hn, shad)).is_none()) {
                    if (tail_2.is_none() || (!(xa_list_len(args) == arity))) {
                        None
                    } else {
                        let chk = xa_o2_rlin_self_checks(nth(k, args), xa_o2_rlin_other_args(args, 0, k, None), active, shad);
                        if al_eq(chk, sym("bad")) {
                            None
                        } else {
                            xa_o2_rlin_loop(xa_o2_lin_push_all_nontail(chk, active, shad, rem), fname, arity, k, has_rev)
                        }
                    }
                } else {
                    xa_o2_rlin_loop(xa_o2_lin_push_all_nontail(args, active, shad, rem), fname, arity, k, has_rev)
                }
            }
        }
    }
}

/// Verifies whether parameter `k` qualifies for FBIP in-place `reverse` across its function body.
pub fn xa_o2_check_rlin_body(fname: Val, arity: Val, k: Val, pname: Val, params: Val, body: Val) -> Val {
    let shad0 = xa_sym_set_add_list(params, None);
    xa_o2_rlin_loop(xa_o2_lin_push_seq(body, true, pname, shad0, None), fname, arity, k, None)
}

/// Counts occurrences of a parameter name to reject duplicate parameter names in `rlin` candidates.
pub fn xa_o2_rlin_count_sym(pn: Val, params: Val, cnt: Val) -> Val {
    if params.is_none() {
        cnt
    } else if (head(params).to_string() == pn) {
        xa_o2_rlin_count_sym(pn, tail(params), (cnt + 1))
    } else {
        xa_o2_rlin_count_sym(pn, tail(params), cnt)
    }
}

/// Computes initial per-parameter `rlin` candidate flags for unique, unmutated, uncaptured parameters.
pub fn xa_o2_rlin_init_flags(fname: Val, arity: Val, params: Val, idx: Val, allparams: Val, body: Val, mset: Val, cset: Val, has1: Val, acc: Val) -> Val {
    if params.is_none() {
        if al_truthy(&(has1)) {
            cons(true, reverse(acc))
        } else {
            None
        }
    } else {
        let pn = head(params).to_string();
        let ok = if (!(pn == "nil")) {
            if (!(pn == "t")) {
                if (xa_sb_has_p(pn, mset)).is_none() {
                    if (xa_sb_has_p(pn, cset)).is_none() {
                        if (xa_o2_rlin_count_sym(pn, allparams, 0) == 1) {
                            xa_o2_check_rlin_body(fname, arity, idx, pn, allparams, body)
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
        };
        let flg = (if al_truthy(&(ok)) { 1 } else { 0 });
        let nh = (if al_truthy(&(ok)) { true } else { has1 });
        xa_o2_rlin_init_flags(fname, arity, tail(params), (idx + 1), allparams, body, mset, cset, nh, cons(flg, acc))
    }
}

/// Pushes `let` initializer RHSs paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
pub fn xa_o2_rlin_push_rhss3(bnds: Val, shad: Val, lshad: Val, stk: Val) -> Val {
    if bnds.is_none() {
        stk
    } else {
        let b = head(bnds);
        if (pairp(b) && pairp(tail(b))) {
            xa_o2_rlin_push_rhss3(tail(bnds), shad, lshad, cons(vec![nth(1, b), shad, lshad], stk))
        } else {
            xa_o2_rlin_push_rhss3(tail(bnds), shad, lshad, stk)
        }
    }
}

/// Pushes all `cond` clause expressions paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
pub fn xa_o2_rlin_push_cond3(cls: Val, shad: Val, lshad: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xa_o2_rlin_push_cond3(tail(cls), shad, lshad, xa_pure_push_items(cl, shad, lshad, stk))
        } else {
            xa_o2_rlin_push_cond3(tail(cls), shad, lshad, stk)
        }
    }
}

/// Pushes all `case` clause bodies paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
pub fn xa_o2_rlin_push_case3(cls: Val, shad: Val, lshad: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xa_o2_rlin_push_case3(tail(cls), shad, lshad, xa_pure_push_items(tail(cl), shad, lshad, stk))
        } else {
            xa_o2_rlin_push_case3(tail(cls), shad, lshad, stk)
        }
    }
}

/// Queues `let*` RHSs while extending both `shad` and local-shadow `lshad` for `rlin` call-site scanning.
pub fn xa_o2_rlin_scan_letstar(bnds: Val, shad: Val, lshad: Val, stk: Val) -> Val {
    if bnds.is_none() {
        vec![shad, lshad, stk]
    } else {
        let b = head(bnds);
        if (pairp(b).is_none() || pairp(tail(b)).is_none()) {
            xa_o2_rlin_scan_letstar(tail(bnds), shad, lshad, stk)
        } else {
            let s1 = cons(vec![nth(1, b), shad, lshad], stk);
            let vn = xa_mac_bnd_var(b).to_string();
            xa_o2_rlin_scan_letstar(tail(bnds), xa_avl_put(vn, true, shad), xa_avl_put(vn, true, lshad), s1)
        }
    }
}

/// Tests whether a self-call passes accumulator `pn` directly, via `(cons _ pn)` or through a join of those
/// (xa-o2-join-arg-walk).
pub fn xa_o2_rlin_self_pass_p(arg: Val, pn: Val, shad: Val) -> Val {
    (!((xa_o2_join_arg_walk(vec![cons(arg, shad)], sym("r"), pn, sym("none"), None, None)).is_none()))
}

/// Expressions of an `rlin` self-call that may not mention the accumulator `active` (the other arguments and the
/// accumulator argument's join checks), or `'bad` when the accumulator argument has another shape or one mentions it.
pub fn xa_o2_rlin_self_checks(ak: Val, others: Val, active: Val, shad: Val) -> Val {
    let jr = xa_o2_join_arg_walk(vec![cons(ak, shad)], sym("r"), active, sym("none"), None, None);
    if jr.is_none() {
        sym("bad")
    } else {
        let chk = xa_append_fast(tail(jr), others);
        if al_truthy(&(xa_exprs_use_var_p(chk, active))) {
            sym("bad")
        } else {
            chk
        }
    }
}

/// Intersects self-call arguments against `rlin` flags, accepting fresh spines or unshadowed `pn`/`(cons _
/// pn)` pass-through.
pub fn xa_o2_rlin_merge_self(args: Val, params: Val, flags: Val, shad: Val, lshad: Val, mod_: Val, acc: Val) -> Val {
    if flags.is_none() {
        reverse(acc)
    } else {
        let flg = head(flags);
        let a0 = head(args);
        let pn = head(params).to_string();
        if (flg == 0) {
            xa_o2_rlin_merge_self(tail(args), tail(params), tail(flags), shad, lshad, mod_, cons(0, acc))
        } else if (al_truthy(&(xa_o2_fresh_spine_p(a0, shad, mod_))) ||
            ((xa_sb_has_p(pn, lshad)).is_none() && al_truthy(&(xa_o2_rlin_self_pass_p(a0, pn, shad))))) {
            xa_o2_rlin_merge_self(tail(args), tail(params), tail(flags), shad, lshad, mod_, cons(1, acc))
        } else {
            xa_o2_rlin_merge_self(tail(args), tail(params), tail(flags), shad, lshad, mod_, cons(0, acc))
        }
    }
}

/// Records a direct call site against the `rlin` table, verifying fresh spines on external calls and
/// pass-through on self-calls.
pub fn xa_o2_rlin_record_call(hname: Val, args: Val, curfn: Val, shad: Val, lshad: Val, mod_: Val, tbl: Val) -> Val {
    let hit = xa_sb_get(hname, tbl);
    if hit.is_none() {
        tbl
    } else {
        let ent = tail(hit);
        if (nth(1, ent) == 1) {
            tbl
        } else {
            let frec = tail(xa_sb_get(hname, xa_cmod_xcmfuns(mod_)));
            if (!(xa_list_len(args) == nth(1, frec))) {
                xa_fp_mark_escape(hname, tbl)
            } else if (hname == curfn) {
                let nflags = xa_o2_rlin_merge_self(args, nth(2, frec), nth(2, ent), shad, lshad, mod_, None);
                xa_sb_put(hname, vec![nth(0, ent), 0, nflags], tbl)
            } else {
                let nflags = xa_o2_lin_merge_ext(args, nth(2, ent), shad, mod_, None);
                xa_sb_put(hname, vec![1, 0, nflags], tbl)
            }
        }
    }
}

/// Explicit-stack call-site and escape scanner verifying all callers supply freshly owned spines to `rlin` callees.
pub fn xa_o2_rlin_scan_loop(stk: Val, curfn: Val, mod_: Val, tbl: Val) -> Val {
    if stk.is_none() {
        tbl
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let expr = nth(0, top);
        let shad = nth(1, top);
        let lshad = nth(2, top);
        if symbolp(expr) {
            let nm = expr.to_string();
            if (xa_sb_has_p(nm, shad)).is_none() {
                xa_o2_rlin_scan_loop(rem, curfn, mod_, xa_fp_mark_escape(nm, tbl))
            } else {
                xa_o2_rlin_scan_loop(rem, curfn, mod_, tbl)
            }
        } else if pairp(expr).is_none() {
            xa_o2_rlin_scan_loop(rem, curfn, mod_, tbl)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_o2_rlin_scan_loop(xa_pure_push_items(expr, shad, lshad, rem), curfn, mod_, tbl)
            } else {
                let hn = hd.to_string();
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_o2_rlin_scan_loop(rem, curfn, mod_, tbl)
                } else if (hn == "case") {
                    xa_o2_rlin_scan_loop(cons(vec![head(args), shad, lshad], xa_o2_rlin_push_case3(tail(args), shad, lshad, rem)), curfn, mod_, tbl)
                } else if (hn == "let") {
                    let bnds = head(args);
                    let s1 = xa_o2_rlin_push_rhss3(bnds, shad, lshad, rem);
                    let bnames = xa_cap_let_names(bnds, None);
                    let nshad = xa_sym_set_add_list(bnames, shad);
                    let nlshad = xa_sym_set_add_list(bnames, lshad);
                    xa_o2_rlin_scan_loop(xa_pure_push_items(tail(args), nshad, nlshad, s1), curfn, mod_, tbl)
                } else if (hn == "let*") {
                    let res = xa_o2_rlin_scan_letstar(head(args), shad, lshad, rem);
                    xa_o2_rlin_scan_loop(xa_pure_push_items(tail(args), nth(0, res), nth(1, res), nth(2, res)), curfn, mod_, tbl)
                } else if (hn == "mv-let") {
                    let s1 = cons(vec![nth(1, args), shad, lshad], rem);
                    let nshad = xa_sym_set_add_list(head(args), shad);
                    let nlshad = xa_sym_set_add_list(head(args), lshad);
                    xa_o2_rlin_scan_loop(xa_pure_push_items(tail(tail(args)), nshad, nlshad, s1), curfn, mod_, tbl)
                } else if (hn == "lambda") {
                    let nshad = xa_sym_set_add_list(head(args), shad);
                    let nlshad = xa_sym_set_add_list(head(args), lshad);
                    xa_o2_rlin_scan_loop(xa_pure_push_items(tail(args), nshad, nlshad, rem), curfn, mod_, tbl)
                } else if (hn == "cond") {
                    xa_o2_rlin_scan_loop(xa_o2_rlin_push_cond3(args, shad, lshad, rem), curfn, mod_, tbl)
                } else if (hn == "__xa_setq") {
                    xa_o2_rlin_scan_loop(cons(vec![nth(1, args), shad, lshad], rem), curfn, mod_, tbl)
                } else {
                    let tbl2 = if (xa_sb_has_p(hn, shad)).is_none() {
                        xa_o2_rlin_record_call(hn, args, curfn, shad, lshad, mod_, tbl)
                    } else {
                        tbl
                    };
                    xa_o2_rlin_scan_loop(xa_pure_push_items(args, shad, lshad, rem), curfn, mod_, tbl2)
                }
            }
        }
    }
}

/// Scans every function body in the module to validate callers of FBIP `rlin` candidates.
pub fn xa_o2_rlin_scan_defuns(names: Val, mod_: Val, tbl: Val) -> Val {
    if names.is_none() {
        tbl
    } else {
        let fn_ = head(names);
        let frec = tail(xa_sb_get(fn_, xa_cmod_xcmfuns(mod_)));
        let body = nth(3, frec);
        if (xa_o2_body_mentions_tbl_loop(body, tbl)).is_none() {
            xa_o2_rlin_scan_defuns(tail(names), mod_, tbl)
        } else {
            let shad0 = xa_sym_set_add_list(nth(2, frec), None);
            let stk0 = xa_pure_push_items(body, shad0, None, None);
            let tbl2 = xa_o2_rlin_scan_loop(stk0, fn_, mod_, tbl);
            xa_o2_rlin_scan_defuns(tail(names), mod_, tbl2)
        }
    }
}

/// Explicit-stack scan checking whether an AST constructs any unboxed `__xa_raw_f64_struct` or `__xa_raw_i64_struct`.
pub fn xa_o2_has_raw_struct_loop(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if symbolp(e) {
            let nm = e.to_string();
            if ((nm == "__xa_raw_f64_struct") || (nm == "__xa_raw_i64_struct")) {
                true
            } else {
                xa_o2_has_raw_struct_loop(rem)
            }
        } else if pairp(e) {
            if (symbolp(head(e)) &&
                ((head(e).to_string() == "quote") || (head(e).to_string() == "__xa_vec_lit"))) {
                xa_o2_has_raw_struct_loop(rem)
            } else {
                xa_o2_has_raw_struct_loop(cons(head(e), cons(tail(e), rem)))
            }
        } else {
            xa_o2_has_raw_struct_loop(rem)
        }
    }
}

/// True when integer block id `b` appears in list `xs`.
// local
fn xa_air_r1_mem_i64_p(b: i64, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(xs) == b) {
        true
    } else {
        xa_air_r1_mem_i64_p(b, tail(xs))
    }
}

/// Track up to 4 distinct using blocks per var (capped at `'many` beyond 4).
// local
fn xa_air_r1_mark_use(v: Val, b: i64, um: Val) -> Val {
    let cur = um.get(v);
    if cur.is_none() {
        map_put(um, v, vec![b])
    } else if (al_eq(cur, sym("many")) || al_truthy(&(xa_air_r1_mem_i64_p(b, cur)))) {
        um
    } else if (xa_list_len(cur) < 4) {
        map_put(um, v, cons(b, cur))
    } else {
        map_put(um, v, sym("many"))
    }
}

// local
fn xa_air_r1_mark_bargs(as_: Val, b: i64, um: Val) -> Val {
    if as_.is_none() {
        um
    } else {
        let a = head(as_);
        xa_air_r1_mark_bargs(tail(as_), b, if al_eq(xa_air_v_op_tag(a), sym("var")) {
            xa_air_r1_mark_use(xa_air_v_op_arg1(a), b, um)
        } else {
            um
        })
    }
}

// local
fn xa_air_r1_mark_ops(as_: Val, b: i64, um: Val) -> Val {
    if as_.is_none() {
        um
    } else {
        let a = head(as_);
        let tg = xa_air_v_op_tag(a);
        if al_eq(tg, sym("var")) {
            xa_air_r1_mark_ops(tail(as_), b, xa_air_r1_mark_use(xa_air_v_op_arg1(a), b, um))
        } else if al_eq(tg, sym("blk-ref")) {
            xa_air_r1_mark_ops(tail(as_), b, xa_air_r1_mark_bargs(xa_air_v_op_arg2(a), b, um))
        } else if al_eq(tg, sym("sw-arm")) {
            let br = xa_air_v_op_arg2(a);
            xa_air_r1_mark_ops(tail(as_), b, if al_eq(xa_air_v_op_tag(br), sym("blk-ref")) {
                xa_air_r1_mark_bargs(xa_air_v_op_arg2(br), b, um)
            } else {
                um
            })
        } else {
            xa_air_r1_mark_ops(tail(as_), b, um)
        }
    }
}

// local
fn xa_air_r1_uses_insts(insts: Vec<Val>, i: i64, n: i64, b: i64, um: Val) -> Val {
    if (i >= n) {
        um
    } else {
        xa_air_r1_uses_insts(insts, al_wrap((i + 1)), n, b, xa_air_r1_mark_ops(xa_air_inst_args(al_vec_ref(insts, i)), b, um))
    }
}

pub fn xa_air_r1_uses_blks(blocks: Vec<Val>, b: i64, nb: i64, um: Val) -> Val {
    if (b >= nb) {
        um
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let tm = xa_air_blk_term(blk);
        let um1 = xa_air_r1_uses_insts(insts, 0, insts.len(), b, um);
        let um2 = (if tm.is_none() { um1 } else { xa_air_r1_mark_ops(xa_air_term_args(tm), b, um1) });
        xa_air_r1_uses_blks(blocks, al_wrap((b + 1)), nb, um2)
    }
}

/// Never sink `l.sext`/`l.zext` away from their producing `l.load`/`l.loadx` (preserves fused `movslq`/`movzbl`).
pub fn xa_air_r1_pure_sink_op_p(op: Val) -> Val {
    (
        (op == "l.add") ||
        (
            (op == "l.sub") ||
            (
                (op == "l.and") ||
                (
                    (op == "l.or") ||
                    (
                        (op == "l.xor") ||
                        (
                            (op == "l.shl") ||
                            (
                                (op == "l.sar") ||
                                ((op == "l.shr") || ((op == "l.trunc") || ((op == "l.fix.word") || (op == "h.const"))))
                            )
                        )
                    )
                )
            )
        )
    )
}

/// True when no var operand of `as` has GC-managed `val` type (safe to sink across any block without extending GC roots).
pub fn xa_air_r1_no_val_args_p(as_: Val, vt: Val) -> Val {
    if as_.is_none() {
        true
    } else if (al_eq(xa_air_v_op_tag(head(as_)), sym("var")) &&
        ((xa_air_v_val_type(xa_air_v_op_arg1(head(as_)), vt)).to_string() == "val")) {
        None
    } else {
        xa_air_r1_no_val_args_p(tail(as_), vt)
    }
}

/// True when instruction `ins` is a pinned op (such as `h.refine`) that must stay in the leading prefix of its block.
pub fn xa_air_r1_pinned_inst_p(ins: Val) -> Val {
    let op = xa_air_inst_op(ins);
    let opstr = (if stringp(op) { op } else { op.to_string() });
    if (opstr == "h.refine") {
        true
    } else {
        let info = xa_air_op_info(opstr);
        ((!info.is_none()) && (!((nth(5, info) & 4) == 0)))
    }
}

/// Strictly tail-recursive check whether variable name `dn` appears in fact S-expression worklist `wl`.
// local
fn xa_air_r1_sexp_has_var_wl(wl: Val, dn: Val) -> Val {
    if wl.is_none() {
        None
    } else if pairp(head(wl)) {
        xa_air_r1_sexp_has_var_wl(cons(head(head(wl)), cons(tail(head(wl)), tail(wl))), dn)
    } else if ((stringp(head(wl)) || symbolp(head(wl))) && (head(wl).to_string() == dn)) {
        true
    } else {
        xa_air_r1_sexp_has_var_wl(tail(wl), dn)
    }
}

/// True when any leading pinned instruction in `v` references `dn` in its operands or facts.
pub fn xa_air_r1_pinned_uses_var_p(v: Vec<Val>, i: i64, n: i64, dn: Val) -> Val {
    if ((i >= n) || (!(al_truthy(&(xa_air_r1_pinned_inst_p(al_vec_ref(v, i))))))) {
        None
    } else {
        let ins = al_vec_ref(v, i);
        let hit = al_or(
            xa_air_sbb_ops_uses_any_p(xa_air_inst_args(ins), map_put(HashMap::new(), dn, true)),
            || xa_air_r1_sexp_has_var_wl(xa_air_inst_facts(ins), dn)
        );
        if al_truthy(&(hit)) {
            true
        } else {
            xa_air_r1_pinned_uses_var_p(v, al_wrap((i + 1)), n, dn)
        }
    }
}

/// True when block `tid`'s leading pinned-op prefix references variable `dn`.
pub fn xa_air_r1_blk_pinned_uses_p(blocks: Vec<Val>, tid: i64, dn: Val) -> Val {
    let insts = xa_air_blk_insts(al_vec_ref(blocks, tid));
    xa_air_r1_pinned_uses_var_p(insts, 0, insts.len(), dn)
}

/// Push leading pinned instructions `v[i..p)` in reverse onto `acc`, returning `(cons p acc)`.
// local
fn xa_air_r1_push_pinned(v: Vec<Val>, i: i64, n: i64, acc: Val) -> Val {
    if ((i >= n) || (!(al_truthy(&(xa_air_r1_pinned_inst_p(al_vec_ref(v, i))))))) {
        cons(i, acc)
    } else {
        xa_air_r1_push_pinned(v, al_wrap((i + 1)), n, cons(al_vec_ref(v, i), acc))
    }
}

/// True when any instruction in `v[i..n)` references `dn` inside its relational `facts` S-expression.
// local
fn xa_air_r1_insts_facts_uses_p(v: Vec<Val>, i: i64, n: i64, dn: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&(xa_air_r1_sexp_has_var_wl(xa_air_inst_facts(al_vec_ref(v, i)), dn))) {
        true
    } else {
        xa_air_r1_insts_facts_uses_p(v, al_wrap((i + 1)), n, dn)
    }
}

/// True when every target block in `ts` is a distinct cold block clean of prior sinks/substs, pinned uses, and fact refs.
// local
fn xa_air_r1_cold_tgts_ok_p(ts: Val, b: i64, blocks: Vec<Val>, cold_m: Val, sunk_from: Val, sink_m: Val, csub_m: Val, dn: Val) -> Val {
    if ts.is_none() {
        true
    } else {
        let t0 = head(ts);
        let ti = xa_air_blk_insts(al_vec_ref(blocks, t0));
        if ((!(t0 == b)) &&
            cold_m.contains_key(t0) &&
            (!sunk_from.contains_key(t0)) &&
            (!sink_m.contains_key(t0)) &&
            (!csub_m.contains_key(t0)) &&
            (!(al_truthy(&(xa_air_r1_blk_pinned_uses_p(blocks, t0, dn))))) &&
            (!(al_truthy(&(xa_air_r1_insts_facts_uses_p(ti, 0, ti.len(), dn)))))) {
            xa_air_r1_cold_tgts_ok_p(tail(ts), b, blocks, cold_m, sunk_from, sink_m, csub_m, dn)
        } else {
            None
        }
    }
}

/// Clone `ins` into each extra cold target block `ts` with a fresh dst name and record local `dn -> dn_k` substs.
// local
fn xa_air_r1_clone_extra(ts: Val, ins: Val, dn: Val, d0: Val, op: Val, vt: Val, taken: Val, sink_m: Val, csub_m: Val) -> Val {
    if ts.is_none() {
        vec![taken, sink_m, csub_m]
    } else {
        let tk = head(ts);
        let dnk = xa_air_opt_loop_fresh_blk(concat("_r1c_", dn, "_"), "", tk, vt, taken);
        let insk = xa_air_mk_inst(
            vec![vec![dnk, xa_air_v_param_type(d0)]],
            op,
            xa_air_inst_args(ins),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            xa_air_inst_attrs(ins)
        );
        let sm1 = map_put(sink_m, tk, cons(insk, sink_m.get(tk)));
        let cs1 = map_put(csub_m, tk, map_put((if csub_m.contains_key(tk) { csub_m.get(tk) } else { HashMap::new() }), dn, vec![sym("var"), dnk]));
        xa_air_r1_clone_extra(tail(ts), ins, dn, d0, op, vt, map_put(taken, dnk, true), sm1, cs1)
    }
}

// local
fn xa_air_r1_sink_scan_blk(blocks: Vec<Val>, insts: Vec<Val>, i: i64, b: i64, cold_m: Val, um: Val, vt: Val, taken: Val, sink_m: Val, csub_m: Val, sunk_from: Val, kept: Val, chg: Val) -> Val {
    if (i < 0) {
        vec![xa_air_list_to_vec(kept), taken, sink_m, csub_m, chg]
    } else {
        let ins = al_vec_ref(insts, i);
        let ds = xa_air_inst_dsts(ins);
        let op = xa_air_inst_op(ins).to_string();
        let dn = (if (pairp(ds) && tail(ds).is_none()) { xa_air_v_dst_name(head(ds)) } else { None });
        let tgts = (if dn.is_none() { None } else { um.get(dn) });
        let can = if pairp(tgts) {
            if (!(al_eq(tgts, sym("many")))) {
                if (!csub_m.contains_key(b)) {
                    if al_truthy(&(xa_air_r1_pure_sink_op_p(op))) {
                        xa_air_r1_no_val_args_p(xa_air_inst_args(ins), vt)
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
        };
        if (al_truthy(&(can)) &&
            tail(tgts).is_none() &&
            (!(head(tgts) == b)) &&
            cold_m.contains_key(head(tgts)) &&
            (!csub_m.contains_key(head(tgts))) &&
            (!(al_truthy(&(xa_air_r1_blk_pinned_uses_p(blocks, head(tgts), dn)))))) {
            let t0 = head(tgts);
            xa_air_r1_sink_scan_blk(blocks, insts, al_wrap((i - 1)), b, cold_m, um, vt, taken, map_put(sink_m, t0, cons(ins, sink_m.get(t0))), csub_m, sunk_from, kept, true)
        } else if (al_truthy(&(can)) &&
            pairp(tail(tgts)) &&
            (tail(tail(tgts)).is_none() || (op == "l.fix.word")) &&
            al_truthy(&(xa_air_r1_cold_tgts_ok_p(tgts, b, blocks, cold_m, sunk_from, sink_m, csub_m, dn)))) {
            let t0 = head(tgts);
            let sm1 = map_put(sink_m, t0, cons(ins, sink_m.get(t0)));
            let cr = xa_air_r1_clone_extra(tail(tgts), ins, dn, head(ds), op, vt, taken, sm1, csub_m);
            xa_air_r1_sink_scan_blk(blocks, insts, al_wrap((i - 1)), b, cold_m, um, vt, nth(0, cr), nth(1, cr), nth(2, cr), sunk_from, kept, true)
        } else {
            xa_air_r1_sink_scan_blk(blocks, insts, al_wrap((i - 1)), b, cold_m, um, vt, taken, sink_m, csub_m, sunk_from, cons(ins, kept), chg)
        }
    }
}

// local
fn xa_air_r1_cold_set(blocks: Vec<Val>, b: i64, nb: i64, m: Val) -> Val {
    if (b >= nb) {
        m
    } else {
        let is_c = xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "cold");
        xa_air_r1_cold_set(blocks, al_wrap((b + 1)), nb, (if al_truthy(&(is_c)) { map_put(m, b, true) } else { m }))
    }
}

// local
fn xa_air_r1_sink_blks(blocks: Vec<Val>, rrpo: Val, cold_m: Val, um: Val, vt: Val, taken: Val, sink_m: Val, csub_m: Val, sunk_from: Val, edits: Val, chg: Val) -> Val {
    if rrpo.is_none() {
        vec![edits, sink_m, csub_m, chg]
    } else if cold_m.contains_key(head(rrpo)) {
        xa_air_r1_sink_blks(blocks, tail(rrpo), cold_m, um, vt, taken, sink_m, csub_m, sunk_from, edits, chg)
    } else {
        let b = head(rrpo);
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let r = xa_air_r1_sink_scan_blk(blocks, insts, al_wrap((insts.len() - 1)), b, cold_m, um, vt, taken, sink_m, csub_m, sunk_from, None, None);
        let bchg = nth(4, r);
        let ed1 = if al_truthy(&(bchg)) {
            map_put(edits, b, xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                nth(0, r),
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            ))
        } else {
            edits
        };
        xa_air_r1_sink_blks(blocks, tail(rrpo), cold_m, um, vt, nth(1, r), nth(2, r), nth(3, r), (if al_truthy(&(bchg)) { map_put(sunk_from, b, true) } else { sunk_from }), ed1, (if al_truthy(&(chg)) { chg } else { bchg }))
    }
}

/// Tail-recursively split leading pinned instructions of list `ys` and insert forward-ordered `xs` after them.
// local
fn xa_air_r1_prepend_list_loop(xs: Val, ys: Val, acc: Val) -> Val {
    if (pairp(ys) && al_truthy(&(xa_air_r1_pinned_inst_p(head(ys))))) {
        xa_air_r1_prepend_list_loop(xs, tail(ys), cons(head(ys), acc))
    } else {
        xa_rev_prepend(xa_rev_prepend(xs, acc), ys)
    }
}

/// Insert forward-ordered instructions `xs` immediately after the leading pinned-op prefix of list `ys`.
pub fn xa_air_r1_prepend_list(xs: Val, ys: Val) -> Val {
    if xs.is_none() {
        ys
    } else {
        xa_air_r1_prepend_list_loop(xs, ys, None)
    }
}

/// Insert forward-ordered instructions `xs` immediately after the leading pinned-op prefix of `v`.
pub fn xa_air_r1_prepend_vec(xs: Val, v: Vec<Val>, i: i64, n: i64, acc: Val) -> Val {
    let pr = xa_air_r1_push_pinned(v, i, n, None);
    let p = head(pr);
    let a1 = xa_rev_prepend(xs, tail(pr));
    xa_air_opt_ll_vec_slice(v, p, n, a1)
}

// local
fn xa_air_r1_subst_insts(insts: Vec<Val>, i: i64, n: i64, sm: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ins = al_vec_ref(insts, i);
        let nas = xa_air_opt_subst_ops(xa_air_inst_args(ins), sm, None);
        xa_air_r1_subst_insts(insts, al_wrap((i + 1)), n, sm, cons(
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
    }
}

pub fn xa_air_r1_sink_apply(blocks: Vec<Val>, b: i64, nb: i64, edits: Val, sink_m: Val, csub_m: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let b0 = (if edits.contains_key(b) { edits.get(b) } else { al_vec_ref(blocks, b) });
        let snk = sink_m.get(b);
        let csm = csub_m.get(b);
        let i0 = xa_air_blk_insts(b0);
        let i1 = (if csm.is_none() { i0 } else { xa_air_r1_subst_insts(i0, 0, i0.len(), csm, None) });
        let t0 = xa_air_blk_term(b0);
        let t1 = if (csm.is_none() || t0.is_none()) {
            t0
        } else {
            xa_air_mk_term(
                xa_air_term_op(t0),
                xa_air_opt_subst_ops(xa_air_term_args(t0), csm, None),
                xa_air_term_src(t0),
                xa_air_term_attrs(t0)
            )
        };
        let i2 = (if snk.is_none() { i1 } else { xa_air_r1_prepend_vec(snk, i1, 0, i1.len(), reverse(snk)) });
        let b1 = if (snk.is_none() && csm.is_none()) {
            b0
        } else {
            xa_air_mk_blk(b, xa_air_blk_name(b0), xa_air_blk_params(b0), i2, t1, xa_air_blk_attrs(b0))
        };
        xa_air_r1_sink_apply(blocks, al_wrap((b + 1)), nb, edits, sink_m, csub_m, cons(b1, acc))
    }
}

/// Public entry R1-B: Sink pure non-val-operand instructions used solely in 1-2 (up to 4 for l.fix.word) cold blocks.
// local
fn xa_air_opt_r1_sink_once(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    let vt = xa_air_fn_valtbl(fn_);
    let cold_m = xa_air_r1_cold_set(blocks, 0, nb, HashMap::new());
    if (cold_m.len() == 0) {
        fn_
    } else {
        let pri = xa_air_opt_blks_pri(blocks, xa_air_fn_blkidx(fn_));
        let rpo = nth(1, pri);
        if (!(xa_list_len(rpo) == nb)) {
            fn_
        } else {
            let um = xa_air_r1_uses_blks(blocks, 0, nb, HashMap::new());
            let r = xa_air_r1_sink_blks(blocks, reverse(rpo), cold_m, um, vt, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), None);
            if (!(al_truthy(&(nth(3, r))))) {
                fn_
            } else {
                xa_air_opt_rebuild_fn(
                    fn_,
                    xa_air_r1_sink_apply(blocks, 0, nb, nth(0, r), nth(1, r), nth(2, r), None)
                )
            }
        }
    }
}

pub fn xa_air_opt_r1_sink_cold_fn(fn_: Val) -> Val {
    if (!al_truthy(&(xa_air_opt_loop_enabled_p(fn_)))) {
        fn_
    } else {
        let f1 = xa_air_opt_r1_sink_once(fn_);
        if al_eq(f1, fn_) {
            fn_
        } else {
            let f2 = xa_air_opt_r1_sink_once(f1);
            if al_eq(f2, f1) {
                f1
            } else {
                xa_air_opt_r1_sink_once(f2)
            }
        }
    }
}

/// Match single-pred `B2` with 0 params and 1 inst `(c2 = l.ult (i K2) ln; br c2 B3 Trap)` where `K2 >= k1`.
// local
fn xa_air_r1_match_c2(blk: Val, k1: i64, ln: Val, trap: Val) -> Val {
    let ps = xa_air_blk_params(blk);
    let insts = xa_air_blk_insts(blk);
    let tm = xa_air_blk_term(blk);
    if (pairp(ps) ||
        (!(insts.len() == 1)) ||
        tm.is_none() ||
        (!(xa_air_term_op(tm).to_string() == "br"))) {
        None
    } else {
        let i0 = insts[0];
        let d0 = xa_air_inst_dsts(i0);
        let a0 = xa_air_inst_args(i0);
        let tas = xa_air_term_args(tm);
        if ((xa_air_inst_op(i0).to_string() == "l.ult") &&
            pairp(d0) &&
            tail(d0).is_none() &&
            (xa_list_len(a0) == 2) &&
            al_eq(xa_air_v_op_tag(nth(0, a0)), sym("imm-i")) &&
            al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(0, a0))))) &&
            (xa_air_v_op_arg1(nth(0, a0)) >= k1) &&
            (xa_air_v_op_arg1(nth(0, a0)) <= 1073741823) &&
            al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) &&
            (xa_air_v_op_arg1(nth(1, a0)) == ln) &&
            (xa_list_len(tas) == 3) &&
            al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")) &&
            (xa_air_v_op_arg1(nth(0, tas)) == xa_air_v_dst_name(head(d0))) &&
            al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref")) &&
            al_eq(xa_air_v_op_tag(nth(2, tas)), sym("blk-ref")) &&
            (xa_air_v_op_arg2(nth(2, tas))).is_none() &&
            (xa_air_v_op_arg1(nth(2, tas)) == trap)) {
            vec![xa_air_v_op_arg1(nth(0, a0)), xa_air_v_dst_name(head(d0)), nth(1, tas)]
        } else {
            None
        }
    }
}

/// Match single-pred `B2` with 0 params and 2 insts `(v2 = l.add base (i K2); c2 = l.ult v2 ln; br c2 B3 F2)`
/// where `base` is either `x` (so `d = K2`) or `x`'s base `bx` (`x = l.add bx K1`, so `d = K2 - K1`), `1 <= d <= 16`.
// local
fn xa_air_r1_match_bw2(blk: Val, x: Val, ln: Val, bx: Val, k1: i64) -> Val {
    let ps = xa_air_blk_params(blk);
    let insts = xa_air_blk_insts(blk);
    let tm = xa_air_blk_term(blk);
    if (pairp(ps) ||
        (!(insts.len() == 2)) ||
        tm.is_none() ||
        (!(xa_air_term_op(tm).to_string() == "br"))) {
        None
    } else {
        let i0 = insts[0];
        let i1 = insts[1];
        let d0 = xa_air_inst_dsts(i0);
        let d1 = xa_air_inst_dsts(i1);
        let a0 = xa_air_inst_args(i0);
        let a1 = xa_air_inst_args(i1);
        let tas = xa_air_term_args(tm);
        let is_add = if (xa_air_inst_op(i0).to_string() == "l.add") {
            if pairp(d0) {
                if tail(d0).is_none() {
                    if (xa_list_len(a0) == 2) {
                        if al_eq(xa_air_v_op_tag(nth(0, a0)), sym("var")) {
                            if al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-i")) {
                                xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, a0)))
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
        };
        let b0 = (if al_truthy(&(is_add)) { xa_air_v_op_arg1(nth(0, a0)) } else { None });
        let k2 = (if al_truthy(&(is_add)) { xa_air_v_op_arg1(nth(1, a0)) } else { -1 });
        let dk = (if (al_truthy(&(is_add)) && (b0 == x)) { k2 } else { (if (al_truthy(&(is_add)) && (!bx.is_none()) && (b0 == bx)) { al_wrap((k2 - k1)) } else { -1 }) });
        if ((dk >= 1) &&
            (dk <= 16) &&
            (xa_air_inst_op(i1).to_string() == "l.ult") &&
            pairp(d1) &&
            tail(d1).is_none() &&
            (xa_list_len(a1) == 2) &&
            al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) &&
            (xa_air_v_op_arg1(nth(0, a1)) == xa_air_v_dst_name(head(d0))) &&
            al_eq(xa_air_v_op_tag(nth(1, a1)), sym("var")) &&
            (xa_air_v_op_arg1(nth(1, a1)) == ln) &&
            (xa_list_len(tas) == 3) &&
            al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")) &&
            (xa_air_v_op_arg1(nth(0, tas)) == xa_air_v_dst_name(head(d1))) &&
            al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref")) &&
            (xa_air_v_op_arg2(nth(1, tas))).is_none() &&
            al_eq(xa_air_v_op_tag(nth(2, tas)), sym("blk-ref"))) {
            vec![
                dk,
                xa_air_v_dst_name(head(d0)),
                xa_air_v_dst_name(head(d1)),
                xa_air_v_op_arg1(nth(1, tas)),
                nth(2, tas),
                i0
            ]
        } else {
            None
        }
    }
}

/// Unwrap `x = (l.add bx (i K1))` (`1 <= K1 <= 16`) in `def-m`, returning `(cons bx K1)` or `(cons nil 0)`.
// local
fn xa_air_r1_addk_of(x: Val, def_m: Val) -> Val {
    let ins = def_m.get(x);
    if (ins.is_none() || (!(xa_air_inst_op(ins).to_string() == "l.add"))) {
        cons(None, 0)
    } else {
        let as_ = xa_air_inst_args(ins);
        if ((xa_list_len(as_) == 2) &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) &&
            al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, as_))))) &&
            (xa_air_v_op_arg1(nth(1, as_)) >= 1) &&
            (xa_air_v_op_arg1(nth(1, as_)) <= 16)) {
            cons(xa_air_v_op_arg1(nth(0, as_)), xa_air_v_op_arg1(nth(1, as_)))
        } else {
            cons(None, 0)
        }
    }
}

/// Scan blocks for C1 (const-const same-trap `l.ult`) and C2 (different-fallback `x <u ln` + `x+d <u ln`).
/// Tracks bypassed inner blocks in `skip-m` so a bypassed `B2` can never be chained as a new outer block.
// local
fn xa_air_r1_bce_scan(blocks: Vec<Val>, b: i64, nb: i64, blkidx: Val, idom: Val, pred_cnt: Val, len_m: Val, def_m: Val, vt: Val, taken: Val, lim_m: Val, ins_m: Val, pre_m: Val, skip_m: Val, edits: Val, extra: Val, chg: Val) -> Val {
    if (b >= nb) {
        vec![edits, ins_m, pre_m, extra, chg]
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let n = insts.len();
        let tm = xa_air_blk_term(blk);
        if ((n < 1) ||
            tm.is_none() ||
            (!(xa_air_term_op(tm).to_string() == "br")) ||
            edits.contains_key(b) ||
            skip_m.contains_key(b)) {
            xa_air_r1_bce_scan(blocks, al_wrap((b + 1)), nb, blkidx, idom, pred_cnt, len_m, def_m, vt, taken, lim_m, ins_m, pre_m, skip_m, edits, extra, chg)
        } else {
            let last = al_vec_ref(insts, al_wrap((n - 1)));
            let ld = xa_air_inst_dsts(last);
            let la = xa_air_inst_args(last);
            let tas = xa_air_term_args(tm);
            let ok_ult = (
                (xa_air_inst_op(last).to_string() == "l.ult") &&
                (
                    pairp(ld) &&
                    (
                        tail(ld).is_none() &&
                        (
                            (xa_list_len(la) == 2) &&
                            (
                                al_eq(xa_air_v_op_tag(nth(1, la)), sym("var")) &&
                                (
                                    (xa_list_len(tas) == 3) &&
                                    (
                                        al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")) &&
                                        (
                                            (xa_air_v_op_arg1(nth(0, tas)) == xa_air_v_dst_name(head(ld))) &&
                                            (
                                                al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref")) &&
                                                (
                                                    (xa_air_v_op_arg2(nth(1, tas))).is_none() &&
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
            );
            let b2id = (if al_truthy(&(ok_ult)) { blkidx.get(xa_air_v_op_arg1(nth(1, tas))) } else { None });
            let b2_ok = (
                (!b2id.is_none()) &&
                (
                    (!(b2id == b)) &&
                    (
                        (pred_cnt.get(b2id) == 1) &&
                        ((!edits.contains_key(b2id)) && ((!skip_m.contains_key(b2id)) && (!pre_m.contains_key(b2id))))
                    )
                )
            );
            let ln = (if al_truthy(&(ok_ult)) { xa_air_v_op_arg1(nth(1, la)) } else { None });
            let c1nm = (if al_truthy(&(ok_ult)) { xa_air_v_dst_name(head(ld)) } else { None });
            if (al_truthy(&(b2_ok)) &&
                al_eq(xa_air_v_op_tag(nth(0, la)), sym("imm-i")) &&
                al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(0, la))))) &&
                (xa_air_v_op_arg1(nth(0, la)) >= 0) &&
                (xa_air_v_op_arg2(nth(2, tas))).is_none() &&
                al_truthy(&({
                    let mc = xa_air_r1_match_c2(al_vec_ref(blocks, b2id), xa_air_v_op_arg1(nth(0, la)), ln, xa_air_v_op_arg1(nth(2, tas)));
                    if (!mc.is_none()) {
                        if (!(al_truthy(&(xa_air_opt_shl3_any_watched_flat_p(
                                xa_air_v_op_arg2(nth(2, mc)),
                                map_put(map_put(HashMap::new(), c1nm, true), nth(1, mc), true)
                            ))))) {
                            xa_air_sbb_no_escape_p(
                                blocks,
                                0,
                                nb,
                                map_put(map_put(HashMap::new(), b, true), b2id, true),
                                map_put(map_put(HashMap::new(), c1nm, true), nth(1, mc), true)
                            )
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                }))) {
                let mc = xa_air_r1_match_c2(al_vec_ref(blocks, b2id), xa_air_v_op_arg1(nth(0, la)), ln, xa_air_v_op_arg1(nth(2, tas)));
                let nlast = xa_air_mk_inst(
                    ld,
                    "l.ult",
                    vec![vec![sym("imm-i"), nth(0, mc)], nth(1, la)],
                    xa_air_inst_facts(last),
                    xa_air_inst_src(last),
                    xa_air_inst_attrs(last)
                );
                let ninsts = xa_air_list_to_vec(reverse(cons(nlast, xa_air_opt_gvn_prefix(insts, 0, al_wrap((n - 1)), None))));
                let ntm = xa_air_mk_term(
                    "br",
                    vec![nth(0, tas), nth(2, mc), nth(2, tas)],
                    xa_air_term_src(tm),
                    xa_air_term_attrs(tm)
                );
                let nblk = xa_air_mk_blk(b, xa_air_blk_name(blk), xa_air_blk_params(blk), ninsts, ntm, xa_air_blk_attrs(blk));
                xa_air_r1_bce_scan(blocks, al_wrap((b + 1)), nb, blkidx, idom, pred_cnt, len_m, def_m, vt, taken, lim_m, ins_m, pre_m, map_put(skip_m, b2id, true), map_put(edits, b, nblk), extra, true)
            } else if (al_truthy(&(b2_ok)) &&
                al_eq(xa_air_v_op_tag(nth(0, la)), sym("var")) &&
                len_m.contains_key(ln) &&
                (!(al_truthy(&(xa_air_opt_shl3_any_watched_flat_p(
                    xa_air_v_op_arg2(nth(2, tas)),
                    map_put(HashMap::new(), c1nm, true)
                ))))) &&
                al_truthy(&({
                    let x = xa_air_v_op_arg1(nth(0, la));
                    let ak = xa_air_r1_addk_of(x, def_m);
                    let mb = xa_air_r1_match_bw2(al_vec_ref(blocks, b2id), x, ln, head(ak), tail(ak));
                    if mb.is_none() {
                        None
                    } else {
                        let b3id = blkidx.get(nth(3, mb));
                        let v2nm = nth(1, mb);
                        let c2nm = nth(2, mb);
                        let f2r = nth(4, mb);
                        let f2_clean = (!(al_truthy(&(xa_air_opt_shl3_any_watched_flat_p(
                            xa_air_v_op_arg2(f2r),
                            map_put(map_put(map_put(HashMap::new(), v2nm, true), c2nm, true), c1nm, true)
                        )))));
                        let v2_dead = xa_air_sbb_no_escape_p(
                            blocks,
                            0,
                            nb,
                            map_put(HashMap::new(), b2id, true),
                            map_put(HashMap::new(), v2nm, true)
                        );
                        let b3_ok = if (!b3id.is_none()) {
                            if (!(b3id == b)) {
                                if (!(b3id == b2id)) {
                                    if (pred_cnt.get(b3id) == 1) {
                                        if (xa_air_blk_params(al_vec_ref(blocks, b3id))).is_none() {
                                            if (!pre_m.contains_key(b3id)) {
                                                if (!skip_m.contains_key(b3id)) {
                                                    if (!(al_truthy(&(xa_air_r1_blk_pinned_uses_p(blocks, b3id, v2nm))))) {
                                                        xa_air_sbb_no_escape_p(
                                                            blocks,
                                                            0,
                                                            nb,
                                                            map_put(xa_air_r1_ua_safe_blks(blocks, 0, nb, b3id, idom, HashMap::new()), b2id, true),
                                                            map_put(HashMap::new(), v2nm, true)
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
                        };
                        if al_truthy(&(f2_clean)) {
                            if al_truthy(&((if al_truthy(&(v2_dead)) { v2_dead } else { b3_ok }))) {
                                xa_air_sbb_no_escape_p(
                                    blocks,
                                    0,
                                    nb,
                                    map_put(map_put(HashMap::new(), b, true), b2id, true),
                                    map_put(map_put(HashMap::new(), c1nm, true), c2nm, true)
                                )
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    }
                }))) {
                let x = xa_air_v_op_arg1(nth(0, la));
                let ak = xa_air_r1_addk_of(x, def_m);
                let mb = xa_air_r1_match_bw2(al_vec_ref(blocks, b2id), x, ln, head(ak), tail(ak));
                let k = nth(0, mb);
                let v2nm = nth(1, mb);
                let b3nm = nth(3, mb);
                let b3id = blkidx.get(b3nm);
                let f2ref = nth(4, mb);
                let i0 = nth(5, mb);
                let v2_dead = xa_air_sbb_no_escape_p(
                    blocks,
                    0,
                    nb,
                    map_put(HashMap::new(), b2id, true),
                    map_put(HashMap::new(), v2nm, true)
                );
                let lkey = concat(ln, ":", number_to_string(k));
                let hit = lim_m.get(lkey);
                let lm_nm = if (!hit.is_none()) {
                    hit
                } else {
                    xa_air_opt_loop_fresh_blk(concat("_r1l_", ln, "_"), "", k, vt, taken)
                };
                let ge_nm = if (!hit.is_none()) {
                    None
                } else {
                    xa_air_opt_loop_fresh_blk(concat("_r1g_", ln, "_"), "", k, vt, map_put(taken, lm_nm, true))
                };
                let dm_nm = if (!hit.is_none()) {
                    None
                } else {
                    xa_air_opt_loop_fresh_blk(
                        concat("_r1d_", ln, "_"),
                        "",
                        k,
                        vt,
                        map_put(map_put(taken, lm_nm, true), ge_nm, true)
                    )
                };
                let tk0 = if (!hit.is_none()) {
                    taken
                } else {
                    map_put(map_put(map_put(taken, lm_nm, true), ge_nm, true), dm_nm, true)
                };
                let cf_nm = xa_air_opt_loop_fresh_blk(concat("_r1f_", number_to_string(b), "_"), "", k, vt, tk0);
                let cs_nm = xa_air_opt_loop_fresh_blk(
                    concat("_r1s_", number_to_string(b), "_"),
                    "",
                    k,
                    vt,
                    map_put(tk0, cf_nm, true)
                );
                let bs_nm = xa_air_opt_loop_fresh_blk(
                    concat("r1bw_sl_", number_to_string(b), "_"),
                    "",
                    k,
                    blkidx,
                    map_put(map_put(tk0, cf_nm, true), cs_nm, true)
                );
                let tk1 = map_put(map_put(map_put(tk0, cf_nm, true), cs_nm, true), bs_nm, true);
                let ex = if (!hit.is_none()) {
                    None
                } else {
                    vec![
                        xa_air_mk_inst(
                            vec![vec![ge_nm, "b1"]],
                            "l.uge",
                            vec![vec![sym("var"), ln], vec![sym("imm-i"), k]],
                            None,
                            None,
                            None
                        ),
                        xa_air_mk_inst(
                            vec![vec![dm_nm, "i64"]],
                            "l.sub",
                            vec![vec![sym("var"), ln], vec![sym("imm-i"), k]],
                            None,
                            None,
                            None
                        ),
                        xa_air_mk_inst(
                            vec![vec![lm_nm, "i64"]],
                            "l.select",
                            vec![vec![sym("var"), ge_nm], vec![sym("var"), dm_nm], vec![sym("imm-i"), 0]],
                            None,
                            None,
                            None
                        )
                    ]
                };
                let db = len_m.get(ln);
                let ins_m1 = (if ex.is_none() { ins_m } else { map_put(ins_m, db, cons(cons(ln, ex), ins_m.get(db))) });
                let nlast = xa_air_mk_inst(
                    vec![vec![cf_nm, "b1"]],
                    "l.ult",
                    vec![vec![sym("var"), x], vec![sym("var"), lm_nm]],
                    xa_air_inst_facts(last),
                    xa_air_inst_src(last),
                    xa_air_inst_attrs(last)
                );
                let ninsts = xa_air_list_to_vec(reverse(cons(nlast, xa_air_opt_gvn_prefix(insts, 0, al_wrap((n - 1)), None))));
                let ntm = xa_air_mk_term(
                    "br",
                    vec![vec![sym("var"), cf_nm], vec![sym("blk-ref"), b3nm, None], vec![sym("blk-ref"), bs_nm, None]],
                    xa_air_term_src(tm),
                    xa_air_term_attrs(tm)
                );
                let nblk = xa_air_mk_blk(b, xa_air_blk_name(blk), xa_air_blk_params(blk), ninsts, ntm, xa_air_blk_attrs(blk));
                let sins = xa_air_mk_inst(
                    vec![vec![cs_nm, "b1"]],
                    "l.ult",
                    vec![vec![sym("var"), x], vec![sym("var"), ln]],
                    None,
                    None,
                    None
                );
                let stm = xa_air_mk_term(
                    "br",
                    vec![vec![sym("var"), cs_nm], f2ref, nth(2, tas)],
                    xa_air_term_src(tm),
                    xa_air_term_attrs(tm)
                );
                let sblk = xa_air_mk_blk(-1, bs_nm, None, xa_air_list_to_vec(vec![sins]), stm, vec!["cold"]);
                let pre_m1 = (if al_truthy(&(v2_dead)) { pre_m } else { map_put(pre_m, b3id, vec![i0]) });
                xa_air_r1_bce_scan(blocks, al_wrap((b + 1)), nb, blkidx, idom, pred_cnt, len_m, def_m, vt, tk1, (if hit.is_none() { map_put(lim_m, lkey, lm_nm) } else { lim_m }), ins_m1, pre_m1, map_put(skip_m, b2id, true), map_put(edits, b, nblk), cons(sblk, extra), true)
            } else {
                xa_air_r1_bce_scan(blocks, al_wrap((b + 1)), nb, blkidx, idom, pred_cnt, len_m, def_m, vt, taken, lim_m, ins_m, pre_m, skip_m, edits, extra, chg)
            }
        }
    }
}

// local
fn xa_air_r1_bce_merge(blocks: Vec<Val>, b: i64, nb: i64, edits: Val, ins_m: Val, pre_m: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let b0 = (if edits.contains_key(b) { edits.get(b) } else { al_vec_ref(blocks, b) });
        let ps = ins_m.get(b);
        let pr = pre_m.get(b);
        let i0 = if ps.is_none() {
            xa_air_blk_insts(b0)
        } else {
            xa_air_bp_apply_ins(xa_air_blk_insts(b0), ps)
        };
        let i1 = (if pr.is_none() { i0 } else { xa_air_r1_prepend_vec(pr, i0, 0, i0.len(), reverse(pr)) });
        let b1 = if (ps.is_none() && pr.is_none()) {
            b0
        } else {
            xa_air_mk_blk(
                xa_air_blk_id(b0),
                xa_air_blk_name(b0),
                xa_air_blk_params(b0),
                i1,
                xa_air_blk_term(b0),
                xa_air_blk_attrs(b0)
            )
        };
        xa_air_r1_bce_merge(blocks, al_wrap((b + 1)), nb, edits, ins_m, pre_m, cons(b1, acc))
    }
}

/// Public entry R1-C: Consecutive const-ult + different-fallback `(x <u len) && (x+d <u len)` BCE window merge.
pub fn xa_air_opt_r1_bce_win_fn(fn_: Val) -> Val {
    if (!al_truthy(&(xa_air_opt_loop_enabled_p(fn_)))) {
        fn_
    } else {
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        if (nb < 3) {
            fn_
        } else {
            let blkidx = xa_air_fn_blkidx(fn_);
            let vt = xa_air_fn_valtbl(fn_);
            let idom = nth(2, xa_air_opt_blks_pri(blocks, blkidx));
            let len_m = xa_air_bp_objlen_def_blk(blocks, 0, nb, vt, HashMap::new());
            let sc = xa_air_r1_scan_blks(blocks, 0, nb, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new());
            let pred_cnt = xa_air_opt_l_dp_pred_counts(blocks, 0, nb, blkidx, HashMap::new());
            let r = xa_air_r1_bce_scan(blocks, 0, nb, blkidx, idom, pred_cnt, len_m, nth(0, sc), vt, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), None, None);
            if (!(al_truthy(&(nth(4, r))))) {
                fn_
            } else {
                let mblks = xa_air_r1_bce_merge(blocks, 0, nb, nth(0, r), nth(1, r), nth(2, r), None);
                let ex = reverse(nth(3, r));
                let fblks = (if ex.is_none() { mblks } else { xa_air_opt_l_append_blks(mblks, 0, nb, ex, None) });
                xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(fn_, fblks))
            }
        }
    }
}

/// True when attribute list `attrs` binds `key` to value `val`.
pub fn xa_air_v_attr_eq_p(attrs: Val, key: Val, val: Val) -> Val {
    let r = xa_air_v_get_attr(attrs, key);
    (pairp(r) && (tail(r) == val))
}

/// True when instruction vector `iv[i..n)` references SSA variable `v`.
// local
fn xa_air_r1_vec_has_p(iv: Vec<Val>, i: i64, n: i64, v: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&(xa_air_uiv2_ops_has_p(xa_air_inst_args(al_vec_ref(iv, i)), v))) {
        true
    } else {
        xa_air_r1_vec_has_p(iv, al_wrap((i + 1)), n, v)
    }
}

/// True when block `blk` has no successors and does not reference `v` in its instructions or terminator.
// local
fn xa_air_r1_blk_dead_trap_p(blk: Val, v: Val) -> Val {
    let tm = xa_air_blk_term(blk);
    let iv = xa_air_blk_insts(blk);
    (
        (!tm.is_none()) &&
        (
            (xa_air_term_op(tm).to_string() == "trap") &&
            (
                (!(al_truthy(&(xa_air_uiv2_ops_has_p(xa_air_term_args(tm), v))))) &&
                (!(al_truthy(&(xa_air_r1_vec_has_p(iv, 0, iv.len(), v)))))
            )
        )
    )
}

/// True when `v` is used inside `insts[i..n)` ONLY by instruction `and-ins` (`l.and v 7`).
// local
fn xa_air_r1_only_and_use_p(insts: Vec<Val>, i: i64, n: i64, v: Val, and_ins: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let ins = al_vec_ref(insts, i);
        if (al_eq(ins, and_ins) || (!(al_truthy(&(xa_air_uiv2_ops_has_p(xa_air_inst_args(ins), v)))))) {
            xa_air_r1_only_and_use_p(insts, al_wrap((i + 1)), n, v, and_ins)
        } else {
            None
        }
    }
}

/// Seed `m8-m` from dominating tag-0 entry guards `(br (l.eq (l.and v 7) 0) T trap_blk)` in handler-free functions
/// where `v` and `t1 = (l.and v 7)` are defined in `b`, `t1` has single use (`ucnt[t1] == 1`, consumed only by `ci`),
/// and `v` is never used in `b` (except `l.and v 7`), in `b`'s terminator, or in the terminal trap block `trap_blk`.
pub fn xa_air_r1_seed_m8_guards(blocks: Vec<Val>, b: i64, nb: i64, blkidx: Val, def_m: Val, defb_m: Val, ucnt: Val, m8_m: Val) -> Val {
    if ((b >= nb) || ((b == 0) && al_truthy(&(xa_air_opt_has_handler_p(blocks, 0, nb))))) {
        m8_m
    } else {
        let blk = al_vec_ref(blocks, b);
        let tm = xa_air_blk_term(blk);
        let tas = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "br")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        let ok0 = (
            (xa_list_len(tas) == 3) &&
            (
                al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")) &&
                (
                    al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref")) &&
                    al_eq(xa_air_v_op_tag(nth(2, tas)), sym("blk-ref"))
                )
            )
        );
        let ci = (if al_truthy(&(ok0)) { def_m.get(xa_air_v_op_arg1(nth(0, tas))) } else { None });
        let cop = (if ci.is_none() { "" } else { xa_air_inst_op(ci).to_string() });
        let cas = (if ci.is_none() { None } else { xa_air_inst_args(ci) });
        let is_eq = (
            ((cop == "l.eq") || (cop == "l.ne")) &&
            (
                (xa_list_len(cas) == 2) &&
                (al_eq(xa_air_v_op_tag(nth(0, cas)), sym("var")) && (nth(1, cas) == vec![sym("imm-i"), 0]))
            )
        );
        let ai = (if al_truthy(&(is_eq)) { def_m.get(xa_air_v_op_arg1(nth(0, cas))) } else { None });
        let aas = if ((!ai.is_none()) && (xa_air_inst_op(ai).to_string() == "l.and")) {
            xa_air_inst_args(ai)
        } else {
            None
        };
        let v = if ((xa_list_len(aas) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, aas)), sym("var")) &&
                (nth(1, aas) == vec![sym("imm-i"), 7])) {
            xa_air_v_op_arg1(nth(0, aas))
        } else {
            None
        };
        let t1 = (if v.is_none() { None } else { xa_air_v_dst_name(head(xa_air_inst_dsts(ai))) });
        let fref = (if (cop == "l.eq") { nth(2, tas) } else { nth(1, tas) });
        let fid = (if v.is_none() { None } else { blkidx.get(xa_air_v_op_arg1(fref)) });
        let dp = (if v.is_none() { None } else { defb_m.get(v) });
        let tdp = (if t1.is_none() { None } else { defb_m.get(t1) });
        let iv = xa_air_blk_insts(blk);
        let cand = if (!fid.is_none()) {
            if pairp(dp) {
                if (head(dp) == b) {
                    if pairp(tdp) {
                        if (head(tdp) == b) {
                            if al_truthy(&(xa_air_r1_blk_dead_trap_p(al_vec_ref(blocks, fid), v))) {
                                if (!(al_truthy(&(xa_air_uiv2_ops_has_p(tas, v))))) {
                                    xa_air_r1_only_and_use_p(iv, 0, iv.len(), v, ai)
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
        };
        let ucnt1 = if (al_truthy(&(cand)) && ucnt.is_none()) {
            head(xa_air_r1_ucnt_blks(blocks, 0, nb, HashMap::new(), HashMap::new()))
        } else {
            ucnt
        };
        let m1 = (if (al_truthy(&(cand)) && (ucnt1.get(t1) == 1)) { map_put(m8_m, v, true) } else { m8_m });
        xa_air_r1_seed_m8_guards(blocks, al_wrap((b + 1)), nb, blkidx, def_m, defb_m, ucnt1, m1)
    }
}

/// Record a signed `<` fact (`vx < bound`) at single-pred branch target `tb` into `lt-m` when `bound` is a valid upper bound.
pub fn xa_air_r1_lt_rec(op: Val, a0: Val, a1: Val, cattrs: Val, tb: i64, vt: Val, m8_m: Val, sw_m: Val, lt_m: Val) -> Val {
    let swp = ((op == "l.gt") || (op == "l.le"));
    let lo = (if al_truthy(&(swp)) { a1 } else { a0 });
    let hi = (if al_truthy(&(swp)) { a0 } else { a1 });
    let hi_fix = xa_air_v_attr_eq_p(cattrs, (if al_truthy(&(swp)) { "k0" } else { "k1" }), "fix");
    if (!(al_eq(xa_air_v_op_tag(lo), sym("var")))) {
        lt_m
    } else {
        let vx = xa_air_v_op_arg1(lo);
        if (!((xa_air_v_val_type(vx, vt)).to_string() == "i64")) {
            lt_m
        } else if al_eq(xa_air_v_op_tag(hi), sym("var")) {
            let vy = xa_air_v_op_arg1(hi);
            if (((xa_air_v_val_type(vy, vt)).to_string() == "i64") &&
                (al_truthy(&(hi_fix)) ||
                    m8_m.contains_key(vy) ||
                    (xa_air_r1_op_sw(vec![sym("var"), vy], sw_m) <= 61))) {
                map_put(lt_m, vx, cons(cons(tb, vy), lt_m.get(vx)))
            } else {
                lt_m
            }
        } else if al_eq(xa_air_v_op_tag(hi), sym("imm-i")) {
            let kv = xa_air_v_op_arg1(hi);
            if (numberp(kv) && (!f64p(kv)) && (kv <= 9223372036854775800)) {
                map_put(lt_m, vx, cons(cons(tb, cons(sym("imm"), kv)), lt_m.get(vx)))
            } else {
                lt_m
            }
        } else {
            lt_m
        }
    }
}

/// True when constant upper bound `kv` on `x < kv` (raw) or `8*x < kv` (tagged) proves `x + k <= 2^60 - 1`.
pub fn xa_air_r1_lt_imm_ok_p(kv: Val, k: i64, raw_p: Val) -> Val {
    let lim = al_wrap((1152921504606846975 - al_wrap((k - 1))));
    if al_truthy(&(raw_p)) {
        (kv <= lim)
    } else {
        ((al_mod(kv, 8) == 0) && (kv <= (lim * 8)))
    }
}

/// Derive `(lt-m . ge0-m)` refinements along single-pred edge `from -> tgt` of `br c T F` for shift factoring,
/// including tagged `(l.lt (l.shl x 3) b)` comparisons where `b` has `(attr k1 "fix")` and constant fixnum bounds.
pub fn xa_air_opt_sf_edge_lt_ex(ci: Val, pol: Val, lt_m: Val, ge0_m: Val, f61: Val, shl0: Val, len_m: Val, ak_m: Val) -> Val {
    if (!pairp(ci)) {
        cons(lt_m, ge0_m)
    } else {
        let op0 = nth(0, ci);
        let op = (if al_truthy(&(pol)) { op0 } else { xa_air_opt_l_dp_neg_cmp(op0) });
        let a = nth(1, ci);
        let b = nth(2, ci);
        let cattrs = (if pairp(tail(tail(tail(ci)))) { nth(3, ci) } else { None });
        let av = (if al_eq(xa_air_v_op_tag(a), sym("var")) { xa_air_v_op_arg1(a) } else { None });
        let bv = (if al_eq(xa_air_v_op_tag(b), sym("var")) { xa_air_v_op_arg1(b) } else { None });
        if ((op == "l.lt") &&
            (!av.is_none()) &&
            (!bv.is_none()) &&
            f61.contains_key(av) &&
            f61.contains_key(bv)) {
            let lt1 = (if (lt_m.contains_key(av) && (lt_m.get(av) >= 1)) { lt_m } else { map_put(lt_m, av, 1) });
            let g1 = (if ge0_m.contains_key(av) { map_put(ge0_m, bv, true) } else { ge0_m });
            cons(lt1, g1)
        } else if ((op == "l.gt") &&
            (!av.is_none()) &&
            (!bv.is_none()) &&
            f61.contains_key(av) &&
            f61.contains_key(bv)) {
            let lt1 = (if (lt_m.contains_key(bv) && (lt_m.get(bv) >= 1)) { lt_m } else { map_put(lt_m, bv, 1) });
            let g1 = (if ge0_m.contains_key(bv) { map_put(ge0_m, av, true) } else { ge0_m });
            cons(lt1, g1)
        } else if ((op == "l.lt") &&
            (!av.is_none()) &&
            f61.contains_key(av) &&
            al_eq(xa_air_v_op_tag(b), sym("imm-i")) &&
            (xa_air_v_op_arg1(b) <= 1152921504606846975)) {
            let rem = (1152921504606846976 - xa_air_v_op_arg1(b));
            let hr = (if (rem > 64) { 64 } else { (if (rem < 1) { 1 } else { rem }) });
            let lt1 = (if (lt_m.contains_key(av) && (lt_m.get(av) >= hr)) { lt_m } else { map_put(lt_m, av, hr) });
            cons(lt1, ge0_m)
        } else if ((op == "l.gt") &&
            (!bv.is_none()) &&
            f61.contains_key(bv) &&
            al_eq(xa_air_v_op_tag(a), sym("imm-i")) &&
            (xa_air_v_op_arg1(a) <= 1152921504606846975)) {
            let rem = (1152921504606846976 - xa_air_v_op_arg1(a));
            let hr = (if (rem > 64) { 64 } else { (if (rem < 1) { 1 } else { rem }) });
            let lt1 = (if (lt_m.contains_key(bv) && (lt_m.get(bv) >= hr)) { lt_m } else { map_put(lt_m, bv, hr) });
            cons(lt1, ge0_m)
        } else if ((op == "l.lt") &&
            (!av.is_none()) &&
            shl0.contains_key(av) &&
            al_truthy(&(xa_air_v_attr_eq_p(cattrs, "k1", "fix")))) {
            let s0 = shl0.get(av);
            if ((tail(s0) == 3) &&
                al_eq(xa_air_v_op_tag(head(s0)), sym("var")) &&
                f61.contains_key(xa_air_v_op_arg1(head(s0)))) {
                let xv = xa_air_v_op_arg1(head(s0));
                let lt1 = (if (lt_m.contains_key(xv) && (lt_m.get(xv) >= 1)) { lt_m } else { map_put(lt_m, xv, 1) });
                cons(lt1, ge0_m)
            } else {
                cons(lt_m, ge0_m)
            }
        } else if ((op == "l.gt") &&
            (!bv.is_none()) &&
            shl0.contains_key(bv) &&
            al_truthy(&(xa_air_v_attr_eq_p(cattrs, "k0", "fix")))) {
            let s1 = shl0.get(bv);
            if ((tail(s1) == 3) &&
                al_eq(xa_air_v_op_tag(head(s1)), sym("var")) &&
                f61.contains_key(xa_air_v_op_arg1(head(s1)))) {
                let xv = xa_air_v_op_arg1(head(s1));
                let lt1 = (if (lt_m.contains_key(xv) && (lt_m.get(xv) >= 1)) { lt_m } else { map_put(lt_m, xv, 1) });
                cons(lt1, ge0_m)
            } else {
                cons(lt_m, ge0_m)
            }
        } else if ((op == "l.ult") && (!av.is_none()) && (!bv.is_none()) && len_m.contains_key(bv)) {
            let lt1 = (if (lt_m.contains_key(av) && (lt_m.get(av) >= 1)) { lt_m } else { map_put(lt_m, av, 1) });
            let g1 = map_put(ge0_m, av, true);
            let ak = ak_m.get(av);
            if (pairp(ak) && f61.contains_key(head(ak))) {
                let mx = al_wrap((tail(ak) + 1));
                cons(
                    if (lt1.contains_key(head(ak)) && (lt1.get(head(ak)) >= mx)) {
                        lt1
                    } else {
                        map_put(lt1, head(ak), mx)
                    },
                    g1
                )
            } else {
                cons(lt1, g1)
            }
        } else {
            cons(lt_m, ge0_m)
        }
    }
}

/// True when every `(key . blk-ref)` pair in `arms` branches to the exact same `tref` (distinct from `dref`).
// local
fn xa_air_opt_af_same_tgt_p(arms: Val, tref: Val) -> Val {
    if arms.is_none() {
        true
    } else if (tail(head(arms)) == tref) {
        xa_air_opt_af_same_tgt_p(tail(arms), tref)
    } else {
        None
    }
}

/// Return the last key of non-empty ascending sorted `arms`.
// local
fn xa_air_opt_af_last_key(arms: Val) -> Val {
    if tail(arms).is_none() {
        head(head(arms))
    } else {
        xa_air_opt_af_last_key(tail(arms))
    }
}

/// True when every key in `arms` is an exact multiple of 8 (tagged fixnum constants).
// local
fn xa_air_opt_af_all_m8_p(arms: Val) -> Val {
    if arms.is_none() {
        true
    } else if (al_mod(head(head(arms)), 8) == 0) {
        xa_air_opt_af_all_m8_p(tail(arms))
    } else {
        None
    }
}

/// True when `i64` `scrut` is proven tag-0 (multiple of 8) from its defining instruction in `fdef` and `vt`.
// local
fn xa_air_opt_af_scrut_m8_p(scrut: Val, fdef: Val, vt: Val) -> Val {
    let ins = fdef.get(scrut);
    if ins.is_none() {
        None
    } else {
        let op = xa_air_inst_op(ins).to_string();
        let as_ = xa_air_inst_args(ins);
        if ((op == "l.val.bits") &&
            (xa_list_len(as_) == 1) &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var"))) {
            xa_air_opt_tags_has_p(xa_air_v_val_facts(xa_air_v_op_arg1(nth(0, as_)), vt), "fix")
        } else if ((op == "l.shl") &&
            (xa_list_len(as_) == 2) &&
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i"))) {
            let k = xa_air_v_op_arg1(nth(1, as_));
            (numberp(k) && ((k >= 3) && (k <= 60)))
        } else {
            None
        }
    }
}

/// Compute exact `2^e` (`0 <= e <= 63`) via arbitrary-precision doubling (Stage-0 safe, never wraps at 61 bits).
// local
fn xa_air_opt_af_pow2(e: i64, acc: Val) -> Val {
    if (e <= 0) {
        acc
    } else {
        xa_air_opt_af_pow2(al_wrap((e - 1)), (acc * 2))
    }
}

/// Build exact unsigned 64-bit membership bitmask over sorted unique keys `arms` shifted by `(k/scale) - lo`.
// local
fn xa_air_opt_af_build_mask(arms: Val, lo: Val, scale: Val, acc: Val) -> Val {
    if arms.is_none() {
        if (acc >= 9223372036854775808i128) {
            (acc - 18446744073709551616i128)
        } else {
            acc
        }
    } else {
        let k0 = head(head(arms));
        let k = (if (scale == 8) { al_div(k0, 8) } else { k0 });
        let bit = (k - lo);
        xa_air_opt_af_build_mask(tail(arms), lo, scale, (acc + xa_air_opt_af_pow2(bit, 1)))
    }
}

/// True when loop bound `lim` is proven tag-0 (multiple of 8) either from its def or from `(attr k0/k1 "fix")` on `gbid`'s guard.
pub fn xa_air_opt_tag0_lim_p(lim: Val, gbid: i64, fx: Val) -> Val {
    if al_truthy(&(xa_air_opt_tag0_i64_p(lim, fx))) {
        true
    } else if (!al_truthy(&(xa_air_opt_licm_var_p(lim)))) {
        None
    } else {
        let blk = al_vec_ref(fx[0], gbid);
        let tm = xa_air_blk_term(blk);
        let tas = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "br")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        let cn = if (pairp(tas) && al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var"))) {
            xa_air_v_op_arg1(nth(0, tas))
        } else {
            None
        };
        if cn.is_none() {
            None
        } else {
            let ci = xa_air_opt_loop_def(cn, fx);
            if ci.is_none() {
                None
            } else {
                let as_ = xa_air_inst_args(ci);
                let at = xa_air_inst_attrs(ci);
                if (xa_list_len(as_) == 2) {
                    al_or(
                        (if (nth(0, as_) == lim) { xa_air_v_attr_eq_p(at, "k0", "fix") } else { None }),
                        || (if (nth(1, as_) == lim) { xa_air_v_attr_eq_p(at, "k1", "fix") } else { None })
                    )
                } else {
                    None
                }
            }
        }
    }
}

/// Check whether sorted `arms` (`len >= 3`) folds into a 1-branch 64-bit bitmask test:
/// returns `(list lo span mask scale tref need-tag)` or nil.
pub fn xa_air_opt_l_af_bmask_info(arms: Val, dref: Val, scrut: Val, fdef: Val, vt: Val) -> Val {
    if ((xa_list_len(arms) < 3) || arms.is_none()) {
        None
    } else {
        let tref = tail(head(arms));
        if ((tref == dref) || (!(al_truthy(&(xa_air_opt_af_same_tgt_p(tail(arms), tref)))))) {
            None
        } else {
            let kmin = head(head(arms));
            let kmax = xa_air_opt_af_last_key(arms);
            let raw_ok = ((kmax - kmin) < 64);
            let m8_ok = if (!al_truthy(&(raw_ok))) {
                if al_truthy(&(xa_air_opt_af_all_m8_p(arms))) {
                    (al_div((kmax - kmin), 8) < 64)
                } else {
                    None
                }
            } else {
                None
            };
            if ((!al_truthy(&(raw_ok))) && (!al_truthy(&(m8_ok)))) {
                None
            } else {
                let scale = (if al_truthy(&(raw_ok)) { 1 } else { 8 });
                let need_tag = if al_truthy(&(m8_ok)) {
                    (!(al_truthy(&(xa_air_opt_af_scrut_m8_p(scrut, fdef, vt)))))
                } else {
                    None
                };
                let umin = (if al_truthy(&(raw_ok)) { kmin } else { al_div(kmin, 8) });
                let umax = (if al_truthy(&(raw_ok)) { kmax } else { al_div(kmax, 8) });
                let lo = (if ((umin >= 0) && (umax <= 62)) { 0 } else { umin });
                let span = (umax - lo);
                let mask = xa_air_opt_af_build_mask(arms, lo, scale, 0);
                vec![lo, span, mask, scale, tref, need_tag]
            }
        }
    }
}

/// Emit 64-bit bitmask membership test `(d <=u span) && (((mask >> d) & 1) != 0)` with exact `(scrut & 7) == 0` guard
/// folded into `d = (u - lo) | ((scrut & 7) << 6)` when `need-tag` is set: 1-block `l.select` on AArch64/Wasm (`lsr+cmp+csel+tbnz`)
/// and 2-block range-guarded bitmask on x86-64 (skips `shr %cl` on out-of-range bytes and avoids `mov $0` + `cmova`).
pub fn xa_air_opt_l_af_bmask_emit(scrut: Val, bm: Val, dref: Val, src: Val, vt: Val, bi: Val, nbid: Val, two_blk_p: Val) -> Val {
    let lo = nth(0, bm);
    let span = nth(1, bm);
    let mask = nth(2, bm);
    let scale = nth(3, bm);
    let tref = nth(4, bm);
    let need_tag = nth(5, bm);
    let fu = if (scale == 8) {
        xa_air_opt_l_af_fresh("_afm_", 0, vt, HashMap::new())
    } else {
        vec![scrut, 0, HashMap::new()]
    };
    let uv = nth(0, fu);
    let vk1 = nth(1, fu);
    let vu1 = nth(2, fu);
    let iu = if (scale == 8) {
        vec![
            xa_air_mk_inst(
                vec![vec![uv, "i64"]],
                "l.sar",
                vec![vec![sym("var"), scrut], vec![sym("imm-i"), 3]],
                None,
                src,
                None
            )
        ]
    } else {
        None
    };
    let fd = (if (lo == 0) { vec![uv, vk1, vu1] } else { xa_air_opt_l_af_fresh("_afm_", vk1, vt, vu1) });
    let dv0 = nth(0, fd);
    let vk2 = nth(1, fd);
    let vu2 = nth(2, fd);
    let id = if (lo == 0) {
        None
    } else {
        vec![
            xa_air_mk_inst(
                vec![vec![dv0, "i64"]],
                "l.sub",
                vec![vec![sym("var"), uv], vec![sym("imm-i"), lo]],
                None,
                src,
                None
            )
        ]
    };
    let ft1 = if al_truthy(&(need_tag)) {
        xa_air_opt_l_af_fresh("_afm_", vk2, vt, vu2)
    } else {
        vec![None, vk2, vu2]
    };
    let ft2 = if al_truthy(&(need_tag)) {
        xa_air_opt_l_af_fresh("_afm_", nth(1, ft1), vt, nth(2, ft1))
    } else {
        vec![None, nth(1, ft1), nth(2, ft1)]
    };
    let ft3 = if al_truthy(&(need_tag)) {
        xa_air_opt_l_af_fresh("_afm_", nth(1, ft2), vt, nth(2, ft2))
    } else {
        vec![dv0, nth(1, ft2), nth(2, ft2)]
    };
    let dv = nth(0, ft3);
    let itg = if al_truthy(&(need_tag)) {
        vec![
            xa_air_mk_inst(
                vec![vec![nth(0, ft1), "i64"]],
                "l.and",
                vec![vec![sym("var"), scrut], vec![sym("imm-i"), 7]],
                None,
                src,
                None
            ),
            xa_air_mk_inst(
                vec![vec![nth(0, ft2), "i64"]],
                "l.shl",
                vec![vec![sym("var"), nth(0, ft1)], vec![sym("imm-i"), 6]],
                None,
                src,
                None
            ),
            xa_air_mk_inst(
                vec![vec![dv, "i64"]],
                "l.or",
                vec![vec![sym("var"), dv0], vec![sym("var"), nth(0, ft2)]],
                None,
                src,
                None
            )
        ]
    } else {
        None
    };
    let pref = xa_append_fast(iu, xa_append_fast(id, itg));
    let fs = xa_air_opt_l_af_fresh("_afm_", nth(1, ft3), vt, nth(2, ft3));
    let sv = nth(0, fs);
    let fr = xa_air_opt_l_af_fresh("_afm_", nth(1, fs), vt, nth(2, fs));
    let rv = nth(0, fr);
    let fb = xa_air_opt_l_af_fresh("_afm_", nth(1, fr), vt, nth(2, fr));
    let bv = nth(0, fb);
    let fc = xa_air_opt_l_af_fresh("_afm_", nth(1, fb), vt, nth(2, fb));
    let cv = nth(0, fc);
    if al_truthy(&(two_blk_p)) {
        let mb = xa_air_opt_l_af_fresh_blk(0, bi, HashMap::new());
        let mnm = nth(0, mb);
        let is_rg = xa_air_mk_inst(
            vec![vec![rv, "b1"]],
            "l.ule",
            vec![vec![sym("var"), dv], vec![sym("imm-i"), span]],
            None,
            src,
            None
        );
        let rtm = xa_air_mk_term("br", vec![vec![sym("var"), rv], vec![sym("blk-ref"), mnm, None], dref], src, None);
        let is_sh = xa_air_mk_inst(
            vec![vec![sv, "i64"]],
            "l.shr",
            vec![vec![sym("imm-i"), mask], vec![sym("var"), dv]],
            None,
            src,
            None
        );
        let is_bt = xa_air_mk_inst(
            vec![vec![bv, "i64"]],
            "l.and",
            vec![vec![sym("var"), sv], vec![sym("imm-i"), 1]],
            None,
            src,
            None
        );
        let is_ht = xa_air_mk_inst(
            vec![vec![cv, "b1"]],
            "l.ne",
            vec![vec![sym("var"), bv], vec![sym("imm-i"), 0]],
            None,
            src,
            None
        );
        let mtm = xa_air_mk_term("br", vec![vec![sym("var"), cv], tref, dref], src, None);
        let mblk = xa_air_mk_blk(nbid, mnm, None, xa_air_list_to_vec(vec![is_sh, is_bt, is_ht]), mtm, None);
        vec![xa_append_fast(pref, vec![is_rg]), rtm, vec![mblk]]
    } else {
        let fl = xa_air_opt_l_af_fresh("_afm_", nth(1, fc), vt, nth(2, fc));
        let lv = nth(0, fl);
        let is_sh = xa_air_mk_inst(
            vec![vec![sv, "i64"]],
            "l.shr",
            vec![vec![sym("imm-i"), mask], vec![sym("var"), dv]],
            None,
            src,
            None
        );
        let is_rg = xa_air_mk_inst(
            vec![vec![rv, "b1"]],
            "l.ule",
            vec![vec![sym("var"), dv], vec![sym("imm-i"), span]],
            None,
            src,
            None
        );
        let is_sl = xa_air_mk_inst(
            vec![vec![lv, "i64"]],
            "l.select",
            vec![vec![sym("var"), rv], vec![sym("var"), sv], vec![sym("imm-i"), 0]],
            None,
            src,
            None
        );
        let is_bt = xa_air_mk_inst(
            vec![vec![bv, "i64"]],
            "l.and",
            vec![vec![sym("var"), lv], vec![sym("imm-i"), 1]],
            None,
            src,
            None
        );
        let is_ht = xa_air_mk_inst(
            vec![vec![cv, "b1"]],
            "l.ne",
            vec![vec![sym("var"), bv], vec![sym("imm-i"), 0]],
            None,
            src,
            None
        );
        let tm = xa_air_mk_term("br", vec![vec![sym("var"), cv], tref, dref], src, None);
        vec![xa_append_fast(pref, vec![is_sh, is_rg, is_sl, is_bt, is_ht]), tm, None]
    }
}

/// Rewrite header-only `hsub` substitutions on `hiv` (never touching blocks not dominated by `pre-b`).
pub fn xa_air_uiv2_sub_hiv(iv: Vec<Val>, i: i64, n: i64, hsub: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ins = al_vec_ref(iv, i);
        let nargs = xa_air_opt_subst_ops(xa_air_inst_args(ins), hsub, None);
        xa_air_uiv2_sub_hiv(iv, al_wrap((i + 1)), n, hsub, cons(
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
    }
}

/// Scan header `iv[i..n)` for compares against loop-invariant `i64` operands proven tag-0 via `(attr k0/k1 "fix")`
/// (defined outside `hbid` and dominating `pre-b`), hoisting `(l.sar ov 3); (l.shl _ 3)` into `pre-b` for cmp untagging.
pub fn xa_air_uiv2_hoist_inv_cmp(iv: Vec<Val>, i: i64, n: i64, pre_b: i64, hbid: i64, valtbl: Val, idom: Val, shl_by_p: Val, tid: i64, adds: Val, hsub: Val, seen: Val) -> Val {
    if (i >= n) {
        vec![adds, hsub, tid]
    } else {
        let ins = al_vec_ref(iv, i);
        let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
        let as_ = xa_air_inst_args(ins);
        let at = xa_air_inst_attrs(ins);
        let cmp_p = (
            (xa_list_len(as_) == 2) &&
            (
                (op == "l.ge") ||
                ((op == "l.lt") || ((op == "l.gt") || ((op == "l.le") || ((op == "l.eq") || (op == "l.ne")))))
            )
        );
        if (!al_truthy(&(cmp_p))) {
            xa_air_uiv2_hoist_inv_cmp(iv, al_wrap((i + 1)), n, pre_b, hbid, valtbl, idom, shl_by_p, tid, adds, hsub, seen)
        } else {
            let a0 = nth(0, as_);
            let a1 = nth(1, as_);
            let ov = (if (al_eq(xa_air_v_op_tag(a1), sym("var")) &&
                al_truthy(&(xa_air_v_attr_eq_p(at, "k1", "fix"))) &&
                (!shl_by_p.contains_key(xa_air_v_op_arg1(a1)))) { xa_air_v_op_arg1(a1) } else { (if (al_eq(xa_air_v_op_tag(a0), sym("var")) &&
                al_truthy(&(xa_air_v_attr_eq_p(at, "k0", "fix"))) &&
                (!shl_by_p.contains_key(xa_air_v_op_arg1(a0)))) { xa_air_v_op_arg1(a0) } else { None }) });
            if (ov.is_none() || seen.contains_key(ov)) {
                xa_air_uiv2_hoist_inv_cmp(iv, al_wrap((i + 1)), n, pre_b, hbid, valtbl, idom, shl_by_p, tid, adds, hsub, seen)
            } else {
                let oe = xa_air_v_val_entry(ov, valtbl);
                let odef = (if pairp(oe) { nth(3, oe) } else { None });
                let inv = if ((xa_air_v_val_type(ov, valtbl)).to_string() == "i64") {
                    if numberp(odef) {
                        (if (!(odef == hbid)) { xa_air_v_dom_p(odef, pre_b, idom) } else { None })
                    } else {
                        None
                    }
                } else {
                    None
                };
                if (!al_truthy(&(inv))) {
                    xa_air_uiv2_hoist_inv_cmp(iv, al_wrap((i + 1)), n, pre_b, hbid, valtbl, idom, shl_by_p, tid, adds, hsub, seen)
                } else {
                    let f2 = xa_air_opt_fresh_var("uiv2iu_", tid, valtbl);
                    let un = head(f2);
                    let f3 = xa_air_opt_fresh_var("uiv2is_", tail(f2), valtbl);
                    let sn = head(f3);
                    let i2 = xa_air_mk_inst(
                        vec![vec![un, "i64"]],
                        "l.sar",
                        vec![vec![sym("var"), ov], vec![sym("imm-i"), 3]],
                        None,
                        None,
                        None
                    );
                    let i3 = xa_air_mk_inst(
                        vec![vec![sn, "i64"]],
                        "l.shl",
                        vec![vec![sym("var"), un], vec![sym("imm-i"), 3]],
                        None,
                        None,
                        None
                    );
                    xa_air_uiv2_hoist_inv_cmp(iv, al_wrap((i + 1)), n, pre_b, hbid, valtbl, idom, shl_by_p, tail(f3), cons(i3, cons(i2, adds)), map_put(hsub, ov, vec![sym("var"), sn]), map_put(seen, ov, sn))
                }
            }
        }
    }
}

/// Collect all `var` operands in `iv[i..n)` proven tag-0 via `(attr k0 "fix")` or `(attr k1 "fix")` in one O(H) pass.
pub fn xa_air_uiv2_collect_fix_ops(iv: Vec<Val>, i: i64, n: i64, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let ins = al_vec_ref(iv, i);
        let as_ = xa_air_inst_args(ins);
        let at = xa_air_inst_attrs(ins);
        if (!(xa_list_len(as_) == 2)) {
            xa_air_uiv2_collect_fix_ops(iv, al_wrap((i + 1)), n, m)
        } else {
            let a0 = nth(0, as_);
            let a1 = nth(1, as_);
            let m1 = if (al_eq(xa_air_v_op_tag(a0), sym("var")) && al_truthy(&(xa_air_v_attr_eq_p(at, "k0", "fix")))) {
                map_put(m, xa_air_v_op_arg1(a0), true)
            } else {
                m
            };
            let m2 = if (al_eq(xa_air_v_op_tag(a1), sym("var")) && al_truthy(&(xa_air_v_attr_eq_p(at, "k1", "fix")))) {
                map_put(m1, xa_air_v_op_arg1(a1), true)
            } else {
                m1
            };
            xa_air_uiv2_collect_fix_ops(iv, al_wrap((i + 1)), n, m2)
        }
    }
}

/// Count occurrences of each bound variable name in parallel `let` binding list `bnds` in O(N).
// !unique: m: !map, -> !map
pub fn xa_o2_let_bnd_counts(bnds: Val, m: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if bnds.is_none() {
        m
    } else {
        let b0 = head(bnds);
        if (pairp(b0).is_none() || pairp(tail(b0)).is_none() || symbolp(xa_mac_bnd_var(b0)).is_none()) {
            xa_o2_let_bnd_counts(tail(bnds), m)
        } else {
            let bnm = xa_mac_bnd_var(b0).to_string();
            let c = m.get(bnm);
            xa_o2_let_bnd_counts(tail(bnds), map_put(m, bnm, (if c.is_none() { 1 } else { al_wrap((c + 1)) })))
        }
    }
}

/// True when `nm` occurs more than once in `bcnt`, or occurs at all when `nm != self`.
// local
fn xa_o2_let_other_in_bcnt_p(bcnt: Val, self_: Val, nm: Val) -> Val {
    let c = bcnt.get(nm);
    (if (!c.is_none()) { (if (nm == self_) { (c > 1) } else { true }) } else { None })
}

/// True when no watched variable in `ws` (other than `self`) is bound by the enclosing parallel `let` (`bcnt`).
// local
fn xa_o2_let_watched_clean_p(ws: Val, self_: Val, bcnt: Val) -> Val {
    if ws.is_none() {
        true
    } else if al_truthy(&(xa_o2_let_other_in_bcnt_p(bcnt, self_, head(ws)))) {
        None
    } else {
        xa_o2_let_watched_clean_p(tail(ws), self_, bcnt)
    }
}

/// Build forward list of booleans `spure[k]` (true when every binding RHS strictly after `k` is trap-free pure).
// local
fn xa_o2_let_suffix_pure(rbnds: Val, cur_pure: Val, shad: Val, acc: Val) -> Val {
    if rbnds.is_none() {
        acc
    } else {
        let rhs = nth(1, head(rbnds));
        let p1 = (if al_truthy(&(cur_pure)) { xa_o2_trapfree_pure_p(rhs, shad) } else { None });
        xa_o2_let_suffix_pure(tail(rbnds), p1, shad, cons(cur_pure, acc))
    }
}

/// Single-pass O(N) collector building `(avail . cpenv)` for parallel `let` top-down body copy-prop and CSE.
// local
fn xa_o2_let_td_scan(bnds: Val, sffi: Val, cex: Val, bcnt: Val, avail: Val, cpenv: Val, mset: Val, globs: Val, shad: Val, otenv: Val, ctxinfo: Val) -> Val {
    if bnds.is_none() {
        cons(avail, cpenv)
    } else {
        let b = head(bnds);
        let bnm = xa_mac_bnd_var(b).to_string();
        let rhs = nth(1, b);
        let keep = (if pairp(head(b)) { true } else { xa_o2_let_other_in_bcnt_p(bcnt, bnm, bnm) });
        let rnm = (if al_truthy(&(keep)) { None } else { xa_o2_copy_prop_sym_name(rhs) });
        let cp_ok = if keep.is_none() {
            if (xa_o2_uniq_sym_p(rhs, ctxinfo)).is_none() {
                if (xa_sb_has_p(bnm, mset)).is_none() {
                    if al_truthy(&(xa_o2_copy_prop_rhs_p(rhs, bnm, mset, globs, xa_sb_has_p("t", shad), shad))) {
                        (rnm.is_none() || (!(al_truthy(&(xa_o2_let_other_in_bcnt_p(bcnt, bnm, rnm))))))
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
        };
        let cpenv1 = (if al_truthy(&(cp_ok)) { map_put(cpenv, bnm, vec![rhs, 0, rnm, 0]) } else { cpenv });
        let ck = if (al_truthy(&(keep)) || al_truthy(&(cp_ok)) || (cex.len() == 0)) {
            None
        } else {
            xa_o2_cse_flat_key(rhs)
        };
        let watched = if (ck.is_none() ||
                (!cex.contains_key(ck)) ||
                avail.contains_key(ck) ||
                (bnm == "nil") ||
                (bnm == "t") ||
                (!((xa_sb_has_p(bnm, mset)).is_none())) ||
                (!((xa_sb_get(string_downcase(bnm), globs)).is_none()))) {
            None
        } else {
            {
                let opname = head(rhs).to_string();
                let args = tail(rhs);
                let argc = xa_list_len(args);
                if ((opname == bnm) ||
                    (xa_o2_cse_op_ok_p(opname, args, argc, shad, otenv, mset, ctxinfo)).is_none() ||
                    ((!ctxinfo.is_none()) &&
                        (!((xa_sb_get_val(opname, nth(1, ctxinfo))).is_none())) &&
                        (sffi.is_none() || al_truthy(&(head(sffi)))))) {
                    None
                } else {
                    let ai = xa_o2_cse_args_info(args, bnm, otenv, shad, mset, globs, vec![bnm, opname]);
                    if ((!ai.is_none()) && al_truthy(&(xa_o2_let_watched_clean_p(tail(ai), bnm, bcnt)))) {
                        tail(ai)
                    } else {
                        None
                    }
                }
            }
        };
        xa_o2_let_td_scan(tail(bnds), (if sffi.is_none() { None } else { tail(sffi) }), cex, bcnt, if watched.is_none() {
            avail
        } else {
            map_put(avail, ck, vec![bnm, rhs, xa_o2_cse_td_snap(watched, HashMap::new(), None)])
        }, cpenv1, mset, globs, shad, otenv, ctxinfo)
    }
}

/// Explicit-stack symbol collector building an O(1)-lookup `!map` of all existing symbols in scope for batch SRA.
// local
fn xa_o2_sra_used_map_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            xa_o2_sra_used_map_loop(rem, map_put(acc, x.to_string(), true))
        } else if pairp(x) {
            xa_o2_sra_used_map_loop(cons(head(x), cons(tail(x), rem)), acc)
        } else {
            xa_o2_sra_used_map_loop(rem, acc)
        }
    }
}

/// Allocates a fresh `__sra_<ctr>` temporary symbol disjoint from `used` (`!map`), `eshad`, `funs`, and `globs`.
// local
fn xa_o2_sra_fresh_sym_m(ctr: i64, used: Val, eshad: Val, funs: Val, globs: Val) -> Val {
    let nm = concat("__sra_", ctr.to_string());
    if (used.contains_key(nm) ||
        (!((xa_sb_has_p(nm, eshad)).is_none())) ||
        (!((xa_sb_get(nm, funs)).is_none())) ||
        (!((xa_sb_get(nm, globs)).is_none())) ||
        (!((xa_sb_get(string_downcase(nm), globs)).is_none()))) {
        xa_o2_sra_fresh_sym_m(al_wrap((ctr + 1)), used, eshad, funs, globs)
    } else {
        cons(string_to_symbol(nm), cons(al_wrap((ctr + 1)), map_put(used, nm, true)))
    }
}

/// Allocates one `__sra_<n>` binding per element in `elems`, threading `(ctr, used)` monotonically in O(1) amortized.
// local
fn xa_o2_sra_mk_syms_m(elems: Val, ctr: i64, used: Val, eshad: Val, funs: Val, globs: Val, syms_acc: Val, rev_bnds: Val) -> Val {
    if elems.is_none() {
        vec![reverse(syms_acc), rev_bnds, ctr, used]
    } else {
        let fr = xa_o2_sra_fresh_sym_m(ctr, used, eshad, funs, globs);
        let s = head(fr);
        let nctr = head(tail(fr));
        let nused = tail(tail(fr));
        xa_o2_sra_mk_syms_m(tail(elems), nctr, nused, eshad, funs, globs, cons(s, syms_acc), cons(vec![s, head(elems)], rev_bnds))
    }
}

/// Single-pass O(|body|) non-escape validator for all parallel-`let` SRA candidates in `cands` (`vname -> spec`).
// local
fn xa_o2_sra_batch_check(stk: Val, cands: Val) -> Val {
    if (stk.is_none() || (cands.len() == 0)) {
        cands
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let expr = nth(0, it);
        let imm = nth(1, it);
        let op = nth(2, it);
        let in_lam = nth(3, it);
        if symbolp(expr) {
            let nm = expr.to_string();
            xa_o2_sra_batch_check(rem, if (cands.contains_key(nm) && (xa_sb_has_p(nm, imm)).is_none()) {
                map_del(cands, nm)
            } else {
                cands
            })
        } else if pairp(expr).is_none() {
            xa_o2_sra_batch_check(rem, cands)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_o2_sra_batch_check(xa_o2_tf_push_xs(expr, imm, op, in_lam, rem), cands)
            } else {
                let hn = hd.to_string();
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_o2_sra_batch_check(rem, cands)
                } else if (cands.contains_key(hn) && (xa_sb_has_p(hn, imm)).is_none()) {
                    xa_o2_sra_batch_check(xa_o2_tf_push_xs(args, imm, op, in_lam, rem), map_del(cands, hn))
                } else if (hn == "lambda") {
                    if (pairp(args).is_none() || xa_o2_sc_all_syms_p(head(args)).is_none()) {
                        HashMap::new()
                    } else {
                        let nimm = xa_sym_set_add_list(head(args), imm);
                        let nop = xa_sym_set_add_list(head(args), op);
                        xa_o2_sra_batch_check(xa_o2_tf_push_xs(tail(args), nimm, nop, true, rem), cands)
                    }
                } else if (hn == "let") {
                    if (pairp(args).is_none() ||
                        pairp(tail(args)).is_none() ||
                        xa_o2_sc_let_bnds_ok_p(head(args)).is_none()) {
                        HashMap::new()
                    } else {
                        let bnds = head(args);
                        let bnames = xa_cap_let_names(bnds, None);
                        let nimm = xa_sym_set_add_list(bnames, imm);
                        let nop = xa_sym_set_add_list(bnames, op);
                        let s1 = xa_o2_tf_push_xs(tail(args), nimm, nop, in_lam, rem);
                        xa_o2_sra_batch_check(xa_o2_tf_push_xs(xa_o2_collect_rhss(bnds, None), imm, op, in_lam, s1), cands)
                    }
                } else if (hn == "let*") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        HashMap::new()
                    } else {
                        let lr = xa_o2_sra_letstar_chk(head(args), tail(args), imm, op, in_lam, rem);
                        if lr.is_none() {
                            HashMap::new()
                        } else {
                            xa_o2_sra_batch_check(tail(lr), cands)
                        }
                    }
                } else if (hn == "mv-let") {
                    if (pairp(args).is_none() ||
                        pairp(tail(args)).is_none() ||
                        pairp(tail(tail(args))).is_none() ||
                        xa_o2_sc_all_syms_p(head(args)).is_none()) {
                        HashMap::new()
                    } else {
                        let nimm = xa_sym_set_add_list(head(args), imm);
                        let nop = xa_sym_set_add_list(head(args), op);
                        let s1 = xa_o2_tf_push_xs(tail(tail(args)), nimm, nop, in_lam, rem);
                        xa_o2_sra_batch_check(cons(vec![nth(1, args), imm, op, in_lam], s1), cands)
                    }
                } else if (hn == "cond") {
                    xa_o2_sra_batch_check(xa_o2_sra_push_cond_chk(args, imm, op, in_lam, rem), cands)
                } else if (hn == "case") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        HashMap::new()
                    } else {
                        xa_o2_sra_batch_check(cons(vec![head(args), imm, op, in_lam], xa_o2_sra_push_case_chk(tail(args), imm, op, in_lam, rem)), cands)
                    }
                } else if (hn == "__xa_setq") {
                    if (pairp(args).is_none() || symbolp(head(args)).is_none() || pairp(tail(args)).is_none()) {
                        HashMap::new()
                    } else {
                        let sn = head(args).to_string();
                        let c1 = if (cands.contains_key(sn) && (xa_sb_has_p(sn, imm)).is_none()) {
                            map_del(cands, sn)
                        } else {
                            cands
                        };
                        xa_o2_sra_batch_check(xa_o2_tf_push_xs(tail(args), imm, op, in_lam, rem), c1)
                    }
                } else {
                    let argc = xa_list_len(args);
                    let a0 = (if pairp(args) { head(args) } else { None });
                    let a0n = (if symbolp(a0) { a0.to_string() } else { None });
                    let sp = if ((!a0n.is_none()) && in_lam.is_none() && (xa_sb_has_p(a0n, imm)).is_none()) {
                        cands.get(a0n)
                    } else {
                        None
                    };
                    if ((!sp.is_none()) && (hn == "if") && ((argc == 2) || (argc == 3))) {
                        xa_o2_sra_batch_check(xa_o2_tf_push_xs(tail(args), imm, op, in_lam, rem), cands)
                    } else if ((!sp.is_none()) &&
                        (xa_o2_shadowed_p(hn, op)).is_none() &&
                        al_truthy(&(xa_o2_sra_valid_read_p(nth(0, sp), nth(1, sp), nth(2, sp), nth(2, sp), hn, args, argc)))) {
                        xa_o2_sra_batch_check(rem, cands)
                    } else {
                        xa_o2_sra_batch_check(xa_o2_tf_push_xs(args, imm, op, in_lam, rem), cands)
                    }
                }
            }
        }
    }
}

/// Explicit-stack list driver for single-pass batch SRA rewriting across `sra-env` (`vname -> (kind minidx nlen syms)`).
// local
fn xa_o2_sra_batch_rw_list(xs: Val, imm: Val, op: Val, kstk: Val, sra_env: Val) -> Val {
    if xs.is_none() {
        xa_o2_sra_batch_rw_cont(None, kstk, sra_env)
    } else {
        xa_o2_sra_batch_rw_eval(head(xs), imm, op, cons(vec![0, None, tail(xs), imm, op], kstk), sra_env)
    }
}

/// Explicit-stack batch SRA rewriter processing `case` clause bodies.
// local
fn xa_o2_sra_batch_rw_clauses(cls: Val, imm: Val, op: Val, kstk: Val, sra_env: Val) -> Val {
    if cls.is_none() {
        xa_o2_sra_batch_rw_cont(None, kstk, sra_env)
    } else {
        let cl0 = head(cls);
        xa_o2_sra_batch_rw_list(tail(cl0), imm, op, cons(vec![4, None, tail(cls), head(cl0), imm, op], kstk), sra_env)
    }
}

/// Explicit-stack batch SRA rewriter threading shadow sets across `let*` bindings and body.
// local
fn xa_o2_sra_batch_rw_letstar(bnds: Val, body: Val, imm: Val, op: Val, kstk: Val, sra_env: Val) -> Val {
    if bnds.is_none() {
        xa_o2_sra_batch_rw_list(body, imm, op, cons(vec![1, vec![sym("let*"), None]], kstk), sra_env)
    } else {
        let b0 = head(bnds);
        xa_o2_sra_batch_rw_eval(nth(1, b0), imm, op, cons(vec![2, sym("let*"), None, tail(bnds), body, head(b0), imm, op, true], kstk), sra_env)
    }
}

/// Single-pass O(|body|) batch SRA AST rewriter replacing field reads and `(if v ...)` tests for all `sra-env` vars.
// local
fn xa_o2_sra_batch_rw_eval(expr: Val, imm: Val, op: Val, kstk: Val, sra_env: Val) -> Val {
    if pairp(expr).is_none() {
        xa_o2_sra_batch_rw_cont(expr, kstk, sra_env)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd).is_none() {
            xa_o2_sra_batch_rw_list(expr, imm, op, kstk, sra_env)
        } else {
            let hn = hd.to_string();
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_o2_sra_batch_rw_cont(expr, kstk, sra_env)
            } else {
                let argc = xa_list_len(args);
                let a0 = (if pairp(args) { head(args) } else { None });
                let a0n = (if symbolp(a0) { a0.to_string() } else { None });
                let ent = (if ((!a0n.is_none()) && (xa_sb_has_p(a0n, imm)).is_none()) { sra_env.get(a0n) } else { None });
                if ((!ent.is_none()) &&
                    (xa_o2_shadowed_p(hn, op)).is_none() &&
                    al_truthy(&(xa_o2_sra_valid_read_p(nth(0, ent), nth(1, ent), nth(2, ent), nth(2, ent), hn, args, argc)))) {
                    xa_o2_sra_batch_rw_cont(xa_o2_sra_repl_val(hn, args, nth(0, ent), nth(2, ent), nth(3, ent)), kstk, sra_env)
                } else if ((!ent.is_none()) && (hn == "if") && ((argc == 2) || (argc == 3))) {
                    xa_o2_sra_batch_rw_list(tail(args), imm, op, cons(vec![1, vec![sym("if"), vec![sym("quote"), true]]], kstk), sra_env)
                } else if (hn == "let") {
                    let bnds = head(args);
                    if bnds.is_none() {
                        xa_o2_sra_batch_rw_list(tail(args), imm, op, cons(vec![1, vec![hd, None]], kstk), sra_env)
                    } else {
                        let b0 = head(bnds);
                        xa_o2_sra_batch_rw_eval(nth(1, b0), imm, op, cons(vec![2, hd, None, tail(bnds), tail(args), head(b0), imm, op, None], kstk), sra_env)
                    }
                } else if (hn == "let*") {
                    xa_o2_sra_batch_rw_letstar(head(args), tail(args), imm, op, kstk, sra_env)
                } else if (hn == "cond") {
                    if args.is_none() {
                        xa_o2_sra_batch_rw_cont(vec![hd], kstk, sra_env)
                    } else {
                        xa_o2_sra_batch_rw_list(head(args), imm, op, cons(vec![3, None, tail(args), imm, op], cons(vec![1, vec![hd]], kstk)), sra_env)
                    }
                } else if (hn == "case") {
                    xa_o2_sra_batch_rw_eval(head(args), imm, op, cons(vec![5, hd, tail(args), imm, op], kstk), sra_env)
                } else if (hn == "mv-let") {
                    let vars = head(args);
                    let nimm = xa_sym_set_add_list(vars, imm);
                    let nop = xa_sym_set_add_list(vars, op);
                    xa_o2_sra_batch_rw_eval(nth(1, args), imm, op, cons(vec![8, vars, tail(tail(args)), nimm, nop], kstk), sra_env)
                } else if (hn == "lambda") {
                    let nimm = xa_sym_set_add_list(head(args), imm);
                    let nop = xa_sym_set_add_list(head(args), op);
                    xa_o2_sra_batch_rw_list(tail(args), nimm, nop, cons(vec![1, vec![hd, head(args)]], kstk), sra_env)
                } else if (hn == "__xa_setq") {
                    xa_o2_sra_batch_rw_list(tail(args), imm, op, cons(vec![1, vec![hd, head(args)]], kstk), sra_env)
                } else {
                    xa_o2_sra_batch_rw_list(args, imm, op, cons(vec![1, vec![hd]], kstk), sra_env)
                }
            }
        }
    }
}

/// Continuation handler for `xa-o2-sra-batch-rw-eval` rebuilding rewritten forms after batch scalar replacement.
// local
fn xa_o2_sra_batch_rw_cont(val: Val, kstk: Val, sra_env: Val) -> Val {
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
                xa_o2_sra_batch_rw_cont(reverse(ndone), rem, sra_env)
            } else {
                xa_o2_sra_batch_rw_eval(head(todo), nth(3, fr), nth(4, fr), cons(vec![0, ndone, tail(todo), nth(3, fr), nth(4, fr)], rem), sra_env)
            }
        } else if (fk == 1) {
            xa_o2_sra_batch_rw_cont(xa_append_fast(nth(1, fr), val), rem, sra_env)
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
                let bnames = xa_cap_let_names(rbnds, None);
                let fimm = (if al_truthy(&(isstar)) { nimm } else { xa_sym_set_add_list(bnames, cimm) });
                let fop = (if al_truthy(&(isstar)) { nop } else { xa_sym_set_add_list(bnames, cop) });
                xa_o2_sra_batch_rw_list(body, fimm, fop, cons(vec![1, vec![hd, rbnds]], rem), sra_env)
            } else {
                let bn = head(btodo);
                xa_o2_sra_batch_rw_eval(nth(1, bn), nimm, nop, cons(vec![2, hd, ndone, tail(btodo), body, head(bn), nimm, nop, isstar], rem), sra_env)
            }
        } else if (fk == 3) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_o2_sra_batch_rw_cont(reverse(ndone), rem, sra_env)
            } else {
                xa_o2_sra_batch_rw_list(head(todo), nth(3, fr), nth(4, fr), cons(vec![3, ndone, tail(todo), nth(3, fr), nth(4, fr)], rem), sra_env)
            }
        } else if (fk == 4) {
            let ndone = cons(cons(nth(3, fr), val), nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_o2_sra_batch_rw_cont(reverse(ndone), rem, sra_env)
            } else {
                let nxt = head(todo);
                xa_o2_sra_batch_rw_list(tail(nxt), nth(4, fr), nth(5, fr), cons(vec![4, ndone, tail(todo), head(nxt), nth(4, fr), nth(5, fr)], rem), sra_env)
            }
        } else if (fk == 5) {
            xa_o2_sra_batch_rw_clauses(nth(2, fr), nth(3, fr), nth(4, fr), cons(vec![1, vec![nth(1, fr), val]], rem), sra_env)
        } else {
            xa_o2_sra_batch_rw_list(nth(2, fr), nth(3, fr), nth(4, fr), cons(vec![1, vec![sym("mv-let"), nth(1, fr), val]], rem), sra_env)
        }
    }
}

/// Single-pass O(N) pre-filter: drops unused trap-free pure/copy-prop bindings BEFORE SRA and collects SRA candidates.
// local
fn xa_o2_let_filter_cands(bnds: Val, bcnt: Val, fvs: Val, mset: Val, globs: Val, shad: Val, otenv: Val, osf: Val, ctxinfo: Val, kept: Val, live_cands: Val, dead_sra: Val) -> Val {
    if bnds.is_none() {
        vec![reverse(kept), live_cands, dead_sra]
    } else {
        let b = head(bnds);
        let vname = xa_mac_bnd_var(b).to_string();
        let rhs = nth(1, b);
        let keep = (if pairp(head(b)) { true } else { xa_o2_let_other_in_bcnt_p(bcnt, vname, vname) });
        let used_p = fvs.contains_key(vname);
        let mut_p = (!((xa_sb_has_p(vname, mset)).is_none()));
        let rnm = if (al_truthy(&(keep)) || al_truthy(&(used_p)) || al_truthy(&(mut_p))) {
            None
        } else {
            xa_o2_copy_prop_sym_name(rhs)
        };
        let dead_pure = if keep.is_none() {
            if (!al_truthy(&(used_p))) {
                if (!al_truthy(&(mut_p))) {
                    al_or(
                        if (xa_o2_uniq_sym_p(rhs, ctxinfo)).is_none() {
                            if al_truthy(&(xa_o2_copy_prop_rhs_p(rhs, vname, mset, globs, xa_sb_has_p("t", shad), shad))) {
                                (rnm.is_none() || (!(al_truthy(&(xa_o2_let_other_in_bcnt_p(bcnt, vname, rnm))))))
                            } else {
                                None
                            }
                        } else {
                            None
                        },
                        || xa_o2_tf_pure_in_p(rhs, shad, otenv, osf, mset, ctxinfo)
                    )
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        if al_truthy(&(dead_pure)) {
            xa_o2_let_filter_cands(tail(bnds), bcnt, fvs, mset, globs, shad, otenv, osf, ctxinfo, kept, live_cands, dead_sra)
        } else {
            let sp = if (al_truthy(&(keep)) || al_truthy(&(mut_p))) {
                None
            } else {
                xa_o2_sra_rhs_spec(rhs, shad, otenv, mset, ctxinfo)
            };
            if sp.is_none() {
                xa_o2_let_filter_cands(tail(bnds), bcnt, fvs, mset, globs, shad, otenv, osf, ctxinfo, cons(b, kept), live_cands, dead_sra)
            } else if al_truthy(&(used_p)) {
                xa_o2_let_filter_cands(tail(bnds), bcnt, fvs, mset, globs, shad, otenv, osf, ctxinfo, cons(b, kept), map_put(live_cands, vname, sp), dead_sra)
            } else {
                xa_o2_let_filter_cands(tail(bnds), bcnt, fvs, mset, globs, shad, otenv, osf, ctxinfo, cons(b, kept), live_cands, map_put(dead_sra, vname, sp))
            }
        }
    }
}

/// Single-pass O(N) binder expansion replacing approved SRA candidates with monotonically fresh `__sra_*` bindings.
// local
fn xa_o2_let_expand_sra(bnds: Val, ok_live: Val, dead_sra: Val, ctr: i64, used: Val, bshad: Val, funs: Val, globs: Val, sra_env: Val, kept: Val) -> Val {
    if bnds.is_none() {
        cons(reverse(kept), sra_env)
    } else {
        let b = head(bnds);
        let vname = xa_mac_bnd_var(b).to_string();
        let lsp = ok_live.get(vname);
        let dsp = (if lsp.is_none() { dead_sra.get(vname) } else { None });
        let sp = (if (!lsp.is_none()) { lsp } else { dsp });
        if sp.is_none() {
            xa_o2_let_expand_sra(tail(bnds), ok_live, dead_sra, ctr, used, bshad, funs, globs, sra_env, cons(b, kept))
        } else {
            let mk = xa_o2_sra_mk_syms_m(nth(3, sp), ctr, used, bshad, funs, globs, None, None);
            let syms = nth(0, mk);
            let rev_bnds = nth(1, mk);
            let nctr = nth(2, mk);
            let nused = nth(3, mk);
            let env1 = if lsp.is_none() {
                sra_env
            } else {
                map_put(sra_env, vname, vec![nth(0, sp), nth(1, sp), nth(2, sp), syms])
            };
            xa_o2_let_expand_sra(tail(bnds), ok_live, dead_sra, nctr, nused, bshad, funs, globs, env1, xa_append_fast(rev_bnds, kept))
        }
    }
}

/// O(N + |body|) pre-DCE + batched parallel-`let` SRA driver reusing one occupied-name `!map` and monotonic counter.
// local
fn xa_o2_let_pre_dce_sra(bnds: Val, bcnt: Val, fvs: Val, mset: Val, globs: Val, shad: Val, bshad: Val, otenv: Val, osf: Val, ctxinfo: Val, body: Val) -> Val {
    let fl = xa_o2_let_filter_cands(bnds, bcnt, fvs, mset, globs, shad, otenv, osf, ctxinfo, None, HashMap::new(), HashMap::new());
    let kbnds = nth(0, fl);
    let live_cands = nth(1, fl);
    let dead_sra = nth(2, fl);
    if ((live_cands.len() == 0) && (dead_sra.len() == 0)) {
        vec![kbnds, body, None]
    } else {
        let ok_live = if (live_cands.len() == 0) {
            HashMap::new()
        } else {
            xa_o2_sra_batch_check(xa_o2_tf_push_xs(body, None, bshad, None, None), live_cands)
        };
        if ((ok_live.len() == 0) && (dead_sra.len() == 0)) {
            vec![kbnds, body, None]
        } else {
            let used = xa_o2_sra_used_map_loop(vec![body, bnds], HashMap::new());
            let funs = (if ctxinfo.is_none() { None } else { nth(1, ctxinfo) });
            let ex = xa_o2_let_expand_sra(kbnds, ok_live, dead_sra, 0, used, bshad, funs, globs, HashMap::new(), None);
            let nbnds = head(ex);
            let sra_env = tail(ex);
            let nbody = if (sra_env.len() == 0) {
                body
            } else {
                xa_o2_sra_batch_rw_list(body, None, bshad, None, sra_env)
            };
            vec![nbnds, nbody, true]
        }
    }
}

/// O(N) binding-level simplification loop for large parallel `let` blocks using pre-DCE, incremental `fvs`/`cex`/`bcnt`/`spure`,
/// and a constant budget `fb-rem` on per-binding body-scanning fallbacks (slice-sinking, fallback copy-prop, fallback CSE).
// local
fn xa_o2_simplify_let_fast_loop(bnds: Val, allb: Val, idx: i64, spure: Val, body: Val, bcnt: Val, fvs: Val, cex: Val, fb_rem: i64, mset: Val, globs: Val, shad: Val, bshad: Val, otenv: Val, osf: Val, ctxinfo: Val, kept: Val) -> Val {
    if bnds.is_none() {
        let rk = reverse(kept);
        if rk.is_none() {
            xa_mac_mk_progn(body)
        } else {
            cons(sym("let"), cons(rk, body))
        }
    } else {
        let b = head(bnds);
        let vname = xa_mac_bnd_var(b).to_string();
        let rhs = nth(1, b);
        let keep = (if pairp(head(b)) { true } else { xa_o2_let_other_in_bcnt_p(bcnt, vname, vname) });
        let used_p = fvs.contains_key(vname);
        let rnm = (if al_truthy(&(keep)) { None } else { xa_o2_copy_prop_sym_name(rhs) });
        let cp_ok = if keep.is_none() {
            if (xa_o2_uniq_sym_p(rhs, ctxinfo)).is_none() {
                if (xa_sb_has_p(vname, mset)).is_none() {
                    if al_truthy(&(xa_o2_copy_prop_rhs_p(rhs, vname, mset, globs, xa_sb_has_p("t", shad), shad))) {
                        (rnm.is_none() || (!(al_truthy(&(xa_o2_let_other_in_bcnt_p(bcnt, vname, rnm))))))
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
        };
        if (al_truthy(&(cp_ok)) && (!al_truthy(&(used_p)))) {
            xa_o2_simplify_let_fast_loop(tail(bnds), allb, al_wrap((idx + 1)), tail(spure), body, bcnt, fvs, cex, fb_rem, mset, globs, shad, bshad, otenv, osf, ctxinfo, kept)
        } else if (keep.is_none() &&
            (!al_truthy(&(used_p))) &&
            (xa_sb_has_p(vname, mset)).is_none() &&
            al_truthy(&(xa_o2_tf_pure_in_p(rhs, shad, otenv, osf, mset, ctxinfo)))) {
            xa_o2_simplify_let_fast_loop(tail(bnds), allb, al_wrap((idx + 1)), tail(spure), body, bcnt, fvs, cex, fb_rem, mset, globs, shad, bshad, otenv, osf, ctxinfo, kept)
        } else {
            let sl = if ((fb_rem > 0) && keep.is_none() && al_truthy(&(head(spure)))) {
                xa_o2_slice_call_p(rhs)
            } else {
                None
            };
            let try_sl = (
                (!sl.is_none()) &&
                (
                    (!(al_truthy(&(xa_o2_let_other_in_bcnt_p(bcnt, vname, xa_o2_imm_name(nth(0, sl))))))) &&
                    (
                        (!(al_truthy(&(xa_o2_let_other_in_bcnt_p(bcnt, vname, xa_o2_imm_name(nth(1, sl))))))) &&
                        (!(al_truthy(&(xa_o2_let_other_in_bcnt_p(bcnt, vname, xa_o2_imm_name(nth(2, sl)))))))
                    )
                )
            );
            let rw = if al_truthy(&(try_sl)) {
                xa_o2_try_sink_slice(vname, rhs, body, mset, globs, shad, bshad)
            } else {
                None
            };
            let fb1 = (if al_truthy(&(try_sl)) { al_wrap((fb_rem - 1)) } else { fb_rem });
            let try_cp = if rw.is_none() {
                (if (fb1 > 0) { (if al_truthy(&(cp_ok)) { used_p } else { None }) } else { None })
            } else {
                None
            };
            let cp = if al_truthy(&(try_cp)) {
                xa_o2_try_copy_prop_let(vname, rhs, allb, idx, body, mset, globs, xa_sb_has_p("t", shad), shad)
            } else {
                None
            };
            let fb2 = (if al_truthy(&(try_cp)) { al_wrap((fb1 - 1)) } else { fb1 });
            let ck = if ((!rw.is_none()) || (!cp.is_none()) || al_truthy(&(cp_ok)) || al_truthy(&(keep)) || (fb2 <= 0)) {
                None
            } else {
                xa_o2_cse_flat_key(rhs)
            };
            let try_cse = ((!ck.is_none()) && cex.contains_key(ck));
            let cse = if al_truthy(&(try_cse)) {
                xa_o2_try_cse_in(vname, rhs, body, allb, idx, None, shad, otenv, mset, globs, ctxinfo)
            } else {
                None
            };
            let fb3 = (if al_truthy(&(try_cse)) { al_wrap((fb2 - 1)) } else { fb2 });
            if ((!rw.is_none()) || (!cp.is_none()) || (!cse.is_none())) {
                let nb = (if (!rw.is_none()) { rw } else { (if (!cp.is_none()) { tail(cp) } else { cse }) });
                let nk = (if (!cse.is_none()) { cons(b, kept) } else { kept });
                xa_o2_simplify_let_fast_loop(tail(bnds), allb, al_wrap((idx + 1)), tail(spure), nb, bcnt, xa_o2_fv_add(xa_push_exprs_with(None, None, nb), HashMap::new()), xa_o2_cex_scan(nb, HashMap::new(), HashMap::new(), None), fb3, mset, globs, shad, bshad, otenv, osf, ctxinfo, nk)
            } else {
                xa_o2_simplify_let_fast_loop(tail(bnds), allb, al_wrap((idx + 1)), tail(spure), body, bcnt, fvs, cex, fb3, mset, globs, shad, bshad, otenv, osf, ctxinfo, cons(b, kept))
            }
        }
    }
}

/// Single-pass O(N + |body|) top-down parallel-`let` copy-prop/CSE step returning `(body' fvs' cex' bcnt rbnds)`.
// local
fn xa_o2_let_td_pass(bnds: Val, body: Val, mset: Val, globs: Val, shad: Val, otenv: Val, ctxinfo: Val) -> Val {
    let bcnt = xa_o2_let_bnd_counts(bnds, HashMap::new());
    let rbnds = reverse(bnds);
    let cex0 = xa_o2_cex_scan(body, HashMap::new(), HashMap::new(), None);
    let funs = (if ctxinfo.is_none() { None } else { nth(1, ctxinfo) });
    let sffi = if ((cex0.len() > 0) && (!funs.is_none())) {
        xa_o2_letstar_suffix_ffi(rbnds, xa_o2_cse_scope_has_ffi_p(body, funs, ctxinfo), funs, ctxinfo, None)
    } else {
        None
    };
    let td = xa_o2_let_td_scan(bnds, sffi, cex0, bcnt, HashMap::new(), HashMap::new(), mset, globs, shad, otenv, ctxinfo);
    let avail = head(td);
    let cpenv = tail(td);
    let body1 = if ((avail.len() == 0) && (cpenv.len() == 0)) {
        body
    } else {
        xa_o2_cse_td_list(body, avail, cpenv, HashMap::new(), None)
    };
    let fvs1 = xa_o2_fv_add(xa_push_exprs_with(None, None, body1), HashMap::new());
    let cex1 = if al_eq(body1, body) {
        cex0
    } else {
        xa_o2_cex_scan(body1, HashMap::new(), HashMap::new(), None)
    };
    vec![body1, fvs1, cex1, bcnt, rbnds]
}

/// Fast O(N) `-O2` optimizer for large parallel `let` blocks (`>= 5` bindings): runs single-pass top-down copy-prop/CSE,
/// pre-DCE + batched O(N + |body|) SRA with one shared occupied-name set, post-SRA top-down copy-prop, and bounded fallback.
pub fn xa_o2_simplify_let_fast(bnds: Val, body: Val, mset: Val, globs: Val, shad: Val, bshad: Val, otenv: Val, osf: Val, ctxinfo: Val) -> Val {
    let p1 = xa_o2_let_td_pass(bnds, body, mset, globs, shad, otenv, ctxinfo);
    let body1 = nth(0, p1);
    let fvs1 = nth(1, p1);
    let cex1 = nth(2, p1);
    let bcnt1 = nth(3, p1);
    let sr = xa_o2_let_pre_dce_sra(bnds, bcnt1, fvs1, mset, globs, shad, bshad, otenv, osf, ctxinfo, body1);
    let bnds2 = nth(0, sr);
    let body2 = nth(1, sr);
    let sra_fired = nth(2, sr);
    if bnds2.is_none() {
        xa_mac_mk_progn(body2)
    } else {
        let p2 = if al_truthy(&(sra_fired)) {
            xa_o2_let_td_pass(bnds2, body2, mset, globs, shad, otenv, ctxinfo)
        } else {
            vec![body2, fvs1, cex1, bcnt1, reverse(bnds2)]
        };
        let spure = xa_o2_let_suffix_pure(nth(4, p2), true, shad, None);
        xa_o2_simplify_let_fast_loop(bnds2, bnds2, 0, spure, nth(0, p2), nth(3, p2), nth(1, p2), nth(2, p2), 16, mset, globs, shad, bshad, otenv, osf, ctxinfo, None)
    }
}

