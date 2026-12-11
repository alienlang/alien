// [Alien pure view (rust) | 54 fns, 0 structs | 0 effectful]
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

/// Post-step hook of the AArch64 step (xav-a64-step-inst) on its post-state `nst`: a dead scratch spill
/// (xav-a64-dead-spill-p) marks its stack word (eslots bit 4), a call-clobbered-dead own-stack spill marks
/// its stack word (eslots bit 8), and handler/call MV delivery facts advance (xav-a64-hdlv-post). A call leaves x16/x17
/// as dead scratch and, when `mv-en` holds and `[x28 + 224]` was clean before the call (`flags` bit 4), seeds `hdlv`
/// `DLV` + `FRESH` for any dead `x1..x7` lanes so a verified multi-value receive cascade can revive them.
pub fn xav_a64_step_post(ins: Vec<Val>, st: Vec<Val>, nst: Vec<Val>, mv_en: bool) -> Vec<Val> {
    let op = head(ins);
    if ((al_at(st, 31) == 0) &&
        (!(al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("stp-off") || __xar_case_k == sym("stp-pre") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") {
                true
            } else {
                None
            }
        }))))) {
        nst
    } else {
        let n0 = (if (al_at(st, 33) == 0) { nst } else { (if al_truthy(&(xav_a64_cd_stp_pre_p(ins))) { xav_a64_mark_cd_stp(ins, st, nst) } else { (if al_truthy(&(xav_a64_cd_own_spill_p(ins, st))) { xav_a64_mark_cd_own(ins, st, nst) } else { nst }) }) });
        let n1 = if al_truthy(&(xav_a64_dead_spill_p(ins, st))) {
            {
                let (_s, boff) = xav_a64_stk_base_off(xav_i2(ins), st);
                let w = al_wrap((boff + xav_i3(ins)));
                map_put(n0, 23, map_put(al_at(n0, 23), w, (al_map_get_or(al_at(n0, 23), w, 0) | 4)))
            }
        } else {
            n0
        };
        let n2 = xav_a64_hdlv_post(ins, st, n1);
        if (al_eq(op, sym("bl")) || al_eq(op, sym("blr"))) {
            let cd7 = if (al_truthy(&(mv_en)) && (!((al_at(st, 20) & 16) == 0))) {
                (al_at(n2, 33) & 254)
            } else {
                0
            };
            let h0 = (al_at(n2, 31) | xav_a64_dead_bits(196608));
            let h1 = (if (cd7 == 0) { h0 } else { ((cd7 | 256) | (h0 & (2251799813685247 ^ -1))) });
            map_put(map_put(n2, 16, (al_at(n2, 16) | 196608)), 31, h1)
        } else {
            n2
        }
    }
}

/// Handler delivery facts (state slot 31, `hdlv`), set at a catch-handler entry (xav-a64-hdl-hdlv) or after a cleared
/// multi-value call (xav-a64-step-post) and only weakened afterwards: bits 1..7 (DLV) the dead lanes x1..x7 still as
/// left; 256 (FRESH) the multi-value count [x28 + 216] and marker [x28 + 224] unchanged; 512 (MKOK) the entry marker
/// proven equal to x29 on this path; 1024 (EQM) the flags hold `entry marker == x29`; 2048 (GTV) the flags satisfy
/// `gt` only when the entry marker equals x29 and the entry count exceeds J (bits 12..14); bits 15..32 x0..x17 holding
/// the entry marker; bits 33..50 x0..x17 holding the entry count; bits 51..58 the dead scratch registers
/// (xav-a64-dead-m, xav-a64-hdlv-dead).
pub fn xav_a64_hdlv_post(ins: Vec<Val>, st: Vec<Val>, nst: Vec<Val>) -> Vec<Val> {
    let h = al_at(st, 31);
    if ((h == 0) && (!(al_eq(head(ins), sym("ldr-x")))) && (!(al_eq(head(ins), sym("ldur-x"))))) {
        nst
    } else {
        let hl = if (al_truthy(&(al_at(nst, 1))) && al_truthy(&(al_at(nst, 2))) && (al_at(st, 3) == al_at(nst, 3))) {
            (h & 2251799813685247)
        } else {
            0
        };
        let n2 = map_put(nst, 31, ((if (hl == 0) { 0 } else { xav_a64_hdlv_next(ins, st, hl) }) | xav_a64_hdlv_dead(ins, st, h)));
        if ((!(hl == 0)) && al_truthy(&(xav_a64_hdlv_revive_p(ins, st, hl)))) {
            let d = xav_i1(ins);
            let clr = (xav_bit(xav_i1(ins)) ^ 2147483647);
            map_put(map_put(map_put(n2, 16, (al_at(n2, 16) & clr)), 33, (al_at(n2, 33) & clr)), 22, if al_truthy(&(xav_a64_elig_reg_p(xav_i3(ins), al_at(st, 22)))) {
                (al_at(n2, 22) | xav_bit(d))
            } else {
                al_at(n2, 22)
            })
        } else {
            n2
        }
    }
}

/// Dead scratch bits (hdlv 51..58) after `ins` from facts `h`: a write retires its registers, while a copy of a dead
/// register or a whole-word reload of a marked dead stack word (eslots bit 4) at or above sp into x8 or x11..x17 makes
/// the destination dead (a stale word below sp keeps its mark but grants no spill permission).
// local
fn xav_a64_hdlv_dead(ins: Vec<Val>, st: Vec<Val>, h: i64) -> i64 {
    let op = head(ins);
    let dm = xav_a64_dead_m(h);
    let d = (dm & (xav_a64_gpr_write_mask(ins) ^ -1));
    let rd = if ((al_eq(op, sym("ldr-x")) || al_eq(op, sym("ldur-x")) || al_eq(op, sym("mov-rr"))) &&
            al_truthy(&(fixnump(xav_i1(ins))))) {
        xav_i1(ins)
    } else {
        -1
    };
    xav_a64_dead_bits(
        (if (!((rd >= 0) && (rd < 18) && al_truthy(&(fixnump(xav_i2(ins)))))) { d } else { (if al_eq(op, sym("mov-rr")) { if ((xav_i2(ins) < 18) && (!((dm & xav_bit(xav_i2(ins))) == 0))) {
            (d | xav_bit(rd))
        } else {
            d
        } } else { (if (!al_truthy(&(fixnump(xav_i3(ins))))) { d } else { {
            let (is_stk, boff) = xav_a64_stk_base_off(xav_i2(ins), st);
            let w = al_wrap((boff + xav_i3(ins)));
            if (al_truthy(&(is_stk)) && (w >= al_at(st, 0)) && ((al_map_get_or(al_at(st, 23), w, 0) & 4) == 4)) {
                (d | xav_bit(rd))
            } else {
                d
            }
        } }) }) })
    )
}

/// Handler delivery facts of a CFG join of states `a` and `b` (xav-a64-st-merge): the lane, count and flag facts hold
/// only when they hold on both edges (AND), and a register stays dead scratch when it is an unknown-offset pointer on an
/// edge and, on each edge, either dead scratch or no frame, stack, TC or catch pointer at all.
pub fn xav_a64_hdlv_merge(a: Vec<Val>, b: Vec<Val>) -> i64 {
    let ha = al_at(a, 31);
    let hb = al_at(b, 31);
    (((ha & hb) & 2251799813685247) | xav_a64_dead_bits(((al_at(a, 16) | al_at(b, 16)) & ((xav_a64_dead_m(ha) | (xav_a64_all_ptr_mask(a) ^ -1)) & (xav_a64_dead_m(hb) | (xav_a64_all_ptr_mask(b) ^ -1))))))
}

