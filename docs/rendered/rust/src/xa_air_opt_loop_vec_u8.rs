// [Alien pure view (rust) | 104 fns, 0 structs | 0 effectful]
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

/// True when `op` with `attrs` is a plain non-safepoint memory store that cannot allocate, move objects, or run GC.
pub fn xa_air_opt_gvn_store_only_p(op: Val, attrs: Val) -> Val {
    (
        (!al_truthy(&(xa_air_opt_gvn_special_attrs_p(attrs)))) &&
        ((op == "l.store") || ((op == "l.storex") || (op == "v.store")))
    )
}

/// True when GVN key `k` remains valid across a plain non-safepoint store: all non-memory expressions (including
/// `l.val.bits` and `#` arithmetic), plus immutable length loads of proven `string` (offset 6) or packed vectors (offset 3).
// local
fn xa_air_opt_gvn_store_keep_p(k: Val, valtbl: Val) -> Val {
    if (!al_truthy(&(xa_air_opt_gvn_key_mem_p(k)))) {
        true
    } else if ((k.len() > 17) && al_truthy(&(string_eq_at(k, 0, "l.load:var:6:i64:")))) {
        xa_air_opt_licm_str_kind_p(
            xa_air_v_val_facts(
                (&k[17..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                valtbl
            )
        )
    } else if ((k.len() > 17) && al_truthy(&(string_eq_at(k, 0, "l.load:var:3:i64:")))) {
        xa_air_opt_licm_pvec_kind_p(
            xa_air_v_val_facts(
                (&k[17..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                valtbl
            )
        )
    } else {
        None
    }
}

/// True when every key of `ks` survives a plain store, letting the caller reuse `av` without allocation.
// local
fn xa_air_opt_gvn_store_all_p(ks: Val, valtbl: Val) -> Val {
    if ks.is_none() {
        true
    } else if al_truthy(&(xa_air_opt_gvn_store_keep_p(head(ks), valtbl))) {
        xa_air_opt_gvn_store_all_p(tail(ks), valtbl)
    } else {
        None
    }
}

/// Rebuilds a GVN pmap keeping only keys that survive a plain non-safepoint store.
// local
fn xa_air_opt_gvn_store_rebuild(ks: Val, src: Val, valtbl: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        let keep = xa_air_opt_gvn_store_keep_p(k, valtbl);
        xa_air_opt_gvn_store_rebuild(tail(ks), src, valtbl, (if al_truthy(&(keep)) { xa_air_opt_pmap_put(acc, k, src.get(k)) } else { acc }))
    }
}

/// Handles a GVN barrier in `xa-air-opt-gvn-insts`: on `-O2` AIR-L (`vctx` non-nil) plain stores keep pure scalar and
/// immutable length keys; calls, allocations, write-barrier stores, and `-O1`/AIR-H keep the full barrier filter.
pub fn xa_air_opt_gvn_on_barrier(op: Val, attrs: Val, av: Val, vctx: Val, valtbl: Val) -> Val {
    if ((!vctx.is_none()) && al_truthy(&(xa_air_opt_gvn_store_only_p(op, attrs)))) {
        let m = av[0];
        let ks = map_keys(m);
        if al_truthy(&(xa_air_opt_gvn_store_all_p(ks, valtbl))) {
            av
        } else {
            let pm = xa_air_opt_gvn_store_rebuild(ks, m, valtbl, xa_air_opt_pmap_empty());
            vec![pm[0], pm[1], pm[2], xa_air_opt_gvn_av_safe(av)]
        }
    } else {
        xa_air_opt_gvn_filter_pure(av)
    }
}

/// Extracts `(root-var . delta)` when `ins` is `(= (d i64) (l.add/l.sub (var x) (imm-i k)))`, flattening `add-m` chains.
// local
fn xa_air_opt_l_idx_add_entry(op: Val, args: Val, add_m: Val) -> Val {
    if (!(pairp(args) && pairp(tail(args)) && tail(tail(args)).is_none())) {
        None
    } else {
        let a0 = nth(0, args);
        let a1 = nth(1, args);
        let t0 = xa_air_v_op_tag(a0);
        let t1 = xa_air_v_op_tag(a1);
        let pair = (if ((op == "l.add") && al_eq(t0, sym("var")) && al_eq(t1, sym("imm-i"))) { cons(xa_air_v_op_arg1(a0), xa_air_v_op_arg1(a1)) } else { (if ((op == "l.add") && al_eq(t0, sym("imm-i")) && al_eq(t1, sym("var"))) { cons(xa_air_v_op_arg1(a1), xa_air_v_op_arg1(a0)) } else { (if ((op == "l.sub") && al_eq(t0, sym("var")) && al_eq(t1, sym("imm-i"))) { {
            let k = xa_air_v_op_arg1(a1);
            if (numberp(k) && (!f64p(k)) && al_truthy(&(xa_air_l_fixnum_fits(k)))) {
                cons(xa_air_v_op_arg1(a0), (0 - k))
            } else {
                None
            }
        } } else { None }) }) });
        if (pair.is_none() ||
            (!numberp(tail(pair))) ||
            f64p(tail(pair)) ||
            (!al_truthy(&(xa_air_l_fixnum_fits(tail(pair)))))) {
            None
        } else {
            let prev = add_m.get(head(pair));
            if prev.is_none() {
                pair
            } else {
                let sum_2 = (tail(prev) + tail(pair));
                if al_truthy(&(xa_air_l_fixnum_fits(sum_2))) {
                    cons(head(prev), sum_2)
                } else {
                    pair
                }
            }
        }
    }
}

/// Folds `(l.loadx (type T) base (l.add x k) sc [d])` into `(l.loadx (type T) base x sc (d + k*sc))` when disp is 0..4095.
// local
fn xa_air_opt_l_idx_fold_loadx(ins: Val, args: Val, add_m: Val) -> Val {
    let n = xa_list_len(args);
    if ((n < 4) ||
        (n > 5) ||
        (!(al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-type")))) ||
        (!(al_eq(xa_air_v_op_tag(nth(2, args)), sym("var")))) ||
        (!(al_eq(xa_air_v_op_tag(nth(3, args)), sym("imm-i"))))) {
        None
    } else {
        let hit = add_m.get(xa_air_v_op_arg1(nth(2, args)));
        let sc = xa_air_v_op_arg1(nth(3, args));
        let d = (if (n == 4) { 0 } else { (if al_eq(xa_air_v_op_tag(nth(4, args)), sym("imm-i")) { xa_air_v_op_arg1(nth(4, args)) } else { None }) });
        if (hit.is_none() ||
            d.is_none() ||
            (!numberp(sc)) ||
            (!numberp(d)) ||
            f64p(d) ||
            (!((sc == 1) || (sc == 2) || (sc == 4) || (sc == 8)))) {
            None
        } else {
            let nd = (d + (tail(hit) * sc));
            if ((nd >= 0) && (nd <= 4095)) {
                xa_air_mk_inst(
                    xa_air_inst_dsts(ins),
                    "l.loadx",
                    vec![nth(0, args), nth(1, args), vec![sym("var"), head(hit)], nth(3, args), vec![sym("imm-i"), nd]],
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    xa_air_inst_attrs(ins)
                )
            } else {
                None
            }
        }
    }
}

/// Folds `(l.storex (type T) base (l.add x k) sc [d] val)` into `(l.storex (type T) base x sc (d + k*sc) val)`.
// local
fn xa_air_opt_l_idx_fold_storex(ins: Val, args: Val, add_m: Val) -> Val {
    let n = xa_list_len(args);
    if ((n < 5) ||
        (n > 6) ||
        (!(al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-type")))) ||
        (!(al_eq(xa_air_v_op_tag(nth(2, args)), sym("var")))) ||
        (!(al_eq(xa_air_v_op_tag(nth(3, args)), sym("imm-i"))))) {
        None
    } else {
        let hit = add_m.get(xa_air_v_op_arg1(nth(2, args)));
        let sc = xa_air_v_op_arg1(nth(3, args));
        let d = (if (n == 5) { 0 } else { (if al_eq(xa_air_v_op_tag(nth(4, args)), sym("imm-i")) { xa_air_v_op_arg1(nth(4, args)) } else { None }) });
        let vop = (if (n == 6) { nth(5, args) } else { nth(4, args) });
        if (hit.is_none() ||
            d.is_none() ||
            (!numberp(sc)) ||
            (!numberp(d)) ||
            f64p(d) ||
            (!((sc == 1) || (sc == 2) || (sc == 4) || (sc == 8)))) {
            None
        } else {
            let nd = (d + (tail(hit) * sc));
            if ((nd >= 0) && (nd <= 4095)) {
                xa_air_mk_inst(
                    None,
                    "l.storex",
                    vec![
                        nth(0, args),
                        nth(1, args),
                        vec![sym("var"), head(hit)],
                        nth(3, args),
                        vec![sym("imm-i"), nd],
                        vop
                    ],
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    xa_air_inst_attrs(ins)
                )
            } else {
                None
            }
        }
    }
}

/// Rewrites one block's indexed loads and stores without crossing any safepoint barrier.
// local
fn xa_air_opt_l_idx_insts(insts: Vec<Val>, i: i64, n: i64, add_m: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        cons((if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { insts }), chg)
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
        let args = xa_air_inst_args(ins);
        let attrs = xa_air_inst_attrs(ins);
        let dsts = xa_air_inst_dsts(ins);
        let rw = (if (add_m.len() == 0) { None } else { (if (op == "l.loadx") { xa_air_opt_l_idx_fold_loadx(ins, args, add_m) } else { (if (op == "l.storex") { xa_air_opt_l_idx_fold_storex(ins, args, add_m) } else { None }) }) });
        let ins1 = (if rw.is_none() { ins } else { rw });
        let chg1 = (if al_truthy(&(chg)) { chg } else { (!rw.is_none()) });
        let nacc = (if al_truthy(&(chg)) { cons(ins1, acc) } else { (if (!rw.is_none()) { cons(ins1, xa_air_opt_gvn_prefix(insts, 0, i, None)) } else { None }) });
        let nadd = (if ((op == "h.arena.exit") ||
            (al_truthy(&(xa_air_opt_gvn_barrier_p(op, attrs))) &&
                (!(al_truthy(&(xa_air_opt_gvn_store_only_p(op, attrs))))))) { HashMap::new() } else { (if (((op == "l.add") || (op == "l.sub")) &&
            pairp(dsts) &&
            tail(dsts).is_none() &&
            (xa_air_v_dst_type(head(dsts)) == "i64")) { {
            let e = xa_air_opt_l_idx_add_entry(op, args, add_m);
            if e.is_none() {
                add_m
            } else {
                map_put(add_m, xa_air_v_dst_name(head(dsts)), e)
            }
        } } else { add_m }) });
        xa_air_opt_l_idx_insts(insts, al_wrap((i + 1)), n, nadd, nacc, chg1)
    }
}

/// Applies `xa-air-opt-l-idx-insts` across blocks `b..nb-1`, returning `(blocks . changed)`.
// local
fn xa_air_opt_l_idx_blks(blocks: Vec<Val>, b: i64, nb: i64, acc: Val, chg: Val) -> Val {
    if (b >= nb) {
        cons((if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { blocks }), chg)
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let r = xa_air_opt_l_idx_insts(insts, 0, insts.len(), HashMap::new(), None, None);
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
        xa_air_opt_l_idx_blks(blocks, al_wrap((b + 1)), nb, cons(nblk, acc), (if al_truthy(&(chg)) { chg } else { tail(r) }))
    }
}

/// Post-loop `-O2` pass folding intra-block `(l.add x k)` offsets directly into `l.loadx`/`l.storex` displacements.
pub fn xa_air_opt_l_idx_disp_fn(fn_: Val) -> Val {
    if (!al_truthy(&(xa_air_opt_loop_enabled_p(fn_)))) {
        fn_
    } else {
        let blocks = xa_air_fn_blocks(fn_);
        let r = xa_air_opt_l_idx_blks(blocks, 0, blocks.len(), None, None);
        if (!al_truthy(&(tail(r)))) {
            fn_
        } else {
            xa_air_opt_dce_fn(xa_air_opt_rebuild_fn_bi(fn_, head(r), xa_air_fn_blkidx(fn_)))
        }
    }
}

/// True when `insts[i..n)` contains an overflow-checked arithmetic op (`l.add.ovf`, `l.sub.ovf`, `l.mul.ovf`).
// local
fn xa_air_opt_l_has_ovf_p(insts: Vec<Val>, i: i64, n: i64) -> Val {
    if (i >= n) {
        None
    } else {
        let op = xa_air_opt_licm_opstr(xa_air_inst_op(al_vec_ref(insts, i)));
        if ((op == "l.add.ovf") || (op == "l.sub.ovf") || (op == "l.mul.ovf")) {
            true
        } else {
            xa_air_opt_l_has_ovf_p(insts, al_wrap((i + 1)), n)
        }
    }
}

/// Canonical string representation of one scalar operand (`var` or `imm-i`) for intra-block CSE keys, else nil.
// local
fn xa_air_opt_l_ovf_op_str(opnd: Val) -> Val {
    let tg = xa_air_v_op_tag(opnd);
    if al_eq(tg, sym("var")) {
        concat("v:", xa_air_v_op_arg1(opnd))
    } else if al_eq(tg, sym("imm-i")) {
        concat("i:", xa_air_v_op_arg1(opnd).to_string())
    } else if al_eq(tg, sym("imm-type")) {
        concat("t:", xa_air_v_op_arg1(opnd).to_string())
    } else {
        None
    }
}

/// Lexicographic `a > b` over strings in pure Stage-0 Lisp for canonicalizing commutative CSE keys.
// local
fn xa_air_opt_l_ovf_str_gt_loop(a: String, b: String, i: i64, na: i64, nb: i64) -> bool {
    if (i >= na) {
        None
    } else if (i >= nb) {
        true
    } else {
        let ca = al_at(a, i);
        let cb = al_at(b, i);
        if (ca > cb) {
            true
        } else if (ca < cb) {
            None
        } else {
            xa_air_opt_l_ovf_str_gt_loop(a, b, al_wrap((i + 1)), na, nb)
        }
    }
}

/// Builds a canonical key for a 1- or 2-arg pure op, ordering commutative operands lexicographically.
// local
fn xa_air_opt_l_ovf_key(op: Val, args: Val, comm_p: Val) -> Val {
    if (!pairp(args)) {
        None
    } else if tail(args).is_none() {
        let s0 = xa_air_opt_l_ovf_op_str(head(args));
        if s0.is_none() {
            None
        } else {
            concat(op, "|", s0)
        }
    } else if tail(tail(args)).is_none() {
        let s0 = xa_air_opt_l_ovf_op_str(nth(0, args));
        let s1 = xa_air_opt_l_ovf_op_str(nth(1, args));
        if (s0.is_none() || s1.is_none()) {
            None
        } else if (al_truthy(&(comm_p)) &&
            al_truthy(&(xa_air_opt_l_ovf_str_gt_loop(s0, s1, 0, s0.len(), s1.len())))) {
            concat(op, "|", s1, "|", s0)
        } else {
            concat(op, "|", s0, "|", s1)
        }
    } else {
        None
    }
}

/// Merges two small variable sets (maps `v -> t`) up to cap 48 for `l.and`/`l.or` idempotence tracking.
// local
fn xa_air_opt_l_ovf_set_merge(ks: Val, m: Val, cap: Val) -> Val {
    if (ks.is_none() || (m.len() >= cap)) {
        m
    } else {
        xa_air_opt_l_ovf_set_merge(tail(ks), map_put(m, head(ks), true), cap)
    }
}

/// Returns the combined operand set of `(op va vb)` for associative/idempotent `l.and` or `l.or`.
// local
fn xa_air_opt_l_ovf_chain_set(va: Val, vb: Val, cm: Val) -> Val {
    let sa = cm.get(va);
    let sb = cm.get(vb);
    let m0 = map_put(map_put((if sa.is_none() { HashMap::new() } else { sa }), va, true), vb, true);
    if sb.is_none() {
        m0
    } else {
        xa_air_opt_l_ovf_set_merge(map_keys(sb), m0, 48)
    }
}

/// Checks whether `(l.and va vb)` or `(l.or va vb)` is redundant with an operand already folded into the chain.
// local
fn xa_air_opt_l_ovf_idemp(a0: Val, a1: Val, cm: Val) -> Val {
    if (al_eq(xa_air_v_op_tag(a0), sym("var")) && al_eq(xa_air_v_op_tag(a1), sym("var"))) {
        let va = xa_air_v_op_arg1(a0);
        let vb = xa_air_v_op_arg1(a1);
        let sa = cm.get(va);
        let sb = cm.get(vb);
        if (va == vb) {
            a0
        } else if ((!sa.is_none()) && sa.contains_key(vb)) {
            a0
        } else if ((!sb.is_none()) && sb.contains_key(va)) {
            a1
        } else {
            None
        }
    } else {
        None
    }
}

/// Classifies pure 1-result ops eligible for intra-block CSE alongside `*.ovf` dispatch deduplication.
// local
fn xa_air_opt_l_ovf_pure_comm(op: Val) -> Val {
    if ((op == "l.add") ||
        (op == "l.mul") ||
        (op == "l.and") ||
        (op == "l.or") ||
        (op == "l.eq") ||
        (op == "l.ne")) {
        sym("comm")
    } else if ((op == "l.zext") ||
        (op == "l.sub") ||
        (op == "l.lt") ||
        (op == "l.le") ||
        (op == "l.gt") ||
        (op == "l.ge") ||
        (op == "l.ult") ||
        (op == "l.ule") ||
        (op == "l.ugt") ||
        (op == "l.uge") ||
        (op == "l.sar") ||
        (op == "l.shl")) {
        sym("ord")
    } else {
        None
    }
}

/// Deduplicates 2-result `*.ovf`, 1-result pure ops, and redundant `l.and`/`l.or` chain ops inside one block.
// local
fn xa_air_opt_l_ovf_insts(insts: Vec<Val>, i: i64, n: i64, subst: Val, ovf_m: Val, pure_m: Val, and_m: Val, or_m: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![(if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { insts }), subst, chg]
    } else {
        let orig = al_vec_ref(insts, i);
        let ins = (if (subst.len() == 0) { orig } else { xa_air_opt_subst_inst(orig, subst) });
        let sub_chg = (!(al_eq(ins, orig)));
        let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
        let args = xa_air_inst_args(ins);
        let dsts = xa_air_inst_dsts(ins);
        let attrs = xa_air_inst_attrs(ins);
        let nacc_keep = (if al_truthy(&(chg)) { cons(ins, acc) } else { (if al_truthy(&(sub_chg)) { cons(ins, xa_air_opt_gvn_prefix(insts, 0, i, None)) } else { None }) });
        let chg_keep = (if al_truthy(&(chg)) { chg } else { sub_chg });
        if ((op == "h.arena.exit") ||
            (al_truthy(&(xa_air_opt_gvn_barrier_p(op, attrs))) &&
                (!(al_truthy(&(xa_air_opt_gvn_store_only_p(op, attrs))))))) {
            xa_air_opt_l_ovf_insts(insts, al_wrap((i + 1)), n, subst, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), nacc_keep, chg_keep)
        } else if (attrs.is_none() &&
            ((op == "l.add.ovf") || (op == "l.sub.ovf") || (op == "l.mul.ovf")) &&
            pairp(dsts) &&
            pairp(tail(dsts)) &&
            tail(tail(dsts)).is_none()) {
            let k = xa_air_opt_l_ovf_key(op, args, (!(op == "l.sub.ovf")));
            let hit = (if k.is_none() { None } else { ovf_m.get(k) });
            let d0 = xa_air_v_dst_name(nth(0, dsts));
            let d1 = xa_air_v_dst_name(nth(1, dsts));
            if (!hit.is_none()) {
                xa_air_opt_l_ovf_insts(insts, al_wrap((i + 1)), n, map_put(map_put(subst, d0, vec![sym("var"), head(hit)]), d1, vec![sym("var"), tail(hit)]), ovf_m, pure_m, and_m, or_m, (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) }), true)
            } else {
                xa_air_opt_l_ovf_insts(insts, al_wrap((i + 1)), n, subst, (if k.is_none() { ovf_m } else { map_put(ovf_m, k, cons(d0, d1)) }), pure_m, and_m, or_m, nacc_keep, chg_keep)
            }
        } else if (attrs.is_none() && pairp(dsts) && tail(dsts).is_none()) {
            let d0 = xa_air_v_dst_name(head(dsts));
            let is_and = ((op == "l.and") && (pairp(args) && pairp(tail(args))));
            let is_or = ((op == "l.or") && (pairp(args) && pairp(tail(args))));
            let idemp = (if al_truthy(&(is_and)) { xa_air_opt_l_ovf_idemp(nth(0, args), nth(1, args), and_m) } else { (if al_truthy(&(is_or)) { xa_air_opt_l_ovf_idemp(nth(0, args), nth(1, args), or_m) } else { None }) });
            let pk = (if (!idemp.is_none()) { None } else { xa_air_opt_l_ovf_pure_comm(op) });
            let k = (if pk.is_none() { None } else { xa_air_opt_l_ovf_key(op, args, al_eq(pk, sym("comm"))) });
            let hit = (if k.is_none() { None } else { pure_m.get(k) });
            if (!idemp.is_none()) {
                xa_air_opt_l_ovf_insts(insts, al_wrap((i + 1)), n, map_put(subst, d0, idemp), ovf_m, pure_m, and_m, or_m, (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) }), true)
            } else if (!hit.is_none()) {
                xa_air_opt_l_ovf_insts(insts, al_wrap((i + 1)), n, map_put(subst, d0, vec![sym("var"), hit]), ovf_m, pure_m, and_m, or_m, (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) }), true)
            } else {
                let npure = (if k.is_none() { pure_m } else { map_put(pure_m, k, d0) });
                let nand = if (al_truthy(&(is_and)) &&
                        al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) &&
                        al_eq(xa_air_v_op_tag(nth(1, args)), sym("var"))) {
                    map_put(and_m, d0, xa_air_opt_l_ovf_chain_set(xa_air_v_op_arg1(nth(0, args)), xa_air_v_op_arg1(nth(1, args)), and_m))
                } else {
                    and_m
                };
                let nor = if (al_truthy(&(is_or)) &&
                        al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) &&
                        al_eq(xa_air_v_op_tag(nth(1, args)), sym("var"))) {
                    map_put(or_m, d0, xa_air_opt_l_ovf_chain_set(xa_air_v_op_arg1(nth(0, args)), xa_air_v_op_arg1(nth(1, args)), or_m))
                } else {
                    or_m
                };
                xa_air_opt_l_ovf_insts(insts, al_wrap((i + 1)), n, subst, ovf_m, npure, nand, nor, nacc_keep, chg_keep)
            }
        } else {
            xa_air_opt_l_ovf_insts(insts, al_wrap((i + 1)), n, subst, ovf_m, pure_m, and_m, or_m, nacc_keep, chg_keep)
        }
    }
}

