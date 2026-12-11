// [Alien pure view (rust) | 45 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Removes binding names declared by `let`/`let*`/`let-mv` from `scope` when scanning shadowed inner bodies.
// local
fn xal_as_drop_bind_names(bs: Vec<Val>, scope: HashMap<String, i64>) -> HashMap<String, i64> {
    if bs.is_none() {
        scope
    } else {
        let b = head(bs);
        xal_as_drop_bind_names(tail(bs), if (pairp(b) && symbolp(head(b))) {
            {
                let nm = symbol_to_string(head(b));
                if scope.contains_key(nm) {
                    map_del(scope, nm)
                } else {
                    scope
                }
            }
        } else {
            scope
        })
    }
}

/// Collects ordered distinct outer lexical `lid`s assigned by `set!` in a statement list, respecting shadowing.
// local
fn xal_as_assigned_lids_loop(stmts: Vec<Val>, scope: HashMap<String, i64>, seen: HashMap<i64, bool>, acc: Vec<i64>) -> (Vec<i64>, HashMap<i64, bool>) {
    if stmts.is_none() {
        cons(acc, seen)
    } else {
        let s = head(stmts);
        let rest = tail(stmts);
        if (!(pairp(s) && symbolp(head(s)))) {
            xal_as_assigned_lids_loop(rest, scope, seen, acc)
        } else {
            let op = head(s);
            if al_eq(op, sym("set!")) {
                let nm = symbol_to_string(nth(1, s));
                let lid = al_map_get_or(scope, nm, -1);
                if ((lid >= 0) && (!seen.contains_key(lid))) {
                    xal_as_assigned_lids_loop(rest, scope, map_put(seen, lid, true), cons(lid, acc))
                } else {
                    xal_as_assigned_lids_loop(rest, scope, seen, acc)
                }
            } else if (al_eq(op, sym("let")) || al_eq(op, sym("let*"))) {
                let sc1 = xal_as_drop_bind_names(nth(1, s), scope);
                let r1 = xal_as_assigned_lids_loop(tail(tail(s)), sc1, seen, acc);
                xal_as_assigned_lids_loop(rest, scope, tail(r1), head(r1))
            } else if al_eq(op, sym("let-mv")) {
                let sc1 = xal_as_drop_bind_names(nth(1, s), scope);
                let r1 = xal_as_assigned_lids_loop(tail(tail(tail(s))), sc1, seen, acc);
                xal_as_assigned_lids_loop(rest, scope, tail(r1), head(r1))
            } else if al_eq(op, sym("if")) {
                let r1 = xal_as_assigned_lids_loop(vec![nth(2, s)], scope, seen, acc);
                let r2 = if (xal_proper_list_len(s) == 4) {
                    xal_as_assigned_lids_loop(vec![nth(3, s)], scope, tail(r1), head(r1))
                } else {
                    r1
                };
                xal_as_assigned_lids_loop(rest, scope, tail(r2), head(r2))
            } else if al_eq(op, sym("while")) {
                let r1 = xal_as_assigned_lids_loop(tail(tail(s)), scope, seen, acc);
                xal_as_assigned_lids_loop(rest, scope, tail(r1), head(r1))
            } else if al_eq(op, sym("progn")) {
                let r1 = xal_as_assigned_lids_loop(tail(s), scope, seen, acc);
                xal_as_assigned_lids_loop(rest, scope, tail(r1), head(r1))
            } else {
                xal_as_assigned_lids_loop(rest, scope, seen, acc)
            }
        }
    }
}

/// Returns ordered list of outer lexical `lid`s assigned by `set!` in `stmts`.
// local
fn xal_as_assigned_lids(stmts: Vec<Val>, scope: HashMap<String, i64>) -> Vec<i64> {
    reverse(head(xal_as_assigned_lids_loop(stmts, scope, HashMap::new(), None)))
}

/// Returns true if `stmts` contains a `(break)` outside any nested `(while ...)`.
// local
fn xal_as_has_break_p(stmts: Vec<Val>) -> bool {
    if stmts.is_none() {
        None
    } else {
        let s = head(stmts);
        if (!(pairp(s) && symbolp(head(s)))) {
            xal_as_has_break_p(tail(stmts))
        } else {
            let op = head(s);
            if al_eq(op, sym("break")) {
                true
            } else if al_eq(op, sym("while")) {
                xal_as_has_break_p(tail(stmts))
            } else if (al_eq(op, sym("let")) || al_eq(op, sym("let*"))) {
                al_or(xal_as_has_break_p(tail(tail(s))), || xal_as_has_break_p(tail(stmts)))
            } else if al_eq(op, sym("let-mv")) {
                al_or(xal_as_has_break_p(tail(tail(tail(s)))), || xal_as_has_break_p(tail(stmts)))
            } else if al_eq(op, sym("if")) {
                al_or(
                    xal_as_has_break_p(vec![nth(2, s)]),
                    || al_or(
                        (if (xal_proper_list_len(s) == 4) { xal_as_has_break_p(vec![nth(3, s)]) } else { None }),
                        || xal_as_has_break_p(tail(stmts))
                    )
                )
            } else if al_eq(op, sym("progn")) {
                al_or(xal_as_has_break_p(tail(s)), || xal_as_has_break_p(tail(stmts)))
            } else {
                xal_as_has_break_p(tail(stmts))
            }
        }
    }
}

/// Returns true if `stmt` definitely exits via `return` or `break` on all control-flow paths.
// local
fn xal_as_stmt_exits_p(s: Val) -> bool {
    if (!(pairp(s) && symbolp(head(s)))) {
        None
    } else {
        let op = head(s);
        if (al_eq(op, sym("return")) || al_eq(op, sym("break"))) {
            true
        } else if (al_eq(op, sym("if")) && (xal_proper_list_len(s) == 4)) {
            if al_truthy(&(xal_as_stmt_exits_p(nth(2, s)))) {
                xal_as_stmt_exits_p(nth(3, s))
            } else {
                None
            }
        } else if (al_eq(op, sym("let")) || al_eq(op, sym("let*"))) {
            xal_as_stmts_exit_p(tail(tail(s)))
        } else if al_eq(op, sym("let-mv")) {
            xal_as_stmts_exit_p(tail(tail(tail(s))))
        } else if al_eq(op, sym("progn")) {
            xal_as_stmts_exit_p(tail(s))
        } else {
            None
        }
    }
}

/// Returns true if any statement in `stmts` definitely exits before falling through.
// local
fn xal_as_stmts_exit_p(stmts: Vec<Val>) -> bool {
    if stmts.is_none() {
        None
    } else {
        al_or(xal_as_stmt_exits_p(head(stmts)), || xal_as_stmts_exit_p(tail(stmts)))
    }
}

/// Returns true if any expression or statement in worklist `wl` invokes an `io-active-p` op or `uses-io` callee.
// local
fn xal_as_uses_oracle_p(wl: Vec<Val>, ectx: Vec<Val>) -> bool {
    if wl.is_none() {
        None
    } else {
        let x = head(wl);
        let rest = tail(wl);
        if (!(pairp(x) && al_truthy(&(xal_proper_list_p(x))) && symbolp(head(x)))) {
            xal_as_uses_oracle_p(rest, ectx)
        } else {
            let op = head(x);
            if al_truthy(&(xal_as_io_active_p(op, al_at(ectx, 3), al_at(ectx, 4)))) {
                true
            } else if al_eq(op, sym("call-leaf")) {
                let cal = (al_at(ectx, 2)).get(symbol_to_string(nth(1, x)));
                if al_truthy(&(al_at(cal, 4))) {
                    true
                } else {
                    xal_as_uses_oracle_p(xal_append_fast(tail(tail(x)), rest), ectx)
                }
            } else if (al_eq(op, sym("let")) || al_eq(op, sym("let*"))) {
                xal_as_uses_oracle_p(xal_as_push_let_inits(nth(1, x), xal_append_fast(tail(tail(x)), rest)), ectx)
            } else if al_eq(op, sym("let-mv")) {
                true
            } else {
                xal_as_uses_oracle_p(xal_append_fast(tail(x), rest), ectx)
            }
        }
    }
}

