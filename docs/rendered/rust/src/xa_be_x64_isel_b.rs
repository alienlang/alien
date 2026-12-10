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
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Write tagged nil into RA-scheduled dead GC slots before arena exit so stale arena pointers are not evacuated.
pub fn xa_be_x64_emit_scrub_list(locs: Val, fr: Val, st: Val) -> Val {
    if locs.is_none() {
        st
    } else {
        let xloc = xa_be_x64_resolve_loc(head(locs), fr);
        xa_be_x64_emit_scrub_list(tail(locs), fr, xa_be_x64_store_const_xloc(xloc, vec![sym("imm-nil")], None, None, st))
    }
}

/// Look up the list of GC locations to scrub at a given arena-exit instruction position.
pub fn xa_be_x64_find_scrub_locs(ae_pos: Val, plan: Val) -> Val {
    if plan.is_none() {
        None
    } else if (nth(0, head(plan)) == ae_pos) {
        nth(1, head(plan))
    } else {
        xa_be_x64_find_scrub_locs(ae_pos, tail(plan))
    }
}

/// Copy evacuated multi-value results out of GC staging slots into h.arena.exit destinations.
pub fn xa_be_x64_move_stage_to_dsts(dsts: Val, idx: Val, argc: Val, fr: Val, loc_map: Val, vmap: Val, st: Val) -> Val {
    if dsts.is_none() {
        st
    } else {
        let d = head(dsts);
        let xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(d), loc_map, vmap, fr);
        let st1 = if (idx < argc) {
            xa_be_x64_mov_xloc(xloc, cons(sym("mem"), xa_be_x64_stage_slot_off(fr, idx)), fr, st)
        } else {
            xa_be_x64_store_const_xloc(xloc, vec![sym("imm-nil")], None, None, st)
        };
        xa_be_x64_move_stage_to_dsts(tail(dsts), al_wrap((idx + 1)), argc, fr, loc_map, vmap, st1)
    }
}

/// Lower h.arena.exit: scrub dead arena refs and call rt_arena_exit (single) or stage + rt_arena_exit_mv (multi).
pub fn xa_be_x64_emit_arena_exit(dsts: Val, args: Val, ipos: Val, ra_res: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let nd = xa_list_len(dsts);
    let slocs = xa_be_x64_find_scrub_locs(ipos, xa_air_ra_res_scrub_plan(ra_res));
    if (nd <= 1) {
        let st1 = if pairp(args) {
            xa_be_x64_load_op_gpr(head(args), 7, loc_map, vmap, fr, None, data_map, st)
        } else {
            xa_be_x64_emit(vec![4, 7, 7], st)
        };
        let st2 = xa_be_x64_emit_scrub_list(slocs, fr, st1);
        let st3 = {
            let __th_1 = st2;
            let __th_2 = xa_be_x64_emit(vec![4, 11, 0], __th_1);
            let __th_3 = xa_be_x64_emit(vec![71, 224, 11], __th_2);
            xa_be_x64_emit(vec![9, "rt_arena_exit"], __th_3)
        };
        if (nd == 1) {
            xa_be_x64_store_gpr(xa_be_x64_vreg_loc(xa_air_v_dst_name(head(dsts)), loc_map, vmap, fr), 0, st3)
        } else {
            st3
        }
    } else {
        let argc = xa_list_len(args);
        let __th_1 = st;
        let __th_2 = xa_be_x64_stage_args_loop(
            args,
            0,
            xa_be_x64_fr_stage_start(fr),
            loc_map,
            vmap,
            fr,
            data_map,
            __th_1
        );
        let __th_3 = xa_be_x64_emit_scrub_list(slocs, fr, __th_2);
        let __th_4 = xa_be_x64_emit(vec![9, "rt_arena_exit_mv"], __th_3);
        let __th_5 = xa_be_x64_move_stage_to_dsts(dsts, 0, argc, fr, loc_map, vmap, __th_4);
        xa_be_x64_scrub_stage_slots(argc, fr, __th_5)
    }
}

/// Lower h.catch.enter: push a 32-byte catch frame (prev, rbp, rsp, handler-rip) onto the
/// thread-context catch stack (gs:[208]) with overflow trap to rt_err_catch_depth.
pub fn xa_be_x64_emit_catch_enter(args: Val, blk_lbl_map: Val, bmap: Val, st: Val) -> Val {
    let bref = head(args);
    let hbid = bmap.get(xa_air_v_op_arg1(bref));
    let hlbl = xa_be_x64_block_label(blk_lbl_map, hbid);
    let lz_r = xa_be_x64_new_lbl(".Lctz_", st);
    let lzer = head(lz_r);
    let lp_r = xa_be_x64_new_lbl(".Lctp_", tail(lz_r));
    let lpush = head(lp_r);
    let le_r = xa_be_x64_new_lbl(".Lcte_", tail(lp_r));
    let lerr = head(le_r);
    let __th_1 = tail(le_r);
    let __th_2 = xa_be_x64_emit(vec![70, 1, 208], __th_1);
    let __th_3 = xa_be_x64_emit(vec![10, 1, 0], __th_2);
    let __th_4 = xa_be_x64_emit(vec![5, "e", lzer], __th_3);
    let __th_5 = xa_be_x64_emit(vec![14, 2, 1, 32], __th_4);
    let __th_6 = xa_be_x64_emit(vec![70, 0, 0], __th_5);
    let __th_7 = xa_be_x64_emit(vec![11, 0, 63392], __th_6);
    let __th_8 = xa_be_x64_emit(vec![22, 2, 0], __th_7);
    let __th_9 = xa_be_x64_emit(vec![5, "ae", lerr], __th_8);
    let __th_10 = xa_be_x64_emit_cold(vec![0, lerr], __th_9);
    let __th_11 = xa_be_x64_emit_cold(vec![9, "rt_err_catch_depth"], __th_10);
    let __th_12 = xa_be_x64_emit_cold(vec![75], __th_11);
    let __th_13 = xa_be_x64_emit(vec![7, lpush], __th_12);
    let __th_14 = xa_be_x64_emit(vec![0, lzer], __th_13);
    let __th_15 = xa_be_x64_emit(vec![70, 2, 0], __th_14);
    let __th_16 = xa_be_x64_emit(vec![11, 2, 8704], __th_15);
    let __th_17 = xa_be_x64_emit(vec![0, lpush], __th_16);
    let __th_18 = xa_be_x64_emit(vec![3, 2, 0, 1], __th_17);
    let __th_19 = xa_be_x64_emit(vec![3, 2, 8, 5], __th_18);
    let __th_20 = xa_be_x64_emit(vec![3, 2, 16, 4], __th_19);
    let __th_21 = xa_be_x64_emit(vec![15, 0, hlbl], __th_20);
    let __th_22 = xa_be_x64_emit(vec![3, 2, 24, 0], __th_21);
    xa_be_x64_emit(vec![71, 208, 2], __th_22)
}

/// Lower l.clz via `bsr` + `xor 63` with an explicit zero branch returning 64 (baseline x86-64, no LZCNT required).
pub fn xa_be_x64_emit_clz_clean(dst_xloc: Val, op_a: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dg = xa_be_x64_op_gpr_id(dst_xloc);
    let r_d = (if (dg >= 0) { dg } else { 11 });
    let ag = if al_eq(xa_air_v_op_tag(op_a), sym("var")) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr))
    } else {
        -1
    };
    let src_r = (if ((ag >= 0) && (!(ag == r_d))) { ag } else { 11 });
    let lzero_r = xa_be_x64_new_lbl(".Lclz0_", st);
    let lzero = head(lzero_r);
    let ldn_r = xa_be_x64_new_lbl(".Lclzd_", tail(lzero_r));
    let ldn = head(ldn_r);
    let st0 = if (src_r == ag) {
        tail(ldn_r)
    } else {
        xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, tail(ldn_r))
    };
    if ((!(r_d == 11)) && (!(src_r == 11))) {
        let __th_1 = st0;
        let __th_2 = xa_be_x64_emit(vec![4, 11, 127], __th_1);
        let __th_3 = xa_be_x64_emit(vec![139, r_d, src_r], __th_2);
        let __th_4 = xa_be_x64_emit(vec![76, "e", r_d, 11], __th_3);
        let __th_5 = xa_be_x64_emit(vec![33, r_d, 63], __th_4);
        xa_be_x64_store_gpr(dst_xloc, r_d, __th_5)
    } else if (!(r_d == 11)) {
        let __th_1 = st0;
        let __th_2 = xa_be_x64_emit(vec![4, r_d, 127], __th_1);
        let __th_3 = xa_be_x64_emit(vec![139, 11, 11], __th_2);
        let __th_4 = xa_be_x64_emit(vec![76, "ne", r_d, 11], __th_3);
        let __th_5 = xa_be_x64_emit(vec![33, r_d, 63], __th_4);
        xa_be_x64_store_gpr(dst_xloc, r_d, __th_5)
    } else {
        let __th_1 = st0;
        let __th_2 = xa_be_x64_emit(vec![28, src_r, src_r], __th_1);
        let __th_3 = xa_be_x64_emit(vec![5, "e", lzero], __th_2);
        let __th_4 = xa_be_x64_emit(vec![139, r_d, src_r], __th_3);
        let __th_5 = xa_be_x64_emit(vec![33, r_d, 63], __th_4);
        let __th_6 = xa_be_x64_emit(vec![7, ldn], __th_5);
        let __th_7 = xa_be_x64_emit(vec![0, lzero], __th_6);
        let __th_8 = xa_be_x64_emit(vec![4, r_d, 64], __th_7);
        let __th_9 = xa_be_x64_emit(vec![0, ldn], __th_8);
        xa_be_x64_store_gpr(dst_xloc, r_d, __th_9)
    }
}

/// Load an operand into an XMM register, pooling `imm-f` constants and narrowing to f32 via cvtsd2ss when ety is "f32".
pub fn xa_be_x64_load_op_xmm_typed(op: Val, ety: Val, xreg: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    xa_be_x64_load_op_xmm_pooled(op, ety, xreg, loc_map, vmap, fr, data_map, st)
}

/// Encode AVX2 `vpcmpgtb ymm_dst, ymm_src1, ymm_src2` (3-byte VEX `C4 b1 b2 64 ModRM`) padded with a 3-byte NOP
/// (`0F 1F 00`) as a positive 56-bit fixnum for opcode 46 (`quad-data`).
// local
fn xa_be_x64_vpcmpgtb_q64(dst: Val, src1: Val, src2: Val) -> Val {
    let rb = (if (dst >= 8) { 0 } else { 1 });
    let bb = (if (src2 >= 8) { 0 } else { 1 });
    let b1 = (al_wrap((rb << 7)) | (64 | (al_wrap((bb << 5)) | 1)));
    let b2 = (al_wrap((al_wrap((15 - src1)) << 3)) | 5);
    let modrm = (192 | (al_wrap(((dst & 7) << 3)) | (src2 & 7)));
    let lo = (196 | (al_wrap((b1 << 8)) | (al_wrap((b2 << 16)) | al_wrap((100 << 24)))));
    let hi = (modrm | 2035456);
    (lo | al_wrap((hi << 32)))
}

/// Encode AVX2 `vpcmpgtd ymm_dst, ymm_src1, ymm_src2` (3-byte VEX `C4 b1 b2 66 ModRM` + 3-byte NOP `0F 1F 00`).
// local
fn xa_be_x64_vpcmpgtd_q64(dst: Val, src1: Val, src2: Val) -> Val {
    let rb = (if (dst >= 8) { 0 } else { 1 });
    let bb = (if (src2 >= 8) { 0 } else { 1 });
    let b1 = (al_wrap((rb << 7)) | (64 | (al_wrap((bb << 5)) | 1)));
    let b2 = (al_wrap((al_wrap((15 - src1)) << 3)) | 5);
    let modrm = (192 | (al_wrap(((dst & 7) << 3)) | (src2 & 7)));
    let lo = (196 | (al_wrap((b1 << 8)) | (al_wrap((b2 << 16)) | al_wrap((102 << 24)))));
    let hi = (modrm | 2035456);
    (lo | al_wrap((hi << 32)))
}

/// Encode AVX `vmovmskps r32, ymm_src` (3-byte VEX `C4 b1 7C 50 ModRM` + 3-byte NOP `0F 1F 00`).
// local
fn xa_be_x64_vmovmskps_q64(dg: Val, sx: Val) -> Val {
    let rb = (if (dg >= 8) { 0 } else { 1 });
    let bb = (if (sx >= 8) { 0 } else { 1 });
    let b1 = (al_wrap((rb << 7)) | (64 | (al_wrap((bb << 5)) | 1)));
    let modrm = (192 | (al_wrap(((dg & 7) << 3)) | (sx & 7)));
    let lo = (196 | (al_wrap((b1 << 8)) | (al_wrap((124 << 16)) | al_wrap((80 << 24)))));
    let hi = (modrm | 2035456);
    (lo | al_wrap((hi << 32)))
}

/// Encode AVX `vmovmskpd r32, ymm_src` (3-byte VEX `C4 b1 7D 50 ModRM` + 3-byte NOP `0F 1F 00`).
// local
fn xa_be_x64_vmovmskpd_q64(dg: Val, sx: Val) -> Val {
    let rb = (if (dg >= 8) { 0 } else { 1 });
    let bb = (if (sx >= 8) { 0 } else { 1 });
    let b1 = (al_wrap((rb << 7)) | (64 | (al_wrap((bb << 5)) | 1)));
    let modrm = (192 | (al_wrap(((dg & 7) << 3)) | (sx & 7)));
    let lo = (196 | (al_wrap((b1 << 8)) | (al_wrap((125 << 16)) | al_wrap((80 << 24)))));
    let hi = (modrm | 2035456);
    (lo | al_wrap((hi << 32)))
}

/// Encode AVX `vcmppd ymm_dst, ymm_src1, ymm_src2, imm` prefixed with canonical 2-byte NOP `66 90`
/// with `imm` in `{0 (EQ_OQ), 1 (LT_OS)}` (< 8, so the 8-byte word fits strictly inside a positive 57-bit fixnum).
// local
fn xa_be_x64_vcmppd_q64(dst: Val, src1: Val, src2: Val, imm: Val) -> Val {
    let rb = (if (dst >= 8) { 0 } else { 1 });
    let bb = (if (src2 >= 8) { 0 } else { 1 });
    let b1 = (al_wrap((rb << 7)) | (64 | (al_wrap((bb << 5)) | 1)));
    let b2 = (al_wrap((al_wrap((15 - src1)) << 3)) | 5);
    let modrm = (192 | (al_wrap(((dst & 7) << 3)) | (src2 & 7)));
    let lo = (102 | (al_wrap((144 << 8)) | (al_wrap((196 << 16)) | al_wrap((b1 << 24)))));
    let hi = (b2 | (al_wrap((194 << 8)) | (al_wrap((modrm << 16)) | al_wrap((imm << 24)))));
    (lo | al_wrap((hi << 32)))
}

/// Float/SIMD binary op helper on XMM (dst = op-a op op-b; preserves operand order for NaN payload parity;
/// `f32-cvt-p` promotes f32->f64->op->f32; `simd16-p` uses 128b save/restore).
pub fn xa_be_x64_emit_xmm_binop_ex(xx_op: Val, dst_xloc: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val, ety: Val, f32_cvt_p: Val, simd16_p: Val) -> Val {
    let dx = xa_be_x64_op_xmm_id(dst_xloc);
    let b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"));
    let b_xloc = if al_truthy(&(b_var_p)) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)
    } else {
        None
    };
    let a_xloc = if al_eq(xa_air_v_op_tag(op_a), sym("var")) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)
    } else {
        None
    };
    let bx = (if al_truthy(&(b_var_p)) { xa_be_x64_op_xmm_id(b_xloc) } else { -1 });
    let ax = (if a_xloc.is_none() { -1 } else { xa_be_x64_op_xmm_id(a_xloc) });
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let ld_op = (if (al_truthy(&(simd16_p)) || al_truthy(&(xa_be_x64_fr_has_simd(fr)))) { 97 } else { 95 });
    let st_op = (if (al_truthy(&(simd16_p)) || al_truthy(&(xa_be_x64_fr_has_simd(fr)))) { 98 } else { 96 });
    let imm_b_f32 = ((ety == "f32") && (!al_truthy(&(b_var_p))));
    let r_d = if (dx >= 0) {
        dx
    } else {
        xa_be_x64_pick_xmm_temp((if (bx >= 0) { vec![bx] } else { None }))
    };
    let st0 = (if (dx < 0) { xa_be_x64_emit_xmm_tmp_save_op(fr, st_op, tmp0, r_d, st) } else { st });
    if (al_truthy(&(f32_cvt_p)) ||
        al_truthy(&(imm_b_f32)) ||
        ((bx >= 0) && (bx == r_d) && (!(a_xloc == b_xloc)))) {
        let t1 = xa_be_x64_pick_xmm_temp(vec![r_d, (if (ax >= 0) { ax } else { -1 }), (if (bx >= 0) { bx } else { -1 })]);
        let s1 = {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit_xmm_tmp_save_op(fr, st_op, tmp1, t1, __th_1);
            let __th_3 = xa_be_x64_load_op_xmm_typed(op_b, ety, t1, loc_map, vmap, fr, data_map, __th_2);
            xa_be_x64_load_op_xmm_typed(op_a, ety, r_d, loc_map, vmap, fr, data_map, __th_3)
        };
        let s2 = if al_truthy(&(f32_cvt_p)) {
            {
                let __th_1 = s1;
                let __th_2 = xa_be_x64_emit(vec![116, r_d, r_d], __th_1);
                let __th_3 = xa_be_x64_emit(vec![116, t1, t1], __th_2);
                let __th_4 = xa_be_x64_emit(vec![xx_op, r_d, t1], __th_3);
                xa_be_x64_emit(vec![117, r_d, r_d], __th_4)
            }
        } else {
            xa_be_x64_emit(vec![xx_op, r_d, t1], s1)
        };
        let s3 = {
            let __th_1 = s2;
            let __th_2 = xa_be_x64_emit_xmm_tmp_rest_op(fr, ld_op, t1, tmp1, __th_1);
            xa_be_x64_store_xmm(dst_xloc, r_d, fr, __th_2)
        };
        if (dx < 0) {
            xa_be_x64_emit_xmm_tmp_rest_op(fr, ld_op, r_d, tmp0, s3)
        } else {
            s3
        }
    } else {
        let st1 = xa_be_x64_load_op_xmm_typed(op_a, ety, r_d, loc_map, vmap, fr, data_map, st0);
        let st2 = if (bx >= 0) {
            xa_be_x64_emit(vec![xx_op, r_d, bx], st1)
        } else {
            {
                let t1 = xa_be_x64_pick_xmm_temp(vec![r_d]);
                let __th_1 = st1;
                let __th_2 = xa_be_x64_emit_xmm_tmp_save_op(fr, st_op, tmp1, t1, __th_1);
                let __th_3 = xa_be_x64_load_op_xmm_typed(op_b, ety, t1, loc_map, vmap, fr, data_map, __th_2);
                let __th_4 = xa_be_x64_emit(vec![xx_op, r_d, t1], __th_3);
                xa_be_x64_emit_xmm_tmp_rest_op(fr, ld_op, t1, tmp1, __th_4)
            }
        };
        let st3 = xa_be_x64_store_xmm(dst_xloc, r_d, fr, st2);
        if (dx < 0) {
            xa_be_x64_emit_xmm_tmp_rest_op(fr, ld_op, r_d, tmp0, st3)
        } else {
            st3
        }
    }
}

/// Emit `ucomisd` (promoting f32 operands via cvtss2sd and swapping operands for lt/le/ugt/uge)
/// without clobbering live XMM vregs, returning the normalized predicate.
pub fn xa_be_x64_emit_fcmp_flags(args: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_pred = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")));
    let pred0 = (if al_truthy(&(has_pred)) { string_downcase(xa_air_v_op_arg1(head(args))) } else { "eq" });
    let pred = (if (pred0 == "==") { "eq" } else { (if (pred0 == "!=") { "une" } else { (if (pred0 == "<") { "olt" } else { (if (pred0 == "<=") { "ole" } else { (if (pred0 == ">") { "ogt" } else { (if (pred0 == ">=") { "oge" } else { pred0 }) }) }) }) }) });
    let rem = (if al_truthy(&(has_pred)) { tail(args) } else { args });
    let op_a = nth(0, rem);
    let op_b = nth(1, rem);
    let f32_p = al_or(
        xa_air_v_type_is_p(xa_air_v_op_type(op_a, valtbl), "f32"),
        || xa_air_v_type_is_p(xa_air_v_op_type(op_b, valtbl), "f32")
    );
    let swap_p = (
        (pred == "olt") ||
        (
            (pred == "lt") ||
            ((pred == "ole") || ((pred == "le") || ((pred == "ugt") || (pred == "uge"))))
        )
    );
    let lhs = (if al_truthy(&(swap_p)) { op_b } else { op_a });
    let rhs = (if al_truthy(&(swap_p)) { op_a } else { op_b });
    let lx = if al_eq(xa_air_v_op_tag(lhs), sym("var")) {
        xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(lhs), loc_map, vmap, fr))
    } else {
        -1
    };
    let rx = if al_eq(xa_air_v_op_tag(rhs), sym("var")) {
        xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(rhs), loc_map, vmap, fr))
    } else {
        -1
    };
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let need_tl = (if al_truthy(&(f32_p)) { f32_p } else { (lx < 0) });
    let need_tr = (if al_truthy(&(f32_p)) { f32_p } else { (rx < 0) });
    let tl = if (!al_truthy(&(need_tl))) {
        lx
    } else {
        xa_be_x64_pick_xmm_temp((if (rx >= 0) { vec![rx] } else { None }))
    };
    let tr = if (!al_truthy(&(need_tr))) {
        rx
    } else {
        xa_be_x64_pick_xmm_temp(vec![tl, (if (lx >= 0) { lx } else { -1 })])
    };
    let s0 = if al_truthy(&(need_tl)) {
        {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tl, __th_1);
            xa_be_x64_load_op_xmm_typed(lhs, (if al_truthy(&(f32_p)) { "f32" } else { "f64" }), tl, loc_map, vmap, fr, data_map, __th_2)
        }
    } else {
        st
    };
    let s0b = (if al_truthy(&(f32_p)) { xa_be_x64_emit(vec![116, tl, tl], s0) } else { s0 });
    let s1 = if al_truthy(&(need_tr)) {
        {
            let __th_1 = s0b;
            let __th_2 = xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp1, tr, __th_1);
            xa_be_x64_load_op_xmm_typed(rhs, (if al_truthy(&(f32_p)) { "f32" } else { "f64" }), tr, loc_map, vmap, fr, data_map, __th_2)
        }
    } else {
        s0b
    };
    let s1b = (if al_truthy(&(f32_p)) { xa_be_x64_emit(vec![116, tr, tr], s1) } else { s1 });
    let s2 = xa_be_x64_emit(vec![91, tl, tr], s1b);
    let s3 = (if al_truthy(&(need_tr)) { xa_be_x64_emit_xmm_tmp_rest(fr, tr, 5, tmp1, s2) } else { s2 });
    let s4 = (if al_truthy(&(need_tl)) { xa_be_x64_emit_xmm_tmp_rest(fr, tl, 5, tmp0, s3) } else { s3 });
    cons(pred, s4)
}

/// Materialize an IEEE-754 floating-point comparison (ordered/unordered NaN semantics) to 0/1 in a GPR.
pub fn xa_be_x64_emit_fcmp(dst_xloc: Val, args: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let res = xa_be_x64_emit_fcmp_flags(args, valtbl, loc_map, vmap, fr, data_map, st);
    let pred = head(res);
    let s4 = tail(res);
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let dg = xa_be_x64_op_gpr_id(dst_xloc);
    let t0 = (if (dg < 0) { xa_be_x64_pick_gpr_temp(None) } else { -1 });
    let rd2 = (if (dg >= 0) { dg } else { t0 });
    let s5 = (if (dg < 0) { xa_be_x64_emit(vec![3, 5, tmp0, rd2], s4) } else { s4 });
    let s6 = (if ((pred == "oeq") || (pred == "eq")) { {
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![140, "e", rd2], __th_1);
        let __th_3 = xa_be_x64_emit(vec![141, rd2], __th_2);
        let __th_4 = xa_be_x64_emit(vec![4, 11, 0], __th_3);
        xa_be_x64_emit(vec![76, "b", rd2, 11], __th_4)
    } } else { (if (pred == "ueq") { {
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![140, "e", rd2], __th_1);
        xa_be_x64_emit(vec![141, rd2], __th_2)
    } } else { (if (pred == "one") { {
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![140, "ne", rd2], __th_1);
        xa_be_x64_emit(vec![141, rd2], __th_2)
    } } else { (if ((pred == "une") || (pred == "ne")) { {
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![140, "ne", rd2], __th_1);
        let __th_3 = xa_be_x64_emit(vec![141, rd2], __th_2);
        let __th_4 = xa_be_x64_emit(vec![4, 11, 1], __th_3);
        xa_be_x64_emit(vec![76, "b", rd2, 11], __th_4)
    } } else { (if ((pred == "ult") || (pred == "ugt")) { {
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![140, "b", rd2], __th_1);
        xa_be_x64_emit(vec![141, rd2], __th_2)
    } } else { (if ((pred == "ule") || (pred == "uge")) { {
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![140, "be", rd2], __th_1);
        xa_be_x64_emit(vec![141, rd2], __th_2)
    } } else { (if (pred == "ord") { {
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![140, "ae", rd2], __th_1);
        let __th_3 = xa_be_x64_emit(vec![141, rd2], __th_2);
        let __th_4 = xa_be_x64_emit(vec![4, 11, 1], __th_3);
        xa_be_x64_emit(vec![76, "ne", rd2, 11], __th_4)
    } } else { (if (pred == "uno") { {
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![140, "b", rd2], __th_1);
        let __th_3 = xa_be_x64_emit(vec![141, rd2], __th_2);
        let __th_4 = xa_be_x64_emit(vec![4, 11, 0], __th_3);
        xa_be_x64_emit(vec![76, "ne", rd2, 11], __th_4)
    } } else { {
        let cc = if ((pred == "ole") || (pred == "le") || (pred == "oge") || (pred == "ge")) {
            "ae"
        } else {
            "a"
        };
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![140, cc, rd2], __th_1);
        xa_be_x64_emit(vec![141, rd2], __th_2)
    } }) }) }) }) }) }) }) });
    if (dg >= 0) {
        s6
    } else {
        let __th_1 = s6;
        let __th_2 = xa_be_x64_store_gpr(dst_xloc, rd2, __th_1);
        xa_be_x64_emit(vec![2, rd2, 5, tmp0], __th_2)
    }
}

