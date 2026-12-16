// [Alien pure view (rust) | 213 fns, 0 structs | 0 effectful]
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

/// Seed `s61-m` with every `i64` param whose `(range lo hi)` fact lies inside signed 61-bit `[-2^60, 2^60-1]`.
// local
fn xa_air_r22_seed_s61_ps(ps: Val, m: Val) -> Val {
    if ps.is_none() {
        m
    } else {
        let p = head(ps);
        let nm = xa_air_v_param_name(p);
        let ty = xa_air_v_param_type(p).to_string();
        let rg = xa_air_r18rf_range_fact(xa_air_v_param_facts(p));
        xa_air_r22_seed_s61_ps(tail(ps), if ((ty == "i64") &&
                pairp(rg) &&
                (head(rg) >= -1152921504606846976) &&
                (tail(rg) <= 1152921504606846975)) {
            map_put(m, nm, true)
        } else {
            m
        })
    }
}

/// Scan instructions of one block to mark every `i64` value guaranteed in `[-2^60, 2^60-1]` (`l.sar >= 3`, `l.sext`/`l.zext i32`).
// local
fn xa_air_r22_s61_iv(iv: Vec<Val>, i: i64, n: i64, vt: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let ins = al_vec_ref(iv, i);
        let op = xa_air_inst_op(ins).to_string();
        let as_ = xa_air_inst_args(ins);
        let ds = xa_air_inst_dsts(ins);
        let ok = if pairp(ds) {
            if tail(ds).is_none() {
                if (xa_air_v_param_type(head(ds)).to_string() == "i64") {
                    if (xa_list_len(as_) == 2) {
                        al_or(
                            if (op == "l.sar") {
                                if al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) {
                                    if al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, as_))))) {
                                        ((xa_air_v_op_arg1(nth(1, as_)) >= 3) && (xa_air_v_op_arg1(nth(1, as_)) <= 63))
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            },
                            || (
                                ((op == "l.sext") || (op == "l.zext")) &&
                                (
                                    al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) &&
                                    (
                                        ((xa_air_v_op_arg1(nth(0, as_))).to_string() == "i64") &&
                                        (
                                            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) &&
                                            ((xa_air_v_op_type(nth(1, as_), vt)).to_string() == "i32")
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
        };
        xa_air_r22_s61_iv(iv, al_wrap((i + 1)), n, vt, (if al_truthy(&(ok)) { map_put(m, xa_air_v_dst_name(head(ds)), true) } else { m }))
    }
}

/// Scan all blocks to collect initial `s61-m` and all block names targeted by any instruction-level `blk-ref`.
// local
fn xa_air_r22_s61_blks(blks: Vec<Val>, b: i64, nb: i64, vt: Val, m: Val) -> Val {
    if (b >= nb) {
        m
    } else {
        let blk = al_vec_ref(blks, b);
        let iv = xa_air_blk_insts(blk);
        let m1 = xa_air_r22_seed_s61_ps(xa_air_blk_params(blk), m);
        xa_air_r22_s61_blks(blks, al_wrap((b + 1)), nb, vt, xa_air_r22_s61_iv(iv, 0, iv.len(), vt, m1))
    }
}

/// Collect instruction-level `blk-ref` targets across `ops`.
// local
fn xa_air_r22_iref_ops(ops: Val, m: Val) -> Val {
    if ops.is_none() {
        m
    } else if al_eq(xa_air_v_op_tag(head(ops)), sym("blk-ref")) {
        xa_air_r22_iref_ops(tail(ops), map_put(m, xa_air_v_op_arg1(head(ops)).to_string(), true))
    } else {
        xa_air_r22_iref_ops(tail(ops), m)
    }
}

/// Collect instruction-level `blk-ref` targets across one block's instructions.
// local
fn xa_air_r22_iref_iv(iv: Vec<Val>, i: i64, n: i64, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        xa_air_r22_iref_iv(iv, al_wrap((i + 1)), n, xa_air_r22_iref_ops(xa_air_inst_args(al_vec_ref(iv, i)), m))
    }
}

/// Collect instruction-level `blk-ref` targets across all blocks.
// local
fn xa_air_r22_iref_blks(blks: Vec<Val>, b: i64, nb: i64, m: Val) -> Val {
    if (b >= nb) {
        m
    } else {
        let iv = xa_air_blk_insts(al_vec_ref(blks, b));
        xa_air_r22_iref_blks(blks, al_wrap((b + 1)), nb, xa_air_r22_iref_iv(iv, 0, iv.len(), m))
    }
}

/// Check whether every incoming terminator edge to `(bnm, pidx)` passes a value in `s61-m` (or fixnum imm or self `pnm`).
/// Returns `(cons ok-p non-self-p)`.
// local
fn xa_air_r22_in_ops(ops: Val, bnm: String, pidx: i64, pnm: String, s61_m: Val, ok: Val, nself: Val) -> Val {
    if ((!al_truthy(&(ok))) || ops.is_none()) {
        cons(ok, nself)
    } else {
        let a = head(ops);
        if (al_eq(xa_air_v_op_tag(a), sym("blk-ref")) && (xa_air_v_op_arg1(a).to_string() == bnm)) {
            let ea = xa_air_v_op_arg2(a);
            if (xa_list_len(ea) <= pidx) {
                cons(None, None)
            } else {
                let v = nth(pidx, ea);
                let tg = xa_air_v_op_tag(v);
                if (al_eq(tg, sym("var")) && (xa_air_v_op_arg1(v) == pnm)) {
                    xa_air_r22_in_ops(tail(ops), bnm, pidx, pnm, s61_m, ok, nself)
                } else if (al_eq(tg, sym("var")) && s61_m.contains_key(xa_air_v_op_arg1(v))) {
                    xa_air_r22_in_ops(tail(ops), bnm, pidx, pnm, s61_m, ok, true)
                } else if (al_eq(tg, sym("imm-i")) && al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(v))))) {
                    xa_air_r22_in_ops(tail(ops), bnm, pidx, pnm, s61_m, ok, true)
                } else {
                    cons(None, None)
                }
            }
        } else if al_eq(xa_air_v_op_tag(a), sym("sw-arm")) {
            xa_air_r22_in_ops(cons(nth(2, a), tail(ops)), bnm, pidx, pnm, s61_m, ok, nself)
        } else {
            xa_air_r22_in_ops(tail(ops), bnm, pidx, pnm, s61_m, ok, nself)
        }
    }
}

/// Walk all blocks' terminators checking incoming args for param `(bnm, pidx, pnm)`.
// local
fn xa_air_r22_param_s61_p(blks: Vec<Val>, b: i64, nb: i64, bnm: String, pidx: i64, pnm: String, s61_m: Val, nself: Val) -> bool {
    if (b >= nb) {
        nself
    } else {
        let tm = xa_air_blk_term(al_vec_ref(blks, b));
        let r = if tm.is_none() {
            cons(true, nself)
        } else {
            xa_air_r22_in_ops(xa_air_term_args(tm), bnm, pidx, pnm, s61_m, true, nself)
        };
        if (!al_truthy(&(head(r)))) {
            None
        } else {
            xa_air_r22_param_s61_p(blks, al_wrap((b + 1)), nb, bnm, pidx, pnm, s61_m, tail(r))
        }
    }
}

/// Promote block params of `blk` whose every incoming edge is already in `s61-m`.
// local
fn xa_air_r22_s61_blk_ps(ps: Val, pidx: i64, bnm: String, blks: Vec<Val>, nb: i64, s61_m: Val) -> Val {
    if ps.is_none() {
        s61_m
    } else {
        let p = head(ps);
        let nm = xa_air_v_param_name(p);
        let ty = xa_air_v_param_type(p).to_string();
        xa_air_r22_s61_blk_ps(tail(ps), al_wrap((pidx + 1)), bnm, blks, nb, if ((ty == "i64") &&
                (!s61_m.contains_key(nm)) &&
                al_truthy(&(xa_air_r22_param_s61_p(blks, 0, nb, bnm, pidx, nm, s61_m, None)))) {
            map_put(s61_m, nm, true)
        } else {
            s61_m
        })
    }
}

/// Promote `s61-m` across all non-handler blocks without instruction-level `blk-ref`s.
// local
fn xa_air_r22_s61_params(blks: Vec<Val>, b: i64, nb: i64, iref_m: Val, s61_m: Val) -> Val {
    if (b >= nb) {
        s61_m
    } else {
        let blk = al_vec_ref(blks, b);
        let bnm = xa_air_blk_name(blk).to_string();
        let s1 = if ((b == 0) ||
                al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) ||
                iref_m.contains_key(bnm)) {
            s61_m
        } else {
            xa_air_r22_s61_blk_ps(xa_air_blk_params(blk), 0, bnm, blks, nb, s61_m)
        };
        xa_air_r22_s61_params(blks, al_wrap((b + 1)), nb, iref_m, s1)
    }
}

/// True when `T` is a scalar memory type supported by alias-free `l.store -> l.load` forwarding / self-store DSE.
// local
fn xa_air_r22_mty_p(ty: String) -> bool {
    (
        (ty == "i8") ||
        ((ty == "i16") || ((ty == "i32") || ((ty == "i64") || ((ty == "f64") || (ty == "val")))))
    )
}

/// Derive sole-predecessor edge state `(list eq-m ne-m nn-m ld-m st-m)` for block `b` from `out-m`.
/// Inherits `eq-m`/`ne-m`/`nn-m` from `idom[b]`; inherits `ld-m`/`st-m` ONLY along a sole non-handler pred edge.
// local
fn xa_air_r22_edge_st(b: i64, blks: Vec<Val>, bi: Val, preds_m: Val, def_m: Val, vt: Val, iref_m: Val, out_m: Val, idom: Val) -> Val {
    let idb = idom.get(b);
    let id_st = (if ((b > 0) && (!idb.is_none()) && out_m.contains_key(idb)) { out_m.get(idb) } else { None });
    let eq0 = (if id_st.is_none() { HashMap::new() } else { nth(0, id_st) });
    let ne0 = (if id_st.is_none() { HashMap::new() } else { nth(1, id_st) });
    let nn0 = (if id_st.is_none() { HashMap::new() } else { nth(2, id_st) });
    let ps = preds_m.get(b);
    let bblk = (if (b > 0) { al_vec_ref(blks, b) } else { None });
    let bnm = (if bblk.is_none() { "" } else { xa_air_blk_name(bblk).to_string() });
    let sole_p = (
        (b > 0) &&
        (
            pairp(ps) &&
            (
                tail(ps).is_none() &&
                (
                    (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(bblk), "handler"))))) &&
                    (!iref_m.contains_key(bnm))
                )
            )
        )
    );
    let p_st = if (al_truthy(&(sole_p)) && out_m.contains_key(head(ps))) {
        out_m.get(head(ps))
    } else {
        None
    };
    let ld0 = (if p_st.is_none() { HashMap::new() } else { nth(3, p_st) });
    let st0 = (if p_st.is_none() { HashMap::new() } else { nth(4, p_st) });
    if (!al_truthy(&(sole_p))) {
        vec![eq0, ne0, nn0, ld0, st0]
    } else {
        let p = head(ps);
        let pblk = al_vec_ref(blks, p);
        let tm = xa_air_blk_term(pblk);
        let tas = (if tm.is_none() { None } else { xa_air_term_args(tm) });
        if (!((!tm.is_none()) &&
            (xa_air_term_op(tm).to_string() == "br") &&
            (xa_list_len(tas) == 3) &&
            al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref")) &&
            al_eq(xa_air_v_op_tag(nth(2, tas)), sym("blk-ref")))) {
            vec![eq0, ne0, nn0, ld0, st0]
        } else {
            let tb = bi.get((xa_air_v_op_arg1(nth(1, tas))).to_string());
            let fb = bi.get((xa_air_v_op_arg1(nth(2, tas))).to_string());
            if (tb.is_none() || fb.is_none() || (tb == fb) || ((!(b == tb)) && (!(b == fb)))) {
                vec![eq0, ne0, nn0, ld0, st0]
            } else {
                let is_t = (b == tb);
                let ci = def_m.get(xa_air_v_op_arg1(nth(0, tas)));
                let cop = (if ci.is_none() { "" } else { xa_air_inst_op(ci).to_string() });
                let cas = (if ci.is_none() { None } else { xa_air_inst_args(ci) });
                if (!((xa_list_len(cas) == 2) &&
                    al_eq(xa_air_v_op_tag(nth(0, cas)), sym("var")) &&
                    ((xa_air_v_op_type(nth(0, cas), vt)).to_string() == "i64") &&
                    al_eq(xa_air_v_op_tag(nth(1, cas)), sym("imm-i")) &&
                    al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, cas))))))) {
                    vec![eq0, ne0, nn0, ld0, st0]
                } else {
                    let x = xa_air_v_op_arg1(nth(0, cas));
                    let k = xa_air_v_op_arg1(nth(1, cas));
                    let eq1 = if (((cop == "l.eq") && al_truthy(&(is_t))) || ((cop == "l.ne") && (!al_truthy(&(is_t))))) {
                        map_put(eq0, x, k)
                    } else {
                        eq0
                    };
                    let ne_old = ne0.get(x);
                    let ne1 = if ((((cop == "l.eq") && (!al_truthy(&(is_t)))) || ((cop == "l.ne") && al_truthy(&(is_t)))) &&
                            (!(al_truthy(&(xa_air_r17sp_mem_i(ne_old, k))))) &&
                            (xa_list_len(ne_old) < 8)) {
                        map_put(ne0, x, cons(k, ne_old))
                    } else {
                        ne0
                    };
                    let nn1 = if (((cop == "l.lt") && (!al_truthy(&(is_t))) && (k >= 0)) ||
                            ((cop == "l.ge") && al_truthy(&(is_t)) && (k >= 0)) ||
                            ((cop == "l.le") && (!al_truthy(&(is_t))) && (k >= -1)) ||
                            ((cop == "l.gt") && al_truthy(&(is_t)) && (k >= -1)) ||
                            ((cop == "l.ult") && al_truthy(&(is_t)) && (k > 0)) ||
                            ((cop == "l.ule") && al_truthy(&(is_t)) && (k >= 0))) {
                        map_put(nn0, x, true)
                    } else {
                        nn0
                    };
                    vec![eq1, ne1, nn1, ld0, st0]
                }
            }
        }
    }
}

/// Rewrite one block's instructions for R22-A (eq/ne folding, sub-zero fold, 61-bit sar-shl unbox, self-store DSE & fwd).
// local
fn xa_air_r22_fold_iv(iv: Vec<Val>, i: i64, n: i64, vt: Val, def_m: Val, href_m: Val, s61_m: Val, eq_m: Val, ne_m: Val, nn_m: Val, ld_m: Val, st_m: Val, sub_m: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![
            (if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { iv }),
            def_m,
            ld_m,
            st_m,
            sub_m,
            chg
        ]
    } else {
        let ins = al_vec_ref(iv, i);
        let op = xa_air_inst_op(ins).to_string();
        let as_ = xa_air_inst_args(ins);
        let ds = xa_air_inst_dsts(ins);
        let plain = (xa_air_inst_attrs(ins).is_none() && xa_air_inst_facts(ins).is_none());
        let one_d = (if al_truthy(&(plain)) { (pairp(ds) && tail(ds).is_none()) } else { None });
        let dnm = (if al_truthy(&(one_d)) { xa_air_v_dst_name(head(ds)) } else { "" });
        let dty = (if al_truthy(&(one_d)) { xa_air_v_param_type(head(ds)).to_string() } else { "" });
        if (al_truthy(&(plain)) &&
            (op == "l.store") &&
            (xa_list_len(as_) == 4) &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) &&
            al_truthy(&(xa_air_r22_mty_p((xa_air_v_op_arg1(nth(0, as_))).to_string()))) &&
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i")) &&
            al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(2, as_))))) &&
            (xa_air_v_op_arg1(nth(2, as_)) >= 0)) {
            let ty = (xa_air_v_op_arg1(nth(0, as_))).to_string();
            let b = xa_air_v_op_arg1(nth(1, as_));
            let off = xa_air_v_op_arg1(nth(2, as_));
            let vop = xa_air_opt_subst_resolve(nth(3, as_), sub_m, 0);
            let key = concat(ty, "|", b, "|", off.to_string());
            let vnm = (if al_eq(xa_air_v_op_tag(vop), sym("var")) { xa_air_v_op_arg1(vop) } else { "" });
            let v_ok = ((!(vnm == "")) && ((xa_air_v_op_type(vop, vt)).to_string() == ty));
            if (al_truthy(&(v_ok)) && (ld_m.get(vnm) == key)) {
                xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, def_m, href_m, s61_m, eq_m, ne_m, nn_m, ld_m, st_m, sub_m, acc, true)
            } else {
                let st1 = (if al_truthy(&(v_ok)) { map_put(HashMap::new(), key, cons(vop, ty)) } else { HashMap::new() });
                xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, def_m, href_m, s61_m, eq_m, ne_m, nn_m, HashMap::new(), st1, sub_m, cons(ins, acc), chg)
            }
        } else if (al_truthy(&(one_d)) &&
            (op == "l.load") &&
            (xa_list_len(as_) == 3) &&
            al_truthy(&(xa_air_r22_mty_p(dty))) &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) &&
            ((xa_air_v_op_arg1(nth(0, as_))).to_string() == dty) &&
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i")) &&
            al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(2, as_))))) &&
            (xa_air_v_op_arg1(nth(2, as_)) >= 0)) {
            let key = concat(dty, "|", xa_air_v_op_arg1(nth(1, as_)), "|", (xa_air_v_op_arg1(nth(2, as_))).to_string());
            let hit = st_m.get(key);
            if (pairp(hit) && (tail(hit) == dty) && (!href_m.contains_key(dnm))) {
                xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, def_m, href_m, s61_m, eq_m, ne_m, nn_m, ld_m, st_m, map_put(sub_m, dnm, head(hit)), acc, true)
            } else {
                xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, def_m, href_m, s61_m, eq_m, ne_m, nn_m, map_put(ld_m, dnm, key), map_put(st_m, key, cons(vec![sym("var"), dnm], dty)), sub_m, cons(ins, acc), chg)
            }
        } else if (al_truthy(&(one_d)) &&
            ((op == "l.eq") || (op == "l.ne")) &&
            (dty == "b1") &&
            (xa_list_len(as_) == 2) &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) &&
            ((xa_air_v_op_type(nth(0, as_), vt)).to_string() == "i64") &&
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) &&
            al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, as_)))))) {
            let x0 = xa_air_v_op_arg1(nth(0, as_));
            let k0 = xa_air_v_op_arg1(nth(1, as_));
            let xi = (if (k0 == 0) { def_m.get(x0) } else { None });
            let xop = (if xi.is_none() { "" } else { xa_air_inst_op(xi).to_string() });
            let xas = (if xi.is_none() { None } else { xa_air_inst_args(xi) });
            let sub_ok = if (xop == "l.sub") {
                if xa_air_inst_attrs(xi).is_none() {
                    if xa_air_inst_facts(xi).is_none() {
                        if (xa_list_len(xas) == 2) {
                            if al_eq(xa_air_v_op_tag(nth(0, xas)), sym("var")) {
                                if ((xa_air_v_op_type(nth(0, xas), vt)).to_string() == "i64") {
                                    if al_eq(xa_air_v_op_tag(nth(1, xas)), sym("imm-i")) {
                                        xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, xas)))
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
            let x = (if al_truthy(&(sub_ok)) { xa_air_v_op_arg1(nth(0, xas)) } else { x0 });
            let k = (if al_truthy(&(sub_ok)) { xa_air_v_op_arg1(nth(1, xas)) } else { k0 });
            let is_eq = (op == "l.eq");
            let fold_v = (if ((eq_m.contains_key(x) && (eq_m.get(x) == k)) ||
                (al_truthy(&(sub_ok)) && eq_m.contains_key(x0) && (eq_m.get(x0) == 0))) { (if al_truthy(&(is_eq)) { sym("b1-t") } else { sym("b1-f") }) } else { (if (eq_m.contains_key(x) ||
                al_truthy(&(xa_air_r17sp_mem_i(ne_m.get(x), k))) ||
                (al_truthy(&(sub_ok)) &&
                    (eq_m.contains_key(x0) || al_truthy(&(xa_air_r17sp_mem_i(ne_m.get(x0), 0)))))) { (if al_truthy(&(is_eq)) { sym("b1-f") } else { sym("b1-t") }) } else { None }) });
            if (!fold_v.is_none()) {
                let ni = xa_air_mk_inst(
                    ds,
                    "l.eq",
                    if al_eq(fold_v, sym("b1-t")) {
                        vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 0]]
                    } else {
                        vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 1]]
                    },
                    None,
                    xa_air_inst_src(ins),
                    None
                );
                xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, map_put(def_m, dnm, ni), href_m, s61_m, eq_m, ne_m, nn_m, ld_m, st_m, sub_m, cons(ni, acc), true)
            } else if al_truthy(&(sub_ok)) {
                let ni = xa_air_mk_inst(ds, op, vec![nth(0, xas), nth(1, xas)], None, xa_air_inst_src(ins), None);
                xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, map_put(def_m, dnm, ni), href_m, s61_m, eq_m, ne_m, nn_m, ld_m, st_m, sub_m, cons(ni, acc), true)
            } else {
                xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, def_m, href_m, s61_m, eq_m, ne_m, nn_m, ld_m, st_m, sub_m, cons(ins, acc), chg)
            }
        } else if (al_truthy(&(one_d)) &&
            (op == "l.sar") &&
            (dty == "i64") &&
            (xa_list_len(as_) == 2) &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) &&
            (xa_air_v_op_arg1(nth(1, as_)) == 3)) {
            let xi = def_m.get(xa_air_v_op_arg1(nth(0, as_)));
            let xop = (if xi.is_none() { "" } else { xa_air_inst_op(xi).to_string() });
            let xas = (if xi.is_none() { None } else { xa_air_inst_args(xi) });
            let ni = if (((xop == "l.sub") || (xop == "l.add")) &&
                    (xa_list_len(xas) == 2) &&
                    al_eq(xa_air_v_op_tag(nth(0, xas)), sym("var")) &&
                    al_eq(xa_air_v_op_tag(nth(1, xas)), sym("imm-i")) &&
                    al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, xas)))))) {
                {
                    let k2 = xa_air_v_op_arg1(nth(1, xas));
                    let shi = def_m.get(xa_air_v_op_arg1(nth(0, xas)));
                    if (((k2 & 7) == 0) &&
                        (k2 >= -8192) &&
                        (k2 <= 8192) &&
                        (!shi.is_none()) &&
                        (xa_air_inst_op(shi).to_string() == "l.shl") &&
                        (xa_list_len(xa_air_inst_args(shi)) == 2) &&
                        al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(shi))), sym("var")) &&
                        al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(shi))), sym("imm-i")) &&
                        (xa_air_v_op_arg1(nth(1, xa_air_inst_args(shi))) == 3)) {
                        let wnm = xa_air_v_op_arg1(nth(0, xa_air_inst_args(shi)));
                        let dk = (k2 >> 3);
                        let delta = (if (xop == "l.sub") { al_wrap((0 - dk)) } else { dk });
                        if (s61_m.contains_key(wnm) &&
                            ((delta == 0) || ((delta < 0) && (delta >= -1024) && nn_m.contains_key(wnm)))) {
                            xa_air_mk_inst(
                                ds,
                                xop,
                                vec![vec![sym("var"), wnm], vec![sym("imm-i"), dk]],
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
            } else {
                None
            };
            if (!ni.is_none()) {
                xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, map_put(def_m, dnm, ni), href_m, s61_m, eq_m, ne_m, nn_m, ld_m, st_m, sub_m, cons(ni, acc), true)
            } else {
                xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, def_m, href_m, s61_m, eq_m, ne_m, nn_m, ld_m, st_m, sub_m, cons(ins, acc), chg)
            }
        } else if (al_truthy(&(xa_air_r17sp_pure_op_p(op))) || (op == "l.load") || (op == "l.loadx")) {
            xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, def_m, href_m, s61_m, eq_m, ne_m, nn_m, ld_m, st_m, sub_m, cons(ins, acc), chg)
        } else {
            xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, def_m, href_m, s61_m, eq_m, ne_m, nn_m, HashMap::new(), HashMap::new(), sub_m, cons(ins, acc), chg)
        }
    }
}

/// RPO walk for R22-A across all blocks of a function.
// local
fn xa_air_r22_rpo(rpo: Val, blks: Vec<Val>, bi: Val, preds_m: Val, idom: Val, vt: Val, def_m: Val, href_m: Val, iref_m: Val, s61_m: Val, nb: i64, out_m: Val, sub_m: Val, edits: Val, chg: Val) -> Val {
    if rpo.is_none() {
        vec![xa_air_r2_apply_edits(blks, 0, nb, edits, None), sub_m, chg]
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blks, b);
        let iv = xa_air_blk_insts(blk);
        let es = xa_air_r22_edge_st(b, blks, bi, preds_m, def_m, vt, iref_m, out_m, idom);
        let r = xa_air_r22_fold_iv(iv, 0, iv.len(), vt, def_m, href_m, s61_m, nth(0, es), nth(1, es), nth(2, es), nth(3, es), nth(4, es), sub_m, None, None);
        let bchg = nth(5, r);
        let edits1 = if al_truthy(&(bchg)) {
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
        let ost = vec![nth(0, es), nth(1, es), nth(2, es), nth(2, r), nth(3, r)];
        xa_air_r22_rpo(tail(rpo), blks, bi, preds_m, idom, vt, nth(1, r), href_m, iref_m, s61_m, nb, map_put(out_m, b, ost), nth(4, r), edits1, (if al_truthy(&(chg)) { chg } else { bchg }))
    }
}

/// Extract `(len-is N)` when facts list `fs` carries both `(kind i32-vec)` and `(len-is N)` (`N > 0`), else -1.
// local
fn xa_air_r22_facts_i32len(fs: Val, has_k: Val, n: i64) -> i64 {
    if fs.is_none() {
        if (al_truthy(&(has_k)) && (n > 0)) {
            n
        } else {
            -1
        }
    } else if (pairp(head(fs)) &&
        (head(head(fs)).to_string() == "kind") &&
        pairp(tail(head(fs))) &&
        (head(tail(head(fs))).to_string() == "i32-vec")) {
        xa_air_r22_facts_i32len(tail(fs), true, n)
    } else if (pairp(head(fs)) &&
        (head(head(fs)).to_string() == "len-is") &&
        pairp(tail(head(fs))) &&
        al_truthy(&(xa_air_s3_fixnum_p(head(tail(head(fs)))))) &&
        (head(tail(head(fs))) > 0)) {
        xa_air_r22_facts_i32len(tail(fs), has_k, head(tail(head(fs))))
    } else {
        xa_air_r22_facts_i32len(tail(fs), has_k, n)
    }
}

/// Find `(kind i32-vec) (len-is N)` in parameter list `ps` for `base`, else -1.
// local
fn xa_air_r22_param_i32len(ps: Val, base: String) -> i64 {
    if ps.is_none() {
        -1
    } else if (xa_air_v_param_name(head(ps)) == base) {
        xa_air_r22_facts_i32len(xa_air_v_param_facts(head(ps)), None, -1)
    } else {
        xa_air_r22_param_i32len(tail(ps), base)
    }
}

/// Proven `i32-vec` length of `base` dominating block `b1`, or -1.
// local
fn xa_air_r22_i32v_len(fn_: Val, blks: Vec<Val>, base: String, b1: i64, vt: Val, def_m: Val, idom: Val, nb: i64) -> i64 {
    let pl = xa_air_r22_param_i32len(xa_air_fn_params(fn_), base);
    if (pl > 0) {
        pl
    } else {
        let ve = vt.get(base);
        let db = (if ve.is_none() { -1 } else { nth(3, ve) });
        if ((!numberp(db)) ||
            (db < 0) ||
            (!((db == b1) || al_truthy(&(xa_air_r1_dom_p(db, b1, idom, nb)))))) {
            -1
        } else {
            let bpl = xa_air_r22_param_i32len(xa_air_blk_params(al_vec_ref(blks, db)), base);
            if (bpl > 0) {
                bpl
            } else {
                let ins = def_m.get(base);
                if ins.is_none() {
                    -1
                } else {
                    xa_air_r22_facts_i32len(xa_air_inst_facts(ins), None, -1)
                }
            }
        }
    }
}

/// True when instruction `ins` in `B2` is safe to speculate into `B1` (pure non-trapping ALU/cast or proven-in-bounds `i32-vec` load).
// local
fn xa_air_r22_za_inst_ok_p(ins: Val, fn_: Val, blks: Vec<Val>, b1: i64, vt: Val, def_m: Val, idom: Val, nb: i64, rm: Val) -> bool {
    let op = xa_air_inst_op(ins).to_string();
    let as_ = xa_air_inst_args(ins);
    if ((!xa_air_inst_attrs(ins).is_none()) || (!xa_air_inst_facts(ins).is_none())) {
        None
    } else if ((op == "l.sext") ||
        (op == "l.zext") ||
        (op == "l.trunc") ||
        (op == "l.add") ||
        (op == "l.sub") ||
        (op == "l.and") ||
        (op == "l.or") ||
        (op == "l.xor") ||
        (op == "l.shl") ||
        (op == "l.sar") ||
        (op == "l.shr") ||
        (op == "l.eq") ||
        (op == "l.ne")) {
        true
    } else if ((op == "l.load") &&
        (xa_list_len(as_) == 3) &&
        al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) &&
        ((xa_air_v_op_arg1(nth(0, as_))).to_string() == "i32") &&
        al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) &&
        al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i")) &&
        al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(2, as_)))))) {
        let disp = xa_air_v_op_arg1(nth(2, as_));
        let blen = xa_air_r22_i32v_len(fn_, blks, xa_air_v_op_arg1(nth(1, as_)), b1, vt, def_m, idom, nb);
        (
            (blen > 0) &&
            (
                (blen <= 268435455) &&
                ((disp >= 11) && (((al_wrap((disp - 11)) & 3) == 0) && ((al_wrap((disp - 11)) >> 2) < blen)))
            )
        )
    } else if ((op == "l.loadx") &&
        (xa_list_len(as_) == 5) &&
        al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) &&
        ((xa_air_v_op_arg1(nth(0, as_))).to_string() == "i32") &&
        al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) &&
        al_eq(xa_air_v_op_tag(nth(2, as_)), sym("var")) &&
        al_eq(xa_air_v_op_tag(nth(3, as_)), sym("imm-i")) &&
        (xa_air_v_op_arg1(nth(3, as_)) == 4) &&
        al_eq(xa_air_v_op_tag(nth(4, as_)), sym("imm-i")) &&
        al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(4, as_)))))) {
        let disp = xa_air_v_op_arg1(nth(4, as_));
        let blen = xa_air_r22_i32v_len(fn_, blks, xa_air_v_op_arg1(nth(1, as_)), b1, vt, def_m, idom, nb);
        let irg = rm.get(xa_air_v_op_arg1(nth(2, as_)));
        (
            (blen > 0) &&
            (
                (blen <= 268435455) &&
                (
                    (disp >= 11) &&
                    (
                        ((al_wrap((disp - 11)) & 3) == 0) &&
                        (
                            pairp(irg) &&
                            (
                                (head(irg) >= 0) &&
                                ((tail(irg) <= 268435455) && (al_wrap(((al_wrap((disp - 11)) >> 2) + tail(irg))) < blen))
                            )
                        )
                    )
                )
            )
        )
    } else {
        None
    }
}

/// Check all instructions `i..lim-1` in `iv` are safe to speculate into `b1`.
// local
fn xa_air_r22_za_iv_ok_p(iv: Vec<Val>, i: i64, lim: i64, fn_: Val, blks: Vec<Val>, b1: i64, vt: Val, def_m: Val, idom: Val, nb: i64, rm: Val) -> bool {
    if (i >= lim) {
        true
    } else if (!(al_truthy(&(xa_air_r22_za_inst_ok_p(al_vec_ref(iv, i), fn_, blks, b1, vt, def_m, idom, nb, rm))))) {
        None
    } else {
        xa_air_r22_za_iv_ok_p(iv, al_wrap((i + 1)), lim, fn_, blks, b1, vt, def_m, idom, nb, rm)
    }
}

/// Extract `v` when `ins` is plain `(= (cnm b1) (l.eq v (i 0)))` with `v` an `i64` var, else `""`.
// local
fn xa_air_r22_za_eq0_var(ins: Val, cnm: String, vt: Val) -> String {
    let ds = xa_air_inst_dsts(ins);
    let as_ = xa_air_inst_args(ins);
    if (xa_air_inst_attrs(ins).is_none() &&
        xa_air_inst_facts(ins).is_none() &&
        (xa_air_inst_op(ins).to_string() == "l.eq") &&
        pairp(ds) &&
        tail(ds).is_none() &&
        (xa_air_v_dst_name(head(ds)) == cnm) &&
        (xa_air_v_param_type(head(ds)).to_string() == "b1") &&
        (xa_list_len(as_) == 2) &&
        al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) &&
        ((xa_air_v_op_type(nth(0, as_), vt)).to_string() == "i64") &&
        al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) &&
        (xa_air_v_op_arg1(nth(1, as_)) == 0)) {
        xa_air_v_op_arg1(nth(0, as_))
    } else {
        ""
    }
}

/// Collect elements `i..lim-1` of `iv` onto `acc`, replacing `(l.sext (type i64) x_i32)` with `(l.zext (type i64) x_i32)`
/// in-place when its dest equals `ztarget` (and `ztarget` has single use, so x86-64 fuses directly into `op 42`/`135`!).
// local
fn xa_air_r22_za_take_z(iv: Vec<Val>, i: i64, lim: i64, ztarget: String, vt: Val, acc: Val) -> Val {
    if (i >= lim) {
        acc
    } else {
        let ins = al_vec_ref(iv, i);
        let ds = xa_air_inst_dsts(ins);
        let as_ = xa_air_inst_args(ins);
        let ni = if ((!(ztarget == "")) &&
                xa_air_inst_attrs(ins).is_none() &&
                xa_air_inst_facts(ins).is_none() &&
                (xa_air_inst_op(ins).to_string() == "l.sext") &&
                pairp(ds) &&
                tail(ds).is_none() &&
                (xa_air_v_dst_name(head(ds)) == ztarget) &&
                (xa_list_len(as_) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) &&
                ((xa_air_v_op_arg1(nth(0, as_))).to_string() == "i64") &&
                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) &&
                ((xa_air_v_op_type(nth(1, as_), vt)).to_string() == "i32")) {
            xa_air_mk_inst(ds, "l.zext", as_, None, xa_air_inst_src(ins), None)
        } else {
            ins
        };
        xa_air_r22_za_take_z(iv, al_wrap((i + 1)), lim, ztarget, vt, cons(ni, acc))
    }
}

/// True when `b1` is itself a non-entry continuation of a short-circuit chain targeting `f-op`
/// (sole pred `p0` ends in `(br _ (blk b1) f-op)`), preserving the primary fast filter on `p0`.
// local
fn xa_air_r22_za_chained_p(b1: i64, blks: Vec<Val>, preds_m: Val, f_op: Val) -> bool {
    let ps1 = preds_m.get(b1);
    if (!(pairp(ps1) && tail(ps1).is_none())) {
        None
    } else {
        let p0 = head(ps1);
        let tm0 = xa_air_blk_term(al_vec_ref(blks, p0));
        let tas0 = (if tm0.is_none() { None } else { xa_air_term_args(tm0) });
        (
            (!tm0.is_none()) &&
            (
                (xa_air_term_op(tm0).to_string() == "br") &&
                ((xa_list_len(tas0) == 3) && (nth(2, tas0) == f_op))
            )
        )
    }
}