/// Builds a membership map `lid -> t` for a list of `lid`s.
// local
fn xal_as_lid_set(lids: Vec<i64>, acc: HashMap<i64, bool>) -> HashMap<i64, bool> {
    if lids.is_none() {
        acc
    } else {
        xal_as_lid_set(tail(lids), map_put(acc, head(lids), true))
    }
}

/// Collects all symbol names occurring anywhere inside forms `wl` into a set for conservative outer-ref filtering.
// local
fn xal_as_collect_syms(wl: Vec<Val>, acc: HashMap<String, bool>) -> HashMap<String, bool> {
    if wl.is_none() {
        acc
    } else {
        let x = head(wl);
        let rest = tail(wl);
        if symbolp(x) {
            xal_as_collect_syms(rest, map_put(acc, symbol_to_string(x), true))
        } else if pairp(x) {
            xal_as_collect_syms(cons(head(x), cons(tail(x), rest)), acc)
        } else {
            xal_as_collect_syms(rest, acc)
        }
    }
}

/// Collects outer read-only scalar `(cons 'scalar lid)` and slice `(cons 'slice snm)` bindings referenced by a loop.
// local
fn xal_as_loop_outer_refs(scope: HashMap<String, i64>, ro_slices: HashMap<String, String>, mut_set: HashMap<i64, bool>, syms: HashMap<String, bool>) -> Vec<(Symbol, Val)> {
    let sks = map_keys(scope);
    let sc_refs = xal_as_filter_sc_refs(sks, scope, mut_set, syms, HashMap::new(), None);
    let sl_refs = xal_as_filter_sl_refs(map_keys(ro_slices), syms, None);
    xal_append_fast(sc_refs, sl_refs)
}

/// Filters outer read-only scalar `lid`s referenced in `syms`.
// local
fn xal_as_filter_sc_refs(ks: Vec<String>, scope: HashMap<String, i64>, mut_set: HashMap<i64, bool>, syms: HashMap<String, bool>, seen: HashMap<i64, bool>, acc: Vec<(Symbol, Val)>) -> Vec<(Symbol, Val)> {
    if ks.is_none() {
        reverse(acc)
    } else {
        let nm = head(ks);
        let lid = scope.get(nm);
        if (syms.contains_key(nm) && (!mut_set.contains_key(lid)) && (!seen.contains_key(lid))) {
            xal_as_filter_sc_refs(tail(ks), scope, mut_set, syms, map_put(seen, lid, true), cons(cons(sym("scalar"), lid), acc))
        } else {
            xal_as_filter_sc_refs(tail(ks), scope, mut_set, syms, seen, acc)
        }
    }
}

/// Filters outer read-only slice names referenced in `syms`.
// local
fn xal_as_filter_sl_refs(ks: Vec<String>, syms: HashMap<String, bool>, acc: Vec<(Symbol, Val)>) -> Vec<(Symbol, Val)> {
    if ks.is_none() {
        reverse(acc)
    } else {
        let nm = head(ks);
        xal_as_filter_sl_refs(tail(ks), syms, (if syms.contains_key(nm) { cons(cons(sym("slice"), nm), acc) } else { acc }))
    }
}

/// Collects current Lean variable strings for a list of `lid`s from `est.vals`.
// local
fn xal_as_lid_vars(lids: Vec<i64>, vals: HashMap<i64, String>, acc: Vec<String>) -> Vec<String> {
    if lids.is_none() {
        reverse(acc)
    } else {
        xal_as_lid_vars(tail(lids), vals, cons(vals.get(head(lids)), acc))
    }
}

/// Builds a list of `"Word"` type strings matching the length of `lids`.
// local
fn xal_as_word_types(lids: Vec<i64>, acc: Vec<String>) -> Vec<String> {
    if lids.is_none() {
        acc
    } else {
        xal_as_word_types(tail(lids), cons("Word", acc))
    }
}

/// Allocates fresh Lean variable names for every `lid` in `lids`, returning `(vec vars-list new-vals est')`.
// local
fn xal_as_fresh_lids(lids: Vec<i64>, vals: HashMap<i64, String>, est: Vec<Val>, acc: Vec<String>) -> Vec<Val> {
    if lids.is_none() {
        vec![reverse(acc), vals, est]
    } else {
        let fv = xal_as_fresh_var("lv", est);
        xal_as_fresh_lids(tail(lids), map_put(vals, head(lids), head(fv)), tail(fv), cons(head(fv), acc))
    }
}

/// Emits a return expression `v` with MutState `ms` in the active control-flow `mode`.
// local
fn xal_as_emit_ret_val(v: String, ms: String, mode: Vec<Val>) -> String {
    let k = al_at(mode, 0);
    if al_eq(k, sym("fn")) {
        concat("SRes.ok ", v, " ", ms)
    } else if al_eq(k, sym("loop")) {
        concat("SRes.ok (Flow.ret ", v, ") ", ms)
    } else if al_eq(k, sym("join-brk")) {
        concat("SRes.ok (Flow.ret (Flow.ret ", v, ")) ", ms)
    } else {
        concat("SRes.ok (Flow.ret ", v, ") ", ms)
    }
}

/// Emits a break exit with loop state `ls` and MutState `ms` in the active control-flow `mode`.
// local
fn xal_as_emit_break_val(ls: String, ms: String, mode: Vec<Val>) -> String {
    if al_eq(al_at(mode, 0), sym("join-brk")) {
        concat("SRes.ok (Flow.ret (Flow.next ", ls, ")) ", ms)
    } else {
        concat("SRes.ok (Flow.next ", ls, ") ", ms)
    }
}

/// Emits the fallthrough exit at the end of a statement sequence for the active `mode`.
// local
fn xal_as_emit_fallthrough(ectx: Vec<Val>, est: Vec<Val>, mode: Vec<Val>) -> (String, Vec<Val>) {
    let k = al_at(mode, 0);
    let ms = xal_as_pack_ms(al_at(ectx, 5), al_at(est, 4));
    if al_eq(k, sym("loop")) {
        let lfn = al_at(mode, 1);
        let fvar = al_at(mode, 2);
        let use_io = al_at(mode, 3);
        let inv_args = al_at(mode, 4);
        let mlids = al_at(mode, 5);
        let mvars = xal_as_lid_vars(mlids, al_at(est, 3), None);
        let msvars = xal_as_live_vars(al_at(ectx, 5), al_at(est, 4), None);
        let a0 = (if al_truthy(&(use_io)) { cons(fvar, cons("oracle", inv_args)) } else { cons(fvar, inv_args) });
        let all_args = xal_append_fast(a0, xal_append_fast(mvars, msvars));
        cons(concat(lfn, " ", xal_join(all_args, " ")), est)
    } else if (al_eq(k, sym("join")) || al_eq(k, sym("join-brk"))) {
        let jv = xal_as_tuple_val(xal_as_lid_vars(al_at(mode, 1), al_at(est, 3), None));
        cons(concat("SRes.ok (Flow.next ", jv, ") ", ms), est)
    } else {
        cons(concat("SRes.trap ", ms), est)
    }
}

/// Evaluates parallel `let` initializers in `outer-est`, then binds all fresh `lid`s simultaneously.
// local
fn xal_as_emit_let_inits(bs: Vec<Val>, ectx: Vec<Val>, outer_scope: HashMap<String, i64>, est: Vec<Val>, steps: Vec<Vec<Val>>, inits: Vec<(String, String)>) -> Vec<Val> {
    if bs.is_none() {
        vec![reverse(inits), est, steps]
    } else {
        let b = head(bs);
        let nm = symbol_to_string(head(b));
        let r = xal_as_emit_expr(nth(2, b), ectx, xal_as_replace_scope(est, outer_scope), steps);
        let fv = xal_as_fresh_var(xal_as_var_base(nm), al_at(r, 1));
        let step = vec![sym("let-val"), head(fv), "Word", al_at(r, 0)];
        xal_as_emit_let_inits(tail(bs), ectx, outer_scope, tail(fv), cons(step, al_at(r, 2)), cons(cons(nm, head(fv)), inits))
    }
}

