// [Alien pure view (rust) | 10 fns, 0 structs | 0 effectful]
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

/// Matches an `i8` load index as unit-stride `(cons 'zero nil)` or offset `(cons 'tag off)` / `(cons 'raw off)`.
pub fn xa_air_opt_lv_u8_idx_off(idx: Val, lp: Val, iv: Val, fx: Val) -> Val {
    let pn = iv[1];
    let pval = iv[2];
    let op = xa_air_opt_loop_def_op(idx, fx);
    let args = xa_air_opt_loop_def_args(idx, fx);
    if al_truthy(&(xa_air_opt_loop_u_p(idx, pn, pval, fx))) {
        cons(sym("zero"), None)
    } else if (al_truthy(&(pval)) &&
        (op == "l.sar") &&
        (xa_list_len(args) == 2) &&
        (xa_air_opt_loop_imm(nth(1, args)) == 3) &&
        (xa_air_opt_loop_def_op(nth(0, args), fx) == "l.add")) {
        let aa = xa_air_opt_loop_def_args(nth(0, args), fx);
        if (al_truthy(&(xa_air_opt_loop_x_p(nth(0, aa), pn, true, fx))) &&
            al_truthy(&(xa_air_opt_loop_inv_i64_p(nth(1, aa), lp, fx)))) {
            cons(sym("tag"), nth(1, aa))
        } else if (al_truthy(&(xa_air_opt_loop_x_p(nth(1, aa), pn, true, fx))) &&
            al_truthy(&(xa_air_opt_loop_inv_i64_p(nth(0, aa), lp, fx)))) {
            cons(sym("tag"), nth(0, aa))
        } else {
            None
        }
    } else if ((op == "l.add") && (xa_list_len(args) == 2)) {
        if (al_truthy(&(xa_air_opt_loop_u_p(nth(0, args), pn, pval, fx))) &&
            al_truthy(&(xa_air_opt_loop_inv_i64_p(nth(1, args), lp, fx)))) {
            cons(sym("raw"), nth(1, args))
        } else if (al_truthy(&(xa_air_opt_loop_u_p(nth(1, args), pn, pval, fx))) &&
            al_truthy(&(xa_air_opt_loop_inv_i64_p(nth(0, args), lp, fx)))) {
            cons(sym("raw"), nth(0, args))
        } else {
            None
        }
    } else {
        None
    }
}

/// Matches `(l.loadx (type i8) base idx 1 11)` from invariant `u8-vec` with unit-stride or offset index.
pub fn xa_air_opt_lv_u8_loadx_off(a: Val, lp: Val, iv: Val, fx: Val) -> Val {
    let ins = (if al_truthy(&(xa_air_opt_licm_var_p(a))) { xa_air_opt_loop_def(nth(1, a), fx) } else { None });
    let args = if ((!ins.is_none()) && (xa_air_opt_licm_opstr(xa_air_inst_op(ins)) == "l.loadx")) {
        xa_air_inst_args(ins)
    } else {
        None
    };
    let io = if ((xa_list_len(args) == 5) &&
            pairp(nth(0, args)) &&
            al_eq(head(nth(0, args)), sym("imm-type")) &&
            ((nth(1, nth(0, args))).to_string() == "i8") &&
            (xa_air_opt_loop_imm(nth(3, args)) == 1) &&
            (xa_air_opt_loop_imm(nth(4, args)) == 11) &&
            al_truthy(&(xa_air_opt_licm_var_p(nth(1, args)))) &&
            al_truthy(&(xa_air_opt_loop_kind_p(xa_air_opt_licm_facts_of(nth(1, nth(1, args)), fx[2]), "u8-vec"))) &&
            al_truthy(&(xa_air_opt_loop_inv_p(nth(1, args), lp, fx)))) {
        xa_air_opt_lv_u8_idx_off(nth(2, args), lp, iv, fx)
    } else {
        None
    };
    if io.is_none() {
        None
    } else {
        cons(nth(1, args), io)
    }
}

