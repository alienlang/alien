// [Alien pure view (rust) | 12 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Encode a 3-register ARMv8 instruction word `(base | rm<<16 | rn<<5 | rd)` as `(raw-u32 w)`.
// local
fn xa_r4a_r3(base: Val, rd: Val, rn: Val, rm: Val) -> Val {
    vec![sym("raw-u32"), (base | (al_wrap((rm << 16)) | (al_wrap((rn << 5)) | rd)))]
}

/// Encode a 2-register ARMv8 instruction word `(base | rn<<5 | rd)` as `(raw-u32 w)`.
// local
fn xa_r4a_r2(base: Val, rd: Val, rn: Val) -> Val {
    vec![sym("raw-u32"), (base | (al_wrap((rn << 5)) | rd))]
}

/// Emit one NEON 16B/iter byte-op loop onto reversed accumulator `acc` (x1=dst, x2=a, x3=b, x4=cnt16).
// local
fn xa_r4a_byte_op_arm(acc: Val, lhead: Val, ins: Val, ldone: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("lbl"), lhead], __th_1);
    let __th_3 = cons(xa_r4a_r2(1019282432, 0, 2), __th_2);
    let __th_4 = cons(xa_r4a_r2(1019282432, 1, 3), __th_3);
    let __th_5 = cons(ins, __th_4);
    let __th_6 = cons(xa_r4a_r2(1015088128, 0, 1), __th_5);
    let __th_7 = cons(vec![sym("sub-i"), 4, 4, 16], __th_6);
    let __th_8 = cons(vec![sym("cbnz"), 4, lhead], __th_7);
    cons(vec![sym("b"), ldone], __th_8)
}

/// Emit `rt_r4_byte_op_hw(x0=op, x1=dst, x2=a, x3=b, x4=cnt16, x5=mode) -> x0=0`.
// local
fn xa_r4a_byte_op_ir(lbl: Val) -> Val {
    let a0 = {
        let __th_1 = vec![vec![sym("lbl"), lbl]];
        let __th_2 = cons(vec![sym("cmp-i"), 0, 0], __th_1);
        let __th_3 = cons(vec![sym("bcond"), "eq", ".Lr4b_0"], __th_2);
        let __th_4 = cons(vec![sym("cmp-i"), 0, 1], __th_3);
        let __th_5 = cons(vec![sym("bcond"), "eq", ".Lr4b_1"], __th_4);
        let __th_6 = cons(vec![sym("cmp-i"), 0, 2], __th_5);
        let __th_7 = cons(vec![sym("bcond"), "eq", ".Lr4b_2"], __th_6);
        let __th_8 = cons(vec![sym("cmp-i"), 0, 3], __th_7);
        let __th_9 = cons(vec![sym("bcond"), "eq", ".Lr4b_3"], __th_8);
        let __th_10 = cons(vec![sym("cmp-i"), 0, 4], __th_9);
        let __th_11 = cons(vec![sym("bcond"), "eq", ".Lr4b_4"], __th_10);
        cons(vec![sym("b"), ".Lr4b_5"], __th_11)
    };
    let a1 = xa_r4a_byte_op_arm(a0, ".Lr4b_0", vec![sym("v-add"), sym("b16"), 0, 0, 1], ".Lr4b_done");
    let a2 = xa_r4a_byte_op_arm(a1, ".Lr4b_1", vec![sym("v-sub"), sym("b16"), 0, 0, 1], ".Lr4b_done");
    let a3 = xa_r4a_byte_op_arm(a2, ".Lr4b_2", xa_r4a_r3(1847591936, 0, 0, 1), ".Lr4b_done");
    let a4 = xa_r4a_byte_op_arm(a3, ".Lr4b_3", xa_r4a_r3(1847620608, 0, 0, 1), ".Lr4b_done");
    let a5 = xa_r4a_byte_op_arm(a4, ".Lr4b_4", xa_r4a_r3(1847618560, 0, 0, 1), ".Lr4b_done");
    let a6 = xa_r4a_byte_op_arm(a5, ".Lr4b_5", xa_r4a_r3(1847616512, 0, 0, 1), ".Lr4b_done");
    reverse(
        {
            let __th_1 = a6;
            let __th_2 = cons(vec![sym("lbl"), ".Lr4b_done"], __th_1);
            let __th_3 = cons(vec![sym("movz"), 0, 0, 0], __th_2);
            let __th_4 = cons(vec![sym("str-x"), 31, 28, 224], __th_3);
            cons(vec![sym("ret")], __th_4)
        }
    )
}

