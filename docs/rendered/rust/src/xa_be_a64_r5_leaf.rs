// [Alien pure view (rust) | 21 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Encode a 3-register ARMv8 instruction word `(base | rm<<16 | rn<<5 | rd)` as `(raw-u32 w)`.
// local
fn xa_r5a_r3(base: Val, rd: Val, rn: Val, rm: Val) -> Val {
    vec![sym("raw-u32"), (base | (al_wrap((rm << 16)) | (al_wrap((rn << 5)) | rd)))]
}

/// Encode a 2-register ARMv8 instruction word `(base | rn<<5 | rd)` as `(raw-u32 w)`.
// local
fn xa_r5a_r2(base: Val, rd: Val, rn: Val) -> Val {
    vec![sym("raw-u32"), (base | (al_wrap((rn << 5)) | rd))]
}

/// Emit exact 2-byte (bpp==2), 3-byte (bpp==3), or 4-byte (bpp==4) store of w12 to [x1], advance by x5 (bpp).
// local
fn xa_r5a_png_st_px(l23: Val, lnext: Val, lloop: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("cmp-i"), 5, 4], __th_1);
    let __th_3 = cons(vec![sym("bcond"), "ne", l23], __th_2);
    let __th_4 = cons(vec![sym("str-w"), 12, 1, 0], __th_3);
    let __th_5 = cons(vec![sym("b"), lnext], __th_4);
    let __th_6 = cons(vec![sym("lbl"), l23], __th_5);
    let __th_7 = cons(vec![sym("str-h"), 12, 1, 0], __th_6);
    let __th_8 = cons(vec![sym("cmp-i"), 5, 2], __th_7);
    let __th_9 = cons(vec![sym("bcond"), "eq", lnext], __th_8);
    let __th_10 = cons(vec![sym("ubfm"), 13, 12, 16, 23], __th_9);
    let __th_11 = cons(vec![sym("str-b"), 13, 1, 2], __th_10);
    let __th_12 = cons(vec![sym("lbl"), lnext], __th_11);
    let __th_13 = cons(vec![sym("add-r"), 1, 1, 5], __th_12);
    let __th_14 = cons(vec![sym("add-r"), 2, 2, 5], __th_13);
    let __th_15 = cons(vec![sym("add-r"), 3, 3, 5], __th_14);
    let __th_16 = cons(vec![sym("add-r"), 6, 6, 5], __th_15);
    let __th_17 = cons(vec![sym("add-i"), 7, 6, 4], __th_16);
    let __th_18 = cons(vec![sym("cmp-r"), 7, 4], __th_17);
    cons(vec![sym("bcond"), "ls", lloop], __th_18)
}

/// Emit PNG bpp=1 tight register loops for Sub/FirstPaeth (1/6), Avg (3), FirstRowAvg (5, never loads pp), Paeth (4).
// local
fn xa_r5a_png_bpp1_onto(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("lbl"), ".Lr5p_b1"], __th_1);
    let __th_3 = cons(vec![sym("cbz"), 4, ".Lr5p_zero"], __th_2);
    let __th_4 = cons(vec![sym("cmp-i"), 0, 1], __th_3);
    let __th_5 = cons(vec![sym("bcond"), "eq", ".Lr5p_b1sub"], __th_4);
    let __th_6 = cons(vec![sym("cmp-i"), 0, 6], __th_5);
    let __th_7 = cons(vec![sym("bcond"), "eq", ".Lr5p_b1sub"], __th_6);
    let __th_8 = cons(vec![sym("cmp-i"), 0, 3], __th_7);
    let __th_9 = cons(vec![sym("bcond"), "eq", ".Lr5p_b1avg"], __th_8);
    let __th_10 = cons(vec![sym("cmp-i"), 0, 5], __th_9);
    let __th_11 = cons(vec![sym("bcond"), "eq", ".Lr5p_b1favg"], __th_10);
    let __th_12 = cons(vec![sym("cmp-i"), 0, 4], __th_11);
    let __th_13 = cons(vec![sym("bcond"), "ne", ".Lr5p_zero"], __th_12);
    let __th_14 = cons(vec![sym("movz"), 6, 0, 0], __th_13);
    let __th_15 = cons(vec![sym("movz"), 7, 0, 0], __th_14);
    let __th_16 = cons(vec![sym("mov-rr"), 8, 4], __th_15);
    let __th_17 = cons(vec![sym("lbl"), ".Lr5p_b1plp"], __th_16);
    let __th_18 = cons(vec![sym("ldr-b"), 9, 3, 0], __th_17);
    let __th_19 = cons(vec![sym("sub-r"), 10, 9, 7], __th_18);
    let __th_20 = cons(vec![sym("sub-r"), 11, 6, 7], __th_19);
    let __th_21 = cons(vec![sym("add-r"), 12, 10, 11], __th_20);
    let __th_22 = cons(vec![sym("cmp-i"), 10, 0], __th_21);
    let __th_23 = cons(vec![sym("bcond"), "ge", ".Lr5p_b1pa"], __th_22);
    let __th_24 = cons(vec![sym("sub-r"), 10, 31, 10], __th_23);
    let __th_25 = cons(vec![sym("lbl"), ".Lr5p_b1pa"], __th_24);
    let __th_26 = cons(vec![sym("cmp-i"), 11, 0], __th_25);
    let __th_27 = cons(vec![sym("bcond"), "ge", ".Lr5p_b1pb"], __th_26);
    let __th_28 = cons(vec![sym("sub-r"), 11, 31, 11], __th_27);
    let __th_29 = cons(vec![sym("lbl"), ".Lr5p_b1pb"], __th_28);
    let __th_30 = cons(vec![sym("cmp-i"), 12, 0], __th_29);
    let __th_31 = cons(vec![sym("bcond"), "ge", ".Lr5p_b1pc"], __th_30);
    let __th_32 = cons(vec![sym("sub-r"), 12, 31, 12], __th_31);
    let __th_33 = cons(vec![sym("lbl"), ".Lr5p_b1pc"], __th_32);
    let __th_34 = cons(vec![sym("mov-rr"), 13, 6], __th_33);
    let __th_35 = cons(vec![sym("cmp-r"), 11, 10], __th_34);
    let __th_36 = cons(vec![sym("bcond"), "ge", ".Lr5p_b1nb"], __th_35);
    let __th_37 = cons(vec![sym("mov-rr"), 10, 11], __th_36);
    let __th_38 = cons(vec![sym("mov-rr"), 13, 9], __th_37);
    let __th_39 = cons(vec![sym("lbl"), ".Lr5p_b1nb"], __th_38);
    let __th_40 = cons(vec![sym("cmp-r"), 12, 10], __th_39);
    let __th_41 = cons(vec![sym("bcond"), "ge", ".Lr5p_b1nc"], __th_40);
    let __th_42 = cons(vec![sym("mov-rr"), 13, 7], __th_41);
    let __th_43 = cons(vec![sym("lbl"), ".Lr5p_b1nc"], __th_42);
    let __th_44 = cons(vec![sym("ldr-b"), 14, 2, 0], __th_43);
    let __th_45 = cons(vec![sym("add-r"), 13, 13, 14], __th_44);
    let __th_46 = cons(vec![sym("ubfm"), 6, 13, 0, 7], __th_45);
    let __th_47 = cons(vec![sym("str-b"), 6, 1, 0], __th_46);
    let __th_48 = cons(vec![sym("mov-rr"), 7, 9], __th_47);
    let __th_49 = cons(vec![sym("add-i"), 1, 1, 1], __th_48);
    let __th_50 = cons(vec![sym("add-i"), 2, 2, 1], __th_49);
    let __th_51 = cons(vec![sym("add-i"), 3, 3, 1], __th_50);
    let __th_52 = cons(vec![sym("sub-i"), 8, 8, 1], __th_51);
    let __th_53 = cons(vec![sym("cbnz"), 8, ".Lr5p_b1plp"], __th_52);
    let __th_54 = cons(vec![sym("mov-rr"), 0, 4], __th_53);
    let __th_55 = cons(vec![sym("b"), ".Lr5p_ret"], __th_54);
    let __th_56 = cons(vec![sym("lbl"), ".Lr5p_b1sub"], __th_55);
    let __th_57 = cons(vec![sym("movz"), 6, 0, 0], __th_56);
    let __th_58 = cons(vec![sym("mov-rr"), 7, 4], __th_57);
    let __th_59 = cons(vec![sym("lbl"), ".Lr5p_b1slp"], __th_58);
    let __th_60 = cons(vec![sym("ldr-b"), 8, 2, 0], __th_59);
    let __th_61 = cons(vec![sym("add-r"), 6, 6, 8], __th_60);
    let __th_62 = cons(vec![sym("ubfm"), 6, 6, 0, 7], __th_61);
    let __th_63 = cons(vec![sym("str-b"), 6, 1, 0], __th_62);
    let __th_64 = cons(vec![sym("add-i"), 1, 1, 1], __th_63);
    let __th_65 = cons(vec![sym("add-i"), 2, 2, 1], __th_64);
    let __th_66 = cons(vec![sym("sub-i"), 7, 7, 1], __th_65);
    let __th_67 = cons(vec![sym("cbnz"), 7, ".Lr5p_b1slp"], __th_66);
    let __th_68 = cons(vec![sym("mov-rr"), 0, 4], __th_67);
    let __th_69 = cons(vec![sym("b"), ".Lr5p_ret"], __th_68);
    let __th_70 = cons(vec![sym("lbl"), ".Lr5p_b1avg"], __th_69);
    let __th_71 = cons(vec![sym("movz"), 6, 0, 0], __th_70);
    let __th_72 = cons(vec![sym("mov-rr"), 7, 4], __th_71);
    let __th_73 = cons(vec![sym("lbl"), ".Lr5p_b1alp"], __th_72);
    let __th_74 = cons(vec![sym("ldr-b"), 8, 2, 0], __th_73);
    let __th_75 = cons(vec![sym("ldr-b"), 9, 3, 0], __th_74);
    let __th_76 = cons(vec![sym("add-r"), 6, 6, 9], __th_75);
    let __th_77 = cons(vec![sym("ubfm"), 6, 6, 1, 63], __th_76);
    let __th_78 = cons(vec![sym("add-r"), 6, 6, 8], __th_77);
    let __th_79 = cons(vec![sym("ubfm"), 6, 6, 0, 7], __th_78);
    let __th_80 = cons(vec![sym("str-b"), 6, 1, 0], __th_79);
    let __th_81 = cons(vec![sym("add-i"), 1, 1, 1], __th_80);
    let __th_82 = cons(vec![sym("add-i"), 2, 2, 1], __th_81);
    let __th_83 = cons(vec![sym("add-i"), 3, 3, 1], __th_82);
    let __th_84 = cons(vec![sym("sub-i"), 7, 7, 1], __th_83);
    let __th_85 = cons(vec![sym("cbnz"), 7, ".Lr5p_b1alp"], __th_84);
    let __th_86 = cons(vec![sym("mov-rr"), 0, 4], __th_85);
    let __th_87 = cons(vec![sym("b"), ".Lr5p_ret"], __th_86);
    let __th_88 = cons(vec![sym("lbl"), ".Lr5p_b1favg"], __th_87);
    let __th_89 = cons(vec![sym("movz"), 6, 0, 0], __th_88);
    let __th_90 = cons(vec![sym("mov-rr"), 7, 4], __th_89);
    let __th_91 = cons(vec![sym("lbl"), ".Lr5p_b1flp"], __th_90);
    let __th_92 = cons(vec![sym("ldr-b"), 8, 2, 0], __th_91);
    let __th_93 = cons(vec![sym("ubfm"), 6, 6, 1, 63], __th_92);
    let __th_94 = cons(vec![sym("add-r"), 6, 6, 8], __th_93);
    let __th_95 = cons(vec![sym("ubfm"), 6, 6, 0, 7], __th_94);
    let __th_96 = cons(vec![sym("str-b"), 6, 1, 0], __th_95);
    let __th_97 = cons(vec![sym("add-i"), 1, 1, 1], __th_96);
    let __th_98 = cons(vec![sym("add-i"), 2, 2, 1], __th_97);
    let __th_99 = cons(vec![sym("sub-i"), 7, 7, 1], __th_98);
    let __th_100 = cons(vec![sym("cbnz"), 7, ".Lr5p_b1flp"], __th_99);
    let __th_101 = cons(vec![sym("mov-rr"), 0, 4], __th_100);
    cons(vec![sym("b"), ".Lr5p_ret"], __th_101)
}