/// Matches `(l.zext i64 ld)` (untagged) or `(l.shl (l.zext i64 ld) 3)` (tagged) over `u8-vec`: `(base . off)` or nil.
pub fn xa_air_opt_lv_u8_zext_off(a: Val, tag_p: Val, lp: Val, iv: Val, fx: Val) -> Val {
    let op = xa_air_opt_loop_def_op(a, fx);
    let args = xa_air_opt_loop_def_args(a, fx);
    let z = (if (!al_truthy(&(tag_p))) { a } else { (if ((op == "l.shl") && (xa_list_len(args) == 2) && (xa_air_opt_loop_imm(nth(1, args)) == 3)) { nth(0, args) } else { None }) });
    let za = if ((!z.is_none()) && (xa_air_opt_loop_def_op(z, fx) == "l.zext")) {
        xa_air_opt_loop_def_args(z, fx)
    } else {
        None
    };
    if (pairp(za) && (xa_list_len(za) == 2)) {
        xa_air_opt_lv_u8_loadx_off(nth(1, za), lp, iv, fx)
    } else {
        None
    }
}

/// Matches a signed byte `s8` or masked u7 (`b & m`, `0 <= m <= 127`) `u8-vec` operand: `(list kind base off mask)`.
pub fn xa_air_opt_lv_s8_term(a: Val, tag_p: Val, lp: Val, iv: Val, fx: Val) -> Val {
    let op = xa_air_opt_loop_def_op(a, fx);
    let args = xa_air_opt_loop_def_args(a, fx);
    let bias = (if al_truthy(&(tag_p)) { 1024 } else { 128 });
    let a0 = (if pairp(args) { nth(0, args) } else { None });
    let a1 = (if (xa_list_len(args) >= 2) { nth(1, args) } else { None });
    let k1 = (if a1.is_none() { None } else { xa_air_opt_loop_imm(a1) });
    if ((!al_truthy(&(tag_p))) && (op == "l.sar") && (k1 == 3)) {
        xa_air_opt_lv_s8_term(a0, true, lp, iv, fx)
    } else if (al_truthy(&(tag_p)) && (op == "l.shl") && (k1 == 3)) {
        xa_air_opt_lv_s8_term(a0, None, lp, iv, fx)
    } else if ((op == "l.sub") && (k1 == bias) && (xa_air_opt_loop_def_op(a0, fx) == "l.xor")) {
        let xa = xa_air_opt_loop_def_args(a0, fx);
        let y = (if (xa_air_opt_loop_imm(nth(1, xa)) == bias) { nth(0, xa) } else { (if (xa_air_opt_loop_imm(nth(0, xa)) == bias) { nth(1, xa) } else { None }) });
        let ld = (if y.is_none() { None } else { xa_air_opt_lv_u8_zext_off(y, tag_p, lp, iv, fx) });
        if ld.is_none() {
            None
        } else {
            vec![sym("s8"), head(ld), tail(ld), None]
        }
    } else if ((!al_truthy(&(tag_p))) && (op == "l.sext") && (xa_list_len(args) == 2)) {
        let ld = xa_air_opt_lv_u8_loadx_off(a1, lp, iv, fx);
        if ld.is_none() {
            None
        } else {
            vec![sym("s8"), head(ld), tail(ld), None]
        }
    } else if ((!al_truthy(&(tag_p))) &&
        (op == "l.sar") &&
        (k1 == 56) &&
        (xa_air_opt_loop_def_op(a0, fx) == "l.shl") &&
        (xa_air_opt_loop_imm(nth(1, xa_air_opt_loop_def_args(a0, fx))) == 56)) {
        let ld = xa_air_opt_lv_u8_zext_off(nth(0, xa_air_opt_loop_def_args(a0, fx)), None, lp, iv, fx);
        if ld.is_none() {
            None
        } else {
            vec![sym("s8"), head(ld), tail(ld), None]
        }
    } else if ((op == "l.and") && (xa_list_len(args) == 2)) {
        let k = (if numberp(k1) { k1 } else { xa_air_opt_loop_imm(a0) });
        let y = (if numberp(k1) { a0 } else { a1 });
        let m = (if (!numberp(k)) { -1 } else { (if al_truthy(&(tag_p)) { (if ((k & 7) == 0) { (k >> 3) } else { -1 }) } else { k }) });
        let ld = (if ((m >= 0) && (m <= 127)) { xa_air_opt_lv_u8_zext_off(y, tag_p, lp, iv, fx) } else { None });
        if ld.is_none() {
            None
        } else {
            vec![sym("mask"), head(ld), tail(ld), m]
        }
    } else {
        None
    }
}

