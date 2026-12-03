// [Alien pure view (go) | 74 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alBigInt(s string) any { return s } // arbitrary-precision Alien integer

// Enforce the sandbox 4096-limb BigInt cap (TLS[320]==2) before allocating a BigInt object.
func xaRtEmitAbigSbchkOnto(acc any) any {
	return xaAsm(acc, movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_abig_sbok"), cmpRi(7, 4096), jcc("a", "rt_sandbox_mem_err"), label("rt_abig_sbok"))
}

// Emit rt_alloc_big: allocate and zero-fill a base-2^32 BigInt object (tag 6, header tag 48, sign, nlimbs).
func xaRtEmitBigAllocOnto(acc any) any {
	return xaAsm(acc, label("rt_alloc_big"), xaRtEmitAbigSbchkOnto, xaRtProWith(3, 32), movMr(5, -40, 7), movMr(5, -48, 6), shlRi(7, 2), addRi(7, 31), andRi(7, -8), movMr(5, -56, 7), call("rt_alloc"), movRm(1, 5, -56), movRr(2, 1), shlRi(2, 8), orRi(2, 48), movMr(0, 0, 2), movRm(2, 5, -48), movMr(0, 8, 2), movRm(2, 5, -40), movMr(0, 16, 2), movRi(2, 24), movRi(8, 0), label("rt_abig_zloop"), cmpRr(2, 1), jcc("ae", "rt_abig_zdone"), movRr(9, 0), addRr(9, 2), movMr(9, 0, 8), addRi(2, 8), jmp("rt_abig_zloop"), label("rt_abig_zdone"), addRi(0, 6), xaRtEpiOnto)
}

// Emit rt_big_norm: strip leading zero limbs and demote BigInts fitting in 61-bit signed fixnums back to tag 0.
func xaRtEmitBigNormOnto(acc any) any {
	return xaAsm(acc, label("rt_big_norm"), leaRm(8, 7, -6), movRm(1, 8, 16), leaRm(9, 8, 24), label("rt_bnorm_strip"), cmpRi(1, 0), jcc("le", "rt_bnorm_zero"), movRr(2, 1), subRi(2, 1), movRx32(10, 9, 2), cmpRi(10, 0), jcc("ne", "rt_bnorm_check"), subRi(1, 1), jmp("rt_bnorm_strip"), label("rt_bnorm_zero"), movRi(0, 0), ret(), label("rt_bnorm_check"), movMr(8, 16, 1), cmpRi(1, 2), jcc("a", "rt_bnorm_keep"), movRi(2, 0), movRx32(10, 9, 2), cmpRi(1, 2), jcc("ne", "rt_bnorm_fit"), movRi(2, 1), movRx32(11, 9, 2), shlRi(11, 32), orRr(10, 11), label("rt_bnorm_fit"), movRm(6, 8, 8), cmpRi(6, 0), jcc("l", "rt_bnorm_neg"), movRi(11, 1152921504606846975), cmpRr(10, 11), jcc("a", "rt_bnorm_keep"), movRr(0, 10), shlRi(0, 3), ret(), label("rt_bnorm_neg"), movRi(11, 1152921504606846976), cmpRr(10, 11), jcc("a", "rt_bnorm_keep"), movRr(0, 10), negR(0), shlRi(0, 3), ret(), label("rt_bnorm_keep"), movRr(0, 7), ret())
}

// Dynamic f64 arithmetic/comparison: the generic numeric slow paths accept two boxed f64 operands with the
// typed (f64+ f64- f64* f64/ f64< f64> f64=) semantics. Mixed int/f64 operands keep raising "Expected integer".
func xaRtF64DynGuard(lbl any, target any, inner any, acc any) any {
	return xaAsm(acc, label(lbl), call("rt_f64_both"), jcc("ne", inner), jmp(target), label(inner))
}

// Route dynamic (/) with two boxed f64 operands to rt_fw_div while rejecting f64 for (mod).
func xaRtF64DivGuard(acc any) any {
	return xaAsm(acc, label("rt_divmod_big"), cmpRi(8, 0), jcc("ne", "rt_divmod_big_i"), call("rt_f64_both"), jcc("ne", "rt_divmod_big_i"), jmp("rt_fw_div"), label("rt_divmod_big_i"))
}

// rt_f64_both: ZF=1 iff rdi and rsi are both boxed f64 (clobbers rax only).
// rt_cmp_f64: three-way compare of two boxed f64 (-1/0/1; 2 = unordered/NaN, which every comparison treats as false).
// rt_cmp_i: rt_cmp for <= / >= : like rt_cmp, but a pair of boxed f64 is rejected (typed f64 <= / >= is an error too).
func xaRtEmitF64DynOnto(acc any) any {
	return xaAsm(acc, label("rt_f64_both"), movRr(0, 7), andRi(0, 7), cmpRi(0, 5), jcc("ne", "rt_f64_both_no"), movRm(0, 7, -5), andRi(0, 248), cmpRi(0, 216), jcc("ne", "rt_f64_both_no"), movRr(0, 6), andRi(0, 7), cmpRi(0, 5), jcc("ne", "rt_f64_both_no"), movRm(0, 6, -5), andRi(0, 248), cmpRi(0, 216), ret(), label("rt_f64_both_no"), movRi(0, 1), cmpRi(0, 0), ret(), xaRtEmitF64Dyn2Onto)
}

// Emit rt_cmp_f64 (three-way IEEE compare returning 2 on NaN) and rt_cmp_i (integer-only <=/>= guard).
func xaRtEmitF64Dyn2Onto(acc any) any {
	return xaAsm(acc, label("rt_cmp_f64"), call("rt_f64_unbox2"), ucomisdXx(0, 0), jcc("b", "rt_cmp_f64_nan"), ucomisdXx(1, 1), jcc("b", "rt_cmp_f64_nan"), ucomisdXx(0, 1), jcc("b", "rt_cmp_f64_lt"), jcc("a", "rt_cmp_f64_gt"), movRi(0, 0), ret(), label("rt_cmp_f64_lt"), movRi(0, -1), ret(), label("rt_cmp_f64_gt"), movRi(0, 1), ret(), label("rt_cmp_f64_nan"), movRi(0, 2), ret(), label("rt_cmp_i"), call("rt_f64_both"), jcc("ne", "rt_cmp"), jmp("rt_err_not_num"), xaRtEmitF64WrapOnto)
}

// Tail-position (apply f a... lst): stages the call into argument registers and returns 1 (r10 = closure) when the
// target is a fixed-arity closure whose arity equals the spread argument count (<= 6 and a proper list), else 0 and the
// caller falls back to the regular rt_b_apply path (which raises the precise errors). Charges the same per-element tick.
func xaRtEmitApplyTpOnto(acc any) any {
	return xaAsm(acc, label("rt_apply_tp"), cmpRi(7, 2), jcc("l", "rt_atp_fail"), movRm(10, 6, 0), movRr(0, 10), andRi(0, 7), cmpRi(0, 4), jcc("ne", "rt_atp_fail"), movRm(8, 10, 12), cmpRi(8, 0), jcc("l", "rt_atp_fail"), cmpRi(8, 6), jcc("g", "rt_atp_fail"), movRr(11, 7), subRi(11, 2), movRr(0, 8), subRr(0, 11), jcc("l", "rt_atp_fail"), movRr(1, 7), subRi(1, 1), movRx64(9, 6, 1), movRi(2, 0), label("rt_atp_cnt"), movRr(1, 9), andRi(1, 7), cmpRi(1, 1), jcc("ne", "rt_atp_end"), cmpRr(2, 0), jcc("ge", "rt_atp_fail"), addRi(2, 1), movRm(9, 9, 15), jmp("rt_atp_cnt"), label("rt_atp_end"), cmpRi(9, 7), jcc("ne", "rt_atp_fail"), cmpRr(2, 0), jcc("ne", "rt_atp_fail"), movRr(11, 2), label("rt_atp_tick"), cmpRi(11, 0), jcc("e", "rt_atp_tickd"), call("rt_sandbox_tick"), subRi(11, 1), jmp("rt_atp_tick"), label("rt_atp_tickd"), subRi(4, 48), movRi(1, 0), movRr(11, 7), subRi(11, 2), label("rt_atp_pf"), cmpRr(1, 11), jcc("ge", "rt_atp_pdone"), movRr(0, 1), addRi(0, 1), movRx64(0, 6, 0), movXr64(4, 1, 0), addRi(1, 1), jmp("rt_atp_pf"), label("rt_atp_pdone"), movRr(0, 7), subRi(0, 1), movRx64(9, 6, 0), label("rt_atp_lf"), cmpRr(1, 8), jcc("ge", "rt_atp_ldone"), movRm(0, 9, 7), movXr64(4, 1, 0), movRm(9, 9, 15), addRi(1, 1), jmp("rt_atp_lf"), label("rt_atp_ldone"), movRm(7, 4, 0), movRm(6, 4, 8), movRm(2, 4, 16), movRm(1, 4, 24), movRm(8, 4, 32), movRm(9, 4, 40), addRi(4, 48), movRi(0, 1), ret(), label("rt_atp_fail"), movRi(0, 0), ret())
}

// Emit rt_to_big / rt_fix_to_big: validate numeric tag and promote a 61-bit fixnum into a 1- or 2-limb BigInt.
func xaRtEmitFixToBigOnto(acc any) any {
	return xaAsm(acc, label("rt_to_big"), testRi(7, 7), jcc("e", "rt_fix_to_big"), movRr(0, 7), andRi(0, 7), cmpRi(0, 6), jcc("ne", "rt_to_big_err"), movRr(0, 7), ret(), label("rt_to_big_err"), leaRip(7, "rt_msg_not_num"), jmp("rt_fatal"), label("rt_fix_to_big"), xaRtProWith(3, 32), sarRi(7, 3), movRi(6, 1), cmpRi(7, 0), jcc("ge", "rt_f2b_pos"), movRi(6, -1), negR(7), label("rt_f2b_pos"), movMr(5, -40, 7), movRr(8, 7), shrRi(8, 32), movRi(7, 1), cmpRi(8, 0), jcc("e", "rt_f2b_alloc"), movRi(7, 2), label("rt_f2b_alloc"), movMr(5, -48, 7), call("rt_alloc_big"), leaRm(8, 0, 18), movRm(1, 5, -40), movRi(2, 0), movXr32(8, 2, 1), movRm(9, 5, -48), cmpRi(9, 2), jcc("ne", "rt_f2b_done"), shrRi(1, 32), movRi(2, 1), movXr32(8, 2, 1), label("rt_f2b_done"), xaRtEpiOnto)
}

// Emit rt_big_cmp_abs: compare magnitudes of two normalized BigInts by limb count then high-to-low limb order.
func xaRtEmitNumCmpOnto(acc any) any {
	return xaAsm(acc, label("rt_big_cmp_abs"), push(8), push(9), push(10), push(11), movRm(1, 7, 10), movRm(2, 6, 10), cmpRr(1, 2), jcc("b", "rt_bca_lt"), jcc("a", "rt_bca_gt"), leaRm(8, 7, 18), leaRm(9, 6, 18), label("rt_bca_loop"), cmpRi(1, 0), jcc("le", "rt_bca_eq"), subRi(1, 1), movRx32(10, 8, 1), movRx32(11, 9, 1), cmpRr(10, 11), jcc("b", "rt_bca_lt"), jcc("a", "rt_bca_gt"), jmp("rt_bca_loop"), label("rt_bca_lt"), movRi(0, -1), pop(11), pop(10), pop(9), pop(8), ret(), label("rt_bca_gt"), movRi(0, 1), pop(11), pop(10), pop(9), pop(8), ret(), label("rt_bca_eq"), movRi(0, 0), pop(11), pop(10), pop(9), pop(8), ret(), xaRtEmitNumCmpMainOnto)
}

// Emit rt_cmp: fast-path 61-bit fixnum three-way compare with fallback to boxed f64 and signed BigInt comparisons.
func xaRtEmitNumCmpMainOnto(acc any) any {
	return xaAsm(acc, label("rt_cmp"), movRr(0, 7), orRr(0, 6), testRi(0, 7), jcc("ne", "rt_cmp_slow"), cmpRr(7, 6), jcc("l", "rt_cmp_lt"), jcc("g", "rt_cmp_gt"), movRi(0, 0), ret(), label("rt_cmp_lt"), movRi(0, -1), ret(), label("rt_cmp_gt"), movRi(0, 1), ret(), xaRtF64DynGuard("rt_cmp_slow", "rt_fw_cmp", "rt_cmp_slow_i"), testRi(7, 7), jcc("e", "rt_cmp_afix"), movRr(0, 7), andRi(0, 7), cmpRi(0, 6), jcc("ne", "rt_cmp_err"), testRi(6, 7), jcc("e", "rt_cmp_abig_bfix"), movRr(0, 6), andRi(0, 7), cmpRi(0, 6), jcc("ne", "rt_cmp_err"), movRm(1, 7, 2), movRm(2, 6, 2), cmpRr(1, 2), jcc("ne", "rt_cmp_diffsign"), push(1), call("rt_big_cmp_abs"), pop(1), cmpRi(1, 0), jcc("ge", "rt_cmp_ret"), negR(0), label("rt_cmp_ret"), ret(), label("rt_cmp_diffsign"), movRr(0, 1), ret(), label("rt_cmp_abig_bfix"), movRm(0, 7, 2), ret(), label("rt_cmp_afix"), movRr(0, 6), andRi(0, 7), cmpRi(0, 6), jcc("ne", "rt_cmp_err"), movRm(0, 6, 2), negR(0), ret(), label("rt_cmp_err"), leaRip(7, "rt_msg_not_num"), jmp("rt_fatal"), xaRtEmitCmpWrappersOnto)
}

// Generate a boolean relational primitive wrapper (<, >, <=, >=, =) returning nil on NaN (code 2) or mismatch.
func xaRtEmitCmpOne(lbl any, cc any, cmpfn any, acc any) any {
	return xaAsm(acc, label(lbl), call(cmpfn), cmpRi(0, 2), jcc("e", alCat(lbl, "_nan")), cmpRi(0, 0), movRi(0, 7), jcc(cc, alCat(lbl, "_t")), ret(), label(alCat(lbl, "_nan")), movRi(0, 7), ret(), label(alCat(lbl, "_t")), movRrip(0, "rt_val_t"), ret())
}

// Emit the five generic relational builtins (rt_b_lt, rt_b_gt, rt_b_le, rt_b_ge, rt_b_num_eq).
func xaRtEmitCmpWrappersOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaRtEmitCmpOne("rt_b_lt", "l", "rt_cmp", __th_1)
	__th_3 := xaRtEmitCmpOne("rt_b_gt", "g", "rt_cmp", __th_2)
	__th_4 := xaRtEmitCmpOne("rt_b_le", "le", "rt_cmp_i", __th_3)
	__th_5 := xaRtEmitCmpOne("rt_b_ge", "ge", "rt_cmp_i", __th_4)
	return xaRtEmitCmpOne("rt_b_num_eq", "e", "rt_cmp", __th_5)
}