/// Applies collected `(src-nm . lean-var)` pairs to `est` to create the body scope of parallel `let`.
// local
fn xal_as_apply_let_binds(inits: Vec<(String, String)>, est: Vec<Val>) -> Vec<Val> {
    if inits.is_none() {
        est
    } else {
        xal_as_apply_let_binds(tail(inits), xal_as_bind_scalar(est, head(head(inits)), tail(head(inits))))
    }
}

/// Evaluates sequential `let*` bindings left-to-right, extending `est` after each binding.
// local
fn xal_as_emit_letstar_binds(bs: Vec<Val>, ectx: Vec<Val>, est: Vec<Val>, steps: Vec<Vec<Val>>) -> (Vec<Val>, Vec<Vec<Val>>) {
    if bs.is_none() {
        cons(est, steps)
    } else {
        let b = head(bs);
        let nm = symbol_to_string(head(b));
        let r = xal_as_emit_expr(nth(2, b), ectx, est, steps);
        let fv = xal_as_fresh_var(xal_as_var_base(nm), al_at(r, 1));
        let e2 = xal_as_bind_scalar(tail(fv), nm, head(fv));
        let step = vec![sym("let-val"), head(fv), "Word", al_at(r, 0)];
        xal_as_emit_letstar_binds(tail(bs), ectx, e2, cons(step, al_at(r, 2)))
    }
}

/// Emits a `let-mv` multi-value ISA binding step (`x64-cpuid`, `x64-rdrand`, `x64-rdseed`, `a64-rndr`, `a64-rndrrs`).
// local
fn xal_as_emit_let_mv(bs: Vec<Val>, mve: Vec<Val>, ectx: Vec<Val>, est: Vec<Val>, steps: Vec<Vec<Val>>) -> (Vec<Val>, Vec<Vec<Val>>) {
    let op = head(mve);
    let ar = xal_as_emit_expr_list(tail(mve), ectx, est, steps, None);
    let avals = al_at(ar, 0);
    let e1 = al_at(ar, 1);
    let st1 = al_at(ar, 2);
    let io_cur = (al_at(e1, 4)).get("io");
    let op_s = (if al_eq(op, sym("x64-cpuid")) { concat("(IoOp.x64Cpuid ", nth(0, avals), " ", nth(1, avals), ")") } else { (if al_eq(op, sym("x64-rdrand")) { "IoOp.x64Rdrand" } else { (if al_eq(op, sym("x64-rdseed")) { "IoOp.x64Rdseed" } else { (if al_eq(op, sym("a64-rndr")) { "IoOp.a64Rndr" } else { "IoOp.a64Rndrrs" }) }) }) });
    let helper = (if al_eq(op, sym("x64-cpuid")) { "sIsaQuad" } else { "sIsaPair" });
    let br = xal_as_alloc_mv_vars(bs, e1, None);
    let bvars = head(br);
    let e2 = tail(br);
    let nio = xal_as_fresh_var("io", e2);
    let e3 = xal_as_set_live(tail(nio), "io", head(nio));
    let rhs = concat(helper, " oracle ", op_s, " ", io_cur);
    let tup_var = xal_as_fresh_var("mv", e3);
    let e4 = tail(tup_var);
    let s_call = vec![sym("let-tuple"), vec![head(tup_var), head(nio)], rhs];
    let s_unp = vec![sym("let-tuple"), bvars, head(tup_var)];
    cons(e4, cons(s_unp, cons(s_call, st1)))
}

/// Allocates fresh Lean vars and binds `lid`s for `(let-mv ((nm i64) ...) ...)`.
// local
fn xal_as_alloc_mv_vars(bs: Vec<Val>, est: Vec<Val>, acc: Vec<String>) -> (Vec<String>, Vec<Val>) {
    if bs.is_none() {
        cons(reverse(acc), est)
    } else {
        let nm = symbol_to_string(head(head(bs)));
        let fv = xal_as_fresh_var(xal_as_var_base(nm), est);
        let e1 = xal_as_bind_scalar(tail(fv), nm, head(fv));
        xal_as_alloc_mv_vars(tail(bs), e1, cons(head(fv), acc))
    }
}

/// Emits a list of `i64` argument expressions left-to-right, returning `(vec vals-list est' steps')`.
// local
fn xal_as_emit_expr_list(xs: Vec<Val>, ectx: Vec<Val>, est: Vec<Val>, steps: Vec<Vec<Val>>, acc: Vec<String>) -> Vec<Val> {
    if xs.is_none() {
        vec![reverse(acc), est, steps]
    } else {
        let r = xal_as_emit_expr(head(xs), ectx, est, steps);
        xal_as_emit_expr_list(tail(xs), ectx, al_at(r, 1), al_at(r, 2), cons(al_at(r, 0), acc))
    }
}

/// Emits a void ISA statement (`a64-msr!`, `x64-out*!`, `x64-wrmsr!`, cache maintenance, AArch64 barriers).
// local
fn xal_as_emit_isa_stmt(s: Vec<Val>, op: Symbol, ectx: Vec<Val>, est: Vec<Val>, steps: Vec<Vec<Val>>) -> (Vec<Val>, Vec<Vec<Val>>) {
    let r = (if al_eq(op, sym("a64-msr!")) { {
        let si = xal_as_sysreg_info(symbol_to_string(nth(1, s)));
        let sr = (if si.is_none() { "" } else { head(si) });
        let rv = xal_as_emit_expr(nth(2, s), ectx, est, steps);
        vec![concat("(IoOp.a64Msr \"", sr, "\" ", al_at(rv, 0), ")"), al_at(rv, 1), al_at(rv, 2)]
    } } else { (if (al_eq(op, sym("x64-out8!")) ||
        al_eq(op, sym("x64-out16!")) ||
        al_eq(op, sym("x64-out32!")) ||
        al_eq(op, sym("x64-wrmsr!"))) { {
        let r1 = xal_as_emit_expr(nth(1, s), ectx, est, steps);
        let r2 = xal_as_emit_expr(nth(2, s), ectx, al_at(r1, 1), al_at(r1, 2));
        let ops = (if al_eq(op, sym("x64-out8!")) { concat("(IoOp.x64Out 1 ", al_at(r1, 0), " ", al_at(r2, 0), ")") } else { (if al_eq(op, sym("x64-out16!")) { concat("(IoOp.x64Out 2 ", al_at(r1, 0), " ", al_at(r2, 0), ")") } else { (if al_eq(op, sym("x64-out32!")) { concat("(IoOp.x64Out 4 ", al_at(r1, 0), " ", al_at(r2, 0), ")") } else { concat("(IoOp.x64Wrmsr ", al_at(r1, 0), " ", al_at(r2, 0), ")") }) }) });
        vec![ops, al_at(r2, 1), al_at(r2, 2)]
    } } else { (if (al_eq(op, sym("a64-dc-cvac")) ||
        al_eq(op, sym("a64-dc-civac")) ||
        al_eq(op, sym("a64-ic-ivau"))) { {
        let r1 = xal_as_emit_expr(nth(1, s), ectx, est, steps);
        let ctor = (if al_eq(op, sym("a64-dc-cvac")) { "IoOp.a64DcCvac" } else { (if al_eq(op, sym("a64-dc-civac")) { "IoOp.a64DcCivac" } else { "IoOp.a64IcIvau" }) });
        vec![concat("(", ctor, " ", al_at(r1, 0), ")"), al_at(r1, 1), al_at(r1, 2)]
    } } else { {
        let ctor = (if al_eq(op, sym("a64-dsb-sy")) { "IoOp.a64DsbSy" } else { (if al_eq(op, sym("a64-dsb-ish")) { "IoOp.a64DsbIsh" } else { (if al_eq(op, sym("a64-dsb-ishst")) { "IoOp.a64DsbIshst" } else { "IoOp.a64Isb" }) }) });
        vec![ctor, est, steps]
    } }) }) });
    let e1 = al_at(r, 1);
    let st1 = al_at(r, 2);
    let io_cur = (al_at(e1, 4)).get("io");
    let nio = xal_as_fresh_var("io", e1);
    let e2 = xal_as_set_live(tail(nio), "io", head(nio));
    let step = vec![sym("let-val"), head(nio), "IoEnv σ", concat("sIsaVoid oracle ", al_at(r, 0), " ", io_cur)];
    cons(e2, cons(step, st1))
}

