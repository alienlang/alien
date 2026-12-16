// [Alien pure view (rust) | 256 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Apply one script step `(round rule a b)` to ref through its checked applier, returning the new ref or 'fail. A step
/// of a later round first discards the cached analysis, so every round re-proves on a fresh post-fixpoint.
pub fn xa_be_leaf_ub_step(ref_: Val, step: Val) -> Val {
    let rnd = nth(0, step);
    let rule = nth(1, step);
    let a = nth(2, step);
    let b = nth(3, step);
    let ref0 = {
        let r0 = if (rnd > ref_.get("round")) {
            xa_be_leaf_rw_dirty(map_put(ref_, "round", rnd))
        } else {
            ref_
        };
        if (al_eq(rule, sym("r6")) || r0.get("r6-an").is_none()) {
            r0
        } else {
            map_put(map_put(r0, "r6-an", None), "r6-tch", None)
        }
    };
    if (rnd < ref_.get("round")) {
        sym("fail")
    } else if al_eq(rule, sym("r0")) {
        xa_be_leaf_rw_r0(ref0, a)
    } else if al_eq(rule, sym("r1")) {
        xa_be_leaf_rw_r1(ref0, a)
    } else if al_eq(rule, sym("r1b")) {
        xa_be_leaf_rw_r1b(ref0, a)
    } else if al_eq(rule, sym("r1bt")) {
        xa_be_leaf_rw_r1bt(ref0, a)
    } else if al_eq(rule, sym("r2")) {
        xa_be_leaf_rw_r2(ref0, a)
    } else if al_eq(rule, sym("r2z")) {
        xa_be_leaf_rw_r2z(ref0, a)
    } else if al_eq(rule, sym("r3")) {
        xa_be_leaf_rw_r3(ref0, a)
    } else if al_eq(rule, sym("r3w")) {
        xa_be_leaf_rw_r3w(ref0, a)
    } else if al_eq(rule, sym("r5")) {
        xa_be_leaf_rw_r5(ref0, a)
    } else if al_eq(rule, sym("r5u")) {
        xa_be_leaf_rw_r5u(ref0, a)
    } else if al_eq(rule, sym("r5u64")) {
        xa_be_leaf_rw_r5u64(ref0)
    } else if al_eq(rule, sym("r5u64a")) {
        xa_be_leaf_rw_r5u64a(ref0)
    } else if al_eq(rule, sym("r5f")) {
        xa_be_leaf_rw_r5f(ref0)
    } else if al_eq(rule, sym("r5s")) {
        xa_be_leaf_rw_r5s(ref0, a)
    } else if al_eq(rule, sym("r5a")) {
        xa_be_leaf_rw_r5a(ref0, a)
    } else if al_eq(rule, sym("r6")) {
        xa_be_leaf_rw_r6(ref0, a)
    } else if al_eq(rule, sym("r6final")) {
        xa_be_leaf_rw_r6_final(ref0)
    } else if al_eq(rule, sym("r7")) {
        xa_be_leaf_rw_r7(ref0, a)
    } else if al_eq(rule, sym("r7b")) {
        xa_be_leaf_rw_r7b(ref0)
    } else if al_eq(rule, sym("r8")) {
        xa_be_leaf_rw_r8(ref0, a)
    } else if al_eq(rule, sym("r8nc")) {
        xa_be_leaf_rw_r8nc(ref0, a)
    } else if al_eq(rule, sym("r8edge")) {
        xa_be_leaf_rw_r8edge(ref0, a, b)
    } else if al_eq(rule, sym("r8e")) {
        xa_be_leaf_rw_r8e(ref0, a)
    } else if al_eq(rule, sym("r8ncro")) {
        xa_be_leaf_rw_r8nc_ro(ref0, a)
    } else if al_eq(rule, sym("r9g")) {
        xa_be_leaf_rw_r9g(ref0, a)
    } else if al_eq(rule, sym("r9")) {
        xa_be_leaf_rw_r9(ref0, a)
    } else if al_eq(rule, sym("r10")) {
        xa_be_leaf_rw_r10(ref0, a)
    } else if al_eq(rule, sym("r10p")) {
        xa_be_leaf_rw_r10p(ref0, a, b)
    } else if al_eq(rule, sym("r10s")) {
        xa_be_leaf_rw_r10s(ref0, a)
    } else if al_eq(rule, sym("r10m")) {
        xa_be_leaf_rw_r10m(ref0, a)
    } else if al_eq(rule, sym("r11u")) {
        xa_be_leaf_rw_r11_u64(ref0, a)
    } else if al_eq(rule, sym("r11b")) {
        xa_be_leaf_rw_r11_bool(ref0, a)
    } else if al_eq(rule, sym("r11bj")) {
        xa_be_leaf_rw_r11_bool_joint(ref0)
    } else if al_eq(rule, sym("r11f")) {
        xa_be_leaf_rw_r11_f64(ref0)
    } else if al_eq(rule, sym("r11p")) {
        xa_be_leaf_rw_r11_ptr(ref0, a)
    } else if al_eq(rule, sym("r16")) {
        xa_be_leaf_rw_r16(ref0, a)
    } else if al_eq(rule, sym("r12")) {
        xa_be_leaf_rw_r12_opt(ref0, a, None)
    } else if al_eq(rule, sym("r12g")) {
        xa_be_leaf_rw_r12_opt(ref0, a, true)
    } else if al_eq(rule, sym("r12w")) {
        xa_be_leaf_rw_dirty(ref0)
    } else if al_eq(rule, sym("r13")) {
        xa_be_leaf_rw_r13(ref0, a)
    } else if al_eq(rule, sym("r14")) {
        xa_be_leaf_rw_r14(ref0, a)
    } else if al_eq(rule, sym("r15")) {
        xa_be_leaf_rw_r15(ref0, a)
    } else if al_eq(rule, sym("r17")) {
        xa_be_leaf_rw_r17(ref0, a)
    } else {
        sym("fail")
    }
}

/// Search state `(ref script-rev applied-p budget)`: try step while budget > 0; on success record it.
pub fn xa_be_leaf_ub_try(s: Val, step: Val) -> Val {
    let rem = nth(3, s);
    if (rem <= 0) {
        s
    } else {
        let r = xa_be_leaf_ub_step(nth(0, s), step);
        if al_eq(r, sym("fail")) {
            vec![nth(0, s), nth(1, s), nth(2, s), al_wrap((rem - 1))]
        } else {
            vec![r, cons(step, nth(1, s)), true, al_wrap((rem - 1))]
        }
    }
}

/// Try `(rnd rule x)` for every x of xs, stopping early if the global work budget is exhausted.
pub fn xa_be_leaf_ub_try_each(s: Val, rnd: Val, rule: Val, xs: Val) -> Val {
    if (xs.is_none() || (nth(3, s) <= 0)) {
        s
    } else {
        xa_be_leaf_ub_try_each(xa_be_leaf_ub_try(s, vec![rnd, rule, head(xs)]), rnd, rule, tail(xs))
    }
}

/// xa-be-leaf-ub-try-each that also stops once the clone exceeds the post-unbox block cap: each checked R6 return adds
/// blocks and no later finish pass removes any, so such a clone can only decline and further analysis is wasted.
pub fn xa_be_leaf_ub_try_each_capped(s: Val, rnd: Val, rule: Val, xs: Val) -> Val {
    if (xs.is_none() ||
        (nth(3, s) <= 0) ||
        (xa_list_len((nth(0, s)).get("order")) > xa_be_leaf_ub_max_blks())) {
        s
    } else {
        xa_be_leaf_ub_try_each_capped(xa_be_leaf_ub_try(s, vec![rnd, rule, head(xs)]), rnd, rule, tail(xs))
    }
}

/// Blocks of ref carrying `cold` with at least two incoming references (Step 3b candidates; O(N) via `pc`).
pub fn xa_be_leaf_ub_shared_cold(ref_: Val, ns: Val) -> Val {
    xa_be_leaf_ub_shared_cold_acc(ref_, ns, xa_be_leaf_rw_pred_counts(ref_), None)
}

pub fn xa_be_leaf_ub_shared_cold_acc(ref_: Val, ns: Val, pc: Val, acc: Val) -> Val {
    if ns.is_none() {
        reverse(acc)
    } else if (pc.contains_key(head(ns)) &&
        (pc.get(head(ns)) >= 2) &&
        al_truthy(&(xa_be_leaf_rw_cold_p(xa_be_leaf_rw_blk(ref_, head(ns)))))) {
        xa_be_leaf_ub_shared_cold_acc(ref_, tail(ns), pc, cons(head(ns), acc))
    } else {
        xa_be_leaf_ub_shared_cold_acc(ref_, tail(ns), pc, acc)
    }
}

/// Names of blocks of ref ending in `br` / `ret`, and of cold-or-trap blocks.
pub fn xa_be_leaf_ub_blks_by_top(ref_: Val, ns: Val, top: Val) -> Val {
    xa_be_leaf_ub_blks_by_top_acc(ref_, ns, top, None)
}

pub fn xa_be_leaf_ub_blks_by_top_acc(ref_: Val, ns: Val, top: Val, acc: Val) -> Val {
    if ns.is_none() {
        reverse(acc)
    } else if (xa_be_leaf_rw_top(xa_be_leaf_rw_blk(ref_, head(ns))) == top) {
        xa_be_leaf_ub_blks_by_top_acc(ref_, tail(ns), top, cons(head(ns), acc))
    } else {
        xa_be_leaf_ub_blks_by_top_acc(ref_, tail(ns), top, acc)
    }
}

/// True when `ref` has at least one static 64-bit BigInt constant in `[-2^63, 2^64 - 1]` (candidate for `R5u64a`).
pub fn xa_be_leaf_ub_has_u64_big_p(ref_: Val) -> Val {
    xa_be_leaf_ub_has_u64_big_ks(ref_.get("bigs"), map_keys(ref_.get("bigs")))
}

pub fn xa_be_leaf_ub_has_u64_big_ks(bm: Val, ks: Val) -> Val {
    if ks.is_none() {
        None
    } else if al_truthy(&({
        let bv = bm.get(head(ks));
        (numberp(bv) && ((bv >= -9223372036854775808) && (bv <= 18446744073709551615i128)))
    })) {
        true
    } else {
        xa_be_leaf_ub_has_u64_big_ks(bm, tail(ks))
    }
}

/// True when block `b` contains a fresh `l.alloc`, static 64-bit BigInt constant, or 64-bit arithmetic fallback on a
/// BigInt/u64 carrier that `R5s`/`R5u64a` may lower once ordinary cold fallbacks and error arms are pruned first.
pub fn xa_be_leaf_ub_defer_r8_u64_p(ref_: Val, b: Val) -> Val {
    xa_be_leaf_ub_defer_is_p(ref_, xa_be_leaf_rb_insts(b), xa_be_leaf_ub_has_u64_big_p(ref_))
}

pub fn xa_be_leaf_ub_defer_is_p(ref_: Val, is: Val, has_bigs: Val) -> Val {
    if is.is_none() {
        None
    } else if al_truthy(&({
        let i = head(is);
        let op = xa_be_leaf_rw_op(i);
        let rs = xa_be_leaf_rw_rt_sym(i);
        let a0 = (if (op == "h.const") { xa_be_leaf_rw_arg(i, 0) } else { None });
        if (op == "l.alloc") {
            true
        } else {
            if (rs == "rt_b_u8_vec_make") {
                true
            } else {
                if (rs == "rt_b_i32_vec_make") {
                    true
                } else {
                    if (rs == "rt_b_i64_vec_make") {
                        true
                    } else {
                        if (rs == "rt_b_f64_vec_make") {
                            true
                        } else {
                            al_or(
                                xa_be_leaf_rw_r17_sym_p(rs),
                                || if al_truthy(&(has_bigs)) {
                                    al_or(
                                        if pairp(a0) {
                                            if al_eq(head(a0), sym("imm-data")) {
                                                {
                                                    let bv = ref_.get("bigs").get((nth(1, a0)).to_string());
                                                    (numberp(bv) && ((bv >= -9223372036854775808) && (bv <= 18446744073709551615i128)))
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        },
                                        || if ((rs == "rt_div2") || (rs == "rt_sub2") || (rs == "rt_mul2") || (rs == "rt_add2")) {
                                            if (xa_list_len(xa_air_inst_args(i)) == 3) {
                                                al_or(
                                                    xa_be_leaf_rw_r5u64a_big(ref_, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i, 1))),
                                                    || xa_be_leaf_rw_r5u64a_big(ref_, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i, 2)))
                                                )
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    )
                                } else {
                                    None
                                }
                            )
                        }
                    }
                }
            }
        }
    })) {
        true
    } else {
        xa_be_leaf_ub_defer_is_p(ref_, tail(is), has_bigs)
    }
}

pub fn xa_be_leaf_ub_bail_cands_tch(ref_: Val, ns: Val, tch: Val, acc: Val) -> Val {
    let all = xa_be_leaf_ub_bail_cands_raw(ref_, ns, tch, None);
    let non_def = xa_be_leaf_ub_r8nc_nondef(ref_, all, None);
    if pairp(non_def) {
        cons(true, non_def)
    } else {
        cons(None, None)
    }
}

pub fn xa_be_leaf_ub_bail_cands_raw(ref_: Val, ns: Val, tch: Val, acc: Val) -> Val {
    if ns.is_none() {
        reverse(acc)
    } else if al_truthy(&({
        let b = xa_be_leaf_rw_blk(ref_, head(ns));
        if (!tch.contains_key(head(ns))) {
            if (!al_truthy(&(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(b))))) {
                if al_truthy(&(al_or(xa_be_leaf_rw_cold_p(b), || (xa_be_leaf_rw_top(b) == "trap")))) {
                    xa_be_leaf_rw_r8_body_ok_p(ref_, b)
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    })) {
        xa_be_leaf_ub_bail_cands_raw(ref_, tail(ns), tch, cons(head(ns), acc))
    } else {
        xa_be_leaf_ub_bail_cands_raw(ref_, tail(ns), tch, acc)
    }
}

/// Iterate R8 bailouts within the current round, refreshing conservative `tch` (reusing cached `an`, zero extra
/// `iv-analyze` calls) whenever bailing cold blocks remove outgoing edges that un-touch downstream cold blocks;
/// yields back to the next round once non-deferred cold blocks finish and only deferred BigInt/alloc blocks remain.
pub fn xa_be_leaf_ub_bail_step(s: Val, r: Val) -> Val {
    xa_be_leaf_ub_bail_fix(s, r, 64, None)
}

pub fn xa_be_leaf_ub_bail_fix(s: Val, r: Val, fuel: Val, did_nondef: Val) -> Val {
    if ((fuel <= 0) || (nth(3, s) <= 0)) {
        s
    } else {
        let ref0 = if al_truthy(&((nth(0, s)).get("tch-stale"))) {
            map_put(map_put(nth(0, s), "tch", None), "tch-stale", None)
        } else {
            nth(0, s)
        };
        let rt = xa_be_leaf_rw_touched_res(ref0);
        let ref1 = head(rt);
        let tch = tail(rt);
        let cr = xa_be_leaf_ub_bail_cands_tch(ref1, ref1.get("order"), tch, None);
        let nd_p = head(cr);
        let cs = tail(cr);
        if (cs.is_none() || (al_truthy(&(did_nondef)) && (!al_truthy(&(nd_p))))) {
            vec![ref1, nth(1, s), nth(2, s), nth(3, s)]
        } else {
            let s1 = xa_be_leaf_ub_try_each(vec![ref1, nth(1, s), None, nth(3, s)], r, sym("r8"), cs);
            let s2 = vec![nth(0, s1), nth(1, s1), al_or(nth(2, s), || nth(2, s1)), nth(3, s1)];
            let over = (xa_be_leaf_ub_count_bails(nth(0, s2), (nth(0, s2)).get("order"), 0) >= 96);
            if ((!(al_truthy(&(nth(2, s1))))) ||
                al_truthy(&(over)) ||
                (!(al_truthy(&((nth(0, s2)).get("tch-stale")))))) {
                s2
            } else {
                xa_be_leaf_ub_bail_fix(s2, r, al_wrap((fuel - 1)), (if al_truthy(&(did_nondef)) { did_nondef } else { nd_p }))
            }
        }
    }
}

/// O(N) candidate pre-filters for R3, R3w, R5u, R7b, R5f (avoiding full-graph failed applier scans per round).
pub fn xa_be_leaf_ub_has_rtsym_p(ref_: Val, ns: Val, syms: Val) -> Val {
    if ns.is_none() {
        None
    } else if al_truthy(&(xa_be_leaf_ub_is_rtsym_p(xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref_, head(ns))), syms))) {
        true
    } else {
        xa_be_leaf_ub_has_rtsym_p(ref_, tail(ns), syms)
    }
}

pub fn xa_be_leaf_ub_is_rtsym_p(is: Val, syms: Val) -> Val {
    if is.is_none() {
        None
    } else if al_truthy(&(xa_be_x64_leaf_in_p(xa_be_leaf_rw_rt_sym(head(is)), syms))) {
        true
    } else {
        xa_be_leaf_ub_is_rtsym_p(tail(is), syms)
    }
}

pub fn xa_be_leaf_ub_r3_cands(ref_: Val) -> Val {
    if (!(al_truthy(&(xa_be_leaf_ub_has_rtsym_p(ref_, ref_.get("order"), vec!["rt_ffi_read_i64", "rt_ffi_read_u64_be", "rt_i64_to_val"]))))) {
        None
    } else {
        xa_be_leaf_ub_r3_cands_acc(ref_, ref_.get("order"), xa_be_leaf_rw_pred_counts(ref_), None)
    }
}

pub fn xa_be_leaf_ub_r3_cands_acc(ref_: Val, ns: Val, pc: Val, acc: Val) -> Val {
    if ns.is_none() {
        reverse(acc)
    } else if (pc.contains_key(head(ns)) &&
        (pc.get(head(ns)) == 2) &&
        (xa_list_len(xa_be_leaf_rb_params(xa_be_leaf_rw_blk(ref_, head(ns)))) == 1)) {
        xa_be_leaf_ub_r3_cands_acc(ref_, tail(ns), pc, cons(head(ns), acc))
    } else {
        xa_be_leaf_ub_r3_cands_acc(ref_, tail(ns), pc, acc)
    }
}

pub fn xa_be_leaf_ub_r3w_cands(ref_: Val) -> Val {
    let ord = ref_.get("order");
    if (ord.is_none() ||
        (!(al_truthy(&(xa_be_leaf_ub_has_rtsym_p(ref_, ord, vec!["rt_ffi_write_i64", "rt_ffi_write_u64_be"])))))) {
        None
    } else {
        xa_be_leaf_ub_r3w_cands_acc(ref_, tail(ord), xa_be_leaf_rw_pred_counts(ref_), None)
    }
}

pub fn xa_be_leaf_ub_r3w_cands_acc(ref_: Val, ns: Val, pc: Val, acc: Val) -> Val {
    if ns.is_none() {
        reverse(acc)
    } else if al_truthy(&({
        let b = xa_be_leaf_rw_blk(ref_, head(ns));
        (
            pc.contains_key(head(ns)) &&
            (
                (pc.get(head(ns)) == 1) &&
                (
                    xa_be_leaf_rb_params(b).is_none() &&
                    (!((xa_be_leaf_rw_r3w_only_store(xa_be_leaf_rb_insts(b), None)).is_none()))
                )
            )
        )
    })) {
        xa_be_leaf_ub_r3w_cands_acc(ref_, tail(ns), pc, cons(head(ns), acc))
    } else {
        xa_be_leaf_ub_r3w_cands_acc(ref_, tail(ns), pc, acc)
    }
}

pub fn xa_be_leaf_ub_r5u_cands(ref_: Val, ns: Val, acc: Val) -> Val {
    if ns.is_none() {
        reverse(acc)
    } else {
        xa_be_leaf_ub_r5u_cands(ref_, tail(ns), xa_be_leaf_ub_r5u_is(xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref_, head(ns))), acc))
    }
}

pub fn xa_be_leaf_ub_r5u_is(is: Val, acc: Val) -> Val {
    if is.is_none() {
        acc
    } else if (al_truthy(&(xa_be_leaf_rw_u64_box_sym_p(xa_be_leaf_rw_rt_sym(head(is))))) &&
        (xa_be_leaf_rw_dty(head(is)) == "val")) {
        xa_be_leaf_ub_r5u_is(tail(is), cons(xa_be_leaf_rw_d0(head(is)), acc))
    } else {
        xa_be_leaf_ub_r5u_is(tail(is), acc)
    }
}

pub fn xa_be_leaf_ub_has_bool_seed_p(ref_: Val) -> Val {
    if (mapp(ref_.get("vb")) && (ref_.get("vb").len() > 0)) {
        true
    } else {
        xa_be_leaf_ub_has_bconst_ns(ref_, ref_.get("order"))
    }
}

pub fn xa_be_leaf_ub_has_bconst_ns(ref_: Val, ns: Val) -> Val {
    if ns.is_none() {
        None
    } else if al_truthy(&(xa_be_leaf_ub_has_bconst_is(xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref_, head(ns)))))) {
        true
    } else {
        xa_be_leaf_ub_has_bconst_ns(ref_, tail(ns))
    }
}

pub fn xa_be_leaf_ub_has_bconst_is(is: Val) -> Val {
    if is.is_none() {
        None
    } else if ((xa_be_leaf_rw_op(head(is)) == "h.const") &&
        ((xa_be_leaf_rw_arg(head(is), 0) == vec![sym("imm-t")]) ||
            (xa_be_leaf_rw_arg(head(is), 0) == vec![sym("imm-nil")]))) {
        true
    } else {
        xa_be_leaf_ub_has_bconst_is(tail(is))
    }
}

pub fn xa_be_leaf_ub_has_f64_box_p(ref_: Val) -> Val {
    if (mapp(ref_.get("f64s")) && (ref_.get("f64s").len() > 0)) {
        true
    } else {
        xa_be_leaf_ub_has_fbox_ns(ref_, ref_.get("order"))
    }
}

pub fn xa_be_leaf_ub_has_fbox_ns(ref_: Val, ns: Val) -> Val {
    if ns.is_none() {
        None
    } else if al_truthy(&(xa_be_leaf_ub_has_fbox_is(xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref_, head(ns)))))) {
        true
    } else {
        xa_be_leaf_ub_has_fbox_ns(ref_, tail(ns))
    }
}

pub fn xa_be_leaf_ub_has_fbox_is(is: Val) -> Val {
    if is.is_none() {
        None
    } else if ((xa_be_leaf_rw_rt_sym(head(is)) == "rt_f64_box") ||
        ((xa_be_leaf_rw_op(head(is)) == "l.alloc") &&
            al_truthy(&(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(head(is), 0), 16))) &&
            al_truthy(&(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(head(is), 1), 4312))))) {
        true
    } else {
        xa_be_leaf_ub_has_fbox_is(tail(is))
    }
}

/// Destinations of every `val` select (R7 candidates) and every division (R9 candidates).
pub fn xa_be_leaf_ub_insts_where(ref_: Val, ns: Val, ops: Val, ty: Val, acc: Val) -> Val {
    if ns.is_none() {
        reverse(acc)
    } else {
        xa_be_leaf_ub_insts_where(ref_, tail(ns), ops, ty, xa_be_leaf_ub_iw(xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref_, head(ns))), ops, ty, acc))
    }
}

pub fn xa_be_leaf_ub_iw(is: Val, ops: Val, ty: Val, acc: Val) -> Val {
    if is.is_none() {
        acc
    } else if (al_truthy(&(member(xa_be_leaf_rw_op(head(is)), ops))) &&
        (ty.is_none() || (xa_be_leaf_rw_dty(head(is)) == ty))) {
        xa_be_leaf_ub_iw(tail(is), ops, ty, cons(xa_be_leaf_rw_d0(head(is)), acc))
    } else {
        xa_be_leaf_ub_iw(tail(is), ops, ty, acc)
    }
}

/// Unused parameters `(blk . j)` of non-entry blocks (R10p all-edge prune candidates), highest index first, via O(1) `uc`.
pub fn xa_be_leaf_ub_dead_params(ref_: Val, ns: Val, acc: Val) -> Val {
    xa_be_leaf_ub_dead_params_uc(ref_, ns, xa_be_leaf_rw_use_counts(ref_), acc)
}

pub fn xa_be_leaf_ub_dead_params_uc(ref_: Val, ns: Val, uc: Val, acc: Val) -> Val {
    if ns.is_none() {
        acc
    } else {
        xa_be_leaf_ub_dead_params_uc(ref_, tail(ns), uc, xa_be_leaf_ub_dp(uc, head(ns), xa_be_leaf_rb_params(xa_be_leaf_rw_blk(ref_, head(ns))), 0, acc))
    }
}

pub fn xa_be_leaf_ub_dp(uc: Val, bn: Val, ps: Val, j: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else if (!uc.contains_key(head(head(ps)))) {
        xa_be_leaf_ub_dp(uc, bn, tail(ps), al_wrap((j + 1)), cons(cons(bn, j), acc))
    } else {
        xa_be_leaf_ub_dp(uc, bn, tail(ps), al_wrap((j + 1)), acc)
    }
}

pub fn xa_be_leaf_ub_try_dps(s: Val, rnd: Val, dps: Val) -> Val {
    if (dps.is_none() || (nth(3, s) <= 0)) {
        s
    } else {
        xa_be_leaf_ub_try_dps(xa_be_leaf_ub_try(s, vec![rnd, sym("r10p"), head(head(dps)), tail(head(dps))]), rnd, tail(dps))
    }
}

/// Collect dead pure instruction destination names in reverse order using the incremental `uc` map.
pub fn xa_be_leaf_ub_dead_dsts(ref_: Val) -> Val {
    xa_be_leaf_ub_dd_blks(ref_, ref_.get("order"), xa_be_leaf_rw_use_counts(ref_), None)
}

pub fn xa_be_leaf_ub_dd_blks(ref_: Val, ns: Val, uc: Val, acc: Val) -> Val {
    if ns.is_none() {
        acc
    } else {
        xa_be_leaf_ub_dd_blks(ref_, tail(ns), uc, xa_be_leaf_ub_dd_is(xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref_, head(ns))), uc, acc))
    }
}

pub fn xa_be_leaf_ub_dd_is(is: Val, uc: Val, acc: Val) -> Val {
    if is.is_none() {
        acc
    } else if (al_truthy(&(xa_be_leaf_rw_pure_p(head(is)))) &&
        al_truthy(&(xa_be_leaf_ub_dd_all_zero_p(xa_air_inst_dsts(head(is)), uc))) &&
        al_truthy(&(xa_be_leaf_rw_d0(head(is))))) {
        xa_be_leaf_ub_dd_is(tail(is), uc, cons(xa_be_leaf_rw_d0(head(is)), acc))
    } else {
        xa_be_leaf_ub_dd_is(tail(is), uc, acc)
    }
}