/// True when `ins` is the receive's `csel d k s "gt"` reviving dead lane k (1..7, still in DLV of `h`) into d: the flags
/// satisfy `gt` only when the entry marker equals x29 and the entry count exceeds J >= k (GTV), so a selected x_k holds
/// a delivered value, and s (the tagged nil selected otherwise) holds no pointer, static address or dead lane.
// local
fn xav_a64_hdlv_revive_p(ins: Vec<Val>, st: Vec<Val>, h: i64) -> bool {
    if al_eq(head(ins), sym("csel")) {
        if (xav_i4(ins) == "gt") {
            if (!((h & 2048) == 0)) {
                {
                    let d = xav_i1(ins);
                    let k = xav_i2(ins);
                    let s = xav_i3(ins);
                    if al_truthy(&(fixnump(d))) {
                        if (d >= 0) {
                            if (d < 31) {
                                if al_truthy(&(fixnump(k))) {
                                    if (k >= 1) {
                                        if (k <= ((h >> 12) & 7)) {
                                            if (!((h & xav_bit(k)) == 0)) {
                                                if al_truthy(&(fixnump(s))) {
                                                    (
                                                        (s >= 0) &&
                                                        ((s < 31) && (((xav_a64_all_ptr_mask(st) | (al_at(st, 25) | al_at(st, 33))) & xav_bit(s)) == 0))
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

/// Handler delivery facts after `ins` from state `st` with facts `h` (xav-a64-hdlv-post): a call ends them; a write
/// retires the lanes and the marker/count registers it overwrites; a store overlapping TC [216, 232) ends FRESH; a load of
/// the marker or count while FRESH records its register (xav-a64-hdlv-loads); the flag facts follow xav-a64-hdlv-flags.
// local
fn xav_a64_hdlv_next(ins: Vec<Val>, st: Vec<Val>, h: i64) -> i64 {
    let wm = xav_a64_gpr_write_mask(ins);
    let dlv = (h & (254 & (wm ^ 2147483647)));
    let keep = ((wm ^ 2147483647) & 262143);
    let fresh = (!((h & 256) == 0));
    if ((dlv == 0) || al_eq(head(ins), sym("bl")) || al_eq(head(ins), sym("blr"))) {
        0
    } else {
        let (mr, cr) = xav_a64_hdlv_loads(ins, st, fresh, ((h >> 15) & keep), ((h >> 33) & keep));
        (dlv | (if (al_truthy(&(fresh)) && (!(al_truthy(&(xav_a64_hdlv_mv_store_p(ins, st)))))) {
            256
        } else {
            0
        } | ((h & 512) | (xav_a64_hdlv_flags(ins, st, h) | (al_wrap((mr << 15)) | al_wrap((cr << 33)))))))
    }
}

/// True when store `ins` may write the multi-value count or marker (TC bytes [216, 232) through x28 or a TC pointer).
// local
fn xav_a64_hdlv_mv_store_p(ins: Vec<Val>, st: Vec<Val>) -> bool {
    let (is_st, base, lo, hi) = xav_a64_store_span(ins);
    if al_truthy(&(is_st)) {
        {
            let (is_tc, toff) = xav_a64_tc_base_off(base, al_at(st, 14));
            if al_truthy(&(is_tc)) {
                ((al_wrap((toff + lo)) < 232) && (al_wrap((toff + hi)) > 216))
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Entry marker / count registers `(mr cr)` (x0..x17 masks, written registers already retired) after `ins`: while FRESH
/// a qword load of the marker [x28 + 224] or the count [x28 + 216] (ldr-x, ldur-x, or either half of an ldp-off with two
/// distinct destinations, through x28 or an exact TC pointer) records its destination.
// local
fn xav_a64_hdlv_loads(ins: Vec<Val>, st: Vec<Val>, fresh: Val, mr: i64, cr: i64) -> (i64, i64) {
    let op = head(ins);
    if (!(al_truthy(&(fresh)) &&
        (al_eq(op, sym("ldr-x")) ||
            al_eq(op, sym("ldur-x")) ||
            (al_eq(op, sym("ldp-off")) && (!(xav_i1(ins) == xav_i2(ins))))))) {
        (mr, cr)
    } else {
        let (is_tc, toff) = xav_a64_tc_base_off(
    (if al_eq(op, sym("ldp-off")) { xav_i3(ins) } else { xav_i2(ins) }),
    al_at(st, 14)
);
        if (!al_truthy(&(is_tc))) {
            (mr, cr)
        } else {
            let t0 = al_wrap((toff + (if al_eq(op, sym("ldp-off")) { al_wrap((8 * xav_i4(ins))) } else { xav_i3(ins) })));
            let b1 = (if (xav_i1(ins) < 18) { xav_bit(xav_i1(ins)) } else { 0 });
            let b2 = (if (al_eq(op, sym("ldp-off")) && (xav_i2(ins) < 18)) { xav_bit(xav_i2(ins)) } else { 0 });
            ((mr | ((if (t0 == 224) { b1 } else { 0 }) | (if (t0 == 216) { b2 } else { 0 }))), (cr | ((if (t0 == 216) { b1 } else { 0 }) | (if (t0 == 208) { b2 } else { 0 }))))
        }
    }
}

/// Flag facts (EQM, GTV and J of xav-a64-hdlv-post, at their bit positions) after `ins`: `cmp-r m 29` (either order)
/// with an entry-marker m in the active frame gives EQM; `ccmp-i c j 4 cc` with an entry-count c gives GTV with J =
/// min(j, 7) when `cc` is "eq" under EQM or "gt" under GTV (a failed condition sets NZCV 4, so `gt` fails); `cmp-i c j`
/// does under MKOK; movz, mov-rr and csel set no flags and keep them; every other instruction clears them.
// local
fn xav_a64_hdlv_flags(ins: Vec<Val>, st: Vec<Val>, h: i64) -> i64 {
    let op = head(ins);
    let __xar_case_k = op;
    if __xar_case_k == sym("movz") || __xar_case_k == sym("mov-rr") || __xar_case_k == sym("csel") {
        (h & 31744)
    } else if __xar_case_k == sym("cmp-r") {
        let a = xav_i1(ins);
        let b = xav_i2(ins);
        let mr = (h >> 15);
        if (al_truthy(&(al_at(st, 1))) &&
            al_truthy(&(al_at(st, 2))) &&
            (((b == 29) && (a < 18) && (!((mr & xav_bit(a)) == 0))) ||
                ((a == 29) && (b < 18) && (!((mr & xav_bit(b)) == 0))))) {
            1024
        } else {
            0
        }
    } else if __xar_case_k == sym("ccmp-i") || __xar_case_k == sym("cmp-i") {
        let c = xav_i1(ins);
        let j = xav_i2(ins);
        if (al_truthy(&(fixnump(c))) &&
            (c < 18) &&
            (!(((h >> 33) & xav_bit(c)) == 0)) &&
            al_truthy(&(fixnump(j))) &&
            (j >= 0) &&
            al_truthy(&(if al_eq(op, sym("cmp-i")) {
                (!((h & 512) == 0))
            } else {
                (
                    (xav_i3(ins) == 4) &&
                    (
                        ((xav_i4(ins) == "eq") && (!((h & 1024) == 0))) ||
                        ((xav_i4(ins) == "gt") && (!((h & 2048) == 0)))
                    )
                )
            }))) {
            (2048 | al_wrap(((if (j < 7) { j } else { 7 }) << 12)))
        } else {
            0
        }
    } else {
        0
    }
}

/// Return the unique `eslots` key `w < 0` with `sa` bit 2 set in `ea` and clear in `eb`, or `0` if none / multiple.
// local
fn xav_a64_disc_uniq_slot(ea: XaiIntIntMap, eb: XaiIntIntMap) -> i64 {
    al_map_fold((|acc: i64, k: i64, v: i64| -> i64 {
        if ((acc == 1) || (k >= 0) || ((v & 2) == 0) || (!((al_map_get_or(eb, k, 0) & 2) == 0))) {
            acc
        } else if (acc == 0) {
            k
        } else {
            1
        }
    }), 0, ea)
}

/// xav-a64-refine-branch plus the receive's marker check (EQM/MKOK), sound multi-value `x0`-discriminant clearing, and
/// tag-5 high-half (`clo-gen`) clearing when every address-taken closure's static `x0` return is proven `(x0 & 7) != 5`.
pub fn xav_a64_refine_branch_mv(imap: Vec<Val>, s: i64, e: i64, st: Vec<Val>, sa_info: Vec<Val>) -> (Vec<Val>, Vec<Val>) {
    let (st_t0, st_f0) = xav_a64_refine_branch(imap, s, e, st);
    let i0 = al_wrap((e - 1));
    let ins0 = al_at(imap, i0);
    let is_bc = al_eq(head(ins0), sym("bcond"));
    let cc = (if al_truthy(&(is_bc)) { xav_i1(ins0) } else { "" });
    let (dm, sw) = if (al_truthy(&(is_bc)) && ((cc == "eq") || (cc == "ne"))) {
    xav_a64_sa_disc_clear(imap, s, i0, st, al_at(sa_info, 0))
} else {
    (0, 0)
};
    let st_t1 = if (((!(dm == 0)) || (sw < 0)) && (cc == "eq")) {
        xav_a64_st_drop_sa_mask(st_t0, dm, sw)
    } else {
        st_t0
    };
    let st_f1 = if (((!(dm == 0)) || (sw < 0)) && (cc == "ne")) {
        xav_a64_st_drop_sa_mask(st_f0, dm, sw)
    } else {
        st_f0
    };
    let (tr, tk) = if (al_truthy(&(is_bc)) &&
        ((cc == "eq") || (cc == "ne")) &&
        ((!((al_at(st, 25) >> 30) == 0)) || ((al_at(st, 23)).len() > 0))) {
    xav_a64_tag_test_info(imap, s, i0)
} else {
    (-1, -1)
};
    let pr = if (al_truthy(&(is_bc)) &&
            ((cc == "eq") || (cc == "ne")) &&
            (tk < 0) &&
            (i0 >= al_wrap((s + 2))) &&
            (!((al_at(st, 25) >> 30) == 0)) &&
            al_truthy(&({
                let p1 = al_at(imap, al_wrap((i0 - 1)));
                let p2 = al_at(imap, al_wrap((i0 - 2)));
                (
                    al_eq(head(p1), sym("cmp-i")) &&
                    (
                        (xav_i1(p1) == 0) &&
                        (
                            (xav_i2(p1) == 7) &&
                            (
                                al_eq(head(p2), sym("bl")) &&
                                (stringp(xav_i1(p2)) && (al_at(sa_info, 6)).contains_key(xav_i1(p2)))
                            )
                        )
                    )
                )
            }))) {
        xav_a64_t5_pred_arg_reg(
            imap,
            al_wrap((i0 - 3)),
            (if (al_wrap((i0 - 10)) > s) { al_wrap((i0 - 10)) } else { s }),
            0
        )
    } else {
        -1
    };
    let st_t = (if (((tk == 5) || (tk == 1)) && (cc == "eq")) { xav_a64_st_drop_slot_from_ld(xav_a64_st_drop_hi(st_t1, tr), imap, al_wrap((i0 - 3)), tr, None) } else { (if ((pr >= 0) && (cc == "ne")) { xav_a64_st_drop_hi(st_t1, pr) } else { st_t1 }) });
    let st_f = (if (((tk == 5) || (tk == 1)) && (cc == "ne")) { xav_a64_st_drop_slot_from_ld(xav_a64_st_drop_hi(st_f1, tr), imap, al_wrap((i0 - 3)), tr, None) } else { (if ((pr >= 0) && (cc == "eq")) { xav_a64_st_drop_hi(st_f1, pr) } else { st_f1 }) });
    if ((!al_truthy(&(is_bc))) || ((al_at(st, 31) & 1024) == 0)) {
        (st_t, st_f)
    } else if (cc == "ne") {
        ((if ((al_at(st, 31) & 256) == 0) { st_t } else { xav_a64_st_set_bit(st_t, 20, 16) }), xav_a64_st_set_bit(st_f, 31, 512))
    } else if (cc == "eq") {
        (xav_a64_st_set_bit(st_t, 31, 512), (if ((al_at(st, 31) & 256) == 0) { st_f } else { xav_a64_st_set_bit(st_f, 20, 16) }))
    } else {
        (st_t, st_f)
    }
}

/// Return the GPR return-lane mask (`x0..x7`) of function `nm` (`255` for MV publishers, `rmv-m[nm]` for raw-mv, else 1).
// local
fn xav_a64_sa_fn_ret_m(nm: String, mv_sets: Vec<Val>, rmv_m: XaiStrIntMap) -> i64 {
    if (al_at(mv_sets, 0)).contains_key(nm) {
        255
    } else {
        al_map_get_or(rmv_m, nm, 1)
    }
}

/// Return the input GPR bitmask (`x0..x7`) whose static-label taint passes to `x0` for runtime field/element readers.
// local
fn xav_a64_rt_sa_pass_mask(lbl: Val) -> i64 {
    if (!(stringp(lbl) &&
        (lbl.len() >= 6) &&
        (al_at(lbl, 0) == 114) &&
        (al_at(lbl, 1) == 116) &&
        (al_at(lbl, 2) == 95))) {
        0
    } else {
        match al_at(lbl, 3) {
            98 => {
                if ((lbl == "rt_b_car") ||
                    (lbl == "rt_b_cdr") ||
                    (lbl == "rt_b_caar") ||
                    (lbl == "rt_b_cadr") ||
                    (lbl == "rt_b_cdar") ||
                    (lbl == "rt_b_cddr") ||
                    (lbl == "rt_b_vec_ref") ||
                    (lbl == "rt_b_at") ||
                    (lbl == "rt_b_elt") ||
                    (lbl == "rt_b_reverse") ||
                    (lbl == "rt_b_vecx_tail") ||
                    (lbl == "rt_b_vecx_take") ||
                    (lbl == "rt_b_vecx_drop") ||
                    (lbl == "rt_b_vecx_sub") ||
                    (lbl == "rt_b_map_get") ||
                    (lbl == "rt_b_map_get_raw") ||
                    (lbl == "rt_b_map_get_sym_raw") ||
                    (lbl == "rt_b_map_get_id_sub") ||
                    (lbl == "rt_b_map_get_str_sub") ||
                    (lbl == "rt_b_get") ||
                    (lbl == "rt_b_str") ||
                    (lbl == "rt_b_force")) {
                    1
                } else if ((lbl == "rt_b_nth") || (lbl == "rt_b_assoc") || (lbl == "rt_b_member")) {
                    2
                } else if ((lbl == "rt_b_append") || (lbl == "rt_b_vecx_append") || (lbl == "rt_b_vecx_push")) {
                    3
                } else {
                    0
                }
            }
            102 => {
                if (lbl == "rt_fbip_reverse") {
                    1
                } else {
                    0
                }
            }
            109 => {
                if (lbl == "rt_map_get_str_range") {
                    1
                } else {
                    0
                }
            }
            _ => {
                0
            }
        }
    }
}

/// Record address-taken closure targets (`xfn_*` with exact `rt_alloc_clo` arity or `-1`, or `xclo_*` with `-1`) from
/// `lbl` into `(ataken, ext-clo)`.
// local
fn xav_a64_sa_add_ataken(lbl: Val, ar: i64, cfgm: HashMap<Val, Val>, ataken: HashMap<Val, Val>, ext_clo: bool) -> (HashMap<Val, Val>, bool) {
    if (!stringp(lbl)) {
        (ataken, ext_clo)
    } else if cfgm.contains_key(lbl) {
        (xav_a64_sa_ataken_put(ataken, lbl, ar), ext_clo)
    } else if al_truthy(&(xav_sclo_lbl_p(lbl))) {
        let ls = xav_sclo_code_lbls(lbl);
        let res = xav_list_fold(
            (|acc, fn_: String| {
                if cfgm.contains_key(fn_) {
                    cons(xav_a64_sa_ataken_put(head(acc), fn_, -1), true)
                } else {
                    acc
                }
            }),
            cons(ataken, None),
            ls
        );
        (head(res), if al_truthy(&(ext_clo)) {
            ext_clo
        } else {
            ((!al_truthy(&(tail(res)))) && (!al_truthy(&(xav_sclo_same_unit_p(lbl)))))
        })
    } else {
        (ataken, ext_clo)
    }
}

/// Single linear scan of `imap[i..n)` returning `(values flags ataken ext-clo)`: bit 0 (`1`) = has `adr-lbl`/`adr-lbl-add`,
/// bit 1 (`2`) = has indirect call, bit 2 (`4`) = touches FP/SIMD, bit 3 (`8`) = RO-literal load op, bit 4 (`16`) =
/// direct self-recursion to `nm`, bit 5 (`32`) = calls `rt_w1d_vec_writable`.
// local
fn xav_a64_sa_scan_fn(imap: Vec<Val>, i: i64, n: i64, m: i64, nm: String, cfgm: HashMap<Val, Val>, ataken: HashMap<Val, Val>, ext_clo: bool) -> (i64, HashMap<Val, Val>, bool) {
    if (i >= n) {
        (m, ataken, ext_clo)
    } else {
        let ins = al_at(imap, i);
        let op = head(ins);
        if (al_eq(op, sym("adr-lbl")) || al_eq(op, sym("adr-lbl-add"))) {
            let lbl = xav_i2(ins);
            let ar = if (al_eq(op, sym("adr-lbl")) && (xav_i1(ins) == 0)) {
                xav_a64_sa_alloc_clo_arity(
                    imap,
                    al_wrap((i + 1)),
                    (if (al_wrap((i + 7)) < n) { al_wrap((i + 7)) } else { n }),
                    -1
                )
            } else {
                -1
            };
            let ro_adr = if (stringp(lbl) &&
                    ((al_eq(op, sym("adr-lbl")) && al_truthy(&(xav_amir_user_ns_p(lbl, "xba_dfk_")))) ||
                        (al_eq(op, sym("adr-lbl-add")) &&
                            (xav_i3(ins) == 2) &&
                            al_truthy(&(xav_amir_user_ns_p(lbl, "xstr_")))))) {
                64
            } else {
                0
            };
            let (at1, ex1) = xav_a64_sa_add_ataken(lbl, ar, cfgm, ataken, ext_clo);
            xav_a64_sa_scan_fn(imap, al_wrap((i + 1)), n, (m | (1 | ro_adr)), nm, cfgm, at1, ex1)
        } else {
            let m1 = {
                let __xar_case_k = op;
                if __xar_case_k == sym("lbl") || __xar_case_k == sym("mov-rr") || __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("movk") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmp-r") || __xar_case_k == sym("bcond") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-x") || __xar_case_k == sym("stp-off") || __xar_case_k == sym("ldp-off") || __xar_case_k == sym("stp-pre") || __xar_case_k == sym("ldp-post") || __xar_case_k == sym("ret") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("mul") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("cset") || __xar_case_k == sym("csel") || __xar_case_k == sym("tst-bm") || __xar_case_k == sym("brk") || __xar_case_k == sym("nop") {
                    m
                } else if __xar_case_k == sym("blr") || __xar_case_k == sym("br") {
                    (m | 2)
                } else if __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldr-rh") {
                    (m | 8)
                } else if __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-d") {
                    (m | 12)
                } else if __xar_case_k == sym("bl") || __xar_case_k == sym("b") {
                    let tgt = xav_i1(ins);
                    let m0 = if ((tgt == "rt_call_clo") ||
                            (tgt == "rt_b_funcall") ||
                            (tgt == "rt_b_apply") ||
                            (tgt == "rt_tail_guard")) {
                        (m | 2)
                    } else {
                        m
                    };
                    let m2 = (if (tgt == nm) { (m0 | 16) } else { m0 });
                    if (al_eq(op, sym("bl")) && (tgt == "rt_w1d_vec_writable")) {
                        (m2 | 32)
                    } else {
                        m2
                    }
                } else {
                    if (((m & 4) == 0) &&
                        (al_truthy(&(xav_a64_fp_to_gpr_op_p(op))) ||
                            al_truthy(&(xav_a64_fp_store_op_p(op))) ||
                            (!(xav_a64_fp_dest_mask(ins) == 0)))) {
                        (m | 4)
                    } else {
                        m
                    }
                }
            };
            xav_a64_sa_scan_fn(imap, al_wrap((i + 1)), n, m1, nm, cfgm, ataken, ext_clo)
        }
    }
}

/// Reject a direct call or tail transfer to user callee `tgt` when a static-label-tainted argument (GPR `x0..x7` in
/// either `sa-m` half, FP, or TC word read by `tgt`) enters a parameter lane that `tgt` (or a transitive callee) stores through.
// local
fn xav_a64_sa_param_store_err(tgt: String, st: Vec<Val>, ctx: Vec<Val>, fn_name: String, idx: i64) -> String {
    let sa_raw = al_at(st, 25);
    let sa8 = (((sa_raw & 1073741823) | (sa_raw >> 30)) & 255);
    let fsa = (al_at(st, 28) & 4294902015);
    let tcf = al_at(st, 24);
    if ((sa8 == 0) && (fsa == 0) && (tcf.len() == 0)) {
        ""
    } else {
        let sv = al_map_get_or(al_at(al_at(ctx, 9), 0), tgt, None);
        let stin = (if sv.is_none() { 0 } else { (al_at(sv, 5) & 1023) });
        if (stin == 0) {
            ""
        } else {
            let tr = (if (sv.len() >= 8) { al_at(sv, 7) } else { 8589934591 });
            let tsink = xav_a64_sa_tsink_mask(tr);
            let tcin = if ((!((stin & 512) == 0)) && al_truthy(&(xav_a64_tcf_hits_rd_p(tcf, tsink)))) {
                512
            } else {
                0
            };
            let hit = ((sa8 | ((if (fsa == 0) { 0 } else { 256 }) | tcin)) & stin);
            if (hit == 0) {
                ""
            } else {
                xav_a64_sa_sink_msg(hit, tgt, fn_name, idx)
            }
        }
    }
}

/// Reject an indirect closure call (`blr`, closure tail `br`, or closure `rt_tail_guard`) when any active static-tainted
/// argument (`arg-mask` of `x0..x7`, FP, or TC) hits the closure store-through-parameter mask (exact target mask when `x9`
/// carries a local static closure `consts` marker `<= -281474976711000`, else arity-scoped `clo-astin` / `clo-stin`).
pub fn xav_a64_sa_ind_store_err(st: Vec<Val>, ctx: Vec<Val>, arg_mask: i64, fn_name: String, idx: i64, who: String) -> String {
    let sa_info = al_at(ctx, 9);
    let cstin0 = al_at(sa_info, 4);
    if (cstin0 == 0) {
        ""
    } else {
        let imap = al_at(ctx, 3);
        let c9 = al_map_get_or(al_at(st, 13), 9, 0);
        let sc_ok = xav_a64_sclo_mark_p(c9);
        let ar = if ((!al_truthy(&(sc_ok))) && vecp(imap)) {
            xav_a64_sa_ind_call_arity(
                imap,
                al_wrap((idx - 1)),
                (if (al_wrap((idx - 16)) > 0) { al_wrap((idx - 16)) } else { 0 })
            )
        } else {
            -1
        };
        let cstin = if al_truthy(&(sc_ok)) {
            al_wrap((-281474976711000 - c9))
        } else {
            xav_a64_sa_cstin_for(cstin0, al_at(sa_info, 5), ar)
        };
        if (cstin == 0) {
            ""
        } else {
            let sa_raw = al_at(st, 25);
            let sa8 = ((((sa_raw & 1073741823) | (sa_raw >> 30)) & 255) & arg_mask);
            let fsa = (if ((al_at(st, 28) & 4294902015) == 0) { 0 } else { 256 });
            let tcin = (if al_truthy(&(xav_a64_tcf_has_sa_p(al_at(st, 24)))) { 512 } else { 0 });
            let hit = ((sa8 | (fsa | tcin)) & cstin);
            if (hit == 0) {
                ""
            } else {
                xav_a64_sa_sink_msg(hit, who, fn_name, idx)
            }
        }
    }
}

/// Check whether any staged argument `j` in `0..narg-1` at `[boff + (skip + j)*8]` carries static-label taint (`eslots`
/// bit 2) into `cstin` (arg `j < 8` checked against bit `j`, extra arg `j >= 8` against TC bit 9).
// local
fn xav_a64_sa_staged_hit_p(es: XaiIntIntMap, boff: i64, skip: i64, j: i64, narg: i64, cstin: i64) -> bool {
    if (j >= narg) {
        None
    } else if (al_truthy(&((if (j < 8) { (!((cstin & xav_bit(j)) == 0)) } else { (!((cstin & 512) == 0)) }))) &&
        al_truthy(&(xav_a64_word_bit_overlap_p(
            es,
            al_wrap((boff + al_wrap((al_wrap((skip + j)) * 8)))),
            al_wrap((boff + al_wrap((al_wrap((al_wrap((skip + j)) + 1)) * 8)))),
            18
        )))) {
        true
    } else {
        xav_a64_sa_staged_hit_p(es, boff, skip, al_wrap((j + 1)), narg, cstin)
    }
}

/// Reject a closure dispatcher call (`rt_call_clo`, `rt_b_funcall`, `rt_b_apply`) when arity-scoped `clo-stin != 0` and
/// any staged argument word matching `clo-stin` (or FP/TC) carries static-label taint.
// local
fn xav_a64_sa_ind_disp_err(tgt: String, st: Vec<Val>, ctx: Vec<Val>, creg: i64, areg: i64, skip: i64, fn_name: String, idx: i64) -> String {
    let sa_info = al_at(ctx, 9);
    let cstin0 = al_at(sa_info, 4);
    if (cstin0 == 0) {
        ""
    } else {
        let has_k = ((al_at(st, 13)).contains_key(creg) && ((al_at(st, 13)).get(creg) >= 0));
        let k = (if al_truthy(&(has_k)) { (al_at(st, 13)).get(creg) } else { 8 });
        let narg = al_wrap((k - skip));
        let c0 = (if (tgt == "rt_call_clo") { al_map_get_or(al_at(st, 13), 0, 0) } else { (if ((al_at(st, 15)).contains_key(areg) && al_truthy(&(al_at(st, 1)))) { {
            let xo = al_wrap(((al_at(st, 15)).get(areg) - al_at(st, 3)));
            if ((xo < 0) && (xo >= -1000)) {
                al_map_get_or(al_at(st, 13), al_wrap((4000 + xo)), 0)
            } else {
                0
            }
        } } else { 0 }) });
        let sc_ok = xav_a64_sclo_mark_p(c0);
        let ar = if ((!al_truthy(&(sc_ok))) && (!(tgt == "rt_b_apply")) && al_truthy(&(has_k)) && (narg >= 0)) {
            narg
        } else {
            -1
        };
        let cstin = if al_truthy(&(sc_ok)) {
            al_wrap((-281474976711000 - c0))
        } else {
            xav_a64_sa_cstin_for(cstin0, al_at(sa_info, 5), ar)
        };
        if (cstin == 0) {
            ""
        } else {
            let fsa = (if ((al_at(st, 28) & 4294902015) == 0) { 0 } else { 256 });
            let tcin = (if al_truthy(&(xav_a64_tcf_has_sa_p(al_at(st, 24)))) { 512 } else { 0 });
            let hit0 = ((fsa | tcin) & cstin);
            if (!(hit0 == 0)) {
                xav_a64_sa_sink_msg(hit0, tgt, fn_name, idx)
            } else if (((cstin & 767) == 0) || (!(al_at(st, 15)).contains_key(areg))) {
                ""
            } else {
                let boff = (al_at(st, 15)).get(areg);
                let hit = if ((!(tgt == "rt_b_apply")) && al_truthy(&(has_k)) && (narg >= 0) && (narg <= 32)) {
                    xav_a64_sa_staged_hit_p(al_at(st, 23), boff, skip, 0, narg, cstin)
                } else {
                    if (narg > 0) {
                        if (!((cstin & 255) == 0)) {
                            xav_a64_word_bit_overlap_p(
                                al_at(st, 23),
                                al_wrap((boff + al_wrap((skip * 8)))),
                                al_wrap((boff + al_wrap(((if (k < 8) { k } else { 8 }) * 8)))),
                                18
                            )
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                };
                if (!al_truthy(&(hit))) {
                    ""
                } else {
                    concat(fn_name, "@", idx.to_string(), ": forbidden static code/data label address in staged arguments to ", tgt, " (stores through parameter)")
                }
            }
        }
    }
}

/// Scan `imap[s..i)` backward up to 8 instructions for a constant `(movz r imm 0)` setting register `r`, or -1.
pub fn xav_a64_sa_find_movz(imap: Vec<Val>, j: i64, lim: i64, r: i64) -> i64 {
    if (j < lim) {
        -1
    } else {
        let ins = al_at(imap, j);
        if (al_eq(head(ins), sym("movz")) && (xav_i1(ins) == r) && (xav_i3(ins) == 0)) {
            xav_i2(ins)
        } else if (!((xav_a64_gpr_write_mask(ins) & xav_bit(r)) == 0)) {
            -1
        } else {
            xav_a64_sa_find_movz(imap, al_wrap((j - 1)), lim, r)
        }
    }
}

/// Union provenances of staged arguments `[boff + (skip + j)*8]` for `j < narg` matching sink mask `m10`.
// local
fn xav_a64_sa_staged_loop(sp_sa: Val, sp_unk: i64, boff: i64, skip: i64, j: i64, narg: i64, m10: i64, acc: i64) -> i64 {
    if (j >= narg) {
        acc
    } else {
        let hit = (if (j < 8) { (!((m10 & xav_bit(j)) == 0)) } else { (!((m10 & 512) == 0)) });
        xav_a64_sa_staged_loop(sp_sa, sp_unk, boff, skip, al_wrap((j + 1)), narg, m10, if al_truthy(&(hit)) {
            (acc | xav_a64_sa_stk_read(sp_sa, sp_unk, al_wrap((boff + al_wrap((al_wrap((skip + j)) * 8)))), 8))
        } else {
            acc
        })
    }
}

/// Compute exact staged-argument provenance hitting `m10` at a `rt_call_clo` / `rt_b_funcall` / `rt_b_apply` call,
/// falling back to `sp-all` when the staged count or base offset is unknown (or for `rt_b_apply`).
// local
fn xav_a64_sa_staged_prov(tgt: Val, imap: Vec<Val>, s: i64, i: i64, m10: i64, sp_sa: Val, sp_unk: i64, sp_off: Val) -> i64 {
    if ((m10 & 767) == 0) {
        0
    } else {
        let is_cc = (tgt == "rt_call_clo");
        let is_fc = (tgt == "rt_b_funcall");
        let creg = (if al_truthy(&(is_cc)) { 1 } else { 0 });
        let areg = (if al_truthy(&(is_cc)) { 2 } else { 1 });
        let skip = (if al_truthy(&(is_cc)) { 0 } else { 1 });
        let lim = (if (al_wrap((i - 8)) > s) { al_wrap((i - 8)) } else { s });
        let k = if (al_truthy(&(is_cc)) || al_truthy(&(is_fc))) {
            xav_a64_sa_find_movz(imap, al_wrap((i - 1)), lim, creg)
        } else {
            -1
        };
        if ((al_truthy(&(is_cc)) || al_truthy(&(is_fc))) &&
            (k >= skip) &&
            (k <= 32) &&
            (!sp_off.is_none()) &&
            sp_off.contains_key(areg)) {
            xav_a64_sa_staged_loop(sp_sa, sp_unk, sp_off.get(areg), skip, 0, al_wrap((k - skip)), m10, 0)
        } else if ((m10 & 255) == 0) {
            0
        } else {
            xav_a64_sa_stk_all(sp_sa, sp_unk)
        }
    }
}

/// Update `(sp-sa sp-unk tc stin)` across one store instruction `ins` with per-word pair precision (LOW-3) and downward
/// parameter-store sink tracking (`stin`). `sp-rel` is unboxed `sp - x29` (`<= 0` when known, `1` when unknown).
// local
fn xav_a64_sa_step_store(ins: Vec<Val>, p0: i64, p1: i64, p2: i64, p3: i64, p4: i64, p5: i64, fp0: i64, fp1: i64, fph: i64, spm: i64, tcm: i64, tc: Val, sp_sa: Val, sp_unk: i64, sp_rel: i64, sp_off: Val) -> (Val, i64, Val, i64) {
    let op = head(ins);
    let dbase = xav_a64_dyn_store_base(ins);
    if (dbase >= 0) {
        let didx = xav_a64_dyn_index(ins);
        let st_b = if ((dbase == 31) ||
                (dbase == 29) ||
                (dbase == 28) ||
                (!(((spm | tcm) & xav_a64_reg_bit(dbase, None)) == 0))) {
            0
        } else {
            xav_a64_p_get(dbase, p0, p1, p2, p3, p4, p5)
        };
        let st_i = (if ((didx >= 0) && (didx < 30)) { xav_a64_p_get(didx, p0, p1, p2, p3, p4, p5) } else { 0 });
        let st_m = (st_b | st_i);
        let dp = if al_truthy(&(xav_a64_fp_store_op_p(op))) {
            xav_a64_fp_get(xav_i1(ins), fp0, fp1, fph)
        } else {
            xav_a64_p_get(xav_i1(ins), p0, p1, p2, p3, p4, p5)
        };
        let is_sp = ((dbase == 31) || ((dbase == 29) || (!((spm & xav_a64_reg_bit(dbase, None)) == 0))));
        let is_tc = ((dbase == 28) || (!((tcm & xav_a64_reg_bit(dbase, None)) == 0)));
        (sp_sa, (if al_truthy(&(is_sp)) { (sp_unk | dp) } else { sp_unk }), (if al_truthy(&(is_tc)) { xav_a64_sa_tc_or_unk(tc, dp) } else { tc }), (st_m & 3071))
    } else {
        let (is_st, base, lo, _hi) = xav_a64_store_span(ins);
        if (!al_truthy(&(is_st))) {
            (sp_sa, sp_unk, tc, 0)
        } else {
            let is_fp = xav_a64_fp_store_op_p(op);
            let v1 = if al_truthy(&(is_fp)) {
                xav_a64_fp_get(xav_i1(ins), fp0, fp1, fph)
            } else {
                xav_a64_p_get(xav_i1(ins), p0, p1, p2, p3, p4, p5)
            };
            let is_pr = (
                al_eq(op, sym("stp-off")) ||
                (al_eq(op, sym("stp-pre")) || (al_eq(op, sym("stp-d-off")) || al_eq(op, sym("stp-q-off"))))
            );
            let v2 = if al_truthy(&(is_pr)) {
                if al_truthy(&(is_fp)) {
                    xav_a64_fp_get(xav_i2(ins), fp0, fp1, fph)
                } else {
                    xav_a64_p_get(xav_i2(ins), p0, p1, p2, p3, p4, p5)
                }
            } else {
                0
            };
            let vall = (v1 | v2);
            let is_sp_exact = ((base == 31) && (sp_rel <= 0));
            let is_x29 = if (base == 29) {
                true
            } else {
                if al_truthy(&(is_sp_exact)) {
                    is_sp_exact
                } else {
                    ((!sp_off.is_none()) && sp_off.contains_key(base))
                }
            };
            let xlo = (if (base == 29) { lo } else { (if al_truthy(&(is_sp_exact)) { al_wrap((sp_rel + lo)) } else { (if al_truthy(&(is_x29)) { al_wrap((sp_off.get(base) + lo)) } else { lo }) }) });
            if (al_truthy(&(is_x29)) &&
                (al_eq(op, sym("str-x")) ||
                    al_eq(op, sym("stur-x")) ||
                    al_eq(op, sym("str-d")) ||
                    al_eq(op, sym("stur-d")))) {
                (xav_a64_sa_stk_put(sp_sa, xlo, v1), sp_unk, tc, 0)
            } else if (al_truthy(&(is_x29)) &&
                (al_eq(op, sym("stp-off")) || al_eq(op, sym("stp-pre")) || al_eq(op, sym("stp-d-off")))) {
                (xav_a64_sa_stk_put(xav_a64_sa_stk_put(sp_sa, xlo, v1), al_wrap((xlo + 8)), v2), sp_unk, tc, 0)
            } else if (al_truthy(&(is_x29)) && (al_eq(op, sym("str-q")) || al_eq(op, sym("stur-q")))) {
                (xav_a64_sa_stk_put(xav_a64_sa_stk_put(sp_sa, xlo, v1), al_wrap((xlo + 8)), v1), sp_unk, tc, 0)
            } else if (al_truthy(&(is_x29)) && al_eq(op, sym("stp-q-off"))) {
                let s1 = xav_a64_sa_stk_put(xav_a64_sa_stk_put(sp_sa, xlo, v1), al_wrap((xlo + 8)), v1);
                let s2 = xav_a64_sa_stk_put(xav_a64_sa_stk_put(s1, al_wrap((xlo + 16)), v2), al_wrap((xlo + 24)), v2);
                (s2, sp_unk, tc, 0)
            } else if ((base == 31) ||
                al_truthy(&(is_x29)) ||
                ((base >= 0) && (base < 31) && (!((spm & xav_bit(base)) == 0)))) {
                (sp_sa, (sp_unk | vall), tc, 0)
            } else if ((base == 28) &&
                (lo >= 512) &&
                (lo < 8704) &&
                (al_eq(op, sym("str-x")) ||
                    al_eq(op, sym("stur-x")) ||
                    al_eq(op, sym("str-d")) ||
                    al_eq(op, sym("stur-d")))) {
                (sp_sa, sp_unk, xav_a64_sa_tc_put(tc, lo, v1), 0)
            } else if ((base == 28) &&
                (lo >= 512) &&
                (lo < 8696) &&
                (al_eq(op, sym("stp-off")) || al_eq(op, sym("stp-d-off")))) {
                (sp_sa, sp_unk, xav_a64_sa_tc_put(xav_a64_sa_tc_put(tc, lo, v1), al_wrap((lo + 8)), v2), 0)
            } else if ((base == 28) || ((base >= 0) && (base < 31) && (!((tcm & xav_bit(base)) == 0)))) {
                (sp_sa, sp_unk, xav_a64_sa_tc_or_unk(tc, vall), 0)
            } else {
                (sp_sa, sp_unk, tc, (xav_a64_p_get(base, p0, p1, p2, p3, p4, p5) & 3071))
            }
        }
    }
}

/// Advance state `(p0..p5, fp0, fp1, fph, spm, tcm, tc, sp-sa, sp-unk, sp-rel, sp-off)` across one generic non-control
/// instruction `ins`, returning `(values next-st-vec stin tcrd)`.
// local
fn xav_a64_sa_step_generic(ins: Vec<Val>, p0: i64, p1: i64, p2: i64, p3: i64, p4: i64, p5: i64, fp0: i64, fp1: i64, fph: i64, spm: i64, tcm: i64, tc: Val, sp_sa: Val, sp_unk: i64, sp_rel: i64, sp_off: Val, tc_probe: i64, xstr_b: bool) -> (Vec<Val>, i64, i64) {
    let op = head(ins);
    let w30 = (xav_a64_gpr_write_mask(ins) & 1073741823);
    let dm = xav_a64_fp_dest_mask(ins);
    let vrm = xav_a64_gpr_val_read_mask(ins);
    let spm1 = if (w30 == 0) {
        spm
    } else {
        {
            let s0 = ((spm & (w30 ^ 2147483647)) | 536870912);
            let s1 = (if (!((vrm & (spm & 2147483647)) == 0)) { (s0 | w30) } else { s0 });
            let z0 = (if (((w30 & 1) == 0) && (!((spm & 2147483648) == 0))) { 1 } else { 0 });
            let wr0 = ((spm >> 32) & 31);
            let wr = (if ((wr0 >= 31) || (!((w30 & (1 | xav_bit(wr0))) == 0))) { 31 } else { wr0 });
            let z11 = (if (((w30 & 2048) == 0) && (!((spm & 137438953472) == 0))) { 1 } else { 0 });
            let okw0 = ((spm >> 38) & 31);
            let okw = (if ((okw0 >= 31) || (!((w30 & xav_bit(okw0)) == 0))) { 31 } else { okw0 });
            (xav_a64_spm_pack(s1, z0, wr, z11, okw) | ((if ((w30 & 1) == 0) { (spm & 8796093022208) } else { 0 }) | (if ((w30 & 2) == 0) { (spm & 17592186044416) } else { 0 })))
        }
    };
    let tcm1 = if (w30 == 0) {
        tcm
    } else {
        {
            let tlo0 = (((tcm & 1073741823) & (w30 ^ 1073741823)) | 268435456);
            let tlo = (if (!(((vrm & 1073741823) & (tcm & 1073741823)) == 0)) { (tlo0 | w30) } else { tlo0 });
            let nhi = ((tcm >> 30) & ((w30 & 536870911) ^ 536870911));
            (tlo | al_wrap((nhi << 30)))
        }
    };
    let sr1 = if (al_eq(op, sym("stp-pre")) && (xav_i3(ins) == 31)) {
        (if (sp_rel <= 0) { al_wrap((sp_rel + al_wrap((8 * xav_i4(ins))))) } else { 1 })
    } else {
        sp_rel
    };
    let so1 = (if sp_off.is_none() { None } else { xav_a64_spoff_del_mask(sp_off, w30) });
    let w = xav_a64_load_width(op);
    let (gv, tr1) = (if (w30 == 0) { (0, 0) } else { (if al_truthy(&(xav_a64_fp_to_gpr_op_p(op))) { (xav_a64_fp_read_mask(xav_a64_fp_src_mask(ins), fp0, fp1, fph, 0), 0) } else { (if (w > 0) { {
    let di = xav_a64_dyn_index(ins);
    let b = if (al_eq(op, sym("ldp-off")) || al_eq(op, sym("ldp-post"))) {
        xav_i3(ins)
    } else {
        xav_i2(ins)
    };
    if (di >= 0) {
        let tc_p = (
            (b == 28) ||
            ((!((tcm & xav_a64_reg_bit(b, None)) == 0)) || (!((tcm & xav_a64_reg_bit(di, None)) == 0)))
        );
        ((if ((b == 31) ||
                (!((spm & xav_a64_reg_bit(b, None)) == 0)) ||
                (!((spm & xav_a64_reg_bit(di, None)) == 0))) {
            xav_a64_sa_stk_all(sp_sa, sp_unk)
        } else {
            0
        } | ((if al_truthy(&(tc_p)) { (512 | xav_a64_sa_tc_out(tc)) } else { 0 }) | ((if al_truthy(&(xstr_b)) { 0 } else { xav_a64_p_get(b, p0, p1, p2, p3, p4, p5) }) | xav_a64_p_get(di, p0, p1, p2, p3, p4, p5)))), (if al_truthy(&(tc_p)) { 4294967296 } else { 0 }))
    } else {
        xav_a64_sa_loadw(b, xav_a64_load_off(ins), w, p0, p1, p2, p3, p4, p5, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, tc_probe)
    }
} } else { (xav_a64_p_read_mask((vrm & 1073741823), p0, p1, p2, p3, p4, p5, 0), 0) }) }) });
    let (sp1, su1, tc1, st1) = {
    let __xar_case_k = op;
    if __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("and-r") || __xar_case_k == sym("csel") || __xar_case_k == sym("movk") || __xar_case_k == sym("mul") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("madd") || __xar_case_k == sym("msub") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("add-ext") || __xar_case_k == sym("sub-ext") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-d") || __xar_case_k == sym("fcmp-d") || __xar_case_k == sym("fadd-d") || __xar_case_k == sym("fsub-d") || __xar_case_k == sym("fmul-d") || __xar_case_k == sym("fdiv-d") || __xar_case_k == sym("fmov-dd") || __xar_case_k == sym("fmov-di") || __xar_case_k == sym("v-movi0") || __xar_case_k == sym("fmov-dx") || __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("scvtf-dx") || __xar_case_k == sym("fcvtzs-xd") || __xar_case_k == sym("v-dup-gpr") {
        (sp_sa, sp_unk, tc, 0)
    } else {
        xav_a64_sa_step_store(ins, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off)
    }
};
    let (q0, q1, q2, q3, q4, q5) = xav_a64_p_set_mask(w30, gv, p0, p1, p2, p3, p4, p5);
    if (dm == 0) {
        (vec![q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc1, sp1, su1, sr1, so1], st1, tr1)
    } else if (al_eq(op, sym("ldp-d-off")) &&
        ((xav_i3(ins) == 29) ||
            ((xav_i3(ins) == 31) && (sp_rel <= 0)) ||
            ((!sp_off.is_none()) && sp_off.contains_key(xav_i3(ins))))) {
        let b = xav_i3(ins);
        let bo = (if (b == 29) { 0 } else { (if (b == 31) { sp_rel } else { sp_off.get(b) }) });
        let lo = al_wrap((bo + al_wrap((8 * xav_i4(ins)))));
        let v1 = xav_a64_sa_stk_read(sp_sa, sp_unk, lo, 8);
        let v2 = xav_a64_sa_stk_read(sp_sa, sp_unk, al_wrap((lo + 8)), 8);
        let (a0, a1, ah) = xav_a64_fp_set(xav_i1(ins), v1, fp0, fp1, fph);
        let (n0, n1, nh) = xav_a64_fp_set(xav_i2(ins), v2, a0, a1, ah);
        (vec![q0, q1, q2, q3, q4, q5, n0, n1, nh, spm1, tcm1, tc1, sp1, su1, sr1, so1], st1, tr1)
    } else {
        let (fv, tr2) = {
    let __xar_case_k = op;
    if __xar_case_k == sym("fmov-dx") || __xar_case_k == sym("fmov-sx") || __xar_case_k == sym("scvtf-dx") {
        (xav_a64_p_get(xav_i2(ins), p0, p1, p2, p3, p4, p5), 0)
    } else if __xar_case_k == sym("v-dup-gpr") {
        (xav_a64_p_get(xav_i3(ins), p0, p1, p2, p3, p4, p5), 0)
    } else if __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldr-rs") || __xar_case_k == sym("ldr-rq") || __xar_case_k == sym("ldp-d-off") || __xar_case_k == sym("ldp-q-off") {
        let b = nth((if (al_eq(op, sym("ldp-d-off")) || al_eq(op, sym("ldp-q-off"))) { 3 } else { 2 }), ins);
        let di = xav_a64_dyn_index(ins);
        let ro_f64 = xav_a64_ro_sa_load_ok_p(ins, sp_off);
        if (al_truthy(&(ro_f64)) && (di < 0)) {
            (0, 0)
        } else if (di >= 0) {
            let tc_p = (
                (b == 28) ||
                ((!((tcm & xav_a64_reg_bit(b, None)) == 0)) || (!((tcm & xav_a64_reg_bit(di, None)) == 0)))
            );
            ((if ((b == 31) ||
                    (!((spm & xav_a64_reg_bit(b, None)) == 0)) ||
                    (!((spm & xav_a64_reg_bit(di, None)) == 0))) {
                xav_a64_sa_stk_all(sp_sa, sp_unk)
            } else {
                0
            } | ((if al_truthy(&(tc_p)) { (512 | xav_a64_sa_tc_out(tc)) } else { 0 }) | ((if al_truthy(&(ro_f64)) { 0 } else { xav_a64_p_get(b, p0, p1, p2, p3, p4, p5) }) | xav_a64_p_get(di, p0, p1, p2, p3, p4, p5)))), (if al_truthy(&(tc_p)) { 4294967296 } else { 0 }))
        } else {
            xav_a64_sa_loadw(b, xav_a64_load_off(ins), w, p0, p1, p2, p3, p4, p5, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, tc_probe)
        }
    } else {
        (xav_a64_fp_read_mask(xav_a64_fp_src_mask(ins), fp0, fp1, fph, 0), 0)
    }
};
        let (n0, n1, nh) = xav_a64_fp_set_mask(dm, fv, fp0, fp1, fph);
        (vec![q0, q1, q2, q3, q4, q5, n0, n1, nh, spm1, tcm1, tc1, sp1, su1, sr1, so1], st1, (tr1 | tr2))
    }
}

/// Read `(values prov tcrd)` of a `w`-byte load from `[b + off]`: preserves full 12-bit provenance and records any
/// unwritten TC slot read bit into `tcrd`.
// local
fn xav_a64_sa_loadw(b: i64, off: i64, w: i64, p0: i64, p1: i64, p2: i64, p3: i64, p4: i64, p5: i64, spm: i64, tcm: i64, tc: Val, sp_sa: Val, sp_unk: i64, sp_rel: i64, sp_off: Val, tc_probe: i64) -> (i64, i64) {
    if (b == 29) {
        (xav_a64_sa_stk_read(sp_sa, sp_unk, off, w), 0)
    } else if ((b == 31) && (sp_rel <= 0)) {
        (xav_a64_sa_stk_read(sp_sa, sp_unk, al_wrap((sp_rel + off)), w), 0)
    } else if ((!sp_off.is_none()) && sp_off.contains_key(b)) {
        (xav_a64_sa_stk_read(sp_sa, sp_unk, al_wrap((sp_off.get(b) + off)), w), 0)
    } else if ((b == 31) || ((b >= 0) && (b < 31) && (!((spm & xav_bit(b)) == 0)))) {
        (xav_a64_sa_stk_all(sp_sa, sp_unk), 0)
    } else if (b == 28) {
        xav_a64_sa_tc_read_info(tc, off, w, tc_probe)
    } else if ((b >= 0) && (b < 31) && (!((tcm & xav_bit(b)) == 0))) {
        ((512 | xav_a64_sa_tc_out(tc)), 4294967296)
    } else {
        (xav_a64_p_get(b, p0, p1, p2, p3, p4, p5), 0)
    }
}

/// Update unboxed `sp-rel` (`sp - x29`, `<= 0` known or `1` unknown) and `sp-off` across a 1-source GPR/SP arithmetic op.
// local
fn xav_a64_sa_step_sp_alu(op: Symbol, ins: Vec<Val>, d: i64, sr: i64, sp_rel: i64, sp_off: Val, fn_fl: i64) -> (i64, Val) {
    if ((d == 29) && al_eq(op, sym("mov-rr")) && (sr == 31)) {
        (0, sp_off)
    } else if ((d == 31) && al_eq(op, sym("mov-rr")) && (sr == 29)) {
        (0, sp_off)
    } else if ((d == 31) &&
        (al_eq(op, sym("add-i")) ||
            al_eq(op, sym("sub-i")) ||
            al_eq(op, sym("add-i12")) ||
            al_eq(op, sym("sub-i12"))) &&
        (sr == 31) &&
        (sp_rel <= 0)) {
        (al_wrap((sp_rel + (if al_eq(op, sym("add-i")) { xav_i3(ins) } else { (if al_eq(op, sym("sub-i")) { al_wrap((0 - xav_i3(ins))) } else { (if al_eq(op, sym("add-i12")) { al_wrap((4096 * xav_i3(ins))) } else { al_wrap((-4096 * xav_i3(ins))) }) }) }))), sp_off)
    } else if (d == 31) {
        (1, sp_off)
    } else if ((al_eq(op, sym("mov-rr")) ||
            al_eq(op, sym("add-i")) ||
            al_eq(op, sym("sub-i")) ||
            al_eq(op, sym("add-i12")) ||
            al_eq(op, sym("sub-i12"))) &&
        ((sr == 29) ||
            ((sr == 31) && (sp_rel <= 0)) ||
            ((!sp_off.is_none()) && sp_off.contains_key(sr)))) {
        let bo = (if (sr == 29) { 0 } else { (if (sr == 31) { sp_rel } else { sp_off.get(sr) }) });
        let dl = (if al_eq(op, sym("mov-rr")) { 0 } else { (if al_eq(op, sym("add-i")) { xav_i3(ins) } else { (if al_eq(op, sym("sub-i")) { al_wrap((0 - xav_i3(ins))) } else { (if al_eq(op, sym("add-i12")) { al_wrap((4096 * xav_i3(ins))) } else { al_wrap((-4096 * xav_i3(ins))) }) }) }) });
        let s0 = (if sp_off.is_none() { None } else { xav_a64_spoff_del(sp_off, d) });
        (sp_rel, map_put((if s0.is_none() { HashMap::new() } else { s0 }), d, al_wrap((bo + dl))))
    } else if (al_eq(op, sym("sub-i")) &&
        (d == 0) &&
        (xav_i3(ins) == 5) &&
        al_truthy(&(fixnump(sr))) &&
        (sr >= 0) &&
        (sr < 19) &&
        (!sp_off.is_none()) &&
        sp_off.contains_key(al_wrap((100 + sr)))) {
        let v = sp_off.get(al_wrap((100 + sr)));
        let s0 = xav_a64_spoff_del(sp_off, 0);
        (sp_rel, map_put((if s0.is_none() { HashMap::new() } else { s0 }), 201, v))
    } else if ((al_eq(op, sym("add-i")) || al_eq(op, sym("add-i12"))) &&
        al_truthy(&(fixnump(d))) &&
        (d >= 0) &&
        (d < 30) &&
        al_truthy(&(fixnump(sr))) &&
        (!sp_off.is_none()) &&
        (!(xav_a64_xstr_step_add(op, ins, al_map_get_or(sp_off, al_wrap((300 + sr)), 0)) == 0))) {
        let nm = xav_a64_xstr_step_add(op, ins, al_map_get_or(sp_off, al_wrap((300 + sr)), 0));
        let s0 = xav_a64_spoff_del(sp_off, d);
        (sp_rel, map_put((if s0.is_none() { HashMap::new() } else { s0 }), al_wrap((300 + d)), nm))
    } else if (al_eq(op, sym("mov-rr")) &&
        al_truthy(&(fixnump(d))) &&
        (d >= 0) &&
        (d < 30) &&
        al_truthy(&(fixnump(sr))) &&
        (!sp_off.is_none()) &&
        sp_off.contains_key(al_wrap((300 + sr)))) {
        let s0 = xav_a64_spoff_del(sp_off, d);
        (sp_rel, map_put((if s0.is_none() { HashMap::new() } else { s0 }), al_wrap((300 + d)), sp_off.get(al_wrap((300 + sr)))))
    } else if ((!((fn_fl & 2) == 0)) &&
        al_eq(op, sym("mov-rr")) &&
        (d >= 19) &&
        (d <= 25) &&
        al_truthy(&(fixnump(sr))) &&
        (sr >= 0) &&
        (sr < 19)) {
        let s0 = xav_a64_spoff_del(sp_off, d);
        (sp_rel, map_put((if s0.is_none() { HashMap::new() } else { s0 }), al_wrap((100 + sr)), d))
    } else if sp_off.is_none() {
        (sp_rel, None)
    } else {
        (sp_rel, xav_a64_spoff_del(sp_off, d))
    }
}

/// Pack `(z0, wr-reg, z11, ok-wr)` into high bits of `spm` (bit 31 = `x0 == 0`; bits 32..36 = callee-saved reg `19..25`
/// proven writable when `x0 != 0`; bit 37 = `x11 == 0`; bits 38..42 = callee-saved reg already proven writable on all
/// paths reaching here), keeping low 31 bits `spm[0..30]` unchanged.
// local
fn xav_a64_spm_pack(spm31: i64, z0: i64, wr: i64, z11: i64, okw: i64) -> i64 {
    ((spm31 & 2147483647) | ((if (z0 == 0) { 0 } else { 2147483648 }) | (al_wrap(((wr & 31) << 32)) | ((if (z11 == 0) { 0 } else { 137438953472 }) | al_wrap(((okw & 31) << 38))))))
}

/// Update `spm`'s high `(z0, wr, z11, okw)` metadata across a GPR write to register `d`: `(movz 0 0 0)` or `(mov-rr 0 11)`
/// with `z11=1` sets `z0=1`; `(movz 0 1 0)` sets `wr=okw`; `(movz 11 0 0)` sets `z11=1`; `(cset 0 "ne")` after
/// `(cmp-i 0 0)` and `(and-r 0 0 _)` preserve `wr`.
// local
fn xav_a64_spm_meta_step(op: Symbol, ins: Vec<Val>, imap: Vec<Val>, s: i64, i: i64, spm: i64, d: i64) -> i64 {
    let z0 = (if ((spm & 2147483648) == 0) { 0 } else { 1 });
    let wr = ((spm >> 32) & 31);
    let z11 = (if ((spm & 137438953472) == 0) { 0 } else { 1 });
    let okw = ((spm >> 38) & 31);
    let okw1 = (if (d == okw) { 31 } else { okw });
    let nt5 = (spm & 8796093022208);
    let nt5_1 = (spm & 17592186044416);
    if (d == 0) {
        let nt5b = if (al_eq(op, sym("movz")) &&
                (xav_i3(ins) == 0) &&
                al_truthy(&(fixnump(xav_i2(ins)))) &&
                (!((xav_i2(ins) & 7) == 5)) &&
                (!((xav_i2(ins) & 7) == 1))) {
            8796093022208
        } else {
            0
        };
        ((nt5b | nt5_1) | (if (al_eq(op, sym("movz")) && (xav_i2(ins) == 0) && (xav_i3(ins) == 0)) { xav_a64_spm_pack(spm, 1, 31, z11, okw1) } else { (if (al_eq(op, sym("movz")) && (xav_i2(ins) == 1) && (xav_i3(ins) == 0)) { xav_a64_spm_pack(spm, 0, okw1, z11, okw1) } else { (if (al_eq(op, sym("mov-rr")) && (xav_i2(ins) == 11) && (z11 == 1)) { xav_a64_spm_pack(spm, 1, 31, z11, okw1) } else { (if (al_eq(op, sym("mov-rr")) &&
            al_truthy(&(fixnump(xav_i2(ins)))) &&
            (xav_i2(ins) >= 0) &&
            (xav_i2(ins) < 30) &&
            (xav_a64_sa_find_k48(
                imap,
                al_wrap((i - 1)),
                (if (al_wrap((i - 20)) > 0) { al_wrap((i - 20)) } else { 0 }),
                xav_i2(ins)
            ) == 0)) { xav_a64_spm_pack(spm, 1, 31, z11, okw1) } else { (if (al_eq(op, sym("cset")) &&
            (xav_i2(ins) == "ne") &&
            (wr < 31) &&
            (i > s) &&
            al_truthy(&({
                let pv = al_at(imap, al_wrap((i - 1)));
                (al_eq(head(pv), sym("cmp-i")) && ((xav_i1(pv) == 0) && (xav_i2(pv) == 0)))
            }))) { xav_a64_spm_pack(spm, 0, wr, z11, okw1) } else { (if (al_eq(op, sym("and-r")) && (wr < 31) && ((xav_i2(ins) == 0) || (xav_i3(ins) == 0))) { xav_a64_spm_pack(spm, 0, wr, z11, okw1) } else { xav_a64_spm_pack(spm, 0, 31, z11, okw1) }) }) }) }) }) }))
    } else if (d == 1) {
        (spm & 17592186044415)
    } else if (d == 11) {
        ((nt5 | nt5_1) | xav_a64_spm_pack(spm, z0, (if (d == wr) { 31 } else { wr }), (if (al_eq(op, sym("movz")) && (xav_i2(ins) == 0) && (xav_i3(ins) == 0)) { 1 } else { 0 }), okw1))
    } else if ((d == wr) || (d == okw)) {
        ((nt5 | nt5_1) | xav_a64_spm_pack(spm, z0, (if (d == wr) { 31 } else { wr }), z11, okw1))
    } else {
        spm
    }
}

/// Resolve `(values wr-reg wr-slot)` for `(bl "rt_w1d_vec_writable")` at `imap[i]` following `(sub-i 0 r 5)`:
/// returns `wr-reg` in `19..25` directly or via `sp-off[100+r]` alias, and `wr-slot < 0` when `sp-off[100+r]` names a
/// spilled `x29` frame slot.
// local
fn xav_a64_sa_bl_wr_info(tgt: Val, imap: Vec<Val>, s: i64, i: i64, sp_off: Val) -> (i64, i64) {
    if ((tgt == "rt_w1d_vec_writable") && (i > s)) {
        let pv = al_at(imap, al_wrap((i - 1)));
        if (al_eq(head(pv), sym("sub-i")) &&
            (xav_i1(pv) == 0) &&
            (xav_i3(pv) == 5) &&
            al_truthy(&(fixnump(xav_i2(pv))))) {
            let r = xav_i2(pv);
            if ((r >= 19) && (r <= 25)) {
                (r, 0)
            } else if ((!sp_off.is_none()) && sp_off.contains_key(201)) {
                let v = sp_off.get(201);
                if (v < 0) {
                    (31, v)
                } else {
                    (v, 0)
                }
            } else if ((r >= 0) && (r < 19) && (!sp_off.is_none()) && sp_off.contains_key(al_wrap((100 + r)))) {
                let v = sp_off.get(al_wrap((100 + r)));
                if (v < 0) {
                    (31, v)
                } else {
                    (v, 0)
                }
            } else {
                (31, 0)
            }
        } else {
            (31, 0)
        }
    } else {
        (31, 0)
    }
}

/// Return callee-saved register `v` (19..25) when `bl "rt_w1d_vec_writable"` at `imap[i]` directly follows `(sub-i 0 v 5)`;
/// else `31` (none).
pub fn xav_a64_sa_bl_wr_reg(tgt: Val, imap: Vec<Val>, s: i64, i: i64) -> i64 {
    let (wr, _sl) = xav_a64_sa_bl_wr_info(tgt, imap, s, i, None);
    wr
}

/// Step a non-tail `bl` or `blr` call in `xav-a64-sa-blk-step`, returning `(values call-vec acc1)`.
// local
fn xav_a64_sa_step_call(fctx: Vec<Val>, op: Symbol, ins: Vec<Val>, s: i64, i: i64, p0: i64, p1: i64, fp0: i64, fp1: i64, fph: i64, spm: i64, tcm: i64, tc: Val, sp_sa: Val, sp_unk: i64, sp_off: Val, acc: Vec<Val>) -> (Vec<Val>, Vec<Val>) {
    let imap = al_at(fctx, 0);
    let is_bl = al_eq(op, sym("bl"));
    let tgt = (if al_truthy(&(is_bl)) { xav_i1(ins) } else { None });
    let (_u, sv, rt_pm) = if al_truthy(&(is_bl)) {
    xav_a64_sa_resolve_tgt(tgt, al_at(fctx, 2), al_at(fctx, 3), al_at(fctx, 5), al_at(fctx, 7), imap, i)
} else {
    {
        let ar = xav_a64_sa_ind_call_arity(
            imap,
            al_wrap((i - 1)),
            (if (al_wrap((i - 16)) > s) { al_wrap((i - 16)) } else { s })
        );
        let cs = xav_a64_sa_cstin_for(al_at(fctx, 5), al_at(fctx, 7), ar);
        (None, vec![
            al_at(fctx, 3),
            0,
            0,
            0,
            0,
            cs,
            -281474976710657,
            (if ((cs & 512) == 0) { 0 } else { 8589934591 })
        ], 0)
    }
};
    let st_p = if al_truthy(&(is_bl)) {
        ((tgt == "rt_call_clo") || ((tgt == "rt_b_funcall") || (tgt == "rt_b_apply")))
    } else {
        None
    };
    let (np0a, np1, nfp0, nfp1, nfph, ntc, nstin, ptcr) = xav_a64_sa_call_effect(
    sv,
    rt_pm,
    p0,
    p1,
    fp0,
    fp1,
    fph,
    tc,
    st_p,
    if al_truthy(&(st_p)) {
        xav_a64_sa_staged_prov(tgt, imap, s, i, (if sv.is_none() { 0 } else { (al_at(sv, 5) & 1023) }), sp_sa, sp_unk, sp_off)
    } else {
        0
    },
    al_at(fctx, 6)
);
    let np0 = if (al_truthy(&(is_bl)) &&
            ((tgt == "rt_b_at") || (tgt == "rt_b_vec_ref")) &&
            ((p0 & 1023) == 0) &&
            ((!((spm & 8796093022208) == 0)) || al_truthy(&(xav_a64_tcm_nt5_p(tcm, 0))))) {
        0
    } else {
        np0a
    };
    let (wr, wsl) = (if al_truthy(&(is_bl)) { xav_a64_sa_bl_wr_info(tgt, imap, s, i, sp_off) } else { (31, 0) });
    let acc0 = (if (nstin == 0) { acc } else { map_put(acc, 5, (al_at(acc, 5) | nstin)) });
    let acc1 = (if (ptcr == 0) { acc0 } else { map_put(acc0, 7, (al_at(acc0, 7) | ptcr)) });
    let nt5 = if (vecp(sv) &&
            ((al_at(sv, 0) & 2199023255552) == 0) &&
            al_truthy(&(xav_a64_sa_in_nt5_p((al_at(sv, 1) & 1023), p0, p1, fp0, fp1, fph, tc, tcm)))) {
        8796093022208
    } else {
        0
    };
    let nt5_1 = if (vecp(sv) &&
            ((al_at(sv, 0) & 4398046511104) == 0) &&
            al_truthy(&(xav_a64_sa_in_nt5_p(((al_at(sv, 1) >> 10) & 1023), p0, p1, fp0, fp1, fph, tc, tcm)))) {
        17592186044416
    } else {
        0
    };
    let spm1 = (xav_a64_spm_pack(((spm & 1073217536) | 536870912), 0, wr, 0, ((spm >> 38) & 31)) | (nt5 | nt5_1));
    let nhi = (((tcm >> 30) & 536346624) | ((if ((!(nt5 == 0)) || ((np0 & 2047) == 0)) { 1 } else { 0 }) | (if ((!(nt5_1 == 0)) || (((np0 >> 12) & 2047) == 0)) { 2 } else { 0 })));
    let tcm1 = ((((tcm & 1073741823) & 1073217536) | 268435456) | al_wrap((nhi << 30)));
    let so0 = (if sp_off.is_none() { None } else { xav_a64_spoff_del_mask(sp_off, 524287) });
    let so1 = if (wsl < 0) {
        map_put((if so0.is_none() { HashMap::new() } else { so0 }), 200, wsl)
    } else {
        so0
    };
    (vec![np0, np1, nfp0, nfp1, nfph, spm1, tcm1, ntc, so1], acc1)
}

/// Step a terminator branch (`b`, `bcond`, `cbz`, `cbnz`, `tbz`, `tbnz`, `br`) in `xav-a64-sa-blk-step`, folding
/// direct or indirect tail transfers into `acc` and returning `(values st-out acc1 dead-p)`.
// local
fn xav_a64_sa_step_branch(fctx: Vec<Val>, op: Symbol, ins: Vec<Val>, s: i64, i: i64, p0: i64, p1: i64, p2: i64, p3: i64, p4: i64, p5: i64, fp0: i64, fp1: i64, fph: i64, spm: i64, tcm: i64, tc: Val, sp_sa: Val, sp_unk: i64, sp_rel: i64, sp_off: Val, x0k: i64, acc: Vec<Val>) -> (Vec<Val>, Vec<Val>, bool) {
    let imap = al_at(fctx, 0);
    let st_out = vec![p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k];
    if al_eq(op, sym("br")) {
        if (al_truthy(&(xav_a64_match_jtbl_br_p(imap, i, xav_i1(ins)))) ||
            (xav_a64_catch_unwind_len(imap, s, al_wrap((i + 1))) > 0)) {
            (st_out, acc, true)
        } else {
            let ar = xav_a64_sa_ind_call_arity(
                imap,
                al_wrap((i - 1)),
                (if (al_wrap((i - 16)) > s) { al_wrap((i - 16)) } else { s })
            );
            let cs = xav_a64_sa_cstin_for(al_at(fctx, 5), al_at(fctx, 7), ar);
            let (np0, np1, nfp0, nfp1, nfph, ntc, nstin, ptcr) = xav_a64_sa_call_effect(
    vec![
        al_at(fctx, 3),
        0,
        0,
        0,
        0,
        cs,
        -281474976710657,
        (if ((cs & 512) == 0) { 0 } else { 8589934591 })
    ],
    0,
    p0,
    p1,
    fp0,
    fp1,
    fph,
    tc,
    None,
    0,
    al_at(fctx, 6)
);
            let acc0 = (if (nstin == 0) { acc } else { map_put(acc, 5, (al_at(acc, 5) | nstin)) });
            let acc0b = (if (ptcr == 0) { acc0 } else { map_put(acc0, 7, (al_at(acc0, 7) | ptcr)) });
            let nt5 = (((al_at(fctx, 3) & 2199023255552) == 0) && ((np0 & 1023) == 0));
            let nt5_1 = (((al_at(fctx, 3) & 4398046511104) == 0) && (((np0 >> 12) & 1023) == 0));
            let acc1 = xav_a64_sa_acc_ret(
                np0,
                np1,
                nfp0,
                nfp1,
                nfph,
                ntc,
                -281474976710657,
                nt5,
                nt5_1,
                al_at(fctx, 4),
                acc0b
            );
            (st_out, acc1, true)
        }
    } else {
        let tgt = {
            let __xar_case_k = op;
            if __xar_case_k == sym("b") {
                xav_i1(ins)
            } else if __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") {
                xav_i3(ins)
            } else {
                xav_i2(ins)
            }
        };
        if (stringp(tgt) &&
            (!(al_at(fctx, 1)).contains_key(xav_lbl_key(tgt))) &&
            (!al_truthy(&(xav_a64_trap_lbl_p(tgt))))) {
            let (_u, sv, rt_pm) = xav_a64_sa_resolve_tgt(tgt, al_at(fctx, 2), al_at(fctx, 3), al_at(fctx, 5), al_at(fctx, 7), imap, i);
            let st_p = ((tgt == "rt_call_clo") || ((tgt == "rt_b_funcall") || (tgt == "rt_b_apply")));
            let (np0, np1, nfp0, nfp1, nfph, ntc, nstin, ptcr) = xav_a64_sa_call_effect(
    sv,
    rt_pm,
    p0,
    p1,
    fp0,
    fp1,
    fph,
    tc,
    st_p,
    if al_truthy(&(st_p)) {
        xav_a64_sa_staged_prov(tgt, imap, s, i, (if sv.is_none() { 0 } else { (al_at(sv, 5) & 1023) }), sp_sa, sp_unk, sp_off)
    } else {
        0
    },
    al_at(fctx, 6)
);
            let acc0 = (if (nstin == 0) { acc } else { map_put(acc, 5, (al_at(acc, 5) | nstin)) });
            let acc0b = (if (ptcr == 0) { acc0 } else { map_put(acc0, 7, (al_at(acc0, 7) | ptcr)) });
            let tk = (if (vecp(sv) && (sv.len() >= 7)) { al_at(sv, 6) } else { -281474976710657 });
            let nt5 = if vecp(sv) {
                if ((al_at(sv, 0) & 2199023255552) == 0) {
                    xav_a64_sa_in_nt5_p((al_at(sv, 1) & 1023), p0, p1, fp0, fp1, fph, tc, tcm)
                } else {
                    None
                }
            } else {
                None
            };
            let nt5_1 = if vecp(sv) {
                if ((al_at(sv, 0) & 4398046511104) == 0) {
                    xav_a64_sa_in_nt5_p(((al_at(sv, 1) >> 10) & 1023), p0, p1, fp0, fp1, fph, tc, tcm)
                } else {
                    None
                }
            } else {
                None
            };
            let acc1 = xav_a64_sa_acc_ret(np0, np1, nfp0, nfp1, nfph, ntc, tk, nt5, nt5_1, al_at(fctx, 4), acc0b);
            (st_out, acc1, al_eq(op, sym("b")))
        } else {
            (st_out, acc, if al_eq(op, sym("b")) {
                (if stringp(tgt) { xav_a64_trap_lbl_p(tgt) } else { None })
            } else {
                None
            })
        }
    }
}

/// Step `(spm, sp-off, tcm)` across `(adr-lbl d lbl)` or `(adr-lbl-add d lbl add)` in `xav-a64-sa-blk-step`.
// local
fn xav_a64_sa_step_adr(op: Symbol, ins: Vec<Val>, imap: Vec<Val>, s: i64, i: i64, spm: i64, sp_off: Val, tcm: i64, xlens: XaiStrIntMap, fn_fl: i64) -> (i64, Val, i64) {
    let d = xav_i1(ins);
    let spm0 = if ((!((fn_fl & 2) == 0)) || (d == 0) || (d == 1) || (d == 11)) {
        xav_a64_spm_meta_step(op, ins, imap, s, i, spm, d)
    } else {
        spm
    };
    let nt_ok = (al_eq(op, sym("adr-lbl")) || ((!((xav_i3(ins) & 7) == 5)) && (!((xav_i3(ins) & 7) == 1))));
    let spm1 = (if (d == 0) { (if al_truthy(&(nt_ok)) { (spm0 | 8796093022208) } else { (spm0 & 26388279066623) }) } else { (if (d == 1) { (if al_truthy(&(nt_ok)) { (spm0 | 17592186044416) } else { (spm0 & 17592186044415) }) } else { spm0 }) });
    let so0 = (if sp_off.is_none() { None } else { xav_a64_spoff_del(sp_off, d) });
    let so1 = (if (al_eq(op, sym("adr-lbl-add")) &&
        al_truthy(&(fixnump(d))) &&
        (d >= 0) &&
        (d < 30) &&
        (xav_i3(ins) == 2) &&
        stringp(xav_i2(ins)) &&
        al_truthy(&(xav_amir_user_ns_p(xav_i2(ins), "xstr_")))) { {
        let bl = al_map_get_or(xlens, xav_i2(ins), -1);
        if ((bl > 0) && (bl <= 16777215)) {
            map_put((if so0.is_none() { HashMap::new() } else { so0 }), al_wrap((300 + d)), al_wrap((-281474976720000 - bl)))
        } else {
            so0
        }
    } } else { (if (al_eq(op, sym("adr-lbl")) &&
        al_truthy(&(fixnump(d))) &&
        (d >= 0) &&
        (d < 30) &&
        stringp(xav_i2(ins)) &&
        al_truthy(&(xav_amir_user_ns_p(xav_i2(ins), "xba_dfk_")))) { map_put((if so0.is_none() { HashMap::new() } else { so0 }), al_wrap((300 + d)), -281474976710667) } else { so0 }) });
    let tcm1 = (if al_truthy(&(fixnump(d))) { xav_a64_tcm_set_nt5(tcm, d, nt_ok) } else { tcm });
    (spm1, so1, tcm1)
}

/// Step one 2-source GPR ALU / `csel` instruction in `xav-a64-sa-blk-step`, returning `(values v spm1 tcm1 so1 xk1)`.
// local
fn xav_a64_sa_step_alu2(op: Val, ins: Vec<Val>, imap: Vec<Val>, s: i64, i: i64, d: i64, p0: i64, p1: i64, p2: i64, p3: i64, p4: i64, p5: i64, spm: i64, tcm: i64, sp_off: Val, x0k: i64, has_wr: bool) -> (i64, i64, i64, Val, i64) {
    let s1 = xav_i2(ins);
    let s2 = xav_i3(ins);
    let db = xav_bit(d);
    let k = (db ^ 2147483647);
    let bm = ((if (al_truthy(&(fixnump(s1))) && (s1 >= 0) && (s1 < 31)) { xav_bit(s1) } else { 0 }) | (if (al_truthy(&(fixnump(s2))) && (s2 >= 0) && (s2 < 31)) { xav_bit(s2) } else { 0 }));
    let v = (xav_a64_p_get(s1, p0, p1, p2, p3, p4, p5) | xav_a64_p_get(s2, p0, p1, p2, p3, p4, p5));
    let ns0 = ((spm & (k | 35182224605184)) | 536870912);
    let ns1 = (if ((!((spm & bm) == 0)) || (s1 == 31) || (s2 == 31)) { (ns0 | db) } else { ns0 });
    let ns = if (al_truthy(&(has_wr)) || (d == 0) || (d == 1) || (d == 11)) {
        xav_a64_spm_meta_step(op, ins, imap, s, i, ns1, d)
    } else {
        ns1
    };
    let nt0 = (((tcm & 1073741823) & k) | (268435456 | (tcm & 576460751229681664)));
    let tcm1 = xav_a64_sa_csel_tcm(
        op,
        d,
        s1,
        s2,
        p0,
        p1,
        p2,
        p3,
        p4,
        p5,
        (if (!(((tcm & 1073741823) & bm) == 0)) { (nt0 | db) } else { nt0 })
    );
    (v, ns, tcm1, (if sp_off.is_none() { None } else { xav_a64_spoff_del(sp_off, d) }), (if (d == 0) { -281474976710657 } else { x0k }))
}

/// Compute `x0k` after a 1-source ALU op writing `d` from `sr` (propagating `sp-off[390]` on `mov-rr 0 1` across blocks).
// local
fn xav_a64_sa_alu1_x0k(op: Symbol, d: i64, sr: Val, imap: Vec<Val>, i: i64, sp_off: Val, x0k: i64) -> i64 {
    if (!(d == 0)) {
        x0k
    } else if (al_eq(op, sym("mov-rr")) && (sr == 1) && (!sp_off.is_none()) && sp_off.contains_key(390)) {
        sp_off.get(390)
    } else if (al_eq(op, sym("mov-rr")) && al_truthy(&(fixnump(sr))) && (sr >= 0) && (sr < 30)) {
        xav_a64_sa_find_k48(
            imap,
            al_wrap((i - 1)),
            (if (al_wrap((i - 12)) > 0) { al_wrap((i - 12)) } else { 0 }),
            sr
        )
    } else {
        -281474976710657
    }
}

/// Resolve `x1` error-discriminant `x0` constant at `ret`: direct `x0k`, else `sp-off[391]` when `(391, 392, 393=0)` covers `x1`.
// local
fn xav_a64_sa_ret_errk(x0k: i64, sp_off: Val) -> i64 {
    if al_truthy(&(xav_a64_k48_p(x0k))) {
        x0k
    } else if ((!sp_off.is_none()) &&
        sp_off.contains_key(391) &&
        sp_off.contains_key(392) &&
        (al_map_get_or(sp_off, 393, 1) == 0) &&
        (!((sp_off.get(392) & 2) == 0))) {
        sp_off.get(391)
    } else {
        x0k
    }
}

/// Step provenance state across block `imap[i..e)` (where `fctx` is `(vec imap l2b sums clo-gen ret-m clo-stin tc-probe clo-astin)`),
/// accumulating return, downward-store, TC-read, and `x0`-discriminant summary into 8-vec `acc`.
// local
fn xav_a64_sa_blk_step(fctx: Vec<Val>, s: i64, i: i64, e: i64, p0: i64, p1: i64, p2: i64, p3: i64, p4: i64, p5: i64, fp0: i64, fp1: i64, fph: i64, spm: i64, tcm: i64, tc: Val, sp_sa: Val, sp_unk: i64, sp_rel: i64, sp_off: Val, x0k: i64, acc: Vec<Val>) -> (Vec<Val>, Vec<Val>, bool) {
    if (i >= e) {
        (vec![p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k], acc, None)
    } else {
        let imap = al_at(fctx, 0);
        let ins = al_at(imap, i);
        let op = head(ins);
        let fn_fl = al_at(fctx, 9);
        let is_ro = (!((fn_fl & 1) == 0));
        let has_wr = (!((fn_fl & 2) == 0));
        let __xar_case_k = op;
        if __xar_case_k == sym("lbl") || __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmp-r") || __xar_case_k == sym("tst-bm") || __xar_case_k == sym("cmp-sp") || __xar_case_k == sym("ccmp-i") || __xar_case_k == sym("nop") || __xar_case_k == sym("align32") || __xar_case_k == sym("fcmp-d") || __xar_case_k == sym("fcmp-s") || __xar_case_k == sym("cmn-i") || __xar_case_k == sym("cmn-r") || __xar_case_k == sym("tst-r") || __xar_case_k == sym("cmp-r-lsl") {
            xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k, acc)
        } else if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("mvn-r") {
            let d = xav_i1(ins);
            let sr = xav_i2(ins);
            let (sr1, so1a) = xav_a64_sa_step_sp_alu(op, ins, d, sr, sp_rel, sp_off, fn_fl);
            let so1b = if (al_eq(op, sym("mov-rr")) && (d == 1)) {
                xav_a64_sa_alu1_spoff(op, imap, i, d, sr, so1a)
            } else {
                so1a
            };
            let so1 = if al_truthy(&(is_ro)) {
                xav_a64_sa_step_ro_ubnd(op, ins, imap, i, sp_off, so1b)
            } else {
                so1b
            };
            if (al_truthy(&(fixnump(d))) && (d >= 0) && (d < 30)) {
                let db = xav_bit(d);
                let k = (db ^ 2147483647);
                let sb = (if (al_truthy(&(fixnump(sr))) && (sr >= 0) && (sr < 31)) { xav_bit(sr) } else { 0 });
                let v = if (al_eq(op, sym("and-bm")) &&
                        (xav_i4(ins) <= 7) &&
                        (al_wrap((xav_i4(ins) + (al_wrap((64 - xav_i3(ins))) & 63))) < 12)) {
                    0
                } else {
                    xav_a64_p_get(sr, p0, p1, p2, p3, p4, p5)
                };
                let is_bm = (al_eq(op, sym("and-bm")) || (al_eq(op, sym("ubfm")) || al_eq(op, sym("sbfm"))));
                let ns0 = ((spm & (k | 35182224605184)) | 536870912);
                let ns1 = if ((!((spm & sb) == 0)) || ((sr == 31) && (!al_truthy(&(is_bm))))) {
                    (ns0 | db)
                } else {
                    ns0
                };
                let ns = if (al_truthy(&(has_wr)) || (d == 0) || (d == 1) || (d == 11)) {
                    xav_a64_spm_meta_step(op, ins, imap, s, i, ns1, d)
                } else {
                    ns1
                };
                let nt = if ((v == 0) &&
                        (((tcm & 1073741823) & (db | sb)) == 0) &&
                        ((d >= 29) || (!(((tcm >> 30) & db) == 0)))) {
                    tcm
                } else {
                    xav_a64_sa_alu1_tcm(op, ins, d, sr, v, is_bm, tcm)
                };
                let xk1 = xav_a64_sa_alu1_x0k(op, d, sr, imap, i, sp_off, x0k);
                if (v == xav_a64_p_get(d, p0, p1, p2, p3, p4, p5)) {
                    xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, ns, nt, tc, sp_sa, sp_unk, sr1, so1, xk1, acc)
                } else {
                    let (q0, q1, q2, q3, q4, q5) = xav_a64_p_set(d, v, p0, p1, p2, p3, p4, p5);
                    xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, ns, nt, tc, sp_sa, sp_unk, sr1, so1, xk1, acc)
                }
            } else {
                xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sr1, so1, x0k, acc)
            }
        } else if __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") {
            let d = xav_i1(ins);
            if (al_truthy(&(fixnump(d))) && (d >= 0) && (d < 30)) {
                let k = (xav_bit(d) ^ 2147483647);
                let w = (if (al_eq(op, sym("ldur-x")) || al_eq(op, sym("ldr-x"))) { 8 } else { xav_a64_load_width(op) });
                let off = if (al_eq(op, sym("ldur-x")) || al_eq(op, sym("ldr-x"))) {
                    xav_i3(ins)
                } else {
                    xav_a64_load_off(ins)
                };
                let ns0 = ((spm & (k | 35182224605184)) | 536870912);
                let spm1a = if (al_truthy(&(has_wr)) || (d == 0) || (d == 1) || (d == 11)) {
                    xav_a64_spm_meta_step(op, ins, imap, s, i, ns0, d)
                } else {
                    ns0
                };
                let tcm1a = (((tcm & 1073741823) & k) | (268435456 | (tcm & 576460751229681664)));
                let xk1 = (if (d == 0) { -281474976710657 } else { x0k });
                let (so1a, spm1, tcm1) = xav_a64_sa_ld_spoff(op, ins, d, off, sp_off, spm1a, tcm1a, has_wr);
                let so1 = if al_truthy(&(is_ro)) {
                    xav_a64_sa_step_ro_ubnd(op, ins, imap, i, sp_off, so1a)
                } else {
                    so1a
                };
                let (v, tr) = xav_a64_sa_loadw(xav_i2(ins), off, w, p0, p1, p2, p3, p4, p5, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, al_at(fctx, 6));
                let acc1 = (if (tr == 0) { acc } else { map_put(acc, 7, (al_at(acc, 7) | tr)) });
                if (v == xav_a64_p_get(d, p0, p1, p2, p3, p4, p5)) {
                    xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm1, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, xk1, acc1)
                } else {
                    let (q0, q1, q2, q3, q4, q5) = xav_a64_p_set(d, v, p0, p1, p2, p3, p4, p5);
                    xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, xk1, acc1)
                }
            } else {
                xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k, acc)
            }
        } else if __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-x") || __xar_case_k == sym("stp-off") || __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("stp-d-off") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("str-q") || __xar_case_k == sym("stur-q") || __xar_case_k == sym("stp-q-off") || __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rb") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("str-rh") {
            let (sp1, su1, tc1, st1) = xav_a64_sa_step_store(ins, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off);
            let st_m = ((st1 & 1023) | (if ((st1 & 2048) == 0) { 0 } else { 512 }));
            let acc0 = (if (st_m == 0) { acc } else { map_put(acc, 5, (al_at(acc, 5) | st_m)) });
            let acc1 = (if ((st1 & 2048) == 0) { acc0 } else { map_put(acc0, 7, (al_at(acc0, 7) | 4294967296)) });
            let so1 = xav_a64_sa_spoff_store(op, ins, sp_rel, sp_off, spm, tcm, p0, p1, p2, p3, p4, p5);
            xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc1, sp1, su1, sp_rel, so1, x0k, acc1)
        } else if __xar_case_k == sym("bcond") || __xar_case_k == sym("b") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("br") {
            xav_a64_sa_step_branch(fctx, op, ins, s, i, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k, acc)
        } else if __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("cset") {
            let d = xav_i1(ins);
            if (al_truthy(&(fixnump(d))) && (d >= 0) && (d < 30)) {
                let k = (xav_bit(d) ^ 2147483647);
                let so0 = (if sp_off.is_none() { None } else { xav_a64_spoff_del(sp_off, d) });
                let so1a = if ((d == 1) && al_eq(op, sym("movz")) && (xav_i3(ins) <= 2) && (xav_i2(ins) >= 256)) {
                    map_put((if so0.is_none() { HashMap::new() } else { so0 }), 390, al_wrap((xav_i2(ins) << (al_wrap((xav_i3(ins) * 16)) & 63))))
                } else {
                    so0
                };
                let so1 = if al_truthy(&(is_ro)) {
                    xav_a64_sa_step_ro_ubnd(op, ins, imap, i, sp_off, so1a)
                } else {
                    so1a
                };
                let ns0 = ((spm & (k | 35182224605184)) | 536870912);
                let spm1 = if (al_truthy(&(has_wr)) || (d == 0) || (d == 1) || (d == 11)) {
                    xav_a64_spm_meta_step(op, ins, imap, s, i, ns0, d)
                } else {
                    ns0
                };
                let tcm1 = if ((((tcm & 1073741823) & xav_bit(d)) == 0) &&
                        ((d >= 29) || (!(((tcm >> 30) & xav_bit(d)) == 0)))) {
                    tcm
                } else {
                    xav_a64_tcm_set_nt5((((tcm & 1073741823) & k) | (268435456 | (tcm & 576460751229681664))), d, true)
                };
                let xk1 = (if (d == 0) { xav_a64_sa_step_x0k(op, ins, x0k) } else { x0k });
                if (xav_a64_p_get(d, p0, p1, p2, p3, p4, p5) == 0) {
                    xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm1, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, xk1, acc)
                } else {
                    let (q0, q1, q2, q3, q4, q5) = xav_a64_p_set(d, 0, p0, p1, p2, p3, p4, p5);
                    xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, xk1, acc)
                }
            } else {
                xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k, acc)
            }
        } else if __xar_case_k == sym("bl") || __xar_case_k == sym("blr") {
            if (al_eq(op, sym("bl")) && stringp(xav_i1(ins)) && al_truthy(&(xav_a64_trap_lbl_p(xav_i1(ins))))) {
                (vec![p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k], acc, true)
            } else {
                let (cv, acc1) = xav_a64_sa_step_call(fctx, op, ins, s, i, p0, p1, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_off, acc);
                xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, al_at(cv, 0), al_at(cv, 1), 0, (p3 & 1152640029630136320), p4, p5, al_at(cv, 2), al_at(cv, 3), al_at(cv, 4), al_at(cv, 5), al_at(cv, 6), al_at(cv, 7), sp_sa, sp_unk, sp_rel, al_at(cv, 8), -281474976710657, acc1)
            }
        } else if __xar_case_k == sym("ldp-off") || __xar_case_k == sym("ldp-post") {
            let r1 = xav_i1(ins);
            let r2 = xav_i2(ins);
            let b = xav_i3(ins);
            let off = (if al_eq(op, sym("ldp-off")) { al_wrap((8 * xav_i4(ins))) } else { 0 });
            let k = ((xav_a64_reg_bit(r1, None) | xav_a64_reg_bit(r2, None)) ^ 2147483647);
            let sr1 = if (al_eq(op, sym("ldp-post")) && (b == 31) && (sp_rel <= 0)) {
                al_wrap((sp_rel + al_wrap((8 * xav_i4(ins)))))
            } else {
                sp_rel
            };
            let so1 = xav_a64_sa_ldp_spoff(
                op,
                ins,
                (if sp_off.is_none() { None } else { xav_a64_spoff_del(xav_a64_spoff_del(sp_off, r1), r2) }),
                sp_off
            );
            let tcm1 = xav_a64_sa_ldp_tcm(
                op,
                r1,
                r2,
                b,
                off,
                sp_off,
                (((tcm & 1073741823) & k) | (268435456 | (tcm & 576460751229681664)))
            );
            let ns0 = ((spm & (k | 35182224605184)) | 536870912);
            let spm1 = if (al_truthy(&(has_wr)) ||
                    (r1 == 0) ||
                    (r2 == 0) ||
                    (r1 == 1) ||
                    (r2 == 1) ||
                    (r1 == 11) ||
                    (r2 == 11)) {
                xav_a64_spm_meta_step(op, ins, imap, s, i, xav_a64_spm_meta_step(op, ins, imap, s, i, ns0, r1), r2)
            } else {
                ns0
            };
            let xk1 = (if ((r1 == 0) || (r2 == 0)) { -281474976710657 } else { x0k });
            let (v1, tr1) = xav_a64_sa_loadw(b, off, 8, p0, p1, p2, p3, p4, p5, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, al_at(fctx, 6));
            let (v2, tr2) = xav_a64_sa_loadw(b, al_wrap((off + 8)), 8, p0, p1, p2, p3, p4, p5, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, al_at(fctx, 6));
            let acc1 = (if ((tr1 | tr2) == 0) { acc } else { map_put(acc, 7, (al_at(acc, 7) | (tr1 | tr2))) });
            let (a0, a1, a2, a3, a4, a5) = xav_a64_p_set(r1, v1, p0, p1, p2, p3, p4, p5);
            let (q0, q1, q2, q3, q4, q5) = xav_a64_p_set(r2, v2, a0, a1, a2, a3, a4, a5);
            xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc, sp_sa, sp_unk, sr1, so1, xk1, acc1)
        } else if __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("adds-r") || __xar_case_k == sym("subs-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("mul") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("lsl-r") || __xar_case_k == sym("lsr-r") || __xar_case_k == sym("asr-r") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("add-ext") || __xar_case_k == sym("sub-ext") || __xar_case_k == sym("csel") {
            let d = xav_i1(ins);
            if (al_truthy(&(fixnump(d))) && (d >= 0) && (d < 30)) {
                let (v, ns, tcm1, so1, xk1) = xav_a64_sa_step_alu2(op, ins, imap, s, i, d, p0, p1, p2, p3, p4, p5, spm, tcm, sp_off, x0k, has_wr);
                if (v == xav_a64_p_get(d, p0, p1, p2, p3, p4, p5)) {
                    xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, ns, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, xk1, acc)
                } else {
                    let (q0, q1, q2, q3, q4, q5) = xav_a64_p_set(d, v, p0, p1, p2, p3, p4, p5);
                    xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, ns, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, xk1, acc)
                }
            } else {
                xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k, acc)
            }
        } else if __xar_case_k == sym("ret") {
            (vec![p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k], xav_a64_sa_acc_ret(
                p0,
                p1,
                fp0,
                fp1,
                fph,
                tc,
                xav_a64_sa_ret_errk(x0k, sp_off),
                (if (!((spm & 8796093022208) == 0)) { true } else { xav_a64_tcm_nt5_p(tcm, 0) }),
                (if (!((spm & 17592186044416) == 0)) { true } else { xav_a64_tcm_nt5_p(tcm, 1) }),
                al_at(fctx, 4),
                acc
            ), true)
        } else if __xar_case_k == sym("brk") {
            (vec![p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k], acc, true)
        } else if __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") {
            let d = xav_i1(ins);
            let (spm1, so1, tcm1) = xav_a64_sa_step_adr(op, ins, imap, s, i, spm, sp_off, tcm, al_at(fctx, 8), fn_fl);
            let (q0, q1, q2, q3, q4, q5) = xav_a64_p_set(d, 1024, p0, p1, p2, p3, p4, p5);
            xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, (if (d == 0) { -281474976710657 } else { x0k }), acc)
        } else if __xar_case_k == sym("movk") {
            let d = xav_i1(ins);
            xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, if (al_truthy(&(fixnump(d))) && (al_truthy(&(has_wr)) || (d == 0) || (d == 1) || (d == 11))) {
                xav_a64_spm_meta_step(op, ins, imap, s, i, spm, d)
            } else {
                spm
            }, if (al_truthy(&(fixnump(d))) && (xav_i3(ins) == 0)) {
                xav_a64_tcm_set_nt5(tcm, d, None)
            } else {
                tcm
            }, tc, sp_sa, sp_unk, sp_rel, xav_a64_sa_movk_spoff(ins, d, sp_off), xav_a64_sa_step_x0k(op, ins, x0k), acc)
        } else {
            let (nv, st1, tr1) = xav_a64_sa_step_generic(ins, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, al_at(fctx, 6), if (al_eq(op, sym("ldr-rb")) ||
        al_eq(op, sym("ldr-rx")) ||
        al_eq(op, sym("ldr-rw")) ||
        al_eq(op, sym("ldr-rh"))) {
    xav_a64_ro_sa_load_ok_p(ins, sp_off)
} else {
    None
});
            let st_m = ((st1 & 1023) | (if ((st1 & 2048) == 0) { 0 } else { 512 }));
            let tr_m = (if ((st1 & 2048) == 0) { tr1 } else { (tr1 | 4294967296) });
            let acc0 = (if (st_m == 0) { acc } else { map_put(acc, 5, (al_at(acc, 5) | st_m)) });
            let acc1 = (if (tr_m == 0) { acc0 } else { map_put(acc0, 7, (al_at(acc0, 7) | tr_m)) });
            let so1 = if al_truthy(&(is_ro)) {
                xav_a64_sa_step_ro_ubnd(op, ins, imap, i, sp_off, al_at(nv, 15))
            } else {
                al_at(nv, 15)
            };
            let xk1 = (if ((xav_a64_gpr_write_mask(ins) & 1) == 0) { x0k } else { -281474976710657 });
            xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, al_at(nv, 0), al_at(nv, 1), al_at(nv, 2), al_at(nv, 3), al_at(nv, 4), al_at(nv, 5), al_at(nv, 6), al_at(nv, 7), al_at(nv, 8), al_at(nv, 9), al_at(nv, 10), al_at(nv, 11), al_at(nv, 12), al_at(nv, 13), al_at(nv, 14), so1, xk1, acc1)
        }
    }
}