/// Walks blocks `b..nb-1`, running `xa-air-opt-l-ovf-insts` on any block that contains a `*.ovf` instruction.
// local
fn xa_air_opt_l_ovf_blks(blocks: Vec<Val>, b: i64, nb: i64, gsubst: Val, acc: Val, chg: Val) -> Val {
    if (b >= nb) {
        vec![(if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { blocks }), gsubst, chg]
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let ni = insts.len();
        if (!(al_truthy(&(xa_air_opt_l_has_ovf_p(insts, 0, ni))))) {
            xa_air_opt_l_ovf_blks(blocks, al_wrap((b + 1)), nb, gsubst, cons(blk, acc), chg)
        } else {
            let r = xa_air_opt_l_ovf_insts(insts, 0, ni, gsubst, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), None, None);
            let nsubst = nth(1, r);
            let term0 = xa_air_blk_term(blk);
            let nterm = (if (nsubst.len() == 0) { term0 } else { xa_air_opt_subst_term(term0, nsubst) });
            let bchg = al_or(nth(2, r), || (!(al_eq(nterm, term0))));
            let nblk = if al_truthy(&(bchg)) {
                xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    nth(0, r),
                    nterm,
                    xa_air_blk_attrs(blk)
                )
            } else {
                blk
            };
            xa_air_opt_l_ovf_blks(blocks, al_wrap((b + 1)), nb, nsubst, cons(nblk, acc), (if al_truthy(&(chg)) { chg } else { bchg }))
        }
    }
}

/// Post-loop `-O2` pass deduplicating 2-result `*.ovf` arithmetic and redundant `l.and`/`l.or` chains in dispatch blocks.
pub fn xa_air_opt_l_ovf_cse_fn(fn_: Val) -> Val {
    if (!al_truthy(&(xa_air_opt_loop_enabled_p(fn_)))) {
        fn_
    } else {
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        let r = xa_air_opt_l_ovf_blks(blocks, 0, nb, HashMap::new(), None, None);
        if (!(al_truthy(&(nth(2, r))))) {
            fn_
        } else {
            let b1 = nth(0, r);
            let gs = nth(1, r);
            let b2 = (if (gs.len() > 0) { xa_air_opt_apply_subst_blks(b1, 0, nb, gs, None) } else { b1 });
            xa_air_opt_dce_fn(xa_air_opt_rebuild_fn_bi(fn_, b2, xa_air_fn_blkidx(fn_)))
        }
    }
}

/// True when any block of `blocks[b..nb)` contains an `l.fcmp` instruction (fast gate for `xa-air-opt-l-fabs-fn`).
// local
fn xa_air_opt_l_fabs_has_fcmp_p(blocks: Vec<Val>, b: i64, nb: i64) -> Val {
    if (b >= nb) {
        None
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        if al_truthy(&(xa_air_opt_l_fabs_insts_fcmp_p(insts, 0, insts.len()))) {
            true
        } else {
            xa_air_opt_l_fabs_has_fcmp_p(blocks, al_wrap((b + 1)), nb)
        }
    }
}

/// True when `insts[i..n)` contains an `l.fcmp` instruction.
// local
fn xa_air_opt_l_fabs_insts_fcmp_p(insts: Vec<Val>, i: i64, n: i64) -> Val {
    if (i >= n) {
        None
    } else if (xa_air_opt_licm_opstr(xa_air_inst_op(al_vec_ref(insts, i))) == "l.fcmp") {
        true
    } else {
        xa_air_opt_l_fabs_insts_fcmp_p(insts, al_wrap((i + 1)), n)
    }
}

/// True when `op` is a `var` defined by `(l.bitcast (type f64) (i 0))` (exact IEEE-754 +0.0).
// local
fn xa_air_opt_l_fabs_zero_p(op: Val, valtbl: Val, blocks: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(op), sym("var")))) {
        None
    } else {
        let ins = xa_air_opt_l_kgf_def(xa_air_v_op_arg1(op), valtbl, blocks);
        if (!ins.is_none()) {
            if (xa_air_opt_licm_opstr(xa_air_inst_op(ins)) == "l.bitcast") {
                {
                    let as_ = xa_air_inst_args(ins);
                    (
                        pairp(as_) &&
                        (
                            pairp(tail(as_)) &&
                            (
                                tail(tail(as_)).is_none() &&
                                (
                                    al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) &&
                                    (
                                        ((xa_air_v_op_arg1(nth(0, as_))).to_string() == "f64") &&
                                        (al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) && (xa_air_v_op_arg1(nth(1, as_)) == 0))
                                    )
                                )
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
    }
}

/// Returns `(x-var z-var)` when `ins` is `(= (c b1) (l.fcmp (sym pred) (var x) (var z)))` with `z == +0.0`.
// local
fn xa_air_opt_l_fabs_match_cmp(ins: Val, pred: Val, valtbl: Val, blocks: Val) -> Val {
    if (ins.is_none() || (!(xa_air_opt_licm_opstr(xa_air_inst_op(ins)) == "l.fcmp"))) {
        None
    } else {
        let as_ = xa_air_inst_args(ins);
        if (pairp(as_) &&
            pairp(tail(as_)) &&
            pairp(tail(tail(as_))) &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-sym")) &&
            ((xa_air_v_op_arg1(nth(0, as_))).to_string() == pred) &&
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) &&
            al_truthy(&(xa_air_opt_l_fabs_zero_p(nth(2, as_), valtbl, blocks)))) {
            cons(xa_air_v_op_arg1(nth(1, as_)), xa_air_v_op_arg1(nth(2, as_)))
        } else {
            None
        }
    }
}

/// True when `ins` is `(= (nx f64) (l.fsub (var z) (var x)))`, returning `nx` or nil.
// local
fn xa_air_opt_l_fabs_fsub_dst(ins: Val, x: Val, z: Val) -> Val {
    if (ins.is_none() || (!(xa_air_opt_licm_opstr(xa_air_inst_op(ins)) == "l.fsub"))) {
        None
    } else {
        let as_ = xa_air_inst_args(ins);
        let ds = xa_air_inst_dsts(ins);
        if (pairp(ds) &&
            tail(ds).is_none() &&
            pairp(as_) &&
            pairp(tail(as_)) &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) &&
            (xa_air_v_op_arg1(nth(0, as_)) == z) &&
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) &&
            (xa_air_v_op_arg1(nth(1, as_)) == x)) {
            xa_air_v_dst_name(head(ds))
        } else {
            None
        }
    }
}