/// Emits a memory-write, MMIO-write, atomic, or fence statement, returning `(cons est' steps')`.
// local
fn xal_as_emit_mem_stmt(s: Vec<Val>, op: Symbol, ectx: Vec<Val>, est: Vec<Val>, steps: Vec<Vec<Val>>) -> (Vec<Val>, Vec<Vec<Val>>) {
    if (al_eq(op, sym("put!")) ||
        al_eq(op, sym("put-u16!")) ||
        al_eq(op, sym("put-u32!")) ||
        al_eq(op, sym("put-u64!"))) {
        let w = (if al_eq(op, sym("put!")) { 1 } else { (if al_eq(op, sym("put-u16!")) { 2 } else { (if al_eq(op, sym("put-u32!")) { 4 } else { 8 }) }) });
        let snm = symbol_to_string(nth(1, s));
        let ri = xal_as_emit_expr(nth(2, s), ectx, est, steps);
        let rv = xal_as_emit_expr(nth(3, s), ectx, al_at(ri, 1), al_at(ri, 2));
        let e1 = al_at(rv, 1);
        let svar = xal_as_slice_cur_var(snm, ectx, e1);
        let ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4));
        let ns = xal_as_fresh_var(xal_as_var_base(snm), e1);
        let e2 = xal_as_set_live(tail(ns), snm, head(ns));
        let step = vec![
            sym("opt-val"),
            head(ns),
            concat("Slice.store ", w.to_string(), " ", svar, " ", al_at(ri, 0), " ", al_at(rv, 0)),
            ms
        ];
        cons(e2, cons(step, al_at(rv, 2)))
    } else if al_eq(op, sym("field-put!")) {
        let srec = (al_at(ectx, 1)).get(symbol_to_string(nth(1, s)));
        let frec = (al_at(srec, 5)).get(symbol_to_string(nth(2, s)));
        let snm = symbol_to_string(nth(3, s));
        let ri = xal_as_emit_expr(nth(4, s), ectx, est, steps);
        let rv = xal_as_emit_expr(nth(5, s), ectx, al_at(ri, 1), al_at(ri, 2));
        let e1 = al_at(rv, 1);
        let svar = xal_as_slice_cur_var(snm, ectx, e1);
        let ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4));
        let ns = xal_as_fresh_var(xal_as_var_base(snm), e1);
        let e2 = xal_as_set_live(tail(ns), snm, head(ns));
        let expr = concat("Slice.fieldStore ", (al_at(frec, 1)).to_string(), " ", (al_at(frec, 2)).to_string(), " ", svar, " ", al_at(ri, 0), " ", al_at(rv, 0));
        let step = vec![sym("opt-val"), head(ns), expr, ms];
        cons(e2, cons(step, al_at(rv, 2)))
    } else if (al_eq(op, sym("mmio-put-u8!")) ||
        al_eq(op, sym("mmio-put-u16!")) ||
        al_eq(op, sym("mmio-put-u32!")) ||
        al_eq(op, sym("mmio-put-u64!"))) {
        let w = (if al_eq(op, sym("mmio-put-u8!")) { 1 } else { (if al_eq(op, sym("mmio-put-u16!")) { 2 } else { (if al_eq(op, sym("mmio-put-u32!")) { 4 } else { 8 }) }) });
        let snm = symbol_to_string(nth(1, s));
        let ri = xal_as_emit_expr(nth(2, s), ectx, est, steps);
        let rv = xal_as_emit_expr(nth(3, s), ectx, al_at(ri, 1), al_at(ri, 2));
        let e1 = al_at(rv, 1);
        let svar = xal_as_slice_cur_var(snm, ectx, e1);
        let ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4));
        if (al_at(ectx, 3) == "trace") {
            let io_cur = (al_at(e1, 4)).get("io");
            let nio = xal_as_fresh_var("io", e1);
            let e2 = xal_as_set_live(tail(nio), "io", head(nio));
            let expr = concat("Slice.mmioStore ", w.to_string(), " oracle ", svar, " ", al_at(ri, 0), " ", al_at(rv, 0), " ", io_cur);
            let step = vec![sym("opt-val"), head(nio), expr, ms];
            cons(e2, cons(step, al_at(rv, 2)))
        } else {
            let ns = xal_as_fresh_var(xal_as_var_base(snm), e1);
            let e2 = xal_as_set_live(tail(ns), snm, head(ns));
            let expr = concat("Slice.mmioStoreRam ", w.to_string(), " ", svar, " ", al_at(ri, 0), " ", al_at(rv, 0));
            let step = vec![sym("opt-val"), head(ns), expr, ms];
            cons(e2, cons(step, al_at(rv, 2)))
        }
    } else if al_eq(op, sym("atomic-store-rel-u64!")) {
        let snm = symbol_to_string(nth(1, s));
        let ri = xal_as_emit_expr(nth(2, s), ectx, est, steps);
        let rv = xal_as_emit_expr(nth(3, s), ectx, al_at(ri, 1), al_at(ri, 2));
        let e1 = al_at(rv, 1);
        let svar = xal_as_slice_cur_var(snm, ectx, e1);
        let ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4));
        let ns = xal_as_fresh_var(xal_as_var_base(snm), e1);
        let e2 = xal_as_set_live(tail(ns), snm, head(ns));
        let step = vec![
            sym("opt-val"),
            head(ns),
            concat("Slice.atomicStoreRel ", svar, " ", al_at(ri, 0), " ", al_at(rv, 0)),
            ms
        ];
        cons(e2, cons(step, al_at(rv, 2)))
    } else if (al_eq(op, sym("atomic-xadd-u64!")) || al_eq(op, sym("atomic-cas-u64!"))) {
        let r = xal_as_emit_expr(s, ectx, est, steps);
        cons(al_at(r, 1), al_at(r, 2))
    } else if (al_eq(op, sym("fence-acq")) || al_eq(op, sym("fence-rel")) || al_eq(op, sym("fence-seq"))) {
        if al_truthy(&(xal_as_io_active_p(op, al_at(ectx, 3), al_at(ectx, 4)))) {
            let kind = (if al_eq(op, sym("fence-acq")) { "FenceKind.acq" } else { (if al_eq(op, sym("fence-rel")) { "FenceKind.rel" } else { "FenceKind.seq" }) });
            let io_cur = (al_at(est, 4)).get("io");
            let nio = xal_as_fresh_var("io", est);
            let e2 = xal_as_set_live(tail(nio), "io", head(nio));
            let step = vec![sym("let-val"), head(nio), "IoEnv σ", concat("sFence oracle ", kind, " ", io_cur)];
            cons(e2, cons(step, steps))
        } else {
            cons(est, steps)
        }
    } else {
        xal_as_emit_isa_stmt(s, op, ectx, est, steps)
    }
}

/// Formats a single Lean parameter binding `(nm : Ty)`, prefixing `_` when unused in `body`.
// local
fn xal_as_fmt_param(nm: String, ty: String, body: String) -> String {
    let pnm = (if al_truthy(&(xal_as_ident_used_p(nm, body))) { nm } else { concat("_", nm) });
    concat("(", pnm, " : ", ty, ")")
}