/// Join successor states `sv` into `in-m`, inserting changed blocks into ascending ready list `inq`.
// local
fn xav_a64_sa_push_q(succs: Vec<Val>, sv: Vec<Val>, in_m: HashMap<Val, Val>, inq: Vec<Val>) -> (HashMap<Val, Val>, Vec<Val>) {
    if succs.is_none() {
        (in_m, inq)
    } else {
        let sb = head(succs);
        if (!in_m.contains_key(sb)) {
            xav_a64_sa_push_q(tail(succs), sv, map_put(in_m, sb, sv), xav_a64_sa_ins_blk(sb, inq))
        } else {
            let ov = in_m.get(sb);
            if al_eq(ov, sv) {
                xav_a64_sa_push_q(tail(succs), sv, in_m, inq)
            } else {
                let n0 = (al_at(ov, 0) | al_at(sv, 0));
                let n1 = (al_at(ov, 1) | al_at(sv, 1));
                let n2 = (al_at(ov, 2) | al_at(sv, 2));
                let n3 = (al_at(ov, 3) | al_at(sv, 3));
                let n4 = (al_at(ov, 4) | al_at(sv, 4));
                let n5 = (al_at(ov, 5) | al_at(sv, 5));
                let nf0 = (al_at(ov, 6) | al_at(sv, 6));
                let nf1 = (al_at(ov, 7) | al_at(sv, 7));
                let nfh = (al_at(ov, 8) | al_at(sv, 8));
                let nsp0 = ((al_at(ov, 9) & 2147483647) | (al_at(sv, 9) & 2147483647));
                let z0_a = (!((al_at(ov, 9) & 2147483648) == 0));
                let z0_b = (!((al_at(sv, 9) & 2147483648) == 0));
                let nz0 = (if (al_truthy(&(z0_a)) && al_truthy(&(z0_b))) { 1 } else { 0 });
                let wr1 = ((al_at(ov, 9) >> 32) & 31);
                let wr2 = ((al_at(sv, 9) >> 32) & 31);
                let nwr = (if (wr1 == wr2) { wr1 } else { (if al_truthy(&(z0_a)) { wr2 } else { (if al_truthy(&(z0_b)) { wr1 } else { 31 }) }) });
                let nz11 = if ((!((al_at(ov, 9) & 137438953472) == 0)) && (!((al_at(sv, 9) & 137438953472) == 0))) {
                    1
                } else {
                    0
                };
                let okw1 = ((al_at(ov, 9) >> 38) & 31);
                let okw2 = ((al_at(sv, 9) >> 38) & 31);
                let nsp = (xav_a64_spm_pack(nsp0, nz0, nwr, nz11, (if (okw1 == okw2) { okw1 } else { 31 })) | ((al_at(ov, 9) & al_at(sv, 9)) & 26388279066624));
                let ntc0 = xav_a64_tcm_join(ov, sv);
                let ntc = xav_a64_sa_tc_join(al_at(ov, 11), al_at(sv, 11));
                let nsps = xav_a64_sa_stk_join(al_at(ov, 12), al_at(sv, 12));
                let nsu = (al_at(ov, 13) | al_at(sv, 13));
                let nsr = (if (al_at(ov, 14) == al_at(sv, 14)) { al_at(ov, 14) } else { 1 });
                let nso = if ((al_at(ov, 15)).is_none() &&
                        (al_at(sv, 15)).is_none() &&
                        (al_at(ov, 16) == -281474976710657) &&
                        (al_at(sv, 16) == -281474976710657)) {
                    None
                } else {
                    xav_a64_sa_merge_x1d(
                        xav_a64_spoff_join(al_at(ov, 15), al_at(sv, 15)),
                        al_at(ov, 15),
                        al_at(sv, 15),
                        ov,
                        sv
                    )
                };
                let nxk = (if (al_at(ov, 16) == al_at(sv, 16)) { al_at(ov, 16) } else { -281474976710657 });
                if ((n0 == al_at(ov, 0)) &&
                    (n1 == al_at(ov, 1)) &&
                    (n2 == al_at(ov, 2)) &&
                    (n3 == al_at(ov, 3)) &&
                    (n4 == al_at(ov, 4)) &&
                    (n5 == al_at(ov, 5)) &&
                    (nf0 == al_at(ov, 6)) &&
                    (nf1 == al_at(ov, 7)) &&
                    (nfh == al_at(ov, 8)) &&
                    (nsp == al_at(ov, 9)) &&
                    (ntc0 == al_at(ov, 10)) &&
                    (nsu == al_at(ov, 13)) &&
                    (nsr == al_at(ov, 14)) &&
                    (nxk == al_at(ov, 16)) &&
                    al_truthy(&(xav_a64_sa_tc_eq_p(ntc, al_at(ov, 11)))) &&
                    al_truthy(&(xav_a64_sa_stk_eq_p(nsps, al_at(ov, 12)))) &&
                    al_truthy(&(xav_a64_sa_stk_eq_p(nso, al_at(ov, 15))))) {
                    xav_a64_sa_push_q(tail(succs), sv, in_m, inq)
                } else {
                    xav_a64_sa_push_q(tail(succs), sv, map_put(in_m, sb, vec![n0, n1, n2, n3, n4, n5, nf0, nf1, nfh, nsp, ntc0, ntc, nsps, nsu, nsr, nso, nxk]), xav_a64_sa_ins_blk(sb, inq))
                }
            }
        }
    }
}