/// RPO pass collapsing `(v1 == 0) && (v2 == 0)` -> `((v1 | v2) == 0)` across sole-pred pure/in-bounds `B1 -> B2`
/// when `B1` is already a chained arm (`A && B && C` -> `A && ((B | C) == 0)`), rewriting single-use `l.sext(i32)`
/// in-place to zero-extending `l.zext(i32)` so x86-64 emits 1-cycle zero-STLF `op 42`/`op 135`.
// local
fn xa_air_r22_za_rpo(rpo: Val, fn_: Val, blks: Vec<Val>, bi: Val, preds_m: Val, idom: Val, vt: Val, def_m: Val, uc_m: Val, iref_m: Val, nb: i64, rm_entry: Val, out_rm_m: Val, edits: Val, merged: Val, fid: i64, chg: Val) -> Val {
    if rpo.is_none() {
        cons((if al_truthy(&(chg)) { xa_air_r2_apply_edits(blks, 0, nb, edits, None) } else { blks }), chg)
    } else {
        let b1 = head(rpo);
        let blk1 = al_vec_ref(blks, b1);
        let iv1 = xa_air_blk_insts(blk1);
        let n1 = iv1.len();
        let rm_in = if (b1 == 0) {
            rm_entry
        } else {
            xa_air_r20_rf_edge_rm(b1, blks, bi, preds_m, def_m, vt, out_rm_m, idom)
        };
        let rm0 = xa_air_r18rf_seed_params(xa_air_blk_params(blk1), rm_in);
        let tm1 = xa_air_blk_term(blk1);
        let tas1 = (if tm1.is_none() { None } else { xa_air_term_args(tm1) });
        let ok1 = if (!merged.contains_key(b1)) {
            if (n1 >= 1) {
                if (!tm1.is_none()) {
                    if (xa_air_term_op(tm1).to_string() == "br") {
                        if (xa_list_len(tas1) == 3) {
                            if al_eq(xa_air_v_op_tag(nth(0, tas1)), sym("var")) {
                                if al_eq(xa_air_v_op_tag(nth(1, tas1)), sym("blk-ref")) {
                                    if (xa_air_v_op_arg2(nth(1, tas1))).is_none() {
                                        if al_eq(xa_air_v_op_tag(nth(2, tas1)), sym("blk-ref")) {
                                            xa_air_r22_za_chained_p(b1, blks, preds_m, nth(2, tas1))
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
        let c1nm = (if al_truthy(&(ok1)) { xa_air_v_op_arg1(nth(0, tas1)) } else { "" });
        let v1nm = if (al_truthy(&(ok1)) && (uc_m.get(c1nm) == 1)) {
            xa_air_r22_za_eq0_var(al_vec_ref(iv1, al_wrap((n1 - 1))), c1nm, vt)
        } else {
            ""
        };
        let b2 = (if (!(v1nm == "")) { bi.get((xa_air_v_op_arg1(nth(1, tas1))).to_string()) } else { None });
        let ps2 = (if b2.is_none() { None } else { preds_m.get(b2) });
        let blk2 = if ((!b2.is_none()) &&
                (!(b2 == b1)) &&
                (!merged.contains_key(b2)) &&
                pairp(ps2) &&
                tail(ps2).is_none() &&
                (head(ps2) == b1)) {
            al_vec_ref(blks, b2)
        } else {
            None
        };
        let b2nm = (if blk2.is_none() { "" } else { xa_air_blk_name(blk2).to_string() });
        let iv2 = (if blk2.is_none() { None } else { xa_air_blk_insts(blk2) });
        let n2 = (if iv2.is_none() { 0 } else { iv2.len() });
        let tm2 = (if blk2.is_none() { None } else { xa_air_blk_term(blk2) });
        let tas2 = (if tm2.is_none() { None } else { xa_air_term_args(tm2) });
        let ok2 = (
            (!blk2.is_none()) &&
            (
                xa_air_blk_params(blk2).is_none() &&
                (
                    (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk2), "handler"))))) &&
                    (
                        (!iref_m.contains_key(b2nm)) &&
                        (
                            (n2 >= 1) &&
                            (
                                (n2 <= 4) &&
                                (
                                    (!tm2.is_none()) &&
                                    (
                                        (xa_air_term_op(tm2).to_string() == "br") &&
                                        (
                                            (xa_list_len(tas2) == 3) &&
                                            (
                                                al_eq(xa_air_v_op_tag(nth(0, tas2)), sym("var")) &&
                                                (
                                                    al_eq(xa_air_v_op_tag(nth(1, tas2)), sym("blk-ref")) &&
                                                    ((nth(2, tas2) == nth(2, tas1)) && (!((xa_air_v_op_arg1(nth(1, tas2))).to_string() == b2nm)))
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
        );
        let c2nm = (if al_truthy(&(ok2)) { xa_air_v_op_arg1(nth(0, tas2)) } else { "" });
        let v2nm = if (al_truthy(&(ok2)) && (uc_m.get(c2nm) == 1)) {
            xa_air_r22_za_eq0_var(al_vec_ref(iv2, al_wrap((n2 - 1))), c2nm, vt)
        } else {
            ""
        };
        let fire = if (!(v2nm == "")) {
            xa_air_r22_za_iv_ok_p(iv2, 0, al_wrap((n2 - 1)), fn_, blks, b1, vt, def_m, idom, nb, rm0)
        } else {
            None
        };
        if (!al_truthy(&(fire))) {
            xa_air_r22_za_rpo(tail(rpo), fn_, blks, bi, preds_m, idom, vt, def_m, uc_m, iref_m, nb, rm_entry, map_put(out_rm_m, b1, rm0), edits, merged, fid, chg)
        } else {
            let src2 = xa_air_inst_src(al_vec_ref(iv2, al_wrap((n2 - 1))));
            let z1 = (if (uc_m.get(v1nm) == 1) { v1nm } else { "" });
            let z2 = (if (uc_m.get(v2nm) == 1) { v2nm } else { "" });
            let p1 = xa_air_r22_za_take_z(iv1, 0, al_wrap((n1 - 1)), z1, vt, None);
            let p2 = xa_air_r22_za_take_z(iv2, 0, al_wrap((n2 - 1)), z2, vt, p1);
            let fr = xa_air_opt_fresh_var("_r22zo_", fid, vt);
            let ornm = head(fr);
            let fid1 = tail(fr);
            let i_or = xa_air_mk_inst(
                vec![vec![ornm, "i64"]],
                "l.or",
                vec![vec![sym("var"), v1nm], vec![sym("var"), v2nm]],
                None,
                src2,
                None
            );
            let i_eq = xa_air_mk_inst(
                vec![vec![c2nm, "b1"]],
                "l.eq",
                vec![vec![sym("var"), ornm], vec![sym("imm-i"), 0]],
                None,
                src2,
                None
            );
            let niv1 = xa_air_list_to_vec(reverse(cons(i_eq, cons(i_or, p2))));
            let nb1 = xa_air_mk_blk(b1, xa_air_blk_name(blk1), xa_air_blk_params(blk1), niv1, tm2, xa_air_blk_attrs(blk1));
            xa_air_r22_za_rpo(tail(rpo), fn_, blks, bi, preds_m, idom, vt, def_m, uc_m, iref_m, nb, rm_entry, map_put(out_rm_m, b1, rm0), map_put(edits, b1, nb1), map_put(map_put(merged, b1, true), b2, true), fid1, true)
        }
    }
}

/// General-purpose AIR-L branchless zero-and pass: collapses `(v1 == 0) && (v2 == 0)` -> `((v1 | v2) == 0)` when
/// `B2` contains only pure ALU/cast or proven-in-bounds `i32-vec` loads (up to `rem` rounds).
// local
fn xa_air_r22_za_rounds(fn_: Val, rem: i64) -> Val {
    if ((rem <= 0) || (!al_truthy(&(xa_air_opt_loop_enabled_p(fn_))))) {
        fn_
    } else {
        let blks = xa_air_fn_blocks(fn_);
        let nb = blks.len();
        let vt = xa_air_fn_valtbl(fn_);
        let bi = xa_air_fn_blkidx(fn_);
        let pri = xa_air_opt_blks_pri(blks, bi);
        let preds_m = nth(0, pri);
        let rpo = nth(1, pri);
        let idom = nth(2, pri);
        if (!(xa_list_len(rpo) == nb)) {
            fn_
        } else {
            let def_m = nth(
                0,
                xa_air_r1_scan_blks(blks, 0, nb, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new())
            );
            let uc_m = xa_air_opt_count_uses_blks(blks, 0, nb, HashMap::new());
            let iref_m = xa_air_r22_iref_blks(blks, 0, nb, HashMap::new());
            let rm0 = xa_air_r18rf_seed_params(xa_air_fn_params(fn_), HashMap::new());
            let r = xa_air_r22_za_rpo(rpo, fn_, blks, bi, preds_m, idom, vt, def_m, uc_m, iref_m, nb, rm0, HashMap::new(), HashMap::new(), HashMap::new(), 0, None);
            if (!al_truthy(&(tail(r)))) {
                fn_
            } else {
                xa_air_r22_za_rounds(xa_air_opt_l_cfg_dce(xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn(fn_, head(r)))), al_wrap((rem - 1)))
            }
        }
    }
}

/// General-purpose AIR-L R22 pass: dominated `l.eq`/`l.ne` folding, `(l.sub x C) == 0 -> x == C`,
/// 61-bit all-`sar-3` loop-param unbox, alias-free self-store DSE / forwarding, and branchless zero-and collapse.
pub fn xa_air_opt_r22_fn(fn_: Val) -> Val {
    let f1 = if (!al_truthy(&(xa_air_opt_loop_enabled_p(fn_)))) {
        fn_
    } else {
        {
            let blks = xa_air_fn_blocks(fn_);
            let nb = blks.len();
            let vt = xa_air_fn_valtbl(fn_);
            let bi = xa_air_fn_blkidx(fn_);
            let pri = xa_air_opt_blks_pri(blks, bi);
            let preds_m = nth(0, pri);
            let rpo = nth(1, pri);
            let idom = nth(2, pri);
            if (!(xa_list_len(rpo) == nb)) {
                fn_
            } else {
                let def_m = nth(
                    0,
                    xa_air_r1_scan_blks(blks, 0, nb, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new())
                );
                let href_m = xa_air_r18_href_blks(blks, 0, nb, HashMap::new());
                let iref_m = xa_air_r22_iref_blks(blks, 0, nb, HashMap::new());
                let s61_0 = xa_air_r22_s61_blks(blks, 0, nb, vt, xa_air_r22_seed_s61_ps(xa_air_fn_params(fn_), HashMap::new()));
                let s61_m = xa_air_r22_s61_params(blks, 0, nb, iref_m, s61_0);
                let r = xa_air_r22_rpo(rpo, blks, bi, preds_m, idom, vt, def_m, href_m, iref_m, s61_m, nb, HashMap::new(), HashMap::new(), HashMap::new(), None);
                if (!(al_truthy(&(nth(2, r))))) {
                    fn_
                } else {
                    let __th_1 = if ((nth(1, r)).len() == 0) {
                        nth(0, r)
                    } else {
                        xa_air_opt_apply_subst_blks(nth(0, r), 0, nb, nth(1, r), None)
                    };
                    let __th_2 = xa_air_opt_rebuild_fn(fn_, __th_1);
                    let __th_3 = xa_air_opt_l_fn_core(__th_2);
                    xa_air_opt_l_cfg_dce(__th_3)
                }
            }
        }
    };
    xa_air_r22_za_rounds(f1, 2)
}

/// Tail-recursive worklist walk over `br` condition conjuncts (`l.ne _ 0`, `l.and`, `l.zext`), recording
/// `i64` `(l.gt (l.add y 8*m) y)` (`m >= 1`) and `(l.lt (l.sub z 8*d) z)` (`d >= 1`) overflow guards true at `tid` in `ovf-m`.
// local
fn xa_air_r1_ovf_walk(wl: Val, tid: i64, def_m: Val, vt: Val, ovf_m: Val) -> Val {
    if wl.is_none() {
        ovf_m
    } else {
        let it = head(wl);
        let rest = tail(wl);
        let cn = head(it);
        let d = tail(it);
        let ins = (if (d <= 0) { None } else { def_m.get(cn) });
        if ins.is_none() {
            xa_air_r1_ovf_walk(rest, tid, def_m, vt, ovf_m)
        } else {
            let op = xa_air_inst_op(ins).to_string();
            let as_ = xa_air_inst_args(ins);
            let d1 = al_wrap((d - 1));
            if ((op == "l.ne") &&
                (xa_list_len(as_) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) &&
                (nth(1, as_) == vec![sym("imm-i"), 0])) {
                xa_air_r1_ovf_walk(cons(cons(xa_air_v_op_arg1(nth(0, as_)), d1), rest), tid, def_m, vt, ovf_m)
            } else if ((op == "l.zext") && (xa_list_len(as_) == 2) && al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var"))) {
                xa_air_r1_ovf_walk(cons(cons(xa_air_v_op_arg1(nth(1, as_)), d1), rest), tid, def_m, vt, ovf_m)
            } else if ((op == "l.and") && (xa_list_len(as_) == 2)) {
                let w1 = if al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) {
                    cons(cons(xa_air_v_op_arg1(nth(1, as_)), d1), rest)
                } else {
                    rest
                };
                let w2 = if al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) {
                    cons(cons(xa_air_v_op_arg1(nth(0, as_)), d1), w1)
                } else {
                    w1
                };
                xa_air_r1_ovf_walk(w2, tid, def_m, vt, ovf_m)
            } else if ((op == "l.gt") &&
                (xa_list_len(as_) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) &&
                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var"))) {
                let ai = def_m.get(xa_air_v_op_arg1(nth(0, as_)));
                let y = xa_air_v_op_arg1(nth(1, as_));
                let aas = if ((!ai.is_none()) &&
                        (xa_air_inst_op(ai).to_string() == "l.add") &&
                        (xa_air_v_param_type(head(xa_air_inst_dsts(ai))).to_string() == "i64") &&
                        ((xa_air_v_val_type(y, vt)).to_string() == "i64")) {
                    xa_air_inst_args(ai)
                } else {
                    None
                };
                let m1 = if ((xa_list_len(aas) == 2) &&
                        al_eq(xa_air_v_op_tag(nth(0, aas)), sym("var")) &&
                        (xa_air_v_op_arg1(nth(0, aas)) == y) &&
                        al_eq(xa_air_v_op_tag(nth(1, aas)), sym("imm-i")) &&
                        al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, aas))))) &&
                        (xa_air_v_op_arg1(nth(1, aas)) > 0) &&
                        ((xa_air_v_op_arg1(nth(1, aas)) & 7) == 0)) {
                    map_put(ovf_m, y, cons(vec![sym("gt"), tid, (xa_air_v_op_arg1(nth(1, aas)) >> 3)], ovf_m.get(y)))
                } else {
                    ovf_m
                };
                xa_air_r1_ovf_walk(rest, tid, def_m, vt, m1)
            } else if ((op == "l.lt") &&
                (xa_list_len(as_) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) &&
                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var"))) {
                let y = xa_air_v_op_arg1(nth(0, as_));
                let z = xa_air_v_op_arg1(nth(1, as_));
                let si = def_m.get(y);
                let sas = if ((!si.is_none()) &&
                        (xa_air_inst_op(si).to_string() == "l.sub") &&
                        (xa_air_v_param_type(head(xa_air_inst_dsts(si))).to_string() == "i64") &&
                        ((xa_air_v_val_type(z, vt)).to_string() == "i64")) {
                    xa_air_inst_args(si)
                } else {
                    None
                };
                let m1 = if ((xa_list_len(sas) == 2) &&
                        al_eq(xa_air_v_op_tag(nth(0, sas)), sym("var")) &&
                        (xa_air_v_op_arg1(nth(0, sas)) == z) &&
                        al_eq(xa_air_v_op_tag(nth(1, sas)), sym("imm-i")) &&
                        al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, sas))))) &&
                        (xa_air_v_op_arg1(nth(1, sas)) > 0) &&
                        ((xa_air_v_op_arg1(nth(1, sas)) & 7) == 0)) {
                    map_put(ovf_m, y, cons(vec![sym("sub"), tid, (xa_air_v_op_arg1(nth(1, sas)) >> 3), z], ovf_m.get(y)))
                } else {
                    ovf_m
                };
                xa_air_r1_ovf_walk(rest, tid, def_m, vt, m1)
            } else {
                xa_air_r1_ovf_walk(rest, tid, def_m, vt, ovf_m)
            }
        }
    }
}

/// Collect single-pred signed `l.lt` branch facts (`x -> (list (tid . y) ...)`) and overflow guards into `(lt-m . ovf-m)`.
pub fn xa_air_r1_collect_lt(blocks: Vec<Val>, b: i64, nb: i64, blkidx: Val, pred_cnt: Val, def_m: Val, vt: Val, m8_m: Val, sw_m: Val, lt_m: Val, ovf_m: Val) -> Val {
    if (b >= nb) {
        cons(lt_m, ovf_m)
    } else {
        let blk = al_vec_ref(blocks, b);
        let tm = xa_air_blk_term(blk);
        if (tm.is_none() || (!(xa_air_term_op(tm).to_string() == "br"))) {
            xa_air_r1_collect_lt(blocks, al_wrap((b + 1)), nb, blkidx, pred_cnt, def_m, vt, m8_m, sw_m, lt_m, ovf_m)
        } else {
            let tas = xa_air_term_args(tm);
            let ok = (
                (xa_list_len(tas) == 3) &&
                (
                    al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")) &&
                    al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref"))
                )
            );
            let tid = (if al_truthy(&(ok)) { blkidx.get(xa_air_v_op_arg1(nth(1, tas))) } else { None });
            if (tid.is_none() || (!(pred_cnt.get(tid) == 1))) {
                xa_air_r1_collect_lt(blocks, al_wrap((b + 1)), nb, blkidx, pred_cnt, def_m, vt, m8_m, sw_m, lt_m, ovf_m)
            } else {
                let cn = xa_air_v_op_arg1(nth(0, tas));
                let ci = def_m.get(cn);
                let ovf1 = xa_air_r1_ovf_walk(vec![cons(cn, 10)], tid, def_m, vt, ovf_m);
                let lt1 = if ((!ci.is_none()) &&
                        (xa_air_inst_op(ci).to_string() == "l.lt") &&
                        (xa_list_len(xa_air_inst_args(ci)) == 2) &&
                        al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(ci))), sym("var")) &&
                        al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(ci))), sym("var"))) {
                    {
                        let vx = xa_air_v_op_arg1(nth(0, xa_air_inst_args(ci)));
                        let vy = xa_air_v_op_arg1(nth(1, xa_air_inst_args(ci)));
                        if (((xa_air_v_val_type(vx, vt)).to_string() == "i64") &&
                            ((xa_air_v_val_type(vy, vt)).to_string() == "i64") &&
                            (m8_m.contains_key(vy) || (xa_air_r1_op_sw(vec![sym("var"), vy], sw_m) <= 61))) {
                            map_put(lt_m, vx, cons(cons(tid, vy), lt_m.get(vx)))
                        } else {
                            lt_m
                        }
                    }
                } else {
                    lt_m
                };
                xa_air_r1_collect_lt(blocks, al_wrap((b + 1)), nb, blkidx, pred_cnt, def_m, vt, m8_m, sw_m, lt1, ovf1)
            }
        }
    }
}

/// Proven positive signed headroom (in raw fixnum steps `k >= 1`) for `y` at block `b` from `ovf-m` (depth-bounded).
/// On raw path (`raw-p` true), only look up `ovf-m` (8x tagged units) after unwrapping explicit `i64` `(l.sar y0 3)`.
// local
fn xa_air_r1_y_headroom(y: Val, b: i64, raw_p: Val, def_m: Val, ovf_m: Val, idom: Val, nb: i64, d: i64) -> Val {
    if (d <= 0) {
        1
    } else {
        let yi = (if al_truthy(&(raw_p)) { def_m.get(y) } else { None });
        let yas = if ((!yi.is_none()) &&
                (xa_air_inst_op(yi).to_string() == "l.sar") &&
                (xa_air_v_param_type(head(xa_air_inst_dsts(yi))).to_string() == "i64")) {
            xa_air_inst_args(yi)
        } else {
            None
        };
        let y0 = (if (!al_truthy(&(raw_p))) { y } else { (if ((xa_list_len(yas) == 2) &&
            al_eq(xa_air_v_op_tag(nth(0, yas)), sym("var")) &&
            (nth(1, yas) == vec![sym("imm-i"), 3])) { xa_air_v_op_arg1(nth(0, yas)) } else { None }) });
        if y0.is_none() {
            1
        } else {
            xa_air_r1_yh_scan(ovf_m.get(y0), b, def_m, ovf_m, idom, nb, d, 1)
        }
    }
}

/// Scan `ovf-m` entries for tagged `y0`, taking the maximum signed headroom proven by dominating guards.
// local
fn xa_air_r1_yh_scan(es: Val, b: i64, def_m: Val, ovf_m: Val, idom: Val, nb: i64, d: i64, best: i64) -> Val {
    if es.is_none() {
        best
    } else {
        let e = head(es);
        let tag = nth(0, e);
        let tb = nth(1, e);
        if (!(al_truthy(&(xa_air_r1_dom_p(tb, b, idom, nb))))) {
            xa_air_r1_yh_scan(tail(es), b, def_m, ovf_m, idom, nb, d, best)
        } else {
            let h = if al_eq(tag, sym("gt")) {
                al_wrap((nth(2, e) + 1))
            } else {
                al_wrap((nth(2, e) + xa_air_r1_y_headroom(nth(3, e), b, None, def_m, ovf_m, idom, nb, al_wrap((d - 1)))))
            };
            xa_air_r1_yh_scan(tail(es), b, def_m, ovf_m, idom, nb, d, (if (h > best) { h } else { best }))
        }
    }
}

/// True when `v` has a dominating `(l.lt v y)` at block `b` with proven signed headroom `>= k`.
/// On raw path (`raw-p` true), require `sw(y) <= 61` (never accept `m8-m`-only tagged bounds).
pub fn xa_air_r1_lt_ok_p(es: Val, k: i64, b: i64, raw_p: Val, sw_m: Val, def_m: Val, ovf_m: Val, idom: Val, nb: i64) -> Val {
    if es.is_none() {
        None
    } else if al_truthy(&({
        let vy = tail(head(es));
        if al_truthy(&(xa_air_r1_dom_p(head(head(es)), b, idom, nb))) {
            (
                ((!al_truthy(&(raw_p))) || (xa_air_r1_op_sw(vec![sym("var"), vy], sw_m) <= 61)) &&
                (
                    (k == 1) ||
                    (
                        ((!al_truthy(&(raw_p))) && (xa_air_r1_op_sw(vec![sym("var"), vy], sw_m) <= 61)) ||
                        (xa_air_r1_y_headroom(vy, b, raw_p, def_m, ovf_m, idom, nb, 3) >= k)
                    )
                )
            )
        } else {
            None
        }
    })) {
        true
    } else {
        xa_air_r1_lt_ok_p(tail(es), k, b, raw_p, sw_m, def_m, ovf_m, idom, nb)
    }
}

/// True when `v` is proven `0 <= v < obj_len < 2^56` at block `b` via a dominating single-pred `l.ult` true branch.
// local
fn xa_air_r1_ult_dom_p(v: Val, b: i64, ult_m: Val, idom: Val, nb: i64) -> Val {
    let tb = ult_m.get(v);
    (if (!tb.is_none()) { xa_air_r1_dom_p(tb, b, idom, nb) } else { None })
}

/// Look up an existing dominating `(l.sar v 3)` result before `(b, idx)` without extending live ranges across unrelated blocks.
// local
fn xa_air_r1_dom_s3_list(es: Val, b: i64, idx: i64, self_dn: Val, ctx: Val) -> Val {
    if es.is_none() {
        None
    } else {
        let e = head(es);
        let dn = nth(0, e);
        let db = nth(1, e);
        let di = nth(2, e);
        let idom = ctx[4];
        let nb = ctx[6];
        let buse_m = ctx[8];
        let pred_cnt = ctx[9];
        let dom_ok = if (!(dn == self_dn)) {
            (if (db == b) { (di < idx) } else { xa_air_r1_dom_p(db, b, idom, nb) })
        } else {
            None
        };
        let near_ok = (
            (db == b) ||
            (
                (db == 0) ||
                (buse_m.get(b).contains_key(dn) || ((idom.get(b) == db) && (pred_cnt.get(b) == 1)))
            )
        );
        if (al_truthy(&(dom_ok)) && al_truthy(&(near_ok))) {
            dn
        } else {
            xa_air_r1_dom_s3_list(tail(es), b, idx, self_dn, ctx)
        }
    }
}

/// Look up any strictly dominating `i64` `(l.sar v 3)` result for `cmp` untagging (replaces already-live `v`).
pub fn xa_air_r1_any_dom_s3(es: Val, b: i64, idx: i64, def_m: Val, idom: Val, nb: i64) -> Val {
    if es.is_none() {
        None
    } else {
        let e = head(es);
        let dn = nth(0, e);
        let db = nth(1, e);
        let di = nth(2, e);
        let ins = def_m.get(dn);
        if ((!ins.is_none()) &&
            (xa_air_v_param_type(head(xa_air_inst_dsts(ins))).to_string() == "i64") &&
            al_truthy(&((if (db == b) { (di < idx) } else { xa_air_r1_dom_p(db, b, idom, nb) })))) {
            dn
        } else {
            xa_air_r1_any_dom_s3(tail(es), b, idx, def_m, idom, nb)
        }
    }
}

/// Shorthand lookup of a nearby dominating `(l.sar v 3)` in `ctx`.
// local
fn xa_air_r1_dom_s3(v: Val, b: i64, idx: i64, self_dn: Val, ctx: Val) -> Val {
    xa_air_r1_dom_s3_list(ctx[3].get(v), b, idx, self_dn, ctx)
}

/// Look up a dominating `(l.sar (l.add bv 8*k1) 3)` with proven `0 <= s1 < obj_len` to reuse via `(l.add s1 (k - k1))`.
// local
fn xa_air_r1_dom_s3a_list(es: Val, k: i64, b: i64, idx: i64, self_dn: Val, ctx: Val) -> Val {
    if es.is_none() {
        None
    } else {
        let e = head(es);
        let s1 = nth(0, e);
        let k1 = nth(1, e);
        let db = nth(2, e);
        let di = nth(3, e);
        let dk = al_wrap((k - k1));
        let dom_ok = if (!(s1 == self_dn)) {
            (if (db == b) { (di < idx) } else { xa_air_r1_dom_p(db, b, ctx[4], ctx[6]) })
        } else {
            None
        };
        if (al_truthy(&(dom_ok)) &&
            (dk >= 1) &&
            (dk <= 16) &&
            al_truthy(&(xa_air_r1_ult_dom_p(s1, b, ctx[5], ctx[4], ctx[6])))) {
            vec![sym("bin"), "l.add", vec![sym("var"), s1], vec![sym("imm"), dk]]
        } else {
            xa_air_r1_dom_s3a_list(tail(es), k, b, idx, self_dn, ctx)
        }
    }
}

/// Coefficient `k` when `op` is a linear constant multiple `qv * k` (`l.mul`, `l.shl`, or `l.add`/`l.sub`).
pub fn xa_air_opt_lv_lin_mul(op: Val, qv: Val, cx: Val, d: i64) -> Val {
    let r = xa_air_opt_lv_u_res(op, cx[3], 0);
    let fx = cx[1];
    if (d > 4) {
        None
    } else if (r == qv) {
        1
    } else if (!al_truthy(&(xa_air_opt_licm_var_p(r)))) {
        None
    } else {
        xa_air_opt_lv_lin_mul_op(xa_air_opt_loop_def_op(r, fx), xa_air_opt_loop_def_args(r, fx), qv, cx, d)
    }
}