/// Matches `l.mul` operands `ma` of a Family-4 dot loop as signed-byte / masked-u7 `v.sdot` terms.
pub fn xa_air_opt_lv_match_u8_mul(ma: Val, k: Val, aval: Val, lp: Val, iv: Val, fx: Val) -> Val {
    let s0 = xa_air_opt_lv_s8_term(nth(0, ma), None, lp, iv, fx);
    let s1 = (if s0.is_none() { None } else { xa_air_opt_lv_s8_term(nth(1, ma), aval, lp, iv, fx) });
    let t0 = if (al_truthy(&(aval)) && (s0.is_none() || s1.is_none())) {
        xa_air_opt_lv_s8_term(nth(0, ma), true, lp, iv, fx)
    } else {
        None
    };
    let t1 = (if t0.is_none() { None } else { xa_air_opt_lv_s8_term(nth(1, ma), None, lp, iv, fx) });
    if ((!s0.is_none()) && (!s1.is_none())) {
        vec![sym("u8sdot"), s0, s1, k, aval]
    } else if ((!t0.is_none()) && (!t1.is_none())) {
        vec![sym("u8sdot"), t0, t1, k, aval]
    } else {
        None
    }
}

/// Emits overflow-free sum `(mo + hi)` and `(mo + lo)` bounds checks for an offset-indexed `u8-vec` term.
pub fn xa_air_opt_lv_u8_chk_off(mb: Val, os: Val, pr: Val, b0: Val, lm1: Val, iv: Val, lp: Val, fx: Val, am: Val, ms: Val) -> Val {
    let mo = xa_air_opt_loop_mat(tail(os), lp, fx, am, ms, 0);
    if mo.is_none() {
        None
    } else {
        let tag_p = al_eq(head(os), sym("tag"));
        let u0 = if ((!al_truthy(&(tag_p))) && al_truthy(&(iv[2]))) {
            xa_air_opt_loop_emit(tail(mo), "lv_u0", "i64", "l.sar", vec![b0, vec![sym("imm-i"), 3]], fx)
        } else {
            cons(b0, tail(mo))
        };
        let lo_r = xa_air_opt_loop_emit2(
            tail(u0),
            "lv_ol",
            "i64",
            "lv_ov0",
            "b1",
            "l.add.ovf",
            vec![head(mo), head(u0)],
            fx
        );
        let hi_r = xa_air_opt_loop_emit2(
            nth(2, lo_r),
            "lv_oh",
            "i64",
            "lv_ov1",
            "b1",
            "l.add.ovf",
            vec![head(mo), (if al_truthy(&(tag_p)) { lm1 } else { pr[3] })],
            fx
        );
        let z0 = xa_air_opt_loop_emit(
            nth(2, hi_r),
            "lv_z0",
            "i64",
            "l.zext",
            vec![vec![sym("imm-type"), "i64"], nth(1, lo_r)],
            fx
        );
        let z1 = xa_air_opt_loop_emit(
            tail(z0),
            "lv_z1",
            "i64",
            "l.zext",
            vec![vec![sym("imm-type"), "i64"], nth(1, hi_r)],
            fx
        );
        let zo = xa_air_opt_loop_emit(tail(z1), "lv_zo", "i64", "l.or", vec![head(z0), head(z1)], fx);
        let c_ov = xa_air_opt_loop_emit(tail(zo), "lv_no", "b1", "l.eq", vec![head(zo), vec![sym("imm-i"), 0]], fx);
        let ilo = if al_truthy(&(tag_p)) {
            xa_air_opt_loop_emit(
                tail(c_ov),
                "lv_il",
                "i64",
                "l.sar",
                vec![nth(0, lo_r), vec![sym("imm-i"), 3]],
                fx
            )
        } else {
            cons(nth(0, lo_r), tail(c_ov))
        };
        let ihi = if al_truthy(&(tag_p)) {
            xa_air_opt_loop_emit(
                tail(ilo),
                "lv_ih",
                "i64",
                "l.sar",
                vec![nth(0, hi_r), vec![sym("imm-i"), 3]],
                fx
            )
        } else {
            cons(nth(0, hi_r), tail(ilo))
        };
        let c_ge = xa_air_opt_loop_emit(tail(ihi), "lv_ge", "b1", "l.ge", vec![head(ilo), vec![sym("imm-i"), 0]], fx);
        let c_lt = xa_air_opt_lv_chk_len(mb, 3, head(ihi), tail(c_ge), fx);
        let ob = if al_truthy(&(tag_p)) {
            xa_air_opt_loop_emit(tail(c_lt), "lv_ou", "i64", "l.sar", vec![head(mo), vec![sym("imm-i"), 3]], fx)
        } else {
            cons(head(mo), tail(c_lt))
        };
        let boff = xa_air_opt_loop_emit(tail(ob), "lv_bo", "i64", "l.add", vec![head(ob), vec![sym("imm-i"), 11]], fx);
        let cs0 = vec![head(c_ov), head(c_ge), head(c_lt)];
        if al_truthy(&(tag_p)) {
            let al = xa_air_opt_loop_emit(tail(boff), "lv_oa", "i64", "l.and", vec![head(mo), vec![sym("imm-i"), 7]], fx);
            let c_al = xa_air_opt_loop_emit(tail(al), "lv_oc", "b1", "l.eq", vec![head(al), vec![sym("imm-i"), 0]], fx);
            vec![head(boff), cons(head(c_al), cs0), tail(c_al)]
        } else {
            vec![head(boff), cs0, tail(boff)]
        }
    }
}

