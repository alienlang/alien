// [Alien pure view (ts) | 21 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Encode a 3-register ARMv8 instruction word `(base | rm<<16 | rn<<5 | rd)` as `(raw-u32 w)`. */
// local
function xaR5aR3(base: unknown, rd: unknown, rn: unknown, rm: unknown): unknown {
  return [sym("raw-u32"), (base | (al_wrap((rm << 16n)) | (al_wrap((rn << 5n)) | rd)))];
}

/** Encode a 2-register ARMv8 instruction word `(base | rn<<5 | rd)` as `(raw-u32 w)`. */
// local
function xaR5aR2(base: unknown, rd: unknown, rn: unknown): unknown {
  return [sym("raw-u32"), (base | (al_wrap((rn << 5n)) | rd))];
}

/** Emit exact 2-byte (bpp==2), 3-byte (bpp==3), or 4-byte (bpp==4) store of w12 to [x1], advance by x5 (bpp). */
// local
function xaR5aPngStPx(l23: unknown, lnext: unknown, lloop: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("cmp-i"), 5n, 4n], __th_1);
  const __th_3 = cons([sym("bcond"), "ne", l23], __th_2);
  const __th_4 = cons([sym("str-w"), 12n, 1n, 0n], __th_3);
  const __th_5 = cons([sym("b"), lnext], __th_4);
  const __th_6 = cons([sym("lbl"), l23], __th_5);
  const __th_7 = cons([sym("str-h"), 12n, 1n, 0n], __th_6);
  const __th_8 = cons([sym("cmp-i"), 5n, 2n], __th_7);
  const __th_9 = cons([sym("bcond"), "eq", lnext], __th_8);
  const __th_10 = cons([sym("ubfm"), 13n, 12n, 16n, 23n], __th_9);
  const __th_11 = cons([sym("str-b"), 13n, 1n, 2n], __th_10);
  const __th_12 = cons([sym("lbl"), lnext], __th_11);
  const __th_13 = cons([sym("add-r"), 1n, 1n, 5n], __th_12);
  const __th_14 = cons([sym("add-r"), 2n, 2n, 5n], __th_13);
  const __th_15 = cons([sym("add-r"), 3n, 3n, 5n], __th_14);
  const __th_16 = cons([sym("add-r"), 6n, 6n, 5n], __th_15);
  const __th_17 = cons([sym("add-i"), 7n, 6n, 4n], __th_16);
  const __th_18 = cons([sym("cmp-r"), 7n, 4n], __th_17);
  return cons([sym("bcond"), "ls", lloop], __th_18);
}

/** Emit PNG bpp=1 tight register loops for Sub/FirstPaeth (1/6), Avg (3), FirstRowAvg (5, never loads pp), Paeth (4). */
// local
function xaR5aPngBpp1Onto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("lbl"), ".Lr5p_b1"], __th_1);
  const __th_3 = cons([sym("cbz"), 4n, ".Lr5p_zero"], __th_2);
  const __th_4 = cons([sym("cmp-i"), 0n, 1n], __th_3);
  const __th_5 = cons([sym("bcond"), "eq", ".Lr5p_b1sub"], __th_4);
  const __th_6 = cons([sym("cmp-i"), 0n, 6n], __th_5);
  const __th_7 = cons([sym("bcond"), "eq", ".Lr5p_b1sub"], __th_6);
  const __th_8 = cons([sym("cmp-i"), 0n, 3n], __th_7);
  const __th_9 = cons([sym("bcond"), "eq", ".Lr5p_b1avg"], __th_8);
  const __th_10 = cons([sym("cmp-i"), 0n, 5n], __th_9);
  const __th_11 = cons([sym("bcond"), "eq", ".Lr5p_b1favg"], __th_10);
  const __th_12 = cons([sym("cmp-i"), 0n, 4n], __th_11);
  const __th_13 = cons([sym("bcond"), "ne", ".Lr5p_zero"], __th_12);
  const __th_14 = cons([sym("movz"), 6n, 0n, 0n], __th_13);
  const __th_15 = cons([sym("movz"), 7n, 0n, 0n], __th_14);
  const __th_16 = cons([sym("mov-rr"), 8n, 4n], __th_15);
  const __th_17 = cons([sym("lbl"), ".Lr5p_b1plp"], __th_16);
  const __th_18 = cons([sym("ldr-b"), 9n, 3n, 0n], __th_17);
  const __th_19 = cons([sym("sub-r"), 10n, 9n, 7n], __th_18);
  const __th_20 = cons([sym("sub-r"), 11n, 6n, 7n], __th_19);
  const __th_21 = cons([sym("add-r"), 12n, 10n, 11n], __th_20);
  const __th_22 = cons([sym("cmp-i"), 10n, 0n], __th_21);
  const __th_23 = cons([sym("bcond"), "ge", ".Lr5p_b1pa"], __th_22);
  const __th_24 = cons([sym("sub-r"), 10n, 31n, 10n], __th_23);
  const __th_25 = cons([sym("lbl"), ".Lr5p_b1pa"], __th_24);
  const __th_26 = cons([sym("cmp-i"), 11n, 0n], __th_25);
  const __th_27 = cons([sym("bcond"), "ge", ".Lr5p_b1pb"], __th_26);
  const __th_28 = cons([sym("sub-r"), 11n, 31n, 11n], __th_27);
  const __th_29 = cons([sym("lbl"), ".Lr5p_b1pb"], __th_28);
  const __th_30 = cons([sym("cmp-i"), 12n, 0n], __th_29);
  const __th_31 = cons([sym("bcond"), "ge", ".Lr5p_b1pc"], __th_30);
  const __th_32 = cons([sym("sub-r"), 12n, 31n, 12n], __th_31);
  const __th_33 = cons([sym("lbl"), ".Lr5p_b1pc"], __th_32);
  const __th_34 = cons([sym("mov-rr"), 13n, 6n], __th_33);
  const __th_35 = cons([sym("cmp-r"), 11n, 10n], __th_34);
  const __th_36 = cons([sym("bcond"), "ge", ".Lr5p_b1nb"], __th_35);
  const __th_37 = cons([sym("mov-rr"), 10n, 11n], __th_36);
  const __th_38 = cons([sym("mov-rr"), 13n, 9n], __th_37);
  const __th_39 = cons([sym("lbl"), ".Lr5p_b1nb"], __th_38);
  const __th_40 = cons([sym("cmp-r"), 12n, 10n], __th_39);
  const __th_41 = cons([sym("bcond"), "ge", ".Lr5p_b1nc"], __th_40);
  const __th_42 = cons([sym("mov-rr"), 13n, 7n], __th_41);
  const __th_43 = cons([sym("lbl"), ".Lr5p_b1nc"], __th_42);
  const __th_44 = cons([sym("ldr-b"), 14n, 2n, 0n], __th_43);
  const __th_45 = cons([sym("add-r"), 13n, 13n, 14n], __th_44);
  const __th_46 = cons([sym("ubfm"), 6n, 13n, 0n, 7n], __th_45);
  const __th_47 = cons([sym("str-b"), 6n, 1n, 0n], __th_46);
  const __th_48 = cons([sym("mov-rr"), 7n, 9n], __th_47);
  const __th_49 = cons([sym("add-i"), 1n, 1n, 1n], __th_48);
  const __th_50 = cons([sym("add-i"), 2n, 2n, 1n], __th_49);
  const __th_51 = cons([sym("add-i"), 3n, 3n, 1n], __th_50);
  const __th_52 = cons([sym("sub-i"), 8n, 8n, 1n], __th_51);
  const __th_53 = cons([sym("cbnz"), 8n, ".Lr5p_b1plp"], __th_52);
  const __th_54 = cons([sym("mov-rr"), 0n, 4n], __th_53);
  const __th_55 = cons([sym("b"), ".Lr5p_ret"], __th_54);
  const __th_56 = cons([sym("lbl"), ".Lr5p_b1sub"], __th_55);
  const __th_57 = cons([sym("movz"), 6n, 0n, 0n], __th_56);
  const __th_58 = cons([sym("mov-rr"), 7n, 4n], __th_57);
  const __th_59 = cons([sym("lbl"), ".Lr5p_b1slp"], __th_58);
  const __th_60 = cons([sym("ldr-b"), 8n, 2n, 0n], __th_59);
  const __th_61 = cons([sym("add-r"), 6n, 6n, 8n], __th_60);
  const __th_62 = cons([sym("ubfm"), 6n, 6n, 0n, 7n], __th_61);
  const __th_63 = cons([sym("str-b"), 6n, 1n, 0n], __th_62);
  const __th_64 = cons([sym("add-i"), 1n, 1n, 1n], __th_63);
  const __th_65 = cons([sym("add-i"), 2n, 2n, 1n], __th_64);
  const __th_66 = cons([sym("sub-i"), 7n, 7n, 1n], __th_65);
  const __th_67 = cons([sym("cbnz"), 7n, ".Lr5p_b1slp"], __th_66);
  const __th_68 = cons([sym("mov-rr"), 0n, 4n], __th_67);
  const __th_69 = cons([sym("b"), ".Lr5p_ret"], __th_68);
  const __th_70 = cons([sym("lbl"), ".Lr5p_b1avg"], __th_69);
  const __th_71 = cons([sym("movz"), 6n, 0n, 0n], __th_70);
  const __th_72 = cons([sym("mov-rr"), 7n, 4n], __th_71);
  const __th_73 = cons([sym("lbl"), ".Lr5p_b1alp"], __th_72);
  const __th_74 = cons([sym("ldr-b"), 8n, 2n, 0n], __th_73);
  const __th_75 = cons([sym("ldr-b"), 9n, 3n, 0n], __th_74);
  const __th_76 = cons([sym("add-r"), 6n, 6n, 9n], __th_75);
  const __th_77 = cons([sym("ubfm"), 6n, 6n, 1n, 63n], __th_76);
  const __th_78 = cons([sym("add-r"), 6n, 6n, 8n], __th_77);
  const __th_79 = cons([sym("ubfm"), 6n, 6n, 0n, 7n], __th_78);
  const __th_80 = cons([sym("str-b"), 6n, 1n, 0n], __th_79);
  const __th_81 = cons([sym("add-i"), 1n, 1n, 1n], __th_80);
  const __th_82 = cons([sym("add-i"), 2n, 2n, 1n], __th_81);
  const __th_83 = cons([sym("add-i"), 3n, 3n, 1n], __th_82);
  const __th_84 = cons([sym("sub-i"), 7n, 7n, 1n], __th_83);
  const __th_85 = cons([sym("cbnz"), 7n, ".Lr5p_b1alp"], __th_84);
  const __th_86 = cons([sym("mov-rr"), 0n, 4n], __th_85);
  const __th_87 = cons([sym("b"), ".Lr5p_ret"], __th_86);
  const __th_88 = cons([sym("lbl"), ".Lr5p_b1favg"], __th_87);
  const __th_89 = cons([sym("movz"), 6n, 0n, 0n], __th_88);
  const __th_90 = cons([sym("mov-rr"), 7n, 4n], __th_89);
  const __th_91 = cons([sym("lbl"), ".Lr5p_b1flp"], __th_90);
  const __th_92 = cons([sym("ldr-b"), 8n, 2n, 0n], __th_91);
  const __th_93 = cons([sym("ubfm"), 6n, 6n, 1n, 63n], __th_92);
  const __th_94 = cons([sym("add-r"), 6n, 6n, 8n], __th_93);
  const __th_95 = cons([sym("ubfm"), 6n, 6n, 0n, 7n], __th_94);
  const __th_96 = cons([sym("str-b"), 6n, 1n, 0n], __th_95);
  const __th_97 = cons([sym("add-i"), 1n, 1n, 1n], __th_96);
  const __th_98 = cons([sym("add-i"), 2n, 2n, 1n], __th_97);
  const __th_99 = cons([sym("sub-i"), 7n, 7n, 1n], __th_98);
  const __th_100 = cons([sym("cbnz"), 7n, ".Lr5p_b1flp"], __th_99);
  const __th_101 = cons([sym("mov-rr"), 0n, 4n], __th_100);
  return cons([sym("b"), ".Lr5p_ret"], __th_101);
}

/**
 * Emit `rt_r5_png_unfilter_hw(x0=fbm, x1=dp, x2=rp, x3=pp, x4=rb) -> x0=done`.
 * NEON Up (16B/iter across all bpp), bpp=1 tight loops, and bpp in {2, 3, 4} Sub/Avg/FirstAvg/Paeth.
 */