/// Emit `rt_r4_swizzle4_hw(x0=dst, x1=src, x2=perm, x3=cnt_px4, x4=mode) -> x0=0`.
/// Builds 16B TBL index mask (`[sp..sp+15]`) and OR-0xff mask (`[sp+16..sp+31]`), then runs NEON 4 px/iter.
// local
fn xa_r4a_swizzle4_ir(lbl: Val) -> Val {
    reverse(
        {
            let __th_1 = vec![vec![sym("lbl"), lbl]];
            let __th_2 = cons(vec![sym("sub-i"), 31, 31, 32], __th_1);
            let __th_3 = cons(vec![sym("add-i"), 17, 31, 0], __th_2);
            let __th_4 = cons(vec![sym("movz"), 5, 0, 0], __th_3);
            let __th_5 = cons(vec![sym("lbl"), ".Lr4sw_m"], __th_4);
            let __th_6 = cons(vec![sym("ubfm"), 6, 5, 0, 1], __th_5);
            let __th_7 = cons(vec![sym("add-r"), 7, 6, 6], __th_6);
            let __th_8 = cons(vec![sym("add-r"), 7, 7, 6], __th_7);
            let __th_9 = cons(vec![sym("lsrv"), 8, 2, 7], __th_8);
            let __th_10 = cons(vec![sym("ubfm"), 8, 8, 0, 2], __th_9);
            let __th_11 = cons(vec![sym("ubfm"), 9, 5, 2, 63], __th_10);
            let __th_12 = cons(vec![sym("ubfm"), 9, 9, 62, 61], __th_11);
            let __th_13 = cons(vec![sym("cmp-i"), 8, 4], __th_12);
            let __th_14 = cons(vec![sym("bcond"), "ge", ".Lr4sw_c"], __th_13);
            let __th_15 = cons(vec![sym("add-r"), 8, 8, 9], __th_14);
            let __th_16 = cons(vec![sym("add-r"), 10, 17, 5], __th_15);
            let __th_17 = cons(vec![sym("str-b"), 8, 10, 0], __th_16);
            let __th_18 = cons(vec![sym("str-b"), 31, 10, 16], __th_17);
            let __th_19 = cons(vec![sym("b"), ".Lr4sw_n"], __th_18);
            let __th_20 = cons(vec![sym("lbl"), ".Lr4sw_c"], __th_19);
            let __th_21 = cons(vec![sym("movz"), 11, 255, 0], __th_20);
            let __th_22 = cons(vec![sym("add-r"), 10, 17, 5], __th_21);
            let __th_23 = cons(vec![sym("str-b"), 11, 10, 0], __th_22);
            let __th_24 = cons(vec![sym("cmp-i"), 8, 5], __th_23);
            let __th_25 = cons(vec![sym("bcond"), "eq", ".Lr4sw_ff"], __th_24);
            let __th_26 = cons(vec![sym("str-b"), 31, 10, 16], __th_25);
            let __th_27 = cons(vec![sym("b"), ".Lr4sw_n"], __th_26);
            let __th_28 = cons(vec![sym("lbl"), ".Lr4sw_ff"], __th_27);
            let __th_29 = cons(vec![sym("str-b"), 11, 10, 16], __th_28);
            let __th_30 = cons(vec![sym("lbl"), ".Lr4sw_n"], __th_29);
            let __th_31 = cons(vec![sym("add-i"), 5, 5, 1], __th_30);
            let __th_32 = cons(vec![sym("cmp-i"), 5, 16], __th_31);
            let __th_33 = cons(vec![sym("bcond"), "lo", ".Lr4sw_m"], __th_32);
            let __th_34 = cons(vec![sym("ldr-q"), 1, 31, 0], __th_33);
            let __th_35 = cons(vec![sym("ldr-q"), 2, 31, 16], __th_34);
            let __th_36 = cons(vec![sym("lbl"), ".Lr4sw_lp"], __th_35);
            let __th_37 = cons(xa_r4a_r2(1019282432, 0, 1), __th_36);
            let __th_38 = cons(xa_r4a_r3(1308622848, 0, 0, 1), __th_37);
            let __th_39 = cons(vec![sym("v-orr"), sym("b16"), 0, 0, 2], __th_38);
            let __th_40 = cons(xa_r4a_r2(1015088128, 0, 0), __th_39);
            let __th_41 = cons(vec![sym("sub-i"), 3, 3, 4], __th_40);
            let __th_42 = cons(vec![sym("cbnz"), 3, ".Lr4sw_lp"], __th_41);
            let __th_43 = cons(vec![sym("add-i"), 31, 31, 32], __th_42);
            let __th_44 = cons(vec![sym("movz"), 0, 0, 0], __th_43);
            let __th_45 = cons(vec![sym("str-x"), 31, 28, 224], __th_44);
            cons(vec![sym("ret")], __th_45)
        }
    )
}