/// Emit `rt_r5_png_unfilter_hw(x0=fbm, x1=dp, x2=rp, x3=pp, x4=rb) -> x0=done`.
/// NEON Up (16B/iter across all bpp), bpp=1 tight loops, and bpp in {2, 3, 4} Sub/Avg/FirstAvg/Paeth.
// local
fn xa_r5a_png_unfilter_ir(lbl: Val) -> Val {
    reverse(
        {
            let __th_1 = vec![vec![sym("lbl"), lbl]];
            let __th_2 = cons(vec![sym("ubfm"), 5, 0, 4, 7], __th_1);
            let __th_3 = cons(vec![sym("ubfm"), 0, 0, 0, 3], __th_2);
            let __th_4 = cons(vec![sym("cmp-i"), 0, 2], __th_3);
            let __th_5 = cons(vec![sym("bcond"), "eq", ".Lr5p_up"], __th_4);
            let __th_6 = cons(vec![sym("cmp-i"), 5, 1], __th_5);
            let __th_7 = cons(vec![sym("bcond"), "eq", ".Lr5p_b1"], __th_6);
            let __th_8 = cons(vec![sym("cmp-i"), 4, 4], __th_7);
            let __th_9 = cons(vec![sym("bcond"), "lo", ".Lr5p_zero"], __th_8);
            let __th_10 = cons(vec![sym("cmp-i"), 5, 2], __th_9);
            let __th_11 = cons(vec![sym("bcond"), "eq", ".Lr5p_ok"], __th_10);
            let __th_12 = cons(vec![sym("cmp-i"), 5, 3], __th_11);
            let __th_13 = cons(vec![sym("bcond"), "eq", ".Lr5p_ok"], __th_12);
            let __th_14 = cons(vec![sym("cmp-i"), 5, 4], __th_13);
            let __th_15 = cons(vec![sym("bcond"), "ne", ".Lr5p_zero"], __th_14);
            let __th_16 = cons(vec![sym("lbl"), ".Lr5p_ok"], __th_15);
            let __th_17 = cons(vec![sym("cmp-i"), 0, 4], __th_16);
            let __th_18 = cons(vec![sym("bcond"), "eq", ".Lr5p_paeth"], __th_17);
            let __th_19 = cons(vec![sym("cmp-i"), 0, 1], __th_18);
            let __th_20 = cons(vec![sym("bcond"), "eq", ".Lr5p_sub"], __th_19);
            let __th_21 = cons(vec![sym("cmp-i"), 0, 6], __th_20);
            let __th_22 = cons(vec![sym("bcond"), "eq", ".Lr5p_sub"], __th_21);
            let __th_23 = cons(vec![sym("cmp-i"), 0, 3], __th_22);
            let __th_24 = cons(vec![sym("bcond"), "eq", ".Lr5p_avg"], __th_23);
            let __th_25 = cons(vec![sym("cmp-i"), 0, 5], __th_24);
            let __th_26 = cons(vec![sym("bcond"), "eq", ".Lr5p_favg"], __th_25);
            let __th_27 = cons(vec![sym("b"), ".Lr5p_zero"], __th_26);
            let __th_28 = cons(vec![sym("lbl"), ".Lr5p_up"], __th_27);
            let __th_29 = cons(vec![sym("cmp-i"), 4, 16], __th_28);
            let __th_30 = cons(vec![sym("bcond"), "lo", ".Lr5p_zero"], __th_29);
            let __th_31 = cons(vec![sym("ubfm"), 6, 4, 4, 63], __th_30);
            let __th_32 = cons(vec![sym("ubfm"), 6, 6, 60, 59], __th_31);
            let __th_33 = cons(vec![sym("mov-rr"), 0, 6], __th_32);
            let __th_34 = cons(vec![sym("lbl"), ".Lr5p_uplp"], __th_33);
            let __th_35 = cons(xa_r5a_r2(1019282432, 0, 2), __th_34);
            let __th_36 = cons(xa_r5a_r2(1019282432, 1, 3), __th_35);
            let __th_37 = cons(vec![sym("v-add"), sym("b16"), 0, 0, 1], __th_36);
            let __th_38 = cons(xa_r5a_r2(1015088128, 0, 1), __th_37);
            let __th_39 = cons(vec![sym("sub-i"), 6, 6, 16], __th_38);
            let __th_40 = cons(vec![sym("cbnz"), 6, ".Lr5p_uplp"], __th_39);
            let __th_41 = cons(vec![sym("b"), ".Lr5p_ret"], __th_40);
            let __th_42 = cons(vec![sym("lbl"), ".Lr5p_sub"], __th_41);
            let __th_43 = cons(vec![sym("v-movi0"), 0], __th_42);
            let __th_44 = cons(vec![sym("movz"), 6, 0, 0], __th_43);
            let __th_45 = cons(vec![sym("lbl"), ".Lr5p_sublp"], __th_44);
            let __th_46 = cons(xa_r5a_r2(3175088128, 1, 2), __th_45);
            let __th_47 = cons(vec![sym("v-add"), sym("b16"), 0, 0, 1], __th_46);
            let __th_48 = cons(vec![sym("v-umov-s"), 12, 0, 0], __th_47);
            let __th_49 = xa_r5a_png_st_px(".Lr5p_sub4", ".Lr5p_subn", ".Lr5p_sublp", __th_48);
            let __th_50 = cons(vec![sym("mov-rr"), 0, 6], __th_49);
            let __th_51 = cons(vec![sym("b"), ".Lr5p_ret"], __th_50);
            let __th_52 = cons(vec![sym("lbl"), ".Lr5p_avg"], __th_51);
            let __th_53 = cons(vec![sym("v-movi0"), 0], __th_52);
            let __th_54 = cons(vec![sym("movz"), 6, 0, 0], __th_53);
            let __th_55 = cons(vec![sym("lbl"), ".Lr5p_avglp"], __th_54);
            let __th_56 = cons(xa_r5a_r2(3175088128, 1, 2), __th_55);
            let __th_57 = cons(xa_r5a_r2(3175088128, 2, 3), __th_56);
            let __th_58 = cons(xa_r5a_r3(1847591936, 0, 0, 2), __th_57);
            let __th_59 = cons(vec![sym("v-add"), sym("b16"), 0, 0, 1], __th_58);
            let __th_60 = cons(vec![sym("v-umov-s"), 12, 0, 0], __th_59);
            let __th_61 = xa_r5a_png_st_px(".Lr5p_avg4", ".Lr5p_avgn", ".Lr5p_avglp", __th_60);
            let __th_62 = cons(vec![sym("mov-rr"), 0, 6], __th_61);
            let __th_63 = cons(vec![sym("b"), ".Lr5p_ret"], __th_62);
            let __th_64 = cons(vec![sym("lbl"), ".Lr5p_favg"], __th_63);
            let __th_65 = cons(vec![sym("v-movi0"), 0], __th_64);
            let __th_66 = cons(vec![sym("v-movi0"), 2], __th_65);
            let __th_67 = cons(vec![sym("movz"), 6, 0, 0], __th_66);
            let __th_68 = cons(vec![sym("lbl"), ".Lr5p_favglp"], __th_67);
            let __th_69 = cons(xa_r5a_r2(3175088128, 1, 2), __th_68);
            let __th_70 = cons(xa_r5a_r3(1847591936, 0, 0, 2), __th_69);
            let __th_71 = cons(vec![sym("v-add"), sym("b16"), 0, 0, 1], __th_70);
            let __th_72 = cons(vec![sym("v-umov-s"), 12, 0, 0], __th_71);
            let __th_73 = xa_r5a_png_st_px(".Lr5p_favg4", ".Lr5p_favgn", ".Lr5p_favglp", __th_72);
            let __th_74 = cons(vec![sym("mov-rr"), 0, 6], __th_73);
            let __th_75 = cons(vec![sym("b"), ".Lr5p_ret"], __th_74);
            let __th_76 = cons(vec![sym("lbl"), ".Lr5p_paeth"], __th_75);
            let __th_77 = cons(vec![sym("v-movi0"), 0], __th_76);
            let __th_78 = cons(vec![sym("v-movi0"), 1], __th_77);
            let __th_79 = cons(vec![sym("movz"), 6, 0, 0], __th_78);
            let __th_80 = cons(vec![sym("lbl"), ".Lr5p_plp"], __th_79);
            let __th_81 = cons(xa_r5a_r2(3175088128, 2, 2), __th_80);
            let __th_82 = cons(xa_r5a_r2(3175088128, 3, 3), __th_81);
            let __th_83 = cons(xa_r5a_r2(789095424, 16, 2), __th_82);
            let __th_84 = cons(xa_r5a_r2(789095424, 17, 3), __th_83);
            let __th_85 = cons(vec![sym("v-sub"), sym("h8"), 4, 17, 1], __th_84);
            let __th_86 = cons(vec![sym("v-sub"), sym("h8"), 5, 0, 1], __th_85);
            let __th_87 = cons(vec![sym("v-add"), sym("h8"), 6, 4, 5], __th_86);
            let __th_88 = cons(xa_r5a_r2(1314961408, 4, 4), __th_87);
            let __th_89 = cons(xa_r5a_r2(1314961408, 5, 5), __th_88);
            let __th_90 = cons(xa_r5a_r2(1314961408, 6, 6), __th_89);
            let __th_91 = cons(vec![sym("v-smin"), sym("h8"), 7, 4, 5], __th_90);
            let __th_92 = cons(vec![sym("v-smin"), sym("h8"), 7, 7, 6], __th_91);
            let __th_93 = cons(vec![sym("v-cmeq"), sym("h8"), 18, 4, 7], __th_92);
            let __th_94 = cons(vec![sym("v-cmeq"), sym("h8"), 19, 5, 7], __th_93);
            let __th_95 = cons(vec![sym("v-bsl"), sym("b16"), 19, 17, 1], __th_94);
            let __th_96 = cons(vec![sym("v-bsl"), sym("b16"), 18, 0, 19], __th_95);
            let __th_97 = cons(vec![sym("v-add"), sym("h8"), 18, 16, 18], __th_96);
            let __th_98 = cons(xa_r5a_r2(237053952, 20, 18), __th_97);
            let __th_99 = cons(xa_r5a_r2(789095424, 0, 20), __th_98);
            let __th_100 = cons(vec![sym("v-mov"), 1, 17], __th_99);
            let __th_101 = cons(vec![sym("v-umov-s"), 12, 20, 0], __th_100);
            let __th_102 = xa_r5a_png_st_px(".Lr5p_p4", ".Lr5p_pn", ".Lr5p_plp", __th_101);
            let __th_103 = cons(vec![sym("mov-rr"), 0, 6], __th_102);
            let __th_104 = cons(vec![sym("b"), ".Lr5p_ret"], __th_103);
            let __th_105 = xa_r5a_png_bpp1_onto(__th_104);
            let __th_106 = cons(vec![sym("lbl"), ".Lr5p_zero"], __th_105);
            let __th_107 = cons(vec![sym("movz"), 0, 0, 0], __th_106);
            let __th_108 = cons(vec![sym("lbl"), ".Lr5p_ret"], __th_107);
            let __th_109 = cons(vec![sym("str-x"), 31, 28, 224], __th_108);
            cons(vec![sym("ret")], __th_109)
        }
    )
}

/// Emit NEON VP8L remaining serial modes 5, 6, 10 (uhadd) and 12, 13 (uxtl + sqxtun exact clamp).
// local
fn xa_r5a_vp8l_ext_onto(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("lbl"), ".Lr5v_m5"], __th_1);
    let __th_3 = cons(vec![sym("mov-rr"), 0, 3], __th_2);
    let __th_4 = cons(vec![sym("sub-i"), 8, 1, 4], __th_3);
    let __th_5 = cons(xa_r5a_r2(3175088128, 0, 8), __th_4);
    let __th_6 = cons(vec![sym("lbl"), ".Lr5v_m5lp"], __th_5);
    let __th_7 = cons(vec![sym("add-i"), 8, 2, 8], __th_6);
    let __th_8 = cons(xa_r5a_r2(3175088128, 1, 8), __th_7);
    let __th_9 = cons(vec![sym("add-i"), 8, 2, 4], __th_8);
    let __th_10 = cons(xa_r5a_r2(3175088128, 2, 8), __th_9);
    let __th_11 = cons(xa_r5a_r2(3175088128, 3, 1), __th_10);
    let __th_12 = cons(xa_r5a_r3(1847591936, 0, 0, 1), __th_11);
    let __th_13 = cons(xa_r5a_r3(1847591936, 0, 0, 2), __th_12);
    let __th_14 = cons(vec![sym("v-add"), sym("b16"), 0, 0, 3], __th_13);
    let __th_15 = cons(xa_r5a_r2(3170893824, 0, 1), __th_14);
    let __th_16 = cons(vec![sym("add-i"), 1, 1, 4], __th_15);
    let __th_17 = cons(vec![sym("add-i"), 2, 2, 4], __th_16);
    let __th_18 = cons(vec![sym("sub-i"), 3, 3, 1], __th_17);
    let __th_19 = cons(vec![sym("cbnz"), 3, ".Lr5v_m5lp"], __th_18);
    let __th_20 = cons(vec![sym("b"), ".Lr5v_ret"], __th_19);
    let __th_21 = cons(vec![sym("lbl"), ".Lr5v_m6"], __th_20);
    let __th_22 = cons(vec![sym("mov-rr"), 0, 3], __th_21);
    let __th_23 = cons(vec![sym("sub-i"), 8, 1, 4], __th_22);
    let __th_24 = cons(xa_r5a_r2(3175088128, 0, 8), __th_23);
    let __th_25 = cons(vec![sym("lbl"), ".Lr5v_m6lp"], __th_24);
    let __th_26 = cons(xa_r5a_r2(3175088128, 1, 2), __th_25);
    let __th_27 = cons(xa_r5a_r2(3175088128, 3, 1), __th_26);
    let __th_28 = cons(xa_r5a_r3(1847591936, 0, 0, 1), __th_27);
    let __th_29 = cons(vec![sym("v-add"), sym("b16"), 0, 0, 3], __th_28);
    let __th_30 = cons(xa_r5a_r2(3170893824, 0, 1), __th_29);
    let __th_31 = cons(vec![sym("add-i"), 1, 1, 4], __th_30);
    let __th_32 = cons(vec![sym("add-i"), 2, 2, 4], __th_31);
    let __th_33 = cons(vec![sym("sub-i"), 3, 3, 1], __th_32);
    let __th_34 = cons(vec![sym("cbnz"), 3, ".Lr5v_m6lp"], __th_33);
    let __th_35 = cons(vec![sym("b"), ".Lr5v_ret"], __th_34);
    let __th_36 = cons(vec![sym("lbl"), ".Lr5v_m10"], __th_35);
    let __th_37 = cons(vec![sym("mov-rr"), 0, 3], __th_36);
    let __th_38 = cons(vec![sym("sub-i"), 8, 1, 4], __th_37);
    let __th_39 = cons(xa_r5a_r2(3175088128, 0, 8), __th_38);
    let __th_40 = cons(vec![sym("lbl"), ".Lr5v_m10lp"], __th_39);
    let __th_41 = cons(xa_r5a_r2(3175088128, 1, 2), __th_40);
    let __th_42 = cons(vec![sym("add-i"), 8, 2, 4], __th_41);
    let __th_43 = cons(xa_r5a_r2(3175088128, 2, 8), __th_42);
    let __th_44 = cons(vec![sym("add-i"), 8, 2, 8], __th_43);
    let __th_45 = cons(xa_r5a_r2(3175088128, 4, 8), __th_44);
    let __th_46 = cons(xa_r5a_r2(3175088128, 3, 1), __th_45);
    let __th_47 = cons(xa_r5a_r3(1847591936, 0, 0, 1), __th_46);
    let __th_48 = cons(xa_r5a_r3(1847591936, 2, 2, 4), __th_47);
    let __th_49 = cons(xa_r5a_r3(1847591936, 0, 0, 2), __th_48);
    let __th_50 = cons(vec![sym("v-add"), sym("b16"), 0, 0, 3], __th_49);
    let __th_51 = cons(xa_r5a_r2(3170893824, 0, 1), __th_50);
    let __th_52 = cons(vec![sym("add-i"), 1, 1, 4], __th_51);
    let __th_53 = cons(vec![sym("add-i"), 2, 2, 4], __th_52);
    let __th_54 = cons(vec![sym("sub-i"), 3, 3, 1], __th_53);
    let __th_55 = cons(vec![sym("cbnz"), 3, ".Lr5v_m10lp"], __th_54);
    let __th_56 = cons(vec![sym("b"), ".Lr5v_ret"], __th_55);
    let __th_57 = cons(vec![sym("lbl"), ".Lr5v_m12"], __th_56);
    let __th_58 = cons(vec![sym("mov-rr"), 0, 3], __th_57);
    let __th_59 = cons(vec![sym("sub-i"), 8, 1, 4], __th_58);
    let __th_60 = cons(xa_r5a_r2(3175088128, 0, 8), __th_59);
    let __th_61 = cons(vec![sym("lbl"), ".Lr5v_m12lp"], __th_60);
    let __th_62 = cons(xa_r5a_r2(3175088128, 1, 2), __th_61);
    let __th_63 = cons(vec![sym("add-i"), 8, 2, 4], __th_62);
    let __th_64 = cons(xa_r5a_r2(3175088128, 2, 8), __th_63);
    let __th_65 = cons(xa_r5a_r2(3175088128, 3, 1), __th_64);
    let __th_66 = cons(xa_r5a_r2(789095424, 0, 0), __th_65);
    let __th_67 = cons(xa_r5a_r2(789095424, 1, 1), __th_66);
    let __th_68 = cons(xa_r5a_r2(789095424, 2, 2), __th_67);
    let __th_69 = cons(vec![sym("v-add"), sym("h8"), 0, 0, 2], __th_68);
    let __th_70 = cons(vec![sym("v-sub"), sym("h8"), 0, 0, 1], __th_69);
    let __th_71 = cons(xa_r5a_r2(773924864, 0, 0), __th_70);
    let __th_72 = cons(vec![sym("v-add"), sym("b16"), 0, 0, 3], __th_71);
    let __th_73 = cons(xa_r5a_r2(3170893824, 0, 1), __th_72);
    let __th_74 = cons(vec![sym("add-i"), 1, 1, 4], __th_73);
    let __th_75 = cons(vec![sym("add-i"), 2, 2, 4], __th_74);
    let __th_76 = cons(vec![sym("sub-i"), 3, 3, 1], __th_75);
    let __th_77 = cons(vec![sym("cbnz"), 3, ".Lr5v_m12lp"], __th_76);
    let __th_78 = cons(vec![sym("b"), ".Lr5v_ret"], __th_77);
    let __th_79 = cons(vec![sym("lbl"), ".Lr5v_m13"], __th_78);
    let __th_80 = cons(vec![sym("mov-rr"), 0, 3], __th_79);
    let __th_81 = cons(vec![sym("sub-i"), 8, 1, 4], __th_80);
    let __th_82 = cons(xa_r5a_r2(3175088128, 0, 8), __th_81);
    let __th_83 = cons(vec![sym("lbl"), ".Lr5v_m13lp"], __th_82);
    let __th_84 = cons(xa_r5a_r2(3175088128, 1, 2), __th_83);
    let __th_85 = cons(vec![sym("add-i"), 8, 2, 4], __th_84);
    let __th_86 = cons(xa_r5a_r2(3175088128, 2, 8), __th_85);
    let __th_87 = cons(xa_r5a_r2(3175088128, 3, 1), __th_86);
    let __th_88 = cons(xa_r5a_r3(1847591936, 0, 0, 2), __th_87);
    let __th_89 = cons(xa_r5a_r2(789095424, 0, 0), __th_88);
    let __th_90 = cons(xa_r5a_r2(789095424, 1, 1), __th_89);
    let __th_91 = cons(vec![sym("v-sub"), sym("h8"), 4, 0, 1], __th_90);
    let __th_92 = cons(vec![sym("v-ushr"), sym("h8"), 5, 4, 15], __th_91);
    let __th_93 = cons(vec![sym("v-add"), sym("h8"), 4, 4, 5], __th_92);
    let __th_94 = cons(vec![sym("v-sshr"), sym("h8"), 4, 4, 1], __th_93);
    let __th_95 = cons(vec![sym("v-add"), sym("h8"), 0, 0, 4], __th_94);
    let __th_96 = cons(xa_r5a_r2(773924864, 0, 0), __th_95);
    let __th_97 = cons(vec![sym("v-add"), sym("b16"), 0, 0, 3], __th_96);
    let __th_98 = cons(xa_r5a_r2(3170893824, 0, 1), __th_97);
    let __th_99 = cons(vec![sym("add-i"), 1, 1, 4], __th_98);
    let __th_100 = cons(vec![sym("add-i"), 2, 2, 4], __th_99);
    let __th_101 = cons(vec![sym("sub-i"), 3, 3, 1], __th_100);
    let __th_102 = cons(vec![sym("cbnz"), 3, ".Lr5v_m13lp"], __th_101);
    cons(vec![sym("b"), ".Lr5v_ret"], __th_102)
}