/// Emit a runtime CPUID feature-bit probe (preserving rbx, checking max leaf and optional
/// OSXSAVE/XGETBV YMM state) returning 0/1.
pub fn xa_be_x64_emit_cpuid_bit(leaf: Val, subleaf: Val, reg_id: Val, mask: Val, need_xgetbv: Val, d0_xloc: Val, fr: Val, st: Val) -> Val {
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let lfail_r = xa_be_x64_new_lbl(".Lcpf_", st);
    let lfail = head(lfail_r);
    let ldone_r = xa_be_x64_new_lbl(".Lcpd_", tail(lfail_r));
    let ldone = head(ldone_r);
    let is_ext = (leaf >= 2147483648);
    let st1 = {
        let __th_1 = tail(ldone_r);
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, 3], __th_1);
        let __th_3 = xa_be_x64_emit(vec![4, 0, (if al_truthy(&(is_ext)) { 2147483648 } else { 0 })], __th_2);
        let __th_4 = xa_be_x64_emit(vec![103], __th_3);
        let __th_5 = xa_be_x64_emit(vec![4, 11, leaf], __th_4);
        let __th_6 = xa_be_x64_emit(vec![22, 0, 11], __th_5);
        xa_be_x64_emit(vec![5, "b", lfail], __th_6)
    };
    let st2 = if al_truthy(&(need_xgetbv)) {
        {
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![4, 0, 1], __th_1);
            let __th_3 = xa_be_x64_emit(vec![103], __th_2);
            let __th_4 = xa_be_x64_emit(vec![31, 1, 402653184], __th_3);
            let __th_5 = xa_be_x64_emit(vec![10, 1, 402653184], __th_4);
            let __th_6 = xa_be_x64_emit(vec![5, "ne", lfail], __th_5);
            let __th_7 = xa_be_x64_emit(vec![27, 1, 1], __th_6);
            let __th_8 = xa_be_x64_emit(vec![104], __th_7);
            let __th_9 = xa_be_x64_emit(vec![31, 0, 6], __th_8);
            let __th_10 = xa_be_x64_emit(vec![10, 0, 6], __th_9);
            xa_be_x64_emit(vec![5, "ne", lfail], __th_10)
        }
    } else {
        st1
    };
    let st3 = {
        let __th_1 = st2;
        let __th_2 = xa_be_x64_emit(vec![4, 0, leaf], __th_1);
        let __th_3 = xa_be_x64_emit(vec![4, 1, subleaf], __th_2);
        let __th_4 = xa_be_x64_emit(vec![103], __th_3);
        let __th_5 = xa_be_x64_emit(vec![4, 11, mask], __th_4);
        let __th_6 = xa_be_x64_emit(vec![28, reg_id, 11], __th_5);
        let __th_7 = xa_be_x64_emit(vec![5, "e", lfail], __th_6);
        let __th_8 = xa_be_x64_emit(vec![4, 11, 1], __th_7);
        let __th_9 = xa_be_x64_emit(vec![7, ldone], __th_8);
        let __th_10 = xa_be_x64_emit(vec![0, lfail], __th_9);
        let __th_11 = xa_be_x64_emit(vec![4, 11, 0], __th_10);
        let __th_12 = xa_be_x64_emit(vec![0, ldone], __th_11);
        xa_be_x64_emit(vec![2, 3, 5, tmp0], __th_12)
    };
    xa_be_x64_store_gpr(d0_xloc, 11, st3)
}

/// Lower l.cpu.has for named x86-64 ISA features (sse2, sse4.2, popcnt, fma, avx2, bmi1/tzcnt, bmi2, lzcnt) by CPUID,
/// and `avx2-fma` (the vectorizer's 256-bit arm select) as one load of the cached startup flag `rt_has_avx2_fma` (AVX2 +
/// FMA + OS-enabled YMM state, see m4b_detect_cpu_features), which clobbers no register beyond the destination.
pub fn xa_be_x64_emit_cpu_has(d0_xloc: Val, args: Val, fr: Val, st: Val) -> Val {
    let a0 = (if pairp(args) { head(args) } else { None });
    let raw = if ((!a0.is_none()) && stringp(xa_air_v_op_arg1(a0))) {
        string_downcase(xa_air_v_op_arg1(a0))
    } else {
        ""
    };
    let dg = xa_be_x64_op_gpr_id(d0_xloc);
    if ((raw == "avx2-fma") || (raw == "f16c")) {
        let label = (if (raw == "f16c") { "rt_has_f16c" } else { "rt_has_avx2_fma" });
        if (dg >= 0) {
            xa_be_x64_emit(vec![16, dg, label], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![16, 11, label], __th_1);
            xa_be_x64_store_gpr(d0_xloc, 11, __th_2)
        }
    } else if (raw == "sse2") {
        xa_be_x64_emit_cpuid_bit(1, 0, 2, 67108864, None, d0_xloc, fr, st)
    } else if (raw == "sse4.2") {
        xa_be_x64_emit_cpuid_bit(1, 0, 1, 1048576, None, d0_xloc, fr, st)
    } else if (raw == "popcnt") {
        xa_be_x64_emit_cpuid_bit(1, 0, 1, 8388608, None, d0_xloc, fr, st)
    } else if (raw == "fma") {
        xa_be_x64_emit_cpuid_bit(1, 0, 1, 4096, true, d0_xloc, fr, st)
    } else if (raw == "avx2") {
        xa_be_x64_emit_cpuid_bit(7, 0, 3, 32, true, d0_xloc, fr, st)
    } else if ((raw == "bmi1") || (raw == "tzcnt")) {
        xa_be_x64_emit_cpuid_bit(7, 0, 3, 8, None, d0_xloc, fr, st)
    } else if (raw == "bmi2") {
        xa_be_x64_emit_cpuid_bit(7, 0, 3, 256, None, d0_xloc, fr, st)
    } else if (raw == "lzcnt") {
        xa_be_x64_emit_cpuid_bit(2147483649, 0, 1, 32, None, d0_xloc, fr, st)
    } else {
        xa_be_x64_store_const_xloc(d0_xloc, vec![sym("imm-i"), 0], None, None, st)
    }
}

/// Lower l.tc.load from a named thread-context `gs:` slot (direct displacement or indexed off `gs:[0]`).
pub fn xa_be_x64_emit_tc_load(dst_xloc: Val, args: Val, d0_ty: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
    let sname = xa_air_v_tc_slot_name(head(rem));
    let sinfo = xa_air_tc_slot_info(sname);
    let off = nth(0, sinfo);
    let has_idx = (xa_list_len(rem) >= 2);
    let op_idx = (if al_truthy(&(has_idx)) { nth(1, rem) } else { None });
    let idx_imm = if al_truthy(&(has_idx)) {
        if al_eq(xa_air_v_op_tag(op_idx), sym("imm-i")) {
            xa_be_x64_i32_fits((off + (8 * xa_air_v_op_arg1(op_idx))))
        } else {
            None
        }
    } else {
        None
    };
    let eff_off = (if al_truthy(&(idx_imm)) { (off + (8 * xa_air_v_op_arg1(op_idx))) } else { off });
    if ((!al_truthy(&(has_idx))) || al_truthy(&(idx_imm))) {
        if al_truthy(&(xa_air_v_float_type_p(d0_ty))) {
            let dx = xa_be_x64_op_xmm_id(dst_xloc);
            if (dx >= 0) {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![70, 11, eff_off], __th_1);
                xa_be_x64_emit(vec![79, dx, 11], __th_2)
            } else {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![70, 11, eff_off], __th_1);
                xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
            }
        } else {
            let dg = xa_be_x64_op_gpr_id(dst_xloc);
            if (dg >= 0) {
                xa_be_x64_emit(vec![70, dg, eff_off], st)
            } else {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![70, 11, eff_off], __th_1);
                xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
            }
        }
    } else {
        let dg = xa_be_x64_op_gpr_id(dst_xloc);
        let areg = xa_be_x64_pick_gpr_temp((if (dg >= 0) { vec![dg] } else { None }));
        let t0 = xa_be_x64_pick_gpr_temp((if (dg >= 0) { vec![dg, areg] } else { vec![areg] }));
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let tmp1 = xa_be_x64_fr_tmp1(fr);
        let mty = (if al_truthy(&(xa_air_v_float_type_p(d0_ty))) { "f64" } else { "i64" });
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, areg], __th_1);
        let __th_3 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_2);
        let __th_4 = xa_be_x64_load_op_gpr(op_idx, areg, loc_map, vmap, fr, None, data_map, __th_3);
        let __th_5 = xa_be_x64_emit(vec![34, areg, 3], __th_4);
        let __th_6 = xa_be_x64_emit(vec![70, t0, 0], __th_5);
        let __th_7 = xa_be_x64_emit(vec![23, areg, t0], __th_6);
        let __th_8 = xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_7);
        let __th_9 = xa_be_x64_load_from_mem(dst_xloc, mty, areg, off, fr, __th_8);
        xa_be_x64_emit(vec![2, areg, 5, tmp0], __th_9)
    }
}

/// Emit a direct store into thread-context slot `[gs:off]` from a GPR, XMM register, i32 immediate, or materialized operand.
pub fn xa_be_x64_emit_tc_store_direct(off: Val, op_v: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let v_var_p = al_eq(xa_air_v_op_tag(op_v), sym("var"));
    let vxloc = if al_truthy(&(v_var_p)) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_v), loc_map, vmap, fr)
    } else {
        None
    };
    let vg = (if al_truthy(&(v_var_p)) { xa_be_x64_op_gpr_id(vxloc) } else { -1 });
    let vx = (if al_truthy(&(v_var_p)) { xa_be_x64_op_xmm_id(vxloc) } else { -1 });
    if (vg >= 0) {
        xa_be_x64_emit(vec![71, off, vg], st)
    } else if (vx >= 0) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![80, 11, vx], __th_1);
        xa_be_x64_emit(vec![71, off, 11], __th_2)
    } else {
        let imm32 = xa_be_x64_const_i32_if_ok(op_v, None, data_map);
        if (!imm32.is_none()) {
            xa_be_x64_emit(vec![150, off, imm32], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_v, 11, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![71, off, 11], __th_2)
        }
    }
}

/// Lower l.tc.store into a named thread-context `gs:` slot (2-arg direct or 3-arg indexed).
pub fn xa_be_x64_emit_tc_store(args: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
    let sname = xa_air_v_tc_slot_name(head(rem));
    let sinfo = xa_air_tc_slot_info(sname);
    let off = nth(0, sinfo);
    let nrem = xa_list_len(rem);
    if (nrem == 2) {
        xa_be_x64_emit_tc_store_direct(off, nth(1, rem), loc_map, vmap, fr, data_map, st)
    } else {
        let op_idx = nth(1, rem);
        let op_v = nth(2, rem);
        let idx_imm = if al_eq(xa_air_v_op_tag(op_idx), sym("imm-i")) {
            xa_be_x64_i32_fits((off + (8 * xa_air_v_op_arg1(op_idx))))
        } else {
            None
        };
        let vg = if al_eq(xa_air_v_op_tag(op_v), sym("var")) {
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_v), loc_map, vmap, fr))
        } else {
            -1
        };
        let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)).to_string() } else { "i64" });
        if al_truthy(&(idx_imm)) {
            xa_be_x64_emit_tc_store_direct((off + (8 * xa_air_v_op_arg1(op_idx))), op_v, loc_map, vmap, fr, data_map, st)
        } else {
            let areg = xa_be_x64_pick_gpr_temp((if (vg >= 0) { vec![vg] } else { None }));
            let tmp0 = xa_be_x64_fr_tmp0(fr);
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, areg], __th_1);
            let __th_3 = xa_be_x64_load_op_gpr(op_idx, areg, loc_map, vmap, fr, None, data_map, __th_2);
            let __th_4 = xa_be_x64_emit(vec![34, areg, 3], __th_3);
            let __th_5 = xa_be_x64_emit(vec![70, 11, 0], __th_4);
            let __th_6 = xa_be_x64_emit(vec![23, areg, 11], __th_5);
            let __th_7 = xa_be_x64_store_to_mem(mty, areg, off, op_v, None, loc_map, vmap, fr, data_map, __th_6);
            xa_be_x64_emit(vec![2, areg, 5, tmp0], __th_7)
        }
    }
}

/// Return the lane bitmask (0xff, 0xffff, or 0xffffffff) for sub-64-bit atomic emulation.
pub fn xa_be_x64_sub64_mask(mty: Val) -> Val {
    if ((mty == "b1") || (mty == "i8")) {
        255
    } else if (mty == "i16") {
        65535
    } else {
        4294967295
    }
}

/// Atomic CAS retry loop for <64b widths (i8, i16, i32, f32) mapped onto aligned 64-bit qword
pub fn xa_be_x64_emit_sub64_atomic(kind: Val, mty: Val, dsts: Val, args: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let op_base = nth(0, args);
    let op_off = nth(1, args);
    let is_cas = (kind == "cas");
    let is_xadd = (kind == "xadd");
    let is_store = (kind == "store");
    let op_old = (if al_truthy(&(is_cas)) { nth(2, args) } else { None });
    let op_val = (if al_truthy(&(is_cas)) { nth(3, args) } else { nth(2, args) });
    let mask = xa_be_x64_sub64_mask(mty);
    let d0_xloc = if pairp(dsts) {
        xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(0, dsts)), loc_map, vmap, fr)
    } else {
        None
    };
    let d1_xloc = if (al_truthy(&(is_cas)) && (xa_list_len(dsts) >= 2)) {
        xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr)
    } else {
        None
    };
    let d0g = (if d0_xloc.is_none() { -1 } else { xa_be_x64_op_gpr_id(d0_xloc) });
    let d1g = (if d1_xloc.is_none() { -1 } else { xa_be_x64_op_gpr_id(d1_xloc) });
    let save_rax = ((!(d0g == 0)) && (!(d1g == 0)));
    let t0 = xa_be_x64_pick_gpr_temp(vec![0, 1]);
    let t1 = xa_be_x64_pick_gpr_temp(vec![0, 1, t0]);
    let t2 = xa_be_x64_pick_gpr_temp(vec![0, 1, t0, t1]);
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let tmp2 = xa_be_x64_fr_tmp2(fr);
    let tmp3 = xa_be_x64_fr_tmp3(fr);
    let lloop_r = xa_be_x64_new_lbl(".Ls64lp_", st);
    let lloop = head(lloop_r);
    let lfail_r = xa_be_x64_new_lbl(".Ls64fl_", tail(lloop_r));
    let lfail = head(lfail_r);
    let ldone_r = xa_be_x64_new_lbl(".Ls64dn_", tail(lfail_r));
    let ldone = head(ldone_r);
    let s0 = {
        let __th_1 = tail(ldone_r);
        let __th_2 = xa_be_x64_emit(vec![18, 1], __th_1);
        let __th_3 = xa_be_x64_emit(vec![18, t0], __th_2);
        let __th_4 = xa_be_x64_emit(vec![18, t1], __th_3);
        xa_be_x64_emit(vec![18, t2], __th_4)
    };
    let s0b = (if al_truthy(&(save_rax)) { xa_be_x64_emit(vec![18, 0], s0) } else { s0 });
    let s1 = {
        let __th_1 = s0b;
        let __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1);
        xa_be_x64_emit(vec![3, 5, tmp1, 11], __th_2)
    };
    let s1b = if al_truthy(&(is_cas)) {
        {
            let __th_1 = s1;
            let __th_2 = xa_be_x64_load_op_gpr(op_old, 11, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![3, 5, tmp3, 11], __th_2)
        }
    } else {
        s1
    };
    let s2 = {
        let __th_1 = s1b;
        let __th_2 = xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![1, 1, 11], __th_2);
        let __th_4 = xa_be_x64_emit(vec![31, 1, 7], __th_3);
        let __th_5 = xa_be_x64_emit(vec![34, 1, 3], __th_4);
        let __th_6 = xa_be_x64_emit(vec![1, t0, 11], __th_5);
        let __th_7 = xa_be_x64_emit(vec![31, t0, -8], __th_6);
        let __th_8 = xa_be_x64_emit(vec![4, 11, mask], __th_7);
        let __th_9 = xa_be_x64_emit(vec![57, 11], __th_8);
        let __th_10 = xa_be_x64_emit(vec![62, 11], __th_9);
        let __th_11 = xa_be_x64_emit(vec![3, 5, tmp0, 11], __th_10);
        xa_be_x64_emit(vec![2, t1, 5, tmp1], __th_11)
    };
    let s2b = (if (mty == "b1") { {
        let __th_1 = s2;
        let __th_2 = xa_be_x64_emit(vec![28, t1, t1], __th_1);
        let __th_3 = xa_be_x64_emit(vec![140, "ne", t1], __th_2);
        xa_be_x64_emit(vec![141, t1], __th_3)
    } } else { (if (mty == "i8") { xa_be_x64_emit(vec![31, t1, 255], s2) } else { (if (mty == "i16") { xa_be_x64_emit(vec![31, t1, 65535], s2) } else { xa_be_x64_emit(vec![56, t1, t1], s2) }) }) });
    let s3 = if al_truthy(&(is_cas)) {
        {
            let st_o = xa_be_x64_emit(vec![2, t2, 5, tmp3], s2b);
            if (mty == "b1") {
                let __th_1 = st_o;
                let __th_2 = xa_be_x64_emit(vec![28, t2, t2], __th_1);
                let __th_3 = xa_be_x64_emit(vec![140, "ne", t2], __th_2);
                xa_be_x64_emit(vec![141, t2], __th_3)
            } else if (mty == "i8") {
                xa_be_x64_emit(vec![31, t2, 255], st_o)
            } else if (mty == "i16") {
                xa_be_x64_emit(vec![31, t2, 65535], st_o)
            } else {
                xa_be_x64_emit(vec![56, t2, t2], st_o)
            }
        }
    } else {
        s2b
    };
    let s4 = {
        let __th_1 = s3;
        let __th_2 = xa_be_x64_emit(vec![2, 0, t0, 0], __th_1);
        let __th_3 = xa_be_x64_emit(vec![0, lloop], __th_2);
        let __th_4 = xa_be_x64_emit(vec![3, 5, tmp1, 0], __th_3);
        xa_be_x64_emit(vec![58, 0], __th_4)
    };
    let s4b = (if (mty == "b1") { {
        let __th_1 = s4;
        let __th_2 = xa_be_x64_emit(vec![31, 0, 255], __th_1);
        let __th_3 = xa_be_x64_emit(vec![28, 0, 0], __th_2);
        let __th_4 = xa_be_x64_emit(vec![140, "ne", 0], __th_3);
        xa_be_x64_emit(vec![141, 0], __th_4)
    } } else { (if (mty == "i8") { xa_be_x64_emit(vec![31, 0, 255], s4) } else { (if (mty == "i16") { xa_be_x64_emit(vec![31, 0, 65535], s4) } else { xa_be_x64_emit(vec![56, 0, 0], s4) }) }) });
    let s4c = xa_be_x64_emit(vec![3, 5, tmp2, 0], s4b);
    let s5 = (if al_truthy(&(is_cas)) { {
        let __th_1 = s4c;
        let __th_2 = xa_be_x64_emit(vec![22, 0, t2], __th_1);
        let __th_3 = xa_be_x64_emit(vec![5, "ne", lfail], __th_2);
        xa_be_x64_emit(vec![1, 0, t1], __th_3)
    } } else { (if al_truthy(&(is_xadd)) { {
        let __th_1 = s4c;
        xa_be_x64_emit(vec![23, 0, t1], __th_1)
    } } else { {
        let __th_1 = s4c;
        xa_be_x64_emit(vec![1, 0, t1], __th_1)
    } }) });
    let s5b = (if (mty == "b1") { xa_be_x64_emit(vec![31, 0, 1], s5) } else { (if (mty == "i8") { xa_be_x64_emit(vec![31, 0, 255], s5) } else { (if (mty == "i16") { xa_be_x64_emit(vec![31, 0, 65535], s5) } else { xa_be_x64_emit(vec![56, 0, 0], s5) }) }) });
    let s6 = {
        let __th_1 = s5b;
        let __th_2 = xa_be_x64_emit(vec![57, 0], __th_1);
        let __th_3 = xa_be_x64_emit(vec![2, 11, 5, tmp1], __th_2);
        let __th_4 = xa_be_x64_emit(vec![18, 0], __th_3);
        let __th_5 = xa_be_x64_emit(vec![2, 0, 5, tmp0], __th_4);
        let __th_6 = xa_be_x64_emit(vec![26, 11, 0], __th_5);
        let __th_7 = xa_be_x64_emit(vec![19, 0], __th_6);
        let __th_8 = xa_be_x64_emit(vec![25, 11, 0], __th_7);
        let __th_9 = xa_be_x64_emit(vec![2, 0, 5, tmp1], __th_8);
        let __th_10 = xa_be_x64_emit(vec![74, t0, 0, 11], __th_9);
        let __th_11 = xa_be_x64_emit(vec![5, "ne", lloop], __th_10);
        let __th_12 = xa_be_x64_emit(vec![4, 11, 1], __th_11);
        let __th_13 = xa_be_x64_emit(vec![3, 5, tmp3, 11], __th_12);
        let __th_14 = xa_be_x64_emit(vec![7, ldone], __th_13);
        let __th_15 = xa_be_x64_emit(vec![0, lfail], __th_14);
        let __th_16 = xa_be_x64_emit(vec![4, 11, 0], __th_15);
        let __th_17 = xa_be_x64_emit(vec![3, 5, tmp3, 11], __th_16);
        xa_be_x64_emit(vec![0, ldone], __th_17)
    };
    let s9 = (if al_truthy(&(save_rax)) { xa_be_x64_emit(vec![19, 0], s6) } else { s6 });
    let s10 = {
        let __th_1 = s9;
        let __th_2 = xa_be_x64_emit(vec![19, t2], __th_1);
        let __th_3 = xa_be_x64_emit(vec![19, t1], __th_2);
        let __th_4 = xa_be_x64_emit(vec![19, t0], __th_3);
        xa_be_x64_emit(vec![19, 1], __th_4)
    };
    let s11 = if d0_xloc.is_none() {
        s10
    } else {
        {
            let __th_1 = s10;
            let __th_2 = xa_be_x64_emit(vec![2, 11, 5, tmp2], __th_1);
            let __th_3 = xa_be_x64_wrap_reg_width(11, mty, true, __th_2);
            xa_be_x64_store_gpr(d0_xloc, 11, __th_3)
        }
    };
    if (!d1_xloc.is_none()) {
        let __th_1 = s11;
        let __th_2 = xa_be_x64_emit(vec![2, 11, 5, tmp3], __th_1);
        xa_be_x64_store_gpr(d1_xloc, 11, __th_2)
    } else {
        s11
    }
}

/// SIMD type helper: (list ety lanes eb tot-bytes)
pub fn xa_be_x64_vec_info(vty: Val) -> Val {
    if (pairp(vty) && al_eq(head(vty), sym("vec"))) {
        let ety = (nth(1, vty)).to_string();
        let lanes = nth(2, vty);
        let eb = xa_air_scalar_type_bytes(ety);
        vec![ety, lanes, eb, al_wrap((lanes * eb))]
    } else {
        vec!["f64", 2, 8, 16]
    }
}

/// Lower 128-bit (or sub-128-bit 4B/8B) vector memory loads into an XMM register or SIMD spill slot (a folded
/// displacement, xa-be-x64-vsib-fold-fn, rides on the final load).
pub fn xa_be_x64_emit_v_load(d0_xloc: Val, d0_ty: Val, rem: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let vi = xa_be_x64_vec_info(d0_ty);
    let tb = nth(3, vi);
    let dx = xa_be_x64_op_xmm_id(d0_xloc);
    let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(None) });
    let areg = xa_be_x64_pick_gpr_temp(None);
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let d = xa_be_x64_v_ext_disp(tail(tail(rem)));
    let s0 = (if (dx < 0) { xa_be_x64_emit(vec![98, 5, tmp0, tx], st) } else { st });
    let s1 = {
        let __th_1 = s0;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, areg], __th_1);
        let __th_3 = xa_be_x64_emit_addr_add(areg, nth(0, rem), nth(1, rem), loc_map, vmap, fr, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(
            (if (tb <= 4) { vec![114, tx, areg, d] } else { (if (tb <= 8) { vec![95, tx, areg, d] } else { vec![97, tx, areg, d] }) }),
            __th_3
        );
        let __th_5 = xa_be_x64_emit(vec![2, areg, 5, tmp1], __th_4);
        xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_5)
    };
    if (dx < 0) {
        xa_be_x64_emit(vec![97, tx, 5, tmp0], s1)
    } else {
        s1
    }
}

