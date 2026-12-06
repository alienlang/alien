// [Alien pure view (rust) | 60 fns, 0 structs | 4 effectful]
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
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Step one AIR MIR instruction; enforces CFG, stack balance, and R1-R4 invariants!
pub fn xav_amir_step_inst(ins: Vec<Val>, prev_ins: Val, prev_vk: i64, prev_aux: i64, prev_nfx: i64, st: Vec<Val>, fn_name: String, idx: i64, meta_ngc: Val, is_jtbl_last: bool, l2b: XaiStrIntMap, rt_tbls: Vec<Val>, code_lbls: XaiStrSet) -> Val {
    let op = head(ins);
    let rsp = nth(0, st);
    let nslots = nth(1, st);
    let flags = nth(2, st);
    let amask = nth(3, st);
    let r12b = nth(4, st);
    let vk = nth(5, st);
    let rslots = nth(6, st);
    let soffs = nth(7, st);
    let aux = nth(8, st);
    let nfx = nth(9, st);
    let fpm = nth(10, st);
    let framed = xav_flag_p(flags, 1);
    let has_pushi = xav_flag_p(flags, 2);
    let rbp_saved = xav_flag_p(flags, 4);
    let in_gc_pro = xav_flag_p(flags, 512);
    let strict_noalloc = nth(0, rt_tbls);
    let (rmask, wmask, _xrm, _xwm) = xav_amir_rw_masks(ins);
    let (mkind, base, disp, width) = xav_amir_mem_info(ins);
    let is_wr = ((mkind == 3) || ((mkind == 4) || (mkind == 5)));
    let is_flt = (mkind == 5);
    let is_sib_wr = (mkind == 7);
    let is_bd = ((mkind >= 1) && (mkind <= 5));
    let be = if (al_truthy(&(is_bd)) || al_truthy(&(is_sib_wr))) {
        xav_fp_base_ea(base, rsp, framed, fpm)
    } else {
        None
    };
    let fb = numberp(be);
    let fea = (if al_truthy(&(fb)) { al_wrap((be + disp)) } else { 0 });
    let rbp_off = al_wrap((fea + 8));
    let rbp_end = al_wrap((rbp_off + width));
    let esc_err = xav_amir_escape_err(ins, rsp, framed, fpm);
    let tc_esc_err = xav_amir_tc_escape_err(ins, fpm);
    let tc_wr_err = if (al_truthy(&(is_bd)) && al_truthy(&(is_wr))) {
        xav_amir_tc_write_err(ins, base, disp, width, fpm, xav_amir_hlbl_p(ins, prev_ins, l2b))
    } else {
        ""
    };
    let imp_err = xav_amir_implicit_mem_err(ins, fpm);
    let llbl_esc_err = xav_amir_llbl_escape_err(ins, prev_ins, fpm, l2b);
    let tcbp = (if (al_truthy(&(is_bd)) && al_truthy(&(is_wr))) { xav_fpm_tc_prov(fpm, base) } else { None });
    let elbl_esc_err = xav_amir_elbl_escape_err(ins, be, tcbp, fpm);
    let mvr_err = (if ((op == 71) || (op == 150)) { xav_amir_root_word_store_err(ins, nth(1, ins), 8, vk) } else { (if (pairp(tcbp) &&
        al_eq(head(tcbp), sym("tcb")) &&
        numberp(tail(tcbp)) &&
        numberp(disp) &&
        (disp >= -1000000000) &&
        (disp <= 1000000000)) { xav_amir_root_word_store_err(ins, al_wrap((tail(tcbp) + disp)), width, vk) } else { "" }) });
    let gc_lo = al_wrap((-8 * al_wrap((nslots + 1))));
    let nhi = (if (xav_hi(flags) > nslots) { xav_hi(flags) } else { nslots });
    let gc_hi = al_wrap((-8 * al_wrap((nhi + 1))));
    let is_uncounted_cs_save = if al_truthy(&(framed)) {
        if al_truthy(&(has_pushi)) {
            (
                (nslots == 0) &&
                (
                    (op == 3) &&
                    (
                        (base == 5) &&
                        (
                            (
                                (!(xav_amir_cs_saved_bit(nth(3, ins)) == 0)) &&
                                (
                                    (!(al_truthy(&(xav_flag_p(flags, xav_amir_cs_saved_bit(nth(3, ins))))))) &&
                                    (!(al_truthy(&(xav_flag_p(flags, xav_amir_cs_dirty_bit(nth(3, ins)))))))
                                )
                            ) ||
                            (
                                ((nth(3, ins) == 12) || (nth(3, ins) == 13)) &&
                                (
                                    (disp == xav_amir_nhr_exp_off(fpm, nth(3, ins))) &&
                                    (
                                        (!(disp == 0)) &&
                                        (
                                            (!(al_truthy(&(xav_amir_nhr_saved_p(fpm, nth(3, ins)))))) &&
                                            (!(al_truthy(&(xav_amir_nhr_reg_dirty_p(fpm, nth(3, ins))))))
                                        )
                                    )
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
    };
    if ((op == 46) || (op == 47) || (op == 48) || (op == 49) || (op == 50)) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": data pseudo-op ", op.to_string(), " reached by control flow"))
    } else if ((op == 142) && al_eq(nth(1, ins), 5) && al_eq(nth(2, ins), -8)) {
        xav_amir_count_store(ins, st, fn_name, idx)
    } else if (al_truthy(&(xav_flag_p(flags, 1024))) &&
        al_truthy(&(framed)) &&
        ((mkind == 1) || (mkind == 2) || (op == 72) || (op == 73) || (op == 74)) &&
        al_truthy(&(fb)) &&
        (meta_ngc > 0) &&
        al_truthy(&(xav_amir_uninit_gc_read_p(rslots, rbp_off, width, meta_ngc)))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": read of a GC slot never written or left unscanned across a GC call"))
    } else if (al_truthy(&(xav_flag_p(flags, 1024))) &&
        al_truthy(&(framed)) &&
        (op == 19) &&
        (meta_ngc > 0) &&
        al_truthy(&(xav_amir_uninit_gc_read_p(rslots, al_wrap((rsp + 8)), 8, meta_ngc)))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": read of a GC slot never written or left unscanned across a GC call"))
    } else if (al_truthy(&(xav_flag_p(flags, 1024))) &&
        al_truthy(&(framed)) &&
        (meta_ngc > 0) &&
        (!(xav_amir_uncounted_gc_addr_off(ins, rsp, framed, fpm, meta_ngc, gc_lo)).is_none())) {
        let loff = xav_amir_uncounted_gc_addr_off(ins, rsp, framed, fpm, meta_ngc, gc_lo);
        (None, st, concat(fn_name, "@", idx.to_string(), ": address of GC slot [rbp", loff.to_string(), "] escapes outside the counted window (nslots=", nslots.to_string(), ")"))
    } else if ((mkind == 2) && al_truthy(&(xav_fpm_tc_stack_load_p(fpm, base, disp, width)))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": frame-derived address escapes into an XMM register"))
    } else if ((mkind == 2) && al_truthy(&(xav_fpm_tc_ptr_load_p(fpm, base, disp, width)))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": thread-context address escapes into an XMM register"))
    } else if ((mkind == 2) &&
        (al_truthy(&(xav_amir_llbl_reg_p(fpm, base))) ||
            al_truthy(&(xav_tc_handler_load_p(xav_fpm_tc_prov(fpm, base), disp, width))))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": local code label escapes into an XMM register"))
    } else if (al_truthy(&(is_sib_wr)) && (!be.is_none())) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": forbidden SIB store via ", xav_reg_name(base)))
    } else if (al_truthy(&(is_sib_wr)) && (!(xav_fp_base_ea(nth(2, ins), rsp, framed, fpm)).is_none())) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": forbidden SIB store with frame-derived index"))
    } else if (al_truthy(&(is_bd)) && (!al_truthy(&(framed))) && al_truthy(&(fb)) && (fea < rsp)) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": unframed access [", xav_reg_name(base), "+", disp.to_string(), "] below rsp"))
    } else if (al_truthy(&(is_bd)) &&
        (!al_truthy(&(framed))) &&
        al_truthy(&(is_wr)) &&
        al_truthy(&(fb)) &&
        al_truthy(&(if al_truthy(&(rbp_saved)) {
            (al_wrap((fea + width)) > -8)
        } else {
            (al_wrap((fea + width)) > 0)
        }))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": unframed write overlaps saved rbp/caller frame"))
    } else if (al_truthy(&(is_bd)) && (!al_truthy(&(framed))) && al_truthy(&(is_wr)) && (base == 5)) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": unframed write through caller [rbp+", disp.to_string(), "]"))
    } else if (al_truthy(&(is_wr)) && al_eq(be, sym("raw"))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": store through frame-derived address of unknown offset"))
    } else if (al_truthy(&(is_bd)) && al_truthy(&(framed)) && al_truthy(&(fb)) && (fea < rsp)) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": frame access below current rsp"))
    } else if (al_truthy(&(is_bd)) &&
        al_truthy(&(framed)) &&
        al_truthy(&(is_wr)) &&
        al_truthy(&(fb)) &&
        (rbp_end > -8)) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": R3/R4 write overlaps protected frame header/retaddr [rbp-8..+inf)"))
    } else if (al_truthy(&(is_bd)) &&
        al_truthy(&(framed)) &&
        al_truthy(&(is_wr)) &&
        al_truthy(&(fb)) &&
        (!al_truthy(&(is_uncounted_cs_save))) &&
        al_truthy(&(xav_amir_soffs_overlap_p(map_keys(soffs), soffs, rbp_off, rbp_end)))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": R3/R4 write overwrites saved callee-saved register slot"))
    } else if (al_truthy(&(is_bd)) &&
        al_truthy(&(framed)) &&
        al_truthy(&(has_pushi)) &&
        al_truthy(&(is_flt)) &&
        al_truthy(&(fb)) &&
        (nhi > 0) &&
        (rbp_off < -8) &&
        (rbp_end > gc_hi)) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": R2 violation: unboxed float/SIMD write overlaps GC-root slots"))
    } else {
        xav_amir_step_regs(ins, prev_ins, prev_vk, prev_aux, prev_nfx, st, fn_name, idx, meta_ngc, is_jtbl_last, l2b, rt_tbls, code_lbls, rmask, wmask, vec![mkind, base, disp, width, is_bd, is_wr, is_sib_wr, is_uncounted_cs_save], vec![esc_err, tc_esc_err, tc_wr_err, imp_err, llbl_esc_err, elbl_esc_err, mvr_err])
    }
}

/// Second check stage of xav-amir-step-inst: escape, TC-write, code-label and rip-label store/load, root-word and
/// r13/r12/rbp write checks, in their original order; `mi`/`errs` carry the first stage's memory facts and messages.
// local
fn xav_amir_step_regs(ins: Vec<Val>, prev_ins: Val, prev_vk: i64, prev_aux: i64, prev_nfx: i64, st: Vec<Val>, fn_name: String, idx: i64, meta_ngc: Val, is_jtbl_last: bool, l2b: XaiStrIntMap, rt_tbls: Vec<Val>, code_lbls: XaiStrSet, rmask: i64, wmask: i64, mi: Val, errs: Val) -> Val {
    let op = head(ins);
    let rsp = nth(0, st);
    let flags = nth(2, st);
    let amask = nth(3, st);
    let r12b = nth(4, st);
    let fpm = nth(10, st);
    let framed = xav_flag_p(flags, 1);
    let rbp_saved = xav_flag_p(flags, 4);
    let mkind = al_at(mi, 0);
    let base = al_at(mi, 1);
    let is_wr = al_at(mi, 5);
    let is_sib_wr = al_at(mi, 6);
    let esc_err = al_at(errs, 0);
    let tc_esc_err = al_at(errs, 1);
    let tc_wr_err = al_at(errs, 2);
    let imp_err = al_at(errs, 3);
    let llbl_esc_err = al_at(errs, 4);
    let elbl_esc_err = al_at(errs, 5);
    let mvr_err = al_at(errs, 6);
    if (!(esc_err == "")) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": ", esc_err))
    } else if (!(tc_esc_err == "")) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": ", tc_esc_err))
    } else if (!(tc_wr_err == "")) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": ", tc_wr_err))
    } else if (al_truthy(&(is_sib_wr)) &&
        ((!(xav_fpm_tc_prov(fpm, base)).is_none()) || (!(xav_fpm_tc_prov(fpm, nth(2, ins))).is_none()))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": forbidden SIB store into the thread context"))
    } else if (!(imp_err == "")) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": ", imp_err))
    } else if ((al_truthy(&(is_wr)) && al_truthy(&(xav_amir_llbl_reg_p(fpm, base)))) ||
        (al_truthy(&(is_sib_wr)) &&
            (al_truthy(&(xav_amir_llbl_reg_p(fpm, base))) ||
                al_truthy(&(xav_amir_llbl_reg_p(fpm, nth(2, ins)))))) ||
        ((op == 17) && al_truthy(&(xav_amir_code_ref_p(nth(1, ins), l2b))))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": store through a local code label or jump-table address"))
    } else if ((al_truthy(&(is_wr)) && al_truthy(&(xav_amir_elbl_reg_p(fpm, base)))) ||
        (al_truthy(&(is_sib_wr)) &&
            (al_truthy(&(xav_amir_elbl_reg_p(fpm, base))) ||
                al_truthy(&(xav_amir_elbl_reg_p(fpm, nth(2, ins))))))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": store through a rip-relative label address"))
    } else if ((((mkind == 1) || (mkind == 2)) && al_truthy(&(xav_amir_elbl_reg_p(fpm, base)))) ||
        ((mkind == 6) &&
            (al_truthy(&(xav_amir_elbl_reg_p(fpm, base))) ||
                al_truthy(&(xav_amir_elbl_reg_p(fpm, nth(3, ins))))))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": load through a rip-relative label address"))
    } else if (!(llbl_esc_err == "")) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": ", llbl_esc_err))
    } else if (!(elbl_esc_err == "")) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": ", elbl_esc_err))
    } else if (!(mvr_err == "")) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": ", mvr_err))
    } else if ((!((wmask & 8192) == 0)) && (!(al_truthy(&(xav_amir_nhr_saved_p(fpm, 13)))))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": forbidden write to nursery limit reg r13"))
    } else if ((!((wmask & 4096) == 0)) &&
        (!(al_truthy(&(xav_amir_nhr_saved_p(fpm, 12))))) &&
        (!(((op == 11) && (nth(1, ins) == 12) && (nth(2, ins) > 0) && ((nth(2, ins) & 7) == 0)) ||
            ((op == 14) &&
                (nth(1, ins) == 12) &&
                (!((amask & xav_bit(nth(2, ins))) == 0)) &&
                (nth(3, ins) > 0) &&
                ((nth(3, ins) & 7) == 0)) ||
            ((op == 1) && (nth(1, ins) == 12) && (!((r12b & xav_bit(nth(2, ins))) == 0)))))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": unauthorized write to nursery pointer r12"))
    } else if ((!((wmask & 32) == 0)) &&
        (!(((op == 1) &&
                (nth(1, ins) == 5) &&
                (nth(2, ins) == 4) &&
                (!al_truthy(&(framed))) &&
                (rsp == -8) &&
                al_truthy(&(rbp_saved))) ||
            ((op == 19) && (nth(1, ins) == 5) && al_truthy(&(rbp_saved)) && (rsp == -8))))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": unauthorized write to frame pointer rbp"))
    } else {
        xav_amir_step_cs(ins, prev_ins, prev_vk, prev_aux, prev_nfx, st, fn_name, idx, meta_ngc, is_jtbl_last, l2b, rt_tbls, code_lbls, rmask, wmask, mi)
    }
}