/// Emit `rt_r4_deinterleave_hw(x0=dst, x1=dstr, x2=src, x3=ch, x4=cnt16, x5=mode) -> x0=0`.
/// Native ARMv8 NEON `ld2`/`ld3`/`ld4` 16 pixels/iter.
// local
fn xa_r4a_deinterleave_ir(lbl: Val) -> Val {
    reverse(
        {
            let __th_1 = vec![vec![sym("lbl"), lbl]];
            let __th_2 = cons(vec![sym("add-r"), 6, 0, 1], __th_1);
            let __th_3 = cons(vec![sym("add-r"), 7, 6, 1], __th_2);
            let __th_4 = cons(vec![sym("add-r"), 8, 7, 1], __th_3);
            let __th_5 = cons(vec![sym("cmp-i"), 3, 2], __th_4);
            let __th_6 = cons(vec![sym("bcond"), "eq", ".Lr4d_2"], __th_5);
            let __th_7 = cons(vec![sym("cmp-i"), 3, 3], __th_6);
            let __th_8 = cons(vec![sym("bcond"), "eq", ".Lr4d_3"], __th_7);
            let __th_9 = cons(vec![sym("lbl"), ".Lr4d_4"], __th_8);
            let __th_10 = cons(xa_r4a_r2(1289682944, 0, 2), __th_9);
            let __th_11 = cons(xa_r4a_r2(1015088128, 0, 0), __th_10);
            let __th_12 = cons(xa_r4a_r2(1015088128, 1, 6), __th_11);
            let __th_13 = cons(xa_r4a_r2(1015088128, 2, 7), __th_12);
            let __th_14 = cons(xa_r4a_r2(1015088128, 3, 8), __th_13);
            let __th_15 = cons(vec![sym("sub-i"), 4, 4, 16], __th_14);
            let __th_16 = cons(vec![sym("cbnz"), 4, ".Lr4d_4"], __th_15);
            let __th_17 = cons(vec![sym("b"), ".Lr4d_ok"], __th_16);
            let __th_18 = cons(vec![sym("lbl"), ".Lr4d_2"], __th_17);
            let __th_19 = cons(xa_r4a_r2(1289715712, 0, 2), __th_18);
            let __th_20 = cons(xa_r4a_r2(1015088128, 0, 0), __th_19);
            let __th_21 = cons(xa_r4a_r2(1015088128, 1, 6), __th_20);
            let __th_22 = cons(vec![sym("sub-i"), 4, 4, 16], __th_21);
            let __th_23 = cons(vec![sym("cbnz"), 4, ".Lr4d_2"], __th_22);
            let __th_24 = cons(vec![sym("b"), ".Lr4d_ok"], __th_23);
            let __th_25 = cons(vec![sym("lbl"), ".Lr4d_3"], __th_24);
            let __th_26 = cons(xa_r4a_r2(1289699328, 0, 2), __th_25);
            let __th_27 = cons(xa_r4a_r2(1015088128, 0, 0), __th_26);
            let __th_28 = cons(xa_r4a_r2(1015088128, 1, 6), __th_27);
            let __th_29 = cons(xa_r4a_r2(1015088128, 2, 7), __th_28);
            let __th_30 = cons(vec![sym("sub-i"), 4, 4, 16], __th_29);
            let __th_31 = cons(vec![sym("cbnz"), 4, ".Lr4d_3"], __th_30);
            let __th_32 = cons(vec![sym("lbl"), ".Lr4d_ok"], __th_31);
            let __th_33 = cons(vec![sym("movz"), 0, 0, 0], __th_32);
            let __th_34 = cons(vec![sym("str-x"), 31, 28, 224], __th_33);
            cons(vec![sym("ret")], __th_34)
        }
    )
}

/// Emit `rt_r4_interleave_hw(x0=dst, x1=src, x2=sstr, x3=ch, x4=cnt16, x5=mode) -> x0=0`.
/// Native ARMv8 NEON `st2`/`st3`/`st4` 16 pixels/iter.
// local
fn xa_r4a_interleave_ir(lbl: Val) -> Val {
    reverse(
        {
            let __th_1 = vec![vec![sym("lbl"), lbl]];
            let __th_2 = cons(vec![sym("add-r"), 6, 1, 2], __th_1);
            let __th_3 = cons(vec![sym("add-r"), 7, 6, 2], __th_2);
            let __th_4 = cons(vec![sym("add-r"), 8, 7, 2], __th_3);
            let __th_5 = cons(vec![sym("cmp-i"), 3, 2], __th_4);
            let __th_6 = cons(vec![sym("bcond"), "eq", ".Lr4i_2"], __th_5);
            let __th_7 = cons(vec![sym("cmp-i"), 3, 3], __th_6);
            let __th_8 = cons(vec![sym("bcond"), "eq", ".Lr4i_3"], __th_7);
            let __th_9 = cons(vec![sym("lbl"), ".Lr4i_4"], __th_8);
            let __th_10 = cons(xa_r4a_r2(1019282432, 0, 1), __th_9);
            let __th_11 = cons(xa_r4a_r2(1019282432, 1, 6), __th_10);
            let __th_12 = cons(xa_r4a_r2(1019282432, 2, 7), __th_11);
            let __th_13 = cons(xa_r4a_r2(1019282432, 3, 8), __th_12);
            let __th_14 = cons(xa_r4a_r2(1285488640, 0, 0), __th_13);
            let __th_15 = cons(vec![sym("sub-i"), 4, 4, 16], __th_14);
            let __th_16 = cons(vec![sym("cbnz"), 4, ".Lr4i_4"], __th_15);
            let __th_17 = cons(vec![sym("b"), ".Lr4i_ok"], __th_16);
            let __th_18 = cons(vec![sym("lbl"), ".Lr4i_2"], __th_17);
            let __th_19 = cons(xa_r4a_r2(1019282432, 0, 1), __th_18);
            let __th_20 = cons(xa_r4a_r2(1019282432, 1, 6), __th_19);
            let __th_21 = cons(xa_r4a_r2(1285521408, 0, 0), __th_20);
            let __th_22 = cons(vec![sym("sub-i"), 4, 4, 16], __th_21);
            let __th_23 = cons(vec![sym("cbnz"), 4, ".Lr4i_2"], __th_22);
            let __th_24 = cons(vec![sym("b"), ".Lr4i_ok"], __th_23);
            let __th_25 = cons(vec![sym("lbl"), ".Lr4i_3"], __th_24);
            let __th_26 = cons(xa_r4a_r2(1019282432, 0, 1), __th_25);
            let __th_27 = cons(xa_r4a_r2(1019282432, 1, 6), __th_26);
            let __th_28 = cons(xa_r4a_r2(1019282432, 2, 7), __th_27);
            let __th_29 = cons(xa_r4a_r2(1285505024, 0, 0), __th_28);
            let __th_30 = cons(vec![sym("sub-i"), 4, 4, 16], __th_29);
            let __th_31 = cons(vec![sym("cbnz"), 4, ".Lr4i_3"], __th_30);
            let __th_32 = cons(vec![sym("lbl"), ".Lr4i_ok"], __th_31);
            let __th_33 = cons(vec![sym("movz"), 0, 0, 0], __th_32);
            let __th_34 = cons(vec![sym("str-x"), 31, 28, 224], __th_33);
            cons(vec![sym("ret")], __th_34)
        }
    )
}