/// Lower 128-bit (or sub-128-bit 4B/8B) vector memory stores from an XMM operand (with any folded displacement).
pub fn xa_be_x64_emit_v_store(vty: Val, rem: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let vi = xa_be_x64_vec_info(vty);
    let tb = nth(3, vi);
    let tx = xa_be_x64_pick_xmm_temp(None);
    let areg = xa_be_x64_pick_gpr_temp(None);
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let d = xa_be_x64_v_ext_disp(tail(tail(tail(rem))));
    let __th_1 = st;
    let __th_2 = xa_be_x64_emit(vec![98, 5, tmp0, tx], __th_1);
    let __th_3 = xa_be_x64_emit(vec![3, 5, tmp1, areg], __th_2);
    let __th_4 = xa_be_x64_emit_addr_add(areg, nth(0, rem), nth(1, rem), loc_map, vmap, fr, data_map, __th_3);
    let __th_5 = xa_be_x64_load_op_xmm(nth(2, rem), tx, loc_map, vmap, fr, data_map, __th_4);
    let __th_6 = xa_be_x64_emit(
        (if (tb <= 4) { vec![115, areg, d, tx] } else { (if (tb <= 8) { vec![96, areg, d, tx] } else { vec![98, areg, d, tx] }) }),
        __th_5
    );
    let __th_7 = xa_be_x64_emit(vec![2, areg, 5, tmp1], __th_6);
    xa_be_x64_emit(vec![97, tx, 5, tmp0], __th_7)
}

/// Precompute the 64-bit replicated lane pattern for a compile-time integer v.broadcast constant (i8/i16/i32/i64).
/// Returns a signed two's-complement i64 suitable for opcode 4 (mov-ri / movabs), or nil for non-integer lanes.
pub fn xa_be_x64_const_bcast_rep64(ety: Val, imm: Val) -> Val {
    if (ety == "i8") {
        let c = al_mod(imm, 256);
        if (c == 0) {
            0
        } else {
            xa_be_x64_u64_to_i64((c * 72340172838076673))
        }
    } else if (ety == "i16") {
        let c = al_mod(imm, 65536);
        if (c == 0) {
            0
        } else {
            xa_be_x64_u64_to_i64((c * 281479271743489))
        }
    } else if (ety == "i32") {
        let c = al_mod(imm, 4294967296);
        if (c == 0) {
            0
        } else {
            xa_be_x64_u64_to_i64((c * 4294967297))
        }
    } else if (ety == "i64") {
        let c = al_mod(imm, 18446744073709551616i128);
        if (c == 0) {
            0
        } else {
            xa_be_x64_u64_to_i64(c)
        }
    } else {
        None
    }
}

/// Emit a deduplicated 16-byte static data constant and load it into `tx` via single-instruction RIP-relative `movdqu`,
/// avoiding `lea r11`, `r11` clobber, 10-byte `movabsq`, GPR->XMM crossing, and `punpcklqdq`.
// local
fn xa_be_x64_emit_const_v16_load(rep64: Val, tx: Val, st: Val) -> Val {
    xa_be_x64_emit_pool_v16_load(rep64, rep64, "xbx_vb16_", tx, st)
}

/// Lower v.broadcast by replicating a scalar across all 128-bit XMM lanes (movddup, shifts+punpcklqdq, or byte-splat multiply).
pub fn xa_be_x64_emit_v_broadcast(d0_xloc: Val, d0_ty: Val, src_op: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let vi = xa_be_x64_vec_info(d0_ty);
    let ety = nth(0, vi);
    let dx = xa_be_x64_op_xmm_id(d0_xloc);
    let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(None) });
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let const_rep = if al_eq(xa_air_v_op_tag(src_op), sym("imm-i")) {
        xa_be_x64_const_bcast_rep64(ety, xa_air_v_op_arg1(src_op))
    } else {
        None
    };
    let s0 = (if (dx < 0) { xa_be_x64_emit(vec![98, 5, tmp0, tx], st) } else { st });
    let s1 = (if (ety == "f64") { {
        let __th_1 = s0;
        let __th_2 = xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_1);
        xa_be_x64_emit(vec![101, tx, tx], __th_2)
    } } else { (if (ety == "f32") { {
        let t0 = xa_be_x64_pick_gpr_temp(None);
        let __th_1 = s0;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
        let __th_3 = xa_be_x64_load_op_xmm_typed(src_op, "f32", tx, loc_map, vmap, fr, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(vec![80, 11, tx], __th_3);
        let __th_5 = xa_be_x64_emit(vec![56, 11, 11], __th_4);
        let __th_6 = xa_be_x64_emit(vec![1, t0, 11], __th_5);
        let __th_7 = xa_be_x64_emit(vec![34, t0, 32], __th_6);
        let __th_8 = xa_be_x64_emit(vec![25, 11, t0], __th_7);
        let __th_9 = xa_be_x64_emit(vec![79, tx, 11], __th_8);
        let __th_10 = xa_be_x64_emit(vec![85, tx, tx], __th_9);
        xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_10)
    } } else { (if (!const_rep.is_none()) { if (const_rep == 0) {
        xa_be_x64_emit(vec![168, tx, tx], s0)
    } else {
        xa_be_x64_emit_const_v16_load(const_rep, tx, s0)
    } } else { (if (ety == "i64") { {
        let __th_1 = s0;
        let __th_2 = xa_be_x64_load_op_gpr(src_op, 11, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![79, tx, 11], __th_2);
        xa_be_x64_emit(vec![85, tx, tx], __th_3)
    } } else { (if (ety == "i32") { {
        let t0 = xa_be_x64_pick_gpr_temp(None);
        let __th_1 = s0;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(src_op, 11, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(vec![56, 11, 11], __th_3);
        let __th_5 = xa_be_x64_emit(vec![1, t0, 11], __th_4);
        let __th_6 = xa_be_x64_emit(vec![34, t0, 32], __th_5);
        let __th_7 = xa_be_x64_emit(vec![25, 11, t0], __th_6);
        let __th_8 = xa_be_x64_emit(vec![79, tx, 11], __th_7);
        let __th_9 = xa_be_x64_emit(vec![85, tx, tx], __th_8);
        xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_9)
    } } else { {
        let t0 = xa_be_x64_pick_gpr_temp(None);
        let mask = (if (ety == "i16") { 65535 } else { 255 });
        let mul_k = (if (ety == "i16") { 281479271743489 } else { 72340172838076673 });
        let __th_1 = s0;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(src_op, 11, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(vec![31, 11, mask], __th_3);
        let __th_5 = xa_be_x64_emit(vec![4, t0, mul_k], __th_4);
        let __th_6 = xa_be_x64_emit(vec![37, 11, t0], __th_5);
        let __th_7 = xa_be_x64_emit(vec![79, tx, 11], __th_6);
        let __th_8 = xa_be_x64_emit(vec![85, tx, tx], __th_7);
        xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_8)
    } }) }) }) }) });
    let s2 = xa_be_x64_store_xmm(d0_xloc, tx, fr, s1);
    if (dx < 0) {
        xa_be_x64_emit(vec![97, tx, 5, tmp0], s2)
    } else {
        s2
    }
}

/// Sign-extend rax (0) and r11 (11) to lane width `ety` and compute signed `rax > r11` as -1 / 0 in rax.
// local
fn xa_be_x64_simd_int_cmpgt(ety: Val, st: Val) -> Val {
    let sh = (if (ety == "i8") { 56 } else { (if (ety == "i16") { 48 } else { (if (ety == "i32") { 32 } else { 0 }) }) });
    let s0 = if (sh > 0) {
        {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![34, 0, sh], __th_1);
            let __th_3 = xa_be_x64_emit(vec![36, 0, sh], __th_2);
            let __th_4 = xa_be_x64_emit(vec![34, 11, sh], __th_3);
            xa_be_x64_emit(vec![36, 11, sh], __th_4)
        }
    } else {
        st
    };
    let __th_1 = s0;
    let __th_2 = xa_be_x64_emit(vec![22, 0, 11], __th_1);
    let __th_3 = xa_be_x64_emit(vec![4, 0, 0], __th_2);
    let __th_4 = xa_be_x64_emit(vec![4, 11, -1], __th_3);
    xa_be_x64_emit(vec![76, "g", 0, 11], __th_4)
}

/// Emit scalar emulation for one SIMD lane (f32, f64 or integer i8/i16/i32/i64) operating in tmp0/tmp1/tmp2; an op
/// the lane type has no emulation for fails closed instead of falling into another op's sequence.
pub fn xa_be_x64_simd_lane_step(opstr: Val, ety: Val, off: Val, tmp0: Val, tmp1: Val, tmp2: Val, tx: Val, t2: Val, st: Val) -> Val {
    let d_a = al_wrap((tmp0 + off));
    let d_b = al_wrap((tmp1 + off));
    let d_c = al_wrap((tmp2 + off));
    let fopc = xa_be_x64_simd_flt_lane_opc(opstr, ety);
    if (!fopc.is_none()) {
        xa_be_x64_simd_flt_lane_binop(fopc, ety, d_a, d_b, tx, t2, st)
    } else if (ety == "f64") {
        panic!("{}", concat("x64 SIMD: no f64 lane emulation for ", opstr));
    } else if (ety == "f32") {
        if (opstr == "v.fma") {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![114, tx, 5, d_a], __th_1);
            let __th_3 = xa_be_x64_emit(vec![114, t2, 5, d_b], __th_2);
            let __th_4 = xa_be_x64_emit(vec![116, tx, tx], __th_3);
            let __th_5 = xa_be_x64_emit(vec![116, t2, t2], __th_4);
            let __th_6 = xa_be_x64_emit(vec![88, tx, t2], __th_5);
            let __th_7 = xa_be_x64_emit(vec![114, t2, 5, d_c], __th_6);
            let __th_8 = xa_be_x64_emit(vec![116, t2, t2], __th_7);
            let __th_9 = xa_be_x64_emit(vec![86, tx, t2], __th_8);
            let __th_10 = xa_be_x64_emit(vec![117, tx, tx], __th_9);
            xa_be_x64_emit(vec![115, 5, d_a, tx], __th_10)
        } else if ((opstr == "v.cmpeq") || (opstr == "v.cmpgt")) {
            let lf_r = xa_be_x64_new_lbl(".Lvf32cf_", st);
            let lf = head(lf_r);
            let ldn_r = xa_be_x64_new_lbl(".Lvf32cd_", tail(lf_r));
            let ldn = head(ldn_r);
            let s0 = {
                let __th_1 = tail(ldn_r);
                let __th_2 = xa_be_x64_emit(vec![114, tx, 5, d_a], __th_1);
                let __th_3 = xa_be_x64_emit(vec![114, t2, 5, d_b], __th_2);
                let __th_4 = xa_be_x64_emit(vec![116, tx, tx], __th_3);
                let __th_5 = xa_be_x64_emit(vec![116, t2, t2], __th_4);
                xa_be_x64_emit(vec![91, tx, t2], __th_5)
            };
            let s1 = if (opstr == "v.cmpgt") {
                xa_be_x64_emit(vec![5, "be", lf], s0)
            } else {
                {
                    let __th_1 = s0;
                    let __th_2 = xa_be_x64_emit(vec![5, "b", lf], __th_1);
                    xa_be_x64_emit(vec![5, "ne", lf], __th_2)
                }
            };
            let __th_1 = s1;
            let __th_2 = xa_be_x64_emit(vec![4, 11, -1], __th_1);
            let __th_3 = xa_be_x64_emit(vec![7, ldn], __th_2);
            let __th_4 = xa_be_x64_emit(vec![0, lf], __th_3);
            let __th_5 = xa_be_x64_emit(vec![4, 11, 0], __th_4);
            let __th_6 = xa_be_x64_emit(vec![0, ldn], __th_5);
            xa_be_x64_emit(vec![136, 5, d_a, 11], __th_6)
        } else {
            panic!("{}", concat("x64 SIMD: no f32 lane emulation for ", opstr));
        }
    } else {
        let ld_ins = (if (ety == "i8") { 38 } else { (if (ety == "i32") { 135 } else { 2 }) });
        let s1 = if (ety == "i16") {
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![38, 0, 5, d_a], __th_1);
                let __th_3 = xa_be_x64_emit(vec![38, 11, 5, al_wrap((d_a + 1))], __th_2);
                let __th_4 = xa_be_x64_emit(vec![34, 11, 8], __th_3);
                xa_be_x64_emit(vec![25, 0, 11], __th_4)
            }
        } else {
            xa_be_x64_emit(vec![ld_ins, 0, 5, d_a], st)
        };
        let s2 = if (ety == "i16") {
            {
                let __th_1 = s1;
                let __th_2 = xa_be_x64_emit(vec![38, 11, 5, d_b], __th_1);
                let __th_3 = xa_be_x64_emit(vec![18, 0], __th_2);
                let __th_4 = xa_be_x64_emit(vec![38, 0, 5, al_wrap((d_b + 1))], __th_3);
                let __th_5 = xa_be_x64_emit(vec![34, 0, 8], __th_4);
                let __th_6 = xa_be_x64_emit(vec![25, 11, 0], __th_5);
                xa_be_x64_emit(vec![19, 0], __th_6)
            }
        } else {
            xa_be_x64_emit(vec![ld_ins, 11, 5, d_b], s1)
        };
        let s3 = (if (opstr == "v.add") { xa_be_x64_emit(vec![23, 0, 11], s2) } else { (if (opstr == "v.sub") { xa_be_x64_emit(vec![24, 0, 11], s2) } else { (if (opstr == "v.mul") { xa_be_x64_emit(vec![37, 0, 11], s2) } else { (if (opstr == "v.fma") { {
            let s3a = xa_be_x64_emit(vec![37, 0, 11], s2);
            if (ety == "i16") {
                let __th_1 = s3a;
                let __th_2 = xa_be_x64_emit(vec![38, 11, 5, d_c], __th_1);
                let __th_3 = xa_be_x64_emit(vec![23, 0, 11], __th_2);
                let __th_4 = xa_be_x64_emit(vec![38, 11, 5, al_wrap((d_c + 1))], __th_3);
                let __th_5 = xa_be_x64_emit(vec![34, 11, 8], __th_4);
                xa_be_x64_emit(vec![23, 0, 11], __th_5)
            } else {
                let __th_1 = s3a;
                let __th_2 = xa_be_x64_emit(vec![ld_ins, 11, 5, d_c], __th_1);
                xa_be_x64_emit(vec![23, 0, 11], __th_2)
            }
        } } else { (if (opstr == "v.cmpgt") { xa_be_x64_simd_int_cmpgt(ety, s2) } else { (if ((opstr == "v.min") || (opstr == "v.max")) { xa_be_x64_simd_int_minmax(opstr, ety, s2) } else { (if (opstr == "v.cmpeq") { {
            let __th_1 = s2;
            let __th_2 = xa_be_x64_emit(vec![22, 0, 11], __th_1);
            let __th_3 = xa_be_x64_emit(vec![4, 0, 0], __th_2);
            let __th_4 = xa_be_x64_emit(vec![4, 11, -1], __th_3);
            xa_be_x64_emit(vec![76, "e", 0, 11], __th_4)
        } } else { panic!("{}", concat("x64 SIMD: no integer lane emulation for ", opstr)) }) }) }) }) }) }) });
        if (ety == "i8") {
            xa_be_x64_emit(vec![39, 5, d_a, 0], s3)
        } else if (ety == "i16") {
            let __th_1 = s3;
            let __th_2 = xa_be_x64_emit(vec![39, 5, d_a, 0], __th_1);
            let __th_3 = xa_be_x64_emit(vec![35, 0, 8], __th_2);
            xa_be_x64_emit(vec![39, 5, al_wrap((d_a + 1)), 0], __th_3)
        } else if (ety == "i32") {
            xa_be_x64_emit(vec![136, 5, d_a, 0], s3)
        } else {
            xa_be_x64_emit(vec![3, 5, d_a, 0], s3)
        }
    }
}

/// Unroll scalar lane-by-lane emulation for SIMD ops without a baseline SSE2 instruction (e.g. v.cmpeq f64, i32/f32 ops).
pub fn xa_be_x64_simd_lane_loop(opstr: Val, ety: Val, idx: Val, lanes: Val, eb: Val, tmp0: Val, tmp1: Val, tmp2: Val, tx: Val, t2: Val, st: Val) -> Val {
    if (idx >= lanes) {
        st
    } else {
        let off = al_wrap((idx * eb));
        let st1 = if ((ety == "f64") && ((opstr == "v.cmpeq") || (opstr == "v.cmpgt"))) {
            {
                let lf_r = xa_be_x64_new_lbl(".Lvf64cf_", st);
                let lf = head(lf_r);
                let ldn_r = xa_be_x64_new_lbl(".Lvf64cd_", tail(lf_r));
                let ldn = head(ldn_r);
                let s0 = {
                    let __th_1 = tail(ldn_r);
                    let __th_2 = xa_be_x64_emit(vec![95, tx, 5, al_wrap((tmp0 + off))], __th_1);
                    let __th_3 = xa_be_x64_emit(vec![95, t2, 5, al_wrap((tmp1 + off))], __th_2);
                    xa_be_x64_emit(vec![91, tx, t2], __th_3)
                };
                let s1 = if (opstr == "v.cmpgt") {
                    xa_be_x64_emit(vec![5, "be", lf], s0)
                } else {
                    {
                        let __th_1 = s0;
                        let __th_2 = xa_be_x64_emit(vec![5, "b", lf], __th_1);
                        xa_be_x64_emit(vec![5, "ne", lf], __th_2)
                    }
                };
                let __th_1 = s1;
                let __th_2 = xa_be_x64_emit(vec![4, 11, -1], __th_1);
                let __th_3 = xa_be_x64_emit(vec![7, ldn], __th_2);
                let __th_4 = xa_be_x64_emit(vec![0, lf], __th_3);
                let __th_5 = xa_be_x64_emit(vec![4, 11, 0], __th_4);
                let __th_6 = xa_be_x64_emit(vec![0, ldn], __th_5);
                xa_be_x64_emit(vec![3, 5, al_wrap((tmp0 + off)), 11], __th_6)
            }
        } else {
            xa_be_x64_simd_lane_step(opstr, ety, off, tmp0, tmp1, tmp2, tx, t2, st)
        };
        xa_be_x64_simd_lane_loop(opstr, ety, al_wrap((idx + 1)), lanes, eb, tmp0, tmp1, tmp2, tx, t2, st1)
    }
}

/// Spill vector inputs into tmp0..tmp2, run scalar lane-by-lane emulation, and reload the 128-bit result.
pub fn xa_be_x64_emit_v_lane_op(opstr: Val, d0_xloc: Val, vty: Val, op_a: Val, op_b: Val, op_c: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let vi = xa_be_x64_vec_info(vty);
    let ety = nth(0, vi);
    let lanes = nth(1, vi);
    let eb = nth(2, vi);
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let tmp2 = xa_be_x64_fr_tmp2(fr);
    let bx = if ((!op_b.is_none()) && al_eq(xa_air_v_op_tag(op_b), sym("var"))) {
        xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr))
    } else {
        -1
    };
    let cx = if ((!op_c.is_none()) && al_eq(xa_air_v_op_tag(op_c), sym("var"))) {
        xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_c), loc_map, vmap, fr))
    } else {
        -1
    };
    let tx = xa_be_x64_pick_xmm_temp(vec![bx, cx]);
    let t2 = xa_be_x64_pick_xmm_temp(vec![tx, bx, cx]);
    let is_fl = ((ety == "f64") || (ety == "f32"));
    let s0 = {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![12, 4, 32], __th_1);
        let __th_3 = xa_be_x64_emit(vec![98, 4, 0, tx], __th_2);
        xa_be_x64_emit(vec![98, 4, 16, t2], __th_3)
    };
    let s1 = (if al_truthy(&(is_fl)) { s0 } else { xa_be_x64_emit(vec![18, 0], s0) });
    let s2 = {
        let __th_1 = s1;
        let __th_2 = xa_be_x64_load_op_xmm(op_a, tx, loc_map, vmap, fr, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![98, 5, tmp0, tx], __th_2);
        let __th_4 = xa_be_x64_load_op_xmm(op_b, tx, loc_map, vmap, fr, data_map, __th_3);
        xa_be_x64_emit(vec![98, 5, tmp1, tx], __th_4)
    };
    let s3 = if op_c.is_none() {
        s2
    } else {
        {
            let __th_1 = s2;
            let __th_2 = xa_be_x64_load_op_xmm(op_c, tx, loc_map, vmap, fr, data_map, __th_1);
            xa_be_x64_emit(vec![98, 5, tmp2, tx], __th_2)
        }
    };
    let s4 = xa_be_x64_simd_lane_loop(opstr, ety, 0, lanes, eb, tmp0, tmp1, tmp2, tx, t2, s3);
    let s5 = (if al_truthy(&(is_fl)) { s4 } else { xa_be_x64_emit(vec![19, 0], s4) });
    let s6 = {
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![97, t2, 4, 16], __th_1);
        let __th_3 = xa_be_x64_emit(vec![97, tx, 4, 0], __th_2);
        xa_be_x64_emit(vec![11, 4, 32], __th_3)
    };
    let dx = xa_be_x64_op_xmm_id(d0_xloc);
    if (dx >= 0) {
        xa_be_x64_emit(vec![97, dx, 5, tmp0], s6)
    } else {
        xa_be_x64_mov_xloc(d0_xloc, cons(sym("mem-simd"), tmp0), fr, s6)
    }
}

/// Lower v.add, v.sub, v.mul, v.min, v.max, v.cmpeq, v.cmpgt using native SSE2 when available, else lane emulation.
pub fn xa_be_x64_emit_v_binop(opstr: Val, d0_xloc: Val, args: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let op_a = nth(0, args);
    let op_b = nth(1, args);
    let vty = xa_air_v_op_type(op_a, valtbl);
    let vi = xa_be_x64_vec_info(vty);
    let ety = nth(0, vi);
    let tb = nth(3, vi);
    let opc = (if (tb == 16) { xa_be_x64_v_binop_opc_16(opstr, ety) } else { None });
    if (!opc.is_none()) {
        xa_be_x64_emit_xmm_binop_ex(opc, d0_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st, (if al_truthy(&(xa_be_x64_v_float_p(ety))) { ety } else { "i64" }), None, true)
    } else {
        xa_be_x64_emit_v_lane_op(opstr, d0_xloc, vty, op_a, op_b, None, loc_map, vmap, fr, data_map, st)
    }
}

/// Find an allocated XMM operand, or report that it needs materialization.
pub fn xa_be_x64_op_xmm_reg(op: Val, loc_map: Val, vmap: Val, fr: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr))
    } else {
        -1
    }
}

/// Preserve borrowed XMM/YMM temporaries around VEX ops, using 8-byte movsd when the function has no SIMD.
// local
fn xa_be_x64_fpx_save(xs: Val, off: Val, save: Val, fr: Val, st: Val) -> Val {
    if xs.is_none() {
        st
    } else {
        let simd = xa_be_x64_fr_has_simd(fr);
        let step = (if al_truthy(&(simd)) { 32 } else { 16 });
        let ins = (if al_truthy(&(simd)) { (if al_truthy(&(save)) { vec![128, 4, off, head(xs)] } else { vec![127, head(xs), 4, off] }) } else { (if al_truthy(&(save)) { vec![96, 4, off, head(xs)] } else { vec![95, head(xs), 4, off] }) });
        xa_be_x64_fpx_save(tail(xs), al_wrap((off + step)), save, fr, xa_be_x64_emit(ins, st))
    }
}

/// F16C widens the low four half lanes; a legacy shuffle selects lanes 4..7 without modifying the input.
// local
fn xa_be_x64_f16_widen(vec_p: Val, dst: Val, a: Val, hi: Val, lm: Val, vm: Val, fr: Val, dm: Val, st: Val) -> Val {
    let dx = xa_be_x64_op_xmm_id(dst);
    let r = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(None) });
    let saved = (if ((dx < 0) && (!(al_truthy(&(xa_be_x64_xmm_free_p(fr, r)))))) { vec![r] } else { None });
    let nb = (if al_truthy(&(xa_be_x64_fr_has_simd(fr))) { 32 } else { 16 });
    let s = if al_truthy(&(saved)) {
        {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![12, 4, nb], __th_1);
            xa_be_x64_fpx_save(saved, 0, true, fr, __th_2)
        }
    } else {
        st
    };
    let v = if al_truthy(&(vec_p)) {
        xa_be_x64_load_op_xmm(a, r, lm, vm, fr, dm, s)
    } else {
        {
            let __th_1 = s;
            let __th_2 = xa_be_x64_load_op_gpr(a, 11, lm, vm, fr, None, dm, __th_1);
            let __th_3 = xa_be_x64_emit(vec![31, 11, 65535], __th_2);
            xa_be_x64_emit(vec![79, r, 11], __th_3)
        }
    };
    let o = {
        let __th_1 = (if al_truthy(&(hi)) { xa_be_x64_emit(vec![155, r, r, 238], v) } else { v });
        let __th_2 = xa_be_x64_emit(vec![225, r, r], __th_1);
        xa_be_x64_store_xmm(dst, r, fr, __th_2)
    };
    if al_truthy(&(saved)) {
        let __th_1 = o;
        let __th_2 = xa_be_x64_fpx_save(saved, 0, None, fr, __th_1);
        xa_be_x64_emit(vec![11, 4, nb], __th_2)
    } else {
        o
    }
}