// local
function xaR5aPngUnfilterIr(lbl: unknown): unknown {
  return reverse(
    (() => {
      const __th_1 = [[sym("lbl"), lbl]];
      const __th_2 = cons([sym("ubfm"), 5n, 0n, 4n, 7n], __th_1);
      const __th_3 = cons([sym("ubfm"), 0n, 0n, 0n, 3n], __th_2);
      const __th_4 = cons([sym("cmp-i"), 0n, 2n], __th_3);
      const __th_5 = cons([sym("bcond"), "eq", ".Lr5p_up"], __th_4);
      const __th_6 = cons([sym("cmp-i"), 5n, 1n], __th_5);
      const __th_7 = cons([sym("bcond"), "eq", ".Lr5p_b1"], __th_6);
      const __th_8 = cons([sym("cmp-i"), 4n, 4n], __th_7);
      const __th_9 = cons([sym("bcond"), "lo", ".Lr5p_zero"], __th_8);
      const __th_10 = cons([sym("cmp-i"), 5n, 2n], __th_9);
      const __th_11 = cons([sym("bcond"), "eq", ".Lr5p_ok"], __th_10);
      const __th_12 = cons([sym("cmp-i"), 5n, 3n], __th_11);
      const __th_13 = cons([sym("bcond"), "eq", ".Lr5p_ok"], __th_12);
      const __th_14 = cons([sym("cmp-i"), 5n, 4n], __th_13);
      const __th_15 = cons([sym("bcond"), "ne", ".Lr5p_zero"], __th_14);
      const __th_16 = cons([sym("lbl"), ".Lr5p_ok"], __th_15);
      const __th_17 = cons([sym("cmp-i"), 0n, 4n], __th_16);
      const __th_18 = cons([sym("bcond"), "eq", ".Lr5p_paeth"], __th_17);
      const __th_19 = cons([sym("cmp-i"), 0n, 1n], __th_18);
      const __th_20 = cons([sym("bcond"), "eq", ".Lr5p_sub"], __th_19);
      const __th_21 = cons([sym("cmp-i"), 0n, 6n], __th_20);
      const __th_22 = cons([sym("bcond"), "eq", ".Lr5p_sub"], __th_21);
      const __th_23 = cons([sym("cmp-i"), 0n, 3n], __th_22);
      const __th_24 = cons([sym("bcond"), "eq", ".Lr5p_avg"], __th_23);
      const __th_25 = cons([sym("cmp-i"), 0n, 5n], __th_24);
      const __th_26 = cons([sym("bcond"), "eq", ".Lr5p_favg"], __th_25);
      const __th_27 = cons([sym("b"), ".Lr5p_zero"], __th_26);
      const __th_28 = cons([sym("lbl"), ".Lr5p_up"], __th_27);
      const __th_29 = cons([sym("cmp-i"), 4n, 16n], __th_28);
      const __th_30 = cons([sym("bcond"), "lo", ".Lr5p_zero"], __th_29);
      const __th_31 = cons([sym("ubfm"), 6n, 4n, 4n, 63n], __th_30);
      const __th_32 = cons([sym("ubfm"), 6n, 6n, 60n, 59n], __th_31);
      const __th_33 = cons([sym("mov-rr"), 0n, 6n], __th_32);
      const __th_34 = cons([sym("lbl"), ".Lr5p_uplp"], __th_33);
      const __th_35 = cons(xaR5aR2(1019282432n, 0n, 2n), __th_34);
      const __th_36 = cons(xaR5aR2(1019282432n, 1n, 3n), __th_35);
      const __th_37 = cons([sym("v-add"), sym("b16"), 0n, 0n, 1n], __th_36);
      const __th_38 = cons(xaR5aR2(1015088128n, 0n, 1n), __th_37);
      const __th_39 = cons([sym("sub-i"), 6n, 6n, 16n], __th_38);
      const __th_40 = cons([sym("cbnz"), 6n, ".Lr5p_uplp"], __th_39);
      const __th_41 = cons([sym("b"), ".Lr5p_ret"], __th_40);
      const __th_42 = cons([sym("lbl"), ".Lr5p_sub"], __th_41);
      const __th_43 = cons([sym("v-movi0"), 0n], __th_42);
      const __th_44 = cons([sym("movz"), 6n, 0n, 0n], __th_43);
      const __th_45 = cons([sym("lbl"), ".Lr5p_sublp"], __th_44);
      const __th_46 = cons(xaR5aR2(3175088128n, 1n, 2n), __th_45);
      const __th_47 = cons([sym("v-add"), sym("b16"), 0n, 0n, 1n], __th_46);
      const __th_48 = cons([sym("v-umov-s"), 12n, 0n, 0n], __th_47);
      const __th_49 = xaR5aPngStPx(".Lr5p_sub4", ".Lr5p_subn", ".Lr5p_sublp", __th_48);
      const __th_50 = cons([sym("mov-rr"), 0n, 6n], __th_49);
      const __th_51 = cons([sym("b"), ".Lr5p_ret"], __th_50);
      const __th_52 = cons([sym("lbl"), ".Lr5p_avg"], __th_51);
      const __th_53 = cons([sym("v-movi0"), 0n], __th_52);
      const __th_54 = cons([sym("movz"), 6n, 0n, 0n], __th_53);
      const __th_55 = cons([sym("lbl"), ".Lr5p_avglp"], __th_54);
      const __th_56 = cons(xaR5aR2(3175088128n, 1n, 2n), __th_55);
      const __th_57 = cons(xaR5aR2(3175088128n, 2n, 3n), __th_56);
      const __th_58 = cons(xaR5aR3(1847591936n, 0n, 0n, 2n), __th_57);
      const __th_59 = cons([sym("v-add"), sym("b16"), 0n, 0n, 1n], __th_58);
      const __th_60 = cons([sym("v-umov-s"), 12n, 0n, 0n], __th_59);
      const __th_61 = xaR5aPngStPx(".Lr5p_avg4", ".Lr5p_avgn", ".Lr5p_avglp", __th_60);
      const __th_62 = cons([sym("mov-rr"), 0n, 6n], __th_61);
      const __th_63 = cons([sym("b"), ".Lr5p_ret"], __th_62);
      const __th_64 = cons([sym("lbl"), ".Lr5p_favg"], __th_63);
      const __th_65 = cons([sym("v-movi0"), 0n], __th_64);
      const __th_66 = cons([sym("v-movi0"), 2n], __th_65);
      const __th_67 = cons([sym("movz"), 6n, 0n, 0n], __th_66);
      const __th_68 = cons([sym("lbl"), ".Lr5p_favglp"], __th_67);
      const __th_69 = cons(xaR5aR2(3175088128n, 1n, 2n), __th_68);
      const __th_70 = cons(xaR5aR3(1847591936n, 0n, 0n, 2n), __th_69);
      const __th_71 = cons([sym("v-add"), sym("b16"), 0n, 0n, 1n], __th_70);
      const __th_72 = cons([sym("v-umov-s"), 12n, 0n, 0n], __th_71);
      const __th_73 = xaR5aPngStPx(".Lr5p_favg4", ".Lr5p_favgn", ".Lr5p_favglp", __th_72);
      const __th_74 = cons([sym("mov-rr"), 0n, 6n], __th_73);
      const __th_75 = cons([sym("b"), ".Lr5p_ret"], __th_74);
      const __th_76 = cons([sym("lbl"), ".Lr5p_paeth"], __th_75);
      const __th_77 = cons([sym("v-movi0"), 0n], __th_76);
      const __th_78 = cons([sym("v-movi0"), 1n], __th_77);
      const __th_79 = cons([sym("movz"), 6n, 0n, 0n], __th_78);
      const __th_80 = cons([sym("lbl"), ".Lr5p_plp"], __th_79);
      const __th_81 = cons(xaR5aR2(3175088128n, 2n, 2n), __th_80);
      const __th_82 = cons(xaR5aR2(3175088128n, 3n, 3n), __th_81);
      const __th_83 = cons(xaR5aR2(789095424n, 16n, 2n), __th_82);
      const __th_84 = cons(xaR5aR2(789095424n, 17n, 3n), __th_83);
      const __th_85 = cons([sym("v-sub"), sym("h8"), 4n, 17n, 1n], __th_84);
      const __th_86 = cons([sym("v-sub"), sym("h8"), 5n, 0n, 1n], __th_85);
      const __th_87 = cons([sym("v-add"), sym("h8"), 6n, 4n, 5n], __th_86);
      const __th_88 = cons(xaR5aR2(1314961408n, 4n, 4n), __th_87);
      const __th_89 = cons(xaR5aR2(1314961408n, 5n, 5n), __th_88);
      const __th_90 = cons(xaR5aR2(1314961408n, 6n, 6n), __th_89);
      const __th_91 = cons([sym("v-smin"), sym("h8"), 7n, 4n, 5n], __th_90);
      const __th_92 = cons([sym("v-smin"), sym("h8"), 7n, 7n, 6n], __th_91);
      const __th_93 = cons([sym("v-cmeq"), sym("h8"), 18n, 4n, 7n], __th_92);
      const __th_94 = cons([sym("v-cmeq"), sym("h8"), 19n, 5n, 7n], __th_93);
      const __th_95 = cons([sym("v-bsl"), sym("b16"), 19n, 17n, 1n], __th_94);
      const __th_96 = cons([sym("v-bsl"), sym("b16"), 18n, 0n, 19n], __th_95);
      const __th_97 = cons([sym("v-add"), sym("h8"), 18n, 16n, 18n], __th_96);
      const __th_98 = cons(xaR5aR2(237053952n, 20n, 18n), __th_97);
      const __th_99 = cons(xaR5aR2(789095424n, 0n, 20n), __th_98);
      const __th_100 = cons([sym("v-mov"), 1n, 17n], __th_99);
      const __th_101 = cons([sym("v-umov-s"), 12n, 20n, 0n], __th_100);
      const __th_102 = xaR5aPngStPx(".Lr5p_p4", ".Lr5p_pn", ".Lr5p_plp", __th_101);
      const __th_103 = cons([sym("mov-rr"), 0n, 6n], __th_102);
      const __th_104 = cons([sym("b"), ".Lr5p_ret"], __th_103);
      const __th_105 = xaR5aPngBpp1Onto(__th_104);
      const __th_106 = cons([sym("lbl"), ".Lr5p_zero"], __th_105);
      const __th_107 = cons([sym("movz"), 0n, 0n, 0n], __th_106);
      const __th_108 = cons([sym("lbl"), ".Lr5p_ret"], __th_107);
      const __th_109 = cons([sym("str-x"), 31n, 28n, 224n], __th_108);
      return cons([sym("ret")], __th_109);
    })()
  );
}

/** Emit NEON VP8L remaining serial modes 5, 6, 10 (uhadd) and 12, 13 (uxtl + sqxtun exact clamp). */
// local
function xaR5aVp8lExtOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("lbl"), ".Lr5v_m5"], __th_1);
  const __th_3 = cons([sym("mov-rr"), 0n, 3n], __th_2);
  const __th_4 = cons([sym("sub-i"), 8n, 1n, 4n], __th_3);
  const __th_5 = cons(xaR5aR2(3175088128n, 0n, 8n), __th_4);
  const __th_6 = cons([sym("lbl"), ".Lr5v_m5lp"], __th_5);
  const __th_7 = cons([sym("add-i"), 8n, 2n, 8n], __th_6);
  const __th_8 = cons(xaR5aR2(3175088128n, 1n, 8n), __th_7);
  const __th_9 = cons([sym("add-i"), 8n, 2n, 4n], __th_8);
  const __th_10 = cons(xaR5aR2(3175088128n, 2n, 8n), __th_9);
  const __th_11 = cons(xaR5aR2(3175088128n, 3n, 1n), __th_10);
  const __th_12 = cons(xaR5aR3(1847591936n, 0n, 0n, 1n), __th_11);
  const __th_13 = cons(xaR5aR3(1847591936n, 0n, 0n, 2n), __th_12);
  const __th_14 = cons([sym("v-add"), sym("b16"), 0n, 0n, 3n], __th_13);
  const __th_15 = cons(xaR5aR2(3170893824n, 0n, 1n), __th_14);
  const __th_16 = cons([sym("add-i"), 1n, 1n, 4n], __th_15);
  const __th_17 = cons([sym("add-i"), 2n, 2n, 4n], __th_16);
  const __th_18 = cons([sym("sub-i"), 3n, 3n, 1n], __th_17);
  const __th_19 = cons([sym("cbnz"), 3n, ".Lr5v_m5lp"], __th_18);
  const __th_20 = cons([sym("b"), ".Lr5v_ret"], __th_19);
  const __th_21 = cons([sym("lbl"), ".Lr5v_m6"], __th_20);
  const __th_22 = cons([sym("mov-rr"), 0n, 3n], __th_21);
  const __th_23 = cons([sym("sub-i"), 8n, 1n, 4n], __th_22);
  const __th_24 = cons(xaR5aR2(3175088128n, 0n, 8n), __th_23);
  const __th_25 = cons([sym("lbl"), ".Lr5v_m6lp"], __th_24);
  const __th_26 = cons(xaR5aR2(3175088128n, 1n, 2n), __th_25);
  const __th_27 = cons(xaR5aR2(3175088128n, 3n, 1n), __th_26);
  const __th_28 = cons(xaR5aR3(1847591936n, 0n, 0n, 1n), __th_27);
  const __th_29 = cons([sym("v-add"), sym("b16"), 0n, 0n, 3n], __th_28);
  const __th_30 = cons(xaR5aR2(3170893824n, 0n, 1n), __th_29);
  const __th_31 = cons([sym("add-i"), 1n, 1n, 4n], __th_30);
  const __th_32 = cons([sym("add-i"), 2n, 2n, 4n], __th_31);
  const __th_33 = cons([sym("sub-i"), 3n, 3n, 1n], __th_32);
  const __th_34 = cons([sym("cbnz"), 3n, ".Lr5v_m6lp"], __th_33);
  const __th_35 = cons([sym("b"), ".Lr5v_ret"], __th_34);
  const __th_36 = cons([sym("lbl"), ".Lr5v_m10"], __th_35);
  const __th_37 = cons([sym("mov-rr"), 0n, 3n], __th_36);
  const __th_38 = cons([sym("sub-i"), 8n, 1n, 4n], __th_37);
  const __th_39 = cons(xaR5aR2(3175088128n, 0n, 8n), __th_38);
  const __th_40 = cons([sym("lbl"), ".Lr5v_m10lp"], __th_39);
  const __th_41 = cons(xaR5aR2(3175088128n, 1n, 2n), __th_40);
  const __th_42 = cons([sym("add-i"), 8n, 2n, 4n], __th_41);
  const __th_43 = cons(xaR5aR2(3175088128n, 2n, 8n), __th_42);
  const __th_44 = cons([sym("add-i"), 8n, 2n, 8n], __th_43);
  const __th_45 = cons(xaR5aR2(3175088128n, 4n, 8n), __th_44);
  const __th_46 = cons(xaR5aR2(3175088128n, 3n, 1n), __th_45);
  const __th_47 = cons(xaR5aR3(1847591936n, 0n, 0n, 1n), __th_46);
  const __th_48 = cons(xaR5aR3(1847591936n, 2n, 2n, 4n), __th_47);
  const __th_49 = cons(xaR5aR3(1847591936n, 0n, 0n, 2n), __th_48);
  const __th_50 = cons([sym("v-add"), sym("b16"), 0n, 0n, 3n], __th_49);
  const __th_51 = cons(xaR5aR2(3170893824n, 0n, 1n), __th_50);
  const __th_52 = cons([sym("add-i"), 1n, 1n, 4n], __th_51);
  const __th_53 = cons([sym("add-i"), 2n, 2n, 4n], __th_52);
  const __th_54 = cons([sym("sub-i"), 3n, 3n, 1n], __th_53);
  const __th_55 = cons([sym("cbnz"), 3n, ".Lr5v_m10lp"], __th_54);
  const __th_56 = cons([sym("b"), ".Lr5v_ret"], __th_55);
  const __th_57 = cons([sym("lbl"), ".Lr5v_m12"], __th_56);
  const __th_58 = cons([sym("mov-rr"), 0n, 3n], __th_57);
  const __th_59 = cons([sym("sub-i"), 8n, 1n, 4n], __th_58);
  const __th_60 = cons(xaR5aR2(3175088128n, 0n, 8n), __th_59);
  const __th_61 = cons([sym("lbl"), ".Lr5v_m12lp"], __th_60);
  const __th_62 = cons(xaR5aR2(3175088128n, 1n, 2n), __th_61);
  const __th_63 = cons([sym("add-i"), 8n, 2n, 4n], __th_62);
  const __th_64 = cons(xaR5aR2(3175088128n, 2n, 8n), __th_63);
  const __th_65 = cons(xaR5aR2(3175088128n, 3n, 1n), __th_64);
  const __th_66 = cons(xaR5aR2(789095424n, 0n, 0n), __th_65);
  const __th_67 = cons(xaR5aR2(789095424n, 1n, 1n), __th_66);
  const __th_68 = cons(xaR5aR2(789095424n, 2n, 2n), __th_67);
  const __th_69 = cons([sym("v-add"), sym("h8"), 0n, 0n, 2n], __th_68);
  const __th_70 = cons([sym("v-sub"), sym("h8"), 0n, 0n, 1n], __th_69);
  const __th_71 = cons(xaR5aR2(773924864n, 0n, 0n), __th_70);
  const __th_72 = cons([sym("v-add"), sym("b16"), 0n, 0n, 3n], __th_71);
  const __th_73 = cons(xaR5aR2(3170893824n, 0n, 1n), __th_72);
  const __th_74 = cons([sym("add-i"), 1n, 1n, 4n], __th_73);
  const __th_75 = cons([sym("add-i"), 2n, 2n, 4n], __th_74);
  const __th_76 = cons([sym("sub-i"), 3n, 3n, 1n], __th_75);
  const __th_77 = cons([sym("cbnz"), 3n, ".Lr5v_m12lp"], __th_76);
  const __th_78 = cons([sym("b"), ".Lr5v_ret"], __th_77);
  const __th_79 = cons([sym("lbl"), ".Lr5v_m13"], __th_78);
  const __th_80 = cons([sym("mov-rr"), 0n, 3n], __th_79);
  const __th_81 = cons([sym("sub-i"), 8n, 1n, 4n], __th_80);
  const __th_82 = cons(xaR5aR2(3175088128n, 0n, 8n), __th_81);
  const __th_83 = cons([sym("lbl"), ".Lr5v_m13lp"], __th_82);
  const __th_84 = cons(xaR5aR2(3175088128n, 1n, 2n), __th_83);
  const __th_85 = cons([sym("add-i"), 8n, 2n, 4n], __th_84);
  const __th_86 = cons(xaR5aR2(3175088128n, 2n, 8n), __th_85);
  const __th_87 = cons(xaR5aR2(3175088128n, 3n, 1n), __th_86);
  const __th_88 = cons(xaR5aR3(1847591936n, 0n, 0n, 2n), __th_87);
  const __th_89 = cons(xaR5aR2(789095424n, 0n, 0n), __th_88);
  const __th_90 = cons(xaR5aR2(789095424n, 1n, 1n), __th_89);
  const __th_91 = cons([sym("v-sub"), sym("h8"), 4n, 0n, 1n], __th_90);
  const __th_92 = cons([sym("v-ushr"), sym("h8"), 5n, 4n, 15n], __th_91);
  const __th_93 = cons([sym("v-add"), sym("h8"), 4n, 4n, 5n], __th_92);
  const __th_94 = cons([sym("v-sshr"), sym("h8"), 4n, 4n, 1n], __th_93);
  const __th_95 = cons([sym("v-add"), sym("h8"), 0n, 0n, 4n], __th_94);
  const __th_96 = cons(xaR5aR2(773924864n, 0n, 0n), __th_95);
  const __th_97 = cons([sym("v-add"), sym("b16"), 0n, 0n, 3n], __th_96);
  const __th_98 = cons(xaR5aR2(3170893824n, 0n, 1n), __th_97);
  const __th_99 = cons([sym("add-i"), 1n, 1n, 4n], __th_98);
  const __th_100 = cons([sym("add-i"), 2n, 2n, 4n], __th_99);
  const __th_101 = cons([sym("sub-i"), 3n, 3n, 1n], __th_100);
  const __th_102 = cons([sym("cbnz"), 3n, ".Lr5v_m13lp"], __th_101);
  return cons([sym("b"), ".Lr5v_ret"], __th_102);
}