/// Third stage of xav-amir-step-inst: rejects writes to unsaved callee-saved registers, then computes the dirty bits,
/// saved offsets, alloc/r12 masks, aux word and frame map that the opcode transfer stages consume.
// local
fn xav_amir_step_cs(ins: Vec<Val>, prev_ins: Val, prev_vk: i64, prev_aux: i64, prev_nfx: i64, st: Vec<Val>, fn_name: String, idx: i64, meta_ngc: Val, is_jtbl_last: bool, l2b: XaiStrIntMap, rt_tbls: Vec<Val>, code_lbls: XaiStrSet, rmask: i64, wmask: i64, mi: Val) -> Val {
    let op = head(ins);
    let rsp = nth(0, st);
    let flags = nth(2, st);
    let amask = nth(3, st);
    let r12b = nth(4, st);
    let vk = nth(5, st);
    let rslots = nth(6, st);
    let soffs = nth(7, st);
    let aux = nth(8, st);
    let fpm = nth(10, st);
    let framed = xav_flag_p(flags, 1);
    let base = al_at(mi, 1);
    let disp = al_at(mi, 2);
    let width = al_at(mi, 3);
    let is_bd = al_at(mi, 4);
    let is_wr = al_at(mi, 5);
    let is_uncounted_cs_save = al_at(mi, 7);
    let w_cs = (wmask & 49160);
    let saved_cs_regs = ((if al_truthy(&(xav_flag_p(flags, 8))) { 8 } else { 0 }) | ((if al_truthy(&(xav_flag_p(flags, 16))) { 16384 } else { 0 }) | (if al_truthy(&(xav_flag_p(flags, 32))) { 32768 } else { 0 })));
    let unsaved_w = (w_cs & (saved_cs_regs ^ 65535));
    if (!(unsaved_w == 0)) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": R3/R4 violation: write to unsaved callee-saved reg ", xav_reg_name(xav_first_bit_loop(unsaved_w, 0))))
    } else {
        let is_rest_3 = (
            (op == 2) &&
            (
                (nth(1, ins) == 3) &&
                ((nth(2, ins) == 5) && (soffs.contains_key(3) && (nth(3, ins) == soffs.get(3))))
            )
        );
        let is_rest_14 = (
            (op == 2) &&
            (
                (nth(1, ins) == 14) &&
                ((nth(2, ins) == 5) && (soffs.contains_key(14) && (nth(3, ins) == soffs.get(14))))
            )
        );
        let is_rest_15 = (
            (op == 2) &&
            (
                (nth(1, ins) == 15) &&
                ((nth(2, ins) == 5) && (soffs.contains_key(15) && (nth(3, ins) == soffs.get(15))))
            )
        );
        let f1 = (if al_truthy(&(is_rest_3)) { xav_flag_clr(flags, 64) } else { (if (!((wmask & 8) == 0)) { xav_flag_set(flags, 64) } else { flags }) });
        let f2 = (if al_truthy(&(is_rest_14)) { xav_flag_clr(f1, 128) } else { (if (!((wmask & 16384) == 0)) { xav_flag_set(f1, 128) } else { f1 }) });
        let f3 = (if al_truthy(&(is_rest_15)) { xav_flag_clr(f2, 256) } else { (if (!((wmask & 32768) == 0)) { xav_flag_set(f2, 256) } else { f2 }) });
        let f3b = if ((!((wmask & 512) == 0)) ||
                (op == 53) ||
                (((op == 71) || (op == 150)) &&
                    al_truthy(&({
                        let off = nth(1, ins);
                        ((!numberp(off)) || ((off > 200) && (off < 216)))
                    }))) ||
                (al_truthy(&(is_bd)) &&
                    al_truthy(&(is_wr)) &&
                    al_truthy(&(xav_amir_tcb_mv_write_p(fpm, base, disp, width))))) {
            xav_flag_clr(f3, 2048)
        } else {
            f3
        };
        let mv_cmov_p = xav_amir_mv_cmov_ok_p(prev_ins, ins, if al_truthy(&(xav_flag_p(f3b, 4096))) {
            (if al_truthy(&(xav_flag_p(f3b, 8192))) { xav_flag_p(f3b, 16384) } else { None })
        } else {
            None
        }, vk);
        let f3c = (if ((op == 18) ||
            (op == 19) ||
            (op == 20) ||
            (!((wmask & 16) == 0)) ||
            (((op == 71) || (op == 150)) &&
                al_truthy(&({
                    let off = nth(1, ins);
                    (numberp(off) && ((off > 208) && (off < 232)))
                }))) ||
            (al_truthy(&(is_bd)) &&
                al_truthy(&(is_wr)) &&
                al_truthy(&(xav_amir_tcb_mv_write_p(fpm, base, disp, width))))) { xav_flag_clr(f3b, 28672) } else { (if ((op == 70) &&
            (nth(1, ins) == 11) &&
            (nth(2, ins) == 216) &&
            al_truthy(&(xav_flag_p(f3b, 4096)))) { xav_flag_set(f3b, 8192) } else { {
            let fc0 = (if (!((wmask & 2048) == 0)) { xav_flag_clr(f3b, 8192) } else { f3b });
            if ((!al_truthy(&(mv_cmov_p))) && (!((wmask & 262) == 0))) {
                xav_flag_clr(fc0, 16384)
            } else {
                fc0
            }
        } }) });
        let f4 = if (al_truthy(&(is_uncounted_cs_save)) && (!(xav_amir_cs_saved_bit(nth(3, ins)) == 0))) {
            xav_flag_set(f3c, xav_amir_cs_saved_bit(nth(3, ins)))
        } else {
            f3c
        };
        let soffs1 = (if al_truthy(&(is_uncounted_cs_save)) { map_put(soffs, nth(3, ins), disp) } else { soffs });
        let is_nhr_save_12 = (if al_truthy(&(is_uncounted_cs_save)) { (nth(3, ins) == 12) } else { None });
        let is_nhr_save_13 = (if al_truthy(&(is_uncounted_cs_save)) { (nth(3, ins) == 13) } else { None });
        let is_rest_12 = (
            (op == 2) &&
            (
                (nth(1, ins) == 12) &&
                ((nth(2, ins) == 5) && (soffs.contains_key(12) && (nth(3, ins) == soffs.get(12))))
            )
        );
        let is_rest_13 = (
            (op == 2) &&
            (
                (nth(1, ins) == 13) &&
                ((nth(2, ins) == 5) && (soffs.contains_key(13) && (nth(3, ins) == soffs.get(13))))
            )
        );
        let w12 = (!((wmask & 4096) == 0));
        let w13 = (!((wmask & 8192) == 0));
        let nhr_cs0 = al_map_get_or(fpm, 39, 0);
        let nhr_cs1 = (if al_truthy(&(is_nhr_save_12)) { (nhr_cs0 | 1) } else { (if al_truthy(&(is_nhr_save_13)) { (nhr_cs0 | 2) } else { nhr_cs0 }) });
        let nhr_cs2 = (if al_truthy(&(is_rest_12)) { (nhr_cs1 & (4 ^ -1)) } else { (if (al_truthy(&(w12)) && (!((nhr_cs1 & 1) == 0))) { (nhr_cs1 | 4) } else { nhr_cs1 }) });
        let nhr_cs3 = (if al_truthy(&(is_rest_13)) { (nhr_cs2 & (8 ^ -1)) } else { (if (al_truthy(&(w13)) && (!((nhr_cs2 & 2) == 0))) { (nhr_cs2 | 8) } else { nhr_cs2 }) });
        let r12_borrowed_p = (!((nhr_cs3 & 5) == 0));
        let notw = ((wmask ^ 65535) & 65535);
        let am1 = {
            let a0 = if al_truthy(&(r12_borrowed_p)) {
                (amask & (notw & (4096 ^ 65535)))
            } else {
                ((amask & notw) | 4096)
            };
            if ((op == 1) && (!((amask & xav_bit(nth(2, ins))) == 0))) {
                (a0 | xav_bit(nth(1, ins)))
            } else if ((op == 14) &&
                (!((amask & xav_bit(nth(2, ins))) == 0)) &&
                (nth(3, ins) >= 0) &&
                ((nth(3, ins) & 7) == 0)) {
                (a0 | xav_bit(nth(1, ins)))
            } else {
                a0
            }
        };
        let b1 = if (al_truthy(&(w12)) || al_truthy(&(r12_borrowed_p))) {
            0
        } else {
            {
                let b0 = (r12b & notw);
                if ((op == 14) &&
                    (!((amask & xav_bit(nth(2, ins))) == 0)) &&
                    (nth(3, ins) > 0) &&
                    ((nth(3, ins) & 7) == 0)) {
                    (b0 | xav_bit(nth(1, ins)))
                } else if ((op == 11) &&
                    (nth(2, ins) > 0) &&
                    ((nth(2, ins) & 7) == 0) &&
                    ((!((amask & xav_bit(nth(1, ins))) == 0)) || (!((r12b & xav_bit(nth(1, ins))) == 0)))) {
                    (b0 | xav_bit(nth(1, ins)))
                } else {
                    b0
                }
            }
        };
        let aux1 = xav_amir_fx_slot_load(
            xav_amir_step_aux(ins, prev_ins, prev_aux, aux, vk, amask, wmask),
            ins,
            rsp,
            framed,
            rslots,
            fpm
        );
        let fpm0 = xav_amir_llbl_step(
            ins,
            prev_ins,
            fpm,
            xav_amir_cstack_step(
                ins,
                fpm,
                xav_amir_cslot_fill_step(
                    ins,
                    prev_ins,
                    rsp,
                    fpm,
                    xav_step_fpm(ins, rsp, framed, xav_amir_pair_fpm(ins, prev_ins, fpm), rmask, wmask)
                )
            ),
            l2b,
            rmask,
            wmask,
            code_lbls
        );
        let fpm1 = (if (!(nhr_cs3 == 0)) { map_put(fpm0, 39, nhr_cs3) } else { (if fpm0.contains_key(39) { map_del(fpm0, 39) } else { fpm0 }) });
        xav_amir_step_xfer(ins, prev_ins, prev_vk, prev_aux, prev_nfx, st, fn_name, idx, meta_ngc, is_jtbl_last, l2b, rt_tbls, code_lbls, vec![f4, soffs1, am1, b1, aux1, fpm1, mv_cmov_p], wmask)
    }
}

/// Fourth stage of xav-amir-step-inst: dispatches the opcode-specific transfer (push/pop, rsp arithmetic, calls, or
/// control flow and every other instruction) in the original clause order.
// local
fn xav_amir_step_xfer(ins: Vec<Val>, prev_ins: Val, prev_vk: i64, prev_aux: i64, prev_nfx: i64, st: Vec<Val>, fn_name: String, idx: i64, meta_ngc: Val, is_jtbl_last: bool, l2b: XaiStrIntMap, rt_tbls: Vec<Val>, code_lbls: XaiStrSet, nx: Val, wmask: i64) -> Val {
    let op = head(ins);
    if ((op == 18) || (op == 20) || (op == 19)) {
        xav_amir_step_push_pop(ins, prev_ins, prev_vk, prev_aux, prev_nfx, st, fn_name, idx, meta_ngc, is_jtbl_last, l2b, rt_tbls, code_lbls, nx, wmask)
    } else if (((op == 1) && (nth(1, ins) == 5) && (nth(2, ins) == 4)) ||
        ((op == 1) && (nth(1, ins) == 4) && (nth(2, ins) == 5)) ||
        ((op == 12) && (nth(1, ins) == 4)) ||
        ((op == 11) && (nth(1, ins) == 4))) {
        xav_amir_step_rsp(ins, prev_ins, prev_vk, prev_aux, prev_nfx, st, fn_name, idx, meta_ngc, is_jtbl_last, l2b, rt_tbls, code_lbls, nx, wmask)
    } else if ((op == 9) || (op == 59)) {
        xav_amir_step_call(ins, prev_ins, prev_vk, prev_aux, prev_nfx, st, fn_name, idx, meta_ngc, is_jtbl_last, l2b, rt_tbls, code_lbls, nx, wmask)
    } else {
        xav_amir_step_ctl(ins, prev_ins, prev_vk, prev_aux, prev_nfx, st, fn_name, idx, meta_ngc, is_jtbl_last, l2b, rt_tbls, code_lbls, nx, wmask)
    }
}

/// Transfer for push r (18), push-i (20) and pop r (19): frame-slot, saved-register and prologue checks plus the
/// pushed or popped slot's value kind.
// local
fn xav_amir_step_push_pop(ins: Vec<Val>, prev_ins: Val, prev_vk: i64, prev_aux: i64, prev_nfx: i64, st: Vec<Val>, fn_name: String, idx: i64, meta_ngc: Val, is_jtbl_last: bool, l2b: XaiStrIntMap, rt_tbls: Vec<Val>, code_lbls: XaiStrSet, nx: Val, wmask: i64) -> Val {
    let op = head(ins);
    let rsp = nth(0, st);
    let nslots = nth(1, st);
    let flags = nth(2, st);
    let vk = nth(5, st);
    let rslots = nth(6, st);
    let nfx = nth(9, st);
    let framed = xav_flag_p(flags, 1);
    let has_pushi = xav_flag_p(flags, 2);
    let rbp_saved = xav_flag_p(flags, 4);
    let in_gc_pro = xav_flag_p(flags, 512);
    let nhi = (if (xav_hi(flags) > nslots) { xav_hi(flags) } else { nslots });
    let f4 = al_at(nx, 0);
    let soffs1 = al_at(nx, 1);
    let am1 = al_at(nx, 2);
    let b1 = al_at(nx, 3);
    let aux1 = al_at(nx, 4);
    let fpm1 = al_at(nx, 5);
    if (op == 18) {
        let r = nth(1, ins);
        let nrsp = al_wrap((rsp - 8));
        let poff = al_wrap((nrsp + 8));
        if ((r == 5) && (al_truthy(&(framed)) || (!(rsp == 0)) || al_truthy(&(rbp_saved)))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": non-canonical push rbp"))
        } else if (al_truthy(&(framed)) && (!al_truthy(&(has_pushi))) && (rsp == -8)) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R4 violation: framed prologue must start with push-i nslots"))
        } else if (al_truthy(&(framed)) &&
            al_truthy(&(has_pushi)) &&
            ((poff > -16) ||
                al_truthy(&(xav_amir_soffs_overlap_p(map_keys(soffs1), soffs1, poff, al_wrap((poff + 8))))))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R3/R4 violation: push overwrites protected frame slot"))
        } else {
            let csb = xav_amir_cs_saved_bit(r);
            let is_pro_save = if al_truthy(&(framed)) {
                if al_truthy(&(has_pushi)) {
                    if al_truthy(&(in_gc_pro)) {
                        if (nslots > 0) {
                            if (!(csb == 0)) {
                                if (!(al_truthy(&(xav_flag_p(f4, csb))))) {
                                    xav_amir_is_gc_slot_p(framed, has_pushi, nslots, poff)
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
            let nfl = (if ((r == 5) && (!al_truthy(&(framed))) && (rsp == 0) && (!al_truthy(&(rbp_saved)))) { xav_flag_set(f4, 4) } else { (if al_truthy(&(is_pro_save)) { xav_flag_set(f4, csb) } else { xav_flag_clr(f4, 512) }) });
            let soffs2 = (if al_truthy(&(is_pro_save)) { map_put(soffs1, r, poff) } else { soffs1 });
            let nrslots = if (al_truthy(&(framed)) && (!al_truthy(&(is_pro_save))) && (poff <= -16)) {
                {
                    let rk = xav_vk_get(vk, r);
                    if ((rk == 2) || (rk == 0)) {
                        map_put(rslots, poff, true)
                    } else if al_truthy(&(xav_nfx_p(nfx, r))) {
                        map_put(rslots, poff, sym("nfx"))
                    } else if rslots.contains_key(poff) {
                        map_del(rslots, poff)
                    } else {
                        rslots
                    }
                }
            } else {
                rslots
            };
            (true, xav_amir_mk_st(nrsp, nslots, nfl, am1, b1, vk, nrslots, soffs2, aux1, nfx, fpm1), None)
        }
    } else if (op == 20) {
        let imm = nth(1, ins);
        let nrsp = al_wrap((rsp - 8));
        let poff = al_wrap((nrsp + 8));
        if (al_truthy(&(framed)) && (!al_truthy(&(has_pushi))) && (rsp == -8)) {
            let nhr_meta = (if (meta_ngc == 0) { xav_amir_nhr_hdr_meta(imm) } else { 0 });
            if (nhr_meta > 0) {
                let pfl = xav_hi_set(xav_flag_set(xav_flag_set(f4, 2), 512), 0);
                (true, xav_amir_mk_st(nrsp, 0, pfl, am1, b1, vk, rslots, soffs1, aux1, nfx, map_put(fpm1, 38, nhr_meta)), None)
            } else if (imm < 0) {
                (None, st, concat(fn_name, "@", idx.to_string(), ": negative prologue nslots ", imm.to_string()))
            } else {
                let pfl = xav_hi_set(xav_flag_set(xav_flag_set(f4, 2), 512), imm);
                (true, xav_amir_mk_st(
                    nrsp,
                    imm,
                    (if ((meta_ngc > 0) && (imm < meta_ngc)) { xav_flag_set(pfl, 1024) } else { pfl }),
                    am1,
                    b1,
                    vk,
                    rslots,
                    soffs1,
                    aux1,
                    nfx,
                    fpm1
                ), None)
            }
        } else if (al_truthy(&(framed)) &&
            al_truthy(&(has_pushi)) &&
            ((poff > -16) ||
                al_truthy(&(xav_amir_soffs_overlap_p(map_keys(soffs1), soffs1, poff, al_wrap((poff + 8))))))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R3/R4 violation: push-i overwrites protected frame slot"))
        } else {
            let nfl = xav_flag_clr(f4, 512);
            let nrslots = if (al_truthy(&(framed)) && (poff <= -16)) {
                (if (imm == 7) { map_put(rslots, poff, sym("nfx")) } else { (if (al_mod(imm, 8) == 0) { (if rslots.contains_key(poff) { map_del(rslots, poff) } else { rslots }) } else { map_put(rslots, poff, true) }) })
            } else {
                rslots
            };
            (true, xav_amir_mk_st(nrsp, nslots, nfl, am1, b1, vk, nrslots, soffs1, aux1, nfx, fpm1), None)
        }
    } else if (op == 19) {
        let r = nth(1, ins);
        let nrsp = al_wrap((rsp + 8));
        if (r == 4) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": forbidden pop rsp"))
        } else if (nrsp > 0) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": pop underflow (rsp > 0)"))
        } else if ((r == 5) && ((!al_truthy(&(rbp_saved))) || (!(rsp == -8)))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": non-canonical pop rbp"))
        } else if (al_truthy(&(framed)) &&
            al_truthy(&(if al_truthy(&(has_pushi)) {
                if (nrsp > -16) {
                    true
                } else {
                    if ((nhi > 0) && (nrsp > al_wrap((-8 * al_wrap((nhi + 2)))))) {
                        true
                    } else {
                        xav_amir_soffs_popped_p(map_keys(soffs1), soffs1, al_wrap((nrsp + 8)))
                    }
                }
            } else {
                (nrsp > -8)
            }))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R3/R4 violation: pop rises into protected frame slot"))
        } else if (al_truthy(&(rbp_saved)) && (!(r == 5)) && (nrsp > -8)) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R3/R4 violation: pop rises above saved rbp slot"))
        } else {
            let poff = al_wrap((rsp + 8));
            let rtag = (if (al_truthy(&(framed)) && (poff <= -16)) { rslots.get(poff) } else { None });
            let nfl = (if (r == 5) { xav_flag_clr(f4, 2623) } else { xav_flag_clr(f4, 512) });
            let nsoffs = (if (r == 5) { HashMap::new() } else { soffs1 });
            let nrslots = if (al_truthy(&(framed)) && rslots.contains_key(poff)) {
                map_del(rslots, poff)
            } else {
                rslots
            };
            let pop_vk = (if ((r == 5) || (!al_truthy(&(framed)))) { 2 } else { (if (poff > -16) { 2 } else { (if (al_eq(rtag, sym("nfx")) || al_eq(rtag, sym("fx"))) { 1 } else { (if al_eq(rtag, sym("uninit")) { if ((!(al_truthy(&(xav_flag_p(f4, 1024))))) ||
                    al_truthy(&(xav_amir_is_gc_slot_p(framed, has_pushi, nhi, poff)))) {
                2
            } else {
                3
            } } else { (if (!rtag.is_none()) { 2 } else { 3 }) }) }) }) });
            let nnfx = xav_nfx_put(
                nfx,
                r,
                if al_truthy(&(framed)) {
                    ((!(r == 5)) && ((poff <= -16) && al_eq(rtag, sym("nfx"))))
                } else {
                    None
                }
            );
            (true, xav_amir_mk_st(
                nrsp,
                nslots,
                nfl,
                am1,
                b1,
                xav_vk_set(vk, r, pop_vk),
                nrslots,
                nsoffs,
                aux1,
                nnfx,
                (if (r == 5) { xav_amir_nhr_teardown_fpm(fpm1) } else { fpm1 })
            ), None)
        }
    } else {
        None
    }
}

