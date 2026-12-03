// [Alien pure view (ts) | 74 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.

/** Enforce the sandbox 4096-limb BigInt cap (TLS[320]==2) before allocating a BigInt object. */
export function xaRtEmitAbigSbchkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_abig_sbok"), cmpRi(7n, 4096n), jcc("a", "rt_sandbox_mem_err"), label("rt_abig_sbok"));
}

/** Emit rt_alloc_big: allocate and zero-fill a base-2^32 BigInt object (tag 6, header tag 48, sign, nlimbs). */
export function xaRtEmitBigAllocOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_alloc_big"), xaRtEmitAbigSbchkOnto, xaRtProWith(3n, 32n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), shlRi(7n, 2n), addRi(7n, 31n), andRi(7n, -8n), movMr(5n, -56n, 7n), call("rt_alloc"), movRm(1n, 5n, -56n), movRr(2n, 1n), shlRi(2n, 8n), orRi(2n, 48n), movMr(0n, 0n, 2n), movRm(2n, 5n, -48n), movMr(0n, 8n, 2n), movRm(2n, 5n, -40n), movMr(0n, 16n, 2n), movRi(2n, 24n), movRi(8n, 0n), label("rt_abig_zloop"), cmpRr(2n, 1n), jcc("ae", "rt_abig_zdone"), movRr(9n, 0n), addRr(9n, 2n), movMr(9n, 0n, 8n), addRi(2n, 8n), jmp("rt_abig_zloop"), label("rt_abig_zdone"), addRi(0n, 6n), xaRtEpiOnto);
}

/** Emit rt_big_norm: strip leading zero limbs and demote BigInts fitting in 61-bit signed fixnums back to tag 0. */
export function xaRtEmitBigNormOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_big_norm"), leaRm(8n, 7n, -6n), movRm(1n, 8n, 16n), leaRm(9n, 8n, 24n), label("rt_bnorm_strip"), cmpRi(1n, 0n), jcc("le", "rt_bnorm_zero"), movRr(2n, 1n), subRi(2n, 1n), movRx32(10n, 9n, 2n), cmpRi(10n, 0n), jcc("ne", "rt_bnorm_check"), subRi(1n, 1n), jmp("rt_bnorm_strip"), label("rt_bnorm_zero"), movRi(0n, 0n), ret(), label("rt_bnorm_check"), movMr(8n, 16n, 1n), cmpRi(1n, 2n), jcc("a", "rt_bnorm_keep"), movRi(2n, 0n), movRx32(10n, 9n, 2n), cmpRi(1n, 2n), jcc("ne", "rt_bnorm_fit"), movRi(2n, 1n), movRx32(11n, 9n, 2n), shlRi(11n, 32n), orRr(10n, 11n), label("rt_bnorm_fit"), movRm(6n, 8n, 8n), cmpRi(6n, 0n), jcc("l", "rt_bnorm_neg"), movRi(11n, 1152921504606846975n), cmpRr(10n, 11n), jcc("a", "rt_bnorm_keep"), movRr(0n, 10n), shlRi(0n, 3n), ret(), label("rt_bnorm_neg"), movRi(11n, 1152921504606846976n), cmpRr(10n, 11n), jcc("a", "rt_bnorm_keep"), movRr(0n, 10n), negR(0n), shlRi(0n, 3n), ret(), label("rt_bnorm_keep"), movRr(0n, 7n), ret());
}

/**
 * Dynamic f64 arithmetic/comparison: the generic numeric slow paths accept two boxed f64 operands with the
 * typed (f64+ f64- f64* f64/ f64< f64> f64=) semantics. Mixed int/f64 operands keep raising "Expected integer".
 */
export function xaRtF64DynGuard(lbl: unknown, target: unknown, inner: unknown, acc: unknown): unknown {
  return xaAsm(acc, label(lbl), call("rt_f64_both"), jcc("ne", inner), jmp(target), label(inner));
}

/** Route dynamic (/) with two boxed f64 operands to rt_fw_div while rejecting f64 for (mod). */
export function xaRtF64DivGuard(acc: unknown): unknown {
  return xaAsm(acc, label("rt_divmod_big"), cmpRi(8n, 0n), jcc("ne", "rt_divmod_big_i"), call("rt_f64_both"), jcc("ne", "rt_divmod_big_i"), jmp("rt_fw_div"), label("rt_divmod_big_i"));
}

/**
 * rt_f64_both: ZF=1 iff rdi and rsi are both boxed f64 (clobbers rax only).
 * rt_cmp_f64: three-way compare of two boxed f64 (-1/0/1; 2 = unordered/NaN, which every comparison treats as false).
 * rt_cmp_i: rt_cmp for <= / >= : like rt_cmp, but a pair of boxed f64 is rejected (typed f64 <= / >= is an error too).
 */
export function xaRtEmitF64DynOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_f64_both"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_f64_both_no"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 216n), jcc("ne", "rt_f64_both_no"), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_f64_both_no"), movRm(0n, 6n, -5n), andRi(0n, 248n), cmpRi(0n, 216n), ret(), label("rt_f64_both_no"), movRi(0n, 1n), cmpRi(0n, 0n), ret(), xaRtEmitF64Dyn2Onto);
}

/** Emit rt_cmp_f64 (three-way IEEE compare returning 2 on NaN) and rt_cmp_i (integer-only <=/>= guard). */
export function xaRtEmitF64Dyn2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_cmp_f64"), call("rt_f64_unbox2"), ucomisdXx(0n, 0n), jcc("b", "rt_cmp_f64_nan"), ucomisdXx(1n, 1n), jcc("b", "rt_cmp_f64_nan"), ucomisdXx(0n, 1n), jcc("b", "rt_cmp_f64_lt"), jcc("a", "rt_cmp_f64_gt"), movRi(0n, 0n), ret(), label("rt_cmp_f64_lt"), movRi(0n, -1n), ret(), label("rt_cmp_f64_gt"), movRi(0n, 1n), ret(), label("rt_cmp_f64_nan"), movRi(0n, 2n), ret(), label("rt_cmp_i"), call("rt_f64_both"), jcc("ne", "rt_cmp"), jmp("rt_err_not_num"), xaRtEmitF64WrapOnto);
}

/**
 * Tail-position (apply f a... lst): stages the call into argument registers and returns 1 (r10 = closure) when the
 * target is a fixed-arity closure whose arity equals the spread argument count (<= 6 and a proper list), else 0 and the
 * caller falls back to the regular rt_b_apply path (which raises the precise errors). Charges the same per-element tick.
 */
export function xaRtEmitApplyTpOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_apply_tp"), cmpRi(7n, 2n), jcc("l", "rt_atp_fail"), movRm(10n, 6n, 0n), movRr(0n, 10n), andRi(0n, 7n), cmpRi(0n, 4n), jcc("ne", "rt_atp_fail"), movRm(8n, 10n, 12n), cmpRi(8n, 0n), jcc("l", "rt_atp_fail"), cmpRi(8n, 6n), jcc("g", "rt_atp_fail"), movRr(11n, 7n), subRi(11n, 2n), movRr(0n, 8n), subRr(0n, 11n), jcc("l", "rt_atp_fail"), movRr(1n, 7n), subRi(1n, 1n), movRx64(9n, 6n, 1n), movRi(2n, 0n), label("rt_atp_cnt"), movRr(1n, 9n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_atp_end"), cmpRr(2n, 0n), jcc("ge", "rt_atp_fail"), addRi(2n, 1n), movRm(9n, 9n, 15n), jmp("rt_atp_cnt"), label("rt_atp_end"), cmpRi(9n, 7n), jcc("ne", "rt_atp_fail"), cmpRr(2n, 0n), jcc("ne", "rt_atp_fail"), movRr(11n, 2n), label("rt_atp_tick"), cmpRi(11n, 0n), jcc("e", "rt_atp_tickd"), call("rt_sandbox_tick"), subRi(11n, 1n), jmp("rt_atp_tick"), label("rt_atp_tickd"), subRi(4n, 48n), movRi(1n, 0n), movRr(11n, 7n), subRi(11n, 2n), label("rt_atp_pf"), cmpRr(1n, 11n), jcc("ge", "rt_atp_pdone"), movRr(0n, 1n), addRi(0n, 1n), movRx64(0n, 6n, 0n), movXr64(4n, 1n, 0n), addRi(1n, 1n), jmp("rt_atp_pf"), label("rt_atp_pdone"), movRr(0n, 7n), subRi(0n, 1n), movRx64(9n, 6n, 0n), label("rt_atp_lf"), cmpRr(1n, 8n), jcc("ge", "rt_atp_ldone"), movRm(0n, 9n, 7n), movXr64(4n, 1n, 0n), movRm(9n, 9n, 15n), addRi(1n, 1n), jmp("rt_atp_lf"), label("rt_atp_ldone"), movRm(7n, 4n, 0n), movRm(6n, 4n, 8n), movRm(2n, 4n, 16n), movRm(1n, 4n, 24n), movRm(8n, 4n, 32n), movRm(9n, 4n, 40n), addRi(4n, 48n), movRi(0n, 1n), ret(), label("rt_atp_fail"), movRi(0n, 0n), ret());
}

/** Emit rt_to_big / rt_fix_to_big: validate numeric tag and promote a 61-bit fixnum into a 1- or 2-limb BigInt. */
export function xaRtEmitFixToBigOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_to_big"), testRi(7n, 7n), jcc("e", "rt_fix_to_big"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 6n), jcc("ne", "rt_to_big_err"), movRr(0n, 7n), ret(), label("rt_to_big_err"), leaRip(7n, "rt_msg_not_num"), jmp("rt_fatal"), label("rt_fix_to_big"), xaRtProWith(3n, 32n), sarRi(7n, 3n), movRi(6n, 1n), cmpRi(7n, 0n), jcc("ge", "rt_f2b_pos"), movRi(6n, -1n), negR(7n), label("rt_f2b_pos"), movMr(5n, -40n, 7n), movRr(8n, 7n), shrRi(8n, 32n), movRi(7n, 1n), cmpRi(8n, 0n), jcc("e", "rt_f2b_alloc"), movRi(7n, 2n), label("rt_f2b_alloc"), movMr(5n, -48n, 7n), call("rt_alloc_big"), leaRm(8n, 0n, 18n), movRm(1n, 5n, -40n), movRi(2n, 0n), movXr32(8n, 2n, 1n), movRm(9n, 5n, -48n), cmpRi(9n, 2n), jcc("ne", "rt_f2b_done"), shrRi(1n, 32n), movRi(2n, 1n), movXr32(8n, 2n, 1n), label("rt_f2b_done"), xaRtEpiOnto);
}

/** Emit rt_big_cmp_abs: compare magnitudes of two normalized BigInts by limb count then high-to-low limb order. */
export function xaRtEmitNumCmpOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_big_cmp_abs"), push(8n), push(9n), push(10n), push(11n), movRm(1n, 7n, 10n), movRm(2n, 6n, 10n), cmpRr(1n, 2n), jcc("b", "rt_bca_lt"), jcc("a", "rt_bca_gt"), leaRm(8n, 7n, 18n), leaRm(9n, 6n, 18n), label("rt_bca_loop"), cmpRi(1n, 0n), jcc("le", "rt_bca_eq"), subRi(1n, 1n), movRx32(10n, 8n, 1n), movRx32(11n, 9n, 1n), cmpRr(10n, 11n), jcc("b", "rt_bca_lt"), jcc("a", "rt_bca_gt"), jmp("rt_bca_loop"), label("rt_bca_lt"), movRi(0n, -1n), pop(11n), pop(10n), pop(9n), pop(8n), ret(), label("rt_bca_gt"), movRi(0n, 1n), pop(11n), pop(10n), pop(9n), pop(8n), ret(), label("rt_bca_eq"), movRi(0n, 0n), pop(11n), pop(10n), pop(9n), pop(8n), ret(), xaRtEmitNumCmpMainOnto);
}

