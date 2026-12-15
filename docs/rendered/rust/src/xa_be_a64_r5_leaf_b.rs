// [Alien pure view (rust) | 37 fns, 0 structs | 0 effectful]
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

/// Shared NEON BT.601 RGB->YCbCr 4-pixel helper (R=v3, G=v4, B=v5 8h -> Y=v28, Cb=v29, Cr=v30 8h).
/// Hoisted constants: v20=19595, v21=38470, v22=7471, v23=-27439, v24=32768, v25=8421375, v26=-11059, v27=-21709, v31=-5329.
// local
fn xa_r5a_ycc4_half(is_hi: Val, a: Val) -> Val {
    let uop = (if al_truthy(&(is_hi)) { 1863361536 } else { 789619712 });
    let nop = (if al_truthy(&(is_hi)) { 1314998272 } else { 241256448 });
    let __th_1 = a;
    let __th_2 = cons(xa_r4a_r2(uop, 16, 3), __th_1);
    let __th_3 = cons(xa_r4a_r2(uop, 17, 4), __th_2);
    let __th_4 = cons(xa_r4a_r2(uop, 18, 5), __th_3);
    let __th_5 = cons(vec![sym("v-mov"), 19, 24], __th_4);
    let __th_6 = cons(xa_r4a_r3(1319146496, 19, 16, 20), __th_5);
    let __th_7 = cons(xa_r4a_r3(1319146496, 19, 17, 21), __th_6);
    let __th_8 = cons(xa_r4a_r3(1319146496, 19, 18, 22), __th_7);
    let __th_9 = cons(xa_r4a_r2(1328546816, 19, 19), __th_8);
    let __th_10 = cons(xa_r4a_r2(nop, 28, 19), __th_9);
    let __th_11 = cons(vec![sym("v-mov"), 19, 25], __th_10);
    let __th_12 = cons(xa_r4a_r3(1319146496, 19, 16, 26), __th_11);
    let __th_13 = cons(xa_r4a_r3(1319146496, 19, 17, 27), __th_12);
    let __th_14 = cons(xa_r4a_r3(1319146496, 19, 18, 24), __th_13);
    let __th_15 = cons(xa_r4a_r2(1328546816, 19, 19), __th_14);
    let __th_16 = cons(xa_r4a_r2(nop, 29, 19), __th_15);
    let __th_17 = cons(vec![sym("v-mov"), 19, 25], __th_16);
    let __th_18 = cons(xa_r4a_r3(1319146496, 19, 16, 24), __th_17);
    let __th_19 = cons(xa_r4a_r3(1319146496, 19, 17, 23), __th_18);
    let __th_20 = cons(xa_r4a_r3(1319146496, 19, 18, 31), __th_19);
    let __th_21 = cons(xa_r4a_r2(1328546816, 19, 19), __th_20);
    cons(xa_r4a_r2(nop, 30, 19), __th_21)
}

/// Shared NEON RGB->YCbCr 8-pixel half-step from (v0=R, v1=G, v2=B 16b) -> v6=Y(16b), v7=Cb(16b), [sp+cr-off]=Cr(8b).
// local
fn xa_r5a_ycc_row8(is_hi: Val, cr_off: Val, a: Val) -> Val {
    let uop = (if al_truthy(&(is_hi)) { 1862837248 } else { 789095424 });
    let qop = (if al_truthy(&(is_hi)) { 1847666688 } else { 773924864 });
    let __th_1 = xa_r5a_ycc4_half(true, xa_r5a_ycc4_half(None, {
        let __th_1 = a;
        let __th_2 = cons(xa_r4a_r2(uop, 3, 0), __th_1);
        let __th_3 = cons(xa_r4a_r2(uop, 4, 1), __th_2);
        cons(xa_r4a_r2(uop, 5, 2), __th_3)
    }));
    let __th_2 = cons(xa_r4a_r2(qop, 6, 28), __th_1);
    let __th_3 = cons(xa_r4a_r2(qop, 7, 29), __th_2);
    let __th_4 = cons(xa_r4a_r2(773924864, 3, 30), __th_3);
    cons(vec![sym("str-d"), 3, 31, (if al_truthy(&(is_hi)) { (cr_off + 8) } else { cr_off })], __th_4)
}

/// Hoist BT.601 RGB->YCbCr constants into v20..v27, v31.
// local
fn xa_r5a_hoist_rgb_ycc(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_r5a_dup_s4_full(20, 19595, __th_1);
    let __th_3 = xa_r5a_dup_s4_full(21, 38470, __th_2);
    let __th_4 = xa_r5a_dup_s4_full(22, 7471, __th_3);
    let __th_5 = xa_r5a_dup_s4_full(23, -27439, __th_4);
    let __th_6 = xa_r5a_dup_s4_full(24, 32768, __th_5);
    let __th_7 = xa_r5a_dup_s4_full(25, 8421375, __th_6);
    let __th_8 = xa_r5a_dup_s4_full(26, -11059, __th_7);
    let __th_9 = xa_r5a_dup_s4_full(27, -21709, __th_8);
    xa_r5a_dup_s4_full(31, -5329, __th_9)
}

/// Emit AArch64 NEON single-row color kernels: flt 9 bpp=3/4 (1:1 YCbCr->RGB24/RGBA32),
/// flt 10 bpp=3/4 (4:2:0 fancy row YCbCr->RGB24/RGBA32), and flt 11 bpp=11 (RGB24->4:2:0 strip pair).
/// Entry: x0=flt, x1=dp, x2=rp, x3=pp, x4=rb, x5=bpp, x15=fbm>>12. Uses only x0..x17, v0..v7, v16..v31!
// local
fn xa_r5a_color_row_onto(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("cmp-i"), 0, 9], __th_1);
    let __th_3 = cons(vec![sym("bcond"), "eq", ".Lr5a_c9"], __th_2);
    let __th_4 = cons(vec![sym("cmp-i"), 0, 11], __th_3);
    let __th_5 = cons(vec![sym("bcond"), "eq", ".Lr5a_c11"], __th_4);
    let __th_6 = cons(vec![sym("cmp-i"), 0, 10], __th_5);
    let __th_7 = cons(vec![sym("bcond"), "ne", ".Lr5a_col_z"], __th_6);
    let __th_8 = cons(vec![sym("cmp-i"), 5, 13], __th_7);
    let __th_9 = cons(vec![sym("bcond"), "eq", ".Lr5a_nv12"], __th_8);
    let __th_10 = cons(vec![sym("cmp-i"), 5, 3], __th_9);
    let __th_11 = cons(vec![sym("bcond"), "eq", ".Lr5a_c10r"], __th_10);
    let __th_12 = cons(vec![sym("cmp-i"), 5, 4], __th_11);
    let __th_13 = cons(vec![sym("bcond"), "ne", ".Lr5a_color"], __th_12);
    let __th_14 = cons(vec![sym("lbl"), ".Lr5a_c10r"], __th_13);
    let __th_15 = cons(vec![sym("add-i"), 8, 4, 1], __th_14);
    let __th_16 = cons(vec![sym("ubfm"), 8, 8, 1, 63], __th_15);
    let __th_17 = cons(vec![sym("cmp-i"), 8, 10], __th_16);
    let __th_18 = cons(vec![sym("bcond"), "lo", ".Lr5a_col_z"], __th_17);
    let __th_19 = cons(vec![sym("cmp-i"), 4, 20], __th_18);
    let __th_20 = cons(vec![sym("bcond"), "lo", ".Lr5a_col_z"], __th_19);
    let __th_21 = cons(vec![sym("sub-i"), 6, 8, 2], __th_20);
    let __th_22 = cons(vec![sym("ubfm"), 6, 6, 3, 63], __th_21);
    let __th_23 = cons(vec![sym("ubfm"), 6, 6, 60, 59], __th_22);
    let __th_24 = cons(vec![sym("sub-i"), 7, 4, 4], __th_23);
    let __th_25 = cons(vec![sym("ubfm"), 7, 7, 4, 63], __th_24);
    let __th_26 = cons(vec![sym("ubfm"), 7, 7, 60, 59], __th_25);
    let __th_27 = cons(vec![sym("cmp-r"), 7, 6], __th_26);
    let __th_28 = cons(vec![sym("bcond"), "hs", ".Lr5a_c10m"], __th_27);
    let __th_29 = cons(vec![sym("mov-rr"), 6, 7], __th_28);
    let __th_30 = cons(vec![sym("lbl"), ".Lr5a_c10m"], __th_29);
    let __th_31 = cons(vec![sym("cbz"), 6, ".Lr5a_col_z"], __th_30);
    let __th_32 = cons(vec![sym("add-r"), 9, 3, 8], __th_31);
    let __th_33 = cons(vec![sym("add-r"), 10, 9, 8], __th_32);
    let __th_34 = cons(vec![sym("add-r"), 11, 10, 8], __th_33);
    let __th_35 = cons(vec![sym("add-i"), 2, 2, 2], __th_34);
    let __th_36 = cons(vec![sym("mov-rr"), 12, 6], __th_35);
    let __th_37 = cons(vec![sym("cmp-i"), 5, 3], __th_36);
    let __th_38 = cons(vec![sym("bcond"), "eq", ".Lr5a_c10a3"], __th_37);
    let __th_39 = cons(vec![sym("add-i"), 1, 1, 8], __th_38);
    let __th_40 = cons(vec![sym("b"), ".Lr5a_c10h"], __th_39);
    let __th_41 = cons(vec![sym("lbl"), ".Lr5a_c10a3"], __th_40);
    let __th_42 = cons(vec![sym("add-i"), 1, 1, 6], __th_41);
    let __th_43 = cons(vec![sym("lbl"), ".Lr5a_c10h"], __th_42);
    let __th_44 = xa_r5a_dup_s4_full(20, 91881, __th_43);
    let __th_45 = xa_r5a_dup_s4_full(21, -22554, __th_44);
    let __th_46 = xa_r5a_dup_s4_full(22, -46802, __th_45);
    let __th_47 = xa_r5a_dup_s4_full(23, 116130, __th_46);
    let __th_48 = xa_r5a_dup_s4_full(24, 32768, __th_47);
    let __th_49 = cons(vec![sym("movz"), 14, 128, 0], __th_48);
    let __th_50 = cons(xa_r4a_r2(1308756992, 26, 14), __th_49);
    let __th_51 = cons(vec![sym("movz"), 14, 8, 0], __th_50);
    let __th_52 = cons(xa_r4a_r2(1308756992, 27, 14), __th_51);
    let __th_53 = cons(vec![sym("movn"), 13, 0, 0], __th_52);
    let __th_54 = cons(vec![sym("movz"), 14, 255, 0], __th_53);
    let __th_55 = cons(xa_r4a_r2(1308691456, 19, 14), __th_54);
    let __th_56 = cons(vec![sym("lbl"), ".Lr5a_c10lp"], __th_55);
    let __th_57 = xa_r5a_fancy_ch(3, 9, 4, 5, true, __th_56);
    let __th_58 = xa_r5a_fancy_ch(10, 11, 6, 7, true, __th_57);
    let __th_59 = cons(xa_r4a_r2(1019282432, 0, 2), __th_58);
    let __th_60 = cons(xa_r4a_r2(1862837248, 1, 0), __th_59);
    let __th_61 = cons(xa_r4a_r2(789095424, 0, 0), __th_60);
    let __th_62 = xa_r5a_jpeg_ycc8(0, 4, 6, __th_61);
    let __th_63 = cons(xa_r4a_r2(773924864, 16, 28), __th_62);
    let __th_64 = cons(xa_r4a_r2(773924864, 17, 29), __th_63);
    let __th_65 = cons(xa_r4a_r2(773924864, 18, 30), __th_64);
    let __th_66 = xa_r5a_jpeg_ycc8(1, 5, 7, __th_65);
    let __th_67 = cons(xa_r4a_r2(1847666688, 16, 28), __th_66);
    let __th_68 = cons(xa_r4a_r2(1847666688, 17, 29), __th_67);
    let __th_69 = cons(xa_r4a_r2(1847666688, 18, 30), __th_68);
    let __th_70 = cons(vec![sym("cmp-i"), 5, 4], __th_69);
    let __th_71 = cons(vec![sym("bcond"), "eq", ".Lr5a_c10s4"], __th_70);
    let __th_72 = cons(vec![sym("raw-u32"), 1285505072], __th_71);
    let __th_73 = cons(vec![sym("b"), ".Lr5a_c10nx"], __th_72);
    let __th_74 = cons(vec![sym("lbl"), ".Lr5a_c10s4"], __th_73);
    let __th_75 = cons(vec![sym("raw-u32"), 1285488688], __th_74);
    let __th_76 = cons(vec![sym("lbl"), ".Lr5a_c10nx"], __th_75);
    let __th_77 = cons(vec![sym("add-i"), 3, 3, 8], __th_76);
    let __th_78 = cons(vec![sym("add-i"), 9, 9, 8], __th_77);
    let __th_79 = cons(vec![sym("add-i"), 10, 10, 8], __th_78);
    let __th_80 = cons(vec![sym("add-i"), 11, 11, 8], __th_79);
    let __th_81 = cons(vec![sym("sub-i"), 12, 12, 16], __th_80);
    let __th_82 = cons(vec![sym("cbnz"), 12, ".Lr5a_c10lp"], __th_81);
    let __th_83 = cons(vec![sym("mov-rr"), 0, 6], __th_82);
    let __th_84 = cons(vec![sym("b"), ".Lr5a_col_r"], __th_83);
    let __th_85 = cons(vec![sym("lbl"), ".Lr5a_c9"], __th_84);
    let __th_86 = cons(vec![sym("cmp-i"), 5, 3], __th_85);
    let __th_87 = cons(vec![sym("bcond"), "eq", ".Lr5a_c9ok"], __th_86);
    let __th_88 = cons(vec![sym("cmp-i"), 5, 4], __th_87);
    let __th_89 = cons(vec![sym("bcond"), "ne", ".Lr5a_col_z"], __th_88);
    let __th_90 = cons(vec![sym("lbl"), ".Lr5a_c9ok"], __th_89);
    let __th_91 = cons(vec![sym("ubfm"), 6, 4, 4, 63], __th_90);
    let __th_92 = cons(vec![sym("ubfm"), 6, 6, 60, 59], __th_91);
    let __th_93 = cons(vec![sym("cbz"), 6, ".Lr5a_col_z"], __th_92);
    let __th_94 = cons(vec![sym("add-r"), 9, 3, 4], __th_93);
    let __th_95 = cons(vec![sym("mov-rr"), 12, 6], __th_94);
    let __th_96 = xa_r5a_dup_s4_full(20, 91881, __th_95);
    let __th_97 = xa_r5a_dup_s4_full(21, -22554, __th_96);
    let __th_98 = xa_r5a_dup_s4_full(22, -46802, __th_97);
    let __th_99 = xa_r5a_dup_s4_full(23, 116130, __th_98);
    let __th_100 = xa_r5a_dup_s4_full(24, 32768, __th_99);
    let __th_101 = cons(vec![sym("movz"), 14, 128, 0], __th_100);
    let __th_102 = cons(xa_r4a_r2(1308756992, 26, 14), __th_101);
    let __th_103 = cons(vec![sym("movz"), 14, 255, 0], __th_102);
    let __th_104 = cons(xa_r4a_r2(1308691456, 19, 14), __th_103);
    let __th_105 = cons(vec![sym("lbl"), ".Lr5a_c9lp"], __th_104);
    let __th_106 = cons(xa_r4a_r2(1019282432, 0, 2), __th_105);
    let __th_107 = cons(xa_r4a_r2(1862837248, 1, 0), __th_106);
    let __th_108 = cons(xa_r4a_r2(789095424, 0, 0), __th_107);
    let __th_109 = cons(xa_r4a_r2(1019282432, 4, 3), __th_108);
    let __th_110 = cons(xa_r4a_r2(1862837248, 5, 4), __th_109);
    let __th_111 = cons(xa_r4a_r2(789095424, 4, 4), __th_110);
    let __th_112 = cons(vec![sym("v-sub"), sym("h8"), 4, 4, 26], __th_111);
    let __th_113 = cons(vec![sym("v-sub"), sym("h8"), 5, 5, 26], __th_112);
    let __th_114 = cons(xa_r4a_r2(1019282432, 6, 9), __th_113);
    let __th_115 = cons(xa_r4a_r2(1862837248, 7, 6), __th_114);
    let __th_116 = cons(xa_r4a_r2(789095424, 6, 6), __th_115);
    let __th_117 = cons(vec![sym("v-sub"), sym("h8"), 6, 6, 26], __th_116);
    let __th_118 = cons(vec![sym("v-sub"), sym("h8"), 7, 7, 26], __th_117);
    let __th_119 = xa_r5a_jpeg_ycc8(0, 4, 6, __th_118);
    let __th_120 = cons(xa_r4a_r2(773924864, 16, 28), __th_119);
    let __th_121 = cons(xa_r4a_r2(773924864, 17, 29), __th_120);
    let __th_122 = cons(xa_r4a_r2(773924864, 18, 30), __th_121);
    let __th_123 = xa_r5a_jpeg_ycc8(1, 5, 7, __th_122);
    let __th_124 = cons(xa_r4a_r2(1847666688, 16, 28), __th_123);
    let __th_125 = cons(xa_r4a_r2(1847666688, 17, 29), __th_124);
    let __th_126 = cons(xa_r4a_r2(1847666688, 18, 30), __th_125);
    let __th_127 = cons(vec![sym("cmp-i"), 5, 4], __th_126);
    let __th_128 = cons(vec![sym("bcond"), "eq", ".Lr5a_c9s4"], __th_127);
    let __th_129 = cons(vec![sym("raw-u32"), 1285505072], __th_128);
    let __th_130 = cons(vec![sym("b"), ".Lr5a_c9nx"], __th_129);
    let __th_131 = cons(vec![sym("lbl"), ".Lr5a_c9s4"], __th_130);
    let __th_132 = cons(vec![sym("raw-u32"), 1285488688], __th_131);
    let __th_133 = cons(vec![sym("lbl"), ".Lr5a_c9nx"], __th_132);
    let __th_134 = cons(vec![sym("sub-i"), 12, 12, 16], __th_133);
    let __th_135 = cons(vec![sym("cbnz"), 12, ".Lr5a_c9lp"], __th_134);
    let __th_136 = cons(vec![sym("mov-rr"), 0, 6], __th_135);
    cons(vec![sym("b"), ".Lr5a_col_r"], __th_136)
}