/// Transfer for the rsp/rbp frame moves (mov rbp,rsp / mov rsp,rbp) and rsp arithmetic (sub/add rsp, k).
// local
fn xav_amir_step_rsp(ins: Vec<Val>, prev_ins: Val, prev_vk: i64, prev_aux: i64, prev_nfx: i64, st: Vec<Val>, fn_name: String, idx: i64, meta_ngc: Val, is_jtbl_last: bool, l2b: XaiStrIntMap, rt_tbls: Vec<Val>, code_lbls: XaiStrSet, nx: Val, wmask: i64) -> Val {
    let op = head(ins);
    let rsp = nth(0, st);
    let nslots = nth(1, st);
    let flags = nth(2, st);
    let vk = nth(5, st);
    let rslots = nth(6, st);
    let nfx = nth(9, st);
    let framed = xav_flag_p(flags, 1);
    let has_pushi = xav_flag_p(flags, 2);
    let rbp_saved = xav_flag_p(flags, 4);
    let gc_lo = al_wrap((-8 * al_wrap((nslots + 1))));
    let nhi = (if (xav_hi(flags) > nslots) { xav_hi(flags) } else { nslots });
    let f4 = al_at(nx, 0);
    let soffs1 = al_at(nx, 1);
    let am1 = al_at(nx, 2);
    let b1 = al_at(nx, 3);
    let aux1 = al_at(nx, 4);
    let fpm1 = al_at(nx, 5);
    if ((op == 1) && (nth(1, ins) == 5) && (nth(2, ins) == 4)) {
        (true, xav_amir_mk_st(rsp, nslots, xav_flag_set(f4, 1), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
    } else if ((op == 1) && (nth(1, ins) == 4) && (nth(2, ins) == 5)) {
        if (!(al_truthy(&(framed)) && al_truthy(&(rbp_saved)))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": illegal mov rsp, rbp"))
        } else {
            (true, xav_amir_mk_st(
                -8,
                nslots,
                xav_flag_clr(f4, 2619),
                am1,
                b1,
                vk,
                HashMap::new(),
                HashMap::new(),
                aux1,
                nfx,
                xav_amir_nhr_teardown_fpm(fpm1)
            ), None)
        }
    } else if ((op == 12) && (nth(1, ins) == 4)) {
        let k = nth(2, ins);
        if (al_truthy(&(framed)) && (!al_truthy(&(has_pushi))) && (rsp == -8)) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R4 violation: framed prologue missing push-i nslots"))
        } else if ((k < 0) || (!((k & 7) == 0))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": invalid sub rsp, ", k.to_string()))
        } else {
            let nrsp = al_wrap((rsp - k));
            let nrslots0 = if (al_truthy(&(framed)) && al_truthy(&(has_pushi)) && (nslots > 0)) {
                xav_amir_taint_gc_range(al_wrap((nrsp + 8)), al_wrap((rsp + 8)), gc_lo, rslots)
            } else {
                rslots
            };
            let nrslots = if al_truthy(&(framed)) {
                xav_amir_uninit_below_window(al_wrap((nrsp + 8)), al_wrap((rsp + 8)), nslots, nrslots0, None)
            } else {
                nrslots0
            };
            (true, xav_amir_mk_st(nrsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, nrslots, soffs1, aux1, nfx, fpm1), None)
        }
    } else if ((op == 11) && (nth(1, ins) == 4)) {
        let k = nth(2, ins);
        let nrsp = al_wrap((rsp + k));
        if ((k < 0) ||
            (!((k & 7) == 0)) ||
            (nrsp > 0) ||
            (al_truthy(&(rbp_saved)) && (nrsp > -8)) ||
            (al_truthy(&(framed)) &&
                al_truthy(&(if al_truthy(&(has_pushi)) {
                    if (nrsp > -16) {
                        true
                    } else {
                        if ((nhi > 0) && (nrsp > al_wrap((-8 * al_wrap((nhi + 2)))))) {
                            true
                        } else {
                            xav_amir_soffs_popped_p(map_keys(soffs1), soffs1, al_wrap((nrsp + 8)))
                        }
                    }
                } else {
                    (nrsp > -8)
                })))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": invalid add rsp, ", k.to_string()))
        } else {
            (true, xav_amir_mk_st(nrsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
        }
    } else {
        None
    }
}

/// Transfer for call (9) / call-r (59): R1 and R4 checks at the safepoint, then the post-call clobbered state.
// local
fn xav_amir_step_call(ins: Vec<Val>, prev_ins: Val, prev_vk: i64, prev_aux: i64, prev_nfx: i64, st: Vec<Val>, fn_name: String, idx: i64, meta_ngc: Val, is_jtbl_last: bool, l2b: XaiStrIntMap, rt_tbls: Vec<Val>, code_lbls: XaiStrSet, nx: Val, wmask: i64) -> Val {
    let op = head(ins);
    let rsp = nth(0, st);
    let nslots = nth(1, st);
    let flags = nth(2, st);
    let vk = nth(5, st);
    let rslots = nth(6, st);
    let nfx = nth(9, st);
    let fpm = nth(10, st);
    let framed = xav_flag_p(flags, 1);
    let has_pushi = xav_flag_p(flags, 2);
    let strict_noalloc = nth(0, rt_tbls);
    let gc_lo = al_wrap((-8 * al_wrap((nslots + 1))));
    let nhi = (if (xav_hi(flags) > nslots) { xav_hi(flags) } else { nslots });
    let f4 = al_at(nx, 0);
    let soffs1 = al_at(nx, 1);
    let am1 = al_at(nx, 2);
    let b1 = al_at(nx, 3);
    let aux1 = al_at(nx, 4);
    if ((op == 9) || (op == 59)) {
        let tgt = (if (op == 9) { nth(1, ins) } else { None });
        let is_trap = (if (!tgt.is_none()) { xav_trap_label_p(tgt) } else { None });
        let is_gc_call = ((!al_truthy(&(is_trap))) && (tgt.is_none() || (!strict_noalloc.contains_key(tgt))));
        if ((rsp > 0) || (!((rsp & 7) == 0))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": unaligned/positive rsp=", rsp.to_string(), " at call"))
        } else if ((op == 59) && (!((al_map_get_or(fpm, 36, 0) & xav_bit(nth(1, ins))) == 0))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": forbidden indirect call-r to local code label"))
        } else if ((op == 9) && al_truthy(&(xav_amir_llbl_reg_p(fpm, xav_amir_tramp_target_reg(tgt))))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": forbidden indirect transfer through ", tgt, " to local code label in ", xav_reg_name(xav_amir_tramp_target_reg(tgt))))
        } else if (al_truthy(&(is_trap)) && (tgt == "rt_unwind_return") && (!(xav_amir_deliver_err(st, 1) == ""))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": ", xav_amir_deliver_err(st, 1)))
        } else if al_truthy(&(xav_amir_nhr_unsaved_decl_p(fpm))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R4 violation: call/trap ", (if tgt.is_none() { "<indirect>" } else { tgt }), " before declared r12/r13 save"))
        } else if ((fpm.contains_key(38) || al_truthy(&(xav_amir_nhr_dirty_p(fpm)))) &&
            (!al_truthy(&(is_trap))) &&
            al_truthy(&({
                let mir_nhr = (if (xav_list_len(rt_tbls) > 5) { nth(5, rt_tbls) } else { None });
                (
                    (op == 59) ||
                    (!(stringp(tgt) &&
                        (al_truthy(&(xav_amir_rt_nhr_safe_p(tgt, strict_noalloc))) ||
                            ((!mir_nhr.is_none()) && mir_nhr.contains_key(tgt)))))
                )
            }))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R4 violation: heap-register-clobbering call ", (if tgt.is_none() { "<indirect>" } else { tgt }), " while r12/r13 borrowed"))
        } else if (al_truthy(&(is_trap)) && (!(xav_amir_call_prov_err(op, tgt, st, fn_name, idx) == ""))) {
            (None, st, xav_amir_call_prov_err(op, tgt, st, fn_name, idx))
        } else if al_truthy(&(is_trap)) {
            (true, st, None)
        } else if (al_truthy(&(is_gc_call)) && (!(al_truthy(&(framed)) && al_truthy(&(has_pushi))))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R4 violation: GC-capable call ", (if tgt.is_none() { "<indirect>" } else { tgt }), " without counted frame header"))
        } else if (al_truthy(&(is_gc_call)) &&
            (meta_ngc > 0) &&
            (nslots < meta_ngc) &&
            (!(al_truthy(&(xav_flag_p(f4, 1024)))))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R4 violation: push-i nslots=", nslots.to_string(), " smaller than required GC slots ", meta_ngc.to_string()))
        } else if (al_truthy(&(is_gc_call)) && (nhi > 0) && (rsp > al_wrap((-8 * al_wrap((nhi + 2)))))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R4 violation: nslots=", nhi.to_string(), " exceeds allocated stack rsp=", rsp.to_string()))
        } else if (al_truthy(&(is_gc_call)) &&
            (nhi > 0) &&
            al_truthy(&(xav_amir_rslots_bad_p(rslots, framed, has_pushi, nslots, nhi)))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R1 violation: raw/uninit value live in GC-root slot at call ", (if tgt.is_none() { "<indirect>" } else { tgt })))
        } else if (al_truthy(&(is_gc_call)) &&
            (nhi > 0) &&
            ((al_truthy(&(xav_flag_p(f4, 8))) && (xav_vk_get(vk, 3) == 2)) ||
                (al_truthy(&(xav_flag_p(f4, 16))) && (xav_vk_get(vk, 14) == 2)) ||
                (al_truthy(&(xav_flag_p(f4, 32))) && (xav_vk_get(vk, 15) == 2)))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R1 violation: raw unboxed value in callee-saved GC root reg at call ", (if tgt.is_none() { "<indirect>" } else { tgt })))
        } else if (al_truthy(&(is_gc_call)) &&
            al_truthy(&(xav_flag_p(f4, 1024))) &&
            al_truthy(&(framed)) &&
            (meta_ngc > 0) &&
            (!(xav_amir_fpm_uncounted_gc_err(fpm, 0, nslots, meta_ngc, gc_lo) == ""))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": ", xav_amir_fpm_uncounted_gc_err(fpm, 0, nslots, meta_ngc, gc_lo)))
        } else if (!(xav_amir_call_prov_err(op, (if (op == 59) { nth(1, ins) } else { tgt }), st, fn_name, idx) == "")) {
            (None, st, xav_amir_call_prov_err(op, (if (op == 59) { nth(1, ins) } else { tgt }), st, fn_name, idx))
        } else {
            let (gset, _gclr, _xset, _xclr) = xav_call_clobber_masks(tgt, rt_tbls, HashMap::new());
            let is_alloc_call = ((tgt == "rt_alloc") || (tgt == "rt_alloc_slow"));
            let is_f64abi_tgt = (if stringp(tgt) { xav_str_ends_with_p(tgt, "$f64") } else { None });
            let is_user_call = (if (!al_truthy(&(is_f64abi_tgt))) { xav_mv_user_call_p(tgt) } else { None });
            let ret_vk = if (al_truthy(&(is_f64abi_tgt)) ||
                    al_truthy(&(is_alloc_call)) ||
                    al_truthy(&(xav_rt_i64_unbox_p(tgt)))) {
                2
            } else {
                1
            };
            let vk0 = xav_vk_clobber_mask_loop(vk, gset, 0);
            let vk1a = xav_vk_set(vk0, 0, ret_vk);
            let vk1 = if (al_truthy(&(is_user_call)) && (!(tgt == "rt_b_funcall"))) {
                xav_vk_set(xav_vk_set(xav_vk_set(vk1a, 2, 1), 1, 1), 8, 1)
            } else {
                vk1a
            };
            let nam = if al_truthy(&(is_gc_call)) {
                (if al_truthy(&(is_alloc_call)) { 4097 } else { 4096 })
            } else {
                ((am1 & 53256) | 4096)
            };
            let nb1 = (if al_truthy(&(is_gc_call)) { 0 } else { (b1 & 53256) });
            let naux_fx = {
                let cs_fx = ((aux1 >> 16) & 49160);
                if al_truthy(&(xav_rt_fx_ret_p(tgt))) {
                    (cs_fx | 1)
                } else {
                    cs_fx
                }
            };
            let naux = xav_amir_pack_aux(0, naux_fx, 0);
            let nnfx0 = (nfx & ((gset ^ 65535) & 65535));
            let nnfx = xav_nfx_put(nnfx0, 0, xav_rt_nonfx_ret_p(tgt));
            let nfpm = xav_ubnd_del_mask_loop(
                xav_amir_llbl_clr(
                    xav_fpm_catch_changed(xav_fpm_del_mask(fpm, (gset | 1))),
                    (if (tgt == "rt_tail_guard_chk") { 0 } else { 1 })
                ),
                (gset | 1),
                0
            );
            let nfl_call = {
                let fc = xav_flag_clr(f4, 31232);
                if al_truthy(&(is_user_call)) {
                    xav_flag_set(fc, 16384)
                } else {
                    fc
                }
            };
            (true, xav_amir_mk_st(
                rsp,
                nslots,
                nfl_call,
                nam,
                nb1,
                vk1,
                if (al_truthy(&(is_gc_call)) && al_truthy(&(framed)) && al_truthy(&(xav_flag_p(f4, 1024)))) {
                    xav_amir_uninit_below_window(al_wrap((rsp + 8)), -8, nslots, rslots, true)
                } else {
                    rslots
                },
                soffs1,
                naux,
                nnfx,
                nfpm
            ), None)
        }
    } else {
        None
    }
}