/// True when `ins` is `(= (nv val) (h.const nil))`, returning `nv` or nil.
// local
fn xa_air_opt_l_fabs_nil_dst(ins: Val) -> Val {
    if (ins.is_none() || (!(xa_air_opt_licm_opstr(xa_air_inst_op(ins)) == "h.const"))) {
        None
    } else {
        let as_ = xa_air_inst_args(ins);
        let ds = xa_air_inst_dsts(ins);
        if (pairp(ds) &&
            tail(ds).is_none() &&
            pairp(as_) &&
            al_eq(xa_air_v_op_tag(head(as_)), sym("imm-nil"))) {
            xa_air_v_dst_name(head(ds))
        } else {
            None
        }
    }
}

/// Returns index where `xs` equals `(var vx)` and `ys` equals `(var vy)` with all other elements equal, else -1.
// local
fn xa_air_opt_l_fabs_diff_pos(xs: Val, ys: Val, vx: Val, vy: Val, i: i64, pos: i64) -> i64 {
    if (xs.is_none() && ys.is_none()) {
        pos
    } else if (xs.is_none() || ys.is_none()) {
        -1
    } else if (head(xs) == head(ys)) {
        xa_air_opt_l_fabs_diff_pos(tail(xs), tail(ys), vx, vy, al_wrap((i + 1)), pos)
    } else if ((pos < 0) && (head(xs) == vec![sym("var"), vx]) && (head(ys) == vec![sym("var"), vy])) {
        xa_air_opt_l_fabs_diff_pos(tail(xs), tail(ys), vx, vy, al_wrap((i + 1)), i)
    } else {
        -1
    }
}

/// Replaces element `pos` of list `xs` with `nv`.
// local
fn xa_air_opt_l_fabs_set_nth(xs: Val, pos: i64, nv: Val, i: i64, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_l_fabs_set_nth(tail(xs), pos, nv, al_wrap((i + 1)), cons((if (i == pos) { nv } else { head(xs) }), acc))
    }
}

/// True when operand list `ops` references variable `vn` (directly, not inside blk-refs).
// local
fn xa_air_opt_l_fabs_ops_has_p(ops: Val, vn: Val) -> Val {
    if ops.is_none() {
        None
    } else if (al_eq(xa_air_v_op_tag(head(ops)), sym("var")) && (xa_air_v_op_arg1(head(ops)) == vn)) {
        true
    } else {
        xa_air_opt_l_fabs_ops_has_p(tail(ops), vn)
    }
}

/// Collects target block parameter names that receive `vn` across `blk-ref` args in `ops`, or `'bad` on non-f64/other use.
// local
fn xa_air_opt_l_fabs_bref_targets(bargs: Val, params: Val, vn: Val, acc: Val) -> Val {
    if (bargs.is_none() || params.is_none()) {
        acc
    } else if (al_eq(xa_air_v_op_tag(head(bargs)), sym("var")) && (xa_air_v_op_arg1(head(bargs)) == vn)) {
        if (xa_air_v_param_type(head(params)) == "f64") {
            xa_air_opt_l_fabs_bref_targets(tail(bargs), tail(params), vn, cons(xa_air_v_param_name(head(params)), acc))
        } else {
            sym("bad")
        }
    } else {
        xa_air_opt_l_fabs_bref_targets(tail(bargs), tail(params), vn, acc)
    }
}

/// Walks `insts[i..n)` checking that every use of `vn` is an `l.fcmp` instruction.
// local
fn xa_air_opt_l_fabs_insts_fcmp_only_p(insts: Vec<Val>, i: i64, n: i64, vn: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
        if (al_truthy(&(xa_air_opt_l_fabs_ops_has_p(xa_air_inst_args(ins), vn))) && (!(op == "l.fcmp"))) {
            None
        } else {
            xa_air_opt_l_fabs_insts_fcmp_only_p(insts, al_wrap((i + 1)), n, vn)
        }
    }
}

/// Checks terminator uses of `vn` in block `blk`, pushing receiving `f64` block params onto `wl`, or returning `'bad`.
// local
fn xa_air_opt_l_fabs_term_flow(term: Val, vn: Val, blocks: Val, blkidx: Val, wl: Val) -> Val {
    if term.is_none() {
        wl
    } else {
        let op = xa_air_opt_licm_opstr(xa_air_term_op(term));
        let args = xa_air_term_args(term);
        if ((op == "jump") || (op == "br")) {
            xa_air_opt_l_fabs_term_brefs(args, vn, blocks, blkidx, wl)
        } else if al_truthy(&(xa_air_opt_licm_str_in_p(vn, xa_air_opt_licm_term_vars(args, None)))) {
            sym("bad")
        } else {
            wl
        }
    }
}

/// Walks `blk-ref` operands of a `jump`/`br` terminator collecting `f64` params receiving `vn`.
// local
fn xa_air_opt_l_fabs_term_brefs(args: Val, vn: Val, blocks: Val, blkidx: Val, wl: Val) -> Val {
    if args.is_none() {
        wl
    } else if al_eq(xa_air_v_op_tag(head(args)), sym("blk-ref")) {
        let tid = blkidx.get(xa_air_v_op_arg1(head(args)));
        let tblk = (if tid.is_none() { None } else { al_vec_ref(blocks, tid) });
        let r = if tblk.is_none() {
            sym("bad")
        } else {
            xa_air_opt_l_fabs_bref_targets(xa_air_v_op_arg2(head(args)), xa_air_blk_params(tblk), vn, wl)
        };
        if al_eq(r, sym("bad")) {
            sym("bad")
        } else {
            xa_air_opt_l_fabs_term_brefs(tail(args), vn, blocks, blkidx, r)
        }
    } else if (al_eq(xa_air_v_op_tag(head(args)), sym("var")) && (xa_air_v_op_arg1(head(args)) == vn)) {
        sym("bad")
    } else {
        xa_air_opt_l_fabs_term_brefs(tail(args), vn, blocks, blkidx, wl)
    }
}

/// Scans all blocks `b..nb-1` checking that `vn` only feeds `l.fcmp` and `f64` block params (returning new `wl` or `'bad`).
// local
fn xa_air_opt_l_fabs_scan_one(blocks: Vec<Val>, b: i64, nb: i64, blkidx: Val, vn: Val, wl: Val) -> Val {
    if (b >= nb) {
        wl
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        if (!(al_truthy(&(xa_air_opt_l_fabs_insts_fcmp_only_p(insts, 0, insts.len(), vn))))) {
            sym("bad")
        } else {
            let wl1 = xa_air_opt_l_fabs_term_flow(xa_air_blk_term(blk), vn, blocks, blkidx, wl);
            if al_eq(wl1, sym("bad")) {
                sym("bad")
            } else {
                xa_air_opt_l_fabs_scan_one(blocks, al_wrap((b + 1)), nb, blkidx, vn, wl1)
            }
        }
    }
}

/// True when `vn` (and every `f64` block parameter it flows into) is ONLY ever used by `l.fcmp` (bit-exact for -0.0 & -NaN).
// local
fn xa_air_opt_l_fabs_fcmp_only_p(wl: Val, seen: Val, blocks: Val, blkidx: Val, fuel: i64) -> Val {
    if wl.is_none() {
        true
    } else if (fuel <= 0) {
        None
    } else if seen.contains_key(head(wl)) {
        xa_air_opt_l_fabs_fcmp_only_p(tail(wl), seen, blocks, blkidx, fuel)
    } else {
        let r = xa_air_opt_l_fabs_scan_one(blocks, 0, blocks.len(), blkidx, head(wl), tail(wl));
        if al_eq(r, sym("bad")) {
            None
        } else {
            xa_air_opt_l_fabs_fcmp_only_p(r, map_put(seen, head(wl), true), blocks, blkidx, al_wrap((fuel - 1)))
        }
    }
}

/// True when `cvar` in `blk` is an ordered `l.fcmp` (`olt`/`ole`/`ogt`/`oge`/`oeq`) involving `vn` (so NaN is always false).
// local
fn xa_air_opt_l_fabs_ord_cmp_p(blk: Val, cvar: Val, vn: Val) -> Val {
    let insts = xa_air_blk_insts(blk);
    let ci = xa_air_opt_l_fmm_def(insts, al_wrap((insts.len() - 1)), cvar);
    if (ci.is_none() || (!(xa_air_opt_licm_opstr(xa_air_inst_op(ci)) == "l.fcmp"))) {
        None
    } else {
        let as_ = xa_air_inst_args(ci);
        let pr = if (pairp(as_) && al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-sym"))) {
            (xa_air_v_op_arg1(nth(0, as_))).to_string()
        } else {
            ""
        };
        (
            ((pr == "ogt") || ((pr == "oge") || ((pr == "olt") || ((pr == "ole") || (pr == "oeq"))))) &&
            ((nth(1, as_) == vec![sym("var"), vn]) || (nth(2, as_) == vec![sym("var"), vn]))
        )
    }
}

/// True when every use of `vn` in blocks `b..nb-1` is `l.fcmp` or on the TRUE arm of an ordered `l.fcmp` of `vn`
/// (so a `-NaN` value can never escape `vn`, making Pattern B exact 3-arm `f64-abs` bit-identical to sign-bit clear).
// local
fn xa_air_opt_l_fabs_no_nan_blks_p(blocks: Vec<Val>, b: i64, nb: i64, vn: Val) -> Val {
    if (b >= nb) {
        true
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let term = xa_air_blk_term(blk);
        if (!(al_truthy(&(xa_air_opt_l_fabs_insts_fcmp_only_p(insts, 0, insts.len(), vn))))) {
            None
        } else {
            let op = (if term.is_none() { "" } else { xa_air_opt_licm_opstr(xa_air_term_op(term)) });
            let as_ = (if term.is_none() { None } else { xa_air_term_args(term) });
            let ok = (if term.is_none() { true } else { (if ((op == "br") &&
                (xa_list_len(as_) == 3) &&
                al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) &&
                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("blk-ref")) &&
                al_eq(xa_air_v_op_tag(nth(2, as_)), sym("blk-ref"))) { {
                let in_t = xa_air_opt_l_fabs_ops_has_p(xa_air_v_op_arg2(nth(1, as_)), vn);
                let in_f = xa_air_opt_l_fabs_ops_has_p(xa_air_v_op_arg2(nth(2, as_)), vn);
                if (!al_truthy(&(in_f))) {
                    if (!al_truthy(&(in_t))) {
                        true
                    } else {
                        xa_air_opt_l_fabs_ord_cmp_p(blk, xa_air_v_op_arg1(nth(0, as_)), vn)
                    }
                } else {
                    None
                }
            } } else { (!(al_truthy(&(xa_air_opt_licm_str_in_p(vn, xa_air_opt_licm_term_vars(as_, None)))))) }) });
            if al_truthy(&(ok)) {
                xa_air_opt_l_fabs_no_nan_blks_p(blocks, al_wrap((b + 1)), nb, vn)
            } else {
                None
            }
        }
    }
}