// Emit rt_big_add_abs: add two BigInt magnitudes limb-by-limb with carry and normalize the result.
func xaRtEmitBigAddsubAbsOnto(acc any) any {
	return xaAsm(acc, label("rt_big_add_abs"), xaRtProWith(6, 16), movMr(5, -40, 7), movMr(5, -48, 6), movMr(5, -64, 2), movRm(1, 7, 10), movRm(2, 6, 10), cmpRr(1, 2), jcc("ae", "rt_baa_m"), movRr(1, 2), label("rt_baa_m"), addRi(1, 1), movMr(5, -72, 1), movRr(7, 1), movRm(6, 5, -64), call("rt_alloc_big"), movMr(5, -56, 0), movRm(7, 5, -40), movRm(6, 5, -48), movRm(8, 7, 10), movRm(9, 6, 10), leaRm(7, 7, 18), leaRm(6, 6, 18), leaRm(10, 0, 18), movRm(11, 5, -72), movRi(1, 0), movRi(2, 0), label("rt_baa_loop"), cmpRr(1, 11), jcc("ae", "rt_baa_done"), cmpRr(1, 8), jcc("ae", "rt_baa_noa"), movRx32(0, 7, 1), addRr(2, 0), label("rt_baa_noa"), cmpRr(1, 9), jcc("ae", "rt_baa_nob"), movRx32(0, 6, 1), addRr(2, 0), label("rt_baa_nob"), movXr32(10, 1, 2), shrRi(2, 32), addRi(1, 1), jmp("rt_baa_loop"), label("rt_baa_done"), movRm(7, 5, -56), call("rt_big_norm"), xaRtEpiOnto, xaRtEmitBigSubAbsOnto)
}

// Emit rt_big_sub_abs: subtract smaller BigInt magnitude from larger (|a| >= |b|) with borrow and normalize.
func xaRtEmitBigSubAbsOnto(acc any) any {
	return xaAsm(acc, label("rt_big_sub_abs"), xaRtProWith(6, 16), movMr(5, -40, 7), movMr(5, -48, 6), movMr(5, -64, 2), movRm(7, 7, 10), movRr(6, 2), call("rt_alloc_big"), movMr(5, -56, 0), movRm(7, 5, -40), movRm(6, 5, -48), movRm(8, 7, 10), movRm(9, 6, 10), leaRm(7, 7, 18), leaRm(6, 6, 18), leaRm(10, 0, 18), movRi(1, 0), movRi(2, 0), label("rt_bsa_loop"), cmpRr(1, 8), jcc("ae", "rt_bsa_done"), movRx32(0, 7, 1), subRr(0, 2), cmpRr(1, 9), jcc("ae", "rt_bsa_nob"), movRx32(11, 6, 1), subRr(0, 11), label("rt_bsa_nob"), movRi(2, 0), cmpRi(0, 0), jcc("ge", "rt_bsa_st"), movRi(2, 1), label("rt_bsa_st"), movXr32(10, 1, 0), addRi(1, 1), jmp("rt_bsa_loop"), label("rt_bsa_done"), movRm(7, 5, -56), call("rt_big_norm"), xaRtEpiOnto)
}

// Emit rt_neg: fast-path fixnum negation with overflow fallback to BigInt sign-flip copy and normalization.
func xaRtEmitNegAddSubOnto(acc any) any {
	return xaAsm(acc, label("rt_neg"), testRi(7, 7), jcc("ne", "rt_neg_big"), movRr(0, 7), negR(0), jcc("o", "rt_neg_big"), ret(), label("rt_neg_big"), xaRtProWith(5, 0), movMr(5, -40, 7), call("rt_to_big"), movMr(5, -40, 0), movRm(7, 0, 10), movRm(6, 0, 2), negR(6), call("rt_alloc_big"), movRm(7, 5, -40), movRm(1, 7, 10), leaRm(8, 7, 18), leaRm(9, 0, 18), movRi(2, 0), label("rt_neg_cp"), cmpRr(2, 1), jcc("ae", "rt_neg_norm"), movRx32(10, 8, 2), movXr32(9, 2, 10), addRi(2, 1), jmp("rt_neg_cp"), label("rt_neg_norm"), movRr(7, 0), call("rt_big_norm"), xaRtEpiOnto, xaRtEmitAdd2Sub2Onto)
}

// Emit rt_add2 and rt_sub2: fixnum overflow-checked fast paths with dynamic f64 and signed BigInt slow paths.
func xaRtEmitAdd2Sub2Onto(acc any) any {
	return xaAsm(acc, label("rt_add2"), movRr(0, 7), orRr(0, 6), testRi(0, 7), jcc("ne", "rt_add2_slow"), movRr(0, 7), addRr(0, 6), jcc("o", "rt_add2_slow"), ret(), xaRtF64DynGuard("rt_add2_slow", "rt_fw_add", "rt_add2_slow_i"), xaRtProWith(5, 0), movMr(5, -40, 7), movMr(5, -48, 6), call("rt_to_big"), movMr(5, -40, 0), movRm(7, 5, -48), call("rt_to_big"), movMr(5, -48, 0), movRm(7, 5, -40), movRr(6, 0), movRm(1, 7, 2), movRm(2, 6, 2), cmpRr(1, 2), jcc("ne", "rt_add2_diff"), movRr(2, 1), call("rt_big_add_abs"), xaRtEpiOnto, label("rt_add2_diff"), call("rt_big_cmp_abs"), cmpRi(0, 0), jcc("l", "rt_add2_blarger"), movRm(7, 5, -40), movRm(6, 5, -48), movRm(2, 7, 2), call("rt_big_sub_abs"), xaRtEpiOnto, label("rt_add2_blarger"), movRm(7, 5, -48), movRm(6, 5, -40), movRm(2, 7, 2), call("rt_big_sub_abs"), xaRtEpiOnto, label("rt_sub2"), movRr(0, 7), orRr(0, 6), testRi(0, 7), jcc("ne", "rt_sub2_slow"), movRr(0, 7), subRr(0, 6), jcc("o", "rt_sub2_slow"), ret(), xaRtF64DynGuard("rt_sub2_slow", "rt_fw_sub", "rt_sub2_slow_i"), xaRtProWith(5, 0), movMr(5, -40, 7), movRr(7, 6), call("rt_neg"), movRm(7, 5, -40), movRr(6, 0), call("rt_add2_slow"), xaRtEpiOnto)
}

// Counts native inner-loop limb products against an active sandbox budget.
func xaRtEmitMulFuelOnto(acc any) any {
	return xaAsm(acc, movRgs(8, 320), cmpRi(8, 2), jcc("ne", "rt_mul_fuel_ok"), movRr(8, 1), addRr(8, 2), cmpRi(8, 4096), jcc("a", "rt_sandbox_mem_err"), movRr(8, 1), imulRr(8, 2), jcc("o", "rt_sandbox_fuel_err"), movRgs(9, 328), cmpRr(9, 8), jcc("b", "rt_sandbox_fuel_err"), subRr(9, 8), movGsr(328, 9), label("rt_mul_fuel_ok"))
}

// Emit rt_mul2: overflow-checked fixnum multiply with dynamic f64 guard, sandbox fuel check, and BigInt setup.
func xaRtEmitMul2Onto(acc any) any {
	return xaAsm(acc, label("rt_mul2"), movRr(0, 7), orRr(0, 6), testRi(0, 7), jcc("ne", "rt_mul2_slow"), movRr(0, 7), sarRi(0, 3), imulRr(0, 6), jcc("o", "rt_mul2_slow"), ret(), xaRtF64DynGuard("rt_mul2_slow", "rt_fw_mul", "rt_mul2_slow_i"), xaRtProWith(6, 32), movMr(5, -40, 7), movMr(5, -48, 6), call("rt_to_big"), movMr(5, -40, 0), movRm(7, 5, -48), call("rt_to_big"), movMr(5, -48, 0), movRm(7, 5, -40), movRm(1, 7, 10), movRm(2, 0, 10), movMr(5, -72, 1), movMr(5, -80, 2), xaRtEmitMulFuelOnto, movRm(6, 7, 2), movRm(8, 0, 2), imulRr(6, 8), movRr(7, 1), addRr(7, 2), call("rt_alloc_big"), movMr(5, -56, 0), xaRtEmitMul2LoopOnto)
}