/// Emit NEON lane-loader for `rt_r4_macc_u8_hw`: loads 16 u8s from `[x9]` with stride `x10` into `v16`.
// local
fn xa_r4a_macc_load(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("cmp-i"), 10, 1], __th_1);
    let __th_3 = cons(vec![sym("bcond"), "eq", ".Lr4m_s1"], __th_2);
    let __th_4 = cons(vec![sym("add-i"), 11, 10, 4], __th_3);
    let __th_5 = cons(vec![sym("cbz"), 11, ".Lr4m_sm4"], __th_4);
    let __th_6 = cons(vec![sym("add-i"), 11, 10, 2], __th_5);
    let __th_7 = cons(vec![sym("cbz"), 11, ".Lr4m_sm2"], __th_6);
    let __th_8 = cons(vec![sym("cmp-i"), 10, 0], __th_7);
    let __th_9 = cons(vec![sym("bcond"), "eq", ".Lr4m_s0"], __th_8);
    let __th_10 = cons(vec![sym("cmp-i"), 10, 2], __th_9);
    let __th_11 = cons(vec![sym("bcond"), "eq", ".Lr4m_s2"], __th_10);
    let __th_12 = cons(vec![sym("cmp-i"), 10, 3], __th_11);
    let __th_13 = cons(vec![sym("bcond"), "eq", ".Lr4m_s3"], __th_12);
    let __th_14 = cons(xa_r4a_r2(1289682944, 16, 9), __th_13);
    let __th_15 = cons(vec![sym("b"), ".Lr4m_ld"], __th_14);
    let __th_16 = cons(vec![sym("lbl"), ".Lr4m_s1"], __th_15);
    let __th_17 = cons(xa_r4a_r2(1019282432, 16, 9), __th_16);
    let __th_18 = cons(vec![sym("b"), ".Lr4m_ld"], __th_17);
    let __th_19 = cons(vec![sym("lbl"), ".Lr4m_sm4"], __th_18);
    let __th_20 = cons(xa_r4a_r2(1019282432, 16, 9), __th_19);
    let __th_21 = cons(xa_r4a_r3(1308622848, 16, 16, 7), __th_20);
    let __th_22 = cons(vec![sym("b"), ".Lr4m_ld"], __th_21);
    let __th_23 = cons(vec![sym("lbl"), ".Lr4m_sm2"], __th_22);
    let __th_24 = cons(xa_r4a_r2(4232086528, 16, 9), __th_23);
    let __th_25 = cons(xa_r4a_r3(1308637184, 16, 16, 16), __th_24);
    let __th_26 = cons(vec![sym("b"), ".Lr4m_ld"], __th_25);
    let __th_27 = cons(vec![sym("lbl"), ".Lr4m_s0"], __th_26);
    let __th_28 = cons(vec![sym("ldr-b"), 11, 9, 0], __th_27);
    let __th_29 = cons(xa_r4a_r2(1308691456, 16, 11), __th_28);
    let __th_30 = cons(vec![sym("b"), ".Lr4m_ld"], __th_29);
    let __th_31 = cons(vec![sym("lbl"), ".Lr4m_s2"], __th_30);
    let __th_32 = cons(xa_r4a_r2(1289715712, 16, 9), __th_31);
    let __th_33 = cons(vec![sym("b"), ".Lr4m_ld"], __th_32);
    let __th_34 = cons(vec![sym("lbl"), ".Lr4m_s3"], __th_33);
    let __th_35 = cons(xa_r4a_r2(1289699328, 16, 9), __th_34);
    cons(vec![sym("lbl"), ".Lr4m_ld"], __th_35)
}