/**
 * Emit `rt_r5_vp8l_xform_hw(x0=opm, x1=dp, x2=pp, x3=px) -> x0=done`.
 * NEON op 0 (SubtractGreen), parallel ops 2/3/4/8/9 (4px/iter), and ALL serial ops 1,5,6,7,10,11,12,13.
 */
// local
function xaR5aVp8lXformIr(lbl: unknown): unknown {
  const a0 = (() => {
    const __th_1 = [[sym("lbl"), lbl]];
    return cons([sym("sub-i"), 31n, 31n, 16n], __th_1);
  })();
  return reverse(
    (() => {
      const __th_1 = a0;
      const __th_2 = cons([sym("ubfm"), 0n, 0n, 0n, 7n], __th_1);
      const __th_3 = cons([sym("cmp-i"), 0n, 0n], __th_2);
      const __th_4 = cons([sym("bcond"), "eq", ".Lr5v_g"], __th_3);
      const __th_5 = cons([sym("cmp-i"), 0n, 14n], __th_4);
      const __th_6 = cons([sym("bcond"), "eq", ".Lr5v_cc"], __th_5);
      const __th_7 = cons([sym("cmp-i"), 0n, 11n], __th_6);
      const __th_8 = cons([sym("bcond"), "eq", ".Lr5v_m11"], __th_7);
      const __th_9 = cons([sym("cmp-i"), 0n, 1n], __th_8);
      const __th_10 = cons([sym("bcond"), "eq", ".Lr5v_m1"], __th_9);
      const __th_11 = cons([sym("cmp-i"), 0n, 7n], __th_10);
      const __th_12 = cons([sym("bcond"), "eq", ".Lr5v_m7"], __th_11);
      const __th_13 = cons([sym("cmp-i"), 0n, 5n], __th_12);
      const __th_14 = cons([sym("bcond"), "eq", ".Lr5v_m5"], __th_13);
      const __th_15 = cons([sym("cmp-i"), 0n, 6n], __th_14);
      const __th_16 = cons([sym("bcond"), "eq", ".Lr5v_m6"], __th_15);
      const __th_17 = cons([sym("cmp-i"), 0n, 10n], __th_16);
      const __th_18 = cons([sym("bcond"), "eq", ".Lr5v_m10"], __th_17);
      const __th_19 = cons([sym("cmp-i"), 0n, 12n], __th_18);
      const __th_20 = cons([sym("bcond"), "eq", ".Lr5v_m12"], __th_19);
      const __th_21 = cons([sym("cmp-i"), 0n, 13n], __th_20);
      const __th_22 = cons([sym("bcond"), "eq", ".Lr5v_m13"], __th_21);
      const __th_23 = cons([sym("cmp-i"), 0n, 2n], __th_22);
      const __th_24 = cons([sym("bcond"), "eq", ".Lr5v_m2"], __th_23);
      const __th_25 = cons([sym("cmp-i"), 0n, 3n], __th_24);
      const __th_26 = cons([sym("bcond"), "eq", ".Lr5v_m3"], __th_25);
      const __th_27 = cons([sym("cmp-i"), 0n, 4n], __th_26);
      const __th_28 = cons([sym("bcond"), "eq", ".Lr5v_vec"], __th_27);
      const __th_29 = cons([sym("cmp-i"), 0n, 8n], __th_28);
      const __th_30 = cons([sym("bcond"), "eq", ".Lr5v_avg"], __th_29);
      const __th_31 = cons([sym("cmp-i"), 0n, 9n], __th_30);
      const __th_32 = cons([sym("bcond"), "eq", ".Lr5v_m9"], __th_31);
      const __th_33 = cons([sym("b"), ".Lr5v_zero"], __th_32);
      const __th_34 = cons([sym("lbl"), ".Lr5v_m2"], __th_33);
      const __th_35 = cons([sym("add-i"), 2n, 2n, 4n], __th_34);
      const __th_36 = cons([sym("b"), ".Lr5v_vec"], __th_35);
      const __th_37 = cons([sym("lbl"), ".Lr5v_m3"], __th_36);
      const __th_38 = cons([sym("add-i"), 2n, 2n, 8n], __th_37);
      const __th_39 = cons([sym("b"), ".Lr5v_vec"], __th_38);
      const __th_40 = cons([sym("lbl"), ".Lr5v_m9"], __th_39);
      const __th_41 = cons([sym("add-i"), 2n, 2n, 4n], __th_40);
      const __th_42 = cons([sym("b"), ".Lr5v_avg"], __th_41);
      const __th_43 = cons([sym("lbl"), ".Lr5v_g"], __th_42);
      const __th_44 = cons([sym("cmp-i"), 3n, 4n], __th_43);
      const __th_45 = cons([sym("bcond"), "lo", ".Lr5v_zero"], __th_44);
      const __th_46 = cons([sym("movz"), 5n, 65281n, 0n], __th_45);
      const __th_47 = cons([sym("movk"), 5n, 65281n, 1n], __th_46);
      const __th_48 = cons([sym("movk"), 5n, 65285n, 2n], __th_47);
      const __th_49 = cons([sym("movk"), 5n, 65285n, 3n], __th_48);
      const __th_50 = cons([sym("movz"), 6n, 65289n, 0n], __th_49);
      const __th_51 = cons([sym("movk"), 6n, 65289n, 1n], __th_50);
      const __th_52 = cons([sym("movk"), 6n, 65293n, 2n], __th_51);
      const __th_53 = cons([sym("movk"), 6n, 65293n, 3n], __th_52);
      const __th_54 = cons([sym("str-x"), 5n, 31n, 0n], __th_53);
      const __th_55 = cons([sym("str-x"), 6n, 31n, 8n], __th_54);
      const __th_56 = cons([sym("ldr-q"), 2n, 31n, 0n], __th_55);
      const __th_57 = cons([sym("ubfm"), 7n, 3n, 2n, 63n], __th_56);
      const __th_58 = cons([sym("ubfm"), 7n, 7n, 62n, 61n], __th_57);
      const __th_59 = cons([sym("mov-rr"), 0n, 7n], __th_58);
      const __th_60 = cons([sym("lbl"), ".Lr5v_glp"], __th_59);
      const __th_61 = cons([sym("ldr-q"), 0n, 1n, 0n], __th_60);
      const __th_62 = cons(xaR5aR3(1308622848n, 1n, 0n, 2n), __th_61);
      const __th_63 = cons([sym("v-add"), sym("b16"), 0n, 0n, 1n], __th_62);
      const __th_64 = cons(xaR5aR2(1015088128n, 0n, 1n), __th_63);
      const __th_65 = cons([sym("sub-i"), 7n, 7n, 4n], __th_64);
      const __th_66 = cons([sym("cbnz"), 7n, ".Lr5v_glp"], __th_65);
      const __th_67 = cons([sym("b"), ".Lr5v_ret"], __th_66);
      const __th_68 = cons([sym("lbl"), ".Lr5v_cc"], __th_67);
      const __th_69 = cons([sym("cmp-i"), 3n, 4n], __th_68);
      const __th_70 = cons([sym("bcond"), "lo", ".Lr5v_zero"], __th_69);
      const __th_71 = cons([sym("ldr-b"), 5n, 2n, 0n], __th_70);
      const __th_72 = cons([sym("sbfm"), 5n, 5n, 0n, 7n], __th_71);
      const __th_73 = cons([sym("ubfm"), 5n, 5n, 0n, 15n], __th_72);
      const __th_74 = cons(xaR5aR2(1308888064n, 3n, 5n), __th_73);
      const __th_75 = cons([sym("ldr-b"), 5n, 2n, 1n], __th_74);
      const __th_76 = cons([sym("sbfm"), 5n, 5n, 0n, 7n], __th_75);
      const __th_77 = cons([sym("ubfm"), 5n, 5n, 0n, 15n], __th_76);
      const __th_78 = cons(xaR5aR2(1308888064n, 4n, 5n), __th_77);
      const __th_79 = cons([sym("ldr-b"), 5n, 2n, 2n], __th_78);
      const __th_80 = cons([sym("sbfm"), 5n, 5n, 0n, 7n], __th_79);
      const __th_81 = cons([sym("ubfm"), 5n, 5n, 0n, 15n], __th_80);
      const __th_82 = cons(xaR5aR2(1308888064n, 5n, 5n), __th_81);
      const __th_83 = cons([sym("movz"), 5n, 255n, 1n], __th_82);
      const __th_84 = cons(xaR5aR2(1308888064n, 6n, 5n), __th_83);
      const __th_85 = cons([sym("movz"), 5n, 255n, 0n], __th_84);
      const __th_86 = cons(xaR5aR2(1308888064n, 7n, 5n), __th_85);
      const __th_87 = cons([sym("ubfm"), 7n, 3n, 2n, 63n], __th_86);
      const __th_88 = cons([sym("ubfm"), 7n, 7n, 62n, 61n], __th_87);
      const __th_89 = cons([sym("mov-rr"), 0n, 7n], __th_88);
      const __th_90 = cons([sym("lbl"), ".Lr5v_cclp"], __th_89);
      const __th_91 = cons([sym("ldr-q"), 0n, 1n, 0n], __th_90);
      const __th_92 = cons(xaR5aR2(1326973952n, 1n, 0n), __th_91);
      const __th_93 = cons(xaR5aR3(1314954240n, 2n, 1n, 3n), __th_92);
      const __th_94 = cons(xaR5aR2(1327170560n, 2n, 2n), __th_93);
      const __th_95 = cons(xaR5aR2(1328567296n, 2n, 2n), __th_94);
      const __th_96 = cons(xaR5aR3(1310727168n, 2n, 2n, 6n), __th_95);
      const __th_97 = cons([sym("v-add"), sym("b16"), 0n, 0n, 2n], __th_96);
      const __th_98 = cons(xaR5aR3(1314954240n, 1n, 1n, 4n), __th_97);
      const __th_99 = cons(xaR5aR2(1327170560n, 1n, 1n), __th_98);
      const __th_100 = cons(xaR5aR2(1326994432n, 2n, 0n), __th_99);
      const __th_101 = cons(xaR5aR2(1326973952n, 2n, 2n), __th_100);
      const __th_102 = cons(xaR5aR2(1865417728n, 2n, 2n), __th_101);
      const __th_103 = cons(xaR5aR3(1314954240n, 2n, 2n, 5n), __th_102);
      const __th_104 = cons(xaR5aR2(1327170560n, 2n, 2n), __th_103);
      const __th_105 = cons(xaR5aR3(1314948096n, 1n, 1n, 2n), __th_104);
      const __th_106 = cons(xaR5aR3(1310727168n, 1n, 1n, 7n), __th_105);
      const __th_107 = cons([sym("v-add"), sym("b16"), 0n, 0n, 1n], __th_106);
      const __th_108 = cons(xaR5aR2(1015088128n, 0n, 1n), __th_107);
      const __th_109 = cons([sym("sub-i"), 7n, 7n, 4n], __th_108);
      const __th_110 = cons([sym("cbnz"), 7n, ".Lr5v_cclp"], __th_109);
      const __th_111 = cons([sym("b"), ".Lr5v_ret"], __th_110);
      const __th_112 = cons([sym("lbl"), ".Lr5v_vec"], __th_111);
      const __th_113 = cons([sym("cmp-i"), 3n, 4n], __th_112);
      const __th_114 = cons([sym("bcond"), "lo", ".Lr5v_zero"], __th_113);
      const __th_115 = cons([sym("ubfm"), 7n, 3n, 2n, 63n], __th_114);
      const __th_116 = cons([sym("ubfm"), 7n, 7n, 62n, 61n], __th_115);
      const __th_117 = cons([sym("mov-rr"), 0n, 7n], __th_116);
      const __th_118 = cons([sym("lbl"), ".Lr5v_veclp"], __th_117);
      const __th_119 = cons([sym("ldr-q"), 0n, 1n, 0n], __th_118);
      const __th_120 = cons(xaR5aR2(1019282432n, 1n, 2n), __th_119);
      const __th_121 = cons([sym("v-add"), sym("b16"), 0n, 0n, 1n], __th_120);
      const __th_122 = cons(xaR5aR2(1015088128n, 0n, 1n), __th_121);
      const __th_123 = cons([sym("sub-i"), 7n, 7n, 4n], __th_122);
      const __th_124 = cons([sym("cbnz"), 7n, ".Lr5v_veclp"], __th_123);
      const __th_125 = cons([sym("b"), ".Lr5v_ret"], __th_124);
      const __th_126 = cons([sym("lbl"), ".Lr5v_avg"], __th_125);
      const __th_127 = cons([sym("cmp-i"), 3n, 4n], __th_126);
      const __th_128 = cons([sym("bcond"), "lo", ".Lr5v_zero"], __th_127);
      const __th_129 = cons([sym("ubfm"), 7n, 3n, 2n, 63n], __th_128);
      const __th_130 = cons([sym("ubfm"), 7n, 7n, 62n, 61n], __th_129);
      const __th_131 = cons([sym("mov-rr"), 0n, 7n], __th_130);
      const __th_132 = cons([sym("lbl"), ".Lr5v_avglp"], __th_131);
      const __th_133 = cons([sym("ldr-q"), 0n, 1n, 0n], __th_132);
      const __th_134 = cons([sym("ldr-q"), 1n, 2n, 0n], __th_133);
      const __th_135 = cons([sym("ldur-q"), 2n, 2n, 4n], __th_134);
      const __th_136 = cons(xaR5aR3(1847591936n, 1n, 1n, 2n), __th_135);
      const __th_137 = cons([sym("v-add"), sym("b16"), 0n, 0n, 1n], __th_136);
      const __th_138 = cons(xaR5aR2(1015088128n, 0n, 1n), __th_137);
      const __th_139 = cons([sym("add-i"), 2n, 2n, 16n], __th_138);
      const __th_140 = cons([sym("sub-i"), 7n, 7n, 4n], __th_139);
      const __th_141 = cons([sym("cbnz"), 7n, ".Lr5v_avglp"], __th_140);
      const __th_142 = cons([sym("b"), ".Lr5v_ret"], __th_141);
      const __th_143 = cons([sym("lbl"), ".Lr5v_m11"], __th_142);
      const __th_144 = cons([sym("mov-rr"), 0n, 3n], __th_143);
      const __th_145 = cons([sym("sub-i"), 8n, 1n, 4n], __th_144);
      const __th_146 = cons(xaR5aR2(3175088128n, 0n, 8n), __th_145);
      const __th_147 = cons([sym("lbl"), ".Lr5v_m11lp"], __th_146);
      const __th_148 = cons(xaR5aR2(3175088128n, 1n, 2n), __th_147);
      const __th_149 = cons([sym("add-i"), 8n, 2n, 4n], __th_148);
      const __th_150 = cons(xaR5aR2(3175088128n, 2n, 8n), __th_149);
      const __th_151 = cons(xaR5aR2(3175088128n, 3n, 1n), __th_150);
      const __th_152 = cons(xaR5aR3(1847620608n, 4n, 2n, 1n), __th_151);
      const __th_153 = cons(xaR5aR2(774912000n, 4n, 4n), __th_152);
      const __th_154 = cons([sym("v-umov-s"), 9n, 4n, 0n], __th_153);
      const __th_155 = cons(xaR5aR3(1847620608n, 5n, 0n, 1n), __th_154);
      const __th_156 = cons(xaR5aR2(774912000n, 5n, 5n), __th_155);
      const __th_157 = cons([sym("v-umov-s"), 10n, 5n, 0n], __th_156);
      const __th_158 = cons([sym("cmp-r"), 9n, 10n], __th_157);
      const __th_159 = cons([sym("bcond"), "lo", ".Lr5v_m11l"], __th_158);
      const __th_160 = cons([sym("v-mov"), 0n, 2n], __th_159);
      const __th_161 = cons([sym("lbl"), ".Lr5v_m11l"], __th_160);
      const __th_162 = cons([sym("v-add"), sym("b16"), 0n, 0n, 3n], __th_161);
      const __th_163 = cons(xaR5aR2(3170893824n, 0n, 1n), __th_162);
      const __th_164 = cons([sym("add-i"), 1n, 1n, 4n], __th_163);
      const __th_165 = cons([sym("add-i"), 2n, 2n, 4n], __th_164);
      const __th_166 = cons([sym("sub-i"), 3n, 3n, 1n], __th_165);
      const __th_167 = cons([sym("cbnz"), 3n, ".Lr5v_m11lp"], __th_166);
      const __th_168 = cons([sym("b"), ".Lr5v_ret"], __th_167);
      const __th_169 = cons([sym("lbl"), ".Lr5v_m1"], __th_168);
      const __th_170 = cons([sym("mov-rr"), 0n, 3n], __th_169);
      const __th_171 = cons([sym("sub-i"), 8n, 1n, 4n], __th_170);
      const __th_172 = cons(xaR5aR2(3175088128n, 0n, 8n), __th_171);
      const __th_173 = cons([sym("lbl"), ".Lr5v_m1lp"], __th_172);
      const __th_174 = cons(xaR5aR2(3175088128n, 1n, 1n), __th_173);
      const __th_175 = cons([sym("v-add"), sym("b16"), 0n, 0n, 1n], __th_174);
      const __th_176 = cons(xaR5aR2(3170893824n, 0n, 1n), __th_175);
      const __th_177 = cons([sym("add-i"), 1n, 1n, 4n], __th_176);
      const __th_178 = cons([sym("sub-i"), 3n, 3n, 1n], __th_177);
      const __th_179 = cons([sym("cbnz"), 3n, ".Lr5v_m1lp"], __th_178);
      const __th_180 = cons([sym("b"), ".Lr5v_ret"], __th_179);
      const __th_181 = cons([sym("lbl"), ".Lr5v_m7"], __th_180);
      const __th_182 = cons([sym("mov-rr"), 0n, 3n], __th_181);
      const __th_183 = cons([sym("sub-i"), 8n, 1n, 4n], __th_182);
      const __th_184 = cons(xaR5aR2(3175088128n, 0n, 8n), __th_183);
      const __th_185 = cons([sym("lbl"), ".Lr5v_m7lp"], __th_184);
      const __th_186 = cons([sym("add-i"), 8n, 2n, 4n], __th_185);
      const __th_187 = cons(xaR5aR2(3175088128n, 1n, 8n), __th_186);
      const __th_188 = cons(xaR5aR2(3175088128n, 2n, 1n), __th_187);
      const __th_189 = cons(xaR5aR3(1847591936n, 0n, 0n, 1n), __th_188);
      const __th_190 = cons([sym("v-add"), sym("b16"), 0n, 0n, 2n], __th_189);
      const __th_191 = cons(xaR5aR2(3170893824n, 0n, 1n), __th_190);
      const __th_192 = cons([sym("add-i"), 1n, 1n, 4n], __th_191);
      const __th_193 = cons([sym("add-i"), 2n, 2n, 4n], __th_192);
      const __th_194 = cons([sym("sub-i"), 3n, 3n, 1n], __th_193);
      const __th_195 = cons([sym("cbnz"), 3n, ".Lr5v_m7lp"], __th_194);
      const __th_196 = cons([sym("b"), ".Lr5v_ret"], __th_195);
      const __th_197 = xaR5aVp8lExtOnto(__th_196);
      const __th_198 = cons([sym("lbl"), ".Lr5v_zero"], __th_197);
      const __th_199 = cons([sym("movz"), 0n, 0n, 0n], __th_198);
      const __th_200 = cons([sym("lbl"), ".Lr5v_ret"], __th_199);
      const __th_201 = cons([sym("add-i"), 31n, 31n, 16n], __th_200);
      const __th_202 = cons([sym("str-x"), 31n, 28n, 224n], __th_201);
      return cons([sym("ret")], __th_202);
    })()
  );
}