/// Emit `rt_r5_vp8l_xform_hw(x0=opm, x1=dp, x2=pp, x3=px) -> x0=done`.
/// NEON op 0 (SubtractGreen), parallel ops 2/3/4/8/9 (4px/iter), and ALL serial ops 1,5,6,7,10,11,12,13.
// local
fn xa_r5a_vp8l_xform_ir(lbl: Val) -> Val {
    let a0 = {
        let __th_1 = vec![vec![sym("lbl"), lbl]];
        cons(vec![sym("sub-i"), 31, 31, 16], __th_1)
    };
    reverse(
        {
            let __th_1 = a0;
            let __th_2 = cons(vec![sym("ubfm"), 0, 0, 0, 7], __th_1);
            let __th_3 = cons(vec![sym("cmp-i"), 0, 0], __th_2);
            let __th_4 = cons(vec![sym("bcond"), "eq", ".Lr5v_g"], __th_3);
            let __th_5 = cons(vec![sym("cmp-i"), 0, 14], __th_4);
            let __th_6 = cons(vec![sym("bcond"), "eq", ".Lr5v_cc"], __th_5);
            let __th_7 = cons(vec![sym("cmp-i"), 0, 11], __th_6);
            let __th_8 = cons(vec![sym("bcond"), "eq", ".Lr5v_m11"], __th_7);
            let __th_9 = cons(vec![sym("cmp-i"), 0, 1], __th_8);
            let __th_10 = cons(vec![sym("bcond"), "eq", ".Lr5v_m1"], __th_9);
            let __th_11 = cons(vec![sym("cmp-i"), 0, 7], __th_10);
            let __th_12 = cons(vec![sym("bcond"), "eq", ".Lr5v_m7"], __th_11);
            let __th_13 = cons(vec![sym("cmp-i"), 0, 5], __th_12);
            let __th_14 = cons(vec![sym("bcond"), "eq", ".Lr5v_m5"], __th_13);
            let __th_15 = cons(vec![sym("cmp-i"), 0, 6], __th_14);
            let __th_16 = cons(vec![sym("bcond"), "eq", ".Lr5v_m6"], __th_15);
            let __th_17 = cons(vec![sym("cmp-i"), 0, 10], __th_16);
            let __th_18 = cons(vec![sym("bcond"), "eq", ".Lr5v_m10"], __th_17);
            let __th_19 = cons(vec![sym("cmp-i"), 0, 12], __th_18);
            let __th_20 = cons(vec![sym("bcond"), "eq", ".Lr5v_m12"], __th_19);
            let __th_21 = cons(vec![sym("cmp-i"), 0, 13], __th_20);
            let __th_22 = cons(vec![sym("bcond"), "eq", ".Lr5v_m13"], __th_21);
            let __th_23 = cons(vec![sym("cmp-i"), 0, 2], __th_22);
            let __th_24 = cons(vec![sym("bcond"), "eq", ".Lr5v_m2"], __th_23);
            let __th_25 = cons(vec![sym("cmp-i"), 0, 3], __th_24);
            let __th_26 = cons(vec![sym("bcond"), "eq", ".Lr5v_m3"], __th_25);
            let __th_27 = cons(vec![sym("cmp-i"), 0, 4], __th_26);
            let __th_28 = cons(vec![sym("bcond"), "eq", ".Lr5v_vec"], __th_27);
            let __th_29 = cons(vec![sym("cmp-i"), 0, 8], __th_28);
            let __th_30 = cons(vec![sym("bcond"), "eq", ".Lr5v_avg"], __th_29);
            let __th_31 = cons(vec![sym("cmp-i"), 0, 9], __th_30);
            let __th_32 = cons(vec![sym("bcond"), "eq", ".Lr5v_m9"], __th_31);
            let __th_33 = cons(vec![sym("b"), ".Lr5v_zero"], __th_32);
            let __th_34 = cons(vec![sym("lbl"), ".Lr5v_m2"], __th_33);
            let __th_35 = cons(vec![sym("add-i"), 2, 2, 4], __th_34);
            let __th_36 = cons(vec![sym("b"), ".Lr5v_vec"], __th_35);
            let __th_37 = cons(vec![sym("lbl"), ".Lr5v_m3"], __th_36);
            let __th_38 = cons(vec![sym("add-i"), 2, 2, 8], __th_37);
            let __th_39 = cons(vec![sym("b"), ".Lr5v_vec"], __th_38);
            let __th_40 = cons(vec![sym("lbl"), ".Lr5v_m9"], __th_39);
            let __th_41 = cons(vec![sym("add-i"), 2, 2, 4], __th_40);
            let __th_42 = cons(vec![sym("b"), ".Lr5v_avg"], __th_41);
            let __th_43 = cons(vec![sym("lbl"), ".Lr5v_g"], __th_42);
            let __th_44 = cons(vec![sym("cmp-i"), 3, 4], __th_43);
            let __th_45 = cons(vec![sym("bcond"), "lo", ".Lr5v_zero"], __th_44);
            let __th_46 = cons(vec![sym("movz"), 5, 65281, 0], __th_45);
            let __th_47 = cons(vec![sym("movk"), 5, 65281, 1], __th_46);
            let __th_48 = cons(vec![sym("movk"), 5, 65285, 2], __th_47);
            let __th_49 = cons(vec![sym("movk"), 5, 65285, 3], __th_48);
            let __th_50 = cons(vec![sym("movz"), 6, 65289, 0], __th_49);
            let __th_51 = cons(vec![sym("movk"), 6, 65289, 1], __th_50);
            let __th_52 = cons(vec![sym("movk"), 6, 65293, 2], __th_51);
            let __th_53 = cons(vec![sym("movk"), 6, 65293, 3], __th_52);
            let __th_54 = cons(vec![sym("str-x"), 5, 31, 0], __th_53);
            let __th_55 = cons(vec![sym("str-x"), 6, 31, 8], __th_54);
            let __th_56 = cons(vec![sym("ldr-q"), 2, 31, 0], __th_55);
            let __th_57 = cons(vec![sym("ubfm"), 7, 3, 2, 63], __th_56);
            let __th_58 = cons(vec![sym("ubfm"), 7, 7, 62, 61], __th_57);
            let __th_59 = cons(vec![sym("mov-rr"), 0, 7], __th_58);
            let __th_60 = cons(vec![sym("lbl"), ".Lr5v_glp"], __th_59);
            let __th_61 = cons(vec![sym("ldr-q"), 0, 1, 0], __th_60);
            let __th_62 = cons(xa_r5a_r3(1308622848, 1, 0, 2), __th_61);
            let __th_63 = cons(vec![sym("v-add"), sym("b16"), 0, 0, 1], __th_62);
            let __th_64 = cons(xa_r5a_r2(1015088128, 0, 1), __th_63);
            let __th_65 = cons(vec![sym("sub-i"), 7, 7, 4], __th_64);
            let __th_66 = cons(vec![sym("cbnz"), 7, ".Lr5v_glp"], __th_65);
            let __th_67 = cons(vec![sym("b"), ".Lr5v_ret"], __th_66);
            let __th_68 = cons(vec![sym("lbl"), ".Lr5v_cc"], __th_67);
            let __th_69 = cons(vec![sym("cmp-i"), 3, 4], __th_68);
            let __th_70 = cons(vec![sym("bcond"), "lo", ".Lr5v_zero"], __th_69);
            let __th_71 = cons(vec![sym("ldr-b"), 5, 2, 0], __th_70);
            let __th_72 = cons(vec![sym("sbfm"), 5, 5, 0, 7], __th_71);
            let __th_73 = cons(vec![sym("ubfm"), 5, 5, 0, 15], __th_72);
            let __th_74 = cons(xa_r5a_r2(1308888064, 3, 5), __th_73);
            let __th_75 = cons(vec![sym("ldr-b"), 5, 2, 1], __th_74);
            let __th_76 = cons(vec![sym("sbfm"), 5, 5, 0, 7], __th_75);
            let __th_77 = cons(vec![sym("ubfm"), 5, 5, 0, 15], __th_76);
            let __th_78 = cons(xa_r5a_r2(1308888064, 4, 5), __th_77);
            let __th_79 = cons(vec![sym("ldr-b"), 5, 2, 2], __th_78);
            let __th_80 = cons(vec![sym("sbfm"), 5, 5, 0, 7], __th_79);
            let __th_81 = cons(vec![sym("ubfm"), 5, 5, 0, 15], __th_80);
            let __th_82 = cons(xa_r5a_r2(1308888064, 5, 5), __th_81);
            let __th_83 = cons(vec![sym("movz"), 5, 255, 1], __th_82);
            let __th_84 = cons(xa_r5a_r2(1308888064, 6, 5), __th_83);
            let __th_85 = cons(vec![sym("movz"), 5, 255, 0], __th_84);
            let __th_86 = cons(xa_r5a_r2(1308888064, 7, 5), __th_85);
            let __th_87 = cons(vec![sym("ubfm"), 7, 3, 2, 63], __th_86);
            let __th_88 = cons(vec![sym("ubfm"), 7, 7, 62, 61], __th_87);
            let __th_89 = cons(vec![sym("mov-rr"), 0, 7], __th_88);
            let __th_90 = cons(vec![sym("lbl"), ".Lr5v_cclp"], __th_89);
            let __th_91 = cons(vec![sym("ldr-q"), 0, 1, 0], __th_90);
            let __th_92 = cons(xa_r5a_r2(1326973952, 1, 0), __th_91);
            let __th_93 = cons(xa_r5a_r3(1314954240, 2, 1, 3), __th_92);
            let __th_94 = cons(xa_r5a_r2(1327170560, 2, 2), __th_93);
            let __th_95 = cons(xa_r5a_r2(1328567296, 2, 2), __th_94);
            let __th_96 = cons(xa_r5a_r3(1310727168, 2, 2, 6), __th_95);
            let __th_97 = cons(vec![sym("v-add"), sym("b16"), 0, 0, 2], __th_96);
            let __th_98 = cons(xa_r5a_r3(1314954240, 1, 1, 4), __th_97);
            let __th_99 = cons(xa_r5a_r2(1327170560, 1, 1), __th_98);
            let __th_100 = cons(xa_r5a_r2(1326994432, 2, 0), __th_99);
            let __th_101 = cons(xa_r5a_r2(1326973952, 2, 2), __th_100);
            let __th_102 = cons(xa_r5a_r2(1865417728, 2, 2), __th_101);
            let __th_103 = cons(xa_r5a_r3(1314954240, 2, 2, 5), __th_102);
            let __th_104 = cons(xa_r5a_r2(1327170560, 2, 2), __th_103);
            let __th_105 = cons(xa_r5a_r3(1314948096, 1, 1, 2), __th_104);
            let __th_106 = cons(xa_r5a_r3(1310727168, 1, 1, 7), __th_105);
            let __th_107 = cons(vec![sym("v-add"), sym("b16"), 0, 0, 1], __th_106);
            let __th_108 = cons(xa_r5a_r2(1015088128, 0, 1), __th_107);
            let __th_109 = cons(vec![sym("sub-i"), 7, 7, 4], __th_108);
            let __th_110 = cons(vec![sym("cbnz"), 7, ".Lr5v_cclp"], __th_109);
            let __th_111 = cons(vec![sym("b"), ".Lr5v_ret"], __th_110);
            let __th_112 = cons(vec![sym("lbl"), ".Lr5v_vec"], __th_111);
            let __th_113 = cons(vec![sym("cmp-i"), 3, 4], __th_112);
            let __th_114 = cons(vec![sym("bcond"), "lo", ".Lr5v_zero"], __th_113);
            let __th_115 = cons(vec![sym("ubfm"), 7, 3, 2, 63], __th_114);
            let __th_116 = cons(vec![sym("ubfm"), 7, 7, 62, 61], __th_115);
            let __th_117 = cons(vec![sym("mov-rr"), 0, 7], __th_116);
            let __th_118 = cons(vec![sym("lbl"), ".Lr5v_veclp"], __th_117);
            let __th_119 = cons(vec![sym("ldr-q"), 0, 1, 0], __th_118);
            let __th_120 = cons(xa_r5a_r2(1019282432, 1, 2), __th_119);
            let __th_121 = cons(vec![sym("v-add"), sym("b16"), 0, 0, 1], __th_120);
            let __th_122 = cons(xa_r5a_r2(1015088128, 0, 1), __th_121);
            let __th_123 = cons(vec![sym("sub-i"), 7, 7, 4], __th_122);
            let __th_124 = cons(vec![sym("cbnz"), 7, ".Lr5v_veclp"], __th_123);
            let __th_125 = cons(vec![sym("b"), ".Lr5v_ret"], __th_124);
            let __th_126 = cons(vec![sym("lbl"), ".Lr5v_avg"], __th_125);
            let __th_127 = cons(vec![sym("cmp-i"), 3, 4], __th_126);
            let __th_128 = cons(vec![sym("bcond"), "lo", ".Lr5v_zero"], __th_127);
            let __th_129 = cons(vec![sym("ubfm"), 7, 3, 2, 63], __th_128);
            let __th_130 = cons(vec![sym("ubfm"), 7, 7, 62, 61], __th_129);
            let __th_131 = cons(vec![sym("mov-rr"), 0, 7], __th_130);
            let __th_132 = cons(vec![sym("lbl"), ".Lr5v_avglp"], __th_131);
            let __th_133 = cons(vec![sym("ldr-q"), 0, 1, 0], __th_132);
            let __th_134 = cons(vec![sym("ldr-q"), 1, 2, 0], __th_133);
            let __th_135 = cons(vec![sym("ldur-q"), 2, 2, 4], __th_134);
            let __th_136 = cons(xa_r5a_r3(1847591936, 1, 1, 2), __th_135);
            let __th_137 = cons(vec![sym("v-add"), sym("b16"), 0, 0, 1], __th_136);
            let __th_138 = cons(xa_r5a_r2(1015088128, 0, 1), __th_137);
            let __th_139 = cons(vec![sym("add-i"), 2, 2, 16], __th_138);
            let __th_140 = cons(vec![sym("sub-i"), 7, 7, 4], __th_139);
            let __th_141 = cons(vec![sym("cbnz"), 7, ".Lr5v_avglp"], __th_140);
            let __th_142 = cons(vec![sym("b"), ".Lr5v_ret"], __th_141);
            let __th_143 = cons(vec![sym("lbl"), ".Lr5v_m11"], __th_142);
            let __th_144 = cons(vec![sym("mov-rr"), 0, 3], __th_143);
            let __th_145 = cons(vec![sym("sub-i"), 8, 1, 4], __th_144);
            let __th_146 = cons(xa_r5a_r2(3175088128, 0, 8), __th_145);
            let __th_147 = cons(vec![sym("lbl"), ".Lr5v_m11lp"], __th_146);
            let __th_148 = cons(xa_r5a_r2(3175088128, 1, 2), __th_147);
            let __th_149 = cons(vec![sym("add-i"), 8, 2, 4], __th_148);
            let __th_150 = cons(xa_r5a_r2(3175088128, 2, 8), __th_149);
            let __th_151 = cons(xa_r5a_r2(3175088128, 3, 1), __th_150);
            let __th_152 = cons(xa_r5a_r3(1847620608, 4, 2, 1), __th_151);
            let __th_153 = cons(xa_r5a_r2(774912000, 4, 4), __th_152);
            let __th_154 = cons(vec![sym("v-umov-s"), 9, 4, 0], __th_153);
            let __th_155 = cons(xa_r5a_r3(1847620608, 5, 0, 1), __th_154);
            let __th_156 = cons(xa_r5a_r2(774912000, 5, 5), __th_155);
            let __th_157 = cons(vec![sym("v-umov-s"), 10, 5, 0], __th_156);
            let __th_158 = cons(vec![sym("cmp-r"), 9, 10], __th_157);
            let __th_159 = cons(vec![sym("bcond"), "lo", ".Lr5v_m11l"], __th_158);
            let __th_160 = cons(vec![sym("v-mov"), 0, 2], __th_159);
            let __th_161 = cons(vec![sym("lbl"), ".Lr5v_m11l"], __th_160);
            let __th_162 = cons(vec![sym("v-add"), sym("b16"), 0, 0, 3], __th_161);
            let __th_163 = cons(xa_r5a_r2(3170893824, 0, 1), __th_162);
            let __th_164 = cons(vec![sym("add-i"), 1, 1, 4], __th_163);
            let __th_165 = cons(vec![sym("add-i"), 2, 2, 4], __th_164);
            let __th_166 = cons(vec![sym("sub-i"), 3, 3, 1], __th_165);
            let __th_167 = cons(vec![sym("cbnz"), 3, ".Lr5v_m11lp"], __th_166);
            let __th_168 = cons(vec![sym("b"), ".Lr5v_ret"], __th_167);
            let __th_169 = cons(vec![sym("lbl"), ".Lr5v_m1"], __th_168);
            let __th_170 = cons(vec![sym("mov-rr"), 0, 3], __th_169);
            let __th_171 = cons(vec![sym("sub-i"), 8, 1, 4], __th_170);
            let __th_172 = cons(xa_r5a_r2(3175088128, 0, 8), __th_171);
            let __th_173 = cons(vec![sym("lbl"), ".Lr5v_m1lp"], __th_172);
            let __th_174 = cons(xa_r5a_r2(3175088128, 1, 1), __th_173);
            let __th_175 = cons(vec![sym("v-add"), sym("b16"), 0, 0, 1], __th_174);
            let __th_176 = cons(xa_r5a_r2(3170893824, 0, 1), __th_175);
            let __th_177 = cons(vec![sym("add-i"), 1, 1, 4], __th_176);
            let __th_178 = cons(vec![sym("sub-i"), 3, 3, 1], __th_177);
            let __th_179 = cons(vec![sym("cbnz"), 3, ".Lr5v_m1lp"], __th_178);
            let __th_180 = cons(vec![sym("b"), ".Lr5v_ret"], __th_179);
            let __th_181 = cons(vec![sym("lbl"), ".Lr5v_m7"], __th_180);
            let __th_182 = cons(vec![sym("mov-rr"), 0, 3], __th_181);
            let __th_183 = cons(vec![sym("sub-i"), 8, 1, 4], __th_182);
            let __th_184 = cons(xa_r5a_r2(3175088128, 0, 8), __th_183);
            let __th_185 = cons(vec![sym("lbl"), ".Lr5v_m7lp"], __th_184);
            let __th_186 = cons(vec![sym("add-i"), 8, 2, 4], __th_185);
            let __th_187 = cons(xa_r5a_r2(3175088128, 1, 8), __th_186);
            let __th_188 = cons(xa_r5a_r2(3175088128, 2, 1), __th_187);
            let __th_189 = cons(xa_r5a_r3(1847591936, 0, 0, 1), __th_188);
            let __th_190 = cons(vec![sym("v-add"), sym("b16"), 0, 0, 2], __th_189);
            let __th_191 = cons(xa_r5a_r2(3170893824, 0, 1), __th_190);
            let __th_192 = cons(vec![sym("add-i"), 1, 1, 4], __th_191);
            let __th_193 = cons(vec![sym("add-i"), 2, 2, 4], __th_192);
            let __th_194 = cons(vec![sym("sub-i"), 3, 3, 1], __th_193);
            let __th_195 = cons(vec![sym("cbnz"), 3, ".Lr5v_m7lp"], __th_194);
            let __th_196 = cons(vec![sym("b"), ".Lr5v_ret"], __th_195);
            let __th_197 = xa_r5a_vp8l_ext_onto(__th_196);
            let __th_198 = cons(vec![sym("lbl"), ".Lr5v_zero"], __th_197);
            let __th_199 = cons(vec![sym("movz"), 0, 0, 0], __th_198);
            let __th_200 = cons(vec![sym("lbl"), ".Lr5v_ret"], __th_199);
            let __th_201 = cons(vec![sym("add-i"), 31, 31, 16], __th_200);
            let __th_202 = cons(vec![sym("str-x"), 31, 28, 224], __th_201);
            cons(vec![sym("ret")], __th_202)
        }
    )
}