// Emit the schoolbook O(n*m) 32x32->64 limb multiply-accumulate loop and final rt_big_norm for rt_mul2.
func xaRtEmitMul2LoopOnto(acc any) any {
	return xaAsm(acc, movRm(7, 5, -40), movRm(6, 5, -48), movRm(8, 5, -56), leaRm(7, 7, 18), leaRm(6, 6, 18), leaRm(8, 8, 18), movRi(1, 0), movMr(5, -64, 1), label("rt_mul_outer"), call("rt_sandbox_tick"), movRm(1, 5, -64), movRm(2, 5, -72), cmpRr(1, 2), jcc("ae", "rt_mul_done"), movRx32(0, 7, 1), movMr(5, -88, 0), movRi(9, 0), movRi(10, 0), label("rt_mul_inner"), movRm(2, 5, -80), cmpRr(9, 2), jcc("ae", "rt_mul_in_end"), movRx32(0, 6, 9), movRm(11, 5, -88), imulRr(0, 11), movRr(11, 1), addRr(11, 9), movRx32(2, 8, 11), addRr(0, 2), addRr(0, 10), movXr32(8, 11, 0), shrRi(0, 32), movRr(10, 0), addRi(9, 1), jmp("rt_mul_inner"), label("rt_mul_in_end"), movRr(11, 1), addRr(11, 9), movXr32(8, 11, 10), addRi(1, 1), movMr(5, -64, 1), jmp("rt_mul_outer"), label("rt_mul_done"), movRm(7, 5, -56), call("rt_big_norm"), xaRtEpiOnto)
}

// Emit rt_div2 and rt_mod2: non-negative unsigned fixnum fast paths with Euclidean signed/BigInt fallbacks.
func xaRtEmitDivmodFastOnto(acc any) any {
	return xaAsm(acc, label("rt_div2"), movRr(0, 7), orRr(0, 6), testRi(0, 7), jcc("ne", "rt_div2_big"), cmpRi(6, 0), jcc("le", "rt_div2_signed"), cmpRi(7, 0), jcc("l", "rt_div2_signed"), movRr(0, 7), xorRr(2, 2), divR(6), shlRi(0, 3), ret(), label("rt_div2_signed"), movRi(8, 0), jmp("rt_divmod_signed"), label("rt_div2_big"), movRi(8, 0), jmp("rt_divmod_big"), label("rt_mod2"), movRr(0, 7), orRr(0, 6), testRi(0, 7), jcc("ne", "rt_mod2_big"), cmpRi(6, 0), jcc("le", "rt_mod2_signed"), cmpRi(7, 0), jcc("l", "rt_mod2_signed"), leaRm(1, 6, -1), testRr(6, 1), jcc("ne", "rt_mod2_udiv"), movRr(0, 7), andRr(0, 1), ret(), label("rt_mod2_udiv"), movRr(0, 7), xorRr(2, 2), divR(6), movRr(0, 2), ret(), label("rt_mod2_big"), movRi(8, 1), jmp("rt_divmod_big"), label("rt_mod2_signed"), movRi(8, 1), label("rt_divmod_signed"), cmpRi(6, 0), jcc("e", "rt_div_zero"), movRi(9, -9223372036854775808), cmpRr(7, 9), jcc("ne", "rt_dm_ok"), cmpRi(6, -8), jcc("e", "rt_divmod_big"), label("rt_dm_ok"), movRr(0, 7), sarRi(0, 3), movRr(1, 6), sarRi(1, 3), cqo(), idivR(1), cmpRi(2, 0), jcc("e", "rt_dm_pick"), movRr(9, 2), xorRr(9, 1), cmpRi(9, 0), jcc("ge", "rt_dm_pick"), subRi(0, 1), addRr(2, 1), label("rt_dm_pick"), cmpRi(8, 0), jcc("e", "rt_dm_tag"), movRr(0, 2), label("rt_dm_tag"), shlRi(0, 3), ret(), label("rt_div_zero"), leaRip(7, "rt_msg_div_zero"), jmp("rt_fatal"), xaRtEmitDivmodBigPart1Onto)
}

// Emit BigInt div/mod preamble and single-limb Knuth/x86 div-r fast path before general multi-limb division.
func xaRtEmitDivmodBigPart1Onto(acc any) any {
	return xaAsm(acc, xaRtF64DivGuard, xaRtProWith(7, 32), movMr(5, -40, 7), movMr(5, -48, 6), movMr(5, -72, 8), cmpRi(6, 0), jcc("e", "rt_div_zero"), call("rt_to_big"), movMr(5, -40, 0), movRm(7, 5, -48), call("rt_to_big"), movMr(5, -48, 0), movRm(7, 5, -40), movRm(1, 7, 2), movRm(2, 0, 2), movMr(5, -88, 1), movMr(5, -96, 2), movRm(7, 7, 10), movRi(6, 1), call("rt_alloc_big"), movMr(5, -56, 0), movRm(7, 5, -48), movRm(7, 7, 10), addRi(7, 1), movRi(6, 1), call("rt_alloc_big"), movMr(5, -64, 0), movRm(6, 5, -48), movRm(1, 6, 10), cmpRi(1, 1), jcc("ne", "rt_dm_bitwise"), movRm(7, 5, -40), movRm(8, 5, -56), movRm(1, 7, 10), leaRm(9, 6, 18), movRi(2, 0), movRx32(11, 9, 2), leaRm(7, 7, 18), leaRm(8, 8, 18), movRi(2, 0), label("rt_dm_1loop"), call("rt_sandbox_tick"), cmpRi(1, 0), jcc("le", "rt_dm_1done"), subRi(1, 1), movRx32(0, 7, 1), shlRi(2, 32), orRr(0, 2), movRi(2, 0), divR(11), movXr32(8, 1, 0), jmp("rt_dm_1loop"), label("rt_dm_1done"), movRm(9, 5, -64), leaRm(9, 9, 18), movRi(1, 0), movXr32(9, 1, 2), jmp("rt_dm_adjust"), xaRtEmitDivmodBigBitwiseOnto)
}