/// Emit AArch64 NEON `flt 11 bpp=11` RGB24 -> 4:2:0 YCbCr strip pair (16px/iter, exact +1/+2 chroma bias).
/// Entry: x1=y0p, x2=s0p, x3=s1p, x4=rb, x5=bpp, x15=fbm>>12 (bits 0..3=cr, bits 4..27=pw_s).
// local
fn xa_r5a_color_rgb420_onto(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("lbl"), ".Lr5a_c11"], __th_1);
    let __th_3 = cons(vec![sym("cmp-i"), 5, 11], __th_2);
    let __th_4 = cons(vec![sym("bcond"), "ne", ".Lr5a_col_z"], __th_3);
    let __th_5 = cons(vec![sym("ubfm"), 17, 4, 4, 63], __th_4);
    let __th_6 = cons(vec![sym("ubfm"), 17, 17, 60, 59], __th_5);
    let __th_7 = cons(vec![sym("cbz"), 17, ".Lr5a_col_z"], __th_6);
    let __th_8 = cons(vec![sym("sub-i"), 31, 31, 64], __th_7);
    let __th_9 = cons(vec![sym("ubfm"), 7, 15, 0, 3], __th_8);
    let __th_10 = cons(vec![sym("ubfm"), 8, 15, 4, 27], __th_9);
    let __th_11 = cons(vec![sym("add-r"), 9, 1, 8], __th_10);
    let __th_12 = cons(vec![sym("mul"), 10, 7, 8], __th_11);
    let __th_13 = cons(vec![sym("sub-r"), 10, 1, 10], __th_12);
    let __th_14 = cons(vec![sym("mul"), 11, 7, 8], __th_13);
    let __th_15 = cons(vec![sym("sub-r"), 10, 10, 11], __th_14);
    let __th_16 = cons(vec![sym("add-r-lsl"), 10, 10, 8, 4], __th_15);
    let __th_17 = cons(vec![sym("ubfm"), 11, 8, 1, 63], __th_16);
    let __th_18 = cons(vec![sym("mul"), 11, 7, 11], __th_17);
    let __th_19 = cons(vec![sym("add-r"), 10, 10, 11], __th_18);
    let __th_20 = cons(vec![sym("add-r-lsl"), 11, 10, 8, 2], __th_19);
    let __th_21 = xa_r5a_hoist_rgb_ycc(__th_20);
    let __th_22 = cons(vec![sym("mov-rr"), 12, 17], __th_21);
    let __th_23 = cons(vec![sym("lbl"), ".Lr5a_c11lp"], __th_22);
    let __th_24 = cons(vec![sym("mov-rr"), 6, 2], __th_23);
    let __th_25 = cons(vec![sym("raw-u32"), 1279279296], __th_24);
    let __th_26 = xa_r5a_ycc_row8(None, 16, __th_25);
    let __th_27 = xa_r5a_ycc_row8(true, 16, __th_26);
    let __th_28 = cons(vec![sym("str-q"), 6, 1, 0], __th_27);
    let __th_29 = cons(vec![sym("str-q"), 7, 31, 0], __th_28);
    let __th_30 = cons(vec![sym("mov-rr"), 6, 3], __th_29);
    let __th_31 = cons(vec![sym("raw-u32"), 1279279296], __th_30);
    let __th_32 = xa_r5a_ycc_row8(None, 48, __th_31);
    let __th_33 = xa_r5a_ycc_row8(true, 48, __th_32);
    let __th_34 = cons(vec![sym("str-q"), 6, 9, 0], __th_33);
    let __th_35 = cons(vec![sym("str-q"), 7, 31, 32], __th_34);
    let __th_36 = cons(vec![sym("movz"), 13, 0, 0], __th_35);
    let __th_37 = cons(vec![sym("lbl"), ".Lr5a_c11c"], __th_36);
    let __th_38 = cons(vec![sym("add-i"), 14, 31, 0], __th_37);
    let __th_39 = cons(vec![sym("add-r-lsl"), 14, 14, 13, 1], __th_38);
    let __th_40 = cons(vec![sym("ldr-b"), 0, 14, 0], __th_39);
    let __th_41 = cons(vec![sym("ldr-b"), 15, 14, 1], __th_40);
    let __th_42 = cons(vec![sym("add-r"), 0, 0, 15], __th_41);
    let __th_43 = cons(vec![sym("ldr-b"), 15, 14, 32], __th_42);
    let __th_44 = cons(vec![sym("add-r"), 0, 0, 15], __th_43);
    let __th_45 = cons(vec![sym("ldr-b"), 15, 14, 33], __th_44);
    let __th_46 = cons(vec![sym("add-r"), 0, 0, 15], __th_45);
    let __th_47 = cons(vec![sym("ubfm"), 15, 13, 0, 0], __th_46);
    let __th_48 = cons(vec![sym("add-i"), 15, 15, 1], __th_47);
    let __th_49 = cons(vec![sym("add-r"), 0, 0, 15], __th_48);
    let __th_50 = cons(vec![sym("ubfm"), 0, 0, 2, 63], __th_49);
    let __th_51 = cons(vec![sym("str-rb"), 0, 10, 13, 0], __th_50);
    let __th_52 = cons(vec![sym("ldr-b"), 0, 14, 16], __th_51);
    let __th_53 = cons(vec![sym("ldr-b"), 15, 14, 17], __th_52);
    let __th_54 = cons(vec![sym("add-r"), 0, 0, 15], __th_53);
    let __th_55 = cons(vec![sym("ldr-b"), 15, 14, 48], __th_54);
    let __th_56 = cons(vec![sym("add-r"), 0, 0, 15], __th_55);
    let __th_57 = cons(vec![sym("ldr-b"), 15, 14, 49], __th_56);
    let __th_58 = cons(vec![sym("add-r"), 0, 0, 15], __th_57);
    let __th_59 = cons(vec![sym("ubfm"), 15, 13, 0, 0], __th_58);
    let __th_60 = cons(vec![sym("add-i"), 15, 15, 1], __th_59);
    let __th_61 = cons(vec![sym("add-r"), 0, 0, 15], __th_60);
    let __th_62 = cons(vec![sym("ubfm"), 0, 0, 2, 63], __th_61);
    let __th_63 = cons(vec![sym("str-rb"), 0, 11, 13, 0], __th_62);
    let __th_64 = cons(vec![sym("add-i"), 13, 13, 1], __th_63);
    let __th_65 = cons(vec![sym("cmp-i"), 13, 8], __th_64);
    let __th_66 = cons(vec![sym("bcond"), "lo", ".Lr5a_c11c"], __th_65);
    let __th_67 = cons(vec![sym("add-i"), 1, 1, 16], __th_66);
    let __th_68 = cons(vec![sym("add-i"), 9, 9, 16], __th_67);
    let __th_69 = cons(vec![sym("add-i"), 2, 2, 48], __th_68);
    let __th_70 = cons(vec![sym("add-i"), 3, 3, 48], __th_69);
    let __th_71 = cons(vec![sym("add-i"), 10, 10, 8], __th_70);
    let __th_72 = cons(vec![sym("add-i"), 11, 11, 8], __th_71);
    let __th_73 = cons(vec![sym("sub-i"), 12, 12, 16], __th_72);
    let __th_74 = cons(vec![sym("cbnz"), 12, ".Lr5a_c11lp"], __th_73);
    let __th_75 = cons(vec![sym("add-i"), 31, 31, 64], __th_74);
    let __th_76 = cons(vec![sym("mov-rr"), 0, 17], __th_75);
    cons(vec![sym("b"), ".Lr5a_col_r"], __th_76)
}

/// Helper: emit AArch64 block address & table setup for flt=16 modes 0..3 (4:2:0), 4 (4:4:4), 5 (4:2:2), 6 (Gray), 7..9 (4:4:4 1/2..1/8).
// local
fn xa_r5a_jdec_blk_addr(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("lbl"), ".Lr5a_jdb_lp"], __th_1);
    let __th_3 = cons(vec![sym("ldr-x"), 1, 31, 512], __th_2);
    let __th_4 = cons(vec![sym("ldr-x"), 7, 31, 616], __th_3);
    let __th_5 = cons(vec![sym("ldr-x"), 9, 31, 744], __th_4);
    let __th_6 = cons(vec![sym("cmp-i"), 9, 4], __th_5);
    let __th_7 = cons(vec![sym("bcond"), "hs", ".Lr5a_jdb_ext"], __th_6);
    let __th_8 = cons(vec![sym("cmp-i"), 7, 4], __th_7);
    let __th_9 = cons(vec![sym("bcond"), "hs", ".Lr5a_jdb_c"], __th_8);
    let __th_10 = cons(vec![sym("movz"), 10, 4, 0], __th_9);
    let __th_11 = cons(vec![sym("sub-r"), 10, 10, 9], __th_10);
    let __th_12 = cons(vec![sym("lslv"), 0, 26, 10], __th_11);
    let __th_13 = cons(vec![sym("add-r"), 6, 19, 0], __th_12);
    let __th_14 = cons(vec![sym("sub-i"), 10, 10, 1], __th_13);
    let __th_15 = cons(vec![sym("movz"), 2, 1, 0], __th_14);
    let __th_16 = cons(vec![sym("lslv"), 2, 2, 10], __th_15);
    let __th_17 = cons(vec![sym("str-x"), 2, 31, 752], __th_16);
    let __th_18 = cons(vec![sym("ubfm"), 2, 7, 0, 0], __th_17);
    let __th_19 = cons(vec![sym("lslv"), 2, 2, 10], __th_18);
    let __th_20 = cons(vec![sym("add-r"), 6, 6, 2], __th_19);
    let __th_21 = cons(vec![sym("cmp-i"), 7, 2], __th_20);
    let __th_22 = cons(vec![sym("bcond"), "lo", ".Lr5a_jdb_y0"], __th_21);
    let __th_23 = cons(vec![sym("lslv"), 2, 1, 10], __th_22);
    let __th_24 = cons(vec![sym("add-r"), 6, 6, 2], __th_23);
    let __th_25 = cons(vec![sym("lbl"), ".Lr5a_jdb_y0"], __th_24);
    let __th_26 = cons(vec![sym("str-x"), 6, 31, 632], __th_25);
    let __th_27 = cons(vec![sym("str-x"), 1, 31, 640], __th_26);
    let __th_28 = cons(vec![sym("movz"), 2, 0, 0], __th_27);
    let __th_29 = cons(vec![sym("str-x"), 2, 31, 624], __th_28);
    let __th_30 = cons(vec![sym("add-i12"), 2, 21, 4], __th_29);
    let __th_31 = cons(vec![sym("str-x"), 2, 31, 648], __th_30);
    let __th_32 = cons(vec![sym("str-x"), 21, 31, 656], __th_31);
    let __th_33 = cons(vec![sym("add-i12"), 2, 21, 4], __th_32);
    let __th_34 = cons(vec![sym("add-i"), 2, 2, 512], __th_33);
    let __th_35 = cons(vec![sym("str-x"), 2, 31, 664], __th_34);
    let __th_36 = cons(vec![sym("b"), ".Lr5a_jdb_go"], __th_35);
    let __th_37 = cons(vec![sym("lbl"), ".Lr5a_jdb_ext"], __th_36);
    let __th_38 = cons(vec![sym("cmp-i"), 9, 5], __th_37);
    let __th_39 = cons(vec![sym("bcond"), "eq", ".Lr5a_jdb_m5"], __th_38);
    let __th_40 = cons(vec![sym("movz"), 10, 3, 0], __th_39);
    let __th_41 = cons(vec![sym("cmp-i"), 9, 7], __th_40);
    let __th_42 = cons(vec![sym("bcond"), "lo", ".Lr5a_jdb_m4"], __th_41);
    let __th_43 = cons(vec![sym("movz"), 10, 9, 0], __th_42);
    let __th_44 = cons(vec![sym("sub-r"), 10, 10, 9], __th_43);
    let __th_45 = cons(vec![sym("lbl"), ".Lr5a_jdb_m4"], __th_44);
    let __th_46 = cons(vec![sym("movz"), 2, 1, 0], __th_45);
    let __th_47 = cons(vec![sym("lslv"), 2, 2, 10], __th_46);
    let __th_48 = cons(vec![sym("str-x"), 2, 31, 752], __th_47);
    let __th_49 = cons(vec![sym("lslv"), 0, 26, 10], __th_48);
    let __th_50 = cons(vec![sym("add-r"), 6, 19, 0], __th_49);
    let __th_51 = cons(vec![sym("cbz"), 7, ".Lr5a_jdb_y0"], __th_50);
    let __th_52 = cons(vec![sym("lslv"), 2, 1, 10], __th_51);
    let __th_53 = cons(vec![sym("add-r"), 6, 6, 2], __th_52);
    let __th_54 = cons(vec![sym("cmp-i"), 7, 1], __th_53);
    let __th_55 = cons(vec![sym("bcond"), "eq", ".Lr5a_jdb_m41"], __th_54);
    let __th_56 = cons(vec![sym("add-r"), 6, 6, 1], __th_55);
    let __th_57 = cons(vec![sym("lbl"), ".Lr5a_jdb_m41"], __th_56);
    let __th_58 = cons(vec![sym("add-r"), 1, 1, 1], __th_57);
    let __th_59 = cons(vec![sym("add-i"), 7, 7, 3], __th_58);
    let __th_60 = cons(vec![sym("b"), ".Lr5a_jdb_c2"], __th_59);
    let __th_61 = cons(vec![sym("lbl"), ".Lr5a_jdb_m5"], __th_60);
    let __th_62 = cons(vec![sym("movz"), 2, 8, 0], __th_61);
    let __th_63 = cons(vec![sym("str-x"), 2, 31, 752], __th_62);
    let __th_64 = cons(vec![sym("cmp-i"), 7, 2], __th_63);
    let __th_65 = cons(vec![sym("bcond"), "hs", ".Lr5a_jdb_m5c"], __th_64);
    let __th_66 = cons(vec![sym("add-r-lsl"), 6, 19, 26, 4], __th_65);
    let __th_67 = cons(vec![sym("add-r-lsl"), 6, 6, 7, 3], __th_66);
    let __th_68 = cons(vec![sym("b"), ".Lr5a_jdb_y0"], __th_67);
    let __th_69 = cons(vec![sym("lbl"), ".Lr5a_jdb_m5c"], __th_68);
    let __th_70 = cons(vec![sym("add-r-lsl"), 6, 19, 26, 3], __th_69);
    let __th_71 = cons(vec![sym("add-r-lsl"), 6, 6, 1, 3], __th_70);
    let __th_72 = cons(vec![sym("cmp-i"), 7, 2], __th_71);
    let __th_73 = cons(vec![sym("bcond"), "eq", ".Lr5a_jdb_m51"], __th_72);
    let __th_74 = cons(vec![sym("add-r-lsl"), 6, 6, 1, 2], __th_73);
    let __th_75 = cons(vec![sym("lbl"), ".Lr5a_jdb_m51"], __th_74);
    let __th_76 = cons(vec![sym("ubfm"), 1, 1, 1, 63], __th_75);
    let __th_77 = cons(vec![sym("add-i"), 7, 7, 2], __th_76);
    let __th_78 = cons(vec![sym("b"), ".Lr5a_jdb_c2"], __th_77);
    let __th_79 = cons(vec![sym("lbl"), ".Lr5a_jdb_c"], __th_78);
    let __th_80 = cons(vec![sym("cbnz"), 9, ".Lr5a_jdb_cs"], __th_79);
    let __th_81 = cons(vec![sym("add-r-lsl"), 6, 19, 26, 3], __th_80);
    let __th_82 = cons(vec![sym("add-r-lsl"), 6, 6, 1, 4], __th_81);
    let __th_83 = cons(vec![sym("cmp-i"), 7, 4], __th_82);
    let __th_84 = cons(vec![sym("bcond"), "eq", ".Lr5a_jdb_cb"], __th_83);
    let __th_85 = cons(vec![sym("add-r-lsl"), 6, 6, 1, 2], __th_84);
    let __th_86 = cons(vec![sym("lbl"), ".Lr5a_jdb_cb"], __th_85);
    let __th_87 = cons(vec![sym("ubfm"), 1, 1, 1, 63], __th_86);
    let __th_88 = cons(vec![sym("movz"), 2, 8, 0], __th_87);
    let __th_89 = cons(vec![sym("str-x"), 2, 31, 752], __th_88);
    let __th_90 = cons(vec![sym("b"), ".Lr5a_jdb_c2"], __th_89);
    let __th_91 = cons(vec![sym("lbl"), ".Lr5a_jdb_cs"], __th_90);
    let __th_92 = cons(vec![sym("movz"), 10, 4, 0], __th_91);
    let __th_93 = cons(vec![sym("sub-r"), 10, 10, 9], __th_92);
    let __th_94 = cons(vec![sym("lslv"), 0, 26, 10], __th_93);
    let __th_95 = cons(vec![sym("add-r"), 6, 19, 0], __th_94);
    let __th_96 = cons(vec![sym("lslv"), 2, 1, 10], __th_95);
    let __th_97 = cons(vec![sym("add-r"), 6, 6, 2], __th_96);
    let __th_98 = cons(vec![sym("cmp-i"), 7, 4], __th_97);
    let __th_99 = cons(vec![sym("bcond"), "eq", ".Lr5a_jdb_cs1"], __th_98);
    let __th_100 = cons(vec![sym("add-r"), 6, 6, 1], __th_99);
    let __th_101 = cons(vec![sym("lbl"), ".Lr5a_jdb_cs1"], __th_100);
    let __th_102 = cons(vec![sym("movz"), 2, 1, 0], __th_101);
    let __th_103 = cons(vec![sym("lslv"), 2, 2, 10], __th_102);
    let __th_104 = cons(vec![sym("str-x"), 2, 31, 752], __th_103);
    let __th_105 = cons(vec![sym("add-r"), 1, 1, 1], __th_104);
    let __th_106 = cons(vec![sym("lbl"), ".Lr5a_jdb_c2"], __th_105);
    let __th_107 = cons(vec![sym("str-x"), 6, 31, 632], __th_106);
    let __th_108 = cons(vec![sym("str-x"), 1, 31, 640], __th_107);
    let __th_109 = cons(vec![sym("sub-i"), 7, 7, 3], __th_108);
    let __th_110 = cons(vec![sym("str-x"), 7, 31, 624], __th_109);
    let __th_111 = cons(vec![sym("add-i12"), 2, 21, 4], __th_110);
    let __th_112 = cons(vec![sym("add-i"), 2, 2, 256], __th_111);
    let __th_113 = cons(vec![sym("str-x"), 2, 31, 648], __th_112);
    let __th_114 = cons(vec![sym("add-i12"), 2, 21, 2], __th_113);
    let __th_115 = cons(vec![sym("str-x"), 2, 31, 656], __th_114);
    let __th_116 = cons(vec![sym("add-i12"), 2, 21, 4], __th_115);
    let __th_117 = cons(vec![sym("add-i"), 2, 2, 1536], __th_116);
    let __th_118 = cons(vec![sym("str-x"), 2, 31, 664], __th_117);
    cons(vec![sym("lbl"), ".Lr5a_jdb_go"], __th_118)
}

/// In-register 4x4 s32 NEON transpose: (va,vb,vc,vd) -> transposed in place using scratch (t0,t1,t2,t3).
// local
fn xa_r5a_trn4x4(acc: Val, a: Val, b: Val, c: Val, d: Val, t0: Val, t1: Val, t2: Val, t3: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(xa_r4a_r3(1317021696, t0, a, b), __th_1);
    let __th_3 = cons(xa_r4a_r3(1317038080, t1, a, b), __th_2);
    let __th_4 = cons(xa_r4a_r3(1317021696, t2, c, d), __th_3);
    let __th_5 = cons(xa_r4a_r3(1317038080, t3, c, d), __th_4);
    let __th_6 = cons(xa_r4a_r3(1321216000, a, t0, t2), __th_5);
    let __th_7 = cons(xa_r4a_r3(1321216000, b, t1, t3), __th_6);
    let __th_8 = cons(xa_r4a_r3(1321232384, c, t0, t2), __th_7);
    cons(xa_r4a_r3(1321232384, d, t1, t3), __th_8)
}

/// Load 4x4 s32 quadrant from [sp+src+0,32,64,96], transpose via NEON trn1/trn2, store to [sp+dst+0,32,64,96].
// local
fn xa_r5a_trn_quad(acc: Val, src: Val, dst: Val) -> Val {
    let __th_1 = xa_r5a_trn4x4({
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("ldr-q"), 0, 31, src], __th_1);
        let __th_3 = cons(vec![sym("ldr-q"), 1, 31, (src + 32)], __th_2);
        let __th_4 = cons(vec![sym("ldr-q"), 2, 31, (src + 64)], __th_3);
        cons(vec![sym("ldr-q"), 3, 31, (src + 96)], __th_4)
    }, 0, 1, 2, 3, 4, 5, 6, 7);
    let __th_2 = cons(vec![sym("str-q"), 0, 31, dst], __th_1);
    let __th_3 = cons(vec![sym("str-q"), 1, 31, (dst + 32)], __th_2);
    let __th_4 = cons(vec![sym("str-q"), 2, 31, (dst + 64)], __th_3);
    cons(vec![sym("str-q"), 3, 31, (dst + 96)], __th_4)
}

/// Emit NEON 4-row clamp-and-store for 8x8 IDCT (rows from [sp+off] cols 0..3 & [sp+off+128] cols 4..7 -> [x0], stride x1).
// local
fn xa_r5a_idct_st8_half(acc: Val, off: Val) -> Val {
    let a0 = xa_r5a_trn4x4({
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("ldr-q"), 0, 31, off], __th_1);
        let __th_3 = cons(vec![sym("ldr-q"), 1, 31, (off + 32)], __th_2);
        let __th_4 = cons(vec![sym("ldr-q"), 2, 31, (off + 64)], __th_3);
        cons(vec![sym("ldr-q"), 3, 31, (off + 96)], __th_4)
    }, 0, 1, 2, 3, 4, 5, 6, 7);
    let a1 = xa_r5a_trn4x4({
        let __th_1 = a0;
        let __th_2 = cons(vec![sym("ldr-q"), 16, 31, (off + 128)], __th_1);
        let __th_3 = cons(vec![sym("ldr-q"), 17, 31, (off + 160)], __th_2);
        let __th_4 = cons(vec![sym("ldr-q"), 18, 31, (off + 192)], __th_3);
        cons(vec![sym("ldr-q"), 19, 31, (off + 224)], __th_4)
    }, 16, 17, 18, 19, 4, 5, 6, 7);
    let row = (|a, lo, hi| {
        let __th_1 = a;
        let __th_2 = cons(vec![sym("v-add"), sym("s4"), lo, lo, 27], __th_1);
        let __th_3 = cons(vec![sym("v-add"), sym("s4"), hi, hi, 27], __th_2);
        let __th_4 = cons(xa_r4a_r2(241256448, 20, lo), __th_3);
        let __th_5 = cons(xa_r4a_r2(1314998272, 20, hi), __th_4);
        let __th_6 = cons(xa_r4a_r2(773924864, 20, 20), __th_5);
        let __th_7 = cons(vec![sym("str-d"), 20, 0, 0], __th_6);
        cons(vec![sym("add-r"), 0, 0, 1], __th_7)
    });
    row(row(row(row(a1, 0, 16), 1, 17), 2, 18), 3, 19)
}