/// Emit `rt_r5_idct8x8_hw(x0=dp, x1=stride4, x2=cp, x3=mode) -> x0=1` (or `x0=0` if any |c| > 1023).
/// Uses 4-col NEON v-mul/v-mla in s4 (zero 16-bit pre-adds!) with exact Loeffler dot-product matrix.
// local
fn xa_r5a_idct8x8_ir(lbl: Val) -> Val {
    let a0 = {
        let __th_1 = vec![vec![sym("lbl"), lbl]];
        let __th_2 = cons(vec![sym("sub-i"), 31, 31, 512], __th_1);
        let __th_3 = cons(vec![sym("add-i"), 4, 31, 256], __th_2);
        let __th_4 = cons(vec![sym("mov-rr"), 5, 2], __th_3);
        let __th_5 = cons(vec![sym("movz"), 6, 64, 0], __th_4);
        let __th_6 = cons(vec![sym("movz"), 8, 0, 0], __th_5);
        let __th_7 = cons(vec![sym("lbl"), ".Lr5i_ld"], __th_6);
        let __th_8 = cons(vec![sym("ldr-x"), 7, 5, 0], __th_7);
        let __th_9 = cons(vec![sym("add-i"), 9, 7, 1024], __th_8);
        let __th_10 = cons(vec![sym("orr-r"), 8, 8, 9], __th_9);
        let __th_11 = cons(vec![sym("str-w"), 7, 4, 0], __th_10);
        let __th_12 = cons(vec![sym("add-i"), 5, 5, 8], __th_11);
        let __th_13 = cons(vec![sym("add-i"), 4, 4, 4], __th_12);
        let __th_14 = cons(vec![sym("sub-i"), 6, 6, 1], __th_13);
        let __th_15 = cons(vec![sym("cbnz"), 6, ".Lr5i_ld"], __th_14);
        let __th_16 = cons(vec![sym("ubfm"), 8, 8, 11, 63], __th_15);
        cons(vec![sym("cbnz"), 8, ".Lr5i_fail"], __th_16)
    };
    let a1 = xa_r5a_idct_pass_onto(a0, ".Lr5i_p1", 256, 0, 1024, 11);
    let a2 = {
        let __th_1 = a1;
        let __th_2 = cons(vec![sym("movz"), 6, 0, 0], __th_1);
        let __th_3 = cons(vec![sym("lbl"), ".Lr5i_tr"], __th_2);
        let __th_4 = cons(vec![sym("ubfm"), 7, 6, 3, 5], __th_3);
        let __th_5 = cons(vec![sym("ubfm"), 8, 6, 0, 2], __th_4);
        let __th_6 = cons(vec![sym("ubfm"), 9, 6, 62, 61], __th_5);
        let __th_7 = cons(vec![sym("add-i"), 10, 31, 0], __th_6);
        let __th_8 = cons(vec![sym("add-r"), 10, 10, 9], __th_7);
        let __th_9 = cons(vec![sym("ldr-w"), 11, 10, 0], __th_8);
        let __th_10 = cons(vec![sym("ubfm"), 12, 8, 61, 60], __th_9);
        let __th_11 = cons(vec![sym("add-r"), 12, 12, 7], __th_10);
        let __th_12 = cons(vec![sym("ubfm"), 12, 12, 62, 61], __th_11);
        let __th_13 = cons(vec![sym("add-i"), 10, 31, 256], __th_12);
        let __th_14 = cons(vec![sym("add-r"), 10, 10, 12], __th_13);
        let __th_15 = cons(vec![sym("str-w"), 11, 10, 0], __th_14);
        let __th_16 = cons(vec![sym("add-i"), 6, 6, 1], __th_15);
        let __th_17 = cons(vec![sym("cmp-i"), 6, 64], __th_16);
        cons(vec![sym("bcond"), "lo", ".Lr5i_tr"], __th_17)
    };
    let a3 = xa_r5a_idct_pass_onto(a2, ".Lr5i_p2", 256, 0, 131072, 18);
    reverse(
        {
            let __th_1 = a3;
            let __th_2 = cons(vec![sym("ubfm"), 1, 1, 62, 61], __th_1);
            let __th_3 = cons(vec![sym("movz"), 6, 0, 0], __th_2);
            let __th_4 = cons(vec![sym("lbl"), ".Lr5i_st"], __th_3);
            let __th_5 = cons(vec![sym("movz"), 7, 0, 0], __th_4);
            let __th_6 = cons(vec![sym("lbl"), ".Lr5i_stc"], __th_5);
            let __th_7 = cons(vec![sym("ubfm"), 8, 7, 61, 60], __th_6);
            let __th_8 = cons(vec![sym("add-r"), 8, 8, 6], __th_7);
            let __th_9 = cons(vec![sym("ubfm"), 8, 8, 62, 61], __th_8);
            let __th_10 = cons(vec![sym("add-i"), 9, 31, 0], __th_9);
            let __th_11 = cons(vec![sym("add-r"), 9, 9, 8], __th_10);
            let __th_12 = cons(vec![sym("ldr-w"), 10, 9, 0], __th_11);
            let __th_13 = cons(vec![sym("sbfm"), 10, 10, 0, 31], __th_12);
            let __th_14 = cons(vec![sym("add-i"), 10, 10, 128], __th_13);
            let __th_15 = cons(vec![sym("cmp-i"), 10, 0], __th_14);
            let __th_16 = cons(vec![sym("bcond"), "ge", ".Lr5i_hi"], __th_15);
            let __th_17 = cons(vec![sym("movz"), 10, 0, 0], __th_16);
            let __th_18 = cons(vec![sym("lbl"), ".Lr5i_hi"], __th_17);
            let __th_19 = cons(vec![sym("cmp-i"), 10, 255], __th_18);
            let __th_20 = cons(vec![sym("bcond"), "le", ".Lr5i_ok"], __th_19);
            let __th_21 = cons(vec![sym("movz"), 10, 255, 0], __th_20);
            let __th_22 = cons(vec![sym("lbl"), ".Lr5i_ok"], __th_21);
            let __th_23 = cons(vec![sym("add-r"), 11, 0, 7], __th_22);
            let __th_24 = cons(vec![sym("str-b"), 10, 11, 0], __th_23);
            let __th_25 = cons(vec![sym("add-i"), 7, 7, 1], __th_24);
            let __th_26 = cons(vec![sym("cmp-i"), 7, 8], __th_25);
            let __th_27 = cons(vec![sym("bcond"), "lo", ".Lr5i_stc"], __th_26);
            let __th_28 = cons(vec![sym("add-r"), 0, 0, 1], __th_27);
            let __th_29 = cons(vec![sym("add-i"), 6, 6, 1], __th_28);
            let __th_30 = cons(vec![sym("cmp-i"), 6, 8], __th_29);
            let __th_31 = cons(vec![sym("bcond"), "lo", ".Lr5i_st"], __th_30);
            let __th_32 = cons(vec![sym("movz"), 0, 1, 0], __th_31);
            let __th_33 = cons(vec![sym("b"), ".Lr5i_ret"], __th_32);
            let __th_34 = cons(vec![sym("lbl"), ".Lr5i_fail"], __th_33);
            let __th_35 = cons(vec![sym("movz"), 0, 0, 0], __th_34);
            let __th_36 = cons(vec![sym("lbl"), ".Lr5i_ret"], __th_35);
            let __th_37 = cons(vec![sym("add-i"), 31, 31, 512], __th_36);
            let __th_38 = cons(vec![sym("str-x"), 31, 28, 224], __th_37);
            cons(vec![sym("ret")], __th_38)
        }
    )
}

/// Helper: load signed 16-bit immediate c into GPR x14 and broadcast to NEON v28.4s.
// local
fn xa_r5a_dup_s4(vreg: Val, c: Val, acc: Val) -> Val {
    let a0 = if (c >= 0) {
        cons(vec![sym("movz"), 14, c, 0], acc)
    } else {
        cons(vec![sym("movn"), 14, ((0 - c) - 1), 0], acc)
    };
    cons(xa_r5a_r2(1308888064, vreg, 14), a0)
}

/// Helper: compute 4-term s4 dot product dst = c0*r0 + c1*r1 + c2*r2 + c3*r3 (uses v28, x14).
// local
fn xa_r5a_s4_dot4(acc: Val, dst: Val, r0: Val, c0: Val, r1: Val, c1: Val, r2: Val, c2: Val, r3: Val, c3: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_r5a_dup_s4(28, c0, __th_1);
    let __th_3 = cons(vec![sym("v-mul"), sym("s4"), dst, r0, 28], __th_2);
    let __th_4 = xa_r5a_dup_s4(28, c1, __th_3);
    let __th_5 = cons(vec![sym("v-mla"), sym("s4"), dst, r1, 28], __th_4);
    let __th_6 = xa_r5a_dup_s4(28, c2, __th_5);
    let __th_7 = cons(vec![sym("v-mla"), sym("s4"), dst, r2, 28], __th_6);
    let __th_8 = xa_r5a_dup_s4(28, c3, __th_7);
    cons(vec![sym("v-mla"), sym("s4"), dst, r3, 28], __th_8)
}