pub fn xa_be_leaf_ub_dd_all_zero_p(ds: Val, uc: Val) -> Val {
    if ds.is_none() {
        true
    } else if uc.contains_key(xa_air_v_dst_name(head(ds))) {
        None
    } else {
        xa_be_leaf_ub_dd_all_zero_p(tail(ds), uc)
    }
}

/// R10 to a fixpoint over every dead pure instruction: index lookups (`defm`/`uc`/`useb`) are O(1), while
/// `xa-be-leaf-rw-del-def` / `xa-be-leaf-rw-rm-inst` scans and rebuilds the block's instruction-list prefix
/// (O(I) per deletion, so up to O(I^2) for I dead defs in one block).
pub fn xa_be_leaf_ub_dce(s: Val, rnd: Val, fuel: Val) -> Val {
    let ds = (if (nth(3, s) <= 0) { None } else { xa_be_leaf_ub_dead_dsts(nth(0, s)) });
    let s1 = if ds.is_none() {
        vec![nth(0, s), nth(1, s), None, nth(3, s)]
    } else {
        xa_be_leaf_ub_try_each(vec![nth(0, s), nth(1, s), None, nth(3, s)], rnd, sym("r10"), ds)
    };
    if ((!(al_truthy(&(nth(2, s1))))) || (fuel <= 0) || (nth(3, s1) <= 0)) {
        vec![nth(0, s1), nth(1, s1), al_or(nth(2, s), || nth(2, s1)), nth(3, s1)]
    } else {
        xa_be_leaf_ub_dce(vec![nth(0, s1), nth(1, s1), true, nth(3, s1)], rnd, al_wrap((fuel - 1)))
    }
}

/// Phase 0 (Steps 3b, 3a, R11 carriers): split shared cold blocks, try each parameter carrier, the joint `raw-bool`
/// and `raw-f64` batches, the I1 sandbox folds (both `br` and loop-versioning `l.zext`), and box-only R5f.
pub fn xa_be_leaf_ub_phase0(s: Val) -> Val {
    let ref_ = nth(0, s);
    let s1 = xa_be_leaf_ub_try_each(s, 0, sym("r0"), xa_be_leaf_ub_shared_cold(ref_, ref_.get("order")));
    let s2 = xa_be_leaf_ub_carriers(s1, 0, (nth(0, s1)).get("params"));
    let s2b = if pairp(xa_be_leaf_rw_pending_bool(nth(0, s2), (nth(0, s2)).get("params"))) {
        xa_be_leaf_ub_try(s2, vec![0, sym("r11bj")])
    } else {
        s2
    };
    let s3 = if pairp(xa_be_leaf_rw_pending_f64(nth(0, s2b), (nth(0, s2b)).get("params"))) {
        xa_be_leaf_ub_try(s2b, vec![0, sym("r11f")])
    } else {
        s2b
    };
    let s4 = xa_be_leaf_ub_try_each(s3, 0, sym("r2"), xa_be_leaf_ub_blks_by_top(nth(0, s3), (nth(0, s3)).get("order"), "br"));
    let s4z = xa_be_leaf_ub_try_each(s4, 0, sym("r2z"), xa_be_leaf_ub_insts_where(nth(0, s4), (nth(0, s4)).get("order"), vec!["l.zext"], "i64", None));
    if al_truthy(&(xa_be_leaf_ub_has_f64_box_p(nth(0, s4z)))) {
        xa_be_leaf_ub_try(s4z, vec![0, sym("r5f")])
    } else {
        s4z
    }
}

pub fn xa_be_leaf_ub_carriers(s: Val, r: Val, ps: Val) -> Val {
    if (ps.is_none() || (nth(3, s) <= 0)) {
        s
    } else {
        let pn = head(head(ps));
        let tg = ((nth(0, s)).get("tags")).get(pn);
        xa_be_leaf_ub_carriers((if (tg == "val-bool-pending") { xa_be_leaf_ub_try(s, vec![r, sym("r11b"), pn]) } else { (if ((tg == "tagged-60-unsigned") || (tg == "tagged-61-signed")) { xa_be_leaf_ub_try(s, vec![r, sym("r11u"), pn]) } else { s }) }), r, tail(ps))
    }
}

/// Warm the cached analysis of search state s once (so failed `try` steps never discard `an` and re-run `iv-analyze`).
pub fn xa_be_leaf_ub_warm(s: Val) -> Val {
    vec![head(xa_be_leaf_rw_an(nth(0, s))), nth(1, s), nth(2, s), nth(3, s)]
}

/// Precompute once per round the set of `br` blocks `tn` that are the SOLE surviving W2 nonzero witness for some
/// reachable integer division in `ref` AND whose failing edge targets a cold block eligible for R8 bailout: R1 skips
/// folding `tn` in the search so the 1-cycle zero-test survives for R9 and both MIR verifiers. Cost separates into
/// `iv-analyze`, O(V) W2 index construction (`single-entry-p` fast-rejects multi-pred joins via `pc`), and per-division
/// classification (`alias-src`, `idom` walks in `xa-be-leaf-iv-dom-p`, and cold-arm body checks).
pub fn xa_be_leaf_ub_keep_w2_map(ref_: Val) -> Val {
    if (!al_truthy(&(xa_be_leaf_rw_has_div_p(ref_)))) {
        HashMap::new()
    } else {
        let ra = xa_be_leaf_rw_an(ref_);
        let ref1 = head(ra);
        let an = tail(ra);
        if al_eq(an, sym("fail")) {
            HashMap::new()
        } else {
            xa_be_leaf_ub_kw2_blks(ref1, an, xa_be_leaf_rw_w2_index(ref1, an), ref1.get("order"), HashMap::new())
        }
    }
}

pub fn xa_be_leaf_ub_kw2_blks(ref_: Val, an: Val, wm: Val, ns: Val, km: Val) -> Val {
    if ns.is_none() {
        km
    } else {
        xa_be_leaf_ub_kw2_blks(ref_, an, wm, tail(ns), xa_be_leaf_ub_kw2_is(ref_, an, wm, head(ns), xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref_, head(ns))), km))
    }
}

pub fn xa_be_leaf_ub_kw2_is(ref_: Val, an: Val, wm: Val, dbn: Val, is: Val, km: Val) -> Val {
    if is.is_none() {
        km
    } else {
        let i = head(is);
        let op = xa_be_leaf_rw_op(i);
        let dv = if (((op == "l.sdiv") || (op == "l.srem") || (op == "l.udiv") || (op == "l.urem")) &&
                (xa_be_leaf_rw_dty(i) == "i64")) {
            xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i, 1))
        } else {
            None
        };
        let dv0 = (if al_truthy(&(dv)) { xa_be_leaf_rw_alias_src(ref_, dv, 8) } else { None });
        let sole = (if al_truthy(&(dv0)) { xa_be_leaf_rw_w2_sole_wm(ref_, an, wm, dbn, dv0) } else { None });
        let km1 = if (al_truthy(&(sole)) &&
                (!km.contains_key(sole)) &&
                al_truthy(&(xa_be_leaf_ub_kw2_arm_ok_p(ref_, sole)))) {
            map_put(km, sole, true)
        } else {
            km
        };
        xa_be_leaf_ub_kw2_is(ref_, an, wm, dbn, tail(is), km1)
    }
}

pub fn xa_be_leaf_ub_kw2_arm_ok_p(ref_: Val, bn: Val) -> Val {
    let b = xa_be_leaf_rw_blk(ref_, bn);
    let ta = if (al_truthy(&(b)) && (xa_be_leaf_rw_top(b) == "br")) {
        xa_air_term_args(xa_be_leaf_rb_term(b))
    } else {
        None
    };
    let ci = (if al_truthy(&(ta)) { xa_be_leaf_rw_dinst(ref_, xa_be_leaf_rw_vname(head(ta))) } else { None });
    let cm = xa_be_leaf_rw_w2_cmp(ci);
    let fsl = (if al_truthy(&(cm)) { (if (tail(cm) == 1) { 2 } else { 1 }) } else { None });
    let fb = (if al_truthy(&(fsl)) { xa_be_leaf_rw_blk(ref_, nth(1, nth(fsl, ta))) } else { None });
    if al_truthy(&(fb)) {
        if al_truthy(&(xa_be_leaf_rw_cold_p(fb))) {
            al_or(
                xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(fb)),
                || xa_be_leaf_rw_r8_body_ok_p(ref_, fb)
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// Non-entry blocks with non-empty params and pred-count == 1 (R10s single-predecessor param elimination candidates).
pub fn xa_be_leaf_ub_sp_blks(ref_: Val) -> Val {
    xa_be_leaf_ub_sp_loop(ref_, tail(ref_.get("order")), xa_be_leaf_rw_pred_counts(ref_), None)
}

pub fn xa_be_leaf_ub_sp_loop(ref_: Val, ns: Val, pc: Val, acc: Val) -> Val {
    if ns.is_none() {
        reverse(acc)
    } else {
        let bn = head(ns);
        let b = xa_be_leaf_rw_blk(ref_, bn);
        let hit = (pairp(xa_be_leaf_rb_params(b)) && (pc.contains_key(bn) && (pc.get(bn) == 1)));
        xa_be_leaf_ub_sp_loop(ref_, tail(ns), pc, (if al_truthy(&(hit)) { cons(bn, acc) } else { acc }))
    }
}

/// One-pass collector returning `(r5a-cands . r17-cands)` for a round (skips `R17` when `ffi` cap is absent).
pub fn xa_be_leaf_ub_r5a17_cands(ref_: Val, ns: Val, is: Val, ffi_p: Val, a5: Val, a17: Val) -> Val {
    if pairp(is) {
        if (!(xa_be_leaf_rw_op(head(is)) == "call.rt")) {
            xa_be_leaf_ub_r5a17_cands(ref_, ns, tail(is), ffi_p, a5, a17)
        } else {
            let rs = xa_be_leaf_rw_rt_sym(head(is));
            if ((rs == "rt_b_u8_vec_make") ||
                (rs == "rt_b_i32_vec_make") ||
                (rs == "rt_b_i64_vec_make") ||
                (rs == "rt_b_f64_vec_make")) {
                xa_be_leaf_ub_r5a17_cands(ref_, ns, tail(is), ffi_p, cons(xa_be_leaf_rw_d0(head(is)), a5), a17)
            } else if (al_truthy(&(ffi_p)) && al_truthy(&(xa_be_leaf_rw_r17_sym_p(rs)))) {
                xa_be_leaf_ub_r5a17_cands(ref_, ns, tail(is), ffi_p, a5, cons(xa_be_leaf_rw_d0(head(is)), a17))
            } else {
                xa_be_leaf_ub_r5a17_cands(ref_, ns, tail(is), ffi_p, a5, a17)
            }
        }
    } else if ns.is_none() {
        cons(reverse(a5), reverse(a17))
    } else {
        xa_be_leaf_ub_r5a17_cands(ref_, tail(ns), xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref_, head(ns))), ffi_p, a5, a17)
    }
}

/// One Step 3e round r: fold proven-constant branches (prune), fold constant-BigInt comparisons (R1b), collapse wide
/// reads and wide writes, return boxes and fixnum-range u64/i64 boxes, booleans (single select and closed networks),
/// fresh f64 boxes, fresh non-escaping pair/struct SRA (R5s), small stack-scratch promotion (R5a), single-pred param
/// elim (R10s), delete dead code, then rewrite every cold/trap block strictly inside PRE to `(trap "leaf_bail")`.
pub fn xa_be_leaf_ub_round(s: Val, r: Val) -> Val {
    let s0 = xa_be_leaf_ub_warm(vec![xa_be_leaf_rw_dirty(map_put(nth(0, s), "round", r)), nth(1, s), None, nth(3, s)]);
    let km = xa_be_leaf_ub_keep_w2_map(nth(0, s0));
    let s1 = xa_be_leaf_ub_try_each(s0, r, sym("r1"), xa_be_leaf_rw_unseen(
        xa_be_leaf_ub_blks_by_top(nth(0, s0), (nth(0, s0)).get("order"), "br"),
        km,
        None
    ));
    let has_sa = (
        (((nth(0, s1)).get("bigs")).len() > 0) ||
        pairp(xa_be_leaf_ub_insts_where(nth(0, s1), (nth(0, s1)).get("order"), vec!["l.alloc"], "ptr", None))
    );
    let s1s = if al_truthy(&(has_sa)) {
        xa_be_leaf_ub_try_each(s1, r, sym("r10s"), xa_be_leaf_ub_sp_blks(nth(0, s1)))
    } else {
        s1
    };
    let s1a = xa_be_leaf_ub_try_each(s1s, r, sym("r5s"), xa_be_leaf_ub_insts_where(nth(0, s1s), (nth(0, s1s)).get("order"), vec!["l.alloc"], "ptr", None));
    let r517 = if ((r > 1) && al_truthy(&((nth(0, s1a)).get("no-r5a17")))) {
        cons(None, None)
    } else {
        xa_be_leaf_ub_r5a17_cands(nth(0, s1a), (nth(0, s1a)).get("order"), None, xa_air_cap_allowed_p(
            xa_air_cap_bit("ffi"),
            {
                let c = (nth(0, s1a)).get("caps");
                if c.is_none() {
                    0
                } else {
                    c
                }
            }
        ), None, None)
    };
    let s1a1 = if (head(r517).is_none() && tail(r517).is_none()) {
        vec![map_put(nth(0, s1a), "no-r5a17", true), nth(1, s1a), nth(2, s1a), nth(3, s1a)]
    } else {
        s1a
    };
    let s1a2 = (if pairp(head(r517)) { xa_be_leaf_ub_try_each(s1a1, r, sym("r5a"), head(r517)) } else { s1a1 });
    let s1a30 = (if pairp(tail(r517)) { xa_be_leaf_ub_try_each(s1a2, r, sym("r17"), tail(r517)) } else { s1a2 });
    let s1a3 = if al_eq(nth(1, s1a30), nth(1, s1a2)) {
        s1a30
    } else {
        xa_be_leaf_ub_carriers(s1a30, r, (nth(0, s1a30)).get("params"))
    };
    let s1u = if (((nth(0, s1a3)).get("bigs")).len() > 0) {
        xa_be_leaf_ub_try(s1a3, vec![r, sym("r5u64a")])
    } else {
        s1a3
    };
    let s1b = if (((nth(0, s1u)).get("bigs")).len() > 0) {
        xa_be_leaf_ub_try_each(s1u, r, sym("r1b"), xa_be_leaf_ub_blks_by_top(nth(0, s1u), (nth(0, s1u)).get("order"), "br"))
    } else {
        s1u
    };
    let s1bt = if ((!(al_truthy(&(nth(2, s1u))))) && (((nth(0, s1b)).get("bigs")).len() > 0)) {
        xa_be_leaf_ub_try_each(s1b, r, sym("r1bt"), xa_be_leaf_ub_blks_by_top(nth(0, s1b), (nth(0, s1b)).get("order"), "br"))
    } else {
        s1b
    };
    let s2 = xa_be_leaf_ub_try_each(s1bt, r, sym("r3"), xa_be_leaf_ub_r3_cands(nth(0, s1bt)));
    let s2w = xa_be_leaf_ub_try_each(s2, r, sym("r3w"), xa_be_leaf_ub_r3w_cands(nth(0, s2)));
    let s3 = if ((nth(0, s2w)).get("cret") == "u64") {
        xa_be_leaf_ub_try_each(s2w, r, sym("r5"), xa_be_leaf_ub_blks_by_top(nth(0, s2w), (nth(0, s2w)).get("order"), "ret"))
    } else {
        s2w
    };
    let s3u = xa_be_leaf_ub_try_each(s3, r, sym("r5u"), xa_be_leaf_ub_r5u_cands(nth(0, s3), (nth(0, s3)).get("order"), None));
    let s3u64 = if pairp(xa_be_leaf_ub_r5u_cands(nth(0, s3u), (nth(0, s3u)).get("order"), None)) {
        xa_be_leaf_ub_try(s3u, vec![r, sym("r5u64")])
    } else {
        s3u
    };
    let s4 = xa_be_leaf_ub_try_each(s3u64, r, sym("r7"), xa_be_leaf_ub_insts_where(nth(0, s3u64), (nth(0, s3u64)).get("order"), vec!["l.select"], "val", None));
    let s4b = if al_truthy(&(xa_be_leaf_ub_has_bool_seed_p(nth(0, s4)))) {
        xa_be_leaf_ub_try(s4, vec![r, sym("r7b")])
    } else {
        s4
    };
    let s5 = if al_truthy(&(xa_be_leaf_ub_has_f64_box_p(nth(0, s4b)))) {
        xa_be_leaf_ub_try(s4b, vec![r, sym("r5f")])
    } else {
        s4b
    };
    let s6 = xa_be_leaf_ub_dce(s5, r, 128);
    let s7 = xa_be_leaf_ub_try_dps(s6, r, xa_be_leaf_ub_dead_params(nth(0, s6), tail((nth(0, s6)).get("order")), None));
    let s8 = if (al_truthy(&(has_sa)) && al_truthy(&(nth(2, s7)))) {
        s7
    } else {
        xa_be_leaf_ub_bail_step(s7, r)
    };
    if (((r == 1) || al_truthy(&(nth(2, s8)))) &&
        pairp(xa_be_leaf_rw_pending_f64(nth(0, s8), (nth(0, s8)).get("params")))) {
        xa_be_leaf_ub_try(s8, vec![r, sym("r11f")])
    } else {
        s8
    }
}

/// Candidate jump blocks whose target has incoming pred-count == 1 (bottom-up over block order).
pub fn xa_be_leaf_ub_merge_cands(ref_: Val) -> Val {
    xa_be_leaf_ub_mc_loop(ref_, ref_.get("order"), xa_be_leaf_rw_pred_counts(ref_), None)
}

pub fn xa_be_leaf_ub_mc_loop(ref_: Val, ns: Val, pc: Val, acc: Val) -> Val {
    if ns.is_none() {
        acc
    } else {
        let bn = head(ns);
        let b = xa_be_leaf_rw_blk(ref_, bn);
        let ta = if ((!al_truthy(&(xa_be_leaf_rw_cold_p(b)))) && (xa_be_leaf_rw_top(b) == "jump")) {
            xa_air_term_args(xa_be_leaf_rb_term(b))
        } else {
            None
        };
        let tgt = if (pairp(ta) && pairp(head(ta)) && al_eq(head(head(ta)), sym("blk-ref"))) {
            nth(1, head(ta))
        } else {
            None
        };
        let hit = if al_truthy(&(tgt)) {
            (
                (!(tgt == bn)) &&
                ((!(tgt == head(ref_.get("order")))) && (pc.contains_key(tgt) && (pc.get(tgt) == 1)))
            )
        } else {
            None
        };
        xa_be_leaf_ub_mc_loop(ref_, tail(ns), pc, (if al_truthy(&(hit)) { cons(bn, acc) } else { acc }))
    }
}

/// Collapse single-predecessor straight-line jump chains to a fixpoint (only runs when block count > 96).
pub fn xa_be_leaf_ub_merge(s: Val, rnd: Val, fuel: Val) -> Val {
    let cs = (if (nth(3, s) <= 0) { None } else { xa_be_leaf_ub_merge_cands(nth(0, s)) });
    let s1 = if cs.is_none() {
        vec![nth(0, s), nth(1, s), None, nth(3, s)]
    } else {
        xa_be_leaf_ub_try_each(vec![nth(0, s), nth(1, s), None, nth(3, s)], rnd, sym("r10m"), cs)
    };
    if ((!(al_truthy(&(nth(2, s1))))) || (fuel <= 1) || (nth(3, s1) <= 0)) {
        vec![nth(0, s1), nth(1, s1), al_or(nth(2, s), || nth(2, s1)), nth(3, s1)]
    } else {
        xa_be_leaf_ub_merge(vec![nth(0, s1), nth(1, s1), true, nth(3, s1)], rnd, al_wrap((fuel - 1)))
    }
}

/// Count `(trap "leaf_bail")` blocks in ref (used for the >= 96 batch-end cutoff heuristic).
pub fn xa_be_leaf_ub_count_bails(ref_: Val, ns: Val, acc: Val) -> Val {
    if ns.is_none() {
        acc
    } else if al_truthy(&(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref_, head(ns)))))) {
        xa_be_leaf_ub_count_bails(ref_, tail(ns), al_wrap((acc + 1)))
    } else {
        xa_be_leaf_ub_count_bails(ref_, tail(ns), acc)
    }
}

/// O(N) estimate of post-R10m block count: total blocks minus non-cold non-entry non-trap single-pred jump targets.
pub fn xa_be_leaf_ub_irred_count(ref_: Val) -> Val {
    let ns = ref_.get("order");
    xa_be_leaf_ub_ic_loop(ref_, ns, head(ns), xa_be_leaf_rw_pred_counts(ref_), xa_list_len(ns))
}

pub fn xa_be_leaf_ub_ic_loop(ref_: Val, ns: Val, entry: Val, pc: Val, acc: Val) -> Val {
    if ns.is_none() {
        acc
    } else {
        let bn = head(ns);
        let b = xa_be_leaf_rw_blk(ref_, bn);
        let ta = if ((!al_truthy(&(xa_be_leaf_rw_cold_p(b)))) && (xa_be_leaf_rw_top(b) == "jump")) {
            xa_air_term_args(xa_be_leaf_rb_term(b))
        } else {
            None
        };
        let tgt = if (pairp(ta) && pairp(head(ta)) && al_eq(head(head(ta)), sym("blk-ref"))) {
            nth(1, head(ta))
        } else {
            None
        };
        let tb = if (al_truthy(&(tgt)) &&
                (!(tgt == bn)) &&
                (!(tgt == entry)) &&
                pc.contains_key(tgt) &&
                (pc.get(tgt) == 1)) {
            xa_be_leaf_rw_blk(ref_, tgt)
        } else {
            None
        };
        let m_ok = if al_truthy(&(tb)) {
            ((!al_truthy(&(xa_be_leaf_rw_cold_p(tb)))) && (!(xa_be_leaf_rw_top(tb) == "trap")))
        } else {
            None
        };
        xa_be_leaf_ub_ic_loop(ref_, tail(ns), entry, pc, (if al_truthy(&(m_ok)) { al_wrap((acc - 1)) } else { acc }))
    }
}

/// Iterate Step 3e rounds until fixpoint, round cap `cap`, applier-attempt budget exhaustion, >= 96 `leaf_bail`
/// batch-end cutoff heuristic (not a proof of permanence since later CFG pruning can remove a bailout), or
/// non-convergence (`r >= 3`, post-merge estimate > `max-blks`, and < 25% reduction of excess above `max-blks`).
/// Collapses straight-line jump chains via R10m after round 1 when block count > 96. The `1024 + 12 * (blks + insts)`
/// cap bounds applier attempts, not total work per attempt (R1 and R8 still prune via a CFG walk per successful step).
pub fn xa_be_leaf_ub_rounds(s: Val, r: Val, cap: Val, prev_ir: Val) -> Val {
    let s1 = xa_be_leaf_ub_round(s, r);
    let s2 = if ((r <= 8) &&
            al_truthy(&(nth(2, s1))) &&
            (nth(3, s1) > 0) &&
            (xa_list_len((nth(0, s1)).get("order")) > 96)) {
        xa_be_leaf_ub_merge(s1, r, 16)
    } else {
        s1
    };
    let ref2 = nth(0, s2);
    let cur_ir = xa_be_leaf_ub_irred_count(ref2);
    let maxb = xa_be_leaf_ub_max_blks();
    let over_bail = (xa_be_leaf_ub_count_bails(ref2, ref2.get("order"), 0) >= 96);
    let stalled = (
        (r >= 3) &&
        ((cur_ir > maxb) && (al_wrap((4 * al_wrap((prev_ir - cur_ir)))) < al_wrap((prev_ir - maxb))))
    );
    if (al_truthy(&(over_bail)) || al_truthy(&(stalled))) {
        cons(vec![ref2, nth(1, s2), nth(2, s2), 0], r)
    } else if ((!(al_truthy(&(nth(2, s2))))) || (r >= cap) || (nth(3, s2) <= 0)) {
        cons(s2, r)
    } else {
        xa_be_leaf_ub_rounds(s2, al_wrap((r + 1)), cap, cur_ir)
    }
}

/// Step 3d tail and Step 3e division work in the final round f: per-`ret` conversions, the uniform return type, raw-bool
/// select fusion (R15, on its own attempt counter), the untagging passes (R11p, R16, R12, R13, and the loop-raw R14 / R12g
/// variant), guarded W2 injection (`R9g`) for un-witnessed divisions at `touched == false`, `u32` stripping /
/// witnessed `nz`, and dead-code removal.
pub fn xa_be_leaf_ub_finish(s: Val, f: Val, used_nc: Val) -> Val {
    let sm = if ((nth(3, s) > 0) && (xa_list_len((nth(0, s)).get("order")) > xa_be_leaf_ub_max_blks())) {
        xa_be_leaf_ub_merge(s, f, 16)
    } else {
        s
    };
    let s0 = xa_be_leaf_ub_warm(vec![xa_be_leaf_rw_dirty(map_put(nth(0, sm), "round", f)), nth(1, sm), None, nth(3, sm)]);
    let s0r = vec![xa_be_leaf_rw_r6_seed(nth(0, s0)), nth(1, s0), nth(2, s0), nth(3, s0)];
    let s1 = xa_be_leaf_ub_try_each_capped(s0r, f, sym("r6"), xa_be_leaf_ub_blks_by_top(nth(0, s0r), (nth(0, s0r)).get("order"), "ret"));
    let s2r = xa_be_leaf_ub_try(s1, vec![f, sym("r6final")]);
    let s2 = xa_be_leaf_ub_r15_pass(s2r, f);
    if al_truthy(&((nth(0, s2)).get("no-untag"))) {
        xa_be_leaf_ub_finish_tail(s2, f)
    } else if al_truthy(&((nth(0, s2)).get("no-loopraw"))) {
        xa_be_leaf_ub_finish_pick(s2, xa_be_leaf_ub_untag(s2, f, None), f, used_nc)
    } else {
        xa_be_leaf_ub_finish_loopraw(s2, f, used_nc)
    }
}