/// Narrow one lane and canonicalize every half NaN in the integer domain, ignoring the converted NaN's sign/payload.
// local
fn xa_be_x64_f16_narrow_s(dst: Val, x: Val, lm: Val, vm: Val, fr: Val, dm: Val, st: Val) -> Val {
    let r = xa_be_x64_pick_xmm_temp(None);
    let saved = (if al_truthy(&(xa_be_x64_xmm_free_p(fr, r))) { None } else { vec![r] });
    let nb = (if al_truthy(&(xa_be_x64_fr_has_simd(fr))) { 32 } else { 16 });
    let nan = xa_be_x64_new_lbl(".Lf16nan_", st);
    let done = xa_be_x64_new_lbl(".Lf16ok_", tail(nan));
    let s0 = if al_truthy(&(saved)) {
        {
            let __th_1 = tail(done);
            let __th_2 = xa_be_x64_emit(vec![12, 4, nb], __th_1);
            xa_be_x64_fpx_save(saved, 0, true, fr, __th_2)
        }
    } else {
        tail(done)
    };
    let s1 = {
        let __th_1 = s0;
        let __th_2 = xa_be_x64_load_op_xmm_typed(x, "f32", r, lm, vm, fr, dm, __th_1);
        let __th_3 = xa_be_x64_emit(vec![80, 11, r], __th_2);
        let __th_4 = xa_be_x64_emit(vec![56, 11, 11], __th_3);
        let __th_5 = xa_be_x64_emit(vec![79, r, 11], __th_4);
        let __th_6 = xa_be_x64_emit(vec![226, r, r, 0], __th_5);
        let __th_7 = xa_be_x64_emit(vec![80, 11, r], __th_6);
        let __th_8 = xa_be_x64_emit(vec![31, 11, 65535], __th_7);
        let __th_9 = xa_be_x64_emit(vec![10, 11, 64512], __th_8);
        let __th_10 = xa_be_x64_emit(vec![5, "a", head(nan)], __th_9);
        let __th_11 = xa_be_x64_emit(vec![10, 11, 32768], __th_10);
        let __th_12 = xa_be_x64_emit(vec![5, "ae", head(done)], __th_11);
        let __th_13 = xa_be_x64_emit(vec![10, 11, 31744], __th_12);
        let __th_14 = xa_be_x64_emit(vec![5, "be", head(done)], __th_13);
        let __th_15 = xa_be_x64_emit(vec![0, head(nan)], __th_14);
        let __th_16 = xa_be_x64_emit(vec![4, 11, 32256], __th_15);
        let __th_17 = xa_be_x64_emit(vec![0, head(done)], __th_16);
        xa_be_x64_store_gpr(dst, 11, __th_17)
    };
    if al_truthy(&(saved)) {
        let __th_1 = s1;
        let __th_2 = xa_be_x64_fpx_save(saved, 0, None, fr, __th_1);
        xa_be_x64_emit(vec![11, 4, nb], __th_2)
    } else {
        s1
    }
}

/// Convert the two halves with RNE and blend in the positive canonical NaN using packed unordered masks.
// local
fn xa_be_x64_f16_narrow_v(dst: Val, lo: Val, hi: Val, lm: Val, vm: Val, fr: Val, dm: Val, st: Val) -> Val {
    let avoid = vec![
        xa_be_x64_op_xmm_id(dst),
        xa_be_x64_v_op_xid(lo, lm, vm, fr),
        xa_be_x64_v_op_xid(hi, lm, vm, fr)
    ];
    let a = xa_be_x64_sdot_temp(avoid);
    let b = xa_be_x64_sdot_temp(cons(a, avoid));
    let m = xa_be_x64_sdot_temp(cons(b, cons(a, avoid)));
    let n = xa_be_x64_sdot_temp(cons(m, cons(b, cons(a, avoid))));
    let xs = vec![a, b, m, n];
    let __th_1 = st;
    let __th_2 = xa_be_x64_emit(vec![12, 4, 128], __th_1);
    let __th_3 = xa_be_x64_fpx_save(xs, 0, true, fr, __th_2);
    let __th_4 = xa_be_x64_load_op_xmm(lo, m, lm, vm, fr, dm, __th_3);
    let __th_5 = xa_be_x64_load_op_xmm(hi, n, lm, vm, fr, dm, __th_4);
    let __th_6 = xa_be_x64_emit(vec![226, a, m, 0], __th_5);
    let __th_7 = xa_be_x64_emit(vec![226, b, n, 0], __th_6);
    let __th_8 = xa_be_x64_emit(vec![85, a, b], __th_7);
    let __th_9 = xa_be_x64_emit(vec![223, m, m, 3], __th_8);
    let __th_10 = xa_be_x64_emit(vec![223, n, n, 3], __th_9);
    let __th_11 = xa_be_x64_emit(vec![222, m, n], __th_10);
    let __th_12 = xa_be_x64_emit(vec![4, 11, 9079395389357981184], __th_11);
    let __th_13 = xa_be_x64_emit(vec![79, b, 11], __th_12);
    let __th_14 = xa_be_x64_emit(vec![85, b, b], __th_13);
    let __th_15 = xa_be_x64_emit(vec![195, b, m], __th_14);
    let __th_16 = xa_be_x64_emit(vec![224, m, a], __th_15);
    let __th_17 = xa_be_x64_emit(vec![83, m, b], __th_16);
    let __th_18 = xa_be_x64_store_xmm(dst, m, fr, __th_17);
    let __th_19 = xa_be_x64_fpx_save(xs, 0, None, fr, __th_18);
    xa_be_x64_emit(vec![11, 4, 128], __th_19)
}

/// Select only the hot, feature-marked FP16 forms; the other arm has already become an ordinary runtime call.
// local
fn xa_be_x64_emit_f16(ins: Val, dst: Val, lm: Val, vm: Val, fr: Val, dm: Val, st: Val) -> Val {
    let op = xa_air_inst_op(ins);
    let args = xa_air_inst_args(ins);
    xa_be_x64_fpx_require(ins, "f16c");
    if (op == "l.f16.widen") {
        xa_be_x64_f16_widen(None, dst, head(args), None, lm, vm, fr, dm, st)
    } else if (op == "l.f16.narrow") {
        xa_be_x64_f16_narrow_s(dst, head(args), lm, vm, fr, dm, st)
    } else if (op == "v.f16.widen") {
        xa_be_x64_f16_widen(true, dst, head(args), (nth(1, args) == vec![sym("imm-i"), 1]), lm, vm, fr, dm, st)
    } else {
        xa_be_x64_f16_narrow_v(dst, head(args), nth(1, args), lm, vm, fr, dm, st)
    }
}

/// Use a negated-product FMA for scalar subtraction so input NaN signs are not changed before propagation.
pub fn xa_be_x64_emit_hw_fma_ex(packed_p: Val, sub_p: Val, ety: Val, dst: Val, op_a: Val, op_b: Val, op_c: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dx = xa_be_x64_op_xmm_id(dst);
    let ax = xa_be_x64_op_xmm_reg(op_a, loc_map, vmap, fr);
    let bx = xa_be_x64_op_xmm_reg(op_b, loc_map, vmap, fr);
    let cx = xa_be_x64_op_xmm_reg(op_c, loc_map, vmap, fr);
    let rd = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(vec![ax, bx, cx]) });
    let forbid = vec![rd, ax, bx, cx];
    let save_a = ((ax < 0) || ((ax == rd) && (!(cx == rd))));
    let ra = (if al_truthy(&(save_a)) { xa_be_x64_pick_xmm_temp(forbid) } else { ax });
    let same_ab = (if al_truthy(&(save_a)) { (op_a == op_b) } else { None });
    let save_b = ((!al_truthy(&(same_ab))) && ((bx < 0) || ((bx == rd) && (!(cx == rd)))));
    let rb = (if al_truthy(&(same_ab)) { ra } else { (if al_truthy(&(save_b)) { xa_be_x64_pick_xmm_temp(cons(ra, forbid)) } else { bx }) });
    let saved = xa_append_fast(
        (if ((dx < 0) && (!(al_truthy(&(xa_be_x64_xmm_free_p(fr, rd)))))) { vec![rd] } else { None }),
        xa_append_fast(
            if (al_truthy(&(save_a)) && (!(al_truthy(&(xa_be_x64_xmm_free_p(fr, ra)))))) {
                vec![ra]
            } else {
                None
            },
            if (al_truthy(&(save_b)) && (!(al_truthy(&(xa_be_x64_xmm_free_p(fr, rb)))))) {
                vec![rb]
            } else {
                None
            }
        )
    );
    let nb = al_wrap((xa_list_len(saved) * (if al_truthy(&(xa_be_x64_fr_has_simd(fr))) { 32 } else { 16 })));
    let s0 = if al_truthy(&(saved)) {
        {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![12, 4, nb], __th_1);
            xa_be_x64_fpx_save(saved, 0, true, fr, __th_2)
        }
    } else {
        st
    };
    let s1 = if al_truthy(&(save_a)) {
        xa_be_x64_load_op_xmm_typed(op_a, ety, ra, loc_map, vmap, fr, data_map, s0)
    } else {
        s0
    };
    let s2 = if al_truthy(&(save_b)) {
        xa_be_x64_load_op_xmm_typed(op_b, ety, rb, loc_map, vmap, fr, data_map, s1)
    } else {
        s1
    };
    let opc = (if al_truthy(&(packed_p)) { (if (ety == "f32") { 125 } else { 110 }) } else { (if al_truthy(&(sub_p)) { (if (ety == "f32") { 216 } else { 215 }) } else { (if (ety == "f32") { 162 } else { 161 }) }) });
    let s3 = {
        let __th_1 = s2;
        let __th_2 = xa_be_x64_load_op_xmm_typed(op_c, ety, rd, loc_map, vmap, fr, data_map, __th_1);
        xa_be_x64_emit(
            (if al_truthy(&(packed_p)) { vec![opc, rd, ra, rb, 0] } else { vec![opc, rd, ra, rb] }),
            __th_2
        )
    };
    let s4 = xa_be_x64_store_xmm(dst, rd, fr, s3);
    if al_truthy(&(saved)) {
        let __th_1 = s4;
        let __th_2 = xa_be_x64_fpx_save(saved, 0, None, fr, __th_1);
        xa_be_x64_emit(vec![11, 4, nb], __th_2)
    } else {
        s4
    }
}

/// Select the feature-marked 128-bit FP FMA or the unchanged integer lane emulation.
pub fn xa_be_x64_emit_v_fma(ins: Val, d0_xloc: Val, args: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let op_a = nth(0, args);
    let op_b = nth(1, args);
    let op_c = nth(2, args);
    let vty = xa_air_v_op_type(op_a, valtbl);
    let vi = xa_be_x64_vec_info(vty);
    let ety = nth(0, vi);
    let lanes = nth(1, vi);
    if (((ety == "f64") && (lanes == 2)) || ((ety == "f32") && (lanes == 4))) {
        xa_be_x64_fpx_require(ins, "fma3");
        xa_be_x64_emit_hw_fma_ex(true, None, ety, d0_xloc, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st)
    } else if al_truthy(&(xa_air_v_float_type_p(ety))) {
        panic!("{}", "x64 FP v.fma has no legal native lowering");
    } else {
        xa_be_x64_emit_v_lane_op("v.fma", d0_xloc, vty, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st)
    }
}

/// Extract the high-byte sign bit of each multi-byte lane from a pmovmskb result into consecutive low bits.
pub fn xa_be_x64_pack_movemask_loop(idx: Val, lanes: Val, eb: Val, rd: Val, tmp0: Val, st: Val) -> Val {
    if (idx >= lanes) {
        st
    } else {
        let st1 = {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![2, 11, 5, tmp0], __th_1);
            let __th_3 = xa_be_x64_emit(vec![35, 11, al_wrap((al_wrap((idx * eb)) + al_wrap((eb - 1))))], __th_2);
            xa_be_x64_emit(vec![31, 11, 1], __th_3)
        };
        xa_be_x64_pack_movemask_loop(al_wrap((idx + 1)), lanes, eb, rd, tmp0, if (idx == 0) {
            xa_be_x64_emit(vec![25, rd, 11], st1)
        } else {
            {
                let __th_1 = st1;
                let __th_2 = xa_be_x64_emit(vec![34, 11, idx], __th_1);
                xa_be_x64_emit(vec![25, rd, 11], __th_2)
            }
        })
    }
}

/// Lower v.movemask via SSE2 `pmovmskb`, masking for sub-16-byte vectors or packing wider-lane sign bits.
pub fn xa_be_x64_emit_v_movemask(d0_xloc: Val, src_op: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let vty = xa_air_v_op_type(src_op, valtbl);
    let vi = xa_be_x64_vec_info(vty);
    let lanes = nth(1, vi);
    let eb = nth(2, vi);
    let dg = xa_be_x64_op_gpr_id(d0_xloc);
    let t0 = (if (dg >= 0) { dg } else { xa_be_x64_pick_gpr_temp(None) });
    let tx = xa_be_x64_pick_xmm_temp(None);
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let s0 = (if (dg < 0) { xa_be_x64_emit(vec![3, 5, tmp1, t0], st) } else { st });
    let s1 = {
        let __th_1 = s0;
        let __th_2 = xa_be_x64_emit(vec![98, 5, tmp0, tx], __th_1);
        let __th_3 = xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(vec![84, t0, tx], __th_3);
        xa_be_x64_emit(vec![97, tx, 5, tmp0], __th_4)
    };
    let s2 = if (eb == 1) {
        {
            let lmask = al_wrap((al_wrap((1 << (lanes & 63))) - 1));
            if (lanes < 16) {
                xa_be_x64_emit(vec![31, t0, lmask], s1)
            } else {
                s1
            }
        }
    } else {
        {
            let __th_1 = s1;
            let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, t0], __th_1);
            let __th_3 = xa_be_x64_emit(vec![4, t0, 0], __th_2);
            xa_be_x64_pack_movemask_loop(0, lanes, eb, t0, tmp0, __th_3)
        }
    };
    let s3 = xa_be_x64_store_gpr(d0_xloc, t0, s2);
    if (dg < 0) {
        xa_be_x64_emit(vec![2, t0, 5, tmp1], s3)
    } else {
        s3
    }
}

/// Emit one horizontal floating-point reduction step (add, mul, or NaN-propagating min/max) on XMM accumulators.
pub fn xa_be_x64_simd_red_float_step(rop: Val, ety: Val, d_x: Val, tx: Val, t2: Val, st: Val) -> Val {
    let s0 = if (ety == "f32") {
        {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![114, t2, 5, d_x], __th_1);
            xa_be_x64_emit(vec![116, t2, t2], __th_2)
        }
    } else {
        xa_be_x64_emit(vec![95, t2, 5, d_x], st)
    };
    if (rop == "mul") {
        xa_be_x64_emit(vec![88, tx, t2], s0)
    } else if ((rop == "min") || (rop == "max")) {
        let lsk_r = xa_be_x64_new_lbl(".Lvrfs_", s0);
        let lsk = head(lsk_r);
        let lcp_r = xa_be_x64_new_lbl(".Lvrfc_", tail(lsk_r));
        let lcp = head(lcp_r);
        let cc = (if (rop == "min") { "ae" } else { "be" });
        let __th_1 = tail(lcp_r);
        let __th_2 = xa_be_x64_emit(vec![91, tx, tx], __th_1);
        let __th_3 = xa_be_x64_emit(vec![5, "b", lsk], __th_2);
        let __th_4 = xa_be_x64_emit(vec![91, t2, t2], __th_3);
        let __th_5 = xa_be_x64_emit(vec![5, "b", lcp], __th_4);
        let __th_6 = xa_be_x64_emit(vec![91, t2, tx], __th_5);
        let __th_7 = xa_be_x64_emit(vec![5, cc, lsk], __th_6);
        let __th_8 = xa_be_x64_emit(vec![0, lcp], __th_7);
        let __th_9 = xa_be_x64_emit(vec![94, tx, t2], __th_8);
        xa_be_x64_emit(vec![0, lsk], __th_9)
    } else {
        xa_be_x64_emit(vec![86, tx, t2], s0)
    }
}

/// Unroll horizontal floating-point vector reduction across lanes 1..N-1.
pub fn xa_be_x64_simd_red_float_loop(rop: Val, ety: Val, idx: Val, lanes: Val, eb: Val, tmp0: Val, tx: Val, t2: Val, st: Val) -> Val {
    if (idx >= lanes) {
        st
    } else {
        xa_be_x64_simd_red_float_loop(rop, ety, al_wrap((idx + 1)), lanes, eb, tmp0, tx, t2, xa_be_x64_simd_red_float_step(rop, ety, al_wrap((tmp0 + al_wrap((idx * eb)))), tx, t2, st))
    }
}

/// Unroll horizontal integer vector reduction (add/mul/and/or/xor/signed min/max) across lanes 1..N-1.
pub fn xa_be_x64_simd_red_int_loop(rop: Val, ety: Val, idx: Val, lanes: Val, eb: Val, tmp0: Val, r_acc: Val, st: Val) -> Val {
    if (idx >= lanes) {
        st
    } else {
        let d_x = al_wrap((tmp0 + al_wrap((idx * eb))));
        let s1 = (if (ety == "i8") { xa_be_x64_emit(vec![38, 11, 5, d_x], st) } else { (if (ety == "i16") { {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![38, 11, 5, d_x], __th_1);
            let __th_3 = xa_be_x64_emit(vec![18, r_acc], __th_2);
            let __th_4 = xa_be_x64_emit(vec![38, r_acc, 5, al_wrap((d_x + 1))], __th_3);
            let __th_5 = xa_be_x64_emit(vec![34, r_acc, 8], __th_4);
            let __th_6 = xa_be_x64_emit(vec![25, 11, r_acc], __th_5);
            xa_be_x64_emit(vec![19, r_acc], __th_6)
        } } else { (if (ety == "i32") { xa_be_x64_emit(vec![135, 11, 5, d_x], st) } else { xa_be_x64_emit(vec![2, 11, 5, d_x], st) }) }) });
        let sh = (if (ety == "i8") { 56 } else { (if (ety == "i16") { 48 } else { (if (ety == "i32") { 32 } else { 0 }) }) });
        let s2 = if (((rop == "min") || (rop == "max")) && (sh > 0)) {
            {
                let __th_1 = s1;
                let __th_2 = xa_be_x64_emit(vec![34, 11, sh], __th_1);
                xa_be_x64_emit(vec![36, 11, sh], __th_2)
            }
        } else {
            s1
        };
        let s3 = (if (rop == "mul") { xa_be_x64_emit(vec![37, r_acc, 11], s2) } else { (if (rop == "and") { xa_be_x64_emit(vec![26, r_acc, 11], s2) } else { (if (rop == "or") { xa_be_x64_emit(vec![25, r_acc, 11], s2) } else { (if (rop == "xor") { xa_be_x64_emit(vec![27, r_acc, 11], s2) } else { (if (rop == "min") { {
            let __th_1 = s2;
            let __th_2 = xa_be_x64_emit(vec![22, 11, r_acc], __th_1);
            xa_be_x64_emit(vec![76, "l", r_acc, 11], __th_2)
        } } else { (if (rop == "max") { {
            let __th_1 = s2;
            let __th_2 = xa_be_x64_emit(vec![22, 11, r_acc], __th_1);
            xa_be_x64_emit(vec![76, "g", r_acc, 11], __th_2)
        } } else { xa_be_x64_emit(vec![23, r_acc, 11], s2) }) }) }) }) }) });
        xa_be_x64_simd_red_int_loop(rop, ety, al_wrap((idx + 1)), lanes, eb, tmp0, r_acc, s3)
    }
}

/// Lower v.reduce by spilling the vector to tmp0 and folding all lanes into a scalar GPR or XMM result.
pub fn xa_be_x64_emit_v_reduce(d0_xloc: Val, args: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let a0 = head(args);
    let has_rop = (pairp(args) && al_eq(xa_air_v_op_tag(a0), sym("imm-sym")));
    let rop = (if al_truthy(&(has_rop)) { string_downcase(xa_air_v_op_arg1(a0)) } else { "add" });
    let rem = (if al_truthy(&(has_rop)) { tail(args) } else { args });
    let has_ty = (pairp(rem) && al_eq(xa_air_v_op_tag(head(rem)), sym("imm-type")));
    let src_op = (if al_truthy(&(has_ty)) { nth(1, rem) } else { head(rem) });
    let vty = xa_air_v_op_type(src_op, valtbl);
    let vi = xa_be_x64_vec_info(vty);
    let ety = nth(0, vi);
    let lanes = nth(1, vi);
    let eb = nth(2, vi);
    let is_fl = ((ety == "f64") || (ety == "f32"));
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let tx = if (xa_be_x64_op_xmm_id(d0_xloc) >= 0) {
        xa_be_x64_op_xmm_id(d0_xloc)
    } else {
        xa_be_x64_pick_xmm_temp(None)
    };
    if al_truthy(&(is_fl)) {
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let t2 = xa_be_x64_pick_xmm_temp(vec![tx]);
        let s0 = (if (dx < 0) { xa_be_x64_emit(vec![98, 5, tmp1, tx], st) } else { st });
        let s1 = {
            let __th_1 = s0;
            let __th_2 = xa_be_x64_emit(vec![12, 4, 16], __th_1);
            let __th_3 = xa_be_x64_emit(vec![98, 4, 0, t2], __th_2);
            let __th_4 = xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_3);
            xa_be_x64_emit(vec![98, 5, tmp0, tx], __th_4)
        };
        let s2 = if (ety == "f32") {
            {
                let __th_1 = s1;
                xa_be_x64_emit(vec![116, tx, tx], __th_1)
            }
        } else {
            s1
        };
        let s3 = xa_be_x64_simd_red_float_loop(rop, ety, 1, lanes, eb, tmp0, tx, t2, s2);
        let s4 = (if (ety == "f32") { xa_be_x64_emit(vec![117, tx, tx], s3) } else { s3 });
        let s5 = {
            let __th_1 = s4;
            let __th_2 = xa_be_x64_emit(vec![97, t2, 4, 0], __th_1);
            let __th_3 = xa_be_x64_emit(vec![11, 4, 16], __th_2);
            xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
        };
        if (dx < 0) {
            xa_be_x64_emit(vec![97, tx, 5, tmp1], s5)
        } else {
            s5
        }
    } else {
        let dg = xa_be_x64_op_gpr_id(d0_xloc);
        let rd = (if (dg >= 0) { dg } else { xa_be_x64_pick_gpr_temp(None) });
        let s0 = (if (dg < 0) { xa_be_x64_emit(vec![3, 5, tmp1, rd], st) } else { st });
        let s1 = {
            let __th_1 = s0;
            let __th_2 = xa_be_x64_emit(vec![12, 4, 16], __th_1);
            let __th_3 = xa_be_x64_emit(vec![98, 4, 0, tx], __th_2);
            let __th_4 = xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_3);
            let __th_5 = xa_be_x64_emit(vec![98, 5, tmp0, tx], __th_4);
            let __th_6 = xa_be_x64_emit(vec![97, tx, 4, 0], __th_5);
            xa_be_x64_emit(vec![11, 4, 16], __th_6)
        };
        let s2 = (if (ety == "i8") { xa_be_x64_emit(vec![38, rd, 5, tmp0], s1) } else { (if (ety == "i16") { {
            let __th_1 = s1;
            let __th_2 = xa_be_x64_emit(vec![38, rd, 5, tmp0], __th_1);
            let __th_3 = xa_be_x64_emit(vec![38, 11, 5, al_wrap((tmp0 + 1))], __th_2);
            let __th_4 = xa_be_x64_emit(vec![34, 11, 8], __th_3);
            xa_be_x64_emit(vec![25, rd, 11], __th_4)
        } } else { (if (ety == "i32") { xa_be_x64_emit(vec![135, rd, 5, tmp0], s1) } else { xa_be_x64_emit(vec![2, rd, 5, tmp0], s1) }) }) });
        let sh = (if (ety == "i8") { 56 } else { (if (ety == "i16") { 48 } else { (if (ety == "i32") { 32 } else { 0 }) }) });
        let s2b = if (((rop == "min") || (rop == "max")) && (sh > 0)) {
            {
                let __th_1 = s2;
                let __th_2 = xa_be_x64_emit(vec![34, rd, sh], __th_1);
                xa_be_x64_emit(vec![36, rd, sh], __th_2)
            }
        } else {
            s2
        };
        let s3 = xa_be_x64_simd_red_int_loop(rop, ety, 1, lanes, eb, tmp0, rd, s2b);
        let s4 = xa_be_x64_wrap_reg_width(rd, ety, true, s3);
        let s5 = xa_be_x64_store_gpr(d0_xloc, rd, s4);
        if (dg < 0) {
            xa_be_x64_emit(vec![2, rd, 5, tmp1], s5)
        } else {
            s5
        }
    }
}

/// Test whether an AIR opcode name is one of the 10 integer comparison ops (l.eq..l.uge).
pub fn xa_be_x64_cmp_op_p(opstr: Val) -> Val {
    let n = opstr.len();
    if ((n < 4) || (n > 5) || (!(al_at(opstr, 0) == 108))) {
        None
    } else {
        match al_at(opstr, 2) {
            101 => {
                (opstr == "l.eq")
            }
            110 => {
                (opstr == "l.ne")
            }
            108 => {
                ((opstr == "l.lt") || (opstr == "l.le"))
            }
            103 => {
                ((opstr == "l.gt") || (opstr == "l.ge"))
            }
            117 => {
                ((opstr == "l.ult") || ((opstr == "l.ule") || ((opstr == "l.ugt") || (opstr == "l.uge"))))
            }
            _ => {
                None
            }
        }
    }
}

/// Map an AIR integer comparison opcode to its x86-64 condition code string (e, ne, l, le, g, ge, b, be, a, ae).
pub fn xa_be_x64_cmp_op_cc(opstr: Val) -> Val {
    if (opstr == "l.eq") {
        "e"
    } else if (opstr == "l.ne") {
        "ne"
    } else if (opstr == "l.lt") {
        "l"
    } else if (opstr == "l.le") {
        "le"
    } else if (opstr == "l.gt") {
        "g"
    } else if (opstr == "l.ge") {
        "ge"
    } else if (opstr == "l.ult") {
        "b"
    } else if (opstr == "l.ule") {
        "be"
    } else if (opstr == "l.ugt") {
        "a"
    } else {
        "ae"
    }
}

/// Return an operand's allocated GPR id if it is a GPR-resident vreg, or -1.
pub fn xa_be_x64_sel_op_gpr(op: Val, loc_map: Val, vmap: Val, fr: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr))
    } else {
        -1
    }
}

/// Check whether a select arm can feed branchless cmovcc (either a constant or a GPR-resident vreg).
pub fn xa_be_x64_sel_arm_ok_p(op: Val, loc_map: Val, vmap: Val, fr: Val) -> Val {
    (
        (!(al_eq(xa_air_v_op_tag(op), sym("var")))) ||
        (xa_be_x64_sel_op_gpr(op, loc_map, vmap, fr) >= 0)
    )
}