/// Emit one NEON 8-col (2 x 4-col) exact s4 IDCT pass from [sp+in-off] to [sp+out-off] with (bias, shift).
/// Uses ARMv8 sshr.4s (0x4F200400 | (32-shift)<<16) for exact arithmetic right shift!
// local
fn xa_r5a_idct_pass_onto(acc: Val, pfx: Val, in_off: Val, out_off: Val, bias: Val, shift: Val) -> Val {
    let sshr_base = (1327498240 | al_wrap((al_wrap((32 - shift)) << 16)));
    let lhead = concat(pfx, "_h");
    let a0 = {
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("movz"), 6, 0, 0], __th_1);
        let __th_3 = cons(vec![sym("lbl"), lhead], __th_2);
        let __th_4 = cons(vec![sym("add-i"), 7, 31, in_off], __th_3);
        let __th_5 = cons(vec![sym("add-r"), 7, 7, 6], __th_4);
        let __th_6 = cons(vec![sym("ldr-q"), 0, 7, 0], __th_5);
        let __th_7 = cons(vec![sym("ldr-q"), 1, 7, 32], __th_6);
        let __th_8 = cons(vec![sym("ldr-q"), 2, 7, 64], __th_7);
        let __th_9 = cons(vec![sym("ldr-q"), 3, 7, 96], __th_8);
        let __th_10 = cons(vec![sym("ldr-q"), 4, 7, 128], __th_9);
        let __th_11 = cons(vec![sym("ldr-q"), 5, 7, 160], __th_10);
        let __th_12 = cons(vec![sym("ldr-q"), 6, 7, 192], __th_11);
        let __th_13 = cons(vec![sym("ldr-q"), 7, 7, 224], __th_12);
        let __th_14 = cons(vec![sym("v-add"), sym("s4"), 16, 0, 4], __th_13);
        let __th_15 = cons(vec![sym("v-sub"), sym("s4"), 17, 0, 4], __th_14);
        let __th_16 = xa_r5a_dup_s4(28, 8192, __th_15);
        let __th_17 = cons(vec![sym("v-mul"), sym("s4"), 16, 16, 28], __th_16);
        let __th_18 = cons(vec![sym("v-mul"), sym("s4"), 17, 17, 28], __th_17);
        let __th_19 = xa_r5a_dup_s4(28, 4433, __th_18);
        let __th_20 = cons(vec![sym("v-mul"), sym("s4"), 18, 2, 28], __th_19);
        let __th_21 = cons(vec![sym("v-mul"), sym("s4"), 19, 6, 28], __th_20);
        let __th_22 = xa_r5a_dup_s4(28, -10704, __th_21);
        let __th_23 = cons(vec![sym("v-mla"), sym("s4"), 18, 6, 28], __th_22);
        let __th_24 = xa_r5a_dup_s4(28, 10703, __th_23);
        let __th_25 = cons(vec![sym("v-mla"), sym("s4"), 19, 2, 28], __th_24);
        let __th_26 = cons(vec![sym("v-add"), sym("s4"), 20, 16, 19], __th_25);
        let __th_27 = cons(vec![sym("v-sub"), sym("s4"), 21, 16, 19], __th_26);
        let __th_28 = cons(vec![sym("v-add"), sym("s4"), 22, 17, 18], __th_27);
        cons(vec![sym("v-sub"), sym("s4"), 23, 17, 18], __th_28)
    };
    let a1 = xa_r5a_s4_dot4(a0, 24, 7, -11363, 5, 9633, 3, -6436, 1, 2260);
    let a2 = xa_r5a_s4_dot4(a1, 25, 7, 9633, 5, 2261, 3, -11362, 1, 6437);
    let a3 = xa_r5a_s4_dot4(a2, 26, 7, -6436, 5, -11362, 3, -2259, 1, 9633);
    let a4 = xa_r5a_s4_dot4(a3, 27, 7, 2260, 5, 6437, 3, 9633, 1, 11363);
    let a5 = {
        let b0 = if (bias <= 65535) {
            cons(vec![sym("movz"), 14, bias, 0], a4)
        } else {
            cons(vec![sym("movz"), 14, (bias >> 16), 1], a4)
        };
        let __th_1 = b0;
        let __th_2 = cons(xa_r5a_r2(1308888064, 28, 14), __th_1);
        let __th_3 = cons(vec![sym("v-add"), sym("s4"), 20, 20, 28], __th_2);
        let __th_4 = cons(vec![sym("v-add"), sym("s4"), 21, 21, 28], __th_3);
        let __th_5 = cons(vec![sym("v-add"), sym("s4"), 22, 22, 28], __th_4);
        cons(vec![sym("v-add"), sym("s4"), 23, 23, 28], __th_5)
    };
    let __th_1 = a5;
    let __th_2 = cons(vec![sym("add-i"), 7, 31, out_off], __th_1);
    let __th_3 = cons(vec![sym("add-r"), 7, 7, 6], __th_2);
    let __th_4 = cons(vec![sym("v-add"), sym("s4"), 0, 20, 27], __th_3);
    let __th_5 = cons(xa_r5a_r2(sshr_base, 0, 0), __th_4);
    let __th_6 = cons(vec![sym("str-q"), 0, 7, 0], __th_5);
    let __th_7 = cons(vec![sym("v-sub"), sym("s4"), 0, 20, 27], __th_6);
    let __th_8 = cons(xa_r5a_r2(sshr_base, 0, 0), __th_7);
    let __th_9 = cons(vec![sym("str-q"), 0, 7, 224], __th_8);
    let __th_10 = cons(vec![sym("v-add"), sym("s4"), 0, 22, 26], __th_9);
    let __th_11 = cons(xa_r5a_r2(sshr_base, 0, 0), __th_10);
    let __th_12 = cons(vec![sym("str-q"), 0, 7, 32], __th_11);
    let __th_13 = cons(vec![sym("v-sub"), sym("s4"), 0, 22, 26], __th_12);
    let __th_14 = cons(xa_r5a_r2(sshr_base, 0, 0), __th_13);
    let __th_15 = cons(vec![sym("str-q"), 0, 7, 192], __th_14);
    let __th_16 = cons(vec![sym("v-add"), sym("s4"), 0, 23, 25], __th_15);
    let __th_17 = cons(xa_r5a_r2(sshr_base, 0, 0), __th_16);
    let __th_18 = cons(vec![sym("str-q"), 0, 7, 64], __th_17);
    let __th_19 = cons(vec![sym("v-sub"), sym("s4"), 0, 23, 25], __th_18);
    let __th_20 = cons(xa_r5a_r2(sshr_base, 0, 0), __th_19);
    let __th_21 = cons(vec![sym("str-q"), 0, 7, 160], __th_20);
    let __th_22 = cons(vec![sym("v-add"), sym("s4"), 0, 21, 24], __th_21);
    let __th_23 = cons(xa_r5a_r2(sshr_base, 0, 0), __th_22);
    let __th_24 = cons(vec![sym("str-q"), 0, 7, 96], __th_23);
    let __th_25 = cons(vec![sym("v-sub"), sym("s4"), 0, 21, 24], __th_24);
    let __th_26 = cons(xa_r5a_r2(sshr_base, 0, 0), __th_25);
    let __th_27 = cons(vec![sym("str-q"), 0, 7, 128], __th_26);
    let __th_28 = cons(vec![sym("add-i"), 6, 6, 16], __th_27);
    let __th_29 = cons(vec![sym("cmp-i"), 6, 32], __th_28);
    cons(vec![sym("bcond"), "lo", lhead], __th_29)
}

/// Emit one NEON 8-col (2 x 4-col) exact s4 FDCT pass from [sp+in-off] to [sp+out-off] (Pass 1 when p2=nil, Pass 2 when p2=t).
// local
fn xa_r5a_fdct_pass_onto(acc: Val, pfx: Val, in_off: Val, out_off: Val, p2: Val) -> Val {
    let bias = (if al_truthy(&(p2)) { 16384 } else { 1024 });
    let sh = (if al_truthy(&(p2)) { 15 } else { 11 });
    let sshr_ac = (1327498240 | al_wrap((al_wrap((32 - sh)) << 16)));
    let sshr_2 = (1327498240 | al_wrap((30 << 16)));
    let shl_2 = (1327518720 | al_wrap((2 << 16)));
    let lhead = concat(pfx, "_h");
    let a0 = {
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("movz"), 6, 0, 0], __th_1);
        let __th_3 = cons(vec![sym("lbl"), lhead], __th_2);
        let __th_4 = cons(vec![sym("add-i"), 7, 31, in_off], __th_3);
        let __th_5 = cons(vec![sym("add-r"), 7, 7, 6], __th_4);
        let __th_6 = cons(vec![sym("ldr-q"), 0, 7, 0], __th_5);
        let __th_7 = cons(vec![sym("ldr-q"), 1, 7, 32], __th_6);
        let __th_8 = cons(vec![sym("ldr-q"), 2, 7, 64], __th_7);
        let __th_9 = cons(vec![sym("ldr-q"), 3, 7, 96], __th_8);
        let __th_10 = cons(vec![sym("ldr-q"), 4, 7, 128], __th_9);
        let __th_11 = cons(vec![sym("ldr-q"), 5, 7, 160], __th_10);
        let __th_12 = cons(vec![sym("ldr-q"), 6, 7, 192], __th_11);
        let __th_13 = cons(vec![sym("ldr-q"), 7, 7, 224], __th_12);
        let __th_14 = cons(vec![sym("v-add"), sym("s4"), 16, 0, 7], __th_13);
        let __th_15 = cons(vec![sym("v-sub"), sym("s4"), 20, 0, 7], __th_14);
        let __th_16 = cons(vec![sym("v-add"), sym("s4"), 17, 1, 6], __th_15);
        let __th_17 = cons(vec![sym("v-sub"), sym("s4"), 21, 1, 6], __th_16);
        let __th_18 = cons(vec![sym("v-add"), sym("s4"), 18, 2, 5], __th_17);
        let __th_19 = cons(vec![sym("v-sub"), sym("s4"), 22, 2, 5], __th_18);
        let __th_20 = cons(vec![sym("v-add"), sym("s4"), 19, 3, 4], __th_19);
        let __th_21 = cons(vec![sym("v-sub"), sym("s4"), 23, 3, 4], __th_20);
        let __th_22 = cons(vec![sym("v-add"), sym("s4"), 0, 16, 19], __th_21);
        let __th_23 = cons(vec![sym("v-sub"), sym("s4"), 1, 16, 19], __th_22);
        let __th_24 = cons(vec![sym("v-add"), sym("s4"), 2, 17, 18], __th_23);
        let __th_25 = cons(vec![sym("v-sub"), sym("s4"), 3, 17, 18], __th_24);
        let __th_26 = cons(vec![sym("add-i"), 7, 31, out_off], __th_25);
        let __th_27 = cons(vec![sym("add-r"), 7, 7, 6], __th_26);
        let __th_28 = cons(vec![sym("v-add"), sym("s4"), 4, 0, 2], __th_27);
        cons(vec![sym("v-sub"), sym("s4"), 5, 0, 2], __th_28)
    };
    let a1 = if al_truthy(&(p2)) {
        {
            let __th_1 = a0;
            let __th_2 = xa_r5a_dup_s4(28, 2, __th_1);
            let __th_3 = cons(vec![sym("v-add"), sym("s4"), 4, 4, 28], __th_2);
            let __th_4 = cons(vec![sym("v-add"), sym("s4"), 5, 5, 28], __th_3);
            let __th_5 = cons(xa_r5a_r2(sshr_2, 4, 4), __th_4);
            cons(xa_r5a_r2(sshr_2, 5, 5), __th_5)
        }
    } else {
        {
            let __th_1 = a0;
            let __th_2 = cons(xa_r5a_r2(shl_2, 4, 4), __th_1);
            cons(xa_r5a_r2(shl_2, 5, 5), __th_2)
        }
    };
    let a2 = {
        let __th_1 = a1;
        let __th_2 = cons(vec![sym("str-q"), 4, 7, 0], __th_1);
        let __th_3 = cons(vec![sym("str-q"), 5, 7, 128], __th_2);
        let __th_4 = xa_r5a_dup_s4(28, 4433, __th_3);
        let __th_5 = cons(vec![sym("v-mul"), sym("s4"), 4, 3, 28], __th_4);
        let __th_6 = cons(vec![sym("v-mul"), sym("s4"), 5, 1, 28], __th_5);
        let __th_7 = xa_r5a_dup_s4(28, 10703, __th_6);
        let __th_8 = cons(vec![sym("v-mla"), sym("s4"), 4, 1, 28], __th_7);
        let __th_9 = xa_r5a_dup_s4(28, -10704, __th_8);
        let __th_10 = cons(vec![sym("v-mla"), sym("s4"), 5, 3, 28], __th_9);
        let __th_11 = xa_r5a_dup_s4(28, bias, __th_10);
        let __th_12 = cons(vec![sym("v-add"), sym("s4"), 4, 4, 28], __th_11);
        let __th_13 = cons(vec![sym("v-add"), sym("s4"), 5, 5, 28], __th_12);
        let __th_14 = cons(xa_r5a_r2(sshr_ac, 4, 4), __th_13);
        let __th_15 = cons(xa_r5a_r2(sshr_ac, 5, 5), __th_14);
        let __th_16 = cons(vec![sym("str-q"), 4, 7, 64], __th_15);
        cons(vec![sym("str-q"), 5, 7, 192], __th_16)
    };
    let a3 = xa_r5a_s4_dot4(a2, 24, 23, -11363, 22, 9633, 21, -6436, 20, 2260);
    let a4 = xa_r5a_s4_dot4(a3, 25, 23, 9633, 22, 2261, 21, -11362, 20, 6437);
    let a5 = xa_r5a_s4_dot4(a4, 26, 23, -6436, 22, -11362, 21, -2259, 20, 9633);
    let a6 = xa_r5a_s4_dot4(a5, 27, 23, 2260, 22, 6437, 21, 9633, 20, 11363);
    let __th_1 = a6;
    let __th_2 = xa_r5a_dup_s4(28, bias, __th_1);
    let __th_3 = cons(vec![sym("v-add"), sym("s4"), 24, 24, 28], __th_2);
    let __th_4 = cons(xa_r5a_r2(sshr_ac, 24, 24), __th_3);
    let __th_5 = cons(vec![sym("str-q"), 24, 7, 224], __th_4);
    let __th_6 = cons(vec![sym("v-add"), sym("s4"), 25, 25, 28], __th_5);
    let __th_7 = cons(xa_r5a_r2(sshr_ac, 25, 25), __th_6);
    let __th_8 = cons(vec![sym("str-q"), 25, 7, 160], __th_7);
    let __th_9 = cons(vec![sym("v-add"), sym("s4"), 26, 26, 28], __th_8);
    let __th_10 = cons(xa_r5a_r2(sshr_ac, 26, 26), __th_9);
    let __th_11 = cons(vec![sym("str-q"), 26, 7, 96], __th_10);
    let __th_12 = cons(vec![sym("v-add"), sym("s4"), 27, 27, 28], __th_11);
    let __th_13 = cons(xa_r5a_r2(sshr_ac, 27, 27), __th_12);
    let __th_14 = cons(vec![sym("str-q"), 27, 7, 32], __th_13);
    let __th_15 = cons(vec![sym("add-i"), 6, 6, 16], __th_14);
    let __th_16 = cons(vec![sym("cmp-i"), 6, 32], __th_15);
    cons(vec![sym("bcond"), "lo", lhead], __th_16)
}