/// Final-round completion with the two untagging variants: the base variant (R11p, R16, R12, R13) completed through
/// `xa-be-leaf-ub-finish-pick`, and the loop-raw variant (R11p, R14 raw loop carriers, R12g generalized distribution,
/// R13), carried past R14 only when R14 applied and completed only when its live cost could still win. The loop-raw
/// completion is kept only when it passes every completion check with no more bailout blocks and a loop-weighted
/// instruction cost (`xa-be-leaf-ub-cost`) lower by at least one loop instruction (16); otherwise the base result
/// stands, so code the new rules cannot clearly improve is unchanged. A kept loop-raw state carries the base state rb as
/// a fifth element, the base-variant result the drivers compare it against at machine level.
pub fn xa_be_leaf_ub_finish_loopraw(s2: Val, f: Val, used_nc: Val) -> Val {
    let s1p = xa_be_leaf_ub_untag_r11p(s2, f);
    if al_truthy(&(xa_be_leaf_ub_untag_idle_p(s2, s1p))) {
        xa_be_leaf_ub_finish_tail(s2, f)
    } else {
        xa_be_leaf_ub_finish_variants(s2, s1p, f, used_nc)
    }
}

/// R15 over every select of s2 on its own attempt counter (one attempt per select), so it never spends the global search
/// budget; the result carries s2's remaining budget unchanged.
pub fn xa_be_leaf_ub_r15_pass(s2: Val, f: Val) -> Val {
    let cs = xa_be_leaf_ub_insts_where(nth(0, s2), (nth(0, s2)).get("order"), vec!["l.select"], None, None);
    let r = if cs.is_none() {
        s2
    } else {
        xa_be_leaf_ub_try_each(vec![nth(0, s2), nth(1, s2), nth(2, s2), xa_list_len(cs)], f, sym("r15"), cs)
    };
    vec![nth(0, r), nth(1, r), nth(2, r), nth(3, s2)]
}

/// True when no untagging pass can fire on s2 (R11p applied nothing in s1p, and there are no R16, R12, R13 or R14
/// candidates), so both variants would complete exactly as the tail on s2 (a search-side shortcut; the replay replays
/// the recorded steps).
pub fn xa_be_leaf_ub_untag_idle_p(s2: Val, s1p: Val) -> Val {
    let ref_ = nth(0, s1p);
    (
        al_eq(nth(1, s1p), nth(1, s2)) &&
        (
            xa_be_leaf_ub_r16_cands(ref_).is_none() &&
            (
                (xa_be_leaf_ub_r12_cands(ref_, ref_.get("order"), None, None)).is_none() &&
                (
                    (xa_be_leaf_ub_iv8_cands(ref_, tail(ref_.get("order")), None)).is_none() &&
                    (
                        (!al_truthy(&(xa_be_leaf_ub_back_edge_p(ref_)))) ||
                        (xa_be_leaf_ub_r14_cands(ref_, tail(ref_.get("order")), None)).is_none()
                    )
                )
            )
        )
    )
}

/// True when some block reference targets a block at or before its source in block order (every CFG cycle has one).
pub fn xa_be_leaf_ub_back_edge_p(ref_: Val) -> Val {
    xa_be_leaf_ub_back_edge_ns(ref_, ref_.get("order"), xa_be_leaf_ub_pos_map(ref_.get("order"), 0, HashMap::new()))
}

pub fn xa_be_leaf_ub_pos_map(ns: Val, k: Val, m: Val) -> Val {
    if ns.is_none() {
        m
    } else {
        xa_be_leaf_ub_pos_map(tail(ns), al_wrap((k + 1)), map_put(m, head(ns), k))
    }
}

pub fn xa_be_leaf_ub_back_edge_ns(ref_: Val, ns: Val, pos: Val) -> Val {
    if ns.is_none() {
        None
    } else if al_truthy(&(xa_be_leaf_ub_back_rs(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref_, head(ns)))), pos.get(head(ns)), pos))) {
        true
    } else {
        xa_be_leaf_ub_back_edge_ns(ref_, tail(ns), pos)
    }
}

pub fn xa_be_leaf_ub_back_rs(rs: Val, k: Val, pos: Val) -> Val {
    if rs.is_none() {
        None
    } else if (pos.contains_key(nth(1, head(rs))) && (pos.get(nth(1, head(rs))) <= k)) {
        true
    } else {
        xa_be_leaf_ub_back_rs(tail(rs), k, pos)
    }
}

/// Both untagging variants after the shared R11p state s1p (see `xa-be-leaf-ub-finish-loopraw`).
pub fn xa_be_leaf_ub_finish_variants(s2: Val, s1p: Val, f: Val, used_nc: Val) -> Val {
    let rb = xa_be_leaf_ub_finish_pick(s2, xa_be_leaf_ub_untag_rest(s1p, s2, f, None), f, used_nc);
    let sa = xa_be_leaf_ub_untag_rest(s1p, s2, f, true);
    if ((!(al_truthy(&(xa_be_leaf_ub_rule_in_p(nth(1, sa), sym("r14")))))) ||
        (al_wrap((xa_be_leaf_ub_live_cost(nth(0, sa)) + 16)) > xa_be_leaf_ub_cost(nth(0, rb)))) {
        rb
    } else {
        let ra = xa_be_leaf_ub_finish_tail(sa, f);
        if (al_truthy(&(xa_be_leaf_ub_finish_ok_p(ra, used_nc))) &&
            (xa_be_leaf_ub_count_bails(nth(0, ra), (nth(0, ra)).get("order"), 0) <= xa_be_leaf_ub_count_bails(nth(0, rb), (nth(0, rb)).get("order"), 0)) &&
            (al_wrap((xa_be_leaf_ub_cost(nth(0, ra)) + 16)) <= xa_be_leaf_ub_cost(nth(0, rb)))) {
            vec![nth(0, ra), nth(1, ra), nth(2, ra), nth(3, ra), rb]
        } else {
            rb
        }
    }
}

/// Loop-weighted static instruction cost of ref: every code-emitting instruction counts 1, or 16 inside a block on a
/// CFG cycle (the dynamic count a loop-carried rewrite saves dominates the entry and exit code it adds).
pub fn xa_be_leaf_ub_cost(ref_: Val) -> Val {
    xa_be_leaf_ub_cost_ns(ref_, ref_.get("order"), 0)
}

pub fn xa_be_leaf_ub_cost_ns(ref_: Val, ns: Val, acc: Val) -> Val {
    if ns.is_none() {
        acc
    } else {
        let k = xa_be_leaf_ub_real_insts(xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref_, head(ns))), 0);
        xa_be_leaf_ub_cost_ns(ref_, tail(ns), al_wrap((acc + (if al_truthy(&(xa_be_leaf_ub_cyclic_p(ref_, head(ns)))) { al_wrap((16 * k)) } else { k }))))
    }
}

/// Loop-weighted cost of the instructions of ref whose results are read (or that have no result), an estimate of the
/// cost after dead-code removal used to skip completing a loop-raw variant that cannot win.
pub fn xa_be_leaf_ub_live_cost(ref_: Val) -> Val {
    xa_be_leaf_ub_live_cost_ns(ref_, ref_.get("order"), 0)
}

pub fn xa_be_leaf_ub_live_cost_ns(ref_: Val, ns: Val, acc: Val) -> Val {
    if ns.is_none() {
        acc
    } else {
        let k = xa_be_leaf_ub_live_insts(ref_, xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref_, head(ns))), 0);
        xa_be_leaf_ub_live_cost_ns(ref_, tail(ns), al_wrap((acc + (if al_truthy(&(xa_be_leaf_ub_cyclic_p(ref_, head(ns)))) { al_wrap((16 * k)) } else { k }))))
    }
}

pub fn xa_be_leaf_ub_live_insts(ref_: Val, is: Val, n: Val) -> Val {
    if is.is_none() {
        n
    } else if (al_truthy(&({
            let o = xa_be_leaf_rw_op(head(is));
            ((o == "l.val.bits") || ((o == "l.fix.word") || ((o == "l.i64.to.ptr") || (o == "h.const"))))
        })) ||
        (al_truthy(&(xa_be_leaf_rw_d0(head(is)))) &&
            al_truthy(&(xa_be_leaf_rw_pure_p(head(is)))) &&
            (xa_be_leaf_rw_nuses(ref_, xa_be_leaf_rw_d0(head(is))) == 0))) {
        xa_be_leaf_ub_live_insts(ref_, tail(is), n)
    } else {
        xa_be_leaf_ub_live_insts(ref_, tail(is), al_wrap((n + 1)))
    }
}

/// Number of instructions of is that emit machine code (`l.val.bits`, `l.fix.word`, `l.i64.to.ptr` and `h.const` are
/// representation views or folded immediates and cost nothing).
pub fn xa_be_leaf_ub_real_insts(is: Val, n: Val) -> Val {
    if is.is_none() {
        n
    } else if al_truthy(&({
        let o = xa_be_leaf_rw_op(head(is));
        ((o == "l.val.bits") || ((o == "l.fix.word") || ((o == "l.i64.to.ptr") || (o == "h.const"))))
    })) {
        xa_be_leaf_ub_real_insts(tail(is), n)
    } else {
        xa_be_leaf_ub_real_insts(tail(is), al_wrap((n + 1)))
    }
}

/// True when block bn reaches itself through CFG successors (a visited-set walk).
pub fn xa_be_leaf_ub_cyclic_p(ref_: Val, bn: Val) -> Val {
    xa_be_leaf_ub_reach_p(ref_, bn, xa_be_leaf_ub_succs(ref_, bn), HashMap::new())
}

pub fn xa_be_leaf_ub_reach_p(ref_: Val, target: Val, work: Val, seen: Val) -> Val {
    if work.is_none() {
        None
    } else if (head(work) == target) {
        true
    } else if seen.contains_key(head(work)) {
        xa_be_leaf_ub_reach_p(ref_, target, tail(work), seen)
    } else {
        xa_be_leaf_ub_reach_p(ref_, target, xa_append_fast(xa_be_leaf_ub_succs(ref_, head(work)), tail(work)), map_put(seen, head(work), true))
    }
}

pub fn xa_be_leaf_ub_succs(ref_: Val, bn: Val) -> Val {
    xa_be_leaf_ub_succ_names(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref_, bn))), None)
}

pub fn xa_be_leaf_ub_succ_names(rs: Val, acc: Val) -> Val {
    if rs.is_none() {
        acc
    } else {
        xa_be_leaf_ub_succ_names(tail(rs), cons(nth(1, head(rs)), acc))
    }
}

/// Completion of the final round from the pre-untag state s2 and its untagged successor s2u: the tail on s2u when no
/// untagging step applied or its result passes every completion check, else the tail on s2 (the result without
/// untagging, so untagging never turns a qualifying clone into a decline). When the untagged result is Tier 2 through
/// an R9g bailout, the result without untagging wins if it has no bailout at all (a strictly better tier).
pub fn xa_be_leaf_ub_finish_pick(s2: Val, s2u: Val, f: Val, used_nc: Val) -> Val {
    let r = xa_be_leaf_ub_finish_tail(s2u, f);
    if al_eq(nth(1, s2u), nth(1, s2)) {
        r
    } else if (!(al_truthy(&(xa_be_leaf_ub_finish_ok_p(r, used_nc))))) {
        xa_be_leaf_ub_finish_tail(s2, f)
    } else if al_truthy(&(xa_be_leaf_ub_r9g_bail_p(r))) {
        xa_be_leaf_ub_finish_better(s2, r, f, used_nc)
    } else {
        r
    }
}

/// True when finished state r holds a `(trap "leaf_bail")` block and its script an R9g step (untagging may have cost a
/// division witness, so the clone without untagging can be Tier 1 where r is Tier 2).
pub fn xa_be_leaf_ub_r9g_bail_p(r: Val) -> Val {
    if al_truthy(&(xa_be_leaf_ub_rule_in_p(nth(1, r), sym("r9g")))) {
        (xa_be_leaf_ub_count_bails(nth(0, r), (nth(0, r)).get("order"), 0) > 0)
    } else {
        None
    }
}

/// The completion without untagging when it passes every check with no bailout block (a strictly better tier than the
/// untagged r), else r.
pub fn xa_be_leaf_ub_finish_better(s2: Val, r: Val, f: Val, used_nc: Val) -> Val {
    let r0 = xa_be_leaf_ub_finish_tail(s2, f);
    if (al_truthy(&(xa_be_leaf_ub_finish_ok_p(r0, used_nc))) &&
        (xa_be_leaf_ub_count_bails(nth(0, r0), (nth(0, r0)).get("order"), 0) == 0)) {
        r0
    } else {
        r
    }
}

/// Final-round tail after the untagging passes: guarded W2 injection (`R9g`) and witnessed `nz` / `u32` stripping
/// (`R9`) on the final untagged IR, then dead-code and dead-parameter removal (and dead code once more when a pruned
/// parameter leaves its edge arguments dead).
pub fn xa_be_leaf_ub_finish_tail(s2: Val, f: Val) -> Val {
    let s2g = xa_be_leaf_ub_try_each(xa_be_leaf_ub_warm(s2), f, sym("r9g"), xa_be_leaf_ub_insts_where(nth(0, s2), (nth(0, s2)).get("order"), vec!["l.sdiv", "l.srem", "l.udiv", "l.urem"], None, None));
    let s2w = xa_be_leaf_ub_warm(s2g);
    let s3 = xa_be_leaf_ub_try_each(s2w, f, sym("r9"), xa_be_leaf_ub_insts_where(nth(0, s2w), (nth(0, s2w)).get("order"), vec!["l.sdiv", "l.srem", "l.udiv", "l.urem"], None, None));
    let s4 = xa_be_leaf_ub_dce(s3, f, 128);
    let s5 = xa_be_leaf_ub_try_dps(s4, f, xa_be_leaf_ub_dead_params(nth(0, s4), tail((nth(0, s4)).get("order")), None));
    if al_eq(nth(1, s5), nth(1, s4)) {
        s5
    } else {
        xa_be_leaf_ub_dce(s5, f, 128)
    }
}

/// True when finished search state s passes the completion checks of `xa-be-leaf-ub-search-data` (budget left, block
/// cap, R8nc profitability when used-nc, re-derived final obligations, clone size cap).
pub fn xa_be_leaf_ub_finish_ok_p(s: Val, used_nc: Val) -> Val {
    let ref_ = nth(0, s);
    if (nth(3, s) > 0) {
        if (xa_list_len(ref_.get("order")) <= xa_be_leaf_ub_max_blks()) {
            if al_truthy(&((if (!al_truthy(&(used_nc))) { true } else { xa_be_leaf_ub_r8nc_profitable_p(ref_) }))) {
                if al_truthy(&(xa_be_leaf_ub_final_ok_p(ref_))) {
                    xa_be_leaf_ub_size_ok_p(xa_be_leaf_ub_mk_unpriv(ref_))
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

/// Untagging passes of the final round f, after R6final and before R9g/R9 so division witnesses are computed on the
/// untagged IR: R11p raw `c-ptr` carriers, R16 return words, R12 shift-pair cancellation to a fixpoint, R13 scaled
/// induction-variable descale. They draw on their own attempt counter (the global budget is restored afterwards), and
/// `xa-be-leaf-ub-finish` falls back to the tail without them when the untagged completion fails any check, so they
/// never turn a qualifying clone into a decline.
pub fn xa_be_leaf_ub_untag(s: Val, f: Val, g: Val) -> Val {
    xa_be_leaf_ub_untag_rest(xa_be_leaf_ub_untag_r11p(s, f), s, f, g)
}

/// The R11p transactions of the untagging passes (shared by both variants of `xa-be-leaf-ub-finish-loopraw`).
pub fn xa_be_leaf_ub_untag_r11p(s: Val, f: Val) -> Val {
    xa_be_leaf_ub_try_each(s, f, sym("r11p"), xa_be_leaf_ub_ptr_params(nth(0, s), (nth(0, s)).get("params"), None))
}

/// The untagging passes after R11p (state s1p) on the pre-untag state s. The loop-raw variant (g) stops right after
/// R14 when R14 applied nothing: its caller then discards it.
/// R16 candidates: `i64` words of a structurally `Z` fix.word, in block order.
pub fn xa_be_leaf_ub_r16_cands(ref_: Val) -> Val {
    xa_be_leaf_ub_r16_keep(ref_, xa_be_leaf_ub_insts_where(ref_, ref_.get("order"), vec!["l.val.bits"], "i64", None), None)
}

pub fn xa_be_leaf_ub_r16_keep(ref_: Val, ws: Val, acc: Val) -> Val {
    if ws.is_none() {
        reverse(acc)
    } else {
        xa_be_leaf_ub_r16_keep(ref_, tail(ws), (if al_truthy(&(xa_be_leaf_rw_r16_x(ref_, head(ws)))) { cons(head(ws), acc) } else { acc }))
    }
}

pub fn xa_be_leaf_ub_untag_rest(s1p: Val, s: Val, f: Val, g: Val) -> Val {
    let c14 = if (al_truthy(&(g)) && al_truthy(&(xa_be_leaf_ub_back_edge_p(nth(0, s1p))))) {
        xa_be_leaf_ub_r14_cands(nth(0, s1p), tail((nth(0, s1p)).get("order")), None)
    } else {
        None
    };
    let s1 = (if c14.is_none() { s1p } else { xa_be_leaf_ub_try_each(s1p, f, sym("r14"), c14) });
    if (al_truthy(&(g)) && (!(al_truthy(&(xa_be_leaf_ub_rule_in_p(nth(1, s1), sym("r14"))))))) {
        vec![nth(0, s1), nth(1, s1), nth(2, s1), nth(3, s)]
    } else {
        let s16 = xa_be_leaf_ub_try_each(s1, f, sym("r16"), xa_be_leaf_ub_r16_cands(nth(0, s1)));
        let s2 = xa_be_leaf_ub_r12_fix(s16, f, (if al_truthy(&(g)) { 8 } else { 4 }), g);
        let c13 = xa_be_leaf_ub_iv8_cands(nth(0, s2), tail((nth(0, s2)).get("order")), None);
        let s3 = (if c13.is_none() { s2 } else { xa_be_leaf_ub_try_each_w(s2, f, sym("r13"), c13) });
        vec![nth(0, s3), nth(1, s3), nth(2, s3), nth(3, s)]
    }
}

/// `xa-be-leaf-ub-try-each` that warms the cached analysis before every attempt (a no-op unless the previous success
/// dirtied it), so a failed attempt never discards a freshly computed analysis and the next one recomputes it. The
/// analysis is computed on the same program state the validator's replay computes it on (failed attempts change
/// nothing), so search and replay decide identically.
pub fn xa_be_leaf_ub_try_each_w(s: Val, rnd: Val, rule: Val, xs: Val) -> Val {
    if (xs.is_none() || (nth(3, s) <= 0)) {
        s
    } else {
        xa_be_leaf_ub_try_each_w(xa_be_leaf_ub_try(xa_be_leaf_ub_warm(s), vec![rnd, rule, head(xs)]), rnd, rule, tail(xs))
    }
}

/// `val` parameters of non-entry blocks (R14 seeds), block order.
pub fn xa_be_leaf_ub_r14_cands(ref_: Val, ns: Val, acc: Val) -> Val {
    if ns.is_none() {
        reverse(acc)
    } else {
        xa_be_leaf_ub_r14_cands(ref_, tail(ns), xa_be_leaf_ub_r14_ps(xa_be_leaf_rb_params(xa_be_leaf_rw_blk(ref_, head(ns))), acc))
    }
}

pub fn xa_be_leaf_ub_r14_ps(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else if (xa_air_v_param_type(head(ps)).to_string() == "val") {
        xa_be_leaf_ub_r14_ps(tail(ps), cons(head(head(ps)), acc))
    } else {
        xa_be_leaf_ub_r14_ps(tail(ps), acc)
    }
}

/// Function parameters still carrying `tagged-56-ptr` (R11p candidates), in parameter order.
pub fn xa_be_leaf_ub_ptr_params(ref_: Val, ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else if (ref_.get("tags").get(head(head(ps))) == "tagged-56-ptr") {
        xa_be_leaf_ub_ptr_params(ref_, tail(ps), cons(head(head(ps)), acc))
    } else {
        xa_be_leaf_ub_ptr_params(ref_, tail(ps), acc)
    }
}

/// `i64` parameters of non-entry blocks read by some `(l.sar p (i 3))` (R13 seeds), block order.
pub fn xa_be_leaf_ub_iv8_cands(ref_: Val, ns: Val, acc: Val) -> Val {
    if ns.is_none() {
        reverse(acc)
    } else {
        xa_be_leaf_ub_iv8_cands(ref_, tail(ns), xa_be_leaf_ub_iv8_ps(ref_, xa_be_leaf_rb_params(xa_be_leaf_rw_blk(ref_, head(ns))), acc))
    }
}

pub fn xa_be_leaf_ub_iv8_ps(ref_: Val, ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else if ((xa_air_v_param_type(head(ps)).to_string() == "i64") &&
        al_truthy(&(xa_be_leaf_ub_sar3_site_p(xa_be_leaf_rw_sites(ref_, head(head(ps))), head(head(ps)))))) {
        xa_be_leaf_ub_iv8_ps(ref_, tail(ps), cons(head(head(ps)), acc))
    } else {
        xa_be_leaf_ub_iv8_ps(ref_, tail(ps), acc)
    }
}

pub fn xa_be_leaf_ub_sar3_site_p(ss: Val, n: Val) -> Val {
    if ss.is_none() {
        None
    } else if (al_eq(nth(1, head(ss)), sym("inst")) &&
        (xa_be_leaf_rw_op(nth(2, head(ss))) == "l.sar") &&
        al_truthy(&(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(nth(2, head(ss)), 0), n))) &&
        al_truthy(&(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(nth(2, head(ss)), 1), 3)))) {
        true
    } else {
        xa_be_leaf_ub_sar3_site_p(tail(ss), n)
    }
}

/// True when some operand of os is an `l.sar` or `l.shr` result (an R12 mask-arm candidate).
pub fn xa_be_leaf_ub_r12_shr_read_p(ref_: Val, os: Val) -> Val {
    if os.is_none() {
        None
    } else if al_truthy(&({
        let y = xa_be_leaf_rw_vname(head(os));
        if al_truthy(&(y)) {
            al_or(xa_be_leaf_rw_dop(ref_, y, "l.sar"), || xa_be_leaf_rw_dop(ref_, y, "l.shr"))
        } else {
            None
        }
    })) {
        true
    } else {
        xa_be_leaf_ub_r12_shr_read_p(ref_, tail(os))
    }
}

/// R12 passes to a fixpoint (at most fuel passes), each over the candidates of the current ref; an R12g pass starts with
/// an explicit `R12w` analysis refresh when a prior `R12g` step has not yet been refreshed (a script step, so the replay
/// refreshes at the same point), because R12g's distributions keep the cached analysis within a pass, and a g fixpoint
/// that ends with an R12g step after its last `R12w` (stopped by fuel or budget, or by a pass with no candidates) closes
/// with one more `R12w`, budget or not, so the later rules never read an analysis older than the last R12g step.
pub fn xa_be_leaf_ub_r12_fix(s: Val, rnd: Val, fuel: Val, g: Val) -> Val {
    let cs = if (nth(3, s) <= 0) {
        None
    } else {
        xa_be_leaf_ub_r12_cands(nth(0, s), (nth(0, s)).get("order"), None, g)
    };
    let s0 = if (al_truthy(&(g)) && al_truthy(&(cs)) && al_truthy(&(xa_be_leaf_ub_r12w_pending_p(nth(1, s))))) {
        xa_be_leaf_ub_try(vec![nth(0, s), nth(1, s), None, nth(3, s)], vec![rnd, sym("r12w")])
    } else {
        vec![nth(0, s), nth(1, s), None, nth(3, s)]
    };
    let s1 = if cs.is_none() {
        s0
    } else {
        xa_be_leaf_ub_try_each_w(vec![nth(0, s0), nth(1, s0), None, nth(3, s0)], rnd, (if al_truthy(&(g)) { sym("r12g") } else { sym("r12") }), cs)
    };
    if ((!(al_truthy(&(nth(2, s1))))) || (fuel <= 1) || (nth(3, s1) <= 0)) {
        let s2 = if (al_truthy(&(g)) && al_truthy(&(xa_be_leaf_ub_r12w_pending_p(nth(1, s1))))) {
            xa_be_leaf_ub_r12w_close(s1, rnd)
        } else {
            s1
        };
        vec![nth(0, s2), nth(1, s2), al_or(nth(2, s), || nth(2, s1)), nth(3, s2)]
    } else {
        xa_be_leaf_ub_r12_fix(vec![nth(0, s1), nth(1, s1), true, nth(3, s1)], rnd, al_wrap((fuel - 1)), g)
    }
}

/// True when script sc (newest step first) has an R12g step after its last R12w step: the cached analysis predates it.
pub fn xa_be_leaf_ub_r12w_pending_p(sc: Val) -> Val {
    if sc.is_none() {
        None
    } else if al_eq(nth(1, head(sc)), sym("r12w")) {
        None
    } else if al_eq(nth(1, head(sc)), sym("r12g")) {
        true
    } else {
        xa_be_leaf_ub_r12w_pending_p(tail(sc))
    }
}

/// Close an R12g fixpoint with an `R12w` refresh step regardless of the remaining budget, through the shared step
/// dispatcher (R12w only marks the analysis dirty and cannot fail; the replay applies it at the same point).
pub fn xa_be_leaf_ub_r12w_close(s: Val, rnd: Val) -> Val {
    let step = vec![rnd, sym("r12w")];
    vec![xa_be_leaf_ub_step(nth(0, s), step), cons(step, nth(1, s)), nth(2, s), nth(3, s)]
}

/// Destinations of `l.sar`/`l.shr`/`l.add`/`l.sub`/compare instructions reading a `(l.shl x (i a))` word and of `l.shl` instructions
/// reading a `(l.sar x (i a))` word, `a <= 3` (R12 candidates), block order.
pub fn xa_be_leaf_ub_r12_cands(ref_: Val, ns: Val, acc: Val, g: Val) -> Val {
    if ns.is_none() {
        reverse(acc)
    } else {
        xa_be_leaf_ub_r12_cands(ref_, tail(ns), xa_be_leaf_ub_r12_is(ref_, xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref_, head(ns))), acc, g), g)
    }
}

pub fn xa_be_leaf_ub_r12_is(ref_: Val, is: Val, acc: Val, g: Val) -> Val {
    if is.is_none() {
        acc
    } else if al_truthy(&({
        let op = xa_be_leaf_rw_op(head(is));
        if al_truthy(&(xa_be_leaf_rw_d0(head(is)))) {
            al_or(
                if al_truthy(&(if (op == "l.sar") {
                        true
                    } else {
                        if (op == "l.shr") {
                            true
                        } else {
                            if (op == "l.add") {
                                true
                            } else {
                                if (op == "l.sub") {
                                    true
                                } else {
                                    al_or(
                                        xa_be_leaf_iv_cmp_op_p(op),
                                        || (if al_truthy(&(g)) { ((op == "l.and") || ((op == "l.or") || (op == "l.xor"))) } else { None })
                                    )
                                }
                            }
                        }
                    })) {
                    xa_be_leaf_ub_r12_reads_p(ref_, xa_air_inst_args(head(is)))
                } else {
                    None
                },
                || al_or(
                    if al_truthy(&(g)) {
                        if (op == "l.and") {
                            xa_be_leaf_ub_r12_shr_read_p(ref_, xa_air_inst_args(head(is)))
                        } else {
                            None
                        }
                    } else {
                        None
                    },
                    || if (op == "l.shl") {
                        xa_be_leaf_rw_sar_src(ref_, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(head(is), 0)))
                    } else {
                        None
                    }
                )
            )
        } else {
            None
        }
    })) {
        xa_be_leaf_ub_r12_is(ref_, tail(is), cons(xa_be_leaf_rw_d0(head(is)), acc), g)
    } else {
        xa_be_leaf_ub_r12_is(ref_, tail(is), acc, g)
    }
}