/// Emit NEON 4x4 IDCT clamp-and-store ([sp+0,32,64,96] -> [x0], stride x1, 4x str-s).
// local
fn xa_r5a_idct_st4(acc: Val) -> Val {
    let b0 = xa_r5a_trn4x4({
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("ldr-q"), 0, 31, 0], __th_1);
        let __th_3 = cons(vec![sym("ldr-q"), 1, 31, 32], __th_2);
        let __th_4 = cons(vec![sym("ldr-q"), 2, 31, 64], __th_3);
        cons(vec![sym("ldr-q"), 3, 31, 96], __th_4)
    }, 0, 1, 2, 3, 4, 5, 6, 7);
    let r4 = (|a, vr| {
        let __th_1 = a;
        let __th_2 = cons(vec![sym("v-add"), sym("s4"), vr, vr, 27], __th_1);
        let __th_3 = cons(xa_r4a_r2(241256448, 20, vr), __th_2);
        let __th_4 = cons(xa_r4a_r2(773924864, 20, 20), __th_3);
        let __th_5 = cons(vec![sym("raw-u32"), 3170893844], __th_4);
        cons(vec![sym("add-r"), 0, 0, 1], __th_5)
    });
    r4(r4(r4(r4(b0, 0), 1), 2), 3)
}

/// Emit NEON 8x8 u8 block load - 128 + transpose into [sp+256..511] (replaces 64-iter scalar load loop in flt 15!).
// local
fn xa_r5a_jenc_ld8x8_neon(acc: Val) -> Val {
    let half = (|a, dst0, dst4| {
        let a0 = {
            let __th_1 = a;
            let __th_2 = cons(vec![sym("ldr-d"), 0, 6, 0], __th_1);
            let __th_3 = cons(vec![sym("add-r"), 6, 6, 8], __th_2);
            let __th_4 = cons(vec![sym("ldr-d"), 1, 6, 0], __th_3);
            let __th_5 = cons(vec![sym("add-r"), 6, 6, 8], __th_4);
            let __th_6 = cons(vec![sym("ldr-d"), 2, 6, 0], __th_5);
            let __th_7 = cons(vec![sym("add-r"), 6, 6, 8], __th_6);
            let __th_8 = cons(vec![sym("ldr-d"), 3, 6, 0], __th_7);
            let __th_9 = cons(vec![sym("add-r"), 6, 6, 8], __th_8);
            let __th_10 = cons(xa_r4a_r2(789095424, 0, 0), __th_9);
            let __th_11 = cons(xa_r4a_r2(789095424, 1, 1), __th_10);
            let __th_12 = cons(xa_r4a_r2(789095424, 2, 2), __th_11);
            let __th_13 = cons(xa_r4a_r2(789095424, 3, 3), __th_12);
            let __th_14 = cons(vec![sym("v-sub"), sym("h8"), 0, 0, 26], __th_13);
            let __th_15 = cons(vec![sym("v-sub"), sym("h8"), 1, 1, 26], __th_14);
            let __th_16 = cons(vec![sym("v-sub"), sym("h8"), 2, 2, 26], __th_15);
            let __th_17 = cons(vec![sym("v-sub"), sym("h8"), 3, 3, 26], __th_16);
            let __th_18 = cons(xa_r4a_r2(1326490624, 16, 0), __th_17);
            let __th_19 = cons(xa_r4a_r2(1326490624, 17, 1), __th_18);
            let __th_20 = cons(xa_r4a_r2(1326490624, 18, 2), __th_19);
            let __th_21 = cons(xa_r4a_r2(1326490624, 19, 3), __th_20);
            let __th_22 = cons(xa_r4a_r2(252748800, 0, 0), __th_21);
            let __th_23 = cons(xa_r4a_r2(252748800, 1, 1), __th_22);
            let __th_24 = cons(xa_r4a_r2(252748800, 2, 2), __th_23);
            cons(xa_r4a_r2(252748800, 3, 3), __th_24)
        };
        let a1 = xa_r5a_trn4x4(a0, 0, 1, 2, 3, 4, 5, 6, 7);
        let a2 = xa_r5a_trn4x4(a1, 16, 17, 18, 19, 4, 5, 6, 7);
        let __th_1 = a2;
        let __th_2 = cons(vec![sym("str-q"), 0, 31, dst0], __th_1);
        let __th_3 = cons(vec![sym("str-q"), 1, 31, (dst0 + 32)], __th_2);
        let __th_4 = cons(vec![sym("str-q"), 2, 31, (dst0 + 64)], __th_3);
        let __th_5 = cons(vec![sym("str-q"), 3, 31, (dst0 + 96)], __th_4);
        let __th_6 = cons(vec![sym("str-q"), 16, 31, dst4], __th_5);
        let __th_7 = cons(vec![sym("str-q"), 17, 31, (dst4 + 32)], __th_6);
        let __th_8 = cons(vec![sym("str-q"), 18, 31, (dst4 + 64)], __th_7);
        cons(vec![sym("str-q"), 19, 31, (dst4 + 96)], __th_8)
    });
    half(half({
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("movz"), 10, 128, 0], __th_1);
        cons(xa_r4a_r2(1308756992, 26, 10), __th_2)
    }, 256, 384), 272, 400)
}

/// Emit AArch64 NEON `flt 16` Baseline JPEG MCU-row decoder (modes 0..3=4:2:0, 4=4:4:4, 5=4:2:2, 6=Gray, 7..9=4:4:4 scaled).
// local
fn xa_r5a_jdec_row_onto(acc: Val) -> Val {
    let a0 = xa_r5a_jdec_blk_addr({
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("lbl"), ".Lr5a_jdec_row"], __th_1);
        let __th_3 = cons(vec![sym("sub-i"), 31, 31, 768], __th_2);
        let __th_4 = cons(vec![sym("str-x"), 19, 31, 680], __th_3);
        let __th_5 = cons(vec![sym("str-x"), 20, 31, 688], __th_4);
        let __th_6 = cons(vec![sym("str-x"), 21, 31, 696], __th_5);
        let __th_7 = cons(vec![sym("str-x"), 22, 31, 704], __th_6);
        let __th_8 = cons(vec![sym("str-x"), 23, 31, 712], __th_7);
        let __th_9 = cons(vec![sym("str-x"), 24, 31, 720], __th_8);
        let __th_10 = cons(vec![sym("str-x"), 25, 31, 728], __th_9);
        let __th_11 = cons(vec![sym("str-x"), 26, 31, 736], __th_10);
        let __th_12 = cons(vec![sym("mov-rr"), 19, 1], __th_11);
        let __th_13 = cons(vec![sym("mov-rr"), 20, 2], __th_12);
        let __th_14 = cons(vec![sym("mov-rr"), 21, 3], __th_13);
        let __th_15 = cons(vec![sym("ubfm"), 0, 15, 0, 3], __th_14);
        let __th_16 = cons(vec![sym("str-x"), 0, 31, 744], __th_15);
        let __th_17 = cons(vec![sym("ubfm"), 0, 15, 4, 27], __th_16);
        let __th_18 = cons(vec![sym("str-x"), 0, 31, 512], __th_17);
        let __th_19 = cons(vec![sym("ubfm"), 0, 15, 28, 51], __th_18);
        let __th_20 = cons(vec![sym("str-x"), 0, 31, 520], __th_19);
        let __th_21 = cons(vec![sym("add-r"), 8, 19, 4], __th_20);
        let __th_22 = cons(vec![sym("str-x"), 8, 31, 528], __th_21);
        let __th_23 = cons(vec![sym("ldr-x"), 22, 8, 0], __th_22);
        let __th_24 = cons(vec![sym("add-r"), 22, 20, 22], __th_23);
        let __th_25 = cons(vec![sym("ldr-x"), 24, 8, 8], __th_24);
        let __th_26 = cons(vec![sym("ldr-x"), 25, 8, 16], __th_25);
        let __th_27 = cons(vec![sym("cbnz"), 25, ".Lr5a_jdi_sh"], __th_26);
        let __th_28 = cons(vec![sym("movz"), 24, 0, 0], __th_27);
        let __th_29 = cons(vec![sym("b"), ".Lr5a_jdi_dn"], __th_28);
        let __th_30 = cons(vec![sym("lbl"), ".Lr5a_jdi_sh"], __th_29);
        let __th_31 = cons(vec![sym("movz"), 1, 64, 0], __th_30);
        let __th_32 = cons(vec![sym("sub-r"), 1, 1, 25], __th_31);
        let __th_33 = cons(vec![sym("lslv"), 24, 24, 1], __th_32);
        let __th_34 = cons(vec![sym("lbl"), ".Lr5a_jdi_dn"], __th_33);
        let __th_35 = cons(vec![sym("ldr-x"), 0, 8, 24], __th_34);
        let __th_36 = cons(vec![sym("str-x"), 0, 31, 592], __th_35);
        let __th_37 = cons(vec![sym("ldr-x"), 0, 8, 32], __th_36);
        let __th_38 = cons(vec![sym("str-x"), 0, 31, 600], __th_37);
        let __th_39 = cons(vec![sym("ldr-x"), 0, 8, 40], __th_38);
        let __th_40 = cons(vec![sym("str-x"), 0, 31, 608], __th_39);
        let __th_41 = cons(vec![sym("ldr-x"), 0, 8, 56], __th_40);
        let __th_42 = cons(vec![sym("add-r"), 0, 20, 0], __th_41);
        let __th_43 = cons(vec![sym("str-x"), 0, 31, 536], __th_42);
        let __th_44 = cons(vec![sym("sub-i"), 23, 0, 4], __th_43);
        let __th_45 = cons(vec![sym("movz"), 26, 0, 0], __th_44);
        let __th_46 = cons(vec![sym("lbl"), ".Lr5a_jdm_lp"], __th_45);
        let __th_47 = cons(vec![sym("ldr-x"), 1, 31, 520], __th_46);
        let __th_48 = cons(vec![sym("cmp-r"), 26, 1], __th_47);
        let __th_49 = cons(vec![sym("bcond"), "hs", ".Lr5a_jd_ok"], __th_48);
        let __th_50 = cons(vec![sym("str-x"), 22, 31, 544], __th_49);
        let __th_51 = cons(vec![sym("str-x"), 24, 31, 552], __th_50);
        let __th_52 = cons(vec![sym("str-x"), 25, 31, 560], __th_51);
        let __th_53 = cons(vec![sym("ldr-x"), 0, 31, 592], __th_52);
        let __th_54 = cons(vec![sym("str-x"), 0, 31, 568], __th_53);
        let __th_55 = cons(vec![sym("ldr-x"), 0, 31, 600], __th_54);
        let __th_56 = cons(vec![sym("str-x"), 0, 31, 576], __th_55);
        let __th_57 = cons(vec![sym("ldr-x"), 0, 31, 608], __th_56);
        let __th_58 = cons(vec![sym("str-x"), 0, 31, 584], __th_57);
        let __th_59 = cons(vec![sym("movz"), 0, 0, 0], __th_58);
        cons(vec![sym("str-x"), 0, 31, 616], __th_59)
    });
    let a1 = xa_r5a_jdec_huff(a0);
    let a2 = {
        let __th_1 = a1;
        let __th_2 = cons(vec![sym("cbnz"), 17, ".Lr5a_jdi_fl"], __th_1);
        let __th_3 = cons(vec![sym("ldr-x"), 0, 31, 672], __th_2);
        let __th_4 = cons(vec![sym("add-i"), 0, 0, 4], __th_3);
        let __th_5 = cons(vec![sym("sbfm"), 0, 0, 3, 63], __th_4);
        let __th_6 = cons(vec![sym("add-i"), 0, 0, 128], __th_5);
        let __th_7 = cons(vec![sym("cmp-i"), 0, 0], __th_6);
        let __th_8 = cons(vec![sym("bcond"), "ge", ".Lr5a_jdc_lo"], __th_7);
        let __th_9 = cons(vec![sym("movz"), 0, 0, 0], __th_8);
        let __th_10 = cons(vec![sym("lbl"), ".Lr5a_jdc_lo"], __th_9);
        let __th_11 = cons(vec![sym("cmp-i"), 0, 255], __th_10);
        let __th_12 = cons(vec![sym("bcond"), "le", ".Lr5a_jdc_hi"], __th_11);
        let __th_13 = cons(vec![sym("movz"), 0, 255, 0], __th_12);
        let __th_14 = cons(vec![sym("lbl"), ".Lr5a_jdc_hi"], __th_13);
        let __th_15 = cons(xa_r4a_r2(1308691456, 0, 0), __th_14);
        let __th_16 = cons(vec![sym("ldr-x"), 6, 31, 632], __th_15);
        let __th_17 = cons(vec![sym("ldr-x"), 1, 31, 640], __th_16);
        let __th_18 = cons(vec![sym("ldr-x"), 7, 31, 752], __th_17);
        let __th_19 = cons(vec![sym("cmp-i"), 7, 1], __th_18);
        let __th_20 = cons(vec![sym("bcond"), "ne", ".Lr5a_jdc_s2"], __th_19);
        let __th_21 = cons(vec![sym("str-b"), 0, 6, 0], __th_20);
        let __th_22 = cons(vec![sym("b"), ".Lr5a_jdb_nx"], __th_21);
        let __th_23 = cons(vec![sym("lbl"), ".Lr5a_jdc_s2"], __th_22);
        let __th_24 = cons(vec![sym("cmp-i"), 7, 8], __th_23);
        let __th_25 = cons(vec![sym("bcond"), "eq", ".Lr5a_jdc_st"], __th_24);
        let __th_26 = cons(vec![sym("orr-r-lsl"), 0, 0, 0, 8], __th_25);
        let __th_27 = cons(vec![sym("cmp-i"), 7, 2], __th_26);
        let __th_28 = cons(vec![sym("bcond"), "ne", ".Lr5a_jdc_s4"], __th_27);
        let __th_29 = cons(vec![sym("str-h"), 0, 6, 0], __th_28);
        let __th_30 = cons(vec![sym("add-r"), 6, 6, 1], __th_29);
        let __th_31 = cons(vec![sym("str-h"), 0, 6, 0], __th_30);
        let __th_32 = cons(vec![sym("b"), ".Lr5a_jdb_nx"], __th_31);
        let __th_33 = cons(vec![sym("lbl"), ".Lr5a_jdc_s4"], __th_32);
        let __th_34 = cons(vec![sym("orr-r-lsl"), 0, 0, 0, 16], __th_33);
        let __th_35 = cons(vec![sym("str-w"), 0, 6, 0], __th_34);
        let __th_36 = cons(vec![sym("add-r"), 6, 6, 1], __th_35);
        let __th_37 = cons(vec![sym("str-w"), 0, 6, 0], __th_36);
        let __th_38 = cons(vec![sym("add-r"), 6, 6, 1], __th_37);
        let __th_39 = cons(vec![sym("str-w"), 0, 6, 0], __th_38);
        let __th_40 = cons(vec![sym("add-r"), 6, 6, 1], __th_39);
        let __th_41 = cons(vec![sym("str-w"), 0, 6, 0], __th_40);
        let __th_42 = cons(vec![sym("b"), ".Lr5a_jdb_nx"], __th_41);
        let __th_43 = cons(vec![sym("lbl"), ".Lr5a_jdc_st"], __th_42);
        let __th_44 = cons(vec![sym("str-d"), 0, 6, 0], __th_43);
        let __th_45 = cons(vec![sym("add-r"), 6, 6, 1], __th_44);
        let __th_46 = cons(vec![sym("sub-i"), 7, 7, 1], __th_45);
        let __th_47 = cons(vec![sym("cbnz"), 7, ".Lr5a_jdc_st"], __th_46);
        let __th_48 = cons(vec![sym("b"), ".Lr5a_jdb_nx"], __th_47);
        let __th_49 = cons(vec![sym("lbl"), ".Lr5a_jdi_fl"], __th_48);
        let __th_50 = cons(vec![sym("ldr-x"), 0, 31, 672], __th_49);
        let __th_51 = cons(vec![sym("add-i"), 11, 0, 1024], __th_50);
        let __th_52 = cons(vec![sym("cmp-i"), 11, 2047], __th_51);
        let __th_53 = cons(vec![sym("bcond"), "hi", ".Lr5a_jd_rb"], __th_52);
        let __th_54 = cons(vec![sym("ldr-x"), 7, 31, 752], __th_53);
        let __th_55 = cons(vec![sym("cmp-i"), 7, 4], __th_54);
        let __th_56 = cons(vec![sym("bcond"), "eq", ".Lr5a_jdi_4"], __th_55);
        let __th_57 = cons(vec![sym("cmp-i"), 7, 2], __th_56);
        cons(vec![sym("bcond"), "eq", ".Lr5a_jdi_2"], __th_57)
    };
    let a3 = xa_r5a_idct2_pass_onto(
        {
            let __th_1 = xa_r5a_idct4_pass_onto(
                {
                    let __th_1 = xa_r5a_idct_pass_onto(a2, ".Lr5a_jip1", 256, 0, 1024, 11);
                    let __th_2 = cons(vec![sym("b"), ".Lr5a_jitr0"], __th_1);
                    cons(vec![sym("lbl"), ".Lr5a_jdi_4"], __th_2)
                },
                ".Lr5a_j4p1",
                32,
                2048,
                12
            );
            let __th_2 = cons(vec![sym("b"), ".Lr5a_jitr0"], __th_1);
            cons(vec![sym("lbl"), ".Lr5a_jdi_2"], __th_2)
        },
        ".Lr5a_j2p1",
        32,
        4096,
        13
    );
    let a4 = xa_r5a_trn_quad(xa_r5a_trn_quad({
        let __th_1 = xa_r5a_trn_quad(xa_r5a_trn_quad({
            let __th_1 = a3;
            let __th_2 = cons(vec![sym("lbl"), ".Lr5a_jitr0"], __th_1);
            cons(vec![sym("ldr-x"), 14, 31, 752], __th_2)
        }, 0, 256), 16, 384);
        let __th_2 = cons(vec![sym("cmp-i"), 14, 4], __th_1);
        let __th_3 = cons(vec![sym("bcond"), "eq", ".Lr5a_jdi_4b"], __th_2);
        let __th_4 = cons(vec![sym("cmp-i"), 14, 2], __th_3);
        cons(vec![sym("bcond"), "eq", ".Lr5a_jdi_2b"], __th_4)
    }, 128, 272), 144, 400);
    let a5 = xa_r5a_idct2_pass_onto(
        {
            let __th_1 = xa_r5a_idct4_pass_onto(
                {
                    let __th_1 = xa_r5a_idct_pass_onto(a4, ".Lr5a_jip2", 256, 0, 131072, 18);
                    let __th_2 = cons(vec![sym("b"), ".Lr5a_jist0"], __th_1);
                    cons(vec![sym("lbl"), ".Lr5a_jdi_4b"], __th_2)
                },
                ".Lr5a_j4p2",
                16,
                262144,
                19
            );
            let __th_2 = cons(vec![sym("b"), ".Lr5a_jist0"], __th_1);
            cons(vec![sym("lbl"), ".Lr5a_jdi_2b"], __th_2)
        },
        ".Lr5a_j2p2",
        16,
        524288,
        20
    );
    let __th_1 = {
        let __th_1 = xa_r5a_idct_st8_half(xa_r5a_idct_st8_half({
            let __th_1 = a5;
            let __th_2 = cons(vec![sym("lbl"), ".Lr5a_jist0"], __th_1);
            let __th_3 = xa_r5a_dup_s4(27, 128, __th_2);
            let __th_4 = cons(vec![sym("ldr-x"), 0, 31, 632], __th_3);
            let __th_5 = cons(vec![sym("ldr-x"), 1, 31, 640], __th_4);
            let __th_6 = cons(vec![sym("ldr-x"), 14, 31, 752], __th_5);
            let __th_7 = cons(vec![sym("cmp-i"), 14, 4], __th_6);
            let __th_8 = cons(vec![sym("bcond"), "eq", ".Lr5a_jist4"], __th_7);
            let __th_9 = cons(vec![sym("cmp-i"), 14, 2], __th_8);
            cons(vec![sym("bcond"), "eq", ".Lr5a_jist2"], __th_9)
        }, 0), 16);
        let __th_2 = cons(vec![sym("b"), ".Lr5a_jdb_nx"], __th_1);
        cons(vec![sym("lbl"), ".Lr5a_jist4"], __th_2)
    };
    let __th_2 = xa_r5a_idct_st4(__th_1);
    let __th_3 = cons(vec![sym("b"), ".Lr5a_jdb_nx"], __th_2);
    let __th_4 = cons(vec![sym("lbl"), ".Lr5a_jist2"], __th_3);
    let __th_5 = cons(vec![sym("ldr-q"), 0, 31, 0], __th_4);
    let __th_6 = cons(vec![sym("ldr-q"), 1, 31, 32], __th_5);
    let __th_7 = cons(xa_r4a_r3(1317021696, 2, 0, 1), __th_6);
    let __th_8 = cons(xa_r4a_r3(1317038080, 3, 0, 1), __th_7);
    let __th_9 = cons(vec![sym("v-add"), sym("s4"), 2, 2, 27], __th_8);
    let __th_10 = cons(vec![sym("v-add"), sym("s4"), 3, 3, 27], __th_9);
    let __th_11 = cons(xa_r4a_r2(241256448, 20, 2), __th_10);
    let __th_12 = cons(xa_r4a_r2(1314998272, 20, 3), __th_11);
    let __th_13 = cons(xa_r4a_r2(773924864, 20, 20), __th_12);
    let __th_14 = cons(vec![sym("str-d"), 20, 31, 0], __th_13);
    let __th_15 = cons(vec![sym("ldr-h"), 10, 31, 0], __th_14);
    let __th_16 = cons(vec![sym("str-h"), 10, 0, 0], __th_15);
    let __th_17 = cons(vec![sym("add-r"), 0, 0, 1], __th_16);
    let __th_18 = cons(vec![sym("ldr-h"), 10, 31, 4], __th_17);
    let __th_19 = cons(vec![sym("str-h"), 10, 0, 0], __th_18);
    let __th_20 = cons(vec![sym("lbl"), ".Lr5a_jdb_nx"], __th_19);
    let __th_21 = cons(vec![sym("ldr-x"), 9, 31, 744], __th_20);
    let __th_22 = cons(vec![sym("movz"), 0, 6, 0], __th_21);
    let __th_23 = cons(vec![sym("cmp-i"), 9, 4], __th_22);
    let __th_24 = cons(vec![sym("bcond"), "lo", ".Lr5a_jdb_n2"], __th_23);
    let __th_25 = cons(vec![sym("movz"), 0, 3, 0], __th_24);
    let __th_26 = cons(vec![sym("cmp-i"), 9, 5], __th_25);
    let __th_27 = cons(vec![sym("bcond"), "ne", ".Lr5a_jdb_n1"], __th_26);
    let __th_28 = cons(vec![sym("movz"), 0, 4, 0], __th_27);
    let __th_29 = cons(vec![sym("b"), ".Lr5a_jdb_n2"], __th_28);
    let __th_30 = cons(vec![sym("lbl"), ".Lr5a_jdb_n1"], __th_29);
    let __th_31 = cons(vec![sym("cmp-i"), 9, 6], __th_30);
    let __th_32 = cons(vec![sym("bcond"), "ne", ".Lr5a_jdb_n2"], __th_31);
    let __th_33 = cons(vec![sym("movz"), 0, 1, 0], __th_32);
    let __th_34 = cons(vec![sym("lbl"), ".Lr5a_jdb_n2"], __th_33);
    let __th_35 = cons(vec![sym("ldr-x"), 7, 31, 616], __th_34);
    let __th_36 = cons(vec![sym("add-i"), 7, 7, 1], __th_35);
    let __th_37 = cons(vec![sym("str-x"), 7, 31, 616], __th_36);
    let __th_38 = cons(vec![sym("cmp-r"), 7, 0], __th_37);
    let __th_39 = cons(vec![sym("bcond"), "lo", ".Lr5a_jdb_lp"], __th_38);
    let __th_40 = cons(vec![sym("add-i"), 26, 26, 1], __th_39);
    let __th_41 = cons(vec![sym("b"), ".Lr5a_jdm_lp"], __th_40);
    let __th_42 = cons(vec![sym("lbl"), ".Lr5a_jd_rb"], __th_41);
    let __th_43 = cons(vec![sym("ldr-x"), 22, 31, 544], __th_42);
    let __th_44 = cons(vec![sym("ldr-x"), 24, 31, 552], __th_43);
    let __th_45 = cons(vec![sym("ldr-x"), 25, 31, 560], __th_44);
    let __th_46 = cons(vec![sym("ldr-x"), 0, 31, 568], __th_45);
    let __th_47 = cons(vec![sym("str-x"), 0, 31, 592], __th_46);
    let __th_48 = cons(vec![sym("ldr-x"), 0, 31, 576], __th_47);
    let __th_49 = cons(vec![sym("str-x"), 0, 31, 600], __th_48);
    let __th_50 = cons(vec![sym("ldr-x"), 0, 31, 584], __th_49);
    let __th_51 = cons(vec![sym("str-x"), 0, 31, 608], __th_50);
    let __th_52 = cons(vec![sym("movz"), 7, 1, 0], __th_51);
    let __th_53 = cons(vec![sym("b"), ".Lr5a_jd_fn"], __th_52);
    let __th_54 = cons(vec![sym("lbl"), ".Lr5a_jd_ok"], __th_53);
    let __th_55 = cons(vec![sym("movz"), 7, 0, 0], __th_54);
    let __th_56 = cons(vec![sym("lbl"), ".Lr5a_jd_fn"], __th_55);
    let __th_57 = cons(vec![sym("cbnz"), 25, ".Lr5a_jdo_sh"], __th_56);
    let __th_58 = cons(vec![sym("movz"), 24, 0, 0], __th_57);
    let __th_59 = cons(vec![sym("b"), ".Lr5a_jdo_dn"], __th_58);
    let __th_60 = cons(vec![sym("lbl"), ".Lr5a_jdo_sh"], __th_59);
    let __th_61 = cons(vec![sym("movz"), 1, 64, 0], __th_60);
    let __th_62 = cons(vec![sym("sub-r"), 1, 1, 25], __th_61);
    let __th_63 = cons(vec![sym("lsrv"), 24, 24, 1], __th_62);
    let __th_64 = cons(vec![sym("lbl"), ".Lr5a_jdo_dn"], __th_63);
    let __th_65 = cons(vec![sym("ldr-x"), 8, 31, 528], __th_64);
    let __th_66 = cons(vec![sym("sub-r"), 22, 22, 20], __th_65);
    let __th_67 = cons(vec![sym("str-x"), 22, 8, 0], __th_66);
    let __th_68 = cons(vec![sym("str-x"), 24, 8, 8], __th_67);
    let __th_69 = cons(vec![sym("str-x"), 25, 8, 16], __th_68);
    let __th_70 = cons(vec![sym("ldr-x"), 0, 31, 592], __th_69);
    let __th_71 = cons(vec![sym("str-x"), 0, 8, 24], __th_70);
    let __th_72 = cons(vec![sym("ldr-x"), 0, 31, 600], __th_71);
    let __th_73 = cons(vec![sym("str-x"), 0, 8, 32], __th_72);
    let __th_74 = cons(vec![sym("ldr-x"), 0, 31, 608], __th_73);
    let __th_75 = cons(vec![sym("str-x"), 0, 8, 40], __th_74);
    let __th_76 = cons(vec![sym("str-x"), 26, 8, 48], __th_75);
    let __th_77 = cons(vec![sym("str-x"), 7, 8, 56], __th_76);
    let __th_78 = cons(vec![sym("ldr-x"), 19, 31, 680], __th_77);
    let __th_79 = cons(vec![sym("ldr-x"), 20, 31, 688], __th_78);
    let __th_80 = cons(vec![sym("ldr-x"), 21, 31, 696], __th_79);
    let __th_81 = cons(vec![sym("ldr-x"), 22, 31, 704], __th_80);
    let __th_82 = cons(vec![sym("ldr-x"), 23, 31, 712], __th_81);
    let __th_83 = cons(vec![sym("ldr-x"), 24, 31, 720], __th_82);
    let __th_84 = cons(vec![sym("ldr-x"), 25, 31, 728], __th_83);
    let __th_85 = cons(vec![sym("ldr-x"), 26, 31, 736], __th_84);
    let __th_86 = cons(vec![sym("add-i"), 31, 31, 768], __th_85);
    let __th_87 = cons(vec![sym("movz"), 0, 1, 0], __th_86);
    cons(vec![sym("b"), ".Lr5a_jd_r"], __th_87)
}