/** Emit rt_cmp: fast-path 61-bit fixnum three-way compare with fallback to boxed f64 and signed BigInt comparisons. */
export function xaRtEmitNumCmpMainOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_cmp"), movRr(0n, 7n), orRr(0n, 6n), testRi(0n, 7n), jcc("ne", "rt_cmp_slow"), cmpRr(7n, 6n), jcc("l", "rt_cmp_lt"), jcc("g", "rt_cmp_gt"), movRi(0n, 0n), ret(), label("rt_cmp_lt"), movRi(0n, -1n), ret(), label("rt_cmp_gt"), movRi(0n, 1n), ret(), xaRtF64DynGuard("rt_cmp_slow", "rt_fw_cmp", "rt_cmp_slow_i"), testRi(7n, 7n), jcc("e", "rt_cmp_afix"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 6n), jcc("ne", "rt_cmp_err"), testRi(6n, 7n), jcc("e", "rt_cmp_abig_bfix"), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 6n), jcc("ne", "rt_cmp_err"), movRm(1n, 7n, 2n), movRm(2n, 6n, 2n), cmpRr(1n, 2n), jcc("ne", "rt_cmp_diffsign"), push(1n), call("rt_big_cmp_abs"), pop(1n), cmpRi(1n, 0n), jcc("ge", "rt_cmp_ret"), negR(0n), label("rt_cmp_ret"), ret(), label("rt_cmp_diffsign"), movRr(0n, 1n), ret(), label("rt_cmp_abig_bfix"), movRm(0n, 7n, 2n), ret(), label("rt_cmp_afix"), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 6n), jcc("ne", "rt_cmp_err"), movRm(0n, 6n, 2n), negR(0n), ret(), label("rt_cmp_err"), leaRip(7n, "rt_msg_not_num"), jmp("rt_fatal"), xaRtEmitCmpWrappersOnto);
}

/** Generate a boolean relational primitive wrapper (<, >, <=, >=, =) returning nil on NaN (code 2) or mismatch. */
export function xaRtEmitCmpOne(lbl: unknown, cc: unknown, cmpfn: unknown, acc: unknown): unknown {
  return xaAsm(acc, label(lbl), call(cmpfn), cmpRi(0n, 2n), jcc("e", (lbl + "_nan")), cmpRi(0n, 0n), movRi(0n, 7n), jcc(cc, (lbl + "_t")), ret(), label((lbl + "_nan")), movRi(0n, 7n), ret(), label((lbl + "_t")), movRrip(0n, "rt_val_t"), ret());
}

/** Emit the five generic relational builtins (rt_b_lt, rt_b_gt, rt_b_le, rt_b_ge, rt_b_num_eq). */
export function xaRtEmitCmpWrappersOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtEmitCmpOne("rt_b_lt", "l", "rt_cmp", __th_1);
  const __th_3 = xaRtEmitCmpOne("rt_b_gt", "g", "rt_cmp", __th_2);
  const __th_4 = xaRtEmitCmpOne("rt_b_le", "le", "rt_cmp_i", __th_3);
  const __th_5 = xaRtEmitCmpOne("rt_b_ge", "ge", "rt_cmp_i", __th_4);
  return xaRtEmitCmpOne("rt_b_num_eq", "e", "rt_cmp", __th_5);
}

/** Emit rt_big_add_abs: add two BigInt magnitudes limb-by-limb with carry and normalize the result. */
export function xaRtEmitBigAddsubAbsOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_big_add_abs"), xaRtProWith(6n, 16n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -64n, 2n), movRm(1n, 7n, 10n), movRm(2n, 6n, 10n), cmpRr(1n, 2n), jcc("ae", "rt_baa_m"), movRr(1n, 2n), label("rt_baa_m"), addRi(1n, 1n), movMr(5n, -72n, 1n), movRr(7n, 1n), movRm(6n, 5n, -64n), call("rt_alloc_big"), movMr(5n, -56n, 0n), movRm(7n, 5n, -40n), movRm(6n, 5n, -48n), movRm(8n, 7n, 10n), movRm(9n, 6n, 10n), leaRm(7n, 7n, 18n), leaRm(6n, 6n, 18n), leaRm(10n, 0n, 18n), movRm(11n, 5n, -72n), movRi(1n, 0n), movRi(2n, 0n), label("rt_baa_loop"), cmpRr(1n, 11n), jcc("ae", "rt_baa_done"), cmpRr(1n, 8n), jcc("ae", "rt_baa_noa"), movRx32(0n, 7n, 1n), addRr(2n, 0n), label("rt_baa_noa"), cmpRr(1n, 9n), jcc("ae", "rt_baa_nob"), movRx32(0n, 6n, 1n), addRr(2n, 0n), label("rt_baa_nob"), movXr32(10n, 1n, 2n), shrRi(2n, 32n), addRi(1n, 1n), jmp("rt_baa_loop"), label("rt_baa_done"), movRm(7n, 5n, -56n), call("rt_big_norm"), xaRtEpiOnto, xaRtEmitBigSubAbsOnto);
}

/** Emit rt_big_sub_abs: subtract smaller BigInt magnitude from larger (|a| >= |b|) with borrow and normalize. */
export function xaRtEmitBigSubAbsOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_big_sub_abs"), xaRtProWith(6n, 16n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -64n, 2n), movRm(7n, 7n, 10n), movRr(6n, 2n), call("rt_alloc_big"), movMr(5n, -56n, 0n), movRm(7n, 5n, -40n), movRm(6n, 5n, -48n), movRm(8n, 7n, 10n), movRm(9n, 6n, 10n), leaRm(7n, 7n, 18n), leaRm(6n, 6n, 18n), leaRm(10n, 0n, 18n), movRi(1n, 0n), movRi(2n, 0n), label("rt_bsa_loop"), cmpRr(1n, 8n), jcc("ae", "rt_bsa_done"), movRx32(0n, 7n, 1n), subRr(0n, 2n), cmpRr(1n, 9n), jcc("ae", "rt_bsa_nob"), movRx32(11n, 6n, 1n), subRr(0n, 11n), label("rt_bsa_nob"), movRi(2n, 0n), cmpRi(0n, 0n), jcc("ge", "rt_bsa_st"), movRi(2n, 1n), label("rt_bsa_st"), movXr32(10n, 1n, 0n), addRi(1n, 1n), jmp("rt_bsa_loop"), label("rt_bsa_done"), movRm(7n, 5n, -56n), call("rt_big_norm"), xaRtEpiOnto);
}

/** Emit rt_neg: fast-path fixnum negation with overflow fallback to BigInt sign-flip copy and normalization. */
export function xaRtEmitNegAddSubOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_neg"), testRi(7n, 7n), jcc("ne", "rt_neg_big"), movRr(0n, 7n), negR(0n), jcc("o", "rt_neg_big"), ret(), label("rt_neg_big"), xaRtProWith(5n, 0n), movMr(5n, -40n, 7n), call("rt_to_big"), movMr(5n, -40n, 0n), movRm(7n, 0n, 10n), movRm(6n, 0n, 2n), negR(6n), call("rt_alloc_big"), movRm(7n, 5n, -40n), movRm(1n, 7n, 10n), leaRm(8n, 7n, 18n), leaRm(9n, 0n, 18n), movRi(2n, 0n), label("rt_neg_cp"), cmpRr(2n, 1n), jcc("ae", "rt_neg_norm"), movRx32(10n, 8n, 2n), movXr32(9n, 2n, 10n), addRi(2n, 1n), jmp("rt_neg_cp"), label("rt_neg_norm"), movRr(7n, 0n), call("rt_big_norm"), xaRtEpiOnto, xaRtEmitAdd2Sub2Onto);
}

/** Emit rt_add2 and rt_sub2: fixnum overflow-checked fast paths with dynamic f64 and signed BigInt slow paths. */
export function xaRtEmitAdd2Sub2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_add2"), movRr(0n, 7n), orRr(0n, 6n), testRi(0n, 7n), jcc("ne", "rt_add2_slow"), movRr(0n, 7n), addRr(0n, 6n), jcc("o", "rt_add2_slow"), ret(), xaRtF64DynGuard("rt_add2_slow", "rt_fw_add", "rt_add2_slow_i"), xaRtProWith(5n, 0n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), call("rt_to_big"), movMr(5n, -40n, 0n), movRm(7n, 5n, -48n), call("rt_to_big"), movMr(5n, -48n, 0n), movRm(7n, 5n, -40n), movRr(6n, 0n), movRm(1n, 7n, 2n), movRm(2n, 6n, 2n), cmpRr(1n, 2n), jcc("ne", "rt_add2_diff"), movRr(2n, 1n), call("rt_big_add_abs"), xaRtEpiOnto, label("rt_add2_diff"), call("rt_big_cmp_abs"), cmpRi(0n, 0n), jcc("l", "rt_add2_blarger"), movRm(7n, 5n, -40n), movRm(6n, 5n, -48n), movRm(2n, 7n, 2n), call("rt_big_sub_abs"), xaRtEpiOnto, label("rt_add2_blarger"), movRm(7n, 5n, -48n), movRm(6n, 5n, -40n), movRm(2n, 7n, 2n), call("rt_big_sub_abs"), xaRtEpiOnto, label("rt_sub2"), movRr(0n, 7n), orRr(0n, 6n), testRi(0n, 7n), jcc("ne", "rt_sub2_slow"), movRr(0n, 7n), subRr(0n, 6n), jcc("o", "rt_sub2_slow"), ret(), xaRtF64DynGuard("rt_sub2_slow", "rt_fw_sub", "rt_sub2_slow_i"), xaRtProWith(5n, 0n), movMr(5n, -40n, 7n), movRr(7n, 6n), call("rt_neg"), movRm(7n, 5n, -40n), movRr(6n, 0n), call("rt_add2_slow"), xaRtEpiOnto);
}

/** Counts native inner-loop limb products against an active sandbox budget. */
export function xaRtEmitMulFuelOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(8n, 320n), cmpRi(8n, 2n), jcc("ne", "rt_mul_fuel_ok"), movRr(8n, 1n), addRr(8n, 2n), cmpRi(8n, 4096n), jcc("a", "rt_sandbox_mem_err"), movRr(8n, 1n), imulRr(8n, 2n), jcc("o", "rt_sandbox_fuel_err"), movRgs(9n, 328n), cmpRr(9n, 8n), jcc("b", "rt_sandbox_fuel_err"), subRr(9n, 8n), movGsr(328n, 9n), label("rt_mul_fuel_ok"));
}

/** Emit rt_mul2: overflow-checked fixnum multiply with dynamic f64 guard, sandbox fuel check, and BigInt setup. */
export function xaRtEmitMul2Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_mul2"), movRr(0n, 7n), orRr(0n, 6n), testRi(0n, 7n), jcc("ne", "rt_mul2_slow"), movRr(0n, 7n), sarRi(0n, 3n), imulRr(0n, 6n), jcc("o", "rt_mul2_slow"), ret(), xaRtF64DynGuard("rt_mul2_slow", "rt_fw_mul", "rt_mul2_slow_i"), xaRtProWith(6n, 32n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), call("rt_to_big"), movMr(5n, -40n, 0n), movRm(7n, 5n, -48n), call("rt_to_big"), movMr(5n, -48n, 0n), movRm(7n, 5n, -40n), movRm(1n, 7n, 10n), movRm(2n, 0n, 10n), movMr(5n, -72n, 1n), movMr(5n, -80n, 2n), xaRtEmitMulFuelOnto, movRm(6n, 7n, 2n), movRm(8n, 0n, 2n), imulRr(6n, 8n), movRr(7n, 1n), addRr(7n, 2n), call("rt_alloc_big"), movMr(5n, -56n, 0n), xaRtEmitMul2LoopOnto);
}

/** Emit the schoolbook O(n*m) 32x32->64 limb multiply-accumulate loop and final rt_big_norm for rt_mul2. */
export function xaRtEmitMul2LoopOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(7n, 5n, -40n), movRm(6n, 5n, -48n), movRm(8n, 5n, -56n), leaRm(7n, 7n, 18n), leaRm(6n, 6n, 18n), leaRm(8n, 8n, 18n), movRi(1n, 0n), movMr(5n, -64n, 1n), label("rt_mul_outer"), call("rt_sandbox_tick"), movRm(1n, 5n, -64n), movRm(2n, 5n, -72n), cmpRr(1n, 2n), jcc("ae", "rt_mul_done"), movRx32(0n, 7n, 1n), movMr(5n, -88n, 0n), movRi(9n, 0n), movRi(10n, 0n), label("rt_mul_inner"), movRm(2n, 5n, -80n), cmpRr(9n, 2n), jcc("ae", "rt_mul_in_end"), movRx32(0n, 6n, 9n), movRm(11n, 5n, -88n), imulRr(0n, 11n), movRr(11n, 1n), addRr(11n, 9n), movRx32(2n, 8n, 11n), addRr(0n, 2n), addRr(0n, 10n), movXr32(8n, 11n, 0n), shrRi(0n, 32n), movRr(10n, 0n), addRi(9n, 1n), jmp("rt_mul_inner"), label("rt_mul_in_end"), movRr(11n, 1n), addRr(11n, 9n), movXr32(8n, 11n, 10n), addRi(1n, 1n), movMr(5n, -64n, 1n), jmp("rt_mul_outer"), label("rt_mul_done"), movRm(7n, 5n, -56n), call("rt_big_norm"), xaRtEpiOnto);
}