/// Transfer for conditional tail jcc, ret (21), jmp (7/8) and jmp-r (60) R3 checks; every other instruction updates
/// the value kinds and raw slots (xav-amir-update-vkind).
// local
fn xav_amir_step_ctl(ins: Vec<Val>, prev_ins: Val, prev_vk: i64, prev_aux: i64, prev_nfx: i64, st: Vec<Val>, fn_name: String, idx: i64, meta_ngc: Val, is_jtbl_last: bool, l2b: XaiStrIntMap, rt_tbls: Vec<Val>, code_lbls: XaiStrSet, nx: Val, wmask: i64) -> Val {
    let op = head(ins);
    let rsp = nth(0, st);
    let nslots = nth(1, st);
    let flags = nth(2, st);
    let amask = nth(3, st);
    let vk = nth(5, st);
    let rslots = nth(6, st);
    let aux = nth(8, st);
    let nfx = nth(9, st);
    let fpm = nth(10, st);
    let framed = xav_flag_p(flags, 1);
    let has_pushi = xav_flag_p(flags, 2);
    let rbp_saved = xav_flag_p(flags, 4);
    let nhi = (if (xav_hi(flags) > nslots) { xav_hi(flags) } else { nslots });
    let f4 = al_at(nx, 0);
    let soffs1 = al_at(nx, 1);
    let am1 = al_at(nx, 2);
    let b1 = al_at(nx, 3);
    let aux1 = al_at(nx, 4);
    let fpm1 = al_at(nx, 5);
    let mv_cmov_p = al_at(nx, 6);
    if (((op == 5) || (op == 6)) &&
        (nth(2, ins) == "rt_unwind_return") &&
        (!(xav_amir_deliver_err(st, 1) == ""))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": ", xav_amir_deliver_err(st, 1)))
    } else if (((op == 5) || (op == 6)) &&
        al_truthy(&(xav_trap_label_p(nth(2, ins)))) &&
        al_truthy(&(xav_amir_nhr_unsaved_decl_p(fpm)))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": R4 violation: trap jump ", (nth(2, ins)).to_string(), " before declared r12/r13 save"))
    } else if (((op == 5) || (op == 6)) &&
        (!(l2b.contains_key(xav_lbl_key(nth(2, ins))))) &&
        (!(xav_amir_call_prov_err(op, nth(2, ins), st, fn_name, idx) == ""))) {
        (None, st, xav_amir_call_prov_err(op, nth(2, ins), st, fn_name, idx))
    } else if (((op == 5) || (op == 6)) &&
        (!(l2b.contains_key(xav_lbl_key(nth(2, ins))))) &&
        (!(al_truthy(&(xav_trap_label_p(nth(2, ins)))))) &&
        ((!(rsp == 0)) ||
            al_truthy(&(framed)) ||
            al_truthy(&(rbp_saved)) ||
            (!((f4 & 448) == 0)) ||
            al_truthy(&(xav_amir_nhr_dirty_p(fpm1))) ||
            pairp(al_map_get_or(fpm, 35, None)))) {
        (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: conditional tail jcc to ", (nth(2, ins)).to_string(), (if (!(rsp == 0)) { concat(" with rsp=", rsp.to_string()) } else { (if (al_truthy(&(framed)) || al_truthy(&(rbp_saved))) { " with unpopped frame" } else { (if ((!((f4 & 448) == 0)) || al_truthy(&(xav_amir_nhr_dirty_p(fpm1)))) { " with dirty callee-saved reg" } else { " with a catch record still installed" }) }) })))
    } else if (op == 21) {
        if (!(rsp == 0)) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: ret with non-zero rsp=", rsp.to_string()))
        } else if (al_truthy(&(framed)) || al_truthy(&(rbp_saved))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: ret with unpopped frame"))
        } else if ((!((f4 & 448) == 0)) || al_truthy(&(xav_amir_nhr_dirty_p(fpm1)))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: ret with unrestored callee-saved reg"))
        } else if pairp(al_map_get_or(fpm, 35, None)) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: ret with a catch record still installed"))
        } else {
            (true, xav_amir_mk_st(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
        }
    } else if ((op == 7) || (op == 8)) {
        let tgt = nth(1, ins);
        if ((tgt == "rt_unwind_return") && (!(xav_amir_deliver_err(st, 1) == ""))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": ", xav_amir_deliver_err(st, 1)))
        } else if (al_truthy(&(xav_trap_label_p(tgt))) && al_truthy(&(xav_amir_nhr_unsaved_decl_p(fpm)))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R4 violation: trap jump ", tgt.to_string(), " before declared r12/r13 save"))
        } else if al_truthy(&(xav_amir_llbl_reg_p(fpm, xav_amir_tramp_target_reg(tgt)))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": forbidden indirect transfer through ", tgt, " to local code label in ", xav_reg_name(xav_amir_tramp_target_reg(tgt))))
        } else if (!(xav_amir_call_prov_err(op, tgt, st, fn_name, idx) == "")) {
            (None, st, xav_amir_call_prov_err(op, tgt, st, fn_name, idx))
        } else if (l2b.contains_key(xav_lbl_key(tgt)) || al_truthy(&(xav_trap_label_p(tgt)))) {
            (true, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
        } else if (!(rsp == 0)) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: tail jmp to ", tgt.to_string(), " with rsp=", rsp.to_string()))
        } else if (al_truthy(&(framed)) || al_truthy(&(rbp_saved))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: tail jmp to ", tgt.to_string(), " with unpopped frame"))
        } else if ((!((f4 & 448) == 0)) || al_truthy(&(xav_amir_nhr_dirty_p(fpm1)))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: tail jmp to ", tgt.to_string(), " with dirty callee-saved reg"))
        } else if pairp(al_map_get_or(fpm, 35, None)) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: tail jmp to ", tgt.to_string(), " with a catch record still installed"))
        } else {
            (true, xav_amir_mk_st(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
        }
    } else if (op == 60) {
        if al_truthy(&(is_jtbl_last)) {
            (true, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
        } else if (!((al_map_get_or(fpm, 36, 0) & xav_bit(nth(1, ins))) == 0)) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": forbidden indirect jmp-r to local code label"))
        } else if (!(xav_amir_call_prov_err(op, nth(1, ins), st, fn_name, idx) == "")) {
            (None, st, xav_amir_call_prov_err(op, nth(1, ins), st, fn_name, idx))
        } else if (!(rsp == 0)) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: indirect tail jmp-r with rsp=", rsp.to_string()))
        } else if (al_truthy(&(framed)) || al_truthy(&(rbp_saved))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: indirect tail jmp-r with unpopped frame"))
        } else if ((!((f4 & 448) == 0)) || al_truthy(&(xav_amir_nhr_dirty_p(fpm1)))) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: indirect tail jmp-r with dirty callee-saved reg"))
        } else if pairp(al_map_get_or(fpm, 35, None)) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": R3 violation: indirect tail jmp-r with a catch record still installed"))
        } else {
            (true, xav_amir_mk_st(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
        }
    } else {
        if (!((wmask & 16) == 0)) {
            (None, st, concat(fn_name, "@", idx.to_string(), ": unauthorized write to rsp"))
        } else if al_truthy(&(mv_cmov_p)) {
            let d = nth(2, ins);
            let s = nth(3, ins);
            let nvk = xav_vk_set(vk, d, 1);
            let nnfx = xav_nfx_put(nfx, d, al_or(xav_nfx_p(nfx, d), || xav_nfx_p(nfx, s)));
            let cf0 = xav_fpm_del_mask(fpm1, xav_bit(d));
            let cf1 = (if fpm.contains_key(s) { map_put(cf0, d, sym("raw")) } else { cf0 });
            let cf2 = if fpm.contains_key(al_wrap((s + 16))) {
                map_put(cf1, al_wrap((d + 16)), sym("raw"))
            } else {
                cf1
            };
            (true, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), am1, b1, nvk, rslots, soffs1, aux1, nnfx, cf2), None)
        } else {
            let (nvk0, nrslots, nnfx0) = xav_amir_update_vkind(
    ins,
    prev_ins,
    prev_vk,
    prev_aux,
    prev_nfx,
    rsp,
    framed,
    has_pushi,
    nhi,
    amask,
    aux,
    vk,
    rslots,
    nfx,
    code_lbls,
    fpm
);
            let raw_ld = xav_amir_raw_load_p(ins, rsp, framed, xav_flag_p(f4, 1024), rslots, aux1, fpm);
            let nvk = (if al_truthy(&(raw_ld)) { xav_vk_set(nvk0, xav_amir_load_dst(ins), 2) } else { nvk0 });
            let nnfx = (if al_truthy(&(raw_ld)) { xav_nfx_clr(nnfx0, xav_amir_load_dst(ins)) } else { nnfx0 });
            (true, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), am1, b1, nvk, nrslots, soffs1, aux1, nnfx, fpm1), None)
        }
    }
}

/// Mark every GPR whose bit is set in `mask` tagged (`1`): on a fixnum-guard edge those registers are proven to hold a
/// value with its low 3 bits clear, i.e. a valid fixnum, whatever raw producer (imul by an odd constant, add of a raw
/// operand) last wrote them, so R1 may root them and arithmetic on two of them stays tagged.
pub fn xav_vk_fx_mask_loop(vk: i64, mask: i64, r: i64) -> i64 {
    if (r >= 16) {
        vk
    } else {
        xav_vk_fx_mask_loop((if ((mask & xav_bit(r)) == 0) { vk } else { xav_vk_set(vk, r, 1) }), mask, al_wrap((r + 1)))
    }
}

/// Drop from a fixnum-guard mask the registers R2-03 keeps raw even when their low bits are clear: rsp, rbp, r12, r13,
/// frame-derived copies (`fpm`, field 10), allocation-pointer copies (`amask`, field 3), untagged heap-object
/// pointers (`aux >> 32`, field 8) and local code labels or exact label addresses (fpm keys 36, 37: a 16-byte aligned
/// label passes the guard yet is never a value) of state `st`.
pub fn xav_fx_vk_mask(mask: i64, st: Vec<Val>) -> i64 {
    let fpm = nth(10, st);
    let deny = (12336 | ((nth(3, st) & 65535) | (((nth(8, st) >> 32) & 65535) | (al_map_get_or(fpm, 36, 0) | al_map_get_or(fpm, 37, 0)))));
    xav_fx_vk_mask_loop((mask & (deny ^ 65535)), fpm, 0)
}

/// Clear the bits of `mask` whose register has a frame-pointer provenance entry in `fpm`.
pub fn xav_fx_vk_mask_loop(mask: i64, fpm: XaiFpMap, r: i64) -> i64 {
    if ((r >= 16) || (fpm.len() == 0)) {
        mask
    } else if ((!((mask & xav_bit(r)) == 0)) && fpm.contains_key(r)) {
        xav_fx_vk_mask_loop((mask ^ xav_bit(r)), fpm, al_wrap((r + 1)))
    } else {
        xav_fx_vk_mask_loop(mask, fpm, al_wrap((r + 1)))
    }
}

/// Set the value-kind of every GPR whose bit is set in `mask` to raw (`2`) after a call or exception clobber.
pub fn xav_vk_clobber_mask_loop(vk: i64, mask: i64, r: i64) -> i64 {
    if (r >= 16) {
        vk
    } else {
        let vk1 = (if (!((mask & xav_bit(r)) == 0)) { xav_vk_set(vk, r, 2) } else { vk });
        xav_vk_clobber_mask_loop(vk1, mask, al_wrap((r + 1)))
    }
}