// Charge sandbox fuel proportional to divisor limb count per bit step in multi-limb BigInt division.
func xaRtEmitDmbFuelOnto(acc any) any {
	return xaAsm(acc, label("rt_dmb_loop"), movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_dmb_tkok"), movRm(8, 5, -64), movRm(9, 8, 10), shrRi(9, 4), addRi(9, 1), movRgs(0, 328), subRr(0, 9), movGsr(328, 0), jcc("le", "rt_sandbox_fuel_err"), label("rt_dmb_tkok"))
}

// Emit the bit-by-bit restoring shift-left loop of multi-limb BigInt division (rt_dm_bitwise).
func xaRtEmitDivmodBigBitwiseOnto(acc any) any {
	return xaAsm(acc, label("rt_dm_bitwise"), movRm(7, 5, -40), movRm(1, 7, 10), shlRi(1, 5), movMr(5, -80, 1), xaRtEmitDmbFuelOnto, movRm(1, 5, -80), cmpRi(1, 0), jcc("le", "rt_dm_adjust"), subRi(1, 1), movMr(5, -80, 1), movRr(2, 1), shrRi(2, 5), movRm(7, 5, -40), leaRm(7, 7, 18), movRx32(10, 7, 2), andRi(1, 31), shrRcl(10), andRi(10, 1), movRm(8, 5, -64), movRm(9, 8, 10), leaRm(8, 8, 18), movRi(2, 0), label("rt_dmb_shl"), cmpRr(2, 9), jcc("ae", "rt_dmb_cmp"), movRx32(0, 8, 2), shlRi(0, 1), orRr(0, 10), movXr32(8, 2, 0), shrRi(0, 32), movRr(10, 0), addRi(2, 1), jmp("rt_dmb_shl"), xaRtEmitDivmodBigCmpsubOnto)
}

// Emit the remainder-vs-divisor compare, subtract, and quotient bit-set steps of multi-limb BigInt division.
func xaRtEmitDivmodBigCmpsubOnto(acc any) any {
	return xaAsm(acc, label("rt_dmb_cmp"), movRm(6, 5, -48), movRm(8, 5, -64), movRm(9, 6, 10), leaRm(6, 6, 18), leaRm(8, 8, 18), movRx32(0, 8, 9), cmpRi(0, 0), jcc("ne", "rt_dmb_sub"), movRr(2, 9), label("rt_dmb_cloop"), cmpRi(2, 0), jcc("le", "rt_dmb_sub"), subRi(2, 1), movRx32(0, 8, 2), movRx32(11, 6, 2), cmpRr(0, 11), jcc("b", "rt_dmb_loop"), jcc("a", "rt_dmb_sub"), jmp("rt_dmb_cloop"), label("rt_dmb_sub"), movRi(2, 0), movRi(10, 0), label("rt_dmb_sloop"), cmpRr(2, 9), jcc("ae", "rt_dmb_stop"), movRx32(0, 8, 2), movRx32(11, 6, 2), subRr(0, 11), subRr(0, 10), movRi(10, 0), cmpRi(0, 0), jcc("ge", "rt_dmb_sst"), movRi(10, 1), label("rt_dmb_sst"), movXr32(8, 2, 0), addRi(2, 1), jmp("rt_dmb_sloop"), label("rt_dmb_stop"), movRx32(0, 8, 9), subRr(0, 10), movXr32(8, 9, 0), movRm(1, 5, -80), movRr(2, 1), shrRi(2, 5), andRi(1, 31), movRi(10, 1), shlRcl(10), movRm(7, 5, -56), leaRm(7, 7, 18), movRx32(0, 7, 2), orRr(0, 10), movXr32(7, 2, 0), jmp("rt_dmb_loop"), xaRtEmitDivmodBigAdjustOnto)
}

// Emit rt_dm_adjust: normalize quotient/remainder and apply Euclidean floor-division sign adjustments.
func xaRtEmitDivmodBigAdjustOnto(acc any) any {
	return xaAsm(acc, label("rt_dm_adjust"), movRm(7, 5, -64), call("rt_big_norm"), movMr(5, -64, 0), movRm(7, 5, -56), call("rt_big_norm"), movMr(5, -56, 0), movRm(1, 5, -88), movRm(2, 5, -96), cmpRr(1, 2), jcc("ne", "rt_dm_opp"), movRm(8, 5, -72), cmpRi(8, 0), jcc("ne", "rt_dm_same_rem"), movRm(0, 5, -56), xaRtEpiOnto, label("rt_dm_same_rem"), movRm(7, 5, -64), cmpRi(7, 0), jcc("e", "rt_dm_ret_r7"), cmpRi(2, 0), jcc("ge", "rt_dm_ret_r7"), call("rt_neg"), xaRtEpiOnto, label("rt_dm_ret_r7"), movRr(0, 7), xaRtEpiOnto, label("rt_dm_opp"), movRm(8, 5, -72), cmpRi(8, 0), jcc("ne", "rt_dm_opp_rem"), movRm(7, 5, -56), movRm(6, 5, -64), cmpRi(6, 0), jcc("e", "rt_dm_opp_qneg"), movRi(6, 8), call("rt_add2"), movRr(7, 0), label("rt_dm_opp_qneg"), call("rt_neg"), xaRtEpiOnto, label("rt_dm_opp_rem"), movRm(6, 5, -64), cmpRi(6, 0), jcc("ne", "rt_dm_opp_rnz"), movRi(0, 0), xaRtEpiOnto, label("rt_dm_opp_rnz"), movRr(7, 6), call("rt_to_big"), movRm(7, 5, -48), movRr(6, 0), movRm(2, 5, -96), call("rt_big_sub_abs"), xaRtEpiOnto)
}

// Emit variadic arithmetic builtins rt_b_add (+), rt_b_mul (*), and unary/n-ary rt_b_sub (-).
// + and * fold as f64 when argv[0] and argv[1] are both boxed f64, requiring every later element to be f64 too (alien-eval's
// "expected an f64 value, got <type>"); otherwise they fold exactly from 0 / 1, so a lone or mixed f64 still fails (R2-11).
func xaRtEmitVariadicArithOnto(acc any) any {
	return xaAsm(acc, label("rt_b_add"), xaRtProWith(4, 32), movMr(5, -48, 7), movMr(5, -56, 6), movRi(0, 0), movMr(5, -40, 0), movRi(1, 0), movMr(5, -64, 1), cmpRi(7, 2), jcc("l", "rt_badd_loop"), movRr(8, 6), movRm(7, 8, 0), movRm(6, 8, 8), call("rt_f64_both"), jcc("ne", "rt_badd_loop"), call("rt_add2"), movMr(5, -40, 0), movRi(1, 2), movMr(5, -64, 1), label("rt_badd_floop"), movRm(1, 5, -64), movRm(2, 5, -48), cmpRr(1, 2), jcc("ge", "rt_badd_done"), movRm(8, 5, -56), movRx64(6, 8, 1), movRm(7, 5, -40), call("rt_f64_both"), jcc("ne", "rt_err_f64_r6"), call("rt_add2"), movMr(5, -40, 0), movRm(1, 5, -64), addRi(1, 1), movMr(5, -64, 1), jmp("rt_badd_floop"), label("rt_badd_loop"), movRm(1, 5, -64), movRm(2, 5, -48), cmpRr(1, 2), jcc("ge", "rt_badd_done"), movRm(8, 5, -56), movRx64(6, 8, 1), movRm(7, 5, -40), call("rt_add2"), movMr(5, -40, 0), movRm(1, 5, -64), addRi(1, 1), movMr(5, -64, 1), jmp("rt_badd_loop"), label("rt_badd_done"), movRm(0, 5, -40), xaRtEpiOnto, label("rt_b_mul"), xaRtProWith(4, 32), movMr(5, -48, 7), movMr(5, -56, 6), movRi(0, 8), movMr(5, -40, 0), movRi(1, 0), movMr(5, -64, 1), cmpRi(7, 2), jcc("l", "rt_bmul_loop"), movRr(8, 6), movRm(7, 8, 0), movRm(6, 8, 8), call("rt_f64_both"), jcc("ne", "rt_bmul_loop"), call("rt_mul2"), movMr(5, -40, 0), movRi(1, 2), movMr(5, -64, 1), label("rt_bmul_floop"), movRm(1, 5, -64), movRm(2, 5, -48), cmpRr(1, 2), jcc("ge", "rt_bmul_done"), movRm(8, 5, -56), movRx64(6, 8, 1), movRm(7, 5, -40), call("rt_f64_both"), jcc("ne", "rt_err_f64_r6"), call("rt_mul2"), movMr(5, -40, 0), movRm(1, 5, -64), addRi(1, 1), movMr(5, -64, 1), jmp("rt_bmul_floop"), label("rt_bmul_loop"), movRm(1, 5, -64), movRm(2, 5, -48), cmpRr(1, 2), jcc("ge", "rt_bmul_done"), movRm(8, 5, -56), movRx64(6, 8, 1), movRm(7, 5, -40), call("rt_mul2"), movMr(5, -40, 0), movRm(1, 5, -64), addRi(1, 1), movMr(5, -64, 1), jmp("rt_bmul_loop"), label("rt_bmul_done"), movRm(0, 5, -40), xaRtEpiOnto, label("rt_b_sub"), cmpRi(7, 1), jcc("l", "rt_err_arity"), xaRtProWith(4, 32), cmpRi(7, 1), jcc("g", "rt_bsub_multi"), movRm(7, 6, 0), call("rt_neg"), xaRtEpiOnto, label("rt_bsub_multi"), movMr(5, -48, 7), movMr(5, -56, 6), movRm(0, 6, 0), movMr(5, -40, 0), movRi(1, 1), movMr(5, -64, 1), label("rt_bsub_loop"), movRm(1, 5, -64), movRm(2, 5, -48), cmpRr(1, 2), jcc("ge", "rt_bsub_done"), movRm(8, 5, -56), movRx64(6, 8, 1), movRm(7, 5, -40), call("rt_sub2"), movMr(5, -40, 0), movRm(1, 5, -64), addRi(1, 1), movMr(5, -64, 1), jmp("rt_bsub_loop"), label("rt_bsub_done"), movRm(0, 5, -40), xaRtEpiOnto)
}

// Emit rt_b_number_to_string: stack-buffer decimal formatting for fixnums with BigInt fallback.
func xaRtEmitNumToStrOnto(acc any) any {
	return xaAsm(acc, label("rt_b_number_to_string"), testRi(7, 7), jcc("ne", "rt_n2s_big"), xaRtProWith(3, 48), sarRi(7, 3), movRi(9, 0), cmpRi(7, 0), jcc("ge", "rt_n2s_fpos"), movRi(9, 1), negR(7), label("rt_n2s_fpos"), leaRm(8, 5, -40), movRr(0, 7), movRi(1, 10), label("rt_n2s_floop"), movRi(2, 0), divR(1), addRi(2, 48), subRi(8, 1), movMr8(8, 0, 2), cmpRi(0, 0), jcc("ne", "rt_n2s_floop"), cmpRi(9, 0), jcc("e", "rt_n2s_fmake"), subRi(8, 1), movRi(2, 45), movMr8(8, 0, 2), label("rt_n2s_fmake"), movRr(7, 8), leaRm(6, 5, -40), subRr(6, 8), call("rt_str_from_buf"), xaRtEpiOnto, xaRtEmitNumToStrBigOnto)
}

// Enforce sandbox 4096-limb cap and remaining heap/memory quota before mmap'ing BigInt-to-string scratch.
func xaRtEmitN2sbSbChkOnto(acc any) any {
	return xaAsm(acc, movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_n2sb_sbok"), cmpRi(2, 4096), jcc("a", "rt_sandbox_mem_err"), movRr(10, 12), movRgs(11, 408), subRr(10, 11), movRgs(11, 336), cmpRr(10, 11), jcc("a", "rt_sandbox_mem_err"), subRr(11, 10), cmpRr(6, 11), jcc("a", "rt_sandbox_mem_err"), label("rt_n2sb_sbok"))
}

// BigInt-to-string scratch (rsi = units*16 + 4096 bytes) on the stack below the frame instead of an mmap when it is
// <= 8192 bytes (<= 256 32-bit units), outside the sandbox (quota-charged mmap) and with rsp - size - 4096 above the
// stack floor TLS[504]; sets base/end/write pointers like the mmap path, marks [rbp-64] = 0 (no munmap) and jumps to
// the limb copy. Falls through to the mmap path otherwise. The buffer is raw (never GC-scanned).
func xaRtEmitN2sbStkOnto(acc any) any {
	return xaAsm(acc, cmpRi(6, 8192), jcc("a", "rt_n2sb_mmap"), movRgs(0, 320), cmpRi(0, 2), jcc("e", "rt_n2sb_mmap"), movRgs(0, 504), cmpRi(0, 0), jcc("e", "rt_n2sb_mmap"), movRr(2, 4), subRr(2, 6), subRi(2, 4096), cmpRr(2, 0), jcc("be", "rt_n2sb_mmap"), subRr(4, 6), movRr(0, 4), movMr(5, -56, 0), addRr(6, 0), movMr(5, -80, 6), movMr(5, -88, 6), movRi(6, 0), movMr(5, -64, 6), jmp("rt_n2sb_cp0"), label("rt_n2sb_mmap"))
}

// Execute scratch mmap syscall and record base/size in TLS[88]/TLS[312] so sandbox unwinds cannot leak it.
func xaRtEmitN2sbMmapRecOnto(acc any) any {
	return xaAsm(acc, syscall(), cmpRi(0, 0), jcc("le", "rt_io_err"), movGsr(88, 0), movRm(10, 5, -64), movGsr(312, 10))
}

// Deduct sandbox fuel per 9-digit base-10^9 division pass during BigInt-to-string conversion.
func xaRtEmitN2sbD1FuelOnto(acc any) any {
	return xaAsm(acc, movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_n2sb_d1fok"), movRgs(0, 328), subRr(0, 1), movGsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label("rt_n2sb_d1fok"))
}

// Clear the TLS scratch-mmap tracking slots (TLS[88]/TLS[312]) immediately prior to munmap cleanup.
func xaRtEmitN2sbMmapClrOnto(acc any) any {
	return xaAsm(acc, movRi(10, 0), movGsr(88, 10), movGsr(312, 10))
}

// Emit rt_n2s_big: mmap temporary limb/digit scratch and copy BigInt limbs for destructive base-10^9 division.
func xaRtEmitNumToStrBigOnto(acc any) any {
	return xaAsm(acc, label("rt_n2s_big"), movRr(0, 7), andRi(0, 7), cmpRi(0, 6), jcc("ne", "rt_cmp_err"), xaRtProWith(4, 48), movMr(5, -40, 7), movRm(1, 7, 2), movMr(5, -48, 1), movRm(2, 7, 10), movMr(5, -72, 2), movRr(6, 2), shlRi(6, 4), addRi(6, 4096), movMr(5, -64, 6), xaRtEmitN2sbStkOnto, xaRtEmitN2sbSbChkOnto, movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), xaRtEmitN2sbMmapRecOnto, movMr(5, -56, 0), movRm(6, 5, -64), addRr(6, 0), movMr(5, -80, 6), movMr(5, -88, 6), label("rt_n2sb_cp0"), movRm(7, 5, -40), leaRm(7, 7, 18), movRm(1, 5, -72), movRi(2, 0), label("rt_n2sb_cp"), cmpRr(2, 1), jcc("ae", "rt_n2sb_div"), movRx32(8, 7, 2), movXr32(0, 2, 8), addRi(2, 1), jmp("rt_n2sb_cp"), xaRtEmitNumToStrBigLoopOnto)
}

// Emit repeated division by 10^9, leading-zero stripping, sign prefix, string allocation, and scratch munmap.
func xaRtEmitNumToStrBigLoopOnto(acc any) any {
	return xaAsm(acc, label("rt_n2sb_div"), call("rt_sandbox_tick"), movRm(7, 5, -56), movRm(1, 5, -72), label("rt_n2sb_trim"), cmpRi(1, 0), jcc("le", "rt_n2sb_finish"), movRr(2, 1), subRi(2, 1), movRx32(8, 7, 2), cmpRi(8, 0), jcc("ne", "rt_n2sb_d1"), subRi(1, 1), jmp("rt_n2sb_trim"), label("rt_n2sb_d1"), xaRtEmitN2sbD1FuelOnto, movMr(5, -72, 1), movRi(11, 1000000000), movRi(2, 0), label("rt_n2sb_dloop"), cmpRi(1, 0), jcc("le", "rt_n2sb_emit9"), subRi(1, 1), movRx32(0, 7, 1), shlRi(2, 32), orRr(0, 2), movRi(2, 0), divR(11), movXr32(7, 1, 0), jmp("rt_n2sb_dloop"), label("rt_n2sb_emit9"), movRr(0, 2), movRm(8, 5, -88), movRi(1, 10), movRi(9, 9), label("rt_n2sb_9loop"), movRi(2, 0), divR(1), addRi(2, 48), subRi(8, 1), movMr8(8, 0, 2), subRi(9, 1), cmpRi(9, 0), jcc("g", "rt_n2sb_9loop"), movMr(5, -88, 8), jmp("rt_n2sb_div"), label("rt_n2sb_finish"), movRm(8, 5, -88), movRm(9, 5, -80), subRi(9, 1), label("rt_n2sb_strip0"), cmpRr(8, 9), jcc("ae", "rt_n2sb_sign"), movzxRm8(0, 8, 0), cmpRi(0, 48), jcc("ne", "rt_n2sb_sign"), addRi(8, 1), jmp("rt_n2sb_strip0"), label("rt_n2sb_sign"), movRm(1, 5, -48), cmpRi(1, 0), jcc("ge", "rt_n2sb_mk"), subRi(8, 1), movRi(2, 45), movMr8(8, 0, 2), label("rt_n2sb_mk"), movRr(7, 8), movRm(6, 5, -80), subRr(6, 8), call("rt_str_from_buf"), movMr(5, -40, 0), movRm(6, 5, -64), cmpRi(6, 0), jcc("e", "rt_n2sb_nounmap"), xaRtEmitN2sbMmapClrOnto, movRi(0, 11), movRm(7, 5, -56), syscall(), label("rt_n2sb_nounmap"), movRm(0, 5, -40), xaRtEpiOnto)
}

// Account for string-to-BigInt scratch mmap against the sandbox memory quota and tighten heap-limit r13.
func xaRtEmitS2nSbChkOnto(acc any) any {
	return xaAsm(acc, movRgs(0, 320), cmpRi(0, 2), jcc("ne", "rt_s2n_sb_ok"), movRr(10, 12), movRgs(11, 408), subRr(10, 11), movRgs(11, 336), cmpRr(10, 11), jcc("a", "rt_sandbox_mem_err"), subRr(11, 10), cmpRr(6, 11), jcc("a", "rt_sandbox_mem_err"), movRgs(11, 336), subRr(11, 6), movGsr(336, 11), movRgs(10, 408), addRr(10, 11), cmpRr(10, 13), jcc("ae", "rt_s2n_sb_ok"), movRr(13, 10), label("rt_s2n_sb_ok"))
}

// Record string-to-BigInt scratch mmap base/size in TLS[88]/TLS[312] for sandbox fault cleanup.
func xaRtEmitS2nMmapRecOnto(acc any) any {
	return xaAsm(acc, movGsr(88, 0), movRm(10, 5, -80), movGsr(312, 10))
}

// Clear TLS[88]/TLS[312] scratch-mmap tracking before unmapping the string-to-BigInt buffer.
func xaRtEmitS2nMmapClrOnto(acc any) any {
	return xaAsm(acc, movRi(10, 0), movGsr(88, 10), movGsr(312, 10))
}

// Emit rt_b_string_to_number and rt_cstr_to_num: skip ASCII whitespace and parse optional +/- sign.
func xaRtEmitStrToNumOnto(acc any) any {
	return xaAsm(acc, label("rt_b_string_to_number"), movRr(0, 7), andRi(0, 7), cmpRi(0, 2), jcc("ne", "rt_cca_notstr"), movRm(6, 7, 6), leaRm(7, 7, 14), label("rt_cstr_to_num"), xaRtProWith(5, 32), movMr(5, -56, 7), movMr(5, -64, 6), movRi(1, 0), movRi(9, 0), label("rt_s2n_ws"), call("rt_sandbox_tick"), cmpRr(1, 6), jcc("ge", "rt_s2n_sign"), movzxRx8(0, 7, 1), cmpRi(0, 32), jcc("e", "rt_s2n_ws_next"), cmpRi(0, 10), jcc("e", "rt_s2n_ws_next"), cmpRi(0, 9), jcc("e", "rt_s2n_ws_next"), cmpRi(0, 13), jcc("ne", "rt_s2n_sign"), label("rt_s2n_ws_next"), addRi(1, 1), jmp("rt_s2n_ws"), label("rt_s2n_sign"), cmpRr(1, 6), jcc("ge", "rt_s2n_zero"), movzxRx8(0, 7, 1), cmpRi(0, 45), jcc("ne", "rt_s2n_plus"), movRi(9, 1), addRi(1, 1), jmp("rt_s2n_fast_chk"), label("rt_s2n_plus"), cmpRi(0, 43), jcc("ne", "rt_s2n_fast_chk"), addRi(1, 1), xaRtEmitStrToNumBodyOnto)
}

// Emit <=18-digit fixnum fast path and >18-digit BigInt scratch-copy setup (capped at 64 MiB) for string->number.
func xaRtEmitStrToNumBodyOnto(acc any) any {
	return xaAsm(acc, label("rt_s2n_fast_chk"), movMr(5, -72, 9), movRr(8, 6), subRr(8, 1), cmpRi(8, 18), jcc("g", "rt_s2n_big"), movRi(0, 0), label("rt_s2n_floop"), cmpRr(1, 6), jcc("ge", "rt_s2n_fdone"), movzxRx8(2, 7, 1), subRi(2, 48), cmpRi(2, 9), jcc("a", "rt_s2n_fdone"), movRi(10, 10), imulRr(0, 10), addRr(0, 2), addRi(1, 1), jmp("rt_s2n_floop"), label("rt_s2n_fdone"), cmpRi(9, 0), jcc("e", "rt_s2n_ftag"), negR(0), label("rt_s2n_ftag"), shlRi(0, 3), xaRtEpiOnto, label("rt_s2n_zero"), movRi(0, 0), xaRtEpiOnto, label("rt_s2n_big"), cmpRi(8, 67108864), jcc("a", "rt_err_not_num"), xaRtEmitS2nStkOnto, movRr(6, 8), addRi(6, 4096), xaRtEmitS2nSbChkOnto, movMr(5, -80, 6), movMr(5, -64, 8), addRr(7, 1), movMr(5, -56, 7), movRi(0, 9), movRi(7, 0), movRi(2, 3), movRi(10, 34), movRi(8, -1), movRi(9, 0), syscall(), cmpRi(0, 0), jcc("le", "rt_io_err"), xaRtEmitS2nMmapRecOnto, movRr(7, 0), movRm(6, 5, -56), movRm(1, 5, -64), repMovsb(), movMr(5, -56, 0), movRi(0, 0), movMr(5, -40, 0), movMr(5, -48, 0), xaRtEmitStrToNumBigloopOnto)
}

// Copy a short BigInt digit string (<= 2048 bytes, rdi+rcx = its start, r8 = its length) into a 16-byte-aligned
// scratch below the frame instead of an mmap, then start the chunk loop. Only outside the sandbox (whose scratch mmap
// is charged to its memory quota) and when rsp - 6144 stays above the thread's stack floor TLS[504] (which already
// sits a reserve above the true stack end); otherwise falls through to the mmap path. [rbp-80] = 0 marks the stack
// copy (no munmap); the buffer is never GC-scanned (below the frame's counted slots) and the epilogue frees it.
func xaRtEmitS2nStkOnto(acc any) any {
	return xaAsm(acc, cmpRi(8, 2048), jcc("a", "rt_s2n_mmap"), movRgs(0, 320), cmpRi(0, 2), jcc("e", "rt_s2n_mmap"), movRgs(0, 504), cmpRi(0, 0), jcc("e", "rt_s2n_mmap"), leaRm(2, 4, -6144), cmpRr(2, 0), jcc("be", "rt_s2n_mmap"), movRi(0, 0), movMr(5, -80, 0), movMr(5, -64, 8), addRr(7, 1), movRr(6, 7), movRr(2, 8), addRi(2, 15), andRi(2, -16), subRr(4, 2), movRr(7, 4), movRr(1, 8), repMovsb(), movMr(5, -56, 4), movMr(5, -40, 0), movMr(5, -48, 0), jmp("rt_s2n_bloop"), label("rt_s2n_mmap"))
}

// Emit 9-digit chunk accumulation via rt_mul2/rt_add2, scratch munmap, and sign negation for large integer parsing.
func xaRtEmitStrToNumBigloopOnto(acc any) any {
	return xaAsm(acc, label("rt_s2n_bloop"), movRm(1, 5, -48), sarRi(1, 3), movRm(2, 5, -64), cmpRr(1, 2), jcc("ge", "rt_s2n_bdone"), movRm(7, 5, -56), movRi(8, 0), movRi(9, 1), movRi(10, 0), label("rt_s2n_chunk"), cmpRr(1, 2), jcc("ge", "rt_s2n_capply"), cmpRi(10, 9), jcc("ge", "rt_s2n_capply"), movzxRx8(0, 7, 1), subRi(0, 48), cmpRi(0, 9), jcc("a", "rt_s2n_cdone"), movRi(11, 10), imulRr(8, 11), addRr(8, 0), imulRr(9, 11), addRi(1, 1), addRi(10, 1), jmp("rt_s2n_chunk"), label("rt_s2n_cdone"), movRr(1, 2), label("rt_s2n_capply"), shlRi(1, 3), movMr(5, -48, 1), cmpRi(10, 0), jcc("e", "rt_s2n_bdone"), shlRi(8, 3), shlRi(9, 3), subRi(4, 8), push(8), movRm(7, 5, -40), movRr(6, 9), call("rt_mul2"), pop(6), addRi(4, 8), movRr(7, 0), call("rt_add2"), movMr(5, -40, 0), jmp("rt_s2n_bloop"), label("rt_s2n_bdone"), movRm(6, 5, -80), cmpRi(6, 0), jcc("e", "rt_s2n_nounmap"), xaRtEmitS2nMmapClrOnto, movRi(0, 11), movRm(7, 5, -56), syscall(), label("rt_s2n_nounmap"), movRm(0, 5, -40), movRm(9, 5, -72), cmpRi(9, 0), jcc("e", "rt_s2n_bret"), movRr(7, 0), call("rt_neg"), label("rt_s2n_bret"), xaRtEpiOnto)
}

// Emit rt_fx_chk2 and unchecked wrapping 61-bit fixnum arithmetic builtins (fx+, fx-, fx*, fx/, fxmod).
func xaRtEmitFxOpsOnto(acc any) any {
	return xaAsm(acc, label("rt_fx_chk2"), movRr(0, 7), orRr(0, 6), testRi(0, 7), jcc("ne", "rt_err_not_num"), ret(), label("rt_b_fx_add"), call("rt_fx_chk2"), movRr(0, 7), addRr(0, 6), ret(), label("rt_b_fx_sub"), call("rt_fx_chk2"), movRr(0, 7), subRr(0, 6), ret(), label("rt_b_fx_mul"), call("rt_fx_chk2"), movRr(0, 7), sarRi(0, 3), imulRr(0, 6), ret(), label("rt_b_fx_div"), call("rt_fx_chk2"), cmpRi(6, 0), jcc("e", "rt_div_zero"), movRr(0, 7), sarRi(0, 3), movRr(1, 6), sarRi(1, 3), cqo(), idivR(1), cmpRi(2, 0), jcc("e", "rt_fx_div_done"), xorRr(2, 1), cmpRi(2, 0), jcc("ge", "rt_fx_div_done"), subRi(0, 1), label("rt_fx_div_done"), shlRi(0, 3), ret(), label("rt_b_fx_mod"), call("rt_fx_chk2"), cmpRi(6, 0), jcc("e", "rt_div_zero"), movRr(0, 7), sarRi(0, 3), movRr(1, 6), sarRi(1, 3), cqo(), idivR(1), cmpRi(2, 0), jcc("e", "rt_fx_mod_done"), movRr(9, 2), xorRr(9, 1), cmpRi(9, 0), jcc("ge", "rt_fx_mod_done"), addRr(2, 1), label("rt_fx_mod_done"), movRr(0, 2), shlRi(0, 3), ret(), xaRtEmitFxCmpBitsOnto)
}

// Emit 61-bit fixnum relational comparisons (fx<..fx=) and bitwise/shift ops (fxand, fxor, fxxor, fxshl, fxshr).
func xaRtEmitFxCmpBitsOnto(acc any) any {
	return xaAsm(acc, label("rt_b_fx_lt"), call("rt_fx_chk2"), cmpRr(7, 6), jcc("l", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_fx_gt"), call("rt_fx_chk2"), cmpRr(7, 6), jcc("g", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_fx_le"), call("rt_fx_chk2"), cmpRr(7, 6), jcc("le", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_fx_ge"), call("rt_fx_chk2"), cmpRr(7, 6), jcc("ge", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_fx_eq"), call("rt_fx_chk2"), cmpRr(7, 6), jcc("e", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_fxand"), call("rt_fx_chk2"), movRr(0, 7), andRr(0, 6), ret(), label("rt_b_fxor"), call("rt_fx_chk2"), movRr(0, 7), orRr(0, 6), ret(), label("rt_b_fxxor"), call("rt_fx_chk2"), movRr(0, 7), xorRr(0, 6), ret(), label("rt_b_fxshl"), call("rt_fx_chk2"), movRr(1, 6), sarRi(1, 3), movRr(0, 7), shlRcl(0), ret(), label("rt_b_fxshr"), call("rt_fx_chk2"), movRr(0, 7), sarRi(0, 3), movRr(1, 6), sarRi(1, 3), sarRcl(0), shlRi(0, 3), ret())
}

// Emit numeric error stubs and rt_f64_box: fast bump-allocate a 16-byte tag-5 boxed f64 (header 4312) with GC slow path.
func xaRtEmitF64BoxUnboxOnto(acc any) any {
	return xaAsm(acc, label("rt_err_f64_int"), leaRip(7, "rt_msg_f64_int"), jmp("rt_fatal"), label("rt_err_not_num"), leaRip(7, "rt_msg_not_num"), jmp("rt_fatal"), label("rt_f64_box"), movRr(0, 12), addRi(0, 16), cmpRr(0, 13), jcc("a", "rt_f64_box_slow"), movRi(1, 4312), movMr(12, 0, 1), movqRx(2, 0), movMr(12, 8, 2), leaRm(0, 12, 5), addRi(12, 16), ret(), label("rt_f64_box_slow"), xaRtProWith(3, 16), movqRx(0, 0), movMr(5, -40, 0), movRi(7, 16), call("rt_alloc"), movRi(1, 4312), movMr(0, 0, 1), movRm(2, 5, -40), movMr(0, 8, 2), addRi(0, 5), xaRtEpiOnto, xaRtEmitF64UnboxOnto)
}

// Emit rt_f64_unbox: extract xmm0 from boxed f64, fixnum, or correctly round-to-nearest-even BigInt (overflowing to +-inf).
func xaRtEmitF64UnboxOnto(acc any) any {
	return xaAsm(acc, label("rt_f64_unbox"), testRi(7, 7), jcc("e", "rt_f64_ub_fix"), movRr(0, 7), andRi(0, 7), cmpRi(0, 5), jcc("ne", "rt_f64_ub_big"), movRm(0, 7, -5), andRi(0, 248), cmpRi(0, 216), jcc("ne", "rt_err_not_num"), movRm(0, 7, 3), movqXr(0, 0), ret(), label("rt_f64_ub_fix"), movRr(0, 7), sarRi(0, 3), cvtsi2sdXr(0, 0), ret(), label("rt_f64_ub_big"), cmpRi(0, 6), jcc("ne", "rt_err_not_num"), push(11), xorRr(11, 11), jmp("rt_num_ub_big"), label("rt_f32_ub_big"), push(11), movRi(11, 1), label("rt_num_ub_big"), push(2), push(3), push(9), push(10), movRm(1, 7, 10), leaRm(8, 7, 18), xorRr(10, 10), label("rt_f64_ub_strip"), cmpRi(1, 0), jcc("le", "rt_f64_ub_zero"), subRi(1, 1), movRx32(0, 8, 1), testRr(0, 0), jcc("e", "rt_f64_ub_strip"), movRr(9, 1), movRr(2, 0), shlRi(2, 32), xorRr(3, 3), cmpRi(9, 1), jcc("l", "rt_f64_ub_nob"), movRr(1, 9), subRi(1, 1), movRx32(0, 8, 1), orRr(2, 0), cmpRi(9, 2), jcc("l", "rt_f64_ub_nob"), movRr(1, 9), subRi(1, 2), movRx32(3, 8, 1), label("rt_f64_ub_stk"), cmpRi(1, 0), jcc("le", "rt_f64_ub_nob"), subRi(1, 1), movRx32(0, 8, 1), orRr(10, 0), jmp("rt_f64_ub_stk"), label("rt_f64_ub_nob"), xorRr(1, 1), label("rt_f64_ub_norm"), testRr(2, 2), jcc("l", "rt_f64_ub_normd"), shlRi(2, 1), addRi(1, 1), jmp("rt_f64_ub_norm"), label("rt_f64_ub_normd"), shlRcl(3), movRr(0, 3), shrRi(0, 32), orRr(2, 0), movRr(0, 3), shlRi(0, 32), orRr(10, 0), shlRi(9, 5), addRi(9, 31), subRr(9, 1), movRr(0, 2), shrRi(0, 11), movRr(3, 2), andRi(3, 2047), testRi(11, 1), jcc("ne", "rt_f32_ub_odd"), movRr(1, 3), andRi(1, 1023), orRr(1, 10), shrRi(3, 10), testRr(3, 3), jcc("e", "rt_f64_ub_nornd"), testRr(1, 1), jcc("ne", "rt_f64_ub_up"), testRi(0, 1), jcc("e", "rt_f64_ub_nornd"), label("rt_f64_ub_up"), addRi(0, 1), movRr(1, 0), shrRi(1, 53), testRr(1, 1), jcc("e", "rt_f64_ub_nornd"), shrRi(0, 1), addRi(9, 1), jmp("rt_f64_ub_nornd"), label("rt_f32_ub_odd"), orRr(3, 10), jcc("e", "rt_f64_ub_nornd"), orRi(0, 1), label("rt_f64_ub_nornd"), addRi(9, 1023), cmpRi(9, 2047), jcc("ge", "rt_f64_ub_inf"), shlRi(0, 12), shrRi(0, 12), shlRi(9, 52), orRr(0, 9), jmp("rt_f64_ub_sgn"), label("rt_f64_ub_inf"), movRi(0, 9218868437227405312), jmp("rt_f64_ub_sgn"), label("rt_f64_ub_zero"), xorRr(0, 0), label("rt_f64_ub_sgn"), movRm(2, 7, 2), cmpRi(2, 0), jcc("ge", "rt_f64_ub_bret"), movRi(2, -9223372036854775808), xorRr(0, 2), label("rt_f64_ub_bret"), movqXr(0, 0), testRi(11, 1), pop(10), pop(9), pop(3), pop(2), pop(11), jcc("ne", "rt_v2f32_narrow"), ret(), xaRtEmitF64Unbox2Pow10Onto)
}

// Emit rt_f64_unbox2 (unbox two args into xmm0/xmm1) and rt_f64_pow10 (binary exponentiation of 10^r11 in xmm1).
func xaRtEmitF64Unbox2Pow10Onto(acc any) any {
	return xaAsm(acc, label("rt_f64_unbox2"), movRr(10, 7), movRr(7, 6), call("rt_f64_unbox"), movqRx(0, 0), movqXr(1, 0), movRr(7, 10), jmp("rt_f64_unbox"), label("rt_f64_pow10"), movRi(0, 4607182418800017408), movqXr(1, 0), movRi(0, 4621819117588971520), movqXr(2, 0), label("rt_f64_p10_loop"), testRi(11, 1), jcc("e", "rt_f64_p10_even"), mulsdXx(1, 2), label("rt_f64_p10_even"), shrRi(11, 1), cmpRi(11, 0), jcc("e", "rt_f64_p10_done"), mulsdXx(2, 2), jmp("rt_f64_p10_loop"), label("rt_f64_p10_done"), ret())
}

// Distinguish true -2^63 (0xC3E0000000000000) from cvttsd2si overflow sentinel 0x8000000000000000.
func xaRtEmitF64I64minChkOnto(acc any) any {
	return xaAsm(acc, jcc("ne", "rt_i64_to_val"), movqRx(1, 0), movRi(2, 50144), shlRi(2, 48), cmpRr(1, 2), jcc("ne", "rt_err_f64_int"))
}

// Emit f64p, f64->int (rejecting NaN/Inf/out-of-i64), and SSE2 arithmetic/comparison builtins (f64+, f64-, f64*, f64/, f64sqrt, f64<, f64>, f64=).
func xaRtEmitF64ArithCmpOnto(acc any) any {
	return xaAsm(acc, label("rt_b_f64p"), movRr(0, 7), andRi(0, 7), cmpRi(0, 5), jcc("ne", "rt_ret_nil"), movRm(0, 7, -5), andRi(0, 248), cmpRi(0, 216), jcc("e", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_f64_to_int"), call("rt_f64_unbox"), label("rt_f64_xmm0_to_int"), movqRx(1, 0), shrRi(1, 52), andRi(1, 2047), cmpRi(1, 2047), jcc("e", "rt_err_f64_int"), cvttsd2siRx(7, 0), movRi(1, 1), shlRi(1, 63), cmpRr(7, 1), xaRtEmitF64I64minChkOnto, jmp("rt_i64_to_val"), label("rt_b_f64_add"), call("rt_f64_unbox2"), addsdXx(0, 1), jmp("rt_f64_box"), label("rt_b_f64_sub"), call("rt_f64_unbox2"), subsdXx(0, 1), jmp("rt_f64_box"), label("rt_b_f64_mul"), call("rt_f64_unbox2"), mulsdXx(0, 1), jmp("rt_f64_box"), label("rt_b_f64_div"), call("rt_f64_unbox2"), divsdXx(0, 1), jmp("rt_f64_box"), label("rt_b_f64_sqrt"), call("rt_f64_unbox"), sqrtsdXx(0, 0), jmp("rt_f64_box"), label("rt_b_f64_lt"), call("rt_f64_unbox2"), ucomisdXx(1, 0), jcc("a", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_f64_gt"), call("rt_f64_unbox2"), ucomisdXx(0, 1), jcc("a", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_f64_eq"), call("rt_f64_unbox2"), ucomisdXx(0, 1), jcc("b", "rt_ret_nil"), jcc("e", "rt_ret_t"), jmp("rt_ret_nil"), xaRtEmitF64DynOnto)
}

// Emit rt_b_f64: coerce boxed f64, fixnum, BigInt, or decimal string into a boxed IEEE-754 f64.
func xaRtEmitF64CtorOnto(acc any) any {
	return xaAsm(acc, label("rt_b_f64"), testRi(7, 7), jcc("e", "rt_f64_from_fix"), movRr(0, 7), andRi(0, 7), cmpRi(0, 5), jcc("ne", "rt_f64_chk_str"), movRm(0, 7, -5), andRi(0, 248), cmpRi(0, 216), jcc("ne", "rt_err_not_num"), movRr(0, 7), ret(), label("rt_f64_from_fix"), movRr(0, 7), sarRi(0, 3), cvtsi2sdXr(0, 0), jmp("rt_f64_box"), label("rt_f64_chk_str"), cmpRi(0, 6), jcc("e", "rt_f64_from_big"), cmpRi(0, 2), jcc("ne", "rt_err_not_num"), jmp("rt_f64_parse_str"), label("rt_f64_from_big"), call("rt_f64_unbox"), jmp("rt_f64_box"), xaRtEmitF64ParseStrOnto)
}

// Emit rt_f64_parse_str: strip leading whitespace and capture optional +/- sign into r9 bit 0.
func xaRtEmitF64ParseStrOnto(acc any) any {
	return xaAsm(acc, label("rt_f64_parse_str"), movRm(6, 7, 6), leaRm(7, 7, 14), movRi(1, 0), movRi(9, 0), label("rt_f64p_ws"), cmpRr(1, 6), jcc("ge", "rt_f64p_zero"), movzxRx8(0, 7, 1), cmpRi(0, 32), jcc("e", "rt_f64p_ws_nxt"), cmpRi(0, 10), jcc("e", "rt_f64p_ws_nxt"), cmpRi(0, 9), jcc("e", "rt_f64p_ws_nxt"), cmpRi(0, 13), jcc("ne", "rt_f64p_sign"), label("rt_f64p_ws_nxt"), addRi(1, 1), jmp("rt_f64p_ws"), label("rt_f64p_sign"), cmpRr(1, 6), jcc("ge", "rt_f64p_zero"), movzxRx8(0, 7, 1), cmpRi(0, 45), jcc("ne", "rt_f64p_plus"), movRi(9, 1), addRi(1, 1), jmp("rt_f64p_special"), label("rt_f64p_plus"), cmpRi(0, 43), jcc("ne", "rt_f64p_special"), addRi(1, 1), xaRtEmitF64ParseSpecialOnto)
}

// Recognize case-insensitive 'nan' and 'inf' prefixes during string-to-f64 parsing.
func xaRtEmitF64ParseSpecialOnto(acc any) any {
	return xaAsm(acc, label("rt_f64p_special"), movRr(2, 6), subRr(2, 1), cmpRi(2, 3), jcc("l", "rt_f64p_digits"), movzxRx8(0, 7, 1), orRi(0, 32), cmpRi(0, 105), jcc("e", "rt_f64p_chkinf"), cmpRi(0, 110), jcc("ne", "rt_f64p_digits"), movRr(2, 1), addRi(2, 1), movzxRx8(0, 7, 2), orRi(0, 32), cmpRi(0, 97), jcc("ne", "rt_f64p_digits"), addRi(2, 1), movzxRx8(0, 7, 2), orRi(0, 32), cmpRi(0, 110), jcc("ne", "rt_f64p_digits"), movRi(0, 9221120237041090560), movqXr(0, 0), jmp("rt_f64_box"), label("rt_f64p_chkinf"), movRr(2, 1), addRi(2, 1), movzxRx8(0, 7, 2), orRi(0, 32), cmpRi(0, 110), jcc("ne", "rt_f64p_digits"), addRi(2, 1), movzxRx8(0, 7, 2), orRi(0, 32), cmpRi(0, 102), jcc("ne", "rt_f64p_digits"), movRi(0, 9218868437227405312), movqXr(0, 0), jmp("rt_f64p_apply_sign"), xaRtEmitF64ParseDigitsOnto)
}

// Scan integer and fractional decimal digits into an 18-digit significand (r8) and base-10 exponent (r11).
func xaRtEmitF64ParseDigitsOnto(acc any) any {
	return xaAsm(acc, label("rt_f64p_digits"), movRi(8, 0), movRi(10, 0), movRi(11, 0), label("rt_f64p_int_loop"), cmpRr(1, 6), jcc("ge", "rt_f64p_chk_exp"), movzxRx8(0, 7, 1), subRi(0, 48), cmpRi(0, 9), jcc("a", "rt_f64p_chk_dot"), orRi(9, 4), cmpRi(10, 0), jcc("ne", "rt_f64p_int_add"), cmpRi(0, 0), jcc("e", "rt_f64p_int_nxt"), label("rt_f64p_int_add"), cmpRi(10, 18), jcc("ge", "rt_f64p_int_ovf"), imulRri(8, 8, 10), addRr(8, 0), addRi(10, 1), jmp("rt_f64p_int_nxt"), label("rt_f64p_int_ovf"), addRi(11, 1), label("rt_f64p_int_nxt"), addRi(1, 1), jmp("rt_f64p_int_loop"), label("rt_f64p_chk_dot"), movzxRx8(0, 7, 1), cmpRi(0, 46), jcc("ne", "rt_f64p_chk_exp"), addRi(1, 1), label("rt_f64p_frac_loop"), cmpRr(1, 6), jcc("ge", "rt_f64p_chk_exp"), movzxRx8(0, 7, 1), subRi(0, 48), cmpRi(0, 9), jcc("a", "rt_f64p_chk_exp"), orRi(9, 4), cmpRi(10, 0), jcc("ne", "rt_f64p_frac_add"), cmpRi(0, 0), jcc("ne", "rt_f64p_frac_add"), subRi(11, 1), jmp("rt_f64p_frac_nxt"), label("rt_f64p_frac_add"), cmpRi(10, 18), jcc("ge", "rt_f64p_frac_nxt"), imulRri(8, 8, 10), addRr(8, 0), addRi(10, 1), subRi(11, 1), label("rt_f64p_frac_nxt"), addRi(1, 1), jmp("rt_f64p_frac_loop"), xaRtEmitF64ParseExpOnto)
}

// Record the significand width once, then parse the optional scientific-notation exponent into r11.
func xaRtEmitF64ParseExpOnto(acc any) any {
	return xaAsm(acc, label("rt_f64p_chk_exp"), cmpRi(10, 16), jcc("l", "rt_f64p_width_done"), orRi(9, 2), label("rt_f64p_width_done"), cmpRr(1, 6), jcc("ge", "rt_f64p_build"), movzxRx8(0, 7, 1), cmpRi(0, 101), jcc("e", "rt_f64p_exp_go"), cmpRi(0, 69), jcc("ne", "rt_f64p_build"), label("rt_f64p_exp_go"), addRi(1, 1), movRi(10, 0), movRi(2, 0), cmpRr(1, 6), jcc("ge", "rt_f64p_build"), movzxRx8(0, 7, 1), cmpRi(0, 45), jcc("ne", "rt_f64p_eplus"), movRi(10, 1), addRi(1, 1), jmp("rt_f64p_eloop"), label("rt_f64p_eplus"), cmpRi(0, 43), jcc("ne", "rt_f64p_eloop"), addRi(1, 1), label("rt_f64p_eloop"), cmpRr(1, 6), jcc("ge", "rt_f64p_edone"), movzxRx8(0, 7, 1), subRi(0, 48), cmpRi(0, 9), jcc("a", "rt_f64p_edone"), cmpRi(2, 10000), jcc("l", "rt_f64p_eacc"), orRi(9, 2), jmp("rt_f64p_enxt"), label("rt_f64p_eacc"), imulRri(2, 2, 10), addRr(2, 0), label("rt_f64p_enxt"), addRi(1, 1), jmp("rt_f64p_eloop"), label("rt_f64p_edone"), cmpRi(10, 0), jcc("e", "rt_f64p_eadd"), negR(2), label("rt_f64p_eadd"), addRr(11, 2), xaRtEmitF64ParseBuildOnto)
}

// Convert parsed decimal mantissa/exponent via fast exact double scaling (or route to Eisel-Lemire/bignum slow path) and apply sign.
func xaRtEmitF64ParseBuildOnto(acc any) any {
	return xaAsm(acc, label("rt_f64p_build"), cmpRi(8, 0), jcc("e", "rt_f64p_mzero"), xaRtF64pSlowchk, cvtsi2sdXr(0, 8), cmpRi(11, 0), jcc("e", "rt_f64p_apply_sign"), jcc("l", "rt_f64p_neg_exp"), cmpRi(11, 308), jcc("g", "rt_f64p_ovf_inf"), call("rt_f64_pow10"), mulsdXx(0, 1), jmp("rt_f64p_apply_sign"), label("rt_f64p_ovf_inf"), movRi(0, 9218868437227405312), movqXr(0, 0), jmp("rt_f64p_apply_sign"), label("rt_f64p_neg_exp"), negR(11), cmpRi(11, 343), jcc("g", "rt_f64p_zero"), cmpRi(11, 308), jcc("le", "rt_f64p_ndiv"), movRi(0, 6103021453049119613), movqXr(2, 0), divsdXx(0, 2), subRi(11, 100), label("rt_f64p_ndiv"), call("rt_f64_pow10"), divsdXx(0, 1), jmp("rt_f64p_apply_sign"), label("rt_f64p_mzero"), testRi(9, 4), jcc("ne", "rt_f64p_zero"), andRi(9, -2), label("rt_f64p_zero"), movRi(0, 0), movqXr(0, 0), label("rt_f64p_apply_sign"), testRi(9, 1), jcc("e", "rt_f64p_box_ret"), movqRx(0, 0), movRi(2, -9223372036854775808), xorRr(0, 2), movqXr(0, 0), label("rt_f64p_box_ret"), jmp("rt_f64_box"))
}

// Branch to rt_f64p_slow whenever >15 significant digits or |exponent| > 22 exceeds single-rounding f64 fast-path exactness.
func xaRtF64pSlowchk(acc any) any {
	__th_1 := acc
	__th_2 := xaOp2("test-ri", 9, 2, __th_1)
	__th_3 := xaOp2("jcc", "ne", "rt_f64p_slow", __th_2)
	__th_4 := xaOp2("cmp-ri", 11, 22, __th_3)
	__th_5 := xaOp2("jcc", "g", "rt_f64p_slow", __th_4)
	__th_6 := xaOp2("cmp-ri", 11, -22, __th_5)
	return xaOp2("jcc", "l", "rt_f64p_slow", __th_6)
}

// Normalize and append a literal list of mnemonic-head IR instructions onto a reverse accumulator.
func xaRtEmitInstsOnto(insts any, acc any) any {
	if (insts == nil) {
		return acc
	} else {
		ins := alHead(insts)
		return xaRtEmitInstsOnto(alTail(insts), alCons(alCons(xaOpId(alHead(ins)), alTail(ins)), acc))
	}
}

// Native f64 text conversion (no bignums, bounded work).
//  f64->str / str / print of a number: every fixnum, BigInt and f64 goes through rt_b_f64_to_str, which unboxes the
//  value (non-numbers raise there), prints nan / inf / -inf / 0.0 / -0.0 directly and hands every other finite value to
//  rt_ryu: Ulf Adams' Ryu (shortest round-trip digits, closest to the true value, ties to even) with the 125-bit
//  POW5_SPLIT / POW5_INV_SPLIT tables (rebuilt per use from 26-spaced base entries plus 2-bit corrections, ry_ent), laid out as positional "123.5" / "0.0001" when 1e-4 <= |x| < 1e15 and as
//  "d.ddde+X" / "d.ddde-X" otherwise (an integral value keeps a ".0").
//  (f64 "...") slow path (more than 15 significant digits or |exponent| > 22): rt_el_scan re-reads the text and runs
//  Eisel-Lemire with the same tables (their 125-bit entries widened to 128 bits; answers within 16 ulps of the 128-bit
//  product of a rounding boundary, subnormals and no-digit strings are not trusted). Whatever it cannot decide goes to
//  the exact correctly-rounded bignum parser xa-std-f64-parse (hook xfn___xa_f64_parse).
func xaRtEmitF64ToStrOnto(acc any) any {
	return xaAsm(acc, label("rt_f64p_slow"), leaRm(7, 7, -14), xaRtProWith(3, 224), xaRtEmitInstsOnto(xaRtF64slowInsts()), xaSysEmitGroup("f64-el"), label("rt_f64_to_str_raw"), xaRtProWith(3, 464), call("rt_sandbox_tick"), jmp("rt_f64s_from_xmm0"), label("rt_b_f64_to_str"), xaRtProWith(3, 464), xaRtEmitInstsOnto(xaRtF64sInsts()), xaSysEmitGroup("f64-ryu"))
}

// Emit the compressed 125-bit POW5_SPLIT/POW5_INV_SPLIT base and 2-bit correction tables into .data for Ryu and Eisel-Lemire.
func xaRtEmitRyuDataOnto(acc any) any {
	return xaAsm(acc, align8(), label("rt_ryu_bsp"), xaRtActEmitQuadsOnto(xaRtRyuBspList()), label("rt_ryu_binv"), xaRtActEmitQuadsOnto(xaRtRyuBinvList()), label("rt_ryu_csp"), xaRtActEmitQuadsOnto(xaRtRyuCspList()), label("rt_ryu_cinv"), xaRtActEmitQuadsOnto(xaRtRyuCinvList()))
}

// f64->str entry.
func xaRtF64sInsts() any {
	return []any{[]any{"label", "rt_f64s_main"}, []any{"call", "rt_sandbox_tick"}, []any{"call", "rt_f64_unbox"}, []any{"label", "rt_f64s_from_xmm0"}, []any{"movq-rx", 0, 0}, []any{"mov-rr", 1, 0}, []any{"shr-ri", 1, 63}, []any{"mov-mr", 5, -40, 1}, []any{"mov-ri", 2, 9223372036854775807}, []any{"and-rr", 0, 2}, []any{"mov-ri", 2, 9218868437227405312}, []any{"cmp-rr", 0, 2}, []any{"jcc", "a", "rf_nan"}, []any{"lea-rm", 8, 5, -128}, []any{"mov-rm", 1, 5, -40}, []any{"test-rr", 1, 1}, []any{"jcc", "e", "rf_pos"}, []any{"mov-ri", 2, 45}, []any{"mov-mr8", 8, 0, 2}, []any{"add-ri", 8, 1}, []any{"label", "rf_pos"}, []any{"mov-ri", 2, 9218868437227405312}, []any{"cmp-rr", 0, 2}, []any{"jcc", "e", "rf_inf"}, []any{"test-rr", 0, 0}, []any{"jcc", "e", "rf_zero"}, []any{"mov-rr", 7, 0}, []any{"call", "rt_ryu"}, []any{"label", "rf_fin"}, []any{"lea-rm", 7, 5, -128}, []any{"mov-rr", 6, 8}, []any{"sub-rr", 6, 7}, []any{"call", "rt_str_from_buf"}, []any{"mov-rm", 15, 5, -32}, []any{"mov-rm", 14, 5, -24}, []any{"mov-rm", 3, 5, -16}, []any{"mov-rr", 4, 5}, []any{"pop", 5}, []any{"ret"}, []any{"label", "rf_nan"}, []any{"lea-rm", 8, 5, -128}, []any{"mov-ri", 0, 110}, []any{"mov-mr8", 8, 0, 0}, []any{"mov-ri", 0, 97}, []any{"mov-mr8", 8, 1, 0}, []any{"mov-ri", 0, 110}, []any{"mov-mr8", 8, 2, 0}, []any{"add-ri", 8, 3}, []any{"jmp", "rf_fin"}, []any{"label", "rf_inf"}, []any{"mov-ri", 0, 105}, []any{"mov-mr8", 8, 0, 0}, []any{"mov-ri", 0, 110}, []any{"mov-mr8", 8, 1, 0}, []any{"mov-ri", 0, 102}, []any{"mov-mr8", 8, 2, 0}, []any{"add-ri", 8, 3}, []any{"jmp", "rf_fin"}, []any{"label", "rf_zero"}, []any{"mov-ri", 0, 48}, []any{"mov-mr8", 8, 0, 0}, []any{"mov-ri", 0, 46}, []any{"mov-mr8", 8, 1, 0}, []any{"mov-ri", 0, 48}, []any{"mov-mr8", 8, 2, 0}, []any{"add-ri", 8, 3}, []any{"jmp", "rf_fin"}}
}

// f64 parse slow path.
func xaRtF64slowInsts() any {
	return []any{[]any{"label", "rt_f64p_slow2"}, []any{"mov-mr", 5, -40, 7}, []any{"call", "rt_el_scan"}, []any{"cmp-ri", 0, -1}, []any{"jcc", "e", "rf_slowfb"}, []any{"movq-xr", 0, 0}, []any{"mov-rm", 15, 5, -32}, []any{"mov-rm", 14, 5, -24}, []any{"mov-rm", 3, 5, -16}, []any{"mov-rr", 4, 5}, []any{"pop", 5}, []any{"jmp", "rt_f64_box"}, []any{"label", "rf_slowfb"}, []any{"mov-rm", 7, 5, -40}, []any{"mov-rm", 15, 5, -32}, []any{"mov-rm", 14, 5, -24}, []any{"mov-rm", 3, 5, -16}, []any{"mov-rr", 4, 5}, []any{"pop", 5}, []any{"jmp", "xfn___xa_f64_parse"}}
}

// 26-spaced 125-bit base table entries for POW5_SPLIT (5^i scaled to 125 bits) shared by Ryu and Eisel-Lemire.
func xaRtRyuBspList() any {
	return []any{0, 1152921504606846976, 0, 1490116119384765625, 1032610780636961552, 1925929944387235853, 7910200175544436838, 1244603055572228341, alBigInt("16941905809032713930"), 1608611746708759036, alBigInt("13024893955298202172"), 2079081953128979843, 6607496772837067824, 1343575221513417750, alBigInt("17332926989895652603"), 1736530273035216783, alBigInt("13037379183483547984"), 2244412773384604712, 1605989338741628675, 1450417759929778918, alBigInt("9630225068416591280"), 1874621017369538693, 665883850346957067, 1211445438634777304, alBigInt("14931890668723713708"), 1565756531257009982}
}

// 26-spaced 125-bit base table entries for POW5_INV_SPLIT (ceil(2^(pow5bits(i)+124)/5^i)) for Ryu and Eisel-Lemire.
func xaRtRyuBinvList() any {
	return []any{1, 2305843009213693952, 5955668970331000884, 1784059615882449851, 8982663654677661702, 1380349269358112757, 7286864317269821294, 2135987035920910082, 7005857020398200553, 1652639921975621497, alBigInt("17965325103354776697"), 1278668206209430417, 8928596168509315048, 1978643211784836272, alBigInt("10075671573058298858"), 1530901034580419511, 597001226353042382, 1184477304306571148, 1527430471115325346, 1832889850782397517, alBigInt("12533209867169019542"), 1418129833677084982, 5577825024675947042, 2194449627517475473, alBigInt("11006974540203867551"), 1697873161311732311, alBigInt("10313493231639821582"), 1313665730009899186, alBigInt("12701016819766672773"), 2032799256770390445}
}

// Packed 2-bit per-step rounding correction words used by ry_ent to reconstruct all 326 POW5_SPLIT entries on demand.
func xaRtRyuCspList() any {
	return []any{0, 0, 6442779239488946176, 6220972010396472661, 4635703820235900164, 4922510535042617669, 4611756388334785872, 6149196236022088768, 4617668810500292677, 5854773340573897045, 261}
}

// Packed 2-bit per-step rounding correction words used by ry_ent to reconstruct all 343 POW5_INV_SPLIT entries on demand.
func xaRtRyuCinvList() any {
	return []any{289731507291178324, 18018882724040704, 4689748411610628096, 281767034487892, 4899916674825715712, 6148821228368249936, 4611756388537161044, 286972551626753, 384307163839943697, 4612811919680673024, 84148496}
}

// Emit the complete IEEE-754 f64 runtime subsystem: boxing, unboxing, arithmetic, constructors, Eisel-Lemire, and Ryu formatting.
func xaRtEmitF64OpsOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaRtEmitF64BoxUnboxOnto(__th_1)
	__th_3 := xaRtEmitF64ArithCmpOnto(__th_2)
	__th_4 := xaRtEmitF64CtorOnto(__th_3)
	return xaRtEmitF64ToStrOnto(__th_4)
}

// Generate a tagged-integer range-checked converter (fixnum fast path + BigInt slow path) for packed typed vectors.
func xaRtEmitValToIntRangeOnto(flbl any, slow_lbl any, chk_lbl any, lo any, hi any, msg any, acc any) any {
	return xaAsm(acc, label(flbl), testRi(7, 7), jcc("ne", slow_lbl), movRr(0, 7), sarRi(0, 3), label(chk_lbl), cmpRi(0, lo), jcc("l", alCat(flbl, "_rng")), cmpRi(0, hi), jcc("g", alCat(flbl, "_rng")), ret(), label(alCat(flbl, "_rng")), leaRip(7, msg), jmp("rt_fatal"), label(slow_lbl), movRr(0, 7), andRi(0, 7), cmpRi(0, 6), jcc("e", alCat(flbl, "_rng")), jmp("rt_err_not_num"))
}

// Emits packed f32 conversion, jamming lost integer bits into an odd f64 significand before narrowing.
func xaRtEmitValToF32Onto(acc any) any {
	return xaAsm(acc, label("rt_val_to_f32_bits"), movRr(0, 7), andRi(0, 7), jcc("e", "rt_v2f32_fix"), cmpRi(0, 6), jcc("e", "rt_f32_ub_big"), subRi(4, 8), call("rt_f64_unbox"), addRi(4, 8), label("rt_v2f32_narrow"), cvtsd2ssXx(0, 0), movqRx(0, 0), shlRi(0, 32), shrRi(0, 32), ret(), label("rt_v2f32_fix"), movRr(0, 7), sarRi(0, 3), movRr(1, 0), sarRi(1, 53), cmpRi(1, -1), jcc("l", "rt_v2f32_fix_odd"), cmpRi(1, 0), jcc("g", "rt_v2f32_fix_odd"), cvtsi2sdXr(0, 0), jmp("rt_v2f32_narrow"), label("rt_v2f32_fix_odd"), movRr(1, 0), sarRi(0, 8), testRi(1, 255), jcc("e", "rt_v2f32_fix_scale"), orRi(0, 1), label("rt_v2f32_fix_scale"), shlRi(0, 8), cvtsi2sdXr(0, 0), jmp("rt_v2f32_narrow"))
}

// Emit packed-vector element converters rt_val_to_f32_bits, rt_val_to_i32, and rt_val_to_u8.
func xaRtEmitPvecConvOnto(acc any) any {
	return xaAsm(acc, xaRtEmitValToF32Onto, xaRtEmitValToIntRangeOnto("rt_val_to_i32", "rt_v2i32_slow", "rt_v2i32_chk", -2147483648, 2147483647, "rt_msg_i32_rng"), xaRtEmitValToIntRangeOnto("rt_val_to_u8", "rt_v2u8_slow", "rt_v2u8_chk", 0, 255, "rt_msg_u8_rng"))
}

// Top-level emitter assembling all numeric runtime routines (BigInt, fixnum, fx*, f64, Ryu/Eisel-Lemire, pvec conversions).
func xaRtEmitNumAllOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaRtEmitBigAllocOnto(__th_1)
	__th_3 := xaRtEmitBigNormOnto(__th_2)
	__th_4 := xaRtEmitFixToBigOnto(__th_3)
	__th_5 := xaRtEmitNumCmpOnto(__th_4)
	__th_6 := xaRtEmitBigAddsubAbsOnto(__th_5)
	__th_7 := xaRtEmitNegAddSubOnto(__th_6)
	__th_8 := xaRtEmitMul2Onto(__th_7)
	__th_9 := xaRtEmitDivmodFastOnto(__th_8)
	__th_10 := xaRtEmitVariadicArithOnto(__th_9)
	__th_11 := xaRtEmitNumToStrOnto(__th_10)
	__th_12 := xaRtEmitStrToNumOnto(__th_11)
	__th_13 := xaRtEmitFxOpsOnto(__th_12)
	__th_14 := xaRtEmitF64OpsOnto(__th_13)
	return xaRtEmitPvecConvOnto(__th_14)
}

// Register-contract wrappers for the dynamic boxed-f64 slow paths of the generic numeric helpers.
// rt_cmp preserves rdi/rsi/r8..r11 and xmm0..3 (O1 branch codegen keeps operands in r8..r11); rt_add2/sub2/mul2/div2
// preserve xmm0..3. The raw f64 helpers (rt_f64_unbox2, rt_f64_box, ...) clobber r8/r10/rcx/rdx/xmm0..3, so the
// dynamic entries run them inside a frame that saves and restores exactly the registers the integer paths preserve.
// Spill xmm0..xmm3 into the dynamic f64 wrapper frame so generic numeric calls preserve caller FP registers.
func xaRtFwSaveXmm(buf any) any {
	return xaAsm(buf, movsdMx(5, -40, 0), movsdMx(5, -48, 1), movsdMx(5, -56, 2), movsdMx(5, -64, 3))
}

// Restore caller xmm0..xmm3 from the dynamic f64 wrapper frame before returning.
func xaRtFwRestXmm(buf any) any {
	return xaAsm(buf, movsdXm(0, 5, -40), movsdXm(1, 5, -48), movsdXm(2, 5, -56), movsdXm(3, 5, -64))
}

// Generate an xmm0..3-preserving dynamic f64 arithmetic wrapper around a raw rt_b_f64_* routine.
func xaRtFwArith(lbl any, target any, acc any) any {
	return xaAsm(acc, label(lbl), xaRtProWith(3, 64), xaRtFwSaveXmm, call(target), xaRtFwRestXmm, xaRtEpiOnto)
}

// Emit the register-preserving dynamic f64 wrappers (rt_fw_add/sub/mul/div/cmp) used by generic numeric slow paths.
func xaRtEmitF64WrapOnto(acc any) any {
	return xaAsm(acc, xaRtFwArith("rt_fw_add", "rt_b_f64_add"), xaRtFwArith("rt_fw_sub", "rt_b_f64_sub"), xaRtFwArith("rt_fw_mul", "rt_b_f64_mul"), xaRtFwArith("rt_fw_div", "rt_b_f64_div"), label("rt_fw_cmp"), xaRtProWith(3, 64), xaRtFwSaveXmm, movMr(5, -72, 8), movMr(5, -80, 9), movMr(5, -88, 10), movMr(5, -96, 11), call("rt_cmp_f64"), movRm(8, 5, -72), movRm(9, 5, -80), movRm(10, 5, -88), movRm(11, 5, -96), xaRtFwRestXmm, xaRtEpiOnto, xaRtEmitInitOomOnto)
}