/// Emit `rt_r5_fdct8x8_hw(x0=wsp, x1=coff, x2=sp, x3=stride, x4=qp, x5=rtab) -> x0=1` (zero divides, zero x16).
// local
fn xa_r5a_fdct8x8_ir(lbl: Val) -> Val {
    let a0 = {
        let __th_1 = vec![vec![sym("lbl"), lbl]];
        let __th_2 = cons(vec![sym("sub-i"), 31, 31, 512], __th_1);
        let __th_3 = cons(vec![sym("movz"), 6, 0, 0], __th_2);
        let __th_4 = cons(vec![sym("lbl"), ".Lr5f_ldr"], __th_3);
        let __th_5 = cons(vec![sym("movz"), 7, 0, 0], __th_4);
        let __th_6 = cons(vec![sym("lbl"), ".Lr5f_ldc"], __th_5);
        let __th_7 = cons(vec![sym("add-r"), 8, 2, 7], __th_6);
        let __th_8 = cons(vec![sym("ldr-b"), 9, 8, 0], __th_7);
        let __th_9 = cons(vec![sym("sub-i"), 9, 9, 128], __th_8);
        let __th_10 = cons(vec![sym("ubfm"), 10, 7, 61, 60], __th_9);
        let __th_11 = cons(vec![sym("add-r"), 10, 10, 6], __th_10);
        let __th_12 = cons(vec![sym("ubfm"), 10, 10, 62, 61], __th_11);
        let __th_13 = cons(vec![sym("add-i"), 11, 31, 256], __th_12);
        let __th_14 = cons(vec![sym("add-r"), 11, 11, 10], __th_13);
        let __th_15 = cons(vec![sym("str-w"), 9, 11, 0], __th_14);
        let __th_16 = cons(vec![sym("add-i"), 7, 7, 1], __th_15);
        let __th_17 = cons(vec![sym("cmp-i"), 7, 8], __th_16);
        let __th_18 = cons(vec![sym("bcond"), "lo", ".Lr5f_ldc"], __th_17);
        let __th_19 = cons(vec![sym("add-r"), 2, 2, 3], __th_18);
        let __th_20 = cons(vec![sym("add-i"), 6, 6, 1], __th_19);
        let __th_21 = cons(vec![sym("cmp-i"), 6, 8], __th_20);
        cons(vec![sym("bcond"), "lo", ".Lr5f_ldr"], __th_21)
    };
    let a1 = xa_r5a_fdct_pass_onto(a0, ".Lr5f_p1", 256, 0, None);
    let a2 = {
        let __th_1 = a1;
        let __th_2 = cons(vec![sym("movz"), 6, 0, 0], __th_1);
        let __th_3 = cons(vec![sym("lbl"), ".Lr5f_tr"], __th_2);
        let __th_4 = cons(vec![sym("ubfm"), 7, 6, 3, 5], __th_3);
        let __th_5 = cons(vec![sym("ubfm"), 8, 6, 0, 2], __th_4);
        let __th_6 = cons(vec![sym("ubfm"), 9, 6, 62, 61], __th_5);
        let __th_7 = cons(vec![sym("add-i"), 10, 31, 0], __th_6);
        let __th_8 = cons(vec![sym("add-r"), 10, 10, 9], __th_7);
        let __th_9 = cons(vec![sym("ldr-w"), 11, 10, 0], __th_8);
        let __th_10 = cons(vec![sym("ubfm"), 12, 8, 61, 60], __th_9);
        let __th_11 = cons(vec![sym("add-r"), 12, 12, 7], __th_10);
        let __th_12 = cons(vec![sym("ubfm"), 12, 12, 62, 61], __th_11);
        let __th_13 = cons(vec![sym("add-i"), 10, 31, 256], __th_12);
        let __th_14 = cons(vec![sym("add-r"), 10, 10, 12], __th_13);
        let __th_15 = cons(vec![sym("str-w"), 11, 10, 0], __th_14);
        let __th_16 = cons(vec![sym("add-i"), 6, 6, 1], __th_15);
        let __th_17 = cons(vec![sym("cmp-i"), 6, 64], __th_16);
        cons(vec![sym("bcond"), "lo", ".Lr5f_tr"], __th_17)
    };
    let a3 = xa_r5a_fdct_pass_onto(a2, ".Lr5f_p2", 256, 0, true);
    reverse(
        {
            let __th_1 = a3;
            let __th_2 = cons(vec![sym("ubfm"), 1, 1, 61, 60], __th_1);
            let __th_3 = cons(vec![sym("add-r"), 1, 0, 1], __th_2);
            let __th_4 = cons(vec![sym("movz"), 6, 0, 0], __th_3);
            let __th_5 = cons(vec![sym("movz"), 15, 0, 0], __th_4);
            let __th_6 = cons(vec![sym("lbl"), ".Lr5f_q"], __th_5);
            let __th_7 = cons(vec![sym("ubfm"), 7, 6, 62, 61], __th_6);
            let __th_8 = cons(vec![sym("add-i"), 8, 31, 0], __th_7);
            let __th_9 = cons(vec![sym("add-r"), 8, 8, 7], __th_8);
            let __th_10 = cons(vec![sym("ldr-w"), 9, 8, 0], __th_9);
            let __th_11 = cons(vec![sym("sbfm"), 9, 9, 0, 31], __th_10);
            let __th_12 = cons(vec![sym("ubfm"), 7, 6, 61, 60], __th_11);
            let __th_13 = cons(vec![sym("add-r"), 8, 4, 7], __th_12);
            let __th_14 = cons(vec![sym("ldr-x"), 10, 8, 0], __th_13);
            let __th_15 = cons(vec![sym("movz"), 11, 0, 0], __th_14);
            let __th_16 = cons(vec![sym("cmp-i"), 9, 0], __th_15);
            let __th_17 = cons(vec![sym("bcond"), "ge", ".Lr5f_pos"], __th_16);
            let __th_18 = cons(vec![sym("sub-r"), 9, 31, 9], __th_17);
            let __th_19 = cons(vec![sym("movz"), 11, 1, 0], __th_18);
            let __th_20 = cons(vec![sym("lbl"), ".Lr5f_pos"], __th_19);
            let __th_21 = cons(vec![sym("ubfm"), 12, 10, 62, 61], __th_20);
            let __th_22 = cons(vec![sym("add-r"), 9, 9, 12], __th_21);
            let __th_23 = cons(vec![sym("ubfm"), 9, 9, 3, 63], __th_22);
            let __th_24 = cons(vec![sym("add-r"), 12, 5, 12], __th_23);
            let __th_25 = cons(vec![sym("ldr-w"), 12, 12, 0], __th_24);
            let __th_26 = cons(vec![sym("mul"), 9, 9, 12], __th_25);
            let __th_27 = cons(vec![sym("ubfm"), 9, 9, 24, 63], __th_26);
            let __th_28 = cons(vec![sym("cbz"), 11, ".Lr5f_sgn"], __th_27);
            let __th_29 = cons(vec![sym("sub-r"), 9, 31, 9], __th_28);
            let __th_30 = cons(vec![sym("lbl"), ".Lr5f_sgn"], __th_29);
            let __th_31 = cons(vec![sym("ubfm"), 12, 6, 3, 5], __th_30);
            let __th_32 = cons(vec![sym("ubfm"), 13, 6, 0, 2], __th_31);
            let __th_33 = cons(vec![sym("add-r"), 14, 12, 13], __th_32);
            let __th_34 = cons(vec![sym("cmp-i"), 14, 7], __th_33);
            let __th_35 = cons(vec![sym("bcond"), "gt", ".Lr5f_hi"], __th_34);
            let __th_36 = cons(vec![sym("add-i"), 7, 14, 1], __th_35);
            let __th_37 = cons(vec![sym("mul"), 7, 14, 7], __th_36);
            let __th_38 = cons(vec![sym("ubfm"), 7, 7, 1, 63], __th_37);
            let __th_39 = cons(vec![sym("ubfm"), 10, 14, 0, 0], __th_38);
            let __th_40 = cons(vec![sym("cbnz"), 10, ".Lr5f_lo1"], __th_39);
            let __th_41 = cons(vec![sym("add-r"), 7, 7, 13], __th_40);
            let __th_42 = cons(vec![sym("b"), ".Lr5f_zok"], __th_41);
            let __th_43 = cons(vec![sym("lbl"), ".Lr5f_lo1"], __th_42);
            let __th_44 = cons(vec![sym("add-r"), 7, 7, 12], __th_43);
            let __th_45 = cons(vec![sym("b"), ".Lr5f_zok"], __th_44);
            let __th_46 = cons(vec![sym("lbl"), ".Lr5f_hi"], __th_45);
            let __th_47 = cons(vec![sym("movz"), 7, 14, 0], __th_46);
            let __th_48 = cons(vec![sym("sub-r"), 7, 7, 14], __th_47);
            let __th_49 = cons(vec![sym("add-i"), 8, 7, 1], __th_48);
            let __th_50 = cons(vec![sym("add-i"), 10, 7, 2], __th_49);
            let __th_51 = cons(vec![sym("mul"), 8, 8, 10], __th_50);
            let __th_52 = cons(vec![sym("ubfm"), 8, 8, 1, 63], __th_51);
            let __th_53 = cons(vec![sym("movz"), 7, 64, 0], __th_52);
            let __th_54 = cons(vec![sym("sub-r"), 7, 7, 8], __th_53);
            let __th_55 = cons(vec![sym("sub-i"), 10, 14, 7], __th_54);
            let __th_56 = cons(vec![sym("ubfm"), 8, 14, 0, 0], __th_55);
            let __th_57 = cons(vec![sym("cbnz"), 8, ".Lr5f_hi1"], __th_56);
            let __th_58 = cons(vec![sym("sub-r"), 13, 13, 10], __th_57);
            let __th_59 = cons(vec![sym("add-r"), 7, 7, 13], __th_58);
            let __th_60 = cons(vec![sym("b"), ".Lr5f_zok"], __th_59);
            let __th_61 = cons(vec![sym("lbl"), ".Lr5f_hi1"], __th_60);
            let __th_62 = cons(vec![sym("sub-r"), 12, 12, 10], __th_61);
            let __th_63 = cons(vec![sym("add-r"), 7, 7, 12], __th_62);
            let __th_64 = cons(vec![sym("lbl"), ".Lr5f_zok"], __th_63);
            let __th_65 = cons(vec![sym("ubfm"), 8, 7, 61, 60], __th_64);
            let __th_66 = cons(vec![sym("add-r"), 8, 1, 8], __th_65);
            let __th_67 = cons(vec![sym("str-x"), 9, 8, 0], __th_66);
            let __th_68 = cons(vec![sym("cbz"), 9, ".Lr5f_nq"], __th_67);
            let __th_69 = cons(vec![sym("cmp-r"), 7, 15], __th_68);
            let __th_70 = cons(vec![sym("bcond"), "le", ".Lr5f_nq"], __th_69);
            let __th_71 = cons(vec![sym("mov-rr"), 15, 7], __th_70);
            let __th_72 = cons(vec![sym("lbl"), ".Lr5f_nq"], __th_71);
            let __th_73 = cons(vec![sym("add-i"), 6, 6, 1], __th_72);
            let __th_74 = cons(vec![sym("cmp-i"), 6, 64], __th_73);
            let __th_75 = cons(vec![sym("bcond"), "lo", ".Lr5f_q"], __th_74);
            let __th_76 = cons(vec![sym("str-x"), 15, 0, 0], __th_75);
            let __th_77 = cons(vec![sym("add-i"), 31, 31, 512], __th_76);
            let __th_78 = cons(vec![sym("movz"), 0, 1, 0], __th_77);
            let __th_79 = cons(vec![sym("str-x"), 31, 28, 224], __th_78);
            cons(vec![sym("ret")], __th_79)
        }
    )
}

/// Helper: apply signed saturating delta d (v20) to u8 vector reg r (via XOR 0x80 with v29): add when add-p, else sub.
// local
fn xa_r5a_lpf_apply(r: Val, d: Val, add_p: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("v-eor"), sym("b16"), r, r, 29], __th_1);
    let __th_3 = cons(xa_r5a_r3((if al_truthy(&(add_p)) { 1310723072 } else { 1310731264 }), r, r, d), __th_2);
    cons(vec![sym("v-eor"), sym("b16"), r, r, 29], __th_3)
}

/// Helper: compute MB filter delta v20 = sqxtn/2(sshr.8h(a_nh_lo/hi (v18/v19) * fac + 63 (v21), 7)).
// local
fn xa_r5a_lpf_mb_delta(fac: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("movz"), 14, fac, 0], __th_1);
    let __th_3 = cons(xa_r5a_r2(1308756992, 28, 14), __th_2);
    let __th_4 = cons(xa_r5a_r3(1314954240, 20, 18, 28), __th_3);
    let __th_5 = cons(xa_r5a_r3(1314954240, 28, 19, 28), __th_4);
    let __th_6 = cons(vec![sym("v-add"), sym("h8"), 20, 20, 21], __th_5);
    let __th_7 = cons(vec![sym("v-add"), sym("h8"), 28, 28, 21], __th_6);
    let __th_8 = cons(xa_r5a_r2(1327039488, 20, 20), __th_7);
    let __th_9 = cons(xa_r5a_r2(1327039488, 28, 28), __th_8);
    let __th_10 = cons(xa_r5a_r2(237062144, 20, 20), __th_9);
    cons(xa_r5a_r2(1310803968, 20, 28), __th_10)
}

/// Helper: transpose 8x8 u8 in v0..v7 in-place (uses v16..v23; leaves rows 0..7 in v0..v7 low 64 bits).
// local
fn xa_r5a_lpf_tr8x8(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(xa_r5a_r3(1308633088, 16, 0, 1), __th_1);
    let __th_3 = cons(xa_r5a_r3(1308649472, 17, 0, 1), __th_2);
    let __th_4 = cons(xa_r5a_r3(1308633088, 18, 2, 3), __th_3);
    let __th_5 = cons(xa_r5a_r3(1308649472, 19, 2, 3), __th_4);
    let __th_6 = cons(xa_r5a_r3(1308633088, 20, 4, 5), __th_5);
    let __th_7 = cons(xa_r5a_r3(1308649472, 21, 4, 5), __th_6);
    let __th_8 = cons(xa_r5a_r3(1308633088, 22, 6, 7), __th_7);
    let __th_9 = cons(xa_r5a_r3(1308649472, 23, 6, 7), __th_8);
    let __th_10 = cons(xa_r5a_r3(1312827392, 0, 16, 18), __th_9);
    let __th_11 = cons(xa_r5a_r3(1312843776, 2, 16, 18), __th_10);
    let __th_12 = cons(xa_r5a_r3(1312827392, 1, 17, 19), __th_11);
    let __th_13 = cons(xa_r5a_r3(1312843776, 3, 17, 19), __th_12);
    let __th_14 = cons(xa_r5a_r3(1312827392, 4, 20, 22), __th_13);
    let __th_15 = cons(xa_r5a_r3(1312843776, 6, 20, 22), __th_14);
    let __th_16 = cons(xa_r5a_r3(1312827392, 5, 21, 23), __th_15);
    let __th_17 = cons(xa_r5a_r3(1312843776, 7, 21, 23), __th_16);
    let __th_18 = cons(xa_r5a_r3(1317021696, 16, 0, 4), __th_17);
    let __th_19 = cons(xa_r5a_r3(1317038080, 20, 0, 4), __th_18);
    let __th_20 = cons(xa_r5a_r3(1317021696, 17, 1, 5), __th_19);
    let __th_21 = cons(xa_r5a_r3(1317038080, 21, 1, 5), __th_20);
    let __th_22 = cons(xa_r5a_r3(1317021696, 18, 2, 6), __th_21);
    let __th_23 = cons(xa_r5a_r3(1317038080, 22, 2, 6), __th_22);
    let __th_24 = cons(xa_r5a_r3(1317021696, 19, 3, 7), __th_23);
    let __th_25 = cons(xa_r5a_r3(1317038080, 23, 3, 7), __th_24);
    let __th_26 = cons(vec![sym("v-mov"), 0, 16], __th_25);
    let __th_27 = cons(vec![sym("v-mov"), 1, 17], __th_26);
    let __th_28 = cons(vec![sym("v-mov"), 2, 18], __th_27);
    let __th_29 = cons(vec![sym("v-mov"), 3, 19], __th_28);
    let __th_30 = cons(vec![sym("v-mov"), 4, 20], __th_29);
    let __th_31 = cons(vec![sym("v-mov"), 5, 21], __th_30);
    let __th_32 = cons(vec![sym("v-mov"), 6, 22], __th_31);
    cons(vec![sym("v-mov"), 7, 23], __th_32)
}