/** Emit rt_div2 and rt_mod2: non-negative unsigned fixnum fast paths with Euclidean signed/BigInt fallbacks. */
export function xaRtEmitDivmodFastOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_div2"), movRr(0n, 7n), orRr(0n, 6n), testRi(0n, 7n), jcc("ne", "rt_div2_big"), cmpRi(6n, 0n), jcc("le", "rt_div2_signed"), cmpRi(7n, 0n), jcc("l", "rt_div2_signed"), movRr(0n, 7n), xorRr(2n, 2n), divR(6n), shlRi(0n, 3n), ret(), label("rt_div2_signed"), movRi(8n, 0n), jmp("rt_divmod_signed"), label("rt_div2_big"), movRi(8n, 0n), jmp("rt_divmod_big"), label("rt_mod2"), movRr(0n, 7n), orRr(0n, 6n), testRi(0n, 7n), jcc("ne", "rt_mod2_big"), cmpRi(6n, 0n), jcc("le", "rt_mod2_signed"), cmpRi(7n, 0n), jcc("l", "rt_mod2_signed"), leaRm(1n, 6n, -1n), testRr(6n, 1n), jcc("ne", "rt_mod2_udiv"), movRr(0n, 7n), andRr(0n, 1n), ret(), label("rt_mod2_udiv"), movRr(0n, 7n), xorRr(2n, 2n), divR(6n), movRr(0n, 2n), ret(), label("rt_mod2_big"), movRi(8n, 1n), jmp("rt_divmod_big"), label("rt_mod2_signed"), movRi(8n, 1n), label("rt_divmod_signed"), cmpRi(6n, 0n), jcc("e", "rt_div_zero"), movRi(9n, -9223372036854775808n), cmpRr(7n, 9n), jcc("ne", "rt_dm_ok"), cmpRi(6n, -8n), jcc("e", "rt_divmod_big"), label("rt_dm_ok"), movRr(0n, 7n), sarRi(0n, 3n), movRr(1n, 6n), sarRi(1n, 3n), cqo(), idivR(1n), cmpRi(2n, 0n), jcc("e", "rt_dm_pick"), movRr(9n, 2n), xorRr(9n, 1n), cmpRi(9n, 0n), jcc("ge", "rt_dm_pick"), subRi(0n, 1n), addRr(2n, 1n), label("rt_dm_pick"), cmpRi(8n, 0n), jcc("e", "rt_dm_tag"), movRr(0n, 2n), label("rt_dm_tag"), shlRi(0n, 3n), ret(), label("rt_div_zero"), leaRip(7n, "rt_msg_div_zero"), jmp("rt_fatal"), xaRtEmitDivmodBigPart1Onto);
}

/** Emit BigInt div/mod preamble and single-limb Knuth/x86 div-r fast path before general multi-limb division. */
export function xaRtEmitDivmodBigPart1Onto(acc: unknown): unknown {
  return xaAsm(acc, xaRtF64DivGuard, xaRtProWith(7n, 32n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -72n, 8n), cmpRi(6n, 0n), jcc("e", "rt_div_zero"), call("rt_to_big"), movMr(5n, -40n, 0n), movRm(7n, 5n, -48n), call("rt_to_big"), movMr(5n, -48n, 0n), movRm(7n, 5n, -40n), movRm(1n, 7n, 2n), movRm(2n, 0n, 2n), movMr(5n, -88n, 1n), movMr(5n, -96n, 2n), movRm(7n, 7n, 10n), movRi(6n, 1n), call("rt_alloc_big"), movMr(5n, -56n, 0n), movRm(7n, 5n, -48n), movRm(7n, 7n, 10n), addRi(7n, 1n), movRi(6n, 1n), call("rt_alloc_big"), movMr(5n, -64n, 0n), movRm(6n, 5n, -48n), movRm(1n, 6n, 10n), cmpRi(1n, 1n), jcc("ne", "rt_dm_bitwise"), movRm(7n, 5n, -40n), movRm(8n, 5n, -56n), movRm(1n, 7n, 10n), leaRm(9n, 6n, 18n), movRi(2n, 0n), movRx32(11n, 9n, 2n), leaRm(7n, 7n, 18n), leaRm(8n, 8n, 18n), movRi(2n, 0n), label("rt_dm_1loop"), call("rt_sandbox_tick"), cmpRi(1n, 0n), jcc("le", "rt_dm_1done"), subRi(1n, 1n), movRx32(0n, 7n, 1n), shlRi(2n, 32n), orRr(0n, 2n), movRi(2n, 0n), divR(11n), movXr32(8n, 1n, 0n), jmp("rt_dm_1loop"), label("rt_dm_1done"), movRm(9n, 5n, -64n), leaRm(9n, 9n, 18n), movRi(1n, 0n), movXr32(9n, 1n, 2n), jmp("rt_dm_adjust"), xaRtEmitDivmodBigBitwiseOnto);
}

/** Charge sandbox fuel proportional to divisor limb count per bit step in multi-limb BigInt division. */
export function xaRtEmitDmbFuelOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_dmb_loop"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_dmb_tkok"), movRm(8n, 5n, -64n), movRm(9n, 8n, 10n), shrRi(9n, 4n), addRi(9n, 1n), movRgs(0n, 328n), subRr(0n, 9n), movGsr(328n, 0n), jcc("le", "rt_sandbox_fuel_err"), label("rt_dmb_tkok"));
}

/** Emit the bit-by-bit restoring shift-left loop of multi-limb BigInt division (rt_dm_bitwise). */
export function xaRtEmitDivmodBigBitwiseOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_dm_bitwise"), movRm(7n, 5n, -40n), movRm(1n, 7n, 10n), shlRi(1n, 5n), movMr(5n, -80n, 1n), xaRtEmitDmbFuelOnto, movRm(1n, 5n, -80n), cmpRi(1n, 0n), jcc("le", "rt_dm_adjust"), subRi(1n, 1n), movMr(5n, -80n, 1n), movRr(2n, 1n), shrRi(2n, 5n), movRm(7n, 5n, -40n), leaRm(7n, 7n, 18n), movRx32(10n, 7n, 2n), andRi(1n, 31n), shrRcl(10n), andRi(10n, 1n), movRm(8n, 5n, -64n), movRm(9n, 8n, 10n), leaRm(8n, 8n, 18n), movRi(2n, 0n), label("rt_dmb_shl"), cmpRr(2n, 9n), jcc("ae", "rt_dmb_cmp"), movRx32(0n, 8n, 2n), shlRi(0n, 1n), orRr(0n, 10n), movXr32(8n, 2n, 0n), shrRi(0n, 32n), movRr(10n, 0n), addRi(2n, 1n), jmp("rt_dmb_shl"), xaRtEmitDivmodBigCmpsubOnto);
}

/** Emit the remainder-vs-divisor compare, subtract, and quotient bit-set steps of multi-limb BigInt division. */
export function xaRtEmitDivmodBigCmpsubOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_dmb_cmp"), movRm(6n, 5n, -48n), movRm(8n, 5n, -64n), movRm(9n, 6n, 10n), leaRm(6n, 6n, 18n), leaRm(8n, 8n, 18n), movRx32(0n, 8n, 9n), cmpRi(0n, 0n), jcc("ne", "rt_dmb_sub"), movRr(2n, 9n), label("rt_dmb_cloop"), cmpRi(2n, 0n), jcc("le", "rt_dmb_sub"), subRi(2n, 1n), movRx32(0n, 8n, 2n), movRx32(11n, 6n, 2n), cmpRr(0n, 11n), jcc("b", "rt_dmb_loop"), jcc("a", "rt_dmb_sub"), jmp("rt_dmb_cloop"), label("rt_dmb_sub"), movRi(2n, 0n), movRi(10n, 0n), label("rt_dmb_sloop"), cmpRr(2n, 9n), jcc("ae", "rt_dmb_stop"), movRx32(0n, 8n, 2n), movRx32(11n, 6n, 2n), subRr(0n, 11n), subRr(0n, 10n), movRi(10n, 0n), cmpRi(0n, 0n), jcc("ge", "rt_dmb_sst"), movRi(10n, 1n), label("rt_dmb_sst"), movXr32(8n, 2n, 0n), addRi(2n, 1n), jmp("rt_dmb_sloop"), label("rt_dmb_stop"), movRx32(0n, 8n, 9n), subRr(0n, 10n), movXr32(8n, 9n, 0n), movRm(1n, 5n, -80n), movRr(2n, 1n), shrRi(2n, 5n), andRi(1n, 31n), movRi(10n, 1n), shlRcl(10n), movRm(7n, 5n, -56n), leaRm(7n, 7n, 18n), movRx32(0n, 7n, 2n), orRr(0n, 10n), movXr32(7n, 2n, 0n), jmp("rt_dmb_loop"), xaRtEmitDivmodBigAdjustOnto);
}

/** Emit rt_dm_adjust: normalize quotient/remainder and apply Euclidean floor-division sign adjustments. */
export function xaRtEmitDivmodBigAdjustOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_dm_adjust"), movRm(7n, 5n, -64n), call("rt_big_norm"), movMr(5n, -64n, 0n), movRm(7n, 5n, -56n), call("rt_big_norm"), movMr(5n, -56n, 0n), movRm(1n, 5n, -88n), movRm(2n, 5n, -96n), cmpRr(1n, 2n), jcc("ne", "rt_dm_opp"), movRm(8n, 5n, -72n), cmpRi(8n, 0n), jcc("ne", "rt_dm_same_rem"), movRm(0n, 5n, -56n), xaRtEpiOnto, label("rt_dm_same_rem"), movRm(7n, 5n, -64n), cmpRi(7n, 0n), jcc("e", "rt_dm_ret_r7"), cmpRi(2n, 0n), jcc("ge", "rt_dm_ret_r7"), call("rt_neg"), xaRtEpiOnto, label("rt_dm_ret_r7"), movRr(0n, 7n), xaRtEpiOnto, label("rt_dm_opp"), movRm(8n, 5n, -72n), cmpRi(8n, 0n), jcc("ne", "rt_dm_opp_rem"), movRm(7n, 5n, -56n), movRm(6n, 5n, -64n), cmpRi(6n, 0n), jcc("e", "rt_dm_opp_qneg"), movRi(6n, 8n), call("rt_add2"), movRr(7n, 0n), label("rt_dm_opp_qneg"), call("rt_neg"), xaRtEpiOnto, label("rt_dm_opp_rem"), movRm(6n, 5n, -64n), cmpRi(6n, 0n), jcc("ne", "rt_dm_opp_rnz"), movRi(0n, 0n), xaRtEpiOnto, label("rt_dm_opp_rnz"), movRr(7n, 6n), call("rt_to_big"), movRm(7n, 5n, -48n), movRr(6n, 0n), movRm(2n, 5n, -96n), call("rt_big_sub_abs"), xaRtEpiOnto);
}

/**
 * Emit variadic arithmetic builtins rt_b_add (+), rt_b_mul (*), and unary/n-ary rt_b_sub (-).
 * + and * fold as f64 when argv[0] and argv[1] are both boxed f64, requiring every later element to be f64 too (alien-eval's
 * "expected an f64 value, got <type>"); otherwise they fold exactly from 0 / 1, so a lone or mixed f64 still fails (R2-11).
 */
export function xaRtEmitVariadicArithOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_add"), xaRtProWith(4n, 32n), movMr(5n, -48n, 7n), movMr(5n, -56n, 6n), movRi(0n, 0n), movMr(5n, -40n, 0n), movRi(1n, 0n), movMr(5n, -64n, 1n), cmpRi(7n, 2n), jcc("l", "rt_badd_loop"), movRr(8n, 6n), movRm(7n, 8n, 0n), movRm(6n, 8n, 8n), call("rt_f64_both"), jcc("ne", "rt_badd_loop"), call("rt_add2"), movMr(5n, -40n, 0n), movRi(1n, 2n), movMr(5n, -64n, 1n), label("rt_badd_floop"), movRm(1n, 5n, -64n), movRm(2n, 5n, -48n), cmpRr(1n, 2n), jcc("ge", "rt_badd_done"), movRm(8n, 5n, -56n), movRx64(6n, 8n, 1n), movRm(7n, 5n, -40n), call("rt_f64_both"), jcc("ne", "rt_err_f64_r6"), call("rt_add2"), movMr(5n, -40n, 0n), movRm(1n, 5n, -64n), addRi(1n, 1n), movMr(5n, -64n, 1n), jmp("rt_badd_floop"), label("rt_badd_loop"), movRm(1n, 5n, -64n), movRm(2n, 5n, -48n), cmpRr(1n, 2n), jcc("ge", "rt_badd_done"), movRm(8n, 5n, -56n), movRx64(6n, 8n, 1n), movRm(7n, 5n, -40n), call("rt_add2"), movMr(5n, -40n, 0n), movRm(1n, 5n, -64n), addRi(1n, 1n), movMr(5n, -64n, 1n), jmp("rt_badd_loop"), label("rt_badd_done"), movRm(0n, 5n, -40n), xaRtEpiOnto, label("rt_b_mul"), xaRtProWith(4n, 32n), movMr(5n, -48n, 7n), movMr(5n, -56n, 6n), movRi(0n, 8n), movMr(5n, -40n, 0n), movRi(1n, 0n), movMr(5n, -64n, 1n), cmpRi(7n, 2n), jcc("l", "rt_bmul_loop"), movRr(8n, 6n), movRm(7n, 8n, 0n), movRm(6n, 8n, 8n), call("rt_f64_both"), jcc("ne", "rt_bmul_loop"), call("rt_mul2"), movMr(5n, -40n, 0n), movRi(1n, 2n), movMr(5n, -64n, 1n), label("rt_bmul_floop"), movRm(1n, 5n, -64n), movRm(2n, 5n, -48n), cmpRr(1n, 2n), jcc("ge", "rt_bmul_done"), movRm(8n, 5n, -56n), movRx64(6n, 8n, 1n), movRm(7n, 5n, -40n), call("rt_f64_both"), jcc("ne", "rt_err_f64_r6"), call("rt_mul2"), movMr(5n, -40n, 0n), movRm(1n, 5n, -64n), addRi(1n, 1n), movMr(5n, -64n, 1n), jmp("rt_bmul_floop"), label("rt_bmul_loop"), movRm(1n, 5n, -64n), movRm(2n, 5n, -48n), cmpRr(1n, 2n), jcc("ge", "rt_bmul_done"), movRm(8n, 5n, -56n), movRx64(6n, 8n, 1n), movRm(7n, 5n, -40n), call("rt_mul2"), movMr(5n, -40n, 0n), movRm(1n, 5n, -64n), addRi(1n, 1n), movMr(5n, -64n, 1n), jmp("rt_bmul_loop"), label("rt_bmul_done"), movRm(0n, 5n, -40n), xaRtEpiOnto, label("rt_b_sub"), cmpRi(7n, 1n), jcc("l", "rt_err_arity"), xaRtProWith(4n, 32n), cmpRi(7n, 1n), jcc("g", "rt_bsub_multi"), movRm(7n, 6n, 0n), call("rt_neg"), xaRtEpiOnto, label("rt_bsub_multi"), movMr(5n, -48n, 7n), movMr(5n, -56n, 6n), movRm(0n, 6n, 0n), movMr(5n, -40n, 0n), movRi(1n, 1n), movMr(5n, -64n, 1n), label("rt_bsub_loop"), movRm(1n, 5n, -64n), movRm(2n, 5n, -48n), cmpRr(1n, 2n), jcc("ge", "rt_bsub_done"), movRm(8n, 5n, -56n), movRx64(6n, 8n, 1n), movRm(7n, 5n, -40n), call("rt_sub2"), movMr(5n, -40n, 0n), movRm(1n, 5n, -64n), addRi(1n, 1n), movMr(5n, -64n, 1n), jmp("rt_bsub_loop"), label("rt_bsub_done"), movRm(0n, 5n, -40n), xaRtEpiOnto);
}

/** Emit rt_b_number_to_string: stack-buffer decimal formatting for fixnums with BigInt fallback. */
export function xaRtEmitNumToStrOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_number_to_string"), testRi(7n, 7n), jcc("ne", "rt_n2s_big"), xaRtProWith(3n, 48n), sarRi(7n, 3n), movRi(9n, 0n), cmpRi(7n, 0n), jcc("ge", "rt_n2s_fpos"), movRi(9n, 1n), negR(7n), label("rt_n2s_fpos"), leaRm(8n, 5n, -40n), movRr(0n, 7n), movRi(1n, 10n), label("rt_n2s_floop"), movRi(2n, 0n), divR(1n), addRi(2n, 48n), subRi(8n, 1n), movMr8(8n, 0n, 2n), cmpRi(0n, 0n), jcc("ne", "rt_n2s_floop"), cmpRi(9n, 0n), jcc("e", "rt_n2s_fmake"), subRi(8n, 1n), movRi(2n, 45n), movMr8(8n, 0n, 2n), label("rt_n2s_fmake"), movRr(7n, 8n), leaRm(6n, 5n, -40n), subRr(6n, 8n), call("rt_str_from_buf"), xaRtEpiOnto, xaRtEmitNumToStrBigOnto);
}

/** Enforce sandbox 4096-limb cap and remaining heap/memory quota before mmap'ing BigInt-to-string scratch. */
export function xaRtEmitN2sbSbChkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_n2sb_sbok"), cmpRi(2n, 4096n), jcc("a", "rt_sandbox_mem_err"), movRr(10n, 12n), movRgs(11n, 408n), subRr(10n, 11n), movRgs(11n, 336n), cmpRr(10n, 11n), jcc("a", "rt_sandbox_mem_err"), subRr(11n, 10n), cmpRr(6n, 11n), jcc("a", "rt_sandbox_mem_err"), label("rt_n2sb_sbok"));
}

/**
 * BigInt-to-string scratch (rsi = units*16 + 4096 bytes) on the stack below the frame instead of an mmap when it is
 * <= 8192 bytes (<= 256 32-bit units), outside the sandbox (quota-charged mmap) and with rsp - size - 4096 above the
 * stack floor TLS[504]; sets base/end/write pointers like the mmap path, marks [rbp-64] = 0 (no munmap) and jumps to
 * the limb copy. Falls through to the mmap path otherwise. The buffer is raw (never GC-scanned).
 */
export function xaRtEmitN2sbStkOnto(acc: unknown): unknown {
  return xaAsm(acc, cmpRi(6n, 8192n), jcc("a", "rt_n2sb_mmap"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_n2sb_mmap"), movRgs(0n, 504n), cmpRi(0n, 0n), jcc("e", "rt_n2sb_mmap"), movRr(2n, 4n), subRr(2n, 6n), subRi(2n, 4096n), cmpRr(2n, 0n), jcc("be", "rt_n2sb_mmap"), subRr(4n, 6n), movRr(0n, 4n), movMr(5n, -56n, 0n), addRr(6n, 0n), movMr(5n, -80n, 6n), movMr(5n, -88n, 6n), movRi(6n, 0n), movMr(5n, -64n, 6n), jmp("rt_n2sb_cp0"), label("rt_n2sb_mmap"));
}

/** Execute scratch mmap syscall and record base/size in TLS[88]/TLS[312] so sandbox unwinds cannot leak it. */
export function xaRtEmitN2sbMmapRecOnto(acc: unknown): unknown {
  return xaAsm(acc, syscall(), cmpRi(0n, 0n), jcc("le", "rt_io_err"), movGsr(88n, 0n), movRm(10n, 5n, -64n), movGsr(312n, 10n));
}

/** Deduct sandbox fuel per 9-digit base-10^9 division pass during BigInt-to-string conversion. */
export function xaRtEmitN2sbD1FuelOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_n2sb_d1fok"), movRgs(0n, 328n), subRr(0n, 1n), movGsr(328n, 0n), jcc("l", "rt_sandbox_fuel_err"), label("rt_n2sb_d1fok"));
}

/** Clear the TLS scratch-mmap tracking slots (TLS[88]/TLS[312]) immediately prior to munmap cleanup. */
export function xaRtEmitN2sbMmapClrOnto(acc: unknown): unknown {
  return xaAsm(acc, movRi(10n, 0n), movGsr(88n, 10n), movGsr(312n, 10n));
}

/** Emit rt_n2s_big: mmap temporary limb/digit scratch and copy BigInt limbs for destructive base-10^9 division. */
export function xaRtEmitNumToStrBigOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_n2s_big"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 6n), jcc("ne", "rt_cmp_err"), xaRtProWith(4n, 48n), movMr(5n, -40n, 7n), movRm(1n, 7n, 2n), movMr(5n, -48n, 1n), movRm(2n, 7n, 10n), movMr(5n, -72n, 2n), movRr(6n, 2n), shlRi(6n, 4n), addRi(6n, 4096n), movMr(5n, -64n, 6n), xaRtEmitN2sbStkOnto, xaRtEmitN2sbSbChkOnto, movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), xaRtEmitN2sbMmapRecOnto, movMr(5n, -56n, 0n), movRm(6n, 5n, -64n), addRr(6n, 0n), movMr(5n, -80n, 6n), movMr(5n, -88n, 6n), label("rt_n2sb_cp0"), movRm(7n, 5n, -40n), leaRm(7n, 7n, 18n), movRm(1n, 5n, -72n), movRi(2n, 0n), label("rt_n2sb_cp"), cmpRr(2n, 1n), jcc("ae", "rt_n2sb_div"), movRx32(8n, 7n, 2n), movXr32(0n, 2n, 8n), addRi(2n, 1n), jmp("rt_n2sb_cp"), xaRtEmitNumToStrBigLoopOnto);
}

/** Emit repeated division by 10^9, leading-zero stripping, sign prefix, string allocation, and scratch munmap. */
export function xaRtEmitNumToStrBigLoopOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_n2sb_div"), call("rt_sandbox_tick"), movRm(7n, 5n, -56n), movRm(1n, 5n, -72n), label("rt_n2sb_trim"), cmpRi(1n, 0n), jcc("le", "rt_n2sb_finish"), movRr(2n, 1n), subRi(2n, 1n), movRx32(8n, 7n, 2n), cmpRi(8n, 0n), jcc("ne", "rt_n2sb_d1"), subRi(1n, 1n), jmp("rt_n2sb_trim"), label("rt_n2sb_d1"), xaRtEmitN2sbD1FuelOnto, movMr(5n, -72n, 1n), movRi(11n, 1000000000n), movRi(2n, 0n), label("rt_n2sb_dloop"), cmpRi(1n, 0n), jcc("le", "rt_n2sb_emit9"), subRi(1n, 1n), movRx32(0n, 7n, 1n), shlRi(2n, 32n), orRr(0n, 2n), movRi(2n, 0n), divR(11n), movXr32(7n, 1n, 0n), jmp("rt_n2sb_dloop"), label("rt_n2sb_emit9"), movRr(0n, 2n), movRm(8n, 5n, -88n), movRi(1n, 10n), movRi(9n, 9n), label("rt_n2sb_9loop"), movRi(2n, 0n), divR(1n), addRi(2n, 48n), subRi(8n, 1n), movMr8(8n, 0n, 2n), subRi(9n, 1n), cmpRi(9n, 0n), jcc("g", "rt_n2sb_9loop"), movMr(5n, -88n, 8n), jmp("rt_n2sb_div"), label("rt_n2sb_finish"), movRm(8n, 5n, -88n), movRm(9n, 5n, -80n), subRi(9n, 1n), label("rt_n2sb_strip0"), cmpRr(8n, 9n), jcc("ae", "rt_n2sb_sign"), movzxRm8(0n, 8n, 0n), cmpRi(0n, 48n), jcc("ne", "rt_n2sb_sign"), addRi(8n, 1n), jmp("rt_n2sb_strip0"), label("rt_n2sb_sign"), movRm(1n, 5n, -48n), cmpRi(1n, 0n), jcc("ge", "rt_n2sb_mk"), subRi(8n, 1n), movRi(2n, 45n), movMr8(8n, 0n, 2n), label("rt_n2sb_mk"), movRr(7n, 8n), movRm(6n, 5n, -80n), subRr(6n, 8n), call("rt_str_from_buf"), movMr(5n, -40n, 0n), movRm(6n, 5n, -64n), cmpRi(6n, 0n), jcc("e", "rt_n2sb_nounmap"), xaRtEmitN2sbMmapClrOnto, movRi(0n, 11n), movRm(7n, 5n, -56n), syscall(), label("rt_n2sb_nounmap"), movRm(0n, 5n, -40n), xaRtEpiOnto);
}

