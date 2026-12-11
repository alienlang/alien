// [Alien pure view (go) | 187 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }
func alEq(a, b any) (eq bool) {
	switch a.(type) {
	case []any, map[any]any:
		return false
	}
	defer func() {
		if recover() != nil {
			eq = false
		}
	}()
	return a == b
}
func alEqual(a, b any) bool { // structural equality
	switch x := a.(type) {
	case []any:
		y, ok := b.([]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for i := range x {
			if !alEqual(x[i], y[i]) {
				return false
			}
		}
		return true
	case map[any]any:
		y, ok := b.(map[any]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for k, v := range x {
			yv, exists := y[k]
			if !exists || !alEqual(v, yv) {
				return false
			}
		}
		return true
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
	default:
		return alEq(a, b)
	}
}
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alAt(v any, i int64) any {
	switch x := v.(type) {
	case string:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []any:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []int64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float32:
		if i < 0 { i += int64(len(x)) }
		return float64(x[i])
	case []int32:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []uint8:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	default:
		return nil
	}
}
func alVecRef(v any, i int64) any { return alAt(v, i) }
func alLen(v any) int64 {
	switch x := v.(type) {
	case string:
		return int64(len(x))
	case []any:
		return int64(len(x))
	case []float64:
		return int64(len(x))
	case []int64:
		return int64(len(x))
	case []float32:
		return int64(len(x))
	case []int32:
		return int64(len(x))
	case []uint8:
		return int64(len(x))
	case map[any]any:
		return int64(len(x))
	case AlPair:
		var n int64
		cur := v
		for p, ok := cur.(AlPair); ok; p, ok = cur.(AlPair) {
			n++
			cur = p.Tail
		}
		if s, ok := cur.([]any); ok {
			n += int64(len(s))
		}
		return n
	default:
		return 0
	}
}
func alSub(s any, i, j int64) any {
	switch x := s.(type) {
	case string:
		return x[i:j]
	case []any:
		return x[i:j]
	default:
		return nil
	}
}
func alStr(x any) string {
	switch v := x.(type) {
	case string:
		return v
	case int64:
		if v == 0 { return "0" }
		neg := v < 0
		var u uint64
		if neg { u = uint64(-v) } else { u = uint64(v) }
		var buf [20]byte
		i := len(buf)
		for u > 0 { i--; buf[i] = byte('0' + u%10); u /= 10 }
		if neg { i--; buf[i] = '-' }
		return string(buf[i:])
	case int:
		return alStr(int64(v))
	case bool:
		if v { return "t" }
		return "nil"
	case nil:
		return "nil"
	default:
		return ""
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}

// Identifies runtime builtins using the variadic ABI (arity = -1) in the function-label table.
func xaAirRtVariadicRtP(nm any) any {
	return (alEqual(nm, "rt_b_vec") ||
		alEqual(nm, "rt_b_list") ||
		alEqual(nm, "rt_b_append") ||
		alEqual(nm, "rt_b_string_append") ||
		alEqual(nm, "rt_b_print") ||
		alEqual(nm, "rt_b_print_err") ||
		alEqual(nm, "rt_b_error") ||
		alEqual(nm, "rt_b_add") ||
		alEqual(nm, "rt_b_sub") ||
		alEqual(nm, "rt_b_mul") ||
		alEqual(nm, "rt_b_funcall") ||
		alEqual(nm, "rt_b_apply") ||
		alEqual(nm, "rt_b_fx_sub_v") ||
		alEqual(nm, "rt_b_map_new") ||
		alEqual(nm, "rt_b_xa_jit_sandbox") ||
		alEqual(nm, "rt_b_xa_jit_sandbox_stats") ||
		alEqual(nm, "rt_b_xa_jit_sandbox_isolated"))
}

// Registers any extra (entry alias ...) labels from a routine's attributes into the label map.
func xaAirRtRegEntryAliases(aliases any, arity any, acc any) any {
	if (aliases == nil) {
		return acc
	} else {
		it := alHead(aliases)
		if (pairp(it) && alEqual(alStr(alHead(it)), "entry")) {
			return xaAirRtRegEntryAliases(alTail(aliases), arity, xaAirRtRegEntryNames(alTail(it), arity, acc))
		} else {
			return xaAirRtRegEntryAliases(alTail(aliases), arity, acc)
		}
	}
}

// Inserts each entry-alias symbol into the (label nil arity) dispatch map.
func xaAirRtRegEntryNames(names any, arity any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		s := alStr(alHead(names))
		return xaAirRtRegEntryNames(alTail(names), arity, xaSbPut(s, []any{s, nil, arity}, acc))
	}
}

// Builds the runtime function-label map (name -> (label nil arity)) from lowered AIR-L functions.
func xaAirRtBuildFnLblLoop(fns any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		fn := alHead(fns)
		nm := xaAirFnName(fn)
		arity := func() any { if alTruthy(xaAirRtVariadicRtP(nm)) { return -1 }; return xaListLen(xaAirFnParams(fn)) }()
		__th_1 := acc
		__th_2 := xaSbPut(nm, []any{nm, nil, arity}, __th_1)
		__th_3 := xaAirRtRegEntryAliases(xaAirFnAttrs(fn), arity, __th_2)
		return xaAirRtBuildFnLblLoop(alTail(fns), __th_3)
	}
}

// Returns the function-label map for the M4a core runtime plus the hand-assembled rt_gc_entry trampoline.
func xaAirRtCoreFnLblMap() any {
	m0 := xaAirRtBuildFnLblLoop(xaAirModFuncs(xaAirRtCoreMod("x86-64")), map[any]any{})
	return xaSbPut("rt_gc_entry", []any{"rt_gc_entry", nil, 0}, m0)
}

// Flattens the static (data ...) forms of core, W1 (num/data/sys), W2 (sb/par), and PAL in merge order: the data
// prefix of `xa-air-rt-full-merged-forms`, built without touching any routine form.
func xaAirRtFullDataForms() any {
	return xaAirRtFullDataFormsPal(xaAirRtPalData())
}

// `xa-air-rt-full-data-forms` over an already computed PAL data list (callers that also index the PAL labels).
func xaAirRtFullDataFormsPal(pal any) any {
	return xaAirRtFlattenData(
		[]any{
			xaAirRtCoreData(),
			xaAirRtW1nData(),
			xaAirRtW1dData(),
			xaAirRtW1sData(),
			xaAirRtW1fData(),
			xaAirRtW1uData(),
			xaAirRtW2sData(),
			xaAirRtW2pData(),
			pal,
		},
		nil,
	)
}

// Assembles and merges all static data and layered routines across core, W1 (num/data/sys), W2 (sb/par), and PAL.
func xaAirRtFullMergedForms() any {
	dlist := xaAirRtFullDataForms()
	routineLists := []any{
		xaAirRtCoreRoutines(),
		xaAirRtW1nRoutines(),
		xaAirRtW1dRoutines(),
		xaAirRtW1sRoutines(),
		xaAirRtW1fRoutines(),
		xaAirRtW1uRoutines(),
		xaAirRtW2sRoutines(),
		xaAirRtW2pRoutines(),
		xaAirRtPalRoutines(),
	}
	routines := xaAirRtMergeRoutineGroups(routineLists, nil)
	return xaAppendFast(dlist, routines)
}

// Adds the arch-specific hand-assembled trampolines (GC, closure call, try/unwind, clone, JIT, longjmp) to a label map.
func xaAirRtAddTrampLbls(m any) any {
	__th_1 := m
	__th_2 := xaSbPut("rt_gc_entry", []any{"rt_gc_entry", nil, 0}, __th_1)
	__th_3 := xaSbPut("rt_call_clo", []any{"rt_call_clo", nil, 3}, __th_2)
	__th_4 := xaSbPut("rt_call_clo_vec", []any{"rt_call_clo_vec", nil, 2}, __th_3)
	__th_5 := xaSbPut("rt_b_xa_try", []any{"rt_b_xa_try", nil, 1}, __th_4)
	__th_6 := xaSbPut("rt_unwind_return", []any{"rt_unwind_return", nil, 1}, __th_5)
	__th_7 := xaSbPut("rt_clone_thread", []any{"rt_clone_thread", nil, 4}, __th_6)
	__th_8 := xaSbPut("rt_jit_invoke_tramp", []any{"rt_jit_invoke_tramp", nil, 7}, __th_7)
	__th_9 := xaSbPut("rt_sb_longjmp", []any{"rt_sb_longjmp", nil, 1}, __th_8)
	__th_10 := xaSbPut("rt_lib_run_init_on_tc", []any{"rt_lib_run_init_on_tc", nil, 1}, __th_9)
	__th_11 := xaSbPut("xa_init_program", []any{"xa_init_program", nil, 0}, __th_10)
	__th_12 := xaSbPut("rt_sha256_blocks_shani", []any{"rt_sha256_blocks_shani", nil, 3}, __th_11)
	__th_13 := xaSbPut("rt_crc32c_hw", []any{"rt_crc32c_hw", nil, 3}, __th_12)
	__th_14 := xaSbPut("rt_x64_detect_avx2_fma", []any{"rt_x64_detect_avx2_fma", nil, 0}, __th_13)
	__th_15 := xaSbPut("rt_aead_hw_probe", []any{"rt_aead_hw_probe", nil, 1}, __th_14)
	__th_16 := xaSbPut("rt_aead_aes128_ecb_hw", []any{"rt_aead_aes128_ecb_hw", nil, 1}, __th_15)
	__th_17 := xaSbPut("rt_aead_aes128_gcm_hw", []any{"rt_aead_aes128_gcm_hw", nil, 1}, __th_16)
	__th_18 := xaSbPut("rt_aead_aes256_gcm_hw", []any{"rt_aead_aes256_gcm_hw", nil, 1}, __th_17)
	__th_19 := xaSbPut("rt_aead_chacha20_avx2", []any{"rt_aead_chacha20_avx2", nil, 1}, __th_18)
	__th_20 := xaSbPut("rt_aead_chacha20_avx512", []any{"rt_aead_chacha20_avx512", nil, 1}, __th_19)
	__th_21 := xaSbPut("rt_aead_aes256_gcm_siv_hw", []any{"rt_aead_aes256_gcm_siv_hw", nil, 1}, __th_20)
	__th_22 := xaSbPut("rt_argon2_fill_block_avx512", []any{"rt_argon2_fill_block_avx512", nil, 4}, __th_21)
	__th_23 := xaSbPut("rt_argon2_fill_block_avx2", []any{"rt_argon2_fill_block_avx2", nil, 4}, __th_22)
	__th_24 := xaSbPut("rt_sha512_hw_probe", []any{"rt_sha512_hw_probe", nil, 1}, __th_23)
	__th_25 := xaSbPut("rt_sha512_blocks_hw", []any{"rt_sha512_blocks_hw", nil, 4}, __th_24)
	__th_26 := xaSbPut("rt_sha512_blocks_avx512", []any{"rt_sha512_blocks_avx512", nil, 4}, __th_25)
	__th_27 := xaSbPut("rt_pqc_hw_probe", []any{"rt_pqc_hw_probe", nil, 1}, __th_26)
	__th_28 := xaSbPut("rt_keccak4x_hw", []any{"rt_keccak4x_hw", nil, 2}, __th_27)
	__th_29 := xaSbPut("rt_keccak1x_hw", []any{"rt_keccak1x_hw", nil, 2}, __th_28)
	__th_30 := xaSbPut("rt_keccak1x_avx512", []any{"rt_keccak1x_avx512", nil, 2}, __th_29)
	__th_31 := xaSbPut("rt_keccak1x_absorb_avx512", []any{"rt_keccak1x_absorb_avx512", nil, 5}, __th_30)
	__th_32 := xaSbPut("rt_pqmul_avx2", []any{"rt_pqmul_avx2", nil, 6}, __th_31)
	__th_33 := xaSbPut("rt_ntt_avx2", []any{"rt_ntt_avx2", nil, 4}, __th_32)
	__th_34 := xaSbPut("rt_ecc_hw_probe", []any{"rt_ecc_hw_probe", nil, 1}, __th_33)
	__th_35 := xaSbPut("rt_fe25519_mul_hw", []any{"rt_fe25519_mul_hw", nil, 3}, __th_34)
	__th_36 := xaSbPut("rt_fe25519_sq_hw", []any{"rt_fe25519_sq_hw", nil, 3}, __th_35)
	__th_37 := xaSbPut("rt_p256_mont_mul_hw", []any{"rt_p256_mont_mul_hw", nil, 3}, __th_36)
	__th_38 := xaSbPut("rt_p256_mont_sq_hw", []any{"rt_p256_mont_sq_hw", nil, 3}, __th_37)
	__th_39 := xaSbPut("rt_fe25519_add_hw", []any{"rt_fe25519_add_hw", nil, 3}, __th_38)
	__th_40 := xaSbPut("rt_fe25519_sub_hw", []any{"rt_fe25519_sub_hw", nil, 3}, __th_39)
	__th_41 := xaSbPut("rt_p256_add_hw", []any{"rt_p256_add_hw", nil, 3}, __th_40)
	__th_42 := xaSbPut("rt_p256_sub_hw", []any{"rt_p256_sub_hw", nil, 3}, __th_41)
	__th_43 := xaSbPut("rt_p256_dbl_hw", []any{"rt_p256_dbl_hw", nil, 2}, __th_42)
	__th_44 := xaSbPut("rt_p256_madd_hw", []any{"rt_p256_madd_hw", nil, 4}, __th_43)
	__th_45 := xaSbPut("rt_fe25519_ed_dbl_hw", []any{"rt_fe25519_ed_dbl_hw", nil, 3}, __th_44)
	__th_46 := xaSbPut("rt_fe25519_ed_add_hw", []any{"rt_fe25519_ed_add_hw", nil, 4}, __th_45)
	__th_47 := xaSbPut("rt_ecc_lookup_hw", []any{"rt_ecc_lookup_hw", nil, 5}, __th_46)
	__th_48 := xaSbPut("rt_modexp_hw_probe", []any{"rt_modexp_hw_probe", nil, 1}, __th_47)
	__th_49 := xaSbPut("rt_mont_mul_hw", []any{"rt_mont_mul_hw", nil, 6}, __th_48)
	__th_50 := xaSbPut("rt_mont_sqr_hw", []any{"rt_mont_sqr_hw", nil, 6}, __th_49)
	__th_51 := xaSbPut("rt_mont_gather_hw", []any{"rt_mont_gather_hw", nil, 4}, __th_50)
	__th_52 := xaSbPut("rt_mont_rmodn_hw", []any{"rt_mont_rmodn_hw", nil, 4}, __th_51)
	__th_53 := xaSbPut("rt_ffi_bmi2_probe", []any{"rt_ffi_bmi2_probe", nil, 1}, __th_52)
	__th_54 := xaSbPut("rt_ffi_leb128_dec_bmi2", []any{"rt_ffi_leb128_dec_bmi2", nil, 5}, __th_53)
	return xaSbPut("rt_ffi_leb128_enc_bmi2", []any{"rt_ffi_leb128_enc_bmi2", nil, 5}, __th_54)
}

// True when `target` uses x86-64 SysV ABI (where hand-assembled AEAD HW leaves are linked in `xa_comp_mod_m4b`).
func xaAirRtTargetX64SysvP(target any) any {
	return alAnd(
		stringp(target),
		func() any {
			return alAnd(
				stringEqAt(target, 0, "x86-64"),
				func() any {
					return (!alTruthy(xaAirRtTargetWindowsP(target)))
				},
			)
		},
	)
}

// True when `target` is a non-Apple, non-Windows AArch64 target whose backend substitutes the hand-written
// AESE/PMULL AEAD leaves (`xa_comp_aead_a64.aln`) for the `a64-aead-hw` stubs.
func xaAirRtTargetA64HwAeadP(target any) any {
	ch := xaAirRtTargetChain(target)
	return ((!(xaAirRtInListP("aarch64", ch) == nil)) &&
		(xaAirRtInListP("windows", ch) == nil) &&
		(!alTruthy(xaAirRtTargetAppleP(target))))
}

// True when `target` (string or target descriptor) uses x86-64 SysV ABI for BMI2 LEB128 HW leaves.
func xaAirRtTargetX64SysvBmi2P(target any) any {
	ch := xaAirRtTargetChain(target)
	return ((!(xaAirRtInListP("x86-64", ch) == nil)) && (xaAirRtInListP("windows", ch) == nil))
}

// Assembles merged runtime forms for a specific target, layering Win32 PAL overrides and non-x64 HW stubs.
func xaAirRtFullMergedFormsFor(target any) any {
	if alTruthy(xaAirRtTargetWindowsP(target)) {
		dataList := []any{
			xaAirRtCoreData(),
			xaAirRtW1nData(),
			xaAirRtW1dData(),
			xaAirRtW1sData(),
			xaAirRtW1fData(),
			xaAirRtW1uData(),
			xaAirRtW2sData(),
			xaAirRtW2pData(),
			xaAirRtPalData(),
			xaAirRtPalWinData(),
		}
		routineLists := []any{
			xaAirRtCoreRoutines(),
			xaAirRtW1nRoutines(),
			xaAirRtW1dRoutines(),
			xaAirRtW1dAeadNonx64Stubs(),
			xaAirRtW1dModexpNonx64Stubs(),
			xaAirRtW1sRoutines(),
			xaAirRtW1fRoutines(),
			xaAirRtW1uRoutines(),
			xaAirRtW2sRoutines(),
			xaAirRtW2pRoutines(),
			xaAirRtPalRoutines(),
			xaAirRtPalFfiBmi2Nonx64Stubs(),
			xaAirRtPalWinRoutines(),
		}
		dlist := xaAirRtFlattenData(dataList, nil)
		routines := xaAirRtMergeRoutineGroups(routineLists, nil)
		return xaAppendFast(dlist, routines)
	} else {
		f0 := xaAirRtFullMergedForms()
		f1 := func() any {
			if alTruthy(xaAirRtTargetX64SysvP(target)) {
				return f0
			} else if alTruthy(xaAirRtTargetA64HwAeadP(target)) {
				return xaAppendFast(xaAppendFast(f0, xaAirRtW1dAeadA64Stubs()), xaAirRtW1dModexpNonx64Stubs())
			} else {
				return xaAppendFast(xaAppendFast(f0, xaAirRtW1dAeadNonx64Stubs()), xaAirRtW1dModexpNonx64Stubs())
			}
		}()
		if alTruthy(xaAirRtTargetX64SysvBmi2P(target)) {
			return f1
		} else {
			return xaAppendFast(f1, xaAirRtPalFfiBmi2Nonx64Stubs())
		}
	}
}

// Lowers the complete merged portable runtime (xa_rt_full) with effect inference for the requested target.
func xaAirRtFullMod(target any) any {
	return xaAirRtLowerMod("xa_rt_full", xaAirRtFullMergedFormsFor(target), target)
}

// Lowers the full runtime without effect fixup and pairs it with its complete function-label map.
func xaAirRtFullModAndLblMap(target any) any {
	rtMod := xaAirRtLowerModOpts("xa_rt_full", xaAirRtFullMergedFormsFor(target), target, nil)
	lblMap := xaAirRtAddTrampLbls(xaAirRtBuildFnLblLoop(xaAirModFuncs(rtMod), map[any]any{}))
	return alCons(rtMod, lblMap)
}

// Builds the function-label map directly from raw routine headers without paying full lowering cost.
func xaAirRtHdrLblLoop(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) && alEqual(xaAirRtKwStr(alHead(f)), "routine")) {
			hdr := xaAirRtParseRoutineHdr(f)
			nm := nth(0, hdr)
			params := nth(1, hdr)
			attrs := nth(3, hdr)
			arity := func() any { if alTruthy(xaAirRtVariadicRtP(nm)) { return -1 }; return xaListLen(params) }()
			__th_1 := acc
			__th_2 := xaSbPut(nm, []any{nm, nil, arity}, __th_1)
			__th_3 := xaAirRtRegEntryAliases(attrs, arity, __th_2)
			return xaAirRtHdrLblLoop(alTail(forms), __th_3)
		} else {
			return xaAirRtHdrLblLoop(alTail(forms), acc)
		}
	}
}

// Returns the complete runtime + trampoline function-label map parsed directly from merged routine headers.
func xaAirRtFullFnLblMap() any {
	return xaAirRtAddTrampLbls(xaAirRtHdrLblLoop(xaAirRtFullMergedForms(), map[any]any{}))
}

// Populates the builtin-closure table mapping rt_clo_* labels to (target-fn-label arity) descriptors.
func xaAirRtBcloAddSpecs(specs any, m any) any {
	if (specs == nil) {
		return m
	} else {
		sp := alHead(specs)
		sfx := nth(0, sp)
		arity := nth(1, sp)
		flbl := func() any { if (alTail(alTail(sp)) == nil) { return alCat("rt_b_", sfx) }; return nth(2, sp) }()
		clbl := alCat("rt_clo_", sfx)
		return xaAirRtBcloAddSpecs(alTail(specs), xaSbPut(clbl, []any{flbl, arity}, m))
	}
}

// First half of the builtin-closure descriptor map (core, collections, strings, packed vectors, concurrency).
// local
func xaAirRtBcloTableA() any {
	m0 := xaAirRtBcloAddSpecs(
		[]any{
			[]any{"cons", 2},
			[]any{"car", 1},
			[]any{"cdr", 1},
			[]any{"cadr", 1},
			[]any{"cddr", 1},
			[]any{"caar", 1},
			[]any{"cdar", 1},
			[]any{"list", -1},
			[]any{"null", 1},
			[]any{"not", 1},
			[]any{"pairp", 1},
			[]any{"symbolp", 1},
			[]any{"stringp", 1},
			[]any{"numberp", 1},
			[]any{"functionp", 1},
			[]any{"eq", 2},
			[]any{"equal", 2},
			[]any{"append", -1},
			[]any{"reverse", 1},
			[]any{"length", 1},
			[]any{"nth", 2},
			[]any{"elt", 2},
			[]any{"assoc", 2},
			[]any{"member", 2},
			[]any{"add", -1},
			[]any{"sub", -1},
			[]any{"mul", -1},
			[]any{"div", 2, "rt_div2"},
			[]any{"mod", 2, "rt_mod2"},
			[]any{"lt", 2},
			[]any{"gt", 2},
			[]any{"le", 2},
			[]any{"ge", 2},
			[]any{"num_eq", 2},
			[]any{"string_length", 1},
			[]any{"string_ref", 2},
			[]any{"substring", 3},
			[]any{"string_append", -1},
			[]any{"string_downcase", 1},
			[]any{"char_code", 1},
			[]any{"string_to_symbol", 1},
			[]any{"symbol_to_string", 1},
			[]any{"string_to_number", 1},
			[]any{"number_to_string", 1},
			[]any{"funcall", -1},
			[]any{"apply", -1},
			[]any{"read_file", 1},
			[]any{"write_file", 2},
			[]any{"write_stdout", 1},
			[]any{"read_line", 0},
			[]any{"cli_args", 0},
			[]any{"format_sexp", 1},
			[]any{"format_program", 1},
			[]any{"parse_lisp", 1},
			[]any{"print", -1},
			[]any{"print_err", -1},
			[]any{"xa_try", 1},
			[]any{"error", -1},
			[]any{"vec", -1},
			[]any{"vec_ref", 2},
			[]any{"vec_set", 3},
			[]any{"vec_len", 1},
			[]any{"vecp", 1},
			[]any{"make_map", 0},
			[]any{"map", -1, "rt_b_map_new"},
			[]any{"map_get", 2},
			[]any{"map_put", 3},
			[]any{"map_has", 2},
			[]any{"map_del", 2},
			[]any{"map_len", 1},
			[]any{"map_keys", 1},
			[]any{"mapp", 1},
			[]any{"bytes_byte", 1},
			[]any{"bytes_u32", 1},
			[]any{"bytes_u64", 1},
			[]any{"bytes_concat", 1},
			[]any{"bytes_patch_u32", 3},
			[]any{"bytes_write_file", 3},
			[]any{"spawn", 2},
			[]any{"self", 0},
			[]any{"pidp", 1},
			[]any{"send", 2},
			[]any{"recv", 0},
			[]any{"recv_timeout", 1},
			[]any{"recv_mbox_raw", 1},
			[]any{"recv_deadline", 1},
			[]any{"recv_stash_put", 1},
			[]any{"recv_stash_take", 0},
			[]any{"monitor", 1},
			[]any{"node_listen", 2},
			[]any{"node_connect", 3},
			[]any{"make_pid", 2},
			[]any{"char_code_at", 2},
			[]any{"string_eq_at", 3},
			[]any{"string_find", 3},
			[]any{"string_join", 2},
			[]any{"xa_jit_call", 3},
			[]any{"xa_jit_sandbox", -1},
			[]any{"fx_add", 2},
			[]any{"fx_sub", -1, "rt_b_fx_sub_v"},
			[]any{"fx_mul", 2},
			[]any{"fx_div", 2},
			[]any{"fx_mod", 2},
			[]any{"fx_lt", 2},
			[]any{"fx_gt", 2},
			[]any{"fx_le", 2},
			[]any{"fx_ge", 2},
			[]any{"fx_eq", 2},
			[]any{"fxand", 2},
			[]any{"fxor", 2},
			[]any{"fxxor", 2},
			[]any{"fxshl", 2},
			[]any{"fxshr", 2},
			[]any{"sys_argv", 0},
			[]any{"sys_stat", 1},
			[]any{"sys_lstat", 1},
			[]any{"sys_readlink", 1},
			[]any{"sys_getcwd", 0},
			[]any{"append_file", 2},
			[]any{"sys_mkdir", 1},
			[]any{"sys_rename", 2},
			[]any{"sys_unlink", 1},
			[]any{"sys_time_ns", 0},
			[]any{"sys_wall_seconds", 0},
			[]any{"sys_readdir", 1},
			[]any{"sys_exec", 2},
			[]any{"proc_spawn", 1},
			[]any{"proc_write", 2},
			[]any{"proc_read_line", 1},
			[]any{"proc_wait", 1},
			[]any{"bytes_u32_at", 2},
			[]any{"bytes_u64_at", 2},
			[]any{"mmap_file", 1},
			[]any{"f64_vec_axpy", 3},
			[]any{"xa_jit_sandbox_stats", -1},
			[]any{"unix_listen", 1},
			[]any{"unix_accept", 1},
			[]any{"unix_connect", 1},
			[]any{"unix_read_line_bounded", 3},
			[]any{"unix_read_line", 1},
			[]any{"unix_write_bounded", 3},
			[]any{"unix_write", 2},
			[]any{"unix_close", 1},
			[]any{"write_elf_raw", 2},
			[]any{"shm_ring_attach", 1},
			[]any{"shm_ring_call", 3},
			[]any{"shm_ring_close", 1},
		},
		map[any]any{},
	)
	return xaAirRtBcloAddSpecs(
		[]any{
			[]any{"bytes_skip_ws", 2},
			[]any{"bytes_scan_atom", 2},
			[]any{"bytes_find_byte", 3},
			[]any{"bytes_find_non_ascii", 2},
			[]any{"bytes_find_html_special", 2},
			[]any{"bytes_find_byte_in", 4},
			[]any{"bytes_find_json_special", 3},
			[]any{"bytes_skip_json_ws", 3},
			[]any{"strbuf_new", 1},
			[]any{"strbufp", 1},
			[]any{"strbuf_len", 1},
			[]any{"strbuf_to_str", 1},
			[]any{"strbuf_clear", 1},
			[]any{"strbuf_push_byte", 2},
			[]any{"strbuf_push_str", 2},
			[]any{"strbuf_push_i64", 2},
			[]any{"strbuf_push_slice", 4},
			[]any{"strbuf_push_backref", 3},
			[]any{"bytes_i64_at", 2},
			[]any{"slice", 3},
			[]any{"slicep", 1},
			[]any{"slice_len", 1},
			[]any{"slice_ref", 2},
			[]any{"slice_to_string", 1},
			[]any{"slice_to_symbol", 1},
			[]any{"slice_eq", 2},
			[]any{"map_from_pairs", 1},
			[]any{"map_merge", 2},
			[]any{"map_fold", 3},
			[]any{"f64_vec_from_list", 1},
			[]any{"f64_vec_len", 1},
			[]any{"f64_vec_ref", 2},
			[]any{"f64_vec_dot", 2},
			[]any{"f64", 1},
			[]any{"f64_to_int", 1},
			[]any{"f64_to_str", 1},
			[]any{"f64p", 1},
			[]any{"f64_add", 2},
			[]any{"f64_sub", 2},
			[]any{"f64_mul", 2},
			[]any{"f64_div", 2},
			[]any{"f64_sqrt", 1},
			[]any{"f64_lt", 2},
			[]any{"f64_gt", 2},
			[]any{"f64_eq", 2},
			[]any{"pmap", 2},
			[]any{"len", 1},
			[]any{"at", 2},
			[]any{"put", 3},
			[]any{"str", 1},
			[]any{"sym", 1},
			[]any{"int", 1},
			[]any{"i64_vecp", 1},
			[]any{"i64_vec_len", 1},
			[]any{"i64_vec_make", 2},
			[]any{"i64_vec_from_list", 1},
			[]any{"i64_vec_ref", 2},
			[]any{"i64_vec_set", 3},
			[]any{"i64_vec_sum", 1},
			[]any{"f64_vec_add", 2},
			[]any{"f64_vec_mul", 2},
			[]any{"f64_vec_scale", 2},
			[]any{"f64_vec_sum", 1},
			[]any{"f64_vec_set", 3},
			[]any{"f32_vec_make", 2},
			[]any{"f32_vec_from_list", 1},
			[]any{"f32_vecp", 1},
			[]any{"f64_vecp", 1},
			[]any{"f32_vec_len", 1},
			[]any{"f32_vec_ref", 2},
			[]any{"f32_vec_set", 3},
			[]any{"f32_vec_dot", 2},
			[]any{"f32_vec_add", 2},
			[]any{"f32_vec_scale", 2},
			[]any{"f32_vec_sum", 1},
			[]any{"i32_vec_make", 2},
			[]any{"i32_vec_from_list", 1},
			[]any{"i32_vecp", 1},
			[]any{"i32_vec_len", 1},
			[]any{"i32_vec_ref", 2},
			[]any{"i32_vec_set", 3},
			[]any{"i32_vec_add", 2},
			[]any{"i32_vec_dot", 2},
			[]any{"i32_vec_sum", 1},
			[]any{"i32_vec_argon2_fill_block", 7},
			[]any{"i32_vec_vp8l_xform", 6},
			[]any{"i32_vec_jpeg_idct8x8", 5},
			[]any{"i64_vec_jpeg_fdct8x8", 7},
			[]any{"u8_vec_make", 2},
			[]any{"u8_vec_from_list", 1},
			[]any{"u8_vecp", 1},
			[]any{"u8_vec_len", 1},
			[]any{"u8_vec_ref", 2},
			[]any{"u8_vec_set", 3},
			[]any{"u8_vec_find", 3},
			[]any{"u8_vec_copy_str", 3},
			[]any{"u8_vec_copy_str_2d", 5},
			[]any{"u8_vec_blit_2d", 8},
			[]any{"u8_vec_u16_at", 2},
			[]any{"u8_vec_u32_at", 2},
			[]any{"u8_vec_u56_at", 2},
			[]any{"u8_vec_set_u16", 3},
			[]any{"u8_vec_set_u32", 3},
			[]any{"u8_vec_set_u56", 3},
			[]any{"u8_vec_copy", 5},
			[]any{"u8_vec_fill", 4},
			[]any{"u8_vec_eq_range", 5},
			[]any{"u8_vec_byte_op", 8},
			[]any{"u8_vec_lut256", 6},
			[]any{"u8_vec_swizzle4", 6},
			[]any{"u8_vec_deinterleave", 7},
			[]any{"u8_vec_interleave", 7},
			[]any{"u8_vec_macc_u8", 8},
			[]any{"u8_vec_resample_h", 8},
			[]any{"u8_vec_resample_v16", 8},
			[]any{"u8_vec_png_unfilter_row", 9},
			[]any{"u8_vec_vp8_lpf", 6},
			[]any{"u8_vec_sum", 1},
			[]any{"pmap_vec", 2},
			[]any{"pfold", 4},
			[]any{"par_run", 1},
			[]any{"future", 1},
			[]any{"force", 1},
			[]any{"futurep", 1},
			[]any{"sha256", 1},
			[]any{"hmac_sha256", 2},
			[]any{"xa_jit_sandbox_isolated", -1},
		},
		m0,
	)
}