/// Clear provenance of register `r` (and optional frame slot `off` when `< 0`; record `okw = r` in `sv[9]` when `rec-ok`).
// local
fn xav_a64_sa_st_clear_reg(sv: Vec<Val>, r: i64, off: i64, rec_ok: bool) -> Vec<Val> {
    let (q0, q1, q2, q3, q4, q5) = xav_a64_p_set(
    r,
    0,
    al_at(sv, 0),
    al_at(sv, 1),
    al_at(sv, 2),
    al_at(sv, 3),
    al_at(sv, 4),
    al_at(sv, 5)
);
    let s9 = al_at(sv, 9);
    let s9b = if al_truthy(&(rec_ok)) {
        (xav_a64_spm_pack(s9, (if ((s9 & 2147483648) == 0) { 0 } else { 1 }), ((s9 >> 32) & 31), (if ((s9 & 137438953472) == 0) { 0 } else { 1 }), r) | (s9 & 8796093022208))
    } else {
        s9
    };
    vec![
        q0,
        q1,
        q2,
        q3,
        q4,
        q5,
        al_at(sv, 6),
        al_at(sv, 7),
        al_at(sv, 8),
        s9b,
        al_at(sv, 10),
        al_at(sv, 11),
        (if (off < 0) { xav_a64_sa_stk_put(al_at(sv, 12), off, 0) } else { al_at(sv, 12) }),
        al_at(sv, 13),
        al_at(sv, 14),
        al_at(sv, 15),
        al_at(sv, 16)
    ]
}

