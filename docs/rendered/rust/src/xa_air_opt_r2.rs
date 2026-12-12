// [Alien pure view (rust) | 105 fns, 0 structs | 0 effectful]
// effects: pmap=1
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

/// Same-block `l.select` CSE and pure `i64`/`b1` def-near-use sinking.
// local
fn xa_air_r2ss_cmp_p(op: Val) -> Val {
    (
        (op == "l.lt") ||
        (
            (op == "l.le") ||
            (
                (op == "l.gt") ||
                ((op == "l.ge") || ((op == "l.eq") || ((op == "l.ne") || ((op == "l.ult") || (op == "l.ule")))))
            )
        )
    )
}

// local
fn xa_air_r2ss_count_sels(insts: Vec<Val>, i: i64, n: i64, ns: i64) -> i64 {
    if (i >= n) {
        ns
    } else {
        let ins = al_vec_ref(insts, i);
        let ds = xa_air_inst_dsts(ins);
        let hit = (
            (xa_air_inst_op(ins).to_string() == "l.select") &&
            (pairp(ds) && (tail(ds).is_none() && (xa_air_v_dst_type(head(ds)).to_string() == "i64")))
        );
        xa_air_r2ss_count_sels(insts, al_wrap((i + 1)), n, (if al_truthy(&(hit)) { al_wrap((ns + 1)) } else { ns }))
    }
}

// local
fn xa_air_r2ss_op_key(o: Val) -> Val {
    let tg = xa_air_v_op_tag(o);
    if al_eq(tg, sym("var")) {
        concat("v:", xa_air_v_op_arg1(o))
    } else if al_eq(tg, sym("imm-i")) {
        concat("i:", number_to_string(xa_air_v_op_arg1(o)))
    } else {
        None
    }
}

// local
fn xa_air_r2ss_cse_sel(insts: Vec<Val>, i: i64, n: i64, seen: Val, sub_m: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![(if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { insts }), sub_m, chg]
    } else {
        let ins0 = al_vec_ref(insts, i);
        let ins = if (sub_m.len() == 0) {
            ins0
        } else {
            xa_air_mk_inst(
                xa_air_inst_dsts(ins0),
                xa_air_inst_op(ins0),
                xa_air_opt_subst_ops(xa_air_inst_args(ins0), sub_m, None),
                xa_air_inst_facts(ins0),
                xa_air_inst_src(ins0),
                xa_air_inst_attrs(ins0)
            )
        };
        let op = xa_air_inst_op(ins).to_string();
        let as_ = xa_air_inst_args(ins);
        let ds = xa_air_inst_dsts(ins);
        if ((op == "l.select") &&
            pairp(ds) &&
            tail(ds).is_none() &&
            (xa_list_len(as_) == 3) &&
            xa_air_inst_facts(ins).is_none() &&
            xa_air_inst_attrs(ins).is_none()) {
            let k0 = xa_air_r2ss_op_key(nth(0, as_));
            let k1 = xa_air_r2ss_op_key(nth(1, as_));
            let k2 = xa_air_r2ss_op_key(nth(2, as_));
            if (k0.is_none() || k1.is_none() || k2.is_none()) {
                xa_air_r2ss_cse_sel(insts, al_wrap((i + 1)), n, seen, sub_m, cons(ins, acc), chg)
            } else {
                let sk = concat(xa_air_v_dst_type(head(ds)).to_string(), concat("|", concat(k0, concat("|", concat(k1, concat("|", k2))))));
                let hit = seen.get(sk);
                if (!hit.is_none()) {
                    xa_air_r2ss_cse_sel(insts, al_wrap((i + 1)), n, seen, map_put(sub_m, xa_air_v_dst_name(head(ds)), vec![sym("var"), hit]), acc, true)
                } else {
                    xa_air_r2ss_cse_sel(insts, al_wrap((i + 1)), n, map_put(seen, sk, xa_air_v_dst_name(head(ds))), sub_m, cons(ins, acc), chg)
                }
            }
        } else {
            xa_air_r2ss_cse_sel(insts, al_wrap((i + 1)), n, seen, sub_m, cons(ins, acc), chg)
        }
    }
}

/// Pure non-pointer scalar ops eligible for same-block & NCA def-near-use sinking.
pub fn xa_air_r2ss_pure_sink_p(op: Val, dty: Val) -> Val {
    if ((dty == "i64") || (dty == "b1")) {
        al_or(
            xa_air_r2ss_cmp_p(op),
            || (
                (op == "l.sub") ||
                ((op == "l.add") || ((op == "l.sar") || ((op == "l.shl") || (op == "l.select"))))
            )
        )
    } else {
        None
    }
}

/// Non-safepoint non-call ops that only need their own operand deps flushed (everything else flushes all pending defs).
// local
fn xa_air_r2ss_no_barrier_p(op: Val) -> Val {
    (
        (op == "l.storex") ||
        (
            (op == "l.store") ||
            (
                (op == "l.loadx") ||
                (
                    (op == "l.load") ||
                    (
                        (op == "l.trunc") ||
                        (
                            (op == "l.sext") ||
                            (
                                (op == "l.zext") ||
                                (
                                    (op == "l.mul") ||
                                    (
                                        (op == "l.and") ||
                                        ((op == "l.or") || ((op == "l.xor") || ((op == "l.shl") || (op == "l.sar"))))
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

/// Sink pure `i64`/`b1` defs right before their first use in the same block; flush all pending defs at any call/safepoint.
/// Fail-closed: if the worklist fuel ever runs out (unreachable on acyclic SSA), return original `insts` unchanged.
// local
fn xa_air_r2ss_sink_scan(insts: Vec<Val>, i: i64, n: i64, pend_m: Val, order: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        let tail_2 = xa_air_r2ss_flush_ord(reverse(order), pend_m, acc);
        if tail_2.is_none() {
            cons(insts, None)
        } else {
            cons((if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(tail_2)) } else { insts }), chg)
        }
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let ds = xa_air_inst_dsts(ins);
        let as_ = xa_air_inst_args(ins);
        let one = (pairp(ds) && tail(ds).is_none());
        let dn = (if al_truthy(&(one)) { xa_air_v_dst_name(head(ds)) } else { None });
        let dty = (if al_truthy(&(one)) { xa_air_v_dst_type(head(ds)).to_string() } else { "" });
        if (al_truthy(&(one)) &&
            al_truthy(&(xa_air_r2ss_pure_sink_p(op, dty))) &&
            xa_air_inst_facts(ins).is_none() &&
            xa_air_inst_attrs(ins).is_none()) {
            xa_air_r2ss_sink_scan(insts, al_wrap((i + 1)), n, map_put(pend_m, dn, ins), cons(dn, order), acc, chg)
        } else if ((!al_truthy(&(xa_air_r2ss_no_barrier_p(op)))) ||
            (!xa_air_inst_facts(ins).is_none()) ||
            (!xa_air_inst_attrs(ins).is_none())) {
            let acc1 = xa_air_r2ss_flush_ord(reverse(order), pend_m, acc);
            if acc1.is_none() {
                cons(insts, None)
            } else {
                xa_air_r2ss_sink_scan(insts, al_wrap((i + 1)), n, HashMap::new(), None, cons(ins, acc1), chg)
            }
        } else {
            let fl = xa_air_r2ss_emit_deps(as_, pend_m, acc, None, al_wrap((al_wrap((4 * pend_m.len())) + 64)));
            if fl.is_none() {
                cons(insts, None)
            } else {
                xa_air_r2ss_sink_scan(insts, al_wrap((i + 1)), n, nth(1, fl), order, cons(ins, nth(0, fl)), (if al_truthy(&(chg)) { chg } else { nth(2, fl) }))
            }
        }
    }
}

/// Emit all pending defs needed by `wl` in dependency order; returns `nil` if fuel is exhausted (fail-closed).
// local
fn xa_air_r2ss_emit_deps(wl: Val, pm: Val, acc: Val, did: Val, fuel: i64) -> Val {
    if wl.is_none() {
        vec![acc, pm, did]
    } else if (fuel <= 0) {
        None
    } else {
        let item = head(wl);
        let rest = tail(wl);
        if (pairp(item) && al_eq(head(item), sym("emit"))) {
            let vn = tail(item);
            if pm.contains_key(vn) {
                xa_air_r2ss_emit_deps(rest, map_del(pm, vn), cons(pm.get(vn), acc), true, al_wrap((fuel - 1)))
            } else {
                xa_air_r2ss_emit_deps(rest, pm, acc, did, fuel)
            }
        } else if (pairp(item) && al_eq(xa_air_v_op_tag(item), sym("var"))) {
            let vn = xa_air_v_op_arg1(item);
            if pm.contains_key(vn) {
                let pi = pm.get(vn);
                xa_air_r2ss_emit_deps(xa_append_fast(xa_air_inst_args(pi), cons(cons(sym("emit"), vn), rest)), pm, acc, did, al_wrap((fuel - 1)))
            } else {
                xa_air_r2ss_emit_deps(rest, pm, acc, did, fuel)
            }
        } else {
            xa_air_r2ss_emit_deps(rest, pm, acc, did, fuel)
        }
    }
}

// local
fn xa_air_r2ss_flush_ord(ks: Val, pm: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let vn = head(ks);
        if pm.contains_key(vn) {
            let r = xa_air_r2ss_emit_deps(vec![vec![sym("var"), vn]], pm, acc, None, al_wrap((al_wrap((4 * pm.len())) + 64)));
            if r.is_none() {
                None
            } else {
                xa_air_r2ss_flush_ord(tail(ks), nth(1, r), nth(0, r))
            }
        } else {
            xa_air_r2ss_flush_ord(tail(ks), pm, acc)
        }
    }
}

// local
fn xa_air_r2ss_blks(blocks: Vec<Val>, b: i64, nb: i64, sub_m: Val, acc: Val, chg: Val) -> Val {
    if (b >= nb) {
        vec![xa_air_list_to_vec(reverse(acc)), sub_m, chg]
    } else {
        let blk = al_vec_ref(blocks, b);
        let iv = xa_air_blk_insts(blk);
        let ni = iv.len();
        if (xa_air_r2ss_count_sels(iv, 0, ni, 0) < 3) {
            xa_air_r2ss_blks(blocks, al_wrap((b + 1)), nb, sub_m, cons(blk, acc), chg)
        } else {
            let cr = xa_air_r2ss_cse_sel(iv, 0, ni, HashMap::new(), HashMap::new(), None, None);
            let sr = xa_air_r2ss_sink_scan(nth(0, cr), 0, (nth(0, cr)).len(), HashMap::new(), None, None, None);
            let bchg = al_or(nth(2, cr), || tail(sr));
            let nblk = if al_truthy(&(bchg)) {
                xa_air_mk_blk(
                    b,
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    head(sr),
                    xa_air_blk_term(blk),
                    xa_air_blk_attrs(blk)
                )
            } else {
                blk
            };
            let sm1 = if ((nth(1, cr)).len() == 0) {
                sub_m
            } else {
                xa_air_r2m_merge_map(map_keys(nth(1, cr)), nth(1, cr), sub_m)
            };
            xa_air_r2ss_blks(blocks, al_wrap((b + 1)), nb, sm1, cons(nblk, acc), (if al_truthy(&(chg)) { chg } else { bchg }))
        }
    }
}

/// Runs R2 typed-vector/counted-loop cleanups, GC-safe commutative GVN, and same-block `l.select` CSE + sinking.
pub fn xa_air_opt_r2_sched_sel_fn(fn_: Val) -> Val {
    let fn0 = xa_air_opt_r2_gvn_fn(xa_air_opt_r2_tvec_clean_fn(fn_));
    if ((!al_truthy(&(xa_air_opt_loop_enabled_p(fn0)))) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(fn0), "ffi-export")))) {
        fn0
    } else {
        let blocks = xa_air_fn_blocks(fn0);
        let nb = blocks.len();
        let r = xa_air_r2ss_blks(blocks, 0, nb, HashMap::new(), None, None);
        if (!(al_truthy(&(nth(2, r))))) {
            fn0
        } else {
            let blks1 = nth(0, r);
            let sm = nth(1, r);
            if ((sm.len() > 0) && (!(al_truthy(&(xa_air_r2u_facts_clean_p(fn0, blocks, sm)))))) {
                fn0
            } else {
                let blks2 = (if (sm.len() == 0) { blks1 } else { xa_air_opt_apply_subst_blks(blks1, 0, nb, sm, None) });
                xa_air_opt_rebuild_fn(fn0, blks2)
            }
        }
    }
}

/// Entry-invariant branch unswitching for compact (`nb <= 24`) self-recursive functions.
// local
fn xa_air_r2us_find_pred(blocks: Vec<Val>, b: i64, nb: i64, b0_defs: Val, cnt_m: Val, best: Val) -> Val {
    if (b >= nb) {
        best
    } else {
        let iv = xa_air_blk_insts(al_vec_ref(blocks, b));
        let r = xa_air_r2us_scan_insts(iv, 0, iv.len(), b0_defs, cnt_m, best);
        xa_air_r2us_find_pred(blocks, al_wrap((b + 1)), nb, b0_defs, head(r), tail(r))
    }
}

// local
fn xa_air_r2us_scan_insts(insts: Vec<Val>, i: i64, n: i64, b0_defs: Val, cnt_m: Val, best: Val) -> Val {
    if (i >= n) {
        cons(cnt_m, best)
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let as_ = xa_air_inst_args(ins);
        let ok = if ((op == "l.ge") || (op == "l.eq")) {
            if (xa_list_len(as_) == 2) {
                if al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) {
                    if b0_defs.contains_key(xa_air_v_op_arg1(nth(0, as_))) {
                        if al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) {
                            xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, as_)))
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
        if (!al_truthy(&(ok))) {
            xa_air_r2us_scan_insts(insts, al_wrap((i + 1)), n, b0_defs, cnt_m, best)
        } else {
            let k = concat(op, concat(":", concat(xa_air_v_op_arg1(nth(0, as_)), concat(":", number_to_string(xa_air_v_op_arg1(nth(1, as_)))))));
            let nc = {
                let o = cnt_m.get(k);
                if o.is_none() {
                    1
                } else {
                    al_wrap((o + 1))
                }
            };
            let nbest = if ((nc >= 2) && (best.is_none() || (nc > nth(0, best)))) {
                vec![nc, op, xa_air_v_op_arg1(nth(0, as_)), xa_air_v_op_arg1(nth(1, as_))]
            } else {
                best
            };
            xa_air_r2us_scan_insts(insts, al_wrap((i + 1)), n, b0_defs, map_put(cnt_m, k, nc), nbest)
        }
    }
}

// local
fn xa_air_r2us_has_selfcall(blocks: Vec<Val>, b: i64, nb: i64, fname: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let iv = xa_air_blk_insts(al_vec_ref(blocks, b));
        let n = iv.len();
        if al_truthy(&(xa_air_r2us_sc_insts(iv, 0, n, fname))) {
            true
        } else {
            xa_air_r2us_has_selfcall(blocks, al_wrap((b + 1)), nb, fname)
        }
    }
}

// local
fn xa_air_r2us_sc_insts(insts: Vec<Val>, i: i64, n: i64, fname: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let as_ = xa_air_inst_args(ins);
        if (((op == "call") || (op == "call.u")) &&
            pairp(as_) &&
            al_eq(xa_air_v_op_tag(head(as_)), sym("imm-sym")) &&
            (xa_air_v_op_arg1(head(as_)).to_string() == fname)) {
            true
        } else {
            xa_air_r2us_sc_insts(insts, al_wrap((i + 1)), n, fname)
        }
    }
}

// local
fn xa_air_r2us_fold_insts(insts: Vec<Val>, i: i64, n: i64, pop: Val, pvar: Val, pval: i64, truth: i64, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let as_ = xa_air_inst_args(ins);
        let ds = xa_air_inst_dsts(ins);
        let hit = (
            (op == pop) &&
            (
                pairp(ds) &&
                (
                    tail(ds).is_none() &&
                    (
                        (xa_list_len(as_) == 2) &&
                        (
                            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) &&
                            (
                                (xa_air_v_op_arg1(nth(0, as_)) == pvar) &&
                                (al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) && (xa_air_v_op_arg1(nth(1, as_)) == pval))
                            )
                        )
                    )
                )
            )
        );
        let nins = if al_truthy(&(hit)) {
            xa_air_mk_inst(
                ds,
                "l.eq",
                if (truth == 1) {
                    vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 0]]
                } else {
                    vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 1]]
                },
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            )
        } else {
            ins
        };
        xa_air_r2us_fold_insts(insts, al_wrap((i + 1)), n, pop, pvar, pval, truth, cons(nins, acc))
    }
}

// local
fn xa_air_r2us_clone_rest(blocks: Vec<Val>, b: i64, nb: i64, vren: Val, bset_n: Val, sfx: Val, pop: Val, pvar: Val, pval: i64, acc: Val) -> Val {
    if (b >= nb) {
        reverse(acc)
    } else {
        let blk = al_vec_ref(blocks, b);
        let bn = concat(xa_air_blk_name(blk).to_string(), sfx);
        let nps = xa_air_r2u_ren_dsts(xa_air_blk_params(blk), vren, None);
        let is0 = xa_air_r2us_fold_insts(xa_air_blk_insts(blk), 0, xa_air_blk_insts(blk).len(), pop, pvar, pval, 1, None);
        let nis = xa_air_r2u_ren_insts(is0, 0, is0.len(), vren, bset_n, "", "", sfx, None);
        let tm = xa_air_blk_term(blk);
        let ntm = if tm.is_none() {
            None
        } else {
            xa_air_mk_term(
                xa_air_term_op(tm),
                xa_air_r2u_ren_ops(xa_air_term_args(tm), vren, bset_n, "", "", sfx, None),
                xa_air_term_src(tm),
                xa_air_term_attrs(tm)
            )
        };
        xa_air_r2us_clone_rest(blocks, al_wrap((b + 1)), nb, vren, bset_n, sfx, pop, pvar, pval, cons(xa_air_mk_blk(-1, bn, nps, nis, ntm, xa_air_blk_attrs(blk)), acc))
    }
}

// local
fn xa_air_r2us_fold_false(blocks: Vec<Val>, b: i64, nb: i64, pop: Val, pvar: Val, pval: i64, acc: Val) -> Val {
    if (b >= nb) {
        reverse(acc)
    } else {
        let blk = al_vec_ref(blocks, b);
        let nis = xa_air_r2us_fold_insts(xa_air_blk_insts(blk), 0, xa_air_blk_insts(blk).len(), pop, pvar, pval, 0, None);
        xa_air_r2us_fold_false(blocks, al_wrap((b + 1)), nb, pop, pvar, pval, cons(
            xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                nis,
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            ),
            acc
        ))
    }
}

// local
fn xa_air_r2us_dset(blocks: Vec<Val>, b: i64, nb: i64, dset: Val, bset_n: Val) -> Val {
    if (b >= nb) {
        cons(dset, bset_n)
    } else {
        let blk = al_vec_ref(blocks, b);
        let iv = xa_air_blk_insts(blk);
        let d1 = xa_air_opt_loop_dset(xa_air_blk_params(blk), xa_air_opt_loop_dset_insts(iv, 0, iv.len(), dset));
        xa_air_r2us_dset(blocks, al_wrap((b + 1)), nb, d1, map_put(bset_n, xa_air_blk_name(blk).to_string(), true))
    }
}

/// Check whether `pvar` is `i64` and (`pop == "l.eq"` or `pop == "l.ge"` with `(range _ hi)` where `pval == hi * 8`),
/// proving `pvar == pval` identically on the true arm!
// local
fn xa_air_r2us_exact_const_p(pop: Val, pvar: Val, pval: i64, b0: Val, vt: Val) -> Val {
    if ((xa_air_v_val_type(pvar, vt)).to_string() == "i64") {
        (if (pop == "l.eq") { true } else { (if (pop == "l.ge") { {
            let iv = xa_air_blk_insts(b0);
            let n = iv.len();
            xa_air_r2us_hi_match_p(iv, 0, n, pvar, pval, vt)
        } } else { None }) })
    } else {
        None
    }
}

// local
fn xa_air_r2us_hi_match_p(insts: Vec<Val>, i: i64, n: i64, pvar: Val, pval: i64, vt: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = al_vec_ref(insts, i);
        let ds = xa_air_inst_dsts(ins);
        let as_ = xa_air_inst_args(ins);
        if (pairp(ds) &&
            tail(ds).is_none() &&
            (xa_air_v_dst_name(head(ds)) == pvar) &&
            (xa_air_inst_op(ins).to_string() == "l.val.bits") &&
            pairp(as_) &&
            al_eq(xa_air_v_op_tag(head(as_)), sym("var"))) {
            let fs = xa_air_v_val_facts(xa_air_v_op_arg1(head(as_)), vt);
            let rg = if al_truthy(&(xa_air_opt_tags_has_p(fs, "fix"))) {
                xa_air_opt_bw_range_fact(fs)
            } else {
                None
            };
            if (!rg.is_none()) {
                (if al_truthy(&(xa_air_s3_fixnum_p(tail(rg)))) { ((tail(rg) * 8) == pval) } else { None })
            } else {
                None
            }
        } else {
            xa_air_r2us_hi_match_p(insts, al_wrap((i + 1)), n, pvar, pval, vt)
        }
    }
}

/// Also propagate `pvar == pval` through pure `b0` derived defs (`l.sar pvar 3`, `l.add pvar k`, `l.sub pvar k`) on the true arm!
// local
fn xa_air_r2us_b0_const_map(insts: Vec<Val>, i: i64, n: i64, sm: Val) -> Val {
    if (i >= n) {
        sm
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let ds = xa_air_inst_dsts(ins);
        let as_ = xa_air_inst_args(ins);
        let one = (
            pairp(ds) &&
            (
                tail(ds).is_none() &&
                (
                    (xa_list_len(as_) == 2) &&
                    (xa_air_inst_facts(ins).is_none() && xa_air_inst_attrs(ins).is_none())
                )
            )
        );
        let dn = (if al_truthy(&(one)) { xa_air_v_dst_name(head(ds)) } else { "" });
        let a0 = if al_truthy(&(one)) {
            {
                let o = nth(0, as_);
                if al_eq(xa_air_v_op_tag(o), sym("imm-i")) {
                    xa_air_v_op_arg1(o)
                } else if (al_eq(xa_air_v_op_tag(o), sym("var")) && sm.contains_key(xa_air_v_op_arg1(o))) {
                    xa_air_v_op_arg1(sm.get(xa_air_v_op_arg1(o)))
                } else {
                    None
                }
            }
        } else {
            None
        };
        let a1 = if al_truthy(&(one)) {
            {
                let o = nth(1, as_);
                if al_eq(xa_air_v_op_tag(o), sym("imm-i")) {
                    xa_air_v_op_arg1(o)
                } else if (al_eq(xa_air_v_op_tag(o), sym("var")) && sm.contains_key(xa_air_v_op_arg1(o))) {
                    xa_air_v_op_arg1(sm.get(xa_air_v_op_arg1(o)))
                } else {
                    None
                }
            }
        } else {
            None
        };
        let kv = (if (a0.is_none() ||
            a1.is_none() ||
            (!al_truthy(&(xa_air_s3_fixnum_p(a0)))) ||
            (!al_truthy(&(xa_air_s3_fixnum_p(a1))))) { None } else { (if ((op == "l.sar") && (a1 >= 0) && (a1 <= 30)) { xa_air_dp_sar_exact(a0, a1) } else { (if ((op == "l.add") &&
            (a0 >= -1000000000) &&
            (a0 <= 1000000000) &&
            (a1 >= -1000000000) &&
            (a1 <= 1000000000)) { (a0 + a1) } else { (if ((op == "l.sub") &&
            (a0 >= -1000000000) &&
            (a0 <= 1000000000) &&
            (a1 >= -1000000000) &&
            (a1 <= 1000000000)) { (a0 - a1) } else { None }) }) }) });
        xa_air_r2us_b0_const_map(insts, al_wrap((i + 1)), n, (if kv.is_none() { sm } else { map_put(sm, dn, vec![sym("imm-i"), kv]) }))
    }
}

// local
fn xa_air_r2us_sub_blks(blks: Val, sm: Val, acc: Val) -> Val {
    if blks.is_none() {
        reverse(acc)
    } else {
        let blk = head(blks);
        let iv = xa_air_blk_insts(blk);
        let tm = xa_air_blk_term(blk);
        let ni = xa_air_r2rl_sub_insts(iv, sm);
        let nt = if tm.is_none() {
            None
        } else {
            xa_air_mk_term(
                xa_air_term_op(tm),
                xa_air_opt_subst_ops(xa_air_term_args(tm), sm, None),
                xa_air_term_src(tm),
                xa_air_term_attrs(tm)
            )
        };
        xa_air_r2us_sub_blks(tail(blks), sm, cons(
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                ni,
                nt,
                xa_air_blk_attrs(blk)
            ),
            acc
        ))
    }
}