// Second half of the builtin-closure descriptor map (FFI, fd/uring, SIMD kernels, crypto, word and vecx builtins).
// local
func xaAirRtBcloTableB(m1 any) any {
	__th_1 := m1
	__th_2 := xaAirRtBcloAddSpecs(
		[]any{
			[]any{"ffi_ptr_add", 2, "rt_ffi_ptr_add"},
			[]any{"ffi_read_bytes", 2, "rt_ffi_read_bytes"},
			[]any{"ffi_write_bytes", 3, "rt_ffi_write_bytes"},
			[]any{"ffi_read_str", 2, "rt_ffi_read_str"},
			[]any{"ffi_read_cstr", 2, "rt_ffi_read_cstr"},
			[]any{"ffi_read_i64", 2, "rt_ffi_read_i64"},
			[]any{"ffi_read_i64_fx", 2, "rt_ffi_read_i64_fx"},
			[]any{"ffi_write_i64", 3, "rt_ffi_write_i64"},
			[]any{"ffi_read_i32", 2, "rt_ffi_read_i32"},
			[]any{"ffi_read_u32", 2, "rt_ffi_read_u32"},
			[]any{"ffi_write_i32", 3, "rt_ffi_write_i32"},
			[]any{"ffi_read_f64", 2, "rt_ffi_read_f64"},
			[]any{"ffi_read_f32", 2, "rt_ffi_read_f32"},
			[]any{"ffi_write_f64", 3, "rt_ffi_write_f64"},
			[]any{"ffi_write_f32", 3, "rt_ffi_write_f32"},
			[]any{"ffi_read_u32_be", 2, "rt_ffi_read_u32_be"},
			[]any{"ffi_write_u32_be", 3, "rt_ffi_write_u32_be"},
			[]any{"ffi_read_u64_be", 2, "rt_ffi_read_u64_be"},
			[]any{"ffi_write_u64_be", 3, "rt_ffi_write_u64_be"},
			[]any{"ffi_read_u8", 2, "rt_ffi_read_u8"},
			[]any{"ffi_write_u8", 3, "rt_ffi_write_u8"},
			[]any{"ffi_memcpy", 3, "rt_ffi_memcpy"},
			[]any{"ffi_memset", 3, "rt_ffi_memset"},
			[]any{"ffi_find_json_special", 3, "rt_ffi_find_json_special"},
			[]any{"ffi_skip_json_ws", 3, "rt_ffi_skip_json_ws"},
			[]any{"ffi_span_eq", 3, "rt_ffi_span_eq"},
			[]any{"ffi_copy_at", 5, "rt_ffi_copy_at"},
			[]any{"ffi_scan_copy_json_str", 6, "rt_ffi_scan_copy_json_str"},
			[]any{"ffi_parse_i64_to", 5, "rt_ffi_parse_i64_to"},
			[]any{"ffi_parse_f64_to", 5, "rt_ffi_parse_f64_to"},
			[]any{"ffi_memeq", 5, "rt_ffi_memeq"},
			[]any{"ffi_read_leb128_to", 5, "rt_ffi_read_leb128_to"},
			[]any{"ffi_read_zigzag_to", 5, "rt_ffi_read_zigzag_to"},
			[]any{"ffi_read_zigzag_array", 5, "rt_ffi_read_zigzag_array"},
			[]any{"ffi_write_leb128", 4, "rt_ffi_write_leb128"},
			[]any{"ffi_write_zigzag", 4, "rt_ffi_write_zigzag"},
			[]any{"ffi_write_zigzag_from", 5, "rt_ffi_write_zigzag_from"},
			[]any{"ffi_write_zigzag_array", 5, "rt_ffi_write_zigzag_array"},
			[]any{"ffi_write_i64_dec", 4, "rt_ffi_write_i64_dec"},
			[]any{"ffi_read_f64_vec", 2, "rt_ffi_read_f64_vec"},
			[]any{"ffi_read_f64_vec_into", 3, "rt_ffi_read_f64_vec_into"},
			[]any{"ffi_write_f64_vec", 3, "rt_ffi_write_f64_vec"},
			[]any{"ffi_read_i64_vec", 2, "rt_ffi_read_i64_vec"},
			[]any{"ffi_write_i64_vec", 3, "rt_ffi_write_i64_vec"},
			[]any{"ffi_f64_dot_ptr", 3, "rt_ffi_f64_dot_ptr"},
			[]any{"ffi_f64_dot_norm_ptr", 3, "rt_ffi_f64_dot_norm_ptr"},
			[]any{"ffi_alloc_buf", 1, "rt_ffi_alloc_buf"},
			[]any{"ffi_free_buf", 2, "rt_ffi_free_buf"},
			[]any{"ffi_state_get", 0, "rt_ffi_state_get"},
			[]any{"ffi_state_set", 1, "rt_ffi_state_set"},
			[]any{"ffi_handle_new", 1, "rt_ffi_handle_new"},
			[]any{"ffi_handle_get", 1, "rt_ffi_handle_get"},
			[]any{"ffi_handle_set", 2, "rt_ffi_handle_set"},
			[]any{"ffi_handle_take", 1, "rt_ffi_handle_take"},
			[]any{"ffi_handle_put", 2, "rt_ffi_handle_put"},
			[]any{"ffi_handle_poison", 1, "rt_ffi_handle_poison"},
			[]any{"ffi_handle_free", 1, "rt_ffi_handle_free"},
			[]any{"ffi_handle_valid_p", 1, "rt_ffi_handle_valid_p"},
			[]any{"ffi_ext_bytes_wrap", 1, "rt_ffi_ext_bytes_wrap"},
			[]any{"ext_bytes_p", 1, "rt_ext_bytes_p"},
			[]any{"ext_bytes_from_str", 1, "rt_ext_bytes_from_str"},
			[]any{"ext_bytes_len", 1, "rt_ext_bytes_len"},
			[]any{"ext_bytes_u8_at", 2, "rt_ext_bytes_u8_at"},
			[]any{"ext_bytes_u16_at", 2, "rt_ext_bytes_u16_at"},
			[]any{"ext_bytes_u32_at", 2, "rt_ext_bytes_u32_at"},
			[]any{"ext_bytes_i64_at", 2, "rt_ext_bytes_i64_at"},
			[]any{"ext_bytes_u64_at", 2, "rt_ext_bytes_u64_at"},
			[]any{"ext_bytes_slice", 3, "rt_ext_bytes_slice"},
			[]any{"ext_bytes_to_str", 3, "rt_ext_bytes_to_str"},
			[]any{"ext_bytes_crc32c", 4, "rt_ext_bytes_crc32c"},
			[]any{"ext_bytes_eq", 2, "rt_ext_bytes_eq"},
			[]any{"ext_bytes_eq_str_at", 3, "rt_ext_bytes_eq_str_at"},
			[]any{"ext_bytes_cmp_str_range", 4, "rt_ext_bytes_cmp_str_range"},
			[]any{"ext_bytes_f32_dot_at", 4, "rt_ext_bytes_f32_dot_at"},
			[]any{"ext_bytes_f32_l2_at", 4, "rt_ext_bytes_f32_l2_at"},
			[]any{"ffi_secret_alloc", 1, "rt_ffi_secret_alloc"},
			[]any{"ffi_zeroize", 2, "rt_ffi_zeroize"},
			[]any{"sys_fd_read_ptr", 3},
			[]any{"sys_fd_read_exact_ptr", 3},
			[]any{"sys_fd_write_ptr", 3},
			[]any{"sys_fd_read_bytes", 2},
			[]any{"sys_fd_write_bytes", 4},
		},
		__th_1,
	)
	__th_3 := xaAirRtBcloAddSpecs(
		[]any{
			[]any{"fd_open", 3},
			[]any{"fd_close", 1},
			[]any{"fd_size", 1},
			[]any{"fd_pread", 3},
			[]any{"fd_pwrite", 3},
			[]any{"fd_write_append", 2},
			[]any{"fd_pread_u8", 3},
			[]any{"fd_pwrite_u8", 5},
			[]any{"fd_fdatasync", 1},
			[]any{"fd_ftruncate", 2},
			[]any{"fd_fallocate", 3},
			[]any{"fd_fallocate_keep_size", 3},
			[]any{"fd_pwrite_u8_slice", 5, "rt_b_fd_pwrite_u8"},
			[]any{"crc32c_u8_vec", 4},
			[]any{"crc32c_str", 4},
			[]any{"crc32_ieee_u8_vec", 4},
			[]any{"crc32_ieee_str", 4},
			[]any{"adler32_update", 4},
			[]any{"adler32_combine", 3},
			[]any{"fd_fsync_dir", 1},
			[]any{"fd_flock", 2},
			[]any{"fd_mmap_ro", 3},
			[]any{"fd_munmap", 1},
			[]any{"fd_mmap_len", 1},
			[]any{"fd_mmap_read_u8", 3},
			[]any{"fd_mmap_read_i64", 2},
			[]any{"fd_mmap_read_i64_vec", 3},
			[]any{"fd_mmap_read_f64_vec", 3},
			[]any{"fd_mmap_read_i32_vec", 3},
			[]any{"fd_mmap_read_f32_vec", 3},
			[]any{"bytes_crc32c", 3},
			[]any{"bytes_to_i64_vec", 3},
			[]any{"bytes_to_f64_vec", 3},
			[]any{"bytes_to_i32_vec", 3},
			[]any{"bytes_to_f32_vec", 3},
			[]any{"bytes_from_tvec", 3},
			[]any{"i32_vec_filter_range", 5},
			[]any{"f64_vec_filter_sel", 5},
			[]any{"i32_vec_hist", 4},
			[]any{"f64_vec_scatter_add", 5},
			[]any{"i64_vec_radix_part8", 4},
			[]any{"i32_vec_pack_cond", 7},
			[]any{"i64_vec_count_distinct_sel", 2},
			[]any{"i64_vec_hash_sum", 4},
			[]any{"f64_vec_mul_add1", 3},
			[]any{"f64_vec_scatter_add2", 6},
			[]any{"i32_vec_filter_sel", 4},
			[]any{"f64_vec_dot_sel", 3},
			[]any{"i32_vec_mask_range", 5},
			[]any{"f64_vec_mask_filter", 6},
			[]any{"f64_vec_mask_dot", 4},
			[]any{"f32_vec_dot_batch", 8},
			[]any{"f32_vec_dot_rows", 7},
			[]any{"f32_vec_dot_at", 5},
			[]any{"ext_bytes_f32_dot_batch", 9},
			[]any{"f64_beam_reset", 4},
			[]any{"f64_beam_merge", 7},
			[]any{"f64_beam_pop", 2},
			[]any{"f64_beam_sort", 3},
			[]any{"f32_vec_rng_select", 10},
			[]any{"f32_beam_step", 10},
			[]any{"f32_beam_search", 10},
			[]any{"u8_vec_hamming_rows", 6},
			[]any{"u8_vec_adc_rows", 6},
			[]any{"uring_probe", 0},
			[]any{"uring_batch_pwrite_sync", 4},
			[]any{"uring_batch_pread_u8", 3},
			[]any{"uring_open", 1},
			[]any{"uring_close", 1},
			[]any{"uring_ring_pwrite_sync", 5},
			[]any{"uring_ring_pread_u8", 4},
		},
		__th_2,
	)
	__th_4 := xaAirRtBcloAddSpecs(
		[]any{
			[]any{"bytes_u16_at", 2},
			[]any{"bytes_u56_at", 2},
			[]any{"bytes_u16be_at", 2},
			[]any{"bytes_u32be_at", 2},
			[]any{"fxmulhi", 2},
			[]any{"strbuf_push_u16", 2},
			[]any{"strbuf_push_u32", 2},
			[]any{"strbuf_push_u56", 2},
			[]any{"strbuf_push_u64", 2},
			[]any{"bytes_f64_at", 2},
			[]any{"bytes_f32_at", 2},
			[]any{"bytes_f64be_at", 2},
			[]any{"f64_vec_make", 2},
			[]any{"vec_make", 2},
			[]any{"bytes_ascii_upcase", 1},
			[]any{"bytes_ascii_downcase", 1},
			[]any{"bytes_xxh32", 4},
			[]any{"bytes_xxh64", 4},
			[]any{"bytes_xxh64_low", 4},
			[]any{"bytes_aes128_ecb_block", 2},
			[]any{"bytes_aes128_gcm_seal", 4},
			[]any{"bytes_aes128_gcm_open", 4},
			[]any{"bytes_aes256_gcm_seal", 4},
			[]any{"bytes_aes256_gcm_open", 4},
			[]any{"bytes_aes128_gcm_seal_iv", 4},
			[]any{"bytes_aes128_gcm_open_iv", 4},
			[]any{"bytes_aes256_gcm_seal_iv", 4},
			[]any{"bytes_aes256_gcm_open_iv", 4},
			[]any{"bytes_chacha20_poly1305_seal", 4},
			[]any{"bytes_chacha20_poly1305_open", 4},
			[]any{"secret_slot_aead_seal_into", 7},
			[]any{"secret_slot_aead_open_into", 7},
			[]any{"bytes_sha512", 1},
			[]any{"bytes_sha384", 1},
			[]any{"bytes_sha1", 1},
			[]any{"bytes_hmac_sha1", 2},
			[]any{"bytes_hmac_sha256_init", 1},
			[]any{"bytes_hmac_sha256_mac", 2},
			[]any{"bytes_blake2b", 3},
			[]any{"bytes_blake2b_param", 5},
			[]any{"bytes_modexp_ct", 3},
			[]any{"bytes_keccak_f1600", 1},
			[]any{"bytes_keccak_absorb", 3},
			[]any{"bytes_keccak_sponge", 4},
			[]any{"i64_vec_ntt", 4},
			[]any{"bytes_keccak_f1600_4x", 1},
			[]any{"bytes_keccak_xof4x", 4},
			[]any{"i64_vec_pqmul", 4},
			[]any{"i64_vec_ecc", 4},
			[]any{"strbuf_push_f64", 2},
			[]any{"strbuf_push_f32", 2},
			[]any{"f64_to_bits", 1},
			[]any{"bits_to_f64", 1},
			[]any{"i64_popcnt", 1},
			[]any{"i64_ctz", 1},
			[]any{"i64_clz", 1},
			[]any{"f64_fma", 3},
			[]any{"f32_fma", 3},
			[]any{"f16_bits_to_f32", 1},
			[]any{"f32_to_f16_bits", 1},
			[]any{"vecx_append", 2},
			[]any{"vecx_push", 2},
			[]any{"vecx_sub", 3},
			[]any{"vecx_take", 2},
			[]any{"vecx_drop", 2},
			[]any{"vecx_tail", 1},
		},
		__th_3,
	)
	return xaAirRtBcloAddSpecs(xaWordU64BcloSpecs(), __th_4)
}

// Returns the complete map of first-class builtin closure descriptors (rt_clo_*) emitted on demand.
func xaAirRtBcloTable() any {
	return xaAirRtBcloTableB(xaAirRtBcloTableA())
}

// Proven result kind of the f32 gather-dot, f64 beam, beam-step and diversity-selection runtime builtins (copying
// and in-place forms), else nil.
func xaAirRtSimdFact(rtn any) any {
	if (alEqual(rtn, "rt_b_f32_vec_dot_at") ||
		alEqual(rtn, "rt_ext_bytes_f32_dot_at") ||
		alEqual(rtn, "rt_ext_bytes_f32_l2_at")) {
		return []any{"kind", "f64"}
	} else if (alEqual(rtn, "rt_b_f32_vec_rng_select") || alEqual(rtn, "rt_fbip_f32_vec_rng_select")) {
		return []any{"kind", "i32-vec"}
	} else if (alEqual(rtn, "rt_b_f32_vec_dot_batch") ||
		alEqual(rtn, "rt_fbip_f32_vec_dot_batch") ||
		alEqual(rtn, "rt_b_ext_bytes_f32_dot_batch") ||
		alEqual(rtn, "rt_fbip_ext_bytes_f32_dot_batch") ||
		alEqual(rtn, "rt_b_f32_vec_dot_rows") ||
		alEqual(rtn, "rt_fbip_f32_vec_dot_rows") ||
		alTruthy(stringEqAt(rtn, 0, "rt_b_f64_beam_")) ||
		alTruthy(stringEqAt(rtn, 0, "rt_fbip_f64_beam_")) ||
		alEqual(rtn, "rt_b_f32_beam_step") ||
		alEqual(rtn, "rt_fbip_f32_beam_step") ||
		alEqual(rtn, "rt_b_f32_beam_search") ||
		alEqual(rtn, "rt_fbip_f32_beam_search") ||
		alEqual(rtn, "rt_b_u8_vec_hamming_rows") ||
		alEqual(rtn, "rt_fbip_u8_vec_hamming_rows") ||
		alEqual(rtn, "rt_b_u8_vec_adc_rows") ||
		alEqual(rtn, "rt_fbip_u8_vec_adc_rows")) {
		return []any{"kind", "f64-vec"}
	} else {
		return nil
	}
}

// Checks whether a string label is a fresh rt_clo_* entry in tbl (rejecting non-'r' prefixes before hashing).
func xaAirRtNewBcloP(lbl any, tbl any, seen any) any {
	return alAnd(
		(alLen(lbl) >= 7),
		func() any {
			return alAnd(
				(alAt(lbl, 0) == 114),
				func() any {
					return alAnd(
						stringEqAt(lbl, 0, "rt_clo_"),
						func() any {
							return alAnd(xaSbHasP(lbl, tbl), func() any { return (!(alTruthy(xaSbHasP(lbl, seen)))) })
						},
					)
				},
			)
		},
	)
}

// Records a referenced builtin closure label once if present in the builtin-closure table. Every table key
// starts with "rt_clo_", so a non-allocating prefix test rejects all other strings before any hashing.
func xaAirRtAddBclo(lbl any, tbl any, seen any, acc any) any {
	if (stringp(lbl) && alTruthy(xaAirRtNewBcloP(lbl, tbl, seen))) {
		return alCons(xaSbPut(lbl, true, seen), alCons(lbl, acc))
	} else {
		return alCons(seen, acc)
	}
}

// Resolves a __xa_b_* or builtin name from h.clo.new to its canonical rt_clo_* label.
func xaAirRtResolveCloLbl(cname any) any {
	subnm := func() any { if ((alLen(cname) >= 7) && alEqual(alSub(cname, 0, 7), "__xa_b_")) { return alSub(cname, 7, alLen(cname)) }; return cname }()
	bi := xaBuiltinInfo(subnm)
	if (!(bi == nil)) {
		return nth(2, bi)
	} else {
		return cname
	}
}

// Pushes vector elements onto an iterative scan stack for S-expression builtin-closure discovery.
func xaAirRtPushVecElems(v any, i any, n any, stk any) any {
	if (i >= n) {
		return stk
	} else {
		return xaAirRtPushVecElems(v, alWrap((i + 1)), n, alCons(alAt(v, i), stk))
	}
}

// Fast-rejects the common AIR operand tag symbols so symbol-to-string is never called on them during scanning.
func xaAirRtAirTagSymP(x any) any {
	return (alEq(x, alSym("var")) ||
		alEq(x, alSym("imm-i")) ||
		alEq(x, alSym("imm-sym")) ||
		alEq(x, alSym("imm-f")) ||
		alEq(x, alSym("imm-b")) ||
		alEq(x, alSym("type")) ||
		alEq(x, alSym("blk")))
}

// Walks a list spine and deferred work stack without allocating cons cells for list traversal or 2-element AIR
// operands, preserving exact left-to-right pair order and right-to-left vector element order with compact code.
func xaAirRtScanListBclos(xs any, stk any, tbl any, seen any, acc any) any {
	if (xs == nil) {
		if (stk == nil) {
			return alCons(seen, acc)
		} else {
			return xaAirRtScanListBclos(alHead(stk), alTail(stk), tbl, seen, acc)
		}
	} else if pairp(xs) {
		hd := alHead(xs)
		tl := alTail(xs)
		if pairp(hd) {
			h1 := alHead(hd)
			h2 := alTail(hd)
			if (pairp(h2) && (alTail(h2) == nil) && symbolp(h1) && alTruthy(xaAirRtAirTagSymP(h1))) {
				v := alHead(h2)
				if stringp(v) {
					if alTruthy(xaAirRtNewBcloP(v, tbl, seen)) {
						return xaAirRtScanListBclos(tl, stk, tbl, xaSbPut(v, true, seen), alCons(v, acc))
					} else {
						return xaAirRtScanListBclos(tl, stk, tbl, seen, acc)
					}
				} else if (numberp(v) || (v == nil) || f64p(v)) {
					return xaAirRtScanListBclos(tl, stk, tbl, seen, acc)
				} else {
					return xaAirRtScanListBclos(
						h2,
						func() any { if (tl == nil) { return stk }; return alCons(tl, stk) }(),
						tbl,
						seen,
						acc,
					)
				}
			} else {
				return xaAirRtScanListBclos(
					hd,
					func() any { if (tl == nil) { return stk }; return alCons(tl, stk) }(),
					tbl,
					seen,
					acc,
				)
			}
		} else if stringp(hd) {
			if alTruthy(xaAirRtNewBcloP(hd, tbl, seen)) {
				return xaAirRtScanListBclos(tl, stk, tbl, xaSbPut(hd, true, seen), alCons(hd, acc))
			} else {
				return xaAirRtScanListBclos(tl, stk, tbl, seen, acc)
			}
		} else if symbolp(hd) {
			if alTruthy(xaAirRtAirTagSymP(hd)) {
				return xaAirRtScanListBclos(tl, stk, tbl, seen, acc)
			} else {
				s := alStr(hd)
				if alTruthy(xaAirRtNewBcloP(s, tbl, seen)) {
					return xaAirRtScanListBclos(tl, stk, tbl, xaSbPut(s, true, seen), alCons(s, acc))
				} else {
					return xaAirRtScanListBclos(tl, stk, tbl, seen, acc)
				}
			}
		} else if vecp(hd) {
			return xaAirRtScanListBclos(
				xaAirRtPushVecElems(hd, 0, alLen(hd), nil),
				func() any { if (tl == nil) { return stk }; return alCons(tl, stk) }(),
				tbl,
				seen,
				acc,
			)
		} else {
			return xaAirRtScanListBclos(tl, stk, tbl, seen, acc)
		}
	} else if (stringp(xs) || symbolp(xs) || vecp(xs)) {
		return xaAirRtScanListBclos([]any{xs}, stk, tbl, seen, acc)
	} else {
		return xaAirRtScanListBclos(nil, stk, tbl, seen, acc)
	}
}

// Iteratively walks AIR/compiler data structures to find all referenced rt_clo_* builtin closure labels.
func xaAirRtScanSexpBclos(stk any, tbl any, seen any, acc any) any {
	return xaAirRtScanListBclos(stk, nil, tbl, seen, acc)
}