/// On the fallthrough edge of a block `[s, e)` ending in `cbz 0 _` when `wr-reg` in `sv[9]` or `sp-off[200]` proves
/// a register or spilled `x29` slot passed `rt_w1d_vec_writable`, clear its provenance.
// local
fn xav_a64_sa_ft_refine(imap: Vec<Val>, s: i64, e: i64, st_out: Vec<Val>) -> Vec<Val> {
    let ins = al_at(imap, al_wrap((e - 1)));
    let wr = ((al_at(st_out, 9) >> 32) & 31);
    let so = al_at(st_out, 15);
    let wsl = (if ((!so.is_none()) && so.contains_key(200)) { so.get(200) } else { 0 });
    if (al_eq(head(ins), sym("cbz")) && (xav_i1(ins) == 0) && (wr < 29)) {
        xav_a64_sa_st_clear_reg(st_out, wr, 0, true)
    } else if (al_eq(head(ins), sym("cbz")) && (xav_i1(ins) == 0) && (wsl < 0)) {
        xav_a64_sa_st_clear_reg(st_out, 31, wsl, None)
    } else {
        st_out
    }
}

/// Clear generated static-label bit 10 (`1024`) on every register in `rm` (preserving parameter/FP/TC dependency bits
/// 0..9) on summary state vector `sv`.
// local
fn xav_a64_p_clr_gen_mask(rm: i64, p0: i64, p1: i64, p2: i64, p3: i64, p4: i64, p5: i64) -> (i64, i64, i64, i64, i64, i64) {
    if (rm == 0) {
        (p0, p1, p2, p3, p4, p5)
    } else {
        let r = xav_a64_first_bit(rm, 0);
        let v = (xav_a64_p_get(r, p0, p1, p2, p3, p4, p5) & 1023);
        let (q0, q1, q2, q3, q4, q5) = xav_a64_p_set(r, v, p0, p1, p2, p3, p4, p5);
        xav_a64_p_clr_gen_mask((rm & al_wrap((rm - 1))), q0, q1, q2, q3, q4, q5)
    }
}