/** Account for string-to-BigInt scratch mmap against the sandbox memory quota and tighten heap-limit r13. */
export function xaRtEmitS2nSbChkOnto(acc: unknown): unknown {
  return xaAsm(acc, movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_s2n_sb_ok"), movRr(10n, 12n), movRgs(11n, 408n), subRr(10n, 11n), movRgs(11n, 336n), cmpRr(10n, 11n), jcc("a", "rt_sandbox_mem_err"), subRr(11n, 10n), cmpRr(6n, 11n), jcc("a", "rt_sandbox_mem_err"), movRgs(11n, 336n), subRr(11n, 6n), movGsr(336n, 11n), movRgs(10n, 408n), addRr(10n, 11n), cmpRr(10n, 13n), jcc("ae", "rt_s2n_sb_ok"), movRr(13n, 10n), label("rt_s2n_sb_ok"));
}

/** Record string-to-BigInt scratch mmap base/size in TLS[88]/TLS[312] for sandbox fault cleanup. */
export function xaRtEmitS2nMmapRecOnto(acc: unknown): unknown {
  return xaAsm(acc, movGsr(88n, 0n), movRm(10n, 5n, -80n), movGsr(312n, 10n));
}

/** Clear TLS[88]/TLS[312] scratch-mmap tracking before unmapping the string-to-BigInt buffer. */
export function xaRtEmitS2nMmapClrOnto(acc: unknown): unknown {
  return xaAsm(acc, movRi(10n, 0n), movGsr(88n, 10n), movGsr(312n, 10n));
}

/** Emit rt_b_string_to_number and rt_cstr_to_num: skip ASCII whitespace and parse optional +/- sign. */
export function xaRtEmitStrToNumOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_string_to_number"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_cca_notstr"), movRm(6n, 7n, 6n), leaRm(7n, 7n, 14n), label("rt_cstr_to_num"), xaRtProWith(5n, 32n), movMr(5n, -56n, 7n), movMr(5n, -64n, 6n), movRi(1n, 0n), movRi(9n, 0n), label("rt_s2n_ws"), call("rt_sandbox_tick"), cmpRr(1n, 6n), jcc("ge", "rt_s2n_sign"), movzxRx8(0n, 7n, 1n), cmpRi(0n, 32n), jcc("e", "rt_s2n_ws_next"), cmpRi(0n, 10n), jcc("e", "rt_s2n_ws_next"), cmpRi(0n, 9n), jcc("e", "rt_s2n_ws_next"), cmpRi(0n, 13n), jcc("ne", "rt_s2n_sign"), label("rt_s2n_ws_next"), addRi(1n, 1n), jmp("rt_s2n_ws"), label("rt_s2n_sign"), cmpRr(1n, 6n), jcc("ge", "rt_s2n_zero"), movzxRx8(0n, 7n, 1n), cmpRi(0n, 45n), jcc("ne", "rt_s2n_plus"), movRi(9n, 1n), addRi(1n, 1n), jmp("rt_s2n_fast_chk"), label("rt_s2n_plus"), cmpRi(0n, 43n), jcc("ne", "rt_s2n_fast_chk"), addRi(1n, 1n), xaRtEmitStrToNumBodyOnto);
}

/** Emit <=18-digit fixnum fast path and >18-digit BigInt scratch-copy setup (capped at 64 MiB) for string->number. */
export function xaRtEmitStrToNumBodyOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_s2n_fast_chk"), movMr(5n, -72n, 9n), movRr(8n, 6n), subRr(8n, 1n), cmpRi(8n, 18n), jcc("g", "rt_s2n_big"), movRi(0n, 0n), label("rt_s2n_floop"), cmpRr(1n, 6n), jcc("ge", "rt_s2n_fdone"), movzxRx8(2n, 7n, 1n), subRi(2n, 48n), cmpRi(2n, 9n), jcc("a", "rt_s2n_fdone"), movRi(10n, 10n), imulRr(0n, 10n), addRr(0n, 2n), addRi(1n, 1n), jmp("rt_s2n_floop"), label("rt_s2n_fdone"), cmpRi(9n, 0n), jcc("e", "rt_s2n_ftag"), negR(0n), label("rt_s2n_ftag"), shlRi(0n, 3n), xaRtEpiOnto, label("rt_s2n_zero"), movRi(0n, 0n), xaRtEpiOnto, label("rt_s2n_big"), cmpRi(8n, 67108864n), jcc("a", "rt_err_not_num"), xaRtEmitS2nStkOnto, movRr(6n, 8n), addRi(6n, 4096n), xaRtEmitS2nSbChkOnto, movMr(5n, -80n, 6n), movMr(5n, -64n, 8n), addRr(7n, 1n), movMr(5n, -56n, 7n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, 0n), jcc("le", "rt_io_err"), xaRtEmitS2nMmapRecOnto, movRr(7n, 0n), movRm(6n, 5n, -56n), movRm(1n, 5n, -64n), repMovsb(), movMr(5n, -56n, 0n), movRi(0n, 0n), movMr(5n, -40n, 0n), movMr(5n, -48n, 0n), xaRtEmitStrToNumBigloopOnto);
}

/**
 * Copy a short BigInt digit string (<= 2048 bytes, rdi+rcx = its start, r8 = its length) into a 16-byte-aligned
 * scratch below the frame instead of an mmap, then start the chunk loop. Only outside the sandbox (whose scratch mmap
 * is charged to its memory quota) and when rsp - 6144 stays above the thread's stack floor TLS[504] (which already
 * sits a reserve above the true stack end); otherwise falls through to the mmap path. [rbp-80] = 0 marks the stack
 * copy (no munmap); the buffer is never GC-scanned (below the frame's counted slots) and the epilogue frees it.
 */
export function xaRtEmitS2nStkOnto(acc: unknown): unknown {
  return xaAsm(acc, cmpRi(8n, 2048n), jcc("a", "rt_s2n_mmap"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_s2n_mmap"), movRgs(0n, 504n), cmpRi(0n, 0n), jcc("e", "rt_s2n_mmap"), leaRm(2n, 4n, -6144n), cmpRr(2n, 0n), jcc("be", "rt_s2n_mmap"), movRi(0n, 0n), movMr(5n, -80n, 0n), movMr(5n, -64n, 8n), addRr(7n, 1n), movRr(6n, 7n), movRr(2n, 8n), addRi(2n, 15n), andRi(2n, -16n), subRr(4n, 2n), movRr(7n, 4n), movRr(1n, 8n), repMovsb(), movMr(5n, -56n, 4n), movMr(5n, -40n, 0n), movMr(5n, -48n, 0n), jmp("rt_s2n_bloop"), label("rt_s2n_mmap"));
}

/** Emit 9-digit chunk accumulation via rt_mul2/rt_add2, scratch munmap, and sign negation for large integer parsing. */
export function xaRtEmitStrToNumBigloopOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_s2n_bloop"), movRm(1n, 5n, -48n), sarRi(1n, 3n), movRm(2n, 5n, -64n), cmpRr(1n, 2n), jcc("ge", "rt_s2n_bdone"), movRm(7n, 5n, -56n), movRi(8n, 0n), movRi(9n, 1n), movRi(10n, 0n), label("rt_s2n_chunk"), cmpRr(1n, 2n), jcc("ge", "rt_s2n_capply"), cmpRi(10n, 9n), jcc("ge", "rt_s2n_capply"), movzxRx8(0n, 7n, 1n), subRi(0n, 48n), cmpRi(0n, 9n), jcc("a", "rt_s2n_cdone"), movRi(11n, 10n), imulRr(8n, 11n), addRr(8n, 0n), imulRr(9n, 11n), addRi(1n, 1n), addRi(10n, 1n), jmp("rt_s2n_chunk"), label("rt_s2n_cdone"), movRr(1n, 2n), label("rt_s2n_capply"), shlRi(1n, 3n), movMr(5n, -48n, 1n), cmpRi(10n, 0n), jcc("e", "rt_s2n_bdone"), shlRi(8n, 3n), shlRi(9n, 3n), subRi(4n, 8n), push(8n), movRm(7n, 5n, -40n), movRr(6n, 9n), call("rt_mul2"), pop(6n), addRi(4n, 8n), movRr(7n, 0n), call("rt_add2"), movMr(5n, -40n, 0n), jmp("rt_s2n_bloop"), label("rt_s2n_bdone"), movRm(6n, 5n, -80n), cmpRi(6n, 0n), jcc("e", "rt_s2n_nounmap"), xaRtEmitS2nMmapClrOnto, movRi(0n, 11n), movRm(7n, 5n, -56n), syscall(), label("rt_s2n_nounmap"), movRm(0n, 5n, -40n), movRm(9n, 5n, -72n), cmpRi(9n, 0n), jcc("e", "rt_s2n_bret"), movRr(7n, 0n), call("rt_neg"), label("rt_s2n_bret"), xaRtEpiOnto);
}

/** Emit rt_fx_chk2 and unchecked wrapping 61-bit fixnum arithmetic builtins (fx+, fx-, fx*, fx/, fxmod). */
export function xaRtEmitFxOpsOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_fx_chk2"), movRr(0n, 7n), orRr(0n, 6n), testRi(0n, 7n), jcc("ne", "rt_err_not_num"), ret(), label("rt_b_fx_add"), call("rt_fx_chk2"), movRr(0n, 7n), addRr(0n, 6n), ret(), label("rt_b_fx_sub"), call("rt_fx_chk2"), movRr(0n, 7n), subRr(0n, 6n), ret(), label("rt_b_fx_mul"), call("rt_fx_chk2"), movRr(0n, 7n), sarRi(0n, 3n), imulRr(0n, 6n), ret(), label("rt_b_fx_div"), call("rt_fx_chk2"), cmpRi(6n, 0n), jcc("e", "rt_div_zero"), movRr(0n, 7n), sarRi(0n, 3n), movRr(1n, 6n), sarRi(1n, 3n), cqo(), idivR(1n), cmpRi(2n, 0n), jcc("e", "rt_fx_div_done"), xorRr(2n, 1n), cmpRi(2n, 0n), jcc("ge", "rt_fx_div_done"), subRi(0n, 1n), label("rt_fx_div_done"), shlRi(0n, 3n), ret(), label("rt_b_fx_mod"), call("rt_fx_chk2"), cmpRi(6n, 0n), jcc("e", "rt_div_zero"), movRr(0n, 7n), sarRi(0n, 3n), movRr(1n, 6n), sarRi(1n, 3n), cqo(), idivR(1n), cmpRi(2n, 0n), jcc("e", "rt_fx_mod_done"), movRr(9n, 2n), xorRr(9n, 1n), cmpRi(9n, 0n), jcc("ge", "rt_fx_mod_done"), addRr(2n, 1n), label("rt_fx_mod_done"), movRr(0n, 2n), shlRi(0n, 3n), ret(), xaRtEmitFxCmpBitsOnto);
}

/** Emit 61-bit fixnum relational comparisons (fx<..fx=) and bitwise/shift ops (fxand, fxor, fxxor, fxshl, fxshr). */
export function xaRtEmitFxCmpBitsOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_fx_lt"), call("rt_fx_chk2"), cmpRr(7n, 6n), jcc("l", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_fx_gt"), call("rt_fx_chk2"), cmpRr(7n, 6n), jcc("g", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_fx_le"), call("rt_fx_chk2"), cmpRr(7n, 6n), jcc("le", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_fx_ge"), call("rt_fx_chk2"), cmpRr(7n, 6n), jcc("ge", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_fx_eq"), call("rt_fx_chk2"), cmpRr(7n, 6n), jcc("e", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_fxand"), call("rt_fx_chk2"), movRr(0n, 7n), andRr(0n, 6n), ret(), label("rt_b_fxor"), call("rt_fx_chk2"), movRr(0n, 7n), orRr(0n, 6n), ret(), label("rt_b_fxxor"), call("rt_fx_chk2"), movRr(0n, 7n), xorRr(0n, 6n), ret(), label("rt_b_fxshl"), call("rt_fx_chk2"), movRr(1n, 6n), sarRi(1n, 3n), movRr(0n, 7n), shlRcl(0n), ret(), label("rt_b_fxshr"), call("rt_fx_chk2"), movRr(0n, 7n), sarRi(0n, 3n), movRr(1n, 6n), sarRi(1n, 3n), sarRcl(0n), shlRi(0n, 3n), ret());
}