// Scans one block's instructions (including h.clo.new callees) for referenced builtin closure labels.
func xaAirRtCollectInstsBclos(insts any, i any, n any, tbl any, seen any, acc any) any {
	if (i >= n) {
		return alCons(seen, acc)
	} else {
		ins := xaAirVInstAt(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		args := xaAirInstArgs(ins)
		if ((alLen(op) == 9) && alEqual(op, "h.clo.new")) {
			lbl := xaAirRtResolveCloLbl(xaAirVCalleeName(args))
			res1 := func() any { if (stringp(lbl) && alTruthy(xaAirRtNewBcloP(lbl, tbl, seen))) { return xaAirRtScanListBclos(args, nil, tbl, xaSbPut(lbl, true, seen), alCons(lbl, acc)) }; return xaAirRtScanListBclos(args, nil, tbl, seen, acc) }()
			return xaAirRtCollectInstsBclos(insts, alWrap((i + 1)), n, tbl, alHead(res1), alTail(res1))
		} else {
			res1 := xaAirRtScanListBclos(args, nil, tbl, seen, acc)
			return xaAirRtCollectInstsBclos(insts, alWrap((i + 1)), n, tbl, alHead(res1), alTail(res1))
		}
	}
}

// Scans all basic blocks and terminators of a function for referenced builtin closure labels.
func xaAirRtCollectBlksBclos(blks any, b any, nb any, tbl any, seen any, acc any) any {
	if (b >= nb) {
		return alCons(seen, acc)
	} else {
		blk := xaAirVBlkAt(blks, b)
		insts := xaAirBlkInsts(blk)
		r0 := xaAirRtCollectInstsBclos(insts, 0, xaAirVNinsts(insts), tbl, seen, acc)
		tm := xaAirBlkTerm(blk)
		r1 := func() any { if (tm == nil) { return r0 }; return xaAirRtScanSexpBclos(xaAirTermArgs(tm), tbl, alHead(r0), alTail(r0)) }()
		return xaAirRtCollectBlksBclos(blks, alWrap((b + 1)), nb, tbl, alHead(r1), alTail(r1))
	}
}

// Scans all functions in a lowered module for referenced builtin closure labels.
func xaAirRtCollectFnsBclos(fns any, tbl any, seen any, acc any) any {
	if (fns == nil) {
		return alCons(seen, acc)
	} else {
		blks := xaAirFnBlocks(alHead(fns))
		r := xaAirRtCollectBlksBclos(blks, 0, xaAirVNblks(blks), tbl, seen, acc)
		return xaAirRtCollectFnsBclos(alTail(fns), tbl, alHead(r), alTail(r))
	}
}

// Collects the deduplicated list of rt_clo_* builtin closures needed across lowered AIR and compiler data/quotes.
func xaAirRtCollectBcloRefs(lmod any, cmod any) any {
	tbl := xaAirRtBcloTable()
	r0 := func() any { if (lmod == nil) { return alCons(map[any]any{}, nil) }; return xaAirRtCollectFnsBclos(xaAirModFuncs(lmod), tbl, map[any]any{}, nil) }()
	r1 := func() any { if (lmod == nil) { return r0 }; return xaAirRtScanSexpBclos(xaAirModData(lmod), tbl, alHead(r0), alTail(r0)) }()
	r2 := func() any { if (cmod == nil) { return r1 }; return xaAirRtScanSexpBclos(xaCmodXcmdata(cmod), tbl, alHead(r1), alTail(r1)) }()
	r3 := func() any { if (cmod == nil) { return r2 }; return xaAirRtScanSexpBclos(xaCmodXcmquos(cmod), tbl, alHead(r2), alTail(r2)) }()
	return reverse(alTail(r3))
}

// Maps an AIR trap kind string (type, bounds, div0, fuel, stack, etc.) to its runtime trap routine label.
func xaAirRtTrapLabel(kind any) any {
	if alEqual(kind, "type") {
		return "rt_err_type"
	} else if alEqual(kind, "pair") {
		return "rt_err_pair"
	} else if alEqual(kind, "int") {
		return "rt_err_not_num"
	} else if alEqual(kind, "i64") {
		return "rt_err_i64_val"
	} else if alEqual(kind, "bounds") {
		return "rt_prim_oob"
	} else if alEqual(kind, "div0") {
		return "rt_div_zero"
	} else if alEqual(kind, "arity") {
		return "rt_err_arity"
	} else if alEqual(kind, "overflow") {
		return "rt_err_i64raw_ovf"
	} else if alEqual(kind, "cap") {
		return "rt_sb_cap_err"
	} else if alEqual(kind, "stack") {
		return "rt_sb_stack_err"
	} else if alEqual(kind, "fuel") {
		return "rt_sandbox_fuel_err"
	} else if alEqual(kind, "oom") {
		return "rt_gc_oom"
	} else {
		return "rt_err_type"
	}
}

// Adds both the underlying builtin function and rt_clo_* label referenced by an h.clo.new callee.
func xaAirRtShakeAddCloRef(cname any, acc any) any {
	subnm := func() any { if ((alLen(cname) >= 7) && alEqual(alSub(cname, 0, 7), "__xa_b_")) { return alSub(cname, 7, alLen(cname)) }; return cname }()
	bi := xaBuiltinInfo(subnm)
	if (bi == nil) {
		return alCons(cname, acc)
	} else {
		return alCons(nth(1, bi), alCons(nth(2, bi), acc))
	}
}

// Select the exact software fallback by opcode, floating-point lane type and lane count.
// Scalar operations use one lane; integer vectors and preconditioned 32-byte FMA need no helper.
func xaAirFpxSoftHelper(op any, lane any, lanes any) any {
	if alEqual(op, "l.f16.widen") {
		return "rt_f16_to_f32"
	} else if alEqual(op, "l.f16.narrow") {
		return "rt_f32_to_f16"
	} else if alEqual(op, "v.f16.widen") {
		return "rt_f16_widen_v"
	} else if alEqual(op, "v.f16.narrow") {
		return "rt_f16_narrow_v"
	} else if alEqual(op, "l.fma") {
		if alEqual(lane, "f32") {
			return "rt_fma_soft_f32"
		} else {
			return "rt_fma_soft_f64"
		}
	} else if alEqual(op, "l.fmsub") {
		if alEqual(lane, "f32") {
			return "rt_fmsub_soft_f32"
		} else {
			return "rt_fmsub_soft_f64"
		}
	} else if alEqual(op, "v.fma") {
		if alEqual(lane, "f32") {
			if alEqual(lanes, 4) {
				return "rt_fma_soft_v4f32"
			} else if alEqual(lanes, 8) {
				return nil
			} else {
				return "rt_fma_soft_f32"
			}
		} else if alEqual(lane, "f64") {
			if alEqual(lanes, 2) {
				return "rt_fma_soft_v2f64"
			} else if alEqual(lanes, 4) {
				return nil
			} else {
				return "rt_fma_soft_f64"
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Extracts extra subtype roots from inline `l.alloc`/`l.alloc.fill` header subtags so closed-world shaking
// never misses heap-allocated floats, raw structs, slices, maps, or typed vectors created without a runtime call.
// local
func xaAirRtShakeAllocRefs(args any, acc any) any {
	h := func() any { if (pairp(args) && pairp(alTail(args))) { return nth(1, args) }; return nil }()
	if (pairp(h) && alEq(xaAirVOpTag(h), alSym("imm-i")) && numberp(xaAirVOpArg1(h))) {
		sub := (xaAirVOpArg1(h) & 248)
		__xar_case_k := sub
		switch __xar_case_k {
		case 216:
			return alCons("rt_f64_box", acc)
		case 120:
			return alCons("rt_f64_box", alCons("rt_w1d_raws_at", acc))
		case 152:
			return alCons("rt_w1d_raws_at", acc)
		case 56:
			return alCons("rt_b_f64_vec_len", acc)
		case 88:
			return alCons("rt_b_f32_vec_len", acc)
		case 136:
			return alCons("rt_b_i64_vec_len", acc)
		case 184:
			return alCons("rt_b_i32_vec_len", acc)
		case 248:
			return alCons("rt_b_u8_vec_len", acc)
		case 200:
			return alCons("rt_b_slice_ref", acc)
		case 168:
			return alCons("rt_w1d_hnode_eq", acc)
		default:
			return acc
		}
	} else {
		return alCons("rt_f64_box", alCons("rt_w1d_raws_at", alCons("rt_b_f64_vec_len", alCons("rt_b_f32_vec_len", alCons("rt_b_i64_vec_len", alCons("rt_b_i32_vec_len", alCons("rt_b_u8_vec_len", alCons("rt_b_slice_ref", alCons("rt_w1d_hnode_eq", acc)))))))))
	}
}

// Extracts all direct and implicit runtime routine dependencies from one lowered AIR instruction for tree shaking.
func xaAirRtShakeFnRefsInst(ins any, acc any) any {
	op0 := xaAirInstOp(ins)
	op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
	args := xaAirInstArgs(ins)
	if (alEqual(op, "call") || alEqual(op, "call.u") || alEqual(op, "call.rt")) {
		return alCons(xaAirVCalleeName(args), acc)
	} else if alEqual(op, "l.sym.addr") {
		return alCons(func() any {
			a0 := xaAirVOpArg1(nth(0, args))
			if stringp(a0) {
				return a0
			} else {
				return alStr(a0)
			}
		}(), acc)
	} else if alEqual(op, "h.clo.new") {
		acc1 := func() any { if (xaListLen(args) > 1) { return alCons("rt_alloc_clo", acc) }; return acc }()
		return xaAirRtShakeAddCloRef(xaAirVCalleeName(args), acc1)
	} else if (alEqual(op, "h.const") || alEqual(op, "l.const")) {
		if pairp(args) {
			tg := xaAirVOpTag(alHead(args))
			v := xaAirVOpArg1(alHead(args))
			if alEq(tg, alSym("imm-sym")) {
				s := func() any { if stringp(v) { return v }; return alStr(v) }()
				if (alEqual(s, "t") || alEqual(s, "nil") || alTruthy(stringEqAt(s, 0, "rt_"))) {
					return alCons(s, acc)
				} else {
					return alCons("rt_intern_buf", alCons(s, acc))
				}
			} else if alEq(tg, alSym("imm-f")) {
				return alCons("rt_f64_box", acc)
			} else if (alEq(tg, alSym("imm-i")) &&
				numberp(v) &&
				(!f64p(v)) &&
				(!alTruthy(xaAirRtFixnumFitsP(v))) &&
				(alEqual(op, "h.const") ||
					alTruthy(func() any {
						ds := xaAirInstDsts(ins)
						return (pairp(ds) && alEqual(nth(1, alHead(ds)), "val"))
					}()))) {
				return alCons("rt_cstr_to_num", acc)
			} else if alEq(tg, alSym("imm-data")) {
				ds := func() any { if stringp(v) { return v }; return alStr(v) }()
				if ((alLen(ds) >= 3) && alEqual(alSub(ds, 0, 3), "bi_")) {
					return alCons("rt_cstr_to_num", acc)
				} else if ((alLen(ds) >= 4) && alEqual(alSub(ds, 0, 4), "sym_")) {
					return alCons("rt_intern_buf", acc)
				} else if (((alLen(ds) >= 4) && alEqual(alSub(ds, 0, 4), "f64_")) ||
					((alLen(ds) >= 5) && alEqual(alSub(ds, 0, 5), "xf64_"))) {
					return alCons("rt_f64_box", acc)
				} else {
					return acc
				}
			} else {
				return acc
			}
		} else {
			return acc
		}
	} else if alEqual(op, "h.arena.enter") {
		return alCons("rt_arena_enter", acc)
	} else if alEqual(op, "h.arena.exit") {
		return alCons("rt_arena_exit", alCons("rt_arena_exit_mv", acc))
	} else if alEqual(op, "h.catch.enter") {
		return alCons("rt_catch_barrier", alCons("rt_err_catch_depth", acc))
	} else if (alEqual(op, "call.clo") || alEqual(op, "h.mv.call")) {
		return alCons("rt_call_clo", acc)
	} else if (alEqual(op, "l.alloc") || alEqual(op, "l.alloc.fill")) {
		return xaAirRtShakeAllocRefs(
			args,
			alCons("rt_alloc", alCons("rt_alloc_slow", alCons("rt_rem_slot", acc))),
		)
	} else if alEqual(op, "l.store.wb") {
		return alCons("rt_rem_slot", acc)
	} else if (alEqual(op, "l.sdiv") ||
		alEqual(op, "l.udiv") ||
		alEqual(op, "l.srem") ||
		alEqual(op, "l.urem")) {
		return alCons("rt_div_zero", acc)
	} else if (alEqual(op, "l.fma") ||
		alEqual(op, "l.fmsub") ||
		alEqual(op, "v.fma") ||
		alEqual(op, "l.f16.widen") ||
		alEqual(op, "l.f16.narrow") ||
		alEqual(op, "v.f16.widen") ||
		alEqual(op, "v.f16.narrow")) {
		ty := nth(1, alHead(xaAirInstDsts(ins)))
		lane := func() any { if pairp(ty) { return alStr(nth(1, ty)) }; return ty }()
		lanes := func() any { if pairp(ty) { return nth(2, ty) }; return 1 }()
		rt := xaAirFpxSoftHelper(op, lane, lanes)
		if alEqual(op, "v.f16.widen") {
			return alCons(rt, alCons("rt_f16_to_f32", acc))
		} else if alEqual(op, "v.f16.narrow") {
			return alCons(rt, alCons("rt_f32_to_f16", acc))
		} else if alTruthy(rt) {
			return alCons(rt, acc)
		} else {
			return acc
		}
	} else {
		return acc
	}
}

// Extracts direct and implicit runtime routine dependencies from a block terminator (tailcalls, catch-ret, traps).
func xaAirRtShakeFnRefsTerm(tm any, acc any) any {
	if (tm == nil) {
		return acc
	} else {
		op0 := xaAirTermOp(tm)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		args := xaAirTermArgs(tm)
		if (alEqual(op, "tailcall") || alEqual(op, "tailcall.u") || alEqual(op, "tailcall.rt")) {
			a1 := alCons(xaAirVCalleeName(args), acc)
			if (xaAirVGetAttr(xaAirTermAttrs(tm), "ret-guard") == nil) {
				return a1
			} else {
				return alCons("rt_tail_guard", alCons("rt_err_i64_val", a1))
			}
		} else if alEqual(op, "tailcall.clo") {
			a1 := alCons("rt_call_clo", acc)
			if (xaAirVGetAttr(xaAirTermAttrs(tm), "ret-guard") == nil) {
				return a1
			} else {
				return alCons("rt_tail_guard", alCons("rt_err_i64_val", a1))
			}
		} else if alEqual(op, "h.catch-ret") {
			return alCons("rt_arena_unwind_to", alCons("rt_unwind_return", acc))
		} else if alEqual(op, "trap") {
			if pairp(args) {
				k0 := xaAirVOpArg1(alHead(args))
				kind := func() any { if stringp(k0) { return k0 }; return alStr(k0) }()
				return alCons(func() any { if alEqual(kind, "user") { return "rt_b_error" }; return xaAirRtTrapLabel(kind) }(), acc)
			} else {
				return acc
			}
		} else if alEqual(op, "unreachable") {
			return alCons("rt_err_type", acc)
		} else {
			return acc
		}
	}
}

// Collects runtime routine references across all instructions in a basic block.
func xaAirRtShakeScanInsts(insts any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirRtShakeScanInsts(
			insts,
			alWrap((i + 1)),
			n,
			xaAirRtShakeFnRefsInst(xaAirVInstAt(insts, i), acc),
		)
	}
}

// Collects runtime routine references across all blocks and terminators of an AIR function.
func xaAirRtShakeScanBlks(blks any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		__th_1 := acc
		__th_2 := xaAirRtShakeScanInsts(insts, 0, xaAirVNinsts(insts), __th_1)
		__th_3 := xaAirRtShakeFnRefsTerm(xaAirBlkTerm(blk), __th_2)
		return xaAirRtShakeScanBlks(blks, alWrap((i + 1)), n, __th_3)
	}
}

// Scans every function in a user AIR module to seed the runtime tree-shaker root set.
func xaAirRtShakeScanModFns(fns any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		blks := xaAirFnBlocks(alHead(fns))
		return xaAirRtShakeScanModFns(alTail(fns), xaAirRtShakeScanBlks(blks, 0, xaAirVNblks(blks), acc))
	}
}

// True when integer `n` fits in a 61-bit tagged fixnum without needing a `xbig_*` / `rt_cstr_to_num` slot.
// local
func xaAirRtFixnumFitsP(n any) any {
	return (numberp(n) && (!f64p(n)) && (n >= -1152921504606846976) && (n <= 1152921504606846975))
}

// True when float literal string `s` lowers to static IEEE-754 bits (hex or special inf/nan) rather than `rt_b_f64`.
// local
func xaAirRtF64StaticStrP(s any) any {
	return alOr(
		xaAirHexImmP(s),
		func() any {
			return func() any {
				low := stringDowncase(s)
				return (alEqual(low, "inf") || alEqual(low, "+inf") || alEqual(low, "-inf") || alEqual(low, "nan"))
			}()
		},
	)
}

// Push elements of vector `v` onto quote-root worklist `stk` at init-frame slot `slot`.
// local
func xaAirRtQvalPushVec(v any, i any, slot any, stk any) any {
	if (i < 0) {
		return stk
	} else {
		return xaAirRtQvalPushVec(v, alWrap((i - 1)), slot, alCons(alCons(slot, alVecRef(v, i)), stk))
	}
}

// Push every element of proper list `xs` onto quote-root worklist `stk` at `slot`.
// local
func xaAirRtQvalPushElems(xs any, slot any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaAirRtQvalPushElems(alTail(xs), slot, alCons(alCons(slot, alHead(xs)), stk))
	}
}

// Push every car and non-nil tail of proper or improper list `xs` onto quote-root worklist `stk` at `slot`,
// preserving dotted `__xa_vec_lit` / `__xa_map_lit` tails as single values (matching `xa-be-a64-q-list-split`).
// local
func xaAirRtQvalPushList(xs any, slot any, stk any) any {
	if (xs == nil) {
		return stk
	} else if (pairp(xs) &&
		symbolp(alHead(xs)) &&
		alTruthy(func() any {
			hd := alStr(alHead(xs))
			return (alEqual(hd, "__xa_vec_lit") || alEqual(hd, "__xa_map_lit"))
		}())) {
		return alCons(alCons(slot, xs), stk)
	} else if pairp(xs) {
		return xaAirRtQvalPushList(alTail(xs), slot, alCons(alCons(slot, alHead(xs)), stk))
	} else {
		return alCons(alCons(slot, xs), stk)
	}
}

// Push every key and value of compile-time map `m` onto quote-root worklist `stk` at `slot`.
// local
func xaAirRtQvalPushMap(ks any, m any, slot any, stk any) any {
	if (ks == nil) {
		return stk
	} else {
		k := alHead(ks)
		return xaAirRtQvalPushMap(
			alTail(ks),
			m,
			slot,
			alCons(alCons(slot, k), alCons(alCons(slot, alGet(m, k)), stk)),
		)
	}
}

// Walk quote-root worklist `stk` of `(slot . datum)` pairs, accumulating a 5-bit requirement bitmask:
// 1=f64 (`rt_b_f64`), 2=bigint (`rt_cstr_to_num`), 4=map (`rt_b_map_from_pairs`),
// 8=wide-vec (`rt_w2p_alloc_vec_nil`), 16=cons (`rt_b_cons`).
// local
func xaAirRtScanQvalLoop(stk any, flags any) any {
	if (stk == nil) {
		return flags
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		slot := alHead(it)
		x := alTail(it)
		if (x == nil) {
			return xaAirRtScanQvalLoop(rem, flags)
		} else if f64p(x) {
			return xaAirRtScanQvalLoop(rem, (flags | 1))
		} else if numberp(x) {
			return xaAirRtScanQvalLoop(
				rem,
				func() any { if alTruthy(xaAirRtFixnumFitsP(x)) { return flags }; return (flags | 2) }(),
			)
		} else if stringp(x) {
			return xaAirRtScanQvalLoop(rem, flags)
		} else if symbolp(x) {
			return xaAirRtScanQvalLoop(
				rem,
				func() any { if alEqual(stringDowncase(alStr(x)), "t") { return flags }; return (flags | 128) }(),
			)
		} else if mapp(x) {
			return xaAirRtScanQvalLoop(xaAirRtQvalPushMap(mapKeys(x), x, slot, rem), (flags | 4))
		} else if vecp(x) {
			n := alLen(x)
			staged := alOr((n == 0), func() any { return xaInitQvecStagedP(slot, n) })
			slot1 := func() any {
				if (n == 0) {
					return slot
				} else if alTruthy(staged) {
					return alWrap((slot + n))
				} else {
					return alWrap((slot + 1))
				}
			}()
			f1 := (flags | func() any { if alTruthy(staged) { return 64 }; return 72 }())
			return xaAirRtScanQvalLoop(xaAirRtQvalPushVec(x, alWrap((n - 1)), slot1, rem), f1)
		} else if pairp(x) {
			hd := alHead(x)
			if (symbolp(hd) && alEqual(alStr(hd), "__xa_map_lit")) {
				return xaAirRtScanQvalLoop(alCons(alCons(slot, alTail(x)), rem), (flags | 4))
			} else if (symbolp(hd) && alEqual(alStr(hd), "__xa_vec_lit")) {
				elems := alTail(x)
				if (!alTruthy(xaAirProperListP(elems))) {
					panic("Malformed vector literal: improper argument list")
				} else {
					n := xaListLen(elems)
					staged := alOr((n == 0), func() any { return xaInitQvecStagedP(slot, n) })
					slot1 := func() any {
						if (n == 0) {
							return slot
						} else if alTruthy(staged) {
							return alWrap((slot + n))
						} else {
							return alWrap((slot + 1))
						}
					}()
					f1 := (flags | func() any { if alTruthy(staged) { return 64 }; return 72 }())
					return xaAirRtScanQvalLoop(xaAirRtQvalPushElems(elems, slot1, rem), f1)
				}
			} else {
				s1 := alWrap((slot + 1))
				return xaAirRtScanQvalLoop(
					xaAirRtQvalPushList(alTail(x), s1, alCons(alCons(s1, alHead(x)), rem)),
					(flags | 16),
				)
			}
		} else {
			return xaAirRtScanQvalLoop(rem, flags)
		}
	}
}

// Convert a quote-requirement bitmask `flags` into exact runtime initializer roots onto `acc`.
// Bit 1 records any float in quotes/data (`rt_f64_box` on both x86-64 and AArch64, or `rt_b_f64` when `f64-p` is
// explicitly requested); bit 32 records a static IEEE-754 float datum (`inf`/`nan`/hex); bit 64 records any vector literal.
func xaAirRtQflagsToRoots(flags any, f64P any, acc any) any {
	a00 := func() any { if (!((flags & 32) == 0)) { return alCons("rt_f64_box", acc) }; return acc }()
	a0 := func() any { if (!((flags & 1) == 0)) { return alCons(func() any { if alTruthy(f64P) { return "rt_b_f64" }; return "rt_f64_box" }(), a00) }; return a00 }()
	a1 := func() any { if (!((flags & 2) == 0)) { return alCons("rt_cstr_to_num", a0) }; return a0 }()
	a2 := func() any { if (!((flags & 4) == 0)) { return alCons("rt_b_map_from_pairs", a1) }; return a1 }()
	a3 := func() any { if (!((flags & 8) == 0)) { return alCons("rt_w2p_alloc_vec_nil", a2) }; return a2 }()
	a4 := func() any { if (!((flags & 64) == 0)) { return alCons("rt_b_vec", a3) }; return a3 }()
	a5 := func() any { if (!((flags & 128) == 0)) { return alCons("rt_intern_buf", a4) }; return a4 }()
	if (!((flags & 16) == 0)) {
		return alCons("rt_b_cons", a5)
	} else {
		return a5
	}
}

// Accumulate quote-requirement bitmask across `(qid . datum)` entries `quos`.
// local
func xaAirRtScanQuosFlags(quos any, flags any) any {
	if (quos == nil) {
		return flags
	} else {
		return xaAirRtScanQuosFlags(
			alTail(quos),
			xaAirRtScanQvalLoop([]any{alCons(0, alTail(alHead(quos)))}, flags),
		)
	}
}

// Scan `(qid . datum)` quote entries `quos` and prepend only the runtime initializer helpers they actually need.
func xaAirRtScanQuosRoots(quos any, f64P any, acc any) any {
	if (quos == nil) {
		return acc
	} else {
		return xaAirRtQflagsToRoots(xaAirRtScanQuosFlags(quos, 0), f64P, acc)
	}
}

// Accumulate quote-requirement bitmask across AIR module `(data name kind payload)` entries `ds`.
// local
func xaAirRtScanModDataFlags(ds any, flags any) any {
	if (ds == nil) {
		return flags
	} else {
		d := alHead(ds)
		kd := nth(1, d)
		pl := nth(2, d)
		if alEqual(kd, "bigint") {
			return xaAirRtScanModDataFlags(alTail(ds), (flags | 2))
		} else if alEqual(kd, "symbol") {
			return xaAirRtScanModDataFlags(
				alTail(ds),
				func() any { if alEqual(stringDowncase(alStr(pl)), "t") { return flags }; return (flags | 128) }(),
			)
		} else if alEqual(kd, "f64") {
			s := func() any { if f64p(pl) { return alStr(pl) }; return alStr(pl) }()
			return xaAirRtScanModDataFlags(
				alTail(ds),
				func() any { if alTruthy(xaAirRtF64StaticStrP(s)) { return (flags | 32) }; return (flags | 1) }(),
			)
		} else if alEqual(kd, "map") {
			return xaAirRtScanModDataFlags(alTail(ds), xaAirRtScanQvalLoop([]any{alCons(0, pl)}, (flags | 4)))
		} else if alEqual(kd, "pair") {
			return xaAirRtScanModDataFlags(alTail(ds), xaAirRtScanQvalLoop([]any{alCons(0, pl)}, (flags | 16)))
		} else if alEqual(kd, "vec") {
			return xaAirRtScanModDataFlags(alTail(ds), xaAirRtScanQvalLoop([]any{alCons(0, pl)}, (flags | 64)))
		} else {
			return xaAirRtScanModDataFlags(alTail(ds), flags)
		}
	}
}

// Scan AIR module data `ds` and prepend only the runtime initializer helpers required by bigint/f64/quote entries.
func xaAirRtScanModDataRoots(ds any, f64P any, acc any) any {
	if (ds == nil) {
		return acc
	} else {
		return xaAirRtQflagsToRoots(xaAirRtScanModDataFlags(ds, 0), f64P, acc)
	}
}

// True when any operand in `ops` is a non-static `imm-f` literal that x86-64 codegen lowers via `rt_b_f64`.
// local
func xaAirRtOpsHasImmfP(ops any) any {
	if (ops == nil) {
		return nil
	} else if alTruthy(func() any {
		op := alHead(ops)
		return (alEq(xaAirVOpTag(op), alSym("imm-f")) &&
			(!alTruthy(xaAirRtF64StaticStrP(alStr(xaAirVOpArg1(op))))))
	}()) {
		return true
	} else {
		return xaAirRtOpsHasImmfP(alTail(ops))
	}
}

// True when any instruction in block `insts[i..n)` holds a non-static `imm-f` operand.
// local
func xaAirRtInstsHasImmfP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaAirRtOpsHasImmfP(xaAirInstArgs(xaAirVInstAt(insts, i)))) {
		return true
	} else {
		return xaAirRtInstsHasImmfP(insts, alWrap((i + 1)), n)
	}
}

// True when any block in `blks[i..n)` holds a non-static `imm-f` operand.
// local
func xaAirRtBlksHasImmfP(blks any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(func() any {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		tm := xaAirBlkTerm(blk)
		return alOr(
			xaAirRtInstsHasImmfP(insts, 0, xaAirVNinsts(insts)),
			func() any {
				return alAnd((!(tm == nil)), func() any { return xaAirRtOpsHasImmfP(xaAirTermArgs(tm)) })
			},
		)
	}()) {
		return true
	} else {
		return xaAirRtBlksHasImmfP(blks, alWrap((i + 1)), n)
	}
}

// True when any AIR function in `fns` references a non-static inline `imm-f` operand (needing `rt_b_f64` on x86-64).
func xaAirRtScanFnsImmfP(fns any) any {
	if (fns == nil) {
		return nil
	} else if alTruthy(func() any {
		blks := xaAirFnBlocks(alHead(fns))
		return xaAirRtBlksHasImmfP(blks, 0, xaAirVNblks(blks))
	}()) {
		return true
	} else {
		return xaAirRtScanFnsImmfP(alTail(fns))
	}
}

// Maps each (entry ...) alias label back to its canonical defining routine name.
func xaAirRtShakeCollectEntryNames(names any, canon any, aliasM any) any {
	if (names == nil) {
		return aliasM
	} else {
		return xaAirRtShakeCollectEntryNames(
			alTail(names),
			canon,
			xaSbPut(alStr(alHead(names)), canon, aliasM),
		)
	}
}

// Extracts (entry ...) aliases from a routine's attribute list into the canonical-name alias map.
func xaAirRtShakeRegAttrAliases(attrs any, canon any, aliasM any) any {
	if (attrs == nil) {
		return aliasM
	} else {
		it := alHead(attrs)
		if (pairp(it) && alEqual(alStr(alHead(it)), "entry")) {
			return xaAirRtShakeRegAttrAliases(
				alTail(attrs),
				canon,
				xaAirRtShakeCollectEntryNames(alTail(it), canon, aliasM),
			)
		} else {
			return xaAirRtShakeRegAttrAliases(alTail(attrs), canon, aliasM)
		}
	}
}

// Builds function-lookup, alias-to-canonical, and always-kept rt_err_* maps for lowered runtime tree shaking.
func xaAirRtShakeBuildRtMaps(fns any, fnM any, aliasM any, alwaysAcc any) any {
	if (fns == nil) {
		return []any{fnM, aliasM, alwaysAcc}
	} else {
		fn := alHead(fns)
		nm := xaAirFnName(fn)
		fnM1 := xaSbPut(nm, fn, fnM)
		aliasM1 := xaAirRtShakeRegAttrAliases(xaAirFnAttrs(fn), nm, xaSbPut(nm, nm, aliasM))
		alw1 := func() any { if ((alLen(nm) >= 7) && alEqual(alSub(nm, 0, 7), "rt_err_")) { return alCons(nm, alwaysAcc) }; return alwaysAcc }()
		return xaAirRtShakeBuildRtMaps(alTail(fns), fnM1, aliasM1, alw1)
	}
}

// Computes transitive reachability over lowered AIR runtime functions from the root worklist.
func xaAirRtShakeWorklist(wl any, visited any, aliasM any, fnM any) any {
	if (wl == nil) {
		return visited
	} else {
		sym := alHead(wl)
		rest := alTail(wl)
		ch := func() any { if stringp(sym) { return xaSbGet(sym, aliasM) }; return nil }()
		if (ch == nil) {
			return xaAirRtShakeWorklist(rest, visited, aliasM, fnM)
		} else {
			cname := alTail(ch)
			if (!(xaSbGet(cname, visited) == nil)) {
				return xaAirRtShakeWorklist(rest, visited, aliasM, fnM)
			} else {
				visited1 := xaSbPut(cname, true, visited)
				fh := xaSbGet(cname, fnM)
				blks := func() any { if (fh == nil) { return nil }; return xaAirFnBlocks(alTail(fh)) }()
				refs := func() any { if (blks == nil) { return nil }; return xaAirRtShakeScanBlks(blks, 0, xaAirVNblks(blks), nil) }()
				return xaAirRtShakeWorklist(xaRevPrepend(refs, rest), visited1, aliasM, fnM)
			}
		}
	}
}

// Filters a runtime function list down to routines reached by the tree-shaker.
func xaAirRtShakeFilterFns(fns any, visited any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		fn := alHead(fns)
		return xaAirRtShakeFilterFns(
			alTail(fns),
			visited,
			func() any { if (xaSbGet(xaAirFnName(fn), visited) == nil) { return acc }; return alCons(fn, acc) }(),
		)
	}
}

// Tree-shakes an already-lowered AIR runtime module against user-module references, core GC/error roots, and extra roots.
func xaAirRtShakeMod(userMod any, rtMod any, extraRoots any) any {
	rtFns := xaAirModFuncs(rtMod)
	maps := xaAirRtShakeBuildRtMaps(rtFns, map[any]any{}, map[any]any{}, nil)
	fnM := nth(0, maps)
	aliasM := nth(1, maps)
	errRoots := nth(2, maps)
	coreRoots := xaAirRtShakeCoreRoots()
	uRefs := func() any { if (userMod == nil) { return nil }; return xaAirRtShakeScanModFns(xaAirModFuncs(userMod), nil) }()
	wl0 := xaRevPrepend(errRoots, xaRevPrepend(coreRoots, xaRevPrepend(extraRoots, uRefs)))
	visited := xaAirRtShakeWorklist(wl0, map[any]any{}, aliasM, fnM)
	keptFns := xaAirRtShakeFilterFns(rtFns, visited, nil)
	return xaAirMkMod(xaAirModName(rtMod), xaAirModData(rtMod), keptFns, xaAirModAttrs(rtMod))
}

// Pushes a list of raw Alien-S v2 AST subforms onto the pre-lowering reachability scan stack.
func xaAirRtRawPushList(xs any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaAirRtRawPushList(alTail(xs), alCons(alHead(xs), stk))
	}
}

// Enqueues only initializer expressions from let/let* bindings during raw AST dependency scanning.
func xaAirRtRawPushLetInits(bs any, stk any) any {
	if (bs == nil) {
		return stk
	} else {
		b := alHead(bs)
		if (pairp(b) && (xaListLen(b) >= 3)) {
			return xaAirRtRawPushLetInits(alTail(bs), alCons(nth(2, b), stk))
		} else {
			return xaAirRtRawPushLetInits(alTail(bs), stk)
		}
	}
}