/// Emit `rt_r4_macc_u8_hw(x0=dst, x1=ptrs, x2=spec, x3=cnt16, x4=mode) -> x0=0`.
/// Unified 32-bit NEON `mla.4s` handling all |c_k| <= 65535 and all st_k in {0,1,2,3,4,-2,-4} at 16 B/iter.
// local
fn xa_r4a_macc_u8_ir(lbl: Val) -> Val {
    let a0 = xa_be_a64_emit_imm64_onto(
        6,
        1012760212052510728,
        xa_be_a64_emit_imm64_onto(
            5,
            434038829347897344,
            cons(vec![sym("sub-i"), 31, 31, 48], vec![vec![sym("lbl"), lbl]])
        )
    );
    let a1 = {
        let __th_1 = a0;
        let __th_2 = cons(vec![sym("add-i"), 17, 31, 0], __th_1);
        let __th_3 = cons(vec![sym("str-x"), 5, 31, 32], __th_2);
        let __th_4 = cons(vec![sym("str-x"), 6, 31, 40], __th_3);
        let __th_5 = cons(vec![sym("ldr-q"), 7, 31, 32], __th_4);
        let __th_6 = cons(vec![sym("ldr-x"), 5, 1, 0], __th_5);
        let __th_7 = cons(vec![sym("str-x"), 5, 31, 0], __th_6);
        let __th_8 = cons(vec![sym("ldr-x"), 5, 1, 8], __th_7);
        let __th_9 = cons(vec![sym("str-x"), 5, 31, 8], __th_8);
        let __th_10 = cons(vec![sym("ldr-x"), 5, 1, 16], __th_9);
        let __th_11 = cons(vec![sym("str-x"), 5, 31, 16], __th_10);
        let __th_12 = cons(vec![sym("ldr-x"), 5, 1, 24], __th_11);
        let __th_13 = cons(vec![sym("str-x"), 5, 31, 24], __th_12);
        let __th_14 = cons(vec![sym("ldr-x"), 5, 2, 80], __th_13);
        let __th_15 = cons(xa_r4a_r2(1308888064, 5, 5), __th_14);
        let __th_16 = cons(vec![sym("ldr-x"), 6, 2, 88], __th_15);
        let __th_17 = cons(vec![sym("sub-r"), 6, 31, 6], __th_16);
        let __th_18 = cons(xa_r4a_r2(1308888064, 6, 6), __th_17);
        let __th_19 = cons(vec![sym("ldr-x"), 12, 2, 0], __th_18);
        let __th_20 = cons(vec![sym("lbl"), ".Lr4m_out"], __th_19);
        let __th_21 = cons(vec![sym("v-mov"), 0, 5], __th_20);
        let __th_22 = cons(vec![sym("v-mov"), 1, 5], __th_21);
        let __th_23 = cons(vec![sym("v-mov"), 2, 5], __th_22);
        let __th_24 = cons(vec![sym("v-mov"), 3, 5], __th_23);
        let __th_25 = cons(vec![sym("movz"), 8, 0, 0], __th_24);
        let __th_26 = cons(vec![sym("lbl"), ".Lr4m_in"], __th_25);
        let __th_27 = cons(vec![sym("ubfm"), 13, 8, 61, 60], __th_26);
        let __th_28 = cons(vec![sym("add-r"), 14, 17, 13], __th_27);
        let __th_29 = cons(vec![sym("ldr-x"), 9, 14, 0], __th_28);
        let __th_30 = cons(vec![sym("add-r"), 15, 2, 13], __th_29);
        cons(vec![sym("ldr-x"), 10, 15, 48], __th_30)
    };
    let a2 = xa_r4a_macc_load(a1);
    reverse(
        {
            let __th_1 = a2;
            let __th_2 = cons(vec![sym("str-x"), 9, 14, 0], __th_1);
            let __th_3 = cons(vec![sym("ldr-x"), 11, 15, 16], __th_2);
            let __th_4 = cons(xa_r4a_r2(1308888064, 4, 11), __th_3);
            let __th_5 = cons(xa_r4a_r2(789095424, 21, 16), __th_4);
            let __th_6 = cons(xa_r4a_r2(1862837248, 22, 16), __th_5);
            let __th_7 = cons(xa_r4a_r2(789619712, 17, 21), __th_6);
            let __th_8 = cons(vec![sym("v-mla"), sym("s4"), 0, 17, 4], __th_7);
            let __th_9 = cons(xa_r4a_r2(1863361536, 18, 21), __th_8);
            let __th_10 = cons(vec![sym("v-mla"), sym("s4"), 1, 18, 4], __th_9);
            let __th_11 = cons(xa_r4a_r2(789619712, 19, 22), __th_10);
            let __th_12 = cons(vec![sym("v-mla"), sym("s4"), 2, 19, 4], __th_11);
            let __th_13 = cons(xa_r4a_r2(1863361536, 20, 22), __th_12);
            let __th_14 = cons(vec![sym("v-mla"), sym("s4"), 3, 20, 4], __th_13);
            let __th_15 = cons(vec![sym("add-i"), 8, 8, 1], __th_14);
            let __th_16 = cons(vec![sym("cmp-r"), 8, 12], __th_15);
            let __th_17 = cons(vec![sym("bcond"), "lo", ".Lr4m_in"], __th_16);
            let __th_18 = cons(xa_r4a_r3(1319126016, 0, 0, 6), __th_17);
            let __th_19 = cons(xa_r4a_r3(1319126016, 1, 1, 6), __th_18);
            let __th_20 = cons(xa_r4a_r3(1319126016, 2, 2, 6), __th_19);
            let __th_21 = cons(xa_r4a_r3(1319126016, 3, 3, 6), __th_20);
            let __th_22 = cons(xa_r4a_r2(241256448, 0, 0), __th_21);
            let __th_23 = cons(xa_r4a_r2(1314998272, 0, 1), __th_22);
            let __th_24 = cons(xa_r4a_r2(241256448, 2, 2), __th_23);
            let __th_25 = cons(xa_r4a_r2(1314998272, 2, 3), __th_24);
            let __th_26 = cons(xa_r4a_r2(773924864, 0, 0), __th_25);
            let __th_27 = cons(xa_r4a_r2(1847666688, 0, 2), __th_26);
            let __th_28 = cons(xa_r4a_r2(1015088128, 0, 0), __th_27);
            let __th_29 = cons(vec![sym("sub-i"), 3, 3, 16], __th_28);
            let __th_30 = cons(vec![sym("cbnz"), 3, ".Lr4m_out"], __th_29);
            let __th_31 = cons(vec![sym("add-i"), 31, 31, 48], __th_30);
            let __th_32 = cons(vec![sym("movz"), 0, 0, 0], __th_31);
            let __th_33 = cons(vec![sym("str-x"), 31, 28, 224], __th_32);
            cons(vec![sym("ret")], __th_33)
        }
    )
}