/// Return true when `ins` is a multi-value nil-clamping `cmovle` right after `cmp r11, k`
/// with proven `gs:[224] == rsp`, `r11 == gs:[216]`, and a tagged fallback operand `src`.
pub fn xav_amir_mv_cmov_ok_p(prev_ins: Val, ins: Vec<Val>, mv_cnt_ok: bool, vk: i64) -> bool {
    if al_truthy(&(mv_cnt_ok)) {
        if (!prev_ins.is_none()) {
            if (head(prev_ins) == 10) {
                if (nth(1, prev_ins) == 11) {
                    if (head(ins) == 76) {
                        if (nth(1, ins) == "le") {
                            if (xav_vk_get(vk, nth(3, ins)) == 1) {
                                {
                                    let k = nth(2, prev_ins);
                                    let d = nth(2, ins);
                                    (((k == 1) && (d == 2)) || (((k == 2) && (d == 1)) || ((k == 3) && (d == 8))))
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

/// Return true when basic block `[s, e)` ends with `(70 r 224) (22 r 4) (5|6 "ne" lbl)` (`lbl != fall-blk`),
/// proving `gs:[224] == rsp` (multi-value return active for this frame) on the fallthrough edge.
pub fn xav_amir_fallthrough_mv_marker_p(imap: XaiInstVec, s: i64, e: i64, l2b: XaiStrIntMap, fall_blk: i64) -> bool {
    if (al_wrap((e - s)) >= 3) {
        {
            let i2 = al_at(imap, al_wrap((e - 3)));
            let i1 = al_at(imap, al_wrap((e - 2)));
            let i0 = al_at(imap, al_wrap((e - 1)));
            if (head(i2) == 70) {
                if (nth(2, i2) == 224) {
                    if (head(i1) == 22) {
                        if (nth(1, i1) == nth(1, i2)) {
                            if (nth(2, i1) == 4) {
                                if ((head(i0) == 5) || (head(i0) == 6)) {
                                    if (nth(1, i0) == "ne") {
                                        {
                                            let tgt = nth(2, i0);
                                            al_or(
                                                xav_trap_label_p(tgt),
                                                || {
                                                    let tk = xav_lbl_key(tgt);
                                                    (l2b.contains_key(tk) && (!(l2b.get(tk) == fall_blk)))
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
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Return true when basic block `[s, e)` ends with `(70 9 208) (10 9 0) (5 "e" "rt_unwind_return")`,
/// proving `r9` holds a valid non-null catch-frame pointer on the fallthrough edge.
pub fn xav_amir_fallthrough_catch_ptr_p(imap: XaiInstVec, s: i64, e: i64) -> bool {
    (
        (al_wrap((e - s)) >= 3) &&
        (
            (al_at(imap, al_wrap((e - 3))) == vec![70, 9, 208]) &&
            (
                (al_at(imap, al_wrap((e - 2))) == vec![10, 9, 0]) &&
                (al_at(imap, al_wrap((e - 1))) == vec![5, "e", "rt_unwind_return"])
            )
        )
    )
}

/// Return true when `imap[idx..end-1]` matches the exact 20-instruction multi-value `h.catch-ret` arena-unwind block
/// that saves MV regs, aligns `rsp`, calls no-GC `rt_arena_unwind_to`, and restores `rsp` and the saved MV regs.
pub fn xav_amir_catch_arena_unwind_p(imap: XaiInstVec, idx: i64, end: i64) -> bool {
    (
        (al_wrap((idx + 20)) == end) &&
        (
            (al_at(imap, idx) == vec![18, 7]) &&
            (
                (al_at(imap, al_wrap((idx + 1))) == vec![18, 2]) &&
                (
                    (al_at(imap, al_wrap((idx + 2))) == vec![18, 1]) &&
                    (
                        (al_at(imap, al_wrap((idx + 3))) == vec![18, 8]) &&
                        (
                            (al_at(imap, al_wrap((idx + 4))) == vec![18, 9]) &&
                            (
                                (al_at(imap, al_wrap((idx + 5))) == vec![1, 10, 4]) &&
                                (
                                    (al_at(imap, al_wrap((idx + 6))) == vec![31, 4, -16]) &&
                                    (
                                        (al_at(imap, al_wrap((idx + 7))) == vec![18, 10]) &&
                                        (
                                            (al_at(imap, al_wrap((idx + 8))) == vec![12, 4, 8]) &&
                                            (
                                                (al_at(imap, al_wrap((idx + 9))) == vec![2, 7, 9, 8]) &&
                                                (
                                                    (al_at(imap, al_wrap((idx + 10))) == vec![1, 6, 9]) &&
                                                    (
                                                        (al_at(imap, al_wrap((idx + 11))) == vec![9, "rt_arena_unwind_to"]) &&
                                                        (
                                                            (al_at(imap, al_wrap((idx + 12))) == vec![11, 4, 8]) &&
                                                            (
                                                                (al_at(imap, al_wrap((idx + 13))) == vec![19, 10]) &&
                                                                (
                                                                    (al_at(imap, al_wrap((idx + 14))) == vec![1, 4, 10]) &&
                                                                    (
                                                                        (al_at(imap, al_wrap((idx + 15))) == vec![19, 9]) &&
                                                                        (
                                                                            (al_at(imap, al_wrap((idx + 16))) == vec![19, 8]) &&
                                                                            (
                                                                                (al_at(imap, al_wrap((idx + 17))) == vec![19, 1]) &&
                                                                                (
                                                                                    (al_at(imap, al_wrap((idx + 18))) == vec![19, 2]) &&
                                                                                    (al_at(imap, al_wrap((idx + 19))) == vec![19, 7])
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
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Return true when `imap[idx..end-1]` is the exact 11-instruction multi-value `h.catch-ret` unwind tail
/// publishing MV count/marker, popping the catch frame, restoring handler `rbp`/`rsp` from `[r9+8]`/`[r9+16]`, and jumping to `[r9+24]`.
pub fn xav_amir_catch_ret_tail_p(imap: XaiInstVec, idx: i64, end: i64) -> bool {
    if (al_wrap((idx + 11)) == end) {
        if al_truthy(&({
                let i0 = al_at(imap, idx);
                (
                    pairp(i0) &&
                    (
                        (xav_list_len(i0) == 3) &&
                        (
                            (head(i0) == 4) &&
                            (
                                (nth(1, i0) == 11) &&
                                (numberp(nth(2, i0)) && ((!(f64p(nth(2, i0)))) && ((nth(2, i0) >= 2) && (nth(2, i0) <= 8))))
                            )
                        )
                    )
                )
            })) {
            (
                (al_at(imap, al_wrap((idx + 1))) == vec![71, 216, 11]) &&
                (
                    (al_at(imap, al_wrap((idx + 2))) == vec![2, 10, 9, 16]) &&
                    (
                        (al_at(imap, al_wrap((idx + 3))) == vec![71, 224, 10]) &&
                        (
                            (al_at(imap, al_wrap((idx + 4))) == vec![2, 10, 9, 0]) &&
                            (
                                (al_at(imap, al_wrap((idx + 5))) == vec![71, 208, 10]) &&
                                (
                                    (al_at(imap, al_wrap((idx + 6))) == vec![2, 5, 9, 8]) &&
                                    (
                                        (al_at(imap, al_wrap((idx + 7))) == vec![2, 4, 9, 16]) &&
                                        (
                                            (al_at(imap, al_wrap((idx + 8))) == vec![2, 11, 9, 24]) &&
                                            (
                                                (al_at(imap, al_wrap((idx + 9))) == vec![1, 0, 7]) &&
                                                (al_at(imap, al_wrap((idx + 10))) == vec![60, 11])
                                            )
                                        )
                                    )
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
}

/// Raw-slot map without its 'fx proofs (they become clean, i.e. tagged), for the registration edge of a handler
/// (xav-amir-exec-blk): no fixnum proof from where its address was materialized may outlive a later store.
pub fn xav_rslots_drop_fx(rslots: XaiRslotsMap) -> XaiRslotsMap {
    if (rslots.len() == 0) {
        rslots
    } else {
        xav_rslots_drop_fx_loop(map_keys(rslots), rslots)
    }
}

/// Delete the 'fx entries among keys `ks` of `rslots`.
pub fn xav_rslots_drop_fx_loop(ks: XaiIntList, rslots: XaiRslotsMap) -> XaiRslotsMap {
    if ks.is_none() {
        rslots
    } else if al_eq(rslots.get(head(ks)), sym("fx")) {
        xav_rslots_drop_fx_loop(tail(ks), map_del(rslots, head(ks)))
    } else {
        xav_rslots_drop_fx_loop(tail(ks), rslots)
    }
}

/// Lea-rip entry `(r L rsp)` of register `r` in `lrip`: `r` still holds label L's raw address from an earlier same-block
/// `lea-rip` executed at entry_rsp-relative `rsp`, or nil.
pub fn xav_amir_lrip_ent(lrip: Vec<Val>, r: i64) -> Val {
    if lrip.is_none() {
        None
    } else if (head(head(lrip)) == r) {
        head(lrip)
    } else {
        xav_amir_lrip_ent(tail(lrip), r)
    }
}

/// Keep the lea-rip provenance entries whose register is outside the write mask `wm`.
pub fn xav_amir_lrip_kill(lrip: Vec<Val>, wm: i64, acc: Vec<Val>) -> Vec<Val> {
    if lrip.is_none() {
        reverse(acc)
    } else if ((wm & xav_bit(head(head(lrip)))) == 0) {
        xav_amir_lrip_kill(tail(lrip), wm, cons(head(lrip), acc))
    } else {
        xav_amir_lrip_kill(tail(lrip), wm, acc)
    }
}

/// Advance same-block lea-rip provenance across `ins`, executed at entry_rsp-relative `rsp`: drop every register `ins`
/// may write (fail-closed superset, all registers on calls and unknown ops), then record `(15 r L)` as `(r L rsp)`: `r`
/// holds label L's raw address (a named label or a numbered local code label), materialized where rsp was `rsp`.
pub fn xav_amir_lrip_step(ins: Vec<Val>, lrip: Vec<Val>, rsp: i64) -> Vec<Val> {
    let wm = xav_gpr_write_superset(ins);
    let kept = (if (lrip.is_none() || (wm == 0)) { lrip } else { xav_amir_lrip_kill(lrip, wm, None) });
    if ((head(ins) == 15) && numberp(nth(1, ins)) && (stringp(nth(2, ins)) || numberp(nth(2, ins)))) {
        cons(vec![nth(1, ins), nth(2, ins), rsp], kept)
    } else {
        kept
    }
}

/// Previous instruction handed to the static-object tagging rules and the catch-record handler check: when `ins` tags
/// (lea-rm 14 / add-ri 11) or stores (mov-mr 3) a register that still holds a lea-rip raw address from earlier in the
/// block (a scheduler or the Rule-5d move commute may slot independent instructions in between), the synthetic adjacent
/// `(15 r L rsp)`, whose 4th element is the rsp at that lea-rip (the rsp of the catch edge it emitted); otherwise the
/// real previous instruction.
pub fn xav_amir_lrip_prev(ins: Vec<Val>, prev_ins: Val, lrip: Vec<Val>) -> Val {
    if lrip.is_none() {
        prev_ins
    } else {
        let op = head(ins);
        let r = (if (op == 14) { nth(2, ins) } else { (if (op == 11) { nth(1, ins) } else { (if (op == 3) { nth(3, ins) } else { -1 }) }) });
        let ent = (if (r < 0) { None } else { xav_amir_lrip_ent(lrip, r) });
        if ent.is_none() {
            prev_ins
        } else {
            vec![15, r, nth(1, ent), nth(2, ent)]
        }
    }
}

/// Advance `idx` past any leading `(0 lbl)` label pseudo-instructions inside `[idx, end)`.
// local
fn xav_amir_skip_lbls(imap: XaiInstVec, idx: i64, end: i64) -> i64 {
    if ((idx < end) && (head(al_at(imap, idx)) == 0)) {
        xav_amir_skip_lbls(imap, al_wrap((idx + 1)), end)
    } else {
        idx
    }
}

/// Abstractly execute all MIR instructions in basic block `[idx, end)`, also emitting the catch edges of its throw points
/// into the handler of the innermost catch record this function installed (xav-amir-throw-edge).
/// `next-tail-k` is the MV count (`2..8`) of the block's sole fallthrough `xav-amir-catch-ret-tail-p` successor (or `0`
/// when the successor is not an immediate catch-ret unwind tail, rejecting non-tail `xav-amir-catch-arena-unwind-p`).
/// `lrip` tracks registers still holding a same-block lea-rip address (see xav-amir-lrip-step); it starts empty per block.
/// `jinfo` is `nil` or `(list load-idx tlbl span)` for verified jump-table blocks (enforcing `0 <= idx < span` pre-step).
pub fn xav_amir_exec_blk(idx: i64, end: i64, imap: XaiInstVec, st: Vec<Val>, fn_name: String, meta_ngc: Val, is_jtbl: bool, jinfo: Val, next_tail_k: i64, l2b: XaiStrIntMap, rt_tbls: Vec<Val>, code_lbls: XaiStrSet, catch_edges: XaiEdgeList, prev_ins: Val, prev_vk: i64, prev_aux: i64, prev_nfx: i64, lrip: Vec<Val>) -> Val {
    if (idx >= end) {
        (true, st, catch_edges, None)
    } else if (al_truthy(&(xav_amir_catch_arena_unwind_p(imap, idx, end))) &&
        al_truthy(&({
            let rsp = nth(0, st);
            let fl = nth(2, st);
            let soffs = nth(7, st);
            if al_truthy(&(xav_flag_p(fl, 2048))) {
                if al_truthy(&(xav_flag_p(fl, 1))) {
                    if al_truthy(&(xav_flag_p(fl, 2))) {
                        (
                            (!(al_truthy(&(xav_flag_p(fl, 512))))) &&
                            (
                                (rsp <= -16) &&
                                (
                                    ((rsp & 7) == 0) &&
                                    (!(al_truthy(&(xav_amir_soffs_overlap_p(map_keys(soffs), soffs, al_wrap((rsp - 32)), al_wrap((rsp + 8)))))))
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
        }))) {
        if (next_tail_k <= 0) {
            (None, st, catch_edges, concat(fn_name, "@", idx.to_string(), ": h.catch-ret arena-unwind block must fall through directly to a catch-ret unwind tail"))
        } else {
            let derr = xav_amir_deliver_err(st, next_tail_k);
            let fpm = nth(10, st);
            let f0 = xav_fpm_call_clobber(fpm, 2049, 0);
            let f1 = xav_fpm_del_mask(f0, 1088);
            let f2 = (if fpm.contains_key(9) { map_put(f1, 6, fpm.get(9)) } else { f1 });
            let f3 = (if fpm.contains_key(25) { map_put(f2, 22, fpm.get(25)) } else { f2 });
            let f4 = map_put(f3, 10, xav_fpm_add_off(nth(0, st), -40));
            let nst = xav_amir_mk_st(
                nth(0, st),
                nth(1, st),
                xav_flag_clr(nth(2, st), 29184),
                ((nth(3, st) & 53256) | 4096),
                (nth(4, st) & 53256),
                xav_vk_clobber_mask_loop(nth(5, st), 3137, 0),
                nth(6, st),
                nth(7, st),
                xav_amir_pack_aux(0, ((nth(8, st) >> 16) & 49160), 0),
                (nth(9, st) & 62398),
                xav_ubnd_del_mask_loop(xav_fpm_catch_changed(f4), 4039, 0)
            );
            if (derr == "") {
                (true, nst, catch_edges, None)
            } else {
                (None, st, catch_edges, concat(fn_name, "@", idx.to_string(), ": ", derr))
            }
        }
    } else if (al_truthy(&(xav_amir_catch_ret_tail_p(imap, idx, end))) &&
        al_truthy(&({
            let rsp = nth(0, st);
            let fl = nth(2, st);
            if al_truthy(&(xav_flag_p(fl, 2048))) {
                if al_truthy(&(xav_flag_p(fl, 1))) {
                    if al_truthy(&(xav_flag_p(fl, 2))) {
                        ((!(al_truthy(&(xav_flag_p(fl, 512))))) && ((rsp <= 0) && ((rsp & 7) == 0)))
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
        let derr = xav_amir_deliver_err(st, nth(2, al_at(imap, idx)));
        if (!(derr == "")) {
            (None, st, catch_edges, concat(fn_name, "@", idx.to_string(), ": ", derr))
        } else {
            let (tok, tedges, terr) = xav_amir_throw_edge(al_at(imap, idx), st, st, true, l2b, fn_name, idx, catch_edges);
            if tok.is_none() {
                (None, st, catch_edges, terr)
            } else {
                (true, st, tedges, None)
            }
        }
    } else {
        let ins = al_at(imap, idx);
        let is_last = (idx == al_wrap((end - 1)));
        let cur_vk = nth(5, st);
        let cur_aux = nth(8, st);
        let cur_nfx = nth(9, st);
        let jberr = if (pairp(jinfo) && (idx == nth(0, jinfo))) {
            xav_amir_jtbl_bounds_err(ins, st, nth(1, jinfo), nth(2, jinfo), fn_name, idx)
        } else {
            ""
        };
        if (!(jberr == "")) {
            (None, st, catch_edges, jberr)
        } else {
            let (ok, nst0, err) = xav_amir_step_inst(ins, xav_amir_lrip_prev(ins, prev_ins, lrip), prev_vk, prev_aux, prev_nfx, st, fn_name, idx, meta_ngc, (if al_truthy(&(is_last)) { is_jtbl } else { None }), l2b, rt_tbls, code_lbls);
            if ok.is_none() {
                (None, st, catch_edges, err)
            } else {
                let nst1 = xav_amir_llbl_raw_st(nst0);
                let nfpm_u = xav_ubnd_step_inst(ins, nth(10, nst1));
                let nst = xav_amir_mk_st(
                    nth(0, nst1),
                    nth(1, nst1),
                    nth(2, nst1),
                    nth(3, nst1),
                    nth(4, nst1),
                    nth(5, nst1),
                    nth(6, nst1),
                    nth(7, nst1),
                    nth(8, nst1),
                    nth(9, nst1),
                    nfpm_u
                );
                let (tok, ce1, terr) = xav_amir_throw_edge(ins, st, nst, None, l2b, fn_name, idx, catch_edges);
                if tok.is_none() {
                    (None, st, catch_edges, terr)
                } else {
                    let ce2 = if ((head(ins) == 15) &&
                            l2b.contains_key(xav_lbl_key(nth(2, ins))) &&
                            (l2b.get(xav_lbl_key(nth(2, ins))) > 0)) {
                        cons(
                            cons(
                                l2b.get(xav_lbl_key(nth(2, ins))),
                                xav_amir_handler_st(
                                    xav_amir_mk_st(
                                        nth(0, nst),
                                        nth(1, nst),
                                        nth(2, nst),
                                        nth(3, nst),
                                        nth(4, nst),
                                        nth(5, nst),
                                        xav_rslots_drop_fx(nth(6, nst)),
                                        nth(7, nst),
                                        nth(8, nst),
                                        nth(9, nst),
                                        nth(10, nst)
                                    ),
                                    nth(0, st),
                                    al_map_get_or(nth(10, st), 35, None)
                                )
                            ),
                            ce1
                        )
                    } else {
                        ce1
                    };
                    xav_amir_exec_blk(al_wrap((idx + 1)), end, imap, nst, fn_name, meta_ngc, is_jtbl, jinfo, next_tail_k, l2b, rt_tbls, code_lbls, ce2, ins, cur_vk, cur_aux, cur_nfx, xav_amir_lrip_step(ins, lrip, nth(0, st)))
                }
            }
        }
    }
}

/// Merge outgoing MIR abstract states into target blocks and push any block whose entry state widened onto the worklist.
pub fn xav_amir_prop_edges(edges: XaiEdgeList, in_states: XaiStateMap, wl: XaiIntList, fn_name: String) -> Val {
    if edges.is_none() {
        (true, in_states, wl, None)
    } else {
        let e = head(edges);
        let tgt = head(e);
        let st = tail(e);
        if (!in_states.contains_key(tgt)) {
            xav_amir_prop_edges(tail(edges), map_put(in_states, tgt, st), cons(tgt, wl), fn_name)
        } else {
            let (ok, mrg) = xav_amir_st_merge(in_states.get(tgt), st, fn_name, tgt);
            if ok.is_none() {
                (None, in_states, wl, mrg)
            } else if al_truthy(&(xav_amir_st_eq_p(in_states.get(tgt), mrg))) {
                xav_amir_prop_edges(tail(edges), in_states, wl, fn_name)
            } else {
                xav_amir_prop_edges(tail(edges), map_put(in_states, tgt, mrg), cons(tgt, wl), fn_name)
            }
        }
    }
}

/// Recognize AIR switch jump-table dispatch:
///   (15 base "xjtbl_<id>") (44 dst base idx) [<=3 non-dst-writing reloads] (60 dst)
/// The table may also sit behind an XAO object prefix (`std_xjtbl_1`, xav-amir-user-ns-p), which xav-amir-block-succs
/// then rejects as another unit's table.
/// Collects local "xjta_*" and "xjtd_*" blocks defined in THIS function (never cross-function!). The table load must
/// be the plain 4-operand form (a displacement would read past the table), and no instruction between it and the
/// `jmp dst` may write dst: xav-gpr-write-superset fails closed on calls, call-r and unknown ops (whose GPR write mask
/// is 0 in the rw tables), and a syscall or `rep movs` aborts the match outright, so the jump goes through the table
/// word the load produced.
pub fn xav_amir_jtbl_find_mov(imap: XaiInstVec, start_idx: i64, cur_idx: i64, dst_reg: i64, rem: i64) -> Val {
    if ((cur_idx < start_idx) || (rem < 0)) {
        None
    } else {
        let ins = al_at(imap, cur_idx);
        let op = head(ins);
        if ((op == 44) && (nth(1, ins) == dst_reg)) {
            if ((cur_idx > start_idx) && (xav_list_len(ins) == 4)) {
                let i2 = al_at(imap, al_wrap((cur_idx - 1)));
                if ((head(i2) == 15) &&
                    (nth(1, i2) == nth(2, ins)) &&
                    stringp(nth(2, i2)) &&
                    al_truthy(&(xav_amir_user_ns_p(nth(2, i2), "xjtbl_")))) {
                    nth(2, i2)
                } else {
                    None
                }
            } else {
                None
            }
        } else if ((op == 9) || (op == 59) || (op == 53) || (op == 54) || (op == 55)) {
            None
        } else if (!((xav_gpr_write_superset(ins) & xav_bit(dst_reg)) == 0)) {
            None
        } else {
            xav_amir_jtbl_find_mov(imap, start_idx, al_wrap((cur_idx - 1)), dst_reg, al_wrap((rem - 1)))
        }
    }
}

/// Collect block IDs for all jump-table arm (`xjta_*`) and default (`xjtd_*`) labels in a function as conservative indirect-jump successors.
pub fn xav_amir_collect_xjta_loop(llist: Vec<Val>, l2b: XaiStrIntMap, acc: XaiIntList) -> XaiIntList {
    if llist.is_none() {
        acc
    } else {
        let lbl = head(llist);
        if (stringp(lbl) &&
            (al_truthy(&(xav_str_starts_with_p(lbl, "xjta_"))) ||
                al_truthy(&(xav_str_starts_with_p(lbl, "xjtd_"))))) {
            xav_amir_collect_xjta_loop(tail(llist), l2b, cons(l2b.get(xav_lbl_key(lbl)), acc))
        } else {
            xav_amir_collect_xjta_loop(tail(llist), l2b, acc)
        }
    }
}

/// Resolve one jump table's emitted .data target label strings into deduplicated local block IDs, failing closed
/// if any target is not a defined local label in `l2b`, and recording all claimed target label keys.
pub fn xav_amir_resolve_jtbl_tgts(tgts: Val, tlbl: String, l2b: XaiStrIntMap, fn_name: String, bseen: XaiIntSet, bids: XaiIntList, claimed: XaiStrSet) -> Val {
    if tgts.is_none() {
        (true, None, reverse(bids), claimed)
    } else {
        let tgt = head(tgts);
        let k = xav_lbl_key(tgt);
        if (!l2b.contains_key(k)) {
            (None, concat(fn_name, ": jump table ", tlbl, " references unknown local label ", tgt), None, claimed)
        } else {
            let bid = l2b.get(k);
            let claimed1 = map_put(claimed, k, true);
            if bseen.contains_key(bid) {
                xav_amir_resolve_jtbl_tgts(tail(tgts), tlbl, l2b, fn_name, bseen, bids, claimed1)
            } else {
                xav_amir_resolve_jtbl_tgts(tail(tgts), tlbl, l2b, fn_name, map_put(bseen, bid, true), cons(bid, bids), claimed1)
            }
        }
    }
}

/// Build the verified `xjtbl_* -> target-block-ids` map and the set of all claimed target labels from a function's
/// 6th-element jump-table metadata, rejecting duplicate table entries or unknown targets.
pub fn xav_amir_build_jtbl_map(jtbls: Val, l2b: XaiStrIntMap, fn_name: String, jmap: XaiJtblMap, claimed: XaiStrSet) -> Val {
    if jtbls.is_none() {
        (true, None, jmap, claimed)
    } else {
        let jt = head(jtbls);
        let tlbl = head(jt);
        if jmap.contains_key(tlbl) {
            (None, concat(fn_name, ": duplicate jump-table metadata for ", tlbl), jmap, claimed)
        } else {
            let (ok, err, bids, claimed1) = xav_amir_resolve_jtbl_tgts(tail(jt), tlbl, l2b, fn_name, HashMap::new(), None, claimed);
            if ok.is_none() {
                (None, err, jmap, claimed1)
            } else {
                xav_amir_build_jtbl_map(tail(jtbls), l2b, fn_name, map_put(jmap, tlbl, bids), claimed1)
            }
        }
    }
}

/// Fail closed if any `xjta_*` or `xjtd_*` label defined in the function is omitted from jump-table metadata.
pub fn xav_amir_check_unclaimed_jtbl_lbls(llist: Vec<Val>, claimed: XaiStrSet, fn_name: String) -> Val {
    if llist.is_none() {
        None
    } else {
        let lbl = head(llist);
        if (stringp(lbl) &&
            (al_truthy(&(xav_str_starts_with_p(lbl, "xjta_"))) ||
                al_truthy(&(xav_str_starts_with_p(lbl, "xjtd_")))) &&
            (!claimed.contains_key(xav_lbl_key(lbl)))) {
            concat(fn_name, ": jump-table target label ", lbl, " is unaccounted for in jump-table metadata")
        } else {
            xav_amir_check_unclaimed_jtbl_lbls(tail(llist), claimed, fn_name)
        }
    }
}

/// Fail closed if any table in jump-table metadata was never reached by a verified `op 60` dispatch in the CFG.
pub fn xav_amir_check_unreached_jtbls(keys: XaiStrList, seen_jtbls: XaiStrSet, fn_name: String) -> Val {
    if keys.is_none() {
        None
    } else if (!seen_jtbls.contains_key(head(keys))) {
        concat(fn_name, ": jump table ", head(keys), " in metadata is never reached by any verified dispatch")
    } else {
        xav_amir_check_unreached_jtbls(tail(keys), seen_jtbls, fn_name)
    }
}

/// Compute CFG successors for a MIR basic block, resolving validated `xjtbl_*` jump-table indirect jumps (`op 60`) from
/// verified per-table `.data` metadata when present (failing closed on missing tables) or conservatively to all
/// `xjta_*`/`xjtd_*` arms when metadata is absent (5-element dumps). Returns (values succs is-jtbl err disp-tlbl).
pub fn xav_amir_block_succs(b: i64, nb: i64, bmap: XaiIntListMap, imap: XaiInstVec, llist: Vec<Val>, l2b: XaiStrIntMap, fn_name: String, has_jtbl_meta: bool, jtbl_map: XaiJtblMap) -> Val {
    let br = bmap.get(b);
    let s = nth(0, br);
    let e = nth(1, br);
    let last_idx = al_wrap((e - 1));
    let ins = al_at(imap, last_idx);
    let op = head(ins);
    if (op == 60) {
        let tlbl = xav_amir_jtbl_find_mov(imap, s, al_wrap((last_idx - 1)), nth(1, ins), 3);
        if ((!tlbl.is_none()) && (!(al_truthy(&(xav_str_starts_with_p(tlbl, "xjtbl_")))))) {
            (None, None, concat(fn_name, "@", last_idx.to_string(), ": jump-table dispatch through another unit's table ", tlbl), None)
        } else if (!tlbl.is_none()) {
            if al_truthy(&(has_jtbl_meta)) {
                if (!jtbl_map.contains_key(tlbl)) {
                    (None, None, concat(fn_name, "@", last_idx.to_string(), ": jump-table dispatch ", tlbl, " missing from jump-table metadata"), None)
                } else {
                    let js = jtbl_map.get(tlbl);
                    if js.is_none() {
                        (None, None, concat(fn_name, "@", last_idx.to_string(), ": empty jump-table target list for ", tlbl), None)
                    } else {
                        (js, true, None, tlbl)
                    }
                }
            } else {
                (None, None, concat(fn_name, "@", last_idx.to_string(), ": jump-table dispatch ", tlbl, " missing jump-table metadata"), None)
            }
        } else {
            (None, None, None, None)
        }
    } else {
        let (succs, is_jtbl, fall_err) = xav_block_succs(b, nb, bmap, imap, llist, l2b, fn_name);
        (succs, is_jtbl, fall_err, None)
    }
}

/// Pair MIR CFG successors with outgoing state, refining `aux` fixnum provenance, `nfx`, value kinds and the re-tested frame
/// slot `fx-slot` along the fixnum-guard edge (`fx-blk`) and zero-equality edge (`z-blk`), and setting `r9-catch-ptr` (2048)
/// / `mv-marker-ok` (4096) along `fall-blk`.
pub fn xav_amir_make_edges_fx(succs: XaiIntList, st: Vec<Val>, fall_blk: i64, fx_blk: i64, fx_mask: i64, fx_slot: Val, z_blk: i64, z_mask: i64, catch_fall_p: bool, mv_fall_p: bool, acc: XaiEdgeList) -> XaiEdgeList {
    if succs.is_none() {
        acc
    } else {
        let sb = head(succs);
        let do_fx1 = ((!(fx_mask == 0)) && (sb == fx_blk));
        let do_z = ((!al_truthy(&(do_fx1))) && ((!(z_mask == 0)) && (sb == z_blk)));
        let do_fx = (if al_truthy(&(do_fx1)) { do_fx1 } else { do_z });
        let em = (if al_truthy(&(do_fx1)) { fx_mask } else { (if al_truthy(&(do_z)) { z_mask } else { 0 }) });
        let do_cp = (if al_truthy(&(catch_fall_p)) { (sb == fall_blk) } else { None });
        let do_mv = (if al_truthy(&(mv_fall_p)) { (sb == fall_blk) } else { None });
        let est = if (al_truthy(&(do_fx)) || al_truthy(&(do_cp)) || al_truthy(&(do_mv))) {
            {
                let fl0 = nth(2, st);
                let fl1 = (if al_truthy(&(do_cp)) { xav_flag_set(fl0, 2048) } else { fl0 });
                let nfl = (if al_truthy(&(do_mv)) { xav_flag_set(fl1, 4096) } else { fl1 });
                let aux = nth(8, st);
                let fvm = (if al_truthy(&(do_fx)) { xav_fx_vk_mask(em, st) } else { 0 });
                let nfxm = ((fvm ^ 65535) & 65535);
                let naux = if al_truthy(&(do_fx)) {
                    xav_amir_pack_aux((aux & 65535), (((aux >> 16) & 65535) | fvm), (((aux >> 32) & 65535) & nfxm))
                } else {
                    aux
                };
                let nnfx = (if al_truthy(&(do_fx)) { (nth(9, st) & nfxm) } else { nth(9, st) });
                let nvk = (if al_truthy(&(do_fx)) { xav_vk_fx_mask_loop(nth(5, st), fvm, 0) } else { nth(5, st) });
                let rtag = if (al_truthy(&(do_fx1)) && (!(fvm == 0)) && (!fx_slot.is_none())) {
                    (nth(6, st)).get(fx_slot)
                } else {
                    true
                };
                let nrs = if (al_truthy(&(do_fx1)) &&
                        (!(fvm == 0)) &&
                        (!fx_slot.is_none()) &&
                        al_truthy(&(xav_flag_p(fl0, 1))) &&
                        (rtag.is_none() || al_eq(rtag, sym("nfx")) || al_eq(rtag, sym("fx")))) {
                    map_put(nth(6, st), fx_slot, sym("fx"))
                } else {
                    nth(6, st)
                };
                xav_amir_mk_st(
                    nth(0, st),
                    nth(1, st),
                    nfl,
                    nth(3, st),
                    nth(4, st),
                    nvk,
                    nrs,
                    nth(7, st),
                    naux,
                    nnfx,
                    nth(10, st)
                )
            }
        } else {
            st
        };
        xav_amir_make_edges_fx(tail(succs), st, fall_blk, fx_blk, fx_mask, fx_slot, z_blk, z_mask, catch_fall_p, mv_fall_p, cons(cons(sb, est), acc))
    }
}

/// Target block of the zero edge of a catch-chain emptiness test ending block `[s, e)` (`cmp r, 0` or `test r, r`,
/// then `je`/`jne` between two local blocks) when `r` holds exactly gs:[208] ('ctop) in `st`, else -1. Never accepts
/// non-zero fixnum constants like `cmp r, 64` that `xav-zero-guard-edge` generalizes for fixnum-constant guards.
pub fn xav_amir_cempty_blk(imap: XaiInstVec, s: i64, e: i64, l2b: XaiStrIntMap, fall_blk: i64, st: Vec<Val>) -> i64 {
    let i0 = al_wrap((e - 1));
    if (i0 < al_wrap((s + 1))) {
        -1
    } else {
        let ins0 = al_at(imap, i0);
        let ins1 = al_at(imap, al_wrap((i0 - 1)));
        let op0 = head(ins0);
        let op1 = head(ins1);
        let r = (if ((op1 == 28) && numberp(nth(1, ins1)) && (nth(1, ins1) == nth(2, ins1))) { nth(1, ins1) } else { (if ((op1 == 10) && numberp(nth(1, ins1)) && (nth(2, ins1) == 0)) { nth(1, ins1) } else { -1 }) });
        if ((r < 0) ||
            (r >= 16) ||
            (!((op0 == 5) || (op0 == 6))) ||
            (!(al_eq(xav_fpm_tc_kind(nth(10, st), r), sym("ctop"))))) {
            -1
        } else {
            let cc = nth(1, ins0);
            let tgt = nth(2, ins0);
            let tk = xav_lbl_key(tgt);
            if (cc == "ne") {
                if (al_truthy(&(xav_trap_label_p(tgt))) || (l2b.contains_key(tk) && (!(l2b.get(tk) == fall_blk)))) {
                    fall_blk
                } else {
                    -1
                }
            } else if ((cc == "e") && l2b.contains_key(tk) && (!(l2b.get(tk) == fall_blk))) {
                l2b.get(tk)
            } else {
                -1
            }
        }
    }
}

/// Target block of the non-zero edge of the catch-chain emptiness test that xav-amir-cempty-blk recognizes (the fall
/// edge of `je`, the local target of `jne`), where gs:[208] is a record and `ctop + 32` the free slot, else -1.
pub fn xav_amir_cnonempty_blk(imap: XaiInstVec, s: i64, e: i64, l2b: XaiStrIntMap, fall_blk: i64, st: Vec<Val>) -> i64 {
    if (xav_amir_cempty_blk(imap, s, e, l2b, fall_blk, st) < 0) {
        -1
    } else {
        let i0 = al_at(imap, al_wrap((e - 1)));
        let tk = xav_lbl_key(nth(2, i0));
        if (nth(1, i0) == "e") {
            fall_blk
        } else if l2b.contains_key(tk) {
            l2b.get(tk)
        } else {
            -1
        }
    }
}

/// Target block of the in-bounds edge of the h.catch.enter depth check ending block `[s, e)` (`cmp slot, lim` with
/// `slot` exactly the free 'cslot and `lim` exactly `tcb + 63392`, the end of the primary catch-record stack, in `st`,
/// then `jae`, whose fall edge is in bounds, or `jb`, whose taken edge is, between two distinct blocks), else -1.
/// Records are 32-byte aligned from gs:[0] + 8704, so `slot < tcb + 63392` keeps all 32 bytes of the free record
/// inside the stack.
pub fn xav_amir_cbound_blk(imap: XaiInstVec, s: i64, e: i64, l2b: XaiStrIntMap, fall_blk: i64, st: Vec<Val>) -> i64 {
    if (al_wrap((e - s)) < 2) {
        -1
    } else {
        let i1 = al_at(imap, al_wrap((e - 2)));
        let i0 = al_at(imap, al_wrap((e - 1)));
        let fpm = nth(10, st);
        if (!((head(i1) == 22) &&
            ((head(i0) == 5) || (head(i0) == 6)) &&
            al_eq(xav_fpm_tc_kind(fpm, nth(1, i1)), sym("cslot")) &&
            (xav_fpm_tc_prov(fpm, nth(2, i1)) == cons(sym("tcb"), 63392)))) {
            -1
        } else {
            let cc = nth(1, i0);
            let tk = xav_lbl_key(nth(2, i0));
            let tb = (if l2b.contains_key(tk) { l2b.get(tk) } else { -1 });
            if (tb == fall_blk) {
                -1
            } else if (cc == "ae") {
                fall_blk
            } else if ((cc == "b") && (tb >= 0)) {
                tb
            } else {
                -1
            }
        }
    }
}

/// `fpm` with each catch-chain fact `(key . value)` of `facts` set (see xav-fpm-drop-catch-facts).
pub fn xav_fpm_put_facts(fpm: XaiFpMap, facts: Vec<Val>) -> XaiFpMap {
    if facts.is_none() {
        fpm
    } else {
        xav_fpm_put_facts(map_put(fpm, head(head(facts)), tail(head(facts))), tail(facts))
    }
}

/// Mark the edges of `edges` that enter block `cb` with the catch-chain facts `facts`: on the zero edge of a gs:[208]
/// test (xav-amir-cempty-blk) the proven-empty chain (key 32 'cempty), whose free slot gs:[0] + 8704 is inside the
/// catch-record stack (key 34 'cbound), on its non-zero edge (xav-amir-cnonempty-blk) the non-empty chain (key 32
/// 'cnonempty), and on the in-bounds edge of the depth check (xav-amir-cbound-blk) 'cbound alone; the edge order is
/// kept.
pub fn xav_amir_mark_facts(edges: XaiEdgeList, cb: i64, facts: Vec<Val>, acc: XaiEdgeList) -> XaiEdgeList {
    if edges.is_none() {
        reverse(acc)
    } else {
        let ed = head(edges);
        let st = tail(ed);
        let ned = if (head(ed) == cb) {
            cons(
                head(ed),
                xav_amir_mk_st(
                    nth(0, st),
                    nth(1, st),
                    nth(2, st),
                    nth(3, st),
                    nth(4, st),
                    nth(5, st),
                    nth(6, st),
                    nth(7, st),
                    nth(8, st),
                    nth(9, st),
                    xav_fpm_put_facts(nth(10, st), facts)
                )
            )
        } else {
            ed
        };
        xav_amir_mark_facts(tail(edges), cb, facts, cons(ned, acc))
    }
}

/// Worklist fixed-point verifier for one lowered x86-64 AIR MIR function, checking CFG safety, R1-R4 GC/ABI invariants, fixnum edges, jump-table bounds, catch-ret unwinds, and catch edges.
pub fn xav_amir_wl_loop(wl: XaiIntList, nb: i64, bmap: XaiIntListMap, imap: XaiInstVec, llist: Vec<Val>, l2b: XaiStrIntMap, in_states: XaiStateMap, fn_name: String, meta_ngc: Val, rt_tbls: Vec<Val>, code_lbls: XaiStrSet, has_jtbl_meta: bool, jtbl_map: XaiJtblMap, jspan_map: XaiStrIntMap, seen_jtbls: XaiStrSet, steps: i64, eq_m: HashMap<Val, Val>) -> Val {
    if wl.is_none() {
        if al_truthy(&(has_jtbl_meta)) {
            let uerr = xav_amir_check_unreached_jtbls(map_keys(jtbl_map), seen_jtbls, fn_name);
            if uerr.is_none() {
                (true, "OK")
            } else {
                (None, uerr)
            }
        } else {
            (true, "OK")
        }
    } else if (steps <= 0) {
        (None, concat(fn_name, ": AIR MIR CFG verifier exceeded iteration bound"))
    } else {
        let b = head(wl);
        let rem = tail(wl);
        let br = bmap.get(b);
        let s = nth(0, br);
        let e = nth(1, br);
        let (succs, is_jtbl, fall_err, disp_tlbl) = xav_amir_block_succs(b, nb, bmap, imap, llist, l2b, fn_name, has_jtbl_meta, jtbl_map);
        if (!fall_err.is_none()) {
            (None, fall_err)
        } else {
            let seen2 = (if disp_tlbl.is_none() { seen_jtbls } else { map_put(seen_jtbls, disp_tlbl, true) });
            let nb1 = al_wrap((b + 1));
            let jinfo = if al_truthy(&(is_jtbl)) {
                if (disp_tlbl.is_none() || (!jspan_map.contains_key(disp_tlbl))) {
                    sym("jtbl-err")
                } else {
                    {
                        let (jlidx, jtl) = xav_amir_jtbl_load_site(imap, s, al_wrap((e - 2)), nth(1, al_at(imap, al_wrap((e - 1)))), 3);
                        if ((jlidx >= 0) && (jtl == disp_tlbl)) {
                            vec![jlidx, jtl, jspan_map.get(disp_tlbl)]
                        } else {
                            sym("jtbl-err")
                        }
                    }
                }
            } else {
                None
            };
            let next_tail_k = if ((nb1 < nb) && (succs == vec![nb1])) {
                {
                    let nbr = bmap.get(nb1);
                    let ns = xav_amir_skip_lbls(imap, nth(0, nbr), nth(1, nbr));
                    if al_truthy(&(xav_amir_catch_ret_tail_p(imap, ns, nth(1, nbr)))) {
                        nth(2, al_at(imap, ns))
                    } else {
                        0
                    }
                }
            } else {
                0
            };
            if al_eq(jinfo, sym("jtbl-err")) {
                (None, concat(fn_name, ": jump-table dispatch ", disp_tlbl.to_string(), " failed bounds-site match"))
            } else {
                let (ok_b, out_st, cedges, err_b) = xav_amir_exec_blk(s, e, imap, in_states.get(b), fn_name, meta_ngc, is_jtbl, jinfo, next_tail_k, l2b, rt_tbls, code_lbls, None, None, 0, 0, 0, None);
                if ok_b.is_none() {
                    (None, err_b)
                } else {
                    let (fx_blk, fx_mask, z_blk, z_mask) = {
    let pre = eq_m.get(b);
    let (gb, gm) = xav_fx_guard_edge(imap, s, e, l2b, al_wrap((b + 1)), (if pairp(pre) { head(pre) } else { None }));
    if (gb >= 0) {
        (gb, gm, -1, 0)
    } else {
        let (ib, im) = xav_impl_guard_edge(imap, s, e, l2b, al_wrap((b + 1)), (if pairp(pre) { tail(pre) } else { None }));
        let (zb, zm) = xav_zero_guard_edge(imap, s, e, l2b, al_wrap((b + 1)), (if pairp(pre) { head(pre) } else { None }));
        if (ib >= 0) {
            (ib, im, zb, zm)
        } else {
            (zb, zm, -1, 0)
        }
    }
};
                    let (ub_blk, ub_reg, ub_lim) = xav_ubnd_branch_edge(imap, s, e, l2b, al_wrap((b + 1)));
                    let catch_fall_p = xav_amir_fallthrough_catch_ptr_p(imap, s, e);
                    let mv_fall_p = xav_amir_fallthrough_mv_marker_p(imap, s, e, l2b, al_wrap((b + 1)));
                    let fx_slot = (if (fx_blk < 0) { None } else { xav_fx_guard_slot(imap, s, e) });
                    let ce_blk = xav_amir_cempty_blk(imap, s, e, l2b, al_wrap((b + 1)), out_st);
                    let cn_blk = xav_amir_cnonempty_blk(imap, s, e, l2b, al_wrap((b + 1)), out_st);
                    let cb_blk = xav_amir_cbound_blk(imap, s, e, l2b, al_wrap((b + 1)), out_st);
                    let fx_edges = xav_amir_make_edges_fx(succs, out_st, al_wrap((b + 1)), fx_blk, fx_mask, fx_slot, z_blk, z_mask, catch_fall_p, mv_fall_p, None);
                    let ub_edges = if (ub_blk < 0) {
                        fx_edges
                    } else {
                        xav_ubnd_mark_edges(fx_edges, ub_blk, ub_reg, ub_lim, None)
                    };
                    let ce_edges0 = if (ce_blk < 0) {
                        ub_edges
                    } else {
                        xav_amir_mark_facts(ub_edges, ce_blk, vec![cons(32, sym("cempty")), cons(34, sym("cbound"))], None)
                    };
                    let ce_edges = if (cn_blk < 0) {
                        ce_edges0
                    } else {
                        xav_amir_mark_facts(ce_edges0, cn_blk, vec![cons(32, sym("cnonempty"))], None)
                    };
                    let all_edges = xav_append_fast(
                        if (cb_blk < 0) {
                            ce_edges
                        } else {
                            xav_amir_mark_facts(ce_edges, cb_blk, vec![cons(34, sym("cbound"))], None)
                        },
                        cedges
                    );
                    let (ok_p, is2, wl2, err_p) = xav_amir_prop_edges(all_edges, in_states, rem, fn_name);
                    if ok_p.is_none() {
                        (None, err_p)
                    } else {
                        xav_amir_wl_loop(wl2, nb, bmap, imap, llist, l2b, is2, fn_name, meta_ngc, rt_tbls, code_lbls, has_jtbl_meta, jtbl_map, jspan_map, seen2, al_wrap((steps - 1)), eq_m)
                    }
                }
            }
        }
    }
}

/// Check entry stack guard covering `min-frame` bytes: fast 3-instruction `gs:[504]` guard for frames <= 4096 B,
/// or the 7-instruction frame-sized guard (or 4-instruction huge-frame trap) with verified size and skip target.
pub fn xav_amir_has_guard_p(insts: Vec<Val>, min_frame: Val) -> bool {
    if insts.is_none() {
        None
    } else if (pairp(tail(insts)) &&
        pairp(tail(tail(insts))) &&
        (head(insts) == vec![70, 11, 504]) &&
        (((min_frame <= 4096) &&
                (nth(1, insts) == vec![22, 4, 11]) &&
                (nth(2, insts) == vec![5, "be", "rt_sb_stack_err"])) ||
            ((nth(1, insts) == vec![28, 11, 11]) &&
                pairp(nth(2, insts)) &&
                (head(nth(2, insts)) == 5) &&
                (nth(1, nth(2, insts)) == "e") &&
                pairp(tail(tail(tail(insts)))) &&
                al_truthy(&({
                    let lok = nth(2, nth(2, insts));
                    let r3 = tail(tail(tail(insts)));
                    if ((head(r3) == vec![7, "rt_sb_stack_err"]) && pairp(tail(r3)) && (nth(1, r3) == vec![0, lok])) {
                        true
                    } else {
                        if pairp(tail(r3)) {
                            if pairp(tail(tail(r3))) {
                                if pairp(tail(tail(tail(r3)))) {
                                    if pairp(tail(tail(tail(tail(r3))))) {
                                        if pairp(head(r3)) {
                                            if (head(head(r3)) == 11) {
                                                if (nth(1, head(r3)) == 11) {
                                                    if al_truthy(&({
                                                            let imm = nth(2, head(r3));
                                                            (numberp(imm) && ((!f64p(imm)) && ((imm > 4096) && (imm >= min_frame))))
                                                        })) {
                                                        (
                                                            (nth(1, r3) == vec![5, "b", "rt_sb_stack_err"]) &&
                                                            (
                                                                (nth(2, r3) == vec![22, 4, 11]) &&
                                                                ((nth(3, r3) == vec![5, "be", "rt_sb_stack_err"]) && (nth(4, r3) == vec![0, lok]))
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
                    }
                }))))) {
        true
    } else {
        xav_amir_has_guard_p(tail(insts), min_frame)
    }
}

/// Verify one AIR-lowered x86-64 MIR function entry: (fn-lbl meta-ngc tot-bytes noguard-p insts [jtbls])
pub fn xav_amir_verify_fn(fent: Val, fn_entries: XaiStrSet, rt_tbls: Vec<Val>, code_lbls: XaiStrSet) -> Val {
    let flen = (if pairp(fent) { xav_list_len(fent) } else { -1 });
    if (!((flen == 5) || (flen == 6))) {
        (None, "malformed AIR MIR function entry", 0)
    } else {
        let fn_name = (nth(0, fent)).to_string();
        let meta_ngc = nth(1, fent);
        let tot_bytes = nth(2, fent);
        let noguard_p = nth(3, fent);
        let insts = nth(4, fent);
        let has_jtbl_meta = (flen == 6);
        let req_frame = if (numberp(tot_bytes) && (!f64p(tot_bytes)) && (tot_bytes > 0)) {
            (tot_bytes + 16)
        } else {
            0
        };
        if (insts.is_none() ||
            (xav_list_len(insts) < 1) ||
            (!pairp(head(insts))) ||
            (!(head(head(insts)) == 0)) ||
            (!pairp(tail(head(insts)))) ||
            (!(xav_lbl_key(nth(1, head(insts))) == xav_lbl_key(fn_name)))) {
            (None, concat(fn_name, ": AIR MIR function must start with (0 fn-lbl)"), 0)
        } else if (noguard_p.is_none() && (!(al_truthy(&(xav_amir_has_guard_p(insts, req_frame)))))) {
            (None, concat(fn_name, ": missing entry stack guard (gs:[504])"), 0)
        } else {
            let local_lbls = xav_collect_labels_loop(insts, HashMap::new());
            let strict_p = xav_rt_strict_unpriv_p(rt_tbls);
            let berr = xav_amir_check_bounds_loop(insts, 0, fn_name, local_lbls, fn_entries, code_lbls, strict_p);
            if (!berr.is_none()) {
                (None, berr, 0)
            } else {
                let idx_res = xav_index_fn(insts);
                let n = nth(0, idx_res);
                let imap = nth(1, idx_res);
                let l2i = nth(2, idx_res);
                let llist = nth(3, idx_res);
                let bstarts = nth(4, idx_res);
                let blk_res = xav_build_blocks_loop(0, n, bstarts, 0, 0, HashMap::new(), HashMap::new());
                let nb = nth(0, blk_res);
                let bmap = nth(1, blk_res);
                let i2b = nth(2, blk_res);
                let l2b = xav_map_lbls_to_blks(map_keys(l2i), l2i, i2b, HashMap::new());
                let in0 = map_put(HashMap::new(), 0, xav_amir_entry_st());
                if al_truthy(&(has_jtbl_meta)) {
                    let (jok, jerr, jtbl_map, claimed) = xav_amir_build_jtbl_map(nth(5, fent), l2b, fn_name, HashMap::new(), HashMap::new());
                    if jok.is_none() {
                        (None, jerr, n)
                    } else {
                        let cerr = xav_amir_check_unclaimed_jtbl_lbls(llist, claimed, fn_name);
                        let jspan_map = xav_amir_build_jspan_map(nth(5, fent), HashMap::new());
                        if (!cerr.is_none()) {
                            (None, cerr, n)
                        } else {
                            let (ok, msg) = xav_amir_wl_loop(vec![0], nb, bmap, imap, llist, l2b, in0, fn_name, meta_ngc, rt_tbls, code_lbls, true, jtbl_map, jspan_map, HashMap::new(), 40000, xav_amir_copy_eq(n, nb, bmap, imap, llist, l2b, fn_name, true, jtbl_map));
                            if al_truthy(&(ok)) {
                                (true, "OK", n)
                            } else {
                                (None, msg, n)
                            }
                        }
                    }
                } else {
                    let (ok, msg) = xav_amir_wl_loop(vec![0], nb, bmap, imap, llist, l2b, in0, fn_name, meta_ngc, rt_tbls, code_lbls, None, HashMap::new(), HashMap::new(), HashMap::new(), 40000, xav_amir_copy_eq(n, nb, bmap, imap, llist, l2b, fn_name, None, HashMap::new()));
                    if al_truthy(&(ok)) {
                        (true, "OK", n)
                    } else {
                        (None, msg, n)
                    }
                }
            }
        }
    }
}

/// Record the jump-table metadata names of `jtbls` (function `fname`) in `owners`: (values owners err), err the first
/// table name already defined by any function.
pub fn xav_amir_dup_jtbl_names(jtbls: Val, fname: String, owners: XaiStrStrMap) -> Val {
    if (!pairp(jtbls)) {
        (owners, None)
    } else if (!(pairp(head(jtbls)) && stringp(head(head(jtbls))))) {
        xav_amir_dup_jtbl_names(tail(jtbls), fname, owners)
    } else {
        let k = head(head(jtbls));
        if owners.contains_key(k) {
            (owners, concat(fname, ": jump table ", k, " already defined by ", owners.get(k)))
        } else {
            xav_amir_dup_jtbl_names(tail(jtbls), fname, map_put(owners, k, concat("table of ", fname)))
        }
    }
}

/// Record every label `(0 lbl)` of instruction stream `insts` (function `fname`) in `owners`: (values owners err), err
/// the first label whose key some function already defines (in its stream or as a metadata jump table).
pub fn xav_amir_dup_lbl_insts(insts: Val, fname: String, owners: XaiStrStrMap) -> Val {
    if (!pairp(insts)) {
        (owners, None)
    } else {
        let ins = head(insts);
        if (pairp(ins) &&
            (head(ins) == 0) &&
            pairp(tail(ins)) &&
            (stringp(nth(1, ins)) || numberp(nth(1, ins)))) {
            let k = xav_lbl_key(nth(1, ins));
            if owners.contains_key(k) {
                (owners, concat(fname, ": duplicate label definition ", (nth(1, ins)).to_string(), " (already defined by ", owners.get(k), ")"))
            } else {
                xav_amir_dup_lbl_insts(tail(insts), fname, map_put(owners, k, fname))
            }
        } else {
            xav_amir_dup_lbl_insts(tail(insts), fname, owners)
        }
    }
}

/// Fold xav-amir-dup-jtbl-names over every function entry `(fn-lbl meta-ngc bytes noguard insts [jtbls])`.
pub fn xav_amir_dup_jtbl_fns(fents: Vec<Val>, owners: XaiStrStrMap) -> Val {
    if (!pairp(fents)) {
        (owners, None)
    } else {
        let fe = head(fents);
        if (pairp(fe) && (xav_list_len(fe) == 6)) {
            let (o1, err) = xav_amir_dup_jtbl_names(nth(5, fe), (nth(0, fe)).to_string(), owners);
            if err.is_none() {
                xav_amir_dup_jtbl_fns(tail(fents), o1)
            } else {
                (o1, err)
            }
        } else {
            xav_amir_dup_jtbl_fns(tail(fents), owners)
        }
    }
}

/// Fold xav-amir-dup-lbl-insts over every function entry.
pub fn xav_amir_dup_lbl_fns(fents: Vec<Val>, owners: XaiStrStrMap) -> Val {
    if (!pairp(fents)) {
        (owners, None)
    } else {
        let fe = head(fents);
        if (pairp(fe) && ((xav_list_len(fe) == 5) || (xav_list_len(fe) == 6))) {
            let (o1, err) = xav_amir_dup_lbl_insts(nth(4, fe), (nth(0, fe)).to_string(), owners);
            if err.is_none() {
                xav_amir_dup_lbl_fns(tail(fents), o1)
            } else {
                (o1, err)
            }
        } else {
            xav_amir_dup_lbl_fns(tail(fents), owners)
        }
    }
}

/// Every label of a dump must name exactly one place: the direct ELF assembler keeps one label table for the whole
/// program and lets a later definition silently overwrite an earlier one (xa-lbl-put), so a label defined twice (in one
/// function, in two, as another function's entry, or as a code label named like a metadata jump table) would send
/// direct calls, jumps and table words to code this verifier only checked elsewhere or never. nil, or the diagnostic
/// for the first such label.
pub fn xav_amir_dup_lbl_err(fents: Vec<Val>) -> Option<String> {
    let (o1, err1) = xav_amir_dup_jtbl_fns(fents, HashMap::new());
    if (!err1.is_none()) {
        err1
    } else {
        let (_o2, err2) = xav_amir_dup_lbl_fns(fents, o1);
        err2
    }
}

/// Build the set of all defined function entry labels in a MIR dump so direct call/tailcall targets can be validated.
pub fn xav_amir_collect_entries(fents: Vec<Val>, m: XaiStrSet) -> XaiStrSet {
    if fents.is_none() {
        m
    } else {
        let fe = head(fents);
        let nm = (if pairp(fe) { (nth(0, fe)).to_string() } else { None });
        xav_amir_collect_entries(tail(fents), (if nm.is_none() { m } else { map_put(m, xav_lbl_key(nm), true) }))
    }
}

/// Verify every lowered x86-64 MIR function in a module dump, accumulating total function and instruction counts.
pub fn xav_amir_verify_fns_loop(fents: Vec<Val>, fn_entries: XaiStrSet, rt_tbls: Vec<Val>, code_lbls: XaiStrSet, nf: i64, ni: i64) -> Val {
    if fents.is_none() {
        (true, "OK", nf, ni)
    } else {
        let (ok, msg, cnt) = xav_amir_verify_fn(head(fents), fn_entries, rt_tbls, code_lbls);
        if ok.is_none() {
            (None, msg, nf, ni)
        } else {
            xav_amir_verify_fns_loop(tail(fents), fn_entries, rt_tbls, code_lbls, al_wrap((nf + 1)), al_wrap((ni + cnt)))
        }
    }
}

/// Analysis 0 (shape): every IR instruction must be a proper list headed by a fixnum opcode in 0..MAX-OP (179 for
/// AIR MIR). Checked before the label/CFG pre-passes read any operand, so a malformed dump (empty instruction,
/// non-numeric or BigInt opcode, vector, dotted stream) is rejected with a diagnostic instead of crashing.
pub fn xav_ir_shape_err(insts: Val, idx: i64, what: String, max_op: i64) -> Val {
    if insts.is_none() {
        None
    } else if (!pairp(insts)) {
        concat(what, ": instruction stream is not a proper list")
    } else if al_truthy(&({
        let ins = head(insts);
        (!(pairp(ins) &&
            (xav_list_len(ins) > 0) &&
            numberp(head(ins)) &&
            (head(ins) >= 0) &&
            (head(ins) <= max_op)))
    })) {
        concat(what, "@", idx.to_string(), ": malformed IR instruction (expected a proper list headed by an opcode 0..", max_op.to_string(), "): ", head(insts).to_string())
    } else {
        xav_ir_shape_err(tail(insts), al_wrap((idx + 1)), what, max_op)
    }
}

/// True when `xs` is a proper list of label strings.
pub fn xav_amir_jtbl_strs_ok_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else if (!stringp(head(xs))) {
        None
    } else {
        xav_amir_jtbl_strs_ok_p(tail(xs))
    }
}

/// Structural check of the optional 6th element `(jtbls)` on an AIR MIR function entry: nil or a proper list of
/// `(jtbl-lbl tgt1 ...)` entries where `jtbl-lbl` starts with `xjtbl_` and every target is a string.
pub fn xav_amir_jtbls_shape_err(jtbls: Val, fn_name: String) -> Val {
    if jtbls.is_none() {
        None
    } else if (!pairp(jtbls)) {
        concat(fn_name, ": malformed AIR MIR jump-table metadata (expected proper list)")
    } else {
        let jt = head(jtbls);
        if (pairp(jt) &&
            (xav_list_len(jt) >= 2) &&
            stringp(head(jt)) &&
            al_truthy(&(xav_str_starts_with_p(head(jt), "xjtbl_"))) &&
            al_truthy(&(xav_amir_jtbl_strs_ok_p(tail(jt))))) {
            xav_amir_jtbls_shape_err(tail(jtbls), fn_name)
        } else {
            concat(fn_name, ": malformed AIR MIR jump-table entry: ", jt.to_string())
        }
    }
}

/// AIR MIR analogue of xav-ir-shape-err over every 5- or 6-element function entry `(fn-lbl meta-ngc bytes noguard insts [jtbls])`:
/// nil, or a diagnostic for a meta-ngc outside 0..2147483647, malformed jump-table metadata, or the first malformed
/// instruction (opcodes in 0..183), so a BigInt/string field can never reach the fixnum-only pre-passes or step pass.
pub fn xav_amir_shape_err(fents: Val) -> Val {
    if (!pairp(fents)) {
        None
    } else {
        let fe = head(fents);
        let flen = (if pairp(fe) { xav_list_len(fe) } else { -1 });
        let ok_ent = ((flen == 5) || (flen == 6));
        let ngc = (if al_truthy(&(ok_ent)) { nth(1, fe) } else { 0 });
        let e = (if (!al_truthy(&(ok_ent))) { None } else { (if (!(numberp(ngc) && (ngc >= 0) && (ngc <= 2147483647))) { concat((nth(0, fe)).to_string(), ": malformed AIR MIR function entry (meta-ngc must be an integer 0..2147483647): ", ngc.to_string()) } else { {
            let ie = xav_ir_shape_err(nth(4, fe), 0, (nth(0, fe)).to_string(), 183);
            if (!ie.is_none()) {
                ie
            } else if (flen == 6) {
                xav_amir_jtbls_shape_err(nth(5, fe), (nth(0, fe)).to_string())
            } else {
                None
            }
        } }) });
        if e.is_none() {
            xav_amir_shape_err(tail(fents))
        } else {
            e
        }
    }
}

/// Structural pre-check of an (xa-air-mir-dump mode air-h air-l mir-fns) form before any pass reads it: nil, or the
/// diagnostic for a wrong element count or a malformed MIR function entry / instruction stream (xav-amir-shape-err).
pub fn xav_amir_dump_shape_err(form: Val) -> Val {
    if (!(xav_list_len(form) == 5)) {
        "malformed xa-air-mir-dump (expected 5 elements)"
    } else if ((nth(2, form)).is_none() && (nth(3, form)).is_none() && (nth(4, form)).is_none()) {
        "empty xa-air-mir-dump (no AIR or MIR input)"
    } else {
        let e = xav_amir_shape_err(nth(4, form));
        if e.is_none() {
            None
        } else {
            concat("[", (nth(1, form)).to_string(), " MIR] ", e)
        }
    }
}

/// Verify either an (air-module ...) OR a full (xa-air-mir-dump ...) using pre-built runtime tables.
pub fn xav_verify_air_form_rt(form: Val, rt_tbls: Vec<Val>) -> Val {
    if (!pairp(form)) {
        (None, "AIR dump root must be a list", 0, 0, 0)
    } else if (xav_air_id(head(form)) == "air-module") {
        let (ok, msg, nf) = xav_air_verify_mod(form);
        (ok, msg, nf, 0, 0)
    } else if (xav_air_id(head(form)) == "xa-air-mir-dump") {
        let serr = xav_amir_dump_shape_err(form);
        if (!serr.is_none()) {
            (None, serr, 0, 0, 0)
        } else {
            let mode = nth(1, form);
            let hmod = nth(2, form);
            let lmod = nth(3, form);
            let mir_fns = nth(4, form);
            let (ok_h, msg_h, nf_h) = if hmod.is_none() {
    (true, "OK", 0)
} else {
    xav_air_verify_mod_opts(hmod, mir_fns.is_none())
};
            if ok_h.is_none() {
                (None, concat("[", mode.to_string(), " AIR-H] ", msg_h), 0, 0, 0)
            } else {
                let (ok_l, msg_l, nf_l) = if lmod.is_none() {
    (true, "OK", 0)
} else {
    xav_air_verify_mod_opts(lmod, mir_fns.is_none())
};
                if ok_l.is_none() {
                    (None, concat("[", mode.to_string(), " AIR-L] ", msg_l), nf_h, 0, 0)
                } else if ((!mir_fns.is_none()) && (xav_list_len(mir_fns) < 0)) {
                    (None, concat("[", mode.to_string(), " MIR] malformed mir-fns list (dotted tail)"), al_wrap((nf_h + nf_l)), 0, 0)
                } else {
                    let fn_entries = xav_amir_collect_entries(mir_fns, HashMap::new());
                    let code_lbls = xav_amir_collect_code_lbls(mir_fns, HashMap::new());
                    let dup_err = xav_amir_dup_lbl_err(mir_fns);
                    let mir_nhr = if (mir_fns.is_none() || (!dup_err.is_none())) {
                        HashMap::new()
                    } else {
                        xav_amir_compute_nhr_set(mir_fns, nth(0, rt_tbls))
                    };
                    let rt_tbls_nhr = vec![
                        nth(0, rt_tbls),
                        nth(1, rt_tbls),
                        nth(2, rt_tbls),
                        nth(3, rt_tbls),
                        nth(4, rt_tbls),
                        mir_nhr,
                        xav_rt_strict_unpriv_p(rt_tbls)
                    ];
                    let (ok_m, msg_m, m_fns, m_insts) = (if mir_fns.is_none() { (true, "OK", 0, 0) } else { (if (!dup_err.is_none()) { (None, dup_err, 0, 0) } else { xav_amir_verify_fns_loop(mir_fns, fn_entries, rt_tbls_nhr, code_lbls, 0, 0) }) });
                    if ok_m.is_none() {
                        (None, concat("[", mode.to_string(), " MIR] ", msg_m), al_wrap((nf_h + nf_l)), m_fns, m_insts)
                    } else {
                        (true, "OK", al_wrap((nf_h + nf_l)), m_fns, m_insts)
                    }
                }
            }
        }
    } else {
        (None, concat("unknown AIR dump head: ", head(form).to_string()), 0, 0, 0)
    }
}

/// Verify the parsed forms of one dump file: exactly one dump form, since a trailing form would never be verified.
pub fn xav_verify_air_forms_rt(forms: Vec<Val>, rt_tbls: Vec<Val>, what: String) -> (bool, String, i64, i64, i64) {
    if forms.is_none() {
        (None, concat("empty AIR file: ", what), 0, 0, 0)
    } else if (!tail(forms).is_none()) {
        (None, concat("unexpected top-level forms after the AIR dump in ", what), 0, 0, 0)
    } else {
        xav_verify_air_form_rt(head(forms), rt_tbls)
    }
}

/// Read, parse (builtin native reader under xa-try), and verify an `.airdump` S-expression file using pre-built
/// runtime tables (trailing forms are rejected rather than silently left unverified).
// !caps: (!fs-ro !try)
pub fn xav_verify_air_file_rt(air_path: String, rt_tbls: Vec<Val>) -> (bool, String, i64, i64, i64) {
    if (!al_truthy(&(xav_file_exists_p(air_path)))) {
        (None, concat("AIR file not found: ", air_path), 0, 0, 0)
    } else {
        let rf = xa_try(
            (|| -> String {
                read_file(air_path)
            })
        );
        if (!(vecp(rf) && al_eq(al_at(rf, 0), sym("ok")))) {
            (None, concat("AIR parse error in ", air_path, ": ", (al_at(rf, 1)).to_string()), 0, 0, 0)
        } else {
            let pr = xa_try(
                (|| {
                    parse_lisp(al_at(rf, 1))
                })
            );
            if (!(vecp(pr) && al_eq(al_at(pr, 0), sym("ok")))) {
                (None, concat("AIR parse error in ", air_path, ": ", (al_at(pr, 1)).to_string()), 0, 0, 0)
            } else {
                xav_verify_air_forms_rt(al_at(pr, 1), rt_tbls, air_path)
            }
        }
    }
}

/// Read, parse, and verify an `.airdump` S-expression file containing AIR-H, AIR-L, and lowered x86-64 MIR.
// !caps: (!fs-ro !try)
pub fn xav_verify_air_file(air_path: String) -> (bool, String, i64, i64, i64) {
    xav_verify_air_file_rt(air_path, xav_make_rt_tables())
}

/// Dump `-O2` AIR-H/AIR-L/MIR (running GC slot counts, xa-be-x64-gcd) for one source and verify it with pre-built
/// runtime tables, like xav-verify-lisp-air-rt.
// !caps: (!fs-ro !exec !try)
pub fn xav_verify_lisp_air_o2_rt(comp: String, lisp_path: String, td: String, tag: String, rt_tbls: Vec<Val>) -> Val {
    let ap = xav_path_join(td, concat(tag, ".airdump"));
    let (ok_d, msg_d) = xav_run_cmd(
    vec![comp, "--call", "xa-dump-air-mir-o2-to", "--aln-file-arg", lisp_path, "--arg", ap],
    concat("dump-air-o2 ", tag)
);
    if ok_d.is_none() {
        (None, msg_d, 0, 0, 0)
    } else {
        xav_verify_air_file_rt(ap, rt_tbls)
    }
}

/// Dump and verify a `.aln` source file under AIR or M4b using pre-built runtime tables.
// !caps: (!fs-ro !exec !try)
pub fn xav_verify_lisp_air_rt(comp: String, lisp_path: String, td: String, tag: String, m4b_p: bool, rt_tbls: Vec<Val>) -> Val {
    let ap = xav_path_join(td, concat(tag, ".airdump"));
    let fn_name = (if al_truthy(&(m4b_p)) { "xa-dump-air-m4b-mir-to" } else { "xa-dump-air-mir-to" });
    let (ok_d, msg_d) = xav_run_cmd(
    vec![comp, "--call", fn_name, "--aln-file-arg", lisp_path, "--arg", ap],
    concat("dump-air ", tag)
);
    if ok_d.is_none() {
        (None, msg_d, 0, 0, 0)
    } else {
        xav_verify_air_file_rt(ap, rt_tbls)
    }
}