/// Helper: zero upper 8 bytes of v25 (fmask) unconditionally when eight-only, else when x4 != 16.
// local
fn xa_r5a_lpf_mask8(eight_only: Val, l8: Val, acc: Val) -> Val {
    if al_truthy(&(eight_only)) {
        cons(xa_r5a_r3(1321216000, 25, 25, 30), acc)
    } else {
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("cmp-i"), 4, 16], __th_1);
        let __th_3 = cons(vec![sym("bcond"), "eq", l8], __th_2);
        let __th_4 = cons(xa_r5a_r3(1321216000, 25, 25, 30), __th_3);
        cons(vec![sym("lbl"), l8], __th_4)
    }
}

/// Core NEON RFC 6386 VP8 normal filter on 16 (or 8) parallel lanes in v0..v7 (p3..q3).
/// Inputs: x5=lim, x6=thresh2, x8=hev, x10=is_mb, x4=cnt. Sets x12=nonhev_any; jumps to lskip if fmask==0.
// local
fn xa_r5a_lpf_core(pfx: Val, lskip: Val, eight_only: Val, acc: Val) -> Val {
    let l8 = concat(pfx, "_8");
    let lin = concat(pfx, "_in");
    let ldone = concat(pfx, "_dn");
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("v-movi0"), 30], __th_1);
    let __th_3 = cons(vec![sym("movz"), 14, 128, 0], __th_2);
    let __th_4 = cons(xa_r5a_r2(1308691456, 29, 14), __th_3);
    let __th_5 = cons(xa_r5a_r3(1847620608, 16, 2, 3), __th_4);
    let __th_6 = cons(xa_r5a_r3(1847620608, 17, 4, 5), __th_5);
    let __th_7 = cons(xa_r5a_r3(1847616512, 18, 16, 17), __th_6);
    let __th_8 = cons(xa_r5a_r2(1308691456, 28, 8), __th_7);
    let __th_9 = cons(xa_r5a_r3(1847602176, 24, 18, 28), __th_8);
    let __th_10 = cons(vec![sym("v-cmeq"), sym("b16"), 24, 24, 30], __th_9);
    let __th_11 = cons(vec![sym("v-cmeq"), sym("b16"), 28, 30, 30], __th_10);
    let __th_12 = cons(vec![sym("v-eor"), sym("b16"), 24, 24, 28], __th_11);
    let __th_13 = cons(xa_r5a_r3(1847620608, 16, 1, 2), __th_12);
    let __th_14 = cons(xa_r5a_r3(1847616512, 18, 18, 16), __th_13);
    let __th_15 = cons(xa_r5a_r3(1847620608, 16, 5, 6), __th_14);
    let __th_16 = cons(xa_r5a_r3(1847616512, 18, 18, 16), __th_15);
    let __th_17 = cons(xa_r5a_r3(1847620608, 16, 0, 1), __th_16);
    let __th_18 = cons(xa_r5a_r3(1847616512, 18, 18, 16), __th_17);
    let __th_19 = cons(xa_r5a_r3(1847620608, 16, 6, 7), __th_18);
    let __th_20 = cons(xa_r5a_r3(1847616512, 18, 18, 16), __th_19);
    let __th_21 = cons(xa_r5a_r2(1308691456, 28, 5), __th_20);
    let __th_22 = cons(xa_r5a_r3(1847602176, 25, 18, 28), __th_21);
    let __th_23 = cons(vec![sym("v-cmeq"), sym("b16"), 25, 25, 30], __th_22);
    let __th_24 = cons(xa_r5a_r3(1847620608, 16, 3, 4), __th_23);
    let __th_25 = cons(xa_r5a_r3(1847620608, 17, 2, 5), __th_24);
    let __th_26 = cons(vec![sym("add-i"), 14, 6, 1], __th_25);
    let __th_27 = cons(xa_r5a_r2(1308756992, 28, 14), __th_26);
    let __th_28 = cons(xa_r5a_r2(789095424, 18, 16), __th_27);
    let __th_29 = cons(xa_r5a_r2(789095424, 19, 17), __th_28);
    let __th_30 = cons(xa_r5a_r2(1326601216, 18, 18), __th_29);
    let __th_31 = cons(vec![sym("v-add"), sym("h8"), 18, 18, 19], __th_30);
    let __th_32 = cons(xa_r5a_r3(1314927616, 20, 28, 18), __th_31);
    let __th_33 = cons(xa_r5a_r2(1862837248, 18, 16), __th_32);
    let __th_34 = cons(xa_r5a_r2(1862837248, 19, 17), __th_33);
    let __th_35 = cons(xa_r5a_r2(1326601216, 18, 18), __th_34);
    let __th_36 = cons(vec![sym("v-add"), sym("h8"), 18, 18, 19], __th_35);
    let __th_37 = cons(xa_r5a_r3(1314927616, 21, 28, 18), __th_36);
    let __th_38 = cons(xa_r5a_r2(237062144, 26, 20), __th_37);
    let __th_39 = cons(xa_r5a_r2(1310803968, 26, 21), __th_38);
    let __th_40 = cons(vec![sym("v-and"), sym("b16"), 25, 25, 26], __th_39);
    let __th_41 = xa_r5a_lpf_mask8(eight_only, l8, __th_40);
    let __th_42 = cons(xa_r5a_r2(1848682496, 28, 25), __th_41);
    let __th_43 = cons(vec![sym("v-umov-s"), 14, 28, 0], __th_42);
    let __th_44 = cons(vec![sym("cbz"), 14, lskip], __th_43);
    let __th_45 = cons(xa_r5a_r3(1314921472, 26, 25, 24), __th_44);
    let __th_46 = cons(xa_r5a_r2(1848682496, 28, 26), __th_45);
    let __th_47 = cons(vec![sym("v-umov-s"), 12, 28, 0], __th_46);
    let __th_48 = cons(vec![sym("v-eor"), sym("b16"), 18, 2, 29], __th_47);
    let __th_49 = cons(vec![sym("v-eor"), sym("b16"), 19, 5, 29], __th_48);
    let __th_50 = cons(xa_r5a_r3(1310731264, 20, 18, 19), __th_49);
    let __th_51 = cons(xa_r5a_r2(252224512, 18, 20), __th_50);
    let __th_52 = cons(xa_r5a_r2(1325966336, 19, 20), __th_51);
    let __th_53 = cons(vec![sym("movz"), 14, 3, 0], __th_52);
    let __th_54 = cons(xa_r5a_r2(1308756992, 28, 14), __th_53);
    let __th_55 = cons(xa_r5a_r2(789095424, 16, 4), __th_54);
    let __th_56 = cons(xa_r5a_r2(789095424, 20, 3), __th_55);
    let __th_57 = cons(vec![sym("v-sub"), sym("h8"), 16, 16, 20], __th_56);
    let __th_58 = cons(xa_r5a_r3(1314954240, 16, 16, 28), __th_57);
    let __th_59 = cons(xa_r5a_r2(1862837248, 17, 4), __th_58);
    let __th_60 = cons(xa_r5a_r2(1862837248, 20, 3), __th_59);
    let __th_61 = cons(vec![sym("v-sub"), sym("h8"), 17, 17, 20], __th_60);
    let __th_62 = cons(xa_r5a_r3(1314954240, 17, 17, 28), __th_61);
    let __th_63 = cons(vec![sym("v-add"), sym("h8"), 18, 18, 16], __th_62);
    let __th_64 = cons(vec![sym("v-add"), sym("h8"), 19, 19, 17], __th_63);
    let __th_65 = cons(xa_r5a_r2(237062144, 27, 18), __th_64);
    let __th_66 = cons(xa_r5a_r2(1310803968, 27, 19), __th_65);
    let __th_67 = cons(vec![sym("v-and"), sym("b16"), 27, 27, 25], __th_66);
    let __th_68 = cons(vec![sym("movz"), 14, 4, 0], __th_67);
    let __th_69 = cons(xa_r5a_r2(1308691456, 28, 14), __th_68);
    let __th_70 = cons(xa_r5a_r3(1310723072, 22, 27, 28), __th_69);
    let __th_71 = cons(xa_r5a_r2(1326253056, 22, 22), __th_70);
    let __th_72 = cons(vec![sym("movz"), 14, 3, 0], __th_71);
    let __th_73 = cons(xa_r5a_r2(1308691456, 28, 14), __th_72);
    let __th_74 = cons(xa_r5a_r3(1310723072, 23, 27, 28), __th_73);
    let __th_75 = cons(xa_r5a_r2(1326253056, 23, 23), __th_74);
    let __th_76 = cons(vec![sym("cbz"), 10, lin], __th_75);
    let __th_77 = cons(xa_r5a_r3(1314921472, 26, 27, 24), __th_76);
    let __th_78 = cons(xa_r5a_r2(252224512, 18, 26), __th_77);
    let __th_79 = cons(xa_r5a_r2(1325966336, 19, 26), __th_78);
    let __th_80 = cons(vec![sym("movz"), 14, 63, 0], __th_79);
    let __th_81 = cons(xa_r5a_r2(1308756992, 21, 14), __th_80);
    let __th_82 = xa_r5a_lpf_mb_delta(27, __th_81);
    let __th_83 = cons(vec![sym("v-mov"), 28, 24], __th_82);
    let __th_84 = cons(vec![sym("v-bsl"), sym("b16"), 28, 23, 20], __th_83);
    let __th_85 = xa_r5a_lpf_apply(3, 28, true, __th_84);
    let __th_86 = cons(vec![sym("v-mov"), 28, 24], __th_85);
    let __th_87 = cons(vec![sym("v-bsl"), sym("b16"), 28, 22, 20], __th_86);
    let __th_88 = xa_r5a_lpf_apply(4, 28, None, __th_87);
    let __th_89 = cons(vec![sym("cbz"), 12, ldone], __th_88);
    let __th_90 = xa_r5a_lpf_mb_delta(18, __th_89);
    let __th_91 = xa_r5a_lpf_apply(2, 20, true, __th_90);
    let __th_92 = xa_r5a_lpf_apply(5, 20, None, __th_91);
    let __th_93 = xa_r5a_lpf_mb_delta(9, __th_92);
    let __th_94 = xa_r5a_lpf_apply(1, 20, true, __th_93);
    let __th_95 = xa_r5a_lpf_apply(6, 20, None, __th_94);
    let __th_96 = cons(vec![sym("b"), ldone], __th_95);
    let __th_97 = cons(vec![sym("lbl"), lin], __th_96);
    let __th_98 = cons(xa_r5a_r2(237062144, 27, 16), __th_97);
    let __th_99 = cons(xa_r5a_r2(1310803968, 27, 17), __th_98);
    let __th_100 = cons(vec![sym("v-and"), sym("b16"), 27, 27, 26], __th_99);
    let __th_101 = cons(vec![sym("movz"), 14, 4, 0], __th_100);
    let __th_102 = cons(xa_r5a_r2(1308691456, 28, 14), __th_101);
    let __th_103 = cons(xa_r5a_r3(1310723072, 20, 27, 28), __th_102);
    let __th_104 = cons(xa_r5a_r2(1326253056, 20, 20), __th_103);
    let __th_105 = cons(vec![sym("movz"), 14, 3, 0], __th_104);
    let __th_106 = cons(xa_r5a_r2(1308691456, 28, 14), __th_105);
    let __th_107 = cons(xa_r5a_r3(1310723072, 21, 27, 28), __th_106);
    let __th_108 = cons(xa_r5a_r2(1326253056, 21, 21), __th_107);
    let __th_109 = cons(vec![sym("v-mov"), 28, 24], __th_108);
    let __th_110 = cons(vec![sym("v-bsl"), sym("b16"), 28, 23, 21], __th_109);
    let __th_111 = xa_r5a_lpf_apply(3, 28, true, __th_110);
    let __th_112 = cons(vec![sym("v-mov"), 28, 24], __th_111);
    let __th_113 = cons(vec![sym("v-bsl"), sym("b16"), 28, 22, 20], __th_112);
    let __th_114 = xa_r5a_lpf_apply(4, 28, None, __th_113);
    let __th_115 = cons(vec![sym("cbz"), 12, ldone], __th_114);
    let __th_116 = cons(vec![sym("movz"), 14, 1, 0], __th_115);
    let __th_117 = cons(xa_r5a_r2(1308756992, 28, 14), __th_116);
    let __th_118 = cons(xa_r5a_r2(252224512, 18, 20), __th_117);
    let __th_119 = cons(xa_r5a_r2(1325966336, 19, 20), __th_118);
    let __th_120 = cons(vec![sym("v-add"), sym("h8"), 18, 18, 28], __th_119);
    let __th_121 = cons(vec![sym("v-add"), sym("h8"), 19, 19, 28], __th_120);
    let __th_122 = cons(xa_r5a_r2(1327432704, 18, 18), __th_121);
    let __th_123 = cons(xa_r5a_r2(1327432704, 19, 19), __th_122);
    let __th_124 = cons(xa_r5a_r2(237062144, 20, 18), __th_123);
    let __th_125 = cons(xa_r5a_r2(1310803968, 20, 19), __th_124);
    let __th_126 = xa_r5a_lpf_apply(2, 20, true, __th_125);
    let __th_127 = xa_r5a_lpf_apply(5, 20, None, __th_126);
    cons(vec![sym("lbl"), ldone], __th_127)
}

/// Store 8 transposed V-chunk rows from v0..v7 into [x7 + r*x2]: kind 0=all-HEV (2B), 1=Inner (4B), 2=MB (6B).
// local
fn xa_r5a_lpf_vst_loop(r: Val, kind: Val, acc: Val) -> Val {
    if (r >= 8) {
        acc
    } else {
        let a0 = cons(xa_r5a_r2(1309162496, 14, r), acc);
        xa_r5a_lpf_vst_loop((r + 1), kind, (if (kind == 0) { {
            let __th_1 = a0;
            let __th_2 = cons(vec![sym("ubfm"), 14, 14, 24, 63], __th_1);
            let __th_3 = cons(vec![sym("sub-i"), 13, 7, 1], __th_2);
            let __th_4 = cons(vec![sym("str-h"), 14, 13, 0], __th_3);
            cons(vec![sym("add-r"), 7, 7, 2], __th_4)
        } } else { (if (kind == 1) { {
            let __th_1 = a0;
            let __th_2 = cons(vec![sym("ubfm"), 14, 14, 16, 63], __th_1);
            let __th_3 = cons(vec![sym("sub-i"), 13, 7, 2], __th_2);
            let __th_4 = cons(vec![sym("str-w"), 14, 13, 0], __th_3);
            cons(vec![sym("add-r"), 7, 7, 2], __th_4)
        } } else { {
            let __th_1 = a0;
            let __th_2 = cons(vec![sym("ubfm"), 14, 14, 8, 63], __th_1);
            let __th_3 = cons(vec![sym("sub-i"), 13, 7, 3], __th_2);
            let __th_4 = cons(vec![sym("str-w"), 14, 13, 0], __th_3);
            let __th_5 = cons(vec![sym("ubfm"), 14, 14, 32, 63], __th_4);
            let __th_6 = cons(vec![sym("add-i"), 13, 7, 1], __th_5);
            let __th_7 = cons(vec![sym("str-h"), 14, 13, 0], __th_6);
            cons(vec![sym("add-r"), 7, 7, 2], __th_7)
        } }) }))
    }
}