/// Check whether materializing a constant operand leaves RFLAGS untouched (avoiding `add` on string tags).
pub fn xa_be_x64_const_flags_safe_p(op: Val) -> Val {
    let tag = xa_air_v_op_tag(op);
    (
        al_eq(tag, sym("imm-nil")) ||
        (
            al_eq(tag, sym("imm-t")) ||
            (
                al_eq(tag, sym("imm-i")) ||
                (
                    al_eq(tag, sym("imm-sym")) ||
                    (al_eq(tag, sym("imm-str")) && (xa_air_v_op_arg1(op).len() == 0))
                )
            )
        )
    )
}

/// Load a select arm (already in a GPR or constant) into a target GPR for branchless cmov setup.
pub fn xa_be_x64_emit_sel_load_gpr(op: Val, reg: Val, gpr_id: Val, data_map: Val, st: Val) -> Val {
    if (gpr_id >= 0) {
        if (reg == gpr_id) {
            st
        } else {
            xa_be_x64_emit(vec![1, reg, gpr_id], st)
        }
    } else {
        xa_be_x64_load_const_reg(op, reg, None, data_map, st)
    }
}

/// Emit the minimal branchless `cmovcc` sequence given RFLAGS set from the select condition and aliasing info.
pub fn xa_be_x64_emit_sel_cmov(dg: Val, op_t: Val, tg: Val, op_f: Val, fg: Val, data_map: Val, st: Val) -> Val {
    if ((dg == tg) && (dg == fg)) {
        st
    } else if (dg == tg) {
        let st1 = (if (fg >= 0) { st } else { xa_be_x64_load_const_reg(op_f, 11, None, data_map, st) });
        xa_be_x64_emit(vec![76, "e", dg, (if (fg >= 0) { fg } else { 11 })], st1)
    } else if (dg == fg) {
        let st1 = (if (tg >= 0) { st } else { xa_be_x64_load_const_reg(op_t, 11, None, data_map, st) });
        xa_be_x64_emit(vec![76, "ne", dg, (if (tg >= 0) { tg } else { 11 })], st1)
    } else {
        let st1 = xa_be_x64_emit_sel_load_gpr(op_f, dg, fg, data_map, st);
        let st2 = (if (tg >= 0) { st1 } else { xa_be_x64_load_const_reg(op_t, 11, None, data_map, st1) });
        xa_be_x64_emit(vec![76, "ne", dg, (if (tg >= 0) { tg } else { 11 })], st2)
    }
}

/// Fallback lowering for l.select using a conditional branch when operands are spilled, XMM, or flag-clobbering.
pub fn xa_be_x64_emit_sel_branch(d0_xloc: Val, op_c: Val, op_t: Val, op_f: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let lf_r = xa_be_x64_new_lbl(".Lself_", st);
    let lf = head(lf_r);
    let ldn_r = xa_be_x64_new_lbl(".Lseldn_", tail(lf_r));
    let ldn = head(ldn_r);
    let __th_1 = tail(ldn_r);
    let __th_2 = xa_be_x64_load_op_gpr(op_c, 11, loc_map, vmap, fr, None, data_map, __th_1);
    let __th_3 = xa_be_x64_emit(vec![28, 11, 11], __th_2);
    let __th_4 = xa_be_x64_emit(vec![5, "e", lf], __th_3);
    let __th_5 = xa_be_x64_move_op_to_xloc(d0_xloc, op_t, loc_map, vmap, fr, None, data_map, __th_4);
    let __th_6 = xa_be_x64_emit(vec![7, ldn], __th_5);
    let __th_7 = xa_be_x64_emit(vec![0, lf], __th_6);
    let __th_8 = xa_be_x64_move_op_to_xloc(d0_xloc, op_f, loc_map, vmap, fr, None, data_map, __th_7);
    xa_be_x64_emit(vec![0, ldn], __th_8)
}

/// Lower l.select: use branchless `test` + `cmovcc` when safe (handling dst==cond/true/false aliases), else branch.
pub fn xa_be_x64_emit_select(d0_xloc: Val, op_c: Val, op_t: Val, op_f: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dg = xa_be_x64_op_gpr_id(d0_xloc);
    if (!((dg >= 0) &&
        al_truthy(&(xa_be_x64_sel_arm_ok_p(op_t, loc_map, vmap, fr))) &&
        al_truthy(&(xa_be_x64_sel_arm_ok_p(op_f, loc_map, vmap, fr))))) {
        xa_be_x64_emit_sel_branch(d0_xloc, op_c, op_t, op_f, loc_map, vmap, fr, data_map, st)
    } else {
        let tg = xa_be_x64_sel_op_gpr(op_t, loc_map, vmap, fr);
        let fg = xa_be_x64_sel_op_gpr(op_f, loc_map, vmap, fr);
        let cg = xa_be_x64_sel_op_gpr(op_c, loc_map, vmap, fr);
        let safe_t = (if (tg >= 0) { true } else { xa_be_x64_const_flags_safe_p(op_t) });
        let safe_f = (if (fg >= 0) { true } else { xa_be_x64_const_flags_safe_p(op_f) });
        if (al_truthy(&(safe_t)) && al_truthy(&(safe_f))) {
            let st1 = if (cg >= 0) {
                xa_be_x64_emit(vec![28, cg, cg], st)
            } else {
                {
                    let __th_1 = st;
                    let __th_2 = xa_be_x64_load_op_gpr(op_c, 11, loc_map, vmap, fr, None, data_map, __th_1);
                    xa_be_x64_emit(vec![28, 11, 11], __th_2)
                }
            };
            xa_be_x64_emit_sel_cmov(dg, op_t, tg, op_f, fg, data_map, st1)
        } else if ((cg >= 0) && (!(cg == dg))) {
            if ((dg == tg) && (dg == fg)) {
                st
            } else if (dg == tg) {
                let st1 = (if (fg >= 0) { st } else { xa_be_x64_load_const_reg(op_f, 11, None, data_map, st) });
                let __th_1 = st1;
                let __th_2 = xa_be_x64_emit(vec![28, cg, cg], __th_1);
                xa_be_x64_emit(vec![76, "e", dg, (if (fg >= 0) { fg } else { 11 })], __th_2)
            } else if (dg == fg) {
                let st1 = (if (tg >= 0) { st } else { xa_be_x64_load_const_reg(op_t, 11, None, data_map, st) });
                let __th_1 = st1;
                let __th_2 = xa_be_x64_emit(vec![28, cg, cg], __th_1);
                xa_be_x64_emit(vec![76, "ne", dg, (if (tg >= 0) { tg } else { 11 })], __th_2)
            } else {
                let st1 = xa_be_x64_emit_sel_load_gpr(op_f, dg, fg, data_map, st);
                let st2 = (if (tg >= 0) { st1 } else { xa_be_x64_load_const_reg(op_t, 11, None, data_map, st1) });
                let __th_1 = st2;
                let __th_2 = xa_be_x64_emit(vec![28, cg, cg], __th_1);
                xa_be_x64_emit(vec![76, "ne", dg, (if (tg >= 0) { tg } else { 11 })], __th_2)
            }
        } else {
            xa_be_x64_emit_sel_branch(d0_xloc, op_c, op_t, op_f, loc_map, vmap, fr, data_map, st)
        }
    }
}

/// Emit unrolled 8-byte load/store pairs (rsi -> rdi via r11) for small constant-length l.memcpy.
pub fn xa_be_x64_emit_memcpy_imm_qwords(off: Val, rem: Val, st: Val) -> Val {
    if (rem < 8) {
        cons(off, st)
    } else {
        xa_be_x64_emit_memcpy_imm_qwords(al_wrap((off + 8)), al_wrap((rem - 8)), {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![2, 11, 6, off], __th_1);
            xa_be_x64_emit(vec![3, 7, off, 11], __th_2)
        })
    }
}

/// Emit unrolled 1-byte load/store pairs for trailing bytes (<4) of a constant-length l.memcpy.
pub fn xa_be_x64_emit_memcpy_imm_bytes(off: Val, rem: Val, st: Val) -> Val {
    if (rem <= 0) {
        st
    } else {
        xa_be_x64_emit_memcpy_imm_bytes(al_wrap((off + 1)), al_wrap((rem - 1)), {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![38, 11, 6, off], __th_1);
            xa_be_x64_emit(vec![39, 7, off, 11], __th_2)
        })
    }
}

/// Emit a load-all-before-store copy for constant l.memcpy <= 32B (using only rdi/rsi/rdx/rcx/r11 already
/// clobbered by l.memcpy for overlap consistency), and unrolled 8B/4B/1B chunks for 33..64B.
pub fn xa_be_x64_emit_memcpy_imm(off: Val, rem: Val, st: Val) -> Val {
    if (rem <= 0) {
        st
    } else if (rem == 1) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![38, 11, 6, off], __th_1);
        xa_be_x64_emit(vec![39, 7, off, 11], __th_2)
    } else if (rem <= 3) {
        let s1 = {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![38, 11, 6, off], __th_1);
            xa_be_x64_emit(vec![38, 1, 6, al_wrap((off + 1))], __th_2)
        };
        if (rem == 2) {
            let __th_1 = s1;
            let __th_2 = xa_be_x64_emit(vec![39, 7, off, 11], __th_1);
            xa_be_x64_emit(vec![39, 7, al_wrap((off + 1)), 1], __th_2)
        } else {
            let __th_1 = s1;
            let __th_2 = xa_be_x64_emit(vec![38, 2, 6, al_wrap((off + 2))], __th_1);
            let __th_3 = xa_be_x64_emit(vec![39, 7, off, 11], __th_2);
            let __th_4 = xa_be_x64_emit(vec![39, 7, al_wrap((off + 1)), 1], __th_3);
            xa_be_x64_emit(vec![39, 7, al_wrap((off + 2)), 2], __th_4)
        }
    } else if (rem == 4) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![135, 11, 6, off], __th_1);
        xa_be_x64_emit(vec![136, 7, off, 11], __th_2)
    } else if (rem <= 7) {
        let t4 = al_wrap((off + al_wrap((rem - 4))));
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![135, 11, 6, off], __th_1);
        let __th_3 = xa_be_x64_emit(vec![135, 1, 6, t4], __th_2);
        let __th_4 = xa_be_x64_emit(vec![136, 7, off, 11], __th_3);
        xa_be_x64_emit(vec![136, 7, t4, 1], __th_4)
    } else if (rem == 8) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![2, 11, 6, off], __th_1);
        xa_be_x64_emit(vec![3, 7, off, 11], __th_2)
    } else if (rem <= 16) {
        let t8 = al_wrap((off + al_wrap((rem - 8))));
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![2, 11, 6, off], __th_1);
        let __th_3 = xa_be_x64_emit(vec![2, 1, 6, t8], __th_2);
        let __th_4 = xa_be_x64_emit(vec![3, 7, off, 11], __th_3);
        xa_be_x64_emit(vec![3, 7, t8, 1], __th_4)
    } else if (rem <= 24) {
        let t8 = al_wrap((off + al_wrap((rem - 8))));
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![2, 11, 6, off], __th_1);
        let __th_3 = xa_be_x64_emit(vec![2, 1, 6, al_wrap((off + 8))], __th_2);
        let __th_4 = xa_be_x64_emit(vec![2, 2, 6, t8], __th_3);
        let __th_5 = xa_be_x64_emit(vec![3, 7, off, 11], __th_4);
        let __th_6 = xa_be_x64_emit(vec![3, 7, al_wrap((off + 8)), 1], __th_5);
        xa_be_x64_emit(vec![3, 7, t8, 2], __th_6)
    } else if (rem <= 32) {
        let t8 = al_wrap((off + al_wrap((rem - 8))));
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![2, 11, 6, off], __th_1);
        let __th_3 = xa_be_x64_emit(vec![2, 1, 6, al_wrap((off + 8))], __th_2);
        let __th_4 = xa_be_x64_emit(vec![2, 2, 6, al_wrap((off + 16))], __th_3);
        let __th_5 = xa_be_x64_emit(vec![2, 6, 6, t8], __th_4);
        let __th_6 = xa_be_x64_emit(vec![3, 7, off, 11], __th_5);
        let __th_7 = xa_be_x64_emit(vec![3, 7, al_wrap((off + 8)), 1], __th_6);
        let __th_8 = xa_be_x64_emit(vec![3, 7, al_wrap((off + 16)), 2], __th_7);
        xa_be_x64_emit(vec![3, 7, t8, 6], __th_8)
    } else {
        let qr = xa_be_x64_emit_memcpy_imm_qwords(off, rem, st);
        let off1 = head(qr);
        let st1 = tail(qr);
        let rem1 = (rem & 7);
        let has4 = (rem1 >= 4);
        let st2 = if al_truthy(&(has4)) {
            {
                let __th_1 = st1;
                let __th_2 = xa_be_x64_emit(vec![135, 11, 6, off1], __th_1);
                xa_be_x64_emit(vec![136, 7, off1, 11], __th_2)
            }
        } else {
            st1
        };
        xa_be_x64_emit_memcpy_imm_bytes((if al_truthy(&(has4)) { al_wrap((off1 + 4)) } else { off1 }), (if al_truthy(&(has4)) { al_wrap((rem1 - 4)) } else { rem1 }), st2)
    }
}

/// XMM register id of a vector var operand, or -1 (a spilled vreg or a constant).
pub fn xa_be_x64_v_op_xid(op: Val, loc_map: Val, vmap: Val, fr: Val) -> Val {
    if (pairp(op) && al_eq(xa_air_v_op_tag(op), sym("var"))) {
        xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr))
    } else {
        -1
    }
}

/// Byte width of an AIR vector type, or 0 for a non-vector type.
pub fn xa_be_x64_v_bytes(vty: Val) -> Val {
    if (pairp(vty) && al_eq(head(vty), sym("vec"))) {
        nth(3, xa_be_x64_vec_info(vty))
    } else {
        0
    }
}

/// Opcode of a register-resident vector binop: 3-operand VEX for 32-byte vectors (AVX/AVX2; the bitwise `v.or` /
/// integer-lane `v.xor` are vpor / vpxor for every lane width) and 2-address SSE2/SSE for 16-byte vectors; nil for a
/// lane type without a native form (the lane-emulation lowering handles it).
pub fn xa_be_x64_v_binop_opc(opstr: Val, ety: Val, tb: Val) -> Val {
    if (tb == 32) {
        if (opstr == "v.add") {
            if (ety == "f64") {
                108
            } else if (ety == "f32") {
                123
            } else if (ety == "i32") {
                129
            } else if (ety == "i64") {
                172
            } else {
                None
            }
        } else if (opstr == "v.sub") {
            if (ety == "f64") {
                212
            } else {
                None
            }
        } else if (opstr == "v.mul") {
            if (ety == "f64") {
                109
            } else if (ety == "f32") {
                124
            } else if (ety == "i32") {
                130
            } else {
                None
            }
        } else if (opstr == "v.div") {
            if (ety == "f64") {
                213
            } else {
                None
            }
        } else if (opstr == "v.cmpeq") {
            if (ety == "i8") {
                131
            } else if (ety == "f64") {
                sym("vcmpeqpd")
            } else {
                None
            }
        } else if (opstr == "v.cmpgt") {
            if (ety == "i8") {
                sym("vpcmpgtb")
            } else if (ety == "i32") {
                sym("vpcmpgtd")
            } else if (ety == "f64") {
                sym("vcmpgtpd")
            } else {
                None
            }
        } else if (opstr == "v.or") {
            174
        } else if (opstr == "v.xor") {
            if al_truthy(&(xa_be_x64_v_float_p(ety))) {
                None
            } else {
                113
            }
        } else {
            None
        }
    } else if (tb == 16) {
        xa_be_x64_v_binop_opc_16(opstr, ety)
    } else {
        None
    }
}

/// Register-resident vector binop: 32-byte forms are 3-operand VEX; 16-byte forms are 2-address SSE, computing
/// `a op b` in place when dst = a, after a register copy when dst is distinct, and commuted for integer lanes or the
/// bitwise `v.or` when dst = b (float arithmetic keeps the `a op b` operand order, so NaN-payload selection matches
/// the scalar path).
pub fn xa_be_x64_v_fast_binop(opstr: Val, args: Val, d0_xloc: Val, d0_ty: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, st: Val) -> Val {
    let op_a = nth(0, args);
    let op_b = nth(1, args);
    let vty = xa_air_v_op_type(op_a, valtbl);
    let vi = xa_be_x64_vec_info(vty);
    let ety = nth(0, vi);
    let tb = xa_be_x64_v_bytes(vty);
    let opc = xa_be_x64_v_binop_opc(opstr, ety, tb);
    let dx = xa_be_x64_op_xmm_id(d0_xloc);
    let ax = xa_be_x64_v_op_xid(op_a, loc_map, vmap, fr);
    let bx = xa_be_x64_v_op_xid(op_b, loc_map, vmap, fr);
    if ((dx < 0) || (ax < 0) || (bx < 0)) {
        None
    } else if ((tb == 16) && (ety == "i32") && (opstr == "v.mul")) {
        xa_be_x64_v_fast_i32_mul(dx, ax, bx, fr, st)
    } else if ((tb == 16) && (ety == "i32") && ((opstr == "v.min") || (opstr == "v.max"))) {
        xa_be_x64_v_fast_i32_minmax((opstr == "v.min"), dx, ax, bx, fr, st)
    } else if opc.is_none() {
        None
    } else if (tb == 32) {
        if al_eq(opc, sym("vpcmpgtb")) {
            xa_be_x64_emit(vec![46, xa_be_x64_vpcmpgtb_q64(dx, ax, bx)], st)
        } else if al_eq(opc, sym("vpcmpgtd")) {
            xa_be_x64_emit(vec![46, xa_be_x64_vpcmpgtd_q64(dx, ax, bx)], st)
        } else if al_eq(opc, sym("vcmpeqpd")) {
            xa_be_x64_emit(vec![46, xa_be_x64_vcmppd_q64(dx, ax, bx, 0)], st)
        } else if al_eq(opc, sym("vcmpgtpd")) {
            xa_be_x64_emit(vec![46, xa_be_x64_vcmppd_q64(dx, bx, ax, 1)], st)
        } else {
            xa_be_x64_emit(vec![opc, dx, ax, bx], st)
        }
    } else if (dx == ax) {
        xa_be_x64_emit(vec![opc, dx, bx], st)
    } else if (!(dx == bx)) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![152, dx, ax], __th_1);
        xa_be_x64_emit(vec![opc, dx, bx], __th_2)
    } else if ((opstr == "v.cmpgt") ||
        (opstr == "v.sub") ||
        (opstr == "v.min") ||
        (opstr == "v.max") ||
        (al_truthy(&(xa_be_x64_v_float_p(ety))) &&
            (!((opstr == "v.or") || (opstr == "v.and") || (opstr == "v.xor"))))) {
        None
    } else {
        xa_be_x64_emit(vec![opc, dx, ax], st)
    }
}

/// Whether a vector lane element type is floating point.
pub fn xa_be_x64_v_float_p(ety: Val) -> Val {
    ((ety == "f64") || (ety == "f32"))
}

/// Register-resident 32-byte `v.fma` (dst = a*b + c) as `vfmadd231` accumulating into the addend's register: the RA
/// ties dst to c, otherwise c is first copied into a distinct dst. The 231 form keeps the operand order of the
/// reference kernels (and of their NaN-payload selection). When the RA gives dst a dying multiplicand's register
/// instead (c stays live), `vfmadd213` computes the same single-rounding a*b + c in place.
pub fn xa_be_x64_v_fast_fma(args: Val, d0_xloc: Val, d0_ty: Val, loc_map: Val, vmap: Val, fr: Val, st: Val) -> Val {
    let vi = xa_be_x64_vec_info(d0_ty);
    let ety = nth(0, vi);
    let tb = nth(3, vi);
    let opc = if (tb == 32) {
        (if (ety == "f64") { 110 } else { (if (ety == "f32") { 125 } else { None }) })
    } else {
        None
    };
    let opc213 = (if (ety == "f64") { 175 } else { 176 });
    let dx = xa_be_x64_op_xmm_id(d0_xloc);
    let ax = xa_be_x64_v_op_xid(nth(0, args), loc_map, vmap, fr);
    let bx = xa_be_x64_v_op_xid(nth(1, args), loc_map, vmap, fr);
    let cx = xa_be_x64_v_op_xid(nth(2, args), loc_map, vmap, fr);
    if (opc.is_none() || (dx < 0) || (ax < 0) || (bx < 0) || (cx < 0)) {
        None
    } else if (dx == cx) {
        xa_be_x64_emit(vec![opc, dx, ax, bx], st)
    } else if (dx == ax) {
        xa_be_x64_emit(vec![opc213, dx, bx, cx], st)
    } else if (dx == bx) {
        xa_be_x64_emit(vec![opc213, dx, ax, cx], st)
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![164, dx, cx], __th_1);
        xa_be_x64_emit(vec![opc, dx, ax, bx], __th_2)
    }
}

/// Register-resident `v.broadcast`: a zero splat is the xor idiom; 32-byte f64/f32/i8 splats are AVX2
/// vbroadcastsd/vbroadcastss/vpbroadcastb from a register (a spilled f64/f32 scalar is first loaded into the
/// destination register itself) and 32-byte i32/i64 splats `movq xmm, gpr` (a spilled scalar or literal through r11)
/// then vbroadcastss/vbroadcastsd, which copy the low lane bits unchanged; a 16-byte i8 splat multiplies the low byte by
/// 0x01010101 in r11 and pshufd-replicates the dword; a 16-byte f64 splat is unpcklpd. Other forms return nil
/// (xa-be-x64-wide-bcast-bad-p mirrors the 32-byte cases).
pub fn xa_be_x64_v_fast_broadcast(src_op: Val, d0_xloc: Val, d0_ty: Val, loc_map: Val, vmap: Val, fr: Val, st: Val) -> Val {
    let vi = xa_be_x64_vec_info(d0_ty);
    let ety = nth(0, vi);
    let tb = nth(3, vi);
    let dx = xa_be_x64_op_xmm_id(d0_xloc);
    let tag = xa_air_v_op_tag(src_op);
    let zero_p = (
        (al_eq(tag, sym("imm-i")) && (xa_air_v_op_arg1(src_op) == 0)) ||
        (al_eq(tag, sym("imm-f")) && (xa_air_v_op_arg1(src_op) == "0.0"))
    );
    if (dx < 0) {
        None
    } else if al_truthy(&(zero_p)) {
        if (tb == 32) {
            xa_be_x64_emit(vec![113, dx, dx, dx], st)
        } else if (tb == 16) {
            xa_be_x64_emit(vec![168, dx, dx], st)
        } else {
            None
        }
    } else if ((tb == 32) && ((ety == "f64") || (ety == "f32"))) {
        let sx = xa_be_x64_v_op_xid(src_op, loc_map, vmap, fr);
        let opc = (if (ety == "f64") { 165 } else { 166 });
        let sl = if al_eq(tag, sym("var")) {
            xa_be_x64_vreg_loc(xa_air_v_op_arg1(src_op), loc_map, vmap, fr)
        } else {
            None
        };
        if (sx >= 0) {
            xa_be_x64_emit(vec![opc, dx, sx], st)
        } else if ((ety == "f64") && pairp(sl) && al_eq(head(sl), sym("mem"))) {
            xa_be_x64_emit(vec![111, dx, 5, tail(sl)], st)
        } else if al_eq(tag, sym("var")) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_xmm(src_op, dx, loc_map, vmap, fr, None, __th_1);
            xa_be_x64_emit(vec![opc, dx, dx], __th_2)
        } else if ((ety == "f64") && al_eq(tag, sym("imm-f"))) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_xmm(src_op, dx, loc_map, vmap, fr, None, __th_1);
            xa_be_x64_emit(vec![opc, dx, dx], __th_2)
        } else {
            None
        }
    } else if ((tb == 32) && (ety == "i8")) {
        let sg = xa_be_x64_sel_op_gpr(src_op, loc_map, vmap, fr);
        if (sg < 0) {
            None
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![79, dx, sg], __th_1);
            xa_be_x64_emit(vec![133, dx, dx], __th_2)
        }
    } else if ((tb == 32) && ((ety == "i32") || (ety == "i64"))) {
        let sg = xa_be_x64_sel_op_gpr(src_op, loc_map, vmap, fr);
        let bop = (if (ety == "i32") { 166 } else { 165 });
        if (sg >= 0) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![79, dx, sg], __th_1);
            xa_be_x64_emit(vec![bop, dx, dx], __th_2)
        } else if (al_eq(tag, sym("var")) || al_eq(tag, sym("imm-i"))) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(src_op, 11, loc_map, vmap, fr, None, None, __th_1);
            let __th_3 = xa_be_x64_emit(vec![79, dx, 11], __th_2);
            xa_be_x64_emit(vec![bop, dx, dx], __th_3)
        } else {
            None
        }
    } else if (tb == 16) {
        xa_be_x64_v_fast_broadcast_16(ety, src_op, dx, loc_map, vmap, fr, st)
    } else {
        None
    }
}