/** Emit numeric error stubs and rt_f64_box: fast bump-allocate a 16-byte tag-5 boxed f64 (header 4312) with GC slow path. */
export function xaRtEmitF64BoxUnboxOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_err_f64_int"), leaRip(7n, "rt_msg_f64_int"), jmp("rt_fatal"), label("rt_err_not_num"), leaRip(7n, "rt_msg_not_num"), jmp("rt_fatal"), label("rt_f64_box"), movRr(0n, 12n), addRi(0n, 16n), cmpRr(0n, 13n), jcc("a", "rt_f64_box_slow"), movRi(1n, 4312n), movMr(12n, 0n, 1n), movqRx(2n, 0n), movMr(12n, 8n, 2n), leaRm(0n, 12n, 5n), addRi(12n, 16n), ret(), label("rt_f64_box_slow"), xaRtProWith(3n, 16n), movqRx(0n, 0n), movMr(5n, -40n, 0n), movRi(7n, 16n), call("rt_alloc"), movRi(1n, 4312n), movMr(0n, 0n, 1n), movRm(2n, 5n, -40n), movMr(0n, 8n, 2n), addRi(0n, 5n), xaRtEpiOnto, xaRtEmitF64UnboxOnto);
}

/** Emit rt_f64_unbox: extract xmm0 from boxed f64, fixnum, or correctly round-to-nearest-even BigInt (overflowing to +-inf). */
export function xaRtEmitF64UnboxOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_f64_unbox"), testRi(7n, 7n), jcc("e", "rt_f64_ub_fix"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_f64_ub_big"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 216n), jcc("ne", "rt_err_not_num"), movRm(0n, 7n, 3n), movqXr(0n, 0n), ret(), label("rt_f64_ub_fix"), movRr(0n, 7n), sarRi(0n, 3n), cvtsi2sdXr(0n, 0n), ret(), label("rt_f64_ub_big"), cmpRi(0n, 6n), jcc("ne", "rt_err_not_num"), push(11n), xorRr(11n, 11n), jmp("rt_num_ub_big"), label("rt_f32_ub_big"), push(11n), movRi(11n, 1n), label("rt_num_ub_big"), push(2n), push(3n), push(9n), push(10n), movRm(1n, 7n, 10n), leaRm(8n, 7n, 18n), xorRr(10n, 10n), label("rt_f64_ub_strip"), cmpRi(1n, 0n), jcc("le", "rt_f64_ub_zero"), subRi(1n, 1n), movRx32(0n, 8n, 1n), testRr(0n, 0n), jcc("e", "rt_f64_ub_strip"), movRr(9n, 1n), movRr(2n, 0n), shlRi(2n, 32n), xorRr(3n, 3n), cmpRi(9n, 1n), jcc("l", "rt_f64_ub_nob"), movRr(1n, 9n), subRi(1n, 1n), movRx32(0n, 8n, 1n), orRr(2n, 0n), cmpRi(9n, 2n), jcc("l", "rt_f64_ub_nob"), movRr(1n, 9n), subRi(1n, 2n), movRx32(3n, 8n, 1n), label("rt_f64_ub_stk"), cmpRi(1n, 0n), jcc("le", "rt_f64_ub_nob"), subRi(1n, 1n), movRx32(0n, 8n, 1n), orRr(10n, 0n), jmp("rt_f64_ub_stk"), label("rt_f64_ub_nob"), xorRr(1n, 1n), label("rt_f64_ub_norm"), testRr(2n, 2n), jcc("l", "rt_f64_ub_normd"), shlRi(2n, 1n), addRi(1n, 1n), jmp("rt_f64_ub_norm"), label("rt_f64_ub_normd"), shlRcl(3n), movRr(0n, 3n), shrRi(0n, 32n), orRr(2n, 0n), movRr(0n, 3n), shlRi(0n, 32n), orRr(10n, 0n), shlRi(9n, 5n), addRi(9n, 31n), subRr(9n, 1n), movRr(0n, 2n), shrRi(0n, 11n), movRr(3n, 2n), andRi(3n, 2047n), testRi(11n, 1n), jcc("ne", "rt_f32_ub_odd"), movRr(1n, 3n), andRi(1n, 1023n), orRr(1n, 10n), shrRi(3n, 10n), testRr(3n, 3n), jcc("e", "rt_f64_ub_nornd"), testRr(1n, 1n), jcc("ne", "rt_f64_ub_up"), testRi(0n, 1n), jcc("e", "rt_f64_ub_nornd"), label("rt_f64_ub_up"), addRi(0n, 1n), movRr(1n, 0n), shrRi(1n, 53n), testRr(1n, 1n), jcc("e", "rt_f64_ub_nornd"), shrRi(0n, 1n), addRi(9n, 1n), jmp("rt_f64_ub_nornd"), label("rt_f32_ub_odd"), orRr(3n, 10n), jcc("e", "rt_f64_ub_nornd"), orRi(0n, 1n), label("rt_f64_ub_nornd"), addRi(9n, 1023n), cmpRi(9n, 2047n), jcc("ge", "rt_f64_ub_inf"), shlRi(0n, 12n), shrRi(0n, 12n), shlRi(9n, 52n), orRr(0n, 9n), jmp("rt_f64_ub_sgn"), label("rt_f64_ub_inf"), movRi(0n, 9218868437227405312n), jmp("rt_f64_ub_sgn"), label("rt_f64_ub_zero"), xorRr(0n, 0n), label("rt_f64_ub_sgn"), movRm(2n, 7n, 2n), cmpRi(2n, 0n), jcc("ge", "rt_f64_ub_bret"), movRi(2n, -9223372036854775808n), xorRr(0n, 2n), label("rt_f64_ub_bret"), movqXr(0n, 0n), testRi(11n, 1n), pop(10n), pop(9n), pop(3n), pop(2n), pop(11n), jcc("ne", "rt_v2f32_narrow"), ret(), xaRtEmitF64Unbox2Pow10Onto);
}

/** Emit rt_f64_unbox2 (unbox two args into xmm0/xmm1) and rt_f64_pow10 (binary exponentiation of 10^r11 in xmm1). */
export function xaRtEmitF64Unbox2Pow10Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_f64_unbox2"), movRr(10n, 7n), movRr(7n, 6n), call("rt_f64_unbox"), movqRx(0n, 0n), movqXr(1n, 0n), movRr(7n, 10n), jmp("rt_f64_unbox"), label("rt_f64_pow10"), movRi(0n, 4607182418800017408n), movqXr(1n, 0n), movRi(0n, 4621819117588971520n), movqXr(2n, 0n), label("rt_f64_p10_loop"), testRi(11n, 1n), jcc("e", "rt_f64_p10_even"), mulsdXx(1n, 2n), label("rt_f64_p10_even"), shrRi(11n, 1n), cmpRi(11n, 0n), jcc("e", "rt_f64_p10_done"), mulsdXx(2n, 2n), jmp("rt_f64_p10_loop"), label("rt_f64_p10_done"), ret());
}

/** Distinguish true -2^63 (0xC3E0000000000000) from cvttsd2si overflow sentinel 0x8000000000000000. */
export function xaRtEmitF64I64minChkOnto(acc: unknown): unknown {
  return xaAsm(acc, jcc("ne", "rt_i64_to_val"), movqRx(1n, 0n), movRi(2n, 50144n), shlRi(2n, 48n), cmpRr(1n, 2n), jcc("ne", "rt_err_f64_int"));
}

/** Emit f64p, f64->int (rejecting NaN/Inf/out-of-i64), and SSE2 arithmetic/comparison builtins (f64+, f64-, f64*, f64/, f64sqrt, f64<, f64>, f64=). */
export function xaRtEmitF64ArithCmpOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_f64p"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_ret_nil"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 216n), jcc("e", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_f64_to_int"), call("rt_f64_unbox"), label("rt_f64_xmm0_to_int"), movqRx(1n, 0n), shrRi(1n, 52n), andRi(1n, 2047n), cmpRi(1n, 2047n), jcc("e", "rt_err_f64_int"), cvttsd2siRx(7n, 0n), movRi(1n, 1n), shlRi(1n, 63n), cmpRr(7n, 1n), xaRtEmitF64I64minChkOnto, jmp("rt_i64_to_val"), label("rt_b_f64_add"), call("rt_f64_unbox2"), addsdXx(0n, 1n), jmp("rt_f64_box"), label("rt_b_f64_sub"), call("rt_f64_unbox2"), subsdXx(0n, 1n), jmp("rt_f64_box"), label("rt_b_f64_mul"), call("rt_f64_unbox2"), mulsdXx(0n, 1n), jmp("rt_f64_box"), label("rt_b_f64_div"), call("rt_f64_unbox2"), divsdXx(0n, 1n), jmp("rt_f64_box"), label("rt_b_f64_sqrt"), call("rt_f64_unbox"), sqrtsdXx(0n, 0n), jmp("rt_f64_box"), label("rt_b_f64_lt"), call("rt_f64_unbox2"), ucomisdXx(1n, 0n), jcc("a", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_f64_gt"), call("rt_f64_unbox2"), ucomisdXx(0n, 1n), jcc("a", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_f64_eq"), call("rt_f64_unbox2"), ucomisdXx(0n, 1n), jcc("b", "rt_ret_nil"), jcc("e", "rt_ret_t"), jmp("rt_ret_nil"), xaRtEmitF64DynOnto);
}

/** Emit rt_b_f64: coerce boxed f64, fixnum, BigInt, or decimal string into a boxed IEEE-754 f64. */
export function xaRtEmitF64CtorOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_b_f64"), testRi(7n, 7n), jcc("e", "rt_f64_from_fix"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_f64_chk_str"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 216n), jcc("ne", "rt_err_not_num"), movRr(0n, 7n), ret(), label("rt_f64_from_fix"), movRr(0n, 7n), sarRi(0n, 3n), cvtsi2sdXr(0n, 0n), jmp("rt_f64_box"), label("rt_f64_chk_str"), cmpRi(0n, 6n), jcc("e", "rt_f64_from_big"), cmpRi(0n, 2n), jcc("ne", "rt_err_not_num"), jmp("rt_f64_parse_str"), label("rt_f64_from_big"), call("rt_f64_unbox"), jmp("rt_f64_box"), xaRtEmitF64ParseStrOnto);
}

/** Emit rt_f64_parse_str: strip leading whitespace and capture optional +/- sign into r9 bit 0. */
export function xaRtEmitF64ParseStrOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_f64_parse_str"), movRm(6n, 7n, 6n), leaRm(7n, 7n, 14n), movRi(1n, 0n), movRi(9n, 0n), label("rt_f64p_ws"), cmpRr(1n, 6n), jcc("ge", "rt_f64p_zero"), movzxRx8(0n, 7n, 1n), cmpRi(0n, 32n), jcc("e", "rt_f64p_ws_nxt"), cmpRi(0n, 10n), jcc("e", "rt_f64p_ws_nxt"), cmpRi(0n, 9n), jcc("e", "rt_f64p_ws_nxt"), cmpRi(0n, 13n), jcc("ne", "rt_f64p_sign"), label("rt_f64p_ws_nxt"), addRi(1n, 1n), jmp("rt_f64p_ws"), label("rt_f64p_sign"), cmpRr(1n, 6n), jcc("ge", "rt_f64p_zero"), movzxRx8(0n, 7n, 1n), cmpRi(0n, 45n), jcc("ne", "rt_f64p_plus"), movRi(9n, 1n), addRi(1n, 1n), jmp("rt_f64p_special"), label("rt_f64p_plus"), cmpRi(0n, 43n), jcc("ne", "rt_f64p_special"), addRi(1n, 1n), xaRtEmitF64ParseSpecialOnto);
}