/**
 * Emit `rt_r5_idct8x8_hw(x0=dp, x1=stride4, x2=cp, x3=mode) -> x0=1` (or `x0=0` if any |c| > 1023).
 * Uses 4-col NEON v-mul/v-mla in s4 (zero 16-bit pre-adds!) with exact Loeffler dot-product matrix.
 */
// local
function xaR5aIdct8x8Ir(lbl: unknown): unknown {
  const a0 = (() => {
    const __th_1 = [[sym("lbl"), lbl]];
    const __th_2 = cons([sym("sub-i"), 31n, 31n, 512n], __th_1);
    const __th_3 = cons([sym("add-i"), 4n, 31n, 256n], __th_2);
    const __th_4 = cons([sym("mov-rr"), 5n, 2n], __th_3);
    const __th_5 = cons([sym("movz"), 6n, 64n, 0n], __th_4);
    const __th_6 = cons([sym("movz"), 8n, 0n, 0n], __th_5);
    const __th_7 = cons([sym("lbl"), ".Lr5i_ld"], __th_6);
    const __th_8 = cons([sym("ldr-x"), 7n, 5n, 0n], __th_7);
    const __th_9 = cons([sym("add-i"), 9n, 7n, 1024n], __th_8);
    const __th_10 = cons([sym("orr-r"), 8n, 8n, 9n], __th_9);
    const __th_11 = cons([sym("str-w"), 7n, 4n, 0n], __th_10);
    const __th_12 = cons([sym("add-i"), 5n, 5n, 8n], __th_11);
    const __th_13 = cons([sym("add-i"), 4n, 4n, 4n], __th_12);
    const __th_14 = cons([sym("sub-i"), 6n, 6n, 1n], __th_13);
    const __th_15 = cons([sym("cbnz"), 6n, ".Lr5i_ld"], __th_14);
    const __th_16 = cons([sym("ubfm"), 8n, 8n, 11n, 63n], __th_15);
    return cons([sym("cbnz"), 8n, ".Lr5i_fail"], __th_16);
  })();
  const a1 = xaR5aIdctPassOnto(a0, ".Lr5i_p1", 256n, 0n, 1024n, 11n);
  const a2 = (() => {
    const __th_1 = a1;
    const __th_2 = cons([sym("movz"), 6n, 0n, 0n], __th_1);
    const __th_3 = cons([sym("lbl"), ".Lr5i_tr"], __th_2);
    const __th_4 = cons([sym("ubfm"), 7n, 6n, 3n, 5n], __th_3);
    const __th_5 = cons([sym("ubfm"), 8n, 6n, 0n, 2n], __th_4);
    const __th_6 = cons([sym("ubfm"), 9n, 6n, 62n, 61n], __th_5);
    const __th_7 = cons([sym("add-i"), 10n, 31n, 0n], __th_6);
    const __th_8 = cons([sym("add-r"), 10n, 10n, 9n], __th_7);
    const __th_9 = cons([sym("ldr-w"), 11n, 10n, 0n], __th_8);
    const __th_10 = cons([sym("ubfm"), 12n, 8n, 61n, 60n], __th_9);
    const __th_11 = cons([sym("add-r"), 12n, 12n, 7n], __th_10);
    const __th_12 = cons([sym("ubfm"), 12n, 12n, 62n, 61n], __th_11);
    const __th_13 = cons([sym("add-i"), 10n, 31n, 256n], __th_12);
    const __th_14 = cons([sym("add-r"), 10n, 10n, 12n], __th_13);
    const __th_15 = cons([sym("str-w"), 11n, 10n, 0n], __th_14);
    const __th_16 = cons([sym("add-i"), 6n, 6n, 1n], __th_15);
    const __th_17 = cons([sym("cmp-i"), 6n, 64n], __th_16);
    return cons([sym("bcond"), "lo", ".Lr5i_tr"], __th_17);
  })();
  const a3 = xaR5aIdctPassOnto(a2, ".Lr5i_p2", 256n, 0n, 131072n, 18n);
  return reverse(
    (() => {
      const __th_1 = a3;
      const __th_2 = cons([sym("ubfm"), 1n, 1n, 62n, 61n], __th_1);
      const __th_3 = cons([sym("movz"), 6n, 0n, 0n], __th_2);
      const __th_4 = cons([sym("lbl"), ".Lr5i_st"], __th_3);
      const __th_5 = cons([sym("movz"), 7n, 0n, 0n], __th_4);
      const __th_6 = cons([sym("lbl"), ".Lr5i_stc"], __th_5);
      const __th_7 = cons([sym("ubfm"), 8n, 7n, 61n, 60n], __th_6);
      const __th_8 = cons([sym("add-r"), 8n, 8n, 6n], __th_7);
      const __th_9 = cons([sym("ubfm"), 8n, 8n, 62n, 61n], __th_8);
      const __th_10 = cons([sym("add-i"), 9n, 31n, 0n], __th_9);
      const __th_11 = cons([sym("add-r"), 9n, 9n, 8n], __th_10);
      const __th_12 = cons([sym("ldr-w"), 10n, 9n, 0n], __th_11);
      const __th_13 = cons([sym("sbfm"), 10n, 10n, 0n, 31n], __th_12);
      const __th_14 = cons([sym("add-i"), 10n, 10n, 128n], __th_13);
      const __th_15 = cons([sym("cmp-i"), 10n, 0n], __th_14);
      const __th_16 = cons([sym("bcond"), "ge", ".Lr5i_hi"], __th_15);
      const __th_17 = cons([sym("movz"), 10n, 0n, 0n], __th_16);
      const __th_18 = cons([sym("lbl"), ".Lr5i_hi"], __th_17);
      const __th_19 = cons([sym("cmp-i"), 10n, 255n], __th_18);
      const __th_20 = cons([sym("bcond"), "le", ".Lr5i_ok"], __th_19);
      const __th_21 = cons([sym("movz"), 10n, 255n, 0n], __th_20);
      const __th_22 = cons([sym("lbl"), ".Lr5i_ok"], __th_21);
      const __th_23 = cons([sym("add-r"), 11n, 0n, 7n], __th_22);
      const __th_24 = cons([sym("str-b"), 10n, 11n, 0n], __th_23);
      const __th_25 = cons([sym("add-i"), 7n, 7n, 1n], __th_24);
      const __th_26 = cons([sym("cmp-i"), 7n, 8n], __th_25);
      const __th_27 = cons([sym("bcond"), "lo", ".Lr5i_stc"], __th_26);
      const __th_28 = cons([sym("add-r"), 0n, 0n, 1n], __th_27);
      const __th_29 = cons([sym("add-i"), 6n, 6n, 1n], __th_28);
      const __th_30 = cons([sym("cmp-i"), 6n, 8n], __th_29);
      const __th_31 = cons([sym("bcond"), "lo", ".Lr5i_st"], __th_30);
      const __th_32 = cons([sym("movz"), 0n, 1n, 0n], __th_31);
      const __th_33 = cons([sym("b"), ".Lr5i_ret"], __th_32);
      const __th_34 = cons([sym("lbl"), ".Lr5i_fail"], __th_33);
      const __th_35 = cons([sym("movz"), 0n, 0n, 0n], __th_34);
      const __th_36 = cons([sym("lbl"), ".Lr5i_ret"], __th_35);
      const __th_37 = cons([sym("add-i"), 31n, 31n, 512n], __th_36);
      const __th_38 = cons([sym("str-x"), 31n, 28n, 224n], __th_37);
      return cons([sym("ret")], __th_38);
    })()
  );
}

/** Helper: load signed 16-bit immediate c into GPR x14 and broadcast to NEON v28.4s. */
// local
function xaR5aDupS4(vreg: unknown, c: unknown, acc: unknown): unknown {
  const a0 = (
    (c >= 0n)
      ? cons([sym("movz"), 14n, c, 0n], acc)
      : cons([sym("movn"), 14n, ((0n - c) - 1n), 0n], acc)
  );
  return cons(xaR5aR2(1308888064n, vreg, 14n), a0);
}

/** Helper: compute 4-term s4 dot product dst = c0*r0 + c1*r1 + c2*r2 + c3*r3 (uses v28, x14). */
// local
function xaR5aS4Dot4(acc: unknown, dst: unknown, r0: unknown, c0: unknown, r1: unknown, c1: unknown, r2: unknown, c2: unknown, r3: unknown, c3: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaR5aDupS4(28n, c0, __th_1);
  const __th_3 = cons([sym("v-mul"), sym("s4"), dst, r0, 28n], __th_2);
  const __th_4 = xaR5aDupS4(28n, c1, __th_3);
  const __th_5 = cons([sym("v-mla"), sym("s4"), dst, r1, 28n], __th_4);
  const __th_6 = xaR5aDupS4(28n, c2, __th_5);
  const __th_7 = cons([sym("v-mla"), sym("s4"), dst, r2, 28n], __th_6);
  const __th_8 = xaR5aDupS4(28n, c3, __th_7);
  return cons([sym("v-mla"), sym("s4"), dst, r3, 28n], __th_8);
}

/**
 * Emit one NEON 8-col (2 x 4-col) exact s4 IDCT pass from [sp+in-off] to [sp+out-off] with (bias, shift).
 * Uses ARMv8 sshr.4s (0x4F200400 | (32-shift)<<16) for exact arithmetic right shift!
 */