/// Emit `rt_r4_resample_h_hw(x0=dst16, x1=src, x2=tidx, x3=tw, x4=toff, x5=params) -> x0=0`.
/// NEON ch==4 horizontal resampler with exact 64-bit `smlal`/`smlal2` accumulators + deterministic clamp_i32.
// local
fn xa_r4a_resample_h_ir(lbl: Val) -> Val {
    reverse(
        {
            let __th_1 = vec![vec![sym("lbl"), lbl]];
            let __th_2 = cons(vec![sym("sub-i"), 31, 31, 32], __th_1);
            let __th_3 = cons(vec![sym("add-i"), 17, 31, 0], __th_2);
            let __th_4 = cons(vec![sym("ldr-x"), 6, 5, 0], __th_3);
            let __th_5 = cons(vec![sym("ldr-x"), 7, 5, 16], __th_4);
            let __th_6 = cons(vec![sym("ldr-x"), 8, 5, 24], __th_5);
            let __th_7 = cons(vec![sym("ldr-x"), 9, 5, 32], __th_6);
            let __th_8 = cons(vec![sym("movz"), 10, 0, 0], __th_7);
            let __th_9 = cons(vec![sym("lbl"), ".Lr4rh_d"], __th_8);
            let __th_10 = cons(vec![sym("cmp-r"), 10, 6], __th_9);
            let __th_11 = cons(vec![sym("bcond"), "hs", ".Lr4rh_ok"], __th_10);
            let __th_12 = cons(vec![sym("ubfm"), 11, 10, 61, 60], __th_11);
            let __th_13 = cons(vec![sym("add-r"), 11, 4, 11], __th_12);
            let __th_14 = cons(vec![sym("ldr-x"), 12, 11, 0], __th_13);
            let __th_15 = cons(vec![sym("ldr-x"), 13, 11, 8], __th_14);
            let __th_16 = cons(vec![sym("v-movi0"), 0], __th_15);
            let __th_17 = cons(vec![sym("v-movi0"), 1], __th_16);
            let __th_18 = cons(vec![sym("lbl"), ".Lr4rh_t"], __th_17);
            let __th_19 = cons(vec![sym("cmp-r"), 12, 13], __th_18);
            let __th_20 = cons(vec![sym("bcond"), "hs", ".Lr4rh_fin"], __th_19);
            let __th_21 = cons(vec![sym("ubfm"), 14, 12, 61, 60], __th_20);
            let __th_22 = cons(vec![sym("add-r"), 15, 2, 14], __th_21);
            let __th_23 = cons(vec![sym("ldr-x"), 15, 15, 0], __th_22);
            let __th_24 = cons(vec![sym("ubfm"), 15, 15, 62, 61], __th_23);
            let __th_25 = cons(vec![sym("add-r"), 15, 1, 15], __th_24);
            let __th_26 = cons(xa_r4a_r2(3175088128, 2, 15), __th_25);
            let __th_27 = cons(xa_r4a_r2(789095424, 2, 2), __th_26);
            let __th_28 = cons(xa_r4a_r2(789619712, 2, 2), __th_27);
            let __th_29 = cons(vec![sym("add-r"), 15, 3, 14], __th_28);
            let __th_30 = cons(vec![sym("ldr-x"), 15, 15, 0], __th_29);
            let __th_31 = cons(xa_r4a_r2(1308888064, 3, 15), __th_30);
            let __th_32 = cons(xa_r4a_r3(245399552, 0, 2, 3), __th_31);
            let __th_33 = cons(xa_r4a_r3(1319141376, 1, 2, 3), __th_32);
            let __th_34 = cons(vec![sym("add-i"), 12, 12, 1], __th_33);
            let __th_35 = cons(vec![sym("b"), ".Lr4rh_t"], __th_34);
            let __th_36 = cons(vec![sym("lbl"), ".Lr4rh_fin"], __th_35);
            let __th_37 = cons(vec![sym("str-q"), 0, 31, 0], __th_36);
            let __th_38 = cons(vec![sym("str-q"), 1, 31, 16], __th_37);
            let __th_39 = cons(vec![sym("movz"), 12, 0, 0], __th_38);
            let __th_40 = cons(vec![sym("lbl"), ".Lr4rh_c"], __th_39);
            let __th_41 = cons(vec![sym("ubfm"), 14, 12, 61, 60], __th_40);
            let __th_42 = cons(vec![sym("add-r"), 14, 17, 14], __th_41);
            let __th_43 = cons(vec![sym("ldr-x"), 15, 14, 0], __th_42);
            let __th_44 = cons(vec![sym("cbnz"), 7, ".Lr4rh_div"], __th_43);
            let __th_45 = cons(vec![sym("add-r"), 15, 15, 8], __th_44);
            let __th_46 = cons(vec![sym("asrv"), 15, 15, 9], __th_45);
            let __th_47 = cons(vec![sym("b"), ".Lr4rh_cl"], __th_46);
            let __th_48 = cons(vec![sym("lbl"), ".Lr4rh_div"], __th_47);
            let __th_49 = cons(vec![sym("ubfm"), 15, 15, 56, 55], __th_48);
            let __th_50 = cons(vec![sym("add-r"), 15, 15, 8], __th_49);
            let __th_51 = cons(vec![sym("udiv"), 15, 15, 9], __th_50);
            let __th_52 = cons(vec![sym("lbl"), ".Lr4rh_cl"], __th_51);
            let __th_53 = cons(vec![sym("movn"), 16, 0, 0], __th_52);
            let __th_54 = cons(vec![sym("ubfm"), 16, 16, 33, 32], __th_53);
            let __th_55 = cons(vec![sym("cmp-r"), 15, 16], __th_54);
            let __th_56 = cons(vec![sym("bcond"), "ge", ".Lr4rh_hi"], __th_55);
            let __th_57 = cons(vec![sym("mov-rr"), 15, 16], __th_56);
            let __th_58 = cons(vec![sym("lbl"), ".Lr4rh_hi"], __th_57);
            let __th_59 = cons(vec![sym("movz"), 16, 32767, 1], __th_58);
            let __th_60 = cons(vec![sym("movk"), 16, 65535, 0], __th_59);
            let __th_61 = cons(vec![sym("cmp-r"), 15, 16], __th_60);
            let __th_62 = cons(vec![sym("bcond"), "le", ".Lr4rh_st"], __th_61);
            let __th_63 = cons(vec![sym("mov-rr"), 15, 16], __th_62);
            let __th_64 = cons(vec![sym("lbl"), ".Lr4rh_st"], __th_63);
            let __th_65 = cons(vec![sym("ubfm"), 14, 10, 62, 61], __th_64);
            let __th_66 = cons(vec![sym("add-r"), 14, 14, 12], __th_65);
            let __th_67 = cons(vec![sym("ubfm"), 14, 14, 62, 61], __th_66);
            let __th_68 = cons(vec![sym("add-r"), 14, 0, 14], __th_67);
            let __th_69 = cons(vec![sym("str-w"), 15, 14, 0], __th_68);
            let __th_70 = cons(vec![sym("add-i"), 12, 12, 1], __th_69);
            let __th_71 = cons(vec![sym("cmp-i"), 12, 4], __th_70);
            let __th_72 = cons(vec![sym("bcond"), "lo", ".Lr4rh_c"], __th_71);
            let __th_73 = cons(vec![sym("add-i"), 10, 10, 1], __th_72);
            let __th_74 = cons(vec![sym("b"), ".Lr4rh_d"], __th_73);
            let __th_75 = cons(vec![sym("lbl"), ".Lr4rh_ok"], __th_74);
            let __th_76 = cons(vec![sym("add-i"), 31, 31, 32], __th_75);
            let __th_77 = cons(vec![sym("movz"), 0, 0, 0], __th_76);
            let __th_78 = cons(vec![sym("str-x"), 31, 28, 224], __th_77);
            cons(vec![sym("ret")], __th_78)
        }
    )
}