// Include calls introduced after Alien-S lowering in the raw runtime and template reachability graphs.
// local
func xaAirRtRawFpxRefs(hd any, target any, acc any) any {
	refs := func() any {
		if alEqual(hd, "fma") {
			return []any{"rt_fma_soft_f64"}
		} else if alEqual(hd, "f32-fma") {
			return []any{"rt_fma_soft_f32"}
		} else if alEqual(hd, "fmsub") {
			return []any{"rt_fmsub_soft_f64"}
		} else if alEqual(hd, "f32-fmsub") {
			return []any{"rt_fmsub_soft_f32"}
		} else if alEqual(hd, "f16-widen") {
			return []any{"rt_f16_to_f32"}
		} else if alEqual(hd, "f16-narrow") {
			return []any{"rt_f32_to_f16"}
		} else if alEqual(hd, "vfma") {
			return []any{"rt_fma_soft_v2f64", "rt_fma_soft_v4f32"}
		} else {
			return nil
		}
	}()
	chain := func() any { if alTruthy(refs) { return xaAirRtTargetChain(target) }; return nil }()
	if (alTruthy(xaAirRtInListP("x86-64", chain)) || alTruthy(xaAirRtInListP("wasm32", chain))) {
		return xaRevPrepend(refs, acc)
	} else {
		return acc
	}
}

// Scans an unlowered Alien-S v2 routine body for callee, data, closure, div-zero, and trap dependencies.
func xaAirRtRawScanBody(stk any, target any, bcloTbl any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		form := alHead(stk)
		rem := alTail(stk)
		if stringp(form) {
			if ((alLen(form) >= 7) && alEqual(alSub(form, 0, 7), "rt_clo_")) {
				h := xaSbGet(form, bcloTbl)
				return xaAirRtRawScanBody(
					rem,
					target,
					bcloTbl,
					func() any { if (h == nil) { return alCons(form, acc) }; return alCons(alHead(alTail(h)), alCons(form, acc)) }(),
				)
			} else {
				return xaAirRtRawScanBody(rem, target, bcloTbl, acc)
			}
		} else if f64p(form) {
			return xaAirRtRawScanBody(rem, target, bcloTbl, acc)
		} else if (!pairp(form)) {
			return xaAirRtRawScanBody(rem, target, bcloTbl, acc)
		} else if (!alTruthy(xaAirProperListP(form))) {
			return xaAirRtRawScanBody(alCons(alHead(form), alCons(alTail(form), rem)), target, bcloTbl, acc)
		} else {
			hd := xaAirRtKwStr(alHead(form))
			acc_2 := xaAirRtRawFpxRefs(hd, target, acc)
			if alEqual(hd, "impl") {
				branch := xaAirRtPickImpl(alTail(form), target)
				return xaAirRtRawScanBody(
					func() any { if (branch == nil) { return rem }; return xaAirRtRawPushList(branch, rem) }(),
					target,
					bcloTbl,
					acc_2,
				)
			} else if (alEqual(hd, "let") || alEqual(hd, "let*")) {
				stk1 := xaAirRtRawPushList(alTail(alTail(form)), rem)
				stk2 := xaAirRtRawPushLetInits(nth(1, form), stk1)
				return xaAirRtRawScanBody(stk2, target, bcloTbl, acc_2)
			} else if alEqual(hd, "let-mv") {
				stk1 := xaAirRtRawPushList(alTail(alTail(alTail(form))), rem)
				stk2 := alCons(nth(2, form), stk1)
				return xaAirRtRawScanBody(stk2, target, bcloTbl, acc_2)
			} else if (alEqual(hd, "call") ||
				alEqual(hd, "call-void") ||
				alEqual(hd, "call-rt") ||
				alEqual(hd, "tailcall")) {
				nm := xaAirRtLblStr(nth(1, form))
				stk1 := xaAirRtRawPushList(alTail(alTail(form)), rem)
				return xaAirRtRawScanBody(
					stk1,
					target,
					bcloTbl,
					func() any { if stringp(nm) { return alCons(nm, acc_2) }; return acc_2 }(),
				)
			} else if (alEqual(hd, "call-ext") ||
				alEqual(hd, "call-ext-raw") ||
				alEqual(hd, "call-ext-void") ||
				alEqual(hd, "call-ext-raw-void")) {
				return xaAirRtRawScanBody(
					xaAirRtRawPushList(alTail(alTail(alTail(form))), rem),
					target,
					bcloTbl,
					acc_2,
				)
			} else if (alEqual(hd, "call-ext-ty") || alEqual(hd, "call-ext-raw-ty")) {
				return xaAirRtRawScanBody(
					xaAirRtRawPushList(alTail(alTail(alTail(alTail(form)))), rem),
					target,
					bcloTbl,
					acc_2,
				)
			} else if (alEqual(hd, "sys") || alEqual(hd, "sys-void")) {
				stk1 := xaAirRtRawPushList(alTail(alTail(form)), rem)
				if alTruthy(xaAirRtTargetPalSysP(target)) {
					return xaAirRtRawScanBody(
						stk1,
						target,
						bcloTbl,
						alCons(xaAirRtSysPalName(xaAirRtLblStr(nth(1, form))), acc_2),
					)
				} else {
					return xaAirRtRawScanBody(stk1, target, bcloTbl, acc_2)
				}
			} else if (alEqual(hd, "sym-addr") || alEqual(hd, "data") || alEqual(hd, "sym")) {
				nm := xaAirRtLblStr(nth(1, form))
				return xaAirRtRawScanBody(
					rem,
					target,
					bcloTbl,
					func() any { if stringp(nm) { return alCons(nm, acc_2) }; return acc_2 }(),
				)
			} else if (alEqual(hd, "call-clo") || alEqual(hd, "tailcall-clo")) {
				return xaAirRtRawScanBody(
					xaAirRtRawPushList(alTail(form), rem),
					target,
					bcloTbl,
					alCons("rt_call_clo", acc_2),
				)
			} else if (alEqual(hd, "sdiv") || alEqual(hd, "udiv") || alEqual(hd, "srem") || alEqual(hd, "urem")) {
				return xaAirRtRawScanBody(
					xaAirRtRawPushList(alTail(form), rem),
					target,
					bcloTbl,
					alCons("rt_div_zero", acc_2),
				)
			} else if (alEqual(hd, "xa-s-byte-at") ||
				alEqual(hd, "xa-s-load-u64") ||
				alEqual(hd, "xa-s-byte-put") ||
				alEqual(hd, "xa-s-mmio-load") ||
				alEqual(hd, "xa-s-mmio-put") ||
				alEqual(hd, "xa-s-atomic-load") ||
				alEqual(hd, "xa-s-atomic-store") ||
				alEqual(hd, "xa-s-atomic-cas") ||
				alEqual(hd, "xa-s-atomic-xadd")) {
				return xaAirRtRawScanBody(
					xaAirRtRawPushList(alTail(alTail(form)), rem),
					target,
					bcloTbl,
					alCons("rt_prim_oob", acc_2),
				)
			} else if (alEqual(hd, "xa-s-load-w") || alEqual(hd, "xa-s-put-w")) {
				mode := xaAirRtKwStr(nth(3, form))
				w := nth(1, form)
				argsRem := alTail(alTail(alTail(alTail(form))))
				return xaAirRtRawScanBody(
					xaAirRtRawPushList(argsRem, rem),
					target,
					bcloTbl,
					func() any { if (alEqual(mode, "none") && (alEqual(hd, "xa-s-load-w") || (w == 8))) { return acc_2 }; return alCons("rt_prim_oob", acc_2) }(),
				)
			} else if (alEqual(hd, "xa-s-call-leaf") || alEqual(hd, "xa-s-call-leaf-sync")) {
				nm := xaAirRtLblStr(nth(1, form))
				return xaAirRtRawScanBody(
					xaAirRtRawPushList(alTail(alTail(form)), rem),
					target,
					bcloTbl,
					func() any { if stringp(nm) { return alCons(nm, acc_2) }; return acc_2 }(),
				)
			} else if alEqual(hd, "f") {
				return xaAirRtRawScanBody(rem, target, bcloTbl, acc_2)
			} else if alEqual(hd, "trap") {
				kind := xaAirRtKwStr(nth(1, form))
				return xaAirRtRawScanBody(
					rem,
					target,
					bcloTbl,
					alCons(func() any { if alEqual(kind, "user") { return "rt_b_error" }; return xaAirRtTrapLabel(kind) }(), acc_2),
				)
			} else {
				return xaAirRtRawScanBody(xaAirRtRawPushList(alTail(form), rem), target, bcloTbl, acc_2)
			}
		}
	}
}

// Indexes raw merged runtime routines into body, alias, signature, error-root, and label maps in one pass.
func xaAirRtRawBuildMapsAndLbls(forms any, bodyM any, aliasM any, sigs any, errAcc any, lblM any) any {
	if (forms == nil) {
		return []any{bodyM, aliasM, sigs, errAcc, lblM}
	} else {
		f := alHead(forms)
		if (pairp(f) && alEqual(xaAirRtKwStr(alHead(f)), "routine")) {
			hdr := xaAirRtParseRoutineHdr(f)
			nm := nth(0, hdr)
			params := nth(1, hdr)
			rets := nth(2, hdr)
			attrs := nth(3, hdr)
			body := nth(4, hdr)
			arity := func() any { if alTruthy(xaAirRtVariadicRtP(nm)) { return -1 }; return xaListLen(params) }()
			bodyM1 := xaSbPut(nm, body, bodyM)
			aliasM1 := xaAirRtShakeRegAttrAliases(attrs, nm, xaSbPut(nm, nm, aliasM))
			sigs1 := xaSbPut(nm, rets, sigs)
			err1 := func() any { if ((alLen(nm) >= 7) && alEqual(alSub(nm, 0, 7), "rt_err_")) { return alCons(nm, errAcc) }; return errAcc }()
			lblM1 := xaAirRtRegEntryAliases(attrs, arity, xaSbPut(nm, []any{nm, nil, arity}, lblM))
			return xaAirRtRawBuildMapsAndLbls(alTail(forms), bodyM1, aliasM1, sigs1, err1, lblM1)
		} else {
			return xaAirRtRawBuildMapsAndLbls(alTail(forms), bodyM, aliasM, sigs, errAcc, lblM)
		}
	}
}

// Convenience wrapper returning the body, alias, signature, and error-root maps for raw pre-lowering shaking.
func xaAirRtRawBuildMaps(forms any, bodyM any, aliasM any, sigs any, errAcc any) any {
	r := xaAirRtRawBuildMapsAndLbls(forms, bodyM, aliasM, sigs, errAcc, map[any]any{})
	return []any{nth(0, r), nth(1, r), nth(2, r), nth(3, r)}
}

// Computes transitive reachability directly on raw Alien-S v2 routine bodies before lowering.
func xaAirRtRawWorklist(wl any, visited any, aliasM any, bodyM any, target any, bcloTbl any) any {
	if (wl == nil) {
		return visited
	} else {
		sym := alHead(wl)
		rest := alTail(wl)
		ch := func() any { if stringp(sym) { return xaSbGet(sym, aliasM) }; return nil }()
		if (ch == nil) {
			return xaAirRtRawWorklist(rest, visited, aliasM, bodyM, target, bcloTbl)
		} else {
			cname := alTail(ch)
			if (!(xaSbGet(cname, visited) == nil)) {
				return xaAirRtRawWorklist(rest, visited, aliasM, bodyM, target, bcloTbl)
			} else {
				visited1 := xaSbPut(cname, true, visited)
				bh := xaSbGet(cname, bodyM)
				refs := func() any { if (bh == nil) { return nil }; return xaAirRtRawScanBody(alTail(bh), target, bcloTbl, nil) }()
				return xaAirRtRawWorklist(xaRevPrepend(refs, rest), visited1, aliasM, bodyM, target, bcloTbl)
			}
		}
	}
}

// Keeps all static data forms and only the reachable raw routine forms selected by pre-lowering tree shaking.
func xaAirRtRawFilterForms(forms any, visited any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if (pairp(f) && alEqual(xaAirRtKwStr(alHead(f)), "routine")) {
			nm := xaAirRtRoutineName(f)
			return xaAirRtRawFilterForms(
				alTail(forms),
				visited,
				func() any { if (xaSbGet(nm, visited) == nil) { return acc }; return alCons(f, acc) }(),
			)
		} else {
			return xaAirRtRawFilterForms(alTail(forms), visited, alCons(f, acc))
		}
	}
}

// Reports whether target lowers runtime impl arms through the static zero-libc chain (legacy static ELF builds).
func xaAirRtStaticTargetP(target any) any {
	return (!(xaAirRtInListP("static", xaAirRtTargetChain(target)) == nil))
}

// Maps every label declared by a PAL data form list to t.
func xaAirRtPalDataLabelSet(ds any, m any) any {
	if (ds == nil) {
		return m
	} else {
		return xaAirRtPalDataLabelSet(alTail(ds), xaSbPut(nth(1, alHead(ds)), true, m))
	}
}

// Returns true when a PAL data label is an FFI diagnostic string (`rt_d_ffi_*`) or FFI table (`rt_d_pow10_16`).
func xaAirRtPalFfiStrP(nm any) any {
	return (((alLen(nm) >= 9) && alEqual(alSub(nm, 0, 9), "rt_d_ffi_")) || alEqual(nm, "rt_d_pow10_16"))
}

// Maps PAL data labels that static x86-64 ELFs drop unconditionally (excluding `rt_d_ffi_*`, gated by `rt_ffi_trap_msg`).
func xaAirRtPalNonffiLabelSet(ds any, m any) any {
	if (ds == nil) {
		return m
	} else {
		nm := nth(1, alHead(ds))
		return xaAirRtPalNonffiLabelSet(
			alTail(ds),
			func() any { if alTruthy(xaAirRtPalFfiStrP(nm)) { return m }; return xaSbPut(nm, true, m) }(),
		)
	}
}

// Drops PAL-only data forms (--lib lifecycle, thread state, Darwin futex table, and unused FFI strings) on static
// targets; retains `rt_d_ffi_*` error strings when `keep-ffi` is non-nil (static binary uses `ffi-*`/`sys-fd-*-ptr`).
func xaAirRtDropPalData(forms any, palM any, keepFfi any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		return xaAirRtDropPalData(
			alTail(forms),
			palM,
			keepFfi,
			func() any {
				if (pairp(f) &&
					alEqual(xaAirRtKwStr(alHead(f)), "data") &&
					pairp(alTail(f)) &&
					stringp(nth(1, f)) &&
					alTruthy(xaSbHasP(nth(1, f), palM)) &&
					(!(alTruthy(keepFfi) && alTruthy(xaAirRtPalFfiStrP(nth(1, f)))))) {
					return acc
				} else {
					return alCons(f, acc)
				}
			}(),
		)
	}
}

// Returns the minimal GC, allocation, symbol and core trap routines every shaken raw runtime keeps.
// Non-core helpers (`rt_b_error`, `rt_arena_*`, `rt_b_string_to_symbol`, `rt_alloc_clo`, `rt_div_zero`,
// `rt_err_arity_clo`, and dead 1-gen GC helpers) stay reachable only when actually referenced.
func xaAirRtShakeCoreRoots() any {
	return []any{
		"rt_alloc",
		"rt_alloc_slow",
		"rt_rem_slot",
		"rt_gc_run",
		"rt_gc_grow_for",
		"rt_intern_buf",
		"rt_str_alloc",
		"rt_sb_stack_err",
		"rt_prim_oob",
		"rt_fatal_str",
		"rt_restore_heap_regs",
		"rt_err_notfn",
		"rt_err_arity",
		"rt_err_type",
		"rt_err_i64_val",
		"rt_err_catch_depth",
	}
}

// Minimal core roots for compact shaken builds: GC, allocation, and symbol interning stay live only when reached.
func xaAirRtCompactCoreRoots() any {
	return []any{
		"rt_restore_heap_regs",
		"rt_err_notfn",
		"rt_err_arity",
		"rt_err_type",
		"rt_sb_stack_err",
		"rt_prim_oob",
	}
}

// Compact core roots for non-JIT `--lib` objects: minimal core trap set.
func xaAirRtCompactLibCoreRoots() any {
	return xaAirRtCompactCoreRoots()
}

// Transitive runtime dependencies of hand-assembled native trampolines for exact reachability worklists.
func xaAirRtTrampDeps(key any, rest any) any {
	if alEqual(key, "rt_gc_entry") {
		return alCons("rt_gc_run", rest)
	} else if alEqual(key, "rt_b_xa_try") {
		return alCons("rt_intern_buf", alCons("rt_b_vec", alCons("rt_arena_unwind_to", alCons("rt_err_catch_depth", alCons("rt_fatal_str", alCons("rt_call_clo", rest))))))
	} else if (alEqual(key, "rt_unwind_return") || alEqual(key, "rt_bad_ret")) {
		return alCons("rt_err_catch_depth", alCons("rt_arena_unwind_to", alCons("rt_fatal_str", rest)))
	} else if alEqual(key, "rt_catch_barrier") {
		return alCons("rt_err_catch_depth", alCons("rt_arena_unwind_to", alCons("rt_fatal_str", rest)))
	} else if (alEqual(key, "rt_tail_guard") || alEqual(key, "rt_tail_guard_chk")) {
		return alCons("rt_err_i64_val", alCons("rt_err_type", rest))
	} else if alEqual(key, "rt_call_clo") {
		return alCons("rt_err_notfn", alCons("rt_err_arity_clo", alCons("rt_err_arity", rest)))
	} else if alEqual(key, "rt_call_clo_vec") {
		return alCons("rt_err_notfn", alCons("rt_err_type", alCons("rt_err_not_vec", alCons("rt_err_arity_clo", alCons("rt_prim_oob", alCons("rt_sb_stack_err", rest))))))
	} else if alEqual(key, "rt_jit_invoke_tramp") {
		return alCons("rt_err_arity", rest)
	} else {
		return rest
	}
}

// A stock static ELF without a JIT host cannot populate the JIT chain. Bind the same ABI names
// to the small diagnostic and no-op alternatives without retaining their unreachable JIT bodies.
func xaAirRtStandaloneJitAlts() any {
	return []any{
		alCons("rt_b_xa_jit_call", "rt_aot_jit_call"),
		alCons("rt_w2s_jit_cli_exec", "rt_aot_jit_cli_exec"),
		alCons("rt_w2s_unwind_try_jit", "rt_aot_jit_unwind"),
	}
}

// Unconditional non-JIT sandbox-mode-2 aliases: in any non-JIT binary TC[320] can never enter sandbox mode 1 or 2,
// so sandbox-only fuel charges, cap checks, JIT-eval memo cleanup and `*_sb` slow paths are provably unreachable.
func xaAirRtNonjitSbAlts() any {
	return []any{
		alCons("rt_w2s_jev_memo_end", "rt_aot_jit_unwind"),
		alCons("rt_w1d_sb_charge", "rt_aot_jit_unwind"),
		alCons("rt_w1n_sb_charge", "rt_aot_jit_unwind"),
		alCons("rt_sb_charge", "rt_aot_jit_unwind"),
		alCons("rt_w1d_sb_fuel_chk", "rt_aot_jit_unwind"),
		alCons("rt_w1s_chk_cap", "rt_aot_jit_unwind"),
		alCons("rt_w1d_key_cmp_charge", "rt_aot_jit_unwind"),
		alCons("rt_w1d_hnode_eq_sb", "rt_err_type"),
		alCons("rt_w1d_hnode_no_nan_sb", "rt_err_type"),
		alCons("rt_w1d_string_join_sb", "rt_err_type"),
		alCons("rt_w1d_substring_sb", "rt_err_type"),
		alCons("rt_w1d_str_append2_sb", "rt_err_type"),
		alCons("rt_w1d_nth_sb", "rt_err_type"),
		alCons("rt_w1d_length_sb", "rt_err_type"),
		alCons("rt_w1d_hash_bytes_sb", "rt_err_type"),
		alCons("rt_w2p_sb_sym_cap", "rt_err_type"),
		alCons("rt_w1s_fatal_sb_mem", "rt_err_type"),
		alCons("rt_w1n_fatal_sb_mem", "rt_err_type"),
		alCons("rt_sandbox_mem_err", "rt_err_type"),
		alCons("rt_sandbox_fuel_err", "rt_err_type"),
	}
}

// Compact no-par alternatives for `--lib` objects that never spawn actors, nodes, futures or work-steal pool jobs.
func xaAirRtCompactNoparAlts() any {
	return []any{
		alCons("rt_sb_unlock_locks", "rt_sb_unlock_locks_nopar"),
		alCons("rt_lib_stop_threads", "rt_lib_stop_threads_nopar"),
		alCons("rt_lib_actor_detach", "rt_lib_actor_detach_nopar"),
	}
}

// Closed-world static-ELF aliases for programs with no reachable floats (`!flt-p`), bound to exclusive static-only
// 3-6 B targets (`rt_lib_stop_threads_nopar` returning 0, `rt_lib_abi_version` returning 1) for AArch64 stub safety.
// local
func xaAirRtNoFltElfAlts() any {
	return []any{
		alCons("rt_w1d_has_nan", "rt_lib_stop_threads_nopar"),
		alCons("rt_w1d_eq_self_kind", "rt_lib_stop_threads_nopar"),
		alCons("rt_b_f64_to_str", "rt_lib_stop_threads_nopar"),
		alCons("rt_f64_to_str_raw", "rt_lib_stop_threads_nopar"),
		alCons("rt_ryu_format", "rt_lib_stop_threads_nopar"),
		alCons("rt_b_f64_add", "rt_lib_stop_threads_nopar"),
		alCons("rt_b_f64_sub", "rt_lib_stop_threads_nopar"),
		alCons("rt_b_f64_mul", "rt_lib_stop_threads_nopar"),
		alCons("rt_b_f64_div", "rt_lib_stop_threads_nopar"),
		alCons("rt_b_f64_to_int", "rt_lib_stop_threads_nopar"),
		alCons("rt_b_f64", "rt_lib_stop_threads_nopar"),
		alCons("rt_f64_parse_str", "rt_lib_stop_threads_nopar"),
		alCons("rt_f64_box", "rt_lib_stop_threads_nopar"),
		alCons("rt_w1d_cmp_f64", "rt_lib_stop_threads_nopar"),
		alCons("rt_w1d_has_nan_eq", "rt_lib_abi_version"),
		alCons("rt_w1d_eq_self_fast", "rt_lib_abi_version"),
		alCons("rt_w1d_hnode_no_nan", "rt_lib_abi_version"),
	}
}

// Closed-world static-ELF aliases for programs with no reachable `future`/`force` (`!fut-p`).
// local
func xaAirRtNoFutElfAlts() any {
	return []any{
		alCons("rt_w1s_fut_weak_sweep", "rt_lib_actor_detach_nopar"),
		alCons("rt_w1s_fut_weak_release_all", "rt_lib_actor_detach_nopar"),
		alCons("rt_w2p_fut_drain_dead", "rt_lib_actor_detach_nopar"),
		alCons("rt_w2p_fut_gc_pressure", "rt_lib_actor_detach_nopar"),
		alCons("rt_w2p_fut_release_blk", "rt_lib_actor_detach_nopar"),
		alCons("rt_w1s_fut_weak_unmap_tab", "rt_lib_actor_detach_nopar"),
		alCons("rt_pool_exec_future", "rt_lib_actor_detach_nopar"),
		alCons("rt_w1s_fut_weak_reg", "rt_lib_actor_detach_nopar"),
	}
}

// Closed-world static-ELF aliases for minimal programs with no arenas, vectors, or file writes.
// local
func xaAirRtCliMinElfAlts() any {
	return []any{
		alCons("rt_arena_unwind_to", "rt_pal_futex_table_destroy"),
		alCons("rt_arena_unwind_to_depth", "rt_pal_futex_table_destroy"),
		alCons("rt_w1s_sync_arenas", "rt_pal_futex_table_destroy"),
		alCons("rt_w1s_arena_grow", "rt_pal_futex_table_init"),
		alCons("rt_b_vec", "rt_pal_futex_table_init"),
		alCons("rt_w1s_file_str_storage", "rt_pal_futex_table_init"),
	}
}

// Closed-world static-ELF subtype and pool-kind aliases, each family bound to its own exclusive 3-6 B target.
// local
func xaAirRtSubElfAlts() any {
	return []any{
		alCons("rt_b_f64_vec_set", "rt_lib_free_perm_slabs"),
		alCons("rt_b_f64_vec_ref", "rt_lib_free_perm_slabs"),
		alCons("rt_b_f64_vec_len", "rt_lib_free_perm_slabs"),
		alCons("rt_b_f32_vec_set", "rt_lib_release_msgs"),
		alCons("rt_b_f32_vec_ref", "rt_lib_release_msgs"),
		alCons("rt_b_f32_vec_len", "rt_lib_release_msgs"),
		alCons("rt_b_i64_vec_set", "rt_lib_free_orphans_raw"),
		alCons("rt_b_i64_vec_ref", "rt_lib_free_orphans_raw"),
		alCons("rt_b_i64_vec_len", "rt_lib_free_orphans_raw"),
		alCons("rt_b_i32_vec_set", "rt_lib_wake_actors"),
		alCons("rt_b_i32_vec_ref", "rt_lib_wake_actors"),
		alCons("rt_b_i32_vec_len", "rt_lib_wake_actors"),
		alCons("rt_b_u8_vec_set", "rt_lib_evict_handshakes"),
		alCons("rt_b_u8_vec_ref", "rt_lib_evict_handshakes"),
		alCons("rt_b_u8_vec_len", "rt_lib_evict_handshakes"),
		alCons("rt_b_slice_ref", "rt_lib_reap_all"),
		alCons("rt_b_slice_to_string", "rt_lib_reap_all"),
		alCons("rt_b_slice_to_symbol", "rt_lib_reap_all"),
		alCons("rt_w1d_raws_at", "rt_lib_stop_pool"),
		alCons("rt_w1d_eq_cross_struct", "rt_lib_stop_pool"),
		alCons("rt_b_pvec_get", "rt_lib_thr_key_set"),
		alCons("rt_b_pvec_set", "rt_lib_thr_key_set"),
		alCons("rt_b_pvec_len", "rt_lib_thr_key_set"),
		alCons("rt_w1d_map_put_unchecked", "rt_lib_thr_key_clear"),
		alCons("rt_w1d_hnode_eq", "rt_lib_thr_key_clear"),
		alCons("rt_w1d_hash_hnode", "rt_lib_thr_key_clear"),
		alCons("rt_w2p_pfold_chunk_entry", "rt_lib_attach_tc"),
		alCons("rt_w2p_pmap_chunk_entry", "rt_lib_thread_detach"),
	}
}

// Zero-stub standalone ELF aliases resolved directly to their alternative routine addresses on x86-64 (or via
// branch stubs on AArch64) when parallelism, compile-daemon hooks, `apply`, sandbox paths, or unused subtypes are absent.
func xaAirRtZeroStubAlts() any {
	return xaAppendFast(
		[]any{
			alCons("rt_sb_unlock_locks", "rt_sb_unlock_locks_nopar"),
			alCons("rt_cli_run_comp_daemon", "rt_cli_no_comp_daemon"),
			alCons("rt_apply_list", "rt_apply_list_zero"),
			alCons("rt_apply_list", "rt_apply_list_plain"),
			alCons("rt_fatal_str", "rt_fatal_str_plain"),
			alCons("rt_intern_buf", "rt_intern_t_only"),
			alCons("rt_w1s_gc_sweep_syms_2gen", "rt_freeze_noop"),
			alCons("rt_freeze_const_globals", "rt_freeze_soft_init"),
			alCons("rt_freeze_const_globals", "rt_freeze_noop"),
			alCons("rt_print_profile", "rt_print_profile_empty"),
			alCons("rt_cli_emit_result", "rt_cli_emit_result_scalar"),
			alCons("rt_b_parse_lisp", "rt_cli_parse_zero_args"),
			alCons("rt_b_parse_lisp", "rt_cli_parse_zero_args_cstr"),
			alCons("rt_cli_args_list", "rt_cli_noop_id"),
			alCons("rt_b_reverse", "rt_cli_noop_id"),
			alCons("rt_w1s_str_from_cstr", "rt_cli_noop_id"),
			alCons("rt_cli_run_repl", "rt_err_arity"),
			alCons("rt_cli_file_arg", "rt_err_arity"),
			alCons("rt_cli_aln_file_arg", "rt_err_arity"),
			alCons("rt_cli_aln_manifest", "rt_err_arity"),
			alCons("rt_cstr_to_num", "rt_err_arity"),
			alCons("rt_b_string_to_number", "rt_err_arity"),
			alCons("rt_b_cons", "rt_err_arity"),
			alCons("rt_b_car", "rt_err_arity"),
			alCons("rt_b_cdr", "rt_err_arity"),
			alCons("rt_err_arity_clo", "rt_err_arity"),
		},
		xaAppendFast(
			xaAirRtNonjitSbAlts(),
			xaAppendFast(
				xaAirRtNoFltElfAlts(),
				xaAppendFast(xaAirRtNoFutElfAlts(), xaAppendFast(xaAirRtSubElfAlts(), xaAirRtCliMinElfAlts())),
			),
		),
	)
}

// True when any runtime symbol reference can invoke variadic `apply` (`rt_b_apply` / `rt_apply_tp`).
func xaAirRtRefsUseApplyP(refs any) any {
	if (refs == nil) {
		return nil
	} else if alTruthy(func() any {
		nm := alHead(refs)
		return (stringp(nm) &&
			(alEqual(nm, "rt_b_apply") ||
				alEqual(nm, "rt_apply_tp") ||
				alEqual(nm, "rt_clo_apply") ||
				alEqual(nm, "rt_w1s_apply")))
	}()) {
		return true
	} else {
		return xaAirRtRefsUseApplyP(alTail(refs))
	}
}

// True when substring `pat` occurs anywhere in string `s`.
// local
func xaAirRtDietHasSubP(s any, pat any) any {
	return (stringFind(s, pat, 0) >= 0)
}