/// Emit inline NEON 16x16 RGB24 -> 384B L1 stack [sp+640..1023] (Y[256]|Cb[64]|Cr[64]) for flt 15 mode=11.
// local
fn xa_r5a_jenc_rgb16(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_r5a_hoist_rgb_ycc(__th_1);
    let __th_3 = cons(vec![sym("add-r-lsl"), 6, 26, 26, 1], __th_2);
    let __th_4 = cons(vec![sym("add-r-lsl"), 6, 20, 6, 4], __th_3);
    let __th_5 = cons(vec![sym("ldr-x"), 8, 31, 1032], __th_4);
    let __th_6 = cons(vec![sym("add-i"), 9, 31, 640], __th_5);
    let __th_7 = cons(vec![sym("add-i"), 10, 31, 896], __th_6);
    let __th_8 = cons(vec![sym("add-i"), 11, 31, 960], __th_7);
    let __th_9 = cons(vec![sym("movz"), 12, 8, 0], __th_8);
    let __th_10 = cons(vec![sym("lbl"), ".Lr5a_r16lp"], __th_9);
    let __th_11 = cons(vec![sym("raw-u32"), 1279279296], __th_10);
    let __th_12 = xa_r5a_ycc_row8(None, 16, __th_11);
    let __th_13 = xa_r5a_ycc_row8(true, 16, __th_12);
    let __th_14 = cons(vec![sym("str-q"), 6, 9, 0], __th_13);
    let __th_15 = cons(vec![sym("str-q"), 7, 31, 0], __th_14);
    let __th_16 = cons(vec![sym("add-r"), 6, 6, 8], __th_15);
    let __th_17 = cons(vec![sym("raw-u32"), 1279279296], __th_16);
    let __th_18 = xa_r5a_ycc_row8(None, 48, __th_17);
    let __th_19 = xa_r5a_ycc_row8(true, 48, __th_18);
    let __th_20 = cons(vec![sym("str-q"), 6, 9, 16], __th_19);
    let __th_21 = cons(vec![sym("str-q"), 7, 31, 32], __th_20);
    let __th_22 = cons(vec![sym("add-r"), 6, 6, 8], __th_21);
    let __th_23 = cons(vec![sym("add-i"), 9, 9, 32], __th_22);
    let __th_24 = cons(vec![sym("movz"), 13, 0, 0], __th_23);
    let __th_25 = cons(vec![sym("lbl"), ".Lr5a_r16c"], __th_24);
    let __th_26 = cons(vec![sym("add-i"), 14, 31, 0], __th_25);
    let __th_27 = cons(vec![sym("add-r-lsl"), 14, 14, 13, 1], __th_26);
    let __th_28 = cons(vec![sym("ldr-b"), 0, 14, 0], __th_27);
    let __th_29 = cons(vec![sym("ldr-b"), 1, 14, 1], __th_28);
    let __th_30 = cons(vec![sym("add-r"), 0, 0, 1], __th_29);
    let __th_31 = cons(vec![sym("ldr-b"), 1, 14, 32], __th_30);
    let __th_32 = cons(vec![sym("add-r"), 0, 0, 1], __th_31);
    let __th_33 = cons(vec![sym("ldr-b"), 1, 14, 33], __th_32);
    let __th_34 = cons(vec![sym("add-r"), 0, 0, 1], __th_33);
    let __th_35 = cons(vec![sym("ubfm"), 1, 13, 0, 0], __th_34);
    let __th_36 = cons(vec![sym("add-i"), 1, 1, 1], __th_35);
    let __th_37 = cons(vec![sym("add-r"), 0, 0, 1], __th_36);
    let __th_38 = cons(vec![sym("ubfm"), 0, 0, 2, 63], __th_37);
    let __th_39 = cons(vec![sym("str-rb"), 0, 10, 13, 0], __th_38);
    let __th_40 = cons(vec![sym("ldr-b"), 0, 14, 16], __th_39);
    let __th_41 = cons(vec![sym("ldr-b"), 1, 14, 17], __th_40);
    let __th_42 = cons(vec![sym("add-r"), 0, 0, 1], __th_41);
    let __th_43 = cons(vec![sym("ldr-b"), 1, 14, 48], __th_42);
    let __th_44 = cons(vec![sym("add-r"), 0, 0, 1], __th_43);
    let __th_45 = cons(vec![sym("ldr-b"), 1, 14, 49], __th_44);
    let __th_46 = cons(vec![sym("add-r"), 0, 0, 1], __th_45);
    let __th_47 = cons(vec![sym("ubfm"), 1, 13, 0, 0], __th_46);
    let __th_48 = cons(vec![sym("add-i"), 1, 1, 1], __th_47);
    let __th_49 = cons(vec![sym("add-r"), 0, 0, 1], __th_48);
    let __th_50 = cons(vec![sym("ubfm"), 0, 0, 2, 63], __th_49);
    let __th_51 = cons(vec![sym("str-rb"), 0, 11, 13, 0], __th_50);
    let __th_52 = cons(vec![sym("add-i"), 13, 13, 1], __th_51);
    let __th_53 = cons(vec![sym("cmp-i"), 13, 8], __th_52);
    let __th_54 = cons(vec![sym("bcond"), "lo", ".Lr5a_r16c"], __th_53);
    let __th_55 = cons(vec![sym("add-i"), 10, 10, 8], __th_54);
    let __th_56 = cons(vec![sym("add-i"), 11, 11, 8], __th_55);
    let __th_57 = cons(vec![sym("sub-i"), 12, 12, 1], __th_56);
    let __th_58 = cons(vec![sym("cbnz"), 12, ".Lr5a_r16lp"], __th_57);
    cons(vec![sym("b"), ".Lr5a_je_nrgb"], __th_58)
}

/// Emit inline NEON 8x8 RGB24 -> 192B L1 stack [sp+640..831] (Y[64]|Cb[64]|Cr[64]) for flt 15 mode=13 (exact 24B/row ld3!).
// local
fn xa_r5a_jenc_rgb8(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("lbl"), ".Lr5a_je_rgb8"], __th_1);
    let __th_3 = xa_r5a_hoist_rgb_ycc(__th_2);
    let __th_4 = cons(vec![sym("add-r-lsl"), 6, 26, 26, 1], __th_3);
    let __th_5 = cons(vec![sym("add-r-lsl"), 6, 20, 6, 3], __th_4);
    let __th_6 = cons(vec![sym("ldr-x"), 8, 31, 1032], __th_5);
    let __th_7 = cons(vec![sym("add-i"), 9, 31, 640], __th_6);
    let __th_8 = cons(vec![sym("add-i"), 10, 31, 704], __th_7);
    let __th_9 = cons(vec![sym("add-i"), 11, 31, 768], __th_8);
    let __th_10 = cons(vec![sym("movz"), 12, 8, 0], __th_9);
    let __th_11 = cons(vec![sym("lbl"), ".Lr5a_r8lp"], __th_10);
    let __th_12 = cons(vec![sym("raw-u32"), 205537472], __th_11);
    let __th_13 = cons(xa_r4a_r2(789095424, 3, 0), __th_12);
    let __th_14 = cons(xa_r4a_r2(789095424, 4, 1), __th_13);
    let __th_15 = cons(xa_r4a_r2(789095424, 5, 2), __th_14);
    let __th_16 = xa_r5a_ycc4_half(None, __th_15);
    let __th_17 = xa_r5a_ycc4_half(true, __th_16);
    let __th_18 = cons(xa_r4a_r2(773924864, 6, 28), __th_17);
    let __th_19 = cons(vec![sym("str-d"), 6, 9, 0], __th_18);
    let __th_20 = cons(xa_r4a_r2(773924864, 7, 29), __th_19);
    let __th_21 = cons(vec![sym("str-d"), 7, 10, 0], __th_20);
    let __th_22 = cons(xa_r4a_r2(773924864, 3, 30), __th_21);
    let __th_23 = cons(vec![sym("str-d"), 3, 11, 0], __th_22);
    let __th_24 = cons(vec![sym("add-r"), 6, 6, 8], __th_23);
    let __th_25 = cons(vec![sym("add-i"), 9, 9, 8], __th_24);
    let __th_26 = cons(vec![sym("add-i"), 10, 10, 8], __th_25);
    let __th_27 = cons(vec![sym("add-i"), 11, 11, 8], __th_26);
    let __th_28 = cons(vec![sym("sub-i"), 12, 12, 1], __th_27);
    let __th_29 = cons(vec![sym("cbnz"), 12, ".Lr5a_r8lp"], __th_28);
    cons(vec![sym("b"), ".Lr5a_je_nrgb"], __th_29)
}

/// Emit 4-wide NEON quantization + early-exit zigzag scatter for 64 FDCT s32 coeffs at [sp+0..255] -> [sp+512..639] + x27.
// local
fn xa_r5a_jenc_quant_neon(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("ldr-x"), 0, 31, 1064], __th_1);
    let __th_3 = cons(vec![sym("mov-rr"), 10, 21], __th_2);
    let __th_4 = cons(vec![sym("cbz"), 0, ".Lr5a_jeq_y"], __th_3);
    let __th_5 = cons(vec![sym("add-i"), 10, 10, 384], __th_4);
    let __th_6 = cons(vec![sym("lbl"), ".Lr5a_jeq_y"], __th_5);
    let __th_7 = cons(vec![sym("add-i"), 8, 21, 1600], __th_6);
    let __th_8 = cons(vec![sym("add-i"), 9, 31, 512], __th_7);
    let __th_9 = cons(vec![sym("add-i"), 7, 31, 0], __th_8);
    let __th_10 = cons(vec![sym("movz"), 15, 1, 0], __th_9);
    let __th_11 = cons(vec![sym("movz"), 27, 0, 0], __th_10);
    let __th_12 = cons(vec![sym("movz"), 6, 0, 0], __th_11);
    let __th_13 = cons(vec![sym("lbl"), ".Lr5a_jeq_lp"], __th_12);
    let __th_14 = cons(vec![sym("ldr-q"), 0, 7, 0], __th_13);
    let __th_15 = cons(vec![sym("add-r-lsl"), 11, 10, 6, 1], __th_14);
    let __th_16 = cons(vec![sym("ldr-d"), 2, 11, 0], __th_15);
    let __th_17 = cons(vec![sym("ldr-d"), 3, 11, 128], __th_16);
    let __th_18 = cons(vec![sym("ldr-d"), 4, 11, 256], __th_17);
    let __th_19 = cons(xa_r4a_r2(789619712, 2, 2), __th_18);
    let __th_20 = cons(xa_r4a_r2(789619712, 3, 3), __th_19);
    let __th_21 = cons(xa_r4a_r2(789619712, 4, 4), __th_20);
    let __th_22 = cons(vec![sym("v-sshr"), sym("s4"), 5, 0, 31], __th_21);
    let __th_23 = cons(vec![sym("v-eor"), sym("b16"), 1, 0, 5], __th_22);
    let __th_24 = cons(vec![sym("v-sub"), sym("s4"), 1, 1, 5], __th_23);
    let __th_25 = cons(vec![sym("v-add"), sym("s4"), 1, 1, 2], __th_24);
    let __th_26 = cons(vec![sym("v-ushr"), sym("s4"), 1, 1, 1], __th_25);
    let __th_27 = cons(vec![sym("v-mul"), sym("s4"), 1, 1, 3], __th_26);
    let __th_28 = cons(vec![sym("v-ushr"), sym("s4"), 1, 1, 16], __th_27);
    let __th_29 = cons(vec![sym("v-mul"), sym("s4"), 1, 1, 4], __th_28);
    let __th_30 = cons(vec![sym("v-ushr"), sym("s4"), 1, 1, 16], __th_29);
    let __th_31 = cons(vec![sym("v-eor"), sym("b16"), 1, 1, 5], __th_30);
    let __th_32 = cons(vec![sym("v-sub"), sym("s4"), 1, 1, 5], __th_31);
    let __th_33 = cons(xa_r4a_r2(241248256, 1, 1), __th_32);
    let __th_34 = cons(vec![sym("fmov-xd"), 0, 1], __th_33);
    let __th_35 = cons(vec![sym("cbz"), 0, ".Lr5a_jeq_nx"], __th_34);
    let __th_36 = cons(vec![sym("mov-rr"), 11, 6], __th_35);
    let __th_37 = cons(vec![sym("lbl"), ".Lr5a_jeq_sc"], __th_36);
    let __th_38 = cons(vec![sym("ubfm"), 1, 0, 0, 15], __th_37);
    let __th_39 = cons(vec![sym("cbz"), 1, ".Lr5a_jeq_sn"], __th_38);
    let __th_40 = cons(vec![sym("ldr-rb"), 12, 8, 11, 0], __th_39);
    let __th_41 = cons(vec![sym("str-rh"), 1, 9, 12, 1], __th_40);
    let __th_42 = cons(vec![sym("lslv"), 14, 15, 12], __th_41);
    let __th_43 = cons(vec![sym("orr-r"), 27, 27, 14], __th_42);
    let __th_44 = cons(vec![sym("lbl"), ".Lr5a_jeq_sn"], __th_43);
    let __th_45 = cons(vec![sym("ubfm"), 0, 0, 16, 63], __th_44);
    let __th_46 = cons(vec![sym("add-i"), 11, 11, 1], __th_45);
    let __th_47 = cons(vec![sym("cbnz"), 0, ".Lr5a_jeq_sc"], __th_46);
    let __th_48 = cons(vec![sym("lbl"), ".Lr5a_jeq_nx"], __th_47);
    let __th_49 = cons(vec![sym("add-i"), 7, 7, 16], __th_48);
    let __th_50 = cons(vec![sym("add-i"), 6, 6, 4], __th_49);
    let __th_51 = cons(vec![sym("cmp-i"), 6, 64], __th_50);
    cons(vec![sym("bcond"), "lo", ".Lr5a_jeq_lp"], __th_51)
}