/// Allow `nb <= 96` when the folded true arm eliminates self-calls and stays compact (`nb1 <= nb + 32`, e.g. `c == 7` frameless leaf!).
pub fn xa_air_opt_r2_unswitch_leaf_fn(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    let at = xa_air_fn_attrs(fn_);
    if ((!al_truthy(&(xa_air_opt_loop_enabled_p(fn_)))) ||
        al_truthy(&(xa_air_v_has_attr_p(at, "opt-size"))) ||
        al_truthy(&(xa_air_v_has_attr_p(at, "wproof-body"))) ||
        (nb < 4) ||
        (nb > 96) ||
        al_truthy(&(xa_air_opt_has_handler_p(blocks, 0, nb))) ||
        (!(al_truthy(&(xa_air_r2us_has_selfcall(blocks, 1, nb, xa_air_fn_name(fn_).to_string())))))) {
        fn_
    } else {
        let b0 = blocks[0];
        let tm0 = xa_air_blk_term(b0);
        let top0 = (if tm0.is_none() { "" } else { xa_air_term_op(tm0).to_string() });
        if ((!((top0 == "jump") || (top0 == "br"))) ||
            (!xa_air_term_attrs(tm0).is_none()) ||
            al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(b0), "loop-header")))) {
            fn_
        } else {
            let b0_defs = xa_air_opt_loop_dset(
                xa_air_blk_params(b0),
                xa_air_opt_loop_dset_insts(xa_air_blk_insts(b0), 0, xa_air_blk_insts(b0).len(), HashMap::new())
            );
            let best = xa_air_r2us_find_pred(blocks, 1, nb, b0_defs, HashMap::new(), None);
            if best.is_none() {
                fn_
            } else {
                let pop = nth(1, best);
                let pvar = nth(2, best);
                let pval = nth(3, best);
                let vt = xa_air_fn_valtbl(fn_);
                let bi = xa_air_fn_blkidx(fn_);
                let cnm = xa_air_opt_loop_fresh_blk("_r2us_c", "", 0, vt, HashMap::new());
                let b0f_nm = xa_air_opt_loop_fresh_blk("us_f0_", "", 0, bi, HashMap::new());
                let b0t_nm = xa_air_opt_loop_fresh_blk("us_t0_", "", 0, bi, map_put(HashMap::new(), b0f_nm, true));
                let db = xa_air_r2us_dset(blocks, 1, nb, HashMap::new(), HashMap::new());
                let bset_n = tail(db);
                let tsm = if al_truthy(&(xa_air_r2us_exact_const_p(pop, pvar, pval, b0, vt))) {
                    xa_air_r2us_b0_const_map(xa_air_blk_insts(b0), 0, xa_air_blk_insts(b0).len(), map_put(HashMap::new(), pvar, vec![sym("imm-i"), pval]))
                } else {
                    HashMap::new()
                };
                if (!(al_truthy(&(xa_air_r2u_facts_clean_p(fn_, blocks, xa_air_r2m_merge_map(map_keys(tsm), tsm, head(db))))))) {
                    fn_
                } else {
                    let vt1 = map_put(vt, cnm, true);
                    let bi1 = map_put(map_put(bi, b0f_nm, true), b0t_nm, true);
                    let sfx = xa_air_r2_pick_sfx("_ust", map_keys(head(db)), map_keys(bset_n), vt1, bi1, 0);
                    let vren = xa_air_r2u_build_vren(map_keys(head(db)), sfx, HashMap::new());
                    let b0_is = xa_air_list_to_vec(
                        xa_append_fast(
                            reverse(xa_air_opt_gvn_prefix(xa_air_blk_insts(b0), 0, xa_air_blk_insts(b0).len(), None)),
                            vec![
                                xa_air_mk_inst(
                                    vec![vec![cnm, "b1"]],
                                    pop,
                                    vec![vec![sym("var"), pvar], vec![sym("imm-i"), pval]],
                                    None,
                                    None,
                                    None
                                )
                            ]
                        )
                    );
                    let f_blks = xa_air_r2us_fold_false(blocks, 1, nb, pop, pvar, pval, None);
                    let t_blks0 = xa_air_r2us_clone_rest(blocks, 1, nb, vren, bset_n, sfx, pop, pvar, pval, None);
                    let t_blks = (if (tsm.len() > 0) { xa_air_r2us_sub_blks(t_blks0, tsm, None) } else { t_blks0 });
                    let all_blks = if (top0 == "jump") {
                        {
                            let t_ref = head(xa_air_term_args(tm0));
                            let t_ref_cl = vec![sym("blk-ref"), concat(xa_air_v_op_arg1(t_ref).to_string(), sfx), nth(2, t_ref)];
                            let nb0 = xa_air_mk_blk(
                                0,
                                xa_air_blk_name(b0),
                                xa_air_blk_params(b0),
                                b0_is,
                                xa_air_mk_term("br", vec![vec![sym("var"), cnm], t_ref_cl, t_ref], xa_air_term_src(tm0), None),
                                xa_air_blk_attrs(b0)
                            );
                            cons(nb0, xa_append_fast(f_blks, t_blks))
                        }
                    } else {
                        {
                            let nb0 = xa_air_mk_blk(
                                0,
                                xa_air_blk_name(b0),
                                xa_air_blk_params(b0),
                                b0_is,
                                xa_air_mk_term(
                                    "br",
                                    vec![vec![sym("var"), cnm], vec![sym("blk-ref"), b0t_nm, None], vec![sym("blk-ref"), b0f_nm, None]],
                                    xa_air_term_src(tm0),
                                    None
                                ),
                                xa_air_blk_attrs(b0)
                            );
                            let b0f = xa_air_mk_blk(-1, b0f_nm, None, xa_air_list_to_vec(None), tm0, None);
                            let b0t = xa_air_mk_blk(
                                -1,
                                b0t_nm,
                                None,
                                xa_air_list_to_vec(None),
                                xa_air_mk_term(
                                    "br",
                                    xa_air_r2u_ren_ops(xa_air_term_args(tm0), vren, bset_n, "", "", sfx, None),
                                    xa_air_term_src(tm0),
                                    None
                                ),
                                None
                            );
                            cons(nb0, cons(b0f, cons(b0t, xa_append_fast(f_blks, t_blks))))
                        }
                    };
                    let f1 = xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn(fn_, xa_air_list_to_vec(all_blks)));
                    if ((xa_air_fn_blocks(f1).len() <= al_wrap((nb + 32))) &&
                        (xa_air_r2us_count_calls(xa_air_fn_blocks(f1), 0, xa_air_fn_blocks(f1).len(), xa_air_fn_name(fn_).to_string(), 0) <= xa_air_r2us_count_calls(blocks, 0, nb, xa_air_fn_name(fn_).to_string(), 0))) {
                        f1
                    } else {
                        fn_
                    }
                }
            }
        }
    }
}

/// Correlated-branch jump threading across 0/1-param `(l.eq x K)` join blocks (stops at handlers & `inst-tgts`).
// local
fn xa_air_r2jt_facts(b: i64, blocks: Val, idom: Val, pred_cnt: Val, def_m: Val, inst_tgts: Val, eq_m: Val, ne_m: Val, fuel: i64) -> Val {
    if ((b <= 0) ||
        (fuel <= 0) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "handler"))) ||
        inst_tgts.contains_key((xa_air_blk_name(al_vec_ref(blocks, b))).to_string())) {
        cons(eq_m, ne_m)
    } else {
        let p = idom.get(b);
        if (p.is_none() || (p == b)) {
            cons(eq_m, ne_m)
        } else {
            let pblk = al_vec_ref(blocks, p);
            let bnm = (xa_air_blk_name(al_vec_ref(blocks, b))).to_string();
            let tm = xa_air_blk_term(pblk);
            let tas = if ((pred_cnt.get(b) == 1) && (!tm.is_none()) && (xa_air_term_op(tm).to_string() == "br")) {
                xa_air_term_args(tm)
            } else {
                None
            };
            let ok = (
                (xa_list_len(tas) >= 3) &&
                (
                    al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")) &&
                    (
                        al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref")) &&
                        (
                            al_eq(xa_air_v_op_tag(nth(2, tas)), sym("blk-ref")) &&
                            (!((xa_air_v_op_arg1(nth(1, tas))).to_string() == (xa_air_v_op_arg1(nth(2, tas))).to_string()))
                        )
                    )
                )
            );
            let is_t = (if al_truthy(&(ok)) { ((xa_air_v_op_arg1(nth(1, tas))).to_string() == bnm) } else { None });
            let is_f = (if al_truthy(&(ok)) { ((xa_air_v_op_arg1(nth(2, tas))).to_string() == bnm) } else { None });
            let ci = if (al_truthy(&(is_t)) || al_truthy(&(is_f))) {
                def_m.get(xa_air_v_op_arg1(nth(0, tas)))
            } else {
                None
            };
            let cop = (if ci.is_none() { "" } else { xa_air_inst_op(ci).to_string() });
            let cas = (if ci.is_none() { None } else { xa_air_inst_args(ci) });
            let ceq = if ((cop == "l.eq") || (cop == "l.ne")) {
                if (xa_list_len(cas) == 2) {
                    if al_eq(xa_air_v_op_tag(nth(0, cas)), sym("var")) {
                        if al_eq(xa_air_v_op_tag(nth(1, cas)), sym("imm-i")) {
                            xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, cas)))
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
            let vn = (if al_truthy(&(ceq)) { xa_air_v_op_arg1(nth(0, cas)) } else { None });
            let kv = (if al_truthy(&(ceq)) { xa_air_v_op_arg1(nth(1, cas)) } else { 0 });
            let holds_eq = if al_truthy(&(ceq)) {
                al_or(
                    (if al_truthy(&(is_t)) { (cop == "l.eq") } else { None }),
                    || (if al_truthy(&(is_f)) { (cop == "l.ne") } else { None })
                )
            } else {
                None
            };
            let holds_ne = if al_truthy(&(ceq)) {
                al_or(
                    (if al_truthy(&(is_f)) { (cop == "l.eq") } else { None }),
                    || (if al_truthy(&(is_t)) { (cop == "l.ne") } else { None })
                )
            } else {
                None
            };
            let em1 = if (al_truthy(&(holds_eq)) && (!eq_m.contains_key(vn))) {
                map_put(eq_m, vn, kv)
            } else {
                eq_m
            };
            let nm1 = if al_truthy(&(holds_ne)) {
                map_put(ne_m, concat(vn, concat(":", number_to_string(kv))), true)
            } else {
                ne_m
            };
            xa_air_r2jt_facts(p, blocks, idom, pred_cnt, def_m, inst_tgts, em1, nm1, al_wrap((fuel - 1)))
        }
    }
}

/// Match a 1-instruction `(l.eq x (i K))` + `br` join block `J` (0/1 param; no `inst-tgts`, no `term-attrs`, no facts/escape).
// local
fn xa_air_r2jt_match_join(fn_: Val, jblk: Val, jid: i64, blocks: Val, nb: i64, inst_tgts: Val) -> Val {
    let iv = xa_air_blk_insts(jblk);
    let tm = xa_air_blk_term(jblk);
    let jat = xa_air_blk_attrs(jblk);
    let jps = xa_air_blk_params(jblk);
    if ((!(iv.len() == 1)) ||
        tm.is_none() ||
        (!(xa_air_term_op(tm).to_string() == "br")) ||
        (!xa_air_term_attrs(tm).is_none()) ||
        inst_tgts.contains_key(xa_air_blk_name(jblk).to_string()) ||
        al_truthy(&(xa_air_v_has_attr_p(jat, "handler"))) ||
        al_truthy(&(xa_air_v_has_attr_p(jat, "loop-header"))) ||
        (pairp(jps) && pairp(tail(jps)))) {
        None
    } else {
        let ci = iv[0];
        let ds = xa_air_inst_dsts(ci);
        let cas = xa_air_inst_args(ci);
        let tas = xa_air_term_args(tm);
        let p0 = (if pairp(jps) { xa_air_v_param_name(head(jps)) } else { None });
        let cd = (if (pairp(ds) && tail(ds).is_none()) { xa_air_v_dst_name(head(ds)) } else { None });
        let esc_d = (if cd.is_none() { HashMap::new() } else { (if p0.is_none() { map_put(HashMap::new(), cd, true) } else { map_put(map_put(HashMap::new(), p0, true), cd, true) }) });
        let p0_ok = if (!cd.is_none()) {
            if xa_air_inst_facts(ci).is_none() {
                if al_truthy(&(xa_air_r2jt_attrs_ok_p(xa_air_inst_attrs(ci)))) {
                    if (p0.is_none() ||
                            (!(p0 == if (pairp(cas) && al_eq(xa_air_v_op_tag(nth(0, cas)), sym("var"))) {
                                xa_air_v_op_arg1(nth(0, cas))
                            } else {
                                ""
                            }))) {
                        if al_truthy(&(xa_air_r2u_no_esc(blocks, 0, nb, map_put(HashMap::new(), jid, true), esc_d))) {
                            xa_air_r2u_facts_clean_p(fn_, blocks, esc_d)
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
        if (al_truthy(&(p0_ok)) &&
            (xa_air_inst_op(ci).to_string() == "l.eq") &&
            (xa_list_len(cas) == 2) &&
            al_eq(xa_air_v_op_tag(nth(0, cas)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(1, cas)), sym("imm-i")) &&
            al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, cas))))) &&
            (xa_list_len(tas) >= 3) &&
            al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")) &&
            (xa_air_v_op_arg1(nth(0, tas)) == cd) &&
            al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref")) &&
            al_eq(xa_air_v_op_tag(nth(2, tas)), sym("blk-ref")) &&
            al_truthy(&(xa_air_r2u_no_esc_ops(nth(2, nth(1, tas)), map_put(HashMap::new(), cd, true)))) &&
            al_truthy(&(xa_air_r2u_no_esc_ops(nth(2, nth(2, tas)), map_put(HashMap::new(), cd, true))))) {
            vec![xa_air_v_op_arg1(nth(0, cas)), xa_air_v_op_arg1(nth(1, cas)), nth(1, tas), nth(2, tas), p0]
        } else {
            None
        }
    }
}

// local
fn xa_air_r2jt_tgt_ok_p(bref: Val, blkidx: Val, blocks: Val, inst_tgts: Val) -> Val {
    let nm = xa_air_v_op_arg1(bref).to_string();
    let sid = blkidx.get(nm);
    if (!sid.is_none()) {
        if (!inst_tgts.contains_key(nm)) {
            {
                let sat = xa_air_blk_attrs(al_vec_ref(blocks, sid));
                (
                    (!(al_truthy(&(xa_air_v_has_attr_p(sat, "handler"))))) &&
                    (!(al_truthy(&(xa_air_v_has_attr_p(sat, "loop-header")))))
                )
            }
        } else {
            None
        }
    } else {
        None
    }
}

// local
fn xa_air_r2jt_scan(fn_: Val, blocks: Vec<Val>, b: i64, nb: i64, blkidx: Val, idom: Val, pred_cnt: Val, def_m: Val, inst_tgts: Val, acc: Val, chg: Val) -> Val {
    if (b >= nb) {
        cons((if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { blocks }), chg)
    } else {
        let blk = al_vec_ref(blocks, b);
        let tm = xa_air_blk_term(blk);
        if (tm.is_none() ||
            (!(xa_air_term_op(tm).to_string() == "jump")) ||
            (!xa_air_term_attrs(tm).is_none())) {
            xa_air_r2jt_scan(fn_, blocks, al_wrap((b + 1)), nb, blkidx, idom, pred_cnt, def_m, inst_tgts, cons(blk, acc), chg)
        } else {
            let bref = head(xa_air_term_args(tm));
            let jid = blkidx.get(xa_air_v_op_arg1(bref).to_string());
            let mj = if ((!jid.is_none()) && (!(jid == b))) {
                xa_air_r2jt_match_join(fn_, al_vec_ref(blocks, jid), jid, blocks, nb, inst_tgts)
            } else {
                None
            };
            if mj.is_none() {
                xa_air_r2jt_scan(fn_, blocks, al_wrap((b + 1)), nb, blkidx, idom, pred_cnt, def_m, inst_tgts, cons(blk, acc), chg)
            } else {
                let fs = xa_air_r2jt_facts(b, blocks, idom, pred_cnt, def_m, inst_tgts, HashMap::new(), HashMap::new(), 24);
                let eq_v = head(fs).get(nth(0, mj));
                let is_t = ((!eq_v.is_none()) && (eq_v == nth(1, mj)));
                let is_f = (
                    ((!eq_v.is_none()) && (!(eq_v == nth(1, mj)))) ||
                    tail(fs).contains_key(concat(nth(0, mj), concat(":", number_to_string(nth(1, mj)))))
                );
                let raw_ref = (if al_truthy(&(is_t)) { nth(2, mj) } else { nth(3, mj) });
                if ((!(al_truthy(&(is_t)) || al_truthy(&(is_f)))) ||
                    (!(al_truthy(&(xa_air_r2jt_tgt_ok_p(raw_ref, blkidx, blocks, inst_tgts)))))) {
                    xa_air_r2jt_scan(fn_, blocks, al_wrap((b + 1)), nb, blkidx, idom, pred_cnt, def_m, inst_tgts, cons(blk, acc), chg)
                } else {
                    let p0 = nth(4, mj);
                    let jargs = nth(2, bref);
                    let new_ref = if ((!p0.is_none()) && pairp(jargs)) {
                        head(xa_air_opt_subst_ops(vec![raw_ref], map_put(HashMap::new(), p0, head(jargs)), None))
                    } else {
                        raw_ref
                    };
                    let nbk = xa_air_mk_blk(
                        b,
                        xa_air_blk_name(blk),
                        xa_air_blk_params(blk),
                        xa_air_blk_insts(blk),
                        xa_air_mk_term("jump", vec![new_ref], xa_air_term_src(tm), None),
                        xa_air_blk_attrs(blk)
                    );
                    xa_air_r2jt_scan(fn_, blocks, al_wrap((b + 1)), nb, blkidx, idom, pred_cnt, def_m, inst_tgts, cons(nbk, acc), true)
                }
            }
        }
    }
}

// local
fn xa_air_r2jt_rounds(fn_: Val, rem: i64) -> Val {
    if (rem <= 0) {
        fn_
    } else {
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        if (nb < 4) {
            fn_
        } else {
            let bi = xa_air_fn_blkidx(fn_);
            let idom = nth(2, xa_air_opt_blks_pri(blocks, bi));
            let pred_cnt = xa_air_opt_l_dp_pred_counts(blocks, 0, nb, bi, HashMap::new());
            let def_m = nth(
                0,
                xa_air_r1_scan_blks(blocks, 0, nb, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new())
            );
            let inst_tgts = xa_air_dbp_inst_tgts_blks(blocks, 0, nb, HashMap::new());
            let r = xa_air_r2jt_scan(fn_, blocks, 0, nb, bi, idom, pred_cnt, def_m, inst_tgts, None, None);
            if (!al_truthy(&(tail(r)))) {
                fn_
            } else {
                xa_air_r2jt_rounds(xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(fn_, head(r))), al_wrap((rem - 1)))
            }
        }
    }
}

pub fn xa_air_opt_r2_jthread_fn(fn_: Val) -> Val {
    if (!al_truthy(&(xa_air_opt_loop_enabled_p(fn_)))) {
        fn_
    } else {
        xa_air_r2jt_rounds(fn_, 4)
    }
}

// local
fn xa_air_r2us_count_calls(blocks: Vec<Val>, b: i64, nb: i64, fname: Val, acc: i64) -> i64 {
    if (b >= nb) {
        acc
    } else {
        xa_air_r2us_count_calls(blocks, al_wrap((b + 1)), nb, fname, xa_air_r2us_cc_insts(xa_air_blk_insts(al_vec_ref(blocks, b)), 0, (xa_air_blk_insts(al_vec_ref(blocks, b))).len(), fname, acc))
    }
}

// local
fn xa_air_r2us_cc_insts(insts: Vec<Val>, i: i64, n: i64, fname: Val, acc: i64) -> i64 {
    if (i >= n) {
        acc
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let as_ = xa_air_inst_args(ins);
        let hit = (
            ((op == "call") || (op == "call.u")) &&
            (
                pairp(as_) &&
                (
                    al_eq(xa_air_v_op_tag(head(as_)), sym("imm-sym")) &&
                    (xa_air_v_op_arg1(head(as_)).to_string() == fname)
                )
            )
        );
        xa_air_r2us_cc_insts(insts, al_wrap((i + 1)), n, fname, (if al_truthy(&(hit)) { al_wrap((acc + 1)) } else { acc }))
    }
}