/// Builds the parameter declarations and caller argument list for a `while` loop helper.
// local
fn xal_as_setup_loop_outer(refs: Vec<(Symbol, Val)>, ectx: Vec<Val>, caller_est: Vec<Val>, loop_vals: HashMap<i64, String>, loop_ro: HashMap<String, String>, est: Vec<Val>, p_decls: Vec<(String, String)>, c_args: Vec<String>) -> Vec<Val> {
    if refs.is_none() {
        vec![reverse(p_decls), reverse(c_args), loop_vals, loop_ro, est]
    } else {
        let rf = head(refs);
        let k = head(rf);
        let id = tail(rf);
        if al_eq(k, sym("scalar")) {
            let fv = xal_as_fresh_var("lp", est);
            let cval = (al_at(caller_est, 3)).get(id);
            xal_as_setup_loop_outer(tail(refs), ectx, caller_est, map_put(loop_vals, id, head(fv)), loop_ro, tail(fv), cons(cons(head(fv), "Word"), p_decls), cons(cval, c_args))
        } else {
            let fv = xal_as_fresh_var(xal_as_var_base(id), est);
            let cval = (al_at(ectx, 8)).get(id);
            xal_as_setup_loop_outer(tail(refs), ectx, caller_est, loop_vals, map_put(loop_ro, id, head(fv)), tail(fv), cons(cons(head(fv), "Slice"), p_decls), cons(cval, c_args))
        }
    }
}

/// Builds mutable scalar parameter declarations for a `while` loop helper.
// local
fn xal_as_setup_loop_mut(mlids: Vec<i64>, caller_est: Vec<Val>, loop_vals: HashMap<i64, String>, est: Vec<Val>, p_decls: Vec<(String, String)>, c_args: Vec<String>) -> Vec<Val> {
    if mlids.is_none() {
        vec![reverse(p_decls), reverse(c_args), loop_vals, est]
    } else {
        let lid = head(mlids);
        let fv = xal_as_fresh_var("lm", est);
        let cval = (al_at(caller_est, 3)).get(lid);
        xal_as_setup_loop_mut(tail(mlids), caller_est, map_put(loop_vals, lid, head(fv)), tail(fv), cons(cons(head(fv), "Word"), p_decls), cons(cval, c_args))
    }
}

/// Builds MutState slot parameter declarations for a `while` loop helper.
// local
fn xal_as_setup_loop_ms(mslots: Vec<(String, Symbol)>, caller_est: Vec<Val>, loop_live: HashMap<String, String>, est: Vec<Val>, p_decls: Vec<(String, String)>, c_args: Vec<String>) -> Vec<Val> {
    if mslots.is_none() {
        vec![reverse(p_decls), reverse(c_args), loop_live, est]
    } else {
        let sl = head(mslots);
        let k = head(sl);
        let is_io = al_eq(tail(sl), sym("io"));
        let fv = xal_as_fresh_var((if al_truthy(&(is_io)) { "io" } else { xal_as_var_base(k) }), est);
        let cval = (al_at(caller_est, 4)).get(k);
        xal_as_setup_loop_ms(tail(mslots), caller_est, map_put(loop_live, k, head(fv)), tail(fv), cons(cons(head(fv), (if al_truthy(&(is_io)) { "IoEnv σ" } else { "Slice" })), p_decls), cons(cval, c_args))
    }
}

/// Formats `(name . type)` parameter list into Lean signature arguments, blanking unused ones.
// local
fn xal_as_fmt_param_list(ps: Vec<(String, String)>, body: String, acc: Vec<String>) -> Vec<String> {
    if ps.is_none() {
        reverse(acc)
    } else {
        xal_as_fmt_param_list(tail(ps), body, cons(xal_as_fmt_param(head(head(ps)), tail(head(ps)), body), acc))
    }
}

/// Extracts just the Lean parameter name strings from a `(name . type)` list.
// local
fn xal_as_param_names(ps: Vec<(String, String)>, acc: Vec<String>) -> Vec<String> {
    if ps.is_none() {
        reverse(acc)
    } else {
        xal_as_param_names(tail(ps), cons(head(head(ps)), acc))
    }
}

/// Emits a `(while cond body...)` loop as an exported `<fn>_loop_<k> (fuel : Nat)` helper plus caller match.
// local
fn xal_as_emit_while(s: Vec<Val>, rest: Vec<Val>, ectx: Vec<Val>, est: Vec<Val>, mode: Vec<Val>) -> (String, Vec<Val>) {
    let cond_e = nth(1, s);
    let body = tail(tail(s));
    let mlids = xal_as_assigned_lids(body, al_at(est, 2));
    let syms = xal_as_collect_syms(cons(cond_e, body), HashMap::new());
    let orefs = xal_as_loop_outer_refs(al_at(est, 2), al_at(ectx, 8), xal_as_lid_set(mlids, HashMap::new()), syms);
    let loop_io = if al_truthy(&(al_at(ectx, 6))) {
        xal_as_uses_oracle_p(cons(cond_e, body), ectx)
    } else {
        None
    };
    let k = al_at(est, 6);
    let lfn = concat(al_at(ectx, 0), "_loop_", k.to_string());
    let e0 = vec![
        al_at(est, 0),
        al_at(est, 1),
        al_at(est, 2),
        al_at(est, 3),
        al_at(est, 4),
        al_at(est, 5),
        al_wrap((k + 1))
    ];
    let fvr = xal_as_fresh_var("f", e0);
    let fvar = head(fvr);
    let outr = xal_as_setup_loop_outer(orefs, ectx, est, HashMap::new(), HashMap::new(), tail(fvr), None, None);
    let mutr = xal_as_setup_loop_mut(mlids, est, al_at(outr, 2), al_at(outr, 4), None, None);
    let msr = xal_as_setup_loop_ms(al_at(ectx, 5), est, HashMap::new(), al_at(mutr, 3), None, None);
    let l_ectx = vec![
        al_at(ectx, 0),
        al_at(ectx, 1),
        al_at(ectx, 2),
        al_at(ectx, 3),
        al_at(ectx, 4),
        al_at(ectx, 5),
        al_at(ectx, 6),
        al_at(ectx, 7),
        al_at(outr, 3),
        al_at(ectx, 9)
    ];
    let l_est0 = vec![
        al_at(al_at(msr, 3), 0),
        al_at(al_at(msr, 3), 1),
        al_at(est, 2),
        al_at(mutr, 2),
        al_at(msr, 2),
        al_at(al_at(msr, 3), 5),
        al_at(al_at(msr, 3), 6)
    ];
    let l_mode = vec![
        sym("loop"),
        concat(al_at(ectx, 9), ".", lfn),
        fvar,
        loop_io,
        xal_as_param_names(al_at(outr, 0), None),
        mlids
    ];
    let rc = xal_as_emit_expr(cond_e, l_ectx, l_est0, None);
    let est_c = al_at(rc, 1);
    let rb = xal_as_emit_stmts(body, l_ectx, est_c, l_mode);
    let est_b = tail(rb);
    let exit_ls = xal_as_tuple_val(xal_as_lid_vars(mlids, al_at(est_c, 3), None));
    let exit_ms = xal_as_pack_ms(al_at(ectx, 5), al_at(est_c, 4));
    let step_body = xal_as_wrap_steps(
        al_at(rc, 2),
        concat("if !(", al_at(rc, 0), ") then\n", "  SRes.ok (Flow.next ", exit_ls, ") ", exit_ms, "\n", "else\n", xal_as_indent(head(rb), "  "))
    );
    let f_pat = (if al_truthy(&(xal_as_ident_used_p(fvar, step_body))) { fvar } else { "_" });
    let zero_ms = xal_as_pack_ms(al_at(ectx, 5), al_at(l_est0, 4));
    let l_body = concat("match fuel with\n", "| 0 => SRes.outOfFuel ", zero_ms, "\n", "| ", f_pat, " + 1 =>\n", xal_as_indent(step_body, "  "));
    let all_pdecls = xal_append_fast(al_at(outr, 0), xal_append_fast(al_at(mutr, 0), al_at(msr, 0)));
    let sig_parts = xal_append_fast(
        xal_append_fast(
            (if al_truthy(&(al_at(ectx, 6))) { vec!["{σ : Type}"] } else { None }),
            cons(
                "(fuel : Nat)",
                (if al_truthy(&(loop_io)) { vec!["(oracle : σ → IoOp → IoReply × σ)"] } else { None })
            )
        ),
        xal_as_fmt_param_list(all_pdecls, l_body, None)
    );
    let l_ty = xal_as_tuple_type(xal_as_word_types(mlids, None));
    let ldef = concat("def ", lfn, " ", xal_join(sig_parts, " "), " : SRes (Flow Word (", l_ty, ")) (", al_at(ectx, 7), ") :=\n", xal_as_indent(l_body, "  "));
    let est_after_def = vec![
        al_at(est_b, 0),
        al_at(est_b, 1),
        al_at(est, 2),
        al_at(est, 3),
        al_at(est, 4),
        cons(ldef, al_at(est_b, 5)),
        al_at(est_b, 6)
    ];
    let call_args = xal_append_fast(
        cons("defaultFuel", (if al_truthy(&(loop_io)) { vec!["oracle"] } else { None })),
        xal_append_fast(al_at(outr, 1), xal_append_fast(al_at(mutr, 1), al_at(msr, 1)))
    );
    let call_s = concat(al_at(ectx, 9), ".", lfn, " ", xal_join(call_args, " "));
    let fl = xal_as_fresh_lids(mlids, al_at(est_after_def, 3), est_after_def, None);
    let fm = xal_as_fresh_slots(al_at(ectx, 5), al_at(al_at(fl, 2), 4), al_at(fl, 2), None);
    let e_next = vec![
        al_at(al_at(fm, 2), 0),
        al_at(al_at(fm, 2), 1),
        al_at(est, 2),
        al_at(fl, 1),
        al_at(fm, 1),
        al_at(al_at(fm, 2), 5),
        al_at(al_at(fm, 2), 6)
    ];
    let rr = xal_as_emit_stmts(rest, ectx, e_next, mode);
    let ret_arm = xal_as_emit_ret_val("rv_w", "ms_w", mode);
    let match_s = concat("match ", call_s, " with\n", "| SRes.trap ms_t => SRes.trap ms_t\n", "| SRes.outOfFuel ms_o => SRes.outOfFuel ms_o\n", "| SRes.ok (Flow.ret rv_w) ms_w => ", ret_arm, "\n", "| SRes.ok (Flow.next ", xal_as_tuple_pat(al_at(fl, 0), head(rr)), ") ", xal_as_tuple_pat(al_at(fm, 0), head(rr)), " =>\n", xal_as_indent(head(rr), "  "));
    cons(match_s, tail(rr))
}