/// Emit `rt_r4_resample_v16_hw(x0=dst, x1=hbuf, x2=hstr, x3=tidx, x4=tw, x5=desc) -> x0=0`.
/// NEON vertical resampler with exact 64-bit `smlal`/`smlal2` accumulators for all i32 hbuf values.
// local
fn xa_r4a_resample_v16_ir(lbl: Val) -> Val {
    reverse(
        {
            let __th_1 = vec![vec![sym("lbl"), lbl]];
            let __th_2 = cons(vec![sym("sub-i"), 31, 31, 32], __th_1);
            let __th_3 = cons(vec![sym("add-i"), 17, 31, 0], __th_2);
            let __th_4 = cons(vec![sym("ldr-x"), 6, 5, 8], __th_3);
            let __th_5 = cons(vec![sym("ldr-x"), 7, 5, 32], __th_4);
            let __th_6 = cons(vec![sym("ldr-x"), 8, 5, 40], __th_5);
            let __th_7 = cons(vec![sym("ldr-x"), 9, 5, 48], __th_6);
            let __th_8 = cons(vec![sym("ldr-x"), 10, 5, 56], __th_7);
            let __th_9 = cons(vec![sym("movz"), 11, 0, 0], __th_8);
            let __th_10 = cons(vec![sym("lbl"), ".Lr4rv_k"], __th_9);
            let __th_11 = cons(vec![sym("cmp-r"), 11, 6], __th_10);
            let __th_12 = cons(vec![sym("bcond"), "hs", ".Lr4rv_ok"], __th_11);
            let __th_13 = cons(vec![sym("ldr-x"), 12, 5, 16], __th_12);
            let __th_14 = cons(vec![sym("ldr-x"), 13, 5, 24], __th_13);
            let __th_15 = cons(vec![sym("v-movi0"), 0], __th_14);
            let __th_16 = cons(vec![sym("v-movi0"), 1], __th_15);
            let __th_17 = cons(vec![sym("lbl"), ".Lr4rv_t"], __th_16);
            let __th_18 = cons(vec![sym("cmp-r"), 12, 13], __th_17);
            let __th_19 = cons(vec![sym("bcond"), "hs", ".Lr4rv_fin"], __th_18);
            let __th_20 = cons(vec![sym("ubfm"), 14, 12, 61, 60], __th_19);
            let __th_21 = cons(vec![sym("add-r"), 15, 3, 14], __th_20);
            let __th_22 = cons(vec![sym("ldr-x"), 15, 15, 0], __th_21);
            let __th_23 = cons(vec![sym("sub-r"), 15, 15, 7], __th_22);
            let __th_24 = cons(vec![sym("mul"), 15, 15, 2], __th_23);
            let __th_25 = cons(vec![sym("add-r"), 15, 15, 11], __th_24);
            let __th_26 = cons(vec![sym("ubfm"), 15, 15, 62, 61], __th_25);
            let __th_27 = cons(vec![sym("add-r"), 15, 1, 15], __th_26);
            let __th_28 = cons(vec![sym("ldr-q"), 2, 15, 0], __th_27);
            let __th_29 = cons(vec![sym("add-r"), 15, 4, 14], __th_28);
            let __th_30 = cons(vec![sym("ldr-x"), 15, 15, 0], __th_29);
            let __th_31 = cons(xa_r4a_r2(1308888064, 3, 15), __th_30);
            let __th_32 = cons(xa_r4a_r3(245399552, 0, 2, 3), __th_31);
            let __th_33 = cons(xa_r4a_r3(1319141376, 1, 2, 3), __th_32);
            let __th_34 = cons(vec![sym("add-i"), 12, 12, 1], __th_33);
            let __th_35 = cons(vec![sym("b"), ".Lr4rv_t"], __th_34);
            let __th_36 = cons(vec![sym("lbl"), ".Lr4rv_fin"], __th_35);
            let __th_37 = cons(vec![sym("str-q"), 0, 31, 0], __th_36);
            let __th_38 = cons(vec![sym("str-q"), 1, 31, 16], __th_37);
            let __th_39 = cons(vec![sym("movz"), 12, 0, 0], __th_38);
            let __th_40 = cons(vec![sym("lbl"), ".Lr4rv_c"], __th_39);
            let __th_41 = cons(vec![sym("ubfm"), 14, 12, 61, 60], __th_40);
            let __th_42 = cons(vec![sym("add-r"), 14, 17, 14], __th_41);
            let __th_43 = cons(vec![sym("ldr-x"), 15, 14, 0], __th_42);
            let __th_44 = cons(vec![sym("add-r"), 15, 15, 9], __th_43);
            let __th_45 = cons(vec![sym("cbnz"), 8, ".Lr4rv_div"], __th_44);
            let __th_46 = cons(vec![sym("asrv"), 15, 15, 10], __th_45);
            let __th_47 = cons(vec![sym("b"), ".Lr4rv_cl"], __th_46);
            let __th_48 = cons(vec![sym("lbl"), ".Lr4rv_div"], __th_47);
            let __th_49 = cons(vec![sym("cmp-i"), 15, 0], __th_48);
            let __th_50 = cons(vec![sym("bcond"), "gt", ".Lr4rv_dp"], __th_49);
            let __th_51 = cons(vec![sym("movz"), 15, 0, 0], __th_50);
            let __th_52 = cons(vec![sym("b"), ".Lr4rv_cl"], __th_51);
            let __th_53 = cons(vec![sym("lbl"), ".Lr4rv_dp"], __th_52);
            let __th_54 = cons(vec![sym("udiv"), 15, 15, 10], __th_53);
            let __th_55 = cons(vec![sym("lbl"), ".Lr4rv_cl"], __th_54);
            let __th_56 = cons(vec![sym("cmp-i"), 15, 0], __th_55);
            let __th_57 = cons(vec![sym("bcond"), "ge", ".Lr4rv_hi"], __th_56);
            let __th_58 = cons(vec![sym("movz"), 15, 0, 0], __th_57);
            let __th_59 = cons(vec![sym("lbl"), ".Lr4rv_hi"], __th_58);
            let __th_60 = cons(vec![sym("cmp-i"), 15, 255], __th_59);
            let __th_61 = cons(vec![sym("bcond"), "le", ".Lr4rv_st"], __th_60);
            let __th_62 = cons(vec![sym("movz"), 15, 255, 0], __th_61);
            let __th_63 = cons(vec![sym("lbl"), ".Lr4rv_st"], __th_62);
            let __th_64 = cons(vec![sym("add-r"), 14, 11, 12], __th_63);
            let __th_65 = cons(vec![sym("add-r"), 14, 0, 14], __th_64);
            let __th_66 = cons(vec![sym("str-b"), 15, 14, 0], __th_65);
            let __th_67 = cons(vec![sym("add-i"), 12, 12, 1], __th_66);
            let __th_68 = cons(vec![sym("cmp-i"), 12, 4], __th_67);
            let __th_69 = cons(vec![sym("bcond"), "lo", ".Lr4rv_c"], __th_68);
            let __th_70 = cons(vec![sym("add-i"), 11, 11, 4], __th_69);
            let __th_71 = cons(vec![sym("b"), ".Lr4rv_k"], __th_70);
            let __th_72 = cons(vec![sym("lbl"), ".Lr4rv_ok"], __th_71);
            let __th_73 = cons(vec![sym("add-i"), 31, 31, 32], __th_72);
            let __th_74 = cons(vec![sym("movz"), 0, 0, 0], __th_73);
            let __th_75 = cons(vec![sym("str-x"), 31, 28, 224], __th_74);
            cons(vec![sym("ret")], __th_75)
        }
    )
}

/// Dispatch R4 hand-assembled AArch64 NEON `a64-media-hw` routines by name (returns nil if not an R4 leaf).
pub fn xa_a64_r4_media_leaf_ir(fname: Val, lbl: Val) -> Val {
    if (fname == "rt_r4_byte_op_hw") {
        xa_r4a_byte_op_ir(lbl)
    } else if (fname == "rt_r4_swizzle4_hw") {
        xa_r4a_swizzle4_ir(lbl)
    } else if (fname == "rt_r4_deinterleave_hw") {
        xa_r4a_deinterleave_ir(lbl)
    } else if (fname == "rt_r4_interleave_hw") {
        xa_r4a_interleave_ir(lbl)
    } else if (fname == "rt_r4_macc_u8_hw") {
        xa_r4a_macc_u8_ir(lbl)
    } else if (fname == "rt_r4_resample_h_hw") {
        xa_r4a_resample_h_ir(lbl)
    } else if (fname == "rt_r4_resample_v16_hw") {
        xa_r4a_resample_v16_ir(lbl)
    } else {
        xa_a64_r5_media_leaf_ir(fname, lbl)
    }
}