/// W2B-2: Preheader-guarded 4x unrolling of tight strided single-store `nogc` inner loops
/// (`for (k = k0; k <= lim; k += step) buf[k] = val;`) -> 4 stores per branch + 0..3 cleanup tail.
// local
fn xa_air_r2s2_find(fn_: Val, blocks: Vec<Val>, b: i64, nb: i64, blkidx: Val, preds_m: Val, idom: Val, inst_tgts: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let hblk = al_vec_ref(blocks, b);
        let hnm = xa_air_blk_name(hblk).to_string();
        let hat = xa_air_blk_attrs(hblk);
        let ps = preds_m.get(b);
        let hps = xa_air_blk_params(hblk);
        if ((!(al_truthy(&(xa_air_v_has_attr_p(hat, "loop-header"))))) ||
            al_truthy(&(xa_air_v_has_attr_p(hat, "handler"))) ||
            inst_tgts.contains_key(hnm) ||
            (!(xa_list_len(ps) == 2))) {
            xa_air_r2s2_find(fn_, blocks, al_wrap((b + 1)), nb, blkidx, preds_m, idom, inst_tgts)
        } else {
            let p0 = nth(0, ps);
            let p1 = nth(1, ps);
            let pre = (if (al_truthy(&(xa_air_r1_dom_p(b, p0, idom, nb))) &&
                (!(al_truthy(&(xa_air_r1_dom_p(b, p1, idom, nb)))))) { p1 } else { (if (al_truthy(&(xa_air_r1_dom_p(b, p1, idom, nb))) &&
                (!(al_truthy(&(xa_air_r1_dom_p(b, p0, idom, nb)))))) { p0 } else { -1 }) });
            let lat = (if (pre == p0) { p1 } else { p0 });
            let pblk = (if (pre >= 0) { al_vec_ref(blocks, pre) } else { None });
            let lblk = (if (pre >= 0) { al_vec_ref(blocks, lat) } else { None });
            let ptm = (if pblk.is_none() { None } else { xa_air_blk_term(pblk) });
            let htm = xa_air_blk_term(hblk);
            let his = xa_air_blk_insts(hblk);
            let ltm = (if lblk.is_none() { None } else { xa_air_blk_term(lblk) });
            let lis = (if lblk.is_none() { None } else { xa_air_blk_insts(lblk) });
            if ((pre < 0) ||
                ptm.is_none() ||
                (!(xa_air_term_op(ptm).to_string() == "jump")) ||
                (!xa_air_term_attrs(ptm).is_none()) ||
                al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(pblk), "handler"))) ||
                inst_tgts.contains_key(xa_air_blk_name(pblk).to_string()) ||
                htm.is_none() ||
                (!(xa_air_term_op(htm).to_string() == "br")) ||
                (!xa_air_term_attrs(htm).is_none()) ||
                (!(his.len() == 1)) ||
                ltm.is_none() ||
                (!(xa_air_term_op(ltm).to_string() == "jump")) ||
                (!xa_air_term_attrs(ltm).is_none()) ||
                (!(lis.len() == 2)) ||
                al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(lblk), "handler"))) ||
                inst_tgts.contains_key(xa_air_blk_name(lblk).to_string()) ||
                (!(xa_list_len(hps) == 2)) ||
                (!((xa_air_v_param_type(nth(1, hps))).to_string() == "i64")) ||
                (!xa_air_blk_params(lblk).is_none())) {
                xa_air_r2s2_find(fn_, blocks, al_wrap((b + 1)), nb, blkidx, preds_m, idom, inst_tgts)
            } else {
                let ci = his[0];
                let cas = xa_air_inst_args(ci);
                let htas = xa_air_term_args(htm);
                let st_ins = lis[0];
                let add_ins = lis[1];
                let st_as = xa_air_inst_args(st_ins);
                let add_as = xa_air_inst_args(add_ins);
                let p0nm = xa_air_v_param_name(nth(0, hps));
                let ivnm = xa_air_v_param_name(nth(1, hps));
                let cds = xa_air_inst_dsts(ci);
                let cdnm = (if (pairp(cds) && tail(cds).is_none()) { xa_air_v_dst_name(head(cds)) } else { None });
                let ltas = nth(2, head(xa_air_term_args(ltm)));
                let ex_as = if ((xa_list_len(htas) >= 3) && al_eq(xa_air_v_op_tag(nth(1, htas)), sym("blk-ref"))) {
                    nth(2, nth(1, htas))
                } else {
                    None
                };
                let st_ty = if (pairp(st_as) && al_eq(xa_air_v_op_tag(nth(0, st_as)), sym("imm-type"))) {
                    (xa_air_v_op_arg1(nth(0, st_as))).to_string()
                } else {
                    ""
                };
                let raw_st = (
                    (st_ty == "i8") ||
                    (
                        (st_ty == "i16") ||
                        ((st_ty == "i32") || ((st_ty == "i64") || ((st_ty == "f32") || (st_ty == "f64"))))
                    )
                );
                let ok = if (!cdnm.is_none()) {
                    if al_truthy(&(raw_st)) {
                        if (xa_air_inst_op(ci).to_string() == "l.gt") {
                            if (xa_list_len(cas) == 2) {
                                if xa_air_inst_facts(ci).is_none() {
                                    if al_truthy(&(xa_air_r2jt_attrs_ok_p(xa_air_inst_attrs(ci)))) {
                                        if xa_air_inst_facts(add_ins).is_none() {
                                            if al_truthy(&(xa_air_r2jt_attrs_ok_p(xa_air_inst_attrs(add_ins)))) {
                                                if al_eq(xa_air_v_op_tag(nth(0, cas)), sym("var")) {
                                                    if (xa_air_v_op_arg1(nth(0, cas)) == ivnm) {
                                                        if al_eq(xa_air_v_op_tag(nth(1, cas)), sym("imm-i")) {
                                                            if al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, cas))))) {
                                                                if (xa_air_v_op_arg1(nth(1, cas)) > 8) {
                                                                    if (xa_air_v_op_arg1(nth(1, cas)) <= 1000000000) {
                                                                        if al_eq(xa_air_v_op_tag(nth(0, htas)), sym("var")) {
                                                                            if (xa_air_v_op_arg1(nth(0, htas)) == cdnm) {
                                                                                if pairp(ex_as) {
                                                                                    if tail(ex_as).is_none() {
                                                                                        if al_eq(xa_air_v_op_tag(head(ex_as)), sym("var")) {
                                                                                            if (xa_air_v_op_arg1(head(ex_as)) == p0nm) {
                                                                                                if al_eq(xa_air_v_op_tag(nth(2, htas)), sym("blk-ref")) {
                                                                                                    if (blkidx.get(xa_air_v_op_arg1(nth(2, htas))) == lat) {
                                                                                                        if al_truthy(&(xa_air_r2u_no_esc(
                                                                                                                blocks,
                                                                                                                0,
                                                                                                                nb,
                                                                                                                map_put(map_put(HashMap::new(), b, true), lat, true),
                                                                                                                map_put(map_put(map_put(HashMap::new(), p0nm, true), ivnm, true), cdnm, true)
                                                                                                            ))) {
                                                                                                            if (xa_air_inst_op(st_ins).to_string() == "l.storex") {
                                                                                                                if (xa_list_len(st_as) == 6) {
                                                                                                                    if xa_air_inst_attrs(st_ins).is_none() {
                                                                                                                        if xa_air_inst_facts(st_ins).is_none() {
                                                                                                                            if al_eq(xa_air_v_op_tag(nth(1, st_as)), sym("var")) {
                                                                                                                                if (xa_air_v_op_arg1(nth(1, st_as)) == p0nm) {
                                                                                                                                    if al_eq(xa_air_v_op_tag(nth(2, st_as)), sym("var")) {
                                                                                                                                        if (xa_air_v_op_arg1(nth(2, st_as)) == ivnm) {
                                                                                                                                            if (xa_air_inst_op(add_ins).to_string() == "l.add") {
                                                                                                                                                if (xa_list_len(add_as) == 2) {
                                                                                                                                                    if al_eq(xa_air_v_op_tag(nth(0, add_as)), sym("var")) {
                                                                                                                                                        if (xa_air_v_op_arg1(nth(0, add_as)) == ivnm) {
                                                                                                                                                            if al_eq(xa_air_v_op_tag(nth(1, add_as)), sym("var")) {
                                                                                                                                                                if al_truthy(&({
                                                                                                                                                                        let anm = xa_air_v_dst_name(head(xa_air_inst_dsts(add_ins)));
                                                                                                                                                                        let loc_d = map_put(map_put(map_put(map_put(HashMap::new(), p0nm, true), ivnm, true), cdnm, true), anm, true);
                                                                                                                                                                        if al_truthy(&(xa_air_r2u_no_esc_ops(vec![nth(3, st_as), nth(4, st_as), nth(5, st_as), nth(1, add_as)], loc_d))) {
                                                                                                                                                                            xa_air_r2u_facts_clean_p(fn_, blocks, loc_d)
                                                                                                                                                                        } else {
                                                                                                                                                                            None
                                                                                                                                                                        }
                                                                                                                                                                    })) {
                                                                                                                                                                    (
                                                                                                                                                                        (xa_list_len(ltas) == 2) &&
                                                                                                                                                                        (
                                                                                                                                                                            al_eq(xa_air_v_op_tag(nth(0, ltas)), sym("var")) &&
                                                                                                                                                                            (
                                                                                                                                                                                (xa_air_v_op_arg1(nth(0, ltas)) == p0nm) &&
                                                                                                                                                                                (
                                                                                                                                                                                    al_eq(xa_air_v_op_tag(nth(1, ltas)), sym("var")) &&
                                                                                                                                                                                    (xa_air_v_op_arg1(nth(1, ltas)) == xa_air_v_dst_name(head(xa_air_inst_dsts(add_ins))))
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
                    } else {
                        None
                    }
                } else {
                    None
                };
                if al_truthy(&(ok)) {
                    vec![b, pre, lat, xa_air_v_op_arg1(nth(1, cas)), xa_air_v_op_arg1(nth(1, add_as))]
                } else {
                    xa_air_r2s2_find(fn_, blocks, al_wrap((b + 1)), nb, blkidx, preds_m, idom, inst_tgts)
                }
            }
        }
    }
}

pub fn xa_air_opt_r2_unroll2_strided_fn(fn_: Val) -> Val {
    if (!al_truthy(&(xa_air_opt_loop_enabled_p(fn_)))) {
        fn_
    } else {
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        if (nb < 3) {
            fn_
        } else {
            let bi = xa_air_fn_blkidx(fn_);
            let vt = xa_air_fn_valtbl(fn_);
            let idom = nth(2, xa_air_opt_blks_pri(blocks, bi));
            let preds_m = xa_air_r2u_preds(blocks, 0, nb, bi, HashMap::new());
            let hit = xa_air_r2s2_find(fn_, blocks, 1, nb, bi, preds_m, idom, xa_air_dbp_inst_tgts_blks(blocks, 0, nb, HashMap::new()));
            if hit.is_none() {
                fn_
            } else {
                let hbid = nth(0, hit);
                let pre = nth(1, hit);
                let lat = nth(2, hit);
                let lim = nth(3, hit);
                let sv = nth(4, hit);
                let hblk = al_vec_ref(blocks, hbid);
                let hnm = xa_air_blk_name(hblk).to_string();
                let pblk = al_vec_ref(blocks, pre);
                let ptm = xa_air_blk_term(pblk);
                let st_as = xa_air_inst_args((xa_air_blk_insts(al_vec_ref(blocks, lat)))[0]);
                let p0 = nth(0, xa_air_blk_params(hblk));
                let p_args = nth(2, head(xa_air_term_args(ptm)));
                let h4p_nm = xa_air_opt_loop_fresh_blk(concat(hnm, "_s4p"), "", 0, bi, HashMap::new());
                let h4_nm = xa_air_opt_loop_fresh_blk(concat(hnm, "_s4h"), "", 0, bi, map_put(HashMap::new(), h4p_nm, true));
                let b4_nm = xa_air_opt_loop_fresh_blk(
                    concat(hnm, "_s4b"),
                    "",
                    0,
                    bi,
                    map_put(map_put(HashMap::new(), h4p_nm, true), h4_nm, true)
                );
                let sm1 = xa_air_opt_loop_fresh_blk("_s4_m1", "", hbid, vt, HashMap::new());
                let sg = xa_air_opt_loop_fresh_blk("_s4_g", "", hbid, vt, map_put(HashMap::new(), sm1, true));
                let s2 = xa_air_opt_loop_fresh_blk(
                    "_s4_s2",
                    "",
                    hbid,
                    vt,
                    map_put(map_put(HashMap::new(), sm1, true), sg, true)
                );
                let s3 = xa_air_opt_loop_fresh_blk(
                    "_s4_s3",
                    "",
                    hbid,
                    vt,
                    map_put(map_put(map_put(HashMap::new(), sm1, true), sg, true), s2, true)
                );
                let s4 = xa_air_opt_loop_fresh_blk(
                    "_s4_s4",
                    "",
                    hbid,
                    vt,
                    map_put(map_put(map_put(map_put(HashMap::new(), sm1, true), sg, true), s2, true), s3, true)
                );
                let lm3 = xa_air_opt_loop_fresh_blk(
                    "_s4_lm",
                    "",
                    hbid,
                    vt,
                    map_put(map_put(map_put(map_put(map_put(HashMap::new(), sm1, true), sg, true), s2, true), s3, true), s4, true)
                );
                let tk0 = map_put(map_put(map_put(map_put(map_put(map_put(HashMap::new(), sm1, true), sg, true), s2, true), s3, true), s4, true), lm3, true);
                let p0_4 = xa_air_opt_loop_fresh_blk("_s4_v", "", hbid, vt, tk0);
                let k0 = xa_air_opt_loop_fresh_blk("_s4_k0", "", hbid, vt, map_put(tk0, p0_4, true));
                let c4 = xa_air_opt_loop_fresh_blk("_s4_c", "", hbid, vt, map_put(map_put(tk0, p0_4, true), k0, true));
                let k1 = xa_air_opt_loop_fresh_blk(
                    "_s4_k1",
                    "",
                    hbid,
                    vt,
                    map_put(map_put(map_put(tk0, p0_4, true), k0, true), c4, true)
                );
                let k2 = xa_air_opt_loop_fresh_blk(
                    "_s4_k2",
                    "",
                    hbid,
                    vt,
                    map_put(map_put(map_put(map_put(tk0, p0_4, true), k0, true), c4, true), k1, true)
                );
                let k3 = xa_air_opt_loop_fresh_blk(
                    "_s4_k3",
                    "",
                    hbid,
                    vt,
                    map_put(map_put(map_put(map_put(map_put(tk0, p0_4, true), k0, true), c4, true), k1, true), k2, true)
                );
                let k4 = xa_air_opt_loop_fresh_blk(
                    "_s4_k4",
                    "",
                    hbid,
                    vt,
                    map_put(map_put(map_put(map_put(map_put(map_put(tk0, p0_4, true), k0, true), c4, true), k1, true), k2, true), k3, true)
                );
                let maxs = (lim >> 2);
                let h_ex = nth(1, xa_air_term_args(xa_air_blk_term(hblk)));
                let ck0 = xa_air_opt_loop_fresh_blk(
                    "_s4_ck",
                    "",
                    hbid,
                    vt,
                    map_put(map_put(map_put(map_put(map_put(map_put(map_put(tk0, p0_4, true), k0, true), c4, true), k1, true), k2, true), k3, true), k4, true)
                );
                let chk_nm = xa_air_opt_loop_fresh_blk(
                    concat(hnm, "_s4c"),
                    "",
                    0,
                    bi,
                    map_put(map_put(map_put(HashMap::new(), h4p_nm, true), h4_nm, true), b4_nm, true)
                );
                let pis = xa_air_list_to_vec(
                    xa_append_fast(
                        reverse(xa_air_opt_gvn_prefix(xa_air_blk_insts(pblk), 0, xa_air_blk_insts(pblk).len(), None)),
                        vec![
                            xa_air_mk_inst(
                                vec![vec![ck0, "b1"]],
                                "l.gt",
                                vec![nth(1, p_args), vec![sym("imm-i"), lim]],
                                None,
                                None,
                                None
                            )
                        ]
                    )
                );
                let npblk = xa_air_mk_blk(
                    pre,
                    xa_air_blk_name(pblk),
                    xa_air_blk_params(pblk),
                    pis,
                    xa_air_mk_term(
                        "br",
                        vec![
                            vec![sym("var"), ck0],
                            vec![sym("blk-ref"), xa_air_v_op_arg1(h_ex), vec![nth(0, p_args)]],
                            vec![sym("blk-ref"), chk_nm, None]
                        ],
                        xa_air_term_src(ptm),
                        None
                    ),
                    xa_air_blk_attrs(pblk)
                );
                let chk_blk = xa_air_mk_blk(
                    -1,
                    chk_nm,
                    None,
                    xa_air_list_to_vec(
                        vec![
                            xa_air_mk_inst(
                                vec![vec![sm1, "i64"]],
                                "l.sub",
                                vec![vec![sym("var"), sv], vec![sym("imm-i"), 1]],
                                None,
                                None,
                                None
                            ),
                            xa_air_mk_inst(
                                vec![vec![sg, "b1"]],
                                "l.ult",
                                vec![vec![sym("var"), sm1], vec![sym("imm-i"), maxs]],
                                None,
                                None,
                                None
                            )
                        ]
                    ),
                    xa_air_mk_term(
                        "br",
                        vec![vec![sym("var"), sg], vec![sym("blk-ref"), h4p_nm, None], vec![sym("blk-ref"), hnm, p_args]],
                        None,
                        None
                    ),
                    None
                );
                let h4p_blk = xa_air_mk_blk(
                    -1,
                    h4p_nm,
                    None,
                    xa_air_list_to_vec(
                        vec![
                            xa_air_mk_inst(
                                vec![vec![s2, "i64"]],
                                "l.shl",
                                vec![vec![sym("var"), sv], vec![sym("imm-i"), 1]],
                                None,
                                None,
                                None
                            ),
                            xa_air_mk_inst(
                                vec![vec![s3, "i64"]],
                                "l.add",
                                vec![vec![sym("var"), s2], vec![sym("var"), sv]],
                                None,
                                None,
                                None
                            ),
                            xa_air_mk_inst(
                                vec![vec![s4, "i64"]],
                                "l.shl",
                                vec![vec![sym("var"), sv], vec![sym("imm-i"), 2]],
                                None,
                                None,
                                None
                            ),
                            xa_air_mk_inst(
                                vec![vec![lm3, "i64"]],
                                "l.sub",
                                vec![vec![sym("imm-i"), lim], vec![sym("var"), s3]],
                                None,
                                None,
                                None
                            )
                        ]
                    ),
                    xa_air_mk_term("jump", vec![vec![sym("blk-ref"), h4_nm, p_args]], None, None),
                    None
                );
                let h4_blk = xa_air_mk_blk(
                    -1,
                    h4_nm,
                    vec![cons(p0_4, tail(p0)), vec![k0, "i64", None]],
                    xa_air_list_to_vec(
                        vec![
                            xa_air_mk_inst(
                                vec![vec![c4, "b1"]],
                                "l.gt",
                                vec![vec![sym("var"), k0], vec![sym("var"), lm3]],
                                None,
                                None,
                                None
                            )
                        ]
                    ),
                    xa_air_mk_term(
                        "br",
                        vec![
                            vec![sym("var"), c4],
                            vec![sym("blk-ref"), hnm, vec![vec![sym("var"), p0_4], vec![sym("var"), k0]]],
                            vec![sym("blk-ref"), b4_nm, None]
                        ],
                        None,
                        None
                    ),
                    vec!["loop-header"]
                );
                let b4_blk = xa_air_mk_blk(
                    -1,
                    b4_nm,
                    None,
                    xa_air_list_to_vec(
                        vec![
                            xa_air_mk_inst(
                                None,
                                "l.storex",
                                vec![
                                    nth(0, st_as),
                                    vec![sym("var"), p0_4],
                                    vec![sym("var"), k0],
                                    nth(3, st_as),
                                    nth(4, st_as),
                                    nth(5, st_as)
                                ],
                                None,
                                None,
                                None
                            ),
                            xa_air_mk_inst(
                                vec![vec![k1, "i64"]],
                                "l.add",
                                vec![vec![sym("var"), k0], vec![sym("var"), sv]],
                                None,
                                None,
                                None
                            ),
                            xa_air_mk_inst(
                                None,
                                "l.storex",
                                vec![
                                    nth(0, st_as),
                                    vec![sym("var"), p0_4],
                                    vec![sym("var"), k1],
                                    nth(3, st_as),
                                    nth(4, st_as),
                                    nth(5, st_as)
                                ],
                                None,
                                None,
                                None
                            ),
                            xa_air_mk_inst(
                                vec![vec![k2, "i64"]],
                                "l.add",
                                vec![vec![sym("var"), k0], vec![sym("var"), s2]],
                                None,
                                None,
                                None
                            ),
                            xa_air_mk_inst(
                                None,
                                "l.storex",
                                vec![
                                    nth(0, st_as),
                                    vec![sym("var"), p0_4],
                                    vec![sym("var"), k2],
                                    nth(3, st_as),
                                    nth(4, st_as),
                                    nth(5, st_as)
                                ],
                                None,
                                None,
                                None
                            ),
                            xa_air_mk_inst(
                                vec![vec![k3, "i64"]],
                                "l.add",
                                vec![vec![sym("var"), k0], vec![sym("var"), s3]],
                                None,
                                None,
                                None
                            ),
                            xa_air_mk_inst(
                                None,
                                "l.storex",
                                vec![
                                    nth(0, st_as),
                                    vec![sym("var"), p0_4],
                                    vec![sym("var"), k3],
                                    nth(3, st_as),
                                    nth(4, st_as),
                                    nth(5, st_as)
                                ],
                                None,
                                None,
                                None
                            ),
                            xa_air_mk_inst(
                                vec![vec![k4, "i64"]],
                                "l.add",
                                vec![vec![sym("var"), k0], vec![sym("var"), s4]],
                                None,
                                None,
                                None
                            )
                        ]
                    ),
                    xa_air_mk_term(
                        "jump",
                        vec![vec![sym("blk-ref"), h4_nm, vec![vec![sym("var"), p0_4], vec![sym("var"), k4]]]],
                        None,
                        None
                    ),
                    None
                );
                let blks1 = xa_air_r2_apply_edits(blocks, 0, nb, map_put(HashMap::new(), pre, npblk), None);
                xa_air_opt_rebuild_fn(
                    fn_,
                    xa_air_opt_l_append_blks(blks1, 0, nb, vec![chk_blk, h4p_blk, h4_blk, b4_blk], None)
                )
            }
        }
    }
}

/// W2B-1: Store-Seeded Bottom-Up 2-Lane `(vec f64 2)` SLP Vectorizer (zero false cross-field pairings).
/// Step 1: Collect adjacent `f64` store seeds `(base, d) + (base, d+8)` and walk backwards through isomorphic
/// `l.fadd`/`l.fsub`/`l.fmul` trees to exact `(base, o) + (base, o+8)` load pairs (`want-ld`: `p0|p1 -> t`).
/// Step 2: Run the O(N) forward emitter ONLY on load pairs in `want-ld` (guaranteeing exact `(x,y)` & `(vx,vy)` pairing!).
// local
fn xa_air_r2v_store_seeds(insts: Vec<Val>, i: i64, n: i64, acc: Val) -> Val {
    if (al_wrap((i + 1)) >= n) {
        acc
    } else {
        let i0 = al_vec_ref(insts, i);
        let i1 = al_vec_ref(insts, al_wrap((i + 1)));
        let a0 = xa_air_inst_args(i0);
        let a1 = xa_air_inst_args(i1);
        let ok = if (xa_air_inst_op(i0).to_string() == "l.store") {
            if (xa_air_inst_op(i1).to_string() == "l.store") {
                if (xa_list_len(a0) == 4) {
                    if (xa_list_len(a1) == 4) {
                        if al_eq(xa_air_v_op_tag(nth(0, a0)), sym("imm-type")) {
                            if ((xa_air_v_op_arg1(nth(0, a0))).to_string() == "f64") {
                                if al_eq(xa_air_v_op_tag(nth(0, a1)), sym("imm-type")) {
                                    if ((xa_air_v_op_arg1(nth(0, a1))).to_string() == "f64") {
                                        if al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) {
                                            if al_eq(xa_air_v_op_tag(nth(1, a1)), sym("var")) {
                                                if (xa_air_v_op_arg1(nth(1, a0)) == xa_air_v_op_arg1(nth(1, a1))) {
                                                    if al_eq(xa_air_v_op_tag(nth(2, a0)), sym("imm-i")) {
                                                        if al_eq(xa_air_v_op_tag(nth(2, a1)), sym("imm-i")) {
                                                            if al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(2, a0))))) {
                                                                if al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(2, a1))))) {
                                                                    (
                                                                        (al_wrap((xa_air_v_op_arg1(nth(2, a0)) + 8)) == xa_air_v_op_arg1(nth(2, a1))) &&
                                                                        (
                                                                            xa_air_inst_attrs(i0).is_none() &&
                                                                            (
                                                                                xa_air_inst_attrs(i1).is_none() &&
                                                                                (
                                                                                    xa_air_inst_facts(i0).is_none() &&
                                                                                    (
                                                                                        xa_air_inst_facts(i1).is_none() &&
                                                                                        (
                                                                                            al_eq(xa_air_v_op_tag(nth(3, a0)), sym("var")) &&
                                                                                            al_eq(xa_air_v_op_tag(nth(3, a1)), sym("var"))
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
        if al_truthy(&(ok)) {
            xa_air_r2v_store_seeds(insts, al_wrap((i + 2)), n, cons(cons(xa_air_v_op_arg1(nth(3, a0)), xa_air_v_op_arg1(nth(3, a1))), acc))
        } else {
            xa_air_r2v_store_seeds(insts, al_wrap((i + 1)), n, acc)
        }
    }
}

// local
fn xa_air_r2v_want_walk(wl: Val, def_m: Val, pos_m: Val, seen: Val, want_ld: Val, want_bin: Val, fuel: i64) -> Val {
    if (wl.is_none() || (fuel <= 0)) {
        cons(want_ld, want_bin)
    } else {
        let pr = head(wl);
        let a = head(pr);
        let b = tail(pr);
        let pk = concat(a, concat("|", b));
        if ((a == b) || seen.contains_key(pk)) {
            xa_air_r2v_want_walk(tail(wl), def_m, pos_m, seen, want_ld, want_bin, fuel)
        } else {
            let seen1 = map_put(seen, pk, true);
            let ia = def_m.get(a);
            let ib = def_m.get(b);
            if (ia.is_none() || ib.is_none()) {
                xa_air_r2v_want_walk(tail(wl), def_m, pos_m, seen1, want_ld, want_bin, al_wrap((fuel - 1)))
            } else {
                let oa = xa_air_inst_op(ia).to_string();
                let ob = xa_air_inst_op(ib).to_string();
                let aa = xa_air_inst_args(ia);
                let ab = xa_air_inst_args(ib);
                let pa = pos_m.get(a);
                let pb = pos_m.get(b);
                if ((oa == "l.load") &&
                    (ob == "l.load") &&
                    (xa_list_len(aa) == 3) &&
                    (xa_list_len(ab) == 3) &&
                    xa_air_inst_attrs(ia).is_none() &&
                    xa_air_inst_attrs(ib).is_none() &&
                    xa_air_inst_facts(ia).is_none() &&
                    xa_air_inst_facts(ib).is_none() &&
                    al_eq(xa_air_v_op_tag(nth(0, aa)), sym("imm-type")) &&
                    ((xa_air_v_op_arg1(nth(0, aa))).to_string() == "f64") &&
                    al_eq(xa_air_v_op_tag(nth(0, ab)), sym("imm-type")) &&
                    ((xa_air_v_op_arg1(nth(0, ab))).to_string() == "f64") &&
                    al_eq(xa_air_v_op_tag(nth(1, aa)), sym("var")) &&
                    al_eq(xa_air_v_op_tag(nth(1, ab)), sym("var")) &&
                    (xa_air_v_op_arg1(nth(1, aa)) == xa_air_v_op_arg1(nth(1, ab))) &&
                    al_eq(xa_air_v_op_tag(nth(2, aa)), sym("imm-i")) &&
                    al_eq(xa_air_v_op_tag(nth(2, ab)), sym("imm-i")) &&
                    al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(2, aa))))) &&
                    al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(2, ab))))) &&
                    (al_wrap((xa_air_v_op_arg1(nth(2, aa)) + 8)) == xa_air_v_op_arg1(nth(2, ab)))) {
                    xa_air_r2v_want_walk(tail(wl), def_m, pos_m, seen1, map_put(want_ld, pk, cons(a, b)), want_bin, al_wrap((fuel - 1)))
                } else if ((!pa.is_none()) &&
                    (!pb.is_none()) &&
                    (pa < pb) &&
                    xa_air_inst_attrs(ia).is_none() &&
                    xa_air_inst_attrs(ib).is_none() &&
                    xa_air_inst_facts(ia).is_none() &&
                    xa_air_inst_facts(ib).is_none() &&
                    (oa == ob) &&
                    (!xa_air_r2v_fop(oa).is_none()) &&
                    (xa_list_len(aa) == 2) &&
                    (xa_list_len(ab) == 2) &&
                    al_eq(xa_air_v_op_tag(nth(0, aa)), sym("var")) &&
                    al_eq(xa_air_v_op_tag(nth(0, ab)), sym("var")) &&
                    al_eq(xa_air_v_op_tag(nth(1, aa)), sym("var")) &&
                    al_eq(xa_air_v_op_tag(nth(1, ab)), sym("var"))) {
                    let wb1 = map_put(want_bin, a, vec![
                        b,
                        oa,
                        xa_air_v_op_arg1(nth(0, aa)),
                        xa_air_v_op_arg1(nth(1, aa)),
                        xa_air_v_op_arg1(nth(0, ab)),
                        xa_air_v_op_arg1(nth(1, ab))
                    ]);
                    xa_air_r2v_want_walk(cons(
                        cons(xa_air_v_op_arg1(nth(0, aa)), xa_air_v_op_arg1(nth(0, ab))),
                        cons(cons(xa_air_v_op_arg1(nth(1, aa)), xa_air_v_op_arg1(nth(1, ab))), tail(wl))
                    ), def_m, pos_m, seen1, want_ld, wb1, al_wrap((fuel - 1)))
                } else {
                    xa_air_r2v_want_walk(tail(wl), def_m, pos_m, seen1, want_ld, want_bin, al_wrap((fuel - 1)))
                }
            }
        }
    }
}

/// Resolve paired operand `(a, b)` into `'vec` or `'sca` (broadcast) when BOTH are already ready in `lane-m` / `def-before`.
// local
fn xa_air_r2v_pair_ready(a: Val, b: Val, lane_m: Val, pair_m: Val) -> Val {
    if (a == b) {
        cons(sym("sca"), a)
    } else if (!((pair_m.get(concat(a, concat("|", b)))).is_none())) {
        cons(sym("vec"), pair_m.get(concat(a, concat("|", b))))
    } else {
        let la = lane_m.get(a);
        let lb = lane_m.get(b);
        if ((!la.is_none()) &&
            (!lb.is_none()) &&
            (nth(0, la) == nth(0, lb)) &&
            (nth(1, la) == 0) &&
            (nth(1, lb) == 1)) {
            cons(sym("vec"), nth(0, la))
        } else {
            None
        }
    }
}

// local
fn xa_air_r2v_v2ty() -> Val {
    vec![sym("vec"), "f64", 2]
}

// local
fn xa_air_r2v_fop(op: Val) -> Val {
    if (op == "l.fadd") {
        "v.add"
    } else if (op == "l.fsub") {
        "v.sub"
    } else if (op == "l.fmul") {
        "v.mul"
    } else {
        None
    }
}

// local
fn xa_air_r2v_lkey(opnd: Val, lane_m: Val, want_lane: i64) -> Val {
    if (!(al_eq(xa_air_v_op_tag(opnd), sym("var")))) {
        None
    } else {
        let vn = xa_air_v_op_arg1(opnd);
        let le = lane_m.get(vn);
        if ((!le.is_none()) && (nth(1, le) == want_lane)) {
            cons(sym("vec"), nth(0, le))
        } else {
            cons(sym("sca"), vn)
        }
    }
}

// local
fn xa_air_r2v_emit_vec_op(opnd_k: Val, v2ty: Val, pfx: Val, vt: Val, taken: Val, acc: Val) -> Val {
    if al_eq(head(opnd_k), sym("vec")) {
        vec![vec![sym("var"), tail(opnd_k)], acc, taken]
    } else {
        let bnm = xa_air_opt_loop_fresh_blk(pfx, "_bc", 0, vt, taken);
        let bins = xa_air_mk_inst(
            vec![vec![bnm, v2ty]],
            "v.broadcast",
            vec![vec![sym("imm-type"), v2ty], vec![sym("var"), tail(opnd_k)]],
            None,
            None,
            None
        );
        vec![vec![sym("var"), bnm], cons(bins, acc), map_put(taken, bnm, true)]
    }
}

// local
fn xa_air_r2v_blk_loop(insts: Vec<Val>, i: i64, n: i64, p0_m: Val, p1_m: Val, want_bin: Val, vt: Val, taken: Val, lane_m: Val, pair_m: Val, skip_b: Val, bin_m: Val, pend_st: Val, fwd_m: Val, sub_m: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![
            if al_truthy(&(chg)) {
                xa_air_list_to_vec(reverse((if pend_st.is_none() { acc } else { cons(nth(3, pend_st), acc) })))
            } else {
                insts
            },
            taken,
            sub_m,
            chg
        ]
    } else {
        let ins_raw = al_vec_ref(insts, i);
        let ins0 = if (fwd_m.len() == 0) {
            ins_raw
        } else {
            xa_air_mk_inst(
                xa_air_inst_dsts(ins_raw),
                xa_air_inst_op(ins_raw),
                xa_air_opt_subst_ops(xa_air_inst_args(ins_raw), fwd_m, None),
                xa_air_inst_facts(ins_raw),
                xa_air_inst_src(ins_raw),
                xa_air_inst_attrs(ins_raw)
            )
        };
        let op = xa_air_inst_op(ins0).to_string();
        let as_ = xa_air_inst_args(ins0);
        let ds = xa_air_inst_dsts(ins0);
        let one = (pairp(ds) && tail(ds).is_none());
        let dnm = (if al_truthy(&(one)) { xa_air_v_dst_name(head(ds)) } else { None });
        let v2ty = xa_air_r2v_v2ty();
        if ((!pend_st.is_none()) &&
            (op == "l.store") &&
            (xa_list_len(as_) == 4) &&
            xa_air_inst_attrs(ins0).is_none() &&
            xa_air_inst_facts(ins0).is_none() &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) &&
            ((xa_air_v_op_arg1(nth(0, as_))).to_string() == "f64") &&
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) &&
            (xa_air_v_op_arg1(nth(1, as_)) == nth(0, pend_st)) &&
            al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i")) &&
            (xa_air_v_op_arg1(nth(2, as_)) == al_wrap((nth(1, pend_st) + 8))) &&
            al_eq(xa_air_v_op_tag(nth(3, as_)), sym("var")) &&
            al_truthy(&({
                let blim = xa_air_r2v_f64_lim_scan(xa_air_v_val_facts(nth(0, pend_st), vt), -1, None);
                ((blim > 0) && ((nth(1, pend_st) >= 11) && (al_wrap((nth(1, pend_st) + 16)) <= blim)))
            })) &&
            (!((pair_m.get(concat(nth(2, pend_st), concat("|", xa_air_v_op_arg1(nth(3, as_)))))).is_none()))) {
            let vv = pair_m.get(concat(nth(2, pend_st), concat("|", xa_air_v_op_arg1(nth(3, as_)))));
            let vst = xa_air_mk_inst(
                None,
                "v.store",
                vec![
                    vec![sym("imm-type"), v2ty],
                    nth(1, as_),
                    vec![sym("imm-i"), nth(1, pend_st)],
                    vec![sym("var"), vv]
                ],
                None,
                None,
                None
            );
            xa_air_r2v_blk_loop(insts, al_wrap((i + 1)), n, p0_m, p1_m, want_bin, vt, taken, lane_m, pair_m, skip_b, bin_m, None, fwd_m, sub_m, cons(vst, acc), true)
        } else if ((op == "l.store") &&
            (xa_list_len(as_) == 4) &&
            xa_air_inst_attrs(ins0).is_none() &&
            xa_air_inst_facts(ins0).is_none() &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) &&
            ((xa_air_v_op_arg1(nth(0, as_))).to_string() == "f64") &&
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i")) &&
            al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(2, as_))))) &&
            (xa_air_v_op_arg1(nth(2, as_)) >= 0) &&
            al_eq(xa_air_v_op_tag(nth(3, as_)), sym("var"))) {
            let acc1 = (if pend_st.is_none() { acc } else { cons(nth(3, pend_st), acc) });
            xa_air_r2v_blk_loop(insts, al_wrap((i + 1)), n, p0_m, p1_m, want_bin, vt, taken, lane_m, pair_m, skip_b, bin_m, vec![
                xa_air_v_op_arg1(nth(1, as_)),
                xa_air_v_op_arg1(nth(2, as_)),
                xa_air_v_op_arg1(nth(3, as_)),
                ins0
            ], fwd_m, sub_m, acc1, chg)
        } else if (!pend_st.is_none()) {
            xa_air_r2v_blk_loop(insts, i, n, p0_m, p1_m, want_bin, vt, taken, lane_m, pair_m, skip_b, bin_m, None, fwd_m, sub_m, cons(nth(3, pend_st), acc), chg)
        } else if (al_truthy(&(one)) && (op == "l.load") && p0_m.contains_key(dnm)) {
            let p1 = p0_m.get(dnm);
            let vnm = xa_air_opt_loop_fresh_blk("_slp_ld", "", i, vt, taken);
            let vld = xa_air_mk_inst(
                vec![vec![vnm, v2ty]],
                "v.load",
                vec![vec![sym("imm-type"), v2ty], nth(1, as_), nth(2, as_)],
                None,
                None,
                None
            );
            let e0 = xa_air_opt_loop_fresh_blk("_slp_e0_", "", i, vt, map_put(taken, vnm, true));
            let e1 = xa_air_opt_loop_fresh_blk("_slp_e1_", "", i, vt, map_put(map_put(taken, vnm, true), e0, true));
            let ex0 = xa_air_mk_inst(
                vec![vec![e0, "f64"]],
                "v.extract",
                vec![vec![sym("imm-type"), "f64"], vec![sym("var"), vnm], vec![sym("imm-i"), 0]],
                None,
                None,
                None
            );
            let ex1 = xa_air_mk_inst(
                vec![vec![e1, "f64"]],
                "v.extract",
                vec![vec![sym("imm-type"), "f64"], vec![sym("var"), vnm], vec![sym("imm-i"), 1]],
                None,
                None,
                None
            );
            let lm1 = map_put(map_put(map_put(map_put(lane_m, dnm, vec![vnm, 0]), p1, vec![vnm, 1]), e0, vec![vnm, 0]), e1, vec![vnm, 1]);
            let pm1 = map_put(map_put(pair_m, concat(dnm, concat("|", p1)), vnm), concat(e0, concat("|", e1)), vnm);
            let tk1 = map_put(map_put(map_put(taken, vnm, true), e0, true), e1, true);
            let fm1 = map_put(map_put(fwd_m, dnm, vec![sym("var"), e0]), p1, vec![sym("var"), e1]);
            let sm1 = map_put(map_put(sub_m, dnm, vec![sym("var"), e0]), p1, vec![sym("var"), e1]);
            xa_air_r2v_blk_loop(insts, al_wrap((i + 1)), n, p0_m, p1_m, want_bin, vt, tk1, lm1, pm1, skip_b, bin_m, None, fm1, sm1, cons(ex1, cons(ex0, cons(vld, acc))), true)
        } else if (al_truthy(&(one)) &&
            (((op == "l.load") && p1_m.contains_key(dnm)) || skip_b.contains_key(dnm))) {
            xa_air_r2v_blk_loop(insts, al_wrap((i + 1)), n, p0_m, p1_m, want_bin, vt, taken, lane_m, pair_m, skip_b, bin_m, None, fwd_m, sub_m, acc, true)
        } else if (al_truthy(&(one)) &&
            want_bin.contains_key(dnm) &&
            al_truthy(&({
                let wb = want_bin.get(dnm);
                let ra = xa_air_r2v_pair_ready(nth(2, wb), nth(4, wb), lane_m, pair_m);
                let rb = xa_air_r2v_pair_ready(nth(3, wb), nth(5, wb), lane_m, pair_m);
                (
                    (!ra.is_none()) &&
                    ((!rb.is_none()) && (al_eq(head(ra), sym("vec")) || al_eq(head(rb), sym("vec"))))
                )
            }))) {
            let wb = want_bin.get(dnm);
            let bnm = nth(0, wb);
            let bop = nth(1, wb);
            let ra = xa_air_r2v_pair_ready(nth(2, wb), nth(4, wb), lane_m, pair_m);
            let rb = xa_air_r2v_pair_ready(nth(3, wb), nth(5, wb), lane_m, pair_m);
            let ea = xa_air_r2v_emit_vec_op(ra, v2ty, concat("_slp_a", number_to_string(i)), vt, taken, acc);
            let eb = xa_air_r2v_emit_vec_op(rb, v2ty, concat("_slp_b", number_to_string(i)), vt, nth(2, ea), nth(1, ea));
            let vnm = xa_air_opt_loop_fresh_blk("_slp_v", "", i, vt, nth(2, eb));
            let vins = xa_air_mk_inst(
                vec![vec![vnm, v2ty]],
                xa_air_r2v_fop(bop),
                vec![nth(0, ea), nth(0, eb)],
                None,
                None,
                None
            );
            let e0 = xa_air_opt_loop_fresh_blk("_slp_x0_", "", i, vt, map_put(nth(2, eb), vnm, true));
            let e1 = xa_air_opt_loop_fresh_blk("_slp_x1_", "", i, vt, map_put(map_put(nth(2, eb), vnm, true), e0, true));
            let ex0 = xa_air_mk_inst(
                vec![vec![e0, "f64"]],
                "v.extract",
                vec![vec![sym("imm-type"), "f64"], vec![sym("var"), vnm], vec![sym("imm-i"), 0]],
                None,
                None,
                None
            );
            let ex1 = xa_air_mk_inst(
                vec![vec![e1, "f64"]],
                "v.extract",
                vec![vec![sym("imm-type"), "f64"], vec![sym("var"), vnm], vec![sym("imm-i"), 1]],
                None,
                None,
                None
            );
            let tk1 = map_put(map_put(map_put(nth(2, eb), vnm, true), e0, true), e1, true);
            let lm1 = map_put(map_put(map_put(map_put(lane_m, dnm, vec![vnm, 0]), bnm, vec![vnm, 1]), e0, vec![vnm, 0]), e1, vec![vnm, 1]);
            let pm1 = map_put(map_put(pair_m, concat(dnm, concat("|", bnm)), vnm), concat(e0, concat("|", e1)), vnm);
            let fm1 = map_put(map_put(fwd_m, dnm, vec![sym("var"), e0]), bnm, vec![sym("var"), e1]);
            let sm1 = map_put(map_put(sub_m, dnm, vec![sym("var"), e0]), bnm, vec![sym("var"), e1]);
            xa_air_r2v_blk_loop(insts, al_wrap((i + 1)), n, p0_m, p1_m, want_bin, vt, tk1, lm1, pm1, map_put(skip_b, bnm, true), bin_m, None, fm1, sm1, cons(ex1, cons(ex0, cons(vins, nth(1, eb)))), true)
        } else if (al_truthy(&(one)) &&
            (!xa_air_r2v_fop(op).is_none()) &&
            (xa_list_len(as_) == 2) &&
            xa_air_inst_attrs(ins0).is_none() &&
            xa_air_inst_facts(ins0).is_none()) {
            let a0 = nth(0, as_);
            let a1 = nth(1, as_);
            let k0a = xa_air_r2v_lkey(a0, lane_m, 0);
            let k0b = xa_air_r2v_lkey(a1, lane_m, 0);
            let k1a = xa_air_r2v_lkey(a0, lane_m, 1);
            let k1b = xa_air_r2v_lkey(a1, lane_m, 1);
            let has_v0 = (
                (!k0a.is_none()) &&
                ((!k0b.is_none()) && (al_eq(head(k0a), sym("vec")) || al_eq(head(k0b), sym("vec"))))
            );
            let has_v1 = (
                (!k1a.is_none()) &&
                ((!k1b.is_none()) && (al_eq(head(k1a), sym("vec")) || al_eq(head(k1b), sym("vec"))))
            );
            let bkey1 = if al_truthy(&(has_v1)) {
                concat(op, concat(":", concat(head(k1a).to_string(), concat(":", concat(tail(k1a), concat("|", concat(head(k1b).to_string(), concat(":", tail(k1b)))))))))
            } else {
                None
            };
            let hit0 = (if bkey1.is_none() { None } else { bin_m.get(bkey1) });
            if (!hit0.is_none()) {
                let ea = xa_air_r2v_emit_vec_op(k1a, v2ty, concat("_slp_a", number_to_string(i)), vt, taken, acc);
                let eb = xa_air_r2v_emit_vec_op(k1b, v2ty, concat("_slp_b", number_to_string(i)), vt, nth(2, ea), nth(1, ea));
                let vnm = xa_air_opt_loop_fresh_blk("_slp_v", "", i, vt, nth(2, eb));
                let vins = xa_air_mk_inst(
                    vec![vec![vnm, v2ty]],
                    xa_air_r2v_fop(op),
                    vec![nth(0, ea), nth(0, eb)],
                    None,
                    None,
                    None
                );
                let e0 = xa_air_opt_loop_fresh_blk("_slp_x0_", "", i, vt, map_put(nth(2, eb), vnm, true));
                let e1 = xa_air_opt_loop_fresh_blk("_slp_x1_", "", i, vt, map_put(map_put(nth(2, eb), vnm, true), e0, true));
                let ex0 = xa_air_mk_inst(
                    vec![vec![e0, "f64"]],
                    "v.extract",
                    vec![vec![sym("imm-type"), "f64"], vec![sym("var"), vnm], vec![sym("imm-i"), 0]],
                    None,
                    None,
                    None
                );
                let ex1 = xa_air_mk_inst(
                    vec![vec![e1, "f64"]],
                    "v.extract",
                    vec![vec![sym("imm-type"), "f64"], vec![sym("var"), vnm], vec![sym("imm-i"), 1]],
                    None,
                    None,
                    None
                );
                let tk1 = map_put(map_put(map_put(nth(2, eb), vnm, true), e0, true), e1, true);
                let lm1 = map_put(map_put(map_put(map_put(lane_m, hit0, vec![vnm, 0]), dnm, vec![vnm, 1]), e0, vec![vnm, 0]), e1, vec![vnm, 1]);
                let pm1 = map_put(map_put(pair_m, concat(hit0, concat("|", dnm)), vnm), concat(e0, concat("|", e1)), vnm);
                let fm1 = map_put(map_put(fwd_m, hit0, vec![sym("var"), e0]), dnm, vec![sym("var"), e1]);
                let sm1 = map_put(sub_m, dnm, vec![sym("var"), e1]);
                xa_air_r2v_blk_loop(insts, al_wrap((i + 1)), n, p0_m, p1_m, want_bin, vt, tk1, lm1, pm1, skip_b, map_del(bin_m, bkey1), None, fm1, sm1, cons(ex1, cons(ex0, cons(vins, nth(1, eb)))), true)
            } else if al_truthy(&(has_v0)) {
                let bkey0 = concat(op, concat(":", concat(head(k0a).to_string(), concat(":", concat(tail(k0a), concat("|", concat(head(k0b).to_string(), concat(":", tail(k0b)))))))));
                xa_air_r2v_blk_loop(insts, al_wrap((i + 1)), n, p0_m, p1_m, want_bin, vt, taken, lane_m, pair_m, skip_b, map_put(bin_m, bkey0, dnm), None, fwd_m, sub_m, cons(ins0, acc), chg)
            } else {
                xa_air_r2v_blk_loop(insts, al_wrap((i + 1)), n, p0_m, p1_m, want_bin, vt, taken, lane_m, pair_m, skip_b, bin_m, None, fwd_m, sub_m, cons(ins0, acc), chg)
            }
        } else {
            xa_air_r2v_blk_loop(insts, al_wrap((i + 1)), n, p0_m, p1_m, want_bin, vt, taken, lane_m, pair_m, skip_b, bin_m, None, fwd_m, sub_m, cons(ins0, acc), chg)
        }
    }
}

// local
fn xa_air_r2v_blks(blocks: Vec<Val>, b: i64, nb: i64, vt: Val, taken: Val, sub_m: Val, acc: Val, chg: Val) -> Val {
    if (b >= nb) {
        vec![xa_air_list_to_vec(reverse(acc)), sub_m, chg]
    } else {
        let blk = al_vec_ref(blocks, b);
        let iv = xa_air_blk_insts(blk);
        let ni = iv.len();
        let seeds = (if (ni >= 8) { xa_air_r2v_store_seeds(iv, 0, ni, None) } else { None });
        let dp = if seeds.is_none() {
            None
        } else {
            xa_air_r2v_def_pos(iv, 0, ni, HashMap::new(), HashMap::new())
        };
        let wr = if dp.is_none() {
            None
        } else {
            xa_air_r2v_want_walk(seeds, head(dp), tail(dp), HashMap::new(), HashMap::new(), HashMap::new(), 256)
        };
        let want_ld = (if wr.is_none() { None } else { head(wr) });
        let want_bin = (if wr.is_none() { None } else { tail(wr) });
        let ldms = if ((!want_ld.is_none()) && (want_ld.len() > 0)) {
            xa_air_r2v_build_ld_maps(
                map_keys(want_ld),
                want_ld,
                tail(dp),
                iv,
                vt,
                HashMap::new(),
                HashMap::new()
            )
        } else {
            None
        };
        let r = if ((!ldms.is_none()) && (head(ldms).len() > 0)) {
            xa_air_r2v_blk_loop(iv, 0, ni, head(ldms), tail(ldms), want_bin, vt, taken, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), None, HashMap::new(), HashMap::new(), None, None)
        } else {
            vec![iv, taken, HashMap::new(), None]
        };
        let nblk = if al_truthy(&(nth(3, r))) {
            xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                nth(0, r),
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            )
        } else {
            blk
        };
        let sm1 = if ((nth(2, r)).len() == 0) {
            sub_m
        } else {
            xa_air_r2m_merge_map(map_keys(nth(2, r)), nth(2, r), sub_m)
        };
        xa_air_r2v_blks(blocks, al_wrap((b + 1)), nb, vt, nth(1, r), sm1, cons(nblk, acc), (if al_truthy(&(chg)) { chg } else { nth(3, r) }))
    }
}

pub fn xa_air_opt_r2_slp2_fn(fn_: Val) -> Val {
    if ((!al_truthy(&(xa_air_opt_loop_enabled_p(fn_)))) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(fn_), "opt-size")))) {
        fn_
    } else {
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        let r = xa_air_r2v_blks(blocks, 0, nb, xa_air_fn_valtbl(fn_), HashMap::new(), HashMap::new(), None, None);
        if (!(al_truthy(&(nth(2, r))))) {
            fn_
        } else {
            let blks1 = nth(0, r);
            let sm = nth(1, r);
            if ((sm.len() > 0) && (!(al_truthy(&(xa_air_r2u_facts_clean_p(fn_, blocks, sm)))))) {
                fn_
            } else {
                let blks2 = (if (sm.len() == 0) { blks1 } else { xa_air_opt_apply_subst_blks(blks1, 0, nb, sm, None) });
                xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(fn_, blks2))
            }
        }
    }
}

/// Record derived-bound (`ubv:`/`ub8v:`) and dominating `ult` (`ul:`/`um:`) facts along one branch edge in dom-prop `ptr-m`.
pub fn xa_air_opt_dp_rel_edge(cinfo: Val, pol: Val, ptr_m: Val, srng: Val) -> Val {
    if (!pairp(cinfo)) {
        ptr_m
    } else {
        let op0 = head(cinfo);
        let op = (if al_truthy(&(pol)) { op0 } else { xa_air_opt_l_dp_neg_cmp(op0) });
        let a = nth(1, cinfo);
        let b = nth(2, cinfo);
        if ((op == "l.ult") &&
            al_eq(xa_air_v_op_tag(a), sym("var")) &&
            al_eq(xa_air_v_op_tag(b), sym("var"))) {
            let ia = xa_air_v_op_arg1(a);
            let lb = xa_air_v_op_arg1(b);
            let p1 = map_put(ptr_m, concat("ul:", concat(ia, concat(":", lb))), true);
            let ak = ptr_m.get(concat("ak:", ia));
            let br = (if ak.is_none() { None } else { srng.get(head(ak)) });
            if ((!ak.is_none()) &&
                pairp(br) &&
                (!head(br).is_none()) &&
                (head(br) >= 0) &&
                (!tail(br).is_none()) &&
                (tail(br) <= 4611686018427387903)) {
                let mk = concat("um:", concat(head(ak), concat(":", lb)));
                let old = p1.get(mk);
                let p2 = map_put(p1, concat("ul:", concat(head(ak), concat(":", lb))), true);
                if (numberp(old) && (old >= tail(ak))) {
                    p2
                } else {
                    map_put(p2, mk, tail(ak))
                }
            } else {
                p1
            }
        } else if ((op == "l.le") || (op == "l.lt") || (op == "l.ge") || (op == "l.gt")) {
            let sw = ((op == "l.ge") || (op == "l.gt"));
            let lo_op = (if al_truthy(&(sw)) { b } else { a });
            let hi_op = (if al_truthy(&(sw)) { a } else { b });
            let st_p = ((op == "l.lt") || (op == "l.gt"));
            if (!(al_eq(xa_air_v_op_tag(lo_op), sym("var")) && al_eq(xa_air_v_op_tag(hi_op), sym("var")))) {
                ptr_m
            } else {
                let an = xa_air_v_op_arg1(lo_op);
                let bn = xa_air_v_op_arg1(hi_op);
                let ra = srng.get(an);
                if (!(pairp(ra) && (!head(ra).is_none()) && (head(ra) >= 0))) {
                    ptr_m
                } else {
                    let b8 = ptr_m.get(concat("lb8:", bn));
                    let bu = ptr_m.get(concat("lb:", bn));
                    if (pairp(b8) && (al_wrap((tail(b8) + (if al_truthy(&(st_p)) { 1 } else { 0 }))) >= 1)) {
                        map_put(ptr_m, concat("ub8v:", an), cons(head(b8), al_wrap((tail(b8) + (if al_truthy(&(st_p)) { 1 } else { 0 })))))
                    } else if (pairp(bu) && (al_wrap((tail(bu) + (if al_truthy(&(st_p)) { 1 } else { 0 }))) >= 1)) {
                        map_put(ptr_m, concat("ubv:", an), cons(head(bu), al_wrap((tail(bu) + (if al_truthy(&(st_p)) { 1 } else { 0 })))))
                    } else {
                        ptr_m
                    }
                }
            }
        } else {
            ptr_m
        }
    }
}

/// True when `iv[i..end-1]` consists exclusively of strictly pure, non-trapping scalar instructions.
// local
fn xa_air_r2tc_pure_prefix_p(iv: Vec<Val>, i: i64, end: i64) -> Val {
    if (i >= end) {
        true
    } else {
        let op = (xa_air_inst_op(al_vec_ref(iv, i))).to_string();
        if ((op == "l.val.bits") ||
            (op == "l.eq") ||
            (op == "l.ne") ||
            (op == "l.lt") ||
            (op == "l.le") ||
            (op == "l.gt") ||
            (op == "l.ge") ||
            (op == "l.add") ||
            (op == "l.sub") ||
            (op == "l.bitcast") ||
            (op == "h.const")) {
            xa_air_r2tc_pure_prefix_p(iv, al_wrap((i + 1)), end)
        } else {
            None
        }
    }
}

/// True when every operand in `ops` is an immediate or a direct `(var p)` belonging to entry parameter set `pset`.
// local
fn xa_air_r2tc_args_in_params_p(ops: Val, pset: Val) -> Val {
    if ops.is_none() {
        true
    } else {
        let tg = xa_air_v_op_tag(head(ops));
        if (al_eq(tg, sym("imm-i")) ||
            al_eq(tg, sym("imm-f")) ||
            al_eq(tg, sym("imm-nil")) ||
            al_eq(tg, sym("imm-t")) ||
            al_eq(tg, sym("imm-sym")) ||
            (al_eq(tg, sym("var")) && pset.contains_key(xa_air_v_op_arg1(head(ops))))) {
            xa_air_r2tc_args_in_params_p(tail(ops), pset)
        } else {
            None
        }
    }
}

/// Match a self-recursive function whose entry block has a strictly pure prefix ending in `br (l.eq (l.val.bits p_k) K) base rec`
/// where `base` is empty and ends in `tailcall`/`tailcall.u` using ONLY entry parameters or immediates.
// local
fn xa_air_r2tc_match(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    let bi = xa_air_fn_blkidx(fn_);
    if ((nb < 3) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(fn_), "opt-size"))) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(fn_), "wproof-body")))) {
        None
    } else {
        let b0 = blocks[0];
        let iv0 = xa_air_blk_insts(b0);
        let n0 = iv0.len();
        let tm0 = xa_air_blk_term(b0);
        if (tm0.is_none() ||
            (!(xa_air_term_op(tm0).to_string() == "br")) ||
            (!xa_air_term_attrs(tm0).is_none()) ||
            (n0 < 2) ||
            (n0 > 4) ||
            (!(al_truthy(&(xa_air_r2tc_pure_prefix_p(iv0, 0, al_wrap((n0 - 1)))))))) {
            None
        } else {
            let ci = al_vec_ref(iv0, al_wrap((n0 - 1)));
            let cop = xa_air_inst_op(ci).to_string();
            let cas = xa_air_inst_args(ci);
            let tas = xa_air_term_args(tm0);
            let ok = if (cop == "l.eq") {
                if (xa_list_len(cas) == 2) {
                    if al_eq(xa_air_v_op_tag(nth(0, cas)), sym("var")) {
                        if al_eq(xa_air_v_op_tag(nth(1, cas)), sym("imm-i")) {
                            if al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, cas))))) {
                                (
                                    (xa_list_len(tas) >= 3) &&
                                    (
                                        al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")) &&
                                        (
                                            (xa_air_v_op_arg1(nth(0, tas)) == xa_air_v_dst_name(head(xa_air_inst_dsts(ci)))) &&
                                            (al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref")) && (nth(2, nth(1, tas))).is_none())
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
            };
            let bid = (if al_truthy(&(ok)) { bi.get((xa_air_v_op_arg1(nth(1, tas))).to_string()) } else { None });
            let bb = (if bid.is_none() { None } else { al_vec_ref(blocks, bid) });
            let tmb = (if bb.is_none() { None } else { xa_air_blk_term(bb) });
            let tcop = (if tmb.is_none() { "" } else { xa_air_term_op(tmb).to_string() });
            let pset = xa_air_opt_loop_dset(xa_air_blk_params(b0), HashMap::new());
            let tc_ok = if (!bb.is_none()) {
                if (xa_air_blk_insts(bb).len() == 0) {
                    if (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(bb), "handler"))))) {
                        if (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(bb), "loop-header"))))) {
                            if ((tcop == "tailcall") || (tcop == "tailcall.u")) {
                                if pairp(xa_air_term_args(tmb)) {
                                    if al_eq(xa_air_v_op_tag(head(xa_air_term_args(tmb))), sym("imm-sym")) {
                                        if (!(xa_air_v_op_arg1(head(xa_air_term_args(tmb))).to_string() == xa_air_fn_name(fn_).to_string())) {
                                            xa_air_r2tc_args_in_params_p(tail(xa_air_term_args(tmb)), pset)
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
            let pidx = if al_truthy(&(tc_ok)) {
                xa_air_r2rl_param_of(xa_air_v_op_arg1(nth(0, cas)), xa_air_blk_params(b0), iv0, iv0, 0)
            } else {
                -1
            };
            if (pidx < 0) {
                None
            } else {
                vec![
                    pidx,
                    xa_air_v_op_arg1(nth(1, cas)),
                    xa_air_term_args(tmb),
                    xa_air_term_attrs(tmb),
                    bid,
                    (if (tcop == "tailcall.u") { "call.u" } else { "call" })
                ]
            }
        }
    }
}

// local
fn xa_air_r2tc_find_call(blocks: Vec<Val>, b: i64, nb: i64, fname: Val, np: i64, nret: i64, skip_b: i64, inst_tgts: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let blk = al_vec_ref(blocks, b);
        if ((b == skip_b) ||
            al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) ||
            inst_tgts.contains_key(xa_air_blk_name(blk).to_string()) ||
            (!(al_truthy(&(xa_air_r2rl_no_reg_p(xa_air_blk_insts(blk), 0, xa_air_blk_insts(blk).len())))))) {
            xa_air_r2tc_find_call(blocks, al_wrap((b + 1)), nb, fname, np, nret, skip_b, inst_tgts)
        } else {
            let iv = xa_air_blk_insts(blk);
            let hit = xa_air_r2tc_find_inst(iv, 0, iv.len(), fname, np, nret);
            if hit.is_none() {
                xa_air_r2tc_find_call(blocks, al_wrap((b + 1)), nb, fname, np, nret, skip_b, inst_tgts)
            } else {
                cons(b, hit)
            }
        }
    }
}

// local
fn xa_air_r2tc_find_inst(insts: Vec<Val>, i: i64, n: i64, fname: Val, np: i64, nret: i64) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let ds = xa_air_inst_dsts(ins);
        let as_ = xa_air_inst_args(ins);
        if (((op == "call") || (op == "call.u")) &&
            (xa_list_len(ds) == nret) &&
            xa_air_inst_facts(ins).is_none() &&
            pairp(as_) &&
            al_eq(xa_air_v_op_tag(head(as_)), sym("imm-sym")) &&
            (xa_air_v_op_arg1(head(as_)).to_string() == fname) &&
            (xa_list_len(tail(as_)) == np)) {
            vec![i, ins]
        } else {
            xa_air_r2tc_find_inst(insts, al_wrap((i + 1)), n, fname, np, nret)
        }
    }
}

// local
fn xa_air_r2tc_fresh_dsts(ds: Val, pfx: Val, k: i64, vt: Val, taken: Val, dacc: Val, vacc: Val) -> Val {
    if ds.is_none() {
        vec![reverse(dacc), reverse(vacc), taken]
    } else {
        let d = head(ds);
        let nm = xa_air_opt_loop_fresh_blk(pfx, "", k, vt, taken);
        xa_air_r2tc_fresh_dsts(tail(ds), pfx, al_wrap((k + 1)), vt, map_put(taken, nm, true), cons(vec![nm, xa_air_v_dst_type(d)], dacc), cons(vec![sym("var"), nm], vacc))
    }
}

pub fn xa_air_opt_r2_rec_tc_peel_fn(fn_: Val) -> Val {
    let sp = xa_air_r2tc_match(fn_);
    if sp.is_none() {
        fn_
    } else {
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        let vt = xa_air_fn_valtbl(fn_);
        let bi = xa_air_fn_blkidx(fn_);
        let inst_tgts = xa_air_dbp_inst_tgts_blks(blocks, 0, nb, HashMap::new());
        let site = xa_air_r2tc_find_call(blocks, 1, nb, xa_air_fn_name(fn_).to_string(), xa_list_len(xa_air_fn_params(fn_)), xa_list_len(xa_air_fn_rets(fn_)), nth(4, sp), inst_tgts);
        if (site.is_none() ||
            inst_tgts.contains_key((xa_air_blk_name(al_vec_ref(blocks, nth(4, sp)))).to_string())) {
            fn_
        } else {
            let pidx = nth(0, sp);
            let kval = nth(1, sp);
            let tc_args = nth(2, sp);
            let tc_attrs = nth(3, sp);
            let bid = nth(0, site);
            let idx = nth(1, site);
            let cins = nth(2, site);
            let cds = xa_air_inst_dsts(cins);
            let cargs = tail(xa_air_inst_args(cins));
            let blk = al_vec_ref(blocks, bid);
            let iv = xa_air_blk_insts(blk);
            let ni = iv.len();
            let ps0 = xa_air_blk_params(blocks[0]);
            let pmap = xa_air_r2j_bind_params(ps0, cargs, HashMap::new());
            if (!(al_truthy(&(xa_air_r2u_facts_clean_p(fn_, blocks, pmap))))) {
                fn_
            } else {
                let argk = nth(pidx, cargs);
                let is_val = ((xa_air_v_param_type(nth(pidx, ps0))).to_string() == "val");
                let vb = xa_air_opt_loop_fresh_blk("_tcb_", "", 0, vt, HashMap::new());
                let cm = xa_air_opt_loop_fresh_blk("_tcc_", "", 0, vt, map_put(HashMap::new(), vb, true));
                let tk0 = map_put(map_put(HashMap::new(), vb, true), cm, true);
                let df = xa_air_r2tc_fresh_dsts(cds, "_tcf_", 0, vt, tk0, None, None);
                let ds = xa_air_r2tc_fresh_dsts(cds, "_tcs_", 0, vt, nth(2, df), None, None);
                let fnm = xa_air_opt_loop_fresh_blk("tc_fast_", "", 0, bi, HashMap::new());
                let snm = xa_air_opt_loop_fresh_blk("tc_slow_", "", 0, bi, map_put(HashMap::new(), fnm, true));
                let cnm = xa_air_opt_loop_fresh_blk(
                    "tc_cont_",
                    "",
                    0,
                    bi,
                    map_put(map_put(HashMap::new(), fnm, true), snm, true)
                );
                let pre_is = reverse(xa_air_opt_gvn_prefix(iv, 0, idx, None));
                let chk_is = if al_truthy(&(is_val)) {
                    vec![
                        xa_air_mk_inst(vec![vec![vb, "i64"]], "l.val.bits", vec![argk], None, None, None),
                        xa_air_mk_inst(
                            vec![vec![cm, "b1"]],
                            "l.eq",
                            vec![vec![sym("var"), vb], vec![sym("imm-i"), kval]],
                            None,
                            None,
                            None
                        )
                    ]
                } else {
                    vec![xa_air_mk_inst(vec![vec![cm, "b1"]], "l.eq", vec![argk, vec![sym("imm-i"), kval]], None, None, None)]
                };
                let nb_hd = xa_air_mk_blk(
                    bid,
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    xa_air_list_to_vec(xa_append_fast(pre_is, chk_is)),
                    xa_air_mk_term(
                        "br",
                        vec![vec![sym("var"), cm], vec![sym("blk-ref"), fnm, None], vec![sym("blk-ref"), snm, None]],
                        None,
                        None
                    ),
                    xa_air_blk_attrs(blk)
                );
                let f_args = cons(head(tc_args), xa_air_opt_subst_ops(tail(tc_args), pmap, None));
                let f_attrs = {
                    let mva = xa_air_v_get_attr(xa_air_inst_attrs(cins), "mv-exact");
                    if (mva.is_none() || (!((xa_air_v_get_attr(tc_attrs, "mv-exact")).is_none()))) {
                        tc_attrs
                    } else {
                        cons(vec!["mv-exact", mva], tc_attrs)
                    }
                };
                let nb_f = xa_air_mk_blk(
                    -1,
                    fnm,
                    None,
                    xa_air_list_to_vec(vec![xa_air_mk_inst(nth(0, df), nth(5, sp), f_args, None, xa_air_inst_src(cins), f_attrs)]),
                    xa_air_mk_term("jump", vec![vec![sym("blk-ref"), cnm, nth(1, df)]], None, None),
                    None
                );
                let nb_s = xa_air_mk_blk(
                    -1,
                    snm,
                    None,
                    xa_air_list_to_vec(
                        vec![
                            xa_air_mk_inst(
                                nth(0, ds),
                                xa_air_inst_op(cins),
                                xa_air_inst_args(cins),
                                xa_air_inst_facts(cins),
                                xa_air_inst_src(cins),
                                xa_air_inst_attrs(cins)
                            )
                        ]
                    ),
                    xa_air_mk_term("jump", vec![vec![sym("blk-ref"), cnm, nth(1, ds)]], None, None),
                    None
                );
                let nb_c = xa_air_mk_blk(
                    -1,
                    cnm,
                    cds,
                    xa_air_r1_vec_slice(iv, al_wrap((idx + 1)), ni, None),
                    xa_air_blk_term(blk),
                    xa_air_r2u_strip_lh(xa_air_blk_attrs(blk), None)
                );
                let blks1 = xa_air_r2_apply_edits(blocks, 0, nb, map_put(HashMap::new(), bid, nb_hd), None);
                xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn(fn_, xa_air_opt_l_append_blks(blks1, 0, nb, vec![nb_f, nb_s, nb_c], None)))
            }
        }
    }
}

pub fn xa_air_r2u_ren_he_insts(iv: Vec<Val>, i: i64, n: i64, vren: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ins = al_vec_ref(iv, i);
        xa_air_r2u_ren_he_insts(iv, al_wrap((i + 1)), n, vren, cons(
            xa_air_mk_inst(
                xa_air_inst_dsts(ins),
                xa_air_inst_op(ins),
                xa_air_r2u_ren_ops(xa_air_inst_args(ins), vren, HashMap::new(), "", "", "", None),
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            ),
            acc
        ))
    }
}

/// True when any target in `he-blk`'s terminator jumps back into `lset` (must reject in-place `he-clone-p`).
// local
fn xa_air_r2u_he_reenters_ops(ops: Val, lset: Val, bi: Val) -> Val {
    if ops.is_none() {
        None
    } else if al_eq(xa_air_v_op_tag(head(ops)), sym("blk-ref")) {
        let bid = bi.get(xa_air_v_op_arg1(head(ops)).to_string());
        if ((!bid.is_none()) && lset.contains_key(bid)) {
            true
        } else {
            xa_air_r2u_he_reenters_ops(tail(ops), lset, bi)
        }
    } else if al_eq(xa_air_v_op_tag(head(ops)), sym("sw-arm")) {
        xa_air_r2u_he_reenters_ops(cons(nth(2, head(ops)), tail(ops)), lset, bi)
    } else {
        xa_air_r2u_he_reenters_ops(tail(ops), lset, bi)
    }
}

pub fn xa_air_r2u_he_reenters_p(he_blk: Val, lset: Val, bi: Val) -> Val {
    let tm = xa_air_blk_term(he_blk);
    if tm.is_none() {
        None
    } else {
        xa_air_r2u_he_reenters_ops(xa_air_term_args(tm), lset, bi)
    }
}

/// True when SSA name is a hoisted or CSE'd 64-bit constant (`_lhk_*` or `_c64_*`) that must never be folded back inline.
pub fn xa_air_opt_r2_hoisted_var_p(name: Val) -> Val {
    if stringp(name) {
        if (name.len() >= 5) {
            al_or(string_eq_at(name, 0, "_lhk_"), || string_eq_at(name, 0, "_c64_"))
        } else {
            None
        }
    } else {
        None
    }
}

/// True when AIR operand references a hoisted 64-bit constant variable (`_lhk_*` or `_c64_*`).
pub fn xa_air_opt_r2_hoisted_op_p(opnd: Val) -> Val {
    if al_eq(xa_air_v_op_tag(opnd), sym("var")) {
        xa_air_opt_r2_hoisted_var_p(xa_air_v_op_arg1(opnd))
    } else {
        None
    }
}

/// Base-2 exponent in 1..63 for exact wrapping 64-bit powers of two (including -2^63 === 2^63 mod 2^64), else -1.
pub fn xa_air_opt_r2_pow2_exp64(n: Val) -> i64 {
    if ((!numberp(n)) || f64p(n)) {
        -1
    } else if (n == -9223372036854775808) {
        63
    } else if (n < 2) {
        -1
    } else {
        xa_air_opt_u64_pow2_exp(n)
    }
}

/// Wrapping signed 64-bit constant evaluation for l.add, l.sub, and l.mul using exact arbitrary-precision arithmetic.
pub fn xa_air_opt_r2_eval_bin64_arith(opstr: Val, a: Val, b: Val) -> Val {
    if (!(al_truthy(&(xa_air_opt_kb_word_p(a))) && al_truthy(&(xa_air_opt_kb_word_p(b))))) {
        None
    } else if (opstr == "l.mul") {
        cons(true, xa_air_opt_kb_wrap((a * b)))
    } else if (opstr == "l.add") {
        cons(true, xa_air_opt_kb_wrap((a + b)))
    } else if (opstr == "l.sub") {
        cons(true, xa_air_opt_kb_wrap((a - b)))
    } else {
        None
    }
}

/// Records non-hoisted wrapping `l.mul x C` shapes into `def-m` for downstream constant-multiply reassociation.
pub fn xa_air_opt_r2_rec_mul_def(def_m: Val, d0: Val, opstr: Val, a0: Val, a1: Val, ca: Val, cb: Val, valtbl: Val) -> Val {
    if (!(opstr == "l.mul")) {
        def_m
    } else if (al_eq(xa_air_v_op_tag(a0), sym("var")) &&
        (!cb.is_none()) &&
        al_truthy(&(xa_air_opt_kb_word_p(tail(cb)))) &&
        (!al_truthy(&(xa_air_opt_r2_hoisted_op_p(a1)))) &&
        ((xa_air_v_op_type(a0, valtbl)).to_string() == "i64")) {
        map_put(def_m, d0, vec![sym("mul-imm"), a0, tail(cb)])
    } else if (al_eq(xa_air_v_op_tag(a1), sym("var")) &&
        (!ca.is_none()) &&
        al_truthy(&(xa_air_opt_kb_word_p(tail(ca)))) &&
        (!al_truthy(&(xa_air_opt_r2_hoisted_op_p(a0)))) &&
        ((xa_air_v_op_type(a1, valtbl)).to_string() == "i64")) {
        map_put(def_m, d0, vec![sym("mul-imm"), a1, tail(ca)])
    } else {
        def_m
    }
}

/// Classifies combined wrapping 64-bit multiplier `c` on `x-op` into `'const`, `'copy`, `'neg`, `'shl`, or `'mul`.
// local
fn xa_air_opt_r2_mul_combine(x_op: Val, c: Val) -> Val {
    if (c == 0) {
        vec![sym("const"), None, 0]
    } else if (c == 1) {
        vec![sym("copy"), x_op, 0]
    } else if (c == -1) {
        vec![sym("neg"), x_op, 0]
    } else {
        let k = xa_air_opt_r2_pow2_exp64(c);
        if (k >= 1) {
            vec![sym("shl"), x_op, k]
        } else {
            vec![sym("mul"), x_op, c]
        }
    }
}

/// Matches wrapping 64-bit `(l.mul (l.mul x C1) C2)`, `(l.mul (l.shl x k) C2)`, and `(l.mul x -1)`.
/// Never touches hoisted `_lhk_*`/`_c64_*` constants or attributed instructions.
pub fn xa_air_opt_r2_match_mul_reassoc(opstr: Val, a0: Val, a1: Val, ca: Val, cb: Val, def_m: Val, attrs: Val) -> Val {
    if ((!(opstr == "l.mul")) ||
        (!attrs.is_none()) ||
        al_truthy(&(xa_air_opt_r2_hoisted_op_p(a0))) ||
        al_truthy(&(xa_air_opt_r2_hoisted_op_p(a1)))) {
        None
    } else {
        let vf = if al_eq(xa_air_v_op_tag(a0), sym("var")) {
            (if (!cb.is_none()) { xa_air_opt_kb_word_p(tail(cb)) } else { None })
        } else {
            None
        };
        let vs = if (!al_truthy(&(vf))) {
            if al_eq(xa_air_v_op_tag(a1), sym("var")) {
                (if (!ca.is_none()) { xa_air_opt_kb_word_p(tail(ca)) } else { None })
            } else {
                None
            }
        } else {
            None
        };
        let vop = (if al_truthy(&(vf)) { a0 } else { (if al_truthy(&(vs)) { a1 } else { None }) });
        let k2 = (if al_truthy(&(vf)) { tail(cb) } else { (if al_truthy(&(vs)) { tail(ca) } else { None }) });
        let dv = (if vop.is_none() { None } else { def_m.get(xa_air_v_op_arg1(vop)) });
        if vop.is_none() {
            None
        } else if (pairp(dv) && al_eq(head(dv), sym("mul-imm"))) {
            xa_air_opt_r2_mul_combine(nth(1, dv), xa_air_opt_kb_wrap((nth(2, dv) * k2)))
        } else if (pairp(dv) && al_eq(head(dv), sym("shl")) && (nth(2, dv) >= 1) && (nth(2, dv) <= 63)) {
            let c = xa_air_opt_kb_wrap((xa_air_opt_kb_pow2(nth(2, dv)) * k2));
            let pk = xa_air_opt_r2_pow2_exp64(c);
            if (c == 0) {
                vec![sym("const"), None, 0]
            } else if (pk >= 1) {
                vec![sym("shl"), nth(1, dv), pk]
            } else if ((nth(2, dv) < 3) && al_truthy(&(xa_air_opt_kb_imm32_p(c)))) {
                vec![sym("mul"), nth(1, dv), c]
            } else {
                None
            }
        } else if (k2 == -1) {
            vec![sym("neg"), vop, 0]
        } else {
            None
        }
    }
}

/// Emits a matched wrapping constant-mul rewrite (`const`/`copy`/`neg`/`shl`/`mul`) and resumes `xa-air-opt-l-sr-insts`.
pub fn xa_air_opt_r2_emit_mul_reassoc(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, blocks: Val, tag0_m: Val, ci64_m: Val, cb1_m: Val, not_b1_m: Val, def_m: Val, subst: Val, ext1: Val, tmp_id: Val, acc: Val, chg: Val, d0: Val, dsts: Val, facts: Val, isrc: Val, attrs: Val, ins: Val, fit61_m: Val, alloc_m: Val, fstore1: Val, mr: Val) -> Val {
    let mk = head(mr);
    let mx = nth(1, mr);
    let mv = nth(2, mr);
    if al_eq(mk, sym("const")) {
        let nins = xa_air_mk_inst(
            dsts,
            "l.add",
            vec![vec![sym("imm-i"), mv], vec![sym("imm-i"), 0]],
            facts,
            isrc,
            attrs
        );
        xa_air_opt_l_sr_insts(
            insts,
            al_wrap((i + 1)),
            n,
            valtbl,
            blocks,
            (if (al_mod(mv, 8) == 0) { map_put(tag0_m, d0, true) } else { tag0_m }),
            map_put(ci64_m, d0, mv),
            cb1_m,
            not_b1_m,
            def_m,
            map_put(subst, d0, vec![sym("imm-i"), mv]),
            vec![
                (if al_truthy(&(xa_air_l_fixnum_fits(mv))) { map_put(fit61_m, d0, true) } else { fit61_m }),
                alloc_m,
                fstore1
            ],
            tmp_id,
            xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
            true
        )
    } else if al_eq(mk, sym("copy")) {
        let cr = xa_air_opt_l_copy_to_op(d0, mx, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
        xa_air_opt_l_sr_insts(
            insts,
            al_wrap((i + 1)),
            n,
            valtbl,
            blocks,
            nth(1, cr),
            nth(2, cr),
            cb1_m,
            not_b1_m,
            nth(3, cr),
            nth(0, cr),
            vec![nth(4, cr), alloc_m, fstore1],
            tmp_id,
            xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true),
            true
        )
    } else if al_eq(mk, sym("neg")) {
        let nins = xa_air_mk_inst(dsts, "l.sub", vec![vec![sym("imm-i"), 0], mx], facts, isrc, attrs);
        let ndef = if (al_eq(xa_air_v_op_tag(mx), sym("var")) &&
                ((xa_air_v_op_type(mx, valtbl)).to_string() == "i64")) {
            map_put(def_m, d0, vec![sym("mul-imm"), mx, -1])
        } else {
            def_m
        };
        xa_air_opt_l_sr_insts(
            insts,
            al_wrap((i + 1)),
            n,
            valtbl,
            blocks,
            tag0_m,
            ci64_m,
            cb1_m,
            not_b1_m,
            ndef,
            subst,
            ext1,
            tmp_id,
            xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
            true
        )
    } else if al_eq(mk, sym("shl")) {
        let nins = xa_air_mk_inst(dsts, "l.shl", vec![mx, vec![sym("imm-i"), mv]], facts, isrc, attrs);
        let nt0 = if ((mv >= 3) || al_truthy(&(xa_air_opt_l_op_tag0_p(mx, tag0_m)))) {
            map_put(tag0_m, d0, true)
        } else {
            tag0_m
        };
        let d1 = map_put(def_m, d0, vec![sym("shl"), mx, mv]);
        let ndef = (if (mv == 3) { map_put(d1, "!s3!", true) } else { d1 });
        xa_air_opt_l_sr_insts(
            insts,
            al_wrap((i + 1)),
            n,
            valtbl,
            blocks,
            nt0,
            ci64_m,
            cb1_m,
            not_b1_m,
            ndef,
            subst,
            ext1,
            tmp_id,
            xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
            true
        )
    } else {
        let nins = xa_air_mk_inst(dsts, "l.mul", vec![mx, vec![sym("imm-i"), mv]], facts, isrc, attrs);
        let nt0 = if ((al_mod(mv, 8) == 0) || al_truthy(&(xa_air_opt_l_op_tag0_p(mx, tag0_m)))) {
            map_put(tag0_m, d0, true)
        } else {
            tag0_m
        };
        let ndef = map_put(def_m, d0, vec![sym("mul-imm"), mx, mv]);
        xa_air_opt_l_sr_insts(
            insts,
            al_wrap((i + 1)),
            n,
            valtbl,
            blocks,
            nt0,
            ci64_m,
            cb1_m,
            not_b1_m,
            ndef,
            subst,
            ext1,
            tmp_id,
            xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true),
            true
        )
    }
}

/// True when operand `op` has a cheap local witness of trailing zero bits for triggering KB analysis on `l.mul`.
// local
fn xa_air_opt_r2_kb_tz_arg_p(op: Val, valtbl: Val, blocks: Val) -> Val {
    let tg = xa_air_v_op_tag(op);
    if al_eq(tg, sym("imm-i")) {
        let k = xa_air_v_op_arg1(op);
        (numberp(k) && ((!f64p(k)) && (al_mod(k, 2) == 0)))
    } else if al_eq(tg, sym("var")) {
        let vn = xa_air_v_op_arg1(op);
        if al_truthy(&(xa_air_opt_r2_hoisted_var_p(vn))) {
            None
        } else {
            let d = xa_air_opt_kb_def_of(op, valtbl, blocks);
            if pairp(d) {
                {
                    let dop = head(d);
                    ((dop == "l.shl") || ((dop == "l.mul") || ((dop == "l.and") || (dop == "l.val.bits"))))
                }
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Cheap KB scan trigger: returns t when `l.mul` has BOTH operands with trailing zeros so KB can fold `tz(a)+tz(b) >= 64` to 0.
pub fn xa_air_opt_r2_kb_mul_trig_p(opstr: Val, c2: i64, ins: Val, valtbl: Val, blocks: Val) -> Val {
    if (!((c2 == 109) && (opstr == "l.mul"))) {
        None
    } else {
        let args = xa_air_inst_args(ins);
        if pairp(args) {
            if pairp(tail(args)) {
                if al_truthy(&(xa_air_opt_r2_kb_tz_arg_p(head(args), valtbl, blocks))) {
                    xa_air_opt_r2_kb_tz_arg_p(nth(1, args), valtbl, blocks)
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

/// Lexicographic `a < b` comparison on strings in pure Stage-0 Lisp for deterministic commutative operand ordering.
// local
fn xa_air_r2g_str_lt(a: String, b: String, i: i64, na: i64, nb: i64) -> bool {
    if (i >= na) {
        (na < nb)
    } else if (i >= nb) {
        None
    } else {
        let ca = al_at(a, i);
        let cb = al_at(b, i);
        if (ca < cb) {
            true
        } else if (ca > cb) {
            None
        } else {
            xa_air_r2g_str_lt(a, b, al_wrap((i + 1)), na, nb)
        }
    }
}

/// Self-delimiting key fragment for one scalar AIR-L operand (`var` or `imm-i`), else nil.
// local
fn xa_air_r2g_opnd_key(o: Val) -> Val {
    let tg = xa_air_v_op_tag(o);
    if al_eq(tg, sym("var")) {
        let vn = xa_air_v_op_arg1(o);
        if stringp(vn) {
            concat("v", vn.len().to_string(), ":", vn)
        } else {
            None
        }
    } else if al_eq(tg, sym("imm-i")) {
        let v = xa_air_v_op_arg1(o);
        if (numberp(v) && (!f64p(v))) {
            concat("i", v.to_string(), ";")
        } else {
            None
        }
    } else {
        None
    }
}

/// True when binary scalar op is commutative (`l.mul`, `l.xor`, `l.or`, `l.and`, `l.add`, `l.eq`, `l.ne`).
// local
fn xa_air_r2g_comm_p(op: Val) -> Val {
    (
        (op == "l.mul") ||
        (
            (op == "l.xor") ||
            ((op == "l.or") || ((op == "l.and") || ((op == "l.add") || ((op == "l.eq") || (op == "l.ne")))))
        )
    )
}

/// Canonical GVN key for same-block `b1` comparisons (`l.eq`/`l.ne`/`l.lt`..`l.uge`) feeding `l.select` CSE.
// local
fn xa_air_r2g_cmp_key(op: Val, args: Val) -> Val {
    if (!((xa_list_len(args) == 2) &&
        ((op == "l.eq") ||
            (op == "l.ne") ||
            (op == "l.lt") ||
            (op == "l.le") ||
            (op == "l.gt") ||
            (op == "l.ge") ||
            (op == "l.ult") ||
            (op == "l.ule") ||
            (op == "l.ugt") ||
            (op == "l.uge")))) {
        None
    } else {
        let k0 = xa_air_r2g_opnd_key(nth(0, args));
        let k1 = xa_air_r2g_opnd_key(nth(1, args));
        if (k0.is_none() || k1.is_none()) {
            None
        } else if (al_truthy(&(xa_air_r2g_comm_p(op))) &&
            al_truthy(&(xa_air_r2g_str_lt(k1, k0, 0, k1.len(), k0.len())))) {
            concat("#cmp|", op, "|", k1, "|", k0)
        } else {
            concat("#cmp|", op, "|", k0, "|", k1)
        }
    }
}

/// Canonical GVN key for `l.mul`, `l.xor`, `l.or`, `l.and`, `l.shl`, `l.shr`, `l.sar`, `l.add`, `l.sub`, or `l.select`.
pub fn xa_air_r2g_expr_key(op: Val, args: Val, allow_add_sel: Val) -> Val {
    if (al_truthy(&(allow_add_sel)) && (op == "l.select") && (xa_list_len(args) == 3)) {
        let k0 = xa_air_r2g_opnd_key(nth(0, args));
        let k1 = xa_air_r2g_opnd_key(nth(1, args));
        let k2 = xa_air_r2g_opnd_key(nth(2, args));
        if (k0.is_none() || k1.is_none() || k2.is_none()) {
            None
        } else {
            concat("#sel|", k0, "|", k1, "|", k2)
        }
    } else if (!(xa_list_len(args) == 2)) {
        None
    } else if (!((op == "l.mul") ||
        (op == "l.xor") ||
        (op == "l.or") ||
        (op == "l.and") ||
        (op == "l.shl") ||
        (op == "l.shr") ||
        (op == "l.sar") ||
        (al_truthy(&(allow_add_sel)) && ((op == "l.add") || (op == "l.sub"))))) {
        None
    } else if ((op == "l.add") &&
        al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-i")) &&
        (nth(1, args) == vec![sym("imm-i"), 0])) {
        None
    } else {
        let k0 = xa_air_r2g_opnd_key(nth(0, args));
        let k1 = xa_air_r2g_opnd_key(nth(1, args));
        if (k0.is_none() || k1.is_none()) {
            None
        } else if (al_truthy(&(xa_air_r2g_comm_p(op))) &&
            al_truthy(&(xa_air_r2g_str_lt(k1, k0, 0, k1.len(), k0.len())))) {
            concat("#bw|", op, "|", k1, "|", k0)
        } else {
            concat("#bw|", op, "|", k0, "|", k1)
        }
    }
}

/// Dom-prop fast-sub hook extending AIR-L GVN to `l.mul`, `l.xor`, `l.or`, `l.shr` (commutative canonicalized).
/// Leaves `l.shl`/`l.sar`/`l.and` intact for pre-R2 `uiv2`/`r1-bce-win`/`r2-post-dom` pattern matchers; all 7 ops
/// (`l.mul`, `l.xor`, `l.shr`, `l.shl`, `l.or`, `l.and`, `l.sar`) are GVN'd post-`uiv2` by `xa-air-opt-r2-gvn-fn`.
pub fn xa_air_opt_r2_dp_bw_mul_sub(op: Val, args: Val, valtbl: Val, add_m0: Val) -> Val {
    if (!((op == "l.mul") || (op == "l.xor") || (op == "l.or") || (op == "l.shr"))) {
        None
    } else {
        let k = xa_air_r2g_expr_key(op, args, None);
        if k.is_none() {
            None
        } else {
            let hit = add_m0.get(k);
            if hit.is_none() {
                cons(sym("rec"), k)
            } else {
                cons(sym("hit"), hit)
            }
        }
    }
}

/// Intersects two availability maps, retaining `k -> v` only when both maps bind `k` to the exact same SSA name `v`.
// local
fn xa_air_r2g_inter_ks(ks: Val, m1: Val, m2: Val, out: Val) -> Val {
    if ks.is_none() {
        out
    } else {
        let k = head(ks);
        let v1 = m1.get(k);
        let v2 = m2.get(k);
        xa_air_r2g_inter_ks(tail(ks), m1, m2, (if ((!v2.is_none()) && (v1 == v2)) { map_put(out, k, v1) } else { out }))
    }
}

/// Joins predecessor exit availability maps for a non-loop-header block; returns `(map)` if any predecessor is unvisited.
// local
fn xa_air_r2g_join_preds(ps: Val, exit_m: Val, acc: Val) -> Val {
    if ps.is_none() {
        if acc.is_none() {
            HashMap::new()
        } else {
            acc
        }
    } else {
        let em = exit_m.get(head(ps));
        if (em.is_none() || (em.len() == 0)) {
            HashMap::new()
        } else if acc.is_none() {
            xa_air_r2g_join_preds(tail(ps), exit_m, em)
        } else {
            let n1 = acc.len();
            let n2 = em.len();
            let nx = if (n1 <= n2) {
                xa_air_r2g_inter_ks(map_keys(acc), acc, em, HashMap::new())
            } else {
                xa_air_r2g_inter_ks(map_keys(em), em, acc, HashMap::new())
            };
            if (nx.len() == 0) {
                HashMap::new()
            } else {
                xa_air_r2g_join_preds(tail(ps), exit_m, nx)
            }
        }
    }
}

/// Scans one block for GC-call-free commutative bitwise/mul/shift/select GVN; wipes `av` and `b1-av` at every call/alloc/safepoint.
// local
fn xa_air_r2g_insts(insts: Vec<Val>, i: i64, n: i64, av: Val, b1_av: Val, subst: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![(if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { insts }), av, subst, chg]
    } else {
        let ins0 = al_vec_ref(insts, i);
        let ins = (if (subst.len() == 0) { ins0 } else { xa_air_opt_subst_inst(ins0, subst) });
        let sub_chg = (!(al_eq(ins, ins0)));
        let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
        let attrs = xa_air_inst_attrs(ins);
        let facts = xa_air_inst_facts(ins);
        let dsts = xa_air_inst_dsts(ins);
        let one = (pairp(dsts) && tail(dsts).is_none());
        let d0 = (if al_truthy(&(one)) { xa_air_v_dst_name(head(dsts)) } else { None });
        let dty = (if al_truthy(&(one)) { xa_air_v_dst_type(head(dsts)).to_string() } else { "" });
        let keep_acc = (if al_truthy(&(chg)) { cons(ins, acc) } else { (if al_truthy(&(sub_chg)) { cons(ins, xa_air_opt_gvn_prefix(insts, 0, i, None)) } else { None }) });
        if (!(al_truthy(&(xa_air_opt_l_dp_noncall_nogc_p(op, attrs))))) {
            xa_air_r2g_insts(insts, al_wrap((i + 1)), n, HashMap::new(), HashMap::new(), subst, keep_acc, (if al_truthy(&(chg)) { chg } else { sub_chg }))
        } else if (al_truthy(&(one)) &&
            (dty == "i64") &&
            facts.is_none() &&
            attrs.is_none() &&
            (!al_truthy(&(xa_air_opt_r2_hoisted_var_p(d0))))) {
            let k = xa_air_r2g_expr_key(op, xa_air_inst_args(ins), true);
            let hit = (if k.is_none() { None } else { av.get(k) });
            if (!hit.is_none()) {
                xa_air_r2g_insts(insts, al_wrap((i + 1)), n, av, b1_av, map_put(subst, d0, vec![sym("var"), hit]), (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) }), true)
            } else if (!k.is_none()) {
                xa_air_r2g_insts(insts, al_wrap((i + 1)), n, map_put(av, k, d0), b1_av, subst, keep_acc, (if al_truthy(&(chg)) { chg } else { sub_chg }))
            } else {
                xa_air_r2g_insts(insts, al_wrap((i + 1)), n, av, b1_av, subst, keep_acc, (if al_truthy(&(chg)) { chg } else { sub_chg }))
            }
        } else if (al_truthy(&(one)) && (dty == "b1") && facts.is_none() && attrs.is_none()) {
            let k = xa_air_r2g_cmp_key(op, xa_air_inst_args(ins));
            let hit = (if k.is_none() { None } else { b1_av.get(k) });
            if (!hit.is_none()) {
                xa_air_r2g_insts(insts, al_wrap((i + 1)), n, av, b1_av, map_put(subst, d0, vec![sym("var"), hit]), (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) }), true)
            } else if (!k.is_none()) {
                xa_air_r2g_insts(insts, al_wrap((i + 1)), n, av, map_put(b1_av, k, d0), subst, keep_acc, (if al_truthy(&(chg)) { chg } else { sub_chg }))
            } else {
                xa_air_r2g_insts(insts, al_wrap((i + 1)), n, av, b1_av, subst, keep_acc, (if al_truthy(&(chg)) { chg } else { sub_chg }))
            }
        } else {
            xa_air_r2g_insts(insts, al_wrap((i + 1)), n, av, b1_av, subst, keep_acc, (if al_truthy(&(chg)) { chg } else { sub_chg }))
        }
    }
}

/// Walks RPO blocks running `xa-air-r2g-insts` on non-cold blocks without ever stretching raw `i64` across calls/GC.
// local
fn xa_air_r2g_rpo(rpo: Val, blocks: Vec<Val>, preds_m: Val, inst_tgts: Val, exit_m: Val, subst: Val, edits: Val, chg: Val) -> Val {
    if rpo.is_none() {
        vec![edits, subst, chg]
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blocks, b);
        let bat = xa_air_blk_attrs(blk);
        let bnm = xa_air_blk_name(blk).to_string();
        let cold_p = al_or(xa_air_v_has_attr_p(bat, "cold"), || xa_air_v_has_attr_p(bat, "pwf-cold"));
        let reset_p = if (b == 0) {
            true
        } else {
            if al_truthy(&(cold_p)) {
                cold_p
            } else {
                al_or(
                    xa_air_v_has_attr_p(bat, "handler"),
                    || al_or(xa_air_v_has_attr_p(bat, "loop-header"), || inst_tgts.contains_key(bnm))
                )
            }
        };
        let av0 = if al_truthy(&(reset_p)) {
            HashMap::new()
        } else {
            xa_air_r2g_join_preds(preds_m.get(b), exit_m, None)
        };
        let iv = xa_air_blk_insts(blk);
        if al_truthy(&(cold_p)) {
            xa_air_r2g_rpo(tail(rpo), blocks, preds_m, inst_tgts, map_put(exit_m, b, HashMap::new()), subst, edits, chg)
        } else {
            let r = xa_air_r2g_insts(iv, 0, iv.len(), av0, HashMap::new(), subst, None, None);
            let tm0 = xa_air_blk_term(blk);
            let tm1 = if (tm0.is_none() || ((nth(2, r)).len() == 0)) {
                tm0
            } else {
                xa_air_opt_subst_term(tm0, nth(2, r))
            };
            let bchg = al_or(nth(3, r), || (!(al_eq(tm1, tm0))));
            let ed1 = if al_truthy(&(bchg)) {
                map_put(edits, b, xa_air_mk_blk(b, xa_air_blk_name(blk), xa_air_blk_params(blk), nth(0, r), tm1, bat))
            } else {
                edits
            };
            xa_air_r2g_rpo(tail(rpo), blocks, preds_m, inst_tgts, map_put(exit_m, b, nth(1, r)), nth(2, r), ed1, (if al_truthy(&(chg)) { chg } else { bchg }))
        }
    }
}

/// Post-`uiv2`/post-`r2u` R2 AIR-L GVN for commutative `l.mul`/`l.xor`/`l.or`/`l.and`/`l.add` + shifts/sub/select.
/// Strictly restricts cross-block reuse to GC-call-free dominating paths (R1-safe on x86-64 and AArch64).
pub fn xa_air_opt_r2_gvn_fn(fn_: Val) -> Val {
    if ((!al_truthy(&(xa_air_opt_loop_enabled_p(fn_)))) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(fn_), "ffi-export")))) {
        fn_
    } else {
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        if (nb == 0) {
            fn_
        } else {
            let blkidx = xa_air_fn_blkidx(fn_);
            let pri = if (nb == 1) {
                vec![HashMap::new(), vec![0], map_put(HashMap::new(), 0, 0)]
            } else {
                xa_air_opt_blks_pri(blocks, blkidx)
            };
            let inst_tgts = xa_air_dbp_inst_tgts_blks(blocks, 0, nb, HashMap::new());
            let r = xa_air_r2g_rpo(nth(1, pri), blocks, nth(0, pri), inst_tgts, HashMap::new(), HashMap::new(), HashMap::new(), None);
            if (!(al_truthy(&(nth(2, r))))) {
                fn_
            } else {
                let sm = nth(1, r);
                if ((sm.len() > 0) && (!(al_truthy(&(xa_air_r2u_facts_clean_p(fn_, blocks, sm)))))) {
                    fn_
                } else {
                    let b0 = xa_air_opt_h_merge_blks(blocks, 0, nb, nth(0, r), None);
                    let b1 = (if (sm.len() == 0) { b0 } else { xa_air_opt_apply_subst_blks(b0, 0, nb, sm, None) });
                    xa_air_opt_dce_fn(xa_air_opt_rebuild_fn_bi(fn_, b1, blkidx))
                }
            }
        }
    }
}

/// Collects single-dst instruction defs (`def-m`) and packed-vector length loads (`plen-m`) across all blocks.
// local
fn xa_air_r2t_prescan_is(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, def_m: Val, plen_m: Val) -> Val {
    if (i >= n) {
        cons(def_m, plen_m)
    } else {
        let ins = al_vec_ref(insts, i);
        let ds = xa_air_inst_dsts(ins);
        let one = (pairp(ds) && tail(ds).is_none());
        let d0 = (if al_truthy(&(one)) { xa_air_v_dst_name(head(ds)) } else { None });
        let op = (if al_truthy(&(one)) { xa_air_opt_licm_opstr(xa_air_inst_op(ins)) } else { "" });
        let args = (if al_truthy(&(one)) { xa_air_inst_args(ins) } else { None });
        let dm1 = (if al_truthy(&(one)) { map_put(def_m, d0, ins) } else { def_m });
        let is_plen = if al_truthy(&(one)) {
            if (op == "l.load") {
                if (xa_list_len(args) == 3) {
                    if al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-type")) {
                        if ((xa_air_v_op_arg1(nth(0, args))).to_string() == "i64") {
                            if al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) {
                                if (nth(2, args) == vec![sym("imm-i"), 3]) {
                                    xa_air_opt_licm_pvec_kind_p(xa_air_v_val_facts(xa_air_v_op_arg1(nth(1, args)), valtbl))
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
        xa_air_r2t_prescan_is(insts, al_wrap((i + 1)), n, valtbl, dm1, (if al_truthy(&(is_plen)) { map_put(plen_m, d0, true) } else { plen_m }))
    }
}

/// Block loop for `xa-air-r2t-prescan-is`.
// local
fn xa_air_r2t_prescan(blocks: Vec<Val>, b: i64, nb: i64, valtbl: Val, def_m: Val, plen_m: Val) -> Val {
    if (b >= nb) {
        cons(def_m, plen_m)
    } else {
        let iv = xa_air_blk_insts(al_vec_ref(blocks, b));
        let r = xa_air_r2t_prescan_is(iv, 0, iv.len(), valtbl, def_m, plen_m);
        xa_air_r2t_prescan(blocks, al_wrap((b + 1)), nb, valtbl, head(r), tail(r))
    }
}

/// True when `vn` is provably bounded `|vn| <= lim` (used for overflow-free `(x + 8*k) >> 3` and narrowing folds).
// local
fn xa_air_r2t_bounded_p(vn: Val, def_m: Val, valtbl: Val, bnd_m: Val, lim: Val) -> Val {
    if bnd_m.contains_key(vn) {
        (lim >= 1125899906842624)
    } else {
        let ins = def_m.get(vn);
        if ins.is_none() {
            None
        } else {
            let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
            let as_ = xa_air_inst_args(ins);
            if (((op == "l.zext") || (op == "l.sext")) && (xa_list_len(as_) == 2)) {
                let w = xa_air_opt_kb_width(xa_air_v_op_type(nth(1, as_), valtbl));
                ((w > 0) && (lim >= 4294967295))
            } else if ((op == "l.and") && (xa_list_len(as_) == 2)) {
                let k = (if al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) { xa_air_v_op_arg1(nth(1, as_)) } else { (if al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-i")) { xa_air_v_op_arg1(nth(0, as_)) } else { None }) });
                (numberp(k) && ((!f64p(k)) && ((k >= 0) && (k <= lim))))
            } else if ((op == "l.val.bits") && pairp(as_) && al_eq(xa_air_v_op_tag(head(as_)), sym("var"))) {
                let fs = xa_air_v_val_facts(xa_air_v_op_arg1(head(as_)), valtbl);
                let rg = (if al_truthy(&(xa_air_v_has_fact_p(fs, "fix"))) { xa_air_opt_kb_param_rng(fs) } else { None });
                (pairp(rg) && (((head(rg) * 8) >= (0 - lim)) && ((tail(rg) * 8) <= lim)))
            } else if ((op == "l.shl") &&
                (xa_list_len(as_) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) &&
                (nth(1, as_) == vec![sym("imm-i"), 3])) {
                xa_air_r2t_bounded_p(xa_air_v_op_arg1(nth(0, as_)), def_m, valtbl, bnd_m, al_div(lim, 8))
            } else {
                None
            }
        }
    }
}

/// True when `vn` is provably in signed `i32` (`[-2^31, 2^31-1]`) or unsigned `[0, hi]` range.
// local
fn xa_air_r2t_in_range_p(vn: Val, def_m: Val, valtbl: Val, signed_i32: Val, hi: Val) -> Val {
    let ins = def_m.get(vn);
    if ins.is_none() {
        None
    } else {
        let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
        let as_ = xa_air_inst_args(ins);
        if ((op == "l.zext") && (xa_list_len(as_) == 2)) {
            let w = xa_air_opt_kb_width(xa_air_v_op_type(nth(1, as_), valtbl));
            ((w > 0) && ((xa_air_opt_kb_pow2(w) - 1) <= hi))
        } else if (al_truthy(&(signed_i32)) && (op == "l.sext") && (xa_list_len(as_) == 2)) {
            let w = xa_air_opt_kb_width(xa_air_v_op_type(nth(1, as_), valtbl));
            ((w > 0) && (w <= 32))
        } else if ((op == "l.and") && (xa_list_len(as_) == 2)) {
            let k = (if al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) { xa_air_v_op_arg1(nth(1, as_)) } else { (if al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-i")) { xa_air_v_op_arg1(nth(0, as_)) } else { None }) });
            (numberp(k) && ((!f64p(k)) && ((k >= 0) && (k <= hi))))
        } else {
            None
        }
    }
}

/// True when `vn` has low 3 bits provably zero (`l.and _ (8*m)` or `l.val.bits` of `fix`).
// local
fn xa_air_r2t_tag0_p(vn: Val, def_m: Val, valtbl: Val) -> Val {
    let ins = def_m.get(vn);
    if ins.is_none() {
        None
    } else {
        let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
        let as_ = xa_air_inst_args(ins);
        if ((op == "l.val.bits") && pairp(as_) && al_eq(xa_air_v_op_tag(head(as_)), sym("var"))) {
            xa_air_v_has_fact_p(xa_air_v_val_facts(xa_air_v_op_arg1(head(as_)), valtbl), "fix")
        } else if ((op == "l.and") && (xa_list_len(as_) == 2)) {
            let k = (if al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) { xa_air_v_op_arg1(nth(1, as_)) } else { (if al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-i")) { xa_air_v_op_arg1(nth(0, as_)) } else { None }) });
            (numberp(k) && ((!f64p(k)) && (al_mod(k, 8) == 0)))
        } else {
            None
        }
    }
}

/// Matches `(l.add (var x) (i c))` / `(l.add (i c) (var x))` / `(l.sub (var x) (i c))` with `c = 8*k`, `|c| <= 2^56`.
/// Returns `(cons xn k)` or nil.
// local
fn xa_air_r2t_match_add8k(ins: Val) -> Val {
    if ins.is_none() {
        None
    } else {
        let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
        let as_ = xa_air_inst_args(ins);
        if (!(((op == "l.add") || (op == "l.sub")) && (xa_list_len(as_) == 2))) {
            None
        } else {
            let a0 = nth(0, as_);
            let a1 = nth(1, as_);
            let p = (if (al_eq(xa_air_v_op_tag(a0), sym("var")) && al_eq(xa_air_v_op_tag(a1), sym("imm-i"))) { cons(
                xa_air_v_op_arg1(a0),
                (if (op == "l.sub") { (0 - xa_air_v_op_arg1(a1)) } else { xa_air_v_op_arg1(a1) })
            ) } else { (if ((op == "l.add") &&
                al_eq(xa_air_v_op_tag(a1), sym("var")) &&
                al_eq(xa_air_v_op_tag(a0), sym("imm-i"))) { cons(xa_air_v_op_arg1(a1), xa_air_v_op_arg1(a0)) } else { None }) });
            if (pairp(p) &&
                numberp(tail(p)) &&
                (!f64p(tail(p))) &&
                (al_mod(tail(p), 8) == 0) &&
                (tail(p) >= -72057594037927936) &&
                (tail(p) <= 72057594037927936)) {
                cons(head(p), al_div(tail(p), 8))
            } else {
                None
            }
        }
    }
}

/// Counts all uses of SSA variable `vn` across instructions and terminators of `blocks[b..nb)`.
// local
fn xa_air_r2t_total_uses(blocks: Vec<Val>, b: i64, nb: i64, vn: Val, acc: i64) -> i64 {
    if (b >= nb) {
        acc
    } else {
        let blk = al_vec_ref(blocks, b);
        let iv = xa_air_blk_insts(blk);
        let a1 = xa_air_r2t_uses_is(iv, 0, iv.len(), vn, acc);
        let tm = xa_air_blk_term(blk);
        let a2 = (if tm.is_none() { a1 } else { xa_air_uiv_count_ops(xa_air_term_args(tm), vn, a1) });
        xa_air_r2t_total_uses(blocks, al_wrap((b + 1)), nb, vn, a2)
    }
}

/// Counts uses of `vn` across `insts[i..n)`.
// local
fn xa_air_r2t_uses_is(insts: Vec<Val>, i: i64, n: i64, vn: Val, acc: i64) -> i64 {
    if (i >= n) {
        acc
    } else {
        xa_air_r2t_uses_is(insts, al_wrap((i + 1)), n, vn, xa_air_uiv_count_ops(xa_air_inst_args(al_vec_ref(insts, i)), vn, acc))
    }
}

/// True when instruction `ins` is a single-occurrence foldable `l.loadx`/`l.storex` index use of `vn` with `0 <= d + k*sc <= 4095`.
// local
fn xa_air_r2t_foldable_memx_p(ins: Val, vn: Val, k: Val) -> bool {
    let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
    let args = xa_air_inst_args(ins);
    let al = xa_list_len(args);
    let is_ld = (op == "l.loadx");
    let is_st = (op == "l.storex");
    if al_truthy(&((if al_truthy(&(is_ld)) { is_ld } else { is_st }))) {
        if xa_air_inst_facts(ins).is_none() {
            if xa_air_inst_attrs(ins).is_none() {
                if al_truthy(&((if al_truthy(&(is_ld)) { ((al == 4) || (al == 5)) } else { ((al == 5) || (al == 6)) }))) {
                    if al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-type")) {
                        if al_eq(xa_air_v_op_tag(nth(2, args)), sym("var")) {
                            if (xa_air_v_op_arg1(nth(2, args)) == vn) {
                                if al_eq(xa_air_v_op_tag(nth(3, args)), sym("imm-i")) {
                                    if (!(al_truthy(&(xa_air_uiv_ops_mention_p(vec![nth(1, args)], vn, "__none__"))))) {
                                        if al_truthy(&(if al_truthy(&(is_ld)) {
                                                is_ld
                                            } else {
                                                (!(al_truthy(&(xa_air_uiv_ops_mention_p(
                                                    vec![(if (al == 6) { nth(5, args) } else { nth(4, args) })],
                                                    vn,
                                                    "__none__"
                                                )))))
                                            })) {
                                            {
                                                let sc = xa_air_v_op_arg1(nth(3, args));
                                                let has_d = (if al_truthy(&(is_ld)) { (al == 5) } else { (al == 6) });
                                                let d = (if (!al_truthy(&(has_d))) { 0 } else { (if al_eq(xa_air_v_op_tag(nth(4, args)), sym("imm-i")) { xa_air_v_op_arg1(nth(4, args)) } else { -1 }) });
                                                (
                                                    numberp(sc) &&
                                                    (
                                                        (!f64p(sc)) &&
                                                        (
                                                            ((sc == 1) || ((sc == 2) || ((sc == 4) || (sc == 8)))) &&
                                                            (numberp(d) && ((!f64p(d)) && (((d + (k * sc)) >= 0) && ((d + (k * sc)) <= 4095))))
                                                        )
                                                    )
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

/// Scans `insts[i..n)` stopping at the first call/GC barrier; returns `(cons count hit-barrier-p)` (`-1` on non-foldable use).
// local
fn xa_air_r2t_gcfree_is(insts: Vec<Val>, i: i64, n: i64, vn: Val, k: Val, acc: i64) -> Val {
    if (i >= n) {
        cons(acc, None)
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
        if (!(al_truthy(&(xa_air_opt_l_dp_noncall_nogc_p(op, xa_air_inst_attrs(ins)))))) {
            cons(acc, true)
        } else if (!(al_truthy(&(xa_air_uiv_ops_mention_p(xa_air_inst_args(ins), vn, "__none__"))))) {
            xa_air_r2t_gcfree_is(insts, al_wrap((i + 1)), n, vn, k, acc)
        } else if al_truthy(&(xa_air_r2t_foldable_memx_p(ins, vn, k))) {
            xa_air_r2t_gcfree_is(insts, al_wrap((i + 1)), n, vn, k, al_wrap((acc + 1)))
        } else {
            cons(-1, true)
        }
    }
}

/// Walks single-pred GC-free successor blocks from `(cur-b, cur-i)` counting foldable `l.loadx`/`l.storex` uses of `vn`.
// local
fn xa_air_r2t_gcfree_wl(wl: Val, blocks: Vec<Val>, blkidx: Val, preds_m: Val, vn: Val, k: Val, acc: i64, fuel: i64) -> i64 {
    if (wl.is_none() || (fuel <= 0)) {
        acc
    } else {
        let it = head(wl);
        let b = head(it);
        let i0 = tail(it);
        let blk = al_vec_ref(blocks, b);
        let iv = xa_air_blk_insts(blk);
        let sr = xa_air_r2t_gcfree_is(iv, i0, iv.len(), vn, k, acc);
        if (head(sr) < 0) {
            -1
        } else if al_truthy(&(tail(sr))) {
            xa_air_r2t_gcfree_wl(tail(wl), blocks, blkidx, preds_m, vn, k, head(sr), al_wrap((fuel - 1)))
        } else {
            let tm = xa_air_blk_term(blk);
            let top = (if tm.is_none() { "" } else { xa_air_term_op(tm).to_string() });
            let tas = (if tm.is_none() { None } else { xa_air_term_args(tm) });
            let nwl = xa_air_r2t_push_sp_succs(top, tas, blocks, blkidx, preds_m, tail(wl));
            xa_air_r2t_gcfree_wl(nwl, blocks, blkidx, preds_m, vn, k, head(sr), al_wrap((fuel - 1)))
        }
    }
}

/// Pushes single-pred non-loop non-cold `jump`/`br` target blocks onto worklist `wl`.
// local
fn xa_air_r2t_push_sp_succs(top: Val, tas: Val, blocks: Vec<Val>, blkidx: Val, preds_m: Val, wl: Val) -> Val {
    let refs = (if ((top == "jump") && pairp(tas)) { vec![head(tas)] } else { (if ((top == "br") && (xa_list_len(tas) >= 3)) { vec![nth(1, tas), nth(2, tas)] } else { None }) });
    xa_air_r2t_push_refs(refs, blocks, blkidx, preds_m, wl)
}

/// Appends eligible single-pred target blocks from `refs` onto `wl`.
// local
fn xa_air_r2t_push_refs(refs: Val, blocks: Vec<Val>, blkidx: Val, preds_m: Val, wl: Val) -> Val {
    if refs.is_none() {
        wl
    } else {
        let r = head(refs);
        let tid = if al_eq(xa_air_v_op_tag(r), sym("blk-ref")) {
            blkidx.get(xa_air_v_op_arg1(r).to_string())
        } else {
            None
        };
        let ps = (if tid.is_none() { None } else { preds_m.get(tid) });
        let ok = if (!tid.is_none()) {
            if pairp(ps) {
                if tail(ps).is_none() {
                    {
                        let at = xa_air_blk_attrs(al_vec_ref(blocks, tid));
                        (
                            (!(al_truthy(&(xa_air_v_has_attr_p(at, "cold"))))) &&
                            (
                                (!(al_truthy(&(xa_air_v_has_attr_p(at, "pwf-cold"))))) &&
                                (
                                    (!(al_truthy(&(xa_air_v_has_attr_p(at, "handler"))))) &&
                                    (!(al_truthy(&(xa_air_v_has_attr_p(at, "loop-header")))))
                                )
                            )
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
        };
        xa_air_r2t_push_refs(tail(refs), blocks, blkidx, preds_m, (if al_truthy(&(ok)) { cons(cons(tid, 0), wl) } else { wl }))
    }
}

/// True iff every use of `vn` in the whole function is a foldable `l.loadx`/`l.storex` index reachable without crossing a call/GC.
// local
fn xa_air_r2t_all_memx_uses_p(blocks: Vec<Val>, nb: i64, cur_b: i64, cur_i: i64, blkidx: Val, preds_m: Val, vn: Val, k: Val) -> bool {
    let tot = xa_air_r2t_total_uses(blocks, 0, nb, vn, 0);
    if (tot <= 0) {
        None
    } else {
        (xa_air_r2t_gcfree_wl(vec![cons(cur_b, al_wrap((cur_i + 1)))], blocks, blkidx, preds_m, vn, k, 0, 12) == tot)
    }
}

/// Matches `(= (d0 i64) (l.sar (var a) (i 3)))` where `a = x + 8*k` (defined in GC-free `ng-def`) and `x` cannot wrap 64-bit signed.
/// Returns `(list new-insts-rev tmp-id sar3-av1 addk-m1)` or nil.
// local
fn xa_air_r2t_try_sar3_add(d0: Val, dsts: Val, isrc: Val, args: Val, blocks: Vec<Val>, nb: i64, cur_b: i64, cur_i: i64, blkidx: Val, preds_m: Val, def_m: Val, ng_def: Val, valtbl: Val, bnd_m: Val, sar3_av: Val, addk_m: Val, tmp: i64) -> Val {
    if (!((xa_list_len(args) == 2) &&
        al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) &&
        (nth(1, args) == vec![sym("imm-i"), 3]))) {
        None
    } else {
        let ak = xa_air_r2t_match_add8k(ng_def.get(xa_air_v_op_arg1(nth(0, args))));
        if (ak.is_none() ||
            (!(al_truthy(&(xa_air_r2t_bounded_p(head(ak), def_m, valtbl, bnd_m, 1152921504606846975)))))) {
            None
        } else {
            let xn = head(ak);
            let k = tail(ak);
            let dx_ng = ng_def.get(xn);
            let dx = def_m.get(xn);
            let dxop_ng = (if dx_ng.is_none() { "" } else { xa_air_opt_licm_opstr(xa_air_inst_op(dx_ng)) });
            let dxas_ng = (if dx_ng.is_none() { None } else { xa_air_inst_args(dx_ng) });
            let dxop = (if dx.is_none() { "" } else { xa_air_opt_licm_opstr(xa_air_inst_op(dx)) });
            let hit = sar3_av.get(xn);
            if ((dxop_ng == "l.shl") &&
                (xa_list_len(dxas_ng) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, dxas_ng)), sym("var")) &&
                (nth(1, dxas_ng) == vec![sym("imm-i"), 3]) &&
                al_truthy(&(xa_air_r2t_bounded_p(xa_air_v_op_arg1(nth(0, dxas_ng)), def_m, valtbl, bnd_m, 144115188075855871)))) {
                let yn = xa_air_v_op_arg1(nth(0, dxas_ng));
                let ni = xa_air_mk_inst(dsts, "l.add", vec![vec![sym("var"), yn], vec![sym("imm-i"), k]], None, isrc, None);
                vec![vec![ni], tmp, sar3_av, map_put(addk_m, d0, cons(yn, k))]
            } else if (!hit.is_none()) {
                let ni = xa_air_mk_inst(dsts, "l.add", vec![vec![sym("var"), hit], vec![sym("imm-i"), k]], None, isrc, None);
                vec![vec![ni], tmp, sar3_av, map_put(addk_m, d0, cons(hit, k))]
            } else if ((dxop_ng == "l.and") &&
                (xa_list_len(dxas_ng) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, dxas_ng)), sym("var")) &&
                al_eq(xa_air_v_op_tag(nth(1, dxas_ng)), sym("imm-i")) &&
                al_truthy(&({
                    let m = xa_air_v_op_arg1(nth(1, dxas_ng));
                    (
                        numberp(m) &&
                        ((!f64p(m)) && ((m >= 0) && ((m <= 1152921504606846975) && (al_mod(m, 8) == 0))))
                    )
                })) &&
                al_truthy(&(xa_air_r2t_all_memx_uses_p(blocks, nb, cur_b, cur_i, blkidx, preds_m, d0, k)))) {
                let zn = xa_air_v_op_arg1(nth(0, dxas_ng));
                let m = xa_air_v_op_arg1(nth(1, dxas_ng));
                let dz = ng_def.get(zn);
                let dzop = (if dz.is_none() { "" } else { xa_air_opt_licm_opstr(xa_air_inst_op(dz)) });
                let dzas = (if dz.is_none() { None } else { xa_air_inst_args(dz) });
                if ((dzop == "l.sar") &&
                    (xa_list_len(dzas) == 2) &&
                    al_eq(xa_air_v_op_tag(nth(0, dzas)), sym("var")) &&
                    al_eq(xa_air_v_op_tag(nth(1, dzas)), sym("imm-i")) &&
                    al_truthy(&({
                        let s = xa_air_v_op_arg1(nth(1, dzas));
                        (numberp(s) && ((!f64p(s)) && ((s >= 1) && (s <= 60))))
                    }))) {
                    let s = xa_air_v_op_arg1(nth(1, dzas));
                    let fr1 = xa_air_opt_fresh_var("_r2ts_", tmp, valtbl);
                    let fr2 = xa_air_opt_fresh_var("_r2tm_", tail(fr1), valtbl);
                    let i1 = xa_air_mk_inst(
                        vec![vec![head(fr1), "i64"]],
                        "l.sar",
                        vec![nth(0, dzas), vec![sym("imm-i"), al_wrap((s + 3))]],
                        None,
                        isrc,
                        None
                    );
                    let i2 = xa_air_mk_inst(
                        vec![vec![head(fr2), "i64"]],
                        "l.and",
                        vec![vec![sym("var"), head(fr1)], vec![sym("imm-i"), al_div(m, 8)]],
                        None,
                        isrc,
                        None
                    );
                    let i3 = xa_air_mk_inst(
                        dsts,
                        "l.add",
                        vec![vec![sym("var"), head(fr2)], vec![sym("imm-i"), k]],
                        None,
                        isrc,
                        None
                    );
                    vec![
                        vec![i3, i2, i1],
                        tail(fr2),
                        map_put(sar3_av, xn, head(fr2)),
                        map_put(addk_m, d0, cons(head(fr2), k))
                    ]
                } else {
                    None
                }
            } else if ((dxop == "l.val.bits") &&
                al_truthy(&(xa_air_r2t_all_memx_uses_p(blocks, nb, cur_b, cur_i, blkidx, preds_m, d0, k)))) {
                let fr = xa_air_opt_fresh_var("_r2tu_", tmp, valtbl);
                let i1 = xa_air_mk_inst(
                    vec![vec![head(fr), "i64"]],
                    "l.sar",
                    vec![vec![sym("var"), xn], vec![sym("imm-i"), 3]],
                    None,
                    isrc,
                    None
                );
                let i2 = xa_air_mk_inst(
                    dsts,
                    "l.add",
                    vec![vec![sym("var"), head(fr)], vec![sym("imm-i"), k]],
                    None,
                    isrc,
                    None
                );
                vec![vec![i2, i1], tail(fr), map_put(sar3_av, xn, head(fr)), map_put(addk_m, d0, cons(head(fr), k))]
            } else {
                None
            }
        }
    }
}

/// Folds `(l.loadx/l.storex T base (var idx) sc [d] [val])` when `idx -> (base_idx . k)` in `addk-m` and `0 <= d+k*sc <= 4095`.
// local
fn xa_air_r2t_fold_memx(ins: Val, op: Val, args: Val, addk_m: Val) -> Val {
    let is_ld = (op == "l.loadx");
    let n = xa_list_len(args);
    let ok_n = (if al_truthy(&(is_ld)) { ((n == 4) || (n == 5)) } else { ((n == 5) || (n == 6)) });
    if (!(al_truthy(&(ok_n)) &&
        xa_air_inst_facts(ins).is_none() &&
        xa_air_inst_attrs(ins).is_none() &&
        al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-type")) &&
        al_eq(xa_air_v_op_tag(nth(2, args)), sym("var")) &&
        al_eq(xa_air_v_op_tag(nth(3, args)), sym("imm-i")))) {
        None
    } else {
        let hit = addk_m.get(xa_air_v_op_arg1(nth(2, args)));
        let sc = xa_air_v_op_arg1(nth(3, args));
        let has_d = (if al_truthy(&(is_ld)) { (n == 5) } else { (n == 6) });
        let d = (if (!al_truthy(&(has_d))) { 0 } else { (if al_eq(xa_air_v_op_tag(nth(4, args)), sym("imm-i")) { xa_air_v_op_arg1(nth(4, args)) } else { None }) });
        if (hit.is_none() ||
            d.is_none() ||
            (!numberp(sc)) ||
            f64p(sc) ||
            (!((sc == 1) || (sc == 2) || (sc == 4) || (sc == 8)))) {
            None
        } else {
            let nd = (d + (tail(hit) * sc));
            if ((nd >= 0) && (nd <= 4095)) {
                xa_air_mk_inst(
                    xa_air_inst_dsts(ins),
                    op,
                    if al_truthy(&(is_ld)) {
                        vec![nth(0, args), nth(1, args), vec![sym("var"), head(hit)], nth(3, args), vec![sym("imm-i"), nd]]
                    } else {
                        vec![
                            nth(0, args),
                            nth(1, args),
                            vec![sym("var"), head(hit)],
                            nth(3, args),
                            vec![sym("imm-i"), nd],
                            (if al_truthy(&(has_d)) { nth(5, args) } else { nth(4, args) })
                        ]
                    },
                    None,
                    xa_air_inst_src(ins),
                    None
                )
            } else {
                None
            }
        }
    }
}

/// Rewrites signed compare `(cmp (l.shl narrow 3) tag0_var)` -> `(cmp narrow tag0_sar3)` when `tag0_sar3` already exists.
// local
fn xa_air_r2t_try_cmp_shl3(ins: Val, op: Val, args: Val, def_m: Val, valtbl: Val, bnd_m: Val, sar3_av: Val) -> Val {
    if (!(((op == "l.eq") ||
            (op == "l.ne") ||
            (op == "l.lt") ||
            (op == "l.le") ||
            (op == "l.gt") ||
            (op == "l.ge")) &&
        (xa_list_len(args) == 2) &&
        xa_air_inst_facts(ins).is_none() &&
        al_truthy(&(xa_air_opt_l_sr_cmp_attrs_ok_p(xa_air_inst_attrs(ins)))) &&
        al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) &&
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")))) {
        None
    } else {
        let v0 = xa_air_v_op_arg1(nth(0, args));
        let v1 = xa_air_v_op_arg1(nth(1, args));
        let d0 = def_m.get(v0);
        let d1 = def_m.get(v1);
        let s0 = (
            (!d0.is_none()) &&
            (
                (xa_air_opt_licm_opstr(xa_air_inst_op(d0)) == "l.shl") &&
                (
                    (xa_list_len(xa_air_inst_args(d0)) == 2) &&
                    (
                        al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(d0))), sym("var")) &&
                        (nth(1, xa_air_inst_args(d0)) == vec![sym("imm-i"), 3])
                    )
                )
            )
        );
        let s1 = (
            (!al_truthy(&(s0))) &&
            (
                (!d1.is_none()) &&
                (
                    (xa_air_opt_licm_opstr(xa_air_inst_op(d1)) == "l.shl") &&
                    (
                        (xa_list_len(xa_air_inst_args(d1)) == 2) &&
                        (
                            al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(d1))), sym("var")) &&
                            (nth(1, xa_air_inst_args(d1)) == vec![sym("imm-i"), 3])
                        )
                    )
                )
            )
        );
        if (al_truthy(&(s0)) &&
            al_truthy(&(xa_air_r2t_tag0_p(v1, def_m, valtbl))) &&
            sar3_av.contains_key(v1)) {
            let n0 = xa_air_v_op_arg1(nth(0, xa_air_inst_args(d0)));
            if al_truthy(&(xa_air_r2t_bounded_p(n0, def_m, valtbl, bnd_m, 1152921504606846975))) {
                xa_air_mk_inst(
                    xa_air_inst_dsts(ins),
                    op,
                    vec![vec![sym("var"), n0], vec![sym("var"), sar3_av.get(v1)]],
                    None,
                    xa_air_inst_src(ins),
                    None
                )
            } else {
                None
            }
        } else if (al_truthy(&(s1)) &&
            al_truthy(&(xa_air_r2t_tag0_p(v0, def_m, valtbl))) &&
            sar3_av.contains_key(v0)) {
            let n1 = xa_air_v_op_arg1(nth(0, xa_air_inst_args(d1)));
            if al_truthy(&(xa_air_r2t_bounded_p(n1, def_m, valtbl, bnd_m, 1152921504606846975))) {
                xa_air_mk_inst(
                    xa_air_inst_dsts(ins),
                    op,
                    vec![vec![sym("var"), sar3_av.get(v0)], vec![sym("var"), n1]],
                    None,
                    xa_air_inst_src(ins),
                    None
                )
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Redundant width-mask / ext-of-trunc elimination (`l.and (l.zext narrow) full_mask`, `l.trunc (l.and x full_mask)`,
/// `l.sext/l.zext (l.trunc x)` when `x` already fits). Returns `('sub . var)`, `('inst . nins)`, or nil.
// local
fn xa_air_r2t_try_narrow(ins: Val, op: Val, args: Val, dty: Val, def_m: Val, valtbl: Val, and_m: Val, tr_m: Val) -> Val {
    if ((!xa_air_inst_facts(ins).is_none()) || (!xa_air_inst_attrs(ins).is_none())) {
        None
    } else if ((op == "l.and") && (dty == "i64") && (xa_list_len(args) == 2)) {
        let a0 = nth(0, args);
        let a1 = nth(1, args);
        let pr = (if (al_eq(xa_air_v_op_tag(a0), sym("var")) && al_eq(xa_air_v_op_tag(a1), sym("imm-i"))) { cons(xa_air_v_op_arg1(a0), xa_air_v_op_arg1(a1)) } else { (if (al_eq(xa_air_v_op_tag(a1), sym("var")) && al_eq(xa_air_v_op_tag(a0), sym("imm-i"))) { cons(xa_air_v_op_arg1(a1), xa_air_v_op_arg1(a0)) } else { None }) });
        let di = (if pr.is_none() { None } else { def_m.get(head(pr)) });
        if ((!di.is_none()) &&
            (xa_air_opt_licm_opstr(xa_air_inst_op(di)) == "l.zext") &&
            (xa_list_len(xa_air_inst_args(di)) == 2)) {
            let w = xa_air_opt_kb_width(xa_air_v_op_type(nth(1, xa_air_inst_args(di)), valtbl));
            let full = (if (w > 0) { (xa_air_opt_kb_pow2(w) - 1) } else { 0 });
            if ((w > 0) &&
                al_truthy(&(xa_air_opt_kb_word_p(tail(pr)))) &&
                (xa_air_opt_kb_and(tail(pr), full) == full)) {
                cons(sym("sub"), head(pr))
            } else {
                None
            }
        } else {
            None
        }
    } else if ((op == "l.trunc") &&
        (xa_list_len(args) == 2) &&
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("var"))) {
        let w = xa_air_opt_kb_width(dty);
        let hit = (if (w > 0) { and_m.get(xa_air_v_op_arg1(nth(1, args))) } else { None });
        let full = (if (w > 0) { (xa_air_opt_kb_pow2(w) - 1) } else { 0 });
        if (pairp(hit) && (xa_air_opt_kb_and(tail(hit), full) == full)) {
            cons(
                sym("inst"),
                xa_air_mk_inst(
                    xa_air_inst_dsts(ins),
                    "l.trunc",
                    vec![nth(0, args), vec![sym("var"), head(hit)]],
                    None,
                    xa_air_inst_src(ins),
                    None
                )
            )
        } else {
            None
        }
    } else if (((op == "l.sext") || (op == "l.zext")) &&
        (dty == "i64") &&
        (xa_list_len(args) == 2) &&
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("var"))) {
        let hit = tr_m.get(xa_air_v_op_arg1(nth(1, args)));
        if hit.is_none() {
            None
        } else {
            let tw = head(hit);
            let xv = tail(hit);
            if ((op == "l.sext") &&
                (tw == 32) &&
                al_truthy(&(xa_air_r2t_in_range_p(xv, def_m, valtbl, true, 2147483647)))) {
                cons(sym("sub"), xv)
            } else if ((op == "l.zext") &&
                (tw == 8) &&
                al_truthy(&(xa_air_r2t_in_range_p(xv, def_m, valtbl, None, 255)))) {
                cons(sym("sub"), xv)
            } else if ((op == "l.zext") &&
                (tw == 32) &&
                al_truthy(&(xa_air_r2t_in_range_p(xv, def_m, valtbl, None, 4294967295)))) {
                cons(sym("sub"), xv)
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Single-block instruction pass for `xa-air-opt-r2-tvec-clean-fn` (wipes GC-sensitive state on any call/safepoint).
// local
fn xa_air_r2t_insts(insts: Vec<Val>, i: i64, n: i64, blocks: Vec<Val>, nb: i64, cur_b: i64, blkidx: Val, preds_m: Val, def_m: Val, ng_def: Val, valtbl: Val, bnd_m: Val, sar3_av: Val, addk_m: Val, and_m: Val, tr_m: Val, subst: Val, tmp: i64, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![
            (if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { insts }),
            ng_def,
            sar3_av,
            addk_m,
            and_m,
            tr_m,
            subst,
            tmp,
            chg
        ]
    } else {
        let ins0 = al_vec_ref(insts, i);
        let ins = (if (subst.len() == 0) { ins0 } else { xa_air_opt_subst_inst(ins0, subst) });
        let sub_chg = (!(al_eq(ins, ins0)));
        let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
        let args = xa_air_inst_args(ins);
        let attrs = xa_air_inst_attrs(ins);
        let facts = xa_air_inst_facts(ins);
        let dsts = xa_air_inst_dsts(ins);
        let one = (pairp(dsts) && tail(dsts).is_none());
        let d0 = (if al_truthy(&(one)) { xa_air_v_dst_name(head(dsts)) } else { None });
        let dty = (if al_truthy(&(one)) { xa_air_v_dst_type(head(dsts)).to_string() } else { "" });
        let ng1 = (if al_truthy(&(one)) { map_put(ng_def, d0, ins) } else { ng_def });
        let keep_acc = (if al_truthy(&(chg)) { cons(ins, acc) } else { (if al_truthy(&(sub_chg)) { cons(ins, xa_air_opt_gvn_prefix(insts, 0, i, None)) } else { None }) });
        if (!(al_truthy(&(xa_air_opt_l_dp_noncall_nogc_p(op, attrs))))) {
            xa_air_r2t_insts(insts, al_wrap((i + 1)), n, blocks, nb, cur_b, blkidx, preds_m, def_m, HashMap::new(), valtbl, bnd_m, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), subst, tmp, keep_acc, (if al_truthy(&(chg)) { chg } else { sub_chg }))
        } else if (al_truthy(&(one)) && (op == "l.sar") && (dty == "i64") && facts.is_none() && attrs.is_none()) {
            let sr = xa_air_r2t_try_sar3_add(d0, dsts, xa_air_inst_src(ins), args, blocks, nb, cur_b, i, blkidx, preds_m, def_m, ng_def, valtbl, bnd_m, sar3_av, addk_m, tmp);
            if (!sr.is_none()) {
                let pfx = (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) });
                xa_air_r2t_insts(insts, al_wrap((i + 1)), n, blocks, nb, cur_b, blkidx, preds_m, def_m, ng_def, valtbl, bnd_m, nth(2, sr), nth(3, sr), and_m, tr_m, subst, nth(1, sr), xa_append_fast(nth(0, sr), pfx), true)
            } else {
                let s1 = if ((xa_list_len(args) == 2) &&
                        al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) &&
                        (nth(1, args) == vec![sym("imm-i"), 3])) {
                    map_put(sar3_av, xa_air_v_op_arg1(nth(0, args)), d0)
                } else {
                    sar3_av
                };
                xa_air_r2t_insts(insts, al_wrap((i + 1)), n, blocks, nb, cur_b, blkidx, preds_m, def_m, ng1, valtbl, bnd_m, s1, addk_m, and_m, tr_m, subst, tmp, keep_acc, (if al_truthy(&(chg)) { chg } else { sub_chg }))
            }
        } else if (((op == "l.loadx") || (op == "l.storex")) && (addk_m.len() > 0)) {
            let mf = xa_air_r2t_fold_memx(ins, op, args, addk_m);
            if (!mf.is_none()) {
                xa_air_r2t_insts(insts, al_wrap((i + 1)), n, blocks, nb, cur_b, blkidx, preds_m, def_m, ng1, valtbl, bnd_m, sar3_av, addk_m, and_m, tr_m, subst, tmp, cons(mf, (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) })), true)
            } else {
                xa_air_r2t_insts(insts, al_wrap((i + 1)), n, blocks, nb, cur_b, blkidx, preds_m, def_m, ng1, valtbl, bnd_m, sar3_av, addk_m, and_m, tr_m, subst, tmp, keep_acc, (if al_truthy(&(chg)) { chg } else { sub_chg }))
            }
        } else if (al_truthy(&(one)) && (dty == "b1") && (sar3_av.len() > 0)) {
            let cf = xa_air_r2t_try_cmp_shl3(ins, op, args, ng_def, valtbl, bnd_m, sar3_av);
            if (!cf.is_none()) {
                xa_air_r2t_insts(insts, al_wrap((i + 1)), n, blocks, nb, cur_b, blkidx, preds_m, def_m, ng1, valtbl, bnd_m, sar3_av, addk_m, and_m, tr_m, subst, tmp, cons(cf, (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) })), true)
            } else {
                xa_air_r2t_insts(insts, al_wrap((i + 1)), n, blocks, nb, cur_b, blkidx, preds_m, def_m, ng1, valtbl, bnd_m, sar3_av, addk_m, and_m, tr_m, subst, tmp, keep_acc, (if al_truthy(&(chg)) { chg } else { sub_chg }))
            }
        } else if (al_truthy(&(one)) &&
            ((op == "l.and") || (op == "l.trunc") || (op == "l.sext") || (op == "l.zext"))) {
            let nr = xa_air_r2t_try_narrow(ins, op, args, dty, ng_def, valtbl, and_m, tr_m);
            if (pairp(nr) && al_eq(head(nr), sym("sub"))) {
                xa_air_r2t_insts(insts, al_wrap((i + 1)), n, blocks, nb, cur_b, blkidx, preds_m, def_m, ng_def, valtbl, bnd_m, sar3_av, addk_m, and_m, tr_m, map_put(subst, d0, vec![sym("var"), tail(nr)]), tmp, (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) }), true)
            } else if (pairp(nr) && al_eq(head(nr), sym("inst"))) {
                xa_air_r2t_insts(insts, al_wrap((i + 1)), n, blocks, nb, cur_b, blkidx, preds_m, def_m, ng1, valtbl, bnd_m, sar3_av, addk_m, and_m, tr_m, subst, tmp, cons(tail(nr), (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) })), true)
            } else {
                let and1 = if ((op == "l.and") &&
                        (dty == "i64") &&
                        (xa_list_len(args) == 2) &&
                        al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) &&
                        al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")) &&
                        al_truthy(&(xa_air_opt_kb_word_p(xa_air_v_op_arg1(nth(1, args)))))) {
                    map_put(and_m, d0, cons(xa_air_v_op_arg1(nth(0, args)), xa_air_v_op_arg1(nth(1, args))))
                } else {
                    and_m
                };
                let tr1 = if ((op == "l.trunc") &&
                        (xa_list_len(args) == 2) &&
                        al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) &&
                        ((xa_air_v_op_type(nth(1, args), valtbl)).to_string() == "i64") &&
                        (xa_air_opt_kb_width(dty) > 0)) {
                    map_put(tr_m, d0, cons(xa_air_opt_kb_width(dty), xa_air_v_op_arg1(nth(1, args))))
                } else {
                    tr_m
                };
                xa_air_r2t_insts(insts, al_wrap((i + 1)), n, blocks, nb, cur_b, blkidx, preds_m, def_m, ng1, valtbl, bnd_m, sar3_av, addk_m, and1, tr1, subst, tmp, keep_acc, (if al_truthy(&(chg)) { chg } else { sub_chg }))
            }
        } else {
            let ak1 = if (al_truthy(&(one)) &&
                    (dty == "i64") &&
                    facts.is_none() &&
                    attrs.is_none() &&
                    ((op == "l.add") || (op == "l.sub")) &&
                    (xa_list_len(args) == 2)) {
                {
                    let a0 = nth(0, args);
                    let a1 = nth(1, args);
                    if (al_eq(xa_air_v_op_tag(a0), sym("var")) &&
                        al_eq(xa_air_v_op_tag(a1), sym("imm-i")) &&
                        al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(a1))))) {
                        map_put(addk_m, d0, cons(
                            xa_air_v_op_arg1(a0),
                            (if (op == "l.sub") { (0 - xa_air_v_op_arg1(a1)) } else { xa_air_v_op_arg1(a1) })
                        ))
                    } else if ((op == "l.add") &&
                        al_eq(xa_air_v_op_tag(a1), sym("var")) &&
                        al_eq(xa_air_v_op_tag(a0), sym("imm-i")) &&
                        al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(a0))))) {
                        map_put(addk_m, d0, cons(xa_air_v_op_arg1(a1), xa_air_v_op_arg1(a0)))
                    } else {
                        addk_m
                    }
                }
            } else {
                addk_m
            };
            xa_air_r2t_insts(insts, al_wrap((i + 1)), n, blocks, nb, cur_b, blkidx, preds_m, def_m, ng1, valtbl, bnd_m, sar3_av, ak1, and_m, tr_m, subst, tmp, keep_acc, (if al_truthy(&(chg)) { chg } else { sub_chg }))
        }
    }
}

/// Propagates `l.ult x pvec_len` bounds along a single-predecessor `br` true edge into `bnd-m`.
// local
fn xa_air_r2t_edge_bnd(pblk: Val, bnm: Val, def_m: Val, plen_m: Val, bnd_m: Val) -> Val {
    let tm = xa_air_blk_term(pblk);
    if (!((!tm.is_none()) &&
        (xa_air_term_op(tm).to_string() == "br") &&
        (xa_list_len(xa_air_term_args(tm)) >= 3) &&
        al_eq(xa_air_v_op_tag(nth(0, xa_air_term_args(tm))), sym("var")) &&
        al_eq(xa_air_v_op_tag(nth(1, xa_air_term_args(tm))), sym("blk-ref")) &&
        ((xa_air_v_op_arg1(nth(1, xa_air_term_args(tm)))).to_string() == bnm) &&
        (!((xa_air_v_op_arg1(nth(2, xa_air_term_args(tm)))).to_string() == bnm)))) {
        bnd_m
    } else {
        let ci = def_m.get(xa_air_v_op_arg1(nth(0, xa_air_term_args(tm))));
        if ((!ci.is_none()) &&
            (xa_air_opt_licm_opstr(xa_air_inst_op(ci)) == "l.ult") &&
            (xa_list_len(xa_air_inst_args(ci)) == 2) &&
            al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(ci))), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(ci))), sym("var")) &&
            plen_m.contains_key(xa_air_v_op_arg1(nth(1, xa_air_inst_args(ci))))) {
            map_put(bnd_m, xa_air_v_op_arg1(nth(0, xa_air_inst_args(ci))), true)
        } else {
            bnd_m
        }
    }
}

/// RPO walk for `xa-air-opt-r2-tvec-clean-fn` inheriting GC-free state only across single-pred non-loop non-cold edges.
// local
fn xa_air_r2t_rpo(rpo: Val, blocks: Vec<Val>, blkidx: Val, preds_m: Val, inst_tgts: Val, def_m: Val, plen_m: Val, valtbl: Val, ex_m: Val, subst: Val, tmp: i64, edits: Val, chg: Val) -> Val {
    if rpo.is_none() {
        vec![edits, subst, chg]
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blocks, b);
        let bat = xa_air_blk_attrs(blk);
        let bnm = xa_air_blk_name(blk).to_string();
        let cold_p = al_or(xa_air_v_has_attr_p(bat, "cold"), || xa_air_v_has_attr_p(bat, "pwf-cold"));
        let ps = preds_m.get(b);
        let sp = if ((b > 0) &&
                (!al_truthy(&(cold_p))) &&
                (!(al_truthy(&(xa_air_v_has_attr_p(bat, "handler"))))) &&
                (!(al_truthy(&(xa_air_v_has_attr_p(bat, "loop-header"))))) &&
                (!inst_tgts.contains_key(bnm)) &&
                pairp(ps) &&
                tail(ps).is_none()) {
            head(ps)
        } else {
            -1
        };
        let pst = (if (sp >= 0) { ex_m.get(sp) } else { None });
        let bnd0 = if pst.is_none() {
            HashMap::new()
        } else {
            xa_air_r2t_edge_bnd(al_vec_ref(blocks, sp), bnm, def_m, plen_m, nth(0, pst))
        };
        let ng0 = (if pst.is_none() { HashMap::new() } else { nth(1, pst) });
        let sar0 = (if pst.is_none() { HashMap::new() } else { nth(2, pst) });
        let ak0 = (if pst.is_none() { HashMap::new() } else { nth(3, pst) });
        let and0 = (if pst.is_none() { HashMap::new() } else { nth(4, pst) });
        let tr0 = (if pst.is_none() { HashMap::new() } else { nth(5, pst) });
        if al_truthy(&(cold_p)) {
            xa_air_r2t_rpo(tail(rpo), blocks, blkidx, preds_m, inst_tgts, def_m, plen_m, valtbl, ex_m, subst, tmp, edits, chg)
        } else {
            let iv = xa_air_blk_insts(blk);
            let r = xa_air_r2t_insts(iv, 0, iv.len(), blocks, blocks.len(), b, blkidx, preds_m, def_m, ng0, valtbl, bnd0, sar0, ak0, and0, tr0, subst, tmp, None, None);
            let tm0 = xa_air_blk_term(blk);
            let tm1 = if (tm0.is_none() || ((nth(6, r)).len() == 0)) {
                tm0
            } else {
                xa_air_opt_subst_term(tm0, nth(6, r))
            };
            let bchg = al_or(nth(8, r), || (!(al_eq(tm1, tm0))));
            let ed1 = if al_truthy(&(bchg)) {
                map_put(edits, b, xa_air_mk_blk(b, xa_air_blk_name(blk), xa_air_blk_params(blk), nth(0, r), tm1, bat))
            } else {
                edits
            };
            let ex1 = map_put(ex_m, b, vec![bnd0, nth(1, r), nth(2, r), nth(3, r), nth(4, r), nth(5, r)]);
            xa_air_r2t_rpo(tail(rpo), blocks, blkidx, preds_m, inst_tgts, def_m, plen_m, valtbl, ex1, nth(6, r), nth(7, r), ed1, (if al_truthy(&(chg)) { chg } else { bchg }))
        }
    }
}

/// General-purpose typed-vector / counted-loop AIR-L cleanup: `(x + 8*k) >> 3` folding into `l.loadx`/`l.storex`
/// displacements, `(l.shl narrow 3)` vs `tag0` compare untagging, and redundant width-mask/ext-of-trunc elimination.
pub fn xa_air_opt_r2_tvec_clean_fn(fn_: Val) -> Val {
    if ((!al_truthy(&(xa_air_opt_loop_enabled_p(fn_)))) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(fn_), "ffi-export")))) {
        fn_
    } else {
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        if (nb == 0) {
            fn_
        } else {
            let blkidx = xa_air_fn_blkidx(fn_);
            let valtbl = xa_air_fn_valtbl(fn_);
            let pri = if (nb == 1) {
                vec![HashMap::new(), vec![0], map_put(HashMap::new(), 0, 0)]
            } else {
                xa_air_opt_blks_pri(blocks, blkidx)
            };
            let ps = xa_air_r2t_prescan(blocks, 0, nb, valtbl, HashMap::new(), HashMap::new());
            let inst_tgts = xa_air_dbp_inst_tgts_blks(blocks, 0, nb, HashMap::new());
            let r = xa_air_r2t_rpo(nth(1, pri), blocks, blkidx, nth(0, pri), inst_tgts, head(ps), tail(ps), valtbl, HashMap::new(), HashMap::new(), 0, HashMap::new(), None);
            if (!(al_truthy(&(nth(2, r))))) {
                fn_
            } else {
                let sm = nth(1, r);
                if ((sm.len() > 0) && (!(al_truthy(&(xa_air_r2u_facts_clean_p(fn_, blocks, sm)))))) {
                    fn_
                } else {
                    let b0 = xa_air_opt_h_merge_blks(blocks, 0, nb, nth(0, r), None);
                    let b1 = (if (sm.len() == 0) { b0 } else { xa_air_opt_apply_subst_blks(b0, 0, nb, sm, None) });
                    xa_air_opt_dce_fn(xa_air_opt_rebuild_fn_bi(fn_, b1, blkidx))
                }
            }
        }
    }
}

/// Build a valid verified AIR-L 2-load window fixture whose `b3` has a backedge from `b4` (`lh-attr` toggles `loop-header`).
// local
fn xa_air_opt_r2_st_l2_src(lh_attr: String) -> Val {
    concat("(air-module r2_l2_back\n", "  (func l2_back ((m val ((kind u8-vec))) (x i64) (lim i64)) -> (i64) (attrs (effects read trap div noreturn) loop-opt)\n", "    (block entry ((m val ((kind u8-vec))) (x i64) (lim i64))\n", "      (= (ln i64) (l.load (type i64) m (i 3)))\n", "      (= (c1 b1) (l.ult x ln)) (br c1 (b2 x) (trapb)))\n", "    (block b2 ((p1 i64))\n", "      (= (ld1 i8) (l.loadx (type i8) m p1 (i 1) (i 11)))\n", "      (= (ex1 i64) (l.zext (type i64) ld1))\n", "      (= (x2 i64) (l.add x (i 1))) (= (c2 b1) (l.ult x2 ln)) (br c2 (b3 x2) (trapb)))\n", "    (block b3 ((p2 i64)) ", lh_attr, "\n", "      (= (ld2 i8) (l.loadx (type i8) m p2 (i 1) (i 11)))\n", "      (= (ex2 i64) (l.zext (type i64) ld2))\n", "      (= (sum i64) (l.add ex1 ex2)) (= (done b1) (l.ge sum lim)) (br done (exit sum) (b4)))\n", "    (block b4 () (= (nx i64) (l.and ex2 (i 7))) (jump (b3 nx)))\n", "    (block exit ((res i64)) (ret res))\n", "    (block trapb () (attrs cold) (trap (sym bounds)))))\n")
}

/// Check that `xa-air-opt-r1-load2-win-fn` rejects a `b3` with a backedge and keeps `xa-air-verify-mod` clean.
// local
fn xa_air_opt_r2_st_l2_ok_p(lh_attr: String) -> Val {
    let p = xa_air_parse_str(xa_air_opt_r2_st_l2_src(lh_attr));
    let m0 = (if al_truthy(&(xa_air_err_p(p))) { None } else { tail(p) });
    let v0 = (if m0.is_none() { None } else { xa_air_verify_mod(m0) });
    let f0 = (if m0.is_none() { None } else { head(xa_air_mod_funcs(m0)) });
    let f1 = (if f0.is_none() { None } else { xa_air_opt_r1_load2_win_fn(f0) });
    let v1 = if f1.is_none() {
        None
    } else {
        xa_air_verify_mod(xa_air_mk_mod("r2_l2_back", None, vec![f1], None))
    };
    (
        (!v0.is_none()) &&
        (
            (!head(v0).is_none()) &&
            (
                (!v1.is_none()) &&
                ((!head(v1).is_none()) && (xa_air_fn_blocks(f1).len() == xa_air_fn_blocks(f0).len()))
            )
        )
    )
}

/// Check that `xa-air-opt-r3-sink-dom-fn` preserves leading `h.refine` pinned-op prefix when sinking into a block.
// local
fn xa_air_opt_r2_st_r3sd_ok_p() -> Val {
    let s = concat("(air-module r2_r3sd_pin\n", "  (func sink_pin ((v val) (x i64) (c b1)) -> (i64) (attrs (effects read) loop-opt)\n", "    (block entry ((v val) (x i64) (c b1))\n", "      (= (k i64) (l.add x (i 7))) (br c (hot) (cold)))\n", "    (block hot ()\n", "      (= (vr val) (h.refine v (fact (kind vec))))\n", "      (= (ln i64) (l.load (type i64) vr (i 3)))\n", "      (= (res i64) (l.add ln k)) (ret res))\n", "    (block cold () (ret (i 0)))))\n");
    let p = xa_air_parse_str(s);
    let m0 = (if al_truthy(&(xa_air_err_p(p))) { None } else { tail(p) });
    let v0 = (if m0.is_none() { None } else { xa_air_verify_mod(m0) });
    let f0 = (if m0.is_none() { None } else { head(xa_air_mod_funcs(m0)) });
    let f1 = (if f0.is_none() { None } else { xa_air_opt_r3_sink_dom_fn(f0) });
    let v1 = if f1.is_none() {
        None
    } else {
        xa_air_verify_mod(xa_air_mk_mod("r2_r3sd_pin", None, vec![f1], None))
    };
    ((!v0.is_none()) && ((!head(v0).is_none()) && ((!v1.is_none()) && (!head(v1).is_none()))))
}

/// Soundness regressions: (1) SROA `l.shr` by 60/61/63 on non-negative fixnums folds to 0 without 61-bit wrap or div-by-zero,
/// (2) R1-H `load2-win` rejects loop-header/backedge `B3` blocks so `B2` dominance of `nb3` stays intact, and
/// (3) R3-W1B `sink-dom` inserts sunk defs after leading `h.refine` pinned ops instead of breaking the pinned prefix.
pub fn xa_air_opt_r2_selftest() -> Val {
    let sroa_u_ok = (
        (xa_air_sroa_pow2(59, 1) == 576460752303423488) &&
        (
            (xa_air_sroa_pow2(60, 1) == 1152921504606846976) &&
            (
                (xa_air_sroa_pow2(61, 1) == 2305843009213693952) &&
                (
                    (xa_air_sroa_fold_i64(
                        "l.shr",
                        vec![vec![sym("imm-i"), 1152921504606846975], vec![sym("imm-i"), 59]],
                        HashMap::new()
                    ) == 1) &&
                    (
                        (xa_air_sroa_fold_i64("l.shr", vec![vec![sym("imm-i"), 104], vec![sym("imm-i"), 60]], HashMap::new()) == 0) &&
                        (
                            (xa_air_sroa_fold_i64(
                                "l.shr",
                                vec![vec![sym("imm-i"), 1152921504606846975], vec![sym("imm-i"), 60]],
                                HashMap::new()
                            ) == 0) &&
                            (
                                (xa_air_sroa_fold_i64(
                                    "l.shr",
                                    vec![vec![sym("imm-i"), 1152921504606846975], vec![sym("imm-i"), 61]],
                                    HashMap::new()
                                ) == 0) &&
                                (xa_air_sroa_fold_i64(
                                    "l.shr",
                                    vec![vec![sym("imm-i"), 1152921504606846975], vec![sym("imm-i"), 63]],
                                    HashMap::new()
                                ) == 0)
                            )
                        )
                    )
                )
            )
        )
    );
    let s_sr = concat("(air-module r2_sroa_shr\n", "  (func sroa_shr61 ((x val)) -> (i64) (attrs (effects read alloc) loop-opt)\n", "    (block entry ((x val))\n", "      (= (v val) (h.vec.new x))\n", "      (= (hdr i64) (l.load (type i64) v (i -5)))\n", "      (= (q60 i64) (l.shr hdr (i 60))) (= (q61 i64) (l.shr hdr (i 61)))\n", "      (= (c0 b1) (l.eq q60 (i 0))) (br c0 (ok) (bad)))\n", "    (block ok () (ret q61))\n", "    (block bad () (ret (i 99)))))\n");
    let p_sr = xa_air_parse_str(s_sr);
    let m_sr = (if al_truthy(&(xa_air_err_p(p_sr))) { None } else { tail(p_sr) });
    let f_sr = (if m_sr.is_none() { None } else { xa_air_opt_sroa_fn(head(xa_air_mod_funcs(m_sr))) });
    let v_sr = if f_sr.is_none() {
        None
    } else {
        xa_air_verify_mod(xa_air_mk_mod("r2_sroa_shr", None, vec![f_sr], None))
    };
    let sroa_ok = (if al_truthy(&(sroa_u_ok)) { ((!v_sr.is_none()) && (!head(v_sr).is_none())) } else { None });
    let l2_lh_ok = xa_air_opt_r2_st_l2_ok_p("(attrs loop-header)");
    let l2_be_ok = xa_air_opt_r2_st_l2_ok_p("");
    let sd_pin_ok = xa_air_opt_r2_st_r3sd_ok_p();
    xa_air_opt_licm_st_fails(
        vec![
            xa_air_opt_licm_st_check(sroa_ok, "sroa-shr60-shr61-no-wrap-div0"),
            xa_air_opt_licm_st_check(l2_lh_ok, "r1-l2-reject-loop-header-b3"),
            xa_air_opt_licm_st_check(l2_be_ok, "r1-l2-reject-unmarked-backedge-b3"),
            xa_air_opt_licm_st_check(sd_pin_ok, "r3-sink-dom-after-pinned-refine")
        ],
        None
    )
}

/// Self-test guards for R2 typed-vec trunc width check and R3 dom-NCA sinking past pinned `h.refine` prefixes.
pub fn xa_air_opt_r2_st_guards_p() -> Val {
    let s1 = "(air-module r2_trm (func f ((x i8)) -> (i64) (attrs loop-opt) (block entry ((x i8)) (= (a i32) (l.zext (type i32) x)) (= (b i8) (l.trunc (type i8) a)) (= (c i64) (l.zext (type i64) b)) (ret c))))";
    let p1 = xa_air_parse_str(s1);
    let f1 = if al_truthy(&(xa_air_err_p(p1))) {
        None
    } else {
        xa_air_opt_r2_tvec_clean_fn(head(xa_air_mod_funcs(tail(p1))))
    };
    let v1 = if f1.is_none() {
        None
    } else {
        xa_air_verify_mod(xa_air_mk_mod("r2_trm", None, vec![f1], None))
    };
    let s2 = concat("(air-module r3_ref (func f ((c b1) (p val) (k i64)) -> (i64) (attrs loop-opt) ", "(block entry ((c b1) (p val) (k i64)) (= (s i64) (l.select c (i 8) (i 0))) (= (g b1) (l.eq k (i 0))) (br g t_blk f_blk)) ", "(block t_blk () (= (pr val) (h.refine p (fact fix))) (= (pb i64) (l.val.bits pr)) (= (r i64) (l.add pb s)) (ret r)) ", "(block f_blk () (ret (i 0)))))");
    let p2 = xa_air_parse_str(s2);
    let f2 = if al_truthy(&(xa_air_err_p(p2))) {
        None
    } else {
        xa_air_opt_r3_sink_dom_fn(head(xa_air_mod_funcs(tail(p2))))
    };
    let v2 = if f2.is_none() {
        None
    } else {
        xa_air_verify_mod(xa_air_mk_mod("r3_ref", None, vec![f2], None))
    };
    ((!v1.is_none()) && ((!head(v1).is_none()) && ((!v2.is_none()) && (!head(v2).is_none()))))
}

/// If `av` is defined by `(l.fix.word (var w))` in a block dominating `b`, return `w`, else nil.
pub fn xa_air_uiv2_fixword_src(av: Val, b: i64, valtbl: Val, blocks: Val, idom: Val) -> Val {
    let st = xa_air_opt_licm_site(av, valtbl, blocks);
    if (st.is_none() ||
        (nth(1, st)).is_none() ||
        (!(al_truthy(&(xa_air_v_dom_p(nth(0, st), b, idom)))))) {
        None
    } else {
        let ins = nth(1, st);
        let as_ = xa_air_inst_args(ins);
        if ((xa_air_opt_licm_opstr(xa_air_inst_op(ins)) == "l.fix.word") &&
            pairp(as_) &&
            tail(as_).is_none() &&
            al_eq(xa_air_v_op_tag(head(as_)), sym("var"))) {
            xa_air_v_op_arg1(head(as_))
        } else {
            None
        }
    }
}

/// Find an existing `(= (dn i64) (l.sar (var bn) (i 3)))` in instruction vector `iv[i..n)`, else nil.
pub fn xa_air_uiv2_find_sar3(iv: Vec<Val>, i: i64, n: i64, bn: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = al_vec_ref(iv, i);
        let as_ = xa_air_inst_args(ins);
        let ds = xa_air_inst_dsts(ins);
        if ((xa_air_opt_licm_opstr(xa_air_inst_op(ins)) == "l.sar") &&
            pairp(ds) &&
            pairp(as_) &&
            pairp(tail(as_)) &&
            al_eq(xa_air_v_op_tag(head(as_)), sym("var")) &&
            (xa_air_v_op_arg1(head(as_)) == bn) &&
            al_eq(xa_air_v_op_tag(head(tail(as_))), sym("imm-i")) &&
            (xa_air_v_op_arg1(head(tail(as_))) == 3)) {
            xa_air_v_dst_name(head(ds))
        } else {
            xa_air_uiv2_find_sar3(iv, al_wrap((i + 1)), n, bn)
        }
    }
}