/// Emit AArch64 Pass-1 Opt-Huffman u32 tokens + histogram increments (modes 4/5/15) with branchless sign-magnitude.
// local
fn xa_r5a_jenc_tok(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("lbl"), ".Lr5a_je_tok"], __th_1);
    let __th_3 = cons(vec![sym("add-i"), 12, 19, 64], __th_2);
    let __th_4 = cons(vec![sym("movz"), 0, 0, 0], __th_3);
    let __th_5 = cons(vec![sym("ubfm"), 11, 27, 0, 0], __th_4);
    let __th_6 = cons(vec![sym("cbz"), 11, ".Lr5a_jt_dcz"], __th_5);
    let __th_7 = cons(vec![sym("ldr-h"), 0, 31, 512], __th_6);
    let __th_8 = cons(vec![sym("sbfm"), 0, 0, 0, 15], __th_7);
    let __th_9 = cons(vec![sym("lbl"), ".Lr5a_jt_dcz"], __th_8);
    let __th_10 = cons(vec![sym("ldr-x"), 7, 31, 1064], __th_9);
    let __th_11 = cons(vec![sym("add-i"), 11, 31, 1072], __th_10);
    let __th_12 = cons(vec![sym("add-r-lsl"), 11, 11, 7, 3], __th_11);
    let __th_13 = cons(vec![sym("ldr-x"), 2, 11, 0], __th_12);
    let __th_14 = cons(vec![sym("str-x"), 0, 11, 0], __th_13);
    let __th_15 = cons(vec![sym("sub-r"), 0, 0, 2], __th_14);
    let __th_16 = cons(vec![sym("add-i"), 6, 0, 2047], __th_15);
    let __th_17 = cons(vec![sym("cmp-i"), 6, 4094], __th_16);
    let __th_18 = cons(vec![sym("bcond"), "hi", ".Lr5a_je_err"], __th_17);
    let __th_19 = cons(vec![sym("movz"), 1, 0, 0], __th_18);
    let __th_20 = cons(vec![sym("movz"), 2, 0, 0], __th_19);
    let __th_21 = cons(vec![sym("cbz"), 0, ".Lr5a_jt_dem"], __th_20);
    let __th_22 = cons(vec![sym("sbfm"), 6, 0, 63, 63], __th_21);
    let __th_23 = cons(vec![sym("eor-r"), 2, 0, 6], __th_22);
    let __th_24 = cons(vec![sym("sub-r"), 2, 2, 6], __th_23);
    let __th_25 = cons(vec![sym("clz"), 3, 2], __th_24);
    let __th_26 = cons(vec![sym("movz"), 11, 64, 0], __th_25);
    let __th_27 = cons(vec![sym("sub-r"), 1, 11, 3], __th_26);
    let __th_28 = cons(vec![sym("add-r"), 2, 0, 6], __th_27);
    let __th_29 = cons(vec![sym("lslv"), 2, 2, 3], __th_28);
    let __th_30 = cons(vec![sym("lsrv"), 2, 2, 3], __th_29);
    let __th_31 = cons(vec![sym("lbl"), ".Lr5a_jt_dem"], __th_30);
    let __th_32 = cons(vec![sym("movz"), 11, 0, 0], __th_31);
    let __th_33 = cons(vec![sym("cbz"), 7, ".Lr5a_jt_db0"], __th_32);
    let __th_34 = cons(vec![sym("movz"), 11, 256, 0], __th_33);
    let __th_35 = cons(vec![sym("lbl"), ".Lr5a_jt_db0"], __th_34);
    let __th_36 = cons(vec![sym("add-r"), 11, 11, 1], __th_35);
    let __th_37 = cons(vec![sym("ldr-rw"), 0, 12, 11, 1], __th_36);
    let __th_38 = cons(vec![sym("add-i"), 0, 0, 1], __th_37);
    let __th_39 = cons(vec![sym("str-rw"), 0, 12, 11, 1], __th_38);
    let __th_40 = cons(vec![sym("orr-r-lsl"), 2, 2, 1, 12], __th_39);
    let __th_41 = cons(vec![sym("orr-r-lsl"), 2, 2, 11, 16], __th_40);
    let __th_42 = cons(vec![sym("str-w"), 2, 22, 0], __th_41);
    let __th_43 = cons(vec![sym("add-i"), 22, 22, 4], __th_42);
    let __th_44 = cons(vec![sym("movz"), 10, 512, 0], __th_43);
    let __th_45 = cons(vec![sym("cbz"), 7, ".Lr5a_jt_ab0"], __th_44);
    let __th_46 = cons(vec![sym("movz"), 10, 768, 0], __th_45);
    let __th_47 = cons(vec![sym("lbl"), ".Lr5a_jt_ab0"], __th_46);
    let __th_48 = cons(vec![sym("ubfm"), 27, 27, 1, 63], __th_47);
    let __th_49 = cons(vec![sym("movz"), 13, 0, 0], __th_48);
    let __th_50 = cons(vec![sym("cbz"), 27, ".Lr5a_jt_aend"], __th_49);
    let __th_51 = cons(vec![sym("lbl"), ".Lr5a_jt_alp"], __th_50);
    let __th_52 = cons(vec![sym("rbit"), 8, 27], __th_51);
    let __th_53 = cons(vec![sym("clz"), 8, 8], __th_52);
    let __th_54 = cons(vec![sym("sub-i"), 11, 27, 1], __th_53);
    let __th_55 = cons(vec![sym("and-r"), 27, 27, 11], __th_54);
    let __th_56 = cons(vec![sym("sub-r"), 9, 8, 13], __th_55);
    let __th_57 = cons(vec![sym("add-i"), 13, 8, 1], __th_56);
    let __th_58 = cons(vec![sym("add-i"), 11, 31, 514], __th_57);
    let __th_59 = cons(vec![sym("add-r-lsl"), 11, 11, 8, 1], __th_58);
    let __th_60 = cons(vec![sym("ldr-h"), 14, 11, 0], __th_59);
    let __th_61 = cons(vec![sym("sbfm"), 14, 14, 0, 15], __th_60);
    let __th_62 = cons(vec![sym("add-i"), 6, 14, 1023], __th_61);
    let __th_63 = cons(vec![sym("cmp-i"), 6, 2046], __th_62);
    let __th_64 = cons(vec![sym("bcond"), "hi", ".Lr5a_je_err"], __th_63);
    let __th_65 = cons(vec![sym("lbl"), ".Lr5a_jt_zrl"], __th_64);
    let __th_66 = cons(vec![sym("cmp-i"), 9, 16], __th_65);
    let __th_67 = cons(vec![sym("bcond"), "lo", ".Lr5a_jt_asym"], __th_66);
    let __th_68 = cons(vec![sym("sub-i"), 9, 9, 16], __th_67);
    let __th_69 = cons(vec![sym("add-i"), 11, 10, 240], __th_68);
    let __th_70 = cons(vec![sym("ldr-rw"), 0, 12, 11, 1], __th_69);
    let __th_71 = cons(vec![sym("add-i"), 0, 0, 1], __th_70);
    let __th_72 = cons(vec![sym("str-rw"), 0, 12, 11, 1], __th_71);
    let __th_73 = cons(vec![sym("orr-r-lsl"), 2, 31, 11, 16], __th_72);
    let __th_74 = cons(vec![sym("str-w"), 2, 22, 0], __th_73);
    let __th_75 = cons(vec![sym("add-i"), 22, 22, 4], __th_74);
    let __th_76 = cons(vec![sym("b"), ".Lr5a_jt_zrl"], __th_75);
    let __th_77 = cons(vec![sym("lbl"), ".Lr5a_jt_asym"], __th_76);
    let __th_78 = cons(vec![sym("sbfm"), 6, 14, 63, 63], __th_77);
    let __th_79 = cons(vec![sym("eor-r"), 2, 14, 6], __th_78);
    let __th_80 = cons(vec![sym("sub-r"), 2, 2, 6], __th_79);
    let __th_81 = cons(vec![sym("clz"), 3, 2], __th_80);
    let __th_82 = cons(vec![sym("movz"), 11, 64, 0], __th_81);
    let __th_83 = cons(vec![sym("sub-r"), 1, 11, 3], __th_82);
    let __th_84 = cons(vec![sym("add-r"), 2, 14, 6], __th_83);
    let __th_85 = cons(vec![sym("lslv"), 2, 2, 3], __th_84);
    let __th_86 = cons(vec![sym("lsrv"), 2, 2, 3], __th_85);
    let __th_87 = cons(vec![sym("orr-r-lsl"), 11, 1, 9, 4], __th_86);
    let __th_88 = cons(vec![sym("add-r"), 11, 11, 10], __th_87);
    let __th_89 = cons(vec![sym("ldr-rw"), 0, 12, 11, 1], __th_88);
    let __th_90 = cons(vec![sym("add-i"), 0, 0, 1], __th_89);
    let __th_91 = cons(vec![sym("str-rw"), 0, 12, 11, 1], __th_90);
    let __th_92 = cons(vec![sym("orr-r-lsl"), 2, 2, 1, 12], __th_91);
    let __th_93 = cons(vec![sym("orr-r-lsl"), 2, 2, 11, 16], __th_92);
    let __th_94 = cons(vec![sym("str-w"), 2, 22, 0], __th_93);
    let __th_95 = cons(vec![sym("add-i"), 22, 22, 4], __th_94);
    let __th_96 = cons(vec![sym("cbnz"), 27, ".Lr5a_jt_alp"], __th_95);
    let __th_97 = cons(vec![sym("lbl"), ".Lr5a_jt_aend"], __th_96);
    let __th_98 = cons(vec![sym("cmp-i"), 13, 63], __th_97);
    let __th_99 = cons(vec![sym("bcond"), "ge", ".Lr5a_je_bdn"], __th_98);
    let __th_100 = cons(vec![sym("ldr-rw"), 0, 12, 10, 1], __th_99);
    let __th_101 = cons(vec![sym("add-i"), 0, 0, 1], __th_100);
    let __th_102 = cons(vec![sym("str-rw"), 0, 12, 10, 1], __th_101);
    let __th_103 = cons(vec![sym("orr-r-lsl"), 2, 31, 10, 16], __th_102);
    let __th_104 = cons(vec![sym("str-w"), 2, 22, 0], __th_103);
    cons(vec![sym("add-i"), 22, 22, 4], __th_104)
}

/// Emit AArch64 NEON `flt 15 mode=0/1/4/5/11/12/13/15` fused JPEG fast & opt encoder (Gray8, Y420, RGB24->Y420, Y444).
// local
fn xa_r5a_jenc_row_onto(acc: Val) -> Val {
    let a0 = {
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("lbl"), ".Lr5a_jenc_row"], __th_1);
        let __th_3 = cons(vec![sym("sub-i"), 31, 31, 1216], __th_2);
        let __th_4 = cons(vec![sym("str-x"), 19, 31, 1120], __th_3);
        let __th_5 = cons(vec![sym("str-x"), 20, 31, 1128], __th_4);
        let __th_6 = cons(vec![sym("str-x"), 21, 31, 1136], __th_5);
        let __th_7 = cons(vec![sym("str-x"), 22, 31, 1144], __th_6);
        let __th_8 = cons(vec![sym("str-x"), 23, 31, 1152], __th_7);
        let __th_9 = cons(vec![sym("str-x"), 24, 31, 1160], __th_8);
        let __th_10 = cons(vec![sym("str-x"), 25, 31, 1168], __th_9);
        let __th_11 = cons(vec![sym("str-x"), 26, 31, 1176], __th_10);
        let __th_12 = cons(vec![sym("str-x"), 27, 31, 1184], __th_11);
        let __th_13 = cons(vec![sym("mov-rr"), 19, 1], __th_12);
        let __th_14 = cons(vec![sym("mov-rr"), 20, 2], __th_13);
        let __th_15 = cons(vec![sym("mov-rr"), 21, 3], __th_14);
        let __th_16 = cons(vec![sym("str-x"), 5, 31, 1024], __th_15);
        let __th_17 = cons(vec![sym("ubfm"), 0, 15, 4, 27], __th_16);
        let __th_18 = cons(vec![sym("str-x"), 0, 31, 1032], __th_17);
        let __th_19 = cons(vec![sym("str-x"), 4, 31, 1040], __th_18);
        let __th_20 = cons(vec![sym("ldr-w"), 22, 19, 0], __th_19);
        let __th_21 = cons(vec![sym("add-r"), 22, 19, 22], __th_20);
        let __th_22 = cons(vec![sym("ldr-w"), 23, 19, 4], __th_21);
        let __th_23 = cons(vec![sym("add-r"), 23, 19, 23], __th_22);
        let __th_24 = cons(vec![sym("movz"), 0, 0, 0], __th_23);
        let __th_25 = cons(vec![sym("cmp-i"), 5, 4], __th_24);
        let __th_26 = cons(vec![sym("bcond"), "eq", ".Lr5a_je_io"], __th_25);
        let __th_27 = cons(vec![sym("cmp-i"), 5, 5], __th_26);
        let __th_28 = cons(vec![sym("bcond"), "eq", ".Lr5a_je_io"], __th_27);
        let __th_29 = cons(vec![sym("cmp-i"), 5, 15], __th_28);
        let __th_30 = cons(vec![sym("bcond"), "ne", ".Lr5a_je_nf"], __th_29);
        let __th_31 = cons(vec![sym("lbl"), ".Lr5a_je_io"], __th_30);
        let __th_32 = cons(vec![sym("movz"), 0, 1, 0], __th_31);
        let __th_33 = cons(vec![sym("sub-i"), 23, 23, 1600], __th_32);
        let __th_34 = cons(vec![sym("b"), ".Lr5a_je_rs"], __th_33);
        let __th_35 = cons(vec![sym("lbl"), ".Lr5a_je_nf"], __th_34);
        let __th_36 = cons(vec![sym("sub-i"), 23, 23, 3072], __th_35);
        let __th_37 = cons(vec![sym("lbl"), ".Lr5a_je_rs"], __th_36);
        let __th_38 = cons(vec![sym("str-x"), 0, 31, 1048], __th_37);
        let __th_39 = cons(vec![sym("ldur-x"), 24, 19, 12], __th_38);
        let __th_40 = cons(vec![sym("ldr-w"), 25, 19, 20], __th_39);
        let __th_41 = cons(vec![sym("ldr-w"), 0, 19, 28], __th_40);
        let __th_42 = cons(vec![sym("sub-i"), 0, 0, 2048], __th_41);
        let __th_43 = cons(vec![sym("str-x"), 0, 31, 1072], __th_42);
        let __th_44 = cons(vec![sym("ldr-w"), 0, 19, 32], __th_43);
        let __th_45 = cons(vec![sym("sub-i"), 0, 0, 2048], __th_44);
        let __th_46 = cons(vec![sym("str-x"), 0, 31, 1080], __th_45);
        let __th_47 = cons(vec![sym("ldr-w"), 0, 19, 36], __th_46);
        let __th_48 = cons(vec![sym("sub-i"), 0, 0, 2048], __th_47);
        let __th_49 = cons(vec![sym("str-x"), 0, 31, 1088], __th_48);
        let __th_50 = cons(vec![sym("movz"), 26, 0, 0], __th_49);
        let __th_51 = cons(vec![sym("lbl"), ".Lr5a_jem_lp"], __th_50);
        let __th_52 = cons(vec![sym("ldr-x"), 0, 31, 1040], __th_51);
        let __th_53 = cons(vec![sym("cmp-r"), 26, 0], __th_52);
        let __th_54 = cons(vec![sym("bcond"), "hs", ".Lr5a_je_dn"], __th_53);
        let __th_55 = cons(vec![sym("cmp-r"), 22, 23], __th_54);
        let __th_56 = cons(vec![sym("bcond"), "hi", ".Lr5a_je_dn"], __th_55);
        let __th_57 = cons(vec![sym("ldr-x"), 0, 31, 1024], __th_56);
        let __th_58 = cons(vec![sym("cmp-i"), 0, 13], __th_57);
        let __th_59 = cons(vec![sym("bcond"), "eq", ".Lr5a_je_rgb8"], __th_58);
        let __th_60 = cons(vec![sym("cmp-i"), 0, 11], __th_59);
        let __th_61 = cons(vec![sym("bcond"), "eq", ".Lr5a_je_r16g"], __th_60);
        let __th_62 = cons(vec![sym("cmp-i"), 0, 15], __th_61);
        let __th_63 = cons(vec![sym("bcond"), "ne", ".Lr5a_je_nrgb"], __th_62);
        cons(vec![sym("lbl"), ".Lr5a_je_r16g"], __th_63)
    };
    let a1 = {
        let __th_1 = xa_r5a_jenc_rgb8(xa_r5a_jenc_rgb16(a0));
        let __th_2 = cons(vec![sym("lbl"), ".Lr5a_je_nrgb"], __th_1);
        let __th_3 = cons(vec![sym("movz"), 0, 0, 0], __th_2);
        let __th_4 = cons(vec![sym("str-x"), 0, 31, 1056], __th_3);
        let __th_5 = cons(vec![sym("lbl"), ".Lr5a_jeb_lp"], __th_4);
        let __th_6 = cons(vec![sym("ldr-x"), 5, 31, 1024], __th_5);
        let __th_7 = cons(vec![sym("ldr-x"), 7, 31, 1056], __th_6);
        let __th_8 = cons(vec![sym("cbz"), 5, ".Lr5a_jeb_g"], __th_7);
        let __th_9 = cons(vec![sym("cmp-i"), 5, 4], __th_8);
        let __th_10 = cons(vec![sym("bcond"), "ne", ".Lr5a_jeb_y4"], __th_9);
        let __th_11 = cons(vec![sym("lbl"), ".Lr5a_jeb_g"], __th_10);
        let __th_12 = cons(vec![sym("add-r-lsl"), 6, 20, 26, 3], __th_11);
        let __th_13 = cons(vec![sym("ldr-x"), 8, 31, 1032], __th_12);
        let __th_14 = cons(vec![sym("movz"), 0, 0, 0], __th_13);
        let __th_15 = cons(vec![sym("str-x"), 0, 31, 1064], __th_14);
        let __th_16 = cons(vec![sym("b"), ".Lr5a_jeb_ld"], __th_15);
        let __th_17 = cons(vec![sym("lbl"), ".Lr5a_jeb_y4"], __th_16);
        let __th_18 = cons(vec![sym("cmp-i"), 5, 12], __th_17);
        let __th_19 = cons(vec![sym("bcond"), "eq", ".Lr5a_jeb_s2"], __th_18);
        let __th_20 = cons(vec![sym("cmp-i"), 5, 13], __th_19);
        let __th_21 = cons(vec![sym("bcond"), "eq", ".Lr5a_jeb_r8"], __th_20);
        let __th_22 = cons(vec![sym("cmp-i"), 5, 11], __th_21);
        let __th_23 = cons(vec![sym("bcond"), "eq", ".Lr5a_jeb_r16"], __th_22);
        let __th_24 = cons(vec![sym("cmp-i"), 5, 15], __th_23);
        let __th_25 = cons(vec![sym("bcond"), "eq", ".Lr5a_jeb_r16"], __th_24);
        let __th_26 = cons(vec![sym("ldr-x"), 8, 31, 1032], __th_25);
        let __th_27 = cons(vec![sym("cmp-i"), 7, 4], __th_26);
        let __th_28 = cons(vec![sym("bcond"), "hs", ".Lr5a_jeb_s1c"], __th_27);
        let __th_29 = cons(vec![sym("add-r-lsl"), 6, 20, 26, 4], __th_28);
        let __th_30 = cons(vec![sym("ubfm"), 0, 7, 0, 0], __th_29);
        let __th_31 = cons(vec![sym("add-r-lsl"), 6, 6, 0, 3], __th_30);
        let __th_32 = cons(vec![sym("cmp-i"), 7, 2], __th_31);
        let __th_33 = cons(vec![sym("bcond"), "lo", ".Lr5a_jeb_s1y"], __th_32);
        let __th_34 = cons(vec![sym("add-r-lsl"), 6, 6, 8, 3], __th_33);
        let __th_35 = cons(vec![sym("lbl"), ".Lr5a_jeb_s1y"], __th_34);
        let __th_36 = cons(vec![sym("movz"), 0, 0, 0], __th_35);
        let __th_37 = cons(vec![sym("str-x"), 0, 31, 1064], __th_36);
        let __th_38 = cons(vec![sym("b"), ".Lr5a_jeb_ld"], __th_37);
        let __th_39 = cons(vec![sym("lbl"), ".Lr5a_jeb_s1c"], __th_38);
        let __th_40 = cons(vec![sym("add-r-lsl"), 6, 20, 26, 3], __th_39);
        let __th_41 = cons(vec![sym("add-r-lsl"), 6, 6, 8, 4], __th_40);
        let __th_42 = cons(vec![sym("cmp-i"), 7, 4], __th_41);
        let __th_43 = cons(vec![sym("bcond"), "eq", ".Lr5a_jeb_s1cb"], __th_42);
        let __th_44 = cons(vec![sym("add-r-lsl"), 6, 6, 8, 2], __th_43);
        let __th_45 = cons(vec![sym("lbl"), ".Lr5a_jeb_s1cb"], __th_44);
        let __th_46 = cons(vec![sym("ubfm"), 8, 8, 1, 63], __th_45);
        let __th_47 = cons(vec![sym("sub-i"), 0, 7, 3], __th_46);
        let __th_48 = cons(vec![sym("str-x"), 0, 31, 1064], __th_47);
        let __th_49 = cons(vec![sym("b"), ".Lr5a_jeb_ld"], __th_48);
        let __th_50 = cons(vec![sym("lbl"), ".Lr5a_jeb_s2"], __th_49);
        let __th_51 = cons(vec![sym("ldr-x"), 8, 31, 1032], __th_50);
        let __th_52 = cons(vec![sym("add-r-lsl"), 6, 20, 26, 3], __th_51);
        let __th_53 = cons(vec![sym("cbz"), 7, ".Lr5a_jeb_s2g"], __th_52);
        let __th_54 = cons(vec![sym("add-r-lsl"), 6, 6, 8, 3], __th_53);
        let __th_55 = cons(vec![sym("cmp-i"), 7, 1], __th_54);
        let __th_56 = cons(vec![sym("bcond"), "eq", ".Lr5a_jeb_s2g"], __th_55);
        let __th_57 = cons(vec![sym("add-r-lsl"), 6, 6, 8, 3], __th_56);
        let __th_58 = cons(vec![sym("lbl"), ".Lr5a_jeb_s2g"], __th_57);
        let __th_59 = cons(vec![sym("str-x"), 7, 31, 1064], __th_58);
        let __th_60 = cons(vec![sym("b"), ".Lr5a_jeb_ld"], __th_59);
        let __th_61 = cons(vec![sym("lbl"), ".Lr5a_jeb_r8"], __th_60);
        let __th_62 = cons(vec![sym("add-i"), 6, 31, 640], __th_61);
        let __th_63 = cons(vec![sym("add-r-lsl"), 6, 6, 7, 6], __th_62);
        let __th_64 = cons(vec![sym("movz"), 8, 8, 0], __th_63);
        let __th_65 = cons(vec![sym("str-x"), 7, 31, 1064], __th_64);
        let __th_66 = cons(vec![sym("b"), ".Lr5a_jeb_ld"], __th_65);
        let __th_67 = cons(vec![sym("lbl"), ".Lr5a_jeb_r16"], __th_66);
        let __th_68 = cons(vec![sym("cmp-i"), 7, 4], __th_67);
        let __th_69 = cons(vec![sym("bcond"), "hs", ".Lr5a_jeb_r16c"], __th_68);
        let __th_70 = cons(vec![sym("add-i"), 6, 31, 640], __th_69);
        let __th_71 = cons(vec![sym("ubfm"), 0, 7, 0, 0], __th_70);
        let __th_72 = cons(vec![sym("add-r-lsl"), 6, 6, 0, 3], __th_71);
        let __th_73 = cons(vec![sym("cmp-i"), 7, 2], __th_72);
        let __th_74 = cons(vec![sym("bcond"), "lo", ".Lr5a_jeb_r16y"], __th_73);
        let __th_75 = cons(vec![sym("add-i"), 6, 6, 128], __th_74);
        let __th_76 = cons(vec![sym("lbl"), ".Lr5a_jeb_r16y"], __th_75);
        let __th_77 = cons(vec![sym("movz"), 8, 16, 0], __th_76);
        let __th_78 = cons(vec![sym("movz"), 0, 0, 0], __th_77);
        let __th_79 = cons(vec![sym("str-x"), 0, 31, 1064], __th_78);
        let __th_80 = cons(vec![sym("b"), ".Lr5a_jeb_ld"], __th_79);
        let __th_81 = cons(vec![sym("lbl"), ".Lr5a_jeb_r16c"], __th_80);
        let __th_82 = cons(vec![sym("add-i"), 6, 31, 896], __th_81);
        let __th_83 = cons(vec![sym("cmp-i"), 7, 4], __th_82);
        let __th_84 = cons(vec![sym("bcond"), "eq", ".Lr5a_jeb_r16cb"], __th_83);
        let __th_85 = cons(vec![sym("add-i"), 6, 6, 64], __th_84);
        let __th_86 = cons(vec![sym("lbl"), ".Lr5a_jeb_r16cb"], __th_85);
        let __th_87 = cons(vec![sym("movz"), 8, 8, 0], __th_86);
        let __th_88 = cons(vec![sym("sub-i"), 0, 7, 3], __th_87);
        let __th_89 = cons(vec![sym("str-x"), 0, 31, 1064], __th_88);
        let __th_90 = cons(vec![sym("lbl"), ".Lr5a_jeb_ld"], __th_89);
        xa_r5a_jenc_ld8x8_neon(__th_90)
    };
    let a2 = xa_r5a_fdct_pass_onto(a1, ".Lr5a_jfp1", 256, 0, None);
    let a3 = xa_r5a_trn_quad(xa_r5a_trn_quad(xa_r5a_trn_quad(xa_r5a_trn_quad(a2, 0, 256), 16, 384), 128, 272), 144, 400);
    let a4 = xa_r5a_fdct_pass_onto(a3, ".Lr5a_jfp2", 256, 0, true);
    let __th_1 = {
        let __th_1 = xa_r5a_jenc_quant_neon(a4);
        let __th_2 = cons(vec![sym("ldr-x"), 0, 31, 1048], __th_1);
        cons(vec![sym("cbnz"), 0, ".Lr5a_je_tok"], __th_2)
    };
    let __th_2 = xa_r5a_jenc_huff(__th_1);
    let __th_3 = cons(vec![sym("b"), ".Lr5a_je_bdn"], __th_2);
    let __th_4 = xa_r5a_jenc_tok(__th_3);
    xa_r5a_jenc_row_epilogue(__th_4)
}

