// [Alien pure view (rust) | 487 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Pushes `case` clause bodies onto the lexical-aware variable-use stack while skipping datum keys.
pub fn xa_euv_push_case(cls: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        xa_euv_push_case(tail(cls), xa_rev_prepend(tail(cl), stk))
    }
}

/// Checks whether a variable name appears in a binder symbol list (`mv-let`/`lambda`) so shadowing stops search.
pub fn xa_euv_sym_in_list_p(syms: Val, vname: Val) -> Val {
    if syms.is_none() {
        None
    } else if (head(syms).to_string() == vname) {
        true
    } else {
        xa_euv_sym_in_list_p(tail(syms), vname)
    }
}

/// Checks whether a `let` binding list shadows `vname` in its body.
pub fn xa_euv_bnds_has_p(bnds: Val, vname: Val) -> Val {
    if bnds.is_none() {
        None
    } else {
        let b = head(bnds);
        if (pairp(b) && (xa_mac_bnd_var(b).to_string() == vname)) {
            true
        } else {
            xa_euv_bnds_has_p(tail(bnds), vname)
        }
    }
}

/// Queues `let*` initializer RHSs and body onto the variable-use stack, stopping once a binding shadows `vname`.
pub fn xa_euv_push_letstar(bnds: Val, body: Val, stk: Val, vname: Val) -> Val {
    if bnds.is_none() {
        xa_rev_prepend(body, stk)
    } else {
        let b = head(bnds);
        let s1 = cons(nth(1, b), stk);
        if (pairp(b) && (xa_mac_bnd_var(b).to_string() == vname)) {
            s1
        } else {
            xa_euv_push_letstar(tail(bnds), body, s1, vname)
        }
    }
}

/// Lexical-scope-aware explicit-stack scan testing whether `vname` occurs free in any queued expression.
pub fn xa_euv_loop(stk: Val, vname: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let expr = head(stk);
        let rem = tail(stk);
        if symbolp(expr) {
            if (expr.to_string() == vname) {
                true
            } else {
                xa_euv_loop(rem, vname)
            }
        } else if pairp(expr).is_none() {
            xa_euv_loop(rem, vname)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_euv_loop(xa_rev_prepend(expr, rem), vname)
            } else {
                let hn = hd.to_string();
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_euv_loop(rem, vname)
                } else if (hn == "let") {
                    let bnds = head(args);
                    let s1 = xa_push_mc_rhss(bnds, rem);
                    if al_truthy(&(xa_euv_bnds_has_p(bnds, vname))) {
                        xa_euv_loop(s1, vname)
                    } else {
                        xa_euv_loop(xa_rev_prepend(tail(args), s1), vname)
                    }
                } else if (hn == "let*") {
                    xa_euv_loop(xa_euv_push_letstar(head(args), tail(args), rem, vname), vname)
                } else if (hn == "mv-let") {
                    let s1 = cons(nth(1, args), rem);
                    if al_truthy(&(xa_euv_sym_in_list_p(head(args), vname))) {
                        xa_euv_loop(s1, vname)
                    } else {
                        xa_euv_loop(xa_rev_prepend(tail(tail(args)), s1), vname)
                    }
                } else if (hn == "lambda") {
                    if al_truthy(&(xa_euv_sym_in_list_p(head(args), vname))) {
                        xa_euv_loop(rem, vname)
                    } else {
                        xa_euv_loop(xa_rev_prepend(tail(args), rem), vname)
                    }
                } else if (hn == "case") {
                    xa_euv_loop(cons(head(args), xa_euv_push_case(tail(args), rem)), vname)
                } else if (hn == "cond") {
                    xa_euv_loop(xa_leaf_cond_push(args, rem), vname)
                } else if (hn == "__xa_setq") {
                    if (head(args).to_string() == vname) {
                        true
                    } else {
                        xa_euv_loop(cons(nth(1, args), rem), vname)
                    }
                } else if (hn == "__xa_uniq") {
                    xa_euv_loop((if pairp(tail(args)) { cons(nth(1, args), rem) } else { rem }), vname)
                } else if ((hn == "if") ||
                    (hn == "and") ||
                    (hn == "or") ||
                    (hn == "progn") ||
                    (hn == "__xa_while") ||
                    (hn == "catch-return") ||
                    (hn == "return-val") ||
                    (hn == "values") ||
                    (hn == "with-arena")) {
                    xa_euv_loop(xa_rev_prepend(args, rem), vname)
                } else if (hn == vname) {
                    true
                } else {
                    xa_euv_loop(xa_rev_prepend(args, rem), vname)
                }
            }
        }
    }
}

/// Entry point testing whether `vname` is referenced free anywhere in an expression list (respecting shadowing).
pub fn xa_exprs_use_var_p(exprs: Val, vname: Val) -> Val {
    xa_euv_loop(exprs, vname)
}

/// Queues `let*` initializers with incrementally extended shadowing sets during parameter-use counting.
pub fn xa_o2_ord_push_letstar(bnds: Val, shad: Val, stk: Val) -> Val {
    if bnds.is_none() {
        cons(shad, stk)
    } else {
        let b = head(bnds);
        let s1 = cons(cons(nth(1, b), shad), stk);
        let nshad = (if pairp(b) { xa_avl_put(xa_mac_bnd_var(b).to_string(), true, shad) } else { shad });
        xa_o2_ord_push_letstar(tail(bnds), nshad, s1)
    }
}

/// Extracts the ordered list of initializer RHS expressions from a `let` binding list.
pub fn xa_o2_collect_rhss(bnds: Val, acc: Val) -> Val {
    if bnds.is_none() {
        reverse(acc)
    } else {
        xa_o2_collect_rhss(tail(bnds), cons(nth(1, head(bnds)), acc))
    }
}

/// Control-flow and dynamic-call heads (`lambda`, `__xa_setq`, `__xa_while`, `with-arena`, `catch-return`,
/// `funcall`) barred from `-O2` inlining.
pub fn xa_o2_inline_banned_head_p(hname: Val) -> Val {
    if ((hname == "lambda") ||
        (hname == "__xa_setq") ||
        (hname == "__xa_while") ||
        (hname == "with-arena")) {
        true
    } else {
        ((hname == "catch-return") || ((hname == "return-val") || (hname == "funcall")))
    }
}

/// Bounded explicit-stack analyzer counting AST nodes (<=95), self-calls, and user calls for `-O2` inline heuristics.
pub fn xa_o2_inline_ast_loop(stk: Val, fname: Val, funs: Val, nodes: Val, selfcnt: Val, ucnt: Val) -> Val {
    if (nodes > 95) {
        None
    } else if stk.is_none() {
        vec![nodes, selfcnt, ucnt]
    } else {
        let expr = head(stk);
        let rem = tail(stk);
        let nn = (nodes + 1);
        if (nn > 95) {
            None
        } else if symbolp(expr) {
            if (expr.to_string() == fname) {
                None
            } else {
                xa_o2_inline_ast_loop(rem, fname, funs, nn, selfcnt, ucnt)
            }
        } else if pairp(expr).is_none() {
            xa_o2_inline_ast_loop(rem, fname, funs, nn, selfcnt, ucnt)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_o2_inline_ast_loop(xa_rev_prepend(expr, rem), fname, funs, nn, selfcnt, ucnt)
            } else {
                let hname = hd.to_string();
                if (hname == fname) {
                    xa_o2_inline_ast_loop(xa_rev_prepend(args, rem), fname, funs, nn, (selfcnt + 1), ucnt)
                } else if (hname == "__xa_vec_lit") {
                    None
                } else if (hname == "quote") {
                    if al_truthy(&(xa_inline_compound_quote_p(args))) {
                        None
                    } else {
                        xa_o2_inline_ast_loop(rem, fname, funs, nn, selfcnt, ucnt)
                    }
                } else if al_truthy(&(xa_o2_inline_banned_head_p(hname))) {
                    None
                } else if ((hname == "let") || (hname == "let*")) {
                    let s1 = xa_push_mc_rhss(head(args), rem);
                    xa_o2_inline_ast_loop(xa_rev_prepend(tail(args), s1), fname, funs, nn, selfcnt, ucnt)
                } else if (hname == "case") {
                    xa_o2_inline_ast_loop(cons(head(args), xa_ref_scan_push_case(tail(args), rem)), fname, funs, nn, selfcnt, ucnt)
                } else if (hname == "mv-let") {
                    xa_o2_inline_ast_loop(xa_rev_prepend(tail(args), rem), fname, funs, nn, selfcnt, ucnt)
                } else if (hname == "cond") {
                    xa_o2_inline_ast_loop(xa_leaf_cond_push(args, rem), fname, funs, nn, selfcnt, ucnt)
                } else {
                    let nuc = (if (xa_sb_get(hname, funs)).is_none() { ucnt } else { (ucnt + 1) });
                    xa_o2_inline_ast_loop(xa_rev_prepend(args, rem), fname, funs, nn, selfcnt, nuc)
                }
            }
        }
    }
}

/// Increments a function's external (non-self) call-site count in the `-O2` inline cost table.
pub fn xa_o2_cc_inc(nm: Val, cnts: Val) -> Val {
    let hit = xa_sb_get_val(nm, cnts);
    xa_sb_put(nm, (if hit.is_none() { 1 } else { (hit + 1) }), cnts)
}

/// Reads a function's tallied external call-site count (defaulting to 0).
pub fn xa_o2_cc_get(nm: Val, cnts: Val) -> Val {
    let hit = xa_sb_get_val(nm, cnts);
    if hit.is_none() {
        0
    } else {
        hit
    }
}

/// Explicit-stack call-site counter tallying non-self direct calls to every user function for `-O2` inline budgeting.
pub fn xa_o2_cc_scan(stk: Val, curfn: Val, funs: Val, cnts: Val) -> Val {
    if stk.is_none() {
        cnts
    } else {
        let expr = head(stk);
        let rem = tail(stk);
        if pairp(expr).is_none() {
            xa_o2_cc_scan(rem, curfn, funs, cnts)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_o2_cc_scan(xa_rev_prepend(expr, rem), curfn, funs, cnts)
            } else {
                let hn = hd.to_string();
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_o2_cc_scan(rem, curfn, funs, cnts)
                } else if ((hn == "let") || (hn == "let*")) {
                    let s1 = xa_push_mc_rhss(head(args), rem);
                    xa_o2_cc_scan(xa_rev_prepend(tail(args), s1), curfn, funs, cnts)
                } else if (hn == "case") {
                    xa_o2_cc_scan(cons(head(args), xa_ref_scan_push_case(tail(args), rem)), curfn, funs, cnts)
                } else if (hn == "mv-let") {
                    xa_o2_cc_scan(xa_rev_prepend(tail(args), rem), curfn, funs, cnts)
                } else if (hn == "cond") {
                    xa_o2_cc_scan(xa_leaf_cond_push(args, rem), curfn, funs, cnts)
                } else if (hn == "lambda") {
                    xa_o2_cc_scan(xa_rev_prepend(tail(args), rem), curfn, funs, cnts)
                } else {
                    let ncnts = if ((!(hn == curfn)) && al_truthy(&(xa_sb_has_p(hn, funs)))) {
                        xa_o2_cc_inc(hn, cnts)
                    } else {
                        cnts
                    };
                    xa_o2_cc_scan(xa_rev_prepend(args, rem), curfn, funs, ncnts)
                }
            }
        }
    }
}

/// Aggregates external call-site counts across all functions in the module.
pub fn xa_o2_cc_defuns(names: Val, funs: Val, cnts: Val) -> Val {
    if names.is_none() {
        cnts
    } else {
        let fn_ = head(names);
        let frec = xa_sb_get_val(fn_, funs);
        let ncnts = xa_o2_cc_scan(nth(3, frec), fn_, funs, cnts);
        xa_o2_cc_defuns(tail(names), funs, ncnts)
    }
}

/// Predicate checking whether an AST node is a symbol matching `vname`.
pub fn xa_o2_is_var_p(expr: Val, vname: Val) -> Val {
    (symbolp(expr) && (expr.to_string() == vname))
}

/// Recognizes a 3-argument `(slice s i j)` call and returns its argument list for slice deforestation analysis.
pub fn xa_o2_slice_call_p(expr: Val) -> Val {
    if pairp(expr).is_none() {
        None
    } else {
        let hd = head(expr);
        if (symbolp(hd) && (hd.to_string() == "slice") && (xa_list_len(tail(expr)) == 3)) {
            tail(expr)
        } else {
            None
        }
    }
}

/// Verifies a slice operand is a number or an unmutated, non-global lexical variable safe to sink across code.
pub fn xa_o2_simple_imm_p(x: Val, slname: Val, mset: Val, globs: Val, lex: Val) -> Val {
    if numberp(x) {
        true
    } else if symbolp(x) {
        let nm = x.to_string();
        if ((nm == slname) || (nm == "t") || (nm == "nil")) {
            None
        } else {
            (
                (xa_sb_has_p(nm, lex)).is_none().is_none() &&
                ((xa_sb_has_p(nm, mset)).is_none() && (xa_sb_has_p(string_downcase(nm), globs)).is_none())
            )
        }
    } else {
        None
    }
}

/// Extracts the string name of a symbol operand (or nil for numeric immediates) for shadowing checks.
pub fn xa_o2_imm_name(x: Val) -> Val {
    if symbolp(x) {
        x.to_string()
    } else {
        None
    }
}

/// Tests whether any of the slice's base string or index variables `(sn in jn)` has been shadowed in `shad`.
pub fn xa_o2_any_shad_p(shad: Val, sn: Val, in_: Val, jn: Val) -> Val {
    if (al_truthy(&(sn)) && (!(xa_sb_has_p(sn, shad)).is_none())) {
        true
    } else if (al_truthy(&(in_)) && (!(xa_sb_has_p(in_, shad)).is_none())) {
        true
    } else {
        (if al_truthy(&(jn)) { (!(xa_sb_has_p(jn, shad)).is_none()) } else { None })
    }
}

/// Adds one newly bound variable name to both the immediate-shadow and op-shadow sets of slice escape analysis.
pub fn xa_o2_sc_add_one(nm: Val, shads: Val) -> Val {
    cons(xa_avl_put(nm, true, head(shads)), xa_avl_put(nm, true, tail(shads)))
}

/// Adds a list of bound variable symbols to both shadow sets of slice escape analysis.
pub fn xa_o2_sc_add_list(syms: Val, shads: Val) -> Val {
    cons(xa_sym_set_add_list(syms, head(shads)), xa_sym_set_add_list(syms, tail(shads)))
}

/// Verifies all elements of a binder list are bare symbols before slice escape traversal.
pub fn xa_o2_sc_all_syms_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if symbolp(head(xs)) {
        xa_o2_sc_all_syms_p(tail(xs))
    } else {
        None
    }
}

/// Verifies every `let` binding pair is well-formed with a symbol binder during slice escape analysis.
pub fn xa_o2_sc_let_bnds_ok_p(bnds: Val) -> Val {
    if bnds.is_none() {
        true
    } else {
        let b = head(bnds);
        if (pairp(b) && pairp(tail(b)) && symbolp(xa_mac_bnd_var(b))) {
            xa_o2_sc_let_bnds_ok_p(tail(bnds))
        } else {
            None
        }
    }
}

/// Sequentially combines two `(escape-count . must-check-mode)` results, rejecting if escaping uses exceed 1.
pub fn xa_o2_sc_seq_comb(r1: Val, r2: Val) -> Val {
    if (r1.is_none() || r2.is_none()) {
        None
    } else {
        let cnt = (head(r1) + head(r2));
        if (cnt > 1) {
            None
        } else {
            let m1 = tail(r1);
            cons(cnt, (if (m1 == 2) { 2 } else { (if (m1 == 1) { tail(r2) } else { 0 }) }))
        }
    }
}

/// Branch-joins two slice escape results taking max escape count and min must-check guarantee (`0`=may-skip,
/// `1`=not-checked, `2`=must-check).
pub fn xa_o2_sc_br_comb(r1: Val, r2: Val) -> Val {
    if (r1.is_none() || r2.is_none()) {
        None
    } else {
        let c1 = head(r1);
        let c2 = head(r2);
        let m1 = tail(r1);
        let m2 = tail(r2);
        cons((if (c1 > c2) { c1 } else { c2 }), (if (m1 < m2) { m1 } else { m2 }))
    }
}

/// Evaluates a sequence of subexpressions in slice escape analysis, downgrading must-check mode on non-trap-free calls.
pub fn xa_o2_sc_seq(xs: Val, acc: Val, shads: Val, in_lam: Val, is_call: Val, is_tf: Val, kstk: Val, slname: Val, sn: Val, in_: Val, jn: Val) -> Val {
    if xs.is_none() {
        let res = if al_truthy(&(is_call)) {
            cons(
                head(acc),
                (if (tail(acc) == 2) { 2 } else { (if ((tail(acc) == 1) && al_truthy(&(is_tf))) { 1 } else { 0 }) })
            )
        } else {
            acc
        };
        xa_o2_sc_cont(res, kstk, slname, sn, in_, jn)
    } else {
        xa_o2_sc_eval(head(xs), shads, in_lam, cons(vec![0, acc, tail(xs), shads, in_lam, is_call, is_tf], kstk), slname, sn, in_, jn)
    }
}

/// Slice escape analysis dispatcher for `cond`, tracking default-clause presence to preserve must-check soundness.
pub fn xa_o2_sc_cond(cls: Val, shads: Val, in_lam: Val, kstk: Val, slname: Val, sn: Val, in_: Val, jn: Val) -> Val {
    if cls.is_none() {
        xa_o2_sc_cont(cons(0, 1), kstk, slname, sn, in_, jn)
    } else {
        let cl0 = head(cls);
        if pairp(cl0).is_none() {
            None
        } else {
            let isdef = if tail(cls).is_none() {
                xa_cond_is_default_p(head(cl0), xa_avl_get("t", tail(shads)))
            } else {
                None
            };
            xa_o2_sc_eval(head(cl0), shads, in_lam, cons(vec![7, tail(cl0), tail(cls), isdef, shads, in_lam], kstk), slname, sn, in_, jn)
        }
    }
}

/// Joins slice escape results across `case` arms, combining with `(0 . 1)` when no default arm guarantees coverage.
pub fn xa_o2_sc_case_cls(cls: Val, acc: Val, hasdef: Val, shads: Val, in_lam: Val, kstk: Val, slname: Val, sn: Val, in_: Val, jn: Val) -> Val {
    if cls.is_none() {
        let res = (if acc.is_none() { cons(0, 1) } else { (if al_truthy(&(hasdef)) { acc } else { xa_o2_sc_br_comb(acc, cons(0, 1)) }) });
        xa_o2_sc_cont(res, kstk, slname, sn, in_, jn)
    } else {
        let cl0 = head(cls);
        if (pairp(cl0).is_none() || pairp(tail(cl0)).is_none()) {
            None
        } else {
            let nd = (if al_truthy(&(hasdef)) { hasdef } else { xa_case_is_def_head_p(head(cl0)) });
            xa_o2_sc_seq(tail(cl0), cons(0, 1), shads, in_lam, None, None, cons(vec![10, acc, tail(cls), nd, shads, in_lam], kstk), slname, sn, in_, jn)
        }
    }
}

/// Threads sequential binding shadowing and escape counts across `let*` bindings and body during slice analysis.
pub fn xa_o2_sc_letstar(acc: Val, bnds: Val, body: Val, shads: Val, in_lam: Val, kstk: Val, slname: Val, sn: Val, in_: Val, jn: Val) -> Val {
    if bnds.is_none() {
        xa_o2_sc_seq(body, cons(0, 1), shads, in_lam, None, None, cons(vec![4, acc], kstk), slname, sn, in_, jn)
    } else {
        let b0 = head(bnds);
        if (pairp(b0).is_none() || pairp(tail(b0)).is_none() || symbolp(xa_mac_bnd_var(b0)).is_none()) {
            None
        } else {
            let nshads = xa_o2_sc_add_one(xa_mac_bnd_var(b0).to_string(), shads);
            xa_o2_sc_eval(nth(1, b0), shads, in_lam, cons(vec![11, acc, tail(bnds), body, nshads, in_lam], kstk), slname, sn, in_, jn)
        }
    }
}

/// Recognizes deforestable slice consumers (`slice-to-symbol`, `slice-to-string`, `sym`, `str`,
/// `map-get`/`get` key, `slice-eq`).
pub fn xa_o2_sc_consumer_p(hn: Val, args: Val, slname: Val, imm_shad: Val, op_shad: Val) -> Val {
    if ((!(xa_o2_shadowed_p(hn, op_shad)).is_none()) || (!(xa_sb_has_p(slname, imm_shad)).is_none())) {
        None
    } else {
        let argc = xa_list_len(args);
        if ((argc == 1) &&
            ((hn == "slice-to-symbol") || (hn == "slice-to-string") || (hn == "sym") || (hn == "str"))) {
            xa_o2_is_var_p(head(args), slname)
        } else if ((argc == 2) && ((hn == "map-get") || (hn == "get"))) {
            xa_o2_is_var_p(nth(1, args), slname)
        } else if ((argc == 2) && (hn == "slice-eq")) {
            al_or(xa_o2_is_var_p(head(args), slname), || xa_o2_is_var_p(nth(1, args), slname))
        } else {
            None
        }
    }
}

/// Analyzes a deforestable slice consumer, ensuring `sn`/`in`/`jn` are unshadowed and marking guaranteed
/// bounds-check (`mode=2`).
pub fn xa_o2_sc_consumer(hn: Val, args: Val, shads: Val, in_lam: Val, kstk: Val, slname: Val, sn: Val, in_: Val, jn: Val) -> Val {
    let imm_shad = head(shads);
    if (al_truthy(&(in_lam)) || al_truthy(&(xa_o2_any_shad_p(imm_shad, sn, in_, jn)))) {
        None
    } else if ((hn == "slice-to-symbol") || (hn == "slice-to-string") || (hn == "sym") || (hn == "str")) {
        xa_o2_sc_cont(cons(0, 2), kstk, slname, sn, in_, jn)
    } else if ((hn == "map-get") || (hn == "get")) {
        xa_o2_sc_eval(head(args), shads, in_lam, cons(vec![12], kstk), slname, sn, in_, jn)
    } else if al_truthy(&(xa_o2_is_var_p(head(args), slname))) {
        xa_o2_sc_eval(nth(1, args), shads, in_lam, cons(vec![12], kstk), slname, sn, in_, jn)
    } else {
        xa_o2_sc_eval(head(args), shads, in_lam, cons(vec![12], kstk), slname, sn, in_, jn)
    }
}

/// Explicit-stack slice escape analyzer determining whether a `(slice s i j)` binding can be deforested or
/// sunk to <=1 escaping use.
pub fn xa_o2_sc_eval(expr: Val, shads: Val, in_lam: Val, kstk: Val, slname: Val, sn: Val, in_: Val, jn: Val) -> Val {
    let imm_shad = head(shads);
    let op_shad = tail(shads);
    if symbolp(expr) {
        if ((expr.to_string() == slname) && (xa_sb_has_p(slname, imm_shad)).is_none()) {
            if (al_truthy(&(in_lam)) ||
                al_truthy(&(xa_o2_any_shad_p(imm_shad, sn, in_, jn))) ||
                (!(xa_o2_shadowed_p("slice", op_shad)).is_none())) {
                None
            } else {
                xa_o2_sc_cont(cons(1, 2), kstk, slname, sn, in_, jn)
            }
        } else {
            xa_o2_sc_cont(cons(0, 1), kstk, slname, sn, in_, jn)
        }
    } else if pairp(expr).is_none() {
        xa_o2_sc_cont(cons(0, 1), kstk, slname, sn, in_, jn)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd).is_none() {
            xa_o2_sc_seq(expr, cons(0, 1), shads, in_lam, true, None, kstk, slname, sn, in_, jn)
        } else {
            let hn = hd.to_string();
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_o2_sc_cont(cons(0, 1), kstk, slname, sn, in_, jn)
            } else if ((hn == slname) && (xa_sb_has_p(slname, imm_shad)).is_none()) {
                None
            } else if al_truthy(&(xa_o2_sc_consumer_p(hn, args, slname, imm_shad, op_shad))) {
                xa_o2_sc_consumer(hn, args, shads, in_lam, kstk, slname, sn, in_, jn)
            } else {
                xa_o2_sc_form(hn, args, shads, in_lam, kstk, slname, sn, in_, jn)
            }
        }
    }
}

/// Special-form dispatcher for `-O2` slice escape analysis across branches, `let*`, `mv-let`, `lambda`, and calls.
pub fn xa_o2_sc_form(hn: Val, args: Val, shads: Val, in_lam: Val, kstk: Val, slname: Val, sn: Val, in_: Val, jn: Val) -> Val {
    let imm_shad = head(shads);
    let op_shad = tail(shads);
    if (hn == "if") {
        let argc = xa_list_len(args);
        if (argc == 2) {
            xa_o2_sc_eval(head(args), shads, in_lam, cons(vec![1, nth(1, args), None, None, shads, in_lam], kstk), slname, sn, in_, jn)
        } else if (argc == 3) {
            xa_o2_sc_eval(head(args), shads, in_lam, cons(vec![1, nth(1, args), nth(2, args), true, shads, in_lam], kstk), slname, sn, in_, jn)
        } else {
            None
        }
    } else if (hn == "progn") {
        xa_o2_sc_seq(args, cons(0, 1), shads, in_lam, None, None, kstk, slname, sn, in_, jn)
    } else if ((hn == "and") || (hn == "or")) {
        if args.is_none() {
            xa_o2_sc_cont(cons(0, 1), kstk, slname, sn, in_, jn)
        } else if tail(args).is_none() {
            xa_o2_sc_eval(head(args), shads, in_lam, kstk, slname, sn, in_, jn)
        } else {
            xa_o2_sc_eval(head(args), shads, in_lam, cons(vec![6, cons(string_to_symbol(hn), tail(args)), shads, in_lam], kstk), slname, sn, in_, jn)
        }
    } else if (hn == "cond") {
        xa_o2_sc_cond(args, shads, in_lam, kstk, slname, sn, in_, jn)
    } else if (hn == "case") {
        if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
            None
        } else {
            xa_o2_sc_eval(head(args), shads, in_lam, cons(vec![9, tail(args), shads, in_lam], kstk), slname, sn, in_, jn)
        }
    } else if (hn == "let") {
        if (pairp(args).is_none() ||
            pairp(tail(args)).is_none() ||
            xa_o2_sc_let_bnds_ok_p(head(args)).is_none()) {
            None
        } else {
            let bnds = head(args);
            let nshads = xa_o2_sc_add_list(xa_o2_let_bnd_names(bnds, None), shads);
            xa_o2_sc_seq(xa_o2_collect_rhss(bnds, None), cons(0, 1), shads, in_lam, None, None, cons(vec![5, tail(args), nshads, in_lam], kstk), slname, sn, in_, jn)
        }
    } else if (hn == "let*") {
        if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
            None
        } else {
            xa_o2_sc_letstar(cons(0, 1), head(args), tail(args), shads, in_lam, kstk, slname, sn, in_, jn)
        }
    } else if (hn == "mv-let") {
        if (pairp(args).is_none() ||
            pairp(tail(args)).is_none() ||
            pairp(tail(tail(args))).is_none() ||
            xa_o2_sc_all_syms_p(head(args)).is_none()) {
            None
        } else {
            let nshads = xa_o2_sc_add_list(head(args), shads);
            xa_o2_sc_eval(nth(1, args), shads, in_lam, cons(vec![5, tail(tail(args)), nshads, in_lam], kstk), slname, sn, in_, jn)
        }
    } else if (hn == "lambda") {
        if (pairp(args).is_none() || xa_o2_sc_all_syms_p(head(args)).is_none()) {
            None
        } else {
            let nshads = xa_o2_sc_add_list(head(args), shads);
            xa_o2_sc_seq(tail(args), cons(0, 1), nshads, true, None, None, cons(vec![13], kstk), slname, sn, in_, jn)
        }
    } else if ((hn == "__xa_while") || (hn == "with-arena")) {
        None
    } else if (hn == "__xa_uniq") {
        if pairp(tail(args)) {
            xa_o2_sc_eval(nth(1, args), shads, in_lam, kstk, slname, sn, in_, jn)
        } else {
            None
        }
    } else if ((hn == "catch-return") || (hn == "return-val")) {
        if pairp(args).is_none() {
            None
        } else {
            xa_o2_sc_seq(tail(args), cons(0, 1), shads, true, None, None, cons(vec![14], kstk), slname, sn, in_, jn)
        }
    } else if (hn == "__xa_setq") {
        if (pairp(args).is_none() || symbolp(head(args)).is_none() || pairp(tail(args)).is_none()) {
            None
        } else if ((head(args).to_string() == slname) && (xa_sb_has_p(slname, imm_shad)).is_none()) {
            None
        } else {
            xa_o2_sc_seq(tail(args), cons(0, 1), shads, in_lam, true, None, kstk, slname, sn, in_, jn)
        }
    } else if (hn == "values") {
        xa_o2_sc_seq(args, cons(0, 1), shads, in_lam, true, true, kstk, slname, sn, in_, jn)
    } else {
        let istf = if (xa_o2_shadowed_p(hn, op_shad)).is_none() {
            xa_o2_trapfree_op_p(hn, xa_list_len(args))
        } else {
            None
        };
        xa_o2_sc_seq(args, cons(0, 1), shads, in_lam, true, istf, kstk, slname, sn, in_, jn)
    }
}

/// Continuation machine for `xa-o2-sc-eval` combining sequential and branch `(escape-count . must-check)` summaries.
pub fn xa_o2_sc_cont(val: Val, kstk: Val, slname: Val, sn: Val, in_: Val, jn: Val) -> Val {
    if val.is_none() {
        None
    } else if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let nacc = xa_o2_sc_seq_comb(nth(1, fr), val);
            if nacc.is_none() {
                None
            } else {
                let todo = nth(2, fr);
                if todo.is_none() {
                    let res = if al_truthy(&(nth(5, fr))) {
                        cons(
                            head(nacc),
                            (if (tail(nacc) == 2) { 2 } else { (if ((tail(nacc) == 1) && al_truthy(&(nth(6, fr)))) { 1 } else { 0 }) })
                        )
                    } else {
                        nacc
                    };
                    xa_o2_sc_cont(res, rem, slname, sn, in_, jn)
                } else {
                    xa_o2_sc_eval(head(todo), nth(3, fr), nth(4, fr), cons(vec![0, nacc, tail(todo), nth(3, fr), nth(4, fr), nth(5, fr), nth(6, fr)], rem), slname, sn, in_, jn)
                }
            }
        } else if (kind == 1) {
            if (nth(3, fr)).is_none() {
                xa_o2_sc_eval(nth(1, fr), nth(4, fr), nth(5, fr), cons(vec![15, val], rem), slname, sn, in_, jn)
            } else {
                xa_o2_sc_eval(nth(1, fr), nth(4, fr), nth(5, fr), cons(vec![2, val, nth(2, fr), nth(4, fr), nth(5, fr)], rem), slname, sn, in_, jn)
            }
        } else if (kind == 2) {
            xa_o2_sc_eval(nth(2, fr), nth(3, fr), nth(4, fr), cons(vec![3, nth(1, fr), val], rem), slname, sn, in_, jn)
        } else if (kind == 3) {
            xa_o2_sc_cont(xa_o2_sc_seq_comb(nth(1, fr), xa_o2_sc_br_comb(nth(2, fr), val)), rem, slname, sn, in_, jn)
        } else if (kind == 4) {
            xa_o2_sc_cont(xa_o2_sc_seq_comb(nth(1, fr), val), rem, slname, sn, in_, jn)
        } else if (kind == 5) {
            xa_o2_sc_seq(nth(1, fr), cons(0, 1), nth(2, fr), nth(3, fr), None, None, cons(vec![4, val], rem), slname, sn, in_, jn)
        } else if (kind == 6) {
            xa_o2_sc_eval(nth(1, fr), nth(2, fr), nth(3, fr), cons(vec![15, val], rem), slname, sn, in_, jn)
        } else if (kind == 7) {
            if al_truthy(&(nth(3, fr))) {
                xa_o2_sc_seq(nth(1, fr), cons(0, 1), nth(4, fr), nth(5, fr), None, None, cons(vec![4, val], rem), slname, sn, in_, jn)
            } else {
                xa_o2_sc_seq(nth(1, fr), cons(0, 1), nth(4, fr), nth(5, fr), None, None, cons(vec![8, val, nth(2, fr), nth(4, fr), nth(5, fr)], rem), slname, sn, in_, jn)
            }
        } else if (kind == 8) {
            xa_o2_sc_cond(nth(2, fr), nth(3, fr), nth(4, fr), cons(vec![3, nth(1, fr), val], rem), slname, sn, in_, jn)
        } else if (kind == 9) {
            xa_o2_sc_case_cls(nth(1, fr), None, None, nth(2, fr), nth(3, fr), cons(vec![4, val], rem), slname, sn, in_, jn)
        } else if (kind == 10) {
            let nacc = (if (nth(1, fr)).is_none() { val } else { xa_o2_sc_br_comb(nth(1, fr), val) });
            if nacc.is_none() {
                None
            } else {
                xa_o2_sc_case_cls(nth(2, fr), nacc, nth(3, fr), nth(4, fr), nth(5, fr), rem, slname, sn, in_, jn)
            }
        } else if (kind == 11) {
            let nacc = xa_o2_sc_seq_comb(nth(1, fr), val);
            if nacc.is_none() {
                None
            } else {
                xa_o2_sc_letstar(nacc, nth(2, fr), nth(3, fr), nth(4, fr), nth(5, fr), rem, slname, sn, in_, jn)
            }
        } else if (kind == 12) {
            xa_o2_sc_cont(xa_o2_sc_seq_comb(val, cons(0, 2)), rem, slname, sn, in_, jn)
        } else if (kind == 13) {
            xa_o2_sc_cont(cons(head(val), 1), rem, slname, sn, in_, jn)
        } else if (kind == 14) {
            xa_o2_sc_cont(cons(head(val), 0), rem, slname, sn, in_, jn)
        } else {
            xa_o2_sc_cont(xa_o2_sc_seq_comb(nth(1, fr), xa_o2_sc_br_comb(val, cons(0, 1))), rem, slname, sn, in_, jn)
        }
    }
}

/// Explicit-stack list rewriter used during `-O2` slice deforestation and slice sinking.
pub fn xa_o2_srw_list(xs: Val, shads: Val, kstk: Val, slname: Val, s: Val, i: Val, j: Val) -> Val {
    if xs.is_none() {
        xa_o2_srw_cont(None, kstk, slname, s, i, j)
    } else {
        xa_o2_srw_eval(head(xs), shads, cons(vec![0, None, tail(xs), shads], kstk), slname, s, i, j)
    }
}

/// Explicit-stack rewriter substituting slice consumers across `case` clause bodies.
pub fn xa_o2_srw_clauses(cls: Val, shads: Val, kstk: Val, slname: Val, s: Val, i: Val, j: Val) -> Val {
    if cls.is_none() {
        xa_o2_srw_cont(None, kstk, slname, s, i, j)
    } else {
        let cl0 = head(cls);
        xa_o2_srw_list(tail(cl0), shads, cons(vec![4, None, tail(cls), head(cl0), shads], kstk), slname, s, i, j)
    }
}

/// Explicit-stack slice rewriter for `let*` threading sequential shadowing across bindings and body.
pub fn xa_o2_srw_letstar(bnds: Val, body: Val, shads: Val, kstk: Val, slname: Val, s: Val, i: Val, j: Val) -> Val {
    if bnds.is_none() {
        xa_o2_srw_list(body, shads, cons(vec![1, vec![sym("let*"), None]], kstk), slname, s, i, j)
    } else {
        let b0 = head(bnds);
        xa_o2_srw_eval(nth(1, b0), shads, cons(vec![2, sym("let*"), None, tail(bnds), body, head(b0), shads, true], kstk), slname, s, i, j)
    }
}

/// Explicit-stack `-O2` slice rewriter replacing escaping refs with `(slice s i j)` and consumers with
/// zero-alloc range ops.
pub fn xa_o2_srw_eval(expr: Val, shads: Val, kstk: Val, slname: Val, s: Val, i: Val, j: Val) -> Val {
    let imm_shad = head(shads);
    let op_shad = tail(shads);
    if symbolp(expr) {
        if ((expr.to_string() == slname) && (xa_sb_has_p(slname, imm_shad)).is_none()) {
            xa_o2_srw_cont(vec![sym("slice"), s, i, j], kstk, slname, s, i, j)
        } else {
            xa_o2_srw_cont(expr, kstk, slname, s, i, j)
        }
    } else if pairp(expr).is_none() {
        xa_o2_srw_cont(expr, kstk, slname, s, i, j)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd).is_none() {
            xa_o2_srw_list(expr, shads, kstk, slname, s, i, j)
        } else {
            let hn = hd.to_string();
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_o2_srw_cont(expr, kstk, slname, s, i, j)
            } else if al_truthy(&(xa_o2_sc_consumer_p(hn, args, slname, imm_shad, op_shad))) {
                xa_o2_srw_consumer(hn, args, shads, kstk, slname, s, i, j)
            } else {
                xa_o2_srw_form(hd, hn, args, shads, kstk, slname, s, i, j)
            }
        }
    }
}

/// Rewrites a deforestable slice consumer into `__xa_str_range_to_sym`, `__xa_str_range_to_str`,
/// `__xa_map_get_str_range`, or `__xa_str_range_eq`.
pub fn xa_o2_srw_consumer(hn: Val, args: Val, shads: Val, kstk: Val, slname: Val, s: Val, i: Val, j: Val) -> Val {
    if ((hn == "slice-to-symbol") || (hn == "sym")) {
        xa_o2_srw_cont(vec![sym("__xa_str_range_to_sym"), s, i, j], kstk, slname, s, i, j)
    } else if ((hn == "slice-to-string") || (hn == "str")) {
        xa_o2_srw_cont(vec![sym("__xa_str_range_to_str"), s, i, j], kstk, slname, s, i, j)
    } else if ((hn == "map-get") || (hn == "get")) {
        xa_o2_srw_eval(head(args), shads, cons(vec![6, s, i, j], kstk), slname, s, i, j)
    } else if al_truthy(&(xa_o2_is_var_p(head(args), slname))) {
        xa_o2_srw_eval(nth(1, args), shads, cons(vec![7, s, i, j], kstk), slname, s, i, j)
    } else {
        xa_o2_srw_eval(head(args), shads, cons(vec![7, s, i, j], kstk), slname, s, i, j)
    }
}

/// Special-form dispatcher for `-O2` slice sinking/deforestation preserving lexical shadowing across `let*`,
/// `mv-let`, and `lambda`.
pub fn xa_o2_srw_form(hd: Val, hn: Val, args: Val, shads: Val, kstk: Val, slname: Val, s: Val, i: Val, j: Val) -> Val {
    if (hn == "let") {
        let bnds = head(args);
        if bnds.is_none() {
            xa_o2_srw_list(tail(args), shads, cons(vec![1, vec![hd, None]], kstk), slname, s, i, j)
        } else {
            let b0 = head(bnds);
            xa_o2_srw_eval(nth(1, b0), shads, cons(vec![2, hd, None, tail(bnds), tail(args), head(b0), shads, None], kstk), slname, s, i, j)
        }
    } else if (hn == "let*") {
        xa_o2_srw_letstar(head(args), tail(args), shads, kstk, slname, s, i, j)
    } else if (hn == "cond") {
        if args.is_none() {
            xa_o2_srw_cont(vec![hd], kstk, slname, s, i, j)
        } else {
            xa_o2_srw_list(head(args), shads, cons(vec![3, None, tail(args), shads], cons(vec![1, vec![hd]], kstk)), slname, s, i, j)
        }
    } else if (hn == "case") {
        xa_o2_srw_eval(head(args), shads, cons(vec![5, hd, tail(args), shads], kstk), slname, s, i, j)
    } else if (hn == "mv-let") {
        let vars = head(args);
        let nshads = xa_o2_sc_add_list(vars, shads);
        xa_o2_srw_eval(nth(1, args), shads, cons(vec![8, vars, tail(tail(args)), nshads], kstk), slname, s, i, j)
    } else if (hn == "lambda") {
        let nshads = xa_o2_sc_add_list(head(args), shads);
        xa_o2_srw_list(tail(args), nshads, cons(vec![1, vec![hd, head(args)]], kstk), slname, s, i, j)
    } else if ((hn == "__xa_setq") || (hn == "__xa_uniq")) {
        xa_o2_srw_list(tail(args), shads, cons(vec![1, vec![hd, head(args)]], kstk), slname, s, i, j)
    } else {
        xa_o2_srw_list(args, shads, cons(vec![1, vec![hd]], kstk), slname, s, i, j)
    }
}

/// Continuation handler for `xa-o2-srw-eval` rebuilding rewritten forms and range-specialized
/// `map-get`/`slice-eq` calls.
pub fn xa_o2_srw_cont(val: Val, kstk: Val, slname: Val, s: Val, i: Val, j: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_o2_srw_cont(reverse(ndone), rem, slname, s, i, j)
            } else {
                xa_o2_srw_eval(head(todo), nth(3, fr), cons(vec![0, ndone, tail(todo), nth(3, fr)], rem), slname, s, i, j)
            }
        } else if (kind == 1) {
            xa_o2_srw_cont(xa_append_fast(nth(1, fr), val), rem, slname, s, i, j)
        } else if (kind == 2) {
            let hd = nth(1, fr);
            let vsym = nth(5, fr);
            let ndone = cons(vec![vsym, val], nth(2, fr));
            let btodo = nth(3, fr);
            let body = nth(4, fr);
            let cshads = nth(6, fr);
            let isstar = nth(7, fr);
            let bname = (xa_mac_bnd_var(vec![vsym, None])).to_string();
            let nshads = (if al_truthy(&(isstar)) { xa_o2_sc_add_one(bname, cshads) } else { cshads });
            if btodo.is_none() {
                let rbnds = reverse(ndone);
                let fshads = if al_truthy(&(isstar)) {
                    nshads
                } else {
                    xa_o2_sc_add_list(xa_o2_let_bnd_names(rbnds, None), cshads)
                };
                xa_o2_srw_list(body, fshads, cons(vec![1, vec![hd, rbnds]], rem), slname, s, i, j)
            } else {
                let bn = head(btodo);
                xa_o2_srw_eval(nth(1, bn), nshads, cons(vec![2, hd, ndone, tail(btodo), body, head(bn), nshads, isstar], rem), slname, s, i, j)
            }
        } else if (kind == 3) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_o2_srw_cont(reverse(ndone), rem, slname, s, i, j)
            } else {
                xa_o2_srw_list(head(todo), nth(3, fr), cons(vec![3, ndone, tail(todo), nth(3, fr)], rem), slname, s, i, j)
            }
        } else if (kind == 4) {
            let ncl = cons(nth(3, fr), val);
            let ndone = cons(ncl, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_o2_srw_cont(reverse(ndone), rem, slname, s, i, j)
            } else {
                let nxt = head(todo);
                xa_o2_srw_list(tail(nxt), nth(4, fr), cons(vec![4, ndone, tail(todo), head(nxt), nth(4, fr)], rem), slname, s, i, j)
            }
        } else if (kind == 5) {
            xa_o2_srw_clauses(nth(2, fr), nth(3, fr), cons(vec![1, vec![nth(1, fr), val]], rem), slname, s, i, j)
        } else if (kind == 6) {
            xa_o2_srw_cont(vec![sym("__xa_map_get_str_range"), val, nth(1, fr), nth(2, fr), nth(3, fr)], rem, slname, s, i, j)
        } else if (kind == 7) {
            xa_o2_srw_cont(vec![sym("__xa_str_range_eq"), nth(1, fr), nth(2, fr), nth(3, fr), val], rem, slname, s, i, j)
        } else {
            xa_o2_srw_list(nth(2, fr), nth(3, fr), cons(vec![1, vec![sym("mv-let"), nth(1, fr), val]], rem), slname, s, i, j)
        }
    }
}

/// Tests whether an AST expression is statically falsy (`nil` or `'nil`).
pub fn xa_o2_is_false_lit_p(x: Val) -> Val {
    if x.is_none() {
        true
    } else {
        (pairp(x) && (symbolp(head(x)) && ((head(x).to_string() == "quote") && (nth(1, x)).is_none())))
    }
}

/// Recognizes syntactically pure atomic expressions (literals, symbols, `quote`, and `__xa_vec_lit`).
pub fn xa_o2_pure_atom_p(e: Val) -> Val {
    (
        e.is_none() ||
        (
            numberp(e) ||
            (
                stringp(e) ||
                (
                    symbolp(e) ||
                    (
                        pairp(e) &&
                        (
                            symbolp(head(e)) &&
                            ((head(e).to_string() == "quote") || (head(e).to_string() == "__xa_vec_lit"))
                        )
                    )
                )
            )
        )
    )
}

/// Verifies an atomic expression is pure and (if a symbol) lexically bound or `t`, avoiding unbound-variable traps.
pub fn xa_o2_pure_atom_lex_p(e: Val, lex: Val) -> Val {
    if symbolp(e) {
        let nm = e.to_string();
        ((nm == "t") || (!(xa_sb_has_p(nm, lex)).is_none()))
    } else {
        xa_o2_pure_atom_p(e)
    }
}

/// Checks that every element in an argument list satisfies `xa-o2-pure-atom-lex-p`.
pub fn xa_o2_all_pure_lex_p(xs: Val, lex: Val) -> Val {
    if xs.is_none() {
        true
    } else if al_truthy(&(xa_o2_pure_atom_lex_p(head(xs), lex))) {
        xa_o2_all_pure_lex_p(tail(xs), lex)
    } else {
        None
    }
}

/// Tests whether an AST literal is an integer fitting in Alien's 61-bit tagged fixnum range.
pub fn xa_o2_fixnum_lit_p(x: Val) -> Val {
    (if numberp(x) { xa_fixnum_fits(x) } else { None })
}

/// Extracts the inner operand of an unshadowed 1-arg `(not x)` or `(null x)` call for `if` branch inversion.
pub fn xa_o2_not_call_arg(c: Val, shad: Val) -> Val {
    if (pairp(c) && symbolp(head(c)) && pairp(tail(c)) && tail(tail(c)).is_none()) {
        let hn = head(c).to_string();
        if (((hn == "not") || (hn == "null")) && (xa_o2_shadowed_p(hn, shad)).is_none()) {
            tail(c)
        } else {
            None
        }
    } else {
        None
    }
}

/// Tests whether an AST expression is statically truthy (unshadowed `t`, number, string, vector lit, or non-nil quote).
pub fn xa_o2_is_true_lit_p(x: Val, shad: Val) -> Val {
    if (((xa_sb_has_p("t", shad)).is_none() && al_eq(x, true)) || numberp(x) || stringp(x)) {
        true
    } else {
        (
            pairp(x) &&
            (
                symbolp(head(x)) &&
                (
                    (head(x).to_string() == "__xa_vec_lit") ||
                    ((head(x).to_string() == "quote") && (!(nth(1, x)).is_none()))
                )
            )
        )
    }
}

/// Bottom-up `-O2` `if` simplifier folding constant conditions and eliminating `(not ...)`/`(null ...)` by
/// swapping branches.
pub fn xa_o2_simplify_if(hd: Val, args: Val, argc: Val, shad: Val) -> Val {
    if (argc == 2) {
        let tst = head(args);
        let thn = nth(1, args);
        if al_truthy(&(xa_o2_is_true_lit_p(tst, shad))) {
            thn
        } else if al_truthy(&(xa_o2_is_false_lit_p(tst))) {
            None
        } else {
            let na = xa_o2_not_call_arg(tst, shad);
            if na.is_none() {
                cons(hd, args)
            } else {
                let x = head(na);
                if al_truthy(&(xa_o2_is_true_lit_p(x, shad))) {
                    None
                } else if al_truthy(&(xa_o2_is_false_lit_p(x))) {
                    thn
                } else {
                    vec![sym("if"), x, None, thn]
                }
            }
        }
    } else if (argc == 3) {
        let tst = head(args);
        let thn = nth(1, args);
        let els = nth(2, args);
        if al_truthy(&(xa_o2_is_true_lit_p(tst, shad))) {
            thn
        } else if al_truthy(&(xa_o2_is_false_lit_p(tst))) {
            els
        } else {
            let na = xa_o2_not_call_arg(tst, shad);
            if na.is_none() {
                cons(hd, args)
            } else {
                let x = head(na);
                if al_truthy(&(xa_o2_is_true_lit_p(x, shad))) {
                    els
                } else if al_truthy(&(xa_o2_is_false_lit_p(x))) {
                    thn
                } else {
                    vec![sym("if"), x, els, thn]
                }
            }
        }
    } else {
        cons(hd, args)
    }
}

/// Bottom-up `-O2` constant folder for 2-arg `fx*` arithmetic, comparisons, bitwise ops, and overflow-checked shifts.
pub fn xa_o2_simplify_fx2(hd: Val, hn: Val, a: Val, b: Val, shad: Val) -> Val {
    if ((hn == "fx+") || (hn == "fx-") || (hn == "fx*")) {
        if (al_truthy(&(xa_o2_fixnum_lit_p(a))) && al_truthy(&(xa_o2_fixnum_lit_p(b)))) {
            let r = (if (hn == "fx+") { (a + b) } else { (if (hn == "fx-") { (a - b) } else { (a * b) }) });
            if al_truthy(&(xa_fixnum_fits(r))) {
                r
            } else {
                vec![hd, a, b]
            }
        } else {
            vec![hd, a, b]
        }
    } else if ((hn == "fx<") || (hn == "fx>") || (hn == "fx<=") || (hn == "fx>=") || (hn == "fx=")) {
        if (al_truthy(&(xa_o2_fixnum_lit_p(a))) && al_truthy(&(xa_o2_fixnum_lit_p(b)))) {
            if (hn == "fx<") {
                if (a < b) {
                    vec![sym("quote"), true]
                } else {
                    None
                }
            } else if (hn == "fx>") {
                if (a > b) {
                    vec![sym("quote"), true]
                } else {
                    None
                }
            } else if (hn == "fx<=") {
                if (a <= b) {
                    vec![sym("quote"), true]
                } else {
                    None
                }
            } else if (hn == "fx>=") {
                if (a >= b) {
                    vec![sym("quote"), true]
                } else {
                    None
                }
            } else if (a == b) {
                vec![sym("quote"), true]
            } else {
                None
            }
        } else {
            vec![hd, a, b]
        }
    } else if ((hn == "fxand") || (hn == "fxor") || (hn == "fxxor")) {
        if (al_truthy(&(xa_o2_fixnum_lit_p(a))) && al_truthy(&(xa_o2_fixnum_lit_p(b)))) {
            let r = (if (hn == "fxand") { (a & b) } else { (if (hn == "fxor") { (a | b) } else { (a ^ b) }) });
            if al_truthy(&(xa_fixnum_fits(r))) {
                r
            } else {
                vec![hd, a, b]
            }
        } else {
            vec![hd, a, b]
        }
    } else if ((hn == "fxshl") || (hn == "fxshr")) {
        if (al_truthy(&(xa_o2_fixnum_lit_p(a))) &&
            al_truthy(&(xa_o2_fixnum_lit_p(b))) &&
            (b >= 0) &&
            (b <= 60)) {
            if (hn == "fxshl") {
                let r = al_wrap((a << (b & 63)));
                if (al_truthy(&(xa_fixnum_fits(r))) && ((r >> (b & 63)) == a)) {
                    r
                } else {
                    vec![hd, a, b]
                }
            } else {
                let r = (a >> (b & 63));
                if al_truthy(&(xa_fixnum_fits(r))) {
                    r
                } else {
                    vec![hd, a, b]
                }
            }
        } else {
            vec![hd, a, b]
        }
    } else {
        vec![hd, a, b]
    }
}

/// Bottom-up `-O2` scalar replacement (SRA): folds `car`/`cdr` of `cons`, `vec-ref`/`at`/raw-ref of
/// constructors, and `vec-len`/`len` when discarded args are pure.
pub fn xa_o2_simplify_sra(hd: Val, hn: Val, args: Val, argc: Val, shad: Val) -> Val {
    if ((argc == 1) && ((hn == "car") || (hn == "cdr"))) {
        let inner = head(args);
        if (pairp(inner) &&
            symbolp(head(inner)) &&
            (xa_o2_shadowed_p(head(inner).to_string(), shad)).is_none() &&
            (head(inner).to_string() == "cons") &&
            (xa_list_len(tail(inner)) == 2)) {
            let a = nth(1, inner);
            let b = nth(2, inner);
            if (hn == "car") {
                if al_truthy(&(xa_o2_pure_atom_lex_p(b, shad))) {
                    a
                } else {
                    cons(hd, args)
                }
            } else if al_truthy(&(xa_o2_pure_atom_lex_p(a, shad))) {
                b
            } else {
                cons(hd, args)
            }
        } else {
            cons(hd, args)
        }
    } else if ((argc == 2) &&
        ((hn == "vec-ref") || (hn == "at") || (hn == "__xa_raw_f64_ref") || (hn == "__xa_raw_i64_ref"))) {
        let varg = head(args);
        let idx = nth(1, args);
        if (pairp(varg) &&
            symbolp(head(varg)) &&
            (xa_o2_shadowed_p(head(varg).to_string(), shad)).is_none() &&
            al_truthy(&((if (hn == "__xa_raw_f64_ref") { (head(varg).to_string() == "__xa_raw_f64_struct") } else { (if (hn == "__xa_raw_i64_ref") { (head(varg).to_string() == "__xa_raw_i64_struct") } else { (head(varg).to_string() == "vec") }) })))) {
            let vargs = tail(varg);
            let minidx = (if ((hn == "__xa_raw_f64_ref") || (hn == "__xa_raw_i64_ref")) { 1 } else { 0 });
            if (numberp(idx) &&
                (idx >= minidx) &&
                (idx < xa_list_len(vargs)) &&
                al_truthy(&(xa_o2_all_pure_lex_p(vargs, shad)))) {
                nth(idx, vargs)
            } else {
                cons(hd, args)
            }
        } else {
            cons(hd, args)
        }
    } else if ((argc == 1) && ((hn == "vec-len") || (hn == "len"))) {
        let varg = head(args);
        if (pairp(varg) &&
            symbolp(head(varg)) &&
            (xa_o2_shadowed_p(head(varg).to_string(), shad)).is_none() &&
            ((head(varg).to_string() == "vec") ||
                (head(varg).to_string() == "__xa_raw_f64_struct") ||
                (head(varg).to_string() == "__xa_raw_i64_struct"))) {
            let vargs = tail(varg);
            if al_truthy(&(xa_o2_all_pure_lex_p(vargs, shad))) {
                xa_list_len(vargs)
            } else {
                cons(hd, args)
            }
        } else {
            cons(hd, args)
        }
    } else {
        cons(hd, args)
    }
}

/// Recognizes compile-time constant atomic expressions (nil, numbers, strings, `quote`, `__xa_vec_lit`).
pub fn xa_o2_const_atom_p(e: Val) -> Val {
    (
        e.is_none() ||
        (
            numberp(e) ||
            (
                stringp(e) ||
                (
                    pairp(e) &&
                    (
                        symbolp(head(e)) &&
                        ((head(e).to_string() == "quote") || (head(e).to_string() == "__xa_vec_lit"))
                    )
                )
            )
        )
    )
}

/// Checks whether a builtin/special name is shadowed either lexically (`hn`) or flow-insensitively (`" b:<hn>"`).
pub fn xa_o2_shadowed_p(hn: Val, shad: Val) -> Val {
    ((!(xa_sb_has_p(hn, shad)).is_none()) || (!(xa_sb_has_p(concat(" b:", hn), shad)).is_none()))
}

/// Builtin-name shadowing, flow-insensitive per function: every parameter / let / let* / mv-let / lambda binder
/// named like a builtin and every user function named like a builtin is recorded under " b:<name>", so no
/// -O2 rewrite or analysis keyed on a builtin name fires where a local or user definition wins (Lisp-1).
/// Marks a builtin name under `" b:<name>"` in the flow-insensitive shadow set if it matches an entry in
/// `xa-builtin-info`.
pub fn xa_o2_bshad_put(nm: Val, acc: Val) -> Val {
    if xa_builtin_info(nm).is_none() {
        acc
    } else {
        xa_avl_put(concat(" b:", nm), true, acc)
    }
}

/// Records any parameter or binder names that shadow builtins into the `" b:"` shadow set.
pub fn xa_o2_bshad_names(nms: Val, acc: Val) -> Val {
    if nms.is_none() {
        acc
    } else {
        let p = head(nms);
        xa_o2_bshad_names(tail(nms), xa_o2_bshad_put((if pairp(p) { head(p) } else { p }).to_string(), acc))
    }
}

/// Records any `let`/`let*` binding variable names that shadow builtins into the `" b:"` shadow set.
pub fn xa_o2_bshad_bnds(bnds: Val, acc: Val) -> Val {
    if bnds.is_none() {
        acc
    } else {
        xa_o2_bshad_bnds(tail(bnds), xa_o2_bshad_put(xa_mac_bnd_var(head(bnds)).to_string(), acc))
    }
}

/// Records all top-level user function names that shadow builtins into the `" b:"` shadow set.
pub fn xa_o2_bshad_fns(fnames: Val, acc: Val) -> Val {
    if fnames.is_none() {
        acc
    } else {
        xa_o2_bshad_fns(tail(fnames), xa_o2_bshad_put(head(fnames).to_string(), acc))
    }
}

/// Explicit-stack scan collecting every local binder in a function body that shadows a builtin name (Lisp-1 hygiene).
pub fn xa_o2_bshad_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let expr = head(stk);
        let rem = tail(stk);
        if pairp(expr).is_none() {
            xa_o2_bshad_loop(rem, acc)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_o2_bshad_loop(xa_rev_prepend(expr, rem), acc)
            } else {
                let hn = hd.to_string();
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_o2_bshad_loop(rem, acc)
                } else if ((hn == "let") || (hn == "let*")) {
                    xa_o2_bshad_loop(xa_rev_prepend(tail(args), xa_push_mc_rhss(head(args), rem)), xa_o2_bshad_bnds(head(args), acc))
                } else if (hn == "mv-let") {
                    xa_o2_bshad_loop(cons(nth(1, args), xa_rev_prepend(tail(tail(args)), rem)), xa_o2_bshad_names(head(args), acc))
                } else if (hn == "lambda") {
                    xa_o2_bshad_loop(xa_rev_prepend(tail(args), rem), xa_o2_bshad_names(head(args), acc))
                } else if (hn == "cond") {
                    xa_o2_bshad_loop(xa_leaf_cond_push(args, rem), acc)
                } else if (hn == "case") {
                    xa_o2_bshad_loop(cons(head(args), xa_euv_push_case(tail(args), rem)), acc)
                } else {
                    xa_o2_bshad_loop(xa_rev_prepend(args, rem), acc)
                }
            }
        }
    }
}

/// Matches a 3-arg `(slice s i j)` subexpression only when neither the consumer op nor `slice` is shadowed.
pub fn xa_o2_slice_call_sh(expr: Val, hn: Val, shad: Val) -> Val {
    if (al_truthy(&(xa_o2_shadowed_p(hn, shad))) || al_truthy(&(xa_o2_shadowed_p("slice", shad)))) {
        None
    } else {
        xa_o2_slice_call_p(expr)
    }
}

/// Fuses immediate `(consumer (slice s i j))` calls directly into zero-allocation `__xa_str_range_*` /
/// `__xa_map_get_str_range` ops.
pub fn xa_o2_simplify_slice_call(hd: Val, hn: Val, args: Val, argc: Val, shad: Val) -> Val {
    if ((argc == 1) && ((hn == "slice-to-symbol") || (hn == "sym"))) {
        let sl = xa_o2_slice_call_sh(head(args), hn, shad);
        if sl.is_none() {
            cons(hd, args)
        } else {
            cons(sym("__xa_str_range_to_sym"), sl)
        }
    } else if ((argc == 1) && ((hn == "slice-to-string") || (hn == "str"))) {
        let sl = xa_o2_slice_call_sh(head(args), hn, shad);
        if sl.is_none() {
            cons(hd, args)
        } else {
            cons(sym("__xa_str_range_to_str"), sl)
        }
    } else if ((argc == 2) && ((hn == "map-get") || (hn == "get"))) {
        let sl = xa_o2_slice_call_sh(nth(1, args), hn, shad);
        if sl.is_none() {
            cons(hd, args)
        } else {
            cons(sym("__xa_map_get_str_range"), cons(head(args), sl))
        }
    } else if ((argc == 2) && (hn == "slice-eq")) {
        let sl1 = xa_o2_slice_call_sh(head(args), hn, shad);
        if (sl1.is_none().is_none() && al_truthy(&(xa_o2_trapfree_pure_p(nth(1, args), shad)))) {
            xa_append_fast(cons(sym("__xa_str_range_eq"), sl1), vec![nth(1, args)])
        } else {
            let sl2 = xa_o2_slice_call_sh(nth(1, args), hn, shad);
            if (sl2.is_none().is_none() && al_truthy(&(xa_o2_const_atom_p(head(args))))) {
                xa_append_fast(cons(sym("__xa_str_range_eq"), sl2), vec![head(args)])
            } else {
                cons(hd, args)
            }
        }
    } else {
        cons(hd, args)
    }
}

/// Extracts the quoted symbol from a 1-arg `(quote sym)` expression, or nil otherwise.
pub fn xa_o2_eq_sym_q(e: Val) -> Val {
    if (pairp(e) &&
        symbolp(head(e)) &&
        (head(e).to_string() == "quote") &&
        pairp(tail(e)) &&
        tail(tail(e)).is_none() &&
        symbolp(nth(1, e))) {
        nth(1, e)
    } else {
        None
    }
}

/// Normalizes an `eq`-comparable constant (`nil`, unshadowed `t`, fixnum, or quoted nil/symbol/fixnum) into
/// a tagged key.
pub fn xa_o2_const_eq_key(e: Val, shad: Val) -> Val {
    if e.is_none() {
        cons(None, 0)
    } else if (al_eq(e, true) && (xa_sb_has_p("t", shad)).is_none()) {
        cons(sym("sym"), "t")
    } else if (numberp(e) && al_truthy(&(xa_fixnum_fits(e)))) {
        cons(sym("fix"), e)
    } else if (pairp(e) &&
        symbolp(head(e)) &&
        (head(e).to_string() == "quote") &&
        pairp(tail(e)) &&
        tail(tail(e)).is_none()) {
        let qv = nth(1, e);
        if qv.is_none() {
            cons(None, 0)
        } else if symbolp(qv) {
            cons(sym("sym"), string_downcase(qv.to_string()))
        } else if (numberp(qv) && al_truthy(&(xa_fixnum_fits(qv)))) {
            cons(sym("fix"), qv)
        } else {
            None
        }
    } else {
        None
    }
}

/// Constant-folds `(eq k1 k2)` when both operands normalize to constant `eq` keys.
pub fn xa_o2_simplify_eq(hd: Val, args: Val, argc: Val, shad: Val) -> Val {
    if (!(argc == 2)) {
        cons(hd, args)
    } else {
        let k1 = xa_o2_const_eq_key(head(args), shad);
        if k1.is_none() {
            cons(hd, args)
        } else {
            let k2 = xa_o2_const_eq_key(nth(1, args), shad);
            if k2.is_none() {
                cons(hd, args)
            } else if (k1 == k2) {
                vec![sym("quote"), true]
            } else {
                None
            }
        }
    }
}

/// Simplifies `and` operands by dropping constant truthy prefixes and truncating at the first constant `nil`.
pub fn xa_o2_simplify_and_loop(xs: Val, acc: Val, shad: Val) -> Val {
    if xs.is_none() {
        vec![sym("quote"), true]
    } else {
        let x = head(xs);
        if tail(xs).is_none() {
            if acc.is_none() {
                x
            } else {
                cons(sym("and"), reverse(cons(x, acc)))
            }
        } else if al_truthy(&(xa_o2_is_true_lit_p(x, shad))) {
            xa_o2_simplify_and_loop(tail(xs), acc, shad)
        } else if al_truthy(&(xa_o2_is_false_lit_p(x))) {
            if acc.is_none() {
                None
            } else {
                cons(sym("and"), reverse(cons(None, acc)))
            }
        } else {
            xa_o2_simplify_and_loop(tail(xs), cons(x, acc), shad)
        }
    }
}

/// Bottom-up `-O2` short-circuit simplifier for `(and ...)`.
pub fn xa_o2_simplify_and(args: Val, shad: Val) -> Val {
    xa_o2_simplify_and_loop(args, None, shad)
}

/// Simplifies `or` operands by dropping constant `nil` prefixes and truncating at the first constant truthy literal.
pub fn xa_o2_simplify_or_loop(xs: Val, acc: Val, shad: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        let x = head(xs);
        if tail(xs).is_none() {
            if acc.is_none() {
                x
            } else {
                cons(sym("or"), reverse(cons(x, acc)))
            }
        } else if al_truthy(&(xa_o2_is_false_lit_p(x))) {
            xa_o2_simplify_or_loop(tail(xs), acc, shad)
        } else if al_truthy(&(xa_o2_is_true_lit_p(x, shad))) {
            if acc.is_none() {
                x
            } else {
                cons(sym("or"), reverse(cons(x, acc)))
            }
        } else {
            xa_o2_simplify_or_loop(tail(xs), cons(x, acc), shad)
        }
    }
}

/// Bottom-up `-O2` short-circuit simplifier for `(or ...)`.
pub fn xa_o2_simplify_or(args: Val, shad: Val) -> Val {
    xa_o2_simplify_or_loop(args, None, shad)
}

/// Encodes a `case` clause key datum (nil, fixnum, symbol) into the same tagged key space as `xa-o2-const-eq-key`.
pub fn xa_o2_case_datum_key(d: Val) -> Val {
    if d.is_none() {
        cons(None, 0)
    } else if (numberp(d) && al_truthy(&(xa_fixnum_fits(d)))) {
        cons(sym("fix"), d)
    } else if symbolp(d) {
        cons(sym("sym"), string_downcase(d.to_string()))
    } else {
        None
    }
}

/// Checks whether a constant scrutinee key matches any datum in a `case` arm's key list (bailing on unanalyzable keys).
pub fn xa_o2_case_datums_match(k: Val, ds: Val) -> Val {
    if ds.is_none() {
        cons(true, None)
    } else {
        let dk = xa_o2_case_datum_key(head(ds));
        if dk.is_none() {
            None
        } else if (k == dk) {
            cons(true, true)
        } else {
            xa_o2_case_datums_match(k, tail(ds))
        }
    }
}

/// Resolves a constant `case` scrutinee against clauses in order to select the matching arm or `else`/`t` default.
pub fn xa_o2_case_find_loop(k: Val, cls: Val) -> Val {
    if cls.is_none() {
        cons(true, vec![None])
    } else {
        let cl = head(cls);
        if (pairp(cl).is_none() || pairp(tail(cl)).is_none()) {
            None
        } else {
            let hd = head(cl);
            let body = tail(cl);
            if (symbolp(hd) && ((hd.to_string() == "else") || (hd.to_string() == "t"))) {
                cons(true, body)
            } else {
                let ds = (if hd.is_none() { None } else { (if pairp(hd) { hd } else { vec![hd] }) });
                let mr = xa_o2_case_datums_match(k, ds);
                if mr.is_none() {
                    None
                } else if al_truthy(&(tail(mr))) {
                    cons(true, body)
                } else {
                    xa_o2_case_find_loop(k, tail(cls))
                }
            }
        }
    }
}

/// Constant-folds `(case const-key ...)` into the selected clause body when `case` is unshadowed and keys
/// are analyzable.
pub fn xa_o2_simplify_case(hd: Val, keye: Val, cls: Val, shad: Val) -> Val {
    if (cls.is_none() || (!(xa_o2_shadowed_p("case", shad)).is_none())) {
        cons(hd, cons(keye, cls))
    } else {
        let k = xa_o2_const_eq_key(keye, shad);
        if k.is_none() {
            cons(hd, cons(keye, cls))
        } else {
            let hit = xa_o2_case_find_loop(k, cls);
            if hit.is_none() {
                cons(hd, cons(keye, cls))
            } else {
                xa_o2_wrap_body_exprs(tail(hit))
            }
        }
    }
}

/// Entry point for `-O2` bottom-up call simplification, bypassing non-special calls when the head is shadowed.
pub fn xa_o2_simplify_call(hd: Val, args: Val, shad: Val) -> Val {
    let hn = hd.to_string();
    if ((hn == "if").is_none() &&
        (hn == "and").is_none() &&
        (hn == "or").is_none() &&
        al_truthy(&(xa_o2_shadowed_p(hn, shad)))) {
        cons(hd, args)
    } else {
        xa_o2_simplify_call_core(hd, args, shad)
    }
}

/// Dispatches bottom-up `-O2` simplifications across `if`, `and`, `or`, `eq`, `fx*` folding, SRA, and slice fusion.
pub fn xa_o2_simplify_call_core(hd: Val, args: Val, shad: Val) -> Val {
    let hn = hd.to_string();
    let argc = xa_list_len(args);
    if (hn == "if") {
        xa_o2_simplify_if(hd, args, argc, shad)
    } else if (hn == "and") {
        xa_o2_simplify_and(args, shad)
    } else if (hn == "or") {
        xa_o2_simplify_or(args, shad)
    } else if al_truthy(&(xa_avl_get(hn, shad))) {
        cons(hd, args)
    } else if (hn == "eq") {
        xa_o2_simplify_eq(hd, args, argc, shad)
    } else if ((argc == 2) &&
        ((hn == "fx+") ||
            (hn == "fx-") ||
            (hn == "fx*") ||
            (hn == "fx<") ||
            (hn == "fx>") ||
            (hn == "fx<=") ||
            (hn == "fx>=") ||
            (hn == "fx=") ||
            (hn == "fxand") ||
            (hn == "fxor") ||
            (hn == "fxxor") ||
            (hn == "fxshl") ||
            (hn == "fxshr"))) {
        xa_o2_simplify_fx2(hd, hn, head(args), nth(1, args), shad)
    } else if ((hn == "car") ||
        (hn == "cdr") ||
        (hn == "vec-ref") ||
        (hn == "at") ||
        (hn == "vec-len") ||
        (hn == "len") ||
        (hn == "__xa_raw_f64_ref") ||
        (hn == "__xa_raw_i64_ref")) {
        xa_o2_simplify_sra(hd, hn, args, argc, shad)
    } else {
        xa_o2_simplify_slice_call(hd, hn, args, argc, shad)
    }
}

/// Zips variable names and value expressions into `let` binding pairs for `(mv-let vars (values ...) ...)` lowering.
pub fn xa_o2_zip_bnds(vars: Val, exprs: Val, acc: Val) -> Val {
    if vars.is_none() {
        reverse(acc)
    } else {
        xa_o2_zip_bnds(tail(vars), tail(exprs), cons(vec![head(vars), head(exprs)], acc))
    }
}

/// Lowers `(mv-let (v1 ... vn) (values e1 ... en) body...)` with matching arity directly into a plain `let`.
pub fn xa_o2_simplify_mvlet(vars: Val, prod: Val, body: Val) -> Val {
    if (pairp(prod) && symbolp(head(prod)) && (head(prod).to_string() == "values")) {
        if (xa_list_len(vars) == xa_list_len(tail(prod))) {
            cons(sym("let"), cons(xa_o2_zip_bnds(vars, tail(prod), None), body))
        } else {
            cons(sym("mv-let"), cons(vars, cons(prod, body)))
        }
    } else {
        cons(sym("mv-let"), cons(vars, cons(prod, body)))
    }
}

/// Wraps a list of body forms into `nil`, the lone expression, or `(progn ...)`.
pub fn xa_o2_wrap_body_exprs(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if tail(xs).is_none() {
        head(xs)
    } else {
        cons(sym("progn"), xs)
    }
}

/// Checks whether any sibling `let` binding other than index `idx` binds `nm` (guarding against
/// duplicate-binder hazards).
pub fn xa_o2_let_other_binds_p(bnds: Val, idx: Val, cur: Val, nm: Val) -> Val {
    if nm.is_none() {
        None
    } else if bnds.is_none() {
        None
    } else if (cur == idx) {
        xa_o2_let_other_binds_p(tail(bnds), idx, (cur + 1), nm)
    } else if (xa_mac_bnd_var(head(bnds)).to_string() == nm) {
        true
    } else {
        xa_o2_let_other_binds_p(tail(bnds), idx, (cur + 1), nm)
    }
}

/// Builtins (`list`, `vec`, `cons`, `eq`, type predicates) guaranteed never to raise a runtime error
/// regardless of operand values.
pub fn xa_o2_trapfree_op_p(hn: Val, argc: Val) -> Val {
    if al_truthy(&(xa_str_in(hn, "list", "vec"))) {
        true
    } else if (argc == 1) {
        xa_str_in(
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
    } else if (argc == 3) {
        xa_str_in(hn, "__xa_raw_f64_struct_p", "__xa_raw_i64_struct_p")
    } else {
        (if (argc == 2) { xa_str_in(hn, "cons", "eq") } else { None })
    }
}

/// Checks whether an expression is a trap-free pure atom or single-level trap-free builtin call over pure lexical atoms.
pub fn xa_o2_trapfree_pure_p(expr: Val, lex: Val) -> Val {
    if al_truthy(&(xa_o2_pure_atom_lex_p(expr, lex))) {
        true
    } else if (pairp(expr) && symbolp(head(expr))) {
        let hn = head(expr).to_string();
        let args = tail(expr);
        if (xa_o2_shadowed_p(hn, lex)).is_none() {
            if al_truthy(&(xa_o2_trapfree_op_p(hn, xa_list_len(args)))) {
                xa_o2_all_pure_lex_p(args, lex)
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

/// Shared user-function purity check (fid > 0, non-nil body, untraced, cmask = 0, no fncaps, not !dyn).
pub fn xa_o2_funs_pure_raw_p(fname: Val, funs: Val, fncaps: Val, globs: Val, tfn: Val) -> Val {
    if (fname.is_none() || (fname.len() == 0)) {
        None
    } else if al_truthy(&(xa_trace_matches_p(tfn, fname))) {
        None
    } else {
        let frec = xa_sb_get_val(fname, funs);
        if frec.is_none() {
            None
        } else if ((head(frec) <= 0) || (nth(3, frec)).is_none()) {
            None
        } else {
            let chit = xa_sb_get(fname, fncaps);
            let cspec = (if (chit.is_none() || tail(chit).is_none()) { None } else { tail(chit) });
            let dcaps = (if cspec.is_none() { None } else { head(cspec) });
            if (!dcaps.is_none()) {
                None
            } else {
                let xhit = (if globs.is_none() { None } else { xa_sb_get(concat(" ?xf ", string_downcase(fname)), globs) });
                if xhit.is_none() {
                    true
                } else {
                    (numberp(tail(xhit)) && (tail(xhit) == 0))
                }
            }
        }
    }
}

/// Verifies an inferred argument type satisfies a callee parameter type without risking a runtime type trap.
pub fn xa_o2_tf_typ_match_p(arg: Val, atyp: Val, pt: Val, stypes: Val) -> Val {
    if (pt.is_none() || (pt == 0) || (pt == "bool")) {
        true
    } else if (atyp == pt) {
        true
    } else if ((pt == "vec") &&
        al_truthy(&(xa_typ_is_struct_p(atyp))) &&
        (!(xa_typ_stypes_rec(atyp, stypes)).is_none())) {
        true
    } else {
        ((pt == "list") && ((atyp == "pair") || arg.is_none()))
    }
}

/// Checks whether a type denotes a non-generic 1–6 field all-`i64` raw struct (whose fields can hold full
/// 64-bit ints, not just 61-bit fixnums).
pub fn xa_o2_raw_i64_struct_p(tp: Val, stypes: Val) -> Val {
    if (stringp(tp).is_none() || stypes.is_none() || al_truthy(&(xa_typ_stypes_generic_p(tp, stypes)))) {
        None
    } else {
        let rec = xa_typ_stypes_rec(tp, stypes);
        if (rec.is_none() || (head(rec) < 0)) {
            None
        } else {
            let nf = head(rec);
            if (nf >= 1) {
                (if (nf <= 6) { xa_typ_all_i64_fields_p(tail(rec)) } else { None })
            } else {
                None
            }
        }
    }
}

/// Detects pre-`-O2` generated constructors/updaters of raw-i64 structs whose `i64` parameters may legitimately
/// receive full 64-bit bigints.
pub fn xa_o2_raw_i64_ctor_body_p(fname: Val, body: Val, typtbl: Val) -> Val {
    if (typtbl.is_none() || (fname.len() == 0)) {
        None
    } else {
        let ftypes = head(typtbl);
        let stypes = head(tail(typtbl));
        let fhit = xa_sb_get_val(fname, ftypes);
        let rt = (if fhit.is_none() { 0 } else { tail(fhit) });
        if (!(xa_o2_raw_i64_struct_p(rt, stypes)).is_none()) {
            xa_typ_stypes_has_ri64_ctor_p(fname, body, stypes)
        } else {
            None
        }
    }
}

/// Seeds the strict-61-bit-fixnum environment (`sfenv`) from unmutated `i64` parameters (disabled for
/// raw-i64 struct ctors).
pub fn xa_o2_sfenv_init_params(params: Val, ptypes: Val, allowbig: Val, mset: Val, acc: Val) -> Val {
    if params.is_none() {
        acc
    } else {
        let pn = head(params).to_string();
        let pt = (if ptypes.is_none() { 0 } else { head(ptypes) });
        let rpt = (if ptypes.is_none() { None } else { tail(ptypes) });
        let ok = (allowbig.is_none() && ((xa_sb_has_p(pn, mset)).is_none() && (pt == 1)));
        xa_o2_sfenv_init_params(tail(params), rpt, allowbig, mset, xa_avl_put(pn, (if al_truthy(&(ok)) { true } else { None }), acc))
    }
}

/// Clears strict-fixnum knowledge for newly bound local variables (`mv-let`) in `sfenv`.
pub fn xa_o2_sfenv_shadow(syms: Val, sfenv: Val) -> Val {
    if (syms.is_none() || pairp(syms).is_none()) {
        sfenv
    } else {
        let s = head(syms);
        let nsf = (if symbolp(s) { xa_avl_put(s.to_string(), None, sfenv) } else { (if stringp(s) { xa_avl_put(s, None, sfenv) } else { sfenv }) });
        xa_o2_sfenv_shadow(tail(syms), nsf)
    }
}

/// Length builtins guaranteed to return a non-negative 61-bit fixnum whenever their argument has the
/// matching container type.
pub fn xa_o2_sf_len_op_p(hn: Val) -> Val {
    xa_str_in(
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
}

/// Fixnum arithmetic/bitwise ops whose outputs remain strict 61-bit fixnums when all operands are strict fixnums.
pub fn xa_o2_sf_fx_op_p(hn: Val, argc: Val) -> Val {
    if (hn == "fx-") {
        ((argc == 1) || (argc == 2))
    } else {
        if (argc == 2) {
            xa_str_in(hn, "fx+", "fx*", "fxand", "fxor", "fxxor", "fxshl", "fxshr")
        } else {
            None
        }
    }
}

/// Small-integer element/char-code builtins whose results always fit in a 61-bit tagged fixnum.
pub fn xa_o2_sf_small_int_bi_p(hn: Val, argc: Val) -> Val {
    if ((argc == 1) && (hn == "char-code")) {
        true
    } else {
        if (argc == 2) {
            xa_str_in(hn, "i32-vec-ref", "u8-vec-ref", "char-code-at", "byte")
        } else {
            None
        }
    }
}

/// Collects `cond` branch tails up to an unconditional default (`t`/`else`/`otherwise`) for strict-fixnum proof.
pub fn xa_o2_sf_cond_exprs(cls: Val, lex: Val, funs: Val, globs: Val, acc: Val) -> Val {
    if cls.is_none() {
        None
    } else {
        let cl = head(cls);
        if (pairp(cl).is_none() || xa_proper_list_p(cl).is_none() || pairp(tail(cl)).is_none()) {
            None
        } else {
            let tst = head(cl);
            let nacc = cons(xa_typ_last_expr(tail(cl)), acc);
            if (al_truthy(&(xa_cond_is_default_p(tst, xa_avl_get("t", lex)))) ||
                al_truthy(&(xa_o2_tf_cond_kw_p(tst, lex, funs, globs)))) {
                reverse(nacc)
            } else {
                xa_o2_sf_cond_exprs(tail(cls), lex, funs, globs, nacc)
            }
        }
    }
}

/// Explicit-stack analyzer proving an expression is strictly a 61-bit fixnum (never a heap bigint), ensuring
/// `fx*` ops cannot trap.
pub fn xa_o2_sf_eval(expr: Val, sfenv: Val, lex: Val, tenv: Val, kstk: Val, sfctx: Val) -> Val {
    if numberp(expr) {
        xa_o2_sf_cont(xa_fixnum_fits(expr), kstk, sfctx)
    } else if (expr.is_none() || stringp(expr) || al_eq(expr, true)) {
        xa_o2_sf_cont(None, kstk, sfctx)
    } else if symbolp(expr) {
        let nm = expr.to_string();
        let mset = nth(3, nth(1, sfctx));
        xa_o2_sf_cont((if (xa_sb_has_p(nm, mset)).is_none() { xa_o2_bce_avl_true(nm, sfenv) } else { None }), kstk, sfctx)
    } else if (pairp(expr).is_none() || xa_proper_list_p(expr).is_none() || symbolp(head(expr)).is_none()) {
        xa_o2_sf_cont(None, kstk, sfctx)
    } else {
        let hn = head(expr).to_string();
        let args = tail(expr);
        let argc = xa_list_len(args);
        if (hn == "quote") {
            xa_o2_sf_cont(if (argc == 1) {
                (if numberp(head(args)) { xa_fixnum_fits(head(args)) } else { None })
            } else {
                None
            }, kstk, sfctx)
        } else if ((hn == "progn") || (hn == "with-arena")) {
            if args.is_none() {
                xa_o2_sf_cont(None, kstk, sfctx)
            } else {
                xa_o2_sf_eval(xa_typ_last_expr(args), sfenv, lex, tenv, kstk, sfctx)
            }
        } else if (hn == "__xa_uniq") {
            if pairp(tail(args)) {
                xa_o2_sf_eval(nth(1, args), sfenv, lex, tenv, kstk, sfctx)
            } else {
                xa_o2_sf_cont(None, kstk, sfctx)
            }
        } else if (hn == "if") {
            if (argc == 3) {
                xa_o2_sf_eval(nth(1, args), sfenv, lex, tenv, cons(vec![0, vec![nth(2, args)], sfenv, lex, tenv], kstk), sfctx)
            } else {
                xa_o2_sf_cont(None, kstk, sfctx)
            }
        } else if (hn == "cond") {
            let tstate = nth(1, sfctx);
            let es = xa_o2_sf_cond_exprs(args, lex, nth(5, tstate), nth(2, sfctx), None);
            if es.is_none() {
                xa_o2_sf_cont(None, kstk, sfctx)
            } else {
                xa_o2_sf_eval(head(es), sfenv, lex, tenv, cons(vec![0, tail(es), sfenv, lex, tenv], kstk), sfctx)
            }
        } else if (hn == "case") {
            if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                xa_o2_sf_cont(None, kstk, sfctx)
            } else {
                let es = xa_typ_case_exprs(tail(args), None, None);
                if es.is_none() {
                    xa_o2_sf_cont(None, kstk, sfctx)
                } else {
                    xa_o2_sf_eval(head(es), sfenv, lex, tenv, cons(vec![0, tail(es), sfenv, lex, tenv], kstk), sfctx)
                }
            }
        } else if (hn == "let") {
            if (pairp(args).is_none() ||
                pairp(tail(args)).is_none() ||
                xa_o2_sc_let_bnds_ok_p(head(args)).is_none()) {
                xa_o2_sf_cont(None, kstk, sfctx)
            } else {
                let bnds = head(args);
                let lastb = xa_typ_last_expr(tail(args));
                if bnds.is_none() {
                    xa_o2_sf_eval(lastb, sfenv, lex, tenv, kstk, sfctx)
                } else {
                    let b0 = head(bnds);
                    let v0 = xa_mac_bnd_var(b0).to_string();
                    let rhs0 = nth(1, b0);
                    xa_o2_sf_eval(rhs0, sfenv, lex, tenv, cons(vec![1, v0, rhs0, tail(bnds), bnds, lastb, sfenv, lex, tenv, sfenv, lex, tenv], kstk), sfctx)
                }
            }
        } else if (hn == "let*") {
            if (pairp(args).is_none() ||
                pairp(tail(args)).is_none() ||
                xa_o2_sc_let_bnds_ok_p(head(args)).is_none()) {
                xa_o2_sf_cont(None, kstk, sfctx)
            } else {
                let bnds = head(args);
                let lastb = xa_typ_last_expr(tail(args));
                if bnds.is_none() {
                    xa_o2_sf_eval(lastb, sfenv, lex, tenv, kstk, sfctx)
                } else {
                    let b0 = head(bnds);
                    let v0 = xa_mac_bnd_var(b0).to_string();
                    let rhs0 = nth(1, b0);
                    xa_o2_sf_eval(rhs0, sfenv, lex, tenv, cons(vec![2, v0, rhs0, tail(bnds), lastb, sfenv, lex, tenv], kstk), sfctx)
                }
            }
        } else if (hn == "mv-let") {
            if (pairp(args).is_none() ||
                pairp(tail(args)).is_none() ||
                pairp(tail(tail(args))).is_none() ||
                xa_proper_list_p(head(args)).is_none() ||
                xa_o2_sc_all_syms_p(head(args)).is_none()) {
                xa_o2_sf_cont(None, kstk, sfctx)
            } else {
                let vars = head(args);
                let nsf = xa_o2_sfenv_shadow(vars, sfenv);
                let nlex = xa_sym_set_add_list(vars, lex);
                let ntenv = xa_typ_env_shadow(vars, tenv);
                xa_o2_sf_eval(xa_typ_last_expr(tail(tail(args))), nsf, nlex, ntenv, kstk, sfctx)
            }
        } else if ((hn == "or") ||
            (al_truthy(&(xa_o2_sf_fx_op_p(hn, argc))) &&
                (xa_sb_has_p(hn, lex)).is_none() &&
                (xa_sb_has_p(hn, nth(5, nth(1, sfctx)))).is_none())) {
            if args.is_none() {
                xa_o2_sf_cont(None, kstk, sfctx)
            } else {
                xa_o2_sf_eval(head(args), sfenv, lex, tenv, cons(vec![0, tail(args), sfenv, lex, tenv], kstk), sfctx)
            }
        } else if (al_truthy(&(xa_o2_special_head_p(hn))) || (!(xa_sb_has_p(hn, lex)).is_none())) {
            xa_o2_sf_cont(None, kstk, sfctx)
        } else {
            let totalset = nth(0, sfctx);
            let tstate = nth(1, sfctx);
            let funs = nth(5, tstate);
            let frec = xa_sb_get_val(hn, funs);
            if (!frec.is_none()) {
                let ftypes = nth(1, tstate);
                let fthit = xa_sb_get_val(hn, ftypes);
                let okfn = if (!totalset.is_none()) {
                    if (!(hn == head(tstate))) {
                        if al_truthy(&(xa_sb_has_p(hn, totalset))) {
                            ((argc == nth(1, frec)) && ((!fthit.is_none()) && (tail(fthit) == 1)))
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                };
                xa_o2_sf_cont(okfn, kstk, sfctx)
            } else if al_truthy(&(xa_o2_shadowed_p(hn, lex))) {
                xa_o2_sf_cont(None, kstk, sfctx)
            } else if ((argc == 1) && al_truthy(&(xa_o2_sf_len_op_p(hn)))) {
                xa_o2_sf_cont(xa_o2_tf_len_typ_p(hn, xa_typ_infer_val(head(args), tenv, tstate)), kstk, sfctx)
            } else {
                xa_o2_sf_cont(xa_o2_sf_small_int_bi_p(hn, argc), kstk, sfctx)
            }
        }
    }
}

/// Continuation handler for `xa-o2-sf-eval` conjoining branch fixnum proofs and tracking `let`/`let*` bindings.
pub fn xa_o2_sf_cont(val: Val, kstk: Val, sfctx: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            if val.is_none() {
                xa_o2_sf_cont(None, rem, sfctx)
            } else {
                let todo = nth(1, fr);
                if todo.is_none() {
                    xa_o2_sf_cont(true, rem, sfctx)
                } else {
                    xa_o2_sf_eval(head(todo), nth(2, fr), nth(3, fr), nth(4, fr), cons(vec![0, tail(todo), nth(2, fr), nth(3, fr), nth(4, fr)], rem), sfctx)
                }
            }
        } else {
            let tstate = nth(1, sfctx);
            let mset = nth(3, tstate);
            if (kind == 1) {
                let vn = nth(1, fr);
                let rhs = nth(2, fr);
                let btodo = nth(3, fr);
                let allb = nth(4, fr);
                let lastb = nth(5, fr);
                let osf = nth(6, fr);
                let olex = nth(7, fr);
                let otenv = nth(8, fr);
                let dupp = (xa_o2_bce_count_bnd(allb, vn, 0) > 1);
                let ismut = (!(xa_sb_has_p(vn, mset)).is_none());
                let nsf = xa_avl_put(
                    vn,
                    (if (dupp.is_none() && ismut.is_none() && al_truthy(&(val))) { true } else { None }),
                    nth(9, fr)
                );
                let nlex = xa_avl_put(vn, true, nth(10, fr));
                let ntenv = xa_avl_put(
                    vn,
                    (if al_truthy(&(ismut)) { 0 } else { xa_typ_infer_val(rhs, otenv, tstate) }),
                    nth(11, fr)
                );
                if btodo.is_none() {
                    xa_o2_sf_eval(lastb, nsf, nlex, ntenv, rem, sfctx)
                } else {
                    let bn = head(btodo);
                    let nvn = xa_mac_bnd_var(bn).to_string();
                    let nrhs = nth(1, bn);
                    xa_o2_sf_eval(nrhs, osf, olex, otenv, cons(vec![1, nvn, nrhs, tail(btodo), allb, lastb, osf, olex, otenv, nsf, nlex, ntenv], rem), sfctx)
                }
            } else {
                let vn = nth(1, fr);
                let rhs = nth(2, fr);
                let btodo = nth(3, fr);
                let lastb = nth(4, fr);
                let ismut = (!(xa_sb_has_p(vn, mset)).is_none());
                let nsf = xa_avl_put(vn, (if (ismut.is_none() && al_truthy(&(val))) { true } else { None }), nth(5, fr));
                let nlex = xa_avl_put(vn, true, nth(6, fr));
                let ntenv = xa_avl_put(
                    vn,
                    (if al_truthy(&(ismut)) { 0 } else { xa_typ_infer_val(rhs, nth(7, fr), tstate) }),
                    nth(7, fr)
                );
                if btodo.is_none() {
                    xa_o2_sf_eval(lastb, nsf, nlex, ntenv, rem, sfctx)
                } else {
                    let bn = head(btodo);
                    let nvn = xa_mac_bnd_var(bn).to_string();
                    let nrhs = nth(1, bn);
                    xa_o2_sf_eval(nrhs, nsf, nlex, ntenv, cons(vec![2, nvn, nrhs, tail(btodo), lastb, nsf, nlex, ntenv], rem), sfctx)
                }
            }
        }
    }
}

/// Entry point proving an expression evaluates to a strict 61-bit tagged fixnum under `sfenv`/`tenv`/`totalset`.
pub fn xa_o2_strict_fixnum_p(expr: Val, sfenv: Val, lex: Val, tenv: Val, tstate: Val, totalset: Val, globs: Val) -> Val {
    xa_o2_sf_eval(expr, sfenv, lex, tenv, None, vec![totalset, tstate, globs])
}

/// Verifies every call argument satisfies a total callee's parameter types (requiring strict 61-bit fixnum
/// for `i64` params).
pub fn xa_o2_tf_args_match_p(args: Val, ptypes: Val, sfenv: Val, lex: Val, tenv: Val, tstate: Val, totalset: Val, globs: Val) -> Val {
    if args.is_none() {
        true
    } else {
        let pt = (if ptypes.is_none() { 0 } else { head(ptypes) });
        let rpt = (if ptypes.is_none() { None } else { tail(ptypes) });
        let a0 = head(args);
        let ok = (if (pt.is_none() || (pt == 0) || (pt == "bool")) { true } else { (if (pt == 1) { xa_o2_strict_fixnum_p(a0, sfenv, lex, tenv, tstate, totalset, globs) } else { xa_o2_tf_typ_match_p(a0, xa_typ_infer_val(a0, tenv, tstate), pt, nth(2, tstate)) }) });
        if al_truthy(&(ok)) {
            xa_o2_tf_args_match_p(tail(args), rpt, sfenv, lex, tenv, tstate, totalset, globs)
        } else {
            None
        }
    }
}

/// Fixnum arithmetic, comparison, and bitwise ops that are trap-free when every operand is proven a strict
/// 61-bit fixnum.
pub fn xa_o2_tf_fx_op_p(hn: Val, argc: Val) -> Val {
    if (hn == "fx-") {
        ((argc == 1) || (argc == 2))
    } else {
        if (argc == 2) {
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
        } else {
            None
        }
    }
}

/// Matches each `*-len`/`len` builtin to the container types for which it is guaranteed never to raise a type error.
pub fn xa_o2_tf_len_typ_p(hn: Val, ty: Val) -> Val {
    xa_str_case(
        hn,
        "len"(xa_str_in(ty, "str", "vec", "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec", "map", "slice")),
        "string-length"((ty == "str")),
        "vec-len"((ty == "vec")),
        "map-len"((ty == "map")),
        "slice-len"((ty == "slice")),
        "i64-vec-len"((ty == "i64-vec")),
        "f64-vec-len"((ty == "f64-vec")),
        "f32-vec-len"((ty == "f32-vec")),
        "i32-vec-len"((ty == "i32-vec")),
        t(((hn == "u8-vec-len") && (ty == "u8-vec")))
    )
}

/// Structural equal may raise when it exceeds the comparison depth limit.
/// Checks whether a builtin call is statically trap-free given its argument types and strict-fixnum proofs
/// (excluding `equal`).
pub fn xa_o2_tf_safe_bi_p(hn: Val, args: Val, argc: Val, sfenv: Val, lex: Val, tenv: Val, tstate: Val, totalset: Val, globs: Val) -> Val {
    if al_truthy(&(xa_o2_trapfree_op_p(hn, argc))) {
        true
    } else if ((argc == 1) &&
        al_truthy(&(xa_str_in(hn, "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp", "functionp")))) {
        true
    } else if ((argc == 1) &&
        al_truthy(&(xa_o2_tf_len_typ_p(hn, xa_typ_infer_val(head(args), tenv, tstate))))) {
        true
    } else if al_truthy(&(xa_o2_tf_fx_op_p(hn, argc))) {
        xa_o2_tf_all_fixnum_p(args, sfenv, lex, tenv, tstate, totalset, globs)
    } else {
        None
    }
}

/// Verifies every argument in a list is proven a strict 61-bit fixnum via `xa-o2-strict-fixnum-p`.
pub fn xa_o2_tf_all_fixnum_p(args: Val, sfenv: Val, lex: Val, tenv: Val, tstate: Val, totalset: Val, globs: Val) -> Val {
    if args.is_none() {
        true
    } else if al_truthy(&(xa_o2_strict_fixnum_p(head(args), sfenv, lex, tenv, tstate, totalset, globs))) {
        xa_o2_tf_all_fixnum_p(tail(args), sfenv, lex, tenv, tstate, totalset, globs)
    } else {
        None
    }
}

/// Recognizes unshadowed `else`/`otherwise` default-clause keywords in `cond` during totality analysis.
pub fn xa_o2_tf_cond_kw_p(tst: Val, lex: Val, funs: Val, globs: Val) -> Val {
    if symbolp(tst) {
        {
            let nm = tst.to_string();
            (
                ((nm == "else") || (nm == "otherwise")) &&
                (
                    (xa_sb_has_p(nm, lex)).is_none() &&
                    ((xa_sb_has_p(nm, funs)).is_none() && (xa_sb_has_p(string_downcase(nm), globs)).is_none())
                )
            )
        }
    } else {
        None
    }
}

/// Pushes expressions paired with `(lex tenv sfenv)` onto the trap-free/totality analysis stack.
pub fn xa_o2_tf_push_xs(xs: Val, lex: Val, tenv: Val, sfenv: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_o2_tf_push_xs(tail(xs), lex, tenv, sfenv, cons(vec![head(xs), lex, tenv, sfenv], stk))
    }
}

/// Validates and pushes all `cond` test and body expressions onto the trap-free analysis stack.
pub fn xa_o2_tf_push_cond(cls: Val, lex: Val, tenv: Val, sfenv: Val, funs: Val, globs: Val, stk: Val) -> Val {
    if cls.is_none() {
        cons(true, stk)
    } else {
        let cl = head(cls);
        if (pairp(cl).is_none() || xa_proper_list_p(cl).is_none()) {
            None
        } else {
            let s1 = if al_truthy(&(xa_o2_tf_cond_kw_p(head(cl), lex, funs, globs))) {
                xa_o2_tf_push_xs(tail(cl), lex, tenv, sfenv, stk)
            } else {
                xa_o2_tf_push_xs(cl, lex, tenv, sfenv, stk)
            };
            xa_o2_tf_push_cond(tail(cls), lex, tenv, sfenv, funs, globs, s1)
        }
    }
}

/// Validates and pushes all `case` clause bodies onto the trap-free analysis stack.
pub fn xa_o2_tf_push_case(cls: Val, lex: Val, tenv: Val, sfenv: Val, stk: Val) -> Val {
    if cls.is_none() {
        cons(true, stk)
    } else {
        let cl = head(cls);
        if (pairp(cl).is_none() || xa_proper_list_p(cl).is_none()) {
            None
        } else {
            xa_o2_tf_push_case(tail(cls), lex, tenv, sfenv, xa_o2_tf_push_xs(tail(cl), lex, tenv, sfenv, stk))
        }
    }
}

/// Extends `(lex tenv sfenv)` across `let` bindings and queues initializers for trap-free verification.
pub fn xa_o2_tf_bind_let(bnds: Val, allb: Val, olex: Val, otenv: Val, osf: Val, nlex: Val, ntenv: Val, nsf: Val, tstate: Val, mset: Val, totalset: Val, globs: Val, stk: Val) -> Val {
    if bnds.is_none() {
        vec![true, nlex, ntenv, nsf, stk]
    } else {
        let b0 = head(bnds);
        if (pairp(b0).is_none() ||
            xa_proper_list_p(b0).is_none() ||
            pairp(tail(b0)).is_none() ||
            (!tail(tail(b0)).is_none()) ||
            symbolp(xa_mac_bnd_var(b0)).is_none()) {
            None
        } else {
            let vn = xa_mac_bnd_var(b0).to_string();
            let rhs = nth(1, b0);
            let ismut = (!(xa_sb_has_p(vn, mset)).is_none());
            let isdup = (xa_o2_bce_count_bnd(allb, vn, 0) > 1);
            let vt = (if al_truthy(&(ismut)) { 0 } else { xa_typ_infer_val(rhs, otenv, tstate) });
            let vsf = if (al_truthy(&(ismut)) || al_truthy(&(isdup))) {
                None
            } else {
                xa_o2_strict_fixnum_p(rhs, osf, olex, otenv, tstate, totalset, globs)
            };
            xa_o2_tf_bind_let(tail(bnds), allb, olex, otenv, osf, xa_avl_put(vn, true, nlex), xa_avl_put(vn, vt, ntenv), xa_avl_put(vn, (if al_truthy(&(vsf)) { true } else { None }), nsf), tstate, mset, totalset, globs, cons(vec![rhs, olex, otenv, osf], stk))
        }
    }
}

/// Sequentially extends `(lex tenv sfenv)` across `let*` bindings and queues initializers and body for
/// trap-free verification.
pub fn xa_o2_tf_push_letstar(bnds: Val, body: Val, lex: Val, tenv: Val, sfenv: Val, tstate: Val, mset: Val, totalset: Val, globs: Val, stk: Val) -> Val {
    if bnds.is_none() {
        cons(true, xa_o2_tf_push_xs(body, lex, tenv, sfenv, stk))
    } else {
        let b0 = head(bnds);
        if (pairp(b0).is_none() ||
            xa_proper_list_p(b0).is_none() ||
            pairp(tail(b0)).is_none() ||
            (!tail(tail(b0)).is_none()) ||
            symbolp(xa_mac_bnd_var(b0)).is_none()) {
            None
        } else {
            let vn = xa_mac_bnd_var(b0).to_string();
            let rhs = nth(1, b0);
            let ismut = (!(xa_sb_has_p(vn, mset)).is_none());
            let vt = (if al_truthy(&(ismut)) { 0 } else { xa_typ_infer_val(rhs, tenv, tstate) });
            let vsf = if al_truthy(&(ismut)) {
                None
            } else {
                xa_o2_strict_fixnum_p(rhs, sfenv, lex, tenv, tstate, totalset, globs)
            };
            xa_o2_tf_push_letstar(tail(bnds), body, xa_avl_put(vn, true, lex), xa_avl_put(vn, vt, tenv), xa_avl_put(vn, (if al_truthy(&(vsf)) { true } else { None }), sfenv), tstate, mset, totalset, globs, cons(vec![rhs, lex, tenv, sfenv], stk))
        }
    }
}

/// Explicit-stack totality/trap-free verifier proving an expression cannot raise runtime errors or perform side effects.
pub fn xa_o2_tf_loop(stk: Val, totalset: Val, tstate: Val, funs: Val, ftypes: Val, stypes: Val, globs: Val, mset: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let expr = nth(0, top);
        let lex = nth(1, top);
        let tenv = nth(2, top);
        let sfenv = nth(3, top);
        if (expr.is_none() || numberp(expr) || stringp(expr) || al_eq(expr, true)) {
            xa_o2_tf_loop(rem, totalset, tstate, funs, ftypes, stypes, globs, mset)
        } else if symbolp(expr) {
            let nm = expr.to_string();
            if ((nm == "t") || (nm == "nil") || (!(xa_sb_has_p(nm, lex)).is_none())) {
                xa_o2_tf_loop(rem, totalset, tstate, funs, ftypes, stypes, globs, mset)
            } else {
                None
            }
        } else if (pairp(expr).is_none() || xa_proper_list_p(expr).is_none() || symbolp(head(expr)).is_none()) {
            None
        } else {
            let hn = head(expr).to_string();
            let args = tail(expr);
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                if ((hn == "quote") && (pairp(args).is_none() || (!tail(args).is_none()))) {
                    None
                } else {
                    xa_o2_tf_loop(rem, totalset, tstate, funs, ftypes, stypes, globs, mset)
                }
            } else if ((hn == "progn") || (hn == "and") || (hn == "or") || (hn == "values")) {
                xa_o2_tf_loop(xa_o2_tf_push_xs(args, lex, tenv, sfenv, rem), totalset, tstate, funs, ftypes, stypes, globs, mset)
            } else if (hn == "if") {
                let argc = xa_list_len(args);
                if ((argc < 2) || (argc > 3)) {
                    None
                } else {
                    xa_o2_tf_loop(xa_o2_tf_push_xs(args, lex, tenv, sfenv, rem), totalset, tstate, funs, ftypes, stypes, globs, mset)
                }
            } else if (hn == "cond") {
                let cr = xa_o2_tf_push_cond(args, lex, tenv, sfenv, funs, globs, rem);
                if cr.is_none() {
                    None
                } else {
                    xa_o2_tf_loop(tail(cr), totalset, tstate, funs, ftypes, stypes, globs, mset)
                }
            } else if (hn == "case") {
                if pairp(args).is_none() {
                    None
                } else {
                    let cr = xa_o2_tf_push_case(tail(args), lex, tenv, sfenv, cons(vec![head(args), lex, tenv, sfenv], rem));
                    if cr.is_none() {
                        None
                    } else {
                        xa_o2_tf_loop(tail(cr), totalset, tstate, funs, ftypes, stypes, globs, mset)
                    }
                }
            } else if (hn == "let") {
                if (pairp(args).is_none() || xa_proper_list_p(head(args)).is_none()) {
                    None
                } else {
                    let lr = xa_o2_tf_bind_let(head(args), head(args), lex, tenv, sfenv, lex, tenv, sfenv, tstate, mset, totalset, globs, rem);
                    if lr.is_none() {
                        None
                    } else {
                        xa_o2_tf_loop(xa_o2_tf_push_xs(tail(args), nth(1, lr), nth(2, lr), nth(3, lr), nth(4, lr)), totalset, tstate, funs, ftypes, stypes, globs, mset)
                    }
                }
            } else if (hn == "let*") {
                if (pairp(args).is_none() || xa_proper_list_p(head(args)).is_none()) {
                    None
                } else {
                    let lr = xa_o2_tf_push_letstar(head(args), tail(args), lex, tenv, sfenv, tstate, mset, totalset, globs, rem);
                    if lr.is_none() {
                        None
                    } else {
                        xa_o2_tf_loop(tail(lr), totalset, tstate, funs, ftypes, stypes, globs, mset)
                    }
                }
            } else if (hn == "mv-let") {
                if (pairp(args).is_none() ||
                    pairp(tail(args)).is_none() ||
                    xa_proper_list_p(head(args)).is_none() ||
                    xa_o2_sc_all_syms_p(head(args)).is_none()) {
                    None
                } else {
                    let vars = head(args);
                    let nlex = xa_sym_set_add_list(vars, lex);
                    let ntenv = xa_typ_env_shadow(vars, tenv);
                    let nsf = xa_o2_sfenv_shadow(vars, sfenv);
                    xa_o2_tf_loop(cons(
                        vec![nth(1, args), lex, tenv, sfenv],
                        xa_o2_tf_push_xs(tail(tail(args)), nlex, ntenv, nsf, rem)
                    ), totalset, tstate, funs, ftypes, stypes, globs, mset)
                }
            } else if ((hn == "lambda") ||
                (hn == "funcall") ||
                (hn == "apply") ||
                (hn == "catch-return") ||
                (hn == "return-val") ||
                (hn == "with-arena") ||
                (hn == "__xa_while") ||
                (hn == "__xa_setq") ||
                (hn == "__xa_uniq") ||
                al_truthy(&(xa_internal_op_name_p(hn)))) {
                None
            } else if (!(xa_sb_has_p(hn, lex)).is_none()) {
                None
            } else {
                let frec = xa_sb_get_val(hn, funs);
                let argc = xa_list_len(args);
                if (!frec.is_none()) {
                    if (totalset.is_none() ||
                        (hn == head(tstate)) ||
                        (xa_sb_has_p(hn, totalset)).is_none() ||
                        (!(argc == nth(1, frec)))) {
                        None
                    } else {
                        let fthit = xa_sb_get_val(hn, ftypes);
                        let ptypes = (if fthit.is_none() { None } else { head(fthit) });
                        if al_truthy(&(xa_o2_tf_args_match_p(args, ptypes, sfenv, lex, tenv, tstate, totalset, globs))) {
                            xa_o2_tf_loop(xa_o2_tf_push_xs(args, lex, tenv, sfenv, rem), totalset, tstate, funs, ftypes, stypes, globs, mset)
                        } else {
                            None
                        }
                    }
                } else if ((xa_o2_shadowed_p(hn, lex)).is_none() &&
                    al_truthy(&(xa_o2_tf_safe_bi_p(hn, args, argc, sfenv, lex, tenv, tstate, totalset, globs)))) {
                    xa_o2_tf_loop(xa_o2_tf_push_xs(args, lex, tenv, sfenv, rem), totalset, tstate, funs, ftypes, stypes, globs, mset)
                } else {
                    None
                }
            }
        }
    }
}

/// Entry point testing whether an expression is provably pure and trap-free (enabling DCE and CSE/LICM hoisting).
pub fn xa_o2_tf_pure_in_p(expr: Val, lex: Val, tenv: Val, sfenv: Val, mset: Val, ctxinfo: Val) -> Val {
    if ctxinfo.is_none() {
        xa_o2_trapfree_pure_p(expr, lex)
    } else {
        let curfn = nth(0, ctxinfo);
        let funs = nth(1, ctxinfo);
        let typtbl = nth(3, ctxinfo);
        let totalset = xa_nth_safe(4, ctxinfo);
        let globs = xa_nth_safe(7, ctxinfo);
        let ftypes = (if typtbl.is_none() { None } else { head(typtbl) });
        let stypes = (if typtbl.is_none() { None } else { head(tail(typtbl)) });
        let tstate = vec![curfn, ftypes, stypes, mset, sym("sound"), funs];
        xa_o2_tf_loop(vec![vec![expr, lex, tenv, sfenv]], totalset, tstate, funs, ftypes, stypes, globs, mset)
    }
}

/// Dominating Pure-Call & Pure-Read Common Subexpression Elimination (-O2 CSE)
/// Checks whether a type is a non-generic unboxed raw-f64 or raw-i64 struct (which cannot be read via
/// generic `vec-ref` CSE).
pub fn xa_o2_cse_raw_struct_p(tp: Val, typtbl: Val) -> Val {
    if (stringp(tp).is_none() || typtbl.is_none()) {
        None
    } else {
        let stypes = head(tail(typtbl));
        if (stypes.is_none() || al_truthy(&(xa_typ_stypes_generic_p(tp, stypes)))) {
            None
        } else {
            let rec = xa_typ_stypes_rec(tp, stypes);
            if (rec.is_none() || (head(rec) < 0)) {
                None
            } else {
                al_or(xa_typ_all_f64_fields_p(tail(rec)), || xa_typ_all_i64_fields_p(tail(rec)))
            }
        }
    }
}

/// Checks whether a type is a boxed struct or ADT whose `vec-ref`/`at` reads are pure and safe for `-O2` CSE.
pub fn xa_o2_cse_boxed_struct_or_adt_p(tp: Val, typtbl: Val) -> Val {
    if (stringp(tp).is_none() || typtbl.is_none()) {
        None
    } else {
        let stypes = head(tail(typtbl));
        if stypes.is_none() {
            None
        } else {
            let rec = xa_typ_stypes_rec(tp, stypes);
            if (!rec.is_none()) {
                if (head(rec) < 0) {
                    true
                } else {
                    (xa_o2_cse_raw_struct_p(tp, typtbl)).is_none()
                }
            } else {
                let low = string_downcase(tp);
                let dkey = (if ((low.len() >= 5) &&
                    ((&low[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "data:")) { low } else { (if ((low.len() >= 7) &&
                    ((&low[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "struct:")) { concat("data:", (&low[7..low.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) } else { concat("data:", low) }) });
                xa_sb_has_p(dkey, stypes)
            }
        }
    }
}

/// Queries slot 8 of `ctxinfo` for whether the module defines any raw unboxed structs (conservative `t` if absent).
pub fn xa_o2_ctx_hasraw_p(ctxinfo: Val) -> Val {
    if (xa_list_len(ctxinfo) < 9) {
        true
    } else {
        (!(xa_nth_safe(8, ctxinfo)).is_none())
    }
}

/// Unary pure builtins (`*-len`, `car`/`cdr`, predicates, `fx-`) eligible for dominating `-O2` CSE.
pub fn xa_o2_cse_bi1_p(hn: Val) -> Val {
    xa_str_in(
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
}

/// Binary pure builtins and container reads (`at`/`vec-ref` on boxed types, `map-get`, `fx*`, comparisons)
/// eligible for `-O2` CSE.
pub fn xa_o2_cse_bi2_p(hn: Val, args: Val, rtenv: Val, mset: Val, ctxinfo: Val) -> Val {
    if (hn == "at") {
        let t0 = xa_o2_rw_infer_typ(head(args), rtenv, mset, ctxinfo);
        let hasraw = xa_o2_ctx_hasraw_p(ctxinfo);
        al_or(
            xa_str_in(t0, "str", "slice", "i32-vec", "u8-vec", "map"),
            || if ((t0 == "vec") && hasraw.is_none()) {
                true
            } else {
                xa_o2_cse_boxed_struct_or_adt_p(t0, nth(3, ctxinfo))
            }
        )
    } else if (hn == "vec-ref") {
        let t0 = xa_o2_rw_infer_typ(head(args), rtenv, mset, ctxinfo);
        let hasraw = xa_o2_ctx_hasraw_p(ctxinfo);
        if ((t0 == "vec") && hasraw.is_none()) {
            true
        } else {
            xa_o2_cse_boxed_struct_or_adt_p(t0, nth(3, ctxinfo))
        }
    } else {
        xa_str_in(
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
    }
}

/// Limits `-O2` CSE to scalar, pure non-allocating calls so a temporary cannot drop secondary values.
pub fn xa_o2_cse_op_ok_p(opname: Val, args: Val, argc: Val, oshad: Val, rtenv: Val, mset: Val, ctxinfo: Val) -> Val {
    if (ctxinfo.is_none() ||
        al_truthy(&(xa_o2_special_head_p(opname))) ||
        al_truthy(&(xa_o2_noncall_head_p(opname))) ||
        (!(xa_sb_has_p(opname, oshad)).is_none())) {
        None
    } else {
        let funs = nth(1, ctxinfo);
        let frec = xa_sb_get_val(opname, funs);
        if (!frec.is_none()) {
            if (!(argc == nth(1, frec))) {
                None
            } else if (xa_o2_funs_pure_raw_p(opname, funs, xa_nth_safe(6, ctxinfo), xa_nth_safe(7, ctxinfo), nth(2, ctxinfo))).is_none() {
                None
            } else {
                let noalloc0 = xa_nth_safe(5, ctxinfo);
                if al_truthy(&(xa_sb_has_p(opname, noalloc0))) {
                    xa_o2_function_single_ret_p(opname, funs, nth(7, ctxinfo), xa_nth_safe(9, ctxinfo))
                } else {
                    None
                }
            }
        } else if al_truthy(&(xa_o2_shadowed_p(opname, oshad))) {
            None
        } else {
            let binfo = xa_builtin_info(opname);
            if binfo.is_none() {
                None
            } else {
                let rng = xa_builtin_arity_range(opname, head(binfo));
                if ((argc < head(rng)) || ((tail(rng) >= 0) && (argc > tail(rng)))) {
                    None
                } else if (argc == 1) {
                    xa_o2_cse_bi1_p(opname)
                } else if (argc == 2) {
                    xa_o2_cse_bi2_p(opname, args, rtenv, mset, ctxinfo)
                } else {
                    ((argc == 3) && (opname == "bytes-find-byte"))
                }
            }
        }
    }
}

/// Validates that all arguments to a CSE candidate are unmutated lexical vars or simple literals and
/// collects watched names.
pub fn xa_o2_cse_args_info(args: Val, vname: Val, rtenv: Val, oshad: Val, mset: Val, globs: Val, watched: Val) -> Val {
    if args.is_none() {
        cons(true, watched)
    } else {
        let a = head(args);
        if (a.is_none() || stringp(a) || al_truthy(&(xa_o2_fixnum_lit_p(a)))) {
            let nw = if a.is_none() {
                (if (xa_sb_has_p("nil", oshad)).is_none() { cons("nil", watched) } else { None })
            } else {
                watched
            };
            if (a.is_none() && (!(xa_sb_has_p("nil", oshad)).is_none())) {
                None
            } else {
                xa_o2_cse_args_info(tail(args), vname, rtenv, oshad, mset, globs, nw)
            }
        } else if symbolp(a) {
            let nm = a.to_string();
            if (nm == "t") {
                if (!(xa_sb_has_p("t", oshad)).is_none()) {
                    None
                } else {
                    xa_o2_cse_args_info(tail(args), vname, rtenv, oshad, mset, globs, cons("t", watched))
                }
            } else if (nm == "nil") {
                if (!(xa_sb_has_p("nil", oshad)).is_none()) {
                    None
                } else {
                    xa_o2_cse_args_info(tail(args), vname, rtenv, oshad, mset, globs, cons("nil", watched))
                }
            } else if ((nm == vname) ||
                al_truthy(&(xa_o2_special_head_p(nm))) ||
                al_truthy(&(xa_o2_noncall_head_p(nm))) ||
                (!(xa_sb_has_p(nm, mset)).is_none())) {
                None
            } else if ((xa_sb_has_p(nm, rtenv)).is_none() || (!(xa_sb_get(string_downcase(nm), globs)).is_none())) {
                None
            } else {
                xa_o2_cse_args_info(tail(args), vname, rtenv, oshad, mset, globs, cons(nm, watched))
            }
        } else if (pairp(a) &&
            symbolp(head(a)) &&
            (head(a).to_string() == "quote") &&
            pairp(tail(a)) &&
            tail(tail(a)).is_none()) {
            let qv = nth(1, a);
            if (qv.is_none() || symbolp(qv) || stringp(qv) || al_truthy(&(xa_o2_fixnum_lit_p(qv)))) {
                xa_o2_cse_args_info(tail(args), vname, rtenv, oshad, mset, globs, watched)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Checks whether any sibling parallel `let` binding shadows one of a CSE candidate's watched names.
pub fn xa_o2_cse_other_binds_p(watched: Val, allb: Val, idx: Val, cur: Val) -> Val {
    if watched.is_none() {
        None
    } else if al_truthy(&(xa_o2_let_other_binds_p(allb, idx, cur, head(watched)))) {
        true
    } else {
        xa_o2_cse_other_binds_p(tail(watched), allb, idx, cur)
    }
}

/// Tests whether any variable or operator name in a CSE candidate's watched list is shadowed in `shad`.
pub fn xa_o2_cse_any_shad_p(watched: Val, shad: Val) -> Val {
    if watched.is_none() {
        None
    } else if (!(xa_sb_has_p(head(watched), shad)).is_none()) {
        true
    } else {
        xa_o2_cse_any_shad_p(tail(watched), shad)
    }
}

/// Queues `let*` RHSs and body for CSE occurrence search, stopping once a sequential binding shadows a watched name.
pub fn xa_o2_cse_push_letstar(bnds: Val, body: Val, shad: Val, stk: Val, watched: Val) -> Val {
    if bnds.is_none() {
        xa_push_exprs_with(shad, stk, body)
    } else {
        let b0 = head(bnds);
        let s1 = cons(cons(nth(1, b0), shad), stk);
        let nshad = xa_avl_put(xa_mac_bnd_var(b0).to_string(), true, shad);
        if al_truthy(&(xa_o2_cse_any_shad_p(watched, nshad))) {
            s1
        } else {
            xa_o2_cse_push_letstar(tail(bnds), body, nshad, s1, watched)
        }
    }
}

/// Explicit-stack scan checking whether a dominating CSE RHS expression recurs unshadowed in its scope.
pub fn xa_o2_cse_occurs_loop(stk: Val, rhs: Val, watched: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let expr = head(top);
        let shad = tail(top);
        if (pairp(expr).is_none() || al_truthy(&(xa_o2_cse_any_shad_p(watched, shad)))) {
            xa_o2_cse_occurs_loop(rem, rhs, watched)
        } else if al_truthy(&(xa_ast_equal_p(expr, rhs))) {
            true
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_o2_cse_occurs_loop(xa_push_exprs_with(shad, rem, expr), rhs, watched)
            } else {
                let hn = hd.to_string();
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_o2_cse_occurs_loop(rem, rhs, watched)
                } else if (hn == "let") {
                    let bnds = head(args);
                    let nshad = xa_sym_set_add_list(xa_o2_let_bnd_names(bnds, None), shad);
                    let s1 = xa_push_let_rhss(bnds, shad, rem);
                    let s2 = if al_truthy(&(xa_o2_cse_any_shad_p(watched, nshad))) {
                        s1
                    } else {
                        xa_push_exprs_with(nshad, s1, tail(args))
                    };
                    xa_o2_cse_occurs_loop(s2, rhs, watched)
                } else if (hn == "let*") {
                    xa_o2_cse_occurs_loop(xa_o2_cse_push_letstar(head(args), tail(args), shad, rem, watched), rhs, watched)
                } else if (hn == "mv-let") {
                    let nshad = xa_sym_set_add_list(head(args), shad);
                    let s1 = cons(cons(nth(1, args), shad), rem);
                    let s2 = if al_truthy(&(xa_o2_cse_any_shad_p(watched, nshad))) {
                        s1
                    } else {
                        xa_push_exprs_with(nshad, s1, tail(tail(args)))
                    };
                    xa_o2_cse_occurs_loop(s2, rhs, watched)
                } else if (hn == "lambda") {
                    let nshad = xa_sym_set_add_list(head(args), shad);
                    let s1 = if al_truthy(&(xa_o2_cse_any_shad_p(watched, nshad))) {
                        rem
                    } else {
                        xa_push_exprs_with(nshad, rem, tail(args))
                    };
                    xa_o2_cse_occurs_loop(s1, rhs, watched)
                } else if (hn == "cond") {
                    xa_o2_cse_occurs_loop(xa_push_cond_clauses(args, shad, rem), rhs, watched)
                } else if (hn == "case") {
                    xa_o2_cse_occurs_loop(cons(cons(head(args), shad), xa_push_case_clauses(tail(args), shad, rem)), rhs, watched)
                } else if (hn == "__xa_setq") {
                    xa_o2_cse_occurs_loop((if pairp(tail(args)) { cons(cons(nth(1, args), shad), rem) } else { rem }), rhs, watched)
                } else {
                    xa_o2_cse_occurs_loop(xa_push_exprs_with(shad, rem, args), rhs, watched)
                }
            }
        }
    }
}

/// Explicit-stack CSE list rewriter replacing repeated pure expressions with their dominating binding variable.
pub fn xa_o2_cse_rw_list(xs: Val, shad: Val, kstk: Val, rhs: Val, repl: Val, watched: Val) -> Val {
    if xs.is_none() {
        xa_o2_cse_rw_cont(None, kstk, rhs, repl, watched)
    } else {
        xa_o2_cse_rw_eval(head(xs), shad, cons(vec![0, None, tail(xs), shad], kstk), rhs, repl, watched)
    }
}

/// Explicit-stack CSE rewriter processing `case` clause bodies while skipping datum keys.
pub fn xa_o2_cse_rw_clauses(cls: Val, shad: Val, kstk: Val, rhs: Val, repl: Val, watched: Val) -> Val {
    if cls.is_none() {
        xa_o2_cse_rw_cont(None, kstk, rhs, repl, watched)
    } else {
        let cl0 = head(cls);
        xa_o2_cse_rw_list(tail(cl0), shad, cons(vec![4, None, tail(cls), head(cl0), shad], kstk), rhs, repl, watched)
    }
}

/// Explicit-stack CSE rewriter for `let*` stopping substitution once any watched name is shadowed.
pub fn xa_o2_cse_rw_letstar(bnds: Val, body: Val, shad: Val, kstk: Val, rhs: Val, repl: Val, watched: Val) -> Val {
    if bnds.is_none() {
        if al_truthy(&(xa_o2_cse_any_shad_p(watched, shad))) {
            xa_o2_cse_rw_cont(cons(sym("let*"), cons(None, body)), kstk, rhs, repl, watched)
        } else {
            xa_o2_cse_rw_list(body, shad, cons(vec![1, vec![sym("let*"), None]], kstk), rhs, repl, watched)
        }
    } else {
        let b0 = head(bnds);
        xa_o2_cse_rw_eval(nth(1, b0), shad, cons(vec![2, sym("let*"), None, tail(bnds), body, head(b0), shad, true], kstk), rhs, repl, watched)
    }
}

/// Explicit-stack `-O2` CSE rewriter substituting matching unshadowed subexpressions with the dominating
/// variable `repl`.
pub fn xa_o2_cse_rw_eval(expr: Val, shad: Val, kstk: Val, rhs: Val, repl: Val, watched: Val) -> Val {
    if (pairp(expr).is_none() || al_truthy(&(xa_o2_cse_any_shad_p(watched, shad)))) {
        xa_o2_cse_rw_cont(expr, kstk, rhs, repl, watched)
    } else if al_truthy(&(xa_ast_equal_p(expr, rhs))) {
        xa_o2_cse_rw_cont(repl, kstk, rhs, repl, watched)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd).is_none() {
            xa_o2_cse_rw_list(expr, shad, kstk, rhs, repl, watched)
        } else {
            let hn = hd.to_string();
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_o2_cse_rw_cont(expr, kstk, rhs, repl, watched)
            } else {
                xa_o2_cse_rw_form(hd, hn, args, shad, kstk, rhs, repl, watched)
            }
        }
    }
}

/// Special-form dispatcher for `-O2` CSE rewriting maintaining shadow sets across `let*`, `mv-let`,
/// `lambda`, and `case`.
pub fn xa_o2_cse_rw_form(hd: Val, hn: Val, args: Val, shad: Val, kstk: Val, rhs: Val, repl: Val, watched: Val) -> Val {
    if (hn == "let") {
        let bnds = head(args);
        if bnds.is_none() {
            xa_o2_cse_rw_list(tail(args), shad, cons(vec![1, vec![hd, None]], kstk), rhs, repl, watched)
        } else {
            let b0 = head(bnds);
            xa_o2_cse_rw_eval(nth(1, b0), shad, cons(vec![2, hd, None, tail(bnds), tail(args), head(b0), shad, None], kstk), rhs, repl, watched)
        }
    } else if (hn == "let*") {
        xa_o2_cse_rw_letstar(head(args), tail(args), shad, kstk, rhs, repl, watched)
    } else if (hn == "cond") {
        if args.is_none() {
            xa_o2_cse_rw_cont(vec![hd], kstk, rhs, repl, watched)
        } else {
            xa_o2_cse_rw_list(head(args), shad, cons(vec![3, None, tail(args), shad], cons(vec![1, vec![hd]], kstk)), rhs, repl, watched)
        }
    } else if (hn == "case") {
        xa_o2_cse_rw_eval(head(args), shad, cons(vec![5, hd, tail(args), shad], kstk), rhs, repl, watched)
    } else if (hn == "mv-let") {
        let vars = head(args);
        let nshad = xa_sym_set_add_list(vars, shad);
        xa_o2_cse_rw_eval(nth(1, args), shad, cons(vec![8, vars, tail(tail(args)), nshad], kstk), rhs, repl, watched)
    } else if (hn == "lambda") {
        let nshad = xa_sym_set_add_list(head(args), shad);
        if al_truthy(&(xa_o2_cse_any_shad_p(watched, nshad))) {
            xa_o2_cse_rw_cont(cons(hd, args), kstk, rhs, repl, watched)
        } else {
            xa_o2_cse_rw_list(tail(args), nshad, cons(vec![1, vec![hd, head(args)]], kstk), rhs, repl, watched)
        }
    } else if (hn == "__xa_setq") {
        xa_o2_cse_rw_list(tail(args), shad, cons(vec![1, vec![hd, head(args)]], kstk), rhs, repl, watched)
    } else {
        xa_o2_cse_rw_list(args, shad, cons(vec![1, vec![hd]], kstk), rhs, repl, watched)
    }
}

/// Continuation machine for `xa-o2-cse-rw-eval` rebuilding rewritten ASTs after CSE substitution.
pub fn xa_o2_cse_rw_cont(val: Val, kstk: Val, rhs: Val, repl: Val, watched: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_o2_cse_rw_cont(reverse(ndone), rem, rhs, repl, watched)
            } else {
                xa_o2_cse_rw_eval(head(todo), nth(3, fr), cons(vec![0, ndone, tail(todo), nth(3, fr)], rem), rhs, repl, watched)
            }
        } else if (kind == 1) {
            xa_o2_cse_rw_cont(xa_append_fast(nth(1, fr), val), rem, rhs, repl, watched)
        } else if (kind == 2) {
            let hd = nth(1, fr);
            let vsym = nth(5, fr);
            let ndone = cons(vec![vsym, val], nth(2, fr));
            let btodo = nth(3, fr);
            let body = nth(4, fr);
            let cshad = nth(6, fr);
            let isstar = nth(7, fr);
            let nshad = if al_truthy(&(isstar)) {
                xa_avl_put((xa_mac_bnd_var(vec![vsym, None])).to_string(), true, cshad)
            } else {
                cshad
            };
            if btodo.is_none() {
                let rbnds = reverse(ndone);
                let fshad = if al_truthy(&(isstar)) {
                    nshad
                } else {
                    xa_sym_set_add_list(xa_o2_let_bnd_names(rbnds, None), cshad)
                };
                if al_truthy(&(xa_o2_cse_any_shad_p(watched, fshad))) {
                    xa_o2_cse_rw_cont(cons(hd, cons(rbnds, body)), rem, rhs, repl, watched)
                } else {
                    xa_o2_cse_rw_list(body, fshad, cons(vec![1, vec![hd, rbnds]], rem), rhs, repl, watched)
                }
            } else {
                let bn = head(btodo);
                xa_o2_cse_rw_eval(nth(1, bn), nshad, cons(vec![2, hd, ndone, tail(btodo), body, head(bn), nshad, isstar], rem), rhs, repl, watched)
            }
        } else if (kind == 3) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_o2_cse_rw_cont(reverse(ndone), rem, rhs, repl, watched)
            } else {
                xa_o2_cse_rw_list(head(todo), nth(3, fr), cons(vec![3, ndone, tail(todo), nth(3, fr)], rem), rhs, repl, watched)
            }
        } else if (kind == 4) {
            let ncl = cons(nth(3, fr), val);
            let ndone = cons(ncl, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_o2_cse_rw_cont(reverse(ndone), rem, rhs, repl, watched)
            } else {
                let nxt = head(todo);
                xa_o2_cse_rw_list(tail(nxt), nth(4, fr), cons(vec![4, ndone, tail(todo), head(nxt), nth(4, fr)], rem), rhs, repl, watched)
            }
        } else if (kind == 5) {
            xa_o2_cse_rw_clauses(nth(2, fr), nth(3, fr), cons(vec![1, vec![nth(1, fr), val]], rem), rhs, repl, watched)
        } else {
            let vars = nth(1, fr);
            let body = nth(2, fr);
            let nshad = nth(3, fr);
            if al_truthy(&(xa_o2_cse_any_shad_p(watched, nshad))) {
                xa_o2_cse_rw_cont(cons(sym("mv-let"), cons(vars, cons(val, body))), rem, rhs, repl, watched)
            } else {
                xa_o2_cse_rw_list(body, nshad, cons(vec![1, vec![sym("mv-let"), vars, val]], rem), rhs, repl, watched)
            }
        }
    }
}

/// Attempts dominating CSE for one `let`/`let*` binding: checks eligibility, verifies recurrence, and
/// rewrites the scope.
pub fn xa_o2_try_cse_in(vname: Val, rhs: Val, scope: Val, allb: Val, idx: Val, isstar: Val, oshad: Val, rtenv: Val, mset: Val, globs: Val, ctxinfo: Val) -> Val {
    if ((vname == "nil") ||
        (vname == "t") ||
        (!(xa_sb_has_p(vname, mset)).is_none()) ||
        (!(xa_sb_get(string_downcase(vname), globs)).is_none())) {
        None
    } else if (pairp(rhs).is_none() || symbolp(head(rhs)).is_none()) {
        None
    } else {
        let opname = head(rhs).to_string();
        let args = tail(rhs);
        let argc = xa_list_len(args);
        if ((opname == vname) ||
            (xa_o2_cse_op_ok_p(opname, args, argc, oshad, rtenv, mset, ctxinfo)).is_none()) {
            None
        } else {
            let ai = xa_o2_cse_args_info(args, vname, rtenv, oshad, mset, globs, vec![vname, opname]);
            if ai.is_none() {
                None
            } else {
                let watched = tail(ai);
                if (isstar.is_none() && al_truthy(&(xa_o2_cse_other_binds_p(watched, allb, idx, 0)))) {
                    None
                } else if al_truthy(&(xa_o2_cse_occurs_loop(xa_push_exprs_with(None, None, scope), rhs, watched))) {
                    xa_o2_cse_rw_list(scope, None, None, rhs, string_to_symbol(vname), watched)
                } else {
                    None
                }
            }
        }
    }
}

/// Tests whether a binding RHS is a cheap constant (nil, fixnum, quoted sym) or unmutated lexical var safe
/// for copy propagation.
pub fn xa_o2_copy_prop_rhs_p(rhs: Val, vname: Val, mset: Val, globs: Val, tshad: Val, lex: Val) -> Val {
    if rhs.is_none() {
        true
    } else if al_truthy(&(xa_o2_fixnum_lit_p(rhs))) {
        true
    } else if (pairp(rhs) &&
        symbolp(head(rhs)) &&
        (head(rhs).to_string() == "quote") &&
        pairp(tail(rhs)) &&
        tail(tail(rhs)).is_none() &&
        symbolp(nth(1, rhs))) {
        true
    } else if symbolp(rhs) {
        let yn = rhs.to_string();
        if ((yn == "nil") || ((yn == "t") && tshad.is_none())) {
            true
        } else if ((yn == vname) || al_truthy(&(xa_o2_special_head_p(yn)))) {
            None
        } else {
            (
                (xa_sb_has_p(yn, mset)).is_none() &&
                ((xa_sb_get(string_downcase(yn), globs)).is_none() && (!(xa_sb_has_p(yn, lex)).is_none()))
            )
        }
    } else {
        None
    }
}

/// Recognizes core special-form heads that cannot be treated as ordinary variables or call targets in `-O2` rewrites.
pub fn xa_o2_special_head_p(hn: Val) -> Val {
    xa_str_in(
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
}

/// Extracts the variable name of a symbol copy-prop RHS (returning nil for `nil` or non-symbols) for capture checking.
pub fn xa_o2_copy_prop_sym_name(rhs: Val) -> Val {
    if symbolp(rhs) {
        let yn = rhs.to_string();
        if (yn == "nil") {
            None
        } else {
            yn
        }
    } else {
        None
    }
}

/// Names the `-O2` rewriter must never copy-propagate (ctxinfo slot 10): the function's `!T` parameters (from `utbl`)
/// and every `let`/`let*` binder initialized by a `(__xa_uniq base ...)` cast anywhere in its body (by name).
pub fn xa_o2_fn_uniq_names(fn_: Val, params: Val, body: Val, utbl: Val) -> Val {
    let uhit = (if utbl.is_none() { None } else { xa_uq_utbl_get(fn_, utbl) });
    let pu = (if (uhit.is_none() || tail(uhit).is_none()) { None } else { head(tail(uhit)) });
    xa_o2_uniq_binders_loop(vec![body], xa_o2_uniq_param_names(params, pu, None))
}

/// Adds every parameter whose `utbl` uniqueness slot is non-nil to the unique-name set.
pub fn xa_o2_uniq_param_names(params: Val, pu: Val, acc: Val) -> Val {
    if (params.is_none() || pu.is_none()) {
        acc
    } else {
        xa_o2_uniq_param_names(tail(params), tail(pu), (if head(pu).is_none() { acc } else { xa_avl_put(head(params).to_string(), true, acc) }))
    }
}

/// Recognize a compiler-internal `(__xa_uniq ...)` wrapper marking a uniquely owned FBIP value.
pub fn xa_uq_wrap_p(expr: Val) -> Val {
    (
        pairp(expr) &&
        (
            symbolp(head(expr)) &&
            ((head(expr).to_string() == "__xa_uniq") && (pairp(tail(expr)) && pairp(tail(tail(expr)))))
        )
    )
}

/// Adds the binders of a `let`/`let*` binding list whose initializer is a `(__xa_uniq <base> ...)` cast.
pub fn xa_o2_uniq_bnds_add(bnds: Val, acc: Val) -> Val {
    if pairp(bnds).is_none() {
        acc
    } else {
        let b = head(bnds);
        xa_o2_uniq_bnds_add(tail(bnds), if (pairp(b) &&
                pairp(tail(b)) &&
                al_truthy(&(xa_uq_wrap_p(nth(1, b)))) &&
                (!(nth(1, nth(1, b))).is_none())) {
            xa_avl_put(xa_mac_bnd_var(b).to_string(), true, acc)
        } else {
            acc
        })
    }
}

/// Explicit-stack walk collecting every unique (`__xa_uniq`-initialized) `let`/`let*` binder in a function body.
pub fn xa_o2_uniq_binders_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if pairp(x).is_none() {
            xa_o2_uniq_binders_loop(rem, acc)
        } else if (symbolp(head(x)) &&
            ((head(x).to_string() == "quote") || (head(x).to_string() == "__xa_vec_lit"))) {
            xa_o2_uniq_binders_loop(rem, acc)
        } else if (symbolp(head(x)) &&
            ((head(x).to_string() == "let") || (head(x).to_string() == "let*")) &&
            pairp(tail(x))) {
            xa_o2_uniq_binders_loop(cons(head(tail(x)), cons(tail(tail(x)), rem)), xa_o2_uniq_bnds_add(head(tail(x)), acc))
        } else {
            xa_o2_uniq_binders_loop(cons(head(x), cons(tail(x), rem)), acc)
        }
    }
}

/// Copy-propagating a unique variable would let every later use of its shared alias reach the consumed `!T`
/// value, which codegen still updates in place (`rt_fbip_*`), so such bindings are kept as real copies.
pub fn xa_o2_uniq_sym_p(rhs: Val, ctxinfo: Val) -> Val {
    if symbolp(rhs) {
        {
            let uset = xa_nth_safe(10, ctxinfo);
            ((!uset.is_none()) && (!(xa_sb_has_p(rhs.to_string(), uset)).is_none()))
        }
    } else {
        None
    }
}

/// Explicit-stack check ensuring a copy-propagated symbol `yn` is never shadowed or mutated inside the target scope.
pub fn xa_o2_var_not_bound_loop(stk: Val, yn: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let expr = head(stk);
        let rem = tail(stk);
        if pairp(expr).is_none() {
            xa_o2_var_not_bound_loop(rem, yn)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_o2_var_not_bound_loop(xa_rev_prepend(expr, rem), yn)
            } else {
                let hn = hd.to_string();
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_o2_var_not_bound_loop(rem, yn)
                } else if ((hn == "let") || (hn == "let*")) {
                    if al_truthy(&(xa_euv_bnds_has_p(head(args), yn))) {
                        None
                    } else {
                        xa_o2_var_not_bound_loop(xa_rev_prepend(tail(args), xa_push_mc_rhss(head(args), rem)), yn)
                    }
                } else if (hn == "mv-let") {
                    if al_truthy(&(xa_euv_sym_in_list_p(head(args), yn))) {
                        None
                    } else {
                        xa_o2_var_not_bound_loop(cons(nth(1, args), xa_rev_prepend(tail(tail(args)), rem)), yn)
                    }
                } else if (hn == "lambda") {
                    if al_truthy(&(xa_euv_sym_in_list_p(head(args), yn))) {
                        None
                    } else {
                        xa_o2_var_not_bound_loop(xa_rev_prepend(tail(args), rem), yn)
                    }
                } else if (hn == "cond") {
                    xa_o2_var_not_bound_loop(xa_leaf_cond_push(args, rem), yn)
                } else if (hn == "case") {
                    xa_o2_var_not_bound_loop(cons(head(args), xa_ref_scan_push_case(tail(args), rem)), yn)
                } else if (hn == "__xa_setq") {
                    if (pairp(args) && symbolp(head(args)) && (head(args).to_string() == yn)) {
                        None
                    } else {
                        xa_o2_var_not_bound_loop((if pairp(tail(args)) { cons(nth(1, args), rem) } else { rem }), yn)
                    }
                } else {
                    xa_o2_var_not_bound_loop(xa_rev_prepend(args, rem), yn)
                }
            }
        }
    }
}

/// Capture-avoidance guard verifying `yn` is neither rebound nor assigned anywhere in `exprs`.
pub fn xa_o2_var_not_bound_in_p(exprs: Val, yn: Val) -> Val {
    xa_o2_var_not_bound_loop(exprs, yn)
}

/// Explicit-stack list substitution helper for `-O2` copy propagation.
pub fn xa_o2_subst_list(xs: Val, shad: Val, kstk: Val, vname: Val, repl: Val) -> Val {
    if xs.is_none() {
        xa_o2_subst_cont(None, kstk, vname, repl)
    } else {
        xa_o2_subst_eval(head(xs), shad, cons(vec![0, None, tail(xs), shad], kstk), vname, repl)
    }
}

/// Explicit-stack substitution helper rewriting `case` clause bodies during `-O2` copy propagation.
pub fn xa_o2_subst_clauses(cls: Val, shad: Val, kstk: Val, vname: Val, repl: Val) -> Val {
    if cls.is_none() {
        xa_o2_subst_cont(None, kstk, vname, repl)
    } else {
        let cl0 = head(cls);
        xa_o2_subst_list(tail(cl0), shad, cons(vec![4, None, tail(cls), head(cl0), shad], kstk), vname, repl)
    }
}

/// Explicit-stack `let*` substitution helper tracking sequential shadowing during `-O2` copy propagation.
pub fn xa_o2_subst_letstar(bnds: Val, body: Val, shad: Val, kstk: Val, vname: Val, repl: Val) -> Val {
    if bnds.is_none() {
        xa_o2_subst_list(body, shad, cons(vec![1, vec![sym("let*"), None]], kstk), vname, repl)
    } else {
        let b0 = head(bnds);
        xa_o2_subst_eval(nth(1, b0), shad, cons(vec![2, sym("let*"), None, tail(bnds), body, head(b0), shad, true], kstk), vname, repl)
    }
}

/// Explicit-stack capture-avoiding variable substitution engine replacing unshadowed `vname` with `repl`.
pub fn xa_o2_subst_eval(expr: Val, shad: Val, kstk: Val, vname: Val, repl: Val) -> Val {
    if symbolp(expr) {
        if ((expr.to_string() == vname) && (xa_sb_has_p(vname, shad)).is_none()) {
            xa_o2_subst_cont(repl, kstk, vname, repl)
        } else {
            xa_o2_subst_cont(expr, kstk, vname, repl)
        }
    } else if pairp(expr).is_none() {
        xa_o2_subst_cont(expr, kstk, vname, repl)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd).is_none() {
            xa_o2_subst_list(expr, shad, kstk, vname, repl)
        } else {
            let hn = hd.to_string();
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_o2_subst_cont(expr, kstk, vname, repl)
            } else {
                xa_o2_subst_form(hd, hn, args, shad, kstk, vname, repl)
            }
        }
    }
}

/// Identifies control/internal heads (`if`, `progn`, `and`, `or`, `__xa_*`) that are never substituted as
/// call-position variables.
pub fn xa_o2_noncall_head_p(hn: Val) -> Val {
    al_or(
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
        || xa_internal_op_name_p(hn)
    )
}

/// Special-form dispatcher for `-O2` substitution; wraps call-head variable replacements in `(progn repl)`
/// to preserve call syntax.
pub fn xa_o2_subst_form(hd: Val, hn: Val, args: Val, shad: Val, kstk: Val, vname: Val, repl: Val) -> Val {
    if (hn == "let") {
        let bnds = head(args);
        if bnds.is_none() {
            xa_o2_subst_list(tail(args), shad, cons(vec![1, vec![hd, None]], kstk), vname, repl)
        } else {
            let b0 = head(bnds);
            xa_o2_subst_eval(nth(1, b0), shad, cons(vec![2, hd, None, tail(bnds), tail(args), head(b0), shad, None], kstk), vname, repl)
        }
    } else if (hn == "let*") {
        xa_o2_subst_letstar(head(args), tail(args), shad, kstk, vname, repl)
    } else if (hn == "cond") {
        if args.is_none() {
            xa_o2_subst_cont(vec![hd], kstk, vname, repl)
        } else {
            xa_o2_subst_list(head(args), shad, cons(vec![3, None, tail(args), shad], cons(vec![1, vec![hd]], kstk)), vname, repl)
        }
    } else if (hn == "case") {
        xa_o2_subst_eval(head(args), shad, cons(vec![5, hd, tail(args), shad], kstk), vname, repl)
    } else if (hn == "mv-let") {
        let vars = head(args);
        let nshad = xa_sym_set_add_list(vars, shad);
        xa_o2_subst_eval(nth(1, args), shad, cons(vec![8, vars, tail(tail(args)), nshad], kstk), vname, repl)
    } else if (hn == "lambda") {
        let nshad = xa_sym_set_add_list(head(args), shad);
        xa_o2_subst_list(tail(args), nshad, cons(vec![1, vec![hd, head(args)]], kstk), vname, repl)
    } else if (hn == "__xa_setq") {
        xa_o2_subst_list(tail(args), shad, cons(vec![1, vec![hd, head(args)]], kstk), vname, repl)
    } else {
        let operator = if ((hn == vname) &&
                (xa_sb_has_p(hn, shad)).is_none() &&
                xa_o2_special_head_p(hn).is_none() &&
                xa_o2_noncall_head_p(hn).is_none()) {
            vec![sym("progn"), repl]
        } else {
            hd
        };
        xa_o2_subst_list(args, shad, cons(vec![1, vec![operator]], kstk), vname, repl)
    }
}

/// Continuation handler for `xa-o2-subst-eval` rebuilding substituted lists, bindings, and clauses.
pub fn xa_o2_subst_cont(val: Val, kstk: Val, vname: Val, repl: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_o2_subst_cont(reverse(ndone), rem, vname, repl)
            } else {
                xa_o2_subst_eval(head(todo), nth(3, fr), cons(vec![0, ndone, tail(todo), nth(3, fr)], rem), vname, repl)
            }
        } else if (kind == 1) {
            xa_o2_subst_cont(xa_append_fast(nth(1, fr), val), rem, vname, repl)
        } else if (kind == 2) {
            let hd = nth(1, fr);
            let vsym = nth(5, fr);
            let ndone = cons(vec![vsym, val], nth(2, fr));
            let btodo = nth(3, fr);
            let body = nth(4, fr);
            let cshad = nth(6, fr);
            let isstar = nth(7, fr);
            let nshad = (if al_truthy(&(isstar)) { xa_avl_put(vsym.to_string(), true, cshad) } else { cshad });
            if btodo.is_none() {
                let rbnds = reverse(ndone);
                let fshad = if al_truthy(&(isstar)) {
                    nshad
                } else {
                    xa_sym_set_add_list(xa_let_bind_names(rbnds, None), cshad)
                };
                xa_o2_subst_list(body, fshad, cons(vec![1, vec![hd, rbnds]], rem), vname, repl)
            } else {
                let bn = head(btodo);
                xa_o2_subst_eval(nth(1, bn), nshad, cons(vec![2, hd, ndone, tail(btodo), body, head(bn), nshad, isstar], rem), vname, repl)
            }
        } else if (kind == 3) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_o2_subst_cont(reverse(ndone), rem, vname, repl)
            } else {
                xa_o2_subst_list(head(todo), nth(3, fr), cons(vec![3, ndone, tail(todo), nth(3, fr)], rem), vname, repl)
            }
        } else if (kind == 4) {
            let ncl = cons(nth(3, fr), val);
            let ndone = cons(ncl, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_o2_subst_cont(reverse(ndone), rem, vname, repl)
            } else {
                let nxt = head(todo);
                xa_o2_subst_list(tail(nxt), nth(4, fr), cons(vec![4, ndone, tail(todo), head(nxt), nth(4, fr)], rem), vname, repl)
            }
        } else if (kind == 5) {
            xa_o2_subst_clauses(nth(2, fr), nth(3, fr), cons(vec![1, vec![nth(1, fr), val]], rem), vname, repl)
        } else {
            xa_o2_subst_list(nth(2, fr), nth(3, fr), cons(vec![1, vec![sym("mv-let"), nth(1, fr), val]], rem), vname, repl)
        }
    }
}

/// Top-level entry point substituting `vname -> repl` across a list of expressions.
pub fn xa_o2_subst_exprs(exprs: Val, vname: Val, repl: Val) -> Val {
    xa_o2_subst_list(exprs, None, None, vname, repl)
}

/// Tests whether a binding list introduces a binding for `nm`.
pub fn xa_o2_bnd_names_has_p(bnds: Val, nm: Val) -> Val {
    if bnds.is_none() {
        None
    } else if (xa_mac_bnd_var(head(bnds)).to_string() == nm) {
        true
    } else {
        xa_o2_bnd_names_has_p(tail(bnds), nm)
    }
}

/// Extracts bound variable symbols from a `let`/`let*` binding list (handling typed binders via `xa-mac-bnd-var`).
pub fn xa_o2_let_bnd_names(bnds: Val, acc: Val) -> Val {
    if bnds.is_none() {
        reverse(acc)
    } else {
        xa_o2_let_bnd_names(tail(bnds), cons(xa_mac_bnd_var(head(bnds)), acc))
    }
}

/// Attempts `-O2` copy/constant propagation for a single parallel `let` binding, respecting shadowing and mutation.
pub fn xa_o2_try_copy_prop_let(vname: Val, rhs: Val, allb: Val, idx: Val, body: Val, mset: Val, globs: Val, tshad: Val, lex: Val) -> Val {
    if ((!(xa_sb_has_p(vname, mset)).is_none()) ||
        al_truthy(&(xa_o2_let_other_binds_p(allb, idx, 0, vname)))) {
        None
    } else if (xa_o2_copy_prop_rhs_p(rhs, vname, mset, globs, tshad, lex)).is_none() {
        None
    } else {
        let yn = xa_o2_copy_prop_sym_name(rhs);
        if (yn.is_none() ||
            ((xa_o2_let_other_binds_p(allb, idx, 0, yn)).is_none() &&
                al_truthy(&(xa_o2_var_not_bound_in_p(body, yn))))) {
            cons(true, xa_o2_subst_exprs(body, vname, rhs))
        } else {
            None
        }
    }
}

/// Attempts `-O2` copy/constant propagation for a `let*` binding into its remaining bindings and body.
pub fn xa_o2_try_copy_prop_letstar(vname: Val, rhs: Val, scope: Val, mset: Val, globs: Val, tshad: Val, lex: Val) -> Val {
    if (!(xa_sb_has_p(vname, mset)).is_none()) {
        None
    } else if (xa_o2_copy_prop_rhs_p(rhs, vname, mset, globs, tshad, lex)).is_none() {
        None
    } else {
        let yn = xa_o2_copy_prop_sym_name(rhs);
        if (yn.is_none() || al_truthy(&(xa_o2_var_not_bound_in_p(scope, yn)))) {
            cons(true, xa_o2_subst_exprs(scope, vname, rhs))
        } else {
            None
        }
    }
}

/// Verifies every binding RHS in a list satisfies `xa-o2-trapfree-pure-p`.
pub fn xa_o2_all_trapfree_pure_rhss_p(bnds: Val, shad: Val) -> Val {
    if bnds.is_none() {
        true
    } else {
        let b = head(bnds);
        if (pairp(b) && pairp(tail(b)) && al_truthy(&(xa_o2_trapfree_pure_p(nth(1, b), shad)))) {
            xa_o2_all_trapfree_pure_rhss_p(tail(bnds), shad)
        } else {
            None
        }
    }
}

/// Attempts `-O2` slice deforestation/sinking for `(v (slice s i j))`, prepending `__xa_slice_chk` unless
/// all paths check bounds.
pub fn xa_o2_try_sink_slice(vname: Val, rhs: Val, scope: Val, mset: Val, globs: Val, rhs_shad: Val, body_shad: Val) -> Val {
    if (!(xa_o2_shadowed_p("slice", rhs_shad)).is_none()) {
        None
    } else {
        let sl = xa_o2_slice_call_p(rhs);
        if sl.is_none() {
            None
        } else {
            let s = nth(0, sl);
            let i = nth(1, sl);
            let j = nth(2, sl);
            if (al_truthy(&(xa_o2_simple_imm_p(s, vname, mset, globs, rhs_shad))) &&
                al_truthy(&(xa_o2_simple_imm_p(i, vname, mset, globs, rhs_shad))) &&
                al_truthy(&(xa_o2_simple_imm_p(j, vname, mset, globs, rhs_shad)))) {
                let sn = xa_o2_imm_name(s);
                let in_ = xa_o2_imm_name(i);
                let jn = xa_o2_imm_name(j);
                let shads = cons(None, xa_avl_put(vname, true, body_shad));
                let sc = xa_o2_sc_seq(scope, cons(0, 1), shads, None, None, None, None, vname, sn, in_, jn);
                if ((!sc.is_none()) && (head(sc) <= 1)) {
                    let rw = xa_o2_srw_list(scope, shads, None, vname, s, i, j);
                    if (tail(sc) == 2) {
                        rw
                    } else {
                        cons(vec![sym("__xa_slice_chk"), s, i, j], rw)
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
    if ((!(xa_sb_has_p(nm, used)).is_none()) ||
        (!(xa_sb_has_p(nm, eshad)).is_none()) ||
        (!(xa_sb_get(nm, funs)).is_none()) ||
        (!(xa_sb_get(nm, globs)).is_none()) ||
        (!(xa_sb_get(string_downcase(nm), globs)).is_none())) {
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
        if (!(xa_o2_shadowed_p(hn, shad)).is_none()) {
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
    if (!(xa_sb_has_p(vname, mset)).is_none()) {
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
        let cv = if ((!(xa_sb_has_p(bnm, mset)).is_none()) || (xa_o2_bce_count_bnd(allb, bnm, 0) > 1)) {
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
        let bt = if (!(xa_sb_has_p(bnm, mset)).is_none()) {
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
        let ok = if ((!(xa_sb_has_p(bnm, mset)).is_none()) || (xa_o2_bce_count_bnd(allb, bnm, 0) > 1)) {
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
                let inm = (if al_truthy(&(isstar)) { (!(xa_sb_has_p(bnm, mset)).is_none()) } else { None });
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
        (!(xa_sb_has_p(head(names), tenv)).is_none())) {
        None
    } else {
        xa_o2_ctor_syms_unshad_tenv_p(tail(names), shad, tenv)
    }
}

/// Ensures none of the callee's own parameter names shadow the primitive ops used in its body.
pub fn xa_o2_ctor_no_param_collide_p(names: Val, params: Val) -> Val {
    if names.is_none() {
        true
    } else if (!(xa_o2_ctor_param_idx(string_to_symbol(head(names)), params, 0)).is_none()) {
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
            (!(xa_sb_has_p(a.to_string(), tenv)).is_none()) &&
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
        if (!(xa_sb_has_p(arg.to_string(), mset)).is_none()) {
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
        (!(xa_o2_shadowed_p(hn, shad)).is_none()) ||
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
    if (bnds.is_none() || (!(xa_sb_has_p("cdr", shad)).is_none())) {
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
        let nshad = xa_sym_set_add_list(xa_o2_let_bnd_names(bnds, None), shad);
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
    if ((!(xa_sb_has_p(hn, shad)).is_none()) || (!(xa_list_len(args) == 1))) {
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
                    let nshad = xa_sym_set_add_list(xa_o2_let_bnd_names(bnds, None), shad);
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
        (!(xa_sb_get("car", funs)).is_none()) ||
        (
            (!(xa_sb_get("cdr", funs)).is_none()) ||
            (
                (!(xa_sb_get("cons", funs)).is_none()) ||
                ((!(xa_sb_get("null", funs)).is_none()) || (!(xa_sb_get("pairp", funs)).is_none()))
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

/// Verifies an external argument expression allocates a fresh, unaliased vector (`vec`,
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
        if ((!(xa_sb_has_p(hn, shad)).is_none()) || (!(xa_sb_get(hn, funs)).is_none())) {
            None
        } else {
            let argc = xa_list_len(tail(uexpr));
            if (hn == "vec") {
                true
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
            } else if (argc == 3) {
                xa_str_in(
                    hn,
                    "i64-vec-set",
                    "vec-set",
                    "f64-vec-set",
                    "f64-vec-axpy",
                    "f32-vec-set",
                    "i32-vec-set",
                    "u8-vec-set"
                )
            } else {
                None
            }
        }
    }
}

/// Pushes a sequence onto the FBIP flat-vector linear-ownership stack, forwarding `tail` only to the last form.
pub fn xa_o2_vlin_push_seq(xs: Val, tail_2: Val, active: Val, shad: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else if tail(xs).is_none() {
        cons(vec![head(xs), tail_2, active, shad], stk)
    } else {
        xa_o2_vlin_push_seq(tail(xs), tail_2, active, shad, cons(vec![head(xs), None, active, shad], stk))
    }
}

/// Pushes non-tail expressions onto the FBIP flat-vector linear-ownership stack.
pub fn xa_o2_vlin_push_nontail(xs: Val, active: Val, shad: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_o2_vlin_push_nontail(tail(xs), active, shad, cons(vec![head(xs), None, active, shad], stk))
    }
}

/// Pushes all self-TCO arguments except flat-vector parameter `k` as non-tail non-escape checks.
pub fn xa_o2_vlin_push_other_args(args: Val, idx: Val, k: Val, active: Val, shad: Val, stk: Val) -> Val {
    if args.is_none() {
        stk
    } else if (idx == k) {
        xa_o2_vlin_push_other_args(tail(args), (idx + 1), k, active, shad, stk)
    } else {
        xa_o2_vlin_push_other_args(tail(args), (idx + 1), k, active, shad, cons(vec![head(args), None, active, shad], stk))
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
            let s1 = (if pairp(tail(cl)) { xa_o2_vlin_push_seq(tail(cl), tail_2, active, shad, stk) } else { stk });
            xa_o2_vlin_push_cond(tail(cls), tail_2, active, shad, cons(vec![head(cl), None, active, shad], s1))
        }
    }
}

/// Validates and pushes `case` clause bodies onto the FBIP flat-vector linearity stack.
pub fn xa_o2_vlin_push_case(cls: Val, tail_2: Val, active: Val, shad: Val, stk: Val) -> Val {
    if cls.is_none() {
        cons(true, stk)
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            None
        } else {
            xa_o2_vlin_push_case(tail(cls), tail_2, active, shad, xa_o2_vlin_push_seq(tail(cl), tail_2, active, shad, stk))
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
        cons(true, xa_o2_vlin_push_seq(lbody, tail_2, active, shad, rem))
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
    if ((!(xa_sb_has_p(hn, shad)).is_none()) || (!(xa_sb_get(hn, funs)).is_none())) {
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
        if ((!(xa_sb_has_p(op, shad)).is_none()) || (!(xa_sb_get(op, funs)).is_none())) {
            None
        } else if (!(xa_list_len(args) == 3)) {
            None
        } else if ((op == "i64-vec-set") ||
            (op == "vec-set") ||
            (op == "f64-vec-set") ||
            (op == "put") ||
            (op == "f32-vec-set") ||
            (op == "i32-vec-set") ||
            (op == "u8-vec-set")) {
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
                xa_o2_vlin_loop(xa_o2_vlin_push_nontail(expr, active, shad, rem), fname, arity, k, funs, has_reuse)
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
                        xa_o2_vlin_loop(xa_o2_vlin_push_nontail(args, None, shad, rem), fname, arity, k, funs, has_reuse)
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
                        xa_o2_vlin_loop(xa_o2_vlin_push_nontail(args, active, shad, rem), fname, arity, k, funs, has_reuse)
                    }
                } else if ((hn == "and") || (hn == "or") || (hn == "progn")) {
                    xa_o2_vlin_loop(xa_o2_vlin_push_seq(args, tail_2, active, shad, rem), fname, arity, k, funs, has_reuse)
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
                        let cr = xa_o2_vlin_push_case(tail(args), tail_2, active, shad, cons(vec![head(args), None, active, shad], rem));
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
                        let s1 = xa_o2_vlin_push_seq(tail(args), tail_2, nact, nshad, rem);
                        xa_o2_vlin_loop(xa_o2_vlin_push_nontail(xa_o2_collect_rhss(bnds, None), active, shad, s1), fname, arity, k, funs, has_reuse)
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
                        let s1 = xa_o2_vlin_push_seq(tail(tail(args)), tail_2, nact, nshad, rem);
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
                        xa_o2_vlin_loop(xa_o2_vlin_push_nontail(tail(args), None, nshad, rem), fname, arity, k, funs, has_reuse)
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
                                let s1 = xa_o2_vlin_push_other_args(args, 0, k, active, shad, rem);
                                let s2 = (if (kind == 0) { s1 } else { xa_o2_vlin_push_nontail(tail(akres), active, shad, s1) });
                                xa_o2_vlin_loop(s2, fname, arity, k, funs, nreuse)
                            }
                        }
                    } else {
                        xa_o2_vlin_loop(xa_o2_vlin_push_nontail(args, active, shad, rem), fname, arity, k, funs, has_reuse)
                    }
                }
            }
        }
    }
}

/// Verifies whether parameter `k` of a function satisfies FBIP flat-vector linear ownership across its body.
pub fn xa_o2_check_vlin_body(fname: Val, arity: Val, k: Val, pname: Val, params: Val, body: Val, funs: Val) -> Val {
    let shad0 = xa_sym_set_add_list(params, None);
    xa_o2_vlin_loop(xa_o2_vlin_push_seq(body, true, pname, shad0, None), fname, arity, k, funs, None)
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
                (!(xa_o2_vlin_self_arg_k(a0, pn, shad, xa_cmod_xcmfuns(mod_))).is_none()))) {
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
                xa_o2_vlin_scan_loop(xa_o2_rlin_push3(expr, shad, lshad, rem), curfn, mod_, tbl)
            } else {
                let __xar_case_k = hd;
                if __xar_case_k == sym("quote") {
                    xa_o2_vlin_scan_loop(rem, curfn, mod_, tbl)
                } else if __xar_case_k == sym("case") {
                    xa_o2_vlin_scan_loop(cons(vec![head(args), shad, lshad], xa_o2_rlin_push_case3(tail(args), shad, lshad, rem)), curfn, mod_, tbl)
                } else if __xar_case_k == sym("let") {
                    let bnds = head(args);
                    let s1 = xa_o2_rlin_push_rhss3(bnds, shad, lshad, rem);
                    let bnames = xa_o2_let_bnd_names(bnds, None);
                    let nshad = xa_sym_set_add_list(bnames, shad);
                    let nlshad = xa_sym_set_add_list(bnames, lshad);
                    xa_o2_vlin_scan_loop(xa_o2_rlin_push3(tail(args), nshad, nlshad, s1), curfn, mod_, tbl)
                } else if __xar_case_k == sym("let*") {
                    let res = xa_o2_rlin_scan_letstar(head(args), shad, lshad, rem);
                    xa_o2_vlin_scan_loop(xa_o2_rlin_push3(tail(args), nth(0, res), nth(1, res), nth(2, res)), curfn, mod_, tbl)
                } else if __xar_case_k == sym("mv-let") {
                    let s1 = cons(vec![nth(1, args), shad, lshad], rem);
                    let nshad = xa_sym_set_add_list(head(args), shad);
                    let nlshad = xa_sym_set_add_list(head(args), lshad);
                    xa_o2_vlin_scan_loop(xa_o2_rlin_push3(tail(tail(args)), nshad, nlshad, s1), curfn, mod_, tbl)
                } else if __xar_case_k == sym("lambda") {
                    let nshad = xa_sym_set_add_list(head(args), shad);
                    let nlshad = xa_sym_set_add_list(head(args), lshad);
                    xa_o2_vlin_scan_loop(xa_o2_rlin_push3(tail(args), nshad, nlshad, rem), curfn, mod_, tbl)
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
                            xa_o2_vlin_scan_loop(xa_o2_rlin_push3(args, shad, lshad, rem), curfn, mod_, tbl2)
                        }
                    } else {
                        let tbl2 = if (xa_sb_has_p(hn, shad)).is_none() {
                            xa_o2_vlin_record_call(hn, args, curfn, shad, lshad, mod_, tbl)
                        } else {
                            tbl
                        };
                        xa_o2_vlin_scan_loop(xa_o2_rlin_push3(args, shad, lshad, rem), curfn, mod_, tbl2)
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
            let stk0 = xa_o2_rlin_push3(body, shad0, None, None);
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

/// Extracts proven linear-ownership parameter name lists for called, non-escaped functions (shared by `vlin`
/// and `rlin`).
pub fn xa_o2_vlin_finalize(names: Val, funs: Val, rawtbl: Val, out: Val) -> Val {
    if names.is_none() {
        out
    } else {
        let fn_ = head(names);
        let hit = xa_sb_get(fn_, rawtbl);
        if hit.is_none() {
            xa_o2_vlin_finalize(tail(names), funs, rawtbl, out)
        } else {
            let ent = tail(hit);
            if ((nth(0, ent) == 1) && (nth(1, ent) == 0)) {
                let params = nth(2, tail(xa_sb_get(fn_, funs)));
                let pnames = xa_o2_lin_collect_names(params, nth(2, ent), None);
                if pnames.is_none() {
                    xa_o2_vlin_finalize(tail(names), funs, rawtbl, out)
                } else {
                    xa_o2_vlin_finalize(tail(names), funs, rawtbl, xa_sb_put(fn_, pnames, out))
                }
            } else {
                xa_o2_vlin_finalize(tail(names), funs, rawtbl, out)
            }
        }
    }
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
        if ((!(xa_sb_has_p(hn, shad)).is_none()) || (!(xa_sb_get(hn, funs)).is_none())) {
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
        (!(xa_sb_has_p(hn, shad)).is_none()) ||
        (!(xa_sb_get(hn, funs)).is_none())) {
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

/// Recognizes pass-through (`0`) or in-place updatable (`1`: `map-put`/`put`) self-TCO arguments for HAMT map FBIP.
pub fn xa_o2_mlin_self_arg_k(ak: Val, active: Val, shad: Val, funs: Val) -> Val {
    if al_truthy(&(xa_o2_is_var_p(ak, active))) {
        cons(0, None)
    } else if (pairp(ak).is_none() || symbolp(head(ak)).is_none()) {
        None
    } else {
        let op = head(ak).to_string();
        let args = tail(ak);
        if ((!(xa_sb_has_p(op, shad)).is_none()) || (!(xa_sb_get(op, funs)).is_none())) {
            None
        } else if (!(xa_list_len(args) == 3)) {
            None
        } else if (((op == "map-put") || (op == "put")) && al_truthy(&(xa_o2_is_var_p(head(args), active)))) {
            cons(1, vec![nth(1, args), nth(2, args)])
        } else {
            None
        }
    }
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
                                let s2 = (if (kind == 0) { s1 } else { xa_o2_mlin_push_nontail(tail(akres), active, shad, None, s1) });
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
                (!(xa_o2_mlin_self_arg_k(a0, pn, shad, xa_cmod_xcmfuns(mod_))).is_none()))) {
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
                xa_o2_mlin_scan_loop(xa_o2_rlin_push3(expr, shad, lshad, rem), curfn, mod_, tbl)
            } else {
                let hn = hd.to_string();
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_o2_mlin_scan_loop(rem, curfn, mod_, tbl)
                } else if (hn == "case") {
                    xa_o2_mlin_scan_loop(cons(vec![head(args), shad, lshad], xa_o2_rlin_push_case3(tail(args), shad, lshad, rem)), curfn, mod_, tbl)
                } else if (hn == "let") {
                    let bnds = head(args);
                    let s1 = xa_o2_rlin_push_rhss3(bnds, shad, lshad, rem);
                    let bnames = xa_o2_let_bnd_names(bnds, None);
                    let nshad = xa_sym_set_add_list(bnames, shad);
                    let nlshad = xa_sym_set_add_list(bnames, lshad);
                    xa_o2_mlin_scan_loop(xa_o2_rlin_push3(tail(args), nshad, nlshad, s1), curfn, mod_, tbl)
                } else if (hn == "let*") {
                    let res = xa_o2_rlin_scan_letstar(head(args), shad, lshad, rem);
                    xa_o2_mlin_scan_loop(xa_o2_rlin_push3(tail(args), nth(0, res), nth(1, res), nth(2, res)), curfn, mod_, tbl)
                } else if (hn == "mv-let") {
                    let s1 = cons(vec![nth(1, args), shad, lshad], rem);
                    let nshad = xa_sym_set_add_list(head(args), shad);
                    let nlshad = xa_sym_set_add_list(head(args), lshad);
                    xa_o2_mlin_scan_loop(xa_o2_rlin_push3(tail(tail(args)), nshad, nlshad, s1), curfn, mod_, tbl)
                } else if (hn == "lambda") {
                    let nshad = xa_sym_set_add_list(head(args), shad);
                    let nlshad = xa_sym_set_add_list(head(args), lshad);
                    xa_o2_mlin_scan_loop(xa_o2_rlin_push3(tail(args), nshad, nlshad, rem), curfn, mod_, tbl)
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
                    xa_o2_mlin_scan_loop(xa_o2_rlin_push3(args, shad, lshad, rem), curfn, mod_, tbl2)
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
            let stk0 = xa_o2_rlin_push3(body, shad0, None, None);
            let tbl2 = xa_o2_mlin_scan_loop(stk0, fn_, mod_, tbl);
            xa_o2_mlin_scan_defuns(tail(names), mod_, tbl2)
        }
    }
}

/// Extracts proven HAMT map linear-ownership parameter lists for called, non-escaped functions.
pub fn xa_o2_mlin_finalize(names: Val, funs: Val, rawtbl: Val, out: Val) -> Val {
    if names.is_none() {
        out
    } else {
        let fn_ = head(names);
        let hit = xa_sb_get(fn_, rawtbl);
        if hit.is_none() {
            xa_o2_mlin_finalize(tail(names), funs, rawtbl, out)
        } else {
            let ent = tail(hit);
            if ((nth(0, ent) == 1) && (nth(1, ent) == 0)) {
                let params = nth(2, tail(xa_sb_get(fn_, funs)));
                let pnames = xa_o2_lin_collect_names(params, nth(2, ent), None);
                if pnames.is_none() {
                    xa_o2_mlin_finalize(tail(names), funs, rawtbl, out)
                } else {
                    xa_o2_mlin_finalize(tail(names), funs, rawtbl, xa_sb_put(fn_, pnames, out))
                }
            } else {
                xa_o2_mlin_finalize(tail(names), funs, rawtbl, out)
            }
        }
    }
}

/// Disables FBIP in-place `reverse` analysis module-wide if any user function shadows `cons`, `reverse`,
/// `null`, `pairp`, `list`, or `values`.
pub fn xa_o2_rlin_ops_shadowed_p(funs: Val) -> Val {
    (
        (!(xa_sb_get("cons", funs)).is_none()) ||
        (
            (!(xa_sb_get("reverse", funs)).is_none()) ||
            (
                (!(xa_sb_get("null", funs)).is_none()) ||
                (
                    (!(xa_sb_get("pairp", funs)).is_none()) ||
                    ((!(xa_sb_get("list", funs)).is_none()) || (!(xa_sb_get("values", funs)).is_none()))
                )
            )
        )
    )
}

/// Pushes a sequence onto the FBIP `rlin` stack, passing `tail` only to the last expression.
pub fn xa_o2_rlin_push_seq(xs: Val, tail_2: Val, active: Val, shad: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else if tail(xs).is_none() {
        cons(vec![head(xs), tail_2, active, shad], stk)
    } else {
        xa_o2_rlin_push_seq(tail(xs), tail_2, active, shad, cons(vec![head(xs), None, active, shad], stk))
    }
}

/// Pushes non-tail expressions onto the FBIP `rlin` stack.
pub fn xa_o2_rlin_push_nontail(xs: Val, active: Val, shad: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_o2_rlin_push_nontail(tail(xs), active, shad, cons(vec![head(xs), None, active, shad], stk))
    }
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

/// Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP `rlin` stack.
pub fn xa_o2_rlin_push_cond(cls: Val, tail_2: Val, active: Val, shad: Val, stk: Val) -> Val {
    if cls.is_none() {
        cons(true, stk)
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            None
        } else {
            let s1 = (if pairp(tail(cl)) { xa_o2_rlin_push_seq(tail(cl), tail_2, active, shad, stk) } else { stk });
            xa_o2_rlin_push_cond(tail(cls), tail_2, active, shad, cons(vec![head(cl), None, active, shad], s1))
        }
    }
}

/// Validates and pushes `case` clause bodies onto the FBIP `rlin` stack.
pub fn xa_o2_rlin_push_case(cls: Val, tail_2: Val, active: Val, shad: Val, stk: Val) -> Val {
    if cls.is_none() {
        cons(true, stk)
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            None
        } else {
            xa_o2_rlin_push_case(tail(cls), tail_2, active, shad, xa_o2_rlin_push_seq(tail(cl), tail_2, active, shad, stk))
        }
    }
}

/// Sequentially queues `let*` RHSs and tracks shadowing of the active FBIP `rlin` accumulator.
pub fn xa_o2_rlin_letstar_step(bnds: Val, lbody: Val, tail_2: Val, active: Val, shad: Val, rem: Val) -> Val {
    if bnds.is_none() {
        cons(true, xa_o2_rlin_push_seq(lbody, tail_2, active, shad, rem))
    } else {
        let b0 = head(bnds);
        if (pairp(b0).is_none() || symbolp(head(b0)).is_none() || pairp(tail(b0)).is_none()) {
            None
        } else {
            let v0 = head(b0).to_string();
            let nact = (if (al_truthy(&(active)) && (v0 == active)) { None } else { active });
            let nshad = xa_avl_put(v0, true, shad);
            xa_o2_rlin_letstar_step(tail(bnds), lbody, tail_2, nact, nshad, cons(vec![nth(1, b0), None, active, shad], rem))
        }
    }
}

/// Recognizes `(cons elem active)` accumulator extension in a self-TCO call.
pub fn xa_o2_rlin_cons_of_p(expr: Val, active: Val, shad: Val) -> Val {
    if pairp(expr) {
        if symbolp(head(expr)) {
            if (head(expr).to_string() == "cons") {
                if (xa_sb_has_p("cons", shad)).is_none() {
                    (if (xa_list_len(tail(expr)) == 2) { xa_o2_is_var_p(nth(2, expr), active) } else { None })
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
                xa_o2_rlin_loop(xa_o2_rlin_push_nontail(expr, active, shad, rem), fname, arity, k, has_rev)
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
                    xa_o2_rlin_loop(xa_o2_rlin_push_seq(args, tail_2, active, shad, rem), fname, arity, k, has_rev)
                } else if (hn == "cond") {
                    let cr = xa_o2_rlin_push_cond(args, tail_2, active, shad, rem);
                    if cr.is_none() {
                        None
                    } else {
                        xa_o2_rlin_loop(tail(cr), fname, arity, k, has_rev)
                    }
                } else if (hn == "case") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else {
                        let cr = xa_o2_rlin_push_case(tail(args), tail_2, active, shad, cons(vec![head(args), None, active, shad], rem));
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
                        let bnames = xa_o2_let_bnd_names(bnds, None);
                        let nact = (if al_truthy(&(xa_euv_sym_in_list_p(bnames, active))) { None } else { active });
                        let nshad = xa_sym_set_add_list(bnames, shad);
                        let s1 = xa_o2_rlin_push_seq(tail(args), tail_2, nact, nshad, rem);
                        xa_o2_rlin_loop(xa_o2_rlin_push_nontail(xa_o2_collect_rhss(bnds, None), active, shad, s1), fname, arity, k, has_rev)
                    }
                } else if (hn == "let*") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else {
                        let lr = xa_o2_rlin_letstar_step(head(args), tail(args), tail_2, active, shad, rem);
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
                        let s1 = xa_o2_rlin_push_seq(tail(tail(args)), tail_2, nact, nshad, rem);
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
                            xa_o2_rlin_loop(xa_o2_rlin_push_nontail(tail(vr), active, shad, rem), fname, arity, k, true)
                        }
                    } else {
                        xa_o2_rlin_loop(xa_o2_rlin_push_nontail(args, active, shad, rem), fname, arity, k, has_rev)
                    }
                } else if ((hn == fname) && (xa_sb_has_p(hn, shad)).is_none()) {
                    if (tail_2.is_none() || (!(xa_list_len(args) == arity))) {
                        None
                    } else {
                        let ak = nth(k, args);
                        let others = xa_o2_rlin_other_args(args, 0, k, None);
                        if al_truthy(&(xa_o2_is_var_p(ak, active))) {
                            if al_truthy(&(xa_exprs_use_var_p(others, active))) {
                                None
                            } else {
                                xa_o2_rlin_loop(xa_o2_rlin_push_nontail(others, active, shad, rem), fname, arity, k, has_rev)
                            }
                        } else if al_truthy(&(xa_o2_rlin_cons_of_p(ak, active, shad))) {
                            let e = nth(1, ak);
                            if (al_truthy(&(xa_exprs_use_var_p(vec![e], active))) ||
                                al_truthy(&(xa_exprs_use_var_p(others, active)))) {
                                None
                            } else {
                                xa_o2_rlin_loop(xa_o2_rlin_push_nontail(cons(e, others), active, shad, rem), fname, arity, k, has_rev)
                            }
                        } else {
                            None
                        }
                    }
                } else {
                    xa_o2_rlin_loop(xa_o2_rlin_push_nontail(args, active, shad, rem), fname, arity, k, has_rev)
                }
            }
        }
    }
}

/// Verifies whether parameter `k` qualifies for FBIP in-place `reverse` across its function body.
pub fn xa_o2_check_rlin_body(fname: Val, arity: Val, k: Val, pname: Val, params: Val, body: Val) -> Val {
    let shad0 = xa_sym_set_add_list(params, None);
    xa_o2_rlin_loop(xa_o2_rlin_push_seq(body, true, pname, shad0, None), fname, arity, k, None)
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

/// Pushes expressions paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
pub fn xa_o2_rlin_push3(xs: Val, shad: Val, lshad: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_o2_rlin_push3(tail(xs), shad, lshad, cons(vec![head(xs), shad, lshad], stk))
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
            xa_o2_rlin_push_cond3(tail(cls), shad, lshad, xa_o2_rlin_push3(cl, shad, lshad, stk))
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
            xa_o2_rlin_push_case3(tail(cls), shad, lshad, xa_o2_rlin_push3(tail(cl), shad, lshad, stk))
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

/// Tests whether a self-call passes accumulator `pn` directly or via `(cons _ pn)`.
pub fn xa_o2_rlin_self_pass_p(arg: Val, pn: Val, shad: Val) -> Val {
    al_or(xa_o2_is_var_p(arg, pn), || xa_o2_rlin_cons_of_p(arg, pn, shad))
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
                xa_o2_rlin_scan_loop(xa_o2_rlin_push3(expr, shad, lshad, rem), curfn, mod_, tbl)
            } else {
                let hn = hd.to_string();
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_o2_rlin_scan_loop(rem, curfn, mod_, tbl)
                } else if (hn == "case") {
                    xa_o2_rlin_scan_loop(cons(vec![head(args), shad, lshad], xa_o2_rlin_push_case3(tail(args), shad, lshad, rem)), curfn, mod_, tbl)
                } else if (hn == "let") {
                    let bnds = head(args);
                    let s1 = xa_o2_rlin_push_rhss3(bnds, shad, lshad, rem);
                    let bnames = xa_o2_let_bnd_names(bnds, None);
                    let nshad = xa_sym_set_add_list(bnames, shad);
                    let nlshad = xa_sym_set_add_list(bnames, lshad);
                    xa_o2_rlin_scan_loop(xa_o2_rlin_push3(tail(args), nshad, nlshad, s1), curfn, mod_, tbl)
                } else if (hn == "let*") {
                    let res = xa_o2_rlin_scan_letstar(head(args), shad, lshad, rem);
                    xa_o2_rlin_scan_loop(xa_o2_rlin_push3(tail(args), nth(0, res), nth(1, res), nth(2, res)), curfn, mod_, tbl)
                } else if (hn == "mv-let") {
                    let s1 = cons(vec![nth(1, args), shad, lshad], rem);
                    let nshad = xa_sym_set_add_list(head(args), shad);
                    let nlshad = xa_sym_set_add_list(head(args), lshad);
                    xa_o2_rlin_scan_loop(xa_o2_rlin_push3(tail(tail(args)), nshad, nlshad, s1), curfn, mod_, tbl)
                } else if (hn == "lambda") {
                    let nshad = xa_sym_set_add_list(head(args), shad);
                    let nlshad = xa_sym_set_add_list(head(args), lshad);
                    xa_o2_rlin_scan_loop(xa_o2_rlin_push3(tail(args), nshad, nlshad, rem), curfn, mod_, tbl)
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
                    xa_o2_rlin_scan_loop(xa_o2_rlin_push3(args, shad, lshad, rem), curfn, mod_, tbl2)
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
            let stk0 = xa_o2_rlin_push3(body, shad0, None, None);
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

/// Scans all module functions to detect whether any raw unboxed struct is constructed.
pub fn xa_o2_has_raw_struct_defuns(names: Val, funs: Val) -> Val {
    if names.is_none() {
        None
    } else {
        let frec = tail(xa_sb_get(head(names), funs));
        if al_truthy(&(xa_o2_has_raw_struct_loop(nth(3, frec)))) {
            true
        } else {
            xa_o2_has_raw_struct_defuns(tail(names), funs)
        }
    }
}

/// Reports whether the module (or separate `.xao` build) may hold raw unboxed structs, guarding generic
/// `vec-ref` assumptions.
pub fn xa_o2_mod_has_raw_struct_p(mod_: Val) -> Val {
    if (xa_cmod_xcmobjpfx(mod_).len() > 0) {
        true
    } else {
        al_or(
            xa_o2_has_raw_struct_defuns(xa_cmod_xcmfunord(mod_), xa_cmod_xcmfuns(mod_)),
            || xa_o2_has_raw_struct_loop(xa_cmod_xcmtops(mod_))
        )
    }
}

/// Unary builtins guaranteed never to allocate heap memory or trigger GC.
pub fn xa_o2_noalloc_builtin1_p(hn: Val) -> Val {
    xa_str_in(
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
}

/// Binary builtins guaranteed never to allocate heap memory (limiting `vec-ref` to slot 0 tag reads where
/// boxing cannot occur).
pub fn xa_o2_noalloc_builtin2_p(hn: Val, args: Val, hasraw: Val) -> Val {
    if (hn == "vec-ref") {
        (nth(1, args) == 0)
    } else {
        xa_str_in(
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
    }
}

/// Dispatches non-allocating builtin checks by arity (1-arg, 2-arg, and 3-arg byte/u8-vec find).
pub fn xa_o2_noalloc_builtin_p(hn: Val, args: Val, hasraw: Val) -> Val {
    let argc = xa_list_len(args);
    if (argc == 1) {
        xa_o2_noalloc_builtin1_p(hn)
    } else if (argc == 2) {
        xa_o2_noalloc_builtin2_p(hn, args, hasraw)
    } else {
        if (argc == 3) {
            xa_str_in(hn, "bytes-find-byte", "u8-vec-find", "__xa_raw_f64_struct_p", "__xa_raw_i64_struct_p")
        } else {
            None
        }
    }
}

/// Validates and pushes all `cond` test and body expressions onto the `-O2` non-allocating checker stack.
pub fn xa_o2_noalloc_push_cond(cls: Val, shad: Val, stk: Val) -> Val {
    if cls.is_none() {
        cons(true, stk)
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            None
        } else {
            xa_o2_noalloc_push_cond(tail(cls), shad, xa_push_exprs_with(shad, stk, cl))
        }
    }
}

/// Validates and pushes all `case` clause bodies onto the `-O2` non-allocating checker stack.
pub fn xa_o2_noalloc_push_case(cls: Val, shad: Val, stk: Val) -> Val {
    if cls.is_none() {
        cons(true, stk)
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            None
        } else {
            xa_o2_noalloc_push_case(tail(cls), shad, xa_push_exprs_with(shad, stk, tail(cl)))
        }
    }
}

/// Sequentially pushes `let*` RHSs and extends `shad` for `-O2` non-allocating body analysis.
pub fn xa_o2_noalloc_letstar_step(bnds: Val, lbody: Val, shad: Val, rem: Val) -> Val {
    if bnds.is_none() {
        cons(true, xa_push_exprs_with(shad, rem, lbody))
    } else {
        let b0 = head(bnds);
        if (pairp(b0).is_none() || symbolp(head(b0)).is_none() || pairp(tail(b0)).is_none()) {
            None
        } else {
            let nshad = xa_avl_put(head(b0).to_string(), true, shad);
            xa_o2_noalloc_letstar_step(tail(bnds), lbody, nshad, cons(cons(nth(1, b0), shad), rem))
        }
    }
}

/// Explicit-stack verifier checking that every call in a function body is a non-allocating builtin or in `curset`.
pub fn xa_o2_noalloc_body_loop(stk: Val, funs: Val, curset: Val, hasraw: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let expr = head(top);
        let shad = tail(top);
        if pairp(expr).is_none() {
            xa_o2_noalloc_body_loop(rem, funs, curset, hasraw)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                None
            } else {
                let hn = hd.to_string();
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_o2_noalloc_body_loop(rem, funs, curset, hasraw)
                } else if ((hn == "if") ||
                    (hn == "progn") ||
                    (hn == "and") ||
                    (hn == "or") ||
                    (hn == "values") ||
                    (hn == "__xa_while")) {
                    xa_o2_noalloc_body_loop(xa_push_exprs_with(shad, rem, args), funs, curset, hasraw)
                } else if (hn == "cond") {
                    let cr = xa_o2_noalloc_push_cond(args, shad, rem);
                    if cr.is_none() {
                        None
                    } else {
                        xa_o2_noalloc_body_loop(tail(cr), funs, curset, hasraw)
                    }
                } else if (hn == "case") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else {
                        let cr = xa_o2_noalloc_push_case(tail(args), shad, cons(cons(head(args), shad), rem));
                        if cr.is_none() {
                            None
                        } else {
                            xa_o2_noalloc_body_loop(tail(cr), funs, curset, hasraw)
                        }
                    }
                } else if (hn == "let") {
                    if (pairp(args).is_none() ||
                        pairp(tail(args)).is_none() ||
                        xa_o2_vlin_let_bnds_ok_p(head(args)).is_none()) {
                        None
                    } else {
                        let bnds = head(args);
                        let s1 = xa_push_let_rhss(bnds, shad, rem);
                        let nshad = xa_sym_set_add_list(xa_o2_let_bnd_names(bnds, None), shad);
                        xa_o2_noalloc_body_loop(xa_push_exprs_with(nshad, s1, tail(args)), funs, curset, hasraw)
                    }
                } else if (hn == "let*") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        None
                    } else {
                        let lr = xa_o2_noalloc_letstar_step(head(args), tail(args), shad, rem);
                        if lr.is_none() {
                            None
                        } else {
                            xa_o2_noalloc_body_loop(tail(lr), funs, curset, hasraw)
                        }
                    }
                } else if (hn == "mv-let") {
                    if (pairp(args).is_none() ||
                        pairp(tail(args)).is_none() ||
                        pairp(tail(tail(args))).is_none() ||
                        xa_o2_sc_all_syms_p(head(args)).is_none()) {
                        None
                    } else {
                        let nshad = xa_sym_set_add_list(head(args), shad);
                        let s1 = xa_push_exprs_with(nshad, cons(cons(nth(1, args), shad), rem), tail(tail(args)));
                        xa_o2_noalloc_body_loop(s1, funs, curset, hasraw)
                    }
                } else if (hn == "__xa_setq") {
                    if (pairp(args).is_none() ||
                        symbolp(head(args)).is_none() ||
                        pairp(tail(args)).is_none() ||
                        (!tail(tail(args)).is_none())) {
                        None
                    } else {
                        xa_o2_noalloc_body_loop(cons(cons(nth(1, args), shad), rem), funs, curset, hasraw)
                    }
                } else if ((hn == "lambda") ||
                    (hn == "catch-return") ||
                    (hn == "return-val") ||
                    (hn == "funcall") ||
                    (hn == "apply")) {
                    None
                } else if (!(xa_sb_has_p(hn, shad)).is_none()) {
                    None
                } else {
                    let frec = xa_sb_get_val(hn, funs);
                    if (!frec.is_none()) {
                        if (!(xa_list_len(args) == nth(1, frec))) {
                            None
                        } else if curset.is_none() {
                            if ((!(head(frec) == 0)) && (!(nth(3, frec)).is_none())) {
                                xa_o2_noalloc_body_loop(xa_push_exprs_with(shad, rem, args), funs, curset, hasraw)
                            } else {
                                None
                            }
                        } else if al_truthy(&(xa_sb_has_p(hn, curset))) {
                            xa_o2_noalloc_body_loop(xa_push_exprs_with(shad, rem, args), funs, curset, hasraw)
                        } else {
                            None
                        }
                    } else if al_truthy(&(xa_o2_noalloc_builtin_p(hn, args, hasraw))) {
                        xa_o2_noalloc_body_loop(xa_push_exprs_with(shad, rem, args), funs, curset, hasraw)
                    } else {
                        None
                    }
                }
            }
        }
    }
}

/// Checks whether a function body performs zero heap allocations under the current candidate `noalloc` set.
pub fn xa_o2_noalloc_body_ok_p(params: Val, body: Val, funs: Val, curset: Val, hasraw: Val) -> Val {
    let shad0 = xa_sym_set_add_list(params, None);
    xa_o2_noalloc_body_loop(xa_push_exprs_with(shad0, None, body), funs, curset, hasraw)
}

/// Builds a per-function `(boxed cset mset)` cache table once for all non-empty function bodies in the module.
pub fn xa_o2_mres_build(names: Val, funs: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fn_ = head(names);
        let frec = xa_sb_get_val(fn_, funs);
        let body = (if frec.is_none() { None } else { nth(3, frec) });
        if body.is_none() {
            xa_o2_mres_build(tail(names), funs, acc)
        } else {
            xa_o2_mres_build(tail(names), funs, xa_sb_put(fn_, xa_analyze_fn_body_with(nth(2, frec), body), acc))
        }
    }
}

/// Optimistically seeds unmutated, uncaptured functions whose bodies use only non-allocating builtins and
/// direct user calls, reusing precomputed `mres-tbl` entries when available.
pub fn xa_o2_noalloc_seed_with(names: Val, funs: Val, hasraw: Val, mres_tbl: Val, cands: Val, candlist: Val) -> Val {
    if names.is_none() {
        cons(cands, candlist)
    } else {
        let fn_ = head(names);
        if (fn_.len() == 0) {
            xa_o2_noalloc_seed_with(tail(names), funs, hasraw, mres_tbl, cands, candlist)
        } else {
            let frec = xa_sb_get_val(fn_, funs);
            if ((head(frec) == 0) || (nth(3, frec)).is_none()) {
                xa_o2_noalloc_seed_with(tail(names), funs, hasraw, mres_tbl, cands, candlist)
            } else {
                let params = nth(2, frec);
                let body = nth(3, frec);
                let mhit = xa_sb_get_val(fn_, mres_tbl);
                let mres = (if (!mhit.is_none()) { mhit } else { xa_analyze_fn_body_with(params, body) });
                if (head(mres).is_none() &&
                    (nth(1, mres)).is_none() &&
                    al_truthy(&(xa_o2_noalloc_body_ok_p(params, body, funs, None, hasraw)))) {
                    xa_o2_noalloc_seed_with(tail(names), funs, hasraw, mres_tbl, xa_sb_put(fn_, true, cands), cons(fn_, candlist))
                } else {
                    xa_o2_noalloc_seed_with(tail(names), funs, hasraw, mres_tbl, cands, candlist)
                }
            }
        }
    }
}

/// Prunes any candidate function that calls a callee no longer in the `noalloc` set, tracking whether the set shrank.
pub fn xa_o2_noalloc_fixpt_step(todo: Val, funs: Val, curset: Val, hasraw: Val, nextset: Val, nextlist: Val, changed: Val) -> Val {
    if todo.is_none() {
        if al_truthy(&(changed)) {
            xa_o2_noalloc_fixpt(nextlist, funs, nextset, hasraw)
        } else {
            curset
        }
    } else {
        let fn_ = head(todo);
        let frec = xa_sb_get_val(fn_, funs);
        if al_truthy(&(xa_o2_noalloc_body_ok_p(nth(2, frec), nth(3, frec), funs, curset, hasraw))) {
            xa_o2_noalloc_fixpt_step(tail(todo), funs, curset, hasraw, xa_sb_put(fn_, true, nextset), cons(fn_, nextlist), changed)
        } else {
            xa_o2_noalloc_fixpt_step(tail(todo), funs, curset, hasraw, nextset, nextlist, true)
        }
    }
}

/// Greatest-fixpoint loop converging on the exact set of inter-procedurally non-allocating functions.
pub fn xa_o2_noalloc_fixpt(candlist: Val, funs: Val, curset: Val, hasraw: Val) -> Val {
    if candlist.is_none() {
        None
    } else {
        xa_o2_noalloc_fixpt_step(candlist, funs, curset, hasraw, None, None, None)
    }
}

/// Top-level `-O2` non-allocating function analysis (`noalloc`) reusing precomputed `mres-tbl` entries.
pub fn xa_o2_compute_noalloc_with(mod_: Val, hasraw: Val, mres_tbl: Val) -> Val {
    let sr = xa_o2_noalloc_seed_with(xa_cmod_xcmfunord(mod_), xa_cmod_xcmfuns(mod_), hasraw, mres_tbl, None, None);
    xa_o2_noalloc_fixpt(tail(sr), xa_cmod_xcmfuns(mod_), head(sr), hasraw)
}

/// Seeds pure, unmutated, uncaptured functions whose return types match their bodies into the totality worklist,
/// reusing precomputed `mres-tbl` entries when available.
pub fn xa_o2_total_seed_cands_with(names: Val, funs: Val, fncaps: Val, globs: Val, tfn: Val, ftypes: Val, stypes: Val, mres_tbl: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let fn_ = head(names);
        if (xa_o2_funs_pure_raw_p(fn_, funs, fncaps, globs, tfn)).is_none() {
            xa_o2_total_seed_cands_with(tail(names), funs, fncaps, globs, tfn, ftypes, stypes, mres_tbl, acc)
        } else {
            let frec = xa_sb_get_val(fn_, funs);
            let params = nth(2, frec);
            let body = nth(3, frec);
            if xa_proper_list_p(body).is_none() {
                xa_o2_total_seed_cands_with(tail(names), funs, fncaps, globs, tfn, ftypes, stypes, mres_tbl, acc)
            } else {
                let mhit = xa_sb_get_val(fn_, mres_tbl);
                let mres = (if (!mhit.is_none()) { mhit } else { xa_analyze_fn_body_with(params, body) });
                if ((!head(mres).is_none()) || (!(nth(1, mres)).is_none()) || (!(nth(2, mres)).is_none())) {
                    xa_o2_total_seed_cands_with(tail(names), funs, fncaps, globs, tfn, ftypes, stypes, mres_tbl, acc)
                } else {
                    let fhit = xa_sb_get_val(fn_, ftypes);
                    let ptypes = (if fhit.is_none() { None } else { head(fhit) });
                    let rtype = (if fhit.is_none() { 0 } else { tail(fhit) });
                    let tenv0 = xa_typ_env_bind_params(params, ptypes, None);
                    let retok = if (rtype.is_none() || (rtype == 0) || (rtype == "bool")) {
                        true
                    } else {
                        (xa_typ_infer_val(
                            xa_typ_last_expr(body),
                            tenv0,
                            vec![fn_, ftypes, stypes, nth(2, mres), sym("sound"), funs]
                        ) == rtype)
                    };
                    if retok.is_none() {
                        xa_o2_total_seed_cands_with(tail(names), funs, fncaps, globs, tfn, ftypes, stypes, mres_tbl, acc)
                    } else {
                        let lex0 = xa_sym_set_add_list(params, None);
                        let allowbig = xa_o2_raw_i64_ctor_body_p(fn_, body, vec![ftypes, stypes]);
                        let sfenv0 = xa_o2_sfenv_init_params(params, ptypes, allowbig, None, None);
                        xa_o2_total_seed_cands_with(tail(names), funs, fncaps, globs, tfn, ftypes, stypes, mres_tbl, cons(vec![fn_, body, lex0, tenv0, sfenv0, rtype], acc))
                    }
                }
            }
        }
    }
}

/// Build a lookup set of all candidate function names for monotonic upper-bound filtering before least-fixpoint iteration.
pub fn xa_o2_total_candset_loop(cands: Val, acc: Val) -> Val {
    if cands.is_none() {
        acc
    } else {
        xa_o2_total_candset_loop(tail(cands), xa_sb_put(nth(0, head(cands)), true, acc))
    }
}

/// Test whether one totality candidate is trap-free (and strict-fixnum if returning `i64`) under `tset`.
pub fn xa_o2_total_cand_ok_p(it: Val, tset: Val, funs: Val, ftypes: Val, stypes: Val, globs: Val) -> Val {
    let fn_ = nth(0, it);
    let body = nth(1, it);
    let lex0 = nth(2, it);
    let tenv0 = nth(3, it);
    let sfenv0 = nth(4, it);
    let rtype = nth(5, it);
    let tstate = vec![fn_, ftypes, stypes, None, sym("sound"), funs];
    if al_truthy(&(xa_o2_tf_loop(xa_o2_tf_push_xs(body, lex0, tenv0, sfenv0, None), tset, tstate, funs, ftypes, stypes, globs, None))) {
        if (!(rtype == 1)) {
            true
        } else {
            xa_o2_strict_fixnum_p(xa_typ_last_expr(body), sfenv0, lex0, tenv0, tstate, tset, globs)
        }
    } else {
        None
    }
}

/// Single-pass monotonic upper-bound pre-filter: excludes self-calls (via `tstate` `curfn`) and drops every
/// permanently-trapping or self-recursive candidate in one walk instead of up to 8 fixpoint rounds.
pub fn xa_o2_total_prefilter(cands: Val, candset: Val, funs: Val, ftypes: Val, stypes: Val, globs: Val, acc: Val) -> Val {
    if cands.is_none() {
        reverse(acc)
    } else {
        let it = head(cands);
        if al_truthy(&(xa_o2_total_cand_ok_p(it, candset, funs, ftypes, stypes, globs))) {
            xa_o2_total_prefilter(tail(cands), candset, funs, ftypes, stypes, globs, cons(it, acc))
        } else {
            xa_o2_total_prefilter(tail(cands), candset, funs, ftypes, stypes, globs, acc)
        }
    }
}

/// Promotes candidate functions whose bodies are provably trap-free (and strict-fixnum if returning `i64`)
/// into `totaltbl`.
pub fn xa_o2_total_round_step(todo: Val, curset: Val, funs: Val, ftypes: Val, stypes: Val, globs: Val, nextset: Val, remcands: Val, changed: Val) -> Val {
    if todo.is_none() {
        vec![changed, nextset, reverse(remcands)]
    } else {
        let it = head(todo);
        let fn_ = nth(0, it);
        if al_truthy(&(xa_o2_total_cand_ok_p(it, curset, funs, ftypes, stypes, globs))) {
            xa_o2_total_round_step(tail(todo), curset, funs, ftypes, stypes, globs, xa_sb_put(fn_, true, nextset), remcands, true)
        } else {
            xa_o2_total_round_step(tail(todo), curset, funs, ftypes, stypes, globs, nextset, cons(it, remcands), changed)
        }
    }
}

/// Least-fixpoint loop (up to 8 rounds) growing the set of inter-procedurally total, trap-free pure functions.
pub fn xa_o2_total_rounds(todo: Val, curset: Val, round: Val, funs: Val, ftypes: Val, stypes: Val, globs: Val) -> Val {
    if (todo.is_none() || (round >= 8)) {
        curset
    } else {
        let sr = xa_o2_total_round_step(todo, curset, funs, ftypes, stypes, globs, curset, None, None);
        if (nth(0, sr)).is_none() {
            nth(1, sr)
        } else {
            xa_o2_total_rounds(nth(2, sr), nth(1, sr), (round + 1), funs, ftypes, stypes, globs)
        }
    }
}

/// Top-level `-O2` totality analysis (`totaltbl`) using two-pass self-excluding monotonic upper-bound pre-filtering
/// before least-fixpoint rounds.
pub fn xa_o2_compute_totaltbl_with(mod_: Val, mres_tbl: Val) -> Val {
    let names = xa_cmod_xcmfunord(mod_);
    let funs = xa_cmod_xcmfuns(mod_);
    let globs = xa_cmod_xcmglobs(mod_);
    let tt = xa_cmod_typtbl(mod_);
    let ftypes = (if tt.is_none() { None } else { head(tt) });
    let stypes = (if tt.is_none() { None } else { head(tail(tt)) });
    let cands = xa_o2_total_seed_cands_with(names, funs, xa_cmod_fncaps(mod_), globs, xa_cmod_trace_fn(mod_), ftypes, stypes, mres_tbl, None);
    if cands.is_none() {
        None
    } else {
        let candset = xa_o2_total_candset_loop(cands, None);
        let viable1 = xa_o2_total_prefilter(cands, candset, funs, ftypes, stypes, globs, None);
        if viable1.is_none() {
            None
        } else {
            let candset2 = xa_o2_total_candset_loop(viable1, None);
            let viable2 = xa_o2_total_prefilter(viable1, candset2, funs, ftypes, stypes, globs, None);
            if viable2.is_none() {
                None
            } else {
                xa_o2_total_rounds(viable2, None, 0, funs, ftypes, stypes, globs)
            }
        }
    }
}

/// True iff no declared parameter type in `ptypes` carries a runtime guard: absent or `0` is `any`, and `bool`
/// accepts every value, so the compiled entry checks nothing.
pub fn xa_o2_ptypes_guard_free_p(ptypes: Val) -> Val {
    if ptypes.is_none() {
        true
    } else if (head(ptypes).is_none() || (head(ptypes) == 0) || (head(ptypes) == "bool")) {
        xa_o2_ptypes_guard_free_p(tail(ptypes))
    } else {
        None
    }
}

/// Restricts `totaltbl` to callees whose declared parameters carry no runtime guard. A `--no-typecheck` rewriter
/// runs without a type table, so it cannot match call arguments against parameter guards that every compiled
/// build still emits; a call to a guarded total function stays (its guard may trap) instead of being dropped.
pub fn xa_o2_total_guard_free(names: Val, totaltbl: Val, ftypes: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fn_ = head(names);
        let fhit = xa_sb_get_val(fn_, ftypes);
        let keep = if al_truthy(&(xa_sb_has_p(fn_, totaltbl))) {
            xa_o2_ptypes_guard_free_p((if fhit.is_none() { None } else { head(fhit) }))
        } else {
            None
        };
        xa_o2_total_guard_free(tail(names), totaltbl, ftypes, (if al_truthy(&(keep)) { xa_sb_put(fn_, true, acc) } else { acc }))
    }
}

/// Recognizes indexed container types (`str`, `vec`, typed numeric vecs, `slice`) tracked by `-O2`
/// bounds-check elimination.
pub fn xa_o2_bce_ctr_typ_p(tp: Val) -> Val {
    (
        (tp == "str") ||
        (
            (tp == "vec") ||
            (
                (tp == "i64-vec") ||
                (
                    (tp == "f64-vec") ||
                    ((tp == "f32-vec") || ((tp == "i32-vec") || ((tp == "u8-vec") || (tp == "slice"))))
                )
            )
        )
    )
}

/// Maps each length builtin to the container type whose length it returns (`"any"` for polymorphic `len`).
pub fn xa_o2_bce_len_op_typ(hn: Val) -> Val {
    if (hn == "len") {
        "any"
    } else if (hn == "string-length") {
        "str"
    } else if (hn == "vec-len") {
        "vec"
    } else if (hn == "i64-vec-len") {
        "i64-vec"
    } else if (hn == "f64-vec-len") {
        "f64-vec"
    } else if (hn == "f32-vec-len") {
        "f32-vec"
    } else if (hn == "i32-vec-len") {
        "i32-vec"
    } else if (hn == "u8-vec-len") {
        "u8-vec"
    } else if (hn == "slice-len") {
        "slice"
    } else {
        None
    }
}

/// Identifies length builtins (`*-len`, `string-length`, `map-len`) whose result is guaranteed `>= 0`.
pub fn xa_o2_bce_ge0_len_op_p(hn: Val) -> Val {
    ((!xa_o2_bce_len_op_typ(hn).is_none()) || (hn == "map-len"))
}

/// Verifies a builtin name is shadowed by neither local binders nor user function definitions during BCE.
pub fn xa_o2_bce_unshad_bi_p(hn: Val, shad: Val, funs: Val) -> Val {
    ((xa_sb_has_p(hn, shad)).is_none() && (xa_sb_has_p(hn, funs)).is_none())
}

/// Tests whether an AVL map entry exists and stores a non-nil boolean fact.
pub fn xa_o2_bce_avl_true(nm: Val, set_2: Val) -> Val {
    (!(xa_sb_get_val(nm, set_2)).is_none())
}

/// Removes a key from a BCE fact map if present and collapses an empty result back to `nil` to keep empty tables canonical.
pub fn xa_o2_bce_del_key(m: Val, nm: Val) -> Val {
    if m.is_none() {
        None
    } else if m.contains_key(nm) {
        let m2 = map_del(m, nm);
        if (m2.len() == 0) {
            None
        } else {
            m2
        }
    } else {
        m
    }
}

/// Extracts the shadowed-names AVL set from slot 0 of a BCE refinement environment (`benv`).
pub fn xa_o2_bce_env_shad(benv: Val) -> Val {
    nth(0, benv)
}

/// Extracts the local gradual type environment from slot 1 of a BCE environment (`benv`).
pub fn xa_o2_bce_env_tenv(benv: Val) -> Val {
    nth(1, benv)
}

/// Extracts the proven non-negative (`>= 0`) variable set from slot 2 of a BCE environment (`benv`).
pub fn xa_o2_bce_env_ge0(benv: Val) -> Val {
    nth(2, benv)
}

/// Extracts the `var <= (len ctr)` relation map from slot 3 of a BCE environment (`benv`).
pub fn xa_o2_bce_env_lelen(benv: Val) -> Val {
    nth(3, benv)
}

/// Extracts the strict upper-bound (`var < bnd`) map from slot 4 of a BCE environment (`benv`).
pub fn xa_o2_bce_env_ltbnd(benv: Val) -> Val {
    nth(4, benv)
}

/// Extracts the proven constant upper-bound (`var <= k`) map from slot 5 of a BCE environment (`benv`).
pub fn xa_o2_bce_env_maxk(benv: Val) -> Val {
    nth(5, benv)
}

/// Constructs a 6-slot BCE path-refinement environment `(shad tenv ge0 lelen ltbnd maxk)`.
pub fn xa_o2_bce_env_mk(shad: Val, tenv: Val, ge0: Val, lelen: Val, ltbnd: Val, maxk: Val) -> Val {
    vec![shad, tenv, ge0, lelen, ltbnd, maxk]
}

/// Maps container type predicates (`stringp`, `vecp`, `*-vecp`, `slicep`) to the container type they refine
/// on true paths.
pub fn xa_o2_bce_pred_typ(hn: Val) -> Val {
    if (hn == "stringp") {
        "str"
    } else if (hn == "vecp") {
        "vec"
    } else if (hn == "i64-vecp") {
        "i64-vec"
    } else if (hn == "f64p") {
        "f64"
    } else if (hn == "f64-vecp") {
        "f64-vec"
    } else if (hn == "f32-vecp") {
        "f32-vec"
    } else if (hn == "i32-vecp") {
        "i32-vec"
    } else if (hn == "u8-vecp") {
        "u8-vec"
    } else if (hn == "slicep") {
        "slice"
    } else {
        None
    }
}

/// Records a strict upper-bound relation `nm < bnd` (`('var . v)` or `('len . ctr)`) in `ltbnd`.
pub fn xa_o2_bce_add_ltbnd(nm: Val, bnd: Val, ltbnd: Val) -> Val {
    let cur = xa_sb_get_val(nm, ltbnd);
    xa_avl_put(nm, cons(bnd, cur), ltbnd)
}

/// Records that integer variable `nm <= (len vk)` in `lelen`, deduplicating container names.
pub fn xa_o2_bce_add_lelen(nm: Val, vk: Val, lelen: Val) -> Val {
    let cur = xa_sb_get_val(nm, lelen);
    if al_truthy(&(xa_str_in_list_p(vk, cur))) {
        lelen
    } else {
        xa_avl_put(nm, cons(vk, cur), lelen)
    }
}

/// Tightens a variable's proven constant upper bound `nm <= k` in `maxk` when `k` is within safe fixnum limits.
pub fn xa_o2_bce_add_maxk(nm: Val, k: Val, maxk: Val) -> Val {
    if (numberp(k).is_none() || (k < -1048576) || (k > 1000000000)) {
        maxk
    } else {
        let v = xa_sb_get_val(nm, maxk);
        if ((!v.is_none()) && numberp(v) && (v <= k)) {
            maxk
        } else {
            xa_avl_put(nm, k, maxk)
        }
    }
}

/// Normalizes comparison ops (`<`, `<=`, `>`, `>=`, `=`, and `fx*` variants) under branch truth polarity `wt`.
pub fn xa_o2_bce_cmp_op(hn: Val, wt: Val) -> Val {
    if ((hn == "fx<") || (hn == "<")) {
        if al_truthy(&(wt)) {
            sym("lt")
        } else {
            sym("ge")
        }
    } else if ((hn == "fx<=") || (hn == "<=")) {
        if al_truthy(&(wt)) {
            sym("le")
        } else {
            sym("gt")
        }
    } else if ((hn == "fx>") || (hn == ">")) {
        if al_truthy(&(wt)) {
            sym("gt")
        } else {
            sym("le")
        }
    } else if ((hn == "fx>=") || (hn == ">=")) {
        if al_truthy(&(wt)) {
            sym("ge")
        } else {
            sym("lt")
        }
    } else if (al_truthy(&(wt)) && ((hn == "fx=") || (hn == "="))) {
        sym("eq")
    } else {
        None
    }
}

/// Tests whether a comparison builtin is a fixnum-only `fx*` comparison (which also refines operands to `i64`).
pub fn xa_o2_bce_fx_cmp_op_p(hn: Val) -> Val {
    ((hn == "fx<") || ((hn == "fx<=") || ((hn == "fx>") || ((hn == "fx>=") || (hn == "fx=")))))
}

/// Checks whether a variable is already proven to be a fixnum (via `tenv=1` or membership in `ge0`).
pub fn xa_o2_bce_known_fix_p(nm: Val, benv: Val) -> Val {
    if (xa_typ_env_get(nm, xa_o2_bce_env_tenv(benv)) == 1) {
        true
    } else {
        xa_o2_bce_avl_true(nm, xa_o2_bce_env_ge0(benv))
    }
}

/// Recognizes an unshadowed `(<len-op> ctr)` call on an unmutated variable and returns `(ctr-type . var-name)`.
pub fn xa_o2_bce_len_call_var(expr: Val, shad: Val, funs: Val, mset: Val) -> Val {
    if (pairp(expr) && symbolp(head(expr)) && pairp(tail(expr)) && tail(tail(expr)).is_none()) {
        let hn = head(expr).to_string();
        let a0 = nth(1, expr);
        let ltp = xa_o2_bce_len_op_typ(hn);
        if ((!ltp.is_none()) &&
            al_truthy(&(xa_o2_bce_unshad_bi_p(hn, shad, funs))) &&
            symbolp(a0) &&
            (!(a0.to_string() == "t")) &&
            (!(a0.to_string() == "nil")) &&
            (xa_sb_has_p(a0.to_string(), mset)).is_none()) {
            cons(ltp, a0.to_string())
        } else {
            None
        }
    } else {
        None
    }
}

/// Path-refines `benv` from an `e1 < e2` or `e1 <= e2` fact (deriving `ge0`, `maxk`, `lelen`, and `ltbnd`
/// including `len - k`).
pub fn xa_o2_bce_narrow_cmp_lt(cop: Val, isfx: Val, e1: Val, e2: Val, benv: Val, funs: Val, mset: Val) -> Val {
    let shad = xa_o2_bce_env_shad(benv);
    let tenv = xa_o2_bce_env_tenv(benv);
    let ge0 = xa_o2_bce_env_ge0(benv);
    let lelen = xa_o2_bce_env_lelen(benv);
    let ltbnd = xa_o2_bce_env_ltbnd(benv);
    let maxk = xa_o2_bce_env_maxk(benv);
    if (numberp(e1) && al_truthy(&(xa_fixnum_fits(e1)))) {
        if (symbolp(e2) && (xa_sb_has_p(e2.to_string(), mset)).is_none()) {
            let nm2 = e2.to_string();
            let ntenv2 = (if al_truthy(&(isfx)) { xa_avl_put(nm2, 1, tenv) } else { tenv });
            let nge2 = if ((al_truthy(&(isfx)) || al_truthy(&(xa_o2_bce_known_fix_p(nm2, benv)))) &&
                    ((al_eq(cop, sym("lt")) && (e1 >= -1)) || (al_eq(cop, sym("le")) && (e1 >= 0)))) {
                xa_avl_put(nm2, true, ge0)
            } else {
                ge0
            };
            xa_o2_bce_env_mk(shad, ntenv2, nge2, lelen, ltbnd, maxk)
        } else {
            benv
        }
    } else if (symbolp(e1).is_none() || (!(xa_sb_has_p(e1.to_string(), mset)).is_none())) {
        benv
    } else {
        let nm = e1.to_string();
        let ntenv = (if al_truthy(&(isfx)) { xa_avl_put(nm, 1, tenv) } else { tenv });
        let isfix = (if al_truthy(&(isfx)) { isfx } else { xa_o2_bce_known_fix_p(nm, benv) });
        if (numberp(e2) && al_truthy(&(xa_fixnum_fits(e2)))) {
            let ub = (if al_eq(cop, sym("lt")) { (e2 - 1) } else { e2 });
            xa_o2_bce_env_mk(shad, ntenv, ge0, lelen, ltbnd, (if al_truthy(&(isfix)) { xa_o2_bce_add_maxk(nm, ub, maxk) } else { maxk }))
        } else if symbolp(e2) {
            let nltb = if (xa_sb_has_p(e2.to_string(), mset)).is_none() {
                xa_o2_bce_add_ltbnd(nm, cons(sym("var"), e2.to_string()), ltbnd)
            } else {
                ltbnd
            };
            xa_o2_bce_env_mk(shad, ntenv, ge0, lelen, nltb, maxk)
        } else {
            let lc = xa_o2_bce_len_call_var(e2, shad, funs, mset);
            if (!lc.is_none()) {
                let nlel = (if al_truthy(&(isfix)) { xa_o2_bce_add_lelen(nm, tail(lc), lelen) } else { lelen });
                xa_o2_bce_env_mk(shad, ntenv, ge0, nlel, xa_o2_bce_add_ltbnd(nm, cons(sym("len"), tail(lc)), ltbnd), maxk)
            } else if (pairp(e2) && symbolp(head(e2)) && (xa_list_len(tail(e2)) == 2)) {
                let rhn = head(e2).to_string();
                if (((rhn == "fx-") || (rhn == "-")) && al_truthy(&(xa_o2_bce_unshad_bi_p(rhn, shad, funs)))) {
                    let ra0 = nth(1, e2);
                    let rk = nth(2, e2);
                    if (numberp(rk) && (rk >= 0) && al_truthy(&(xa_fixnum_fits(rk)))) {
                        let rlc = xa_o2_bce_len_call_var(ra0, shad, funs, mset);
                        if (!rlc.is_none()) {
                            let nlel = (if al_truthy(&(isfix)) { xa_o2_bce_add_lelen(nm, tail(rlc), lelen) } else { lelen });
                            xa_o2_bce_env_mk(shad, ntenv, ge0, nlel, xa_o2_bce_add_ltbnd(nm, cons(sym("len"), tail(rlc)), ltbnd), maxk)
                        } else if (symbolp(ra0) &&
                            (xa_sb_has_p(ra0.to_string(), mset)).is_none() &&
                            al_truthy(&(xa_o2_bce_avl_true(ra0.to_string(), ge0)))) {
                            xa_o2_bce_env_mk(shad, ntenv, ge0, lelen, xa_o2_bce_add_ltbnd(nm, cons(sym("var"), ra0.to_string()), ltbnd), maxk)
                        } else {
                            xa_o2_bce_env_mk(shad, ntenv, ge0, lelen, ltbnd, maxk)
                        }
                    } else {
                        xa_o2_bce_env_mk(shad, ntenv, ge0, lelen, ltbnd, maxk)
                    }
                } else {
                    xa_o2_bce_env_mk(shad, ntenv, ge0, lelen, ltbnd, maxk)
                }
            } else {
                xa_o2_bce_env_mk(shad, ntenv, ge0, lelen, ltbnd, maxk)
            }
        }
    }
}

/// Path-refines `benv` from an `e1 = e2` equality against a non-negative constant or container `(len ctr)`.
pub fn xa_o2_bce_narrow_cmp_eq(isfx: Val, e1: Val, e2: Val, benv: Val, funs: Val, mset: Val) -> Val {
    let shad = xa_o2_bce_env_shad(benv);
    let tenv = xa_o2_bce_env_tenv(benv);
    let ge0 = xa_o2_bce_env_ge0(benv);
    let lelen = xa_o2_bce_env_lelen(benv);
    let maxk = xa_o2_bce_env_maxk(benv);
    if (symbolp(e1) &&
        (xa_sb_has_p(e1.to_string(), mset)).is_none() &&
        numberp(e2) &&
        (e2 >= 0) &&
        al_truthy(&(xa_fixnum_fits(e2)))) {
        let nm = e1.to_string();
        let ntenv = (if al_truthy(&(isfx)) { xa_avl_put(nm, 1, tenv) } else { tenv });
        if (al_truthy(&(isfx)) || al_truthy(&(xa_o2_bce_known_fix_p(nm, benv)))) {
            xa_o2_bce_env_mk(shad, ntenv, xa_avl_put(nm, true, ge0), lelen, xa_o2_bce_env_ltbnd(benv), xa_o2_bce_add_maxk(nm, e2, maxk))
        } else {
            benv
        }
    } else if (symbolp(e2) &&
        (xa_sb_has_p(e2.to_string(), mset)).is_none() &&
        numberp(e1) &&
        (e1 >= 0) &&
        al_truthy(&(xa_fixnum_fits(e1)))) {
        let nm = e2.to_string();
        let ntenv = (if al_truthy(&(isfx)) { xa_avl_put(nm, 1, tenv) } else { tenv });
        if (al_truthy(&(isfx)) || al_truthy(&(xa_o2_bce_known_fix_p(nm, benv)))) {
            xa_o2_bce_env_mk(shad, ntenv, xa_avl_put(nm, true, ge0), lelen, xa_o2_bce_env_ltbnd(benv), xa_o2_bce_add_maxk(nm, e1, maxk))
        } else {
            benv
        }
    } else {
        let lc2 = if (symbolp(e1) && (xa_sb_has_p(e1.to_string(), mset)).is_none()) {
            xa_o2_bce_len_call_var(e2, shad, funs, mset)
        } else {
            None
        };
        if (!lc2.is_none()) {
            let nm = e1.to_string();
            let ntenv = (if al_truthy(&(isfx)) { xa_avl_put(nm, 1, tenv) } else { tenv });
            if (al_truthy(&(isfx)) || al_truthy(&(xa_o2_bce_known_fix_p(nm, benv)))) {
                xa_o2_bce_env_mk(shad, ntenv, xa_avl_put(nm, true, ge0), xa_o2_bce_add_lelen(nm, tail(lc2), lelen), xa_o2_bce_env_ltbnd(benv), maxk)
            } else {
                benv
            }
        } else {
            let lc1 = if (symbolp(e2) && (xa_sb_has_p(e2.to_string(), mset)).is_none()) {
                xa_o2_bce_len_call_var(e1, shad, funs, mset)
            } else {
                None
            };
            if (!lc1.is_none()) {
                let nm = e2.to_string();
                let ntenv = (if al_truthy(&(isfx)) { xa_avl_put(nm, 1, tenv) } else { tenv });
                if (al_truthy(&(isfx)) || al_truthy(&(xa_o2_bce_known_fix_p(nm, benv)))) {
                    xa_o2_bce_env_mk(shad, ntenv, xa_avl_put(nm, true, ge0), xa_o2_bce_add_lelen(nm, tail(lc1), lelen), xa_o2_bce_env_ltbnd(benv), maxk)
                } else {
                    benv
                }
            } else {
                benv
            }
        }
    }
}

/// Pushes sub-conditions tagged with truth polarity `wt` onto the BCE branch-refinement worklist.
pub fn xa_o2_bce_narrow_push(xs: Val, wt: Val, wl: Val) -> Val {
    if xs.is_none() {
        wl
    } else {
        xa_o2_bce_narrow_push(tail(xs), wt, cons(cons(head(xs), wt), wl))
    }
}

/// Explicit-stack path-refiner propagating `and`/`or`/`not`, container predicates, and integer comparisons into `benv`.
pub fn xa_o2_bce_narrow_loop(wl: Val, benv: Val, funs: Val, mset: Val) -> Val {
    if wl.is_none() {
        benv
    } else {
        let it = head(wl);
        let rem = tail(wl);
        let e = head(it);
        let wt = tail(it);
        if (pairp(e).is_none() || symbolp(head(e)).is_none()) {
            xa_o2_bce_narrow_loop(rem, benv, funs, mset)
        } else {
            let hn = head(e).to_string();
            let args = tail(e);
            let shad = xa_o2_bce_env_shad(benv);
            if (al_truthy(&(wt)) && (hn == "and")) {
                xa_o2_bce_narrow_loop(xa_o2_bce_narrow_push(reverse(args), true, rem), benv, funs, mset)
            } else if (wt.is_none() && (hn == "or")) {
                xa_o2_bce_narrow_loop(xa_o2_bce_narrow_push(reverse(args), None, rem), benv, funs, mset)
            } else if (((hn == "not") || (hn == "null")) &&
                pairp(args) &&
                tail(args).is_none() &&
                al_truthy(&(xa_o2_bce_unshad_bi_p(hn, shad, funs)))) {
                xa_o2_bce_narrow_loop(cons(cons(head(args), wt.is_none()), rem), benv, funs, mset)
            } else if (xa_o2_bce_unshad_bi_p(hn, shad, funs)).is_none() {
                xa_o2_bce_narrow_loop(rem, benv, funs, mset)
            } else {
                let pt = if (al_truthy(&(wt)) && pairp(args) && tail(args).is_none()) {
                    xa_o2_bce_pred_typ(hn)
                } else {
                    None
                };
                if ((!pt.is_none()) &&
                    symbolp(head(args)) &&
                    (xa_sb_has_p(head(args).to_string(), mset)).is_none()) {
                    let nbenv = xa_o2_bce_env_mk(shad, xa_avl_put(head(args).to_string(), pt, xa_o2_bce_env_tenv(benv)), xa_o2_bce_env_ge0(benv), xa_o2_bce_env_lelen(benv), xa_o2_bce_env_ltbnd(benv), xa_o2_bce_env_maxk(benv));
                    xa_o2_bce_narrow_loop(rem, nbenv, funs, mset)
                } else if (xa_list_len(args) == 2) {
                    let cop = xa_o2_bce_cmp_op(hn, wt);
                    if cop.is_none() {
                        xa_o2_bce_narrow_loop(rem, benv, funs, mset)
                    } else {
                        let isfx = xa_o2_bce_fx_cmp_op_p(hn);
                        let nbenv = (if (al_eq(cop, sym("lt")) || al_eq(cop, sym("le"))) { xa_o2_bce_narrow_cmp_lt(cop, isfx, head(args), nth(1, args), benv, funs, mset) } else { (if al_eq(cop, sym("gt")) { xa_o2_bce_narrow_cmp_lt(sym("lt"), isfx, nth(1, args), head(args), benv, funs, mset) } else { (if al_eq(cop, sym("ge")) { xa_o2_bce_narrow_cmp_lt(sym("le"), isfx, nth(1, args), head(args), benv, funs, mset) } else { xa_o2_bce_narrow_cmp_eq(isfx, head(args), nth(1, args), benv, funs, mset) }) }) });
                        xa_o2_bce_narrow_loop(rem, nbenv, funs, mset)
                    }
                } else {
                    xa_o2_bce_narrow_loop(rem, benv, funs, mset)
                }
            }
        }
    }
}

/// Refines `benv` along the true (`wt=t`) or false (`wt=nil`) branch of a condition expression `tst`.
pub fn xa_o2_bce_narrow(tst: Val, wt: Val, benv: Val, funs: Val, mset: Val) -> Val {
    xa_o2_bce_narrow_loop(vec![cons(tst, wt)], benv, funs, mset)
}

/// Checks whether a variable has an upper bound (`lelen`, `maxk`, or `ltbnd`) preventing `i + k` fixnum overflow.
pub fn xa_o2_bce_var_bounded_p(nm: Val, benv: Val) -> Val {
    if (al_truthy(&(xa_o2_bce_avl_true(nm, xa_o2_bce_env_lelen(benv)))) ||
        al_truthy(&(xa_o2_bce_avl_true(nm, xa_o2_bce_env_maxk(benv))))) {
        true
    } else {
        let hit = xa_avl_get(nm, xa_o2_bce_env_ltbnd(benv));
        if (hit.is_none() || tail(hit).is_none()) {
            None
        } else {
            xa_o2_bce_ltbnd_bounded_p(tail(hit), benv)
        }
    }
}

/// Checks whether any `ltbnd` target of a variable is a container length or itself upper-bounded in `lelen`/`maxk`.
pub fn xa_o2_bce_ltbnd_bounded_p(bnds: Val, benv: Val) -> Val {
    if bnds.is_none() {
        None
    } else {
        let b = head(bnds);
        if al_eq(head(b), sym("len")) {
            true
        } else {
            let bnm = tail(b);
            if (al_truthy(&(xa_o2_bce_avl_true(bnm, xa_o2_bce_env_lelen(benv)))) ||
                al_truthy(&(xa_o2_bce_avl_true(bnm, xa_o2_bce_env_maxk(benv))))) {
                true
            } else {
                xa_o2_bce_ltbnd_bounded_p(tail(bnds), benv)
            }
        }
    }
}

/// Checks whether an operand is bounded above (safe fixnum constant, bounded variable, or length call) so `+
/// k` cannot overflow.
pub fn xa_o2_bce_expr_bounded_p(expr: Val, benv: Val, funs: Val, mset: Val) -> Val {
    if numberp(expr) {
        (if al_truthy(&(xa_fixnum_fits(expr))) { (expr <= 1000000000000) } else { None })
    } else if symbolp(expr) {
        xa_o2_bce_var_bounded_p(expr.to_string(), benv)
    } else if (pairp(expr) && symbolp(head(expr)) && pairp(tail(expr)) && tail(tail(expr)).is_none()) {
        let hn = head(expr).to_string();
        if al_truthy(&(xa_o2_bce_ge0_len_op_p(hn))) {
            xa_o2_bce_unshad_bi_p(hn, xa_o2_bce_env_shad(benv), funs)
        } else {
            None
        }
    } else {
        None
    }
}

/// Proves `(+ a k) >= 0` without fixnum overflow when `a` is non-negative/bounded and `0 <= k <= 1024`.
pub fn xa_o2_bce_add_ge0_pair_p(a: Val, k: Val, benv: Val, funs: Val, mset: Val) -> Val {
    if (numberp(k).is_none() || (k < 0) || xa_fixnum_fits(k).is_none()) {
        None
    } else if numberp(a) {
        if (a >= 0) {
            if al_truthy(&(xa_fixnum_fits(a))) {
                {
                    let s = (a + k);
                    (if (s >= 0) { xa_fixnum_fits(s) } else { None })
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        if (k <= 1024) {
            if al_truthy(&(xa_o2_bce_expr_bounded_p(a, benv, funs, mset))) {
                (if symbolp(a) { xa_o2_bce_avl_true(a.to_string(), xa_o2_bce_env_ge0(benv)) } else { pairp(a) })
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Proves an argument expression is statically `>= 0` (non-negative constant, `ge0` var, length call, or
/// bounded `a + k`).
pub fn xa_o2_bce_arg_ge0_p(expr: Val, benv: Val, funs: Val, mset: Val) -> Val {
    if numberp(expr) {
        (if (expr >= 0) { xa_fixnum_fits(expr) } else { None })
    } else if symbolp(expr) {
        xa_o2_bce_avl_true(expr.to_string(), xa_o2_bce_env_ge0(benv))
    } else if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
        None
    } else {
        let hn = head(expr).to_string();
        let args = tail(expr);
        let argc = xa_list_len(args);
        if (xa_o2_bce_unshad_bi_p(hn, xa_o2_bce_env_shad(benv), funs)).is_none() {
            None
        } else if (argc == 1) {
            xa_o2_bce_ge0_len_op_p(hn)
        } else if ((argc == 2) && ((hn == "fx+") || (hn == "+"))) {
            al_or(
                xa_o2_bce_add_ge0_pair_p(head(args), nth(1, args), benv, funs, mset),
                || xa_o2_bce_add_ge0_pair_p(nth(1, args), head(args), benv, funs, mset)
            )
        } else {
            None
        }
    }
}

/// Collects `(ctr-type . ctr-var)` pairs proving `expr <= (len ctr)` (handling `(len v)`, `lelen` vars, and `x - c`).
pub fn xa_o2_bce_expr_lelen_pairs(expr: Val, benv: Val, funs: Val, mset: Val) -> Val {
    let lc = xa_o2_bce_len_call_var(expr, xa_o2_bce_env_shad(benv), funs, mset);
    if (!lc.is_none()) {
        vec![lc]
    } else if symbolp(expr) {
        let hit = xa_avl_get(expr.to_string(), xa_o2_bce_env_lelen(benv));
        if hit.is_none() {
            None
        } else {
            xa_o2_bce_wrap_any_vars(tail(hit), None)
        }
    } else if (pairp(expr) && symbolp(head(expr)) && (xa_list_len(tail(expr)) == 2)) {
        let hn = head(expr).to_string();
        if (((hn == "fx-") || (hn == "-")) &&
            al_truthy(&(xa_o2_bce_unshad_bi_p(hn, xa_o2_bce_env_shad(benv), funs)))) {
            let c = nth(2, expr);
            if (numberp(c) && (c >= 0) && (c <= 1024)) {
                let a0 = nth(1, expr);
                let lc0 = xa_o2_bce_len_call_var(a0, xa_o2_bce_env_shad(benv), funs, mset);
                if (!lc0.is_none()) {
                    vec![lc0]
                } else if symbolp(a0) {
                    let hit = xa_avl_get(a0.to_string(), xa_o2_bce_env_lelen(benv));
                    if ((!hit.is_none()) && al_truthy(&(xa_o2_bce_avl_true(a0.to_string(), xa_o2_bce_env_ge0(benv))))) {
                        xa_o2_bce_wrap_any_vars(tail(hit), None)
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

/// Wraps bare container variable names as `("any" . var)` pairs for uniform `lelen` matching.
pub fn xa_o2_bce_wrap_any_vars(vs: Val, acc: Val) -> Val {
    if vs.is_none() {
        acc
    } else {
        xa_o2_bce_wrap_any_vars(tail(vs), cons(cons("any", head(vs)), acc))
    }
}

/// Verifies an argument's `lelen` proof matches container argument `vnm` and confirms `vnm` has a valid
/// indexed container type.
pub fn xa_o2_bce_lelen_match_vk_p(pairs: Val, vnm: Val, pt_k: Val, tenv: Val) -> Val {
    if pairs.is_none() {
        None
    } else {
        let p = head(pairs);
        let ltp = head(p);
        let lvn = tail(p);
        if (lvn == vnm) {
            if al_truthy(&(xa_o2_bce_ctr_typ_p(pt_k))) {
                true
            } else if ((!(ltp == "any")) && al_truthy(&(xa_o2_bce_ctr_typ_p(ltp)))) {
                true
            } else {
                let thit = xa_avl_get(vnm, tenv);
                (if (!thit.is_none()) { xa_o2_bce_ctr_typ_p(tail(thit)) } else { None })
            }
        } else {
            xa_o2_bce_lelen_match_vk_p(tail(pairs), vnm, pt_k, tenv)
        }
    }
}

/// Builds an AVL set of shadowed variable names to purge stale relational BCE facts.
pub fn xa_o2_bce_names_to_set(names: Val, acc: Val) -> Val {
    if (names.is_none() || pairp(names).is_none()) {
        acc
    } else {
        let x = head(names);
        let nacc = (if symbolp(x) { xa_avl_put(x.to_string(), true, acc) } else { (if stringp(x) { xa_avl_put(x, true, acc) } else { acc }) });
        xa_o2_bce_names_to_set(tail(names), nacc)
    }
}

/// Removes shadowed container variable names from one variable's `lelen` target list.
pub fn xa_o2_bce_filter_lelen_vals(vs: Val, badset: Val, acc: Val) -> Val {
    if vs.is_none() {
        reverse(acc)
    } else {
        let v = head(vs);
        xa_o2_bce_filter_lelen_vals(tail(vs), badset, (if (xa_sb_has_p(v, badset)).is_none() { cons(v, acc) } else { acc }))
    }
}

/// Removes bounds referencing shadowed variables from one variable's `ltbnd` target list.
pub fn xa_o2_bce_filter_ltbnd_vals(bs: Val, badset: Val, acc: Val) -> Val {
    if bs.is_none() {
        reverse(acc)
    } else {
        let b = head(bs);
        xa_o2_bce_filter_ltbnd_vals(tail(bs), badset, (if (xa_sb_has_p(tail(b), badset)).is_none() { cons(b, acc) } else { acc }))
    }
}

/// Prunes invalidated variables from each key's `ltbnd` or `lelen` fact list in a BCE map, dropping keys whose entries empty out.
pub fn xa_o2_bce_purge_keys(ks: Val, tr: Val, islt: Val, badset: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        let val = tr.get(k);
        if val.is_none() {
            xa_o2_bce_purge_keys(tail(ks), tr, islt, badset, acc)
        } else {
            let fval = if al_truthy(&(islt)) {
                xa_o2_bce_filter_ltbnd_vals(val, badset, None)
            } else {
                xa_o2_bce_filter_lelen_vals(val, badset, None)
            };
            let nacc = (if (fval == val) { acc } else { (if fval.is_none() { xa_o2_bce_del_key(acc, k) } else { xa_avl_put(k, fval, acc) }) });
            xa_o2_bce_purge_keys(tail(ks), tr, islt, badset, nacc)
        }
    }
}

/// Purges all relational `lelen`/`ltbnd` facts targeting any variable in `names` when those names are rebound.
pub fn xa_o2_bce_purge_targets_benv(names: Val, benv: Val) -> Val {
    let olel = xa_o2_bce_env_lelen(benv);
    let oltb = xa_o2_bce_env_ltbnd(benv);
    if (olel.is_none() && oltb.is_none()) {
        benv
    } else {
        let badset = xa_o2_bce_names_to_set(names, None);
        if badset.is_none() {
            benv
        } else {
            let nlel = if olel.is_none() {
                None
            } else {
                xa_o2_bce_purge_keys(map_keys(olel), olel, None, badset, olel)
            };
            let nltb = if oltb.is_none() {
                None
            } else {
                xa_o2_bce_purge_keys(map_keys(oltb), oltb, true, badset, oltb)
            };
            if (al_eq(nlel, olel) && al_eq(nltb, oltb)) {
                benv
            } else {
                xa_o2_bce_env_mk(xa_o2_bce_env_shad(benv), xa_o2_bce_env_tenv(benv), xa_o2_bce_env_ge0(benv), nlel, nltb, xa_o2_bce_env_maxk(benv))
            }
        }
    }
}

/// Clears all direct `tenv`/`ge0`/`lelen`/`ltbnd`/`maxk` facts for newly bound/shadowed variable names in `benv`.
pub fn xa_o2_bce_clear_names_benv(names: Val, benv: Val) -> Val {
    if (names.is_none() || pairp(names).is_none()) {
        benv
    } else {
        let x = head(names);
        let nm = (if symbolp(x) { x.to_string() } else { (if stringp(x) { x } else { None }) });
        if nm.is_none() {
            xa_o2_bce_clear_names_benv(tail(names), benv)
        } else {
            let nshad = xa_avl_put(nm, true, xa_o2_bce_env_shad(benv));
            let ntenv = xa_avl_put(nm, 0, xa_o2_bce_env_tenv(benv));
            let nge0 = xa_o2_bce_del_key(xa_o2_bce_env_ge0(benv), nm);
            let nlel = xa_o2_bce_del_key(xa_o2_bce_env_lelen(benv), nm);
            let nltb = xa_o2_bce_del_key(xa_o2_bce_env_ltbnd(benv), nm);
            let nmx = xa_o2_bce_del_key(xa_o2_bce_env_maxk(benv), nm);
            xa_o2_bce_clear_names_benv(tail(names), xa_o2_bce_env_mk(nshad, ntenv, nge0, nlel, nltb, nmx))
        }
    }
}

/// Soundly updates `benv` on lexical rebinding by clearing direct facts and purging relational bounds on shadowed names.
pub fn xa_o2_bce_shadow_names_benv(names: Val, mset: Val, benv: Val) -> Val {
    xa_o2_bce_purge_targets_benv(names, xa_o2_bce_clear_names_benv(names, benv))
}

/// Propagates gradual type, `ge0`, `lelen`, `ltbnd`, and `maxk` facts from an unmutated `let`/`let*` RHS
/// into `cur-benv`.
pub fn xa_o2_bce_bind_one_fact(vn: Val, rhs: Val, outer_benv: Val, cur_benv: Val, tstate: Val, funs: Val, mset: Val) -> Val {
    if (!(xa_sb_has_p(vn, mset)).is_none()) {
        cur_benv
    } else {
        let rt = xa_typ_infer_val(rhs, xa_o2_bce_env_tenv(outer_benv), tstate);
        let ntenv = xa_avl_put(vn, rt, xa_o2_bce_env_tenv(cur_benv));
        let nge0 = if al_truthy(&(xa_o2_bce_arg_ge0_p(rhs, outer_benv, funs, mset))) {
            xa_avl_put(vn, true, xa_o2_bce_env_ge0(cur_benv))
        } else {
            xa_o2_bce_env_ge0(cur_benv)
        };
        let ps = xa_o2_bce_expr_lelen_pairs(rhs, outer_benv, funs, mset);
        let nlel = xa_o2_bce_add_lelen_list(vn, ps, xa_o2_bce_env_lelen(cur_benv));
        let nltb = if (symbolp(rhs) && (xa_sb_has_p(rhs.to_string(), mset)).is_none()) {
            {
                let rhit = xa_avl_get(rhs.to_string(), xa_o2_bce_env_ltbnd(outer_benv));
                if (rhit.is_none() || tail(rhit).is_none()) {
                    xa_o2_bce_env_ltbnd(cur_benv)
                } else {
                    xa_avl_put(vn, tail(rhit), xa_o2_bce_env_ltbnd(cur_benv))
                }
            }
        } else {
            xa_o2_bce_env_ltbnd(cur_benv)
        };
        let nmx = (if (numberp(rhs) && al_truthy(&(xa_fixnum_fits(rhs)))) { xa_o2_bce_add_maxk(vn, rhs, xa_o2_bce_env_maxk(cur_benv)) } else { (if (symbolp(rhs) && (xa_sb_has_p(rhs.to_string(), mset)).is_none()) { {
            let mhit = xa_avl_get(rhs.to_string(), xa_o2_bce_env_maxk(outer_benv));
            if ((!mhit.is_none()) && numberp(tail(mhit))) {
                xa_o2_bce_add_maxk(vn, tail(mhit), xa_o2_bce_env_maxk(cur_benv))
            } else {
                xa_o2_bce_env_maxk(cur_benv)
            }
        } } else { xa_o2_bce_env_maxk(cur_benv) }) });
        xa_o2_bce_env_mk(xa_o2_bce_env_shad(cur_benv), ntenv, nge0, nlel, nltb, nmx)
    }
}

/// Inserts every container variable from a list of `lelen` pairs into `vn`'s `lelen` entry.
pub fn xa_o2_bce_add_lelen_list(vn: Val, ps: Val, lelen: Val) -> Val {
    if ps.is_none() {
        lelen
    } else {
        xa_o2_bce_add_lelen_list(vn, tail(ps), xa_o2_bce_add_lelen(vn, tail(head(ps)), lelen))
    }
}

/// Counts occurrences of variable `nm` in a `let` binding list to guard against duplicate-binder unsoundness.
pub fn xa_o2_bce_count_bnd(bnds: Val, nm: Val, cnt: Val) -> Val {
    if bnds.is_none() {
        cnt
    } else if (xa_mac_bnd_var(head(bnds)).to_string() == nm) {
        xa_o2_bce_count_bnd(tail(bnds), nm, (cnt + 1))
    } else {
        xa_o2_bce_count_bnd(tail(bnds), nm, cnt)
    }
}

/// Propagates BCE facts across all non-duplicate parallel `let` bindings.
pub fn xa_o2_bce_bind_let_facts(bnds: Val, allb: Val, outer_benv: Val, cur_benv: Val, tstate: Val, funs: Val, mset: Val) -> Val {
    if bnds.is_none() {
        cur_benv
    } else {
        let b0 = head(bnds);
        if (pairp(b0).is_none() || pairp(tail(b0)).is_none()) {
            xa_o2_bce_bind_let_facts(tail(bnds), allb, outer_benv, cur_benv, tstate, funs, mset)
        } else {
            let vn = xa_mac_bnd_var(b0).to_string();
            let nb = if (xa_o2_bce_count_bnd(allb, vn, 0) > 1) {
                cur_benv
            } else {
                xa_o2_bce_bind_one_fact(vn, nth(1, b0), outer_benv, cur_benv, tstate, funs, mset)
            };
            xa_o2_bce_bind_let_facts(tail(bnds), allb, outer_benv, nb, tstate, funs, mset)
        }
    }
}

/// Checks that a self-recursive call passes both bound parameter `j` and container parameter `k` unchanged
/// and unshadowed.
pub fn xa_o2_bce_self_pair_ok_p(args: Val, pnames: Val, j: Val, k: Val, pshad: Val) -> Val {
    let pnj = nth(j, pnames);
    let pnk = nth(k, pnames);
    let aj = nth(j, args);
    let ak = nth(k, args);
    (
        symbolp(aj) &&
        (
            (aj.to_string() == pnj) &&
            (
                (xa_sb_has_p(pnj, pshad)).is_none() &&
                (symbolp(ak) && ((ak.to_string() == pnk) && (xa_sb_has_p(pnk, pshad)).is_none()))
            )
        )
    )
}

/// Retains only `(j . k)` `lelen` candidate pairs that a self-recursive call preserves unchanged.
pub fn xa_o2_bce_self_filter_lelen(pairs: Val, args: Val, pnames: Val, pshad: Val, acc: Val) -> Val {
    if pairs.is_none() {
        reverse(acc)
    } else {
        let pr = head(pairs);
        if al_truthy(&(xa_o2_bce_self_pair_ok_p(args, pnames, head(pr), tail(pr), pshad))) {
            xa_o2_bce_self_filter_lelen(tail(pairs), args, pnames, pshad, cons(pr, acc))
        } else {
            xa_o2_bce_self_filter_lelen(tail(pairs), args, pnames, pshad, acc)
        }
    }
}

/// Filters `(j . k)` `lelen` candidate pairs against an external call site's proven `arg_j <= (len arg_k)` facts.
pub fn xa_o2_bce_filter_ext_lelen(pairs: Val, args: Val, ptypes: Val, benv: Val, funs: Val, mset: Val, acc: Val) -> Val {
    if pairs.is_none() {
        reverse(acc)
    } else {
        let pr = head(pairs);
        let j = head(pr);
        let k = tail(pr);
        let ak = nth(k, args);
        let ok = if symbolp(ak) {
            {
                let vnm = ak.to_string();
                if (!(vnm == "t")) {
                    if (!(vnm == "nil")) {
                        if (xa_sb_has_p(vnm, mset)).is_none() {
                            {
                                let ps = xa_o2_bce_expr_lelen_pairs(nth(j, args), benv, funs, mset);
                                let pt_k = (if ptypes.is_none() { 0 } else { nth(k, ptypes) });
                                xa_o2_bce_lelen_match_vk_p(ps, vnm, pt_k, xa_o2_bce_env_tenv(benv))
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
        };
        if al_truthy(&(ok)) {
            xa_o2_bce_filter_ext_lelen(tail(pairs), args, ptypes, benv, funs, mset, cons(pr, acc))
        } else {
            xa_o2_bce_filter_ext_lelen(tail(pairs), args, ptypes, benv, funs, mset, acc)
        }
    }
}

/// Verifies an incremented loop index `i + k` is guarded by `i < (len ctr)` or `i < bound_j` for a proven `lelen` pair.
pub fn xa_o2_bce_self_lelen_ub_p(ltb: Val, pshad: Val, ge0: Val, lepairs: Val, pnames: Val) -> Val {
    if ltb.is_none() {
        None
    } else {
        let b = head(ltb);
        if al_eq(head(b), sym("len")) {
            if (al_truthy(&(xa_str_in_list_p(tail(b), pnames))) && (xa_sb_has_p(tail(b), pshad)).is_none()) {
                true
            } else {
                xa_o2_bce_self_lelen_ub_p(tail(ltb), pshad, ge0, lepairs, pnames)
            }
        } else {
            let bj = tail(b);
            if ((xa_sb_has_p(bj, pshad)).is_none() &&
                al_truthy(&(xa_o2_bce_avl_true(bj, ge0))) &&
                al_truthy(&(xa_o2_bce_has_pj_in_pairs_p(bj, pnames, lepairs)))) {
                true
            } else {
                xa_o2_bce_self_lelen_ub_p(tail(ltb), pshad, ge0, lepairs, pnames)
            }
        }
    }
}

/// Checks whether parameter name `pj` is the upper-bound variable of any active `(j . k)` `lelen` pair.
pub fn xa_o2_bce_has_pj_in_pairs_p(pj: Val, pnames: Val, lepairs: Val) -> Val {
    if lepairs.is_none() {
        None
    } else {
        let pr = head(lepairs);
        if (nth(head(pr), pnames) == pj) {
            true
        } else {
            xa_o2_bce_has_pj_in_pairs_p(pj, pnames, tail(lepairs))
        }
    }
}

/// Proves a self-recursive step `(fx+ i k)` (`1 <= k <= 1024`) stays `>= 0` without overflow because `i` is
/// `ge0` and upper-bounded.
pub fn xa_o2_bce_self_step_ge0_p(arg: Val, pn: Val, pshad: Val, benv: Val, lepairs: Val, funs: Val, pnames: Val) -> Val {
    if (pairp(arg).is_none() || symbolp(head(arg)).is_none()) {
        None
    } else {
        let hn = head(arg).to_string();
        let args = tail(arg);
        if ((!(xa_list_len(args) == 2)) ||
            (xa_o2_bce_unshad_bi_p(hn, xa_o2_bce_env_shad(benv), funs)).is_none()) {
            None
        } else if ((hn == "fx+") || (hn == "+")) {
            let a0 = head(args);
            let a1 = nth(1, args);
            let k = (if (symbolp(a0) && (a0.to_string() == pn) && (xa_sb_has_p(pn, pshad)).is_none()) { a1 } else { (if (symbolp(a1) && (a1.to_string() == pn) && (xa_sb_has_p(pn, pshad)).is_none()) { a0 } else { None }) });
            if (numberp(k) && (k >= 1) && (k <= 1024)) {
                let lhit = xa_avl_get(pn, xa_o2_bce_env_ltbnd(benv));
                let ge0 = xa_o2_bce_env_ge0(benv);
                if (!lhit.is_none()) {
                    if al_truthy(&(xa_o2_bce_avl_true(pn, ge0))) {
                        xa_o2_bce_self_lelen_ub_p(tail(lhit), pshad, ge0, lepairs, pnames)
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

/// Intersects `ge0` parameter flags on a self-recursive call, allowing unchanged pass-through, `>= 0` const,
/// or guarded `i + k` steps.
pub fn xa_o2_bce_merge_self_ge0(flags: Val, args: Val, pnames: Val, pshad: Val, benv: Val, lepairs: Val, funs: Val, acc: Val) -> Val {
    if flags.is_none() {
        reverse(acc)
    } else {
        let flg = head(flags);
        if (flg == 0) {
            xa_o2_bce_merge_self_ge0(tail(flags), tail(args), pnames, pshad, benv, lepairs, funs, cons(0, acc))
        } else {
            let a0 = head(args);
            let pn = head(pnames);
            let ok = if (symbolp(a0) && (a0.to_string() == pn) && (xa_sb_has_p(pn, pshad)).is_none()) {
                true
            } else {
                al_or(
                    (if numberp(a0) { (if (a0 >= 0) { xa_fixnum_fits(a0) } else { None }) } else { None }),
                    || xa_o2_bce_self_step_ge0_p(a0, pn, pshad, benv, lepairs, funs, pnames)
                )
            };
            xa_o2_bce_merge_self_ge0(tail(flags), tail(args), tail(pnames), pshad, benv, lepairs, funs, cons((if al_truthy(&(ok)) { 1 } else { 0 }), acc))
        }
    }
}

/// Intersects `ge0` parameter flags on an external call site using `xa-o2-bce-arg-ge0-p`.
pub fn xa_o2_bce_merge_ext_ge0(flags: Val, args: Val, benv: Val, funs: Val, mset: Val, acc: Val) -> Val {
    if flags.is_none() {
        reverse(acc)
    } else {
        let flg = head(flags);
        if (flg == 0) {
            xa_o2_bce_merge_ext_ge0(tail(flags), tail(args), benv, funs, mset, cons(0, acc))
        } else {
            let ok = xa_o2_bce_arg_ge0_p(head(args), benv, funs, mset);
            xa_o2_bce_merge_ext_ge0(tail(flags), tail(args), benv, funs, mset, cons((if al_truthy(&(ok)) { 1 } else { 0 }), acc))
        }
    }
}

/// Marks a function as escaped (first-class value or arity mismatch) in the BCE table, clearing all its
/// range invariants.
pub fn xa_o2_bce_mark_esc(nm: Val, tbl: Val) -> Val {
    let ent = xa_sb_get_val(nm, tbl);
    if ent.is_none() {
        tbl
    } else if al_truthy(&(nth(0, ent))) {
        tbl
    } else {
        xa_sb_put(nm, vec![true, nth(1, ent), None, None], tbl)
    }
}

/// Return true if every flag in a BCE `ge0` flag list is already `0`.
pub fn xa_o2_bce_flags_all_zero_p(fs: Val) -> Val {
    if fs.is_none() {
        true
    } else if (head(fs) == 1) {
        None
    } else {
        xa_o2_bce_flags_all_zero_p(tail(fs))
    }
}

/// Records a direct call site against the BCE table in `lelen`, `ge0`, or `both` mode for fixpoint convergence.
pub fn xa_o2_bce_record_call(hn: Val, args: Val, curfn: Val, mode: Val, benv: Val, pshad: Val, mset: Val, funs: Val, finfo: Val, tbl: Val) -> Val {
    let ent = xa_sb_get_val(hn, tbl);
    if ent.is_none() {
        tbl
    } else if al_truthy(&(nth(0, ent))) {
        tbl
    } else {
        let frec = xa_sb_get_val(hn, funs);
        if (!(xa_list_len(args) == nth(1, frec))) {
            xa_o2_bce_mark_esc(hn, tbl)
        } else {
            let olel = nth(2, ent);
            let oge0 = nth(3, ent);
            let oseen = nth(1, ent);
            if (al_truthy(&(oseen)) && olel.is_none() && al_truthy(&(xa_o2_bce_flags_all_zero_p(oge0)))) {
                tbl
            } else {
                let fi = xa_sb_get_val(hn, finfo);
                let pnames = nth(0, fi);
                let ptypes = nth(1, fi);
                if al_eq(mode, sym("both")) {
                    let nlel = (if olel.is_none() { None } else { (if (hn == curfn) { xa_o2_bce_self_filter_lelen(olel, args, pnames, pshad, None) } else { xa_o2_bce_filter_ext_lelen(olel, args, ptypes, benv, funs, mset, None) }) });
                    let nge0 = if (hn == curfn) {
                        xa_o2_bce_merge_self_ge0(oge0, args, pnames, pshad, benv, nlel, funs, None)
                    } else {
                        xa_o2_bce_merge_ext_ge0(oge0, args, benv, funs, mset, None)
                    };
                    let nseen = (if al_truthy(&(oseen)) { oseen } else { (!(hn == curfn)) });
                    xa_sb_put(hn, vec![None, nseen, nlel, nge0], tbl)
                } else if al_eq(mode, sym("lelen")) {
                    let nlel = (if olel.is_none() { None } else { (if (hn == curfn) { xa_o2_bce_self_filter_lelen(olel, args, pnames, pshad, None) } else { xa_o2_bce_filter_ext_lelen(olel, args, ptypes, benv, funs, mset, None) }) });
                    let nseen = (if al_truthy(&(oseen)) { oseen } else { (!(hn == curfn)) });
                    xa_sb_put(hn, vec![None, nseen, nlel, oge0], tbl)
                } else {
                    let nge0 = if (hn == curfn) {
                        xa_o2_bce_merge_self_ge0(oge0, args, pnames, pshad, benv, olel, funs, None)
                    } else {
                        xa_o2_bce_merge_ext_ge0(oge0, args, benv, funs, mset, None)
                    };
                    let nseen = (if al_truthy(&(oseen)) { oseen } else { (!(hn == curfn)) });
                    xa_sb_put(hn, vec![None, nseen, olel, nge0], tbl)
                }
            }
        }
    }
}

/// Pushes expressions paired with `(benv pshad)` onto the BCE call-site scanner stack.
pub fn xa_o2_bce_push_list(xs: Val, benv: Val, pshad: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_o2_bce_push_list(tail(xs), benv, pshad, cons(vec![head(xs), benv, pshad], stk))
    }
}

/// Pushes `and`/`or` operands onto the BCE stack, refining `benv` across short-circuiting left-to-right conditions.
pub fn xa_o2_bce_push_andor(args: Val, isand: Val, benv: Val, pshad: Val, funs: Val, mset: Val, stk: Val) -> Val {
    if args.is_none() {
        stk
    } else if tail(args).is_none() {
        cons(vec![head(args), benv, pshad], stk)
    } else {
        let a0 = head(args);
        let nb = xa_o2_bce_narrow(a0, isand, benv, funs, mset);
        xa_o2_bce_push_andor(tail(args), isand, nb, pshad, funs, mset, cons(vec![a0, benv, pshad], stk))
    }
}

/// Pushes `cond` clauses onto the BCE stack, refining each body with its test true and later clauses with
/// earlier tests false.
pub fn xa_o2_bce_push_cond(cls: Val, benv: Val, pshad: Val, funs: Val, globs: Val, mset: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            xa_o2_bce_push_cond(tail(cls), benv, pshad, funs, globs, mset, stk)
        } else {
            let tst = head(cl);
            let cbody = tail(cl);
            let isdef = xa_o2_tf_cond_kw_p(tst, xa_o2_bce_env_shad(benv), funs, globs);
            let tbenv = (if al_truthy(&(isdef)) { benv } else { xa_o2_bce_narrow(tst, true, benv, funs, mset) });
            let nbenv = if (al_truthy(&(isdef)) ||
                    al_truthy(&(xa_cond_is_default_p(tst, xa_avl_get("t", xa_o2_bce_env_shad(benv)))))) {
                benv
            } else {
                xa_o2_bce_narrow(tst, None, benv, funs, mset)
            };
            let s1 = xa_o2_bce_push_list(cbody, tbenv, pshad, stk);
            let s2 = (if al_truthy(&(isdef)) { s1 } else { cons(vec![tst, benv, pshad], s1) });
            xa_o2_bce_push_cond(tail(cls), nbenv, pshad, funs, globs, mset, s2)
        }
    }
}

/// Pushes `case` clause bodies onto the BCE call-site scanner stack.
pub fn xa_o2_bce_push_case(cls: Val, benv: Val, pshad: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        let s1 = (if pairp(cl) { xa_o2_bce_push_list(tail(cl), benv, pshad, stk) } else { stk });
        xa_o2_bce_push_case(tail(cls), benv, pshad, s1)
    }
}

/// Sequentially pushes `let*` RHSs, shadowing and propagating BCE facts into each subsequent binding and body.
pub fn xa_o2_bce_push_letstar(bnds: Val, lbody: Val, benv: Val, pshad: Val, tstate: Val, funs: Val, mset: Val, stk: Val) -> Val {
    if bnds.is_none() {
        xa_o2_bce_push_list(lbody, benv, pshad, stk)
    } else {
        let b0 = head(bnds);
        if (pairp(b0).is_none() || pairp(tail(b0)).is_none() || symbolp(xa_mac_bnd_var(b0)).is_none()) {
            xa_o2_bce_push_letstar(tail(bnds), lbody, benv, pshad, tstate, funs, mset, stk)
        } else {
            let vsym = xa_mac_bnd_var(b0);
            let vn = vsym.to_string();
            let rhs = nth(1, b0);
            let s1 = cons(vec![rhs, benv, pshad], stk);
            let b1 = xa_o2_bce_shadow_names_benv(vec![vsym], mset, benv);
            let nb0 = xa_o2_bce_bind_one_fact(vn, rhs, benv, b1, tstate, funs, mset);
            let nb = xa_o2_bce_purge_targets_benv(vec![vn], nb0);
            xa_o2_bce_push_letstar(tail(bnds), lbody, nb, xa_avl_put(vn, true, pshad), tstate, funs, mset, s1)
        }
    }
}

/// Pushes only compound expressions and symbols present in `tbl` onto the BCE call-site scanner stack.
pub fn xa_o2_bce_push_list_tbl(xs: Val, benv: Val, pshad: Val, tbl: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        let x = head(xs);
        xa_o2_bce_push_list_tbl(tail(xs), benv, pshad, tbl, if (pairp(x) || (symbolp(x) && al_truthy(&(xa_sb_has_p(x.to_string(), tbl))))) {
            cons(vec![x, benv, pshad], stk)
        } else {
            stk
        })
    }
}

/// Explicit-stack BCE call-site scanner tracking flow-sensitive `>= 0` and `< (len c)` facts across `if`, `cond`,
/// `and`/`or`, `let`/`let*`, and `while`.
pub fn xa_o2_bce_scan_loop(stk: Val, curfn: Val, mode: Val, tstate: Val, funs: Val, globs: Val, mset: Val, finfo: Val, tbl: Val) -> Val {
    if stk.is_none() {
        tbl
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let expr = nth(0, top);
        let benv = nth(1, top);
        let pshad = nth(2, top);
        let shad = xa_o2_bce_env_shad(benv);
        if symbolp(expr) {
            let nm = expr.to_string();
            if (al_truthy(&(xa_sb_has_p(nm, tbl))) && (xa_sb_has_p(nm, shad)).is_none()) {
                xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, xa_o2_bce_mark_esc(nm, tbl))
            } else {
                xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
            }
        } else if pairp(expr).is_none() {
            xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_o2_bce_scan_loop(xa_o2_bce_push_list_tbl(expr, benv, pshad, tbl, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
            } else {
                let __xar_case_k = hd;
                if __xar_case_k == sym("quote") {
                    xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                } else if __xar_case_k == sym("if") {
                    let argc = xa_list_len(args);
                    if ((argc < 2) || (argc > 3)) {
                        xa_o2_bce_scan_loop(xa_o2_bce_push_list_tbl(args, benv, pshad, tbl, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                    } else {
                        let tst = head(args);
                        let s1 = if (argc == 3) {
                            {
                                let e2 = nth(2, args);
                                if (pairp(e2) || (symbolp(e2) && al_truthy(&(xa_sb_has_p(e2.to_string(), tbl))))) {
                                    cons(vec![e2, xa_o2_bce_narrow(tst, None, benv, funs, mset), pshad], rem)
                                } else {
                                    rem
                                }
                            }
                        } else {
                            rem
                        };
                        let e1 = nth(1, args);
                        let s2 = if (pairp(e1) || (symbolp(e1) && al_truthy(&(xa_sb_has_p(e1.to_string(), tbl))))) {
                            cons(vec![e1, xa_o2_bce_narrow(tst, true, benv, funs, mset), pshad], s1)
                        } else {
                            s1
                        };
                        xa_o2_bce_scan_loop(if (pairp(tst) || (symbolp(tst) && al_truthy(&(xa_sb_has_p(tst.to_string(), tbl))))) {
                            cons(vec![tst, benv, pshad], s2)
                        } else {
                            s2
                        }, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                    }
                } else if __xar_case_k == sym("and") {
                    xa_o2_bce_scan_loop(xa_o2_bce_push_andor(args, true, benv, pshad, funs, mset, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                } else if __xar_case_k == sym("or") {
                    xa_o2_bce_scan_loop(xa_o2_bce_push_andor(args, None, benv, pshad, funs, mset, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                } else if __xar_case_k == sym("cond") {
                    xa_o2_bce_scan_loop(xa_o2_bce_push_cond(args, benv, pshad, funs, globs, mset, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                } else if __xar_case_k == sym("case") {
                    let s1 = if pairp(args) {
                        cons(vec![head(args), benv, pshad], xa_o2_bce_push_case(tail(args), benv, pshad, rem))
                    } else {
                        rem
                    };
                    xa_o2_bce_scan_loop(s1, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                } else if __xar_case_k == sym("let") {
                    if (pairp(args).is_none() ||
                        pairp(tail(args)).is_none() ||
                        xa_o2_sc_let_bnds_ok_p(head(args)).is_none()) {
                        xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                    } else {
                        let bnds = head(args);
                        let bnames = xa_o2_let_bnd_names(bnds, None);
                        let b1 = xa_o2_bce_shadow_names_benv(bnames, mset, benv);
                        let nb0 = xa_o2_bce_bind_let_facts(bnds, bnds, benv, b1, tstate, funs, mset);
                        let nb = xa_o2_bce_purge_targets_benv(bnames, nb0);
                        let s1 = xa_o2_bce_push_list_tbl(tail(args), nb, xa_sym_set_add_list(bnames, pshad), tbl, rem);
                        xa_o2_bce_scan_loop(xa_o2_bce_push_list_tbl(xa_o2_collect_rhss(bnds, None), benv, pshad, tbl, s1), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                    }
                } else if __xar_case_k == sym("let*") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                    } else {
                        xa_o2_bce_scan_loop(xa_o2_bce_push_letstar(head(args), tail(args), benv, pshad, tstate, funs, mset, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                    }
                } else if __xar_case_k == sym("mv-let") {
                    if (pairp(args).is_none() ||
                        pairp(tail(args)).is_none() ||
                        xa_proper_list_p(head(args)).is_none() ||
                        xa_o2_sc_all_syms_p(head(args)).is_none()) {
                        xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                    } else {
                        let vars = head(args);
                        let nb = xa_o2_bce_shadow_names_benv(vars, mset, benv);
                        let s1 = cons(
                            vec![nth(1, args), benv, pshad],
                            xa_o2_bce_push_list_tbl(tail(tail(args)), nb, xa_sym_set_add_list(vars, pshad), tbl, rem)
                        );
                        xa_o2_bce_scan_loop(s1, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                    }
                } else if __xar_case_k == sym("lambda") {
                    if (pairp(args).is_none() ||
                        xa_proper_list_p(head(args)).is_none() ||
                        xa_o2_sc_all_syms_p(head(args)).is_none()) {
                        xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                    } else {
                        let ps = head(args);
                        let nb = xa_o2_bce_shadow_names_benv(ps, mset, benv);
                        xa_o2_bce_scan_loop(xa_o2_bce_push_list_tbl(tail(args), nb, xa_sym_set_add_list(ps, pshad), tbl, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                    }
                } else {
                    let hn = hd.to_string();
                    if ((hn.len() > 0) && (al_at(hn, 0) == 95)) {
                        if (hn == "__xa_vec_lit") {
                            xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                        } else if (hn == "__xa_while") {
                            if pairp(args).is_none() {
                                xa_o2_bce_scan_loop(rem, curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                            } else {
                                let s1 = xa_o2_bce_push_list_tbl(tail(args), xa_o2_bce_narrow(head(args), true, benv, funs, mset), pshad, tbl, rem);
                                xa_o2_bce_scan_loop(cons(vec![head(args), benv, pshad], s1), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                            }
                        } else if ((hn == "__xa_setq") || (hn == "__xa_uniq")) {
                            xa_o2_bce_scan_loop((if pairp(tail(args)) { cons(vec![nth(1, args), benv, pshad], rem) } else { rem }), curfn, mode, tstate, funs, globs, mset, finfo, tbl)
                        } else {
                            let tbl2 = if (al_truthy(&(xa_sb_has_p(hn, tbl))) && (xa_sb_has_p(hn, shad)).is_none()) {
                                xa_o2_bce_record_call(hn, args, curfn, mode, benv, pshad, mset, funs, finfo, tbl)
                            } else {
                                tbl
                            };
                            xa_o2_bce_scan_loop(xa_o2_bce_push_list_tbl(args, benv, pshad, tbl2, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl2)
                        }
                    } else {
                        let tbl2 = if (al_truthy(&(xa_sb_has_p(hn, tbl))) && (xa_sb_has_p(hn, shad)).is_none()) {
                            xa_o2_bce_record_call(hn, args, curfn, mode, benv, pshad, mset, funs, finfo, tbl)
                        } else {
                            tbl
                        };
                        xa_o2_bce_scan_loop(xa_o2_bce_push_list_tbl(args, benv, pshad, tbl2, rem), curfn, mode, tstate, funs, globs, mset, finfo, tbl2)
                    }
                }
            }
        }
    }
}

/// Generates all candidate `(bound-param-idx . ctr-param-idx)` `lelen` pairs for unmutated parameters of a
/// `def-` function.
pub fn xa_o2_bce_seed_lelen(pnames: Val, ptypes: Val, idx: Val, allnames: Val, alltypes: Val, mset: Val, seen: Val, acc: Val) -> Val {
    if pnames.is_none() {
        reverse(acc)
    } else {
        let pn = head(pnames);
        let pt = (if ptypes.is_none() { 0 } else { head(ptypes) });
        let rpt = (if ptypes.is_none() { None } else { tail(ptypes) });
        let okj = (
            (!(pn == "nil")) &&
            (
                (!(pn == "t")) &&
                (
                    (xa_sb_has_p(pn, seen)).is_none() &&
                    ((xa_sb_has_p(pn, mset)).is_none() && ((pt == 0) || (pt == 1)))
                )
            )
        );
        let nacc = if al_truthy(&(okj)) {
            xa_o2_bce_seed_lelen_k(idx, pn, allnames, alltypes, 0, mset, acc)
        } else {
            acc
        };
        xa_o2_bce_seed_lelen(tail(pnames), rpt, (idx + 1), allnames, alltypes, mset, xa_avl_put(pn, true, seen), nacc)
    }
}

/// Pairs candidate bound parameter `j` with every distinct unmutated container-compatible parameter `k`.
pub fn xa_o2_bce_seed_lelen_k(j: Val, pnj: Val, klist: Val, ktypes: Val, k: Val, mset: Val, acc: Val) -> Val {
    if klist.is_none() {
        acc
    } else {
        let pnk = head(klist);
        let ptk = (if ktypes.is_none() { 0 } else { head(ktypes) });
        let rptk = (if ktypes.is_none() { None } else { tail(ktypes) });
        let okk = if (!(j == k)) {
            if (!(pnk == "nil")) {
                if (!(pnk == "t")) {
                    if (xa_sb_has_p(pnk, mset)).is_none() {
                        (if (ptk == 0) { true } else { xa_o2_bce_ctr_typ_p(ptk) })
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
        xa_o2_bce_seed_lelen_k(j, pnj, tail(klist), rptk, (k + 1), mset, (if al_truthy(&(okk)) { cons(cons(j, k), acc) } else { acc }))
    }
}

/// Initializes per-parameter `ge0` candidate flags (`1` for unique unmutated `any`/`i64` params, `0` otherwise).
pub fn xa_o2_bce_seed_ge0(pnames: Val, ptypes: Val, mset: Val, seen: Val, acc: Val) -> Val {
    if pnames.is_none() {
        reverse(acc)
    } else {
        let pn = head(pnames);
        let pt = (if ptypes.is_none() { 0 } else { head(ptypes) });
        let rpt = (if ptypes.is_none() { None } else { tail(ptypes) });
        let ok = (
            (!(pn == "nil")) &&
            (
                (!(pn == "t")) &&
                (
                    (xa_sb_has_p(pn, seen)).is_none() &&
                    ((xa_sb_has_p(pn, mset)).is_none() && ((pt == 0) || (pt == 1)))
                )
            )
        );
        xa_o2_bce_seed_ge0(tail(pnames), rpt, mset, xa_avl_put(pn, true, seen), cons((if al_truthy(&(ok)) { 1 } else { 0 }), acc))
    }
}

/// Returns `t` if any entry in a BCE `ge0` flag list is `1` (candidate non-negative parameter).
pub fn xa_o2_bce_any_ge0_p(flags: Val) -> Val {
    if flags.is_none() {
        None
    } else if (head(flags) == 1) {
        true
    } else {
        xa_o2_bce_any_ge0_p(tail(flags))
    }
}

/// Seeds untraced, non-exported `defun-local` functions with initial `lelen` and `ge0` candidate invariants for BCE,
/// skipping functions with no candidate facts and reusing precomputed `mres-tbl` entries when available.
pub fn xa_o2_bce_init_cands_with(names: Val, mod_: Val, hasexps: Val, expset: Val, tfn: Val, funs: Val, ftypes: Val, mres_tbl: Val, finfo: Val, tbl: Val) -> Val {
    if names.is_none() {
        cons(finfo, tbl)
    } else {
        let fn_ = head(names);
        let frec = xa_sb_get_val(fn_, funs);
        if frec.is_none() {
            xa_o2_bce_init_cands_with(tail(names), mod_, hasexps, expset, tfn, funs, ftypes, mres_tbl, finfo, tbl)
        } else {
            let fid = head(frec);
            let arity = nth(1, frec);
            let params = nth(2, frec);
            let body = nth(3, frec);
            let lhit = xa_sb_get(fn_, xa_cmod_xcmlocals(mod_));
            let isloc = (if (!lhit.is_none()) { tail(lhit) } else { None });
            let isexp = (!(xa_sb_has_p(fn_, expset)).is_none());
            if (isloc.is_none() ||
                al_truthy(&(isexp)) ||
                (fid <= 0) ||
                (arity <= 0) ||
                body.is_none() ||
                al_truthy(&(xa_trace_matches_p(tfn, fn_))) ||
                (fn_ == "xa-std-lparen") ||
                (fn_ == "xa-std-rparen")) {
                xa_o2_bce_init_cands_with(tail(names), mod_, hasexps, expset, tfn, funs, ftypes, mres_tbl, finfo, tbl)
            } else {
                let mhit = xa_sb_get_val(fn_, mres_tbl);
                let mres = (if (!mhit.is_none()) { mhit } else { xa_analyze_fn_body_with(params, body) });
                let mset = nth(2, mres);
                let pnames = xa_param_names_list(params, None);
                let fthit = xa_sb_get_val(fn_, ftypes);
                let ptypes = (if fthit.is_none() { None } else { head(fthit) });
                let le0 = xa_o2_bce_seed_lelen(pnames, ptypes, 0, pnames, ptypes, mset, None, None);
                let ge0 = xa_o2_bce_seed_ge0(pnames, ptypes, mset, None, None);
                if (le0.is_none() && xa_o2_bce_any_ge0_p(ge0).is_none()) {
                    xa_o2_bce_init_cands_with(tail(names), mod_, hasexps, expset, tfn, funs, ftypes, mres_tbl, finfo, tbl)
                } else {
                    let shad0 = xa_sym_set_add_list(params, None);
                    let tenv0 = xa_typ_env_bind_params(params, ptypes, None);
                    let nfinfo = xa_sb_put(fn_, vec![pnames, ptypes, mset, shad0, tenv0], finfo);
                    let ntbl = xa_sb_put(fn_, vec![None, None, le0, ge0], tbl);
                    xa_o2_bce_init_cands_with(tail(names), mod_, hasexps, expset, tfn, funs, ftypes, mres_tbl, nfinfo, ntbl)
                }
            }
        }
    }
}

/// Populates a function's entry `benv` `lelen` map from its currently proven `(j . k)` parameter pairs.
pub fn xa_o2_bce_seed_fn_lelen(pairs: Val, pnames: Val, lelen: Val) -> Val {
    if pairs.is_none() {
        lelen
    } else {
        let pr = head(pairs);
        xa_o2_bce_seed_fn_lelen(tail(pairs), pnames, xa_o2_bce_add_lelen(nth(head(pr), pnames), nth(tail(pr), pnames), lelen))
    }
}

/// Populates a function's entry `benv` `ge0` set from its currently proven `ge0` parameter flags.
pub fn xa_o2_bce_seed_fn_ge0(pnames: Val, flags: Val, ge0: Val) -> Val {
    if (pnames.is_none() || flags.is_none()) {
        ge0
    } else if (head(flags) == 1) {
        xa_o2_bce_seed_fn_ge0(tail(pnames), tail(flags), xa_avl_put(head(pnames), true, ge0))
    } else {
        xa_o2_bce_seed_fn_ge0(tail(pnames), tail(flags), ge0)
    }
}

/// Constructs a function's entry BCE environment (`benv`) combining parameter types with current
/// inter-procedural `ge0`/`lelen` proofs.
pub fn xa_o2_bce_fn_benv0(fn_: Val, funs: Val, ftypes: Val, tbl: Val, finfo: Val) -> Val {
    let fi = xa_sb_get_val(fn_, finfo);
    if (!fi.is_none()) {
        let pnames = nth(0, fi);
        let shad0 = nth(3, fi);
        let tenv0 = nth(4, fi);
        let ent = xa_sb_get_val(fn_, tbl);
        if (ent.is_none() || al_truthy(&(nth(0, ent)))) {
            xa_o2_bce_env_mk(shad0, tenv0, None, None, None, None)
        } else {
            let ge0 = xa_o2_bce_seed_fn_ge0(pnames, nth(3, ent), None);
            let lelen = xa_o2_bce_seed_fn_lelen(nth(2, ent), pnames, None);
            xa_o2_bce_env_mk(shad0, tenv0, ge0, lelen, None, None)
        }
    } else {
        let frec = xa_sb_get_val(fn_, funs);
        let params = nth(2, frec);
        let fthit = xa_sb_get_val(fn_, ftypes);
        let ptypes = (if fthit.is_none() { None } else { head(fthit) });
        let shad0 = xa_sym_set_add_list(params, None);
        let tenv0 = xa_typ_env_bind_params(params, ptypes, None);
        xa_o2_bce_env_mk(shad0, tenv0, None, None, None, None)
    }
}

/// Runs one BCE call-site/escape scan sweep across function bodies mentioning any BCE candidate, reusing `mres-tbl`.
pub fn xa_o2_bce_scan_defuns_with(names: Val, mode: Val, funs: Val, globs: Val, ftypes: Val, stypes: Val, finfo: Val, mres_tbl: Val, tbl: Val) -> Val {
    if names.is_none() {
        tbl
    } else {
        let fn_ = head(names);
        let frec = xa_sb_get_val(fn_, funs);
        let body = nth(3, frec);
        if (body.is_none() || (xa_o2_body_mentions_tbl_loop(body, tbl)).is_none()) {
            xa_o2_bce_scan_defuns_with(tail(names), mode, funs, globs, ftypes, stypes, finfo, mres_tbl, tbl)
        } else {
            let params = nth(2, frec);
            let fi = xa_sb_get_val(fn_, finfo);
            let mset = (if (!fi.is_none()) { nth(2, fi) } else { (if (!(xa_sb_get_val(fn_, mres_tbl)).is_none()) { nth(2, xa_sb_get_val(fn_, mres_tbl)) } else { nth(2, xa_analyze_fn_body_with(params, body)) }) });
            let benv0 = xa_o2_bce_fn_benv0(fn_, funs, ftypes, tbl, finfo);
            let tstate = vec![fn_, ftypes, stypes, mset, sym("sound"), funs];
            let ntbl = xa_o2_bce_scan_loop(xa_o2_bce_push_list(body, benv0, None, None), fn_, mode, tstate, funs, globs, mset, finfo, tbl);
            xa_o2_bce_scan_defuns_with(tail(names), mode, funs, globs, ftypes, stypes, finfo, mres_tbl, ntbl)
        }
    }
}

/// Executes one full BCE analysis sweep across all module functions and top-level forms with optional `mres-tbl`.
pub fn xa_o2_bce_run_pass_with(names: Val, tops: Val, mode: Val, funs: Val, globs: Val, ftypes: Val, stypes: Val, finfo: Val, mres_tbl: Val, tbl: Val) -> Val {
    let t1 = xa_o2_bce_scan_defuns_with(names, mode, funs, globs, ftypes, stypes, finfo, mres_tbl, tbl);
    if (tops.is_none() || (xa_o2_body_mentions_tbl_loop(tops, t1)).is_none()) {
        t1
    } else {
        let tmset = xa_typ_scan_mset_loop(tops, None);
        let benv0 = xa_o2_bce_env_mk(None, None, None, None, None, None);
        let tstate = vec!["", ftypes, stypes, tmset, sym("sound"), funs];
        xa_o2_bce_scan_loop(xa_o2_bce_push_list(tops, benv0, None, None), "", mode, tstate, funs, globs, tmset, finfo, t1)
    }
}

/// Diffs two BCE summary tables over the function list and returns names whose entry-env facts (`esc`, `lelen`, `ge0`)
/// actually changed (ignoring the `called` bit, which does not affect `xa-o2-bce-fn-benv0`).
pub fn xa_o2_bce_changed_names(names: Val, t1: Val, t2: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let fn_ = head(names);
        let h1 = xa_sb_get_val(fn_, t1);
        let h2 = xa_sb_get_val(fn_, t2);
        if ((h1 == h2) ||
            ((!h1.is_none()) &&
                (!h2.is_none()) &&
                (nth(0, h1) == nth(0, h2)) &&
                (nth(2, h1) == nth(2, h2)) &&
                (nth(3, h1) == nth(3, h2)))) {
            xa_o2_bce_changed_names(tail(names), t1, t2, acc)
        } else {
            xa_o2_bce_changed_names(tail(names), t1, t2, cons(fn_, acc))
        }
    }
}

/// Iterates BCE inter-procedural analysis over only the dirty function subset (up to 64 rounds), reusing `mres-tbl`.
pub fn xa_o2_bce_fixpt_dirty_with(allnames: Val, dirty: Val, mode: Val, round: Val, funs: Val, globs: Val, ftypes: Val, stypes: Val, finfo: Val, mres_tbl: Val, tbl: Val) -> Val {
    if (round >= 64) {
        None
    } else {
        let ntbl = xa_o2_bce_scan_defuns_with(dirty, mode, funs, globs, ftypes, stypes, finfo, mres_tbl, tbl);
        let ndirty = xa_o2_bce_changed_names(allnames, tbl, ntbl, None);
        if ndirty.is_none() {
            ntbl
        } else {
            xa_o2_bce_fixpt_dirty_with(allnames, ndirty, mode, (round + 1), funs, globs, ftypes, stypes, finfo, mres_tbl, ntbl)
        }
    }
}

/// Iterates `xa-o2-bce-run-pass-with` up to 64 rounds until inter-procedural `ge0`/`lelen` invariants stabilize.
pub fn xa_o2_bce_fixpt_with(names: Val, tops: Val, mode: Val, round: Val, funs: Val, globs: Val, ftypes: Val, stypes: Val, finfo: Val, mres_tbl: Val, tbl: Val) -> Val {
    if (round >= 64) {
        None
    } else {
        let ntbl = xa_o2_bce_run_pass_with(names, tops, mode, funs, globs, ftypes, stypes, finfo, mres_tbl, tbl);
        let dirty = xa_o2_bce_changed_names(names, tbl, ntbl, None);
        if dirty.is_none() {
            ntbl
        } else {
            xa_o2_bce_fixpt_dirty_with(names, dirty, mode, (round + 1), funs, globs, ftypes, stypes, finfo, mres_tbl, ntbl)
        }
    }
}

/// Extracts parameter names whose finalized BCE `ge0` flag remained `1`.
pub fn xa_o2_bce_collect_ge0(pnames: Val, flags: Val, acc: Val) -> Val {
    if (pnames.is_none() || flags.is_none()) {
        reverse(acc)
    } else {
        xa_o2_bce_collect_ge0(tail(pnames), tail(flags), (if (head(flags) == 1) { cons(head(pnames), acc) } else { acc }))
    }
}

/// Maps finalized `(bound-idx . ctr-idx)` BCE `lelen` pairs into `(bound-name . ctr-name)` pairs.
pub fn xa_o2_bce_collect_lelen(pnames: Val, pairs: Val, acc: Val) -> Val {
    if pairs.is_none() {
        reverse(acc)
    } else {
        let pr = head(pairs);
        xa_o2_bce_collect_lelen(pnames, tail(pairs), cons(cons(nth(head(pr), pnames), nth(tail(pr), pnames)), acc))
    }
}

/// Builds the final `bcetbl` mapping called, non-escaped local functions to `(ge0-params . lelen-pairs)`.
pub fn xa_o2_bce_finalize(names: Val, tbl: Val, finfo: Val, out: Val) -> Val {
    if names.is_none() {
        out
    } else {
        let fn_ = head(names);
        let ent = xa_sb_get_val(fn_, tbl);
        if ent.is_none() {
            xa_o2_bce_finalize(tail(names), tbl, finfo, out)
        } else if (al_truthy(&(nth(0, ent))) || (nth(1, ent)).is_none()) {
            xa_o2_bce_finalize(tail(names), tbl, finfo, out)
        } else {
            let pnames = nth(0, xa_sb_get_val(fn_, finfo));
            let ge0s = xa_o2_bce_collect_ge0(pnames, nth(3, ent), None);
            let lelens = xa_o2_bce_collect_lelen(pnames, nth(2, ent), None);
            if (ge0s.is_none() && lelens.is_none()) {
                xa_o2_bce_finalize(tail(names), tbl, finfo, out)
            } else {
                xa_o2_bce_finalize(tail(names), tbl, finfo, xa_sb_put(fn_, cons(ge0s, lelens), out))
            }
        }
    }
}

/// Top-level `-O2` inter-procedural BCE analysis reusing precomputed `expset` and `mres-tbl`.
pub fn xa_o2_compute_bcetbl_with(mod_: Val, hasexps: Val, expset: Val, mres_tbl: Val) -> Val {
    let names = xa_cmod_xcmfunord(mod_);
    let funs = xa_cmod_xcmfuns(mod_);
    let globs = xa_cmod_xcmglobs(mod_);
    let tt = xa_cmod_typtbl(mod_);
    let ftypes = (if tt.is_none() { None } else { head(tt) });
    let stypes = (if tt.is_none() { None } else { head(tail(tt)) });
    let sr = xa_o2_bce_init_cands_with(names, mod_, hasexps, expset, xa_cmod_trace_fn(mod_), funs, ftypes, mres_tbl, None, None);
    let finfo = head(sr);
    let tbl0 = tail(sr);
    if tbl0.is_none() {
        None
    } else {
        let tops = xa_cmod_xcmtops(mod_);
        let tbl1 = xa_o2_bce_fixpt_with(names, tops, sym("both"), 0, funs, globs, ftypes, stypes, finfo, mres_tbl, tbl0);
        if tbl1.is_none() {
            None
        } else {
            xa_o2_bce_finalize(names, tbl1, finfo, None)
        }
    }
}

/// Single-pass bitmask-filtered FBIP candidate seeder populating `cons`, `vec`, `map`, and `rev` candidate tables
/// simultaneously while reusing `fseed` and cached `mres-tbl`.
pub fn xa_o2_fbip_seed_all(names: Val, mod_: Val, funs: Val, hasexps: Val, expset: Val, fseed: Val, do_c: Val, do_r: Val, mres_tbl: Val, c0: Val, v0: Val, m0: Val, r0: Val) -> Val {
    if names.is_none() {
        vec![c0, v0, m0, r0]
    } else {
        let fn_ = head(names);
        if (xa_fp_can_seed_p(fn_, mod_, hasexps, expset)).is_none() {
            xa_o2_fbip_seed_all(tail(names), mod_, funs, hasexps, expset, fseed, do_c, do_r, mres_tbl, c0, v0, m0, r0)
        } else {
            let frec = xa_sb_get_val(fn_, funs);
            let arity = nth(1, frec);
            if (arity == 0) {
                xa_o2_fbip_seed_all(tail(names), mod_, funs, hasexps, expset, fseed, do_c, do_r, mres_tbl, c0, v0, m0, r0)
            } else {
                let params = nth(2, frec);
                let body = nth(3, frec);
                let mask = xa_o2_fbip_body_mask_loop(body, fn_, 0);
                let need_c = (if al_truthy(&(do_c)) { ((mask & 3) == 3) } else { None });
                let need_v = ((mask & 5) == 5);
                let need_m = ((mask & 9) == 9);
                let need_r = (if al_truthy(&(do_r)) { (!((mask & 16) == 0)) } else { None });
                if (if al_truthy(&(need_c)) {
                    need_c
                } else {
                    if al_truthy(&(need_v)) {
                        need_v
                    } else {
                        (if al_truthy(&(need_m)) { need_m } else { need_r })
                    }
                }).is_none() {
                    xa_o2_fbip_seed_all(tail(names), mod_, funs, hasexps, expset, fseed, do_c, do_r, mres_tbl, c0, v0, m0, r0)
                } else {
                    let mhit = xa_sb_get_val(fn_, mres_tbl);
                    let mres = (if (!mhit.is_none()) { mhit } else { xa_analyze_fn_body_with(params, body) });
                    let cset = nth(1, mres);
                    let mset = nth(2, mres);
                    let nc = if al_truthy(&(need_c)) {
                        {
                            let bs = xa_o2_bshad_loop(body, xa_o2_bshad_names(params, fseed));
                            let fres = xa_o2_lin_init_flags(fn_, arity, params, 0, params, body, mset, cset, None, None, bs);
                            if fres.is_none() {
                                c0
                            } else {
                                xa_sb_put(fn_, vec![0, 0, tail(fres)], c0)
                            }
                        }
                    } else {
                        c0
                    };
                    let nv = if al_truthy(&(need_v)) {
                        {
                            let fres = xa_o2_vlin_init_flags(fn_, arity, params, 0, params, body, mset, cset, None, funs, None);
                            if fres.is_none() {
                                v0
                            } else {
                                xa_sb_put(fn_, vec![0, 0, tail(fres)], v0)
                            }
                        }
                    } else {
                        v0
                    };
                    let nm = if al_truthy(&(need_m)) {
                        {
                            let fres = xa_o2_mlin_init_flags(fn_, arity, params, 0, params, body, mset, cset, None, funs, None);
                            if fres.is_none() {
                                m0
                            } else {
                                xa_sb_put(fn_, vec![0, 0, tail(fres)], m0)
                            }
                        }
                    } else {
                        m0
                    };
                    let nr = if al_truthy(&(need_r)) {
                        {
                            let fres = xa_o2_rlin_init_flags(fn_, arity, params, 0, params, body, mset, cset, None, None);
                            if fres.is_none() {
                                r0
                            } else {
                                xa_sb_put(fn_, vec![0, 0, tail(fres)], r0)
                            }
                        }
                    } else {
                        r0
                    };
                    xa_o2_fbip_seed_all(tail(names), mod_, funs, hasexps, expset, fseed, do_c, do_r, mres_tbl, nc, nv, nm, nr)
                }
            }
        }
    }
}

/// Build union lookup table of all seeded FBIP candidates (`ccand`, `vcand`, `mcand`, `rcand`) for single-pass caller filtering.
pub fn xa_o2_fbip_union_cands(names: Val, ccand: Val, vcand: Val, mcand: Val, rcand: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fn_ = head(names);
        if ((al_truthy(&(ccand)) && al_truthy(&(xa_sb_has_p(fn_, ccand)))) ||
            (al_truthy(&(vcand)) && al_truthy(&(xa_sb_has_p(fn_, vcand)))) ||
            (al_truthy(&(mcand)) && al_truthy(&(xa_sb_has_p(fn_, mcand)))) ||
            (al_truthy(&(rcand)) && al_truthy(&(xa_sb_has_p(fn_, rcand))))) {
            xa_o2_fbip_union_cands(tail(names), ccand, vcand, mcand, rcand, xa_sb_put(fn_, true, acc))
        } else {
            xa_o2_fbip_union_cands(tail(names), ccand, vcand, mcand, rcand, acc)
        }
    }
}

/// Pre-filter module functions once to those whose body mentions any FBIP candidate, avoiding up to 4 full-module AST scans.
pub fn xa_o2_fbip_filter_callers(names: Val, funs: Val, union_tbl: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let fn_ = head(names);
        let frec = xa_sb_get_val(fn_, funs);
        let body = (if frec.is_none() { None } else { nth(3, frec) });
        if ((!body.is_none()) && al_truthy(&(xa_o2_body_mentions_tbl_loop(body, union_tbl)))) {
            xa_o2_fbip_filter_callers(tail(names), funs, union_tbl, cons(fn_, acc))
        } else {
            xa_o2_fbip_filter_callers(tail(names), funs, union_tbl, acc)
        }
    }
}

/// FBIP linearity tables `(ctbl vtbl mtbl rtbl)` from unified single-pass seeding and caller pre-filtering, reusing the
/// precomputed `fseed`/`mres-tbl`.
pub fn xa_o2_lintbl_fbip(mod_: Val, names: Val, funs: Val, tops: Val, hasexps: Val, expset: Val, fseed: Val, mres_tbl: Val) -> Val {
    let do_c = xa_o2_lin_ops_shadowed_p(funs).is_none();
    let do_r = xa_o2_rlin_ops_shadowed_p(funs).is_none();
    let seeds = xa_o2_fbip_seed_all(names, mod_, funs, hasexps, expset, fseed, do_c, do_r, mres_tbl, None, None, None, None);
    let ccand = nth(0, seeds);
    let vcand = nth(1, seeds);
    let mcand = nth(2, seeds);
    let rcand = nth(3, seeds);
    let n_active = al_wrap(((if ccand.is_none() { 0 } else { 1 }) + al_wrap(((if vcand.is_none() { 0 } else { 1 }) + al_wrap(((if mcand.is_none() { 0 } else { 1 }) + (if rcand.is_none() { 0 } else { 1 })))))));
    let scan_names = if (n_active >= 2) {
        xa_o2_fbip_filter_callers(names, funs, xa_o2_fbip_union_cands(names, ccand, vcand, mcand, rcand, None), None)
    } else {
        names
    };
    let ctbl = if ccand.is_none() {
        None
    } else {
        {
            let t1 = xa_o2_lin_scan_defuns(scan_names, mod_, ccand);
            let t2 = if (tops.is_none() || (xa_o2_body_mentions_tbl_loop(tops, t1)).is_none()) {
                t1
            } else {
                xa_o2_lin_scan_loop(xa_push_exprs_with(None, None, tops), "", mod_, t1)
            };
            xa_o2_lin_finalize(names, funs, t2, None)
        }
    };
    let vtbl = if vcand.is_none() {
        None
    } else {
        {
            let t1 = xa_o2_vlin_scan_defuns(scan_names, mod_, vcand);
            let t2 = if (tops.is_none() || (xa_o2_body_mentions_tbl_loop(tops, t1)).is_none()) {
                t1
            } else {
                xa_o2_vlin_scan_loop(xa_o2_rlin_push3(tops, None, None, None), "", mod_, t1)
            };
            xa_o2_vlin_finalize(names, funs, t2, None)
        }
    };
    let mtbl = if mcand.is_none() {
        None
    } else {
        {
            let t1 = xa_o2_mlin_scan_defuns(scan_names, mod_, mcand);
            let t2 = if (tops.is_none() || (xa_o2_body_mentions_tbl_loop(tops, t1)).is_none()) {
                t1
            } else {
                xa_o2_mlin_scan_loop(xa_o2_rlin_push3(tops, None, None, None), "", mod_, t1)
            };
            xa_o2_mlin_finalize(names, funs, t2, None)
        }
    };
    let rtbl = if rcand.is_none() {
        None
    } else {
        {
            let t1 = xa_o2_rlin_scan_defuns(scan_names, mod_, rcand);
            let t2 = if (tops.is_none() || (xa_o2_body_mentions_tbl_loop(tops, t1)).is_none()) {
                t1
            } else {
                xa_o2_rlin_scan_loop(xa_o2_rlin_push3(tops, None, None, None), "", mod_, t1)
            };
            xa_o2_vlin_finalize(names, funs, t2, None)
        }
    };
    vec![ctbl, vtbl, mtbl, rtbl]
}

/// `pmap-vec` worker running one independent `-O2` lintbl analysis: the FBIP tables, `noalloc`, `totaltbl`, the
/// bounds-check table, or a no-op filler (`nil`) that keeps the wave at the pool's 4-task minimum.
pub fn xa_o2_lintbl_task(task: Val) -> Val {
    let tag = head(task);
    let a = tail(task);
    if al_eq(tag, sym("fbip")) {
        xa_o2_lintbl_fbip(nth(0, a), nth(1, a), nth(2, a), nth(3, a), nth(4, a), nth(5, a), nth(6, a), nth(7, a))
    } else if al_eq(tag, sym("na")) {
        xa_o2_compute_noalloc_with(nth(0, a), nth(1, a), nth(2, a))
    } else if al_eq(tag, sym("tt")) {
        xa_o2_compute_totaltbl_with(nth(0, a), nth(1, a))
    } else if al_eq(tag, sym("bce")) {
        xa_o2_compute_bcetbl_with(nth(0, a), nth(1, a), nth(2, a), nth(3, a))
    } else {
        None
    }
}

/// Builds the 7-table `-O2` inter-procedural analysis bundle (FBIP linearity, `noalloc`, `totaltbl`, `bcetbl`),
/// using unified single-pass FBIP seeding and caller pre-filtering, precomputed `fseed`/`hasraw`/`mres-tbl`, and reusing
/// `noalloc`/`totaltbl` when AST rewriting made no changes. The analyses are mutually independent, so non-sandbox
/// modules with >=32 defs run them as one 4-task `pmap-vec` wave (in sequential order, so traps keep their precedence).
pub fn xa_o2_compute_lintbl_mres(mod_: Val, reuse: Val, noalloc0: Val, totaltbl0: Val, fseed: Val, hasraw: Val, mres_tbl: Val) -> Val {
    let names = xa_cmod_xcmfunord(mod_);
    let funs = xa_cmod_xcmfuns(mod_);
    let tops = xa_cmod_xcmtops(mod_);
    let exps = xa_cmod_xcmexports(mod_);
    let hasexps = exps.is_none().is_none();
    let expset = xa_fp_build_exp_set(exps, None);
    let par_p = (xa_cmod_sandbox_p(mod_).is_none() && (xa_list_len(names) >= 32));
    let rv = if al_truthy(&(par_p)) {
        pmap_vec(
            xa_o2_lintbl_task,
            vec![
                vec![sym("fbip"), mod_, names, funs, tops, hasexps, expset, fseed, mres_tbl],
                (if al_truthy(&(reuse)) { vec![sym("nop")] } else { vec![sym("na"), mod_, hasraw, mres_tbl] }),
                (if al_truthy(&(reuse)) { vec![sym("nop")] } else { vec![sym("tt"), mod_, mres_tbl] }),
                vec![sym("bce"), mod_, hasexps, expset, mres_tbl]
            ]
        )
    } else {
        None
    };
    let fb = if al_truthy(&(par_p)) {
        al_at(rv, 0)
    } else {
        xa_o2_lintbl_fbip(mod_, names, funs, tops, hasexps, expset, fseed, mres_tbl)
    };
    let ctbl = nth(0, fb);
    let vtbl = nth(1, fb);
    let mtbl = nth(2, fb);
    let rtbl = nth(3, fb);
    let noalloc = (if al_truthy(&(reuse)) { noalloc0 } else { (if al_truthy(&(par_p)) { al_at(rv, 1) } else { xa_o2_compute_noalloc_with(mod_, hasraw, mres_tbl) }) });
    let totaltbl = (if al_truthy(&(reuse)) { totaltbl0 } else { (if al_truthy(&(par_p)) { al_at(rv, 2) } else { xa_o2_compute_totaltbl_with(mod_, mres_tbl) }) });
    let bcetbl = if al_truthy(&(par_p)) {
        al_at(rv, 3)
    } else {
        xa_o2_compute_bcetbl_with(mod_, hasexps, expset, mres_tbl)
    };
    if (ctbl.is_none() &&
        vtbl.is_none() &&
        mtbl.is_none() &&
        rtbl.is_none() &&
        noalloc.is_none() &&
        totaltbl.is_none() &&
        bcetbl.is_none()) {
        None
    } else {
        vec![ctbl, vtbl, mtbl, rtbl, noalloc, totaltbl, bcetbl]
    }
}

/// Push all elements of a vector onto the depth-check worklist at depth `d`.
pub fn xa_ast_depth_push_vec(v: Val, i: Val, d: Val, stk: Val) -> Val {
    if (i < 0) {
        stk
    } else {
        xa_ast_depth_push_vec(v, al_wrap((i - 1)), d, cons(cons(al_at(v, i), d), stk))
    }
}

/// Walk a list spine iteratively at depth `d` (matching `rt_msg_encode`/`rt_w2p_enc_val` spine encoding),
/// pushing nested pair/vector elements at depth `d + 1` onto `stk`.
pub fn xa_ast_depth_scan_list(xs: Val, d: Val, lim: Val, stk: Val) -> Val {
    if pairp(xs) {
        let hd = head(xs);
        if (pairp(hd) || vecp(hd)) {
            if (d >= lim) {
                true
            } else {
                xa_ast_depth_scan_list(tail(xs), d, lim, cons(cons(hd, al_wrap((d + 1))), stk))
            }
        } else {
            xa_ast_depth_scan_list(tail(xs), d, lim, stk)
        }
    } else if vecp(xs) {
        if (d >= lim) {
            true
        } else {
            xa_ast_depth_loop(cons(cons(xs, al_wrap((d + 1))), stk), lim)
        }
    } else {
        xa_ast_depth_loop(stk, lim)
    }
}

/// Explicit-stack traversal checking whether an S-expression / vector tree exceeds `lim` IPC nesting depth.
pub fn xa_ast_depth_loop(stk: Val, lim: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let x = head(it);
        let d = tail(it);
        if (d > lim) {
            true
        } else if pairp(x) {
            xa_ast_depth_scan_list(x, d, lim, rem)
        } else if vecp(x) {
            if (d >= lim) {
                true
            } else {
                xa_ast_depth_loop(xa_ast_depth_push_vec(x, al_wrap((x.len() - 1)), al_wrap((d + 1)), rem), lim)
            }
        } else {
            xa_ast_depth_loop(rem, lim)
        }
    }
}

/// Return true if `x` exceeds `lim` nesting depth (matching `pmap-vec` IPC's spine-iterative encoding).
pub fn xa_ast_exceeds_depth_p(x: Val, lim: Val) -> Val {
    if (pairp(x) || vecp(x)) {
        xa_ast_depth_loop(vec![cons(x, 0)], lim)
    } else {
        None
    }
}

/// Pushes element pairs of two equal-length vectors onto the AST equality worklist.
pub fn xa_ast_equal_push_vec(a: Val, b: Val, i: Val, stk: Val) -> Val {
    if (i < 0) {
        stk
    } else {
        xa_ast_equal_push_vec(a, b, al_wrap((i - 1)), cons(cons(al_vec_ref(a, i), al_vec_ref(b, i)), stk))
    }
}

/// Explicit-stack structural equality step for arbitrarily deep ASTs, avoiding runtime `equal`'s 512-level cap.
pub fn xa_ast_equal_step(a: Val, b: Val, stk: Val) -> Val {
    if al_eq(a, b) {
        if f64p(a) {
            if (a == b) {
                if stk.is_none() {
                    true
                } else {
                    xa_ast_equal_step(head(head(stk)), tail(head(stk)), tail(stk))
                }
            } else {
                None
            }
        } else if stk.is_none() {
            true
        } else {
            xa_ast_equal_step(head(head(stk)), tail(head(stk)), tail(stk))
        }
    } else if (pairp(a) && pairp(b)) {
        let ha = head(a);
        let hb = head(b);
        let ta = tail(a);
        let tb = tail(b);
        if al_eq(ha, hb) {
            if f64p(ha) {
                if (ha == hb) {
                    xa_ast_equal_step(ta, tb, stk)
                } else {
                    None
                }
            } else {
                xa_ast_equal_step(ta, tb, stk)
            }
        } else if ((pairp(ha) && pairp(hb)) || (vecp(ha) && vecp(hb))) {
            if (ta.is_none() && tb.is_none()) {
                xa_ast_equal_step(ha, hb, stk)
            } else {
                xa_ast_equal_step(ha, hb, cons(cons(ta, tb), stk))
            }
        } else if (pairp(ha) || pairp(hb) || vecp(ha) || vecp(hb)) {
            None
        } else if (ha == hb) {
            xa_ast_equal_step(ta, tb, stk)
        } else {
            None
        }
    } else if (vecp(a) && vecp(b)) {
        let na = a.len();
        if (!(na == b.len())) {
            None
        } else {
            let nstk = xa_ast_equal_push_vec(a, b, al_wrap((na - 1)), stk);
            if nstk.is_none() {
                true
            } else {
                xa_ast_equal_step(head(head(nstk)), tail(head(nstk)), tail(nstk))
            }
        }
    } else if (pairp(a) || pairp(b) || vecp(a) || vecp(b)) {
        None
    } else if (a == b) {
        if stk.is_none() {
            true
        } else {
            xa_ast_equal_step(head(head(stk)), tail(head(stk)), tail(stk))
        }
    } else {
        None
    }
}

/// Structural equality for AST expressions and bodies of arbitrary depth without hitting `equal`'s 512-level cap.
pub fn xa_ast_equal_p(a: Val, b: Val) -> Val {
    xa_ast_equal_step(a, b, None)
}

/// Decide whether a function's 1-expression body may be inlined by `xa-o2-try-inline-ctor-acc` or `xa-typ-fn-returns-raw-i64-p`
/// so `stub-funs` retains it verbatim for parallel `-O2` workers while stripping all other function bodies.
pub fn xa_o2_rw_keep_frec_p(frec: Val) -> Val {
    let body = nth(3, frec);
    if (body.is_none() || (!tail(body).is_none())) {
        None
    } else {
        let b0 = head(body);
        if (pairp(b0).is_none() || symbolp(head(b0)).is_none()) {
            None
        } else {
            let bh = head(b0).to_string();
            let arity = nth(1, frec);
            let params = nth(2, frec);
            if ((bh == "vec") ||
                (bh == "__xa_raw_f64_struct") ||
                (bh == "__xa_raw_i64_struct") ||
                (bh == "vec-ref") ||
                (bh == "__xa_raw_f64_ref") ||
                (bh == "__xa_raw_i64_ref")) {
                (xa_ast_exceeds_depth_p(body, 200)).is_none()
            } else if ((arity == 1) &&
                pairp(params) &&
                symbolp(head(params)) &&
                (al_truthy(&(xa_o2_adt_acc_body_p(b0, head(params).to_string(), None))) ||
                    al_truthy(&(xa_o2_pred_body_p(b0, head(params).to_string(), None))))) {
                (xa_ast_exceeds_depth_p(body, 200)).is_none()
            } else {
                None
            }
        }
    }
}

/// Build a compact stub function table for parallel `-O2` rewrite workers (keeping inlineable ctor/acc/pred bodies,
/// stripping all other AST bodies to `(list 0)` so IPC never ships the full module AST to every worker).
pub fn xa_o2_rw_build_stubs(names: Val, funs: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fn_ = head(names);
        let frec = xa_sb_get_val(fn_, funs);
        if frec.is_none() {
            xa_o2_rw_build_stubs(tail(names), funs, acc)
        } else {
            let stub = if al_truthy(&(xa_o2_rw_keep_frec_p(frec))) {
                frec
            } else {
                vec![head(frec), nth(1, frec), None, (if (nth(3, frec)).is_none() { None } else { vec![0] })]
            };
            xa_o2_rw_build_stubs(tail(names), funs, xa_sb_put(fn_, stub, acc))
        }
    }
}

/// Precompute single-return status (`1` vs `2`) for every `noalloc0` function so parallel CSE never needs callee AST bodies.
pub fn xa_o2_precompute_noalloc_retcnts(names: Val, noalloc0: Val, funs: Val, globs: Val, retcnts: Val) -> Val {
    if names.is_none() {
        retcnts
    } else {
        let fn_ = head(names);
        if (al_truthy(&(xa_sb_has_p(fn_, noalloc0))) && (xa_sb_get_val(fn_, retcnts)).is_none()) {
            let v = (if al_truthy(&(xa_o2_function_single_ret_p(fn_, funs, globs, retcnts))) { 1 } else { 2 });
            xa_o2_precompute_noalloc_retcnts(tail(names), noalloc0, funs, globs, xa_sb_put(fn_, v, retcnts))
        } else {
            xa_o2_precompute_noalloc_retcnts(tail(names), noalloc0, funs, globs, retcnts)
        }
    }
}

/// Partition functions into depth-safe `(fn frec mres)` items (<=200) for parallel `-O2` rewriting and `deep` names for sequential fallback.
pub fn xa_o2_rw_collect_items(names: Val, funs: Val, mres_tbl: Val, safe: Val, deep: Val) -> Val {
    if names.is_none() {
        cons(reverse(safe), reverse(deep))
    } else {
        let fn_ = head(names);
        let frec = xa_sb_get_val(fn_, funs);
        let body = (if frec.is_none() { None } else { nth(3, frec) });
        if (frec.is_none() || body.is_none()) {
            xa_o2_rw_collect_items(tail(names), funs, mres_tbl, safe, deep)
        } else if al_truthy(&(xa_ast_exceeds_depth_p(body, 200))) {
            xa_o2_rw_collect_items(tail(names), funs, mres_tbl, safe, cons(fn_, deep))
        } else {
            xa_o2_rw_collect_items(tail(names), funs, mres_tbl, cons(vec![fn_, frec, xa_sb_get_val(fn_, mres_tbl)], safe), deep)
        }
    }
}

/// Worker running `-O2` AST rewrites over one chunk of `(fn frec mres)` items using compact `stub-funs` and computing
/// updated `mres` in parallel; returns `(fn nfrec nmres)` or `(deep . fn)` for >200-deep rewritten bodies.
pub fn xa_o2_rw_chunk_loop(items: Val, stubs: Val, globs: Val, fseed: Val, tfn: Val, typtbl: Val, totaltbl0: Val, noalloc0: Val, fncaps: Val, hasraw: Val, retcnts: Val, utbl: Val, acc: Val) -> Val {
    if items.is_none() {
        reverse(acc)
    } else {
        let it = head(items);
        let fn_ = nth(0, it);
        let frec = nth(1, it);
        let mhit = nth(2, it);
        let params = nth(2, frec);
        let body = nth(3, frec);
        let ft0 = (if typtbl.is_none() { None } else { head(typtbl) });
        let fhit = xa_sb_get_val(fn_, ft0);
        let ptypes = (if fhit.is_none() { None } else { head(fhit) });
        let mset = nth(2, (if (!mhit.is_none()) { mhit } else { xa_analyze_fn_body_with(params, body) }));
        let allowbig = xa_o2_raw_i64_ctor_body_p(fn_, body, typtbl);
        let tenv0 = xa_typ_env_bind_params(params, ptypes, None);
        let sfenv0 = xa_o2_sfenv_init_params(params, ptypes, allowbig, mset, None);
        let ctxinfo = vec![
            fn_,
            stubs,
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
        let rw = xa_o2_rw_fixpt_pseed(body, pseed, stubs, mset, globs, ctxinfo, tenv0, sfenv0, 0, None);
        let nbody = head(rw);
        let fchg = tail(rw);
        let nacc = if al_truthy(&(fchg)) {
            if al_truthy(&(xa_ast_exceeds_depth_p(nbody, 200))) {
                cons(cons(sym("deep"), fn_), acc)
            } else {
                {
                    let nfrec = vec![nth(0, frec), nth(1, frec), params, nbody];
                    let nmres = xa_analyze_fn_body_with(params, nbody);
                    cons(vec![fn_, nfrec, nmres], acc)
                }
            }
        } else {
            acc
        };
        xa_o2_rw_chunk_loop(tail(items), stubs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, utbl, nacc)
    }
}

/// `pmap-vec` worker entry rewriting one slice of functions under `-O2`.
pub fn xa_o2_rw_chunk_worker(task: Val) -> Val {
    xa_o2_rw_chunk_loop(nth(0, task), nth(1, task), nth(2, task), nth(3, task), nth(4, task), nth(5, task), nth(6, task), nth(7, task), nth(8, task), nth(9, task), nth(10, task), nth(11, task), None)
}

/// Split a name list into `k` contiguous slices for parallel `-O2` AST rewriting.
pub fn xa_o2_split_names_loop(names: Val, remk: Val, q: Val, r: Val, acc: Val) -> Val {
    if (remk <= 0) {
        reverse(acc)
    } else {
        let sz = al_wrap((q + (if (r > 0) { 1 } else { 0 })));
        let sp = xa_take_drop(names, sz, None);
        xa_o2_split_names_loop(tail(sp), al_wrap((remk - 1)), q, (if (r > 0) { al_wrap((r - 1)) } else { 0 }), cons(head(sp), acc))
    }
}

/// Build a vector of parallel worker tasks from split `(fn frec mres)` chunks and compact `stub-funs`.
pub fn xa_o2_mk_rw_tasks_loop(chunks: Val, stubs: Val, globs: Val, fseed: Val, tfn: Val, typtbl: Val, totaltbl0: Val, noalloc0: Val, fncaps: Val, hasraw: Val, retcnts: Val, utbl: Val, acc: Val) -> Val {
    if chunks.is_none() {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_o2_mk_rw_tasks_loop(tail(chunks), stubs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, utbl, cons(
            vec![
                head(chunks),
                stubs,
                globs,
                fseed,
                tfn,
                typtbl,
                totaltbl0,
                noalloc0,
                fncaps,
                hasraw,
                retcnts,
                utbl
            ],
            acc
        ))
    }
}

/// Apply one worker's `(fn nfrec nmres)` updates onto `funs` and `mres`, collecting `(deep . fn)` names for sequential fallback.
pub fn xa_o2_apply_rw_updates_mres(upds: Val, funs: Val, mres: Val, chg: Val, deep: Val) -> Val {
    if upds.is_none() {
        vec![funs, chg, deep, mres]
    } else {
        let u = head(upds);
        if al_eq(head(u), sym("deep")) {
            xa_o2_apply_rw_updates_mres(tail(upds), funs, mres, true, cons(tail(u), deep))
        } else {
            let fn_ = nth(0, u);
            let nfrec = nth(1, u);
            let wmr = nth(2, u);
            let nmres = (if mres.is_none() { None } else { xa_sb_put(fn_, wmr, mres) });
            xa_o2_apply_rw_updates_mres(tail(upds), xa_sb_put(fn_, nfrec, funs), nmres, true, deep)
        }
    }
}

/// Merge all parallel `-O2` worker update lists into `funs` and `mres` in deterministic chunk order.
pub fn xa_o2_merge_rw_vec_mres(res_vec: Val, idx: Val, n: Val, funs: Val, mres: Val, chg: Val, deep: Val) -> Val {
    if (idx >= n) {
        vec![funs, chg, reverse(deep), mres]
    } else {
        let pr = xa_o2_apply_rw_updates_mres(al_at(res_vec, idx), funs, mres, chg, deep);
        xa_o2_merge_rw_vec_mres(res_vec, al_wrap((idx + 1)), n, nth(0, pr), nth(3, pr), nth(1, pr), nth(2, pr))
    }
}

/// Run `-O2` AST rewrites across all functions (parallelizing via `pmap-vec` with compact `stub-funs` and 4/8/16 workers
/// for non-sandbox modules with >=160 defs), reusing and updating `mres-tbl` and returning `(list funs chg mres1)`.
/// The two paths are not interchangeable: the sequential loop lets later functions see earlier rewritten bodies (e.g.
/// generated constructors/accessors), while workers see the original stubs, so moving this threshold changes `-O2` code.
pub fn xa_o2_rw_defuns_par_mres(names: Val, funs: Val, globs: Val, fseed: Val, tfn: Val, typtbl: Val, totaltbl0: Val, noalloc0: Val, fncaps: Val, hasraw: Val, retcnts: Val, mres_tbl: Val, sb: Val, utbl: Val) -> Val {
    let n = xa_list_len(names);
    if (sb.is_none() && (n >= 160)) {
        let pr = xa_o2_rw_collect_items(names, funs, mres_tbl, None, None);
        let safe = head(pr);
        let deep0 = tail(pr);
        let ns = xa_list_len(safe);
        if (ns < 80) {
            xa_o2_rw_defuns_loop_mres(names, funs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, mres_tbl, None, utbl)
        } else {
            let stubs = xa_o2_rw_build_stubs(names, funs, None);
            let retcnts1 = if noalloc0.is_none() {
                retcnts
            } else {
                xa_o2_precompute_noalloc_retcnts(names, noalloc0, funs, globs, retcnts)
            };
            let nw = (if (ns >= 640) { 16 } else { (if (ns >= 320) { 8 } else { 4 }) });
            let chunks = xa_o2_split_names_loop(safe, nw, al_wrap(al_div(ns, nw)), al_mod(ns, nw), None);
            let tasks = xa_o2_mk_rw_tasks_loop(chunks, stubs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts1, utbl, None);
            let res_vec = pmap_vec(xa_o2_rw_chunk_worker, tasks);
            let mr = xa_o2_merge_rw_vec_mres(res_vec, 0, res_vec.len(), funs, mres_tbl, None, None);
            let funs1 = nth(0, mr);
            let chg1 = nth(1, mr);
            let deep = xa_append_fast(deep0, nth(2, mr));
            let mres1 = nth(3, mr);
            if deep.is_none() {
                vec![funs1, chg1, mres1]
            } else {
                xa_o2_rw_defuns_loop_mres(deep, funs1, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts1, mres1, chg1, utbl)
            }
        }
    } else {
        xa_o2_rw_defuns_loop_mres(names, funs, globs, fseed, tfn, typtbl, totaltbl0, noalloc0, fncaps, hasraw, retcnts, mres_tbl, None, utbl)
    }
}

/// Top-level `-O2` AST optimization driver reusing precomputed `mres0` (also after a stripping pass that left the function
/// table and order untouched), optionally skipping redundant generic pre-check when callers already ran
/// `xa-o2-precheck-types-with`, and returning `(list mod2 rwchg mres1)`.
pub fn xa_o2_transform_mod_mres_opts(mod0: Val, mres0: Val, skip_gchk: Val) -> Val {
    let tt0 = xa_cmod_typtbl(mod0);
    let st0 = (if tt0.is_none() { None } else { head(tail(tt0)) });
    let notc = (!(xa_nth_safe(6, xa_cmod_cflags(mod0))).is_none());
    let hasgen0 = al_or(
        xa_cmod_strict_types_p(mod0),
        || if (!st0.is_none()) {
            al_or(
                xa_sb_has_p(" ?has_gen", st0),
                || al_or(
                    if al_truthy(&(xa_sb_has_p(" ?has_ho_strong", st0))) {
                        ((!al_truthy(&(xa_typ_table_empty_p(tt0)))) || xa_cmod_sandbox_p(mod0).is_none())
                    } else {
                        None
                    },
                    || if al_truthy(&(xa_sb_has_p(" ?has_ho", st0))) {
                        (!al_truthy(&(xa_typ_table_empty_p(tt0))))
                    } else {
                        None
                    }
                )
            )
        } else {
            None
        }
    );
    let _gchk = if (skip_gchk.is_none() &&
            notc.is_none() &&
            al_truthy(&(hasgen0)) &&
            (xa_sb_has_p(" ?o2_transformed", st0)).is_none()) {
        xa_infer_types_mod_opts(xa_infer_fixparams_with(mod0, mres0), true, None)
    } else {
        None
    };
    let mod_ = xa_strip_let_ann_mod(mod0);
    let names = xa_cmod_xcmfunord(mod_);
    let funs0 = xa_cmod_xcmfuns(mod_);
    let sb = xa_cmod_sandbox_p(mod_);
    let mr0 = if ((!mres0.is_none()) &&
            (al_eq(mod_, mod0) ||
                (al_eq(funs0, xa_cmod_xcmfuns(mod0)) && al_eq(names, xa_cmod_xcmfunord(mod0))))) {
        mres0
    } else {
        xa_o2_mres_build(names, funs0, None)
    };
    let fseed = xa_o2_bshad_fns(names, None);
    let totaltbl0 = xa_o2_compute_totaltbl_with(mod_, mr0);
    let rw_total = if al_truthy(&(notc)) {
        {
            let tt = xa_cmod_typtbl(mod_);
            xa_o2_total_guard_free(names, totaltbl0, (if tt.is_none() { None } else { head(tt) }), None)
        }
    } else {
        totaltbl0
    };
    let hasraw = xa_o2_mod_has_raw_struct_p(mod_);
    let sr0 = xa_o2_noalloc_seed_with(names, funs0, hasraw, mr0, None, None);
    let noalloc0 = xa_o2_noalloc_fixpt(tail(sr0), funs0, head(sr0), hasraw);
    let rwr = xa_o2_rw_defuns_par_mres(names, funs0, xa_cmod_xcmglobs(mod_), fseed, xa_cmod_trace_fn(mod_), (if al_truthy(&(notc)) { None } else { xa_cmod_typtbl(mod_) }), rw_total, noalloc0, xa_cmod_fncaps(mod_), hasraw, xa_nth_safe(5, xa_cmod_cflags(mod_)), mr0, sb, xa_cmod_utbl(mod_));
    let nfuns = nth(0, rwr);
    let rwchg = nth(1, rwr);
    let mres1 = nth(2, rwr);
    let v = tail(tail(tail(mod_)));
    let mod1a = (if al_truthy(&(rwchg)) { xa_cmod_with_v(mod_, map_put(v, 0, nfuns)) } else { mod_ });
    let tt1 = xa_cmod_typtbl(mod1a);
    let st1 = (if tt1.is_none() { None } else { head(tail(tt1)) });
    let mod1 = if ((!st1.is_none()) && al_truthy(&(hasgen0))) {
        xa_cmod_set_typtbl(mod1a, vec![head(tt1), xa_sb_put(" ?o2_transformed", true, st1)])
    } else {
        mod1a
    };
    let lintbl = xa_o2_compute_lintbl_mres(mod1, rwchg.is_none(), noalloc0, totaltbl0, fseed, hasraw, mres1);
    let mod2 = xa_cmod_set_lintbl(
        xa_cmod_set_o2(
            mod1,
            vec![
                true,
                None,
                xa_cmod_typtbl(mod1),
                xa_cmod_cflags(mod1),
                xa_cmod_retguard(mod1),
                xa_cmod_extra(mod1)
            ]
        ),
        lintbl
    );
    vec![mod2, rwchg, mres1]
}

/// Linear string membership test used when querying FBIP linear-ownership parameter lists.
pub fn xa_o2_str_in_list_p(s: String, xs: XaCompAnaStrList) -> bool {
    if xs.is_none() {
        None
    } else if (s == head(xs)) {
        true
    } else {
        xa_o2_str_in_list_p(s, tail(xs))
    }
}

/// Queries whether a function parameter is certified for FBIP in-place HAMT map updates in `lintbl`.
pub fn xa_o2_param_mlin_p(fname: Val, pname: Val, mod_: Val) -> Val {
    let mtbl = xa_lintbl_map(xa_cmod_lintbl(mod_));
    if mtbl.is_none() {
        None
    } else {
        let hit = xa_sb_get_val(fname, mtbl);
        if hit.is_none() {
            None
        } else {
            xa_o2_str_in_list_p(pname, hit)
        }
    }
}

/// Queries whether a function parameter is certified for FBIP in-place destructive `reverse` in `lintbl`.
pub fn xa_o2_param_rlin_p(fname: Val, pname: Val, mod_: Val) -> Val {
    let rtbl = xa_lintbl_rev(xa_cmod_lintbl(mod_));
    if rtbl.is_none() {
        None
    } else {
        let hit = xa_sb_get_val(fname, rtbl);
        if hit.is_none() {
            None
        } else {
            xa_o2_str_in_list_p(pname, hit)
        }
    }
}

/// Enforces static `--caps` permission for a builtin during `-O2` precheck to match `-O1` codegen rejections.
pub fn xa_o2_pre_cap_guard(hname: Val, cspec: Val) -> Val {
    if cspec.is_none() {
        true
    } else {
        let rc = xa_op_required_cap(hname);
        if ((!rc.is_none()) && (xa_cap_allowed_p(rc, tail(cspec))).is_none()) {
            panic!("{}", concat("Capability error in codegen: ", concat(hname, concat(" requires capability ", rc))));
        } else {
            true
        }
    }
}

/// `xa-o2-pre-cap-guard` for a direct builtin call, using its call-site capability (`xa-op-call-required-cap`).
pub fn xa_o2_pre_call_cap_guard(hname: Val, args: Val, cspec: Val) -> Val {
    if cspec.is_none() {
        true
    } else {
        let rc = xa_op_call_required_cap(hname, args);
        if ((!rc.is_none()) && (xa_cap_allowed_p(rc, tail(cspec))).is_none()) {
            panic!("{}", concat("Capability error in codegen: ", concat(hname, concat(" requires capability ", rc))));
        } else {
            true
        }
    }
}

/// Validates `let`/`let*` binding lists are proper lists of 2-element `(sym expr)` pairs during `-O2` precheck.
pub fn xa_o2_pre_let_bnds_ok_p(bnds: Val) -> Val {
    if bnds.is_none() {
        true
    } else if pairp(bnds).is_none() {
        None
    } else {
        let b = head(bnds);
        if (pairp(b) &&
            al_truthy(&(xa_proper_list_p(b))) &&
            symbolp(head(b)) &&
            pairp(tail(b)) &&
            tail(tail(b)).is_none()) {
            xa_o2_pre_let_bnds_ok_p(tail(bnds))
        } else {
            None
        }
    }
}

/// Queues `let*` RHSs and body with sequentially extended lexical scope for `-O2` precheck.
pub fn xa_o2_pre_push_letstar(bnds: Val, body: Val, lex: Val, stk: Val) -> Val {
    if bnds.is_none() {
        xa_push_exprs_with(lex, stk, body)
    } else {
        let b = head(bnds);
        let s1 = cons(cons(nth(1, b), lex), stk);
        xa_o2_pre_push_letstar(tail(bnds), body, xa_avl_put(head(b).to_string(), true, lex), s1)
    }
}

/// Validates `cond` clauses and queues expressions up to the first unconditional catch-all (`t`/`else`/`otherwise`).
pub fn xa_o2_pre_push_cond(cls: Val, lex: Val, funs: Val, globs: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        if (pairp(cl).is_none() || xa_proper_list_p(cl).is_none()) {
            panic!("{}", "Malformed cond clause");
        } else {
            let tst = head(cl);
            let iscatch = if ((tst == true) && (xa_sb_has_p("t", lex)).is_none()) {
                true
            } else {
                if ((tst == sym("else")) || (tst == sym("otherwise"))) {
                    xa_o2_tf_cond_kw_p(tst, lex, funs, globs)
                } else {
                    None
                }
            };
            if al_truthy(&(iscatch)) {
                xa_push_exprs_with(lex, stk, tail(cl))
            } else {
                xa_o2_pre_push_cond(tail(cls), lex, funs, globs, xa_push_exprs_with(lex, stk, cl))
            }
        }
    }
}

/// Validates `case` clauses and queues bodies up to the first default arm (`else`/`t`) during `-O2` precheck.
pub fn xa_o2_pre_push_case(cls: Val, lex: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        if (pairp(cl).is_none() || xa_proper_list_p(cl).is_none()) {
            panic!("{}", "Malformed case clause");
        } else {
            let s1 = xa_push_exprs_with(lex, stk, tail(cl));
            if al_truthy(&(xa_case_is_def_head_p(head(cl)))) {
                s1
            } else {
                xa_o2_pre_push_case(tail(cls), lex, s1)
            }
        }
    }
}

/// Whitelist of compiler-synthesized internal range/paren/subtag helpers accepted by `-O2` precheck at fixed arities.
pub fn xa_o2_pre_special_call_p(hn: Val, argc: Val) -> Val {
    (
        ((hn == "xa-std-lparen") && (argc == 0)) ||
        (
            ((hn == "xa-std-rparen") && (argc == 0)) ||
            (
                ((hn == "__xa_plain_vec_p") && (argc == 1)) ||
                (
                    ((hn == "__xa_raw_f64_struct_p") && (argc == 3)) ||
                    (
                        ((hn == "__xa_raw_i64_struct_p") && (argc == 3)) ||
                        (
                            ((hn == "__xa_str_range_to_sym") && (argc == 3)) ||
                            (
                                ((hn == "__xa_str_range_to_str") && (argc == 3)) ||
                                (
                                    ((hn == "__xa_slice_chk") && (argc == 3)) ||
                                    (
                                        ((hn == "__xa_map_get_str_range") && (argc == 4)) ||
                                        ((hn == "__xa_str_range_eq") && (argc == 4))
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

/// Validates call arity (<=1030 args), capability permission, and binding existence for `-O2` == `-O1` error parity.
pub fn xa_o2_pre_check_call(hn: Val, args: Val, argc: Val, lex: Val, rem: Val, funs: Val, globs: Val, cspec: Val, intop: Val) -> Val {
    if ((hn == "__xa_par_vec") ||
        (hn == "__xa_par_ref") ||
        (hn == "__xa_par_run") ||
        (hn == "__xa_future") ||
        (hn == "__xa_ffi_cb")) {
        let _ac = (if (hn == "__xa_par_vec") { true } else { (if (hn == "__xa_par_ref") { xa_arity_check(hn, cons(2, 2), argc) } else { (if (hn == "__xa_ffi_cb") { {
            xa_o2_pre_cap_guard(hn, cspec);
            xa_arity_check(hn, cons(3, 3), argc)
        } } else { xa_arity_check(hn, cons(1, 1), argc) }) }) });
        xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
    } else if (!(xa_sb_has_p(hn, lex)).is_none()) {
        xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
    } else if al_truthy(&(xa_o2_pre_special_call_p(hn, argc))) {
        xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
    } else {
        let fhit = xa_sb_get(hn, funs);
        if fhit.is_none().is_none() {
            let frec = tail(fhit);
            let ar = nth(1, frec);
            let _ac = (if (ar < 0) { true } else { xa_arity_check(hn, cons(ar, ar), argc) });
            if (argc > 1030) {
                panic!("{}", "Too many call arguments (max 1030)");
            } else {
                xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
            }
        } else {
            let bn = xa_bi_name(hn);
            let binfo = xa_builtin_info(bn);
            if binfo.is_none().is_none() {
                let _cg = xa_o2_pre_call_cap_guard(bn, args, cspec);
                let _ac = xa_arity_check(bn, xa_builtin_arity_range(bn, head(binfo)), argc);
                xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
            } else if ((hn == "t") || (hn == "nil")) {
                xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
            } else {
                panic!("{}", concat("Unbound variable: ", hn));
            }
        }
    }
}

/// Single-pass explicit-stack validator matching every `-O1` compile-time rejection before `-O2` DCE/folding
/// can erase dead errors.
pub fn xa_o2_pre_loop(stk: Val, funs: Val, globs: Val, cspec: Val, intop: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let expr = head(top);
        let lex = tail(top);
        if (expr.is_none() || numberp(expr) || stringp(expr) || al_eq(expr, true)) {
            xa_o2_pre_loop(rem, funs, globs, cspec, intop)
        } else if symbolp(expr) {
            let nm = expr.to_string();
            if (al_truthy(&(xa_sb_has_p(nm, lex))) ||
                (nm == "t") ||
                (nm == "nil") ||
                al_truthy(&(xa_sb_has_p(nm, funs)))) {
                xa_o2_pre_loop(rem, funs, globs, cspec, intop)
            } else {
                let bn = xa_bi_name(nm);
                if (!xa_builtin_info(bn).is_none()) {
                    let _cg = xa_o2_pre_cap_guard(bn, cspec);
                    xa_o2_pre_loop(rem, funs, globs, cspec, intop)
                } else {
                    panic!("{}", concat("Unbound variable: ", nm));
                }
            }
        } else if pairp(expr).is_none() {
            xa_o2_pre_loop(rem, funs, globs, cspec, intop)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            let argc = xa_chk_plen(args, 0);
            if (argc < 0) {
                panic!("{}", "Malformed form: improper list");
            } else if symbolp(hd).is_none() {
                xa_o2_pre_loop(xa_push_exprs_with(lex, rem, expr), funs, globs, cspec, intop)
            } else {
                let __xar_case_k = hd;
                if __xar_case_k == sym("quote") {
                    if (!(argc == 1)) {
                        panic!("{}", "Malformed quote form");
                    } else {
                        xa_o2_pre_loop(rem, funs, globs, cspec, intop)
                    }
                } else if __xar_case_k == sym("if") {
                    if ((argc < 2) || (argc > 3)) {
                        panic!("{}", "Malformed if form");
                    } else {
                        xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
                    }
                } else if __xar_case_k == sym("let") {
                    if ((argc < 1) || xa_o2_pre_let_bnds_ok_p(head(args)).is_none()) {
                        panic!("{}", "Malformed let form");
                    } else {
                        let bnds = head(args);
                        let s1 = xa_push_let_rhss(bnds, lex, rem);
                        let nlex = xa_sym_set_add_list(xa_o2_let_bnd_names(bnds, None), lex);
                        xa_o2_pre_loop(xa_push_exprs_with(nlex, s1, tail(args)), funs, globs, cspec, intop)
                    }
                } else if __xar_case_k == sym("let*") {
                    if ((argc < 1) || xa_o2_pre_let_bnds_ok_p(head(args)).is_none()) {
                        panic!("{}", "Malformed let* form");
                    } else {
                        xa_o2_pre_loop(xa_o2_pre_push_letstar(head(args), tail(args), lex, rem), funs, globs, cspec, intop)
                    }
                } else if __xar_case_k == sym("mv-let") {
                    if ((argc < 2) || xa_proper_list_p(head(args)).is_none()) {
                        panic!("{}", "Malformed mv-let form");
                    } else {
                        let _idok = xa_pure_id_chk(head(args));
                        let pns = xa_pure_param_names(head(args), None);
                        let nlex = xa_sym_set_add_list(pns, lex);
                        xa_o2_pre_loop(cons(cons(nth(1, args), lex), xa_push_exprs_with(nlex, rem, tail(tail(args)))), funs, globs, cspec, intop)
                    }
                } else if __xar_case_k == sym("lambda") {
                    if ((argc < 1) || xa_proper_list_p(head(args)).is_none()) {
                        panic!("{}", "Malformed lambda form");
                    } else if (xa_list_len(head(args)) > 1030) {
                        panic!("{}", "Too many function parameters (max 1030)");
                    } else {
                        let _idok = xa_pure_id_chk(head(args));
                        let lh = xa_parse_lambda_hdr(args);
                        let pns = nth(1, lh);
                        let lbody = nth(4, lh);
                        let _lmc = if al_truthy(&(intop)) {
                            xa_analyze_fn_body_with(xa_append_fast(pns, xa_avl_keys_stk(vec![lex], None)), lbody)
                        } else {
                            None
                        };
                        if (al_truthy(&(intop)) && head(_lmc).is_none().is_none()) {
                            panic!("{}", "Pure error: TAG_CELL mutable closure box is not supported");
                        } else {
                            let nlex = xa_sym_set_add_list(pns, lex);
                            xa_o2_pre_loop(xa_push_exprs_with(nlex, rem, lbody), funs, globs, cspec, intop)
                        }
                    }
                } else if __xar_case_k == sym("case") {
                    if (argc < 1) {
                        panic!("{}", "Malformed case form");
                    } else {
                        xa_o2_pre_loop(xa_o2_pre_push_case(tail(args), lex, cons(cons(head(args), lex), rem)), funs, globs, cspec, intop)
                    }
                } else if __xar_case_k == sym("cond") {
                    xa_o2_pre_loop(xa_o2_pre_push_cond(args, lex, funs, globs, rem), funs, globs, cspec, intop)
                } else if __xar_case_k == sym("setq") {
                    panic!("{}", "Pure error: Alien is strictly pure; setq is not supported");
                } else if __xar_case_k == sym("while") {
                    panic!("{}", "Pure error: Alien is strictly pure; while is not supported");
                } else if __xar_case_k == sym("defvar") {
                    panic!("{}", "Pure error: Alien is strictly pure; defvar is not supported");
                } else if __xar_case_k == sym("return-val") {
                    xa_o2_pre_loop((if pairp(args) { cons(cons(head(args), lex), rem) } else { rem }), funs, globs, cspec, intop)
                } else if __xar_case_k == sym("progn") || __xar_case_k == sym("and") || __xar_case_k == sym("or") || __xar_case_k == sym("values") || __xar_case_k == sym("with-arena") || __xar_case_k == sym("catch-return") {
                    xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
                } else {
                    let hn = hd.to_string();
                    if ((hn.len() > 0) && (al_at(hn, 0) == 95)) {
                        if (hn == "__xa_vec_lit") {
                            xa_o2_pre_loop(rem, funs, globs, cspec, intop)
                        } else if (hn == "__xa_contract_fail") {
                            xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
                        } else if (hn == "__xa_contract_nonnegative") {
                            let _ac = xa_arity_check(">=", cons(2, 2), argc);
                            xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
                        } else if ((hn == "__xa_raw_f64_struct") || (hn == "__xa_raw_i64_struct")) {
                            if (argc < 1) {
                                panic!("{}", concat("Malformed ", hn));
                            } else {
                                xa_o2_pre_loop(xa_push_exprs_with(lex, rem, tail(args)), funs, globs, cspec, intop)
                            }
                        } else if ((hn == "__xa_raw_f64_ref") || (hn == "__xa_raw_i64_ref")) {
                            if (!(argc == 2)) {
                                panic!("{}", concat("Malformed ", hn));
                            } else {
                                xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
                            }
                        } else if (hn == "__xa_plain_vec_p") {
                            if (!(argc == 1)) {
                                panic!("{}", "Malformed __xa_plain_vec_p");
                            } else {
                                xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
                            }
                        } else if ((hn == "__xa_raw_f64_struct_p") || (hn == "__xa_raw_i64_struct_p")) {
                            if (!(argc == 3)) {
                                panic!("{}", concat("Malformed ", hn));
                            } else {
                                xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
                            }
                        } else if (hn == "__xa_lam_ret") {
                            if ((!(argc == 1)) || stringp(head(args)).is_none()) {
                                panic!("{}", "Malformed __xa_lam_ret");
                            } else {
                                xa_o2_pre_loop(rem, funs, globs, cspec, intop)
                            }
                        } else if (hn == "__xa_setq") {
                            if ((!(argc == 2)) || symbolp(head(args)).is_none()) {
                                panic!("{}", "Malformed __xa_setq form");
                            } else {
                                let vnm = head(args).to_string();
                                if (xa_sb_has_p(vnm, lex)).is_none() {
                                    panic!("{}", concat("Pure error: __xa_setq requires unboxed local slot: ", vnm));
                                } else {
                                    xa_o2_pre_loop(cons(cons(nth(1, args), lex), rem), funs, globs, cspec, intop)
                                }
                            }
                        } else if (hn == "__xa_uniq") {
                            if ((argc < 2) || (argc > 3)) {
                                panic!("{}", "Malformed __xa_uniq form");
                            } else {
                                xa_o2_pre_loop(cons(cons(nth(1, args), lex), rem), funs, globs, cspec, intop)
                            }
                        } else if (hn == "__xa_while") {
                            if (argc < 1) {
                                panic!("{}", "Malformed __xa_while form");
                            } else {
                                xa_o2_pre_loop(xa_push_exprs_with(lex, rem, args), funs, globs, cspec, intop)
                            }
                        } else {
                            xa_o2_pre_check_call(hn, args, argc, lex, rem, funs, globs, cspec, intop)
                        }
                    } else {
                        xa_o2_pre_check_call(hn, args, argc, lex, rem, funs, globs, cspec, intop)
                    }
                }
            }
        }
    }
}

/// Validates parameter counts (<=1030), form shapes, `TAG_CELL` bans, and bodies for all module functions in
/// `-O2` precheck, reusing precomputed `mres-tbl` entries when available.
pub fn xa_o2_pre_check_defuns_with(names: Val, funs: Val, globs: Val, cspec: Val, mres_tbl: Val) -> Val {
    if names.is_none() {
        true
    } else {
        let fn_ = head(names);
        let frec = xa_sb_get_val(fn_, funs);
        if frec.is_none() {
            xa_o2_pre_check_defuns_with(tail(names), funs, globs, cspec, mres_tbl)
        } else {
            let params = nth(2, frec);
            let body = nth(3, frec);
            if body.is_none() {
                xa_o2_pre_check_defuns_with(tail(names), funs, globs, cspec, mres_tbl)
            } else if (xa_list_len(params) > 1030) {
                panic!("{}", "Too many function parameters (max 1030)");
            } else if (xa_proper_list_p(params).is_none() ||
                xa_o2_sc_all_syms_p(params).is_none() ||
                xa_proper_list_p(body).is_none()) {
                panic!("{}", concat("Malformed defun form: ", fn_));
            } else {
                let mhit = xa_sb_get_val(fn_, mres_tbl);
                let mc = (if (!mhit.is_none()) { mhit } else { xa_analyze_fn_body_with(params, body) });
                if head(mc).is_none().is_none() {
                    panic!("{}", "Pure error: TAG_CELL mutable closure box is not supported");
                } else {
                    let lex0 = xa_sym_set_add_list(params, None);
                    let _ok = xa_o2_pre_loop(xa_push_exprs_with(lex0, None, body), funs, globs, cspec, None);
                    xa_o2_pre_check_defuns_with(tail(names), funs, globs, cspec, mres_tbl)
                }
            }
        }
    }
}

/// Seed -O2 pre-check function table with (extern-c ...) declarations so FFI calls validate arity cleanly.
pub fn xa_o2_pre_seed_ffi_externs(exts: Val, funs: Val) -> Val {
    if exts.is_none() {
        funs
    } else {
        let d = head(exts);
        let anm = xa_ffi_ext_alien_name(d);
        let ar = xa_ffi_list_len(xa_ffi_ext_params(d));
        xa_o2_pre_seed_ffi_externs(tail(exts), xa_sb_put(anm, vec![None, ar], funs))
    }
}

/// Entry point running `-O1`-equivalent compile-time validation reusing precomputed `mres-tbl`.
pub fn xa_o2_precheck_mod_with(mod_: Val, mres_tbl: Val) -> Val {
    let gord = xa_cmod_xcmglobord(mod_);
    if (!gord.is_none()) {
        panic!("{}", concat("Pure error: mutable globals are not supported: ", tail(head(gord))));
    } else {
        let ffi = xa_cmod_ffi(mod_);
        let exts = (if pairp(ffi) { head(ffi) } else { None });
        let funs = xa_o2_pre_seed_ffi_externs(exts, xa_cmod_xcmfuns(mod_));
        let globs = xa_cmod_xcmglobs(mod_);
        let cspec = xa_cmod_caps(mod_);
        let _ok1 = xa_o2_pre_check_defuns_with(xa_cmod_xcmfunord(mod_), funs, globs, cspec, mres_tbl);
        let _ok2 = xa_o2_pre_loop(xa_push_exprs_with(None, None, xa_cmod_xcmtops(mod_)), funs, globs, cspec, true);
        mod_
    }
}

/// Verifies a function has unique non-reserved parameter names and 1–4 `f64`-typed parameters for `$f64` ABI
/// eligibility.
pub fn xa_o2_f64abi_count_f64(params: Val, ptypes: Val, seen: Val, nf64: Val) -> Val {
    if params.is_none() {
        ((nf64 >= 1) && (nf64 <= 4))
    } else {
        let p = head(params).to_string();
        if ((p == "nil") || (p == "t") || (!(xa_sb_has_p(p, seen)).is_none())) {
            None
        } else {
            let pt = (if ptypes.is_none() { 0 } else { head(ptypes) });
            let rpt = (if ptypes.is_none() { None } else { tail(ptypes) });
            if (pt == "f64") {
                if (nf64 >= 4) {
                    None
                } else {
                    xa_o2_f64abi_count_f64(tail(params), rpt, xa_avl_put(p, true, seen), (nf64 + 1))
                }
            } else {
                xa_o2_f64abi_count_f64(tail(params), rpt, xa_avl_put(p, true, seen), nf64)
            }
        }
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
                    (!(xa_typ_stypes_rec(at, stypes)).is_none())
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
            if (!(xa_sb_has_p(hn, kenv)).is_none()) {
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
                            (!(xa_o2_f64abi_raw_acc_fn_info(hn, funs, ftypes, stypes)).is_none()))) {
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
                        (xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn_) == "f64-vec"))) {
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
            } else if (!(xa_sb_has_p(hn, kenv)).is_none()) {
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
                    if ((argc == 1) && (hn == "f64sqrt")) {
                        xa_o2_f64abi_body_loop(cons(vec![head(args), sym("f64"), None, kenv, tenv], rem), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                    } else if ((argc == 1) && (hn == "f64")) {
                        if al_truthy(&(xa_o2_f64abi_is_f64_expr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn_, curset))) {
                            xa_o2_f64abi_body_loop(cons(vec![head(args), sym("f64"), None, kenv, tenv], rem), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                        } else if al_truthy(&(xa_o2_f64abi_fixexpr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn_))) {
                            xa_o2_f64abi_body_loop(cons(vec![head(args), sym("gpr"), None, kenv, tenv], rem), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                        } else {
                            None
                        }
                    } else if ((argc == 2) && ((hn == "f64+") || (hn == "f64-") || (hn == "f64*") || (hn == "f64/"))) {
                        xa_o2_f64abi_body_loop(cons(
                            vec![head(args), sym("f64"), None, kenv, tenv],
                            cons(vec![nth(1, args), sym("f64"), None, kenv, tenv], rem)
                        ), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                    } else if ((argc >= 2) && ((hn == "+") || (hn == "-") || (hn == "*") || (hn == "/"))) {
                        if ((argc == 2) || (hn == "+") || (hn == "*")) {
                            xa_o2_f64abi_body_loop(xa_o2_f64abi_push_all(args, sym("f64"), None, kenv, tenv, rem), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                        } else {
                            None
                        }
                    } else if ((argc == 2) && (hn == "__xa_raw_f64_ref")) {
                        let ci = nth(1, args);
                        if (numberp(ci) && (ci >= 1) && (ci <= 6)) {
                            let at = xa_o2_f64abi_expr_typ(head(args), tenv, ftypes, stypes, funs, fn_);
                            if (stringp(at) && (xa_o2_f64abi_st_raw_f64_nf(at, stypes) >= ci)) {
                                xa_o2_f64abi_body_loop(cons(vec![head(args), sym("gpr"), None, kenv, tenv], rem), fn_, arity, ftypes, stypes, funs, curset, hasraw)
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
                        xa_o2_f64abi_body_loop(cons(
                            vec![head(args), sym("gpr"), None, kenv, tenv],
                            cons(vec![nth(1, args), sym("gpr"), None, kenv, tenv], rem)
                        ), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                    } else {
                        None
                    }
                } else if ((argc == 2) && ((hn == "f64<") || (hn == "f64>") || (hn == "f64="))) {
                    xa_o2_f64abi_body_loop(cons(
                        vec![head(args), sym("f64"), None, kenv, tenv],
                        cons(vec![nth(1, args), sym("f64"), None, kenv, tenv], rem)
                    ), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                } else if ((argc == 2) && ((hn == "<") || (hn == ">") || (hn == "="))) {
                    if (al_truthy(&(xa_o2_f64abi_is_f64_expr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn_, curset))) &&
                        al_truthy(&(xa_o2_f64abi_is_f64_expr_p(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn_, curset)))) {
                        xa_o2_f64abi_body_loop(cons(
                            vec![head(args), sym("f64"), None, kenv, tenv],
                            cons(vec![nth(1, args), sym("f64"), None, kenv, tenv], rem)
                        ), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                    } else if (al_truthy(&(xa_o2_f64abi_fixexpr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn_))) &&
                        al_truthy(&(xa_o2_f64abi_fixexpr_p(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn_)))) {
                        xa_o2_f64abi_body_loop(cons(
                            vec![head(args), sym("gpr"), None, kenv, tenv],
                            cons(vec![nth(1, args), sym("gpr"), None, kenv, tenv], rem)
                        ), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                    } else {
                        None
                    }
                } else if ((argc == 2) && ((hn == "<=") || (hn == ">="))) {
                    if (al_truthy(&(xa_o2_f64abi_fixexpr_p(head(args), kenv, tenv, ftypes, stypes, funs, fn_))) &&
                        al_truthy(&(xa_o2_f64abi_fixexpr_p(nth(1, args), kenv, tenv, ftypes, stypes, funs, fn_)))) {
                        xa_o2_f64abi_body_loop(cons(
                            vec![head(args), sym("gpr"), None, kenv, tenv],
                            cons(vec![nth(1, args), sym("gpr"), None, kenv, tenv], rem)
                        ), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                    } else {
                        None
                    }
                } else if al_truthy(&(xa_o2_f64abi_gpr_bi_p(hn, args, argc, kenv, tenv, ftypes, stypes, funs, fn_, hasraw))) {
                    xa_o2_f64abi_body_loop(xa_o2_f64abi_push_all(args, sym("gpr"), None, kenv, tenv, rem), fn_, arity, ftypes, stypes, funs, curset, hasraw)
                } else {
                    None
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
    } else if (!(xa_sb_has_p(hn, seen)).is_none()) {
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
            if (!(xa_sb_has_p(hn, shad)).is_none()) {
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
                    } else if ((!al_truthy(&(ta))) && (!(xa_sb_has_p(tb, shad)).is_none())) {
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
                        if ((!(xa_sb_has_p(lhn, shad)).is_none()) ||
                            (al_truthy(&(xa_o2_single_ret_opaque_p(lhn))) && (xa_sb_has_p(lhn, head(tables))).is_none())) {
                            None
                        } else {
                            xa_o2_single_ret_call_target(lhn, None, 0, rem, seen, tables)
                        }
                    } else if (pairp(ls) && symbolp(head(ls))) {
                        let lhn = head(ls).to_string();
                        if ((!(xa_sb_has_p(lhn, shad)).is_none()) ||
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