/// Mutual helper for `xa-air-opt-lv-lin-mul` over binary arithmetic/shift ops.
// local
fn xa_air_opt_lv_lin_mul_op(iop: Val, as_: Val, qv: Val, cx: Val, d: i64) -> Val {
    if (!(xa_list_len(as_) == 2)) {
        None
    } else {
        let a0 = xa_air_opt_lv_u_res(nth(0, as_), cx[3], 0);
        let a1 = xa_air_opt_lv_u_res(nth(1, as_), cx[3], 0);
        let c0 = xa_air_opt_lv_i64_const(nth(0, as_), cx);
        let c1 = xa_air_opt_lv_i64_const(nth(1, as_), cx);
        if (iop == "l.mul") {
            if ((a0 == qv) && numberp(c1)) {
                c1
            } else if ((a1 == qv) && numberp(c0)) {
                c0
            } else {
                None
            }
        } else if (iop == "l.shl") {
            if ((a0 == qv) && numberp(c1) && (c1 >= 0) && (c1 <= 30)) {
                al_wrap((1 << (c1 & 63)))
            } else {
                None
            }
        } else if ((iop == "l.add") || (iop == "l.sub")) {
            let k0 = xa_air_opt_lv_lin_mul(nth(0, as_), qv, cx, al_wrap((d + 1)));
            let k1 = xa_air_opt_lv_lin_mul(nth(1, as_), qv, cx, al_wrap((d + 1)));
            if (numberp(k0) && numberp(k1)) {
                if (iop == "l.add") {
                    (k0 + k1)
                } else {
                    (k0 - k1)
                }
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Candidate variable leaf inside a `lin-mul` expression `pr`.
pub fn xa_air_opt_lv_lin_mul_root(pr: Val, cx: Val, d: i64) -> Val {
    let fx = cx[1];
    let pb = cx[3];
    if ((d > 4) || (!al_truthy(&(xa_air_opt_licm_var_p(pr))))) {
        None
    } else {
        let iop = xa_air_opt_loop_def_op(pr, fx);
        let as_ = xa_air_opt_loop_def_args(pr, fx);
        if ((iop == "l.mul") && (xa_list_len(as_) == 2)) {
            xa_air_opt_lv_u_res(
                nth((if numberp(xa_air_opt_lv_i64_const(nth(1, as_), cx)) { 0 } else { 1 }), as_),
                pb,
                0
            )
        } else if ((iop == "l.shl") && (xa_list_len(as_) == 2)) {
            xa_air_opt_lv_u_res(nth(0, as_), pb, 0)
        } else if (((iop == "l.add") || (iop == "l.sub")) && (xa_list_len(as_) == 2)) {
            xa_air_opt_lv_lin_mul_root(xa_air_opt_lv_u_res(nth(0, as_), pb, 0), cx, al_wrap((d + 1)))
        } else {
            pr
        }
    }
}

/// Match 64-bit `trunc_sdiv(x, d)` (`l.sdiv`, `l.mulh` magic multiply, or pow2 shift): returns `(x . d)` or nil.
pub fn xa_air_opt_lv_match_sdiv(r: Val, cx: Val) -> Val {
    let fx = cx[1];
    let pb = cx[3];
    let iop = (if al_truthy(&(xa_air_opt_licm_var_p(r))) { xa_air_opt_loop_def_op(r, fx) } else { "" });
    let as_ = (if al_truthy(&(xa_air_opt_licm_var_p(r))) { xa_air_opt_loop_def_args(r, fx) } else { None });
    if ((iop == "l.sdiv") && (xa_list_len(as_) == 2)) {
        let d = xa_air_opt_lv_i64_const(nth(1, as_), cx);
        if (numberp(d) && (d >= 2) && (d <= 2147483647)) {
            cons(xa_air_opt_lv_u_res(nth(0, as_), pb, 0), d)
        } else {
            None
        }
    } else if ((iop == "l.add") && (xa_list_len(as_) == 2)) {
        let a0 = xa_air_opt_lv_u_res(nth(0, as_), pb, 0);
        let a1 = xa_air_opt_lv_u_res(nth(1, as_), pb, 0);
        let s0 = if al_truthy(&(xa_air_opt_licm_var_p(a0))) {
            (
                (xa_air_opt_loop_def_op(a0, fx) == "l.shr") &&
                (xa_air_opt_lv_i64_const(nth(1, xa_air_opt_loop_def_args(a0, fx)), cx) == 63)
            )
        } else {
            None
        };
        let s1 = if al_truthy(&(xa_air_opt_licm_var_p(a1))) {
            (
                (xa_air_opt_loop_def_op(a1, fx) == "l.shr") &&
                (xa_air_opt_lv_i64_const(nth(1, xa_air_opt_loop_def_args(a1, fx)), cx) == 63)
            )
        } else {
            None
        };
        if al_truthy(&(s1)) {
            xa_air_opt_lv_match_sdiv_mulh(a0, xa_air_opt_lv_u_res(nth(0, xa_air_opt_loop_def_args(a1, fx)), pb, 0), cx)
        } else if al_truthy(&(s0)) {
            xa_air_opt_lv_match_sdiv_mulh(a1, xa_air_opt_lv_u_res(nth(0, xa_air_opt_loop_def_args(a0, fx)), pb, 0), cx)
        } else {
            None
        }
    } else if ((iop == "l.sar") && (xa_list_len(as_) == 2)) {
        let k = xa_air_opt_lv_i64_const(nth(1, as_), cx);
        let sum_2 = xa_air_opt_lv_u_res(nth(0, as_), pb, 0);
        if (numberp(k) &&
            (k >= 1) &&
            (k <= 30) &&
            al_truthy(&(xa_air_opt_licm_var_p(sum_2))) &&
            (xa_air_opt_loop_def_op(sum_2, fx) == "l.add")) {
            xa_air_opt_lv_match_sdiv_p2(xa_air_opt_loop_def_args(sum_2, fx), k, cx)
        } else {
            None
        }
    } else {
        None
    }
}

/// Recover and verify constant divisor `d` from the `l.mulh` + opt `l.add x` + opt `l.sar s` half of `trunc_sdiv(x, d)`.
// local
fn xa_air_opt_lv_match_sdiv_mulh(sh: Val, x: Val, cx: Val) -> Val {
    let fx = cx[1];
    let pb = cx[3];
    let sop = (if al_truthy(&(xa_air_opt_licm_var_p(sh))) { xa_air_opt_loop_def_op(sh, fx) } else { "" });
    let sas = (if al_truthy(&(xa_air_opt_licm_var_p(sh))) { xa_air_opt_loop_def_args(sh, fx) } else { None });
    let has_s = (
        (sop == "l.sar") &&
        ((xa_list_len(sas) == 2) && numberp(xa_air_opt_lv_i64_const(nth(1, sas), cx)))
    );
    let s = (if al_truthy(&(has_s)) { xa_air_opt_lv_i64_const(nth(1, sas), cx) } else { 0 });
    let mid = (if al_truthy(&(has_s)) { xa_air_opt_lv_u_res(nth(0, sas), pb, 0) } else { sh });
    let mas = if (al_truthy(&(xa_air_opt_licm_var_p(mid))) && (xa_air_opt_loop_def_op(mid, fx) == "l.add")) {
        xa_air_opt_loop_def_args(mid, fx)
    } else {
        None
    };
    let add_x = (
        (xa_list_len(mas) == 2) &&
        (
            (xa_air_opt_lv_u_res(nth(0, mas), pb, 0) == x) ||
            (xa_air_opt_lv_u_res(nth(1, mas), pb, 0) == x)
        )
    );
    let mh = (if (!al_truthy(&(add_x))) { mid } else { (if (xa_air_opt_lv_u_res(nth(0, mas), pb, 0) == x) { xa_air_opt_lv_u_res(nth(1, mas), pb, 0) } else { xa_air_opt_lv_u_res(nth(0, mas), pb, 0) }) });
    if (!((s >= 0) &&
        (s <= 62) &&
        al_truthy(&(xa_air_opt_licm_var_p(mh))) &&
        (xa_air_opt_loop_def_op(mh, fx) == "l.mulh"))) {
        None
    } else {
        let ha = xa_air_opt_loop_def_args(mh, fx);
        let h0 = xa_air_opt_lv_u_res(nth(0, ha), pb, 0);
        let h1 = xa_air_opt_lv_u_res(nth(1, ha), pb, 0);
        let ms = (if (h0 == x) { xa_air_opt_lv_i64_const(h1, cx) } else { (if (h1 == x) { xa_air_opt_lv_i64_const(h0, cx) } else { None }) });
        if ((!numberp(ms)) || (!(al_eq((ms < 0), add_x)))) {
            None
        } else {
            let mu = (if (ms < 0) { (ms + 18446744073709551616i128) } else { ms });
            let d = (if (mu > 0) { al_div((xa_air_opt_lv_pow2(al_wrap((64 + s)), 1) + (mu - 1)), mu) } else { 0 });
            let mg = (if ((d >= 3) && (d <= 2147483647)) { xa_air_opt_sdiv_magic(d) } else { None });
            if (pairp(mg) && (head(mg) == s) && (xa_air_opt_i64_wrap(tail(mg)) == ms)) {
                cons(x, d)
            } else {
                None
            }
        }
    }
}

/// Match power-of-2 `trunc_sdiv(x, 2^k)` sign-rounding addend.
// local
fn xa_air_opt_lv_match_sdiv_p2(as_: Val, k: i64, cx: Val) -> Val {
    let fx = cx[1];
    let pb = cx[3];
    let a0 = xa_air_opt_lv_u_res(nth(0, as_), pb, 0);
    let a1 = xa_air_opt_lv_u_res(nth(1, as_), pb, 0);
    if al_truthy(&(xa_air_opt_lv_sdiv_p2_adj(a1, a0, k, fx, pb, cx))) {
        cons(a0, al_wrap((1 << (k & 63))))
    } else if al_truthy(&(xa_air_opt_lv_sdiv_p2_adj(a0, a1, k, fx, pb, cx))) {
        cons(a1, al_wrap((1 << (k & 63))))
    } else {
        None
    }
}

/// True when `adj` is the sign-rounding bias of `trunc_sdiv(x, 2^k)`.
// local
fn xa_air_opt_lv_sdiv_p2_adj(adj: Val, x: Val, k: i64, fx: Val, pb: Val, cx: Val) -> Val {
    if (!(al_truthy(&(xa_air_opt_licm_var_p(adj))) && (xa_air_opt_loop_def_op(adj, fx) == "l.shr"))) {
        None
    } else {
        let as_ = xa_air_opt_loop_def_args(adj, fx);
        let sh = xa_air_opt_lv_i64_const(nth(1, as_), cx);
        let in_ = xa_air_opt_lv_u_res(nth(0, as_), pb, 0);
        if ((k == 1) && (sh == 63) && (in_ == x)) {
            true
        } else {
            if (k >= 2) {
                if (sh == al_wrap((64 - k))) {
                    if al_truthy(&(xa_air_opt_licm_var_p(in_))) {
                        (
                            (xa_air_opt_loop_def_op(in_, fx) == "l.sar") &&
                            (
                                (xa_air_opt_lv_u_res(nth(0, xa_air_opt_loop_def_args(in_, fx)), pb, 0) == x) &&
                                (xa_air_opt_lv_i64_const(nth(1, xa_air_opt_loop_def_args(in_, fx)), cx) == 63)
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
        }
    }
}

/// Match untagged `floor_div(x, d)` = `q_t + ((x - q_t * d) >>s 63)`: returns `(x . d)` or nil.
pub fn xa_air_opt_lv_match_fdiv(r: Val, cx: Val) -> Val {
    let fx = cx[1];
    let pb = cx[3];
    if (!(al_truthy(&(xa_air_opt_licm_var_p(r))) && (xa_air_opt_loop_def_op(r, fx) == "l.add"))) {
        None
    } else {
        let as_ = xa_air_opt_loop_def_args(r, fx);
        let a0 = xa_air_opt_lv_u_res(nth(0, as_), pb, 0);
        let a1 = xa_air_opt_lv_u_res(nth(1, as_), pb, 0);
        let r1 = xa_air_opt_lv_match_fdiv_pair(a0, a1, cx);
        if al_truthy(&(r1)) {
            r1
        } else {
            xa_air_opt_lv_match_fdiv_pair(a1, a0, cx)
        }
    }
}

/// Helper for `xa-air-opt-lv-match-fdiv` testing `(q_t, adj)` in one order.
// local
fn xa_air_opt_lv_match_fdiv_pair(qt: Val, adj: Val, cx: Val) -> Val {
    let fx = cx[1];
    let pb = cx[3];
    if (!(al_truthy(&(xa_air_opt_licm_var_p(adj))) &&
        (xa_air_opt_loop_def_op(adj, fx) == "l.sar") &&
        (xa_air_opt_lv_i64_const(nth(1, xa_air_opt_loop_def_args(adj, fx)), cx) == 63))) {
        None
    } else {
        let sr = xa_air_opt_lv_match_srem(xa_air_opt_lv_u_res(nth(0, xa_air_opt_loop_def_args(adj, fx)), pb, 0), cx);
        if (pairp(sr) && (nth(2, sr) == qt)) {
            cons(nth(0, sr), nth(1, sr))
        } else {
            None
        }
    }
}

/// Match `floor_mod(x, d)` = `rem + ((rem >>s 63) & d)` or `x - fdiv(x, d) * d`: returns `(x . d)` or nil.
pub fn xa_air_opt_lv_match_fmod(r: Val, tag_p: Val, cx: Val) -> Val {
    let fx = cx[1];
    let pb = cx[3];
    let iop = (if al_truthy(&(xa_air_opt_licm_var_p(r))) { xa_air_opt_loop_def_op(r, fx) } else { "" });
    let as_ = (if al_truthy(&(xa_air_opt_licm_var_p(r))) { xa_air_opt_loop_def_args(r, fx) } else { None });
    if ((!al_truthy(&(tag_p))) && (iop == "l.add") && (xa_list_len(as_) == 2)) {
        let a0 = xa_air_opt_lv_u_res(nth(0, as_), pb, 0);
        let a1 = xa_air_opt_lv_u_res(nth(1, as_), pb, 0);
        let m1 = xa_air_opt_lv_match_fmod_pair(a0, a1, cx);
        if al_truthy(&(m1)) {
            m1
        } else {
            xa_air_opt_lv_match_fmod_pair(a1, a0, cx)
        }
    } else if ((iop == "l.sub") && (xa_list_len(as_) == 2)) {
        let x = xa_air_opt_lv_u_res(nth(0, as_), pb, 0);
        let pr = xa_air_opt_lv_u_res(nth(1, as_), pb, 0);
        let qv0 = xa_air_opt_lv_lin_mul_root(pr, cx, 0);
        let sh3 = if al_truthy(&(tag_p)) {
            if al_truthy(&(xa_air_opt_licm_var_p(qv0))) {
                (
                    (xa_air_opt_loop_def_op(qv0, fx) == "l.shl") &&
                    (xa_air_opt_lv_i64_const(nth(1, xa_air_opt_loop_def_args(qv0, fx)), cx) == 3)
                )
            } else {
                None
            }
        } else {
            None
        };
        let qv = if al_truthy(&(sh3)) {
            xa_air_opt_lv_u_res(nth(0, xa_air_opt_loop_def_args(qv0, fx)), pb, 0)
        } else {
            qv0
        };
        let fd = (if qv.is_none() { None } else { xa_air_opt_lv_match_fdiv(qv, cx) });
        let xm = if pairp(fd) {
            if (!al_truthy(&(tag_p))) {
                (head(fd) == x)
            } else {
                al_or(
                    if al_truthy(&(xa_air_opt_licm_var_p(head(fd)))) {
                        (
                            (xa_air_opt_loop_def_op(head(fd), fx) == "l.sar") &&
                            (
                                (xa_air_opt_lv_i64_const(nth(1, xa_air_opt_loop_def_args(head(fd), fx)), cx) == 3) &&
                                (xa_air_opt_lv_u_res(nth(0, xa_air_opt_loop_def_args(head(fd), fx)), pb, 0) == x)
                            )
                        )
                    } else {
                        None
                    },
                    || if al_truthy(&(xa_air_opt_licm_var_p(x))) {
                        (
                            (xa_air_opt_loop_def_op(x, fx) == "l.shl") &&
                            (
                                (xa_air_opt_lv_i64_const(nth(1, xa_air_opt_loop_def_args(x, fx)), cx) == 3) &&
                                (xa_air_opt_lv_u_res(nth(0, xa_air_opt_loop_def_args(x, fx)), pb, 0) == head(fd))
                            )
                        )
                    } else {
                        None
                    }
                )
            }
        } else {
            None
        };
        let want = if pairp(fd) {
            (if (al_truthy(&(tag_p)) && (!al_truthy(&(sh3)))) { (8 * tail(fd)) } else { tail(fd) })
        } else {
            None
        };
        if (al_truthy(&(xm)) && (xa_air_opt_lv_lin_mul(pr, qv0, cx, 0) == want)) {
            cons(x, tail(fd))
        } else {
            None
        }
    } else {
        None
    }
}

/// Helper for `xa-air-opt-lv-match-fmod` testing `(rem, (rem >>s 63) & d)` in one order.
// local
fn xa_air_opt_lv_match_fmod_pair(rem: Val, adj: Val, cx: Val) -> Val {
    let fx = cx[1];
    let pb = cx[3];
    if (!(al_truthy(&(xa_air_opt_licm_var_p(adj))) && (xa_air_opt_loop_def_op(adj, fx) == "l.and"))) {
        None
    } else {
        let aa = xa_air_opt_loop_def_args(adj, fx);
        let sr = xa_air_opt_lv_match_srem(rem, cx);
        let d = (if pairp(sr) { nth(1, sr) } else { None });
        let a0 = xa_air_opt_lv_u_res(nth(0, aa), pb, 0);
        let a1 = xa_air_opt_lv_u_res(nth(1, aa), pb, 0);
        let sgn = (if (numberp(d) && (xa_air_opt_lv_i64_const(a1, cx) == d)) { a0 } else { (if (numberp(d) && (xa_air_opt_lv_i64_const(a0, cx) == d)) { a1 } else { None }) });
        if ((!sgn.is_none()) &&
            al_truthy(&(xa_air_opt_licm_var_p(sgn))) &&
            (xa_air_opt_loop_def_op(sgn, fx) == "l.sar") &&
            (xa_air_opt_lv_u_res(nth(0, xa_air_opt_loop_def_args(sgn, fx)), pb, 0) == rem) &&
            (xa_air_opt_lv_i64_const(nth(1, xa_air_opt_loop_def_args(sgn, fx)), cx) == 63)) {
            cons(nth(0, sr), d)
        } else {
            None
        }
    }
}

/// Unwrap any nested `'idg` wrappers to get the inner node.
pub fn xa_air_opt_lv_i32_unwrap(nd: Val) -> Val {
    if (pairp(nd) && al_eq(head(nd), sym("idg"))) {
        xa_air_opt_lv_i32_unwrap(nth(2, nd))
    } else {
        nd
    }
}

/// Interval `(lo . hi)` of `nd` from `ivmap` (falling back to `[-2^31, 2^31-1]`).
pub fn xa_air_opt_lv_i32_get_iv(nd: Val, ivmap: Val) -> Val {
    if (pairp(nd) && al_eq(head(nd), sym("ic"))) {
        cons(nth(1, nd), nth(1, nd))
    } else if (pairp(nd) &&
        al_eq(head(nd), sym("idg")) &&
        (!ivmap.is_none()) &&
        ivmap.contains_key(nth(1, nd))) {
        ivmap.get(nth(1, nd))
    } else if ((!ivmap.is_none()) && ivmap.contains_key(concat("iv:", nd.to_string()))) {
        ivmap.get(concat("iv:", nd.to_string()))
    } else {
        cons(-2147483648, 2147483647)
    }
}

/// Deduplicated trace load names in order from load leaves `ls`.
pub fn xa_air_opt_lv_i32_lnames(ls: Val, acc: Val, seen: Val) -> Val {
    if ls.is_none() {
        reverse(acc)
    } else if seen.contains_key(nth(8, head(ls))) {
        xa_air_opt_lv_i32_lnames(tail(ls), acc, seen)
    } else {
        xa_air_opt_lv_i32_lnames(tail(ls), cons(nth(8, head(ls)), acc), map_put(seen, nth(8, head(ls)), true))
    }
}

/// Emit small-range unsigned `floor(x / d)` via `(x * M) >>> k` when exact for `[0, hi]`, else nil.
pub fn xa_air_opt_lv_sv_small_div(vx: Val, hi: Val, d: Val, ks: Val, vty: Val, ms: Val, fx: Val) -> Val {
    if ks.is_none() {
        None
    } else {
        let k = head(ks);
        let p2 = al_wrap((1 << (k & 63)));
        let m = al_div((p2 + (d - 1)), d);
        let rem = ((m * d) - p2);
        if (((hi * m) < 4294967296) && ((hi * rem) < p2)) {
            let cm = xa_air_opt_lv_sv_ic(m, vty, ms, fx);
            let pr = xa_air_opt_loop_emit(tail(cm), "lv_dm", vty, "v.mul", vec![vx, head(cm)], fx);
            xa_air_opt_loop_emit(tail(pr), "lv_ds", vty, "v.shr", vec![head(pr), vec![sym("imm-i"), k]], fx)
        } else {
            xa_air_opt_lv_sv_small_div(vx, hi, d, tail(ks), vty, ms, fx)
        }
    }
}

/// True when block `b` has the `loop-header` attribute.
// local
fn xa_r8ml_lh_p(blk: Val) -> Val {
    xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "loop-header")
}

/// Count loop-header blocks in `blocks[i..n)` (fast O(N) skip gate).
// local
fn xa_r8ml_count_lh(blocks: Vec<Val>, i: i64, n: i64, c: i64) -> Val {
    if (i >= n) {
        c
    } else if al_truthy(&(xa_r8ml_lh_p(al_vec_ref(blocks, i)))) {
        xa_r8ml_count_lh(blocks, al_wrap((i + 1)), n, al_wrap((c + 1)))
    } else {
        xa_r8ml_count_lh(blocks, al_wrap((i + 1)), n, c)
    }
}

/// Collect single-dst `l.sub`/`l.add`/`l.ptr.add` definitions across `blocks[i..n)` into `m`.
// local
fn xa_r8ml_defs_insts(insts: Vec<Val>, i: i64, n: i64, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let ins = al_vec_ref(insts, i);
        let ds = xa_air_inst_dsts(ins);
        let op = xa_air_inst_op(ins).to_string();
        if (pairp(ds) &&
            tail(ds).is_none() &&
            xa_air_inst_attrs(ins).is_none() &&
            ((op == "l.sub") || (op == "l.add") || (op == "l.ptr.add") || (op == "l.trunc"))) {
            xa_r8ml_defs_insts(insts, al_wrap((i + 1)), n, map_put(m, xa_air_v_dst_name(head(ds)), ins))
        } else {
            xa_r8ml_defs_insts(insts, al_wrap((i + 1)), n, m)
        }
    }
}

/// Scan all blocks for `xa-r8ml-defs-insts` and compute predecessor counts `pc-m` per block name.
// local
fn xa_r8ml_scan_blks(blocks: Vec<Val>, i: i64, n: i64, def_m: Val, pc_m: Val) -> Val {
    if (i >= n) {
        cons(def_m, pc_m)
    } else {
        let blk = al_vec_ref(blocks, i);
        let iv = xa_air_blk_insts(blk);
        let dm1 = xa_r8ml_defs_insts(iv, 0, iv.len(), def_m);
        let tm = xa_air_blk_term(blk);
        let pc1 = (if tm.is_none() { pc_m } else { xa_r8ml_count_term_preds(xa_air_term_args(tm), pc_m) });
        xa_r8ml_scan_blks(blocks, al_wrap((i + 1)), n, dm1, pc1)
    }
}

/// Increment predecessor counts for each `blk-ref` target (including `sw-arm` targets) in terminator args `xs`.
// local
fn xa_r8ml_count_term_preds(xs: Val, pc_m: Val) -> Val {
    if xs.is_none() {
        pc_m
    } else {
        let a = head(xs);
        let tg = (if pairp(a) { xa_air_v_op_tag(a) } else { None });
        if al_eq(tg, sym("blk-ref")) {
            let tn = xa_air_v_op_arg1(a);
            xa_r8ml_count_term_preds(tail(xs), map_put(pc_m, tn, al_wrap(((if pc_m.contains_key(tn) { pc_m.get(tn) } else { 0 }) + 1))))
        } else if al_eq(tg, sym("sw-arm")) {
            xa_r8ml_count_term_preds(cons(nth(2, a), tail(xs)), pc_m)
        } else {
            xa_r8ml_count_term_preds(tail(xs), pc_m)
        }
    }
}

/// True when any operand in worklist `wl` references variable name `vn`.
// local
fn xa_r8ml_ops_use_p(wl: Val, vn: Val) -> Val {
    if wl.is_none() {
        None
    } else {
        let a = head(wl);
        let r = tail(wl);
        let tg = (if pairp(a) { xa_air_v_op_tag(a) } else { None });
        if (al_eq(tg, sym("var")) && (xa_air_v_op_arg1(a) == vn)) {
            true
        } else if al_eq(tg, sym("blk-ref")) {
            xa_r8ml_ops_use_p(xa_append_fast(xa_air_v_op_arg2(a), r), vn)
        } else if al_eq(tg, sym("sw-arm")) {
            xa_r8ml_ops_use_p(cons(nth(2, a), r), vn)
        } else {
            xa_r8ml_ops_use_p(r, vn)
        }
    }
}

/// True when variable `vn` is used anywhere in `blocks[i..n)` outside block-name set `skip-m`.
// local
fn xa_r8ml_used_outside_p(blocks: Vec<Val>, i: i64, n: i64, skip_m: Val, vn: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let blk = al_vec_ref(blocks, i);
        if skip_m.contains_key(xa_air_blk_name(blk)) {
            xa_r8ml_used_outside_p(blocks, al_wrap((i + 1)), n, skip_m, vn)
        } else {
            let iv = xa_air_blk_insts(blk);
            let tm = xa_air_blk_term(blk);
            let hit = al_or(
                xa_r8ml_insts_use_p(iv, 0, iv.len(), vn),
                || (if (!tm.is_none()) { xa_r8ml_ops_use_p(xa_air_term_args(tm), vn) } else { None })
            );
            if al_truthy(&(hit)) {
                true
            } else {
                xa_r8ml_used_outside_p(blocks, al_wrap((i + 1)), n, skip_m, vn)
            }
        }
    }
}

/// True when any instruction in `insts[i..n)` uses variable `vn`.
// local
fn xa_r8ml_insts_use_p(insts: Vec<Val>, i: i64, n: i64, vn: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&(xa_r8ml_ops_use_p(xa_air_inst_args(al_vec_ref(insts, i)), vn))) {
        true
    } else {
        xa_r8ml_insts_use_p(insts, al_wrap((i + 1)), n, vn)
    }
}

/// Decode an address `(base-op . disp)` indexed by IV `iv` (scale 1, `0 <= disp <= 65536`) for `l.load`/`l.store`/`l.loadx`/`l.storex`.
// local
fn xa_r8ml_addr(op: Val, args: Val, iv: Val, ldef_m: Val) -> Val {
    if ((op == "l.loadx") || (op == "l.storex")) {
        let bp = nth(1, args);
        let ix = nth(2, args);
        let sc = nth(3, args);
        let dp = nth(4, args);
        if (al_eq(xa_air_v_op_tag(bp), sym("var")) &&
            al_eq(xa_air_v_op_tag(ix), sym("var")) &&
            (xa_air_v_op_arg1(ix) == iv) &&
            (sc == vec![sym("imm-i"), 1]) &&
            al_eq(xa_air_v_op_tag(dp), sym("imm-i")) &&
            (xa_air_v_op_arg1(dp) >= 0) &&
            (xa_air_v_op_arg1(dp) <= 65536)) {
            cons(bp, xa_air_v_op_arg1(dp))
        } else {
            None
        }
    } else if ((op == "l.load") || (op == "l.store")) {
        let bp = nth(1, args);
        let of = nth(2, args);
        if (al_eq(xa_air_v_op_tag(bp), sym("var")) &&
            al_eq(xa_air_v_op_tag(of), sym("var")) &&
            (xa_air_v_op_arg1(of) == iv)) {
            cons(bp, 0)
        } else if (al_eq(xa_air_v_op_tag(bp), sym("var")) &&
            al_eq(xa_air_v_op_tag(of), sym("var")) &&
            ldef_m.contains_key(xa_air_v_op_arg1(of))) {
            let ai = ldef_m.get(xa_air_v_op_arg1(of));
            let aa = xa_air_inst_args(ai);
            if (!(xa_air_inst_op(ai).to_string() == "l.add")) {
                None
            } else if (al_eq(xa_air_v_op_tag(nth(0, aa)), sym("var")) &&
                (xa_air_v_op_arg1(nth(0, aa)) == iv) &&
                al_eq(xa_air_v_op_tag(nth(1, aa)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(1, aa)) >= 0) &&
                (xa_air_v_op_arg1(nth(1, aa)) <= 65536)) {
                cons(bp, xa_air_v_op_arg1(nth(1, aa)))
            } else if (al_eq(xa_air_v_op_tag(nth(1, aa)), sym("var")) &&
                (xa_air_v_op_arg1(nth(1, aa)) == iv) &&
                al_eq(xa_air_v_op_tag(nth(0, aa)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(0, aa)) >= 0) &&
                (xa_air_v_op_arg1(nth(0, aa)) <= 65536)) {
                cons(bp, xa_air_v_op_arg1(nth(0, aa)))
            } else {
                None
            }
        } else if (al_eq(xa_air_v_op_tag(bp), sym("var")) &&
            al_eq(xa_air_v_op_tag(of), sym("imm-i")) &&
            (xa_air_v_op_arg1(of) >= 0) &&
            (xa_air_v_op_arg1(of) <= 65536) &&
            ldef_m.contains_key(xa_air_v_op_arg1(bp))) {
            let pi = ldef_m.get(xa_air_v_op_arg1(bp));
            let pa = xa_air_inst_args(pi);
            if ((xa_air_inst_op(pi).to_string() == "l.ptr.add") &&
                al_eq(xa_air_v_op_tag(nth(0, pa)), sym("var")) &&
                al_eq(xa_air_v_op_tag(nth(1, pa)), sym("var")) &&
                (xa_air_v_op_arg1(nth(1, pa)) == iv)) {
                cons(nth(0, pa), xa_air_v_op_arg1(of))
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

/// Match header `blk` of an 8-byte loop `(wh ((iv i64)) ... (br c wb (exit iv)))` returning `(list iv N wb-nm exit-bref step-var)` or nil.
/// Recognizes both `(l.le iv (l.sub N 8))` and `(l.le (l.add iv 8) N)`.
// local
fn xa_r8ml_match_qhdr(blk: Val, def_m: Val) -> Val {
    let ps = xa_air_blk_params(blk);
    let tm = xa_air_blk_term(blk);
    let iv = xa_air_blk_insts(blk);
    let ni = iv.len();
    if (!(al_truthy(&(xa_r8ml_lh_p(blk))) &&
        pairp(ps) &&
        tail(ps).is_none() &&
        (xa_air_v_param_type(head(ps)).to_string() == "i64") &&
        (!tm.is_none()) &&
        (xa_air_term_op(tm).to_string() == "br") &&
        (ni >= 1) &&
        (ni <= 2))) {
        None
    } else {
        let pnm = xa_air_v_param_name(head(ps));
        let targs = xa_air_term_args(tm);
        let c_op = nth(0, targs);
        let tb = nth(1, targs);
        let fb = nth(2, targs);
        let ci = al_vec_ref(iv, al_wrap((ni - 1)));
        let cds = xa_air_inst_dsts(ci);
        let cas = xa_air_inst_args(ci);
        if (!(al_eq(xa_air_v_op_tag(c_op), sym("var")) &&
            pairp(cds) &&
            tail(cds).is_none() &&
            (xa_air_v_dst_name(head(cds)) == xa_air_v_op_arg1(c_op)) &&
            (xa_air_inst_op(ci).to_string() == "l.le") &&
            xa_air_v_op_arg2(tb).is_none() &&
            (xa_air_v_op_arg2(fb) == vec![vec![sym("var"), pnm]]))) {
            None
        } else {
            let c0 = nth(0, cas);
            let c1 = nth(1, cas);
            if ((ni == 1) &&
                al_eq(xa_air_v_op_tag(c0), sym("var")) &&
                (xa_air_v_op_arg1(c0) == pnm) &&
                al_eq(xa_air_v_op_tag(c1), sym("imm-i")) &&
                numberp(xa_air_v_op_arg1(c1)) &&
                (!f64p(xa_air_v_op_arg1(c1))) &&
                (xa_air_v_op_arg1(c1) >= 0) &&
                (xa_air_v_op_arg1(c1) <= 2147483639)) {
                vec![pnm, vec![sym("imm-i"), (xa_air_v_op_arg1(c1) + 8)], xa_air_v_op_arg1(tb), fb, None]
            } else if ((ni == 1) &&
                al_eq(xa_air_v_op_tag(c0), sym("var")) &&
                (xa_air_v_op_arg1(c0) == pnm) &&
                al_eq(xa_air_v_op_tag(c1), sym("var")) &&
                def_m.contains_key(xa_air_v_op_arg1(c1))) {
                let si = def_m.get(xa_air_v_op_arg1(c1));
                let sa = xa_air_inst_args(si);
                if ((xa_air_inst_op(si).to_string() == "l.sub") && (nth(1, sa) == vec![sym("imm-i"), 8])) {
                    vec![pnm, nth(0, sa), xa_air_v_op_arg1(tb), fb, None]
                } else {
                    None
                }
            } else if (ni == 2) {
                let a0 = iv[0];
                let a0d = xa_air_inst_dsts(a0);
                let a0a = xa_air_inst_args(a0);
                if ((xa_air_inst_op(a0).to_string() == "l.add") &&
                    pairp(a0d) &&
                    tail(a0d).is_none() &&
                    al_eq(xa_air_v_op_tag(c0), sym("var")) &&
                    (xa_air_v_op_arg1(c0) == xa_air_v_dst_name(head(a0d))) &&
                    ((al_eq(xa_air_v_op_tag(nth(0, a0a)), sym("var")) &&
                            (xa_air_v_op_arg1(nth(0, a0a)) == pnm) &&
                            (nth(1, a0a) == vec![sym("imm-i"), 8])) ||
                        (al_eq(xa_air_v_op_tag(nth(1, a0a)), sym("var")) &&
                            (xa_air_v_op_arg1(nth(1, a0a)) == pnm) &&
                            (nth(0, a0a) == vec![sym("imm-i"), 8])))) {
                    vec![pnm, c1, xa_air_v_op_arg1(tb), fb, xa_air_v_dst_name(head(a0d))]
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Match header `blk` of a 1-byte tail loop `(wh ((jv i64)) (l.lt jv N) (br c wb exit))`, returning `(list jv wb-nm exit-bref)` or nil.
// local
fn xa_r8ml_match_bhdr(blk: Val, want_n: Val) -> Val {
    let ps = xa_air_blk_params(blk);
    let tm = xa_air_blk_term(blk);
    let iv = xa_air_blk_insts(blk);
    if (!(al_truthy(&(xa_r8ml_lh_p(blk))) &&
        pairp(ps) &&
        tail(ps).is_none() &&
        (xa_air_v_param_type(head(ps)).to_string() == "i64") &&
        (!tm.is_none()) &&
        (xa_air_term_op(tm).to_string() == "br") &&
        (iv.len() == 1))) {
        None
    } else {
        let pnm = xa_air_v_param_name(head(ps));
        let targs = xa_air_term_args(tm);
        let ci = iv[0];
        let cds = xa_air_inst_dsts(ci);
        let cas = xa_air_inst_args(ci);
        if (al_eq(xa_air_v_op_tag(nth(0, targs)), sym("var")) &&
            pairp(cds) &&
            tail(cds).is_none() &&
            (xa_air_v_dst_name(head(cds)) == xa_air_v_op_arg1(nth(0, targs))) &&
            (xa_air_inst_op(ci).to_string() == "l.lt") &&
            al_eq(xa_air_v_op_tag(nth(0, cas)), sym("var")) &&
            (xa_air_v_op_arg1(nth(0, cas)) == pnm) &&
            (nth(1, cas) == want_n) &&
            (xa_air_v_op_arg2(nth(1, targs))).is_none()) {
            vec![pnm, xa_air_v_op_arg1(nth(1, targs)), nth(2, targs)]
        } else {
            None
        }
    }
}

/// Inspect a single copy-loop body `blk` of width `mty` (`"i64"` / `"i8"`) and stride `step`: returns `(list src dsrc dst ddst)` or nil.
// local
fn xa_r8ml_match_copy_body(blk: Val, hdr_nm: Val, iv: Val, mty: Val, step: i64) -> Val {
    let tm = xa_air_blk_term(blk);
    let insts = xa_air_blk_insts(blk);
    if (!(xa_air_blk_params(blk).is_none() &&
        (!tm.is_none()) &&
        (xa_air_term_op(tm).to_string() == "jump"))) {
        None
    } else {
        let jb = nth(0, xa_air_term_args(tm));
        let ja = xa_air_v_op_arg2(jb);
        let ldef = xa_r8ml_defs_insts(insts, 0, insts.len(), HashMap::new());
        if (!((xa_air_v_op_arg1(jb) == hdr_nm) &&
            pairp(ja) &&
            tail(ja).is_none() &&
            al_eq(xa_air_v_op_tag(head(ja)), sym("var")) &&
            ldef.contains_key(xa_air_v_op_arg1(head(ja))))) {
            None
        } else {
            let si = ldef.get(xa_air_v_op_arg1(head(ja)));
            let sa = xa_air_inst_args(si);
            let step_ok = (
                (xa_air_inst_op(si).to_string() == "l.add") &&
                (
                    (
                        al_eq(xa_air_v_op_tag(nth(0, sa)), sym("var")) &&
                        ((xa_air_v_op_arg1(nth(0, sa)) == iv) && (nth(1, sa) == vec![sym("imm-i"), step]))
                    ) ||
                    (
                        al_eq(xa_air_v_op_tag(nth(1, sa)), sym("var")) &&
                        ((xa_air_v_op_arg1(nth(1, sa)) == iv) && (nth(0, sa) == vec![sym("imm-i"), step]))
                    )
                )
            );
            if (!al_truthy(&(step_ok))) {
                None
            } else {
                xa_r8ml_scan_copy_body(insts, 0, insts.len(), iv, mty, ldef, None, None)
            }
        }
    }
}

/// Walk instructions of a copy body: allow pure `l.add`/`l.ptr.add`, one `mty` load, and one `mty` store of that load.
// local
fn xa_r8ml_scan_copy_body(insts: Vec<Val>, i: i64, n: i64, iv: Val, mty: Val, ldef: Val, ld_info: Val, st_info: Val) -> Val {
    if (i >= n) {
        if ((!ld_info.is_none()) && (!st_info.is_none())) {
            vec![nth(1, ld_info), nth(2, ld_info), head(st_info), tail(st_info)]
        } else {
            None
        }
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let as_ = xa_air_inst_args(ins);
        let ds = xa_air_inst_dsts(ins);
        if (!xa_air_inst_attrs(ins).is_none()) {
            None
        } else if ((op == "l.add") || (op == "l.ptr.add")) {
            xa_r8ml_scan_copy_body(insts, al_wrap((i + 1)), n, iv, mty, ldef, ld_info, st_info)
        } else if (((op == "l.load") || (op == "l.loadx")) &&
            ld_info.is_none() &&
            st_info.is_none() &&
            pairp(ds) &&
            tail(ds).is_none() &&
            (xa_air_v_param_type(head(ds)).to_string() == mty)) {
            let ad = xa_r8ml_addr(op, as_, iv, ldef);
            if ad.is_none() {
                None
            } else {
                xa_r8ml_scan_copy_body(insts, al_wrap((i + 1)), n, iv, mty, ldef, vec![xa_air_v_dst_name(head(ds)), head(ad), tail(ad)], None)
            }
        } else if (((op == "l.store") || (op == "l.storex")) &&
            (!ld_info.is_none()) &&
            st_info.is_none() &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) &&
            ((xa_air_v_op_arg1(nth(0, as_))).to_string() == mty)) {
            let vop = (if (op == "l.store") { nth(3, as_) } else { nth(5, as_) });
            let ad = xa_r8ml_addr(op, as_, iv, ldef);
            if ((!ad.is_none()) &&
                al_eq(xa_air_v_op_tag(vop), sym("var")) &&
                (xa_air_v_op_arg1(vop) == nth(0, ld_info))) {
                xa_r8ml_scan_copy_body(insts, al_wrap((i + 1)), n, iv, mty, ldef, ld_info, ad)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// True when operand `v` is constant zero (either `(imm-i 0)` or `l.trunc` of `(imm-i 0)` in `ldef`).
// local
fn xa_r8ml_zero_val_p(v: Val, ldef: Val) -> Val {
    if (v == vec![sym("imm-i"), 0]) {
        true
    } else if (al_eq(xa_air_v_op_tag(v), sym("var")) && ldef.contains_key(xa_air_v_op_arg1(v))) {
        let ti = ldef.get(xa_air_v_op_arg1(v));
        (
            (xa_air_inst_op(ti).to_string() == "l.trunc") &&
            (nth(1, xa_air_inst_args(ti)) == vec![sym("imm-i"), 0])
        )
    } else {
        None
    }
}

/// Inspect a single zero-fill loop body `blk` of width `mty` and stride `step`: returns `(dst-op . disp)` or nil.
// local
fn xa_r8ml_match_zero_body(blk: Val, hdr_nm: Val, iv: Val, mty: Val, step: i64, hdr_step_var: Val) -> Val {
    let tm = xa_air_blk_term(blk);
    let insts = xa_air_blk_insts(blk);
    if (!(xa_air_blk_params(blk).is_none() &&
        (!tm.is_none()) &&
        (xa_air_term_op(tm).to_string() == "jump"))) {
        None
    } else {
        let jb = nth(0, xa_air_term_args(tm));
        let ja = xa_air_v_op_arg2(jb);
        let ldef = xa_r8ml_defs_insts(insts, 0, insts.len(), HashMap::new());
        if (!((xa_air_v_op_arg1(jb) == hdr_nm) &&
            pairp(ja) &&
            tail(ja).is_none() &&
            al_eq(xa_air_v_op_tag(head(ja)), sym("var")))) {
            None
        } else {
            let jnm = xa_air_v_op_arg1(head(ja));
            let step_ok = if ((!hdr_step_var.is_none()) && (jnm == hdr_step_var)) {
                true
            } else {
                if ldef.contains_key(jnm) {
                    {
                        let si = ldef.get(jnm);
                        let sa = xa_air_inst_args(si);
                        (
                            (xa_air_inst_op(si).to_string() == "l.add") &&
                            (
                                (
                                    al_eq(xa_air_v_op_tag(nth(0, sa)), sym("var")) &&
                                    ((xa_air_v_op_arg1(nth(0, sa)) == iv) && (nth(1, sa) == vec![sym("imm-i"), step]))
                                ) ||
                                (
                                    al_eq(xa_air_v_op_tag(nth(1, sa)), sym("var")) &&
                                    ((xa_air_v_op_arg1(nth(1, sa)) == iv) && (nth(0, sa) == vec![sym("imm-i"), step]))
                                )
                            )
                        )
                    }
                } else {
                    None
                }
            };
            if (!al_truthy(&(step_ok))) {
                None
            } else {
                xa_r8ml_scan_zero_body(insts, 0, insts.len(), iv, mty, ldef, None)
            }
        }
    }
}

/// Walk instructions of a zero-fill body: allow pure `l.add`/`l.ptr.add`/`l.trunc` and one `mty` zero store.
// local
fn xa_r8ml_scan_zero_body(insts: Vec<Val>, i: i64, n: i64, iv: Val, mty: Val, ldef: Val, st_info: Val) -> Val {
    if (i >= n) {
        st_info
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let as_ = xa_air_inst_args(ins);
        if (!xa_air_inst_attrs(ins).is_none()) {
            None
        } else if ((op == "l.add") || (op == "l.ptr.add") || (op == "l.trunc")) {
            xa_r8ml_scan_zero_body(insts, al_wrap((i + 1)), n, iv, mty, ldef, st_info)
        } else if (((op == "l.store") || (op == "l.storex")) &&
            st_info.is_none() &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) &&
            ((xa_air_v_op_arg1(nth(0, as_))).to_string() == mty)) {
            let vop = (if (op == "l.store") { nth(3, as_) } else { nth(5, as_) });
            let ad = xa_r8ml_addr(op, as_, iv, ldef);
            if ((!ad.is_none()) && (tail(ad) == 0) && al_truthy(&(xa_r8ml_zero_val_p(vop, ldef)))) {
                xa_r8ml_scan_zero_body(insts, al_wrap((i + 1)), n, iv, mty, ldef, ad)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Safe predecessor-count lookup in `pc-m`, returning 0 for unreachable blocks absent from `pc-m`.
// local
fn xa_r8ml_pc(pc_m: Val, bn: Val) -> Val {
    if pc_m.contains_key(bn) {
        pc_m.get(bn)
    } else {
        0
    }
}

/// Redirect a single `blk-ref` to `old-nm` (with optional `want-zero-p` match) to `new-nm`.
// local
fn xa_r8ml_redir_bref(opnd: Val, old_nm: Val, new_nm: Val, want_zero_p: Val) -> Val {
    if (pairp(opnd) &&
        al_eq(xa_air_v_op_tag(opnd), sym("blk-ref")) &&
        (xa_air_v_op_arg1(opnd) == old_nm)) {
        if (al_truthy(&(want_zero_p)) && (!(xa_air_v_op_arg2(opnd) == vec![vec![sym("imm-i"), 0]]))) {
            opnd
        } else {
            vec![
                sym("blk-ref"),
                new_nm,
                (if al_truthy(&(want_zero_p)) { None } else { xa_air_v_op_arg2(opnd) })
            ]
        }
    } else {
        opnd
    }
}

/// Redirect every non-backedge `blk-ref` (including inside `sw-arm`) to `old-nm` to `new-nm`.
// local
fn xa_r8ml_redir_op(opnd: Val, old_nm: Val, new_nm: Val, want_zero_p: Val) -> Val {
    if (pairp(opnd) && al_eq(xa_air_v_op_tag(opnd), sym("sw-arm"))) {
        vec![sym("sw-arm"), nth(1, opnd), xa_r8ml_redir_bref(nth(2, opnd), old_nm, new_nm, want_zero_p)]
    } else {
        xa_r8ml_redir_bref(opnd, old_nm, new_nm, want_zero_p)
    }
}

/// Apply `xa-r8ml-redir-op` across a terminator's argument list.
// local
fn xa_r8ml_redir_args(xs: Val, old_nm: Val, new_nm: Val, want_zero_p: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_r8ml_redir_args(tail(xs), old_nm, new_nm, want_zero_p, cons(xa_r8ml_redir_op(head(xs), old_nm, new_nm, want_zero_p), acc))
    }
}

/// Rewrite non-backedge terminators in `blocks[i..n)` (skipping `skip-nm`) targeting `old-nm` -> `new-nm`.
// local
fn xa_r8ml_redir_blks(blocks: Vec<Val>, i: i64, n: i64, skip_nm: Val, old_nm: Val, new_nm: Val, want_zero_p: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let blk = al_vec_ref(blocks, i);
        let bn = xa_air_blk_name(blk);
        let tm = xa_air_blk_term(blk);
        if ((bn == skip_nm) || tm.is_none()) {
            xa_r8ml_redir_blks(blocks, al_wrap((i + 1)), n, skip_nm, old_nm, new_nm, want_zero_p, cons(blk, acc))
        } else {
            let nargs = xa_r8ml_redir_args(xa_air_term_args(tm), old_nm, new_nm, want_zero_p, None);
            xa_r8ml_redir_blks(blocks, al_wrap((i + 1)), n, skip_nm, old_nm, new_nm, want_zero_p, cons(
                xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    bn,
                    xa_air_blk_params(blk),
                    xa_air_blk_insts(blk),
                    xa_air_mk_term(xa_air_term_op(tm), nargs, xa_air_term_src(tm), xa_air_term_attrs(tm)),
                    xa_air_blk_attrs(blk)
                ),
                acc
            ))
        }
    }
}

/// Stamp `"cold"` on block `idx` (when absent) so x86-64 block layout places fast paths as straight-line fallthroughs.
// local
fn xa_r8ml_mark_cold(blocks: Vec<Val>, idx: i64) -> Val {
    let b = al_vec_ref(blocks, idx);
    let at = xa_air_blk_attrs(b);
    if al_truthy(&(xa_air_v_has_attr_p(at, "cold"))) {
        blocks
    } else {
        vec_set(
            blocks,
            idx,
            xa_air_mk_blk(
                xa_air_blk_id(b),
                xa_air_blk_name(b),
                xa_air_blk_params(b),
                xa_air_blk_insts(b),
                xa_air_blk_term(b),
                cons("cold", at)
            )
        )
    }
}

/// Replace `(l.le iv old-lim)` in `wh_q` (`idx`) with `(l.le iv new-lim)` defined in the cold fallback preheader `fb`,
/// preserving exact signed semantics while freeing `old-lim`'s register on the fast path so the leaf stays frame-free.
// local
fn xa_r8ml_rebind_qhdr(blocks: Vec<Val>, idx: i64, iv: Val, new_lim: Val) -> Val {
    let b = al_vec_ref(blocks, idx);
    let insts = xa_air_blk_insts(b);
    if (!(insts.len() == 1)) {
        blocks
    } else {
        let ci = insts[0];
        let i1 = xa_air_mk_inst(
            xa_air_inst_dsts(ci),
            "l.le",
            vec![vec![sym("var"), iv], vec![sym("var"), new_lim]],
            xa_air_inst_facts(ci),
            xa_air_inst_src(ci),
            xa_air_inst_attrs(ci)
        );
        vec_set(
            blocks,
            idx,
            xa_air_mk_blk(
                xa_air_blk_id(b),
                xa_air_blk_name(b),
                xa_air_blk_params(b),
                xa_air_list_to_vec(vec![i1]),
                xa_air_blk_term(b),
                xa_air_blk_attrs(b)
            )
        )
    }
}

/// Emit non-overlapping tail-first copy instructions for exact constant `16 <= C <= 64` (tail remainder first, then 16B
/// chunks down to offset 0, hiding store-buffer drain latency on freshly written buffer heads).
// local
fn xa_r8ml_const_copy_tail(src: Val, dsrc: i64, dst: Val, ddst: i64, off: i64, rem: i64, pfx: Val, k: i64, acc: Val) -> Val {
    if (rem <= 0) {
        acc
    } else {
        let w = (if (rem >= 8) { 8 } else { (if (rem >= 4) { 4 } else { (if (rem >= 2) { 2 } else { 1 }) }) });
        let mty = (if (w == 8) { "i64" } else { (if (w == 4) { "i32" } else { (if (w == 2) { "i16" } else { "i8" }) }) });
        let vn = concat(pfx, concat("t", k.to_string()));
        let ld = xa_air_mk_inst(
            vec![vec![vn, mty]],
            "l.load",
            vec![vec![sym("imm-type"), mty], src, vec![sym("imm-i"), al_wrap((dsrc + off))]],
            None,
            None,
            None
        );
        let st = xa_air_mk_inst(
            None,
            "l.store",
            vec![
                vec![sym("imm-type"), mty],
                dst,
                vec![sym("imm-i"), al_wrap((ddst + off))],
                vec![sym("var"), vn]
            ],
            None,
            None,
            None
        );
        xa_r8ml_const_copy_tail(src, dsrc, dst, ddst, al_wrap((off + w)), al_wrap((rem - w)), pfx, al_wrap((k + 1)), cons(st, cons(ld, acc)))
    }
}

/// Emit 16-byte SIMD copy chunks in descending order `off = hi16, hi16 - 16, ..., 0`.
// local
fn xa_r8ml_const_copy_v16(src: Val, dsrc: i64, dst: Val, ddst: i64, off: i64, pfx: Val, k: i64, acc: Val) -> Val {
    if (off < 0) {
        reverse(acc)
    } else {
        let vt = vec![sym("vec"), "i8", 16];
        let it = vec![sym("imm-type"), vt];
        let vn = concat(pfx, concat("v", k.to_string()));
        let ld = xa_air_mk_inst(
            vec![vec![vn, vt]],
            "v.load",
            vec![it, src, vec![sym("imm-i"), al_wrap((dsrc + off))]],
            None,
            None,
            None
        );
        let st = xa_air_mk_inst(
            None,
            "v.store",
            vec![it, dst, vec![sym("imm-i"), al_wrap((ddst + off))], vec![sym("var"), vn]],
            None,
            None,
            None
        );
        xa_r8ml_const_copy_v16(src, dsrc, dst, ddst, al_wrap((off - 16)), pfx, al_wrap((k + 1)), cons(st, cons(ld, acc)))
    }
}

/// Build blocks for a disjoint-guarded 16-byte SIMD copy: exact non-overlapping tail-first chunks for constant
/// `16 <= N <= 64`, else general tail-first 16B SIMD + overlapping head/tail for runtime `N >= 16`.
// local
fn xa_r8ml_build_copy_blks(tag: Val, n_op: Val, src: Val, dsrc: Val, dst: Val, ddst: Val, wh_q_nm: Val, exit_bref: Val, valtbl: Val) -> Val {
    let p = concat("mlc", tag.to_string(), "_");
    let const_n = if (al_eq(xa_air_v_op_tag(n_op), sym("imm-i")) &&
            numberp(xa_air_v_op_arg1(n_op)) &&
            (!f64p(xa_air_v_op_arg1(n_op))) &&
            (xa_air_v_op_arg1(n_op) >= 16) &&
            (xa_air_v_op_arg1(n_op) <= 64)) {
        xa_air_v_op_arg1(n_op)
    } else {
        None
    };
    let vt = vec![sym("vec"), "i8", 16];
    let it = vec![sym("imm-type"), vt];
    let bn_chk = concat(p, "chk");
    let bn_al = concat(p, "al");
    let bn_vi = concat(p, "vi");
    let bn_v16 = concat(p, "v16");
    let bn_tl = concat(p, "tl");
    let bn_fb = concat(p, "fb");
    let v_n16 = concat(p, "n16");
    let v_cn = concat(p, "cn");
    let v_sp = concat(p, "sp");
    let v_dp = concat(p, "dp");
    let v_si = concat(p, "si");
    let v_di = concat(p, "di");
    let v_df = concat(p, "df");
    let v_kd = concat(p, "kd");
    let v_sh = concat(p, "sh");
    let v_nm1 = concat(p, "nm1");
    let v_sn = concat(p, "sn");
    let v_dj = concat(p, "dj");
    let v_v0 = concat(p, "v0");
    let v_c32 = concat(p, "c32");
    let v_lm = concat(p, "lm");
    let v_vi = concat(p, "vi");
    let v_vl = concat(p, "vl");
    let v_vi1 = concat(p, "vi1");
    let v_cv = concat(p, "cv");
    let v_vt = concat(p, "vt");
    let fb = vec![sym("blk-ref"), bn_fb, None];
    let sp_op = (if (dsrc == 0) { src } else { vec![sym("var"), v_sp] });
    let dp_op = (if (ddst == 0) { dst } else { vec![sym("var"), v_dp] });
    let dk = al_wrap((al_wrap((ddst - dsrc)) - 1));
    let b_fb = xa_air_mk_blk(
        0,
        bn_fb,
        None,
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(
                    vec![vec![v_lm, "i64"]],
                    "l.sub",
                    vec![n_op, vec![sym("imm-i"), 8]],
                    None,
                    None,
                    None
                )
            ]
        ),
        xa_air_mk_term("jump", vec![vec![sym("blk-ref"), wh_q_nm, vec![vec![sym("imm-i"), 0]]]], None, None),
        vec!["cold"]
    );
    if (!const_n.is_none()) {
        let rem = (const_n & 15);
        let c16 = al_wrap((const_n - rem));
        let b_al = xa_air_mk_blk(
            0,
            bn_al,
            None,
            xa_air_list_to_vec(
                vec![
                    xa_air_mk_inst(vec![vec![v_di, "i64"]], "l.ptr.to.i64", vec![dst], None, None, None),
                    xa_air_mk_inst(vec![vec![v_si, "i64"]], "l.ptr.to.i64", vec![src], None, None, None),
                    xa_air_mk_inst(
                        vec![vec![v_df, "i64"]],
                        "l.sub",
                        vec![vec![sym("var"), v_di], vec![sym("var"), v_si]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        vec![vec![v_sh, "i64"]],
                        "l.add",
                        vec![vec![sym("var"), v_df], vec![sym("imm-i"), al_wrap((const_n + dk))]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        vec![vec![v_dj, "b1"]],
                        "l.ule",
                        vec![vec![sym("var"), v_sh], vec![sym("imm-i"), al_wrap((2 * al_wrap((const_n - 1))))]],
                        None,
                        None,
                        None
                    )
                ]
            ),
            xa_air_mk_term(
                "br",
                vec![vec![sym("var"), v_dj], fb, vec![sym("blk-ref"), bn_vi, None]],
                None,
                None
            ),
            None
        );
        let tis = xa_r8ml_const_copy_tail(src, dsrc, dst, ddst, c16, rem, p, 0, None);
        let vis = xa_r8ml_const_copy_v16(src, dsrc, dst, ddst, al_wrap((c16 - 16)), p, 0, tis);
        let b_vi = xa_air_mk_blk(
            0,
            bn_vi,
            None,
            xa_air_list_to_vec(vis),
            xa_air_mk_term("jump", vec![exit_bref], None, None),
            None
        );
        vec![bn_al, v_lm, vec![b_al, b_vi, b_fb]]
    } else {
        let b_chk = xa_air_mk_blk(
            0,
            bn_chk,
            None,
            xa_air_list_to_vec(vec![xa_air_mk_inst(vec![vec![v_cn, "b1"]], "l.lt", vec![n_op, vec![sym("imm-i"), 16]], None, None, None)]),
            xa_air_mk_term(
                "br",
                vec![vec![sym("var"), v_cn], fb, vec![sym("blk-ref"), concat(p, "hi"), None]],
                None,
                None
            ),
            None
        );
        let b_hi = xa_air_mk_blk(
            0,
            concat(p, "hi"),
            None,
            xa_air_list_to_vec(
                vec![
                    xa_air_mk_inst(
                        vec![vec![concat(p, "ch"), "b1"]],
                        "l.gt",
                        vec![n_op, vec![sym("imm-i"), 2147483647]],
                        None,
                        None,
                        None
                    )
                ]
            ),
            xa_air_mk_term(
                "br",
                vec![vec![sym("var"), concat(p, "ch")], fb, vec![sym("blk-ref"), bn_al, None]],
                None,
                None
            ),
            None
        );
        let b_al = xa_air_mk_blk(
            0,
            bn_al,
            None,
            xa_air_list_to_vec(
                vec![
                    xa_air_mk_inst(vec![vec![v_di, "i64"]], "l.ptr.to.i64", vec![dst], None, None, None),
                    xa_air_mk_inst(vec![vec![v_si, "i64"]], "l.ptr.to.i64", vec![src], None, None, None),
                    xa_air_mk_inst(
                        vec![vec![v_df, "i64"]],
                        "l.sub",
                        vec![vec![sym("var"), v_di], vec![sym("var"), v_si]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        vec![vec![v_kd, "i64"]],
                        "l.add",
                        vec![n_op, vec![sym("imm-i"), dk]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        vec![vec![v_sh, "i64"]],
                        "l.add",
                        vec![vec![sym("var"), v_df], vec![sym("var"), v_kd]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        vec![vec![v_nm1, "i64"]],
                        "l.sub",
                        vec![n_op, vec![sym("imm-i"), 1]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        vec![vec![v_sn, "i64"]],
                        "l.shl",
                        vec![vec![sym("var"), v_nm1], vec![sym("imm-i"), 1]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        vec![vec![v_dj, "b1"]],
                        "l.ule",
                        vec![vec![sym("var"), v_sh], vec![sym("var"), v_sn]],
                        None,
                        None,
                        None
                    )
                ]
            ),
            xa_air_mk_term(
                "br",
                vec![vec![sym("var"), v_dj], fb, vec![sym("blk-ref"), bn_vi, None]],
                None,
                None
            ),
            None
        );
        let vi_is0 = vec![
            xa_air_mk_inst(
                vec![vec![v_n16, "i64"]],
                "l.sub",
                vec![n_op, vec![sym("imm-i"), 16]],
                None,
                None,
                None
            ),
            xa_air_mk_inst(
                vec![vec![v_vt, vt]],
                "v.load",
                vec![it, sp_op, vec![sym("var"), v_n16]],
                None,
                None,
                None
            ),
            xa_air_mk_inst(
                None,
                "v.store",
                vec![it, dp_op, vec![sym("var"), v_n16], vec![sym("var"), v_vt]],
                None,
                None,
                None
            ),
            xa_air_mk_inst(
                vec![vec![v_c32, "b1"]],
                "l.gt",
                vec![vec![sym("var"), v_n16], vec![sym("imm-i"), 16]],
                None,
                None,
                None
            )
        ];
        let vi_is1 = if (ddst == 0) {
            vi_is0
        } else {
            cons(
                xa_air_mk_inst(
                    vec![vec![v_dp, "ptr"]],
                    "l.ptr.add",
                    vec![dst, vec![sym("imm-i"), ddst]],
                    None,
                    None,
                    None
                ),
                vi_is0
            )
        };
        let vi_is2 = if (dsrc == 0) {
            vi_is1
        } else {
            cons(
                xa_air_mk_inst(
                    vec![vec![v_sp, "ptr"]],
                    "l.ptr.add",
                    vec![src, vec![sym("imm-i"), dsrc]],
                    None,
                    None,
                    None
                ),
                vi_is1
            )
        };
        let bn_v2 = concat(p, "v2");
        let v_v2 = concat(p, "v2");
        let v_c48 = concat(p, "c48");
        let b_vi = xa_air_mk_blk(
            0,
            bn_vi,
            None,
            xa_air_list_to_vec(vi_is2),
            xa_air_mk_term(
                "br",
                vec![vec![sym("var"), v_c32], vec![sym("blk-ref"), bn_v2, None], vec![sym("blk-ref"), bn_tl, None]],
                None,
                None
            ),
            None
        );
        let b_v2 = xa_air_mk_blk(
            0,
            bn_v2,
            None,
            xa_air_list_to_vec(
                vec![
                    xa_air_mk_inst(
                        vec![vec![v_v2, vt]],
                        "v.load",
                        vec![it, sp_op, vec![sym("imm-i"), 16]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        None,
                        "v.store",
                        vec![it, dp_op, vec![sym("imm-i"), 16], vec![sym("var"), v_v2]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        vec![vec![v_c48, "b1"]],
                        "l.gt",
                        vec![vec![sym("var"), v_n16], vec![sym("imm-i"), 32]],
                        None,
                        None,
                        None
                    )
                ]
            ),
            xa_air_mk_term(
                "br",
                vec![
                    vec![sym("var"), v_c48],
                    vec![sym("blk-ref"), bn_v16, vec![vec![sym("imm-i"), 32]]],
                    vec![sym("blk-ref"), bn_tl, None]
                ],
                None,
                None
            ),
            None
        );
        let b_v16 = xa_air_mk_blk(
            0,
            bn_v16,
            vec![vec![v_vi, "i64"]],
            xa_air_list_to_vec(
                vec![
                    xa_air_mk_inst(
                        vec![vec![v_vl, vt]],
                        "v.load",
                        vec![it, sp_op, vec![sym("var"), v_vi]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        None,
                        "v.store",
                        vec![it, dp_op, vec![sym("var"), v_vi], vec![sym("var"), v_vl]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        vec![vec![v_vi1, "i64"]],
                        "l.add",
                        vec![vec![sym("var"), v_vi], vec![sym("imm-i"), 16]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        vec![vec![v_cv, "b1"]],
                        "l.lt",
                        vec![vec![sym("var"), v_vi1], vec![sym("var"), v_n16]],
                        None,
                        None,
                        None
                    )
                ]
            ),
            xa_air_mk_term(
                "br",
                vec![
                    vec![sym("var"), v_cv],
                    vec![sym("blk-ref"), bn_v16, vec![vec![sym("var"), v_vi1]]],
                    vec![sym("blk-ref"), bn_tl, None]
                ],
                None,
                None
            ),
            vec!["loop-header", "cold"]
        );
        let b_tl = xa_air_mk_blk(
            0,
            bn_tl,
            None,
            xa_air_list_to_vec(
                vec![
                    xa_air_mk_inst(
                        vec![vec![v_v0, vt]],
                        "v.load",
                        vec![it, sp_op, vec![sym("imm-i"), 0]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        None,
                        "v.store",
                        vec![it, dp_op, vec![sym("imm-i"), 0], vec![sym("var"), v_v0]],
                        None,
                        None,
                        None
                    )
                ]
            ),
            xa_air_mk_term("jump", vec![exit_bref], None, None),
            None
        );
        vec![bn_chk, v_lm, vec![b_chk, b_hi, b_al, b_vi, b_v2, b_v16, b_tl, b_fb]]
    }
}

/// Emit exact non-overlapping zero stores for constant range `[off, off + rem)` (`1 <= rem <= 64`).
// local
fn xa_r8ml_const_zero_insts(dst: Val, off: i64, rem: i64, pfx: Val, k: i64, acc: Val) -> Val {
    if (rem <= 0) {
        reverse(acc)
    } else {
        let w = (if (rem >= 8) { 8 } else { (if (rem >= 4) { 4 } else { (if (rem >= 2) { 2 } else { 1 }) }) });
        let mty = (if (w == 8) { "i64" } else { (if (w == 4) { "i32" } else { (if (w == 2) { "i16" } else { "i8" }) }) });
        let vn = concat(pfx, concat("z", k.to_string()));
        let acc1 = if (w == 8) {
            cons(
                xa_air_mk_inst(
                    None,
                    "l.store",
                    vec![vec![sym("imm-type"), "i64"], dst, vec![sym("imm-i"), off], vec![sym("imm-i"), 0]],
                    None,
                    None,
                    None
                ),
                acc
            )
        } else {
            cons(
                xa_air_mk_inst(
                    None,
                    "l.store",
                    vec![vec![sym("imm-type"), mty], dst, vec![sym("imm-i"), off], vec![sym("var"), vn]],
                    None,
                    None,
                    None
                ),
                cons(
                    xa_air_mk_inst(
                        vec![vec![vn, mty]],
                        "l.trunc",
                        vec![vec![sym("imm-type"), mty], vec![sym("imm-i"), 0]],
                        None,
                        None,
                        None
                    ),
                    acc
                )
            )
        };
        xa_r8ml_const_zero_insts(dst, al_wrap((off + w)), al_wrap((rem - w)), pfx, al_wrap((k + 1)), acc1)
    }
}

/// Return the unique constant `imm-i` entry argument passed into `hq-nm` across all non-backedge preds, or nil.
// local
fn xa_r8ml_const_entry_arg(blocks: Vec<Val>, i: i64, n: i64, skip_nm: Val, hq_nm: Val, found: Val) -> Val {
    if (i >= n) {
        if al_eq(found, sym("none")) {
            None
        } else {
            found
        }
    } else {
        let blk = al_vec_ref(blocks, i);
        let tm = xa_air_blk_term(blk);
        if ((xa_air_blk_name(blk) == skip_nm) || tm.is_none()) {
            xa_r8ml_const_entry_arg(blocks, al_wrap((i + 1)), n, skip_nm, hq_nm, found)
        } else {
            let nf = xa_r8ml_const_entry_in_args(xa_air_term_args(tm), hq_nm, found);
            if nf.is_none() {
                None
            } else {
                xa_r8ml_const_entry_arg(blocks, al_wrap((i + 1)), n, skip_nm, hq_nm, nf)
            }
        }
    }
}

/// Scan terminator args `xs` (including `sw-arm` targets) for `(blk-ref hq-nm ((imm-i C)))` consistency.
// local
fn xa_r8ml_const_entry_in_args(xs: Val, hq_nm: Val, found: Val) -> Val {
    if xs.is_none() {
        found
    } else {
        let a = head(xs);
        let tg = (if pairp(a) { xa_air_v_op_tag(a) } else { None });
        if (al_eq(tg, sym("blk-ref")) && (xa_air_v_op_arg1(a) == hq_nm)) {
            let ea = xa_air_v_op_arg2(a);
            if (pairp(ea) &&
                tail(ea).is_none() &&
                al_eq(xa_air_v_op_tag(head(ea)), sym("imm-i")) &&
                numberp(xa_air_v_op_arg1(head(ea))) &&
                (!f64p(xa_air_v_op_arg1(head(ea))))) {
                let v = xa_air_v_op_arg1(head(ea));
                if (al_eq(found, sym("none")) || (found == v)) {
                    xa_r8ml_const_entry_in_args(tail(xs), hq_nm, v)
                } else {
                    None
                }
            } else {
                None
            }
        } else if al_eq(tg, sym("sw-arm")) {
            xa_r8ml_const_entry_in_args(cons(nth(2, a), tail(xs)), hq_nm, found)
        } else {
            xa_r8ml_const_entry_in_args(tail(xs), hq_nm, found)
        }
    }
}

/// Build blocks for overlapping 8B/4B/2B/1B + 16B SIMD zero-fill; returns `(cons entry-nm new-blks)`.
/// For constant `16 <= N <= 2^31-1`, tests `(zk - (N - 16)) u<= 8` first in one branch for the hot `8..16`B tail.
// local
fn xa_r8ml_build_zero_blks(tag: Val, n_op: Val, dst: Val, wh_zq_nm: Val, exit_bref: Val) -> Val {
    let p = concat("mlz", tag.to_string(), "_");
    let vt = vec![sym("vec"), "i8", 16];
    let it = vec![sym("imm-type"), vt];
    let const_n = if (al_eq(xa_air_v_op_tag(n_op), sym("imm-i")) &&
            numberp(xa_air_v_op_arg1(n_op)) &&
            (!f64p(xa_air_v_op_arg1(n_op))) &&
            (xa_air_v_op_arg1(n_op) >= 16) &&
            (xa_air_v_op_arg1(n_op) <= 2147483647)) {
        xa_air_v_op_arg1(n_op)
    } else {
        None
    };
    let bn_fast = concat(p, "f8");
    let bn_chk = concat(p, "chk");
    let bn_rem = concat(p, "rem");
    let bn_ge8 = concat(p, "ge8");
    let bn_816 = concat(p, "816");
    let bn_big = concat(p, "big");
    let bn_vi = concat(p, "vi");
    let bn_v16 = concat(p, "v16");
    let bn_vtl = concat(p, "vtl");
    let bn_lt8 = concat(p, "lt8");
    let bn_17 = concat(p, "17");
    let bn_47 = concat(p, "47");
    let bn_13 = concat(p, "13");
    let bn_23 = concat(p, "23");
    let bn_1 = concat(p, "1");
    let v_zk = concat(p, "zk");
    let v_cd = concat(p, "cd");
    let v_rm = concat(p, "rm");
    let v_g8 = concat(p, "g8");
    let v_l16 = concat(p, "l16");
    let v_fsub = concat(p, "fs");
    let v_fok = concat(p, "fo");
    let v_n8 = concat(p, "n8");
    let v_ok = concat(p, "ok");
    let v_vz = concat(p, "vz");
    let v_n16 = concat(p, "n16");
    let v_zi = concat(p, "zi");
    let v_zi1 = concat(p, "zi1");
    let v_cz = concat(p, "cz");
    let v_ng = concat(p, "ng");
    let v_g4 = concat(p, "g4");
    let v_z32 = concat(p, "z32");
    let v_n4 = concat(p, "n4");
    let v_g2 = concat(p, "g2");
    let v_z16 = concat(p, "z16");
    let v_n2 = concat(p, "n2");
    let v_z8 = concat(p, "z8");
    let fb = vec![sym("blk-ref"), wh_zq_nm, vec![vec![sym("var"), v_zk]]];
    let jex = xa_air_mk_term("jump", vec![exit_bref], None, None);
    let b_fast = if const_n.is_none() {
        None
    } else {
        xa_air_mk_blk(
            0,
            bn_fast,
            vec![vec![v_zk, "i64"]],
            xa_air_list_to_vec(
                vec![
                    xa_air_mk_inst(
                        vec![vec![v_fsub, "i64"]],
                        "l.sub",
                        vec![vec![sym("var"), v_zk], vec![sym("imm-i"), al_wrap((const_n - 16))]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        vec![vec![v_fok, "b1"]],
                        "l.ule",
                        vec![vec![sym("var"), v_fsub], vec![sym("imm-i"), 8]],
                        None,
                        None,
                        None
                    )
                ]
            ),
            xa_air_mk_term(
                "br",
                vec![
                    vec![sym("var"), v_fok],
                    vec![sym("blk-ref"), bn_816, None],
                    vec![sym("blk-ref"), bn_chk, None]
                ],
                None,
                None
            ),
            None
        )
    };
    let b_chk = xa_air_mk_blk(
        0,
        bn_chk,
        (if const_n.is_none() { vec![vec![v_zk, "i64"]] } else { None }),
        xa_air_list_to_vec(vec![xa_air_mk_inst(vec![vec![v_cd, "b1"]], "l.ge", vec![vec![sym("var"), v_zk], n_op], None, None, None)]),
        xa_air_mk_term(
            "br",
            vec![vec![sym("var"), v_cd], exit_bref, vec![sym("blk-ref"), bn_rem, None]],
            None,
            None
        ),
        (if const_n.is_none() { None } else { vec!["cold"] })
    );
    let b_rem = xa_air_mk_blk(
        0,
        bn_rem,
        None,
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(
                    vec![vec![v_rm, "i64"]],
                    "l.sub",
                    vec![n_op, vec![sym("var"), v_zk]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    vec![vec![v_g8, "b1"]],
                    "l.ge",
                    vec![vec![sym("var"), v_rm], vec![sym("imm-i"), 8]],
                    None,
                    None,
                    None
                )
            ]
        ),
        xa_air_mk_term(
            "br",
            vec![vec![sym("var"), v_g8], vec![sym("blk-ref"), bn_ge8, None], vec![sym("blk-ref"), bn_lt8, None]],
            None,
            None
        ),
        (if const_n.is_none() { None } else { vec!["cold"] })
    );
    let b_ge8 = xa_air_mk_blk(
        0,
        bn_ge8,
        None,
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(
                    vec![vec![v_l16, "b1"]],
                    "l.ule",
                    vec![vec![sym("var"), v_rm], vec![sym("imm-i"), 16]],
                    None,
                    None,
                    None
                )
            ]
        ),
        xa_air_mk_term(
            "br",
            vec![
                vec![sym("var"), v_l16],
                vec![sym("blk-ref"), bn_816, None],
                vec![sym("blk-ref"), bn_big, None]
            ],
            None,
            None
        ),
        (if const_n.is_none() { None } else { vec!["cold"] })
    );
    let b_816 = xa_air_mk_blk(
        0,
        bn_816,
        None,
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(
                    None,
                    "l.store",
                    vec![vec![sym("imm-type"), "i64"], dst, vec![sym("var"), v_zk], vec![sym("imm-i"), 0]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    vec![vec![v_n8, "i64"]],
                    "l.sub",
                    vec![n_op, vec![sym("imm-i"), 8]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    None,
                    "l.store",
                    vec![vec![sym("imm-type"), "i64"], dst, vec![sym("var"), v_n8], vec![sym("imm-i"), 0]],
                    None,
                    None,
                    None
                )
            ]
        ),
        jex,
        None
    );
    let b_big = xa_air_mk_blk(
        0,
        bn_big,
        None,
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(
                    vec![vec![v_ok, "b1"]],
                    "l.ule",
                    vec![vec![sym("var"), v_rm], vec![sym("imm-i"), 2147483631]],
                    None,
                    None,
                    None
                )
            ]
        ),
        xa_air_mk_term(
            "br",
            vec![vec![sym("var"), v_ok], vec![sym("blk-ref"), bn_vi, None], fb],
            None,
            None
        ),
        vec!["cold"]
    );
    let b_vi = xa_air_mk_blk(
        0,
        bn_vi,
        None,
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(
                    vec![vec![v_vz, vt]],
                    "v.broadcast",
                    vec![it, vec![sym("imm-i"), 0]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    vec![vec![v_n16, "i64"]],
                    "l.sub",
                    vec![n_op, vec![sym("imm-i"), 16]],
                    None,
                    None,
                    None
                )
            ]
        ),
        xa_air_mk_term("jump", vec![vec![sym("blk-ref"), bn_v16, vec![vec![sym("var"), v_zk]]]], None, None),
        vec!["cold"]
    );
    let b_v16 = xa_air_mk_blk(
        0,
        bn_v16,
        vec![vec![v_zi, "i64"]],
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(
                    None,
                    "v.store",
                    vec![it, dst, vec![sym("var"), v_zi], vec![sym("var"), v_vz]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    vec![vec![v_zi1, "i64"]],
                    "l.add",
                    vec![vec![sym("var"), v_zi], vec![sym("imm-i"), 16]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    vec![vec![v_cz, "b1"]],
                    "l.le",
                    vec![vec![sym("var"), v_zi1], vec![sym("var"), v_n16]],
                    None,
                    None,
                    None
                )
            ]
        ),
        xa_air_mk_term(
            "br",
            vec![
                vec![sym("var"), v_cz],
                vec![sym("blk-ref"), bn_v16, vec![vec![sym("var"), v_zi1]]],
                vec![sym("blk-ref"), bn_vtl, None]
            ],
            None,
            None
        ),
        vec!["loop-header", "cold"]
    );
    let b_vtl = xa_air_mk_blk(
        0,
        bn_vtl,
        None,
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(
                    None,
                    "v.store",
                    vec![it, dst, vec![sym("var"), v_n16], vec![sym("var"), v_vz]],
                    None,
                    None,
                    None
                )
            ]
        ),
        jex,
        vec!["cold"]
    );
    let b_lt8 = xa_air_mk_blk(
        0,
        bn_lt8,
        None,
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(
                    vec![vec![v_ng, "b1"]],
                    "l.le",
                    vec![vec![sym("var"), v_rm], vec![sym("imm-i"), 0]],
                    None,
                    None,
                    None
                )
            ]
        ),
        xa_air_mk_term(
            "br",
            vec![vec![sym("var"), v_ng], fb, vec![sym("blk-ref"), bn_17, None]],
            None,
            None
        ),
        vec!["cold"]
    );
    let b_17 = xa_air_mk_blk(
        0,
        bn_17,
        None,
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(
                    vec![vec![v_g4, "b1"]],
                    "l.ge",
                    vec![vec![sym("var"), v_rm], vec![sym("imm-i"), 4]],
                    None,
                    None,
                    None
                )
            ]
        ),
        xa_air_mk_term(
            "br",
            vec![vec![sym("var"), v_g4], vec![sym("blk-ref"), bn_47, None], vec![sym("blk-ref"), bn_13, None]],
            None,
            None
        ),
        vec!["cold"]
    );
    let b_47 = xa_air_mk_blk(
        0,
        bn_47,
        None,
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(
                    vec![vec![v_z32, "i32"]],
                    "l.trunc",
                    vec![vec![sym("imm-type"), "i32"], vec![sym("imm-i"), 0]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    None,
                    "l.store",
                    vec![vec![sym("imm-type"), "i32"], dst, vec![sym("var"), v_zk], vec![sym("var"), v_z32]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    vec![vec![v_n4, "i64"]],
                    "l.sub",
                    vec![n_op, vec![sym("imm-i"), 4]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    None,
                    "l.store",
                    vec![vec![sym("imm-type"), "i32"], dst, vec![sym("var"), v_n4], vec![sym("var"), v_z32]],
                    None,
                    None,
                    None
                )
            ]
        ),
        jex,
        vec!["cold"]
    );
    let b_13 = xa_air_mk_blk(
        0,
        bn_13,
        None,
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(
                    vec![vec![v_g2, "b1"]],
                    "l.ge",
                    vec![vec![sym("var"), v_rm], vec![sym("imm-i"), 2]],
                    None,
                    None,
                    None
                )
            ]
        ),
        xa_air_mk_term(
            "br",
            vec![vec![sym("var"), v_g2], vec![sym("blk-ref"), bn_23, None], vec![sym("blk-ref"), bn_1, None]],
            None,
            None
        ),
        vec!["cold"]
    );
    let b_23 = xa_air_mk_blk(
        0,
        bn_23,
        None,
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(
                    vec![vec![v_z16, "i16"]],
                    "l.trunc",
                    vec![vec![sym("imm-type"), "i16"], vec![sym("imm-i"), 0]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    None,
                    "l.store",
                    vec![vec![sym("imm-type"), "i16"], dst, vec![sym("var"), v_zk], vec![sym("var"), v_z16]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    vec![vec![v_n2, "i64"]],
                    "l.sub",
                    vec![n_op, vec![sym("imm-i"), 2]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    None,
                    "l.store",
                    vec![vec![sym("imm-type"), "i16"], dst, vec![sym("var"), v_n2], vec![sym("var"), v_z16]],
                    None,
                    None,
                    None
                )
            ]
        ),
        jex,
        vec!["cold"]
    );
    let b_1 = xa_air_mk_blk(
        0,
        bn_1,
        None,
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(
                    vec![vec![v_z8, "i8"]],
                    "l.trunc",
                    vec![vec![sym("imm-type"), "i8"], vec![sym("imm-i"), 0]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    None,
                    "l.store",
                    vec![vec![sym("imm-type"), "i8"], dst, vec![sym("var"), v_zk], vec![sym("var"), v_z8]],
                    None,
                    None,
                    None
                )
            ]
        ),
        jex,
        vec!["cold"]
    );
    let tail_blks = vec![b_chk, b_rem, b_ge8, b_816, b_big, b_vi, b_v16, b_vtl, b_lt8, b_17, b_47, b_13, b_23, b_1];
    if const_n.is_none() {
        cons(bn_chk, tail_blks)
    } else {
        cons(bn_fast, cons(b_fast, tail_blks))
    }
}

/// Scan loop headers `i..nb-1` for matching 8B+1B copy or zero-fill loop pairs and apply one rewrite at a time.
// local
fn xa_r8ml_scan_round(fn_: Val, i: i64, tag: i64, def_m: Val, pc_m: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    let bidx = xa_air_fn_blkidx(fn_);
    if (i >= nb) {
        None
    } else {
        let hq = al_vec_ref(blocks, i);
        let hq_nm = xa_air_blk_name(hq);
        let qh = if (al_truthy(&(xa_r8ml_lh_p(hq))) &&
                (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(hq), "ml-done")))))) {
            xa_r8ml_match_qhdr(hq, def_m)
        } else {
            None
        };
        if qh.is_none() {
            xa_r8ml_scan_round(fn_, al_wrap((i + 1)), tag, def_m, pc_m)
        } else {
            let iv = nth(0, qh);
            let n_op = nth(1, qh);
            let wbq_nm = nth(2, qh);
            let hb_ref = nth(3, qh);
            let step_v = nth(4, qh);
            let hb_nm = xa_air_v_op_arg1(hb_ref);
            let wbq_i = bidx.get(wbq_nm);
            let hb_i = bidx.get(hb_nm);
            let bh = if ((!wbq_i.is_none()) &&
                    (!hb_i.is_none()) &&
                    (xa_r8ml_pc(pc_m, wbq_nm) == 1) &&
                    (xa_r8ml_pc(pc_m, hb_nm) == 2)) {
                xa_r8ml_match_bhdr(al_vec_ref(blocks, hb_i), n_op)
            } else {
                None
            };
            let wbb_nm = (if bh.is_none() { None } else { nth(1, bh) });
            let wbb_i = (if wbb_nm.is_none() { None } else { bidx.get(wbb_nm) });
            let ok_sh = ((!wbb_i.is_none()) && (xa_r8ml_pc(pc_m, wbb_nm) == 1));
            if (!al_truthy(&(ok_sh))) {
                xa_r8ml_scan_round(fn_, al_wrap((i + 1)), tag, def_m, pc_m)
            } else {
                let jv = nth(0, bh);
                let ex_ref = nth(2, bh);
                let skip = map_put(map_put(map_put(map_put(HashMap::new(), hq_nm, true), wbq_nm, true), hb_nm, true), wbb_nm, true);
                let ex_uses_iv = xa_r8ml_ops_use_p(xa_air_v_op_arg2(ex_ref), iv);
                let ex_uses_jv = xa_r8ml_ops_use_p(xa_air_v_op_arg2(ex_ref), jv);
                let valtbl = xa_air_fn_valtbl(fn_);
                let dead_ivs = if (!al_truthy(&(ex_uses_iv))) {
                    if (!(al_truthy(&(xa_r8ml_used_outside_p(blocks, 0, nb, skip, iv))))) {
                        if (!(al_truthy(&(xa_r8ml_used_outside_p(blocks, 0, nb, skip, jv))))) {
                            if al_truthy(&(xa_r8ml_blk_defs_dead_p(xa_air_blk_insts(al_vec_ref(blocks, i)), 0, (xa_air_blk_insts(al_vec_ref(blocks, i))).len(), blocks, nb, skip))) {
                                xa_r8ml_blk_defs_dead_p(xa_air_blk_insts(al_vec_ref(blocks, hb_i)), 0, (xa_air_blk_insts(al_vec_ref(blocks, hb_i))).len(), blocks, nb, skip)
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
                let cp_ex_ref = (if al_truthy(&(ex_uses_jv)) { xa_r8ml_subst_ex_ref(ex_ref, jv, n_op) } else { ex_ref });
                let cp_q = if (al_truthy(&(dead_ivs)) && (xa_r8ml_pc(pc_m, hq_nm) == 2)) {
                    xa_r8ml_match_copy_body(al_vec_ref(blocks, wbq_i), hq_nm, iv, "i64", 8)
                } else {
                    None
                };
                let cp_b = if cp_q.is_none() {
                    None
                } else {
                    xa_r8ml_match_copy_body(al_vec_ref(blocks, wbb_i), hb_nm, jv, "i8", 1)
                };
                let cp_ok = if (!cp_b.is_none()) {
                    if (cp_q == cp_b) {
                        if ((xa_air_v_op_type(nth(0, cp_q), valtbl)).to_string() == "ptr") {
                            if ((xa_air_v_op_type(nth(2, cp_q), valtbl)).to_string() == "ptr") {
                                xa_r8ml_has_zero_entry_p(blocks, 0, nb, wbq_nm, hq_nm)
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
                let zr_q = if (al_truthy(&(dead_ivs)) && (!al_truthy(&(ex_uses_jv))) && (!al_truthy(&(cp_ok)))) {
                    xa_r8ml_match_zero_body(al_vec_ref(blocks, wbq_i), hq_nm, iv, "i64", 8, step_v)
                } else {
                    None
                };
                let zr_b = if zr_q.is_none() {
                    None
                } else {
                    xa_r8ml_match_zero_body(al_vec_ref(blocks, wbb_i), hb_nm, jv, "i8", 1, None)
                };
                let zr_ok = (
                    (!zr_b.is_none()) &&
                    ((zr_q == zr_b) && ((xa_air_v_op_type(head(zr_q), valtbl)).to_string() == "ptr"))
                );
                if al_truthy(&(cp_ok)) {
                    let built = xa_r8ml_build_copy_blks(tag, n_op, nth(0, cp_q), nth(1, cp_q), nth(2, cp_q), nth(3, cp_q), hq_nm, cp_ex_ref, xa_air_fn_valtbl(fn_));
                    let b0 = xa_r8ml_rebind_qhdr(xa_r8ml_mark_done(blocks, i), i, iv, nth(1, built));
                    let b1 = xa_r8ml_mark_cold(xa_r8ml_mark_cold(xa_r8ml_mark_cold(xa_r8ml_mark_cold(b0, i), wbq_i), hb_i), wbb_i);
                    let b2 = xa_r8ml_redir_blks(b1, 0, nb, wbq_nm, hq_nm, nth(0, built), true, None);
                    xa_air_opt_rebuild_fn(fn_, xa_air_opt_l_append_blks(b2, 0, nb, nth(2, built), None))
                } else if al_truthy(&(zr_ok)) {
                    let ck = xa_r8ml_const_entry_arg(blocks, 0, nb, wbq_nm, hq_nm, sym("none"));
                    let cn = if ((!ck.is_none()) &&
                            al_eq(xa_air_v_op_tag(n_op), sym("imm-i")) &&
                            numberp(xa_air_v_op_arg1(n_op)) &&
                            (!f64p(xa_air_v_op_arg1(n_op)))) {
                        xa_air_v_op_arg1(n_op)
                    } else {
                        None
                    };
                    let built = if ((!cn.is_none()) && (ck >= 0) && (cn > ck) && ((cn - ck) <= 64)) {
                        {
                            let p = concat("mlz", tag.to_string(), "_");
                            let bn = concat(p, "cz");
                            let zb = xa_air_mk_blk(
                                0,
                                bn,
                                vec![vec![concat(p, "zk"), "i64"]],
                                xa_air_list_to_vec(xa_r8ml_const_zero_insts(head(zr_q), ck, (cn - ck), p, 0, None)),
                                xa_air_mk_term("jump", vec![ex_ref], None, None),
                                None
                            );
                            cons(bn, vec![zb])
                        }
                    } else {
                        xa_r8ml_build_zero_blks(tag, n_op, head(zr_q), hq_nm, ex_ref)
                    };
                    let b1 = xa_r8ml_mark_cold(xa_r8ml_mark_cold(xa_r8ml_mark_cold(xa_r8ml_mark_cold(xa_r8ml_mark_done(blocks, i), i), wbq_i), hb_i), wbb_i);
                    let b2 = xa_r8ml_redir_blks(b1, 0, nb, wbq_nm, hq_nm, head(built), None, None);
                    xa_air_opt_rebuild_fn(fn_, xa_air_opt_l_append_blks(b2, 0, nb, tail(built), None))
                } else {
                    xa_r8ml_scan_round(fn_, al_wrap((i + 1)), tag, def_m, pc_m)
                }
            }
        }
    }
}

/// Replace `(var jv)` with `n-op` in `ex-ref`'s block arguments (sound on the fast SIMD copy path where `n >= 16 > 0`).
// local
fn xa_r8ml_subst_ex_args(args: Val, jv: Val, n_op: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        let a = head(args);
        xa_r8ml_subst_ex_args(tail(args), jv, n_op, cons(
            if (pairp(a) && al_eq(xa_air_v_op_tag(a), sym("var")) && (xa_air_v_op_arg1(a) == jv)) {
                n_op
            } else {
                a
            },
            acc
        ))
    }
}

/// Rewrite `ex-ref = (blk-ref nm args)` replacing `(var jv)` with `n-op`.
// local
fn xa_r8ml_subst_ex_ref(ex_ref: Val, jv: Val, n_op: Val) -> Val {
    vec![
        sym("blk-ref"),
        xa_air_v_op_arg1(ex_ref),
        xa_r8ml_subst_ex_args(xa_air_v_op_arg2(ex_ref), jv, n_op, None)
    ]
}

/// True when the non-backedge incoming edge into `hq-nm` passes constant `(imm-i 0)`.
// local
fn xa_r8ml_has_zero_entry_p(blocks: Vec<Val>, i: i64, n: i64, skip_nm: Val, hq_nm: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let blk = al_vec_ref(blocks, i);
        let tm = xa_air_blk_term(blk);
        if ((xa_air_blk_name(blk) == skip_nm) || tm.is_none()) {
            xa_r8ml_has_zero_entry_p(blocks, al_wrap((i + 1)), n, skip_nm, hq_nm)
        } else if al_truthy(&(xa_r8ml_args_has_zero_ref_p(xa_air_term_args(tm), hq_nm))) {
            true
        } else {
            xa_r8ml_has_zero_entry_p(blocks, al_wrap((i + 1)), n, skip_nm, hq_nm)
        }
    }
}

/// True when terminator arg list `xs` contains `(blk-ref hq-nm ((imm-i 0)))`.
// local
fn xa_r8ml_args_has_zero_ref_p(xs: Val, hq_nm: Val) -> Val {
    if xs.is_none() {
        None
    } else if (pairp(head(xs)) &&
        al_eq(xa_air_v_op_tag(head(xs)), sym("blk-ref")) &&
        (xa_air_v_op_arg1(head(xs)) == hq_nm) &&
        (xa_air_v_op_arg2(head(xs)) == vec![vec![sym("imm-i"), 0]])) {
        true
    } else {
        xa_r8ml_args_has_zero_ref_p(tail(xs), hq_nm)
    }
}

/// Stamp `"ml-done"` on block `idx` so a rewritten loop pair is never matched again.
// local
fn xa_r8ml_mark_done(blocks: Vec<Val>, idx: i64) -> Val {
    let b = al_vec_ref(blocks, idx);
    let nb = xa_air_mk_blk(
        xa_air_blk_id(b),
        xa_air_blk_name(b),
        xa_air_blk_params(b),
        xa_air_blk_insts(b),
        xa_air_blk_term(b),
        cons("ml-done", xa_air_blk_attrs(b))
    );
    vec_set(blocks, idx, nb)
}

/// Fuse adjacent constant-size copy (`mlc*_al -> mlc*_vi -> mlz*_cz`) on the same `dst`: when `mlz*_cz` stores
/// zero to `[dst+z_off, dst+z_end)` with `z_off >= ddst + C`, extend the disjoint guard to `dst_end - ddst` and
/// place the constant zero stores before the final head `[0..15]` `v.load` to hide store-buffer drain latency.
// local
fn xa_r8ml_sched_copy_zero(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    let bidx = xa_air_fn_blkidx(fn_);
    xa_r8ml_scz_scan(fn_, blocks, 0, nb, bidx)
}

/// Scan `blocks[i..nb)` for a `mlc*_al` block guarding a constant copy `mlc*_vi` jumping into `mlz*_cz`.
// local
fn xa_r8ml_scz_scan(fn_: Val, blocks: Vec<Val>, i: i64, nb: i64, bidx: Val) -> Val {
    if (i >= nb) {
        fn_
    } else {
        let al = al_vec_ref(blocks, i);
        let an = xa_air_blk_name(al);
        let tm = xa_air_blk_term(al);
        if (!((an.len() >= 7) &&
            al_truthy(&(string_eq_at(an, 0, "mlc"))) &&
            (!tm.is_none()) &&
            (xa_air_term_op(tm).to_string() == "br"))) {
            xa_r8ml_scz_scan(fn_, blocks, al_wrap((i + 1)), nb, bidx)
        } else {
            let targs = xa_air_term_args(tm);
            let vi_nm = xa_air_v_op_arg1(nth(2, targs));
            let vi_i = bidx.get(vi_nm);
            let vi = (if vi_i.is_none() { None } else { al_vec_ref(blocks, vi_i) });
            let vtm = (if vi.is_none() { None } else { xa_air_blk_term(vi) });
            let cz_nm = if ((!vtm.is_none()) && (xa_air_term_op(vtm).to_string() == "jump")) {
                xa_air_v_op_arg1(head(xa_air_term_args(vtm)))
            } else {
                None
            };
            let cz_i = if ((!cz_nm.is_none()) && (cz_nm.len() >= 7) && al_truthy(&(string_eq_at(cz_nm, 0, "mlz")))) {
                bidx.get(cz_nm)
            } else {
                None
            };
            if (cz_i.is_none() || (!(al_truthy(&(xa_r8ml_scz_ok_p(al, vi, al_vec_ref(blocks, cz_i))))))) {
                xa_r8ml_scz_scan(fn_, blocks, al_wrap((i + 1)), nb, bidx)
            } else {
                xa_r8ml_scz_apply(fn_, blocks, i, vi_i, cz_i)
            }
        }
    }
}

/// Verify `al` is a 5-inst disjoint check, `vi` ends in head `v.load`+`v.store`, and `cz` is pure constant zero stores.
// local
fn xa_r8ml_scz_ok_p(al: Val, vi: Val, cz: Val) -> Val {
    let ais = xa_air_blk_insts(al);
    let vis = xa_air_blk_insts(vi);
    let zis = xa_air_blk_insts(cz);
    (
        (ais.len() == 5) &&
        (
            (vis.len() >= 4) &&
            (
                (zis.len() >= 1) &&
                (
                    (zis.len() <= 12) &&
                    (
                        (xa_air_inst_op(ais[3]).to_string() == "l.add") &&
                        (
                            (xa_air_inst_op(ais[4]).to_string() == "l.ule") &&
                            (
                                ((xa_air_inst_op(al_vec_ref(vis, al_wrap((vis.len() - 2))))).to_string() == "v.load") &&
                                (
                                    ((xa_air_inst_op(al_vec_ref(vis, al_wrap((vis.len() - 1))))).to_string() == "v.store") &&
                                    (
                                        (!xa_air_blk_term(cz).is_none()) &&
                                        (
                                            (xa_air_term_op(xa_air_blk_term(cz)).to_string() == "jump") &&
                                            (!((xa_r8ml_scz_zspan(zis, 0, zis.len(), nth(1, xa_air_inst_args(al_vec_ref(vis, al_wrap((vis.len() - 1))))), 2147483647, -1)).is_none()))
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

/// Return `(min-off . max-end)` of constant zero stores in `zis` targeting `dst`, or nil if invalid.
// local
fn xa_r8ml_scz_zspan(zis: Vec<Val>, i: i64, n: i64, dst: Val, mn: i64, mx: i64) -> Val {
    if (i >= n) {
        if (mx > 0) {
            cons(mn, mx)
        } else {
            None
        }
    } else {
        let ins = al_vec_ref(zis, i);
        let op = xa_air_inst_op(ins).to_string();
        let as_ = xa_air_inst_args(ins);
        if (op == "l.trunc") {
            xa_r8ml_scz_zspan(zis, al_wrap((i + 1)), n, dst, mn, mx)
        } else if ((op == "l.store") && (nth(1, as_) == dst) && al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i"))) {
            let ty = (xa_air_v_op_arg1(nth(0, as_))).to_string();
            let w = (if (ty == "i64") { 8 } else { (if (ty == "i32") { 4 } else { (if (ty == "i16") { 2 } else { (if (ty == "i8") { 1 } else { 0 }) }) }) });
            let o = xa_air_v_op_arg1(nth(2, as_));
            let e = al_wrap((o + w));
            if (w == 0) {
                None
            } else {
                xa_r8ml_scz_zspan(zis, al_wrap((i + 1)), n, dst, (if (o < mn) { o } else { mn }), (if (e > mx) { e } else { mx }))
            }
        } else {
            None
        }
    }
}

/// Extend disjointness span in `al` to cover `z_end` and insert `cz`'s zero stores right before `vi`'s head `v.load`/`v.store`.
// local
fn xa_r8ml_scz_apply(fn_: Val, blocks: Vec<Val>, al_i: i64, vi_i: i64, cz_i: i64) -> Val {
    let al = al_vec_ref(blocks, al_i);
    let vi = al_vec_ref(blocks, vi_i);
    let cz = al_vec_ref(blocks, cz_i);
    let ais = xa_air_blk_insts(al);
    let vis = xa_air_blk_insts(vi);
    let zis = xa_air_blk_insts(cz);
    let nv = vis.len();
    let nz = zis.len();
    let st_h = al_vec_ref(vis, al_wrap((nv - 1)));
    let ld_h = al_vec_ref(vis, al_wrap((nv - 2)));
    let ddst = xa_air_v_op_arg1(nth(2, xa_air_inst_args(st_h)));
    let dsrc = xa_air_v_op_arg1(nth(2, xa_air_inst_args(ld_h)));
    let zsp = xa_r8ml_scz_zspan(zis, 0, nz, nth(1, xa_air_inst_args(st_h)), 2147483647, -1);
    let zmin = head(zsp);
    let zend = tail(zsp);
    let old_span = xa_air_v_op_arg1(nth(1, xa_air_inst_args(ais[4])));
    let c_src = al_wrap(((old_span >> 1) + 1));
    let c_dst = al_wrap((zend - ddst));
    let new_k = al_wrap((al_wrap((al_wrap((ddst - dsrc)) + c_dst)) - 1));
    let new_span = al_wrap((al_wrap((c_dst + c_src)) - 2));
    if (!((zmin >= al_wrap((ddst + c_src))) && (c_dst >= c_src) && (new_span <= 4096))) {
        fn_
    } else {
        let a3 = ais[3];
        let a4 = ais[4];
        let na3 = xa_air_mk_inst(
            xa_air_inst_dsts(a3),
            "l.add",
            vec![nth(0, xa_air_inst_args(a3)), vec![sym("imm-i"), new_k]],
            None,
            None,
            None
        );
        let na4 = xa_air_mk_inst(
            xa_air_inst_dsts(a4),
            "l.ule",
            vec![nth(0, xa_air_inst_args(a4)), vec![sym("imm-i"), new_span]],
            None,
            None,
            None
        );
        let nal = xa_air_mk_blk(
            xa_air_blk_id(al),
            xa_air_blk_name(al),
            xa_air_blk_params(al),
            vec_set(vec_set(ais, 3, na3), 4, na4),
            xa_air_blk_term(al),
            xa_air_blk_attrs(al)
        );
        let nvis = xa_r8ml_scz_merge_vi(vis, 0, al_wrap((nv - 2)), zis, 0, nz, ld_h, st_h, HashMap::new(), xa_air_fn_valtbl(fn_), HashMap::new(), None);
        let __th_1 = xa_air_mk_blk(
            xa_air_blk_id(vi),
            xa_air_blk_name(vi),
            xa_air_blk_params(vi),
            nvis,
            xa_air_blk_term(cz),
            xa_air_blk_attrs(vi)
        );
        let __th_2 = vec_set(vec_set(blocks, al_i, nal), vi_i, __th_1);
        let __th_3 = xa_air_opt_rebuild_fn(fn_, __th_2);
        xa_air_opt_l_fn_core(__th_3)
    }
}

/// Allocate a fresh SSA name `(cat pfx (str tag))` absent from `vt` and `taken`; returns `(list nm next-tag taken1)`.
// local
fn xa_r8_fresh_var(pfx: String, tag: i64, vt: Val, taken: Val) -> Val {
    let cand = concat(pfx, tag.to_string());
    if ((mapp(vt) && vt.contains_key(cand)) || taken.contains_key(cand)) {
        xa_r8_fresh_var(pfx, al_wrap((tag + 1)), vt, taken)
    } else {
        vec![cand, al_wrap((tag + 1)), map_put(taken, cand, true)]
    }
}

/// Pick the smallest `tag >= tag0` whose `mlc<tag>_` and `mlz<tag>_` prefixes are absent from `vt` and `bidx`.
// local
fn xa_r8ml_pick_tag(tag: i64, vt: Val, bidx: Val) -> i64 {
    let s = tag.to_string();
    let pc = concat("mlc", concat(s, "_"));
    let pz = concat("mlz", concat(s, "_"));
    if (((!mapp(vt)) ||
            (al_truthy(&(xa_air_opt_bw_pfx_free_m(vt, pc))) &&
                al_truthy(&(xa_air_opt_bw_pfx_free_m(vt, pz))))) &&
        ((!mapp(bidx)) ||
            (al_truthy(&(xa_air_opt_bw_pfx_free_m(bidx, pc))) &&
                al_truthy(&(xa_air_opt_bw_pfx_free_m(bidx, pz)))))) {
        tag
    } else {
        xa_r8ml_pick_tag(al_wrap((tag + 1)), vt, bidx)
    }
}

/// Splice `vis[0..nv2)`, then freshly-named copy of `zis[0..nz)`, then `ld-h`, `st-h` into one instruction vector.
// local
fn xa_r8ml_scz_merge_vi(vis: Vec<Val>, i: i64, nv2: i64, zis: Vec<Val>, j: i64, nz: i64, ld_h: Val, st_h: Val, rmap: Val, vt: Val, taken: Val, acc: Val) -> Val {
    if (i < nv2) {
        xa_r8ml_scz_merge_vi(vis, al_wrap((i + 1)), nv2, zis, j, nz, ld_h, st_h, rmap, vt, taken, cons(al_vec_ref(vis, i), acc))
    } else if (j < nz) {
        let zi = xa_air_opt_subst_inst(al_vec_ref(zis, j), rmap);
        let ds = xa_air_inst_dsts(zi);
        if (pairp(ds) && tail(ds).is_none()) {
            let old = xa_air_v_dst_name(head(ds));
            let fr = xa_r8_fresh_var(concat("scz_", concat(old, "_")), 0, vt, taken);
            let nw = nth(0, fr);
            let nzi = xa_air_mk_inst(
                vec![vec![nw, xa_air_v_param_type(head(ds))]],
                xa_air_inst_op(zi),
                xa_air_inst_args(zi),
                xa_air_inst_facts(zi),
                xa_air_inst_src(zi),
                xa_air_inst_attrs(zi)
            );
            xa_r8ml_scz_merge_vi(vis, i, nv2, zis, al_wrap((j + 1)), nz, ld_h, st_h, map_put(rmap, old, vec![sym("var"), nw]), vt, nth(2, fr), cons(nzi, acc))
        } else {
            xa_r8ml_scz_merge_vi(vis, i, nv2, zis, al_wrap((j + 1)), nz, ld_h, st_h, rmap, vt, taken, cons(zi, acc))
        }
    } else {
        xa_air_list_to_vec(reverse(cons(st_h, cons(ld_h, acc))))
    }
}

/// Iterate `xa-r8ml-scan-round` up to `rem` times (scheduling copy+zero before `fn-core` merges block names).
// local
fn xa_r8ml_rounds(fn_: Val, tag: i64, rem: i64, chg: Val) -> Val {
    if (rem <= 0) {
        if al_truthy(&(chg)) {
            xa_air_opt_l_fn_core(xa_air_opt_dce_fn(xa_r8ml_sched_copy_zero(fn_)))
        } else {
            fn_
        }
    } else {
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        let sc = xa_r8ml_scan_blks(blocks, 0, nb, HashMap::new(), HashMap::new());
        let tag1 = xa_r8ml_pick_tag(tag, xa_air_fn_valtbl(fn_), xa_air_fn_blkidx(fn_));
        let nf = xa_r8ml_scan_round(fn_, 0, tag1, head(sc), tail(sc));
        if nf.is_none() {
            if al_truthy(&(chg)) {
                xa_air_opt_l_fn_core(xa_air_opt_dce_fn(xa_r8ml_sched_copy_zero(fn_)))
            } else {
                fn_
            }
        } else {
            xa_r8ml_rounds(nf, al_wrap((tag1 + 1)), al_wrap((rem - 1)), true)
        }
    }
}

/// True when no instruction result in `insts[i..n)` is referenced outside `skip` blocks.
// local
fn xa_r8ml_blk_defs_dead_p(insts: Vec<Val>, i: i64, n: i64, blocks: Vec<Val>, nb: i64, skip: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let ds = xa_air_inst_dsts(al_vec_ref(insts, i));
        if (pairp(ds) &&
            al_truthy(&(xa_r8ml_used_outside_p(blocks, 0, nb, skip, xa_air_v_dst_name(head(ds)))))) {
            None
        } else {
            xa_r8ml_blk_defs_dead_p(insts, al_wrap((i + 1)), n, blocks, nb, skip)
        }
    }
}

/// Count existing `mlc`/`mlz`-prefixed blocks in `blocks[i..nb)` so re-entering memloop always allocates fresh block names.
// local
fn xa_r8ml_count_ml_blks(blocks: Vec<Val>, i: i64, nb: i64, acc: i64) -> Val {
    if (i >= nb) {
        acc
    } else {
        let bn = xa_air_blk_name(al_vec_ref(blocks, i));
        xa_r8ml_count_ml_blks(blocks, al_wrap((i + 1)), nb, if (stringp(bn) &&
                (bn.len() >= 3) &&
                (al_truthy(&(string_eq_at(bn, 0, "mlc"))) || al_truthy(&(string_eq_at(bn, 0, "mlz"))))) {
            al_wrap((acc + 1))
        } else {
            acc
        })
    }
}

/// General-purpose AIR-L pass accelerating canonical 8B+1B copy and zero-fill loop pairs via 16B SIMD + overlapping tails.
pub fn xa_air_opt_r8_memloop_fn(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = (if vecp(blocks) { blocks.len() } else { 0 });
    let attrs = xa_air_fn_attrs(fn_);
    if ((nb < 4) ||
        xa_air_fn_blkidx(fn_).is_none() ||
        (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "noguard"))))) ||
        al_truthy(&(xa_air_v_has_attr_p(attrs, "isr"))) ||
        al_truthy(&(xa_air_v_has_attr_p(attrs, "tgt-wasm"))) ||
        al_truthy(&(xa_air_v_has_attr_p(attrs, "no-loop-vec"))) ||
        al_truthy(&(xa_air_v_has_attr_p(attrs, "opt-size"))) ||
        al_truthy(&(xa_air_opt_has_handler_p(blocks, 0, nb))) ||
        (xa_r8ml_count_lh(blocks, 0, nb, 0) < 2)) {
        fn_
    } else {
        xa_r8ml_rounds(fn_, xa_r8ml_count_ml_blks(blocks, 0, nb, 0), 4, None)
    }
}

/// Fold intra-block `(l.load T base (l.add idx K))` and `(l.load T (l.ptr.add base idx) K)` (and matching `l.store`)
/// into single-instruction indexed `l.loadx` / `l.storex` (scale 1, disp K) for clean `ptr` accesses.
// local
fn xa_r8im_insts(insts: Vec<Val>, i: i64, n: i64, add_m: Val, padd_m: Val, valtbl: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        cons((if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { insts }), chg)
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let ds = xa_air_inst_dsts(ins);
        let as_ = xa_air_inst_args(ins);
        let at = xa_air_inst_attrs(ins);
        let d0 = (if (pairp(ds) && tail(ds).is_none()) { xa_air_v_dst_name(head(ds)) } else { None });
        if ((!d0.is_none()) && at.is_none() && (op == "l.add") && pairp(as_) && pairp(tail(as_))) {
            let a0 = nth(0, as_);
            let a1 = nth(1, as_);
            if (al_eq(xa_air_v_op_tag(a0), sym("var")) &&
                al_eq(xa_air_v_op_tag(a1), sym("imm-i")) &&
                (xa_air_v_op_arg1(a1) >= 0) &&
                (xa_air_v_op_arg1(a1) <= 2147483647)) {
                xa_r8im_insts(insts, al_wrap((i + 1)), n, map_put(add_m, d0, cons(a0, xa_air_v_op_arg1(a1))), padd_m, valtbl, cons(ins, acc), chg)
            } else if (al_eq(xa_air_v_op_tag(a1), sym("var")) &&
                al_eq(xa_air_v_op_tag(a0), sym("imm-i")) &&
                (xa_air_v_op_arg1(a0) >= 0) &&
                (xa_air_v_op_arg1(a0) <= 2147483647)) {
                xa_r8im_insts(insts, al_wrap((i + 1)), n, map_put(add_m, d0, cons(a1, xa_air_v_op_arg1(a0))), padd_m, valtbl, cons(ins, acc), chg)
            } else {
                xa_r8im_insts(insts, al_wrap((i + 1)), n, add_m, padd_m, valtbl, cons(ins, acc), chg)
            }
        } else if ((!d0.is_none()) &&
            at.is_none() &&
            (op == "l.ptr.add") &&
            pairp(as_) &&
            pairp(tail(as_)) &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) &&
            (al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) ||
                (al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) &&
                    (xa_air_v_op_arg1(nth(1, as_)) >= 0) &&
                    (xa_air_v_op_arg1(nth(1, as_)) <= 65536)))) {
            xa_r8im_insts(insts, al_wrap((i + 1)), n, add_m, map_put(padd_m, d0, cons(nth(0, as_), nth(1, as_))), valtbl, cons(ins, acc), chg)
        } else if (at.is_none() &&
            (op == "v.load") &&
            (xa_list_len(as_) == 3) &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) &&
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i")) &&
            padd_m.contains_key(xa_air_v_op_arg1(nth(1, as_))) &&
            al_eq(xa_air_v_op_tag(tail(padd_m.get(xa_air_v_op_arg1(nth(1, as_))))), sym("imm-i"))) {
            let pr = padd_m.get(xa_air_v_op_arg1(nth(1, as_)));
            let c = (xa_air_v_op_arg1(tail(pr)) + xa_air_v_op_arg1(nth(2, as_)));
            let rw = if ((c >= 0) && (c <= 2147483647)) {
                xa_air_mk_inst(
                    ds,
                    "v.load",
                    vec![nth(0, as_), head(pr), vec![sym("imm-i"), c]],
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    None
                )
            } else {
                None
            };
            xa_r8im_insts(insts, al_wrap((i + 1)), n, add_m, padd_m, valtbl, cons((if rw.is_none() { ins } else { rw }), acc), (if al_truthy(&(chg)) { chg } else { (!rw.is_none()) }))
        } else if (at.is_none() &&
            (op == "v.store") &&
            (xa_list_len(as_) == 4) &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) &&
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i")) &&
            padd_m.contains_key(xa_air_v_op_arg1(nth(1, as_))) &&
            al_eq(xa_air_v_op_tag(tail(padd_m.get(xa_air_v_op_arg1(nth(1, as_))))), sym("imm-i"))) {
            let pr = padd_m.get(xa_air_v_op_arg1(nth(1, as_)));
            let c = (xa_air_v_op_arg1(tail(pr)) + xa_air_v_op_arg1(nth(2, as_)));
            let rw = if ((c >= 0) && (c <= 2147483647)) {
                xa_air_mk_inst(
                    None,
                    "v.store",
                    vec![nth(0, as_), head(pr), vec![sym("imm-i"), c], nth(3, as_)],
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    None
                )
            } else {
                None
            };
            xa_r8im_insts(insts, al_wrap((i + 1)), n, add_m, padd_m, valtbl, cons((if rw.is_none() { ins } else { rw }), acc), (if al_truthy(&(chg)) { chg } else { (!rw.is_none()) }))
        } else if (at.is_none() &&
            (op == "l.load") &&
            (xa_list_len(as_) == 3) &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) &&
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) &&
            ((xa_air_v_op_type(nth(1, as_), valtbl)).to_string() == "ptr")) {
            let bp = nth(1, as_);
            let of = nth(2, as_);
            let rw = (if (al_eq(xa_air_v_op_tag(of), sym("var")) && add_m.contains_key(xa_air_v_op_arg1(of))) { {
                let pr = add_m.get(xa_air_v_op_arg1(of));
                xa_air_mk_inst(
                    ds,
                    "l.loadx",
                    vec![nth(0, as_), bp, head(pr), vec![sym("imm-i"), 1], vec![sym("imm-i"), tail(pr)]],
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    None
                )
            } } else { (if (al_eq(xa_air_v_op_tag(of), sym("imm-i")) &&
                (xa_air_v_op_arg1(of) >= 0) &&
                (xa_air_v_op_arg1(of) <= 2147483647) &&
                padd_m.contains_key(xa_air_v_op_arg1(bp)) &&
                al_eq(xa_air_v_op_tag(tail(padd_m.get(xa_air_v_op_arg1(bp)))), sym("var"))) { {
                let pr = padd_m.get(xa_air_v_op_arg1(bp));
                xa_air_mk_inst(
                    ds,
                    "l.loadx",
                    vec![nth(0, as_), head(pr), tail(pr), vec![sym("imm-i"), 1], of],
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    None
                )
            } } else { None }) });
            xa_r8im_insts(insts, al_wrap((i + 1)), n, add_m, padd_m, valtbl, cons((if rw.is_none() { ins } else { rw }), acc), (if al_truthy(&(chg)) { chg } else { (!rw.is_none()) }))
        } else if (at.is_none() &&
            (op == "l.store") &&
            (xa_list_len(as_) == 4) &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) &&
            (!((xa_air_v_op_arg1(nth(0, as_))).to_string() == "i16")) &&
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) &&
            ((xa_air_v_op_type(nth(1, as_), valtbl)).to_string() == "ptr")) {
            let bp = nth(1, as_);
            let of = nth(2, as_);
            let val = nth(3, as_);
            let rw = (if (al_eq(xa_air_v_op_tag(of), sym("var")) && add_m.contains_key(xa_air_v_op_arg1(of))) { {
                let pr = add_m.get(xa_air_v_op_arg1(of));
                xa_air_mk_inst(
                    None,
                    "l.storex",
                    vec![nth(0, as_), bp, head(pr), vec![sym("imm-i"), 1], vec![sym("imm-i"), tail(pr)], val],
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    None
                )
            } } else { (if (al_eq(xa_air_v_op_tag(of), sym("imm-i")) &&
                (xa_air_v_op_arg1(of) >= 0) &&
                (xa_air_v_op_arg1(of) <= 2147483647) &&
                padd_m.contains_key(xa_air_v_op_arg1(bp)) &&
                al_eq(xa_air_v_op_tag(tail(padd_m.get(xa_air_v_op_arg1(bp)))), sym("var"))) { {
                let pr = padd_m.get(xa_air_v_op_arg1(bp));
                xa_air_mk_inst(
                    None,
                    "l.storex",
                    vec![nth(0, as_), head(pr), tail(pr), vec![sym("imm-i"), 1], of, val],
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    None
                )
            } } else { None }) });
            xa_r8im_insts(insts, al_wrap((i + 1)), n, add_m, padd_m, valtbl, cons((if rw.is_none() { ins } else { rw }), acc), (if al_truthy(&(chg)) { chg } else { (!rw.is_none()) }))
        } else {
            xa_r8im_insts(insts, al_wrap((i + 1)), n, add_m, padd_m, valtbl, cons(ins, acc), chg)
        }
    }
}

/// Fold intra-block `l.load`/`l.store` with `(l.add idx K)` or `(l.ptr.add base idx)` across all blocks of `fn`.
// local
fn xa_r8im_blks(blocks: Vec<Val>, b: i64, nb: i64, valtbl: Val, acc: Val, chg: Val) -> Val {
    if (b >= nb) {
        cons((if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { blocks }), chg)
    } else {
        let blk = al_vec_ref(blocks, b);
        let iv = xa_air_blk_insts(blk);
        let r = xa_r8im_insts(iv, 0, iv.len(), HashMap::new(), HashMap::new(), valtbl, None, None);
        let nblk = if al_truthy(&(tail(r))) {
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                head(r),
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            )
        } else {
            blk
        };
        xa_r8im_blks(blocks, al_wrap((b + 1)), nb, valtbl, cons(nblk, acc), (if al_truthy(&(chg)) { chg } else { tail(r) }))
    }
}

/// General-purpose pass folding intra-block `ptr` base+index+disp `l.load`/`l.store` into `l.loadx`/`l.storex`.
pub fn xa_air_opt_r8_fold_idx_mem_fn(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = (if vecp(blocks) { blocks.len() } else { 0 });
    let attrs = xa_air_fn_attrs(fn_);
    if ((nb == 0) ||
        (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "noguard"))))) ||
        al_truthy(&(xa_air_v_has_attr_p(attrs, "tgt-wasm")))) {
        fn_
    } else {
        let r = xa_r8im_blks(blocks, 0, nb, xa_air_fn_valtbl(fn_), None, None);
        if al_truthy(&(tail(r))) {
            xa_air_opt_dce_fn(xa_air_opt_rebuild_fn(fn_, head(r)))
        } else {
            fn_
        }
    }
}

/// True when terminator arg list `xs` contains a `blk-ref` (or `sw-arm` target) targeting `tgt-nm`.
// local
fn xa_r8cp_args_target_p(xs: Val, tgt_nm: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        let a = head(xs);
        let tg = (if pairp(a) { xa_air_v_op_tag(a) } else { None });
        if (al_eq(tg, sym("blk-ref")) && (xa_air_v_op_arg1(a) == tgt_nm)) {
            true
        } else if al_eq(tg, sym("sw-arm")) {
            xa_r8cp_args_target_p(cons(nth(2, a), tail(xs)), tgt_nm)
        } else {
            xa_r8cp_args_target_p(tail(xs), tgt_nm)
        }
    }
}

/// True when any block in `blks[i..nb)` has a terminator branching back to entry block `entry-nm`.
// local
fn xa_r8cp_entry_has_pred_p(blks: Vec<Val>, i: i64, nb: i64, entry_nm: Val) -> Val {
    if (i >= nb) {
        None
    } else {
        let tm = xa_air_blk_term(al_vec_ref(blks, i));
        if ((!tm.is_none()) && al_truthy(&(xa_r8cp_args_target_p(xa_air_term_args(tm), entry_nm)))) {
            true
        } else {
            xa_r8cp_entry_has_pred_p(blks, al_wrap((i + 1)), nb, entry_nm)
        }
    }
}

/// True when `fn` is an eligible non-recursive loopy `noguard no-tc` leaf for constant-argument specialization.
// local
fn xa_r8cp_callee_ok_p(fn_: Val) -> Val {
    let at = xa_air_fn_attrs(fn_);
    let nm = xa_air_fn_name(fn_).to_string();
    let blks = xa_air_fn_blocks(fn_);
    let nb = (if vecp(blks) { blks.len() } else { 0 });
    if (nb >= 4) {
        if (nb <= 80) {
            if (xa_r8ml_count_lh(blks, 0, nb, 0) > 0) {
                if (!(al_truthy(&(xa_r8cp_entry_has_pred_p(blks, 0, nb, xa_air_blk_name(blks[0])))))) {
                    if (!(al_truthy(&(xa_be_x64_fn_has_vol_p(blks, 0, nb))))) {
                        if al_truthy(&(xa_air_v_has_attr_p(at, "noguard"))) {
                            if al_truthy(&(xa_air_v_has_attr_p(at, "no-tc"))) {
                                (
                                    (!(al_truthy(&(xa_air_v_has_attr_p(at, "isr"))))) &&
                                    (
                                        (!(al_truthy(&(xa_air_v_has_attr_p(at, "entry"))))) &&
                                        (
                                            (!(al_truthy(&(xa_air_v_has_attr_p(at, "ffi-export"))))) &&
                                            (
                                                (!(al_truthy(&(xa_air_v_has_attr_p(at, "opt-size"))))) &&
                                                (
                                                    (!((nm.len() >= 3) && al_truthy(&(string_eq_at(nm, 0, "rt_"))))) &&
                                                    (!(al_truthy(&(xa_air_opt_has_handler_p(blks, 0, nb)))))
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
}

/// Build a map of parameter name -> param index for `i64` parameters of `fn`.
// local
fn xa_r8cp_param_idx(ps: Val, k: i64, m: Val) -> Val {
    if ps.is_none() {
        m
    } else {
        let p = head(ps);
        xa_r8cp_param_idx(tail(ps), al_wrap((k + 1)), if (xa_air_v_param_type(p).to_string() == "i64") {
            map_put(m, xa_air_v_param_name(p), k)
        } else {
            m
        })
    }
}

/// True when `i64` param `pnm` is directly used by any comparison (`l.eq`..`l.uge`) or `l.add`/`l.sub` in `fn`.
// local
fn xa_r8cp_used_in_cmp_insts(insts: Vec<Val>, i: i64, n: i64, pnm: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        if ((al_truthy(&(xa_air_opt_l_cmp_op_p(op))) || (op == "l.add") || (op == "l.sub")) &&
            al_truthy(&(xa_r8ml_ops_use_p(xa_air_inst_args(ins), pnm)))) {
            true
        } else {
            xa_r8cp_used_in_cmp_insts(insts, al_wrap((i + 1)), n, pnm)
        }
    }
}

/// Block walk for `xa-r8cp-used-in-cmp-insts`.
// local
fn xa_r8cp_used_in_cmp_blks(blocks: Vec<Val>, b: i64, nb: i64, pnm: Val) -> Val {
    if (b >= nb) {
        None
    } else if al_truthy(&({
        let iv = xa_air_blk_insts(al_vec_ref(blocks, b));
        xa_r8cp_used_in_cmp_insts(iv, 0, iv.len(), pnm)
    })) {
        true
    } else {
        xa_r8cp_used_in_cmp_blks(blocks, al_wrap((b + 1)), nb, pnm)
    }
}

/// Collect `((param-idx . const-val) ...)` for constant `imm-i` args in `args` matching interesting `i64` params of `callee`.
// local
fn xa_r8cp_match_args(args: Val, ps: Val, k: i64, cblks: Val, cnb: Val, acc: Val) -> Val {
    if (args.is_none() || ps.is_none()) {
        reverse(acc)
    } else {
        let a = head(args);
        let p = head(ps);
        let hit = if (xa_air_v_param_type(p).to_string() == "i64") {
            if al_eq(xa_air_v_op_tag(a), sym("imm-i")) {
                if numberp(xa_air_v_op_arg1(a)) {
                    if (!f64p(xa_air_v_op_arg1(a))) {
                        xa_r8cp_used_in_cmp_blks(cblks, 0, cnb, xa_air_v_param_name(p))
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
        xa_r8cp_match_args(tail(args), tail(ps), al_wrap((k + 1)), cblks, cnb, (if al_truthy(&(hit)) { cons(cons(k, xa_air_v_op_arg1(a)), acc) } else { acc }))
    }
}

/// Build a unique string key `"callee|k1=v1|..."` for deduplicating specialized clones.
// local
fn xa_r8cp_key(cnm: Val, pairs: Val, acc: Val) -> Val {
    if pairs.is_none() {
        concat(cnm, acc)
    } else {
        xa_r8cp_key(cnm, tail(pairs), concat(acc, concat("|", concat(head(head(pairs)).to_string(), concat("=", tail(head(pairs)).to_string())))))
    }
}

/// Build substitution map `{param-name -> (imm-i val)}` from `pairs` and `fn`'s entry block params.
// local
fn xa_r8cp_subst_map(ps: Val, k: i64, pairs: Val, m: Val) -> Val {
    if (ps.is_none() || pairs.is_none()) {
        m
    } else if (k == head(head(pairs))) {
        xa_r8cp_subst_map(tail(ps), al_wrap((k + 1)), tail(pairs), map_put(m, xa_air_v_param_name(head(ps)), vec![sym("imm-i"), tail(head(pairs))]))
    } else {
        xa_r8cp_subst_map(tail(ps), al_wrap((k + 1)), pairs, m)
    }
}

/// Substitute constant parameters across all instructions and terminators of `blocks[b..nb)`.
// local
fn xa_r8cp_subst_blks(blocks: Vec<Val>, b: i64, nb: i64, sm: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let blk = al_vec_ref(blocks, b);
        let iv = xa_air_blk_insts(blk);
        let niv = xa_r8cp_subst_insts(iv, 0, iv.len(), sm, None);
        let tm = xa_air_blk_term(blk);
        let ntm = (if tm.is_none() { None } else { xa_air_opt_subst_term(tm, sm) });
        xa_r8cp_subst_blks(blocks, al_wrap((b + 1)), nb, sm, cons(
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                niv,
                ntm,
                xa_air_blk_attrs(blk)
            ),
            acc
        ))
    }
}

/// Substitute constant parameters across `insts[i..n)`.
// local
fn xa_r8cp_subst_insts(insts: Vec<Val>, i: i64, n: i64, sm: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_r8cp_subst_insts(insts, al_wrap((i + 1)), n, sm, cons(xa_air_opt_subst_inst(al_vec_ref(insts, i), sm), acc))
    }
}

/// Specialize `callee` (pre-memloop IR) into fresh clone `clone-nm` with `pairs` substituted and run `xa-air-opt-l-fn-pre`.
// local
fn xa_r8cp_make_clone(callee: Val, clone_nm: Val, pairs: Val) -> Val {
    let blks = xa_air_fn_blocks(callee);
    let nb = blks.len();
    let sm = xa_r8cp_subst_map(xa_air_blk_params(blks[0]), 0, pairs, HashMap::new());
    let nblks = xa_r8cp_subst_blks(blks, 0, nb, sm, None);
    let f0 = xa_air_mk_fn(
        clone_nm,
        xa_air_fn_params(callee),
        xa_air_fn_rets(callee),
        xa_air_fn_effects(callee),
        xa_air_fn_caps(callee),
        nblks,
        None,
        None,
        None,
        xa_air_fn_attrs(callee)
    );
    xa_air_opt_l_fn_pre(xa_air_opt_rebuild_fn(f0, nblks))
}

/// Pick a fresh `xfn_<cnm>__cp<cid>` clone name that does not collide with any existing function or label in `all-names`.
// local
fn xa_r8cp_fresh_name(cnm: Val, cid: i64, all_names: Val) -> Val {
    let cand = concat("xfn_", concat(cnm, concat("__cp", cid.to_string())));
    if ((!all_names.contains_key(cand)) &&
        (!(all_names.contains_key((&cand[4..cand.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))) {
        cons(cand, al_wrap((cid + 1)))
    } else {
        xa_r8cp_fresh_name(cnm, al_wrap((cid + 1)), all_names)
    }
}

/// Rewrite eligible constant-arg `call.rt` sites in `insts[i..n)` of caller `caller-nm`, adding clones to state `st = (vec clones-rev key-map cid)`.
// local
fn xa_r8cp_rw_insts(insts: Vec<Val>, i: i64, n: i64, caller_nm: Val, fn_map: Val, all_names: Val, st: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![(if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { insts }), st, chg]
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let as_ = xa_air_inst_args(ins);
        let cid = al_at(st, 2);
        let cnm = if ((op == "call.rt") && pairp(as_) && al_eq(xa_air_v_op_tag(head(as_)), sym("imm-sym"))) {
            xa_air_v_op_arg1(head(as_)).to_string()
        } else {
            None
        };
        let callee = if ((!cnm.is_none()) && (!(cnm == caller_nm)) && (cid < 8) && fn_map.contains_key(cnm)) {
            fn_map.get(cnm)
        } else {
            None
        };
        let pairs = if callee.is_none() {
            None
        } else {
            {
                let cblks = xa_air_fn_blocks(callee);
                xa_r8cp_match_args(tail(as_), xa_air_fn_params(callee), 0, cblks, cblks.len(), None)
            }
        };
        if pairs.is_none() {
            xa_r8cp_rw_insts(insts, al_wrap((i + 1)), n, caller_nm, fn_map, all_names, st, cons(ins, acc), chg)
        } else {
            let key = xa_r8cp_key(cnm, pairs, "");
            let km = al_at(st, 1);
            let existing = (if km.contains_key(key) { km.get(key) } else { None });
            let fr = if (!existing.is_none()) {
                cons(existing, cid)
            } else {
                xa_r8cp_fresh_name(cnm, cid, all_names)
            };
            let cl_nm = head(fr);
            let st1 = if (!existing.is_none()) {
                st
            } else {
                {
                    let cl_fn = xa_r8cp_make_clone(callee, cl_nm, pairs);
                    vec![cons(cl_fn, al_at(st, 0)), map_put(km, key, cl_nm), tail(fr)]
                }
            };
            let nins = xa_air_mk_inst(
                xa_air_inst_dsts(ins),
                "call.rt",
                cons(vec![sym("imm-sym"), cl_nm], tail(as_)),
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            );
            xa_r8cp_rw_insts(insts, al_wrap((i + 1)), n, caller_nm, fn_map, all_names, st1, cons(nins, acc), true)
        }
    }
}

/// Rewrite eligible constant-arg `call.rt` sites across all blocks of caller `fn`.
// local
fn xa_r8cp_rw_blks(blocks: Vec<Val>, b: i64, nb: i64, caller_nm: Val, fn_map: Val, all_names: Val, st: Val, acc: Val, chg: Val) -> Val {
    if (b >= nb) {
        vec![(if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { blocks }), st, chg]
    } else {
        let blk = al_vec_ref(blocks, b);
        let iv = xa_air_blk_insts(blk);
        let r = xa_r8cp_rw_insts(iv, 0, iv.len(), caller_nm, fn_map, all_names, st, None, None);
        let nblk = if al_truthy(&(nth(2, r))) {
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                nth(0, r),
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            )
        } else {
            blk
        };
        xa_r8cp_rw_blks(blocks, al_wrap((b + 1)), nb, caller_nm, fn_map, all_names, nth(1, r), cons(nblk, acc), (if al_truthy(&(chg)) { chg } else { nth(2, r) }))
    }
}

/// Index eligible `noguard no-tc` callees (`name -> fn`) without allocating `all-names` when no callee qualifies.
// local
fn xa_r8cp_index_callees(fns: Val, m: Val) -> Val {
    if fns.is_none() {
        m
    } else {
        let f = head(fns);
        xa_r8cp_index_callees(tail(fns), if al_truthy(&(xa_r8cp_callee_ok_p(f))) {
            map_put(m, xa_air_fn_name(f).to_string(), f)
        } else {
            m
        })
    }
}

/// Collect all function names in `fns` into set `m` (only invoked when at least one callee qualifies for cloning).
// local
fn xa_r8cp_all_names(fns: Val, m: Val) -> Val {
    if fns.is_none() {
        m
    } else {
        xa_r8cp_all_names(tail(fns), map_put(m, xa_air_fn_name(head(fns)).to_string(), true))
    }
}

/// Pre-index eligible `noguard no-tc` callees before per-function pre-loop so unoptimized `fns0` is not retained.
pub fn xa_air_opt_r8_constprop_index(orig_fns: Val) -> Val {
    let fn_map = xa_r8cp_index_callees(orig_fns, HashMap::new());
    if (fn_map.len() == 0) {
        None
    } else {
        cons(fn_map, xa_r8cp_all_names(orig_fns, HashMap::new()))
    }
}

/// Walk all module functions rewriting constant-arg `call.rt` sites to specialized clones (emitting clones first for IPRA).
// local
fn xa_r8cp_walk_fns(fns: Val, fn_map: Val, all_names: Val, st: Val, acc: Val) -> Val {
    if fns.is_none() {
        xa_append_fast(reverse(al_at(st, 0)), reverse(acc))
    } else {
        let fn_ = head(fns);
        let blks = xa_air_fn_blocks(fn_);
        let nb = (if vecp(blks) { blks.len() } else { 0 });
        let at = xa_air_fn_attrs(fn_);
        if ((nb == 0) || (!(al_truthy(&(xa_air_v_has_attr_p(at, "no-tc")))))) {
            xa_r8cp_walk_fns(tail(fns), fn_map, all_names, st, cons(fn_, acc))
        } else {
            let r = xa_r8cp_rw_blks(blks, 0, nb, xa_air_fn_name(fn_).to_string(), fn_map, all_names, st, None, None);
            let nfn = (if al_truthy(&(nth(2, r))) { xa_air_opt_rebuild_fn(fn_, nth(0, r)) } else { fn_ });
            xa_r8cp_walk_fns(tail(fns), fn_map, all_names, nth(1, r), cons(nfn, acc))
        }
    }
}

/// Module-level intra-module constant-argument cloning pass for `noguard no-tc` leaves (matching `-fipa-cp-clone`).
/// Takes pre-indexed `(cons fn-map all-names)` (or nil) from `xa-air-opt-r8-constprop-index` to avoid retaining `orig-fns`.
pub fn xa_air_opt_r8_constprop_mod(fns: Val, cp_idx: Val) -> Val {
    if cp_idx.is_none() {
        fns
    } else {
        xa_r8cp_walk_fns(fns, head(cp_idx), tail(cp_idx), vec![None, HashMap::new(), 0], None)
    }
}

/// Collect all block indices `b` where variable `vn` is referenced in `blocks[i..nb)` (stopping once `> 2`).
// local
fn xa_r8se_use_blks(blocks: Vec<Val>, i: i64, nb: i64, vn: Val, acc: Val) -> Val {
    if (i >= nb) {
        acc
    } else if (xa_list_len(acc) > 2) {
        acc
    } else {
        let blk = al_vec_ref(blocks, i);
        let iv = xa_air_blk_insts(blk);
        let tm = xa_air_blk_term(blk);
        let hit = al_or(
            xa_r8ml_insts_use_p(iv, 0, iv.len(), vn),
            || (if (!tm.is_none()) { xa_r8ml_ops_use_p(xa_air_term_args(tm), vn) } else { None })
        );
        xa_r8se_use_blks(blocks, al_wrap((i + 1)), nb, vn, (if al_truthy(&(hit)) { cons(i, acc) } else { acc }))
    }
}

/// Count total instruction+terminator occurrences of `vn` in `wl` (including `blk-ref` and `sw-arm` args).
// local
fn xa_r8se_cnt_ops(wl: Val, vn: Val, c: i64) -> Val {
    if wl.is_none() {
        c
    } else {
        let a = head(wl);
        let r = tail(wl);
        let tg = (if pairp(a) { xa_air_v_op_tag(a) } else { None });
        if (al_eq(tg, sym("var")) && (xa_air_v_op_arg1(a) == vn)) {
            xa_r8se_cnt_ops(r, vn, al_wrap((c + 1)))
        } else if al_eq(tg, sym("blk-ref")) {
            xa_r8se_cnt_ops(xa_append_fast(xa_air_v_op_arg2(a), r), vn, c)
        } else if al_eq(tg, sym("sw-arm")) {
            xa_r8se_cnt_ops(cons(nth(2, a), r), vn, c)
        } else {
            xa_r8se_cnt_ops(r, vn, c)
        }
    }
}

/// Count uses of `vn` across `blocks[i..nb)`.
// local
fn xa_r8se_uses(blocks: Vec<Val>, i: i64, nb: i64, vn: Val, c: i64) -> Val {
    if ((i >= nb) || (c > 2)) {
        c
    } else {
        let blk = al_vec_ref(blocks, i);
        let iv = xa_air_blk_insts(blk);
        let tm = xa_air_blk_term(blk);
        let c1 = xa_r8se_uses_insts(iv, 0, iv.len(), vn, c);
        let c2 = (if tm.is_none() { c1 } else { xa_r8se_cnt_ops(xa_air_term_args(tm), vn, c1) });
        xa_r8se_uses(blocks, al_wrap((i + 1)), nb, vn, c2)
    }
}

/// Count uses of `vn` in `insts[i..n)`.
// local
fn xa_r8se_uses_insts(insts: Vec<Val>, i: i64, n: i64, vn: Val, c: i64) -> Val {
    if (i >= n) {
        c
    } else {
        xa_r8se_uses_insts(insts, al_wrap((i + 1)), n, vn, xa_r8se_cnt_ops(xa_air_inst_args(al_vec_ref(insts, i)), vn, c))
    }
}

/// Prepend freshly-renamed copies of `(i-shr i-and)` into exclusive single-pred child `ub`, rewrite uses, and mark `cold`.
/// Returns `(list blocks1 next-tag taken1)` with SSA names proven absent from `vt` and `taken`.
// local
fn xa_r8se_splice_into(blocks: Vec<Val>, ub: i64, i_shr: Val, i_and: Val, shr_nm: Val, and_nm: Val, tag: i64, vt: Val, taken: Val) -> Val {
    let blk = al_vec_ref(blocks, ub);
    let iv = xa_air_blk_insts(blk);
    let tm = xa_air_blk_term(blk);
    let fs = xa_r8_fresh_var(concat(shr_nm, "_sk"), tag, vt, taken);
    let ns = nth(0, fs);
    let fa = xa_r8_fresh_var(concat(and_nm, "_sk"), tag, vt, nth(2, fs));
    let na = nth(0, fa);
    let nt = (if (nth(1, fs) > nth(1, fa)) { nth(1, fs) } else { nth(1, fa) });
    let i1 = xa_air_mk_inst(vec![vec![ns, "i64"]], "l.shr", xa_air_inst_args(i_shr), None, None, None);
    let i2 = xa_air_mk_inst(
        vec![vec![na, "i64"]],
        "l.and",
        vec![vec![sym("var"), ns], nth(1, xa_air_inst_args(i_and))],
        None,
        None,
        None
    );
    let sm = map_put(HashMap::new(), and_nm, vec![sym("var"), na]);
    let niv = xa_r8se_rw_insts(iv, 0, iv.len(), sm, vec![i2, i1]);
    let ntm = (if tm.is_none() { None } else { xa_air_opt_subst_term(tm, sm) });
    let at = xa_air_blk_attrs(blk);
    let nat = (if al_truthy(&(xa_air_v_has_attr_p(at, "cold"))) { at } else { cons("cold", at) });
    vec![
        vec_set(
            blocks,
            ub,
            xa_air_mk_blk(xa_air_blk_id(blk), xa_air_blk_name(blk), xa_air_blk_params(blk), niv, ntm, nat)
        ),
        nt,
        nth(2, fa)
    ]
}

/// Substitute `sm` across `insts[i..n)` onto reversed prefix `acc`.
// local
fn xa_r8se_rw_insts(insts: Vec<Val>, i: i64, n: i64, sm: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_r8se_rw_insts(insts, al_wrap((i + 1)), n, sm, cons(xa_air_opt_subst_inst(al_vec_ref(insts, i), sm), acc))
    }
}

/// True when every block in `ubs` is a non-entry single-pred non-loop block distinct from `src-b`.
// local
fn xa_r8se_ubs_ok_p(ubs: Val, src_b: i64, blocks: Vec<Val>, pc_m: Val) -> Val {
    if ubs.is_none() {
        true
    } else if ((head(ubs) <= 0) ||
        (head(ubs) == src_b) ||
        al_truthy(&({
            let b = al_vec_ref(blocks, head(ubs));
            al_or(xa_r8ml_lh_p(b), || (!(xa_r8ml_pc(pc_m, xa_air_blk_name(b)) == 1)))
        }))) {
        None
    } else {
        xa_r8se_ubs_ok_p(tail(ubs), src_b, blocks, pc_m)
    }
}

/// Scan block `b` for a leading `(l.shr x K); (l.and shr M)` pair unused in `b` and used only in 1..2 single-pred
/// non-loop descendant blocks; sink it into those blocks so the hot non-matching branch skips the extract.
// local
fn xa_r8se_scan(fn_: Val, blocks: Vec<Val>, b: i64, nb: i64, pc_m: Val, tag: i64) -> Val {
    if (b >= nb) {
        fn_
    } else {
        let blk = al_vec_ref(blocks, b);
        let iv = xa_air_blk_insts(blk);
        let ni = iv.len();
        if ((ni < 3) || al_truthy(&(xa_r8ml_lh_p(blk)))) {
            xa_r8se_scan(fn_, blocks, al_wrap((b + 1)), nb, pc_m, tag)
        } else {
            let i0 = iv[0];
            let i1 = iv[1];
            let d0 = xa_air_inst_dsts(i0);
            let d1 = xa_air_inst_dsts(i1);
            let a0 = xa_air_inst_args(i0);
            let a1 = xa_air_inst_args(i1);
            let ok0 = (
                (xa_air_inst_op(i0).to_string() == "l.shr") &&
                (
                    (xa_air_inst_op(i1).to_string() == "l.and") &&
                    (
                        xa_air_inst_attrs(i0).is_none() &&
                        (
                            xa_air_inst_attrs(i1).is_none() &&
                            (
                                pairp(d0) &&
                                (
                                    tail(d0).is_none() &&
                                    (
                                        pairp(d1) &&
                                        (
                                            tail(d1).is_none() &&
                                            (
                                                (xa_air_v_param_type(head(d0)).to_string() == "i64") &&
                                                (
                                                    (xa_air_v_param_type(head(d1)).to_string() == "i64") &&
                                                    (
                                                        al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-i")) &&
                                                        (
                                                            al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) &&
                                                            (
                                                                (xa_air_v_op_arg1(nth(0, a1)) == xa_air_v_dst_name(head(d0))) &&
                                                                al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i"))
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
                    )
                )
            );
            if (!al_truthy(&(ok0))) {
                xa_r8se_scan(fn_, blocks, al_wrap((b + 1)), nb, pc_m, tag)
            } else {
                let sn = xa_air_v_dst_name(head(d0));
                let an = xa_air_v_dst_name(head(d1));
                let ubs = if (xa_r8se_uses(blocks, 0, nb, sn, 0) == 1) {
                    xa_r8se_use_blks(blocks, 0, nb, an, None)
                } else {
                    None
                };
                if (ubs.is_none() ||
                    (xa_list_len(ubs) > 2) ||
                    (!(al_truthy(&(xa_r8se_ubs_ok_p(ubs, b, blocks, pc_m)))))) {
                    xa_r8se_scan(fn_, blocks, al_wrap((b + 1)), nb, pc_m, tag)
                } else {
                    let niv = xa_r8se_rw_insts(iv, 2, ni, HashMap::new(), None);
                    let b0 = vec_set(
                        blocks,
                        b,
                        xa_air_mk_blk(
                            xa_air_blk_id(blk),
                            xa_air_blk_name(blk),
                            xa_air_blk_params(blk),
                            niv,
                            xa_air_blk_term(blk),
                            xa_air_blk_attrs(blk)
                        )
                    );
                    let sr = xa_r8se_splice_all(ubs, b0, i0, i1, sn, an, tag, xa_air_fn_valtbl(fn_), HashMap::new());
                    let nfn = xa_air_opt_rebuild_fn(fn_, nth(0, sr));
                    xa_r8se_scan(nfn, xa_air_fn_blocks(nfn), al_wrap((b + 1)), nb, pc_m, nth(1, sr))
                }
            }
        }
    }
}

/// Splice `(i0, i1)` into each target block in `ubs`; returns `(list blocks1 next-tag taken1)`.
// local
fn xa_r8se_splice_all(ubs: Val, blocks: Vec<Val>, i0: Val, i1: Val, sn: Val, an: Val, tag: i64, vt: Val, taken: Val) -> Val {
    if ubs.is_none() {
        vec![blocks, tag, taken]
    } else {
        let r = xa_r8se_splice_into(blocks, head(ubs), i0, i1, sn, an, tag, vt, taken);
        xa_r8se_splice_all(tail(ubs), nth(0, r), i0, i1, sn, an, nth(1, r), vt, nth(2, r))
    }
}

/// General-purpose pass sinking unused leading bitfield extracts out of branch headers into exclusive cold children.
pub fn xa_air_opt_r8_sink_extract_fn(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = (if vecp(blocks) { blocks.len() } else { 0 });
    let at = xa_air_fn_attrs(fn_);
    if ((nb < 4) ||
        (!(al_truthy(&(xa_air_v_has_attr_p(at, "noguard"))))) ||
        al_truthy(&(xa_air_v_has_attr_p(at, "opt-size"))) ||
        al_truthy(&(xa_air_v_has_attr_p(at, "isr"))) ||
        al_truthy(&(xa_air_opt_has_handler_p(blocks, 0, nb)))) {
        fn_
    } else {
        let pc_m = tail(xa_r8ml_scan_blks(blocks, 0, nb, HashMap::new(), HashMap::new()));
        xa_r8se_scan(fn_, blocks, 0, nb, pc_m, 0)
    }
}

/// True when `blk` is an empty zero-param non-header block whose terminator is `(ret (i K))`, returning `K` or nil.
// local
fn xa_r8cr_ret_const(blk: Val) -> Val {
    let iv = xa_air_blk_insts(blk);
    let tm = xa_air_blk_term(blk);
    let at = xa_air_blk_attrs(blk);
    if (xa_air_blk_params(blk).is_none() &&
        ((if vecp(iv) { iv.len() } else { 0 }) == 0) &&
        (!(al_truthy(&(xa_air_v_has_attr_p(at, "loop-header"))))) &&
        (!(al_truthy(&(xa_air_v_has_attr_p(at, "handler"))))) &&
        (!tm.is_none()) &&
        (xa_air_term_op(tm).to_string() == "ret") &&
        al_truthy(&({
            let as_ = xa_air_term_args(tm);
            (
                pairp(as_) &&
                (tail(as_).is_none() && (pairp(head(as_)) && al_eq(xa_air_v_op_tag(head(as_)), sym("imm-i"))))
            )
        }))) {
        xa_air_v_op_arg1(head(xa_air_term_args(tm)))
    } else {
        None
    }
}

/// Scan `blocks[i..n)` collecting `{const-val -> canonical-bname}`, `{old-bname -> canonical-bname}`,
/// whether any loop header exists, and whether any positive/other return exists.
// local
fn xa_r8cr_scan(blocks: Val, i: i64, n: i64, canon_m: Val, redir_m: Val, has_lh: Val, has_other: Val) -> Val {
    if (i >= n) {
        vec![canon_m, redir_m, has_lh, has_other]
    } else {
        let blk = al_vec_ref(blocks, i);
        let at = xa_air_blk_attrs(blk);
        let lh1 = (if al_truthy(&(has_lh)) { has_lh } else { xa_air_v_has_attr_p(at, "loop-header") });
        let k = (if (i == 0) { None } else { xa_r8cr_ret_const(blk) });
        if k.is_none() {
            let tm = xa_air_blk_term(blk);
            let oth1 = if al_truthy(&(has_other)) {
                has_other
            } else {
                ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "ret"))
            };
            xa_r8cr_scan(blocks, al_wrap((i + 1)), n, canon_m, redir_m, lh1, oth1)
        } else {
            let bn = xa_air_blk_name(blk);
            let oth1 = (if al_truthy(&(has_other)) { has_other } else { (k > 0) });
            if canon_m.contains_key(k) {
                xa_r8cr_scan(blocks, al_wrap((i + 1)), n, canon_m, map_put(redir_m, bn, canon_m.get(k)), lh1, oth1)
            } else {
                xa_r8cr_scan(blocks, al_wrap((i + 1)), n, map_put(canon_m, k, bn), redir_m, lh1, oth1)
            }
        }
    }
}

/// Rewrite `blk-ref` targets (including inside `sw-arm`) in terminator arg list `args` using `redir-m`.
// local
fn xa_r8cr_rw_args(args: Val, redir_m: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        let a = head(args);
        let tg = (if pairp(a) { xa_air_v_op_tag(a) } else { None });
        xa_r8cr_rw_args(tail(args), redir_m, cons(
            (if (al_eq(tg, sym("blk-ref")) && redir_m.contains_key(xa_air_v_op_arg1(a))) { vec![sym("blk-ref"), redir_m.get(xa_air_v_op_arg1(a)), xa_air_v_op_arg2(a)] } else { (if (al_eq(tg, sym("sw-arm")) &&
                pairp(nth(2, a)) &&
                al_eq(xa_air_v_op_tag(nth(2, a)), sym("blk-ref")) &&
                redir_m.contains_key(xa_air_v_op_arg1(nth(2, a)))) { vec![
                sym("sw-arm"),
                nth(1, a),
                vec![sym("blk-ref"), redir_m.get(xa_air_v_op_arg1(nth(2, a))), xa_air_v_op_arg2(nth(2, a))]
            ] } else { a }) }),
            acc
        ))
    }
}

/// Rewrite terminator `tm` targets via `redir-m`, and mark canonical `<= 0` return blocks `cold` in `cold-m`.
// local
fn xa_r8cr_rewrite(blocks: Val, i: i64, n: i64, oid: i64, redir_m: Val, cold_m: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let blk = al_vec_ref(blocks, i);
        let bn = xa_air_blk_name(blk);
        if redir_m.contains_key(bn) {
            xa_r8cr_rewrite(blocks, al_wrap((i + 1)), n, oid, redir_m, cold_m, acc)
        } else {
            let tm = xa_air_blk_term(blk);
            let ntm = if tm.is_none() {
                tm
            } else {
                xa_air_mk_term(
                    xa_air_term_op(tm),
                    xa_r8cr_rw_args(xa_air_term_args(tm), redir_m, None),
                    xa_air_term_src(tm),
                    xa_air_term_attrs(tm)
                )
            };
            let at = xa_air_blk_attrs(blk);
            let nat = if (cold_m.contains_key(bn) && (!(al_truthy(&(xa_air_v_has_attr_p(at, "cold")))))) {
                cons("cold", at)
            } else {
                at
            };
            let nb = xa_air_mk_blk(oid, bn, xa_air_blk_params(blk), xa_air_blk_insts(blk), ntm, nat);
            xa_r8cr_rewrite(blocks, al_wrap((i + 1)), n, al_wrap((oid + 1)), redir_m, cold_m, cons(nb, acc))
        }
    }
}

/// Build `{bname -> t}` of canonical `k <= 0` constant-return blocks to mark cold when `has-other` is true.
// local
fn xa_r8cr_cold_set(ks: Val, canon_m: Val, has_other: Val, m: Val) -> Val {
    if ks.is_none() {
        m
    } else {
        let k = head(ks);
        xa_r8cr_cold_set(tail(ks), canon_m, has_other, (if (al_truthy(&(has_other)) && (k <= 0)) { map_put(m, canon_m.get(k), true) } else { m }))
    }
}

/// General-purpose AIR-L pass merging duplicate empty `(ret (i K))` exit blocks and sinking `K <= 0` error returns
/// out of loop bodies into the cold tail of loopy `noguard` functions (eliminates inline error epilogues & trampolines).
pub fn xa_air_opt_r8_cold_ret_fn(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = (if vecp(blocks) { blocks.len() } else { 0 });
    let at = xa_air_fn_attrs(fn_);
    if ((nb < 6) ||
        (!(al_truthy(&(xa_air_v_has_attr_p(at, "noguard"))))) ||
        al_truthy(&(xa_air_v_has_attr_p(at, "isr"))) ||
        al_truthy(&(xa_air_opt_has_handler_p(blocks, 0, nb)))) {
        fn_
    } else {
        let sc = xa_r8cr_scan(blocks, 0, nb, HashMap::new(), HashMap::new(), None, None);
        let canon_m = nth(0, sc);
        let redir_m = nth(1, sc);
        let has_lh = nth(2, sc);
        let has_other = nth(3, sc);
        if ((!al_truthy(&(has_lh))) || (redir_m.len() < 2)) {
            fn_
        } else {
            let cold_m = xa_r8cr_cold_set(map_keys(canon_m), canon_m, has_other, HashMap::new());
            let nblks = xa_r8cr_rewrite(blocks, 0, nb, 0, redir_m, cold_m, None);
            xa_air_opt_rebuild_fn(fn_, nblks)
        }
    }
}

/// True when `args-t` and `args-f` are equal except at one slot where `args-f` has `v-op` and `args-t` has `(var v1)`.
// local
fn xa_r8ic_args_match(at: Val, af: Val, v_op: Val, v1: Val, hits: Val) -> Val {
    if (at.is_none() && af.is_none()) {
        (hits == 1)
    } else if (at.is_none() || af.is_none()) {
        None
    } else if (head(at) == head(af)) {
        xa_r8ic_args_match(tail(at), tail(af), v_op, v1, hits)
    } else if ((head(af) == v_op) &&
        pairp(head(at)) &&
        al_eq(xa_air_v_op_tag(head(at)), sym("var")) &&
        (xa_air_v_op_arg1(head(at)) == v1)) {
        xa_r8ic_args_match(tail(at), tail(af), v_op, v1, al_wrap((hits + 1)))
    } else {
        None
    }
}

/// Inspect single-pred empty-param block `inc-blk` for `(= (v1 i64) (l.add v (imm-i 1))); (jump (blk-ref jnm args-t))`.
// local
fn xa_r8ic_match_arm(inc_blk: Val, jref: Val) -> Val {
    let iv = xa_air_blk_insts(inc_blk);
    let tm = xa_air_blk_term(inc_blk);
    let at = xa_air_blk_attrs(inc_blk);
    if (!(xa_air_blk_params(inc_blk).is_none() &&
        (iv.len() == 1) &&
        (!(al_truthy(&(xa_air_v_has_attr_p(at, "loop-header"))))) &&
        (!(al_truthy(&(xa_air_v_has_attr_p(at, "handler"))))) &&
        (!tm.is_none()) &&
        (xa_air_term_op(tm).to_string() == "jump") &&
        al_truthy(&({
            let tas = xa_air_term_args(tm);
            (
                pairp(tas) &&
                (
                    tail(tas).is_none() &&
                    (
                        al_eq(xa_air_v_op_tag(head(tas)), sym("blk-ref")) &&
                        (xa_air_v_op_arg1(head(tas)) == xa_air_v_op_arg1(jref))
                    )
                )
            )
        })))) {
        None
    } else {
        let ins = iv[0];
        let op = xa_air_inst_op(ins).to_string();
        let ds = xa_air_inst_dsts(ins);
        let as_ = xa_air_inst_args(ins);
        let args_t = xa_air_v_op_arg2(head(xa_air_term_args(tm)));
        let args_f = xa_air_v_op_arg2(jref);
        if ((op == "l.add") &&
            pairp(ds) &&
            tail(ds).is_none() &&
            (xa_air_v_param_type(head(ds)).to_string() == "i64") &&
            pairp(as_) &&
            pairp(tail(as_)) &&
            tail(tail(as_)).is_none() &&
            pairp(nth(1, as_)) &&
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) &&
            (xa_air_v_op_arg1(nth(1, as_)) == 1) &&
            al_truthy(&(xa_r8ic_args_match(args_t, args_f, nth(0, as_), xa_air_v_param_name(head(ds)), 0)))) {
            vec![xa_air_v_param_name(head(ds)), nth(0, as_), args_t]
        } else {
            None
        }
    }
}

/// Scan blocks rewriting `(br cmp (blk-ref B_inc nil) (blk-ref B_join args-f))` into branchless `l.zext` + `l.add`.
// local
fn xa_r8ic_scan(blocks: Val, i: i64, n: i64, bidx: Val, pc_m: Val, vt: Val, drop_m: Val, tag: i64, taken: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        if al_truthy(&(chg)) {
            cons(xa_r8ic_prune(reverse(acc), drop_m, 0, None), true)
        } else {
            cons(blocks, None)
        }
    } else {
        let blk = al_vec_ref(blocks, i);
        let bn = xa_air_blk_name(blk);
        let tm = xa_air_blk_term(blk);
        if (drop_m.contains_key(bn) || tm.is_none() || (!(xa_air_term_op(tm).to_string() == "br"))) {
            xa_r8ic_scan(blocks, al_wrap((i + 1)), n, bidx, pc_m, vt, drop_m, tag, taken, cons(blk, acc), chg)
        } else {
            let tas = xa_air_term_args(tm);
            let c_op = nth(0, tas);
            let tref = nth(1, tas);
            let fref = nth(2, tas);
            let tnm = xa_air_v_op_arg1(tref);
            let tid = if (xa_air_v_op_arg2(tref).is_none() &&
                    pc_m.contains_key(tnm) &&
                    (pc_m.get(tnm) == 1) &&
                    (!(tnm == bn)) &&
                    bidx.contains_key(tnm)) {
                bidx.get(tnm)
            } else {
                -1
            };
            let m = (if (tid > 0) { xa_r8ic_match_arm(al_vec_ref(blocks, tid), fref) } else { None });
            if m.is_none() {
                xa_r8ic_scan(blocks, al_wrap((i + 1)), n, bidx, pc_m, vt, drop_m, tag, taken, cons(blk, acc), chg)
            } else {
                let v1 = nth(0, m);
                let v_op = nth(1, m);
                let args_t = nth(2, m);
                let fr = xa_r8_fresh_var("_r8ic_", tag, vt, taken);
                let vz = nth(0, fr);
                let i_z = xa_air_mk_inst(
                    vec![vec![vz, "i64"]],
                    "l.zext",
                    vec![vec![sym("imm-type"), "i64"], c_op],
                    None,
                    None,
                    None
                );
                let i_a = xa_air_mk_inst(vec![vec![v1, "i64"]], "l.add", vec![v_op, vec![sym("var"), vz]], None, None, None);
                let iv = xa_air_blk_insts(blk);
                let niv = xa_air_opt_licm_vec_append(iv, 0, iv.len(), vec![i_z, i_a], None);
                let ntm = xa_air_mk_term(
                    "jump",
                    vec![vec![sym("blk-ref"), xa_air_v_op_arg1(fref), args_t]],
                    xa_air_term_src(tm),
                    xa_air_term_attrs(tm)
                );
                let nblk = xa_air_mk_blk(xa_air_blk_id(blk), bn, xa_air_blk_params(blk), niv, ntm, xa_air_blk_attrs(blk));
                xa_r8ic_scan(blocks, al_wrap((i + 1)), n, bidx, pc_m, vt, map_put(drop_m, tnm, true), nth(1, fr), nth(2, fr), cons(nblk, acc), true)
            }
        }
    }
}

/// Drop eliminated `B_inc` blocks in `drop-m` and renumber block IDs sequentially.
// local
fn xa_r8ic_prune(xs: Val, drop_m: Val, oid: i64, acc: Val) -> Val {
    if xs.is_none() {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let b = head(xs);
        if drop_m.contains_key(xa_air_blk_name(b)) {
            xa_r8ic_prune(tail(xs), drop_m, oid, acc)
        } else {
            xa_r8ic_prune(tail(xs), drop_m, al_wrap((oid + 1)), cons(
                xa_air_mk_blk(
                    oid,
                    xa_air_blk_name(b),
                    xa_air_blk_params(b),
                    xa_air_blk_insts(b),
                    xa_air_blk_term(b),
                    xa_air_blk_attrs(b)
                ),
                acc
            ))
        }
    }
}

/// General-purpose if-conversion of single-instruction conditional `+1` increments (`if (c) x += 1`) into `l.zext + l.add`.
pub fn xa_air_opt_r8_ifconv_inc_fn(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = (if vecp(blocks) { blocks.len() } else { 0 });
    let bidx = xa_air_fn_blkidx(fn_);
    let at = xa_air_fn_attrs(fn_);
    if ((nb < 3) ||
        bidx.is_none() ||
        (!(al_truthy(&(xa_air_v_has_attr_p(at, "noguard"))))) ||
        al_truthy(&(xa_air_v_has_attr_p(at, "isr"))) ||
        al_truthy(&(xa_air_opt_has_handler_p(blocks, 0, nb)))) {
        fn_
    } else {
        let pc_m = tail(xa_r8ml_scan_blks(blocks, 0, nb, HashMap::new(), HashMap::new()));
        let r = xa_r8ic_scan(blocks, 0, nb, bidx, pc_m, xa_air_fn_valtbl(fn_), HashMap::new(), 0, HashMap::new(), None, None);
        if al_truthy(&(tail(r))) {
            xa_air_opt_rebuild_fn(fn_, head(r))
        } else {
            fn_
        }
    }
}

/// Lexicographical `<` on two ASCII identifier strings for canonicalizing commutative sum atoms.
// local
fn xa_air_rt_s_str_lt_loop(a: Val, b: Val, i: i64, na: i64, nb: i64) -> Val {
    if (i >= na) {
        (na < nb)
    } else if (i >= nb) {
        None
    } else if (!(al_at(a, i) == al_at(b, i))) {
        (al_at(a, i) < al_at(b, i))
    } else {
        xa_air_rt_s_str_lt_loop(a, b, al_wrap((i + 1)), na, nb)
    }
}

/// Canonical synthetic DBM atom name `"xa-s-sum|a|b"` (with `a <= b`) representing wrapping 64-bit `(+ a b)`.
pub fn xa_air_rt_s_sum_atom(a: Val, b: Val) -> Val {
    if al_truthy(&(xa_air_rt_s_str_lt_loop(a, b, 0, a.len(), b.len()))) {
        concat("xa-s-sum|", concat(a, concat("|", b)))
    } else {
        concat("xa-s-sum|", concat(b, concat("|", a)))
    }
}

/// True when DBM atom `s` is a synthetic sum atom `"xa-s-sum|a|b"`.
pub fn xa_air_rt_s_sum_atom_p(s: Val) -> Val {
    (
        (s.len() > 10) &&
        ((&s[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-s-sum|")
    )
}

/// Extracts `(a . b)` from synthetic sum atom `"xa-s-sum|a|b"`, or nil if malformed (or containing an extra `'|'`).
pub fn xa_air_rt_s_sum_parts(s: Val) -> Val {
    if (!al_truthy(&(xa_air_rt_s_sum_atom_p(s)))) {
        None
    } else {
        let bar = xa_air_rt_s_find_bar(s, 9, s.len());
        if ((bar < 0) || (xa_air_rt_s_find_bar(s, al_wrap((bar + 1)), s.len()) >= 0)) {
            None
        } else {
            cons(
                (&s[9..bar] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                (&s[al_wrap((bar + 1))..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            )
        }
    }
}

/// Finds the first `'|'` (ASCII 124) in `s[i..n)`, or -1.
// local
fn xa_air_rt_s_find_bar(s: Val, i: i64, n: i64) -> Val {
    if (i >= n) {
        -1
    } else if (al_at(s, i) == 124) {
        i
    } else {
        xa_air_rt_s_find_bar(s, al_wrap((i + 1)), n)
    }
}

/// True when identifier string `s` contains no `'|'` delimiter (safe for `"xa-s-sum|a|b"` encoding).
// local
fn xa_air_rt_s_no_bar_p(s: Val) -> Val {
    (xa_air_rt_s_find_bar(s, 0, s.len()) < 0)
}

/// Collects every `"xa-s-sum|a|b"` atom in `atoms` where either `a == nm` or `b == nm`.
pub fn xa_air_rt_s_sum_atoms_for(atoms: Val, nm: Val, acc: Val) -> Val {
    if atoms.is_none() {
        acc
    } else {
        let a = head(atoms);
        let ps = xa_air_rt_s_sum_parts(a);
        let hit = ((!ps.is_none()) && ((head(ps) == nm) || (tail(ps) == nm)));
        xa_air_rt_s_sum_atoms_for(tail(atoms), nm, (if al_truthy(&(hit)) { cons(a, acc) } else { acc }))
    }
}

/// Returns true when `(a + b)` is provably nonnegative and free of signed 64-bit overflow under `fs`.
/// Holds either via constant upper bounds `ha + hb <= INT64_MAX`, or via the exact signed nonneg sum theorem:
/// if `0 <= a`, `0 <= b`, and `0 <= (a +_64 b)`, then `a + b <= 2^64 - 2` cannot lie in `[2^63, 2^64 - 2]`, so `a + b <= INT64_MAX`.
pub fn xa_air_rt_s_sum_noovf_p(fs: Val, a: Val, b: Val) -> Val {
    if (!(al_truthy(&(xa_air_rt_s_no_bar_p(a))) && al_truthy(&(xa_air_rt_s_no_bar_p(b))))) {
        None
    } else {
        let z = xa_air_rt_s_zero();
        let la = xa_air_rt_s_bound(fs, z, a);
        let lb = xa_air_rt_s_bound(fs, z, b);
        if (!((!la.is_none()) && (la <= 0) && (!lb.is_none()) && (lb <= 0))) {
            None
        } else {
            let ls = xa_air_rt_s_bound(fs, z, xa_air_rt_s_sum_atom(a, b));
            if ((!ls.is_none()) && (ls <= 0)) {
                true
            } else {
                let ha = xa_air_rt_s_bound(fs, a, z);
                let hb = xa_air_rt_s_bound(fs, b, z);
                ((!ha.is_none()) && ((!hb.is_none()) && ((ha + hb) <= 9223372036854775807)))
            }
        }
    }
}

/// Propagates lower-bound facts `other + lo_v <= sum` for every overflow-free `"xa-s-sum|a|b"` mentioning `v`.
pub fn xa_air_rt_s_prop_sum_lb(atoms: Val, v: Val, fs: Val) -> Val {
    if atoms.is_none() {
        fs
    } else {
        let sa = head(atoms);
        let ps = xa_air_rt_s_sum_parts(sa);
        let fs1 = if ((!ps.is_none()) && al_truthy(&(xa_air_rt_s_sum_noovf_p(fs, head(ps), tail(ps))))) {
            {
                let z = xa_air_rt_s_zero();
                let other = (if (head(ps) == v) { tail(ps) } else { head(ps) });
                let lv = xa_air_rt_s_bound(fs, z, v);
                if ((!lv.is_none()) && (lv <= 0) && al_truthy(&(xa_air_rt_s_small_p(lv)))) {
                    xa_air_rt_s_fact_add(fs, other, sa, lv)
                } else {
                    fs
                }
            }
        } else {
            fs
        };
        xa_air_rt_s_prop_sum_lb(tail(atoms), v, fs1)
    }
}

/// When checking slice access at `idx = (+ a k)` (nonneg), checks whether some `"xa-s-sum|a|b"` in `fs` has
/// `k - b <= -w` and `xa-s-sum|a|b <= n` (with overflow-free `a + b`), proving `0 <= a + k <= n - w`.
pub fn xa_air_rt_s_sum_inbounds_p(idx: Val, n: Val, w: Val, env: Val, fs: Val) -> Val {
    if (!(al_truthy(&(xa_air_rt_s_form_p(idx, 3))) &&
        al_eq(head(idx), sym("+")) &&
        symbolp(nth(1, idx)) &&
        symbolp(nth(2, idx)))) {
        None
    } else {
        let a = symbol_to_string(nth(1, idx));
        let b = symbol_to_string(nth(2, idx));
        let z = xa_air_rt_s_zero();
        if (!(al_eq(xa_sb_get_val(a, env), sym("i64")) &&
            al_eq(xa_sb_get_val(b, env), sym("i64")) &&
            al_truthy(&(xa_air_rt_s_prove(fs, z, a, 0))) &&
            al_truthy(&(xa_air_rt_s_prove(fs, z, b, 0))))) {
            None
        } else {
            xa_air_rt_s_sum_inb_scan(xa_air_rt_s_atoms(fs, None), a, b, n, w, fs)
        }
    }
}

/// Scans DBM atoms for a sum atom sharing one operand with `a + b` whose other operand dominates by at least `w`.
// local
fn xa_air_rt_s_sum_inb_scan(atoms: Val, a: Val, b: Val, n: Val, w: Val, fs: Val) -> Val {
    if atoms.is_none() {
        None
    } else {
        let sa = head(atoms);
        let ps = xa_air_rt_s_sum_parts(sa);
        if ((!ps.is_none()) &&
            al_truthy(&(xa_air_rt_s_sum_noovf_p(fs, head(ps), tail(ps)))) &&
            al_truthy(&(xa_air_rt_s_prove(fs, sa, n, 0))) &&
            (((head(ps) == a) && al_truthy(&(xa_air_rt_s_prove(fs, b, tail(ps), (0 - w))))) ||
                ((tail(ps) == a) && al_truthy(&(xa_air_rt_s_prove(fs, b, head(ps), (0 - w))))) ||
                ((head(ps) == b) && al_truthy(&(xa_air_rt_s_prove(fs, a, tail(ps), (0 - w))))) ||
                ((tail(ps) == b) && al_truthy(&(xa_air_rt_s_prove(fs, a, head(ps), (0 - w))))))) {
            true
        } else {
            xa_air_rt_s_sum_inb_scan(tail(atoms), a, b, n, w, fs)
        }
    }
}

/// Matches `(+ s1 s2)` where both operands are pipe-free i64 locals in `env`, returning `(sum-atom . 0)` or nil.
pub fn xa_air_rt_s_lin_sum_atom(x: Val, env: Val) -> Val {
    if (al_truthy(&(xa_air_rt_s_form_p(x, 3))) &&
        al_eq(head(x), sym("+")) &&
        symbolp(nth(1, x)) &&
        symbolp(nth(2, x))) {
        let a = symbol_to_string(nth(1, x));
        let b = symbol_to_string(nth(2, x));
        let ea = xa_sb_get(a, env);
        let eb = xa_sb_get(b, env);
        if ((!ea.is_none()) &&
            al_eq(tail(ea), sym("i64")) &&
            (!eb.is_none()) &&
            al_eq(tail(eb), sym("i64")) &&
            al_truthy(&(xa_air_rt_s_no_bar_p(a))) &&
            al_truthy(&(xa_air_rt_s_no_bar_p(b))) &&
            al_truthy(&(xa_air_rt_s_rel_p(a, env))) &&
            al_truthy(&(xa_air_rt_s_rel_p(b, env)))) {
            cons(xa_air_rt_s_sum_atom(a, b), 0)
        } else {
            None
        }
    } else {
        None
    }
}

/// Propagates sum lower-bound relations for one operand atom `v` (either a local or a `"xa-s-sum|a|b"` atom).
// local
fn xa_air_rt_s_post_cmp_one(l: Val, fs: Val) -> Val {
    if l.is_none() {
        fs
    } else {
        let a = head(l);
        let ps = xa_air_rt_s_sum_parts(a);
        if (!ps.is_none()) {
            xa_air_rt_s_prop_sum_lb(vec![a], tail(ps), xa_air_rt_s_prop_sum_lb(vec![a], head(ps), fs))
        } else if (!(a == xa_air_rt_s_zero())) {
            let sas = xa_air_rt_s_sum_atoms_for(xa_air_rt_s_atoms(fs, None), a, None);
            if sas.is_none() {
                fs
            } else {
                xa_air_rt_s_prop_sum_lb(sas, a, fs)
            }
        } else {
            fs
        }
    }
}

/// Propagates overflow-free sum lower-bound facts after comparison facts on `(la, lb)` are recorded in `fs`.
pub fn xa_air_rt_s_post_cmp_sums(la: Val, lb: Val, fs: Val) -> Val {
    xa_air_rt_s_post_cmp_one(lb, xa_air_rt_s_post_cmp_one(la, fs))
}

/// Eliminates every `"xa-s-sum|..."` atom mentioning `x` from `fs` before `x` is overwritten or shifted.
pub fn xa_air_rt_s_elim_sums(fs: Val, x: Val) -> Val {
    let sas = xa_air_rt_s_sum_atoms_for(xa_air_rt_s_atoms(fs, None), x, None);
    if sas.is_none() {
        fs
    } else {
        xa_air_rt_s_elim_ones(fs, sas)
    }
}

/// True when synthetic sum atom `a` mentions local name `x` as either addend.
pub fn xa_air_rt_s_sum_has_p(a: Val, x: Val) -> Val {
    let ps = xa_air_rt_s_sum_parts(a);
    ((!ps.is_none()) && ((head(ps) == x) || (tail(ps) == x)))
}

/// True when `e` is `(+ sym K)` or `(+ K sym)` with small integer literal `K` and `(str sym) == nm`, returning `K` or nil.
// local
fn xa_air_rt_s_match_sym_add(e: Val, nm: Val) -> Val {
    if (al_truthy(&(xa_air_rt_s_form_p(e, 3))) && al_eq(head(e), sym("+"))) {
        if (symbolp(nth(1, e)) &&
            ((nth(1, e)).to_string() == nm) &&
            numberp(nth(2, e)) &&
            (!(f64p(nth(2, e)))) &&
            al_truthy(&(xa_air_rt_s_small_p(nth(2, e))))) {
            nth(2, e)
        } else if (symbolp(nth(2, e)) &&
            ((nth(2, e)).to_string() == nm) &&
            numberp(nth(1, e)) &&
            (!(f64p(nth(1, e)))) &&
            al_truthy(&(xa_air_rt_s_small_p(nth(1, e))))) {
            nth(1, e)
        } else {
            None
        }
    } else {
        None
    }
}

/// True when any `let` binding in `bs` shadows one of the tracked local names `a`, `b`, `c`, `sn`, or `bnd`.
// local
fn xa_air_rt_s_sum3_binds_any(bs: Val, a: Val, b: Val, c: Val, sn: Val, bnd: Val) -> Val {
    if bs.is_none() {
        None
    } else if (pairp(head(bs)) &&
        symbolp(head(head(bs))) &&
        al_truthy(&({
            let nm = head(head(bs)).to_string();
            ((nm == a) || ((nm == b) || ((nm == c) || ((nm == bnd) || ((!sn.is_none()) && (nm == sn))))))
        }))) {
        true
    } else {
        xa_air_rt_s_sum3_binds_any(tail(bs), a, b, c, sn, bnd)
    }
}

/// True when `cond` proves `(< c E)` (either directly `(< c E)` or `(and (< c E) ...)`), returning atom name of `E` or nil.
// local
fn xa_air_rt_s_sum3_lt_bound(cond_e: Val, c: Val) -> Val {
    if (al_truthy(&(xa_air_rt_s_form_p(cond_e, 3))) &&
        al_eq(head(cond_e), sym("<")) &&
        symbolp(nth(1, cond_e)) &&
        ((nth(1, cond_e)).to_string() == c) &&
        symbolp(nth(2, cond_e))) {
        (nth(2, cond_e)).to_string()
    } else if (pairp(cond_e) && al_eq(head(cond_e), sym("and")) && pairp(tail(cond_e))) {
        xa_air_rt_s_sum3_lt_bound(nth(1, cond_e), c)
    } else {
        None
    }
}

/// Extract `(c . bnd)` from `(< c bnd)` or `(and (< c bnd) ...)`, or nil.
// local
fn xa_air_rt_s_sum3_lt_pair(cond_e: Val) -> Val {
    if (al_truthy(&(xa_air_rt_s_form_p(cond_e, 3))) &&
        al_eq(head(cond_e), sym("<")) &&
        symbolp(nth(1, cond_e)) &&
        symbolp(nth(2, cond_e))) {
        cons((nth(1, cond_e)).to_string(), (nth(2, cond_e)).to_string())
    } else if (pairp(cond_e) && al_eq(head(cond_e), sym("and")) && pairp(tail(cond_e))) {
        xa_air_rt_s_sum3_lt_pair(nth(1, cond_e))
    } else {
        None
    }
}

/// True when inner `while` body is strictly a single `(set! c (+ c 1))` statement (cannot overshoot `bnd`).
// local
fn xa_air_rt_s_sum3_inner_ok(xs: Val, c: Val) -> Val {
    if pairp(xs) {
        if tail(xs).is_none() {
            if al_truthy(&(xa_air_rt_s_form_p(head(xs), 3))) {
                (
                    al_eq(head(head(xs)), sym("set!")) &&
                    (
                        symbolp(nth(1, head(xs))) &&
                        (((nth(1, head(xs))).to_string() == c) && (xa_air_rt_s_match_sym_add(nth(2, head(xs)), c) == 1))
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
}

/// Abstract-step `(a + b) - c` invariant state `st = (delta . (sn . cstep))` across statement list `xs`.
// local
fn xa_air_rt_s_sum3_stmts(xs: Val, a: Val, b: Val, c: Val, bnd: Val, st: Val) -> Val {
    if (xs.is_none() || al_eq(st, sym("exit")) || al_eq(st, sym("bad"))) {
        st
    } else {
        xa_air_rt_s_sum3_stmts(tail(xs), a, b, c, bnd, xa_air_rt_s_sum3_stmt(head(xs), a, b, c, bnd, st))
    }
}

/// Handle `(set! v e)` for `xa-air-rt-s-sum3-stmt` (tracks exact mod-2^64 `(a + b) - c` offset and non-wrap `cstep`).
// local
fn xa_air_rt_s_sum3_set(v: Val, e: Val, a: Val, b: Val, c: Val, st: Val) -> Val {
    let vn = v.to_string();
    let d = head(st);
    let sn = head(tail(st));
    let cs = tail(tail(st));
    if (vn == c) {
        let k = xa_air_rt_s_match_sym_add(e, c);
        if (!((k == 1) && (cs == 0))) {
            sym("bad")
        } else if (numberp(d) && (!sn.is_none()) && (d == 0)) {
            cons(sym("snap"), cons(sn, 1))
        } else if numberp(d) {
            cons((d - 1), cons(None, 1))
        } else {
            sym("bad")
        }
    } else if (vn == b) {
        if ((e == 0) && numberp(d)) {
            cons(sym("b0"), cons(sn, cs))
        } else if (numberp(d) &&
            al_truthy(&({
                let k = xa_air_rt_s_match_sym_add(e, b);
                ((!k.is_none()) && (k >= 0))
            }))) {
            cons((d + xa_air_rt_s_match_sym_add(e, b)), cons(sn, cs))
        } else if (al_eq(d, sym("snap")) &&
            (!sn.is_none()) &&
            al_truthy(&(xa_air_rt_s_form_p(e, 3))) &&
            al_eq(head(e), sym("+")) &&
            symbolp(nth(1, e)) &&
            ((nth(1, e)).to_string() == b) &&
            al_truthy(&(xa_air_rt_s_form_p(nth(2, e), 3))) &&
            al_eq(head(nth(2, e)), sym("-")) &&
            symbolp(nth(1, nth(2, e))) &&
            ((nth(1, nth(2, e))).to_string() == c) &&
            symbolp(nth(2, nth(2, e))) &&
            ((nth(2, nth(2, e))).to_string() == sn)) {
            cons(0, cons(None, cs))
        } else {
            sym("bad")
        }
    } else if (vn == a) {
        let k = xa_air_rt_s_match_sym_add(e, c);
        if (al_eq(d, sym("b0")) && (!k.is_none()) && (k >= 0)) {
            cons(k, cons(None, cs))
        } else {
            sym("bad")
        }
    } else if ((!sn.is_none()) && (vn == sn)) {
        if numberp(d) {
            cons(d, cons(None, cs))
        } else {
            sym("bad")
        }
    } else {
        st
    }
}

/// Abstract-step `(a + b) - c` across one Typed Alien-S statement.
// local
fn xa_air_rt_s_sum3_stmt(s: Val, a: Val, b: Val, c: Val, bnd: Val, st: Val) -> Val {
    if (!(pairp(s) && al_truthy(&(xa_air_proper_list_p(s))))) {
        sym("bad")
    } else {
        let op = head(s);
        let n = xa_list_len(s);
        let d = head(st);
        let sn = head(tail(st));
        let cs = tail(tail(st));
        if al_eq(op, sym("return")) {
            sym("exit")
        } else if al_eq(op, sym("break")) {
            if (d == 0) {
                sym("exit")
            } else {
                sym("bad")
            }
        } else if al_eq(op, sym("progn")) {
            xa_air_rt_s_sum3_stmts(tail(s), a, b, c, bnd, st)
        } else if (al_eq(op, sym("if")) && ((n == 3) || (n == 4))) {
            let rt = xa_air_rt_s_sum3_stmts(vec![nth(2, s)], a, b, c, bnd, st);
            let re = (if (n == 4) { xa_air_rt_s_sum3_stmts(vec![nth(3, s)], a, b, c, bnd, st) } else { st });
            if al_eq(rt, sym("bad")) {
                sym("bad")
            } else if al_eq(re, sym("bad")) {
                sym("bad")
            } else if al_eq(rt, sym("exit")) {
                re
            } else if al_eq(re, sym("exit")) {
                rt
            } else if (pairp(rt) && pairp(re) && (head(rt) == head(re)) && (head(tail(rt)) == head(tail(re)))) {
                cons(
                    head(rt),
                    cons(
                        head(tail(rt)),
                        (if (tail(tail(rt)) > tail(tail(re))) { tail(tail(rt)) } else { tail(tail(re)) })
                    )
                )
            } else {
                sym("bad")
            }
        } else if ((al_eq(op, sym("let")) || al_eq(op, sym("let*"))) &&
            (n >= 3) &&
            al_truthy(&(xa_air_proper_list_p(nth(1, s))))) {
            let bs = nth(1, s);
            if al_truthy(&(xa_air_rt_s_sum3_binds_any(bs, a, b, c, sn, bnd))) {
                sym("bad")
            } else if ((xa_list_len(bs) == 1) &&
                al_truthy(&(xa_air_rt_s_form_p(head(bs), 3))) &&
                symbolp(head(head(bs))) &&
                symbolp(nth(2, head(bs))) &&
                ((nth(2, head(bs))).to_string() == c) &&
                (d == 0)) {
                let r = xa_air_rt_s_sum3_stmts(tail(tail(s)), a, b, c, bnd, cons(0, cons(head(head(bs)).to_string(), cs)));
                if (pairp(r) && numberp(head(r))) {
                    cons(head(r), cons(None, tail(tail(r))))
                } else if al_eq(r, sym("exit")) {
                    sym("exit")
                } else {
                    sym("bad")
                }
            } else {
                xa_air_rt_s_sum3_stmts(tail(tail(s)), a, b, c, bnd, st)
            }
        } else if (al_eq(op, sym("while")) && (n >= 3)) {
            if ((!sn.is_none()) &&
                ((d == 0) || al_eq(d, sym("snap"))) &&
                (xa_air_rt_s_sum3_lt_bound(nth(1, s), c) == bnd) &&
                al_truthy(&(xa_air_rt_s_sum3_inner_ok(tail(tail(s)), c)))) {
                cons(sym("snap"), cons(sn, 1))
            } else {
                sym("bad")
            }
        } else if (al_eq(op, sym("set!")) && (n == 3) && symbolp(nth(1, s))) {
            xa_air_rt_s_sum3_set(nth(1, s), nth(2, s), a, b, c, st)
        } else if al_truthy(&(xa_air_rt_in_list_p(
            op,
            vec![sym("put!"), sym("put-u16!"), sym("put-u32!"), sym("put-u64!"), sym("field-put!")]
        ))) {
            st
        } else {
            sym("bad")
        }
    }
}

/// Collect candidate `(a b c)` triples from `assigned` where entry facts prove `0 <= a`, `a == c`, and `b == 0`.
// local
fn xa_air_rt_s_sum3_cands_c(cs: Val, a: Val, b: Val, fs: Val, acc: Val) -> Val {
    if cs.is_none() {
        acc
    } else {
        let c = head(cs);
        xa_air_rt_s_sum3_cands_c(tail(cs), a, b, fs, if ((!(c == a)) &&
                (!(c == b)) &&
                al_truthy(&(xa_air_rt_s_prove(fs, a, c, 0))) &&
                al_truthy(&(xa_air_rt_s_prove(fs, c, a, 0)))) {
            cons(vec![a, b, c], acc)
        } else {
            acc
        })
    }
}

/// Inner loop over `b` (`b == 0`) for `xa-air-rt-s-sum3-cands`.
// local
fn xa_air_rt_s_sum3_cands_b(bs: Val, a: Val, assigned: Val, fs: Val, acc: Val) -> Val {
    if bs.is_none() {
        acc
    } else {
        let b = head(bs);
        let z = xa_air_rt_s_zero();
        xa_air_rt_s_sum3_cands_b(tail(bs), a, assigned, fs, if ((!(b == a)) &&
                al_truthy(&(xa_air_rt_s_prove(fs, z, b, 0))) &&
                al_truthy(&(xa_air_rt_s_prove(fs, b, z, 0)))) {
            xa_air_rt_s_sum3_cands_c(assigned, a, b, fs, acc)
        } else {
            acc
        })
    }
}

/// Outer loop over `a` (`0 <= a`) collecting `(a b c)` triples for exact sum-invariant verification.
// local
fn xa_air_rt_s_sum3_cands(as_: Val, assigned: Val, fs: Val, acc: Val) -> Val {
    if as_.is_none() {
        acc
    } else {
        let a = head(as_);
        let z = xa_air_rt_s_zero();
        xa_air_rt_s_sum3_cands(tail(as_), assigned, fs, if al_truthy(&(xa_air_rt_s_prove(fs, z, a, 0))) {
            xa_air_rt_s_sum3_cands_b(assigned, a, assigned, fs, acc)
        } else {
            acc
        })
    }
}

/// Verify each `(a b c)` triple over `(while cond body)` (requiring loop-invariant `bnd`) and inject `0 <= b`, `c <= bnd`, `xa-s-sum|a|b == c`.
// local
fn xa_air_rt_s_sum3_check(triples: Val, cond_e: Val, body: Val, assigned: Val, entry_fs: Val, out_fs: Val) -> Val {
    if triples.is_none() {
        out_fs
    } else {
        let t0 = head(triples);
        let a = nth(0, t0);
        let b = nth(1, t0);
        let c = nth(2, t0);
        let z = xa_air_rt_s_zero();
        let bnd = xa_air_rt_s_sum3_lt_bound(cond_e, c);
        let ok = if (!bnd.is_none()) {
            if al_truthy(&(xa_air_rt_s_no_bar_p(a))) {
                if al_truthy(&(xa_air_rt_s_no_bar_p(b))) {
                    if (!(al_truthy(&(xa_air_rt_in_list_p(bnd, assigned))))) {
                        if al_truthy(&(xa_air_rt_s_prove(entry_fs, c, bnd, 0))) {
                            if al_truthy(&(xa_air_rt_s_prove(out_fs, z, a, 0))) {
                                if al_truthy(&(xa_air_rt_s_prove(out_fs, z, c, 0))) {
                                    {
                                        let r = xa_air_rt_s_sum3_stmts(body, a, b, c, bnd, cons(0, cons(None, 0)));
                                        (al_eq(r, sym("exit")) || (pairp(r) && (head(r) == 0)))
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
        let nfs = if al_truthy(&(ok)) {
            {
                let sa = xa_air_rt_s_sum_atom(a, b);
                let f1 = xa_air_rt_s_fact_add(out_fs, z, b, 0);
                let f2 = xa_air_rt_s_fact_add(f1, c, bnd, 0);
                let f3 = xa_air_rt_s_fact_add(f2, sa, c, 0);
                xa_air_rt_s_fact_add(f3, c, sa, 0)
            }
        } else {
            out_fs
        };
        xa_air_rt_s_sum3_check(tail(triples), cond_e, body, assigned, entry_fs, nfs)
    }
}

/// Entry point called on loop exit: proves `a + b == c` triples across `(while cond body)` and seeds `xa-s-sum|a|b == c`.
pub fn xa_air_rt_s_sum3_after_while(cond_e: Val, body: Val, assigned: Val, entry_fs: Val, out_fs: Val) -> Val {
    if (xa_list_len(assigned) < 3) {
        out_fs
    } else {
        let ts = xa_air_rt_s_sum3_cands(assigned, assigned, entry_fs, None);
        if ts.is_none() {
            out_fs
        } else {
            xa_air_rt_s_sum3_check(ts, cond_e, body, assigned, entry_fs, out_fs)
        }
    }
}

/// True when disjunction `g` holds on the zero-trip state (some disjunct is `(= v K)` where `entry-fs` proves `v == K`).
// local
fn xa_air_rt_s_ztw_match(g: Val, entry_fs: Val) -> Val {
    let z = xa_air_rt_s_zero();
    if (al_truthy(&(xa_air_rt_s_form_p(g, 3))) &&
        al_eq(head(g), sym("=")) &&
        symbolp(nth(1, g)) &&
        numberp(nth(2, g)) &&
        (!(f64p(nth(2, g)))) &&
        al_truthy(&(xa_air_rt_s_small_p(nth(2, g))))) {
        let v = (nth(1, g)).to_string();
        let k = nth(2, g);
        if al_truthy(&(xa_air_rt_s_prove(entry_fs, v, z, k))) {
            xa_air_rt_s_prove(entry_fs, z, v, (0 - k))
        } else {
            None
        }
    } else if (pairp(g) && al_eq(head(g), sym("or"))) {
        xa_air_rt_s_ztw_any(tail(g), entry_fs)
    } else {
        None
    }
}

/// Scan disjuncts of `(or ...)` for `xa-air-rt-s-ztw-match`.
// local
fn xa_air_rt_s_ztw_any(xs: Val, entry_fs: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_truthy(&(xa_air_rt_s_ztw_match(head(xs), entry_fs))) {
        true
    } else {
        xa_air_rt_s_ztw_any(tail(xs), entry_fs)
    }
}

/// True when DBM atom `a` (including synthetic `"xa-s-sum|x|y"` sum atoms) has no component in `assigned`.
// local
fn xa_air_rt_s_atom_inv_p(a: Val, assigned: Val) -> Val {
    if al_truthy(&(xa_air_rt_in_list_p(a, assigned))) {
        None
    } else {
        let ps = xa_air_rt_s_sum_parts(a);
        if ps.is_none() {
            true
        } else {
            (
                (!(al_truthy(&(xa_air_rt_in_list_p(head(ps), assigned))))) &&
                (!(al_truthy(&(xa_air_rt_in_list_p(tail(ps), assigned)))))
            )
        }
    }
}

/// Add `iv <= bnd - 1` for every loop-invariant atom `iv` that equaled `c` on loop entry.
// local
fn xa_air_rt_s_ztw_add_inv(atoms: Val, c: Val, bnd: Val, assigned: Val, entry_fs: Val, fs: Val) -> Val {
    if atoms.is_none() {
        fs
    } else {
        let a = head(atoms);
        let ok = if (!(a == c)) {
            if (!(a == bnd)) {
                if al_truthy(&(xa_air_rt_s_atom_inv_p(a, assigned))) {
                    if al_truthy(&(xa_air_rt_s_prove(entry_fs, a, c, 0))) {
                        xa_air_rt_s_prove(entry_fs, c, a, 0)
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
        xa_air_rt_s_ztw_add_inv(tail(atoms), c, bnd, assigned, entry_fs, (if al_truthy(&(ok)) { xa_air_rt_s_fact_add(fs, a, bnd, -1) } else { fs }))
    }
}

/// Re-propagate lower bounds for any `"xa-s-sum|x|y"` atom in `fs` whose non-overflow proof just became true.
// local
fn xa_air_rt_s_sum_revive(atoms: Val, fs: Val) -> Val {
    if atoms.is_none() {
        fs
    } else {
        let a = head(atoms);
        let ps = xa_air_rt_s_sum_parts(a);
        xa_air_rt_s_sum_revive(tail(atoms), if ps.is_none() {
            fs
        } else {
            xa_air_rt_s_prop_sum_lb(vec![a], tail(ps), xa_air_rt_s_prop_sum_lb(vec![a], head(ps), fs))
        })
    }
}

/// Zero-Trip Witness: when `(while (< c bnd) body)` (with loop-invariant `bnd`) is followed by `(if g (return ...))`
/// that exits on the zero-trip state (`v == K` from `entry-fs`), the continuation ran >= 1 trip (`c_entry < bnd`, `1 <= bnd`).
pub fn xa_air_rt_s_while_nonzero_trip(wh: Val, if_st: Val, entry_fs: Val, fs2: Val) -> Val {
    if (!(pairp(wh) &&
        al_eq(head(wh), sym("while")) &&
        pairp(tail(wh)) &&
        al_truthy(&(xa_air_rt_s_form_p(if_st, 3))) &&
        al_eq(head(if_st), sym("if")) &&
        pairp(nth(2, if_st)) &&
        al_eq(head(nth(2, if_st)), sym("return")) &&
        al_truthy(&(xa_air_rt_s_ztw_match(nth(1, if_st), entry_fs))))) {
        fs2
    } else {
        let lp = xa_air_rt_s_sum3_lt_pair(nth(1, wh));
        if lp.is_none() {
            fs2
        } else {
            let c = head(lp);
            let bnd = tail(lp);
            let z = xa_air_rt_s_zero();
            if (!(al_truthy(&(xa_air_rt_s_prove(entry_fs, z, c, 0))))) {
                fs2
            } else {
                let assigned = xa_air_rt_s_assigned(tail(tail(wh)), None);
                if al_truthy(&(xa_air_rt_in_list_p(bnd, assigned))) {
                    fs2
                } else {
                    let f1 = xa_air_rt_s_fact_add(fs2, z, bnd, -1);
                    let f2 = xa_air_rt_s_ztw_add_inv(xa_air_rt_s_atoms(entry_fs, None), c, bnd, assigned, entry_fs, f1);
                    let f3 = xa_air_rt_s_sum_revive(xa_air_rt_s_atoms(f2, None), f2);
                    let efs1 = xa_air_rt_s_fact_add(entry_fs, c, bnd, -1);
                    xa_air_rt_s_sum3_after_while(nth(1, wh), tail(tail(wh)), assigned, efs1, f3)
                }
            }
        }
    }
}

/// True when any instruction in `is[i..n)` is a region, catch, or `h.case` op (disables trap dedup).
// local
fn xa_air_dt_unsafe_insts_p(is: Val, i: i64, n: i64) -> Val {
    if (i >= n) {
        None
    } else {
        let op = (xa_air_inst_op(al_vec_ref(is, i))).to_string();
        if ((op == "h.arena.enter") ||
            (op == "h.arena.exit") ||
            (op == "h.catch.enter") ||
            (op == "h.catch.exit") ||
            (op == "h.case")) {
            true
        } else {
            xa_air_dt_unsafe_insts_p(is, al_wrap((i + 1)), n)
        }
    }
}

/// True when function blocks `blks[bi..nb)` contain handlers, regions, or `h.case` (disables trap block dedup).
pub fn xa_air_dt_unsafe_p(blks: Val, bi: i64, nb: i64) -> Val {
    if (bi >= nb) {
        None
    } else {
        let b = al_vec_ref(blks, bi);
        let is = xa_air_blk_insts(b);
        if (al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(b), "handler"))) ||
            (vecp(is) && al_truthy(&(xa_air_dt_unsafe_insts_p(is, 0, is.len()))))) {
            true
        } else {
            xa_air_dt_unsafe_p(blks, al_wrap((bi + 1)), nb)
        }
    }
}

/// Canonical signature key for a pure cold trap block `b` (0-param trap/unreachable/const-user-err, or 1-val-param i64 trap).
// local
fn xa_air_dt_blk_key(b: Val) -> Val {
    let ps = xa_air_blk_params(b);
    let is = xa_air_blk_insts(b);
    let ni = (if vecp(is) { is.len() } else { 0 });
    let tm = xa_air_blk_term(b);
    if tm.is_none() {
        None
    } else {
        let top = xa_air_term_op(tm).to_string();
        let ta = xa_air_term_args(tm);
        if ps.is_none() {
            if ((ni == 0) && (top == "unreachable")) {
                "unr"
            } else if ((ni == 0) &&
                (top == "trap") &&
                (xa_list_len(ta) == 1) &&
                al_eq(xa_air_v_op_tag(head(ta)), sym("imm-sym"))) {
                concat("t0:", xa_air_v_op_arg1(head(ta)).to_string())
            } else if ((ni == 0) &&
                (top == "trap") &&
                (xa_list_len(ta) == 2) &&
                al_eq(xa_air_v_op_tag(head(ta)), sym("imm-sym")) &&
                (xa_air_v_op_arg1(head(ta)).to_string() == "user") &&
                al_eq(xa_air_v_op_tag(nth(1, ta)), sym("imm-data"))) {
                concat("u1:", (xa_air_v_op_arg1(nth(1, ta))).to_string())
            } else if ((ni == 1) &&
                (top == "trap") &&
                (xa_list_len(ta) == 2) &&
                al_eq(xa_air_v_op_tag(head(ta)), sym("imm-sym")) &&
                (xa_air_v_op_arg1(head(ta)).to_string() == "user") &&
                al_eq(xa_air_v_op_tag(nth(1, ta)), sym("var"))) {
                let i0 = is[0];
                let ds = xa_air_inst_dsts(i0);
                let ia = xa_air_inst_args(i0);
                if ((xa_air_inst_op(i0).to_string() == "h.const") &&
                    pairp(ds) &&
                    tail(ds).is_none() &&
                    (nth(0, head(ds)) == xa_air_v_op_arg1(nth(1, ta))) &&
                    (xa_list_len(ia) == 1) &&
                    al_eq(xa_air_v_op_tag(head(ia)), sym("imm-data"))) {
                    concat("u1:", xa_air_v_op_arg1(head(ia)).to_string())
                } else {
                    None
                }
            } else {
                None
            }
        } else if (pairp(ps) &&
            tail(ps).is_none() &&
            ((nth(1, head(ps))).to_string() == "val") &&
            xa_air_v_param_facts(head(ps)).is_none() &&
            (ni == 0) &&
            (top == "trap") &&
            (xa_list_len(ta) == 2) &&
            al_eq(xa_air_v_op_tag(head(ta)), sym("imm-sym")) &&
            (xa_air_v_op_arg1(head(ta)).to_string() == "i64") &&
            al_eq(xa_air_v_op_tag(nth(1, ta)), sym("var")) &&
            (xa_air_v_op_arg1(nth(1, ta)) == nth(0, head(ps)))) {
            "i64p"
        } else {
            None
        }
    }
}

/// Build redirect map `dup-bname -> canon-bname` scanning `blks` backward so highest-index cold copy stays canonical.
// local
fn xa_air_dt_scan(blks: Val, bi: i64, seen: Val, redir: Val) -> Val {
    if (bi <= 0) {
        redir
    } else {
        let b = al_vec_ref(blks, bi);
        let k = xa_air_dt_blk_key(b);
        if k.is_none() {
            xa_air_dt_scan(blks, al_wrap((bi - 1)), seen, redir)
        } else {
            let bn = xa_air_blk_name(b);
            let c = seen.get(k);
            if c.is_none() {
                xa_air_dt_scan(blks, al_wrap((bi - 1)), map_put(seen, k, bn), redir)
            } else {
                xa_air_dt_scan(blks, al_wrap((bi - 1)), seen, map_put(redir, bn, c))
            }
        }
    }
}

/// Rewrite `'blk-ref` and `'sw-arm` targets inside terminator operand list `ops` via `redir`.
// local
fn xa_air_dt_rw_ops(ops: Val, redir: Val, acc: Val, chg: Val) -> Val {
    if ops.is_none() {
        if al_truthy(&(chg)) {
            reverse(acc)
        } else {
            None
        }
    } else {
        let o = head(ops);
        let tg = (if pairp(o) { head(o) } else { None });
        if al_eq(tg, sym("blk-ref")) {
            let nt = redir.get(nth(1, o));
            if nt.is_none() {
                xa_air_dt_rw_ops(tail(ops), redir, cons(o, acc), chg)
            } else {
                xa_air_dt_rw_ops(tail(ops), redir, cons(vec![sym("blk-ref"), nt, nth(2, o)], acc), true)
            }
        } else if al_eq(tg, sym("sw-arm")) {
            let br = nth(2, o);
            let nt = redir.get(nth(1, br));
            if nt.is_none() {
                xa_air_dt_rw_ops(tail(ops), redir, cons(o, acc), chg)
            } else {
                xa_air_dt_rw_ops(tail(ops), redir, cons(vec![sym("sw-arm"), nth(1, o), vec![sym("blk-ref"), nt, nth(2, br)]], acc), true)
            }
        } else {
            xa_air_dt_rw_ops(tail(ops), redir, cons(o, acc), chg)
        }
    }
}

/// Drop redirected trap blocks and rewrite remaining terminator targets across `blks[bi..nb)`.
// local
fn xa_air_dt_apply(blks: Val, bi: i64, nb: i64, redir: Val, acc: Val) -> Val {
    if (bi >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let b = al_vec_ref(blks, bi);
        let bn = xa_air_blk_name(b);
        if redir.contains_key(bn) {
            xa_air_dt_apply(blks, al_wrap((bi + 1)), nb, redir, acc)
        } else {
            let tm = xa_air_blk_term(b);
            let na = (if tm.is_none() { None } else { xa_air_dt_rw_ops(xa_air_term_args(tm), redir, None, None) });
            let nb1 = if na.is_none() {
                b
            } else {
                xa_air_mk_blk(
                    xa_air_blk_id(b),
                    bn,
                    xa_air_blk_params(b),
                    xa_air_blk_insts(b),
                    xa_air_mk_term(xa_air_term_op(tm), na, xa_air_term_src(tm), xa_air_term_attrs(tm)),
                    xa_air_blk_attrs(b)
                )
            };
            xa_air_dt_apply(blks, al_wrap((bi + 1)), nb, redir, cons(nb1, acc))
        }
    }
}

/// Deduplicate identical cold trap blocks (zero-arg traps, const-message user errors, parameterized i64 traps)
/// in region/handler-free AIR-L functions after inlining and CFG optimizations (`-Os` and Wasm32).
/// Intentionally merges equivalent cold traps across distinct source locations; debug attribution uses the survivor.
pub fn xa_air_opt_dedup_traps_fn(fn_: Val) -> Val {
    let blks = xa_air_fn_blocks(fn_);
    let nb = (if vecp(blks) { blks.len() } else { 0 });
    if ((nb <= 2) || al_truthy(&(xa_air_dt_unsafe_p(blks, 0, nb)))) {
        fn_
    } else {
        let redir = xa_air_dt_scan(blks, al_wrap((nb - 1)), HashMap::new(), HashMap::new());
        if (redir.len() == 0) {
            fn_
        } else {
            xa_air_opt_rebuild_fn(fn_, xa_air_dt_apply(blks, 0, nb, redir, None))
        }
    }
}

/// Construct a single-dst AIR instruction with no facts/src/attrs.
pub fn xa_air_r8_mk(vn: Val, ty: Val, op: Val, args: Val) -> Val {
    xa_air_mk_inst(vec![vec![vn, ty]], op, args, None, None, None)
}

/// Return the string opcode of `ins` without allocating when already a string.
pub fn xa_air_r8_opstr(ins: Val) -> Val {
    let o = xa_air_inst_op(ins);
    if stringp(o) {
        o
    } else {
        o.to_string()
    }
}

/// Return base var name when `ins` is `(l.load (type i64) (var v) (i 3))` (`no-fa` also requires null facts & 1 dst), else nil.
pub fn xa_air_r8_load3_var(ins: Val, no_fa: Val) -> Val {
    let as_ = xa_air_inst_args(ins);
    let ds = xa_air_inst_dsts(ins);
    if ((xa_air_r8_opstr(ins) == "l.load") &&
        (xa_list_len(as_) == 3) &&
        xa_air_inst_attrs(ins).is_none() &&
        ((!al_truthy(&(no_fa))) ||
            (xa_air_inst_facts(ins).is_none() && pairp(ds) && tail(ds).is_none())) &&
        al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) &&
        ((xa_air_v_op_arg1(nth(0, as_))).to_string() == "i64") &&
        al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) &&
        (nth(2, as_) == vec![sym("imm-i"), 3])) {
        xa_air_v_op_arg1(nth(1, as_))
    } else {
        None
    }
}

/// Collect terminator edge arg lists targeting `hnm` (tagged `(pb . eargs)` when `pb >= 0`, else bare `eargs`).
pub fn xa_air_r8_term_edges(ops: Val, hnm: Val, pb: i64, acc: Val) -> Val {
    if ops.is_none() {
        acc
    } else {
        let o = head(ops);
        let tg = xa_air_v_op_tag(o);
        if (al_eq(tg, sym("blk-ref")) && (xa_air_v_op_arg1(o).to_string() == hnm)) {
            let ea = xa_air_v_op_arg2(o);
            xa_air_r8_term_edges(tail(ops), hnm, pb, cons((if (pb >= 0) { cons(pb, ea) } else { ea }), acc))
        } else if al_eq(tg, sym("sw-arm")) {
            xa_air_r8_term_edges(cons(nth(2, o), tail(ops)), hnm, pb, acc)
        } else {
            xa_air_r8_term_edges(tail(ops), hnm, pb, acc)
        }
    }
}

/// Rename `blk` with pre-folded instructions `iv1`, suffix `sfx`, and attributes `nat`.
pub fn xa_air_r8_ren_blk(blk: Val, iv1: Val, vren: Val, bset_n: Val, sfx: Val, nat: Val) -> Val {
    let nis = xa_air_r2u_ren_insts(iv1, 0, iv1.len(), vren, bset_n, "", "", sfx, None);
    let nps = xa_air_r2u_ren_dsts(xa_air_blk_params(blk), vren, None);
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
    xa_air_mk_blk(-1, concat(xa_air_blk_name(blk).to_string(), sfx), nps, nis, ntm, nat)
}

/// Emit `z = l.zext i64 cvar; ok = l.and acc-ok z`, returning `(list okn next-id new-acc-is)`.
pub fn xa_air_r8_emit_zand(cvar: Val, acc_ok: Val, id: i64, vt: Val, acc_is: Val) -> Val {
    let fz = xa_air_opt_fresh_var("_cd_z", id, vt);
    let zn = head(fz);
    let fa = xa_air_opt_fresh_var("_cd_a", tail(fz), vt);
    let an = head(fa);
    vec![
        an,
        tail(fa),
        cons(
            xa_air_r8_mk(an, "i64", "l.and", vec![vec![sym("var"), acc_ok], vec![sym("var"), zn]]),
            cons(
                xa_air_r8_mk(zn, "i64", "l.zext", vec![vec![sym("imm-type"), "i64"], vec![sym("var"), cvar]]),
                acc_is
            )
        )
    ]
}

/// Allocate `n` fresh SSA names with prefix `pfx` against `vt`: returns `(names-list . next-id)`.
pub fn xa_air_r8_fresh_n(n: i64, pfx: Val, id: i64, vt: Val, acc: Val) -> Val {
    if (n <= 0) {
        cons(reverse(acc), id)
    } else {
        let f = xa_air_opt_fresh_var(pfx, id, vt);
        xa_air_r8_fresh_n(al_wrap((n - 1)), pfx, tail(f), vt, cons(head(f), acc))
    }
}

/// Build shared loop-analysis context `#(bi vt preds-m idom hm hdrs rn it def-m blocks nb pc)` for `r8us`/`r8cd`, else nil.
pub fn xa_air_r8_loop_ctx(fn_: Val, blocks: Vec<Val>, nb: i64, need_pc: Val) -> Val {
    let bi = xa_air_fn_blkidx(fn_);
    let vt = xa_air_fn_valtbl(fn_);
    let pri = xa_air_opt_blks_pri(blocks, bi);
    let preds_m = nth(0, pri);
    let rpo = nth(1, pri);
    let idom = nth(2, pri);
    if ((!(xa_list_len(rpo) == nb)) || al_truthy(&(xa_air_opt_rpo_has_hcase_p(rpo, blocks)))) {
        None
    } else {
        let hm = xa_air_opt_licm_backedges(rpo, blocks, bi, idom, HashMap::new());
        let hdrs = xa_air_opt_licm_headers(rpo, hm, None);
        if hdrs.is_none() {
            None
        } else {
            vec![
                bi,
                vt,
                preds_m,
                idom,
                hm,
                hdrs,
                xa_air_opt_build_rpo_num(rpo, 0, HashMap::new()),
                xa_air_dbp_inst_tgts_blks(blocks, 0, nb, HashMap::new()),
                nth(
                    0,
                    xa_air_r1_scan_blks(blocks, 0, nb, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new())
                ),
                blocks,
                nb,
                if al_truthy(&(need_pc)) {
                    xa_air_opt_l_dp_pred_counts(blocks, 0, nb, bi, HashMap::new())
                } else {
                    None
                }
            ]
        }
    }
}

/// Compute `(list body pre ptm dset)` for unvisited non-cold loop header `h > 0` with unique clean preheader, else nil.
pub fn xa_air_r8_hdr_dset(h: i64, cx: Vec<Val>, flag: Val, max_d: i64) -> Val {
    let blocks = cx[9];
    let hat = xa_air_blk_attrs(al_vec_ref(blocks, h));
    if ((h <= 0) ||
        al_truthy(&(xa_air_v_has_attr_p(hat, "cold"))) ||
        al_truthy(&(xa_air_v_has_attr_p(hat, flag)))) {
        None
    } else {
        let preds_m = cx[2];
        let body = xa_air_opt_licm_body_wl(cx[4].get(h), map_put(HashMap::new(), h, true), preds_m, cx[6]);
        let pre = xa_air_r8us_find_pre(preds_m.get(h), body, -1);
        let ptm = (if (pre >= 0) { xa_air_blk_term(al_vec_ref(blocks, pre)) } else { None });
        if (ptm.is_none() || (!xa_air_term_attrs(ptm).is_none())) {
            None
        } else {
            let dsr = xa_air_r3wg_dom_set(blocks, 0, cx[10], h, cx[3], cx[7], HashMap::new(), 0);
            if ((!dsr.is_none()) && (tail(dsr) <= max_d)) {
                vec![body, pre, ptm, head(dsr)]
            } else {
                None
            }
        }
    }
}

/// Collect all live backedges `(pb . eargs)` targeting header `h` across `rpo`.
pub fn xa_air_kd_sec_backs(rpo: Val, blocks: Vec<Val>, rn: Val, hr: i64, hnm: Val, live_m: Val, acc: Val) -> Val {
    if rpo.is_none() {
        acc
    } else {
        let pb = head(rpo);
        let pr = xa_air_opt_rn_get(rn, pb);
        if ((!live_m.contains_key(pb)) || pr.is_none() || (pr < hr)) {
            xa_air_kd_sec_backs(tail(rpo), blocks, rn, hr, hnm, live_m, acc)
        } else {
            let tm = xa_air_blk_term(al_vec_ref(blocks, pb));
            xa_air_kd_sec_backs(tail(rpo), blocks, rn, hr, hnm, live_m, (if tm.is_none() { acc } else { xa_air_r8_term_edges(xa_air_term_args(tm), hnm, pb, acc) }))
        }
    }
}

/// True when `h` dominates every live backedge source `pb` in `backs` (`h == 0` dominates all).
// local
fn xa_air_kd_sec_dom_ok_p(h: i64, backs: Val, idom: Val) -> Val {
    if (backs.is_none() || (h == 0)) {
        true
    } else if (!(al_truthy(&(xa_air_v_dom_p(h, head(head(backs)), idom))))) {
        None
    } else {
        xa_air_kd_sec_dom_ok_p(h, tail(backs), idom)
    }
}

/// Inspect backedge affine steps for param `(idx, pn)`; returns `(d-min . d-max)` or nil.
// local
fn xa_air_kd_sec_step(backs: Val, idx: i64, pn: Val, mul_m: Val, dmin: Val, dmax: Val) -> Val {
    if backs.is_none() {
        if dmin.is_none() {
            None
        } else {
            cons(dmin, dmax)
        }
    } else {
        let ea = tail(head(backs));
        if (idx >= xa_list_len(ea)) {
            None
        } else {
            let p = xa_air_opt_kd_aff_of(nth(idx, ea), mul_m);
            if (p.is_none() || (!(head(p) == pn)) || (tail(p) < 0) || (tail(p) > 1048576)) {
                None
            } else {
                let d = tail(p);
                xa_air_kd_sec_step(tail(backs), idx, pn, mul_m, (if (dmin.is_none() || (d < dmin)) { d } else { dmin }), (if (dmax.is_none() || (d > dmax)) { d } else { dmax }))
            }
        }
    }
}

/// Find smallest verified max trip count `M` from any constant-positive-step primary IV of `h`.
// local
fn xa_air_kd_sec_trips(params: Val, idx: i64, fwd_j: Val, seen_j: Val, backs: Val, mul_m: Val, best: Val) -> Val {
    if (params.is_none() || fwd_j.is_none() || seen_j.is_none()) {
        best
    } else {
        let pn = xa_air_v_param_name(head(params));
        let fj = head(fwd_j);
        let sj = head(seen_j);
        let st = if (pairp(fj) &&
                (head(fj) == tail(fj)) &&
                pairp(sj) &&
                (head(sj) == head(fj)) &&
                (tail(sj) >= head(fj))) {
            xa_air_kd_sec_step(backs, idx, pn, mul_m, None, None)
        } else {
            None
        };
        let m = if (pairp(st) &&
                (head(st) > 0) &&
                (head(st) == tail(st)) &&
                ((tail(sj) + head(st)) <= xa_air_opt_kd_max64())) {
            {
                let t0 = al_div((tail(sj) - head(fj)), head(st));
                if ((t0 >= 0) && (t0 <= 100000000)) {
                    t0
                } else {
                    None
                }
            }
        } else {
            None
        };
        xa_air_kd_sec_trips(tail(params), al_wrap((idx + 1)), tail(fwd_j), tail(seen_j), backs, mul_m, (if ((!m.is_none()) && (best.is_none() || (m < best))) { m } else { best }))
    }
}

/// Record tight secondary-IV bounds `p_k in [k0_lo, k0_hi + M * d_max]` for header `h` into `sec-m`.
// local
fn xa_air_kd_sec_fill(h: i64, params: Val, idx: i64, fwd_j: Val, seen_j: Val, backs: Val, mul_m: Val, m: Val, sec_m: Val) -> Val {
    if (params.is_none() || fwd_j.is_none()) {
        sec_m
    } else {
        let pn = xa_air_v_param_name(head(params));
        let fj = head(fwd_j);
        let sj = (if pairp(seen_j) { head(seen_j) } else { None });
        let st = (if pairp(fj) { xa_air_kd_sec_step(backs, idx, pn, mul_m, None, None) } else { None });
        let nr = if (pairp(st) && (tail(st) > 0)) {
            {
                let lo = head(fj);
                let hi = (tail(fj) + (m * tail(st)));
                if ((lo >= (xa_air_opt_kd_min64() + 67108864)) && (hi <= (xa_air_opt_kd_max64() - 67108864))) {
                    xa_air_opt_kd_mk(lo, hi)
                } else {
                    None
                }
            }
        } else {
            None
        };
        let tighter = ((!nr.is_none()) && (sj.is_none() || ((tail(sj) > tail(nr)) || (head(sj) < head(nr)))));
        xa_air_kd_sec_fill(h, tail(params), al_wrap((idx + 1)), tail(fwd_j), (if pairp(seen_j) { tail(seen_j) } else { None }), backs, mul_m, m, if al_truthy(&(tighter)) {
            map_put(sec_m, concat(h.to_string(), concat("#", idx.to_string())), nr)
        } else {
            sec_m
        })
    }
}

/// Walk headers `hdrs` computing proven secondary-IV bounds from verified `wr1`.
// local
fn xa_air_kd_sec_hdrs(hdrs: Val, rpo: Val, blocks: Val, blkidx: Val, rn: Val, spec_m: Val, entry_seed: Val, live_m: Val, seen_m: Val, pend_m: Val, mul_m: Val, idom: Val, acc: Val) -> Val {
    if hdrs.is_none() {
        acc
    } else {
        let h = head(hdrs);
        let blk = al_vec_ref(blocks, h);
        let params = xa_air_blk_params(blk);
        let seen_j = seen_m.get(h);
        let f0 = pend_m.get(h);
        let fedges = (if ((h == 0) && (!entry_seed.is_none())) { cons(entry_seed, f0) } else { f0 });
        let ok0 = (
            pairp(params) &&
            (
                pairp(seen_j) &&
                (
                    pairp(fedges) &&
                    (
                        (!al_truthy(&(xa_air_opt_kb_any_top_p(fedges)))) &&
                        (
                            (!spec_m.contains_key(h)) &&
                            (!(al_truthy(&(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler")))))
                        )
                    )
                )
            )
        );
        let hr = (if al_truthy(&(ok0)) { xa_air_opt_rn_get(rn, h) } else { None });
        let backs = if hr.is_none() {
            None
        } else {
            xa_air_kd_sec_backs(rpo, blocks, rn, hr, xa_air_blk_name(blk).to_string(), live_m, None)
        };
        let idom1 = if (pairp(backs) && (h > 0) && idom.is_none()) {
            nth(2, xa_air_opt_blks_pri(blocks, blkidx))
        } else {
            idom
        };
        if (backs.is_none() || (!(al_truthy(&(xa_air_kd_sec_dom_ok_p(h, backs, idom1)))))) {
            xa_air_kd_sec_hdrs(tail(hdrs), rpo, blocks, blkidx, rn, spec_m, entry_seed, live_m, seen_m, pend_m, mul_m, idom1, acc)
        } else {
            let fwd_j = xa_air_opt_kd_join_edges(params, fedges, None);
            let m = xa_air_kd_sec_trips(params, 0, fwd_j, seen_j, backs, mul_m, None);
            xa_air_kd_sec_hdrs(tail(hdrs), rpo, blocks, blkidx, rn, spec_m, entry_seed, live_m, seen_m, pend_m, mul_m, idom1, if m.is_none() {
                acc
            } else {
                xa_air_kd_sec_fill(h, params, 0, fwd_j, seen_j, backs, mul_m, m, acc)
            })
        }
    }
}

/// Entry point called by `xa-air-opt-kd-fn-seeded` after `wr1` converges to derive secondary-IV bounds.
pub fn xa_air_opt_kd_sec_bounds(rpo: Val, blocks: Val, blkidx: Val, rn: Val, back_m: Val, spec_m: Val, idom: Val, entry_seed: Val, wr1: Val) -> Val {
    xa_air_kd_sec_hdrs(map_keys(back_m), rpo, blocks, blkidx, rn, spec_m, entry_seed, nth(3, wr1), nth(4, wr1), nth(6, wr1), nth(8, wr1), idom, HashMap::new())
}

/// True when any block in `blks[b..nb)` still contains a direct self-`tailcall` to `nm`.
pub fn xa_air_kd_has_self_tc_p(blks: Vec<Val>, b: i64, nb: i64, nm: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let tm = xa_air_blk_term(al_vec_ref(blks, b));
        let top = (if tm.is_none() { "" } else { xa_air_term_op(tm).to_string() });
        let tas = (if tm.is_none() { None } else { xa_air_term_args(tm) });
        if (((top == "tailcall") || (top == "tailcall.u")) &&
            pairp(tas) &&
            al_eq(xa_air_v_op_tag(head(tas)), sym("imm-sym")) &&
            (xa_air_v_op_arg1(head(tas)).to_string() == nm)) {
            true
        } else {
            xa_air_kd_has_self_tc_p(blks, al_wrap((b + 1)), nb, nm)
        }
    }
}

/// Extract `(lo . hi)` tagged-bits (for `val (fix)`) or raw `i64` interval from parameter fact list `fs`, else nil.
pub fn xa_air_kd_param_rng_fact(ty: Val, fs: Val) -> Val {
    if fs.is_none() {
        None
    } else if (pairp(head(fs)) &&
        (head(head(fs)).to_string() == "range") &&
        pairp(tail(head(fs))) &&
        pairp(tail(tail(head(fs))))) {
        let lo = nth(1, head(fs));
        let hi = nth(2, head(fs));
        if ((!numberp(lo)) || f64p(lo) || (!numberp(hi)) || f64p(hi) || (lo > hi)) {
            None
        } else if ((ty == "val") &&
            al_truthy(&(xa_air_v_has_fact_p(fs, "fix"))) &&
            (lo >= -1152921504606846976) &&
            (hi <= 1152921504606846975)) {
            xa_air_opt_kd_mk((lo * 8), (hi * 8))
        } else if (ty == "i64") {
            xa_air_opt_kd_mk(lo, hi)
        } else {
            None
        }
    } else {
        xa_air_kd_param_rng_fact(ty, tail(fs))
    }
}

/// Merge block-0 verified `(range lo hi)` parameter facts with optional caller seed tuple `tup`.
// local
fn xa_air_kd_merge_b0_ps(ps: Val, tup: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        let r0 = xa_air_kd_param_rng_fact(xa_air_v_param_type(p).to_string(), xa_air_v_param_facts(p));
        let t0 = (if pairp(tup) { head(tup) } else { None });
        let m = (if r0.is_none() { t0 } else { (if t0.is_none() { r0 } else { xa_air_opt_kd_meet(r0, t0) }) });
        xa_air_kd_merge_b0_ps(tail(ps), (if pairp(tup) { tail(tup) } else { None }), cons(m, acc))
    }
}

/// Build merged entry-seed interval tuple for block 0 of `fn` from `tup` and block-0 `(range ...)` facts.
pub fn xa_air_kd_merge_b0_seed(fn_: Val, tup: Val) -> Val {
    let blks = xa_air_fn_blocks(fn_);
    if (blks.len() == 0) {
        tup
    } else {
        let ps = xa_air_blk_params(blks[0]);
        if ps.is_none() {
            None
        } else {
            xa_air_kd_merge_b0_ps(ps, (if (pairp(tup) && (xa_list_len(tup) == xa_list_len(ps))) { tup } else { None }), None)
        }
    }
}

/// Match `(l.add`/`l.sub` `var imm)` step definition for `vn`, returning `(base . imm)` or nil.
// local
fn xa_air_kd_mod_step_def(vn: Val, def_m: Val) -> Val {
    let ins = def_m.get(vn);
    if ins.is_none() {
        None
    } else {
        let op = xa_air_r8_opstr(ins);
        let as_ = xa_air_inst_args(ins);
        if (((op == "l.add") || (op == "l.sub")) && pairp(as_) && pairp(tail(as_))) {
            let a0 = nth(0, as_);
            let a1 = nth(1, as_);
            if (al_eq(xa_air_v_op_tag(a0), sym("var")) && al_eq(xa_air_v_op_tag(a1), sym("imm-i"))) {
                cons(xa_air_v_op_arg1(a0), xa_air_v_op_arg1(a1))
            } else if ((op == "l.add") &&
                al_eq(xa_air_v_op_tag(a1), sym("var")) &&
                al_eq(xa_air_v_op_tag(a0), sym("imm-i"))) {
                cons(xa_air_v_op_arg1(a1), xa_air_v_op_arg1(a0))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// True when every forward/back edge at slot `idx` preserves `0 (mod 8)` for `pn`.
// local
fn xa_air_kd_param_mod8_edges(edges: Val, idx: i64, pn: Val, def_m: Val, valtbl: Val, is_back: Val) -> Val {
    if edges.is_none() {
        true
    } else if (idx >= xa_list_len(head(edges))) {
        None
    } else {
        let a = nth(idx, head(edges));
        let tg = xa_air_v_op_tag(a);
        let ok = if al_truthy(&(is_back)) {
            if al_eq(tg, sym("var")) {
                {
                    let sd = xa_air_kd_mod_step_def(xa_air_v_op_arg1(a), def_m);
                    (
                        pairp(sd) &&
                        ((head(sd) == pn) && (numberp(tail(sd)) && ((!f64p(tail(sd))) && (al_mod(tail(sd), 8) == 0))))
                    )
                }
            } else {
                None
            }
        } else {
            if (al_eq(tg, sym("imm-i")) &&
                    numberp(xa_air_v_op_arg1(a)) &&
                    (!f64p(xa_air_v_op_arg1(a))) &&
                    (al_mod(xa_air_v_op_arg1(a), 8) == 0)) {
                true
            } else {
                if al_eq(tg, sym("var")) {
                    xa_air_opt_tags_has_p(xa_air_v_val_facts(xa_air_v_op_arg1(a), valtbl), "fix")
                } else {
                    None
                }
            }
        };
        if al_truthy(&(ok)) {
            xa_air_kd_param_mod8_edges(tail(edges), idx, pn, def_m, valtbl, is_back)
        } else {
            None
        }
    }
}

/// Collect syntactic `(fwd-edges . back-edges)` targeting `hnm` across `rpo`.
// local
fn xa_air_kd_mod8_collect(rpo: Val, blocks: Vec<Val>, rn: Val, hr: i64, hnm: Val, fwd: Val, back: Val) -> Val {
    if rpo.is_none() {
        cons(fwd, back)
    } else {
        let b = head(rpo);
        let tm = xa_air_blk_term(al_vec_ref(blocks, b));
        let br = xa_air_opt_rn_get(rn, b);
        if (tm.is_none() || br.is_none()) {
            xa_air_kd_mod8_collect(tail(rpo), blocks, rn, hr, hnm, fwd, back)
        } else {
            let is_b = (br >= hr);
            xa_air_kd_mod8_collect(tail(rpo), blocks, rn, hr, hnm, if al_truthy(&(is_b)) {
                fwd
            } else {
                xa_air_r8_term_edges(xa_air_term_args(tm), hnm, -1, fwd)
            }, if al_truthy(&(is_b)) {
                xa_air_r8_term_edges(xa_air_term_args(tm), hnm, -1, back)
            } else {
                back
            })
        }
    }
}

/// Mark `i64` header params of `h` that are unconditionally `0 (mod 8)` into `acc`.
// local
fn xa_air_kd_mod8_params(params: Val, idx: i64, fwd: Val, back: Val, def_m: Val, valtbl: Val, acc: Val) -> Val {
    if params.is_none() {
        acc
    } else {
        let p = head(params);
        let pn = xa_air_v_param_name(p);
        let ok = if (xa_air_v_param_type(p).to_string() == "i64") {
            if al_truthy(&(xa_air_kd_param_mod8_edges(fwd, idx, pn, def_m, valtbl, None))) {
                xa_air_kd_param_mod8_edges(back, idx, pn, def_m, valtbl, true)
            } else {
                None
            }
        } else {
            None
        };
        xa_air_kd_mod8_params(tail(params), al_wrap((idx + 1)), fwd, back, def_m, valtbl, (if al_truthy(&(ok)) { map_put(acc, concat("m8:", pn), true) } else { acc }))
    }
}

/// Scan all loop headers in `hdrs` for unconditionally `0 (mod 8)` unboxed `i64` IV parameters.
// local
fn xa_air_kd_mod8_hdrs(hdrs: Val, rpo: Val, blocks: Vec<Val>, rn: Val, def_m: Val, valtbl: Val, acc: Val) -> Val {
    if hdrs.is_none() {
        acc
    } else {
        let h = head(hdrs);
        let blk = al_vec_ref(blocks, h);
        let ps = xa_air_blk_params(blk);
        let hr = (if ((h > 0) && pairp(ps)) { xa_air_opt_rn_get(rn, h) } else { None });
        if hr.is_none() {
            xa_air_kd_mod8_hdrs(tail(hdrs), rpo, blocks, rn, def_m, valtbl, acc)
        } else {
            let fb = xa_air_kd_mod8_collect(rpo, blocks, rn, hr, xa_air_blk_name(blk).to_string(), None, None);
            let nacc = if (pairp(head(fb)) && pairp(tail(fb))) {
                xa_air_kd_mod8_params(ps, 0, head(fb), tail(fb), def_m, valtbl, acc)
            } else {
                acc
            };
            xa_air_kd_mod8_hdrs(tail(hdrs), rpo, blocks, rn, def_m, valtbl, nacc)
        }
    }
}

/// Fast check: true when any non-entry header `h > 0` in `hdrs` carries an `i64` parameter.
// local
fn xa_air_kd_hdrs_has_i64_p(hdrs: Val, ps: Val, blocks: Vec<Val>) -> bool {
    if pairp(ps) {
        if (xa_air_v_param_type(head(ps)).to_string() == "i64") {
            true
        } else {
            xa_air_kd_hdrs_has_i64_p(hdrs, tail(ps), blocks)
        }
    } else if hdrs.is_none() {
        None
    } else if (head(hdrs) > 0) {
        xa_air_kd_hdrs_has_i64_p(tail(hdrs), xa_air_blk_params(al_vec_ref(blocks, head(hdrs))), blocks)
    } else {
        xa_air_kd_hdrs_has_i64_p(tail(hdrs), None, blocks)
    }
}

/// Build `mod8-m` (`var -> t`) for unboxed `i64` loop-header IVs that are unconditionally multiples of 8.
pub fn xa_air_kd_build_mod8_m(rpo: Val, blocks: Vec<Val>, rn: Val, back_m: Val, valtbl: Val) -> Val {
    let hdrs = (if (back_m.len() == 0) { None } else { map_keys(back_m) });
    if (hdrs.is_none() || (!(al_truthy(&(xa_air_kd_hdrs_has_i64_p(hdrs, None, blocks)))))) {
        HashMap::new()
    } else {
        xa_air_kd_mod8_hdrs(hdrs, rpo, blocks, rn, nth(
            0,
            xa_air_r1_scan_blks(
                blocks,
                0,
                blocks.len(),
                HashMap::new(),
                HashMap::new(),
                HashMap::new(),
                HashMap::new()
            )
        ), valtbl, HashMap::new())
    }
}

/// Stamp converged KD `(range lo hi)` facts onto `val (fix)` loop-header params for downstream `dom-prop`.
// local
fn xa_air_kd_stamp_ps(ps: Val, vals: Val, acc: Val, chg: Val) -> Val {
    if (ps.is_none() || vals.is_none()) {
        cons(reverse(xa_rev_prepend(ps, acc)), chg)
    } else {
        let p = head(ps);
        let rv = head(vals);
        let fs = xa_air_v_param_facts(p);
        let ok = if pairp(rv) {
            if (xa_air_v_param_type(p).to_string() == "val") {
                if al_truthy(&(xa_air_v_has_fact_p(fs, "fix"))) {
                    (xa_air_kd_param_rng_fact("val", fs)).is_none()
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        let lo0 = (if al_truthy(&(ok)) { head(rv) } else { 0 });
        let hi0 = (if al_truthy(&(ok)) { tail(rv) } else { 0 });
        let lo = if al_truthy(&(ok)) {
            (if ((lo0 < 0) && (!(al_mod(lo0, 8) == 0))) { (al_div(lo0, 8) - 1) } else { al_div(lo0, 8) })
        } else {
            0
        };
        let hi = if al_truthy(&(ok)) {
            (if ((hi0 > 0) && (!(al_mod(hi0, 8) == 0))) { (al_div(hi0, 8) + 1) } else { al_div(hi0, 8) })
        } else {
            0
        };
        let add_p = if al_truthy(&(ok)) {
            (
                (lo <= hi) &&
                (
                    (lo >= -1152921504606846976) &&
                    ((hi <= 1152921504606846975) && ((lo > -1152921504606846976) || (hi < 1152921504606846975)))
                )
            )
        } else {
            None
        };
        let np = if al_truthy(&(add_p)) {
            vec![xa_air_v_param_name(p), xa_air_v_param_type(p), cons(vec!["range", lo, hi], fs)]
        } else {
            p
        };
        xa_air_kd_stamp_ps(tail(ps), tail(vals), cons(np, acc), (if al_truthy(&(chg)) { chg } else { add_p }))
    }
}

/// Build initial `blks-m` stamping proven `(range ...)` facts onto non-entry loop headers `h > 0`.
pub fn xa_air_kd_stamp_hdr_rngs(hdrs: Val, blocks: Vec<Val>, seen_m: Val, blks_m: Val) -> Val {
    if hdrs.is_none() {
        blks_m
    } else {
        let h = head(hdrs);
        let blk = al_vec_ref(blocks, h);
        let vals = seen_m.get(h);
        if ((h <= 0) ||
            vals.is_none() ||
            al_truthy(&(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler")))) {
            xa_air_kd_stamp_hdr_rngs(tail(hdrs), blocks, seen_m, blks_m)
        } else {
            let pr = xa_air_kd_stamp_ps(xa_air_blk_params(blk), vals, None, None);
            xa_air_kd_stamp_hdr_rngs(tail(hdrs), blocks, seen_m, if al_truthy(&(tail(pr))) {
                map_put(blks_m, h, xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    head(pr),
                    xa_air_blk_insts(blk),
                    xa_air_blk_term(blk),
                    xa_air_blk_attrs(blk)
                ))
            } else {
                blks_m
            })
        }
    }
}