/// Emits an `(if cond then [else])` statement followed by `rest`, avoiding Flow joins on single-fallthrough guards.
// local
fn xal_as_emit_if_stmt(s: Vec<Val>, rest: Vec<Val>, ectx: Vec<Val>, est: Vec<Val>, mode: Vec<Val>) -> (String, Vec<Val>) {
    let has_else = (xal_proper_list_len(s) == 4);
    let rc = xal_as_emit_expr(nth(1, s), ectx, est, None);
    let cv = al_at(rc, 0);
    let e1 = al_at(rc, 1);
    let stc = al_at(rc, 2);
    let t_arm = nth(2, s);
    let e_arm = (if al_truthy(&(has_else)) { nth(3, s) } else { None });
    let t_exits = xal_as_stmt_exits_p(t_arm);
    let e_exits = (if al_truthy(&(has_else)) { xal_as_stmt_exits_p(e_arm) } else { None });
    if (rest.is_none() || (al_truthy(&(t_exits)) && al_truthy(&(e_exits)))) {
        let rt = xal_as_emit_stmts(vec![t_arm], ectx, e1, mode);
        let et = tail(rt);
        let e1b = vec![
            al_at(et, 0),
            al_at(et, 1),
            al_at(e1, 2),
            al_at(e1, 3),
            al_at(e1, 4),
            al_at(et, 5),
            al_at(et, 6)
        ];
        let re = xal_as_emit_stmts((if al_truthy(&(has_else)) { vec![e_arm] } else { None }), ectx, e1b, mode);
        cons(
            xal_as_wrap_steps(
                stc,
                concat("if ", cv, " then\n", xal_as_indent(head(rt), "  "), "\nelse\n", xal_as_indent(head(re), "  "))
            ),
            tail(re)
        )
    } else if al_truthy(&(t_exits)) {
        let rt = xal_as_emit_stmts(vec![t_arm], ectx, e1, mode);
        let et = tail(rt);
        let e1b = vec![
            al_at(et, 0),
            al_at(et, 1),
            al_at(e1, 2),
            al_at(e1, 3),
            al_at(e1, 4),
            al_at(et, 5),
            al_at(et, 6)
        ];
        let re = xal_as_emit_stmts((if al_truthy(&(has_else)) { cons(e_arm, rest) } else { rest }), ectx, e1b, mode);
        cons(
            xal_as_wrap_steps(
                stc,
                concat("if ", cv, " then\n", xal_as_indent(head(rt), "  "), "\nelse\n", xal_as_indent(head(re), "  "))
            ),
            tail(re)
        )
    } else if al_truthy(&(e_exits)) {
        let rt = xal_as_emit_stmts(cons(t_arm, rest), ectx, e1, mode);
        let et = tail(rt);
        let e1b = vec![
            al_at(et, 0),
            al_at(et, 1),
            al_at(e1, 2),
            al_at(e1, 3),
            al_at(e1, 4),
            al_at(et, 5),
            al_at(et, 6)
        ];
        let re = xal_as_emit_stmts(vec![e_arm], ectx, e1b, mode);
        cons(
            xal_as_wrap_steps(
                stc,
                concat("if ", cv, " then\n", xal_as_indent(head(rt), "  "), "\nelse\n", xal_as_indent(head(re), "  "))
            ),
            tail(re)
        )
    } else {
        xal_as_emit_if_join(cv, stc, t_arm, e_arm, has_else, rest, ectx, e1, mode)
    }
}