/// True when `b1` is the exact 3-inst f64-boxing return block: `(l.alloc 16 4312)`, `(l.store f64 p 8 f)`, `(l.tag p 5)`, `(ret r)`.
// local
fn xa_air_opt_l_fabs_box_ret_p(b1: Val) -> Val {
    let ins = xa_air_blk_insts(b1);
    let tm = xa_air_blk_term(b1);
    if (!((ins.len() == 3) && (!tm.is_none()) && (xa_air_opt_licm_opstr(xa_air_term_op(tm)) == "ret"))) {
        None
    } else {
        let i0 = ins[0];
        let i1 = ins[1];
        let i2 = ins[2];
        let p0 = xa_air_sroa_dst1(i0);
        let r2 = xa_air_sroa_dst1(i2);
        if (!p0.is_none()) {
            if (!r2.is_none()) {
                if (xa_air_opt_licm_opstr(xa_air_inst_op(i0)) == "l.alloc") {
                    if (xa_air_inst_args(i0) == vec![vec![sym("imm-i"), 16], vec![sym("imm-i"), 4312]]) {
                        if (xa_air_opt_licm_opstr(xa_air_inst_op(i1)) == "l.store") {
                            if al_truthy(&({
                                    let a1 = xa_air_inst_args(i1);
                                    (
                                        (xa_list_len(a1) == 4) &&
                                        (
                                            al_eq(xa_air_v_op_tag(nth(0, a1)), sym("imm-type")) &&
                                            (
                                                ((xa_air_v_op_arg1(nth(0, a1))).to_string() == "f64") &&
                                                ((nth(1, a1) == vec![sym("var"), p0]) && (nth(2, a1) == vec![sym("imm-i"), 8]))
                                            )
                                        )
                                    )
                                })) {
                                (
                                    (xa_air_opt_licm_opstr(xa_air_inst_op(i2)) == "l.tag") &&
                                    (
                                        (xa_air_inst_args(i2) == vec![vec![sym("var"), p0], vec![sym("imm-i"), 5]]) &&
                                        (xa_air_term_args(tm) == vec![vec![sym("var"), r2]])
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
    }
}

/// True when `blk` is a shadow-box nil-check block: `(= (w i64) (l.val.bits sb))`, `(= (k b1) (l.eq w (i 7)))`,
/// `(br k box_b ret_b)` where `box_b` boxes the companion f64 and returns it and `ret_b` returns `sb`.
// local
fn xa_air_opt_l_fabs_nil_check_blk_p(blk: Val, sb: Val, blocks: Val, blkidx: Val) -> Val {
    let insts = xa_air_blk_insts(blk);
    let ni = insts.len();
    let term = xa_air_blk_term(blk);
    if (!((ni == 2) && (!term.is_none()) && (xa_air_opt_licm_opstr(xa_air_term_op(term)) == "br"))) {
        None
    } else {
        let i0 = insts[0];
        let i1 = insts[1];
        let d0 = xa_air_sroa_dst1(i0);
        let d1 = xa_air_sroa_dst1(i1);
        let ta = xa_air_term_args(term);
        let t1 = if ((xa_list_len(ta) == 3) && al_eq(xa_air_v_op_tag(nth(1, ta)), sym("blk-ref"))) {
            blkidx.get(xa_air_v_op_arg1(nth(1, ta)))
        } else {
            None
        };
        let t2 = if ((xa_list_len(ta) == 3) && al_eq(xa_air_v_op_tag(nth(2, ta)), sym("blk-ref"))) {
            blkidx.get(xa_air_v_op_arg1(nth(2, ta)))
        } else {
            None
        };
        if (xa_air_opt_licm_opstr(xa_air_inst_op(i0)) == "l.val.bits") {
            if (xa_air_inst_args(i0) == vec![vec![sym("var"), sb]]) {
                if (xa_air_opt_licm_opstr(xa_air_inst_op(i1)) == "l.eq") {
                    if (xa_air_inst_args(i1) == vec![vec![sym("var"), d0], vec![sym("imm-i"), 7]]) {
                        if (nth(0, ta) == vec![sym("var"), d1]) {
                            if (!t1.is_none()) {
                                if (!t2.is_none()) {
                                    {
                                        let b1 = al_vec_ref(blocks, t1);
                                        let b2 = al_vec_ref(blocks, t2);
                                        let tm2 = xa_air_blk_term(b2);
                                        if (xa_air_blk_insts(b2).len() == 0) {
                                            if (!tm2.is_none()) {
                                                if (xa_air_opt_licm_opstr(xa_air_term_op(tm2)) == "ret") {
                                                    if (xa_air_term_args(tm2) == vec![vec![sym("var"), sb]]) {
                                                        xa_air_opt_l_fabs_box_ret_p(b1)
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
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// True when `blk` is a bare `(ret sb)` block entered solely as the non-nil return arm of a verified nil-check block.
// local
fn xa_air_opt_l_fabs_sb_ret_blk_p(blk: Val, sb: Val, blocks: Val, blkidx: Val) -> Val {
    let tm = xa_air_blk_term(blk);
    if (xa_air_blk_insts(blk).len() == 0) {
        if (!tm.is_none()) {
            if (xa_air_opt_licm_opstr(xa_air_term_op(tm)) == "ret") {
                if (xa_air_term_args(tm) == vec![vec![sym("var"), sb]]) {
                    xa_air_opt_l_fabs_any_nil_check_for_p(blocks, 0, blocks.len(), xa_air_blk_name(blk), sb, blkidx)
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

/// True when some block in `blocks[b..nb)` is a verified shadow-box nil-check for `sb` targeting `rname` on false.
// local
fn xa_air_opt_l_fabs_any_nil_check_for_p(blocks: Vec<Val>, b: i64, nb: i64, rname: Val, sb: Val, blkidx: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let blk = al_vec_ref(blocks, b);
        let tm = xa_air_blk_term(blk);
        let ta = if ((!tm.is_none()) && (xa_air_opt_licm_opstr(xa_air_term_op(tm)) == "br")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        if ((xa_list_len(ta) == 3) &&
            al_eq(xa_air_v_op_tag(nth(2, ta)), sym("blk-ref")) &&
            (xa_air_v_op_arg1(nth(2, ta)) == rname) &&
            al_truthy(&(xa_air_opt_l_fabs_nil_check_blk_p(blk, sb, blocks, blkidx)))) {
            true
        } else {
            xa_air_opt_l_fabs_any_nil_check_for_p(blocks, al_wrap((b + 1)), nb, rname, sb, blkidx)
        }
    }
}

/// Collects `val` block params receiving `sb` across `blk-ref`s, returning `'bad` on any other use.
// local
fn xa_air_opt_l_fabs_sb_scan(blocks: Vec<Val>, b: i64, nb: i64, blkidx: Val, sb: Val, wl: Val) -> Val {
    if (b >= nb) {
        wl
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let ni = insts.len();
        let used_i = xa_air_opt_l_fabs_insts_has_p(insts, 0, ni, sb);
        if (al_truthy(&(used_i)) &&
            (!(al_truthy(&(xa_air_opt_l_fabs_nil_check_blk_p(blk, sb, blocks, blkidx)))))) {
            sym("bad")
        } else if al_truthy(&(used_i)) {
            xa_air_opt_l_fabs_sb_scan(blocks, al_wrap((b + 1)), nb, blkidx, sb, wl)
        } else if al_truthy(&(xa_air_opt_l_fabs_sb_ret_blk_p(blk, sb, blocks, blkidx))) {
            xa_air_opt_l_fabs_sb_scan(blocks, al_wrap((b + 1)), nb, blkidx, sb, wl)
        } else {
            let term = xa_air_blk_term(blk);
            let op = (if term.is_none() { "" } else { xa_air_opt_licm_opstr(xa_air_term_op(term)) });
            let as_ = (if term.is_none() { None } else { xa_air_term_args(term) });
            if (term.is_none() || (op == "jump") || (op == "br")) {
                let wl1 = xa_air_opt_l_fabs_sb_brefs(as_, sb, blocks, blkidx, wl);
                if al_eq(wl1, sym("bad")) {
                    sym("bad")
                } else {
                    xa_air_opt_l_fabs_sb_scan(blocks, al_wrap((b + 1)), nb, blkidx, sb, wl1)
                }
            } else if al_truthy(&(xa_air_opt_licm_str_in_p(sb, xa_air_opt_licm_term_vars(as_, None)))) {
                sym("bad")
            } else {
                xa_air_opt_l_fabs_sb_scan(blocks, al_wrap((b + 1)), nb, blkidx, sb, wl)
            }
        }
    }
}

/// True when any instruction in `insts[i..n)` reads `vn`.
// local
fn xa_air_opt_l_fabs_insts_has_p(insts: Vec<Val>, i: i64, n: i64, vn: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&(xa_air_opt_l_fabs_ops_has_p(xa_air_inst_args(al_vec_ref(insts, i)), vn))) {
        true
    } else {
        xa_air_opt_l_fabs_insts_has_p(insts, al_wrap((i + 1)), n, vn)
    }
}

/// Collects `val` block params receiving `sb` across `blk-ref` operands.
// local
fn xa_air_opt_l_fabs_sb_brefs(args: Val, sb: Val, blocks: Val, blkidx: Val, wl: Val) -> Val {
    if args.is_none() {
        wl
    } else if al_eq(xa_air_v_op_tag(head(args)), sym("blk-ref")) {
        let tid = blkidx.get(xa_air_v_op_arg1(head(args)));
        let tblk = (if tid.is_none() { None } else { al_vec_ref(blocks, tid) });
        let r = if tblk.is_none() {
            sym("bad")
        } else {
            xa_air_opt_l_fabs_sb_params(xa_air_v_op_arg2(head(args)), xa_air_blk_params(tblk), sb, wl)
        };
        if al_eq(r, sym("bad")) {
            sym("bad")
        } else {
            xa_air_opt_l_fabs_sb_brefs(tail(args), sb, blocks, blkidx, r)
        }
    } else if (al_eq(xa_air_v_op_tag(head(args)), sym("var")) && (xa_air_v_op_arg1(head(args)) == sb)) {
        sym("bad")
    } else {
        xa_air_opt_l_fabs_sb_brefs(tail(args), sb, blocks, blkidx, wl)
    }
}

/// Collects `val` params receiving `sb` in one edge argument list.
// local
fn xa_air_opt_l_fabs_sb_params(bargs: Val, params: Val, sb: Val, wl: Val) -> Val {
    if (bargs.is_none() || params.is_none()) {
        wl
    } else if (al_eq(xa_air_v_op_tag(head(bargs)), sym("var")) && (xa_air_v_op_arg1(head(bargs)) == sb)) {
        if (xa_air_v_param_type(head(params)) == "val") {
            xa_air_opt_l_fabs_sb_params(tail(bargs), tail(params), sb, cons(xa_air_v_param_name(head(params)), wl))
        } else {
            sym("bad")
        }
    } else {
        xa_air_opt_l_fabs_sb_params(tail(bargs), tail(params), sb, wl)
    }
}

/// True when `sb` is strictly a shadow-box `val` phi only checked against `nil` before boxing on exit.
// local
fn xa_air_opt_l_fabs_shadow_nil_p(wl: Val, seen: Val, blocks: Val, blkidx: Val, fuel: i64) -> Val {
    if wl.is_none() {
        true
    } else if (fuel <= 0) {
        None
    } else if seen.contains_key(head(wl)) {
        xa_air_opt_l_fabs_shadow_nil_p(tail(wl), seen, blocks, blkidx, fuel)
    } else {
        let r = xa_air_opt_l_fabs_sb_scan(blocks, 0, blocks.len(), blkidx, head(wl), tail(wl));
        if al_eq(r, sym("bad")) {
            None
        } else {
            xa_air_opt_l_fabs_shadow_nil_p(r, map_put(seen, head(wl), true), blocks, blkidx, al_wrap((fuel - 1)))
        }
    }
}

/// Matches Pattern A (2-arm `x < 0 ? 0 - x : x` with `fcmp`-only uses) or Pattern B (3-arm exact `f64-abs` with
/// no-NaN-escape uses and optional shadow-box nil param) on block `blk`; returns `(kind x jname args pos)` or nil.
// local
fn xa_air_opt_l_fabs_match(blk: Val, blocks: Val, blkidx: Val, valtbl: Val, pred_cnt: Val) -> Val {
    let term = xa_air_blk_term(blk);
    let ta = if ((!term.is_none()) && (xa_air_opt_licm_opstr(xa_air_term_op(term)) == "br")) {
        xa_air_term_args(term)
    } else {
        None
    };
    let cvar = if ((xa_list_len(ta) == 3) &&
            al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(1, ta)), sym("blk-ref")) &&
            al_eq(xa_air_v_op_tag(nth(2, ta)), sym("blk-ref"))) {
        xa_air_v_op_arg1(nth(0, ta))
    } else {
        None
    };
    let insts = xa_air_blk_insts(blk);
    let ci = if cvar.is_none() {
        None
    } else {
        xa_air_opt_l_fmm_def(insts, al_wrap((insts.len() - 1)), cvar)
    };
    let xz = xa_air_opt_l_fabs_match_cmp(ci, "olt", valtbl, blocks);
    let tref = (if xz.is_none() { None } else { nth(1, ta) });
    let fref = (if xz.is_none() { None } else { nth(2, ta) });
    let tid = if ((!tref.is_none()) && xa_air_v_op_arg2(tref).is_none()) {
        blkidx.get(xa_air_v_op_arg1(tref))
    } else {
        None
    };
    let tblk = if ((!tid.is_none()) &&
            (!(tid == xa_air_blk_id(blk))) &&
            (pred_cnt.get(tid) == 1) &&
            (xa_air_blk_params(al_vec_ref(blocks, tid))).is_none()) {
        al_vec_ref(blocks, tid)
    } else {
        None
    };
    if tblk.is_none() {
        None
    } else {
        let x = head(xz);
        let z = tail(xz);
        let tins = xa_air_blk_insts(tblk);
        let tni = tins.len();
        let ttm = xa_air_blk_term(tblk);
        let tjump = (
            (!ttm.is_none()) &&
            (
                (xa_air_opt_licm_opstr(xa_air_term_op(ttm)) == "jump") &&
                (
                    pairp(xa_air_term_args(ttm)) &&
                    al_eq(xa_air_v_op_tag(head(xa_air_term_args(ttm))), sym("blk-ref"))
                )
            )
        );
        let tjref = (if al_truthy(&(tjump)) { head(xa_air_term_args(ttm)) } else { None });
        let nx = if (al_truthy(&(tjump)) && (tni >= 1) && (tni <= 2)) {
            xa_air_opt_l_fabs_fsub_dst(tins[0], x, z)
        } else {
            None
        };
        if nx.is_none() {
            None
        } else if ((tni == 1) && (xa_air_v_op_arg1(tjref) == xa_air_v_op_arg1(fref))) {
            let pos = xa_air_opt_l_fabs_diff_pos(xa_air_v_op_arg2(tjref), xa_air_v_op_arg2(fref), nx, x, 0, -1);
            let jid = (if (pos >= 0) { blkidx.get(xa_air_v_op_arg1(tjref)) } else { None });
            let jp = (if jid.is_none() { None } else { nth(pos, xa_air_blk_params(al_vec_ref(blocks, jid))) });
            if ((!jp.is_none()) &&
                (xa_air_v_param_type(jp) == "f64") &&
                al_truthy(&(xa_air_opt_l_fabs_fcmp_only_p(vec![xa_air_v_param_name(jp)], HashMap::new(), blocks, blkidx, 64)))) {
                vec![sym("a"), x, xa_air_v_op_arg1(tjref), xa_air_v_op_arg2(fref), pos]
            } else {
                None
            }
        } else if xa_air_v_op_arg2(fref).is_none() {
            xa_air_opt_l_fabs_match_b(xa_air_blk_id(blk), tid, x, z, nx, tins, tni, tjref, fref, blocks, blkidx, valtbl, pred_cnt)
        } else {
            None
        }
    }
}

/// True when `zblk`'s 1-inst shadow-box value `zb` is either `(h.const nil)` or `(h.const (data f64_...))`.
// local
fn xa_air_opt_l_fabs_zbox_ok_p(zblk: Val, zargs: Val) -> Val {
    if (!(pairp(zargs) &&
        pairp(tail(zargs)) &&
        tail(tail(zargs)).is_none() &&
        al_eq(xa_air_v_op_tag(nth(1, zargs)), sym("var")))) {
        None
    } else {
        let zins = xa_air_blk_insts(zblk);
        let zni = zins.len();
        let zbv = xa_air_v_op_arg1(nth(1, zargs));
        if (!(zni == 1)) {
            None
        } else {
            let i0 = zins[0];
            let as_ = xa_air_inst_args(i0);
            if (xa_air_sroa_dst1(i0) == zbv) {
                if (xa_air_opt_licm_opstr(xa_air_inst_op(i0)) == "h.const") {
                    if pairp(as_) {
                        if al_eq(xa_air_v_op_tag(head(as_)), sym("imm-nil")) {
                            true
                        } else {
                            if al_eq(xa_air_v_op_tag(head(as_)), sym("imm-data")) {
                                string_eq_at(xa_air_v_op_arg1(head(as_)).to_string(), 0, "f64_")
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
        }
    }
}

/// Matches Pattern B (`els_blk` testing `x == 0.0` -> `zero_blk` -> `J`) and checks NaN non-escape + shadow box.
// local
fn xa_air_opt_l_fabs_match_b(bid: i64, tid: i64, x: Val, z: Val, nx: Val, tins: Vec<Val>, tni: i64, tjref: Val, fref: Val, blocks: Val, blkidx: Val, valtbl: Val, pred_cnt: Val) -> Val {
    let fid = blkidx.get(xa_air_v_op_arg1(fref));
    let fblk = if ((!fid.is_none()) &&
            (!(fid == bid)) &&
            (!(fid == tid)) &&
            (pred_cnt.get(fid) == 1) &&
            (xa_air_blk_params(al_vec_ref(blocks, fid))).is_none()) {
        al_vec_ref(blocks, fid)
    } else {
        None
    };
    let fins = (if fblk.is_none() { None } else { xa_air_blk_insts(fblk) });
    let fni = (if fins.is_none() { 0 } else { fins.len() });
    let ftm = (if fblk.is_none() { None } else { xa_air_blk_term(fblk) });
    let fta = if ((!ftm.is_none()) && (xa_air_opt_licm_opstr(xa_air_term_op(ftm)) == "br")) {
        xa_air_term_args(ftm)
    } else {
        None
    };
    let eq_xz = if ((fni >= 1) &&
            (fni <= 2) &&
            (xa_list_len(fta) == 3) &&
            al_eq(xa_air_v_op_tag(nth(0, fta)), sym("var"))) {
        xa_air_opt_l_fabs_match_cmp(fins[0], "oeq", valtbl, blocks)
    } else {
        None
    };
    let c2v = (if eq_xz.is_none() { None } else { xa_air_sroa_dst1(fins[0]) });
    let zref = if ((!c2v.is_none()) &&
            (xa_air_v_op_arg1(nth(0, fta)) == c2v) &&
            (head(eq_xz) == x) &&
            (tail(eq_xz) == z) &&
            al_eq(xa_air_v_op_tag(nth(1, fta)), sym("blk-ref")) &&
            (xa_air_v_op_arg2(nth(1, fta))).is_none() &&
            al_eq(xa_air_v_op_tag(nth(2, fta)), sym("blk-ref"))) {
        nth(1, fta)
    } else {
        None
    };
    let jnm = xa_air_v_op_arg1(tjref);
    let zid = if ((!zref.is_none()) && (xa_air_v_op_arg1(nth(2, fta)) == jnm)) {
        blkidx.get(xa_air_v_op_arg1(zref))
    } else {
        None
    };
    let zblk = if ((!zid.is_none()) &&
            (!(zid == bid)) &&
            (!(zid == tid)) &&
            (!(zid == fid)) &&
            (pred_cnt.get(zid) == 1) &&
            (xa_air_blk_params(al_vec_ref(blocks, zid))).is_none()) {
        al_vec_ref(blocks, zid)
    } else {
        None
    };
    let ztm = (if zblk.is_none() { None } else { xa_air_blk_term(zblk) });
    let zjref = if ((!ztm.is_none()) &&
            (xa_air_opt_licm_opstr(xa_air_term_op(ztm)) == "jump") &&
            pairp(xa_air_term_args(ztm)) &&
            al_eq(xa_air_v_op_tag(head(xa_air_term_args(ztm))), sym("blk-ref"))) {
        head(xa_air_term_args(ztm))
    } else {
        None
    };
    let jid = (if ((!zjref.is_none()) && (xa_air_v_op_arg1(zjref) == jnm)) { blkidx.get(jnm) } else { None });
    let jps = (if jid.is_none() { None } else { xa_air_blk_params(al_vec_ref(blocks, jid)) });
    if jps.is_none() {
        None
    } else if ((tni == 1) &&
        (fni == 1) &&
        (xa_air_blk_insts(zblk).len() == 0) &&
        (xa_list_len(jps) == 1) &&
        (xa_air_v_param_type(head(jps)) == "f64") &&
        (xa_air_v_op_arg2(tjref) == vec![vec![sym("var"), nx]]) &&
        (xa_air_v_op_arg2(nth(2, fta)) == vec![vec![sym("var"), x]]) &&
        (xa_air_v_op_arg2(zjref) == vec![vec![sym("var"), z]]) &&
        al_truthy(&(xa_air_opt_l_fabs_no_nan_blks_p(blocks, 0, blocks.len(), xa_air_v_param_name(head(jps)))))) {
        vec![sym("b1"), x, jnm, None, 0]
    } else if ((tni == 2) &&
        (fni == 2) &&
        (xa_air_blk_insts(zblk).len() == 1) &&
        (xa_list_len(jps) == 2) &&
        (xa_air_v_param_type(nth(0, jps)) == "f64") &&
        (xa_air_v_param_type(nth(1, jps)) == "val") &&
        al_truthy(&({
            let tn = xa_air_opt_l_fabs_nil_dst(tins[1]);
            let fn_ = xa_air_opt_l_fabs_nil_dst(fins[1]);
            if (!tn.is_none()) {
                if (!fn_.is_none()) {
                    if (xa_air_v_op_arg2(tjref) == vec![vec![sym("var"), nx], vec![sym("var"), tn]]) {
                        if (xa_air_v_op_arg2(nth(2, fta)) == vec![vec![sym("var"), x], vec![sym("var"), fn_]]) {
                            if pairp(xa_air_v_op_arg2(zjref)) {
                                if (head(xa_air_v_op_arg2(zjref)) == vec![sym("var"), z]) {
                                    xa_air_opt_l_fabs_zbox_ok_p(zblk, xa_air_v_op_arg2(zjref))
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
        })) &&
        al_truthy(&(xa_air_opt_l_fabs_no_nan_blks_p(blocks, 0, blocks.len(), xa_air_v_param_name(nth(0, jps))))) &&
        al_truthy(&(xa_air_opt_l_fabs_shadow_nil_p(vec![xa_air_v_param_name(nth(1, jps))], HashMap::new(), blocks, blkidx, 64)))) {
        vec![sym("b2"), x, jnm, None, 0]
    } else {
        None
    }
}

/// Emits branchless sign-bit clear (`l.bitcast i64`, `l.and 0x7fffffffffffffff`, `l.bitcast f64`) on block `blk`.
// local
fn xa_air_opt_l_fabs_rewrite(blk: Val, m: Val, valtbl: Val, taken: Val) -> Val {
    let kind = nth(0, m);
    let x = nth(1, m);
    let jnm = nth(2, m);
    let vi = xa_air_opt_licm_fresh("fa_i", "_", 0, valtbl, taken);
    let t1 = map_put(taken, vi, true);
    let va = xa_air_opt_licm_fresh("fa_a", "_", 0, valtbl, t1);
    let t2 = map_put(t1, va, true);
    let vr = xa_air_opt_licm_fresh("fa_r", "_", 0, valtbl, t2);
    let t3 = map_put(t2, vr, true);
    let vn = (if al_eq(kind, sym("b2")) { xa_air_opt_licm_fresh("fa_n", "_", 0, valtbl, t3) } else { None });
    let t4 = (if vn.is_none() { t3 } else { map_put(t3, vn, true) });
    let i1 = xa_air_mk_inst(
        vec![vec![vi, "i64"]],
        "l.bitcast",
        vec![vec![sym("imm-type"), "i64"], vec![sym("var"), x]],
        None,
        None,
        None
    );
    let i2 = xa_air_mk_inst(
        vec![vec![va, "i64"]],
        "l.and",
        vec![vec![sym("var"), vi], vec![sym("imm-i"), 9223372036854775807]],
        None,
        None,
        None
    );
    let i3 = xa_air_mk_inst(
        vec![vec![vr, "f64"]],
        "l.bitcast",
        vec![vec![sym("imm-type"), "f64"], vec![sym("var"), va]],
        None,
        None,
        None
    );
    let added = if vn.is_none() {
        vec![i1, i2, i3]
    } else {
        vec![
            i1,
            i2,
            i3,
            xa_air_mk_inst(vec![vec![vn, "val"]], "h.const", vec![vec![sym("imm-nil")]], None, None, None)
        ]
    };
    let jargs = (if al_eq(kind, sym("a")) { xa_air_opt_l_fabs_set_nth(nth(3, m), nth(4, m), vec![sym("var"), vr], 0, None) } else { (if al_eq(kind, sym("b1")) { vec![vec![sym("var"), vr]] } else { vec![vec![sym("var"), vr], vec![sym("var"), vn]] }) });
    let insts = xa_air_blk_insts(blk);
    let nblk = xa_air_mk_blk(
        xa_air_blk_id(blk),
        xa_air_blk_name(blk),
        xa_air_blk_params(blk),
        xa_air_opt_licm_vec_append(insts, 0, insts.len(), added, None),
        xa_air_mk_term("jump", vec![vec![sym("blk-ref"), jnm, jargs]], None, None),
        xa_air_blk_attrs(blk)
    );
    cons(nblk, t4)
}

/// Scans blocks `b..nb-1` rewriting every verified branchless `f64-abs` diamond.
// local
fn xa_air_opt_l_fabs_scan(blocks: Vec<Val>, b: i64, nb: i64, blkidx: Val, valtbl: Val, pred_cnt: Val, taken: Val, acc: Val, chg: Val) -> Val {
    if (b >= nb) {
        cons((if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { blocks }), chg)
    } else {
        let blk = al_vec_ref(blocks, b);
        let m = xa_air_opt_l_fabs_match(blk, blocks, blkidx, valtbl, pred_cnt);
        if m.is_none() {
            xa_air_opt_l_fabs_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, pred_cnt, taken, cons(blk, acc), chg)
        } else {
            let rw = xa_air_opt_l_fabs_rewrite(blk, m, valtbl, taken);
            xa_air_opt_l_fabs_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, pred_cnt, tail(rw), cons(head(rw), acc), true)
        }
    }
}

/// Counts incoming CFG edges per block id across `blocks[b..nb)`.
// local
// !unique: pm: !map, -> !map
fn xa_air_opt_l_fabs_count_preds(blocks: Vec<Val>, b: i64, nb: i64, blkidx: Val, pm: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (b >= nb) {
        pm
    } else {
        let tm = xa_air_blk_term(al_vec_ref(blocks, b));
        xa_air_opt_l_fabs_count_preds(blocks, al_wrap((b + 1)), nb, blkidx, (if tm.is_none() { pm } else { xa_air_opt_l_dp_count_ops(xa_air_term_args(tm), blkidx, pm) }))
    }
}

/// `-O2` branchless `f64-abs` lowering: turns verified 2-arm (`fcmp`-only) and 3-arm (no-NaN-escape) abs diamonds into
/// bit-exact sign-bit masking (`l.bitcast` + `l.and 0x7fffffffffffffff` + `l.bitcast`), eliminating mispredicted branches.
pub fn xa_air_opt_l_fabs_fn(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    if ((nb < 3) ||
        (!al_truthy(&(xa_air_opt_loop_enabled_p(fn_)))) ||
        al_truthy(&(xa_air_opt_has_handler_p(blocks, 0, nb))) ||
        al_truthy(&(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(0, nb, None), blocks))) ||
        (!(al_truthy(&(xa_air_opt_l_fabs_has_fcmp_p(blocks, 0, nb)))))) {
        fn_
    } else {
        let blkidx = xa_air_fn_blkidx(fn_);
        let valtbl = xa_air_fn_valtbl(fn_);
        let pc = xa_air_opt_l_fabs_count_preds(blocks, 0, nb, blkidx, HashMap::new());
        let r = xa_air_opt_l_fabs_scan(blocks, 0, nb, blkidx, valtbl, pc, HashMap::new(), None, None);
        if (!al_truthy(&(tail(r)))) {
            fn_
        } else {
            xa_air_opt_dce_fn(xa_air_opt_prune_unreachable(xa_air_opt_rebuild_fn(fn_, head(r))))
        }
    }
}

/// Matches a 2-instruction upper-bound check block: `(= (ik i64) (l.add idx K))`, `(= (c2 b1) (l.ult ik slen))`,
/// `(br c2 B_load Trap)` with `1 <= K <= 64`, returning `(idx K slen ik c2 b_load trap)` or nil.
// local
fn xa_air_opt_l_ubnd_match_b2(blk: Val) -> Val {
    let insts = xa_air_blk_insts(blk);
    let tm = xa_air_blk_term(blk);
    if (!(xa_air_blk_params(blk).is_none() &&
        (insts.len() == 2) &&
        (!tm.is_none()) &&
        (xa_air_opt_licm_opstr(xa_air_term_op(tm)) == "br"))) {
        None
    } else {
        let i0 = insts[0];
        let i1 = insts[1];
        let ik = xa_air_sroa_dst1(i0);
        let c2 = xa_air_sroa_dst1(i1);
        let a0 = xa_air_inst_args(i0);
        let a1 = xa_air_inst_args(i1);
        let ta = xa_air_term_args(tm);
        if (!((!ik.is_none()) &&
            (!c2.is_none()) &&
            xa_air_inst_attrs(i0).is_none() &&
            xa_air_inst_attrs(i1).is_none() &&
            (xa_air_opt_licm_opstr(xa_air_inst_op(i0)) == "l.add") &&
            (xa_air_opt_licm_opstr(xa_air_inst_op(i1)) == "l.ult") &&
            (xa_list_len(a0) == 2) &&
            (xa_list_len(a1) == 2) &&
            (xa_list_len(ta) == 3) &&
            (nth(0, ta) == vec![sym("var"), c2]) &&
            al_eq(xa_air_v_op_tag(nth(1, ta)), sym("blk-ref")) &&
            al_eq(xa_air_v_op_tag(nth(2, ta)), sym("blk-ref")) &&
            (nth(0, a1) == vec![sym("var"), ik]) &&
            al_eq(xa_air_v_op_tag(nth(1, a1)), sym("var")))) {
            None
        } else {
            let p0 = nth(0, a0);
            let p1 = nth(1, a0);
            let ivk = (if (al_eq(xa_air_v_op_tag(p0), sym("var")) && al_eq(xa_air_v_op_tag(p1), sym("imm-i"))) { cons(xa_air_v_op_arg1(p0), xa_air_v_op_arg1(p1)) } else { (if (al_eq(xa_air_v_op_tag(p0), sym("imm-i")) && al_eq(xa_air_v_op_tag(p1), sym("var"))) { cons(xa_air_v_op_arg1(p1), xa_air_v_op_arg1(p0)) } else { None }) });
            if ((!ivk.is_none()) &&
                numberp(tail(ivk)) &&
                (!f64p(tail(ivk))) &&
                (tail(ivk) >= 1) &&
                (tail(ivk) <= 64)) {
                vec![head(ivk), tail(ivk), xa_air_v_op_arg1(nth(1, a1)), ik, c2, nth(1, ta), nth(2, ta)]
            } else {
                None
            }
        }
    }
}

/// Fast scan: true when any block of `blocks[b..nb)` has the exact 2-inst upper-bound check shape.
// local
fn xa_air_opt_l_ubnd_has_cand_p(blocks: Vec<Val>, b: i64, nb: i64) -> Val {
    if (b >= nb) {
        None
    } else if (!(xa_air_opt_l_ubnd_match_b2(al_vec_ref(blocks, b))).is_none()) {
        true
    } else {
        xa_air_opt_l_ubnd_has_cand_p(blocks, al_wrap((b + 1)), nb)
    }
}

/// Runs the KB abstract walk on `fn` and returns its `av-m` map (`var -> (src s m lo hi)`).
// local
fn xa_air_opt_l_run_kb_av(blocks: Val, blkidx: Val, valtbl: Val) -> Val {
    let rr = xa_air_opt_blks_rpo_opt(blocks, blkidx, None);
    let rpo = head(rr);
    let rn = tail(rr);
    let back_m = xa_air_opt_kb_back(rpo, blocks, rn, blkidx, HashMap::new());
    let wr = xa_air_opt_kb_walk(
        rpo,
        blocks,
        blkidx,
        rn,
        valtbl,
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        back_m,
        HashMap::new(),
        None
    );
    head(wr)
}

/// Returns a proven non-negative upper bound `<= max-hi` from KB abstract value `(src s m lo hi)`, using the
/// possible-set-bits mask `m` (`m >= 0` implies bit 63 is 0, so `0 <= V <= m`) even when `hi` is nil after `l.or`.
// local
fn xa_air_opt_l_kb_nonneg_hi(av: Val, max_hi: Val) -> Val {
    if av.is_none() {
        None
    } else {
        let m = nth(2, av);
        let lo0 = nth(3, av);
        let hi0 = nth(4, av);
        let m_ok = (numberp(m) && ((!f64p(m)) && (m >= 0)));
        let lo_ok = (numberp(lo0) && (!f64p(lo0)));
        let hi_ok = (numberp(hi0) && (!f64p(hi0)));
        let lo = (if (al_truthy(&(lo_ok)) && (lo0 >= 0)) { lo0 } else { (if al_truthy(&(m_ok)) { 0 } else { None }) });
        let hi = (if (al_truthy(&(hi_ok)) && al_truthy(&(m_ok))) { (if (hi0 < m) { hi0 } else { m }) } else { (if al_truthy(&(hi_ok)) { hi0 } else { (if al_truthy(&(m_ok)) { m } else { None }) }) });
        if ((!lo.is_none()) && (!hi.is_none()) && (lo >= 0) && (hi <= max_hi)) {
            hi
        } else {
            None
        }
    }
}

/// Scans blocks `b..nb-1` fusing redundant `br (l.ult idx slen) B2 Trap` + `B2: br (l.ult (idx+K) slen) B_load Trap`
/// whenever KB proves `0 <= idx <= 2^62 - 1` (so `idx + K` cannot wrap unsigned 64-bit).
// local
fn xa_air_opt_l_ubnd_scan(blocks: Vec<Val>, b: i64, nb: i64, blkidx: Val, valtbl: Val, pred_cnt: Val, av_m: Val, acc: Val, chg: Val) -> Val {
    if (b >= nb) {
        cons((if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { blocks }), chg)
    } else {
        let blk = al_vec_ref(blocks, b);
        let tm = xa_air_blk_term(blk);
        let ta = if ((!tm.is_none()) && (xa_air_opt_licm_opstr(xa_air_term_op(tm)) == "br")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        let b2id = if ((xa_list_len(ta) == 3) &&
                al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) &&
                al_eq(xa_air_v_op_tag(nth(1, ta)), sym("blk-ref")) &&
                (xa_air_v_op_arg2(nth(1, ta))).is_none() &&
                al_eq(xa_air_v_op_tag(nth(2, ta)), sym("blk-ref"))) {
            blkidx.get(xa_air_v_op_arg1(nth(1, ta)))
        } else {
            None
        };
        let b2 = if ((!b2id.is_none()) && (!(b2id == b)) && (pred_cnt.get(b2id) == 1)) {
            al_vec_ref(blocks, b2id)
        } else {
            None
        };
        let m2 = (if b2.is_none() { None } else { xa_air_opt_l_ubnd_match_b2(b2) });
        let insts = xa_air_blk_insts(blk);
        let c1i = if m2.is_none() {
            None
        } else {
            xa_air_opt_l_fmm_def_inst(xa_air_v_op_arg1(nth(0, ta)), blocks, valtbl)
        };
        let ok = (
            (!m2.is_none()) &&
            (
                (!c1i.is_none()) &&
                (
                    xa_air_inst_attrs(c1i).is_none() &&
                    (
                        (xa_air_opt_licm_opstr(xa_air_inst_op(c1i)) == "l.ult") &&
                        (
                            (xa_air_inst_args(c1i) == vec![vec![sym("var"), nth(0, m2)], vec![sym("var"), nth(2, m2)]]) &&
                            (
                                (nth(6, m2) == nth(2, ta)) &&
                                (
                                    (!(xa_air_opt_l_kb_nonneg_hi(av_m.get(nth(0, m2)), 4611686018427387903)).is_none()) &&
                                    (!(al_truthy(&(xa_air_opt_l_ubnd_used_outside_p(blocks, 0, nb, b2id, nth(3, m2), nth(4, m2))))))
                                )
                            )
                        )
                    )
                )
            )
        );
        if (!al_truthy(&(ok))) {
            xa_air_opt_l_ubnd_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, pred_cnt, av_m, cons(blk, acc), chg)
        } else {
            let b2i = xa_air_blk_insts(b2);
            let nblk = xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                xa_air_opt_licm_vec_append(insts, 0, insts.len(), vec![b2i[0], b2i[1]], None),
                xa_air_blk_term(b2),
                xa_air_blk_attrs(blk)
            );
            xa_air_opt_l_ubnd_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, pred_cnt, av_m, cons(nblk, acc), true)
        }
    }
}

/// True when either `v1` or `v2` (defined in block `skip-b`) is referenced in any other block.
// local
fn xa_air_opt_l_ubnd_used_outside_p(blocks: Vec<Val>, b: i64, nb: i64, skip_b: i64, v1: Val, v2: Val) -> Val {
    if (b >= nb) {
        None
    } else if (b == skip_b) {
        xa_air_opt_l_ubnd_used_outside_p(blocks, al_wrap((b + 1)), nb, skip_b, v1, v2)
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let ni = insts.len();
        let tm = xa_air_blk_term(blk);
        let tvs = (if tm.is_none() { None } else { xa_air_opt_licm_term_vars(xa_air_term_args(tm), None) });
        if (al_truthy(&(xa_air_opt_l_fabs_insts_has_p(insts, 0, ni, v1))) ||
            al_truthy(&(xa_air_opt_l_fabs_insts_has_p(insts, 0, ni, v2))) ||
            al_truthy(&(xa_air_opt_licm_str_in_p(v1, tvs))) ||
            al_truthy(&(xa_air_opt_licm_str_in_p(v2, tvs)))) {
            true
        } else {
            xa_air_opt_l_ubnd_used_outside_p(blocks, al_wrap((b + 1)), nb, skip_b, v1, v2)
        }
    }
}

/// `-O2` KnownBits double-bounds-check fusion: collapses `(idx <u len) && (idx+K <u len)` to `(idx+K <u len)`
/// when KB proves `0 <= idx <= 2^62 - 1`.
pub fn xa_air_opt_l_ubnd_fuse_fn(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    if ((nb < 3) ||
        (nb > 1500) ||
        (!al_truthy(&(xa_air_opt_loop_enabled_p(fn_)))) ||
        al_truthy(&(xa_air_opt_has_handler_p(blocks, 0, nb))) ||
        al_truthy(&(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(0, nb, None), blocks))) ||
        (!(al_truthy(&(xa_air_opt_l_ubnd_has_cand_p(blocks, 0, nb)))))) {
        fn_
    } else {
        let blkidx = xa_air_fn_blkidx(fn_);
        let valtbl = xa_air_fn_valtbl(fn_);
        let av_m = xa_air_opt_l_run_kb_av(blocks, blkidx, valtbl);
        let pc = xa_air_opt_l_fabs_count_preds(blocks, 0, nb, blkidx, HashMap::new());
        let r = xa_air_opt_l_ubnd_scan(blocks, 0, nb, blkidx, valtbl, pc, av_m, None, None);
        if (!al_truthy(&(tail(r)))) {
            fn_
        } else {
            xa_air_opt_dce_fn(xa_air_opt_prune_unreachable(xa_air_opt_rebuild_fn(fn_, head(r))))
        }
    }
}

/// True when variable `v` is loop-invariant for header `h`: defined outside `body`, or a header param of `h` passed
/// unchanged on every latch edge `largs`.
// local
fn xa_air_opt_l_lut_inv_var_p(v: Val, h: i64, body: Val, largs: Val, fx: Val) -> Val {
    let db = xa_air_opt_loop_dblk(v, fx);
    if db.is_none() {
        None
    } else if (!body.contains_key(db)) {
        true
    } else if (db == h) {
        let pi = xa_air_opt_bw_pidx(xa_air_blk_params(al_vec_ref(fx[0], h)), v, 0);
        if (!pi.is_none()) {
            (if pairp(largs) { xa_air_opt_licm_all_pass_p(largs, pi, v) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Matches `len-op` as a direct `l.load` of an immutable string (`'str6`) or packed-vector (`'pvec3`) length word.
// local
fn xa_air_opt_l_lut_load_spec(len_op: Val, h: i64, body: Val, largs: Val, fx: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(len_op), sym("var")))) {
        None
    } else {
        let valtbl = fx[2];
        let ins = xa_air_opt_loop_def(xa_air_v_op_arg1(len_op), fx);
        let op = (if ins.is_none() { "" } else { xa_air_opt_licm_opstr(xa_air_inst_op(ins)) });
        let as_ = (if ins.is_none() { None } else { xa_air_inst_args(ins) });
        if ((op == "l.load") &&
            (xa_list_len(as_) == 3) &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) &&
            ((xa_air_v_op_arg1(nth(0, as_))).to_string() == "i64") &&
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i"))) {
            let v = xa_air_v_op_arg1(nth(1, as_));
            let off = xa_air_v_op_arg1(nth(2, as_));
            let fs = xa_air_v_val_facts(v, valtbl);
            if (!(al_truthy(&(xa_air_opt_l_lut_inv_var_p(v, h, body, largs, fx))))) {
                None
            } else if ((off == 6) && al_truthy(&(xa_air_opt_licm_str_kind_p(fs)))) {
                cons(v, sym("str6"))
            } else if ((off == 3) && al_truthy(&(xa_air_opt_licm_pvec_kind_p(fs)))) {
                cons(v, sym("pvec3"))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Matches `len-op` as an immutable length word of a loop-invariant string (`'str6`), packed vec (`'pvec3`), or
/// 8-scaled packed vec (`'pvec3s`), returning `(container-var . form)` or nil.
// local
fn xa_air_opt_l_lut_len_spec(len_op: Val, h: i64, body: Val, largs: Val, fx: Val) -> Val {
    let direct = xa_air_opt_l_lut_load_spec(len_op, h, body, largs, fx);
    if (!direct.is_none()) {
        direct
    } else if (!(al_eq(xa_air_v_op_tag(len_op), sym("var")))) {
        None
    } else {
        let ins = xa_air_opt_loop_def(xa_air_v_op_arg1(len_op), fx);
        let op = (if ins.is_none() { "" } else { xa_air_opt_licm_opstr(xa_air_inst_op(ins)) });
        let as_ = (if ins.is_none() { None } else { xa_air_inst_args(ins) });
        if ((op == "l.shl") && (xa_list_len(as_) == 2) && (nth(1, as_) == vec![sym("imm-i"), 3])) {
            let sub = xa_air_opt_l_lut_load_spec(nth(0, as_), h, body, largs, fx);
            if ((!sub.is_none()) && al_eq(tail(sub), sym("pvec3"))) {
                cons(head(sub), sym("pvec3s"))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Computes KnownBits upper bound `hi >= 0` for index operand `idx-op` (including `(l.add X K)` over KB-bounded `X`).
// local
fn xa_air_opt_l_lut_idx_hi(idx_op: Val, av_m: Val, fx: Val, max_hi: i64) -> Val {
    if (!(al_eq(xa_air_v_op_tag(idx_op), sym("var")))) {
        None
    } else {
        let vn = xa_air_v_op_arg1(idx_op);
        let h0 = xa_air_opt_l_kb_nonneg_hi(av_m.get(vn), max_hi);
        if (!h0.is_none()) {
            h0
        } else {
            let ins = xa_air_opt_loop_def(vn, fx);
            let op = (if ins.is_none() { "" } else { xa_air_opt_licm_opstr(xa_air_inst_op(ins)) });
            let as_ = (if ins.is_none() { None } else { xa_air_inst_args(ins) });
            if ((op == "l.add") && (xa_list_len(as_) == 2)) {
                let p0 = nth(0, as_);
                let p1 = nth(1, as_);
                let vk = (if (al_eq(xa_air_v_op_tag(p0), sym("var")) && al_eq(xa_air_v_op_tag(p1), sym("imm-i"))) { cons(xa_air_v_op_arg1(p0), xa_air_v_op_arg1(p1)) } else { (if (al_eq(xa_air_v_op_tag(p0), sym("imm-i")) && al_eq(xa_air_v_op_tag(p1), sym("var"))) { cons(xa_air_v_op_arg1(p1), xa_air_v_op_arg1(p0)) } else { None }) });
                let hx = if ((!vk.is_none()) &&
                        numberp(tail(vk)) &&
                        (!f64p(tail(vk))) &&
                        (tail(vk) >= 0) &&
                        (tail(vk) <= 64)) {
                    xa_air_opt_l_kb_nonneg_hi(av_m.get(head(vk)), max_hi)
                } else {
                    None
                };
                if ((!hx.is_none()) && ((hx + tail(vk)) <= max_hi)) {
                    (hx + tail(vk))
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Collects KnownBits-bounded LUT bounds-check blocks in `bids` grouped by `container|form -> (v form umax bids)`.
// local
fn xa_air_opt_l_lut_collect(bids: Val, h: i64, body: Val, largs: Val, fx: Val, av_m: Val, grp: Val) -> Val {
    if bids.is_none() {
        grp
    } else {
        let b = head(bids);
        let blk = al_vec_ref(fx[0], b);
        let tm = xa_air_blk_term(blk);
        let ta = if ((!tm.is_none()) && (xa_air_opt_licm_opstr(xa_air_term_op(tm)) == "br")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        let ci = if ((xa_list_len(ta) == 3) &&
                al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) &&
                al_eq(xa_air_v_op_tag(nth(1, ta)), sym("blk-ref")) &&
                al_eq(xa_air_v_op_tag(nth(2, ta)), sym("blk-ref")) &&
                (!(xa_air_v_op_arg1(nth(1, ta)) == xa_air_v_op_arg1(nth(2, ta))))) {
            xa_air_opt_loop_def(xa_air_v_op_arg1(nth(0, ta)), fx)
        } else {
            None
        };
        let cas = if ((!ci.is_none()) &&
                xa_air_inst_attrs(ci).is_none() &&
                (xa_air_opt_licm_opstr(xa_air_inst_op(ci)) == "l.ult")) {
            xa_air_inst_args(ci)
        } else {
            None
        };
        let ls = if (xa_list_len(cas) == 2) {
            xa_air_opt_l_lut_len_spec(nth(1, cas), h, body, largs, fx)
        } else {
            None
        };
        let hi = if ls.is_none() {
            None
        } else {
            xa_air_opt_l_lut_idx_hi(nth(0, cas), av_m, fx, (if al_eq(tail(ls), sym("pvec3s")) { 8388608 } else { 1048576 }))
        };
        if hi.is_none() {
            xa_air_opt_l_lut_collect(tail(bids), h, body, largs, fx, av_m, grp)
        } else {
            let gk = concat(head(ls), "|", tail(ls).to_string());
            let old = grp.get(gk);
            let ne = if old.is_none() {
                vec![head(ls), tail(ls), hi, vec![b]]
            } else {
                vec![head(ls), tail(ls), (if (hi > nth(2, old)) { hi } else { nth(2, old) }), cons(b, nth(3, old))]
            };
            xa_air_opt_l_lut_collect(tail(bids), h, body, largs, fx, av_m, map_put(grp, gk, ne))
        }
    }
}

/// Picks the LUT group with the most check blocks (requiring at least 3 checks).
// local
fn xa_air_opt_l_lut_best_grp(ks: Val, grp: Val, best: Val) -> Val {
    if ks.is_none() {
        best
    } else {
        let e = grp.get(head(ks));
        let n = xa_list_len(nth(3, e));
        let bn = (if best.is_none() { 2 } else { xa_list_len(nth(3, best)) });
        xa_air_opt_l_lut_best_grp(tail(ks), grp, (if (n > bn) { e } else { best }))
    }
}

/// Versions one natural loop header `h` for KnownBits-bounded LUT bounds checks, returning `new-fn` or nil.
// local
fn xa_air_opt_l_lut_try_hdr(h: Val, fn_: Val, fx: Val, av_m: Val) -> Val {
    let blocks = fx[0];
    let preds_m = fx[3];
    let latches = fx[6].get(h);
    let body = xa_air_opt_licm_body_wl(latches, map_put(HashMap::new(), h, true), preds_m, fx[7]);
    let bids = xa_air_opt_licm_body_order(fx[4], body, None);
    let outs = xa_air_opt_licm_outside_preds(preds_m.get(h), body, None);
    let hname = xa_air_blk_name(al_vec_ref(blocks, h));
    let pre = (if (pairp(outs) && tail(outs).is_none()) { head(outs) } else { None });
    if (pre.is_none() || (xa_list_len(bids) > 200) || (string_find(hname, "_lut", 0) >= 0)) {
        None
    } else {
        let lp = vec![h, body, bids, head(latches), pre, hname, None, None];
        let rg = xa_air_opt_loop_region(lp, fx);
        let defs = xa_air_opt_loop_defs(tail(rg), blocks, HashMap::new());
        let out_us = map_keys(xa_air_opt_loop_out_uses(blocks, 0, blocks.len(), head(rg), defs, HashMap::new()));
        if (!out_us.is_none()) {
            None
        } else {
            let largs = xa_air_opt_licm_edge_args(latches, blocks, hname, None);
            let grp = xa_air_opt_l_lut_collect(bids, h, body, largs, fx, av_m, HashMap::new());
            let best = xa_air_opt_l_lut_best_grp(map_keys(grp), grp, None);
            if best.is_none() {
                None
            } else {
                let v = nth(0, best);
                let form = nth(1, best);
                let umax = nth(2, best);
                let ck_bids = nth(3, best);
                let dk = xa_air_opt_loop_disp(lp, fx, HashMap::new());
                let am = dk[2];
                let vop = (if am.contains_key(v) { am.get(v) } else { vec![sym("var"), v] });
                let tk0 = dk[3];
                let ms0 = xa_air_opt_loop_ms(tk0);
                let l0 = xa_air_opt_loop_emit(
                    ms0,
                    "lut_l",
                    "i64",
                    "l.load",
                    vec![
                        vec![sym("imm-type"), "i64"],
                        vop,
                        vec![sym("imm-i"), (if al_eq(form, sym("str6")) { 6 } else { 3 })]
                    ],
                    fx
                );
                let l1 = if al_eq(form, sym("pvec3s")) {
                    xa_air_opt_loop_emit(tail(l0), "lut_s", "i64", "l.shl", vec![head(l0), vec![sym("imm-i"), 3]], fx)
                } else {
                    l0
                };
                let ok = xa_air_opt_loop_emit(
                    tail(l1),
                    "lut_ok",
                    "b1",
                    "l.ult",
                    vec![vec![sym("imm-i"), umax], head(l1)],
                    fx
                );
                let cl = xa_air_opt_loop_clone(
                    xa_air_opt_loop_cur_blks(tail(rg), HashMap::new(), blocks, None),
                    fx,
                    "_lut",
                    tail(ok)[1]
                );
                let bmap = cl[1];
                let cblks = xa_air_opt_loop_force(cl[0], ck_bids, blocks, bmap, 1);
                let fh = bmap.get(hname);
                let dps = xa_air_opt_loop_param_vars(dk[1], None);
                let dterm = xa_air_mk_term(
                    "br",
                    vec![head(ok), vec![sym("blk-ref"), fh, dps], vec![sym("blk-ref"), hname, dps]],
                    None,
                    None
                );
                let dblk = xa_air_opt_loop_disp_blk(dk, tail(ok), dterm);
                let nfn = xa_air_opt_loop_assemble(fn_, fx, lp, HashMap::new(), cons(dblk, cblks), dk[0]);
                if al_truthy(&(xa_air_opt_loop_fn_ok_p(nfn))) {
                    nfn
                } else {
                    None
                }
            }
        }
    }
}

/// Walks loop headers trying LUT versioning; canonicalizes an entry header (block 0) on demand.
// local
fn xa_air_opt_l_lut_loop_hdrs(hdrs: Val, fn_: Val, fx: Val, av_m: Val) -> Val {
    if hdrs.is_none() {
        None
    } else {
        let h = head(hdrs);
        if (h == 0) {
            let fn1 = xa_air_opt_loop_canon_entry(fn_, fx);
            let fx1 = xa_air_opt_loop_fcx(fn1);
            if fx1.is_none() {
                None
            } else {
                let av1 = xa_air_opt_l_run_kb_av(fx1[0], fx1[1], fx1[2]);
                let r = xa_air_opt_l_lut_try_hdr(1, fn1, fx1, av1);
                if (!r.is_none()) {
                    r
                } else {
                    xa_air_opt_l_lut_loop_hdrs(tail(hdrs), fn_, fx, av_m)
                }
            }
        } else {
            let r = xa_air_opt_l_lut_try_hdr(h, fn_, fx, av_m);
            if (!r.is_none()) {
                r
            } else {
                xa_air_opt_l_lut_loop_hdrs(tail(hdrs), fn_, fx, av_m)
            }
        }
    }
}

/// `-O2` KnownBits-bounded LUT loop versioning: hoists `>= 3` bounded lookup-table checks on an invariant string/pvec
/// into a single preheader check `Umax <u len(V)` (zero trip-count threshold) with an untouched fallback loop.
pub fn xa_air_opt_l_lut_bce_fn(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    let blkidx = xa_air_fn_blkidx(fn_);
    if ((nb < 3) ||
        (nb > 250) ||
        blkidx.is_none() ||
        (!al_truthy(&(xa_air_opt_loop_enabled_p(fn_)))) ||
        (!(al_truthy(&(xa_air_opt_licm_has_retreat_p(blocks, 0, nb, blkidx))))) ||
        al_truthy(&(xa_air_opt_has_handler_p(blocks, 0, nb))) ||
        al_truthy(&(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(0, nb, None), blocks))) ||
        (!(al_truthy(&(xa_air_opt_bw_has_checks_p(blocks, 0, 3)))))) {
        fn_
    } else {
        let fx = xa_air_opt_loop_fcx(fn_);
        if fx.is_none() {
            fn_
        } else {
            let av_m = xa_air_opt_l_run_kb_av(fx[0], fx[1], fx[2]);
            let hdrs = xa_air_opt_licm_headers(fx[4], fx[6], None);
            let r = xa_air_opt_l_lut_loop_hdrs(hdrs, fn_, fx, av_m);
            if r.is_none() {
                fn_
            } else {
                xa_air_opt_l_fn_core(r)
            }
        }
    }
}

/// Pre-loop `-O2` AIR-L passes (branchless `f64-abs`, KB double-bounds-check fusion, KB LUT loop versioning).
pub fn xa_air_opt_l_o2_pre(fn_: Val) -> Val {
    if (!al_truthy(&(xa_air_opt_loop_enabled_p(fn_)))) {
        fn_
    } else {
        xa_air_opt_l_lut_bce_fn(xa_air_opt_l_ubnd_fuse_fn(xa_air_opt_l_fabs_fn(fn_)))
    }
}

/// Post-loop `-O2` AIR-L passes (2-result `*.ovf` dispatch CSE and `l.loadx`/`l.storex` constant-add disp folding).
pub fn xa_air_opt_l_o2_post(fn_: Val) -> Val {
    if (!al_truthy(&(xa_air_opt_loop_enabled_p(fn_)))) {
        fn_
    } else {
        xa_air_opt_l_idx_disp_fn(xa_air_opt_l_ovf_cse_fn(fn_))
    }
}

/// Extracts a single verified scalar/container fact ("fix" or (kind K)) from a `ret` operand, else nil.
// local
fn xa_air_opt_h_mv_op_fact(opnd: Val, valtbl: Val) -> Val {
    let tag = xa_air_v_op_tag(opnd);
    if al_eq(tag, sym("imm-i")) {
        let v = xa_air_v_op_arg1(opnd);
        if (numberp(v) && (!f64p(v)) && al_truthy(&(xa_air_l_fixnum_fits(v)))) {
            "fix"
        } else {
            None
        }
    } else if (al_eq(tag, sym("imm-sym")) || al_eq(tag, sym("imm-t"))) {
        vec!["kind", "symbol"]
    } else if al_eq(tag, sym("var")) {
        xa_air_opt_h_mv_pick_fact(xa_air_v_val_facts(xa_air_v_op_arg1(opnd), valtbl))
    } else {
        None
    }
}

/// Picks "fix" or a concrete container `(kind K)` from a verified AIR fact list, else nil.
// local
fn xa_air_opt_h_mv_pick_fact(fl: Val) -> Val {
    if fl.is_none() {
        None
    } else if (head(fl) == "fix") {
        "fix"
    } else if (pairp(head(fl)) &&
        (head(head(fl)) == "kind") &&
        pairp(tail(head(fl))) &&
        al_truthy(&(xa_air_opt_licm_str_in_p(
            nth(1, head(fl)),
            vec![
                "string",
                "map",
                "vec",
                "f64-vec",
                "i64-vec",
                "i32-vec",
                "f32-vec",
                "u8-vec",
                "strbuf",
                "pair",
                "symbol"
            ]
        )))) {
        head(fl)
    } else {
        xa_air_opt_h_mv_pick_fact(tail(fl))
    }
}

/// Lattice meet of two slot facts ('top = seed, nil = unknown, else exact fact match).
// local
fn xa_air_opt_h_mv_meet1(a: Val, b: Val) -> Val {
    if al_eq(a, sym("top")) {
        b
    } else if al_eq(b, sym("top")) {
        a
    } else if (a.is_none() || b.is_none()) {
        None
    } else if (a == b) {
        a
    } else {
        None
    }
}

/// Elementwise meet of two equal-length slot fact lists.
// local
fn xa_air_opt_h_mv_meet(xs: Val, ys: Val, acc: Val) -> Val {
    if (xs.is_none() || ys.is_none()) {
        reverse(acc)
    } else {
        xa_air_opt_h_mv_meet(tail(xs), tail(ys), cons(xa_air_opt_h_mv_meet1(head(xs), head(ys)), acc))
    }
}

/// Extracts per-slot facts for a `ret` operand list of length `nrets`.
// local
fn xa_air_opt_h_mv_ret_args(args: Val, valtbl: Val, i: i64, nrets: i64, acc: Val) -> Val {
    if (i >= nrets) {
        reverse(acc)
    } else {
        let a = (if (i < xa_list_len(args)) { nth(i, args) } else { None });
        xa_air_opt_h_mv_ret_args(args, valtbl, al_wrap((i + 1)), nrets, cons((if a.is_none() { None } else { xa_air_opt_h_mv_op_fact(a, valtbl) }), acc))
    }
}

/// Per-slot facts for one returning terminator (`ret` or direct `tailcall`/`tailcall.u`), else nil.
// local
fn xa_air_opt_h_mv_term_facts(term: Val, valtbl: Val, fm: Val, nrets: i64) -> Val {
    let op = xa_air_term_op(term).to_string();
    let args = xa_air_term_args(term);
    if (op == "ret") {
        xa_air_opt_h_mv_ret_args(args, valtbl, 0, nrets, None)
    } else if ((op == "tailcall") || (op == "tailcall.u")) {
        let cn = if (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))) {
            xa_air_v_op_arg1(head(args)).to_string()
        } else {
            None
        };
        let entry = (if cn.is_none() { None } else { fm.get(cn) });
        if ((!entry.is_none()) && (xa_list_len(entry) == nrets)) {
            entry
        } else {
            None
        }
    } else {
        None
    }
}

/// Visits blocks `b..nb-1` of one function meeting per-slot facts across returning exits (`trap` never returns).
// local
fn xa_air_opt_h_mv_visit_blks(blocks: Vec<Val>, b: i64, nb: i64, valtbl: Val, fm: Val, nrets: i64, acc: Val) -> Val {
    if (b >= nb) {
        if acc.is_none() {
            xa_air_opt_h_mkbs(nrets, None, None)
        } else {
            acc
        }
    } else {
        let term = xa_air_blk_term(al_vec_ref(blocks, b));
        let op = (if term.is_none() { None } else { xa_air_term_op(term).to_string() });
        if (op.is_none() || (op == "jump") || (op == "br") || (op == "switch") || (op == "trap")) {
            xa_air_opt_h_mv_visit_blks(blocks, al_wrap((b + 1)), nb, valtbl, fm, nrets, acc)
        } else if ((op == "ret") || (op == "tailcall") || (op == "tailcall.u")) {
            let this = xa_air_opt_h_mv_term_facts(term, valtbl, fm, nrets);
            let this2 = (if this.is_none() { xa_air_opt_h_mkbs(nrets, None, None) } else { this });
            let nacc = (if acc.is_none() { this2 } else { xa_air_opt_h_mv_meet(acc, this2, None) });
            xa_air_opt_h_mv_visit_blks(blocks, al_wrap((b + 1)), nb, valtbl, fm, nrets, nacc)
        } else {
            xa_air_opt_h_mkbs(nrets, None, None)
        }
    }
}

/// Seeds GFP map with `'top` per slot for every local multi-value function lacking `dynamic-ret`.
// local
// !unique: acc: !map, -> !map
fn xa_air_opt_h_mv_init(funcs: Val, acc: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if funcs.is_none() {
        acc
    } else {
        let fn_ = head(funcs);
        let nrets = xa_list_len(xa_air_fn_rets(fn_));
        xa_air_opt_h_mv_init(tail(funcs), if ((nrets >= 2) && (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(fn_), "dynamic-ret")))))) {
            map_put(acc, xa_air_fn_name(fn_), xa_air_opt_h_mkbs(nrets, sym("top"), None))
        } else {
            acc
        })
    }
}

/// One GFP iteration over multi-value functions `funcs`.
// local
// !unique: acc: !map
fn xa_air_opt_h_mv_iter(funcs: Val, acc: HashMap<Val, Val>, chg: Val, prev: Val) -> Val {
    if funcs.is_none() {
        cons(acc, chg)
    } else {
        let fn_ = head(funcs);
        let name = xa_air_fn_name(fn_);
        let nrets = xa_list_len(xa_air_fn_rets(fn_));
        if (!prev.contains_key(name)) {
            xa_air_opt_h_mv_iter(tail(funcs), acc, chg, prev)
        } else {
            let blks = xa_air_fn_blocks(fn_);
            let bs = xa_air_opt_h_mv_visit_blks(blks, 0, blks.len(), xa_air_fn_valtbl(fn_), prev, nrets, None);
            xa_air_opt_h_mv_iter(tail(funcs), map_put(acc, name, bs), (if al_truthy(&(chg)) { chg } else { (!(prev.get(name) == bs)) }), prev)
        }
    }
}

/// Replaces any unconverged `'top` slot with nil and reports whether any slot holds a concrete fact.
// local
fn xa_air_opt_h_mv_clean_slots(xs: Val, acc: Val, any: Val) -> Val {
    if xs.is_none() {
        if al_truthy(&(any)) {
            reverse(acc)
        } else {
            None
        }
    } else {
        let v = (if al_eq(head(xs), sym("top")) { None } else { head(xs) });
        xa_air_opt_h_mv_clean_slots(tail(xs), cons(v, acc), (if al_truthy(&(any)) { any } else { (!v.is_none()) }))
    }
}

/// Filters converged GFP map `m` to entries with at least one proven slot fact.
// local
// !unique: acc: !map, -> !map
fn xa_air_opt_h_mv_prune(ks: Val, m: Val, acc: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if ks.is_none() {
        acc
    } else {
        let cs = xa_air_opt_h_mv_clean_slots(m.get(head(ks)), None, None);
        xa_air_opt_h_mv_prune(tail(ks), m, (if cs.is_none() { acc } else { map_put(acc, head(ks), cs) }))
    }
}

/// Bounded GFP (<=8 sweeps) computing verified per-slot return facts for local multi-value functions.
// local
fn xa_air_opt_h_mv_fp(funcs: Val, prev: Val, iter: i64) -> Val {
    if (iter >= 8) {
        None
    } else {
        let r = xa_air_opt_h_mv_iter(funcs, HashMap::new(), None, prev);
        if (!al_truthy(&(tail(r)))) {
            let p = xa_air_opt_h_mv_prune(map_keys(head(r)), head(r), HashMap::new());
            if (p.len() > 0) {
                p
            } else {
                None
            }
        } else {
            xa_air_opt_h_mv_fp(funcs, head(r), al_wrap((iter + 1)))
        }
    }
}

/// Attaches `-O2` multi-value return-slot facts onto `literals` under key `'mv-fix-m` when `loop-opt` fns exist.
pub fn xa_air_opt_h_mv_attach_literals(literals: Val, funcs: Val) -> Val {
    if (!al_truthy(&(xa_air_opt_par_any_loop_opt_p(funcs)))) {
        literals
    } else {
        let init = xa_air_opt_h_mv_init(funcs, HashMap::new());
        if (init.len() == 0) {
            literals
        } else {
            let mv_m = xa_air_opt_h_mv_fp(funcs, init, 0);
            if mv_m.is_none() {
                literals
            } else {
                map_put((if literals.is_none() { HashMap::new() } else { literals }), sym("mv-fix-m"), mv_m)
            }
        }
    }
}

/// True when `insts[i..n)` contains a direct multi-value `call` targeting a callee in `mv-m`.
// local
fn xa_air_opt_h_mv_insts_has_call_p(insts: Vec<Val>, i: i64, n: i64, mv_m: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins);
        let opstr = (if stringp(op) { op } else { op.to_string() });
        let dsts = xa_air_inst_dsts(ins);
        let args = xa_air_inst_args(ins);
        if ((opstr == "call") &&
            pairp(dsts) &&
            pairp(tail(dsts)) &&
            pairp(args) &&
            al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) &&
            (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_inst_attrs(ins), "ret-guard"))))) &&
            mv_m.contains_key(xa_air_v_op_arg1(head(args)).to_string())) {
            true
        } else {
            xa_air_opt_h_mv_insts_has_call_p(insts, al_wrap((i + 1)), n, mv_m)
        }
    }
}

/// True when any block in `blocks[b..nb)` calls a multi-value callee in `mv-m`.
// local
fn xa_air_opt_h_mv_blks_has_call_p(blocks: Vec<Val>, b: i64, nb: i64, mv_m: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        if al_truthy(&(xa_air_opt_h_mv_insts_has_call_p(insts, 0, insts.len(), mv_m))) {
            true
        } else {
            xa_air_opt_h_mv_blks_has_call_p(blocks, al_wrap((b + 1)), nb, mv_m)
        }
    }
}

/// Applies multi-value return-slot fact narrowing to every `loop-opt` caller in `funcs` with a call into `mv-m`.
// local
fn xa_air_opt_h_mv_stamp_loop(funcs: Val, orig: Val, mv_m: Val, acc: Val, chg: Val) -> Val {
    if funcs.is_none() {
        if al_truthy(&(chg)) {
            reverse(acc)
        } else {
            orig
        }
    } else {
        let fn_ = head(funcs);
        let blks = xa_air_fn_blocks(fn_);
        let hit = if al_truthy(&(xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn_), "loop-opt"))) {
            if (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(fn_), "h-final"))))) {
                xa_air_opt_h_mv_blks_has_call_p(blks, 0, blks.len(), mv_m)
            } else {
                None
            }
        } else {
            None
        };
        if (!al_truthy(&(hit))) {
            xa_air_opt_h_mv_stamp_loop(tail(funcs), orig, mv_m, cons(fn_, acc), chg)
        } else {
            let pt = xa_air_opt_h_passthru_core(blks);
            let fr = xa_air_opt_h_facts_with_rpo_mv(head(pt), xa_air_fn_blkidx(fn_), mv_m);
            let fchg = al_or(tail(pt), || nth(1, fr));
            let nfn = (if al_truthy(&(fchg)) { xa_air_opt_rebuild_fn(fn_, nth(0, fr)) } else { fn_ });
            xa_air_opt_h_mv_stamp_loop(tail(funcs), orig, mv_m, cons(nfn, acc), (if al_truthy(&(chg)) { chg } else { fchg }))
        }
    }
}

/// Runs intra-function AIR-H fact narrowing on multi-value candidate callees in `init` so `h.fx.*` results and
/// loop-carried accumulator block parameters carry their verified facts before `xa-air-opt-h-mv-fp` runs.
// local
fn xa_air_opt_h_mv_prefact_loop(funcs: Val, orig: Val, init: Val, acc: Val, chg: Val) -> Val {
    if funcs.is_none() {
        if al_truthy(&(chg)) {
            reverse(acc)
        } else {
            orig
        }
    } else {
        let fn_ = head(funcs);
        let hit = if init.contains_key(xa_air_fn_name(fn_)) {
            if al_truthy(&(xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn_), "loop-opt"))) {
                (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(fn_), "h-final")))))
            } else {
                None
            }
        } else {
            None
        };
        if (!al_truthy(&(hit))) {
            xa_air_opt_h_mv_prefact_loop(tail(funcs), orig, init, cons(fn_, acc), chg)
        } else {
            let pt = xa_air_opt_h_passthru_core(xa_air_fn_blocks(fn_));
            let fr = xa_air_opt_h_facts_with_rpo_mv(head(pt), xa_air_fn_blkidx(fn_), None);
            let fchg = al_or(tail(pt), || nth(1, fr));
            let nfn = (if al_truthy(&(fchg)) { xa_air_opt_rebuild_fn(fn_, nth(0, fr)) } else { fn_ });
            xa_air_opt_h_mv_prefact_loop(tail(funcs), orig, init, cons(nfn, acc), (if al_truthy(&(chg)) { chg } else { fchg }))
        }
    }
}

/// Module-level `-O2` multi-value return-slot fact propagation for native pipelines (`xa-air-opt-h-inline-m4b-fns`
/// and `xa-air-opt-h-inline-mod`), preserving list identity with zero allocations on `-O1` modules.
pub fn xa_air_opt_h_mv_stamp_fns(funcs: Val) -> Val {
    if (!al_truthy(&(xa_air_opt_par_any_loop_opt_p(funcs)))) {
        funcs
    } else {
        let init = xa_air_opt_h_mv_init(funcs, HashMap::new());
        if (init.len() == 0) {
            funcs
        } else {
            let funcs1 = xa_air_opt_h_mv_prefact_loop(funcs, funcs, init, None, None);
            let mv_m = xa_air_opt_h_mv_fp(funcs1, init, 0);
            if mv_m.is_none() {
                funcs1
            } else {
                xa_air_opt_h_mv_stamp_loop(funcs1, funcs1, mv_m, None, None)
            }
        }
    }
}

/// Extracts the module multi-value return-slot fact map for `fn` when `fn` carries `loop-opt`, else nil.
pub fn xa_air_opt_h_mv_map_of(fn_: Val, literals: Val) -> Val {
    if ((!literals.is_none()) && al_truthy(&(xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn_), "loop-opt")))) {
        literals.get(sym("mv-fix-m"))
    } else {
        None
    }
}

/// Seeds `fm` with verified per-slot facts for `val` destinations of a direct multi-value `call`.
pub fn xa_air_opt_h_mv_seed_loop(dsts: Val, fs: Val, fm: Val) -> Val {
    if (dsts.is_none() || fs.is_none()) {
        fm
    } else {
        let d = head(dsts);
        let f = head(fs);
        let nfm = if ((!f.is_none()) && (xa_air_v_dst_type(d) == "val")) {
            xa_air_opt_fmap_add(fm, xa_air_v_dst_name(d), f)
        } else {
            fm
        };
        xa_air_opt_h_mv_seed_loop(tail(dsts), tail(fs), nfm)
    }
}

/// Enriches `fm` with verified return-slot facts when `opstr` is a direct multi-value `call` in `mv-m`.
pub fn xa_air_opt_h_mv_seed_fm(opstr: Val, dsts: Val, args: Val, attrs: Val, mv_m: Val, fm: Val) -> Val {
    if ((!mv_m.is_none()) &&
        (opstr == "call") &&
        pairp(dsts) &&
        pairp(tail(dsts)) &&
        pairp(args) &&
        al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) &&
        (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "ret-guard")))))) {
        let fs = mv_m.get(xa_air_v_op_arg1(head(args)).to_string());
        if (pairp(fs) && (xa_list_len(fs) == xa_list_len(dsts))) {
            xa_air_opt_h_mv_seed_loop(dsts, fs, fm)
        } else {
            fm
        }
    } else {
        fm
    }
}