pub fn xa_be_leaf_ub_r12_reads_p(ref_: Val, os: Val) -> Val {
    if os.is_none() {
        None
    } else if al_truthy(&(xa_be_leaf_rw_shl_src(ref_, xa_be_leaf_rw_vname(head(os))))) {
        true
    } else {
        xa_be_leaf_ub_r12_reads_p(ref_, tail(os))
    }
}

/// Audited AIR-L allowlist of unified leaf clones (Section 3.3): pure scalar ops, scalar FP, `ffi`-capable foreign
/// memory ops, carry/overflow, and division (destination `i64`). Every other opcode fails closed.
pub fn xa_be_leaf_ub_op_ok_p(op: Val) -> Val {
    al_or(
        xa_be_x64_leaf_air_op_ok_p(op),
        || xa_set_has(
            op,
            " l.fadd l.fsub l.fmul l.fdiv l.fsqrt l.ffloor l.fceil l.ftrunc l.fmin l.fmax l.fcmp l.cvt.f64.i64 l.bitcast l.i64.to.ptr l.alloca l.load l.loadx l.store l.storex l.memcpy l.cvt.f64.f32 l.cvt.f32.f64 l.umulh l.mulh l.add.c l.sub.c l.add.ovf l.sub.ovf l.mul.ovf l.sdiv l.srem l.udiv l.urem "
        )
    )
}

/// True when `l.load`/`l.store`/`l.loadx`/`l.storex` instruction `i` in block `bn` accesses an `l.alloca (i N)` base
/// strictly within `[0, N)` as proven by analysis `an` (so stack scratch can never overwrite frame/caller memory).
pub fn xa_be_leaf_ub_alloca_mem_ok_p(ref_: Val, an: Val, bn: Val, i: Val) -> Val {
    let op = xa_be_leaf_rw_op(i);
    let as_ = xa_air_inst_args(i);
    let ty = if (pairp(as_) && pairp(head(as_)) && al_eq(head(head(as_)), sym("imm-type"))) {
        (nth(1, head(as_))).to_string()
    } else {
        ""
    };
    let sz = (if (ty == "i8") { 1 } else { (if (ty == "i16") { 2 } else { (if ((ty == "i32") || (ty == "f32")) { 4 } else { (if ((ty == "i64") || (ty == "f64")) { 8 } else { 0 }) }) }) });
    let ai = if ((sz > 0) && pairp(tail(as_))) {
        xa_be_leaf_rw_dop(ref_, xa_be_leaf_rw_vname(nth(1, as_)), "l.alloca")
    } else {
        None
    };
    let a0 = (if al_truthy(&(ai)) { xa_be_leaf_rw_arg(ai, 0) } else { None });
    let asz = if (pairp(a0) &&
            al_eq(head(a0), sym("imm-i")) &&
            numberp(nth(1, a0)) &&
            (!(f64p(nth(1, a0)))) &&
            (nth(1, a0) >= 1) &&
            (nth(1, a0) <= 2048)) {
        nth(1, a0)
    } else {
        None
    };
    if asz.is_none() {
        None
    } else if ((op == "l.load") || (op == "l.store")) {
        (
            pairp(nth(2, as_)) &&
            (
                al_eq(head(nth(2, as_)), sym("imm-i")) &&
                (
                    numberp(nth(1, nth(2, as_))) &&
                    (
                        (!(f64p(nth(1, nth(2, as_))))) &&
                        ((nth(1, nth(2, as_)) >= 0) && ((nth(1, nth(2, as_)) + sz) <= asz))
                    )
                )
            )
        )
    } else if (((op == "l.loadx") || (op == "l.storex")) &&
        al_truthy(&(bn)) &&
        (!(al_eq(an, sym("fail")))) &&
        pairp(nth(3, as_)) &&
        al_eq(head(nth(3, as_)), sym("imm-i")) &&
        numberp(nth(1, nth(3, as_))) &&
        (!(f64p(nth(1, nth(3, as_))))) &&
        pairp(nth(4, as_)) &&
        al_eq(head(nth(4, as_)), sym("imm-i")) &&
        numberp(nth(1, nth(4, as_))) &&
        (!(f64p(nth(1, nth(4, as_)))))) {
        let sc = nth(1, nth(3, as_));
        let disp = nth(1, nth(4, as_));
        let av = xa_be_leaf_rw_av(an, bn, nth(2, as_));
        (
            (sc > 0) &&
            (
                (sc <= 8) &&
                (
                    vecp(av) &&
                    (
                        (((sc * xa_be_leaf_iv_lo(av)) + disp) >= 0) &&
                        ((((sc * xa_be_leaf_iv_hi(av)) + disp) + sz) <= asz)
                    )
                )
            )
        )
    } else {
        None
    }
}

/// True when operand o names a `ptr-raw` value (produced by `l.i64.to.ptr`).
pub fn xa_be_leaf_ub_ptr_p(ref_: Val, o: Val) -> Val {
    (!((xa_be_leaf_rw_dop(ref_, xa_be_leaf_rw_vname(o), "l.i64.to.ptr")).is_none()))
}

