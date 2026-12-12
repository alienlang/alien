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

/// Swap an ARMv8 relational condition code for operand-reversed `cmp b, a` (`nil` for non-relational `mi`/`pl`/`vs`/`vc`).
pub fn xa_be_a64_swap_rel_cc(cc: Val) -> Val {
    if ((cc == "eq") || (cc == "e")) {
        "eq"
    } else if (cc == "ne") {
        "ne"
    } else if ((cc == "lt") || (cc == "l")) {
        "gt"
    } else if ((cc == "gt") || (cc == "g")) {
        "lt"
    } else if (cc == "le") {
        "ge"
    } else if (cc == "ge") {
        "le"
    } else if ((cc == "lo") || (cc == "cc") || (cc == "b")) {
        "hi"
    } else if ((cc == "hi") || (cc == "a")) {
        "lo"
    } else if ((cc == "ls") || (cc == "be")) {
        "hs"
    } else if ((cc == "hs") || (cc == "cs") || (cc == "ae")) {
        "ls"
    } else {
        None
    }
}

/// Fold `(ubfm/sbfm d rn ...) + (cmp-r d other) + <single rel-CC consumer>` -> `(cmp-r-{lsl|lsr|asr} other rn k) + <swapped consumer>`.
pub fn xa_be_a64_pp_fold_shift_cmp_l(ins: Val, i1: Val, tail_2: Val, lbl_m: Val, lin_m: Val, flag_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val) -> Val {
    if (tail_2.is_none() || flag_m.is_none() || (!(al_eq(head(i1), sym("cmp-r"))))) {
        None
    } else {
        let d = nth(1, ins);
        let rn = nth(2, ins);
        let sk = xa_be_a64_peep_shift_kind(ins);
        if (sk.is_none() ||
            (!(d < 31)) ||
            (!(rn < 31)) ||
            (!(nth(1, i1) == d)) ||
            (nth(2, i1) == d) ||
            (!(nth(2, i1) < 31))) {
            None
        } else {
            let other = nth(2, i1);
            let i2 = head(tail_2);
            let tail2 = tail(tail_2);
            let op2 = head(i2);
            let cop = {
                let __xar_case_k = head(sk);
                if __xar_case_k == sym("lsl") {
                    sym("cmp-r-lsl")
                } else if __xar_case_k == sym("lsr") {
                    sym("cmp-r-lsr")
                } else {
                    sym("cmp-r-asr")
                }
            };
            let ncmp = vec![cop, other, rn, tail(sk)];
            if al_eq(op2, sym("bcond")) {
                let scc = xa_be_a64_swap_rel_cc(nth(1, i2));
                let tgt = nth(2, i2);
                if ((!scc.is_none()) &&
                    al_truthy(&(xa_be_a64_peep_flags_dead_both_p(tail2, tgt, flag_m))) &&
                    al_truthy(&(xa_be_a64_pp_dead_at_lbl_p(d, tgt, lbl_m, lin_m))) &&
                    al_truthy(&(xa_be_a64_pp_dead_after_p(
                        d,
                        tail2,
                        lbl_m,
                        lin_m,
                        call_use_m,
                        single_ret_p,
                        single_ret_p,
                        raw_mv_p,
                        32
                    )))) {
                    cons(vec![ncmp, vec![sym("bcond"), scc, tgt]], tail2)
                } else {
                    None
                }
            } else if al_eq(op2, sym("cset")) {
                let scc = xa_be_a64_swap_rel_cc(nth(2, i2));
                if ((!scc.is_none()) &&
                    al_truthy(&(xa_be_a64_peep_flags_dead_next_p(tail2, flag_m, 16))) &&
                    ((nth(1, i2) == d) ||
                        al_truthy(&(xa_be_a64_pp_dead_after_p(
                            d,
                            tail2,
                            lbl_m,
                            lin_m,
                            call_use_m,
                            single_ret_p,
                            single_ret_p,
                            raw_mv_p,
                            32
                        ))))) {
                    cons(vec![ncmp, vec![sym("cset"), nth(1, i2), scc]], tail2)
                } else {
                    None
                }
            } else if (al_eq(op2, sym("csel")) ||
                al_eq(op2, sym("csinc")) ||
                al_eq(op2, sym("csinv")) ||
                al_eq(op2, sym("csneg")) ||
                al_eq(op2, sym("fcsel-d"))) {
                let scc = xa_be_a64_swap_rel_cc(nth(4, i2));
                let is_fp = al_eq(op2, sym("fcsel-d"));
                let reads_d = ((!al_truthy(&(is_fp))) && ((nth(2, i2) == d) || (nth(3, i2) == d)));
                if ((!scc.is_none()) &&
                    (!al_truthy(&(reads_d))) &&
                    al_truthy(&(xa_be_a64_peep_flags_dead_next_p(tail2, flag_m, 16))) &&
                    (((!al_truthy(&(is_fp))) && (nth(1, i2) == d)) ||
                        al_truthy(&(xa_be_a64_pp_dead_after_p(
                            d,
                            tail2,
                            lbl_m,
                            lin_m,
                            call_use_m,
                            single_ret_p,
                            single_ret_p,
                            raw_mv_p,
                            32
                        ))))) {
                    cons(vec![ncmp, vec![op2, nth(1, i2), nth(2, i2), nth(3, i2), scc]], tail2)
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// True when `mid` is a pure non-flag, non-store, non-branch op safe to hoist across `(shift/mul d r1 [r2])`.
// local
fn xa_be_a64_pp_g1_sink_mid_p(mid: Val, d: Val, r1: Val, r2: Val) -> Val {
    let op = head(mid);
    if al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("mov-rr") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("mul") || __xar_case_k == sym("lslv") || __xar_case_k == sym("lsrv") || __xar_case_k == sym("asrv") || __xar_case_k == sym("ror-i32") || __xar_case_k == sym("ror-i64") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") {
                true
            } else {
                None
            }
        })) {
        {
            let ud = xa_be_a64_peep_live_ud(mid, 0, 0, None);
            if (ud == 536870911) {
                None
            } else {
                let u = (ud & 536870911);
                let df = (ud >> 29);
                (
                    ((u & al_wrap((1 << (d & 63)))) == 0) &&
                    (
                        ((df & al_wrap((1 << (d & 63)))) == 0) &&
                        (
                            ((df & al_wrap((1 << (r1 & 63)))) == 0) &&
                            ((r2 < 0) || ((df & al_wrap((1 << (r2 & 63)))) == 0))
                        )
                    )
                )
            }
        }
    } else {
        None
    }
}

/// Fold `(mul d ma mb)` + `(add-r/sub-r ...)` into 1-insn `(madd/msub ...)` when `d` is overwritten or dead.
pub fn xa_be_a64_pp_fold_mul_one(ins: Val, i1: Val, tail_2: Val, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val) -> Val {
    if (!(al_eq(head(ins), sym("mul")) &&
        (al_eq(head(i1), sym("add-r")) || al_eq(head(i1), sym("sub-r"))) &&
        (nth(1, ins) < 31) &&
        (nth(2, ins) < 31) &&
        (nth(3, ins) < 31) &&
        (nth(1, i1) < 31) &&
        (nth(2, i1) < 31) &&
        (nth(3, i1) < 31) &&
        ((nth(1, i1) == nth(1, ins)) ||
            al_truthy(&(xa_be_a64_pp_dead_after_p(
                nth(1, ins),
                tail_2,
                lbl_m,
                lin_m,
                call_use_m,
                single_ret_p,
                single_ret_p,
                raw_mv_p,
                32
            )))))) {
        None
    } else {
        let d = nth(1, ins);
        let ma = nth(2, ins);
        let mb = nth(3, ins);
        let dst = nth(1, i1);
        let x = nth(2, i1);
        let y = nth(3, i1);
        if (al_eq(head(i1), sym("add-r")) && (x == d) && (!(y == d))) {
            cons(vec![sym("madd"), dst, ma, mb, y], tail_2)
        } else if (al_eq(head(i1), sym("add-r")) && (y == d) && (!(x == d))) {
            cons(vec![sym("madd"), dst, ma, mb, x], tail_2)
        } else if (al_eq(head(i1), sym("sub-r")) && (y == d) && (!(x == d))) {
            cons(vec![sym("msub"), dst, ma, mb, x], tail_2)
        } else {
            None
        }
    }
}

/// Fold `(mov-rr r s)` into register-offset load OR store `(ldr/str-r* rt rn rm sb)` when `r` is overwritten or dead.
pub fn xa_be_a64_pp_fold_mov_memrx(r: Val, s: Val, i1: Val, tail_2: Val, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val) -> Val {
    let op1 = head(i1);
    if al_truthy(&({
        let __xar_case_k = op1;
        if __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") {
            true
        } else {
            None
        }
    })) {
        let rt = nth(1, i1);
        let rn = nth(2, i1);
        let rm = nth(3, i1);
        let sb = nth(4, i1);
        if (((rn == r) || (rm == r)) &&
            ((rt == r) ||
                al_truthy(&(xa_be_a64_pp_dead_after_p(
                    r,
                    tail_2,
                    lbl_m,
                    lin_m,
                    call_use_m,
                    single_ret_p,
                    single_ret_p,
                    raw_mv_p,
                    32
                ))))) {
            cons(vec![op1, rt, (if (rn == r) { s } else { rn }), (if (rm == r) { s } else { rm }), sb], tail_2)
        } else {
            None
        }
    } else if al_truthy(&({
        let __xar_case_k = op1;
        if __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("str-rb") {
            true
        } else {
            None
        }
    })) {
        let rt = nth(1, i1);
        let rn = nth(2, i1);
        let rm = nth(3, i1);
        let sb = nth(4, i1);
        if (((rt == r) || (rn == r) || (rm == r)) &&
            al_truthy(&(xa_be_a64_pp_dead_after_p(
                r,
                tail_2,
                lbl_m,
                lin_m,
                call_use_m,
                single_ret_p,
                single_ret_p,
                raw_mv_p,
                32
            )))) {
            cons(
                vec![
                    op1,
                    (if (rt == r) { s } else { rt }),
                    (if (rn == r) { s } else { rn }),
                    (if (rm == r) { s } else { rm }),
                    sb
                ],
                tail_2
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// Single-instruction Wave-2 extensions for `xa-be-a64-pp-ext-rule`: single-bit `and-bm + cbz/cbnz -> tbz/tbnz`,
/// all-width `movz 0 + str* -> str* xzr/wzr`, and `movz 0 + cmp-r/eor-bm`.
pub fn xa_be_a64_pp_ext_rule_w2(ins: Val, i1: Val, tail_2: Val, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val) -> Val {
    let op = head(ins);
    let op1 = head(i1);
    if (al_eq(op, sym("and-bm")) &&
        (nth(4, ins) == 0) &&
        (nth(1, ins) < 31) &&
        (nth(2, ins) < 31) &&
        (al_eq(op1, sym("cbz")) || al_eq(op1, sym("cbnz"))) &&
        (nth(1, i1) == nth(1, ins)) &&
        al_truthy(&(xa_be_a64_pp_dead_at_lbl_p(nth(1, ins), nth(2, i1), lbl_m, lin_m))) &&
        al_truthy(&(xa_be_a64_pp_dead_after_p(
            nth(1, ins),
            tail_2,
            lbl_m,
            lin_m,
            call_use_m,
            single_ret_p,
            single_ret_p,
            raw_mv_p,
            32
        )))) {
        let bit = (al_wrap((64 - nth(3, ins))) & 63);
        cons(
            vec![(if al_eq(op1, sym("cbnz")) { sym("tbnz") } else { sym("tbz") }), nth(2, ins), bit, nth(2, i1)],
            tail_2
        )
    } else if (al_eq(op, sym("movz")) &&
        (nth(2, ins) == 0) &&
        (nth(3, ins) == 0) &&
        (nth(1, ins) < 29) &&
        al_truthy(&({
            let __xar_case_k = op1;
            if __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-b") {
                true
            } else {
                None
            }
        })) &&
        (nth(1, i1) == nth(1, ins)) &&
        (!(nth(2, i1) == nth(1, ins))) &&
        al_truthy(&(xa_be_a64_pp_dead_after_p(
            nth(1, ins),
            tail_2,
            lbl_m,
            lin_m,
            call_use_m,
            single_ret_p,
            single_ret_p,
            raw_mv_p,
            32
        )))) {
        cons(vec![op1, 31, nth(2, i1), nth(3, i1)], tail_2)
    } else if (al_eq(op, sym("movz")) &&
        (nth(2, ins) == 0) &&
        (nth(3, ins) == 0) &&
        (nth(1, ins) < 29) &&
        al_truthy(&({
            let __xar_case_k = op1;
            if __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("str-rb") {
                true
            } else {
                None
            }
        })) &&
        (nth(1, i1) == nth(1, ins)) &&
        (!(nth(2, i1) == nth(1, ins))) &&
        (!(nth(3, i1) == nth(1, ins))) &&
        al_truthy(&(xa_be_a64_pp_dead_after_p(
            nth(1, ins),
            tail_2,
            lbl_m,
            lin_m,
            call_use_m,
            single_ret_p,
            single_ret_p,
            raw_mv_p,
            32
        )))) {
        cons(vec![op1, 31, nth(2, i1), nth(3, i1), nth(4, i1)], tail_2)
    } else if (al_eq(op, sym("movz")) &&
        (nth(2, ins) == 0) &&
        (nth(3, ins) == 0) &&
        (nth(1, ins) < 29) &&
        al_eq(op1, sym("cmp-r")) &&
        (nth(2, i1) == nth(1, ins)) &&
        (!(nth(1, i1) == nth(1, ins))) &&
        (nth(1, i1) < 31) &&
        al_truthy(&(xa_be_a64_pp_dead_after_p(
            nth(1, ins),
            tail_2,
            lbl_m,
            lin_m,
            call_use_m,
            single_ret_p,
            single_ret_p,
            raw_mv_p,
            32
        )))) {
        cons(vec![sym("cmp-i"), nth(1, i1), 0], tail_2)
    } else if (al_eq(op, sym("movz")) &&
        (nth(2, ins) == 0) &&
        (nth(3, ins) == 0) &&
        (nth(1, ins) < 29) &&
        (al_eq(op1, sym("eor-bm")) || al_eq(op1, sym("eor-bm0"))) &&
        (nth(2, i1) == nth(1, ins)) &&
        (nth(1, i1) < 29) &&
        ((nth(1, i1) == nth(1, ins)) ||
            al_truthy(&(xa_be_a64_pp_dead_after_p(
                nth(1, ins),
                tail_2,
                lbl_m,
                lin_m,
                call_use_m,
                single_ret_p,
                single_ret_p,
                raw_mv_p,
                32
            ))))) {
        cons(
            vec![
                (if al_eq(op1, sym("eor-bm")) { sym("orr-bm") } else { sym("orr-bm0") }),
                nth(1, i1),
                31,
                nth(3, i1),
                nth(4, i1)
            ],
            tail_2
        )
    } else {
        None
    }
}

/// Fold `(cset c cc); <0..2 flag-preserving ops not touching c>; (add-r dst a b)` (where a or b == c) -> `<ops>; (csinc dst other other (inv cc))`.
// local
fn xa_be_a64_pp_fold_cset_add(c: Val, cc: Val, xs: Val, mids: Val, rem: Val, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        let i0 = head(xs);
        let tail_2 = tail(xs);
        if (al_eq(head(i0), sym("add-r")) &&
            (nth(1, i0) < 31) &&
            (nth(2, i0) < 31) &&
            (nth(3, i0) < 31) &&
            ((nth(2, i0) == c) || (nth(3, i0) == c))) {
            let dst = nth(1, i0);
            let a = nth(2, i0);
            let b = nth(3, i0);
            let other = (if ((b == c) && (!(a == c))) { a } else { (if ((a == c) && (!(b == c))) { b } else { -1 }) });
            if ((other >= 0) &&
                ((dst == c) ||
                    al_truthy(&(xa_be_a64_pp_dead_after_p(
                        c,
                        tail_2,
                        lbl_m,
                        lin_m,
                        call_use_m,
                        single_ret_p,
                        single_ret_p,
                        raw_mv_p,
                        32
                    ))))) {
                cons(
                    xa_append_fast(reverse(mids), vec![vec![sym("csinc"), dst, other, other, xa_be_a64_invert_cc(cc)]]),
                    tail_2
                )
            } else {
                None
            }
        } else if ((rem > 0) && al_truthy(&(xa_be_a64_pp_g1_sink_mid_p(i0, c, c, -1)))) {
            xa_be_a64_pp_fold_cset_add(c, cc, tail_2, cons(i0, mids), al_wrap((rem - 1)), lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
        } else {
            None
        }
    }
}

/// Multi-instruction Wave-2 post-peephole fusions: left-operand shifted `cmp`, gap-1 `shift/mul/mov-rr`, and `cset..add -> csinc`.
/// Returns `(out-xs . tail)` (strictly shorter than consumed input) or nil.
pub fn xa_be_a64_pp_ext_multi(ins: Val, r1: Val, lbl_m: Val, lin_m: Val, flag_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val) -> Val {
    if r1.is_none() {
        None
    } else {
        let op = head(ins);
        let i1 = head(r1);
        let tail_2 = tail(r1);
        if (al_eq(op, sym("cset")) && (nth(1, ins) < 29) && (xa_be_a64_cc_code(nth(2, ins)) < 14)) {
            xa_be_a64_pp_fold_cset_add(nth(1, ins), nth(2, ins), r1, None, 2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
        } else if (al_eq(op, sym("ubfm")) || al_eq(op, sym("sbfm"))) {
            let cl = xa_be_a64_pp_fold_shift_cmp_l(ins, i1, tail_2, lbl_m, lin_m, flag_m, call_use_m, single_ret_p, raw_mv_p);
            if (!cl.is_none()) {
                cl
            } else if (pairp(tail_2) &&
                (nth(1, ins) < 29) &&
                (nth(2, ins) < 29) &&
                (!xa_be_a64_peep_shift_kind(ins).is_none()) &&
                al_truthy(&(xa_be_a64_pp_g1_sink_mid_p(i1, nth(1, ins), nth(2, ins), -1)))) {
                let f1 = xa_be_a64_pp_fold_shift_pub(
                    ins,
                    head(tail_2),
                    tail(tail_2),
                    lbl_m,
                    lin_m,
                    call_use_m,
                    single_ret_p,
                    raw_mv_p
                );
                if (!f1.is_none()) {
                    cons(vec![i1, head(f1)], tail(f1))
                } else {
                    let f2 = xa_be_a64_pp_fold_shift_cmp_l(ins, head(tail_2), tail(tail_2), lbl_m, lin_m, flag_m, call_use_m, single_ret_p, raw_mv_p);
                    if (!f2.is_none()) {
                        cons(cons(i1, head(f2)), tail(f2))
                    } else {
                        None
                    }
                }
            } else {
                None
            }
        } else if (al_eq(op, sym("mul")) &&
            pairp(tail_2) &&
            (nth(1, ins) < 29) &&
            (nth(2, ins) < 29) &&
            (nth(3, ins) < 29) &&
            al_truthy(&(xa_be_a64_pp_g1_sink_mid_p(i1, nth(1, ins), nth(2, ins), nth(3, ins))))) {
            let fm = xa_be_a64_pp_fold_mul_one(ins, head(tail_2), tail(tail_2), lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p);
            if (!fm.is_none()) {
                cons(vec![i1, head(fm)], tail(fm))
            } else {
                None
            }
        } else if (al_eq(op, sym("mov-rr")) &&
            pairp(tail_2) &&
            (nth(1, ins) < 29) &&
            (nth(2, ins) < 29) &&
            (!(nth(1, ins) == nth(2, ins))) &&
            al_truthy(&(xa_be_a64_pp_g1_sink_mid_p(i1, nth(1, ins), nth(2, ins), -1)))) {
            let fm = xa_be_a64_pp_fold_mov_memrx(nth(1, ins), nth(2, ins), head(tail_2), tail(tail_2), lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p);
            if (!fm.is_none()) {
                cons(vec![i1, head(fm)], tail(fm))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Fast intra-block reverse/duplicate copy cleanup (`mov A, B; mov B, A` -> `mov A, B`, `mov A, A` -> drop).
// local
fn xa_be_a64_pp_clean_rev_mov_loop(xs: Val, prev_d: Val, prev_s: Val, acc: Val, chg: Val) -> Val {
    if xs.is_none() {
        if al_truthy(&(chg)) {
            reverse(acc)
        } else {
            None
        }
    } else {
        let ins = head(xs);
        if (al_eq(head(ins), sym("mov-rr")) && (nth(1, ins) < 31) && (nth(2, ins) < 31)) {
            let d = nth(1, ins);
            let s = nth(2, ins);
            if (d == s) {
                xa_be_a64_pp_clean_rev_mov_loop(tail(xs), prev_d, prev_s, acc, true)
            } else if ((prev_d >= 0) && (((d == prev_s) && (s == prev_d)) || ((d == prev_d) && (s == prev_s)))) {
                xa_be_a64_pp_clean_rev_mov_loop(tail(xs), prev_d, prev_s, acc, true)
            } else {
                xa_be_a64_pp_clean_rev_mov_loop(tail(xs), d, s, cons(ins, acc), chg)
            }
        } else {
            xa_be_a64_pp_clean_rev_mov_loop(tail(xs), -1, -1, cons(ins, acc), chg)
        }
    }
}

/// Clean trivial redundant/reverse `mov-rr` pairs exposed by frame-reload forwarding (returns `xs` eq-identical if unchanged).
pub fn xa_be_a64_pp_clean_rev_mov(xs: Val) -> Val {
    let r = xa_be_a64_pp_clean_rev_mov_loop(xs, -1, -1, None, None);
    if r.is_none() {
        xs
    } else {
        r
    }
}

/// Gap-1 `ldp` load pairing: `(ldr/ldur r0 b o0); mid; (ldr/ldur r2 b o2)` -> `(ldp-off rlo rhi b q); mid`, or nil.
pub fn xa_be_a64_pp_gap1_load(xs: Val, fp_only: Val, safe_min: Val) -> Val {
    if (!(pairp(xs) && pairp(tail(xs)) && pairp(tail(tail(xs))))) {
        None
    } else {
        let i0 = nth(0, xs);
        let i1 = nth(1, xs);
        let i2 = nth(2, xs);
        let tail_2 = tail(tail(tail(xs)));
        let m0 = xa_be_a64_peep_mem_info(i0);
        let m2 = xa_be_a64_peep_mem_info(i2);
        if (!((!m0.is_none()) &&
            (!m2.is_none()) &&
            al_eq(nth(0, m0), sym("x")) &&
            al_eq(nth(0, m2), sym("x")) &&
            al_truthy(&(nth(1, m0))) &&
            al_truthy(&(nth(1, m2))) &&
            (nth(3, m0) == nth(3, m2)))) {
            None
        } else {
            let r0 = nth(2, m0);
            let r2 = nth(2, m2);
            let b = nth(3, m0);
            let o0 = nth(4, m0);
            let o2 = nth(4, m2);
            let fwd = (o2 == al_wrap((o0 + 8)));
            let rev = ((!al_truthy(&(fwd))) && (o0 == al_wrap((o2 + 8))));
            let lo = (if al_truthy(&(fwd)) { o0 } else { o2 });
            let ok_al = (if al_truthy(&((if al_truthy(&(fwd)) { fwd } else { rev }))) { ((lo & 7) == 0) } else { None });
            let q = (if al_truthy(&(ok_al)) { al_div(lo, 8) } else { 999 });
            let mid_ok = if al_truthy(&(ok_al)) {
                if (q >= -64) {
                    if (q <= 63) {
                        if ((!al_truthy(&(fp_only))) || (b == 29)) {
                            if (!(r0 == r2)) {
                                if (r0 < 29) {
                                    if (r2 < 29) {
                                        if (b < 30) {
                                            if (!(b == 16)) {
                                                if (!(b == 17)) {
                                                    if (!(r0 == b)) {
                                                        if (!(r2 == b)) {
                                                            al_or(
                                                                xa_be_a64_peep_pure_reg_mid_p(i1),
                                                                || if (b == 29) {
                                                                    if (lo >= safe_min) {
                                                                        if (lo < -16) {
                                                                            if al_truthy(&({
                                                                                    let __xar_case_k = head(i1);
                                                                                    if __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-b") {
                                                                                        true
                                                                                    } else {
                                                                                        None
                                                                                    }
                                                                                })) {
                                                                                ((nth(2, i1) < 29) && ((!(nth(2, i1) == 16)) && (!(nth(2, i1) == 17))))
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
            };
            if (!al_truthy(&(mid_ok))) {
                None
            } else {
                let ud = xa_be_a64_peep_live_ud(i1, 0, 0, None);
                if (ud == 536870911) {
                    None
                } else {
                    let u = (ud & 536870911);
                    let df0 = (ud >> 29);
                    let df = if (al_eq(head(i1), sym("movk")) && (nth(1, i1) < 29)) {
                        (df0 | al_wrap((1 << (nth(1, i1) & 63))))
                    } else {
                        df0
                    };
                    if (((u & al_wrap((1 << (r2 & 63)))) == 0) &&
                        ((df & al_wrap((1 << (r2 & 63)))) == 0) &&
                        ((df & al_wrap((1 << (b & 63)))) == 0)) {
                        let rlo = (if al_truthy(&(fwd)) { r0 } else { r2 });
                        let rhi = (if al_truthy(&(fwd)) { r2 } else { r0 });
                        cons(tail_2, vec![vec![sym("ldp-off"), rlo, rhi, b, q], i1])
                    } else {
                        None
                    }
                }
            }
        }
    }
}

/// Scan up to `rem` straight-line prologue ops for an overwriting `(stur-x/str-x rNew 29 o1|o2)` after `(stp-off rA rB 29 q)`.
// local
fn xa_be_a64_dfp_scan(xs: Val, o1: Val, o2: Val, wmask: Val, seen: Val, rem: Val, prev: Val) -> Val {
    if (xs.is_none() || (rem <= 0)) {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((al_eq(op, sym("stur-x")) || al_eq(op, sym("str-x"))) && (nth(2, ins) == 29)) {
            let rv = nth(1, ins);
            let off = nth(3, ins);
            if (!((off & 7) == 0)) {
                None
            } else if (((off == o1) || (off == o2)) &&
                seen.get(off).is_none() &&
                (rv < 29) &&
                (!(rv == 16)) &&
                (!(rv == 17)) &&
                ((wmask & al_wrap((1 << (rv & 63)))) == 0)) {
                vec![off, rv, xa_rev_prepend(prev, tail(xs))]
            } else {
                xa_be_a64_dfp_scan(tail(xs), o1, o2, wmask, map_put(seen, off, true), al_wrap((rem - 1)), cons(ins, prev))
            }
        } else if (al_eq(op, sym("stp-off")) && (nth(3, ins) == 29)) {
            let s1 = al_wrap((nth(4, ins) * 8));
            xa_be_a64_dfp_scan(tail(xs), o1, o2, wmask, map_put(map_put(seen, s1, true), al_wrap((s1 + 8)), true), al_wrap((rem - 1)), cons(ins, prev))
        } else if (al_eq(op, sym("mov-rr")) && (nth(1, ins) < 29) && (nth(2, ins) < 31)) {
            xa_be_a64_dfp_scan(tail(xs), o1, o2, (wmask | al_wrap((1 << (nth(1, ins) & 63)))), seen, al_wrap((rem - 1)), cons(ins, prev))
        } else {
            None
        }
    }
}

/// Fold dead prologue `nil`-slot stores strictly within the initial frame setup (after `stp-pre 29 30 31 -2; mov-rr 29 31`,
/// stopping permanently at the first call/branch/label so post-call `[A-CSP]` GC-slot nil scrubs are NEVER altered).
// local
fn xa_be_a64_dfp_loop(xs: Val, safe_min: Val, mode: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if (mode == 2) {
        xa_rev_prepend(acc, xs)
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (mode == 0) {
            if (al_eq(op, sym("stp-pre")) &&
                (nth(1, ins) == 29) &&
                (nth(2, ins) == 30) &&
                (nth(3, ins) == 31) &&
                pairp(tail(xs)) &&
                (head(tail(xs)) == vec![sym("mov-rr"), 29, 31])) {
                xa_be_a64_dfp_loop(tail(tail(xs)), safe_min, 1, cons(head(tail(xs)), cons(ins, acc)))
            } else {
                xa_be_a64_dfp_loop(tail(xs), safe_min, 0, cons(ins, acc))
            }
        } else if al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("svc") || __xar_case_k == sym("lbl") || __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("br") || __xar_case_k == sym("ret") || __xar_case_k == sym("brk") {
                true
            } else {
                None
            }
        })) {
            xa_rev_prepend(acc, xs)
        } else if (al_eq(op, sym("stp-off")) && (nth(3, ins) == 29)) {
            let ra = nth(1, ins);
            let rb = nth(2, ins);
            let q = nth(4, ins);
            let o1 = al_wrap((q * 8));
            let o2 = al_wrap((o1 + 8));
            let c1 = ((ra == 16) && ((o1 >= safe_min) && (o1 < -16)));
            let c2 = ((rb == 16) && ((o2 >= safe_min) && (o2 < -16)));
            if (!(al_truthy(&(c1)) || al_truthy(&(c2)))) {
                xa_be_a64_dfp_loop(tail(xs), safe_min, 1, cons(ins, acc))
            } else {
                let m = xa_be_a64_dfp_scan(tail(xs), (if al_truthy(&(c1)) { o1 } else { 999999 }), (if al_truthy(&(c2)) { o2 } else { 999999 }), 0, HashMap::new(), 10, None);
                if m.is_none() {
                    xa_be_a64_dfp_loop(tail(xs), safe_min, 1, cons(ins, acc))
                } else {
                    let mo = nth(0, m);
                    let rv = nth(1, m);
                    let nins = vec![sym("stp-off"), (if (mo == o1) { rv } else { ra }), (if (mo == o2) { rv } else { rb }), 29, q];
                    xa_be_a64_dfp_loop(cons(nins, nth(2, m)), safe_min, 1, acc)
                }
            }
        } else {
            xa_be_a64_dfp_loop(tail(xs), safe_min, 1, cons(ins, acc))
        }
    }
}

/// Run entry-prologue-only dead private frame-slot `nil`-store folding when `safe-min < -16` (preserves all post-call `[A-CSP]` scrubs).
pub fn xa_be_a64_pp_fold_dead_fp_st(xs: Val, safe_min: Val) -> Val {
    if (safe_min >= -16) {
        xs
    } else {
        xa_be_a64_dfp_loop(xs, safe_min, 0, None)
    }
}

/// Build `lbl -> list-of-jump-indices` map across IR vector `v[0..n)`.
pub fn xa_be_a64_cd_jsrc(v: Val, i: Val, n: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let tgt = xa_be_a64_lh_jmp_tgt(al_vec_ref(v, i));
        xa_be_a64_cd_jsrc(v, al_wrap((i + 1)), n, if tgt.is_none() {
            m
        } else {
            map_put(m, tgt, cons(i, (if m.contains_key(tgt) { m.get(tgt) } else { None })))
        })
    }
}

/// True when instruction `ins` is a pure non-call, non-store op allowed inside a cold negative-index adjustment block.
// local
fn xa_be_a64_cd_op_ok_p(ins: Val) -> Val {
    let __xar_case_k = head(ins);
    if __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("cmp-r") || __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmn-i") || __xar_case_k == sym("mov-rr") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("movz") || __xar_case_k == sym("movn") {
        true
    } else {
        None
    }
}

/// True when instruction `ins` is an unconditional terminator preventing fallthrough into the following label.
// local
fn xa_be_a64_cd_uncond_p(ins: Val) -> Val {
    let __xar_case_k = head(ins);
    if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("brk") {
        true
    } else {
        None
    }
}

/// Walk backward from `k` (up to `rem` steps) to find the opening `(lbl clbl)` of a pure cold side-block, accumulating `(use . def)`.
// local
fn xa_be_a64_cd_scan_back(v: Val, k: Val, rem: Val, u_m: Val, d_m: Val) -> Val {
    if ((k < 0) || (rem <= 0)) {
        None
    } else if al_eq(head(al_vec_ref(v, k)), sym("lbl")) {
        if ((k > 0) && al_truthy(&(xa_be_a64_cd_uncond_p(al_vec_ref(v, al_wrap((k - 1))))))) {
            vec![head(tail(al_vec_ref(v, k))), u_m, d_m]
        } else {
            None
        }
    } else if al_truthy(&(xa_be_a64_cd_op_ok_p(al_vec_ref(v, k)))) {
        let ud = xa_be_a64_peep_live_ud(al_vec_ref(v, k), 0, 0, None);
        if (ud == 536870911) {
            None
        } else {
            xa_be_a64_cd_scan_back(v, al_wrap((k - 1)), al_wrap((rem - 1)), (u_m | (ud & 536870911)), (d_m | (ud >> 29)))
        }
    } else {
        None
    }
}

/// Verify external jump `j` targeting `ret-pos` in `[in-s..in-e]` is a single-entry pure cold diamond entered strictly
/// from `[in-s..src-hi]`. Returns `(list use-m def-m ft-tgt)` or nil.
pub fn xa_be_a64_cold_diam_info(v: Val, j: Val, n: Val, in_s: Val, src_hi: Val, jcnt: Val, jsrc: Val) -> Val {
    let jins = al_vec_ref(v, j);
    let jud = xa_be_a64_peep_live_ud(jins, 0, 0, None);
    let sb = if (jud == 536870911) {
        None
    } else {
        xa_be_a64_cd_scan_back(v, al_wrap((j - 1)), 8, (jud & 536870911), (jud >> 29))
    };
    if sb.is_none() {
        None
    } else {
        let clbl = nth(0, sb);
        let srcs = (if jsrc.contains_key(clbl) { jsrc.get(clbl) } else { None });
        if (!(jcnt.contains_key(clbl) &&
            (jcnt.get(clbl) == 1) &&
            pairp(srcs) &&
            tail(srcs).is_none() &&
            (head(srcs) >= in_s) &&
            (head(srcs) <= src_hi))) {
            None
        } else {
            let jop = head(jins);
            if al_eq(jop, sym("b")) {
                vec![nth(1, sb), nth(2, sb), None]
            } else if ((al_wrap((j + 1)) < n) && al_eq(head(al_vec_ref(v, al_wrap((j + 1)))), sym("b"))) {
                vec![nth(1, sb), nth(2, sb), head(tail(al_vec_ref(v, al_wrap((j + 1)))))]
            } else if ((al_wrap((j + 2)) < n) &&
                al_eq(head(al_vec_ref(v, al_wrap((j + 1)))), sym("bl")) &&
                al_truthy(&(xa_be_a64_ab_trap_p(head(tail(al_vec_ref(v, al_wrap((j + 1)))))))) &&
                al_eq(head(al_vec_ref(v, al_wrap((j + 2)))), sym("brk"))) {
                vec![nth(1, sb), nth(2, sb), None]
            } else {
                None
            }
        }
    }
}

/// Verify every jump in `js` targeting a label inside `[in-s..in-e]` is either internal or a valid pure cold diamond.
/// Returns `(list extra-use extra-def extra-ex-m)` or nil.
pub fn xa_be_a64_cd_check_jumps(v: Val, js: Val, n: Val, in_s: Val, in_e: Val, src_hi: Val, jcnt: Val, jsrc: Val, lbl_m: Val, lin_m: Val, eu: Val, ed: Val, ex: Val) -> Val {
    if js.is_none() {
        vec![eu, ed, ex]
    } else {
        let j = head(js);
        if ((j >= in_s) && (j <= in_e)) {
            xa_be_a64_cd_check_jumps(v, tail(js), n, in_s, in_e, src_hi, jcnt, jsrc, lbl_m, lin_m, eu, ed, ex)
        } else {
            let ci = xa_be_a64_cold_diam_info(v, j, n, in_s, src_hi, jcnt, jsrc);
            if ci.is_none() {
                None
            } else {
                let et = nth(2, ci);
                xa_be_a64_cd_check_jumps(v, tail(js), n, in_s, in_e, src_hi, jcnt, jsrc, lbl_m, lin_m, (eu | nth(0, ci)), (ed | nth(1, ci)), (if et.is_none() { ex } else { (ex | xa_be_a64_lh_live_at(et, lbl_m, lin_m)) }))
            }
        }
    }
}

/// Verify every label in `llist` inside `[h..be]` receives jumps ONLY from `[h..be]` or valid pure cold diamonds.
pub fn xa_be_a64_lh_check_entries(v: Val, llist: Val, n: Val, h: Val, be: Val, jcnt: Val, jsrc: Val, lbl_m: Val, lin_m: Val, eu: Val, ed: Val, ex: Val) -> Val {
    if llist.is_none() {
        vec![eu, ed, ex]
    } else {
        let l = head(llist);
        let js = (if jsrc.contains_key(l) { jsrc.get(l) } else { None });
        let r = xa_be_a64_cd_check_jumps(v, js, n, h, be, be, jcnt, jsrc, lbl_m, lin_m, eu, ed, ex);
        if r.is_none() {
            None
        } else {
            xa_be_a64_lh_check_entries(v, tail(llist), n, h, be, jcnt, jsrc, lbl_m, lin_m, nth(0, r), nth(1, r), nth(2, r))
        }
    }
}

/// True when instruction `ins` terminates a call-free segment (allows `lbl` when verified as a cold diamond).
// local
fn xa_be_a64_sb_barrier_p(ins: Val) -> Val {
    let __xar_case_k = head(ins);
    if __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("svc") || __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("br") || __xar_case_k == sym("ret") || __xar_case_k == sym("brk") || __xar_case_k == sym("stp-pre") || __xar_case_k == sym("ldp-post") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("adr-ldr-x") || __xar_case_k == sym("adr-str-x") {
        true
    } else {
        None
    }
}

/// Compute OR of all `use|def` GPR masks and non-diamond conditional-branch target live-in masks across `v[i..end]`,
/// including cold-diamond `use|def|exit` masks for any verified cold-diamond `(lbl ...)` inside `[i..end]`.
// local
fn xa_be_a64_sb_busy(v: Val, i: Val, end: Val, n: Val, seg_s: Val, jcnt: Val, jsrc: Val, lbl_m: Val, lin_m: Val, mask: Val) -> Val {
    if (i > end) {
        mask
    } else {
        let ins = al_vec_ref(v, i);
        if al_eq(head(ins), sym("lbl")) {
            let l = head(tail(ins));
            let js = (if jsrc.contains_key(l) { jsrc.get(l) } else { None });
            let ci = xa_be_a64_cd_check_jumps(v, js, n, seg_s, end, al_wrap((i - 1)), jcnt, jsrc, lbl_m, lin_m, 0, 0, 0);
            if ci.is_none() {
                536870911
            } else {
                xa_be_a64_sb_busy(v, al_wrap((i + 1)), end, n, seg_s, jcnt, jsrc, lbl_m, lin_m, (mask | (nth(0, ci) | (nth(1, ci) | nth(2, ci)))))
            }
        } else {
            let ud = xa_be_a64_peep_live_ud(ins, 0, 0, None);
            if (ud == 536870911) {
                536870911
            } else {
                let u = (ud & 536870911);
                let d0 = (ud >> 29);
                let d = if (al_eq(head(ins), sym("movk")) && (nth(1, ins) < 29)) {
                    (d0 | al_wrap((1 << (nth(1, ins) & 63))))
                } else {
                    d0
                };
                let tgt = xa_be_a64_lh_jmp_tgt(ins);
                let tm = (if tgt.is_none() { 0 } else { xa_be_a64_lh_live_at(tgt, lbl_m, lin_m) });
                xa_be_a64_sb_busy(v, al_wrap((i + 1)), end, n, seg_s, jcnt, jsrc, lbl_m, lin_m, (mask | (u | (d | tm))))
            }
        }
    }
}

/// True when `base` is never written anywhere in `v[i..end]` or in any cold diamond re-entering `v[i..end]`.
// local
fn xa_be_a64_sb_base_inv_p(v: Val, i: Val, end: Val, n: Val, seg_s: Val, jcnt: Val, jsrc: Val, lbl_m: Val, lin_m: Val, base: Val) -> Val {
    if (i > end) {
        true
    } else {
        let ins = al_vec_ref(v, i);
        if al_eq(head(ins), sym("lbl")) {
            let l = head(tail(ins));
            let js = (if jsrc.contains_key(l) { jsrc.get(l) } else { None });
            let ci = xa_be_a64_cd_check_jumps(v, js, n, seg_s, end, al_wrap((i - 1)), jcnt, jsrc, lbl_m, lin_m, 0, 0, 0);
            if (ci.is_none() || (!((nth(1, ci) & al_wrap((1 << (base & 63)))) == 0))) {
                None
            } else {
                xa_be_a64_sb_base_inv_p(v, al_wrap((i + 1)), end, n, seg_s, jcnt, jsrc, lbl_m, lin_m, base)
            }
        } else {
            let ud = xa_be_a64_peep_live_ud(ins, 0, 0, None);
            if (ud == 536870911) {
                None
            } else {
                let d0 = (ud >> 29);
                let d = if (al_eq(head(ins), sym("movk")) && (nth(1, ins) < 29)) {
                    (d0 | al_wrap((1 << (nth(1, ins) & 63))))
                } else {
                    d0
                };
                if (!((d & al_wrap((1 << (base & 63)))) == 0)) {
                    None
                } else {
                    xa_be_a64_sb_base_inv_p(v, al_wrap((i + 1)), end, n, seg_s, jcnt, jsrc, lbl_m, lin_m, base)
                }
            }
        }
    }
}

/// Flush active runs matching `def-m` (`def-m < 0` flushes all) into `done` when they have `>= 2` positions.
// local
fn xa_be_a64_sb_flush(ks: Val, def_m: Val, active: Val, done: Val) -> Val {
    if ks.is_none() {
        cons(active, done)
    } else {
        let k = head(ks);
        let ent = active.get(k);
        let base = head(ent);
        let ps = tail(ent);
        let hit = ((def_m < 0) || (!((def_m & al_wrap((1 << (base & 63)))) == 0)));
        if (!al_truthy(&(hit))) {
            xa_be_a64_sb_flush(tail(ks), def_m, active, done)
        } else {
            let done1 = (if (pairp(ps) && pairp(tail(ps))) { cons(cons(base, reverse(ps)), done) } else { done });
            xa_be_a64_sb_flush(tail(ks), def_m, map_del(active, k), done1)
        }
    }
}

/// Scan segment `v[i..end]` collecting candidate `(op base disp)` runs `(base . asc-pos-list)`, breaking on base writes.
// local
fn xa_be_a64_sb_collect(v: Val, i: Val, end: Val, n: Val, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val, active: Val, done: Val) -> Val {
    if (i > end) {
        tail(xa_be_a64_sb_flush(map_keys(active), -1, active, done))
    } else {
        let ins = al_vec_ref(v, i);
        let op = head(ins);
        let ud = xa_be_a64_peep_live_ud(ins, 0, 0, None);
        let d0 = (if (ud == 536870911) { 536870911 } else { (ud >> 29) });
        let d = if ((!(ud == 536870911)) && al_eq(op, sym("movk")) && (nth(1, ins) < 29)) {
            (d0 | al_wrap((1 << (nth(1, ins) & 63))))
        } else {
            d0
        };
        let hit = if (al_eq(op, sym("add-i")) || al_eq(op, sym("sub-i"))) {
            if (nth(1, ins) == 16) {
                if (nth(2, ins) < 29) {
                    if (!(nth(2, ins) == 16)) {
                        if (!(nth(2, ins) == 17)) {
                            if (i < end) {
                                {
                                    let nx = al_vec_ref(v, al_wrap((i + 1)));
                                    if al_truthy(&(xa_be_a64_lh_regoff_op_p(head(nx)))) {
                                        if (nth(2, nx) == 16) {
                                            if (!(nth(3, nx) == 16)) {
                                                if ((!al_truthy(&(xa_be_a64_lh_regoff_st_p(head(nx))))) || (!(nth(1, nx) == 16))) {
                                                    al_or(
                                                        if al_truthy(&({
                                                                let __xar_case_k = head(nx);
                                                                if __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") {
                                                                    true
                                                                } else {
                                                                    None
                                                                }
                                                            })) {
                                                            (nth(1, nx) == 16)
                                                        } else {
                                                            None
                                                        },
                                                        || {
                                                            let p2 = al_wrap((i + 2));
                                                            let e2 = (if (al_wrap((p2 + 130)) < n) { al_wrap((p2 + 130)) } else { n });
                                                            xa_be_a64_pp_dead_after_p(
                                                                16,
                                                                xa_be_a64_lh_vec_tail(v, p2, e2, None),
                                                                lbl_m,
                                                                lin_m,
                                                                call_use_m,
                                                                single_ret_p,
                                                                single_ret_p,
                                                                raw_mv_p,
                                                                128
                                                            )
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
        };
        if al_truthy(&(hit)) {
            let base = nth(2, ins);
            let disp = nth(3, ins);
            let k = concat((if al_eq(op, sym("add-i")) { "+" } else { "-" }), concat(base.to_string(), concat(":", disp.to_string())));
            let prev = active.get(k);
            let ps1 = cons(i, (if prev.is_none() { None } else { tail(prev) }));
            let nx = al_vec_ref(v, al_wrap((i + 1)));
            let nx_ud = xa_be_a64_peep_live_ud(nx, 0, 0, None);
            let nx_d = (if (nx_ud == 536870911) { 536870911 } else { (nx_ud >> 29) });
            let a1 = map_put(active, k, cons(base, ps1));
            let fl = xa_be_a64_sb_flush(map_keys(a1), nx_d, a1, done);
            xa_be_a64_sb_collect(v, al_wrap((i + 2)), end, n, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, head(fl), tail(fl))
        } else {
            let fl = if (d == 0) {
                cons(active, done)
            } else {
                xa_be_a64_sb_flush(map_keys(active), d, active, done)
            };
            xa_be_a64_sb_collect(v, al_wrap((i + 1)), end, n, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, head(fl), tail(fl))
        }
    }
}

/// Find first caller-saved GPR `r in [0..15]` not in `busy-m` and proven dead after non-empty `tail`.
// local
fn xa_be_a64_sb_find_free(r: Val, busy_m: Val, tail_2: Val, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val) -> Val {
    if ((r >= 16) || tail_2.is_none()) {
        -1
    } else if (((busy_m & al_wrap((1 << (r & 63)))) == 0) &&
        al_truthy(&(xa_be_a64_pp_dead_after_p(
            r,
            tail_2,
            lbl_m,
            lin_m,
            call_use_m,
            single_ret_p,
            single_ret_p,
            raw_mv_p,
            32
        )))) {
        r
    } else {
        xa_be_a64_sb_find_free(al_wrap((r + 1)), busy_m, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
    }
}

/// Last element of a non-empty list `xs`.
// local
fn xa_be_a64_sb_last(xs: Val) -> Val {
    if tail(xs).is_none() {
        head(xs)
    } else {
        xa_be_a64_sb_last(tail(xs))
    }
}

/// Mark all subsequent run indices `ps` into `drop-m` pointing to hoisted reg `xt`.
// local
fn xa_be_a64_sb_mark_drops(ps: Val, xt: Val, drop_m: Val) -> Val {
    if ps.is_none() {
        drop_m
    } else {
        xa_be_a64_sb_mark_drops(tail(ps), xt, map_put(drop_m, head(ps), xt))
    }
}

/// Assign free caller-saved GPRs `x0..x15` to collected segment runs, returning `(list first-m drop-m seg-used)`.
// local
fn xa_be_a64_sb_assign(runs: Val, v: Val, n: Val, seg_s: Val, jcnt: Val, jsrc: Val, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val, seg_used: Val, first_m: Val, drop_m: Val) -> Val {
    if runs.is_none() {
        vec![first_m, drop_m, seg_used]
    } else {
        let run = head(runs);
        let base = head(run);
        let ps = tail(run);
        let p0 = head(ps);
        let pl = xa_be_a64_sb_last(ps);
        if (!(al_truthy(&(xa_be_a64_sb_base_inv_p(v, p0, pl, n, p0, jcnt, jsrc, lbl_m, lin_m, base))))) {
            xa_be_a64_sb_assign(tail(runs), v, n, seg_s, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, seg_used, first_m, drop_m)
        } else {
            let busy = (seg_used | xa_be_a64_sb_busy(v, p0, al_wrap((pl + 1)), n, p0, jcnt, jsrc, lbl_m, lin_m, 0));
            let p2 = al_wrap((pl + 2));
            let e2 = (if (al_wrap((p2 + 36)) < n) { al_wrap((p2 + 36)) } else { n });
            let tail_2 = (if (p2 < n) { xa_be_a64_lh_vec_tail(v, p2, e2, None) } else { None });
            let xt = xa_be_a64_sb_find_free(0, busy, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p);
            if (xt < 0) {
                xa_be_a64_sb_assign(tail(runs), v, n, seg_s, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, seg_used, first_m, drop_m)
            } else {
                xa_be_a64_sb_assign(tail(runs), v, n, seg_s, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, (seg_used | al_wrap((1 << (xt & 63)))), map_put(first_m, p0, xt), xa_be_a64_sb_mark_drops(tail(ps), xt, drop_m))
            }
        }
    }
}

/// Find end index of the maximal barrier-free segment starting at `seg-s`, crossing only unreferenced or cold-diamond labels.
// local
fn xa_be_a64_sb_seg_end(v: Val, i: Val, seg_s: Val, n: Val, jcnt: Val, jsrc: Val, lbl_m: Val, lin_m: Val) -> Val {
    if (i >= n) {
        al_wrap((i - 1))
    } else if al_truthy(&(xa_be_a64_sb_barrier_p(al_vec_ref(v, i)))) {
        al_wrap((i - 1))
    } else if ((i > seg_s) && al_eq(head(al_vec_ref(v, i)), sym("lbl"))) {
        let l = head(tail(al_vec_ref(v, i)));
        let js = (if jsrc.contains_key(l) { jsrc.get(l) } else { None });
        if (js.is_none() ||
            (!((xa_be_a64_cd_check_jumps(v, js, n, seg_s, al_wrap((i - 1)), al_wrap((i - 1)), jcnt, jsrc, lbl_m, lin_m, 0, 0, 0)).is_none()))) {
            xa_be_a64_sb_seg_end(v, al_wrap((i + 1)), seg_s, n, jcnt, jsrc, lbl_m, lin_m)
        } else {
            al_wrap((i - 1))
        }
    } else {
        xa_be_a64_sb_seg_end(v, al_wrap((i + 1)), seg_s, n, jcnt, jsrc, lbl_m, lin_m)
    }
}

/// Walk all call-free segments of `v[0..n)` (crossing verified cold negative-index diamonds) collecting `(first-m . drop-m)`.
// local
fn xa_be_a64_sb_walk(v: Val, i: Val, n: Val, jcnt: Val, jsrc: Val, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val, first_m: Val, drop_m: Val) -> Val {
    if (i >= n) {
        cons(first_m, drop_m)
    } else if al_truthy(&(xa_be_a64_sb_barrier_p(al_vec_ref(v, i)))) {
        xa_be_a64_sb_walk(v, al_wrap((i + 1)), n, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, first_m, drop_m)
    } else {
        let e = xa_be_a64_sb_seg_end(v, i, i, n, jcnt, jsrc, lbl_m, lin_m);
        if (al_wrap((e - i)) < 3) {
            xa_be_a64_sb_walk(v, al_wrap((e + 1)), n, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, first_m, drop_m)
        } else {
            let runs = xa_be_a64_sb_collect(v, i, e, n, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, HashMap::new(), None);
            if runs.is_none() {
                xa_be_a64_sb_walk(v, al_wrap((e + 1)), n, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, first_m, drop_m)
            } else {
                let as_ = xa_be_a64_sb_assign(runs, v, n, i, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, 0, first_m, drop_m);
                xa_be_a64_sb_walk(v, al_wrap((e + 1)), n, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, nth(0, as_), nth(1, as_))
            }
        }
    }
}

/// Emit rewritten IR from `v[0..n)` using `(first-m, drop-m)`.
// local
fn xa_be_a64_sb_emit(v: Val, i: Val, n: Val, first_m: Val, drop_m: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let ins = al_vec_ref(v, i);
        if (first_m.contains_key(i) && (al_wrap((i + 1)) < n)) {
            let xt = first_m.get(i);
            let nx = al_vec_ref(v, al_wrap((i + 1)));
            xa_be_a64_sb_emit(v, al_wrap((i + 2)), n, first_m, drop_m, cons(
                vec![head(nx), nth(1, nx), xt, nth(3, nx), nth(4, nx)],
                cons(vec![head(ins), xt, nth(2, ins), nth(3, ins)], acc)
            ))
        } else if (drop_m.contains_key(i) && (al_wrap((i + 1)) < n)) {
            let xt = drop_m.get(i);
            let nx = al_vec_ref(v, al_wrap((i + 1)));
            xa_be_a64_sb_emit(v, al_wrap((i + 2)), n, first_m, drop_m, cons(vec![head(nx), nth(1, nx), xt, nth(3, nx), nth(4, nx)], acc))
        } else {
            xa_be_a64_sb_emit(v, al_wrap((i + 1)), n, first_m, drop_m, cons(ins, acc))
        }
    }
}

/// Intra-segment call-free base-offset hoisting across verified cold negative-index diamonds (100% veneer-safe & GC-safe).
pub fn xa_be_a64_pp_hoist_seg_base(ir: Val, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val) -> Val {
    let v = xa_air_list_to_vec(ir);
    let n = v.len();
    if (n < 6) {
        ir
    } else {
        let ix = xa_be_a64_lh_index_pub(v, 0, n, HashMap::new(), HashMap::new());
        let jsrc = xa_be_a64_cd_jsrc(v, 0, n, HashMap::new());
        let rw = xa_be_a64_sb_walk(v, 0, n, tail(ix), jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, HashMap::new(), HashMap::new());
        if (head(rw).len() == 0) {
            ir
        } else {
            xa_be_a64_sb_emit(v, 0, n, head(rw), tail(rw), None)
        }
    }
}

/// Selftest helper: run full `xa-be-a64-post-peep-ex` on synthetic IR with `safe-min = -128` and `fp-only = nil`.
// local
fn xa_be_a64_w2_pp(ir: Val) -> Val {
    xa_be_a64_post_peep_ex(ir, None, true, None, -128, None)
}

/// Wave-2 Track B unit selftest part 1: left-shift cmp, gap-1 mul/mov/cset-add, tbz, zero-store, gap-1 ldp, rev-mov, prologue fold.
// local
fn xa_be_a64_wave2_selftest_a() -> Val {
    let sc_ok = xa_be_a64_w2_pp(vec![
        vec![sym("ubfm"), 3, 1, 60, 59],
        vec![sym("cmp-r"), 3, 2],
        vec![sym("bcond"), "lt", 10],
        vec![sym("movz"), 0, 1, 0],
        vec![sym("ret")],
        vec![sym("lbl"), 10],
        vec![sym("movz"), 0, 2, 0],
        vec![sym("ret")]
    ]);
    let sc_mi = xa_be_a64_w2_pp(vec![
        vec![sym("ubfm"), 3, 1, 60, 59],
        vec![sym("cmp-r"), 3, 2],
        vec![sym("bcond"), "mi", 10],
        vec![sym("movz"), 0, 1, 0],
        vec![sym("ret")],
        vec![sym("lbl"), 10],
        vec![sym("movz"), 0, 2, 0],
        vec![sym("ret")]
    ]);
    let sc_lv = xa_be_a64_w2_pp(vec![
        vec![sym("ubfm"), 3, 1, 60, 59],
        vec![sym("cmp-r"), 3, 2],
        vec![sym("bcond"), "lt", 10],
        vec![sym("movz"), 0, 1, 0],
        vec![sym("ret")],
        vec![sym("lbl"), 10],
        vec![sym("mov-rr"), 0, 3],
        vec![sym("ret")]
    ]);
    let sc_cs = xa_be_a64_w2_pp(vec![
        vec![sym("ubfm"), 3, 1, 60, 59],
        vec![sym("cmp-r"), 3, 2],
        vec![sym("csel"), 0, 3, 2, "lt"],
        vec![sym("ret")]
    ]);
    let mg_ok = xa_be_a64_w2_pp(vec![
        vec![sym("mul"), 3, 1, 2],
        vec![sym("ldr-x"), 6, 7, 8],
        vec![sym("sub-r"), 0, 6, 3],
        vec![sym("ret")]
    ]);
    let mg_hz = xa_be_a64_w2_pp(vec![
        vec![sym("mul"), 3, 1, 2],
        vec![sym("ldr-x"), 1, 7, 8],
        vec![sym("sub-r"), 0, 6, 3],
        vec![sym("ret")]
    ]);
    let mv_ok = xa_be_a64_w2_pp(vec![
        vec![sym("mov-rr"), 3, 4],
        vec![sym("movz"), 9, 5, 0],
        vec![sym("str-rx"), 9, 3, 5, 0],
        vec![sym("movz"), 0, 0, 0],
        vec![sym("ret")]
    ]);
    let ca_ok = xa_be_a64_w2_pp(vec![
        vec![sym("adds-r"), 0, 0, 9],
        vec![sym("cset"), 9, "cs"],
        vec![sym("add-r"), 8, 8, 10],
        vec![sym("add-r"), 8, 8, 9],
        vec![sym("add-r"), 0, 0, 8],
        vec![sym("ret")]
    ]);
    let tb_ok = xa_be_a64_w2_pp(vec![
        vec![sym("and-bm"), 3, 1, 63, 0],
        vec![sym("cbz"), 3, 10],
        vec![sym("movz"), 0, 1, 0],
        vec![sym("ret")],
        vec![sym("lbl"), 10],
        vec![sym("movz"), 0, 2, 0],
        vec![sym("ret")]
    ]);
    let tb_lv = xa_be_a64_w2_pp(vec![
        vec![sym("and-bm"), 3, 1, 63, 0],
        vec![sym("cbz"), 3, 10],
        vec![sym("movz"), 0, 1, 0],
        vec![sym("ret")],
        vec![sym("lbl"), 10],
        vec![sym("mov-rr"), 0, 3],
        vec![sym("ret")]
    ]);
    let zs_ok = xa_be_a64_w2_pp(vec![
        vec![sym("movz"), 3, 0, 0],
        vec![sym("str-w"), 3, 1, 4],
        vec![sym("movz"), 0, 0, 0],
        vec![sym("ret")]
    ]);
    let zs_hz = xa_be_a64_w2_pp(vec![
        vec![sym("movz"), 3, 0, 0],
        vec![sym("str-x"), 3, 3, 8],
        vec![sym("movz"), 0, 0, 0],
        vec![sym("ret")]
    ]);
    let gl_ok = xa_be_a64_pp_re_pair(
        vec![
            vec![sym("ldr-x"), 1, 3, 0],
            vec![sym("movz"), 5, 7, 0],
            vec![sym("ldr-x"), 2, 3, 8],
            vec![sym("ret")]
        ],
        None,
        -128
    );
    let gl_mk = xa_be_a64_pp_re_pair(
        vec![
            vec![sym("ldr-x"), 1, 3, 0],
            vec![sym("movk"), 3, 1, 16],
            vec![sym("ldr-x"), 2, 3, 8],
            vec![sym("ret")]
        ],
        None,
        -128
    );
    let gl_eq = xa_be_a64_pp_re_pair(
        vec![
            vec![sym("ldr-x"), 1, 3, 0],
            vec![sym("movz"), 5, 7, 0],
            vec![sym("ldr-x"), 1, 3, 8],
            vec![sym("ret")]
        ],
        None,
        -128
    );
    let gl_lr = xa_be_a64_pp_re_pair(
        vec![
            vec![sym("ldr-x"), 1, 30, 0],
            vec![sym("add-i"), 30, 30, 8],
            vec![sym("ldr-x"), 2, 30, 8],
            vec![sym("ret")]
        ],
        None,
        -128
    );
    let gs_sp = xa_be_a64_pp_re_pair(
        vec![
            vec![sym("str-x"), 1, 31, 0],
            vec![sym("ldur-x"), 2, 29, -32],
            vec![sym("str-x"), 2, 31, 8],
            vec![sym("ret")]
        ],
        None,
        -128
    );
    let rm_ok = xa_be_a64_pp_clean_rev_mov(vec![
        vec![sym("mov-rr"), 1, 2],
        vec![sym("mov-rr"), 2, 1],
        vec![sym("mov-rr"), 3, 3],
        vec![sym("ret")]
    ]);
    let df_ok = xa_be_a64_pp_fold_dead_fp_st(vec![
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("stp-off"), 16, 19, 29, -6],
        vec![sym("stur-x"), 0, 29, -48],
        vec![sym("ret")]
    ], -128);
    let df_ac = xa_be_a64_pp_fold_dead_fp_st(vec![
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("bl"), "rt_b_vec_ref"],
        vec![sym("stp-off"), 16, 2, 29, -4],
        vec![sym("stur-x"), 3, 29, -32],
        vec![sym("ret")]
    ], -128);
    let df_ua = xa_be_a64_pp_fold_dead_fp_st(vec![
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("stp-off"), 16, 19, 29, -6],
        vec![sym("stur-x"), 5, 29, -44],
        vec![sym("stur-x"), 0, 29, -48],
        vec![sym("ret")]
    ], -128);
    let fp_sp = xa_be_a64_pp_fwd_fp_reloads(
        vec![
            vec![sym("lbl"), "f"],
            vec![sym("stur-x"), 1, 29, -32],
            vec![sym("str-x"), 2, 31, 0],
            vec![sym("ldur-x"), 3, 29, -32],
            vec![sym("ret")]
        ],
        -128
    );
    let fp_sp2 = xa_be_a64_pp_fwd_fp_reloads(
        vec![
            vec![sym("lbl"), "f"],
            vec![sym("stur-x"), 1, 29, -32],
            vec![sym("stp-off"), 2, 4, 31, 0],
            vec![sym("ldur-x"), 3, 29, -32],
            vec![sym("ret")]
        ],
        -128
    );
    let fp_ua = xa_be_a64_pp_fwd_fp_reloads(
        vec![
            vec![sym("lbl"), "f"],
            vec![sym("stur-x"), 1, 29, -32],
            vec![sym("stur-x"), 2, 29, -28],
            vec![sym("ldur-x"), 3, 29, -32],
            vec![sym("ret")]
        ],
        -128
    );
    if al_truthy(&(xa_be_a64_ir_has_op_p(sc_ok, sym("cmp-r-lsl")))) {
        if (!(al_truthy(&(xa_be_a64_ir_has_op_p(sc_mi, sym("cmp-r-lsl")))))) {
            if (!(al_truthy(&(xa_be_a64_ir_has_op_p(sc_lv, sym("cmp-r-lsl")))))) {
                if (!(al_truthy(&(xa_be_a64_ir_has_op_p(sc_cs, sym("cmp-r-lsl")))))) {
                    if al_truthy(&(xa_be_a64_ir_has_op_p(mg_ok, sym("msub")))) {
                        if (!(al_truthy(&(xa_be_a64_ir_has_op_p(mg_hz, sym("msub")))))) {
                            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(mv_ok, vec![sym("str-rx"), 9, 4, 5, 0]))) {
                                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(ca_ok, vec![sym("csinc"), 8, 8, 8, "cc"]))) {
                                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(tb_ok, vec![sym("tbz"), 1, 1, 10]))) {
                                        if (!(al_truthy(&(xa_be_a64_ir_has_op_p(tb_lv, sym("tbz")))))) {
                                            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(zs_ok, vec![sym("str-w"), 31, 1, 4]))) {
                                                if (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(zs_hz, vec![sym("str-x"), 31, 3, 8]))))) {
                                                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(gl_ok, vec![sym("ldp-off"), 1, 2, 3, 0]))) {
                                                        if (!(al_truthy(&(xa_be_a64_ir_has_op_p(gl_mk, sym("ldp-off")))))) {
                                                            if (!(al_truthy(&(xa_be_a64_ir_has_op_p(gl_eq, sym("ldp-off")))))) {
                                                                if (!(al_truthy(&(xa_be_a64_ir_has_op_p(gl_lr, sym("ldp-off")))))) {
                                                                    if (!(al_truthy(&(xa_be_a64_ir_has_op_p(gs_sp, sym("stp-off")))))) {
                                                                        if (rm_ok == vec![vec![sym("mov-rr"), 1, 2], vec![sym("ret")]]) {
                                                                            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(df_ok, vec![sym("stp-off"), 0, 19, 29, -6]))) {
                                                                                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(df_ac, vec![sym("stp-off"), 16, 2, 29, -4]))) {
                                                                                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(df_ua, vec![sym("stp-off"), 16, 19, 29, -6]))) {
                                                                                        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(fp_sp, vec![sym("ldur-x"), 3, 29, -32]))) {
                                                                                            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(fp_sp2, vec![sym("ldur-x"), 3, 29, -32]))) {
                                                                                                xa_be_a64_ir_has_exact_op_p(fp_ua, vec![sym("ldur-x"), 3, 29, -32])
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
}

/// Wave-2 Track B unit selftest part 2: cold-diamond segment and loop base hoisting (positive + hostile-negative).
// local
fn xa_be_a64_wave2_selftest_b() -> Val {
    let sb_ok = xa_be_a64_w2_pp(vec![
        vec![sym("add-i"), 16, 0, 11],
        vec![sym("ldr-rx"), 2, 16, 3, 0],
        vec![sym("cbz"), 2, 20],
        vec![sym("lbl"), 10],
        vec![sym("add-i"), 16, 0, 11],
        vec![sym("ldr-rx"), 4, 16, 5, 0],
        vec![sym("add-r"), 0, 2, 4],
        vec![sym("ret")],
        vec![sym("lbl"), 20],
        vec![sym("add-r"), 2, 2, 6],
        vec![sym("cbnz"), 2, 10],
        vec![sym("b"), 30],
        vec![sym("lbl"), 30],
        vec![sym("movz"), 0, 0, 0],
        vec![sym("ret")]
    ]);
    let sb_sk = xa_be_a64_w2_pp(vec![
        vec![sym("cbz"), 1, 10],
        vec![sym("add-i"), 16, 0, 11],
        vec![sym("ldr-rx"), 2, 16, 3, 0],
        vec![sym("lbl"), 10],
        vec![sym("add-i"), 16, 0, 11],
        vec![sym("ldr-rx"), 4, 16, 5, 0],
        vec![sym("add-r"), 0, 2, 4],
        vec![sym("ret")]
    ]);
    let sb_wb = xa_be_a64_w2_pp(vec![
        vec![sym("add-i"), 16, 0, 11],
        vec![sym("ldr-rx"), 2, 16, 3, 0],
        vec![sym("cbz"), 2, 20],
        vec![sym("lbl"), 10],
        vec![sym("add-i"), 16, 0, 11],
        vec![sym("ldr-rx"), 4, 16, 5, 0],
        vec![sym("add-r"), 0, 2, 4],
        vec![sym("ret")],
        vec![sym("lbl"), 20],
        vec![sym("add-i"), 0, 0, 8],
        vec![sym("b"), 10]
    ]);
    let sb_fp = xa_be_a64_w2_pp(vec![
        vec![sym("add-i"), 16, 0, 11],
        vec![sym("ldr-rd"), 16, 16, 3, 0],
        vec![sym("add-i"), 16, 0, 11],
        vec![sym("ldr-rd"), 17, 16, 5, 0],
        vec![sym("mov-rr"), 0, 16],
        vec![sym("ret")]
    ]);
    let lh_cd = xa_be_a64_w2_pp(vec![
        vec![sym("movz"), 9, 0, 0],
        vec![sym("lbl"), 1],
        vec![sym("cmp-r"), 9, 3],
        vec![sym("bcond"), "cs", 20],
        vec![sym("lbl"), 11],
        vec![sym("add-i"), 16, 0, 11],
        vec![sym("ldr-rx"), 2, 16, 9, 0],
        vec![sym("add-r"), 4, 4, 2],
        vec![sym("add-i"), 9, 9, 1],
        vec![sym("cmp-i"), 9, 100],
        vec![sym("bcond"), "lt", 1],
        vec![sym("mov-rr"), 0, 4],
        vec![sym("ret")],
        vec![sym("lbl"), 20],
        vec![sym("add-r"), 9, 9, 3],
        vec![sym("cmp-r"), 9, 3],
        vec![sym("bcond"), "lo", 11],
        vec![sym("bl"), "rt_prim_oob"],
        vec![sym("brk"), 0]
    ]);
    if (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(sb_ok, vec![sym("add-i"), 16, 0, 11]))))) {
        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(sb_sk, vec![sym("add-i"), 16, 0, 11]))) {
            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(sb_wb, vec![sym("add-i"), 16, 0, 11]))) {
                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(sb_fp, vec![sym("add-i"), 16, 0, 11]))) {
                    (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(lh_cd, vec![sym("add-i"), 16, 0, 11])))))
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

/// Run both parts of the Wave-2 Track B AArch64 unit selftest.
pub fn xa_be_a64_wave2_selftest() -> Val {
    (if al_truthy(&(xa_be_a64_wave2_selftest_a())) { xa_be_a64_wave2_selftest_b() } else { None })
}