/** Recognize case-insensitive 'nan' and 'inf' prefixes during string-to-f64 parsing. */
export function xaRtEmitF64ParseSpecialOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_f64p_special"), movRr(2n, 6n), subRr(2n, 1n), cmpRi(2n, 3n), jcc("l", "rt_f64p_digits"), movzxRx8(0n, 7n, 1n), orRi(0n, 32n), cmpRi(0n, 105n), jcc("e", "rt_f64p_chkinf"), cmpRi(0n, 110n), jcc("ne", "rt_f64p_digits"), movRr(2n, 1n), addRi(2n, 1n), movzxRx8(0n, 7n, 2n), orRi(0n, 32n), cmpRi(0n, 97n), jcc("ne", "rt_f64p_digits"), addRi(2n, 1n), movzxRx8(0n, 7n, 2n), orRi(0n, 32n), cmpRi(0n, 110n), jcc("ne", "rt_f64p_digits"), movRi(0n, 9221120237041090560n), movqXr(0n, 0n), jmp("rt_f64_box"), label("rt_f64p_chkinf"), movRr(2n, 1n), addRi(2n, 1n), movzxRx8(0n, 7n, 2n), orRi(0n, 32n), cmpRi(0n, 110n), jcc("ne", "rt_f64p_digits"), addRi(2n, 1n), movzxRx8(0n, 7n, 2n), orRi(0n, 32n), cmpRi(0n, 102n), jcc("ne", "rt_f64p_digits"), movRi(0n, 9218868437227405312n), movqXr(0n, 0n), jmp("rt_f64p_apply_sign"), xaRtEmitF64ParseDigitsOnto);
}

/** Scan integer and fractional decimal digits into an 18-digit significand (r8) and base-10 exponent (r11). */
export function xaRtEmitF64ParseDigitsOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_f64p_digits"), movRi(8n, 0n), movRi(10n, 0n), movRi(11n, 0n), label("rt_f64p_int_loop"), cmpRr(1n, 6n), jcc("ge", "rt_f64p_chk_exp"), movzxRx8(0n, 7n, 1n), subRi(0n, 48n), cmpRi(0n, 9n), jcc("a", "rt_f64p_chk_dot"), orRi(9n, 4n), cmpRi(10n, 0n), jcc("ne", "rt_f64p_int_add"), cmpRi(0n, 0n), jcc("e", "rt_f64p_int_nxt"), label("rt_f64p_int_add"), cmpRi(10n, 18n), jcc("ge", "rt_f64p_int_ovf"), imulRri(8n, 8n, 10n), addRr(8n, 0n), addRi(10n, 1n), jmp("rt_f64p_int_nxt"), label("rt_f64p_int_ovf"), addRi(11n, 1n), label("rt_f64p_int_nxt"), addRi(1n, 1n), jmp("rt_f64p_int_loop"), label("rt_f64p_chk_dot"), movzxRx8(0n, 7n, 1n), cmpRi(0n, 46n), jcc("ne", "rt_f64p_chk_exp"), addRi(1n, 1n), label("rt_f64p_frac_loop"), cmpRr(1n, 6n), jcc("ge", "rt_f64p_chk_exp"), movzxRx8(0n, 7n, 1n), subRi(0n, 48n), cmpRi(0n, 9n), jcc("a", "rt_f64p_chk_exp"), orRi(9n, 4n), cmpRi(10n, 0n), jcc("ne", "rt_f64p_frac_add"), cmpRi(0n, 0n), jcc("ne", "rt_f64p_frac_add"), subRi(11n, 1n), jmp("rt_f64p_frac_nxt"), label("rt_f64p_frac_add"), cmpRi(10n, 18n), jcc("ge", "rt_f64p_frac_nxt"), imulRri(8n, 8n, 10n), addRr(8n, 0n), addRi(10n, 1n), subRi(11n, 1n), label("rt_f64p_frac_nxt"), addRi(1n, 1n), jmp("rt_f64p_frac_loop"), xaRtEmitF64ParseExpOnto);
}

/** Record the significand width once, then parse the optional scientific-notation exponent into r11. */
export function xaRtEmitF64ParseExpOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_f64p_chk_exp"), cmpRi(10n, 16n), jcc("l", "rt_f64p_width_done"), orRi(9n, 2n), label("rt_f64p_width_done"), cmpRr(1n, 6n), jcc("ge", "rt_f64p_build"), movzxRx8(0n, 7n, 1n), cmpRi(0n, 101n), jcc("e", "rt_f64p_exp_go"), cmpRi(0n, 69n), jcc("ne", "rt_f64p_build"), label("rt_f64p_exp_go"), addRi(1n, 1n), movRi(10n, 0n), movRi(2n, 0n), cmpRr(1n, 6n), jcc("ge", "rt_f64p_build"), movzxRx8(0n, 7n, 1n), cmpRi(0n, 45n), jcc("ne", "rt_f64p_eplus"), movRi(10n, 1n), addRi(1n, 1n), jmp("rt_f64p_eloop"), label("rt_f64p_eplus"), cmpRi(0n, 43n), jcc("ne", "rt_f64p_eloop"), addRi(1n, 1n), label("rt_f64p_eloop"), cmpRr(1n, 6n), jcc("ge", "rt_f64p_edone"), movzxRx8(0n, 7n, 1n), subRi(0n, 48n), cmpRi(0n, 9n), jcc("a", "rt_f64p_edone"), cmpRi(2n, 10000n), jcc("l", "rt_f64p_eacc"), orRi(9n, 2n), jmp("rt_f64p_enxt"), label("rt_f64p_eacc"), imulRri(2n, 2n, 10n), addRr(2n, 0n), label("rt_f64p_enxt"), addRi(1n, 1n), jmp("rt_f64p_eloop"), label("rt_f64p_edone"), cmpRi(10n, 0n), jcc("e", "rt_f64p_eadd"), negR(2n), label("rt_f64p_eadd"), addRr(11n, 2n), xaRtEmitF64ParseBuildOnto);
}

/** Convert parsed decimal mantissa/exponent via fast exact double scaling (or route to Eisel-Lemire/bignum slow path) and apply sign. */
export function xaRtEmitF64ParseBuildOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_f64p_build"), cmpRi(8n, 0n), jcc("e", "rt_f64p_mzero"), xaRtF64pSlowchk, cvtsi2sdXr(0n, 8n), cmpRi(11n, 0n), jcc("e", "rt_f64p_apply_sign"), jcc("l", "rt_f64p_neg_exp"), cmpRi(11n, 308n), jcc("g", "rt_f64p_ovf_inf"), call("rt_f64_pow10"), mulsdXx(0n, 1n), jmp("rt_f64p_apply_sign"), label("rt_f64p_ovf_inf"), movRi(0n, 9218868437227405312n), movqXr(0n, 0n), jmp("rt_f64p_apply_sign"), label("rt_f64p_neg_exp"), negR(11n), cmpRi(11n, 343n), jcc("g", "rt_f64p_zero"), cmpRi(11n, 308n), jcc("le", "rt_f64p_ndiv"), movRi(0n, 6103021453049119613n), movqXr(2n, 0n), divsdXx(0n, 2n), subRi(11n, 100n), label("rt_f64p_ndiv"), call("rt_f64_pow10"), divsdXx(0n, 1n), jmp("rt_f64p_apply_sign"), label("rt_f64p_mzero"), testRi(9n, 4n), jcc("ne", "rt_f64p_zero"), andRi(9n, -2n), label("rt_f64p_zero"), movRi(0n, 0n), movqXr(0n, 0n), label("rt_f64p_apply_sign"), testRi(9n, 1n), jcc("e", "rt_f64p_box_ret"), movqRx(0n, 0n), movRi(2n, -9223372036854775808n), xorRr(0n, 2n), movqXr(0n, 0n), label("rt_f64p_box_ret"), jmp("rt_f64_box"));
}

/** Branch to rt_f64p_slow whenever >15 significant digits or |exponent| > 22 exceeds single-rounding f64 fast-path exactness. */
export function xaRtF64pSlowchk(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaOp2("test-ri", 9n, 2n, __th_1);
  const __th_3 = xaOp2("jcc", "ne", "rt_f64p_slow", __th_2);
  const __th_4 = xaOp2("cmp-ri", 11n, 22n, __th_3);
  const __th_5 = xaOp2("jcc", "g", "rt_f64p_slow", __th_4);
  const __th_6 = xaOp2("cmp-ri", 11n, -22n, __th_5);
  return xaOp2("jcc", "l", "rt_f64p_slow", __th_6);
}

/** Normalize and append a literal list of mnemonic-head IR instructions onto a reverse accumulator. */
export function xaRtEmitInstsOnto(insts: unknown, acc: unknown): unknown {
  if ((insts === null)) {
    return acc;
  } else {
    const ins = head(insts);
    return xaRtEmitInstsOnto(tail(insts), cons(cons(xaOpId(head(ins)), tail(ins)), acc));
  }
}

/**
 * Native f64 text conversion (no bignums, bounded work).
 *  f64->str / str / print of a number: every fixnum, BigInt and f64 goes through rt_b_f64_to_str, which unboxes the
 *  value (non-numbers raise there), prints nan / inf / -inf / 0.0 / -0.0 directly and hands every other finite value to
 *  rt_ryu: Ulf Adams' Ryu (shortest round-trip digits, closest to the true value, ties to even) with the 125-bit
 *  POW5_SPLIT / POW5_INV_SPLIT tables (rebuilt per use from 26-spaced base entries plus 2-bit corrections, ry_ent), laid out as positional "123.5" / "0.0001" when 1e-4 <= |x| < 1e15 and as
 *  "d.ddde+X" / "d.ddde-X" otherwise (an integral value keeps a ".0").
 *  (f64 "...") slow path (more than 15 significant digits or |exponent| > 22): rt_el_scan re-reads the text and runs
 *  Eisel-Lemire with the same tables (their 125-bit entries widened to 128 bits; answers within 16 ulps of the 128-bit
 *  product of a rounding boundary, subnormals and no-digit strings are not trusted). Whatever it cannot decide goes to
 *  the exact correctly-rounded bignum parser xa-std-f64-parse (hook xfn___xa_f64_parse).
 */
export function xaRtEmitF64ToStrOnto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_f64p_slow"), leaRm(7n, 7n, -14n), xaRtProWith(3n, 224n), xaRtEmitInstsOnto(xaRtF64slowInsts()), xaSysEmitGroup("f64-el"), label("rt_f64_to_str_raw"), xaRtProWith(3n, 464n), call("rt_sandbox_tick"), jmp("rt_f64s_from_xmm0"), label("rt_b_f64_to_str"), xaRtProWith(3n, 464n), xaRtEmitInstsOnto(xaRtF64sInsts()), xaSysEmitGroup("f64-ryu"));
}

/** Emit the compressed 125-bit POW5_SPLIT/POW5_INV_SPLIT base and 2-bit correction tables into .data for Ryu and Eisel-Lemire. */
export function xaRtEmitRyuDataOnto(acc: unknown): unknown {
  return xaAsm(acc, align8(), label("rt_ryu_bsp"), xaRtActEmitQuadsOnto(xaRtRyuBspList()), label("rt_ryu_binv"), xaRtActEmitQuadsOnto(xaRtRyuBinvList()), label("rt_ryu_csp"), xaRtActEmitQuadsOnto(xaRtRyuCspList()), label("rt_ryu_cinv"), xaRtActEmitQuadsOnto(xaRtRyuCinvList()));
}