/// Emits a two-way falling-through `if` statement joined cleanly via `SRes (Flow ... JoinState) MutState`.
// local
fn xal_as_emit_if_join(cv: String, stc: Vec<Vec<Val>>, t_arm: Val, e_arm: Val, has_else: bool, rest: Vec<Val>, ectx: Vec<Val>, e1: Vec<Val>, mode: Vec<Val>) -> (String, Vec<Val>) {
    let both = (if al_truthy(&(has_else)) { vec![t_arm, e_arm] } else { vec![t_arm] });
    let jlids = xal_as_assigned_lids(both, al_at(e1, 2));
    let in_loop = (al_eq(al_at(mode, 0), sym("loop")) || al_eq(al_at(mode, 0), sym("join-brk")));
    let has_brk = (if al_truthy(&(in_loop)) { xal_as_has_break_p(both) } else { None });
    let loop_mlids = (if al_eq(al_at(mode, 0), sym("loop")) { al_at(mode, 5) } else { (if al_eq(al_at(mode, 0), sym("join-brk")) { al_at(mode, 2) } else { None }) });
    let jmode = if al_truthy(&(has_brk)) {
        vec![sym("join-brk"), jlids, loop_mlids]
    } else {
        vec![sym("join"), jlids]
    };
    let rt = xal_as_emit_stmts(vec![t_arm], ectx, e1, jmode);
    let et = tail(rt);
    let e1b = vec![
        al_at(et, 0),
        al_at(et, 1),
        al_at(e1, 2),
        al_at(e1, 3),
        al_at(e1, 4),
        al_at(et, 5),
        al_at(et, 6)
    ];
    let re = xal_as_emit_stmts((if al_truthy(&(has_else)) { vec![e_arm] } else { None }), ectx, e1b, jmode);
    let ee = tail(re);
    let e_join = vec![
        al_at(ee, 0),
        al_at(ee, 1),
        al_at(e1, 2),
        al_at(e1, 3),
        al_at(e1, 4),
        al_at(ee, 5),
        al_at(ee, 6)
    ];
    let fl = xal_as_fresh_lids(jlids, al_at(e_join, 3), e_join, None);
    let fm = xal_as_fresh_slots(al_at(ectx, 5), al_at(al_at(fl, 2), 4), al_at(fl, 2), None);
    let e_next = vec![
        al_at(al_at(fm, 2), 0),
        al_at(al_at(fm, 2), 1),
        al_at(e1, 2),
        al_at(fl, 1),
        al_at(fm, 1),
        al_at(al_at(fm, 2), 5),
        al_at(al_at(fm, 2), 6)
    ];
    let rr = xal_as_emit_stmts(rest, ectx, e_next, mode);
    let if_expr = concat("(if ", cv, " then\n", xal_as_indent(head(rt), "  "), "\nelse\n", xal_as_indent(head(re), "  "), ")");
    let arms = if al_truthy(&(has_brk)) {
        concat("| SRes.ok (Flow.ret (Flow.ret rv_j)) ms_j => ", xal_as_emit_ret_val("rv_j", "ms_j", mode), "\n", "| SRes.ok (Flow.ret (Flow.next ls_j)) ms_j => ", xal_as_emit_break_val("ls_j", "ms_j", mode), "\n")
    } else {
        concat("| SRes.ok (Flow.ret rv_j) ms_j => ", xal_as_emit_ret_val("rv_j", "ms_j", mode), "\n")
    };
    let match_s = concat("match ", if_expr, " with\n", "| SRes.trap ms_t => SRes.trap ms_t\n", "| SRes.outOfFuel ms_o => SRes.outOfFuel ms_o\n", arms, "| SRes.ok (Flow.next ", xal_as_tuple_pat(al_at(fl, 0), head(rr)), ") ", xal_as_tuple_pat(al_at(fm, 0), head(rr)), " =>\n", xal_as_indent(head(rr), "  "));
    cons(xal_as_wrap_steps(stc, match_s), tail(rr))
}

/// Emits a Typed Alien-S statement sequence in `mode`, returning `(cons lean-expr-str est')`.
pub fn xal_as_emit_stmts(stmts: Vec<Val>, ectx: Vec<Val>, est: Vec<Val>, mode: Vec<Val>) -> (String, Vec<Val>) {
    if stmts.is_none() {
        xal_as_emit_fallthrough(ectx, est, mode)
    } else {
        let s = head(stmts);
        let rest = tail(stmts);
        let op = head(s);
        if al_eq(op, sym("xa-as-restore-scope")) {
            xal_as_emit_stmts(rest, ectx, xal_as_replace_scope(est, nth(1, s)), mode)
        } else if al_eq(op, sym("return")) {
            let r = xal_as_emit_expr(nth(1, s), ectx, est, None);
            let e1 = al_at(r, 1);
            let ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4));
            cons(xal_as_wrap_steps(al_at(r, 2), xal_as_emit_ret_val(al_at(r, 0), ms, mode)), e1)
        } else if al_eq(op, sym("break")) {
            let mlids = (if al_eq(al_at(mode, 0), sym("loop")) { al_at(mode, 5) } else { al_at(mode, 2) });
            let ls = xal_as_tuple_val(xal_as_lid_vars(mlids, al_at(est, 3), None));
            let ms = xal_as_pack_ms(al_at(ectx, 5), al_at(est, 4));
            cons(xal_as_emit_break_val(ls, ms, mode), est)
        } else if al_eq(op, sym("set!")) {
            let nm = symbol_to_string(nth(1, s));
            let lid = (al_at(est, 2)).get(nm);
            let r = xal_as_emit_expr(nth(2, s), ectx, est, None);
            let fv = xal_as_fresh_var(xal_as_var_base(nm), al_at(r, 1));
            let e2 = xal_as_set_val(tail(fv), lid, head(fv));
            let rr = xal_as_emit_stmts(rest, ectx, e2, mode);
            let step = vec![sym("let-val"), head(fv), "Word", al_at(r, 0)];
            cons(xal_as_wrap_steps(cons(step, al_at(r, 2)), head(rr)), tail(rr))
        } else if al_eq(op, sym("progn")) {
            xal_as_emit_stmts(xal_append_fast(tail(s), rest), ectx, est, mode)
        } else if al_eq(op, sym("let")) {
            let saved = al_at(est, 2);
            let ir = xal_as_emit_let_inits(nth(1, s), ectx, saved, est, None, None);
            let e1 = xal_as_apply_let_binds(al_at(ir, 0), al_at(ir, 1));
            let rr = xal_as_emit_stmts(xal_append_fast(tail(tail(s)), cons(vec![sym("xa-as-restore-scope"), saved], rest)), ectx, e1, mode);
            cons(xal_as_wrap_steps(al_at(ir, 2), head(rr)), tail(rr))
        } else if al_eq(op, sym("let*")) {
            let saved = al_at(est, 2);
            let br = xal_as_emit_letstar_binds(nth(1, s), ectx, est, None);
            let rr = xal_as_emit_stmts(xal_append_fast(tail(tail(s)), cons(vec![sym("xa-as-restore-scope"), saved], rest)), ectx, head(br), mode);
            cons(xal_as_wrap_steps(tail(br), head(rr)), tail(rr))
        } else if al_eq(op, sym("let-mv")) {
            let saved = al_at(est, 2);
            let br = xal_as_emit_let_mv(nth(1, s), nth(2, s), ectx, est, None);
            let rr = xal_as_emit_stmts(xal_append_fast(tail(tail(tail(s))), cons(vec![sym("xa-as-restore-scope"), saved], rest)), ectx, head(br), mode);
            cons(xal_as_wrap_steps(tail(br), head(rr)), tail(rr))
        } else if al_eq(op, sym("if")) {
            xal_as_emit_if_stmt(s, rest, ectx, est, mode)
        } else if al_eq(op, sym("while")) {
            xal_as_emit_while(s, rest, ectx, est, mode)
        } else {
            let mr = xal_as_emit_mem_stmt(s, op, ectx, est, None);
            let rr = xal_as_emit_stmts(rest, ectx, head(mr), mode);
            cons(xal_as_wrap_steps(tail(mr), head(rr)), tail(rr))
        }
    }
}

/// Seeds initial emitter state `(scope vals live ro-slices param-decls)` from a leaf's parameter list.
// local
fn xal_as_seed_leaf_params(params: Vec<Vec<Val>>, ms_set: HashMap<String, bool>, est: Vec<Val>, ro: HashMap<String, String>, pdecls: Vec<(String, String)>) -> Vec<Val> {
    if params.is_none() {
        vec![est, ro, reverse(pdecls)]
    } else {
        let p = head(params);
        let nm = al_at(p, 0);
        let k = al_at(p, 1);
        let lnm = xal_as_var_base(nm);
        if al_eq(k, sym("i64")) {
            xal_as_seed_leaf_params(tail(params), ms_set, xal_as_bind_scalar(est, nm, lnm), ro, cons(cons(lnm, "Word"), pdecls))
        } else if ms_set.contains_key(nm) {
            xal_as_seed_leaf_params(tail(params), ms_set, xal_as_set_live(est, nm, lnm), ro, cons(cons(lnm, "Slice"), pdecls))
        } else {
            xal_as_seed_leaf_params(tail(params), ms_set, est, map_put(ro, nm, lnm), cons(cons(lnm, "Slice"), pdecls))
        }
    }
}