// local
function xaR5aIdctPassOnto(acc: unknown, pfx: unknown, inOff: unknown, outOff: unknown, bias: unknown, shift: unknown): unknown {
  const sshrBase = (1327498240n | al_wrap((al_wrap((32n - shift)) << 16n)));
  const lhead = (pfx + "_h");
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = cons([sym("movz"), 6n, 0n, 0n], __th_1);
    const __th_3 = cons([sym("lbl"), lhead], __th_2);
    const __th_4 = cons([sym("add-i"), 7n, 31n, inOff], __th_3);
    const __th_5 = cons([sym("add-r"), 7n, 7n, 6n], __th_4);
    const __th_6 = cons([sym("ldr-q"), 0n, 7n, 0n], __th_5);
    const __th_7 = cons([sym("ldr-q"), 1n, 7n, 32n], __th_6);
    const __th_8 = cons([sym("ldr-q"), 2n, 7n, 64n], __th_7);
    const __th_9 = cons([sym("ldr-q"), 3n, 7n, 96n], __th_8);
    const __th_10 = cons([sym("ldr-q"), 4n, 7n, 128n], __th_9);
    const __th_11 = cons([sym("ldr-q"), 5n, 7n, 160n], __th_10);
    const __th_12 = cons([sym("ldr-q"), 6n, 7n, 192n], __th_11);
    const __th_13 = cons([sym("ldr-q"), 7n, 7n, 224n], __th_12);
    const __th_14 = cons([sym("v-add"), sym("s4"), 16n, 0n, 4n], __th_13);
    const __th_15 = cons([sym("v-sub"), sym("s4"), 17n, 0n, 4n], __th_14);
    const __th_16 = xaR5aDupS4(28n, 8192n, __th_15);
    const __th_17 = cons([sym("v-mul"), sym("s4"), 16n, 16n, 28n], __th_16);
    const __th_18 = cons([sym("v-mul"), sym("s4"), 17n, 17n, 28n], __th_17);
    const __th_19 = xaR5aDupS4(28n, 4433n, __th_18);
    const __th_20 = cons([sym("v-mul"), sym("s4"), 18n, 2n, 28n], __th_19);
    const __th_21 = cons([sym("v-mul"), sym("s4"), 19n, 6n, 28n], __th_20);
    const __th_22 = xaR5aDupS4(28n, -10704n, __th_21);
    const __th_23 = cons([sym("v-mla"), sym("s4"), 18n, 6n, 28n], __th_22);
    const __th_24 = xaR5aDupS4(28n, 10703n, __th_23);
    const __th_25 = cons([sym("v-mla"), sym("s4"), 19n, 2n, 28n], __th_24);
    const __th_26 = cons([sym("v-add"), sym("s4"), 20n, 16n, 19n], __th_25);
    const __th_27 = cons([sym("v-sub"), sym("s4"), 21n, 16n, 19n], __th_26);
    const __th_28 = cons([sym("v-add"), sym("s4"), 22n, 17n, 18n], __th_27);
    return cons([sym("v-sub"), sym("s4"), 23n, 17n, 18n], __th_28);
  })();
  const a1 = xaR5aS4Dot4(a0, 24n, 7n, -11363n, 5n, 9633n, 3n, -6436n, 1n, 2260n);
  const a2 = xaR5aS4Dot4(a1, 25n, 7n, 9633n, 5n, 2261n, 3n, -11362n, 1n, 6437n);
  const a3 = xaR5aS4Dot4(a2, 26n, 7n, -6436n, 5n, -11362n, 3n, -2259n, 1n, 9633n);
  const a4 = xaR5aS4Dot4(a3, 27n, 7n, 2260n, 5n, 6437n, 3n, 9633n, 1n, 11363n);
  const a5 = (() => {
    const b0 = (
      (bias <= 65535n)
        ? cons([sym("movz"), 14n, bias, 0n], a4)
        : cons([sym("movz"), 14n, (bias >> 16n), 1n], a4)
    );
    const __th_1 = b0;
    const __th_2 = cons(xaR5aR2(1308888064n, 28n, 14n), __th_1);
    const __th_3 = cons([sym("v-add"), sym("s4"), 20n, 20n, 28n], __th_2);
    const __th_4 = cons([sym("v-add"), sym("s4"), 21n, 21n, 28n], __th_3);
    const __th_5 = cons([sym("v-add"), sym("s4"), 22n, 22n, 28n], __th_4);
    return cons([sym("v-add"), sym("s4"), 23n, 23n, 28n], __th_5);
  })();
  const __th_1 = a5;
  const __th_2 = cons([sym("add-i"), 7n, 31n, outOff], __th_1);
  const __th_3 = cons([sym("add-r"), 7n, 7n, 6n], __th_2);
  const __th_4 = cons([sym("v-add"), sym("s4"), 0n, 20n, 27n], __th_3);
  const __th_5 = cons(xaR5aR2(sshrBase, 0n, 0n), __th_4);
  const __th_6 = cons([sym("str-q"), 0n, 7n, 0n], __th_5);
  const __th_7 = cons([sym("v-sub"), sym("s4"), 0n, 20n, 27n], __th_6);
  const __th_8 = cons(xaR5aR2(sshrBase, 0n, 0n), __th_7);
  const __th_9 = cons([sym("str-q"), 0n, 7n, 224n], __th_8);
  const __th_10 = cons([sym("v-add"), sym("s4"), 0n, 22n, 26n], __th_9);
  const __th_11 = cons(xaR5aR2(sshrBase, 0n, 0n), __th_10);
  const __th_12 = cons([sym("str-q"), 0n, 7n, 32n], __th_11);
  const __th_13 = cons([sym("v-sub"), sym("s4"), 0n, 22n, 26n], __th_12);
  const __th_14 = cons(xaR5aR2(sshrBase, 0n, 0n), __th_13);
  const __th_15 = cons([sym("str-q"), 0n, 7n, 192n], __th_14);
  const __th_16 = cons([sym("v-add"), sym("s4"), 0n, 23n, 25n], __th_15);
  const __th_17 = cons(xaR5aR2(sshrBase, 0n, 0n), __th_16);
  const __th_18 = cons([sym("str-q"), 0n, 7n, 64n], __th_17);
  const __th_19 = cons([sym("v-sub"), sym("s4"), 0n, 23n, 25n], __th_18);
  const __th_20 = cons(xaR5aR2(sshrBase, 0n, 0n), __th_19);
  const __th_21 = cons([sym("str-q"), 0n, 7n, 160n], __th_20);
  const __th_22 = cons([sym("v-add"), sym("s4"), 0n, 21n, 24n], __th_21);
  const __th_23 = cons(xaR5aR2(sshrBase, 0n, 0n), __th_22);
  const __th_24 = cons([sym("str-q"), 0n, 7n, 96n], __th_23);
  const __th_25 = cons([sym("v-sub"), sym("s4"), 0n, 21n, 24n], __th_24);
  const __th_26 = cons(xaR5aR2(sshrBase, 0n, 0n), __th_25);
  const __th_27 = cons([sym("str-q"), 0n, 7n, 128n], __th_26);
  const __th_28 = cons([sym("add-i"), 6n, 6n, 16n], __th_27);
  const __th_29 = cons([sym("cmp-i"), 6n, 32n], __th_28);
  return cons([sym("bcond"), "lo", lhead], __th_29);
}

/** Emit one NEON 8-col (2 x 4-col) exact s4 FDCT pass from [sp+in-off] to [sp+out-off] (Pass 1 when p2=nil, Pass 2 when p2=t). */
// local
function xaR5aFdctPassOnto(acc: unknown, pfx: unknown, inOff: unknown, outOff: unknown, p2: unknown): unknown {
  const bias = (al_truthy(p2) ? 16384n : 1024n);
  const sh = (al_truthy(p2) ? 15n : 11n);
  const sshrAc = (1327498240n | al_wrap((al_wrap((32n - sh)) << 16n)));
  const sshr2 = (1327498240n | al_wrap((30n << 16n)));
  const shl2 = (1327518720n | al_wrap((2n << 16n)));
  const lhead = (pfx + "_h");
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = cons([sym("movz"), 6n, 0n, 0n], __th_1);
    const __th_3 = cons([sym("lbl"), lhead], __th_2);
    const __th_4 = cons([sym("add-i"), 7n, 31n, inOff], __th_3);
    const __th_5 = cons([sym("add-r"), 7n, 7n, 6n], __th_4);
    const __th_6 = cons([sym("ldr-q"), 0n, 7n, 0n], __th_5);
    const __th_7 = cons([sym("ldr-q"), 1n, 7n, 32n], __th_6);
    const __th_8 = cons([sym("ldr-q"), 2n, 7n, 64n], __th_7);
    const __th_9 = cons([sym("ldr-q"), 3n, 7n, 96n], __th_8);
    const __th_10 = cons([sym("ldr-q"), 4n, 7n, 128n], __th_9);
    const __th_11 = cons([sym("ldr-q"), 5n, 7n, 160n], __th_10);
    const __th_12 = cons([sym("ldr-q"), 6n, 7n, 192n], __th_11);
    const __th_13 = cons([sym("ldr-q"), 7n, 7n, 224n], __th_12);
    const __th_14 = cons([sym("v-add"), sym("s4"), 16n, 0n, 7n], __th_13);
    const __th_15 = cons([sym("v-sub"), sym("s4"), 20n, 0n, 7n], __th_14);
    const __th_16 = cons([sym("v-add"), sym("s4"), 17n, 1n, 6n], __th_15);
    const __th_17 = cons([sym("v-sub"), sym("s4"), 21n, 1n, 6n], __th_16);
    const __th_18 = cons([sym("v-add"), sym("s4"), 18n, 2n, 5n], __th_17);
    const __th_19 = cons([sym("v-sub"), sym("s4"), 22n, 2n, 5n], __th_18);
    const __th_20 = cons([sym("v-add"), sym("s4"), 19n, 3n, 4n], __th_19);
    const __th_21 = cons([sym("v-sub"), sym("s4"), 23n, 3n, 4n], __th_20);
    const __th_22 = cons([sym("v-add"), sym("s4"), 0n, 16n, 19n], __th_21);
    const __th_23 = cons([sym("v-sub"), sym("s4"), 1n, 16n, 19n], __th_22);
    const __th_24 = cons([sym("v-add"), sym("s4"), 2n, 17n, 18n], __th_23);
    const __th_25 = cons([sym("v-sub"), sym("s4"), 3n, 17n, 18n], __th_24);
    const __th_26 = cons([sym("add-i"), 7n, 31n, outOff], __th_25);
    const __th_27 = cons([sym("add-r"), 7n, 7n, 6n], __th_26);
    const __th_28 = cons([sym("v-add"), sym("s4"), 4n, 0n, 2n], __th_27);
    return cons([sym("v-sub"), sym("s4"), 5n, 0n, 2n], __th_28);
  })();
  const a1 = (
    al_truthy(p2)
      ? (() => {
        const __th_1 = a0;
        const __th_2 = xaR5aDupS4(28n, 2n, __th_1);
        const __th_3 = cons([sym("v-add"), sym("s4"), 4n, 4n, 28n], __th_2);
        const __th_4 = cons([sym("v-add"), sym("s4"), 5n, 5n, 28n], __th_3);
        const __th_5 = cons(xaR5aR2(sshr2, 4n, 4n), __th_4);
        return cons(xaR5aR2(sshr2, 5n, 5n), __th_5);
      })()
      : (() => {
        const __th_1 = a0;
        const __th_2 = cons(xaR5aR2(shl2, 4n, 4n), __th_1);
        return cons(xaR5aR2(shl2, 5n, 5n), __th_2);
      })()
  );
  const a2 = (() => {
    const __th_1 = a1;
    const __th_2 = cons([sym("str-q"), 4n, 7n, 0n], __th_1);
    const __th_3 = cons([sym("str-q"), 5n, 7n, 128n], __th_2);
    const __th_4 = xaR5aDupS4(28n, 4433n, __th_3);
    const __th_5 = cons([sym("v-mul"), sym("s4"), 4n, 3n, 28n], __th_4);
    const __th_6 = cons([sym("v-mul"), sym("s4"), 5n, 1n, 28n], __th_5);
    const __th_7 = xaR5aDupS4(28n, 10703n, __th_6);
    const __th_8 = cons([sym("v-mla"), sym("s4"), 4n, 1n, 28n], __th_7);
    const __th_9 = xaR5aDupS4(28n, -10704n, __th_8);
    const __th_10 = cons([sym("v-mla"), sym("s4"), 5n, 3n, 28n], __th_9);
    const __th_11 = xaR5aDupS4(28n, bias, __th_10);
    const __th_12 = cons([sym("v-add"), sym("s4"), 4n, 4n, 28n], __th_11);
    const __th_13 = cons([sym("v-add"), sym("s4"), 5n, 5n, 28n], __th_12);
    const __th_14 = cons(xaR5aR2(sshrAc, 4n, 4n), __th_13);
    const __th_15 = cons(xaR5aR2(sshrAc, 5n, 5n), __th_14);
    const __th_16 = cons([sym("str-q"), 4n, 7n, 64n], __th_15);
    return cons([sym("str-q"), 5n, 7n, 192n], __th_16);
  })();
  const a3 = xaR5aS4Dot4(a2, 24n, 23n, -11363n, 22n, 9633n, 21n, -6436n, 20n, 2260n);
  const a4 = xaR5aS4Dot4(a3, 25n, 23n, 9633n, 22n, 2261n, 21n, -11362n, 20n, 6437n);
  const a5 = xaR5aS4Dot4(a4, 26n, 23n, -6436n, 22n, -11362n, 21n, -2259n, 20n, 9633n);
  const a6 = xaR5aS4Dot4(a5, 27n, 23n, 2260n, 22n, 6437n, 21n, 9633n, 20n, 11363n);
  const __th_1 = a6;
  const __th_2 = xaR5aDupS4(28n, bias, __th_1);
  const __th_3 = cons([sym("v-add"), sym("s4"), 24n, 24n, 28n], __th_2);
  const __th_4 = cons(xaR5aR2(sshrAc, 24n, 24n), __th_3);
  const __th_5 = cons([sym("str-q"), 24n, 7n, 224n], __th_4);
  const __th_6 = cons([sym("v-add"), sym("s4"), 25n, 25n, 28n], __th_5);
  const __th_7 = cons(xaR5aR2(sshrAc, 25n, 25n), __th_6);
  const __th_8 = cons([sym("str-q"), 25n, 7n, 160n], __th_7);
  const __th_9 = cons([sym("v-add"), sym("s4"), 26n, 26n, 28n], __th_8);
  const __th_10 = cons(xaR5aR2(sshrAc, 26n, 26n), __th_9);
  const __th_11 = cons([sym("str-q"), 26n, 7n, 96n], __th_10);
  const __th_12 = cons([sym("v-add"), sym("s4"), 27n, 27n, 28n], __th_11);
  const __th_13 = cons(xaR5aR2(sshrAc, 27n, 27n), __th_12);
  const __th_14 = cons([sym("str-q"), 27n, 7n, 32n], __th_13);
  const __th_15 = cons([sym("add-i"), 6n, 6n, 16n], __th_14);
  const __th_16 = cons([sym("cmp-i"), 6n, 32n], __th_15);
  return cons([sym("bcond"), "lo", lhead], __th_16);
}