/// Register-resident SIMD lowering (the hot path of the runtime vector kernels): vector operands in XMM/YMM
/// registers and addresses as a base GPR plus an i32 immediate or a GPR offset, so each v.* op is one or two
/// instructions with no stack staging. Returns nil when an operand is spilled or a form has no native encoding;
/// the caller then uses the memory-staged 128-bit lowering, and fails closed for 256-bit vectors.
pub fn xa_be_x64_emit_v_fast(opstr: Val, args: Val, d0_xloc: Val, d0_ty: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
    if (opstr == "v.load") {
        let vi = xa_be_x64_vec_info(d0_ty);
        let fl = xa_be_x64_v_float_p(nth(0, vi));
        let tb = nth(3, vi);
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let opc = (if (tb == 32) { (if al_truthy(&(fl)) { 106 } else { 127 }) } else { (if (tb == 16) { (if al_truthy(&(fl)) { 97 } else { 81 }) } else { None }) });
        if (opc.is_none() || (dx < 0)) {
            None
        } else {
            let ad = xa_be_x64_v_mem_addr(nth(0, rem), nth(1, rem), tail(tail(rem)), loc_map, vmap, fr, st);
            xa_be_x64_v_mem_emit(ad, opc, dx, xa_be_x64_v_kind(tb, fl), None)
        }
    } else if (opstr == "v.store") {
        let vty = if al_truthy(&(has_ty)) {
            xa_air_v_op_arg1(head(args))
        } else {
            xa_air_v_op_type(nth(2, rem), valtbl)
        };
        let vi = xa_be_x64_vec_info(vty);
        let fl = xa_be_x64_v_float_p(nth(0, vi));
        let tb = xa_be_x64_v_bytes(vty);
        let sx = xa_be_x64_v_op_xid(nth(2, rem), loc_map, vmap, fr);
        let opc = (if (tb == 32) { (if al_truthy(&(fl)) { 107 } else { 128 }) } else { (if (tb == 16) { (if al_truthy(&(fl)) { 98 } else { 151 }) } else { None }) });
        if (opc.is_none() || (sx < 0)) {
            None
        } else {
            let ad = xa_be_x64_v_mem_addr(nth(0, rem), nth(1, rem), tail(tail(tail(rem))), loc_map, vmap, fr, st);
            xa_be_x64_v_mem_emit(ad, opc, sx, xa_be_x64_v_kind(tb, fl), true)
        }
    } else if ((opstr == "v.add") ||
        (opstr == "v.sub") ||
        (opstr == "v.mul") ||
        (opstr == "v.min") ||
        (opstr == "v.max") ||
        (opstr == "v.cmpeq") ||
        (opstr == "v.cmpgt") ||
        (opstr == "v.or") ||
        (opstr == "v.and") ||
        (opstr == "v.xor") ||
        (opstr == "v.div")) {
        xa_be_x64_v_fast_binop(opstr, args, d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, st)
    } else if (opstr == "v.sqrt") {
        xa_be_x64_v_fast_sqrt(head(rem), d0_xloc, d0_ty, loc_map, vmap, fr, st)
    } else if (opstr == "v.fma") {
        xa_be_x64_v_fast_fma(args, d0_xloc, d0_ty, loc_map, vmap, fr, st)
    } else if (opstr == "v.broadcast") {
        xa_be_x64_v_fast_broadcast(head(rem), d0_xloc, d0_ty, loc_map, vmap, fr, st)
    } else if (opstr == "v.movemask") {
        let src_op = head(rem);
        let sty = xa_air_v_op_type(src_op, valtbl);
        let ety = nth(0, xa_be_x64_vec_info(sty));
        let tb = xa_be_x64_v_bytes(sty);
        let sx = xa_be_x64_v_op_xid(src_op, loc_map, vmap, fr);
        let opc = (if ((ety == "i8") && (tb == 32)) { 132 } else { (if ((ety == "i8") && (tb == 16)) { 84 } else { (if ((ety == "i32") && (tb == 32)) { sym("vmovmskps") } else { (if ((ety == "f64") && (tb == 32)) { sym("vmovmskpd") } else { None }) }) }) });
        let dg = xa_be_x64_op_gpr_id(d0_xloc);
        if (opc.is_none() || (sx < 0)) {
            None
        } else if al_eq(opc, sym("vmovmskps")) {
            if (dg >= 0) {
                xa_be_x64_emit(vec![46, xa_be_x64_vmovmskps_q64(dg, sx)], st)
            } else {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![46, xa_be_x64_vmovmskps_q64(11, sx)], __th_1);
                xa_be_x64_store_gpr(d0_xloc, 11, __th_2)
            }
        } else if al_eq(opc, sym("vmovmskpd")) {
            if (dg >= 0) {
                xa_be_x64_emit(vec![46, xa_be_x64_vmovmskpd_q64(dg, sx)], st)
            } else {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![46, xa_be_x64_vmovmskpd_q64(11, sx)], __th_1);
                xa_be_x64_store_gpr(d0_xloc, 11, __th_2)
            }
        } else if (dg >= 0) {
            xa_be_x64_emit(vec![opc, dg, sx], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![opc, 11, sx], __th_1);
            xa_be_x64_store_gpr(d0_xloc, 11, __th_2)
        }
    } else if (opstr == "v.widen") {
        let tb = xa_be_x64_v_bytes(d0_ty);
        let ety = nth(0, xa_be_x64_vec_info(d0_ty));
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let sx = xa_be_x64_v_op_xid(head(rem), loc_map, vmap, fr);
        if ((tb == 32) && (dx >= 0) && (sx >= 0)) {
            xa_be_x64_emit(vec![(if (ety == "f64") { 167 } else { 173 }), dx, sx], st)
        } else {
            None
        }
    } else if (opstr == "v.zeroupper") {
        xa_be_x64_emit(vec![105], st)
    } else if (opstr == "v.extract") {
        xa_be_x64_v_fast_extract(head(rem), xa_air_v_op_arg1(nth(1, rem)), d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, st)
    } else {
        None
    }
}

/// Register-resident `v.extract`: the high 16-byte half of a 32-byte vector is vextractf128 (the low half is the
/// register itself, copied with a VEX move); f64 lane k is half k/2 then unpckhpd for odd k; f32 lane k is half k/4
/// then pshufd. Copies of 16-byte sources stay legacy-SSE (valid on SSE2-only hosts). Other forms return nil.
pub fn xa_be_x64_v_fast_extract(src_op: Val, k: Val, d0_xloc: Val, d0_ty: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, st: Val) -> Val {
    let sty = xa_air_v_op_type(src_op, valtbl);
    let sb = xa_be_x64_v_bytes(sty);
    let ety = nth(0, xa_be_x64_vec_info(sty));
    let sx = xa_be_x64_v_op_xid(src_op, loc_map, vmap, fr);
    let dx = xa_be_x64_op_xmm_id(d0_xloc);
    let copy_op = (if (sb == 32) { 164 } else { 152 });
    if ((sx < 0) || (dx < 0) || (!numberp(k))) {
        None
    } else if (pairp(d0_ty) && al_eq(head(d0_ty), sym("vec"))) {
        if (!((xa_be_x64_v_bytes(d0_ty) == 16) && (sb == 32))) {
            None
        } else if (k == 0) {
            if (dx == sx) {
                st
            } else {
                xa_be_x64_emit(vec![164, dx, sx], st)
            }
        } else if (k == 1) {
            xa_be_x64_emit(vec![112, dx, sx, 1], st)
        } else {
            None
        }
    } else if (ety == "f64") {
        let hi_p = ((sb == 32) && (k >= 2));
        let s1 = (if al_truthy(&(hi_p)) { xa_be_x64_emit(vec![112, dx, sx, 1], st) } else { (if (dx == sx) { st } else { xa_be_x64_emit(vec![copy_op, dx, sx], st) }) });
        if ((k & 1) == 1) {
            xa_be_x64_emit(vec![102, dx, dx], s1)
        } else {
            s1
        }
    } else if (ety == "f32") {
        let hi_p = ((sb == 32) && (k >= 4));
        let s1 = (if al_truthy(&(hi_p)) { xa_be_x64_emit(vec![112, dx, sx, 1], st) } else { st });
        let src = (if al_truthy(&(hi_p)) { dx } else { sx });
        let kk = (k & 3);
        if (!(kk == 0)) {
            xa_be_x64_emit(vec![155, dx, src, kk], s1)
        } else if (dx == src) {
            s1
        } else {
            xa_be_x64_emit(vec![copy_op, dx, src], s1)
        }
    } else {
        None
    }
}

/// Whether a SIMD instruction touches a 32-byte vector (its result, stored value or movemask source), whose only
/// lowering is the register-resident fast path: the 16-byte memory-staged paths would silently truncate it.
pub fn xa_be_x64_v_wide_inst_p(opstr: Val, args: Val, d0_ty: Val, valtbl: Val) -> Val {
    al_or(xa_be_x64_wide_ty_p(d0_ty), || xa_be_x64_wide_ops_p(args, valtbl))
}

/// Memory-staged `v.extract` from a source of at most 16 bytes in any location (spilled vector, integer lane, 16-byte
/// sub-vector): the source is staged into tmp0 through a saved XMM temp; a float lane or a 4/8/16-byte sub-vector is
/// loaded from tmp0 into the destination through that temp, an integer lane loads 8 bytes into r11 and is
/// sign-extended from its width (the AArch64 lowering's convention). 256-bit sources never get here (fail closed).
pub fn xa_be_x64_emit_v_extract_mem(src_op: Val, k: Val, d0_xloc: Val, d0_ty: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let sty = xa_air_v_op_type(src_op, valtbl);
    let svi = xa_be_x64_vec_info(sty);
    let ety = nth(0, svi);
    let eb = nth(2, svi);
    let vec_p = (pairp(d0_ty) && al_eq(head(d0_ty), sym("vec")));
    let db = (if al_truthy(&(vec_p)) { xa_be_x64_v_bytes(d0_ty) } else { eb });
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let off = al_wrap((tmp0 + al_wrap((k * db))));
    let dx = xa_be_x64_op_xmm_id(d0_xloc);
    let tx = xa_be_x64_pick_xmm_temp((if (dx >= 0) { vec![dx] } else { None }));
    let s0 = {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![12, 4, 16], __th_1);
        let __th_3 = xa_be_x64_emit(vec![98, 4, 0, tx], __th_2);
        let __th_4 = xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_3);
        xa_be_x64_emit(vec![98, 5, tmp0, tx], __th_4)
    };
    let s1 = if (al_truthy(&(vec_p)) || al_truthy(&(xa_be_x64_v_float_p(ety)))) {
        {
            let ld = (if (db == 16) { 97 } else { (if (db == 8) { 95 } else { (if (db == 4) { 114 } else { panic!("{}", concat("x64 SIMD: v.extract of a ", concat(db.to_string(), "-byte part is unsupported"))) }) }) });
            let __th_1 = s0;
            let __th_2 = xa_be_x64_emit(vec![ld, tx, 5, off], __th_1);
            xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_2)
        }
    } else {
        {
            let sh = al_wrap((64 - al_wrap((8 * eb))));
            let s2 = xa_be_x64_emit(vec![2, 11, 5, off], s0);
            let s3 = if (sh > 0) {
                {
                    let __th_1 = s2;
                    let __th_2 = xa_be_x64_emit(vec![34, 11, sh], __th_1);
                    xa_be_x64_emit(vec![36, 11, sh], __th_2)
                }
            } else {
                s2
            };
            xa_be_x64_store_gpr(d0_xloc, 11, s3)
        }
    };
    let __th_1 = s1;
    let __th_2 = xa_be_x64_emit(vec![97, tx, 4, 0], __th_1);
    xa_be_x64_emit(vec![11, 4, 16], __th_2)
}

/// Memory-staged `v.widen` into a destination of at most 16 bytes (f32 lanes to f64, i32 lanes to i64, sign-extended)
/// for operands in any location: the source is staged into tmp0 through a saved XMM temp, each low lane is
/// converted into tmp1 (cvtss2sd, or an r11 shl/sar sign extension), and tmp1 is stored to the destination.
pub fn xa_be_x64_emit_v_widen_mem(src_op: Val, d0_xloc: Val, d0_ty: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let vi = xa_be_x64_vec_info(d0_ty);
    let lanes = nth(1, vi);
    let fl_p = (nth(0, vi) == "f64");
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let dx = xa_be_x64_op_xmm_id(d0_xloc);
    let tx = xa_be_x64_pick_xmm_temp((if (dx >= 0) { vec![dx] } else { None }));
    let __th_1 = {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![12, 4, 16], __th_1);
        let __th_3 = xa_be_x64_emit(vec![98, 4, 0, tx], __th_2);
        let __th_4 = xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_3);
        xa_be_x64_emit(vec![98, 5, tmp0, tx], __th_4)
    };
    let __th_2 = xa_be_x64_emit_v_widen_lanes(0, lanes, fl_p, tmp0, tmp1, tx, __th_1);
    let __th_3 = xa_be_x64_emit(vec![97, tx, 5, tmp1], __th_2);
    let __th_4 = xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3);
    let __th_5 = xa_be_x64_emit(vec![97, tx, 4, 0], __th_4);
    xa_be_x64_emit(vec![11, 4, 16], __th_5)
}

/// Converts staged lanes k..lanes-1 of `xa-be-x64-emit-v-widen-mem` (4-byte sources in tmp0, 8-byte results in tmp1).
pub fn xa_be_x64_emit_v_widen_lanes(k: Val, lanes: Val, fl_p: Val, tmp0: Val, tmp1: Val, tx: Val, st: Val) -> Val {
    if (k >= lanes) {
        st
    } else {
        xa_be_x64_emit_v_widen_lanes(al_wrap((k + 1)), lanes, fl_p, tmp0, tmp1, tx, if al_truthy(&(fl_p)) {
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![114, tx, 5, al_wrap((tmp0 + al_wrap((4 * k))))], __th_1);
                let __th_3 = xa_be_x64_emit(vec![116, tx, tx], __th_2);
                xa_be_x64_emit(vec![96, 5, al_wrap((tmp1 + al_wrap((8 * k)))), tx], __th_3)
            }
        } else {
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![2, 11, 5, al_wrap((tmp0 + al_wrap((4 * k))))], __th_1);
                let __th_3 = xa_be_x64_emit(vec![34, 11, 32], __th_2);
                let __th_4 = xa_be_x64_emit(vec![36, 11, 32], __th_3);
                xa_be_x64_emit(vec![3, 5, al_wrap((tmp1 + al_wrap((8 * k)))), 11], __th_4)
            }
        })
    }
}

/// Whether an AIR type is a vector wider than 16 bytes (a 256-bit AVX value).
pub fn xa_be_x64_wide_ty_p(ty: Val) -> Val {
    (xa_be_x64_v_bytes(ty) > 16)
}

/// Whether any operand is a 256-bit vector: an `imm-type` payload, or a variable whose declared type is one.
pub fn xa_be_x64_wide_ops_p(ops: Val, valtbl: Val) -> Val {
    if (!pairp(ops)) {
        None
    } else if al_truthy(&({
        let op = head(ops);
        if pairp(op) {
            al_or(
                if al_eq(xa_air_v_op_tag(op), sym("imm-type")) {
                    xa_be_x64_wide_ty_p(xa_air_v_op_arg1(op))
                } else {
                    None
                },
                || if al_eq(xa_air_v_op_tag(op), sym("var")) {
                    xa_be_x64_wide_ty_p(xa_air_v_op_type(op, valtbl))
                } else {
                    None
                }
            )
        } else {
            None
        }
    })) {
        true
    } else {
        xa_be_x64_wide_ops_p(tail(ops), valtbl)
    }
}

/// Whether any parameter entry has a 256-bit vector type.
pub fn xa_be_x64_wide_params_p(ps: Val) -> Val {
    if (!pairp(ps)) {
        None
    } else if al_truthy(&(xa_be_x64_wide_ty_p(xa_air_v_param_type(head(ps))))) {
        true
    } else {
        xa_be_x64_wide_params_p(tail(ps))
    }
}

/// Whether any type of a list is a 256-bit vector.
pub fn xa_be_x64_wide_tys_p(ts: Val) -> Val {
    if (!pairp(ts)) {
        None
    } else if al_truthy(&(xa_be_x64_wide_ty_p(head(ts)))) {
        true
    } else {
        xa_be_x64_wide_tys_p(tail(ts))
    }
}

/// Whether any (name type) destination has a 256-bit vector type.
pub fn xa_be_x64_wide_dsts_p(ds: Val) -> Val {
    if (!pairp(ds)) {
        None
    } else if al_truthy(&(xa_be_x64_wide_ty_p(xa_air_v_dst_type(head(ds))))) {
        true
    } else {
        xa_be_x64_wide_dsts_p(tail(ds))
    }
}

/// Whether an AIR-L instruction op transfers values through the call ABI (arguments in registers or gs:[512..]).
pub fn xa_be_x64_call_op_p(opstr: Val) -> Val {
    (
        (opstr == "call") ||
        (
            (opstr == "call.u") ||
            (
                (opstr == "call.rt") ||
                (
                    (opstr == "call.clo") ||
                    ((opstr == "call.ext") || ((opstr == "call.ext.raw") || (opstr == "h.mv.call")))
                )
            )
        )
    )
}

/// Names the first place where air-fn would pass a 256-bit vector across a function boundary (a parameter, a return
/// type, a call argument or result, a tail-call or return operand), or returns nil. The SysV parameter, return and
/// overflow-slot lowering moves at most 128 bits per SIMD value, so such code fails closed (256-bit values are
/// leaf-local: register-resident inside one function, crossing only block edges).
pub fn xa_be_x64_wide_abi_site(air_fn: Val) -> Val {
    let valtbl = xa_air_fn_valtbl(air_fn);
    let blks = xa_air_fn_blocks(air_fn);
    if al_truthy(&(xa_be_x64_wide_params_p(xa_air_fn_params(air_fn)))) {
        "a parameter"
    } else if al_truthy(&(xa_be_x64_wide_tys_p(xa_air_fn_rets(air_fn)))) {
        "a return value"
    } else {
        xa_be_x64_wide_abi_blks(blks, 0, xa_air_v_nblks(blks), valtbl)
    }
}

/// Scans blocks b..nb-1 for a call, tail-call or return that would carry a 256-bit vector; returns its description.
pub fn xa_be_x64_wide_abi_blks(blks: Val, b: Val, nb: Val, valtbl: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let blk = xa_air_v_blk_at(blks, b);
        let insts = xa_air_blk_insts(blk);
        let hit = xa_be_x64_wide_abi_insts(insts, 0, xa_air_v_ninsts(insts), valtbl);
        let tm = xa_air_blk_term(blk);
        let top = (if (!tm.is_none()) { xa_air_term_op(tm).to_string() } else { "" });
        if (!hit.is_none()) {
            hit
        } else if (((top == "ret") || al_truthy(&(xa_air_v_tailcall_op_p(top)))) &&
            al_truthy(&(xa_be_x64_wide_ops_p(xa_air_term_args(tm), valtbl)))) {
            concat("a ", concat(top, " operand"))
        } else {
            xa_be_x64_wide_abi_blks(blks, al_wrap((b + 1)), nb, valtbl)
        }
    }
}

/// Scans instructions i..n-1 for a call whose argument or result is a 256-bit vector; returns its description.
pub fn xa_be_x64_wide_abi_insts(insts: Val, i: Val, n: Val, valtbl: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let opstr = xa_air_inst_op(ins).to_string();
        if (al_truthy(&(xa_be_x64_call_op_p(opstr))) &&
            (al_truthy(&(xa_be_x64_wide_dsts_p(xa_air_inst_dsts(ins)))) ||
                al_truthy(&(xa_be_x64_wide_ops_p(xa_air_inst_args(ins), valtbl))))) {
            concat("a ", concat(opstr, " argument or result"))
        } else {
            xa_be_x64_wide_abi_insts(insts, al_wrap((i + 1)), n, valtbl)
        }
    }
}

/// Check whether an `l.cas` AIR-L instruction operates on a full 64-bit word (not sub-64-bit).
pub fn xa_be_x64_cas64_p(ins: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let dsts = xa_air_inst_dsts(ins);
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)).to_string() } else { (if pairp(dsts) { xa_air_v_dst_type(head(dsts)).to_string() } else { "i64" }) });
    (!((mty == "b1") || (mty == "i8") || (mty == "i16") || (mty == "i32") || (mty == "f32")))
}

/// Emit a 64-bit `lock cmpxchg` and store the previous value to `d0-xloc`, leaving ZF=1 on success.
/// Uses direct `[base+off]` addressing and avoids `tmp0` temp-save spills when `base`/`new` are in non-RAX GPRs.
pub fn xa_be_x64_emit_cas64_core(d0_xloc: Val, op_base: Val, op_off: Val, op_old: Val, op_new: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let bg = if al_eq(xa_air_v_op_tag(op_base), sym("var")) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr))
    } else {
        -1
    };
    let off_imm = if (al_eq(xa_air_v_op_tag(op_off), sym("imm-i")) &&
            al_truthy(&(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off))))) {
        xa_air_v_op_arg1(op_off)
    } else {
        None
    };
    let ng = if al_eq(xa_air_v_op_tag(op_new), sym("var")) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_new), loc_map, vmap, fr))
    } else {
        -1
    };
    let direct_base_p = (
        (bg >= 0) &&
        (
            (!(bg == 0)) &&
            (
                (!(bg == 4)) &&
                ((!(bg == 5)) && ((!(bg == 11)) && ((!(bg == 12)) && ((!(bg == 13)) && (!off_imm.is_none())))))
            )
        )
    );
    let direct_new_p = ((ng >= 0) && ((!(ng == 0)) && (!(ng == 11))));
    if (al_truthy(&(direct_base_p)) && al_truthy(&(direct_new_p))) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(op_old, 0, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![74, bg, off_imm, ng], __th_2);
        xa_be_x64_store_gpr(d0_xloc, 0, __th_3)
    } else if al_truthy(&(direct_base_p)) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(op_new, 11, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(op_old, 0, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(vec![74, bg, off_imm, 11], __th_3);
        xa_be_x64_store_gpr(d0_xloc, 0, __th_4)
    } else if al_truthy(&(direct_new_p)) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(op_old, 0, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(vec![74, 11, 0, ng], __th_3);
        xa_be_x64_store_gpr(d0_xloc, 0, __th_4)
    } else {
        let og = if al_eq(xa_air_v_op_tag(op_old), sym("var")) {
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_old), loc_map, vmap, fr))
        } else {
            -1
        };
        let t0 = xa_be_x64_pick_gpr_temp((if (og >= 0) { vec![0, og] } else { vec![0] }));
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, t0], __th_1);
        let __th_3 = xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_2);
        let __th_4 = xa_be_x64_load_op_gpr(op_new, t0, loc_map, vmap, fr, None, data_map, __th_3);
        let __th_5 = xa_be_x64_load_op_gpr(op_old, 0, loc_map, vmap, fr, None, data_map, __th_4);
        let __th_6 = xa_be_x64_emit(vec![74, 11, 0, t0], __th_5);
        let __th_7 = xa_be_x64_emit(vec![2, t0, 5, tmp0], __th_6);
        xa_be_x64_store_gpr(d0_xloc, 0, __th_7)
    }
}

/// Lower a single instruction for callers that do not already have its decoded opcode.
pub fn xa_be_x64_lower_inst(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let op0 = xa_air_inst_op(ins);
    let opstr = (if stringp(op0) { op0 } else { op0.to_string() });
    let n = opstr.len();
    let c0 = (if (n > 0) { al_at(opstr, 0) } else { 0 });
    let c2 = (if (n > 2) { al_at(opstr, 2) } else { 0 });
    xa_be_x64_lower_inst_op(ins, ipos, air_fn, ctx, st, opstr, c0, c2)
}