/// Builds a membership map `slot-key -> t` from `mslots`.
// local
fn xal_as_mslot_set(mslots: Vec<(String, Symbol)>, acc: HashMap<String, bool>) -> HashMap<String, bool> {
    if mslots.is_none() {
        acc
    } else {
        xal_as_mslot_set(tail(mslots), map_put(acc, head(head(mslots)), true))
    }
}

/// Emits all `<fn>_loop_<k>` helpers and the top-level Lean `def` for one analyzed leaf record.
// local
fn xal_as_emit_leaf(lrec: Vec<Val>, smap: HashMap<String, Vec<Val>>, lmap: HashMap<String, Vec<Val>>, mmio_model: String, isa_oracle: Option<String>, mod_name: String) -> String {
    let nm = al_at(lrec, 0);
    let params = al_at(lrec, 1);
    let isr_p = al_at(lrec, 2);
    let body = al_at(lrec, 3);
    let uses_io = al_at(lrec, 4);
    let mslots = al_at(lrec, 6);
    let fn_id = xal_as_fn_ident(nm);
    let ms_ty = xal_as_tuple_type(xal_as_mslots_types(mslots, None));
    let est0 = vec![
        0,
        0,
        HashMap::new(),
        HashMap::new(),
        (if al_truthy(&(uses_io)) { map_put(HashMap::new(), "io", "io") } else { HashMap::new() }),
        None,
        0
    ];
    let seed = xal_as_seed_leaf_params(params, xal_as_mslot_set(mslots, HashMap::new()), est0, HashMap::new(), None);
    let ectx = vec![fn_id, smap, lmap, mmio_model, isa_oracle, mslots, uses_io, ms_ty, al_at(seed, 1), mod_name];
    let rr = xal_as_emit_stmts(body, ectx, al_at(seed, 0), vec![sym("fn")]);
    let body_s = head(rr);
    let loops = reverse(al_at(tail(rr), 5));
    let p_base = xal_as_fmt_param_list(al_at(seed, 2), body_s, None);
    let p_io = if al_truthy(&(uses_io)) {
        vec![
            xal_as_fmt_param("oracle", "σ → IoOp → IoReply × σ", body_s),
            xal_as_fmt_param("io", "IoEnv σ", body_s)
        ]
    } else {
        None
    };
    let p_all = xal_append_fast(
        (if al_truthy(&(uses_io)) { vec!["{σ : Type}"] } else { None }),
        xal_append_fast(p_base, p_io)
    );
    let sig_args = (if p_all.is_none() { "" } else { concat(" ", xal_join(p_all, " ")) });
    let isr_hdr = (if al_truthy(&(isr_p)) { "-- (attrs isr)\n" } else { "" });
    let fdef = concat(isr_hdr, "def ", fn_id, sig_args, " : SRes Word (", ms_ty, ") :=\n", xal_as_indent(body_s, "  "));
    let blocks = xal_append_fast(loops, vec![fdef]);
    xal_join(blocks, "\n\n")
}

/// Emits `sizeof` and per-field `off_<field>` Lean `Word` constants for one `struct-layout`.
// local
fn xal_as_emit_struct_consts(srec: Vec<Val>) -> String {
    let snm = xal_as_fn_ident(al_at(srec, 0));
    let sz = al_at(srec, 1);
    let flist = al_at(srec, 4);
    let hdr = concat("def ", snm, "_sizeof : Word := ", xal_as_emit_lit(sz));
    let fdefs = xal_as_emit_field_consts(snm, flist, None);
    xal_join(cons(hdr, fdefs), "\n")
}

/// Emits `def <Struct>_off_<field> : Word := ...` lines for all fields of a struct.
// local
fn xal_as_emit_field_consts(snm: String, flist: Vec<Vec<Val>>, acc: Vec<String>) -> Vec<String> {
    if flist.is_none() {
        reverse(acc)
    } else {
        let f = head(flist);
        let fid = xal_as_fn_ident(al_at(f, 0));
        xal_as_emit_field_consts(snm, tail(flist), cons(concat("def ", snm, "_off_", fid, " : Word := ", xal_as_emit_lit(al_at(f, 1))), acc))
    }
}

/// Emits Lean code for all structs in `slist`.
// local
fn xal_as_emit_structs(slist: Vec<Vec<Val>>, acc: Vec<String>) -> Vec<String> {
    if slist.is_none() {
        reverse(acc)
    } else {
        xal_as_emit_structs(tail(slist), cons(xal_as_emit_struct_consts(head(slist)), acc))
    }
}

/// Emits Lean code for all leaves in topological order.
// local
fn xal_as_emit_leaves(leaves: Vec<Vec<Val>>, smap: HashMap<String, Vec<Val>>, lmap: HashMap<String, Vec<Val>>, mmio_model: String, isa_oracle: Option<String>, mod_name: String, acc: Vec<String>) -> Vec<String> {
    if leaves.is_none() {
        reverse(acc)
    } else {
        xal_as_emit_leaves(tail(leaves), smap, lmap, mmio_model, isa_oracle, mod_name, cons(xal_as_emit_leaf(head(leaves), smap, lmap, mmio_model, isa_oracle, mod_name), acc))
    }
}

/// Counts ISR and privileged leaves in an analyzed leaf list for `--stats`.
// local
fn xal_as_count_leaf_flags(leaves: Vec<Vec<Val>>, isr: i64, priv_: i64) -> (i64, i64) {
    if leaves.is_none() {
        cons(isr, priv_)
    } else {
        let l = head(leaves);
        xal_as_count_leaf_flags(tail(leaves), (if al_truthy(&(al_at(l, 2))) { al_wrap((isr + 1)) } else { isr }), (if al_truthy(&(al_at(l, 7))) { al_wrap((priv_ + 1)) } else { priv_ }))
    }
}

/// Translates an analyzed Typed Alien-S module into complete Lean 4 source and returns `(vec lean-str stats-vec)`.
pub fn xal_as_emit_module(amod: Vec<Val>, cfg: HashMap<String, Val>) -> Vec<Val> {
    let slist = al_at(amod, 0);
    let smap = al_at(amod, 1);
    let leaves = al_at(amod, 2);
    let lmap = al_at(amod, 3);
    let uses_unchk = al_at(amod, 4);
    let mod_name = al_map_get_or(cfg, "module", "AlienSExtracted");
    let import_pre = al_map_get_or(cfg, "import-prelude", None);
    let pre_mod = al_map_get_or(cfg, "prelude-module", "AlienSModel");
    let mmio_model = al_map_get_or(cfg, "mmio-model", "trace");
    let isa_oracle = al_map_get_or(cfg, "isa-oracle", None);
    let hdr = concat("-- Generated by alien-lean --alien-s (AlienSModel v1, Init-only Lean 4.36.0)\n", "-- mmio_model=", mmio_model, " isa_oracle=", (if isa_oracle.is_none() { "none" } else { isa_oracle }), "\n", if al_truthy(&(uses_unchk)) {
        "-- PROVENANCE: --model-unchecked-as-checked enabled; at-unchecked modeled as checked Slice.load 1.\n"
    } else {
        ""
    }, "\n", if al_truthy(&(import_pre)) {
        concat("import ", pre_mod, "\n\nnamespace ", mod_name, "\n\nopen ", pre_mod, "\n\n")
    } else {
        concat("namespace ", mod_name, "\n\n", xal_as_prelude_body(), "\n")
    });
    let s_parts = xal_as_emit_structs(slist, None);
    let l_parts = xal_as_emit_leaves(leaves, smap, lmap, mmio_model, isa_oracle, mod_name, None);
    let all_parts = xal_append_fast(s_parts, l_parts);
    let body = xal_join(all_parts, "\n\n");
    let out = concat(hdr, body, "\n\nend ", mod_name, "\n");
    let fcnt = xal_as_count_leaf_flags(leaves, 0, 0);
    let stats = vec![
        xal_proper_list_len(slist),
        xal_proper_list_len(leaves),
        head(fcnt),
        tail(fcnt),
        xal_count_lines(out)
    ];
    vec![out, stats]
}