/** f64->str entry. */
export function xaRtF64sInsts(): unknown {
  return [["label", "rt_f64s_main"], ["call", "rt_sandbox_tick"], ["call", "rt_f64_unbox"], ["label", "rt_f64s_from_xmm0"], ["movq-rx", 0n, 0n], ["mov-rr", 1n, 0n], ["shr-ri", 1n, 63n], ["mov-mr", 5n, -40n, 1n], ["mov-ri", 2n, 9223372036854775807n], ["and-rr", 0n, 2n], ["mov-ri", 2n, 9218868437227405312n], ["cmp-rr", 0n, 2n], ["jcc", "a", "rf_nan"], ["lea-rm", 8n, 5n, -128n], ["mov-rm", 1n, 5n, -40n], ["test-rr", 1n, 1n], ["jcc", "e", "rf_pos"], ["mov-ri", 2n, 45n], ["mov-mr8", 8n, 0n, 2n], ["add-ri", 8n, 1n], ["label", "rf_pos"], ["mov-ri", 2n, 9218868437227405312n], ["cmp-rr", 0n, 2n], ["jcc", "e", "rf_inf"], ["test-rr", 0n, 0n], ["jcc", "e", "rf_zero"], ["mov-rr", 7n, 0n], ["call", "rt_ryu"], ["label", "rf_fin"], ["lea-rm", 7n, 5n, -128n], ["mov-rr", 6n, 8n], ["sub-rr", 6n, 7n], ["call", "rt_str_from_buf"], ["mov-rm", 15n, 5n, -32n], ["mov-rm", 14n, 5n, -24n], ["mov-rm", 3n, 5n, -16n], ["mov-rr", 4n, 5n], ["pop", 5n], ["ret"], ["label", "rf_nan"], ["lea-rm", 8n, 5n, -128n], ["mov-ri", 0n, 110n], ["mov-mr8", 8n, 0n, 0n], ["mov-ri", 0n, 97n], ["mov-mr8", 8n, 1n, 0n], ["mov-ri", 0n, 110n], ["mov-mr8", 8n, 2n, 0n], ["add-ri", 8n, 3n], ["jmp", "rf_fin"], ["label", "rf_inf"], ["mov-ri", 0n, 105n], ["mov-mr8", 8n, 0n, 0n], ["mov-ri", 0n, 110n], ["mov-mr8", 8n, 1n, 0n], ["mov-ri", 0n, 102n], ["mov-mr8", 8n, 2n, 0n], ["add-ri", 8n, 3n], ["jmp", "rf_fin"], ["label", "rf_zero"], ["mov-ri", 0n, 48n], ["mov-mr8", 8n, 0n, 0n], ["mov-ri", 0n, 46n], ["mov-mr8", 8n, 1n, 0n], ["mov-ri", 0n, 48n], ["mov-mr8", 8n, 2n, 0n], ["add-ri", 8n, 3n], ["jmp", "rf_fin"]];
}

/** f64 parse slow path. */
export function xaRtF64slowInsts(): unknown {
  return [["label", "rt_f64p_slow2"], ["mov-mr", 5n, -40n, 7n], ["call", "rt_el_scan"], ["cmp-ri", 0n, -1n], ["jcc", "e", "rf_slowfb"], ["movq-xr", 0n, 0n], ["mov-rm", 15n, 5n, -32n], ["mov-rm", 14n, 5n, -24n], ["mov-rm", 3n, 5n, -16n], ["mov-rr", 4n, 5n], ["pop", 5n], ["jmp", "rt_f64_box"], ["label", "rf_slowfb"], ["mov-rm", 7n, 5n, -40n], ["mov-rm", 15n, 5n, -32n], ["mov-rm", 14n, 5n, -24n], ["mov-rm", 3n, 5n, -16n], ["mov-rr", 4n, 5n], ["pop", 5n], ["jmp", "xfn___xa_f64_parse"]];
}

/** 26-spaced 125-bit base table entries for POW5_SPLIT (5^i scaled to 125 bits) shared by Ryu and Eisel-Lemire. */
export function xaRtRyuBspList(): unknown {
  return [0n, 1152921504606846976n, 0n, 1490116119384765625n, 1032610780636961552n, 1925929944387235853n, 7910200175544436838n, 1244603055572228341n, 16941905809032713930n, 1608611746708759036n, 13024893955298202172n, 2079081953128979843n, 6607496772837067824n, 1343575221513417750n, 17332926989895652603n, 1736530273035216783n, 13037379183483547984n, 2244412773384604712n, 1605989338741628675n, 1450417759929778918n, 9630225068416591280n, 1874621017369538693n, 665883850346957067n, 1211445438634777304n, 14931890668723713708n, 1565756531257009982n];
}

/** 26-spaced 125-bit base table entries for POW5_INV_SPLIT (ceil(2^(pow5bits(i)+124)/5^i)) for Ryu and Eisel-Lemire. */
export function xaRtRyuBinvList(): unknown {
  return [1n, 2305843009213693952n, 5955668970331000884n, 1784059615882449851n, 8982663654677661702n, 1380349269358112757n, 7286864317269821294n, 2135987035920910082n, 7005857020398200553n, 1652639921975621497n, 17965325103354776697n, 1278668206209430417n, 8928596168509315048n, 1978643211784836272n, 10075671573058298858n, 1530901034580419511n, 597001226353042382n, 1184477304306571148n, 1527430471115325346n, 1832889850782397517n, 12533209867169019542n, 1418129833677084982n, 5577825024675947042n, 2194449627517475473n, 11006974540203867551n, 1697873161311732311n, 10313493231639821582n, 1313665730009899186n, 12701016819766672773n, 2032799256770390445n];
}

/** Packed 2-bit per-step rounding correction words used by ry_ent to reconstruct all 326 POW5_SPLIT entries on demand. */
export function xaRtRyuCspList(): unknown {
  return [0n, 0n, 6442779239488946176n, 6220972010396472661n, 4635703820235900164n, 4922510535042617669n, 4611756388334785872n, 6149196236022088768n, 4617668810500292677n, 5854773340573897045n, 261n];
}

/** Packed 2-bit per-step rounding correction words used by ry_ent to reconstruct all 343 POW5_INV_SPLIT entries on demand. */
export function xaRtRyuCinvList(): unknown {
  return [289731507291178324n, 18018882724040704n, 4689748411610628096n, 281767034487892n, 4899916674825715712n, 6148821228368249936n, 4611756388537161044n, 286972551626753n, 384307163839943697n, 4612811919680673024n, 84148496n];
}

/** Emit the complete IEEE-754 f64 runtime subsystem: boxing, unboxing, arithmetic, constructors, Eisel-Lemire, and Ryu formatting. */
export function xaRtEmitF64OpsOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtEmitF64BoxUnboxOnto(__th_1);
  const __th_3 = xaRtEmitF64ArithCmpOnto(__th_2);
  const __th_4 = xaRtEmitF64CtorOnto(__th_3);
  return xaRtEmitF64ToStrOnto(__th_4);
}

/** Generate a tagged-integer range-checked converter (fixnum fast path + BigInt slow path) for packed typed vectors. */
export function xaRtEmitValToIntRangeOnto(flbl: unknown, slow_lbl: unknown, chk_lbl: unknown, lo: unknown, hi: unknown, msg: unknown, acc: unknown): unknown {
  return xaAsm(acc, label(flbl), testRi(7n, 7n), jcc("ne", slow_lbl), movRr(0n, 7n), sarRi(0n, 3n), label(chk_lbl), cmpRi(0n, lo), jcc("l", (flbl + "_rng")), cmpRi(0n, hi), jcc("g", (flbl + "_rng")), ret(), label((flbl + "_rng")), leaRip(7n, msg), jmp("rt_fatal"), label(slow_lbl), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 6n), jcc("e", (flbl + "_rng")), jmp("rt_err_not_num"));
}

/** Emits packed f32 conversion, jamming lost integer bits into an odd f64 significand before narrowing. */
export function xaRtEmitValToF32Onto(acc: unknown): unknown {
  return xaAsm(acc, label("rt_val_to_f32_bits"), movRr(0n, 7n), andRi(0n, 7n), jcc("e", "rt_v2f32_fix"), cmpRi(0n, 6n), jcc("e", "rt_f32_ub_big"), subRi(4n, 8n), call("rt_f64_unbox"), addRi(4n, 8n), label("rt_v2f32_narrow"), cvtsd2ssXx(0n, 0n), movqRx(0n, 0n), shlRi(0n, 32n), shrRi(0n, 32n), ret(), label("rt_v2f32_fix"), movRr(0n, 7n), sarRi(0n, 3n), movRr(1n, 0n), sarRi(1n, 53n), cmpRi(1n, -1n), jcc("l", "rt_v2f32_fix_odd"), cmpRi(1n, 0n), jcc("g", "rt_v2f32_fix_odd"), cvtsi2sdXr(0n, 0n), jmp("rt_v2f32_narrow"), label("rt_v2f32_fix_odd"), movRr(1n, 0n), sarRi(0n, 8n), testRi(1n, 255n), jcc("e", "rt_v2f32_fix_scale"), orRi(0n, 1n), label("rt_v2f32_fix_scale"), shlRi(0n, 8n), cvtsi2sdXr(0n, 0n), jmp("rt_v2f32_narrow"));
}

/** Emit packed-vector element converters rt_val_to_f32_bits, rt_val_to_i32, and rt_val_to_u8. */
export function xaRtEmitPvecConvOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtEmitValToF32Onto, xaRtEmitValToIntRangeOnto("rt_val_to_i32", "rt_v2i32_slow", "rt_v2i32_chk", -2147483648n, 2147483647n, "rt_msg_i32_rng"), xaRtEmitValToIntRangeOnto("rt_val_to_u8", "rt_v2u8_slow", "rt_v2u8_chk", 0n, 255n, "rt_msg_u8_rng"));
}

/** Top-level emitter assembling all numeric runtime routines (BigInt, fixnum, fx*, f64, Ryu/Eisel-Lemire, pvec conversions). */
export function xaRtEmitNumAllOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtEmitBigAllocOnto(__th_1);
  const __th_3 = xaRtEmitBigNormOnto(__th_2);
  const __th_4 = xaRtEmitFixToBigOnto(__th_3);
  const __th_5 = xaRtEmitNumCmpOnto(__th_4);
  const __th_6 = xaRtEmitBigAddsubAbsOnto(__th_5);
  const __th_7 = xaRtEmitNegAddSubOnto(__th_6);
  const __th_8 = xaRtEmitMul2Onto(__th_7);
  const __th_9 = xaRtEmitDivmodFastOnto(__th_8);
  const __th_10 = xaRtEmitVariadicArithOnto(__th_9);
  const __th_11 = xaRtEmitNumToStrOnto(__th_10);
  const __th_12 = xaRtEmitStrToNumOnto(__th_11);
  const __th_13 = xaRtEmitFxOpsOnto(__th_12);
  const __th_14 = xaRtEmitF64OpsOnto(__th_13);
  return xaRtEmitPvecConvOnto(__th_14);
}

/**
 * Register-contract wrappers for the dynamic boxed-f64 slow paths of the generic numeric helpers.
 * rt_cmp preserves rdi/rsi/r8..r11 and xmm0..3 (O1 branch codegen keeps operands in r8..r11); rt_add2/sub2/mul2/div2
 * preserve xmm0..3. The raw f64 helpers (rt_f64_unbox2, rt_f64_box, ...) clobber r8/r10/rcx/rdx/xmm0..3, so the
 * dynamic entries run them inside a frame that saves and restores exactly the registers the integer paths preserve.
 * Spill xmm0..xmm3 into the dynamic f64 wrapper frame so generic numeric calls preserve caller FP registers.
 */
export function xaRtFwSaveXmm(buf: unknown): unknown {
  return xaAsm(buf, movsdMx(5n, -40n, 0n), movsdMx(5n, -48n, 1n), movsdMx(5n, -56n, 2n), movsdMx(5n, -64n, 3n));
}

/** Restore caller xmm0..xmm3 from the dynamic f64 wrapper frame before returning. */
export function xaRtFwRestXmm(buf: unknown): unknown {
  return xaAsm(buf, movsdXm(0n, 5n, -40n), movsdXm(1n, 5n, -48n), movsdXm(2n, 5n, -56n), movsdXm(3n, 5n, -64n));
}

/** Generate an xmm0..3-preserving dynamic f64 arithmetic wrapper around a raw rt_b_f64_* routine. */
export function xaRtFwArith(lbl: unknown, target: unknown, acc: unknown): unknown {
  return xaAsm(acc, label(lbl), xaRtProWith(3n, 64n), xaRtFwSaveXmm, call(target), xaRtFwRestXmm, xaRtEpiOnto);
}

/** Emit the register-preserving dynamic f64 wrappers (rt_fw_add/sub/mul/div/cmp) used by generic numeric slow paths. */
export function xaRtEmitF64WrapOnto(acc: unknown): unknown {
  return xaAsm(acc, xaRtFwArith("rt_fw_add", "rt_b_f64_add"), xaRtFwArith("rt_fw_sub", "rt_b_f64_sub"), xaRtFwArith("rt_fw_mul", "rt_b_f64_mul"), xaRtFwArith("rt_fw_div", "rt_b_f64_div"), label("rt_fw_cmp"), xaRtProWith(3n, 64n), xaRtFwSaveXmm, movMr(5n, -72n, 8n), movMr(5n, -80n, 9n), movMr(5n, -88n, 10n), movMr(5n, -96n, 11n), call("rt_cmp_f64"), movRm(8n, 5n, -72n), movRm(9n, 5n, -80n), movRm(10n, 5n, -88n), movRm(11n, 5n, -96n), xaRtFwRestXmm, xaRtEpiOnto, xaRtEmitInitOomOnto);
}