/// Materializes base, preheader bounds/overflow guards, byte offset and optional mask broadcast for one `v.sdot` term.
pub fn xa_air_opt_lv_u8_chk_term(term: Val, pr: Val, b0: Val, lm1: Val, iv: Val, lp: Val, fx: Val, am: Val, ms: Val) -> Val {
    let mb = xa_air_opt_loop_mat(nth(1, term), lp, fx, am, ms, 0);
    let os = nth(2, term);
    let vbty = vec![sym("vec"), "i8", 16];
    let prep = (if mb.is_none() { None } else { (if al_eq(head(os), sym("zero")) { {
        let cl = xa_air_opt_lv_chk_len(head(mb), 3, pr[3], tail(mb), fx);
        vec![None, vec![head(cl)], tail(cl)]
    } } else { xa_air_opt_lv_u8_chk_off(head(mb), os, pr, b0, lm1, iv, lp, fx, am, tail(mb)) }) });
    if prep.is_none() {
        None
    } else if al_eq(head(term), sym("mask")) {
        let vm = xa_air_opt_loop_emit(
            nth(2, prep),
            "lv_vm",
            vbty,
            "v.broadcast",
            vec![vec![sym("imm-type"), vbty], vec![sym("imm-i"), nth(3, term)]],
            fx
        );
        vec![head(mb), nth(0, prep), head(vm), nth(1, prep), tail(vm)]
    } else {
        vec![head(mb), nth(0, prep), None, nth(1, prep), nth(2, prep)]
    }
}