/// Emit AArch64 NEON 16-pixel NV12/NV21 chroma load (`ld2 {v4.8b,v5.8b}, [x3], #16`) + 2x replicate -> v4..v7 (u16), Y -> v0..v1.
// local
fn xa_r5a_nv12_ld(pfx: Val, acc: Val) -> Val {
    let lsw = concat(pfx, "_sw");
    let ldn = concat(pfx, "_dn");
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("raw-u32"), 215973988], __th_1);
    let __th_3 = cons(vec![sym("tbnz"), 7, 1, lsw], __th_2);
    let __th_4 = cons(vec![sym("raw-u32"), 1308899460], __th_3);
    let __th_5 = cons(vec![sym("raw-u32"), 1308965030], __th_4);
    let __th_6 = cons(vec![sym("b"), ldn], __th_5);
    let __th_7 = cons(vec![sym("lbl"), lsw], __th_6);
    let __th_8 = cons(vec![sym("raw-u32"), 1308899462], __th_7);
    let __th_9 = cons(vec![sym("raw-u32"), 1308965028], __th_8);
    let __th_10 = cons(vec![sym("lbl"), ldn], __th_9);
    let __th_11 = cons(xa_r4a_r2(1862837248, 5, 4), __th_10);
    let __th_12 = cons(xa_r4a_r2(789095424, 4, 4), __th_11);
    let __th_13 = cons(xa_r4a_r2(1862837248, 7, 6), __th_12);
    let __th_14 = cons(xa_r4a_r2(789095424, 6, 6), __th_13);
    let __th_15 = cons(xa_r4a_r2(1019282432, 0, 2), __th_14);
    let __th_16 = cons(xa_r4a_r2(1862837248, 1, 0), __th_15);
    cons(xa_r4a_r2(789095424, 0, 0), __th_16)
}

/// Emit AArch64 NEON `flt 10 bpp=13` 16-pixel semi-planar NV12/NV21 -> RGBA32 (`ld2` + `st4.16b`, 64B/iter).
/// Entry: x1=dp, x2=yp, x3=uvp, x4=w, x15=subm (0=NV12 studio, 1=NV12 full, 2=NV21 studio, 3=NV21 full).
// local
fn xa_r5a_nv12_onto(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("lbl"), ".Lr5a_nv12"], __th_1);
    let __th_3 = cons(vec![sym("ubfm"), 6, 4, 4, 63], __th_2);
    let __th_4 = cons(vec![sym("ubfm"), 6, 6, 60, 59], __th_3);
    let __th_5 = cons(vec![sym("cbz"), 6, ".Lr5a_col_z"], __th_4);
    let __th_6 = cons(vec![sym("ubfm"), 7, 15, 0, 3], __th_5);
    let __th_7 = cons(vec![sym("mov-rr"), 12, 6], __th_6);
    let __th_8 = cons(vec![sym("raw-u32"), 1325918195], __th_7);
    let __th_9 = cons(vec![sym("tbnz"), 7, 0, ".Lr5a_nvf"], __th_8);
    let __th_10 = xa_r5a_dup_s4_full(20, 19077, __th_9);
    let __th_11 = xa_r5a_dup_s4_full(21, 26149, __th_10);
    let __th_12 = xa_r5a_dup_s4_full(22, 6419, __th_11);
    let __th_13 = xa_r5a_dup_s4_full(23, 13320, __th_12);
    let __th_14 = xa_r5a_dup_s4_full(24, 33050, __th_13);
    let __th_15 = xa_r5a_dup_s4_full(25, -14234, __th_14);
    let __th_16 = xa_r5a_dup_s4_full(26, 8708, __th_15);
    let __th_17 = cons(vec![sym("lbl"), ".Lr5a_nvs_lp"], __th_16);
    let __th_18 = xa_r5a_nv12_ld(".Lr5a_nvs", __th_17);
    let __th_19 = xa_r5a_dup_s4_full(18, -17685, __th_18);
    let __th_20 = xa_r5a_vp8_yuv8(0, 4, 6, __th_19);
    let __th_21 = cons(vec![sym("v-mov"), 0, 28], __th_20);
    let __th_22 = cons(vec![sym("v-mov"), 4, 29], __th_21);
    let __th_23 = cons(vec![sym("v-mov"), 6, 30], __th_22);
    let __th_24 = xa_r5a_vp8_yuv8(1, 5, 7, __th_23);
    let __th_25 = cons(xa_r4a_r2(773924864, 16, 0), __th_24);
    let __th_26 = cons(xa_r4a_r2(773924864, 17, 4), __th_25);
    let __th_27 = cons(xa_r4a_r2(773924864, 18, 6), __th_26);
    let __th_28 = cons(xa_r4a_r2(1847666688, 16, 28), __th_27);
    let __th_29 = cons(xa_r4a_r2(1847666688, 17, 29), __th_28);
    let __th_30 = cons(xa_r4a_r2(1847666688, 18, 30), __th_29);
    let __th_31 = cons(vec![sym("raw-u32"), 1285488688], __th_30);
    let __th_32 = cons(vec![sym("sub-i"), 12, 12, 16], __th_31);
    let __th_33 = cons(vec![sym("cbnz"), 12, ".Lr5a_nvs_lp"], __th_32);
    let __th_34 = cons(vec![sym("mov-rr"), 0, 6], __th_33);
    let __th_35 = cons(vec![sym("b"), ".Lr5a_col_r"], __th_34);
    let __th_36 = cons(vec![sym("lbl"), ".Lr5a_nvf"], __th_35);
    let __th_37 = xa_r5a_dup_s4_full(20, 91881, __th_36);
    let __th_38 = xa_r5a_dup_s4_full(21, -22554, __th_37);
    let __th_39 = xa_r5a_dup_s4_full(22, -46802, __th_38);
    let __th_40 = xa_r5a_dup_s4_full(23, 116130, __th_39);
    let __th_41 = xa_r5a_dup_s4_full(24, 32768, __th_40);
    let __th_42 = cons(vec![sym("movz"), 14, 128, 0], __th_41);
    let __th_43 = cons(xa_r4a_r2(1308756992, 26, 14), __th_42);
    let __th_44 = cons(vec![sym("lbl"), ".Lr5a_nvf_lp"], __th_43);
    let __th_45 = xa_r5a_nv12_ld(".Lr5a_nvf", __th_44);
    let __th_46 = cons(vec![sym("v-sub"), sym("h8"), 4, 4, 26], __th_45);
    let __th_47 = cons(vec![sym("v-sub"), sym("h8"), 5, 5, 26], __th_46);
    let __th_48 = cons(vec![sym("v-sub"), sym("h8"), 6, 6, 26], __th_47);
    let __th_49 = cons(vec![sym("v-sub"), sym("h8"), 7, 7, 26], __th_48);
    let __th_50 = xa_r5a_jpeg_ycc8(0, 4, 6, __th_49);
    let __th_51 = cons(xa_r4a_r2(773924864, 16, 28), __th_50);
    let __th_52 = cons(xa_r4a_r2(773924864, 17, 29), __th_51);
    let __th_53 = cons(xa_r4a_r2(773924864, 18, 30), __th_52);
    let __th_54 = xa_r5a_jpeg_ycc8(1, 5, 7, __th_53);
    let __th_55 = cons(xa_r4a_r2(1847666688, 16, 28), __th_54);
    let __th_56 = cons(xa_r4a_r2(1847666688, 17, 29), __th_55);
    let __th_57 = cons(xa_r4a_r2(1847666688, 18, 30), __th_56);
    let __th_58 = cons(vec![sym("raw-u32"), 1285488688], __th_57);
    let __th_59 = cons(vec![sym("sub-i"), 12, 12, 16], __th_58);
    let __th_60 = cons(vec![sym("cbnz"), 12, ".Lr5a_nvf_lp"], __th_59);
    let __th_61 = cons(vec![sym("mov-rr"), 0, 6], __th_60);
    cons(vec![sym("b"), ".Lr5a_col_r"], __th_61)
}

/// Top-level AArch64 NEON color leaf (`rt_r5_color_hw`: flt 9/10/11 row & strip color kernels).
// local
fn xa_r5a_color_ir(lbl: Val) -> Val {
    reverse(
        {
            let __th_1 = vec![vec![sym("lbl"), lbl]];
            let __th_2 = cons(vec![sym("ubfm"), 15, 0, 12, 63], __th_1);
            let __th_3 = cons(vec![sym("ubfm"), 5, 0, 4, 7], __th_2);
            let __th_4 = cons(vec![sym("ubfm"), 0, 0, 0, 3], __th_3);
            let __th_5 = xa_r5a_color_row_onto(__th_4);
            let __th_6 = xa_r5a_color_rgb420_onto(__th_5);
            let __th_7 = xa_r5a_color_onto(__th_6);
            let __th_8 = xa_r5a_nv12_onto(__th_7);
            let __th_9 = cons(vec![sym("lbl"), ".Lr5a_col_z"], __th_8);
            let __th_10 = cons(vec![sym("movz"), 0, 0, 0], __th_9);
            let __th_11 = cons(vec![sym("lbl"), ".Lr5a_col_r"], __th_10);
            let __th_12 = cons(vec![sym("str-x"), 31, 28, 224], __th_11);
            cons(vec![sym("ret")], __th_12)
        }
    )
}