/** Emit `rt_r5_fdct8x8_hw(x0=wsp, x1=coff, x2=sp, x3=stride, x4=qp, x5=rtab) -> x0=1` (zero divides, zero x16). */
// local
function xaR5aFdct8x8Ir(lbl: unknown): unknown {
  const a0 = (() => {
    const __th_1 = [[sym("lbl"), lbl]];
    const __th_2 = cons([sym("sub-i"), 31n, 31n, 512n], __th_1);
    const __th_3 = cons([sym("movz"), 6n, 0n, 0n], __th_2);
    const __th_4 = cons([sym("lbl"), ".Lr5f_ldr"], __th_3);
    const __th_5 = cons([sym("movz"), 7n, 0n, 0n], __th_4);
    const __th_6 = cons([sym("lbl"), ".Lr5f_ldc"], __th_5);
    const __th_7 = cons([sym("add-r"), 8n, 2n, 7n], __th_6);
    const __th_8 = cons([sym("ldr-b"), 9n, 8n, 0n], __th_7);
    const __th_9 = cons([sym("sub-i"), 9n, 9n, 128n], __th_8);
    const __th_10 = cons([sym("ubfm"), 10n, 7n, 61n, 60n], __th_9);
    const __th_11 = cons([sym("add-r"), 10n, 10n, 6n], __th_10);
    const __th_12 = cons([sym("ubfm"), 10n, 10n, 62n, 61n], __th_11);
    const __th_13 = cons([sym("add-i"), 11n, 31n, 256n], __th_12);
    const __th_14 = cons([sym("add-r"), 11n, 11n, 10n], __th_13);
    const __th_15 = cons([sym("str-w"), 9n, 11n, 0n], __th_14);
    const __th_16 = cons([sym("add-i"), 7n, 7n, 1n], __th_15);
    const __th_17 = cons([sym("cmp-i"), 7n, 8n], __th_16);
    const __th_18 = cons([sym("bcond"), "lo", ".Lr5f_ldc"], __th_17);
    const __th_19 = cons([sym("add-r"), 2n, 2n, 3n], __th_18);
    const __th_20 = cons([sym("add-i"), 6n, 6n, 1n], __th_19);
    const __th_21 = cons([sym("cmp-i"), 6n, 8n], __th_20);
    return cons([sym("bcond"), "lo", ".Lr5f_ldr"], __th_21);
  })();
  const a1 = xaR5aFdctPassOnto(a0, ".Lr5f_p1", 256n, 0n, null);
  const a2 = (() => {
    const __th_1 = a1;
    const __th_2 = cons([sym("movz"), 6n, 0n, 0n], __th_1);
    const __th_3 = cons([sym("lbl"), ".Lr5f_tr"], __th_2);
    const __th_4 = cons([sym("ubfm"), 7n, 6n, 3n, 5n], __th_3);
    const __th_5 = cons([sym("ubfm"), 8n, 6n, 0n, 2n], __th_4);
    const __th_6 = cons([sym("ubfm"), 9n, 6n, 62n, 61n], __th_5);
    const __th_7 = cons([sym("add-i"), 10n, 31n, 0n], __th_6);
    const __th_8 = cons([sym("add-r"), 10n, 10n, 9n], __th_7);
    const __th_9 = cons([sym("ldr-w"), 11n, 10n, 0n], __th_8);
    const __th_10 = cons([sym("ubfm"), 12n, 8n, 61n, 60n], __th_9);
    const __th_11 = cons([sym("add-r"), 12n, 12n, 7n], __th_10);
    const __th_12 = cons([sym("ubfm"), 12n, 12n, 62n, 61n], __th_11);
    const __th_13 = cons([sym("add-i"), 10n, 31n, 256n], __th_12);
    const __th_14 = cons([sym("add-r"), 10n, 10n, 12n], __th_13);
    const __th_15 = cons([sym("str-w"), 11n, 10n, 0n], __th_14);
    const __th_16 = cons([sym("add-i"), 6n, 6n, 1n], __th_15);
    const __th_17 = cons([sym("cmp-i"), 6n, 64n], __th_16);
    return cons([sym("bcond"), "lo", ".Lr5f_tr"], __th_17);
  })();
  const a3 = xaR5aFdctPassOnto(a2, ".Lr5f_p2", 256n, 0n, true);
  return reverse(
    (() => {
      const __th_1 = a3;
      const __th_2 = cons([sym("ubfm"), 1n, 1n, 61n, 60n], __th_1);
      const __th_3 = cons([sym("add-r"), 1n, 0n, 1n], __th_2);
      const __th_4 = cons([sym("movz"), 6n, 0n, 0n], __th_3);
      const __th_5 = cons([sym("movz"), 15n, 0n, 0n], __th_4);
      const __th_6 = cons([sym("lbl"), ".Lr5f_q"], __th_5);
      const __th_7 = cons([sym("ubfm"), 7n, 6n, 62n, 61n], __th_6);
      const __th_8 = cons([sym("add-i"), 8n, 31n, 0n], __th_7);
      const __th_9 = cons([sym("add-r"), 8n, 8n, 7n], __th_8);
      const __th_10 = cons([sym("ldr-w"), 9n, 8n, 0n], __th_9);
      const __th_11 = cons([sym("sbfm"), 9n, 9n, 0n, 31n], __th_10);
      const __th_12 = cons([sym("ubfm"), 7n, 6n, 61n, 60n], __th_11);
      const __th_13 = cons([sym("add-r"), 8n, 4n, 7n], __th_12);
      const __th_14 = cons([sym("ldr-x"), 10n, 8n, 0n], __th_13);
      const __th_15 = cons([sym("movz"), 11n, 0n, 0n], __th_14);
      const __th_16 = cons([sym("cmp-i"), 9n, 0n], __th_15);
      const __th_17 = cons([sym("bcond"), "ge", ".Lr5f_pos"], __th_16);
      const __th_18 = cons([sym("sub-r"), 9n, 31n, 9n], __th_17);
      const __th_19 = cons([sym("movz"), 11n, 1n, 0n], __th_18);
      const __th_20 = cons([sym("lbl"), ".Lr5f_pos"], __th_19);
      const __th_21 = cons([sym("ubfm"), 12n, 10n, 62n, 61n], __th_20);
      const __th_22 = cons([sym("add-r"), 9n, 9n, 12n], __th_21);
      const __th_23 = cons([sym("ubfm"), 9n, 9n, 3n, 63n], __th_22);
      const __th_24 = cons([sym("add-r"), 12n, 5n, 12n], __th_23);
      const __th_25 = cons([sym("ldr-w"), 12n, 12n, 0n], __th_24);
      const __th_26 = cons([sym("mul"), 9n, 9n, 12n], __th_25);
      const __th_27 = cons([sym("ubfm"), 9n, 9n, 24n, 63n], __th_26);
      const __th_28 = cons([sym("cbz"), 11n, ".Lr5f_sgn"], __th_27);
      const __th_29 = cons([sym("sub-r"), 9n, 31n, 9n], __th_28);
      const __th_30 = cons([sym("lbl"), ".Lr5f_sgn"], __th_29);
      const __th_31 = cons([sym("ubfm"), 12n, 6n, 3n, 5n], __th_30);
      const __th_32 = cons([sym("ubfm"), 13n, 6n, 0n, 2n], __th_31);
      const __th_33 = cons([sym("add-r"), 14n, 12n, 13n], __th_32);
      const __th_34 = cons([sym("cmp-i"), 14n, 7n], __th_33);
      const __th_35 = cons([sym("bcond"), "gt", ".Lr5f_hi"], __th_34);
      const __th_36 = cons([sym("add-i"), 7n, 14n, 1n], __th_35);
      const __th_37 = cons([sym("mul"), 7n, 14n, 7n], __th_36);
      const __th_38 = cons([sym("ubfm"), 7n, 7n, 1n, 63n], __th_37);
      const __th_39 = cons([sym("ubfm"), 10n, 14n, 0n, 0n], __th_38);
      const __th_40 = cons([sym("cbnz"), 10n, ".Lr5f_lo1"], __th_39);
      const __th_41 = cons([sym("add-r"), 7n, 7n, 13n], __th_40);
      const __th_42 = cons([sym("b"), ".Lr5f_zok"], __th_41);
      const __th_43 = cons([sym("lbl"), ".Lr5f_lo1"], __th_42);
      const __th_44 = cons([sym("add-r"), 7n, 7n, 12n], __th_43);
      const __th_45 = cons([sym("b"), ".Lr5f_zok"], __th_44);
      const __th_46 = cons([sym("lbl"), ".Lr5f_hi"], __th_45);
      const __th_47 = cons([sym("movz"), 7n, 14n, 0n], __th_46);
      const __th_48 = cons([sym("sub-r"), 7n, 7n, 14n], __th_47);
      const __th_49 = cons([sym("add-i"), 8n, 7n, 1n], __th_48);
      const __th_50 = cons([sym("add-i"), 10n, 7n, 2n], __th_49);
      const __th_51 = cons([sym("mul"), 8n, 8n, 10n], __th_50);
      const __th_52 = cons([sym("ubfm"), 8n, 8n, 1n, 63n], __th_51);
      const __th_53 = cons([sym("movz"), 7n, 64n, 0n], __th_52);
      const __th_54 = cons([sym("sub-r"), 7n, 7n, 8n], __th_53);
      const __th_55 = cons([sym("sub-i"), 10n, 14n, 7n], __th_54);
      const __th_56 = cons([sym("ubfm"), 8n, 14n, 0n, 0n], __th_55);
      const __th_57 = cons([sym("cbnz"), 8n, ".Lr5f_hi1"], __th_56);
      const __th_58 = cons([sym("sub-r"), 13n, 13n, 10n], __th_57);
      const __th_59 = cons([sym("add-r"), 7n, 7n, 13n], __th_58);
      const __th_60 = cons([sym("b"), ".Lr5f_zok"], __th_59);
      const __th_61 = cons([sym("lbl"), ".Lr5f_hi1"], __th_60);
      const __th_62 = cons([sym("sub-r"), 12n, 12n, 10n], __th_61);
      const __th_63 = cons([sym("add-r"), 7n, 7n, 12n], __th_62);
      const __th_64 = cons([sym("lbl"), ".Lr5f_zok"], __th_63);
      const __th_65 = cons([sym("ubfm"), 8n, 7n, 61n, 60n], __th_64);
      const __th_66 = cons([sym("add-r"), 8n, 1n, 8n], __th_65);
      const __th_67 = cons([sym("str-x"), 9n, 8n, 0n], __th_66);
      const __th_68 = cons([sym("cbz"), 9n, ".Lr5f_nq"], __th_67);
      const __th_69 = cons([sym("cmp-r"), 7n, 15n], __th_68);
      const __th_70 = cons([sym("bcond"), "le", ".Lr5f_nq"], __th_69);
      const __th_71 = cons([sym("mov-rr"), 15n, 7n], __th_70);
      const __th_72 = cons([sym("lbl"), ".Lr5f_nq"], __th_71);
      const __th_73 = cons([sym("add-i"), 6n, 6n, 1n], __th_72);
      const __th_74 = cons([sym("cmp-i"), 6n, 64n], __th_73);
      const __th_75 = cons([sym("bcond"), "lo", ".Lr5f_q"], __th_74);
      const __th_76 = cons([sym("str-x"), 15n, 0n, 0n], __th_75);
      const __th_77 = cons([sym("add-i"), 31n, 31n, 512n], __th_76);
      const __th_78 = cons([sym("movz"), 0n, 1n, 0n], __th_77);
      const __th_79 = cons([sym("str-x"), 31n, 28n, 224n], __th_78);
      return cons([sym("ret")], __th_79);
    })()
  );
}

/** Helper: apply signed saturating delta d (v20) to u8 vector reg r (via XOR 0x80 with v29): add when add-p, else sub. */
// local
function xaR5aLpfApply(r: unknown, d: unknown, addP: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("v-eor"), sym("b16"), r, r, 29n], __th_1);
  const __th_3 = cons(xaR5aR3((al_truthy(addP) ? 1310723072n : 1310731264n), r, r, d), __th_2);
  return cons([sym("v-eor"), sym("b16"), r, r, 29n], __th_3);
}

/** Helper: compute MB filter delta v20 = sqxtn/2(sshr.8h(a_nh_lo/hi (v18/v19) * fac + 63 (v21), 7)). */
// local
function xaR5aLpfMbDelta(fac: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("movz"), 14n, fac, 0n], __th_1);
  const __th_3 = cons(xaR5aR2(1308756992n, 28n, 14n), __th_2);
  const __th_4 = cons(xaR5aR3(1314954240n, 20n, 18n, 28n), __th_3);
  const __th_5 = cons(xaR5aR3(1314954240n, 28n, 19n, 28n), __th_4);
  const __th_6 = cons([sym("v-add"), sym("h8"), 20n, 20n, 21n], __th_5);
  const __th_7 = cons([sym("v-add"), sym("h8"), 28n, 28n, 21n], __th_6);
  const __th_8 = cons(xaR5aR2(1327039488n, 20n, 20n), __th_7);
  const __th_9 = cons(xaR5aR2(1327039488n, 28n, 28n), __th_8);
  const __th_10 = cons(xaR5aR2(237062144n, 20n, 20n), __th_9);
  return cons(xaR5aR2(1310803968n, 20n, 28n), __th_10);
}

/** Helper: transpose 8x8 u8 in v0..v7 in-place (uses v16..v23; leaves rows 0..7 in v0..v7 low 64 bits). */
// local
function xaR5aLpfTr8x8(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons(xaR5aR3(1308633088n, 16n, 0n, 1n), __th_1);
  const __th_3 = cons(xaR5aR3(1308649472n, 17n, 0n, 1n), __th_2);
  const __th_4 = cons(xaR5aR3(1308633088n, 18n, 2n, 3n), __th_3);
  const __th_5 = cons(xaR5aR3(1308649472n, 19n, 2n, 3n), __th_4);
  const __th_6 = cons(xaR5aR3(1308633088n, 20n, 4n, 5n), __th_5);
  const __th_7 = cons(xaR5aR3(1308649472n, 21n, 4n, 5n), __th_6);
  const __th_8 = cons(xaR5aR3(1308633088n, 22n, 6n, 7n), __th_7);
  const __th_9 = cons(xaR5aR3(1308649472n, 23n, 6n, 7n), __th_8);
  const __th_10 = cons(xaR5aR3(1312827392n, 0n, 16n, 18n), __th_9);
  const __th_11 = cons(xaR5aR3(1312843776n, 2n, 16n, 18n), __th_10);
  const __th_12 = cons(xaR5aR3(1312827392n, 1n, 17n, 19n), __th_11);
  const __th_13 = cons(xaR5aR3(1312843776n, 3n, 17n, 19n), __th_12);
  const __th_14 = cons(xaR5aR3(1312827392n, 4n, 20n, 22n), __th_13);
  const __th_15 = cons(xaR5aR3(1312843776n, 6n, 20n, 22n), __th_14);
  const __th_16 = cons(xaR5aR3(1312827392n, 5n, 21n, 23n), __th_15);
  const __th_17 = cons(xaR5aR3(1312843776n, 7n, 21n, 23n), __th_16);
  const __th_18 = cons(xaR5aR3(1317021696n, 16n, 0n, 4n), __th_17);
  const __th_19 = cons(xaR5aR3(1317038080n, 20n, 0n, 4n), __th_18);
  const __th_20 = cons(xaR5aR3(1317021696n, 17n, 1n, 5n), __th_19);
  const __th_21 = cons(xaR5aR3(1317038080n, 21n, 1n, 5n), __th_20);
  const __th_22 = cons(xaR5aR3(1317021696n, 18n, 2n, 6n), __th_21);
  const __th_23 = cons(xaR5aR3(1317038080n, 22n, 2n, 6n), __th_22);
  const __th_24 = cons(xaR5aR3(1317021696n, 19n, 3n, 7n), __th_23);
  const __th_25 = cons(xaR5aR3(1317038080n, 23n, 3n, 7n), __th_24);
  const __th_26 = cons([sym("v-mov"), 0n, 16n], __th_25);
  const __th_27 = cons([sym("v-mov"), 1n, 17n], __th_26);
  const __th_28 = cons([sym("v-mov"), 2n, 18n], __th_27);
  const __th_29 = cons([sym("v-mov"), 3n, 19n], __th_28);
  const __th_30 = cons([sym("v-mov"), 4n, 20n], __th_29);
  const __th_31 = cons([sym("v-mov"), 5n, 21n], __th_30);
  const __th_32 = cons([sym("v-mov"), 6n, 22n], __th_31);
  return cons([sym("v-mov"), 7n, 23n], __th_32);
}