// Accumulate lower 8 capability bits (flt, fut, f64v, f32v, i64v, i32v, u8v, slice) for symbol `nm`.
// local
func xaAirRtDietRefBitsLo(nm any, bits any) any {
	b0 := func() any {
		if (alTruthy(xaAirRtDietHasSubP(nm, "f64")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "f32")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "f16")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "ryu")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "parse_lisp")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "ffi_")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "json")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "raws")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "adc_")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "beam_")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "rng_")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "code_rows")) ||
			alEqual(nm, "rt_b_i64_vec_hash_sum") ||
			alEqual(nm, "rt_b_i64_vec_radix_part8")) {
			return (bits | 1)
		} else {
			return bits
		}
	}()
	b1 := func() any {
		if (alTruthy(stringEqAt(nm, 0, "rt_b_future")) ||
			alTruthy(stringEqAt(nm, 0, "rt_b_force")) ||
			alTruthy(stringEqAt(nm, 0, "rt_clo_future")) ||
			alTruthy(stringEqAt(nm, 0, "rt_clo_force")) ||
			alEqual(nm, "rt_acr_future") ||
			alEqual(nm, "rt_acr_force") ||
			alEqual(nm, "rt_pool_exec_future")) {
			return (b0 | 2)
		} else {
			return b0
		}
	}()
	b2 := func() any {
		if (alTruthy(xaAirRtDietHasSubP(nm, "f64_vec")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "f64v")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "adc_")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "beam_")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "code_rows")) ||
			alEqual(nm, "rt_b_i64_vec_hash_sum") ||
			alEqual(nm, "rt_b_i64_vec_radix_part8")) {
			return (b1 | 4)
		} else {
			return b1
		}
	}()
	b3 := func() any {
		if (alTruthy(xaAirRtDietHasSubP(nm, "f32_vec")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "f32v")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "beam_")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "rng_"))) {
			return (b2 | 8)
		} else {
			return b2
		}
	}()
	b4 := func() any {
		if (alTruthy(xaAirRtDietHasSubP(nm, "i64_vec")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "i64v")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "ecc_")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "pq_")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "pqmul")) ||
			alEqual(nm, "rt_b_i32_vec_hist")) {
			return (b3 | 16)
		} else {
			return b3
		}
	}()
	b5 := func() any {
		if (alTruthy(xaAirRtDietHasSubP(nm, "i32_vec")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "i32v")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "beam_")) ||
			alEqual(nm, "rt_b_f64_vec_filter_sel")) {
			return (b4 | 32)
		} else {
			return b4
		}
	}()
	b6 := func() any {
		if (alTruthy(xaAirRtDietHasSubP(nm, "u8_vec")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "u8v")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "u8_copy")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "u8_fill")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "u8_set")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "beam_")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "code_rows")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "pread_u8")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "mmap_read_u8")) ||
			alEqual(nm, "rt_b_f64_vec_mask_filter") ||
			alEqual(nm, "rt_b_i32_vec_mask_range") ||
			alEqual(nm, "rt_b_i64_vec_count_distinct_sel") ||
			alEqual(nm, "rt_b_i64_vec_hash_sum") ||
			alEqual(nm, "rt_b_sys_fd_read_bytes") ||
			alEqual(nm, "rt_ffi_read_bytes")) {
			return (b5 | 64)
		} else {
			return b5
		}
	}()
	if alTruthy(xaAirRtDietHasSubP(nm, "slice")) {
		return (b6 | 128)
	} else {
		return b6
	}
}

// Accumulate upper capability bits (raws, pvec, map, pfold, pmapv, pmap, jit-sb, cli-gen) for symbol `nm`.
// local
func xaAirRtDietRefBitsHi(nm any, bits any) any {
	b8 := func() any {
		if (alTruthy(xaAirRtDietHasSubP(nm, "raws")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "f64_struct")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "i64_struct"))) {
			return (bits | 256)
		} else {
			return bits
		}
	}()
	b9 := func() any { if alTruthy(xaAirRtDietHasSubP(nm, "pvec")) { return (b8 | 512) }; return b8 }()
	b10 := func() any {
		if (alTruthy(xaAirRtDietHasSubP(nm, "map")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "hnode")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "parse_lisp")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "json"))) {
			return (b9 | 1024)
		} else {
			return b9
		}
	}()
	b11 := func() any {
		if (alTruthy(stringEqAt(nm, 0, "rt_b_pfold")) ||
			alTruthy(stringEqAt(nm, 0, "rt_clo_pfold")) ||
			alEqual(nm, "rt_acr_pfold")) {
			return (b10 | 2048)
		} else {
			return b10
		}
	}()
	b12 := func() any {
		if (alTruthy(stringEqAt(nm, 0, "rt_b_pmap_vec")) ||
			alTruthy(stringEqAt(nm, 0, "rt_clo_pmap_vec")) ||
			alEqual(nm, "rt_acr_pmap_vec")) {
			return (b11 | 4096)
		} else {
			return b11
		}
	}()
	b14 := func() any {
		if (alTruthy(xaAirRtDietHasSubP(nm, "xa_jit_sandbox")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "xa_jit_compile")) ||
			alTruthy(xaAirRtDietHasSubP(nm, "w2s_sb_common")) ||
			alEqual(nm, "rt_sandbox_worker_main") ||
			alTruthy(stringEqAt(nm, 0, "rt_b_node_")) ||
			alTruthy(stringEqAt(nm, 0, "rt_clo_node_")) ||
			alTruthy(stringEqAt(nm, 0, "rt_acr_node_")) ||
			alTruthy(stringEqAt(nm, 0, "rt_b_recv")) ||
			alTruthy(stringEqAt(nm, 0, "rt_clo_recv")) ||
			alTruthy(stringEqAt(nm, 0, "rt_acr_recv")) ||
			alEqual(nm, "rt_w2p_dec_val") ||
			alEqual(nm, "rt_wire_decode")) {
			return (b12 | 16384)
		} else {
			return b12
		}
	}()
	if alEqual(nm, "rt_cli_validate_flags") {
		return (b14 | 32768)
	} else {
		return b14
	}
}

// Scan runtime symbol list `refs` into the closed-world diet capability bitmask `bits`.
// local
func xaAirRtDietScanBits(refs any, bits any) any {
	if (refs == nil) {
		return bits
	} else {
		nm := alHead(refs)
		return xaAirRtDietScanBits(
			alTail(refs),
			func() any { if stringp(nm) { return xaAirRtDietRefBitsHi(nm, xaAirRtDietRefBitsLo(nm, bits)) }; return bits }(),
		)
	}
}

// Allowlist of user runtime calls proven not to allocate compound values or need generic formatting/symbol interning.
// local
func xaAirRtCliMinURefOkP(nm any) any {
	return ((!stringp(nm)) ||
		alEqual(nm, "rt_b_print_str") ||
		alEqual(nm, "rt_b_print_err_str") ||
		alEqual(nm, "rt_b_write_stdout") ||
		alEqual(nm, "rt_b_null") ||
		alEqual(nm, "rt_b_not") ||
		alEqual(nm, "rt_b_eq") ||
		alEqual(nm, "rt_div_zero") ||
		alEqual(nm, "rt_prim_oob") ||
		alEqual(nm, "rt_sb_stack_err") ||
		alEqual(nm, "rt_err_type") ||
		alEqual(nm, "rt_err_i64_val") ||
		alEqual(nm, "rt_err_not_num") ||
		alEqual(nm, "rt_err_pair") ||
		alEqual(nm, "rt_err_arity") ||
		alEqual(nm, "rt_err_notfn") ||
		alEqual(nm, "rt_b_fx_add") ||
		alEqual(nm, "rt_b_fx_sub") ||
		alEqual(nm, "rt_b_fx_mul") ||
		alEqual(nm, "rt_b_fx_div") ||
		alEqual(nm, "rt_b_fx_mod") ||
		alEqual(nm, "rt_b_fx_lt") ||
		alEqual(nm, "rt_b_fx_gt") ||
		alEqual(nm, "rt_b_fx_le") ||
		alEqual(nm, "rt_b_fx_ge") ||
		alEqual(nm, "rt_b_fx_eq") ||
		alEqual(nm, "rt_b_fxand") ||
		alEqual(nm, "rt_b_fxor") ||
		alEqual(nm, "rt_b_fxxor") ||
		alEqual(nm, "rt_b_fxshl") ||
		alEqual(nm, "rt_b_fxshr") ||
		alEqual(nm, "rt_b_string_length") ||
		alEqual(nm, "rt_b_char_code_at") ||
		alEqual(nm, "rt_b_string_eq_at") ||
		alEqual(nm, "rt_b_string_find") ||
		alEqual(nm, "rt_write_all") ||
		alEqual(nm, "rt_write_cstr"))
}

// True when every symbol in `u-refs` belongs to the minimal custom-CLI allowlist.
// local
func xaAirRtCliMinURefsOkP(refs any) any {
	if (refs == nil) {
		return true
	} else if alTruthy(xaAirRtCliMinURefOkP(alHead(refs))) {
		return xaAirRtCliMinURefsOkP(alTail(refs))
	} else {
		return nil
	}
}

// Append closed-world subtype and pool-kind aliases whose capability bit is clear in `bits` onto `acc`.
// local
func xaAirRtAppendSubElfAlts(bits any, acc any) any {
	a0 := func() any { if ((bits & 4) == 0) { return alCons(alCons("rt_b_f64_vec_set", "rt_lib_free_perm_slabs"), alCons(alCons("rt_b_f64_vec_ref", "rt_lib_free_perm_slabs"), alCons(alCons("rt_b_f64_vec_len", "rt_lib_free_perm_slabs"), acc))) }; return acc }()
	a1 := func() any { if ((bits & 8) == 0) { return alCons(alCons("rt_b_f32_vec_set", "rt_lib_release_msgs"), alCons(alCons("rt_b_f32_vec_ref", "rt_lib_release_msgs"), alCons(alCons("rt_b_f32_vec_len", "rt_lib_release_msgs"), a0))) }; return a0 }()
	a2 := func() any { if ((bits & 16) == 0) { return alCons(alCons("rt_b_i64_vec_set", "rt_lib_free_orphans_raw"), alCons(alCons("rt_b_i64_vec_ref", "rt_lib_free_orphans_raw"), alCons(alCons("rt_b_i64_vec_len", "rt_lib_free_orphans_raw"), a1))) }; return a1 }()
	a3 := func() any { if ((bits & 32) == 0) { return alCons(alCons("rt_b_i32_vec_set", "rt_lib_wake_actors"), alCons(alCons("rt_b_i32_vec_ref", "rt_lib_wake_actors"), alCons(alCons("rt_b_i32_vec_len", "rt_lib_wake_actors"), a2))) }; return a2 }()
	a4 := func() any { if ((bits & 64) == 0) { return alCons(alCons("rt_b_u8_vec_set", "rt_lib_evict_handshakes"), alCons(alCons("rt_b_u8_vec_ref", "rt_lib_evict_handshakes"), alCons(alCons("rt_b_u8_vec_len", "rt_lib_evict_handshakes"), a3))) }; return a3 }()
	a5 := func() any { if ((bits & 128) == 0) { return alCons(alCons("rt_b_slice_ref", "rt_lib_reap_all"), alCons(alCons("rt_b_slice_to_string", "rt_lib_reap_all"), alCons(alCons("rt_b_slice_to_symbol", "rt_lib_reap_all"), a4))) }; return a4 }()
	a6 := func() any { if ((bits & 256) == 0) { return alCons(alCons("rt_w1d_raws_at", "rt_lib_stop_pool"), alCons(alCons("rt_w1d_eq_cross_struct", "rt_lib_stop_pool"), a5)) }; return a5 }()
	a7 := func() any { if ((bits & 512) == 0) { return alCons(alCons("rt_b_pvec_get", "rt_lib_thr_key_set"), alCons(alCons("rt_b_pvec_set", "rt_lib_thr_key_set"), alCons(alCons("rt_b_pvec_len", "rt_lib_thr_key_set"), a6))) }; return a6 }()
	a8 := func() any { if ((bits & 1024) == 0) { return alCons(alCons("rt_w1d_map_put_unchecked", "rt_lib_thr_key_clear"), alCons(alCons("rt_w1d_hnode_eq", "rt_lib_thr_key_clear"), alCons(alCons("rt_w1d_hash_hnode", "rt_lib_thr_key_clear"), a7))) }; return a7 }()
	a9 := func() any { if ((bits & 2048) == 0) { return alCons(alCons("rt_w2p_pfold_chunk_entry", "rt_lib_attach_tc"), a8) }; return a8 }()
	if ((bits & 4096) == 0) {
		return alCons(alCons("rt_w2p_pmap_chunk_entry", "rt_lib_thread_detach"), a9)
	} else {
		return a9
	}
}

// True when any symbol in `refs` invokes `xa-try` (`rt_b_xa_try` / `rt_clo_xa_try`).
func xaAirRtRefsUseTryP(refs any) any {
	if (refs == nil) {
		return nil
	} else if alTruthy(func() any {
		nm := alHead(refs)
		return (stringp(nm) && (alEqual(nm, "rt_b_xa_try") || alEqual(nm, "rt_clo_xa_try")))
	}()) {
		return true
	} else {
		return xaAirRtRefsUseTryP(alTail(refs))
	}
}

// True when any symbol in `refs` interns or decodes symbols beyond static `t`.
func xaAirRtRefsUseSymP(refs any) any {
	if (refs == nil) {
		return nil
	} else if alTruthy(func() any {
		nm := alHead(refs)
		return (stringp(nm) &&
			(alEqual(nm, "rt_intern_buf") ||
				alEqual(nm, "rt_intern_buf_ptr") ||
				alEqual(nm, "rt_b_string_to_symbol") ||
				alEqual(nm, "rt_clo_string_to_symbol") ||
				alEqual(nm, "rt_b_sym") ||
				alEqual(nm, "rt_clo_sym") ||
				alEqual(nm, "rt_b_slice_to_symbol") ||
				alEqual(nm, "rt_clo_slice_to_symbol") ||
				alEqual(nm, "rt_str_range_to_sym") ||
				alEqual(nm, "rt_b_parse_lisp") ||
				alEqual(nm, "rt_clo_parse_lisp") ||
				alEqual(nm, "rt_cli_aln_file_arg") ||
				alEqual(nm, "rt_cli_aln_manifest")))
	}()) {
		return true
	} else {
		return xaAirRtRefsUseSymP(alTail(refs))
	}
}

// Append closed-world generic-CLI zero-arity and scalar-result aliases onto `acc`.
// local
func xaAirRtAppendCliZeroAlts(uAll any, cmod any, cliMainP any, allZeroP any, hasReplP any, scalarP any, cliArgsP any, ubits any, acc any) any {
	a0 := func() any { if (alTruthy(cliMainP) || alTruthy(hasReplP)) { return acc }; return alCons(alCons("rt_cli_run_repl", "rt_err_arity"), acc) }()
	a1 := func() any {
		if (alTruthy(cliMainP) || (!alTruthy(allZeroP))) {
			return a0
		} else {
			b0 := alCons(alCons("rt_cli_file_arg", "rt_err_arity"), alCons(alCons("rt_cli_aln_file_arg", "rt_err_arity"), alCons(alCons("rt_cli_aln_manifest", "rt_err_arity"), a0)))
			parseOff := (!(alTruthy(xaAirRtInListP("rt_b_parse_lisp", uAll))))
			consOff := alAnd(
				scalarP,
				func() any {
					return ((!alTruthy(cliArgsP)) && (!(alTruthy(xaAirRtInListP("rt_b_cons", uAll)))))
				},
			)
			cstrNoop := alAnd(
				consOff,
				func() any {
					return ((!(alTruthy(xaAirRtInListP("rt_b_sys_argv", uAll)))) &&
						(!(alTruthy(xaAirRtInListP("rt_w1s_str_from_cstr", uAll)))))
				},
			)
			b1 := func() any { if alTruthy(parseOff) { return alCons(alCons("rt_b_parse_lisp", func() any { if alTruthy(cstrNoop) { return "rt_cli_parse_zero_args_cstr" }; return "rt_cli_parse_zero_args" }()), alCons(alCons("rt_cli_args_list", "rt_cli_noop_id"), b0)) }; return b0 }()
			cstrOff := ((!(alTruthy(xaAirRtInListP("rt_cstr_to_num", uAll)))) &&
				((cmod == nil) || (xaCmodXcmbigord(cmod) == nil)))
			b2 := func() any { if alTruthy(cstrOff) { return alCons(alCons("rt_cstr_to_num", "rt_err_arity"), b1) }; return b1 }()
			s2nOff := alAnd(
				cstrOff,
				func() any {
					return alAnd(
						parseOff,
						func() any {
							return (((ubits & 1) == 0) &&
								(!(alTruthy(xaAirRtInListP("rt_b_string_to_number", uAll)))) &&
								(!(alTruthy(xaAirRtInListP("rt_b_int", uAll)))))
						},
					)
				},
			)
			b2b := func() any { if alTruthy(s2nOff) { return alCons(alCons("rt_b_string_to_number", "rt_err_arity"), b2) }; return b2 }()
			b3 := func() any { if alTruthy(consOff) { return alCons(alCons("rt_b_cons", "rt_err_arity"), b2b) }; return b2b }()
			b4 := func() any { if alTruthy(cstrNoop) { return alCons(alCons("rt_w1s_str_from_cstr", "rt_cli_noop_id"), b3) }; return b3 }()
			b5 := func() any { if (alTruthy(scalarP) && (!(alTruthy(xaAirRtInListP("rt_b_reverse", uAll))))) { return alCons(alCons("rt_b_reverse", "rt_cli_noop_id"), b4) }; return b4 }()
			b6 := func() any { if (alTruthy(scalarP) && (!(alTruthy(xaAirRtInListP("rt_b_car", uAll))))) { return alCons(alCons("rt_b_car", "rt_err_arity"), b5) }; return b5 }()
			if (alTruthy(scalarP) && (!(alTruthy(xaAirRtInListP("rt_b_cdr", uAll))))) {
				return alCons(alCons("rt_b_cdr", "rt_err_arity"), b6)
			} else {
				return b6
			}
		}
	}()
	if ((!alTruthy(cliMainP)) && alTruthy(allZeroP) && alTruthy(scalarP)) {
		return alCons(alCons("rt_cli_emit_result", "rt_cli_emit_result_scalar"), a1)
	} else {
		return a1
	}
}

