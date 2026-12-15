// [Alien pure view (rust) | 50 fns, 0 structs | 0 effectful]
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