/// Clear bit 10 (`gen`) for every register in 30-bit mask `rm` and optional spilled `x29` slot `soff < 0` on `sv`.
// local
fn xav_a64_sa_st_clear_mask(sv: Vec<Val>, rm: i64, soff: i64) -> Vec<Val> {
    let m = (rm & 1073741823);
    let sp0 = al_at(sv, 12);
    let sp1 = if ((soff < 0) && (!sp0.is_none()) && sp0.contains_key(soff)) {
        map_put(sp0, soff, (sp0.get(soff) & 1023))
    } else {
        sp0
    };
    if ((m == 0) && al_eq(sp1, sp0)) {
        sv
    } else {
        let (q0, q1, q2, q3, q4, q5) = xav_a64_p_clr_gen_mask(m, al_at(sv, 0), al_at(sv, 1), al_at(sv, 2), al_at(sv, 3), al_at(sv, 4), al_at(sv, 5));
        vec![
            q0,
            q1,
            q2,
            q3,
            q4,
            q5,
            al_at(sv, 6),
            al_at(sv, 7),
            al_at(sv, 8),
            al_at(sv, 9),
            al_at(sv, 10),
            al_at(sv, 11),
            sp1,
            al_at(sv, 13),
            al_at(sv, 14),
            al_at(sv, 15),
            al_at(sv, 16)
        ]
    }
}