/// True when every site in `ss` is a proven in-bounds read-only load on immutable `.rodata` entry `re` via `(var nm)`.
/// Byte-buffer LUTs (`'str`, `'u8v`) admit `i8`/`i16`/`i32`/`i64` loads (`bytes-u16-at`, `bytes-u32-at`, `bytes-i64-at`,
/// `bytes-u64-at`), and all LUT kinds admit constant base offsets `disp >= base` (`C + idx`) proven strictly in `[0, n*eb)`.
pub fn xa_be_leaf_ub_ro_sites_ok_p(an: Val, nm: Val, re: Val, ss: Val) -> Val {
    if ss.is_none() {
        true
    } else {
        let s = head(ss);
        let inst_p = al_eq(nth(1, s), sym("inst"));
        let bn = nth(0, s);
        let i = nth(2, s);
        let op = (if al_truthy(&(inst_p)) { xa_be_leaf_rw_op(i) } else { "" });
        let as_ = (if al_truthy(&(inst_p)) { xa_air_inst_args(i) } else { None });
        let k = head(re);
        let n = nth(1, re);
        let na = xa_list_len(as_);
        let ty = if (pairp(as_) && pairp(head(as_)) && al_eq(head(head(as_)), sym("imm-type"))) {
            (nth(1, head(as_))).to_string()
        } else {
            ""
        };
        let md = (if al_eq(k, sym("str")) { vec!["i8", 1, 6, 14] } else { (if al_eq(k, sym("vec")) { vec!["val", 8, 3, 11] } else { (if al_eq(k, sym("u8v")) { vec!["i8", 1, 3, 11] } else { (if al_eq(k, sym("i32v")) { vec!["i32", 4, 3, 11] } else { vec!["i64", 8, 3, 11] }) }) }) });
        let ety = nth(0, md);
        let eb = nth(1, md);
        let lo_off = nth(2, md);
        let base = nth(3, md);
        let byte_p = (al_eq(k, sym("str")) || al_eq(k, sym("u8v")));
        let aw = (if (ty == ety) { eb } else { (if al_truthy(&(byte_p)) { (if (ty == "i16") { 2 } else { (if (ty == "i32") { 4 } else { (if (ty == "i64") { 8 } else { 0 }) }) }) } else { 0 }) });
        let ok = (if ((op == "l.load") &&
            (na == 3) &&
            al_truthy(&(xa_be_leaf_rw_var_p(nth(1, as_), nm))) &&
            pairp(nth(2, as_)) &&
            al_eq(head(nth(2, as_)), sym("imm-i")) &&
            numberp(nth(1, nth(2, as_))) &&
            (!(f64p(nth(1, nth(2, as_)))))) { {
            let off = nth(1, nth(2, as_));
            if ((ty == "i64") && (off == lo_off)) {
                true
            } else {
                if (aw > 0) {
                    if (off >= base) {
                        if (((off - base) + aw) <= (n * eb)) {
                            (if al_truthy(&(byte_p)) { byte_p } else { (((off - base) & al_wrap((eb - 1))) == 0) })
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
        } } else { (if ((op == "l.loadx") &&
            (na == 5) &&
            al_truthy(&(xa_be_leaf_rw_var_p(nth(1, as_), nm))) &&
            (aw > 0) &&
            pairp(nth(3, as_)) &&
            al_eq(head(nth(3, as_)), sym("imm-i")) &&
            numberp(nth(1, nth(3, as_))) &&
            (!(f64p(nth(1, nth(3, as_))))) &&
            pairp(nth(4, as_)) &&
            al_eq(head(nth(4, as_)), sym("imm-i")) &&
            numberp(nth(1, nth(4, as_))) &&
            (!(f64p(nth(1, nth(4, as_)))))) { {
            let sc = nth(1, nth(3, as_));
            let disp = nth(1, nth(4, as_));
            let av = (if al_eq(an, sym("fail")) { None } else { xa_be_leaf_rw_av(an, bn, nth(2, as_)) });
            if vecp(av) {
                if (disp >= base) {
                    if al_truthy(&(byte_p)) {
                        (
                            ((sc == 1) || ((sc == 2) || ((sc == 4) || (sc == 8)))) &&
                            (
                                (((sc * xa_be_leaf_iv_lo(av)) + (disp - base)) >= 0) &&
                                ((((sc * xa_be_leaf_iv_hi(av)) + (disp - base)) + aw) <= n)
                            )
                        )
                    } else {
                        if ((disp - base) <= (n * eb)) {
                            if (((disp - base) & al_wrap((eb - 1))) == 0) {
                                if ((sc == eb) &&
                                        (((sc * xa_be_leaf_iv_lo(av)) + (disp - base)) >= 0) &&
                                        ((((sc * xa_be_leaf_iv_hi(av)) + (disp - base)) + eb) <= (n * eb))) {
                                    true
                                } else {
                                    if (eb == 8) {
                                        if (sc == 1) {
                                            if al_truthy(&(xa_be_leaf_iv_z(av))) {
                                                (
                                                    ((xa_be_leaf_iv_lo(av) + (disp - base)) >= 0) &&
                                                    (((xa_be_leaf_iv_hi(av) + (disp - base)) + 8) <= (n * 8))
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
        } } else { None }) });
        (if al_truthy(&(ok)) { xa_be_leaf_ub_ro_sites_ok_p(an, nm, re, tail(ss)) } else { None })
    }
}

/// True when SSA name `nm` is an immutable `.rodata` LUT `val` (`val-ro`) whose EVERY use is a proven in-bounds
/// read-only load (never escapes to `ret`, stores, calls, or block-param edges).
pub fn xa_be_leaf_ub_ro_val_p(ref_: Val, an: Val, nm: Val) -> Val {
    let ro = ref_.get("ro");
    let i = if (mapp(ro) && (ro.len() > 0) && al_truthy(&(nm))) {
        xa_be_leaf_rw_dop(ref_, nm, "h.const")
    } else {
        None
    };
    let a0 = if (al_truthy(&(i)) && (xa_be_leaf_rw_dty(i) == "val")) {
        xa_be_leaf_rw_arg(i, 0)
    } else {
        None
    };
    let re = if (pairp(a0) && al_eq(head(a0), sym("imm-data")) && ro.contains_key((nth(1, a0)).to_string())) {
        ro.get((nth(1, a0)).to_string())
    } else {
        None
    };
    if al_truthy(&(re)) {
        if (!(al_eq(an, sym("fail")))) {
            xa_be_leaf_ub_ro_sites_ok_p(an, nm, re, xa_be_leaf_rw_sites(ref_, nm))
        } else {
            None
        }
    } else {
        None
    }
}

/// Per-instruction obligation: allowlisted op; `h.const` an in-range fixnum `val` or non-escaping `val-ro` LUT;
/// foreign memory on `ptr-raw` bases (or read-only `val-ro` LUT bases); `l.memcpy` length `0 <= k <= 64`;
/// `l.i64.to.ptr` carrying `("cap" "ffi")`; no residual `"u32"` on a division; overflow/division destinations `i64`.
pub fn xa_be_leaf_ub_inst_ok_an_p(ref_: Val, an: Val, bn: Val, i: Val) -> Val {
    let op = xa_be_leaf_rw_op(i);
    let a0 = xa_be_leaf_rw_arg(i, 0);
    let as_ = xa_air_inst_args(i);
    if al_truthy(&(xa_be_leaf_ub_op_ok_p(op))) {
        (if (op == "h.const") { if (xa_be_leaf_rw_dty(i) == "val") {
            if pairp(a0) {
                al_or(
                    (if al_eq(head(a0), sym("imm-i")) { xa_be_leaf_iv_fix_p(nth(1, a0)) } else { None }),
                    || if al_eq(head(a0), sym("imm-data")) {
                        xa_be_leaf_ub_ro_val_p(ref_, an, xa_be_leaf_rw_d0(i))
                    } else {
                        None
                    }
                )
            } else {
                None
            }
        } else {
            None
        } } else { (if (op == "l.alloca") { (
            (xa_be_leaf_rw_dty(i) == "ptr") &&
            (
                pairp(a0) &&
                (
                    al_eq(head(a0), sym("imm-i")) &&
                    (
                        numberp(nth(1, a0)) &&
                        (
                            (!(f64p(nth(1, a0)))) &&
                            (
                                (nth(1, a0) >= 1) &&
                                ((nth(1, a0) <= 2048) && (xa_be_leaf_rw_r5a_ta(ref_, ref_.get("order"), None, 0) <= 2048))
                            )
                        )
                    )
                )
            )
        ) } else { (if ((op == "l.load") || (op == "l.loadx")) { if pairp(a0) {
            if al_eq(head(a0), sym("imm-type")) {
                if al_truthy(&({
                        let ty = (nth(1, a0)).to_string();
                        (
                            (ty == "i8") ||
                            (
                                (ty == "i16") ||
                                ((ty == "i32") || ((ty == "i64") || ((ty == "f32") || ((ty == "f64") || (ty == "val")))))
                            )
                        )
                    })) {
                    al_or(
                        if (!((nth(1, a0)).to_string() == "val")) {
                            xa_be_leaf_ub_ptr_p(ref_, xa_be_leaf_rw_arg(i, 1))
                        } else {
                            None
                        },
                        || al_or(
                            if (!ref_.get("ro").is_none()) {
                                xa_be_leaf_ub_ro_val_p(ref_, an, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i, 1)))
                            } else {
                                None
                            },
                            || if al_truthy(&(ref_.get("has-alloca"))) {
                                xa_be_leaf_ub_alloca_mem_ok_p(ref_, an, bn, i)
                            } else {
                                None
                            }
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
        } } else { (if ((op == "l.store") || (op == "l.storex")) { if pairp(a0) {
            if al_eq(head(a0), sym("imm-type")) {
                if al_truthy(&({
                        let ty = (nth(1, a0)).to_string();
                        (
                            (ty == "i8") ||
                            ((ty == "i16") || ((ty == "i32") || ((ty == "i64") || ((ty == "f32") || (ty == "f64")))))
                        )
                    })) {
                    al_or(
                        xa_be_leaf_ub_ptr_p(ref_, xa_be_leaf_rw_arg(i, 1)),
                        || if al_truthy(&(ref_.get("has-alloca"))) {
                            xa_be_leaf_ub_alloca_mem_ok_p(ref_, an, bn, i)
                        } else {
                            None
                        }
                    )
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        } } else { (if (op == "l.memcpy") { if (xa_list_len(as_) == 3) {
            if al_truthy(&(xa_be_leaf_ub_ptr_p(ref_, nth(0, as_)))) {
                if al_truthy(&(xa_be_leaf_ub_ptr_p(ref_, nth(1, as_)))) {
                    (
                        pairp(nth(2, as_)) &&
                        (
                            al_eq(head(nth(2, as_)), sym("imm-i")) &&
                            ((nth(1, nth(2, as_)) >= 0) && (nth(1, nth(2, as_)) <= 64))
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
        } } else { (if (op == "l.i64.to.ptr") { {
            let c = xa_air_v_get_attr(xa_air_inst_attrs(i), "cap");
            (if al_truthy(&(c)) { (tail(c).to_string() == "ffi") } else { None })
        } } else { (if ((op == "l.sdiv") || (op == "l.srem") || (op == "l.udiv") || (op == "l.urem")) { ((xa_be_leaf_rw_dty(i) == "i64") && (xa_air_v_get_attr(xa_air_inst_attrs(i), "u32")).is_none()) } else { true }) }) }) }) }) }) })
    } else {
        None
    }
}

/// Every instruction of every block satisfies its obligation.
pub fn xa_be_leaf_ub_insts_ok_an_p(ref_: Val, an: Val, ns: Val) -> Val {
    if ns.is_none() {
        true
    } else if al_truthy(&(xa_be_leaf_ub_is_ok_an_p(ref_, an, head(ns), xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref_, head(ns)))))) {
        xa_be_leaf_ub_insts_ok_an_p(ref_, an, tail(ns))
    } else {
        None
    }
}

pub fn xa_be_leaf_ub_is_ok_an_p(ref_: Val, an: Val, bn: Val, is: Val) -> Val {
    if is.is_none() {
        true
    } else if al_truthy(&(xa_be_leaf_ub_inst_ok_an_p(ref_, an, bn, head(is)))) {
        xa_be_leaf_ub_is_ok_an_p(ref_, an, bn, tail(is))
    } else {
        None
    }
}

pub fn xa_be_leaf_ub_insts_ok_p(ref_: Val, ns: Val) -> Val {
    let ra = xa_be_leaf_rw_an(ref_);
    xa_be_leaf_ub_insts_ok_an_p(head(ra), tail(ra), ns)
}

/// Terminator obligation: `jump`, `br`, `switch`, `ret`, or `(trap "leaf_bail")` with zero extra operands;
/// strict bailouts require strict `touched-effect == false` (`tch`), and only per-site verified `R8e` blocks
/// in `r8eb` may use read-only `wr-touched == false` (`wtch`).
pub fn xa_be_leaf_ub_terms_ok_p(ref_: Val, ns: Val, tch: Val, wtch: Val, r8eb: Val) -> Val {
    if ns.is_none() {
        true
    } else if al_truthy(&({
        let bn = head(ns);
        let b = xa_be_leaf_rw_blk(ref_, bn);
        let op = xa_be_leaf_rw_top(b);
        if (op == "jump") {
            true
        } else {
            if (op == "br") {
                true
            } else {
                if (op == "switch") {
                    true
                } else {
                    if (op == "ret") {
                        true
                    } else {
                        if al_truthy(&(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(b)))) {
                            (!((if (mapp(r8eb) && r8eb.contains_key(bn)) { wtch } else { tch }).contains_key(bn)))
                        } else {
                            None
                        }
                    }
                }
            }
        }
    })) {
        xa_be_leaf_ub_terms_ok_p(ref_, tail(ns), tch, wtch, r8eb)
    } else {
        None
    }
}

/// Closed-sort obligation for every `val` value (instruction destinations and block/function parameters): it must be
/// `val-fx` (re-derived `Z` at its definition); any `val` with no sort (nil, BigInt, heap, boxes) declines.
pub fn xa_be_leaf_ub_vals_fx_p(ref_: Val, an: Val, ns: Val) -> Val {
    if ns.is_none() {
        true
    } else if al_truthy(&(xa_be_leaf_ub_blk_vals_fx_p(ref_, an, head(ns)))) {
        xa_be_leaf_ub_vals_fx_p(ref_, an, tail(ns))
    } else {
        None
    }
}

pub fn xa_be_leaf_ub_blk_vals_fx_p(ref_: Val, an: Val, bn: Val) -> Val {
    let b = xa_be_leaf_rw_blk(ref_, bn);
    if al_truthy(&(xa_be_leaf_ub_names_fx_p(ref_, an, bn, xa_be_leaf_ub_val_names(xa_be_leaf_rb_params(b), None)))) {
        xa_be_leaf_ub_names_fx_p(ref_, an, bn, xa_be_leaf_ub_val_dsts(xa_be_leaf_rb_insts(b), None))
    } else {
        None
    }
}

pub fn xa_be_leaf_ub_val_names(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else if (xa_air_v_param_type(head(ps)).to_string() == "val") {
        xa_be_leaf_ub_val_names(tail(ps), cons(head(head(ps)), acc))
    } else {
        xa_be_leaf_ub_val_names(tail(ps), acc)
    }
}

pub fn xa_be_leaf_ub_val_dsts(is: Val, acc: Val) -> Val {
    if is.is_none() {
        acc
    } else {
        xa_be_leaf_ub_val_dsts(tail(is), xa_be_leaf_ub_val_names(xa_air_inst_dsts(head(is)), acc))
    }
}

pub fn xa_be_leaf_ub_names_fx_p(ref_: Val, an: Val, bn: Val, ns: Val) -> Val {
    if ns.is_none() {
        true
    } else if (al_truthy(&(xa_be_leaf_iv_z(xa_be_leaf_rw_av(an, bn, vec![sym("var"), head(ns)])))) ||
        al_truthy(&(xa_be_leaf_ub_ro_val_p(ref_, an, head(ns))))) {
        xa_be_leaf_ub_names_fx_p(ref_, an, bn, tail(ns))
    } else {
        None
    }
}

/// Representation tags are final and agree with the parameter carriers: `val` for `tagged-*`/`raw-i32`/`raw-u32`,
/// `i64` for `raw-u64-mod`/`raw-bool`/`raw-ptr56`, `f64` for `raw-f64`.
pub fn xa_be_leaf_ub_tags_ok_p(ref_: Val, ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if al_truthy(&({
        let tg = ref_.get("tags").get(head(head(ps)));
        let ty = xa_air_v_param_type(head(ps)).to_string();
        if ((tg == "tagged-61-signed") ||
            (tg == "tagged-60-unsigned") ||
            (tg == "tagged-56-ptr") ||
            (tg == "raw-i32") ||
            (tg == "raw-u32")) {
            (ty == "val")
        } else if ((tg == "raw-u64-mod") || (tg == "raw-bool") || (tg == "raw-ptr56")) {
            (ty == "i64")
        } else if (tg == "raw-f64") {
            (ty == "f64")
        } else {
            None
        }
    })) {
        xa_be_leaf_ub_tags_ok_p(ref_, tail(ps))
    } else {
        None
    }
}

/// True when ref contains a `(trap "leaf_bail")`.
pub fn xa_be_leaf_ub_has_bail_p(ref_: Val, ns: Val) -> Val {
    if ns.is_none() {
        None
    } else if al_truthy(&(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref_, head(ns)))))) {
        true
    } else {
        xa_be_leaf_ub_has_bail_p(ref_, tail(ns))
    }
}

/// True when some instruction of ref is `l.i64.to.ptr`.
pub fn xa_be_leaf_ub_has_i2p_p(ref_: Val) -> Val {
    pairp(xa_be_leaf_ub_insts_where(ref_, ref_.get("order"), vec!["l.i64.to.ptr"], None, None))
}

/// Re-derived final obligations on ref (shared by the unboxer and the validator): the final post-fixpoint exists,
/// tags and carriers agree, every instruction and terminator is admitted (Step 3f), every `val` is `val-fx`, the
/// return type is the uniform type, and `(caps ffi)` covers every `l.i64.to.ptr`.
pub fn xa_be_leaf_ub_final_ok_p(ref_: Val) -> Val {
    let ra = xa_be_leaf_rw_an(ref_);
    let ref1 = head(ra);
    let an = tail(ra);
    let ns = ref1.get("order");
    let r8eb = ref1.get("ro-err-blks");
    let has_r8e = (mapp(r8eb) && (r8eb.len() > 0));
    let tch = tail(xa_be_leaf_rw_touched_core(ref1, None));
    let wtch = (if al_truthy(&(has_r8e)) { tail(xa_be_leaf_rw_touched_core(ref1, true)) } else { tch });
    if (!(al_eq(an, sym("fail")))) {
        if al_truthy(&(xa_be_leaf_ub_tags_ok_p(ref1, ref1.get("params")))) {
            if (ref1.get("rets") == vec![xa_be_leaf_rw_uniform_ret(ref1.get("cret"))]) {
                if al_truthy(&(xa_be_leaf_ub_insts_ok_an_p(ref1, an, ns))) {
                    if al_truthy(&(xa_be_leaf_ub_terms_ok_p(ref1, ns, tch, wtch, r8eb))) {
                        if al_truthy(&(xa_be_leaf_ub_vals_fx_p(ref1, an, ns))) {
                            if (!al_truthy(&(xa_be_leaf_ub_has_i2p_p(ref1)))) {
                                true
                            } else {
                                xa_air_cap_allowed_p(
                                    xa_air_cap_bit("ffi"),
                                    {
                                        let c = ref1.get("caps");
                                        if c.is_none() {
                                            0
                                        } else {
                                            c
                                        }
                                    }
                                )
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

/// Used effect mask of AIR function f (body ops plus the loop `div` bit, as `xa-air-v-check-caps-and-effects`).
pub fn xa_be_leaf_ub_used_eff(f: Val) -> Val {
    let blks = xa_air_fn_blocks(f);
    let res = xa_air_v_caps_eff_blks(
        blks,
        0,
        xa_air_v_nblks(blks),
        None,
        xa_air_fn_caps(f),
        HashMap::new(),
        xa_air_fn_name(f),
        0,
        None
    );
    let cfg = xa_be_leaf_iv_cfg(f);
    let rpo = (if al_eq(cfg, sym("fail")) { None } else { xa_be_leaf_iv_rpo(cfg) });
    let pos = xa_be_leaf_iv_rpo_pos(rpo, 0, HashMap::new());
    let loop_p = (if (!(al_eq(cfg, sym("fail")))) { xa_be_leaf_ub_retreat_p(cfg, rpo, pos) } else { None });
    (head(res) | if (al_truthy(&(loop_p)) && (xa_air_v_has_attr_p(xa_air_fn_attrs(f), "total")).is_none()) {
        64
    } else {
        0
    })
}

pub fn xa_be_leaf_ub_retreat_p(cfg: Val, rpo: Val, pos: Val) -> Val {
    if rpo.is_none() {
        None
    } else if al_truthy(&(xa_be_leaf_ub_retreat_rs(xa_be_leaf_iv_succs(cfg, head(rpo)), head(rpo), pos))) {
        true
    } else {
        xa_be_leaf_ub_retreat_p(cfg, tail(rpo), pos)
    }
}

pub fn xa_be_leaf_ub_retreat_rs(rs: Val, b: Val, pos: Val) -> Val {
    if rs.is_none() {
        None
    } else if (pos.get(nth(1, head(rs))) <= pos.get(b)) {
        true
    } else {
        xa_be_leaf_ub_retreat_rs(tail(rs), b, pos)
    }
}

/// Build the unprivileged clone function from ref: recomputed `used-eff`, caps verbatim, fn-pre attributes, and NO
/// `"no-tc"` / `"noguard"`.
pub fn xa_be_leaf_ub_mk_unpriv(ref_: Val) -> Val {
    let f0 = xa_be_leaf_rw_to_fn(ref_);
    let ue = xa_be_leaf_ub_used_eff(f0);
    xa_air_mk_fn(
        xa_air_fn_name(f0),
        xa_air_fn_params(f0),
        xa_air_fn_rets(f0),
        ue,
        xa_air_fn_caps(f0),
        xa_air_fn_blocks(f0),
        xa_air_fn_valtbl(f0),
        xa_air_fn_valord(f0),
        xa_air_fn_blkidx(f0),
        xa_air_fn_attrs(f0)
    )
}

/// Comparable form of an instruction: destinations, op, operands, attributes (facts and source spans excluded).
pub fn xa_be_leaf_ub_inst_key(i: Val) -> Val {
    vec![xa_air_inst_dsts(i), xa_air_inst_op(i).to_string(), xa_air_inst_args(i), xa_air_inst_attrs(i)]
}

pub fn xa_be_leaf_ub_term_key(tm: Val) -> Val {
    vec![xa_air_term_op(tm).to_string(), xa_air_term_args(tm)]
}

pub fn xa_be_leaf_ub_insts_key(is: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        xa_be_leaf_ub_insts_key(is, al_wrap((i + 1)), n, cons(xa_be_leaf_ub_inst_key(xa_air_v_inst_at(is, i)), acc))
    }
}

pub fn xa_be_leaf_ub_blk_key(b: Val) -> Val {
    vec![
        xa_air_blk_name(b),
        xa_air_blk_params(b),
        xa_be_leaf_ub_insts_key(xa_air_blk_insts(b), 0, xa_air_v_ninsts(xa_air_blk_insts(b)), None),
        xa_be_leaf_ub_term_key(xa_air_blk_term(b)),
        xa_air_blk_attrs(b)
    ]
}

pub fn xa_be_leaf_ub_blks_key(bs: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        xa_be_leaf_ub_blks_key(bs, al_wrap((i + 1)), n, cons(xa_be_leaf_ub_blk_key(xa_air_v_blk_at(bs, i)), acc))
    }
}

/// Exact equality of two AIR functions in name, parameters, return types, function attributes, `used-eff`, caps, and
/// every block (labels, block parameters, ordered instructions with operands and attributes, terminators).
pub fn xa_be_leaf_ub_fn_equal_p(a: Val, b: Val) -> Val {
    if (xa_air_fn_name(a).to_string() == xa_air_fn_name(b).to_string()) {
        if (xa_air_fn_params(a) == xa_air_fn_params(b)) {
            if (xa_air_fn_rets(a) == xa_air_fn_rets(b)) {
                if (xa_air_fn_attrs(a) == xa_air_fn_attrs(b)) {
                    if (xa_air_fn_effects(a) == xa_air_fn_effects(b)) {
                        if (xa_air_fn_caps(a) == xa_air_fn_caps(b)) {
                            {
                                let ba = xa_air_fn_blocks(a);
                                let bb = xa_air_fn_blocks(b);
                                (
                                    (xa_air_v_nblks(ba) == xa_air_v_nblks(bb)) &&
                                    (xa_be_leaf_ub_blks_key(ba, 0, xa_air_v_nblks(ba), None) == xa_be_leaf_ub_blks_key(bb, 0, xa_air_v_nblks(bb), None))
                                )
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

/// Effect trace of a block: in-order `(op . dst)` of its allocation, memory, TC, call, division, and FP instructions.
pub fn xa_be_leaf_ub_effects(is: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let ins = xa_air_v_inst_at(is, i);
        xa_be_leaf_ub_effects(is, al_wrap((i + 1)), n, if al_truthy(&(xa_be_leaf_rw_effect_op_p(xa_be_leaf_rw_op(ins)))) {
            cons(cons(xa_be_leaf_rw_op(ins), xa_be_leaf_rw_d0(ins)), acc)
        } else {
            acc
        })
    }
}

/// Suffix non-nil destination names of effect list es with sfx (preserving destination-less stores verbatim).
pub fn xa_be_leaf_ub_eff_sfx(es: Val, sfx: Val, acc: Val) -> Val {
    if es.is_none() {
        reverse(acc)
    } else {
        xa_be_leaf_ub_eff_sfx(tail(es), sfx, cons(
            cons(
                head(head(es)),
                (if al_truthy(&(tail(head(es)))) { concat(tail(head(es)), sfx) } else { None })
            ),
            acc
        ))
    }
}

/// Seed expected effect map `bn -> effects(bn)` from fn-pre blocks.
pub fn xa_be_leaf_ub_eff_init(bs: Val, i: Val, n: Val, em: Val) -> Val {
    if (i >= n) {
        em
    } else {
        let b = xa_air_v_blk_at(bs, i);
        xa_be_leaf_ub_eff_init(bs, al_wrap((i + 1)), n, map_put(em, xa_air_blk_name(b), xa_be_leaf_ub_effects(xa_air_blk_insts(b), 0, xa_air_v_ninsts(xa_air_blk_insts(b)), None)))
    }
}

/// Duplicate origin effect trace into each R0 split copy with its suffix.
pub fn xa_be_leaf_ub_eff_r0(orig: Val, copies: Val, base: Val, em: Val) -> Val {
    if copies.is_none() {
        em
    } else {
        let c = head(copies);
        let sfx = (&c[orig.len()..c.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        xa_be_leaf_ub_eff_r0(orig, tail(copies), base, map_put(em, c, xa_be_leaf_ub_eff_sfx(base, sfx, None)))
    }
}

/// Replay chronological (oldest-first) log entries onto `(em . r8)` in O((|log| + total_split_copies) * max_blk_eff)
/// (plus constant work per entry/copy when traces are empty; each `R0` entry fans out across all split copies in that
/// entry, and the 4096-inst pre-unbox cap bounds input instructions rather than total copied trace volume): tracks exact
/// ordered effects per block across R0 splits, R8 bailouts, R10m merges, fresh R6 blocks, and 4-tuple deletions;
/// returns 'fail if any merge or deletion misses a block/effect.
pub fn xa_be_leaf_ub_eff_replay(es: Val, em: Val, r8: Val) -> Val {
    if es.is_none() {
        cons(em, r8)
    } else {
        let e = head(es);
        let tag = (if pairp(e) { nth(0, e) } else { None });
        if (al_eq(tag, sym("r0")) && pairp(nth(2, e))) {
            if (!(em.contains_key(nth(1, e)))) {
                sym("fail")
            } else {
                xa_be_leaf_ub_eff_replay(tail(es), map_del(xa_be_leaf_ub_eff_r0(nth(1, e), nth(2, e), em.get(nth(1, e)), em), nth(1, e)), r8)
            }
        } else if ((al_eq(tag, sym("r0")) && al_eq(nth(2, e), sym("bail"))) || al_eq(tag, sym("r6ok"))) {
            xa_be_leaf_ub_eff_replay(tail(es), map_put(em, nth(1, e), None), r8)
        } else if al_eq(tag, sym("r8")) {
            xa_be_leaf_ub_eff_replay(tail(es), map_put(em, nth(1, e), None), map_put(r8, nth(1, e), true))
        } else if al_eq(tag, sym("r8edge")) {
            if em.contains_key(nth(1, e)) {
                sym("fail")
            } else {
                xa_be_leaf_ub_eff_replay(tail(es), map_put(em, nth(1, e), None), map_put(r8, nth(1, e), true))
            }
        } else if al_eq(tag, sym("r10m")) {
            if ((!(em.contains_key(nth(1, e)))) || (!(em.contains_key(nth(2, e))))) {
                sym("fail")
            } else {
                xa_be_leaf_ub_eff_replay(tail(es), map_del(map_put(em, nth(1, e), xa_append_fast(em.get(nth(1, e)), em.get(nth(2, e)))), nth(2, e)), r8)
            }
        } else if al_eq(tag, sym("r5u64add")) {
            let bn = (if pairp(tail(e)) { nth(1, e) } else { None });
            if (!((xa_list_len(e) == 5) &&
                ((nth(3, e) == "l.urem") || (nth(3, e) == "l.udiv")) &&
                al_eq(nth(4, e), sym("add")) &&
                em.contains_key(bn))) {
                sym("fail")
            } else {
                xa_be_leaf_ub_eff_replay(tail(es), map_put(em, bn, xa_append_fast(em.get(bn), vec![cons(nth(3, e), nth(2, e))])), r8)
            }
        } else if al_eq(tag, sym("r5aswap")) {
            let bn = nth(1, e);
            let dn = nth(2, e);
            let sptr = nth(3, e);
            let nst = nth(4, e);
            let rep = if em.contains_key(bn) {
                xa_be_leaf_ub_eff_r5a(em.get(bn), cons("call.rt", dn), cons(cons("l.alloca", sptr), xa_be_leaf_ub_eff_nst(nst, None)), None)
            } else {
                None
            };
            if rep.is_none() {
                sym("fail")
            } else {
                xa_be_leaf_ub_eff_replay(tail(es), map_put(em, bn, rep), r8)
            }
        } else if al_eq(tag, sym("r5aloop")) {
            let bn = nth(1, e);
            let idn = nth(2, e);
            let dn = nth(3, e);
            let sptr = nth(4, e);
            let ih = nth(5, e);
            let ib = nth(6, e);
            let sp = if (em.contains_key(bn) && (!em.contains_key(idn))) {
                xa_be_leaf_ub_eff_split(em.get(bn), dn, None)
            } else {
                None
            };
            if sp.is_none() {
                sym("fail")
            } else {
                let em1 = map_put(map_put(map_put(map_put(em, bn, xa_append_fast(head(sp), vec![cons("l.alloca", sptr)])), ih, None), ib, vec![cons("l.storex", None)]), idn, tail(tail(sp)));
                xa_be_leaf_ub_eff_replay(tail(es), em1, r8)
            }
        } else if al_eq(tag, sym("r5fadd")) {
            let bn = nth(1, e);
            let dn = nth(2, e);
            let op = nth(3, e);
            let pos = nth(4, e);
            if (!(em.contains_key(bn) && (op == "l.bitcast") && numberp(pos) && (pos >= 0))) {
                sym("fail")
            } else {
                xa_be_leaf_ub_eff_replay(tail(es), map_put(em, bn, xa_be_leaf_ub_eff_ins_at(em.get(bn), pos, cons(op, dn), None)), r8)
            }
        } else if al_eq(tag, sym("r17")) {
            let bn = nth(1, e);
            let jn = nth(2, e);
            let dn = nth(3, e);
            let peffs = nth(4, e);
            let beffs = nth(5, e);
            let bail = nth(6, e);
            let sp = if (em.contains_key(bn) && (!em.contains_key(jn))) {
                xa_be_leaf_ub_eff_split(em.get(bn), dn, None)
            } else {
                None
            };
            if sp.is_none() {
                sym("fail")
            } else {
                let em1 = map_put(map_put(em, bn, xa_append_fast(head(sp), peffs)), jn, tail(tail(sp)));
                let em2 = xa_be_leaf_ub_eff_put_all(beffs, em1);
                let r81 = (if al_truthy(&(bail)) { map_put(r8, bail, true) } else { r8 });
                xa_be_leaf_ub_eff_replay(tail(es), em2, r81)
            }
        } else if al_eq(tag, sym("r9g")) {
            let dbn = nth(1, e);
            let okn = nth(2, e);
            let bln = nth(3, e);
            let dn = nth(4, e);
            let sp = if (em.contains_key(dbn) && (!em.contains_key(okn)) && (!em.contains_key(bln))) {
                if al_eq(dn, sym("after-pure")) {
                    cons(None, em.get(dbn))
                } else {
                    xa_be_leaf_ub_eff_split(em.get(dbn), dn, None)
                }
            } else {
                None
            };
            if sp.is_none() {
                sym("fail")
            } else {
                xa_be_leaf_ub_eff_replay(tail(es), map_put(map_put(map_put(em, dbn, head(sp)), okn, tail(sp)), bln, None), map_put(r8, bln, true))
            }
        } else if (pairp(e) && (xa_list_len(e) == 4) && al_truthy(&(xa_be_leaf_rw_effect_op_p(nth(3, e))))) {
            let bn = nth(1, e);
            let it = cons(nth(3, e), nth(2, e));
            if ((!em.contains_key(bn)) || (!(al_truthy(&(member(it, em.get(bn))))))) {
                sym("fail")
            } else {
                xa_be_leaf_ub_eff_replay(tail(es), map_put(em, bn, xa_be_leaf_rw_list_rm(em.get(bn), it)), r8)
            }
        } else {
            xa_be_leaf_ub_eff_replay(tail(es), em, r8)
        }
    }
}

/// Complete, ordered effect accounting (Section 3.4 (b)), checked independently of the appliers: replays the log
/// chronologically over `fn-pre`'s per-block effect traces (handling R0 splits, R8 bailouts, R10m merges, and every
/// logged footprint deletion) and requires every surviving clone block to match its exact ordered effect list.
pub fn xa_be_leaf_ub_effects_ok_p(fn_pre: Val, lfn: Val, log: Val) -> Val {
    let pb = xa_air_fn_blocks(fn_pre);
    let em0 = xa_be_leaf_ub_eff_init(pb, 0, xa_air_v_nblks(pb), HashMap::new());
    let rep = xa_be_leaf_ub_eff_replay(reverse(log), em0, HashMap::new());
    let lb = xa_air_fn_blocks(lfn);
    if al_eq(rep, sym("fail")) {
        None
    } else {
        xa_be_leaf_ub_effects_chk(head(rep), tail(rep), lb, 0, xa_air_v_nblks(lb))
    }
}

pub fn xa_be_leaf_ub_blk_index(bs: Val, i: Val, m: Val) -> Val {
    if (i >= xa_air_v_nblks(bs)) {
        m
    } else {
        xa_be_leaf_ub_blk_index(bs, al_wrap((i + 1)), map_put(m, xa_air_blk_name(xa_air_v_blk_at(bs, i)), xa_air_v_blk_at(bs, i)))
    }
}

pub fn xa_be_leaf_ub_effects_chk(em: Val, r8: Val, lb: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let b = xa_air_v_blk_at(lb, i);
        let bn = xa_air_blk_name(b);
        let le = xa_be_leaf_ub_effects(xa_air_blk_insts(b), 0, xa_air_v_ninsts(xa_air_blk_insts(b)), None);
        if em.contains_key(bn) {
            if (em.get(bn) == le) {
                if al_truthy(&((if (!r8.contains_key(bn)) { true } else { xa_be_leaf_rw_bail_term_p(xa_air_blk_term(b)) }))) {
                    xa_be_leaf_ub_effects_chk(em, r8, lb, al_wrap((i + 1)), n)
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

/// Split effect list `es` at the first `(op . dn)` entry: returns `(pre . post)` or nil.
pub fn xa_be_leaf_ub_eff_split(es: Val, dn: Val, pre: Val) -> Val {
    if es.is_none() {
        None
    } else if (tail(head(es)) == dn) {
        cons(reverse(pre), es)
    } else {
        xa_be_leaf_ub_eff_split(tail(es), dn, cons(head(es), pre))
    }
}

pub fn xa_be_leaf_ub_eff_nst(k: Val, acc: Val) -> Val {
    if (k <= 0) {
        acc
    } else {
        xa_be_leaf_ub_eff_nst(al_wrap((k - 1)), cons(cons("l.store", None), acc))
    }
}

pub fn xa_be_leaf_ub_eff_r5a(es: Val, old: Val, news: Val, pre: Val) -> Val {
    if es.is_none() {
        None
    } else if (head(es) == old) {
        xa_rev_prepend(pre, xa_append_fast(news, tail(es)))
    } else {
        xa_be_leaf_ub_eff_r5a(tail(es), old, news, cons(head(es), pre))
    }
}

pub fn xa_be_leaf_ub_eff_put_all(ps: Val, em: Val) -> Val {
    if ps.is_none() {
        em
    } else {
        xa_be_leaf_ub_eff_put_all(tail(ps), map_put(em, head(head(ps)), tail(head(ps))))
    }
}

/// Insert one effect record `item` at index `k` of block effect list `es` (for `R5fadd` bitcast replay).
pub fn xa_be_leaf_ub_eff_ins_at(es: Val, k: Val, item: Val, pre: Val) -> Val {
    if ((k <= 0) || es.is_none()) {
        xa_rev_prepend(pre, cons(item, es))
    } else {
        xa_be_leaf_ub_eff_ins_at(tail(es), al_wrap((k - 1)), item, cons(head(es), pre))
    }
}

/// Single O(|log|) pass building `(mm rm r0s r8m)` maps for O(N + |log|) exit accounting.
pub fn xa_be_leaf_ub_exit_maps(es: Val, mm: Val, rm: Val, r0s: Val, r8m: Val) -> Val {
    if es.is_none() {
        vec![mm, rm, r0s, r8m]
    } else {
        let e = head(es);
        let tag = (if pairp(e) { nth(0, e) } else { None });
        if al_eq(tag, sym("r10m")) {
            xa_be_leaf_ub_exit_maps(tail(es), (if mm.contains_key(nth(2, e)) { mm } else { map_put(mm, nth(2, e), nth(1, e)) }), rm, r0s, r8m)
        } else if al_eq(tag, sym("r9g")) {
            xa_be_leaf_ub_exit_maps(tail(es), (if mm.contains_key(nth(1, e)) { mm } else { map_put(mm, nth(1, e), nth(2, e)) }), rm, r0s, map_put(r8m, nth(3, e), true))
        } else if al_eq(tag, sym("r5aloop")) {
            xa_be_leaf_ub_exit_maps(tail(es), (if mm.contains_key(nth(1, e)) { mm } else { map_put(mm, nth(1, e), nth(2, e)) }), rm, r0s, r8m)
        } else if al_eq(tag, sym("r17")) {
            xa_be_leaf_ub_exit_maps(tail(es), (if mm.contains_key(nth(1, e)) { mm } else { map_put(mm, nth(1, e), nth(2, e)) }), rm, r0s, (if al_truthy(&(nth(6, e))) { map_put(r8m, nth(6, e), true) } else { r8m }))
        } else if al_eq(tag, sym("prune")) {
            xa_be_leaf_ub_exit_maps(tail(es), mm, map_put(rm, nth(1, e), true), r0s, r8m)
        } else if (al_eq(tag, sym("r0")) && pairp(nth(2, e))) {
            xa_be_leaf_ub_exit_maps(tail(es), mm, map_put(rm, nth(1, e), true), map_put(r0s, nth(1, e), true), r8m)
        } else if (al_eq(tag, sym("r8")) || al_eq(tag, sym("r8edge"))) {
            xa_be_leaf_ub_exit_maps(tail(es), mm, rm, r0s, map_put(r8m, nth(1, e), true))
        } else {
            xa_be_leaf_ub_exit_maps(tail(es), mm, rm, r0s, r8m)
        }
    }
}

/// Follow R10m owner chain with path-compression memoization (`(owner . memo1)`), bounded at 1024 hops.
pub fn xa_be_leaf_ub_owner_memo(mm: Val, memo: Val, bn: Val) -> Val {
    if memo.contains_key(bn) {
        cons(memo.get(bn), memo)
    } else {
        xa_be_leaf_ub_owner_walk(mm, memo, bn, None, 1024)
    }
}

pub fn xa_be_leaf_ub_owner_walk(mm: Val, memo: Val, cur: Val, trail: Val, fuel: Val) -> Val {
    if memo.contains_key(cur) {
        cons(memo.get(cur), xa_be_leaf_ub_memo_fill(memo, trail, memo.get(cur)))
    } else if (fuel <= 0) {
        cons(cur, memo)
    } else if (!mm.contains_key(cur)) {
        cons(cur, xa_be_leaf_ub_memo_fill(memo, cons(cur, trail), cur))
    } else {
        xa_be_leaf_ub_owner_walk(mm, memo, mm.get(cur), cons(cur, trail), al_wrap((fuel - 1)))
    }
}

pub fn xa_be_leaf_ub_memo_fill(memo: Val, trail: Val, root: Val) -> Val {
    if trail.is_none() {
        memo
    } else {
        xa_be_leaf_ub_memo_fill(map_put(memo, head(trail), root), tail(trail), root)
    }
}

/// Exit accounting (Section 3.4 (b)), O(N + |log|): every `ret` / `trap` exit block of fn-pre appears in the clone
/// in the same (or R10m-merged owning) block (`ret` stays `ret` or becomes R6 `br`; `trap` becomes R8
/// `(trap "leaf_bail")`), or the log proves its block removed; non-exit blocks skip owner walks.
pub fn xa_be_leaf_ub_exits_ok_p(fn_pre: Val, lfn: Val, log: Val) -> Val {
    let ems = xa_be_leaf_ub_exit_maps(reverse(log), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new());
    xa_be_leaf_ub_exits_blks(xa_air_fn_blocks(fn_pre), 0, xa_be_leaf_ub_blk_index(xa_air_fn_blocks(lfn), 0, HashMap::new()), nth(0, ems), nth(1, ems), nth(2, ems), nth(3, ems), HashMap::new())
}

pub fn xa_be_leaf_ub_exits_blks(bs: Val, i: Val, lm: Val, mm: Val, rm: Val, r0s: Val, r8m: Val, memo: Val) -> Val {
    if (i >= xa_air_v_nblks(bs)) {
        true
    } else {
        let b = xa_air_v_blk_at(bs, i);
        let op = xa_air_term_op(xa_air_blk_term(b)).to_string();
        if (!((op == "ret") || (op == "trap"))) {
            xa_be_leaf_ub_exits_blks(bs, al_wrap((i + 1)), lm, mm, rm, r0s, r8m, memo)
        } else {
            let bn = xa_air_blk_name(b);
            let om = xa_be_leaf_ub_owner_memo(mm, memo, bn);
            let ow = head(om);
            let memo1 = tail(om);
            let c = (if lm.contains_key(ow) { lm.get(ow) } else { None });
            let cop = (if al_truthy(&(c)) { xa_air_term_op(xa_air_blk_term(c)).to_string() } else { "" });
            if al_truthy(&((if c.is_none() { (rm.contains_key(bn) || (rm.contains_key(ow) || r0s.contains_key(bn))) } else { (if (op == "ret") { if (cop == "ret") {
                    true
                } else {
                    if (cop == "br") {
                        true
                    } else {
                        if al_truthy(&(xa_be_leaf_rw_bail_term_p(xa_air_blk_term(c)))) {
                            r8m.contains_key(ow)
                        } else {
                            None
                        }
                    }
                } } else { if al_truthy(&(xa_be_leaf_rw_bail_term_p(xa_air_blk_term(c)))) {
                    (if r8m.contains_key(ow) { true } else { xa_be_leaf_rw_bail_term_p(xa_air_blk_term(b)) })
                } else {
                    None
                } }) }))) {
                xa_be_leaf_ub_exits_blks(bs, al_wrap((i + 1)), lm, mm, rm, r0s, r8m, memo1)
            } else {
                None
            }
        }
    }
}

/// Replay script steps from ref, returning the final ref or 'fail at the first step that fails to re-prove or
/// transitively prunes an `R8ncro`-excluded `div0`/scalar-FFI block tracked in `(get ref "r8ncro-excl")`.
pub fn xa_be_leaf_ub_replay(ref_: Val, steps: Val) -> Val {
    if al_truthy(&(xa_be_leaf_rw_excl_missing_p(ref_, ref_.get("r8ncro-excl")))) {
        sym("fail")
    } else if steps.is_none() {
        ref_
    } else {
        let r = xa_be_leaf_ub_step(ref_, head(steps));
        if al_eq(r, sym("fail")) {
            sym("fail")
        } else {
            xa_be_leaf_ub_replay(r, tail(steps))
        }
    }
}

/// Build packed module static-data descriptor `#(leaf-mod-data v-data-map bigs-map ro-map ro-vdm f64s-map)` once per module.
pub fn xa_be_leaf_mod_data_pack(mod_data: Val) -> Val {
    let vr = if mod_data.is_none() {
        cons(HashMap::new(), None)
    } else {
        xa_air_v_build_data_map_opts(mod_data, HashMap::new(), None, None)
    };
    let ro0 = xa_be_leaf_mod_ro(mod_data, HashMap::new());
    let rv0 = if head(vr).contains_key("__leaf_crc32c_t0") {
        HashMap::new()
    } else {
        map_put(HashMap::new(), "__leaf_crc32c_t0", "i32-vec")
    };
    let rvdm = xa_be_leaf_md_ro_vdm_ks(head(vr), map_keys(ro0), rv0);
    if (!tail(vr).is_none()) {
        None
    } else {
        vec![
            sym("leaf-mod-data"),
            head(vr),
            xa_be_leaf_mod_bigs(mod_data, HashMap::new()),
            ro0,
            rvdm,
            xa_be_leaf_mod_f64s(mod_data, HashMap::new())
        ]
    }
}

/// Collect static module `f64` constants (`label -> f64`) for compile-time `f64-vec` fill & `R5f` unboxing.
pub fn xa_be_leaf_mod_f64s(ds: Val, m: Val) -> Val {
    if ds.is_none() {
        m
    } else {
        let d = head(ds);
        let lbl = (nth(0, d)).to_string();
        let kind = (nth(1, d)).to_string();
        let pl = (if (pairp(tail(d)) && pairp(tail(tail(d)))) { nth(2, d) } else { None });
        xa_be_leaf_mod_f64s(tail(ds), (if ((kind == "f64") && f64p(pl)) { map_put(m, lbl, pl) } else { m }))
    }
}

pub fn xa_be_leaf_mod_bigs(ds: Val, m: Val) -> Val {
    if ds.is_none() {
        m
    } else {
        let d = head(ds);
        let lbl = (nth(0, d)).to_string();
        let kind = (nth(1, d)).to_string();
        let pl = (if (pairp(tail(d)) && pairp(tail(tail(d)))) { nth(2, d) } else { None });
        xa_be_leaf_mod_bigs(tail(ds), if ((kind == "bigint") && numberp(pl) && (!f64p(pl)) && (!al_truthy(&(xa_be_leaf_iv_fix_p(pl))))) {
            map_put(m, lbl, pl)
        } else {
            m
        })
    }
}

/// Collect read-only LUT entries (`string`/`bytes` <= 16384 B; all-fixnum `vec`, `u8-vec`/`i32-vec`/`i64-vec` <= 1024 elems).
/// Skips internal data (`rt_*`, `xbx_*`, `m4b_*`, `__leaf_*`) and checks `vec-len <= 1024` BEFORE list conversion (O(1)).
pub fn xa_be_leaf_mod_ro(ds: Val, m: Val) -> Val {
    if ds.is_none() {
        m
    } else {
        let d = head(ds);
        let kind = (nth(1, d)).to_string();
        let s_p = ((kind == "string") || (kind == "bytes"));
        let v_p = (
            (!al_truthy(&(s_p))) &&
            ((kind == "vec") || ((kind == "u8-vec") || ((kind == "i32-vec") || (kind == "i64-vec"))))
        );
        if (!(al_truthy(&(s_p)) || al_truthy(&(v_p)))) {
            xa_be_leaf_mod_ro(tail(ds), m)
        } else {
            let lbl = (nth(0, d)).to_string();
            let pl = (if (pairp(tail(d)) && pairp(tail(tail(d)))) { nth(2, d) } else { None });
            let ent = (if (al_truthy(&(xa_be_leaf_md_prefix_p(lbl, "rt_"))) ||
                al_truthy(&(xa_be_leaf_md_prefix_p(lbl, "xbx_"))) ||
                al_truthy(&(xa_be_leaf_md_prefix_p(lbl, "m4b_"))) ||
                al_truthy(&(xa_be_leaf_md_prefix_p(lbl, "__leaf_")))) { None } else { (if (al_truthy(&(s_p)) && stringp(pl) && (pl.len() >= 1) && (pl.len() <= 16384)) { vec![sym("str"), pl.len(), pl] } else { (if (al_truthy(&(v_p)) && ((vecp(pl) && (pl.len() >= 1) && (pl.len() <= 1024)) || pairp(pl))) { {
                let xs = xa_be_x64_vec_to_list(pl);
                let n = xa_list_len(xs);
                let k = (if (kind == "vec") { sym("vec") } else { (if (kind == "u8-vec") { sym("u8v") } else { (if (kind == "i32-vec") { sym("i32v") } else { sym("i64v") }) }) });
                if ((n >= 1) && (n <= 1024)) {
                    xa_be_leaf_mod_ro_chk(xs, k, n, None, None)
                } else {
                    None
                }
            } } else { None }) }) });
            xa_be_leaf_mod_ro(tail(ds), (if al_truthy(&(ent)) { map_put(m, lbl, ent) } else { m }))
        }
    }
}

pub fn xa_be_leaf_mod_ro_chk(xs: Val, k: Val, n: Val, mn: Val, mx: Val) -> Val {
    let r = xa_be_leaf_mod_ro_loop(xs, k, mn, mx, None);
    if r.is_none() {
        None
    } else if al_eq(k, sym("vec")) {
        vec![sym("vec"), n, nth(0, r), nth(1, r), nth(2, r)]
    } else {
        vec![k, n, nth(2, r)]
    }
}

pub fn xa_be_leaf_mod_ro_loop(xs: Val, k: Val, mn: Val, mx: Val, acc: Val) -> Val {
    if xs.is_none() {
        vec![mn, mx, reverse(acc)]
    } else {
        let e = head(xs);
        if (numberp(e) &&
            (!f64p(e)) &&
            al_truthy(&((if al_eq(k, sym("vec")) { xa_be_leaf_iv_fix_p(e) } else { (if al_eq(k, sym("u8v")) { ((e >= 0) && (e <= 255)) } else { (if al_eq(k, sym("i32v")) { ((e >= -2147483648) && (e <= 2147483647)) } else { ((e >= -9223372036854775808) && (e <= 9223372036854775807)) }) }) })))) {
            xa_be_leaf_mod_ro_loop(tail(xs), k, (if (mn.is_none() || (e < mn)) { e } else { mn }), (if (mx.is_none() || (e > mx)) { e } else { mx }), cons(e, acc))
        } else {
            None
        }
    }
}

pub fn xa_be_leaf_md_vdm(md: Val) -> Val {
    if (vecp(md) && (md.len() >= 3) && al_eq(md[0], sym("leaf-mod-data"))) {
        md[1]
    } else {
        HashMap::new()
    }
}

pub fn xa_be_leaf_md_bigs(md: Val) -> Val {
    if (vecp(md) && (md.len() >= 3) && al_eq(md[0], sym("leaf-mod-data"))) {
        md[2]
    } else {
        HashMap::new()
    }
}

pub fn xa_be_leaf_md_ro(md: Val) -> Val {
    if (vecp(md) && (md.len() >= 4) && al_eq(md[0], sym("leaf-mod-data"))) {
        md[3]
    } else {
        HashMap::new()
    }
}

/// Return verified read-only data-type map for `mdata` (empty when `mdata` is nil).
pub fn xa_be_leaf_md_ro_vdm(mdata: Val) -> Val {
    if (vecp(mdata) && (mdata.len() >= 5) && al_eq(mdata[0], sym("leaf-mod-data"))) {
        mdata[4]
    } else {
        HashMap::new()
    }
}

pub fn xa_be_leaf_md_ro_vdm_ks(vdm: Val, ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        xa_be_leaf_md_ro_vdm_ks(vdm, tail(ks), (if vdm.contains_key(head(ks)) { map_put(acc, head(ks), vdm.get(head(ks))) } else { acc }))
    }
}

/// Collect distinct `imm-data` label names referenced in AIR function `f` that exist in `mdata`'s read-only map.
pub fn xa_be_leaf_fn_ro_lbls(f: Val, mdata: Val) -> Val {
    let ro = xa_be_leaf_md_ro(mdata);
    let crc_ok = xa_be_leaf_md_ro_vdm(mdata).contains_key("__leaf_crc32c_t0");
    let ro_p = (mapp(ro) && (ro.len() > 0));
    if ((!al_truthy(&(ro_p))) &&
        ((!al_truthy(&(crc_ok))) || (!(al_truthy(&(xa_be_leaf_fn_has_op_p(f, vec!["l.loadx"]))))))) {
        None
    } else {
        map_keys(xa_be_leaf_fn_ro_blks(xa_air_fn_blocks(f), 0, 0, ro, crc_ok, HashMap::new()))
    }
}

pub fn xa_be_leaf_fn_ro_blks(bs: Val, i: Val, k: Val, ro: Val, crc_ok: Val, acc: Val) -> Val {
    if (i >= xa_air_v_nblks(bs)) {
        acc
    } else {
        let is = xa_air_blk_insts(xa_air_v_blk_at(bs, i));
        if (k >= xa_air_v_ninsts(is)) {
            xa_be_leaf_fn_ro_blks(bs, al_wrap((i + 1)), 0, ro, crc_ok, acc)
        } else {
            let ins = xa_air_v_inst_at(is, k);
            let a0 = (if (xa_be_leaf_rw_op(ins) == "h.const") { xa_be_leaf_rw_arg(ins, 0) } else { None });
            let nm = (if (pairp(a0) && al_eq(head(a0), sym("imm-data"))) { (nth(1, a0)).to_string() } else { None });
            xa_be_leaf_fn_ro_blks(bs, i, al_wrap((k + 1)), ro, crc_ok, if (al_truthy(&(nm)) &&
                    (ro.contains_key(nm) || (al_truthy(&(crc_ok)) && (nm == "__leaf_crc32c_t0")))) {
                map_put(acc, nm, true)
            } else {
                acc
            })
        }
    }
}

/// Canonical static `.rodata` symbol, clone `data-map` enrichment, and allowed label set.
pub fn xa_be_leaf_ro_add_dm(dm: Val, lbls: Val, ro: Val) -> Val {
    if lbls.is_none() {
        dm
    } else {
        let l = head(lbls);
        let re = (if ro.contains_key(l) { ro.get(l) } else { vec![sym("i32v"), 256, None] });
        xa_be_leaf_ro_add_dm(map_put(dm, l, vec!["leaf-ro", concat("xa_lf_ro_", l), re]), tail(lbls), ro)
    }
}

pub fn xa_be_leaf_ro_sym_set(lbls: Val, acc: Val) -> Val {
    if lbls.is_none() {
        acc
    } else {
        xa_be_leaf_ro_sym_set(tail(lbls), map_put(acc, concat("xa_lf_ro_", head(lbls)), true))
    }
}

/// Scan `exp-ir` for referenced `xa_lf_ro_*` symbols and emit each referenced immutable `.rodata` table once.
pub fn xa_be_leaf_cmod_add_ro(exp_ir: Val, mdata: Val, cm: Val, isa: Val) -> Val {
    if exp_ir.is_none() {
        cm
    } else {
        let used = xa_be_leaf_scan_ro_ir(exp_ir, isa, HashMap::new());
        if (used.len() == 0) {
            cm
        } else {
            xa_be_leaf_cmod_emit_ro_ks(map_keys(used), xa_be_leaf_md_ro(mdata), cm)
        }
    }
}

pub fn xa_be_leaf_scan_ro_ir(xs: Val, isa: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        let ins = head(xs);
        let lbl = if (pairp(ins) &&
                stringp(nth(2, ins)) &&
                (((isa == "x86-64") && (head(ins) == 15)) ||
                    ((!(isa == "x86-64")) &&
                        (al_eq(head(ins), sym("adr-lbl-add")) || al_eq(head(ins), sym("adr-lbl")))))) {
            nth(2, ins)
        } else {
            None
        };
        xa_be_leaf_scan_ro_ir(tail(xs), isa, if (al_truthy(&(lbl)) && al_truthy(&(xa_be_leaf_md_prefix_p(lbl, "xa_lf_ro_")))) {
            map_put(acc, (&lbl[9..lbl.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), true)
        } else {
            acc
        })
    }
}

pub fn xa_be_leaf_cmod_emit_ro_ks(ks: Val, ro: Val, cm: Val) -> Val {
    if ks.is_none() {
        cm
    } else {
        let l = head(ks);
        let re = (if (l == "__leaf_crc32c_t0") { xa_be_leaf_crc32c_loop(0, 0, 8, None) } else { (if (mapp(ro) && ro.contains_key(l)) { ro.get(l) } else { None }) });
        if re.is_none() {
            xa_be_leaf_cmod_emit_ro_ks(tail(ks), ro, cm)
        } else {
            let k = head(re);
            let n = nth(1, re);
            let dlbl = concat("xa_lf_ro_", l);
            let md = (if al_eq(k, sym("str")) { vec![16, 1, 17] } else { (if al_eq(k, sym("vec")) { vec![104, 8, 16] } else { (if al_eq(k, sym("u8v")) { vec![248, 1, 16] } else { (if al_eq(k, sym("i32v")) { vec![184, 4, 16] } else { vec![136, 8, 16] }) }) }) });
            let al = xa_be_x64_align_up((nth(2, md) + (n * nth(1, md))), 8);
            let cm1 = {
                let __th_1 = cm;
                let __th_2 = xa_cmod_emit_data(vec![50], __th_1);
                let __th_3 = xa_cmod_emit_data(vec![0, dlbl], __th_2);
                let __th_4 = xa_cmod_emit_data(vec![46, (nth(0, md) + (al * 256))], __th_3);
                xa_cmod_emit_data(vec![46, n], __th_4)
            };
            let cm2 = (if al_eq(k, sym("str")) { xa_cmod_emit_data(
                vec![49, al_wrap((al - al_wrap((16 + n))))],
                xa_cmod_emit_data(vec![48, nth(2, re)], cm1)
            ) } else { (if al_eq(k, sym("vec")) { xa_be_leaf_emit_fix_words(nth(4, re), cm1) } else { (if al_eq(k, sym("u8v")) { xa_be_x64_emit_byte_list_data(nth(2, re), cm1) } else { (if al_eq(k, sym("i32v")) { xa_be_x64_emit_i32_list_data(nth(2, re), cm1) } else { xa_be_x64_emit_i64_list_data(nth(2, re), cm1) }) }) }) });
            xa_be_leaf_cmod_emit_ro_ks(tail(ks), ro, cm2)
        }
    }
}

pub fn xa_be_leaf_emit_fix_words(xs: Val, cm: Val) -> Val {
    if xs.is_none() {
        cm
    } else {
        xa_be_leaf_emit_fix_words(tail(xs), xa_cmod_emit_data(vec![46, (head(xs) * 8)], cm))
    }
}

/// Extract packed module data from leaf index `idx` (under symbol key `'xa-leaf-mod-data`), or nil.
pub fn xa_be_leaf_idx_mod_data(idx: Val) -> Val {
    if (mapp(idx) && idx.contains_key(sym("xa-leaf-mod-data"))) {
        idx.get(sym("xa-leaf-mod-data"))
    } else {
        None
    }
}

/// Translation validator with optional packed module data `mdata`, returning final replay state `ref` or nil.
pub fn xa_be_leaf_ub_verify_fn_ref_data(fn_pre: Val, lfn_unpriv: Val, cps: Val, cret: Val, script: Val, mdata: Val) -> Val {
    xa_be_leaf_ub_verify_fn_ref_from(fn_pre, lfn_unpriv, cps, cret, script, mdata, None)
}

/// The same, with pre `(k . ref-k)` (or nil) the replay of script's first k steps from fn-pre, computed once and shared by
/// two scripts with that common prefix (replay is a pure function of the steps, so replaying the rest from ref-k is
/// the replay of the whole script).
pub fn xa_be_leaf_ub_verify_fn_ref_from(fn_pre: Val, lfn_unpriv: Val, cps: Val, cret: Val, script: Val, mdata: Val, pre: Val) -> Val {
    let ref_ = (if (!(al_truthy(&(xa_be_leaf_ub_pre_size_ok_p(fn_pre))) &&
        al_truthy(&(xa_be_leaf_ub_size_ok_p(lfn_unpriv))))) { sym("fail") } else { (if pairp(pre) { if al_eq(tail(pre), sym("fail")) {
        sym("fail")
    } else {
        xa_be_leaf_ub_replay(tail(pre), xa_be_leaf_ub_drop(script, head(pre)))
    } } else { xa_be_leaf_ub_replay(xa_be_leaf_rw_of_fn_ex(
        fn_pre,
        cps,
        cret,
        vec![
            sym("bigs-ro"),
            xa_be_leaf_md_bigs(mdata),
            xa_be_leaf_md_ro(mdata),
            xa_be_leaf_md_ro_vdm(mdata).contains_key("__leaf_crc32c_t0"),
            (if (vecp(mdata) && (mdata.len() >= 6)) { mdata[5] } else { HashMap::new() })
        ]
    ), script) }) });
    if ((!(al_eq(ref_, sym("fail")))) &&
        (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(lfn_unpriv), "no-tc"))))) &&
        (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(lfn_unpriv), "noguard"))))) &&
        al_truthy(&(xa_be_leaf_ub_final_ok_p(ref_))) &&
        al_truthy(&({
            let rf = xa_be_leaf_ub_mk_unpriv(ref_);
            let de = {
                let e = xa_air_fn_effects(fn_pre);
                if e.is_none() {
                    0
                } else {
                    e
                }
            };
            let allow = (de | (if al_truthy(&(xa_be_leaf_ub_has_bail_p(ref_, ref_.get("order")))) { 288 } else { 0 }));
            let ue = xa_air_fn_effects(rf);
            if ((ue & allow) == ue) {
                if al_truthy(&(xa_be_leaf_ub_fn_equal_p(rf, lfn_unpriv))) {
                    if al_truthy(&(xa_be_leaf_ub_effects_ok_p(fn_pre, lfn_unpriv, ref_.get("log")))) {
                        xa_be_leaf_ub_exits_ok_p(fn_pre, lfn_unpriv, ref_.get("log"))
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        }))) {
        ref_
    } else {
        None
    }
}

/// Per-division witness table of clone f in AIR order (blocks, then instructions): one record `(name kind . val)` per AIR
/// division keyed by its SSA destination name (the identity the selector tags its MIR division with in a clone context),
/// with the validator's re-derived R9 witness `('w1 . u)` / `('w2 . sar-p)` from replay map nz, or `('none . nil)` for a
/// division without one (Section 3.4: the validator passes the MIR verifier, per division, the witness kind and the
/// expected copy-chain shape).
pub fn xa_be_leaf_ub_wits(f: Val, nz: Val) -> Val {
    xa_be_leaf_ub_wits_b(xa_air_fn_blocks(f), 0, (if nz.is_none() { HashMap::new() } else { nz }), None)
}

pub fn xa_be_leaf_ub_wits_b(bs: Val, i: Val, nz: Val, acc: Val) -> Val {
    if (i >= xa_air_v_nblks(bs)) {
        reverse(acc)
    } else {
        xa_be_leaf_ub_wits_b(bs, al_wrap((i + 1)), nz, xa_be_leaf_ub_wits_is(xa_air_blk_insts(xa_air_v_blk_at(bs, i)), 0, nz, acc))
    }
}

pub fn xa_be_leaf_ub_wits_is(is: Val, k: Val, nz: Val, acc: Val) -> Val {
    if (k >= xa_air_v_ninsts(is)) {
        acc
    } else {
        let ins = xa_air_v_inst_at(is, k);
        let d = xa_be_leaf_rw_d0(ins);
        xa_be_leaf_ub_wits_is(is, al_wrap((k + 1)), nz, if al_truthy(&({
                let o = xa_be_leaf_rw_op(ins);
                ((o == "l.sdiv") || ((o == "l.srem") || ((o == "l.udiv") || (o == "l.urem"))))
            })) {
            cons(
                cons(
                    d,
                    if (al_truthy(&(d)) && nz.contains_key(d) && pairp(nz.get(d))) {
                        nz.get(d)
                    } else {
                        cons(sym("none"), None)
                    }
                ),
                acc
            )
        } else {
            acc
        })
    }
}

/// Verify an AIR function unprivileged through `xa-air-v-verify-fn-opts2` with data-map `dm` and `allow-leaf-bail-p`.
pub fn xa_be_leaf_ub_verify_air_dm_p(f: Val, dm: Val, allow_leaf_bail_p: Val) -> Val {
    head(xa_air_v_verify_fn_opts2(
        f,
        None,
        map_put(HashMap::new(), xa_air_fn_name(f), f),
        (if mapp(dm) { dm } else { HashMap::new() }),
        None,
        allow_leaf_bail_p
    ))
}

/// Verify an AIR function unprivileged against empty data-map (soundness backstop guaranteeing zero `imm-data` survives
/// in `lfn-unpriv`; cold/dead static data in `fn-pre` pruned by R1/R8 or deleted by R10 is permitted before search).
pub fn xa_be_leaf_ub_verify_air_p(f: Val, allow_leaf_bail_p: Val) -> Val {
    xa_be_leaf_ub_verify_air_dm_p(f, HashMap::new(), allow_leaf_bail_p)
}

/// Pre-unbox admission caps (paired with O(1) incremental def/use/pred index lookups, O(V + E) worklist touched
/// propagation after NON_PRE seed classification, indexed W2 witness lookup, and a `1024 + 12 * (blks + insts)`
/// applier-attempt cap; the cap bounds attempts, not per-attempt work such as R1/R8 CFG pruning) and tight post-unbox
/// emitted-clone caps (Section 6.3, enforced on `lfn-unpriv` after dead cold-block pruning, DCE, and R10m merging).
pub fn xa_be_leaf_ub_pre_max_blks() -> Val {
    768
}

pub fn xa_be_leaf_ub_pre_max_insts() -> Val {
    4096
}

pub fn xa_be_leaf_ub_max_blks() -> Val {
    384
}

pub fn xa_be_leaf_ub_max_insts() -> Val {
    3072
}

pub fn xa_be_leaf_ub_ninsts(bs: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_be_leaf_ub_ninsts(bs, al_wrap((i + 1)), n, al_wrap((acc + xa_air_v_ninsts(xa_air_blk_insts(xa_air_v_blk_at(bs, i))))))
    }
}

pub fn xa_be_leaf_ub_pre_size_ok_p(f: Val) -> Val {
    let bs = xa_air_fn_blocks(f);
    let nb = xa_air_v_nblks(bs);
    (
        (nb <= xa_be_leaf_ub_pre_max_blks()) &&
        (xa_be_leaf_ub_ninsts(bs, 0, nb, 0) <= xa_be_leaf_ub_pre_max_insts())
    )
}

pub fn xa_be_leaf_ub_size_ok_p(f: Val) -> Val {
    let bs = xa_air_fn_blocks(f);
    let nb = xa_air_v_nblks(bs);
    (
        (nb <= xa_be_leaf_ub_max_blks()) &&
        (xa_be_leaf_ub_ninsts(bs, 0, nb, 0) <= xa_be_leaf_ub_max_insts())
    )
}

/// True when every C parameter type and the C return type are in the unified leaf signature gate (Section 3.1).
pub fn xa_be_leaf_ub_sig_p(cps: Val, cret: Val) -> Val {
    if ((cret == "i64") ||
            (cret == "int") ||
            (cret == "u64") ||
            (cret == "i32") ||
            (cret == "u32") ||
            (cret == "bool") ||
            (cret == "void") ||
            (cret == "f64")) {
        xa_be_leaf_ub_cps_ok_p(cps)
    } else {
        None
    }
}

pub fn xa_be_leaf_ub_cps_ok_p(cps: Val) -> Val {
    if cps.is_none() {
        true
    } else if al_truthy(&({
        let ty = xa_be_x64_param_fty(head(cps));
        (
            (ty == "i64") ||
            (
                (ty == "int") ||
                (
                    (ty == "u64") ||
                    ((ty == "c-ptr") || ((ty == "i32") || ((ty == "u32") || ((ty == "bool") || (ty == "f64")))))
                )
            )
        )
    })) {
        xa_be_leaf_ub_cps_ok_p(tail(cps))
    } else {
        None
    }
}

/// Collect non-entry `touched == false` blocks still holding an irreducible instruction, non-bail trap, or a NON_PRE
/// instruction (such as an un-witnessed slow-path division) that strictly dominates a remaining irreducible block.
/// Deepest non-entry `touched == false` strict dominator of any `touched == true` irreducible block in `ibs` (avoids
/// bailing a live fast-path `l.alloc` when a sibling slow arm holds `touched == true` irreducible code).
pub fn xa_be_leaf_ub_r8nc_idom_scan(ref_: Val, an: Val, ns: Val, tch: Val, ibs: Val, best: Val) -> Val {
    if ns.is_none() {
        if al_truthy(&(best)) {
            vec![best]
        } else {
            None
        }
    } else {
        let bn = head(ns);
        let b = xa_be_leaf_rw_blk(ref_, bn);
        let bi = xa_be_leaf_iv_bidx(an, bn);
        let hit = if al_truthy(&(bi)) {
            if (!tch.contains_key(bn)) {
                if (!al_truthy(&(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(b))))) {
                    xa_be_leaf_ub_dom_any_tch_p(ref_, an, an.get("idom"), bi, tch, ibs)
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        xa_be_leaf_ub_r8nc_idom_scan(ref_, an, tail(ns), tch, ibs, (if al_truthy(&(hit)) { bn } else { best }))
    }
}

pub fn xa_be_leaf_ub_dom_any_tch_p(ref_: Val, an: Val, idom: Val, bi: Val, tch: Val, ibs: Val) -> Val {
    if ibs.is_none() {
        None
    } else {
        let ti = head(ibs);
        let tn = xa_air_blk_name(xa_air_v_blk_at(an.get("cfg").get("blks"), ti));
        if (tch.contains_key(tn) && (!(bi == ti)) && al_truthy(&(xa_be_leaf_iv_dom_p(idom, bi, ti)))) {
            true
        } else {
            xa_be_leaf_ub_dom_any_tch_p(ref_, an, idom, bi, tch, tail(ibs))
        }
    }
}

pub fn xa_be_leaf_ub_r8nc_cands(ref_: Val) -> Val {
    let rt = xa_be_leaf_rw_touched_res(ref_);
    let ref0 = head(rt);
    let tch = tail(rt);
    let ra0 = xa_be_leaf_rw_an(ref0);
    let ref1 = head(ra0);
    let an = tail(ra0);
    let ord = ref1.get("order");
    let direct0 = (if pairp(ord) { xa_be_leaf_ub_r8nc_scan(ref1, tail(ord), tch, None) } else { None });
    let non_def = xa_be_leaf_ub_r8nc_nondef(ref1, direct0, None);
    if pairp(non_def) {
        cons(ref1, non_def)
    } else {
        let ibs = if al_eq(an, sym("fail")) {
            None
        } else {
            xa_be_leaf_ub_irred_bidxs(ref1, an, tail(ord), None)
        };
        let doms = if ibs.is_none() {
            None
        } else {
            xa_be_leaf_ub_r8nc_dom_scan(ref1, an, tail(ord), tch, ibs, None)
        };
        let idoms = if (pairp(doms) || ibs.is_none()) {
            None
        } else {
            xa_be_leaf_ub_r8nc_idom_scan(ref1, an, tail(ord), tch, ibs, None)
        };
        if pairp(doms) {
            cons(ref1, doms)
        } else if pairp(idoms) {
            cons(ref1, idoms)
        } else if pairp(direct0) {
            cons(ref1, vec![head(reverse(direct0))])
        } else {
            cons(ref1, None)
        }
    }
}

pub fn xa_be_leaf_ub_r8nc_nondef(ref_: Val, bs: Val, acc: Val) -> Val {
    if bs.is_none() {
        reverse(acc)
    } else {
        let b = xa_be_leaf_rw_blk(ref_, head(bs));
        xa_be_leaf_ub_r8nc_nondef(ref_, tail(bs), if (al_truthy(&(b)) && al_truthy(&(xa_be_leaf_ub_defer_r8_u64_p(ref_, b)))) {
            acc
        } else {
            cons(head(bs), acc)
        })
    }
}

pub fn xa_be_leaf_ub_r8nc_scan(ref_: Val, ns: Val, tch: Val, acc: Val) -> Val {
    if ns.is_none() {
        reverse(acc)
    } else {
        let bn = head(ns);
        let b = xa_be_leaf_rw_blk(ref_, bn);
        let hit = if (!tch.contains_key(bn)) {
            if (!al_truthy(&(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(b))))) {
                xa_be_leaf_rw_has_irred_p(ref_, b)
            } else {
                None
            }
        } else {
            None
        };
        xa_be_leaf_ub_r8nc_scan(ref_, tail(ns), tch, (if al_truthy(&(hit)) { cons(bn, acc) } else { acc }))
    }
}

pub fn xa_be_leaf_ub_irred_bidxs(ref_: Val, an: Val, ns: Val, acc: Val) -> Val {
    if ns.is_none() {
        acc
    } else {
        let bn = head(ns);
        let b = xa_be_leaf_rw_blk(ref_, bn);
        let bi = xa_be_leaf_iv_bidx(an, bn);
        xa_be_leaf_ub_irred_bidxs(ref_, an, tail(ns), if (al_truthy(&(bi)) && al_truthy(&(xa_be_leaf_rw_has_irred_p(ref_, b)))) {
            cons(bi, acc)
        } else {
            acc
        })
    }
}

pub fn xa_be_leaf_ub_dom_any_p(idom: Val, bi: Val, ibs: Val) -> Val {
    if ibs.is_none() {
        None
    } else if ((!(bi == head(ibs))) && al_truthy(&(xa_be_leaf_iv_dom_p(idom, bi, head(ibs))))) {
        true
    } else {
        xa_be_leaf_ub_dom_any_p(idom, bi, tail(ibs))
    }
}

pub fn xa_be_leaf_ub_r8nc_dom_scan(ref_: Val, an: Val, ns: Val, tch: Val, ibs: Val, acc: Val) -> Val {
    if ns.is_none() {
        reverse(acc)
    } else {
        let bn = head(ns);
        let b = xa_be_leaf_rw_blk(ref_, bn);
        let bi = xa_be_leaf_iv_bidx(an, bn);
        let hit = if al_truthy(&(bi)) {
            if (!tch.contains_key(bn)) {
                if (!al_truthy(&(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(b))))) {
                    if al_truthy(&(xa_be_leaf_rw_nonpre_blk_at_p(ref_, an, bn, b))) {
                        xa_be_leaf_ub_dom_any_p(an.get("idom"), bi, ibs)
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
        xa_be_leaf_ub_r8nc_dom_scan(ref_, an, tail(ns), tch, ibs, (if al_truthy(&(hit)) { cons(bn, acc) } else { acc }))
    }
}

/// Scan non-entry blocks for `R8e` terminal cold-error candidates (`wr-touched[bn] == false`).
pub fn xa_be_leaf_ub_r8e_scan(ref_: Val, ns: Val, wt: Val, acc: Val) -> Val {
    if ns.is_none() {
        reverse(acc)
    } else {
        let bn = head(ns);
        let b = xa_be_leaf_rw_blk(ref_, bn);
        let hit = (if (!wt.contains_key(bn)) { xa_be_leaf_rw_r8e_blk_ok_p(ref_, b) } else { None });
        xa_be_leaf_ub_r8e_scan(ref_, tail(ns), wt, (if al_truthy(&(hit)) { cons(bn, acc) } else { acc }))
    }
}

/// True when any reachable block ends in a non-bail, non-`div0` `trap` terminator (triggers late `R8e` outlining
/// even when all instructions in the function are already leaf-admissible, e.g. bare `(trap bounds)` after a load).
pub fn xa_be_leaf_ub_has_r8e_trap_p(ref_: Val, ns: Val) -> Val {
    if ns.is_none() {
        None
    } else if al_truthy(&(xa_be_leaf_rw_r8e_trap_p(xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref_, head(ns)))))) {
        true
    } else {
        xa_be_leaf_ub_has_r8e_trap_p(ref_, tail(ns))
    }
}

/// Enqueue unvisited predecessor block names `prs` onto reverse-BFS worklist `wl` and visited map `vis`.
// local
fn xa_be_leaf_ub_rev_enq(prs: Val, wl: Val, vis: Val) -> Val {
    if prs.is_none() {
        cons(wl, vis)
    } else if vis.contains_key(head(prs)) {
        xa_be_leaf_ub_rev_enq(tail(prs), wl, vis)
    } else {
        xa_be_leaf_ub_rev_enq(tail(prs), cons(head(prs), wl), map_put(vis, head(prs), true))
    }
}

/// Reverse CFG BFS over `ref["preds"]` from seed list `wl`: returns map of every block that can reach a seed (`O(B+E)`).
// local
fn xa_be_leaf_ub_rev_bfs(ref_: Val, wl: Val, vis: Val) -> Val {
    if wl.is_none() {
        vis
    } else {
        let pr = ref_.get("preds");
        let prs = (if pr.contains_key(head(wl)) { map_keys(pr.get(head(wl))) } else { None });
        let nx = xa_be_leaf_ub_rev_enq(prs, tail(wl), vis);
        xa_be_leaf_ub_rev_bfs(ref_, head(nx), tail(nx))
    }
}

/// Single-pass scan collecting irreducible-op and `"lv-bce-fh"` seeds as `(list ir-wl ir-vis lv-wl lv-vis)`.
// local
fn xa_be_leaf_ub_r8edge_seeds(ref_: Val, ns: Val, ir_wl: Val, ir_vis: Val, lv_wl: Val, lv_vis: Val) -> Val {
    if ns.is_none() {
        vec![ir_wl, ir_vis, lv_wl, lv_vis]
    } else {
        let bn = head(ns);
        let b = xa_be_leaf_rw_blk(ref_, bn);
        let is_ir = (if al_truthy(&(b)) { xa_be_leaf_rw_has_irred_p(ref_, b) } else { None });
        let is_lv = (if al_truthy(&(b)) { xa_air_v_has_attr_p(xa_be_leaf_rb_attrs(b), "lv-bce-fh") } else { None });
        xa_be_leaf_ub_r8edge_seeds(ref_, tail(ns), (if al_truthy(&(is_ir)) { cons(bn, ir_wl) } else { ir_wl }), (if al_truthy(&(is_ir)) { map_put(ir_vis, bn, true) } else { ir_vis }), (if al_truthy(&(is_lv)) { cons(bn, lv_wl) } else { lv_wl }), (if al_truthy(&(is_lv)) { map_put(lv_vis, bn, true) } else { lv_vis }))
    }
}

/// True when an `"lv-bce-fh"` fast loop header is reachable within `fuel` `jump`/`br` hops from `wl` (`O(1)`).
// local
fn xa_be_leaf_ub_has_lvfh_p(ref_: Val, wl: Val, vis: Val, fuel: Val) -> Val {
    if (wl.is_none() || (fuel <= 0)) {
        None
    } else {
        let bn = head(wl);
        let b = xa_be_leaf_rw_blk(ref_, bn);
        if b.is_none() {
            xa_be_leaf_ub_has_lvfh_p(ref_, tail(wl), vis, fuel)
        } else if al_truthy(&(xa_air_v_has_attr_p(xa_be_leaf_rb_attrs(b), "lv-bce-fh"))) {
            true
        } else {
            let top = xa_be_leaf_rw_top(b);
            let nx = if ((top == "jump") || (top == "br")) {
                xa_be_leaf_ub_can_ret_enq(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)), tail(wl), vis)
            } else {
                cons(tail(wl), vis)
            };
            xa_be_leaf_ub_has_lvfh_p(ref_, head(nx), tail(nx), al_wrap((fuel - 1)))
        }
    }
}

/// Check whether `R8edge` may bail PRE `br` arm `t-self` using precomputed `rir` and multi-source `rlv` (`O(1)`).
// local
fn xa_be_leaf_ub_r8edge_arm_p(ref_: Val, rir: Val, rlv: Val, t_self: Val, t_sib: Val) -> Val {
    let tb = xa_be_leaf_rw_blk(ref_, t_self);
    if (!(al_truthy(&(tb)) &&
        rir.contains_key(t_self) &&
        (!al_truthy(&(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(tb))))) &&
        (!(al_truthy(&(xa_air_v_has_attr_p(xa_be_leaf_rb_attrs(tb), "lv-bce-fh"))))))) {
        None
    } else if al_truthy(&(xa_air_v_has_attr_p(xa_be_leaf_rb_attrs(tb), "loop-header"))) {
        true
    } else if ((rlv.len() == 0) || rlv.contains_key(t_self) || (!rlv.contains_key(t_sib))) {
        None
    } else {
        xa_be_leaf_ub_has_lvfh_p(ref_, vec![t_sib], map_put(HashMap::new(), t_sib, true), 4)
    }
}

/// Walk PRE `br` blocks in `ns` using precomputed `rir` and `rlv`, accumulating `(bn . slot)` `R8edge` candidates.
// local
fn xa_be_leaf_ub_r8edge_walk(ref_: Val, an: Val, ns: Val, tch: Val, rir: Val, rlv: Val, acc: Val) -> Val {
    if ns.is_none() {
        reverse(acc)
    } else {
        let bn = head(ns);
        let b = xa_be_leaf_rw_blk(ref_, bn);
        let ok = if al_truthy(&(b)) {
            (
                (!tch.contains_key(bn)) &&
                (
                    (xa_be_leaf_rw_top(b) == "br") &&
                    (!(al_truthy(&(xa_be_leaf_rw_nonpre_blk_at_p(ref_, an, bn, b)))))
                )
            )
        } else {
            None
        };
        let ta = (if al_truthy(&(ok)) { xa_air_term_args(xa_be_leaf_rb_term(b)) } else { None });
        let t1 = (if (al_truthy(&(ok)) && (xa_list_len(ta) == 3)) { nth(1, nth(1, ta)) } else { None });
        let t2 = (if (al_truthy(&(ok)) && (xa_list_len(ta) == 3)) { nth(1, nth(2, ta)) } else { None });
        let diff = (if al_truthy(&(t1)) { (if al_truthy(&(t2)) { (!(t1 == t2)) } else { None }) } else { None });
        let acc1 = if (al_truthy(&(diff)) && al_truthy(&(xa_be_leaf_ub_r8edge_arm_p(ref_, rir, rlv, t1, t2)))) {
            cons(cons(bn, 1), acc)
        } else {
            acc
        };
        let acc2 = if (al_truthy(&(diff)) && al_truthy(&(xa_be_leaf_ub_r8edge_arm_p(ref_, rir, rlv, t2, t1)))) {
            cons(cons(bn, 2), acc1)
        } else {
            acc1
        };
        xa_be_leaf_ub_r8edge_walk(ref_, an, tail(ns), tch, rir, rlv, acc2)
    }
}

/// Scan PRE `br` blocks for `R8edge` bailout candidates in strict `O(B+E+I)` via two multi-source reverse BFS passes.
// local
fn xa_be_leaf_ub_r8edge_scan(ref_: Val, an: Val, ns: Val, tch: Val, acc: Val) -> Val {
    let sd = xa_be_leaf_ub_r8edge_seeds(ref_, ns, None, HashMap::new(), None, HashMap::new());
    let rir = xa_be_leaf_ub_rev_bfs(ref_, nth(0, sd), nth(1, sd));
    if (rir.len() == 0) {
        None
    } else {
        let rlv = xa_be_leaf_ub_rev_bfs(ref_, nth(2, sd), nth(3, sd));
        xa_be_leaf_ub_r8edge_walk(ref_, an, ns, tch, rir, rlv, acc)
    }
}

/// Attempt each `(bn . slot)` `R8edge` candidate in `es` against state `s` until fuel runs out.
// local
fn xa_be_leaf_ub_try_r8edge(s: Val, rnd: Val, es: Val) -> Val {
    if (es.is_none() || (nth(3, s) <= 0)) {
        s
    } else {
        xa_be_leaf_ub_try_r8edge(xa_be_leaf_ub_try(s, vec![rnd, sym("r8edge"), head(head(es)), tail(head(es))]), rnd, tail(es))
    }
}

/// Late `R8nc`/`R8e`/`R8ncro`/`R8edge` phase (up to `fuel` iterations): only runs after standard rounds stall with irreducible
/// ops or `R8e`-eligible non-`div0` traps remaining; priority order: (1) direct `touched == false` non-deferred `R8nc`,
/// (2) `wr-touched == false` terminal cold-error/trap blocks (`R8e`), (3) direct `wr-touched == false` non-deferred
/// `R8ncro` (so cold arms after a hot load bail directly without bailing any hot dominating load block),
/// (4) strict `touched == false` `R8nc` dominator/deferred fallback, (5) direct deferred `wr-touched == false` `R8ncro`
/// (never runs `dom-scan`, so hot dominating load blocks are not selected solely for dominating an irreducible block).
pub fn xa_be_leaf_ub_r8nc_phase(s: Val, r: Val, cap: Val, fuel: Val, used_p: Val) -> Val {
    let ref_ = nth(0, s);
    let ord0 = ref_.get("order");
    if ((fuel <= 0) ||
        (nth(3, s) <= 0) ||
        (xa_list_len(ord0) > xa_be_leaf_ub_pre_max_blks()) ||
        (al_truthy(&(xa_be_leaf_ub_insts_ok_p(ref_, ord0))) &&
            (!(al_truthy(&(xa_be_leaf_ub_has_r8e_trap_p(ref_, ord0))))))) {
        vec![s, r, used_p]
    } else {
        let rt = xa_be_leaf_rw_touched_res(ref_);
        let ref0 = head(rt);
        let tch = tail(rt);
        let ord = ref0.get("order");
        let d0 = (if pairp(ord) { xa_be_leaf_ub_r8nc_scan(ref0, tail(ord), tch, None) } else { None });
        let nd = xa_be_leaf_ub_r8nc_nondef(ref0, d0, None);
        let t1 = if pairp(nd) {
            xa_be_leaf_ub_try_each(vec![ref0, nth(1, s), None, nth(3, s)], al_wrap((r + 1)), sym("r8nc"), nd)
        } else {
            None
        };
        if (al_truthy(&(t1)) && al_truthy(&(nth(2, t1)))) {
            xa_be_leaf_ub_r8nc_step(t1, al_wrap((r + 1)), cap, fuel)
        } else {
            let r0 = (if al_truthy(&(t1)) { al_wrap((r + 1)) } else { r });
            let s0 = (if al_truthy(&(t1)) { t1 } else { vec![ref0, nth(1, s), None, nth(3, s)] });
            let re = xa_be_leaf_rw_touched_core(nth(0, s0), true);
            let rref = head(re);
            let wt = tail(re);
            let rord = rref.get("order");
            let es = (if pairp(rord) { xa_be_leaf_ub_r8e_scan(rref, tail(rord), wt, None) } else { None });
            let t2 = if pairp(es) {
                xa_be_leaf_ub_try_each(vec![rref, nth(1, s0), None, nth(3, s0)], al_wrap((r0 + 1)), sym("r8e"), es)
            } else {
                None
            };
            if (al_truthy(&(t2)) && al_truthy(&(nth(2, t2)))) {
                xa_be_leaf_ub_r8nc_step(t2, al_wrap((r0 + 1)), cap, fuel)
            } else {
                let r1 = (if al_truthy(&(t2)) { al_wrap((r0 + 1)) } else { r0 });
                let s1 = (if al_truthy(&(t2)) { t2 } else { vec![rref, nth(1, s0), None, nth(3, s0)] });
                let re1 = xa_be_leaf_rw_touched_core(nth(0, s1), true);
                let rref1 = head(re1);
                let wt1 = tail(re1);
                let ro1 = rref1.get("order");
                let dr0 = (if pairp(ro1) { xa_be_leaf_ub_r8nc_scan(rref1, tail(ro1), wt1, None) } else { None });
                let ndr = xa_be_leaf_ub_r8nc_nondef(rref1, dr0, None);
                let t3 = if pairp(ndr) {
                    xa_be_leaf_ub_try_each(vec![rref1, nth(1, s1), None, nth(3, s1)], al_wrap((r1 + 1)), sym("r8ncro"), ndr)
                } else {
                    None
                };
                if (al_truthy(&(t3)) && al_truthy(&(nth(2, t3)))) {
                    let res3 = xa_be_leaf_ub_r8nc_step_ro(t3, al_wrap((r1 + 1)), cap, fuel);
                    if al_truthy(&(res3)) {
                        res3
                    } else {
                        vec![s1, r1, used_p]
                    }
                } else {
                    let r2 = (if al_truthy(&(t3)) { al_wrap((r1 + 1)) } else { r1 });
                    let s2 = (if al_truthy(&(t3)) { t3 } else { vec![rref1, nth(1, s1), None, nth(3, s1)] });
                    let rt2 = xa_be_leaf_rw_touched_res(nth(0, s2));
                    let ra2 = xa_be_leaf_rw_an(head(rt2));
                    let es2 = if al_eq(tail(ra2), sym("fail")) {
                        None
                    } else {
                        xa_be_leaf_ub_r8edge_scan(head(ra2), tail(ra2), head(ra2).get("order"), tail(rt2), None)
                    };
                    let t3b = if pairp(es2) {
                        xa_be_leaf_ub_try_r8edge(vec![head(ra2), nth(1, s2), None, nth(3, s2)], al_wrap((r2 + 1)), es2)
                    } else {
                        None
                    };
                    if (al_truthy(&(t3b)) && al_truthy(&(nth(2, t3b)))) {
                        xa_be_leaf_ub_r8nc_step(t3b, al_wrap((r2 + 1)), cap, fuel)
                    } else {
                        let r2b = (if al_truthy(&(t3b)) { al_wrap((r2 + 1)) } else { r2 });
                        let s2b = (if al_truthy(&(t3b)) { t3b } else { vec![head(ra2), nth(1, s2), None, nth(3, s2)] });
                        let rc = xa_be_leaf_ub_r8nc_cands(nth(0, s2b));
                        let cs = tail(rc);
                        let t4 = if pairp(cs) {
                            xa_be_leaf_ub_try_each(vec![head(rc), nth(1, s2b), None, nth(3, s2b)], al_wrap((r2b + 1)), sym("r8nc"), cs)
                        } else {
                            None
                        };
                        if (al_truthy(&(t4)) && al_truthy(&(nth(2, t4)))) {
                            xa_be_leaf_ub_r8nc_step(t4, al_wrap((r2b + 1)), cap, fuel)
                        } else {
                            let r3 = (if al_truthy(&(t4)) { al_wrap((r2b + 1)) } else { r2b });
                            let s3 = (if al_truthy(&(t4)) { t4 } else { vec![head(rc), nth(1, s2b), None, nth(3, s2b)] });
                            let re2 = xa_be_leaf_rw_touched_core(nth(0, s3), true);
                            let rref2 = head(re2);
                            let wt2 = tail(re2);
                            let ro2 = rref2.get("order");
                            let cs2 = (if pairp(ro2) { xa_be_leaf_ub_r8nc_scan(rref2, tail(ro2), wt2, None) } else { None });
                            let t5 = if pairp(cs2) {
                                xa_be_leaf_ub_try_each(vec![rref2, nth(1, s3), None, nth(3, s3)], al_wrap((r3 + 1)), sym("r8ncro"), cs2)
                            } else {
                                None
                            };
                            if (al_truthy(&(t5)) && al_truthy(&(nth(2, t5)))) {
                                let res5 = xa_be_leaf_ub_r8nc_step_ro(t5, al_wrap((r3 + 1)), cap, fuel);
                                if al_truthy(&(res5)) {
                                    res5
                                } else {
                                    vec![s3, r3, used_p]
                                }
                            } else {
                                vec![
                                    (if al_truthy(&(t5)) { t5 } else { vec![rref2, nth(1, s3), None, nth(3, s3)] }),
                                    (if al_truthy(&(t5)) { al_wrap((r3 + 1)) } else { r3 }),
                                    used_p
                                ]
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Resume standard unbox rounds after a successful `R8nc`/`R8e` step and recurse with `fuel - 1`.
pub fn xa_be_leaf_ub_r8nc_step(s1: Val, r1: Val, cap: Val, fuel: Val) -> Val {
    let rr = xa_be_leaf_ub_rounds(s1, al_wrap((r1 + 1)), al_wrap((r1 + 16)), xa_be_leaf_ub_irred_count(nth(0, s1)));
    xa_be_leaf_ub_r8nc_phase(head(rr), tail(rr), cap, al_wrap((fuel - 1)), true)
}

/// Same as `xa-be-leaf-ub-r8nc-step` for `R8ncro`, verifying across resumed rounds AND subsequent late steps that no
/// excluded `div0`/`rt_div_zero`/scalar-FFI block recorded in `"r8ncro-excl"` was transitively pruned.
pub fn xa_be_leaf_ub_r8nc_step_ro(s1: Val, r1: Val, cap: Val, fuel: Val) -> Val {
    let rr = xa_be_leaf_ub_rounds(s1, al_wrap((r1 + 1)), al_wrap((r1 + 16)), xa_be_leaf_ub_irred_count(nth(0, s1)));
    let s2 = head(rr);
    if al_truthy(&(xa_be_leaf_rw_excl_missing_p(nth(0, s2), (nth(0, s2)).get("r8ncro-excl")))) {
        None
    } else {
        let res = xa_be_leaf_ub_r8nc_phase(s2, tail(rr), cap, al_wrap((fuel - 1)), true);
        if al_truthy(&(xa_be_leaf_rw_excl_missing_p(nth(0, nth(0, res)), (nth(0, nth(0, res))).get("r8ncro-excl")))) {
            None
        } else {
            res
        }
    }
}

/// Search-only profitability gate for `R8nc`-assisted clones: rejects degenerate error-only stubs that ONLY return
/// negative error constants/phis with zero return-reaching foreign memory ops and zero non-negative fast-path returns.
pub fn xa_be_leaf_ub_r8nc_profitable_p(ref_: Val) -> Val {
    al_or(
        xa_be_leaf_ub_has_ret_mem_op_p(ref_, ref_.get("order")),
        || {
            let ra = xa_be_leaf_rw_an(ref_);
            let an = tail(ra);
            if (!(al_eq(an, sym("fail")))) {
                xa_be_leaf_ub_has_good_ret_p(head(ra), an, ref_.get("order"), None)
            } else {
                None
            }
        }
    )
}

/// True when at least one `ret` block is reachable in the CFG from block `bn` (rejects dead-load-then-always-bail stubs).
pub fn xa_be_leaf_ub_can_ret_p(ref_: Val, bn: Val) -> Val {
    xa_be_leaf_ub_can_ret_wl(ref_, vec![bn], map_put(HashMap::new(), bn, true))
}

pub fn xa_be_leaf_ub_can_ret_wl(ref_: Val, wl: Val, vis: Val) -> Val {
    if wl.is_none() {
        None
    } else {
        let bn = head(wl);
        let b = xa_be_leaf_rw_blk(ref_, bn);
        if b.is_none() {
            xa_be_leaf_ub_can_ret_wl(ref_, tail(wl), vis)
        } else if (xa_be_leaf_rw_top(b) == "ret") {
            true
        } else {
            let nx = xa_be_leaf_ub_can_ret_enq(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)), tail(wl), vis);
            xa_be_leaf_ub_can_ret_wl(ref_, head(nx), tail(nx))
        }
    }
}

pub fn xa_be_leaf_ub_can_ret_enq(rs: Val, wl: Val, vis: Val) -> Val {
    if rs.is_none() {
        cons(wl, vis)
    } else {
        let t1 = nth(1, head(rs));
        xa_be_leaf_ub_can_ret_enq(tail(rs), (if vis.contains_key(t1) { wl } else { cons(t1, wl) }), map_put(vis, t1, true))
    }
}

pub fn xa_be_leaf_ub_has_ret_mem_op_p(ref_: Val, ns: Val) -> Val {
    if ns.is_none() {
        None
    } else if (al_truthy(&(xa_be_leaf_ub_is_mem_p(xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref_, head(ns)))))) &&
        al_truthy(&(xa_be_leaf_ub_can_ret_p(ref_, head(ns))))) {
        true
    } else {
        xa_be_leaf_ub_has_ret_mem_op_p(ref_, tail(ns))
    }
}

pub fn xa_be_leaf_ub_has_mem_op_p(ref_: Val, ns: Val) -> Val {
    if ns.is_none() {
        None
    } else if al_truthy(&(xa_be_leaf_ub_is_mem_p(xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref_, head(ns)))))) {
        true
    } else {
        xa_be_leaf_ub_has_mem_op_p(ref_, tail(ns))
    }
}

pub fn xa_be_leaf_ub_is_mem_p(is: Val) -> Val {
    if is.is_none() {
        None
    } else if al_truthy(&({
        let o = xa_be_leaf_rw_op(head(is));
        (
            (o == "l.load") ||
            ((o == "l.loadx") || ((o == "l.store") || ((o == "l.storex") || (o == "l.memcpy"))))
        )
    })) {
        true
    } else {
        xa_be_leaf_ub_is_mem_p(tail(is))
    }
}

pub fn xa_be_leaf_ub_has_good_ret_p(ref_: Val, an: Val, ns: Val, seen_nonneg: Val) -> Val {
    if ns.is_none() {
        (xa_list_len(seen_nonneg) >= 2)
    } else {
        let bn = head(ns);
        let b = xa_be_leaf_rw_blk(ref_, bn);
        let ta = (if (xa_be_leaf_rw_top(b) == "ret") { xa_air_term_args(xa_be_leaf_rb_term(b)) } else { None });
        let o = (if pairp(ta) { head(ta) } else { None });
        if o.is_none() {
            xa_be_leaf_ub_has_good_ret_p(ref_, an, tail(ns), seen_nonneg)
        } else if (pairp(o) && al_eq(head(o), sym("var"))) {
            if (xa_be_leaf_iv_hi(xa_be_leaf_rw_av(an, bn, o)) >= 0) {
                true
            } else {
                xa_be_leaf_ub_has_good_ret_p(ref_, an, tail(ns), seen_nonneg)
            }
        } else if (pairp(o) && al_eq(head(o), sym("imm-i")) && numberp(nth(1, o)) && (nth(1, o) >= 0)) {
            xa_be_leaf_ub_has_good_ret_p(ref_, an, tail(ns), if al_truthy(&(member(nth(1, o), seen_nonneg))) {
                seen_nonneg
            } else {
                cons(nth(1, o), seen_nonneg)
            })
        } else {
            xa_be_leaf_ub_has_good_ret_p(ref_, an, tail(ns), seen_nonneg)
        }
    }
}

/// Run the unboxer search on fn-pre with optional packed module data `mdata`: `(lfn-unpriv script ref)` or nil.
pub fn xa_be_leaf_ub_search_data(fn_pre: Val, cps: Val, cret: Val, mdata: Val) -> Val {
    xa_be_leaf_ub_search_data_opt(fn_pre, cps, cret, mdata, true)
}

/// The unboxer search with the untagging passes enabled only when untag-p: t tries both untagging variants, 'base
/// only the base variant (R11p, R16, R12, R13, no loop-raw R14 / R12g), nil none.
pub fn xa_be_leaf_ub_search_data_opt(fn_pre: Val, cps: Val, cret: Val, mdata: Val, untag_p: Val) -> Val {
    let bs = xa_air_fn_blocks(fn_pre);
    let nb0 = xa_air_v_nblks(bs);
    let ni0 = xa_be_leaf_ub_ninsts(bs, 0, nb0, 0);
    let budget = al_wrap((1024 + al_wrap((12 * al_wrap((nb0 + ni0))))));
    let ref0 = map_put(map_put(xa_be_leaf_rw_of_fn_ex(
        fn_pre,
        cps,
        cret,
        vec![
            sym("bigs-ro"),
            xa_be_leaf_md_bigs(mdata),
            xa_be_leaf_md_ro(mdata),
            xa_be_leaf_md_ro_vdm(mdata).contains_key("__leaf_crc32c_t0"),
            (if (vecp(mdata) && (mdata.len() >= 6)) { mdata[5] } else { HashMap::new() })
        ]
    ), "no-untag", (!al_truthy(&(untag_p)))), "no-loopraw", al_eq(untag_p, sym("base")));
    let s0 = xa_be_leaf_ub_phase0(vec![ref0, None, None, budget]);
    let cap = xa_be_leaf_iv_min(64, al_wrap((xa_list_len((nth(0, s0)).get("order")) + 8)));
    let rr0 = xa_be_leaf_ub_rounds(s0, 1, cap, xa_be_leaf_ub_irred_count(nth(0, s0)));
    let nc = if ((nth(3, head(rr0)) > 0) &&
            al_truthy(&({
                let r0 = nth(0, head(rr0));
                let o0 = (nth(0, head(rr0))).get("order");
                if (!(al_truthy(&(xa_be_leaf_ub_insts_ok_p(r0, o0))))) {
                    true
                } else {
                    xa_be_leaf_ub_has_r8e_trap_p(r0, o0)
                }
            }))) {
        xa_be_leaf_ub_r8nc_phase(head(rr0), tail(rr0), cap, 8, None)
    } else {
        vec![head(rr0), tail(rr0), None]
    };
    let s_nc = nth(0, nc);
    let r_nc = nth(1, nc);
    let used_nc = nth(2, nc);
    let sm = if ((nth(3, s_nc) > 0) && (xa_list_len((nth(0, s_nc)).get("order")) > xa_be_leaf_ub_max_blks())) {
        xa_be_leaf_ub_merge(s_nc, al_wrap((r_nc + 1)), 16)
    } else {
        s_nc
    };
    let s1 = if ((nth(3, sm) <= 0) || (xa_list_len((nth(0, sm)).get("order")) > xa_be_leaf_ub_max_blks())) {
        sm
    } else {
        xa_be_leaf_ub_finish(sm, al_wrap((r_nc + 2)), used_nc)
    };
    let out = xa_be_leaf_ub_search_out(s1, used_nc);
    if (al_truthy(&(out)) &&
        al_truthy(&(xa_be_leaf_ub_rule_in_p(nth(1, out), sym("r14")))) &&
        (xa_list_len(s1) > 4)) {
        vec![nth(0, out), nth(1, out), nth(2, out), xa_be_leaf_ub_search_out(nth(4, s1), used_nc)]
    } else {
        out
    }
}

/// Final checks of a finished search state: `(u script ref)` or nil.
pub fn xa_be_leaf_ub_search_out(s1: Val, used_nc: Val) -> Val {
    let ref_ = nth(0, s1);
    if ((nth(3, s1) > 0) &&
        (xa_list_len(ref_.get("order")) <= xa_be_leaf_ub_max_blks()) &&
        ((!al_truthy(&(used_nc))) || al_truthy(&(xa_be_leaf_ub_r8nc_profitable_p(ref_)))) &&
        al_truthy(&(xa_be_leaf_ub_final_ok_p(ref_)))) {
        let u = xa_be_leaf_ub_mk_unpriv(ref_);
        if al_truthy(&(xa_be_leaf_ub_size_ok_p(u))) {
            vec![u, reverse(nth(1, s1)), ref_]
        } else {
            None
        }
    } else {
        None
    }
}

/// Unified AIR-L leaf pipeline (Section 3.1 Steps 2-4) with optional packed module data `mdata`:
/// returns `(lfn lfn-unpriv script tags wits)` with `lfn = lfn-unpriv + ("no-tc" "noguard")` and the tags and per-division
/// witnesses re-derived by the validator's replay, or nil to decline cleanly.
pub fn xa_be_leaf_unify_data(fn_: Val, cps: Val, cret: Val, mdata: Val) -> Val {
    xa_be_leaf_unify_data_opt(fn_, cps, cret, mdata, true)
}

/// The unified pipeline with the untagging passes enabled only when untag-p (t, 'base or nil, as in
/// `xa-be-leaf-ub-search-data-opt`). A search whose clone the unprivileged verifier or the replay rejects is redone
/// with the base variant when it carried a loop-raw R14 step, and otherwise without untagging (the drivers likewise
/// retry when an untagged clone declines in the backend), so untagging never costs an export its leaf.
pub fn xa_be_leaf_unify_data_opt(fn_: Val, cps: Val, cret: Val, mdata: Val, untag_p: Val) -> Val {
    if ((!(al_truthy(&(xa_be_leaf_ub_sig_p(cps, cret))))) ||
        (!(xa_list_len(xa_air_fn_params(fn_)) == xa_list_len(cps))) ||
        (!al_truthy(&(xa_be_leaf_ub_pre_size_ok_p(fn_)))) ||
        (!(al_truthy(&(xa_be_leaf_ub_verify_air_dm_p(fn_, xa_be_leaf_md_vdm(mdata), None)))))) {
        None
    } else {
        let sr = xa_be_leaf_ub_search_data_opt(fn_, cps, cret, mdata, untag_p);
        let pre = if (al_truthy(&(sr)) && pairp(nth(3, sr))) {
            xa_be_leaf_ub_shared_pre(fn_, cps, cret, mdata, nth(1, sr), nth(1, nth(3, sr)))
        } else {
            None
        };
        let r = (if al_truthy(&(sr)) { xa_be_leaf_unify_check(fn_, sr, cps, cret, mdata, pre) } else { None });
        if pairp(r) {
            if al_truthy(&(nth(3, sr))) {
                xa_append_fast(r, vec![xa_be_leaf_unify_check(fn_, nth(3, sr), cps, cret, mdata, pre)])
            } else {
                r
            }
        } else if al_eq(r, sym("bad")) {
            None
        } else if (al_truthy(&(sr)) &&
            al_eq(untag_p, true) &&
            al_truthy(&(xa_be_leaf_ub_rule_in_p(nth(1, sr), sym("r14"))))) {
            xa_be_leaf_unify_data_opt(fn_, cps, cret, mdata, sym("base"))
        } else if (al_truthy(&(sr)) &&
            al_truthy(&(untag_p)) &&
            al_truthy(&(xa_be_leaf_ub_untag_script_p(nth(1, sr))))) {
            xa_be_leaf_unify_data_opt(fn_, cps, cret, mdata, None)
        } else {
            None
        }
    }
}

/// Shared prefix replay `(k . ref-k)` of scripts a and b: k their common prefix length and ref-k the replay of those
/// steps from fn ('fail when the prefix fails), so the loop-raw and base results each replay only their own suffix.
pub fn xa_be_leaf_ub_shared_pre(fn_: Val, cps: Val, cret: Val, mdata: Val, a: Val, b: Val) -> Val {
    let k = xa_be_leaf_ub_common_len(a, b, 0);
    cons(
        k,
        xa_be_leaf_ub_replay_n(xa_be_leaf_rw_of_fn_ex(
            fn_,
            cps,
            cret,
            vec![
                sym("bigs-ro"),
                xa_be_leaf_md_bigs(mdata),
                xa_be_leaf_md_ro(mdata),
                xa_be_leaf_md_ro_vdm(mdata).contains_key("__leaf_crc32c_t0"),
                (if (vecp(mdata) && (mdata.len() >= 6)) { mdata[5] } else { HashMap::new() })
            ]
        ), a, k)
    )
}

/// Length of the common prefix of step lists a and b.
pub fn xa_be_leaf_ub_common_len(a: Val, b: Val, k: Val) -> Val {
    if (pairp(a) && pairp(b) && (head(a) == head(b))) {
        xa_be_leaf_ub_common_len(tail(a), tail(b), al_wrap((k + 1)))
    } else {
        k
    }
}

/// Replay the first n steps of steps on ref: the resulting ref, or 'fail (enforcing `"r8ncro-excl"` across prefixes).
pub fn xa_be_leaf_ub_replay_n(ref_: Val, steps: Val, n: Val) -> Val {
    if al_truthy(&(xa_be_leaf_rw_excl_missing_p(ref_, ref_.get("r8ncro-excl")))) {
        sym("fail")
    } else if ((n <= 0) || steps.is_none()) {
        ref_
    } else {
        let r = xa_be_leaf_ub_step(ref_, head(steps));
        if al_eq(r, sym("fail")) {
            sym("fail")
        } else {
            xa_be_leaf_ub_replay_n(r, tail(steps), al_wrap((n - 1)))
        }
    }
}

/// steps without its first n elements.
pub fn xa_be_leaf_ub_drop(steps: Val, n: Val) -> Val {
    if ((n <= 0) || steps.is_none()) {
        steps
    } else {
        xa_be_leaf_ub_drop(tail(steps), al_wrap((n - 1)))
    }
}

/// Verify and replay one search result sr `(u script ref ...)`: `(lfn u script tags wits)`, nil when the unprivileged
/// verifier or the replay rejects it, or 'bad when only the final attribute check fails. pre is the shared prefix
/// replay of `xa-be-leaf-ub-verify-fn-ref-from` (or nil).
pub fn xa_be_leaf_unify_check(fn_: Val, sr: Val, cps: Val, cret: Val, mdata: Val, pre: Val) -> Val {
    let vref = if (al_truthy(&(sr)) &&
            al_truthy(&(xa_be_leaf_ub_verify_air_dm_p(nth(0, sr), xa_be_leaf_md_ro_vdm(mdata), true)))) {
        xa_be_leaf_ub_verify_fn_ref_from(fn_, nth(0, sr), cps, cret, nth(1, sr), mdata, pre)
    } else {
        None
    };
    if vref.is_none() {
        None
    } else {
        let u = nth(0, sr);
        let lfn = xa_air_mk_fn(
            xa_air_fn_name(u),
            xa_air_fn_params(u),
            xa_air_fn_rets(u),
            xa_air_fn_effects(u),
            xa_air_fn_caps(u),
            xa_air_fn_blocks(u),
            xa_air_fn_valtbl(u),
            xa_air_fn_valord(u),
            xa_air_fn_blkidx(u),
            xa_append_fast(xa_air_fn_attrs(u), vec!["no-tc", "noguard"])
        );
        if al_truthy(&(xa_be_leaf_ub_attrs_delta_p(lfn, u))) {
            let w0 = xa_be_leaf_ub_wits(u, vref.get("nz"));
            let r8eb = vref.get("ro-err-blks");
            vec![
                lfn,
                u,
                nth(1, sr),
                vref.get("tags"),
                (if (mapp(r8eb) && (r8eb.len() > 0)) { cons(cons(sym("ro-err"), r8eb), w0) } else { w0 })
            ]
        } else {
            sym("bad")
        }
    }
}

pub fn xa_be_leaf_unify(fn_: Val, cps: Val, cret: Val) -> Val {
    xa_be_leaf_unify_data(fn_, cps, cret, None)
}

/// `lfn` differs from `lfn-unpriv` in exactly the two function attributes `"no-tc"` and `"noguard"` and nothing else.
pub fn xa_be_leaf_ub_attrs_delta_p(lfn: Val, u: Val) -> Val {
    (
        (xa_air_fn_attrs(lfn) == xa_append_fast(xa_air_fn_attrs(u), vec!["no-tc", "noguard"])) &&
        (
            (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(u), "no-tc"))))) &&
            (
                (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(u), "noguard"))))) &&
                (
                    (xa_air_fn_params(lfn) == xa_air_fn_params(u)) &&
                    (
                        (xa_air_fn_rets(lfn) == xa_air_fn_rets(u)) &&
                        (
                            al_eq(xa_air_fn_blocks(lfn), xa_air_fn_blocks(u)) &&
                            ((xa_air_fn_effects(lfn) == xa_air_fn_effects(u)) && (xa_air_fn_caps(lfn) == xa_air_fn_caps(u)))
                        )
                    )
                )
            )
        )
    )
}

/// True when AIR function f contains a `(trap "leaf_bail")` terminator.
pub fn xa_be_leaf_fn_has_bail_p(f: Val) -> Val {
    xa_be_leaf_fn_bail_blks(xa_air_fn_blocks(f), 0)
}

pub fn xa_be_leaf_fn_bail_blks(bs: Val, i: Val) -> Val {
    if (i >= xa_air_v_nblks(bs)) {
        None
    } else if al_truthy(&(xa_be_leaf_rw_bail_term_p(xa_air_blk_term(xa_air_v_blk_at(bs, i))))) {
        true
    } else {
        xa_be_leaf_fn_bail_blks(bs, al_wrap((i + 1)))
    }
}

/// Representation tags of the C parameters in order, from the unified result's tag map.
pub fn xa_be_leaf_ub_tag_list(fps: Val, m: Val) -> Val {
    xa_be_leaf_ub_tag_list_acc(fps, m, None)
}

pub fn xa_be_leaf_ub_tag_list_acc(fps: Val, m: Val, acc: Val) -> Val {
    if fps.is_none() {
        reverse(acc)
    } else {
        xa_be_leaf_ub_tag_list_acc(tail(fps), m, cons(m.get(xa_air_v_param_name(head(fps))), acc))
    }
}

/// Backend entry: the unified clone `(lfn . tags)` (tags in C parameter order) of export fn, or nil. These f64 entries
/// compile one clone with no machine-level variant choice, so they use the base untagging variant.
pub fn xa_be_leaf_unbox_air_tags(fn_: Val, params: Val, ret_ty: Val) -> Val {
    let r = xa_be_leaf_unify_data_opt(fn_, params, ret_ty, None, sym("base"));
    if r.is_none() {
        None
    } else {
        cons(nth(0, r), xa_be_leaf_ub_tag_list(xa_air_fn_params(fn_), nth(3, r)))
    }
}

/// Unified AIR-L leaf pipeline with optional Wave 4A-2 helper splicing (Section 3.1 Step 2) and module static data:
/// when fn contains direct module-local calls/tailcalls, splices the acyclic helper DAG from fn-map into `fn-pre`
/// first, then runs Step 3-4.
pub fn xa_be_leaf_unify_mod_data(fn_: Val, fn_map: Val, cps: Val, cret: Val, mdata: Val) -> Val {
    xa_be_leaf_unify_mod_data_opt(fn_, fn_map, cps, cret, mdata, true)
}

/// The same with the untagging passes enabled only when untag-p.
pub fn xa_be_leaf_unify_mod_data_opt(fn_: Val, fn_map: Val, cps: Val, cret: Val, mdata: Val, untag_p: Val) -> Val {
    let fn_pre = xa_be_leaf_splice_helpers(fn_, fn_map);
    if fn_pre.is_none() {
        None
    } else {
        xa_be_leaf_unify_data_opt(fn_pre, cps, cret, mdata, untag_p)
    }
}

/// Backend entry of the unified clone drivers with optional helper splicing and module static data: `(lfn tags wits)` or nil.
pub fn xa_be_leaf_unbox_air_wits_mod_data(fn_: Val, fn_map: Val, params: Val, ret_ty: Val, mdata: Val) -> Val {
    xa_be_leaf_unbox_air_wits_mod_data_opt(fn_, fn_map, params, ret_ty, mdata, true)
}

/// The same with the untagging passes enabled only when untag-p: `(lfn tags wits retry)`, retry non-nil when the
/// replayed script applied an untagging step (R11p, R16, R12, R13), so a backend decline of this clone is retried without
/// them (a clone that qualifies is never compiled twice); retry is 'r9g when the script also has a guarded W2 injection
/// (R9g), the one way untagging can add a bailout and so turn a Tier-1 clone into a Tier-2 one, and 'loopraw when it
/// has a loop-raw R14 step, so the driver also compiles the base variant and keeps the better machine code.
pub fn xa_be_leaf_unbox_air_wits_mod_data_opt(fn_: Val, fn_map: Val, params: Val, ret_ty: Val, mdata: Val, untag_p: Val) -> Val {
    let r = xa_be_leaf_unify_mod_data_opt(fn_, fn_map, params, ret_ty, mdata, untag_p);
    xa_be_leaf_unbox_wits_of(fn_, r)
}

/// Driver view `(lfn tags wits retry [base])` of a unified result r (nil passes through); base is the driver view of the
/// base-variant result r carries as its sixth element, when present.
pub fn xa_be_leaf_unbox_wits_of(fn_: Val, r: Val) -> Val {
    if r.is_none() {
        None
    } else {
        xa_append_fast(
            xa_be_leaf_unbox_wits_1(fn_, r),
            (if pairp(nth(5, r)) { vec![xa_be_leaf_unbox_wits_1(fn_, nth(5, r))] } else { None })
        )
    }
}

/// Driver view `(lfn tags wits retry)` of one unified result r.
pub fn xa_be_leaf_unbox_wits_1(fn_: Val, r: Val) -> Val {
    vec![
        nth(0, r),
        xa_be_leaf_ub_tag_list(xa_air_fn_params(fn_), nth(3, r)),
        nth(4, r),
        (if (!(al_truthy(&(xa_be_leaf_ub_untag_script_p(nth(2, r)))))) { None } else { (if al_truthy(&(xa_be_leaf_ub_rule_in_p(nth(2, r), sym("r14")))) { sym("loopraw") } else { (if al_truthy(&(xa_be_leaf_ub_rule_in_p(nth(2, r), sym("r9g")))) { sym("r9g") } else { true }) }) })
    ]
}

/// Retry marker of a driver attempt on driver view u: `('loopraw . base-view)` for a loop-raw clone (base-view the
/// precomputed base-variant view, or nil to recompute it), else u's retry (nil, t or 'r9g).
pub fn xa_be_leaf_u_retry(u: Val) -> Val {
    if (!pairp(u)) {
        None
    } else if al_eq(nth(3, u), sym("loopraw")) {
        cons(sym("loopraw"), nth(4, u))
    } else {
        nth(3, u)
    }
}

/// True when retry marker m names a loop-raw clone.
pub fn xa_be_leaf_loopraw_retry_p(m: Val) -> Val {
    (pairp(m) && al_eq(head(m), sym("loopraw")))
}

/// Machine-level choice between a loop-raw clone a and the base-variant clone b (each `#(leaf-clone fast desc tier
/// ...)`, or a non-vector for a decline): a only when it is a clone of no higher tier whose fast body has a strictly
/// lower loop-weighted machine cost (`xa-be-leaf-mc-cost`), so the loop-raw variant never makes an export worse.
/// Target td with the test-only `"leaf-force-loopraw"` tag keeps any loop-raw clone a (live tests of rejected clones).
pub fn xa_be_leaf_pick_loopraw_td(a: Val, b: Val, td: Val) -> Val {
    if (vecp(a) && pairp(td) && al_truthy(&(xa_tgt_impl_has_p(nth(7, td), "leaf-force-loopraw")))) {
        a
    } else {
        xa_be_leaf_pick_loopraw(a, b)
    }
}

pub fn xa_be_leaf_pick_loopraw(a: Val, b: Val) -> Val {
    if (!vecp(a)) {
        b
    } else if (!vecp(b)) {
        a
    } else if ((a[3] <= b[3]) && (xa_be_leaf_mc_cost(a[1]) < xa_be_leaf_mc_cost(b[1]))) {
        a
    } else {
        b
    }
}

/// Loop-weighted machine cost of a fast body (x86-64 or AArch64 instruction list): every instruction counts 1 and 16
/// inside a loop, a span from a label to a later branch back to it (labels are `(0 name)` or `(lbl name)` items).
pub fn xa_be_leaf_mc_cost(is: Val) -> Val {
    let v = xa_air_list_to_vec(is);
    xa_be_leaf_mc_cost_at(v, 0, v.len(), xa_be_leaf_mc_loops(v, 0, v.len(), HashMap::new(), None), 0)
}

/// True when instruction x is a label item.
pub fn xa_be_leaf_mc_lbl_p(x: Val) -> Val {
    (
        pairp(x) &&
        (((head(x) == 0) || al_eq(head(x), sym("lbl"))) && (pairp(tail(x)) && stringp(nth(1, x))))
    )
}

/// Loop spans `(start . end)` of v: a non-label item at i whose last operand names a label already seen at j < i.
pub fn xa_be_leaf_mc_loops(v: Val, i: Val, n: Val, seen: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let x = al_vec_ref(v, i);
        let lp = xa_be_leaf_mc_lbl_p(x);
        let tl = (if (pairp(x) && (!al_truthy(&(lp)))) { xa_be_leaf_mc_last(x) } else { None });
        let j = (if stringp(tl) { seen.get(tl) } else { None });
        xa_be_leaf_mc_loops(v, al_wrap((i + 1)), n, (if al_truthy(&(lp)) { map_put(seen, nth(1, x), i) } else { seen }), (if j.is_none() { acc } else { cons(cons(j, i), acc) }))
    }
}

/// Last element of list x.
pub fn xa_be_leaf_mc_last(x: Val) -> Val {
    if tail(x).is_none() {
        head(x)
    } else {
        xa_be_leaf_mc_last(tail(x))
    }
}

/// Sum of item costs of v from i: labels 0, items inside a loop span 16, others 1.
pub fn xa_be_leaf_mc_cost_at(v: Val, i: Val, n: Val, spans: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_be_leaf_mc_cost_at(v, al_wrap((i + 1)), n, spans, al_wrap((acc + (if al_truthy(&(xa_be_leaf_mc_lbl_p(al_vec_ref(v, i)))) { 0 } else { (if al_truthy(&(xa_be_leaf_mc_in_span_p(i, spans))) { 16 } else { 1 }) }))))
    }
}

/// True when position i lies in one of spans.
pub fn xa_be_leaf_mc_in_span_p(i: Val, spans: Val) -> Val {
    if spans.is_none() {
        None
    } else if ((i >= head(head(spans))) && (i <= tail(head(spans)))) {
        true
    } else {
        xa_be_leaf_mc_in_span_p(i, tail(spans))
    }
}

/// True when script sc holds a step of rule.
pub fn xa_be_leaf_ub_rule_in_p(sc: Val, rule: Val) -> Val {
    if sc.is_none() {
        None
    } else if al_eq(nth(1, head(sc)), rule) {
        true
    } else {
        xa_be_leaf_ub_rule_in_p(tail(sc), rule)
    }
}

/// True when script sc holds an R11p, R12 or R13 step.
pub fn xa_be_leaf_ub_untag_script_p(sc: Val) -> Val {
    if sc.is_none() {
        None
    } else if al_truthy(&({
        let __xar_case_k = nth(1, head(sc));
        if __xar_case_k == sym("r11p") || __xar_case_k == sym("r12") || __xar_case_k == sym("r12g") || __xar_case_k == sym("r13") || __xar_case_k == sym("r14") || __xar_case_k == sym("r16") {
            true
        } else {
            None
        }
    })) {
        true
    } else {
        xa_be_leaf_ub_untag_script_p(tail(sc))
    }
}

/// True when tags only use the representations the shared legacy (freestanding) leaf entries pack identically.
pub fn xa_be_leaf_legacy_tags_p(tags: Val) -> Val {
    if tags.is_none() {
        true
    } else if al_truthy(&({
        let tg = head(tags);
        (
            (tg == "tagged-61-signed") ||
            (
                (tg == "tagged-60-unsigned") ||
                ((tg == "raw-i32") || ((tg == "raw-u32") || (tg == "raw-f64")))
            )
        )
    })) {
        xa_be_leaf_legacy_tags_p(tail(tags))
    } else {
        None
    }
}

/// Entry-packing view of C parameters under representation tags: `raw-u64-mod` -> "leaf-raw64" (no check, raw
/// register), `raw-bool` -> "leaf-rawbool" (`zext(low8 != 0)`), `tagged-56-ptr` -> "leaf-ptr56" (`x >> 56 == 0`, `shl 3`),
/// `raw-ptr56` -> "leaf-rawptr56" (`x >> 56 == 0`, raw register); every other parameter keeps its C type.
pub fn xa_be_leaf_entry_params(params: Val, tags: Val) -> Val {
    xa_be_leaf_entry_params_acc(params, tags, None)
}

pub fn xa_be_leaf_entry_params_acc(params: Val, tags: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        let tg = (if pairp(tags) { head(tags) } else { None });
        let nm = (if pairp(head(params)) { head(head(params)) } else { "p" });
        xa_be_leaf_entry_params_acc(tail(params), (if pairp(tags) { tail(tags) } else { None }), cons(
            (if (tg == "raw-u64-mod") { cons(nm, "leaf-raw64") } else { (if (tg == "raw-bool") { cons(nm, "leaf-rawbool") } else { (if (tg == "tagged-56-ptr") { cons(nm, "leaf-ptr56") } else { (if (tg == "raw-ptr56") { cons(nm, "leaf-rawptr56") } else { head(params) }) }) }) }),
            acc
        ))
    }
}

/// True when entry-packed parameter type fty holds a tagged fixnum after packing.
pub fn xa_be_leaf_tagged_fty_p(fty: Val) -> Val {
    al_or(xa_be_x64_leaf_int_fty_p(fty), || (fty == "leaf-ptr56"))
}

/// MIR return-conversion selector of a unified clone: none (`"raw"`) for the uniform `i64`, `"f64"` for `f64`.
pub fn xa_be_leaf_clone_ret_ty(lfn: Val) -> Val {
    if (xa_air_fn_rets(lfn) == vec!["f64"]) {
        "f64"
    } else {
        "raw"
    }
}