/// Checks `b0 >= 0`, `(b0 & 7) == 0`, and `tc <= max_tc`, then builds the 16-wide `v.sdot` loop: `(fn . vhdr)` or nil.
pub fn xa_air_opt_lv_emit_u8_sdot(fn_: Val, fx: Val, lp: Val, iv: Val, spec: Val) -> Val {
    let dk = xa_air_opt_loop_disp(lp, fx, HashMap::new());
    let am = dk[2];
    let pr = xa_air_opt_lv_pre_range(lp, iv, fx, dk, 16);
    let b0 = (if pr.is_none() { None } else { xa_air_opt_loop_b0(iv, dk, pr[4], fx) });
    let lm1 = if b0.is_none() {
        None
    } else {
        xa_air_opt_loop_emit(tail(b0), "lv_lm", "i64", "l.sub", vec![pr[2], vec![sym("imm-i"), 1]], fx)
    };
    let tc = if lm1.is_none() {
        None
    } else {
        xa_air_opt_loop_emit(tail(lm1), "lv_tc", "i64", "l.sub", vec![pr[2], head(b0)], fx)
    };
    let c_tc = if tc.is_none() {
        None
    } else {
        xa_air_opt_loop_emit(
            tail(tc),
            "lv_cm",
            "b1",
            "l.le",
            vec![head(tc), vec![sym("imm-i"), (if al_truthy(&(iv[2])) { 4194176 } else { 524272 })]],
            fx
        )
    };
    let c_al = (if c_tc.is_none() { None } else { (if al_truthy(&(iv[2])) { {
        let ba = xa_air_opt_loop_emit(tail(c_tc), "lv_ba", "i64", "l.and", vec![head(b0), vec![sym("imm-i"), 7]], fx);
        xa_air_opt_loop_emit(tail(ba), "lv_bc", "b1", "l.eq", vec![head(ba), vec![sym("imm-i"), 0]], fx)
    } } else { cons(None, tail(c_tc)) }) });
    let ta = if c_al.is_none() {
        None
    } else {
        xa_air_opt_lv_u8_chk_term(spec[1], pr, head(b0), head(lm1), iv, lp, fx, am, tail(c_al))
    };
    let tb = if ta.is_none() {
        None
    } else {
        xa_air_opt_lv_u8_chk_term(spec[2], pr, head(b0), head(lm1), iv, lp, fx, am, nth(4, ta))
    };
    if tb.is_none() {
        None
    } else {
        let vty = vec![sym("vec"), "i32", 4];
        let vz = xa_air_opt_loop_emit(
            nth(4, tb),
            "lv_vz",
            vty,
            "v.broadcast",
            vec![vec![sym("imm-type"), vty], vec![sym("imm-i"), 0]],
            fx
        );
        let cs0 = append(nth(3, ta), append(nth(3, tb), cons(head(c_tc), pr[0])));
        let all = xa_air_opt_loop_all((if head(c_al).is_none() { cs0 } else { cons(head(c_al), cs0) }), tail(vz), fx);
        let tk0 = tail(all)[1];
        let vb_nm = xa_air_opt_loop_fresh_blk(lp[5], "_vb", 0, fx[1], tk0);
        let ve_nm = xa_air_opt_loop_fresh_blk(lp[5], "_ve", 0, fx[1], map_put(tk0, vb_nm, true));
        let tk1 = map_put(map_put(tk0, vb_nm, true), ve_nm, true);
        let va_n = xa_air_opt_licm_fresh("lv_va", "_", 0, fx[2], tk1);
        let vh = xa_air_opt_lv_mk_vhdr(
            lp,
            iv,
            fx,
            pr[1],
            vec![vec![va_n, vty]],
            vb_nm,
            ve_nm,
            map_put(tk1, va_n, true)
        );
        let vbody = xa_air_opt_lv_u8_sdot_body(vb_nm, nth(1, vh), nth(2, vh), nth(3, vh), nth(4, vh), ta, tb, iv, fx, nth(5, vh));
        let dps = xa_air_opt_loop_param_vars(dk[1], None);
        let dterm = xa_air_mk_term(
            "br",
            vec![
                head(all),
                vec![sym("blk-ref"), nth(1, vh), append(dps, vec![head(vz)])],
                vec![sym("blk-ref"), lp[5], dps]
            ],
            None,
            None
        );
        cons(
            xa_air_opt_loop_assemble(
                fn_,
                fx,
                lp,
                HashMap::new(),
                vec![
                    xa_air_opt_loop_disp_blk(dk, tail(all), dterm),
                    nth(0, vh),
                    head(vbody),
                    xa_air_opt_lv_u8_sdot_exit(ve_nm, lp, spec, fx, tail(vbody))
                ],
                dk[0]
            ),
            nth(1, vh)
        )
    }
}