// Build the compact standalone ELF alias list with full module/export/profile context (`u-all` = user+bclo+init refs).
func xaAirRtCompactElfAltsExt(uRefs any, uAll any, extraRoots any, daemonP any, cmod any, cliMainP any, allZeroP any, hasReplP any) any {
	uBoth := xaAppendFast(uRefs, uAll)
	parP := alOr(xaAirRtRefsUseParP(uBoth), func() any { return xaAirRtRefsUseParP(extraRoots) })
	tryP := alOr(parP, func() any { return xaAirRtRefsUseTryP(uBoth) })
	cloP := alOr(parP, func() any { return alOr(tryP, func() any { return xaAirRtRefsUseCloP(uBoth) }) })
	arenaP := alOr(parP, func() any { return xaAirRtRefsUseArenaP(uBoth) })
	cliArgsP := alOr(
		xaAirRtInListP("rt_b_cli_args", uBoth),
		func() any {
			return xaAirRtInListP("rt_clo_cli_args", uBoth)
		},
	)
	allZeroEff := alAnd(
		allZeroP,
		func() any {
			return (!(alTruthy(xaAirRtInListP("rt_w2s_jit_cli_exec", extraRoots))))
		},
	)
	a0 := xaAirRtStandaloneJitAlts()
	a1 := func() any { if alTruthy(parP) { return a0 }; return alCons(alCons("rt_sb_unlock_locks", "rt_sb_unlock_locks_nopar"), a0) }()
	a2 := func() any {
		if (alTruthy(parP) ||
			alTruthy(xaAirRtRefsUseApplyP(uBoth)) ||
			alTruthy(xaAirRtRefsUseApplyP(extraRoots))) {
			return a1
		} else if ((!alTruthy(cliMainP)) && alTruthy(allZeroP)) {
			return alCons(alCons("rt_apply_list", "rt_apply_list_zero"), a1)
		} else {
			return alCons(alCons("rt_apply_list", "rt_apply_list_plain"), a1)
		}
	}()
	a3 := func() any { if alTruthy(daemonP) { return a2 }; return alCons(alCons("rt_cli_run_comp_daemon", "rt_cli_no_comp_daemon"), a2) }()
	a3b := func() any { if ((!(cmod == nil)) && (xaCmodXcmprof(cmod) == nil)) { return alCons(alCons("rt_print_profile", "rt_print_profile_empty"), a3) }; return a3 }()
	a3c := func() any { if alTruthy(cloP) { return a3b }; return alCons(alCons("rt_err_arity_clo", "rt_err_arity"), a3b) }()
	a3d := func() any { if alTruthy(tryP) { return a3c }; return alCons(alCons("rt_fatal_str", "rt_fatal_str_plain"), a3c) }()
	ubits := xaAirRtDietScanBits(uBoth, 0)
	noConsts := ((!(cmod == nil)) &&
		(xaCmodXcmsymord(cmod) == nil) &&
		(xaCmodXcmbigord(cmod) == nil) &&
		(xaCmodXcmquos(cmod) == nil))
	scalarP := alAnd(
		(!alTruthy(parP)),
		func() any {
			return alAnd(
				(!alTruthy(tryP)),
				func() any {
					return alAnd(
						(!alTruthy(cloP)),
						func() any {
							return alAnd(
								(!alTruthy(arenaP)),
								func() any {
									return alAnd(
										noConsts,
										func() any {
											return alAnd(
												((ubits & 16383) == 0),
												func() any {
													return alAnd(((ubits & 16384) == 0), func() any { return xaAirRtCliMinURefsOkP(uBoth) })
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	a3e := xaAirRtAppendCliZeroAlts(
		uBoth,
		cmod,
		cliMainP,
		allZeroEff,
		hasReplP,
		scalarP,
		cliArgsP,
		ubits,
		a3d,
	)
	noSymP := alAnd(
		(!alTruthy(parP)),
		func() any {
			return alAnd(
				(!alTruthy(tryP)),
				func() any {
					return alAnd(
						alOr(cliMainP, func() any { return allZeroEff }),
						func() any {
							return ((!(cmod == nil)) && (xaCmodXcmsymord(cmod) == nil) && (!alTruthy(xaAirRtRefsUseSymP(uBoth))))
						},
					)
				},
			)
		},
	)
	a3f := func() any { if alTruthy(noSymP) { return alCons(alCons("rt_intern_buf", "rt_intern_t_only"), alCons(alCons("rt_w1s_gc_sweep_syms_2gen", "rt_freeze_noop"), a3e)) }; return a3e }()
	a3g := func() any {
		if (alTruthy(parP) || (!alTruthy(noConsts))) {
			return a3f
		} else if alTruthy(scalarP) {
			return alCons(alCons("rt_freeze_const_globals", "rt_freeze_noop"), a3f)
		} else {
			return alCons(alCons("rt_freeze_const_globals", "rt_freeze_soft_init"), a3f)
		}
	}()
	bits := func() any { if ((!alTruthy(cliMainP)) && (!alTruthy(allZeroP))) { return xaAirRtDietScanBits(extraRoots, ubits) }; return ubits }()
	if (!((bits & 16384) == 0)) {
		return a3g
	} else {
		a4 := func() any { if ((bits & 1) == 0) { return xaAppendFast(xaAirRtNoFltElfAlts(), a3g) }; return a3g }()
		a5 := func() any { if ((bits & 2) == 0) { return xaAppendFast(xaAirRtNoFutElfAlts(), a4) }; return a4 }()
		a6 := xaAirRtAppendSubElfAlts(bits, a5)
		if ((!alTruthy(arenaP)) &&
			(!alTruthy(parP)) &&
			(!alTruthy(tryP)) &&
			alTruthy(scalarP) &&
			(alTruthy(cliMainP) || alTruthy(allZeroEff))) {
			return xaAppendFast(xaAirRtCliMinElfAlts(), a6)
		} else {
			return a6
		}
	}
}

// Build the compact standalone ELF alias list (legacy 3-arg wrapper).
func xaAirRtCompactElfAlts(uRefs any, extraRoots any, daemonP any) any {
	return xaAirRtCompactElfAltsExt(uRefs, nil, extraRoots, daemonP, nil, nil, nil, true)
}

// Append closed-world subtype and pool-kind aliases onto `acc` for relocatable `.o`/`.obj` builds (routes dead
// branches directly to `rt_err_type` rather than static-only `rt_lib_*` stubs).
// local
func xaAirRtAppendSubObjAlts(bits any, acc any) any {
	a0 := func() any { if ((bits & 4) == 0) { return alCons(alCons("rt_b_f64_vec_set", "rt_err_type"), alCons(alCons("rt_b_f64_vec_ref", "rt_err_type"), alCons(alCons("rt_b_f64_vec_len", "rt_err_type"), acc))) }; return acc }()
	a1 := func() any { if ((bits & 8) == 0) { return alCons(alCons("rt_b_f32_vec_set", "rt_err_type"), alCons(alCons("rt_b_f32_vec_ref", "rt_err_type"), alCons(alCons("rt_b_f32_vec_len", "rt_err_type"), a0))) }; return a0 }()
	a2 := func() any { if ((bits & 16) == 0) { return alCons(alCons("rt_b_i64_vec_set", "rt_err_type"), alCons(alCons("rt_b_i64_vec_ref", "rt_err_type"), alCons(alCons("rt_b_i64_vec_len", "rt_err_type"), a1))) }; return a1 }()
	a3 := func() any { if ((bits & 32) == 0) { return alCons(alCons("rt_b_i32_vec_set", "rt_err_type"), alCons(alCons("rt_b_i32_vec_ref", "rt_err_type"), alCons(alCons("rt_b_i32_vec_len", "rt_err_type"), a2))) }; return a2 }()
	a4 := func() any { if ((bits & 64) == 0) { return alCons(alCons("rt_b_u8_vec_set", "rt_err_type"), alCons(alCons("rt_b_u8_vec_ref", "rt_err_type"), alCons(alCons("rt_b_u8_vec_len", "rt_err_type"), a3))) }; return a3 }()
	a5 := func() any { if ((bits & 128) == 0) { return alCons(alCons("rt_b_slice_ref", "rt_err_type"), alCons(alCons("rt_b_slice_to_string", "rt_err_type"), alCons(alCons("rt_b_slice_to_symbol", "rt_err_type"), a4))) }; return a4 }()
	a6 := func() any { if ((bits & 256) == 0) { return alCons(alCons("rt_w1d_raws_at", "rt_err_type"), alCons(alCons("rt_w1d_eq_cross_struct", "rt_err_type"), a5)) }; return a5 }()
	a7 := func() any { if ((bits & 512) == 0) { return alCons(alCons("rt_b_pvec_get", "rt_err_type"), alCons(alCons("rt_b_pvec_set", "rt_err_type"), alCons(alCons("rt_b_pvec_len", "rt_err_type"), a6))) }; return a6 }()
	a8 := func() any { if ((bits & 1024) == 0) { return alCons(alCons("rt_w1d_map_put_unchecked", "rt_err_type"), alCons(alCons("rt_w1d_hnode_eq", "rt_err_type"), alCons(alCons("rt_w1d_hash_hnode", "rt_err_type"), a7))) }; return a7 }()
	a9 := func() any { if ((bits & 2048) == 0) { return alCons(alCons("rt_w2p_pfold_chunk_entry", "rt_err_type"), a8) }; return a8 }()
	if ((bits & 4096) == 0) {
		return alCons(alCons("rt_w2p_pmap_chunk_entry", "rt_err_type"), a9)
	} else {
		return a9
	}
}

// True when any symbol in `refs` enters an arena (`rt_arena_enter`).
// local
func xaAirRtRefsUseArenaP(refs any) any {
	if (refs == nil) {
		return nil
	} else if alEqual(alHead(refs), "rt_arena_enter") {
		return true
	} else {
		return xaAirRtRefsUseArenaP(alTail(refs))
	}
}

// Build closed-world compact aliases for relocatable `.o`/Mach-O/Win64 `.obj` objects with module context.
func xaAirRtCompactObjAltsExt(uRefs any, extraRoots any, libP any, hasFfi any, allValP any, ffiFltP any, cmod any) any {
	parP := alOr(xaAirRtRefsUseParP(uRefs), func() any { return xaAirRtRefsUseParP(extraRoots) })
	tryP := alOr(
		parP,
		func() any {
			return alOr(xaAirRtRefsUseTryP(uRefs), func() any { return xaAirRtRefsUseTryP(extraRoots) })
		},
	)
	cloP := alOr(
		parP,
		func() any {
			return alOr(
				tryP,
				func() any {
					return alOr(xaAirRtRefsUseCloP(uRefs), func() any { return xaAirRtRefsUseCloP(extraRoots) })
				},
			)
		},
	)
	arenaP := alOr(
		parP,
		func() any {
			return alOr(xaAirRtRefsUseArenaP(uRefs), func() any { return xaAirRtRefsUseArenaP(extraRoots) })
		},
	)
	a0 := xaAppendFast(
		xaAirRtStandaloneJitAlts(),
		xaAppendFast(
			xaAirRtNonjitSbAlts(),
			[]any{alCons("rt_ffi_sb_cap_val", "rt_err_type"), alCons("rt_ffi_sb_cap_i64", "rt_err_type")},
		),
	)
	a1 := func() any { if alTruthy(parP) { return a0 }; return xaAppendFast(xaAirRtCompactNoparAlts(), a0) }()
	i64ErrP := alOr(
		xaAirRtInListP("rt_err_i64_val", uRefs),
		func() any {
			return xaAirRtInListP("rt_err_i64_val", extraRoots)
		},
	)
	a2 := func() any { if alTruthy(cloP) { return a1 }; return alCons(alCons("rt_err_arity_clo", "rt_err_arity"), a1) }()
	a2a := func() any { if alTruthy(i64ErrP) { return a2 }; return alCons(alCons("rt_err_i64_msg", "rt_err_type"), a2) }()
	a2b := func() any {
		if alTruthy(arenaP) {
			return a2a
		} else {
			return xaAppendFast(
				[]any{
					alCons("rt_arena_unwind_to", "rt_aot_jit_unwind"),
					alCons("rt_arena_unwind_to_depth", "rt_aot_jit_unwind"),
					alCons("rt_w1s_sync_arenas", "rt_aot_jit_unwind"),
					alCons("rt_w1s_arena_grow", "rt_lib_stop_threads_nopar"),
				},
				a2a,
			)
		}
	}()
	a2c := func() any { if (alTruthy(libP) || alTruthy(hasFfi) || alTruthy(parP) || alTruthy(tryP)) { return a2b }; return alCons(alCons("rt_fatal_str", "rt_fatal_str_plain"), a2b) }()
	noConsts := ((!(cmod == nil)) &&
		(xaCmodXcmsymord(cmod) == nil) &&
		(xaCmodXcmbigord(cmod) == nil) &&
		(xaCmodXcmquos(cmod) == nil))
	noSymP := ((!alTruthy(parP)) &&
		(!alTruthy(tryP)) &&
		(!alTruthy(allValP)) &&
		(!(cmod == nil)) &&
		(xaCmodXcmsymord(cmod) == nil) &&
		(!alTruthy(xaAirRtRefsUseSymP(uRefs))) &&
		(!alTruthy(xaAirRtRefsUseSymP(extraRoots))))
	a2d := func() any { if alTruthy(noSymP) { return alCons(alCons("rt_intern_buf", "rt_intern_t_only"), alCons(alCons("rt_w1s_gc_sweep_syms_2gen", "rt_freeze_noop"), a2c)) }; return a2c }()
	bits0 := xaAirRtDietScanBits(extraRoots, xaAirRtDietScanBits(uRefs, 0))
	bits := func() any { if alTruthy(ffiFltP) { return (bits0 | 1) }; return bits0 }()
	noAllocP := alAnd(
		noConsts,
		func() any {
			return alAnd(
				(!alTruthy(parP)),
				func() any {
					return alAnd(
						(!alTruthy(tryP)),
						func() any {
							return alAnd(
								(!alTruthy(cloP)),
								func() any {
									return alAnd(
										(!alTruthy(arenaP)),
										func() any {
											return alAnd(
												(!alTruthy(allValP)),
												func() any {
													return alAnd(
														(!alTruthy(ffiFltP)),
														func() any {
															return alAnd(((bits0 & 16383) == 0), func() any { return xaAirRtCliMinURefsOkP(uRefs) })
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	noFrzP := alAnd(
		(!alTruthy(parP)),
		func() any {
			return alAnd(
				noConsts,
				func() any {
					return alOr(
						(!alTruthy(libP)),
						func() any {
							return alAnd(noSymP, func() any { return (xaCmodXcmtops(cmod) == nil) })
						},
					)
				},
			)
		},
	)
	a2e := func() any {
		if (!alTruthy(noFrzP)) {
			return a2d
		} else if alTruthy(noAllocP) {
			return alCons(alCons("rt_freeze_const_globals", "rt_freeze_noop"), a2d)
		} else {
			return alCons(alCons("rt_freeze_const_globals", "rt_freeze_soft_init"), a2d)
		}
	}()
	if (!((bits & 16384) == 0)) {
		return a2e
	} else {
		a3 := func() any { if ((bits & 2) == 0) { return xaAppendFast(xaAirRtNoFutElfAlts(), a2e) }; return a2e }()
		if alTruthy(allValP) {
			return a3
		} else {
			a4 := func() any { if ((bits & 1) == 0) { return xaAppendFast(xaAirRtNoFltElfAlts(), a3) }; return a3 }()
			return xaAirRtAppendSubObjAlts(bits, a4)
		}
	}
}

// Build closed-world compact aliases for relocatable `.o`/Mach-O/Win64 `.obj` objects (legacy 5-arg wrapper).
func xaAirRtCompactObjAlts(uRefs any, extraRoots any, libP any, allValP any, ffiFltP any) any {
	return xaAirRtCompactObjAltsExt(uRefs, extraRoots, libP, libP, allValP, ffiFltP, nil)
}

// Combined compact alternative list (JIT + no-par + non-JIT sandbox + no-closure-call arity stub) for object backends.
func xaAirRtCompactAllAlts() any {
	return alCons(alCons("rt_err_arity_clo", "rt_err_arity"), xaAppendFast(
		xaAirRtStandaloneJitAlts(),
		xaAppendFast(
			xaAirRtCompactNoparAlts(),
			xaAppendFast(xaAirRtNonjitSbAlts(), xaAirRtNoFutElfAlts()),
		),
	))
}

// True when a runtime symbol name can invoke a closure indirectly through `rt_call_clo` / `rt_call_clo_vec`.
// local
func xaAirRtRefUsesCloP(nm any) any {
	return alAnd(
		stringp(nm),
		func() any {
			return alOr(
				alEqual(nm, "rt_call_clo"),
				func() any {
					return alOr(
						alEqual(nm, "rt_call_clo_vec"),
						func() any {
							return alOr(
								alEqual(nm, "rt_b_apply"),
								func() any {
									return alOr(
										alEqual(nm, "rt_b_funcall"),
										func() any {
											return alOr(
												alEqual(nm, "rt_b_xa_try"),
												func() any {
													return alOr(
														alEqual(nm, "rt_b_map_fold"),
														func() any {
															return alOr(alEqual(nm, "rt_b_pvec_fold"), func() any { return xaAirRtRefUsesParP(nm) })
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// True when any symbol in `refs` can invoke a closure indirectly.
// local
func xaAirRtRefsUseCloP(refs any) any {
	if (refs == nil) {
		return nil
	} else if alTruthy(xaAirRtRefUsesCloP(alHead(refs))) {
		return true
	} else {
		return xaAirRtRefsUseCloP(alTail(refs))
	}
}

// True when a runtime symbol name can initialize or spawn actors, nodes, futures, work-steal pool workers, or ACR threads.
// local
func xaAirRtRefUsesParP(nm any) any {
	return alAnd(
		stringp(nm),
		func() any {
			return alOr(
				stringEqAt(nm, 0, "rt_b_spawn"),
				func() any {
					return alOr(
						stringEqAt(nm, 0, "rt_b_send"),
						func() any {
							return alOr(
								stringEqAt(nm, 0, "rt_b_recv"),
								func() any {
									return alOr(
										stringEqAt(nm, 0, "rt_b_self"),
										func() any {
											return alOr(
												stringEqAt(nm, 0, "rt_b_monitor"),
												func() any {
													return alOr(
														stringEqAt(nm, 0, "rt_b_node_"),
														func() any {
															return alOr(
																stringEqAt(nm, 0, "rt_b_par_"),
																func() any {
																	return alOr(
																		stringEqAt(nm, 0, "rt_b_pmap"),
																		func() any {
																			return alOr(
																				stringEqAt(nm, 0, "rt_b_pfold"),
																				func() any {
																					return alOr(
																						stringEqAt(nm, 0, "rt_b_future"),
																						func() any {
																							return alOr(
																								stringEqAt(nm, 0, "rt_b_force"),
																								func() any {
																									return alOr(
																										stringEqAt(nm, 0, "rt_b_make_pid"),
																										func() any {
																											return alOr(
																												stringEqAt(nm, 0, "rt_acr_"),
																												func() any {
																													return alOr(
																														stringEqAt(nm, 0, "rt_pal_thread_"),
																														func() any {
																															return (alEqual(nm, "rt_w2p_enter_multicore") || alEqual(nm, "rt_w2p_pool_init"))
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// True when any symbol in `refs` can spawn runtime concurrency threads (actors, nodes, futures, or pool).
func xaAirRtRefsUseParP(refs any) any {
	if (refs == nil) {
		return nil
	} else if alTruthy(xaAirRtRefUsesParP(alHead(refs))) {
		return true
	} else {
		return xaAirRtRefsUseParP(alTail(refs))
	}
}

// True when any `(orig . alt)` edge in `alts` targets routine `tgt`.
// local
func xaAirRtAltsHasTargetP(alts any, tgt any) any {
	if (alts == nil) {
		return nil
	} else if alEqual(alTail(alHead(alts)), tgt) {
		return true
	} else {
		return xaAirRtAltsHasTargetP(alTail(alts), tgt)
	}
}

// Apply raw alias edges onto `(recs . aliases)` without adding implicit non-JIT defaults.
// local
func xaAirRtApplyAliasEdges(alts any, recs any, aliases any) any {
	if (alts == nil) {
		return alCons(recs, aliases)
	} else {
		edge := alHead(alts)
		return xaAirRtApplyAliasEdges(
			alTail(alts),
			func() any { if (recs == nil) { return nil }; return alDel(recs, alHead(edge)) }(),
			xaSbPut(alHead(edge), alTail(edge), aliases),
		)
	}
}

// Override old entry names for the runtime dependency walk. When `alts` is non-nil (any non-JIT standalone or
// compact object build), also installs the unconditional non-JIT sandbox-mode-2 aliases and (when no-par is active)
// `rt_w1s_fut_weak_sweep -> rt_lib_actor_detach_nopar` so wave preparation and selection stay identical.
func xaAirRtStandaloneJitAliases(alts any, recs any, aliases any) any {
	if (alts == nil) {
		return alCons(recs, aliases)
	} else {
		base := xaAirRtNonjitSbAlts()
		base1 := func() any { if alTruthy(xaAirRtAltsHasTargetP(alts, "rt_sb_unlock_locks_nopar")) { return alCons(alCons("rt_w1s_fut_weak_sweep", "rt_lib_actor_detach_nopar"), base) }; return base }()
		p0 := xaAirRtApplyAliasEdges(base1, recs, aliases)
		return xaAirRtApplyAliasEdges(alts, alHead(p0), alTail(p0))
	}
}

// Select reachable raw routines. A non-nil link mode also trims portable data; `compact` selects no-JIT
// alternatives, and `compact-lib` (or `(compact-lib . alts)`) additionally drops unused error/arena/concurrency roots
// for `--lib` objects. Always preserve complete signatures and the original ABI labels.
func xaAirRtShakenRawFromRefsOpts(target any, uRefs any, extraRoots any, linkMode any, index any) any {
	forms := xaAirRtFullMergedFormsFor(target)
	maps := xaAirRtRawBuildMapsAndLbls(
		forms,
		map[any]any{},
		map[any]any{},
		xaAirRtDefaultSigs(),
		nil,
		map[any]any{},
	)
	bodyM := nth(0, maps)
	aliasM0 := nth(1, maps)
	sigs := nth(2, maps)
	errRoots := nth(3, maps)
	lblMap := xaAirRtAddTrampLbls(nth(4, maps))
	clP := (alEq(linkMode, alSym("compact-lib")) ||
		(pairp(linkMode) && alEq(alHead(linkMode), alSym("compact-lib"))))
	cmpP := alOr(
		clP,
		func() any {
			return (alEq(linkMode, alSym("compact")) ||
				(pairp(linkMode) && alEq(alHead(linkMode), alSym("compact"))))
		},
	)
	clCloP := alAnd(
		clP,
		func() any {
			return alOr(xaAirRtRefsUseCloP(uRefs), func() any { return xaAirRtRefsUseCloP(extraRoots) })
		},
	)
	coreRoots := func() any {
		if alTruthy(clP) {
			if alTruthy(clCloP) {
				return alCons("rt_err_arity_clo", xaAirRtCompactLibCoreRoots())
			} else {
				return xaAirRtCompactLibCoreRoots()
			}
		} else if alTruthy(cmpP) {
			return xaAirRtCompactCoreRoots()
		} else {
			return xaAirRtShakeCoreRoots()
		}
	}()
	wl0 := func() any { if alTruthy(cmpP) { return xaRevPrepend(coreRoots, xaRevPrepend(extraRoots, uRefs)) }; return xaRevPrepend(errRoots, xaRevPrepend(coreRoots, xaRevPrepend(extraRoots, uRefs))) }()
	alts := func() any {
		if (pairp(linkMode) &&
			(alEq(alHead(linkMode), alSym("compact")) || alEq(alHead(linkMode), alSym("compact-lib")))) {
			return alTail(linkMode)
		} else if alTruthy(clP) {
			a0 := func() any { if (alTruthy(xaAirRtRefsUseParP(uRefs)) || alTruthy(xaAirRtRefsUseParP(extraRoots))) { return xaAirRtStandaloneJitAlts() }; return xaAppendFast(xaAirRtStandaloneJitAlts(), xaAirRtCompactNoparAlts()) }()
			if alTruthy(clCloP) {
				return a0
			} else {
				return alCons(alCons("rt_err_arity_clo", "rt_err_arity"), a0)
			}
		} else if alEq(linkMode, alSym("compact")) {
			if (alTruthy(xaAirRtRefsUseParP(uRefs)) || alTruthy(xaAirRtRefsUseParP(extraRoots))) {
				return xaAirRtStandaloneJitAlts()
			} else {
				return xaAppendFast(xaAirRtStandaloneJitAlts(), xaAirRtCompactNoparAlts())
			}
		} else {
			return nil
		}
	}()
	aliasM := func() any { if (alts == nil) { return aliasM0 }; return alTail(xaAirRtStandaloneJitAliases(alts, nil, aliasM0)) }()
	bcloTbl := xaAirRtBcloTable()
	visited := func() any { if alTruthy(linkMode) { return xaAirRtRawWorklistIndexed(wl0, map[any]any{}, aliasM, bodyM, target, bcloTbl, index) }; return xaAirRtRawWorklist(wl0, map[any]any{}, aliasM, bodyM, target, bcloTbl) }()
	keptForms0 := xaAirRtRawFilterForms(forms, visited, nil)
	keptForms := func() any {
		if alTruthy(xaAirRtStaticTargetP(target)) {
			return xaAirRtDropPalData(
				keptForms0,
				xaAirRtPalDataLabelSet(xaAirRtPalData(), map[any]any{}),
				(!(xaSbGet("rt_ffi_trap_msg", visited) == nil)),
				nil,
			)
		} else {
			return keptForms0
		}
	}()
	dr := xaAirRtSplitModItems(keptForms, nil, nil)
	return []any{
		func() any { if alTruthy(linkMode) { return xaAirRtRawLiveData(alHead(dr), visited, nil) }; return alHead(dr) }(),
		alTail(dr),
		sigs,
		lblMap,
		visited,
	}
}

// Pre-shakes raw merged runtime routines before lowering with an explicit `link-mode`, returning (rt-mod . full-lbl-map).
func xaAirRtShakenModFromRefsMode(target any, uRefs any, extraRoots any, fixEffP any, linkMode any) any {
	raw := xaAirRtShakenRawFromRefsOpts(target, uRefs, extraRoots, linkMode, nil)
	fns0 := xaAirRtLowerRoutines(nth(1, raw), target, nth(2, raw))
	fns := func() any { if alTruthy(fixEffP) { return xaAirLFixEffectsOpts(fns0, true) }; return fns0 }()
	return alCons(xaAirMkMod("xa_rt_full", nth(0, raw), fns, []any{"privileged"}), nth(3, raw))
}

// Pre-shakes raw merged runtime routines before lowering to skip dead routines, returning (rt-mod . full-lbl-map).
func xaAirRtShakenModFromRefsOpts(target any, uRefs any, extraRoots any, fixEffP any) any {
	return xaAirRtShakenModFromRefsMode(target, uRefs, extraRoots, fixEffP, nil)
}

// Split the target's complete runtime without lowering it, including its platform-specific stubs.
func xaAirRtFullRawAndLblMapFor(target any) any {
	forms := xaAirRtFullMergedFormsFor(target)
	sigs := xaAirRtScanModSigs(forms, xaAirRtDefaultSigs())
	dr := xaAirRtSplitModItems(forms, nil, nil)
	return []any{
		alHead(dr),
		alTail(dr),
		sigs,
		xaAirRtAddTrampLbls(xaAirRtHdrLblLoop(forms, map[any]any{})),
	}
}

// Select the x86-64 SysV raw runtime for the template generator and stock x86-64 linker.
func xaAirRtFullRawAndLblMap() any {
	return xaAirRtFullRawAndLblMapFor("x86-64")
}

// Analyze feature preconditions over the entire x86-64 runtime, never an individually compiled routine.
func xaAirRtFpreTable() any {
	return xaBeX64FpxPreconds(alHead(xaAirRtFullModAndLblMap("x86-64")))
}

// Give raw backend regression fixtures the same exact numeric leaves as the production runtime.
func xaAirRtLinkFixture(user any) any {
	rt := xaAirRtFullModAndLblMap("x86-64")
	fns := xaAirModFuncs(alHead(rt))
	maps := xaAirRtShakeBuildRtMaps(fns, map[any]any{}, map[any]any{}, nil)
	roots := xaAirRtShakeScanModFns(xaAirModFuncs(user), nil)
	live := xaAirRtShakeWorklist(roots, map[any]any{}, nth(1, maps), alHead(maps))
	kept := xaAirLFixEffectsOpts(xaAirRtShakeFilterFns(fns, live, nil), true)
	return alCons(xaAirMkMod(
		xaAirModName(user),
		xaAirModData(user),
		xaAppendFast(xaAirModFuncs(user), kept),
		xaAirModAttrs(user),
	), alTail(rt))
}

// Builds a name -> t membership map over raw (routine ...) forms (stands in for lowered-function lookups).
func xaAirRtRformNamesMap(rforms any, m any) any {
	if (rforms == nil) {
		return m
	} else {
		nm := xaAirRtRoutineName(alHead(rforms))
		return xaAirRtRformNamesMap(
			alTail(rforms),
			func() any { if stringp(nm) { return xaSbPut(nm, true, m) }; return m }(),
		)
	}
}

// Returns one lowered function's distinct builtin-closure labels in first-occurrence order (per-function slice
// of `xa-air-rt-collect-fns-bclos`, so parallel workers can scan their own functions).
func xaAirRtFnBcloList(fn any, tbl any) any {
	blks := xaAirFnBlocks(fn)
	return reverse(alTail(xaAirRtCollectBlksBclos(blks, 0, xaAirVNblks(blks), tbl, map[any]any{}, nil)))
}

// Per-function builtin-closure label lists for a lowered function list (module order).
func xaAirRtFnsBcloLists(fns any, tbl any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		return xaAirRtFnsBcloLists(alTail(fns), tbl, alCons(xaAirRtFnBcloList(alHead(fns), tbl), acc))
	}
}

// Appends the not-yet-seen labels of one ordered label list onto a (seen . acc-rev) accumulator pair.
func xaAirRtMergeBcloList(xs any, seen any, acc any) any {
	if (xs == nil) {
		return alCons(seen, acc)
	} else if alTruthy(xaSbHasP(alHead(xs), seen)) {
		return xaAirRtMergeBcloList(alTail(xs), seen, acc)
	} else {
		return xaAirRtMergeBcloList(alTail(xs), xaSbPut(alHead(xs), true, seen), alCons(alHead(xs), acc))
	}
}

// Folds per-function builtin-closure lists (in module function order) into a global (seen . acc-rev) pair,
// matching a sequential `xa-air-rt-collect-fns-bclos` scan of the same functions.
func xaAirRtMergeFnBcloLists(lists any, seen any, acc any) any {
	if (lists == nil) {
		return alCons(seen, acc)
	} else {
		m := xaAirRtMergeBcloList(alHead(lists), seen, acc)
		return xaAirRtMergeFnBcloLists(alTail(lists), alHead(m), alTail(m))
	}
}

// Same result as `xa-air-rt-collect-bclo-refs` for a runtime module whose functions were scanned per function
// (`fn-lists`, module order) instead of materialized: then data, `cmod` data and `cmod` quotes are scanned.
func xaAirRtBcloRefsFromFnLists(fnLists any, data any, cmod any, tbl any) any {
	r0 := xaAirRtMergeFnBcloLists(fnLists, map[any]any{}, nil)
	r1 := xaAirRtScanSexpBclos(data, tbl, alHead(r0), alTail(r0))
	r2 := func() any { if (cmod == nil) { return r1 }; return xaAirRtScanSexpBclos(xaCmodXcmdata(cmod), tbl, alHead(r1), alTail(r1)) }()
	r3 := func() any { if (cmod == nil) { return r2 }; return xaAirRtScanSexpBclos(xaCmodXcmquos(cmod), tbl, alHead(r2), alTail(r2)) }()
	return reverse(alTail(r3))
}

// Pre-shakes and lowers the portable runtime from a user AIR module's references with explicit link mode.
func xaAirRtShakenModAndLblMapMode(target any, userLmod any, extraRoots any, fixEffP any, linkMode any) any {
	uRefs := func() any { if (userLmod == nil) { return nil }; return xaAirRtShakeScanModFns(xaAirModFuncs(userLmod), nil) }()
	return xaAirRtShakenModFromRefsMode(target, uRefs, extraRoots, fixEffP, linkMode)
}

// Pre-shakes and lowers the portable runtime from a user AIR module's references with optional effect fixup.
func xaAirRtShakenModAndLblMapOpts(target any, userLmod any, extraRoots any, fixEffP any) any {
	return xaAirRtShakenModAndLblMapMode(target, userLmod, extraRoots, fixEffP, nil)
}

// Pre-shakes and lowers the portable runtime (without effect fixup) together with its full label map.
func xaAirRtShakenModAndLblMap(target any, userLmod any, extraRoots any) any {
	return xaAirRtShakenModAndLblMapOpts(target, userLmod, extraRoots, nil)
}

// Returns only the pre-shaken lowered AIR runtime module for a user program and extra roots.
func xaAirRtShakenMod(target any, userLmod any, extraRoots any) any {
	return alHead(xaAirRtShakenModAndLblMapOpts(target, userLmod, extraRoots, nil))
}

// Deduplicates runtime symbol names while preserving stable export order for the JIT symbol table.
func xaAirRtJitSymsDedup(xs any, seen any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		s := alHead(xs)
		if (stringp(s) && (xaSbGet(s, seen) == nil)) {
			return xaAirRtJitSymsDedup(alTail(xs), xaSbPut(s, true, seen), alCons(s, acc))
		} else {
			return xaAirRtJitSymsDedup(alTail(xs), seen, acc)
		}
	}
}

// Emits rt_tail_guard_chk, the standalone return-value check of the x86-64 tail guard: rax = return value
// (preserved), r11 = guard code (0..21); clears gs:224 (MV marker) and clobbers only r10/r11.
// local
func xaAirRtEmitTailGuardChkX64Onto(acc any) any {
	return xaAsm(
		acc,
		label("rt_tail_guard_chk"),
		movGsi64(224, 0),
		cmpRi(11, 0),
		jcc("e", ".Lrt_tg_ok"),
		cmpRi(11, 1),
		jcc("ne", ".Lrt_tg_c6"),
		testRi(0, 7),
		jcc("e", ".Lrt_tg_ok"),
		movRr(7, 0),
		movRr(6, 0),
		jmp("rt_err_i64_val"),
		label(".Lrt_tg_c6"),
		cmpRi(11, 6),
		jcc("ne", ".Lrt_tg_c17"),
		cmpRi(0, 7),
		jcc("e", ".Lrt_tg_ok"),
		movRr(10, 0),
		andRi(10, 7),
		cmpRi(10, 1),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_c17"),
		cmpRi(11, 17),
		jcc("ne", ".Lrt_tg_c7"),
		movRr(10, 0),
		andRi(10, 7),
		cmpRi(10, 0),
		jcc("e", ".Lrt_tg_ok"),
		cmpRi(10, 6),
		jcc("e", ".Lrt_tg_ok"),
		cmpRi(10, 5),
		jcc("ne", "rt_err_type"),
		movRm(10, 0, -5),
		andRi(10, 248),
		cmpRi(10, 216),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_c7"),
		cmpRi(11, 7),
		jcc("ne", ".Lrt_tg_tags"),
		movRr(10, 0),
		andRi(10, 7),
		cmpRi(10, 5),
		jcc("ne", "rt_err_type"),
		movRm(10, 0, -5),
		andRi(10, 248),
		cmpRi(10, 104),
		jcc("e", ".Lrt_tg_ok"),
		cmpRi(10, 120),
		jcc("e", ".Lrt_tg_ok"),
		cmpRi(10, 152),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_tags"),
		movRr(10, 0),
		andRi(10, 7),
		cmpRi(11, 3),
		jcc("ne", ".Lrt_tg_t4"),
		cmpRi(10, 2),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_t4"),
		cmpRi(11, 4),
		jcc("ne", ".Lrt_tg_t5"),
		cmpRi(10, 3),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_t5"),
		cmpRi(11, 5),
		jcc("ne", ".Lrt_tg_t9"),
		cmpRi(10, 1),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_t9"),
		cmpRi(11, 9),
		jcc("ne", ".Lrt_tg_t18"),
		cmpRi(10, 4),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_t18"),
		cmpRi(11, 18),
		jcc("ne", ".Lrt_tg_sub"),
		cmpRi(10, 6),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_sub"),
		cmpRi(10, 5),
		jcc("ne", "rt_err_type"),
		movRm(10, 0, -5),
		andRi(10, 248),
		cmpRi(11, 2),
		jcc("ne", ".Lrt_tg_s8"),
		cmpRi(10, 216),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s8"),
		cmpRi(11, 8),
		jcc("ne", ".Lrt_tg_s10"),
		cmpRi(10, 168),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s10"),
		cmpRi(11, 10),
		jcc("ne", ".Lrt_tg_s11"),
		cmpRi(10, 200),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s11"),
		cmpRi(11, 11),
		jcc("ne", ".Lrt_tg_s12"),
		cmpRi(10, 72),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s12"),
		cmpRi(11, 12),
		jcc("ne", ".Lrt_tg_s13"),
		cmpRi(10, 136),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s13"),
		cmpRi(11, 13),
		jcc("ne", ".Lrt_tg_s14"),
		cmpRi(10, 56),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s14"),
		cmpRi(11, 14),
		jcc("ne", ".Lrt_tg_s15"),
		cmpRi(10, 88),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s15"),
		cmpRi(11, 15),
		jcc("ne", ".Lrt_tg_s16"),
		cmpRi(10, 184),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s16"),
		cmpRi(11, 16),
		jcc("ne", ".Lrt_tg_s19"),
		cmpRi(10, 248),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s19"),
		cmpRi(11, 19),
		jcc("ne", ".Lrt_tg_s20"),
		cmpRi(10, 176),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s20"),
		cmpRi(11, 20),
		jcc("ne", ".Lrt_tg_s21"),
		cmpRi(10, 120),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s21"),
		cmpRi(11, 21),
		jcc("ne", ".Lrt_tg_s22"),
		cmpRi(10, 152),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_s22"),
		cmpRi(11, 22),
		jcc("ne", "rt_err_type"),
		cmpRi(10, 64),
		jcc("e", ".Lrt_tg_ok"),
		jmp("rt_err_type"),
		label(".Lrt_tg_ok"),
		ret(),
	)
}

// Emits the x86-64 O(1)-stack return-guard and MV-truncation trampoline (`rt_tail_guard`, `rt_tail_guard_ret`,
// `rt_tail_guard_chk`) onto an xa-asm accumulator.
// Entry (via jmp after caller epilogue): rdi..r9 = args 0..5, r10 = clo, r11 = target code addr,
// rax = guard code (0 = MV truncation only, 1..22 = primitive type guard + MV truncation).
// Pushes at most one 0-GC-slot frame ([rbp-8] = 0, [rbp-16] = 47-bit exact-order guard state):
//   bits  2..22: mask_B  (non-fix guards inner to the most recent fix guard)
//   bit   23   : has_fix (whether code 1 / i64 guard is active)
//   bits 24..46: mask_A  (non-fix guards outer to the most recent fix guard, shifted by 24)
func xaAirRtEmitTailGuardX64Onto(acc any) any {
	return xaAsm(
		acc,
		label("rt_tail_guard"),
		push(0),
		push(1),
		push(7),
		leaRip(7, "rt_tail_guard_ret"),
		movRm(1, 4, 24),
		cmpRr(1, 7),
		jcc("ne", ".Lrt_tg_push_new"),
		cmpRi(0, 0),
		jcc("e", ".Lrt_tg_go"),
		cmpRi(0, 1),
		jcc("ne", ".Lrt_tg_upd_b"),
		movRm(1, 4, 32),
		movRr(7, 1),
		andRi(7, 8388604),
		shlRi(7, 24),
		andRi(1, -8388608),
		orRr(1, 7),
		orRi(1, 8388608),
		movMr(4, 32, 1),
		jmp(".Lrt_tg_go"),
		label(".Lrt_tg_upd_b"),
		movRr(1, 0),
		movRi(7, 1),
		shlRcl(7),
		movRm(1, 4, 32),
		orRr(1, 7),
		movMr(4, 32, 1),
		label(".Lrt_tg_go"),
		pop(7),
		pop(1),
		pop(0),
		jmpR(11),
		label(".Lrt_tg_push_new"),
		cmpRi(0, 0),
		jcc("e", ".Lrt_tg_push"),
		cmpRi(0, 1),
		jcc("ne", ".Lrt_tg_init_b"),
		movRi(0, 8388608),
		jmp(".Lrt_tg_push"),
		label(".Lrt_tg_init_b"),
		movRr(1, 0),
		movRi(0, 1),
		shlRcl(0),
		label(".Lrt_tg_push"),
		pop(7),
		pop(1),
		addRi(4, 8),
		push(5),
		movRr(5, 4),
		pushI(0),
		push(0),
		callR(11),
		label("rt_tail_guard_ret"),
		movRm(11, 5, -16),
		andRi(11, 8388604),
		call(".Lrt_tg_chk_mask"),
		movRm(11, 5, -16),
		testRi(11, 8388608),
		jcc("e", ".Lrt_tg_p3"),
		movRi(11, 1),
		call("rt_tail_guard_chk"),
		label(".Lrt_tg_p3"),
		movRm(11, 5, -16),
		shrRi(11, 24),
		call(".Lrt_tg_chk_mask"),
		movGsi64(224, 0),
		movRr(4, 5),
		pop(5),
		ret(),
		label(".Lrt_tg_chk_mask"),
		cmpRi(11, 0),
		jcc("e", ".Lrt_tg_cm_done"),
		push(11),
		bsfRr(11, 11),
		call("rt_tail_guard_chk"),
		pop(11),
		leaRm(10, 11, -1),
		andRr(11, 10),
		jmp(".Lrt_tg_chk_mask"),
		label(".Lrt_tg_cm_done"),
		ret(),
		xaAirRtEmitTailGuardChkX64Onto,
	)
}

// Raw-pointer FD builtins (`sys-fd-read-ptr`, `sys-fd-read-exact-ptr`, `sys-fd-write-ptr`, which need `io` + `ffi`):
// their entry routines and builtin closures.
func xaAirRtRawFdPtrSymP(s any) any {
	return (alEqual(s, "rt_b_sys_fd_read_ptr") ||
		alEqual(s, "rt_b_sys_fd_read_exact_ptr") ||
		alEqual(s, "rt_b_sys_fd_write_ptr") ||
		alEqual(s, "rt_clo_sys_fd_read_ptr") ||
		alEqual(s, "rt_clo_sys_fd_read_exact_ptr") ||
		alEqual(s, "rt_clo_sys_fd_write_ptr"))
}

// Predicate excluding --lib/PAL/FFI routines from the static zero-libc ELF64 JIT symbol table. JIT units, Tier-1
// sandboxes included, are never granted `ffi`, so nothing that touches raw memory is linkable from one: `rt_ffi_*`,
// the in-place `rt_fbip_ffi_*`, the `rt_clo_ffi_*` builtin closures and the raw-pointer `sys-fd-*-ptr` symbols.
func xaAirRtJitSkipKeyP(s any) any {
	return alAnd(
		stringp(s),
		func() any {
			return alOr(
				((alLen(s) >= 7) && alEqual(alSub(s, 0, 7), "rt_lib_")),
				func() any {
					return alOr(
						((alLen(s) >= 7) && alEqual(alSub(s, 0, 7), "rt_pal_")),
						func() any {
							return alOr(
								((alLen(s) >= 7) && alEqual(alSub(s, 0, 7), "rt_ffi_")),
								func() any {
									return alOr(
										((alLen(s) >= 12) && alEqual(alSub(s, 0, 12), "rt_fbip_ffi_")),
										func() any {
											return alOr(
												((alLen(s) >= 11) && alEqual(alSub(s, 0, 11), "rt_clo_ffi_")),
												func() any {
													return alOr(xaAirRtRawFdPtrSymP(s), func() any { return alEqual(s, "rt_init_main_tc") })
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Tail-recursively filters out --lib/PAL/FFI symbols from the static JIT symbol list.
func xaAirRtJitFilterKeys(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		x := alHead(xs)
		return xaAirRtJitFilterKeys(
			alTail(xs),
			func() any { if alTruthy(xaAirRtJitSkipKeyP(x)) { return acc }; return alCons(x, acc) }(),
		)
	}
}

// Builds the complete exported JIT symbol list (runtime functions, trampolines, BSS globals, and rt_clo_* closures);
// every source passes the skip filter, so no hand-assembled leaf or RW global in a raw-memory namespace is exported.
func xaAirRtJitSymsFrom(lmap any) any {
	bclo := xaAirRtBcloTable()
	tramps := []any{
		"_start",
		"rt_gc_entry",
		"rt_call_clo",
		"rt_call_clo_vec",
		"rt_tail_guard",
		"rt_tail_guard_chk",
		"rt_b_xa_try",
		"rt_unwind_return",
		"rt_bad_ret",
		"rt_try_catch",
		"rt_clone_thread",
		"rt_jit_invoke_tramp",
		"rt_sb_longjmp",
		"rt_sha256_blocks_shani",
		"rt_crc32c_hw",
		"rt_x64_detect_avx2_fma",
		"rt_aead_hw_probe",
		"rt_aead_aes128_ecb_hw",
		"rt_aead_aes128_gcm_hw",
		"rt_aead_aes256_gcm_hw",
		"rt_aead_chacha20_avx2",
		"rt_aead_chacha20_avx512",
		"rt_aead_aes256_gcm_siv_hw",
		"rt_argon2_fill_block_avx512",
		"rt_argon2_fill_block_avx2",
		"rt_sha512_hw_probe",
		"rt_sha512_blocks_hw",
		"rt_sha512_blocks_avx512",
		"rt_pqc_hw_probe",
		"rt_keccak4x_hw",
		"rt_keccak1x_hw",
		"rt_keccak1x_avx512",
		"rt_keccak1x_absorb_avx512",
		"rt_ntt_avx2",
		"rt_pqmul_avx2",
		"rt_ecc_hw_probe",
		"rt_fe25519_mul_hw",
		"rt_fe25519_sq_hw",
		"rt_p256_mont_mul_hw",
		"rt_p256_mont_sq_hw",
		"rt_fe25519_add_hw",
		"rt_fe25519_sub_hw",
		"rt_p256_add_hw",
		"rt_p256_sub_hw",
		"rt_p256_dbl_hw",
		"rt_p256_madd_hw",
		"rt_fe25519_ed_dbl_hw",
		"rt_fe25519_ed_add_hw",
		"rt_ecc_lookup_hw",
		"rt_modexp_hw_probe",
		"rt_mont_mul_hw",
		"rt_mont_sqr_hw",
		"rt_mont_gather_hw",
		"rt_mont_rmodn_hw",
		"rt_cons_slow",
		"rt_f64_xmm0_to_int",
		"rt_bytes_notstr",
		"rt_err_i64_r0",
		"rt_err_i64_r1",
		"rt_err_i64_r2",
		"rt_err_i64_r3",
		"rt_err_i64_r4",
		"rt_err_i64_r5",
		"rt_err_i64_r6",
		"rt_err_i64_r7",
		"rt_err_i64_r8",
		"rt_err_i64_r9",
		"rt_err_i64_r10",
		"rt_err_i64_r11",
		"rt_err_i64_r12",
		"rt_err_i64_r13",
		"rt_err_i64_r14",
		"rt_err_i64_r15",
	}
	globals := []any{
		"xa_bss_base",
		"rt_static_roots_start",
		"rt_val_t",
		"rt_val_empty_str",
		"rt_user_cli_list",
		"rt_cli_call_args",
		"rt_static_roots_end",
		"rt_str_empty",
		"rt_jit_symtab",
		"rt_opt_sbworker",
		"rt_dyn_roots_head",
		"rt_mut_roots_head",
		"rt_const_roots_head",
		"rt_arena_stack",
		"rt_rem_head",
		"rt_arena_epoch_gen",
		"rt_cli_argc",
		"rt_cli_argv",
		"rt_cli_envp",
		"rt_main_stk_limit",
		"rt_const_frozen",
		"rt_perm_lock",
		"rt_perm_ptr",
		"rt_perm_end",
		"rt_sym_lock",
		"rt_sym_buckets",
		"rt_hash_seed",
		"rt_semi_size",
		"rt_multicore_active",
		"rt_weak_swept",
		"rt_node_id",
		"rt_next_local_id",
		"rt_ffi_handle_next_gen",
		"rt_actor_lock",
		"rt_actor_buckets",
		"rt_mon_fl_lock",
		"rt_mon_freelist",
		"rt_msg_slab_lock",
		"rt_msg_slab_head",
		"rt_msg_slab_cnt",
		"rt_xf_blk_lock",
		"rt_xf_blk_head",
		"rt_xf_blk_cnt",
		"rt_dead_thr_lock",
		"rt_dead_thr_head",
		"rt_pool_lock",
		"rt_pool_inited",
		"rt_pool_nworkers",
		"rt_pool_wake_seq",
		"rt_pool_l0_lock",
		"rt_pool_l0_job",
		"rt_pool_l0_gen",
		"rt_pool_l0_done",
		"rt_pool_l0_scratch",
		"rt_pool_l0_inline_job",
		"rt_pool_l1_lock",
		"rt_pool_l1_job",
		"rt_pool_l1_done",
		"rt_pool_l1_helpers",
		"rt_pool_l1_inline_job",
		"rt_pool_fut_lock",
		"rt_pool_fut_ring",
		"rt_pool_fut_head",
		"rt_pool_fut_tail",
		"rt_peer_lock",
		"rt_peer_buckets",
		"rt_listen_fd",
		"rt_listen_port",
		"rt_tcp_conn_cnt",
		"rt_remote_pend",
		"rt_cpend_next",
		"rt_conn_pend",
		"rt_hs_next",
		"rt_hs_slots",
		"rt_ux_fd_lock",
		"rt_ux_fd_generation",
		"rt_unix_fd_tab",
		"rt_shm_generation",
		"rt_shm_tab",
		"rt_proc_lock",
		"rt_proc_generation",
		"rt_rl_stdin_poison",
		"rt_media_hw_flags",
		"rt_proc_tab",
		"rt_has_avx2_fma",
		"rt_has_f16c",
		"rt_has_sha_ni",
		"rt_has_sse42",
		"rt_mmap_tab",
		"rt_uring_tab",
	}
	all := xaAppendFast(mapKeys(lmap), xaAppendFast(tramps, xaAppendFast(globals, mapKeys(bclo))))
	return xaAirRtJitSymsDedup(xaAirRtJitFilterKeys(all, nil), map[any]any{}, nil)
}

// Returns the full deduplicated JIT runtime symbol table derived from the full merged label map.
func xaAirRtJitSyms() any {
	return xaAirRtJitSymsFrom(xaAirRtFullFnLblMap())
}

// Exclude closed-entry x64 routines from the JIT address table; only guarded runtime callers may reach them.
func xaAirRtJitSymsX64(lmap any, p any) any {
	return xaAirRtJitDropFpre(xaAirRtJitSymsFrom(lmap), p, nil)
}

// Preserve export ordering while omitting entries that depend on an incoming feature proof.
// local
func xaAirRtJitDropFpre(names any, p any, rev any) any {
	if (names == nil) {
		return reverse(rev)
	} else {
		nm := alHead(names)
		return xaAirRtJitDropFpre(
			alTail(names),
			p,
			func() any { if alTruthy(xaSbGetVal(nm, p)) { return rev }; return alCons(nm, rev) }(),
		)
	}
}

// Tests whether a symbol references any JIT or sandbox runtime entry point or closure.
func xaAirRtJitRefP(sym any) any {
	return (alEqual(sym, "rt_b_xa_jit_call") ||
		alEqual(sym, "rt_b_xa_jit_sandbox") ||
		alEqual(sym, "rt_b_xa_jit_sandbox_stats") ||
		alEqual(sym, "rt_b_xa_jit_sandbox_isolated") ||
		alEqual(sym, "rt_build_jit_symalist") ||
		alEqual(sym, "rt_clo_xa_jit_call") ||
		alEqual(sym, "rt_clo_xa_jit_sandbox") ||
		alEqual(sym, "rt_clo_xa_jit_sandbox_stats") ||
		alEqual(sym, "rt_clo_xa_jit_sandbox_isolated"))
}

// Reports whether any symbol in a reference list invokes JIT or sandbox runtime support.
func xaAirRtAnyJitRefP(refs any) any {
	if (refs == nil) {
		return nil
	} else if alTruthy(xaAirRtJitRefP(alHead(refs))) {
		return true
	} else {
		return xaAirRtAnyJitRefP(alTail(refs))
	}
}

// Tests whether a compiled module defines a JIT compiler entry function (xa-jit-compile*).
func xaAirRtJitFnNameP(nm any) any {
	return (alEqual(nm, "xa-jit-compile") ||
		alEqual(nm, "xa-jit-compile-sandbox") ||
		alEqual(nm, "xa_jit_compile") ||
		alEqual(nm, "xa_jit_compile_sandbox"))
}

// Reports whether any function in a module is a JIT compiler entry point.
func xaAirRtAnyJitFnP(fns any) any {
	if (fns == nil) {
		return nil
	} else if alTruthy(xaAirRtJitFnNameP(xaAirFnName(alHead(fns)))) {
		return true
	} else {
		return xaAirRtAnyJitFnP(alTail(fns))
	}
}

// Determines whether a lowered module requires the full JIT symbol table and unshaken runtime exports.
func xaAirRtModUsesJitP(lmod any) any {
	if (lmod == nil) {
		return nil
	} else {
		return alOr(
			xaAirRtAnyJitFnP(xaAirModFuncs(lmod)),
			func() any {
				return alOr(
					xaAirRtAnyJitRefP(xaAirRtShakeScanModFns(xaAirModFuncs(lmod), nil)),
					func() any {
						return xaAirRtAnyJitRefP(xaAirRtCollectBcloRefs(lmod, nil))
					},
				)
			},
		)
	}
}

// Filters candidate JIT symbol names to those actually defined in the linked symbol map.
func xaAirRtFilterDefinedSyms(syms any, defMap any, acc any) any {
	if (syms == nil) {
		return reverse(acc)
	} else {
		s := alHead(syms)
		return xaAirRtFilterDefinedSyms(
			alTail(syms),
			defMap,
			func() any { if (xaSbGet(s, defMap) == nil) { return acc }; return alCons(s, acc) }(),
		)
	}
}

// Builds a name-presence map from a list of AIR functions for subset parity assertions.
func xaAirRtFnNamesMap(fns any, m any) any {
	if (fns == nil) {
		return m
	} else {
		return xaAirRtFnNamesMap(alTail(fns), xaSbPut(xaAirFnName(alHead(fns)), true, m))
	}
}

// Checks that every function in a list is present in a target name map.
func xaAirRtFnSubsetP(fns any, targetM any) any {
	if (fns == nil) {
		return true
	} else if (xaSbGet(xaAirFnName(alHead(fns)), targetM) == nil) {
		return nil
	} else {
		return xaAirRtFnSubsetP(alTail(fns), targetM)
	}
}

// True when IR instructions a, b are `(15 r lbl)` (lea-rip) then `(71 360 r)`: lbl becomes the gs:[360] landing pad
// that rt_sb_longjmp jumps to.
func xaAirRtM4bPadPairP(a any, b any) any {
	return (pairp(a) &&
		pairp(b) &&
		alEqual(alHead(a), 15) &&
		alEqual(alHead(b), 71) &&
		alEqual(nth(1, b), 360) &&
		alEqual(nth(2, b), nth(1, a)))
}

// Collects, in order, every rt_sb_longjmp landing-pad label the M4b x86-64 trampoline IR xs publishes in gs:[360].
func xaAirRtM4bUnwindPads(xs any, acc any) any {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return reverse(acc)
	} else if alTruthy(xaAirRtM4bPadPairP(alHead(xs), alHead(alTail(xs)))) {
		return xaAirRtM4bUnwindPads(alTail(alTail(xs)), alCons(nth(2, alHead(xs)), acc))
	} else {
		return xaAirRtM4bUnwindPads(alTail(xs), acc)
	}
}

// Returns the IR instructions after the label `(0 lbl)` in xs, or nil when xs never defines lbl.
func xaAirRtM4bAfterLabel(xs any, lbl any) any {
	if (xs == nil) {
		return nil
	} else if (pairp(alHead(xs)) && alEqual(alHead(alHead(xs)), 0) && alEqual(nth(1, alHead(xs)), lbl)) {
		return alTail(xs)
	} else {
		return xaAirRtM4bAfterLabel(alTail(xs), lbl)
	}
}

// True when the straight-line prefix xs of a landing pad (up to its first label, branch, call, ret or jmp-r) reloads
// each GC-root callee-saved register rbx/r14/r15 from an rbp frame slot (`(2 reg 5 off)`) and keeps it; flags r3/r14/r15
// record the reloads seen so far, and a later mov-rr / mov-ri / gs load into that register clears its flag.
func xaAirRtM4bPadReloadsP(xs any, r3 any, r14 any, r15 any) any {
	if (xs == nil) {
		return nil
	} else {
		ins := alHead(xs)
		op := func() any { if pairp(ins) { return alHead(ins) }; return -1 }()
		stop := (alEqual(op, 0) ||
			alEqual(op, 5) ||
			alEqual(op, 7) ||
			alEqual(op, 9) ||
			alEqual(op, 21) ||
			alEqual(op, 60))
		ld := (alEqual(op, 2) && alEqual(nth(2, ins), 5))
		wr := (alEqual(op, 1) || alEqual(op, 4) || alEqual(op, 70))
		dst := func() any { if (alTruthy(ld) || alTruthy(wr)) { return nth(1, ins) }; return -1 }()
		if alTruthy(stop) {
			return alAnd(r3, func() any { return alAnd(r14, func() any { return r15 }) })
		} else {
			return xaAirRtM4bPadReloadsP(
				alTail(xs),
				func() any { if alEqual(dst, 3) { return ld }; return r3 }(),
				func() any { if alEqual(dst, 14) { return ld }; return r14 }(),
				func() any { if alEqual(dst, 15) { return ld }; return r15 }(),
			)
		}
	}
}

// Returns the landing pads in lbls whose straight-line prefix in the trampoline IR ir reaches a call (or any branch)
// before reloading rbx/r14/r15 from the counted frame. rt_sb_longjmp restores the entry-time TC+376..392 copies,
// which no GC updates, and rt_gc_entry pushes those registers as roots.
func xaAirRtM4bStalePads(ir any, lbls any, acc any) any {
	if (lbls == nil) {
		return reverse(acc)
	} else {
		return xaAirRtM4bStalePads(
			ir,
			alTail(lbls),
			func() any { if alTruthy(xaAirRtM4bPadReloadsP(xaAirRtM4bAfterLabel(ir, alHead(lbls)), nil, nil, nil)) { return acc }; return alCons(alHead(lbls), acc) }(),
		)
	}
}

// True when the string s is an element of the list xs.
func xaAirRtM4bStrInP(s any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), s) {
		return true
	} else {
		return xaAirRtM4bStrInP(s, alTail(xs))
	}
}

// Verifies the full M4b merged runtime on x86-64 and aarch64, label-map parity, pre-shaken vs post-shaken soundness,
// that every x86-64 rt_sb_longjmp landing pad reloads its GC-updated rbx/r14/r15 before any call, that the JIT
// symbol list exports no raw-memory, --lib or PAL symbol, and that the BMI2 probe matches its ALIEN_NO_BMI2 key.
func xaAirRtM4bSelftest() any {
	mX64 := xaAirRtFullMod("x86-64")
	mA64 := xaAirRtFullMod("aarch64")
	vx64 := xaAirVerifyModOpts(mX64, true)
	va64 := xaAirVerifyModOpts(mA64, true)
	e0 := func() any { if alTruthy(alHead(vx64)) { return nil }; return alCons(alCat("x64 full verify failed: ", alStr(nth(1, vx64))), nil) }()
	e1 := func() any { if alTruthy(alHead(va64)) { return e0 }; return alCons(alCat("a64 full verify failed: ", alStr(nth(1, va64))), e0) }()
	lmap := xaAirRtFullFnLblMap()
	loweredLmap := xaAirRtAddTrampLbls(xaAirRtBuildFnLblLoop(xaAirModFuncs(mX64), map[any]any{}))
	e2 := func() any {
		if (alEqual(lmap, loweredLmap) &&
			alEqual(alTail(xaSbGet("rt_b_sha256", lmap)), []any{"rt_b_sha256", nil, 1}) &&
			alEqual(alTail(xaSbGet("rt_b_hmac_sha256", lmap)), []any{"rt_b_hmac_sha256", nil, 2}) &&
			alEqual(alTail(xaSbGet("rt_b_funcall", lmap)), []any{"rt_b_funcall", nil, -1}) &&
			alEqual(alTail(xaSbGet("rt_b_apply", lmap)), []any{"rt_b_apply", nil, -1}) &&
			alEqual(alTail(xaSbGet("rt_b_xa_jit_sandbox", lmap)), []any{"rt_b_xa_jit_sandbox", nil, -1}) &&
			alEqual(alTail(xaSbGet("rt_clone_thread", lmap)), []any{"rt_clone_thread", nil, 4}) &&
			alEqual(alTail(xaSbGet("rt_jit_invoke_tramp", lmap)), []any{"rt_jit_invoke_tramp", nil, 7}) &&
			alEqual(alTail(xaSbGet("rt_call_clo_vec", lmap)), []any{"rt_call_clo_vec", nil, 2}) &&
			alEqual(alTail(xaSbGet("rt_lib_run_init_on_tc", lmap)), []any{"rt_lib_run_init_on_tc", nil, 1}) &&
			alEqual(alTail(xaSbGet("xa_init_program", lmap)), []any{"xa_init_program", nil, 0}) &&
			alEqual(alTail(xaSbGet("rt_aead_hw_probe", lmap)), []any{"rt_aead_hw_probe", nil, 1}) &&
			alEqual(alTail(xaSbGet("rt_aead_aes128_ecb_hw", lmap)), []any{"rt_aead_aes128_ecb_hw", nil, 1}) &&
			alEqual(alTail(xaSbGet("rt_aead_aes128_gcm_hw", lmap)), []any{"rt_aead_aes128_gcm_hw", nil, 1}) &&
			alEqual(alTail(xaSbGet("rt_aead_aes256_gcm_hw", lmap)), []any{"rt_aead_aes256_gcm_hw", nil, 1}) &&
			alEqual(alTail(xaSbGet("rt_aead_chacha20_avx2", lmap)), []any{"rt_aead_chacha20_avx2", nil, 1})) {
			return e1
		} else {
			return alCons("full fn-lbl-map check failed", e1)
		}
	}()
	shkX64 := xaAirRtShakeMod(nil, mX64, nil)
	shkPrX64 := xaAirRtShakenModAndLblMapOpts("x86-64", nil, nil, true)
	shknX64 := alHead(shkPrX64)
	shkA64 := xaAirRtShakeMod(nil, mA64, nil)
	shknA64 := alHead(xaAirRtShakenModAndLblMapOpts("aarch64", nil, nil, true))
	vshkX64 := xaAirVerifyModOpts(shknX64, true)
	vshkA64 := xaAirVerifyModOpts(shknA64, true)
	e3 := func() any {
		if (alTruthy(alHead(vshkX64)) &&
			alTruthy(alHead(vshkA64)) &&
			alEqual(alTail(shkPrX64), lmap) &&
			alTruthy(xaAirRtFnSubsetP(
				xaAirModFuncs(shkX64),
				xaAirRtFnNamesMap(xaAirModFuncs(shknX64), map[any]any{}),
			)) &&
			alTruthy(xaAirRtFnSubsetP(
				xaAirModFuncs(shkA64),
				xaAirRtFnNamesMap(xaAirModFuncs(shknA64), map[any]any{}),
			))) {
			return e2
		} else {
			return alCons("shaken-mod parity/verify failed", e2)
		}
	}()
	trampIr := xaAirM4bTrampolineIr()
	pads := xaAirRtM4bUnwindPads(trampIr, nil)
	stale := xaAirRtM4bStalePads(trampIr, pads, nil)
	e4 := func() any {
		if (!(alTruthy(xaAirRtM4bStrInP("rt_sb_catch", pads)) &&
			alTruthy(xaAirRtM4bStrInP("rt_try_catch", pads)))) {
			return alCons(alCat("m4b unwind landing pads not found: ", alStr(pads)), e3)
		} else if (stale == nil) {
			return e3
		} else {
			return alCons(alCat("m4b unwind landing pads use stale TC+376..392 rbx/r14/r15: ", alStr(stale)), e3)
		}
	}()
	leaks := xaAirRtJitRawLeaks(xaAirRtJitSymsFrom(lmap), nil)
	e5a := func() any { if (leaks == nil) { return e4 }; return alCons(alCat("rt_jit_symtab exports raw-memory/--lib/PAL symbols: ", alStr(leaks)), e4) }()
	probe := []any{
		"rt_b_sys_fd_pread_ptr",
		"rt_clo_sys_fd_writev_ptr",
		"rt_clo_pal_mmap",
		"rt_fbip_lib_init",
		"rt_w1x_ffi_peek",
		"rt_b_sys_fd_read",
		"rt_w1s_mmap_anon",
		"rt_calibrate_ptr",
	}
	plk := xaAirRtJitRawLeaks(probe, nil)
	e5 := func() any {
		if alEqual(plk, []any{
			"rt_b_sys_fd_pread_ptr",
			"rt_clo_sys_fd_writev_ptr",
			"rt_clo_pal_mmap",
			"rt_fbip_lib_init",
			"rt_w1x_ffi_peek",
		}) {
			return e5a
		} else {
			return alCons(alCat("xa-air-rt-jit-raw-leaks misses Phase 23 raw-symbol shapes: ", alStr(plk)), e5a)
		}
	}()
	bkey := xaRtBmi2ProbeKey(xaRtFfiBmi2X64Ir(), 0, nil, 0)
	e6 := func() any { if alEqual(bkey, "ALIEN_NO_BMI2=") { return e5 }; return alCons(alCat("rt_ffi_bmi2_probe env key is not ALIEN_NO_BMI2=: ", alStr(bkey)), e5) }()
	if (e6 == nil) {
		return []any{true, "xa-air-rt-m4b-selftest", xaListLen(xaAirModFuncs(mX64))}
	} else {
		return []any{nil, "xa-air-rt-m4b-selftest", reverse(e6)}
	}
}

// JIT-exported names (in order) that `xa-air-rt-jit-raw-leak-p` flags; nil when `rt_jit_symtab` is clean.
func xaAirRtJitRawLeaks(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		s := alHead(xs)
		return xaAirRtJitRawLeaks(
			alTail(xs),
			func() any { if alTruthy(xaAirRtJitRawLeakP(s)) { return alCons(s, acc) }; return acc }(),
		)
	}
}

// Whether JIT-exported name `s` reaches raw-memory, --lib or PAL code: a skip-listed name, any name containing the
// `_ffi_`, `_pal_` or `_lib_` marker (escaped namespaces such as `rt_fbip_ffi_*` or `rt_clo_pal_*` carry them too), or
// any raw-pointer FD routine or closure `rt_{b,clo}_sys_fd_*_ptr` (the Phase 23 opus_r16 jit_symtab scan's pattern).
func xaAirRtJitRawLeakP(s any) any {
	return alOr(
		xaAirRtJitSkipKeyP(s),
		func() any {
			return (stringp(s) &&
				((stringFind(s, "_ffi_", 0) >= 0) ||
					(stringFind(s, "_pal_", 0) >= 0) ||
					(stringFind(s, "_lib_", 0) >= 0) ||
					(((stringFind(s, "rt_b_sys_fd_", 0) == 0) || (stringFind(s, "rt_clo_sys_fd_", 0) == 0)) &&
						(alLen(s) >= 4) &&
						alEqual(alSub(s, alWrap((alLen(s) - 4)), alLen(s)), "_ptr"))))
		},
	)
}

// Asserts that every GC/allocator routine carries noguard and never declares a GC-traced val SSA slot.
func xaAirRtCheckGcNogcSlots(fns any, names any, errs any) any {
	if (names == nil) {
		return errs
	} else {
		nm := alHead(names)
		fn := xaAirRtFindFn(fns, nm)
		if (fn == nil) {
			return xaAirRtCheckGcNogcSlots(fns, alTail(names), alCons(alCat("missing GC fn: ", nm), errs))
		} else {
			hasVal := xaAirRtValtblHasValP(xaAirFnValord(fn), xaAirFnValtbl(fn))
			hasNg := xaAirVHasAttrP(xaAirFnAttrs(fn), "noguard")
			e1 := func() any { if alTruthy(hasVal) { return alCons(alCat("GC fn uses val type (N>0): ", nm), errs) }; return errs }()
			e2 := func() any { if alTruthy(hasNg) { return e1 }; return alCons(alCat("GC fn missing noguard: ", nm), e1) }()
			return xaAirRtCheckGcNogcSlots(fns, alTail(names), e2)
		}
	}
}

// Finds a lowered AIR function by exact string name in a module's function list.
func xaAirRtFindFn(fns any, nm any) any {
	if (fns == nil) {
		return nil
	} else if alEqual(xaAirFnName(alHead(fns)), nm) {
		return alHead(fns)
	} else {
		return xaAirRtFindFn(alTail(fns), nm)
	}
}

// Checks whether a lowered function's SSA value table contains any GC-traced "val"-typed slot.
func xaAirRtValtblHasValP(vord any, valtbl any) any {
	if (vord == nil) {
		return nil
	} else {
		e := xaSbGet(alHead(vord), valtbl)
		ty := func() any { if (e == nil) { return nil }; return nth(1, alTail(e)) }()
		if (stringp(ty) && alEqual(ty, "val")) {
			return true
		} else {
			return xaAirRtValtblHasValP(alTail(vord), valtbl)
		}
	}
}

// Checks whether any instruction in a block issues a direct call to a named target routine.
func xaAirRtInstsCallP(insts any, i any, n any, target any) any {
	if (i >= n) {
		return nil
	} else {
		ins := xaAirVInstAt(insts, i)
		op := xaAirInstOp(ins)
		args := xaAirInstArgs(ins)
		if (alEqual(op, "call") && pairp(args) && alEqual(alHead(args), []any{alSym("imm-sym"), target})) {
			return true
		} else {
			return xaAirRtInstsCallP(insts, alWrap((i + 1)), n, target)
		}
	}
}

// Checks whether any block in a function calls or tailcalls a named target routine.
func xaAirRtBlksCallP(blocks any, b any, nb any, target any) any {
	if (b >= nb) {
		return nil
	} else {
		blk := xaAirVBlkAt(blocks, b)
		insts := xaAirBlkInsts(blk)
		tm := xaAirBlkTerm(blk)
		targs := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
		if (alTruthy(xaAirRtInstsCallP(insts, 0, xaAirVNinsts(insts), target)) ||
			((!(tm == nil)) &&
				alEqual(xaAirTermOp(tm), "tailcall") &&
				pairp(targs) &&
				alEqual(alHead(targs), []any{alSym("imm-sym"), target}))) {
			return true
		} else {
			return xaAirRtBlksCallP(blocks, alWrap((b + 1)), nb, target)
		}
	}
}

// Reports whether a lowered AIR function directly calls or tailcalls a given target symbol.
func xaAirRtFnCallsP(fn any, target any) any {
	blocks := xaAirFnBlocks(fn)
	return xaAirRtBlksCallP(blocks, 0, xaAirVNblks(blocks), target)
}

// Returns the first non-void return operand found across a function's basic blocks.
func xaAirRtBlksRetOp(blocks any, b any, nb any) any {
	if (b >= nb) {
		return nil
	} else {
		blk := xaAirVBlkAt(blocks, b)
		tm := xaAirBlkTerm(blk)
		targs := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
		if ((!(tm == nil)) && alEqual(xaAirTermOp(tm), "ret") && pairp(targs)) {
			return alHead(targs)
		} else {
			return xaAirRtBlksRetOp(blocks, alWrap((b + 1)), nb)
		}
	}
}

// Extracts the return operand of a single-return test function for selftest assertions.
func xaAirRtFnRetOp(fn any) any {
	blocks := xaAirFnBlocks(fn)
	return xaAirRtBlksRetOp(blocks, 0, xaAirVNblks(blocks))
}

// Selftest probe: lowers a one-routine module returning (arch-id) for the named target descriptor and reports
// whether it folded to the constant want (1 for AArch64 targets, 0 for x86-64).
func xaAirRtSelftestArchTdP(tname any, want any) any {
	m := xaAirRtLowerModGroups(
		"m4b_arch_td",
		xaTgtLookup(tname),
		nil,
		[]any{
			[]any{
				[]any{
					alSym("routine"),
					"f_arch_td",
					nil,
					alSym("->"),
					[]any{alSym("i64")},
					[]any{alSym("ret"), []any{alSym("arch-id")}},
				},
			},
		},
	)
	f := xaAirRtFindFn(xaAirModFuncs(m), "f_arch_td")
	return ((!(f == nil)) && alEqual(xaAirRtFnRetOp(f), []any{alSym("imm-i"), want}))
}

// Selftest group: verifies both core modules, their x86-64 print/parse roundtrip, the noguard GC slot
// invariant and the function-label map entries; returns the reversed error list.
// local
func xaAirRtSelftestCoreChecks(mX64 any, mA64 any) any {
	vx64 := xaAirVerifyModOpts(mX64, true)
	va64 := xaAirVerifyModOpts(mA64, true)
	e0 := func() any { if alTruthy(alHead(vx64)) { return nil }; return alCons(alCat("x64 verify failed: ", alStr(nth(1, vx64))), nil) }()
	e1 := func() any { if alTruthy(alHead(va64)) { return e0 }; return alCons(alCat("a64 verify failed: ", alStr(nth(1, va64))), e0) }()
	px64 := xaAirParseStr(xaAirPrintMod(mX64))
	e2 := func() any { if alTruthy(alHead(px64)) { return e1 }; return alCons(alCat("x64 print/parse failed: ", alStr(alTail(px64))), e1) }()
	e3 := xaAirRtCheckGcNogcSlots(
		xaAirModFuncs(mX64),
		[]any{
			"rt_alloc",
			"rt_alloc_slow",
			"rt_gc_copy",
			"rt_gc_scan_range",
			"rt_gc_scan_obj",
			"rt_gc_sweep_syms",
			"rt_gc_run",
			"rt_gc_grow_for",
		},
		e2,
	)
	lmap := xaAirRtCoreFnLblMap()
	e4 := func() any {
		if (alEqual(alTail(xaSbGet("rt_b_cons", lmap)), []any{"rt_b_cons", nil, 2}) &&
			alEqual(alTail(xaSbGet("rt_b_vec", lmap)), []any{"rt_b_vec", nil, -1}) &&
			alEqual(alTail(xaSbGet("rt_b_not", lmap)), []any{"rt_b_not", nil, 1}) &&
			alEqual(alTail(xaSbGet("rt_intern_buf", lmap)), []any{"rt_intern_buf", nil, 2}) &&
			alEqual(alTail(xaSbGet("rt_err_type", lmap)), []any{"rt_err_type", nil, 0})) {
			return e3
		} else {
			return alCons("fn-lbl-map check failed", e3)
		}
	}()
	return e4
}

// Selftest group: lowers target-specific impl with break, continue and shadowing for AArch64 and verifies it.
// local
func xaAirRtSelftestImplCheck(e4 any) any {
	tmod := xaAirRtLowerMod(
		"t_impl",
		[]any{
			[]any{
				alSym("routine"),
				"f_impl",
				[]any{[]any{alSym("n"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sum"), alSym("i64"), 0}, []any{alSym("i"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("i"), alSym("i64"), 99}},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("i"), 2}, []any{alSym("continue")}},
						[]any{alSym("if"), []any{alSym(">"), alSym("i"), 5}, []any{alSym("break")}},
						[]any{
							alSym("impl"),
							[]any{
								alSym("x86-64"),
								[]any{alSym("set!"), alSym("sum"), []any{alSym("+"), alSym("sum"), alSym("i")}},
							},
							[]any{
								alSym("aarch64"),
								[]any{
									alSym("set!"),
									alSym("sum"),
									[]any{alSym("+"), alSym("sum"), []any{alSym("*"), alSym("i"), 2}},
								},
							},
							[]any{
								alSym("portable"),
								[]any{alSym("set!"), alSym("sum"), []any{alSym("+"), alSym("sum"), alSym("i")}},
							},
						},
					},
					[]any{alSym("ret"), alSym("sum")},
				},
			},
		},
		"aarch64",
	)
	vt := xaAirVerifyModOpts(tmod, true)
	e5 := func() any { if alTruthy(alHead(vt)) { return e4 }; return alCons(alCat("t_impl verify failed: ", alStr(nth(1, vt))), e4) }()
	return e5
}

// Selftest group: the rt_gc_grow_for gc_entry and equal-branch set! regressions.
// local
func xaAirRtSelftestGrowEqset(mX64 any, mA64 any, e5 any) any {
	growX64 := xaAirRtFindFn(xaAirModFuncs(mX64), "rt_gc_grow_for")
	growA64 := xaAirRtFindFn(xaAirModFuncs(mA64), "rt_gc_grow_for")
	e6 := func() any {
		if ((!(growX64 == nil)) &&
			(!(growA64 == nil)) &&
			alTruthy(xaAirRtFnCallsP(growX64, "rt_gc_entry")) &&
			(!(alTruthy(xaAirRtFnCallsP(growX64, "rt_gc_run")))) &&
			alTruthy(xaAirRtFnCallsP(growA64, "rt_gc_entry")) &&
			(!(alTruthy(xaAirRtFnCallsP(growA64, "rt_gc_run"))))) {
			return e5
		} else {
			return alCons("rt_gc_grow_for gc_entry check failed", e5)
		}
	}()
	eqsetMod := xaAirRtLowerMod(
		"t_eq_set",
		[]any{
			[]any{
				alSym("routine"),
				"f_eq_set",
				[]any{[]any{alSym("c"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("x"), alSym("i64"), 10}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("c"), 0},
						[]any{alSym("set!"), alSym("x"), alSym("y")},
						[]any{alSym("set!"), alSym("x"), alSym("y")},
					},
					[]any{alSym("ret"), alSym("x")},
				},
			},
		},
		"x86-64",
	)
	veq := xaAirVerifyModOpts(eqsetMod, true)
	eqsetFn := xaAirRtFindFn(xaAirModFuncs(eqsetMod), "f_eq_set")
	e7 := func() any {
		if (alTruthy(alHead(veq)) &&
			(!(eqsetFn == nil)) &&
			alEqual(xaAirRtFnRetOp(eqsetFn), []any{alSym("var"), "y"})) {
			return e6
		} else {
			return alCons("t_eq_set check failed", e6)
		}
	}()
	return e7
}

// Selftest fixture: the M4b Alien-S v2 frontend data form and routines (memory, float, bit, atomic and
// closure ops) lowered for both targets by xa-air-rt-selftest-m4b-checks.
// local
func xaAirRtSelftestM4bForms() any {
	return []any{
		[]any{alSym("data"), "d_m4b", "string", "m4b"},
		[]any{
			alSym("routine"),
			"f_arch",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("ret"), 999},
		},
		[]any{
			alSym("routine"),
			"f_mem_jit",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("alloca"), 64}}},
				[]any{alSym("icache-flush"), []any{alSym("ptr->i64"), alSym("p")}, 64},
				[]any{alSym("ret"), []any{alSym("ptr->i64"), alSym("p")}},
			},
		},
		[]any{
			alSym("routine"),
			"f_float",
			[]any{
				[]any{alSym("x"), alSym("i64")},
				[]any{alSym("a"), alSym("f64")},
				[]any{alSym("b"), alSym("f64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("c"),
						alSym("f64"),
						[]any{
							alSym("fadd"),
							[]any{
								alSym("fsub"),
								[]any{alSym("fmul"), alSym("a"), alSym("b")},
								[]any{alSym("fdiv"), alSym("a"), []any{alSym("f"), 2.0}},
							},
							[]any{alSym("fsqrt"), []any{alSym("f"), 9.0}},
						},
					},
					[]any{alSym("cf"), alSym("f64"), []any{alSym("fma"), alSym("a"), alSym("b"), alSym("c")}},
					[]any{
						alSym("d"),
						alSym("f64"),
						[]any{alSym("fadd"), alSym("cf"), []any{alSym("i64->f64"), alSym("x")}},
					},
					[]any{alSym("f32a"), alSym("f32"), []any{alSym("f64->f32"), alSym("a")}},
					[]any{alSym("f32b"), alSym("f32"), []any{alSym("f64->f32"), alSym("b")}},
					[]any{
						alSym("f32c"),
						alSym("f32"),
						[]any{
							alSym("f32-fma"),
							alSym("f32a"),
							alSym("f32b"),
							[]any{
								alSym("f32-add"),
								[]any{alSym("f32-sub"), alSym("f32a"), alSym("f32b")},
								[]any{
									alSym("f32-mul"),
									alSym("f32a"),
									[]any{alSym("f32-div"), alSym("f32b"), []any{alSym("f64->f32"), []any{alSym("f"), 2.0}}},
								},
							},
						},
					},
					[]any{
						alSym("d2"),
						alSym("f64"),
						[]any{alSym("fadd"), alSym("d"), []any{alSym("f32->f64"), alSym("f32c")}},
					},
					[]any{
						alSym("ok"),
						alSym("b1"),
						[]any{
							alSym("and"),
							[]any{alSym("f=="), alSym("d2"), alSym("d2")},
							[]any{alSym("f!="), alSym("d2"), []any{alSym("f"), 0.0}},
							[]any{alSym("f<"), []any{alSym("f"), 1.0}, []any{alSym("f"), 2.0}},
							[]any{alSym("f<="), []any{alSym("f"), 1.0}, []any{alSym("f"), 1.0}},
							[]any{alSym("f>"), []any{alSym("f"), 2.0}, []any{alSym("f"), 1.0}},
							[]any{alSym("f>="), []any{alSym("f"), 2.0}, []any{alSym("f"), 2.0}},
							[]any{alSym("f-ord"), alSym("d2"), alSym("d2")},
						},
					},
					[]any{
						alSym("b64"),
						alSym("i64"),
						[]any{alSym("f64->bits"), []any{alSym("bits->f64"), []any{alSym("f64->bits"), alSym("d2")}}},
					},
					[]any{
						alSym("b32"),
						alSym("i32"),
						[]any{alSym("f32->bits"), []any{alSym("bits->f32"), []any{alSym("f32->bits"), alSym("f32c")}}},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("+"),
						[]any{alSym("f64->i64"), alSym("d2")},
						alSym("b64"),
						[]any{alSym("zext"), alSym("i64"), alSym("b32")},
						[]any{alSym("if"), alSym("ok"), 1, 0},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"f_bits",
			[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("i64"), []any{alSym("popcnt"), alSym("x")}},
					[]any{alSym("l"), alSym("i64"), []any{alSym("clz"), alSym("x")}},
					[]any{alSym("tz"), alSym("i64"), []any{alSym("ctz"), alSym("x")}},
					[]any{
						alSym("sw"),
						alSym("i32"),
						[]any{alSym("bswap32"), []any{alSym("trunc"), alSym("i32"), alSym("x")}},
					},
					[]any{alSym("r1"), alSym("i64"), []any{alSym("rotr32"), alSym("x"), 7}},
					[]any{alSym("r2"), alSym("i32"), []any{alSym("rotr32"), alSym("sw"), 5}},
					[]any{alSym("mh"), alSym("i64"), []any{alSym("mulh"), alSym("x"), alSym("y")}},
					[]any{alSym("umh"), alSym("i64"), []any{alSym("umulh"), alSym("x"), alSym("y")}},
					[]any{alSym("cy"), alSym("i64"), []any{alSym("cycles")}},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("+"),
						alSym("p"),
						alSym("l"),
						alSym("tz"),
						[]any{alSym("zext"), alSym("i64"), alSym("sw")},
						alSym("r1"),
						[]any{alSym("zext"), alSym("i64"), alSym("r2")},
						alSym("mh"),
						alSym("umh"),
						alSym("cy"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"f_atomics",
			[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("p"), alSym("ptr"), []any{alSym("alloca"), 64}},
					[]any{alSym("acc"), alSym("i64"), 0},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{alSym("store-rel"), alSym("i64"), alSym("p"), 0, 10},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("la"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("p"), 0}},
						[]any{alSym("lv"), alSym("i64"), []any{alSym("load-vol"), alSym("i64"), alSym("p"), 0}},
						[]any{alSym("xa"), alSym("i64"), []any{alSym("xadd"), alSym("i64"), alSym("p"), 0, 5}},
						[]any{alSym("xx"), alSym("i64"), []any{alSym("xchg"), alSym("i64"), alSym("p"), 0, 20}},
					},
					[]any{alSym("fence")},
					[]any{alSym("spin-hint")},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), 2},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("s"), alSym("i64")}, []any{alSym("ov1"), alSym("b1")}},
							[]any{alSym("add-ovf"), alSym("x"), alSym("y")},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("d"), alSym("i64")}, []any{alSym("ov2"), alSym("b1")}},
								[]any{alSym("sub-ovf"), alSym("s"), alSym("y")},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("m"), alSym("i64")}, []any{alSym("ov3"), alSym("b1")}},
									[]any{alSym("mul-ovf"), alSym("d"), alSym("y")},
									[]any{
										alSym("let-mv"),
										[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
										[]any{alSym("cas"), alSym("i64"), alSym("p"), 0, 20, 30},
										[]any{
											alSym("set!"),
											alSym("acc"),
											[]any{
												alSym("+"),
												alSym("acc"),
												alSym("m"),
												alSym("old"),
												[]any{
													alSym("if"),
													[]any{alSym("and"), alSym("ov1"), alSym("ov2"), alSym("ov3"), alSym("ok")},
													1,
													0,
												},
											},
										},
									},
								},
							},
						},
					},
					[]any{
						alSym("ret"),
						[]any{alSym("+"), alSym("acc"), alSym("la"), alSym("lv"), alSym("xa"), alSym("xx")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"f_clo",
			[]any{[]any{alSym("c"), alSym("val")}, []any{alSym("a"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("self"), alSym("val"), []any{alSym("clo-self")}},
					[]any{alSym("r"), alSym("val"), []any{alSym("call-clo"), alSym("c"), alSym("self"), alSym("a")}},
				},
				[]any{alSym("tailcall-clo"), alSym("c"), alSym("r")},
			},
		},
	}
}

// Selftest group: lowers the M4b fixture merged with an override group on both targets and checks
// verification, routine merging and (arch-id) folding.
// local
func xaAirRtSelftestM4bChecks(e7 any) any {
	m4bFormsA := xaAirRtSelftestM4bForms()
	m4bData := []any{alHead(m4bFormsA)}
	m4bR1 := alTail(m4bFormsA)
	m4bR2 := []any{
		[]any{
			alSym("routine"),
			"f_arch",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("ret"), []any{alSym("arch-id")}},
		},
		[]any{
			alSym("routine"),
			"f_merged_new",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("ret"), 77},
		},
	}
	m4bX64 := xaAirRtLowerModGroups("m4b_test", "x86-64", m4bData, []any{m4bR1, m4bR2})
	m4bA64 := xaAirRtLowerModGroups("m4b_test", "aarch64", m4bData, []any{m4bR1, m4bR2})
	vm4bX64 := xaAirVerifyModOpts(m4bX64, true)
	vm4bA64 := xaAirVerifyModOpts(m4bA64, true)
	e8 := func() any { if alTruthy(alHead(vm4bX64)) { return e7 }; return alCons(alCat("m4b x64 verify failed: ", alStr(nth(1, vm4bX64))), e7) }()
	e9 := func() any { if alTruthy(alHead(vm4bA64)) { return e8 }; return alCons(alCat("m4b a64 verify failed: ", alStr(nth(1, vm4bA64))), e8) }()
	archX64 := xaAirRtFindFn(xaAirModFuncs(m4bX64), "f_arch")
	archA64 := xaAirRtFindFn(xaAirModFuncs(m4bA64), "f_arch")
	newX64 := xaAirRtFindFn(xaAirModFuncs(m4bX64), "f_merged_new")
	e10 := func() any {
		if (alEqual(xaListLen(xaAirModFuncs(m4bX64)), 7) &&
			(!(archX64 == nil)) &&
			(!(archA64 == nil)) &&
			(!(newX64 == nil)) &&
			alEqual(xaAirRtFnRetOp(archX64), []any{alSym("imm-i"), 0}) &&
			alEqual(xaAirRtFnRetOp(archA64), []any{alSym("imm-i"), 1}) &&
			alEqual(xaAirRtFnRetOp(newX64), []any{alSym("imm-i"), 77})) {
			return e9
		} else {
			return alCons("m4b merge/arch-id check failed", e9)
		}
	}()
	return e10
}

// Selftest group: the non-b1 select regression, indexed routine-merge order and target-descriptor (arch-id).
// local
func xaAirRtSelftestMiscChecks(e10 any) any {
	badSelMod := xaAirRtLowerMod(
		"t_bad_sel",
		[]any{
			[]any{
				alSym("routine"),
				"f_bad_sel",
				[]any{[]any{alSym("x"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("ret"), []any{alSym("select"), alSym("x"), 1, 0}},
			},
		},
		"x86-64",
	)
	vbadSel := xaAirVerifyModOpts(badSelMod, true)
	e11 := func() any { if (alHead(vbadSel) == nil) { return e10 }; return alCons("non-b1 (select x 1 0) unexpectedly passed verification", e10) }()
	merged := xaAirRtMergeRoutineGroups(
		[]any{
			nil,
			[]any{
				[]any{alSym("routine"), "b", 1},
				[]any{alSym("routine"), alSym("a"), 2},
				"b",
				nil,
				[]any{alSym("routine"), "b", 3},
			},
			[]any{
				[]any{alSym("routine"), "c", 4},
				[]any{alSym("routine"), alSym("b"), 5},
				[]any{alSym("extra"), alSym("form")},
				[]any{alSym("routine"), "c", 6},
			},
		},
		nil,
	)
	e12 := func() any {
		if alEqual(merged, []any{
			[]any{alSym("routine"), alSym("b"), 5},
			[]any{alSym("routine"), alSym("a"), 2},
			"b",
			nil,
			[]any{alSym("routine"), "c", 6},
			[]any{alSym("extra"), alSym("form")},
		}) {
			return e11
		} else {
			return alCons("indexed runtime merge changed declaration order or override semantics", e11)
		}
	}()
	e13 := func() any {
		if (alTruthy(xaAirRtSelftestArchTdP("aarch64-apple-darwin", 1)) &&
			alTruthy(xaAirRtSelftestArchTdP("aarch64-apple-ios", 1)) &&
			alTruthy(xaAirRtSelftestArchTdP("aarch64-linux-android", 1)) &&
			alTruthy(xaAirRtSelftestArchTdP("aarch64-linux", 1)) &&
			alTruthy(xaAirRtSelftestArchTdP("x86-64-linux-android", 0)) &&
			alTruthy(xaAirRtSelftestArchTdP("x86-64-linux", 0))) {
			return e12
		} else {
			return alCons("(arch-id) ignored the ISA of a target descriptor", e12)
		}
	}()
	return e13
}

// Self-test suite verifying M4a core and M4b Alien-S v2 lowering, print/parse roundtrip, noguard GC invariants, and regressions.
func xaAirRtSelftest() any {
	mX64 := xaAirRtCoreMod("x86-64")
	mA64 := xaAirRtCoreMod("aarch64")
	e13 := func() any {
		__th_1 := xaAirRtSelftestCoreChecks(mX64, mA64)
		__th_2 := xaAirRtSelftestImplCheck(__th_1)
		__th_3 := xaAirRtSelftestGrowEqset(mX64, mA64, __th_2)
		__th_4 := xaAirRtSelftestM4bChecks(__th_3)
		return xaAirRtSelftestMiscChecks(__th_4)
	}()
	if (e13 == nil) {
		return []any{true, "xa-air-rt-selftest", xaListLen(xaAirModFuncs(mX64))}
	} else {
		return []any{nil, "xa-air-rt-selftest", reverse(e13)}
	}
}

// Index each named routine once: keep its first position and last definition, and retain unnamed forms in place.
func xaAirRtIndexRoutineGroups(groups any, forms any, byName any, order any) any {
	if (!(forms == nil)) {
		f := alHead(forms)
		nm := xaAirRtRoutineName(f)
		if stringp(nm) {
			order1 := func() any { if alHas(byName, nm) { return order }; return alCons(nm, order) }()
			return xaAirRtIndexRoutineGroups(groups, alTail(forms), alPut(byName, nm, f), order1)
		} else {
			return xaAirRtIndexRoutineGroups(groups, alTail(forms), byName, alCons(alCons(nil, f), order))
		}
	} else if (groups == nil) {
		return alCons(byName, order)
	} else {
		return xaAirRtIndexRoutineGroups(alTail(groups), alHead(groups), byName, order)
	}
}

// Resolve names in declaration order without rescanning earlier waves; boxed unnamed forms bypass lookup.
func xaAirRtEmitRoutineGroups(order any, byName any, acc any) any {
	if (order == nil) {
		return acc
	} else {
		item := alHead(order)
		form := func() any { if stringp(item) { return alGet(byName, item) }; return alTail(item) }()
		return xaAirRtEmitRoutineGroups(alTail(order), byName, alCons(form, acc))
	}
}

// Merge raw runtime waves from an empty base in one index pass and one emission pass.
func xaAirRtMergeRoutineGroupsIndexed(groups any) any {
	indexed := xaAirRtIndexRoutineGroups(groups, nil, map[any]any{}, nil)
	return xaAirRtEmitRoutineGroups(alTail(indexed), alHead(indexed), nil)
}

// Pre-shake raw merged runtime routines for backends that need all portable data records.
func xaAirRtShakenRawFromRefs(target any, uRefs any, extraRoots any) any {
	return xaAirRtShakenRawFromRefsOpts(target, uRefs, extraRoots, nil, nil)
}

// Compute raw runtime reachability, also recording references to non-routine labels for static-data liveness.
func xaAirRtRawWorklistIndexed(wl any, visited any, aliasM any, bodyM any, target any, bcloTbl any, index any) any {
	if (wl == nil) {
		return visited
	} else {
		sym := alHead(wl)
		rest := alTail(wl)
		canon := func() any { if stringp(sym) { return xaSbGetVal(sym, aliasM) }; return nil }()
		key := func() any { if (canon == nil) { return sym }; return canon }()
		if ((!stringp(key)) || alTruthy(xaSbHasP(key, visited))) {
			return xaAirRtRawWorklistIndexed(rest, visited, aliasM, bodyM, target, bcloTbl, index)
		} else {
			visited1 := xaSbPut(key, true, visited)
			deps := func() any { if (canon == nil) { return nil }; return xaAirM4bTmplDeps(index, canon, rest) }()
			next := func() any {
				if (canon == nil) {
					clo := func() any { if ((alLen(key) >= 7) && alEqual(alSub(key, 0, 7), "rt_clo_")) { return xaSbGetVal(key, bcloTbl) }; return nil }()
					if (clo == nil) {
						return xaAirRtTrampDeps(key, rest)
					} else {
						return alCons(alHead(clo), rest)
					}
				} else if alTruthy(deps) {
					return alTail(deps)
				} else {
					return xaAirRtRawScanBody(xaSbGetVal(canon, bodyM), target, bcloTbl, rest)
				}
			}()
			return xaAirRtRawWorklistIndexed(next, visited1, aliasM, bodyM, target, bcloTbl, index)
		}
	}
}

// Filter portable data by label; only data referenced by a kept routine needs eager interning in a static ELF.
func xaAirRtRawLiveData(data any, visited any, acc any) any {
	if (data == nil) {
		return reverse(acc)
	} else {
		item := alHead(data)
		return xaAirRtRawLiveData(
			alTail(data),
			visited,
			func() any { if alTruthy(xaSbHasP(alHead(item), visited)) { return alCons(item, acc) }; return acc }(),
		)
	}
}

// Parse only the portable data a static ELF interns eagerly, straight from the flattened data forms: PAL-only labels
// (pal-m) and labels the reachability walk never recorded are dropped before parsing, keeping the merged order.
// Keep live data forms in `visited` while skipping unconditionally dropped PAL labels (`pal-m`) and
// gating `rt_d_ffi_*` diagnostic strings on `rt_ffi_trap_msg` reachability (matching `xa-air-rt-drop-pal-data`).
func xaAirRtLiveDataForms(forms any, palM any, visited any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		lbl := func() any { if (pairp(f) && pairp(alTail(f))) { return alHead(alTail(f)) }; return nil }()
		if (stringp(lbl) &&
			(alTruthy(xaSbHasP(lbl, palM)) ||
				(!(alTruthy(xaSbHasP(lbl, visited)))) ||
				(alTruthy(xaAirRtPalFfiStrP(lbl)) && (!(alTruthy(xaSbHasP("rt_ffi_trap_msg", visited))))))) {
			return xaAirRtLiveDataForms(alTail(forms), palM, visited, acc)
		} else {
			dr := xaAirParseData(f)
			if alTruthy(xaAirErrP(dr)) {
				panic(alTail(dr))
			} else if (alTruthy(xaSbHasP(alHead(alTail(dr)), visited)) &&
				((!alTruthy(xaAirRtPalFfiStrP(alHead(alTail(dr))))) ||
					alTruthy(xaSbHasP("rt_ffi_trap_msg", visited)))) {
				return xaAirRtLiveDataForms(alTail(forms), palM, visited, alCons(alTail(dr), acc))
			} else {
				return xaAirRtLiveDataForms(alTail(forms), palM, visited, acc)
			}
		}
	}
}

// The program-independent half of `xa-air-rt-live-data-forms` (a fused wave computes it on a worker): every portable
// data form but the PAL-only ones (pal-m), parsed, each paired with the builtin-closure labels a scan of the record
// finds, in scan order. Returns ((label kind payload) . closures) pairs in merged order.
func xaAirRtStaticDataItems(forms any, palM any, tbl any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		lbl := func() any { if (pairp(f) && pairp(alTail(f))) { return alHead(alTail(f)) }; return nil }()
		if (stringp(lbl) && alTruthy(xaSbHasP(lbl, palM))) {
			return xaAirRtStaticDataItems(alTail(forms), palM, tbl, acc)
		} else {
			dr := xaAirParseData(f)
			if alTruthy(xaAirErrP(dr)) {
				panic(alTail(dr))
			} else {
				return xaAirRtStaticDataItems(
					alTail(forms),
					palM,
					tbl,
					alCons(alCons(alTail(dr), reverse(alTail(xaAirRtScanSexpBclos([]any{alTail(dr)}, tbl, map[any]any{}, nil)))), acc),
				)
			}
		}
	}
}

// Keep the `xa-air-rt-static-data-items` records whose label the reachability walk recorded (gating `rt_d_ffi_*`
// strings on `rt_ffi_trap_msg` reachability), in order. Returns (records . per-record-closure-lists).
func xaAirRtLiveDataItems(items any, visited any, acc any, bacc any) any {
	if (items == nil) {
		return alCons(reverse(acc), reverse(bacc))
	} else {
		it := alHead(items)
		lbl := alHead(alHead(it))
		if (alTruthy(xaSbHasP(lbl, visited)) &&
			((!alTruthy(xaAirRtPalFfiStrP(lbl))) || alTruthy(xaSbHasP("rt_ffi_trap_msg", visited)))) {
			return xaAirRtLiveDataItems(alTail(items), visited, alCons(alHead(it), acc), alCons(alTail(it), bacc))
		} else {
			return xaAirRtLiveDataItems(alTail(items), visited, acc, bacc)
		}
	}
}

// `xa-air-rt-bclo-refs-from-fn-lists` without a module, for data records whose closures were scanned per record
// (`data-lists`, in record order): the same first-occurrence merge without walking the payloads again.
func xaAirRtBcloRefsFromLists(fnLists any, dataLists any) any {
	r0 := xaAirRtMergeFnBcloLists(fnLists, map[any]any{}, nil)
	r1 := xaAirRtMergeFnBcloLists(dataLists, alHead(r0), alTail(r0))
	return reverse(alTail(r1))
}

// Map routine names (a template-selected runtime carries names) back to their merged raw forms; forms pass through.
func xaAirRtNamedForms(rforms any) any {
	if ((rforms == nil) || (!stringp(alHead(rforms)))) {
		return rforms
	} else {
		return xaAirRtNamesToForms(
			rforms,
			xaAirRtIndexFormsByName(xaAirRtFullMergedForms(), map[any]any{}),
			nil,
		)
	}
}

// Index the merged raw routine forms by routine name.
func xaAirRtIndexFormsByName(forms any, m any) any {
	if (forms == nil) {
		return m
	} else {
		nm := xaAirRtRoutineName(alHead(forms))
		return xaAirRtIndexFormsByName(
			alTail(forms),
			func() any { if stringp(nm) { return xaSbPut(nm, alHead(forms), m) }; return m }(),
		)
	}
}

// Look every name up in the form index, raising on a name that is not a runtime routine.
func xaAirRtNamesToForms(names any, m any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		f := xaSbGetVal(alHead(names), m)
		if (f == nil) {
			panic(alCat("xa-air-rt: unknown runtime routine ", alHead(names)))
		} else {
			return xaAirRtNamesToForms(alTail(names), m, alCons(f, acc))
		}
	}
}