/// Emit `rt_r5_vp8_lpf_hw(x0=mcm, x1=dp, x2=stride, x3=blh) -> x0=cnt` (full NEON H-16/H-8/V-16/V-8, zero x16).
// local
fn xa_r5a_vp8_lpf_ir(lbl: Val) -> Val {
    reverse(
        {
            let __th_1 = vec![vec![sym("lbl"), lbl]];
            let __th_2 = cons(vec![sym("ubfm"), 4, 0, 4, 11], __th_1);
            let __th_3 = cons(vec![sym("ubfm"), 5, 3, 8, 15], __th_2);
            let __th_4 = cons(vec![sym("ubfm"), 6, 3, 16, 23], __th_3);
            let __th_5 = cons(vec![sym("ubfm"), 6, 6, 63, 62], __th_4);
            let __th_6 = cons(vec![sym("add-i"), 6, 6, 1], __th_5);
            let __th_7 = cons(vec![sym("ubfm"), 8, 3, 0, 7], __th_6);
            let __th_8 = cons(vec![sym("ubfm"), 0, 0, 0, 3], __th_7);
            let __th_9 = cons(vec![sym("movz"), 10, 0, 0], __th_8);
            let __th_10 = cons(vec![sym("cmp-i"), 0, 2], __th_9);
            let __th_11 = cons(vec![sym("bcond"), "hs", ".Lr5l_m0"], __th_10);
            let __th_12 = cons(vec![sym("movz"), 10, 1, 0], __th_11);
            let __th_13 = cons(vec![sym("lbl"), ".Lr5l_m0"], __th_12);
            let __th_14 = cons(vec![sym("ubfm"), 9, 0, 0, 0], __th_13);
            let __th_15 = cons(vec![sym("cbnz"), 9, ".Lr5l_v"], __th_14);
            let __th_16 = cons(vec![sym("sub-r"), 7, 1, 2], __th_15);
            let __th_17 = cons(vec![sym("sub-r"), 7, 7, 2], __th_16);
            let __th_18 = cons(vec![sym("sub-r"), 7, 7, 2], __th_17);
            let __th_19 = cons(vec![sym("sub-r"), 7, 7, 2], __th_18);
            let __th_20 = cons(vec![sym("cmp-i"), 4, 16], __th_19);
            let __th_21 = cons(vec![sym("bcond"), "ne", ".Lr5l_h8ld"], __th_20);
            let __th_22 = cons(vec![sym("ldr-q"), 0, 7, 0], __th_21);
            let __th_23 = cons(vec![sym("add-r"), 7, 7, 2], __th_22);
            let __th_24 = cons(vec![sym("ldr-q"), 1, 7, 0], __th_23);
            let __th_25 = cons(vec![sym("add-r"), 7, 7, 2], __th_24);
            let __th_26 = cons(vec![sym("ldr-q"), 2, 7, 0], __th_25);
            let __th_27 = cons(vec![sym("add-r"), 7, 7, 2], __th_26);
            let __th_28 = cons(vec![sym("ldr-q"), 3, 7, 0], __th_27);
            let __th_29 = cons(vec![sym("add-r"), 7, 7, 2], __th_28);
            let __th_30 = cons(vec![sym("ldr-q"), 4, 7, 0], __th_29);
            let __th_31 = cons(vec![sym("add-r"), 7, 7, 2], __th_30);
            let __th_32 = cons(vec![sym("ldr-q"), 5, 7, 0], __th_31);
            let __th_33 = cons(vec![sym("add-r"), 7, 7, 2], __th_32);
            let __th_34 = cons(vec![sym("ldr-q"), 6, 7, 0], __th_33);
            let __th_35 = cons(vec![sym("add-r"), 7, 7, 2], __th_34);
            let __th_36 = cons(vec![sym("ldr-q"), 7, 7, 0], __th_35);
            let __th_37 = cons(vec![sym("b"), ".Lr5l_hcore"], __th_36);
            let __th_38 = cons(vec![sym("lbl"), ".Lr5l_h8ld"], __th_37);
            let __th_39 = cons(xa_r5a_r2(4248829952, 0, 7), __th_38);
            let __th_40 = cons(vec![sym("add-r"), 7, 7, 2], __th_39);
            let __th_41 = cons(xa_r5a_r2(4248829952, 1, 7), __th_40);
            let __th_42 = cons(vec![sym("add-r"), 7, 7, 2], __th_41);
            let __th_43 = cons(xa_r5a_r2(4248829952, 2, 7), __th_42);
            let __th_44 = cons(vec![sym("add-r"), 7, 7, 2], __th_43);
            let __th_45 = cons(xa_r5a_r2(4248829952, 3, 7), __th_44);
            let __th_46 = cons(vec![sym("add-r"), 7, 7, 2], __th_45);
            let __th_47 = cons(xa_r5a_r2(4248829952, 4, 7), __th_46);
            let __th_48 = cons(vec![sym("add-r"), 7, 7, 2], __th_47);
            let __th_49 = cons(xa_r5a_r2(4248829952, 5, 7), __th_48);
            let __th_50 = cons(vec![sym("add-r"), 7, 7, 2], __th_49);
            let __th_51 = cons(xa_r5a_r2(4248829952, 6, 7), __th_50);
            let __th_52 = cons(vec![sym("add-r"), 7, 7, 2], __th_51);
            let __th_53 = cons(xa_r5a_r2(4248829952, 7, 7), __th_52);
            let __th_54 = cons(vec![sym("lbl"), ".Lr5l_hcore"], __th_53);
            let __th_55 = xa_r5a_lpf_core(".Lr5l_h", ".Lr5l_ret", None, __th_54);
            let __th_56 = cons(vec![sym("sub-r"), 7, 1, 2], __th_55);
            let __th_57 = cons(vec![sym("sub-r"), 7, 7, 2], __th_56);
            let __th_58 = cons(vec![sym("sub-r"), 7, 7, 2], __th_57);
            let __th_59 = cons(vec![sym("cmp-i"), 4, 16], __th_58);
            let __th_60 = cons(vec![sym("bcond"), "ne", ".Lr5l_h8st"], __th_59);
            let __th_61 = cons(vec![sym("cbz"), 12, ".Lr5l_h16hev"], __th_60);
            let __th_62 = cons(vec![sym("cbz"), 10, ".Lr5l_h16in"], __th_61);
            let __th_63 = cons(vec![sym("str-q"), 1, 7, 0], __th_62);
            let __th_64 = cons(vec![sym("lbl"), ".Lr5l_h16in"], __th_63);
            let __th_65 = cons(vec![sym("add-r"), 7, 7, 2], __th_64);
            let __th_66 = cons(vec![sym("str-q"), 2, 7, 0], __th_65);
            let __th_67 = cons(vec![sym("add-r"), 7, 7, 2], __th_66);
            let __th_68 = cons(vec![sym("str-q"), 3, 7, 0], __th_67);
            let __th_69 = cons(vec![sym("add-r"), 7, 7, 2], __th_68);
            let __th_70 = cons(vec![sym("str-q"), 4, 7, 0], __th_69);
            let __th_71 = cons(vec![sym("add-r"), 7, 7, 2], __th_70);
            let __th_72 = cons(vec![sym("str-q"), 5, 7, 0], __th_71);
            let __th_73 = cons(vec![sym("cbz"), 10, ".Lr5l_ret"], __th_72);
            let __th_74 = cons(vec![sym("add-r"), 7, 7, 2], __th_73);
            let __th_75 = cons(vec![sym("str-q"), 6, 7, 0], __th_74);
            let __th_76 = cons(vec![sym("b"), ".Lr5l_ret"], __th_75);
            let __th_77 = cons(vec![sym("lbl"), ".Lr5l_h16hev"], __th_76);
            let __th_78 = cons(vec![sym("add-r"), 7, 7, 2], __th_77);
            let __th_79 = cons(vec![sym("add-r"), 7, 7, 2], __th_78);
            let __th_80 = cons(vec![sym("str-q"), 3, 7, 0], __th_79);
            let __th_81 = cons(vec![sym("add-r"), 7, 7, 2], __th_80);
            let __th_82 = cons(vec![sym("str-q"), 4, 7, 0], __th_81);
            let __th_83 = cons(vec![sym("b"), ".Lr5l_ret"], __th_82);
            let __th_84 = cons(vec![sym("lbl"), ".Lr5l_h8st"], __th_83);
            let __th_85 = cons(vec![sym("cbz"), 12, ".Lr5l_h8hev"], __th_84);
            let __th_86 = cons(vec![sym("cbz"), 10, ".Lr5l_h8in"], __th_85);
            let __th_87 = cons(xa_r5a_r2(4244635648, 1, 7), __th_86);
            let __th_88 = cons(vec![sym("lbl"), ".Lr5l_h8in"], __th_87);
            let __th_89 = cons(vec![sym("add-r"), 7, 7, 2], __th_88);
            let __th_90 = cons(xa_r5a_r2(4244635648, 2, 7), __th_89);
            let __th_91 = cons(vec![sym("add-r"), 7, 7, 2], __th_90);
            let __th_92 = cons(xa_r5a_r2(4244635648, 3, 7), __th_91);
            let __th_93 = cons(vec![sym("add-r"), 7, 7, 2], __th_92);
            let __th_94 = cons(xa_r5a_r2(4244635648, 4, 7), __th_93);
            let __th_95 = cons(vec![sym("add-r"), 7, 7, 2], __th_94);
            let __th_96 = cons(xa_r5a_r2(4244635648, 5, 7), __th_95);
            let __th_97 = cons(vec![sym("cbz"), 10, ".Lr5l_ret"], __th_96);
            let __th_98 = cons(vec![sym("add-r"), 7, 7, 2], __th_97);
            let __th_99 = cons(xa_r5a_r2(4244635648, 6, 7), __th_98);
            let __th_100 = cons(vec![sym("b"), ".Lr5l_ret"], __th_99);
            let __th_101 = cons(vec![sym("lbl"), ".Lr5l_h8hev"], __th_100);
            let __th_102 = cons(vec![sym("add-r"), 7, 7, 2], __th_101);
            let __th_103 = cons(vec![sym("add-r"), 7, 7, 2], __th_102);
            let __th_104 = cons(xa_r5a_r2(4244635648, 3, 7), __th_103);
            let __th_105 = cons(vec![sym("add-r"), 7, 7, 2], __th_104);
            let __th_106 = cons(xa_r5a_r2(4244635648, 4, 7), __th_105);
            let __th_107 = cons(vec![sym("b"), ".Lr5l_ret"], __th_106);
            let __th_108 = cons(vec![sym("lbl"), ".Lr5l_v"], __th_107);
            let __th_109 = cons(vec![sym("ubfm"), 11, 4, 3, 63], __th_108);
            let __th_110 = cons(vec![sym("lbl"), ".Lr5l_vlp"], __th_109);
            let __th_111 = cons(vec![sym("sub-i"), 7, 1, 4], __th_110);
            let __th_112 = cons(xa_r5a_r2(4248829952, 0, 7), __th_111);
            let __th_113 = cons(vec![sym("add-r"), 7, 7, 2], __th_112);
            let __th_114 = cons(xa_r5a_r2(4248829952, 1, 7), __th_113);
            let __th_115 = cons(vec![sym("add-r"), 7, 7, 2], __th_114);
            let __th_116 = cons(xa_r5a_r2(4248829952, 2, 7), __th_115);
            let __th_117 = cons(vec![sym("add-r"), 7, 7, 2], __th_116);
            let __th_118 = cons(xa_r5a_r2(4248829952, 3, 7), __th_117);
            let __th_119 = cons(vec![sym("add-r"), 7, 7, 2], __th_118);
            let __th_120 = cons(xa_r5a_r2(4248829952, 4, 7), __th_119);
            let __th_121 = cons(vec![sym("add-r"), 7, 7, 2], __th_120);
            let __th_122 = cons(xa_r5a_r2(4248829952, 5, 7), __th_121);
            let __th_123 = cons(vec![sym("add-r"), 7, 7, 2], __th_122);
            let __th_124 = cons(xa_r5a_r2(4248829952, 6, 7), __th_123);
            let __th_125 = cons(vec![sym("add-r"), 7, 7, 2], __th_124);
            let __th_126 = cons(xa_r5a_r2(4248829952, 7, 7), __th_125);
            let __th_127 = xa_r5a_lpf_tr8x8(__th_126);
            let __th_128 = xa_r5a_lpf_core(".Lr5l_v", ".Lr5l_vnxt", true, __th_127);
            let __th_129 = xa_r5a_lpf_tr8x8(__th_128);
            let __th_130 = cons(vec![sym("mov-rr"), 7, 1], __th_129);
            let __th_131 = cons(vec![sym("cbz"), 12, ".Lr5l_vhev"], __th_130);
            let __th_132 = cons(vec![sym("cbz"), 10, ".Lr5l_vin"], __th_131);
            let __th_133 = xa_r5a_lpf_vst_loop(0, 2, __th_132);
            let __th_134 = cons(vec![sym("b"), ".Lr5l_vnxt"], __th_133);
            let __th_135 = cons(vec![sym("lbl"), ".Lr5l_vin"], __th_134);
            let __th_136 = xa_r5a_lpf_vst_loop(0, 1, __th_135);
            let __th_137 = cons(vec![sym("b"), ".Lr5l_vnxt"], __th_136);
            let __th_138 = cons(vec![sym("lbl"), ".Lr5l_vhev"], __th_137);
            let __th_139 = xa_r5a_lpf_vst_loop(0, 0, __th_138);
            let __th_140 = cons(vec![sym("lbl"), ".Lr5l_vnxt"], __th_139);
            let __th_141 = cons(vec![sym("sub-i"), 11, 11, 1], __th_140);
            let __th_142 = cons(vec![sym("cbz"), 11, ".Lr5l_ret"], __th_141);
            let __th_143 = cons(vec![sym("ubfm"), 14, 2, 61, 60], __th_142);
            let __th_144 = cons(vec![sym("add-r"), 1, 1, 14], __th_143);
            let __th_145 = cons(vec![sym("b"), ".Lr5l_vlp"], __th_144);
            let __th_146 = cons(vec![sym("lbl"), ".Lr5l_ret"], __th_145);
            let __th_147 = cons(vec![sym("mov-rr"), 0, 4], __th_146);
            let __th_148 = cons(vec![sym("str-x"), 31, 28, 224], __th_147);
            cons(vec![sym("ret")], __th_148)
        }
    )
}

/// Dispatch R5 hand-assembled AArch64 NEON `a64-media-hw` routines by name (returns nil if not an R5 leaf).
pub fn xa_a64_r5_media_leaf_ir(fname: Val, lbl: Val) -> Val {
    if (fname == "rt_r5_png_unfilter_hw") {
        xa_r5a_png_unfilter_ir(lbl)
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