/// Emit AArch64 NEON `flt 19 mode=2` (bpp=8 on rt_r5_jdec_hw) 8x8 Progressive Strip IDCT reusing Wave M1A NEON IDCT!
// local
fn xa_r5a_jprog_idct_onto(acc: Val) -> Val {
    let a0 = {
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("lbl"), ".Lr5a_jprog_idct"], __th_1);
        let __th_3 = cons(vec![sym("sub-i"), 31, 31, 640], __th_2);
        let __th_4 = cons(vec![sym("str-x"), 19, 31, 512], __th_3);
        let __th_5 = cons(vec![sym("str-x"), 20, 31, 520], __th_4);
        let __th_6 = cons(vec![sym("str-x"), 21, 31, 528], __th_5);
        let __th_7 = cons(vec![sym("str-x"), 22, 31, 536], __th_6);
        let __th_8 = cons(vec![sym("str-x"), 23, 31, 544], __th_7);
        let __th_9 = cons(vec![sym("str-x"), 24, 31, 552], __th_8);
        let __th_10 = cons(vec![sym("str-x"), 25, 31, 560], __th_9);
        let __th_11 = cons(vec![sym("str-x"), 26, 31, 568], __th_10);
        let __th_12 = cons(vec![sym("str-x"), 27, 31, 576], __th_11);
        let __th_13 = cons(vec![sym("mov-rr"), 19, 1], __th_12);
        let __th_14 = cons(vec![sym("mov-rr"), 20, 2], __th_13);
        let __th_15 = cons(vec![sym("mov-rr"), 21, 3], __th_14);
        let __th_16 = cons(vec![sym("mov-rr"), 22, 15], __th_15);
        let __th_17 = cons(vec![sym("mov-rr"), 23, 4], __th_16);
        let __th_18 = cons(vec![sym("ubfm"), 24, 15, 61, 60], __th_17);
        let __th_19 = cons(vec![sym("movz"), 25, 0, 0], __th_18);
        let __th_20 = cons(vec![sym("lbl"), ".Lr5a_jpi_by"], __th_19);
        let __th_21 = cons(vec![sym("cmp-r"), 25, 23], __th_20);
        let __th_22 = cons(vec![sym("bcond"), "hs", ".Lr5a_jpi_dn"], __th_21);
        let __th_23 = cons(vec![sym("movz"), 26, 0, 0], __th_22);
        let __th_24 = cons(vec![sym("lbl"), ".Lr5a_jpi_bx"], __th_23);
        let __th_25 = cons(vec![sym("cmp-r"), 26, 22], __th_24);
        let __th_26 = cons(vec![sym("bcond"), "hs", ".Lr5a_jpi_byn"], __th_25);
        let __th_27 = cons(vec![sym("mul"), 6, 25, 22], __th_26);
        let __th_28 = cons(vec![sym("add-r"), 6, 6, 26], __th_27);
        let __th_29 = cons(vec![sym("add-r-lsl"), 6, 20, 6, 7], __th_28);
        let __th_30 = cons(vec![sym("ubfm"), 0, 25, 61, 60], __th_29);
        let __th_31 = cons(vec![sym("mul"), 27, 0, 24], __th_30);
        let __th_32 = cons(vec![sym("add-r-lsl"), 27, 27, 26, 3], __th_31);
        let __th_33 = cons(vec![sym("add-r"), 27, 27, 19], __th_32);
        let __th_34 = cons(vec![sym("ldr-x"), 0, 6, 0], __th_33);
        let __th_35 = cons(vec![sym("ubfm"), 0, 0, 16, 63], __th_34);
        let __th_36 = cons(vec![sym("movz"), 7, 8, 0], __th_35);
        let __th_37 = cons(vec![sym("lbl"), ".Lr5a_jpi_dck"], __th_36);
        let __th_38 = cons(vec![sym("add-r"), 1, 6, 7], __th_37);
        let __th_39 = cons(vec![sym("ldr-x"), 1, 1, 0], __th_38);
        let __th_40 = cons(vec![sym("orr-r"), 0, 0, 1], __th_39);
        let __th_41 = cons(vec![sym("add-i"), 7, 7, 8], __th_40);
        let __th_42 = cons(vec![sym("cmp-i"), 7, 128], __th_41);
        let __th_43 = cons(vec![sym("bcond"), "lo", ".Lr5a_jpi_dck"], __th_42);
        let __th_44 = cons(vec![sym("cbnz"), 0, ".Lr5a_jpi_fl"], __th_43);
        let __th_45 = cons(vec![sym("ldr-h"), 0, 6, 0], __th_44);
        let __th_46 = cons(vec![sym("sbfm"), 0, 0, 0, 15], __th_45);
        let __th_47 = cons(vec![sym("ldr-h"), 1, 21, 0], __th_46);
        let __th_48 = cons(vec![sym("sbfm"), 1, 1, 0, 15], __th_47);
        let __th_49 = cons(vec![sym("mul"), 0, 0, 1], __th_48);
        let __th_50 = cons(vec![sym("add-i"), 0, 0, 4], __th_49);
        let __th_51 = cons(vec![sym("sbfm"), 0, 0, 3, 63], __th_50);
        let __th_52 = cons(vec![sym("add-i"), 0, 0, 128], __th_51);
        let __th_53 = cons(vec![sym("cmp-i"), 0, 0], __th_52);
        let __th_54 = cons(vec![sym("bcond"), "ge", ".Lr5a_jpi_dc1"], __th_53);
        let __th_55 = cons(vec![sym("movz"), 0, 0, 0], __th_54);
        let __th_56 = cons(vec![sym("lbl"), ".Lr5a_jpi_dc1"], __th_55);
        let __th_57 = cons(vec![sym("cmp-i"), 0, 255], __th_56);
        let __th_58 = cons(vec![sym("bcond"), "le", ".Lr5a_jpi_dc2"], __th_57);
        let __th_59 = cons(vec![sym("movz"), 0, 255, 0], __th_58);
        let __th_60 = cons(vec![sym("lbl"), ".Lr5a_jpi_dc2"], __th_59);
        let __th_61 = cons(xa_r4a_r2(1308691456, 0, 0), __th_60);
        let __th_62 = cons(vec![sym("mov-rr"), 1, 27], __th_61);
        let __th_63 = cons(vec![sym("movz"), 2, 8, 0], __th_62);
        let __th_64 = cons(vec![sym("lbl"), ".Lr5a_jpi_dcl"], __th_63);
        let __th_65 = cons(vec![sym("str-d"), 0, 1, 0], __th_64);
        let __th_66 = cons(vec![sym("add-r"), 1, 1, 24], __th_65);
        let __th_67 = cons(vec![sym("sub-i"), 2, 2, 1], __th_66);
        let __th_68 = cons(vec![sym("cbnz"), 2, ".Lr5a_jpi_dcl"], __th_67);
        let __th_69 = cons(vec![sym("b"), ".Lr5a_jpi_bxn"], __th_68);
        let __th_70 = cons(vec![sym("lbl"), ".Lr5a_jpi_fl"], __th_69);
        let __th_71 = cons(vec![sym("movz"), 7, 0, 0], __th_70);
        let __th_72 = cons(vec![sym("add-i"), 8, 21, 128], __th_71);
        let __th_73 = cons(vec![sym("lbl"), ".Lr5a_jpi_sc"], __th_72);
        let __th_74 = cons(vec![sym("add-r-lsl"), 9, 6, 7, 1], __th_73);
        let __th_75 = cons(vec![sym("ldr-h"), 0, 9, 0], __th_74);
        let __th_76 = cons(vec![sym("sbfm"), 0, 0, 0, 15], __th_75);
        let __th_77 = cons(vec![sym("add-r-lsl"), 10, 21, 7, 1], __th_76);
        let __th_78 = cons(vec![sym("ldr-h"), 1, 10, 0], __th_77);
        let __th_79 = cons(vec![sym("sbfm"), 1, 1, 0, 15], __th_78);
        let __th_80 = cons(vec![sym("mul"), 0, 0, 1], __th_79);
        let __th_81 = cons(vec![sym("add-r"), 11, 8, 7], __th_80);
        let __th_82 = cons(vec![sym("ldr-b"), 2, 11, 0], __th_81);
        let __th_83 = cons(vec![sym("add-i"), 12, 31, 0], __th_82);
        let __th_84 = cons(vec![sym("add-r-lsl"), 12, 12, 2, 2], __th_83);
        let __th_85 = cons(vec![sym("str-w"), 0, 12, 0], __th_84);
        let __th_86 = cons(vec![sym("add-i"), 7, 7, 1], __th_85);
        let __th_87 = cons(vec![sym("cmp-i"), 7, 64], __th_86);
        cons(vec![sym("bcond"), "lo", ".Lr5a_jpi_sc"], __th_87)
    };
    let a1 = xa_r5a_idct_pass_onto(a0, ".Lr5a_jpip1", 0, 0, 1024, 11);
    let a2 = xa_r5a_trn_quad(xa_r5a_trn_quad(xa_r5a_trn_quad(xa_r5a_trn_quad(a1, 0, 256), 16, 384), 128, 272), 144, 400);
    let a3 = xa_r5a_idct_pass_onto(a2, ".Lr5a_jpip2", 256, 0, 131072, 18);
    let __th_1 = xa_r5a_idct_st8_half(xa_r5a_idct_st8_half({
        let __th_1 = a3;
        let __th_2 = xa_r5a_dup_s4(27, 128, __th_1);
        let __th_3 = cons(vec![sym("mov-rr"), 0, 27], __th_2);
        cons(vec![sym("mov-rr"), 1, 24], __th_3)
    }, 0), 16);
    let __th_2 = cons(vec![sym("lbl"), ".Lr5a_jpi_bxn"], __th_1);
    let __th_3 = cons(vec![sym("add-i"), 26, 26, 1], __th_2);
    let __th_4 = cons(vec![sym("b"), ".Lr5a_jpi_bx"], __th_3);
    let __th_5 = cons(vec![sym("lbl"), ".Lr5a_jpi_byn"], __th_4);
    let __th_6 = cons(vec![sym("add-i"), 25, 25, 1], __th_5);
    let __th_7 = cons(vec![sym("b"), ".Lr5a_jpi_by"], __th_6);
    let __th_8 = cons(vec![sym("lbl"), ".Lr5a_jpi_dn"], __th_7);
    let __th_9 = cons(vec![sym("ldr-x"), 19, 31, 512], __th_8);
    let __th_10 = cons(vec![sym("ldr-x"), 20, 31, 520], __th_9);
    let __th_11 = cons(vec![sym("ldr-x"), 21, 31, 528], __th_10);
    let __th_12 = cons(vec![sym("ldr-x"), 22, 31, 536], __th_11);
    let __th_13 = cons(vec![sym("ldr-x"), 23, 31, 544], __th_12);
    let __th_14 = cons(vec![sym("ldr-x"), 24, 31, 552], __th_13);
    let __th_15 = cons(vec![sym("ldr-x"), 25, 31, 560], __th_14);
    let __th_16 = cons(vec![sym("ldr-x"), 26, 31, 568], __th_15);
    let __th_17 = cons(vec![sym("ldr-x"), 27, 31, 576], __th_16);
    let __th_18 = cons(vec![sym("add-i"), 31, 31, 640], __th_17);
    let __th_19 = cons(vec![sym("movz"), 0, 1, 0], __th_18);
    cons(vec![sym("b"), ".Lr5a_jd_r"], __th_19)
}

/// Top-level AArch64 NEON fused JPEG decoder leaf (`rt_r5_jdec_hw`: flt 16 modes 0..9 & flt 19 bpp=8 8x8 prog IDCT).
// local
fn xa_r5a_jdec_ir(lbl: Val) -> Val {
    reverse(
        {
            let __th_1 = vec![vec![sym("lbl"), lbl]];
            let __th_2 = cons(vec![sym("ubfm"), 15, 0, 12, 63], __th_1);
            let __th_3 = cons(vec![sym("ubfm"), 5, 0, 4, 7], __th_2);
            let __th_4 = cons(vec![sym("ubfm"), 0, 0, 0, 3], __th_3);
            let __th_5 = cons(vec![sym("cmp-i"), 5, 8], __th_4);
            let __th_6 = cons(vec![sym("bcond"), "eq", ".Lr5a_jprog_idct"], __th_5);
            let __th_7 = cons(vec![sym("cmp-i"), 5, 2], __th_6);
            let __th_8 = cons(vec![sym("bcond"), "ne", ".Lr5a_jd_z"], __th_7);
            let __th_9 = xa_r5a_jdec_row_onto(__th_8);
            let __th_10 = xa_r5a_jprog_idct_onto(__th_9);
            let __th_11 = cons(vec![sym("lbl"), ".Lr5a_jd_z"], __th_10);
            let __th_12 = cons(vec![sym("movz"), 0, 0, 0], __th_11);
            let __th_13 = cons(vec![sym("lbl"), ".Lr5a_jd_r"], __th_12);
            let __th_14 = cons(vec![sym("str-x"), 31, 28, 224], __th_13);
            cons(vec![sym("ret")], __th_14)
        }
    )
}

/// Emit AArch64 pure-GPR SWAR `flt 14` JPEG token bitstream emitter (x1=dp, x2=toks, x3=htab, x4=cnt).
// local
fn xa_r5a_jenc_emit_onto(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("lbl"), ".Lr5a_jtok_emit"], __th_1);
    let __th_3 = cons(vec![sym("cbnz"), 5, ".Lr5a_je_z"], __th_2);
    let __th_4 = cons(vec![sym("ldr-w"), 5, 1, 0], __th_3);
    let __th_5 = cons(vec![sym("add-r"), 5, 1, 5], __th_4);
    let __th_6 = cons(vec![sym("ldr-w"), 8, 1, 4], __th_5);
    let __th_7 = cons(vec![sym("sub-i"), 8, 8, 16], __th_6);
    let __th_8 = cons(vec![sym("add-r"), 8, 1, 8], __th_7);
    let __th_9 = cons(vec![sym("ldur-x"), 12, 1, 12], __th_8);
    let __th_10 = cons(vec![sym("ldr-w"), 13, 1, 20], __th_9);
    let __th_11 = cons(vec![sym("movz"), 9, 0, 0], __th_10);
    let __th_12 = cons(vec![sym("movz"), 14, 257, 0], __th_11);
    let __th_13 = cons(vec![sym("movk"), 14, 257, 1], __th_12);
    let __th_14 = cons(vec![sym("movz"), 15, 32896, 0], __th_13);
    let __th_15 = cons(vec![sym("movk"), 15, 32896, 1], __th_14);
    let __th_16 = cons(vec![sym("lbl"), ".Lr5a_je14_lp"], __th_15);
    let __th_17 = cons(vec![sym("cmp-r"), 9, 4], __th_16);
    let __th_18 = cons(vec![sym("bcond"), "hs", ".Lr5a_je14_dr"], __th_17);
    let __th_19 = cons(vec![sym("cmp-r"), 5, 8], __th_18);
    let __th_20 = cons(vec![sym("bcond"), "hi", ".Lr5a_je14_dr"], __th_19);
    let __th_21 = cons(vec![sym("ldr-rw"), 7, 2, 9, 1], __th_20);
    let __th_22 = cons(vec![sym("ubfm"), 6, 7, 26, 31], __th_21);
    let __th_23 = cons(vec![sym("cbnz"), 6, ".Lr5a_je14_dr"], __th_22);
    let __th_24 = cons(vec![sym("ubfm"), 11, 7, 16, 25], __th_23);
    let __th_25 = cons(vec![sym("ldr-rw"), 0, 3, 11, 1], __th_24);
    let __th_26 = cons(vec![sym("ubfm"), 6, 0, 16, 31], __th_25);
    let __th_27 = cons(vec![sym("ubfm"), 0, 0, 0, 15], __th_26);
    let __th_28 = cons(vec![sym("ubfm"), 11, 7, 12, 15], __th_27);
    let __th_29 = cons(vec![sym("add-r"), 10, 6, 11], __th_28);
    let __th_30 = cons(vec![sym("cmp-i"), 10, 32], __th_29);
    let __th_31 = cons(vec![sym("bcond"), "hi", ".Lr5a_je14_dr"], __th_30);
    let __th_32 = cons(vec![sym("lslv"), 0, 0, 11], __th_31);
    let __th_33 = cons(vec![sym("ubfm"), 7, 7, 0, 11], __th_32);
    let __th_34 = cons(vec![sym("orr-r"), 0, 0, 7], __th_33);
    let __th_35 = cons(vec![sym("lslv"), 12, 12, 10], __th_34);
    let __th_36 = cons(vec![sym("orr-r"), 12, 12, 0], __th_35);
    let __th_37 = cons(vec![sym("add-r"), 13, 13, 10], __th_36);
    let __th_38 = cons(vec![sym("cmp-i"), 13, 32], __th_37);
    let __th_39 = cons(vec![sym("bcond"), "lo", ".Lr5a_je14_nx"], __th_38);
    let __th_40 = cons(vec![sym("sub-i"), 13, 13, 32], __th_39);
    let __th_41 = cons(vec![sym("lsrv"), 0, 12, 13], __th_40);
    let __th_42 = cons(vec![sym("ubfm"), 0, 0, 0, 31], __th_41);
    let __th_43 = cons(vec![sym("mvn-r"), 6, 0], __th_42);
    let __th_44 = cons(vec![sym("sub-r"), 6, 6, 14], __th_43);
    let __th_45 = cons(vec![sym("and-r"), 6, 6, 0], __th_44);
    let __th_46 = cons(vec![sym("and-r"), 6, 6, 15], __th_45);
    let __th_47 = cons(vec![sym("cbnz"), 6, ".Lr5a_je14_ff"], __th_46);
    let __th_48 = cons(vec![sym("rev32"), 0, 0], __th_47);
    let __th_49 = cons(vec![sym("str-w"), 0, 5, 0], __th_48);
    let __th_50 = cons(vec![sym("add-i"), 5, 5, 4], __th_49);
    let __th_51 = cons(vec![sym("b"), ".Lr5a_je14_nx"], __th_50);
    let __th_52 = cons(vec![sym("lbl"), ".Lr5a_je14_ff"], __th_51);
    let __th_53 = cons(vec![sym("rev32"), 0, 0], __th_52);
    let __th_54 = cons(vec![sym("movz"), 6, 4, 0], __th_53);
    let __th_55 = cons(vec![sym("lbl"), ".Lr5a_je14_fl"], __th_54);
    let __th_56 = cons(vec![sym("ubfm"), 7, 0, 0, 7], __th_55);
    let __th_57 = cons(vec![sym("str-b"), 7, 5, 0], __th_56);
    let __th_58 = cons(vec![sym("add-i"), 5, 5, 1], __th_57);
    let __th_59 = cons(vec![sym("cmp-i"), 7, 255], __th_58);
    let __th_60 = cons(vec![sym("bcond"), "ne", ".Lr5a_je14_fn"], __th_59);
    let __th_61 = cons(vec![sym("str-b"), 31, 5, 0], __th_60);
    let __th_62 = cons(vec![sym("add-i"), 5, 5, 1], __th_61);
    let __th_63 = cons(vec![sym("lbl"), ".Lr5a_je14_fn"], __th_62);
    let __th_64 = cons(vec![sym("ubfm"), 0, 0, 8, 63], __th_63);
    let __th_65 = cons(vec![sym("sub-i"), 6, 6, 1], __th_64);
    let __th_66 = cons(vec![sym("cbnz"), 6, ".Lr5a_je14_fl"], __th_65);
    let __th_67 = cons(vec![sym("lbl"), ".Lr5a_je14_nx"], __th_66);
    let __th_68 = cons(vec![sym("add-i"), 9, 9, 1], __th_67);
    let __th_69 = cons(vec![sym("b"), ".Lr5a_je14_lp"], __th_68);
    let __th_70 = cons(vec![sym("lbl"), ".Lr5a_je14_dr"], __th_69);
    let __th_71 = cons(vec![sym("cmp-i"), 13, 8], __th_70);
    let __th_72 = cons(vec![sym("bcond"), "lo", ".Lr5a_je14_ms"], __th_71);
    let __th_73 = cons(vec![sym("sub-i"), 13, 13, 8], __th_72);
    let __th_74 = cons(vec![sym("lsrv"), 6, 12, 13], __th_73);
    let __th_75 = cons(vec![sym("ubfm"), 6, 6, 0, 7], __th_74);
    let __th_76 = cons(vec![sym("str-b"), 6, 5, 0], __th_75);
    let __th_77 = cons(vec![sym("add-i"), 5, 5, 1], __th_76);
    let __th_78 = cons(vec![sym("cmp-i"), 6, 255], __th_77);
    let __th_79 = cons(vec![sym("bcond"), "ne", ".Lr5a_je14_dr"], __th_78);
    let __th_80 = cons(vec![sym("str-b"), 31, 5, 0], __th_79);
    let __th_81 = cons(vec![sym("add-i"), 5, 5, 1], __th_80);
    let __th_82 = cons(vec![sym("b"), ".Lr5a_je14_dr"], __th_81);
    let __th_83 = cons(vec![sym("lbl"), ".Lr5a_je14_ms"], __th_82);
    let __th_84 = cons(vec![sym("movz"), 6, 1, 0], __th_83);
    let __th_85 = cons(vec![sym("lslv"), 6, 6, 13], __th_84);
    let __th_86 = cons(vec![sym("sub-i"), 6, 6, 1], __th_85);
    let __th_87 = cons(vec![sym("and-r"), 12, 12, 6], __th_86);
    let __th_88 = cons(vec![sym("sub-r"), 5, 5, 1], __th_87);
    let __th_89 = cons(vec![sym("str-w"), 5, 1, 0], __th_88);
    let __th_90 = cons(vec![sym("stur-x"), 12, 1, 12], __th_89);
    let __th_91 = cons(vec![sym("str-w"), 13, 1, 20], __th_90);
    let __th_92 = cons(vec![sym("str-w"), 9, 1, 56], __th_91);
    let __th_93 = cons(vec![sym("movz"), 0, 1, 0], __th_92);
    cons(vec![sym("b"), ".Lr5a_je_r"], __th_93)
}

/// Top-level AArch64 NEON fused JPEG encoder leaf (`rt_r5_jenc_hw`: flt 14 SWAR emit & flt 15 modes 0/1/4/5/11/12/13/15).
// local
fn xa_r5a_jenc_ir(lbl: Val) -> Val {
    reverse(
        {
            let __th_1 = vec![vec![sym("lbl"), lbl]];
            let __th_2 = cons(vec![sym("ubfm"), 15, 0, 12, 63], __th_1);
            let __th_3 = cons(vec![sym("ubfm"), 5, 0, 4, 7], __th_2);
            let __th_4 = cons(vec![sym("ubfm"), 0, 0, 0, 3], __th_3);
            let __th_5 = cons(vec![sym("cmp-i"), 0, 14], __th_4);
            let __th_6 = cons(vec![sym("bcond"), "eq", ".Lr5a_jtok_emit"], __th_5);
            let __th_7 = cons(vec![sym("cmp-i"), 0, 15], __th_6);
            let __th_8 = cons(vec![sym("bcond"), "ne", ".Lr5a_je_z"], __th_7);
            let __th_9 = cons(vec![sym("cmp-i"), 5, 0], __th_8);
            let __th_10 = cons(vec![sym("bcond"), "eq", ".Lr5a_jenc_row"], __th_9);
            let __th_11 = cons(vec![sym("cmp-i"), 5, 1], __th_10);
            let __th_12 = cons(vec![sym("bcond"), "eq", ".Lr5a_jenc_row"], __th_11);
            let __th_13 = cons(vec![sym("cmp-i"), 5, 4], __th_12);
            let __th_14 = cons(vec![sym("bcond"), "eq", ".Lr5a_jenc_row"], __th_13);
            let __th_15 = cons(vec![sym("cmp-i"), 5, 5], __th_14);
            let __th_16 = cons(vec![sym("bcond"), "eq", ".Lr5a_jenc_row"], __th_15);
            let __th_17 = cons(vec![sym("cmp-i"), 5, 11], __th_16);
            let __th_18 = cons(vec![sym("bcond"), "eq", ".Lr5a_jenc_row"], __th_17);
            let __th_19 = cons(vec![sym("cmp-i"), 5, 12], __th_18);
            let __th_20 = cons(vec![sym("bcond"), "eq", ".Lr5a_jenc_row"], __th_19);
            let __th_21 = cons(vec![sym("cmp-i"), 5, 13], __th_20);
            let __th_22 = cons(vec![sym("bcond"), "eq", ".Lr5a_jenc_row"], __th_21);
            let __th_23 = cons(vec![sym("cmp-i"), 5, 15], __th_22);
            let __th_24 = cons(vec![sym("bcond"), "ne", ".Lr5a_je_z"], __th_23);
            let __th_25 = xa_r5a_jenc_row_onto(__th_24);
            let __th_26 = xa_r5a_jenc_emit_onto(__th_25);
            let __th_27 = cons(vec![sym("lbl"), ".Lr5a_je_z"], __th_26);
            let __th_28 = cons(vec![sym("movz"), 0, 0, 0], __th_27);
            let __th_29 = cons(vec![sym("lbl"), ".Lr5a_je_r"], __th_28);
            let __th_30 = cons(vec![sym("str-x"), 31, 28, 224], __th_29);
            cons(vec![sym("ret")], __th_30)
        }
    )
}