/// Summary-pass analog of `xav-a64-sa-disc-clear`: returns the register mask to clear on the `x0 == k-test` edge of
/// `(cmp-r 0 rc) (bcond "eq"/"ne" _)` when the preceding `(bl tgt)` returns tainted `x1` only at `x0 == k-err != k-test`.
// local
fn xav_a64_sa_disc_clear_sum(imap: Vec<Val>, s: i64, i0: i64, sums: HashMap<Val, Val>) -> i64 {
    if (i0 < al_wrap((s + 2))) {
        0
    } else {
        let ins1 = al_at(imap, al_wrap((i0 - 1)));
        if (!(al_eq(head(ins1), sym("cmp-r")))) {
            0
        } else {
            let a = xav_i1(ins1);
            let b = xav_i2(ins1);
            let rc = (if (a == 0) { b } else { (if (b == 0) { a } else { -1 }) });
            let k_test = if (rc >= 0) {
                xav_a64_sa_imm_before(imap, s, al_wrap((i0 - 1)), rc)
            } else {
                -281474976710657
            };
            if (!al_truthy(&(xav_a64_k48_p(k_test)))) {
                0
            } else {
                let lim = (if (al_wrap((i0 - 18)) > s) { al_wrap((i0 - 18)) } else { s });
                let bi = xav_a64_sa_disc_find_bl(imap, al_wrap((i0 - 2)), lim);
                if (bi < 0) {
                    0
                } else {
                    let tgt = xav_i1(al_at(imap, bi));
                    let sv = (if stringp(tgt) { al_map_get_or(sums, tgt, None) } else { None });
                    if (vecp(sv) &&
                        (sv.len() >= 7) &&
                        al_truthy(&(xav_a64_k48_p(al_at(sv, 6)))) &&
                        (!(al_at(sv, 6) == k_test))) {
                        let (rm, _so) = xav_a64_sa_disc_fwd(imap, al_wrap((bi + 1)), al_wrap((i0 - 1)), 2, 0, 0);
                        rm
                    } else {
                        0
                    }
                }
            }
        }
    }
}

/// Record `(tr & 7) != 1 && != 5` in `tcm[30..58]` on `sv` when `(and-bm t tr 0 2) (cmp-i t tk) (bcond "eq"/"ne" _)` proves
/// `(tr & 7) == tk != 1 && != 5` on this edge.
// local
fn xav_a64_sa_mark_nt5(sv: Vec<Val>, imap: Vec<Val>, s: i64, i0: i64, eq_edge: bool) -> Vec<Val> {
    if (!al_truthy(&(eq_edge))) {
        sv
    } else {
        let (tr, tk) = xav_a64_tag_test_info(imap, s, i0);
        if ((tr >= 0) && (tr < 29) && (tk >= 0) && (!((tk & 7) == 5)) && (!((tk & 7) == 1))) {
            let nt = xav_a64_tcm_set_nt5(al_at(sv, 10), tr, true);
            if (nt == al_at(sv, 10)) {
                sv
            } else {
                map_put(sv, 10, nt)
            }
        } else {
            sv
        }
    }
}