/** Helper: zero upper 8 bytes of v25 (fmask) unconditionally when eight-only, else when x4 != 16. */
// local
function xaR5aLpfMask8(eightOnly: unknown, l8: unknown, acc: unknown): unknown {
  if (al_truthy(eightOnly)) {
    return cons(xaR5aR3(1321216000n, 25n, 25n, 30n), acc);
  } else {
    const __th_1 = acc;
    const __th_2 = cons([sym("cmp-i"), 4n, 16n], __th_1);
    const __th_3 = cons([sym("bcond"), "eq", l8], __th_2);
    const __th_4 = cons(xaR5aR3(1321216000n, 25n, 25n, 30n), __th_3);
    return cons([sym("lbl"), l8], __th_4);
  }
}

/**
 * Core NEON RFC 6386 VP8 normal filter on 16 (or 8) parallel lanes in v0..v7 (p3..q3).
 * Inputs: x5=lim, x6=thresh2, x8=hev, x10=is_mb, x4=cnt. Sets x12=nonhev_any; jumps to lskip if fmask==0.
 */
// local
function xaR5aLpfCore(pfx: unknown, lskip: unknown, eightOnly: unknown, acc: unknown): unknown {
  const l8 = (pfx + "_8");
  const lin = (pfx + "_in");
  const ldone = (pfx + "_dn");
  const __th_1 = acc;
  const __th_2 = cons([sym("v-movi0"), 30n], __th_1);
  const __th_3 = cons([sym("movz"), 14n, 128n, 0n], __th_2);
  const __th_4 = cons(xaR5aR2(1308691456n, 29n, 14n), __th_3);
  const __th_5 = cons(xaR5aR3(1847620608n, 16n, 2n, 3n), __th_4);
  const __th_6 = cons(xaR5aR3(1847620608n, 17n, 4n, 5n), __th_5);
  const __th_7 = cons(xaR5aR3(1847616512n, 18n, 16n, 17n), __th_6);
  const __th_8 = cons(xaR5aR2(1308691456n, 28n, 8n), __th_7);
  const __th_9 = cons(xaR5aR3(1847602176n, 24n, 18n, 28n), __th_8);
  const __th_10 = cons([sym("v-cmeq"), sym("b16"), 24n, 24n, 30n], __th_9);
  const __th_11 = cons([sym("v-cmeq"), sym("b16"), 28n, 30n, 30n], __th_10);
  const __th_12 = cons([sym("v-eor"), sym("b16"), 24n, 24n, 28n], __th_11);
  const __th_13 = cons(xaR5aR3(1847620608n, 16n, 1n, 2n), __th_12);
  const __th_14 = cons(xaR5aR3(1847616512n, 18n, 18n, 16n), __th_13);
  const __th_15 = cons(xaR5aR3(1847620608n, 16n, 5n, 6n), __th_14);
  const __th_16 = cons(xaR5aR3(1847616512n, 18n, 18n, 16n), __th_15);
  const __th_17 = cons(xaR5aR3(1847620608n, 16n, 0n, 1n), __th_16);
  const __th_18 = cons(xaR5aR3(1847616512n, 18n, 18n, 16n), __th_17);
  const __th_19 = cons(xaR5aR3(1847620608n, 16n, 6n, 7n), __th_18);
  const __th_20 = cons(xaR5aR3(1847616512n, 18n, 18n, 16n), __th_19);
  const __th_21 = cons(xaR5aR2(1308691456n, 28n, 5n), __th_20);
  const __th_22 = cons(xaR5aR3(1847602176n, 25n, 18n, 28n), __th_21);
  const __th_23 = cons([sym("v-cmeq"), sym("b16"), 25n, 25n, 30n], __th_22);
  const __th_24 = cons(xaR5aR3(1847620608n, 16n, 3n, 4n), __th_23);
  const __th_25 = cons(xaR5aR3(1847620608n, 17n, 2n, 5n), __th_24);
  const __th_26 = cons([sym("add-i"), 14n, 6n, 1n], __th_25);
  const __th_27 = cons(xaR5aR2(1308756992n, 28n, 14n), __th_26);
  const __th_28 = cons(xaR5aR2(789095424n, 18n, 16n), __th_27);
  const __th_29 = cons(xaR5aR2(789095424n, 19n, 17n), __th_28);
  const __th_30 = cons(xaR5aR2(1326601216n, 18n, 18n), __th_29);
  const __th_31 = cons([sym("v-add"), sym("h8"), 18n, 18n, 19n], __th_30);
  const __th_32 = cons(xaR5aR3(1314927616n, 20n, 28n, 18n), __th_31);
  const __th_33 = cons(xaR5aR2(1862837248n, 18n, 16n), __th_32);
  const __th_34 = cons(xaR5aR2(1862837248n, 19n, 17n), __th_33);
  const __th_35 = cons(xaR5aR2(1326601216n, 18n, 18n), __th_34);
  const __th_36 = cons([sym("v-add"), sym("h8"), 18n, 18n, 19n], __th_35);
  const __th_37 = cons(xaR5aR3(1314927616n, 21n, 28n, 18n), __th_36);
  const __th_38 = cons(xaR5aR2(237062144n, 26n, 20n), __th_37);
  const __th_39 = cons(xaR5aR2(1310803968n, 26n, 21n), __th_38);
  const __th_40 = cons([sym("v-and"), sym("b16"), 25n, 25n, 26n], __th_39);
  const __th_41 = xaR5aLpfMask8(eightOnly, l8, __th_40);
  const __th_42 = cons(xaR5aR2(1848682496n, 28n, 25n), __th_41);
  const __th_43 = cons([sym("v-umov-s"), 14n, 28n, 0n], __th_42);
  const __th_44 = cons([sym("cbz"), 14n, lskip], __th_43);
  const __th_45 = cons(xaR5aR3(1314921472n, 26n, 25n, 24n), __th_44);
  const __th_46 = cons(xaR5aR2(1848682496n, 28n, 26n), __th_45);
  const __th_47 = cons([sym("v-umov-s"), 12n, 28n, 0n], __th_46);
  const __th_48 = cons([sym("v-eor"), sym("b16"), 18n, 2n, 29n], __th_47);
  const __th_49 = cons([sym("v-eor"), sym("b16"), 19n, 5n, 29n], __th_48);
  const __th_50 = cons(xaR5aR3(1310731264n, 20n, 18n, 19n), __th_49);
  const __th_51 = cons(xaR5aR2(252224512n, 18n, 20n), __th_50);
  const __th_52 = cons(xaR5aR2(1325966336n, 19n, 20n), __th_51);
  const __th_53 = cons([sym("movz"), 14n, 3n, 0n], __th_52);
  const __th_54 = cons(xaR5aR2(1308756992n, 28n, 14n), __th_53);
  const __th_55 = cons(xaR5aR2(789095424n, 16n, 4n), __th_54);
  const __th_56 = cons(xaR5aR2(789095424n, 20n, 3n), __th_55);
  const __th_57 = cons([sym("v-sub"), sym("h8"), 16n, 16n, 20n], __th_56);
  const __th_58 = cons(xaR5aR3(1314954240n, 16n, 16n, 28n), __th_57);
  const __th_59 = cons(xaR5aR2(1862837248n, 17n, 4n), __th_58);
  const __th_60 = cons(xaR5aR2(1862837248n, 20n, 3n), __th_59);
  const __th_61 = cons([sym("v-sub"), sym("h8"), 17n, 17n, 20n], __th_60);
  const __th_62 = cons(xaR5aR3(1314954240n, 17n, 17n, 28n), __th_61);
  const __th_63 = cons([sym("v-add"), sym("h8"), 18n, 18n, 16n], __th_62);
  const __th_64 = cons([sym("v-add"), sym("h8"), 19n, 19n, 17n], __th_63);
  const __th_65 = cons(xaR5aR2(237062144n, 27n, 18n), __th_64);
  const __th_66 = cons(xaR5aR2(1310803968n, 27n, 19n), __th_65);
  const __th_67 = cons([sym("v-and"), sym("b16"), 27n, 27n, 25n], __th_66);
  const __th_68 = cons([sym("movz"), 14n, 4n, 0n], __th_67);
  const __th_69 = cons(xaR5aR2(1308691456n, 28n, 14n), __th_68);
  const __th_70 = cons(xaR5aR3(1310723072n, 22n, 27n, 28n), __th_69);
  const __th_71 = cons(xaR5aR2(1326253056n, 22n, 22n), __th_70);
  const __th_72 = cons([sym("movz"), 14n, 3n, 0n], __th_71);
  const __th_73 = cons(xaR5aR2(1308691456n, 28n, 14n), __th_72);
  const __th_74 = cons(xaR5aR3(1310723072n, 23n, 27n, 28n), __th_73);
  const __th_75 = cons(xaR5aR2(1326253056n, 23n, 23n), __th_74);
  const __th_76 = cons([sym("cbz"), 10n, lin], __th_75);
  const __th_77 = cons(xaR5aR3(1314921472n, 26n, 27n, 24n), __th_76);
  const __th_78 = cons(xaR5aR2(252224512n, 18n, 26n), __th_77);
  const __th_79 = cons(xaR5aR2(1325966336n, 19n, 26n), __th_78);
  const __th_80 = cons([sym("movz"), 14n, 63n, 0n], __th_79);
  const __th_81 = cons(xaR5aR2(1308756992n, 21n, 14n), __th_80);
  const __th_82 = xaR5aLpfMbDelta(27n, __th_81);
  const __th_83 = cons([sym("v-mov"), 28n, 24n], __th_82);
  const __th_84 = cons([sym("v-bsl"), sym("b16"), 28n, 23n, 20n], __th_83);
  const __th_85 = xaR5aLpfApply(3n, 28n, true, __th_84);
  const __th_86 = cons([sym("v-mov"), 28n, 24n], __th_85);
  const __th_87 = cons([sym("v-bsl"), sym("b16"), 28n, 22n, 20n], __th_86);
  const __th_88 = xaR5aLpfApply(4n, 28n, null, __th_87);
  const __th_89 = cons([sym("cbz"), 12n, ldone], __th_88);
  const __th_90 = xaR5aLpfMbDelta(18n, __th_89);
  const __th_91 = xaR5aLpfApply(2n, 20n, true, __th_90);
  const __th_92 = xaR5aLpfApply(5n, 20n, null, __th_91);
  const __th_93 = xaR5aLpfMbDelta(9n, __th_92);
  const __th_94 = xaR5aLpfApply(1n, 20n, true, __th_93);
  const __th_95 = xaR5aLpfApply(6n, 20n, null, __th_94);
  const __th_96 = cons([sym("b"), ldone], __th_95);
  const __th_97 = cons([sym("lbl"), lin], __th_96);
  const __th_98 = cons(xaR5aR2(237062144n, 27n, 16n), __th_97);
  const __th_99 = cons(xaR5aR2(1310803968n, 27n, 17n), __th_98);
  const __th_100 = cons([sym("v-and"), sym("b16"), 27n, 27n, 26n], __th_99);
  const __th_101 = cons([sym("movz"), 14n, 4n, 0n], __th_100);
  const __th_102 = cons(xaR5aR2(1308691456n, 28n, 14n), __th_101);
  const __th_103 = cons(xaR5aR3(1310723072n, 20n, 27n, 28n), __th_102);
  const __th_104 = cons(xaR5aR2(1326253056n, 20n, 20n), __th_103);
  const __th_105 = cons([sym("movz"), 14n, 3n, 0n], __th_104);
  const __th_106 = cons(xaR5aR2(1308691456n, 28n, 14n), __th_105);
  const __th_107 = cons(xaR5aR3(1310723072n, 21n, 27n, 28n), __th_106);
  const __th_108 = cons(xaR5aR2(1326253056n, 21n, 21n), __th_107);
  const __th_109 = cons([sym("v-mov"), 28n, 24n], __th_108);
  const __th_110 = cons([sym("v-bsl"), sym("b16"), 28n, 23n, 21n], __th_109);
  const __th_111 = xaR5aLpfApply(3n, 28n, true, __th_110);
  const __th_112 = cons([sym("v-mov"), 28n, 24n], __th_111);
  const __th_113 = cons([sym("v-bsl"), sym("b16"), 28n, 22n, 20n], __th_112);
  const __th_114 = xaR5aLpfApply(4n, 28n, null, __th_113);
  const __th_115 = cons([sym("cbz"), 12n, ldone], __th_114);
  const __th_116 = cons([sym("movz"), 14n, 1n, 0n], __th_115);
  const __th_117 = cons(xaR5aR2(1308756992n, 28n, 14n), __th_116);
  const __th_118 = cons(xaR5aR2(252224512n, 18n, 20n), __th_117);
  const __th_119 = cons(xaR5aR2(1325966336n, 19n, 20n), __th_118);
  const __th_120 = cons([sym("v-add"), sym("h8"), 18n, 18n, 28n], __th_119);
  const __th_121 = cons([sym("v-add"), sym("h8"), 19n, 19n, 28n], __th_120);
  const __th_122 = cons(xaR5aR2(1327432704n, 18n, 18n), __th_121);
  const __th_123 = cons(xaR5aR2(1327432704n, 19n, 19n), __th_122);
  const __th_124 = cons(xaR5aR2(237062144n, 20n, 18n), __th_123);
  const __th_125 = cons(xaR5aR2(1310803968n, 20n, 19n), __th_124);
  const __th_126 = xaR5aLpfApply(2n, 20n, true, __th_125);
  const __th_127 = xaR5aLpfApply(5n, 20n, null, __th_126);
  return cons([sym("lbl"), ldone], __th_127);
}

/** Store 8 transposed V-chunk rows from v0..v7 into [x7 + r*x2]: kind 0=all-HEV (2B), 1=Inner (4B), 2=MB (6B). */
// local
function xaR5aLpfVstLoop(r: unknown, kind: unknown, acc: unknown): unknown {
  if ((r >= 8n)) {
    return acc;
  } else {
    const a0 = cons(xaR5aR2(1309162496n, 14n, r), acc);
    return xaR5aLpfVstLoop((r + 1n), kind, ((kind === 0n) ? (() => {
      const __th_1 = a0;
      const __th_2 = cons([sym("ubfm"), 14n, 14n, 24n, 63n], __th_1);
      const __th_3 = cons([sym("sub-i"), 13n, 7n, 1n], __th_2);
      const __th_4 = cons([sym("str-h"), 14n, 13n, 0n], __th_3);
      return cons([sym("add-r"), 7n, 7n, 2n], __th_4);
    })() : ((kind === 1n) ? (() => {
      const __th_1 = a0;
      const __th_2 = cons([sym("ubfm"), 14n, 14n, 16n, 63n], __th_1);
      const __th_3 = cons([sym("sub-i"), 13n, 7n, 2n], __th_2);
      const __th_4 = cons([sym("str-w"), 14n, 13n, 0n], __th_3);
      return cons([sym("add-r"), 7n, 7n, 2n], __th_4);
    })() : (() => {
      const __th_1 = a0;
      const __th_2 = cons([sym("ubfm"), 14n, 14n, 8n, 63n], __th_1);
      const __th_3 = cons([sym("sub-i"), 13n, 7n, 3n], __th_2);
      const __th_4 = cons([sym("str-w"), 14n, 13n, 0n], __th_3);
      const __th_5 = cons([sym("ubfm"), 14n, 14n, 32n, 63n], __th_4);
      const __th_6 = cons([sym("add-i"), 13n, 7n, 1n], __th_5);
      const __th_7 = cons([sym("str-h"), 14n, 13n, 0n], __th_6);
      return cons([sym("add-r"), 7n, 7n, 2n], __th_7);
    })())));
  }
}