/// Dispatch on the first opcode byte without re-reading the AIR instruction in the block hot loop.
pub fn xa_be_x64_lower_inst_op(ins: Val, ipos: Val, air_fn: Val, ctx: Vec<Val>, st: Val, opstr: Val, c0: Val, c2: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let dsts = xa_air_inst_dsts(ins);
    let data_map = ctx[1];
    let loc_map = ctx[2];
    let vmap = ctx[3];
    let fr = ctx[4];
    let valtbl = xa_air_fn_valtbl(air_fn);
    let has_d0 = pairp(dsts);
    let d0 = (if al_truthy(&(has_d0)) { head(dsts) } else { None });
    let d0_ty = (if al_truthy(&(has_d0)) { xa_air_v_dst_type(d0) } else { "val" });
    let d0_xloc = if al_truthy(&(has_d0)) {
        xa_be_x64_vreg_loc(xa_air_v_dst_name(d0), loc_map, vmap, fr)
    } else {
        None
    };
    if (c0 == 99) {
        xa_be_x64_lower_inst_op_c(
            ins,
            ipos,
            air_fn,
            ctx,
            st,
            opstr,
            c0,
            c2,
            args,
            dsts,
            data_map,
            loc_map,
            vmap,
            fr,
            valtbl,
            has_d0,
            d0,
            d0_ty,
            d0_xloc
        )
    } else if (c0 == 104) {
        xa_be_x64_lower_inst_op_h(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
    } else if (c0 == 118) {
        xa_be_x64_lower_inst_op_v(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
    } else if (c0 == 108) {
        match c2 {
            108 => {
                xa_be_x64_lower_inst_op_ll(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            97 => {
                xa_be_x64_lower_inst_op_la(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            115 => {
                xa_be_x64_lower_inst_op_ls(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            118 => {
                if ((opstr == "l.val.bits") || (opstr == "l.val.from.i64")) {
                    xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
                } else {
                    panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
                }
            }
            116 => {
                xa_be_x64_lower_inst_op_lt(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            101 => {
                if (opstr == "l.eq") {
                    xa_be_x64_emit_cmp_b1("e", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
                } else {
                    panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
                }
            }
            110 => {
                xa_be_x64_lower_inst_op_ln(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            112 => {
                xa_be_x64_lower_inst_op_lp(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            103 => {
                if (opstr == "l.gt") {
                    xa_be_x64_emit_cmp_b1("g", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
                } else if (opstr == "l.ge") {
                    xa_be_x64_emit_cmp_b1("ge", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
                } else {
                    panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
                }
            }
            117 => {
                xa_be_x64_lower_inst_op_lu(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            122 => {
                xa_be_x64_lower_inst_op_lz(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            111 => {
                if (opstr == "l.or") {
                    xa_be_x64_emit_alu_gpr(
                        25,
                        32,
                        d0_xloc,
                        nth(0, args),
                        nth(1, args),
                        d0_ty.to_string(),
                        loc_map,
                        vmap,
                        fr,
                        data_map,
                        st
                    )
                } else {
                    panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
                }
            }
            120 => {
                xa_be_x64_lower_inst_op_lx(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            109 => {
                xa_be_x64_lower_inst_op_lm(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            102 => {
                xa_be_x64_lower_inst_op_lf(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            99 => {
                xa_be_x64_lower_inst_op_lc(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            104 => {
                if (opstr == "l.hp.get") {
                    xa_be_x64_store_gpr(d0_xloc, 12, st)
                } else if (opstr == "l.hp.set") {
                    xa_be_x64_load_op_gpr(head(args), 12, loc_map, vmap, fr, None, data_map, st)
                } else if (opstr == "l.hl.get") {
                    xa_be_x64_store_gpr(d0_xloc, 13, st)
                } else if (opstr == "l.hl.set") {
                    xa_be_x64_load_op_gpr(head(args), 13, loc_map, vmap, fr, None, data_map, st)
                } else {
                    panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
                }
            }
            105 => {
                if (opstr == "l.i64.to.ptr") {
                    xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
                } else if (opstr == "l.icache.flush") {
                    st
                } else if (opstr == "l.isa") {
                    xa_be_x64_lower_isa(ins, dsts, args, loc_map, vmap, fr, data_map, st)
                } else {
                    panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
                }
            }
            98 => {
                xa_be_x64_lower_inst_op_lb(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            114 => {
                xa_be_x64_lower_inst_op_lr(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            _ => {
                panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
            }
        }
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// Map a symbolic Linux x86-64 syscall name (read, mmap, statx, close_range, etc.) to its ABI syscall number.
pub fn xa_be_x64_sys_num(sname: Val) -> Val {
    if (sname == "read") {
        0
    } else if (sname == "write") {
        1
    } else if (sname == "open") {
        2
    } else if (sname == "close") {
        3
    } else if (sname == "stat") {
        4
    } else if (sname == "fstat") {
        5
    } else if (sname == "lstat") {
        6
    } else if (sname == "poll") {
        7
    } else if (sname == "lseek") {
        8
    } else if (sname == "mmap") {
        9
    } else if (sname == "mprotect") {
        10
    } else if (sname == "munmap") {
        11
    } else if (sname == "madvise") {
        28
    } else if (sname == "mlock") {
        149
    } else if (sname == "brk") {
        12
    } else if (sname == "rt_sigaction") {
        13
    } else if (sname == "ioctl") {
        16
    } else if (sname == "pread64") {
        17
    } else if (sname == "pwrite64") {
        18
    } else if (sname == "pipe") {
        22
    } else if (sname == "sched_yield") {
        24
    } else if (sname == "dup") {
        32
    } else if (sname == "dup2") {
        33
    } else if (sname == "nanosleep") {
        35
    } else if (sname == "getpid") {
        39
    } else if (sname == "socket") {
        41
    } else if (sname == "connect") {
        42
    } else if (sname == "accept") {
        43
    } else if (sname == "sendto") {
        44
    } else if (sname == "recvfrom") {
        45
    } else if (sname == "shutdown") {
        48
    } else if (sname == "bind") {
        49
    } else if (sname == "listen") {
        50
    } else if (sname == "setsockopt") {
        54
    } else if (sname == "getsockopt") {
        55
    } else if (sname == "clone") {
        56
    } else if (sname == "fork") {
        57
    } else if (sname == "execve") {
        59
    } else if (sname == "exit") {
        60
    } else if (sname == "wait4") {
        61
    } else if (sname == "kill") {
        62
    } else if (sname == "fcntl") {
        72
    } else if (sname == "flock") {
        73
    } else if (sname == "fsync") {
        74
    } else if (sname == "fdatasync") {
        75
    } else if (sname == "io_uring_setup") {
        425
    } else if (sname == "io_uring_enter") {
        426
    } else if (sname == "ftruncate") {
        77
    } else if (sname == "fallocate") {
        285
    } else if (sname == "getcwd") {
        79
    } else if (sname == "chdir") {
        80
    } else if (sname == "rename") {
        82
    } else if (sname == "mkdir") {
        83
    } else if (sname == "rmdir") {
        84
    } else if (sname == "unlink") {
        87
    } else if (sname == "readlink") {
        89
    } else if (sname == "chmod") {
        90
    } else if (sname == "fchmod") {
        91
    } else if (sname == "umask") {
        95
    } else if (sname == "getrlimit") {
        97
    } else if (sname == "getuid") {
        102
    } else if (sname == "getgid") {
        104
    } else if (sname == "geteuid") {
        107
    } else if (sname == "getegid") {
        108
    } else if (sname == "setpgid") {
        109
    } else if (sname == "waitid") {
        247
    } else if (sname == "getppid") {
        110
    } else if (sname == "prctl") {
        157
    } else if (sname == "arch_prctl") {
        158
    } else if (sname == "gettid") {
        186
    } else if (sname == "futex") {
        202
    } else if (sname == "getdents64") {
        217
    } else if (sname == "clock_gettime") {
        228
    } else if (sname == "exit_group") {
        231
    } else if (sname == "openat") {
        257
    } else if (sname == "mkdirat") {
        258
    } else if (sname == "newfstatat") {
        262
    } else if (sname == "unlinkat") {
        263
    } else if (sname == "renameat") {
        264
    } else if (sname == "readlinkat") {
        267
    } else if (sname == "fchmodat") {
        268
    } else if (sname == "ppoll") {
        271
    } else if (sname == "accept4") {
        288
    } else if (sname == "dup3") {
        292
    } else if (sname == "pipe2") {
        293
    } else if (sname == "prlimit64") {
        302
    } else if (sname == "renameat2") {
        316
    } else if (sname == "seccomp") {
        317
    } else if (sname == "getrandom") {
        318
    } else if (sname == "statx") {
        332
    } else if (sname == "close_range") {
        436
    } else {
        None
    }
}

/// `l.r*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lr(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.rotr32") {
        let dg = xa_be_x64_op_gpr_id(d0_xloc);
        let r_d = (if ((dg >= 0) && (!(dg == 1))) { dg } else { 11 });
        let dty = d0_ty.to_string();
        let wrap_ty = (if (dty == "i32") { "i32" } else { "i64" });
        if al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")) {
            let ri = (if (dg >= 0) { dg } else { 11 });
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(nth(0, args), ri, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![137, ri, al_mod(xa_air_v_op_arg1(nth(1, args)), 32)], __th_2);
            let __th_4 = xa_be_x64_wrap_reg_width(ri, wrap_ty, true, __th_3);
            xa_be_x64_store_gpr(d0_xloc, ri, __th_4)
        } else {
            let a_xloc = if al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) {
                xa_be_x64_vreg_loc(xa_air_v_op_arg1(nth(0, args)), loc_map, vmap, fr)
            } else {
                None
            };
            let b_xloc = if al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) {
                xa_be_x64_vreg_loc(xa_air_v_op_arg1(nth(1, args)), loc_map, vmap, fr)
            } else {
                None
            };
            let ag = (if a_xloc.is_none() { -1 } else { xa_be_x64_op_gpr_id(a_xloc) });
            let bg = (if b_xloc.is_none() { -1 } else { xa_be_x64_op_gpr_id(b_xloc) });
            let f0 = (if (bg >= 0) { vec![r_d, 1, bg] } else { vec![r_d, 1] });
            let forb = (if (ag >= 0) { cons(ag, f0) } else { f0 });
            let t0 = xa_be_x64_pick_gpr_temp(forb);
            let tmp0 = xa_be_x64_fr_tmp0(fr);
            let tmp1 = xa_be_x64_fr_tmp1(fr);
            let need_save_rcx = (!(dg == 1));
            let s0 = xa_be_x64_emit(vec![3, 5, tmp0, t0], st);
            let s1 = (if al_truthy(&(need_save_rcx)) { xa_be_x64_emit(vec![3, 5, tmp1, 1], s0) } else { s0 });
            let s2 = {
                let __th_1 = s1;
                let __th_2 = xa_be_x64_load_op_gpr(nth(0, args), t0, loc_map, vmap, fr, None, data_map, __th_1);
                let __th_3 = xa_be_x64_emit(vec![56, t0, t0], __th_2);
                let __th_4 = xa_be_x64_load_op_gpr(nth(1, args), 1, loc_map, vmap, fr, None, data_map, __th_3);
                let __th_5 = xa_be_x64_emit(vec![31, 1, 31], __th_4);
                let __th_6 = xa_be_x64_emit(vec![1, r_d, t0], __th_5);
                let __th_7 = xa_be_x64_emit(vec![58, r_d], __th_6);
                let __th_8 = xa_be_x64_emit(vec![61, 1], __th_7);
                let __th_9 = xa_be_x64_emit(vec![11, 1, 32], __th_8);
                let __th_10 = xa_be_x64_emit(vec![31, 1, 31], __th_9);
                let __th_11 = xa_be_x64_emit(vec![57, t0], __th_10);
                let __th_12 = xa_be_x64_emit(vec![56, t0, t0], __th_11);
                let __th_13 = xa_be_x64_emit(vec![25, r_d, t0], __th_12);
                xa_be_x64_wrap_reg_width(r_d, wrap_ty, true, __th_13)
            };
            let s3 = (if al_truthy(&(need_save_rcx)) { xa_be_x64_emit(vec![2, 1, 5, tmp1], s2) } else { s2 });
            let __th_1 = s3;
            let __th_2 = xa_be_x64_emit(vec![2, t0, 5, tmp0], __th_1);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        }
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.b*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lb(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.bitcast") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(&(has_ty)) { nth(1, args) } else { head(args) });
        let dty = d0_ty.to_string();
        if ((dty == "f64") &&
            (xa_be_x64_op_xmm_id(d0_xloc) >= 0) &&
            (al_eq(xa_air_v_op_tag(src_op), sym("imm-i")) || al_eq(xa_air_v_op_tag(src_op), sym("imm-f")))) {
            let a1 = xa_air_v_op_arg1(src_op);
            let bits = (if al_eq(xa_air_v_op_tag(src_op), sym("imm-f")) { xa_be_a64_imm_f_bits(a1) } else { a1 });
            xa_be_x64_emit_f64_bits_xmm(bits, xa_be_x64_op_xmm_id(d0_xloc), st)
        } else if ((dty == "f32") && al_eq(xa_air_v_op_tag(src_op), sym("imm-f"))) {
            let dx = xa_be_x64_op_xmm_id(d0_xloc);
            let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(None) });
            let tmp0 = xa_be_x64_fr_tmp0(fr);
            let s0 = (if (dx < 0) { xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, st) } else { st });
            let s1 = {
                let __th_1 = s0;
                let __th_2 = xa_be_x64_load_op_xmm_typed(src_op, "f32", tx, loc_map, vmap, fr, data_map, __th_1);
                xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_2)
            };
            if (dx < 0) {
                xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, s1)
            } else {
                s1
            }
        } else if (dty == "i32") {
            let s1 = xa_be_x64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st);
            let dg = xa_be_x64_op_gpr_id(d0_xloc);
            if (dg >= 0) {
                xa_be_x64_wrap_reg_width(dg, "i32", true, s1)
            } else {
                let __th_1 = s1;
                let __th_2 = xa_be_x64_load_gpr(d0_xloc, 11, __th_1);
                let __th_3 = xa_be_x64_wrap_reg_width(11, "i32", true, __th_2);
                xa_be_x64_store_gpr(d0_xloc, 11, __th_3)
            }
        } else {
            xa_be_x64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st)
        }
    } else if (opstr == "l.bswap") {
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let dty = d0_ty.to_string();
        if (dty == "i8") {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_wrap_reg_width(r_d, "i8", true, __th_2);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
        } else if (dty == "i16") {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![138, r_d], __th_2);
            let __th_4 = xa_be_x64_emit(vec![35, r_d, 16], __th_3);
            let __th_5 = xa_be_x64_wrap_reg_width(r_d, "i16", true, __th_4);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_5)
        } else if (dty == "i32") {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![138, r_d], __th_2);
            let __th_4 = xa_be_x64_wrap_reg_width(r_d, "i32", true, __th_3);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![207, r_d], __th_2);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
        }
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.c*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lc(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.clo.self") {
        st
    } else if (opstr == "l.ctz") {
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let op_a = head(args);
        let ag = if al_eq(xa_air_v_op_tag(op_a), sym("var")) {
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr))
        } else {
            -1
        };
        let src_r = (if (ag >= 0) { ag } else { 11 });
        let lzero_r = xa_be_x64_new_lbl(".Lctz0_", st);
        let lzero = head(lzero_r);
        let ldn_r = xa_be_x64_new_lbl(".Lctzd_", tail(lzero_r));
        let ldn = head(ldn_r);
        let st0 = if (src_r == ag) {
            tail(ldn_r)
        } else {
            xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, tail(ldn_r))
        };
        if al_truthy(&(xa_be_x64_nz_ctz_p(ctx, d0))) {
            let __th_1 = (if (r_d == src_r) { st0 } else { xa_be_x64_emit(vec![163, r_d, r_d], st0) });
            let __th_2 = xa_be_x64_emit(vec![189, r_d, src_r], __th_1);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        } else if ((!(r_d == 11)) && (!(src_r == 11))) {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit(vec![4, 11, 64], __th_1);
            let __th_3 = xa_be_x64_emit(vec![78, r_d, src_r], __th_2);
            let __th_4 = xa_be_x64_emit(vec![76, "e", r_d, 11], __th_3);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
        } else if (!(r_d == 11)) {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit(vec![4, r_d, 64], __th_1);
            let __th_3 = xa_be_x64_emit(vec![78, 11, 11], __th_2);
            let __th_4 = xa_be_x64_emit(vec![76, "ne", r_d, 11], __th_3);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
        } else {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit(vec![28, src_r, src_r], __th_1);
            let __th_3 = xa_be_x64_emit(vec![5, "e", lzero], __th_2);
            let __th_4 = xa_be_x64_emit(vec![78, r_d, src_r], __th_3);
            let __th_5 = xa_be_x64_emit(vec![7, ldn], __th_4);
            let __th_6 = xa_be_x64_emit(vec![0, lzero], __th_5);
            let __th_7 = xa_be_x64_emit(vec![4, r_d, 64], __th_6);
            let __th_8 = xa_be_x64_emit(vec![0, ldn], __th_7);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_8)
        }
    } else if (opstr == "l.clz") {
        xa_be_x64_emit_clz_clean(d0_xloc, head(args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.cvt.i64.f64") {
        let dx = xa_be_x64_op_gpr_id(d0_xloc);
        let r_d = (if (dx >= 0) { dx } else { 11 });
        let sx = xa_be_x64_v_op_xid(head(args), loc_map, vmap, fr);
        let tx = xa_be_x64_pick_xmm_temp(None);
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let s0 = if (sx >= 0) {
            xa_be_x64_emit(vec![93, r_d, sx], st)
        } else {
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, __th_1);
                let __th_3 = xa_be_x64_load_op_xmm(head(args), tx, loc_map, vmap, fr, data_map, __th_2);
                let __th_4 = xa_be_x64_emit(vec![93, r_d, tx], __th_3);
                xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, __th_4)
            }
        };
        xa_be_x64_store_gpr(d0_xloc, r_d, s0)
    } else if (opstr == "l.cvt.f64.i64") {
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(None) });
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let s0 = (if (dx < 0) { xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, st) } else { st });
        let s1 = {
            let __th_1 = s0;
            let __th_2 = xa_be_x64_load_op_gpr(head(args), 11, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![92, tx, 11], __th_2);
            xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
        };
        if (dx < 0) {
            xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, s1)
        } else {
            s1
        }
    } else if (opstr == "l.cvt.f32.f64") {
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(None) });
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let s0 = (if (dx < 0) { xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, st) } else { st });
        let s1 = {
            let __th_1 = s0;
            let __th_2 = xa_be_x64_load_op_xmm(head(args), tx, loc_map, vmap, fr, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![117, tx, tx], __th_2);
            xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
        };
        if (dx < 0) {
            xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, s1)
        } else {
            s1
        }
    } else if (opstr == "l.cvt.f64.f32") {
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(None) });
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let s0 = (if (dx < 0) { xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, st) } else { st });
        let s1 = {
            let __th_1 = s0;
            let __th_2 = xa_be_x64_load_op_xmm(head(args), tx, loc_map, vmap, fr, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![116, tx, tx], __th_2);
            xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
        };
        if (dx < 0) {
            xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, s1)
        } else {
            s1
        }
    } else if (opstr == "l.cas") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = if al_truthy(&(has_ty)) {
            xa_air_v_op_arg1(head(args)).to_string()
        } else {
            d0_ty.to_string()
        };
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        if ((mty == "b1") || (mty == "i8") || (mty == "i16") || (mty == "i32") || (mty == "f32")) {
            xa_be_x64_emit_sub64_atomic("cas", mty, dsts, rem, loc_map, vmap, fr, data_map, st)
        } else {
            let s1 = xa_be_x64_emit_cas64_core(d0_xloc, nth(0, rem), nth(1, rem), nth(2, rem), nth(3, rem), loc_map, vmap, fr, data_map, st);
            if (xa_list_len(dsts) >= 2) {
                let d1_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr);
                let d1g = xa_be_x64_op_gpr_id(d1_xloc);
                if (d1g >= 0) {
                    let __th_1 = s1;
                    let __th_2 = xa_be_x64_emit(vec![140, "e", d1g], __th_1);
                    xa_be_x64_emit(vec![141, d1g], __th_2)
                } else {
                    let t0 = xa_be_x64_pick_gpr_temp(vec![0]);
                    let tmp0 = xa_be_x64_fr_tmp0(fr);
                    let __th_1 = s1;
                    let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, t0], __th_1);
                    let __th_3 = xa_be_x64_emit(vec![140, "e", t0], __th_2);
                    let __th_4 = xa_be_x64_emit(vec![141, t0], __th_3);
                    let __th_5 = xa_be_x64_store_gpr(d1_xloc, t0, __th_4);
                    xa_be_x64_emit(vec![2, t0, 5, tmp0], __th_5)
                }
            } else {
                s1
            }
        }
    } else if (opstr == "l.cycles") {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![68], __th_1);
        let __th_3 = xa_be_x64_emit(vec![34, 2, 32], __th_2);
        let __th_4 = xa_be_x64_emit(vec![25, 0, 2], __th_3);
        xa_be_x64_store_gpr(d0_xloc, 0, __th_4)
    } else if (opstr == "l.cpu.has") {
        xa_be_x64_emit_cpu_has(d0_xloc, args, fr, st)
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.f*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lf(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.fix.word") {
        if (al_truthy(&(xa_be_x64_attr_flag_p(xa_air_inst_attrs(ins), "tag0"))) ||
            al_truthy(&(xa_be_x64_op_shl3_p(head(args), air_fn)))) {
            xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
        } else {
            let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![31, r_d, -8], __th_2);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
        }
    } else if (opstr == "l.fp.get") {
        xa_be_x64_store_gpr(d0_xloc, 5, st)
    } else if (opstr == "l.fadd") {
        let f32_p = (d0_ty.to_string() == "f32");
        xa_be_x64_emit_xmm_binop_ex((if al_truthy(&(f32_p)) { 118 } else { 86 }), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, (if al_truthy(&(f32_p)) { "f32" } else { "f64" }), None, None)
    } else if (opstr == "l.fsub") {
        let f32_p = (d0_ty.to_string() == "f32");
        xa_be_x64_emit_xmm_binop_ex(87, d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, (if al_truthy(&(f32_p)) { "f32" } else { "f64" }), f32_p, None)
    } else if (opstr == "l.fmul") {
        let f32_p = (d0_ty.to_string() == "f32");
        xa_be_x64_emit_xmm_binop_ex((if al_truthy(&(f32_p)) { 119 } else { 88 }), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, (if al_truthy(&(f32_p)) { "f32" } else { "f64" }), None, None)
    } else if (opstr == "l.fdiv") {
        let f32_p = (d0_ty.to_string() == "f32");
        xa_be_x64_emit_xmm_binop_ex(89, d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, (if al_truthy(&(f32_p)) { "f32" } else { "f64" }), f32_p, None)
    } else if (opstr == "l.fsqrt") {
        let f32_p = (d0_ty.to_string() == "f32");
        let ety = (if al_truthy(&(f32_p)) { "f32" } else { "f64" });
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(None) });
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let s0 = (if (dx < 0) { xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, st) } else { st });
        let s1 = xa_be_x64_load_op_xmm_typed(head(args), ety, tx, loc_map, vmap, fr, data_map, s0);
        let s2 = (if al_truthy(&(f32_p)) { xa_be_x64_emit(vec![116, tx, tx], s1) } else { s1 });
        let s3 = xa_be_x64_emit(vec![90, tx, tx], s2);
        let s4 = (if al_truthy(&(f32_p)) { xa_be_x64_emit(vec![117, tx, tx], s3) } else { s3 });
        let s5 = xa_be_x64_store_xmm(d0_xloc, tx, fr, s4);
        if (dx < 0) {
            xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, s5)
        } else {
            s5
        }
    } else if ((opstr == "l.fma") || (opstr == "l.fmsub")) {
        xa_be_x64_lower_fma_op(ins, opstr, ctx, st)
    } else if ((opstr == "l.f16.widen") || (opstr == "l.f16.narrow")) {
        xa_be_x64_emit_f16(ins, d0_xloc, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.fcmp") {
        xa_be_x64_emit_fcmp(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "l.fmin") || (opstr == "l.fmax")) {
        xa_be_x64_emit_fminmax(opstr, d0_xloc, args, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.fence") {
        xa_be_x64_emit_fence(ins, args, fr, st)
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.m*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lm(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.mul") {
        xa_be_x64_emit_alu_gpr(
            37,
            77,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            d0_ty.to_string(),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.mul.ovf") {
        let d1_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr);
        xa_be_x64_emit_alu_ovf(
            37,
            "o",
            d0_xloc,
            d1_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.mulh") {
        xa_be_x64_emit_mul_wide(
            64,
            nth(0, args),
            nth(1, args),
            None,
            d0_xloc,
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.memcpy") {
        let len_op = nth(2, args);
        let imm_len_p = al_eq(xa_air_v_op_tag(len_op), sym("imm-i"));
        let imm_n = (if al_truthy(&(imm_len_p)) { xa_air_v_op_arg1(len_op) } else { 0 });
        if (al_truthy(&(imm_len_p)) && (imm_n <= 0)) {
            st
        } else if (al_truthy(&(imm_len_p)) && (imm_n <= 64)) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit_fixed_args_setup(
                vec![nth(0, args), nth(1, args)],
                None,
                valtbl,
                loc_map,
                vmap,
                fr,
                data_map,
                __th_1
            );
            xa_be_x64_emit_memcpy_imm(0, imm_n, __th_2)
        } else {
            let lq_r = xa_be_x64_new_lbl(".Lmcpq_", st);
            let lq = head(lq_r);
            let lb_r = xa_be_x64_new_lbl(".Lmcpb_", tail(lq_r));
            let lb = head(lb_r);
            let lbt_r = xa_be_x64_new_lbl(".Lmcpt_", tail(lb_r));
            let lbt = head(lbt_r);
            let lrep_r = xa_be_x64_new_lbl(".Lmcpr_", tail(lbt_r));
            let lrep = head(lrep_r);
            let ldn_r = xa_be_x64_new_lbl(".Lmcdn_", tail(lrep_r));
            let ldn = head(ldn_r);
            let __th_1 = tail(ldn_r);
            let __th_2 = xa_be_x64_emit_fixed_args_setup(args, None, valtbl, loc_map, vmap, fr, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![28, 2, 2], __th_2);
            let __th_4 = xa_be_x64_emit(vec![5, "le", ldn], __th_3);
            let __th_5 = xa_be_x64_emit(vec![1, 1, 2], __th_4);
            let __th_6 = xa_be_x64_emit(vec![10, 1, 64], __th_5);
            let __th_7 = xa_be_x64_emit(vec![5, "ae", lrep], __th_6);
            let __th_8 = xa_be_x64_emit(vec![35, 1, 3], __th_7);
            let __th_9 = xa_be_x64_emit(vec![5, "e", lbt], __th_8);
            let __th_10 = xa_be_x64_emit(vec![0, lq], __th_9);
            let __th_11 = xa_be_x64_emit(vec![2, 11, 6, 0], __th_10);
            let __th_12 = xa_be_x64_emit(vec![3, 7, 0, 11], __th_11);
            let __th_13 = xa_be_x64_emit(vec![11, 6, 8], __th_12);
            let __th_14 = xa_be_x64_emit(vec![11, 7, 8], __th_13);
            let __th_15 = xa_be_x64_emit(vec![12, 1, 1], __th_14);
            let __th_16 = xa_be_x64_emit(vec![5, "ne", lq], __th_15);
            let __th_17 = xa_be_x64_emit(vec![0, lbt], __th_16);
            let __th_18 = xa_be_x64_emit(vec![31, 2, 7], __th_17);
            let __th_19 = xa_be_x64_emit(vec![5, "e", ldn], __th_18);
            let __th_20 = xa_be_x64_emit(vec![0, lb], __th_19);
            let __th_21 = xa_be_x64_emit(vec![38, 11, 6, 0], __th_20);
            let __th_22 = xa_be_x64_emit(vec![39, 7, 0, 11], __th_21);
            let __th_23 = xa_be_x64_emit(vec![11, 6, 1], __th_22);
            let __th_24 = xa_be_x64_emit(vec![11, 7, 1], __th_23);
            let __th_25 = xa_be_x64_emit(vec![12, 2, 1], __th_24);
            let __th_26 = xa_be_x64_emit(vec![5, "ne", lb], __th_25);
            let __th_27 = xa_be_x64_emit(vec![7, ldn], __th_26);
            let __th_28 = xa_be_x64_emit(vec![0, lrep], __th_27);
            let __th_29 = xa_be_x64_emit(vec![35, 1, 3], __th_28);
            let __th_30 = xa_be_x64_emit(vec![55], __th_29);
            let __th_31 = xa_be_x64_emit(vec![31, 2, 7], __th_30);
            let __th_32 = xa_be_x64_emit(vec![5, "e", ldn], __th_31);
            let __th_33 = xa_be_x64_emit(vec![1, 1, 2], __th_32);
            let __th_34 = xa_be_x64_emit(vec![54], __th_33);
            xa_be_x64_emit(vec![0, ldn], __th_34)
        }
    } else if (opstr == "l.memset") {
        let lqw_r = xa_be_x64_new_lbl(".Lmsqw_", st);
        let lqw = head(lqw_r);
        let ltl_r = xa_be_x64_new_lbl(".Lmstl_", tail(lqw_r));
        let ltl = head(ltl_r);
        let lb_r = xa_be_x64_new_lbl(".Lmset_", tail(ltl_r));
        let lb = head(lb_r);
        let lrep_r = xa_be_x64_new_lbl(".Lmsr_", tail(lb_r));
        let lrep = head(lrep_r);
        let ldn_r = xa_be_x64_new_lbl(".Lmsdn_", tail(lrep_r));
        let ldn = head(ldn_r);
        let __th_1 = tail(ldn_r);
        let __th_2 = xa_be_x64_emit_fixed_args_setup(args, None, valtbl, loc_map, vmap, fr, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![28, 2, 2], __th_2);
        let __th_4 = xa_be_x64_emit(vec![5, "le", ldn], __th_3);
        let __th_5 = xa_be_x64_emit(vec![10, 2, 8], __th_4);
        let __th_6 = xa_be_x64_emit(vec![5, "l", ltl], __th_5);
        let __th_7 = xa_be_x64_emit(vec![31, 6, 255], __th_6);
        let __th_8 = xa_be_x64_emit(vec![4, 0, 72340172838076673], __th_7);
        let __th_9 = xa_be_x64_emit(vec![37, 0, 6], __th_8);
        let __th_10 = xa_be_x64_emit(vec![10, 2, 64], __th_9);
        let __th_11 = xa_be_x64_emit(vec![5, "ae", lrep], __th_10);
        let __th_12 = xa_be_x64_emit(vec![0, lqw], __th_11);
        let __th_13 = xa_be_x64_emit(vec![3, 7, 0, 0], __th_12);
        let __th_14 = xa_be_x64_emit(vec![11, 7, 8], __th_13);
        let __th_15 = xa_be_x64_emit(vec![12, 2, 8], __th_14);
        let __th_16 = xa_be_x64_emit(vec![10, 2, 8], __th_15);
        let __th_17 = xa_be_x64_emit(vec![5, "ge", lqw], __th_16);
        let __th_18 = xa_be_x64_emit(vec![0, ltl], __th_17);
        let __th_19 = xa_be_x64_emit(vec![28, 2, 2], __th_18);
        let __th_20 = xa_be_x64_emit(vec![5, "e", ldn], __th_19);
        let __th_21 = xa_be_x64_emit(vec![0, lb], __th_20);
        let __th_22 = xa_be_x64_emit(vec![39, 7, 0, 6], __th_21);
        let __th_23 = xa_be_x64_emit(vec![11, 7, 1], __th_22);
        let __th_24 = xa_be_x64_emit(vec![12, 2, 1], __th_23);
        let __th_25 = xa_be_x64_emit(vec![5, "ne", lb], __th_24);
        let __th_26 = xa_be_x64_emit(vec![7, ldn], __th_25);
        let __th_27 = xa_be_x64_emit(vec![0, lrep], __th_26);
        let __th_28 = xa_be_x64_emit(vec![1, 1, 2], __th_27);
        let __th_29 = xa_be_x64_emit(vec![35, 1, 3], __th_28);
        let __th_30 = xa_be_x64_emit(vec![244], __th_29);
        let __th_31 = xa_be_x64_emit(vec![31, 2, 7], __th_30);
        let __th_32 = xa_be_x64_emit(vec![5, "e", ldn], __th_31);
        let __th_33 = xa_be_x64_emit(vec![1, 1, 2], __th_32);
        let __th_34 = xa_be_x64_emit(vec![243], __th_33);
        xa_be_x64_emit(vec![0, ldn], __th_34)
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.x*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lx(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.xor") {
        xa_be_x64_emit_alu_gpr(
            27,
            33,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            d0_ty.to_string(),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if ((opstr == "l.xchg") || (opstr == "l.xadd")) {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = if al_truthy(&(has_ty)) {
            xa_air_v_op_arg1(head(args)).to_string()
        } else {
            d0_ty.to_string()
        };
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        if ((mty == "b1") || (mty == "i8") || (mty == "i16") || (mty == "i32") || (mty == "f32")) {
            xa_be_x64_emit_sub64_atomic((if (opstr == "l.xchg") { "xchg" } else { "xadd" }), mty, dsts, rem, loc_map, vmap, fr, data_map, st)
        } else {
            let op_base = nth(0, rem);
            let op_off = nth(1, rem);
            let op_val = nth(2, rem);
            let dg = xa_be_x64_op_gpr_id(d0_xloc);
            let t0 = (if (dg >= 0) { dg } else { xa_be_x64_pick_gpr_temp(None) });
            let tmp0 = xa_be_x64_fr_tmp0(fr);
            let lck_op = (if (opstr == "l.xchg") { 73 } else { 72 });
            let s0 = (if (dg < 0) { xa_be_x64_emit(vec![3, 5, tmp0, t0], st) } else { st });
            let s1 = {
                let __th_1 = s0;
                let __th_2 = xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1);
                let __th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2);
                let __th_4 = xa_be_x64_emit(vec![lck_op, 11, 0, t0], __th_3);
                xa_be_x64_store_gpr(d0_xloc, t0, __th_4)
            };
            if (dg < 0) {
                xa_be_x64_emit(vec![2, t0, 5, tmp0], s1)
            } else {
                s1
            }
        }
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.z*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lz(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.zext") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(&(has_ty)) { nth(1, args) } else { head(args) });
        let sty = (xa_air_v_op_type(src_op, valtbl)).to_string();
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let st1 = xa_be_x64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, st);
        let __th_1 = (if (!(sty == "b1")) { xa_be_x64_wrap_reg_width(r_d, sty, None, st1) } else { (if al_truthy(&(xa_air_opt_l_cmp_result_p(src_op, valtbl))) { st1 } else { xa_be_x64_emit(vec![31, r_d, 1], st1) }) });
        let __th_2 = xa_be_x64_wrap_reg_width(r_d, d0_ty.to_string(), true, __th_1);
        xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.u*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lu(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.ult") {
        xa_be_x64_emit_cmp_b1("b", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.ule") {
        xa_be_x64_emit_cmp_b1("be", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.ugt") {
        xa_be_x64_emit_cmp_b1("a", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.uge") {
        xa_be_x64_emit_cmp_b1("ae", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "l.udiv") || (opstr == "l.urem")) {
        xa_be_x64_emit_divrem(
            opstr,
            d0_ty,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            xa_air_inst_attrs(ins),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.umulh") {
        xa_be_x64_emit_mul_wide(
            63,
            nth(0, args),
            nth(1, args),
            None,
            d0_xloc,
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// Signed x86-64 idiv body with INT64_MIN/-1 guard (skipped only for i64 with a non-INT64_MIN normalized immediate).
pub fn xa_be_x64_emit_divrem_signed(rem_p: Val, wty: Val, dst_xloc: Val, op_a: Val, st1: Val) -> Val {
    let res_r = (if al_truthy(&(rem_p)) { 2 } else { 0 });
    let no_min_ovf = (
        (wty == "i64") &&
        (
            al_eq(xa_air_v_op_tag(op_a), sym("imm-i")) &&
            (
                numberp(xa_air_v_op_arg1(op_a)) &&
                (
                    (!f64p(xa_air_v_op_arg1(op_a))) &&
                    (!(xa_air_opt_kb_wrap(xa_air_v_op_arg1(op_a)) == -9223372036854775808))
                )
            )
        )
    );
    let st2 = if al_truthy(&(no_min_ovf)) {
        {
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![52], __th_1);
            let __th_3 = xa_be_x64_emit(vec![66, 11], __th_2);
            xa_be_x64_wrap_reg_width(res_r, wty, true, __th_3)
        }
    } else {
        {
            let l1 = xa_be_x64_new_lbl(".Ldivok_", st1);
            let lok = head(l1);
            let l2 = xa_be_x64_new_lbl(".Ldivdn_", tail(l1));
            let ldn = head(l2);
            let __th_1 = tail(l2);
            let __th_2 = xa_be_x64_emit(vec![10, 11, -1], __th_1);
            let __th_3 = xa_be_x64_emit(vec![5, "ne", lok], __th_2);
            let __th_4 = xa_be_x64_emit(vec![4, 2, -9223372036854775808], __th_3);
            let __th_5 = xa_be_x64_emit(vec![22, 0, 2], __th_4);
            let __th_6 = xa_be_x64_emit(vec![5, "ne", lok], __th_5);
            let __th_7 = xa_be_x64_emit(vec![4, res_r, (if al_truthy(&(rem_p)) { 0 } else { -9223372036854775808 })], __th_6);
            let __th_8 = xa_be_x64_emit(vec![7, ldn], __th_7);
            let __th_9 = xa_be_x64_emit(vec![0, lok], __th_8);
            let __th_10 = xa_be_x64_emit(vec![52], __th_9);
            let __th_11 = xa_be_x64_emit(vec![66, 11], __th_10);
            let __th_12 = xa_be_x64_emit(vec![0, ldn], __th_11);
            xa_be_x64_wrap_reg_width(res_r, wty, true, __th_12)
        }
    };
    xa_be_x64_store_gpr(dst_xloc, res_r, st2)
}

/// `l.p*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lp(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.ptr.add") {
        xa_be_x64_emit_alu_gpr(
            23,
            11,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            "i64",
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.ptr.to.i64") {
        xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
    } else if (opstr == "l.popcnt") {
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let dty = d0_ty.to_string();
        let op_a = head(args);
        let ag = if (al_truthy(&(xa_be_x64_w64_p(dty))) && al_eq(xa_air_v_op_tag(op_a), sym("var"))) {
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr))
        } else {
            -1
        };
        if (ag >= 0) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![69, r_d, ag], __th_1);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        } else {
            let s0 = xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, st);
            let s1 = (if (dty == "i8") { xa_be_x64_emit(vec![31, 11, 255], s0) } else { (if (dty == "i16") { xa_be_x64_emit(vec![31, 11, 65535], s0) } else { (if (dty == "i32") { xa_be_x64_emit(vec![56, 11, 11], s0) } else { s0 }) }) });
            let __th_1 = s1;
            let __th_2 = xa_be_x64_emit(vec![69, r_d, 11], __th_1);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        }
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.n*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_ln(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.ne") {
        xa_be_x64_emit_cmp_b1("ne", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.not") {
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![62, r_d], __th_2);
        let __th_4 = xa_be_x64_wrap_reg_width(r_d, d0_ty.to_string(), true, __th_3);
        xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
    } else if (opstr == "l.neg") {
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![61, r_d], __th_2);
        let __th_4 = xa_be_x64_wrap_reg_width(r_d, d0_ty.to_string(), true, __th_3);
        xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.t*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lt(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.tag") {
        let op_a = nth(0, args);
        let tg = xa_air_v_op_arg1(nth(1, args));
        let dg = xa_be_x64_op_gpr_id(d0_xloc);
        let r_d = (if (dg >= 0) { dg } else { 11 });
        let ag = if al_eq(xa_air_v_op_tag(op_a), sym("var")) {
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr))
        } else {
            -1
        };
        if (tg == 0) {
            xa_be_x64_move_op_to_xloc(d0_xloc, op_a, loc_map, vmap, fr, None, data_map, st)
        } else if ((ag >= 0) && (!(r_d == ag)) && al_truthy(&(xa_be_x64_i32_fits(tg)))) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![14, r_d, ag, tg], __th_1);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![11, r_d, tg], __th_2);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
        }
    } else if (opstr == "l.tc.load") {
        xa_be_x64_emit_tc_load(d0_xloc, args, d0_ty, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.tc.store") {
        xa_be_x64_emit_tc_store(args, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.trunc") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(&(has_ty)) { nth(1, args) } else { head(args) });
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        if al_eq(xa_air_v_op_tag(src_op), sym("imm-i")) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(
                vec![4, r_d, xa_be_x64_fold_trunc_imm(xa_air_v_op_arg1(src_op), d0_ty.to_string())],
                __th_1
            );
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_wrap_reg_width(r_d, d0_ty.to_string(), true, __th_2);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
        }
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.s*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_ls(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if ((opstr == "l.store") || (opstr == "l.store.vol")) {
        xa_be_x64_emit_store(args, None, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.sub") {
        xa_be_x64_emit_alu_gpr(
            24,
            12,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            d0_ty.to_string(),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.shl") {
        xa_be_x64_emit_shift(
            34,
            57,
            "shl",
            d0_ty.to_string(),
            d0_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.shr") {
        xa_be_x64_emit_shift(
            35,
            58,
            "shr",
            d0_ty.to_string(),
            d0_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.sar") {
        xa_be_x64_emit_shift(
            36,
            67,
            "sar",
            d0_ty.to_string(),
            d0_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.storex") {
        xa_be_x64_emit_storex(args, valtbl, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.store.wb") {
        xa_be_x64_emit_store_wb(args, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.select") {
        xa_be_x64_emit_select(d0_xloc, nth(0, args), nth(1, args), nth(2, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.sym.addr") {
        let lbl = (xa_air_v_op_arg1(nth(0, args))).to_string();
        let dg = xa_be_x64_op_gpr_id(d0_xloc);
        let r_d = (if (dg >= 0) { dg } else { 11 });
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![15, r_d, lbl], __th_1);
        xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
    } else if (opstr == "l.sext") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(&(has_ty)) { nth(1, args) } else { head(args) });
        let sty = (xa_air_v_op_type(src_op, valtbl)).to_string();
        let w = (if (sty == "i8") { 8 } else { (if (sty == "i16") { 16 } else { (if (sty == "i32") { 32 } else { 0 }) }) });
        let dg = xa_be_x64_op_gpr_id(d0_xloc);
        let r_d = (if (dg >= 0) { dg } else { 11 });
        let sg = if al_eq(xa_air_v_op_tag(src_op), sym("var")) {
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(src_op), loc_map, vmap, fr))
        } else {
            -1
        };
        if (w > 0) {
            if (sg >= 0) {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![145, w, r_d, sg], __th_1);
                xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
            } else {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, __th_1);
                let __th_3 = xa_be_x64_emit(vec![145, w, r_d, r_d], __th_2);
                xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
            }
        } else {
            xa_be_x64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st)
        }
    } else if ((opstr == "l.sub.ovf") || (opstr == "l.sub.c")) {
        let d1_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr);
        xa_be_x64_emit_alu_ovf(
            24,
            (if (opstr == "l.sub.c") { "b" } else { "o" }),
            d0_xloc,
            d1_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if ((opstr == "l.sdiv") || (opstr == "l.srem")) {
        xa_be_x64_emit_divrem(
            opstr,
            d0_ty,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            xa_air_inst_attrs(ins),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if ((opstr == "l.store.rel") || (opstr == "l.store.sc")) {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)).to_string() } else { "i64" });
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        if (mty == "i16") {
            xa_be_x64_emit_sub64_atomic("store", "i16", None, rem, loc_map, vmap, fr, data_map, st)
        } else {
            xa_be_x64_emit_store(args, (opstr == "l.store.sc"), loc_map, vmap, fr, data_map, st)
        }
    } else if (opstr == "l.sys") {
        let sys_regs = vec!["rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"];
        let a0 = head(args);
        let sys_args = if al_eq(xa_air_v_op_tag(a0), sym("imm-sym")) {
            {
                let sname = string_downcase(xa_air_v_op_arg1(a0));
                let snum = xa_be_x64_sys_num(sname);
                if snum.is_none() {
                    panic!("{}", concat("Unknown Linux x86-64 syscall name in l.sys: ", sname));
                } else {
                    cons(vec![sym("imm-i"), snum], tail(args))
                }
            }
        } else {
            args
        };
        let sp = xa_be_x64_mv_reg_pairs_typed(sys_args, sys_regs, None, loc_map, vmap, None, None);
        let movs = (if head(sp).is_none() { None } else { xa_air_ra_resolve_parcopy(head(sp), "r11") });
        let __th_1 = if (pairp(movs) && al_eq(head(movs), sym("err"))) {
            panic!("{}", concat("Syscall parcopy error: ", nth(1, movs)))
        } else {
            xa_be_x64_emit_parcopy_movs(movs, fr, st)
        };
        let __th_2 = xa_be_x64_load_imm_typed_args(tail(sp), loc_map, vmap, fr, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![53], __th_2);
        xa_be_x64_store_gpr(d0_xloc, 0, __th_3)
    } else if (opstr == "l.spin-hint") {
        xa_be_x64_emit(vec![75], st)
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.a*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_la(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.add") {
        xa_be_x64_emit_alu_gpr(
            23,
            11,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            d0_ty.to_string(),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.and") {
        xa_be_x64_emit_alu_gpr(
            26,
            31,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            d0_ty.to_string(),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.alloc") {
        xa_be_x64_emit_alloc(
            d0_xloc,
            args,
            xa_air_inst_attrs(ins),
            None,
            valtbl,
            loc_map,
            vmap,
            fr,
            data_map,
            xa_be_x64_csp_saves(ctx, ipos),
            st
        )
    } else if (opstr == "l.addr") {
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(nth(0, args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![31, r_d, -8], __th_2);
        xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
    } else if ((opstr == "l.add.ovf") || (opstr == "l.add.c")) {
        let d1_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr);
        xa_be_x64_emit_alu_ovf(
            23,
            (if (opstr == "l.add.c") { "b" } else { "o" }),
            d0_xloc,
            d1_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.alloc.fill") {
        xa_be_x64_emit_alloc(
            d0_xloc,
            args,
            xa_air_inst_attrs(ins),
            true,
            valtbl,
            loc_map,
            vmap,
            fr,
            data_map,
            None,
            st
        )
    } else if (opstr == "l.alloca") {
        let dname = xa_air_v_dst_name(d0).to_string();
        let aoff = xa_be_x64_fr_alloca_map(fr).get(dname);
        if aoff.is_none() {
            panic!("{}", concat("Missing alloca frame slot for: ", dname));
        } else {
            let eff_off = (xa_be_x64_fr_alloca_base(fr) + aoff);
            let dg = xa_be_x64_op_gpr_id(d0_xloc);
            let r_d = (if (dg >= 0) { dg } else { 11 });
            let st1 = if al_truthy(&(xa_be_x64_i32_fits(eff_off))) {
                xa_be_x64_emit(vec![14, r_d, 5, eff_off], st)
            } else {
                {
                    let __th_1 = st;
                    let __th_2 = xa_be_x64_emit(vec![4, r_d, eff_off], __th_1);
                    xa_be_x64_emit(vec![23, r_d, 5], __th_2)
                }
            };
            xa_be_x64_store_gpr(d0_xloc, r_d, st1)
        }
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.l*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_ll(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if ((opstr == "l.load") || (opstr == "l.load.imm")) {
        xa_be_x64_emit_load(d0_xloc, args, d0_ty, None, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.loadx") {
        xa_be_x64_emit_loadx(d0_xloc, args, d0_ty, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.lt") {
        xa_be_x64_emit_cmp_b1("l", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.le") {
        xa_be_x64_emit_cmp_b1("le", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "l.load.vol") || (opstr == "l.load.acq") || (opstr == "l.load.sc")) {
        xa_be_x64_emit_load(
            d0_xloc,
            args,
            d0_ty,
            ((opstr == "l.load.acq") || (opstr == "l.load.sc")),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `v` dispatch arm extracted from `xa-be-x64-lower-inst-op` to keep the main dispatcher under the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_v(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    let fast = xa_be_x64_emit_v_fast(opstr, args, d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, st);
    if (!fast.is_none()) {
        fast
    } else if al_truthy(&(xa_be_x64_v_wide_inst_p(opstr, args, d0_ty, valtbl))) {
        panic!("{}", concat("x64 SIMD: 256-bit ", concat(opstr, concat(" has no lowering for these operands (it needs register-resident vectors and a supported op and lane type): dst ", concat(format_sexp(d0_xloc), concat(" args ", format_sexp(args)))))));
    } else if (opstr == "v.load") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        xa_be_x64_emit_v_load(d0_xloc, d0_ty, rem, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "v.store") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        let vty = if al_truthy(&(has_ty)) {
            xa_air_v_op_arg1(head(args))
        } else {
            xa_air_v_op_type(nth(2, rem), valtbl)
        };
        xa_be_x64_emit_v_store(vty, rem, loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "v.add") ||
        (opstr == "v.sub") ||
        (opstr == "v.mul") ||
        (opstr == "v.min") ||
        (opstr == "v.max") ||
        (opstr == "v.cmpeq") ||
        (opstr == "v.cmpgt") ||
        (opstr == "v.div")) {
        xa_be_x64_emit_v_binop(opstr, d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "v.sqrt") {
        xa_be_x64_emit_v_sqrt_mem(d0_xloc, head(args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "v.sdot") {
        xa_be_x64_emit_vsdot(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "v.f16.widen") || (opstr == "v.f16.narrow")) {
        xa_be_x64_emit_f16(ins, d0_xloc, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "v.fma") {
        xa_be_x64_emit_v_fma(ins, d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "v.movemask") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(&(has_ty)) { nth(1, args) } else { head(args) });
        xa_be_x64_emit_v_movemask(d0_xloc, src_op, valtbl, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "v.broadcast") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(&(has_ty)) { nth(1, args) } else { head(args) });
        xa_be_x64_emit_v_broadcast(d0_xloc, d0_ty, src_op, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "v.reduce") {
        xa_be_x64_emit_v_reduce(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "v.or") || (opstr == "v.and") || (opstr == "v.xor")) {
        xa_be_x64_emit_xmm_binop_ex((if (opstr == "v.or") { 83 } else { (if (opstr == "v.and") { 195 } else { 168 }) }), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, "i64", None, true)
    } else if (opstr == "v.widen") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(&(has_ty)) { nth(1, args) } else { head(args) });
        xa_be_x64_emit_v_widen_mem(src_op, d0_xloc, d0_ty, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "v.extract") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        xa_be_x64_emit_v_extract_mem(nth(0, rem), xa_air_v_op_arg1(nth(1, rem)), d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, data_map, st)
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `h` dispatch arm extracted from `xa-be-x64-lower-inst-op` to keep the main dispatcher under the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_h(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "h.const") {
        xa_be_x64_store_const_xloc(d0_xloc, head(args), true, data_map, st)
    } else if (opstr == "h.refine") {
        xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
    } else if (opstr == "h.clo.new") {
        xa_be_x64_emit_clo_new(d0_xloc, args, ctx[0], loc_map, vmap, fr, data_map, st)
    } else if (opstr == "h.mv.call") {
        xa_be_x64_emit_call_clo(dsts, args, loc_map, vmap, fr, valtbl, data_map, st)
    } else if (opstr == "h.arena.enter") {
        xa_be_x64_emit(vec![9, "rt_arena_enter"], st)
    } else if (opstr == "h.arena.exit") {
        xa_be_x64_emit_arena_exit(dsts, args, ipos, ctx[5], loc_map, vmap, fr, data_map, st)
    } else if (opstr == "h.catch.enter") {
        xa_be_x64_emit_catch_enter(args, ctx[6], ctx[7], st)
    } else if (opstr == "h.catch.exit") {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![70, 11, 208], __th_1);
        let __th_3 = xa_be_x64_emit(vec![2, 11, 11, 0], __th_2);
        xa_be_x64_emit(vec![71, 208, 11], __th_3)
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `c` dispatch arm extracted from `xa-be-x64-lower-inst-op` (argument setup, call, results; see
/// `xa-be-x64-lower-inst-op-c` for the cold-block save plan around it).
pub fn xa_be_x64_lower_call_op(ins: Val, ctx: Val, st: Val, opstr: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val) -> Val {
    let rdsts = xa_be_x64_mv_live_dsts(dsts, ctx[8]);
    if ((opstr == "call") || (opstr == "call.u")) {
        let cname = xa_air_v_callee_name(args);
        let flbl = xa_be_x64_fn_lbl(cname, ctx[0]);
        let exact_p = (
            (xa_list_len(rdsts) > 1) &&
            (!(xa_air_v_get_attr(xa_air_inst_attrs(ins), "mv-exact")).is_none())
        );
        let st0 = if ((xa_list_len(rdsts) > 1) && (!al_truthy(&(exact_p)))) {
            xa_be_x64_emit(vec![150, 224, 0], st)
        } else {
            st
        };
        let st1 = {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit_fixed_args_setup(tail(args), None, valtbl, loc_map, vmap, fr, data_map, __th_1);
            xa_be_x64_emit(vec![9, flbl], __th_2)
        };
        if al_truthy(&(exact_p)) {
            xa_be_x64_emit_recv_exact(rdsts, loc_map, vmap, fr, st1)
        } else {
            xa_be_x64_mv_post_clear(dsts, rdsts, xa_be_x64_emit_recv_results(rdsts, loc_map, vmap, fr, st1))
        }
    } else if (opstr == "call.rt") {
        xa_be_x64_mv_post_clear(
            dsts,
            rdsts,
            xa_be_x64_emit_call_rt(rdsts, args, loc_map, vmap, fr, valtbl, data_map, st)
        )
    } else if (opstr == "call.ext") {
        let td = (if (ctx.len() > 13) { ctx[13] } else { None });
        xa_be_x64_emit_call_ext_td(dsts, args, loc_map, vmap, fr, valtbl, data_map, td, st)
    } else if (opstr == "call.ext.raw") {
        let td = (if (ctx.len() > 13) { ctx[13] } else { None });
        xa_be_x64_emit_call_ext_raw_td(dsts, args, loc_map, vmap, fr, valtbl, data_map, td, st)
    } else if (opstr == "call.clo") {
        xa_be_x64_mv_post_clear(
            dsts,
            rdsts,
            xa_be_x64_emit_call_clo(rdsts, args, loc_map, vmap, fr, valtbl, data_map, st)
        )
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