/// Return 1 if the edge `eq-edge` of `(bcond "eq"/"ne" _)` at `imap[i0]` proves `(x0 & 7) != 1` and `!= 5` via `(cmp-i 0 k)`
/// or `(and-bm t 0 0 2) (cmp-i t k)`, else 0.
// local
fn xav_a64_sa_edge_nt5_p(imap: Vec<Val>, s: i64, i0: i64, eq_edge: bool) -> bool {
    if al_truthy(&(eq_edge)) {
        if (i0 >= al_wrap((s + 1))) {
            {
                let p1 = al_at(imap, al_wrap((i0 - 1)));
                al_or(
                    if al_eq(head(p1), sym("cmp-i")) {
                        if (xav_i1(p1) == 0) {
                            if al_truthy(&(fixnump(xav_i2(p1)))) {
                                ((!((xav_i2(p1) & 7) == 5)) && (!((xav_i2(p1) & 7) == 1)))
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    },
                    || {
                        let (tr, tk) = xav_a64_tag_test_info(imap, s, i0);
                        ((tr == 0) && ((tk >= 0) && ((!((tk & 7) == 5)) && (!((tk & 7) == 1)))))
                    }
                )
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Full fail-closed 8-element top summary for GPR return mask `rm` (taints every return lane, FP, TC, may-t5, sinks & TC reads).
// local
fn xav_a64_sa_top_sum(rm: i64) -> Vec<Val> {
    vec![
        (rm | (al_wrap((4294902015 << 8)) | (1099511627776 | 6597069766656))),
        1099511627775,
        1099511627775,
        1099511627775,
        1099511627775,
        (1048575 | (al_wrap((1023 << 20)) | al_wrap((65535 << 30)))),
        -281474976710657,
        8589934591
    ]
}

/// Min-block-id worklist solver for `xav-a64-sa-eval-fn`: visits sequential diamond CFGs in 1 pass (never O(D^2) waves)
/// and cold-path loops without sweep exhaustion, failing closed to full return + store-sink summary on fuel exhaustion.
// local
fn xav_a64_sa_solve(inq: Vec<Val>, in_m: HashMap<Val, Val>, cfg: Vec<Val>, fctx: Vec<Val>, acc: Vec<Val>, fuel: i64) -> Vec<Val> {
    if inq.is_none() {
        acc
    } else if (fuel <= 0) {
        xav_a64_sa_top_sum(al_at(fctx, 4))
    } else {
        let b = head(inq);
        let inq1 = tail(inq);
        let imap = nth(0, cfg);
        let bmap = nth(1, cfg);
        let br = al_at(bmap, b);
        let sv = in_m.get(b);
        let (st_out, acc1, dead) = xav_a64_sa_blk_step(fctx, head(br), head(br), tail(br), al_at(sv, 0), al_at(sv, 1), al_at(sv, 2), al_at(sv, 3), al_at(sv, 4), al_at(sv, 5), al_at(sv, 6), al_at(sv, 7), al_at(sv, 8), al_at(sv, 9), al_at(sv, 10), al_at(sv, 11), al_at(sv, 12), al_at(sv, 13), al_at(sv, 14), al_at(sv, 15), al_at(sv, 16), acc);
        if al_truthy(&(dead)) {
            xav_a64_sa_solve(inq1, in_m, cfg, fctx, acc1, al_wrap((fuel - 1)))
        } else {
            let last_ins = al_at(imap, al_wrap((tail(br) - 1)));
            let lop = head(last_ins);
            let is_bc = al_eq(lop, sym("bcond"));
            let ft = al_wrap((b + 1));
            if (!(al_truthy(&(is_bc)) || al_eq(lop, sym("cbz")) || al_eq(lop, sym("cbnz")))) {
                let (m1, inq2) = xav_a64_sa_push_q(xav_a64_x9_succs(imap, bmap, b, nth(2, cfg), nth(3, cfg), nth(4, cfg), nth(5, cfg)), st_out, in_m, inq1);
                xav_a64_sa_solve(inq2, m1, cfg, fctx, acc1, al_wrap((fuel - 1)))
            } else {
                let z0_dead = (
                    al_eq(lop, sym("cbnz")) &&
                    ((xav_i1(last_ins) == 0) && (!((al_at(st_out, 9) & 2147483648) == 0)))
                );
                let succs = if (al_truthy(&(z0_dead)) && (ft < nth(2, cfg))) {
                    vec![ft]
                } else {
                    xav_a64_x9_succs(imap, bmap, b, nth(2, cfg), nth(3, cfg), nth(4, cfg), nth(5, cfg))
                };
                let bcc = (if al_truthy(&(is_bc)) { xav_i1(last_ins) } else { "" });
                let is_eq_ne = (if al_truthy(&(is_bc)) { ((bcc == "eq") || (bcc == "ne")) } else { None });
                let has_gen = (!(((al_at(st_out, 0) | (al_at(st_out, 1) | (al_at(st_out, 2) | (al_at(st_out, 3) | (al_at(st_out, 4) | al_at(st_out, 5)))))) & 1126174883218432) == 0));
                let dm0a = if (al_truthy(&(is_eq_ne)) && (!((al_at(st_out, 0) & 4194304) == 0))) {
                    xav_a64_sa_disc_clear_sum(imap, head(br), al_wrap((tail(br) - 1)), al_at(fctx, 2))
                } else {
                    0
                };
                let so_out = al_at(st_out, 15);
                let dm0 = if (al_truthy(&(is_eq_ne)) &&
                        al_truthy(&(has_gen)) &&
                        (!so_out.is_none()) &&
                        so_out.contains_key(391) &&
                        so_out.contains_key(392) &&
                        (al_wrap((tail(br) - 1)) >= al_wrap((head(br) + 2)))) {
                    {
                        let p1 = al_at(imap, al_wrap((tail(br) - 2)));
                        let dr = al_map_get_or(so_out, 393, 1);
                        if (al_eq(head(p1), sym("cmp-r")) && ((xav_i1(p1) == dr) || (xav_i2(p1) == dr))) {
                            let rc = (if (xav_i1(p1) == dr) { xav_i2(p1) } else { xav_i1(p1) });
                            let kt = if al_truthy(&(fixnump(rc))) {
                                xav_a64_sa_imm_before(imap, head(br), al_wrap((tail(br) - 2)), rc)
                            } else {
                                -281474976710657
                            };
                            if (al_truthy(&(xav_a64_k48_p(kt))) && (!(kt == so_out.get(391)))) {
                                (dm0a | so_out.get(392))
                            } else {
                                dm0a
                            }
                        } else {
                            dm0a
                        }
                    }
                } else {
                    dm0a
                };
                let d_off = (if (al_truthy(&(is_eq_ne)) && (!((dm0a & 2) == 0))) { xav_a64_sa_find_x1_spill(imap, head(br), al_wrap((tail(br) - 2))) } else { (if (al_truthy(&(is_eq_ne)) &&
                    al_truthy(&(has_gen)) &&
                    (!so_out.is_none()) &&
                    so_out.contains_key(380)) { {
                    let (tr, tk) = xav_a64_tag_test_info(imap, head(br), al_wrap((tail(br) - 1)));
                    if (((tk == 5) || (tk == 1)) &&
                        (al_wrap((tail(br) - 4)) >= head(br)) &&
                        al_truthy(&({
                            let p3 = al_at(imap, al_wrap((tail(br) - 4)));
                            (
                                (al_eq(head(p3), sym("stur-x")) || al_eq(head(p3), sym("str-x"))) &&
                                ((xav_i1(p3) == tr) && ((xav_i2(p3) == 29) && (xav_i3(p3) == so_out.get(380))))
                            )
                        }))) {
                        so_out.get(380)
                    } else {
                        0
                    }
                } } else { 0 }) });
                let tcm_out = al_at(st_out, 10);
                let dm = if (al_truthy(&(is_eq_ne)) && al_truthy(&(has_gen)) && (!((tcm_out >> 30) == 0))) {
                    {
                        let (tr, tk) = xav_a64_tag_test_info(imap, head(br), al_wrap((tail(br) - 1)));
                        if (((tk == 5) || (tk == 1)) && (tr >= 0) && (tr < 29)) {
                            let m1 = (if al_truthy(&(xav_a64_tcm_nt5_p(tcm_out, tr))) { (dm0 | xav_bit(tr)) } else { dm0 });
                            let m2 = if (al_wrap((tail(br) - 4)) >= head(br)) {
                                {
                                    let p3 = al_at(imap, al_wrap((tail(br) - 4)));
                                    if (al_eq(head(p3), sym("mov-rr")) &&
                                        (xav_i2(p3) == tr) &&
                                        al_truthy(&(fixnump(xav_i1(p3)))) &&
                                        al_truthy(&(xav_a64_tcm_nt5_p(tcm_out, xav_i1(p3))))) {
                                        (m1 | xav_bit(xav_i1(p3)))
                                    } else {
                                        m1
                                    }
                                }
                            } else {
                                m1
                            };
                            m2
                        } else {
                            dm0
                        }
                    }
                } else {
                    dm0
                };
                let is_ro = (!((al_at(fctx, 9) & 1) == 0));
                let st_ft0 = {
                    let f0 = if al_eq(lop, sym("cbz")) {
                        xav_a64_sa_ft_refine(imap, head(br), tail(br), st_out)
                    } else {
                        st_out
                    };
                    let f1 = if (((!(dm == 0)) || (d_off < 0)) && (bcc == "ne")) {
                        xav_a64_sa_st_clear_mask(f0, dm, d_off)
                    } else {
                        f0
                    };
                    let f2a = if (al_truthy(&(is_bc)) &&
                            (bcc == "ne") &&
                            (!((al_at(f1, 0) & 1024) == 0)) &&
                            al_truthy(&(xav_a64_sa_edge_nt5_p(imap, head(br), al_wrap((tail(br) - 1)), true)))) {
                        map_put(f1, 9, (al_at(f1, 9) | 8796093022208))
                    } else {
                        f1
                    };
                    let f2b = if (al_truthy(&(is_bc)) && al_truthy(&(has_gen)) && (bcc == "ne")) {
                        xav_a64_sa_eq_small_clear(f2a, imap, head(br), al_wrap((tail(br) - 1)), true)
                    } else {
                        f2a
                    };
                    let f2 = if (al_truthy(&(is_bc)) && al_truthy(&(has_gen)) && (bcc == "ne")) {
                        xav_a64_sa_mark_nt5(f2b, imap, head(br), al_wrap((tail(br) - 1)), true)
                    } else {
                        f2b
                    };
                    if (al_eq(lop, sym("cbnz")) && (xav_i1(last_ins) == 0) && ((al_at(f2, 9) & 2147483648) == 0)) {
                        map_put(f2, 9, (al_at(f2, 9) | 2147483648))
                    } else {
                        f2
                    }
                };
                let st_ft = if al_truthy(&(is_ro)) {
                    xav_a64_sa_refine_ro_ubnd(st_ft0, imap, head(br), al_wrap((tail(br) - 1)), None)
                } else {
                    st_ft0
                };
                let st_tk0 = (if (((!(dm == 0)) || (d_off < 0)) && (bcc == "eq")) { xav_a64_sa_st_clear_mask(st_out, dm, d_off) } else { (if (al_eq(lop, sym("cbz")) && (xav_i1(last_ins) == 0) && ((al_at(st_out, 9) & 2147483648) == 0)) { map_put(st_out, 9, (al_at(st_out, 9) | 2147483648)) } else { (if (al_eq(lop, sym("cbnz")) && (xav_i1(last_ins) == 0) && (((al_at(st_out, 9) >> 32) & 31) < 29)) { xav_a64_sa_st_clear_reg(st_out, ((al_at(st_out, 9) >> 32) & 31), 0, true) } else { (if (al_eq(lop, sym("cbnz")) &&
                    (xav_i1(last_ins) == 0) &&
                    (!so_out.is_none()) &&
                    so_out.contains_key(200) &&
                    (so_out.get(200) < 0)) { xav_a64_sa_st_clear_reg(st_out, 31, so_out.get(200), None) } else { st_out }) }) }) });
                let st_tk1 = if (al_truthy(&(is_bc)) &&
                        (bcc == "eq") &&
                        (!((al_at(st_tk0, 0) & 1024) == 0)) &&
                        al_truthy(&(xav_a64_sa_edge_nt5_p(imap, head(br), al_wrap((tail(br) - 1)), true)))) {
                    map_put(st_tk0, 9, (al_at(st_tk0, 9) | 8796093022208))
                } else {
                    st_tk0
                };
                let st_tk2 = if (al_truthy(&(is_bc)) && al_truthy(&(has_gen)) && (bcc == "eq")) {
                    xav_a64_sa_eq_small_clear(st_tk1, imap, head(br), al_wrap((tail(br) - 1)), true)
                } else {
                    st_tk1
                };
                let st_tk3 = if (al_truthy(&(is_bc)) && al_truthy(&(has_gen)) && (bcc == "eq")) {
                    xav_a64_sa_mark_nt5(st_tk2, imap, head(br), al_wrap((tail(br) - 1)), true)
                } else {
                    st_tk2
                };
                let st_tk = if al_truthy(&(is_ro)) {
                    xav_a64_sa_refine_ro_ubnd(st_tk3, imap, head(br), al_wrap((tail(br) - 1)), true)
                } else {
                    st_tk3
                };
                if (((!(al_eq(st_ft, st_out))) || (!(al_eq(st_tk, st_out)))) && (ft < nth(2, cfg))) {
                    let (m0, inq0) = xav_a64_sa_push_q(vec![ft], st_ft, in_m, inq1);
                    let other = (if (pairp(succs) && (head(succs) == ft)) { tail(succs) } else { (if (pairp(succs) && pairp(tail(succs)) && (head(tail(succs)) == ft)) { vec![head(succs)] } else { succs }) });
                    let (m1, inq2) = xav_a64_sa_push_q(other, st_tk, m0, inq0);
                    xav_a64_sa_solve(inq2, m1, cfg, fctx, acc1, al_wrap((fuel - 1)))
                } else {
                    let (m1, inq2) = xav_a64_sa_push_q(succs, st_tk, in_m, inq1);
                    xav_a64_sa_solve(inq2, m1, cfg, fctx, acc1, al_wrap((fuel - 1)))
                }
            }
        }
    }
}

/// Evaluate 8-element summary `(vec gen gout0 gout1 fout0 fout1 meta err-k tc-rd)` of `cfg` in linear time; when multiple
/// exact TC slots `512..568` are read without wildcard bit 32, prune slots proven never to reach any return/store/TC-out.
// local
fn xav_a64_sa_eval_fn(cfg: Vec<Val>, sums: HashMap<Val, Val>, clo_gen: i64, clo_stin: i64, clo_astin: XaiIntIntMap, ret_m: i64, has_fp: bool, xlens: XaiStrIntMap, fn_fl: i64) -> Vec<Val> {
    if ((!pairp(cfg)) || (nth(2, cfg) <= 0)) {
        vec![0, 0, 0, 0, 0, 0, -281474976710658, 0]
    } else {
        let p0 = 4504149450301441;
        let p1 = 2147745824;
        let fp0 = (if al_truthy(&(has_fp)) { 72075190519988480 } else { 0 });
        let fp1 = (if al_truthy(&(has_fp)) { 17596482060544 } else { 0 });
        let fph = (if al_truthy(&(has_fp)) { 4294901760 } else { 0 });
        let spm0 = xav_a64_spm_pack(536870912, 0, 31, 0, 31);
        let fctx = vec![nth(0, cfg), nth(3, cfg), sums, clo_gen, ret_m, clo_stin, 0, clo_astin, xlens, fn_fl];
        let acc0 = vec![0, 0, 0, 0, 0, 0, -281474976710658, 0];
        let tcm0 = 576460751498117120;
        let res = if (nth(2, cfg) == 1) {
            {
                let br = al_at(nth(1, cfg), 0);
                let (_st, acc1, _d) = xav_a64_sa_blk_step(fctx, head(br), head(br), tail(br), p0, p1, 0, 0, 0, 0, fp0, fp1, fph, spm0, tcm0, None, None, 0, 1, None, -281474976710657, acc0);
                acc1
            }
        } else {
            {
                let st0 = vec![p0, p1, 0, 0, 0, 0, fp0, fp1, fph, spm0, tcm0, None, None, 0, 1, None, -281474976710657];
                xav_a64_sa_solve(vec![0], map_put(HashMap::new(), 0, st0), cfg, fctx, acc0, al_wrap((256 + al_wrap((nth(2, cfg) * 48)))))
            }
        };
        let tr0 = al_at(res, 7);
        let tr8 = (tr0 & 255);
        let tr1 = if (((tr0 & 4294967296) == 0) && (!(tr8 == 0)) && (!((tr8 & al_wrap((tr8 - 1))) == 0))) {
            if (((al_at(res, 5) & 537395712) == 0) &&
                    (((al_at(res, 1) | (al_at(res, 2) | (al_at(res, 3) | al_at(res, 4)))) & 550293209600) == 0)) {
                ((tr0 & 8589934336) | 2199023255552)
            } else {
                {
                    let fctx2 = vec![nth(0, cfg), nth(3, cfg), sums, clo_gen, ret_m, clo_stin, 1, clo_astin, xlens, fn_fl];
                    let acc2 = vec![0, 0, 0, 0, 0, 0, -281474976710658, 0];
                    let pr = if (nth(2, cfg) == 1) {
                        {
                            let br = al_at(nth(1, cfg), 0);
                            let (_st, a1, _d) = xav_a64_sa_blk_step(fctx2, head(br), head(br), tail(br), 0, 0, 0, 0, 0, 0, 0, 0, 0, spm0, 268435456, None, None, 0, 1, None, -281474976710657, acc2);
                            a1
                        }
                    } else {
                        {
                            let st2 = vec![0, 0, 0, 0, 0, 0, 0, 0, 0, spm0, 268435456, None, None, 0, 1, None, -281474976710657];
                            xav_a64_sa_solve(vec![0], map_put(HashMap::new(), 0, st2), cfg, fctx2, acc2, al_wrap((256 + al_wrap((nth(2, cfg) * 48)))))
                        }
                    };
                    let u8 = xav_a64_sa_sum_used8(pr);
                    let s8 = (al_at(pr, 5) & 255);
                    (((tr0 & 8589934336) | (tr8 & u8)) | (2199023255552 | al_wrap(((tr8 & s8) << 33))))
                }
            }
        } else {
            tr0
        };
        let trh = ((tr0 >> 8) & 255);
        let tr2 = if (((tr0 & 4294967296) == 0) && (!(trh == 0))) {
            if ((al_at(res, 5) & 512) == 0) {
                (tr1 | 1125899906842624)
            } else {
                {
                    let fctx3 = vec![nth(0, cfg), nth(3, cfg), sums, clo_gen, ret_m, clo_stin, 2, clo_astin, xlens, fn_fl];
                    let acc3 = vec![0, 0, 0, 0, 0, 0, -281474976710658, 0];
                    let prh = if (nth(2, cfg) == 1) {
                        {
                            let br = al_at(nth(1, cfg), 0);
                            let (_st, a1, _d) = xav_a64_sa_blk_step(fctx3, head(br), head(br), tail(br), 0, 0, 0, 0, 0, 0, 0, 0, 0, spm0, 268435456, None, None, 0, 1, None, -281474976710657, acc3);
                            a1
                        }
                    } else {
                        {
                            let st3 = vec![0, 0, 0, 0, 0, 0, 0, 0, 0, spm0, 268435456, None, None, 0, 1, None, -281474976710657];
                            xav_a64_sa_solve(vec![0], map_put(HashMap::new(), 0, st3), cfg, fctx3, acc3, al_wrap((256 + al_wrap((nth(2, cfg) * 48)))))
                        }
                    };
                    let sh = (al_at(prh, 5) & 255);
                    (tr1 | (1125899906842624 | al_wrap(((trh & sh) << 42))))
                }
            }
        } else {
            tr1
        };
        if (tr2 == tr0) {
            res
        } else {
            map_put(res, 7, tr2)
        }
    }
}

/// Pointwise union of two 8-element function summaries (preserves exact TC-sink bits 33..50 only when both sides agree).
// local
fn xav_a64_sa_sum_or(a: Vec<Val>, b: Vec<Val>) -> Vec<Val> {
    let ta = al_at(a, 7);
    let tb = al_at(b, 7);
    let tlo = ((ta & 8589934591) | (tb & 8589934591));
    let pa = (!((ta & 2199023255552) == 0));
    let pb = (!((tb & 2199023255552) == 0));
    let qa = (!((ta & 1125899906842624) == 0));
    let qb = (!((tb & 1125899906842624) == 0));
    let t7a = if (al_truthy(&(pa)) && al_truthy(&(pb)) && ((tlo & 4294967296) == 0)) {
        (tlo | (2199023255552 | al_wrap(((((ta >> 33) & 255) | ((tb >> 33) & 255)) << 33))))
    } else {
        tlo
    };
    let t7 = if (al_truthy(&(qa)) && al_truthy(&(qb)) && ((tlo & 4294967296) == 0)) {
        (t7a | (1125899906842624 | al_wrap(((((ta >> 42) & 255) | ((tb >> 42) & 255)) << 42))))
    } else {
        t7a
    };
    vec![
        (al_at(a, 0) | al_at(b, 0)),
        (al_at(a, 1) | al_at(b, 1)),
        (al_at(a, 2) | al_at(b, 2)),
        (al_at(a, 3) | al_at(b, 3)),
        (al_at(a, 4) | al_at(b, 4)),
        (al_at(a, 5) | al_at(b, 5)),
        xav_a64_sa_errk_join(al_at(a, 6), al_at(b, 6)),
        t7
    ]
}

/// Fail-closed top-summary fill for every function in `order` when the module fixpoint exhausts its step fuel.
// local
fn xav_a64_sa_fail_closed(order: Vec<Val>, sums: HashMap<Val, Val>) -> (HashMap<Val, Val>, i64, i64, XaiIntIntMap) {
    let top = xav_a64_sa_top_sum(255);
    (xav_list_fold(
        (|acc: HashMap<Val, Val>, nm| -> HashMap<Val, Val> {
            map_put(acc, nm, top)
        }),
        sums,
        order
    ), al_at(top, 0), 1023, map_put(HashMap::new(), -1, 1023))
}

/// Amortized-O(1) callee-first FIFO worklist for module static-label summaries: runs in linear time on arbitrary DAG call
/// chains (e.g. 2,000+ deep), converges cyclic and self-recursive call graphs, and fails closed on fuel exhaustion.
// local
fn xav_a64_sa_wl(qf: Vec<Val>, qb: Vec<Val>, inq: XaiStrSet, cfgm: HashMap<Val, Val>, callers: HashMap<Val, Val>, sums: HashMap<Val, Val>, clo_gen: i64, clo_stin: i64, clo_astin: XaiIntIntMap, mv_sets: Vec<Val>, rmv_m: XaiStrIntMap, icall_ls: Vec<Val>, fpfns: XaiStrSet, ataken: HashMap<Val, Val>, order: Vec<Val>, wmeta: Vec<Val>, fuel: i64) -> (HashMap<Val, Val>, i64, i64, XaiIntIntMap) {
    if (qf.is_none() && qb.is_none()) {
        (sums, clo_gen, clo_stin, clo_astin)
    } else if (fuel <= 0) {
        xav_a64_sa_fail_closed(order, sums)
    } else if qf.is_none() {
        xav_a64_sa_wl(reverse(qb), None, inq, cfgm, callers, sums, clo_gen, clo_stin, clo_astin, mv_sets, rmv_m, icall_ls, fpfns, ataken, order, wmeta, fuel)
    } else {
        let nm = head(qf);
        let qf1 = tail(qf);
        let inq1 = map_del(inq, nm);
        let cfg = al_map_get_or(cfgm, nm, None);
        if ((!pairp(cfg)) || (nth(2, cfg) <= 0)) {
            xav_a64_sa_wl(qf1, qb, inq1, cfgm, callers, sums, clo_gen, clo_stin, clo_astin, mv_sets, rmv_m, icall_ls, fpfns, ataken, order, wmeta, al_wrap((fuel - 1)))
        } else {
            let old = al_map_get_or(sums, nm, None);
            let fn_fl = ((if (al_at(wmeta, 1)).contains_key(nm) { 1 } else { 0 }) | (if (al_at(wmeta, 2)).contains_key(nm) { 2 } else { 0 }));
            let raw = xav_a64_sa_eval_fn(cfg, sums, clo_gen, clo_stin, clo_astin, xav_a64_sa_fn_ret_m(nm, mv_sets, rmv_m), fpfns.contains_key(nm), al_at(wmeta, 0), fn_fl);
            let nv = (if old.is_none() { raw } else { xav_a64_sa_sum_or(old, raw) });
            if ((old.is_none() && al_truthy(&(xav_a64_sa_sum_zero_p(nv)))) ||
                ((!old.is_none()) && al_truthy(&(xav_a64_sa_sum_eq_p(nv, old))))) {
                xav_a64_sa_wl(qf1, qb, inq1, cfgm, callers, sums, clo_gen, clo_stin, clo_astin, mv_sets, rmv_m, icall_ls, fpfns, ataken, order, wmeta, al_wrap((fuel - 1)))
            } else {
                let has_at = (ataken.len() > 0);
                let cg1 = if ((!al_truthy(&(has_at))) || ataken.contains_key(nm)) {
                    (clo_gen | al_at(nv, 0))
                } else {
                    clo_gen
                };
                let st_m = (al_at(nv, 5) & 1023);
                let cs1 = (if ataken.contains_key(nm) { (clo_stin | st_m) } else { clo_stin });
                let ca1 = if (ataken.contains_key(nm) && (!(st_m == 0))) {
                    {
                        let ar = ataken.get(nm);
                        let ov = al_map_get_or(clo_astin, ar, 0);
                        let nv2 = (ov | st_m);
                        if (nv2 == ov) {
                            clo_astin
                        } else {
                            map_put(clo_astin, ar, nv2)
                        }
                    }
                } else {
                    clo_astin
                };
                let cs_wl = if (al_at(wmeta, 3)).contains_key(nm) {
                    cons(nm, al_map_get_or(callers, nm, None))
                } else {
                    al_map_get_or(callers, nm, None)
                };
                let (qb1, inq2) = xav_a64_sa_wl_enq(cs_wl, al_at(wmeta, 4), qb, inq1);
                let (qb2, inq3) = if (((!(cg1 == clo_gen)) || (!(cs1 == clo_stin)) || (!(al_eq(ca1, clo_astin)))) && pairp(icall_ls)) {
    xav_a64_sa_wl_enq(icall_ls, al_at(wmeta, 4), qb1, inq2)
} else {
    (qb1, inq2)
};
                xav_a64_sa_wl(qf1, qb2, inq3, cfgm, callers, map_put(sums, nm, nv), cg1, cs1, ca1, mv_sets, rmv_m, icall_ls, fpfns, ataken, order, wmeta, al_wrap((fuel - 1)))
            }
        }
    }
}

/// Collect `(values adr-fns icall-set fp-set ataken ext-clo t5-preds (vec ro-set selfrec wr-set))` across `cfgs`.
// local
fn xav_a64_sa_collect(cfgs: Vec<Val>, cfgm: HashMap<Val, Val>, adr_fns: Vec<Val>, icalls: XaiStrSet, fpfns: XaiStrSet, ataken: HashMap<Val, Val>, ext_clo: bool, t5p: XaiStrIntMap, ro_set: XaiStrSet, selfrec: XaiStrSet, wr_set: XaiStrSet) -> (Vec<Val>, XaiStrSet, XaiStrSet, HashMap<Val, Val>, bool, XaiStrIntMap, Vec<Val>) {
    if cfgs.is_none() {
        (adr_fns, icalls, fpfns, ataken, ext_clo, t5p, vec![ro_set, selfrec, wr_set])
    } else {
        let c = head(cfgs);
        let cfg = tail(c);
        if (!pairp(cfg)) {
            xav_a64_sa_collect(tail(cfgs), cfgm, adr_fns, icalls, fpfns, ataken, ext_clo, t5p, ro_set, selfrec, wr_set)
        } else {
            let nm = head(c);
            let tk = xav_a64_sa_t5_pred_kind(cfg);
            let (fl, at1, ex1) = xav_a64_sa_scan_fn(nth(0, cfg), 0, (nth(0, cfg)).len(), 0, nm, cfgm, ataken, ext_clo);
            xav_a64_sa_collect(tail(cfgs), cfgm, (if ((fl & 1) == 0) { adr_fns } else { cons(nm, adr_fns) }), (if ((fl & 2) == 0) { icalls } else { map_put(icalls, nm, true) }), (if ((fl & 4) == 0) { fpfns } else { map_put(fpfns, nm, true) }), at1, ex1, (if (tk == 0) { t5p } else { map_put(t5p, nm, tk) }), (if ((fl & 72) == 72) { map_put(ro_set, nm, true) } else { ro_set }), (if ((fl & 16) == 0) { selfrec } else { map_put(selfrec, nm, true) }), (if ((fl & 32) == 0) { wr_set } else { map_put(wr_set, nm, true) }))
        }
    }
}

/// Precompute once per module `(vec sums clo-gen icalls fpfns clo-stin clo-astin t5-preds ro-set has-tcout xstr-lens)`:
/// per-function static-label generation, pass-through transfer, arity-scoped closure sinks, bounded literal lengths, and flags.
pub fn xav_a64_build_sa_ret(cfgs: Vec<Val>, cfgm: HashMap<Val, Val>, mv_sets: Vec<Val>, rmv_m: XaiStrIntMap, mir_fns: Vec<Val>, lmod: Val) -> Vec<Val> {
    let (adr_fns, icalls, fpfns0, ataken, ext_clo, t5p, sets3) = xav_a64_sa_collect(cfgs, cfgm, None, HashMap::new(), HashMap::new(), HashMap::new(), None, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new());
    let ro_set = al_at(sets3, 0);
    let selfrec = al_at(sets3, 1);
    let wr_set = al_at(sets3, 2);
    if (adr_fns.is_none() && (!al_truthy(&(ext_clo)))) {
        vec![HashMap::new(), 0, icalls, fpfns0, 0, HashMap::new(), t5p, ro_set, None, HashMap::new()]
    } else {
        let (order0, callers) = xav_a64_cg_order_callers(cfgs, cfgm);
        let xlens = xav_a64_build_xstr_lens(mir_fns, lmod, ro_set);
        let icall_ls = map_keys(icalls);
        let (order, need) = xav_a64_sa_prune_order(order0, adr_fns, callers, cfgm, icalls, icall_ls, ataken, ext_clo);
        let wmeta = vec![xlens, ro_set, wr_set, selfrec, need];
        let fp_seeds = (if (fpfns0.len() == 0) { None } else { append(map_keys(fpfns0), icall_ls) });
        let fpfns1 = xav_list_fold(
            (|acc: XaiStrSet, nm| -> XaiStrSet {
                map_put(acc, nm, true)
            }),
            fpfns0,
            fp_seeds
        );
        let fpfns = (if fp_seeds.is_none() { fpfns1 } else { xav_a64_sa_fp_bfs(fp_seeds, None, callers, fpfns1) });
        let inq0 = xav_list_fold(
            (|acc: XaiStrSet, nm| -> XaiStrSet {
                map_put(acc, nm, true)
            }),
            HashMap::new(),
            order
        );
        let cg0 = (if al_truthy(&(ext_clo)) { al_at(xav_a64_sa_top_sum(255), 0) } else { 0 });
        let cs0 = (if al_truthy(&(ext_clo)) { 1023 } else { 0 });
        let ca0 = (if al_truthy(&(ext_clo)) { map_put(HashMap::new(), -1, 1023) } else { HashMap::new() });
        let (sums, clo_gen, clo_stin, clo_astin) = xav_a64_sa_wl(order, None, inq0, cfgm, callers, HashMap::new(), cg0, cs0, ca0, mv_sets, rmv_m, icall_ls, fpfns, ataken, order, wmeta, al_wrap((256 + al_wrap((32 * xav_list_len(order))))));
        let has_tco = if (!((clo_gen & 1099511627776) == 0)) {
            true
        } else {
            al_map_fold((|b: bool, _k, v: Vec<Val>| -> bool {
                (if al_truthy(&(b)) { b } else { (!((al_at(v, 0) & 1099511627776) == 0)) })
            }), None, sums)
        };
        vec![sums, clo_gen, icalls, fpfns, clo_stin, clo_astin, t5p, ro_set, has_tco, xlens]
    }
}

/// Packed 41-bit static-label taint returned by call `ins` (`bl` or `blr`) from state `st` and `ctx` in O(1): applies
/// the precomputed module summary (`sums`/`clo-gen`) and runtime field-reader pass-through (`xav-a64-rt-sa-pass-mask`)
/// to caller's tainted GPR, FP, and TC extra-argument inputs with zero per-call callee re-walks.
pub fn xav_a64_call_sa_pack(ins: Vec<Val>, st: Vec<Val>, ctx: Vec<Val>) -> i64 {
    let op = head(ins);
    let sa_info = al_at(ctx, 9);
    let sums = al_at(sa_info, 0);
    let clo_gen = al_at(sa_info, 1);
    if al_eq(op, sym("blr")) {
        clo_gen
    } else {
        let tgt = xav_i1(ins);
        if (!stringp(tgt)) {
            clo_gen
        } else if ((tgt == "rt_call_clo") || (tgt == "rt_b_funcall") || (tgt == "rt_b_apply")) {
            clo_gen
        } else if al_truthy(&(xav_str_starts_with_p(tgt, "rt_"))) {
            let pm = xav_a64_rt_sa_pass_mask(tgt);
            let sa_all = ((al_at(st, 25) & 1073741823) | (al_at(st, 25) >> 30));
            if ((!(pm == 0)) && (!((sa_all & pm) == 0))) {
                1
            } else {
                0
            }
        } else {
            let sv = al_map_get_or(sums, tgt, None);
            let fsa_cs = (al_at(st, 28) & 4294902015);
            let fp_keep = if ((!(fsa_cs == 0)) && (!(al_at(sa_info, 3)).contains_key(tgt))) {
                al_wrap((fsa_cs << 8))
            } else {
                0
            };
            if sv.is_none() {
                fp_keep
            } else {
                let sa_raw = al_at(st, 25);
                let t5_trap = (al_map_get_or(al_at(sa_info, 6), tgt, 0) == 2);
                let sa_hi = (if al_truthy(&(t5_trap)) { ((sa_raw >> 30) & 1073741822) } else { (sa_raw >> 30) });
                let sa8 = (((sa_raw & 1073741823) | sa_hi) & 255);
                let fin = (if (fsa_cs == 0) { 0 } else { 256 });
                let tcin = if al_truthy(&(xav_a64_tcf_hits_rd_p(
                        al_at(st, 24),
                        (if (sv.len() >= 8) { (al_at(sv, 7) & 8589934591) } else { 8589934591 })
                    ))) {
                    512
                } else {
                    0
                };
                let in10 = (sa8 | (fin | tcin));
                let x1_gen_only = if ((!((al_at(sv, 0) & 2) == 0)) && ((((al_at(sv, 1) >> 10) & 1023) & in10) == 0)) {
                    2199023255552
                } else {
                    0
                };
                let x0_hi = if ((!((al_at(sv, 0) & 1) == 0)) &&
                        (((al_at(sv, 1) & 1023) & in10) == 0) &&
                        ((al_at(sv, 0) & 2199023255552) == 0)) {
                    8796093022208
                } else {
                    0
                };
                let x1_hi = if ((!(x1_gen_only == 0)) && ((al_at(sv, 0) & 4398046511104) == 0)) {
                    4398046511104
                } else {
                    0
                };
                (x0_hi | (x1_hi | (x1_gen_only | (fp_keep | (xav_a64_sa_eval_sum(sv, in10) & 1152914907537080319)))))
            }
        }
    }
}