/** Emit `rt_r5_vp8_lpf_hw(x0=mcm, x1=dp, x2=stride, x3=blh) -> x0=cnt` (full NEON H-16/H-8/V-16/V-8, zero x16). */
// local
function xaR5aVp8LpfIr(lbl: unknown): unknown {
  return reverse(
    (() => {
      const __th_1 = [[sym("lbl"), lbl]];
      const __th_2 = cons([sym("ubfm"), 4n, 0n, 4n, 11n], __th_1);
      const __th_3 = cons([sym("ubfm"), 5n, 3n, 8n, 15n], __th_2);
      const __th_4 = cons([sym("ubfm"), 6n, 3n, 16n, 23n], __th_3);
      const __th_5 = cons([sym("ubfm"), 6n, 6n, 63n, 62n], __th_4);
      const __th_6 = cons([sym("add-i"), 6n, 6n, 1n], __th_5);
      const __th_7 = cons([sym("ubfm"), 8n, 3n, 0n, 7n], __th_6);
      const __th_8 = cons([sym("ubfm"), 0n, 0n, 0n, 3n], __th_7);
      const __th_9 = cons([sym("movz"), 10n, 0n, 0n], __th_8);
      const __th_10 = cons([sym("cmp-i"), 0n, 2n], __th_9);
      const __th_11 = cons([sym("bcond"), "hs", ".Lr5l_m0"], __th_10);
      const __th_12 = cons([sym("movz"), 10n, 1n, 0n], __th_11);
      const __th_13 = cons([sym("lbl"), ".Lr5l_m0"], __th_12);
      const __th_14 = cons([sym("ubfm"), 9n, 0n, 0n, 0n], __th_13);
      const __th_15 = cons([sym("cbnz"), 9n, ".Lr5l_v"], __th_14);
      const __th_16 = cons([sym("sub-r"), 7n, 1n, 2n], __th_15);
      const __th_17 = cons([sym("sub-r"), 7n, 7n, 2n], __th_16);
      const __th_18 = cons([sym("sub-r"), 7n, 7n, 2n], __th_17);
      const __th_19 = cons([sym("sub-r"), 7n, 7n, 2n], __th_18);
      const __th_20 = cons([sym("cmp-i"), 4n, 16n], __th_19);
      const __th_21 = cons([sym("bcond"), "ne", ".Lr5l_h8ld"], __th_20);
      const __th_22 = cons([sym("ldr-q"), 0n, 7n, 0n], __th_21);
      const __th_23 = cons([sym("add-r"), 7n, 7n, 2n], __th_22);
      const __th_24 = cons([sym("ldr-q"), 1n, 7n, 0n], __th_23);
      const __th_25 = cons([sym("add-r"), 7n, 7n, 2n], __th_24);
      const __th_26 = cons([sym("ldr-q"), 2n, 7n, 0n], __th_25);
      const __th_27 = cons([sym("add-r"), 7n, 7n, 2n], __th_26);
      const __th_28 = cons([sym("ldr-q"), 3n, 7n, 0n], __th_27);
      const __th_29 = cons([sym("add-r"), 7n, 7n, 2n], __th_28);
      const __th_30 = cons([sym("ldr-q"), 4n, 7n, 0n], __th_29);
      const __th_31 = cons([sym("add-r"), 7n, 7n, 2n], __th_30);
      const __th_32 = cons([sym("ldr-q"), 5n, 7n, 0n], __th_31);
      const __th_33 = cons([sym("add-r"), 7n, 7n, 2n], __th_32);
      const __th_34 = cons([sym("ldr-q"), 6n, 7n, 0n], __th_33);
      const __th_35 = cons([sym("add-r"), 7n, 7n, 2n], __th_34);
      const __th_36 = cons([sym("ldr-q"), 7n, 7n, 0n], __th_35);
      const __th_37 = cons([sym("b"), ".Lr5l_hcore"], __th_36);
      const __th_38 = cons([sym("lbl"), ".Lr5l_h8ld"], __th_37);
      const __th_39 = cons(xaR5aR2(4248829952n, 0n, 7n), __th_38);
      const __th_40 = cons([sym("add-r"), 7n, 7n, 2n], __th_39);
      const __th_41 = cons(xaR5aR2(4248829952n, 1n, 7n), __th_40);
      const __th_42 = cons([sym("add-r"), 7n, 7n, 2n], __th_41);
      const __th_43 = cons(xaR5aR2(4248829952n, 2n, 7n), __th_42);
      const __th_44 = cons([sym("add-r"), 7n, 7n, 2n], __th_43);
      const __th_45 = cons(xaR5aR2(4248829952n, 3n, 7n), __th_44);
      const __th_46 = cons([sym("add-r"), 7n, 7n, 2n], __th_45);
      const __th_47 = cons(xaR5aR2(4248829952n, 4n, 7n), __th_46);
      const __th_48 = cons([sym("add-r"), 7n, 7n, 2n], __th_47);
      const __th_49 = cons(xaR5aR2(4248829952n, 5n, 7n), __th_48);
      const __th_50 = cons([sym("add-r"), 7n, 7n, 2n], __th_49);
      const __th_51 = cons(xaR5aR2(4248829952n, 6n, 7n), __th_50);
      const __th_52 = cons([sym("add-r"), 7n, 7n, 2n], __th_51);
      const __th_53 = cons(xaR5aR2(4248829952n, 7n, 7n), __th_52);
      const __th_54 = cons([sym("lbl"), ".Lr5l_hcore"], __th_53);
      const __th_55 = xaR5aLpfCore(".Lr5l_h", ".Lr5l_ret", null, __th_54);
      const __th_56 = cons([sym("sub-r"), 7n, 1n, 2n], __th_55);
      const __th_57 = cons([sym("sub-r"), 7n, 7n, 2n], __th_56);
      const __th_58 = cons([sym("sub-r"), 7n, 7n, 2n], __th_57);
      const __th_59 = cons([sym("cmp-i"), 4n, 16n], __th_58);
      const __th_60 = cons([sym("bcond"), "ne", ".Lr5l_h8st"], __th_59);
      const __th_61 = cons([sym("cbz"), 12n, ".Lr5l_h16hev"], __th_60);
      const __th_62 = cons([sym("cbz"), 10n, ".Lr5l_h16in"], __th_61);
      const __th_63 = cons([sym("str-q"), 1n, 7n, 0n], __th_62);
      const __th_64 = cons([sym("lbl"), ".Lr5l_h16in"], __th_63);
      const __th_65 = cons([sym("add-r"), 7n, 7n, 2n], __th_64);
      const __th_66 = cons([sym("str-q"), 2n, 7n, 0n], __th_65);
      const __th_67 = cons([sym("add-r"), 7n, 7n, 2n], __th_66);
      const __th_68 = cons([sym("str-q"), 3n, 7n, 0n], __th_67);
      const __th_69 = cons([sym("add-r"), 7n, 7n, 2n], __th_68);
      const __th_70 = cons([sym("str-q"), 4n, 7n, 0n], __th_69);
      const __th_71 = cons([sym("add-r"), 7n, 7n, 2n], __th_70);
      const __th_72 = cons([sym("str-q"), 5n, 7n, 0n], __th_71);
      const __th_73 = cons([sym("cbz"), 10n, ".Lr5l_ret"], __th_72);
      const __th_74 = cons([sym("add-r"), 7n, 7n, 2n], __th_73);
      const __th_75 = cons([sym("str-q"), 6n, 7n, 0n], __th_74);
      const __th_76 = cons([sym("b"), ".Lr5l_ret"], __th_75);
      const __th_77 = cons([sym("lbl"), ".Lr5l_h16hev"], __th_76);
      const __th_78 = cons([sym("add-r"), 7n, 7n, 2n], __th_77);
      const __th_79 = cons([sym("add-r"), 7n, 7n, 2n], __th_78);
      const __th_80 = cons([sym("str-q"), 3n, 7n, 0n], __th_79);
      const __th_81 = cons([sym("add-r"), 7n, 7n, 2n], __th_80);
      const __th_82 = cons([sym("str-q"), 4n, 7n, 0n], __th_81);
      const __th_83 = cons([sym("b"), ".Lr5l_ret"], __th_82);
      const __th_84 = cons([sym("lbl"), ".Lr5l_h8st"], __th_83);
      const __th_85 = cons([sym("cbz"), 12n, ".Lr5l_h8hev"], __th_84);
      const __th_86 = cons([sym("cbz"), 10n, ".Lr5l_h8in"], __th_85);
      const __th_87 = cons(xaR5aR2(4244635648n, 1n, 7n), __th_86);
      const __th_88 = cons([sym("lbl"), ".Lr5l_h8in"], __th_87);
      const __th_89 = cons([sym("add-r"), 7n, 7n, 2n], __th_88);
      const __th_90 = cons(xaR5aR2(4244635648n, 2n, 7n), __th_89);
      const __th_91 = cons([sym("add-r"), 7n, 7n, 2n], __th_90);
      const __th_92 = cons(xaR5aR2(4244635648n, 3n, 7n), __th_91);
      const __th_93 = cons([sym("add-r"), 7n, 7n, 2n], __th_92);
      const __th_94 = cons(xaR5aR2(4244635648n, 4n, 7n), __th_93);
      const __th_95 = cons([sym("add-r"), 7n, 7n, 2n], __th_94);
      const __th_96 = cons(xaR5aR2(4244635648n, 5n, 7n), __th_95);
      const __th_97 = cons([sym("cbz"), 10n, ".Lr5l_ret"], __th_96);
      const __th_98 = cons([sym("add-r"), 7n, 7n, 2n], __th_97);
      const __th_99 = cons(xaR5aR2(4244635648n, 6n, 7n), __th_98);
      const __th_100 = cons([sym("b"), ".Lr5l_ret"], __th_99);
      const __th_101 = cons([sym("lbl"), ".Lr5l_h8hev"], __th_100);
      const __th_102 = cons([sym("add-r"), 7n, 7n, 2n], __th_101);
      const __th_103 = cons([sym("add-r"), 7n, 7n, 2n], __th_102);
      const __th_104 = cons(xaR5aR2(4244635648n, 3n, 7n), __th_103);
      const __th_105 = cons([sym("add-r"), 7n, 7n, 2n], __th_104);
      const __th_106 = cons(xaR5aR2(4244635648n, 4n, 7n), __th_105);
      const __th_107 = cons([sym("b"), ".Lr5l_ret"], __th_106);
      const __th_108 = cons([sym("lbl"), ".Lr5l_v"], __th_107);
      const __th_109 = cons([sym("ubfm"), 11n, 4n, 3n, 63n], __th_108);
      const __th_110 = cons([sym("lbl"), ".Lr5l_vlp"], __th_109);
      const __th_111 = cons([sym("sub-i"), 7n, 1n, 4n], __th_110);
      const __th_112 = cons(xaR5aR2(4248829952n, 0n, 7n), __th_111);
      const __th_113 = cons([sym("add-r"), 7n, 7n, 2n], __th_112);
      const __th_114 = cons(xaR5aR2(4248829952n, 1n, 7n), __th_113);
      const __th_115 = cons([sym("add-r"), 7n, 7n, 2n], __th_114);
      const __th_116 = cons(xaR5aR2(4248829952n, 2n, 7n), __th_115);
      const __th_117 = cons([sym("add-r"), 7n, 7n, 2n], __th_116);
      const __th_118 = cons(xaR5aR2(4248829952n, 3n, 7n), __th_117);
      const __th_119 = cons([sym("add-r"), 7n, 7n, 2n], __th_118);
      const __th_120 = cons(xaR5aR2(4248829952n, 4n, 7n), __th_119);
      const __th_121 = cons([sym("add-r"), 7n, 7n, 2n], __th_120);
      const __th_122 = cons(xaR5aR2(4248829952n, 5n, 7n), __th_121);
      const __th_123 = cons([sym("add-r"), 7n, 7n, 2n], __th_122);
      const __th_124 = cons(xaR5aR2(4248829952n, 6n, 7n), __th_123);
      const __th_125 = cons([sym("add-r"), 7n, 7n, 2n], __th_124);
      const __th_126 = cons(xaR5aR2(4248829952n, 7n, 7n), __th_125);
      const __th_127 = xaR5aLpfTr8x8(__th_126);
      const __th_128 = xaR5aLpfCore(".Lr5l_v", ".Lr5l_vnxt", true, __th_127);
      const __th_129 = xaR5aLpfTr8x8(__th_128);
      const __th_130 = cons([sym("mov-rr"), 7n, 1n], __th_129);
      const __th_131 = cons([sym("cbz"), 12n, ".Lr5l_vhev"], __th_130);
      const __th_132 = cons([sym("cbz"), 10n, ".Lr5l_vin"], __th_131);
      const __th_133 = xaR5aLpfVstLoop(0n, 2n, __th_132);
      const __th_134 = cons([sym("b"), ".Lr5l_vnxt"], __th_133);
      const __th_135 = cons([sym("lbl"), ".Lr5l_vin"], __th_134);
      const __th_136 = xaR5aLpfVstLoop(0n, 1n, __th_135);
      const __th_137 = cons([sym("b"), ".Lr5l_vnxt"], __th_136);
      const __th_138 = cons([sym("lbl"), ".Lr5l_vhev"], __th_137);
      const __th_139 = xaR5aLpfVstLoop(0n, 0n, __th_138);
      const __th_140 = cons([sym("lbl"), ".Lr5l_vnxt"], __th_139);
      const __th_141 = cons([sym("sub-i"), 11n, 11n, 1n], __th_140);
      const __th_142 = cons([sym("cbz"), 11n, ".Lr5l_ret"], __th_141);
      const __th_143 = cons([sym("ubfm"), 14n, 2n, 61n, 60n], __th_142);
      const __th_144 = cons([sym("add-r"), 1n, 1n, 14n], __th_143);
      const __th_145 = cons([sym("b"), ".Lr5l_vlp"], __th_144);
      const __th_146 = cons([sym("lbl"), ".Lr5l_ret"], __th_145);
      const __th_147 = cons([sym("mov-rr"), 0n, 4n], __th_146);
      const __th_148 = cons([sym("str-x"), 31n, 28n, 224n], __th_147);
      return cons([sym("ret")], __th_148);
    })()
  );
}

/** Dispatch R5 hand-assembled AArch64 NEON `a64-media-hw` routines by name (returns nil if not an R5 leaf). */
export function xaA64R5MediaLeafIr(fname: unknown, lbl: unknown): unknown {
  if (al_equal(fname, "rt_r5_png_unfilter_hw")) {
    return xaR5aPngUnfilterIr(lbl);
  } else if (al_equal(fname, "rt_r5_vp8l_xform_hw")) {
    return xaR5aVp8lXformIr(lbl);
  } else if (al_equal(fname, "rt_r5_idct8x8_hw")) {
    return xaR5aIdct8x8Ir(lbl);
  } else if (al_equal(fname, "rt_r5_fdct8x8_hw")) {
    return xaR5aFdct8x8Ir(lbl);
  } else if (al_equal(fname, "rt_r5_vp8_lpf_hw")) {
    return xaR5aVp8LpfIr(lbl);
  } else {
    return null;
  }
}