/// Builds the 16-wide `v.sdot` loop body block: returns `(blk . taken)`.
pub fn xa_air_opt_lv_u8_sdot_body(vb_nm: Val, vh_nm: Val, hvars: Val, evars: Val, xv: Val, ta: Val, tb: Val, iv: Val, fx: Val, taken: Val) -> Val {
    let vbty = vec![sym("vec"), "i8", 16];
    let vty = vec![sym("vec"), "i32", 4];
    let ms0 = xa_air_opt_loop_ms(taken);
    let u = if al_truthy(&(iv[2])) {
        xa_air_opt_loop_emit(ms0, "lv_vu", "i64", "l.sar", vec![xv, vec![sym("imm-i"), 3]], fx)
    } else {
        cons(xv, ms0)
    };
    let oa = xa_air_opt_loop_emit(
        tail(u),
        "lv_oa",
        "i64",
        "l.add",
        vec![head(u), (if (nth(1, ta)).is_none() { vec![sym("imm-i"), 11] } else { nth(1, ta) })],
        fx
    );
    let ob = if ((nth(1, ta)).is_none() && (nth(1, tb)).is_none()) {
        oa
    } else {
        xa_air_opt_loop_emit(
            tail(oa),
            "lv_ob",
            "i64",
            "l.add",
            vec![head(u), (if (nth(1, tb)).is_none() { vec![sym("imm-i"), 11] } else { nth(1, tb) })],
            fx
        )
    };
    let la0 = xa_air_opt_loop_emit(
        tail(ob),
        "lv_la",
        vbty,
        "v.load",
        vec![vec![sym("imm-type"), vbty], nth(0, ta), head(oa)],
        fx
    );
    let la = if (nth(2, ta)).is_none() {
        la0
    } else {
        xa_air_opt_loop_emit(tail(la0), "lv_ma", vbty, "v.and", vec![head(la0), nth(2, ta)], fx)
    };
    let lb0 = xa_air_opt_loop_emit(
        tail(la),
        "lv_lb",
        vbty,
        "v.load",
        vec![vec![sym("imm-type"), vbty], nth(0, tb), head(ob)],
        fx
    );
    let lb = if (nth(2, tb)).is_none() {
        lb0
    } else {
        xa_air_opt_loop_emit(tail(lb0), "lv_mb", vbty, "v.and", vec![head(lb0), nth(2, tb)], fx)
    };
    let va2 = xa_air_opt_loop_emit(tail(lb), "lv_vd", vty, "v.sdot", vec![nth(0, evars), head(la), head(lb)], fx);
    let in_ = xa_air_opt_lv_step_iv(xv, iv, 16, tail(va2), fx);
    let blk = xa_air_mk_blk(
        -1,
        vb_nm,
        None,
        xa_air_list_to_vec(reverse(tail(in_)[0])),
        xa_air_opt_loop_jump(
            vec![
                sym("blk-ref"),
                vh_nm,
                append(xa_air_opt_lv_set_nth(hvars, iv[0], head(in_), 0, None), vec![head(va2)])
            ]
        ),
        None
    );
    cons(blk, tail(in_)[1])
}

/// Builds the `v.sdot` horizontal reduction exit block jumping to the scalar remainder loop.
pub fn xa_air_opt_lv_u8_sdot_exit(ve_nm: Val, lp: Val, spec: Val, fx: Val, taken: Val) -> Val {
    let vty = vec![sym("vec"), "i32", 4];
    let hps = xa_air_blk_params(al_vec_ref(fx[0], lp[0]));
    let r = xa_air_opt_loop_name_vals(hps, fx, HashMap::new(), taken);
    let eps0 = xa_air_opt_loop_ren_params(hps, head(r), None);
    let hvs = xa_air_opt_loop_param_vars(eps0, None);
    let va_n = xa_air_opt_licm_fresh("lv_ea", "_", 0, fx[2], tail(r));
    let sm = xa_air_opt_lv_red4_i32(
        vec![sym("var"), va_n],
        "l.add",
        xa_air_opt_loop_ms(map_put(tail(r), va_n, true)),
        fx
    );
    let aidx = spec[3];
    let comb = xa_air_opt_lv_add_acc(head(sm), nth(aidx, hvs), spec[4], tail(sm), fx);
    xa_air_mk_blk(
        -1,
        ve_nm,
        append(eps0, vec![vec![va_n, vty]]),
        xa_air_list_to_vec(reverse(tail(comb)[0])),
        xa_air_opt_loop_jump(vec![sym("blk-ref"), lp[5], xa_air_opt_lv_set_nth(hvs, aidx, head(comb), 0, None)]),
        None
    )
}