/// Dispatch R5 hand-assembled AArch64 NEON `a64-media-hw` routines by name (returns nil if not an R5 leaf).
pub fn xa_a64_r5_media_leaf_ir(fname: Val, lbl: Val) -> Val {
    if (fname == "rt_r5_png_unfilter_hw") {
        xa_r5a_png_unfilter_ir(lbl)
    } else if (fname == "rt_r5_media_ext_hw") {
        xa_r5a_media_ext_ir(lbl)
    } else if (fname == "rt_r5_inflate_hw") {
        xa_r5a_inflate_ir(lbl)
    } else if (fname == "rt_r5_color_hw") {
        xa_r5a_color_ir(lbl)
    } else if (fname == "rt_r5_jdec_hw") {
        xa_r5a_jdec_ir(lbl)
    } else if (fname == "rt_r5_jenc_hw") {
        xa_r5a_jenc_ir(lbl)
    } else if (fname == "rt_r5_vp8l_xform_hw") {
        xa_r5a_vp8l_xform_ir(lbl)
    } else if (fname == "rt_r5_idct8x8_hw") {
        xa_r5a_idct8x8_ir(lbl)
    } else if (fname == "rt_r5_fdct8x8_hw") {
        xa_r5a_fdct8x8_ir(lbl)
    } else if (fname == "rt_r5_vp8_lpf_hw") {
        xa_r5a_vp8_lpf_ir(lbl)
    } else {
        None
    }
}

/// AArch64 VP8L pixel-stream decoder (`xa-r5a-vp8l-port-body`, inlined into `rt_w1r5_vp8l_dec_ext`).
/// Reloads >= 57 valid LSB-first bits of the VP8L stream at bit position q into bw.
// local
fn xa_r5a_vp8l_reload() -> Val {
    vec![
        sym("set!"),
        sym("bw"),
        vec![
            sym("shr"),
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("rp")], vec![sym("shr"), sym("q"), 3]],
            vec![sym("and"), sym("q"), 7]
        ]
    ]
}

/// Looks up the 10-bit primary entry at table offset off into e, resolving a len==15 secondary link; e=0 on miss.
// local
fn xa_r5a_vp8l_look(off: Val, is_b: Val) -> Val {
    vec![sym("progn"), vec![sym("set!"), sym("e"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("vt")], vec![sym("+"), off, vec![sym("shl"), vec![sym("and"), sym("bw"), 1023], 2]]]]], vec![sym("if"), vec![sym("=="), vec![sym("and"), (if al_truthy(&(is_b)) { vec![sym("shr"), sym("e"), 8] } else { sym("e") }), 15], 15], vec![sym("let*"), vec![vec![sym("sb"), sym("i64"), if al_truthy(&(is_b)) {
        vec![sym("and"), sym("e"), 7]
    } else {
        vec![sym("and"), vec![sym("shr"), sym("e"), 4], 7]
    }], vec![sym("ix"), sym("i64"), vec![sym("+"), vec![sym("and"), vec![sym("shr"), sym("e"), (if al_truthy(&(is_b)) { 12 } else { 8 })], 65535], vec![sym("and"), vec![sym("shr"), sym("bw"), 10], vec![sym("-"), vec![sym("shl"), 1, sym("sb")], 1]]]]], vec![sym("if"), vec![sym("or"), vec![sym("<"), sym("sb"), 1], vec![sym(">"), sym("sb"), 5], vec![sym("u>="), sym("ix"), sym("sec_len")]], vec![sym("set!"), sym("e"), 0], vec![sym("set!"), sym("e"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("secp")], vec![sym("shl"), sym("ix"), 2]]]]]]]]
}

/// Consumes the low `ln` bits of bw (advancing q by ln).
// local
fn xa_r5a_vp8l_eat(ln: Val) -> Val {
    vec![sym("let"), vec![vec![sym("k"), sym("i64"), ln]], vec![sym("set!"), sym("q"), vec![sym("+"), sym("q"), sym("k")]], vec![sym("set!"), sym("bw"), vec![sym("shr"), sym("bw"), sym("k")]]]
}

/// Reads RFC 9649 prefix symbol `code` (0..39) extra bits into v (unsigned < 4 guard; reloads bw at q first when rl).
// local
fn xa_r5a_vp8l_prefix(code: Val, v: Val, rl: Val) -> Val {
    vec![sym("if"), vec![sym("u<"), code, 4], vec![sym("set!"), v, vec![sym("+"), code, 1]], vec![sym("let"), vec![vec![sym("eb"), sym("i64"), vec![sym("shr"), vec![sym("-"), code, 2], 1]]], (if al_truthy(&(rl)) { xa_r5a_vp8l_reload() } else { vec![sym("progn")] }), vec![sym("set!"), v, vec![sym("+"), vec![sym("+"), vec![sym("shl"), vec![sym("+"), 2, vec![sym("and"), code, 1]], sym("eb")], vec![sym("and"), sym("bw"), vec![sym("-"), vec![sym("shl"), 1, sym("eb")], 1]]], 1]], xa_r5a_vp8l_eat(sym("eb"))]]
}

/// Stores literal ARGB px at pixel i, updates the color cache, and commits p=q, i+=1.
// local
fn xa_r5a_vp8l_emit() -> Val {
    vec![
        sym("progn"),
        vec![
            sym("store"),
            sym("i32"),
            vec![sym("i64->ptr"), sym("dp")],
            vec![sym("shl"), sym("i"), 2],
            vec![sym("trunc"), sym("i32"), sym("px")]
        ],
        vec![
            sym("if"),
            vec![sym(">"), sym("cb"), 0],
            vec![
                sym("store"),
                sym("i32"),
                vec![sym("i64->ptr"), sym("ccp")],
                vec![
                    sym("shl"),
                    vec![sym("shr"), vec![sym("and"), vec![sym("*"), sym("px"), 506832829], 4294967295], sym("ccsh")],
                    2
                ],
                vec![sym("trunc"), sym("i32"), sym("px")]
            ]
        ],
        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
        vec![sym("set!"), sym("p"), sym("q")]
    ]
}

/// Copies ml pixels from distance dist (with color-cache inserts), or sets status -10 on invalid back-reference.
// local
fn xa_r5a_vp8l_lz77() -> Val {
    vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("u>"), sym("dist"), sym("i")],
            vec![sym("u>"), sym("ml"), vec![sym("-"), sym("n"), sym("i")]]
        ],
        vec![sym("set!"), sym("st"), -10],
        vec![
            sym("let"),
            vec![vec![sym("k"), sym("i64"), 0]],
            vec![
                sym("while"),
                vec![sym("<"), sym("k"), sym("ml")],
                vec![
                    sym("set!"),
                    sym("px"),
                    vec![
                        sym("zext"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i32"),
                            vec![sym("i64->ptr"), sym("dp")],
                            vec![sym("shl"), vec![sym("-"), vec![sym("+"), sym("i"), sym("k")], sym("dist")], 2]
                        ]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    vec![sym("i64->ptr"), sym("dp")],
                    vec![sym("shl"), vec![sym("+"), sym("i"), sym("k")], 2],
                    vec![sym("trunc"), sym("i32"), sym("px")]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("cb"), 0],
                    vec![
                        sym("store"),
                        sym("i32"),
                        vec![sym("i64->ptr"), sym("ccp")],
                        vec![
                            sym("shl"),
                            vec![sym("shr"), vec![sym("and"), vec![sym("*"), sym("px"), 506832829], 4294967295], sym("ccsh")],
                            2
                        ],
                        vec![sym("trunc"), sym("i32"), sym("px")]
                    ]
                ],
                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
            ],
            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("ml")]],
            vec![sym("set!"), sym("p"), sym("q")]
        ]
    ]
}

/// Handles G symbol sym >= 256 (bw past G code): color-cache hit (sym >= 280) or LZ77 back-reference.
// local
fn xa_r5a_vp8l_copy() -> Val {
    vec![sym("if"), vec![sym("u>="), sym("sym"), 280], vec![sym("if"), vec![sym("u>="), vec![sym("-"), sym("sym"), 280], sym("cc_sz")], vec![sym("set!"), sym("st"), 2], vec![sym("progn"), vec![sym("set!"), sym("px"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("ccp")], vec![sym("shl"), vec![sym("-"), sym("sym"), 280], 2]]]], xa_r5a_vp8l_emit()]], vec![sym("let"), vec![vec![sym("lc"), sym("i64"), vec![sym("-"), sym("sym"), 256]], vec![sym("ml"), sym("i64"), 0], vec![sym("dc"), sym("i64"), 0], vec![sym("dv"), sym("i64"), 0], vec![sym("dist"), sym("i64"), 0]], xa_r5a_vp8l_prefix(sym("lc"), sym("ml"), None), xa_r5a_vp8l_look(16384, None), vec![sym("if"), vec![sym("=="), sym("e"), 0], vec![sym("set!"), sym("st"), 2], vec![sym("progn"), vec![sym("set!"), sym("dc"), vec![sym("and"), vec![sym("shr"), sym("e"), 4], 63]], xa_r5a_vp8l_eat(vec![sym("and"), sym("e"), 15]), vec![sym("if"), vec![sym("u>="), sym("dc"), 40], vec![sym("set!"), sym("st"), 2], vec![sym("progn"), xa_r5a_vp8l_prefix(sym("dc"), sym("dv"), true), vec![sym("if"), vec![sym(">"), sym("dv"), 120], vec![sym("set!"), sym("dist"), vec![sym("-"), sym("dv"), 120]], vec![sym("let"), vec![vec![sym("b"), sym("i64"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("pp")], vec![sym("-"), sym("dv"), 1]]]]], vec![sym("set!"), sym("dist"), vec![sym("+"), vec![sym("*"), vec![sym("shr"), sym("b"), 4], sym("w")], vec![sym("-"), 8, vec![sym("and"), sym("b"), 15]]]], vec![sym("if"), vec![sym("<"), sym("dist"), 1], vec![sym("set!"), sym("dist"), 1]]]], xa_r5a_vp8l_lz77()]]]]]]
}

/// Decodes R (+4096), B (+8192) and A (+12288, after one reload) following literal green g and emits the pixel.
// local
fn xa_r5a_vp8l_rba() -> Val {
    vec![sym("progn"), xa_r5a_vp8l_look(4096, None), vec![sym("if"), vec![sym("=="), sym("e"), 0], vec![sym("set!"), sym("st"), 2], vec![sym("let"), vec![vec![sym("r"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("e"), 16], 255]]], xa_r5a_vp8l_eat(vec![sym("and"), sym("e"), 15]), xa_r5a_vp8l_look(8192, true), vec![sym("if"), vec![sym("=="), sym("e"), 0], vec![sym("set!"), sym("st"), 2], vec![sym("let"), vec![vec![sym("b"), sym("i64"), vec![sym("and"), sym("e"), 255]]], vec![sym("set!"), sym("q"), vec![sym("+"), sym("q"), vec![sym("and"), vec![sym("shr"), sym("e"), 8], 15]]], xa_r5a_vp8l_reload(), xa_r5a_vp8l_look(12288, None), vec![sym("if"), vec![sym("=="), sym("e"), 0], vec![sym("set!"), sym("st"), 2], vec![sym("progn"), vec![sym("set!"), sym("q"), vec![sym("+"), sym("q"), vec![sym("and"), sym("e"), 15]]], vec![sym("set!"), sym("px"), vec![sym("or"), vec![sym("and"), sym("e"), 4278190080], vec![sym("or"), vec![sym("shl"), sym("r"), 16], vec![sym("or"), vec![sym("shl"), sym("g"), 8], sym("b")]]]], xa_r5a_vp8l_emit()]]]]]]]
}

/// Mode 1 (G-only + const RBA) and mode 2 (four 10-bit channel tables) pixel body.
// local
fn xa_r5a_vp8l_m12() -> Val {
    vec![sym("progn"), xa_r5a_vp8l_look(0, None), vec![sym("if"), vec![sym("=="), sym("e"), 0], vec![sym("set!"), sym("st"), 2], vec![sym("progn"), vec![sym("set!"), sym("sym"), vec![sym("and"), vec![sym("shr"), sym("e"), 4], 4095]], xa_r5a_vp8l_eat(vec![sym("and"), sym("e"), 15]), vec![sym("if"), vec![sym("u>="), sym("sym"), 256], xa_r5a_vp8l_copy(), vec![sym("let"), vec![vec![sym("g"), sym("i64"), sym("sym")]], vec![sym("if"), vec![sym("=="), sym("mode"), 1], vec![sym("progn"), vec![sym("set!"), sym("px"), vec![sym("or"), sym("cpx"), vec![sym("shl"), sym("g"), 8]]], xa_r5a_vp8l_emit()], xa_r5a_vp8l_rba()]]]]]]
}

/// Mode 0 (fused G+R at +0, R at +4096, B + const alpha at +8192) pixel body (guards sym >= 256 & primary-only R fusion).
// local
fn xa_r5a_vp8l_m0() -> Val {
    vec![sym("progn"), vec![sym("set!"), sym("e"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("vt")], vec![sym("shl"), vec![sym("and"), sym("bw"), 1023], 2]]]], vec![sym("let"), vec![vec![sym("g"), sym("i64"), -1], vec![sym("r"), sym("i64"), -1], vec![sym("sec"), sym("i64"), 0]], vec![sym("if"), vec![sym("and"), vec![sym("u<"), sym("e"), 16777216], vec![sym("=="), vec![sym("and"), sym("e"), 15], 15]], vec![sym("let*"), vec![vec![sym("sb"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("e"), 4], 7]], vec![sym("ix"), sym("i64"), vec![sym("+"), vec![sym("and"), vec![sym("shr"), sym("e"), 8], 65535], vec![sym("and"), vec![sym("shr"), sym("bw"), 10], vec![sym("-"), vec![sym("shl"), 1, sym("sb")], 1]]]]], vec![sym("set!"), sym("sec"), 1], vec![sym("if"), vec![sym("or"), vec![sym("<"), sym("sb"), 1], vec![sym(">"), sym("sb"), 5], vec![sym("u>="), sym("ix"), sym("sec_len")]], vec![sym("set!"), sym("e"), 0], vec![sym("set!"), sym("e"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("secp")], vec![sym("shl"), sym("ix"), 2]]]]]]], vec![sym("if"), vec![sym("=="), sym("e"), 0], vec![sym("set!"), sym("st"), 2], vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("e"), 2147483648], 0], vec![sym("progn"), vec![sym("set!"), sym("sym"), vec![sym("and"), vec![sym("shr"), sym("e"), 4], 4095]], vec![sym("if"), vec![sym("u<"), sym("sym"), 256], vec![sym("set!"), sym("st"), 2], vec![sym("progn"), xa_r5a_vp8l_eat(vec![sym("and"), sym("e"), 15]), xa_r5a_vp8l_copy()]]], vec![sym("progn"), vec![sym("set!"), sym("g"), vec![sym("and"), vec![sym("shr"), sym("e"), 8], 255]], vec![sym("if"), vec![sym("and"), vec![sym("=="), sym("sec"), 0], vec![sym("u>="), sym("e"), 16777216]], vec![sym("set!"), sym("r"), vec![sym("and"), vec![sym("shr"), sym("e"), 16], 255]]], xa_r5a_vp8l_eat(vec![sym("and"), sym("e"), 15]), vec![sym("if"), vec![sym("<"), sym("r"), 0], vec![sym("progn"), xa_r5a_vp8l_look(4096, None), vec![sym("if"), vec![sym("=="), sym("e"), 0], vec![sym("set!"), sym("st"), 2], vec![sym("progn"), vec![sym("set!"), sym("r"), vec![sym("and"), vec![sym("shr"), sym("e"), 16], 255]], xa_r5a_vp8l_eat(vec![sym("and"), sym("e"), 15])]]]], vec![sym("if"), vec![sym(">="), sym("r"), 0], vec![sym("progn"), xa_r5a_vp8l_look(8192, true), vec![sym("if"), vec![sym("=="), sym("e"), 0], vec![sym("set!"), sym("st"), 2], vec![sym("progn"), vec![sym("set!"), sym("q"), vec![sym("+"), sym("q"), vec![sym("and"), vec![sym("shr"), sym("e"), 8], 15]]], vec![sym("set!"), sym("px"), vec![sym("or"), vec![sym("and"), sym("e"), 4278190335], vec![sym("or"), vec![sym("shl"), sym("r"), 16], vec![sym("shl"), sym("g"), 8]]]], xa_r5a_vp8l_emit()]]]]]]]]]
}

/// Selects the prefix group and run end for pixel i, or sets st=1 at image end / st=2 on bad gid.
// local
fn xa_r5a_vp8l_tile() -> Val {
    vec![
        sym("if"),
        vec![sym("u>="), sym("i"), sym("n")],
        vec![sym("set!"), sym("st"), 1],
        vec![
            sym("let*"),
            vec![
                vec![sym("y"), sym("i64"), vec![sym("udiv"), sym("i"), sym("w")]],
                vec![sym("x"), sym("i64"), vec![sym("-"), sym("i"), vec![sym("*"), sym("y"), sym("w")]]],
                vec![sym("gid"), sym("i64"), 0]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("sh"), 0],
                vec![sym("set!"), sym("tend"), sym("n")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("xe"),
                            sym("i64"),
                            vec![sym("shl"), vec![sym("+"), vec![sym("shr"), sym("x"), sym("sh")], 1], sym("sh")]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("gid"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("pp")],
                                vec![
                                    sym("+"),
                                    sym("moff"),
                                    vec![
                                        sym("shl"),
                                        vec![
                                            sym("+"),
                                            vec![sym("*"), vec![sym("shr"), sym("y"), sym("sh")], sym("stride")],
                                            vec![sym("shr"), sym("x"), sym("sh")]
                                        ],
                                        2
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("tend"),
                        vec![
                            sym("+"),
                            vec![sym("-"), sym("i"), sym("x")],
                            vec![sym("if"), vec![sym("u<"), sym("xe"), sym("w")], sym("xe"), sym("w")]
                        ]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("u>="), sym("gid"), sym("cnt")],
                vec![sym("set!"), sym("st"), 2],
                vec![
                    sym("progn"),
                    vec![
                        sym("set!"),
                        sym("mode"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("pp")],
                                vec![sym("+"), 128, vec![sym("shl"), sym("gid"), 3]]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("cpx"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("pp")],
                                vec![sym("+"), 132, vec![sym("shl"), sym("gid"), 3]]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("vt"),
                        vec![sym("+"), sym("pp"), vec![sym("+"), sym("vtabs_off"), vec![sym("*"), sym("gid"), 20480]]]
                    ]
                ]
            ]
        ]
    ]
}

/// Inlined AArch64 VP8L pixel-stream decoder body for `rt_w1r5_vp8l_dec_ext` (zero dead x86-64 template stub).
pub fn xa_r5a_vp8l_port_body() -> Val {
    vec![sym("let*"), vec![vec![sym("stp"), sym("i64"), vec![sym("+"), sym("dp"), sym("st_off")]], vec![sym("p"), sym("i64"), sym("p0")], vec![sym("i"), sym("i64"), sym("i0")], vec![sym("n"), sym("i64"), sym("n0")], vec![sym("cb"), sym("i64"), sym("cb0")], vec![sym("w"), sym("i64"), sym("w0")], vec![sym("sh"), sym("i64"), sym("sh0")], vec![sym("stride"), sym("i64"), sym("str0")], vec![sym("sec_len"), sym("i64"), vec![sym("shr"), vec![sym("-"), sym("plen"), vec![sym("+"), sym("vtabs_off"), vec![sym("*"), sym("cnt"), 20480]]], 2]], vec![sym("secp"), sym("i64"), vec![sym("+"), sym("pp"), vec![sym("+"), sym("vtabs_off"), vec![sym("*"), sym("cnt"), 20480]]]], vec![sym("ccp"), sym("i64"), vec![sym("+"), sym("dp"), vec![sym("shl"), sym("n"), 2]]], vec![sym("ccsh"), sym("i64"), vec![sym("-"), 32, sym("cb")]], vec![sym("safe"), sym("i64"), vec![sym("shl"), vec![sym("-"), sym("send"), 16], 3]], vec![sym("st"), sym("i64"), 0], vec![sym("tend"), sym("i64"), 0], vec![sym("mode"), sym("i64"), 0], vec![sym("cpx"), sym("i64"), 0], vec![sym("vt"), sym("i64"), 0], vec![sym("q"), sym("i64"), 0], vec![sym("bw"), sym("i64"), 0], vec![sym("e"), sym("i64"), 0], vec![sym("sym"), sym("i64"), 0], vec![sym("px"), sym("i64"), 0]], vec![sym("while"), vec![sym("=="), sym("st"), 0], vec![sym("if"), vec![sym("u>="), sym("i"), sym("tend")], xa_r5a_vp8l_tile(), vec![sym("if"), vec![sym("u>"), sym("p"), sym("safe")], vec![sym("set!"), sym("st"), 1], vec![sym("progn"), vec![sym("set!"), sym("q"), sym("p")], xa_r5a_vp8l_reload(), vec![sym("if"), vec![sym("=="), sym("mode"), 0], xa_r5a_vp8l_m0(), xa_r5a_vp8l_m12()]]]]], vec![sym("let"), vec![vec![sym("y"), sym("i64"), vec![sym("udiv"), sym("i"), sym("w")]]], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 0, sym("p")], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 8, sym("i")], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 16, vec![sym("-"), sym("i"), vec![sym("*"), sym("y"), sym("w")]]], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 24, sym("y")], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 72, sym("st")]]]
}

