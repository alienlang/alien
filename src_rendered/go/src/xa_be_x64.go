// [Alien pure view (go) | 636 fns, 0 structs | 3 effectful]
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
	default:
		return alEq(a, b)
	}
}
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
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
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m map[any]any, k any) any { return m[k] }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alBigInt(s string) any { return s } // arbitrary-precision Alien integer

// List of x86-64 register names, labels, or symbol strings.
type XaBeX64StrList = []string

// List of 64-bit integer register IDs, offsets, or immediates for x86-64 codegen.
type XaBeX64I64List = []int64

// Pair of 64-bit integers representing x86-64 offsets, bounds, or register pairs.
type XaBeX64I64Pair = struct{ Head int64; Tail int64 }

// Map from integer vreg or slot indices to 64-bit stack frame offsets.
type XaBeX64SlotMap = map[int64]int64

// Association list pairing physical register names with saved stack offsets.
type XaBeX64RegOffList = []struct{ Head string; Tail int64 }

// Generic association list mapping keys of type `k` to values of type `v`.
type XaBeX64Alist[K any, V any] = []struct{ Head K; Tail V }

// Check whether a signed integer fits in Alien's 61-bit tagged fixnum range
// ([-2^60, 2^60 - 1]) so immediate constants can avoid heap bigint boxing.
func xaBeX64FixnumFits(n any) any {
	return ((n >= -1152921504606846976) && (n <= 1152921504606846975))
}

// Check whether a signed integer fits in x86-64's sign-extended imm32/disp32
// encoding window ([-2^31, 2^31 - 1]) for compact ALU and memory forms.
func xaBeX64I32Fits(n any) any {
	return ((n >= -2147483648) && (n <= 2147483647))
}

// Round a non-negative byte size up to the next multiple of the alignment
// boundary for stack frames, SIMD spill slots, and static data objects.
func xaBeX64AlignUp(n int64, align int64) int64 {
	if ((align <= 1) || (n <= 0)) {
		if (n < 0) {
			return 0
		} else {
			return n
		}
	} else {
		rem := alMod(n, align)
		if (rem == 0) {
			return n
		} else {
			return alWrap((n + alWrap((align - rem))))
		}
	}
}

// Return the larger of two fixnums; used when sizing per-function staging slots.
func xaBeX64Max2(a int64, b int64) int64 {
	if (a >= b) {
		return a
	} else {
		return b
	}
}

// Structural membership predicate over a list; used to avoid forbidden scratch
// registers when picking temporary GPRs or XMM registers.
func xaBeX64InListP[A any](x A, xs []A) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(x, alHead(xs)) {
		return true
	} else {
		return xaBeX64InListP(x, alTail(xs))
	}
}

// Tail-recursive accumulator that joins diagnostic items with "; " separators.
func xaBeX64JoinErrsLoop(errs any, acc any) any {
	if (errs == nil) {
		return acc
	} else if pairp(errs) {
		s := func() any { if stringp(alHead(errs)) { return alHead(errs) }; return formatSexp(alHead(errs)) }()
		return xaBeX64JoinErrsLoop(
			alTail(errs),
			func() any { if alEqual(acc, "") { return s }; return xaCat3(acc, "; ", s) }(),
		)
	} else {
		if stringp(errs) {
			return errs
		} else {
			return formatSexp(errs)
		}
	}
}

// Format a list of verification or checker error objects into one diagnostic string.
func xaBeX64JoinErrs(errs any) any {
	return xaBeX64JoinErrsLoop(errs, "")
}

// Convert an ASCII code point for '0'-'9', 'a'-'f', or 'A'-'F' to 0..15, or -1.
func xaBeX64HexDigit(cc int64) int64 {
	if ((cc >= 48) && (cc <= 57)) {
		return alWrap((cc - 48))
	} else if ((cc >= 97) && (cc <= 102)) {
		return alWrap((10 + alWrap((cc - 97))))
	} else if ((cc >= 65) && (cc <= 70)) {
		return alWrap((10 + alWrap((cc - 65))))
	} else {
		return -1
	}
}

// Tail-recursively parse hexadecimal digits into an unsigned integer accumulator.
func xaBeX64ParseHexLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		d := xaBeX64HexDigit(alAt(s, i))
		if (d < 0) {
			return acc
		} else {
			return xaBeX64ParseHexLoop(s, alWrap((i + 1)), n, ((acc * 16) + d))
		}
	}
}

// Reinterpret an unsigned 64-bit integer above INT64_MAX as a signed two's-complement i64.
func xaBeX64U64ToI64(u any) any {
	if (u > 9223372036854775807) {
		return (u - alBigInt("18446744073709551616"))
	} else {
		return u
	}
}

// Parse a "0x..." hex float bit-pattern literal into a signed 64-bit bit pattern.
func xaBeX64ParseHexI64(s any) any {
	return xaBeX64U64ToI64(xaBeX64ParseHexLoop(s, 2, alLen(s), 0))
}

// Map symbolic IEEE-754 special float literals (+inf, -inf, nan) to their
// signed 64-bit bit patterns for static f64 boxing and immediate loads.
func xaBeX64FloatSpecialBits(s any) any {
	low := stringDowncase(s)
	if (alEqual(low, "inf") || alEqual(low, "+inf")) {
		return 9218868437227405312
	} else if alEqual(low, "-inf") {
		return -4503599627370496
	} else if alEqual(low, "nan") {
		return 9221120237041090560
	} else {
		return nil
	}
}

// Push vector elements in reverse index order onto the quote-normalizer work stack.
func xaBeX64NormQvalPushVec(v any, i any, n any, stk any) any {
	if (i < 0) {
		return stk
	} else {
		return xaBeX64NormQvalPushVec(v, alWrap((i - 1)), n, alCons([]any{alSym("eval"), alVecRef(v, i)}, stk))
	}
}

// Convert a compile-time map literal into an association list for quote serialization.
func xaBeX64NormQvalMapAlist[Tk any, Tv any](ks []Tk, m map[Tk]Tv, acc XaBeX64Alist[Tk, Tv]) XaBeX64Alist[Tk, Tv] {
	if (ks == nil) {
		return reverse(acc)
	} else {
		k := alHead(ks)
		return xaBeX64NormQvalMapAlist(alTail(ks), m, alCons(alCons(k, alGet(m, k)), acc))
	}
}

// Iterative stack machine that rewrites maps and vectors inside quoted AIR data
// into tagged __xa_map_lit / __xa_vec_lit lists consumable by xa-cmod-add-quote.
func xaBeX64NormQvalLoop(stk any, valstk any) any {
	if (stk == nil) {
		if pairp(valstk) {
			return alHead(valstk)
		} else {
			return nil
		}
	} else {
		cmd := alHead(stk)
		rem := alTail(stk)
		tag := alHead(cmd)
		if alEq(tag, alSym("eval")) {
			x := nth(1, cmd)
			if mapp(x) {
				alist := xaBeX64NormQvalMapAlist(mapKeys(x), x, nil)
				return xaBeX64NormQvalLoop(
					alCons([]any{alSym("eval"), alist}, alCons([]any{alSym("mkmap")}, rem)),
					valstk,
				)
			} else if vecp(x) {
				n := alLen(x)
				return xaBeX64NormQvalLoop(
					xaBeX64NormQvalPushVec(x, alWrap((n - 1)), n, alCons([]any{alSym("mkvec"), n}, rem)),
					valstk,
				)
			} else if pairp(x) {
				return xaBeX64NormQvalLoop(
					alCons([]any{alSym("eval"), alHead(x)}, alCons([]any{alSym("eval"), alTail(x)}, alCons([]any{alSym("mkcons")}, rem))),
					valstk,
				)
			} else {
				return xaBeX64NormQvalLoop(rem, alCons(x, valstk))
			}
		} else if alEq(tag, alSym("mkcons")) {
			d := alHead(valstk)
			a := alHead(alTail(valstk))
			return xaBeX64NormQvalLoop(rem, alCons(alCons(a, d), alTail(alTail(valstk))))
		} else if alEq(tag, alSym("mkmap")) {
			return xaBeX64NormQvalLoop(rem, alCons(alCons(alSym("__xa_map_lit"), alHead(valstk)), alTail(valstk)))
		} else if alEq(tag, alSym("mkvec")) {
			return xaBeX64NormQvalTake(nth(1, cmd), rem, valstk, nil)
		} else {
			return xaBeX64NormQvalLoop(rem, valstk)
		}
	}
}

// Pop k normalized elements off the value stack and wrap them in a __xa_vec_lit form.
func xaBeX64NormQvalTake(k any, rem any, valstk any, acc any) any {
	if (k <= 0) {
		return xaBeX64NormQvalLoop(rem, alCons(alCons(alSym("__xa_vec_lit"), acc), valstk))
	} else {
		return xaBeX64NormQvalTake(alWrap((k - 1)), rem, alTail(valstk), alCons(alHead(valstk), acc))
	}
}

// Normalize a quoted constant datum (pairs, vectors, maps) for module quote interning.
func xaBeX64NormQval(x any) any {
	return xaBeX64NormQvalLoop([]any{[]any{alSym("eval"), x}}, nil)
}

// Resolve an AIR function name to its x86-64 code label, defaulting to "xfn_<name>".
func xaBeX64FnLbl(fname any, fnLblMap any) any {
	h := func() any { if (fnLblMap == nil) { return nil }; return alGet(fnLblMap, fname) }()
	if (h == nil) {
		return alCat("xfn_", fname)
	} else {
		return nth(0, h)
	}
}

// Resolve a function or __xa_b_ builtin name to its static closure label, keeping
// builtin closure lookup immune to user-function label map hijacking.
func xaBeX64CloLbl(fname any, fnLblMap any) any {
	if ((alLen(fname) >= 7) && alEqual(alSub(fname, 0, 7), "__xa_b_")) {
		bi := xaBuiltinInfo(alSub(fname, 7, alLen(fname)))
		if (!(bi == nil)) {
			return nth(2, bi)
		} else {
			return nil
		}
	} else {
		h := func() any { if (fnLblMap == nil) { return nil }; return alGet(fnLblMap, fname) }()
		if (!(h == nil)) {
			return nth(1, h)
		} else {
			bi := xaBuiltinInfo(fname)
			if (!(bi == nil)) {
				return nth(2, bi)
			} else {
				return alCat("xclo_", fname)
			}
		}
	}
}

// Look up a compiled function's declared fixed arity in the function label table, or -1.
func xaBeX64FnArity(fname any, fnLblMap any) any {
	h := func() any { if (fnLblMap == nil) { return nil }; return alGet(fnLblMap, fname) }()
	if (h == nil) {
		return -1
	} else {
		return nth(2, h)
	}
}

// Return all 25 caller-saved x86-64 registers (9 GPRs + 16 XMMs) clobbered
// across C/runtime ABI calls.
func xaBeX64CClobbers() XaBeX64StrList {
	return []any{
		"rax",
		"rcx",
		"rdx",
		"rsi",
		"rdi",
		"r8",
		"r9",
		"r10",
		"r11",
		"xmm0",
		"xmm1",
		"xmm2",
		"xmm3",
		"xmm4",
		"xmm5",
		"xmm6",
		"xmm7",
		"xmm8",
		"xmm9",
		"xmm10",
		"xmm11",
		"xmm12",
		"xmm13",
		"xmm14",
		"xmm15",
	}
}

// Identify runtime entry points that use the variadic (argc, argv_ptr) ABI
// instead of fixed SysV argument registers (O(1) char-bucketed dispatch).
func xaBeX64RtVariadicP(rtName string) bool {
	if ((alLen(rtName) < 8) || (!(alAt(rtName, 3) == 98)) || (!(alAt(rtName, 4) == 95))) {
		return nil
	} else {
		__xar_case_k := alAt(rtName, 5)
		switch __xar_case_k {
		case 97:
			return (alEqual(rtName, "rt_b_append") || alEqual(rtName, "rt_b_apply") || alEqual(rtName, "rt_b_add"))
		case 101:
			return alEqual(rtName, "rt_b_error")
		case 102:
			return (alEqual(rtName, "rt_b_funcall") || alEqual(rtName, "rt_b_fx_sub_v"))
		case 108:
			return alEqual(rtName, "rt_b_list")
		case 109:
			return alEqual(rtName, "rt_b_mul")
		case 112:
			return (alEqual(rtName, "rt_b_print") || alEqual(rtName, "rt_b_print_err"))
		case 115:
			return (alEqual(rtName, "rt_b_string_append") || alEqual(rtName, "rt_b_sub"))
		case 118:
			return alEqual(rtName, "rt_b_vec")
		case 120:
			return (alEqual(rtName, "rt_b_xa_jit_sandbox") ||
				alEqual(rtName, "rt_b_xa_jit_sandbox_stats") ||
				alEqual(rtName, "rt_b_xa_jit_sandbox_isolated"))
		default:
			return nil
		}
	}
}

// Whitelist runtime routines proven not to trigger GC so call.rt sites can omit
// safepoint flags and avoid forcing a counted GC frame (O(1) char-bucketed dispatch).
func xaBeX64RtNogcP(rtName string) bool {
	if (alLen(rtName) < 6) {
		return nil
	} else if ((alAt(rtName, 3) == 98) && (alAt(rtName, 4) == 95)) {
		__xar_case_k := alAt(rtName, 5)
		switch __xar_case_k {
		case 98:
			return (alEqual(rtName, "rt_b_bytes_byte") ||
				alEqual(rtName, "rt_b_bytes_u32_at") ||
				alEqual(rtName, "rt_b_bytes_find_byte") ||
				alEqual(rtName, "rt_b_bytes_skip_ws"))
		case 99:
			return (alEqual(rtName, "rt_b_char_code") || alEqual(rtName, "rt_b_char_code_at"))
		case 101:
			return (alEqual(rtName, "rt_b_eq") || alEqual(rtName, "rt_b_equal"))
		case 102:
			return (alEqual(rtName, "rt_b_fx_add") ||
				alEqual(rtName, "rt_b_fx_sub") ||
				alEqual(rtName, "rt_b_fx_mul") ||
				alEqual(rtName, "rt_b_fx_div") ||
				alEqual(rtName, "rt_b_fx_mod") ||
				alEqual(rtName, "rt_b_fx_lt") ||
				alEqual(rtName, "rt_b_fx_gt") ||
				alEqual(rtName, "rt_b_fx_le") ||
				alEqual(rtName, "rt_b_fx_ge") ||
				alEqual(rtName, "rt_b_fx_eq") ||
				alEqual(rtName, "rt_b_fxand") ||
				alEqual(rtName, "rt_b_fxor") ||
				alEqual(rtName, "rt_b_fxxor") ||
				alEqual(rtName, "rt_b_fxshl") ||
				alEqual(rtName, "rt_b_fxshr") ||
				alEqual(rtName, "rt_b_fx_sub_v") ||
				alEqual(rtName, "rt_b_functionp") ||
				alEqual(rtName, "rt_b_futurep") ||
				alEqual(rtName, "rt_b_f64p") ||
				alEqual(rtName, "rt_b_f64_vecp") ||
				alEqual(rtName, "rt_b_f32_vecp") ||
				alEqual(rtName, "rt_b_f64_vec_len") ||
				alEqual(rtName, "rt_b_f32_vec_len") ||
				alEqual(rtName, "rt_b_f64_lt") ||
				alEqual(rtName, "rt_b_f64_gt") ||
				alEqual(rtName, "rt_b_f64_eq"))
		case 103:
			return (alEqual(rtName, "rt_b_gt") || alEqual(rtName, "rt_b_ge"))
		case 105:
			return (alEqual(rtName, "rt_b_i64_vecp") ||
				alEqual(rtName, "rt_b_i32_vecp") ||
				alEqual(rtName, "rt_b_i64_vec_len") ||
				alEqual(rtName, "rt_b_i32_vec_len") ||
				alEqual(rtName, "rt_b_i32_vec_ref"))
		case 108:
			return (alEqual(rtName, "rt_b_len") ||
				alEqual(rtName, "rt_b_length") ||
				alEqual(rtName, "rt_b_lt") ||
				alEqual(rtName, "rt_b_le"))
		case 109:
			return (alEqual(rtName, "rt_b_map_get") ||
				alEqual(rtName, "rt_b_map_has") ||
				alEqual(rtName, "rt_b_map_len") ||
				alEqual(rtName, "rt_b_mapp") ||
				alEqual(rtName, "rt_b_map_get_raw") ||
				alEqual(rtName, "rt_b_map_has_raw") ||
				alEqual(rtName, "rt_b_map_get_sym_raw") ||
				alEqual(rtName, "rt_b_map_has_sym_raw"))
		case 110:
			return (alEqual(rtName, "rt_b_null") ||
				alEqual(rtName, "rt_b_not") ||
				alEqual(rtName, "rt_b_numberp") ||
				alEqual(rtName, "rt_b_num_eq") ||
				alEqual(rtName, "rt_b_nth"))
		case 112:
			return (alEqual(rtName, "rt_b_pairp") || alEqual(rtName, "rt_b_pidp"))
		case 114:
			return (alEqual(rtName, "rt_b_recv_stash_take") ||
				alEqual(rtName, "rt_b_recv_stash_put") ||
				alEqual(rtName, "rt_b_recv_deadline"))
		case 115:
			return (alEqual(rtName, "rt_b_symbolp") ||
				alEqual(rtName, "rt_b_stringp") ||
				alEqual(rtName, "rt_b_slicep") ||
				alEqual(rtName, "rt_b_string_length") ||
				alEqual(rtName, "rt_b_slice_len") ||
				alEqual(rtName, "rt_b_string_eq_at") ||
				alEqual(rtName, "rt_b_string_find") ||
				alEqual(rtName, "rt_b_slice_ref") ||
				alEqual(rtName, "rt_b_slice_eq"))
		case 117:
			return (alEqual(rtName, "rt_b_u8_vecp") ||
				alEqual(rtName, "rt_b_u8_vec_len") ||
				alEqual(rtName, "rt_b_u8_vec_ref") ||
				alEqual(rtName, "rt_b_u8_vec_find") ||
				alEqual(rtName, "rt_b_u8_vec_sum") ||
				alEqual(rtName, "rt_b_unix_close"))
		case 118:
			return (alEqual(rtName, "rt_b_vecp") || alEqual(rtName, "rt_b_vec_len"))
		default:
			return nil
		}
	} else {
		__xar_case_k := alAt(rtName, 3)
		switch __xar_case_k {
		case 97:
			return (alEqual(rtName, "rt_arena_enter") ||
				alEqual(rtName, "rt_arena_exit_mv") ||
				alEqual(rtName, "rt_arena_unwind_to") ||
				alEqual(rtName, "rt_arena_unwind_to_depth"))
		case 98:
			return alEqual(rtName, "rt_big_cmp_abs")
		case 99:
			return (alEqual(rtName, "rt_cmp") || alEqual(rtName, "rt_cmp_i"))
		case 101:
			return (alEqual(rtName, "rt_equal_bool") || alEqual(rtName, "rt_el_core"))
		case 102:
			return (alEqual(rtName, "rt_f64_unbox") || alEqual(rtName, "rt_f64_both"))
		case 109:
			return alEqual(rtName, "rt_map_get_str_range")
		case 114:
			return (alEqual(rtName, "rt_rem_slot") || alEqual(rtName, "rt_ryu_ent_mv"))
		case 115:
			return (alEqual(rtName, "rt_slice_chk") ||
				alEqual(rtName, "rt_str_range_eq") ||
				alEqual(rtName, "rt_sha256_blocks_shani"))
		case 118:
			return (alEqual(rtName, "rt_val_to_i64") || alEqual(rtName, "rt_val_to_raw_i64"))
		default:
			return nil
		}
	}
}

// Fast O(1) char-bucketed arity lookup for `rt_b_*` fixed-arity runtime helpers (returns -1 if unknown).
func xaBeX64RtFixedArityB(rtName any) any {
	__xar_case_k := alAt(rtName, 5)
	switch __xar_case_k {
	case 97:
		if (alEqual(rtName, "rt_b_at") ||
			alEqual(rtName, "rt_b_assoc") ||
			alEqual(rtName, "rt_b_append_file")) {
			return 2
		} else {
			return -1
		}
	case 98:
		if (alEqual(rtName, "rt_b_bytes_byte") ||
			alEqual(rtName, "rt_b_bytes_u32") ||
			alEqual(rtName, "rt_b_bytes_u64") ||
			alEqual(rtName, "rt_b_bytes_concat")) {
			return 1
		} else if (alEqual(rtName, "rt_b_bytes_u32_at") ||
			alEqual(rtName, "rt_b_bytes_u64_at") ||
			alEqual(rtName, "rt_b_bytes_i64_at") ||
			alEqual(rtName, "rt_b_bytes_skip_ws") ||
			alEqual(rtName, "rt_b_bytes_scan_atom")) {
			return 2
		} else if (alEqual(rtName, "rt_b_bytes_patch_u32") ||
			alEqual(rtName, "rt_b_bytes_write_file") ||
			alEqual(rtName, "rt_b_bytes_find_byte")) {
			return 3
		} else {
			return -1
		}
	case 99:
		if alEqual(rtName, "rt_b_cons") {
			return 2
		} else if (alEqual(rtName, "rt_b_car") ||
			alEqual(rtName, "rt_b_cdr") ||
			alEqual(rtName, "rt_b_cadr") ||
			alEqual(rtName, "rt_b_cddr") ||
			alEqual(rtName, "rt_b_caar") ||
			alEqual(rtName, "rt_b_cdar") ||
			alEqual(rtName, "rt_b_char_code")) {
			return 1
		} else if alEqual(rtName, "rt_b_char_code_at") {
			return 2
		} else if alEqual(rtName, "rt_b_cli_args") {
			return 0
		} else {
			return -1
		}
	case 101:
		if (alEqual(rtName, "rt_b_eq") || alEqual(rtName, "rt_b_equal") || alEqual(rtName, "rt_b_elt")) {
			return 2
		} else {
			return -1
		}
	case 102:
		if (alEqual(rtName, "rt_b_fx_add") ||
			alEqual(rtName, "rt_b_fx_sub") ||
			alEqual(rtName, "rt_b_fx_mul") ||
			alEqual(rtName, "rt_b_fx_div") ||
			alEqual(rtName, "rt_b_fx_mod") ||
			alEqual(rtName, "rt_b_fx_lt") ||
			alEqual(rtName, "rt_b_fx_gt") ||
			alEqual(rtName, "rt_b_fx_le") ||
			alEqual(rtName, "rt_b_fx_ge") ||
			alEqual(rtName, "rt_b_fx_eq") ||
			alEqual(rtName, "rt_b_fxand") ||
			alEqual(rtName, "rt_b_fxor") ||
			alEqual(rtName, "rt_b_fxxor") ||
			alEqual(rtName, "rt_b_fxshl") ||
			alEqual(rtName, "rt_b_fxshr") ||
			alEqual(rtName, "rt_b_f64_add") ||
			alEqual(rtName, "rt_b_f64_sub") ||
			alEqual(rtName, "rt_b_f64_mul") ||
			alEqual(rtName, "rt_b_f64_div") ||
			alEqual(rtName, "rt_b_f64_lt") ||
			alEqual(rtName, "rt_b_f64_gt") ||
			alEqual(rtName, "rt_b_f64_eq") ||
			alEqual(rtName, "rt_b_f64_vec_ref") ||
			alEqual(rtName, "rt_b_f64_vec_dot") ||
			alEqual(rtName, "rt_b_f64_vec_add") ||
			alEqual(rtName, "rt_b_f64_vec_mul") ||
			alEqual(rtName, "rt_b_f64_vec_scale") ||
			alEqual(rtName, "rt_b_f32_vec_make") ||
			alEqual(rtName, "rt_b_f32_vec_ref") ||
			alEqual(rtName, "rt_b_f32_vec_dot") ||
			alEqual(rtName, "rt_b_f32_vec_add") ||
			alEqual(rtName, "rt_b_f32_vec_scale")) {
			return 2
		} else if (alEqual(rtName, "rt_b_functionp") ||
			alEqual(rtName, "rt_b_futurep") ||
			alEqual(rtName, "rt_b_f64p") ||
			alEqual(rtName, "rt_b_f64_vecp") ||
			alEqual(rtName, "rt_b_f32_vecp") ||
			alEqual(rtName, "rt_b_f64") ||
			alEqual(rtName, "rt_b_f64_to_int") ||
			alEqual(rtName, "rt_b_f64_to_str") ||
			alEqual(rtName, "rt_b_f64_sqrt") ||
			alEqual(rtName, "rt_b_format_sexp") ||
			alEqual(rtName, "rt_b_format_program") ||
			alEqual(rtName, "rt_b_force") ||
			alEqual(rtName, "rt_b_future") ||
			alEqual(rtName, "rt_b_f64_vec_from_list") ||
			alEqual(rtName, "rt_b_f64_vec_len") ||
			alEqual(rtName, "rt_b_f64_vec_sum") ||
			alEqual(rtName, "rt_b_f32_vec_from_list") ||
			alEqual(rtName, "rt_b_f32_vec_len") ||
			alEqual(rtName, "rt_b_f32_vec_sum")) {
			return 1
		} else if (alEqual(rtName, "rt_b_f64_vec_axpy") ||
			alEqual(rtName, "rt_b_f64_vec_set") ||
			alEqual(rtName, "rt_b_f32_vec_set")) {
			return 3
		} else {
			return -1
		}
	case 103:
		if (alEqual(rtName, "rt_b_gt") || alEqual(rtName, "rt_b_ge")) {
			return 2
		} else {
			return -1
		}
	case 104:
		if alEqual(rtName, "rt_b_hmac_sha256") {
			return 2
		} else {
			return -1
		}
	case 105:
		if (alEqual(rtName, "rt_b_int") ||
			alEqual(rtName, "rt_b_i64_vecp") ||
			alEqual(rtName, "rt_b_i32_vecp") ||
			alEqual(rtName, "rt_b_i64_vec_from_list") ||
			alEqual(rtName, "rt_b_i64_vec_len") ||
			alEqual(rtName, "rt_b_i64_vec_sum") ||
			alEqual(rtName, "rt_b_i32_vec_from_list") ||
			alEqual(rtName, "rt_b_i32_vec_len") ||
			alEqual(rtName, "rt_b_i32_vec_sum")) {
			return 1
		} else if (alEqual(rtName, "rt_b_i64_vec_make") ||
			alEqual(rtName, "rt_b_i64_vec_ref") ||
			alEqual(rtName, "rt_b_i32_vec_make") ||
			alEqual(rtName, "rt_b_i32_vec_ref") ||
			alEqual(rtName, "rt_b_i32_vec_add") ||
			alEqual(rtName, "rt_b_i32_vec_dot")) {
			return 2
		} else if (alEqual(rtName, "rt_b_i64_vec_set") || alEqual(rtName, "rt_b_i32_vec_set")) {
			return 3
		} else {
			return -1
		}
	case 108:
		if (alEqual(rtName, "rt_b_len") || alEqual(rtName, "rt_b_length")) {
			return 1
		} else if (alEqual(rtName, "rt_b_lt") || alEqual(rtName, "rt_b_le")) {
			return 2
		} else {
			return -1
		}
	case 109:
		if (alEqual(rtName, "rt_b_map_get") ||
			alEqual(rtName, "rt_b_map_has") ||
			alEqual(rtName, "rt_b_map_del") ||
			alEqual(rtName, "rt_b_map_get_raw") ||
			alEqual(rtName, "rt_b_map_has_raw") ||
			alEqual(rtName, "rt_b_map_get_sym_raw") ||
			alEqual(rtName, "rt_b_map_has_sym_raw") ||
			alEqual(rtName, "rt_b_map_merge") ||
			alEqual(rtName, "rt_b_member") ||
			alEqual(rtName, "rt_b_make_pid")) {
			return 2
		} else if alEqual(rtName, "rt_b_map_put") {
			return 3
		} else if (alEqual(rtName, "rt_b_mapp") ||
			alEqual(rtName, "rt_b_map_len") ||
			alEqual(rtName, "rt_b_map_keys") ||
			alEqual(rtName, "rt_b_map_from_pairs") ||
			alEqual(rtName, "rt_b_mmap_file") ||
			alEqual(rtName, "rt_b_monitor")) {
			return 1
		} else if alEqual(rtName, "rt_b_make_map") {
			return 0
		} else {
			return -1
		}
	case 110:
		if alEqual(rtName, "rt_b_nth") {
			return 2
		} else if (alEqual(rtName, "rt_b_null") ||
			alEqual(rtName, "rt_b_not") ||
			alEqual(rtName, "rt_b_numberp") ||
			alEqual(rtName, "rt_b_number_to_string")) {
			return 1
		} else if (alEqual(rtName, "rt_b_num_eq") || alEqual(rtName, "rt_b_node_listen")) {
			return 2
		} else if alEqual(rtName, "rt_b_node_connect") {
			return 3
		} else {
			return -1
		}
	case 112:
		if (alEqual(rtName, "rt_b_pairp") ||
			alEqual(rtName, "rt_b_pidp") ||
			alEqual(rtName, "rt_b_parse_lisp") ||
			alEqual(rtName, "rt_b_par_run") ||
			alEqual(rtName, "rt_b_proc_spawn") ||
			alEqual(rtName, "rt_b_proc_read_line") ||
			alEqual(rtName, "rt_b_proc_wait")) {
			return 1
		} else if (alEqual(rtName, "rt_b_pmap") ||
			alEqual(rtName, "rt_b_pmap_vec") ||
			alEqual(rtName, "rt_b_proc_write")) {
			return 2
		} else if alEqual(rtName, "rt_b_put") {
			return 3
		} else if alEqual(rtName, "rt_b_pfold") {
			return 4
		} else {
			return -1
		}
	case 114:
		if (alEqual(rtName, "rt_b_reverse") ||
			alEqual(rtName, "rt_b_read_file") ||
			alEqual(rtName, "rt_b_recv_timeout") ||
			alEqual(rtName, "rt_b_recv_deadline") ||
			alEqual(rtName, "rt_b_recv_mbox_raw") ||
			alEqual(rtName, "rt_b_recv_stash_put")) {
			return 1
		} else if (alEqual(rtName, "rt_b_read_line") ||
			alEqual(rtName, "rt_b_recv") ||
			alEqual(rtName, "rt_b_recv_stash_take")) {
			return 0
		} else {
			return -1
		}
	case 115:
		if (alEqual(rtName, "rt_b_symbolp") ||
			alEqual(rtName, "rt_b_stringp") ||
			alEqual(rtName, "rt_b_slicep") ||
			alEqual(rtName, "rt_b_string_length") ||
			alEqual(rtName, "rt_b_slice_len") ||
			alEqual(rtName, "rt_b_str") ||
			alEqual(rtName, "rt_b_sym") ||
			alEqual(rtName, "rt_b_string_downcase") ||
			alEqual(rtName, "rt_b_string_to_symbol") ||
			alEqual(rtName, "rt_b_symbol_to_string") ||
			alEqual(rtName, "rt_b_string_to_number") ||
			alEqual(rtName, "rt_b_sha256") ||
			alEqual(rtName, "rt_b_sys_stat") ||
			alEqual(rtName, "rt_b_sys_lstat") ||
			alEqual(rtName, "rt_b_sys_readlink") ||
			alEqual(rtName, "rt_b_sys_mkdir") ||
			alEqual(rtName, "rt_b_sys_unlink") ||
			alEqual(rtName, "rt_b_sys_readdir") ||
			alEqual(rtName, "rt_b_slice_to_string") ||
			alEqual(rtName, "rt_b_slice_to_symbol")) {
			return 1
		} else if (alEqual(rtName, "rt_b_string_ref") ||
			alEqual(rtName, "rt_b_string_join") ||
			alEqual(rtName, "rt_b_spawn") ||
			alEqual(rtName, "rt_b_send") ||
			alEqual(rtName, "rt_b_sys_rename") ||
			alEqual(rtName, "rt_b_sys_exec") ||
			alEqual(rtName, "rt_b_slice_ref") ||
			alEqual(rtName, "rt_b_slice_eq")) {
			return 2
		} else if (alEqual(rtName, "rt_b_substring") ||
			alEqual(rtName, "rt_b_string_eq_at") ||
			alEqual(rtName, "rt_b_string_find") ||
			alEqual(rtName, "rt_b_slice")) {
			return 3
		} else if (alEqual(rtName, "rt_b_sys_argv") ||
			alEqual(rtName, "rt_b_sys_time_ns") ||
			alEqual(rtName, "rt_b_sys_getcwd") ||
			alEqual(rtName, "rt_b_self")) {
			return 0
		} else {
			return -1
		}
	case 117:
		if (alEqual(rtName, "rt_b_unix_listen") ||
			alEqual(rtName, "rt_b_unix_accept") ||
			alEqual(rtName, "rt_b_unix_connect") ||
			alEqual(rtName, "rt_b_unix_read_line") ||
			alEqual(rtName, "rt_b_unix_close") ||
			alEqual(rtName, "rt_b_u8_vecp") ||
			alEqual(rtName, "rt_b_u8_vec_from_list") ||
			alEqual(rtName, "rt_b_u8_vec_len") ||
			alEqual(rtName, "rt_b_u8_vec_sum")) {
			return 1
		} else if (alEqual(rtName, "rt_b_unix_write") ||
			alEqual(rtName, "rt_b_u8_vec_make") ||
			alEqual(rtName, "rt_b_u8_vec_ref")) {
			return 2
		} else if (alEqual(rtName, "rt_b_unix_read_line_bounded") ||
			alEqual(rtName, "rt_b_unix_write_bounded") ||
			alEqual(rtName, "rt_b_u8_vec_set") ||
			alEqual(rtName, "rt_b_u8_vec_find")) {
			return 3
		} else {
			return -1
		}
	case 118:
		if alEqual(rtName, "rt_b_vec_ref") {
			return 2
		} else if (alEqual(rtName, "rt_b_vecp") || alEqual(rtName, "rt_b_vec_len")) {
			return 1
		} else if alEqual(rtName, "rt_b_vec_set") {
			return 3
		} else {
			return -1
		}
	case 119:
		if alEqual(rtName, "rt_b_write_stdout") {
			return 1
		} else if (alEqual(rtName, "rt_b_write_file") || alEqual(rtName, "rt_b_write_elf_raw")) {
			return 2
		} else {
			return -1
		}
	case 120:
		if alEqual(rtName, "rt_b_xa_try") {
			return 1
		} else if alEqual(rtName, "rt_b_xa_jit_call") {
			return 3
		} else {
			return -1
		}
	default:
		return -1
	}
}

// Lookup table for fixed-arity runtime helpers (O(1) char-bucketed dispatch; returns -1 if unknown).
func xaBeX64RtFixedArity1(rtName any) any {
	if (alLen(rtName) < 6) {
		return -1
	} else if ((alAt(rtName, 3) == 98) && (alAt(rtName, 4) == 95)) {
		return xaBeX64RtFixedArityB(rtName)
	} else {
		return xaBeX64RtFixedArity2(rtName)
	}
}

// Lookup table for non-`rt_b_*` fixed-arity runtime helpers, or -1 if unknown.
func xaBeX64RtFixedArity2(rtName any) any {
	__xar_case_k := alAt(rtName, 3)
	switch __xar_case_k {
	case 97:
		if alEqual(rtName, "rt_alloc") {
			return 1
		} else if alEqual(rtName, "rt_add2") {
			return 2
		} else if alEqual(rtName, "rt_alloc_clo") {
			return 4
		} else if (alEqual(rtName, "rt_arena_enter") || alEqual(rtName, "rt_arena_exit_mv")) {
			return 0
		} else if alEqual(rtName, "rt_arena_exit") {
			return 1
		} else if (alEqual(rtName, "rt_arena_unwind_to") || alEqual(rtName, "rt_arena_unwind_to_depth")) {
			return 2
		} else {
			return -1
		}
	case 99:
		if (alEqual(rtName, "rt_cmp") ||
			alEqual(rtName, "rt_cmp_i") ||
			alEqual(rtName, "rt_cstr_to_num") ||
			alEqual(rtName, "rt_call_clo_vec")) {
			return 2
		} else if alEqual(rtName, "rt_call_clo") {
			return 3
		} else if alEqual(rtName, "rt_clone_thread") {
			return 4
		} else {
			return -1
		}
	case 100:
		if alEqual(rtName, "rt_div2") {
			return 2
		} else {
			return -1
		}
	case 101:
		if alEqual(rtName, "rt_equal_bool") {
			return 2
		} else {
			return -1
		}
	case 102:
		if (alEqual(rtName, "rt_f64_unbox") ||
			alEqual(rtName, "rt_f64_box") ||
			alEqual(rtName, "rt_f64_box_slow") ||
			alEqual(rtName, "rt_f64_to_str_raw") ||
			alEqual(rtName, "rt_fbip_reverse")) {
			return 1
		} else if (alEqual(rtName, "rt_fbip_vec_set") || alEqual(rtName, "rt_fbip_map_put")) {
			return 3
		} else {
			return -1
		}
	case 105:
		if alEqual(rtName, "rt_i64_to_val") {
			return 1
		} else {
			return -1
		}
	case 106:
		if alEqual(rtName, "rt_jit_invoke_tramp") {
			return 7
		} else {
			return -1
		}
	case 109:
		if (alEqual(rtName, "rt_mul2") || alEqual(rtName, "rt_mod2")) {
			return 2
		} else if alEqual(rtName, "rt_map_get_str_range") {
			return 4
		} else {
			return -1
		}
	case 110:
		if alEqual(rtName, "rt_neg") {
			return 1
		} else {
			return -1
		}
	case 112:
		if (alEqual(rtName, "rt_prim_oob") || alEqual(rtName, "rt_prim_oob_val")) {
			return 0
		} else {
			return -1
		}
	case 114:
		if alEqual(rtName, "rt_rem_slot") {
			return 2
		} else {
			return -1
		}
	case 115:
		if (alEqual(rtName, "rt_sub2") || alEqual(rtName, "rt_str_append2")) {
			return 2
		} else if alEqual(rtName, "rt_sb_longjmp") {
			return 1
		} else if (alEqual(rtName, "rt_slice_chk") ||
			alEqual(rtName, "rt_str_range_to_str") ||
			alEqual(rtName, "rt_str_range_to_sym") ||
			alEqual(rtName, "rt_sha256_blocks_shani")) {
			return 3
		} else if alEqual(rtName, "rt_str_range_eq") {
			return 4
		} else {
			return -1
		}
	case 117:
		if (alEqual(rtName, "rt_unwind_return") || alEqual(rtName, "rt_u64_to_val")) {
			return 1
		} else {
			return -1
		}
	case 118:
		if (alEqual(rtName, "rt_val_to_i64") || alEqual(rtName, "rt_val_to_raw_i64")) {
			return 1
		} else if (alEqual(rtName, "rt_vref_f64s") || alEqual(rtName, "rt_vref_i64s")) {
			return 2
		} else {
			return -1
		}
	default:
		return -1
	}
}

// Build the runtime ABI descriptor (name, arity, variadic-p, gc-p, clobbers, kind)
// driving MIR safepoint flags and call.rt / tailcall.rt lowering.
func xaBeX64RtAbi(rtName any) any {
	varP := xaBeX64RtVariadicP(rtName)
	arity := func() any { if alTruthy(varP) { return -1 }; return xaBeX64RtFixedArity1(rtName) }()
	gcP := (!alTruthy(xaBeX64RtNogcP(rtName)))
	clobs := xaBeX64CClobbers()
	kind := func() any { if alTruthy(varP) { return alSym("variadic") }; return alSym("fixed") }()
	return []any{rtName, arity, varP, gcP, clobs, kind}
}

// Map an x86-64 GPR name ("rax".."r15") to its hardware encoding index 0..15, or -1.
func xaBeX64GprId(rname any) any {
	if (!stringp(rname)) {
		return -1
	} else {
		n := alLen(rname)
		if (n == 3) {
			if (!(alAt(rname, 0) == 114)) {
				return -1
			} else {
				__xar_case_k := alAt(rname, 1)
				switch __xar_case_k {
				case 97:
					if (alAt(rname, 2) == 120) {
						return 0
					} else {
						return -1
					}
				case 99:
					if (alAt(rname, 2) == 120) {
						return 1
					} else {
						return -1
					}
				case 100:
					__xar_case_k_2 := alAt(rname, 2)
					switch __xar_case_k_2 {
					case 120:
						return 2
					case 105:
						return 7
					default:
						return -1
					}
				case 98:
					__xar_case_k_2 := alAt(rname, 2)
					switch __xar_case_k_2 {
					case 120:
						return 3
					case 112:
						return 5
					default:
						return -1
					}
				case 115:
					__xar_case_k_2 := alAt(rname, 2)
					switch __xar_case_k_2 {
					case 112:
						return 4
					case 105:
						return 6
					default:
						return -1
					}
				case 49:
					c2 := alAt(rname, 2)
					if ((c2 >= 48) && (c2 <= 53)) {
						return alWrap((10 + alWrap((c2 - 48))))
					} else {
						return -1
					}
				default:
					return -1
				}
			}
		} else if (n == 2) {
			if (!(alAt(rname, 0) == 114)) {
				return -1
			} else {
				__xar_case_k := alAt(rname, 1)
				switch __xar_case_k {
				case 56:
					return 8
				case 57:
					return 9
				default:
					return -1
				}
			}
		} else {
			return -1
		}
	}
}

// Map an x86-64 XMM register name ("xmm0".."xmm15") to its index 0..15, or -1.
func xaBeX64XmmId(rname any) any {
	if (!stringp(rname)) {
		return -1
	} else {
		n := alLen(rname)
		if ((n == 4) && (alAt(rname, 0) == 120) && (alAt(rname, 1) == 109) && (alAt(rname, 2) == 109)) {
			c3 := alAt(rname, 3)
			if ((c3 >= 48) && (c3 <= 57)) {
				return alWrap((c3 - 48))
			} else {
				return -1
			}
		} else if ((n == 5) &&
			(alAt(rname, 0) == 120) &&
			(alAt(rname, 1) == 109) &&
			(alAt(rname, 2) == 109) &&
			(alAt(rname, 3) == 49)) {
			c4 := alAt(rname, 4)
			if ((c4 >= 48) && (c4 <= 53)) {
				return alWrap((10 + alWrap((c4 - 48))))
			} else {
				return -1
			}
		} else {
			return -1
		}
	}
}

// Parse a 256-bit "ymmN" edge-copy location name (tagged by `xa-be-x64-ymm-loc` for 32-byte vector vregs) to its
// register id, or -1.
func xaBeX64YmmId(rname any) any {
	if (!stringp(rname)) {
		return -1
	} else {
		n := alLen(rname)
		if ((n == 4) && (alAt(rname, 0) == 121) && (alAt(rname, 1) == 109) && (alAt(rname, 2) == 109)) {
			c3 := alAt(rname, 3)
			if ((c3 >= 48) && (c3 <= 57)) {
				return alWrap((c3 - 48))
			} else {
				return -1
			}
		} else if ((n == 5) &&
			(alAt(rname, 0) == 121) &&
			(alAt(rname, 1) == 109) &&
			(alAt(rname, 2) == 109) &&
			(alAt(rname, 3) == 49)) {
			c4 := alAt(rname, 4)
			if ((c4 >= 48) && (c4 <= 53)) {
				return alWrap((10 + alWrap((c4 - 48))))
			} else {
				return -1
			}
		} else {
			return -1
		}
	}
}

// Retag an XMM register location of a 32-byte vector vreg as "ymmN" so parallel copies move all 256 bits; a
// 256-bit vector is never spilled (its 16-byte slots cannot hold it), so any other location fails closed.
func xaBeX64YmmLoc(loc any) any {
	xid := xaBeX64XmmId(loc)
	if (xid >= 0) {
		return alCat("ymm", alStr(xid))
	} else {
		panic(alCat("x64 SIMD: 256-bit vector not register-resident at a block edge: ", formatSexp(loc)))
	}
}

// Frame descriptor:
// (vec 'x64-frame counted-p frameless-p n-gc-ra max-stage-slots n-tot
//      stage-start saved-roots-regs saved-raw-offs raw-off-map
//      tmp0-off tmp1-off tmp2-off tmp3-off raw-sub total-frame-bytes vrep-m has-simd live-m
//      prof-fid prof-off alloca-base alloca-map
//      pos-after-prof top-used xloc-map)
// Frame accessor: whether the prologue emits a GC-scanned counted slot header.
func xaBeX64FrCountedP(fr any) any {
	return alAt(fr, 1)
}

// Frame accessor: whether the function omits push rbp / mov rbp, rsp completely.
func xaBeX64FrFramelessP(fr any) any {
	return alAt(fr, 2)
}

// Frame accessor: count of RA-assigned GC spill slots plus saved callee-root slots.
func xaBeX64FrNGcRa(fr any) any {
	return alAt(fr, 3)
}

// Frame accessor: peak GC-rooted call/closure/arena staging slots needed in this function.
func xaBeX64FrMaxStage(fr any) any {
	return alAt(fr, 4)
}

// Frame accessor: total GC-scanned qwords pushed below rbp (RA GC slots + staging slots).
func xaBeX64FrNTot(fr any) any {
	return alAt(fr, 5)
}

// Frame accessor: starting GC-slot index of the reusable call/closure staging area.
func xaBeX64FrStageStart(fr any) any {
	return alAt(fr, 6)
}

// Frame accessor: ordered list of callee-saved root GPR names preserved across the call.
func xaBeX64FrSavedRoots(fr any) any {
	return alAt(fr, 7)
}

// Frame accessor: (reg . rbp-disp) pairs for saving callee-saved roots in uncounted frames.
func xaBeX64FrSavedRawOffs(fr any) any {
	return alAt(fr, 8)
}

// Frame accessor: map from RA raw/SIMD spill slot index to negative rbp byte displacement.
func xaBeX64FrRawMap(fr any) any {
	return alAt(fr, 9)
}

// Frame accessor: rbp offset of 16B-aligned backend scratch region tmp0.
func xaBeX64FrTmp0(fr any) any {
	return alAt(fr, 10)
}

// Frame accessor: rbp offset of 16B-aligned backend scratch region tmp1.
func xaBeX64FrTmp1(fr any) any {
	return alAt(fr, 11)
}

// Frame accessor: rbp offset of 16B-aligned backend scratch region tmp2.
func xaBeX64FrTmp2(fr any) any {
	return alAt(fr, 12)
}

// Frame accessor: rbp offset of 16B-aligned backend scratch region tmp3.
func xaBeX64FrTmp3(fr any) any {
	return alAt(fr, 13)
}

// Frame accessor: bytes to subtract from rsp below the pushed GC header+slots.
func xaBeX64FrRawSub(fr any) any {
	return alAt(fr, 14)
}

// Frame accessor: total 16B-aligned frame bytes allocated below saved rbp.
func xaBeX64FrTotBytes(fr any) any {
	return alAt(fr, 15)
}

// Frame accessor: map from vreg id to normalized representation (e.g. "simd", "f64", "val").
func xaBeX64FrVrepM(fr any) any {
	return alAt(fr, 16)
}

// Frame accessor: whether any vreg uses 128-bit SIMD, forcing 16-byte XMM save/restore.
func xaBeX64FrHasSimd(fr any) any {
	return alAt(fr, 17)
}

// Frame accessor: set of vreg ids with non-negative live intervals (filters dead defs/params).
func xaBeX64FrLiveM(fr any) any {
	return alAt(fr, 18)
}

// Frame accessor: numeric profiler function id from (prof-fid N), or nil when unprofiled.
func xaBeX64FrProfFid(fr any) any {
	return alAt(fr, 19)
}

// Frame accessor: rbp offset of the 8-byte RDTSC entry timestamp slot when profiling is enabled.
func xaBeX64FrProfOff(fr any) any {
	return alAt(fr, 20)
}

// Frame accessor: lowest negative rbp displacement anchoring l.alloca raw stack buffers.
func xaBeX64FrAllocaBase(fr any) any {
	return alAt(fr, 21)
}

// Frame accessor: map from l.alloca destination vreg name to byte offset from alloca-base.
func xaBeX64FrAllocaMap(fr any) any {
	return alAt(fr, 22)
}

// Frame accessor: frame byte offset immediately after the optional profiler timestamp slot.
func xaBeX64FrPosAfterProf(fr any) any {
	return alAt(fr, 23)
}

// Frame accessor: total bytes occupied by GC header and slots above the raw frame area.
func xaBeX64FrTopUsed(fr any) any {
	return alAt(fr, 24)
}

// Frame accessor: pre-resolved map from AIR vreg name directly to its concrete x86-64 operand.
func xaBeX64FrXlocMap(fr any) any {
	return alAt(fr, 25)
}

// Test whether an AIR attribute list carries a truthy boolean flag (bare or (key val)).
func xaBeX64AttrFlagP(attrs any, key any) any {
	h := xaAirVGetAttr(attrs, key)
	if (h == nil) {
		return xaAirVHasAttrP(attrs, key)
	} else {
		return (!(alTail(h) == nil))
	}
}

// True when operand `op` is a vreg defined by `l.shl x k` with a constant 3 <= k < 64: its low three bits are
// already zero, so an `l.fix.word` tag mask on it is a no-op.
func xaBeX64OpShl3P(op any, airFn any) any {
	if (!(alEq(xaAirVOpTag(op), alSym("var")))) {
		return nil
	} else {
		ve := xaAirVValEntry(xaAirVOpArg1(op), xaAirFnValtbl(airFn))
		if ((ve == nil) ||
			(!(alEqual(alStr(nth(5, ve)), "l.shl"))) ||
			(!(numberp(nth(3, ve)))) ||
			(!(numberp(nth(4, ve)))) ||
			(nth(3, ve) < 0) ||
			(nth(4, ve) < 0) ||
			(nth(3, ve) >= xaAirVNblks(xaAirFnBlocks(airFn)))) {
			return nil
		} else {
			blk := xaAirVBlkAt(xaAirFnBlocks(airFn), nth(3, ve))
			insts := xaAirBlkInsts(blk)
			dins := func() any { if (nth(4, ve) < xaAirVNinsts(insts)) { return xaAirVInstAt(insts, nth(4, ve)) }; return nil }()
			dds := func() any { if (dins == nil) { return nil }; return xaAirInstDsts(dins) }()
			a := func() any { if (dins == nil) { return nil }; return xaAirInstArgs(dins) }()
			return ((!(dins == nil)) &&
				alEqual(alStr(xaAirInstOp(dins)), "l.shl") &&
				pairp(dds) &&
				(alTail(dds) == nil) &&
				alEqual(xaAirVDstName(alHead(dds)), xaAirVOpArg1(op)) &&
				alEqual(alStr(xaAirVDstType(alHead(dds))), "i64") &&
				pairp(a) &&
				pairp(alTail(a)) &&
				alEq(xaAirVOpTag(nth(1, a)), alSym("imm-i")) &&
				numberp(xaAirVOpArg1(nth(1, a))) &&
				(xaAirVOpArg1(nth(1, a)) >= 3) &&
				(xaAirVOpArg1(nth(1, a)) < 64))
		}
	}
}

// Verify all switch arm keys are fixnum-sized integers and find their [min, max] bounds.
func xaBeX64SwitchJtblScan(arms any, scrutValP any, mn any, mx any, n any) any {
	if (arms == nil) {
		return []any{n, mn, mx}
	} else {
		key := xaAirVOpArg1(alHead(arms))
		if ((!numberp(key)) || f64p(key) || (!alTruthy(xaBeX64FixnumFits(key)))) {
			return nil
		} else {
			nmn := func() any { if ((mn == nil) || (key < mn)) { return key }; return mn }()
			nmx := func() any { if ((mx == nil) || (key > mx)) { return key }; return mx }()
			return xaBeX64SwitchJtblScan(alTail(arms), scrutValP, nmn, nmx, alWrap((n + 1)))
		}
	}
}

// Decide whether a switch terminator qualifies for dense jump-table lowering
// (>=4 integer arms, span <= 256, density <= 2*n + 8) and extract its dispatch descriptor.
func xaBeX64SwitchJtblInfo(args any, valtbl any) any {
	if (!pairp(args)) {
		return nil
	} else {
		opScrut := alHead(args)
		sty := xaAirVOpType(opScrut, valtbl)
		scrutValP := xaAirVTypeIsP(sty, "val")
		revRest := reverse(alTail(args))
		defBref := alHead(revRest)
		arms := reverse(alTail(revRest))
		sc := xaBeX64SwitchJtblScan(arms, scrutValP, nil, nil, 0)
		if (sc == nil) {
			return nil
		} else {
			n := nth(0, sc)
			mn := nth(1, sc)
			mx := nth(2, sc)
			span := ((mx - mn) + 1)
			if ((n >= 4) && (span > 0) && (span <= 256) && (span <= (alWrap((2 * n)) + 8))) {
				return []any{opScrut, scrutValP, mn, span, arms, defBref}
			} else {
				return nil
			}
		}
	}
}

// Scan allocated vregs to find the highest raw-slot index and mark which slots hold 16B SIMD values.
func xaBeX64ScanRawSlots(vregs any, i any, n any, locMap any, simdM any, maxIdx any) any {
	if (i >= n) {
		return alCons(simdM, maxIdx)
	} else {
		vr := alVecRef(vregs, i)
		vid := xaAirRaVregId(vr)
		rep := xaAirRaVregRep(vr)
		loc := alGet(locMap, vid)
		if ((!(loc == nil)) && alTruthy(xaAirRaRawSlotP(loc))) {
			sidx := nth(1, loc)
			nmax := func() any { if (sidx > maxIdx) { return sidx }; return maxIdx }()
			nsm := func() any { if alEqual(rep, "simd") { return alPut(simdM, sidx, true) }; return simdM }()
			return xaBeX64ScanRawSlots(vregs, alWrap((i + 1)), n, locMap, nsm, nmax)
		} else {
			return xaBeX64ScanRawSlots(vregs, alWrap((i + 1)), n, locMap, simdM, maxIdx)
		}
	}
}

// Detect whether any MIR vreg has "simd" representation so XMM helpers preserve full 128-bit lanes.
func xaBeX64VregsHasSimdP(vregs any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alEqual(xaAirRaVregRep(alVecRef(vregs, i)), "simd") {
		return true
	} else {
		return xaBeX64VregsHasSimdP(vregs, alWrap((i + 1)), n)
	}
}

// Partition raw spill slot indices 0..max into 16-byte SIMD slots and 8-byte scalar slots.
func xaBeX64SplitRawSlots(i int64, maxIdx int64, simdM any, s16Acc XaBeX64I64List, s8Acc XaBeX64I64List) struct{ Head XaBeX64I64List; Tail XaBeX64I64List } {
	if (i > maxIdx) {
		return alCons(reverse(s16Acc), reverse(s8Acc))
	} else if alHas(simdM, i) {
		return xaBeX64SplitRawSlots(alWrap((i + 1)), maxIdx, simdM, alCons(i, s16Acc), s8Acc)
	} else {
		return xaBeX64SplitRawSlots(alWrap((i + 1)), maxIdx, simdM, s16Acc, alCons(i, s8Acc))
	}
}

// Assign 16-byte-aligned negative rbp offsets to each SIMD raw spill slot.
func xaBeX64Map16bSlots(slots XaBeX64I64List, basePos int64, m XaBeX64SlotMap) XaBeX64SlotMap {
	if (slots == nil) {
		return m
	} else {
		npos := alWrap((basePos + 16))
		return xaBeX64Map16bSlots(alTail(slots), npos, alPut(m, alHead(slots), alWrap((0 - npos))))
	}
}

// Assign 8-byte negative rbp offsets to each scalar raw spill slot.
func xaBeX64Map8bSlots(slots XaBeX64I64List, basePos int64, m XaBeX64SlotMap) XaBeX64SlotMap {
	if (slots == nil) {
		return m
	} else {
		npos := alWrap((basePos + 8))
		return xaBeX64Map8bSlots(alTail(slots), npos, alPut(m, alHead(slots), alWrap((0 - npos))))
	}
}

// Unwrap RA saved-root entries into a plain list of callee-saved GPR names.
func xaBeX64ExtractRootRegs(savedRoots any, acc XaBeX64StrList) XaBeX64StrList {
	if (savedRoots == nil) {
		return reverse(acc)
	} else {
		it := alHead(savedRoots)
		r := func() any { if pairp(it) { return alTail(it) }; return it }()
		return xaBeX64ExtractRootRegs(alTail(savedRoots), alCons(r, acc))
	}
}

// Assign 8-byte negative rbp save offsets for callee-saved roots in uncounted frames.
func xaBeX64MapSavedRegs(regs XaBeX64StrList, basePos int64, acc XaBeX64RegOffList) XaBeX64RegOffList {
	if (regs == nil) {
		return reverse(acc)
	} else {
		npos := alWrap((basePos + 8))
		return xaBeX64MapSavedRegs(alTail(regs), npos, alCons(alCons(alHead(regs), alWrap((0 - npos))), acc))
	}
}

// Count GPR versus FP/SIMD function parameters to detect SysV register overflow (>6 GPR or >8 XMM).
func xaBeX64CountParamsKinds(params any, gcnt int64, fcnt int64) XaBeX64I64Pair {
	if (params == nil) {
		return alCons(gcnt, fcnt)
	} else {
		pty := xaAirVParamType(alHead(params))
		rk := xaAirRaRepKind(xaAirRaNormRep(func() any { if (pty == nil) { return "val" }; return pty }()))
		if (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd"))) {
			return xaBeX64CountParamsKinds(alTail(params), gcnt, alWrap((fcnt + 1)))
		} else {
			return xaBeX64CountParamsKinds(alTail(params), alWrap((gcnt + 1)), fcnt)
		}
	}
}

// Count GPR versus FP/SIMD call arguments to detect extra-arg staging needs.
func xaBeX64CountArgsKinds(args any, gcnt int64, fcnt int64, valtbl any) XaBeX64I64Pair {
	if (args == nil) {
		return alCons(gcnt, fcnt)
	} else {
		oty := xaAirVOpType(alHead(args), valtbl)
		rk := xaAirRaRepKind(xaAirRaNormRep(func() any { if (oty == nil) { return "val" }; return oty }()))
		if (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd"))) {
			return xaBeX64CountArgsKinds(alTail(args), gcnt, alWrap((fcnt + 1)), valtbl)
		} else {
			return xaBeX64CountArgsKinds(alTail(args), alWrap((gcnt + 1)), fcnt, valtbl)
		}
	}
}

// Return true if a call's arguments exceed x86-64's 6 GPR or 8 XMM argument registers.
func xaBeX64ExtraArgsNeedP(args any, valtbl any) any {
	kc := xaBeX64CountArgsKinds(args, 0, 0, valtbl)
	return ((alHead(kc) > 6) || (alTail(kc) > 8))
}

// Check whether a resolved parallel-copy sequence touches frame-relative scratch slots.
func xaBeX64MovsNeedTmpP(movs any) any {
	if (movs == nil) {
		return nil
	} else if alTruthy(func() any {
		d := nth(1, alHead(movs))
		s := nth(2, alHead(movs))
		return ((pairp(d) &&
				(alEq(alHead(d), alSym("scratch-slot")) ||
					alEq(alHead(d), alSym("fp-tmp")) ||
					alEq(alHead(d), alSym("fp-tmp2")) ||
					alEq(alHead(d), alSym("simd-tmp")) ||
					alEq(alHead(d), alSym("simd-tmp2")) ||
					alEq(alHead(d), alSym("ymm-tmp")))) ||
			(pairp(s) &&
				(alEq(alHead(s), alSym("scratch-slot")) ||
					alEq(alHead(s), alSym("fp-tmp")) ||
					alEq(alHead(s), alSym("fp-tmp2")) ||
					alEq(alHead(s), alSym("simd-tmp")) ||
					alEq(alHead(s), alSym("simd-tmp2")) ||
					alEq(alHead(s), alSym("ymm-tmp")))))
	}()) {
		return true
	} else {
		return xaBeX64MovsNeedTmpP(alTail(movs))
	}
}

// Check whether any RA-generated parallel copy in the function requires frame scratch slots.
func xaBeX64ParcopiesNeedTmpP(pcs any) any {
	if (pcs == nil) {
		return nil
	} else if alTruthy(xaBeX64MovsNeedTmpP(nth(2, alHead(pcs)))) {
		return true
	} else {
		return xaBeX64ParcopiesNeedTmpP(alTail(pcs))
	}
}

// Scan all blocks to determine if any instruction or terminator can invoke a runtime/callee
// (disqualifying frameless leaf emission).
func xaBeX64FnHasAnyCallP(blks any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		ni := xaAirVNinsts(insts)
		term := xaAirBlkTerm(blk)
		tmOp := func() any { if (term == nil) { return "" }; return alStr(xaAirTermOp(term)) }()
		if (alTruthy(xaBeX64InstsHaveCallP(insts, 0, ni)) ||
			alEqual(tmOp, "tailcall.clo") ||
			alEqual(tmOp, "tailcall.rt") ||
			alEqual(tmOp, "h.catch-ret") ||
			(alEqual(tmOp, "trap") &&
				pairp(xaAirTermArgs(term)) &&
				alEqual(alStr(xaAirVOpArg1(alHead(xaAirTermArgs(term)))), "user"))) {
			return true
		} else {
			return xaBeX64FnHasAnyCallP(blks, alWrap((i + 1)), n)
		}
	}
}

// Check whether a block's instruction vector contains any call, allocation, WB, arena, catch, or memset op.
func xaBeX64InstsHaveCallP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		if (alEqual(op, "call") ||
			alEqual(op, "call.u") ||
			alEqual(op, "call.clo") ||
			alEqual(op, "call.rt") ||
			alEqual(op, "h.mv.call") ||
			alEqual(op, "l.alloc") ||
			alEqual(op, "l.alloc.fill") ||
			alEqual(op, "l.store.wb") ||
			alEqual(op, "h.arena.enter") ||
			alEqual(op, "h.arena.exit") ||
			alEqual(op, "h.catch.enter") ||
			alEqual(op, "l.memset") ||
			(alEqual(op, "h.clo.new") && (xaListLen(args) > 1))) {
			return true
		} else {
			return xaBeX64InstsHaveCallP(insts, alWrap((i + 1)), n)
		}
	}
}

// Compute how many GC-rooted staging qwords one instruction needs across a safepoint
// (closure/variadic argv, multi-value arena exit, closure env capture, or alloc.fill).
func xaBeX64InstStageNeed(ins any) any {
	op := alStr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	if (alEqual(op, "call.clo") || alEqual(op, "h.mv.call")) {
		return xaBeX64Max2(0, alWrap((xaListLen(args) - 1)))
	} else if alEqual(op, "call.rt") {
		rtName := xaAirVCalleeName(args)
		if (stringp(rtName) && alTruthy(xaBeX64RtVariadicP(rtName))) {
			return xaBeX64Max2(0, alWrap((xaListLen(args) - 1)))
		} else {
			return 0
		}
	} else if alEqual(op, "h.arena.exit") {
		if (xaListLen(dsts) > 1) {
			return xaListLen(args)
		} else {
			return 0
		}
	} else if (alEqual(op, "h.clo.new") && (xaListLen(args) > 1)) {
		return xaListLen(args)
	} else if alEqual(op, "l.alloc.fill") {
		return 1
	} else {
		return 0
	}
}

// Compute GC-rooted staging qwords required by tailcall.clo, variadic tailcall.rt, or user trap.
func xaBeX64TermStageNeed(term any) any {
	if (term == nil) {
		return 0
	} else {
		op := alStr(xaAirTermOp(term))
		args := xaAirTermArgs(term)
		if alEqual(op, "tailcall.clo") {
			return xaBeX64Max2(0, alWrap((xaListLen(args) - 1)))
		} else if alEqual(op, "tailcall.rt") {
			rtName := xaAirVCalleeName(args)
			if (stringp(rtName) && alTruthy(xaBeX64RtVariadicP(rtName))) {
				return xaBeX64Max2(0, alWrap((xaListLen(args) - 1)))
			} else {
				return 0
			}
		} else if alEqual(op, "trap") {
			if (pairp(args) && alEqual(alStr(xaAirVOpArg1(alHead(args))), "user")) {
				return xaBeX64Max2(0, alWrap((xaListLen(args) - 1)))
			} else {
				return 0
			}
		} else {
			return 0
		}
	}
}

// Compute the maximum staging slot requirement across a single block's instructions.
func xaBeX64BlkMaxStage(insts any, i any, n any, mx any) any {
	if (i >= n) {
		return mx
	} else {
		need := xaBeX64InstStageNeed(xaAirVInstAt(insts, i))
		return xaBeX64BlkMaxStage(insts, alWrap((i + 1)), n, xaBeX64Max2(mx, need))
	}
}

// Conservatively detect instructions whose lowering may spill a register to [rbp+tmp0..tmp3].
func xaBeX64InstMayUseTmpP(ins any) any {
	op := alStr(xaAirInstOp(ins))
	return (alEqual(op, "l.bswap") ||
		alEqual(op, "l.rotr32") ||
		alEqual(op, "l.cpu.has") ||
		alEqual(op, "l.fence") ||
		alEqual(op, "l.sys") ||
		alEqual(op, "l.xchg") ||
		alEqual(op, "l.xadd") ||
		alEqual(op, "l.cas") ||
		alEqual(op, "l.fma") ||
		alEqual(op, "l.fsqrt") ||
		alEqual(op, "l.fadd") ||
		alEqual(op, "l.fsub") ||
		alEqual(op, "l.fmul") ||
		alEqual(op, "l.fdiv") ||
		alEqual(op, "l.fcmp") ||
		alEqual(op, "l.cvt.i64.f64") ||
		alEqual(op, "l.cvt.f64.i64") ||
		alEqual(op, "l.cvt.f32.f64") ||
		alEqual(op, "l.cvt.f64.f32") ||
		alEqual(op, "l.add.ovf") ||
		alEqual(op, "l.sub.ovf") ||
		alEqual(op, "l.mul.ovf") ||
		alEqual(op, "l.add.c") ||
		alEqual(op, "l.sub.c") ||
		alEqual(op, "l.load") ||
		alEqual(op, "l.load.imm") ||
		alEqual(op, "l.load.vol") ||
		alEqual(op, "l.load.acq") ||
		alEqual(op, "l.load.sc") ||
		alEqual(op, "l.loadx") ||
		alEqual(op, "l.store") ||
		alEqual(op, "l.store.rel") ||
		alEqual(op, "l.store.sc") ||
		alEqual(op, "l.storex") ||
		alEqual(op, "l.tc.load") ||
		alEqual(op, "l.tc.store") ||
		alEqual(op, "v.load") ||
		alEqual(op, "v.store") ||
		alEqual(op, "v.add") ||
		alEqual(op, "v.mul") ||
		alEqual(op, "v.fma") ||
		alEqual(op, "v.cmpeq") ||
		alEqual(op, "v.movemask") ||
		alEqual(op, "v.broadcast") ||
		alEqual(op, "v.reduce") ||
		alEqual(op, "l.eq") ||
		alEqual(op, "l.ne") ||
		alEqual(op, "l.lt") ||
		alEqual(op, "l.le") ||
		alEqual(op, "l.gt") ||
		alEqual(op, "l.ge") ||
		alEqual(op, "l.ult") ||
		alEqual(op, "l.ule") ||
		alEqual(op, "l.ugt") ||
		alEqual(op, "l.uge"))
}

// Conservatively detect terminators (multi-arg tailcalls, jump-table switches, MV ret)
// that may require rbp-relative scratch slots.
func xaBeX64TermMayUseTmpP(tm any, valtbl any) any {
	if (tm == nil) {
		return nil
	} else {
		op := alStr(xaAirTermOp(tm))
		args := xaAirTermArgs(tm)
		return alOr(
			alAnd(
				(alEqual(op, "tailcall") || alEqual(op, "tailcall.u") || alEqual(op, "tailcall.rt")),
				func() any {
					return alAnd(
						pairp(args),
						func() any {
							return func() any {
								kc := xaBeX64CountArgsKinds(alTail(args), 0, 0, valtbl)
								return ((alHead(kc) > 6) || (alTail(kc) >= 2))
							}()
						},
					)
				},
			),
			func() any {
				return ((alEqual(op, "switch") &&
						pairp(args) &&
						((!(alEq(xaAirVOpTag(alHead(args)), alSym("var")))) ||
							(!(xaBeX64SwitchJtblInfo(args, valtbl) == nil)))) ||
					(alEqual(op, "ret") && (xaListLen(args) > 1)))
			},
		)
	}
}

// Check whether any instruction in a block may use frame scratch slots.
func xaBeX64BlkUsesTmpP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaBeX64InstMayUseTmpP(xaAirVInstAt(insts, i))) {
		return true
	} else {
		return xaBeX64BlkUsesTmpP(insts, alWrap((i + 1)), n)
	}
}

// Check whether any block or terminator in a function may require rbp-relative scratch slots.
func xaBeX64FnUsesTmpP(blks any, i any, n any, valtbl any) any {
	if (i >= n) {
		return nil
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		if (alTruthy(xaBeX64BlkUsesTmpP(insts, 0, xaAirVNinsts(insts))) ||
			alTruthy(xaBeX64TermMayUseTmpP(xaAirBlkTerm(blk), valtbl))) {
			return true
		} else {
			return xaBeX64FnUsesTmpP(blks, alWrap((i + 1)), n, valtbl)
		}
	}
}

// Compute the peak GC-rooted staging slot count across all blocks and terminators of a function.
func xaBeX64FnMaxStage(blks any, i any, n any, mx any) any {
	if (i >= n) {
		return mx
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		m1 := xaBeX64BlkMaxStage(insts, 0, xaAirVNinsts(insts), mx)
		m2 := xaBeX64TermStageNeed(xaAirBlkTerm(blk))
		return xaBeX64FnMaxStage(blks, alWrap((i + 1)), n, xaBeX64Max2(m1, m2))
	}
}

// Single-pass scan for (cons max-stage flags) over a block's instructions;
// flags bits: 1=has-call, 2=has-alloca, 4=has-fp-get, 8=has-switch.
func xaBeX64ScanBlkFrame(insts any, i any, n any, mx any, fl any) any {
	if (i >= n) {
		return alCons(mx, fl)
	} else {
		ins := xaAirVInstAt(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any {
			if stringp(op0) {
				return op0
			} else if symbolp(op0) {
				return symbolToString(op0)
			} else {
				return alStr(op0)
			}
		}()
		c0 := func() any { if (alLen(op) > 0) { return alAt(op, 0) }; return 0 }()
		if (c0 == 108) {
			c2 := func() any { if (alLen(op) > 2) { return alAt(op, 2) }; return 0 }()
			if (c2 == 97) {
				if alEqual(op, "l.alloc.fill") {
					return xaBeX64ScanBlkFrame(insts, alWrap((i + 1)), n, xaBeX64Max2(mx, 1), (fl | 1))
				} else if alEqual(op, "l.alloc") {
					return xaBeX64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, (fl | 1))
				} else if alEqual(op, "l.alloca") {
					return xaBeX64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, (fl | 2))
				} else {
					return xaBeX64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, fl)
				}
			} else if ((c2 == 115) && alEqual(op, "l.store.wb")) {
				return xaBeX64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, (fl | 1))
			} else if ((c2 == 109) && alEqual(op, "l.memset")) {
				return xaBeX64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, (fl | 1))
			} else if ((c2 == 102) && alEqual(op, "l.fp.get")) {
				return xaBeX64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, (fl | 4))
			} else {
				return xaBeX64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, fl)
			}
		} else if (c0 == 99) {
			need := func() any {
				if alEqual(op, "call.clo") {
					return xaBeX64Max2(0, alWrap((xaListLen(xaAirInstArgs(ins)) - 1)))
				} else if alEqual(op, "call.rt") {
					args := xaAirInstArgs(ins)
					rtName := xaAirVCalleeName(args)
					if (stringp(rtName) && alTruthy(xaBeX64RtVariadicP(rtName))) {
						return xaBeX64Max2(0, alWrap((xaListLen(args) - 1)))
					} else {
						return 0
					}
				} else {
					return 0
				}
			}()
			return xaBeX64ScanBlkFrame(insts, alWrap((i + 1)), n, xaBeX64Max2(mx, need), (fl | 1))
		} else if (c0 == 104) {
			if alEqual(op, "h.mv.call") {
				need := xaBeX64Max2(0, alWrap((xaListLen(xaAirInstArgs(ins)) - 1)))
				return xaBeX64ScanBlkFrame(insts, alWrap((i + 1)), n, xaBeX64Max2(mx, need), (fl | 1))
			} else if alEqual(op, "h.arena.exit") {
				need := func() any { if (xaListLen(xaAirInstDsts(ins)) > 1) { return xaListLen(xaAirInstArgs(ins)) }; return 0 }()
				return xaBeX64ScanBlkFrame(insts, alWrap((i + 1)), n, xaBeX64Max2(mx, need), (fl | 1))
			} else if alEqual(op, "h.clo.new") {
				na := xaListLen(xaAirInstArgs(ins))
				if (na > 1) {
					return xaBeX64ScanBlkFrame(insts, alWrap((i + 1)), n, xaBeX64Max2(mx, na), (fl | 1))
				} else {
					return xaBeX64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, fl)
				}
			} else if (alEqual(op, "h.arena.enter") || alEqual(op, "h.catch.enter")) {
				return xaBeX64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, (fl | 1))
			} else {
				return xaBeX64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, fl)
			}
		} else {
			return xaBeX64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, fl)
		}
	}
}

// Single-pass function scan returning (cons max-stage flags) with bits 1=call, 2=alloca, 4=fp.get, 8=switch.
func xaBeX64ScanFnFrame(blks any, i any, n any, mx any, fl any) any {
	if (i >= n) {
		return alCons(mx, fl)
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		r1 := xaBeX64ScanBlkFrame(insts, 0, xaAirVNinsts(insts), mx, fl)
		mx1 := alHead(r1)
		fl1 := alTail(r1)
		term := xaAirBlkTerm(blk)
		if (term == nil) {
			return xaBeX64ScanFnFrame(blks, alWrap((i + 1)), n, mx1, fl1)
		} else {
			tmOp0 := xaAirTermOp(term)
			tmOp := func() any {
				if stringp(tmOp0) {
					return tmOp0
				} else if symbolp(tmOp0) {
					return symbolToString(tmOp0)
				} else {
					return alStr(tmOp0)
				}
			}()
			c0 := func() any { if (alLen(tmOp) > 0) { return alAt(tmOp, 0) }; return 0 }()
			if (c0 == 116) {
				targs := xaAirTermArgs(term)
				tneed := xaBeX64TermStageNeed(term)
				thc := (alEqual(tmOp, "tailcall.clo") ||
					alEqual(tmOp, "tailcall.rt") ||
					(alEqual(tmOp, "trap") && pairp(targs) && alEqual(alStr(xaAirVOpArg1(alHead(targs))), "user")))
				tdtc := (alEqual(tmOp, "tailcall") || alEqual(tmOp, "tailcall.u"))
				fl2 := func() any { if alTruthy(thc) { return (fl1 | 1) }; return fl1 }()
				fl3 := func() any { if alTruthy(tdtc) { return (fl2 | 16) }; return fl2 }()
				return xaBeX64ScanFnFrame(blks, alWrap((i + 1)), n, xaBeX64Max2(mx1, tneed), fl3)
			} else if ((c0 == 115) && alEqual(tmOp, "switch")) {
				return xaBeX64ScanFnFrame(blks, alWrap((i + 1)), n, mx1, (fl1 | 8))
			} else if ((c0 == 104) && alEqual(tmOp, "h.catch-ret")) {
				return xaBeX64ScanFnFrame(blks, alWrap((i + 1)), n, mx1, (fl1 | 1))
			} else {
				return xaBeX64ScanFnFrame(blks, alWrap((i + 1)), n, mx1, fl1)
			}
		}
	}
}

// Pre-resolve every allocated vreg's concrete x86-64 operand into a single `vname -> xloc` map once per function.
func xaBeX64BuildXlocMap(vregs any, i any, n any, locMap any, rmap1 any, tmp0 any, tmp1 any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		vr := alVecRef(vregs, i)
		vid := xaAirRaVregId(vr)
		loc := alGet(locMap, vid)
		if (loc == nil) {
			return xaBeX64BuildXlocMap(vregs, alWrap((i + 1)), n, locMap, rmap1, tmp0, tmp1, acc)
		} else {
			vname := xaAirRaVregName(vr)
			xloc := func() any {
				if stringp(loc) {
					gid := xaBeX64GprId(loc)
					if (gid >= 0) {
						return alCons(alSym("gpr"), gid)
					} else {
						xid := xaBeX64XmmId(loc)
						if (xid >= 0) {
							return alCons(alSym("xmm"), xid)
						} else {
							return nil
						}
					}
				} else if pairp(loc) {
					tag := alHead(loc)
					if alEq(tag, alSym("gc-slot")) {
						return alCons(alSym("mem"), alWrap((-16 - alWrap((8 * nth(1, loc))))))
					} else if alEq(tag, alSym("raw-slot")) {
						off := alGet(rmap1, nth(1, loc))
						if (off == nil) {
							return nil
						} else {
							return alCons(func() any { if alEqual(xaAirRaVregRep(vr), "simd") { return alSym("mem-simd") }; return alSym("mem") }(), off)
						}
					} else if alEq(tag, alSym("simd-slot")) {
						off := alGet(rmap1, nth(1, loc))
						if (off == nil) {
							return nil
						} else {
							return alCons(alSym("mem-simd"), off)
						}
					} else if alEq(tag, alSym("scratch-slot")) {
						return alCons(alSym("mem"), tmp0)
					} else if alEq(tag, alSym("fp-tmp")) {
						return alCons(alSym("mem-16tmp"), tmp0)
					} else if alEq(tag, alSym("fp-tmp2")) {
						return alCons(alSym("mem-16tmp"), tmp1)
					} else if alEq(tag, alSym("simd-tmp")) {
						return alCons(alSym("mem-simd"), tmp0)
					} else if alEq(tag, alSym("simd-tmp2")) {
						return alCons(alSym("mem-simd"), tmp1)
					} else {
						return nil
					}
				} else {
					return nil
				}
			}()
			nacc := func() any { if (xloc == nil) { return acc }; return alPut(acc, vname, xloc) }()
			return xaBeX64BuildXlocMap(vregs, alWrap((i + 1)), n, locMap, rmap1, tmp0, tmp1, nacc)
		}
	}
}

// Compute the complete x86-64 stack frame layout (counted vs uncounted vs frameless,
// GC header/slots, 16B SIMD + 8B raw spill offsets, tmp0..tmp3, prof slot, and l.alloca area).
func xaBeX64BuildFrameOpts(airFn any, mfn any, raRes any, vrepM any, framelessMode any) any {
	blks := xaAirFnBlocks(airFn)
	nb := xaAirVNblks(blks)
	valtbl := xaAirFnValtbl(airFn)
	vregs := xaAirRaMfnVregs(mfn)
	nv := alLen(vregs)
	locMap := xaAirRaResLocMap(raRes)
	raCounted := xaAirRaResCountedP(raRes)
	raNgc := xaAirRaResNGcSlots(raRes)
	fscan := xaBeX64ScanFnFrame(blks, 0, nb, 0, 0)
	maxStage := alHead(fscan)
	fscanFl := alTail(fscan)
	hasCall := (!((fscanFl & 1) == 0))
	hasSimd := xaBeX64VregsHasSimdP(vregs, 0, nv)
	liveM := xaBeX64LiveVidsMap(xaAirRaIvinfoIvs(xaAirRaResIvinfo(raRes)), map[any]any{})
	pcTmp := xaBeX64ParcopiesNeedTmpP(xaAirRaResParcopies(raRes))
	savedRoots := xaBeX64ExtractRootRegs(xaAirRaResSavedRoots(raRes), nil)
	kRoots := xaListLen(savedRoots)
	effCounted := alOr(raCounted, func() any { return (maxStage > 0) })
	effNgcRa := func() any { if alTruthy(effCounted) { return func() any { if alTruthy(raCounted) { return raNgc }; return kRoots }() }; return 0 }()
	nTot := func() any { if alTruthy(effCounted) { return alWrap((effNgcRa + maxStage)) }; return 0 }()
	stageStart := effNgcRa
	rscan := xaBeX64ScanRawSlots(vregs, 0, nv, locMap, map[any]any{}, -1)
	simdM := alHead(rscan)
	maxRawIdx := xaBeX64PlanMaxRaw(xaAirRaResSavePlan(raRes), alTail(rscan))
	hasRaw := (maxRawIdx >= 0)
	profH := xaAirVGetAttr(xaAirFnAttrs(airFn), "prof-fid")
	profFid := func() any { if ((!(profH == nil)) && numberp(alTail(profH))) { return alTail(profH) }; return nil }()
	allocaScan := func() any { if ((fscanFl & 2) == 0) { return alCons(0, map[any]any{}) }; return xaAirRaScanAllocas(airFn) }()
	totalAllocaBytes := alHead(allocaScan)
	allocaOffsMap := alTail(allocaScan)
	hasAlloca := (totalAllocaBytes > 0)
	hasMvExtras := (xaListLen(xaAirFnRets(airFn)) > 4)
	canFramelessBase := ((!alTruthy(effCounted)) &&
		(!alTruthy(hasCall)) &&
		(savedRoots == nil) &&
		(!alTruthy(hasRaw)) &&
		(profFid == nil) &&
		(!alTruthy(hasAlloca)) &&
		(!alTruthy(hasMvExtras)))
	framelessP := func() any {
		if alEq(framelessMode, alSym("force-frame")) {
			return nil
		} else if alEq(framelessMode, alSym("try-frameless")) {
			return alAnd(canFramelessBase, func() any { return (!alTruthy(pcTmp)) })
		} else {
			return alAnd(
				canFramelessBase,
				func() any {
					return alAnd(
						(!alTruthy(pcTmp)),
						func() any {
							return alAnd(
								(!alTruthy(hasSimd)),
								func() any {
									return alAnd(
										func() any {
											pk := xaBeX64CountParamsKinds(xaAirFnParams(airFn), 0, 0)
											return ((alHead(pk) <= 6) && (alTail(pk) < 2))
										}(),
										func() any {
											return (!(alTruthy(xaBeX64FnUsesTmpP(blks, 0, nb, valtbl))))
										},
									)
								},
							)
						},
					)
				},
			)
		}
	}()
	rsplit := func() any { if alTruthy(hasRaw) { return xaBeX64SplitRawSlots(0, maxRawIdx, simdM, nil, nil) }; return alCons(nil, nil) }()
	s16 := alHead(rsplit)
	s8 := alTail(rsplit)
	n16 := xaListLen(s16)
	n8 := xaListLen(s8)
	topUsed := alWrap((8 * alWrap((1 + nTot))))
	savedRawRegs := func() any { if alTruthy(effCounted) { return nil }; return savedRoots }()
	nSavedRaw := xaListLen(savedRawRegs)
	posAfter16 := func() any {
		if (n16 > 0) {
			first16 := xaBeX64AlignUp(topUsed, 16)
			return alWrap((first16 + alWrap((16 * n16))))
		} else {
			return topUsed
		}
	}()
	rmap0 := func() any { if (n16 > 0) { return xaBeX64Map16bSlots(s16, xaBeX64AlignUp(topUsed, 16), map[any]any{}) }; return map[any]any{} }()
	savedRawOffs := xaBeX64MapSavedRegs(savedRawRegs, posAfter16, nil)
	posAfterSaved := alWrap((posAfter16 + alWrap((8 * nSavedRaw))))
	rmap1 := xaBeX64Map8bSlots(s8, posAfterSaved, rmap0)
	posAfter8 := alWrap((posAfterSaved + alWrap((8 * n8))))
	profOff := func() any { if (profFid == nil) { return 0 }; return alWrap((0 - alWrap((posAfter8 + 8)))) }()
	posAfterProf := func() any { if (profFid == nil) { return posAfter8 }; return alWrap((posAfter8 + 8)) }()
	tmpBase := xaBeX64AlignUp(posAfterProf, 16)
	tmp0Off := alWrap((0 - alWrap((tmpBase + 16))))
	tmp1Off := alWrap((0 - alWrap((tmpBase + 32))))
	tmp2Off := alWrap((0 - alWrap((tmpBase + 48))))
	tmp3Off := alWrap((0 - alWrap((tmpBase + 64))))
	allocaStartPos := xaBeX64AlignUp(alWrap((tmpBase + 64)), 16)
	allocaEndPos := xaBeX64AlignUp(alWrap((allocaStartPos + totalAllocaBytes)), 16)
	allocaBaseRbpOff := func() any { if alTruthy(hasAlloca) { return alWrap((0 - allocaEndPos)) }; return 0 }()
	totalBelow := func() any {
		if alTruthy(framelessP) {
			return 0
		} else if alTruthy(hasAlloca) {
			return allocaEndPos
		} else {
			return xaBeX64AlignUp(alWrap((tmpBase + 64)), 16)
		}
	}()
	rawSub := func() any { if alTruthy(framelessP) { return 0 }; return alWrap((totalBelow - topUsed)) }()
	xlocMap := xaBeX64BuildXlocMap(vregs, 0, nv, locMap, rmap1, tmp0Off, tmp1Off, map[any]any{})
	return []any{
		alSym("x64-frame"),
		effCounted,
		framelessP,
		effNgcRa,
		maxStage,
		nTot,
		stageStart,
		savedRoots,
		savedRawOffs,
		rmap1,
		tmp0Off,
		tmp1Off,
		tmp2Off,
		tmp3Off,
		rawSub,
		totalBelow,
		vrepM,
		hasSimd,
		liveM,
		profFid,
		profOff,
		allocaBaseRbpOff,
		allocaOffsMap,
		posAfterProf,
		topUsed,
		xlocMap,
		fscanFl,
	}
}

// Build the default x86-64 frame descriptor using conservative frameless eligibility.
func xaBeX64BuildFrame(airFn any, mfn any, raRes any, vrepM any) any {
	return xaBeX64BuildFrameOpts(airFn, mfn, raRes, vrepM, nil)
}

// Convert RA loc -> concrete x64 operand:
// (cons 'gpr id) | (cons 'xmm id) | (cons 'mem off) | (cons 'mem-simd off) | (cons 'mem-16tmp off)
func xaBeX64ResolveLocTyped(loc any, simdP any, fr any) any {
	if stringp(loc) {
		gid := xaBeX64GprId(loc)
		if (gid >= 0) {
			return alCons(alSym("gpr"), gid)
		} else {
			xid := xaBeX64XmmId(loc)
			if (xid >= 0) {
				return alCons(alSym("xmm"), xid)
			} else {
				yid := xaBeX64YmmId(loc)
				if (yid >= 0) {
					return alCons(alSym("ymm"), yid)
				} else {
					panic(alCat("Unknown x64 register: ", loc))
				}
			}
		}
	} else if pairp(loc) {
		tag := alHead(loc)
		if alEq(tag, alSym("gc-slot")) {
			return alCons(alSym("mem"), alWrap((-16 - alWrap((8 * nth(1, loc))))))
		} else if alEq(tag, alSym("raw-slot")) {
			off := alGet(xaBeX64FrRawMap(fr), nth(1, loc))
			if (off == nil) {
				panic(alCat("Missing raw-slot offset: ", alStr(nth(1, loc))))
			} else {
				return alCons(func() any { if alTruthy(simdP) { return alSym("mem-simd") }; return alSym("mem") }(), off)
			}
		} else if alEq(tag, alSym("simd-slot")) {
			off := alGet(xaBeX64FrRawMap(fr), nth(1, loc))
			if (off == nil) {
				panic(alCat("Missing simd-slot offset: ", alStr(nth(1, loc))))
			} else {
				return alCons(alSym("mem-simd"), off)
			}
		} else if alEq(tag, alSym("scratch-slot")) {
			return alCons(alSym("mem"), xaBeX64FrTmp0(fr))
		} else if alEq(tag, alSym("fp-tmp")) {
			return alCons(alSym("mem-16tmp"), xaBeX64FrTmp0(fr))
		} else if alEq(tag, alSym("fp-tmp2")) {
			return alCons(alSym("mem-16tmp"), xaBeX64FrTmp1(fr))
		} else if alEq(tag, alSym("simd-tmp")) {
			return alCons(alSym("mem-simd"), xaBeX64FrTmp0(fr))
		} else if alEq(tag, alSym("simd-tmp2")) {
			return alCons(alSym("mem-simd"), xaBeX64FrTmp1(fr))
		} else if alEq(tag, alSym("ymm-tmp")) {
			return alCons(alSym("mem-ymm"), xaBeX64FrTmp3(fr))
		} else {
			panic(alCat("Unsupported loc: ", formatSexp(loc)))
		}
	} else {
		panic(alCat("Invalid loc: ", formatSexp(loc)))
	}
}

// Resolve an RA location to a non-SIMD concrete x86-64 operand (gpr, xmm, or rbp-relative mem).
func xaBeX64ResolveLoc(loc any, fr any) any {
	return xaBeX64ResolveLocTyped(loc, nil, fr)
}

// Compute the rbp displacement for counted GC slot s: -16 - 8*s (below saved rbp and slot-count header).
func xaBeX64GcSlotOff(s any) any {
	return alWrap((-16 - alWrap((8 * s))))
}

// Compute the rbp displacement for reusable GC staging slot idx.
func xaBeX64StageSlotOff(fr any, idx any) any {
	return xaBeX64GcSlotOff(alWrap((xaBeX64FrStageStart(fr) + idx)))
}

// Return the lowest rbp displacement of a reversed-order staged argv array so [argv + 8*j] ascends.
func xaBeX64StageArgvOff(fr any, argc any) any {
	return xaBeX64GcSlotOff(alWrap((xaBeX64FrStageStart(fr) + alWrap((argc - 1)))))
}

// State threaded through codegen:
// (list acc cold-acc cmod)
// Prepend one x86-64 IR instruction onto the hot code accumulator in codegen state.
func xaBeX64Emit(ins any, st any) any {
	return alCons(alCons(ins, alHead(st)), alTail(st))
}

// Prepend one x86-64 IR instruction onto the out-of-line cold code accumulator.
func xaBeX64EmitCold(ins any, st any) any {
	return []any{nth(0, st), alCons(ins, nth(1, st)), nth(2, st)}
}

// Allocate a fresh local code label from the module state while preserving accumulators.
func xaBeX64NewLbl(pfx any, st any) any {
	lp := xaCmodLabel(pfx, nth(2, st))
	return alCons(alHead(lp), []any{nth(0, st), nth(1, st), alTail(lp)})
}

// Extract the hardware GPR id (0..15) from a resolved operand, or -1 if memory/XMM.
func xaBeX64OpGprId(xloc any) any {
	if (pairp(xloc) && alEq(alHead(xloc), alSym("gpr"))) {
		return alTail(xloc)
	} else {
		return -1
	}
}

// Extract the hardware XMM id (0..15) from a resolved operand, or -1 if memory/GPR.
func xaBeX64OpXmmId(xloc any) any {
	if (pairp(xloc) && alEq(alHead(xloc), alSym("xmm"))) {
		return alTail(xloc)
	} else {
		return -1
	}
}

// Return the first candidate register id not present in the forbidden set.
func xaBeX64PickTempLoop(cands XaBeX64I64List, forbid XaBeX64I64List) int64 {
	if (cands == nil) {
		return 0
	} else if alTruthy(xaBeX64InListP(alHead(cands), forbid)) {
		return xaBeX64PickTempLoop(alTail(cands), forbid)
	} else {
		return alHead(cands)
	}
}

// Pick a temporary GPR outside the forbidden list (preferring caller-saved regs) for save/restore use.
func xaBeX64PickGprTemp(forbid XaBeX64I64List) int64 {
	return xaBeX64PickTempLoop([]any{0, 1, 2, 6, 7, 8, 9, 10}, forbid)
}

// Pick a temporary XMM register outside the forbidden list (preferring xmm15/xmm14 first).
func xaBeX64PickXmmTemp(forbid XaBeX64I64List) int64 {
	return xaBeX64PickTempLoop([]any{15, 14, 0, 1, 2, 3}, forbid)
}

// Emit a move loading a resolved GPR, any rbp-relative slot (8 bytes), or XMM operand into a target GPR; a dead
// (nil) location is a no-op and any other location fails closed.
func xaBeX64LoadGpr(xloc any, reg any, st any) any {
	tag := func() any { if pairp(xloc) { return alHead(xloc) }; return nil }()
	val := func() any { if pairp(xloc) { return alTail(xloc) }; return nil }()
	if alEq(tag, alSym("gpr")) {
		if (val == reg) {
			return st
		} else {
			return xaBeX64Emit([]any{1, reg, val}, st)
		}
	} else if (alEq(tag, alSym("mem")) ||
		alEq(tag, alSym("mem-simd")) ||
		alEq(tag, alSym("mem-16tmp")) ||
		alEq(tag, alSym("mem-ymm"))) {
		return xaBeX64Emit([]any{2, reg, 5, val}, st)
	} else if alEq(tag, alSym("xmm")) {
		return xaBeX64Emit([]any{80, reg, val}, st)
	} else if (tag == nil) {
		return st
	} else {
		panic(alCat("x64: GPR load from unsupported location ", formatSexp(xloc)))
	}
}

// Emit a move storing a GPR value into a resolved GPR, any rbp-relative slot (8 bytes), or XMM operand; a dead
// (nil) location is a no-op and any other location fails closed.
func xaBeX64StoreGpr(xloc any, reg any, st any) any {
	tag := func() any { if pairp(xloc) { return alHead(xloc) }; return nil }()
	val := func() any { if pairp(xloc) { return alTail(xloc) }; return nil }()
	if alEq(tag, alSym("gpr")) {
		if (val == reg) {
			return st
		} else {
			return xaBeX64Emit([]any{1, val, reg}, st)
		}
	} else if (alEq(tag, alSym("mem")) ||
		alEq(tag, alSym("mem-simd")) ||
		alEq(tag, alSym("mem-16tmp")) ||
		alEq(tag, alSym("mem-ymm"))) {
		return xaBeX64Emit([]any{3, 5, val, reg}, st)
	} else if alEq(tag, alSym("xmm")) {
		return xaBeX64Emit([]any{79, val, reg}, st)
	} else if (tag == nil) {
		return st
	} else {
		panic(alCat("x64: GPR store to unsupported location ", formatSexp(xloc)))
	}
}

// Load a resolved operand into an XMM register, preserving full 128-bit lanes via tmp3
// when the function uses SIMD (since movsd only copies the low 64 bits).
func xaBeX64LoadXmm(xloc any, xreg any, fr any, st any) any {
	tag := alHead(xloc)
	val := alTail(xloc)
	if alEq(tag, alSym("xmm")) {
		if (val == xreg) {
			return st
		} else if alTruthy(xaBeX64FrHasSimd(fr)) {
			tmp3 := xaBeX64FrTmp3(fr)
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{98, 5, tmp3, val}, __th_1)
			return xaBeX64Emit([]any{97, xreg, 5, tmp3}, __th_2)
		} else {
			return xaBeX64Emit([]any{94, xreg, val}, st)
		}
	} else if alEq(tag, alSym("mem")) {
		return xaBeX64Emit([]any{95, xreg, 5, val}, st)
	} else if (alEq(tag, alSym("mem-simd")) || alEq(tag, alSym("mem-16tmp"))) {
		return xaBeX64Emit([]any{97, xreg, 5, val}, st)
	} else if alEq(tag, alSym("gpr")) {
		return xaBeX64Emit([]any{79, xreg, val}, st)
	} else if (alEq(tag, alSym("ymm")) || alEq(tag, alSym("mem-ymm"))) {
		panic(alCat("x64 SIMD: 128-bit load from a 256-bit location ", formatSexp(xloc)))
	} else {
		return st
	}
}

// Construct a width-appropriate XMM save instruction (movups if SIMD is active, else movsd).
func xaBeX64XmmSaveIns(fr any, base any, disp any, xreg any) any {
	return []any{
		func() any { if alTruthy(xaBeX64FrHasSimd(fr)) { return 98 }; return 96 }(),
		base,
		disp,
		xreg,
	}
}

// Construct a width-appropriate XMM restore instruction (movups if SIMD is active, else movsd).
func xaBeX64XmmRestIns(fr any, xreg any, base any, disp any) any {
	return []any{
		func() any { if alTruthy(xaBeX64FrHasSimd(fr)) { return 97 }; return 95 }(),
		xreg,
		base,
		disp,
	}
}

// Store an XMM register into a resolved destination, preserving 128-bit SIMD lanes when active.
func xaBeX64StoreXmm(xloc any, xreg any, fr any, st any) any {
	tag := alHead(xloc)
	val := alTail(xloc)
	if alEq(tag, alSym("xmm")) {
		if (val == xreg) {
			return st
		} else if alTruthy(xaBeX64FrHasSimd(fr)) {
			tmp3 := xaBeX64FrTmp3(fr)
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{98, 5, tmp3, xreg}, __th_1)
			return xaBeX64Emit([]any{97, val, 5, tmp3}, __th_2)
		} else {
			return xaBeX64Emit([]any{94, val, xreg}, st)
		}
	} else if alEq(tag, alSym("mem")) {
		return xaBeX64Emit([]any{96, 5, val, xreg}, st)
	} else if (alEq(tag, alSym("mem-simd")) || alEq(tag, alSym("mem-16tmp"))) {
		return xaBeX64Emit([]any{98, 5, val, xreg}, st)
	} else if alEq(tag, alSym("gpr")) {
		return xaBeX64Emit([]any{80, val, xreg}, st)
	} else if (alEq(tag, alSym("ymm")) || alEq(tag, alSym("mem-ymm"))) {
		panic(alCat("x64 SIMD: 128-bit store to a 256-bit location ", formatSexp(xloc)))
	} else {
		return st
	}
}

// Narrow a widened 256-bit location to its 128-bit view: `ymm` -> `xmm` register, `mem-ymm` temp -> `mem-simd`.
func xaBeX64NarrowXloc(xloc any) any {
	if alEq(alHead(xloc), alSym("ymm")) {
		return alCons(alSym("xmm"), alTail(xloc))
	} else if alEq(alHead(xloc), alSym("mem-ymm")) {
		return alCons(alSym("mem-simd"), alTail(xloc))
	} else {
		return xloc
	}
}

// Emit a move between any two resolved x86-64 locations, routing mem-to-mem copies through
// unallocated scratch r11 (two 8-byte moves for 16-byte SIMD slots). 256-bit `ymm` registers move to each other
// (`vmovapd`) and to the 32-byte `mem-ymm` cycle temp (`vmovupd`); any other `ymm`/`mem-ymm` move is narrowed.
func xaBeX64MovXloc(dstXloc any, srcXloc any, fr any, st any) any {
	if alEqual(dstXloc, srcXloc) {
		return st
	} else {
		dt := alHead(dstXloc)
		dv := alTail(dstXloc)
		sT := alHead(srcXloc)
		sv := alTail(srcXloc)
		if (alEq(dt, alSym("ymm")) ||
			alEq(sT, alSym("ymm")) ||
			alEq(dt, alSym("mem-ymm")) ||
			alEq(sT, alSym("mem-ymm"))) {
			if (alEq(dt, alSym("ymm")) && alEq(sT, alSym("ymm"))) {
				return xaBeX64Emit([]any{164, dv, sv}, st)
			} else if (alEq(dt, alSym("ymm")) && alEq(sT, alSym("mem-ymm"))) {
				return xaBeX64Emit([]any{106, dv, 5, sv}, st)
			} else if (alEq(dt, alSym("mem-ymm")) && alEq(sT, alSym("ymm"))) {
				return xaBeX64Emit([]any{107, 5, dv, sv}, st)
			} else if (alEq(dt, alSym("mem-ymm")) && alEq(sT, alSym("mem-ymm"))) {
				panic("x64 SIMD: 256-bit cycle temp copied onto itself")
			} else {
				return xaBeX64MovXloc(xaBeX64NarrowXloc(dstXloc), xaBeX64NarrowXloc(srcXloc), fr, st)
			}
		} else if alEq(dt, alSym("gpr")) {
			return xaBeX64LoadGpr(srcXloc, dv, st)
		} else if alEq(sT, alSym("gpr")) {
			return xaBeX64StoreGpr(dstXloc, sv, st)
		} else if alEq(dt, alSym("xmm")) {
			return xaBeX64LoadXmm(srcXloc, dv, fr, st)
		} else if alEq(sT, alSym("xmm")) {
			return xaBeX64StoreXmm(dstXloc, sv, fr, st)
		} else if ((alEq(dt, alSym("mem-simd")) || alEq(dt, alSym("mem-16tmp"))) &&
			(alEq(sT, alSym("mem-simd")) || alEq(sT, alSym("mem-16tmp")))) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{2, 11, 5, sv}, __th_1)
			__th_3 := xaBeX64Emit([]any{3, 5, dv, 11}, __th_2)
			__th_4 := xaBeX64Emit([]any{2, 11, 5, alWrap((sv + 8))}, __th_3)
			return xaBeX64Emit([]any{3, 5, alWrap((dv + 8)), 11}, __th_4)
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{2, 11, 5, sv}, __th_1)
			return xaBeX64Emit([]any{3, 5, dv, 11}, __th_2)
		}
	}
}

// Lower a cycle-free sequence of RA parallel-copy moves into concrete x86-64 instructions.
func xaBeX64EmitParcopyMovs(movs any, fr any, st any) any {
	if (movs == nil) {
		return st
	} else {
		m := alHead(movs)
		dloc := xaBeX64ResolveLoc(nth(1, m), fr)
		sloc := xaBeX64ResolveLoc(nth(2, m), fr)
		return xaBeX64EmitParcopyMovs(alTail(movs), fr, xaBeX64MovXloc(dloc, sloc, fr, st))
	}
}

// Allocate a parallel-safe, unique static data label prefixed with the module's object prefix.
func xaBeX64NewDataLbl(pfx any, st any) any {
	lp := xaCmodNextId(nth(2, st))
	cm1 := alTail(lp)
	return alCons(xaObjSym(pfx, alHead(lp), cm1), []any{nth(0, st), nth(1, st), cm1})
}

// Emit an 8B-aligned immutable static f64 heap box (header 4312 + raw bits) in .data
// and load its tag-5 pointer into reg.
func xaBeX64EmitStaticF64Box(bits any, reg any, st any) any {
	lp := xaBeX64NewDataLbl("xbx_df64_", st)
	lbl := alHead(lp)
	st1 := alTail(lp)
	__th_1 := func() any {
		__th_1 := nth(2, st1)
		__th_2 := xaCmodEmitData([]any{50}, __th_1)
		__th_3 := xaCmodEmitData([]any{0, lbl}, __th_2)
		__th_4 := xaCmodEmitData([]any{46, 4312}, __th_3)
		return xaCmodEmitData([]any{46, bits}, __th_4)
	}()
	__th_2 := []any{nth(0, st1), nth(1, st1), __th_1}
	__th_3 := xaBeX64Emit([]any{15, reg, lbl}, __th_2)
	return xaBeX64Emit([]any{11, reg, 5}, __th_3)
}

// Append a raw string .data record: 8-aligned label, the bytes, then 1..8 NULs so it stays NUL-terminated AND ends
// 8-aligned. Records after it assume an aligned start (a static closure at an odd address tags as 5, "Not callable").
func xaBeX64EmitRawStrData(lbl any, payload any, cm any) any {
	n := alLen(payload)
	__th_1 := cm
	__th_2 := xaCmodEmitData([]any{50}, __th_1)
	__th_3 := xaCmodEmitData([]any{0, lbl}, __th_2)
	__th_4 := xaCmodEmitData([]any{48, payload}, __th_3)
	return xaCmodEmitData([]any{49, alWrap((xaBeX64AlignUp(alWrap((n + 1)), 8) - n))}, __th_4)
}

// Self-test helper: a (data "rs" "raw" s) operand of every length n..0, materialized by xa-be-x64-load-const-reg and laid
// out from an odd offset, must get an 8-aligned label and >= 1 NUL, and end 8-aligned.
func xaBeX64RawStrAlignOkP(n any) any {
	if (n < 0) {
		return true
	} else {
		dm := alPut(map[any]any{}, "rs", []any{"raw", alSub("0123456789abcdefghijklmnopqrstuvwxyz", 0, n)})
		st := xaBeX64LoadConstReg([]any{alSym("imm-data"), "rs"}, 0, nil, dm, []any{nil, nil, xaCmodNew()})
		items := reverse(xaCmodXcmdata(nth(2, st)))
		p1 := xaPass1Loop(items, 3, 0, nil)
		li := nth(1, items)
		if ((alHead(li) == 0) &&
			(xaLookupLabel(nth(1, li), alTail(p1)) == 8) &&
			(alHead(p1) == alWrap((8 + xaBeX64AlignUp(alWrap((n + 1)), 8))))) {
			return xaBeX64RawStrAlignOkP(alWrap((n - 1)))
		} else {
			return nil
		}
	}
}

// Self-test helper: an xa-rt-data-bclo static closure record laid out from an odd offset must self-align to 8 (its
// tagged value is address + 4) and span exactly 40 bytes.
func xaBeX64BcloAlignOkP() any {
	p1 := xaPass1Loop(reverse(xaRtDataBclo("c", "f", 1, nil)), 3, 0, nil)
	return ((xaLookupLabel("c", alTail(p1)) == 8) && (alHead(p1) == 48))
}

// Pack a list of byte values little-endian into 64-bit data words in the module data section.
func xaBeX64EmitByteListData(xs any, cm any) any {
	if (xs == nil) {
		return cm
	} else {
		b0 := (alHead(xs) & 255)
		r1 := alTail(xs)
		b1 := func() any { if pairp(r1) { return (alHead(r1) & 255) }; return 0 }()
		r2 := func() any { if pairp(r1) { return alTail(r1) }; return nil }()
		b2 := func() any { if pairp(r2) { return (alHead(r2) & 255) }; return 0 }()
		r3 := func() any { if pairp(r2) { return alTail(r2) }; return nil }()
		b3 := func() any { if pairp(r3) { return (alHead(r3) & 255) }; return 0 }()
		r4 := func() any { if pairp(r3) { return alTail(r3) }; return nil }()
		b4 := func() any { if pairp(r4) { return (alHead(r4) & 255) }; return 0 }()
		r5 := func() any { if pairp(r4) { return alTail(r4) }; return nil }()
		b5 := func() any { if pairp(r5) { return (alHead(r5) & 255) }; return 0 }()
		r6 := func() any { if pairp(r5) { return alTail(r5) }; return nil }()
		b6 := func() any { if pairp(r6) { return (alHead(r6) & 255) }; return 0 }()
		r7 := func() any { if pairp(r6) { return alTail(r6) }; return nil }()
		b7 := func() any { if pairp(r7) { return (alHead(r7) & 255) }; return 0 }()
		rest := func() any { if pairp(r7) { return alTail(r7) }; return nil }()
		lo32 := (b0 + ((b1 * 256) + ((b2 * 65536) + (b3 * 16777216))))
		hi32 := (b4 + ((b5 * 256) + ((b6 * 65536) + (b7 * 16777216))))
		qw := xaBeX64U64ToI64((lo32 + (hi32 * 4294967296)))
		return xaBeX64EmitByteListData(rest, xaCmodEmitData([]any{46, qw}, cm))
	}
}

// Emit a sequence of 64-bit integer words into the module data section.
func xaBeX64EmitI64ListData(xs any, cm any) any {
	if (xs == nil) {
		return cm
	} else {
		return xaBeX64EmitI64ListData(alTail(xs), xaCmodEmitData([]any{46, alHead(xs)}, cm))
	}
}

// Pack pairs of 32-bit integers little-endian into 64-bit words in the module data section.
func xaBeX64EmitI32ListData(xs any, cm any) any {
	if (xs == nil) {
		return cm
	} else {
		w0 := alMod((alHead(xs) + 4294967296), 4294967296)
		w1 := func() any { if pairp(alTail(xs)) { return alMod((alHead(alTail(xs)) + 4294967296), 4294967296) }; return 0 }()
		rest := func() any { if pairp(alTail(xs)) { return alTail(alTail(xs)) }; return nil }()
		qw := xaBeX64U64ToI64((w0 + (w1 * 4294967296)))
		return xaBeX64EmitI32ListData(rest, xaCmodEmitData([]any{46, qw}, cm))
	}
}

// Tail-recursively convert a vector slice to a list.
func xaBeX64VecToListLoop[A any](v []A, i int64, n int64, acc []A) []A {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaBeX64VecToListLoop(v, alWrap((i + 1)), n, alCons(alVecRef(v, i), acc))
	}
}

// Normalize a compile-time vector or list datum into a plain list for static data emission.
func xaBeX64VecToList(v any) any {
	if vecp(v) {
		return xaBeX64VecToListLoop(v, 0, alLen(v), nil)
	} else {
		return v
	}
}

// Load constant operand into GPR `reg`, updating `cmod` in `st`
func xaBeX64LoadConstReg(op any, reg any, boxIntP any, dataMap any, st any) any {
	tag := xaAirVOpTag(op)
	a1 := xaAirVOpArg1(op)
	if alEq(tag, alSym("imm-nil")) {
		return xaBeX64Emit([]any{4, reg, 7}, st)
	} else if alEq(tag, alSym("imm-t")) {
		return xaBeX64Emit([]any{16, reg, "rt_val_t"}, st)
	} else if alEq(tag, alSym("imm-i")) {
		if alTruthy(boxIntP) {
			if alTruthy(xaBeX64FixnumFits(a1)) {
				return xaBeX64Emit([]any{4, reg, (a1 * 8)}, st)
			} else {
				pair := xaCmodInternBig(numberToString(a1), nth(2, st))
				lbl := xaObjSym("xbig_", alHead(pair), alTail(pair))
				st1 := []any{nth(0, st), nth(1, st), alTail(pair)}
				return xaBeX64Emit([]any{16, reg, lbl}, st1)
			}
		} else {
			return xaBeX64Emit([]any{4, reg, a1}, st)
		}
	} else if alEq(tag, alSym("imm-sym")) {
		low := stringDowncase(a1)
		if alEqual(low, "t") {
			return xaBeX64Emit([]any{16, reg, "rt_val_t"}, st)
		} else {
			pair := xaCmodInternSym(low, nth(2, st))
			lbl := xaObjSym("xsym_", alHead(pair), alTail(pair))
			st1 := []any{nth(0, st), nth(1, st), alTail(pair)}
			return xaBeX64Emit([]any{16, reg, lbl}, st1)
		}
	} else if alEq(tag, alSym("imm-str")) {
		if (alLen(a1) == 0) {
			return xaBeX64Emit([]any{16, reg, "rt_val_empty_str"}, st)
		} else {
			pair := xaCmodInternStr(a1, nth(2, st))
			lbl := xaObjSym("xstr_", alHead(pair), alTail(pair))
			st1 := []any{nth(0, st), nth(1, st), alTail(pair)}
			__th_1 := st1
			__th_2 := xaBeX64Emit([]any{15, reg, lbl}, __th_1)
			return xaBeX64Emit([]any{11, reg, 2}, __th_2)
		}
	} else if alEq(tag, alSym("imm-f")) {
		spbits := xaBeX64FloatSpecialBits(a1)
		if (!(spbits == nil)) {
			if alTruthy(boxIntP) {
				return xaBeX64EmitStaticF64Box(spbits, reg, st)
			} else {
				return xaBeX64Emit([]any{4, reg, spbits}, st)
			}
		} else if alTruthy(xaAirHexImmP(a1)) {
			hbits := xaBeX64ParseHexI64(a1)
			if alTruthy(boxIntP) {
				return xaBeX64EmitStaticF64Box(hbits, reg, st)
			} else {
				return xaBeX64Emit([]any{4, reg, hbits}, st)
			}
		} else {
			fv := f64(a1)
			pair := xaCmodAddQuote(fv, nth(2, st))
			lbl := xaObjSym("xq_", alHead(pair), alTail(pair))
			st1 := []any{nth(0, st), nth(1, st), alTail(pair)}
			if alTruthy(boxIntP) {
				return xaBeX64Emit([]any{16, reg, lbl}, st1)
			} else {
				__th_1 := st1
				__th_2 := xaBeX64Emit([]any{16, reg, lbl}, __th_1)
				return xaBeX64Emit([]any{2, reg, reg, 3}, __th_2)
			}
		}
	} else if alEq(tag, alSym("imm-data")) {
		entry := func() any { if (dataMap == nil) { return nil }; return alGet(dataMap, a1) }()
		if (entry == nil) {
			return xaBeX64Emit([]any{4, reg, 7}, st)
		} else {
			kind := nth(0, entry)
			payload := nth(1, entry)
			if alEqual(kind, "string") {
				return xaBeX64LoadConstReg([]any{alSym("imm-str"), payload}, reg, boxIntP, dataMap, st)
			} else if alEqual(kind, "bytes") {
				if stringp(payload) {
					return xaBeX64LoadConstReg([]any{alSym("imm-str"), payload}, reg, boxIntP, dataMap, st)
				} else {
					lp := xaBeX64NewDataLbl("xbx_db_", st)
					lbl := alHead(lp)
					st1 := alTail(lp)
					bs := xaBeX64VecToList(payload)
					n := xaListLen(bs)
					aligned := xaBeX64AlignUp((17 + n), 8)
					hdr := (16 + (aligned * 256))
					cm0 := func() any {
						__th_1 := nth(2, st1)
						__th_2 := xaCmodEmitData([]any{50}, __th_1)
						__th_3 := xaCmodEmitData([]any{0, lbl}, __th_2)
						__th_4 := xaCmodEmitData([]any{46, hdr}, __th_3)
						__th_5 := xaCmodEmitData([]any{46, n}, __th_4)
						return xaBeX64EmitByteListData(bs, __th_5)
					}()
					cm1 := func() any { if (alMod(n, 8) == 0) { return xaCmodEmitData([]any{46, 0}, cm0) }; return cm0 }()
					__th_1 := []any{nth(0, st1), nth(1, st1), cm1}
					__th_2 := xaBeX64Emit([]any{15, reg, lbl}, __th_1)
					return xaBeX64Emit([]any{11, reg, 2}, __th_2)
				}
			} else if alEqual(kind, "raw") {
				if numberp(payload) {
					return xaBeX64Emit([]any{4, reg, payload}, st)
				} else if stringp(payload) {
					lp := xaBeX64NewDataLbl("xbx_dr_", st)
					lbl := alHead(lp)
					st1 := alTail(lp)
					cm1 := xaBeX64EmitRawStrData(lbl, payload, nth(2, st1))
					return xaBeX64Emit([]any{15, reg, lbl}, []any{nth(0, st1), nth(1, st1), cm1})
				} else if (pairp(payload) || vecp(payload)) {
					lp := xaBeX64NewDataLbl("xbx_dr_", st)
					lbl := alHead(lp)
					st1 := alTail(lp)
					bs := xaBeX64VecToList(payload)
					cm1 := xaBeX64EmitByteListData(
						bs,
						xaCmodEmitData([]any{0, lbl}, xaCmodEmitData([]any{50}, nth(2, st1))),
					)
					return xaBeX64Emit([]any{15, reg, lbl}, []any{nth(0, st1), nth(1, st1), cm1})
				} else {
					return xaBeX64Emit([]any{4, reg, 0}, st)
				}
			} else if alEqual(kind, "symbol") {
				return xaBeX64LoadConstReg([]any{alSym("imm-sym"), alStr(payload)}, reg, boxIntP, dataMap, st)
			} else if alEqual(kind, "bigint") {
				dec := func() any { if stringp(payload) { return payload }; return numberToString(payload) }()
				pair := xaCmodInternBig(dec, nth(2, st))
				lbl := xaObjSym("xbig_", alHead(pair), alTail(pair))
				st1 := []any{nth(0, st), nth(1, st), alTail(pair)}
				return xaBeX64Emit([]any{16, reg, lbl}, st1)
			} else if alEqual(kind, "f64") {
				s := func() any { if f64p(payload) { return f64ToStr(payload) }; return alStr(payload) }()
				return xaBeX64LoadConstReg([]any{alSym("imm-f"), s}, reg, boxIntP, dataMap, st)
			} else if (alEqual(kind, "u8-vec") || alEqual(kind, "i32-vec") || alEqual(kind, "i64-vec")) {
				lp := xaBeX64NewDataLbl("xbx_dtv_", st)
				lbl := alHead(lp)
				st1 := alTail(lp)
				xs := func() any { if (payload == nil) { return nil }; return xaBeX64VecToList(payload) }()
				n := xaListLen(xs)
				knum := func() any {
					if alEqual(kind, "u8-vec") {
						return 248
					} else if alEqual(kind, "i32-vec") {
						return 184
					} else {
						return 136
					}
				}()
				eb := func() any {
					if alEqual(kind, "u8-vec") {
						return 1
					} else if alEqual(kind, "i32-vec") {
						return 4
					} else {
						return 8
					}
				}()
				aligned := xaBeX64AlignUp((16 + (n * eb)), 8)
				hdr := (knum + (aligned * 256))
				cm1 := func() any {
					__th_1 := nth(2, st1)
					__th_2 := xaCmodEmitData([]any{50}, __th_1)
					__th_3 := xaCmodEmitData([]any{0, lbl}, __th_2)
					__th_4 := xaCmodEmitData([]any{46, hdr}, __th_3)
					return xaCmodEmitData([]any{46, n}, __th_4)
				}()
				__th_1 := func() any {
					if alEqual(kind, "u8-vec") {
						return xaBeX64EmitByteListData(xs, cm1)
					} else if alEqual(kind, "i32-vec") {
						return xaBeX64EmitI32ListData(xs, cm1)
					} else {
						return xaBeX64EmitI64ListData(xs, cm1)
					}
				}()
				__th_2 := []any{nth(0, st1), nth(1, st1), __th_1}
				__th_3 := xaBeX64Emit([]any{15, reg, lbl}, __th_2)
				return xaBeX64Emit([]any{11, reg, 5}, __th_3)
			} else if (alEqual(kind, "pair") || alEqual(kind, "vec") || alEqual(kind, "map")) {
				qv := xaBeX64NormQval(payload)
				pair := xaCmodAddQuote(qv, nth(2, st))
				lbl := xaObjSym("xq_", alHead(pair), alTail(pair))
				st1 := []any{nth(0, st), nth(1, st), alTail(pair)}
				return xaBeX64Emit([]any{16, reg, lbl}, st1)
			} else {
				return xaBeX64Emit([]any{4, reg, 7}, st)
			}
		}
	} else {
		return xaBeX64Emit([]any{4, reg, 7}, st)
	}
}

// Look up an AIR vreg's pre-resolved concrete x86-64 operand in O(1), falling back to exact error diagnostics on miss.
func xaBeX64VregLoc(vname any, locMap any, vmap any, fr any) any {
	xloc := alGet(alAt(fr, 25), vname)
	if (!(xloc == nil)) {
		return xloc
	} else {
		vid := alGet(vmap, vname)
		if (vid == nil) {
			panic(alCat("Unknown AIR vreg: ", vname))
		} else {
			loc := alGet(locMap, vid)
			if (loc == nil) {
				panic(alCat("Unallocated AIR vreg: ", vname))
			} else if stringp(loc) {
				gid := xaBeX64GprId(loc)
				if (gid >= 0) {
					return alCons(alSym("gpr"), gid)
				} else {
					xid := xaBeX64XmmId(loc)
					if (xid >= 0) {
						return alCons(alSym("xmm"), xid)
					} else {
						panic(alCat("Unknown x64 register: ", loc))
					}
				}
			} else {
				rep := alGet(xaBeX64FrVrepM(fr), vid)
				simdP := ((!(rep == nil)) && alEqual(rep, "simd"))
				return xaBeX64ResolveLocTyped(loc, simdP, fr)
			}
		}
	}
}

// Load either a vreg or a constant AIR operand into a target GPR.
func xaBeX64LoadOpGpr(op any, reg any, locMap any, vmap any, fr any, boxIntP any, dataMap any, st any) any {
	if alEq(xaAirVOpTag(op), alSym("var")) {
		return xaBeX64LoadGpr(xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr), reg, st)
	} else {
		return xaBeX64LoadConstReg(op, reg, boxIntP, dataMap, st)
	}
}

// Load a vreg or constant AIR operand into an XMM register (routing immediates via r11 + movq).
func xaBeX64LoadOpXmm(op any, xreg any, locMap any, vmap any, fr any, dataMap any, st any) any {
	tag := xaAirVOpTag(op)
	if alEq(tag, alSym("var")) {
		return xaBeX64LoadXmm(xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr), xreg, fr, st)
	} else {
		__th_1 := st
		__th_2 := xaBeX64LoadConstReg(op, 11, nil, dataMap, __th_1)
		return xaBeX64Emit([]any{79, xreg, 11}, __th_2)
	}
}

// Extract a sign-extended imm32 value for direct mov qword [mem], imm32 stores, or nil if unencodable.
func xaBeX64ConstI32IfOk(op any, boxIntP any, dataMap any) any {
	tag := xaAirVOpTag(op)
	a1 := xaAirVOpArg1(op)
	if alEq(tag, alSym("imm-nil")) {
		return 7
	} else if alEq(tag, alSym("imm-i")) {
		if alTruthy(boxIntP) {
			if alTruthy(xaBeX64FixnumFits(a1)) {
				v := (a1 * 8)
				if alTruthy(xaBeX64I32Fits(v)) {
					return v
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else if alTruthy(xaBeX64I32Fits(a1)) {
			return a1
		} else {
			return nil
		}
	} else if alEq(tag, alSym("imm-data")) {
		entry := func() any { if (dataMap == nil) { return nil }; return alGet(dataMap, a1) }()
		if ((!(entry == nil)) &&
			alEqual(nth(0, entry), "raw") &&
			numberp(nth(1, entry)) &&
			alTruthy(xaBeX64I32Fits(nth(1, entry)))) {
			return nth(1, entry)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Materialize a constant AIR operand directly into a GPR or memory slot (using mov-mi64 when imm32 fits).
func xaBeX64StoreConstXloc(dstXloc any, op any, boxIntP any, dataMap any, st any) any {
	if alEq(alHead(dstXloc), alSym("gpr")) {
		return xaBeX64LoadConstReg(op, alTail(dstXloc), boxIntP, dataMap, st)
	} else {
		imm32 := func() any { if alEq(alHead(dstXloc), alSym("mem")) { return xaBeX64ConstI32IfOk(op, boxIntP, dataMap) }; return nil }()
		if (!(imm32 == nil)) {
			return xaBeX64Emit([]any{142, 5, alTail(dstXloc), imm32}, st)
		} else {
			__th_1 := st
			__th_2 := xaBeX64LoadConstReg(op, 11, boxIntP, dataMap, __th_1)
			return xaBeX64StoreGpr(dstXloc, 11, __th_2)
		}
	}
}

// Move any AIR operand (vreg or constant) into any resolved destination (GPR, XMM, or memory).
func xaBeX64MoveOpToXloc(dstXloc any, op any, locMap any, vmap any, fr any, boxIntP any, dataMap any, st any) any {
	if alEq(xaAirVOpTag(op), alSym("var")) {
		sloc := xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr)
		return xaBeX64MovXloc(dstXloc, sloc, fr, st)
	} else if alEq(alHead(dstXloc), alSym("xmm")) {
		return xaBeX64LoadOpXmm(op, alTail(dstXloc), locMap, vmap, fr, dataMap, st)
	} else {
		return xaBeX64StoreConstXloc(dstXloc, op, boxIntP, dataMap, st)
	}
}

// Classify an AIR-L opcode's fixed x86-64 input register constraint family (0 none, 1 div/mulh, 2 shift, 3 cas, 4 memcpy, 5 sys).
func xaBeX64MirUseKind(opstr any) any {
	n := alLen(opstr)
	if ((n < 4) || (!(alAt(opstr, 0) == 108))) {
		return 0
	} else {
		__xar_case_k := alAt(opstr, 2)
		switch __xar_case_k {
		case 115:
			if (alEqual(opstr, "l.sdiv") || alEqual(opstr, "l.srem")) {
				return 1
			} else if (alEqual(opstr, "l.shl") || alEqual(opstr, "l.shr") || alEqual(opstr, "l.sar")) {
				return 2
			} else if alEqual(opstr, "l.sys") {
				return 5
			} else {
				return 0
			}
		case 117:
			if (alEqual(opstr, "l.udiv") || alEqual(opstr, "l.urem") || alEqual(opstr, "l.umulh")) {
				return 1
			} else {
				return 0
			}
		case 109:
			if alEqual(opstr, "l.mulh") {
				return 1
			} else if alEqual(opstr, "l.memcpy") {
				return 4
			} else {
				return 0
			}
		case 99:
			if alEqual(opstr, "l.cas") {
				return 3
			} else {
				return 0
			}
		default:
			return 0
		}
	}
}

// Pack per-instruction register-constraint configuration (op name, arg/ret regs, CAS index)
// for MIR use-list construction.
func xaBeX64MirMkUseCfg(opstr any, rawArgs any, target any, fixedCallP any, retP any) any {
	ukind := func() any { if alTruthy(fixedCallP) { return 0 }; return xaBeX64MirUseKind(opstr) }()
	argRegs := func() any { if alTruthy(fixedCallP) { return func() any { if alTruthy(retP) { return xaAirRaTgtRets(target) }; return xaAirRaTgtArgs(target) }() }; return nil }()
	nTargs := func() any { if (argRegs == nil) { return 0 }; return xaListLen(argRegs) }()
	tfp := func() any { if alTruthy(fixedCallP) { return xaAirRaTgtFp(target) }; return nil }()
	casOldIdx := func() any { if ((ukind == 3) && pairp(rawArgs) && alEq(xaAirVOpTag(alHead(rawArgs)), alSym("imm-type"))) { return 3 }; return 2 }()
	return []any{ukind, argRegs, tfp, fixedCallP, casOldIdx, nTargs}
}

// Fast path when an instruction has NO fixed-register operand constraints (90%+ of MIR instructions).
// When `has-fp-p` is nil, skips `vrep-m` lookup and 3 string comparisons per operand.
func xaBeX64MirAddUsesNofixedInt(rawArgs any, vmap any, acc any) any {
	if (rawArgs == nil) {
		return reverse(acc)
	} else {
		a := alHead(rawArgs)
		if (!(alEq(xaAirVOpTag(a), alSym("var")))) {
			return xaBeX64MirAddUsesNofixedInt(alTail(rawArgs), vmap, acc)
		} else {
			vid := alGet(vmap, xaAirVOpArg1(a))
			if (vid == nil) {
				return xaBeX64MirAddUsesNofixedInt(alTail(rawArgs), vmap, acc)
			} else {
				return xaBeX64MirAddUsesNofixedInt(alTail(rawArgs), vmap, alCons(xaAirRaMkUse(vid, alSym("any")), acc))
			}
		}
	}
}

// Fast path when an instruction has NO fixed-register operand constraints in a function with FP/SIMD vregs.
func xaBeX64MirAddUsesNofixed(rawArgs any, vmap any, vrepM any, acc any) any {
	if (rawArgs == nil) {
		return reverse(acc)
	} else {
		a := alHead(rawArgs)
		if (!(alEq(xaAirVOpTag(a), alSym("var")))) {
			return xaBeX64MirAddUsesNofixed(alTail(rawArgs), vmap, vrepM, acc)
		} else {
			vid := alGet(vmap, xaAirVOpArg1(a))
			if (vid == nil) {
				return xaBeX64MirAddUsesNofixed(alTail(rawArgs), vmap, vrepM, acc)
			} else {
				rep0 := alGet(vrepM, vid)
				con := func() any { if ((!(rep0 == nil)) && (alEqual(rep0, "f64") || alEqual(rep0, "f32") || alEqual(rep0, "simd"))) { return alSym("fp") }; return alSym("any") }()
				return xaBeX64MirAddUsesNofixed(alTail(rawArgs), vmap, vrepM, alCons(xaAirRaMkUse(vid, con), acc))
			}
		}
	}
}

// Detect whether any vreg in the function has FP or SIMD representation so integer-only functions skip vrep-m lookups.
func xaBeX64VregsHasFpP(vregs any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		rep := xaAirRaVregRep(alVecRef(vregs, i))
		if (alEqual(rep, "f64") || alEqual(rep, "f32") || alEqual(rep, "simd")) {
			return true
		} else {
			return xaBeX64VregsHasFpP(vregs, alWrap((i + 1)), n)
		}
	}
}

// Translate AIR operand uses into MIR RA use constraints (SysV call/ret regs, rax for div/mulh/cas,
// rcx for shifts, rdi/rsi/rdx for memcpy, Linux syscall regs), relaxing duplicate fixed uses of one vreg.
func xaBeX64MirAddUsesRaw(rawArgs any, rawIdx any, vmap any, vrepM any, ucfg any, gidx any, fidx any, fixedSeen any, acc any) any {
	if (rawArgs == nil) {
		return reverse(acc)
	} else {
		a := alHead(rawArgs)
		if (!(alEq(xaAirVOpTag(a), alSym("var")))) {
			return xaBeX64MirAddUsesRaw(
				alTail(rawArgs),
				alWrap((rawIdx + 1)),
				vmap,
				vrepM,
				ucfg,
				gidx,
				fidx,
				fixedSeen,
				acc,
			)
		} else {
			vid := alGet(vmap, xaAirVOpArg1(a))
			if (vid == nil) {
				return xaBeX64MirAddUsesRaw(
					alTail(rawArgs),
					alWrap((rawIdx + 1)),
					vmap,
					vrepM,
					ucfg,
					gidx,
					fidx,
					fixedSeen,
					acc,
				)
			} else {
				rep0 := func() any { if (vrepM == nil) { return nil }; return alGet(vrepM, vid) }()
				fpOrSimd := ((!(rep0 == nil)) && (alEqual(rep0, "f64") || alEqual(rep0, "f32") || alEqual(rep0, "simd")))
				ukind := nth(0, ucfg)
				targs := nth(1, ucfg)
				tfp := nth(2, ucfg)
				fixedCallP := nth(3, ucfg)
				casOldIdx := nth(4, ucfg)
				nTargs := nth(5, ucfg)
				conRaw := func() any {
					if alTruthy(fixedCallP) {
						if alTruthy(fpOrSimd) {
							if (fidx < 8) {
								return []any{alSym("fixed"), nth(fidx, tfp)}
							} else {
								return alSym("fp")
							}
						} else {
							if (gidx < nTargs) {
								return []any{alSym("fixed"), nth(gidx, targs)}
							} else {
								return alSym("any")
							}
						}
					} else if ((ukind == 1) && (rawIdx == 0)) {
						return []any{alSym("fixed"), "rax"}
					} else if ((ukind == 2) && (rawIdx == 1)) {
						return []any{alSym("fixed"), "rcx"}
					} else if ((ukind == 3) && (rawIdx == casOldIdx)) {
						return []any{alSym("fixed"), "rax"}
					} else if ((ukind == 4) && (rawIdx == 0)) {
						return []any{alSym("fixed"), "rdi"}
					} else if ((ukind == 4) && (rawIdx == 1)) {
						return []any{alSym("fixed"), "rsi"}
					} else if ((ukind == 4) && (rawIdx == 2)) {
						return []any{alSym("fixed"), "rdx"}
					} else if ((ukind == 5) && (rawIdx < 7)) {
						return []any{alSym("fixed"), nth(rawIdx, []any{"rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"})}
					} else if alTruthy(fpOrSimd) {
						return alSym("fp")
					} else {
						return alSym("any")
					}
				}()
				isFixed := (pairp(conRaw) && alEq(alHead(conRaw), alSym("fixed")))
				dupFixed := alAnd(isFixed, func() any { return ((!(fixedSeen == nil)) && alHas(fixedSeen, vid)) })
				con := func() any { if alTruthy(dupFixed) { return func() any { if alTruthy(fpOrSimd) { return alSym("fp") }; return alSym("any") }() }; return conRaw }()
				fseen1 := func() any { if (alTruthy(isFixed) && (!alTruthy(dupFixed))) { return alPut(func() any { if (fixedSeen == nil) { return map[any]any{} }; return fixedSeen }(), vid, true) }; return fixedSeen }()
				gidx1 := func() any { if (alTruthy(fixedCallP) && (!alTruthy(fpOrSimd))) { return alWrap((gidx + 1)) }; return gidx }()
				fidx1 := func() any { if (alTruthy(fixedCallP) && alTruthy(fpOrSimd)) { return alWrap((fidx + 1)) }; return fidx }()
				return xaBeX64MirAddUsesRaw(
					alTail(rawArgs),
					alWrap((rawIdx + 1)),
					vmap,
					vrepM,
					ucfg,
					gidx1,
					fidx1,
					fseen1,
					alCons(xaAirRaMkUse(vid, con), acc),
				)
			}
		}
	}
}

// Identify x86-64 two-address ALU/FP ops whose destination prefers tying to operand 0 in RA.
func xaBeX64Mir2addrP(opstr any) any {
	if ((alLen(opstr) < 4) || (!(alAt(opstr, 0) == 108))) {
		return nil
	} else {
		__xar_case_k := alAt(opstr, 2)
		switch __xar_case_k {
		case 97:
			return (alEqual(opstr, "l.add") || alEqual(opstr, "l.and") || alEqual(opstr, "l.add.ovf"))
		case 115:
			return (alEqual(opstr, "l.sub") ||
				alEqual(opstr, "l.shl") ||
				alEqual(opstr, "l.shr") ||
				alEqual(opstr, "l.sar") ||
				alEqual(opstr, "l.sub.ovf"))
		case 111:
			return alEqual(opstr, "l.or")
		case 120:
			return alEqual(opstr, "l.xor")
		case 102:
			return (alEqual(opstr, "l.fadd") ||
				alEqual(opstr, "l.fsub") ||
				alEqual(opstr, "l.fmul") ||
				alEqual(opstr, "l.fdiv"))
		case 112:
			return alEqual(opstr, "l.ptr.add")
		default:
			return nil
		}
	}
}

// Use index the destination of a SIMD op prefers to share (RA `tied` hint), or nil: `v.fma` accumulates into its
// addend (vfmadd231 dst = a*b + dst), 128-bit `v.add`/`v.mul`/`v.cmpeq` are 2-address SSE (dst op= src), and a
// `v.extract`/`v.widen` reusing its dying source register needs no copy.
func xaBeX64MirVTieIdx(opstr any, rawArgs any, dsts any) any {
	if alEqual(opstr, "v.fma") {
		if ((xaListLen(rawArgs) == 3) &&
			alEq(xaAirVOpTag(nth(0, rawArgs)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(1, rawArgs)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(2, rawArgs)), alSym("var"))) {
			return 2
		} else {
			return nil
		}
	} else if (alEqual(opstr, "v.add") ||
		alEqual(opstr, "v.mul") ||
		alEqual(opstr, "v.cmpeq") ||
		alEqual(opstr, "v.or")) {
		if (pairp(rawArgs) &&
			alEq(xaAirVOpTag(alHead(rawArgs)), alSym("var")) &&
			pairp(dsts) &&
			(xaAirTypeBytes(xaAirVDstType(alHead(dsts))) <= 16)) {
			return 0
		} else {
			return nil
		}
	} else if (alEqual(opstr, "v.extract") || alEqual(opstr, "v.widen")) {
		src := func() any { if (pairp(rawArgs) && alEq(xaAirVOpTag(alHead(rawArgs)), alSym("imm-type"))) { return alTail(rawArgs) }; return rawArgs }()
		if (pairp(src) && alEq(xaAirVOpTag(alHead(src)), alSym("var"))) {
			return 0
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Attach x86-64 RA definition constraints (fixed rax/rdx for div/rem/mulh/cas/cycles/sys,
// tied-0 for 2-address ops, ABI return registers for calls) to an instruction's defs.
func xaBeX64MirDefFixed0(opstr any) any {
	if ((alLen(opstr) < 4) || (!(alAt(opstr, 0) == 108))) {
		return nil
	} else {
		__xar_case_k := alAt(opstr, 2)
		switch __xar_case_k {
		case 115:
			if alEqual(opstr, "l.sdiv") {
				return "rax"
			} else if alEqual(opstr, "l.srem") {
				return "rdx"
			} else if alEqual(opstr, "l.sys") {
				return "rax"
			} else {
				return nil
			}
		case 117:
			if alEqual(opstr, "l.udiv") {
				return "rax"
			} else if (alEqual(opstr, "l.urem") || alEqual(opstr, "l.umulh")) {
				return "rdx"
			} else {
				return nil
			}
		case 99:
			if (alEqual(opstr, "l.cas") || alEqual(opstr, "l.cycles")) {
				return "rax"
			} else {
				return nil
			}
		case 109:
			if alEqual(opstr, "l.mulh") {
				return "rdx"
			} else {
				return nil
			}
		default:
			return nil
		}
	}
}

// Fast-path def list builder for integer/val-only functions (no FP/SIMD vregs, skips vrep-m lookups).
func xaBeX64MirBuildDefsInt(dvids any, idx any, fixed0 any, trets any, nTrets any, callOrRet any, tied0Ok any, gidx any, acc any) any {
	if (dvids == nil) {
		return reverse(acc)
	} else {
		vid := alHead(dvids)
		con := func() any {
			if ((idx == 0) && (!(fixed0 == nil))) {
				return []any{alSym("fixed"), fixed0}
			} else if ((idx == 0) && alTruthy(tied0Ok)) {
				return []any{alSym("tied"), func() any { if numberp(tied0Ok) { return tied0Ok }; return 0 }()}
			} else if alTruthy(callOrRet) {
				if (gidx < nTrets) {
					return []any{alSym("fixed"), nth(gidx, trets)}
				} else {
					return alSym("any")
				}
			} else {
				return alSym("any")
			}
		}()
		gidx1 := func() any { if alTruthy(callOrRet) { return alWrap((gidx + 1)) }; return gidx }()
		return xaBeX64MirBuildDefsInt(
			alTail(dvids),
			alWrap((idx + 1)),
			fixed0,
			trets,
			nTrets,
			callOrRet,
			tied0Ok,
			gidx1,
			alCons(xaAirRaMkDef(vid, con), acc),
		)
	}
}

// Attach x86-64 RA definition constraints across both GPR and FP/SIMD vregs.
func xaBeX64MirBuildDefsLoop(dvids any, idx any, vrepM any, fixed0 any, trets any, nTrets any, tfp any, callOrRet any, tied0Ok any, gidx any, fidx any, acc any) any {
	if (vrepM == nil) {
		return xaBeX64MirBuildDefsInt(dvids, idx, fixed0, trets, nTrets, callOrRet, tied0Ok, gidx, acc)
	} else if (dvids == nil) {
		return reverse(acc)
	} else {
		vid := alHead(dvids)
		rep0 := alGet(vrepM, vid)
		fpOrSimd := ((!(rep0 == nil)) && (alEqual(rep0, "f64") || alEqual(rep0, "f32") || alEqual(rep0, "simd")))
		con := func() any {
			if ((idx == 0) && (!(fixed0 == nil))) {
				return []any{alSym("fixed"), fixed0}
			} else if ((idx == 0) && alTruthy(tied0Ok)) {
				return []any{alSym("tied"), func() any { if numberp(tied0Ok) { return tied0Ok }; return 0 }()}
			} else if alTruthy(callOrRet) {
				if alTruthy(fpOrSimd) {
					if (fidx < 8) {
						return []any{alSym("fixed"), nth(fidx, tfp)}
					} else {
						return alSym("fp")
					}
				} else {
					if (gidx < nTrets) {
						return []any{alSym("fixed"), nth(gidx, trets)}
					} else {
						return alSym("any")
					}
				}
			} else if alTruthy(fpOrSimd) {
				return alSym("fp")
			} else {
				return alSym("any")
			}
		}()
		gidx1 := func() any { if (alTruthy(callOrRet) && (!alTruthy(fpOrSimd))) { return alWrap((gidx + 1)) }; return gidx }()
		fidx1 := func() any { if (alTruthy(callOrRet) && alTruthy(fpOrSimd)) { return alWrap((fidx + 1)) }; return fidx }()
		return xaBeX64MirBuildDefsLoop(
			alTail(dvids),
			alWrap((idx + 1)),
			vrepM,
			fixed0,
			trets,
			nTrets,
			tfp,
			callOrRet,
			tied0Ok,
			gidx1,
			fidx1,
			alCons(xaAirRaMkDef(vid, con), acc),
		)
	}
}

func xaBeX64MirBuildDefs(dvids any, idx any, vrepM any, opstr any, target any, callP any, retP any, tied0Ok any, gidx any, fidx any, acc any) any {
	callOrRet := alOr(callP, func() any { return retP })
	fixed0 := func() any { if alTruthy(callOrRet) { return nil }; return xaBeX64MirDefFixed0(opstr) }()
	trets := func() any { if alTruthy(callOrRet) { return xaAirRaTgtRets(target) }; return nil }()
	nTrets := func() any { if alTruthy(callOrRet) { return xaListLen(trets) }; return 0 }()
	tfp := func() any { if alTruthy(callOrRet) { return xaAirRaTgtFp(target) }; return nil }()
	return xaBeX64MirBuildDefsLoop(
		dvids,
		idx,
		vrepM,
		fixed0,
		trets,
		nTrets,
		tfp,
		callOrRet,
		tied0Ok,
		gidx,
		fidx,
		acc,
	)
}

// Lower one AIR instruction to an RA MIR instruction with exact safepoint/call/arena/catch
// flags, hardware clobber sets, and fixed/tied operand constraints.
func xaBeX64MirInst(ins any, vmap any, vrepM any, target any, allCallerClobs any) any {
	op0 := xaAirInstOp(ins)
	opstr := func() any {
		if stringp(op0) {
			return op0
		} else if symbolp(op0) {
			return symbolToString(op0)
		} else {
			return alStr(op0)
		}
	}()
	c0 := func() any { if (alLen(opstr) > 0) { return alAt(opstr, 0) }; return 0 }()
	rawArgs := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	defVids := func() any {
		if (dsts == nil) {
			return nil
		} else if (alTail(dsts) == nil) {
			dv := alGet(vmap, xaAirVDstName(alHead(dsts)))
			if (dv == nil) {
				return nil
			} else {
				return []any{dv}
			}
		} else {
			return xaAirRaBridgeDstVids(dsts, vmap, nil)
		}
	}()
	if (c0 == 108) {
		c2 := func() any { if (alLen(opstr) > 2) { return alAt(opstr, 2) }; return 0 }()
		allocP := ((c2 == 97) && (alEqual(opstr, "l.alloc") || alEqual(opstr, "l.alloc.fill")))
		coldAllocP := alAnd(allocP, func() any { return alEqual(opstr, "l.alloc") })
		wbP := ((c2 == 115) && alEqual(opstr, "l.store.wb"))
		memsetP := ((c2 == 109) && alEqual(opstr, "l.memset"))
		flags := func() any {
			if alTruthy(coldAllocP) {
				return 257
			} else if alTruthy(allocP) {
				return 1
			} else {
				return 0
			}
		}()
		clobbers := func() any {
			if alTruthy(coldAllocP) {
				return []any{"rax", "rcx"}
			} else if (alTruthy(allocP) || alTruthy(wbP) || alTruthy(memsetP)) {
				return allCallerClobs
			} else if (c2 == 115) {
				if alEqual(opstr, "l.sys") {
					return []any{"rax", "rcx", "r11", "rdi", "rsi", "rdx", "r10", "r8", "r9"}
				} else if (alEqual(opstr, "l.sdiv") || alEqual(opstr, "l.srem")) {
					return []any{"rax", "rdx"}
				} else if ((alEqual(opstr, "l.shl") || alEqual(opstr, "l.shr") || alEqual(opstr, "l.sar")) &&
					pairp(alTail(rawArgs)) &&
					(!(alEq(xaAirVOpTag(nth(1, rawArgs)), alSym("imm-i"))))) {
					return []any{"rcx"}
				} else {
					return nil
				}
			} else if (c2 == 117) {
				if (alEqual(opstr, "l.udiv") || alEqual(opstr, "l.urem") || alEqual(opstr, "l.umulh")) {
					return []any{"rax", "rdx"}
				} else {
					return nil
				}
			} else if (c2 == 99) {
				if alEqual(opstr, "l.cas") {
					return []any{"rax"}
				} else if alEqual(opstr, "l.cpu.has") {
					return []any{"rax", "rcx", "rdx"}
				} else if alEqual(opstr, "l.cycles") {
					return []any{"rax", "rdx"}
				} else {
					return nil
				}
			} else if (c2 == 109) {
				if alEqual(opstr, "l.memcpy") {
					return []any{"rdi", "rsi", "rdx", "rcx"}
				} else if alEqual(opstr, "l.mulh") {
					return []any{"rax", "rdx"}
				} else {
					return nil
				}
			} else {
				return nil
			}
		}()
		ukind := xaBeX64MirUseKind(opstr)
		uses := func() any {
			if (ukind == 0) {
				if (vrepM == nil) {
					return xaBeX64MirAddUsesNofixedInt(rawArgs, vmap, nil)
				} else {
					return xaBeX64MirAddUsesNofixed(rawArgs, vmap, vrepM, nil)
				}
			} else {
				casOldIdx := func() any { if ((ukind == 3) && pairp(rawArgs) && alEq(xaAirVOpTag(alHead(rawArgs)), alSym("imm-type"))) { return 3 }; return 2 }()
				return xaBeX64MirAddUsesRaw(
					rawArgs,
					0,
					vmap,
					vrepM,
					[]any{ukind, nil, nil, nil, casOldIdx, 0},
					0,
					0,
					nil,
					nil,
				)
			}
		}()
		tied0Ok := alAnd(
			xaBeX64Mir2addrP(opstr),
			func() any {
				return alAnd(xaAirRaBridgeRawArg0VarP(rawArgs), func() any { return (pairp(uses) && pairp(defVids)) })
			},
		)
		defs := func() any {
			if (defVids == nil) {
				return nil
			} else if ((c2 == 99) && alEqual(opstr, "l.clo.self")) {
				return nil
			} else if ((vrepM == nil) && (alTail(defVids) == nil)) {
				fixed0 := xaBeX64MirDefFixed0(opstr)
				return []any{
					xaAirRaMkDef(
						alHead(defVids),
						func() any {
							if (!(fixed0 == nil)) {
								return []any{alSym("fixed"), fixed0}
							} else if alTruthy(tied0Ok) {
								return []any{alSym("tied"), 0}
							} else {
								return alSym("any")
							}
						}(),
					),
				}
			} else {
				fixed0 := xaBeX64MirDefFixed0(opstr)
				return xaBeX64MirBuildDefsLoop(defVids, 0, vrepM, fixed0, nil, 0, nil, nil, tied0Ok, 0, 0, nil)
			}
		}()
		return xaAirRaMkMinst(opstr, uses, defs, clobbers, flags)
	} else if (c0 == 118) {
		uses := xaBeX64MirAddUsesNofixed(rawArgs, vmap, vrepM, nil)
		tie := func() any { if (pairp(uses) && pairp(defVids)) { return xaBeX64MirVTieIdx(opstr, rawArgs, xaAirInstDsts(ins)) }; return nil }()
		defs := func() any { if (defVids == nil) { return nil }; return xaBeX64MirBuildDefsLoop(defVids, 0, vrepM, nil, nil, 0, nil, nil, tie, 0, 0, nil) }()
		return xaAirRaMkMinst(opstr, uses, defs, nil, 0)
	} else {
		attrs := xaAirInstAttrs(ins)
		callP := func() any {
			if (c0 == 99) {
				return (alEqual(opstr, "call") ||
					alEqual(opstr, "call.u") ||
					alEqual(opstr, "call.clo") ||
					alEqual(opstr, "call.rt"))
			} else {
				return alEqual(opstr, "h.mv.call")
			}
		}()
		cloCallP := (alEqual(opstr, "call.clo") || alEqual(opstr, "h.mv.call"))
		rtCallP := ((c0 == 99) && alEqual(opstr, "call.rt"))
		rtCallee := func() any { if (alTruthy(rtCallP) && pairp(rawArgs)) { return xaAirVCalleeName(rawArgs) }; return nil }()
		rtGcP := func() any { if (rtCallee == nil) { return true }; return (!alTruthy(xaBeX64RtNogcP(rtCallee))) }()
		nogcCallP := alAnd(
			rtCallP,
			func() any {
				return alAnd(
					alOr(
						(!alTruthy(rtGcP)),
						func() any {
							return alAnd(
								pairp(attrs),
								func() any {
									return func() any {
										ngAttr := xaAirVGetAttr(attrs, "nogc")
										return ((!(ngAttr == nil)) &&
											(!(alTail(ngAttr) == nil)) &&
											((alTail(xaAirVAttrEffMask(attrs, 0, nil)) & 28) == 0))
									}()
								},
							)
						},
					),
					func() any {
						return ((attrs == nil) || (xaAirVHasAttrP(attrs, "safepoint") == nil))
					},
				)
			},
		)
		arenaEnterP := ((c0 == 104) && alEqual(opstr, "h.arena.enter"))
		arenaExitP := ((c0 == 104) && alEqual(opstr, "h.arena.exit"))
		catchEnterP := ((c0 == 104) && alEqual(opstr, "h.catch.enter"))
		catchExitP := ((c0 == 104) && alEqual(opstr, "h.catch.exit"))
		cloNewSpP := ((c0 == 104) && alEqual(opstr, "h.clo.new") && (xaListLen(rawArgs) > 1))
		safepointP := alOr(
			alAnd(callP, func() any { return (!alTruthy(nogcCallP)) }),
			func() any {
				return alOr(
					arenaExitP,
					func() any {
						return alOr(
							catchEnterP,
							func() any {
								return alOr(
									cloNewSpP,
									func() any {
										return alAnd((c0 == 104), func() any { return xaAirRaBridgeIsHGcOpP(opstr) })
									},
								)
							},
						)
					},
				)
			},
		)
		f0 := func() any { if alTruthy(safepointP) { return 1 }; return 0 }()
		f1 := func() any { if alTruthy(callP) { return (f0 | 2) }; return f0 }()
		f4 := func() any { if alTruthy(arenaEnterP) { return (f1 | 16) }; return f1 }()
		f5 := func() any { if alTruthy(arenaExitP) { return (f4 | 32) }; return f4 }()
		f6 := func() any { if alTruthy(catchEnterP) { return (f5 | 64) }; return f5 }()
		flags := func() any { if alTruthy(catchExitP) { return (f6 | 128) }; return f6 }()
		clobbers := func() any { if (alTruthy(callP) || alTruthy(arenaExitP) || alTruthy(safepointP) || alTruthy(arenaEnterP)) { return allCallerClobs }; return nil }()
		varRtP := alAnd(
			rtCallP,
			func() any {
				return alAnd((!(rtCallee == nil)), func() any { return xaBeX64RtVariadicP(rtCallee) })
			},
		)
		fixedCallP := alAnd(callP, func() any { return ((!alTruthy(cloCallP)) && (!alTruthy(varRtP))) })
		uses := func() any {
			if alTruthy(fixedCallP) {
				ucfg := xaBeX64MirMkUseCfg(opstr, rawArgs, target, true, nil)
				return xaBeX64MirAddUsesRaw(rawArgs, 0, vmap, vrepM, ucfg, 0, 0, nil, nil)
			} else if (vrepM == nil) {
				return xaBeX64MirAddUsesNofixedInt(rawArgs, vmap, nil)
			} else {
				return xaBeX64MirAddUsesNofixed(rawArgs, vmap, vrepM, nil)
			}
		}()
		defs := func() any { if (defVids == nil) { return nil }; return xaBeX64MirBuildDefs(defVids, 0, vrepM, opstr, target, callP, nil, nil, 0, 0, nil) }()
		return xaAirRaMkMinst(opstr, uses, defs, clobbers, flags)
	}
}

// Collect vreg ids defined by l.clo.self in a block so they are captured from r10 at function entry.
func xaBeX64CollectCloSelfInsts(insts any, i any, n any, vmap any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		ins := xaAirVInstAt(insts, i)
		op := xaAirInstOp(ins)
		if (alEq(op, alSym("l.clo.self")) || alEqual(op, "l.clo.self")) {
			dvids := xaAirRaBridgeDstVids(xaAirInstDsts(ins), vmap, nil)
			return xaBeX64CollectCloSelfInsts(insts, alWrap((i + 1)), n, vmap, xaRevPrepend(dvids, acc))
		} else {
			return xaBeX64CollectCloSelfInsts(insts, alWrap((i + 1)), n, vmap, acc)
		}
	}
}

// Scan all blocks for l.clo.self destinations so entry block parameters keep closure-self live.
func xaBeX64CollectCloSelfBlks(blocks any, i any, n any, vmap any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		blk := xaAirVBlkAt(blocks, i)
		insts := xaAirBlkInsts(blk)
		acc1 := xaBeX64CollectCloSelfInsts(insts, 0, xaAirVNinsts(insts), vmap, acc)
		return xaBeX64CollectCloSelfBlks(blocks, alWrap((i + 1)), n, vmap, acc1)
	}
}

// Convert a block's AIR instructions into a list of RA MIR instructions.
func xaBeX64MirInstsLoop(insts any, i any, n any, vmap any, vrepM any, target any, allCallerClobs any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaBeX64MirInstsLoop(
			insts,
			alWrap((i + 1)),
			n,
			vmap,
			vrepM,
			target,
			allCallerClobs,
			alCons(xaBeX64MirInst(xaAirVInstAt(insts, i), vmap, vrepM, target, allCallerClobs), acc),
		)
	}
}

// Lower a block's AIR instructions into reversed RA MIR order while OR-ing their safepoint/call/catch flag bitmask.
func xaBeX64MirInstsRev(insts any, i any, n any, vmap any, vrepM any, target any, allCallerClobs any, acc any, fmask any) any {
	if (i >= n) {
		return alCons(acc, fmask)
	} else {
		mi := xaBeX64MirInst(xaAirVInstAt(insts, i), vmap, vrepM, target, allCallerClobs)
		return xaBeX64MirInstsRev(
			insts,
			alWrap((i + 1)),
			n,
			vmap,
			vrepM,
			target,
			allCallerClobs,
			alCons(mi, acc),
			(fmask | xaAirRaMinstFlags(mi)),
		)
	}
}

// Runtime error routines (rt_err_* and fatal/OOB diagnostics) that mark a calling block as an error path; only a
// layout/spill-weight hint, so a wrong or missing name costs speed, never correctness.
func xaBeX64NoreturnRtP(nm any) any {
	return (stringp(nm) &&
		(((alLen(nm) > 7) && alEqual(alSub(nm, 0, 7), "rt_err_")) ||
			alEqual(nm, "rt_prim_oob") ||
			alEqual(nm, "rt_prim_oob_val") ||
			alEqual(nm, "rt_div_zero") ||
			alEqual(nm, "rt_fatal_str") ||
			alEqual(nm, "rt_gc_oom") ||
			alEqual(nm, "rt_sb_stack_err") ||
			alEqual(nm, "rt_b_error") ||
			alEqual(nm, "rt_sandbox_fuel_err")))
}

// True when an AIR block calls a never-returning runtime routine (so the RA lays it out and weighs it as cold).
func xaBeX64BlkNoreturnCallP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		ins := xaAirVInstAt(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		if ((alEqual(op, "call.rt") || alEqual(op, "call") || alEqual(op, "call.u")) &&
			alTruthy(xaBeX64NoreturnRtP(xaAirVCalleeName(xaAirInstArgs(ins))))) {
			return true
		} else {
			return xaBeX64BlkNoreturnCallP(insts, alWrap((i + 1)), n)
		}
	}
}

// Lower every AIR block and terminator into RA MIR blocks, marking frame-retaining
// tailcalls (tailcall.clo, variadic tailcall.rt) as safepoint calls and wiring abnormal catch edges.
func xaBeX64MirBlocksLoop(blocks any, i any, n any, bmap any, bpvids any, vmap any, vrepM any, abnEdgesM any, target any, allCallerClobs any, cloSelfVids any, blkAcc any, spP any, catchP any) any {
	if (i >= n) {
		return []any{xaAirListToVec(reverse(blkAcc)), spP, catchP}
	} else {
		blk := xaAirVBlkAt(blocks, i)
		bname := xaAirBlkName(blk)
		battrs := xaAirBlkAttrs(blk)
		insts := xaAirBlkInsts(blk)
		ni := xaAirVNinsts(insts)
		coldP := alOr(
			alAnd(pairp(battrs), func() any { return xaAirVHasAttrP(battrs, "cold") }),
			func() any {
				return alAnd((i > 0), func() any { return xaBeX64BlkNoreturnCallP(insts, 0, ni) })
			},
		)
		handlerP := alAnd(pairp(battrs), func() any { return xaAirVHasAttrP(battrs, "handler") })
		params0 := alVecRef(bpvids, i)
		params := func() any { if ((i == 0) && pairp(cloSelfVids)) { return xaAppendFast(params0, cloSelfVids) }; return params0 }()
		miRes := xaBeX64MirInstsRev(insts, 0, ni, vmap, vrepM, target, allCallerClobs, nil, 0)
		minstsRev := alHead(miRes)
		bodyFmask := alTail(miRes)
		tm := xaAirBlkTerm(blk)
		tmOp0 := xaAirTermOp(tm)
		tmOp := func() any { if stringp(tmOp0) { return tmOp0 }; return alStr(tmOp0) }()
		tmArgs := xaAirTermArgs(tm)
		tcallP := xaAirVTailcallOpP(tmOp)
		cloTcallP := alEqual(tmOp, "tailcall.clo")
		retP := alEqual(tmOp, "ret")
		cretP := alEqual(tmOp, "h.catch-ret")
		userTrapP := (alEqual(tmOp, "trap") && pairp(tmArgs) && alEqual(alStr(xaAirVOpArg1(alHead(tmArgs))), "user"))
		varTrtP := alAnd(
			alEqual(tmOp, "tailcall.rt"),
			func() any {
				return alAnd(pairp(tmArgs), func() any { return xaBeX64RtVariadicP(xaAirVCalleeName(tmArgs)) })
			},
		)
		tmFixedCallP := alAnd(
			alOr(retP, func() any { return tcallP }),
			func() any {
				return ((!alTruthy(cloTcallP)) && (!alTruthy(varTrtP)))
			},
		)
		tmUses := func() any {
			if alTruthy(tmFixedCallP) {
				tmUcfg := xaBeX64MirMkUseCfg(tmOp, tmArgs, target, true, retP)
				return xaBeX64MirAddUsesRaw(tmArgs, 0, vmap, vrepM, tmUcfg, 0, 0, nil, nil)
			} else if (vrepM == nil) {
				return xaBeX64MirAddUsesNofixedInt(tmArgs, vmap, nil)
			} else {
				return xaBeX64MirAddUsesNofixed(tmArgs, vmap, vrepM, nil)
			}
		}()
		retainingCallP := alOr(cloTcallP, func() any { return varTrtP })
		tmFlags := (func() any { if alTruthy(retainingCallP) { return 2 }; return 0 }() | func() any { if (alTruthy(retainingCallP) || alTruthy(cretP) || alTruthy(userTrapP)) { return 1 }; return 0 }())
		tmMinst := xaAirRaMkMinst(tmOp, tmUses, nil, nil, tmFlags)
		minsts := reverse(alCons(tmMinst, minstsRev))
		allFmask := (bodyFmask | tmFlags)
		hcaseRefs := xaAirRaBridgeHcaseRefsInsts(insts, 0, ni, bmap, bpvids, vmap, nil, nil)
		trefs := xaAirRaBridgeBlkRefsLoop(tmArgs, bmap, bpvids, vmap, nil, nil)
		abnSuccs := alGet(abnEdgesM, i)
		succs := xaAirRaIsetFromList(xaAppendFast(abnSuccs, xaAppendFast(alHead(hcaseRefs), alHead(trefs))))
		ecs := xaAppendFast(alTail(hcaseRefs), alTail(trefs))
		ceTargets := func() any { if (!((bodyFmask & 64) == 0)) { return xaAirRaBridgeCatchEntersInsts(insts, 0, ni, bmap, nil) }; return nil }()
		blkCatch := alOr(
			handlerP,
			func() any {
				return alOr((!((allFmask & 192) == 0)), func() any { return cretP })
			},
		)
		blkSp := alOr(blkCatch, func() any { return (!((allFmask & 1) == 0)) })
		mblk := xaAirRaMkMblkHc(i, bname, coldP, handlerP, params, minsts, succs, ecs, ceTargets)
		return xaBeX64MirBlocksLoop(
			blocks,
			alWrap((i + 1)),
			n,
			bmap,
			bpvids,
			vmap,
			vrepM,
			abnEdgesM,
			target,
			allCallerClobs,
			cloSelfVids,
			alCons(mblk, blkAcc),
			alOr(spP, func() any { return blkSp }),
			alOr(catchP, func() any { return blkCatch }),
		)
	}
}

// Build the x86-64 MIR function, vreg/block maps, representation map, and closure-self
// vreg list needed to drive register allocation.
func xaBeX64BuildMir(airFn any, target any) any {
	blocks := xaAirFnBlocks(airFn)
	nblks := xaAirVNblks(blocks)
	valtbl := xaAirFnValtbl(airFn)
	vars := xaAirVOrderedVars(airFn)
	vr := xaAirRaBridgeVregsLoop(vars, valtbl, 0, map[any]any{}, map[any]any{}, nil)
	vmap := nth(0, vr)
	vrepM := nth(1, vr)
	vregs := nth(2, vr)
	bmap := xaAirRaBridgeBlkMapLoop(blocks, 0, nblks, map[any]any{})
	bpvids := xaAirRaBridgeBlkParamVidsLoop(blocks, 0, nblks, vmap, nil)
	cloSelfVids := xaBeX64CollectCloSelfBlks(blocks, 0, nblks, vmap, nil)
	allCallerClobs := xaAirRaTgtAllCaller(target)
	abnEdgesM := func() any {
		if ((nblks == 0) || (!(alTruthy(xaAirRaBlocksHaveHandlerP(blocks, 0, nblks))))) {
			return map[any]any{}
		} else {
			return xaAirRaBridgeCatchWl(
				xaAirRaQPush(0, alCons(nil, nil)),
				alPut(map[any]any{}, 0, true),
				blocks,
				bmap,
				alPut(map[any]any{}, 0, nil),
				map[any]any{},
			)
		}
	}()
	mirVrepM := func() any { if alTruthy(xaBeX64VregsHasFpP(vregs, 0, alLen(vregs))) { return vrepM }; return nil }()
	bres := xaBeX64MirBlocksLoop(
		blocks,
		0,
		nblks,
		bmap,
		bpvids,
		vmap,
		mirVrepM,
		abnEdgesM,
		target,
		allCallerClobs,
		cloSelfVids,
		nil,
		nil,
		nil,
	)
	return []any{
		xaAirRaMkMfn(
			xaAirFnName(airFn),
			vregs,
			nth(0, bres),
			nth(1, bres),
			nth(2, bres),
			xaAirFnAttrs(airFn),
		),
		vmap,
		vrepM,
		bmap,
		cloSelfVids,
	}
}

// Emit prologue + entry parameter setup
// Push `cnt` tagged-nil (7) qwords in a counted prologue to zero-initialize GC spill/staging slots.
func xaBeX64PushNilSlots(cnt any, st any) any {
	if (cnt <= 0) {
		return st
	} else {
		return xaBeX64PushNilSlots(alWrap((cnt - 1)), xaBeX64Emit([]any{20, 7}, st))
	}
}

// Push callee-saved root GPRs directly into the counted GC frame area so GC scans and updates them.
func xaBeX64PushRoots(regs any, st any) any {
	if (regs == nil) {
		return st
	} else {
		return xaBeX64PushRoots(alTail(regs), xaBeX64Emit([]any{18, xaBeX64GprId(alHead(regs))}, st))
	}
}

// Save callee-saved GPRs to their raw rbp-relative slots in uncounted (non-GC) frames.
func xaBeX64SaveRawRoots(pairs any, st any) any {
	if (pairs == nil) {
		return st
	} else {
		p := alHead(pairs)
		rid := xaBeX64GprId(alHead(p))
		off := alTail(p)
		return xaBeX64SaveRawRoots(alTail(pairs), xaBeX64Emit([]any{3, 5, off, rid}, st))
	}
}

// Reload callee-saved root GPRs from the counted GC slots [rbp - 16 - 8*idx] during epilogue or catch entry.
func xaBeX64RestoreRootsCounted(regs any, idx any, st any) any {
	if (regs == nil) {
		return st
	} else {
		rid := xaBeX64GprId(alHead(regs))
		off := xaBeX64GcSlotOff(idx)
		return xaBeX64RestoreRootsCounted(
			alTail(regs),
			alWrap((idx + 1)),
			xaBeX64Emit([]any{2, rid, 5, off}, st),
		)
	}
}

// Reload callee-saved GPRs from their raw rbp-relative save slots in uncounted epilogues.
func xaBeX64RestoreRootsRaw(pairs any, st any) any {
	if (pairs == nil) {
		return st
	} else {
		p := alHead(pairs)
		rid := xaBeX64GprId(alHead(p))
		off := alTail(p)
		return xaBeX64RestoreRootsRaw(alTail(pairs), xaBeX64Emit([]any{2, rid, 5, off}, st))
	}
}

// When (prof-fid N) is set, increment call counter xpc_N_c and record entry RDTSC into the frame.
func xaBeX64EmitProfEntry(fr any, st any) any {
	fid := xaBeX64FrProfFid(fr)
	if (fid == nil) {
		return st
	} else {
		clbl := alCat("xpc_", alStr(fid), "_c")
		poff := xaBeX64FrProfOff(fr)
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{16, 11, clbl}, __th_1)
		__th_3 := xaBeX64Emit([]any{11, 11, 1}, __th_2)
		__th_4 := xaBeX64Emit([]any{17, clbl, 11}, __th_3)
		__th_5 := xaBeX64Emit([]any{18, 2}, __th_4)
		__th_6 := xaBeX64Emit([]any{18, 0}, __th_5)
		__th_7 := xaBeX64Emit([]any{68}, __th_6)
		__th_8 := xaBeX64Emit([]any{34, 2, 32}, __th_7)
		__th_9 := xaBeX64Emit([]any{25, 0, 2}, __th_8)
		__th_10 := xaBeX64Emit([]any{3, 5, poff, 0}, __th_9)
		__th_11 := xaBeX64Emit([]any{19, 0}, __th_10)
		return xaBeX64Emit([]any{19, 2}, __th_11)
	}
}

// When (prof-fid N) is set, add elapsed RDTSC cycles since entry into accumulator xpc_N_t.
func xaBeX64EmitProfExit(fr any, st any) any {
	fid := xaBeX64FrProfFid(fr)
	if (fid == nil) {
		return st
	} else {
		tlbl := alCat("xpc_", alStr(fid), "_t")
		poff := xaBeX64FrProfOff(fr)
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{18, 2}, __th_1)
		__th_3 := xaBeX64Emit([]any{18, 0}, __th_2)
		__th_4 := xaBeX64Emit([]any{68}, __th_3)
		__th_5 := xaBeX64Emit([]any{34, 2, 32}, __th_4)
		__th_6 := xaBeX64Emit([]any{25, 0, 2}, __th_5)
		__th_7 := xaBeX64Emit([]any{2, 11, 5, poff}, __th_6)
		__th_8 := xaBeX64Emit([]any{24, 0, 11}, __th_7)
		__th_9 := xaBeX64Emit([]any{16, 11, tlbl}, __th_8)
		__th_10 := xaBeX64Emit([]any{23, 11, 0}, __th_9)
		__th_11 := xaBeX64Emit([]any{17, tlbl, 11}, __th_10)
		__th_12 := xaBeX64Emit([]any{19, 0}, __th_11)
		return xaBeX64Emit([]any{19, 2}, __th_12)
	}
}

// Flatten string/symbol/list entry alias specifications into a list of assembly label names.
func xaBeX64CollectEntryNames(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		x := alHead(xs)
		if stringp(x) {
			return xaBeX64CollectEntryNames(alTail(xs), alCons(x, acc))
		} else if symbolp(x) {
			return xaBeX64CollectEntryNames(alTail(xs), alCons(symbolToString(x), acc))
		} else if pairp(x) {
			if alTruthy(xaAirProperListP(x)) {
				return xaBeX64CollectEntryNames(xaAppendFast(x, alTail(xs)), acc)
			} else {
				return xaBeX64CollectEntryNames(alTail(xs), acc)
			}
		} else {
			return xaBeX64CollectEntryNames(alTail(xs), acc)
		}
	}
}

// Extract additional public entry labels declared via (entry ...) function attributes.
func xaBeX64FnEntryAliases(attrs any, acc any) any {
	if (attrs == nil) {
		return reverse(acc)
	} else {
		it := alHead(attrs)
		if (pairp(it) && alEqual(alStr(alHead(it)), "entry") && pairp(alTail(it))) {
			return xaBeX64FnEntryAliases(alTail(attrs), xaBeX64CollectEntryNames(alTail(it), acc))
		} else {
			return xaBeX64FnEntryAliases(alTail(attrs), acc)
		}
	}
}

// Emit label definitions for all extra function entry aliases at the function's start address.
func xaBeX64EmitEntryAliases(aliases any, st any) any {
	if (aliases == nil) {
		return st
	} else {
		return xaBeX64EmitEntryAliases(alTail(aliases), xaBeX64Emit([]any{0, alHead(aliases)}, st))
	}
}

// Emit the sandbox fuel tick: decrement the gs:[328] budget through r11 and `jl rt_sandbox_fuel_err` once it goes
// negative (direct jump: only valid where rsp == 8 mod 16, i.e. a function entry or a frameless body).
func xaBeX64EmitSbFuel(st any) any {
	__th_1 := st
	__th_2 := xaBeX64Emit([]any{70, 11, 328}, __th_1)
	__th_3 := xaBeX64Emit([]any{12, 11, 1}, __th_2)
	__th_4 := xaBeX64Emit([]any{71, 328, 11}, __th_3)
	return xaBeX64Emit([]any{5, "l", "rt_sandbox_fuel_err"}, __th_4)
}

// Loop-header sandbox fuel tick: frameless functions keep rsp == 8 (mod 16) so the direct `jl` matches the callee
// ABI; framed bodies sit at rsp == 0 (mod 16), so branch to a cold stub that CALLs rt_sandbox_fuel_err instead.
func xaBeX64EmitSbFuelLoop(framelessP any, st any) any {
	if alTruthy(framelessP) {
		return xaBeX64EmitSbFuel(st)
	} else {
		lr := xaBeX64NewLbl(".Lsbf_", st)
		lsbf := alHead(lr)
		__th_1 := alTail(lr)
		__th_2 := xaBeX64Emit([]any{70, 11, 328}, __th_1)
		__th_3 := xaBeX64Emit([]any{12, 11, 1}, __th_2)
		__th_4 := xaBeX64Emit([]any{71, 328, 11}, __th_3)
		__th_5 := xaBeX64Emit([]any{5, "l", lsbf}, __th_4)
		__th_6 := xaBeX64EmitCold([]any{0, lsbf}, __th_5)
		__th_7 := xaBeX64EmitCold([]any{9, "rt_sandbox_fuel_err"}, __th_6)
		return xaBeX64EmitCold([]any{75}, __th_7)
	}
}

// Emit the function entry label(s), gs:[504] stack overflow guard (unless noguard), the sandbox frame-size cap and
// fuel tick (sandbox JIT units), counted/uncounted/frameless frame setup, callee-root saves, and optional profiler hook.
func xaBeX64EmitPrologueOpts(fnLbl any, aliases any, noguardP any, fr any, st any) any {
	countedP := xaBeX64FrCountedP(fr)
	framelessP := xaBeX64FrFramelessP(fr)
	nTot := xaBeX64FrNTot(fr)
	savedRoots := xaBeX64FrSavedRoots(fr)
	kRoots := xaListLen(savedRoots)
	rawSub := xaBeX64FrRawSub(fr)
	sbP := alAnd((!alTruthy(noguardP)), func() any { return xaCmodSandboxP(nth(2, st)) })
	_sbFchk := func() any { if (alTruthy(sbP) && (xaBeX64FrTotBytes(fr) > 32768)) { return func() any { panic("Sandbox frame size limit exceeded") }() }; return true }()
	st0 := xaBeX64EmitEntryAliases(aliases, xaBeX64Emit([]any{0, fnLbl}, st))
	st1a := func() any {
		if alTruthy(noguardP) {
			return st0
		} else {
			__th_1 := st0
			__th_2 := xaBeX64Emit([]any{70, 11, 504}, __th_1)
			__th_3 := xaBeX64Emit([]any{22, 4, 11}, __th_2)
			return xaBeX64Emit([]any{5, "be", "rt_sb_stack_err"}, __th_3)
		}
	}()
	st1 := func() any { if alTruthy(sbP) { return xaBeX64EmitSbFuel(st1a) }; return st1a }()
	if alTruthy(framelessP) {
		return st1
	} else if alTruthy(countedP) {
		st2 := func() any {
			__th_1 := st1
			__th_2 := xaBeX64Emit([]any{18, 5}, __th_1)
			__th_3 := xaBeX64Emit([]any{1, 5, 4}, __th_2)
			return xaBeX64Emit([]any{20, nTot}, __th_3)
		}()
		st3 := xaBeX64PushRoots(savedRoots, st2)
		st4 := xaBeX64PushNilSlots(alWrap((nTot - kRoots)), st3)
		st5 := func() any { if (rawSub > 0) { return xaBeX64Emit([]any{12, 4, rawSub}, st4) }; return st4 }()
		return xaBeX64EmitProfEntry(fr, st5)
	} else {
		st2 := func() any {
			__th_1 := st1
			__th_2 := xaBeX64Emit([]any{18, 5}, __th_1)
			__th_3 := xaBeX64Emit([]any{1, 5, 4}, __th_2)
			return xaBeX64Emit([]any{20, 0}, __th_3)
		}()
		__th_1 := func() any { if (rawSub > 0) { return xaBeX64Emit([]any{12, 4, rawSub}, st2) }; return st2 }()
		__th_2 := xaBeX64SaveRawRoots(xaBeX64FrSavedRawOffs(fr), __th_1)
		return xaBeX64EmitProfEntry(fr, __th_2)
	}
}

// Emit the standard guarded prologue with no extra entry aliases.
func xaBeX64EmitPrologue(fnLbl any, fr any, st any) any {
	return xaBeX64EmitPrologueOpts(fnLbl, nil, nil, fr, st)
}

// Restore callee-saved roots and tear down the rbp/rsp stack frame (no-op for frameless leaves).
func xaBeX64EmitEpilogue(fr any, st any) any {
	if alTruthy(xaBeX64FrFramelessP(fr)) {
		return st
	} else if alTruthy(xaBeX64FrCountedP(fr)) {
		__th_1 := st
		__th_2 := xaBeX64RestoreRootsCounted(xaBeX64FrSavedRoots(fr), 0, __th_1)
		__th_3 := xaBeX64Emit([]any{1, 4, 5}, __th_2)
		return xaBeX64Emit([]any{19, 5}, __th_3)
	} else {
		__th_1 := st
		__th_2 := xaBeX64RestoreRootsRaw(xaBeX64FrSavedRawOffs(fr), __th_1)
		__th_3 := xaBeX64Emit([]any{1, 4, 5}, __th_2)
		return xaBeX64Emit([]any{19, 5}, __th_3)
	}
}

// Build a fast lookup set of vreg ids whose RA live interval has a valid start position.
func xaBeX64LiveVidsMap(ivs any, m any) any {
	if (ivs == nil) {
		return m
	} else {
		iv := alHead(ivs)
		s := xaAirRaIvStart(iv)
		return xaBeX64LiveVidsMap(
			alTail(ivs),
			func() any { if (s >= 0) { return alPut(m, xaAirRaIvVid(iv), true) }; return m }(),
		)
	}
}

// Bounds-check an overflow argument slot against the 1024-qword gs:[512..] thread-context buffer.
func xaBeX64ExtraArgSlotOkP(eidx any, rk any) any {
	nq := func() any { if alEq(rk, alSym("simd")) { return 2 }; return 1 }()
	return (alWrap((eidx + nq)) <= 1024)
}

// Split incoming parameters into SysV register parcopy pairs (6 GPR, 8 XMM), gs:[512..]
// overflow loads (skipping dead parameters), and `has-extra-p` so stale gs:[200] is always cleared.
func xaBeX64EntryParamSplit(params any, gidx any, fidx any, eidx any, locMap any, vmap any, liveM any, target any, regPairs any, extras any) any {
	if (params == nil) {
		if (eidx > 1024) {
			panic(alCat("x64 entry extra-args overflow: max 1024 qwords, got ", alStr(eidx)))
		} else {
			return []any{reverse(regPairs), reverse(extras), (eidx > 0)}
		}
	} else {
		p := alHead(params)
		pname := xaAirVParamName(p)
		pty := xaAirVParamType(p)
		rk := xaAirRaRepKind(xaAirRaNormRep(pty))
		fpOrSimd := (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd")))
		simdP := alEq(rk, alSym("simd"))
		vid0 := alGet(vmap, pname)
		vid := func() any { if (vid0 == nil) { return -1 }; return vid0 }()
		liveP := ((vid >= 0) && alHas(liveM, vid))
		locRaw := func() any { if (!alTruthy(liveP)) { return nil }; return alGet(locMap, vid) }()
		loc := func() any { if ((!(locRaw == nil)) && alTruthy(simdP) && alTruthy(xaAirRaRawSlotP(locRaw))) { return []any{alSym("simd-slot"), nth(1, locRaw)} }; return locRaw }()
		targs := xaAirRaTgtArgs(target)
		tfp := xaAirRaTgtFp(target)
		if alTruthy(fpOrSimd) {
			if (fidx < 8) {
				return xaBeX64EntryParamSplit(
					alTail(params),
					gidx,
					alWrap((fidx + 1)),
					eidx,
					locMap,
					vmap,
					liveM,
					target,
					func() any { if (loc == nil) { return regPairs }; return alCons(alCons(loc, nth(fidx, tfp)), regPairs) }(),
					extras,
				)
			} else {
				nextEidx := alWrap((eidx + func() any { if alTruthy(simdP) { return 2 }; return 1 }()))
				if (!(alTruthy(xaBeX64ExtraArgSlotOkP(eidx, rk)))) {
					panic(alCat("x64 entry extra-args overflow at slot ", alStr(eidx)))
				} else {
					return xaBeX64EntryParamSplit(
						alTail(params),
						gidx,
						alWrap((fidx + 1)),
						nextEidx,
						locMap,
						vmap,
						liveM,
						target,
						regPairs,
						func() any { if (loc == nil) { return extras }; return alCons([]any{eidx, rk, loc}, extras) }(),
					)
				}
			}
		} else if (gidx < 6) {
			return xaBeX64EntryParamSplit(
				alTail(params),
				alWrap((gidx + 1)),
				fidx,
				eidx,
				locMap,
				vmap,
				liveM,
				target,
				func() any { if (loc == nil) { return regPairs }; return alCons(alCons(loc, nth(gidx, targs)), regPairs) }(),
				extras,
			)
		} else {
			if (!(alTruthy(xaBeX64ExtraArgSlotOkP(eidx, alSym("gpr"))))) {
				panic(alCat("x64 entry extra-args overflow at slot ", alStr(eidx)))
			} else {
				return xaBeX64EntryParamSplit(
					alTail(params),
					alWrap((gidx + 1)),
					fidx,
					alWrap((eidx + 1)),
					locMap,
					vmap,
					liveM,
					target,
					regPairs,
					func() any { if (loc == nil) { return extras }; return alCons([]any{eidx, rk, loc}, extras) }(),
				)
			}
		}
	}
}

// Load overflow parameters (>6 GPR / >8 XMM) from gs:[512..] and clear gs:[200] extra-argc whenever
// any overflow slot exists, even if all overflow parameters are dead.
func xaBeX64LoadExtraParams(hasExtraP any, extras any, fr any, st any) any {
	if (!alTruthy(hasExtraP)) {
		return st
	} else {
		__th_1 := st
		__th_2 := xaBeX64LoadExtraParamsLoop(extras, fr, __th_1)
		return xaBeX64Emit([]any{150, 200, 0}, __th_2)
	}
}

// Emit per-slot loads from the thread-context extra-args buffer into allocated GPR/XMM/stack locations.
func xaBeX64LoadExtraParamsLoop(extras any, fr any, st any) any {
	if (extras == nil) {
		return st
	} else {
		it := alHead(extras)
		eidx := nth(0, it)
		rk := nth(1, it)
		_chk := func() any { if alTruthy(xaBeX64ExtraArgSlotOkP(eidx, rk)) { return nil }; return func() any { panic(alCat("x64 callee extra-args overflow at slot ", alStr(eidx))) }() }()
		xloc := xaBeX64ResolveLocTyped(nth(2, it), alEq(rk, alSym("simd")), fr)
		off := alWrap((512 + alWrap((8 * eidx))))
		st1 := func() any {
			if alEq(rk, alSym("simd")) {
				if alEq(alHead(xloc), alSym("xmm")) {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{70, 11, 0}, __th_1)
					return xaBeX64Emit([]any{97, alTail(xloc), 11, off}, __th_2)
				} else {
					tx := xaBeX64PickXmmTemp(nil)
					tmp0 := xaBeX64FrTmp0(fr)
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{98, 5, tmp0, tx}, __th_1)
					__th_3 := xaBeX64Emit([]any{70, 11, 0}, __th_2)
					__th_4 := xaBeX64Emit([]any{97, tx, 11, off}, __th_3)
					__th_5 := xaBeX64StoreXmm(xloc, tx, fr, __th_4)
					return xaBeX64Emit([]any{97, tx, 5, tmp0}, __th_5)
				}
			} else if alEq(rk, alSym("fp")) {
				if alEq(alHead(xloc), alSym("xmm")) {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{70, 11, off}, __th_1)
					return xaBeX64Emit([]any{79, alTail(xloc), 11}, __th_2)
				} else {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{70, 11, off}, __th_1)
					return xaBeX64StoreGpr(xloc, 11, __th_2)
				}
			} else if alEq(alHead(xloc), alSym("gpr")) {
				return xaBeX64Emit([]any{70, alTail(xloc), off}, st)
			} else {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{70, 11, off}, __th_1)
				return xaBeX64StoreGpr(xloc, 11, __th_2)
			}
		}()
		return xaBeX64LoadExtraParamsLoop(alTail(extras), fr, st1)
	}
}

// Build entry parallel-copy pairs capturing closure-self from r10 for live l.clo.self vregs.
func xaBeX64CloSelfPairs(vids any, locMap any, liveM any, acc any) any {
	if (vids == nil) {
		return reverse(acc)
	} else {
		vid := alHead(vids)
		liveP := alHas(liveM, vid)
		loc := func() any { if alTruthy(liveP) { return alGet(locMap, vid) }; return nil }()
		return xaBeX64CloSelfPairs(
			alTail(vids),
			locMap,
			liveM,
			func() any { if (loc == nil) { return acc }; return alCons(alCons(loc, "r10"), acc) }(),
		)
	}
}

// Resolve and emit cycle-free entry parameter and r10 closure-self copies plus overflow arg loads.
func xaBeX64EmitEntryParams(airFn any, raRes any, locMap any, vmap any, fr any, target any, cloSelfVids any, st any) any {
	params := xaAirFnParams(airFn)
	liveM := xaBeX64FrLiveM(fr)
	sp := xaBeX64EntryParamSplit(params, 0, 0, 0, locMap, vmap, liveM, target, nil, nil)
	cloPairs := xaBeX64CloSelfPairs(cloSelfVids, locMap, liveM, nil)
	regPairs := xaAppendFast(nth(0, sp), cloPairs)
	extras := nth(1, sp)
	hasExtraP := nth(2, sp)
	movs := func() any { if (regPairs == nil) { return nil }; return xaAirRaResolveParcopy(regPairs, "r11") }()
	if (pairp(movs) && alEq(alHead(movs), alSym("err"))) {
		panic(alCat("Entry parcopy error: ", nth(1, movs)))
	} else {
		st1 := xaBeX64EmitParcopyMovs(movs, fr, st)
		return xaBeX64LoadExtraParams(hasExtraP, extras, fr, st1)
	}
}

// Map immediate multipliers 3, 5, and 9 to LEA SIB scale shifts (1, 2, 3) for single-cycle multiply.
func xaBeX64MulLeaSc(imm any) any {
	if (imm == 3) {
		return 1
	} else if (imm == 5) {
		return 2
	} else if (imm == 9) {
		return 3
	} else {
		return 0
	}
}

// Count trailing zero bits of a positive integer to compute log2 for power-of-two shift lowering, or -1 if non-power-of-two.
func xaBeX64Pow2ShiftLoop(n any, sh any) any {
	if (n == 1) {
		return sh
	} else if ((n & 1) == 1) {
		return -1
	} else {
		return xaBeX64Pow2ShiftLoop(alShr(n, 1), alWrap((sh + 1)))
	}
}

// Return log2(imm) when `imm >= 2` is an exact power of two for shift strength reduction, or -1 otherwise.
func xaBeX64Pow2Shift(imm any) any {
	if ((imm >= 2) && ((imm & alWrap((imm - 1))) == 0)) {
		return xaBeX64Pow2ShiftLoop(imm, 0)
	} else {
		return -1
	}
}

// Return true if an AIR type string is a 64-bit GPR-wide value (`i64`, `val`, or `ptr`).
func xaBeX64W64P(dty any) any {
	return (alEqual(dty, "i64") || alEqual(dty, "val") || alEqual(dty, "ptr"))
}

// Helper for 2-operand ALU on GPRs (handles any combination of reg/mem/imm)
func xaBeX64EmitAluGpr(rrOp any, riOp any, dstXloc any, opA0 any, opB0 any, dty any, locMap any, vmap any, fr any, dataMap any, st any) any {
	commP := ((rrOp == 23) || (rrOp == 37) || (rrOp == 26) || (rrOp == 25) || (rrOp == 27))
	swapAb := alAnd(
		commP,
		func() any {
			return (alEq(xaAirVOpTag(opA0), alSym("imm-i")) && (!(alEq(xaAirVOpTag(opB0), alSym("imm-i")))))
		},
	)
	opA := func() any { if alTruthy(swapAb) { return opB0 }; return opA0 }()
	opB := func() any { if alTruthy(swapAb) { return opA0 }; return opB0 }()
	aVarP := alEq(xaAirVOpTag(opA), alSym("var"))
	bVarP := alEq(xaAirVOpTag(opB), alSym("var"))
	aXloc := func() any { if alTruthy(aVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) }; return nil }()
	bXloc := func() any { if alTruthy(bVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) }; return nil }()
	dg := xaBeX64OpGprId(dstXloc)
	ag := func() any { if alTruthy(aVarP) { return xaBeX64OpGprId(aXloc) }; return -1 }()
	bg := func() any { if alTruthy(bVarP) { return xaBeX64OpGprId(bXloc) }; return -1 }()
	bImmOk := alAnd(
		(!(riOp == nil)),
		func() any {
			return alAnd(
				alEq(xaAirVOpTag(opB), alSym("imm-i")),
				func() any {
					return xaBeX64I32Fits(xaAirVOpArg1(opB))
				},
			)
		},
	)
	if ((rrOp == 24) &&
		alEq(xaAirVOpTag(opA), alSym("imm-i")) &&
		alEqual(xaAirVOpArg1(opA), 0) &&
		alTruthy(bVarP)) {
		rD := func() any { if (dg >= 0) { return dg }; return 11 }()
		__th_1 := st
		__th_2 := xaBeX64LoadOpGpr(opB, rD, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeX64Emit([]any{61, rD}, __th_2)
		__th_4 := xaBeX64WrapRegWidth(rD, dty, true, __th_3)
		return xaBeX64StoreGpr(dstXloc, rD, __th_4)
	} else if alTruthy(bImmOk) {
		rD := func() any { if (dg >= 0) { return dg }; return 11 }()
		imm := xaAirVOpArg1(opB)
		w64P := xaBeX64W64P(dty)
		mulSc := func() any { if ((riOp == 77) && (ag >= 0) && (!((ag & 7) == 4))) { return xaBeX64MulLeaSc(imm) }; return 0 }()
		mulSh := func() any { if (riOp == 77) { return xaBeX64Pow2Shift(imm) }; return -1 }()
		st1 := func() any {
			if (alTruthy(w64P) && (imm == 0) && ((riOp == 11) || (riOp == 12) || (riOp == 32) || (riOp == 33))) {
				return xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, nil, dataMap, st)
			} else if (alTruthy(w64P) && (((riOp == 31) && (imm == -1)) || ((riOp == 77) && (imm == 1)))) {
				return xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, nil, dataMap, st)
			} else if ((imm == 0) && ((riOp == 77) || (riOp == 31))) {
				return xaBeX64Emit([]any{4, rD, 0}, st)
			} else if ((riOp == 77) && (imm == 2) && (ag >= 0) && (!(rD == ag)) && (!((ag & 7) == 4))) {
				return xaBeX64Emit([]any{148, rD, ag, ag, 0, 0}, st)
			} else if ((riOp == 77) && (mulSh > 0) && (mulSh < 64)) {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeX64Emit([]any{34, rD, mulSh}, __th_2)
			} else if (mulSc > 0) {
				return xaBeX64Emit([]any{148, rD, ag, ag, mulSc, 0}, st)
			} else if ((riOp == 11) && (ag >= 0) && (!(rD == ag))) {
				return xaBeX64Emit([]any{14, rD, ag, imm}, st)
			} else if ((riOp == 12) && (ag >= 0) && (!(rD == ag)) && alTruthy(xaBeX64I32Fits((0 - imm)))) {
				return xaBeX64Emit([]any{14, rD, ag, (0 - imm)}, st)
			} else {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeX64Emit(
					func() any { if (riOp == 77) { return []any{77, rD, rD, imm} }; return []any{riOp, rD, imm} }(),
					__th_2,
				)
			}
		}()
		__th_1 := st1
		__th_2 := xaBeX64WrapRegWidth(rD, dty, true, __th_1)
		return xaBeX64StoreGpr(dstXloc, rD, __th_2)
	} else if (dg >= 0) {
		addSwap := ((bg & 7) == 4)
		addBase := func() any { if alTruthy(addSwap) { return bg }; return ag }()
		addIdx := func() any { if alTruthy(addSwap) { return ag }; return bg }()
		canLea3 := ((rrOp == 23) && (ag >= 0) && (bg >= 0) && (!(dg == ag)) && (!((addIdx & 7) == 4)))
		if alTruthy(canLea3) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{148, dg, addBase, addIdx, 0, 0}, __th_1)
			return xaBeX64WrapRegWidth(dg, dty, true, __th_2)
		} else if (alTruthy(commP) && (bg == dg) && (!(ag == dg))) {
			st1 := func() any { if (ag >= 0) { return st }; return xaBeX64LoadOpGpr(opA, 11, locMap, vmap, fr, nil, dataMap, st) }()
			__th_1 := st1
			__th_2 := xaBeX64Emit([]any{rrOp, dg, func() any { if (ag >= 0) { return ag }; return 11 }()}, __th_1)
			return xaBeX64WrapRegWidth(dg, dty, true, __th_2)
		} else if ((bg == dg) && (!(alEqual(aXloc, bXloc)))) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{1, 11, bg}, __th_1)
			__th_3 := xaBeX64LoadOpGpr(opA, dg, locMap, vmap, fr, nil, dataMap, __th_2)
			__th_4 := xaBeX64Emit([]any{rrOp, dg, 11}, __th_3)
			return xaBeX64WrapRegWidth(dg, dty, true, __th_4)
		} else {
			st1 := xaBeX64LoadOpGpr(opA, dg, locMap, vmap, fr, nil, dataMap, st)
			if (bg >= 0) {
				__th_1 := st1
				__th_2 := xaBeX64Emit([]any{rrOp, dg, bg}, __th_1)
				return xaBeX64WrapRegWidth(dg, dty, true, __th_2)
			} else {
				__th_1 := st1
				__th_2 := xaBeX64LoadOpGpr(opB, 11, locMap, vmap, fr, nil, dataMap, __th_1)
				__th_3 := xaBeX64Emit([]any{rrOp, dg, 11}, __th_2)
				return xaBeX64WrapRegWidth(dg, dty, true, __th_3)
			}
		}
	} else if (bg >= 0) {
		addSwap := ((bg & 7) == 4)
		addBase := func() any { if alTruthy(addSwap) { return bg }; return ag }()
		addIdx := func() any { if alTruthy(addSwap) { return ag }; return bg }()
		canLea3 := ((rrOp == 23) && (ag >= 0) && (!((addIdx & 7) == 4)))
		st1 := func() any {
			if alTruthy(canLea3) {
				return xaBeX64Emit([]any{148, 11, addBase, addIdx, 0, 0}, st)
			} else {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(opA, 11, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeX64Emit([]any{rrOp, 11, bg}, __th_2)
			}
		}()
		__th_1 := st1
		__th_2 := xaBeX64WrapRegWidth(11, dty, true, __th_1)
		return xaBeX64StoreGpr(dstXloc, 11, __th_2)
	} else {
		t0 := xaBeX64PickGprTemp(func() any { if (ag >= 0) { return []any{ag} }; return nil }())
		tmp0 := xaBeX64FrTmp0(fr)
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{3, 5, tmp0, t0}, __th_1)
		__th_3 := xaBeX64LoadOpGpr(opA, t0, locMap, vmap, fr, nil, dataMap, __th_2)
		__th_4 := xaBeX64LoadOpGpr(opB, 11, locMap, vmap, fr, nil, dataMap, __th_3)
		__th_5 := xaBeX64Emit([]any{rrOp, t0, 11}, __th_4)
		__th_6 := xaBeX64WrapRegWidth(t0, dty, true, __th_5)
		__th_7 := xaBeX64StoreGpr(dstXloc, t0, __th_6)
		return xaBeX64Emit([]any{2, t0, 5, tmp0}, __th_7)
	}
}

// Emit ovf/carry arithmetic: sets res_dst and RFLAGS; optionally materializes flag_dst
func xaBeX64EmitAluOvfCore(rrOp any, cc any, dRes any, dFlag any, matFlagP any, opA any, opB any, locMap any, vmap any, fr any, dataMap any, st any) any {
	dg := xaBeX64OpGprId(dRes)
	fg := func() any { if alTruthy(matFlagP) { return xaBeX64OpGprId(dFlag) }; return 0 }()
	aVarP := alEq(xaAirVOpTag(opA), alSym("var"))
	bVarP := alEq(xaAirVOpTag(opB), alSym("var"))
	aXloc := func() any { if alTruthy(aVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) }; return nil }()
	bXloc := func() any { if alTruthy(bVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) }; return nil }()
	ag := func() any { if alTruthy(aVarP) { return xaBeX64OpGprId(aXloc) }; return -1 }()
	bg := func() any { if alTruthy(bVarP) { return xaBeX64OpGprId(bXloc) }; return -1 }()
	needT0 := alOr((dg < 0), func() any { return alAnd(matFlagP, func() any { return (fg < 0) }) })
	forb := func() any {
		f1 := func() any { if (dg >= 0) { return []any{dg} }; return nil }()
		f2 := func() any { if (alTruthy(matFlagP) && (fg >= 0)) { return alCons(fg, f1) }; return f1 }()
		f3 := func() any { if (ag >= 0) { return alCons(ag, f2) }; return f2 }()
		if (bg >= 0) {
			return alCons(bg, f3)
		} else {
			return f3
		}
	}()
	t0 := func() any { if alTruthy(needT0) { return xaBeX64PickGprTemp(forb) }; return -1 }()
	tmp0 := xaBeX64FrTmp0(fr)
	rRes := func() any { if (dg >= 0) { return dg }; return t0 }()
	rFlg := func() any { if (alTruthy(matFlagP) && (fg >= 0)) { return fg }; return t0 }()
	st0 := func() any { if alTruthy(needT0) { return xaBeX64Emit([]any{3, 5, tmp0, t0}, st) }; return st }()
	st1 := func() any {
		if ((bg == rRes) && (!(alEqual(aXloc, bXloc)))) {
			__th_1 := st0
			__th_2 := xaBeX64Emit([]any{1, 11, bg}, __th_1)
			__th_3 := xaBeX64LoadOpGpr(opA, rRes, locMap, vmap, fr, nil, dataMap, __th_2)
			return xaBeX64Emit([]any{rrOp, rRes, 11}, __th_3)
		} else {
			s1 := xaBeX64LoadOpGpr(opA, rRes, locMap, vmap, fr, nil, dataMap, st0)
			if (bg >= 0) {
				return xaBeX64Emit([]any{rrOp, rRes, bg}, s1)
			} else {
				__th_1 := s1
				__th_2 := xaBeX64LoadOpGpr(opB, 11, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeX64Emit([]any{rrOp, rRes, 11}, __th_2)
			}
		}
	}()
	st2 := func() any { if (dg < 0) { return xaBeX64StoreGpr(dRes, rRes, st1) }; return st1 }()
	st4 := func() any {
		if (!alTruthy(matFlagP)) {
			return st2
		} else {
			st3 := func() any {
				__th_1 := st2
				__th_2 := xaBeX64Emit([]any{140, cc, rFlg}, __th_1)
				return xaBeX64Emit([]any{141, rFlg}, __th_2)
			}()
			if (fg < 0) {
				return xaBeX64StoreGpr(dFlag, rFlg, st3)
			} else {
				return st3
			}
		}
	}()
	if alTruthy(needT0) {
		return xaBeX64Emit([]any{2, t0, 5, tmp0}, st4)
	} else {
		return st4
	}
}

// Emit overflow- or carry-checked arithmetic that materializes both result and b1 flag.
func xaBeX64EmitAluOvf(rrOp any, cc any, dRes any, dFlag any, opA any, opB any, locMap any, vmap any, fr any, dataMap any, st any) any {
	return xaBeX64EmitAluOvfCore(rrOp, cc, dRes, dFlag, true, opA, opB, locMap, vmap, fr, dataMap, st)
}

// Map zero-comparison condition codes to flag predicates valid after `test r, r` (identical ZF/SF/OF=0/CF=0 to `cmp r, 0`).
func xaBeX64Test0Cc(cc any) any {
	if (alEqual(cc, "e") || alEqual(cc, "ne") || alEqual(cc, "le") || alEqual(cc, "g")) {
		return cc
	} else if alEqual(cc, "l") {
		return "s"
	} else if alEqual(cc, "ge") {
		return "ns"
	} else if alEqual(cc, "a") {
		return "ne"
	} else if alEqual(cc, "be") {
		return "e"
	} else {
		return nil
	}
}

// Reverse an x86-64 condition code for swapped comparison operands (`a < b` -> `b > a`), or nil if unknown.
func xaBeX64SwapCc(cc any) any {
	if alEqual(cc, "e") {
		return "e"
	} else if alEqual(cc, "ne") {
		return "ne"
	} else if alEqual(cc, "l") {
		return "g"
	} else if alEqual(cc, "g") {
		return "l"
	} else if alEqual(cc, "le") {
		return "ge"
	} else if alEqual(cc, "ge") {
		return "le"
	} else if alEqual(cc, "b") {
		return "a"
	} else if alEqual(cc, "a") {
		return "b"
	} else if alEqual(cc, "be") {
		return "ae"
	} else if alEqual(cc, "ae") {
		return "be"
	} else {
		return nil
	}
}

// Emit integer comparison into RFLAGS without clobbering any vreg; returns (cons eff-cc st1)
func xaBeX64EmitCmpFlagsCc(cc0 any, forbid any, opA0 any, opB0 any, locMap any, vmap any, fr any, dataMap any, st any) any {
	swapCc := func() any {
		if ((!(cc0 == nil)) &&
			alEq(xaAirVOpTag(opA0), alSym("imm-i")) &&
			alTruthy(xaBeX64I32Fits(xaAirVOpArg1(opA0))) &&
			alEq(xaAirVOpTag(opB0), alSym("var"))) {
			return xaBeX64SwapCc(cc0)
		} else {
			return nil
		}
	}()
	cc := func() any { if (swapCc == nil) { return cc0 }; return swapCc }()
	opA := func() any { if (swapCc == nil) { return opA0 }; return opB0 }()
	opB := func() any { if (swapCc == nil) { return opB0 }; return opA0 }()
	aVarP := alEq(xaAirVOpTag(opA), alSym("var"))
	bVarP := alEq(xaAirVOpTag(opB), alSym("var"))
	aXloc := func() any { if alTruthy(aVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) }; return nil }()
	bXloc := func() any { if alTruthy(bVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) }; return nil }()
	ag := func() any { if alTruthy(aVarP) { return xaBeX64OpGprId(aXloc) }; return -1 }()
	bg := func() any { if alTruthy(bVarP) { return xaBeX64OpGprId(bXloc) }; return -1 }()
	bImmOk := alAnd(
		alEq(xaAirVOpTag(opB), alSym("imm-i")),
		func() any {
			return xaBeX64I32Fits(xaAirVOpArg1(opB))
		},
	)
	t0cc := func() any { if (alTruthy(bImmOk) && (xaAirVOpArg1(opB) == 0)) { return xaBeX64Test0Cc(cc) }; return nil }()
	if ((ag >= 0) && (!(t0cc == nil))) {
		return alCons(t0cc, xaBeX64Emit([]any{28, ag, ag}, st))
	} else if ((ag >= 0) && alTruthy(bImmOk)) {
		return alCons(cc, xaBeX64Emit([]any{10, ag, xaAirVOpArg1(opB)}, st))
	} else if ((ag >= 0) && (bg >= 0)) {
		return alCons(cc, xaBeX64Emit([]any{22, ag, bg}, st))
	} else if (ag >= 0) {
		return alCons(cc, func() any {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opB, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{22, ag, 11}, __th_2)
		}())
	} else if (!(t0cc == nil)) {
		return alCons(t0cc, func() any {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opA, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{28, 11, 11}, __th_2)
		}())
	} else if alTruthy(bImmOk) {
		return alCons(cc, func() any {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opA, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{10, 11, xaAirVOpArg1(opB)}, __th_2)
		}())
	} else if (bg >= 0) {
		return alCons(cc, func() any {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opA, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{22, 11, bg}, __th_2)
		}())
	} else {
		t0 := xaBeX64PickGprTemp(forbid)
		tmp0 := xaBeX64FrTmp0(fr)
		return alCons(cc, func() any {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{3, 5, tmp0, t0}, __th_1)
			__th_3 := xaBeX64LoadOpGpr(opA, t0, locMap, vmap, fr, nil, dataMap, __th_2)
			__th_4 := xaBeX64LoadOpGpr(opB, 11, locMap, vmap, fr, nil, dataMap, __th_3)
			__th_5 := xaBeX64Emit([]any{22, t0, 11}, __th_4)
			return xaBeX64Emit([]any{2, t0, 5, tmp0}, __th_5)
		}())
	}
}

// Emit an integer comparison into RFLAGS discarding any `test r, r` condition-code remapping.
func xaBeX64EmitCmpFlags(forbid any, opA any, opB any, locMap any, vmap any, fr any, dataMap any, st any) any {
	return alTail(xaBeX64EmitCmpFlagsCc(nil, forbid, opA, opB, locMap, vmap, fr, dataMap, st))
}

// Emit integer comparison -> 0/1 in d-xloc
func xaBeX64EmitCmpB1(cc any, dXloc any, opA any, opB any, locMap any, vmap any, fr any, dataMap any, st any) any {
	dg := xaBeX64OpGprId(dXloc)
	cres := xaBeX64EmitCmpFlagsCc(
		cc,
		func() any { if (dg >= 0) { return []any{dg} }; return nil }(),
		opA,
		opB,
		locMap,
		vmap,
		fr,
		dataMap,
		st,
	)
	effCc := alHead(cres)
	st1 := alTail(cres)
	if (dg >= 0) {
		__th_1 := st1
		__th_2 := xaBeX64Emit([]any{140, effCc, dg}, __th_1)
		return xaBeX64Emit([]any{141, dg}, __th_2)
	} else {
		__th_1 := st1
		__th_2 := xaBeX64Emit([]any{140, effCc, 11}, __th_1)
		__th_3 := xaBeX64Emit([]any{141, 11}, __th_2)
		return xaBeX64StoreGpr(dXloc, 11, __th_3)
	}
}

// Emit shifts (l.shl=34/57, l.shr=35/58, l.sar=36/67)
func xaBeX64EmitShift(riOp any, rclOp any, skind any, dty any, dstXloc any, opA any, opB any, locMap any, vmap any, fr any, dataMap any, st any) any {
	dg := xaBeX64OpGprId(dstXloc)
	isShr := alEqual(skind, "shr")
	isSar := alEqual(skind, "sar")
	if alEq(xaAirVOpTag(opB), alSym("imm-i")) {
		cnt := alMod(xaAirVOpArg1(opB), 64)
		rD := func() any { if (dg >= 0) { return dg }; return 11 }()
		w64P := xaBeX64W64P(dty)
		ag := func() any { if alEq(xaAirVOpTag(opA), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr)) }; return -1 }()
		if (alTruthy(w64P) && (cnt == 0)) {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64StoreGpr(dstXloc, rD, __th_2)
		} else if (alTruthy(w64P) &&
			(riOp == 34) &&
			(cnt == 1) &&
			(ag >= 0) &&
			(!(rD == ag)) &&
			(!((ag & 7) == 4))) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{148, rD, ag, ag, 0, 0}, __th_1)
			return xaBeX64StoreGpr(dstXloc, rD, __th_2)
		} else {
			s0 := xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, nil, dataMap, st)
			s1 := func() any {
				if alTruthy(isShr) {
					return xaBeX64WrapRegWidth(rD, dty, nil, s0)
				} else if alTruthy(isSar) {
					return xaBeX64WrapRegWidth(rD, dty, true, s0)
				} else {
					return s0
				}
			}()
			__th_1 := s1
			__th_2 := xaBeX64Emit([]any{riOp, rD, cnt}, __th_1)
			__th_3 := xaBeX64WrapRegWidth(rD, dty, true, __th_2)
			return xaBeX64StoreGpr(dstXloc, rD, __th_3)
		}
	} else {
		aVarP := alEq(xaAirVOpTag(opA), alSym("var"))
		aXloc := func() any { if alTruthy(aVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) }; return nil }()
		bXloc := xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr)
		ag := func() any { if alTruthy(aVarP) { return xaBeX64OpGprId(aXloc) }; return -1 }()
		bg := xaBeX64OpGprId(bXloc)
		if ((dg >= 0) && (!(dg == 1))) {
			st1 := func() any {
				if ((ag == 1) && (bg == dg)) {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{1, 11, dg}, __th_1)
					__th_3 := xaBeX64Emit([]any{1, dg, 1}, __th_2)
					return xaBeX64Emit([]any{1, 1, 11}, __th_3)
				} else if (ag == 1) {
					__th_1 := st
					__th_2 := xaBeX64LoadOpGpr(opA, dg, locMap, vmap, fr, nil, dataMap, __th_1)
					return xaBeX64LoadGpr(bXloc, 1, __th_2)
				} else {
					__th_1 := st
					__th_2 := xaBeX64LoadGpr(bXloc, 1, __th_1)
					return xaBeX64LoadOpGpr(opA, dg, locMap, vmap, fr, nil, dataMap, __th_2)
				}
			}()
			st1b := func() any {
				if alTruthy(isShr) {
					return xaBeX64WrapRegWidth(dg, dty, nil, st1)
				} else if alTruthy(isSar) {
					return xaBeX64WrapRegWidth(dg, dty, true, st1)
				} else {
					return st1
				}
			}()
			__th_1 := st1b
			__th_2 := xaBeX64Emit([]any{rclOp, dg}, __th_1)
			return xaBeX64WrapRegWidth(dg, dty, true, __th_2)
		} else {
			st1 := func() any {
				if (ag == 1) {
					__th_1 := st
					__th_2 := xaBeX64LoadOpGpr(opA, 11, locMap, vmap, fr, nil, dataMap, __th_1)
					return xaBeX64LoadGpr(bXloc, 1, __th_2)
				} else {
					__th_1 := st
					__th_2 := xaBeX64LoadGpr(bXloc, 1, __th_1)
					return xaBeX64LoadOpGpr(opA, 11, locMap, vmap, fr, nil, dataMap, __th_2)
				}
			}()
			st1b := func() any {
				if alTruthy(isShr) {
					return xaBeX64WrapRegWidth(11, dty, nil, st1)
				} else if alTruthy(isSar) {
					return xaBeX64WrapRegWidth(11, dty, true, st1)
				} else {
					return st1
				}
			}()
			st2 := func() any {
				__th_1 := st1b
				__th_2 := xaBeX64Emit([]any{rclOp, 11}, __th_1)
				return xaBeX64WrapRegWidth(11, dty, true, __th_2)
			}()
			return xaBeX64StoreGpr(dstXloc, 11, st2)
		}
	}
}

// Emit signed/unsigned div/rem (opstr: l.sdiv/l.udiv/l.srem/l.urem)
// Narrow and sign- or zero-extend a GPR to match sub-64-bit AIR integer widths (i8, i16, i32).
func xaBeX64WrapRegWidth(reg any, wty any, signedP any, st any) any {
	if alEqual(wty, "i8") {
		if alTruthy(signedP) {
			return xaBeX64Emit([]any{145, 8, reg, reg}, st)
		} else {
			return xaBeX64Emit([]any{31, reg, 255}, st)
		}
	} else if alEqual(wty, "i16") {
		if alTruthy(signedP) {
			return xaBeX64Emit([]any{145, 16, reg, reg}, st)
		} else {
			return xaBeX64Emit([]any{31, reg, 65535}, st)
		}
	} else if alEqual(wty, "i32") {
		if alTruthy(signedP) {
			return xaBeX64Emit([]any{145, 32, reg, reg}, st)
		} else {
			return xaBeX64Emit([]any{56, reg, reg}, st)
		}
	} else {
		return st
	}
}

// Lower signed/unsigned division and remainder with explicit zero-divisor trap (rt_div_zero)
// and signed INT64_MIN / -1 overflow guard so x86-64 idiv never raises #DE.
func xaBeX64EmitDivrem(opstr any, d0Ty any, dstXloc any, opA any, opB any, locMap any, vmap any, fr any, dataMap any, st any) any {
	signedP := (alEqual(opstr, "l.sdiv") || alEqual(opstr, "l.srem"))
	remP := (alEqual(opstr, "l.srem") || alEqual(opstr, "l.urem"))
	wty := alStr(d0Ty)
	lzR := xaBeX64NewLbl(".Ldivz_", st)
	ldivz := alHead(lzR)
	st1 := func() any {
		__th_1 := alTail(lzR)
		__th_2 := xaBeX64LoadOpGpr(opB, 11, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeX64LoadOpGpr(opA, 0, locMap, vmap, fr, nil, dataMap, __th_2)
		__th_4 := xaBeX64WrapRegWidth(11, wty, signedP, __th_3)
		__th_5 := xaBeX64WrapRegWidth(0, wty, signedP, __th_4)
		__th_6 := xaBeX64Emit([]any{28, 11, 11}, __th_5)
		__th_7 := xaBeX64Emit([]any{5, "e", ldivz}, __th_6)
		__th_8 := xaBeX64EmitCold([]any{0, ldivz}, __th_7)
		return xaBeX64EmitTrapCallCold("rt_div_zero", fr, __th_8)
	}()
	if alTruthy(signedP) {
		l1 := xaBeX64NewLbl(".Ldivok_", st1)
		lok := alHead(l1)
		l2 := xaBeX64NewLbl(".Ldivdn_", alTail(l1))
		ldn := alHead(l2)
		resR := func() any { if alTruthy(remP) { return 2 }; return 0 }()
		st2 := func() any {
			__th_1 := alTail(l2)
			__th_2 := xaBeX64Emit([]any{10, 11, -1}, __th_1)
			__th_3 := xaBeX64Emit([]any{5, "ne", lok}, __th_2)
			__th_4 := xaBeX64Emit([]any{4, 2, -9223372036854775808}, __th_3)
			__th_5 := xaBeX64Emit([]any{22, 0, 2}, __th_4)
			__th_6 := xaBeX64Emit([]any{5, "ne", lok}, __th_5)
			__th_7 := xaBeX64Emit(
				[]any{4, resR, func() any { if alTruthy(remP) { return 0 }; return -9223372036854775808 }()},
				__th_6,
			)
			__th_8 := xaBeX64Emit([]any{7, ldn}, __th_7)
			__th_9 := xaBeX64Emit([]any{0, lok}, __th_8)
			__th_10 := xaBeX64Emit([]any{52}, __th_9)
			__th_11 := xaBeX64Emit([]any{66, 11}, __th_10)
			__th_12 := xaBeX64Emit([]any{0, ldn}, __th_11)
			return xaBeX64WrapRegWidth(resR, wty, signedP, __th_12)
		}()
		return xaBeX64StoreGpr(dstXloc, resR, st2)
	} else {
		resR := func() any { if alTruthy(remP) { return 2 }; return 0 }()
		st2 := func() any {
			__th_1 := st1
			__th_2 := xaBeX64Emit([]any{27, 2, 2}, __th_1)
			__th_3 := xaBeX64Emit([]any{65, 11}, __th_2)
			return xaBeX64WrapRegWidth(resR, wty, true, __th_3)
		}()
		return xaBeX64StoreGpr(dstXloc, resR, st2)
	}
}

// Compute byte address (base + off) into `addr-reg`
func xaBeX64EmitAddrAdd(addrReg any, opBase any, opOff any, locMap any, vmap any, fr any, dataMap any, st any) any {
	bVarP := alEq(xaAirVOpTag(opBase), alSym("var"))
	bXloc := func() any { if alTruthy(bVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr) }; return nil }()
	bg := func() any { if alTruthy(bVarP) { return xaBeX64OpGprId(bXloc) }; return -1 }()
	offImmP := alAnd(
		alEq(xaAirVOpTag(opOff), alSym("imm-i")),
		func() any {
			return xaBeX64I32Fits(xaAirVOpArg1(opOff))
		},
	)
	if ((bg >= 0) && alTruthy(offImmP)) {
		imm := xaAirVOpArg1(opOff)
		if (imm == 0) {
			if (addrReg == bg) {
				return st
			} else {
				return xaBeX64Emit([]any{1, addrReg, bg}, st)
			}
		} else {
			return xaBeX64Emit([]any{14, addrReg, bg, imm}, st)
		}
	} else if alTruthy(offImmP) {
		imm := xaAirVOpArg1(opOff)
		if (imm == 0) {
			return xaBeX64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, nil, dataMap, st)
		} else {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{11, addrReg, imm}, __th_2)
		}
	} else {
		oVarP := alEq(xaAirVOpTag(opOff), alSym("var"))
		oXloc := func() any { if alTruthy(oVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr) }; return nil }()
		og := func() any { if alTruthy(oVarP) { return xaBeX64OpGprId(oXloc) }; return -1 }()
		if ((bg >= 0) && (og >= 0) && ((!((og & 7) == 4)) || (!((bg & 7) == 4)))) {
			swapBo := ((og & 7) == 4)
			lb := func() any { if alTruthy(swapBo) { return og }; return bg }()
			li := func() any { if alTruthy(swapBo) { return bg }; return og }()
			return xaBeX64Emit([]any{148, addrReg, lb, li, 0, 0}, st)
		} else if (alTruthy(oVarP) && (og >= 0) && (!(og == addrReg))) {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{23, addrReg, og}, __th_2)
		} else {
			t0 := xaBeX64PickGprTemp(func() any { if (bg >= 0) { return []any{addrReg, bg} }; return []any{addrReg} }())
			tmp2 := xaBeX64FrTmp2(fr)
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{3, 5, tmp2, t0}, __th_1)
			__th_3 := xaBeX64LoadOpGpr(opOff, t0, locMap, vmap, fr, nil, dataMap, __th_2)
			__th_4 := xaBeX64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, nil, dataMap, __th_3)
			__th_5 := xaBeX64Emit([]any{23, addrReg, t0}, __th_4)
			return xaBeX64Emit([]any{2, t0, 5, tmp2}, __th_5)
		}
	}
}

// Load width `ty` from `[base_reg + disp]` into `dst-xloc` (using `r11` or `t0` if needed)
func xaBeX64LoadFromMem(dstXloc any, ty any, baseReg any, disp any, fr any, st any) any {
	if alEqual(ty, "f64") {
		dx := xaBeX64OpXmmId(dstXloc)
		if (dx >= 0) {
			return xaBeX64Emit([]any{95, dx, baseReg, disp}, st)
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{2, 11, baseReg, disp}, __th_1)
			return xaBeX64StoreGpr(dstXloc, 11, __th_2)
		}
	} else if alEqual(ty, "f32") {
		dx := xaBeX64OpXmmId(dstXloc)
		if (dx >= 0) {
			return xaBeX64Emit([]any{114, dx, baseReg, disp}, st)
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{135, 11, baseReg, disp}, __th_1)
			return xaBeX64StoreGpr(dstXloc, 11, __th_2)
		}
	} else if alEqual(ty, "b1") {
		dg := xaBeX64OpGprId(dstXloc)
		if (dg >= 0) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{38, dg, baseReg, disp}, __th_1)
			__th_3 := xaBeX64Emit([]any{28, dg, dg}, __th_2)
			__th_4 := xaBeX64Emit([]any{140, "ne", dg}, __th_3)
			return xaBeX64Emit([]any{141, dg}, __th_4)
		} else {
			t0 := xaBeX64PickGprTemp(nil)
			tmp1 := xaBeX64FrTmp1(fr)
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_1)
			__th_3 := xaBeX64Emit([]any{38, t0, baseReg, disp}, __th_2)
			__th_4 := xaBeX64Emit([]any{28, t0, t0}, __th_3)
			__th_5 := xaBeX64Emit([]any{140, "ne", t0}, __th_4)
			__th_6 := xaBeX64Emit([]any{141, t0}, __th_5)
			__th_7 := xaBeX64StoreGpr(dstXloc, t0, __th_6)
			return xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_7)
		}
	} else if alEqual(ty, "i8") {
		dg := xaBeX64OpGprId(dstXloc)
		if (dg >= 0) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{38, dg, baseReg, disp}, __th_1)
			return xaBeX64WrapRegWidth(dg, "i8", true, __th_2)
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{38, 11, baseReg, disp}, __th_1)
			__th_3 := xaBeX64WrapRegWidth(11, "i8", true, __th_2)
			return xaBeX64StoreGpr(dstXloc, 11, __th_3)
		}
	} else if alEqual(ty, "i16") {
		dg := xaBeX64OpGprId(dstXloc)
		if (dg >= 0) {
			return xaBeX64Emit([]any{143, dg, baseReg, disp}, st)
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{143, 11, baseReg, disp}, __th_1)
			return xaBeX64StoreGpr(dstXloc, 11, __th_2)
		}
	} else if alEqual(ty, "i32") {
		dg := xaBeX64OpGprId(dstXloc)
		if (dg >= 0) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{135, dg, baseReg, disp}, __th_1)
			return xaBeX64WrapRegWidth(dg, "i32", true, __th_2)
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{135, 11, baseReg, disp}, __th_1)
			__th_3 := xaBeX64WrapRegWidth(11, "i32", true, __th_2)
			return xaBeX64StoreGpr(dstXloc, 11, __th_3)
		}
	} else {
		dg := xaBeX64OpGprId(dstXloc)
		if (dg >= 0) {
			return xaBeX64Emit([]any{2, dg, baseReg, disp}, st)
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{2, 11, baseReg, disp}, __th_1)
			return xaBeX64StoreGpr(dstXloc, 11, __th_2)
		}
	}
}

// Clean 16-bit load via movsx r64, word ptr [base+disp] (Op 143)
func xaBeX64LoadI16Safe(dstXloc any, baseReg any, disp any, fr any, st any) any {
	dg := xaBeX64OpGprId(dstXloc)
	if (dg >= 0) {
		return xaBeX64Emit([]any{143, dg, baseReg, disp}, st)
	} else if (!(baseReg == 11)) {
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{143, 11, baseReg, disp}, __th_1)
		return xaBeX64StoreGpr(dstXloc, 11, __th_2)
	} else {
		t0 := xaBeX64PickGprTemp([]any{baseReg})
		tmp1 := xaBeX64FrTmp1(fr)
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_1)
		__th_3 := xaBeX64Emit([]any{143, t0, baseReg, disp}, __th_2)
		__th_4 := xaBeX64StoreGpr(dstXloc, t0, __th_3)
		return xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_4)
	}
}

// Single-copy atomic 16-bit load via 8B-aligned qword read (for l.load.acq / l.load.sc / l.load.vol)
func xaBeX64LoadI16Atomic(dstXloc any, opBase any, opOff any, locMap any, vmap any, fr any, dataMap any, st any) any {
	dg := xaBeX64OpGprId(dstXloc)
	needSaveRcx := (!(dg == 1))
	t0 := func() any { if ((dg >= 0) && (!(dg == 1))) { return dg }; return xaBeX64PickGprTemp([]any{1}) }()
	needSaveT0 := (!(dg == t0))
	tmp1 := xaBeX64FrTmp1(fr)
	tmp3 := xaBeX64FrTmp3(fr)
	s0 := func() any { if alTruthy(needSaveRcx) { return xaBeX64Emit([]any{3, 5, tmp1, 1}, st) }; return st }()
	s1 := func() any { if alTruthy(needSaveT0) { return xaBeX64Emit([]any{3, 5, tmp3, t0}, s0) }; return s0 }()
	s2 := func() any {
		__th_1 := s1
		__th_2 := xaBeX64EmitAddrAdd(11, opBase, opOff, locMap, vmap, fr, dataMap, __th_1)
		__th_3 := xaBeX64Emit([]any{1, 1, 11}, __th_2)
		__th_4 := xaBeX64Emit([]any{31, 1, 7}, __th_3)
		__th_5 := xaBeX64Emit([]any{34, 1, 3}, __th_4)
		__th_6 := xaBeX64Emit([]any{31, 11, -8}, __th_5)
		__th_7 := xaBeX64Emit([]any{2, t0, 11, 0}, __th_6)
		__th_8 := xaBeX64Emit([]any{58, t0}, __th_7)
		__th_9 := xaBeX64Emit([]any{31, t0, 65535}, __th_8)
		return xaBeX64WrapRegWidth(t0, "i16", true, __th_9)
	}()
	s3 := func() any { if alTruthy(needSaveRcx) { return xaBeX64Emit([]any{2, 1, 5, tmp1}, s2) }; return s2 }()
	s4 := xaBeX64StoreGpr(dstXloc, t0, s3)
	if alTruthy(needSaveT0) {
		return xaBeX64Emit([]any{2, t0, 5, tmp3}, s4)
	} else {
		return s4
	}
}

// Lower l.load / l.load.imm / l.load.vol / l.load.acq / l.load.sc, dispatching base+disp32
// direct loads, computed addresses, and single-copy atomic 16-bit loads.
func xaBeX64EmitLoadEx(dstXloc any, args any, dty any, atomP any, zextP any, locMap any, vmap any, fr any, dataMap any, st any) any {
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	mty := alStr(func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return dty }())
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	opBase := nth(0, rem)
	opOff := nth(1, rem)
	bVarP := alEq(xaAirVOpTag(opBase), alSym("var"))
	bXloc := func() any { if alTruthy(bVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr) }; return nil }()
	bg := func() any { if alTruthy(bVarP) { return xaBeX64OpGprId(bXloc) }; return -1 }()
	offImmP := alAnd(
		alEq(xaAirVOpTag(opOff), alSym("imm-i")),
		func() any {
			return xaBeX64I32Fits(xaAirVOpArg1(opOff))
		},
	)
	oVarP := alEq(xaAirVOpTag(opOff), alSym("var"))
	og := func() any { if alTruthy(oVarP) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr)) }; return -1 }()
	dg := xaBeX64OpGprId(dstXloc)
	if (alTruthy(atomP) && alEqual(mty, "i16")) {
		return xaBeX64LoadI16Atomic(dstXloc, opBase, opOff, locMap, vmap, fr, dataMap, st)
	} else if ((bg >= 0) && alTruthy(offImmP)) {
		disp := xaAirVOpArg1(opOff)
		if (alTruthy(zextP) && alEqual(mty, "i8")) {
			rd := func() any { if (dg >= 0) { return dg }; return 11 }()
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{38, rd, bg, disp}, __th_1)
			return xaBeX64StoreGpr(dstXloc, rd, __th_2)
		} else if (alTruthy(zextP) && alEqual(mty, "i32")) {
			rd := func() any { if (dg >= 0) { return dg }; return 11 }()
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{135, rd, bg, disp}, __th_1)
			return xaBeX64StoreGpr(dstXloc, rd, __th_2)
		} else if alEqual(mty, "i16") {
			return xaBeX64LoadI16Safe(dstXloc, bg, disp, fr, st)
		} else {
			return xaBeX64LoadFromMem(dstXloc, mty, bg, disp, fr, st)
		}
	} else if ((alEqual(mty, "i8") || alEqual(mty, "b1")) &&
		(alTruthy(xaBeX64SibRegsOkP(bg, og)) || alTruthy(xaBeX64SibRegsOkP(og, bg)))) {
		swapBo := (!(alTruthy(xaBeX64SibRegsOkP(bg, og))))
		sb := func() any { if alTruthy(swapBo) { return og }; return bg }()
		si := func() any { if alTruthy(swapBo) { return bg }; return og }()
		rd := func() any { if (dg >= 0) { return dg }; return 11 }()
		if alEqual(mty, "b1") {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{40, rd, sb, si}, __th_1)
			__th_3 := xaBeX64Emit([]any{28, rd, rd}, __th_2)
			__th_4 := xaBeX64Emit([]any{140, "ne", rd}, __th_3)
			__th_5 := xaBeX64Emit([]any{141, rd}, __th_4)
			return xaBeX64StoreGpr(dstXloc, rd, __th_5)
		} else if alTruthy(zextP) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{40, rd, sb, si}, __th_1)
			return xaBeX64StoreGpr(dstXloc, rd, __th_2)
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{40, rd, sb, si}, __th_1)
			__th_3 := xaBeX64WrapRegWidth(rd, "i8", true, __th_2)
			return xaBeX64StoreGpr(dstXloc, rd, __th_3)
		}
	} else {
		useT0 := ((dg < 0) && (!(alEqual(mty, "f64"))) && (!(alEqual(mty, "f32"))))
		areg := func() any { if alTruthy(useT0) { return xaBeX64PickGprTemp(nil) }; return 11 }()
		tmp0 := xaBeX64FrTmp0(fr)
		disp := func() any { if alTruthy(offImmP) { return xaAirVOpArg1(opOff) }; return 0 }()
		st0 := func() any { if alTruthy(useT0) { return xaBeX64Emit([]any{3, 5, tmp0, areg}, st) }; return st }()
		st1 := func() any { if alTruthy(offImmP) { return xaBeX64LoadOpGpr(opBase, areg, locMap, vmap, fr, nil, dataMap, st0) }; return xaBeX64EmitAddrAdd(areg, opBase, opOff, locMap, vmap, fr, dataMap, st0) }()
		st2 := func() any {
			if (alTruthy(zextP) && alEqual(mty, "i8")) {
				rd := func() any { if (dg >= 0) { return dg }; return 11 }()
				__th_1 := st1
				__th_2 := xaBeX64Emit([]any{38, rd, areg, disp}, __th_1)
				return xaBeX64StoreGpr(dstXloc, rd, __th_2)
			} else if (alTruthy(zextP) && alEqual(mty, "i32")) {
				rd := func() any { if (dg >= 0) { return dg }; return 11 }()
				__th_1 := st1
				__th_2 := xaBeX64Emit([]any{135, rd, areg, disp}, __th_1)
				return xaBeX64StoreGpr(dstXloc, rd, __th_2)
			} else if alEqual(mty, "i16") {
				return xaBeX64LoadI16Safe(dstXloc, areg, disp, fr, st1)
			} else {
				return xaBeX64LoadFromMem(dstXloc, mty, areg, disp, fr, st1)
			}
		}()
		if alTruthy(useT0) {
			return xaBeX64Emit([]any{2, areg, 5, tmp0}, st2)
		} else {
			return st2
		}
	}
}

// Lower `l.load*` without forced zero-extension via `xa-be-x64-emit-load-ex`.
func xaBeX64EmitLoad(dstXloc any, args any, dty any, atomP any, locMap any, vmap any, fr any, dataMap any, st any) any {
	return xaBeX64EmitLoadEx(dstXloc, args, dty, atomP, nil, locMap, vmap, fr, dataMap, st)
}

// Emit a sequentially-consistent memory barrier via locked `xchg [rbp+tmp2], r11`.
func xaBeX64EmitScFence(fr any, st any) any {
	__th_1 := st
	__th_2 := xaBeX64Emit([]any{4, 11, 0}, __th_1)
	return xaBeX64Emit([]any{73, 5, xaBeX64FrTmp2(fr), 11}, __th_2)
}

// Emit a typed store (f64/f32/b1/i8/i16/i32/i64/val) to [base+disp], using xchg or a
// trailing SC fence when sequential consistency is required.
func xaBeX64StoreToMem(ty any, baseReg any, disp any, opVal any, scP any, locMap any, vmap any, fr any, dataMap any, st any) any {
	vVarP := alEq(xaAirVOpTag(opVal), alSym("var"))
	vXloc := func() any { if alTruthy(vVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr) }; return nil }()
	vg := func() any { if alTruthy(vVarP) { return xaBeX64OpGprId(vXloc) }; return -1 }()
	vx := func() any { if alTruthy(vVarP) { return xaBeX64OpXmmId(vXloc) }; return -1 }()
	st1 := func() any {
		if alEqual(ty, "f64") {
			if (vx >= 0) {
				return xaBeX64Emit([]any{96, baseReg, disp, vx}, st)
			} else {
				t0 := xaBeX64PickXmmTemp(nil)
				tmp1 := xaBeX64FrTmp1(fr)
				__th_1 := st
				__th_2 := xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5, tmp1, t0), __th_1)
				__th_3 := xaBeX64LoadOpXmm(opVal, t0, locMap, vmap, fr, dataMap, __th_2)
				__th_4 := xaBeX64Emit([]any{96, baseReg, disp, t0}, __th_3)
				return xaBeX64Emit(xaBeX64XmmRestIns(fr, t0, 5, tmp1), __th_4)
			}
		} else if alEqual(ty, "f32") {
			needCvt := ((!alTruthy(vVarP)) && (!(alEq(xaAirVOpTag(opVal), alSym("imm-i")))))
			if ((vx >= 0) && (!alTruthy(needCvt))) {
				return xaBeX64Emit([]any{115, baseReg, disp, vx}, st)
			} else {
				t0 := xaBeX64PickXmmTemp(nil)
				tmp1 := xaBeX64FrTmp1(fr)
				s0 := xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5, tmp1, t0), st)
				s1 := xaBeX64LoadOpXmm(opVal, t0, locMap, vmap, fr, dataMap, s0)
				s2 := func() any { if alTruthy(needCvt) { return xaBeX64Emit([]any{117, t0, t0}, s1) }; return s1 }()
				__th_1 := s2
				__th_2 := xaBeX64Emit([]any{115, baseReg, disp, t0}, __th_1)
				return xaBeX64Emit(xaBeX64XmmRestIns(fr, t0, 5, tmp1), __th_2)
			}
		} else if alEqual(ty, "b1") {
			if (!(baseReg == 11)) {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(opVal, 11, locMap, vmap, fr, nil, dataMap, __th_1)
				__th_3 := xaBeX64Emit([]any{28, 11, 11}, __th_2)
				__th_4 := xaBeX64Emit([]any{140, "ne", 11}, __th_3)
				__th_5 := xaBeX64Emit([]any{141, 11}, __th_4)
				return xaBeX64Emit([]any{39, baseReg, disp, 11}, __th_5)
			} else {
				t0 := xaBeX64PickGprTemp([]any{baseReg})
				tmp1 := xaBeX64FrTmp1(fr)
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_1)
				__th_3 := xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, nil, dataMap, __th_2)
				__th_4 := xaBeX64Emit([]any{28, t0, t0}, __th_3)
				__th_5 := xaBeX64Emit([]any{140, "ne", t0}, __th_4)
				__th_6 := xaBeX64Emit([]any{141, t0}, __th_5)
				__th_7 := xaBeX64Emit([]any{39, baseReg, disp, t0}, __th_6)
				return xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_7)
			}
		} else if alEqual(ty, "i8") {
			if (vg >= 0) {
				return xaBeX64Emit([]any{39, baseReg, disp, vg}, st)
			} else if (!(baseReg == 11)) {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(opVal, 11, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeX64Emit([]any{39, baseReg, disp, 11}, __th_2)
			} else {
				t0 := xaBeX64PickGprTemp([]any{baseReg})
				tmp1 := xaBeX64FrTmp1(fr)
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_1)
				__th_3 := xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, nil, dataMap, __th_2)
				__th_4 := xaBeX64Emit([]any{39, baseReg, disp, t0}, __th_3)
				return xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_4)
			}
		} else if alEqual(ty, "i16") {
			if (vg >= 0) {
				return xaBeX64Emit([]any{144, baseReg, disp, vg}, st)
			} else if (!(baseReg == 11)) {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(opVal, 11, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeX64Emit([]any{144, baseReg, disp, 11}, __th_2)
			} else {
				t0 := xaBeX64PickGprTemp([]any{baseReg})
				tmp1 := xaBeX64FrTmp1(fr)
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_1)
				__th_3 := xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, nil, dataMap, __th_2)
				__th_4 := xaBeX64Emit([]any{144, baseReg, disp, t0}, __th_3)
				return xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_4)
			}
		} else if alEqual(ty, "i32") {
			if (vg >= 0) {
				return xaBeX64Emit([]any{136, baseReg, disp, vg}, st)
			} else if (!(baseReg == 11)) {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(opVal, 11, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeX64Emit([]any{136, baseReg, disp, 11}, __th_2)
			} else {
				t0 := xaBeX64PickGprTemp([]any{baseReg})
				tmp1 := xaBeX64FrTmp1(fr)
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_1)
				__th_3 := xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, nil, dataMap, __th_2)
				__th_4 := xaBeX64Emit([]any{136, baseReg, disp, t0}, __th_3)
				return xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_4)
			}
		} else if alTruthy(scP) {
			if (!(baseReg == 11)) {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(opVal, 11, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeX64Emit([]any{73, baseReg, disp, 11}, __th_2)
			} else {
				t0 := xaBeX64PickGprTemp([]any{baseReg})
				tmp1 := xaBeX64FrTmp1(fr)
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_1)
				__th_3 := xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, nil, dataMap, __th_2)
				__th_4 := xaBeX64Emit([]any{73, baseReg, disp, t0}, __th_3)
				return xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_4)
			}
		} else {
			if (vg >= 0) {
				return xaBeX64Emit([]any{3, baseReg, disp, vg}, st)
			} else {
				imm32 := xaBeX64ConstI32IfOk(opVal, nil, dataMap)
				if (!(imm32 == nil)) {
					return xaBeX64Emit([]any{142, baseReg, disp, imm32}, st)
				} else if (!(baseReg == 11)) {
					__th_1 := st
					__th_2 := xaBeX64LoadOpGpr(opVal, 11, locMap, vmap, fr, nil, dataMap, __th_1)
					return xaBeX64Emit([]any{3, baseReg, disp, 11}, __th_2)
				} else {
					t0 := xaBeX64PickGprTemp([]any{baseReg})
					tmp1 := xaBeX64FrTmp1(fr)
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_1)
					__th_3 := xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, nil, dataMap, __th_2)
					__th_4 := xaBeX64Emit([]any{3, baseReg, disp, t0}, __th_3)
					return xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_4)
				}
			}
		}
	}()
	if (alTruthy(scP) &&
		(alEqual(ty, "b1") ||
			alEqual(ty, "i8") ||
			alEqual(ty, "i16") ||
			alEqual(ty, "i32") ||
			alEqual(ty, "f32") ||
			alEqual(ty, "f64"))) {
		return xaBeX64EmitScFence(fr, st1)
	} else {
		return st1
	}
}

// Lower l.store / l.store.rel / l.store.sc using direct [base+disp32] or an address temp.
func xaBeX64EmitStore(args any, scP any, locMap any, vmap any, fr any, dataMap any, st any) any {
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	opBase := nth(0, rem)
	opOff := nth(1, rem)
	opVal := nth(2, rem)
	mty := alStr(func() any {
		if alTruthy(hasTy) {
			return xaAirVOpArg1(alHead(args))
		} else if alEq(xaAirVOpTag(opVal), alSym("var")) {
			if (alGet(vmap, xaAirVOpArg1(opVal)) == nil) {
				return "i64"
			} else {
				return "val"
			}
		} else {
			return "i64"
		}
	}())
	bVarP := alEq(xaAirVOpTag(opBase), alSym("var"))
	bXloc := func() any { if alTruthy(bVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr) }; return nil }()
	bg := func() any { if alTruthy(bVarP) { return xaBeX64OpGprId(bXloc) }; return -1 }()
	offImmP := alAnd(
		alEq(xaAirVOpTag(opOff), alSym("imm-i")),
		func() any {
			return xaBeX64I32Fits(xaAirVOpArg1(opOff))
		},
	)
	oVarP := alEq(xaAirVOpTag(opOff), alSym("var"))
	og := func() any { if alTruthy(oVarP) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr)) }; return -1 }()
	vVarP := alEq(xaAirVOpTag(opVal), alSym("var"))
	vXloc := func() any { if alTruthy(vVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr) }; return nil }()
	vg := func() any { if alTruthy(vVarP) { return xaBeX64OpGprId(vXloc) }; return -1 }()
	if ((bg >= 0) && alTruthy(offImmP)) {
		return xaBeX64StoreToMem(mty, bg, xaAirVOpArg1(opOff), opVal, scP, locMap, vmap, fr, dataMap, st)
	} else if ((!alTruthy(scP)) &&
		alEqual(mty, "i8") &&
		(alTruthy(xaBeX64SibRegsOkP(bg, og)) || alTruthy(xaBeX64SibRegsOkP(og, bg)))) {
		swapBo := (!(alTruthy(xaBeX64SibRegsOkP(bg, og))))
		sb := func() any { if alTruthy(swapBo) { return og }; return bg }()
		si := func() any { if alTruthy(swapBo) { return bg }; return og }()
		if (vg >= 0) {
			return xaBeX64Emit([]any{41, sb, si, vg}, st)
		} else {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opVal, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{41, sb, si, 11}, __th_2)
		}
	} else if ((!alTruthy(scP)) &&
		(!(alEqual(mty, "b1"))) &&
		((vg >= 0) ||
			(alTruthy(xaBeX64W64P(mty)) && (!(xaBeX64ConstI32IfOk(opVal, nil, dataMap) == nil))))) {
		disp := func() any { if alTruthy(offImmP) { return xaAirVOpArg1(opOff) }; return 0 }()
		st1 := func() any { if alTruthy(offImmP) { return xaBeX64LoadOpGpr(opBase, 11, locMap, vmap, fr, nil, dataMap, st) }; return xaBeX64EmitAddrAdd(11, opBase, opOff, locMap, vmap, fr, dataMap, st) }()
		return xaBeX64StoreToMem(mty, 11, disp, opVal, nil, locMap, vmap, fr, dataMap, st1)
	} else {
		areg := xaBeX64PickGprTemp(func() any { if (vg >= 0) { return []any{vg} }; return nil }())
		tmp0 := xaBeX64FrTmp0(fr)
		disp := func() any { if alTruthy(offImmP) { return xaAirVOpArg1(opOff) }; return 0 }()
		st0 := xaBeX64Emit([]any{3, 5, tmp0, areg}, st)
		st1 := func() any { if alTruthy(offImmP) { return xaBeX64LoadOpGpr(opBase, areg, locMap, vmap, fr, nil, dataMap, st0) }; return xaBeX64EmitAddrAdd(areg, opBase, opOff, locMap, vmap, fr, dataMap, st0) }()
		__th_1 := st1
		__th_2 := xaBeX64StoreToMem(mty, areg, disp, opVal, scP, locMap, vmap, fr, dataMap, __th_1)
		return xaBeX64Emit([]any{2, areg, 5, tmp0}, __th_2)
	}
}

// Compute indexed byte address `base + idx * scale + disp` into areg without clobbering live vregs.
func xaBeX64EmitIdxAddrClean(areg any, opBase any, opIdx any, opSc any, opDisp any, locMap any, vmap any, fr any, dataMap any, st any) any {
	bVarP := alEq(xaAirVOpTag(opBase), alSym("var"))
	bg := func() any { if alTruthy(bVarP) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr)) }; return -1 }()
	scVarP := ((!(opSc == nil)) && alEq(xaAirVOpTag(opSc), alSym("var")))
	sg := func() any { if alTruthy(scVarP) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opSc), locMap, vmap, fr)) }; return -1 }()
	dispVarP := ((!(opDisp == nil)) && alEq(xaAirVOpTag(opDisp), alSym("var")))
	dg := func() any { if alTruthy(dispVarP) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opDisp), locMap, vmap, fr)) }; return -1 }()
	scImmP := ((!(opSc == nil)) && alEq(xaAirVOpTag(opSc), alSym("imm-i")))
	scVal := func() any {
		if (opSc == nil) {
			return 8
		} else if alTruthy(scImmP) {
			return xaAirVOpArg1(opSc)
		} else {
			return -1
		}
	}()
	dispImmOk := alOr(
		(opDisp == nil),
		func() any {
			return alAnd(
				alEq(xaAirVOpTag(opDisp), alSym("imm-i")),
				func() any {
					return xaBeX64I32Fits(xaAirVOpArg1(opDisp))
				},
			)
		},
	)
	dispVal := func() any {
		if (opDisp == nil) {
			return 0
		} else if alTruthy(dispImmOk) {
			return xaAirVOpArg1(opDisp)
		} else {
			return 0
		}
	}()
	forb0 := func() any { if (bg >= 0) { return []any{areg, bg} }; return []any{areg} }()
	forb1 := func() any { if (sg >= 0) { return alCons(sg, forb0) }; return forb0 }()
	forb := func() any { if (dg >= 0) { return alCons(dg, forb1) }; return forb1 }()
	t0 := xaBeX64PickGprTemp(forb)
	tmp1 := xaBeX64FrTmp1(fr)
	st0 := xaBeX64Emit([]any{3, 5, tmp1, t0}, st)
	st1 := xaBeX64LoadOpGpr(opIdx, t0, locMap, vmap, fr, nil, dataMap, st0)
	st2 := func() any {
		if (scVal == 1) {
			return st1
		} else if (scVal == 2) {
			return xaBeX64Emit([]any{34, t0, 1}, st1)
		} else if (scVal == 4) {
			return xaBeX64Emit([]any{34, t0, 2}, st1)
		} else if (scVal == 8) {
			return xaBeX64Emit([]any{34, t0, 3}, st1)
		} else if ((scVal >= 0) && alTruthy(xaBeX64I32Fits(scVal))) {
			return xaBeX64Emit([]any{77, t0, t0, scVal}, st1)
		} else {
			__th_1 := st1
			__th_2 := xaBeX64LoadOpGpr(opSc, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{37, t0, 11}, __th_2)
		}
	}()
	st3 := func() any {
		if ((!(opDisp == nil)) && (!alTruthy(dispImmOk))) {
			__th_1 := st2
			__th_2 := xaBeX64LoadOpGpr(opDisp, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{23, t0, 11}, __th_2)
		} else {
			return st2
		}
	}()
	st4 := func() any {
		__th_1 := st3
		__th_2 := xaBeX64LoadOpGpr(opBase, areg, locMap, vmap, fr, nil, dataMap, __th_1)
		return xaBeX64Emit([]any{23, areg, t0}, __th_2)
	}()
	st5 := func() any { if (alTruthy(dispImmOk) && (!(dispVal == 0))) { return xaBeX64Emit([]any{11, areg, dispVal}, st4) }; return st4 }()
	return xaBeX64Emit([]any{2, t0, 5, tmp1}, st5)
}

// Extract an optional disp32 displacement for x86-64 SIB addressing, or nil if dynamic/out-of-range.
func xaBeX64SibDispVal(opDisp any) any {
	if (opDisp == nil) {
		return 0
	} else if (alEq(xaAirVOpTag(opDisp), alSym("imm-i")) && alTruthy(xaBeX64I32Fits(xaAirVOpArg1(opDisp)))) {
		return xaAirVOpArg1(opDisp)
	} else {
		return nil
	}
}

// Extract an immediate index scale factor (default 8 when omitted), or -1 if dynamic.
func xaBeX64ImmScale(opSc any) any {
	if (opSc == nil) {
		return 8
	} else if alEq(xaAirVOpTag(opSc), alSym("imm-i")) {
		return xaAirVOpArg1(opSc)
	} else {
		return -1
	}
}

// Verify base/index GPRs are valid for direct x86-64 SIB encoding (rejecting r11 scratch and rsp/r12 index).
func xaBeX64SibRegsOkP(bg any, ig any) any {
	return ((bg >= 0) && (!(bg == 11)) && (ig >= 0) && (!(ig == 11)) && (!((ig & 7) == 4)))
}

// Lower indexed l.loadx using direct x86-64 SIB loads (scales 1/4/8) when legal, else clean address calc.
func xaBeX64EmitLoadxEx(dstXloc any, args any, dty any, zextP any, locMap any, vmap any, fr any, dataMap any, st any) any {
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	mty := alStr(func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return dty }())
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	opBase := nth(0, rem)
	opIdx := nth(1, rem)
	nrem := xaListLen(rem)
	opSc := func() any { if (nrem >= 3) { return nth(2, rem) }; return nil }()
	opDisp := func() any { if (nrem >= 4) { return nth(3, rem) }; return nil }()
	dg := xaBeX64OpGprId(dstXloc)
	bg := func() any { if alEq(xaAirVOpTag(opBase), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr)) }; return -1 }()
	ig := func() any { if alEq(xaAirVOpTag(opIdx), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opIdx), locMap, vmap, fr)) }; return -1 }()
	scVal := xaBeX64ImmScale(opSc)
	dispVal := xaBeX64SibDispVal(opDisp)
	sibBoth := xaBeX64SibRegsOkP(bg, ig)
	sibLoadIdx := ((!alTruthy(sibBoth)) && (bg >= 0) && (!(bg == 11)) && (ig < 0))
	sibLoadBase := ((!alTruthy(sibBoth)) && (bg < 0) && (ig >= 0) && (!(ig == 11)) && (!((ig & 7) == 4)))
	sibOk := alAnd(
		(!(dispVal == nil)),
		func() any {
			return alOr(sibBoth, func() any { return alOr(sibLoadIdx, func() any { return sibLoadBase }) })
		},
	)
	sibB := func() any { if alTruthy(sibLoadBase) { return 11 }; return bg }()
	sibI := func() any { if alTruthy(sibLoadIdx) { return 11 }; return ig }()
	if (alTruthy(sibOk) &&
		(scVal == 8) &&
		(alEqual(mty, "i64") || alEqual(mty, "val") || alEqual(mty, "ptr"))) {
		rd := func() any { if (dg >= 0) { return dg }; return 11 }()
		st0 := func() any {
			if alTruthy(sibLoadIdx) {
				return xaBeX64LoadOpGpr(opIdx, 11, locMap, vmap, fr, nil, dataMap, st)
			} else if alTruthy(sibLoadBase) {
				return xaBeX64LoadOpGpr(opBase, 11, locMap, vmap, fr, nil, dataMap, st)
			} else {
				return st
			}
		}()
		__th_1 := st0
		__th_2 := xaBeX64Emit(
			func() any { if (dispVal == 0) { return []any{44, rd, sibB, sibI} }; return []any{44, rd, sibB, sibI, dispVal} }(),
			__th_1,
		)
		return xaBeX64StoreGpr(dstXloc, rd, __th_2)
	} else if (alTruthy(sibOk) && (scVal == 4) && alEqual(mty, "i32")) {
		rd := func() any { if (dg >= 0) { return dg }; return 11 }()
		opc := func() any { if alTruthy(zextP) { return 42 }; return 120 }()
		st0 := func() any {
			if alTruthy(sibLoadIdx) {
				return xaBeX64LoadOpGpr(opIdx, 11, locMap, vmap, fr, nil, dataMap, st)
			} else if alTruthy(sibLoadBase) {
				return xaBeX64LoadOpGpr(opBase, 11, locMap, vmap, fr, nil, dataMap, st)
			} else {
				return st
			}
		}()
		__th_1 := st0
		__th_2 := xaBeX64Emit(
			func() any { if (dispVal == 0) { return []any{opc, rd, sibB, sibI} }; return []any{opc, rd, sibB, sibI, dispVal} }(),
			__th_1,
		)
		return xaBeX64StoreGpr(dstXloc, rd, __th_2)
	} else if (alTruthy(sibOk) && (scVal == 1) && alEqual(mty, "i8")) {
		rd := func() any { if (dg >= 0) { return dg }; return 11 }()
		st0 := func() any {
			if alTruthy(sibLoadIdx) {
				return xaBeX64LoadOpGpr(opIdx, 11, locMap, vmap, fr, nil, dataMap, st)
			} else if alTruthy(sibLoadBase) {
				return xaBeX64LoadOpGpr(opBase, 11, locMap, vmap, fr, nil, dataMap, st)
			} else {
				return st
			}
		}()
		if alTruthy(zextP) {
			__th_1 := st0
			__th_2 := xaBeX64Emit(
				func() any { if (dispVal == 0) { return []any{40, rd, sibB, sibI} }; return []any{40, rd, sibB, sibI, dispVal} }(),
				__th_1,
			)
			return xaBeX64StoreGpr(dstXloc, rd, __th_2)
		} else {
			__th_1 := st0
			__th_2 := xaBeX64Emit(
				func() any { if (dispVal == 0) { return []any{40, rd, sibB, sibI} }; return []any{40, rd, sibB, sibI, dispVal} }(),
				__th_1,
			)
			__th_3 := xaBeX64WrapRegWidth(rd, "i8", true, __th_2)
			return xaBeX64StoreGpr(dstXloc, rd, __th_3)
		}
	} else if (alTruthy(sibOk) && (scVal == 1) && alEqual(mty, "b1") && (dg >= 0)) {
		st0 := func() any {
			if alTruthy(sibLoadIdx) {
				return xaBeX64LoadOpGpr(opIdx, 11, locMap, vmap, fr, nil, dataMap, st)
			} else if alTruthy(sibLoadBase) {
				return xaBeX64LoadOpGpr(opBase, 11, locMap, vmap, fr, nil, dataMap, st)
			} else {
				return st
			}
		}()
		__th_1 := st0
		__th_2 := xaBeX64Emit(
			func() any { if (dispVal == 0) { return []any{40, dg, sibB, sibI} }; return []any{40, dg, sibB, sibI, dispVal} }(),
			__th_1,
		)
		__th_3 := xaBeX64Emit([]any{28, dg, dg}, __th_2)
		__th_4 := xaBeX64Emit([]any{140, "ne", dg}, __th_3)
		return xaBeX64Emit([]any{141, dg}, __th_4)
	} else {
		useT0 := ((dg < 0) && (!(alEqual(mty, "f64"))) && (!(alEqual(mty, "f32"))))
		areg := func() any { if alTruthy(useT0) { return xaBeX64PickGprTemp(nil) }; return 11 }()
		tmp0 := xaBeX64FrTmp0(fr)
		st0 := func() any { if alTruthy(useT0) { return xaBeX64Emit([]any{3, 5, tmp0, areg}, st) }; return st }()
		st1 := xaBeX64EmitIdxAddrClean(areg, opBase, opIdx, opSc, opDisp, locMap, vmap, fr, dataMap, st0)
		st2 := func() any {
			if (alTruthy(zextP) && alEqual(mty, "i8")) {
				rd := func() any { if (dg >= 0) { return dg }; return 11 }()
				__th_1 := st1
				__th_2 := xaBeX64Emit([]any{38, rd, areg, 0}, __th_1)
				return xaBeX64StoreGpr(dstXloc, rd, __th_2)
			} else if (alTruthy(zextP) && alEqual(mty, "i32")) {
				rd := func() any { if (dg >= 0) { return dg }; return 11 }()
				__th_1 := st1
				__th_2 := xaBeX64Emit([]any{135, rd, areg, 0}, __th_1)
				return xaBeX64StoreGpr(dstXloc, rd, __th_2)
			} else if alEqual(mty, "i16") {
				return xaBeX64LoadI16Safe(dstXloc, areg, 0, fr, st1)
			} else {
				return xaBeX64LoadFromMem(dstXloc, mty, areg, 0, fr, st1)
			}
		}()
		if alTruthy(useT0) {
			return xaBeX64Emit([]any{2, areg, 5, tmp0}, st2)
		} else {
			return st2
		}
	}
}

// Lower indexed `l.loadx` without forced zero-extension via `xa-be-x64-emit-loadx-ex`.
func xaBeX64EmitLoadx(dstXloc any, args any, dty any, locMap any, vmap any, fr any, dataMap any, st any) any {
	return xaBeX64EmitLoadxEx(dstXloc, args, dty, nil, locMap, vmap, fr, dataMap, st)
}

// Lower indexed l.storex using direct x86-64 SIB stores (scales 1/4/8) when legal, else clean address calc.
func xaBeX64EmitStorex(args any, valtbl any, locMap any, vmap any, fr any, dataMap any, st any) any {
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	opBase := nth(0, rem)
	opIdx := nth(1, rem)
	nrem := xaListLen(rem)
	opVal := alHead(reverse(rem))
	vty := xaAirVOpType(opVal, valtbl)
	mty := alStr(func() any {
		if alTruthy(hasTy) {
			return xaAirVOpArg1(alHead(args))
		} else if (!(vty == nil)) {
			return vty
		} else {
			return "i64"
		}
	}())
	opSc := func() any { if (nrem >= 4) { return nth(2, rem) }; return nil }()
	opDisp := func() any { if (nrem >= 5) { return nth(3, rem) }; return nil }()
	vVarP := alEq(xaAirVOpTag(opVal), alSym("var"))
	vXloc := func() any { if alTruthy(vVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr) }; return nil }()
	vg := func() any { if alTruthy(vVarP) { return xaBeX64OpGprId(vXloc) }; return -1 }()
	bg := func() any { if alEq(xaAirVOpTag(opBase), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr)) }; return -1 }()
	ig := func() any { if alEq(xaAirVOpTag(opIdx), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opIdx), locMap, vmap, fr)) }; return -1 }()
	scVal := xaBeX64ImmScale(opSc)
	dispVal := xaBeX64SibDispVal(opDisp)
	sibBoth := xaBeX64SibRegsOkP(bg, ig)
	sibLoadIdx := ((!alTruthy(sibBoth)) && (bg >= 0) && (!(bg == 11)) && (ig < 0) && (vg >= 0) && (!(vg == 11)))
	sibLoadBase := ((!alTruthy(sibBoth)) &&
		(bg < 0) &&
		(ig >= 0) &&
		(!(ig == 11)) &&
		(!((ig & 7) == 4)) &&
		(vg >= 0) &&
		(!(vg == 11)))
	sibOk := alAnd(
		(!(dispVal == nil)),
		func() any {
			return alOr(sibBoth, func() any { return alOr(sibLoadIdx, func() any { return sibLoadBase }) })
		},
	)
	sibOp := func() any {
		if (alTruthy(sibOk) &&
			(scVal == 8) &&
			(alEqual(mty, "i64") || alEqual(mty, "val") || alEqual(mty, "ptr"))) {
			return 45
		} else if (alTruthy(sibOk) && (scVal == 4) && alEqual(mty, "i32")) {
			return 43
		} else if (alTruthy(sibOk) && (scVal == 1) && alEqual(mty, "i8")) {
			return 41
		} else {
			return 0
		}
	}()
	if (sibOp > 0) {
		if alTruthy(sibLoadIdx) {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opIdx, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit(
				func() any { if (dispVal == 0) { return []any{sibOp, bg, 11, vg} }; return []any{sibOp, bg, 11, vg, dispVal} }(),
				__th_2,
			)
		} else if alTruthy(sibLoadBase) {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opBase, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit(
				func() any { if (dispVal == 0) { return []any{sibOp, 11, ig, vg} }; return []any{sibOp, 11, ig, vg, dispVal} }(),
				__th_2,
			)
		} else if (vg >= 0) {
			return xaBeX64Emit(
				func() any { if (dispVal == 0) { return []any{sibOp, bg, ig, vg} }; return []any{sibOp, bg, ig, vg, dispVal} }(),
				st,
			)
		} else {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opVal, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit(
				func() any { if (dispVal == 0) { return []any{sibOp, bg, ig, 11} }; return []any{sibOp, bg, ig, 11, dispVal} }(),
				__th_2,
			)
		}
	} else {
		areg := xaBeX64PickGprTemp(func() any { if (vg >= 0) { return []any{vg} }; return nil }())
		tmp0 := xaBeX64FrTmp0(fr)
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{3, 5, tmp0, areg}, __th_1)
		__th_3 := xaBeX64EmitIdxAddrClean(areg, opBase, opIdx, opSc, opDisp, locMap, vmap, fr, dataMap, __th_2)
		__th_4 := xaBeX64StoreToMem(mty, areg, 0, opVal, nil, locMap, vmap, fr, dataMap, __th_3)
		return xaBeX64Emit([]any{2, areg, 5, tmp0}, __th_4)
	}
}

// Lower l.store.wb: store the value, fast-skip fixnums/nil and nursery-only writes with no
// active arena, and call rt_rem_slot only for old-gen or arena-active heap pointer writes.
func xaBeX64EmitStoreWb(args any, locMap any, vmap any, fr any, dataMap any, st any) any {
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	opBase := nth(0, rem)
	opOff := nth(1, rem)
	opVal := nth(2, rem)
	vVarP := alEq(xaAirVOpTag(opVal), alSym("var"))
	vg := func() any { if alTruthy(vVarP) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr)) }; return -1 }()
	tmp0 := xaBeX64FrTmp0(fr)
	lskipR := xaBeX64NewLbl(".Lwbs_", st)
	lskip := alHead(lskipR)
	lcallR := xaBeX64NewLbl(".Lwbc_", alTail(lskipR))
	lcall := alHead(lcallR)
	st0 := alTail(lcallR)
	st1 := func() any {
		if (vg == 7) {
			__th_1 := st0
			__th_2 := xaBeX64Emit([]any{3, 5, tmp0, 7}, __th_1)
			__th_3 := xaBeX64EmitAddrAdd(7, opBase, opOff, locMap, vmap, fr, dataMap, __th_2)
			return xaBeX64Emit([]any{2, 6, 5, tmp0}, __th_3)
		} else {
			__th_1 := st0
			__th_2 := xaBeX64EmitAddrAdd(7, opBase, opOff, locMap, vmap, fr, dataMap, __th_1)
			return xaBeX64LoadOpGpr(opVal, 6, locMap, vmap, fr, nil, dataMap, __th_2)
		}
	}()
	__th_1 := st1
	__th_2 := xaBeX64Emit([]any{3, 7, 0, 6}, __th_1)
	__th_3 := xaBeX64Emit([]any{1, 0, 6}, __th_2)
	__th_4 := xaBeX64Emit([]any{31, 0, 7}, __th_3)
	__th_5 := xaBeX64Emit([]any{5, "e", lskip}, __th_4)
	__th_6 := xaBeX64Emit([]any{10, 0, 7}, __th_5)
	__th_7 := xaBeX64Emit([]any{5, "e", lskip}, __th_6)
	__th_8 := xaBeX64Emit([]any{70, 10, 16}, __th_7)
	__th_9 := xaBeX64Emit([]any{1, 11, 7}, __th_8)
	__th_10 := xaBeX64Emit([]any{24, 11, 10}, __th_9)
	__th_11 := xaBeX64Emit([]any{70, 10, 32}, __th_10)
	__th_12 := xaBeX64Emit([]any{22, 11, 10}, __th_11)
	__th_13 := xaBeX64Emit([]any{5, "ae", lcall}, __th_12)
	__th_14 := xaBeX64Emit([]any{70, 10, 65496}, __th_13)
	__th_15 := xaBeX64Emit([]any{28, 10, 10}, __th_14)
	__th_16 := xaBeX64Emit([]any{5, "ne", lcall}, __th_15)
	__th_17 := xaBeX64Emit([]any{0, lskip}, __th_16)
	__th_18 := xaBeX64EmitCold([]any{0, lcall}, __th_17)
	__th_19 := xaBeX64EmitCold([]any{9, "rt_rem_slot"}, __th_18)
	return xaBeX64EmitCold([]any{7, lskip}, __th_19)
}

// Indexes the RA cold-safepoint save plan by linear instruction position.
func xaBeX64SavePlanMap(plan any, m any) any {
	if (plan == nil) {
		return m
	} else {
		return xaBeX64SavePlanMap(alTail(plan), alPut(m, alHead(alHead(plan)), alTail(alHead(plan))))
	}
}

// Save pairs `((reg save-loc rk) ...)` the RA planned for the cold safepoint at linear position `ipos`, or nil.
func xaBeX64CspSaves(ctx any, ipos any) any {
	if (alLen(ctx) > 11) {
		return alGet(alAt(ctx, 11), ipos)
	} else {
		return nil
	}
}

// Highest raw save slot index in the pairs of one save-plan position, at least `mx`.
func xaBeX64PairsMaxRaw(pairs any, mx any) any {
	if (pairs == nil) {
		return mx
	} else if alTruthy(xaAirRaRawSlotP(nth(1, alHead(pairs)))) {
		return xaBeX64PairsMaxRaw(alTail(pairs), xaBeX64Max2(mx, nth(1, nth(1, alHead(pairs)))))
	} else {
		return xaBeX64PairsMaxRaw(alTail(pairs), mx)
	}
}

// Highest raw save slot index of a cold-safepoint save plan, at least `mx` (the frame must lay those slots out).
func xaBeX64PlanMaxRaw(plan any, mx any) any {
	if (plan == nil) {
		return mx
	} else {
		return xaBeX64PlanMaxRaw(alTail(plan), xaBeX64PairsMaxRaw(alTail(alHead(plan)), mx))
	}
}

// Emit, on the cold path before the slow call's argument setup, the stores of every register a cold safepoint must
// preserve into its save slot (GPRs by mov, FP values by movsd).
func xaBeX64EmitCspSavesCold(saves any, fr any, st any) any {
	if (saves == nil) {
		return st
	} else {
		sv := alHead(saves)
		rx := xaBeX64ResolveLoc(nth(0, sv), fr)
		sx := xaBeX64ResolveLoc(nth(1, sv), fr)
		return xaBeX64EmitCspSavesCold(
			alTail(saves),
			fr,
			xaBeX64EmitCold(
				func() any { if alEq(alHead(rx), alSym("xmm")) { return []any{96, 5, alTail(sx), alTail(rx)} }; return []any{3, 5, alTail(sx), alTail(rx)} }(),
				st,
			),
		)
	}
}

// Emit, on the cold path right after the slow call, the reloads of the saved registers; each GC save slot is then
// reset to nil so no stale root outlives the call.
func xaBeX64EmitCspRestoresCold(saves any, fr any, st any) any {
	if (saves == nil) {
		return st
	} else {
		sv := alHead(saves)
		rx := xaBeX64ResolveLoc(nth(0, sv), fr)
		sx := xaBeX64ResolveLoc(nth(1, sv), fr)
		st1 := xaBeX64EmitCold(
			func() any { if alEq(alHead(rx), alSym("xmm")) { return []any{95, alTail(rx), 5, alTail(sx)} }; return []any{2, alTail(rx), 5, alTail(sx)} }(),
			st,
		)
		return xaBeX64EmitCspRestoresCold(
			alTail(saves),
			fr,
			func() any { if alTruthy(xaAirRaGcSlotP(nth(1, sv))) { return xaBeX64EmitCold([]any{142, 5, alTail(sx), 7}, st1) }; return st1 }(),
		)
	}
}

// Store a newly allocated object's 64-bit header word at `[r-dst + 0]`, using an immediate store when it fits in i32.
func xaBeX64EmitAllocHdr(rDst any, hdr any, st any) any {
	if alTruthy(xaBeX64I32Fits(hdr)) {
		return xaBeX64Emit([]any{142, rDst, 0, hdr}, st)
	} else {
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{4, 11, hdr}, __th_1)
		return xaBeX64Emit([]any{3, rDst, 0, 11}, __th_2)
	}
}

// Emit fast bump-pointer allocation (r12/r13) for constant 8B-aligned sizes, supporting
// batched nursery checks (alloc-batch-total / alloc-batch-member) and cold rt_alloc fallback.
func xaBeX64EmitAllocConstFast(dstXloc any, n any, ntot any, hdr any, batchMemberP any, saves any, fr any, st any) any {
	dg := xaBeX64OpGprId(dstXloc)
	rDst := func() any { if (dg >= 0) { return dg }; return 0 }()
	if alTruthy(batchMemberP) {
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{1, rDst, 12}, __th_1)
		__th_3 := xaBeX64Emit([]any{11, 12, n}, __th_2)
		__th_4 := xaBeX64EmitAllocHdr(rDst, hdr, __th_3)
		return xaBeX64StoreGpr(dstXloc, rDst, __th_4)
	} else {
		lslowR := xaBeX64NewLbl(".Lalslow_", st)
		lslow := alHead(lslowR)
		ldoneR := xaBeX64NewLbl(".Laldon_", alTail(lslowR))
		ldone := alHead(ldoneR)
		st0 := alTail(ldoneR)
		st1 := func() any {
			__th_1 := st0
			__th_2 := xaBeX64Emit([]any{14, 11, 12, ntot}, __th_1)
			__th_3 := xaBeX64Emit([]any{22, 11, 13}, __th_2)
			__th_4 := xaBeX64Emit([]any{5, "a", lslow}, __th_3)
			__th_5 := xaBeX64Emit([]any{1, rDst, 12}, __th_4)
			return xaBeX64Emit(
				func() any { if (ntot == n) { return []any{1, 12, 11} }; return []any{11, 12, n} }(),
				__th_5,
			)
		}()
		st2 := func() any {
			__th_1 := st1
			__th_2 := xaBeX64EmitCold([]any{0, lslow}, __th_1)
			__th_3 := xaBeX64EmitCspSavesCold(saves, fr, __th_2)
			__th_4 := xaBeX64EmitCold([]any{4, 7, ntot}, __th_3)
			__th_5 := xaBeX64EmitCold([]any{9, "rt_alloc"}, __th_4)
			return xaBeX64EmitCspRestoresCold(saves, fr, __th_5)
		}()
		st3 := func() any { if (ntot > n) { return xaBeX64EmitCold([]any{14, 12, 0, n}, st2) }; return st2 }()
		st4 := func() any { if (rDst == 0) { return st3 }; return xaBeX64EmitCold([]any{1, rDst, 0}, st3) }()
		st5 := func() any {
			__th_1 := st4
			__th_2 := xaBeX64EmitCold([]any{7, ldone}, __th_1)
			__th_3 := xaBeX64Emit([]any{0, ldone}, __th_2)
			return xaBeX64EmitAllocHdr(rDst, hdr, __th_3)
		}()
		return xaBeX64StoreGpr(dstXloc, rDst, st5)
	}
}

// Lower l.alloc and l.alloc.fill: fast const bump path or dynamic size validation/alignment,
// cold rt_alloc slow path, fill loop, and conditional old-gen/arena write-barrier recording.
func xaBeX64EmitAlloc(dstXloc any, args any, attrs any, fillP any, valtbl any, locMap any, vmap any, fr any, dataMap any, saves any, st any) any {
	opSz := nth(0, args)
	opHdr := nth(1, args)
	szImmP := alAnd(
		alEq(xaAirVOpTag(opSz), alSym("imm-i")),
		func() any {
			return xaBeX64I32Fits(xaAirVOpArg1(opSz))
		},
	)
	immRawSz := func() any { if alTruthy(szImmP) { return xaAirVOpArg1(opSz) }; return 0 }()
	immOob := alAnd(szImmP, func() any { return ((immRawSz < 0) || (immRawSz > 536870912)) })
	immEffSz := func() any {
		if (alTruthy(szImmP) && (!alTruthy(immOob))) {
			a := xaBeX64AlignUp(immRawSz, 8)
			if (a < 8) {
				return 8
			} else {
				return a
			}
		} else {
			return 0
		}
	}()
	constFastP := alAnd(
		(!alTruthy(fillP)),
		func() any {
			return alAnd(
				szImmP,
				func() any {
					return ((!alTruthy(immOob)) &&
						(immRawSz > 0) &&
						(alMod(immRawSz, 8) == 0) &&
						alEq(xaAirVOpTag(opHdr), alSym("imm-i")))
				},
			)
		},
	)
	if alTruthy(constFastP) {
		batchMemberP := xaBeX64AttrFlagP(attrs, "alloc-batch-member")
		btH := xaAirVGetAttr(attrs, "alloc-batch-total")
		ntot := func() any { if ((!(btH == nil)) && numberp(alTail(btH)) && (alTail(btH) >= immEffSz) && (alTail(btH) <= 32768)) { return alTail(btH) }; return immEffSz }()
		return xaBeX64EmitAllocConstFast(
			dstXloc,
			immEffSz,
			ntot,
			xaAirVOpArg1(opHdr),
			batchMemberP,
			saves,
			fr,
			st,
		)
	} else {
		opFill := func() any { if alTruthy(fillP) { return nth(2, args) }; return nil }()
		valFillP := alAnd(
			fillP,
			func() any {
				return func() any {
					ft := xaAirVOpTag(opFill)
					if alEq(ft, alSym("var")) {
						fty := xaAirVOpType(opFill, valtbl)
						return ((fty == nil) || alEqual(alStr(fty), "val"))
					} else {
						return (alEq(ft, alSym("imm-nil")) ||
							alEq(ft, alSym("imm-t")) ||
							alEq(ft, alSym("imm-sym")) ||
							alEq(ft, alSym("imm-str")) ||
							alEq(ft, alSym("imm-data")) ||
							alEq(ft, alSym("imm-quote")))
					}
				}()
			},
		)
		lslowR := xaBeX64NewLbl(".Lalslow_", st)
		lslow := alHead(lslowR)
		ldoneR := xaBeX64NewLbl(".Laldon_", alTail(lslowR))
		ldone := alHead(ldoneR)
		st0 := alTail(ldoneR)
		tmp0 := xaBeX64FrTmp0(fr)
		tmp1 := xaBeX64FrTmp1(fr)
		tmp2 := xaBeX64FrTmp2(fr)
		tmp3 := xaBeX64FrTmp3(fr)
		fillStageOff := xaBeX64StageSlotOff(fr, 0)
		fillSlot := func() any { if alTruthy(valFillP) { return fillStageOff }; return tmp2 }()
		st1 := func() any {
			__th_1 := st0
			__th_2 := xaBeX64LoadOpGpr(opSz, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeX64Emit([]any{3, 5, tmp0, 11}, __th_2)
			__th_4 := xaBeX64LoadOpGpr(opHdr, 11, locMap, vmap, fr, nil, dataMap, __th_3)
			return xaBeX64Emit([]any{3, 5, tmp1, 11}, __th_4)
		}()
		st2a := func() any {
			if alTruthy(fillP) {
				__th_1 := st1
				__th_2 := xaBeX64LoadOpGpr(opFill, 11, locMap, vmap, fr, valFillP, dataMap, __th_1)
				return xaBeX64Emit([]any{3, 5, fillSlot, 11}, __th_2)
			} else {
				return st1
			}
		}()
		st2 := func() any {
			__th_1 := st2a
			__th_2 := xaBeX64Emit([]any{2, 0, 5, tmp0}, __th_1)
			return xaBeX64Emit([]any{2, 1, 5, tmp1}, __th_2)
		}()
		st3 := func() any {
			if alTruthy(immOob) {
				return xaBeX64Emit([]any{7, lslow}, st2)
			} else if alTruthy(szImmP) {
				__th_1 := st2
				__th_2 := xaBeX64Emit([]any{4, 11, immEffSz}, __th_1)
				__th_3 := xaBeX64Emit([]any{3, 5, tmp0, 11}, __th_2)
				return xaBeX64Emit([]any{14, 11, 12, immEffSz}, __th_3)
			} else {
				lnzR := xaBeX64NewLbl(".Laln0_", st2)
				lnz := alHead(lnzR)
				__th_1 := alTail(lnzR)
				__th_2 := xaBeX64Emit([]any{10, 0, 536870912}, __th_1)
				__th_3 := xaBeX64Emit([]any{5, "a", lslow}, __th_2)
				__th_4 := xaBeX64Emit([]any{10, 0, 0}, __th_3)
				__th_5 := xaBeX64Emit([]any{5, "g", lnz}, __th_4)
				__th_6 := xaBeX64Emit([]any{4, 0, 8}, __th_5)
				__th_7 := xaBeX64Emit([]any{0, lnz}, __th_6)
				__th_8 := xaBeX64Emit([]any{11, 0, 7}, __th_7)
				__th_9 := xaBeX64Emit([]any{31, 0, -8}, __th_8)
				__th_10 := xaBeX64Emit([]any{3, 5, tmp0, 0}, __th_9)
				__th_11 := xaBeX64Emit([]any{1, 11, 12}, __th_10)
				return xaBeX64Emit([]any{23, 11, 0}, __th_11)
			}
		}()
		st4 := func() any {
			if alTruthy(immOob) {
				return st3
			} else {
				__th_1 := st3
				__th_2 := xaBeX64Emit([]any{22, 11, 13}, __th_1)
				__th_3 := xaBeX64Emit([]any{5, "a", lslow}, __th_2)
				__th_4 := xaBeX64Emit([]any{1, 0, 12}, __th_3)
				__th_5 := xaBeX64Emit([]any{1, 12, 11}, __th_4)
				return xaBeX64Emit([]any{3, 0, 0, 1}, __th_5)
			}
		}()
		st5 := func() any {
			__th_1 := st4
			__th_2 := xaBeX64EmitCold([]any{0, lslow}, __th_1)
			__th_3 := xaBeX64EmitCspSavesCold(saves, fr, __th_2)
			__th_4 := xaBeX64EmitCold([]any{2, 7, 5, tmp0}, __th_3)
			__th_5 := xaBeX64EmitCold([]any{9, "rt_alloc"}, __th_4)
			__th_6 := xaBeX64EmitCspRestoresCold(saves, fr, __th_5)
			__th_7 := xaBeX64EmitCold([]any{2, 1, 5, tmp1}, __th_6)
			__th_8 := xaBeX64EmitCold([]any{3, 0, 0, 1}, __th_7)
			return xaBeX64EmitCold([]any{7, ldone}, __th_8)
		}()
		st6 := xaBeX64Emit([]any{0, ldone}, st5)
		if (!alTruthy(fillP)) {
			return xaBeX64StoreGpr(dstXloc, 0, st6)
		} else {
			lloopR := xaBeX64NewLbl(".Lalfill_", st6)
			lloop := alHead(lloopR)
			lfendR := xaBeX64NewLbl(".Lalfdn_", alTail(lloopR))
			lfend := alHead(lfendR)
			st7 := func() any {
				__th_1 := alTail(lfendR)
				__th_2 := xaBeX64Emit([]any{2, 1, 5, tmp0}, __th_1)
				__th_3 := xaBeX64Emit([]any{2, 2, 5, fillSlot}, __th_2)
				__th_4 := xaBeX64Emit([]any{14, 8, 0, 8}, __th_3)
				__th_5 := xaBeX64Emit([]any{1, 9, 0}, __th_4)
				__th_6 := xaBeX64Emit([]any{23, 9, 1}, __th_5)
				__th_7 := xaBeX64Emit([]any{0, lloop}, __th_6)
				__th_8 := xaBeX64Emit([]any{22, 8, 9}, __th_7)
				__th_9 := xaBeX64Emit([]any{5, "ae", lfend}, __th_8)
				__th_10 := xaBeX64Emit([]any{3, 8, 0, 2}, __th_9)
				__th_11 := xaBeX64Emit([]any{11, 8, 8}, __th_10)
				__th_12 := xaBeX64Emit([]any{7, lloop}, __th_11)
				return xaBeX64Emit([]any{0, lfend}, __th_12)
			}()
			if ((!alTruthy(valFillP)) ||
				(alEq(xaAirVOpTag(opHdr), alSym("imm-i")) &&
					(!(alTruthy(xaAirVHdrKindHasValP(alMod(xaAirVOpArg1(opHdr), 256))))))) {
				return xaBeX64StoreGpr(dstXloc, 0, st7)
			} else {
				lwbR := xaBeX64NewLbl(".Lalwb_", st7)
				lwb := alHead(lwbR)
				lwbnR := xaBeX64NewLbl(".Lalwbn_", alTail(lwbR))
				lwbn := alHead(lwbnR)
				lwbdnR := xaBeX64NewLbl(".Lalwbdn_", alTail(lwbnR))
				lwbdn := alHead(lwbdnR)
				lskipR := xaBeX64NewLbl(".Lalwbsk_", alTail(lwbdnR))
				lskip := alHead(lskipR)
				wbStart := func() any { if (alEq(xaAirVOpTag(opHdr), alSym("imm-i")) && (alMod(xaAirVOpArg1(opHdr), 256) == 104)) { return 16 }; return 8 }()
				st8 := func() any {
					__th_1 := alTail(lskipR)
					__th_2 := xaBeX64Emit([]any{1, 11, 2}, __th_1)
					__th_3 := xaBeX64Emit([]any{31, 11, 7}, __th_2)
					__th_4 := xaBeX64Emit([]any{5, "e", lskip}, __th_3)
					__th_5 := xaBeX64Emit([]any{10, 11, 7}, __th_4)
					__th_6 := xaBeX64Emit([]any{5, "e", lskip}, __th_5)
					__th_7 := xaBeX64Emit([]any{70, 8, 16}, __th_6)
					__th_8 := xaBeX64Emit([]any{1, 11, 0}, __th_7)
					__th_9 := xaBeX64Emit([]any{24, 11, 8}, __th_8)
					__th_10 := xaBeX64Emit([]any{70, 8, 32}, __th_9)
					__th_11 := xaBeX64Emit([]any{22, 11, 8}, __th_10)
					__th_12 := xaBeX64Emit([]any{5, "ae", lwb}, __th_11)
					__th_13 := xaBeX64Emit([]any{70, 11, 65496}, __th_12)
					__th_14 := xaBeX64Emit([]any{28, 11, 11}, __th_13)
					__th_15 := xaBeX64Emit([]any{5, "ne", lwb}, __th_14)
					__th_16 := xaBeX64Emit([]any{7, lskip}, __th_15)
					__th_17 := xaBeX64Emit([]any{0, lwb}, __th_16)
					__th_18 := xaBeX64Emit([]any{3, 5, tmp1, 0}, __th_17)
					__th_19 := xaBeX64Emit([]any{14, 8, 0, wbStart}, __th_18)
					__th_20 := xaBeX64Emit([]any{3, 5, tmp2, 8}, __th_19)
					__th_21 := xaBeX64Emit([]any{3, 5, tmp3, 9}, __th_20)
					__th_22 := xaBeX64Emit([]any{0, lwbn}, __th_21)
					__th_23 := xaBeX64Emit([]any{2, 8, 5, tmp2}, __th_22)
					__th_24 := xaBeX64Emit([]any{2, 9, 5, tmp3}, __th_23)
					__th_25 := xaBeX64Emit([]any{22, 8, 9}, __th_24)
					__th_26 := xaBeX64Emit([]any{5, "ae", lwbdn}, __th_25)
					__th_27 := xaBeX64Emit([]any{1, 7, 8}, __th_26)
					__th_28 := xaBeX64Emit([]any{2, 6, 5, fillStageOff}, __th_27)
					__th_29 := xaBeX64Emit([]any{9, "rt_rem_slot"}, __th_28)
					__th_30 := xaBeX64Emit([]any{2, 8, 5, tmp2}, __th_29)
					__th_31 := xaBeX64Emit([]any{11, 8, 8}, __th_30)
					__th_32 := xaBeX64Emit([]any{3, 5, tmp2, 8}, __th_31)
					__th_33 := xaBeX64Emit([]any{7, lwbn}, __th_32)
					__th_34 := xaBeX64Emit([]any{0, lwbdn}, __th_33)
					__th_35 := xaBeX64Emit([]any{2, 0, 5, tmp1}, __th_34)
					__th_36 := xaBeX64Emit([]any{0, lskip}, __th_35)
					__th_37 := xaBeX64Emit([]any{4, 11, 7}, __th_36)
					return xaBeX64Emit([]any{3, 5, fillStageOff, 11}, __th_37)
				}()
				return xaBeX64StoreGpr(dstXloc, 0, st8)
			}
		}
	}
}

// Populate a newly allocated closure's captured environment slots via rt_rem_slot write barriers.
func xaBeX64EmitFillCloEnv(envs any, idx any, fr any, st any) any {
	if (envs == nil) {
		return st
	} else {
		cloOff := xaBeX64StageSlotOff(fr, 0)
		envOff := xaBeX64StageSlotOff(fr, alWrap((idx + 1)))
		slotOff := alWrap((36 + alWrap((8 * idx))))
		return xaBeX64EmitFillCloEnv(
			alTail(envs),
			alWrap((idx + 1)),
			fr,
			func() any {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{2, 7, 5, cloOff}, __th_1)
				__th_3 := xaBeX64Emit([]any{14, 7, 7, slotOff}, __th_2)
				__th_4 := xaBeX64Emit([]any{2, 6, 5, envOff}, __th_3)
				return xaBeX64Emit([]any{9, "rt_rem_slot"}, __th_4)
			}(),
		)
	}
}

// Store argument operands sequentially into GC-rooted staging slots before a safepoint call.
func xaBeX64StageArgsLoop(args any, idx any, baseSlot any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if (args == nil) {
		return st
	} else {
		off := xaBeX64GcSlotOff(alWrap((baseSlot + idx)))
		return xaBeX64StageArgsLoop(
			alTail(args),
			alWrap((idx + 1)),
			baseSlot,
			locMap,
			vmap,
			fr,
			dataMap,
			xaBeX64MoveOpToXloc(alCons(alSym("mem"), off), alHead(args), locMap, vmap, fr, nil, dataMap, st),
		)
	}
}

// Stage arguments `a0..a{k-1}` in reverse GC-slot order so [argv_ptr + 8*j] is ascending!
func xaBeX64StageArgvLoop(args any, j any, argc any, fr any, locMap any, vmap any, dataMap any, st any) any {
	if (args == nil) {
		return st
	} else {
		off := xaBeX64GcSlotOff(alWrap((xaBeX64FrStageStart(fr) + alWrap((alWrap((argc - 1)) - j)))))
		return xaBeX64StageArgvLoop(
			alTail(args),
			alWrap((j + 1)),
			argc,
			fr,
			locMap,
			vmap,
			dataMap,
			xaBeX64MoveOpToXloc(alCons(alSym("mem"), off), alHead(args), locMap, vmap, fr, nil, dataMap, st),
		)
	}
}

// Overwrite used GC staging slots with tagged nil (7) after a call so dead pointers are not retained.
func xaBeX64ScrubStageSlots(cnt any, fr any, st any) any {
	if (cnt <= 0) {
		return st
	} else if (cnt == 1) {
		return xaBeX64Emit([]any{142, 5, xaBeX64StageSlotOff(fr, 0), 7}, st)
	} else {
		st1 := xaBeX64Emit([]any{4, 11, 7}, st)
		return xaBeX64ScrubStageSlotsLoop(0, cnt, fr, st1)
	}
}

// Tail-recursive loop storing tagged nil (r11=7) into each staged GC slot.
func xaBeX64ScrubStageSlotsLoop(idx any, cnt any, fr any, st any) any {
	if (idx >= cnt) {
		return st
	} else {
		off := xaBeX64StageSlotOff(fr, idx)
		return xaBeX64ScrubStageSlotsLoop(alWrap((idx + 1)), cnt, fr, xaBeX64Emit([]any{3, 5, off, 11}, st))
	}
}

// Lower h.clo.new: load static closure pointer (tag 4) when 0 captures, else stage captures,
// allocate via rt_alloc_clo, fill env slots with write barriers, and scrub staging slots.
func xaBeX64EmitCloNew(dstXloc any, args any, fnLblMap any, locMap any, vmap any, fr any, dataMap any, st any) any {
	fname := xaAirVCalleeName(args)
	envs := alTail(args)
	nenv := xaListLen(envs)
	if (nenv == 0) {
		clbl := xaBeX64CloLbl(fname, fnLblMap)
		if (clbl == nil) {
			panic(alCat("Unknown builtin closure: ", fname))
		} else {
			rD := func() any { if (xaBeX64OpGprId(dstXloc) >= 0) { return xaBeX64OpGprId(dstXloc) }; return 11 }()
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{15, rD, clbl}, __th_1)
			__th_3 := xaBeX64Emit([]any{11, rD, 4}, __th_2)
			return xaBeX64StoreGpr(dstXloc, rD, __th_3)
		}
	} else {
		flbl := xaBeX64FnLbl(fname, fnLblMap)
		fh := func() any { if (fnLblMap == nil) { return nil }; return alGet(fnLblMap, fname) }()
		arity := func() any { if (fh == nil) { return 0 }; return nth(2, fh) }()
		cloOff := xaBeX64StageSlotOff(fr, 0)
		st1 := xaBeX64StageArgsLoop(envs, 1, xaBeX64FrStageStart(fr), locMap, vmap, fr, dataMap, st)
		__th_1 := func() any {
			__th_1 := st1
			__th_2 := xaBeX64Emit([]any{15, 7, flbl}, __th_1)
			__th_3 := xaBeX64Emit([]any{4, 6, arity}, __th_2)
			__th_4 := xaBeX64Emit([]any{4, 2, nenv}, __th_3)
			__th_5 := xaBeX64Emit([]any{4, 1, 7}, __th_4)
			__th_6 := xaBeX64Emit([]any{9, "rt_alloc_clo"}, __th_5)
			return xaBeX64Emit([]any{3, 5, cloOff, 0}, __th_6)
		}()
		__th_2 := xaBeX64EmitFillCloEnv(envs, 0, fr, __th_1)
		__th_3 := xaBeX64LoadGpr(alCons(alSym("mem"), cloOff), 0, __th_2)
		__th_4 := xaBeX64ScrubStageSlots(alWrap((1 + nenv)), fr, __th_3)
		return xaBeX64StoreGpr(dstXloc, 0, __th_4)
	}
}

// Direct fixed-arg call setup (a0..a5 -> rdi..r9, xmm0..xmm7, overflow -> gs:[512..])
func xaBeX64SplitCallArgs(args any, gidx any, fidx any, eidx any, vmap any, valtbl any, locMap any, regPairs any, immRegs any, extras any) any {
	if (args == nil) {
		if (eidx > 1024) {
			panic(alCat("x64 call extra-args overflow: max 1024 qwords, got ", alStr(eidx)))
		} else {
			return []any{reverse(regPairs), reverse(immRegs), reverse(extras), eidx}
		}
	} else {
		op := alHead(args)
		tag := xaAirVOpTag(op)
		oty := xaAirVOpType(op, valtbl)
		rk := xaAirRaRepKind(xaAirRaNormRep(func() any { if (oty == nil) { return "val" }; return oty }()))
		fpOrSimd := (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd")))
		simdP := alEq(rk, alSym("simd"))
		targs := []any{"rdi", "rsi", "rdx", "rcx", "r8", "r9"}
		tfp := []any{"xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"}
		if alTruthy(fpOrSimd) {
			if (fidx < 8) {
				dstReg := nth(fidx, tfp)
				if alEq(tag, alSym("var")) {
					loc0 := alGet(locMap, alGet(vmap, xaAirVOpArg1(op)))
					loc := func() any { if (alTruthy(simdP) && alTruthy(xaAirRaRawSlotP(loc0))) { return []any{alSym("simd-slot"), nth(1, loc0)} }; return loc0 }()
					return xaBeX64SplitCallArgs(
						alTail(args),
						gidx,
						alWrap((fidx + 1)),
						eidx,
						vmap,
						valtbl,
						locMap,
						alCons(alCons(dstReg, loc), regPairs),
						immRegs,
						extras,
					)
				} else {
					return xaBeX64SplitCallArgs(
						alTail(args),
						gidx,
						alWrap((fidx + 1)),
						eidx,
						vmap,
						valtbl,
						locMap,
						regPairs,
						alCons(alCons(dstReg, op), immRegs),
						extras,
					)
				}
			} else if (!(alTruthy(xaBeX64ExtraArgSlotOkP(eidx, rk)))) {
				panic(alCat("x64 call extra-args overflow at slot ", alStr(eidx)))
			} else {
				return xaBeX64SplitCallArgs(
					alTail(args),
					gidx,
					alWrap((fidx + 1)),
					alWrap((eidx + func() any { if alTruthy(simdP) { return 2 }; return 1 }())),
					vmap,
					valtbl,
					locMap,
					regPairs,
					immRegs,
					alCons([]any{eidx, rk, op}, extras),
				)
			}
		} else if (gidx < 6) {
			dstReg := nth(gidx, targs)
			if alEq(tag, alSym("var")) {
				loc := alGet(locMap, alGet(vmap, xaAirVOpArg1(op)))
				return xaBeX64SplitCallArgs(
					alTail(args),
					alWrap((gidx + 1)),
					fidx,
					eidx,
					vmap,
					valtbl,
					locMap,
					alCons(alCons(dstReg, loc), regPairs),
					immRegs,
					extras,
				)
			} else {
				return xaBeX64SplitCallArgs(
					alTail(args),
					alWrap((gidx + 1)),
					fidx,
					eidx,
					vmap,
					valtbl,
					locMap,
					regPairs,
					alCons(alCons(dstReg, op), immRegs),
					extras,
				)
			}
		} else {
			if (!(alTruthy(xaBeX64ExtraArgSlotOkP(eidx, alSym("gpr"))))) {
				panic(alCat("x64 call extra-args overflow at slot ", alStr(eidx)))
			} else {
				return xaBeX64SplitCallArgs(
					alTail(args),
					alWrap((gidx + 1)),
					fidx,
					alWrap((eidx + 1)),
					vmap,
					valtbl,
					locMap,
					regPairs,
					immRegs,
					alCons([]any{eidx, alSym("gpr"), op}, extras),
				)
			}
		}
	}
}

// Spill >6 GPR / >8 XMM call arguments into gs:[512..] and publish the qword count in gs:[200].
func xaBeX64StoreExtraCallArgs(extras any, nQwords any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if (extras == nil) {
		return st
	} else {
		__th_1 := st
		__th_2 := xaBeX64StoreExtraCallArgsLoop(extras, 0, 0, locMap, vmap, fr, dataMap, __th_1)
		return xaBeX64Emit([]any{150, 200, nQwords}, __th_2)
	}
}

// Store each overflow call argument into its gs:[512 + 8*idx] slot without clobbering saved t0.
func xaBeX64StoreExtraCallArgsLoop(extras any, t0 any, tmp0 any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if (extras == nil) {
		return st
	} else {
		it := alHead(extras)
		eidx := nth(0, it)
		rk := nth(1, it)
		_chk := func() any { if alTruthy(xaBeX64ExtraArgSlotOkP(eidx, rk)) { return nil }; return func() any { panic(alCat("x64 call extra-args overflow at slot ", alStr(eidx))) }() }()
		op := nth(2, it)
		off := alWrap((512 + alWrap((8 * eidx))))
		st1 := func() any {
			if alEq(rk, alSym("simd")) {
				tx := xaBeX64PickXmmTemp(nil)
				tmp1 := xaBeX64FrTmp1(fr)
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{98, 5, tmp1, tx}, __th_1)
				__th_3 := xaBeX64LoadOpXmm(op, tx, locMap, vmap, fr, dataMap, __th_2)
				__th_4 := xaBeX64Emit([]any{70, 11, 0}, __th_3)
				__th_5 := xaBeX64Emit([]any{98, 11, off, tx}, __th_4)
				return xaBeX64Emit([]any{97, tx, 5, tmp1}, __th_5)
			} else if alEq(rk, alSym("fp")) {
				vVarP := alEq(xaAirVOpTag(op), alSym("var"))
				vxloc := func() any { if alTruthy(vVarP) { return xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr) }; return nil }()
				vx := func() any { if alTruthy(vVarP) { return xaBeX64OpXmmId(vxloc) }; return -1 }()
				if (vx >= 0) {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{80, 11, vx}, __th_1)
					return xaBeX64Emit([]any{71, off, 11}, __th_2)
				} else {
					__th_1 := st
					__th_2 := xaBeX64LoadOpGpr(op, 11, locMap, vmap, fr, nil, dataMap, __th_1)
					return xaBeX64Emit([]any{71, off, 11}, __th_2)
				}
			} else {
				vVarP := alEq(xaAirVOpTag(op), alSym("var"))
				vg := func() any { if alTruthy(vVarP) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr)) }; return -1 }()
				if (vg >= 0) {
					return xaBeX64Emit([]any{71, off, vg}, st)
				} else {
					imm32 := xaBeX64ConstI32IfOk(op, nil, dataMap)
					if (!(imm32 == nil)) {
						return xaBeX64Emit([]any{150, off, imm32}, st)
					} else {
						__th_1 := st
						__th_2 := xaBeX64LoadOpGpr(op, 11, locMap, vmap, fr, nil, dataMap, __th_1)
						return xaBeX64Emit([]any{71, off, 11}, __th_2)
					}
				}
			}
		}()
		return xaBeX64StoreExtraCallArgsLoop(alTail(extras), t0, tmp0, locMap, vmap, fr, dataMap, st1)
	}
}

// Materialize immediate GPR and XMM call arguments after register-to-register parcopies complete.
func xaBeX64LoadImmCallArgs(immRegs any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if (immRegs == nil) {
		return st
	} else {
		it := alHead(immRegs)
		rname := alHead(it)
		op := alTail(it)
		gid := xaBeX64GprId(rname)
		if (gid >= 0) {
			return xaBeX64LoadImmCallArgs(
				alTail(immRegs),
				locMap,
				vmap,
				fr,
				dataMap,
				xaBeX64LoadConstReg(op, gid, nil, dataMap, st),
			)
		} else {
			xid := xaBeX64XmmId(rname)
			return xaBeX64LoadImmCallArgs(
				alTail(immRegs),
				locMap,
				vmap,
				fr,
				dataMap,
				xaBeX64LoadOpXmm(op, xid, locMap, vmap, fr, dataMap, st),
			)
		}
	}
}

// Set up all arguments for a fixed-arity direct call: overflow args to gs:[512..],
// cycle-free register parcopy into rdi..r9 / xmm0..xmm7, then immediate loads.
func xaBeX64EmitFixedArgsSetup(args any, extraPairs any, valtbl any, locMap any, vmap any, fr any, dataMap any, st any) any {
	sp := xaBeX64SplitCallArgs(args, 0, 0, 0, vmap, valtbl, locMap, nil, nil, nil)
	regPairs := xaAppendFast(nth(0, sp), extraPairs)
	immRegs := nth(1, sp)
	extras := nth(2, sp)
	nQwords := nth(3, sp)
	st1 := xaBeX64StoreExtraCallArgs(extras, nQwords, locMap, vmap, fr, dataMap, st)
	movs := func() any { if (regPairs == nil) { return nil }; return xaAirRaResolveParcopy(regPairs, "r11") }()
	if (pairp(movs) && alEq(alHead(movs), alSym("err"))) {
		panic(alCat("Call parcopy error: ", nth(1, movs)))
	} else {
		__th_1 := st1
		__th_2 := xaBeX64EmitParcopyMovs(movs, fr, __th_1)
		return xaBeX64LoadImmCallArgs(immRegs, locMap, vmap, fr, dataMap, __th_2)
	}
}

// Receive 1 or multiple return values into dsts
// Map multi-value return index 0..3 to its x86-64 return GPR (rax, rdx, rcx, r8).
func xaBeX64MvRegForIdx(i any) any {
	__xar_case_k := i
	switch __xar_case_k {
	case 0:
		return "rax"
	case 1:
		return "rdx"
	case 2:
		return "rcx"
	case 3:
		return "r8"
	default:
		return nil
	}
}

// Fill live excess multi-value destination slots with tagged nil when a callee returned a single value.
func xaBeX64EmitRecvFillNilXlocs(xlocs any, lives any, st any) any {
	if ((xlocs == nil) || (lives == nil)) {
		return st
	} else {
		return xaBeX64EmitRecvFillNilXlocs(
			alTail(xlocs),
			alTail(lives),
			func() any { if alTruthy(alHead(lives)) { return xaBeX64StoreConstXloc(alHead(xlocs), []any{alSym("imm-nil")}, nil, nil, st) }; return st }(),
		)
	}
}

// Build parallel-copy pairs moving secondary return values (rdx, rcx, r8) into live destinations.
func xaBeX64MvBuildParcopy123(rawLocs any, lives any, idx any, acc any) any {
	if ((rawLocs == nil) || (lives == nil) || (idx >= 4)) {
		return reverse(acc)
	} else if alTruthy(alHead(lives)) {
		return xaBeX64MvBuildParcopy123(
			alTail(rawLocs),
			alTail(lives),
			alWrap((idx + 1)),
			alCons(alCons(alHead(rawLocs), xaBeX64MvRegForIdx(idx)), acc),
		)
	} else {
		return xaBeX64MvBuildParcopy123(alTail(rawLocs), alTail(lives), alWrap((idx + 1)), acc)
	}
}

// Bounds-check multi-value return index >=4 against the 4-qword thread-context mv-roots area (TC 232..263).
func xaBeX64MvOffOkP(idx any) any {
	return (alWrap((232 + alWrap((8 * alWrap((idx - 4)))))) < 264)
}

// Verify FP/SIMD return count fits within the 8 XMM return registers (xmm0..xmm7).
func xaBeX64FpRetCountOkP(n any) any {
	return (n <= 8)
}

// Receive multi-value return slots 4..7 from gs:[232..256], clamping missing values to nil via mv-count.
func xaBeX64EmitRecvMvExtra4plus(xlocs any, lives any, idx any, fr any, st any) any {
	if ((xlocs == nil) || (lives == nil)) {
		return st
	} else if (!alTruthy(xaBeX64MvOffOkP(idx))) {
		panic(alCat("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx ", alStr(idx)))
	} else if (!alTruthy(alHead(lives))) {
		return xaBeX64EmitRecvMvExtra4plus(alTail(xlocs), alTail(lives), alWrap((idx + 1)), fr, st)
	} else {
		xloc := alHead(xlocs)
		tmp1 := xaBeX64FrTmp1(fr)
		gsOff := alWrap((232 + alWrap((8 * alWrap((idx - 4))))))
		lnilR := xaBeX64NewLbl(".Lmv4n_", st)
		lnil := alHead(lnilR)
		ldoneR := xaBeX64NewLbl(".Lmv4d_", alTail(lnilR))
		ldone := alHead(ldoneR)
		st1 := func() any {
			__th_1 := alTail(ldoneR)
			__th_2 := xaBeX64Emit([]any{2, 11, 5, tmp1}, __th_1)
			__th_3 := xaBeX64Emit([]any{10, 11, idx}, __th_2)
			return xaBeX64Emit([]any{5, "le", lnil}, __th_3)
		}()
		st2 := func() any {
			if alEq(alHead(xloc), alSym("gpr")) {
				return xaBeX64Emit([]any{70, alTail(xloc), gsOff}, st1)
			} else {
				__th_1 := st1
				__th_2 := xaBeX64Emit([]any{70, 11, gsOff}, __th_1)
				return xaBeX64StoreGpr(xloc, 11, __th_2)
			}
		}()
		st3 := func() any {
			__th_1 := st2
			__th_2 := xaBeX64Emit([]any{7, ldone}, __th_1)
			__th_3 := xaBeX64Emit([]any{0, lnil}, __th_2)
			__th_4 := xaBeX64StoreConstXloc(xloc, []any{alSym("imm-nil")}, nil, nil, __th_3)
			return xaBeX64Emit([]any{0, ldone}, __th_4)
		}()
		return xaBeX64EmitRecvMvExtra4plus(alTail(xlocs), alTail(lives), alWrap((idx + 1)), fr, st3)
	}
}

// Advance past the first n elements of a list (used to slice return destinations 4+).
func xaBeX64DropFirstN(xs any, n any) any {
	if ((xs == nil) || (n <= 0)) {
		return xs
	} else {
		return xaBeX64DropFirstN(alTail(xs), alWrap((n - 1)))
	}
}

// Cycle-free multi-value GPR receiver (shared by call return & catch handler entry!):
// Expects raw RA locations (`ra-locs`), resolved x64 locations (`xlocs`), and `live-flags` (len >= 2).
func xaBeX64EmitMvGprRecvCore(raLocs any, xlocs any, liveFlags any, fr any, skipClearMarkerP any, st any) any {
	n := xaListLen(xlocs)
	lsngR := xaBeX64NewLbl(".Lmvsng_", st)
	lsng := alHead(lsngR)
	ldoneR := xaBeX64NewLbl(".Lmvdon_", alTail(lsngR))
	ldone := alHead(ldoneR)
	xloc0 := alHead(xlocs)
	live0 := alHead(liveFlags)
	tmp0 := xaBeX64FrTmp0(fr)
	tmp1 := xaBeX64FrTmp1(fr)
	pairs123 := xaBeX64MvBuildParcopy123(alTail(raLocs), alTail(liveFlags), 1, nil)
	movs123 := func() any { if (pairs123 == nil) { return nil }; return xaAirRaResolveParcopy(pairs123, "r11") }()
	st0 := alTail(ldoneR)
	st1 := func() any {
		__th_1 := st0
		__th_2 := xaBeX64Emit([]any{70, 11, 224}, __th_1)
		__th_3 := xaBeX64Emit([]any{22, 11, 4}, __th_2)
		__th_4 := xaBeX64Emit([]any{5, "ne", lsng}, __th_3)
		__th_5 := xaBeX64Emit([]any{3, 5, tmp0, 0}, __th_4)
		__th_6 := xaBeX64Emit([]any{70, 11, 216}, __th_5)
		__th_7 := xaBeX64Emit([]any{3, 5, tmp1, 11}, __th_6)
		__th_8 := xaBeX64Emit([]any{4, 0, 7}, __th_7)
		__th_9 := xaBeX64Emit([]any{10, 11, 1}, __th_8)
		return xaBeX64Emit([]any{76, "le", 2, 0}, __th_9)
	}()
	st2 := func() any {
		if (n >= 3) {
			__th_1 := st1
			__th_2 := xaBeX64Emit([]any{10, 11, 2}, __th_1)
			return xaBeX64Emit([]any{76, "le", 1, 0}, __th_2)
		} else {
			return st1
		}
	}()
	st3 := func() any {
		if (n >= 4) {
			__th_1 := st2
			__th_2 := xaBeX64Emit([]any{10, 11, 3}, __th_1)
			return xaBeX64Emit([]any{76, "le", 8, 0}, __th_2)
		} else {
			return st2
		}
	}()
	st4 := func() any { if (pairp(movs123) && alEq(alHead(movs123), alSym("err"))) { return func() any { panic(alCat("MV recv parcopy error: ", nth(1, movs123))) }() }; return xaBeX64EmitParcopyMovs(movs123, fr, st3) }()
	rest4 := xaBeX64DropFirstN(xlocs, 4)
	rest4L := xaBeX64DropFirstN(liveFlags, 4)
	st4b := xaBeX64EmitRecvMvExtra4plus(rest4, rest4L, 4, fr, st4)
	st4c := func() any {
		if alTruthy(live0) {
			__th_1 := st4b
			__th_2 := xaBeX64Emit([]any{2, 11, 5, tmp0}, __th_1)
			return xaBeX64StoreGpr(xloc0, 11, __th_2)
		} else {
			return st4b
		}
	}()
	st4d := func() any {
		__th_1 := st4c
		__th_2 := xaBeX64Emit([]any{7, ldone}, __th_1)
		return xaBeX64Emit([]any{0, lsng}, __th_2)
	}()
	st4e := func() any { if alTruthy(live0) { return xaBeX64StoreGpr(xloc0, 0, st4d) }; return st4d }()
	st5 := func() any {
		__th_1 := st4e
		__th_2 := xaBeX64EmitRecvFillNilXlocs(alTail(xlocs), alTail(liveFlags), __th_1)
		return xaBeX64Emit([]any{0, ldone}, __th_2)
	}()
	if alTruthy(skipClearMarkerP) {
		return st5
	} else {
		__th_1 := st5
		__th_2 := xaBeX64Emit([]any{4, 11, 0}, __th_1)
		return xaBeX64Emit([]any{71, 224, 11}, __th_2)
	}
}

// Check whether a named AIR vreg has a live RA interval (used to skip storing dead results).
func xaBeX64VnameLiveP(vname any, vmap any, liveM any) any {
	vid := alGet(vmap, vname)
	return ((!(vid == nil)) && alHas(liveM, vid))
}

// Partition call return destinations into GPR return lanes and xmm0..xmm7 FP/SIMD parcopy pairs.
func xaBeX64SplitRecvDsts(dsts any, locMap any, vmap any, fr any, fidx any, gprRa any, gprXl any, gprLive any, fpPairs any) any {
	if (dsts == nil) {
		return []any{reverse(gprRa), reverse(gprXl), reverse(gprLive), reverse(fpPairs)}
	} else {
		d := alHead(dsts)
		dname := xaAirVDstName(d)
		dty := xaAirVDstType(d)
		rk := xaAirRaRepKind(xaAirRaNormRep(dty))
		fpOrSimd := (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd")))
		vid := alGet(vmap, dname)
		liveP := alHas(xaBeX64FrLiveM(fr), vid)
		loc0 := alGet(locMap, vid)
		loc := func() any { if (alEq(rk, alSym("simd")) && alTruthy(xaAirRaRawSlotP(loc0))) { return []any{alSym("simd-slot"), nth(1, loc0)} }; return loc0 }()
		tfp := []any{"xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"}
		if alTruthy(fpOrSimd) {
			if (!(alTruthy(xaBeX64FpRetCountOkP(alWrap((fidx + 1)))))) {
				panic(alCat("x64 recv FP overflow: max 8 FP/SIMD return regs, got idx ", alStr(fidx)))
			} else {
				np := func() any { if alTruthy(liveP) { return alCons(alCons(loc, nth(fidx, tfp)), fpPairs) }; return fpPairs }()
				return xaBeX64SplitRecvDsts(
					alTail(dsts),
					locMap,
					vmap,
					fr,
					alWrap((fidx + 1)),
					gprRa,
					gprXl,
					gprLive,
					np,
				)
			}
		} else {
			return xaBeX64SplitRecvDsts(
				alTail(dsts),
				locMap,
				vmap,
				fr,
				fidx,
				alCons(loc, gprRa),
				alCons(xaBeX64ResolveLoc(loc, fr), gprXl),
				alCons(liveP, gprLive),
				fpPairs,
			)
		}
	}
}

// Lower single- or multi-value call return reception across both XMM and GPR/TC return lanes.
func xaBeX64EmitRecvResults(dsts any, locMap any, vmap any, fr any, st any) any {
	if (dsts == nil) {
		return st
	} else {
		sp := xaBeX64SplitRecvDsts(dsts, locMap, vmap, fr, 0, nil, nil, nil, nil)
		gprRa := nth(0, sp)
		gprXl := nth(1, sp)
		gprLive := nth(2, sp)
		fpPairs := nth(3, sp)
		fpMovs := func() any { if (fpPairs == nil) { return nil }; return xaAirRaResolveParcopy(fpPairs, "r11") }()
		st1 := func() any { if (pairp(fpMovs) && alEq(alHead(fpMovs), alSym("err"))) { return func() any { panic(alCat("Recv FP parcopy error: ", nth(1, fpMovs))) }() }; return xaBeX64EmitParcopyMovs(fpMovs, fr, st) }()
		ng := xaListLen(gprXl)
		if (ng == 0) {
			return st1
		} else if (ng == 1) {
			if alTruthy(alHead(gprLive)) {
				return xaBeX64StoreGpr(alHead(gprXl), 0, st1)
			} else {
				return st1
			}
		} else {
			return xaBeX64EmitMvGprRecvCore(gprRa, gprXl, gprLive, fr, nil, st1)
		}
	}
}

// True when no destination in `dsts` has a use (operand of any instruction, terminator or edge copy).
func xaBeX64DstsUnusedP(dsts any, useCntM any) any {
	if (dsts == nil) {
		return true
	} else if (!(alGet(useCntM, xaAirVDstName(alHead(dsts))) == nil)) {
		return nil
	} else {
		return xaBeX64DstsUnusedP(alTail(dsts), useCntM)
	}
}

// Destinations a call must receive: a multi-result call whose results after the first are never used receives only
// its first result (no MV-marker pre-clear, check or nil fill); `xa-be-x64-mv-post-clear` then clears the marker.
func xaBeX64MvLiveDsts(dsts any, useCntM any) any {
	if (pairp(dsts) && pairp(alTail(dsts)) && alTruthy(xaBeX64DstsUnusedP(alTail(dsts), useCntM))) {
		return []any{alHead(dsts)}
	} else {
		return dsts
	}
}

// After a call whose unused extra results were dropped, clear gs:[224] so no MV marker the callee published
// outlives the call site (the same final marker state as the full MV receive sequence).
func xaBeX64MvPostClear(dsts any, rdsts any, st any) any {
	if (xaListLen(dsts) > xaListLen(rdsts)) {
		return xaBeX64Emit([]any{150, 224, 0}, st)
	} else {
		return st
	}
}

// Receive an `mv-exact` call's results (xa-air-l-exact-mv-loop): rax/rdx/rcx/r8 by one parallel copy, 4..7 from
// gs:[232..256], no marker/count check or nil fill; then clear the marker as after any MV receive.
func xaBeX64EmitRecvExact(dsts any, locMap any, vmap any, fr any, st any) any {
	sp := xaBeX64SplitRecvDsts(dsts, locMap, vmap, fr, 0, nil, nil, nil, nil)
	gprRa := nth(0, sp)
	gprXl := nth(1, sp)
	gprLive := nth(2, sp)
	fpPairs := nth(3, sp)
	fpMovs := func() any { if (fpPairs == nil) { return nil }; return xaAirRaResolveParcopy(fpPairs, "r11") }()
	st1 := func() any { if (pairp(fpMovs) && alEq(alHead(fpMovs), alSym("err"))) { return func() any { panic(alCat("Recv FP parcopy error: ", nth(1, fpMovs))) }() }; return xaBeX64EmitParcopyMovs(fpMovs, fr, st) }()
	pairs := xaBeX64MvBuildParcopy123(gprRa, gprLive, 0, nil)
	movs := func() any { if (pairs == nil) { return nil }; return xaAirRaResolveParcopy(pairs, "r11") }()
	__th_1 := func() any { if (pairp(movs) && alEq(alHead(movs), alSym("err"))) { return func() any { panic(alCat("MV exact recv parcopy error: ", nth(1, movs))) }() }; return xaBeX64EmitParcopyMovs(movs, fr, st1) }()
	__th_2 := xaBeX64EmitRecvExact4plus(xaBeX64DropFirstN(gprXl, 4), xaBeX64DropFirstN(gprLive, 4), 4, __th_1)
	return xaBeX64Emit([]any{150, 224, 0}, __th_2)
}

// Load exact-MV results 4..7 from the thread-context mv-roots area gs:[232..256] into their live destinations.
func xaBeX64EmitRecvExact4plus(xlocs any, lives any, idx any, st any) any {
	if ((xlocs == nil) || (lives == nil)) {
		return st
	} else if (!alTruthy(xaBeX64MvOffOkP(idx))) {
		panic(alCat("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx ", alStr(idx)))
	} else if (!alTruthy(alHead(lives))) {
		return xaBeX64EmitRecvExact4plus(alTail(xlocs), alTail(lives), alWrap((idx + 1)), st)
	} else {
		xloc := alHead(xlocs)
		gsOff := alWrap((232 + alWrap((8 * alWrap((idx - 4))))))
		st1 := func() any {
			if alEq(alHead(xloc), alSym("gpr")) {
				return xaBeX64Emit([]any{70, alTail(xloc), gsOff}, st)
			} else {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{70, 11, gsOff}, __th_1)
				return xaBeX64StoreGpr(xloc, 11, __th_2)
			}
		}()
		return xaBeX64EmitRecvExact4plus(alTail(xlocs), alTail(lives), alWrap((idx + 1)), st1)
	}
}

// Return true when all closure-call arguments are GPR/val (eligible for the inline direct-call fast path).
func xaBeX64ArgsAllGprP(args any, valtbl any) any {
	if (args == nil) {
		return true
	} else {
		oty := xaAirVOpType(alHead(args), valtbl)
		rk := xaAirRaRepKind(xaAirRaNormRep(func() any { if (oty == nil) { return "val" }; return oty }()))
		if (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd"))) {
			return nil
		} else {
			return xaBeX64ArgsAllGprP(alTail(args), valtbl)
		}
	}
}

// Lower call.clo / h.mv.call: inline tag-4 + arity check with direct indirect call for <=6 GPR args,
// falling back to GC-staged argv + rt_call_clo for variadic, mismatched, or multi-value calls.
func xaBeX64EmitCallClo(dsts any, args any, locMap any, vmap any, fr any, valtbl any, dataMap any, st any) any {
	opClo := alHead(args)
	cargs := alTail(args)
	argc := xaListLen(cargs)
	if ((argc <= 6) && (xaListLen(dsts) <= 1) && alTruthy(xaBeX64ArgsAllGprP(cargs, valtbl))) {
		lslowR := xaBeX64NewLbl(".Lccslw_", st)
		lslow := alHead(lslowR)
		ldoneR := xaBeX64NewLbl(".Lccdn_", alTail(lslowR))
		ldone := alHead(ldoneR)
		st0 := alTail(ldoneR)
		st1 := func() any {
			__th_1 := st0
			__th_2 := xaBeX64LoadOpGpr(opClo, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeX64Emit([]any{31, 11, 7}, __th_2)
			__th_4 := xaBeX64Emit([]any{10, 11, 4}, __th_3)
			__th_5 := xaBeX64Emit([]any{5, "ne", lslow}, __th_4)
			__th_6 := xaBeX64LoadOpGpr(opClo, 11, locMap, vmap, fr, nil, dataMap, __th_5)
			__th_7 := xaBeX64Emit([]any{2, 11, 11, 12}, __th_6)
			__th_8 := xaBeX64Emit([]any{10, 11, argc}, __th_7)
			return xaBeX64Emit([]any{5, "ne", lslow}, __th_8)
		}()
		cloPair := func() any { if alEq(xaAirVOpTag(opClo), alSym("var")) { return []any{alCons("r10", alGet(locMap, alGet(vmap, xaAirVOpArg1(opClo))))} }; return nil }()
		st2 := xaBeX64EmitFixedArgsSetup(cargs, cloPair, valtbl, locMap, vmap, fr, dataMap, st1)
		st3 := func() any { if alEq(xaAirVOpTag(opClo), alSym("var")) { return st2 }; return xaBeX64LoadOpGpr(opClo, 10, locMap, vmap, fr, nil, dataMap, st2) }()
		st4 := func() any {
			__th_1 := st3
			__th_2 := xaBeX64Emit([]any{2, 11, 10, 4}, __th_1)
			__th_3 := xaBeX64Emit([]any{59, 11}, __th_2)
			return xaBeX64Emit([]any{0, ldone}, __th_3)
		}()
		st5a := xaBeX64StageArgvLoop(
			cargs,
			0,
			argc,
			fr,
			locMap,
			vmap,
			dataMap,
			[]any{alCons([]any{0, lslow}, nth(1, st4)), nth(0, st4), nth(2, st4)},
		)
		st5b := func() any {
			__th_1 := st5a
			__th_2 := xaBeX64LoadOpGpr(opClo, 7, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeX64Emit([]any{4, 6, argc}, __th_2)
			__th_4 := xaBeX64Emit(
				func() any { if (argc == 0) { return []any{4, 2, 0} }; return []any{14, 2, 5, xaBeX64StageArgvOff(fr, argc)} }(),
				__th_3,
			)
			__th_5 := xaBeX64Emit([]any{9, "rt_call_clo"}, __th_4)
			__th_6 := xaBeX64ScrubStageSlots(argc, fr, __th_5)
			return xaBeX64Emit([]any{7, ldone}, __th_6)
		}()
		st5 := []any{nth(1, st5b), nth(0, st5b), nth(2, st5b)}
		return xaBeX64EmitRecvResults(dsts, locMap, vmap, fr, st5)
	} else {
		st0 := func() any { if (xaListLen(dsts) > 1) { return xaBeX64Emit([]any{150, 224, 0}, st) }; return st }()
		st1 := xaBeX64StageArgvLoop(cargs, 0, argc, fr, locMap, vmap, dataMap, st0)
		st2 := xaBeX64LoadOpGpr(opClo, 7, locMap, vmap, fr, nil, dataMap, st1)
		__th_1 := func() any {
			__th_1 := st2
			__th_2 := xaBeX64Emit([]any{4, 6, argc}, __th_1)
			__th_3 := xaBeX64Emit(
				func() any { if (argc == 0) { return []any{4, 2, 0} }; return []any{14, 2, 5, xaBeX64StageArgvOff(fr, argc)} }(),
				__th_2,
			)
			return xaBeX64Emit([]any{9, "rt_call_clo"}, __th_3)
		}()
		__th_2 := xaBeX64ScrubStageSlots(argc, fr, __th_1)
		return xaBeX64EmitRecvResults(dsts, locMap, vmap, fr, __th_2)
	}
}

// Lower call.rt using either GC-staged (argc, argv) for variadic runtime entries or fixed SysV setup.
func xaBeX64EmitCallRt(dsts any, args any, locMap any, vmap any, fr any, valtbl any, dataMap any, st any) any {
	rtName := xaAirVCalleeName(args)
	cargs := alTail(args)
	varP := xaBeX64RtVariadicP(rtName)
	st0 := func() any { if (xaListLen(dsts) > 1) { return xaBeX64Emit([]any{150, 224, 0}, st) }; return st }()
	if alTruthy(varP) {
		argc := xaListLen(cargs)
		st1 := xaBeX64StageArgvLoop(cargs, 0, argc, fr, locMap, vmap, dataMap, st0)
		__th_1 := func() any {
			__th_1 := st1
			__th_2 := xaBeX64Emit([]any{4, 7, argc}, __th_1)
			__th_3 := xaBeX64Emit(
				func() any { if (argc == 0) { return []any{4, 6, 0} }; return []any{14, 6, 5, xaBeX64StageArgvOff(fr, argc)} }(),
				__th_2,
			)
			return xaBeX64Emit([]any{9, rtName}, __th_3)
		}()
		__th_2 := xaBeX64ScrubStageSlots(argc, fr, __th_1)
		return xaBeX64EmitRecvResults(dsts, locMap, vmap, fr, __th_2)
	} else {
		st1 := func() any {
			__th_1 := st0
			__th_2 := xaBeX64EmitFixedArgsSetup(cargs, nil, valtbl, locMap, vmap, fr, dataMap, __th_1)
			return xaBeX64Emit([]any{9, rtName}, __th_2)
		}()
		return xaBeX64EmitRecvResults(dsts, locMap, vmap, fr, st1)
	}
}

// Write tagged nil into RA-scheduled dead GC slots before arena exit so stale arena pointers are not evacuated.
func xaBeX64EmitScrubList(locs any, fr any, st any) any {
	if (locs == nil) {
		return st
	} else {
		xloc := xaBeX64ResolveLoc(alHead(locs), fr)
		return xaBeX64EmitScrubList(
			alTail(locs),
			fr,
			xaBeX64StoreConstXloc(xloc, []any{alSym("imm-nil")}, nil, nil, st),
		)
	}
}

// Look up the list of GC locations to scrub at a given arena-exit instruction position.
func xaBeX64FindScrubLocs(aePos any, plan any) any {
	if (plan == nil) {
		return nil
	} else if (nth(0, alHead(plan)) == aePos) {
		return nth(1, alHead(plan))
	} else {
		return xaBeX64FindScrubLocs(aePos, alTail(plan))
	}
}

// Copy evacuated multi-value results out of GC staging slots into h.arena.exit destinations.
func xaBeX64MoveStageToDsts(dsts any, idx any, argc any, fr any, locMap any, vmap any, st any) any {
	if (dsts == nil) {
		return st
	} else {
		d := alHead(dsts)
		xloc := xaBeX64VregLoc(xaAirVDstName(d), locMap, vmap, fr)
		st1 := func() any { if (idx < argc) { return xaBeX64MovXloc(xloc, alCons(alSym("mem"), xaBeX64StageSlotOff(fr, idx)), fr, st) }; return xaBeX64StoreConstXloc(xloc, []any{alSym("imm-nil")}, nil, nil, st) }()
		return xaBeX64MoveStageToDsts(alTail(dsts), alWrap((idx + 1)), argc, fr, locMap, vmap, st1)
	}
}

// Lower h.arena.exit: scrub dead arena refs and call rt_arena_exit (single) or stage + rt_arena_exit_mv (multi).
func xaBeX64EmitArenaExit(dsts any, args any, ipos any, raRes any, locMap any, vmap any, fr any, dataMap any, st any) any {
	nd := xaListLen(dsts)
	slocs := xaBeX64FindScrubLocs(ipos, xaAirRaResScrubPlan(raRes))
	if (nd <= 1) {
		st1 := func() any { if pairp(args) { return xaBeX64LoadOpGpr(alHead(args), 7, locMap, vmap, fr, nil, dataMap, st) }; return xaBeX64Emit([]any{4, 7, 7}, st) }()
		st2 := xaBeX64EmitScrubList(slocs, fr, st1)
		st3 := func() any {
			__th_1 := st2
			__th_2 := xaBeX64Emit([]any{4, 11, 0}, __th_1)
			__th_3 := xaBeX64Emit([]any{71, 224, 11}, __th_2)
			return xaBeX64Emit([]any{9, "rt_arena_exit"}, __th_3)
		}()
		if (nd == 1) {
			return xaBeX64StoreGpr(xaBeX64VregLoc(xaAirVDstName(alHead(dsts)), locMap, vmap, fr), 0, st3)
		} else {
			return st3
		}
	} else {
		argc := xaListLen(args)
		__th_1 := st
		__th_2 := xaBeX64StageArgsLoop(args, 0, xaBeX64FrStageStart(fr), locMap, vmap, fr, dataMap, __th_1)
		__th_3 := xaBeX64EmitScrubList(slocs, fr, __th_2)
		__th_4 := xaBeX64Emit([]any{9, "rt_arena_exit_mv"}, __th_3)
		__th_5 := xaBeX64MoveStageToDsts(dsts, 0, argc, fr, locMap, vmap, __th_4)
		return xaBeX64ScrubStageSlots(argc, fr, __th_5)
	}
}

// Lower h.catch.enter: push a 32-byte catch frame (prev, rbp, rsp, handler-rip) onto the
// thread-context catch stack (gs:[208]) with overflow trap to rt_err_catch_depth.
func xaBeX64EmitCatchEnter(args any, blkLblMap any, bmap any, st any) any {
	bref := alHead(args)
	hbid := alGet(bmap, xaAirVOpArg1(bref))
	hlbl := alGet(blkLblMap, hbid)
	lzR := xaBeX64NewLbl(".Lctz_", st)
	lzer := alHead(lzR)
	lpR := xaBeX64NewLbl(".Lctp_", alTail(lzR))
	lpush := alHead(lpR)
	leR := xaBeX64NewLbl(".Lcte_", alTail(lpR))
	lerr := alHead(leR)
	__th_1 := alTail(leR)
	__th_2 := xaBeX64Emit([]any{70, 1, 208}, __th_1)
	__th_3 := xaBeX64Emit([]any{10, 1, 0}, __th_2)
	__th_4 := xaBeX64Emit([]any{5, "e", lzer}, __th_3)
	__th_5 := xaBeX64Emit([]any{14, 2, 1, 32}, __th_4)
	__th_6 := xaBeX64Emit([]any{70, 0, 0}, __th_5)
	__th_7 := xaBeX64Emit([]any{11, 0, 63392}, __th_6)
	__th_8 := xaBeX64Emit([]any{22, 2, 0}, __th_7)
	__th_9 := xaBeX64Emit([]any{5, "ae", lerr}, __th_8)
	__th_10 := xaBeX64EmitCold([]any{0, lerr}, __th_9)
	__th_11 := xaBeX64EmitCold([]any{9, "rt_err_catch_depth"}, __th_10)
	__th_12 := xaBeX64EmitCold([]any{75}, __th_11)
	__th_13 := xaBeX64Emit([]any{7, lpush}, __th_12)
	__th_14 := xaBeX64Emit([]any{0, lzer}, __th_13)
	__th_15 := xaBeX64Emit([]any{70, 2, 0}, __th_14)
	__th_16 := xaBeX64Emit([]any{11, 2, 8704}, __th_15)
	__th_17 := xaBeX64Emit([]any{0, lpush}, __th_16)
	__th_18 := xaBeX64Emit([]any{3, 2, 0, 1}, __th_17)
	__th_19 := xaBeX64Emit([]any{3, 2, 8, 5}, __th_18)
	__th_20 := xaBeX64Emit([]any{3, 2, 16, 4}, __th_19)
	__th_21 := xaBeX64Emit([]any{15, 0, hlbl}, __th_20)
	__th_22 := xaBeX64Emit([]any{3, 2, 24, 0}, __th_21)
	return xaBeX64Emit([]any{71, 208, 2}, __th_22)
}

// Lower l.clz via `bsr` + `xor 63` with an explicit zero branch returning 64 (baseline x86-64, no LZCNT required).
func xaBeX64EmitClzClean(dstXloc any, opA any, locMap any, vmap any, fr any, dataMap any, st any) any {
	dg := xaBeX64OpGprId(dstXloc)
	rD := func() any { if (dg >= 0) { return dg }; return 11 }()
	ag := func() any { if alEq(xaAirVOpTag(opA), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr)) }; return -1 }()
	srcR := func() any { if ((ag >= 0) && (!(ag == rD))) { return ag }; return 11 }()
	lzeroR := xaBeX64NewLbl(".Lclz0_", st)
	lzero := alHead(lzeroR)
	ldnR := xaBeX64NewLbl(".Lclzd_", alTail(lzeroR))
	ldn := alHead(ldnR)
	st0 := func() any { if (srcR == ag) { return alTail(ldnR) }; return xaBeX64LoadOpGpr(opA, 11, locMap, vmap, fr, nil, dataMap, alTail(ldnR)) }()
	if ((!(rD == 11)) && (!(srcR == 11))) {
		__th_1 := st0
		__th_2 := xaBeX64Emit([]any{4, 11, 127}, __th_1)
		__th_3 := xaBeX64Emit([]any{139, rD, srcR}, __th_2)
		__th_4 := xaBeX64Emit([]any{76, "e", rD, 11}, __th_3)
		__th_5 := xaBeX64Emit([]any{33, rD, 63}, __th_4)
		return xaBeX64StoreGpr(dstXloc, rD, __th_5)
	} else if (!(rD == 11)) {
		__th_1 := st0
		__th_2 := xaBeX64Emit([]any{4, rD, 127}, __th_1)
		__th_3 := xaBeX64Emit([]any{139, 11, 11}, __th_2)
		__th_4 := xaBeX64Emit([]any{76, "ne", rD, 11}, __th_3)
		__th_5 := xaBeX64Emit([]any{33, rD, 63}, __th_4)
		return xaBeX64StoreGpr(dstXloc, rD, __th_5)
	} else {
		__th_1 := st0
		__th_2 := xaBeX64Emit([]any{28, srcR, srcR}, __th_1)
		__th_3 := xaBeX64Emit([]any{5, "e", lzero}, __th_2)
		__th_4 := xaBeX64Emit([]any{139, rD, srcR}, __th_3)
		__th_5 := xaBeX64Emit([]any{33, rD, 63}, __th_4)
		__th_6 := xaBeX64Emit([]any{7, ldn}, __th_5)
		__th_7 := xaBeX64Emit([]any{0, lzero}, __th_6)
		__th_8 := xaBeX64Emit([]any{4, rD, 64}, __th_7)
		__th_9 := xaBeX64Emit([]any{0, ldn}, __th_8)
		return xaBeX64StoreGpr(dstXloc, rD, __th_9)
	}
}

// Load an operand into an XMM register, narrowing f64 immediates to f32 via cvtsd2ss when ety is "f32".
func xaBeX64LoadOpXmmTyped(op any, ety any, xreg any, locMap any, vmap any, fr any, dataMap any, st any) any {
	st1 := xaBeX64LoadOpXmm(op, xreg, locMap, vmap, fr, dataMap, st)
	if (alEqual(ety, "f32") && (!(alEq(xaAirVOpTag(op), alSym("var"))))) {
		return xaBeX64Emit([]any{117, xreg, xreg}, st1)
	} else {
		return st1
	}
}

// Float/SIMD binary op helper on XMM (dst = a op b; `f32-cvt-p` promotes f32->f64->op->f32; `simd16-p` uses 128b save/restore)
func xaBeX64EmitXmmBinopEx(xxOp any, dstXloc any, opA any, opB any, locMap any, vmap any, fr any, dataMap any, st any, ety any, f32CvtP any, simd16P any) any {
	dx := xaBeX64OpXmmId(dstXloc)
	bVarP := alEq(xaAirVOpTag(opB), alSym("var"))
	bXloc := func() any { if alTruthy(bVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) }; return nil }()
	aXloc := func() any { if alEq(xaAirVOpTag(opA), alSym("var")) { return xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) }; return nil }()
	bx := func() any { if alTruthy(bVarP) { return xaBeX64OpXmmId(bXloc) }; return -1 }()
	ax := func() any { if (aXloc == nil) { return -1 }; return xaBeX64OpXmmId(aXloc) }()
	tmp0 := xaBeX64FrTmp0(fr)
	tmp1 := xaBeX64FrTmp1(fr)
	ldOp := func() any { if (alTruthy(simd16P) || alTruthy(xaBeX64FrHasSimd(fr))) { return 97 }; return 95 }()
	stOp := func() any { if (alTruthy(simd16P) || alTruthy(xaBeX64FrHasSimd(fr))) { return 98 }; return 96 }()
	immBF32 := (alEqual(ety, "f32") && (!alTruthy(bVarP)))
	rD := func() any { if (dx >= 0) { return dx }; return xaBeX64PickXmmTemp(func() any { if (bx >= 0) { return []any{bx} }; return nil }()) }()
	st0 := func() any { if (dx < 0) { return xaBeX64Emit([]any{stOp, 5, tmp0, rD}, st) }; return st }()
	if (alTruthy(f32CvtP) ||
		alTruthy(immBF32) ||
		((bx >= 0) && (bx == rD) && (!(alEqual(aXloc, bXloc))))) {
		t1 := xaBeX64PickXmmTemp(
			[]any{
				rD,
				func() any { if (ax >= 0) { return ax }; return -1 }(),
				func() any { if (bx >= 0) { return bx }; return -1 }(),
			},
		)
		s1 := func() any {
			__th_1 := st0
			__th_2 := xaBeX64Emit([]any{stOp, 5, tmp1, t1}, __th_1)
			__th_3 := xaBeX64LoadOpXmmTyped(opB, ety, t1, locMap, vmap, fr, dataMap, __th_2)
			return xaBeX64LoadOpXmmTyped(opA, ety, rD, locMap, vmap, fr, dataMap, __th_3)
		}()
		s2 := func() any {
			if alTruthy(f32CvtP) {
				__th_1 := s1
				__th_2 := xaBeX64Emit([]any{116, rD, rD}, __th_1)
				__th_3 := xaBeX64Emit([]any{116, t1, t1}, __th_2)
				__th_4 := xaBeX64Emit([]any{xxOp, rD, t1}, __th_3)
				return xaBeX64Emit([]any{117, rD, rD}, __th_4)
			} else {
				return xaBeX64Emit([]any{xxOp, rD, t1}, s1)
			}
		}()
		s3 := func() any {
			__th_1 := s2
			__th_2 := xaBeX64Emit([]any{ldOp, t1, 5, tmp1}, __th_1)
			return xaBeX64StoreXmm(dstXloc, rD, fr, __th_2)
		}()
		if (dx < 0) {
			return xaBeX64Emit([]any{ldOp, rD, 5, tmp0}, s3)
		} else {
			return s3
		}
	} else {
		st1 := xaBeX64LoadOpXmmTyped(opA, ety, rD, locMap, vmap, fr, dataMap, st0)
		st2 := func() any {
			if (bx >= 0) {
				return xaBeX64Emit([]any{xxOp, rD, bx}, st1)
			} else {
				t1 := xaBeX64PickXmmTemp([]any{rD})
				__th_1 := st1
				__th_2 := xaBeX64Emit([]any{stOp, 5, tmp1, t1}, __th_1)
				__th_3 := xaBeX64LoadOpXmmTyped(opB, ety, t1, locMap, vmap, fr, dataMap, __th_2)
				__th_4 := xaBeX64Emit([]any{xxOp, rD, t1}, __th_3)
				return xaBeX64Emit([]any{ldOp, t1, 5, tmp1}, __th_4)
			}
		}()
		st3 := xaBeX64StoreXmm(dstXloc, rD, fr, st2)
		if (dx < 0) {
			return xaBeX64Emit([]any{ldOp, rD, 5, tmp0}, st3)
		} else {
			return st3
		}
	}
}

// Emit `ucomisd` (promoting f32 operands via cvtss2sd and swapping operands for lt/le/ugt/uge)
// without clobbering live XMM vregs, returning the normalized predicate.
func xaBeX64EmitFcmpFlags(args any, valtbl any, locMap any, vmap any, fr any, dataMap any, st any) any {
	hasPred := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym")))
	pred0 := func() any { if alTruthy(hasPred) { return stringDowncase(xaAirVOpArg1(alHead(args))) }; return "eq" }()
	pred := func() any {
		if alEqual(pred0, "==") {
			return "eq"
		} else if alEqual(pred0, "!=") {
			return "une"
		} else if alEqual(pred0, "<") {
			return "olt"
		} else if alEqual(pred0, "<=") {
			return "ole"
		} else if alEqual(pred0, ">") {
			return "ogt"
		} else if alEqual(pred0, ">=") {
			return "oge"
		} else {
			return pred0
		}
	}()
	rem := func() any { if alTruthy(hasPred) { return alTail(args) }; return args }()
	opA := nth(0, rem)
	opB := nth(1, rem)
	f32P := alOr(
		xaAirVTypeIsP(xaAirVOpType(opA, valtbl), "f32"),
		func() any {
			return xaAirVTypeIsP(xaAirVOpType(opB, valtbl), "f32")
		},
	)
	swapP := (alEqual(pred, "olt") ||
		alEqual(pred, "lt") ||
		alEqual(pred, "ole") ||
		alEqual(pred, "le") ||
		alEqual(pred, "ugt") ||
		alEqual(pred, "uge"))
	lhs := func() any { if alTruthy(swapP) { return opB }; return opA }()
	rhs := func() any { if alTruthy(swapP) { return opA }; return opB }()
	lx := func() any { if alEq(xaAirVOpTag(lhs), alSym("var")) { return xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVOpArg1(lhs), locMap, vmap, fr)) }; return -1 }()
	rx := func() any { if alEq(xaAirVOpTag(rhs), alSym("var")) { return xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVOpArg1(rhs), locMap, vmap, fr)) }; return -1 }()
	tmp0 := xaBeX64FrTmp0(fr)
	tmp1 := xaBeX64FrTmp1(fr)
	needTl := alOr(f32P, func() any { return (lx < 0) })
	needTr := alOr(f32P, func() any { return (rx < 0) })
	tl := func() any { if (!alTruthy(needTl)) { return lx }; return xaBeX64PickXmmTemp(func() any { if (rx >= 0) { return []any{rx} }; return nil }()) }()
	tr := func() any { if (!alTruthy(needTr)) { return rx }; return xaBeX64PickXmmTemp([]any{tl, func() any { if (lx >= 0) { return lx }; return -1 }()}) }()
	s0 := func() any {
		if alTruthy(needTl) {
			__th_1 := st
			__th_2 := xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5, tmp0, tl), __th_1)
			return xaBeX64LoadOpXmmTyped(
				lhs,
				func() any { if alTruthy(f32P) { return "f32" }; return "f64" }(),
				tl,
				locMap,
				vmap,
				fr,
				dataMap,
				__th_2,
			)
		} else {
			return st
		}
	}()
	s0b := func() any { if alTruthy(f32P) { return xaBeX64Emit([]any{116, tl, tl}, s0) }; return s0 }()
	s1 := func() any {
		if alTruthy(needTr) {
			__th_1 := s0b
			__th_2 := xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5, tmp1, tr), __th_1)
			return xaBeX64LoadOpXmmTyped(
				rhs,
				func() any { if alTruthy(f32P) { return "f32" }; return "f64" }(),
				tr,
				locMap,
				vmap,
				fr,
				dataMap,
				__th_2,
			)
		} else {
			return s0b
		}
	}()
	s1b := func() any { if alTruthy(f32P) { return xaBeX64Emit([]any{116, tr, tr}, s1) }; return s1 }()
	s2 := xaBeX64Emit([]any{91, tl, tr}, s1b)
	s3 := func() any { if alTruthy(needTr) { return xaBeX64Emit(xaBeX64XmmRestIns(fr, tr, 5, tmp1), s2) }; return s2 }()
	s4 := func() any { if alTruthy(needTl) { return xaBeX64Emit(xaBeX64XmmRestIns(fr, tl, 5, tmp0), s3) }; return s3 }()
	return alCons(pred, s4)
}

// Materialize an IEEE-754 floating-point comparison (ordered/unordered NaN semantics) to 0/1 in a GPR.
func xaBeX64EmitFcmp(dstXloc any, args any, valtbl any, locMap any, vmap any, fr any, dataMap any, st any) any {
	res := xaBeX64EmitFcmpFlags(args, valtbl, locMap, vmap, fr, dataMap, st)
	pred := alHead(res)
	s4 := alTail(res)
	tmp0 := xaBeX64FrTmp0(fr)
	dg := xaBeX64OpGprId(dstXloc)
	t0 := func() any { if (dg < 0) { return xaBeX64PickGprTemp(nil) }; return -1 }()
	rd2 := func() any { if (dg >= 0) { return dg }; return t0 }()
	s5 := func() any { if (dg < 0) { return xaBeX64Emit([]any{3, 5, tmp0, rd2}, s4) }; return s4 }()
	s6 := func() any {
		if (alEqual(pred, "oeq") || alEqual(pred, "eq")) {
			__th_1 := s5
			__th_2 := xaBeX64Emit([]any{140, "e", rd2}, __th_1)
			__th_3 := xaBeX64Emit([]any{141, rd2}, __th_2)
			__th_4 := xaBeX64Emit([]any{4, 11, 0}, __th_3)
			return xaBeX64Emit([]any{76, "b", rd2, 11}, __th_4)
		} else if alEqual(pred, "ueq") {
			__th_1 := s5
			__th_2 := xaBeX64Emit([]any{140, "e", rd2}, __th_1)
			return xaBeX64Emit([]any{141, rd2}, __th_2)
		} else if alEqual(pred, "one") {
			__th_1 := s5
			__th_2 := xaBeX64Emit([]any{140, "ne", rd2}, __th_1)
			return xaBeX64Emit([]any{141, rd2}, __th_2)
		} else if (alEqual(pred, "une") || alEqual(pred, "ne")) {
			__th_1 := s5
			__th_2 := xaBeX64Emit([]any{140, "ne", rd2}, __th_1)
			__th_3 := xaBeX64Emit([]any{141, rd2}, __th_2)
			__th_4 := xaBeX64Emit([]any{4, 11, 1}, __th_3)
			return xaBeX64Emit([]any{76, "b", rd2, 11}, __th_4)
		} else if (alEqual(pred, "ult") || alEqual(pred, "ugt")) {
			__th_1 := s5
			__th_2 := xaBeX64Emit([]any{140, "b", rd2}, __th_1)
			return xaBeX64Emit([]any{141, rd2}, __th_2)
		} else if (alEqual(pred, "ule") || alEqual(pred, "uge")) {
			__th_1 := s5
			__th_2 := xaBeX64Emit([]any{140, "be", rd2}, __th_1)
			return xaBeX64Emit([]any{141, rd2}, __th_2)
		} else if alEqual(pred, "ord") {
			__th_1 := s5
			__th_2 := xaBeX64Emit([]any{140, "ae", rd2}, __th_1)
			__th_3 := xaBeX64Emit([]any{141, rd2}, __th_2)
			__th_4 := xaBeX64Emit([]any{4, 11, 1}, __th_3)
			return xaBeX64Emit([]any{76, "ne", rd2, 11}, __th_4)
		} else if alEqual(pred, "uno") {
			__th_1 := s5
			__th_2 := xaBeX64Emit([]any{140, "b", rd2}, __th_1)
			__th_3 := xaBeX64Emit([]any{141, rd2}, __th_2)
			__th_4 := xaBeX64Emit([]any{4, 11, 0}, __th_3)
			return xaBeX64Emit([]any{76, "ne", rd2, 11}, __th_4)
		} else {
			cc := func() any { if (alEqual(pred, "ole") || alEqual(pred, "le") || alEqual(pred, "oge") || alEqual(pred, "ge")) { return "ae" }; return "a" }()
			__th_1 := s5
			__th_2 := xaBeX64Emit([]any{140, cc, rd2}, __th_1)
			return xaBeX64Emit([]any{141, rd2}, __th_2)
		}
	}()
	if (dg >= 0) {
		return s6
	} else {
		__th_1 := s6
		__th_2 := xaBeX64StoreGpr(dstXloc, rd2, __th_1)
		return xaBeX64Emit([]any{2, rd2, 5, tmp0}, __th_2)
	}
}

// Emit a runtime CPUID feature-bit probe (preserving rbx, checking max leaf and optional
// OSXSAVE/XGETBV YMM state) returning 0/1.
func xaBeX64EmitCpuidBit(leaf any, subleaf any, regId any, mask any, needXgetbv any, d0Xloc any, fr any, st any) any {
	tmp0 := xaBeX64FrTmp0(fr)
	lfailR := xaBeX64NewLbl(".Lcpf_", st)
	lfail := alHead(lfailR)
	ldoneR := xaBeX64NewLbl(".Lcpd_", alTail(lfailR))
	ldone := alHead(ldoneR)
	isExt := (leaf >= 2147483648)
	st1 := func() any {
		__th_1 := alTail(ldoneR)
		__th_2 := xaBeX64Emit([]any{3, 5, tmp0, 3}, __th_1)
		__th_3 := xaBeX64Emit(
			[]any{4, 0, func() any { if alTruthy(isExt) { return 2147483648 }; return 0 }()},
			__th_2,
		)
		__th_4 := xaBeX64Emit([]any{103}, __th_3)
		__th_5 := xaBeX64Emit([]any{4, 11, leaf}, __th_4)
		__th_6 := xaBeX64Emit([]any{22, 0, 11}, __th_5)
		return xaBeX64Emit([]any{5, "b", lfail}, __th_6)
	}()
	st2 := func() any {
		if alTruthy(needXgetbv) {
			__th_1 := st1
			__th_2 := xaBeX64Emit([]any{4, 0, 1}, __th_1)
			__th_3 := xaBeX64Emit([]any{103}, __th_2)
			__th_4 := xaBeX64Emit([]any{31, 1, 402653184}, __th_3)
			__th_5 := xaBeX64Emit([]any{10, 1, 402653184}, __th_4)
			__th_6 := xaBeX64Emit([]any{5, "ne", lfail}, __th_5)
			__th_7 := xaBeX64Emit([]any{27, 1, 1}, __th_6)
			__th_8 := xaBeX64Emit([]any{104}, __th_7)
			__th_9 := xaBeX64Emit([]any{31, 0, 6}, __th_8)
			__th_10 := xaBeX64Emit([]any{10, 0, 6}, __th_9)
			return xaBeX64Emit([]any{5, "ne", lfail}, __th_10)
		} else {
			return st1
		}
	}()
	st3 := func() any {
		__th_1 := st2
		__th_2 := xaBeX64Emit([]any{4, 0, leaf}, __th_1)
		__th_3 := xaBeX64Emit([]any{4, 1, subleaf}, __th_2)
		__th_4 := xaBeX64Emit([]any{103}, __th_3)
		__th_5 := xaBeX64Emit([]any{4, 11, mask}, __th_4)
		__th_6 := xaBeX64Emit([]any{28, regId, 11}, __th_5)
		__th_7 := xaBeX64Emit([]any{5, "e", lfail}, __th_6)
		__th_8 := xaBeX64Emit([]any{4, 11, 1}, __th_7)
		__th_9 := xaBeX64Emit([]any{7, ldone}, __th_8)
		__th_10 := xaBeX64Emit([]any{0, lfail}, __th_9)
		__th_11 := xaBeX64Emit([]any{4, 11, 0}, __th_10)
		__th_12 := xaBeX64Emit([]any{0, ldone}, __th_11)
		return xaBeX64Emit([]any{2, 3, 5, tmp0}, __th_12)
	}()
	return xaBeX64StoreGpr(d0Xloc, 11, st3)
}

// Lower l.cpu.has for named x86-64 ISA features (sse2, sse4.2, popcnt, fma, avx2, bmi1/tzcnt, bmi2, lzcnt).
func xaBeX64EmitCpuHas(d0Xloc any, args any, fr any, st any) any {
	a0 := func() any { if pairp(args) { return alHead(args) }; return nil }()
	raw := func() any { if ((!(a0 == nil)) && stringp(xaAirVOpArg1(a0))) { return stringDowncase(xaAirVOpArg1(a0)) }; return "" }()
	dg := xaBeX64OpGprId(d0Xloc)
	if alEqual(raw, "sse2") {
		return xaBeX64EmitCpuidBit(1, 0, 2, 67108864, nil, d0Xloc, fr, st)
	} else if alEqual(raw, "sse4.2") {
		return xaBeX64EmitCpuidBit(1, 0, 1, 1048576, nil, d0Xloc, fr, st)
	} else if alEqual(raw, "popcnt") {
		return xaBeX64EmitCpuidBit(1, 0, 1, 8388608, nil, d0Xloc, fr, st)
	} else if alEqual(raw, "fma") {
		return xaBeX64EmitCpuidBit(1, 0, 1, 4096, true, d0Xloc, fr, st)
	} else if alEqual(raw, "avx2") {
		return xaBeX64EmitCpuidBit(7, 0, 3, 32, true, d0Xloc, fr, st)
	} else if (alEqual(raw, "bmi1") || alEqual(raw, "tzcnt")) {
		return xaBeX64EmitCpuidBit(7, 0, 3, 8, nil, d0Xloc, fr, st)
	} else if alEqual(raw, "bmi2") {
		return xaBeX64EmitCpuidBit(7, 0, 3, 256, nil, d0Xloc, fr, st)
	} else if alEqual(raw, "lzcnt") {
		return xaBeX64EmitCpuidBit(2147483649, 0, 1, 32, nil, d0Xloc, fr, st)
	} else {
		return xaBeX64StoreConstXloc(d0Xloc, []any{alSym("imm-i"), 0}, nil, nil, st)
	}
}

// Lower l.tc.load from a named thread-context `gs:` slot (direct displacement or indexed off `gs:[0]`).
func xaBeX64EmitTcLoad(dstXloc any, args any, d0Ty any, locMap any, vmap any, fr any, dataMap any, st any) any {
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	sname := xaAirVTcSlotName(alHead(rem))
	sinfo := xaAirTcSlotInfo(sname)
	off := nth(0, sinfo)
	hasIdx := (xaListLen(rem) >= 2)
	opIdx := func() any { if alTruthy(hasIdx) { return nth(1, rem) }; return nil }()
	idxImm := alAnd(
		hasIdx,
		func() any {
			return alAnd(
				alEq(xaAirVOpTag(opIdx), alSym("imm-i")),
				func() any {
					return xaBeX64I32Fits((off + (8 * xaAirVOpArg1(opIdx))))
				},
			)
		},
	)
	effOff := func() any { if alTruthy(idxImm) { return (off + (8 * xaAirVOpArg1(opIdx))) }; return off }()
	if ((!alTruthy(hasIdx)) || alTruthy(idxImm)) {
		if alTruthy(xaAirVFloatTypeP(d0Ty)) {
			dx := xaBeX64OpXmmId(dstXloc)
			if (dx >= 0) {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{70, 11, effOff}, __th_1)
				return xaBeX64Emit([]any{79, dx, 11}, __th_2)
			} else {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{70, 11, effOff}, __th_1)
				return xaBeX64StoreGpr(dstXloc, 11, __th_2)
			}
		} else {
			dg := xaBeX64OpGprId(dstXloc)
			if (dg >= 0) {
				return xaBeX64Emit([]any{70, dg, effOff}, st)
			} else {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{70, 11, effOff}, __th_1)
				return xaBeX64StoreGpr(dstXloc, 11, __th_2)
			}
		}
	} else {
		dg := xaBeX64OpGprId(dstXloc)
		areg := xaBeX64PickGprTemp(func() any { if (dg >= 0) { return []any{dg} }; return nil }())
		t0 := xaBeX64PickGprTemp(func() any { if (dg >= 0) { return []any{dg, areg} }; return []any{areg} }())
		tmp0 := xaBeX64FrTmp0(fr)
		tmp1 := xaBeX64FrTmp1(fr)
		mty := func() any { if alTruthy(xaAirVFloatTypeP(d0Ty)) { return "f64" }; return "i64" }()
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{3, 5, tmp0, areg}, __th_1)
		__th_3 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_2)
		__th_4 := xaBeX64LoadOpGpr(opIdx, areg, locMap, vmap, fr, nil, dataMap, __th_3)
		__th_5 := xaBeX64Emit([]any{34, areg, 3}, __th_4)
		__th_6 := xaBeX64Emit([]any{70, t0, 0}, __th_5)
		__th_7 := xaBeX64Emit([]any{23, areg, t0}, __th_6)
		__th_8 := xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_7)
		__th_9 := xaBeX64LoadFromMem(dstXloc, mty, areg, off, fr, __th_8)
		return xaBeX64Emit([]any{2, areg, 5, tmp0}, __th_9)
	}
}

// Emit a direct store into thread-context slot `[gs:off]` from a GPR, XMM register, i32 immediate, or materialized operand.
func xaBeX64EmitTcStoreDirect(off any, opV any, locMap any, vmap any, fr any, dataMap any, st any) any {
	vVarP := alEq(xaAirVOpTag(opV), alSym("var"))
	vxloc := func() any { if alTruthy(vVarP) { return xaBeX64VregLoc(xaAirVOpArg1(opV), locMap, vmap, fr) }; return nil }()
	vg := func() any { if alTruthy(vVarP) { return xaBeX64OpGprId(vxloc) }; return -1 }()
	vx := func() any { if alTruthy(vVarP) { return xaBeX64OpXmmId(vxloc) }; return -1 }()
	if (vg >= 0) {
		return xaBeX64Emit([]any{71, off, vg}, st)
	} else if (vx >= 0) {
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{80, 11, vx}, __th_1)
		return xaBeX64Emit([]any{71, off, 11}, __th_2)
	} else {
		imm32 := xaBeX64ConstI32IfOk(opV, nil, dataMap)
		if (!(imm32 == nil)) {
			return xaBeX64Emit([]any{150, off, imm32}, st)
		} else {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opV, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{71, off, 11}, __th_2)
		}
	}
}

// Lower l.tc.store into a named thread-context `gs:` slot (2-arg direct or 3-arg indexed).
func xaBeX64EmitTcStore(args any, locMap any, vmap any, fr any, dataMap any, st any) any {
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	sname := xaAirVTcSlotName(alHead(rem))
	sinfo := xaAirTcSlotInfo(sname)
	off := nth(0, sinfo)
	nrem := xaListLen(rem)
	if (nrem == 2) {
		return xaBeX64EmitTcStoreDirect(off, nth(1, rem), locMap, vmap, fr, dataMap, st)
	} else {
		opIdx := nth(1, rem)
		opV := nth(2, rem)
		idxImm := alAnd(
			alEq(xaAirVOpTag(opIdx), alSym("imm-i")),
			func() any {
				return xaBeX64I32Fits((off + (8 * xaAirVOpArg1(opIdx))))
			},
		)
		vg := func() any { if alEq(xaAirVOpTag(opV), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opV), locMap, vmap, fr)) }; return -1 }()
		mty := func() any { if alTruthy(hasTy) { return alStr(xaAirVOpArg1(alHead(args))) }; return "i64" }()
		if alTruthy(idxImm) {
			return xaBeX64EmitTcStoreDirect((off + (8 * xaAirVOpArg1(opIdx))), opV, locMap, vmap, fr, dataMap, st)
		} else {
			areg := xaBeX64PickGprTemp(func() any { if (vg >= 0) { return []any{vg} }; return nil }())
			tmp0 := xaBeX64FrTmp0(fr)
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{3, 5, tmp0, areg}, __th_1)
			__th_3 := xaBeX64LoadOpGpr(opIdx, areg, locMap, vmap, fr, nil, dataMap, __th_2)
			__th_4 := xaBeX64Emit([]any{34, areg, 3}, __th_3)
			__th_5 := xaBeX64Emit([]any{70, 11, 0}, __th_4)
			__th_6 := xaBeX64Emit([]any{23, areg, 11}, __th_5)
			__th_7 := xaBeX64StoreToMem(mty, areg, off, opV, nil, locMap, vmap, fr, dataMap, __th_6)
			return xaBeX64Emit([]any{2, areg, 5, tmp0}, __th_7)
		}
	}
}

// Return the lane bitmask (0xff, 0xffff, or 0xffffffff) for sub-64-bit atomic emulation.
func xaBeX64Sub64Mask(mty any) any {
	if (alEqual(mty, "b1") || alEqual(mty, "i8")) {
		return 255
	} else if alEqual(mty, "i16") {
		return 65535
	} else {
		return 4294967295
	}
}

// Atomic CAS retry loop for <64b widths (i8, i16, i32, f32) mapped onto aligned 64-bit qword
func xaBeX64EmitSub64Atomic(kind any, mty any, dsts any, args any, locMap any, vmap any, fr any, dataMap any, st any) any {
	opBase := nth(0, args)
	opOff := nth(1, args)
	isCas := alEqual(kind, "cas")
	isXadd := alEqual(kind, "xadd")
	isStore := alEqual(kind, "store")
	opOld := func() any { if alTruthy(isCas) { return nth(2, args) }; return nil }()
	opVal := func() any { if alTruthy(isCas) { return nth(3, args) }; return nth(2, args) }()
	mask := xaBeX64Sub64Mask(mty)
	d0Xloc := func() any { if pairp(dsts) { return xaBeX64VregLoc(xaAirVDstName(nth(0, dsts)), locMap, vmap, fr) }; return nil }()
	d1Xloc := func() any { if (alTruthy(isCas) && (xaListLen(dsts) >= 2)) { return xaBeX64VregLoc(xaAirVDstName(nth(1, dsts)), locMap, vmap, fr) }; return nil }()
	d0g := func() any { if (d0Xloc == nil) { return -1 }; return xaBeX64OpGprId(d0Xloc) }()
	d1g := func() any { if (d1Xloc == nil) { return -1 }; return xaBeX64OpGprId(d1Xloc) }()
	saveRax := ((!(d0g == 0)) && (!(d1g == 0)))
	t0 := xaBeX64PickGprTemp([]any{0, 1})
	t1 := xaBeX64PickGprTemp([]any{0, 1, t0})
	t2 := xaBeX64PickGprTemp([]any{0, 1, t0, t1})
	tmp0 := xaBeX64FrTmp0(fr)
	tmp1 := xaBeX64FrTmp1(fr)
	tmp2 := xaBeX64FrTmp2(fr)
	tmp3 := xaBeX64FrTmp3(fr)
	lloopR := xaBeX64NewLbl(".Ls64lp_", st)
	lloop := alHead(lloopR)
	lfailR := xaBeX64NewLbl(".Ls64fl_", alTail(lloopR))
	lfail := alHead(lfailR)
	ldoneR := xaBeX64NewLbl(".Ls64dn_", alTail(lfailR))
	ldone := alHead(ldoneR)
	s0 := func() any {
		__th_1 := alTail(ldoneR)
		__th_2 := xaBeX64Emit([]any{18, 1}, __th_1)
		__th_3 := xaBeX64Emit([]any{18, t0}, __th_2)
		__th_4 := xaBeX64Emit([]any{18, t1}, __th_3)
		return xaBeX64Emit([]any{18, t2}, __th_4)
	}()
	s0b := func() any { if alTruthy(saveRax) { return xaBeX64Emit([]any{18, 0}, s0) }; return s0 }()
	s1 := func() any {
		__th_1 := s0b
		__th_2 := xaBeX64LoadOpGpr(opVal, 11, locMap, vmap, fr, nil, dataMap, __th_1)
		return xaBeX64Emit([]any{3, 5, tmp1, 11}, __th_2)
	}()
	s1b := func() any {
		if alTruthy(isCas) {
			__th_1 := s1
			__th_2 := xaBeX64LoadOpGpr(opOld, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{3, 5, tmp3, 11}, __th_2)
		} else {
			return s1
		}
	}()
	s2 := func() any {
		__th_1 := s1b
		__th_2 := xaBeX64EmitAddrAdd(11, opBase, opOff, locMap, vmap, fr, dataMap, __th_1)
		__th_3 := xaBeX64Emit([]any{1, 1, 11}, __th_2)
		__th_4 := xaBeX64Emit([]any{31, 1, 7}, __th_3)
		__th_5 := xaBeX64Emit([]any{34, 1, 3}, __th_4)
		__th_6 := xaBeX64Emit([]any{1, t0, 11}, __th_5)
		__th_7 := xaBeX64Emit([]any{31, t0, -8}, __th_6)
		__th_8 := xaBeX64Emit([]any{4, 11, mask}, __th_7)
		__th_9 := xaBeX64Emit([]any{57, 11}, __th_8)
		__th_10 := xaBeX64Emit([]any{62, 11}, __th_9)
		__th_11 := xaBeX64Emit([]any{3, 5, tmp0, 11}, __th_10)
		return xaBeX64Emit([]any{2, t1, 5, tmp1}, __th_11)
	}()
	s2b := func() any {
		if alEqual(mty, "b1") {
			__th_1 := s2
			__th_2 := xaBeX64Emit([]any{28, t1, t1}, __th_1)
			__th_3 := xaBeX64Emit([]any{140, "ne", t1}, __th_2)
			return xaBeX64Emit([]any{141, t1}, __th_3)
		} else if alEqual(mty, "i8") {
			return xaBeX64Emit([]any{31, t1, 255}, s2)
		} else if alEqual(mty, "i16") {
			return xaBeX64Emit([]any{31, t1, 65535}, s2)
		} else {
			return xaBeX64Emit([]any{56, t1, t1}, s2)
		}
	}()
	s3 := func() any {
		if alTruthy(isCas) {
			stO := xaBeX64Emit([]any{2, t2, 5, tmp3}, s2b)
			if alEqual(mty, "b1") {
				__th_1 := stO
				__th_2 := xaBeX64Emit([]any{28, t2, t2}, __th_1)
				__th_3 := xaBeX64Emit([]any{140, "ne", t2}, __th_2)
				return xaBeX64Emit([]any{141, t2}, __th_3)
			} else if alEqual(mty, "i8") {
				return xaBeX64Emit([]any{31, t2, 255}, stO)
			} else if alEqual(mty, "i16") {
				return xaBeX64Emit([]any{31, t2, 65535}, stO)
			} else {
				return xaBeX64Emit([]any{56, t2, t2}, stO)
			}
		} else {
			return s2b
		}
	}()
	s4 := func() any {
		__th_1 := s3
		__th_2 := xaBeX64Emit([]any{2, 0, t0, 0}, __th_1)
		__th_3 := xaBeX64Emit([]any{0, lloop}, __th_2)
		__th_4 := xaBeX64Emit([]any{3, 5, tmp1, 0}, __th_3)
		return xaBeX64Emit([]any{58, 0}, __th_4)
	}()
	s4b := func() any {
		if alEqual(mty, "b1") {
			__th_1 := s4
			__th_2 := xaBeX64Emit([]any{31, 0, 255}, __th_1)
			__th_3 := xaBeX64Emit([]any{28, 0, 0}, __th_2)
			__th_4 := xaBeX64Emit([]any{140, "ne", 0}, __th_3)
			return xaBeX64Emit([]any{141, 0}, __th_4)
		} else if alEqual(mty, "i8") {
			return xaBeX64Emit([]any{31, 0, 255}, s4)
		} else if alEqual(mty, "i16") {
			return xaBeX64Emit([]any{31, 0, 65535}, s4)
		} else {
			return xaBeX64Emit([]any{56, 0, 0}, s4)
		}
	}()
	s4c := xaBeX64Emit([]any{3, 5, tmp2, 0}, s4b)
	s5 := func() any {
		if alTruthy(isCas) {
			__th_1 := s4c
			__th_2 := xaBeX64Emit([]any{22, 0, t2}, __th_1)
			__th_3 := xaBeX64Emit([]any{5, "ne", lfail}, __th_2)
			return xaBeX64Emit([]any{1, 0, t1}, __th_3)
		} else if alTruthy(isXadd) {
			__th_1 := s4c
			return xaBeX64Emit([]any{23, 0, t1}, __th_1)
		} else {
			__th_1 := s4c
			return xaBeX64Emit([]any{1, 0, t1}, __th_1)
		}
	}()
	s5b := func() any {
		if alEqual(mty, "b1") {
			return xaBeX64Emit([]any{31, 0, 1}, s5)
		} else if alEqual(mty, "i8") {
			return xaBeX64Emit([]any{31, 0, 255}, s5)
		} else if alEqual(mty, "i16") {
			return xaBeX64Emit([]any{31, 0, 65535}, s5)
		} else {
			return xaBeX64Emit([]any{56, 0, 0}, s5)
		}
	}()
	s6 := func() any {
		__th_1 := s5b
		__th_2 := xaBeX64Emit([]any{57, 0}, __th_1)
		__th_3 := xaBeX64Emit([]any{2, 11, 5, tmp1}, __th_2)
		__th_4 := xaBeX64Emit([]any{18, 0}, __th_3)
		__th_5 := xaBeX64Emit([]any{2, 0, 5, tmp0}, __th_4)
		__th_6 := xaBeX64Emit([]any{26, 11, 0}, __th_5)
		__th_7 := xaBeX64Emit([]any{19, 0}, __th_6)
		__th_8 := xaBeX64Emit([]any{25, 11, 0}, __th_7)
		__th_9 := xaBeX64Emit([]any{2, 0, 5, tmp1}, __th_8)
		__th_10 := xaBeX64Emit([]any{74, t0, 0, 11}, __th_9)
		__th_11 := xaBeX64Emit([]any{5, "ne", lloop}, __th_10)
		__th_12 := xaBeX64Emit([]any{4, 11, 1}, __th_11)
		__th_13 := xaBeX64Emit([]any{3, 5, tmp3, 11}, __th_12)
		__th_14 := xaBeX64Emit([]any{7, ldone}, __th_13)
		__th_15 := xaBeX64Emit([]any{0, lfail}, __th_14)
		__th_16 := xaBeX64Emit([]any{4, 11, 0}, __th_15)
		__th_17 := xaBeX64Emit([]any{3, 5, tmp3, 11}, __th_16)
		return xaBeX64Emit([]any{0, ldone}, __th_17)
	}()
	s9 := func() any { if alTruthy(saveRax) { return xaBeX64Emit([]any{19, 0}, s6) }; return s6 }()
	s10 := func() any {
		__th_1 := s9
		__th_2 := xaBeX64Emit([]any{19, t2}, __th_1)
		__th_3 := xaBeX64Emit([]any{19, t1}, __th_2)
		__th_4 := xaBeX64Emit([]any{19, t0}, __th_3)
		return xaBeX64Emit([]any{19, 1}, __th_4)
	}()
	s11 := func() any {
		if (d0Xloc == nil) {
			return s10
		} else {
			__th_1 := s10
			__th_2 := xaBeX64Emit([]any{2, 11, 5, tmp2}, __th_1)
			__th_3 := xaBeX64WrapRegWidth(11, mty, true, __th_2)
			return xaBeX64StoreGpr(d0Xloc, 11, __th_3)
		}
	}()
	if (!(d1Xloc == nil)) {
		__th_1 := s11
		__th_2 := xaBeX64Emit([]any{2, 11, 5, tmp3}, __th_1)
		return xaBeX64StoreGpr(d1Xloc, 11, __th_2)
	} else {
		return s11
	}
}

// SIMD type helper: (list ety lanes eb tot-bytes)
func xaBeX64VecInfo(vty any) any {
	if (pairp(vty) && alEq(alHead(vty), alSym("vec"))) {
		ety := alStr(nth(1, vty))
		lanes := nth(2, vty)
		eb := xaAirScalarTypeBytes(ety)
		return []any{ety, lanes, eb, alWrap((lanes * eb))}
	} else {
		return []any{"f64", 2, 8, 16}
	}
}

// Lower 128-bit (or sub-128-bit 4B/8B) vector memory loads into an XMM register or SIMD spill slot.
func xaBeX64EmitVLoad(d0Xloc any, d0Ty any, rem any, locMap any, vmap any, fr any, dataMap any, st any) any {
	vi := xaBeX64VecInfo(d0Ty)
	tb := nth(3, vi)
	dx := xaBeX64OpXmmId(d0Xloc)
	tx := func() any { if (dx >= 0) { return dx }; return xaBeX64PickXmmTemp(nil) }()
	areg := xaBeX64PickGprTemp(nil)
	tmp0 := xaBeX64FrTmp0(fr)
	tmp1 := xaBeX64FrTmp1(fr)
	s0 := func() any { if (dx < 0) { return xaBeX64Emit([]any{98, 5, tmp0, tx}, st) }; return st }()
	s1 := func() any {
		__th_1 := s0
		__th_2 := xaBeX64Emit([]any{3, 5, tmp1, areg}, __th_1)
		__th_3 := xaBeX64EmitAddrAdd(areg, nth(0, rem), nth(1, rem), locMap, vmap, fr, dataMap, __th_2)
		__th_4 := xaBeX64Emit(
			func() any {
				if (tb <= 4) {
					return []any{114, tx, areg, 0}
				} else if (tb <= 8) {
					return []any{95, tx, areg, 0}
				} else {
					return []any{97, tx, areg, 0}
				}
			}(),
			__th_3,
		)
		__th_5 := xaBeX64Emit([]any{2, areg, 5, tmp1}, __th_4)
		return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_5)
	}()
	if (dx < 0) {
		return xaBeX64Emit([]any{97, tx, 5, tmp0}, s1)
	} else {
		return s1
	}
}

// Lower 128-bit (or sub-128-bit 4B/8B) vector memory stores from an XMM operand.
func xaBeX64EmitVStore(vty any, rem any, locMap any, vmap any, fr any, dataMap any, st any) any {
	vi := xaBeX64VecInfo(vty)
	tb := nth(3, vi)
	tx := xaBeX64PickXmmTemp(nil)
	areg := xaBeX64PickGprTemp(nil)
	tmp0 := xaBeX64FrTmp0(fr)
	tmp1 := xaBeX64FrTmp1(fr)
	__th_1 := st
	__th_2 := xaBeX64Emit([]any{98, 5, tmp0, tx}, __th_1)
	__th_3 := xaBeX64Emit([]any{3, 5, tmp1, areg}, __th_2)
	__th_4 := xaBeX64EmitAddrAdd(areg, nth(0, rem), nth(1, rem), locMap, vmap, fr, dataMap, __th_3)
	__th_5 := xaBeX64LoadOpXmm(nth(2, rem), tx, locMap, vmap, fr, dataMap, __th_4)
	__th_6 := xaBeX64Emit(
		func() any {
			if (tb <= 4) {
				return []any{115, areg, 0, tx}
			} else if (tb <= 8) {
				return []any{96, areg, 0, tx}
			} else {
				return []any{98, areg, 0, tx}
			}
		}(),
		__th_5,
	)
	__th_7 := xaBeX64Emit([]any{2, areg, 5, tmp1}, __th_6)
	return xaBeX64Emit([]any{97, tx, 5, tmp0}, __th_7)
}

// Lower v.broadcast by replicating a scalar across all 128-bit XMM lanes (movddup, shifts+punpcklqdq, or byte-splat multiply).
func xaBeX64EmitVBroadcast(d0Xloc any, d0Ty any, srcOp any, locMap any, vmap any, fr any, dataMap any, st any) any {
	vi := xaBeX64VecInfo(d0Ty)
	ety := nth(0, vi)
	dx := xaBeX64OpXmmId(d0Xloc)
	tx := func() any { if (dx >= 0) { return dx }; return xaBeX64PickXmmTemp(nil) }()
	tmp0 := xaBeX64FrTmp0(fr)
	tmp1 := xaBeX64FrTmp1(fr)
	s0 := func() any { if (dx < 0) { return xaBeX64Emit([]any{98, 5, tmp0, tx}, st) }; return st }()
	s1 := func() any {
		if alEqual(ety, "f64") {
			__th_1 := s0
			__th_2 := xaBeX64LoadOpXmm(srcOp, tx, locMap, vmap, fr, dataMap, __th_1)
			return xaBeX64Emit([]any{101, tx, tx}, __th_2)
		} else if alEqual(ety, "f32") {
			t0 := xaBeX64PickGprTemp(nil)
			__th_1 := s0
			__th_2 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_1)
			__th_3 := xaBeX64LoadOpXmmTyped(srcOp, "f32", tx, locMap, vmap, fr, dataMap, __th_2)
			__th_4 := xaBeX64Emit([]any{80, 11, tx}, __th_3)
			__th_5 := xaBeX64Emit([]any{56, 11, 11}, __th_4)
			__th_6 := xaBeX64Emit([]any{1, t0, 11}, __th_5)
			__th_7 := xaBeX64Emit([]any{34, t0, 32}, __th_6)
			__th_8 := xaBeX64Emit([]any{25, 11, t0}, __th_7)
			__th_9 := xaBeX64Emit([]any{79, tx, 11}, __th_8)
			__th_10 := xaBeX64Emit([]any{85, tx, tx}, __th_9)
			return xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_10)
		} else if alEqual(ety, "i64") {
			__th_1 := s0
			__th_2 := xaBeX64LoadOpGpr(srcOp, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeX64Emit([]any{79, tx, 11}, __th_2)
			return xaBeX64Emit([]any{85, tx, tx}, __th_3)
		} else if alEqual(ety, "i32") {
			t0 := xaBeX64PickGprTemp(nil)
			__th_1 := s0
			__th_2 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_1)
			__th_3 := xaBeX64LoadOpGpr(srcOp, 11, locMap, vmap, fr, nil, dataMap, __th_2)
			__th_4 := xaBeX64Emit([]any{56, 11, 11}, __th_3)
			__th_5 := xaBeX64Emit([]any{1, t0, 11}, __th_4)
			__th_6 := xaBeX64Emit([]any{34, t0, 32}, __th_5)
			__th_7 := xaBeX64Emit([]any{25, 11, t0}, __th_6)
			__th_8 := xaBeX64Emit([]any{79, tx, 11}, __th_7)
			__th_9 := xaBeX64Emit([]any{85, tx, tx}, __th_8)
			return xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_9)
		} else {
			t0 := xaBeX64PickGprTemp(nil)
			mask := func() any { if alEqual(ety, "i16") { return 65535 }; return 255 }()
			mulK := func() any { if alEqual(ety, "i16") { return 281479271743489 }; return 72340172838076673 }()
			__th_1 := s0
			__th_2 := xaBeX64Emit([]any{3, 5, tmp1, t0}, __th_1)
			__th_3 := xaBeX64LoadOpGpr(srcOp, 11, locMap, vmap, fr, nil, dataMap, __th_2)
			__th_4 := xaBeX64Emit([]any{31, 11, mask}, __th_3)
			__th_5 := xaBeX64Emit([]any{4, t0, mulK}, __th_4)
			__th_6 := xaBeX64Emit([]any{37, 11, t0}, __th_5)
			__th_7 := xaBeX64Emit([]any{79, tx, 11}, __th_6)
			__th_8 := xaBeX64Emit([]any{85, tx, tx}, __th_7)
			return xaBeX64Emit([]any{2, t0, 5, tmp1}, __th_8)
		}
	}()
	s2 := xaBeX64StoreXmm(d0Xloc, tx, fr, s1)
	if (dx < 0) {
		return xaBeX64Emit([]any{97, tx, 5, tmp0}, s2)
	} else {
		return s2
	}
}

// Emit scalar emulation for one SIMD lane (f32 or integer i8/i16/i32/i64) operating in tmp0/tmp1/tmp2.
func xaBeX64SimdLaneStep(opstr any, ety any, off any, tmp0 any, tmp1 any, tmp2 any, tx any, t2 any, st any) any {
	dA := alWrap((tmp0 + off))
	dB := alWrap((tmp1 + off))
	dC := alWrap((tmp2 + off))
	if alEqual(ety, "f64") {
		return st
	} else if alEqual(ety, "f32") {
		if alEqual(opstr, "v.add") {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{114, tx, 5, dA}, __th_1)
			__th_3 := xaBeX64Emit([]any{114, t2, 5, dB}, __th_2)
			__th_4 := xaBeX64Emit([]any{118, tx, t2}, __th_3)
			return xaBeX64Emit([]any{115, 5, dA, tx}, __th_4)
		} else if alEqual(opstr, "v.mul") {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{114, tx, 5, dA}, __th_1)
			__th_3 := xaBeX64Emit([]any{114, t2, 5, dB}, __th_2)
			__th_4 := xaBeX64Emit([]any{119, tx, t2}, __th_3)
			return xaBeX64Emit([]any{115, 5, dA, tx}, __th_4)
		} else if alEqual(opstr, "v.fma") {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{114, tx, 5, dA}, __th_1)
			__th_3 := xaBeX64Emit([]any{114, t2, 5, dB}, __th_2)
			__th_4 := xaBeX64Emit([]any{116, tx, tx}, __th_3)
			__th_5 := xaBeX64Emit([]any{116, t2, t2}, __th_4)
			__th_6 := xaBeX64Emit([]any{88, tx, t2}, __th_5)
			__th_7 := xaBeX64Emit([]any{114, t2, 5, dC}, __th_6)
			__th_8 := xaBeX64Emit([]any{116, t2, t2}, __th_7)
			__th_9 := xaBeX64Emit([]any{86, tx, t2}, __th_8)
			__th_10 := xaBeX64Emit([]any{117, tx, tx}, __th_9)
			return xaBeX64Emit([]any{115, 5, dA, tx}, __th_10)
		} else {
			lfR := xaBeX64NewLbl(".Lvf32cf_", st)
			lf := alHead(lfR)
			ldnR := xaBeX64NewLbl(".Lvf32cd_", alTail(lfR))
			ldn := alHead(ldnR)
			__th_1 := alTail(ldnR)
			__th_2 := xaBeX64Emit([]any{114, tx, 5, dA}, __th_1)
			__th_3 := xaBeX64Emit([]any{114, t2, 5, dB}, __th_2)
			__th_4 := xaBeX64Emit([]any{116, tx, tx}, __th_3)
			__th_5 := xaBeX64Emit([]any{116, t2, t2}, __th_4)
			__th_6 := xaBeX64Emit([]any{91, tx, t2}, __th_5)
			__th_7 := xaBeX64Emit([]any{5, "b", lf}, __th_6)
			__th_8 := xaBeX64Emit([]any{5, "ne", lf}, __th_7)
			__th_9 := xaBeX64Emit([]any{4, 11, -1}, __th_8)
			__th_10 := xaBeX64Emit([]any{7, ldn}, __th_9)
			__th_11 := xaBeX64Emit([]any{0, lf}, __th_10)
			__th_12 := xaBeX64Emit([]any{4, 11, 0}, __th_11)
			__th_13 := xaBeX64Emit([]any{0, ldn}, __th_12)
			return xaBeX64Emit([]any{136, 5, dA, 11}, __th_13)
		}
	} else {
		ldIns := func() any {
			if alEqual(ety, "i8") {
				return 38
			} else if alEqual(ety, "i32") {
				return 135
			} else {
				return 2
			}
		}()
		s1 := func() any {
			if alEqual(ety, "i16") {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{38, 0, 5, dA}, __th_1)
				__th_3 := xaBeX64Emit([]any{38, 11, 5, alWrap((dA + 1))}, __th_2)
				__th_4 := xaBeX64Emit([]any{34, 11, 8}, __th_3)
				return xaBeX64Emit([]any{25, 0, 11}, __th_4)
			} else {
				return xaBeX64Emit([]any{ldIns, 0, 5, dA}, st)
			}
		}()
		s2 := func() any {
			if alEqual(ety, "i16") {
				__th_1 := s1
				__th_2 := xaBeX64Emit([]any{38, 11, 5, dB}, __th_1)
				__th_3 := xaBeX64Emit([]any{18, 0}, __th_2)
				__th_4 := xaBeX64Emit([]any{38, 0, 5, alWrap((dB + 1))}, __th_3)
				__th_5 := xaBeX64Emit([]any{34, 0, 8}, __th_4)
				__th_6 := xaBeX64Emit([]any{25, 11, 0}, __th_5)
				return xaBeX64Emit([]any{19, 0}, __th_6)
			} else {
				return xaBeX64Emit([]any{ldIns, 11, 5, dB}, s1)
			}
		}()
		s3 := func() any {
			if alEqual(opstr, "v.add") {
				return xaBeX64Emit([]any{23, 0, 11}, s2)
			} else if alEqual(opstr, "v.mul") {
				return xaBeX64Emit([]any{37, 0, 11}, s2)
			} else if alEqual(opstr, "v.fma") {
				s3a := xaBeX64Emit([]any{37, 0, 11}, s2)
				if alEqual(ety, "i16") {
					__th_1 := s3a
					__th_2 := xaBeX64Emit([]any{38, 11, 5, dC}, __th_1)
					__th_3 := xaBeX64Emit([]any{23, 0, 11}, __th_2)
					__th_4 := xaBeX64Emit([]any{38, 11, 5, alWrap((dC + 1))}, __th_3)
					__th_5 := xaBeX64Emit([]any{34, 11, 8}, __th_4)
					return xaBeX64Emit([]any{23, 0, 11}, __th_5)
				} else {
					__th_1 := s3a
					__th_2 := xaBeX64Emit([]any{ldIns, 11, 5, dC}, __th_1)
					return xaBeX64Emit([]any{23, 0, 11}, __th_2)
				}
			} else {
				__th_1 := s2
				__th_2 := xaBeX64Emit([]any{22, 0, 11}, __th_1)
				__th_3 := xaBeX64Emit([]any{4, 0, 0}, __th_2)
				__th_4 := xaBeX64Emit([]any{4, 11, -1}, __th_3)
				return xaBeX64Emit([]any{76, "e", 0, 11}, __th_4)
			}
		}()
		if alEqual(ety, "i8") {
			return xaBeX64Emit([]any{39, 5, dA, 0}, s3)
		} else if alEqual(ety, "i16") {
			__th_1 := s3
			__th_2 := xaBeX64Emit([]any{39, 5, dA, 0}, __th_1)
			__th_3 := xaBeX64Emit([]any{35, 0, 8}, __th_2)
			return xaBeX64Emit([]any{39, 5, alWrap((dA + 1)), 0}, __th_3)
		} else if alEqual(ety, "i32") {
			return xaBeX64Emit([]any{136, 5, dA, 0}, s3)
		} else {
			return xaBeX64Emit([]any{3, 5, dA, 0}, s3)
		}
	}
}

// Unroll scalar lane-by-lane emulation for SIMD ops without a baseline SSE2 instruction (e.g. v.cmpeq f64, i32/f32 ops).
func xaBeX64SimdLaneLoop(opstr any, ety any, idx any, lanes any, eb any, tmp0 any, tmp1 any, tmp2 any, tx any, t2 any, st any) any {
	if (idx >= lanes) {
		return st
	} else {
		off := alWrap((idx * eb))
		st1 := func() any {
			if (alEqual(ety, "f64") && alEqual(opstr, "v.cmpeq")) {
				lfR := xaBeX64NewLbl(".Lvf64cf_", st)
				lf := alHead(lfR)
				ldnR := xaBeX64NewLbl(".Lvf64cd_", alTail(lfR))
				ldn := alHead(ldnR)
				__th_1 := alTail(ldnR)
				__th_2 := xaBeX64Emit([]any{95, tx, 5, alWrap((tmp0 + off))}, __th_1)
				__th_3 := xaBeX64Emit([]any{95, t2, 5, alWrap((tmp1 + off))}, __th_2)
				__th_4 := xaBeX64Emit([]any{91, tx, t2}, __th_3)
				__th_5 := xaBeX64Emit([]any{5, "b", lf}, __th_4)
				__th_6 := xaBeX64Emit([]any{5, "ne", lf}, __th_5)
				__th_7 := xaBeX64Emit([]any{4, 11, -1}, __th_6)
				__th_8 := xaBeX64Emit([]any{7, ldn}, __th_7)
				__th_9 := xaBeX64Emit([]any{0, lf}, __th_8)
				__th_10 := xaBeX64Emit([]any{4, 11, 0}, __th_9)
				__th_11 := xaBeX64Emit([]any{0, ldn}, __th_10)
				return xaBeX64Emit([]any{3, 5, alWrap((tmp0 + off)), 11}, __th_11)
			} else {
				return xaBeX64SimdLaneStep(opstr, ety, off, tmp0, tmp1, tmp2, tx, t2, st)
			}
		}()
		return xaBeX64SimdLaneLoop(opstr, ety, alWrap((idx + 1)), lanes, eb, tmp0, tmp1, tmp2, tx, t2, st1)
	}
}

// Spill vector inputs into tmp0..tmp2, run scalar lane-by-lane emulation, and reload the 128-bit result.
func xaBeX64EmitVLaneOp(opstr any, d0Xloc any, vty any, opA any, opB any, opC any, locMap any, vmap any, fr any, dataMap any, st any) any {
	vi := xaBeX64VecInfo(vty)
	ety := nth(0, vi)
	lanes := nth(1, vi)
	eb := nth(2, vi)
	tmp0 := xaBeX64FrTmp0(fr)
	tmp1 := xaBeX64FrTmp1(fr)
	tmp2 := xaBeX64FrTmp2(fr)
	bx := func() any { if ((!(opB == nil)) && alEq(xaAirVOpTag(opB), alSym("var"))) { return xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr)) }; return -1 }()
	cx := func() any { if ((!(opC == nil)) && alEq(xaAirVOpTag(opC), alSym("var"))) { return xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVOpArg1(opC), locMap, vmap, fr)) }; return -1 }()
	tx := xaBeX64PickXmmTemp([]any{bx, cx})
	t2 := xaBeX64PickXmmTemp([]any{tx, bx, cx})
	isFl := (alEqual(ety, "f64") || alEqual(ety, "f32"))
	s0 := func() any {
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{12, 4, 32}, __th_1)
		__th_3 := xaBeX64Emit([]any{98, 4, 0, tx}, __th_2)
		return xaBeX64Emit([]any{98, 4, 16, t2}, __th_3)
	}()
	s1 := func() any { if alTruthy(isFl) { return s0 }; return xaBeX64Emit([]any{18, 0}, s0) }()
	s2 := func() any {
		__th_1 := s1
		__th_2 := xaBeX64LoadOpXmm(opA, tx, locMap, vmap, fr, dataMap, __th_1)
		__th_3 := xaBeX64Emit([]any{98, 5, tmp0, tx}, __th_2)
		__th_4 := xaBeX64LoadOpXmm(opB, tx, locMap, vmap, fr, dataMap, __th_3)
		return xaBeX64Emit([]any{98, 5, tmp1, tx}, __th_4)
	}()
	s3 := func() any {
		if (opC == nil) {
			return s2
		} else {
			__th_1 := s2
			__th_2 := xaBeX64LoadOpXmm(opC, tx, locMap, vmap, fr, dataMap, __th_1)
			return xaBeX64Emit([]any{98, 5, tmp2, tx}, __th_2)
		}
	}()
	s4 := xaBeX64SimdLaneLoop(opstr, ety, 0, lanes, eb, tmp0, tmp1, tmp2, tx, t2, s3)
	s5 := func() any { if alTruthy(isFl) { return s4 }; return xaBeX64Emit([]any{19, 0}, s4) }()
	s6 := func() any {
		__th_1 := s5
		__th_2 := xaBeX64Emit([]any{97, t2, 4, 16}, __th_1)
		__th_3 := xaBeX64Emit([]any{97, tx, 4, 0}, __th_2)
		return xaBeX64Emit([]any{12, 4, -32}, __th_3)
	}()
	dx := xaBeX64OpXmmId(d0Xloc)
	if (dx >= 0) {
		return xaBeX64Emit([]any{97, dx, 5, tmp0}, s6)
	} else {
		return xaBeX64MovXloc(d0Xloc, alCons(alSym("mem-simd"), tmp0), fr, s6)
	}
}

// Lower v.add, v.mul, and v.cmpeq using native SSE2 (addpd, mulpd, pcmpeqb) when available, else lane emulation.
func xaBeX64EmitVBinop(opstr any, d0Xloc any, args any, valtbl any, locMap any, vmap any, fr any, dataMap any, st any) any {
	opA := nth(0, args)
	opB := nth(1, args)
	vty := xaAirVOpType(opA, valtbl)
	vi := xaBeX64VecInfo(vty)
	ety := nth(0, vi)
	lanes := nth(1, vi)
	if (alEqual(opstr, "v.add") && alEqual(ety, "f64") && (lanes == 2)) {
		return xaBeX64EmitXmmBinopEx(99, d0Xloc, opA, opB, locMap, vmap, fr, dataMap, st, "f64", nil, true)
	} else if (alEqual(opstr, "v.mul") && alEqual(ety, "f64") && (lanes == 2)) {
		return xaBeX64EmitXmmBinopEx(100, d0Xloc, opA, opB, locMap, vmap, fr, dataMap, st, "f64", nil, true)
	} else if (alEqual(opstr, "v.cmpeq") && alEqual(ety, "i8") && (lanes == 16)) {
		return xaBeX64EmitXmmBinopEx(82, d0Xloc, opA, opB, locMap, vmap, fr, dataMap, st, "i64", nil, true)
	} else {
		return xaBeX64EmitVLaneOp(opstr, d0Xloc, vty, opA, opB, nil, locMap, vmap, fr, dataMap, st)
	}
}

// Find an allocated XMM operand, or report that it needs materialization.
func xaBeX64OpXmmReg(op any, locMap any, vmap any, fr any) any {
	if alEq(xaAirVOpTag(op), alSym("var")) {
		return xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr))
	} else {
		return -1
	}
}

// Emit the SSE2 fallback with private temporaries for its destructive multiply/add.
func xaBeX64EmitSoftFma(simd16P any, ety any, d0Xloc any, opA any, opB any, opC any, locMap any, vmap any, fr any, dataMap any, st any) any {
	f32P := alEqual(ety, "f32")
	dx := xaBeX64OpXmmId(d0Xloc)
	rD := func() any { if (dx >= 0) { return dx }; return xaBeX64PickXmmTemp(nil) }()
	bx := xaBeX64OpXmmReg(opB, locMap, vmap, fr)
	cx := xaBeX64OpXmmReg(opC, locMap, vmap, fr)
	t1 := xaBeX64PickXmmTemp([]any{rD, cx, bx})
	t2 := xaBeX64PickXmmTemp([]any{rD, t1, cx})
	tmp0 := xaBeX64FrTmp0(fr)
	tmp1 := xaBeX64FrTmp1(fr)
	tmp2 := xaBeX64FrTmp2(fr)
	s0 := func() any { if (dx < 0) { return xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5, tmp0, rD), st) }; return st }()
	s1 := func() any {
		__th_1 := s0
		__th_2 := xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5, tmp1, t1), __th_1)
		__th_3 := xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5, tmp2, t2), __th_2)
		__th_4 := xaBeX64LoadOpXmmTyped(opA, ety, t1, locMap, vmap, fr, dataMap, __th_3)
		__th_5 := xaBeX64LoadOpXmmTyped(opB, ety, t2, locMap, vmap, fr, dataMap, __th_4)
		return xaBeX64LoadOpXmmTyped(opC, ety, rD, locMap, vmap, fr, dataMap, __th_5)
	}()
	s2 := func() any {
		if alTruthy(f32P) {
			__th_1 := s1
			__th_2 := xaBeX64Emit([]any{116, t1, t1}, __th_1)
			__th_3 := xaBeX64Emit([]any{116, t2, t2}, __th_2)
			__th_4 := xaBeX64Emit([]any{116, rD, rD}, __th_3)
			__th_5 := xaBeX64Emit([]any{88, t1, t2}, __th_4)
			__th_6 := xaBeX64Emit([]any{86, rD, t1}, __th_5)
			return xaBeX64Emit([]any{117, rD, rD}, __th_6)
		} else if (!alTruthy(simd16P)) {
			__th_1 := s1
			__th_2 := xaBeX64Emit([]any{88, t1, t2}, __th_1)
			return xaBeX64Emit([]any{86, rD, t1}, __th_2)
		} else {
			__th_1 := s1
			__th_2 := xaBeX64Emit([]any{100, t1, t2}, __th_1)
			return xaBeX64Emit([]any{99, rD, t1}, __th_2)
		}
	}()
	s3 := func() any {
		__th_1 := s2
		__th_2 := xaBeX64Emit(xaBeX64XmmRestIns(fr, t2, 5, tmp2), __th_1)
		__th_3 := xaBeX64Emit(xaBeX64XmmRestIns(fr, t1, 5, tmp1), __th_2)
		return xaBeX64StoreXmm(d0Xloc, rD, fr, __th_3)
	}()
	if (dx < 0) {
		return xaBeX64Emit(xaBeX64XmmRestIns(fr, rD, 5, tmp0), s3)
	} else {
		return s3
	}
}

// Reuse allocated multiplicands and select scalar XMM or packed YMM FMA for the result.
// Borrow a register for a spilled input or when loading the addend would overwrite a multiplicand.
func xaBeX64EmitHwFma(packedP any, ety any, dst any, opA any, opB any, opC any, locMap any, vmap any, fr any, dataMap any, st any) any {
	dx := xaBeX64OpXmmId(dst)
	ax := xaBeX64OpXmmReg(opA, locMap, vmap, fr)
	bx := xaBeX64OpXmmReg(opB, locMap, vmap, fr)
	cx := xaBeX64OpXmmReg(opC, locMap, vmap, fr)
	rd := func() any { if (dx >= 0) { return dx }; return xaBeX64PickXmmTemp([]any{ax, bx, cx}) }()
	forbid := []any{rd, ax, bx, cx}
	saveA := ((ax < 0) || ((ax == rd) && (!(cx == rd))))
	ra := func() any { if alTruthy(saveA) { return xaBeX64PickXmmTemp(forbid) }; return ax }()
	sameAb := alAnd(saveA, func() any { return alEqual(opA, opB) })
	saveB := ((!alTruthy(sameAb)) && ((bx < 0) || ((bx == rd) && (!(cx == rd)))))
	rb := func() any {
		if alTruthy(sameAb) {
			return ra
		} else if alTruthy(saveB) {
			return xaBeX64PickXmmTemp(alCons(ra, forbid))
		} else {
			return bx
		}
	}()
	tmp0 := xaBeX64FrTmp0(fr)
	tmp1 := xaBeX64FrTmp1(fr)
	tmp2 := xaBeX64FrTmp2(fr)
	s0 := func() any { if (dx < 0) { return xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5, tmp0, rd), st) }; return st }()
	s1 := func() any {
		if alTruthy(saveA) {
			__th_1 := s0
			__th_2 := xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5, tmp1, ra), __th_1)
			return xaBeX64LoadOpXmmTyped(opA, ety, ra, locMap, vmap, fr, dataMap, __th_2)
		} else {
			return s0
		}
	}()
	s2 := func() any {
		if alTruthy(saveB) {
			__th_1 := s1
			__th_2 := xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5, tmp2, rb), __th_1)
			return xaBeX64LoadOpXmmTyped(opB, ety, rb, locMap, vmap, fr, dataMap, __th_2)
		} else {
			return s1
		}
	}()
	opc := func() any {
		if alTruthy(packedP) {
			if alEqual(ety, "f32") {
				return 125
			} else {
				return 110
			}
		} else if alEqual(ety, "f32") {
			return 162
		} else {
			return 161
		}
	}()
	s3 := func() any {
		__th_1 := s2
		__th_2 := xaBeX64LoadOpXmmTyped(opC, ety, rd, locMap, vmap, fr, dataMap, __th_1)
		return xaBeX64Emit([]any{opc, rd, ra, rb}, __th_2)
	}()
	s3a := func() any { if alTruthy(packedP) { return xaBeX64Emit([]any{105}, s3) }; return s3 }()
	s4 := func() any { if alTruthy(saveB) { return xaBeX64Emit(xaBeX64XmmRestIns(fr, rb, 5, tmp2), s3a) }; return s3a }()
	s5 := func() any { if alTruthy(saveA) { return xaBeX64Emit(xaBeX64XmmRestIns(fr, ra, 5, tmp1), s4) }; return s4 }()
	s6 := xaBeX64StoreXmm(dst, rd, fr, s5)
	if (dx < 0) {
		return xaBeX64Emit(xaBeX64XmmRestIns(fr, rd, 5, tmp0), s6)
	} else {
		return s6
	}
}

// Guard FMA3 with the existing CPU/OS feature flag and keep the SSE2 fallback out of the hot path.
func xaBeX64EmitHwFmaCore(simd16P any, ety any, dst any, opA any, opB any, opC any, locMap any, vmap any, fr any, dataMap any, st any) any {
	ls := xaBeX64NewLbl(".Lfmasf_", st)
	ld := xaBeX64NewLbl(".Lfmadn_", alTail(ls))
	s0 := func() any {
		__th_1 := alTail(ld)
		__th_2 := xaBeX64Emit([]any{16, 11, "rt_has_avx2_fma"}, __th_1)
		__th_3 := xaBeX64Emit([]any{28, 11, 11}, __th_2)
		__th_4 := xaBeX64Emit([]any{5, "e", alHead(ls)}, __th_3)
		__th_5 := xaBeX64EmitHwFma(simd16P, ety, dst, opA, opB, opC, locMap, vmap, fr, dataMap, __th_4)
		return xaBeX64Emit([]any{0, alHead(ld)}, __th_5)
	}()
	s1 := []any{[]any{[]any{0, alHead(ls)}}, nil, nth(2, s0)}
	s2 := func() any {
		if (alTruthy(simd16P) && alEqual(ety, "f32")) {
			return xaBeX64EmitVLaneOp(
				"v.fma",
				dst,
				[]any{alSym("vec"), alSym("f32"), 4},
				opA,
				opB,
				opC,
				locMap,
				vmap,
				fr,
				dataMap,
				s1,
			)
		} else {
			return xaBeX64EmitSoftFma(simd16P, ety, dst, opA, opB, opC, locMap, vmap, fr, dataMap, s1)
		}
	}()
	return []any{
		nth(0, s0),
		xaAppendFast(alCons([]any{7, alHead(ld)}, nth(0, s2)), nth(1, s0)),
		nth(2, s2),
	}
}

// Lower v.fma using runtime-checked FMA3 for (vec f64 2) and (vec f32 4), or lane emulation for other vector types.
func xaBeX64EmitVFma(d0Xloc any, args any, valtbl any, locMap any, vmap any, fr any, dataMap any, st any) any {
	opA := nth(0, args)
	opB := nth(1, args)
	opC := nth(2, args)
	vty := xaAirVOpType(opA, valtbl)
	vi := xaBeX64VecInfo(vty)
	ety := nth(0, vi)
	lanes := nth(1, vi)
	if ((alEqual(ety, "f64") && (lanes == 2)) || (alEqual(ety, "f32") && (lanes == 4))) {
		return xaBeX64EmitHwFmaCore(true, ety, d0Xloc, opA, opB, opC, locMap, vmap, fr, dataMap, st)
	} else {
		return xaBeX64EmitVLaneOp("v.fma", d0Xloc, vty, opA, opB, opC, locMap, vmap, fr, dataMap, st)
	}
}

// Extract the high-byte sign bit of each multi-byte lane from a pmovmskb result into consecutive low bits.
func xaBeX64PackMovemaskLoop(idx any, lanes any, eb any, rd any, tmp0 any, st any) any {
	if (idx >= lanes) {
		return st
	} else {
		st1 := func() any {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{2, 11, 5, tmp0}, __th_1)
			__th_3 := xaBeX64Emit([]any{35, 11, alWrap((alWrap((idx * eb)) + alWrap((eb - 1))))}, __th_2)
			return xaBeX64Emit([]any{31, 11, 1}, __th_3)
		}()
		return xaBeX64PackMovemaskLoop(
			alWrap((idx + 1)),
			lanes,
			eb,
			rd,
			tmp0,
			func() any {
				if (idx == 0) {
					return xaBeX64Emit([]any{25, rd, 11}, st1)
				} else {
					__th_1 := st1
					__th_2 := xaBeX64Emit([]any{34, 11, idx}, __th_1)
					return xaBeX64Emit([]any{25, rd, 11}, __th_2)
				}
			}(),
		)
	}
}

// Lower v.movemask via SSE2 `pmovmskb`, masking for sub-16-byte vectors or packing wider-lane sign bits.
func xaBeX64EmitVMovemask(d0Xloc any, srcOp any, valtbl any, locMap any, vmap any, fr any, dataMap any, st any) any {
	vty := xaAirVOpType(srcOp, valtbl)
	vi := xaBeX64VecInfo(vty)
	lanes := nth(1, vi)
	eb := nth(2, vi)
	dg := xaBeX64OpGprId(d0Xloc)
	t0 := func() any { if (dg >= 0) { return dg }; return xaBeX64PickGprTemp(nil) }()
	tx := xaBeX64PickXmmTemp(nil)
	tmp0 := xaBeX64FrTmp0(fr)
	tmp1 := xaBeX64FrTmp1(fr)
	s0 := func() any { if (dg < 0) { return xaBeX64Emit([]any{3, 5, tmp1, t0}, st) }; return st }()
	s1 := func() any {
		__th_1 := s0
		__th_2 := xaBeX64Emit([]any{98, 5, tmp0, tx}, __th_1)
		__th_3 := xaBeX64LoadOpXmm(srcOp, tx, locMap, vmap, fr, dataMap, __th_2)
		__th_4 := xaBeX64Emit([]any{84, t0, tx}, __th_3)
		return xaBeX64Emit([]any{97, tx, 5, tmp0}, __th_4)
	}()
	s2 := func() any {
		if (eb == 1) {
			lmask := alWrap((alWrap(alShl(1, lanes)) - 1))
			if (lanes < 16) {
				return xaBeX64Emit([]any{31, t0, lmask}, s1)
			} else {
				return s1
			}
		} else {
			__th_1 := s1
			__th_2 := xaBeX64Emit([]any{3, 5, tmp0, t0}, __th_1)
			__th_3 := xaBeX64Emit([]any{4, t0, 0}, __th_2)
			return xaBeX64PackMovemaskLoop(0, lanes, eb, t0, tmp0, __th_3)
		}
	}()
	s3 := xaBeX64StoreGpr(d0Xloc, t0, s2)
	if (dg < 0) {
		return xaBeX64Emit([]any{2, t0, 5, tmp1}, s3)
	} else {
		return s3
	}
}

// Emit one horizontal floating-point reduction step (add, mul, or NaN-propagating min/max) on XMM accumulators.
func xaBeX64SimdRedFloatStep(rop any, ety any, dX any, tx any, t2 any, st any) any {
	s0 := func() any {
		if alEqual(ety, "f32") {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{114, t2, 5, dX}, __th_1)
			return xaBeX64Emit([]any{116, t2, t2}, __th_2)
		} else {
			return xaBeX64Emit([]any{95, t2, 5, dX}, st)
		}
	}()
	if alEqual(rop, "mul") {
		return xaBeX64Emit([]any{88, tx, t2}, s0)
	} else if (alEqual(rop, "min") || alEqual(rop, "max")) {
		lskR := xaBeX64NewLbl(".Lvrfs_", s0)
		lsk := alHead(lskR)
		lcpR := xaBeX64NewLbl(".Lvrfc_", alTail(lskR))
		lcp := alHead(lcpR)
		cc := func() any { if alEqual(rop, "min") { return "ae" }; return "be" }()
		__th_1 := alTail(lcpR)
		__th_2 := xaBeX64Emit([]any{91, tx, tx}, __th_1)
		__th_3 := xaBeX64Emit([]any{5, "b", lsk}, __th_2)
		__th_4 := xaBeX64Emit([]any{91, t2, t2}, __th_3)
		__th_5 := xaBeX64Emit([]any{5, "b", lcp}, __th_4)
		__th_6 := xaBeX64Emit([]any{91, t2, tx}, __th_5)
		__th_7 := xaBeX64Emit([]any{5, cc, lsk}, __th_6)
		__th_8 := xaBeX64Emit([]any{0, lcp}, __th_7)
		__th_9 := xaBeX64Emit([]any{94, tx, t2}, __th_8)
		return xaBeX64Emit([]any{0, lsk}, __th_9)
	} else {
		return xaBeX64Emit([]any{86, tx, t2}, s0)
	}
}

// Unroll horizontal floating-point vector reduction across lanes 1..N-1.
func xaBeX64SimdRedFloatLoop(rop any, ety any, idx any, lanes any, eb any, tmp0 any, tx any, t2 any, st any) any {
	if (idx >= lanes) {
		return st
	} else {
		return xaBeX64SimdRedFloatLoop(
			rop,
			ety,
			alWrap((idx + 1)),
			lanes,
			eb,
			tmp0,
			tx,
			t2,
			xaBeX64SimdRedFloatStep(rop, ety, alWrap((tmp0 + alWrap((idx * eb)))), tx, t2, st),
		)
	}
}

// Unroll horizontal integer vector reduction (add/mul/and/or/xor/signed min/max) across lanes 1..N-1.
func xaBeX64SimdRedIntLoop(rop any, ety any, idx any, lanes any, eb any, tmp0 any, rAcc any, st any) any {
	if (idx >= lanes) {
		return st
	} else {
		dX := alWrap((tmp0 + alWrap((idx * eb))))
		s1 := func() any {
			if alEqual(ety, "i8") {
				return xaBeX64Emit([]any{38, 11, 5, dX}, st)
			} else if alEqual(ety, "i16") {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{38, 11, 5, dX}, __th_1)
				__th_3 := xaBeX64Emit([]any{18, rAcc}, __th_2)
				__th_4 := xaBeX64Emit([]any{38, rAcc, 5, alWrap((dX + 1))}, __th_3)
				__th_5 := xaBeX64Emit([]any{34, rAcc, 8}, __th_4)
				__th_6 := xaBeX64Emit([]any{25, 11, rAcc}, __th_5)
				return xaBeX64Emit([]any{19, rAcc}, __th_6)
			} else if alEqual(ety, "i32") {
				return xaBeX64Emit([]any{135, 11, 5, dX}, st)
			} else {
				return xaBeX64Emit([]any{2, 11, 5, dX}, st)
			}
		}()
		sh := func() any {
			if alEqual(ety, "i8") {
				return 56
			} else if alEqual(ety, "i16") {
				return 48
			} else if alEqual(ety, "i32") {
				return 32
			} else {
				return 0
			}
		}()
		s2 := func() any {
			if ((alEqual(rop, "min") || alEqual(rop, "max")) && (sh > 0)) {
				__th_1 := s1
				__th_2 := xaBeX64Emit([]any{34, 11, sh}, __th_1)
				return xaBeX64Emit([]any{36, 11, sh}, __th_2)
			} else {
				return s1
			}
		}()
		s3 := func() any {
			if alEqual(rop, "mul") {
				return xaBeX64Emit([]any{37, rAcc, 11}, s2)
			} else if alEqual(rop, "and") {
				return xaBeX64Emit([]any{26, rAcc, 11}, s2)
			} else if alEqual(rop, "or") {
				return xaBeX64Emit([]any{25, rAcc, 11}, s2)
			} else if alEqual(rop, "xor") {
				return xaBeX64Emit([]any{27, rAcc, 11}, s2)
			} else if alEqual(rop, "min") {
				__th_1 := s2
				__th_2 := xaBeX64Emit([]any{22, 11, rAcc}, __th_1)
				return xaBeX64Emit([]any{76, "l", rAcc, 11}, __th_2)
			} else if alEqual(rop, "max") {
				__th_1 := s2
				__th_2 := xaBeX64Emit([]any{22, 11, rAcc}, __th_1)
				return xaBeX64Emit([]any{76, "g", rAcc, 11}, __th_2)
			} else {
				return xaBeX64Emit([]any{23, rAcc, 11}, s2)
			}
		}()
		return xaBeX64SimdRedIntLoop(rop, ety, alWrap((idx + 1)), lanes, eb, tmp0, rAcc, s3)
	}
}

// Lower v.reduce by spilling the vector to tmp0 and folding all lanes into a scalar GPR or XMM result.
func xaBeX64EmitVReduce(d0Xloc any, args any, valtbl any, locMap any, vmap any, fr any, dataMap any, st any) any {
	a0 := alHead(args)
	hasRop := (pairp(args) && alEq(xaAirVOpTag(a0), alSym("imm-sym")))
	rop := func() any { if alTruthy(hasRop) { return stringDowncase(xaAirVOpArg1(a0)) }; return "add" }()
	rem := func() any { if alTruthy(hasRop) { return alTail(args) }; return args }()
	hasTy := (pairp(rem) && alEq(xaAirVOpTag(alHead(rem)), alSym("imm-type")))
	srcOp := func() any { if alTruthy(hasTy) { return nth(1, rem) }; return alHead(rem) }()
	vty := xaAirVOpType(srcOp, valtbl)
	vi := xaBeX64VecInfo(vty)
	ety := nth(0, vi)
	lanes := nth(1, vi)
	eb := nth(2, vi)
	isFl := (alEqual(ety, "f64") || alEqual(ety, "f32"))
	tmp0 := xaBeX64FrTmp0(fr)
	tmp1 := xaBeX64FrTmp1(fr)
	tx := func() any { if (xaBeX64OpXmmId(d0Xloc) >= 0) { return xaBeX64OpXmmId(d0Xloc) }; return xaBeX64PickXmmTemp(nil) }()
	if alTruthy(isFl) {
		dx := xaBeX64OpXmmId(d0Xloc)
		t2 := xaBeX64PickXmmTemp([]any{tx})
		s0 := func() any { if (dx < 0) { return xaBeX64Emit([]any{98, 5, tmp1, tx}, st) }; return st }()
		s1 := func() any {
			__th_1 := s0
			__th_2 := xaBeX64Emit([]any{12, 4, 16}, __th_1)
			__th_3 := xaBeX64Emit([]any{98, 4, 0, t2}, __th_2)
			__th_4 := xaBeX64LoadOpXmm(srcOp, tx, locMap, vmap, fr, dataMap, __th_3)
			return xaBeX64Emit([]any{98, 5, tmp0, tx}, __th_4)
		}()
		s2 := func() any {
			if alEqual(ety, "f32") {
				__th_1 := s1
				return xaBeX64Emit([]any{116, tx, tx}, __th_1)
			} else {
				return s1
			}
		}()
		s3 := xaBeX64SimdRedFloatLoop(rop, ety, 1, lanes, eb, tmp0, tx, t2, s2)
		s4 := func() any { if alEqual(ety, "f32") { return xaBeX64Emit([]any{117, tx, tx}, s3) }; return s3 }()
		s5 := func() any {
			__th_1 := s4
			__th_2 := xaBeX64Emit([]any{97, t2, 4, 0}, __th_1)
			__th_3 := xaBeX64Emit([]any{12, 4, -16}, __th_2)
			return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3)
		}()
		if (dx < 0) {
			return xaBeX64Emit([]any{97, tx, 5, tmp1}, s5)
		} else {
			return s5
		}
	} else {
		dg := xaBeX64OpGprId(d0Xloc)
		rd := func() any { if (dg >= 0) { return dg }; return xaBeX64PickGprTemp(nil) }()
		s0 := func() any { if (dg < 0) { return xaBeX64Emit([]any{3, 5, tmp1, rd}, st) }; return st }()
		s1 := func() any {
			__th_1 := s0
			__th_2 := xaBeX64Emit([]any{12, 4, 16}, __th_1)
			__th_3 := xaBeX64Emit([]any{98, 4, 0, tx}, __th_2)
			__th_4 := xaBeX64LoadOpXmm(srcOp, tx, locMap, vmap, fr, dataMap, __th_3)
			__th_5 := xaBeX64Emit([]any{98, 5, tmp0, tx}, __th_4)
			__th_6 := xaBeX64Emit([]any{97, tx, 4, 0}, __th_5)
			return xaBeX64Emit([]any{12, 4, -16}, __th_6)
		}()
		s2 := func() any {
			if alEqual(ety, "i8") {
				return xaBeX64Emit([]any{38, rd, 5, tmp0}, s1)
			} else if alEqual(ety, "i16") {
				__th_1 := s1
				__th_2 := xaBeX64Emit([]any{38, rd, 5, tmp0}, __th_1)
				__th_3 := xaBeX64Emit([]any{38, 11, 5, alWrap((tmp0 + 1))}, __th_2)
				__th_4 := xaBeX64Emit([]any{34, 11, 8}, __th_3)
				return xaBeX64Emit([]any{25, rd, 11}, __th_4)
			} else if alEqual(ety, "i32") {
				return xaBeX64Emit([]any{135, rd, 5, tmp0}, s1)
			} else {
				return xaBeX64Emit([]any{2, rd, 5, tmp0}, s1)
			}
		}()
		sh := func() any {
			if alEqual(ety, "i8") {
				return 56
			} else if alEqual(ety, "i16") {
				return 48
			} else if alEqual(ety, "i32") {
				return 32
			} else {
				return 0
			}
		}()
		s2b := func() any {
			if ((alEqual(rop, "min") || alEqual(rop, "max")) && (sh > 0)) {
				__th_1 := s2
				__th_2 := xaBeX64Emit([]any{34, rd, sh}, __th_1)
				return xaBeX64Emit([]any{36, rd, sh}, __th_2)
			} else {
				return s2
			}
		}()
		s3 := xaBeX64SimdRedIntLoop(rop, ety, 1, lanes, eb, tmp0, rd, s2b)
		s4 := xaBeX64WrapRegWidth(rd, ety, true, s3)
		s5 := xaBeX64StoreGpr(d0Xloc, rd, s4)
		if (dg < 0) {
			return xaBeX64Emit([]any{2, rd, 5, tmp1}, s5)
		} else {
			return s5
		}
	}
}

// Test whether an AIR opcode name is one of the 10 integer comparison ops (l.eq..l.uge).
func xaBeX64CmpOpP(opstr any) any {
	n := alLen(opstr)
	if ((n < 4) || (n > 5) || (!(alAt(opstr, 0) == 108))) {
		return nil
	} else {
		__xar_case_k := alAt(opstr, 2)
		switch __xar_case_k {
		case 101:
			return alEqual(opstr, "l.eq")
		case 110:
			return alEqual(opstr, "l.ne")
		case 108:
			return (alEqual(opstr, "l.lt") || alEqual(opstr, "l.le"))
		case 103:
			return (alEqual(opstr, "l.gt") || alEqual(opstr, "l.ge"))
		case 117:
			return (alEqual(opstr, "l.ult") ||
				alEqual(opstr, "l.ule") ||
				alEqual(opstr, "l.ugt") ||
				alEqual(opstr, "l.uge"))
		default:
			return nil
		}
	}
}

// Map an AIR integer comparison opcode to its x86-64 condition code string (e, ne, l, le, g, ge, b, be, a, ae).
func xaBeX64CmpOpCc(opstr any) any {
	if alEqual(opstr, "l.eq") {
		return "e"
	} else if alEqual(opstr, "l.ne") {
		return "ne"
	} else if alEqual(opstr, "l.lt") {
		return "l"
	} else if alEqual(opstr, "l.le") {
		return "le"
	} else if alEqual(opstr, "l.gt") {
		return "g"
	} else if alEqual(opstr, "l.ge") {
		return "ge"
	} else if alEqual(opstr, "l.ult") {
		return "b"
	} else if alEqual(opstr, "l.ule") {
		return "be"
	} else if alEqual(opstr, "l.ugt") {
		return "a"
	} else {
		return "ae"
	}
}

// Return an operand's allocated GPR id if it is a GPR-resident vreg, or -1.
func xaBeX64SelOpGpr(op any, locMap any, vmap any, fr any) any {
	if alEq(xaAirVOpTag(op), alSym("var")) {
		return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr))
	} else {
		return -1
	}
}

// Check whether a select arm can feed branchless cmovcc (either a constant or a GPR-resident vreg).
func xaBeX64SelArmOkP(op any, locMap any, vmap any, fr any) any {
	return ((!(alEq(xaAirVOpTag(op), alSym("var")))) || (xaBeX64SelOpGpr(op, locMap, vmap, fr) >= 0))
}

// Check whether materializing a constant operand leaves RFLAGS untouched (avoiding `add` on string tags).
func xaBeX64ConstFlagsSafeP(op any) any {
	tag := xaAirVOpTag(op)
	return (alEq(tag, alSym("imm-nil")) ||
		alEq(tag, alSym("imm-t")) ||
		alEq(tag, alSym("imm-i")) ||
		alEq(tag, alSym("imm-sym")) ||
		(alEq(tag, alSym("imm-str")) && (alLen(xaAirVOpArg1(op)) == 0)))
}

// Load a select arm (already in a GPR or constant) into a target GPR for branchless cmov setup.
func xaBeX64EmitSelLoadGpr(op any, reg any, gprId any, dataMap any, st any) any {
	if (gprId >= 0) {
		if (reg == gprId) {
			return st
		} else {
			return xaBeX64Emit([]any{1, reg, gprId}, st)
		}
	} else {
		return xaBeX64LoadConstReg(op, reg, nil, dataMap, st)
	}
}

// Emit the minimal branchless `cmovcc` sequence given RFLAGS set from the select condition and aliasing info.
func xaBeX64EmitSelCmov(dg any, opT any, tg any, opF any, fg any, dataMap any, st any) any {
	if ((dg == tg) && (dg == fg)) {
		return st
	} else if (dg == tg) {
		st1 := func() any { if (fg >= 0) { return st }; return xaBeX64LoadConstReg(opF, 11, nil, dataMap, st) }()
		return xaBeX64Emit([]any{76, "e", dg, func() any { if (fg >= 0) { return fg }; return 11 }()}, st1)
	} else if (dg == fg) {
		st1 := func() any { if (tg >= 0) { return st }; return xaBeX64LoadConstReg(opT, 11, nil, dataMap, st) }()
		return xaBeX64Emit([]any{76, "ne", dg, func() any { if (tg >= 0) { return tg }; return 11 }()}, st1)
	} else {
		st1 := xaBeX64EmitSelLoadGpr(opF, dg, fg, dataMap, st)
		st2 := func() any { if (tg >= 0) { return st1 }; return xaBeX64LoadConstReg(opT, 11, nil, dataMap, st1) }()
		return xaBeX64Emit([]any{76, "ne", dg, func() any { if (tg >= 0) { return tg }; return 11 }()}, st2)
	}
}

// Fallback lowering for l.select using a conditional branch when operands are spilled, XMM, or flag-clobbering.
func xaBeX64EmitSelBranch(d0Xloc any, opC any, opT any, opF any, locMap any, vmap any, fr any, dataMap any, st any) any {
	lfR := xaBeX64NewLbl(".Lself_", st)
	lf := alHead(lfR)
	ldnR := xaBeX64NewLbl(".Lseldn_", alTail(lfR))
	ldn := alHead(ldnR)
	__th_1 := alTail(ldnR)
	__th_2 := xaBeX64LoadOpGpr(opC, 11, locMap, vmap, fr, nil, dataMap, __th_1)
	__th_3 := xaBeX64Emit([]any{28, 11, 11}, __th_2)
	__th_4 := xaBeX64Emit([]any{5, "e", lf}, __th_3)
	__th_5 := xaBeX64MoveOpToXloc(d0Xloc, opT, locMap, vmap, fr, nil, dataMap, __th_4)
	__th_6 := xaBeX64Emit([]any{7, ldn}, __th_5)
	__th_7 := xaBeX64Emit([]any{0, lf}, __th_6)
	__th_8 := xaBeX64MoveOpToXloc(d0Xloc, opF, locMap, vmap, fr, nil, dataMap, __th_7)
	return xaBeX64Emit([]any{0, ldn}, __th_8)
}

// Lower l.select: use branchless `test` + `cmovcc` when safe (handling dst==cond/true/false aliases), else branch.
func xaBeX64EmitSelect(d0Xloc any, opC any, opT any, opF any, locMap any, vmap any, fr any, dataMap any, st any) any {
	dg := xaBeX64OpGprId(d0Xloc)
	if (!((dg >= 0) &&
		alTruthy(xaBeX64SelArmOkP(opT, locMap, vmap, fr)) &&
		alTruthy(xaBeX64SelArmOkP(opF, locMap, vmap, fr)))) {
		return xaBeX64EmitSelBranch(d0Xloc, opC, opT, opF, locMap, vmap, fr, dataMap, st)
	} else {
		tg := xaBeX64SelOpGpr(opT, locMap, vmap, fr)
		fg := xaBeX64SelOpGpr(opF, locMap, vmap, fr)
		cg := xaBeX64SelOpGpr(opC, locMap, vmap, fr)
		safeT := alOr((tg >= 0), func() any { return xaBeX64ConstFlagsSafeP(opT) })
		safeF := alOr((fg >= 0), func() any { return xaBeX64ConstFlagsSafeP(opF) })
		if (alTruthy(safeT) && alTruthy(safeF)) {
			st1 := func() any {
				if (cg >= 0) {
					return xaBeX64Emit([]any{28, cg, cg}, st)
				} else {
					__th_1 := st
					__th_2 := xaBeX64LoadOpGpr(opC, 11, locMap, vmap, fr, nil, dataMap, __th_1)
					return xaBeX64Emit([]any{28, 11, 11}, __th_2)
				}
			}()
			return xaBeX64EmitSelCmov(dg, opT, tg, opF, fg, dataMap, st1)
		} else if ((cg >= 0) && (!(cg == dg))) {
			if ((dg == tg) && (dg == fg)) {
				return st
			} else if (dg == tg) {
				st1 := func() any { if (fg >= 0) { return st }; return xaBeX64LoadConstReg(opF, 11, nil, dataMap, st) }()
				__th_1 := st1
				__th_2 := xaBeX64Emit([]any{28, cg, cg}, __th_1)
				return xaBeX64Emit([]any{76, "e", dg, func() any { if (fg >= 0) { return fg }; return 11 }()}, __th_2)
			} else if (dg == fg) {
				st1 := func() any { if (tg >= 0) { return st }; return xaBeX64LoadConstReg(opT, 11, nil, dataMap, st) }()
				__th_1 := st1
				__th_2 := xaBeX64Emit([]any{28, cg, cg}, __th_1)
				return xaBeX64Emit([]any{76, "ne", dg, func() any { if (tg >= 0) { return tg }; return 11 }()}, __th_2)
			} else {
				st1 := xaBeX64EmitSelLoadGpr(opF, dg, fg, dataMap, st)
				st2 := func() any { if (tg >= 0) { return st1 }; return xaBeX64LoadConstReg(opT, 11, nil, dataMap, st1) }()
				__th_1 := st2
				__th_2 := xaBeX64Emit([]any{28, cg, cg}, __th_1)
				return xaBeX64Emit([]any{76, "ne", dg, func() any { if (tg >= 0) { return tg }; return 11 }()}, __th_2)
			}
		} else {
			return xaBeX64EmitSelBranch(d0Xloc, opC, opT, opF, locMap, vmap, fr, dataMap, st)
		}
	}
}

// Emit unrolled 8-byte load/store pairs (rsi -> rdi via r11) for small constant-length l.memcpy.
func xaBeX64EmitMemcpyImmQwords(off any, rem any, st any) any {
	if (rem < 8) {
		return alCons(off, st)
	} else {
		return xaBeX64EmitMemcpyImmQwords(
			alWrap((off + 8)),
			alWrap((rem - 8)),
			func() any {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{2, 11, 6, off}, __th_1)
				return xaBeX64Emit([]any{3, 7, off, 11}, __th_2)
			}(),
		)
	}
}

// Emit unrolled 1-byte load/store pairs for trailing bytes (<4) of a constant-length l.memcpy.
func xaBeX64EmitMemcpyImmBytes(off any, rem any, st any) any {
	if (rem <= 0) {
		return st
	} else {
		return xaBeX64EmitMemcpyImmBytes(
			alWrap((off + 1)),
			alWrap((rem - 1)),
			func() any {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{38, 11, 6, off}, __th_1)
				return xaBeX64Emit([]any{39, 7, off, 11}, __th_2)
			}(),
		)
	}
}

// Emit a fully unrolled 8B/4B/1B copy sequence for constant l.memcpy lengths <= 64 bytes.
func xaBeX64EmitMemcpyImm(off any, rem any, st any) any {
	qr := xaBeX64EmitMemcpyImmQwords(off, rem, st)
	off1 := alHead(qr)
	st1 := alTail(qr)
	rem1 := (rem & 7)
	has4 := (rem1 >= 4)
	st2 := func() any {
		if alTruthy(has4) {
			__th_1 := st1
			__th_2 := xaBeX64Emit([]any{135, 11, 6, off1}, __th_1)
			return xaBeX64Emit([]any{136, 7, off1, 11}, __th_2)
		} else {
			return st1
		}
	}()
	off2 := func() any { if alTruthy(has4) { return alWrap((off1 + 4)) }; return off1 }()
	rem2 := func() any { if alTruthy(has4) { return alWrap((rem1 - 4)) }; return rem1 }()
	return xaBeX64EmitMemcpyImmBytes(off2, rem2, st2)
}

// XMM register id of a vector var operand, or -1 (a spilled vreg or a constant).
func xaBeX64VOpXid(op any, locMap any, vmap any, fr any) any {
	if (pairp(op) && alEq(xaAirVOpTag(op), alSym("var"))) {
		return xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr))
	} else {
		return -1
	}
}

// Byte width of an AIR vector type, or 0 for a non-vector type.
func xaBeX64VBytes(vty any) any {
	if (pairp(vty) && alEq(alHead(vty), alSym("vec"))) {
		return nth(3, xaBeX64VecInfo(vty))
	} else {
		return 0
	}
}

// Resolve a register-resident SIMD address `base + off` (base in a GPR) to `(list base-reg disp st)`: an i32
// immediate offset folds into the displacement, a GPR offset is summed into scratch r11 with one lea. Returns nil
// when the base or offset is not register-resident, leaving the memory-staged lowering to handle it.
func xaBeX64VAddr(opBase any, opOff any, locMap any, vmap any, fr any, st any) any {
	bg := xaBeX64SelOpGpr(opBase, locMap, vmap, fr)
	if (bg < 0) {
		return nil
	} else if (alEq(xaAirVOpTag(opOff), alSym("imm-i")) && alTruthy(xaBeX64I32Fits(xaAirVOpArg1(opOff)))) {
		return []any{bg, xaAirVOpArg1(opOff), st}
	} else {
		og := xaBeX64SelOpGpr(opOff, locMap, vmap, fr)
		if ((og < 0) || (og == 4)) {
			return nil
		} else {
			return []any{11, 0, xaBeX64Emit([]any{148, 11, bg, og, 0, 0}, st)}
		}
	}
}

// Opcode of a register-resident vector binop: 3-operand VEX for 32-byte vectors (AVX/AVX2) and 2-address SSE2/SSE
// for 16-byte vectors; nil for a lane type without a native form (the lane-emulation lowering handles it).
func xaBeX64VBinopOpc(opstr any, ety any, tb any) any {
	if (tb == 32) {
		if alEqual(opstr, "v.add") {
			if alEqual(ety, "f64") {
				return 108
			} else if alEqual(ety, "f32") {
				return 123
			} else if alEqual(ety, "i32") {
				return 129
			} else if alEqual(ety, "i64") {
				return 172
			} else {
				return nil
			}
		} else if alEqual(opstr, "v.mul") {
			if alEqual(ety, "f64") {
				return 109
			} else if alEqual(ety, "f32") {
				return 124
			} else if alEqual(ety, "i32") {
				return 130
			} else {
				return nil
			}
		} else if alEqual(opstr, "v.cmpeq") {
			if alEqual(ety, "i8") {
				return 131
			} else {
				return nil
			}
		} else if alEqual(opstr, "v.or") {
			return 174
		} else {
			return nil
		}
	} else if (tb == 16) {
		if alEqual(opstr, "v.add") {
			if alEqual(ety, "f64") {
				return 99
			} else if alEqual(ety, "f32") {
				return 169
			} else if alEqual(ety, "i32") {
				return 154
			} else {
				return nil
			}
		} else if alEqual(opstr, "v.mul") {
			if alEqual(ety, "f64") {
				return 100
			} else if alEqual(ety, "f32") {
				return 170
			} else {
				return nil
			}
		} else if alEqual(opstr, "v.cmpeq") {
			if alEqual(ety, "i8") {
				return 82
			} else {
				return nil
			}
		} else if alEqual(opstr, "v.or") {
			return 83
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Register-resident vector binop: 32-byte forms are 3-operand VEX; 16-byte forms are 2-address SSE, computing
// `a op b` in place when dst = a, after a register copy when dst is distinct, and commuted for integer lanes or the
// bitwise `v.or` when dst = b (float arithmetic keeps the `a op b` operand order, so NaN-payload selection matches
// the scalar path).
func xaBeX64VFastBinop(opstr any, args any, d0Xloc any, d0Ty any, valtbl any, locMap any, vmap any, fr any, st any) any {
	opA := nth(0, args)
	opB := nth(1, args)
	vty := xaAirVOpType(opA, valtbl)
	vi := xaBeX64VecInfo(vty)
	ety := nth(0, vi)
	tb := xaBeX64VBytes(vty)
	opc := xaBeX64VBinopOpc(opstr, ety, tb)
	dx := xaBeX64OpXmmId(d0Xloc)
	ax := xaBeX64VOpXid(opA, locMap, vmap, fr)
	bx := xaBeX64VOpXid(opB, locMap, vmap, fr)
	if ((opc == nil) || (dx < 0) || (ax < 0) || (bx < 0)) {
		return nil
	} else if (tb == 32) {
		return xaBeX64Emit([]any{opc, dx, ax, bx}, st)
	} else if (dx == ax) {
		return xaBeX64Emit([]any{opc, dx, bx}, st)
	} else if (!(dx == bx)) {
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{152, dx, ax}, __th_1)
		return xaBeX64Emit([]any{opc, dx, bx}, __th_2)
	} else if (alTruthy(xaBeX64VFloatP(ety)) && (!(alEqual(opstr, "v.or")))) {
		return nil
	} else {
		return xaBeX64Emit([]any{opc, dx, ax}, st)
	}
}

// Whether a vector lane element type is floating point.
func xaBeX64VFloatP(ety any) any {
	return (alEqual(ety, "f64") || alEqual(ety, "f32"))
}

// Register-resident 32-byte `v.fma` (dst = a*b + c) as `vfmadd231` accumulating into the addend's register: the RA
// ties dst to c, otherwise c is first copied into a distinct dst. The 231 form keeps the operand order of the
// reference kernels (and of their NaN-payload selection). When the RA gives dst a dying multiplicand's register
// instead (c stays live), `vfmadd213` computes the same single-rounding a*b + c in place.
func xaBeX64VFastFma(args any, d0Xloc any, d0Ty any, locMap any, vmap any, fr any, st any) any {
	vi := xaBeX64VecInfo(d0Ty)
	ety := nth(0, vi)
	tb := nth(3, vi)
	opc := func() any {
		if (tb == 32) {
			if alEqual(ety, "f64") {
				return 110
			} else if alEqual(ety, "f32") {
				return 125
			} else {
				return nil
			}
		} else {
			return nil
		}
	}()
	opc213 := func() any { if alEqual(ety, "f64") { return 175 }; return 176 }()
	dx := xaBeX64OpXmmId(d0Xloc)
	ax := xaBeX64VOpXid(nth(0, args), locMap, vmap, fr)
	bx := xaBeX64VOpXid(nth(1, args), locMap, vmap, fr)
	cx := xaBeX64VOpXid(nth(2, args), locMap, vmap, fr)
	if ((opc == nil) || (dx < 0) || (ax < 0) || (bx < 0) || (cx < 0)) {
		return nil
	} else if (dx == cx) {
		return xaBeX64Emit([]any{opc, dx, ax, bx}, st)
	} else if (dx == ax) {
		return xaBeX64Emit([]any{opc213, dx, bx, cx}, st)
	} else if (dx == bx) {
		return xaBeX64Emit([]any{opc213, dx, ax, cx}, st)
	} else {
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{164, dx, cx}, __th_1)
		return xaBeX64Emit([]any{opc, dx, ax, bx}, __th_2)
	}
}

// Register-resident `v.broadcast`: a zero splat is the xor idiom; 32-byte f64/f32/i8 splats are AVX2
// vbroadcastsd/vbroadcastss/vpbroadcastb from a register; a 16-byte i8 splat multiplies the low byte by 0x01010101
// in r11 and pshufd-replicates the dword; a 16-byte f64 splat is unpcklpd. Other forms return nil.
func xaBeX64VFastBroadcast(srcOp any, d0Xloc any, d0Ty any, locMap any, vmap any, fr any, st any) any {
	vi := xaBeX64VecInfo(d0Ty)
	ety := nth(0, vi)
	tb := nth(3, vi)
	dx := xaBeX64OpXmmId(d0Xloc)
	tag := xaAirVOpTag(srcOp)
	zeroP := ((alEq(tag, alSym("imm-i")) && alEqual(xaAirVOpArg1(srcOp), 0)) ||
		(alEq(tag, alSym("imm-f")) && alEqual(xaAirVOpArg1(srcOp), "0.0")))
	if (dx < 0) {
		return nil
	} else if alTruthy(zeroP) {
		if (tb == 32) {
			return xaBeX64Emit([]any{113, dx, dx, dx}, st)
		} else if (tb == 16) {
			return xaBeX64Emit([]any{168, dx, dx}, st)
		} else {
			return nil
		}
	} else if ((tb == 32) && (alEqual(ety, "f64") || alEqual(ety, "f32"))) {
		sx := xaBeX64VOpXid(srcOp, locMap, vmap, fr)
		if (sx < 0) {
			return nil
		} else {
			return xaBeX64Emit(
				[]any{func() any { if alEqual(ety, "f64") { return 165 }; return 166 }(), dx, sx},
				st,
			)
		}
	} else if ((tb == 32) && alEqual(ety, "i8")) {
		sg := xaBeX64SelOpGpr(srcOp, locMap, vmap, fr)
		if (sg < 0) {
			return nil
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{79, dx, sg}, __th_1)
			return xaBeX64Emit([]any{133, dx, dx}, __th_2)
		}
	} else if ((tb == 16) && alEqual(ety, "i8")) {
		sg := xaBeX64SelOpGpr(srcOp, locMap, vmap, fr)
		if (sg < 0) {
			return nil
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{1, 11, sg}, __th_1)
			__th_3 := xaBeX64Emit([]any{31, 11, 255}, __th_2)
			__th_4 := xaBeX64Emit([]any{77, 11, 11, 16843009}, __th_3)
			__th_5 := xaBeX64Emit([]any{79, dx, 11}, __th_4)
			return xaBeX64Emit([]any{155, dx, dx, 0}, __th_5)
		}
	} else if ((tb == 16) && alEqual(ety, "f64")) {
		sx := xaBeX64VOpXid(srcOp, locMap, vmap, fr)
		if (sx < 0) {
			return nil
		} else if (sx == dx) {
			return xaBeX64Emit([]any{101, dx, dx}, st)
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{152, dx, sx}, __th_1)
			return xaBeX64Emit([]any{101, dx, dx}, __th_2)
		}
	} else if ((tb == 16) && alEqual(ety, "f32")) {
		sx := xaBeX64VOpXid(srcOp, locMap, vmap, fr)
		if (sx < 0) {
			return nil
		} else {
			return xaBeX64Emit([]any{155, dx, sx, 0}, st)
		}
	} else {
		return nil
	}
}

// Register-resident SIMD lowering (the hot path of the runtime vector kernels): vector operands in XMM/YMM
// registers and addresses as a base GPR plus an i32 immediate or a GPR offset, so each v.* op is one or two
// instructions with no stack staging. Returns nil when an operand is spilled or a form has no native encoding;
// the caller then uses the memory-staged 128-bit lowering, and fails closed for 256-bit vectors.
func xaBeX64EmitVFast(opstr any, args any, d0Xloc any, d0Ty any, valtbl any, locMap any, vmap any, fr any, st any) any {
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	if alEqual(opstr, "v.load") {
		vi := xaBeX64VecInfo(d0Ty)
		fl := xaBeX64VFloatP(nth(0, vi))
		tb := nth(3, vi)
		dx := xaBeX64OpXmmId(d0Xloc)
		opc := func() any {
			if (tb == 32) {
				if alTruthy(fl) {
					return 106
				} else {
					return 127
				}
			} else if (tb == 16) {
				if alTruthy(fl) {
					return 97
				} else {
					return 81
				}
			} else {
				return nil
			}
		}()
		ad := func() any { if ((opc == nil) || (dx < 0)) { return nil }; return xaBeX64VAddr(nth(0, rem), nth(1, rem), locMap, vmap, fr, st) }()
		if (ad == nil) {
			return nil
		} else {
			return xaBeX64Emit([]any{opc, dx, nth(0, ad), nth(1, ad)}, nth(2, ad))
		}
	} else if alEqual(opstr, "v.store") {
		vty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return xaAirVOpType(nth(2, rem), valtbl) }()
		vi := xaBeX64VecInfo(vty)
		fl := xaBeX64VFloatP(nth(0, vi))
		tb := xaBeX64VBytes(vty)
		sx := xaBeX64VOpXid(nth(2, rem), locMap, vmap, fr)
		opc := func() any {
			if (tb == 32) {
				if alTruthy(fl) {
					return 107
				} else {
					return 128
				}
			} else if (tb == 16) {
				if alTruthy(fl) {
					return 98
				} else {
					return 151
				}
			} else {
				return nil
			}
		}()
		ad := func() any { if ((opc == nil) || (sx < 0)) { return nil }; return xaBeX64VAddr(nth(0, rem), nth(1, rem), locMap, vmap, fr, st) }()
		if (ad == nil) {
			return nil
		} else {
			return xaBeX64Emit([]any{opc, nth(0, ad), nth(1, ad), sx}, nth(2, ad))
		}
	} else if (alEqual(opstr, "v.add") ||
		alEqual(opstr, "v.mul") ||
		alEqual(opstr, "v.cmpeq") ||
		alEqual(opstr, "v.or")) {
		return xaBeX64VFastBinop(opstr, args, d0Xloc, d0Ty, valtbl, locMap, vmap, fr, st)
	} else if alEqual(opstr, "v.fma") {
		return xaBeX64VFastFma(args, d0Xloc, d0Ty, locMap, vmap, fr, st)
	} else if alEqual(opstr, "v.broadcast") {
		return xaBeX64VFastBroadcast(alHead(rem), d0Xloc, d0Ty, locMap, vmap, fr, st)
	} else if alEqual(opstr, "v.movemask") {
		srcOp := alHead(rem)
		sty := xaAirVOpType(srcOp, valtbl)
		ety := nth(0, xaBeX64VecInfo(sty))
		tb := xaBeX64VBytes(sty)
		sx := xaBeX64VOpXid(srcOp, locMap, vmap, fr)
		opc := func() any {
			if (!(alEqual(ety, "i8"))) {
				return nil
			} else if (tb == 32) {
				return 132
			} else if (tb == 16) {
				return 84
			} else {
				return nil
			}
		}()
		dg := xaBeX64OpGprId(d0Xloc)
		if ((opc == nil) || (sx < 0)) {
			return nil
		} else if (dg >= 0) {
			return xaBeX64Emit([]any{opc, dg, sx}, st)
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{opc, 11, sx}, __th_1)
			return xaBeX64StoreGpr(d0Xloc, 11, __th_2)
		}
	} else if alEqual(opstr, "v.widen") {
		tb := xaBeX64VBytes(d0Ty)
		ety := nth(0, xaBeX64VecInfo(d0Ty))
		dx := xaBeX64OpXmmId(d0Xloc)
		sx := xaBeX64VOpXid(alHead(rem), locMap, vmap, fr)
		if ((tb == 32) && (dx >= 0) && (sx >= 0)) {
			return xaBeX64Emit(
				[]any{func() any { if alEqual(ety, "f64") { return 167 }; return 173 }(), dx, sx},
				st,
			)
		} else {
			return nil
		}
	} else if alEqual(opstr, "v.zeroupper") {
		return xaBeX64Emit([]any{105}, st)
	} else if alEqual(opstr, "v.extract") {
		return xaBeX64VFastExtract(
			alHead(rem),
			xaAirVOpArg1(nth(1, rem)),
			d0Xloc,
			d0Ty,
			valtbl,
			locMap,
			vmap,
			fr,
			st,
		)
	} else {
		return nil
	}
}

// Register-resident `v.extract`: the high 16-byte half of a 32-byte vector is vextractf128 (the low half is the
// register itself, copied with a VEX move); f64 lane k is half k/2 then unpckhpd for odd k; f32 lane k is half k/4
// then pshufd. Copies of 16-byte sources stay legacy-SSE (valid on SSE2-only hosts). Other forms return nil.
func xaBeX64VFastExtract(srcOp any, k any, d0Xloc any, d0Ty any, valtbl any, locMap any, vmap any, fr any, st any) any {
	sty := xaAirVOpType(srcOp, valtbl)
	sb := xaBeX64VBytes(sty)
	ety := nth(0, xaBeX64VecInfo(sty))
	sx := xaBeX64VOpXid(srcOp, locMap, vmap, fr)
	dx := xaBeX64OpXmmId(d0Xloc)
	copyOp := func() any { if (sb == 32) { return 164 }; return 152 }()
	if ((sx < 0) || (dx < 0) || (!numberp(k))) {
		return nil
	} else if (pairp(d0Ty) && alEq(alHead(d0Ty), alSym("vec"))) {
		if (!((xaBeX64VBytes(d0Ty) == 16) && (sb == 32))) {
			return nil
		} else if (k == 0) {
			if (dx == sx) {
				return st
			} else {
				return xaBeX64Emit([]any{164, dx, sx}, st)
			}
		} else if (k == 1) {
			return xaBeX64Emit([]any{112, dx, sx, 1}, st)
		} else {
			return nil
		}
	} else if alEqual(ety, "f64") {
		hiP := ((sb == 32) && (k >= 2))
		s1 := func() any {
			if alTruthy(hiP) {
				return xaBeX64Emit([]any{112, dx, sx, 1}, st)
			} else if (dx == sx) {
				return st
			} else {
				return xaBeX64Emit([]any{copyOp, dx, sx}, st)
			}
		}()
		if ((k & 1) == 1) {
			return xaBeX64Emit([]any{102, dx, dx}, s1)
		} else {
			return s1
		}
	} else if alEqual(ety, "f32") {
		hiP := ((sb == 32) && (k >= 4))
		s1 := func() any { if alTruthy(hiP) { return xaBeX64Emit([]any{112, dx, sx, 1}, st) }; return st }()
		src := func() any { if alTruthy(hiP) { return dx }; return sx }()
		kk := (k & 3)
		if (!(kk == 0)) {
			return xaBeX64Emit([]any{155, dx, src, kk}, s1)
		} else if (dx == src) {
			return s1
		} else {
			return xaBeX64Emit([]any{copyOp, dx, src}, s1)
		}
	} else {
		return nil
	}
}

// Whether a SIMD instruction touches a 32-byte vector (its result, stored value or movemask source), whose only
// lowering is the register-resident fast path: the 16-byte memory-staged paths would silently truncate it.
func xaBeX64VWideInstP(opstr any, args any, d0Ty any, valtbl any) any {
	return alOr(xaBeX64WideTyP(d0Ty), func() any { return xaBeX64WideOpsP(args, valtbl) })
}

// Memory-staged `v.extract` from a source of at most 16 bytes in any location (spilled vector, integer lane, 16-byte
// sub-vector): the source is staged into tmp0 through a saved XMM temp; a float lane or a 4/8/16-byte sub-vector is
// loaded from tmp0 into the destination through that temp, an integer lane loads 8 bytes into r11 and is
// sign-extended from its width (the AArch64 lowering's convention). 256-bit sources never get here (fail closed).
func xaBeX64EmitVExtractMem(srcOp any, k any, d0Xloc any, d0Ty any, valtbl any, locMap any, vmap any, fr any, dataMap any, st any) any {
	sty := xaAirVOpType(srcOp, valtbl)
	svi := xaBeX64VecInfo(sty)
	ety := nth(0, svi)
	eb := nth(2, svi)
	vecP := (pairp(d0Ty) && alEq(alHead(d0Ty), alSym("vec")))
	db := func() any { if alTruthy(vecP) { return xaBeX64VBytes(d0Ty) }; return eb }()
	tmp0 := xaBeX64FrTmp0(fr)
	off := alWrap((tmp0 + alWrap((k * db))))
	dx := xaBeX64OpXmmId(d0Xloc)
	tx := xaBeX64PickXmmTemp(func() any { if (dx >= 0) { return []any{dx} }; return nil }())
	s0 := func() any {
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{12, 4, 16}, __th_1)
		__th_3 := xaBeX64Emit([]any{98, 4, 0, tx}, __th_2)
		__th_4 := xaBeX64LoadOpXmm(srcOp, tx, locMap, vmap, fr, dataMap, __th_3)
		return xaBeX64Emit([]any{98, 5, tmp0, tx}, __th_4)
	}()
	s1 := func() any {
		if (alTruthy(vecP) || alTruthy(xaBeX64VFloatP(ety))) {
			ld := func() any {
				if (db == 16) {
					return 97
				} else if (db == 8) {
					return 95
				} else if (db == 4) {
					return 114
				} else {
					panic(alCat("x64 SIMD: v.extract of a ", alCat(alStr(db), "-byte part is unsupported")))
				}
			}()
			__th_1 := s0
			__th_2 := xaBeX64Emit([]any{ld, tx, 5, off}, __th_1)
			return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_2)
		} else {
			sh := alWrap((64 - alWrap((8 * eb))))
			s2 := xaBeX64Emit([]any{2, 11, 5, off}, s0)
			s3 := func() any {
				if (sh > 0) {
					__th_1 := s2
					__th_2 := xaBeX64Emit([]any{34, 11, sh}, __th_1)
					return xaBeX64Emit([]any{36, 11, sh}, __th_2)
				} else {
					return s2
				}
			}()
			return xaBeX64StoreGpr(d0Xloc, 11, s3)
		}
	}()
	__th_1 := s1
	__th_2 := xaBeX64Emit([]any{97, tx, 4, 0}, __th_1)
	return xaBeX64Emit([]any{12, 4, -16}, __th_2)
}

// Memory-staged `v.widen` into a destination of at most 16 bytes (f32 lanes to f64, i32 lanes to i64, sign-extended)
// for operands in any location: the source is staged into tmp0 through a saved XMM temp, each low lane is
// converted into tmp1 (cvtss2sd, or an r11 shl/sar sign extension), and tmp1 is stored to the destination.
func xaBeX64EmitVWidenMem(srcOp any, d0Xloc any, d0Ty any, locMap any, vmap any, fr any, dataMap any, st any) any {
	vi := xaBeX64VecInfo(d0Ty)
	lanes := nth(1, vi)
	flP := alEqual(nth(0, vi), "f64")
	tmp0 := xaBeX64FrTmp0(fr)
	tmp1 := xaBeX64FrTmp1(fr)
	dx := xaBeX64OpXmmId(d0Xloc)
	tx := xaBeX64PickXmmTemp(func() any { if (dx >= 0) { return []any{dx} }; return nil }())
	__th_1 := func() any {
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{12, 4, 16}, __th_1)
		__th_3 := xaBeX64Emit([]any{98, 4, 0, tx}, __th_2)
		__th_4 := xaBeX64LoadOpXmm(srcOp, tx, locMap, vmap, fr, dataMap, __th_3)
		return xaBeX64Emit([]any{98, 5, tmp0, tx}, __th_4)
	}()
	__th_2 := xaBeX64EmitVWidenLanes(0, lanes, flP, tmp0, tmp1, tx, __th_1)
	__th_3 := xaBeX64Emit([]any{97, tx, 5, tmp1}, __th_2)
	__th_4 := xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3)
	__th_5 := xaBeX64Emit([]any{97, tx, 4, 0}, __th_4)
	return xaBeX64Emit([]any{12, 4, -16}, __th_5)
}

// Converts staged lanes k..lanes-1 of `xa-be-x64-emit-v-widen-mem` (4-byte sources in tmp0, 8-byte results in tmp1).
func xaBeX64EmitVWidenLanes(k any, lanes any, flP any, tmp0 any, tmp1 any, tx any, st any) any {
	if (k >= lanes) {
		return st
	} else {
		return xaBeX64EmitVWidenLanes(
			alWrap((k + 1)),
			lanes,
			flP,
			tmp0,
			tmp1,
			tx,
			func() any {
				if alTruthy(flP) {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{114, tx, 5, alWrap((tmp0 + alWrap((4 * k))))}, __th_1)
					__th_3 := xaBeX64Emit([]any{116, tx, tx}, __th_2)
					return xaBeX64Emit([]any{96, 5, alWrap((tmp1 + alWrap((8 * k)))), tx}, __th_3)
				} else {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{2, 11, 5, alWrap((tmp0 + alWrap((4 * k))))}, __th_1)
					__th_3 := xaBeX64Emit([]any{34, 11, 32}, __th_2)
					__th_4 := xaBeX64Emit([]any{36, 11, 32}, __th_3)
					return xaBeX64Emit([]any{3, 5, alWrap((tmp1 + alWrap((8 * k)))), 11}, __th_4)
				}
			}(),
		)
	}
}

// Whether an AIR type is a vector wider than 16 bytes (a 256-bit AVX value).
func xaBeX64WideTyP(ty any) any {
	return (xaBeX64VBytes(ty) > 16)
}

// Whether any operand is a 256-bit vector: an `imm-type` payload, or a variable whose declared type is one.
func xaBeX64WideOpsP(ops any, valtbl any) any {
	if (!pairp(ops)) {
		return nil
	} else if alTruthy(func() any {
		op := alHead(ops)
		return alAnd(
			pairp(op),
			func() any {
				return alOr(
					alAnd(
						alEq(xaAirVOpTag(op), alSym("imm-type")),
						func() any {
							return xaBeX64WideTyP(xaAirVOpArg1(op))
						},
					),
					func() any {
						return alAnd(
							alEq(xaAirVOpTag(op), alSym("var")),
							func() any {
								return xaBeX64WideTyP(xaAirVOpType(op, valtbl))
							},
						)
					},
				)
			},
		)
	}()) {
		return true
	} else {
		return xaBeX64WideOpsP(alTail(ops), valtbl)
	}
}

// Whether any parameter entry has a 256-bit vector type.
func xaBeX64WideParamsP(ps any) any {
	if (!pairp(ps)) {
		return nil
	} else if alTruthy(xaBeX64WideTyP(xaAirVParamType(alHead(ps)))) {
		return true
	} else {
		return xaBeX64WideParamsP(alTail(ps))
	}
}

// Whether any type of a list is a 256-bit vector.
func xaBeX64WideTysP(ts any) any {
	if (!pairp(ts)) {
		return nil
	} else if alTruthy(xaBeX64WideTyP(alHead(ts))) {
		return true
	} else {
		return xaBeX64WideTysP(alTail(ts))
	}
}

// Whether any (name type) destination has a 256-bit vector type.
func xaBeX64WideDstsP(ds any) any {
	if (!pairp(ds)) {
		return nil
	} else if alTruthy(xaBeX64WideTyP(xaAirVDstType(alHead(ds)))) {
		return true
	} else {
		return xaBeX64WideDstsP(alTail(ds))
	}
}

// Whether an AIR-L instruction op transfers values through the call ABI (arguments in registers or gs:[512..]).
func xaBeX64CallOpP(opstr any) any {
	return (alEqual(opstr, "call") ||
		alEqual(opstr, "call.u") ||
		alEqual(opstr, "call.rt") ||
		alEqual(opstr, "call.clo") ||
		alEqual(opstr, "h.mv.call"))
}

// Names the first place where air-fn would pass a 256-bit vector across a function boundary (a parameter, a return
// type, a call argument or result, a tail-call or return operand), or returns nil. The SysV parameter, return and
// overflow-slot lowering moves at most 128 bits per SIMD value, so such code fails closed (256-bit values are
// leaf-local: register-resident inside one function, crossing only block edges).
func xaBeX64WideAbiSite(airFn any) any {
	valtbl := xaAirFnValtbl(airFn)
	blks := xaAirFnBlocks(airFn)
	if alTruthy(xaBeX64WideParamsP(xaAirFnParams(airFn))) {
		return "a parameter"
	} else if alTruthy(xaBeX64WideTysP(xaAirFnRets(airFn))) {
		return "a return value"
	} else {
		return xaBeX64WideAbiBlks(blks, 0, xaAirVNblks(blks), valtbl)
	}
}

// Scans blocks b..nb-1 for a call, tail-call or return that would carry a 256-bit vector; returns its description.
func xaBeX64WideAbiBlks(blks any, b any, nb any, valtbl any) any {
	if (b >= nb) {
		return nil
	} else {
		blk := xaAirVBlkAt(blks, b)
		insts := xaAirBlkInsts(blk)
		hit := xaBeX64WideAbiInsts(insts, 0, xaAirVNinsts(insts), valtbl)
		tm := xaAirBlkTerm(blk)
		top := func() any { if pairp(tm) { return alStr(xaAirTermOp(tm)) }; return "" }()
		if (!(hit == nil)) {
			return hit
		} else if ((alEqual(top, "ret") || alTruthy(xaAirVTailcallOpP(top))) &&
			alTruthy(xaBeX64WideOpsP(xaAirTermArgs(tm), valtbl))) {
			return alCat("a ", alCat(top, " operand"))
		} else {
			return xaBeX64WideAbiBlks(blks, alWrap((b + 1)), nb, valtbl)
		}
	}
}

// Scans instructions i..n-1 for a call whose argument or result is a 256-bit vector; returns its description.
func xaBeX64WideAbiInsts(insts any, i any, n any, valtbl any) any {
	if (i >= n) {
		return nil
	} else {
		ins := xaAirVInstAt(insts, i)
		opstr := alStr(xaAirInstOp(ins))
		if (alTruthy(xaBeX64CallOpP(opstr)) &&
			(alTruthy(xaBeX64WideDstsP(xaAirInstDsts(ins))) ||
				alTruthy(xaBeX64WideOpsP(xaAirInstArgs(ins), valtbl)))) {
			return alCat("a ", alCat(opstr, " argument or result"))
		} else {
			return xaBeX64WideAbiInsts(insts, alWrap((i + 1)), n, valtbl)
		}
	}
}

// Check whether an `l.cas` AIR-L instruction operates on a full 64-bit word (not sub-64-bit).
func xaBeX64Cas64P(ins any) any {
	args := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	mty := func() any {
		if alTruthy(hasTy) {
			return alStr(xaAirVOpArg1(alHead(args)))
		} else if pairp(dsts) {
			return alStr(xaAirVDstType(alHead(dsts)))
		} else {
			return "i64"
		}
	}()
	return (!(alEqual(mty, "b1") ||
		alEqual(mty, "i8") ||
		alEqual(mty, "i16") ||
		alEqual(mty, "i32") ||
		alEqual(mty, "f32")))
}

// Emit a 64-bit `lock cmpxchg` and store the previous value to `d0-xloc`, leaving ZF=1 on success.
// Uses direct `[base+off]` addressing and avoids `tmp0` temp-save spills when `base`/`new` are in non-RAX GPRs.
func xaBeX64EmitCas64Core(d0Xloc any, opBase any, opOff any, opOld any, opNew any, locMap any, vmap any, fr any, dataMap any, st any) any {
	bg := func() any { if alEq(xaAirVOpTag(opBase), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr)) }; return -1 }()
	offImm := func() any { if (alEq(xaAirVOpTag(opOff), alSym("imm-i")) && alTruthy(xaBeX64I32Fits(xaAirVOpArg1(opOff)))) { return xaAirVOpArg1(opOff) }; return nil }()
	ng := func() any { if alEq(xaAirVOpTag(opNew), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opNew), locMap, vmap, fr)) }; return -1 }()
	directBaseP := ((bg >= 0) &&
		(!(bg == 0)) &&
		(!(bg == 4)) &&
		(!(bg == 5)) &&
		(!(bg == 11)) &&
		(!(bg == 12)) &&
		(!(bg == 13)) &&
		(!(offImm == nil)))
	directNewP := ((ng >= 0) && (!(ng == 0)) && (!(ng == 11)))
	if (alTruthy(directBaseP) && alTruthy(directNewP)) {
		__th_1 := st
		__th_2 := xaBeX64LoadOpGpr(opOld, 0, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeX64Emit([]any{74, bg, offImm, ng}, __th_2)
		return xaBeX64StoreGpr(d0Xloc, 0, __th_3)
	} else if alTruthy(directBaseP) {
		__th_1 := st
		__th_2 := xaBeX64LoadOpGpr(opNew, 11, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeX64LoadOpGpr(opOld, 0, locMap, vmap, fr, nil, dataMap, __th_2)
		__th_4 := xaBeX64Emit([]any{74, bg, offImm, 11}, __th_3)
		return xaBeX64StoreGpr(d0Xloc, 0, __th_4)
	} else if alTruthy(directNewP) {
		__th_1 := st
		__th_2 := xaBeX64EmitAddrAdd(11, opBase, opOff, locMap, vmap, fr, dataMap, __th_1)
		__th_3 := xaBeX64LoadOpGpr(opOld, 0, locMap, vmap, fr, nil, dataMap, __th_2)
		__th_4 := xaBeX64Emit([]any{74, 11, 0, ng}, __th_3)
		return xaBeX64StoreGpr(d0Xloc, 0, __th_4)
	} else {
		og := func() any { if alEq(xaAirVOpTag(opOld), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opOld), locMap, vmap, fr)) }; return -1 }()
		t0 := xaBeX64PickGprTemp(func() any { if (og >= 0) { return []any{0, og} }; return []any{0} }())
		tmp0 := xaBeX64FrTmp0(fr)
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{3, 5, tmp0, t0}, __th_1)
		__th_3 := xaBeX64EmitAddrAdd(11, opBase, opOff, locMap, vmap, fr, dataMap, __th_2)
		__th_4 := xaBeX64LoadOpGpr(opNew, t0, locMap, vmap, fr, nil, dataMap, __th_3)
		__th_5 := xaBeX64LoadOpGpr(opOld, 0, locMap, vmap, fr, nil, dataMap, __th_4)
		__th_6 := xaBeX64Emit([]any{74, 11, 0, t0}, __th_5)
		__th_7 := xaBeX64Emit([]any{2, t0, 5, tmp0}, __th_6)
		return xaBeX64StoreGpr(d0Xloc, 0, __th_7)
	}
}

// Fast first-char dispatch in main per-instruction lowering dispatcher
func xaBeX64LowerInst(ins any, ipos any, airFn any, ctx any, st any) any {
	op0 := xaAirInstOp(ins)
	opstr := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
	c0 := func() any { if (alLen(opstr) > 0) { return alAt(opstr, 0) }; return 0 }()
	args := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	fnLblMap := alAt(ctx, 0)
	dataMap := alAt(ctx, 1)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	fr := alAt(ctx, 4)
	raRes := alAt(ctx, 5)
	blkLblMap := alAt(ctx, 6)
	bmap := alAt(ctx, 7)
	valtbl := xaAirFnValtbl(airFn)
	hasD0 := pairp(dsts)
	d0 := func() any { if alTruthy(hasD0) { return alHead(dsts) }; return nil }()
	d0Ty := func() any { if alTruthy(hasD0) { return xaAirVDstType(d0) }; return "val" }()
	d0Xloc := func() any { if alTruthy(hasD0) { return xaBeX64VregLoc(xaAirVDstName(d0), locMap, vmap, fr) }; return nil }()
	if (c0 == 99) {
		rdsts := xaBeX64MvLiveDsts(dsts, alAt(ctx, 8))
		if (alEqual(opstr, "call") || alEqual(opstr, "call.u")) {
			cname := xaAirVCalleeName(args)
			flbl := xaBeX64FnLbl(cname, fnLblMap)
			exactP := ((xaListLen(rdsts) > 1) && (!(xaAirVGetAttr(xaAirInstAttrs(ins), "mv-exact") == nil)))
			st0 := func() any { if ((xaListLen(rdsts) > 1) && (!alTruthy(exactP))) { return xaBeX64Emit([]any{150, 224, 0}, st) }; return st }()
			st1 := func() any {
				__th_1 := st0
				__th_2 := xaBeX64EmitFixedArgsSetup(alTail(args), nil, valtbl, locMap, vmap, fr, dataMap, __th_1)
				return xaBeX64Emit([]any{9, flbl}, __th_2)
			}()
			if alTruthy(exactP) {
				return xaBeX64EmitRecvExact(rdsts, locMap, vmap, fr, st1)
			} else {
				return xaBeX64MvPostClear(dsts, rdsts, xaBeX64EmitRecvResults(rdsts, locMap, vmap, fr, st1))
			}
		} else if alEqual(opstr, "call.rt") {
			return xaBeX64MvPostClear(
				dsts,
				rdsts,
				xaBeX64EmitCallRt(rdsts, args, locMap, vmap, fr, valtbl, dataMap, st),
			)
		} else if alEqual(opstr, "call.clo") {
			return xaBeX64MvPostClear(
				dsts,
				rdsts,
				xaBeX64EmitCallClo(rdsts, args, locMap, vmap, fr, valtbl, dataMap, st),
			)
		} else {
			panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
		}
	} else if (c0 == 104) {
		if alEqual(opstr, "h.const") {
			return xaBeX64StoreConstXloc(d0Xloc, alHead(args), true, dataMap, st)
		} else if alEqual(opstr, "h.refine") {
			return xaBeX64MoveOpToXloc(d0Xloc, alHead(args), locMap, vmap, fr, nil, dataMap, st)
		} else if alEqual(opstr, "h.clo.new") {
			return xaBeX64EmitCloNew(d0Xloc, args, fnLblMap, locMap, vmap, fr, dataMap, st)
		} else if alEqual(opstr, "h.mv.call") {
			return xaBeX64EmitCallClo(dsts, args, locMap, vmap, fr, valtbl, dataMap, st)
		} else if alEqual(opstr, "h.arena.enter") {
			return xaBeX64Emit([]any{9, "rt_arena_enter"}, st)
		} else if alEqual(opstr, "h.arena.exit") {
			return xaBeX64EmitArenaExit(dsts, args, ipos, raRes, locMap, vmap, fr, dataMap, st)
		} else if alEqual(opstr, "h.catch.enter") {
			return xaBeX64EmitCatchEnter(args, blkLblMap, bmap, st)
		} else if alEqual(opstr, "h.catch.exit") {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{70, 11, 208}, __th_1)
			__th_3 := xaBeX64Emit([]any{2, 11, 11, 0}, __th_2)
			return xaBeX64Emit([]any{71, 208, 11}, __th_3)
		} else {
			panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
		}
	} else if (c0 == 118) {
		fast := xaBeX64EmitVFast(opstr, args, d0Xloc, d0Ty, valtbl, locMap, vmap, fr, st)
		if (!(fast == nil)) {
			return fast
		} else if alTruthy(xaBeX64VWideInstP(opstr, args, d0Ty, valtbl)) {
			panic(alCat("x64 SIMD: 256-bit ", alCat(opstr, alCat(" has no lowering for these operands (it needs register-resident vectors and a supported op and lane type): dst ", alCat(formatSexp(d0Xloc), alCat(" args ", formatSexp(args)))))))
		} else if alEqual(opstr, "v.load") {
			hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
			rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
			return xaBeX64EmitVLoad(d0Xloc, d0Ty, rem, locMap, vmap, fr, dataMap, st)
		} else if alEqual(opstr, "v.store") {
			hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
			rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
			vty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return xaAirVOpType(nth(2, rem), valtbl) }()
			return xaBeX64EmitVStore(vty, rem, locMap, vmap, fr, dataMap, st)
		} else if (alEqual(opstr, "v.add") || alEqual(opstr, "v.mul") || alEqual(opstr, "v.cmpeq")) {
			return xaBeX64EmitVBinop(opstr, d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st)
		} else if alEqual(opstr, "v.fma") {
			return xaBeX64EmitVFma(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st)
		} else if alEqual(opstr, "v.movemask") {
			hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
			srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
			return xaBeX64EmitVMovemask(d0Xloc, srcOp, valtbl, locMap, vmap, fr, dataMap, st)
		} else if alEqual(opstr, "v.broadcast") {
			hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
			srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
			return xaBeX64EmitVBroadcast(d0Xloc, d0Ty, srcOp, locMap, vmap, fr, dataMap, st)
		} else if alEqual(opstr, "v.reduce") {
			return xaBeX64EmitVReduce(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st)
		} else if alEqual(opstr, "v.or") {
			return xaBeX64EmitXmmBinopEx(
				83,
				d0Xloc,
				nth(0, args),
				nth(1, args),
				locMap,
				vmap,
				fr,
				dataMap,
				st,
				"i64",
				nil,
				true,
			)
		} else if alEqual(opstr, "v.widen") {
			hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
			srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
			return xaBeX64EmitVWidenMem(srcOp, d0Xloc, d0Ty, locMap, vmap, fr, dataMap, st)
		} else if alEqual(opstr, "v.extract") {
			hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
			rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
			return xaBeX64EmitVExtractMem(
				nth(0, rem),
				xaAirVOpArg1(nth(1, rem)),
				d0Xloc,
				d0Ty,
				valtbl,
				locMap,
				vmap,
				fr,
				dataMap,
				st,
			)
		} else {
			panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
		}
	} else if (c0 == 108) {
		__xar_case_k := func() any { if (alLen(opstr) > 2) { return alAt(opstr, 2) }; return 0 }()
		switch __xar_case_k {
		case 108:
			if (alEqual(opstr, "l.load") || alEqual(opstr, "l.load.imm")) {
				return xaBeX64EmitLoad(d0Xloc, args, d0Ty, nil, locMap, vmap, fr, dataMap, st)
			} else if alEqual(opstr, "l.loadx") {
				return xaBeX64EmitLoadx(d0Xloc, args, d0Ty, locMap, vmap, fr, dataMap, st)
			} else if alEqual(opstr, "l.lt") {
				return xaBeX64EmitCmpB1("l", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
			} else if alEqual(opstr, "l.le") {
				return xaBeX64EmitCmpB1("le", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
			} else if (alEqual(opstr, "l.load.vol") || alEqual(opstr, "l.load.acq") || alEqual(opstr, "l.load.sc")) {
				return xaBeX64EmitLoad(
					d0Xloc,
					args,
					d0Ty,
					(alEqual(opstr, "l.load.acq") || alEqual(opstr, "l.load.sc")),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 97:
			if alEqual(opstr, "l.add") {
				return xaBeX64EmitAluGpr(
					23,
					11,
					d0Xloc,
					nth(0, args),
					nth(1, args),
					alStr(d0Ty),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else if alEqual(opstr, "l.and") {
				return xaBeX64EmitAluGpr(
					26,
					31,
					d0Xloc,
					nth(0, args),
					nth(1, args),
					alStr(d0Ty),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else if alEqual(opstr, "l.alloc") {
				return xaBeX64EmitAlloc(
					d0Xloc,
					args,
					xaAirInstAttrs(ins),
					nil,
					valtbl,
					locMap,
					vmap,
					fr,
					dataMap,
					xaBeX64CspSaves(ctx, ipos),
					st,
				)
			} else if alEqual(opstr, "l.addr") {
				rD := func() any { if (xaBeX64OpGprId(d0Xloc) >= 0) { return xaBeX64OpGprId(d0Xloc) }; return 11 }()
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(nth(0, args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
				__th_3 := xaBeX64Emit([]any{31, rD, -8}, __th_2)
				return xaBeX64StoreGpr(d0Xloc, rD, __th_3)
			} else if (alEqual(opstr, "l.add.ovf") || alEqual(opstr, "l.add.c")) {
				d1Xloc := xaBeX64VregLoc(xaAirVDstName(nth(1, dsts)), locMap, vmap, fr)
				return xaBeX64EmitAluOvf(
					23,
					func() any { if alEqual(opstr, "l.add.c") { return "b" }; return "o" }(),
					d0Xloc,
					d1Xloc,
					nth(0, args),
					nth(1, args),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else if alEqual(opstr, "l.alloc.fill") {
				return xaBeX64EmitAlloc(
					d0Xloc,
					args,
					xaAirInstAttrs(ins),
					true,
					valtbl,
					locMap,
					vmap,
					fr,
					dataMap,
					nil,
					st,
				)
			} else if alEqual(opstr, "l.alloca") {
				dname := alStr(xaAirVDstName(d0))
				aoff := alGet(xaBeX64FrAllocaMap(fr), dname)
				if (aoff == nil) {
					panic(alCat("Missing alloca frame slot for: ", dname))
				} else {
					effOff := (xaBeX64FrAllocaBase(fr) + aoff)
					dg := xaBeX64OpGprId(d0Xloc)
					rD := func() any { if (dg >= 0) { return dg }; return 11 }()
					st1 := func() any {
						if alTruthy(xaBeX64I32Fits(effOff)) {
							return xaBeX64Emit([]any{14, rD, 5, effOff}, st)
						} else {
							__th_1 := st
							__th_2 := xaBeX64Emit([]any{4, rD, effOff}, __th_1)
							return xaBeX64Emit([]any{23, rD, 5}, __th_2)
						}
					}()
					return xaBeX64StoreGpr(d0Xloc, rD, st1)
				}
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 115:
			if alEqual(opstr, "l.store") {
				return xaBeX64EmitStore(args, nil, locMap, vmap, fr, dataMap, st)
			} else if alEqual(opstr, "l.sub") {
				return xaBeX64EmitAluGpr(
					24,
					12,
					d0Xloc,
					nth(0, args),
					nth(1, args),
					alStr(d0Ty),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else if alEqual(opstr, "l.shl") {
				return xaBeX64EmitShift(
					34,
					57,
					"shl",
					alStr(d0Ty),
					d0Xloc,
					nth(0, args),
					nth(1, args),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else if alEqual(opstr, "l.shr") {
				return xaBeX64EmitShift(
					35,
					58,
					"shr",
					alStr(d0Ty),
					d0Xloc,
					nth(0, args),
					nth(1, args),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else if alEqual(opstr, "l.sar") {
				return xaBeX64EmitShift(
					36,
					67,
					"sar",
					alStr(d0Ty),
					d0Xloc,
					nth(0, args),
					nth(1, args),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else if alEqual(opstr, "l.storex") {
				return xaBeX64EmitStorex(args, valtbl, locMap, vmap, fr, dataMap, st)
			} else if alEqual(opstr, "l.store.wb") {
				return xaBeX64EmitStoreWb(args, locMap, vmap, fr, dataMap, st)
			} else if alEqual(opstr, "l.select") {
				return xaBeX64EmitSelect(
					d0Xloc,
					nth(0, args),
					nth(1, args),
					nth(2, args),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else if alEqual(opstr, "l.sym.addr") {
				lbl := alStr(xaAirVOpArg1(nth(0, args)))
				dg := xaBeX64OpGprId(d0Xloc)
				rD := func() any { if (dg >= 0) { return dg }; return 11 }()
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{15, rD, lbl}, __th_1)
				return xaBeX64StoreGpr(d0Xloc, rD, __th_2)
			} else if alEqual(opstr, "l.sext") {
				hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
				srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
				sty := alStr(xaAirVOpType(srcOp, valtbl))
				w := func() any {
					if alEqual(sty, "i8") {
						return 8
					} else if alEqual(sty, "i16") {
						return 16
					} else if alEqual(sty, "i32") {
						return 32
					} else {
						return 0
					}
				}()
				dg := xaBeX64OpGprId(d0Xloc)
				rD := func() any { if (dg >= 0) { return dg }; return 11 }()
				sg := func() any { if alEq(xaAirVOpTag(srcOp), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(srcOp), locMap, vmap, fr)) }; return -1 }()
				if (w > 0) {
					if (sg >= 0) {
						__th_1 := st
						__th_2 := xaBeX64Emit([]any{145, w, rD, sg}, __th_1)
						return xaBeX64StoreGpr(d0Xloc, rD, __th_2)
					} else {
						__th_1 := st
						__th_2 := xaBeX64LoadOpGpr(srcOp, rD, locMap, vmap, fr, nil, dataMap, __th_1)
						__th_3 := xaBeX64Emit([]any{145, w, rD, rD}, __th_2)
						return xaBeX64StoreGpr(d0Xloc, rD, __th_3)
					}
				} else {
					return xaBeX64MoveOpToXloc(d0Xloc, srcOp, locMap, vmap, fr, nil, dataMap, st)
				}
			} else if (alEqual(opstr, "l.sub.ovf") || alEqual(opstr, "l.sub.c")) {
				d1Xloc := xaBeX64VregLoc(xaAirVDstName(nth(1, dsts)), locMap, vmap, fr)
				return xaBeX64EmitAluOvf(
					24,
					func() any { if alEqual(opstr, "l.sub.c") { return "b" }; return "o" }(),
					d0Xloc,
					d1Xloc,
					nth(0, args),
					nth(1, args),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else if (alEqual(opstr, "l.sdiv") || alEqual(opstr, "l.srem")) {
				return xaBeX64EmitDivrem(
					opstr,
					d0Ty,
					d0Xloc,
					nth(0, args),
					nth(1, args),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else if (alEqual(opstr, "l.store.rel") || alEqual(opstr, "l.store.sc")) {
				hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
				mty := func() any { if alTruthy(hasTy) { return alStr(xaAirVOpArg1(alHead(args))) }; return "i64" }()
				rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
				if alEqual(mty, "i16") {
					return xaBeX64EmitSub64Atomic("store", "i16", nil, rem, locMap, vmap, fr, dataMap, st)
				} else {
					return xaBeX64EmitStore(args, alEqual(opstr, "l.store.sc"), locMap, vmap, fr, dataMap, st)
				}
			} else if alEqual(opstr, "l.sys") {
				sysRegs := []any{"rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"}
				a0 := alHead(args)
				sysArgs := func() any {
					if alEq(xaAirVOpTag(a0), alSym("imm-sym")) {
						sname := stringDowncase(xaAirVOpArg1(a0))
						snum := xaBeX64SysNum(sname)
						if (snum == nil) {
							panic(alCat("Unknown Linux x86-64 syscall name in l.sys: ", sname))
						} else {
							return alCons([]any{alSym("imm-i"), snum}, alTail(args))
						}
					} else {
						return args
					}
				}()
				sp := xaBeX64MvRegPairsTyped(sysArgs, sysRegs, nil, locMap, vmap, nil, nil)
				movs := func() any { if (alHead(sp) == nil) { return nil }; return xaAirRaResolveParcopy(alHead(sp), "r11") }()
				__th_1 := func() any { if (pairp(movs) && alEq(alHead(movs), alSym("err"))) { return func() any { panic(alCat("Syscall parcopy error: ", nth(1, movs))) }() }; return xaBeX64EmitParcopyMovs(movs, fr, st) }()
				__th_2 := xaBeX64LoadImmTypedArgs(alTail(sp), locMap, vmap, fr, dataMap, __th_1)
				__th_3 := xaBeX64Emit([]any{53}, __th_2)
				return xaBeX64StoreGpr(d0Xloc, 0, __th_3)
			} else if alEqual(opstr, "l.spin-hint") {
				return xaBeX64Emit([]any{75}, st)
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 118:
			if (alEqual(opstr, "l.val.bits") || alEqual(opstr, "l.val.from.i64")) {
				return xaBeX64MoveOpToXloc(d0Xloc, alHead(args), locMap, vmap, fr, nil, dataMap, st)
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 116:
			if alEqual(opstr, "l.tag") {
				opA := nth(0, args)
				tg := xaAirVOpArg1(nth(1, args))
				dg := xaBeX64OpGprId(d0Xloc)
				rD := func() any { if (dg >= 0) { return dg }; return 11 }()
				ag := func() any { if alEq(xaAirVOpTag(opA), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr)) }; return -1 }()
				if (tg == 0) {
					return xaBeX64MoveOpToXloc(d0Xloc, opA, locMap, vmap, fr, nil, dataMap, st)
				} else if ((ag >= 0) && (!(rD == ag)) && alTruthy(xaBeX64I32Fits(tg))) {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{14, rD, ag, tg}, __th_1)
					return xaBeX64StoreGpr(d0Xloc, rD, __th_2)
				} else {
					__th_1 := st
					__th_2 := xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, nil, dataMap, __th_1)
					__th_3 := xaBeX64Emit([]any{11, rD, tg}, __th_2)
					return xaBeX64StoreGpr(d0Xloc, rD, __th_3)
				}
			} else if alEqual(opstr, "l.tc.load") {
				return xaBeX64EmitTcLoad(d0Xloc, args, d0Ty, locMap, vmap, fr, dataMap, st)
			} else if alEqual(opstr, "l.tc.store") {
				return xaBeX64EmitTcStore(args, locMap, vmap, fr, dataMap, st)
			} else if alEqual(opstr, "l.trunc") {
				hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
				srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
				rD := func() any { if (xaBeX64OpGprId(d0Xloc) >= 0) { return xaBeX64OpGprId(d0Xloc) }; return 11 }()
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(srcOp, rD, locMap, vmap, fr, nil, dataMap, __th_1)
				__th_3 := xaBeX64WrapRegWidth(rD, alStr(d0Ty), true, __th_2)
				return xaBeX64StoreGpr(d0Xloc, rD, __th_3)
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 101:
			if alEqual(opstr, "l.eq") {
				return xaBeX64EmitCmpB1("e", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 110:
			if alEqual(opstr, "l.ne") {
				return xaBeX64EmitCmpB1("ne", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
			} else if alEqual(opstr, "l.not") {
				rD := func() any { if (xaBeX64OpGprId(d0Xloc) >= 0) { return xaBeX64OpGprId(d0Xloc) }; return 11 }()
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
				__th_3 := xaBeX64Emit([]any{62, rD}, __th_2)
				__th_4 := xaBeX64WrapRegWidth(rD, alStr(d0Ty), true, __th_3)
				return xaBeX64StoreGpr(d0Xloc, rD, __th_4)
			} else if alEqual(opstr, "l.neg") {
				rD := func() any { if (xaBeX64OpGprId(d0Xloc) >= 0) { return xaBeX64OpGprId(d0Xloc) }; return 11 }()
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
				__th_3 := xaBeX64Emit([]any{61, rD}, __th_2)
				__th_4 := xaBeX64WrapRegWidth(rD, alStr(d0Ty), true, __th_3)
				return xaBeX64StoreGpr(d0Xloc, rD, __th_4)
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 112:
			if alEqual(opstr, "l.ptr.add") {
				return xaBeX64EmitAluGpr(
					23,
					11,
					d0Xloc,
					nth(0, args),
					nth(1, args),
					"i64",
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else if alEqual(opstr, "l.ptr.to.i64") {
				return xaBeX64MoveOpToXloc(d0Xloc, alHead(args), locMap, vmap, fr, nil, dataMap, st)
			} else if alEqual(opstr, "l.popcnt") {
				rD := func() any { if (xaBeX64OpGprId(d0Xloc) >= 0) { return xaBeX64OpGprId(d0Xloc) }; return 11 }()
				dty := alStr(d0Ty)
				opA := alHead(args)
				ag := func() any { if (alTruthy(xaBeX64W64P(dty)) && alEq(xaAirVOpTag(opA), alSym("var"))) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr)) }; return -1 }()
				if (ag >= 0) {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{69, rD, ag}, __th_1)
					return xaBeX64StoreGpr(d0Xloc, rD, __th_2)
				} else {
					s0 := xaBeX64LoadOpGpr(opA, 11, locMap, vmap, fr, nil, dataMap, st)
					s1 := func() any {
						if alEqual(dty, "i8") {
							return xaBeX64Emit([]any{31, 11, 255}, s0)
						} else if alEqual(dty, "i16") {
							return xaBeX64Emit([]any{31, 11, 65535}, s0)
						} else if alEqual(dty, "i32") {
							return xaBeX64Emit([]any{56, 11, 11}, s0)
						} else {
							return s0
						}
					}()
					__th_1 := s1
					__th_2 := xaBeX64Emit([]any{69, rD, 11}, __th_1)
					return xaBeX64StoreGpr(d0Xloc, rD, __th_2)
				}
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 103:
			if alEqual(opstr, "l.gt") {
				return xaBeX64EmitCmpB1("g", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
			} else if alEqual(opstr, "l.ge") {
				return xaBeX64EmitCmpB1("ge", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 117:
			if alEqual(opstr, "l.ult") {
				return xaBeX64EmitCmpB1("b", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
			} else if alEqual(opstr, "l.ule") {
				return xaBeX64EmitCmpB1("be", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
			} else if alEqual(opstr, "l.ugt") {
				return xaBeX64EmitCmpB1("a", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
			} else if alEqual(opstr, "l.uge") {
				return xaBeX64EmitCmpB1("ae", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
			} else if (alEqual(opstr, "l.udiv") || alEqual(opstr, "l.urem")) {
				return xaBeX64EmitDivrem(
					opstr,
					d0Ty,
					d0Xloc,
					nth(0, args),
					nth(1, args),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else if alEqual(opstr, "l.umulh") {
				return xaBeX64EmitMulWide(63, nth(0, args), nth(1, args), nil, d0Xloc, locMap, vmap, fr, dataMap, st)
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 122:
			if alEqual(opstr, "l.zext") {
				hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
				srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
				sty := alStr(xaAirVOpType(srcOp, valtbl))
				rD := func() any { if (xaBeX64OpGprId(d0Xloc) >= 0) { return xaBeX64OpGprId(d0Xloc) }; return 11 }()
				st1 := xaBeX64LoadOpGpr(srcOp, rD, locMap, vmap, fr, nil, dataMap, st)
				__th_1 := func() any {
					if (!(alEqual(sty, "b1"))) {
						return xaBeX64WrapRegWidth(rD, sty, nil, st1)
					} else if alTruthy(xaAirOptLCmpResultP(srcOp, valtbl)) {
						return st1
					} else {
						return xaBeX64Emit([]any{31, rD, 1}, st1)
					}
				}()
				__th_2 := xaBeX64WrapRegWidth(rD, alStr(d0Ty), true, __th_1)
				return xaBeX64StoreGpr(d0Xloc, rD, __th_2)
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 111:
			if alEqual(opstr, "l.or") {
				return xaBeX64EmitAluGpr(
					25,
					32,
					d0Xloc,
					nth(0, args),
					nth(1, args),
					alStr(d0Ty),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 120:
			if alEqual(opstr, "l.xor") {
				return xaBeX64EmitAluGpr(
					27,
					33,
					d0Xloc,
					nth(0, args),
					nth(1, args),
					alStr(d0Ty),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else if (alEqual(opstr, "l.xchg") || alEqual(opstr, "l.xadd")) {
				hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
				mty := func() any { if alTruthy(hasTy) { return alStr(xaAirVOpArg1(alHead(args))) }; return alStr(d0Ty) }()
				rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
				if (alEqual(mty, "b1") ||
					alEqual(mty, "i8") ||
					alEqual(mty, "i16") ||
					alEqual(mty, "i32") ||
					alEqual(mty, "f32")) {
					return xaBeX64EmitSub64Atomic(
						func() any { if alEqual(opstr, "l.xchg") { return "xchg" }; return "xadd" }(),
						mty,
						dsts,
						rem,
						locMap,
						vmap,
						fr,
						dataMap,
						st,
					)
				} else {
					opBase := nth(0, rem)
					opOff := nth(1, rem)
					opVal := nth(2, rem)
					dg := xaBeX64OpGprId(d0Xloc)
					t0 := func() any { if (dg >= 0) { return dg }; return xaBeX64PickGprTemp(nil) }()
					tmp0 := xaBeX64FrTmp0(fr)
					lckOp := func() any { if alEqual(opstr, "l.xchg") { return 73 }; return 72 }()
					s0 := func() any { if (dg < 0) { return xaBeX64Emit([]any{3, 5, tmp0, t0}, st) }; return st }()
					s1 := func() any {
						__th_1 := s0
						__th_2 := xaBeX64EmitAddrAdd(11, opBase, opOff, locMap, vmap, fr, dataMap, __th_1)
						__th_3 := xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, nil, dataMap, __th_2)
						__th_4 := xaBeX64Emit([]any{lckOp, 11, 0, t0}, __th_3)
						return xaBeX64StoreGpr(d0Xloc, t0, __th_4)
					}()
					if (dg < 0) {
						return xaBeX64Emit([]any{2, t0, 5, tmp0}, s1)
					} else {
						return s1
					}
				}
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 109:
			if alEqual(opstr, "l.mul") {
				return xaBeX64EmitAluGpr(
					37,
					77,
					d0Xloc,
					nth(0, args),
					nth(1, args),
					alStr(d0Ty),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else if alEqual(opstr, "l.mul.ovf") {
				d1Xloc := xaBeX64VregLoc(xaAirVDstName(nth(1, dsts)), locMap, vmap, fr)
				return xaBeX64EmitAluOvf(
					37,
					"o",
					d0Xloc,
					d1Xloc,
					nth(0, args),
					nth(1, args),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else if alEqual(opstr, "l.mulh") {
				return xaBeX64EmitMulWide(64, nth(0, args), nth(1, args), nil, d0Xloc, locMap, vmap, fr, dataMap, st)
			} else if alEqual(opstr, "l.memcpy") {
				lenOp := nth(2, args)
				immLenP := alEq(xaAirVOpTag(lenOp), alSym("imm-i"))
				immN := func() any { if alTruthy(immLenP) { return xaAirVOpArg1(lenOp) }; return 0 }()
				if (alTruthy(immLenP) && (immN <= 0)) {
					return st
				} else if (alTruthy(immLenP) && (immN <= 64)) {
					__th_1 := st
					__th_2 := xaBeX64EmitFixedArgsSetup(
						[]any{nth(0, args), nth(1, args)},
						nil,
						valtbl,
						locMap,
						vmap,
						fr,
						dataMap,
						__th_1,
					)
					return xaBeX64EmitMemcpyImm(0, immN, __th_2)
				} else {
					lqR := xaBeX64NewLbl(".Lmcpq_", st)
					lq := alHead(lqR)
					lbR := xaBeX64NewLbl(".Lmcpb_", alTail(lqR))
					lb := alHead(lbR)
					lbtR := xaBeX64NewLbl(".Lmcpt_", alTail(lbR))
					lbt := alHead(lbtR)
					lrepR := xaBeX64NewLbl(".Lmcpr_", alTail(lbtR))
					lrep := alHead(lrepR)
					ldnR := xaBeX64NewLbl(".Lmcdn_", alTail(lrepR))
					ldn := alHead(ldnR)
					__th_1 := alTail(ldnR)
					__th_2 := xaBeX64EmitFixedArgsSetup(args, nil, valtbl, locMap, vmap, fr, dataMap, __th_1)
					__th_3 := xaBeX64Emit([]any{28, 2, 2}, __th_2)
					__th_4 := xaBeX64Emit([]any{5, "le", ldn}, __th_3)
					__th_5 := xaBeX64Emit([]any{1, 1, 2}, __th_4)
					__th_6 := xaBeX64Emit([]any{10, 1, 64}, __th_5)
					__th_7 := xaBeX64Emit([]any{5, "ae", lrep}, __th_6)
					__th_8 := xaBeX64Emit([]any{35, 1, 3}, __th_7)
					__th_9 := xaBeX64Emit([]any{5, "e", lbt}, __th_8)
					__th_10 := xaBeX64Emit([]any{0, lq}, __th_9)
					__th_11 := xaBeX64Emit([]any{2, 11, 6, 0}, __th_10)
					__th_12 := xaBeX64Emit([]any{3, 7, 0, 11}, __th_11)
					__th_13 := xaBeX64Emit([]any{11, 6, 8}, __th_12)
					__th_14 := xaBeX64Emit([]any{11, 7, 8}, __th_13)
					__th_15 := xaBeX64Emit([]any{12, 1, 1}, __th_14)
					__th_16 := xaBeX64Emit([]any{5, "ne", lq}, __th_15)
					__th_17 := xaBeX64Emit([]any{0, lbt}, __th_16)
					__th_18 := xaBeX64Emit([]any{31, 2, 7}, __th_17)
					__th_19 := xaBeX64Emit([]any{5, "e", ldn}, __th_18)
					__th_20 := xaBeX64Emit([]any{0, lb}, __th_19)
					__th_21 := xaBeX64Emit([]any{38, 11, 6, 0}, __th_20)
					__th_22 := xaBeX64Emit([]any{39, 7, 0, 11}, __th_21)
					__th_23 := xaBeX64Emit([]any{11, 6, 1}, __th_22)
					__th_24 := xaBeX64Emit([]any{11, 7, 1}, __th_23)
					__th_25 := xaBeX64Emit([]any{12, 2, 1}, __th_24)
					__th_26 := xaBeX64Emit([]any{5, "ne", lb}, __th_25)
					__th_27 := xaBeX64Emit([]any{7, ldn}, __th_26)
					__th_28 := xaBeX64Emit([]any{0, lrep}, __th_27)
					__th_29 := xaBeX64Emit([]any{35, 1, 3}, __th_28)
					__th_30 := xaBeX64Emit([]any{55}, __th_29)
					__th_31 := xaBeX64Emit([]any{31, 2, 7}, __th_30)
					__th_32 := xaBeX64Emit([]any{5, "e", ldn}, __th_31)
					__th_33 := xaBeX64Emit([]any{1, 1, 2}, __th_32)
					__th_34 := xaBeX64Emit([]any{54}, __th_33)
					return xaBeX64Emit([]any{0, ldn}, __th_34)
				}
			} else if alEqual(opstr, "l.memset") {
				lqwR := xaBeX64NewLbl(".Lmsqw_", st)
				lqw := alHead(lqwR)
				ltlR := xaBeX64NewLbl(".Lmstl_", alTail(lqwR))
				ltl := alHead(ltlR)
				lbR := xaBeX64NewLbl(".Lmset_", alTail(ltlR))
				lb := alHead(lbR)
				ldnR := xaBeX64NewLbl(".Lmsdn_", alTail(lbR))
				ldn := alHead(ldnR)
				__th_1 := alTail(ldnR)
				__th_2 := xaBeX64EmitFixedArgsSetup(args, nil, valtbl, locMap, vmap, fr, dataMap, __th_1)
				__th_3 := xaBeX64Emit([]any{28, 2, 2}, __th_2)
				__th_4 := xaBeX64Emit([]any{5, "le", ldn}, __th_3)
				__th_5 := xaBeX64Emit([]any{10, 2, 8}, __th_4)
				__th_6 := xaBeX64Emit([]any{5, "l", ltl}, __th_5)
				__th_7 := xaBeX64Emit([]any{31, 6, 255}, __th_6)
				__th_8 := xaBeX64Emit([]any{4, 0, 72340172838076673}, __th_7)
				__th_9 := xaBeX64Emit([]any{37, 0, 6}, __th_8)
				__th_10 := xaBeX64Emit([]any{0, lqw}, __th_9)
				__th_11 := xaBeX64Emit([]any{3, 7, 0, 0}, __th_10)
				__th_12 := xaBeX64Emit([]any{11, 7, 8}, __th_11)
				__th_13 := xaBeX64Emit([]any{12, 2, 8}, __th_12)
				__th_14 := xaBeX64Emit([]any{10, 2, 8}, __th_13)
				__th_15 := xaBeX64Emit([]any{5, "ge", lqw}, __th_14)
				__th_16 := xaBeX64Emit([]any{0, ltl}, __th_15)
				__th_17 := xaBeX64Emit([]any{28, 2, 2}, __th_16)
				__th_18 := xaBeX64Emit([]any{5, "e", ldn}, __th_17)
				__th_19 := xaBeX64Emit([]any{0, lb}, __th_18)
				__th_20 := xaBeX64Emit([]any{39, 7, 0, 6}, __th_19)
				__th_21 := xaBeX64Emit([]any{11, 7, 1}, __th_20)
				__th_22 := xaBeX64Emit([]any{12, 2, 1}, __th_21)
				__th_23 := xaBeX64Emit([]any{5, "ne", lb}, __th_22)
				return xaBeX64Emit([]any{0, ldn}, __th_23)
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 102:
			if alEqual(opstr, "l.fix.word") {
				if (alTruthy(xaBeX64AttrFlagP(xaAirInstAttrs(ins), "tag0")) ||
					alTruthy(xaBeX64OpShl3P(alHead(args), airFn))) {
					return xaBeX64MoveOpToXloc(d0Xloc, alHead(args), locMap, vmap, fr, nil, dataMap, st)
				} else {
					rD := func() any { if (xaBeX64OpGprId(d0Xloc) >= 0) { return xaBeX64OpGprId(d0Xloc) }; return 11 }()
					__th_1 := st
					__th_2 := xaBeX64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
					__th_3 := xaBeX64Emit([]any{31, rD, -8}, __th_2)
					return xaBeX64StoreGpr(d0Xloc, rD, __th_3)
				}
			} else if alEqual(opstr, "l.fp.get") {
				return xaBeX64StoreGpr(d0Xloc, 5, st)
			} else if alEqual(opstr, "l.fadd") {
				f32P := alEqual(alStr(d0Ty), "f32")
				return xaBeX64EmitXmmBinopEx(
					func() any { if alTruthy(f32P) { return 118 }; return 86 }(),
					d0Xloc,
					nth(0, args),
					nth(1, args),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
					func() any { if alTruthy(f32P) { return "f32" }; return "f64" }(),
					nil,
					nil,
				)
			} else if alEqual(opstr, "l.fsub") {
				f32P := alEqual(alStr(d0Ty), "f32")
				return xaBeX64EmitXmmBinopEx(
					87,
					d0Xloc,
					nth(0, args),
					nth(1, args),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
					func() any { if alTruthy(f32P) { return "f32" }; return "f64" }(),
					f32P,
					nil,
				)
			} else if alEqual(opstr, "l.fmul") {
				f32P := alEqual(alStr(d0Ty), "f32")
				return xaBeX64EmitXmmBinopEx(
					func() any { if alTruthy(f32P) { return 119 }; return 88 }(),
					d0Xloc,
					nth(0, args),
					nth(1, args),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
					func() any { if alTruthy(f32P) { return "f32" }; return "f64" }(),
					nil,
					nil,
				)
			} else if alEqual(opstr, "l.fdiv") {
				f32P := alEqual(alStr(d0Ty), "f32")
				return xaBeX64EmitXmmBinopEx(
					89,
					d0Xloc,
					nth(0, args),
					nth(1, args),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
					func() any { if alTruthy(f32P) { return "f32" }; return "f64" }(),
					f32P,
					nil,
				)
			} else if alEqual(opstr, "l.fsqrt") {
				f32P := alEqual(alStr(d0Ty), "f32")
				ety := func() any { if alTruthy(f32P) { return "f32" }; return "f64" }()
				dx := xaBeX64OpXmmId(d0Xloc)
				tx := func() any { if (dx >= 0) { return dx }; return xaBeX64PickXmmTemp(nil) }()
				tmp0 := xaBeX64FrTmp0(fr)
				s0 := func() any { if (dx < 0) { return xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5, tmp0, tx), st) }; return st }()
				s1 := xaBeX64LoadOpXmmTyped(alHead(args), ety, tx, locMap, vmap, fr, dataMap, s0)
				s2 := func() any { if alTruthy(f32P) { return xaBeX64Emit([]any{116, tx, tx}, s1) }; return s1 }()
				s3 := xaBeX64Emit([]any{90, tx, tx}, s2)
				s4 := func() any { if alTruthy(f32P) { return xaBeX64Emit([]any{117, tx, tx}, s3) }; return s3 }()
				s5 := xaBeX64StoreXmm(d0Xloc, tx, fr, s4)
				if (dx < 0) {
					return xaBeX64Emit(xaBeX64XmmRestIns(fr, tx, 5, tmp0), s5)
				} else {
					return s5
				}
			} else if alEqual(opstr, "l.fma") {
				return xaBeX64EmitFma(
					d0Xloc,
					d0Ty,
					nth(0, args),
					nth(1, args),
					nth(2, args),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else if alEqual(opstr, "l.fcmp") {
				return xaBeX64EmitFcmp(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st)
			} else if alEqual(opstr, "l.fence") {
				ord := func() any {
					h := xaAirVGetAttr(xaAirInstAttrs(ins), "ord")
					if (h == nil) {
						return "sc"
					} else {
						return alStr(alTail(h))
					}
				}()
				if (alEqual(ord, "sc") || alEqual(ord, "acqrel")) {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{4, 11, 0}, __th_1)
					return xaBeX64Emit([]any{73, 5, xaBeX64FrTmp2(fr), 11}, __th_2)
				} else {
					return st
				}
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 99:
			if alEqual(opstr, "l.clo.self") {
				return st
			} else if alEqual(opstr, "l.ctz") {
				rD := func() any { if (xaBeX64OpGprId(d0Xloc) >= 0) { return xaBeX64OpGprId(d0Xloc) }; return 11 }()
				opA := alHead(args)
				ag := func() any { if alEq(xaAirVOpTag(opA), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr)) }; return -1 }()
				srcR := func() any { if (ag >= 0) { return ag }; return 11 }()
				lzeroR := xaBeX64NewLbl(".Lctz0_", st)
				lzero := alHead(lzeroR)
				ldnR := xaBeX64NewLbl(".Lctzd_", alTail(lzeroR))
				ldn := alHead(ldnR)
				st0 := func() any { if (srcR == ag) { return alTail(ldnR) }; return xaBeX64LoadOpGpr(opA, 11, locMap, vmap, fr, nil, dataMap, alTail(ldnR)) }()
				if ((!(rD == 11)) && (!(srcR == 11))) {
					__th_1 := st0
					__th_2 := xaBeX64Emit([]any{4, 11, 64}, __th_1)
					__th_3 := xaBeX64Emit([]any{78, rD, srcR}, __th_2)
					__th_4 := xaBeX64Emit([]any{76, "e", rD, 11}, __th_3)
					return xaBeX64StoreGpr(d0Xloc, rD, __th_4)
				} else if (!(rD == 11)) {
					__th_1 := st0
					__th_2 := xaBeX64Emit([]any{4, rD, 64}, __th_1)
					__th_3 := xaBeX64Emit([]any{78, 11, 11}, __th_2)
					__th_4 := xaBeX64Emit([]any{76, "ne", rD, 11}, __th_3)
					return xaBeX64StoreGpr(d0Xloc, rD, __th_4)
				} else {
					__th_1 := st0
					__th_2 := xaBeX64Emit([]any{28, srcR, srcR}, __th_1)
					__th_3 := xaBeX64Emit([]any{5, "e", lzero}, __th_2)
					__th_4 := xaBeX64Emit([]any{78, rD, srcR}, __th_3)
					__th_5 := xaBeX64Emit([]any{7, ldn}, __th_4)
					__th_6 := xaBeX64Emit([]any{0, lzero}, __th_5)
					__th_7 := xaBeX64Emit([]any{4, rD, 64}, __th_6)
					__th_8 := xaBeX64Emit([]any{0, ldn}, __th_7)
					return xaBeX64StoreGpr(d0Xloc, rD, __th_8)
				}
			} else if alEqual(opstr, "l.clz") {
				return xaBeX64EmitClzClean(d0Xloc, alHead(args), locMap, vmap, fr, dataMap, st)
			} else if alEqual(opstr, "l.cvt.i64.f64") {
				dx := xaBeX64OpGprId(d0Xloc)
				rD := func() any { if (dx >= 0) { return dx }; return 11 }()
				tx := xaBeX64PickXmmTemp(nil)
				tmp0 := xaBeX64FrTmp0(fr)
				s0 := func() any {
					__th_1 := st
					__th_2 := xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5, tmp0, tx), __th_1)
					__th_3 := xaBeX64LoadOpXmm(alHead(args), tx, locMap, vmap, fr, dataMap, __th_2)
					__th_4 := xaBeX64Emit([]any{93, rD, tx}, __th_3)
					return xaBeX64Emit(xaBeX64XmmRestIns(fr, tx, 5, tmp0), __th_4)
				}()
				return xaBeX64StoreGpr(d0Xloc, rD, s0)
			} else if alEqual(opstr, "l.cvt.f64.i64") {
				dx := xaBeX64OpXmmId(d0Xloc)
				tx := func() any { if (dx >= 0) { return dx }; return xaBeX64PickXmmTemp(nil) }()
				tmp0 := xaBeX64FrTmp0(fr)
				s0 := func() any { if (dx < 0) { return xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5, tmp0, tx), st) }; return st }()
				s1 := func() any {
					__th_1 := s0
					__th_2 := xaBeX64LoadOpGpr(alHead(args), 11, locMap, vmap, fr, nil, dataMap, __th_1)
					__th_3 := xaBeX64Emit([]any{92, tx, 11}, __th_2)
					return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3)
				}()
				if (dx < 0) {
					return xaBeX64Emit(xaBeX64XmmRestIns(fr, tx, 5, tmp0), s1)
				} else {
					return s1
				}
			} else if alEqual(opstr, "l.cvt.f32.f64") {
				dx := xaBeX64OpXmmId(d0Xloc)
				tx := func() any { if (dx >= 0) { return dx }; return xaBeX64PickXmmTemp(nil) }()
				tmp0 := xaBeX64FrTmp0(fr)
				s0 := func() any { if (dx < 0) { return xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5, tmp0, tx), st) }; return st }()
				s1 := func() any {
					__th_1 := s0
					__th_2 := xaBeX64LoadOpXmm(alHead(args), tx, locMap, vmap, fr, dataMap, __th_1)
					__th_3 := xaBeX64Emit([]any{117, tx, tx}, __th_2)
					return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3)
				}()
				if (dx < 0) {
					return xaBeX64Emit(xaBeX64XmmRestIns(fr, tx, 5, tmp0), s1)
				} else {
					return s1
				}
			} else if alEqual(opstr, "l.cvt.f64.f32") {
				dx := xaBeX64OpXmmId(d0Xloc)
				tx := func() any { if (dx >= 0) { return dx }; return xaBeX64PickXmmTemp(nil) }()
				tmp0 := xaBeX64FrTmp0(fr)
				s0 := func() any { if (dx < 0) { return xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5, tmp0, tx), st) }; return st }()
				s1 := func() any {
					__th_1 := s0
					__th_2 := xaBeX64LoadOpXmm(alHead(args), tx, locMap, vmap, fr, dataMap, __th_1)
					__th_3 := xaBeX64Emit([]any{116, tx, tx}, __th_2)
					return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3)
				}()
				if (dx < 0) {
					return xaBeX64Emit(xaBeX64XmmRestIns(fr, tx, 5, tmp0), s1)
				} else {
					return s1
				}
			} else if alEqual(opstr, "l.cas") {
				hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
				mty := func() any { if alTruthy(hasTy) { return alStr(xaAirVOpArg1(alHead(args))) }; return alStr(d0Ty) }()
				rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
				if (alEqual(mty, "b1") ||
					alEqual(mty, "i8") ||
					alEqual(mty, "i16") ||
					alEqual(mty, "i32") ||
					alEqual(mty, "f32")) {
					return xaBeX64EmitSub64Atomic("cas", mty, dsts, rem, locMap, vmap, fr, dataMap, st)
				} else {
					s1 := xaBeX64EmitCas64Core(
						d0Xloc,
						nth(0, rem),
						nth(1, rem),
						nth(2, rem),
						nth(3, rem),
						locMap,
						vmap,
						fr,
						dataMap,
						st,
					)
					if (xaListLen(dsts) >= 2) {
						d1Xloc := xaBeX64VregLoc(xaAirVDstName(nth(1, dsts)), locMap, vmap, fr)
						d1g := xaBeX64OpGprId(d1Xloc)
						if (d1g >= 0) {
							__th_1 := s1
							__th_2 := xaBeX64Emit([]any{140, "e", d1g}, __th_1)
							return xaBeX64Emit([]any{141, d1g}, __th_2)
						} else {
							t0 := xaBeX64PickGprTemp([]any{0})
							tmp0 := xaBeX64FrTmp0(fr)
							__th_1 := s1
							__th_2 := xaBeX64Emit([]any{3, 5, tmp0, t0}, __th_1)
							__th_3 := xaBeX64Emit([]any{140, "e", t0}, __th_2)
							__th_4 := xaBeX64Emit([]any{141, t0}, __th_3)
							__th_5 := xaBeX64StoreGpr(d1Xloc, t0, __th_4)
							return xaBeX64Emit([]any{2, t0, 5, tmp0}, __th_5)
						}
					} else {
						return s1
					}
				}
			} else if alEqual(opstr, "l.cycles") {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{68}, __th_1)
				__th_3 := xaBeX64Emit([]any{34, 2, 32}, __th_2)
				__th_4 := xaBeX64Emit([]any{25, 0, 2}, __th_3)
				return xaBeX64StoreGpr(d0Xloc, 0, __th_4)
			} else if alEqual(opstr, "l.cpu.has") {
				return xaBeX64EmitCpuHas(d0Xloc, args, fr, st)
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 104:
			if alEqual(opstr, "l.hp.get") {
				return xaBeX64StoreGpr(d0Xloc, 12, st)
			} else if alEqual(opstr, "l.hp.set") {
				return xaBeX64LoadOpGpr(alHead(args), 12, locMap, vmap, fr, nil, dataMap, st)
			} else if alEqual(opstr, "l.hl.get") {
				return xaBeX64StoreGpr(d0Xloc, 13, st)
			} else if alEqual(opstr, "l.hl.set") {
				return xaBeX64LoadOpGpr(alHead(args), 13, locMap, vmap, fr, nil, dataMap, st)
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 105:
			if alEqual(opstr, "l.i64.to.ptr") {
				return xaBeX64MoveOpToXloc(d0Xloc, alHead(args), locMap, vmap, fr, nil, dataMap, st)
			} else if alEqual(opstr, "l.icache.flush") {
				return st
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 98:
			if alEqual(opstr, "l.bitcast") {
				hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
				srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
				dty := alStr(d0Ty)
				if (alEqual(dty, "f32") && alEq(xaAirVOpTag(srcOp), alSym("imm-f"))) {
					dx := xaBeX64OpXmmId(d0Xloc)
					tx := func() any { if (dx >= 0) { return dx }; return xaBeX64PickXmmTemp(nil) }()
					tmp0 := xaBeX64FrTmp0(fr)
					s0 := func() any { if (dx < 0) { return xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5, tmp0, tx), st) }; return st }()
					s1 := func() any {
						__th_1 := s0
						__th_2 := xaBeX64LoadOpXmmTyped(srcOp, "f32", tx, locMap, vmap, fr, dataMap, __th_1)
						return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_2)
					}()
					if (dx < 0) {
						return xaBeX64Emit(xaBeX64XmmRestIns(fr, tx, 5, tmp0), s1)
					} else {
						return s1
					}
				} else if alEqual(dty, "i32") {
					s1 := xaBeX64MoveOpToXloc(d0Xloc, srcOp, locMap, vmap, fr, nil, dataMap, st)
					dg := xaBeX64OpGprId(d0Xloc)
					if (dg >= 0) {
						return xaBeX64WrapRegWidth(dg, "i32", true, s1)
					} else {
						__th_1 := s1
						__th_2 := xaBeX64LoadGpr(d0Xloc, 11, __th_1)
						__th_3 := xaBeX64WrapRegWidth(11, "i32", true, __th_2)
						return xaBeX64StoreGpr(d0Xloc, 11, __th_3)
					}
				} else {
					return xaBeX64MoveOpToXloc(d0Xloc, srcOp, locMap, vmap, fr, nil, dataMap, st)
				}
			} else if alEqual(opstr, "l.bswap") {
				rD := func() any { if (xaBeX64OpGprId(d0Xloc) >= 0) { return xaBeX64OpGprId(d0Xloc) }; return 11 }()
				t0 := xaBeX64PickGprTemp([]any{rD})
				tmp0 := xaBeX64FrTmp0(fr)
				dty := alStr(d0Ty)
				if alEqual(dty, "i8") {
					__th_1 := st
					__th_2 := xaBeX64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
					__th_3 := xaBeX64WrapRegWidth(rD, "i8", true, __th_2)
					return xaBeX64StoreGpr(d0Xloc, rD, __th_3)
				} else if alEqual(dty, "i16") {
					__th_1 := st
					__th_2 := xaBeX64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
					__th_3 := xaBeX64Emit([]any{138, rD}, __th_2)
					__th_4 := xaBeX64Emit([]any{35, rD, 16}, __th_3)
					__th_5 := xaBeX64WrapRegWidth(rD, "i16", true, __th_4)
					return xaBeX64StoreGpr(d0Xloc, rD, __th_5)
				} else if alEqual(dty, "i32") {
					__th_1 := st
					__th_2 := xaBeX64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
					__th_3 := xaBeX64Emit([]any{138, rD}, __th_2)
					__th_4 := xaBeX64WrapRegWidth(rD, "i32", true, __th_3)
					return xaBeX64StoreGpr(d0Xloc, rD, __th_4)
				} else {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{3, 5, tmp0, t0}, __th_1)
					__th_3 := xaBeX64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, __th_2)
					__th_4 := xaBeX64Emit([]any{1, t0, rD}, __th_3)
					__th_5 := xaBeX64Emit([]any{138, t0}, __th_4)
					__th_6 := xaBeX64Emit([]any{34, t0, 32}, __th_5)
					__th_7 := xaBeX64Emit([]any{35, rD, 32}, __th_6)
					__th_8 := xaBeX64Emit([]any{138, rD}, __th_7)
					__th_9 := xaBeX64Emit([]any{25, rD, t0}, __th_8)
					__th_10 := xaBeX64Emit([]any{2, t0, 5, tmp0}, __th_9)
					return xaBeX64StoreGpr(d0Xloc, rD, __th_10)
				}
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 114:
			if alEqual(opstr, "l.rotr32") {
				dg := xaBeX64OpGprId(d0Xloc)
				rD := func() any { if ((dg >= 0) && (!(dg == 1))) { return dg }; return 11 }()
				dty := alStr(d0Ty)
				wrapTy := func() any { if alEqual(dty, "i32") { return "i32" }; return "i64" }()
				if alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i")) {
					ri := func() any { if (dg >= 0) { return dg }; return 11 }()
					__th_1 := st
					__th_2 := xaBeX64LoadOpGpr(nth(0, args), ri, locMap, vmap, fr, nil, dataMap, __th_1)
					__th_3 := xaBeX64Emit([]any{137, ri, alMod(xaAirVOpArg1(nth(1, args)), 32)}, __th_2)
					__th_4 := xaBeX64WrapRegWidth(ri, wrapTy, true, __th_3)
					return xaBeX64StoreGpr(d0Xloc, ri, __th_4)
				} else {
					aXloc := func() any { if alEq(xaAirVOpTag(nth(0, args)), alSym("var")) { return xaBeX64VregLoc(xaAirVOpArg1(nth(0, args)), locMap, vmap, fr) }; return nil }()
					bXloc := func() any { if alEq(xaAirVOpTag(nth(1, args)), alSym("var")) { return xaBeX64VregLoc(xaAirVOpArg1(nth(1, args)), locMap, vmap, fr) }; return nil }()
					ag := func() any { if (aXloc == nil) { return -1 }; return xaBeX64OpGprId(aXloc) }()
					bg := func() any { if (bXloc == nil) { return -1 }; return xaBeX64OpGprId(bXloc) }()
					f0 := func() any { if (bg >= 0) { return []any{rD, 1, bg} }; return []any{rD, 1} }()
					forb := func() any { if (ag >= 0) { return alCons(ag, f0) }; return f0 }()
					t0 := xaBeX64PickGprTemp(forb)
					tmp0 := xaBeX64FrTmp0(fr)
					tmp1 := xaBeX64FrTmp1(fr)
					needSaveRcx := (!(dg == 1))
					s0 := xaBeX64Emit([]any{3, 5, tmp0, t0}, st)
					s1 := func() any { if alTruthy(needSaveRcx) { return xaBeX64Emit([]any{3, 5, tmp1, 1}, s0) }; return s0 }()
					s2 := func() any {
						__th_1 := s1
						__th_2 := xaBeX64LoadOpGpr(nth(0, args), t0, locMap, vmap, fr, nil, dataMap, __th_1)
						__th_3 := xaBeX64Emit([]any{56, t0, t0}, __th_2)
						__th_4 := xaBeX64LoadOpGpr(nth(1, args), 1, locMap, vmap, fr, nil, dataMap, __th_3)
						__th_5 := xaBeX64Emit([]any{31, 1, 31}, __th_4)
						__th_6 := xaBeX64Emit([]any{1, rD, t0}, __th_5)
						__th_7 := xaBeX64Emit([]any{58, rD}, __th_6)
						__th_8 := xaBeX64Emit([]any{61, 1}, __th_7)
						__th_9 := xaBeX64Emit([]any{11, 1, 32}, __th_8)
						__th_10 := xaBeX64Emit([]any{31, 1, 31}, __th_9)
						__th_11 := xaBeX64Emit([]any{57, t0}, __th_10)
						__th_12 := xaBeX64Emit([]any{56, t0, t0}, __th_11)
						__th_13 := xaBeX64Emit([]any{25, rD, t0}, __th_12)
						return xaBeX64WrapRegWidth(rD, wrapTy, true, __th_13)
					}()
					s3 := func() any { if alTruthy(needSaveRcx) { return xaBeX64Emit([]any{2, 1, 5, tmp1}, s2) }; return s2 }()
					__th_1 := s3
					__th_2 := xaBeX64Emit([]any{2, t0, 5, tmp0}, __th_1)
					return xaBeX64StoreGpr(d0Xloc, rD, __th_2)
				}
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		default:
			panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
		}
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
	}
}

// Map a symbolic Linux x86-64 syscall name (read, mmap, statx, close_range, etc.) to its ABI syscall number.
func xaBeX64SysNum(sname any) any {
	if alEqual(sname, "read") {
		return 0
	} else if alEqual(sname, "write") {
		return 1
	} else if alEqual(sname, "open") {
		return 2
	} else if alEqual(sname, "close") {
		return 3
	} else if alEqual(sname, "stat") {
		return 4
	} else if alEqual(sname, "fstat") {
		return 5
	} else if alEqual(sname, "lstat") {
		return 6
	} else if alEqual(sname, "poll") {
		return 7
	} else if alEqual(sname, "lseek") {
		return 8
	} else if alEqual(sname, "mmap") {
		return 9
	} else if alEqual(sname, "mprotect") {
		return 10
	} else if alEqual(sname, "munmap") {
		return 11
	} else if alEqual(sname, "brk") {
		return 12
	} else if alEqual(sname, "rt_sigaction") {
		return 13
	} else if alEqual(sname, "ioctl") {
		return 16
	} else if alEqual(sname, "pread64") {
		return 17
	} else if alEqual(sname, "pwrite64") {
		return 18
	} else if alEqual(sname, "pipe") {
		return 22
	} else if alEqual(sname, "sched_yield") {
		return 24
	} else if alEqual(sname, "dup") {
		return 32
	} else if alEqual(sname, "dup2") {
		return 33
	} else if alEqual(sname, "nanosleep") {
		return 35
	} else if alEqual(sname, "getpid") {
		return 39
	} else if alEqual(sname, "socket") {
		return 41
	} else if alEqual(sname, "connect") {
		return 42
	} else if alEqual(sname, "accept") {
		return 43
	} else if alEqual(sname, "sendto") {
		return 44
	} else if alEqual(sname, "recvfrom") {
		return 45
	} else if alEqual(sname, "shutdown") {
		return 48
	} else if alEqual(sname, "bind") {
		return 49
	} else if alEqual(sname, "listen") {
		return 50
	} else if alEqual(sname, "setsockopt") {
		return 54
	} else if alEqual(sname, "getsockopt") {
		return 55
	} else if alEqual(sname, "clone") {
		return 56
	} else if alEqual(sname, "fork") {
		return 57
	} else if alEqual(sname, "execve") {
		return 59
	} else if alEqual(sname, "exit") {
		return 60
	} else if alEqual(sname, "wait4") {
		return 61
	} else if alEqual(sname, "kill") {
		return 62
	} else if alEqual(sname, "fcntl") {
		return 72
	} else if alEqual(sname, "flock") {
		return 73
	} else if alEqual(sname, "fsync") {
		return 74
	} else if alEqual(sname, "fdatasync") {
		return 75
	} else if alEqual(sname, "ftruncate") {
		return 77
	} else if alEqual(sname, "getcwd") {
		return 79
	} else if alEqual(sname, "chdir") {
		return 80
	} else if alEqual(sname, "rename") {
		return 82
	} else if alEqual(sname, "mkdir") {
		return 83
	} else if alEqual(sname, "rmdir") {
		return 84
	} else if alEqual(sname, "unlink") {
		return 87
	} else if alEqual(sname, "readlink") {
		return 89
	} else if alEqual(sname, "chmod") {
		return 90
	} else if alEqual(sname, "fchmod") {
		return 91
	} else if alEqual(sname, "umask") {
		return 95
	} else if alEqual(sname, "getrlimit") {
		return 97
	} else if alEqual(sname, "getuid") {
		return 102
	} else if alEqual(sname, "getgid") {
		return 104
	} else if alEqual(sname, "geteuid") {
		return 107
	} else if alEqual(sname, "getegid") {
		return 108
	} else if alEqual(sname, "getppid") {
		return 110
	} else if alEqual(sname, "prctl") {
		return 157
	} else if alEqual(sname, "arch_prctl") {
		return 158
	} else if alEqual(sname, "gettid") {
		return 186
	} else if alEqual(sname, "futex") {
		return 202
	} else if alEqual(sname, "getdents64") {
		return 217
	} else if alEqual(sname, "clock_gettime") {
		return 228
	} else if alEqual(sname, "exit_group") {
		return 231
	} else if alEqual(sname, "openat") {
		return 257
	} else if alEqual(sname, "mkdirat") {
		return 258
	} else if alEqual(sname, "newfstatat") {
		return 262
	} else if alEqual(sname, "unlinkat") {
		return 263
	} else if alEqual(sname, "renameat") {
		return 264
	} else if alEqual(sname, "readlinkat") {
		return 267
	} else if alEqual(sname, "fchmodat") {
		return 268
	} else if alEqual(sname, "ppoll") {
		return 271
	} else if alEqual(sname, "accept4") {
		return 288
	} else if alEqual(sname, "dup3") {
		return 292
	} else if alEqual(sname, "pipe2") {
		return 293
	} else if alEqual(sname, "prlimit64") {
		return 302
	} else if alEqual(sname, "renameat2") {
		return 316
	} else if alEqual(sname, "seccomp") {
		return 317
	} else if alEqual(sname, "getrandom") {
		return 318
	} else if alEqual(sname, "statx") {
		return 332
	} else if alEqual(sname, "close_range") {
		return 436
	} else {
		return nil
	}
}

// Exact hardware FMA (via rt_has_avx2_fma) + clean scalar fallback
func xaBeX64EmitFma(dstXloc any, d0Ty any, opA any, opB any, opC any, locMap any, vmap any, fr any, dataMap any, st any) any {
	ety := func() any { if alEqual(alStr(d0Ty), "f32") { return "f32" }; return "f64" }()
	return xaBeX64EmitHwFmaCore(nil, ety, dstXloc, opA, opB, opC, locMap, vmap, fr, dataMap, st)
}

// Collect (dst-param-loc . src-arg-loc) parallel-copy pairs for variable arguments on a block edge; 32-byte vector
// params move as "ymmN" register pairs (all 256 bits), never through 16-byte slots.
func xaBeX64BrefVarPairs(bparams any, argOps any, vmap any, locMap any, vrepM any, acc any) any {
	if ((bparams == nil) || (argOps == nil)) {
		return reverse(acc)
	} else {
		p := alHead(bparams)
		aop := alHead(argOps)
		if (!(alEq(xaAirVOpTag(aop), alSym("var")))) {
			return xaBeX64BrefVarPairs(alTail(bparams), alTail(argOps), vmap, locMap, vrepM, acc)
		} else {
			dvid := alGet(vmap, xaAirVParamName(p))
			svid := alGet(vmap, xaAirVOpArg1(aop))
			if ((dvid == nil) || (svid == nil)) {
				return xaBeX64BrefVarPairs(alTail(bparams), alTail(argOps), vmap, locMap, vrepM, acc)
			} else {
				dloc := alGet(locMap, dvid)
				sloc := alGet(locMap, svid)
				if ((dloc == nil) || (sloc == nil)) {
					return xaBeX64BrefVarPairs(alTail(bparams), alTail(argOps), vmap, locMap, vrepM, acc)
				} else if (xaBeX64VBytes(xaAirVParamType(p)) > 16) {
					return xaBeX64BrefVarPairs(
						alTail(bparams),
						alTail(argOps),
						vmap,
						locMap,
						vrepM,
						alCons(alCons(xaBeX64YmmLoc(dloc), xaBeX64YmmLoc(sloc)), acc),
					)
				} else {
					return xaBeX64BrefVarPairs(
						alTail(bparams),
						alTail(argOps),
						vmap,
						locMap,
						vrepM,
						alCons(alCons(xaAirRaParcopyTagLoc(dvid, dloc, vrepM), xaAirRaParcopyTagLoc(svid, sloc, vrepM)), acc),
					)
				}
			}
		}
	}
}

// Whether any edge-copy pair moves a 256-bit "ymmN" register location.
func xaBeX64PairsHaveYmmP(pairs any) any {
	if (pairs == nil) {
		return nil
	} else if ((xaBeX64YmmId(alHead(alHead(pairs))) >= 0) || (xaBeX64YmmId(alTail(alHead(pairs))) >= 0)) {
		return true
	} else {
		return xaBeX64PairsHaveYmmP(alTail(pairs))
	}
}

// Rename every "xmmN" register location of an edge holding a 256-bit copy to "ymmN", so the parallel-copy
// scheduler sees one name per physical register (its dependency order compares names) and register moves copy
// all 256 bits; a narrower value moving to or from a slot keeps its XMM width (see `xa-be-x64-mov-xloc`).
func xaBeX64PairsWiden(pairs any, acc any) any {
	if (pairs == nil) {
		return reverse(acc)
	} else {
		p := alHead(pairs)
		d := alHead(p)
		s := alTail(p)
		d1 := func() any { if (xaBeX64XmmId(d) >= 0) { return alCat("ymm", alStr(xaBeX64XmmId(d))) }; return d }()
		s1 := func() any { if (xaBeX64XmmId(s) >= 0) { return alCat("ymm", alStr(xaBeX64XmmId(s))) }; return s }()
		return xaBeX64PairsWiden(alTail(pairs), alCons(alCons(d1, s1), acc))
	}
}

// Resolve SSA block-argument variable transfers on an outgoing edge into a cycle-free move list
// (fast-pathing 0/1-move non-SIMD edges to skip YMM widening and full parallel-copy cycle resolution).
func xaBeX64BrefEdgeMovs(bref any, airFn any, ctx any) any {
	bargs := xaAirVOpArg2(bref)
	if (bargs == nil) {
		return nil
	} else {
		fr := alAt(ctx, 4)
		dstBid := alGet(alAt(ctx, 7), xaAirVOpArg1(bref))
		dblk := xaAirVBlkAt(xaAirFnBlocks(airFn), dstBid)
		pairs0 := xaBeX64BrefVarPairs(
			xaAirBlkParams(dblk),
			bargs,
			alAt(ctx, 3),
			alAt(ctx, 2),
			xaBeX64FrVrepM(fr),
			nil,
		)
		if (pairs0 == nil) {
			return nil
		} else {
			pairs := func() any { if (alTruthy(xaBeX64FrHasSimd(fr)) && alTruthy(xaBeX64PairsHaveYmmP(pairs0))) { return xaBeX64PairsWiden(pairs0, nil) }; return pairs0 }()
			if (alTail(pairs) == nil) {
				d := alHead(alHead(pairs))
				s := alTail(alHead(pairs))
				if alEqual(d, s) {
					return nil
				} else {
					return []any{[]any{alSym("mov"), d, s}}
				}
			} else {
				movs := xaAirRaResolveParcopy(pairs, "r11")
				if (pairp(movs) && alEq(alHead(movs), alSym("err"))) {
					panic(alCat("Edge parcopy error: ", nth(1, movs)))
				} else {
					return movs
				}
			}
		}
	}
}

// Materialize constant block arguments into their target block-parameter locations on an outgoing edge.
func xaBeX64ConstEdgeArgs(bparams any, argOps any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if ((bparams == nil) || (argOps == nil)) {
		return st
	} else {
		p := alHead(bparams)
		aop := alHead(argOps)
		if alEq(xaAirVOpTag(aop), alSym("var")) {
			return xaBeX64ConstEdgeArgs(alTail(bparams), alTail(argOps), locMap, vmap, fr, dataMap, st)
		} else {
			ploc := xaBeX64VregLoc(xaAirVParamName(p), locMap, vmap, fr)
			boxP := xaAirVTypeIsP(xaAirVParamType(p), "val")
			return xaBeX64ConstEdgeArgs(
				alTail(bparams),
				alTail(argOps),
				locMap,
				vmap,
				fr,
				dataMap,
				xaBeX64MoveOpToXloc(ploc, aop, locMap, vmap, fr, boxP, dataMap, st),
			)
		}
	}
}

// Return true if a block reference passes any non-variable (constant) edge argument.
func xaBeX64EdgeHasConstP(argOps any) any {
	if (argOps == nil) {
		return nil
	} else if (!(alEq(xaAirVOpTag(alHead(argOps)), alSym("var")))) {
		return true
	} else {
		return xaBeX64EdgeHasConstP(alTail(argOps))
	}
}

// Check whether branching to a block reference requires emitting any variable or constant edge copies.
func xaBeX64BrefHasCopiesP(bref any, airFn any, ctx any) any {
	bargs := xaAirVOpArg2(bref)
	if (bargs == nil) {
		return nil
	} else {
		return alOr(
			xaBeX64EdgeHasConstP(bargs),
			func() any {
				return pairp(xaBeX64BrefEdgeMovs(bref, airFn, ctx))
			},
		)
	}
}

// Emit pre-resolved variable parcopy moves followed by constant argument materializations for an edge.
func xaBeX64EmitEdgeCopiesMovs(movs any, bref any, airFn any, ctx any, st any) any {
	bargs := xaAirVOpArg2(bref)
	if ((movs == nil) && (bargs == nil)) {
		return st
	} else {
		fr := alAt(ctx, 4)
		st1 := func() any { if (movs == nil) { return st }; return xaBeX64EmitParcopyMovs(movs, fr, st) }()
		if (bargs == nil) {
			return st1
		} else {
			dstBid := alGet(alAt(ctx, 7), xaAirVOpArg1(bref))
			dblk := xaAirVBlkAt(xaAirFnBlocks(airFn), dstBid)
			return xaBeX64ConstEdgeArgs(
				xaAirBlkParams(dblk),
				bargs,
				alAt(ctx, 2),
				alAt(ctx, 3),
				fr,
				alAt(ctx, 1),
				st1,
			)
		}
	}
}

// Resolve and emit all variable and constant SSA block-argument transfers for one CFG edge.
func xaBeX64EmitEdgeCopies(srcBid any, bref any, airFn any, ctx any, st any) any {
	if (xaAirVOpArg2(bref) == nil) {
		return st
	} else {
		return xaBeX64EmitEdgeCopiesMovs(xaBeX64BrefEdgeMovs(bref, airFn, ctx), bref, airFn, ctx, st)
	}
}

// Emit edge copies for a block reference and jump to its label unless it falls through to next-bid.
func xaBeX64EmitJumpToBref(srcBid any, bref0 any, nextBid any, airFn any, ctx any, st any) any {
	bjoinM := alAt(ctx, 9)
	bref := func() any { if (bjoinM == nil) { return bref0 }; return xaBeX64ResolveBref(bref0, bjoinM, 6) }()
	bname := xaAirVOpArg1(bref)
	dstBid := alGet(alAt(ctx, 7), bname)
	dstLbl := alGet(alAt(ctx, 6), dstBid)
	st1 := xaBeX64EmitEdgeCopies(srcBid, bref, airFn, ctx, st)
	if ((!(nextBid == nil)) && (dstBid == nextBid)) {
		return st1
	} else {
		return xaBeX64Emit([]any{7, dstLbl}, st1)
	}
}

// Materialize immediate arguments (with per-item boxing and f32/f64 typing) into target GPR/XMM regs.
func xaBeX64LoadImmTypedArgs(items any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if (items == nil) {
		return st
	} else {
		it := alHead(items)
		rname := nth(0, it)
		op := nth(1, it)
		boxP := nth(2, it)
		ety := nth(3, it)
		gid := xaBeX64GprId(rname)
		if (gid >= 0) {
			return xaBeX64LoadImmTypedArgs(
				alTail(items),
				locMap,
				vmap,
				fr,
				dataMap,
				xaBeX64LoadConstReg(op, gid, boxP, dataMap, st),
			)
		} else {
			xid := xaBeX64XmmId(rname)
			return xaBeX64LoadImmTypedArgs(
				alTail(items),
				locMap,
				vmap,
				fr,
				dataMap,
				xaBeX64LoadOpXmmTyped(op, ety, xid, locMap, vmap, fr, dataMap, st),
			)
		}
	}
}

// Split `ret` operands into GPR return items and FP/SIMD return items while preserving vector types.
func xaBeX64PartitionRetArgs(args any, rets any, valtbl any, gacc any, facc any) any {
	if (args == nil) {
		return alCons(reverse(gacc), reverse(facc))
	} else {
		op := alHead(args)
		rty0 := func() any { if pairp(rets) { return alHead(rets) }; return xaAirVOpType(op, valtbl) }()
		rty := func() any {
			if (rty0 == nil) {
				return nil
			} else if pairp(rty0) {
				return rty0
			} else {
				return alStr(rty0)
			}
		}()
		rk := xaAirRaRepKind(xaAirRaNormRep(func() any { if (rty == nil) { return "val" }; return rty }()))
		fpOrSimd := (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd")))
		item := alCons(op, rty)
		nrets := func() any { if pairp(rets) { return alTail(rets) }; return nil }()
		if alTruthy(fpOrSimd) {
			return xaBeX64PartitionRetArgs(alTail(args), nrets, valtbl, gacc, alCons(item, facc))
		} else {
			return xaBeX64PartitionRetArgs(alTail(args), nrets, valtbl, alCons(item, gacc), facc)
		}
	}
}

// Separate typed operands into register parcopy pairs (for vregs) and immediate load descriptors.
func xaBeX64TypedRegPairs(items any, regs any, rkSimdP any, vmap any, locMap any, regAcc any, immAcc any) any {
	if ((items == nil) || (regs == nil)) {
		return alCons(reverse(regAcc), reverse(immAcc))
	} else {
		it := alHead(items)
		op := alHead(it)
		rty := alTail(it)
		rname := alHead(regs)
		rk := xaAirRaRepKind(xaAirRaNormRep(func() any { if (rty == nil) { return "val" }; return rty }()))
		simdP := alAnd(rkSimdP, func() any { return alEq(rk, alSym("simd")) })
		boxP := alEqual(alStr(rty), "val")
		if alEq(xaAirVOpTag(op), alSym("var")) {
			loc0 := alGet(locMap, alGet(vmap, xaAirVOpArg1(op)))
			loc := func() any { if (alTruthy(simdP) && alTruthy(xaAirRaRawSlotP(loc0))) { return []any{alSym("simd-slot"), nth(1, loc0)} }; return loc0 }()
			return xaBeX64TypedRegPairs(
				alTail(items),
				alTail(regs),
				rkSimdP,
				vmap,
				locMap,
				alCons(alCons(rname, loc), regAcc),
				immAcc,
			)
		} else {
			return xaBeX64TypedRegPairs(
				alTail(items),
				alTail(regs),
				rkSimdP,
				vmap,
				locMap,
				regAcc,
				alCons([]any{rname, op, boxP, rty}, immAcc),
			)
		}
	}
}

// Store multi-value GPR return values at indices 4..7 into thread-context mv-roots (gs:[232..256]).
func xaBeX64StoreMvExtraTyped(items any, idx any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if (items == nil) {
		return st
	} else if (idx < 4) {
		return xaBeX64StoreMvExtraTyped(alTail(items), alWrap((idx + 1)), locMap, vmap, fr, dataMap, st)
	} else if (!alTruthy(xaBeX64MvOffOkP(idx))) {
		panic(alCat("x64 MV return overflow: mv-roots max 4 qwords (TC 232..263), got idx ", alStr(idx)))
	} else {
		it := alHead(items)
		op := alHead(it)
		boxP := alEqual(alStr(alTail(it)), "val")
		gsOff := alWrap((232 + alWrap((8 * alWrap((idx - 4))))))
		return xaBeX64StoreMvExtraTyped(
			alTail(items),
			alWrap((idx + 1)),
			locMap,
			vmap,
			fr,
			dataMap,
			func() any {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(op, 11, locMap, vmap, fr, boxP, dataMap, __th_1)
				return xaBeX64Emit([]any{71, gsOff, 11}, __th_2)
			}(),
		)
	}
}

// Lower `ret`: populate xmm0..xmm7 and GPR return lanes (setting gs:[216]/gs:[224] for MV returns
// or clearing gs:[224] for single returns), run profiler exit + epilogue, and emit `ret`.
func xaBeX64EmitRet(args any, airFn any, ctx any, st any) any {
	fr := alAt(ctx, 4)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	dataMap := alAt(ctx, 1)
	valtbl := xaAirFnValtbl(airFn)
	part := xaBeX64PartitionRetArgs(args, xaAirFnRets(airFn), valtbl, nil, nil)
	gprItems := alHead(part)
	fpItems := alTail(part)
	_fpChk := func() any { if alTruthy(xaBeX64FpRetCountOkP(xaListLen(fpItems))) { return nil }; return func() any { panic(alCat("x64 ret FP overflow: max 8 FP/SIMD return regs, got ", alStr(xaListLen(fpItems)))) }() }()
	tfp := []any{"xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"}
	fpSp := func() any { if (fpItems == nil) { return alCons(nil, nil) }; return xaBeX64TypedRegPairs(fpItems, tfp, true, vmap, locMap, nil, nil) }()
	fpMovs := func() any { if (alHead(fpSp) == nil) { return nil }; return xaAirRaResolveParcopy(alHead(fpSp), "r11") }()
	stFp := func() any {
		if (pairp(fpMovs) && alEq(alHead(fpMovs), alSym("err"))) {
			panic(alCat("Ret FP parcopy error: ", nth(1, fpMovs)))
		} else {
			__th_1 := st
			__th_2 := xaBeX64EmitParcopyMovs(fpMovs, fr, __th_1)
			return xaBeX64LoadImmTypedArgs(alTail(fpSp), locMap, vmap, fr, dataMap, __th_2)
		}
	}()
	ng := xaListLen(gprItems)
	if (ng == 0) {
		__th_1 := stFp
		__th_2 := xaBeX64Emit([]any{4, 0, 7}, __th_1)
		__th_3 := xaBeX64Emit([]any{150, 224, 0}, __th_2)
		__th_4 := xaBeX64EmitProfExit(fr, __th_3)
		__th_5 := xaBeX64EmitEpilogue(fr, __th_4)
		return xaBeX64Emit([]any{21}, __th_5)
	} else if (ng == 1) {
		it0 := alHead(gprItems)
		a0 := alHead(it0)
		box0 := alEqual(alStr(alTail(it0)), "val")
		__th_1 := stFp
		__th_2 := xaBeX64LoadOpGpr(a0, 0, locMap, vmap, fr, box0, dataMap, __th_1)
		__th_3 := xaBeX64Emit([]any{150, 224, 0}, __th_2)
		__th_4 := xaBeX64EmitProfExit(fr, __th_3)
		__th_5 := xaBeX64EmitEpilogue(fr, __th_4)
		return xaBeX64Emit([]any{21}, __th_5)
	} else {
		st1 := xaBeX64StoreMvExtraTyped(gprItems, 0, locMap, vmap, fr, dataMap, stFp)
		mvPairs := xaBeX64TypedRegPairs(gprItems, []any{"rax", "rdx", "rcx", "r8"}, nil, vmap, locMap, nil, nil)
		regPairs := alHead(mvPairs)
		immItems := alTail(mvPairs)
		movs := func() any { if (regPairs == nil) { return nil }; return xaAirRaResolveParcopy(regPairs, "r11") }()
		st2 := func() any { if (pairp(movs) && alEq(alHead(movs), alSym("err"))) { return func() any { panic(alCat("Ret MV parcopy error: ", nth(1, movs))) }() }; return xaBeX64EmitParcopyMovs(movs, fr, st1) }()
		st3 := xaBeX64LoadImmTypedArgs(immItems, locMap, vmap, fr, dataMap, st2)
		framelessP := xaBeX64FrFramelessP(fr)
		st4 := func() any {
			__th_1 := st3
			__th_2 := xaBeX64Emit([]any{4, 11, ng}, __th_1)
			__th_3 := xaBeX64Emit([]any{71, 216, 11}, __th_2)
			__th_4 := xaBeX64Emit(
				func() any { if alTruthy(framelessP) { return []any{14, 11, 4, 8} }; return []any{14, 11, 5, 16} }(),
				__th_3,
			)
			return xaBeX64Emit([]any{71, 224, 11}, __th_4)
		}()
		__th_1 := st4
		__th_2 := xaBeX64EmitProfExit(fr, __th_1)
		__th_3 := xaBeX64EmitEpilogue(fr, __th_2)
		return xaBeX64Emit([]any{21}, __th_3)
	}
}

// Store extra multi-value catch-ret operands (index >= 4) into thread-context mv-roots (gs:[232..256]).
func xaBeX64StoreMvExtra(args any, idx any, boxP any, locMap any, vmap any, fr any, dataMap any, st any) any {
	if (args == nil) {
		return st
	} else if (idx < 4) {
		return xaBeX64StoreMvExtra(alTail(args), alWrap((idx + 1)), boxP, locMap, vmap, fr, dataMap, st)
	} else if (!alTruthy(xaBeX64MvOffOkP(idx))) {
		panic(alCat("x64 MV catch-ret overflow: mv-roots max 4 qwords (TC 232..263), got idx ", alStr(idx)))
	} else {
		gsOff := alWrap((232 + alWrap((8 * alWrap((idx - 4))))))
		return xaBeX64StoreMvExtra(
			alTail(args),
			alWrap((idx + 1)),
			boxP,
			locMap,
			vmap,
			fr,
			dataMap,
			func() any {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(alHead(args), 11, locMap, vmap, fr, boxP, dataMap, __th_1)
				return xaBeX64Emit([]any{71, gsOff, 11}, __th_2)
			}(),
		)
	}
}

// Partition operands for MV catch-ret or l.sys into fixed-register parcopy pairs and immediate items.
func xaBeX64MvRegPairsTyped(args any, regs any, boxP any, locMap any, vmap any, regAcc any, immAcc any) any {
	if ((args == nil) || (regs == nil)) {
		return alCons(reverse(regAcc), reverse(immAcc))
	} else {
		op := alHead(args)
		rname := alHead(regs)
		if alEq(xaAirVOpTag(op), alSym("var")) {
			loc := alGet(locMap, alGet(vmap, xaAirVOpArg1(op)))
			return xaBeX64MvRegPairsTyped(
				alTail(args),
				alTail(regs),
				boxP,
				locMap,
				vmap,
				alCons(alCons(rname, loc), regAcc),
				immAcc,
			)
		} else {
			return xaBeX64MvRegPairsTyped(
				alTail(args),
				alTail(regs),
				boxP,
				locMap,
				vmap,
				regAcc,
				alCons([]any{rname, op, boxP, "val"}, immAcc),
			)
		}
	}
}

// Forward an active multi-value return across a frame-retaining tailcall by re-stamping
// gs:[224] with the caller's expected rsp before running epilogue and `ret`.
func xaBeX64EmitMvFwdEpilogue(fr any, st any) any {
	lskipR := xaBeX64NewLbl(".Lmvfw_", st)
	lskip := alHead(lskipR)
	__th_1 := alTail(lskipR)
	__th_2 := xaBeX64Emit([]any{70, 9, 224}, __th_1)
	__th_3 := xaBeX64Emit([]any{22, 9, 4}, __th_2)
	__th_4 := xaBeX64Emit([]any{5, "ne", lskip}, __th_3)
	__th_5 := xaBeX64Emit([]any{14, 9, 5, 16}, __th_4)
	__th_6 := xaBeX64Emit([]any{71, 224, 9}, __th_5)
	__th_7 := xaBeX64Emit([]any{0, lskip}, __th_6)
	__th_8 := xaBeX64EmitProfExit(fr, __th_7)
	__th_9 := xaBeX64EmitEpilogue(fr, __th_8)
	return xaBeX64Emit([]any{21}, __th_9)
}

// Map an AIR tailcall `(attr ret-guard <kind>)` attribute to its x86-64 `rt_tail_guard` descriptor code (0..21), or nil.
func xaBeX64RetguardCode(attrs any) any {
	a := xaAirVGetAttr(attrs, "ret-guard")
	if (a == nil) {
		return nil
	} else {
		k := alTail(a)
		if alEqual(k, "any") {
			return 0
		} else if alEqual(k, "fix") {
			return 1
		} else if alEqual(k, "f64") {
			return 2
		} else if (alEqual(k, "string") || alEqual(k, "str")) {
			return 3
		} else if (alEqual(k, "symbol") || alEqual(k, "sym")) {
			return 4
		} else if alEqual(k, "pair") {
			return 5
		} else if alEqual(k, "list") {
			return 6
		} else if alEqual(k, "vec") {
			return 7
		} else if alEqual(k, "map") {
			return 8
		} else if (alEqual(k, "closure") || alEqual(k, "clo") || alEqual(k, "fn")) {
			return 9
		} else if alEqual(k, "slice") {
			return 10
		} else if alEqual(k, "pid") {
			return 11
		} else if alEqual(k, "i64-vec") {
			return 12
		} else if alEqual(k, "f64-vec") {
			return 13
		} else if alEqual(k, "f32-vec") {
			return 14
		} else if alEqual(k, "i32-vec") {
			return 15
		} else if alEqual(k, "u8-vec") {
			return 16
		} else if alEqual(k, "number") {
			return 17
		} else if alEqual(k, "bigint") {
			return 18
		} else if alEqual(k, "future") {
			return 19
		} else if alEqual(k, "raw-f64-struct") {
			return 20
		} else if alEqual(k, "raw-i64-struct") {
			return 21
		} else {
			return nil
		}
	}
}

// Lower tailcall.clo: inline tag-4/arity check + true tail jump (or rt_tail_guard) for matching closures,
// falling back to GC-staged rt_call_clo + MV-forwarding or ret-guard epilogue for variadic or mismatched calls.
func xaBeX64EmitTailcallClo(args any, attrs any, airFn any, ctx any, st any) any {
	opClo := alHead(args)
	cargs := alTail(args)
	argc := xaListLen(cargs)
	fr := alAt(ctx, 4)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	dataMap := alAt(ctx, 1)
	valtbl := xaAirFnValtbl(airFn)
	tg := xaBeX64RetguardCode(attrs)
	lslowR := xaBeX64NewLbl(".Ltcslw_", st)
	lslow := alHead(lslowR)
	st0 := alTail(lslowR)
	st1 := func() any {
		__th_1 := st0
		__th_2 := xaBeX64LoadOpGpr(opClo, 11, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeX64Emit([]any{31, 11, 7}, __th_2)
		__th_4 := xaBeX64Emit([]any{10, 11, 4}, __th_3)
		__th_5 := xaBeX64Emit([]any{5, "ne", lslow}, __th_4)
		__th_6 := xaBeX64LoadOpGpr(opClo, 11, locMap, vmap, fr, nil, dataMap, __th_5)
		__th_7 := xaBeX64Emit([]any{2, 11, 11, 12}, __th_6)
		__th_8 := xaBeX64Emit([]any{10, 11, argc}, __th_7)
		return xaBeX64Emit([]any{5, "ne", lslow}, __th_8)
	}()
	cloPair := func() any { if alEq(xaAirVOpTag(opClo), alSym("var")) { return []any{alCons("r10", alGet(locMap, alGet(vmap, xaAirVOpArg1(opClo))))} }; return nil }()
	st2 := xaBeX64EmitFixedArgsSetup(cargs, cloPair, valtbl, locMap, vmap, fr, dataMap, st1)
	st3 := func() any { if alEq(xaAirVOpTag(opClo), alSym("var")) { return st2 }; return xaBeX64LoadOpGpr(opClo, 10, locMap, vmap, fr, nil, dataMap, st2) }()
	st4a := func() any {
		__th_1 := st3
		__th_2 := xaBeX64EmitProfExit(fr, __th_1)
		__th_3 := xaBeX64EmitEpilogue(fr, __th_2)
		return xaBeX64Emit([]any{2, 11, 10, 4}, __th_3)
	}()
	st4 := func() any {
		if (tg == nil) {
			return xaBeX64Emit([]any{60, 11}, st4a)
		} else {
			__th_1 := st4a
			__th_2 := xaBeX64Emit([]any{4, 0, tg}, __th_1)
			return xaBeX64Emit([]any{7, "rt_tail_guard"}, __th_2)
		}
	}()
	st5 := func() any {
		__th_1 := st4
		__th_2 := xaBeX64Emit([]any{0, lslow}, __th_1)
		__th_3 := xaBeX64StageArgvLoop(cargs, 0, argc, fr, locMap, vmap, dataMap, __th_2)
		__th_4 := xaBeX64LoadOpGpr(opClo, 7, locMap, vmap, fr, nil, dataMap, __th_3)
		__th_5 := xaBeX64Emit([]any{4, 6, argc}, __th_4)
		__th_6 := xaBeX64Emit(
			func() any { if (argc == 0) { return []any{4, 2, 0} }; return []any{14, 2, 5, xaBeX64StageArgvOff(fr, argc)} }(),
			__th_5,
		)
		__th_7 := xaBeX64Emit([]any{4, 11, 0}, __th_6)
		__th_8 := xaBeX64Emit([]any{71, 224, 11}, __th_7)
		__th_9 := xaBeX64Emit([]any{9, "rt_call_clo"}, __th_8)
		return xaBeX64ScrubStageSlots(argc, fr, __th_9)
	}()
	if (tg == nil) {
		return xaBeX64EmitMvFwdEpilogue(fr, st5)
	} else {
		__th_1 := st5
		__th_2 := xaBeX64Emit([]any{4, 11, tg}, __th_1)
		__th_3 := xaBeX64Emit([]any{9, "rt_tail_guard_chk"}, __th_2)
		__th_4 := xaBeX64EmitProfExit(fr, __th_3)
		__th_5 := xaBeX64EmitEpilogue(fr, __th_4)
		return xaBeX64Emit([]any{21}, __th_5)
	}
}

// Lower a sparse `switch` terminator as a linear chain of compare-and-branch arm checks.
func xaBeX64EmitSwitchArms(srcBid any, opScrut any, scrutValP any, arms any, defBref any, nextBid any, airFn any, ctx any, st any) any {
	if (arms == nil) {
		return xaBeX64EmitJumpToBref(srcBid, defBref, nextBid, airFn, ctx, st)
	} else {
		arm := alHead(arms)
		key := xaAirVOpArg1(arm)
		bref := xaAirVOpArg2(arm)
		bname := xaAirVOpArg1(bref)
		dstBid := alGet(alAt(ctx, 7), bname)
		dstLbl := alGet(alAt(ctx, 6), dstBid)
		fr := alAt(ctx, 4)
		locMap := alAt(ctx, 2)
		vmap := alAt(ctx, 3)
		dataMap := alAt(ctx, 1)
		keyOp := func() any {
			if stringp(key) {
				return []any{alSym("imm-sym"), key}
			} else if alTruthy(scrutValP) {
				return []any{alSym("imm-i"), key}
			} else {
				return []any{alSym("imm-i"), key}
			}
		}()
		sg := func() any { if alEq(xaAirVOpTag(opScrut), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opScrut), locMap, vmap, fr)) }; return -1 }()
		movs := xaBeX64BrefEdgeMovs(bref, airFn, ctx)
		hasEc := alOr(xaBeX64EdgeHasConstP(xaAirVOpArg2(bref)), func() any { return pairp(movs) })
		stCmp := func() any {
			if ((sg >= 0) &&
				numberp(key) &&
				alTruthy(func() any {
					kval := func() any { if alTruthy(scrutValP) { return func() any { if alTruthy(xaBeX64FixnumFits(key)) { return (key * 8) }; return nil }() }; return key }()
					return alAnd((!(kval == nil)), func() any { return xaBeX64I32Fits(kval) })
				}())) {
				kval := func() any { if alTruthy(scrutValP) { return (key * 8) }; return key }()
				return xaBeX64Emit([]any{10, sg, kval}, st)
			} else if (sg >= 0) {
				__th_1 := st
				__th_2 := xaBeX64LoadConstReg(keyOp, 11, scrutValP, dataMap, __th_1)
				return xaBeX64Emit([]any{22, sg, 11}, __th_2)
			} else {
				t0 := xaBeX64PickGprTemp(nil)
				tmp0 := xaBeX64FrTmp0(fr)
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{3, 5, tmp0, t0}, __th_1)
				__th_3 := xaBeX64LoadOpGpr(opScrut, t0, locMap, vmap, fr, nil, dataMap, __th_2)
				__th_4 := xaBeX64LoadConstReg(keyOp, 11, scrutValP, dataMap, __th_3)
				__th_5 := xaBeX64Emit([]any{22, t0, 11}, __th_4)
				return xaBeX64Emit([]any{2, t0, 5, tmp0}, __th_5)
			}
		}()
		if (!alTruthy(hasEc)) {
			return xaBeX64EmitSwitchArms(
				srcBid,
				opScrut,
				scrutValP,
				alTail(arms),
				defBref,
				nextBid,
				airFn,
				ctx,
				xaBeX64Emit([]any{5, "e", dstLbl}, stCmp),
			)
		} else {
			lnxtR := xaBeX64NewLbl(".Lswn_", stCmp)
			lnxt := alHead(lnxtR)
			st2 := func() any {
				__th_1 := alTail(lnxtR)
				__th_2 := xaBeX64Emit([]any{5, "ne", lnxt}, __th_1)
				__th_3 := xaBeX64EmitEdgeCopiesMovs(movs, bref, airFn, ctx, __th_2)
				__th_4 := xaBeX64Emit([]any{7, dstLbl}, __th_3)
				return xaBeX64Emit([]any{0, lnxt}, __th_4)
			}()
			return xaBeX64EmitSwitchArms(
				srcBid,
				opScrut,
				scrutValP,
				alTail(arms),
				defBref,
				nextBid,
				airFn,
				ctx,
				st2,
			)
		}
	}
}

// Collect the block ids a switch's arms reach directly (resolved through bjoin-m): the first arm per key whose edge
// needs no constant or move copies, matching xa-be-x64-jtbl-prep-arms; returns (cons seen-keys target-set).
func xaBeX64JtblCollectArms(arms any, bmap any, bjoinM any, airFn any, ctx0 any, seen any, acc any) any {
	if (arms == nil) {
		return alCons(seen, acc)
	} else {
		key := xaAirVOpArg1(alHead(arms))
		bref0 := xaAirVOpArg2(alHead(arms))
		bref := func() any { if (bjoinM == nil) { return bref0 }; return xaBeX64ResolveBref(bref0, bjoinM, 6) }()
		bid := alGet(bmap, xaAirVOpArg1(bref))
		directP := ((!(alHas(seen, key))) && (!(alTruthy(xaBeX64BrefHasCopiesP(bref, airFn, ctx0)))))
		return xaBeX64JtblCollectArms(
			alTail(arms),
			bmap,
			bjoinM,
			airFn,
			ctx0,
			alPut(seen, key, true),
			func() any { if ((!alTruthy(directP)) || (bid == nil) || alHas(acc, bid)) { return acc }; return alPut(acc, bid, true) }(),
		)
	}
}

// Scan blocks for jump-table switch terminators and allocate one global `xjta_b_*` label per unique target block
// (starting with `xjta_` so `alien-ir-verify` resolves it as a jump-table target) with zero trampoline jumps.
func xaBeX64AllocJtblBlkLblsLoop(bids any, lblM any, cmod any) any {
	if (bids == nil) {
		return alCons(lblM, cmod)
	} else {
		bid := alHead(bids)
		lp := xaCmodNextId(cmod)
		cm1 := alTail(lp)
		jbl := xaObjSym("xjta_b_", alHead(lp), cm1)
		return xaBeX64AllocJtblBlkLblsLoop(alTail(bids), alPut(lblM, bid, jbl), cm1)
	}
}

// Scan emitted blocks of `air-fn` for the blocks dense switch jump tables reference directly in .data (copy-free arms
// and copy-free defaults of gapped tables only, so no alias is emitted unreferenced).
func xaBeX64ScanJtblTargets(ord any, blks any, valtbl any, bmap any, bjoinM any, airFn any, ctx0 any, acc any) any {
	if (ord == nil) {
		return acc
	} else {
		blk := xaAirVBlkAt(blks, alHead(ord))
		tm := xaAirBlkTerm(blk)
		if ((!(tm == nil)) &&
			alTruthy(func() any {
				top := xaAirTermOp(tm)
				return (alEq(top, alSym("switch")) || alEqual(alStr(top), "switch"))
			}())) {
			jinfo := xaBeX64SwitchJtblInfo(xaAirTermArgs(tm), valtbl)
			if (jinfo == nil) {
				return xaBeX64ScanJtblTargets(alTail(ord), blks, valtbl, bmap, bjoinM, airFn, ctx0, acc)
			} else {
				ar := xaBeX64JtblCollectArms(nth(4, jinfo), bmap, bjoinM, airFn, ctx0, map[any]any{}, acc)
				seen := alHead(ar)
				acc1 := alTail(ar)
				hasGap := (alLen(seen) < nth(3, jinfo))
				dbref0 := nth(5, jinfo)
				dbref := func() any { if (bjoinM == nil) { return dbref0 }; return xaBeX64ResolveBref(dbref0, bjoinM, 6) }()
				dbid := alGet(bmap, xaAirVOpArg1(dbref))
				acc2 := func() any {
					if ((!alTruthy(hasGap)) ||
						(dbid == nil) ||
						alHas(acc1, dbid) ||
						alTruthy(xaBeX64BrefHasCopiesP(dbref, airFn, ctx0))) {
						return acc1
					} else {
						return alPut(acc1, dbid, true)
					}
				}()
				return xaBeX64ScanJtblTargets(alTail(ord), blks, valtbl, bmap, bjoinM, airFn, ctx0, acc2)
			}
		} else {
			return xaBeX64ScanJtblTargets(alTail(ord), blks, valtbl, bmap, bjoinM, airFn, ctx0, acc)
		}
	}
}

// Allocate global `xjta_b_*` entry alias labels for exactly the blocks a dense jump table references directly in .data.
// `ctx0` is the emission context without its alias map, enough to compute edge copies.
func xaBeX64AllocJtblBlkLbls(airFn any, emitOrd any, bmap any, bjoinM any, ctx0 any, cmod any) any {
	blks := xaAirFnBlocks(airFn)
	tset := xaBeX64ScanJtblTargets(
		emitOrd,
		blks,
		xaAirFnValtbl(airFn),
		bmap,
		bjoinM,
		airFn,
		ctx0,
		map[any]any{},
	)
	if (alLen(tset) == 0) {
		return alCons(nil, cmod)
	} else {
		return xaBeX64AllocJtblBlkLblsLoop(mapKeys(tset), map[any]any{}, cmod)
	}
}

// Assign jump-table targets for each distinct switch key (keeping first arm on duplicates):
// copy-free arms point straight to the target block's global `xjta_b_*` alias with zero trampoline.
func xaBeX64JtblPrepArms(srcBid any, arms any, kmap any, tramps any, airFn any, ctx any, st any) any {
	if (arms == nil) {
		return []any{kmap, reverse(tramps), st}
	} else {
		arm := alHead(arms)
		key := xaAirVOpArg1(arm)
		bref0 := xaAirVOpArg2(arm)
		if alHas(kmap, key) {
			return xaBeX64JtblPrepArms(srcBid, alTail(arms), kmap, tramps, airFn, ctx, st)
		} else {
			bjoinM := alAt(ctx, 9)
			bref := func() any { if (bjoinM == nil) { return bref0 }; return xaBeX64ResolveBref(bref0, bjoinM, 6) }()
			bname := xaAirVOpArg1(bref)
			dstBid := alGet(alAt(ctx, 7), bname)
			dstLbl := alGet(alAt(ctx, 6), dstBid)
			jbl := func() any { if ((alLen(ctx) > 12) && (!(alAt(ctx, 12) == nil))) { return alGet(alAt(ctx, 12), dstBid) }; return nil }()
			movs := xaBeX64BrefEdgeMovs(bref, airFn, ctx)
			hasEc := alOr(xaBeX64EdgeHasConstP(xaAirVOpArg2(bref)), func() any { return pairp(movs) })
			if ((!alTruthy(hasEc)) && (!(jbl == nil))) {
				return xaBeX64JtblPrepArms(srcBid, alTail(arms), alPut(kmap, key, jbl), tramps, airFn, ctx, st)
			} else {
				lp := xaBeX64NewDataLbl("xjta_", st)
				tlbl := alHead(lp)
				return xaBeX64JtblPrepArms(
					srcBid,
					alTail(arms),
					alPut(kmap, key, tlbl),
					alCons([]any{tlbl, bref, dstLbl}, tramps),
					airFn,
					ctx,
					alTail(lp),
				)
			}
		}
	}
}

// Emit contiguous 8-byte label relocation entries in .data for a dense switch jump table.
func xaBeX64EmitJtblData(cur any, lim any, kmap any, defTarget any, cm any) any {
	if (cur >= lim) {
		return cm
	} else {
		hit := alGet(kmap, cur)
		return xaBeX64EmitJtblData(
			(cur + 1),
			lim,
			kmap,
			defTarget,
			xaCmodEmitData([]any{47, func() any { if (hit == nil) { return defTarget }; return hit }()}, cm),
		)
	}
}

// Emit per-arm jump-table landing pads that execute SSA edge copies before jumping to the target block.
func xaBeX64EmitJtblTramps(srcBid any, tramps any, airFn any, ctx any, st any) any {
	if (tramps == nil) {
		return st
	} else {
		tr := alHead(tramps)
		tlbl := nth(0, tr)
		bref := nth(1, tr)
		dstLbl := nth(2, tr)
		st1 := func() any {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{0, tlbl}, __th_1)
			__th_3 := xaBeX64EmitEdgeCopies(srcBid, bref, airFn, ctx, __th_2)
			return xaBeX64Emit([]any{7, dstLbl}, __th_3)
		}()
		return xaBeX64EmitJtblTramps(srcBid, alTail(tramps), airFn, ctx, st1)
	}
}

// Lower a dense integer `switch` into an O(1) bounds-checked jump table (handling fixnum tag check/untag
// for val scrutinees, indirect `jmp r11`, direct copy-free targets, and safe temp restoration).
func xaBeX64EmitSwitchJtbl(srcBid any, info any, nextBid any, airFn any, ctx any, st any) any {
	opScrut := nth(0, info)
	scrutValP := nth(1, info)
	mn := nth(2, info)
	span := nth(3, info)
	arms := nth(4, info)
	defBref0 := nth(5, info)
	bjoinM := alAt(ctx, 9)
	defBref := func() any { if (bjoinM == nil) { return defBref0 }; return xaBeX64ResolveBref(defBref0, bjoinM, 6) }()
	fr := alAt(ctx, 4)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	dataMap := alAt(ctx, 1)
	bmap := alAt(ctx, 7)
	blkLblMap := alAt(ctx, 6)
	defBid := alGet(bmap, xaAirVOpArg1(defBref))
	defLbl := alGet(blkLblMap, defBid)
	defJbl := func() any { if ((alLen(ctx) > 12) && (!(alAt(ctx, 12) == nil))) { return alGet(alAt(ctx, 12), defBid) }; return nil }()
	defHasEc := xaBeX64BrefHasCopiesP(defBref, airFn, ctx)
	sg := func() any { if alEq(xaAirVOpTag(opScrut), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opScrut), locMap, vmap, fr)) }; return -1 }()
	directRegP := ((mn == 0) && (!alTruthy(scrutValP)) && (sg >= 0) && (!(sg == 11)) && (!((sg & 7) == 4)))
	dlR := func() any { if alTruthy(directRegP) { return alCons(nil, st) }; return xaBeX64NewLbl(".Lswdr_", st) }()
	defEntry := alHead(dlR)
	pr := xaBeX64JtblPrepArms(srcBid, arms, map[any]any{}, nil, airFn, ctx, alTail(dlR))
	kmap := nth(0, pr)
	tramps := nth(1, pr)
	st1 := nth(2, pr)
	hasGap := (alLen(kmap) < span)
	directDefP := func() any { if alTruthy(hasGap) { return ((!alTruthy(defHasEc)) && (!(defJbl == nil))) }; return (!alTruthy(defHasEc)) }()
	dtR := func() any {
		if alTruthy(directDefP) {
			return alCons(func() any { if alTruthy(hasGap) { return defJbl }; return defLbl }(), st1)
		} else if alTruthy(hasGap) {
			return xaBeX64NewDataLbl("xjtd_", st1)
		} else {
			return xaBeX64NewLbl(".Lswd_", st1)
		}
	}()
	defTarget := alHead(dtR)
	jlp := xaBeX64NewDataLbl("xjtbl_", alTail(dtR))
	jtblLbl := alHead(jlp)
	st2 := alTail(jlp)
	cm1 := func() any {
		__th_1 := nth(2, st2)
		__th_2 := xaCmodEmitData([]any{50}, __th_1)
		__th_3 := xaCmodEmitData([]any{0, jtblLbl}, __th_2)
		return xaBeX64EmitJtblData(mn, (mn + span), kmap, defTarget, __th_3)
	}()
	st3 := []any{nth(0, st2), nth(1, st2), cm1}
	if alTruthy(directRegP) {
		st4 := func() any {
			if alTruthy(xaBeX64SwitchMaskedP(airFn, srcBid, xaAirVOpArg1(opScrut), span)) {
				return st3
			} else {
				__th_1 := st3
				__th_2 := xaBeX64Emit([]any{10, sg, span}, __th_1)
				return xaBeX64Emit(
					[]any{5, "ae", func() any { if alTruthy(directDefP) { return defLbl }; return defTarget }()},
					__th_2,
				)
			}
		}()
		st5 := func() any {
			__th_1 := st4
			__th_2 := xaBeX64Emit([]any{15, 11, jtblLbl}, __th_1)
			__th_3 := xaBeX64Emit([]any{44, 11, 11, sg}, __th_2)
			__th_4 := xaBeX64Emit([]any{60, 11}, __th_3)
			return xaBeX64EmitJtblTramps(srcBid, tramps, airFn, ctx, __th_4)
		}()
		if alTruthy(directDefP) {
			return st5
		} else {
			__th_1 := st5
			__th_2 := xaBeX64Emit([]any{0, defTarget}, __th_1)
			return xaBeX64EmitJumpToBref(srcBid, defBref, nextBid, airFn, ctx, __th_2)
		}
	} else {
		return xaBeX64EmitSwitchJtblTmp(
			srcBid,
			opScrut,
			scrutValP,
			mn,
			span,
			defBref,
			defEntry,
			defTarget,
			directDefP,
			jtblLbl,
			tramps,
			nextBid,
			airFn,
			ctx,
			st3,
		)
	}
}

// General jump-table dispatch: loads the scrutinee into a saved temp, untags/rebases it, bounds-checks against the
// span and restores the temp on both the table and default paths.
func xaBeX64EmitSwitchJtblTmp(srcBid any, opScrut any, scrutValP any, mn any, span any, defBref any, defEntry any, defTarget any, directDefP any, jtblLbl any, tramps any, nextBid any, airFn any, ctx any, st3 any) any {
	fr := alAt(ctx, 4)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	dataMap := alAt(ctx, 1)
	t0 := xaBeX64PickGprTemp(nil)
	tmp0 := xaBeX64FrTmp0(fr)
	st4 := func() any {
		__th_1 := st3
		__th_2 := xaBeX64Emit([]any{3, 5, tmp0, t0}, __th_1)
		return xaBeX64LoadOpGpr(opScrut, t0, locMap, vmap, fr, nil, dataMap, __th_2)
	}()
	st5 := func() any {
		if alTruthy(scrutValP) {
			__th_1 := st4
			__th_2 := xaBeX64Emit([]any{13, t0, 7}, __th_1)
			__th_3 := xaBeX64Emit([]any{5, "ne", defEntry}, __th_2)
			return xaBeX64Emit([]any{36, t0, 3}, __th_3)
		} else {
			return st4
		}
	}()
	st6 := func() any {
		if (mn == 0) {
			return st5
		} else if alTruthy(xaBeX64I32Fits(mn)) {
			return xaBeX64Emit([]any{12, t0, mn}, st5)
		} else {
			__th_1 := st5
			__th_2 := xaBeX64Emit([]any{4, 11, mn}, __th_1)
			return xaBeX64Emit([]any{24, t0, 11}, __th_2)
		}
	}()
	st7 := func() any {
		__th_1 := st6
		__th_2 := xaBeX64Emit([]any{10, t0, span}, __th_1)
		__th_3 := xaBeX64Emit([]any{5, "ae", defEntry}, __th_2)
		__th_4 := xaBeX64Emit([]any{15, 11, jtblLbl}, __th_3)
		__th_5 := xaBeX64Emit([]any{44, 11, 11, t0}, __th_4)
		__th_6 := xaBeX64Emit([]any{2, t0, 5, tmp0}, __th_5)
		__th_7 := xaBeX64Emit([]any{60, 11}, __th_6)
		__th_8 := xaBeX64EmitJtblTramps(srcBid, tramps, airFn, ctx, __th_7)
		__th_9 := xaBeX64Emit([]any{0, defEntry}, __th_8)
		return xaBeX64Emit([]any{2, t0, 5, tmp0}, __th_9)
	}()
	st8 := func() any { if alTruthy(directDefP) { return st7 }; return xaBeX64Emit([]any{0, defTarget}, st7) }()
	return xaBeX64EmitJumpToBref(srcBid, defBref, nextBid, airFn, ctx, st8)
}

// True when switch scrutinee `nm` is defined in block `bid` by `l.and` with a constant mask in [0, span), so the
// table index is always in range and its bounds check is redundant.
func xaBeX64SwitchMaskedP(airFn any, bid any, nm any, span any) any {
	insts := xaAirBlkInsts(xaAirVBlkAt(xaAirFnBlocks(airFn), bid))
	return xaBeX64SwitchMaskedLoop(insts, alWrap((xaAirVNinsts(insts) - 1)), nm, span)
}

// Scans a block backwards for the definition of `nm` (see xa-be-x64-switch-masked-p). Narrow results are kept
// sign-extended in their 64-bit register, so the mask must also clear the type's sign bit (i8 needs a mask below
// 128; i16/i32/i64 are covered by span <= 256); other result types never qualify.
func xaBeX64SwitchMaskedLoop(insts any, i any, nm any, span any) any {
	if (i < 0) {
		return nil
	} else {
		ins := xaAirVInstAt(insts, i)
		dsts := xaAirInstDsts(ins)
		if (pairp(dsts) && alEqual(xaAirVDstName(alHead(dsts)), nm)) {
			args := xaAirInstArgs(ins)
			a1 := func() any { if (pairp(args) && pairp(alTail(args))) { return nth(1, args) }; return nil }()
			m := func() any { if (pairp(a1) && alEq(xaAirVOpTag(a1), alSym("imm-i"))) { return xaAirVOpArg1(a1) }; return nil }()
			dty := alStr(xaAirVDstType(alHead(dsts)))
			lim := func() any {
				if (alEqual(dty, "i64") || alEqual(dty, "i32") || alEqual(dty, "i16")) {
					return span
				} else if alEqual(dty, "i8") {
					if (span < 128) {
						return span
					} else {
						return 128
					}
				} else {
					return 0
				}
			}()
			return (alEqual(alStr(xaAirInstOp(ins)), "l.and") && numberp(m) && (m >= 0) && (m < lim))
		} else {
			return xaBeX64SwitchMaskedLoop(insts, alWrap((i - 1)), nm, span)
		}
	}
}

// Return the logical inverse of an x86-64 condition code (e.g. "e" <-> "ne", "l" <-> "ge").
func xaBeX64InvertCc(cc any) any {
	if alEqual(cc, "e") {
		return "ne"
	} else if alEqual(cc, "ne") {
		return "e"
	} else if alEqual(cc, "l") {
		return "ge"
	} else if alEqual(cc, "ge") {
		return "l"
	} else if alEqual(cc, "le") {
		return "g"
	} else if alEqual(cc, "g") {
		return "le"
	} else if alEqual(cc, "b") {
		return "ae"
	} else if alEqual(cc, "ae") {
		return "b"
	} else if alEqual(cc, "be") {
		return "a"
	} else if alEqual(cc, "a") {
		return "be"
	} else if alEqual(cc, "o") {
		return "no"
	} else if alEqual(cc, "no") {
		return "o"
	} else if alEqual(cc, "s") {
		return "ns"
	} else if alEqual(cc, "ns") {
		return "s"
	} else {
		panic(alCat("x64: cannot invert condition code ", alStr(cc)))
	}
}

// Emit a cold out-of-line edge-copy stub into `cold-acc` and return the updated codegen state.
func xaBeX64EmitColdEdgeStub(lbl any, movs any, bref any, tgtLbl any, airFn any, ctx any, st any) any {
	sc0 := []any{alCons([]any{0, lbl}, nth(1, st)), nth(0, st), nth(2, st)}
	sc1 := xaBeX64EmitEdgeCopiesMovs(movs, bref, airFn, ctx, sc0)
	sc2 := xaBeX64Emit([]any{7, tgtLbl}, sc1)
	return []any{nth(1, sc2), nth(0, sc2), nth(2, sc2)}
}

// Emit a conditional branch from live RFLAGS with fallthrough optimization and out-of-line cold edge-copy stubs
// whenever the copy-free arm falls straight through to `next-bid`.
func xaBeX64EmitCcBr(cc any, bid any, tbref0 any, fbref0 any, nextBid any, airFn any, ctx any, st any) any {
	blkLblMap := alAt(ctx, 6)
	bmap := alAt(ctx, 7)
	bjoinM := alAt(ctx, 9)
	tbref := func() any { if (bjoinM == nil) { return tbref0 }; return xaBeX64ResolveBref(tbref0, bjoinM, 6) }()
	fbref := func() any { if (bjoinM == nil) { return fbref0 }; return xaBeX64ResolveBref(fbref0, bjoinM, 6) }()
	tbid := alGet(bmap, xaAirVOpArg1(tbref))
	fbid := alGet(bmap, xaAirVOpArg1(fbref))
	tlbl := alGet(blkLblMap, tbid)
	flbl := alGet(blkLblMap, fbid)
	tmovs := xaBeX64BrefEdgeMovs(tbref, airFn, ctx)
	fmovs := xaBeX64BrefEdgeMovs(fbref, airFn, ctx)
	tecP := alOr(xaBeX64EdgeHasConstP(xaAirVOpArg2(tbref)), func() any { return pairp(tmovs) })
	fecP := alOr(xaBeX64EdgeHasConstP(xaAirVOpArg2(fbref)), func() any { return pairp(fmovs) })
	invCc := xaBeX64InvertCc(cc)
	if ((!alTruthy(tecP)) && (!alTruthy(fecP))) {
		if ((!(nextBid == nil)) && (fbid == nextBid)) {
			return xaBeX64Emit([]any{5, cc, tlbl}, st)
		} else if ((!(nextBid == nil)) && (tbid == nextBid)) {
			return xaBeX64Emit([]any{5, invCc, flbl}, st)
		} else {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{5, cc, tlbl}, __th_1)
			return xaBeX64Emit([]any{7, flbl}, __th_2)
		}
	} else if (alTruthy(tecP) && (!alTruthy(fecP))) {
		if ((!(nextBid == nil)) && (fbid == nextBid) && (!(tbid == fbid))) {
			ltR := xaBeX64NewLbl(".Lbte_", st)
			lt := alHead(ltR)
			st1 := xaBeX64Emit([]any{5, cc, lt}, alTail(ltR))
			return xaBeX64EmitColdEdgeStub(lt, tmovs, tbref, tlbl, airFn, ctx, st1)
		} else {
			st1 := func() any {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{5, invCc, flbl}, __th_1)
				return xaBeX64EmitEdgeCopiesMovs(tmovs, tbref, airFn, ctx, __th_2)
			}()
			if ((!(nextBid == nil)) && (tbid == nextBid)) {
				return st1
			} else {
				return xaBeX64Emit([]any{7, tlbl}, st1)
			}
		}
	} else if ((!alTruthy(tecP)) && alTruthy(fecP)) {
		if ((!(nextBid == nil)) && (tbid == nextBid) && (!(tbid == fbid))) {
			lfR := xaBeX64NewLbl(".Lbfe_", st)
			lf := alHead(lfR)
			st1 := xaBeX64Emit([]any{5, invCc, lf}, alTail(lfR))
			return xaBeX64EmitColdEdgeStub(lf, fmovs, fbref, flbl, airFn, ctx, st1)
		} else {
			st1 := func() any {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{5, cc, tlbl}, __th_1)
				return xaBeX64EmitEdgeCopiesMovs(fmovs, fbref, airFn, ctx, __th_2)
			}()
			if ((!(nextBid == nil)) && (fbid == nextBid)) {
				return st1
			} else {
				return xaBeX64Emit([]any{7, flbl}, st1)
			}
		}
	} else {
		lfR := xaBeX64NewLbl(".Lbrf_", st)
		lf := alHead(lfR)
		st1 := func() any {
			__th_1 := alTail(lfR)
			__th_2 := xaBeX64Emit([]any{5, invCc, lf}, __th_1)
			__th_3 := xaBeX64EmitEdgeCopiesMovs(tmovs, tbref, airFn, ctx, __th_2)
			__th_4 := xaBeX64Emit([]any{7, tlbl}, __th_3)
			__th_5 := xaBeX64Emit([]any{0, lf}, __th_4)
			return xaBeX64EmitEdgeCopiesMovs(fmovs, fbref, airFn, ctx, __th_5)
		}()
		if ((!(nextBid == nil)) && (fbid == nextBid)) {
			return st1
		} else {
			return xaBeX64Emit([]any{7, flbl}, st1)
		}
	}
}

// Emit the 2-branch RFLAGS sequence required for compound IEEE-754 predicates (oeq, une, ord, uno) after ucomisd.
func xaBeX64EmitFcmp2Br(pred any, bid any, tbref0 any, fbref0 any, nextBid any, airFn any, ctx any, st any) any {
	blkLblMap := alAt(ctx, 6)
	bmap := alAt(ctx, 7)
	bjoinM := alAt(ctx, 9)
	tbref := func() any { if (bjoinM == nil) { return tbref0 }; return xaBeX64ResolveBref(tbref0, bjoinM, 6) }()
	fbref := func() any { if (bjoinM == nil) { return fbref0 }; return xaBeX64ResolveBref(fbref0, bjoinM, 6) }()
	tbid := alGet(bmap, xaAirVOpArg1(tbref))
	fbid := alGet(bmap, xaAirVOpArg1(fbref))
	tlbl := alGet(blkLblMap, tbid)
	flbl := alGet(blkLblMap, fbid)
	tmovs := xaBeX64BrefEdgeMovs(tbref, airFn, ctx)
	fmovs := xaBeX64BrefEdgeMovs(fbref, airFn, ctx)
	tecP := alOr(xaBeX64EdgeHasConstP(xaAirVOpArg2(tbref)), func() any { return pairp(tmovs) })
	fecP := alOr(xaBeX64EdgeHasConstP(xaAirVOpArg2(fbref)), func() any { return pairp(fmovs) })
	trR := func() any { if alTruthy(tecP) { return xaBeX64NewLbl(".Lft_", st) }; return alCons(tlbl, st) }()
	tEdge := alHead(trR)
	frR := func() any { if alTruthy(fecP) { return xaBeX64NewLbl(".Lff_", alTail(trR)) }; return alCons(flbl, alTail(trR)) }()
	fEdge := alHead(frR)
	s0 := alTail(frR)
	s1 := func() any {
		if (alEqual(pred, "oeq") || alEqual(pred, "eq")) {
			__th_1 := s0
			__th_2 := xaBeX64Emit([]any{5, "b", fEdge}, __th_1)
			__th_3 := xaBeX64Emit([]any{5, "e", tEdge}, __th_2)
			return xaBeX64Emit([]any{7, fEdge}, __th_3)
		} else if (alEqual(pred, "une") || alEqual(pred, "ne")) {
			__th_1 := s0
			__th_2 := xaBeX64Emit([]any{5, "ne", tEdge}, __th_1)
			__th_3 := xaBeX64Emit([]any{5, "b", tEdge}, __th_2)
			return xaBeX64Emit([]any{7, fEdge}, __th_3)
		} else if alEqual(pred, "ord") {
			__th_1 := s0
			__th_2 := xaBeX64Emit([]any{5, "ne", tEdge}, __th_1)
			__th_3 := xaBeX64Emit([]any{5, "ae", tEdge}, __th_2)
			return xaBeX64Emit([]any{7, fEdge}, __th_3)
		} else {
			__th_1 := s0
			__th_2 := xaBeX64Emit([]any{5, "ne", fEdge}, __th_1)
			__th_3 := xaBeX64Emit([]any{5, "b", tEdge}, __th_2)
			return xaBeX64Emit([]any{7, fEdge}, __th_3)
		}
	}()
	s2 := func() any {
		if alTruthy(tecP) {
			st1 := func() any {
				__th_1 := s1
				__th_2 := xaBeX64Emit([]any{0, tEdge}, __th_1)
				return xaBeX64EmitEdgeCopiesMovs(tmovs, tbref, airFn, ctx, __th_2)
			}()
			if ((!(nextBid == nil)) && (tbid == nextBid) && (!alTruthy(fecP))) {
				return st1
			} else {
				return xaBeX64Emit([]any{7, tlbl}, st1)
			}
		} else {
			return s1
		}
	}()
	if alTruthy(fecP) {
		st2 := func() any {
			__th_1 := s2
			__th_2 := xaBeX64Emit([]any{0, fEdge}, __th_1)
			return xaBeX64EmitEdgeCopiesMovs(fmovs, fbref, airFn, ctx, __th_2)
		}()
		if ((!(nextBid == nil)) && (fbid == nextBid)) {
			return st2
		} else {
			return xaBeX64Emit([]any{7, flbl}, st2)
		}
	} else {
		return s2
	}
}

// Tail-recursive flat counter for vreg uses inside a `blk-ref` or `sw-arm` argument list (zero worklist consing).
func xaBeX64CountBargs(ops any, m any) any {
	if (ops == nil) {
		return m
	} else {
		op := alHead(ops)
		if alEq(xaAirVOpTag(op), alSym("var")) {
			vn := xaAirVOpArg1(op)
			c := alGet(m, vn)
			return xaBeX64CountBargs(
				alTail(ops),
				alPut(m, vn, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
			)
		} else {
			return xaBeX64CountBargs(alTail(ops), m)
		}
	}
}

// Direct 100%-tail-recursive traversal counting vreg occurrences across operands, block refs, and switch arms.
func xaBeX64CountOpsWl(wl any, m any) any {
	if (wl == nil) {
		return m
	} else {
		op := alHead(wl)
		rest := alTail(wl)
		tag := xaAirVOpTag(op)
		if alEq(tag, alSym("var")) {
			vn := xaAirVOpArg1(op)
			c := alGet(m, vn)
			return xaBeX64CountOpsWl(
				rest,
				alPut(m, vn, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
			)
		} else if alEq(tag, alSym("blk-ref")) {
			bargs := xaAirVOpArg2(op)
			return xaBeX64CountOpsWl(
				rest,
				func() any { if (bargs == nil) { return m }; return xaBeX64CountBargs(bargs, m) }(),
			)
		} else if alEq(tag, alSym("sw-arm")) {
			bargs := xaAirVOpArg2(xaAirVOpArg2(op))
			return xaBeX64CountOpsWl(
				rest,
				func() any { if (bargs == nil) { return m }; return xaBeX64CountBargs(bargs, m) }(),
			)
		} else {
			return xaBeX64CountOpsWl(rest, m)
		}
	}
}

// Accumulate vreg use counts across all instructions in a block.
func xaBeX64CountInstsUses(insts any, i any, n any, m any) any {
	if (i >= n) {
		return m
	} else {
		ins := xaAirVInstAt(insts, i)
		return xaBeX64CountInstsUses(insts, alWrap((i + 1)), n, xaBeX64CountOpsWl(xaAirInstArgs(ins), m))
	}
}

// Compute per-vreg use counts across a whole function to identify single-use compare/ovf flags for branch fusion.
func xaBeX64CountFnUsesBlks(blks any, i any, n any, m any) any {
	if (i >= n) {
		return m
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		m1 := xaBeX64CountInstsUses(insts, 0, xaAirVNinsts(insts), m)
		tm := xaAirBlkTerm(blk)
		m2 := func() any { if (tm == nil) { return m1 }; return xaBeX64CountOpsWl(xaAirTermArgs(tm), m1) }()
		return xaBeX64CountFnUsesBlks(blks, alWrap((i + 1)), n, m2)
	}
}

// Count occurrences of variable `cname` in a block-reference argument list.
func xaBeX64BrefVarCountLoop(cname any, ops any, acc any) any {
	if (ops == nil) {
		return acc
	} else {
		op := alHead(ops)
		return xaBeX64BrefVarCountLoop(
			cname,
			alTail(ops),
			func() any { if (alEq(xaAirVOpTag(op), alSym("var")) && alEqual(xaAirVOpArg1(op), cname)) { return alWrap((acc + 1)) }; return acc }(),
		)
	}
}

// Check that substituting an integer constant for `cname` in edge arguments never feeds a `val`-typed block parameter.
func xaBeX64BrefSubstSafeLoop(cname any, bparams any, ops any) any {
	if ((bparams == nil) || (ops == nil)) {
		return true
	} else if (alEq(xaAirVOpTag(alHead(ops)), alSym("var")) &&
		alEqual(xaAirVOpArg1(alHead(ops)), cname) &&
		alTruthy(xaAirVTypeIsP(xaAirVParamType(alHead(bparams)), "val"))) {
		return nil
	} else {
		return xaBeX64BrefSubstSafeLoop(cname, alTail(bparams), alTail(ops))
	}
}

// Check whether replacing condition variable `cname` with a boolean immediate in `bref` is type-safe for its target block.
func xaBeX64BrefSubstSafeP(cname any, bref any, airFn any, bmap any) any {
	bname := xaAirVOpArg1(bref)
	bargs := xaAirVOpArg2(bref)
	if (bargs == nil) {
		return true
	} else {
		dstBid := alGet(bmap, bname)
		dblk := xaAirVBlkAt(xaAirFnBlocks(airFn), dstBid)
		return xaBeX64BrefSubstSafeLoop(cname, xaAirBlkParams(dblk), bargs)
	}
}

// Replace every variable reference to `cname` in an edge argument list with `(imm-i imm-val)`.
func xaBeX64BrefSubstArgs(cname any, immVal any, ops any, acc any) any {
	if (ops == nil) {
		return reverse(acc)
	} else {
		op := alHead(ops)
		return xaBeX64BrefSubstArgs(
			cname,
			immVal,
			alTail(ops),
			alCons(func() any { if (alEq(xaAirVOpTag(op), alSym("var")) && alEqual(xaAirVOpArg1(op), cname)) { return []any{alSym("imm-i"), immVal} }; return op }(), acc),
		)
	}
}

// Substitute known branch condition value `imm-val` for `cname` inside a block reference's arguments.
func xaBeX64BrefSubst(cname any, immVal any, bref any) any {
	bargs := xaAirVOpArg2(bref)
	if (bargs == nil) {
		return bref
	} else {
		return []any{alSym("blk-ref"), xaAirVOpArg1(bref), xaBeX64BrefSubstArgs(cname, immVal, bargs, nil)}
	}
}

// Low-bit mask m = 2^n - 1 (1 <= m <= 127) whose `test` stays the compact imm8 form, as a predicate.
func xaBeX64LowMaskP(m any) any {
	__xar_case_k := m
	switch __xar_case_k {
	case 1, 3, 7, 15, 31, 63, 127:
		return true
	default:
		return nil
	}
}

// Recognize a single-use `t = l.and x m` (64-bit, low-bit mask m, x a vreg) compared by `l.eq`/`l.ne` against a
// nonzero k with k <= m. `(x & m) == k` holds exactly when `((x - k) & m) == 0`, so the tag check lowers to
// `lea s, [x - k]; test s, m` (one instruction less than `mov`/`and`/`cmp`, and `x` stays intact for copy
// propagation). Returns `(list 'lea cc x-op k m t-name)` or nil.
func xaBeX64AndTagInfo(prevIns any, lastIns any, useCntM any) any {
	pop0 := xaAirInstOp(prevIns)
	pop := func() any { if stringp(pop0) { return pop0 }; return alStr(pop0) }()
	largs := func() any { if alEqual(pop, "l.and") { return xaAirInstArgs(lastIns) }; return nil }()
	la0 := nth(0, largs)
	la1 := nth(1, largs)
	tk := func() any {
		if (largs == nil) {
			return nil
		} else if (alEq(xaAirVOpTag(la0), alSym("var")) && alEq(xaAirVOpTag(la1), alSym("imm-i"))) {
			return alCons(xaAirVOpArg1(la0), xaAirVOpArg1(la1))
		} else if (alEq(xaAirVOpTag(la1), alSym("var")) && alEq(xaAirVOpTag(la0), alSym("imm-i"))) {
			return alCons(xaAirVOpArg1(la1), xaAirVOpArg1(la0))
		} else {
			return nil
		}
	}()
	pdsts := func() any { if (tk == nil) { return nil }; return xaAirInstDsts(prevIns) }()
	if ((tk == nil) ||
		(!numberp(alTail(tk))) ||
		(!(alEqual(alGet(useCntM, alHead(tk)), 1))) ||
		(!(pairp(pdsts) &&
			(alTail(pdsts) == nil) &&
			alEqual(xaAirVDstName(alHead(pdsts)), alHead(tk)) &&
			alTruthy(xaBeX64W64P(alStr(xaAirVDstType(alHead(pdsts)))))))) {
		return nil
	} else {
		k := alTail(tk)
		pargs := xaAirInstArgs(prevIns)
		p0 := nth(0, pargs)
		p1 := nth(1, pargs)
		xm := func() any {
			if (alEq(xaAirVOpTag(p0), alSym("var")) && alEq(xaAirVOpTag(p1), alSym("imm-i"))) {
				return alCons(p0, xaAirVOpArg1(p1))
			} else if (alEq(xaAirVOpTag(p1), alSym("var")) && alEq(xaAirVOpTag(p0), alSym("imm-i"))) {
				return alCons(p1, xaAirVOpArg1(p0))
			} else {
				return nil
			}
		}()
		if ((!(xm == nil)) &&
			numberp(alTail(xm)) &&
			alTruthy(xaBeX64LowMaskP(alTail(xm))) &&
			(k >= 1) &&
			(k <= alTail(xm))) {
			return []any{
				alSym("lea"),
				func() any { if alEqual(alStr(xaAirInstOp(lastIns)), "l.eq") { return "e" }; return "ne" }(),
				alHead(xm),
				k,
				alTail(xm),
				alHead(tk),
			}
		} else {
			return nil
		}
	}
}

// Check if (l.and ...) + (l.eq/l.ne t 0) can fuse into a single x86 test + jcc; a compare against a nonzero
// constant falls back to the `lea`+`test` form of `xa-be-x64-and-tag-info`.
func xaBeX64AndTestInfo(prevIns any, lastIns any, useCntM any, locMap any, vmap any, fr any) any {
	lop0 := xaAirInstOp(lastIns)
	lop := func() any { if stringp(lop0) { return lop0 }; return alStr(lop0) }()
	if (!(alEqual(lop, "l.eq") || alEqual(lop, "l.ne"))) {
		return nil
	} else {
		largs := xaAirInstArgs(lastIns)
		la0 := nth(0, largs)
		la1 := nth(1, largs)
		tname := func() any {
			if (alEq(xaAirVOpTag(la0), alSym("var")) &&
				alEq(xaAirVOpTag(la1), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(la1), 0)) {
				return xaAirVOpArg1(la0)
			} else if (alEq(xaAirVOpTag(la1), alSym("var")) &&
				alEq(xaAirVOpTag(la0), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(la0), 0)) {
				return xaAirVOpArg1(la1)
			} else {
				return nil
			}
		}()
		pop0 := xaAirInstOp(prevIns)
		pop := func() any { if stringp(pop0) { return pop0 }; return alStr(pop0) }()
		if ((tname == nil) || (!(alEqual(alGet(useCntM, tname), 1))) || (!(alEqual(pop, "l.and")))) {
			if (tname == nil) {
				return xaBeX64AndTagInfo(prevIns, lastIns, useCntM)
			} else {
				return nil
			}
		} else {
			pdsts := xaAirInstDsts(prevIns)
			if (!(pairp(pdsts) &&
				(alTail(pdsts) == nil) &&
				alEqual(xaAirVDstName(alHead(pdsts)), tname) &&
				alTruthy(xaBeX64W64P(alStr(xaAirVDstType(alHead(pdsts))))))) {
				return nil
			} else {
				pargs := xaAirInstArgs(prevIns)
				p0 := nth(0, pargs)
				p1 := nth(1, pargs)
				cc := func() any { if alEqual(lop, "l.eq") { return "e" }; return "ne" }()
				if (alEq(xaAirVOpTag(p1), alSym("imm-i")) && alTruthy(xaBeX64I32Fits(xaAirVOpArg1(p1)))) {
					return []any{alSym("imm"), cc, p0, xaAirVOpArg1(p1)}
				} else if (alEq(xaAirVOpTag(p0), alSym("imm-i")) && alTruthy(xaBeX64I32Fits(xaAirVOpArg1(p0)))) {
					return []any{alSym("imm"), cc, p1, xaAirVOpArg1(p0)}
				} else if (alEq(xaAirVOpTag(p1), alSym("imm-i")) && alEq(xaAirVOpTag(p0), alSym("var")) && (!(fr == nil))) {
					g0 := xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(p0), locMap, vmap, fr))
					if (g0 >= 0) {
						return []any{alSym("imm64"), cc, g0, xaAirVOpArg1(p1)}
					} else {
						return nil
					}
				} else if (alEq(xaAirVOpTag(p0), alSym("imm-i")) && alEq(xaAirVOpTag(p1), alSym("var")) && (!(fr == nil))) {
					g1 := xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(p1), locMap, vmap, fr))
					if (g1 >= 0) {
						return []any{alSym("imm64"), cc, g1, xaAirVOpArg1(p0)}
					} else {
						return nil
					}
				} else if (alEq(xaAirVOpTag(p0), alSym("var")) && alEq(xaAirVOpTag(p1), alSym("var"))) {
					g0 := xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(p0), locMap, vmap, fr))
					g1 := xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(p1), locMap, vmap, fr))
					if ((g0 >= 0) && (g1 >= 0)) {
						return []any{alSym("rr"), cc, g0, g1}
					} else {
						return nil
					}
				} else {
					return nil
				}
			}
		}
	}
}

// Returns 0 (not fusible), 1 (1-insn cmp/fcmp/ovf+br), or 2 (2-insn l.and + l.eq/ne 0 + br)
// When from-bjoin-p is true, tbref/fbref came from a bool-join block J (not exclusively this block),
// so edge-arg substitution is disallowed and uc == 1 is required strictly.
func xaBeX64FusibleBrKind(insts any, ni any, term any, useCntM any, airFn any, ctx any, fromBjoinP any) any {
	if ((ni <= 0) ||
		(term == nil) ||
		alTruthy(func() any {
			top := xaAirTermOp(term)
			return (!(alEqual(func() any { if stringp(top) { return top }; return alStr(top) }(), "br")))
		}())) {
		return 0
	} else {
		targs := xaAirTermArgs(term)
		if ((targs == nil) || (!(alEq(xaAirVOpTag(alHead(targs)), alSym("var"))))) {
			return 0
		} else {
			cname := xaAirVOpArg1(alHead(targs))
			uc := alGet(useCntM, cname)
			tbref := nth(1, targs)
			fbref := nth(2, targs)
			ntUses := func() any { if alTruthy(fromBjoinP) { return 0 }; return xaBeX64BrefVarCountLoop(cname, xaAirVOpArg2(tbref), 0) }()
			nfUses := func() any { if alTruthy(fromBjoinP) { return 0 }; return xaBeX64BrefVarCountLoop(cname, xaAirVOpArg2(fbref), 0) }()
			nEdge := alWrap((ntUses + nfUses))
			if ((uc == nil) || (!(uc == alWrap((1 + nEdge))))) {
				return 0
			} else if ((nEdge > 0) &&
				((!(alTruthy(xaBeX64BrefSubstSafeP(cname, tbref, airFn, alAt(ctx, 7))))) ||
					(!(alTruthy(xaBeX64BrefSubstSafeP(cname, fbref, airFn, alAt(ctx, 7))))))) {
				return 0
			} else {
				lastIns := xaAirVInstAt(insts, alWrap((ni - 1)))
				lop0 := xaAirInstOp(lastIns)
				lop := func() any { if stringp(lop0) { return lop0 }; return alStr(lop0) }()
				ldsts := xaAirInstDsts(lastIns)
				if (alTruthy(xaBeX64CmpOpP(lop)) || alEqual(lop, "l.fcmp")) {
					if (pairp(ldsts) && (alTail(ldsts) == nil) && alEqual(xaAirVDstName(alHead(ldsts)), cname)) {
						if ((ni >= 2) &&
							(!(xaBeX64AndTestInfo(
								xaAirVInstAt(insts, alWrap((ni - 2))),
								lastIns,
								useCntM,
								alAt(ctx, 2),
								alAt(ctx, 3),
								alAt(ctx, 4),
							) == nil))) {
							return 2
						} else {
							return 1
						}
					} else {
						return 0
					}
				} else if (alEqual(lop, "l.add.ovf") ||
					alEqual(lop, "l.sub.ovf") ||
					alEqual(lop, "l.mul.ovf") ||
					alEqual(lop, "l.add.c") ||
					alEqual(lop, "l.sub.c")) {
					if (pairp(ldsts) && pairp(alTail(ldsts)) && alEqual(xaAirVDstName(nth(1, ldsts)), cname)) {
						return 1
					} else {
						return 0
					}
				} else if alEqual(lop, "l.cas") {
					if (pairp(ldsts) &&
						pairp(alTail(ldsts)) &&
						alEqual(xaAirVDstName(nth(1, ldsts)), cname) &&
						alTruthy(xaBeX64Cas64P(lastIns))) {
						return 1
					} else {
						return 0
					}
				} else {
					return 0
				}
			}
		}
	}
}

// Check if a block's `br` consumes a single-use flag produced by the immediately preceding cmp/fcmp/ovf/cas op.
func xaBeX64FusibleBrP(insts any, ni any, term any, useCntM any) any {
	if ((ni <= 0) ||
		(term == nil) ||
		alTruthy(func() any {
			top := xaAirTermOp(term)
			return (!(alEqual(func() any { if stringp(top) { return top }; return alStr(top) }(), "br")))
		}())) {
		return nil
	} else {
		targs := xaAirTermArgs(term)
		if ((targs == nil) || (!(alEq(xaAirVOpTag(alHead(targs)), alSym("var"))))) {
			return nil
		} else {
			cname := xaAirVOpArg1(alHead(targs))
			uc := alGet(useCntM, cname)
			if ((uc == nil) || (!(uc == 1))) {
				return nil
			} else {
				lastIns := xaAirVInstAt(insts, alWrap((ni - 1)))
				lop0 := xaAirInstOp(lastIns)
				lop := func() any { if stringp(lop0) { return lop0 }; return alStr(lop0) }()
				ldsts := xaAirInstDsts(lastIns)
				if (alTruthy(xaBeX64CmpOpP(lop)) || alEqual(lop, "l.fcmp")) {
					return (pairp(ldsts) && (alTail(ldsts) == nil) && alEqual(xaAirVDstName(alHead(ldsts)), cname))
				} else if (alEqual(lop, "l.add.ovf") ||
					alEqual(lop, "l.sub.ovf") ||
					alEqual(lop, "l.mul.ovf") ||
					alEqual(lop, "l.add.c") ||
					alEqual(lop, "l.sub.c")) {
					return (pairp(ldsts) && pairp(alTail(ldsts)) && alEqual(xaAirVDstName(nth(1, ldsts)), cname))
				} else if alEqual(lop, "l.cas") {
					return alAnd(
						pairp(ldsts),
						func() any {
							return alAnd(
								pairp(alTail(ldsts)),
								func() any {
									return alAnd(
										alEqual(xaAirVDstName(nth(1, ldsts)), cname),
										func() any {
											return xaBeX64Cas64P(lastIns)
										},
									)
								},
							)
						},
					)
				} else {
					return nil
				}
			}
		}
	}
}

// Lower a fused `l.and` + `l.eq`/`l.ne 0` + `br` sequence directly into x86-64 `test` and conditional jump.
func xaBeX64LowerFusedAndBr(bid any, prevIns any, lastIns any, term any, nextBid any, airFn any, ctx any, st any) any {
	targs := xaAirTermArgs(term)
	cname := xaAirVOpArg1(alHead(targs))
	tbref := xaBeX64BrefSubst(cname, 1, nth(1, targs))
	fbref := xaBeX64BrefSubst(cname, 0, nth(2, targs))
	dataMap := alAt(ctx, 1)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	fr := alAt(ctx, 4)
	tinfo := xaBeX64AndTestInfo(prevIns, lastIns, alAt(ctx, 8), locMap, vmap, fr)
	kind := nth(0, tinfo)
	cc := nth(1, tinfo)
	st1 := func() any {
		if alEq(kind, alSym("lea")) {
			opX := nth(2, tinfo)
			k := nth(3, tinfo)
			mask := nth(4, tinfo)
			sg0 := xaBeX64OpGprId(xaBeX64VregLoc(nth(5, tinfo), locMap, vmap, fr))
			xg := xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opX), locMap, vmap, fr))
			sg := func() any { if ((sg0 >= 0) && (!(sg0 == 4)) && (!(sg0 == 5)) && (!(sg0 == xg))) { return sg0 }; return 11 }()
			if ((xg >= 0) && (!(xg == 4))) {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{14, sg, xg, alWrap((0 - k))}, __th_1)
				return xaBeX64Emit([]any{13, sg, mask}, __th_2)
			} else {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(opX, sg, locMap, vmap, fr, nil, dataMap, __th_1)
				__th_3 := xaBeX64Emit([]any{14, sg, sg, alWrap((0 - k))}, __th_2)
				return xaBeX64Emit([]any{13, sg, mask}, __th_3)
			}
		} else if alEq(kind, alSym("imm")) {
			opX := nth(2, tinfo)
			mask := nth(3, tinfo)
			xg := func() any { if alEq(xaAirVOpTag(opX), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opX), locMap, vmap, fr)) }; return -1 }()
			if (xg >= 0) {
				return xaBeX64Emit([]any{13, xg, mask}, st)
			} else {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(opX, 11, locMap, vmap, fr, nil, dataMap, __th_1)
				return xaBeX64Emit([]any{13, 11, mask}, __th_2)
			}
		} else if alEq(kind, alSym("imm64")) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{4, 11, nth(3, tinfo)}, __th_1)
			return xaBeX64Emit([]any{28, nth(2, tinfo), 11}, __th_2)
		} else {
			return xaBeX64Emit([]any{28, nth(2, tinfo), nth(3, tinfo)}, st)
		}
	}()
	return xaBeX64EmitCcBr(cc, bid, tbref, fbref, nextBid, airFn, ctx, st1)
}

// Lower a fused compare/fcmp/ovf + `br` pair directly from RFLAGS without materializing a b1 boolean.
func xaBeX64LowerFusedBr(bid any, lastIns any, term any, nextBid any, airFn any, ctx any, st any) any {
	lop0 := xaAirInstOp(lastIns)
	lop := func() any { if stringp(lop0) { return lop0 }; return alStr(lop0) }()
	largs := xaAirInstArgs(lastIns)
	ldsts := xaAirInstDsts(lastIns)
	targs := xaAirTermArgs(term)
	cname := xaAirVOpArg1(alHead(targs))
	tbref := xaBeX64BrefSubst(cname, 1, nth(1, targs))
	fbref := xaBeX64BrefSubst(cname, 0, nth(2, targs))
	dataMap := alAt(ctx, 1)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	fr := alAt(ctx, 4)
	valtbl := xaAirFnValtbl(airFn)
	if alTruthy(xaBeX64CmpOpP(lop)) {
		cc0 := xaBeX64CmpOpCc(lop)
		cres := xaBeX64EmitCmpFlagsCc(cc0, nil, nth(0, largs), nth(1, largs), locMap, vmap, fr, dataMap, st)
		return xaBeX64EmitCcBr(alHead(cres), bid, tbref, fbref, nextBid, airFn, ctx, alTail(cres))
	} else if alEqual(lop, "l.fcmp") {
		fres := xaBeX64EmitFcmpFlags(largs, valtbl, locMap, vmap, fr, dataMap, st)
		pred := alHead(fres)
		st1 := alTail(fres)
		if (alEqual(pred, "oeq") ||
			alEqual(pred, "eq") ||
			alEqual(pred, "une") ||
			alEqual(pred, "ne") ||
			alEqual(pred, "ord") ||
			alEqual(pred, "uno")) {
			return xaBeX64EmitFcmp2Br(pred, bid, tbref, fbref, nextBid, airFn, ctx, st1)
		} else if alEqual(pred, "ueq") {
			return xaBeX64EmitCcBr("e", bid, tbref, fbref, nextBid, airFn, ctx, st1)
		} else if alEqual(pred, "one") {
			return xaBeX64EmitCcBr("ne", bid, tbref, fbref, nextBid, airFn, ctx, st1)
		} else if (alEqual(pred, "ult") || alEqual(pred, "ugt")) {
			return xaBeX64EmitCcBr("b", bid, tbref, fbref, nextBid, airFn, ctx, st1)
		} else if (alEqual(pred, "ule") || alEqual(pred, "uge")) {
			return xaBeX64EmitCcBr("be", bid, tbref, fbref, nextBid, airFn, ctx, st1)
		} else if (alEqual(pred, "ole") || alEqual(pred, "le") || alEqual(pred, "oge") || alEqual(pred, "ge")) {
			return xaBeX64EmitCcBr("ae", bid, tbref, fbref, nextBid, airFn, ctx, st1)
		} else {
			return xaBeX64EmitCcBr("a", bid, tbref, fbref, nextBid, airFn, ctx, st1)
		}
	} else if alEqual(lop, "l.cas") {
		hasTy := (pairp(largs) && alEq(xaAirVOpTag(alHead(largs)), alSym("imm-type")))
		rem := func() any { if alTruthy(hasTy) { return alTail(largs) }; return largs }()
		d0Xloc := xaBeX64VregLoc(xaAirVDstName(alHead(ldsts)), locMap, vmap, fr)
		st1 := xaBeX64EmitCas64Core(
			d0Xloc,
			nth(0, rem),
			nth(1, rem),
			nth(2, rem),
			nth(3, rem),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
		return xaBeX64EmitCcBr("e", bid, tbref, fbref, nextBid, airFn, ctx, st1)
	} else {
		d0Xloc := xaBeX64VregLoc(xaAirVDstName(alHead(ldsts)), locMap, vmap, fr)
		rrOp := func() any {
			if (alEqual(lop, "l.add.ovf") || alEqual(lop, "l.add.c")) {
				return 23
			} else if (alEqual(lop, "l.sub.ovf") || alEqual(lop, "l.sub.c")) {
				return 24
			} else {
				return 37
			}
		}()
		cc := func() any { if (alEqual(lop, "l.add.c") || alEqual(lop, "l.sub.c")) { return "b" }; return "o" }()
		st1 := xaBeX64EmitAluOvfCore(
			rrOp,
			cc,
			d0Xloc,
			nil,
			nil,
			nth(0, largs),
			nth(1, largs),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
		return xaBeX64EmitCcBr(cc, bid, tbref, fbref, nextBid, airFn, ctx, st1)
	}
}

// Emit an x86-64 inline trap call, establishing an rbp frame first when frameless so backtraces include the leaf.
func xaBeX64EmitTrapCall(lbl any, fr any, st any) any {
	st1 := func() any {
		if alTruthy(xaBeX64FrFramelessP(fr)) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{18, 5}, __th_1)
			return xaBeX64Emit([]any{1, 5, 4}, __th_2)
		} else {
			return st
		}
	}()
	__th_1 := st1
	__th_2 := xaBeX64Emit([]any{9, lbl}, __th_1)
	return xaBeX64Emit([]any{75}, __th_2)
}

// Emit a cold-path x86-64 trap call with a minimal rbp frame when frameless so backtraces preserve the trapping leaf.
func xaBeX64EmitTrapCallCold(lbl any, fr any, st any) any {
	st1 := func() any {
		if alTruthy(xaBeX64FrFramelessP(fr)) {
			__th_1 := st
			__th_2 := xaBeX64EmitCold([]any{18, 5}, __th_1)
			return xaBeX64EmitCold([]any{1, 5, 4}, __th_2)
		} else {
			return st
		}
	}()
	__th_1 := st1
	__th_2 := xaBeX64EmitCold([]any{9, lbl}, __th_1)
	return xaBeX64EmitCold([]any{75}, __th_2)
}

// Map an AIR trap kind (type, bounds, div0, arity, overflow, cap, stack, fuel, oom, etc.) to its runtime trap symbol.
func xaBeX64TrapLabel(kind any) any {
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

// Lower all AIR block terminators (jump, br, switch, ret, tailcall/*, h.catch-ret with arena unwind, trap, unreachable).
func xaBeX64LowerTerm(bid any, term any, nextBid any, airFn any, ctx any, st any) any {
	if (term == nil) {
		return st
	} else {
		op0 := xaAirTermOp(term)
		opstr := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		args := xaAirTermArgs(term)
		fnLblMap := alAt(ctx, 0)
		dataMap := alAt(ctx, 1)
		locMap := alAt(ctx, 2)
		vmap := alAt(ctx, 3)
		fr := alAt(ctx, 4)
		raRes := alAt(ctx, 5)
		blkLblMap := alAt(ctx, 6)
		bmap := alAt(ctx, 7)
		valtbl := xaAirFnValtbl(airFn)
		pcs := xaAirRaResParcopies(raRes)
		if alEqual(opstr, "jump") {
			return xaBeX64EmitJumpToBref(bid, alHead(args), nextBid, airFn, ctx, st)
		} else if alEqual(opstr, "br") {
			opC := nth(0, args)
			tbref := nth(1, args)
			fbref := nth(2, args)
			cg := func() any { if alEq(xaAirVOpTag(opC), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opC), locMap, vmap, fr)) }; return -1 }()
			stTst := func() any {
				if (cg >= 0) {
					return xaBeX64Emit([]any{28, cg, cg}, st)
				} else {
					__th_1 := st
					__th_2 := xaBeX64LoadOpGpr(opC, 11, locMap, vmap, fr, nil, dataMap, __th_1)
					return xaBeX64Emit([]any{28, 11, 11}, __th_2)
				}
			}()
			return xaBeX64EmitCcBr("ne", bid, tbref, fbref, nextBid, airFn, ctx, stTst)
		} else if alEqual(opstr, "switch") {
			jinfo := xaBeX64SwitchJtblInfo(args, valtbl)
			if (!(jinfo == nil)) {
				return xaBeX64EmitSwitchJtbl(bid, jinfo, nextBid, airFn, ctx, st)
			} else {
				opScrut := alHead(args)
				sty := xaAirVOpType(opScrut, valtbl)
				scrutValP := xaAirVTypeIsP(sty, "val")
				revRest := reverse(alTail(args))
				defBref := alHead(revRest)
				arms := reverse(alTail(revRest))
				return xaBeX64EmitSwitchArms(bid, opScrut, scrutValP, arms, defBref, nextBid, airFn, ctx, st)
			}
		} else if alEqual(opstr, "ret") {
			return xaBeX64EmitRet(args, airFn, ctx, st)
		} else if (alEqual(opstr, "tailcall") || alEqual(opstr, "tailcall.u")) {
			cname := xaAirVCalleeName(args)
			flbl := xaBeX64FnLbl(cname, fnLblMap)
			tg := xaBeX64RetguardCode(xaAirTermAttrs(term))
			st1 := func() any {
				__th_1 := st
				__th_2 := xaBeX64EmitFixedArgsSetup(alTail(args), nil, valtbl, locMap, vmap, fr, dataMap, __th_1)
				__th_3 := xaBeX64EmitProfExit(fr, __th_2)
				return xaBeX64EmitEpilogue(fr, __th_3)
			}()
			if (tg == nil) {
				return xaBeX64Emit([]any{7, flbl}, st1)
			} else {
				__th_1 := st1
				__th_2 := xaBeX64Emit([]any{15, 11, flbl}, __th_1)
				__th_3 := xaBeX64Emit([]any{4, 0, tg}, __th_2)
				return xaBeX64Emit([]any{7, "rt_tail_guard"}, __th_3)
			}
		} else if alEqual(opstr, "tailcall.clo") {
			return xaBeX64EmitTailcallClo(args, xaAirTermAttrs(term), airFn, ctx, st)
		} else if alEqual(opstr, "tailcall.rt") {
			rtName := xaAirVCalleeName(args)
			cargs := alTail(args)
			varP := xaBeX64RtVariadicP(rtName)
			tg := xaBeX64RetguardCode(xaAirTermAttrs(term))
			if alTruthy(varP) {
				argc := xaListLen(cargs)
				st1 := func() any {
					__th_1 := st
					__th_2 := xaBeX64StageArgvLoop(cargs, 0, argc, fr, locMap, vmap, dataMap, __th_1)
					__th_3 := xaBeX64Emit([]any{4, 7, argc}, __th_2)
					__th_4 := xaBeX64Emit(
						func() any { if (argc == 0) { return []any{4, 6, 0} }; return []any{14, 6, 5, xaBeX64StageArgvOff(fr, argc)} }(),
						__th_3,
					)
					__th_5 := xaBeX64Emit([]any{150, 224, 0}, __th_4)
					__th_6 := xaBeX64Emit([]any{9, rtName}, __th_5)
					return xaBeX64ScrubStageSlots(argc, fr, __th_6)
				}()
				if (tg == nil) {
					return xaBeX64EmitMvFwdEpilogue(fr, st1)
				} else {
					__th_1 := st1
					__th_2 := xaBeX64Emit([]any{4, 11, tg}, __th_1)
					__th_3 := xaBeX64Emit([]any{9, "rt_tail_guard_chk"}, __th_2)
					__th_4 := xaBeX64EmitProfExit(fr, __th_3)
					__th_5 := xaBeX64EmitEpilogue(fr, __th_4)
					return xaBeX64Emit([]any{21}, __th_5)
				}
			} else {
				st1 := func() any {
					__th_1 := st
					__th_2 := xaBeX64EmitFixedArgsSetup(cargs, nil, valtbl, locMap, vmap, fr, dataMap, __th_1)
					__th_3 := xaBeX64EmitProfExit(fr, __th_2)
					return xaBeX64EmitEpilogue(fr, __th_3)
				}()
				if (tg == nil) {
					return xaBeX64Emit([]any{7, rtName}, st1)
				} else {
					__th_1 := st1
					__th_2 := xaBeX64Emit([]any{15, 11, rtName}, __th_1)
					__th_3 := xaBeX64Emit([]any{4, 0, tg}, __th_2)
					return xaBeX64Emit([]any{7, "rt_tail_guard"}, __th_3)
				}
			}
		} else if alEqual(opstr, "h.catch-ret") {
			m := xaListLen(args)
			if (m == 0) {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{150, 224, 0}, __th_1)
				__th_3 := xaBeX64Emit([]any{4, 7, 7}, __th_2)
				return xaBeX64Emit([]any{7, "rt_unwind_return"}, __th_3)
			} else if (m == 1) {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{150, 224, 0}, __th_1)
				__th_3 := xaBeX64LoadOpGpr(alHead(args), 7, locMap, vmap, fr, true, dataMap, __th_2)
				return xaBeX64Emit([]any{7, "rt_unwind_return"}, __th_3)
			} else {
				lnoaR := xaBeX64NewLbl(".Lcrna_", st)
				lnoa := alHead(lnoaR)
				st1 := xaBeX64StoreMvExtra(args, 0, true, locMap, vmap, fr, dataMap, alTail(lnoaR))
				mvPairs := xaBeX64MvRegPairsTyped(args, []any{"rdi", "rdx", "rcx", "r8"}, true, locMap, vmap, nil, nil)
				movs := func() any { if (alHead(mvPairs) == nil) { return nil }; return xaAirRaResolveParcopy(alHead(mvPairs), "r11") }()
				__th_1 := func() any { if (pairp(movs) && alEq(alHead(movs), alSym("err"))) { return func() any { panic(alCat("catch-ret parcopy err: ", nth(1, movs))) }() }; return xaBeX64EmitParcopyMovs(movs, fr, st1) }()
				__th_2 := xaBeX64LoadImmTypedArgs(alTail(mvPairs), locMap, vmap, fr, dataMap, __th_1)
				__th_3 := xaBeX64Emit([]any{70, 9, 208}, __th_2)
				__th_4 := xaBeX64Emit([]any{10, 9, 0}, __th_3)
				__th_5 := xaBeX64Emit([]any{5, "e", "rt_unwind_return"}, __th_4)
				__th_6 := xaBeX64Emit([]any{70, 0, 65496}, __th_5)
				__th_7 := xaBeX64Emit([]any{10, 0, 0}, __th_6)
				__th_8 := xaBeX64Emit([]any{5, "e", lnoa}, __th_7)
				__th_9 := xaBeX64Emit([]any{18, 7}, __th_8)
				__th_10 := xaBeX64Emit([]any{18, 2}, __th_9)
				__th_11 := xaBeX64Emit([]any{18, 1}, __th_10)
				__th_12 := xaBeX64Emit([]any{18, 8}, __th_11)
				__th_13 := xaBeX64Emit([]any{18, 9}, __th_12)
				__th_14 := xaBeX64Emit([]any{1, 10, 4}, __th_13)
				__th_15 := xaBeX64Emit([]any{31, 4, -16}, __th_14)
				__th_16 := xaBeX64Emit([]any{18, 10}, __th_15)
				__th_17 := xaBeX64Emit([]any{12, 4, 8}, __th_16)
				__th_18 := xaBeX64Emit([]any{2, 7, 9, 8}, __th_17)
				__th_19 := xaBeX64Emit([]any{1, 6, 9}, __th_18)
				__th_20 := xaBeX64Emit([]any{9, "rt_arena_unwind_to"}, __th_19)
				__th_21 := xaBeX64Emit([]any{11, 4, 8}, __th_20)
				__th_22 := xaBeX64Emit([]any{19, 10}, __th_21)
				__th_23 := xaBeX64Emit([]any{1, 4, 10}, __th_22)
				__th_24 := xaBeX64Emit([]any{19, 9}, __th_23)
				__th_25 := xaBeX64Emit([]any{19, 8}, __th_24)
				__th_26 := xaBeX64Emit([]any{19, 1}, __th_25)
				__th_27 := xaBeX64Emit([]any{19, 2}, __th_26)
				__th_28 := xaBeX64Emit([]any{19, 7}, __th_27)
				__th_29 := xaBeX64Emit([]any{0, lnoa}, __th_28)
				__th_30 := xaBeX64Emit([]any{4, 11, m}, __th_29)
				__th_31 := xaBeX64Emit([]any{71, 216, 11}, __th_30)
				__th_32 := xaBeX64Emit([]any{2, 10, 9, 16}, __th_31)
				__th_33 := xaBeX64Emit([]any{71, 224, 10}, __th_32)
				__th_34 := xaBeX64Emit([]any{2, 10, 9, 0}, __th_33)
				__th_35 := xaBeX64Emit([]any{71, 208, 10}, __th_34)
				__th_36 := xaBeX64Emit([]any{2, 5, 9, 8}, __th_35)
				__th_37 := xaBeX64Emit([]any{2, 4, 9, 16}, __th_36)
				__th_38 := xaBeX64Emit([]any{2, 11, 9, 24}, __th_37)
				__th_39 := xaBeX64Emit([]any{1, 0, 7}, __th_38)
				return xaBeX64Emit([]any{60, 11}, __th_39)
			}
		} else if alEqual(opstr, "trap") {
			kind := alStr(xaAirVOpArg1(alHead(args)))
			if alEqual(kind, "user") {
				targs := alTail(args)
				argc := xaListLen(targs)
				__th_1 := st
				__th_2 := xaBeX64StageArgvLoop(targs, 0, argc, fr, locMap, vmap, dataMap, __th_1)
				__th_3 := xaBeX64Emit([]any{4, 7, argc}, __th_2)
				__th_4 := xaBeX64Emit(
					func() any { if (argc == 0) { return []any{4, 6, 0} }; return []any{14, 6, 5, xaBeX64StageArgvOff(fr, argc)} }(),
					__th_3,
				)
				__th_5 := xaBeX64Emit([]any{9, "rt_b_error"}, __th_4)
				__th_6 := xaBeX64ScrubStageSlots(argc, fr, __th_5)
				return xaBeX64EmitMvFwdEpilogue(fr, __th_6)
			} else if (alEqual(kind, "i64") && pairp(alTail(args))) {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(nth(1, args), 7, locMap, vmap, fr, nil, dataMap, __th_1)
				__th_3 := xaBeX64Emit([]any{1, 6, 7}, __th_2)
				return xaBeX64EmitTrapCall(xaBeX64TrapLabel(kind), fr, __th_3)
			} else {
				return xaBeX64EmitTrapCall(xaBeX64TrapLabel(kind), fr, st)
			}
		} else if alEqual(opstr, "unreachable") {
			return xaBeX64EmitTrapCall("rt_err_type", fr, st)
		} else {
			panic(alCat("Unknown AIR terminator: ", opstr))
		}
	}
}

// Gather RA locations, resolved x64 operands, and liveness flags for a catch handler block's parameters.
func xaBeX64CollectHandlerParams(params any, locMap any, vmap any, fr any, raAcc any, xlAcc any, liveAcc any) any {
	if (params == nil) {
		return []any{reverse(raAcc), reverse(xlAcc), reverse(liveAcc)}
	} else {
		pname := xaAirVParamName(alHead(params))
		vid := alGet(vmap, pname)
		liveP := alHas(xaBeX64FrLiveM(fr), vid)
		raloc := alGet(locMap, vid)
		xloc := xaBeX64ResolveLoc(raloc, fr)
		return xaBeX64CollectHandlerParams(
			alTail(params),
			locMap,
			vmap,
			fr,
			alCons(raloc, raAcc),
			alCons(xloc, xlAcc),
			alCons(liveP, liveAcc),
		)
	}
}

// Emit catch-handler landing-pad prologue: restore callee-saved roots from the counted frame
// and receive single- or multi-value caught payloads while clearing the MV marker.
func xaBeX64EmitHandlerEntry(blk any, ctx any, st any) any {
	fr := alAt(ctx, 4)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	params := xaAirBlkParams(blk)
	np := xaListLen(params)
	st1 := xaBeX64RestoreRootsCounted(xaBeX64FrSavedRoots(fr), 0, st)
	if (np == 0) {
		return xaBeX64Emit([]any{150, 224, 0}, st1)
	} else if (np == 1) {
		p0 := alHead(params)
		pname := xaAirVParamName(p0)
		live0 := xaBeX64VnameLiveP(pname, vmap, xaBeX64FrLiveM(fr))
		st2 := func() any { if alTruthy(live0) { return xaBeX64StoreGpr(xaBeX64VregLoc(pname, locMap, vmap, fr), 0, st1) }; return st1 }()
		return xaBeX64Emit([]any{150, 224, 0}, st2)
	} else {
		hp := xaBeX64CollectHandlerParams(params, locMap, vmap, fr, nil, nil, nil)
		return xaBeX64EmitMvGprRecvCore(nth(0, hp), nth(1, hp), nth(2, hp), fr, nil, st1)
	}
}

// Check if ins0 (l.load*/l.loadx of i8/i32) + ins1 (l.zext to i64/i32) can fuse directly
func xaBeX64FusibleLoadZextP(ins0 any, ins1 any, useCntM any) any {
	op1Raw := xaAirInstOp(ins1)
	op1 := func() any { if stringp(op1Raw) { return op1Raw }; return alStr(op1Raw) }()
	if (!(alEqual(op1, "l.zext"))) {
		return nil
	} else {
		op0Raw := xaAirInstOp(ins0)
		op0 := func() any { if stringp(op0Raw) { return op0Raw }; return alStr(op0Raw) }()
		if (!(alEqual(op0, "l.load") ||
			alEqual(op0, "l.load.imm") ||
			alEqual(op0, "l.load.vol") ||
			alEqual(op0, "l.load.acq") ||
			alEqual(op0, "l.load.sc") ||
			alEqual(op0, "l.loadx"))) {
			return nil
		} else {
			d0s := xaAirInstDsts(ins0)
			d1s := xaAirInstDsts(ins1)
			if (!(pairp(d0s) && (alTail(d0s) == nil) && pairp(d1s) && (alTail(d1s) == nil))) {
				return nil
			} else {
				ld0 := alHead(d0s)
				vname := xaAirVDstName(ld0)
				dty0 := alStr(xaAirVDstType(ld0))
				args0 := xaAirInstArgs(ins0)
				hasTy0 := (pairp(args0) && alEq(xaAirVOpTag(alHead(args0)), alSym("imm-type")))
				mty0 := func() any { if alTruthy(hasTy0) { return alStr(xaAirVOpArg1(alHead(args0))) }; return dty0 }()
				args1 := xaAirInstArgs(ins1)
				hasTy1 := (pairp(args1) && alEq(xaAirVOpTag(alHead(args1)), alSym("imm-type")))
				src1 := func() any { if alTruthy(hasTy1) { return nth(1, args1) }; return alHead(args1) }()
				dty1 := alStr(xaAirVDstType(alHead(d1s)))
				return (alEqual(alGet(useCntM, vname), 1) &&
					alEq(xaAirVOpTag(src1), alSym("var")) &&
					alEqual(xaAirVOpArg1(src1), vname) &&
					((alEqual(mty0, "i8") && alEqual(dty0, "i8") && (alEqual(dty1, "i64") || alEqual(dty1, "i32"))) ||
						(alEqual(mty0, "i32") && alEqual(dty0, "i32") && alEqual(dty1, "i64"))))
			}
		}
	}
}

// Fuse a single-use integer comparison immediately feeding `l.select` into direct `cmp` + `cmovcc`,
// avoiding `setcc` + `movzx` + `test` materialization while respecting operand aliasing and flag safety.
func xaBeX64TryCmpSelect(ins0 any, ins1 any, ctx any, st any) any {
	op1Raw := xaAirInstOp(ins1)
	op1 := func() any { if stringp(op1Raw) { return op1Raw }; return alStr(op1Raw) }()
	if (!(alEqual(op1, "l.select"))) {
		return nil
	} else {
		op0Raw := xaAirInstOp(ins0)
		op0 := func() any { if stringp(op0Raw) { return op0Raw }; return alStr(op0Raw) }()
		if (!alTruthy(xaBeX64CmpOpP(op0))) {
			return nil
		} else {
			d0s := xaAirInstDsts(ins0)
			d1s := xaAirInstDsts(ins1)
			a1s := xaAirInstArgs(ins1)
			if (!(pairp(d0s) &&
				(alTail(d0s) == nil) &&
				pairp(d1s) &&
				(alTail(d1s) == nil) &&
				pairp(a1s) &&
				alEq(xaAirVOpTag(alHead(a1s)), alSym("var")))) {
				return nil
			} else {
				cname := xaAirVDstName(alHead(d0s))
				if (!(alEqual(xaAirVOpArg1(alHead(a1s)), cname) && alEqual(alGet(alAt(ctx, 8), cname), 1))) {
					return nil
				} else {
					dataMap := alAt(ctx, 1)
					locMap := alAt(ctx, 2)
					vmap := alAt(ctx, 3)
					fr := alAt(ctx, 4)
					dstXloc := xaBeX64VregLoc(xaAirVDstName(alHead(d1s)), locMap, vmap, fr)
					dg := xaBeX64OpGprId(dstXloc)
					opT := nth(1, a1s)
					opF := nth(2, a1s)
					if (!((dg >= 0) &&
						alTruthy(xaBeX64SelArmOkP(opT, locMap, vmap, fr)) &&
						alTruthy(xaBeX64SelArmOkP(opF, locMap, vmap, fr)))) {
						return nil
					} else {
						a0s := xaAirInstArgs(ins0)
						opA := nth(0, a0s)
						opB := nth(1, a0s)
						ag := xaBeX64SelOpGpr(opA, locMap, vmap, fr)
						bg := xaBeX64SelOpGpr(opB, locMap, vmap, fr)
						tg := xaBeX64SelOpGpr(opT, locMap, vmap, fr)
						fg := xaBeX64SelOpGpr(opF, locMap, vmap, fr)
						safeT := alOr((tg >= 0), func() any { return xaBeX64ConstFlagsSafeP(opT) })
						safeF := alOr((fg >= 0), func() any { return xaBeX64ConstFlagsSafeP(opF) })
						cc0 := xaBeX64CmpOpCc(op0)
						dgFree := ((!(dg == ag)) && (!(dg == bg)))
						if ((dg == tg) && (dg == fg)) {
							return st
						} else if ((dg == tg) && alTruthy(safeF)) {
							cres := xaBeX64EmitCmpFlagsCc(cc0, []any{dg}, opA, opB, locMap, vmap, fr, dataMap, st)
							inv := xaBeX64InvertCc(alHead(cres))
							s1 := func() any { if (fg >= 0) { return alTail(cres) }; return xaBeX64LoadConstReg(opF, 11, nil, dataMap, alTail(cres)) }()
							return xaBeX64Emit([]any{76, inv, dg, func() any { if (fg >= 0) { return fg }; return 11 }()}, s1)
						} else if ((dg == fg) && alTruthy(safeT)) {
							cres := xaBeX64EmitCmpFlagsCc(cc0, []any{dg}, opA, opB, locMap, vmap, fr, dataMap, st)
							eff := alHead(cres)
							s1 := func() any { if (tg >= 0) { return alTail(cres) }; return xaBeX64LoadConstReg(opT, 11, nil, dataMap, alTail(cres)) }()
							return xaBeX64Emit([]any{76, eff, dg, func() any { if (tg >= 0) { return tg }; return 11 }()}, s1)
						} else if (alTruthy(dgFree) && alTruthy(safeT)) {
							s0 := xaBeX64EmitSelLoadGpr(opF, dg, fg, dataMap, st)
							forb := func() any { if (tg >= 0) { return []any{dg, tg} }; return []any{dg} }()
							cres := xaBeX64EmitCmpFlagsCc(cc0, forb, opA, opB, locMap, vmap, fr, dataMap, s0)
							eff := alHead(cres)
							s1 := func() any { if (tg >= 0) { return alTail(cres) }; return xaBeX64LoadConstReg(opT, 11, nil, dataMap, alTail(cres)) }()
							return xaBeX64Emit([]any{76, eff, dg, func() any { if (tg >= 0) { return tg }; return 11 }()}, s1)
						} else if (alTruthy(dgFree) && alTruthy(safeF)) {
							s0 := xaBeX64EmitSelLoadGpr(opT, dg, tg, dataMap, st)
							forb := func() any { if (fg >= 0) { return []any{dg, fg} }; return []any{dg} }()
							cres := xaBeX64EmitCmpFlagsCc(cc0, forb, opA, opB, locMap, vmap, fr, dataMap, s0)
							inv := xaBeX64InvertCc(alHead(cres))
							s1 := func() any { if (fg >= 0) { return alTail(cres) }; return xaBeX64LoadConstReg(opF, 11, nil, dataMap, alTail(cres)) }()
							return xaBeX64Emit([]any{76, inv, dg, func() any { if (fg >= 0) { return fg }; return 11 }()}, s1)
						} else if (alTruthy(safeT) && alTruthy(safeF)) {
							cres := xaBeX64EmitCmpFlagsCc(cc0, nil, opA, opB, locMap, vmap, fr, dataMap, st)
							eff := alHead(cres)
							s1 := xaBeX64EmitSelLoadGpr(opF, dg, fg, dataMap, alTail(cres))
							s2 := func() any { if (tg >= 0) { return s1 }; return xaBeX64LoadConstReg(opT, 11, nil, dataMap, s1) }()
							return xaBeX64Emit([]any{76, eff, dg, func() any { if (tg >= 0) { return tg }; return 11 }()}, s2)
						} else {
							return nil
						}
					}
				}
			}
		}
	}
}

// Fuse `(l.shl idx k)` (k in 1..3) + `(l.add|l.ptr.add base s)` [+ `(l.load|l.store p disp)` [+ `l.zext`]]
// into a single SIB `lea-sib` or indexed SIB load/store, and `(l.add|l.ptr.add base idx)` + i8 load/store into SIB.
// Returns `(cons consumed-count new-st)` on match, else nil.
func xaBeX64TryShlAddMem(insts any, i any, n any, airFn any, ctx any, st any) any {
	ins0 := xaAirVInstAt(insts, i)
	op0Raw := xaAirInstOp(ins0)
	op0 := func() any { if stringp(op0Raw) { return op0Raw }; return alStr(op0Raw) }()
	d0s := xaAirInstDsts(ins0)
	useCntM := alAt(ctx, 8)
	dataMap := alAt(ctx, 1)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	fr := alAt(ctx, 4)
	if (alEqual(op0, "l.shl") &&
		pairp(d0s) &&
		(alTail(d0s) == nil) &&
		alTruthy(xaBeX64W64P(alStr(xaAirVDstType(alHead(d0s)))))) {
		sname := xaAirVDstName(alHead(d0s))
		a0s := xaAirInstArgs(ins0)
		opIdx := nth(0, a0s)
		opK := nth(1, a0s)
		k := func() any { if alEq(xaAirVOpTag(opK), alSym("imm-i")) { return xaAirVOpArg1(opK) }; return -1 }()
		ig := xaBeX64SelOpGpr(opIdx, locMap, vmap, fr)
		if (!(numberp(k) &&
			(k >= 1) &&
			(k <= 3) &&
			(ig >= 0) &&
			(!((ig & 7) == 4)) &&
			alEqual(alGet(useCntM, sname), 1))) {
			return nil
		} else {
			ins1 := xaAirVInstAt(insts, alWrap((i + 1)))
			op1Raw := xaAirInstOp(ins1)
			op1 := func() any { if stringp(op1Raw) { return op1Raw }; return alStr(op1Raw) }()
			d1s := xaAirInstDsts(ins1)
			if (!((alEqual(op1, "l.add") || alEqual(op1, "l.ptr.add")) &&
				pairp(d1s) &&
				(alTail(d1s) == nil) &&
				alTruthy(xaBeX64W64P(alStr(xaAirVDstType(alHead(d1s))))))) {
				return nil
			} else {
				a1s := xaAirInstArgs(ins1)
				x0 := nth(0, a1s)
				x1 := nth(1, a1s)
				opBase := func() any {
					if (alEq(xaAirVOpTag(x1), alSym("var")) && alEqual(xaAirVOpArg1(x1), sname)) {
						return x0
					} else if (alEq(xaAirVOpTag(x0), alSym("var")) && alEqual(xaAirVOpArg1(x0), sname)) {
						return x1
					} else {
						return nil
					}
				}()
				bg := func() any { if (opBase == nil) { return -1 }; return xaBeX64SelOpGpr(opBase, locMap, vmap, fr) }()
				pname := xaAirVDstName(alHead(d1s))
				if (bg < 0) {
					return nil
				} else {
					mem3 := func() any {
						if ((alWrap((i + 2)) < n) &&
							alEqual(alGet(useCntM, pname), 1) &&
							alTruthy(xaBeX64SibRegsOkP(bg, ig)) &&
							((k == 3) || (k == 2))) {
							return xaBeX64TrySibMemTail(insts, alWrap((i + 2)), n, pname, bg, ig, k, airFn, ctx, st)
						} else {
							return nil
						}
					}()
					if (!(mem3 == nil)) {
						return alCons(alWrap((2 + alHead(mem3))), alTail(mem3))
					} else {
						pXloc := xaBeX64VregLoc(pname, locMap, vmap, fr)
						dg := xaBeX64OpGprId(pXloc)
						rd := func() any { if (dg >= 0) { return dg }; return 11 }()
						return alCons(2, func() any {
							__th_1 := st
							__th_2 := xaBeX64Emit([]any{148, rd, bg, ig, k, 0}, __th_1)
							return xaBeX64StoreGpr(pXloc, rd, __th_2)
						}())
					}
				}
			}
		}
	} else if ((alEqual(op0, "l.add") || alEqual(op0, "l.ptr.add")) &&
		pairp(d0s) &&
		(alTail(d0s) == nil) &&
		alTruthy(xaBeX64W64P(alStr(xaAirVDstType(alHead(d0s)))))) {
		pname := xaAirVDstName(alHead(d0s))
		a0s := xaAirInstArgs(ins0)
		g0 := xaBeX64SelOpGpr(nth(0, a0s), locMap, vmap, fr)
		g1 := xaBeX64SelOpGpr(nth(1, a0s), locMap, vmap, fr)
		if (!(alEqual(alGet(useCntM, pname), 1) &&
			(alTruthy(xaBeX64SibRegsOkP(g0, g1)) || alTruthy(xaBeX64SibRegsOkP(g1, g0))))) {
			return nil
		} else {
			swapP := (!(alTruthy(xaBeX64SibRegsOkP(g0, g1))))
			sb := func() any { if alTruthy(swapP) { return g1 }; return g0 }()
			si := func() any { if alTruthy(swapP) { return g0 }; return g1 }()
			mem2 := xaBeX64TrySibMemTail(insts, alWrap((i + 1)), n, pname, sb, si, 0, airFn, ctx, st)
			if (mem2 == nil) {
				return nil
			} else {
				return alCons(alWrap((1 + alHead(mem2))), alTail(mem2))
			}
		}
	} else {
		return nil
	}
}

// Match a trailing non-atomic `l.load`/`l.load.imm` (plus optional `l.zext`) or `l.store` consuming pointer `pname`
// computed as `bg + ig*(1<<k)` (k in {0,2,3}) and emit one direct x86-64 SIB memory op.
func xaBeX64TrySibMemTail(insts any, mIdx any, n any, pname any, bg any, ig any, k any, airFn any, ctx any, st any) any {
	ins := xaAirVInstAt(insts, mIdx)
	opRaw := xaAirInstOp(ins)
	op := func() any { if stringp(opRaw) { return opRaw }; return alStr(opRaw) }()
	args := xaAirInstArgs(ins)
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	opB := func() any { if pairp(rem) { return nth(0, rem) }; return nil }()
	opOff := func() any { if (pairp(rem) && pairp(alTail(rem))) { return nth(1, rem) }; return nil }()
	disp := func() any {
		if ((!(opOff == nil)) &&
			alEq(xaAirVOpTag(opOff), alSym("imm-i")) &&
			alTruthy(xaBeX64I32Fits(xaAirVOpArg1(opOff)))) {
			return xaAirVOpArg1(opOff)
		} else {
			return nil
		}
	}()
	dataMap := alAt(ctx, 1)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	fr := alAt(ctx, 4)
	if (!((!(opB == nil)) &&
		alEq(xaAirVOpTag(opB), alSym("var")) &&
		alEqual(xaAirVOpArg1(opB), pname) &&
		(!(disp == nil)) &&
		(!((bg == 5) && (disp < 0))))) {
		return nil
	} else if (alEqual(op, "l.load") || alEqual(op, "l.load.imm")) {
		dsts := xaAirInstDsts(ins)
		d0 := alHead(dsts)
		dty := alStr(xaAirVDstType(d0))
		mty := func() any { if alTruthy(hasTy) { return alStr(xaAirVOpArg1(alHead(args))) }; return dty }()
		if ((k == 3) && alTruthy(xaBeX64W64P(mty)) && alTruthy(xaBeX64W64P(dty))) {
			dx := xaBeX64VregLoc(xaAirVDstName(d0), locMap, vmap, fr)
			dg := xaBeX64OpGprId(dx)
			rd := func() any { if (dg >= 0) { return dg }; return 11 }()
			return alCons(1, func() any {
				__th_1 := st
				__th_2 := xaBeX64Emit(
					func() any { if (disp == 0) { return []any{44, rd, bg, ig} }; return []any{44, rd, bg, ig, disp} }(),
					__th_1,
				)
				return xaBeX64StoreGpr(dx, rd, __th_2)
			}())
		} else if ((k == 2) && alEqual(mty, "i32") && alEqual(dty, "i32")) {
			if ((alWrap((mIdx + 1)) < n) &&
				alTruthy(xaBeX64FusibleLoadZextP(ins, xaAirVInstAt(insts, alWrap((mIdx + 1))), alAt(ctx, 8)))) {
				zd0 := alHead(xaAirInstDsts(xaAirVInstAt(insts, alWrap((mIdx + 1)))))
				zdx := xaBeX64VregLoc(xaAirVDstName(zd0), locMap, vmap, fr)
				zdg := xaBeX64OpGprId(zdx)
				rd := func() any { if (zdg >= 0) { return zdg }; return 11 }()
				return alCons(2, func() any {
					__th_1 := st
					__th_2 := xaBeX64Emit(
						func() any { if (disp == 0) { return []any{42, rd, bg, ig} }; return []any{42, rd, bg, ig, disp} }(),
						__th_1,
					)
					return xaBeX64StoreGpr(zdx, rd, __th_2)
				}())
			} else {
				dx := xaBeX64VregLoc(xaAirVDstName(d0), locMap, vmap, fr)
				dg := xaBeX64OpGprId(dx)
				rd := func() any { if (dg >= 0) { return dg }; return 11 }()
				return alCons(1, func() any {
					__th_1 := st
					__th_2 := xaBeX64Emit(
						func() any { if (disp == 0) { return []any{120, rd, bg, ig} }; return []any{120, rd, bg, ig, disp} }(),
						__th_1,
					)
					return xaBeX64StoreGpr(dx, rd, __th_2)
				}())
			}
		} else if ((k == 0) && alEqual(mty, "i8") && alEqual(dty, "i8")) {
			if ((alWrap((mIdx + 1)) < n) &&
				alTruthy(xaBeX64FusibleLoadZextP(ins, xaAirVInstAt(insts, alWrap((mIdx + 1))), alAt(ctx, 8)))) {
				zd0 := alHead(xaAirInstDsts(xaAirVInstAt(insts, alWrap((mIdx + 1)))))
				zdx := xaBeX64VregLoc(xaAirVDstName(zd0), locMap, vmap, fr)
				zdg := xaBeX64OpGprId(zdx)
				rd := func() any { if (zdg >= 0) { return zdg }; return 11 }()
				return alCons(2, func() any {
					__th_1 := st
					__th_2 := xaBeX64Emit(
						func() any { if (disp == 0) { return []any{40, rd, bg, ig} }; return []any{40, rd, bg, ig, disp} }(),
						__th_1,
					)
					return xaBeX64StoreGpr(zdx, rd, __th_2)
				}())
			} else {
				dx := xaBeX64VregLoc(xaAirVDstName(d0), locMap, vmap, fr)
				dg := xaBeX64OpGprId(dx)
				rd := func() any { if (dg >= 0) { return dg }; return 11 }()
				return alCons(1, func() any {
					__th_1 := st
					__th_2 := xaBeX64Emit(
						func() any { if (disp == 0) { return []any{40, rd, bg, ig} }; return []any{40, rd, bg, ig, disp} }(),
						__th_1,
					)
					__th_3 := xaBeX64WrapRegWidth(rd, "i8", true, __th_2)
					return xaBeX64StoreGpr(dx, rd, __th_3)
				}())
			}
		} else {
			return nil
		}
	} else if alEqual(op, "l.store") {
		opVal := nth(2, rem)
		vty := xaAirVOpType(opVal, xaAirFnValtbl(airFn))
		mty := alStr(func() any {
			if alTruthy(hasTy) {
				return xaAirVOpArg1(alHead(args))
			} else if (!(vty == nil)) {
				return vty
			} else {
				return "i64"
			}
		}())
		sop := func() any {
			if ((k == 3) && alTruthy(xaBeX64W64P(mty))) {
				return 45
			} else if ((k == 2) && alEqual(mty, "i32")) {
				return 43
			} else if ((k == 0) && alEqual(mty, "i8")) {
				return 41
			} else {
				return 0
			}
		}()
		if (sop == 0) {
			return nil
		} else {
			vg := xaBeX64SelOpGpr(opVal, locMap, vmap, fr)
			if (vg >= 0) {
				return alCons(1, xaBeX64Emit(
					func() any { if (disp == 0) { return []any{sop, bg, ig, vg} }; return []any{sop, bg, ig, vg, disp} }(),
					st,
				))
			} else {
				return alCons(1, func() any {
					__th_1 := st
					__th_2 := xaBeX64LoadOpGpr(opVal, 11, locMap, vmap, fr, nil, dataMap, __th_1)
					return xaBeX64Emit(
						func() any { if (disp == 0) { return []any{sop, bg, ig, 11} }; return []any{sop, bg, ig, 11, disp} }(),
						__th_2,
					)
				}())
			}
		}
	} else {
		return nil
	}
}

// Emit one widening 64x64->128-bit `mul` (63) or `imul` (64) using commutativity to avoid copies into rax/r11,
// storing the low 64 bits (rax) to `d-lo-xloc` when non-nil and the high 64 bits (rdx) to `d-hi-xloc`.
func xaBeX64EmitMulWide(mulOp any, opA any, opB any, dLoXloc any, dHiXloc any, locMap any, vmap any, fr any, dataMap any, st any) any {
	ag := xaBeX64SelOpGpr(opA, locMap, vmap, fr)
	bg := xaBeX64SelOpGpr(opB, locMap, vmap, fr)
	st1 := func() any {
		if ((ag == 0) && (bg >= 0)) {
			return xaBeX64Emit([]any{mulOp, bg}, st)
		} else if ((bg == 0) && (ag >= 0)) {
			return xaBeX64Emit([]any{mulOp, ag}, st)
		} else if ((bg >= 0) && (!(bg == 0))) {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opA, 0, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{mulOp, bg}, __th_2)
		} else if ((ag >= 0) && (!(ag == 0))) {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opB, 0, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{mulOp, ag}, __th_2)
		} else {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opB, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeX64LoadOpGpr(opA, 0, locMap, vmap, fr, nil, dataMap, __th_2)
			return xaBeX64Emit([]any{mulOp, 11}, __th_3)
		}
	}()
	if (dLoXloc == nil) {
		return xaBeX64StoreGpr(dHiXloc, 2, st1)
	} else {
		lg := xaBeX64OpGprId(dLoXloc)
		hg := xaBeX64OpGprId(dHiXloc)
		if ((lg == 2) && (hg == 0)) {
			__th_1 := st1
			__th_2 := xaBeX64Emit([]any{1, 11, 0}, __th_1)
			__th_3 := xaBeX64Emit([]any{1, 0, 2}, __th_2)
			return xaBeX64Emit([]any{1, 2, 11}, __th_3)
		} else if (lg == 2) {
			__th_1 := st1
			__th_2 := xaBeX64StoreGpr(dHiXloc, 2, __th_1)
			return xaBeX64StoreGpr(dLoXloc, 0, __th_2)
		} else {
			__th_1 := st1
			__th_2 := xaBeX64StoreGpr(dLoXloc, 0, __th_1)
			return xaBeX64StoreGpr(dHiXloc, 2, __th_2)
		}
	}
}

// Fuse adjacent `(l.mul a b)` and `(l.umulh|l.mulh a b)` (in either instruction or operand order) into one widening
// `mul`/`imul` instruction producing both low (rax) and high (rdx) 64-bit products; returns updated state or nil.
func xaBeX64TryMulMulh(ins0 any, ins1 any, ctx any, st any) any {
	op0Raw := xaAirInstOp(ins0)
	op0 := func() any { if stringp(op0Raw) { return op0Raw }; return alStr(op0Raw) }()
	op1Raw := xaAirInstOp(ins1)
	op1 := func() any { if stringp(op1Raw) { return op1Raw }; return alStr(op1Raw) }()
	fwdP := (alEqual(op0, "l.mul") && (alEqual(op1, "l.umulh") || alEqual(op1, "l.mulh")))
	revP := ((!alTruthy(fwdP)) &&
		alEqual(op1, "l.mul") &&
		(alEqual(op0, "l.umulh") || alEqual(op0, "l.mulh")))
	if (!(alTruthy(fwdP) || alTruthy(revP))) {
		return nil
	} else {
		d0s := xaAirInstDsts(ins0)
		d1s := xaAirInstDsts(ins1)
		if (!(pairp(d0s) &&
			(alTail(d0s) == nil) &&
			pairp(d1s) &&
			(alTail(d1s) == nil) &&
			alTruthy(xaBeX64W64P(alStr(xaAirVDstType(alHead(d0s))))) &&
			alTruthy(xaBeX64W64P(alStr(xaAirVDstType(alHead(d1s))))))) {
			return nil
		} else {
			a0s := xaAirInstArgs(ins0)
			a1s := xaAirInstArgs(ins1)
			x0 := nth(0, a0s)
			y0 := nth(1, a0s)
			x1 := nth(0, a1s)
			y1 := nth(1, a1s)
			sameArgs := ((alEqual(x0, x1) && alEqual(y0, y1)) || (alEqual(x0, y1) && alEqual(y0, x1)))
			if (!alTruthy(sameArgs)) {
				return nil
			} else {
				dataMap := alAt(ctx, 1)
				locMap := alAt(ctx, 2)
				vmap := alAt(ctx, 3)
				fr := alAt(ctx, 4)
				loD := func() any { if alTruthy(fwdP) { return alHead(d0s) }; return alHead(d1s) }()
				hiD := func() any { if alTruthy(fwdP) { return alHead(d1s) }; return alHead(d0s) }()
				loXloc := xaBeX64VregLoc(xaAirVDstName(loD), locMap, vmap, fr)
				hiXloc := xaBeX64VregLoc(xaAirVDstName(hiD), locMap, vmap, fr)
				if alEqual(loXloc, hiXloc) {
					return nil
				} else {
					mulOp := func() any { if alEqual(func() any { if alTruthy(fwdP) { return op1 }; return op0 }(), "l.umulh") { return 63 }; return 64 }()
					return xaBeX64EmitMulWide(mulOp, x0, y0, loXloc, hiXloc, locMap, vmap, fr, dataMap, st)
				}
			}
		}
	}
}

// Sequentially lower a block's non-fused instructions, threading RA instruction positions for arena scrubbing.
// Fast-paths multi-instruction fusion checks by opcode prefix byte so ordinary instructions pay O(1) dispatch.
func xaBeX64LowerBlkInsts(insts any, i any, n any, bstart any, airFn any, ctx any, st any) any {
	if (i >= n) {
		return st
	} else {
		ins := xaAirVInstAt(insts, i)
		op0Raw := xaAirInstOp(ins)
		opstr := func() any {
			if stringp(op0Raw) {
				return op0Raw
			} else if symbolp(op0Raw) {
				return symbolToString(op0Raw)
			} else {
				return alStr(op0Raw)
			}
		}()
		oplen := alLen(opstr)
		c0 := func() any { if (oplen > 0) { return alAt(opstr, 0) }; return 0 }()
		c2 := func() any { if (oplen > 2) { return alAt(opstr, 2) }; return 0 }()
		hasNext := (alWrap((i + 1)) < n)
		ins1 := func() any { if alTruthy(hasNext) { return xaAirVInstAt(insts, alWrap((i + 1))) }; return nil }()
		vfused := func() any { if (alTruthy(hasNext) && (c0 == 118)) { return xaBeX64TryVloadWiden(ins, ins1, ctx, st) }; return nil }()
		if (!(vfused == nil)) {
			return xaBeX64LowerBlkInsts(insts, alWrap((i + 2)), n, bstart, airFn, ctx, vfused)
		} else if (alTruthy(hasNext) &&
			(c0 == 108) &&
			(c2 == 108) &&
			alTruthy(xaBeX64FusibleLoadZextP(ins, ins1, alAt(ctx, 8)))) {
			zd0 := alHead(xaAirInstDsts(ins1))
			zd0Xloc := xaBeX64VregLoc(xaAirVDstName(zd0), alAt(ctx, 2), alAt(ctx, 3), alAt(ctx, 4))
			dty0 := xaAirVDstType(alHead(xaAirInstDsts(ins)))
			st1 := func() any {
				if alEqual(opstr, "l.loadx") {
					return xaBeX64EmitLoadxEx(
						zd0Xloc,
						xaAirInstArgs(ins),
						dty0,
						true,
						alAt(ctx, 2),
						alAt(ctx, 3),
						alAt(ctx, 4),
						alAt(ctx, 1),
						st,
					)
				} else {
					return xaBeX64EmitLoadEx(
						zd0Xloc,
						xaAirInstArgs(ins),
						dty0,
						(alEqual(opstr, "l.load.acq") || alEqual(opstr, "l.load.sc")),
						true,
						alAt(ctx, 2),
						alAt(ctx, 3),
						alAt(ctx, 4),
						alAt(ctx, 1),
						st,
					)
				}
			}()
			return xaBeX64LowerBlkInsts(insts, alWrap((i + 2)), n, bstart, airFn, ctx, st1)
		} else {
			mmSt := func() any { if (alTruthy(hasNext) && (c0 == 108) && ((c2 == 109) || (c2 == 117))) { return xaBeX64TryMulMulh(ins, ins1, ctx, st) }; return nil }()
			if (!(mmSt == nil)) {
				return xaBeX64LowerBlkInsts(insts, alWrap((i + 2)), n, bstart, airFn, ctx, mmSt)
			} else {
				csSt := func() any {
					if (alTruthy(hasNext) &&
						(c0 == 108) &&
						((c2 == 101) || (c2 == 110) || (c2 == 108) || (c2 == 103) || (c2 == 117))) {
						return xaBeX64TryCmpSelect(ins, ins1, ctx, st)
					} else {
						return nil
					}
				}()
				if (!(csSt == nil)) {
					return xaBeX64LowerBlkInsts(insts, alWrap((i + 2)), n, bstart, airFn, ctx, csSt)
				} else {
					sam := func() any { if (alTruthy(hasNext) && (c0 == 108) && ((c2 == 115) || (c2 == 97) || (c2 == 112))) { return xaBeX64TryShlAddMem(insts, i, n, airFn, ctx, st) }; return nil }()
					if (!(sam == nil)) {
						return xaBeX64LowerBlkInsts(insts, alWrap((i + alHead(sam))), n, bstart, airFn, ctx, alTail(sam))
					} else {
						ipos := alWrap((bstart + alWrap((2 * alWrap((i + 1))))))
						st1 := func() any {
							if ((c0 == 108) && (c2 == 102) && alEqual(opstr, "l.fma")) {
								args := xaAirInstArgs(ins)
								d0 := alHead(xaAirInstDsts(ins))
								d0Xloc := xaBeX64VregLoc(xaAirVDstName(d0), alAt(ctx, 2), alAt(ctx, 3), alAt(ctx, 4))
								return xaBeX64EmitFma(
									d0Xloc,
									xaAirVDstType(d0),
									nth(0, args),
									nth(1, args),
									nth(2, args),
									alAt(ctx, 2),
									alAt(ctx, 3),
									alAt(ctx, 4),
									alAt(ctx, 1),
									st,
								)
							} else {
								return xaBeX64LowerInst(ins, ipos, airFn, ctx, st)
							}
						}()
						return xaBeX64LowerBlkInsts(insts, alWrap((i + 1)), n, bstart, airFn, ctx, st1)
					}
				}
			}
		}
	}
}

// Fuse `t = v.load (vec f32 4)|(vec i32 4) base off` with a following `v.widen` to 32 bytes of t (t's only use)
// into one widening load (vcvtps2pd / vpmovsxdq ymm, m128). Returns the new codegen state,
// or nil when the pair does not match or an operand is not register-resident (both are then lowered separately).
func xaBeX64TryVloadWiden(ins0 any, ins1 any, ctx any, st any) any {
	if (!(alEqual(alStr(xaAirInstOp(ins0)), "v.load") && alEqual(alStr(xaAirInstOp(ins1)), "v.widen"))) {
		return nil
	} else {
		d0s := xaAirInstDsts(ins0)
		d1s := xaAirInstDsts(ins1)
		a0 := xaAirInstArgs(ins0)
		a1 := xaAirInstArgs(ins1)
		rem0 := func() any { if (pairp(a0) && alEq(xaAirVOpTag(alHead(a0)), alSym("imm-type"))) { return alTail(a0) }; return a0 }()
		src1 := func() any { if (pairp(a1) && alEq(xaAirVOpTag(alHead(a1)), alSym("imm-type"))) { return nth(1, a1) }; return alHead(a1) }()
		if (!(pairp(d0s) &&
			(alTail(d0s) == nil) &&
			pairp(d1s) &&
			(alTail(d1s) == nil) &&
			pairp(src1) &&
			alEq(xaAirVOpTag(src1), alSym("var")) &&
			alEqual(xaAirVOpArg1(src1), xaAirVDstName(alHead(d0s))) &&
			alEqual(alGet(alAt(ctx, 8), xaAirVDstName(alHead(d0s))), 1) &&
			(xaBeX64VBytes(xaAirVDstType(alHead(d0s))) == 16) &&
			(xaBeX64VBytes(xaAirVDstType(alHead(d1s))) == 32))) {
			return nil
		} else {
			locMap := alAt(ctx, 2)
			vmap := alAt(ctx, 3)
			fr := alAt(ctx, 4)
			opc := func() any { if alEqual(nth(0, xaBeX64VecInfo(xaAirVDstType(alHead(d1s)))), "f64") { return 134 }; return 171 }()
			dx := xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVDstName(alHead(d1s)), locMap, vmap, fr))
			ad := func() any { if (dx < 0) { return nil }; return xaBeX64VAddr(nth(0, rem0), nth(1, rem0), locMap, vmap, fr, st) }()
			if (ad == nil) {
				return nil
			} else {
				return xaBeX64Emit([]any{opc, dx, nth(0, ad), nth(1, ad)}, nth(2, ad))
			}
		}
	}
}

// Detect pure boolean-join trampoline blocks J(p) -> (br p T F) [with optional 1-insn b1-normalize/eq0/ne0]
// Soundness: p (and optional q) have total function use-cnt == 1, so neither T nor F nor any block reads p/q.
func xaBeX64BoolJoinInfo(blk any, bid any, useCntM any) any {
	if (bid == 0) {
		return nil
	} else {
		battrs := xaAirBlkAttrs(blk)
		if (pairp(battrs) &&
			(alTruthy(xaAirVHasAttrP(battrs, "handler")) || alTruthy(xaAirVHasAttrP(battrs, "loop-header")))) {
			return nil
		} else {
			params := xaAirBlkParams(blk)
			tm := xaAirBlkTerm(blk)
			if ((params == nil) ||
				pairp(alTail(params)) ||
				(tm == nil) ||
				(!(alEqual(alStr(xaAirTermOp(tm)), "br")))) {
				return nil
			} else {
				p0 := alHead(params)
				pname := xaAirVParamName(p0)
				pty := xaAirVParamType(p0)
				bname := xaAirBlkName(blk)
				targs := xaAirTermArgs(tm)
				tc := alHead(targs)
				tbref := nth(1, targs)
				fbref := nth(2, targs)
				insts := xaAirBlkInsts(blk)
				ni := xaAirVNinsts(insts)
				if (alTruthy(xaAirVTypeIsP(pty, "val")) ||
					(!(alEq(xaAirVOpTag(tc), alSym("var")))) ||
					(!(alEqual(alGet(useCntM, pname), 1))) ||
					alEqual(xaAirVOpArg1(tbref), bname) ||
					alEqual(xaAirVOpArg1(fbref), bname)) {
					return nil
				} else {
					cname := xaAirVOpArg1(tc)
					if ((ni == 0) && alEqual(cname, pname)) {
						return []any{tbref, fbref}
					} else if (ni == 1) {
						ins0 := xaAirVInstAt(insts, 0)
						op0Raw := xaAirInstOp(ins0)
						op0 := func() any { if stringp(op0Raw) { return op0Raw }; return alStr(op0Raw) }()
						d0s := xaAirInstDsts(ins0)
						a0s := xaAirInstArgs(ins0)
						if (!(pairp(d0s) &&
							(alTail(d0s) == nil) &&
							alEqual(xaAirVDstName(alHead(d0s)), cname) &&
							alEqual(alGet(useCntM, cname), 1))) {
							return nil
						} else if ((alEqual(op0, "l.ne") || alEqual(op0, "l.eq")) &&
							alTruthy(func() any {
								x0 := nth(0, a0s)
								x1 := nth(1, a0s)
								return ((alEq(xaAirVOpTag(x0), alSym("var")) &&
										alEqual(xaAirVOpArg1(x0), pname) &&
										alEq(xaAirVOpTag(x1), alSym("imm-i")) &&
										alEqual(xaAirVOpArg1(x1), 0)) ||
									(alEq(xaAirVOpTag(x1), alSym("var")) &&
										alEqual(xaAirVOpArg1(x1), pname) &&
										alEq(xaAirVOpTag(x0), alSym("imm-i")) &&
										alEqual(xaAirVOpArg1(x0), 0)))
							}())) {
							if alEqual(op0, "l.eq") {
								return []any{fbref, tbref}
							} else {
								return []any{tbref, fbref}
							}
						} else if (alTruthy(xaAirVTypeIsP(pty, "b1")) &&
							alEqual(op0, "l.and") &&
							alTruthy(func() any {
								x0 := nth(0, a0s)
								x1 := nth(1, a0s)
								return ((alEq(xaAirVOpTag(x0), alSym("var")) &&
										alEqual(xaAirVOpArg1(x0), pname) &&
										alEq(xaAirVOpTag(x1), alSym("imm-i")) &&
										alEqual(xaAirVOpArg1(x1), 1)) ||
									(alEq(xaAirVOpTag(x1), alSym("var")) &&
										alEqual(xaAirVOpArg1(x1), pname) &&
										alEq(xaAirVOpTag(x0), alSym("imm-i")) &&
										alEqual(xaAirVOpArg1(x0), 1)))
							}())) {
							return []any{tbref, fbref}
						} else if (alTruthy(xaAirVTypeIsP(pty, "b1")) && alEqual(op0, "l.zext")) {
							hasTy := (pairp(a0s) && alEq(xaAirVOpTag(alHead(a0s)), alSym("imm-type")))
							s0 := func() any { if alTruthy(hasTy) { return nth(1, a0s) }; return alHead(a0s) }()
							if (alEq(xaAirVOpTag(s0), alSym("var")) && alEqual(xaAirVOpArg1(s0), pname)) {
								return []any{tbref, fbref}
							} else {
								return nil
							}
						} else {
							return nil
						}
					} else {
						return nil
					}
				}
			}
		}
	}
}

// Build a map of single-parameter boolean-join blocks that branch directly on their parameter for jump threading.
func xaBeX64BuildBoolJoins(blks any, i any, n any, useCntM any, m any) any {
	if (i >= n) {
		return m
	} else {
		blk := xaAirVBlkAt(blks, i)
		info := xaBeX64BoolJoinInfo(blk, i, useCntM)
		return xaBeX64BuildBoolJoins(
			blks,
			alWrap((i + 1)),
			n,
			useCntM,
			func() any { if (info == nil) { return m }; return alPut(m, xaAirBlkName(blk), info) }(),
		)
	}
}

// Thread a block reference with a constant integer argument through boolean-join blocks up to `hops` steps.
func xaBeX64ResolveBref(bref any, bjoinM any, hops any) any {
	if ((hops <= 0) || (bjoinM == nil)) {
		return bref
	} else {
		bname := xaAirVOpArg1(bref)
		bargs := xaAirVOpArg2(bref)
		ent := func() any { if (pairp(bargs) && (alTail(bargs) == nil)) { return alGet(bjoinM, bname) }; return nil }()
		if ((!(ent == nil)) && alEq(xaAirVOpTag(alHead(bargs)), alSym("imm-i"))) {
			nxt := func() any { if alEqual(xaAirVOpArg1(alHead(bargs)), 0) { return nth(1, ent) }; return nth(0, ent) }()
			return xaBeX64ResolveBref(nxt, bjoinM, alWrap((hops - 1)))
		} else {
			return bref
		}
	}
}

// Rewrite a `jump` into a boolean-join block into a direct `br` (for var arg) or threaded `jump` (for const arg).
func xaBeX64NormTermBjoin(term any, bjoinM any) any {
	if ((term == nil) ||
		(bjoinM == nil) ||
		alTruthy(func() any {
			top := xaAirTermOp(term)
			return (!(alEqual(func() any { if stringp(top) { return top }; return alStr(top) }(), "jump")))
		}())) {
		return term
	} else {
		bref := alHead(xaAirTermArgs(term))
		bname := xaAirVOpArg1(bref)
		bargs := xaAirVOpArg2(bref)
		ent := func() any { if (pairp(bargs) && (alTail(bargs) == nil)) { return alGet(bjoinM, bname) }; return nil }()
		if (ent == nil) {
			return term
		} else {
			a0 := alHead(bargs)
			if alEq(xaAirVOpTag(a0), alSym("var")) {
				return xaAirMkTerm(
					alSym("br"),
					[]any{
						a0,
						xaBeX64ResolveBref(nth(0, ent), bjoinM, 5),
						xaBeX64ResolveBref(nth(1, ent), bjoinM, 5),
					},
					nil,
					nil,
				)
			} else if alEq(xaAirVOpTag(a0), alSym("imm-i")) {
				return xaAirMkTerm(alSym("jump"), []any{xaBeX64ResolveBref(bref, bjoinM, 6)}, nil, nil)
			} else {
				return term
			}
		}
	}
}

// Emit all blocks in hot-before-cold order with 16B loop-header alignment, sandbox loop-header fuel ticks, handler
// entries, and cmp+br fusion.
func xaBeX64LowerBlksLoop(ord any, airFn any, ctx any, st any) any {
	if (ord == nil) {
		return st
	} else {
		bid := alHead(ord)
		nextBid := func() any { if pairp(alTail(ord)) { return alHead(alTail(ord)) }; return nil }()
		blk := xaAirVBlkAt(xaAirFnBlocks(airFn), bid)
		blbl := alGet(alAt(ctx, 6), bid)
		ivinfo := xaAirRaResIvinfo(alAt(ctx, 5))
		bsh := alGet(xaAirRaIvinfoBlkSpans(ivinfo), bid)
		bstart := func() any { if (bsh == nil) { return 0 }; return alHead(bsh) }()
		battrs := xaAirBlkAttrs(blk)
		alignM := alAt(ctx, 10)
		alignRecord := func() any { if (alignM == nil) { return nil }; return alGet(alignM, bid) }()
		lhAlignP := alOr(
			alEq(alignRecord, alSym("body")),
			func() any {
				return alAnd(
					(alignRecord == nil),
					func() any {
						return alAnd(
							(!(bid == 0)),
							func() any {
								return alAnd(pairp(battrs), func() any { return xaAirVHasAttrP(battrs, "loop-header") })
							},
						)
					},
				)
			},
		)
		stAl := func() any { if alTruthy(lhAlignP) { return xaBeX64Emit([]any{51}, st) }; return st }()
		st0a := xaBeX64Emit([]any{0, blbl}, stAl)
		jbl := func() any { if ((alLen(ctx) > 12) && (!(alAt(ctx, 12) == nil))) { return alGet(alAt(ctx, 12), bid) }; return nil }()
		st0 := func() any { if (jbl == nil) { return st0a }; return xaBeX64Emit([]any{0, jbl}, st0a) }()
		lhTickP := alAnd(
			xaCmodSandboxP(nth(2, st0)),
			func() any {
				return alAnd(
					pairp(battrs),
					func() any {
						return alAnd(
							xaAirVHasAttrP(battrs, "loop-header"),
							func() any {
								return (!(alTruthy(xaAirVHasAttrP(xaAirFnAttrs(airFn), "noguard"))))
							},
						)
					},
				)
			},
		)
		st0b := func() any { if alTruthy(lhTickP) { return xaBeX64EmitSbFuelLoop(xaBeX64FrFramelessP(alAt(ctx, 4)), st0) }; return st0 }()
		handlerP := alAnd(pairp(battrs), func() any { return xaAirVHasAttrP(battrs, "handler") })
		st1 := func() any { if alTruthy(handlerP) { return xaBeX64EmitHandlerEntry(blk, ctx, st0b) }; return st0b }()
		insts := xaAirBlkInsts(blk)
		ni := xaAirVNinsts(insts)
		origTerm := xaAirBlkTerm(blk)
		term := xaBeX64NormTermBjoin(origTerm, alAt(ctx, 9))
		fromBjoinP := (!(alEq(term, origTerm)))
		fkind := xaBeX64FusibleBrKind(insts, ni, term, alAt(ctx, 8), airFn, ctx, fromBjoinP)
		emitN := func() any {
			if (fkind == 2) {
				return alWrap((ni - 2))
			} else if (fkind == 1) {
				return alWrap((ni - 1))
			} else {
				return ni
			}
		}()
		st2 := xaBeX64LowerBlkInsts(insts, 0, emitN, bstart, airFn, ctx, st1)
		st3 := func() any {
			if (fkind == 2) {
				return xaBeX64LowerFusedAndBr(
					bid,
					xaAirVInstAt(insts, alWrap((ni - 2))),
					xaAirVInstAt(insts, alWrap((ni - 1))),
					term,
					nextBid,
					airFn,
					ctx,
					st2,
				)
			} else if (fkind == 1) {
				return xaBeX64LowerFusedBr(bid, xaAirVInstAt(insts, alWrap((ni - 1))), term, nextBid, airFn, ctx, st2)
			} else {
				return xaBeX64LowerTerm(bid, term, nextBid, airFn, ctx, st2)
			}
		}()
		return xaBeX64LowerBlksLoop(alTail(ord), airFn, ctx, st3)
	}
}

// Partition the RA block order so non-entry `cold` blocks are deferred after hot blocks to improve I-cache locality.
func xaBeX64PartitionColdOrderEx(ord any, blks any, bjoinM any, hotAcc any, coldAcc any) any {
	if (ord == nil) {
		return xaAppendFast(reverse(hotAcc), reverse(coldAcc))
	} else {
		bid := alHead(ord)
		blk := xaAirVBlkAt(blks, bid)
		coldP := alAnd(
			(!(bid == 0)),
			func() any {
				return alOr(
					alAnd(
						pairp(xaAirBlkAttrs(blk)),
						func() any {
							return xaAirVHasAttrP(xaAirBlkAttrs(blk), "cold")
						},
					),
					func() any {
						return ((!(bjoinM == nil)) && alHas(bjoinM, xaAirBlkName(blk)))
					},
				)
			},
		)
		if alTruthy(coldP) {
			return xaBeX64PartitionColdOrderEx(alTail(ord), blks, bjoinM, hotAcc, alCons(bid, coldAcc))
		} else {
			return xaBeX64PartitionColdOrderEx(alTail(ord), blks, bjoinM, alCons(bid, hotAcc), coldAcc)
		}
	}
}

// Partition RA block order with cold blocks deferred and no boolean-join cold overrides.
func xaBeX64PartitionColdOrder(ord any, blks any, hotAcc any, coldAcc any) any {
	return xaBeX64PartitionColdOrderEx(ord, blks, nil, hotAcc, coldAcc)
}

// Pre-allocate a unique `.Lb_*` code label for every block id in the function.
func xaBeX64AllocBlkLbls(i any, n any, lblMap any, cmod any) any {
	if (i >= n) {
		return alCons(lblMap, cmod)
	} else {
		lp := xaCmodLabel(".Lb_", cmod)
		return xaBeX64AllocBlkLbls(alWrap((i + 1)), n, alPut(lblMap, i, alHead(lp)), alTail(lp))
	}
}

// Validate that an IR register operand is an integer hardware register index in 0..15.
func xaBeX64ChkRegP(r any) any {
	return (numberp(r) && (r >= 0) && (r <= 15))
}

// Validate that a condition code string is a legal x86-64 jcc/setcc/cmovcc mnemonic.
func xaBeX64ChkCcP(cc any) any {
	return (stringp(cc) &&
		(alEqual(cc, "o") ||
			alEqual(cc, "no") ||
			alEqual(cc, "b") ||
			alEqual(cc, "ae") ||
			alEqual(cc, "e") ||
			alEqual(cc, "ne") ||
			alEqual(cc, "be") ||
			alEqual(cc, "a") ||
			alEqual(cc, "s") ||
			alEqual(cc, "ns") ||
			alEqual(cc, "l") ||
			alEqual(cc, "ge") ||
			alEqual(cc, "le") ||
			alEqual(cc, "g")))
}

// Validate one emitted x86-64 IR instruction's opcode range, register indices, imm32 bounds,
// shift counts, and SIB index legality (rejecting rsp as SIB index).
func xaBeX64ChkOneInst(ins any, idx any, errs any) any {
	if (!pairp(ins)) {
		return alCons(alCat("non-pair IR instruction at #", alStr(idx)), errs)
	} else {
		op := alHead(ins)
		if (!numberp(op)) {
			return alCons(alCat("non-integer opcode at #", alStr(idx)), errs)
		} else if ((op < 0) || (op > 176) || (op == 146) || (op == 147) || (op == 149)) {
			return alCons(alCat("opcode out of range 0..176 at #", alStr(idx)), errs)
		} else if (op == 0) {
			if (nth(1, ins) == nil) {
				return alCons(alCat("missing label name at #", alStr(idx)), errs)
			} else {
				return errs
			}
		} else if ((op == 7) || (op == 8) || (op == 9)) {
			if (nth(1, ins) == nil) {
				return alCons(alCat("missing jump/call target at #", alStr(idx)), errs)
			} else {
				return errs
			}
		} else if ((op == 5) || (op == 6)) {
			if (alTruthy(xaBeX64ChkCcP(nth(1, ins))) && (!(nth(2, ins) == nil))) {
				return errs
			} else {
				return alCons(alCat("invalid jcc operand at #", alStr(idx)), errs)
			}
		} else if (op == 4) {
			if (alTruthy(xaBeX64ChkRegP(nth(1, ins))) && numberp(nth(2, ins))) {
				return errs
			} else {
				return alCons(alCat("invalid mov-ri operand at #", alStr(idx)), errs)
			}
		} else if ((op == 10) || (op == 11) || (op == 12) || (op == 13) || (op == 31) || (op == 32) || (op == 33)) {
			if (alTruthy(xaBeX64ChkRegP(nth(1, ins))) &&
				numberp(nth(2, ins)) &&
				alTruthy(xaBeX64I32Fits(nth(2, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid reg-imm32 operand at #", alStr(idx)), errs)
			}
		} else if ((op == 34) || (op == 35) || (op == 36) || (op == 137)) {
			if (alTruthy(xaBeX64ChkRegP(nth(1, ins))) &&
				numberp(nth(2, ins)) &&
				(nth(2, ins) >= 0) &&
				(nth(2, ins) <= 63)) {
				return errs
			} else {
				return alCons(alCat("invalid shift/rot imm operand at #", alStr(idx)), errs)
			}
		} else if ((op == 15) || (op == 16)) {
			if (alTruthy(xaBeX64ChkRegP(nth(1, ins))) && (!(nth(2, ins) == nil))) {
				return errs
			} else {
				return alCons(alCat("invalid rip load operand at #", alStr(idx)), errs)
			}
		} else if (op == 17) {
			if ((!(nth(1, ins) == nil)) && alTruthy(xaBeX64ChkRegP(nth(2, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid rip store operand at #", alStr(idx)), errs)
			}
		} else if ((op == 18) ||
			(op == 19) ||
			(op == 57) ||
			(op == 58) ||
			(op == 59) ||
			(op == 60) ||
			(op == 61) ||
			(op == 62) ||
			(op == 63) ||
			(op == 64) ||
			(op == 65) ||
			(op == 66) ||
			(op == 67) ||
			(op == 138)) {
			if alTruthy(xaBeX64ChkRegP(nth(1, ins))) {
				return errs
			} else {
				return alCons(alCat("invalid unary/shift reg operand at #", alStr(idx)), errs)
			}
		} else if (op == 20) {
			if (numberp(nth(1, ins)) && alTruthy(xaBeX64I32Fits(nth(1, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid push-i operand at #", alStr(idx)), errs)
			}
		} else if (op == 70) {
			if (alTruthy(xaBeX64ChkRegP(nth(1, ins))) &&
				numberp(nth(2, ins)) &&
				alTruthy(xaBeX64I32Fits(nth(2, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid mov-rgs operand at #", alStr(idx)), errs)
			}
		} else if (op == 71) {
			if (numberp(nth(1, ins)) &&
				alTruthy(xaBeX64I32Fits(nth(1, ins))) &&
				alTruthy(xaBeX64ChkRegP(nth(2, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid mov-gsr operand at #", alStr(idx)), errs)
			}
		} else if (op == 77) {
			if (alTruthy(xaBeX64ChkRegP(nth(1, ins))) &&
				alTruthy(xaBeX64ChkRegP(nth(2, ins))) &&
				numberp(nth(3, ins)) &&
				alTruthy(xaBeX64I32Fits(nth(3, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid imul-rri operand at #", alStr(idx)), errs)
			}
		} else if ((op == 1) ||
			(op == 22) ||
			(op == 23) ||
			(op == 24) ||
			(op == 25) ||
			(op == 26) ||
			(op == 27) ||
			(op == 28) ||
			(op == 29) ||
			(op == 30) ||
			(op == 37) ||
			(op == 56) ||
			(op == 69) ||
			(op == 78) ||
			(op == 79) ||
			(op == 80) ||
			(op == 82) ||
			(op == 83) ||
			(op == 84) ||
			(op == 85) ||
			(op == 86) ||
			(op == 87) ||
			(op == 88) ||
			(op == 89) ||
			(op == 90) ||
			(op == 91) ||
			(op == 92) ||
			(op == 93) ||
			(op == 94) ||
			(op == 99) ||
			(op == 100) ||
			(op == 101) ||
			(op == 102) ||
			(op == 116) ||
			(op == 117) ||
			(op == 118) ||
			(op == 119) ||
			(op == 132) ||
			(op == 133) ||
			(op == 139) ||
			(op == 163) ||
			(op == 152) ||
			(op == 153) ||
			(op == 154) ||
			(op == 156) ||
			(op == 158) ||
			(op == 159) ||
			(op == 160) ||
			(op == 164) ||
			(op == 165) ||
			(op == 166) ||
			(op == 167) ||
			(op == 168) ||
			(op == 169) ||
			(op == 170) ||
			(op == 173)) {
			if (alTruthy(xaBeX64ChkRegP(nth(1, ins))) && alTruthy(xaBeX64ChkRegP(nth(2, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid reg operand at #", alStr(idx)), errs)
			}
		} else if ((op == 155) || (op == 157)) {
			if (alTruthy(xaBeX64ChkRegP(nth(1, ins))) &&
				alTruthy(xaBeX64ChkRegP(nth(2, ins))) &&
				numberp(nth(3, ins)) &&
				(nth(3, ins) >= 0) &&
				(nth(3, ins) <= 255)) {
				return errs
			} else {
				return alCons(alCat("invalid xxi imm8 operand at #", alStr(idx)), errs)
			}
		} else if ((op == 2) ||
			(op == 14) ||
			(op == 38) ||
			(op == 81) ||
			(op == 95) ||
			(op == 97) ||
			(op == 114) ||
			(op == 135) ||
			(op == 143) ||
			(op == 106) ||
			(op == 111) ||
			(op == 121) ||
			(op == 126) ||
			(op == 127) ||
			(op == 134) ||
			(op == 171)) {
			if (alTruthy(xaBeX64ChkRegP(nth(1, ins))) &&
				alTruthy(xaBeX64ChkRegP(nth(2, ins))) &&
				numberp(nth(3, ins))) {
				return errs
			} else {
				return alCons(alCat("invalid mem load operand at #", alStr(idx)), errs)
			}
		} else if ((op == 3) ||
			(op == 39) ||
			(op == 72) ||
			(op == 73) ||
			(op == 74) ||
			(op == 96) ||
			(op == 98) ||
			(op == 115) ||
			(op == 136) ||
			(op == 144) ||
			(op == 107) ||
			(op == 122) ||
			(op == 128) ||
			(op == 151)) {
			if (alTruthy(xaBeX64ChkRegP(nth(1, ins))) &&
				numberp(nth(2, ins)) &&
				alTruthy(xaBeX64ChkRegP(nth(3, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid mem store operand at #", alStr(idx)), errs)
			}
		} else if (op == 140) {
			if (alTruthy(xaBeX64ChkCcP(nth(1, ins))) && alTruthy(xaBeX64ChkRegP(nth(2, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid setcc operand at #", alStr(idx)), errs)
			}
		} else if (op == 141) {
			if alTruthy(xaBeX64ChkRegP(nth(1, ins))) {
				return errs
			} else {
				return alCons(alCat("invalid movzx-rb operand at #", alStr(idx)), errs)
			}
		} else if (op == 142) {
			if (alTruthy(xaBeX64ChkRegP(nth(1, ins))) &&
				numberp(nth(2, ins)) &&
				alTruthy(xaBeX64I32Fits(nth(2, ins))) &&
				numberp(nth(3, ins)) &&
				alTruthy(xaBeX64I32Fits(nth(3, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid mov-mi64 operand at #", alStr(idx)), errs)
			}
		} else if (op == 145) {
			wty := nth(1, ins)
			if (numberp(wty) &&
				((wty == 8) || (wty == 16) || (wty == 32)) &&
				alTruthy(xaBeX64ChkRegP(nth(2, ins))) &&
				alTruthy(xaBeX64ChkRegP(nth(3, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid movsx-rr operand at #", alStr(idx)), errs)
			}
		} else if (op == 148) {
			sc := nth(4, ins)
			dp := nth(5, ins)
			if (!(alTruthy(xaBeX64ChkRegP(nth(1, ins))) &&
				alTruthy(xaBeX64ChkRegP(nth(2, ins))) &&
				alTruthy(xaBeX64ChkRegP(nth(3, ins))))) {
				return alCons(alCat("invalid lea-sib reg at #", alStr(idx)), errs)
			} else if (nth(3, ins) == 4) {
				return alCons(alCat("illegal rsp lea-sib index at #", alStr(idx)), errs)
			} else if (!(numberp(sc) && (sc >= 0) && (sc <= 3) && numberp(dp) && alTruthy(xaBeX64I32Fits(dp)))) {
				return alCons(alCat("invalid lea-sib scale/disp at #", alStr(idx)), errs)
			} else {
				return errs
			}
		} else if (op == 150) {
			if (numberp(nth(1, ins)) &&
				alTruthy(xaBeX64I32Fits(nth(1, ins))) &&
				numberp(nth(2, ins)) &&
				alTruthy(xaBeX64I32Fits(nth(2, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid mov-gsi64 operand at #", alStr(idx)), errs)
			}
		} else if ((op == 40) ||
			(op == 41) ||
			(op == 42) ||
			(op == 43) ||
			(op == 44) ||
			(op == 45) ||
			(op == 120)) {
			idxR := func() any { if ((op == 41) || (op == 43) || (op == 45)) { return nth(2, ins) }; return nth(3, ins) }()
			t4 := alTail(alTail(alTail(alTail(ins))))
			if (!(alTruthy(xaBeX64ChkRegP(nth(1, ins))) &&
				alTruthy(xaBeX64ChkRegP(nth(2, ins))) &&
				alTruthy(xaBeX64ChkRegP(nth(3, ins))))) {
				return alCons(alCat("invalid SIB reg at #", alStr(idx)), errs)
			} else if (idxR == 4) {
				return alCons(alCat("illegal rsp SIB index at #", alStr(idx)), errs)
			} else if (pairp(t4) && (!(numberp(alHead(t4)) && alTruthy(xaBeX64I32Fits(alHead(t4)))))) {
				return alCons(alCat("invalid SIB disp at #", alStr(idx)), errs)
			} else {
				return errs
			}
		} else if ((op == 108) ||
			(op == 109) ||
			(op == 110) ||
			(op == 113) ||
			(op == 123) ||
			(op == 124) ||
			(op == 125) ||
			(op == 129) ||
			(op == 130) ||
			(op == 131) ||
			(op == 161) ||
			(op == 162) ||
			(op == 172) ||
			(op == 174) ||
			(op == 175) ||
			(op == 176)) {
			if (alTruthy(xaBeX64ChkRegP(nth(1, ins))) &&
				alTruthy(xaBeX64ChkRegP(nth(2, ins))) &&
				alTruthy(xaBeX64ChkRegP(nth(3, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid 3-reg AVX operand at #", alStr(idx)), errs)
			}
		} else if (op == 112) {
			if (alTruthy(xaBeX64ChkRegP(nth(1, ins))) &&
				alTruthy(xaBeX64ChkRegP(nth(2, ins))) &&
				numberp(nth(3, ins))) {
				return errs
			} else {
				return alCons(alCat("invalid vextractf128 operand at #", alStr(idx)), errs)
			}
		} else if (op == 76) {
			if (alTruthy(xaBeX64ChkCcP(nth(1, ins))) &&
				alTruthy(xaBeX64ChkRegP(nth(2, ins))) &&
				alTruthy(xaBeX64ChkRegP(nth(3, ins)))) {
				return errs
			} else {
				return alCons(alCat("invalid cmovcc at #", alStr(idx)), errs)
			}
		} else {
			return errs
		}
	}
}

// Detect an instruction addressing `[rbp - k]` (k > 0); used for frameless retry and post-emission frame checks, so
// its store list must stay in sync with `xa-be-x64-ins-rbp-below-p` (incl. SHA-NI `movdqu-mx`, opcode 151).
func xaBeX64ChkNegRbpP(ins any) any {
	if (!pairp(ins)) {
		return nil
	} else {
		__xar_case_k := alHead(ins)
		switch __xar_case_k {
		case 2, 14, 38, 81, 95, 97, 106, 111, 114, 121, 126, 127, 134, 135, 143, 171:
			return (alEqual(nth(2, ins), 5) && numberp(nth(3, ins)) && (nth(3, ins) < 0))
		case 3, 39, 72, 73, 74, 96, 98, 107, 115, 122, 128, 136, 142, 144, 151:
			return (alEqual(nth(1, ins), 5) && numberp(nth(2, ins)) && (nth(2, ins) < 0))
		case 148:
			return (alEqual(nth(2, ins), 5) && numberp(nth(5, ins)) && (nth(5, ins) < 0))
		case 40, 42, 44, 120:
			t4 := alTail(alTail(alTail(alTail(ins))))
			return (alEqual(nth(2, ins), 5) && pairp(t4) && numberp(alHead(t4)) && (alHead(t4) < 0))
		case 41, 43, 45:
			t4 := alTail(alTail(alTail(alTail(ins))))
			return (alEqual(nth(1, ins), 5) && pairp(t4) && numberp(alHead(t4)) && (alHead(t4) < 0))
		default:
			return nil
		}
	}
}

// Scan an emitted IR list for any negative `[rbp - k]` access to trigger 2-pass frameless fallback.
func xaBeX64IrUsesNegRbpP(ir any) any {
	if (ir == nil) {
		return nil
	} else if alTruthy(xaBeX64ChkNegRbpP(alHead(ir))) {
		return true
	} else {
		return xaBeX64IrUsesNegRbpP(alTail(ir))
	}
}

// Single-pass IR scanner verifying per-instruction syntax, stack guard presence, frame prologue,
// push-i GC header, negative rbp usage, and local label definitions/references.
func xaBeX64ChkScanLoop(xs any, idx any, hasGuard any, hasPushRbp any, hasMovRbp any, pushIVal any, usesNegRbp any, definedLbls any, refLbls any, errs any) any {
	if (xs == nil) {
		return []any{hasGuard, hasPushRbp, hasMovRbp, pushIVal, definedLbls, refLbls, errs, usesNegRbp}
	} else {
		ins := alHead(xs)
		op := func() any { if pairp(ins) { return alHead(ins) }; return -1 }()
		e1 := xaBeX64ChkOneInst(ins, idx, errs)
		hg1 := alOr(
			hasGuard,
			func() any {
				return (pairp(alTail(xs)) &&
					pairp(alTail(alTail(xs))) &&
					alEqual(ins, []any{70, 11, 504}) &&
					alEqual(alHead(alTail(xs)), []any{22, 4, 11}) &&
					alEqual(alHead(alTail(alTail(xs))), []any{5, "be", "rt_sb_stack_err"}))
			},
		)
		hpr := alOr(hasPushRbp, func() any { return alEqual(ins, []any{18, 5}) })
		hmr := alOr(hasMovRbp, func() any { return alEqual(ins, []any{1, 5, 4}) })
		unr := alOr(usesNegRbp, func() any { return xaBeX64ChkNegRbpP(ins) })
		piv := func() any { if ((pushIVal == nil) && (op == 20) && pairp(alTail(ins))) { return nth(1, ins) }; return pushIVal }()
		dl1 := func() any { if (op == 0) { return alPut(definedLbls, nth(1, ins), true) }; return definedLbls }()
		rl1 := func() any {
			if ((op == 7) || (op == 8)) {
				return alCons(nth(1, ins), refLbls)
			} else if ((op == 5) || (op == 6)) {
				return alCons(nth(2, ins), refLbls)
			} else {
				return refLbls
			}
		}()
		return xaBeX64ChkScanLoop(alTail(xs), alWrap((idx + 1)), hg1, hpr, hmr, piv, unr, dl1, rl1, e1)
	}
}

// Verify that every numeric local branch target referenced in the IR has a matching label definition.
func xaBeX64ChkLocalRefs(refs any, definedLbls any, errs any) any {
	if (refs == nil) {
		return errs
	} else {
		lbl := alHead(refs)
		if (numberp(lbl) && (!(alHas(definedLbls, lbl)))) {
			return xaBeX64ChkLocalRefs(
				alTail(refs),
				definedLbls,
				alCons(alCat("undefined local numeric label: ", alStr(lbl)), errs),
			)
		} else {
			return xaBeX64ChkLocalRefs(alTail(refs), definedLbls, errs)
		}
	}
}

// Run post-emission structural verification on a compiled x86-64 IR function (entry label,
// stack guard, frameless safety, counted frame header >= n-gc-slots, and resolved local labels).
func xaBeX64CheckIrOpts(x86IrList any, countedP any, nGcSlots any, noguardP any) any {
	if ((x86IrList == nil) ||
		(!pairp(alHead(x86IrList))) ||
		(!(alEqual(alHead(alHead(x86IrList)), 0)))) {
		return alCons(nil, []any{"x86-ir-list must start with (0 fn-lbl)"})
	} else {
		sr := xaBeX64ChkScanLoop(x86IrList, 0, nil, nil, nil, nil, nil, map[any]any{}, nil, nil)
		hasGuard := nth(0, sr)
		hasPush := nth(1, sr)
		hasMov := nth(2, sr)
		pushIVal := nth(3, sr)
		defLbls := nth(4, sr)
		refLbls := nth(5, sr)
		e0 := nth(6, sr)
		usesNegRbp := nth(7, sr)
		e1 := func() any { if (alTruthy(noguardP) || alTruthy(hasGuard)) { return e0 }; return alCons("missing entry stack guard (gs:[504])", e0) }()
		e1b := func() any { if (alTruthy(usesNegRbp) && (!(alTruthy(hasPush) && alTruthy(hasMov)))) { return alCons("frameless function accesses negative [rbp-k] frame offset", e1) }; return e1 }()
		e2 := func() any {
			if alTruthy(countedP) {
				if (!(alTruthy(hasPush) && alTruthy(hasMov))) {
					return alCons("counted frame missing push rbp; mov rbp, rsp", e1b)
				} else if ((pushIVal == nil) || (pushIVal < nGcSlots)) {
					return alCons("counted frame push-i header smaller than n-gc-slots", e1b)
				} else {
					return e1b
				}
			} else {
				return e1b
			}
		}()
		e3 := xaBeX64ChkLocalRefs(refLbls, defLbls, e2)
		finalErrs := reverse(e3)
		return alCons((finalErrs == nil), finalErrs)
	}
}

// Value of the first push-i of a function's IR (its counted-frame header), or nil. At -O2 a header below n-gc-slots
// is the xa-gcd-run prologue (running or floor count); the checker then only requires it to cover the saved roots.
func xaBeX64IrFirstPushi(xs any) any {
	if (xs == nil) {
		return nil
	} else if (alHead(alHead(xs)) == 20) {
		return nth(1, alHead(xs))
	} else {
		return xaBeX64IrFirstPushi(alTail(xs))
	}
}

// Run post-emission x86-64 IR verification with stack guard enforcement enabled.
func xaBeX64CheckIr(x86IrList any, countedP any, nGcSlots any) any {
	return xaBeX64CheckIrOpts(x86IrList, countedP, nGcSlots, nil)
}

// Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list.
func xaBeX64PeepAlGet(k any, al any) any {
	if (al == nil) {
		return nil
	} else if (alHead(alHead(al)) == k) {
		return alTail(alHead(al))
	} else {
		return xaBeX64PeepAlGet(k, alTail(al))
	}
}

// Return true if GPR `r` appears as destination or source in register-copy alist `al`.
func xaBeX64PeepAlHasCopyP(r any, al any) any {
	if (al == nil) {
		return nil
	} else if ((alHead(alHead(al)) == r) || (alTail(alHead(al)) == r)) {
		return true
	} else {
		return xaBeX64PeepAlHasCopyP(r, alTail(al))
	}
}

// Tail-recursively filter register-copy cache entries involving GPR `r`.
func xaBeX64PeepAlDelCopyLoop(r any, al any, acc any) any {
	if (al == nil) {
		return acc
	} else {
		p := alHead(al)
		if ((alHead(p) == r) || (alTail(p) == r)) {
			return xaBeX64PeepAlDelCopyLoop(r, alTail(al), acc)
		} else {
			return xaBeX64PeepAlDelCopyLoop(r, alTail(al), alCons(p, acc))
		}
	}
}

// Remove all register-copy cache entries involving GPR `r` (zero-alloc when absent).
func xaBeX64PeepAlDelCopy(r any, al any, acc any) any {
	if ((acc == nil) && (!(alTruthy(xaBeX64PeepAlHasCopyP(r, al))))) {
		return al
	} else {
		return xaBeX64PeepAlDelCopyLoop(r, al, acc)
	}
}

// Return true if GPR `r` appears as result or input in cached `and`-mask alist `al`.
func xaBeX64PeepAlHasAndP(r any, al any) any {
	if (al == nil) {
		return nil
	} else if ((alHead(alHead(al)) == r) || (alHead(alTail(alHead(al))) == r)) {
		return true
	} else {
		return xaBeX64PeepAlHasAndP(r, alTail(al))
	}
}

// Tail-recursively filter cached `and`-mask facts involving GPR `r`.
func xaBeX64PeepAlDelAndLoop(r any, al any, acc any) any {
	if (al == nil) {
		return acc
	} else {
		p := alHead(al)
		if ((alHead(p) == r) || (alHead(alTail(p)) == r)) {
			return xaBeX64PeepAlDelAndLoop(r, alTail(al), acc)
		} else {
			return xaBeX64PeepAlDelAndLoop(r, alTail(al), alCons(p, acc))
		}
	}
}

// Remove all cached `and`-mask facts involving GPR `r` (zero-alloc when absent).
func xaBeX64PeepAlDelAnd(r any, al any, acc any) any {
	if ((acc == nil) && (!(alTruthy(xaBeX64PeepAlHasAndP(r, al))))) {
		return al
	} else {
		return xaBeX64PeepAlDelAndLoop(r, al, acc)
	}
}

// Return true if any stack-slot cache entry currently maps to GPR `r`.
func xaBeX64PeepAlHasSlotRegP(r any, al any) any {
	if (al == nil) {
		return nil
	} else if (alTail(alHead(al)) == r) {
		return true
	} else {
		return xaBeX64PeepAlHasSlotRegP(r, alTail(al))
	}
}

// Tail-recursively filter stack-slot cache entries whose cached value resides in GPR `r`.
func xaBeX64PeepAlDelSlotRegLoop(r any, al any, acc any) any {
	if (al == nil) {
		return acc
	} else {
		p := alHead(al)
		if (alTail(p) == r) {
			return xaBeX64PeepAlDelSlotRegLoop(r, alTail(al), acc)
		} else {
			return xaBeX64PeepAlDelSlotRegLoop(r, alTail(al), alCons(p, acc))
		}
	}
}

// Invalidate stack-slot cache entries whose cached value resides in GPR `r` (zero-alloc when absent).
func xaBeX64PeepAlDelSlotReg(r any, al any, acc any) any {
	if ((acc == nil) && (!(alTruthy(xaBeX64PeepAlHasSlotRegP(r, al))))) {
		return al
	} else {
		return xaBeX64PeepAlDelSlotRegLoop(r, al, acc)
	}
}

// Return true if frame offset `off` is present in stack-slot cache `al`.
func xaBeX64PeepAlHasSlotOffP(off any, al any) any {
	if (al == nil) {
		return nil
	} else if (alHead(alHead(al)) == off) {
		return true
	} else {
		return xaBeX64PeepAlHasSlotOffP(off, alTail(al))
	}
}

// Tail-recursively filter the stack-slot cache entry for frame offset `off`.
func xaBeX64PeepAlDelSlotOffLoop(off any, al any, acc any) any {
	if (al == nil) {
		return acc
	} else {
		p := alHead(al)
		if (alHead(p) == off) {
			return xaBeX64PeepAlDelSlotOffLoop(off, alTail(al), acc)
		} else {
			return xaBeX64PeepAlDelSlotOffLoop(off, alTail(al), alCons(p, acc))
		}
	}
}

// Invalidate the stack-slot cache entry for frame offset `off` (zero-alloc when absent).
func xaBeX64PeepAlDelSlotOff(off any, al any, acc any) any {
	if ((acc == nil) && (!(alTruthy(xaBeX64PeepAlHasSlotOffP(off, al))))) {
		return al
	} else {
		return xaBeX64PeepAlDelSlotOffLoop(off, al, acc)
	}
}

// Invalidate cached stack-slot entries whose `[k, k+w)` byte range overlaps `[off, off+w)`.
func xaBeX64PeepAlDelSlotOverlap(off any, w any, al any, acc any) any {
	if (al == nil) {
		return acc
	} else {
		p := alHead(al)
		k := alHead(p)
		if ((alWrap((k + w)) > off) && (k < alWrap((off + w)))) {
			return xaBeX64PeepAlDelSlotOverlap(off, w, alTail(al), acc)
		} else {
			return xaBeX64PeepAlDelSlotOverlap(off, w, alTail(al), alCons(p, acc))
		}
	}
}

// Drops leading local labels that no jump references (fallthrough-only block entries) from an IR suffix
// (`ref-m` is the `(referenced-labels . flag-users)` pair of `xa-be-x64-peep-label-info`).
func xaBeX64PeepSkipUnrefLbls(xs any, refM any) any {
	if (pairp(xs) &&
		(alHead(alHead(xs)) == 0) &&
		alTruthy(xaBeX64PeepLocalLblP(nth(1, alHead(xs)))) &&
		(!(alHas(alHead(refM), nth(1, alHead(xs)))))) {
		return xaBeX64PeepSkipUnrefLbls(alTail(xs), refM)
	} else {
		return xs
	}
}

// Return true if `lbl` is a function-local label (numeric ID or `.L`-prefixed string).
func xaBeX64PeepLocalLblP(lbl any) any {
	return (numberp(lbl) ||
		(stringp(lbl) && (alLen(lbl) >= 2) && (alAt(lbl, 0) == 46) && (alAt(lbl, 1) == 76)))
}

// Single-pass IR label scan collecting referenced labels (`ref-m`), flag-discarding label entries (`flag-m`),
// backward/indirect targets (`back-m`), and uniform jump-predecessor store/copy invariants (`pre-slot-m`/`pre-copy-m`)
// so cold-stub merges can still prove `[rbp+off]==reg` or `d==s` across all incoming edges.
func xaBeX64PeepLabelInfoR2(xs any, refM any, flagM any, seen any, backM any, preSlotM any, preCopyM any, prevIns any) any {
	if (xs == nil) {
		return []any{refM, flagM, backM, preSlotM, preCopyM}
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 0:
			l := nth(1, ins)
			return xaBeX64PeepLabelInfoR2(
				alTail(xs),
				refM,
				func() any { if alTruthy(xaBeX64PeepFlagsDeadNextP(alTail(xs), nil, 8)) { return alPut(flagM, l, true) }; return flagM }(),
				alPut(seen, l, true),
				backM,
				preSlotM,
				preCopyM,
				nil,
			)
		case 51:
			return xaBeX64PeepLabelInfoR2(alTail(xs), refM, flagM, seen, backM, preSlotM, preCopyM, prevIns)
		case 5, 6:
			l := nth(2, ins)
			return xaBeX64PeepLabelInfoR2(
				alTail(xs),
				func() any { if alHas(refM, l) { return refM }; return alPut(refM, l, true) }(),
				flagM,
				seen,
				func() any { if alHas(seen, l) { return alPut(backM, l, true) }; return backM }(),
				alPut(preSlotM, l, alSym("bad")),
				alPut(preCopyM, l, alSym("bad")),
				nil,
			)
		case 7, 8:
			l := nth(1, ins)
			ps := func() any {
				if (pairp(prevIns) &&
					(alHead(prevIns) == 3) &&
					(nth(1, prevIns) == 5) &&
					(nth(2, prevIns) < 0) &&
					(!(nth(3, prevIns) == 5))) {
					return alCons(nth(2, prevIns), nth(3, prevIns))
				} else {
					return nil
				}
			}()
			psm1 := func() any {
				if (ps == nil) {
					return alPut(preSlotM, l, alSym("bad"))
				} else if (!(alHas(preSlotM, l))) {
					return alPut(preSlotM, l, ps)
				} else if alEqual(alGet(preSlotM, l), ps) {
					return preSlotM
				} else {
					return alPut(preSlotM, l, alSym("bad"))
				}
			}()
			pc := func() any {
				if (pairp(prevIns) &&
					(alHead(prevIns) == 1) &&
					alTruthy(func() any {
						d := nth(1, prevIns)
						s := nth(2, prevIns)
						return ((!(d == s)) && (!(d == 4)) && (!(d == 5)) && (!(s == 4)) && (!(s == 5)))
					}())) {
					return alCons(nth(1, prevIns), nth(2, prevIns))
				} else {
					return nil
				}
			}()
			pcm1 := func() any {
				if (pc == nil) {
					return alPut(preCopyM, l, alSym("bad"))
				} else if (!(alHas(preCopyM, l))) {
					return alPut(preCopyM, l, pc)
				} else if alEqual(alGet(preCopyM, l), pc) {
					return preCopyM
				} else {
					return alPut(preCopyM, l, alSym("bad"))
				}
			}()
			return xaBeX64PeepLabelInfoR2(
				alTail(xs),
				func() any { if alHas(refM, l) { return refM }; return alPut(refM, l, true) }(),
				flagM,
				seen,
				func() any { if alHas(seen, l) { return alPut(backM, l, true) }; return backM }(),
				psm1,
				pcm1,
				nil,
			)
		case 15, 16:
			l := nth(2, ins)
			return xaBeX64PeepLabelInfoR2(
				alTail(xs),
				func() any { if alHas(refM, l) { return refM }; return alPut(refM, l, true) }(),
				flagM,
				seen,
				alPut(backM, l, true),
				alPut(preSlotM, l, alSym("bad")),
				alPut(preCopyM, l, alSym("bad")),
				nil,
			)
		case 17, 47:
			l := nth(1, ins)
			return xaBeX64PeepLabelInfoR2(
				alTail(xs),
				func() any { if alHas(refM, l) { return refM }; return alPut(refM, l, true) }(),
				flagM,
				seen,
				alPut(backM, l, true),
				alPut(preSlotM, l, alSym("bad")),
				alPut(preCopyM, l, alSym("bad")),
				nil,
			)
		default:
			return xaBeX64PeepLabelInfoR2(alTail(xs), refM, flagM, seen, backM, preSlotM, preCopyM, ins)
		}
	}
}

// Single-pass IR label scan collecting referenced labels, flag-discarding label entries, and backward/indirect
// targets (`back-m`), returning `(list ref-m flag-m back-m)` so forward-only labels can safely intersect `copy-m`.
func xaBeX64PeepLabelInfoEx(xs any, refM any, flagM any, seen any, backM any) any {
	r := xaBeX64PeepLabelInfoR2(xs, refM, flagM, seen, backM, map[any]any{}, map[any]any{}, nil)
	return []any{nth(0, r), nth(1, r), nth(2, r)}
}

// Collect referenced labels and independently prove which label entries discard incoming flags.
func xaBeX64PeepLabelInfo(xs any, refM any, flagM any) any {
	r := xaBeX64PeepLabelInfoEx(xs, refM, flagM, map[any]any{}, map[any]any{})
	return alCons(nth(0, r), nth(1, r))
}

// Follow copy-m chains (max 4 hops) to find the canonical GPR holding the same value as r.
func xaBeX64PeepCopyRoot(r any, copyM any, fuel any) any {
	if ((copyM == nil) || (fuel <= 0)) {
		return r
	} else {
		hit := xaBeX64PeepAlGet(r, copyM)
		if (hit == nil) {
			return r
		} else {
			return xaBeX64PeepCopyRoot(hit, copyM, alWrap((fuel - 1)))
		}
	}
}

// Substitute READ-ONLY GPR source operands of `ins` using `copy-m` so redundant copies become dead.
// Never substitutes into destination/RMW operands, never places rsp/r12 in a SIB index, never substitutes rbp
// (copy-m excludes rsp/rbp), and never rewrites `mov-ripr` to source r11 (far JIT invariant).
func xaBeX64PeepSubstIns(ins any, copyM any) any {
	if (copyM == nil) {
		return ins
	} else {
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 1:
			d := nth(1, ins)
			s := nth(2, ins)
			s1 := xaBeX64PeepCopyRoot(s, copyM, 4)
			if (s1 == s) {
				return ins
			} else {
				return []any{1, d, s1}
			}
		case 10, 13:
			r := nth(1, ins)
			r1 := xaBeX64PeepCopyRoot(r, copyM, 4)
			if (r1 == r) {
				return ins
			} else {
				return []any{op, r1, nth(2, ins)}
			}
		case 22, 28:
			a := nth(1, ins)
			b := nth(2, ins)
			a1 := xaBeX64PeepCopyRoot(a, copyM, 4)
			b1 := xaBeX64PeepCopyRoot(b, copyM, 4)
			if ((a1 == a) && (b1 == b)) {
				return ins
			} else {
				return []any{op, a1, b1}
			}
		case 2, 14, 38, 135, 143:
			b := nth(2, ins)
			b1 := func() any { if (b == 5) { return 5 }; return xaBeX64PeepCopyRoot(b, copyM, 4) }()
			if (b1 == b) {
				return ins
			} else {
				return []any{op, nth(1, ins), b1, nth(3, ins)}
			}
		case 3, 39, 136, 144:
			b := nth(1, ins)
			v := nth(3, ins)
			b1 := func() any { if (b == 5) { return 5 }; return xaBeX64PeepCopyRoot(b, copyM, 4) }()
			v1 := xaBeX64PeepCopyRoot(v, copyM, 4)
			if ((b1 == b) && (v1 == v)) {
				return ins
			} else {
				return []any{op, b1, nth(2, ins), v1}
			}
		case 148:
			b := nth(2, ins)
			idx := nth(3, ins)
			b1 := func() any { if (b == 5) { return 5 }; return xaBeX64PeepCopyRoot(b, copyM, 4) }()
			i0 := xaBeX64PeepCopyRoot(idx, copyM, 4)
			i1 := func() any { if ((i0 & 7) == 4) { return idx }; return i0 }()
			if ((b1 == b) && (i1 == idx)) {
				return ins
			} else {
				return []any{148, nth(1, ins), b1, i1, nth(4, ins), nth(5, ins)}
			}
		case 40, 42, 44, 120:
			b := nth(2, ins)
			idx := nth(3, ins)
			b1 := func() any { if (b == 5) { return 5 }; return xaBeX64PeepCopyRoot(b, copyM, 4) }()
			i0 := xaBeX64PeepCopyRoot(idx, copyM, 4)
			i1 := func() any { if ((i0 & 7) == 4) { return idx }; return i0 }()
			if ((b1 == b) && (i1 == idx)) {
				return ins
			} else {
				t4 := alTail(alTail(alTail(alTail(ins))))
				if pairp(t4) {
					return []any{op, nth(1, ins), b1, i1, alHead(t4)}
				} else {
					return []any{op, nth(1, ins), b1, i1}
				}
			}
		case 41, 43, 45:
			b := nth(1, ins)
			idx := nth(2, ins)
			v := nth(3, ins)
			b1 := func() any { if (b == 5) { return 5 }; return xaBeX64PeepCopyRoot(b, copyM, 4) }()
			i0 := xaBeX64PeepCopyRoot(idx, copyM, 4)
			i1 := func() any { if ((i0 & 7) == 4) { return idx }; return i0 }()
			v1 := xaBeX64PeepCopyRoot(v, copyM, 4)
			if ((b1 == b) && (i1 == idx) && (v1 == v)) {
				return ins
			} else {
				t4 := alTail(alTail(alTail(alTail(ins))))
				if pairp(t4) {
					return []any{op, b1, i1, v1, alHead(t4)}
				} else {
					return []any{op, b1, i1, v1}
				}
			}
		case 23, 24, 25, 26, 27, 37, 56, 69, 78, 79, 92, 139:
			d := nth(1, ins)
			s := nth(2, ins)
			if ((op == 27) && (d == s)) {
				return ins
			} else {
				s1 := xaBeX64PeepCopyRoot(s, copyM, 4)
				if (s1 == s) {
					return ins
				} else {
					return []any{op, d, s1}
				}
			}
		case 77:
			s := nth(2, ins)
			s1 := xaBeX64PeepCopyRoot(s, copyM, 4)
			if (s1 == s) {
				return ins
			} else {
				return []any{77, nth(1, ins), s1, nth(3, ins)}
			}
		case 76:
			s := nth(3, ins)
			s1 := xaBeX64PeepCopyRoot(s, copyM, 4)
			if (s1 == s) {
				return ins
			} else {
				return []any{76, nth(1, ins), nth(2, ins), s1}
			}
		case 145:
			s := nth(3, ins)
			s1 := xaBeX64PeepCopyRoot(s, copyM, 4)
			if (s1 == s) {
				return ins
			} else {
				return []any{145, nth(1, ins), nth(2, ins), s1}
			}
		case 71:
			v := nth(2, ins)
			v1 := xaBeX64PeepCopyRoot(v, copyM, 4)
			if (v1 == v) {
				return ins
			} else {
				return []any{71, nth(1, ins), v1}
			}
		case 17:
			v := nth(2, ins)
			v0 := xaBeX64PeepCopyRoot(v, copyM, 4)
			v1 := func() any { if (v0 == 11) { return v }; return v0 }()
			if (v1 == v) {
				return ins
			} else {
				return []any{17, nth(1, ins), v1}
			}
		default:
			return ins
		}
	}
}

// Preserve non-logic `last-flags` (`cmp-ri`/`cmp-rr`/`test-ri`/`test-rr`) across flag-free defs that do not modify
// any compared register; `'logic` is invalidated to preserve existing `test`-after-`mov` expectations.
func xaBeX64PeepFlagsOnDef(lastFlags any, d any) any {
	if ((lastFlags == nil) || alEq(alHead(lastFlags), alSym("logic"))) {
		return nil
	} else {
		tag := alHead(lastFlags)
		if (alEq(tag, alSym("cmp-ri")) || alEq(tag, alSym("test-ri"))) {
			if (nth(1, lastFlags) == d) {
				return nil
			} else {
				return lastFlags
			}
		} else if (alEq(tag, alSym("cmp-rr")) || alEq(tag, alSym("test-rr"))) {
			if ((nth(1, lastFlags) == d) || (nth(2, lastFlags) == d)) {
				return nil
			} else {
				return lastFlags
			}
		} else {
			return nil
		}
	}
}

// Recognize complete arithmetic flag overwrites and AIR ABI calls/returns/indirect tailcalls, which pass no flags.
// Return true if `op` overwrites RFLAGS without reading it (O(1) jump-table dispatch).
func xaBeX64PeepFlagSinkP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 9, 10, 11, 12, 13, 21, 22, 23, 24, 25, 26, 27, 28, 31, 32, 33, 59, 60, 69, 91, 163:
		return true
	default:
		return nil
	}
}

// Allow straight-line copies and address calculations between a zero and its flag overwrite.
func xaBeX64PeepFlagTranspP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 0, 1, 2, 3, 4, 14, 15, 16, 17, 18, 19, 20, 38, 39, 40, 41, 42, 43, 44, 45, 51, 56, 70, 71, 79, 80, 81, 92, 93, 94, 95, 96, 97, 98, 114, 115, 120, 135, 136, 141, 142, 143, 144, 145, 148, 150, 151, 152:
		return true
	default:
		return nil
	}
}

// Look through a bounded run of transparent instructions or to a separately proven jump target or non-local tailcall.
func xaBeX64PeepFlagsDeadNextP(rest any, flagM any, fuel any) any {
	if ((rest == nil) || (fuel <= 0)) {
		return nil
	} else {
		ins := alHead(rest)
		op := alHead(ins)
		if alTruthy(xaBeX64PeepFlagSinkP(op)) {
			return (!alTruthy(xaPeepNopP(ins)))
		} else if ((op == 7) || (op == 8)) {
			tgt := nth(1, ins)
			return ((!alTruthy(xaBeX64PeepLocalLblP(tgt))) || ((!(flagM == nil)) && alHas(flagM, tgt)))
		} else if alTruthy(xaBeX64PeepFlagTranspP(op)) {
			return xaBeX64PeepFlagsDeadNextP(alTail(rest), flagM, alWrap((fuel - 1)))
		} else {
			return nil
		}
	}
}

// Check whether target-lbl appears among consecutive leading labels or align16 NOPs of xs.
func xaBeX64PeepLeadingLblP(xs any, targetLbl any) any {
	if (xs == nil) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (op == 0) {
			if alEqual(nth(1, ins), targetLbl) {
				return true
			} else {
				return xaBeX64PeepLeadingLblP(alTail(xs), targetLbl)
			}
		} else if (op == 51) {
			return xaBeX64PeepLeadingLblP(alTail(xs), targetLbl)
		} else {
			return nil
		}
	}
}

// Strictly check whether ins1 unconditionally overwrites GPR d without reading d.
func xaBeX64PeepOverwritesGprP(ins1 any, d any) any {
	op1 := alHead(ins1)
	if (op1 == 1) {
		return ((nth(1, ins1) == d) && (!(nth(2, ins1) == d)))
	} else if (op1 == 4) {
		return (nth(1, ins1) == d)
	} else if (op1 == 2) {
		return ((nth(1, ins1) == d) && (!(nth(2, ins1) == d)))
	} else if (op1 == 14) {
		return ((nth(1, ins1) == d) && (!(nth(2, ins1) == d)))
	} else if ((op1 == 27) || (op1 == 163)) {
		return ((nth(1, ins1) == d) && (nth(2, ins1) == d))
	} else {
		return nil
	}
}

// Clean up fallthrough jmp/jcc or jcc-over-jmp at the tail of acc immediately before label lbl.
func xaBeX64PeepTrimAccLbl(acc any, lbl any) any {
	if (acc == nil) {
		return acc
	} else {
		p0 := alHead(acc)
		op0 := alHead(p0)
		if ((op0 == 7) && alEqual(nth(1, p0), lbl)) {
			return xaBeX64PeepTrimAccLbl(alTail(acc), lbl)
		} else if ((op0 == 5) && alEqual(nth(2, p0), lbl)) {
			return xaBeX64PeepTrimAccLbl(alTail(acc), lbl)
		} else if ((op0 == 7) &&
			pairp(alTail(acc)) &&
			(alHead(alHead(alTail(acc))) == 5) &&
			alEqual(nth(2, alHead(alTail(acc))), lbl) &&
			alTruthy(xaBeX64PeepLocalLblP(nth(1, p0)))) {
			return alCons([]any{5, xaBeX64InvertCc(nth(1, alHead(alTail(acc)))), nth(1, p0)}, alTail(alTail(acc)))
		} else {
			return acc
		}
	}
}

// Return true if `op` defines a single destination GPR in operand slot 1 (O(1) jump-table dispatch).
func xaBeX64PeepSingleGprDefP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 1, 2, 4, 11, 12, 14, 15, 16, 23, 24, 25, 26, 27, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 40, 42, 44, 56, 57, 58, 61, 62, 67, 69, 70, 77, 78, 80, 84, 93, 120, 132, 135, 137, 138, 139, 141, 143, 148:
		return true
	default:
		return nil
	}
}

// Return true if an x86-64 IR opcode is a bitwise logic op (`and`/`or`/`xor` reg or imm) that sets ZF/SF on its result.
func xaBeX64PeepLogicOpP(op any) any {
	return ((op == 25) || (op == 26) || (op == 27) || (op == 31) || (op == 32) || (op == 33))
}

// Return true if an x86-64 IR opcode is an `add`/`sub` reg or imm op that sets flags on its result.
func xaBeX64PeepAddsubOpP(op any) any {
	return ((op == 11) || (op == 12) || (op == 23) || (op == 24))
}

// Fold `(14 r base disp)` + load OR scale-0 `lea-sib` consuming `r` and overwriting `r`.
func xaBeX64PeepFoldLeaLoad(ins any, ins1 any) any {
	r := nth(1, ins)
	base := nth(2, ins)
	disp := nth(3, ins)
	op1 := alHead(ins1)
	if (((op1 == 40) || (op1 == 42) || (op1 == 44) || (op1 == 120)) &&
		(nth(1, ins1) == r) &&
		(nth(2, ins1) == r) &&
		(!(nth(3, ins1) == r)) &&
		alTruthy(xaBeX64SibRegsOkP(base, nth(3, ins1)))) {
		t4 := alTail(alTail(alTail(alTail(ins1))))
		disp2 := func() any { if pairp(t4) { return alHead(t4) }; return 0 }()
		sum := (disp + disp2)
		if (alTruthy(xaBeX64I32Fits(sum)) && (!((base == 5) && (sum < 0)))) {
			if (sum == 0) {
				return []any{op1, r, base, nth(3, ins1)}
			} else {
				return []any{op1, r, base, nth(3, ins1), sum}
			}
		} else {
			return nil
		}
	} else if (((op1 == 2) || (op1 == 38) || (op1 == 135) || (op1 == 143)) &&
		(nth(1, ins1) == r) &&
		(nth(2, ins1) == r)) {
		sum := (disp + nth(3, ins1))
		if (alTruthy(xaBeX64I32Fits(sum)) && (!((base == 5) && (sum < 0)))) {
			return []any{op1, r, base, sum}
		} else {
			return nil
		}
	} else if ((op1 == 148) && (nth(1, ins1) == r) && (nth(4, ins1) == 0)) {
		b2 := nth(2, ins1)
		i2 := nth(3, ins1)
		sum := (disp + nth(5, ins1))
		if (!alTruthy(xaBeX64I32Fits(sum))) {
			return nil
		} else if ((i2 == r) &&
			(!(b2 == r)) &&
			(!((base & 7) == 4)) &&
			(!(((b2 == 5) || (base == 5)) && (sum < 0)))) {
			return []any{148, r, b2, base, 0, sum}
		} else if ((b2 == r) &&
			(!(i2 == r)) &&
			(!((i2 & 7) == 4)) &&
			(!(((base == 5) || (i2 == 5)) && (sum < 0)))) {
			return []any{148, r, base, i2, 0, sum}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Retarget an address calculation copied back to its base when the next instruction kills the temporary.
func xaBeX64PeepFoldLeaCopy(ins any, rest any) any {
	mv := alHead(rest)
	tmp := nth(1, ins)
	base := nth(2, ins)
	if ((alHead(mv) == 1) &&
		(nth(1, mv) == base) &&
		(nth(2, mv) == tmp) &&
		(!(base == tmp)) &&
		(!((base == 4) || (base == 5) || (tmp == 4) || (tmp == 5))) &&
		pairp(alTail(rest))) {
		kill := alHead(alTail(rest))
		kOp := alHead(kill)
		if (((kOp == 1) || (kOp == 4) || (kOp == 14)) &&
			(nth(1, kill) == tmp) &&
			((kOp == 4) || (!(nth(2, kill) == tmp)))) {
			return []any{14, base, base, nth(3, ins)}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Intersect two alists keyed by integer, keeping only exact `(k . v)` pairs equal in both (`copy-m`/`slot-m`/`const-m`).
func xaBeX64PeepAlIsect(a1 any, a2 any, acc any) any {
	if ((a1 == nil) || (a2 == nil)) {
		return acc
	} else {
		p := alHead(a1)
		hit := xaBeX64PeepAlGet(alHead(p), a2)
		if ((!(hit == nil)) && alEqual(hit, alTail(p))) {
			return xaBeX64PeepAlIsect(alTail(a1), a2, alCons(p, acc))
		} else {
			return xaBeX64PeepAlIsect(alTail(a1), a2, acc)
		}
	}
}

// Intersect two `copy-m` alists, keeping only exact `(dst . src)` register equalities present in both.
func xaBeX64PeepCopyIsect(cm1 any, cm2 any, acc any) any {
	return xaBeX64PeepAlIsect(cm1, cm2, acc)
}

// Extract the back-edge map from `cfg-m` (either a bare map/nil or a `#(back-m pre-slot-m pre-copy-m ref0)` vector).
func xaBeX64PeepCfgBm(cfg any) any {
	if vecp(cfg) {
		return alVecRef(cfg, 0)
	} else {
		return cfg
	}
}

// Record `(list copy-m slot-m const-m)` along a forward local edge to `tgt` into `edge-cm` (intersecting on join).
func xaBeX64PeepRecordEdgeEx(tgt any, copyM any, slotM any, constM any, backM any, edgeCm any) any {
	bm := xaBeX64PeepCfgBm(backM)
	if ((bm == nil) || (!alTruthy(xaBeX64PeepLocalLblP(tgt))) || alHas(bm, tgt)) {
		return edgeCm
	} else if alHas(edgeCm, tgt) {
		prev := alGet(edgeCm, tgt)
		return alPut(edgeCm, tgt, []any{
			xaBeX64PeepAlIsect(nth(0, prev), copyM, nil),
			xaBeX64PeepAlIsect(nth(1, prev), slotM, nil),
			xaBeX64PeepAlIsect(nth(2, prev), constM, nil),
		})
	} else {
		return alPut(edgeCm, tgt, []any{copyM, slotM, constM})
	}
}

// Backwards-compatible forward-edge recorder carrying `copy-m` only.
func xaBeX64PeepRecordEdge(tgt any, copyM any, backM any, edgeCm any) any {
	return xaBeX64PeepRecordEdgeEx(tgt, copyM, nil, nil, backM, edgeCm)
}

// Return true if key `r` is bound in constant-reg alist `al`.
func xaBeX64PeepAlHasConstP(r any, al any) any {
	if (al == nil) {
		return nil
	} else if (alHead(alHead(al)) == r) {
		return true
	} else {
		return xaBeX64PeepAlHasConstP(r, alTail(al))
	}
}

// Tail-recursively filter constant-reg binding `r` from `const-m`.
func xaBeX64PeepAlDelConstLoop(r any, al any, acc any) any {
	if (al == nil) {
		return acc
	} else {
		p := alHead(al)
		if (alHead(p) == r) {
			return xaBeX64PeepAlDelConstLoop(r, alTail(al), acc)
		} else {
			return xaBeX64PeepAlDelConstLoop(r, alTail(al), alCons(p, acc))
		}
	}
}

// Remove any constant-reg binding for `r` from `const-m` (zero-alloc when absent).
func xaBeX64PeepAlDelConst(r any, al any, acc any) any {
	if ((acc == nil) && (!(alTruthy(xaBeX64PeepAlHasConstP(r, al))))) {
		return al
	} else {
		return xaBeX64PeepAlDelConstLoop(r, al, acc)
	}
}

// Return true for single-value AIR runtime helpers guaranteed to return with `gs:[224] == 0`.
func xaBeX64PeepRtSvP(lbl any) any {
	return alAnd(
		stringp(lbl),
		func() any {
			return alAnd(
				(alLen(lbl) >= 6),
				func() any {
					return alAnd(
						(alAt(lbl, 0) == 114),
						func() any {
							return alAnd(
								(alAt(lbl, 1) == 116),
								func() any {
									return alAnd(
										(alAt(lbl, 2) == 95),
										func() any {
											return func() any {
												__xar_case_k := alAt(lbl, 3)
												switch __xar_case_k {
												case 97:
													return alEqual(lbl, "rt_add2")
												case 98:
													return (alEqual(lbl, "rt_b_vec_ref") ||
														alEqual(lbl, "rt_b_at") ||
														alEqual(lbl, "rt_b_cons") ||
														alEqual(lbl, "rt_b_equal") ||
														alEqual(lbl, "rt_b_bytes_skip_ws") ||
														alEqual(lbl, "rt_b_bytes_scan_atom") ||
														alEqual(lbl, "rt_b_bytes_find_byte") ||
														alEqual(lbl, "rt_b_map_get") ||
														alEqual(lbl, "rt_b_map_put") ||
														alEqual(lbl, "rt_b_reverse") ||
														alEqual(lbl, "rt_b_substring"))
												case 99:
													return alEqual(lbl, "rt_cmp")
												case 100:
													return alEqual(lbl, "rt_div2")
												case 101:
													return alEqual(lbl, "rt_equal_bool")
												case 102:
													return alEqual(lbl, "rt_fbip_reverse")
												case 109:
													return (alEqual(lbl, "rt_mul2") || alEqual(lbl, "rt_mod2"))
												case 110:
													return alEqual(lbl, "rt_neg")
												case 115:
													return (alEqual(lbl, "rt_sub2") ||
														alEqual(lbl, "rt_str_append2") ||
														alEqual(lbl, "rt_str_range_to_sym") ||
														alEqual(lbl, "rt_str_range_to_str"))
												default:
													return nil
												}
											}()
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

// Fold `(148 r base idx sc disp)` (`lea-sib`) + following load `(2/38/135 r r disp2)` into one direct SIB load.
func xaBeX64PeepFoldLeasibLoad(ins any, ins1 any) any {
	r := nth(1, ins)
	base := nth(2, ins)
	idx := nth(3, ins)
	sc := nth(4, ins)
	disp := nth(5, ins)
	op1 := alHead(ins1)
	sop := func() any {
		if ((op1 == 2) && (sc == 3)) {
			return 44
		} else if ((op1 == 135) && (sc == 2)) {
			return 42
		} else if ((op1 == 38) && (sc == 0)) {
			return 40
		} else {
			return 0
		}
	}()
	if ((!(sop == 0)) &&
		(nth(1, ins1) == r) &&
		(nth(2, ins1) == r) &&
		alTruthy(xaBeX64SibRegsOkP(base, idx))) {
		sum := (disp + nth(3, ins1))
		if (alTruthy(xaBeX64I32Fits(sum)) && (!(((base == 5) || (idx == 5)) && (sum < 0)))) {
			if (sum == 0) {
				return []any{sop, r, base, idx}
			} else {
				return []any{sop, r, base, idx, sum}
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Forward streaming x86-64 peephole with constant-reg propagation (`const-m`), copy propagation (including
// exact intersection across forward-only local CFG edges via `back-m`/`edge-cm`), redundant cmp/test/mov/reload/store
// elimination, 3-op mov+add/lea+add -> lea/lea-sib, lea-sib+load -> SIB load, lea-rip+mov-rm -> mov-rrip, and branch cleanup.
func xaBeX64PeepRunEx(xs any, refM any, safeSlotMin any, hasJtblP any, copyM any, andM any, slotM any, constM any, lastFlags any, backM any, edgeCm any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins0 := alHead(xs)
		ins := xaBeX64PeepSubstIns(ins0, copyM)
		r1 := alTail(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 0:
			lbl := nth(1, ins)
			fallP := alAnd(
				pairp(acc),
				func() any {
					return func() any {
						pop := alHead(alHead(acc))
						return (!((pop == 7) || (pop == 8) || (pop == 21) || (pop == 60)))
					}()
				},
			)
			acc1 := xaBeX64PeepTrimAccLbl(acc, lbl)
			bm := xaBeX64PeepCfgBm(backM)
			if ((!alTruthy(hasJtblP)) && alTruthy(xaBeX64PeepLocalLblP(lbl)) && (!(alHas(alHead(refM), lbl)))) {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					alCons(ins, acc1),
				)
			} else if ((!(bm == nil)) &&
				(!(alHas(bm, lbl))) &&
				alTruthy(xaBeX64PeepLocalLblP(lbl)) &&
				alHas(edgeCm, lbl)) {
				ec := alGet(edgeCm, lbl)
				ecCm := nth(0, ec)
				ecSm := nth(1, ec)
				ecKm := nth(2, ec)
				cmIn := func() any { if alTruthy(fallP) { return xaBeX64PeepAlIsect(copyM, ecCm, nil) }; return ecCm }()
				smIn := func() any { if alTruthy(fallP) { return xaBeX64PeepAlIsect(slotM, ecSm, nil) }; return ecSm }()
				kmIn := func() any { if alTruthy(fallP) { return xaBeX64PeepAlIsect(constM, ecKm, nil) }; return ecKm }()
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					cmIn,
					nil,
					smIn,
					kmIn,
					nil,
					backM,
					edgeCm,
					alCons(ins, acc1),
				)
			} else if (vecp(backM) && alTruthy(xaBeX64PeepLocalLblP(lbl)) && (!(alHas(alVecRef(backM, 3), lbl)))) {
				psm := alVecRef(backM, 1)
				pcm := alVecRef(backM, 2)
				ps := alGet(psm, lbl)
				smIn := func() any {
					if (pairp(ps) &&
						(alHead(ps) >= safeSlotMin) &&
						((!alTruthy(fallP)) ||
							alTruthy(func() any {
								h := xaBeX64PeepAlGet(alHead(ps), slotM)
								return ((!(h == nil)) && (h == alTail(ps)))
							}()))) {
						return []any{ps}
					} else {
						return nil
					}
				}()
				pc := alGet(pcm, lbl)
				cmIn := func() any {
					if (pairp(pc) &&
						((!alTruthy(fallP)) ||
							alTruthy(func() any {
								h1 := xaBeX64PeepAlGet(alHead(pc), copyM)
								h2 := xaBeX64PeepAlGet(alTail(pc), copyM)
								return (((!(h1 == nil)) && (h1 == alTail(pc))) || ((!(h2 == nil)) && (h2 == alHead(pc))))
							}()))) {
						return []any{pc}
					} else {
						return nil
					}
				}()
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					cmIn,
					nil,
					smIn,
					nil,
					nil,
					backM,
					edgeCm,
					alCons(ins, acc1),
				)
			} else {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					nil,
					nil,
					nil,
					nil,
					nil,
					backM,
					edgeCm,
					alCons(ins, acc1),
				)
			}
		case 51:
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		case 1:
			d := nth(1, ins)
			s := nth(2, ins)
			sc := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlGet(s, constM) }()
			fcl := func() any { if (pairp(r1) && (!(d == 4)) && (!(d == 5)) && (!(d == s))) { return xaBeX64PeepFoldLeaLoad([]any{14, d, s, 0}, alHead(r1)) }; return nil }()
			if (d == s) {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else if (!(fcl == nil)) {
				return xaBeX64PeepRunEx(
					alCons(fcl, alTail(r1)),
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else if ((!(d == 4)) && (!(d == 5)) && pairp(r1) && alTruthy(xaBeX64PeepOverwritesGprP(alHead(r1), d))) {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else if (pairp(r1) && (alHead(alHead(r1)) == 31) && (nth(1, alHead(r1)) == d)) {
				ins1 := alHead(r1)
				imm := nth(2, ins1)
				r2 := alTail(r1)
				curAnd := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlGet(d, andM) }()
				nextCmpP := alAnd(
					(!(curAnd == nil)),
					func() any {
						return alAnd(
							(alHead(curAnd) == s),
							func() any {
								return alAnd(
									(alTail(curAnd) == imm),
									func() any {
										return alAnd(
											pairp(r2),
											func() any {
												return func() any {
													op2 := alHead(alHead(r2))
													return (((op2 == 10) && (nth(1, alHead(r2)) == d)) ||
														((op2 == 22) && ((nth(1, alHead(r2)) == d) || (nth(2, alHead(r2)) == d))))
												}()
											},
										)
									},
								)
							},
						)
					},
				)
				if alTruthy(nextCmpP) {
					return xaBeX64PeepRunEx(
						r2,
						refM,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						constM,
						nil,
						backM,
						edgeCm,
						acc,
					)
				} else {
					cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
					am1 := alCons(alCons(d, alCons(s, imm)), func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }())
					sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
					km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
					return xaBeX64PeepRunEx(
						r2,
						refM,
						safeSlotMin,
						hasJtblP,
						cm1,
						am1,
						sm1,
						km1,
						alCons(alSym("logic"), d),
						backM,
						edgeCm,
						alCons(ins1, alCons(ins, acc)),
					)
				}
			} else if ((!(copyM == nil)) &&
				alTruthy(func() any {
					c1 := xaBeX64PeepAlGet(d, copyM)
					c2 := xaBeX64PeepAlGet(s, copyM)
					return (((!(c1 == nil)) && (c1 == s)) || ((!(c2 == nil)) && (c2 == d)))
				}())) {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else if ((!(d == 4)) && (!(d == 5)) && (!(sc == nil)) && alTruthy(xaBeX64I32Fits(sc))) {
				return xaBeX64PeepRunEx(
					alCons([]any{4, d, sc}, r1),
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else if ((!(d == 4)) &&
				(!(s == 4)) &&
				(!(d == 5)) &&
				(!(s == 5)) &&
				pairp(r1) &&
				((alHead(alHead(r1)) == 11) || (alHead(alHead(r1)) == 12)) &&
				(nth(1, alHead(r1)) == d) &&
				alTruthy(func() any {
					disp := func() any { if (alHead(alHead(r1)) == 11) { return nth(2, alHead(r1)) }; return alWrap((0 - nth(2, alHead(r1)))) }()
					return alAnd(
						xaBeX64I32Fits(disp),
						func() any {
							return xaBeX64PeepFlagsDeadNextP(alTail(r1), alTail(refM), 8)
						},
					)
				}())) {
				disp := func() any { if (alHead(alHead(r1)) == 11) { return nth(2, alHead(r1)) }; return alWrap((0 - nth(2, alHead(r1)))) }()
				if (disp == 0) {
					return xaBeX64PeepRunEx(
						alCons(ins, alTail(r1)),
						refM,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						constM,
						lastFlags,
						backM,
						edgeCm,
						acc,
					)
				} else {
					cmPost := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
					return xaBeX64PeepRunEx(
						alCons([]any{14, d, s, disp}, alTail(r1)),
						refM,
						safeSlotMin,
						hasJtblP,
						cmPost,
						andM,
						slotM,
						constM,
						lastFlags,
						backM,
						edgeCm,
						acc,
					)
				}
			} else if ((!(d == 4)) &&
				(!(s == 4)) &&
				(!(d == 5)) &&
				(!(s == 5)) &&
				pairp(r1) &&
				(alHead(alHead(r1)) == 23) &&
				(nth(1, alHead(r1)) == d) &&
				alTruthy(func() any {
					rawR2 := nth(2, alHead(r1))
					cmD := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
					r2 := xaBeX64PeepCopyRoot(rawR2, cmD, 4)
					return alAnd(
						(!(rawR2 == d)),
						func() any {
							return alAnd(
								(!(r2 == d)),
								func() any {
									return alAnd(
										(!(r2 == 4)),
										func() any {
											return alAnd(
												(!(r2 == 5)),
												func() any {
													return alAnd(
														((!((r2 & 7) == 4)) || (!((s & 7) == 4))),
														func() any {
															return xaBeX64PeepFlagsDeadNextP(alTail(r1), alTail(refM), 8)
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
				}())) {
				cmD := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
				r2 := xaBeX64PeepCopyRoot(nth(2, alHead(r1)), cmD, 4)
				swp := ((r2 & 7) == 4)
				lb := func() any { if alTruthy(swp) { return r2 }; return s }()
				li := func() any { if alTruthy(swp) { return s }; return r2 }()
				return xaBeX64PeepRunEx(
					alCons([]any{148, d, lb, li, 0, 0}, alTail(r1)),
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else if ((!(d == 4)) &&
				(!(s == 4)) &&
				(!(d == 5)) &&
				(!(s == 5)) &&
				(!((s & 7) == 4)) &&
				pairp(r1) &&
				(alHead(alHead(r1)) == 34) &&
				(nth(1, alHead(r1)) == d) &&
				(nth(2, alHead(r1)) == 1) &&
				alTruthy(xaBeX64PeepFlagsDeadNextP(alTail(r1), alTail(refM), 8))) {
				return xaBeX64PeepRunEx(
					alCons([]any{148, d, s, s, 0, 0}, alTail(r1)),
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else {
				cm0 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
				cm1 := func() any { if ((d == 4) || (d == 5) || (s == 4) || (s == 5)) { return cm0 }; return alCons(alCons(d, s), cm0) }()
				am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
				sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
				km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
				lf1 := xaBeX64PeepFlagsOnDef(lastFlags, d)
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					cm1,
					am1,
					sm1,
					km1,
					lf1,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		case 2:
			r := nth(1, ins)
			base := nth(2, ins)
			off := nth(3, ins)
			if ((base == 5) && (off < 0) && (off >= safeSlotMin)) {
				cached := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlGet(off, slotM) }()
				if ((!(cached == nil)) && (cached == r)) {
					return xaBeX64PeepRunEx(
						r1,
						refM,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						constM,
						lastFlags,
						backM,
						edgeCm,
						acc,
					)
				} else if (!(cached == nil)) {
					return xaBeX64PeepRunEx(
						alCons([]any{1, r, cached}, r1),
						refM,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						constM,
						lastFlags,
						backM,
						edgeCm,
						acc,
					)
				} else {
					cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(r, copyM, nil) }()
					am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(r, andM, nil) }()
					sm0 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(r, xaBeX64PeepAlDelSlotOff(off, slotM, nil), nil) }()
					sm1 := func() any { if (r == 5) { return sm0 }; return alCons(alCons(off, r), sm0) }()
					km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(r, constM, nil) }()
					lf1 := xaBeX64PeepFlagsOnDef(lastFlags, r)
					return xaBeX64PeepRunEx(
						r1,
						refM,
						safeSlotMin,
						hasJtblP,
						cm1,
						am1,
						sm1,
						km1,
						lf1,
						backM,
						edgeCm,
						alCons(ins, acc),
					)
				}
			} else {
				cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(r, copyM, nil) }()
				am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(r, andM, nil) }()
				sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(r, slotM, nil) }()
				km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(r, constM, nil) }()
				lf1 := xaBeX64PeepFlagsOnDef(lastFlags, r)
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					cm1,
					am1,
					sm1,
					km1,
					lf1,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		case 3:
			base := nth(1, ins)
			off := nth(2, ins)
			r := nth(3, ins)
			if (!(base == 5)) {
				rc := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlGet(r, constM) }()
				km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(-1, constM, nil) }()
				if ((!(rc == nil)) && alTruthy(xaBeX64I32Fits(rc))) {
					return xaBeX64PeepRunEx(
						r1,
						refM,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						km1,
						lastFlags,
						backM,
						edgeCm,
						alCons([]any{142, base, off, rc}, acc),
					)
				} else {
					return xaBeX64PeepRunEx(
						r1,
						refM,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						km1,
						lastFlags,
						backM,
						edgeCm,
						alCons(ins, acc),
					)
				}
			} else if ((off < 0) && (off >= safeSlotMin)) {
				cached := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlGet(off, slotM) }()
				if ((!(cached == nil)) && (cached == r)) {
					return xaBeX64PeepRunEx(
						r1,
						refM,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						constM,
						lastFlags,
						backM,
						edgeCm,
						acc,
					)
				} else {
					sm0 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotOverlap(off, 8, slotM, nil) }()
					sm1 := func() any { if (r == 5) { return sm0 }; return alCons(alCons(off, r), sm0) }()
					return xaBeX64PeepRunEx(
						r1,
						refM,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						sm1,
						constM,
						lastFlags,
						backM,
						edgeCm,
						alCons(ins, acc),
					)
				}
			} else {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					nil,
					constM,
					lastFlags,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		case 4:
			r := nth(1, ins)
			imm := nth(2, ins)
			curK := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlGet(r, constM) }()
			if ((!(curK == nil)) && alEqual(curK, imm)) {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else {
				cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(r, copyM, nil) }()
				am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(r, andM, nil) }()
				sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(r, slotM, nil) }()
				km0 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(r, constM, nil) }()
				km1 := func() any { if ((r == 4) || (r == 5)) { return km0 }; return alCons(alCons(r, imm), km0) }()
				if (alEqual(imm, 0) && alTruthy(xaBeX64PeepFlagsDeadNextP(r1, alTail(refM), 8))) {
					return xaBeX64PeepRunEx(
						r1,
						refM,
						safeSlotMin,
						hasJtblP,
						cm1,
						am1,
						sm1,
						km1,
						alCons(alSym("logic"), r),
						backM,
						edgeCm,
						alCons([]any{163, r, r}, acc),
					)
				} else {
					return xaBeX64PeepRunEx(
						r1,
						refM,
						safeSlotMin,
						hasJtblP,
						cm1,
						am1,
						sm1,
						km1,
						xaBeX64PeepFlagsOnDef(lastFlags, r),
						backM,
						edgeCm,
						alCons(ins, acc),
					)
				}
			}
		case 5:
			r1s := func() any { if alTruthy(hasJtblP) { return r1 }; return xaBeX64PeepSkipUnrefLbls(r1, refM) }()
			if alTruthy(xaBeX64PeepLeadingLblP(r1, nth(2, ins))) {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else if (pairp(r1s) &&
				(alHead(alHead(r1s)) == 7) &&
				alTruthy(xaBeX64PeepLocalLblP(nth(1, alHead(r1s)))) &&
				alTruthy(xaBeX64PeepLeadingLblP(alTail(r1s), nth(2, ins)))) {
				tgt2 := nth(1, alHead(r1s))
				inv := []any{5, xaBeX64InvertCc(nth(1, ins)), tgt2}
				dropInv := xaBeX64PeepLeadingLblP(alTail(r1s), tgt2)
				ecm1 := func() any { if alTruthy(dropInv) { return edgeCm }; return xaBeX64PeepRecordEdgeEx(tgt2, copyM, slotM, constM, backM, edgeCm) }()
				return xaBeX64PeepRunEx(
					alTail(r1s),
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					ecm1,
					func() any { if alTruthy(dropInv) { return acc }; return alCons(inv, acc) }(),
				)
			} else {
				ecm1 := xaBeX64PeepRecordEdgeEx(nth(2, ins), copyM, slotM, constM, backM, edgeCm)
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					ecm1,
					alCons(ins, acc),
				)
			}
		case 6:
			ecm1 := xaBeX64PeepRecordEdgeEx(nth(2, ins), copyM, slotM, constM, backM, edgeCm)
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				ecm1,
				alCons(ins, acc),
			)
		case 7:
			if alTruthy(xaBeX64PeepLeadingLblP(r1, nth(1, ins))) {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else if (pairp(acc) &&
				(alHead(alHead(acc)) == 5) &&
				alTruthy(xaBeX64PeepLocalLblP(nth(1, ins))) &&
				alTruthy(xaBeX64PeepLeadingLblP(r1, nth(2, alHead(acc))))) {
				inv := []any{5, xaBeX64InvertCc(nth(1, alHead(acc))), nth(1, ins)}
				ecm1 := xaBeX64PeepRecordEdgeEx(nth(1, ins), copyM, slotM, constM, backM, edgeCm)
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					nil,
					nil,
					nil,
					nil,
					nil,
					backM,
					ecm1,
					alCons(inv, alTail(acc)),
				)
			} else {
				ecm1 := xaBeX64PeepRecordEdgeEx(nth(1, ins), copyM, slotM, constM, backM, edgeCm)
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					nil,
					nil,
					nil,
					nil,
					nil,
					backM,
					ecm1,
					alCons(ins, acc),
				)
			}
		case 8:
			ecm1 := xaBeX64PeepRecordEdgeEx(nth(1, ins), copyM, slotM, constM, backM, edgeCm)
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				nil,
				nil,
				nil,
				nil,
				nil,
				backM,
				ecm1,
				alCons(ins, acc),
			)
		case 10:
			r := nth(1, ins)
			imm := nth(2, ins)
			if ((!(lastFlags == nil)) &&
				alEq(alHead(lastFlags), alSym("cmp-ri")) &&
				(nth(1, lastFlags) == r) &&
				alEqual(nth(2, lastFlags), imm)) {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					[]any{alSym("cmp-ri"), r, imm},
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		case 13:
			r := nth(1, ins)
			imm := nth(2, ins)
			if ((!(lastFlags == nil)) &&
				alEq(alHead(lastFlags), alSym("test-ri")) &&
				(nth(1, lastFlags) == r) &&
				alEqual(nth(2, lastFlags), imm)) {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					[]any{alSym("test-ri"), r, imm},
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		case 22:
			a := nth(1, ins)
			b := nth(2, ins)
			bc := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlGet(b, constM) }()
			if ((!(bc == nil)) && alTruthy(xaBeX64I32Fits(bc))) {
				return xaBeX64PeepRunEx(
					alCons([]any{10, a, bc}, r1),
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else if ((!(lastFlags == nil)) &&
				alEq(alHead(lastFlags), alSym("cmp-rr")) &&
				(nth(1, lastFlags) == a) &&
				(nth(2, lastFlags) == b)) {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					[]any{alSym("cmp-rr"), a, b},
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		case 28:
			a := nth(1, ins)
			b := nth(2, ins)
			if ((!(lastFlags == nil)) &&
				(a == b) &&
				alEq(alHead(lastFlags), alSym("logic")) &&
				(alTail(lastFlags) == a)) {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else if ((!(lastFlags == nil)) &&
				alEq(alHead(lastFlags), alSym("test-rr")) &&
				(((nth(1, lastFlags) == a) && (nth(2, lastFlags) == b)) ||
					((nth(1, lastFlags) == b) && (nth(2, lastFlags) == a)))) {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					[]any{alSym("test-rr"), a, b},
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		case 15:
			r := nth(1, ins)
			lbl := nth(2, ins)
			if (pairp(r1) &&
				(alHead(alHead(r1)) == 2) &&
				(nth(1, alHead(r1)) == r) &&
				(nth(2, alHead(r1)) == r) &&
				(nth(3, alHead(r1)) == 0)) {
				cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(r, copyM, nil) }()
				am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(r, andM, nil) }()
				sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(r, slotM, nil) }()
				km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(r, constM, nil) }()
				lf1 := xaBeX64PeepFlagsOnDef(lastFlags, r)
				return xaBeX64PeepRunEx(
					alTail(r1),
					refM,
					safeSlotMin,
					hasJtblP,
					cm1,
					am1,
					sm1,
					km1,
					lf1,
					backM,
					edgeCm,
					alCons([]any{16, r, lbl}, acc),
				)
			} else {
				cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(r, copyM, nil) }()
				am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(r, andM, nil) }()
				sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(r, slotM, nil) }()
				km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(r, constM, nil) }()
				lf1 := xaBeX64PeepFlagsOnDef(lastFlags, r)
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					cm1,
					am1,
					sm1,
					km1,
					lf1,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		case 14:
			folded := func() any {
				if pairp(r1) {
					return alOr(
						xaBeX64PeepFoldLeaCopy(ins, r1),
						func() any {
							return xaBeX64PeepFoldLeaLoad(ins, alHead(r1))
						},
					)
				} else {
					return nil
				}
			}()
			if (!(folded == nil)) {
				r := nth(1, folded)
				cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(r, copyM, nil) }()
				am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(r, andM, nil) }()
				fpEsc := ((alHead(folded) == 148) && ((nth(2, folded) == 5) || (nth(3, folded) == 5)))
				sm1 := func() any {
					if alTruthy(fpEsc) {
						return nil
					} else if (slotM == nil) {
						return nil
					} else {
						return xaBeX64PeepAlDelSlotReg(r, slotM, nil)
					}
				}()
				km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(r, constM, nil) }()
				lf1 := xaBeX64PeepFlagsOnDef(lastFlags, r)
				return xaBeX64PeepRunEx(
					alTail(r1),
					refM,
					safeSlotMin,
					hasJtblP,
					cm1,
					am1,
					sm1,
					km1,
					lf1,
					backM,
					edgeCm,
					alCons(folded, acc),
				)
			} else if (pairp(r1) &&
				alTruthy(func() any {
					d := nth(1, ins)
					base := nth(2, ins)
					ins1 := alHead(r1)
					return alAnd(
						(!(d == 4)),
						func() any {
							return alAnd(
								(!(d == 5)),
								func() any {
									return alAnd(
										(!(base == 4)),
										func() any {
											return alAnd(
												(!(base == 5)),
												func() any {
													return alAnd(
														((alHead(ins1) == 11) || (alHead(ins1) == 12)),
														func() any {
															return alAnd(
																(nth(1, ins1) == d),
																func() any {
																	return func() any {
																		sum := (nth(3, ins) + func() any { if (alHead(ins1) == 11) { return nth(2, ins1) }; return alWrap((0 - nth(2, ins1))) }())
																		return alAnd(
																			xaBeX64I32Fits(sum),
																			func() any {
																				return xaBeX64PeepFlagsDeadNextP(alTail(r1), alTail(refM), 8)
																			},
																		)
																	}()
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
				}())) {
				d := nth(1, ins)
				base := nth(2, ins)
				ins1 := alHead(r1)
				sum := (nth(3, ins) + func() any { if (alHead(ins1) == 11) { return nth(2, ins1) }; return alWrap((0 - nth(2, ins1))) }())
				if ((sum == 0) && (d == base)) {
					return xaBeX64PeepRunEx(
						alTail(r1),
						refM,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						constM,
						nil,
						backM,
						edgeCm,
						acc,
					)
				} else if (sum == 0) {
					cmPost := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
					return xaBeX64PeepRunEx(
						alCons([]any{1, d, base}, alTail(r1)),
						refM,
						safeSlotMin,
						hasJtblP,
						cmPost,
						andM,
						slotM,
						constM,
						nil,
						backM,
						edgeCm,
						acc,
					)
				} else {
					cmPost := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
					return xaBeX64PeepRunEx(
						alCons([]any{14, d, base, sum}, alTail(r1)),
						refM,
						safeSlotMin,
						hasJtblP,
						cmPost,
						andM,
						slotM,
						constM,
						nil,
						backM,
						edgeCm,
						acc,
					)
				}
			} else if (pairp(r1) &&
				(alHead(alHead(r1)) == 23) &&
				(nth(1, alHead(r1)) == nth(1, ins)) &&
				alTruthy(func() any {
					d := nth(1, ins)
					base := nth(2, ins)
					rawR2 := nth(2, alHead(r1))
					cmD := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
					r2 := xaBeX64PeepCopyRoot(rawR2, cmD, 4)
					return alAnd(
						(!(d == 4)),
						func() any {
							return alAnd(
								(!(d == 5)),
								func() any {
									return alAnd(
										(!(base == 4)),
										func() any {
											return alAnd(
												(!(base == 5)),
												func() any {
													return alAnd(
														(!(rawR2 == d)),
														func() any {
															return alAnd(
																(!(r2 == d)),
																func() any {
																	return alAnd(
																		(!(r2 == 4)),
																		func() any {
																			return alAnd(
																				(!(r2 == 5)),
																				func() any {
																					return alAnd(
																						((!((r2 & 7) == 4)) || (!((base & 7) == 4))),
																						func() any {
																							return xaBeX64PeepFlagsDeadNextP(alTail(r1), alTail(refM), 8)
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
				}())) {
				d := nth(1, ins)
				base := nth(2, ins)
				cmD := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
				r2 := xaBeX64PeepCopyRoot(nth(2, alHead(r1)), cmD, 4)
				swp := ((r2 & 7) == 4)
				lb := func() any { if alTruthy(swp) { return r2 }; return base }()
				li := func() any { if alTruthy(swp) { return base }; return r2 }()
				return xaBeX64PeepRunEx(
					alCons([]any{148, d, lb, li, 0, nth(3, ins)}, alTail(r1)),
					refM,
					safeSlotMin,
					hasJtblP,
					cmD,
					andM,
					slotM,
					constM,
					nil,
					backM,
					edgeCm,
					acc,
				)
			} else {
				d := nth(1, ins)
				cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
				am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
				sm1 := func() any {
					if ((nth(2, ins) == 5) && (nth(3, ins) < 0)) {
						return nil
					} else if (slotM == nil) {
						return nil
					} else {
						return xaBeX64PeepAlDelSlotReg(d, slotM, nil)
					}
				}()
				km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
				lf1 := xaBeX64PeepFlagsOnDef(lastFlags, d)
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					cm1,
					am1,
					sm1,
					km1,
					lf1,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		case 148:
			fls := func() any { if pairp(r1) { return xaBeX64PeepFoldLeasibLoad(ins, alHead(r1)) }; return nil }()
			if (!(fls == nil)) {
				r := nth(1, fls)
				cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(r, copyM, nil) }()
				am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(r, andM, nil) }()
				sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(r, slotM, nil) }()
				km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(r, constM, nil) }()
				lf1 := xaBeX64PeepFlagsOnDef(lastFlags, r)
				return xaBeX64PeepRunEx(
					alTail(r1),
					refM,
					safeSlotMin,
					hasJtblP,
					cm1,
					am1,
					sm1,
					km1,
					lf1,
					backM,
					edgeCm,
					alCons(fls, acc),
				)
			} else {
				d := nth(1, ins)
				cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
				am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
				sm1 := func() any {
					if ((nth(2, ins) == 5) || (nth(3, ins) == 5)) {
						return nil
					} else if (slotM == nil) {
						return nil
					} else {
						return xaBeX64PeepAlDelSlotReg(d, slotM, nil)
					}
				}()
				km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
				lf1 := xaBeX64PeepFlagsOnDef(lastFlags, d)
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					cm1,
					am1,
					sm1,
					km1,
					lf1,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		case 145:
			if ((nth(1, ins) == 8) &&
				(nth(2, ins) == nth(3, ins)) &&
				pairp(r1) &&
				(alHead(alHead(r1)) == 31) &&
				(nth(1, alHead(r1)) == nth(2, ins)) &&
				(nth(2, alHead(r1)) == 255)) {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else {
				d := nth(2, ins)
				cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
				am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
				sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
				km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
				lf1 := xaBeX64PeepFlagsOnDef(lastFlags, d)
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					cm1,
					am1,
					sm1,
					km1,
					lf1,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		case 76, 140:
			d := nth(2, ins)
			cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
			am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
			sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
			km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
			lf1 := xaBeX64PeepFlagsOnDef(lastFlags, d)
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				cm1,
				am1,
				sm1,
				km1,
				lf1,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		case 150:
			off := nth(1, ins)
			imm := nth(2, ins)
			if ((off == 224) && alEqual(imm, 0)) {
				if (!(xaBeX64PeepAlGet(-1, constM) == nil)) {
					return xaBeX64PeepRunEx(
						r1,
						refM,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						constM,
						lastFlags,
						backM,
						edgeCm,
						acc,
					)
				} else {
					return xaBeX64PeepRunEx(
						r1,
						refM,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						alCons(alCons(-1, true), constM),
						lastFlags,
						backM,
						edgeCm,
						alCons(ins, acc),
					)
				}
			} else if ((off >= 217) && (off <= 231)) {
				km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(-1, constM, nil) }()
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					km1,
					lastFlags,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			} else {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		case 71:
			off := nth(1, ins)
			r := nth(2, ins)
			if ((off == 224) && (!(constM == nil)) && alEqual(xaBeX64PeepAlGet(r, constM), 0)) {
				km1 := func() any { if (!(xaBeX64PeepAlGet(-1, constM) == nil)) { return constM }; return alCons(alCons(-1, true), constM) }()
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					km1,
					lastFlags,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			} else if ((off >= 217) && (off <= 231)) {
				km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(-1, constM, nil) }()
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					km1,
					lastFlags,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			} else {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		case 17, 79, 94, 95, 97, 114:
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				copyM,
				andM,
				slotM,
				constM,
				lastFlags,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		case 41, 43, 45:
			km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(-1, constM, nil) }()
			if ((nth(1, ins) == 5) || (nth(2, ins) == 5)) {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					nil,
					km1,
					lastFlags,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			} else {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					km1,
					lastFlags,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		case 142:
			base := nth(1, ins)
			off := nth(2, ins)
			if (!(base == 5)) {
				km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(-1, constM, nil) }()
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					km1,
					lastFlags,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			} else if ((off < 0) && (off >= safeSlotMin)) {
				sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotOverlap(off, 8, slotM, nil) }()
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					sm1,
					constM,
					lastFlags,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			} else {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					nil,
					constM,
					lastFlags,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		case 39, 136, 144, 96, 98, 115:
			if (!(nth(1, ins) == 5)) {
				km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(-1, constM, nil) }()
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					km1,
					lastFlags,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			} else {
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					nil,
					constM,
					lastFlags,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		case 25, 26, 27, 31, 32, 33:
			d := nth(1, ins)
			cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
			am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
			sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
			zself := ((op == 27) && (d == nth(2, ins)))
			km0 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
			km1 := func() any { if (alTruthy(zself) && (!(d == 4)) && (!(d == 5))) { return alCons(alCons(d, 0), km0) }; return km0 }()
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				cm1,
				am1,
				sm1,
				km1,
				func() any { if alTruthy(xaPeepNopP(ins)) { return nil }; return alCons(alSym("logic"), d) }(),
				backM,
				edgeCm,
				alCons(func() any { if alTruthy(zself) { return []any{163, d, d} }; return ins }(), acc),
			)
		case 11, 12:
			d := nth(1, ins)
			dRoot := func() any { if ((copyM == nil) || (d == 4) || (d == 5)) { return d }; return xaBeX64PeepCopyRoot(d, copyM, 4) }()
			disp0 := func() any { if (op == 11) { return nth(2, ins) }; return alWrap((0 - nth(2, ins))) }()
			if ((!(d == 4)) &&
				(!(d == 5)) &&
				pairp(r1) &&
				((alHead(alHead(r1)) == 11) || (alHead(alHead(r1)) == 12)) &&
				(nth(1, alHead(r1)) == d) &&
				alTruthy(func() any {
					op1 := alHead(alHead(r1))
					d2 := func() any { if (op1 == 11) { return nth(2, alHead(r1)) }; return alWrap((0 - nth(2, alHead(r1)))) }()
					delta := alWrap((disp0 + d2))
					return alAnd(
						(delta >= -2147483647),
						func() any {
							return alAnd(
								(delta <= 2147483647),
								func() any {
									return xaBeX64PeepFlagsDeadNextP(alTail(r1), alTail(refM), 8)
								},
							)
						},
					)
				}())) {
				op1 := alHead(alHead(r1))
				d2 := func() any { if (op1 == 11) { return nth(2, alHead(r1)) }; return alWrap((0 - nth(2, alHead(r1)))) }()
				delta := alWrap((disp0 + d2))
				if (delta == 0) {
					return xaBeX64PeepRunEx(
						alTail(r1),
						refM,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						constM,
						nil,
						backM,
						edgeCm,
						acc,
					)
				} else {
					folded := func() any { if (delta > 0) { return []any{11, d, delta} }; return []any{12, d, alWrap((0 - delta))} }()
					return xaBeX64PeepRunEx(
						alCons(folded, alTail(r1)),
						refM,
						safeSlotMin,
						hasJtblP,
						copyM,
						andM,
						slotM,
						constM,
						nil,
						backM,
						edgeCm,
						acc,
					)
				}
			} else if ((!(dRoot == d)) &&
				(!(dRoot == 4)) &&
				(!(dRoot == 5)) &&
				(!(disp0 == 0)) &&
				alTruthy(xaBeX64I32Fits(disp0)) &&
				alTruthy(xaBeX64PeepFlagsDeadNextP(r1, alTail(refM), 8))) {
				cmPost := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
				return xaBeX64PeepRunEx(
					alCons([]any{14, d, dRoot, disp0}, r1),
					refM,
					safeSlotMin,
					hasJtblP,
					cmPost,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else {
				cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
				am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
				sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
				km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					cm1,
					am1,
					sm1,
					km1,
					nil,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		case 16, 38, 40, 42, 44, 56, 70, 80, 84, 93, 120, 132, 135, 141, 143:
			d := nth(1, ins)
			cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
			am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
			sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
			km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
			lf1 := xaBeX64PeepFlagsOnDef(lastFlags, d)
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				cm1,
				am1,
				sm1,
				km1,
				lf1,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		case 77:
			d := nth(1, ins)
			s := nth(2, ins)
			imm := nth(3, ins)
			sc := func() any {
				if ((!(d == 4)) &&
					(!(d == 5)) &&
					(!(s == 4)) &&
					(!(s == 5)) &&
					(!((s & 7) == 4)) &&
					alTruthy(xaBeX64PeepFlagsDeadNextP(r1, alTail(refM), 8))) {
					return xaBeX64MulLeaSc(imm)
				} else {
					return 0
				}
			}()
			if (sc > 0) {
				return xaBeX64PeepRunEx(
					alCons([]any{148, d, s, s, sc, 0}, r1),
					refM,
					safeSlotMin,
					hasJtblP,
					copyM,
					andM,
					slotM,
					constM,
					lastFlags,
					backM,
					edgeCm,
					acc,
				)
			} else {
				cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
				am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
				sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
				km1 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
				return xaBeX64PeepRunEx(
					r1,
					refM,
					safeSlotMin,
					hasJtblP,
					cm1,
					am1,
					sm1,
					km1,
					nil,
					backM,
					edgeCm,
					alCons(ins, acc),
				)
			}
		case 23, 24, 29, 30, 34, 35, 36, 37, 57, 58, 61, 62, 67, 69, 78, 137, 138, 139, 163:
			d := nth(1, ins)
			cm1 := func() any { if (copyM == nil) { return nil }; return xaBeX64PeepAlDelCopy(d, copyM, nil) }()
			am1 := func() any { if (andM == nil) { return nil }; return xaBeX64PeepAlDelAnd(d, andM, nil) }()
			sm1 := func() any { if (slotM == nil) { return nil }; return xaBeX64PeepAlDelSlotReg(d, slotM, nil) }()
			km0 := func() any { if (constM == nil) { return nil }; return xaBeX64PeepAlDelConst(d, constM, nil) }()
			km1 := func() any { if ((op == 163) && (d == nth(2, ins)) && (!(d == 4)) && (!(d == 5))) { return alCons(alCons(d, 0), km0) }; return km0 }()
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				cm1,
				am1,
				sm1,
				km1,
				nil,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		case 9:
			tgt := nth(1, ins)
			svHit := alOr(
				xaBeX64PeepRtSvP(tgt),
				func() any {
					return alAnd(
						vecp(backM),
						func() any {
							return alAnd(
								(alLen(backM) > 4),
								func() any {
									return func() any {
										svm := alVecRef(backM, 4)
										return ((!(svm == nil)) && alHas(svm, tgt))
									}()
								},
							)
						},
					)
				},
			)
			km1 := func() any { if alTruthy(svHit) { return []any{alCons(-1, true)} }; return nil }()
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				nil,
				nil,
				nil,
				km1,
				nil,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		default:
			return xaBeX64PeepRunEx(
				r1,
				refM,
				safeSlotMin,
				hasJtblP,
				nil,
				nil,
				nil,
				nil,
				nil,
				backM,
				edgeCm,
				alCons(ins, acc),
			)
		}
	}
}

// Backwards-compatible 9-argument entry point for direct selftests and callers without an initial `const-m`.
func xaBeX64PeepRun(xs any, refM any, safeSlotMin any, hasJtblP any, copyM any, andM any, slotM any, lastFlags any, acc any) any {
	return xaBeX64PeepRunEx(
		xs,
		refM,
		safeSlotMin,
		hasJtblP,
		copyM,
		andM,
		slotM,
		nil,
		lastFlags,
		nil,
		nil,
		acc,
	)
}

// Scan all blocks of an AIR function and return `(has-switch-p . has-fp-get-p)` for peephole safety bounds.
func xaBeX64FnHasJtblOrFpP(blks any, i any, n any, hasSw any, hasFp any) any {
	if (i >= n) {
		return alCons(hasSw, hasFp)
	} else {
		blk := xaAirVBlkAt(blks, i)
		tm := xaAirBlkTerm(blk)
		sw1 := alOr(hasSw, func() any { return ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "switch")) })
		fp1 := alOr(
			hasFp,
			func() any {
				return xaBeX64BlkHasFpGetP(xaAirBlkInsts(blk), 0, xaAirVNinsts(xaAirBlkInsts(blk)))
			},
		)
		return xaBeX64FnHasJtblOrFpP(blks, alWrap((i + 1)), n, sw1, fp1)
	}
}

// Return true if any instruction in a block is `l.fp.get`, which may alias stack slots via raw frame pointers.
func xaBeX64BlkHasFpGetP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(func() any {
		op := xaAirInstOp(xaAirVInstAt(insts, i))
		return (alEq(op, alSym("l.fp.get")) || alEqual(op, "l.fp.get"))
	}()) {
		return true
	} else {
		return xaBeX64BlkHasFpGetP(insts, alWrap((i + 1)), n)
	}
}

// Collect `(47 lbl)` data-table relocation labels appended between `d-old` and `d-new` into `ref-m`.
func xaBeX64PeepCollectDataLbls(dNew any, dOld any, refM any) any {
	if ((dNew == nil) || alEq(dNew, dOld)) {
		return refM
	} else {
		it := alHead(dNew)
		if (pairp(it) && (alHead(it) == 47)) {
			l := nth(1, it)
			return xaBeX64PeepCollectDataLbls(
				alTail(dNew),
				dOld,
				func() any { if alHas(refM, l) { return refM }; return alPut(refM, l, true) }(),
			)
		} else {
			return xaBeX64PeepCollectDataLbls(alTail(dNew), dOld, refM)
		}
	}
}

// Scan a block's instructions for direct user calls and record `flbl -> declared-arity` (0..5) in `m`.
func xaBeX64CollectBlkArities(insts any, i any, n any, fnLblMap any, m any) any {
	if (i >= n) {
		return m
	} else {
		ins := xaAirVInstAt(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any {
			if stringp(op0) {
				return op0
			} else if symbolp(op0) {
				return symbolToString(op0)
			} else {
				return alStr(op0)
			}
		}()
		if ((alLen(op) > 0) && (alAt(op, 0) == 99) && (alEqual(op, "call") || alEqual(op, "call.u"))) {
			cname := xaAirVCalleeName(xaAirInstArgs(ins))
			h := func() any { if ((cname == nil) || (fnLblMap == nil)) { return nil }; return alGet(fnLblMap, cname) }()
			if ((!(h == nil)) && numberp(nth(2, h)) && (nth(2, h) >= 0) && (nth(2, h) <= 5)) {
				return xaBeX64CollectBlkArities(insts, alWrap((i + 1)), n, fnLblMap, alPut(m, nth(0, h), nth(2, h)))
			} else {
				return xaBeX64CollectBlkArities(insts, alWrap((i + 1)), n, fnLblMap, m)
			}
		} else {
			return xaBeX64CollectBlkArities(insts, alWrap((i + 1)), n, fnLblMap, m)
		}
	}
}

// Collect declared fixed arities (0..5) of direct user callees/tailcallees referenced by one function.
func xaBeX64CollectFnArities(blks any, i any, n any, fnLblMap any, m any) any {
	if ((i >= n) || (fnLblMap == nil)) {
		return m
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		m1 := xaBeX64CollectBlkArities(insts, 0, xaAirVNinsts(insts), fnLblMap, m)
		tm := xaAirBlkTerm(blk)
		if (tm == nil) {
			return xaBeX64CollectFnArities(blks, alWrap((i + 1)), n, fnLblMap, m1)
		} else {
			top0 := xaAirTermOp(tm)
			top := func() any {
				if stringp(top0) {
					return top0
				} else if symbolp(top0) {
					return symbolToString(top0)
				} else {
					return alStr(top0)
				}
			}()
			if ((alLen(top) > 0) &&
				(alAt(top, 0) == 116) &&
				(alEqual(top, "tailcall") || alEqual(top, "tailcall.u"))) {
				cname := xaAirVCalleeName(xaAirTermArgs(tm))
				h := func() any { if (cname == nil) { return nil }; return alGet(fnLblMap, cname) }()
				if ((!(h == nil)) && numberp(nth(2, h)) && (nth(2, h) >= 0) && (nth(2, h) <= 5)) {
					return xaBeX64CollectFnArities(blks, alWrap((i + 1)), n, fnLblMap, alPut(m1, nth(0, h), nth(2, h)))
				} else {
					return xaBeX64CollectFnArities(blks, alWrap((i + 1)), n, fnLblMap, m1)
				}
			} else {
				return xaBeX64CollectFnArities(blks, alWrap((i + 1)), n, fnLblMap, m1)
			}
		}
	}
}

// Map a known fixed call arity `k` (0..5) to the SysV GPR argument mask plus `r10`, `rsp`, `rbp`, `r12`, `r13`.
func xaBeX64LvArityUseMask(k any) any {
	__xar_case_k := k
	switch __xar_case_k {
	case 0:
		return 13360
	case 1:
		return 13488
	case 2:
		return 13552
	case 3:
		return 13556
	case 4:
		return 13558
	case 5:
		return 13814
	default:
		return 14326
	}
}

// Return the exact conservative GPR use mask read by a direct call to `tgt` (using `call-arity-m` and known RT ABIs).
func xaBeX64LvCallUseMask(tgt any, callArityM any) any {
	if (alEqual(tgt, "rt_tail_guard_chk") || alEqual(tgt, "rt_tail_guard")) {
		return 65535
	} else if ((!(callArityM == nil)) && alHas(callArityM, tgt)) {
		return xaBeX64LvArityUseMask(alGet(callArityM, tgt))
	} else if (stringp(tgt) &&
		(alLen(tgt) >= 4) &&
		(alAt(tgt, 0) == 114) &&
		(alAt(tgt, 1) == 116) &&
		(alAt(tgt, 2) == 95)) {
		if (alEqual(tgt, "rt_prim_oob") ||
			alEqual(tgt, "rt_prim_oob_val") ||
			alEqual(tgt, "rt_gc_oom") ||
			alEqual(tgt, "rt_sandbox_fuel_err") ||
			alEqual(tgt, "rt_sb_stack_err") ||
			alEqual(tgt, "rt_err_catch_depth")) {
			return 13360
		} else if alEqual(tgt, "rt_fatal_str") {
			return 13488
		} else if alTruthy(xaBeX64RtVariadicP(tgt)) {
			return 13552
		} else if (alEqual(tgt, "rt_err_type") ||
			alEqual(tgt, "rt_err_pair") ||
			alEqual(tgt, "rt_err_not_num") ||
			alEqual(tgt, "rt_err_i64_val") ||
			alEqual(tgt, "rt_err_arity") ||
			alEqual(tgt, "rt_err_i64raw_ovf") ||
			alEqual(tgt, "rt_err_not_str") ||
			alEqual(tgt, "rt_err_not_vec") ||
			alEqual(tgt, "rt_err_not_map") ||
			alEqual(tgt, "rt_err_not_slice") ||
			alEqual(tgt, "rt_err_notfn") ||
			alEqual(tgt, "rt_err_expects")) {
			return 13552
		} else {
			rk := xaBeX64RtFixedArity1(tgt)
			if (rk >= 0) {
				return xaBeX64LvArityUseMask(rk)
			} else {
				return 14326
			}
		}
	} else {
		return 14326
	}
}

// Compute the 17-bit liveness mask (bits 0..15 = GPRs, bit 16 = RFLAGS) immediately BEFORE `ins` given `live` after.
// Conservatively over-approximates reads and under-approximates defs for every x86-64 IR opcode 0..176. A call also
// reads the GC root registers rbx/r14/r15 (49160): a callee saves them into GC-scanned slots, so the nil scrub of a
// dead arena pointer before `rt_arena_exit` (xa-be-x64-emit-arena-exit) must never be deleted as a dead def.
func xaBeX64LvStep(ins any, live any, lblToBid any, liveInM any, callArityM any, retMask any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 0, 51, 75:
		return live
	case 5, 6:
		tgt := nth(2, ins)
		tbid := alGet(lblToBid, tgt)
		tRaw := func() any { if (tbid == nil) { return nil }; return alGet(liveInM, tbid) }()
		tIn := func() any {
			if (!(tbid == nil)) {
				if (tRaw == nil) {
					return 0
				} else {
					return tRaw
				}
			} else if alEqual(tgt, "rt_sb_stack_err") {
				return 13360
			} else {
				return 65535
			}
		}()
		return (live | (65536 | tIn))
	case 7, 8:
		tgt := nth(1, ins)
		tbid := alGet(lblToBid, tgt)
		if (!(tbid == nil)) {
			tr := alGet(liveInM, tbid)
			if (tr == nil) {
				return 0
			} else {
				return tr
			}
		} else {
			return ((retMask & 49160) | xaBeX64LvCallUseMask(tgt, callArityM))
		}
	case 21:
		return retMask
	case 60:
		return 65535
	case 9:
		tgt := nth(1, ins)
		if alEqual(tgt, "rt_tail_guard_chk") {
			return 65535
		} else {
			return ((live & 61496) | (49160 | xaBeX64LvCallUseMask(tgt, callArityM)))
		}
	case 59:
		return ((live & 61496) | (63486 | alWrap(alShl(1, nth(1, ins)))))
	case 1:
		return ((live & (131071 ^ alWrap(alShl(1, nth(1, ins))))) | alWrap(alShl(1, nth(2, ins))))
	case 2, 14, 38, 135, 143:
		return ((live & (131071 ^ alWrap(alShl(1, nth(1, ins))))) | alWrap(alShl(1, nth(2, ins))))
	case 3, 39, 136, 144:
		return (live | (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(3, ins)))))
	case 4, 15, 16, 70, 80, 84, 93, 132:
		return (live & (131071 ^ alWrap(alShl(1, nth(1, ins)))))
	case 10, 13:
		return ((live & 65535) | alWrap(alShl(1, nth(1, ins))))
	case 11, 12, 31, 32, 33:
		db := alWrap(alShl(1, nth(1, ins)))
		if alTruthy(xaPeepNopP(ins)) {
			return (live | db)
		} else {
			return ((live & 65535) | db)
		}
	case 17, 71, 79, 92:
		return (live | alWrap(alShl(1, nth(2, ins))))
	case 18:
		return (live | (16 | alWrap(alShl(1, nth(1, ins)))))
	case 19:
		return ((live & (131071 ^ alWrap(alShl(1, nth(1, ins))))) | 16)
	case 20:
		return (live | 16)
	case 22, 28:
		return ((live & 65535) | (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins)))))
	case 23, 24, 25, 26:
		return ((live & 65535) | (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins)))))
	case 27, 163:
		d := nth(1, ins)
		s := nth(2, ins)
		if (d == s) {
			return (live & (131071 ^ (65536 | alWrap(alShl(1, d)))))
		} else {
			return ((live & 65535) | (alWrap(alShl(1, d)) | alWrap(alShl(1, s))))
		}
	case 29, 30:
		return (live | (65536 | (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins))))))
	case 34, 35, 36, 61, 62, 137, 138, 141:
		return (live | alWrap(alShl(1, nth(1, ins))))
	case 37:
		return (live | (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins)))))
	case 40, 42, 44, 120, 148:
		return ((live & (131071 ^ alWrap(alShl(1, nth(1, ins))))) | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins)))))
	case 41, 43, 45:
		return (live | (alWrap(alShl(1, nth(1, ins))) | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins))))))
	case 52:
		return ((live & (131071 ^ 4)) | 1)
	case 54, 55:
		return (live | 194)
	case 56, 77, 78, 139:
		return ((live & (131071 ^ alWrap(alShl(1, nth(1, ins))))) | alWrap(alShl(1, nth(2, ins))))
	case 57, 58, 67:
		return (live | (2 | alWrap(alShl(1, nth(1, ins)))))
	case 63, 64:
		return ((live & (131071 ^ 5)) | (1 | alWrap(alShl(1, nth(1, ins)))))
	case 65, 66:
		return (live | (5 | alWrap(alShl(1, nth(1, ins)))))
	case 68:
		return (live & (131071 ^ 5))
	case 69:
		return ((live & (131071 ^ (65536 | alWrap(alShl(1, nth(1, ins)))))) | alWrap(alShl(1, nth(2, ins))))
	case 72, 73:
		return (live | (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(3, ins)))))
	case 74:
		return ((live & 65535) | (1 | (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(3, ins))))))
	case 76:
		return (live | (65536 | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins))))))
	case 140:
		return (live | (65536 | alWrap(alShl(1, nth(2, ins)))))
	case 142:
		return (live | alWrap(alShl(1, nth(1, ins))))
	case 145:
		return ((live & (131071 ^ alWrap(alShl(1, nth(2, ins))))) | alWrap(alShl(1, nth(3, ins))))
	case 150:
		return live
	case 91:
		return (live & 65535)
	case 81, 95, 97, 106, 111, 114, 121, 126, 127, 134, 171:
		return (live | alWrap(alShl(1, nth(2, ins))))
	case 96, 98, 107, 115, 122, 128, 151:
		return (live | alWrap(alShl(1, nth(1, ins))))
	case 82, 83, 85, 86, 87, 88, 89, 90, 94, 99, 100, 101, 102, 105, 108, 109, 110, 112, 113, 116, 117, 118, 119, 123, 124, 125, 129, 130, 131, 133, 152, 153, 154, 155, 156, 157, 158, 159, 160, 161, 162, 164, 165, 166, 167, 168, 169, 170, 172, 173, 174, 175, 176:
		return live
	default:
		return 131071
	}
}

// Summarize a straight-line basic-block body (reversed, excluding trailing terminator) in one O(|blk|) pass,
// returning a packed fixnum `(fxor blk-use (fxshl blk-kill 17))` for O(1)-per-block fixpoint iteration (calls read
// the GC root registers exactly as in xa-be-x64-lv-step).
func xaBeX64LvBodyUd(revBody any, u any, k any, callArityM any) any {
	if (revBody == nil) {
		return (u | alWrap(alShl(k, 17)))
	} else {
		ins := alHead(revBody)
		op := alHead(ins)
		rem := alTail(revBody)
		__xar_case_k := op
		switch __xar_case_k {
		case 0, 51, 75, 150, 82, 83, 85, 86, 87, 88, 89, 90, 94, 99, 100, 101, 102, 105, 108, 109, 110, 112, 113, 116, 117, 118, 119, 123, 124, 125, 129, 130, 131, 133, 152, 153, 154, 155, 156, 157, 158, 159, 160, 161, 162, 164, 165, 166, 167, 168, 169, 170, 172, 173, 174, 175, 176:
			return xaBeX64LvBodyUd(rem, u, k, callArityM)
		case 9:
			tgt := nth(1, ins)
			if alEqual(tgt, "rt_tail_guard_chk") {
				return xaBeX64LvBodyUd(rem, 65535, (k | 65536), callArityM)
			} else {
				return xaBeX64LvBodyUd(
					rem,
					((u & 61496) | (49160 | xaBeX64LvCallUseMask(tgt, callArityM))),
					(k | 69575),
					callArityM,
				)
			}
		case 59:
			return xaBeX64LvBodyUd(
				rem,
				((u & 61496) | (63486 | alWrap(alShl(1, nth(1, ins))))),
				(k | 69575),
				callArityM,
			)
		case 1, 2, 14, 38, 56, 77, 78, 135, 139, 143:
			db := alWrap(alShl(1, nth(1, ins)))
			return xaBeX64LvBodyUd(
				rem,
				((u & (131071 ^ db)) | alWrap(alShl(1, nth(2, ins)))),
				(k | db),
				callArityM,
			)
		case 3, 39, 136, 144, 72, 73:
			return xaBeX64LvBodyUd(
				rem,
				(u | (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(3, ins))))),
				k,
				callArityM,
			)
		case 4, 15, 16, 70, 80, 84, 93, 132:
			db := alWrap(alShl(1, nth(1, ins)))
			return xaBeX64LvBodyUd(rem, (u & (131071 ^ db)), (k | db), callArityM)
		case 10, 13:
			return xaBeX64LvBodyUd(rem, ((u & 65535) | alWrap(alShl(1, nth(1, ins)))), (k | 65536), callArityM)
		case 11, 12, 31, 32, 33:
			db := alWrap(alShl(1, nth(1, ins)))
			if alTruthy(xaPeepNopP(ins)) {
				return xaBeX64LvBodyUd(rem, (u | db), k, callArityM)
			} else {
				return xaBeX64LvBodyUd(rem, ((u & 65535) | db), (k | 65536), callArityM)
			}
		case 17, 71, 79, 92:
			return xaBeX64LvBodyUd(rem, (u | alWrap(alShl(1, nth(2, ins)))), k, callArityM)
		case 18:
			return xaBeX64LvBodyUd(rem, (u | (16 | alWrap(alShl(1, nth(1, ins))))), k, callArityM)
		case 19:
			db := alWrap(alShl(1, nth(1, ins)))
			return xaBeX64LvBodyUd(rem, ((u & (131071 ^ db)) | 16), (k | db), callArityM)
		case 20:
			return xaBeX64LvBodyUd(rem, (u | 16), k, callArityM)
		case 22, 23, 24, 25, 26, 28:
			return xaBeX64LvBodyUd(
				rem,
				((u & 65535) | (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins))))),
				(k | 65536),
				callArityM,
			)
		case 27, 163:
			d := nth(1, ins)
			s := nth(2, ins)
			if (d == s) {
				db := (65536 | alWrap(alShl(1, d)))
				return xaBeX64LvBodyUd(rem, (u & (131071 ^ db)), (k | db), callArityM)
			} else {
				return xaBeX64LvBodyUd(
					rem,
					((u & 65535) | (alWrap(alShl(1, d)) | alWrap(alShl(1, s)))),
					(k | 65536),
					callArityM,
				)
			}
		case 29, 30:
			return xaBeX64LvBodyUd(
				rem,
				(u | (65536 | (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins)))))),
				k,
				callArityM,
			)
		case 34, 35, 36, 61, 62, 137, 138:
			return xaBeX64LvBodyUd(rem, (u | alWrap(alShl(1, nth(1, ins)))), k, callArityM)
		case 141:
			d := nth(1, ins)
			if (pairp(rem) && (alHead(alHead(rem)) == 140) && (nth(2, alHead(rem)) == d)) {
				db := alWrap(alShl(1, d))
				return xaBeX64LvBodyUd(alTail(rem), ((u & (131071 ^ db)) | 65536), (k | db), callArityM)
			} else {
				return xaBeX64LvBodyUd(rem, (u | alWrap(alShl(1, d))), k, callArityM)
			}
		case 142, 96, 98, 107, 115, 122, 128, 151:
			return xaBeX64LvBodyUd(rem, (u | alWrap(alShl(1, nth(1, ins)))), k, callArityM)
		case 37:
			return xaBeX64LvBodyUd(
				rem,
				(u | (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins))))),
				k,
				callArityM,
			)
		case 40, 42, 44, 120, 148:
			db := alWrap(alShl(1, nth(1, ins)))
			return xaBeX64LvBodyUd(
				rem,
				((u & (131071 ^ db)) | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins))))),
				(k | db),
				callArityM,
			)
		case 41, 43, 45:
			return xaBeX64LvBodyUd(
				rem,
				(u | (alWrap(alShl(1, nth(1, ins))) | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins)))))),
				k,
				callArityM,
			)
		case 52:
			return xaBeX64LvBodyUd(rem, ((u & (131071 ^ 4)) | 1), (k | 4), callArityM)
		case 54, 55:
			return xaBeX64LvBodyUd(rem, (u | 194), k, callArityM)
		case 57, 58, 67:
			return xaBeX64LvBodyUd(rem, (u | (2 | alWrap(alShl(1, nth(1, ins))))), k, callArityM)
		case 63, 64:
			return xaBeX64LvBodyUd(
				rem,
				((u & (131071 ^ 5)) | (1 | alWrap(alShl(1, nth(1, ins))))),
				(k | 5),
				callArityM,
			)
		case 65, 66:
			return xaBeX64LvBodyUd(rem, (u | (5 | alWrap(alShl(1, nth(1, ins))))), k, callArityM)
		case 68:
			return xaBeX64LvBodyUd(rem, (u & (131071 ^ 5)), (k | 5), callArityM)
		case 69:
			db := (65536 | alWrap(alShl(1, nth(1, ins))))
			return xaBeX64LvBodyUd(
				rem,
				((u & (131071 ^ db)) | alWrap(alShl(1, nth(2, ins)))),
				(k | db),
				callArityM,
			)
		case 74:
			return xaBeX64LvBodyUd(
				rem,
				((u & 65535) | (1 | (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(3, ins)))))),
				(k | 65536),
				callArityM,
			)
		case 76:
			return xaBeX64LvBodyUd(
				rem,
				(u | (65536 | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins)))))),
				k,
				callArityM,
			)
		case 140:
			return xaBeX64LvBodyUd(rem, (u | (65536 | alWrap(alShl(1, nth(2, ins))))), k, callArityM)
		case 145:
			db := alWrap(alShl(1, nth(2, ins)))
			return xaBeX64LvBodyUd(
				rem,
				((u & (131071 ^ db)) | alWrap(alShl(1, nth(3, ins)))),
				(k | db),
				callArityM,
			)
		case 91:
			return xaBeX64LvBodyUd(rem, (u & 65535), (k | 65536), callArityM)
		case 81, 95, 97, 106, 111, 114, 121, 126, 127, 134, 171:
			return xaBeX64LvBodyUd(rem, (u | alWrap(alShl(1, nth(2, ins)))), k, callArityM)
		default:
			return xaBeX64LvBodyUd(rem, 131071, k, callArityM)
		}
	}
}

// Split a flat x86-64 IR list into basic blocks at labels and unconditional terminators (keeping mid-block jccs
// inside their block to keep block counts small), dropping unreferenced local labels inline (preserving `cold-first`),
// tracking per-block `has-jcc-p` and whole-function `mv-ret-p` in a single pass.
func xaBeX64LvSplit(xs any, refM any, coldFirst any, bid any, curLbls any, curRev any, curJcc any, mvP any, blksAcc any, lblMap any) any {
	if (xs == nil) {
		bFinal := func() any { if ((curLbls == nil) && (curRev == nil)) { return blksAcc }; return alCons([]any{bid, reverse(curLbls), curRev, nil, curJcc}, blksAcc) }()
		return []any{reverse(bFinal), lblMap, mvP}
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (op == 0) {
			lbl := nth(1, ins)
			if ((!(refM == nil)) &&
				alTruthy(xaBeX64PeepLocalLblP(lbl)) &&
				(!(alHas(refM, lbl))) &&
				(!(alEqual(ins, coldFirst)))) {
				return xaBeX64LvSplit(alTail(xs), refM, coldFirst, bid, curLbls, curRev, curJcc, mvP, blksAcc, lblMap)
			} else if (curRev == nil) {
				return xaBeX64LvSplit(
					alTail(xs),
					refM,
					coldFirst,
					bid,
					alCons(ins, curLbls),
					nil,
					nil,
					mvP,
					blksAcc,
					alPut(lblMap, lbl, bid),
				)
			} else {
				nbid := alWrap((bid + 1))
				return xaBeX64LvSplit(
					alTail(xs),
					refM,
					coldFirst,
					nbid,
					[]any{ins},
					nil,
					nil,
					mvP,
					alCons([]any{bid, reverse(curLbls), curRev, true, curJcc}, blksAcc),
					alPut(lblMap, lbl, nbid),
				)
			}
		} else if ((op == 7) || (op == 8) || (op == 21) || (op == 60)) {
			nbid := alWrap((bid + 1))
			return xaBeX64LvSplit(
				alTail(xs),
				refM,
				coldFirst,
				nbid,
				nil,
				nil,
				nil,
				mvP,
				alCons([]any{bid, reverse(curLbls), alCons(ins, curRev), nil, curJcc}, blksAcc),
				lblMap,
			)
		} else if ((op == 5) || (op == 6)) {
			return xaBeX64LvSplit(
				alTail(xs),
				refM,
				coldFirst,
				bid,
				curLbls,
				alCons(ins, curRev),
				true,
				mvP,
				blksAcc,
				lblMap,
			)
		} else {
			mv1 := alOr(
				mvP,
				func() any {
					return (((op == 71) && ((nth(1, ins) == 216) || (nth(1, ins) == 224))) ||
						((op == 70) && (nth(2, ins) == 224)))
				},
			)
			return xaBeX64LvSplit(
				alTail(xs),
				refM,
				coldFirst,
				bid,
				curLbls,
				alCons(ins, curRev),
				curJcc,
				mv1,
				blksAcc,
				lblMap,
			)
		}
	}
}

// Walk one block's reversed instruction list backward to compute its live-in 17-bit mask (for blocks with mid-block jccs).
// Treats adjacent `(140 cc r); (141 r)` (`setcc` + `movzx-rb`) as a complete 64-bit kill of `r` reading only RFLAGS.
func xaBeX64LvBlkIn(revInsts any, live any, lblToBid any, liveInM any, callArityM any, retMask any) any {
	if (revInsts == nil) {
		return live
	} else {
		ins := alHead(revInsts)
		rem := alTail(revInsts)
		if ((alHead(ins) == 141) &&
			pairp(rem) &&
			(alHead(alHead(rem)) == 140) &&
			(nth(2, alHead(rem)) == nth(1, ins))) {
			return xaBeX64LvBlkIn(
				alTail(rem),
				((live & (131071 ^ alWrap(alShl(1, nth(1, ins))))) | 65536),
				lblToBid,
				liveInM,
				callArityM,
				retMask,
			)
		} else {
			return xaBeX64LvBlkIn(
				rem,
				xaBeX64LvStep(ins, live, lblToBid, liveInM, callArityM, retMask),
				lblToBid,
				liveInM,
				callArityM,
				retMask,
			)
		}
	}
}

// Precompute per-block `(blk-use, blk-kill, term-kind, term-arg)` summaries for blocks without mid-block jccs so
// fixpoint sweeps run in O(1)/block; blocks with mid-block jccs use `term-kind = 4` (`lv-blk-in`).
func xaBeX64LvPrepBlks(blksList any, lblToBid any, callArityM any, retMask any, acc any) any {
	if (blksList == nil) {
		return xaAirListToVec(reverse(acc))
	} else {
		b := alHead(blksList)
		revInsts := alAt(b, 2)
		ftP := alAt(b, 3)
		hasJcc := alAt(b, 4)
		if alTruthy(hasJcc) {
			return xaBeX64LvPrepBlks(
				alTail(blksList),
				lblToBid,
				callArityM,
				retMask,
				alCons([]any{alAt(b, 0), alAt(b, 1), revInsts, ftP, 0, 0, 4, 0}, acc),
			)
		} else {
			lastIns := func() any { if pairp(revInsts) { return alHead(revInsts) }; return nil }()
			lop := func() any { if (lastIns == nil) { return -1 }; return alHead(lastIns) }()
			if ((lop == 7) || (lop == 8)) {
				tgt := nth(1, lastIns)
				tbid := alGet(lblToBid, tgt)
				uk := xaBeX64LvBodyUd(alTail(revInsts), 0, 0, callArityM)
				if (!(tbid == nil)) {
					return xaBeX64LvPrepBlks(
						alTail(blksList),
						lblToBid,
						callArityM,
						retMask,
						alCons([]any{alAt(b, 0), alAt(b, 1), revInsts, nil, (uk & 131071), alShr(uk, 17), 2, tbid}, acc),
					)
				} else {
					return xaBeX64LvPrepBlks(
						alTail(blksList),
						lblToBid,
						callArityM,
						retMask,
						alCons([]any{
							alAt(b, 0),
							alAt(b, 1),
							revInsts,
							nil,
							(uk & 131071),
							alShr(uk, 17),
							3,
							((retMask & 49160) | xaBeX64LvCallUseMask(tgt, callArityM)),
						}, acc),
					)
				}
			} else if (lop == 21) {
				uk := xaBeX64LvBodyUd(alTail(revInsts), 0, 0, callArityM)
				return xaBeX64LvPrepBlks(
					alTail(blksList),
					lblToBid,
					callArityM,
					retMask,
					alCons([]any{alAt(b, 0), alAt(b, 1), revInsts, nil, (uk & 131071), alShr(uk, 17), 3, retMask}, acc),
				)
			} else if (lop == 60) {
				uk := xaBeX64LvBodyUd(alTail(revInsts), 0, 0, callArityM)
				return xaBeX64LvPrepBlks(
					alTail(blksList),
					lblToBid,
					callArityM,
					retMask,
					alCons([]any{alAt(b, 0), alAt(b, 1), revInsts, nil, (uk & 131071), alShr(uk, 17), 3, 65535}, acc),
				)
			} else {
				uk := xaBeX64LvBodyUd(revInsts, 0, 0, callArityM)
				return xaBeX64LvPrepBlks(
					alTail(blksList),
					lblToBid,
					callArityM,
					retMask,
					alCons([]any{alAt(b, 0), alAt(b, 1), revInsts, ftP, (uk & 131071), alShr(uk, 17), 0, 0}, acc),
				)
			}
		}
	}
}

// One backward sweep over blocks `nb-1 .. 0` using O(1) summaries for straight-line blocks and `lv-blk-in` for jcc blocks.
func xaBeX64LvSweep(blks any, i any, nb any, lblToBid any, liveInM any, callArityM any, retMask any, chg any) any {
	if (i < 0) {
		return alCons(liveInM, chg)
	} else {
		blk := alVecRef(blks, i)
		ftP := alAt(blk, 3)
		tk := alAt(blk, 6)
		ftRaw := func() any { if (alTruthy(ftP) && (alWrap((i + 1)) < nb)) { return alGet(liveInM, alWrap((i + 1))) }; return nil }()
		ftIn := func() any { if (ftRaw == nil) { return 0 }; return ftRaw }()
		oldRaw := alGet(liveInM, i)
		oldIn := func() any { if (oldRaw == nil) { return 0 }; return oldRaw }()
		newIn := func() any {
			if (tk == 4) {
				return xaBeX64LvBlkIn(alAt(blk, 2), ftIn, lblToBid, liveInM, callArityM, retMask)
			} else {
				ta := alAt(blk, 7)
				liveTerm := func() any {
					__xar_case_k := tk
					switch __xar_case_k {
					case 0:
						return ftIn
					case 2:
						tr := alGet(liveInM, ta)
						if (tr == nil) {
							return 0
						} else {
							return tr
						}
					default:
						return ta
					}
				}()
				return (alAt(blk, 4) | (liveTerm & (131071 ^ alAt(blk, 5))))
			}
		}()
		if (newIn == oldIn) {
			return xaBeX64LvSweep(blks, alWrap((i - 1)), nb, lblToBid, liveInM, callArityM, retMask, chg)
		} else {
			return xaBeX64LvSweep(
				blks,
				alWrap((i - 1)),
				nb,
				lblToBid,
				alPut(liveInM, i, newIn),
				callArityM,
				retMask,
				true,
			)
		}
	}
}

// Run backward liveness fixpoint (bounded at 24 iterations; returns nil on non-convergence to fail closed).
func xaBeX64LvSolve(blks any, nb any, lblToBid any, liveInM any, callArityM any, retMask any, iter any) any {
	if (iter >= 24) {
		return nil
	} else {
		sr := xaBeX64LvSweep(blks, alWrap((nb - 1)), nb, lblToBid, liveInM, callArityM, retMask, nil)
		if alTruthy(alTail(sr)) {
			return xaBeX64LvSolve(blks, nb, lblToBid, alHead(sr), callArityM, retMask, alWrap((iter + 1)))
		} else {
			return alHead(sr)
		}
	}
}

// Check whether `ins` is a pure single-GPR-defining instruction safe to delete when its destination is dead
// (respecting stack-only loads for non-faulting safety and requiring flags dead for flag-setting ops).
func xaBeX64LvDeadDefP(ins any, live any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 1, 4, 14, 15, 16, 56, 70, 141, 148:
		d := nth(1, ins)
		return ((!(d == 4)) && (!(d == 5)) && ((live & alWrap(alShl(1, d))) == 0))
	case 76, 140, 145:
		d := nth(2, ins)
		return ((!(d == 4)) && (!(d == 5)) && ((live & alWrap(alShl(1, d))) == 0))
	case 2, 38, 135, 143:
		d := nth(1, ins)
		return ((nth(2, ins) == 5) && (!(d == 4)) && (!(d == 5)) && ((live & alWrap(alShl(1, d))) == 0))
	case 11, 12, 23, 24, 25, 26, 27, 31, 32, 33, 34, 35, 36, 37, 61, 62, 69, 77, 137, 138, 163:
		d := nth(1, ins)
		return ((!(d == 4)) && (!(d == 5)) && ((live & alWrap(alShl(1, d))) == 0) && ((live & 65536) == 0))
	default:
		return nil
	}
}

// Retarget a single-def producer instruction's destination GPR from `r` to `dst`, returning the rewritten
// instruction (or `'drop` if `(1 dst dst)`), or nil when `ins` is not a retargetable producer of `r`.
func xaBeX64LvRetargetProd(ins any, r any, dst any, flagFreeOnlyP any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 1:
		if (nth(1, ins) == r) {
			if (dst == nth(2, ins)) {
				return alSym("drop")
			} else {
				return []any{1, dst, nth(2, ins)}
			}
		} else {
			return nil
		}
	case 4, 15, 16, 56, 70, 80, 84, 93, 132:
		if (nth(1, ins) == r) {
			return []any{op, dst, nth(2, ins)}
		} else {
			return nil
		}
	case 2, 14, 38, 135, 143:
		if (nth(1, ins) == r) {
			return []any{op, dst, nth(2, ins), nth(3, ins)}
		} else {
			return nil
		}
	case 145:
		if (nth(2, ins) == r) {
			return []any{145, nth(1, ins), dst, nth(3, ins)}
		} else {
			return nil
		}
	case 148:
		if (nth(1, ins) == r) {
			return []any{148, dst, nth(2, ins), nth(3, ins), nth(4, ins), nth(5, ins)}
		} else {
			return nil
		}
	case 40, 42, 44, 120:
		if (nth(1, ins) == r) {
			t4 := alTail(alTail(alTail(alTail(ins))))
			if pairp(t4) {
				return []any{op, dst, nth(2, ins), nth(3, ins), alHead(t4)}
			} else {
				return []any{op, dst, nth(2, ins), nth(3, ins)}
			}
		} else {
			return nil
		}
	case 163:
		if ((!alTruthy(flagFreeOnlyP)) && (nth(1, ins) == r) && (nth(2, ins) == r)) {
			return []any{163, dst, dst}
		} else {
			return nil
		}
	case 69, 78, 139:
		if ((!alTruthy(flagFreeOnlyP)) && (nth(1, ins) == r)) {
			return []any{op, dst, nth(2, ins)}
		} else {
			return nil
		}
	case 77:
		if ((!alTruthy(flagFreeOnlyP)) && (nth(1, ins) == r)) {
			return []any{77, dst, nth(2, ins), nth(3, ins)}
		} else {
			return nil
		}
	default:
		return nil
	}
}

// Retarget a 2-op read-modify-write ALU instruction on `r` to operate on `dst` (when `dst` is not its rhs).
func xaBeX64LvRetargetRmw(ins any, r any, dst any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 11, 12, 31, 32, 33, 34, 35, 36:
		if (nth(1, ins) == r) {
			return []any{op, dst, nth(2, ins)}
		} else {
			return nil
		}
	case 61, 62:
		if (nth(1, ins) == r) {
			return []any{op, dst}
		} else {
			return nil
		}
	case 23, 24, 25, 26, 27, 37:
		if ((nth(1, ins) == r) && (!(nth(2, ins) == dst))) {
			return []any{op, dst, func() any { if (nth(2, ins) == r) { return dst }; return nth(2, ins) }()}
		} else {
			return nil
		}
	default:
		return nil
	}
}

// Extract the read GPR bitmask of a flag-free producer instruction (for 1-instruction commute hazard check).
func xaBeX64LvProdUseMask(ins any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case 1, 2, 14, 38, 56, 135, 143:
		return alWrap(alShl(1, nth(2, ins)))
	case 145:
		return alWrap(alShl(1, nth(3, ins)))
	case 40, 42, 44, 120, 148:
		return (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins))))
	default:
		return 0
	}
}

// Fold `(14 r base disp)` into a directly following memory op `ins1` whose base is `r` (when `r` is dead after `ins1`,
// even when `dst != r`), returning the folded memory op or nil.
func xaBeX64LvFoldLeaMem(r any, base any, disp any, ins1 any) any {
	op1 := alHead(ins1)
	if (((op1 == 2) || (op1 == 38) || (op1 == 135) || (op1 == 143)) && (nth(2, ins1) == r)) {
		sum := (disp + nth(3, ins1))
		if (alTruthy(xaBeX64I32Fits(sum)) && (!((base == 5) && (sum < 0)))) {
			return []any{op1, nth(1, ins1), base, sum}
		} else {
			return nil
		}
	} else if (((op1 == 3) || (op1 == 39) || (op1 == 136) || (op1 == 144)) &&
		(nth(1, ins1) == r) &&
		(!(nth(3, ins1) == r))) {
		sum := (disp + nth(2, ins1))
		if (alTruthy(xaBeX64I32Fits(sum)) && (!((base == 5) && (sum < 0)))) {
			return []any{op1, base, sum, nth(3, ins1)}
		} else {
			return nil
		}
	} else if (((op1 == 40) || (op1 == 42) || (op1 == 44) || (op1 == 120)) &&
		(nth(2, ins1) == r) &&
		(!(nth(3, ins1) == r)) &&
		alTruthy(xaBeX64SibRegsOkP(base, nth(3, ins1)))) {
		t4 := alTail(alTail(alTail(alTail(ins1))))
		disp2 := func() any { if pairp(t4) { return alHead(t4) }; return 0 }()
		sum := (disp + disp2)
		if (alTruthy(xaBeX64I32Fits(sum)) && (!((base == 5) && (sum < 0)))) {
			if (sum == 0) {
				return []any{op1, nth(1, ins1), base, nth(3, ins1)}
			} else {
				return []any{op1, nth(1, ins1), base, nth(3, ins1), sum}
			}
		} else {
			return nil
		}
	} else if (((op1 == 41) || (op1 == 43) || (op1 == 45)) &&
		(nth(1, ins1) == r) &&
		(!(nth(2, ins1) == r)) &&
		(!(nth(3, ins1) == r)) &&
		alTruthy(xaBeX64SibRegsOkP(base, nth(2, ins1)))) {
		t4 := alTail(alTail(alTail(alTail(ins1))))
		disp2 := func() any { if pairp(t4) { return alHead(t4) }; return 0 }()
		sum := (disp + disp2)
		if (alTruthy(xaBeX64I32Fits(sum)) && (!((base == 5) && (sum < 0)))) {
			if (sum == 0) {
				return []any{op1, base, nth(2, ins1), nth(3, ins1)}
			} else {
				return []any{op1, base, nth(2, ins1), nth(3, ins1), sum}
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Check whether a flag-free instruction `ins` touches (reads or writes) register `r` (for `setcc+cmovcc` collapse).
func xaBeX64LvTranspTouchesP(ins any, r any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 4, 15, 16:
		return (nth(1, ins) == r)
	case 1, 2, 14, 38, 135, 143:
		return ((nth(1, ins) == r) || (nth(2, ins) == r))
	case 148:
		return ((nth(1, ins) == r) || (nth(2, ins) == r) || (nth(3, ins) == r))
	default:
		return true
	}
}

// Check whether `ins` is a pure flag-free GPR/load op safe to keep across `setcc+movzx+test+cmovcc` collapse.
func xaBeX64LvCmovTranspP(ins any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case 1, 2, 4, 14, 15, 16, 38, 135, 143, 148:
		return true
	default:
		return nil
	}
}

// Scan up to `rem` flag-transparent instructions after `test r, r` to find a `(76 "e"|"ne" dst src)` with flags dead.
func xaBeX64LvFindCmovPost(xs any, ls any, rem any, postAcc any) any {
	if (xs == nil) {
		return nil
	} else {
		x := alHead(xs)
		lx := alHead(ls)
		op := alHead(x)
		if ((op == 76) && (alEqual(nth(1, x), "e") || alEqual(nth(1, x), "ne")) && ((lx & 65536) == 0)) {
			return []any{reverse(postAcc), x, lx, alTail(xs), alTail(ls)}
		} else if ((rem > 0) && alTruthy(xaBeX64LvCmovTranspP(x))) {
			return xaBeX64LvFindCmovPost(alTail(xs), alTail(ls), alWrap((rem - 1)), alCons(x, postAcc))
		} else {
			return nil
		}
	}
}

// Scan up to `rem` flag-transparent instructions (not touching `r`) after `movzx-rb r` to find `(28 r r)` + `cmovcc`.
func xaBeX64LvFindCmovPre(r any, xs any, ls any, rem any, preAcc any) any {
	if (xs == nil) {
		return nil
	} else {
		x := alHead(xs)
		lx := alHead(ls)
		op := alHead(x)
		if ((op == 28) && (nth(1, x) == r) && (nth(2, x) == r) && ((lx & alWrap(alShl(1, r))) == 0)) {
			post := xaBeX64LvFindCmovPost(alTail(xs), alTail(ls), 2, nil)
			if (post == nil) {
				return nil
			} else {
				return alCons(reverse(preAcc), post)
			}
		} else if ((rem > 0) && alTruthy(xaBeX64LvCmovTranspP(x)) && (!(alTruthy(xaBeX64LvTranspTouchesP(x, r))))) {
			return xaBeX64LvFindCmovPre(r, alTail(xs), alTail(ls), alWrap((rem - 1)), alCons(x, preAcc))
		} else {
			return nil
		}
	}
}

// Prepend a reversed list of rewritten instructions onto `(out . out-lives)` recomputing exact live-after masks.
func xaBeX64LvPrependRewritten(revXs any, live any, out any, outLives any, lblToBid any, liveInM any, callArityM any, retMask any) any {
	if (revXs == nil) {
		return []any{live, out, outLives}
	} else {
		x := alHead(revXs)
		nl := xaBeX64LvStep(x, live, lblToBid, liveInM, callArityM, retMask)
		return xaBeX64LvPrependRewritten(
			alTail(revXs),
			nl,
			alCons(x, out),
			alCons(live, outLives),
			lblToBid,
			liveInM,
			callArityM,
			retMask,
		)
	}
}

// Return the bitmask of GPRs read or written by a straight-line instruction allowed inside spill-cache promotion, or -1 if disallowed.
func xaBeX64LvScRwMask(ins any, off any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 1, 22, 23, 24, 25, 26, 27, 28, 37, 56, 77, 163:
		return (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins))))
	case 4, 10, 11, 12, 13, 15, 16, 31, 32, 33, 34, 35, 36, 61, 62, 70, 141:
		return alWrap(alShl(1, nth(1, ins)))
	case 71:
		return alWrap(alShl(1, nth(2, ins)))
	case 150:
		return 0
	case 2, 38, 135, 143:
		return (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins))))
	case 14:
		if ((nth(2, ins) == 5) && (nth(3, ins) < 0)) {
			return -1
		} else {
			return (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins))))
		}
	case 3, 39, 136, 144:
		if ((nth(1, ins) == 5) && (nth(2, ins) <= alWrap((off + 7))) && (nth(2, ins) >= alWrap((off - 7)))) {
			return -1
		} else {
			return (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(3, ins))))
		}
	case 142:
		if ((nth(1, ins) == 5) && (nth(2, ins) <= alWrap((off + 7))) && (nth(2, ins) >= alWrap((off - 7)))) {
			return -1
		} else {
			return alWrap(alShl(1, nth(1, ins)))
		}
	case 40, 42, 44, 120:
		return (alWrap(alShl(1, nth(1, ins))) | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins)))))
	case 148:
		if ((nth(2, ins) == 5) && (nth(5, ins) < 0)) {
			return -1
		} else {
			return (alWrap(alShl(1, nth(1, ins))) | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins)))))
		}
	case 41, 43, 45:
		if (nth(1, ins) == 5) {
			return -1
		} else {
			return (alWrap(alShl(1, nth(1, ins))) | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins)))))
		}
	case 76:
		return (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins))))
	case 140:
		return alWrap(alShl(1, nth(2, ins)))
	case 145:
		return (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins))))
	default:
		return -1
	}
}

// Pick a free caller-saved GPR from `(10 0 1 2 6 7 8 9)` not set in `busy-m`, preferring `pref` when eligible.
func xaBeX64LvPickFreeSc(pref any, busyM any, cands any) any {
	if ((pref >= 0) &&
		((pref == 0) ||
			(pref == 1) ||
			(pref == 2) ||
			(pref == 6) ||
			(pref == 7) ||
			(pref == 8) ||
			(pref == 9) ||
			(pref == 10)) &&
		((busyM & alWrap(alShl(1, pref))) == 0)) {
		return pref
	} else if (cands == nil) {
		return -1
	} else if ((busyM & alWrap(alShl(1, alHead(cands)))) == 0) {
		return alHead(cands)
	} else {
		return xaBeX64LvPickFreeSc(-1, busyM, alTail(cands))
	}
}

// Scan up to `steps` straight-line instructions after `(3 5 off 11)` for a reload `(2 r_use 5 off)` where a free
// caller-saved GPR can cache `[rbp+off]` in place of `r11`, avoiding the store-to-load reload stall.
func xaBeX64LvScFind(xs any, ls any, off any, steps any, busyM any, midRev any) any {
	if ((xs == nil) || (steps <= 0)) {
		return nil
	} else {
		x := alHead(xs)
		lx := alHead(ls)
		xop := alHead(x)
		if ((xop == 2) &&
			(nth(2, x) == 5) &&
			(nth(3, x) == off) &&
			(!(nth(1, x) == 4)) &&
			(!(nth(1, x) == 5))) {
			rUse := nth(1, x)
			rf := xaBeX64LvPickFreeSc(rUse, busyM, []any{10, 0, 1, 2, 6, 7, 8, 9})
			if (rf < 0) {
				return nil
			} else {
				return []any{rf, rUse, midRev, lx, alTail(xs), alTail(ls)}
			}
		} else {
			rw := xaBeX64LvScRwMask(x, off)
			if (rw < 0) {
				return nil
			} else {
				return xaBeX64LvScFind(
					alTail(xs),
					alTail(ls),
					off,
					alWrap((steps - 1)),
					(busyM | (lx | rw)),
					alCons(x, midRev),
				)
			}
		}
	}
}

// Try Rule 5/5b/5c/6 when the next emitted instruction `o0` is a register move `(1 dst r)` with `r` dead in `l0`,
// returning `(list next-rem nlive new-out new-lives)` or nil.
func xaBeX64LvTryMovNext(ins any, op any, rem any, o0 any, l0 any, out any, outLives any, lblToBid any, liveInM any, callArityM any, retMask any) any {
	dst := nth(1, o0)
	r := nth(2, o0)
	if ((dst == r) ||
		(dst == 4) ||
		(dst == 5) ||
		(r == 4) ||
		(r == 5) ||
		(!((l0 & alWrap(alShl(1, r))) == 0))) {
		return nil
	} else {
		rw1 := xaBeX64LvRetargetProd(ins, r, dst, nil)
		if (!(rw1 == nil)) {
			if alEq(rw1, alSym("drop")) {
				return []any{rem, l0, alTail(out), alTail(outLives)}
			} else {
				nlive := xaBeX64LvStep(rw1, l0, lblToBid, liveInM, callArityM, retMask)
				return []any{rem, nlive, alCons(rw1, alTail(out)), alCons(l0, alTail(outLives))}
			}
		} else if (((op == 23) || (op == 25) || (op == 26) || (op == 27) || (op == 37)) &&
			(nth(1, ins) == r) &&
			(nth(2, ins) == dst)) {
			nins := []any{op, dst, r}
			nlive := xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask)
			return []any{rem, nlive, alCons(nins, alTail(out)), alCons(l0, alTail(outLives))}
		} else if (((op == 11) || (op == 12)) &&
			(nth(1, ins) == r) &&
			((l0 & 65536) == 0) &&
			alTruthy(func() any {
				disp := func() any { if (op == 11) { return nth(2, ins) }; return alWrap((0 - nth(2, ins))) }()
				return xaBeX64I32Fits(disp)
			}())) {
			disp := func() any { if (op == 11) { return nth(2, ins) }; return alWrap((0 - nth(2, ins))) }()
			nins := func() any { if (disp == 0) { return []any{1, dst, r} }; return []any{14, dst, r, disp} }()
			nlive := xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask)
			return []any{rem, nlive, alCons(nins, alTail(out)), alCons(l0, alTail(outLives))}
		} else if ((op == 23) &&
			(nth(1, ins) == r) &&
			((l0 & 65536) == 0) &&
			alTruthy(func() any {
				s := nth(2, ins)
				return ((!(s == 4)) && (!(s == 5)) && ((!((r & 7) == 4)) || (!((s & 7) == 4))))
			}())) {
			s := nth(2, ins)
			swp := ((s & 7) == 4)
			nins := []any{
				148,
				dst,
				func() any { if alTruthy(swp) { return s }; return r }(),
				func() any { if alTruthy(swp) { return r }; return s }(),
				0,
				0,
			}
			nlive := xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask)
			return []any{rem, nlive, alCons(nins, alTail(out)), alCons(l0, alTail(outLives))}
		} else if pairp(rem) {
			aluRw := xaBeX64LvRetargetRmw(ins, r, dst)
			if (aluRw == nil) {
				return nil
			} else {
				prodRw := xaBeX64LvRetargetProd(alHead(rem), r, dst, nil)
				if (prodRw == nil) {
					return nil
				} else {
					lMid := xaBeX64LvStep(aluRw, l0, lblToBid, liveInM, callArityM, retMask)
					if alEq(prodRw, alSym("drop")) {
						return []any{alTail(rem), lMid, alCons(aluRw, alTail(out)), alCons(l0, alTail(outLives))}
					} else {
						lPre := xaBeX64LvStep(prodRw, lMid, lblToBid, liveInM, callArityM, retMask)
						return []any{
							alTail(rem),
							lPre,
							alCons(prodRw, alCons(aluRw, alTail(out))),
							alCons(lMid, alCons(l0, alTail(outLives))),
						}
					}
				}
			}
		} else {
			return nil
		}
	}
}

// Try Rule 5d/7 (1-instruction commute past `o0` into `o1 = (1 dst r)` with `r` dead in `l1`),
// returning `(list nlive new-out new-lives)` or nil.
func xaBeX64LvTryMovNext2(ins any, op any, o0 any, o1 any, l1 any, out any, outLives any, lblToBid any, liveInM any, callArityM any, retMask any) any {
	op0 := alHead(o0)
	dst := nth(1, o1)
	r := nth(2, o1)
	if ((dst == r) ||
		(dst == 4) ||
		(dst == 5) ||
		(r == 4) ||
		(r == 5) ||
		(!((l1 & alWrap(alShl(1, r))) == 0))) {
		return nil
	} else if (((op == 11) || (op == 12)) &&
		(nth(1, ins) == r) &&
		((l1 & 65536) == 0) &&
		((op0 == 1) || (op0 == 2) || (op0 == 4) || (op0 == 14)) &&
		(!(nth(1, o0) == r)) &&
		(!(nth(1, o0) == dst)) &&
		((op0 == 4) || (!(nth(2, o0) == r))) &&
		alTruthy(xaBeX64I32Fits(func() any { if (op == 11) { return nth(2, ins) }; return alWrap((0 - nth(2, ins))) }()))) {
		disp := func() any { if (op == 11) { return nth(2, ins) }; return alWrap((0 - nth(2, ins))) }()
		nins := func() any { if (disp == 0) { return []any{1, dst, r} }; return []any{14, dst, r, disp} }()
		lMid := xaBeX64LvStep(nins, l1, lblToBid, liveInM, callArityM, retMask)
		nlive := xaBeX64LvStep(o0, lMid, lblToBid, liveInM, callArityM, retMask)
		return []any{
			nlive,
			alCons(o0, alCons(nins, alTail(alTail(out)))),
			alCons(lMid, alCons(l1, alTail(alTail(outLives)))),
		}
	} else if ((op0 == 1) || (op0 == 4) || (op0 == 14)) {
		rw := xaBeX64LvRetargetProd(ins, r, dst, true)
		if (rw == nil) {
			return nil
		} else {
			d0 := nth(1, o0)
			u0 := func() any { if (op0 == 4) { return 0 }; return alWrap(alShl(1, nth(2, o0))) }()
			uins := xaBeX64LvProdUseMask(ins)
			if (((u0 & alWrap(alShl(1, r))) == 0) &&
				((alWrap(alShl(1, d0)) & ((alWrap(alShl(1, r)) | alWrap(alShl(1, dst))) | uins)) == 0)) {
				rest2 := alTail(alTail(out))
				rest2L := alTail(alTail(outLives))
				if alEq(rw, alSym("drop")) {
					nlive := xaBeX64LvStep(o0, l1, lblToBid, liveInM, callArityM, retMask)
					return []any{nlive, alCons(o0, rest2), alCons(l1, rest2L)}
				} else {
					lMid := xaBeX64LvStep(rw, l1, lblToBid, liveInM, callArityM, retMask)
					nlive := xaBeX64LvStep(o0, lMid, lblToBid, liveInM, callArityM, retMask)
					return []any{nlive, alCons(o0, alCons(rw, rest2)), alCons(lMid, alCons(l1, rest2L))}
				}
			} else {
				return nil
			}
		}
	} else {
		return nil
	}
}

// Rewrite one basic block backwards using exact 17-bit liveness (`out-lives` parallels `out`, holding the exact
// live-after mask of each instruction in `out`): fast-dispatched dead-def deletion, zero-idiom `xor32`, dead-dst
// `and->test`, `setcc+movzx+test+jcc/cmovcc` collapse, `lea-rip`/`lea+mem` folding, `movzx+shl 3+cmp`, spill-cache
// promotion, commutative RMW-to-copy, `add/sub+mov -> lea`, and 1-op/2-op/commuted producer-to-copy retargeting.
func xaBeX64LvRewriteBlk(revInsts any, live any, out any, outLives any, lblToBid any, liveInM any, callArityM any, retMask any, safeSlotMin any) any {
	if (revInsts == nil) {
		return out
	} else {
		ins0 := alHead(revInsts)
		rem := alTail(revInsts)
		op0In := alHead(ins0)
		ins := func() any {
			if ((op0In == 4) && alEqual(nth(2, ins0), 0) && ((live & 65536) == 0)) {
				return []any{163, nth(1, ins0), nth(1, ins0)}
			} else if ((op0In == 31) &&
				(!(nth(1, ins0) == 4)) &&
				(!(nth(1, ins0) == 5)) &&
				(nth(2, ins0) >= 0) &&
				(nth(2, ins0) <= 127) &&
				((live & alWrap(alShl(1, nth(1, ins0)))) == 0) &&
				(!((live & 65536) == 0))) {
				return []any{13, nth(1, ins0), nth(2, ins0)}
			} else if ((op0In == 26) &&
				(!(nth(1, ins0) == 4)) &&
				(!(nth(1, ins0) == 5)) &&
				((live & alWrap(alShl(1, nth(1, ins0)))) == 0) &&
				(!((live & 65536) == 0))) {
				return []any{28, nth(1, ins0), nth(2, ins0)}
			} else if ((op0In == 77) &&
				((live & 65536) == 0) &&
				alTruthy(func() any {
					d := nth(1, ins0)
					s := nth(2, ins0)
					return ((!(d == 4)) &&
						(!(d == 5)) &&
						(!(s == 4)) &&
						(!(s == 5)) &&
						(!((s & 7) == 4)) &&
						(xaBeX64MulLeaSc(nth(3, ins0)) > 0))
				}())) {
				return []any{148, nth(1, ins0), nth(2, ins0), nth(2, ins0), xaBeX64MulLeaSc(nth(3, ins0)), 0}
			} else {
				return ins0
			}
		}()
		op := alHead(ins)
		if alTruthy(xaBeX64LvDeadDefP(ins, live)) {
			return xaBeX64LvRewriteBlk(
				rem,
				live,
				out,
				outLives,
				lblToBid,
				liveInM,
				callArityM,
				retMask,
				safeSlotMin,
			)
		} else if (out == nil) {
			nlive := xaBeX64LvStep(ins, live, lblToBid, liveInM, callArityM, retMask)
			return xaBeX64LvRewriteBlk(
				rem,
				nlive,
				alCons(ins, out),
				alCons(live, outLives),
				lblToBid,
				liveInM,
				callArityM,
				retMask,
				safeSlotMin,
			)
		} else {
			o0 := alHead(out)
			o0Op := alHead(o0)
			l0 := alHead(outLives)
			resSp := func() any {
				if ((o0Op == 3) &&
					(!(safeSlotMin == nil)) &&
					(nth(1, o0) == 5) &&
					(nth(3, o0) == 11) &&
					(nth(2, o0) < 0) &&
					(nth(2, o0) >= safeSlotMin) &&
					((l0 & 2048) == 0) &&
					(!(xaBeX64LvRetargetProd(ins, 11, 10, true) == nil))) {
					return xaBeX64LvScFind(alTail(out), alTail(outLives), nth(2, o0), 6, l0, nil)
				} else {
					return nil
				}
			}()
			if (!(resSp == nil)) {
				off := nth(2, o0)
				rf := nth(0, resSp)
				rUse := nth(1, resSp)
				midRev := nth(2, resSp)
				lLd := nth(3, resSp)
				tailO := nth(4, resSp)
				tailL := nth(5, resSp)
				insRw := xaBeX64LvRetargetProd(ins, 11, rf, true)
				o0Rw := []any{3, 5, off, rf}
				preRev := func() any { if (rf == rUse) { return midRev }; return alCons([]any{1, rUse, rf}, midRev) }()
				allRev := func() any {
					w0 := xaAppendFast(preRev, []any{o0Rw})
					if alEq(insRw, alSym("drop")) {
						return w0
					} else {
						return xaAppendFast(w0, []any{insRw})
					}
				}()
				res := xaBeX64LvPrependRewritten(allRev, lLd, tailO, tailL, lblToBid, liveInM, callArityM, retMask)
				return xaBeX64LvRewriteBlk(
					rem,
					nth(0, res),
					nth(1, res),
					nth(2, res),
					lblToBid,
					liveInM,
					callArityM,
					retMask,
					safeSlotMin,
				)
			} else {
				opHit := func() any {
					__xar_case_k := op
					switch __xar_case_k {
					case 140:
						if ((o0Op == 141) && (nth(1, o0) == nth(2, ins))) {
							r := nth(2, ins)
							if (pairp(alTail(out)) &&
								pairp(alTail(alTail(out))) &&
								alTruthy(func() any {
									o1 := nth(1, out)
									o2 := nth(2, out)
									l2 := nth(2, outLives)
									return alAnd(
										(((alHead(o1) == 28) && (nth(1, o1) == r) && (nth(2, o1) == r)) ||
											((alHead(o1) == 10) && (nth(1, o1) == r) && alEqual(nth(2, o1), 0))),
										func() any {
											return alAnd(
												((alHead(o2) == 5) || (alHead(o2) == 6)),
												func() any {
													return alAnd(
														(alEqual(nth(1, o2), "e") || alEqual(nth(1, o2), "ne")),
														func() any {
															return alAnd(
																((l2 & 65536) == 0),
																func() any {
																	return func() any {
																		tbid := alGet(lblToBid, nth(2, o2))
																		return alAnd(
																			(!(tbid == nil)),
																			func() any {
																				return func() any {
																					tr := alGet(liveInM, tbid)
																					return ((func() any { if (tr == nil) { return 0 }; return tr }() & 65536) == 0)
																				}()
																			},
																		)
																	}()
																},
															)
														},
													)
												},
											)
										},
									)
								}())) {
								o2 := nth(2, out)
								l1 := nth(1, outLives)
								l2 := nth(2, outLives)
								cc := nth(1, ins)
								effCc := func() any { if alEqual(nth(1, o2), "e") { return xaBeX64InvertCc(cc) }; return cc }()
								njcc := []any{alHead(o2), effCc, nth(2, o2)}
								tailO := alTail(alTail(alTail(out)))
								tailL := alTail(alTail(alTail(outLives)))
								if ((l1 & alWrap(alShl(1, r))) == 0) {
									nlive := xaBeX64LvStep(njcc, l2, lblToBid, liveInM, callArityM, retMask)
									return []any{rem, nlive, alCons(njcc, tailO), alCons(l2, tailL)}
								} else {
									lj := xaBeX64LvStep(njcc, l2, lblToBid, liveInM, callArityM, retMask)
									lzx := xaBeX64LvStep(o0, lj, lblToBid, liveInM, callArityM, retMask)
									nlive := ((lj & (131071 ^ alWrap(alShl(1, r)))) | 65536)
									return []any{
										rem,
										nlive,
										alCons(ins, alCons(o0, alCons(njcc, tailO))),
										alCons(lzx, alCons(lj, alCons(l2, tailL))),
									}
								}
							} else {
								m := xaBeX64LvFindCmovPre(r, alTail(out), alTail(outLives), 2, nil)
								if (m == nil) {
									return nil
								} else {
									preTs := nth(0, m)
									postTs := nth(1, m)
									cmov := nth(2, m)
									lCmov := nth(3, m)
									tailO := nth(4, m)
									tailL := nth(5, m)
									effCc := func() any { if alEqual(nth(1, cmov), "e") { return xaBeX64InvertCc(nth(1, ins)) }; return nth(1, ins) }()
									cmovRw := []any{76, effCc, nth(2, cmov), nth(3, cmov)}
									revSeq := alCons(cmovRw, xaAppendFast(reverse(postTs), reverse(preTs)))
									res := xaBeX64LvPrependRewritten(revSeq, lCmov, tailO, tailL, lblToBid, liveInM, callArityM, retMask)
									return []any{rem, nth(0, res), nth(1, res), nth(2, res)}
								}
							}
						} else {
							return nil
						}
					case 38, 40:
						if ((o0Op == 34) &&
							pairp(alTail(out)) &&
							alTruthy(func() any {
								r := nth(1, ins)
								o1 := nth(1, out)
								l1 := nth(1, outLives)
								return alAnd(
									(nth(1, o0) == r),
									func() any {
										return alAnd(
											(nth(2, o0) == 3),
											func() any {
												return alAnd(
													(alHead(o1) == 10),
													func() any {
														return alAnd(
															(nth(1, o1) == r),
															func() any {
																return alAnd(
																	func() any {
																		imm := nth(2, o1)
																		return (numberp(imm) && (imm >= 0) && (imm <= 2040) && ((imm & 7) == 0))
																	}(),
																	func() any {
																		return ((l1 & alWrap(alShl(1, r))) == 0)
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
							}())) {
							o1 := nth(1, out)
							l1 := nth(1, outLives)
							ncmp := []any{10, nth(1, o1), alShr(nth(2, o1), 3)}
							lMid := xaBeX64LvStep(ncmp, l1, lblToBid, liveInM, callArityM, retMask)
							nlive := xaBeX64LvStep(ins, lMid, lblToBid, liveInM, callArityM, retMask)
							return []any{
								rem,
								nlive,
								alCons(ins, alCons(ncmp, alTail(alTail(out)))),
								alCons(lMid, alCons(l1, alTail(alTail(outLives)))),
							}
						} else {
							return nil
						}
					case 15:
						r := nth(1, ins)
						if (((l0 & alWrap(alShl(1, r))) == 0) &&
							(((o0Op == 2) && (nth(2, o0) == r) && (nth(3, o0) == 0)) ||
								((o0Op == 3) &&
									(nth(1, o0) == r) &&
									(nth(2, o0) == 0) &&
									(!(nth(3, o0) == r)) &&
									(!(nth(3, o0) == 11)) &&
									((l0 & 2048) == 0)))) {
							lbl := nth(2, ins)
							nins := func() any { if (o0Op == 2) { return []any{16, nth(1, o0), lbl} }; return []any{17, lbl, nth(3, o0)} }()
							nlive := xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask)
							return []any{rem, nlive, alCons(nins, alTail(out)), alCons(l0, alTail(outLives))}
						} else {
							return nil
						}
					case 14:
						r := nth(1, ins)
						base := nth(2, ins)
						disp := nth(3, ins)
						f0 := func() any { if ((l0 & alWrap(alShl(1, r))) == 0) { return xaBeX64LvFoldLeaMem(r, base, disp, o0) }; return nil }()
						if (!(f0 == nil)) {
							nlive := xaBeX64LvStep(f0, l0, lblToBid, liveInM, callArityM, retMask)
							return []any{rem, nlive, alCons(f0, alTail(out)), alCons(l0, alTail(outLives))}
						} else if (pairp(alTail(out)) &&
							((nth(1, outLives) & alWrap(alShl(1, r))) == 0) &&
							((o0Op == 1) ||
								(o0Op == 2) ||
								(o0Op == 4) ||
								(o0Op == 14) ||
								(o0Op == 15) ||
								(o0Op == 16) ||
								(o0Op == 38) ||
								(o0Op == 135) ||
								(o0Op == 143)) &&
							(!(nth(1, o0) == r)) &&
							(!(nth(1, o0) == base)) &&
							((o0Op == 4) || (o0Op == 15) || (o0Op == 16) || (!(nth(2, o0) == r)))) {
							f1 := xaBeX64LvFoldLeaMem(r, base, disp, nth(1, out))
							if (f1 == nil) {
								return nil
							} else {
								l1 := nth(1, outLives)
								lMid := xaBeX64LvStep(f1, l1, lblToBid, liveInM, callArityM, retMask)
								nlive := xaBeX64LvStep(o0, lMid, lblToBid, liveInM, callArityM, retMask)
								return []any{
									rem,
									nlive,
									alCons(o0, alCons(f1, alTail(alTail(out)))),
									alCons(lMid, alCons(l1, alTail(alTail(outLives)))),
								}
							}
						} else {
							return nil
						}
					case 1:
						r := nth(1, ins)
						s := nth(2, ins)
						if ((!(r == s)) &&
							(!(r == 4)) &&
							(!(r == 5)) &&
							(!(s == 4)) &&
							(!(s == 5)) &&
							((l0 & alWrap(alShl(1, r))) == 0)) {
							nins := func() any {
								__xar_case_k_2 := o0Op
								switch __xar_case_k_2 {
								case 10, 13:
									if (nth(1, o0) == r) {
										return []any{o0Op, s, nth(2, o0)}
									} else {
										return nil
									}
								case 31:
									if ((nth(1, o0) == r) && alTruthy(xaBeX64I32Fits(nth(2, o0)))) {
										return []any{13, s, nth(2, o0)}
									} else {
										return nil
									}
								case 22, 28:
									if ((nth(1, o0) == r) || (nth(2, o0) == r)) {
										return []any{
											o0Op,
											func() any { if (nth(1, o0) == r) { return s }; return nth(1, o0) }(),
											func() any { if (nth(2, o0) == r) { return s }; return nth(2, o0) }(),
										}
									} else {
										return nil
									}
								case 2, 14, 38, 135, 143:
									if ((nth(2, o0) == r) && (!(nth(1, o0) == r))) {
										return []any{o0Op, nth(1, o0), s, nth(3, o0)}
									} else {
										return nil
									}
								case 3, 39, 136, 144:
									if ((nth(1, o0) == r) || (nth(3, o0) == r)) {
										return []any{
											o0Op,
											func() any { if (nth(1, o0) == r) { return s }; return nth(1, o0) }(),
											nth(2, o0),
											func() any { if (nth(3, o0) == r) { return s }; return nth(3, o0) }(),
										}
									} else {
										return nil
									}
								case 142:
									if (nth(1, o0) == r) {
										return []any{142, s, nth(2, o0), nth(3, o0)}
									} else {
										return nil
									}
								case 23, 24, 25, 26, 27, 37, 56, 69, 78, 139:
									if ((nth(2, o0) == r) && (!(nth(1, o0) == r))) {
										return []any{o0Op, nth(1, o0), s}
									} else {
										return nil
									}
								case 77:
									if ((nth(2, o0) == r) && (!(nth(1, o0) == r))) {
										return []any{77, nth(1, o0), s, nth(3, o0)}
									} else {
										return nil
									}
								case 76:
									if ((nth(3, o0) == r) && (!(nth(2, o0) == r))) {
										return []any{76, nth(1, o0), nth(2, o0), s}
									} else {
										return nil
									}
								case 145:
									if ((nth(3, o0) == r) && (!(nth(2, o0) == r))) {
										return []any{145, nth(1, o0), nth(2, o0), s}
									} else {
										return nil
									}
								case 17:
									if ((nth(2, o0) == r) && (!(s == 11))) {
										return []any{17, nth(1, o0), s}
									} else {
										return nil
									}
								case 71, 79, 92:
									if (nth(2, o0) == r) {
										return []any{o0Op, nth(1, o0), s}
									} else {
										return nil
									}
								case 81, 95, 97, 106, 111, 114, 121, 126, 127, 134, 171:
									if (nth(2, o0) == r) {
										return []any{o0Op, nth(1, o0), s, nth(3, o0)}
									} else {
										return nil
									}
								case 96, 98, 107, 115, 122, 128, 151:
									if (nth(1, o0) == r) {
										return []any{o0Op, s, nth(2, o0), nth(3, o0)}
									} else {
										return nil
									}
								default:
									return nil
								}
							}()
							if (nins == nil) {
								return nil
							} else {
								nlive := xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask)
								return []any{rem, nlive, alCons(nins, alTail(out)), alCons(l0, alTail(outLives))}
							}
						} else {
							return nil
						}
					default:
						return nil
					}
				}()
				if (!(opHit == nil)) {
					return xaBeX64LvRewriteBlk(
						nth(0, opHit),
						nth(1, opHit),
						nth(2, opHit),
						nth(3, opHit),
						lblToBid,
						liveInM,
						callArityM,
						retMask,
						safeSlotMin,
					)
				} else {
					mv1 := func() any { if (o0Op == 1) { return xaBeX64LvTryMovNext(ins, op, rem, o0, l0, out, outLives, lblToBid, liveInM, callArityM, retMask) }; return nil }()
					if (!(mv1 == nil)) {
						return xaBeX64LvRewriteBlk(
							nth(0, mv1),
							nth(1, mv1),
							nth(2, mv1),
							nth(3, mv1),
							lblToBid,
							liveInM,
							callArityM,
							retMask,
							safeSlotMin,
						)
					} else {
						mv2 := func() any {
							if (pairp(alTail(out)) && (alHead(nth(1, out)) == 1)) {
								return xaBeX64LvTryMovNext2(
									ins,
									op,
									o0,
									nth(1, out),
									nth(1, outLives),
									out,
									outLives,
									lblToBid,
									liveInM,
									callArityM,
									retMask,
								)
							} else {
								return nil
							}
						}()
						if (!(mv2 == nil)) {
							return xaBeX64LvRewriteBlk(
								rem,
								nth(0, mv2),
								nth(1, mv2),
								nth(2, mv2),
								lblToBid,
								liveInM,
								callArityM,
								retMask,
								safeSlotMin,
							)
						} else {
							nlive := func() any { if ((op == 140) && (o0Op == 141) && (nth(1, o0) == nth(2, ins))) { return ((l0 & (131071 ^ alWrap(alShl(1, nth(2, ins))))) | 65536) }; return xaBeX64LvStep(ins, live, lblToBid, liveInM, callArityM, retMask) }()
							return xaBeX64LvRewriteBlk(
								rem,
								nlive,
								alCons(ins, out),
								alCons(live, outLives),
								lblToBid,
								liveInM,
								callArityM,
								retMask,
								safeSlotMin,
							)
						}
					}
				}
			}
		}
	}
}

// Rewrite all blocks 0..nb-1 using solved liveness and concatenate back into one flat IR list.
func xaBeX64LvEmitBlks(blks any, i any, nb any, lblToBid any, liveInM any, callArityM any, retMask any, safeSlotMin any, acc any) any {
	if (i >= nb) {
		return reverse(acc)
	} else {
		blk := alVecRef(blks, i)
		hdrLbls := alAt(blk, 1)
		revInsts := alAt(blk, 2)
		ftP := alAt(blk, 3)
		ftRaw := func() any { if (alTruthy(ftP) && (alWrap((i + 1)) < nb)) { return alGet(liveInM, alWrap((i + 1))) }; return nil }()
		liveOut := func() any { if (ftRaw == nil) { return 0 }; return ftRaw }()
		rwInsts := xaBeX64LvRewriteBlk(
			revInsts,
			liveOut,
			nil,
			nil,
			lblToBid,
			liveInM,
			callArityM,
			retMask,
			safeSlotMin,
		)
		__th_1 := acc
		__th_2 := xaRevPrepend(hdrLbls, __th_1)
		__th_3 := xaRevPrepend(rwInsts, __th_2)
		return xaBeX64LvEmitBlks(
			blks,
			alWrap((i + 1)),
			nb,
			lblToBid,
			liveInM,
			callArityM,
			retMask,
			safeSlotMin,
			__th_3,
		)
	}
}

// Exact 17-bit (16 GPR + RFLAGS) backward liveness and dead-def/copy-retarget optimization over one function's IR,
// stripping unreferenced local labels inline (preserving `cold-first`), fast-pathing single-block leaf functions,
// and using pre-summarized O(1) block fixpoint sweeps for multi-block functions.
func xaBeX64LivenessOptR2(irList any, refM any, coldFirst any, callArityM any, safeSlotMin any) any {
	if (irList == nil) {
		return irList
	} else {
		sp := xaBeX64LvSplit(irList, refM, coldFirst, 0, nil, nil, nil, nil, nil, map[any]any{})
		blksRaw := nth(0, sp)
		lblToBid := nth(1, sp)
		retMask := func() any { if alTruthy(nth(2, sp)) { return 61759 }; return 61497 }()
		if (blksRaw == nil) {
			return irList
		} else if ((alTail(blksRaw) == nil) && (!(alTruthy(alAt(alHead(blksRaw), 4))))) {
			b0 := alHead(blksRaw)
			rev0 := alAt(b0, 2)
			lop := func() any { if pairp(rev0) { return alHead(alHead(rev0)) }; return -1 }()
			selfJmp := (((lop == 7) || (lop == 8)) && alHas(lblToBid, nth(1, alHead(rev0))))
			if (!alTruthy(selfJmp)) {
				rw0 := xaBeX64LvRewriteBlk(
					rev0,
					0,
					nil,
					nil,
					lblToBid,
					map[any]any{},
					callArityM,
					retMask,
					safeSlotMin,
				)
				return xaAppendFast(alAt(b0, 1), rw0)
			} else {
				blks := xaBeX64LvPrepBlks(blksRaw, lblToBid, callArityM, retMask, nil)
				liveInM := xaBeX64LvSolve(blks, 1, lblToBid, map[any]any{}, callArityM, retMask, 0)
				if (liveInM == nil) {
					return irList
				} else {
					return xaBeX64LvEmitBlks(blks, 0, 1, lblToBid, liveInM, callArityM, retMask, safeSlotMin, nil)
				}
			}
		} else {
			blks := xaBeX64LvPrepBlks(blksRaw, lblToBid, callArityM, retMask, nil)
			nb := alLen(blks)
			liveInM := xaBeX64LvSolve(blks, nb, lblToBid, map[any]any{}, callArityM, retMask, 0)
			if (liveInM == nil) {
				return irList
			} else {
				return xaBeX64LvEmitBlks(blks, 0, nb, lblToBid, liveInM, callArityM, retMask, safeSlotMin, nil)
			}
		}
	}
}

// Backwards-compatible 4-argument liveness pass entry point (spill-cache promotion disabled).
func xaBeX64LivenessOptEx(irList any, refM any, coldFirst any, callArityM any) any {
	return xaBeX64LivenessOptR2(irList, refM, coldFirst, callArityM, nil)
}

// Backwards-compatible 1-argument liveness pass entry point.
func xaBeX64LivenessOpt(irList any) any {
	return xaBeX64LivenessOptEx(irList, nil, nil, nil)
}

// Single-pass post-liveness branch trim collapsing newly exposed fallthrough `jmp L; L:`, `jcc L; L:`, and `jcc L; jmp M; L:`,
// returning `(cons ir1 has-local-jmp-p)` so single-block functions skip stub scanning.
func xaBeX64BrCleanLoop(xs any, hasLj any, acc any) any {
	if (xs == nil) {
		return alCons(reverse(acc), hasLj)
	} else {
		ins := alHead(xs)
		r1 := alTail(xs)
		op := alHead(ins)
		if ((op == 7) && alTruthy(xaBeX64PeepLeadingLblP(r1, nth(1, ins)))) {
			return xaBeX64BrCleanLoop(r1, hasLj, acc)
		} else if ((op == 5) && alTruthy(xaBeX64PeepLeadingLblP(r1, nth(2, ins)))) {
			return xaBeX64BrCleanLoop(r1, hasLj, acc)
		} else if ((op == 5) &&
			pairp(r1) &&
			(alHead(alHead(r1)) == 7) &&
			alTruthy(xaBeX64PeepLocalLblP(nth(1, alHead(r1)))) &&
			alTruthy(xaBeX64PeepLeadingLblP(alTail(r1), nth(2, ins)))) {
			tgt2 := nth(1, alHead(r1))
			dropInv := xaBeX64PeepLeadingLblP(alTail(r1), tgt2)
			return xaBeX64BrCleanLoop(
				alTail(r1),
				hasLj,
				func() any { if alTruthy(dropInv) { return acc }; return alCons([]any{5, xaBeX64InvertCc(nth(1, ins)), tgt2}, acc) }(),
			)
		} else if ((op == 7) &&
			pairp(acc) &&
			(alHead(alHead(acc)) == 5) &&
			alTruthy(xaBeX64PeepLocalLblP(nth(1, ins))) &&
			alTruthy(xaBeX64PeepLeadingLblP(r1, nth(2, alHead(acc))))) {
			return xaBeX64BrCleanLoop(
				r1,
				hasLj,
				alCons([]any{5, xaBeX64InvertCc(nth(1, alHead(acc))), nth(1, ins)}, alTail(acc)),
			)
		} else {
			return xaBeX64BrCleanLoop(
				r1,
				alOr(
					hasLj,
					func() any {
						return alAnd((op == 7), func() any { return xaBeX64PeepLocalLblP(nth(1, ins)) })
					},
				),
				alCons(ins, acc),
			)
		}
	}
}

// Scan IR to count direct branch refs to local labels, detect fallthrough/aliased labels, and mark indirect targets.
func xaBeX64StubScan(xs any, prevTermP any, refCnt any, fallM any, badM any) any {
	if (xs == nil) {
		return []any{refCnt, fallM, badM}
	} else {
		ins := alHead(xs)
		r1 := alTail(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 0:
			l := nth(1, ins)
			nextLbl := (pairp(r1) && (alHead(alHead(r1)) == 0))
			fm1 := func() any { if ((!alTruthy(prevTermP)) || alTruthy(nextLbl)) { return alPut(fallM, l, true) }; return fallM }()
			return xaBeX64StubScan(r1, nil, refCnt, fm1, badM)
		case 5, 6:
			l := nth(2, ins)
			c := alGet(refCnt, l)
			return xaBeX64StubScan(
				r1,
				nil,
				alPut(refCnt, l, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
				fallM,
				badM,
			)
		case 7, 8:
			l := nth(1, ins)
			c := alGet(refCnt, l)
			return xaBeX64StubScan(
				r1,
				true,
				alPut(refCnt, l, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
				fallM,
				badM,
			)
		case 21, 60:
			return xaBeX64StubScan(r1, true, refCnt, fallM, badM)
		case 15, 16:
			return xaBeX64StubScan(r1, nil, refCnt, fallM, alPut(badM, nth(2, ins), true))
		case 17, 47:
			return xaBeX64StubScan(r1, nil, refCnt, fallM, alPut(badM, nth(1, ins), true))
		default:
			return xaBeX64StubScan(r1, nil, refCnt, fallM, badM)
		}
	}
}

// Extract a 1..4-instruction straight-line stub body followed by `(7 tgt)`, returning `(cons body tgt)` or nil.
func xaBeX64StubBody(xs any, k any, acc any) any {
	if (xs == nil) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 7) && (k > 0)) {
			return alCons(reverse(acc), nth(1, ins))
		} else if ((k >= 4) ||
			(op == 0) ||
			(op == 5) ||
			(op == 6) ||
			(op == 7) ||
			(op == 8) ||
			(op == 9) ||
			(op == 21) ||
			(op == 51) ||
			(op == 59) ||
			(op == 60) ||
			(op == 75)) {
			return nil
		} else {
			return xaBeX64StubBody(alTail(xs), alWrap((k + 1)), alCons(ins, acc))
		}
	}
}

// Identify hoistable single-predecessor edge stubs `L_stub: <1..4 insns>; jmp L_tgt` where `L_tgt` has refcount 1
// and no fallthrough; returns `(list drop-m redir-m splice-m)`.
func xaBeX64StubCollect(xs any, refCnt any, fallM any, badM any, keepLbl any, dropM any, redirM any, spliceM any, usedM any) any {
	if (xs == nil) {
		return []any{dropM, redirM, spliceM}
	} else {
		ins := alHead(xs)
		if ((alHead(ins) == 0) &&
			alTruthy(func() any {
				ls := nth(1, ins)
				return alAnd(
					xaBeX64PeepLocalLblP(ls),
					func() any {
						return alAnd(
							(!(alEqual(ls, keepLbl))),
							func() any {
								return alAnd(
									(!(alHas(fallM, ls))),
									func() any {
										return alAnd(
											(!(alHas(badM, ls))),
											func() any {
												return alAnd(
													(!(alHas(usedM, ls))),
													func() any {
														return func() any {
															sc := alGet(refCnt, ls)
															return ((!(sc == nil)) && (sc >= 1))
														}()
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
			}())) {
			ls := nth(1, ins)
			sb := xaBeX64StubBody(alTail(xs), 0, nil)
			if ((!(sb == nil)) &&
				alTruthy(func() any {
					lt := alTail(sb)
					return alAnd(
						xaBeX64PeepLocalLblP(lt),
						func() any {
							return ((!(alEqual(ls, lt))) &&
								(!(alEqual(lt, keepLbl))) &&
								alEqual(alGet(refCnt, lt), 1) &&
								(!(alHas(fallM, lt))) &&
								(!(alHas(badM, lt))) &&
								(!(alHas(usedM, lt))))
						},
					)
				}())) {
				lt := alTail(sb)
				return xaBeX64StubCollect(
					alTail(xs),
					refCnt,
					fallM,
					badM,
					keepLbl,
					alPut(dropM, ls, true),
					alPut(redirM, ls, lt),
					alPut(spliceM, lt, alHead(sb)),
					alPut(alPut(usedM, ls, true), lt, true),
				)
			} else {
				return xaBeX64StubCollect(alTail(xs), refCnt, fallM, badM, keepLbl, dropM, redirM, spliceM, usedM)
			}
		} else {
			return xaBeX64StubCollect(alTail(xs), refCnt, fallM, badM, keepLbl, dropM, redirM, spliceM, usedM)
		}
	}
}

// Skip a dropped stub's instructions up through its terminating `(7 tgt)`.
func xaBeX64StubSkip(xs any) any {
	if (xs == nil) {
		return nil
	} else if (alHead(alHead(xs)) == 7) {
		return alTail(xs)
	} else {
		return xaBeX64StubSkip(alTail(xs))
	}
}

// Apply single-predecessor stub hoisting: drop hoisted stubs, redirect branches to `L_tgt`, and splice body at `L_tgt`.
func xaBeX64StubRewrite(xs any, dropM any, redirM any, spliceM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 0) && alHas(dropM, nth(1, ins))) {
			return xaBeX64StubRewrite(xaBeX64StubSkip(alTail(xs)), dropM, redirM, spliceM, acc)
		} else if ((op == 0) && alHas(spliceM, nth(1, ins))) {
			return xaBeX64StubRewrite(
				alTail(xs),
				dropM,
				redirM,
				spliceM,
				xaRevPrepend(alGet(spliceM, nth(1, ins)), alCons(ins, acc)),
			)
		} else if (((op == 5) || (op == 6)) && alHas(redirM, nth(2, ins))) {
			return xaBeX64StubRewrite(
				alTail(xs),
				dropM,
				redirM,
				spliceM,
				alCons([]any{op, nth(1, ins), alGet(redirM, nth(2, ins))}, acc),
			)
		} else if (((op == 7) || (op == 8)) && alHas(redirM, nth(1, ins))) {
			return xaBeX64StubRewrite(
				alTail(xs),
				dropM,
				redirM,
				spliceM,
				alCons([]any{op, alGet(redirM, nth(1, ins))}, acc),
			)
		} else {
			return xaBeX64StubRewrite(alTail(xs), dropM, redirM, spliceM, alCons(ins, acc))
		}
	}
}

// Hoist single-predecessor cold edge stubs into their unique target blocks and collapse exposed fallthrough branches.
func xaBeX64PostLvBrClean(ir any, ref0 any, coldFirst any, countedP any) any {
	bc1 := xaBeX64BrCleanLoop(ir, nil, nil)
	ir1 := alHead(bc1)
	if (!alTruthy(alTail(bc1))) {
		return ir1
	} else {
		keepLbl := func() any { if (alTruthy(countedP) && pairp(coldFirst) && (alHead(coldFirst) == 0)) { return nth(1, coldFirst) }; return nil }()
		sc := xaBeX64StubScan(ir1, nil, map[any]any{}, map[any]any{}, ref0)
		col := xaBeX64StubCollect(
			ir1,
			nth(0, sc),
			nth(1, sc),
			nth(2, sc),
			keepLbl,
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
		)
		if (alLen(nth(0, col)) == 0) {
			return ir1
		} else {
			return alHead(xaBeX64BrCleanLoop(
				xaBeX64StubRewrite(ir1, nth(0, col), nth(1, col), nth(2, col), nil),
				nil,
				nil,
			))
		}
	}
}

// Mark an 8-byte aligned range `[off .. off + n - 8]` in `used-m` for dead stack-slot store analysis.
func xaBeX64DssMarkSpan(off any, n any, usedM any) any {
	if (n <= 0) {
		return usedM
	} else {
		return xaBeX64DssMarkSpan(
			alWrap((off + 8)),
			alWrap((n - 8)),
			func() any { if alHas(usedM, off) { return usedM }; return alPut(usedM, off, true) }(),
		)
	}
}

// Scan IR for all read/address-taken `[rbp + off]` slots; returns `'bail` if any negative-rbp address escapes or is unaligned.
func xaBeX64DssScan(xs any, usedM any) any {
	if (xs == nil) {
		return usedM
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 2, 38, 135, 143:
			if (nth(2, ins) == 5) {
				off := nth(3, ins)
				if (off < 0) {
					if (!((off & 7) == 0)) {
						return alSym("bail")
					} else {
						return xaBeX64DssScan(
							alTail(xs),
							func() any { if alHas(usedM, off) { return usedM }; return alPut(usedM, off, true) }(),
						)
					}
				} else {
					return xaBeX64DssScan(alTail(xs), usedM)
				}
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 95, 114:
			if ((nth(2, ins) == 5) && (nth(3, ins) < 0)) {
				if (!((nth(3, ins) & 7) == 0)) {
					return alSym("bail")
				} else {
					return xaBeX64DssScan(alTail(xs), alPut(usedM, nth(3, ins), true))
				}
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 81, 97, 111, 126, 134, 171:
			if ((nth(2, ins) == 5) && (nth(3, ins) < 0)) {
				if (!((nth(3, ins) & 7) == 0)) {
					return alSym("bail")
				} else {
					return xaBeX64DssScan(alTail(xs), xaBeX64DssMarkSpan(nth(3, ins), 16, usedM))
				}
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 106, 121, 127:
			if ((nth(2, ins) == 5) && (nth(3, ins) < 0)) {
				if (!((nth(3, ins) & 7) == 0)) {
					return alSym("bail")
				} else {
					return xaBeX64DssScan(alTail(xs), xaBeX64DssMarkSpan(nth(3, ins), 32, usedM))
				}
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 98, 151:
			if ((nth(1, ins) == 5) && (nth(2, ins) < 0)) {
				if (!((nth(2, ins) & 7) == 0)) {
					return alSym("bail")
				} else {
					return xaBeX64DssScan(alTail(xs), xaBeX64DssMarkSpan(nth(2, ins), 16, usedM))
				}
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 107, 122, 128:
			if ((nth(1, ins) == 5) && (nth(2, ins) < 0)) {
				if (!((nth(2, ins) & 7) == 0)) {
					return alSym("bail")
				} else {
					return xaBeX64DssScan(alTail(xs), xaBeX64DssMarkSpan(nth(2, ins), 32, usedM))
				}
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 39, 136, 144, 96, 115:
			if ((nth(1, ins) == 5) && (nth(2, ins) < 0)) {
				if (!((nth(2, ins) & 7) == 0)) {
					return alSym("bail")
				} else {
					return xaBeX64DssScan(alTail(xs), alPut(usedM, nth(2, ins), true))
				}
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 14, 148:
			if ((nth(2, ins) == 5) &&
				(func() any { if (op == 14) { return nth(3, ins) }; return nth(5, ins) }() < 0)) {
				return alSym("bail")
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 40, 42, 44, 120:
			if (nth(2, ins) == 5) {
				return alSym("bail")
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		case 41, 43, 45, 72, 73, 74:
			if (nth(1, ins) == 5) {
				return alSym("bail")
			} else {
				return xaBeX64DssScan(alTail(xs), usedM)
			}
		default:
			return xaBeX64DssScan(alTail(xs), usedM)
		}
	}
}

// Drop stores `(3 5 off r)` / `(142 5 off imm)` to raw/tmp slots strictly below `gc-floor` that are never read.
func xaBeX64DssFilter(xs any, gcFloor any, safeSlotMin any, usedM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (((op == 3) || (op == 142)) &&
			(nth(1, ins) == 5) &&
			alTruthy(func() any {
				off := nth(2, ins)
				return ((off < gcFloor) && (off >= safeSlotMin) && (!(alHas(usedM, off))))
			}())) {
			return xaBeX64DssFilter(alTail(xs), gcFloor, safeSlotMin, usedM, acc)
		} else {
			return xaBeX64DssFilter(alTail(xs), gcFloor, safeSlotMin, usedM, alCons(ins, acc))
		}
	}
}

// Eliminate dead stores to non-GC raw/scratch stack slots (`off < gc-floor`, `off >= safe-slot-min`) with zero reads.
func xaBeX64DeadSlotStores(ir any, fr any, safeSlotMin any, hasFpGetP any) any {
	gcFloor := func() any { if alTruthy(xaBeX64FrCountedP(fr)) { return alWrap((-8 - alWrap((8 * xaBeX64FrNTot(fr))))) }; return -8 }()
	if (alTruthy(hasFpGetP) ||
		alTruthy(xaBeX64FrFramelessP(fr)) ||
		(safeSlotMin >= gcFloor) ||
		(alWrap((0 - xaBeX64FrTotBytes(fr))) >= gcFloor)) {
		return ir
	} else {
		usedM := xaBeX64DssScan(ir, map[any]any{})
		if alEq(usedM, alSym("bail")) {
			return ir
		} else {
			return xaBeX64DssFilter(ir, gcFloor, safeSlotMin, usedM, nil)
		}
	}
}

// Drop every lea fact `(d . (s . disp))` of alist `lm` that defines or reads register `r`.
func xaBeX64LcseKill(lm any, r any, acc any) any {
	if (lm == nil) {
		return acc
	} else if ((alHead(alHead(lm)) == r) || (alHead(alTail(alHead(lm))) == r)) {
		return xaBeX64LcseKill(alTail(lm), r, acc)
	} else {
		return xaBeX64LcseKill(alTail(lm), r, alCons(alHead(lm), acc))
	}
}

// One pre-scan for the post-forward passes: returns `(list has-align16 lea-cse-worth jmp-targets)`, where
// lea-cse-worth is true once `n` register-based `lea d, [s + disp]` (d != s, the only shape `xa-be-x64-lea-cse`
// drops) have been seen and jmp-targets maps every label an unconditional `(7 L)` targets.
func xaBeX64LlPrescan(xs any, n any, a16 any, jm any) any {
	if (xs == nil) {
		return []any{a16, (n <= 0), jm}
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (op == 7) {
			return xaBeX64LlPrescan(alTail(xs), n, a16, alPut(jm, nth(1, ins), true))
		} else if (op == 51) {
			return xaBeX64LlPrescan(alTail(xs), n, true, jm)
		} else if ((op == 14) &&
			(!(nth(1, ins) == nth(2, ins))) &&
			(!(nth(2, ins) == 4)) &&
			(!(nth(2, ins) == 5))) {
			return xaBeX64LlPrescan(alTail(xs), alWrap((n - 1)), a16, jm)
		} else {
			return xaBeX64LlPrescan(alTail(xs), n, a16, jm)
		}
	}
}

// Forward redundant-`lea` elimination over the peepholed IR: `lea d, [s + disp]` is dropped when d already holds
// exactly s + disp (the same lea executed earlier on every path, with neither d nor s written since). Facts survive
// fallthrough-only labels and the fallthrough of a jcc, and are dropped at referenced labels, unconditional
// transfers, calls and any instruction whose GPR writes are not known exactly.
func xaBeX64LeaCse(xs any, ref any, lm any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		r1 := alTail(xs)
		if ((op == 1) || (op == 2) || (op == 4)) {
			return xaBeX64LeaCse(
				r1,
				ref,
				func() any { if (lm == nil) { return lm }; return xaBeX64LcseKill(lm, nth(1, ins), nil) }(),
				alCons(ins, acc),
			)
		} else if (op == 3) {
			return xaBeX64LeaCse(r1, ref, lm, alCons(ins, acc))
		} else if (op == 0) {
			return xaBeX64LeaCse(
				r1,
				ref,
				func() any { if (alHas(ref, nth(1, ins)) || (!(alTruthy(xaBeX64PeepLocalLblP(nth(1, ins)))))) { return nil }; return lm }(),
				alCons(ins, acc),
			)
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case 5, 6, 10, 13, 22, 28, 51, 91:
				return true
			default:
				return nil
			}
		}()) {
			return xaBeX64LeaCse(r1, ref, lm, alCons(ins, acc))
		} else if (op == 14) {
			d := nth(1, ins)
			b := nth(2, ins)
			disp := nth(3, ins)
			if ((!(d == b)) &&
				(!(b == 4)) &&
				(!(b == 5)) &&
				alTruthy(func() any {
					h := xaBeX64PeepAlGet(d, lm)
					return (pairp(h) && (alHead(h) == b) && alEqual(alTail(h), disp))
				}())) {
				return xaBeX64LeaCse(r1, ref, lm, acc)
			} else if ((d == b) || (b == 4) || (b == 5) || (d == 4) || (d == 5)) {
				return xaBeX64LeaCse(r1, ref, xaBeX64LcseKill(lm, d, nil), alCons(ins, acc))
			} else {
				return xaBeX64LeaCse(
					r1,
					ref,
					alCons(alCons(d, alCons(b, disp)), xaBeX64LcseKill(lm, d, nil)),
					alCons(ins, acc),
				)
			}
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case 39, 41, 43, 45, 71, 96, 98, 107, 115, 122, 128, 136, 142, 144, 150, 151:
				return true
			default:
				return nil
			}
		}()) {
			return xaBeX64LeaCse(r1, ref, lm, alCons(ins, acc))
		} else if (alTruthy(xaBeX64PeepSingleGprDefP(op)) || (op == 163)) {
			return xaBeX64LeaCse(
				r1,
				ref,
				func() any { if (lm == nil) { return lm }; return xaBeX64LcseKill(lm, nth(1, ins), nil) }(),
				alCons(ins, acc),
			)
		} else if ((op == 76) || (op == 140) || (op == 145)) {
			return xaBeX64LeaCse(
				r1,
				ref,
				func() any { if (lm == nil) { return lm }; return xaBeX64LcseKill(lm, nth(2, ins), nil) }(),
				alCons(ins, acc),
			)
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case 79, 81, 82, 83, 85, 86, 87, 88, 89, 90, 92, 94, 95, 97, 99, 100, 101, 102, 105, 106, 108, 109, 110, 111, 112, 113, 114, 116, 117, 118, 119, 121, 123, 124, 125, 126, 127, 129, 130, 131, 133, 134, 152, 153, 154, 155, 156, 157, 158, 159, 160, 161, 162, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176:
				return true
			default:
				return nil
			}
		}()) {
			return xaBeX64LeaCse(r1, ref, lm, alCons(ins, acc))
		} else {
			return xaBeX64LeaCse(r1, ref, nil, alCons(ins, acc))
		}
	}
}

// True for the condition codes `xa-be-x64-invert-cc` accepts (integer and overflow/sign flags; never parity).
func xaBeX64InvertibleCcP(cc any) any {
	return (stringp(cc) &&
		(alEqual(cc, "e") ||
			alEqual(cc, "ne") ||
			alEqual(cc, "l") ||
			alEqual(cc, "ge") ||
			alEqual(cc, "le") ||
			alEqual(cc, "g") ||
			alEqual(cc, "b") ||
			alEqual(cc, "ae") ||
			alEqual(cc, "be") ||
			alEqual(cc, "a") ||
			alEqual(cc, "o") ||
			alEqual(cc, "no") ||
			alEqual(cc, "s") ||
			alEqual(cc, "ns")))
}

// True for straight-line ops a moved or duplicated loop test or return block may contain: anything but a label,
// branch, call, return, pause, syscall, data or alignment directive.
func xaBeX64RotPlainOpP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 0, 5, 6, 7, 8, 9, 21, 46, 47, 48, 49, 50, 51, 53, 59, 60, 75:
		return nil
	default:
		return true
	}
}

// Parse a loop-header test right after its label: 1..12 straight-line instructions, one `(5 cc E)` exit with an
// invertible integer cc to a local label, then the body's local label `(0 B1)`. Returns
// `(list rev-code cc E B1 rest)` (rest follows the `(0 B1)`), or nil.
func xaBeX64RotHdr(xs any, k any, acc any) any {
	if ((xs == nil) || (k > 12)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 5) &&
			(k > 0) &&
			alTruthy(xaBeX64InvertibleCcP(nth(1, ins))) &&
			alTruthy(xaBeX64PeepLocalLblP(nth(2, ins))) &&
			pairp(alTail(xs)) &&
			(alHead(alHead(alTail(xs))) == 0) &&
			alTruthy(xaBeX64PeepLocalLblP(nth(1, alHead(alTail(xs))))) &&
			(!(alEqual(nth(1, alHead(alTail(xs))), nth(2, ins))))) {
			return []any{acc, nth(1, ins), nth(2, ins), nth(1, alHead(alTail(xs))), alTail(alTail(xs))}
		} else if alTruthy(xaBeX64RotPlainOpP(op)) {
			return xaBeX64RotHdr(alTail(xs), alWrap((k + 1)), alCons(ins, acc))
		} else {
			return nil
		}
	}
}

// Scan the hot remainder `xs` (stopping at `cold-first`) for the LAST unconditional back edge `(7 h)`, counting
// calls before it. Returns `(list idx calls-before)` for that jump, or nil when there is none.
func xaBeX64RotLastBack(xs any, h any, coldFirst any, i any, calls any, best any) any {
	if ((xs == nil) || ((!(coldFirst == nil)) && alEqual(alHead(xs), coldFirst))) {
		return best
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 7) && alEqual(nth(1, ins), h)) {
			return xaBeX64RotLastBack(alTail(xs), h, coldFirst, alWrap((i + 1)), calls, []any{i, calls})
		} else if ((op == 9) || (op == 59)) {
			return xaBeX64RotLastBack(alTail(xs), h, coldFirst, alWrap((i + 1)), alWrap((calls + 1)), best)
		} else {
			return xaBeX64RotLastBack(alTail(xs), h, coldFirst, alWrap((i + 1)), calls, best)
		}
	}
}

// Split `xs` after `n` elements, returning `(cons reversed-prefix suffix)`.
func xaBeX64RotSplit(xs any, n any, acc any) any {
	if ((n <= 0) || (xs == nil)) {
		return alCons(acc, xs)
	} else {
		return xaBeX64RotSplit(alTail(xs), alWrap((n - 1)), alCons(alHead(xs), acc))
	}
}

// True when the last emitted instruction `(car acc)` can fall through into what follows it.
func xaBeX64RotFallsP(acc any) any {
	if (acc == nil) {
		return true
	} else {
		op := alHead(alHead(acc))
		return (!((op == 7) || (op == 8) || (op == 21) || (op == 60)))
	}
}

// Turn the reversed loop body `rev` into forward order, replacing every other latch `(7 h)` by the inverted test copy
// `test; j!cc B1; jmp E` (`rtest` is the reversed test code), so no iteration pays a jump to the bottom test plus the
// jump back.
func xaBeX64RotLatches(rev any, h any, rtest any, invCc any, b1 any, eLbl any, acc any) any {
	if (rev == nil) {
		return acc
	} else if ((alHead(alHead(rev)) == 7) && alEqual(nth(1, alHead(rev)), h)) {
		return xaBeX64RotLatches(
			alTail(rev),
			h,
			rtest,
			invCc,
			b1,
			eLbl,
			xaRevPrepend(rtest, alCons([]any{5, invCc, b1}, alCons([]any{7, eLbl}, acc))),
		)
	} else {
		return xaBeX64RotLatches(alTail(rev), h, rtest, invCc, b1, eLbl, alCons(alHead(rev), acc))
	}
}

// Rotate aligned loops of the forward-peepholed IR (before liveness) so their exit test sits at the bottom:
//   [P] (51) H: test; jcc E; B1: body; jmp H          ->  [P] [jmp H] (51) B1: body; H: test; j!cc B1; jmp E
// Every CFG edge is kept (H's exit and fallthrough edges become the inverted jcc and the explicit jmp E; the old
// fallthrough into H becomes jmp H), so the back-edge jmp disappears from every iteration and the 16-byte padding
// now follows an unconditional jump instead of executing on loop entry. Other latches `jmp H` inside the body get
// their own copy of a test of at most 6 instructions (`test; j!cc B1; jmp E`). Loops whose body (up to the last back
// edge) contains a call are not rotated and lose their alignment padding, which only costs NOPs there. Only the hot
// region (before `cold-first`) is searched for back edges. Returns `(cons ir referenced-label-map)`.
func xaBeX64RotateLoops(xs any, ref any, coldFirst any, acc any) any {
	if (xs == nil) {
		return alCons(reverse(acc), ref)
	} else if ((alHead(alHead(xs)) == 51) &&
		pairp(alTail(xs)) &&
		(alHead(alHead(alTail(xs))) == 0) &&
		alTruthy(xaBeX64PeepLocalLblP(nth(1, alHead(alTail(xs)))))) {
		h := nth(1, alHead(alTail(xs)))
		hdr := xaBeX64RotHdr(alTail(alTail(xs)), 0, nil)
		scanFrom := func() any { if (hdr == nil) { return alTail(alTail(xs)) }; return nth(4, hdr) }()
		lb := xaBeX64RotLastBack(scanFrom, h, coldFirst, 0, 0, nil)
		if ((!(lb == nil)) && (nth(1, lb) > 0)) {
			return xaBeX64RotateLoops(alTail(xs), ref, coldFirst, acc)
		} else if ((hdr == nil) || (lb == nil)) {
			return xaBeX64RotateLoops(alTail(xs), ref, coldFirst, alCons(alHead(xs), acc))
		} else {
			cc := nth(1, hdr)
			eLbl := nth(2, hdr)
			b1 := nth(3, hdr)
			sp := xaBeX64RotSplit(nth(4, hdr), nth(0, lb), nil)
			tail := alTail(alTail(sp))
			acc1 := func() any { if alTruthy(xaBeX64RotFallsP(acc)) { return alCons([]any{7, h}, acc) }; return acc }()
			acc2 := alCons([]any{0, b1}, alCons([]any{51}, acc1))
			inv := xaBeX64InvertCc(cc)
			body := func() any { if alTruthy(xaBeX64ListLongerP(nth(0, hdr), 6)) { return reverse(alHead(sp)) }; return xaBeX64RotLatches(alHead(sp), h, nth(0, hdr), inv, b1, eLbl, nil) }()
			moved := alCons([]any{0, h}, xaRevPrepend(nth(0, hdr), alCons([]any{5, inv, b1}, alCons([]any{7, eLbl}, tail))))
			return xaBeX64RotateLoops(xaAppendFast(body, moved), alPut(ref, b1, true), coldFirst, acc2)
		}
	} else {
		return xaBeX64RotateLoops(alTail(xs), ref, coldFirst, alCons(alHead(xs), acc))
	}
}

// True when list `xs` has more than `n` elements (stops after n + 1).
func xaBeX64ListLongerP(xs any, n any) any {
	if (xs == nil) {
		return nil
	} else if (n <= 0) {
		return true
	} else {
		return xaBeX64ListLongerP(alTail(xs), alWrap((n - 1)))
	}
}

// Collect `label -> (list rev-code cc E B1)` for unaligned loop-header candidates of the hot IR (a local label some
// `jmp` targets, per `jm`, whose block is a 1..6 instruction straight-line test, one invertible `jcc E`, then the body
// label B1).
func xaBeX64DupHdrs(xs any, coldFirst any, prevOp any, jm any, hdrs any) any {
	if ((xs == nil) || ((!(coldFirst == nil)) && alEqual(alHead(xs), coldFirst))) {
		return hdrs
	} else if ((alHead(alHead(xs)) == 0) &&
		(!(prevOp == 51)) &&
		alHas(jm, nth(1, alHead(xs))) &&
		alTruthy(xaBeX64PeepLocalLblP(nth(1, alHead(xs))))) {
		hdr := xaBeX64RotHdr(alTail(xs), 0, nil)
		return xaBeX64DupHdrs(
			alTail(xs),
			coldFirst,
			0,
			jm,
			func() any { if ((!(hdr == nil)) && (!(alTruthy(xaBeX64ListLongerP(nth(0, hdr), 6))))) { return alPut(hdrs, nth(1, alHead(xs)), []any{nth(0, hdr), nth(1, hdr), nth(2, hdr), nth(3, hdr)}) }; return hdrs }(),
		)
	} else {
		return xaBeX64DupHdrs(alTail(xs), coldFirst, alHead(alHead(xs)), jm, hdrs)
	}
}

// Replace each hot back-edge `jmp H` to a collected unaligned loop header by a copy of H's test that branches back
// into the body: `H-test; j!cc B1; jmp E` (loop inversion by duplication). Every iteration then skips the jump to
// the header while the loop entry still falls into the original test. `seen` holds the headers already passed.
func xaBeX64DupBackEdges(xs any, hdrs any, seen any, coldFirst any, inCold any, acc any, ref any) any {
	if (xs == nil) {
		return alCons(reverse(acc), ref)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		cold1 := alOr(inCold, func() any { return ((!(coldFirst == nil)) && alEqual(ins, coldFirst)) })
		if ((op == 0) && alHas(hdrs, nth(1, ins))) {
			return xaBeX64DupBackEdges(
				alTail(xs),
				hdrs,
				alPut(seen, nth(1, ins), true),
				coldFirst,
				cold1,
				alCons(ins, acc),
				ref,
			)
		} else if ((op == 7) && (!alTruthy(cold1)) && alHas(seen, nth(1, ins))) {
			h := alGet(hdrs, nth(1, ins))
			b1 := nth(3, h)
			acc1 := alCons([]any{7, nth(2, h)}, alCons([]any{5, xaBeX64InvertCc(nth(1, h)), b1}, xaAppendFast(nth(0, h), acc)))
			return xaBeX64DupBackEdges(alTail(xs), hdrs, seen, coldFirst, cold1, acc1, alPut(ref, b1, true))
		} else {
			return xaBeX64DupBackEdges(alTail(xs), hdrs, seen, coldFirst, cold1, alCons(ins, acc), ref)
		}
	}
}

// Collect `label -> code` for small return blocks some `jmp` targets (per `jm`): a local label followed by at most 4
// straight-line instructions and `ret` (the code includes the `ret`). Only blocks that end the function path are
// copied, so no edge is lost.
func xaBeX64RetBlocks(xs any, jm any, m any) any {
	if (xs == nil) {
		return m
	} else {
		ins := alHead(xs)
		if ((alHead(ins) == 0) && alHas(jm, nth(1, ins)) && alTruthy(xaBeX64PeepLocalLblP(nth(1, ins)))) {
			body := xaBeX64RetBody(alTail(xs), 0, nil)
			return xaBeX64RetBlocks(
				alTail(xs),
				jm,
				func() any { if (body == nil) { return m }; return alPut(m, nth(1, ins), body) }(),
			)
		} else {
			return xaBeX64RetBlocks(alTail(xs), jm, m)
		}
	}
}

// Return the forward code of a return block body (up to and including `ret`, at most 4 plain instructions), or nil.
func xaBeX64RetBody(xs any, k any, acc any) any {
	if ((xs == nil) || (k > 4)) {
		return nil
	} else if (alHead(alHead(xs)) == 21) {
		return reverse(alCons(alHead(xs), acc))
	} else if alTruthy(xaBeX64RotPlainOpP(alHead(alHead(xs)))) {
		return xaBeX64RetBody(alTail(xs), alWrap((k + 1)), alCons(alHead(xs), acc))
	} else {
		return nil
	}
}

// Replace hot `jmp L` to a small return block by a copy of that block (saving the jump on every such exit).
func xaBeX64DupRetJumps(xs any, rets any, coldFirst any, inCold any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		cold1 := alOr(inCold, func() any { return ((!(coldFirst == nil)) && alEqual(ins, coldFirst)) })
		if ((alHead(ins) == 7) && (!alTruthy(cold1)) && alHas(rets, nth(1, ins))) {
			return xaBeX64DupRetJumps(
				alTail(xs),
				rets,
				coldFirst,
				cold1,
				xaRevPrepend(alGet(rets, nth(1, ins)), acc),
			)
		} else {
			return xaBeX64DupRetJumps(alTail(xs), rets, coldFirst, cold1, alCons(ins, acc))
		}
	}
}

// Collect every label an instruction of `xs` references (jump, jcc, rip-relative address or data `.quad`) into map
// `m` (seeded with the jump-table data labels): the same reference set `xa-be-x64-peep-label-info-r2` builds.
func xaBeX64CollectRefLbls(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 5, 6, 15, 16:
			return xaBeX64CollectRefLbls(alTail(xs), alPut(m, nth(2, ins), true))
		case 7, 8, 17, 47:
			return xaBeX64CollectRefLbls(alTail(xs), alPut(m, nth(1, ins), true))
		default:
			return xaBeX64CollectRefLbls(alTail(xs), m)
		}
	}
}

// Collect the labels targeted by an unconditional `(7 L)` into map `m`.
func xaBeX64JmpTgts(xs any, m any) any {
	if (xs == nil) {
		return m
	} else if (alHead(alHead(xs)) == 7) {
		return xaBeX64JmpTgts(alTail(xs), alPut(m, nth(1, alHead(xs)), true))
	} else {
		return xaBeX64JmpTgts(alTail(xs), m)
	}
}

// Add the exit label E of every collected header (`label -> (list rev-code cc E B1)`) to map `m`.
func xaBeX64HdrExits(ks any, hdrs any, m any) any {
	if (ks == nil) {
		return m
	} else {
		return xaBeX64HdrExits(alTail(ks), hdrs, alPut(m, nth(2, alGet(hdrs, alHead(ks))), true))
	}
}

// Loop layout and exit cleanup between the forward passes and liveness: rotate aligned loops, invert small unaligned
// loops by duplicating their test at each back edge, then copy small return blocks over the jumps that reach them.
// `jm0` maps the `jmp` targets of `xs`. Returns `(cons ir referenced-label-map)`; the IR is the input list itself
// (`eq`) when nothing applied.
func xaBeX64LoopLayout(xs any, ref any, coldFirst any, has51P any, jm0 any) any {
	rot := func() any { if alTruthy(has51P) { return xaBeX64RotateLoops(xs, ref, coldFirst, nil) }; return alCons(xs, ref) }()
	jm := func() any { if alTruthy(has51P) { return xaBeX64JmpTgts(alHead(rot), map[any]any{}) }; return jm0 }()
	hdrs := func() any { if (alLen(jm) == 0) { return jm }; return xaBeX64DupHdrs(alHead(rot), coldFirst, 0, jm, map[any]any{}) }()
	dup := func() any { if (alLen(hdrs) == 0) { return rot }; return xaBeX64DupBackEdges(alHead(rot), hdrs, map[any]any{}, coldFirst, nil, nil, alTail(rot)) }()
	jm2 := xaBeX64HdrExits(mapKeys(hdrs), hdrs, jm)
	rets := func() any { if (alLen(jm2) == 0) { return jm2 }; return xaBeX64RetBlocks(alHead(dup), jm2, map[any]any{}) }()
	if (alLen(rets) == 0) {
		return dup
	} else {
		return alCons(xaBeX64DupRetJumps(alHead(dup), rets, coldFirst, nil, nil), alTail(dup))
	}
}

// Run the full x86-64 peephole pipeline with exact jump-table data label seeding, forward-edge & cold-stub merge
// propagation, optional module single-value label map `sv-m`, arity-aware 17-bit GPR+flag backward liveness,
// single-pred stub hoisting, and dead stack-slot store removal.
func xaBeX64PeepholeSv(irList any, fr any, hasJtblP any, hasFpGetP any, cmodIn any, cmodOut any, coldFirst any, callArityM any, svM any) any {
	if (irList == nil) {
		return irList
	} else {
		ref0 := func() any {
			if (alTruthy(hasJtblP) && (!(cmodOut == nil))) {
				return xaBeX64PeepCollectDataLbls(
					xaCmodXcmdata(cmodOut),
					func() any { if (cmodIn == nil) { return nil }; return xaCmodXcmdata(cmodIn) }(),
					map[any]any{},
				)
			} else {
				return map[any]any{}
			}
		}()
		li := xaBeX64PeepLabelInfoR2(
			irList,
			ref0,
			map[any]any{},
			map[any]any{},
			ref0,
			map[any]any{},
			map[any]any{},
			nil,
		)
		refM := alCons(nth(0, li), nth(1, li))
		cfgM := []any{nth(2, li), nth(3, li), nth(4, li), ref0, svM}
		safeSlotMin := func() any {
			if alTruthy(hasFpGetP) {
				return 0
			} else if (xaBeX64FrAllocaBase(fr) < 0) {
				return xaBeX64FrTmp3(fr)
			} else {
				return -1000000000
			}
		}()
		p1 := xaBeX64PeepRunEx(
			irList,
			refM,
			safeSlotMin,
			nil,
			nil,
			nil,
			nil,
			nil,
			nil,
			cfgM,
			map[any]any{},
			nil,
		)
		pre := xaBeX64LlPrescan(p1, 2, nil, map[any]any{})
		lc := func() any { if alTruthy(nth(1, pre)) { return xaBeX64LeaCse(p1, alHead(refM), nil, nil) }; return p1 }()
		rot := xaBeX64LoopLayout(lc, alHead(refM), coldFirst, nth(0, pre), nth(2, pre))
		ref2 := xaBeX64CollectRefLbls(alHead(rot), ref0)
		p2 := xaBeX64LivenessOptR2(
			alHead(rot),
			ref2,
			coldFirst,
			callArityM,
			func() any { if alTruthy(hasFpGetP) { return nil }; return safeSlotMin }(),
		)
		p3 := xaBeX64PostLvBrClean(p2, ref0, coldFirst, xaBeX64FrCountedP(fr))
		return xaBeX64DeadSlotStores(p3, fr, safeSlotMin, hasFpGetP)
	}
}

// Backwards-compatible 8-argument peephole entry point without module-wide `sv-m`.
func xaBeX64PeepholeEx(irList any, fr any, hasJtblP any, hasFpGetP any, cmodIn any, cmodOut any, coldFirst any, callArityM any) any {
	return xaBeX64PeepholeSv(irList, fr, hasJtblP, hasFpGetP, cmodIn, cmodOut, coldFirst, callArityM, nil)
}

// Run the x86 peephole with label and frame-slot facts gathered for this function.
func xaBeX64Peephole(irList any, fr any, hasJtblP any, hasFpGetP any) any {
	return xaBeX64PeepholeEx(irList, fr, hasJtblP, hasFpGetP, nil, nil, nil, nil)
}

// Check whether any instruction in `ir` addresses `[rbp + disp]` with `disp < limit` (O(1) jump-table dispatch).
func xaBeX64InsRbpBelowP(ins any, limit any) any {
	if (!pairp(ins)) {
		return nil
	} else {
		__xar_case_k := alHead(ins)
		switch __xar_case_k {
		case 2, 14, 38, 81, 95, 97, 106, 111, 114, 121, 126, 127, 134, 135, 143, 171:
			return (alEqual(nth(2, ins), 5) && numberp(nth(3, ins)) && (nth(3, ins) < limit))
		case 3, 39, 72, 73, 74, 96, 98, 107, 115, 122, 128, 136, 142, 144, 151:
			return (alEqual(nth(1, ins), 5) && numberp(nth(2, ins)) && (nth(2, ins) < limit))
		case 148, 40, 42, 44, 120:
			return (alEqual(nth(2, ins), 5) || alEqual(nth(3, ins), 5))
		case 41, 43, 45:
			return (alEqual(nth(1, ins), 5) || alEqual(nth(2, ins), 5))
		default:
			return nil
		}
	}
}

// Return true if any instruction in an x86-64 IR list accesses `[rbp + disp]` below `limit`.
func xaBeX64IrUsesRbpBelowP(ir any, limit any) any {
	if (ir == nil) {
		return nil
	} else if alTruthy(xaBeX64InsRbpBelowP(alHead(ir), limit)) {
		return true
	} else {
		return xaBeX64IrUsesRbpBelowP(alTail(ir), limit)
	}
}

// Rewrite (or drop when 0) the prologue `sub rsp, old-sub` instruction before the first body block label.
func xaBeX64PatchPrologueSub(xs any, oldSub any, newSub any, seenPro any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (alTruthy(seenPro) && (op == 12) && (nth(1, ins) == 4) && (nth(2, ins) == oldSub)) {
			if (newSub > 0) {
				return xaRevPrepend(acc, alCons([]any{12, 4, newSub}, alTail(xs)))
			} else {
				return xaRevPrepend(acc, alTail(xs))
			}
		} else if (alTruthy(seenPro) && (op == 0)) {
			return xaRevPrepend(acc, xs)
		} else {
			return xaBeX64PatchPrologueSub(
				alTail(xs),
				oldSub,
				newSub,
				alOr(seenPro, func() any { return ((op == 1) && (nth(1, ins) == 5) && (nth(2, ins) == 4)) }),
				alCons(ins, acc),
			)
		}
	}
}

// Shrink a framed function's prologue `sub rsp` when scratch slots below `pos-after-prof` were never referenced.
func xaBeX64TrimFrame(irList any, fr any) any {
	posProf := xaBeX64FrPosAfterProf(fr)
	topUsed := xaBeX64FrTopUsed(fr)
	if (alTruthy(xaBeX64FrFramelessP(fr)) ||
		(xaBeX64FrAllocaBase(fr) < 0) ||
		(posProf == nil) ||
		(topUsed == nil)) {
		return irList
	} else {
		oldRawSub := xaBeX64FrRawSub(fr)
		newTot := xaBeX64AlignUp(posProf, 16)
		newRawSub := alWrap((newTot - topUsed))
		if ((newRawSub >= 0) &&
			(newRawSub < oldRawSub) &&
			(!(alTruthy(xaBeX64IrUsesRbpBelowP(irList, alWrap((0 - posProf))))))) {
			return xaBeX64PatchPrologueSub(irList, oldRawSub, newRawSub, nil, nil)
		} else {
			return irList
		}
	}
}

// Build `(list cs-pairs cs-off-m cs-mask)` from `saved-raw-offs` (`((reg-name . off) ...)`).
func xaBeX64RcsBuildSaved(rawOffs any, pairs any, offM any, mask any) any {
	if (rawOffs == nil) {
		return []any{reverse(pairs), offM, mask}
	} else {
		p := alHead(rawOffs)
		gid := xaBeX64GprId(alHead(p))
		off := alTail(p)
		return xaBeX64RcsBuildSaved(
			alTail(rawOffs),
			alCons(alCons(gid, off), pairs),
			alPut(offM, off, gid),
			(mask | alWrap(alShl(1, gid))),
		)
	}
}

// Verify every reference to a saved-callee slot `[rbp+off]` is strictly its canonical save/restore and check for
// disqualifying instructions (`lea [rbp-...]`, `syscall`, `cpuid`, `xgetbv`, `jmp-r`); returns `(cons ok-p has-call-p)`.
func xaBeX64RcsCheck(xs any, csOffM any, hasCall any) any {
	if (xs == nil) {
		return alCons(true, hasCall)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 53, 60, 103, 104:
			return alCons(nil, nil)
		case 9, 59:
			return xaBeX64RcsCheck(alTail(xs), csOffM, true)
		case 3:
			if ((nth(1, ins) == 5) && alHas(csOffM, nth(2, ins))) {
				if (nth(3, ins) == alGet(csOffM, nth(2, ins))) {
					return xaBeX64RcsCheck(alTail(xs), csOffM, hasCall)
				} else {
					return alCons(nil, nil)
				}
			} else {
				return xaBeX64RcsCheck(alTail(xs), csOffM, hasCall)
			}
		case 2:
			if ((nth(2, ins) == 5) && alHas(csOffM, nth(3, ins))) {
				if (nth(1, ins) == alGet(csOffM, nth(3, ins))) {
					return xaBeX64RcsCheck(alTail(xs), csOffM, hasCall)
				} else {
					return alCons(nil, nil)
				}
			} else {
				return xaBeX64RcsCheck(alTail(xs), csOffM, hasCall)
			}
		case 14, 148:
			if ((nth(2, ins) == 5) &&
				(func() any { if (op == 14) { return nth(3, ins) }; return nth(5, ins) }() < 0)) {
				return alCons(nil, nil)
			} else {
				return xaBeX64RcsCheck(alTail(xs), csOffM, hasCall)
			}
		case 38, 135, 143:
			if ((nth(2, ins) == 5) && alHas(csOffM, nth(3, ins))) {
				return alCons(nil, nil)
			} else {
				return xaBeX64RcsCheck(alTail(xs), csOffM, hasCall)
			}
		case 39, 136, 142, 144:
			if ((nth(1, ins) == 5) && alHas(csOffM, nth(2, ins))) {
				return alCons(nil, nil)
			} else {
				return xaBeX64RcsCheck(alTail(xs), csOffM, hasCall)
			}
		case 40, 42, 44, 120:
			if (nth(2, ins) == 5) {
				return alCons(nil, nil)
			} else {
				return xaBeX64RcsCheck(alTail(xs), csOffM, hasCall)
			}
		case 41, 43, 45, 72, 73, 74:
			if (nth(1, ins) == 5) {
				return alCons(nil, nil)
			} else {
				return xaBeX64RcsCheck(alTail(xs), csOffM, hasCall)
			}
		default:
			return xaBeX64RcsCheck(alTail(xs), csOffM, hasCall)
		}
	}
}

// Strip canonical callee-saved saves/restores for slots in `off-m` from IR (used for interference analysis).
func xaBeX64RcsMaskSr(xs any, offM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (((op == 3) && (nth(1, ins) == 5) && alHas(offM, nth(2, ins))) ||
			((op == 2) && (nth(2, ins) == 5) && alHas(offM, nth(3, ins)))) {
			return xaBeX64RcsMaskSr(alTail(xs), offM, acc)
		} else {
			return xaBeX64RcsMaskSr(alTail(xs), offM, alCons(ins, acc))
		}
	}
}

// Return the 16-bit mask of GPRs written or implicitly clobbered by `ins` (65535 on unmodeled ops).
// Local jumps `(7|8 lbl)` with `lbl` in `lbl-to-bid` clobber nothing; external tailcalls clobber caller-saved regs.
func xaBeX64RcsDefMask(ins any, lblToBid any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 0, 3, 5, 6, 10, 13, 17, 18, 20, 21, 22, 28, 39, 41, 43, 45, 51, 71, 75, 79, 81, 82, 83, 85, 86, 87, 88, 89, 90, 91, 92, 94, 95, 96, 97, 98, 99, 100, 101, 102, 105, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 121, 122, 123, 124, 125, 126, 127, 128, 129, 130, 131, 133, 134, 136, 142, 144, 150, 151, 152, 153, 154, 155, 156, 157, 158, 159, 160, 161, 162, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176:
		return 0
	case 7, 8:
		if ((!(lblToBid == nil)) && (!(alGet(lblToBid, nth(1, ins)) == nil))) {
			return 0
		} else {
			return 4039
		}
	case 9, 59:
		return 4039
	case 1, 2, 4, 11, 12, 14, 15, 16, 19, 23, 24, 25, 26, 27, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 40, 42, 44, 56, 61, 62, 69, 70, 77, 78, 80, 84, 93, 120, 132, 135, 137, 138, 139, 141, 143, 148, 163:
		return alWrap(alShl(1, nth(1, ins)))
	case 76, 140, 145:
		return alWrap(alShl(1, nth(2, ins)))
	case 72, 73:
		return alWrap(alShl(1, nth(3, ins)))
	case 74:
		return 1
	case 52:
		return 4
	case 54, 55:
		return 194
	case 57, 58, 67:
		return (2 | alWrap(alShl(1, nth(1, ins))))
	case 63, 64, 65, 66, 68:
		return 5
	default:
		return 65535
	}
}

// Update interference bitmasks for every callee-saved GPR in `cs-list` at one instruction with `def-m`, `live`, `nlive`.
func xaBeX64RcsUpdInterf(csList any, defM any, live any, nlive any, interf any) any {
	if (csList == nil) {
		return interf
	} else {
		cs := alHead(alHead(csList))
		csb := alWrap(alShl(1, cs))
		touch := ((!((defM & csb) == 0)) || (!((live & csb) == 0)) || (!((nlive & csb) == 0)))
		return xaBeX64RcsUpdInterf(
			alTail(csList),
			defM,
			live,
			nlive,
			func() any {
				if alTruthy(touch) {
					cur := alGet(interf, cs)
					return alPut(interf, cs, (func() any { if (cur == nil) { return 0 }; return cur }() | ((defM | (live | nlive)) & 65535)))
				} else {
					return interf
				}
			}(),
		)
	}
}

// Walk one block's reversed instructions backward accumulating exact GPR interference for `cs-list`.
func xaBeX64RcsInterfBlk(revInsts any, live any, csList any, lblToBid any, liveInM any, callArityM any, retMask any, interf any) any {
	if (revInsts == nil) {
		return interf
	} else {
		ins := alHead(revInsts)
		nlive := xaBeX64LvStep(ins, live, lblToBid, liveInM, callArityM, retMask)
		defM := xaBeX64RcsDefMask(ins, lblToBid)
		i1 := xaBeX64RcsUpdInterf(csList, defM, live, nlive, interf)
		return xaBeX64RcsInterfBlk(alTail(revInsts), nlive, csList, lblToBid, liveInM, callArityM, retMask, i1)
	}
}

// Accumulate exact GPR interference across all blocks `0..nb-1`.
func xaBeX64RcsInterfBlks(blks any, i any, nb any, csList any, lblToBid any, liveInM any, callArityM any, retMask any, interf any) any {
	if (i >= nb) {
		return interf
	} else {
		blk := alVecRef(blks, i)
		ftP := alAt(blk, 3)
		ftRaw := func() any { if (alTruthy(ftP) && (alWrap((i + 1)) < nb)) { return alGet(liveInM, alWrap((i + 1))) }; return nil }()
		liveOut := func() any { if (ftRaw == nil) { return 0 }; return ftRaw }()
		i1 := xaBeX64RcsInterfBlk(
			alAt(blk, 2),
			liveOut,
			csList,
			lblToBid,
			liveInM,
			callArityM,
			retMask,
			interf,
		)
		return xaBeX64RcsInterfBlks(
			blks,
			alWrap((i + 1)),
			nb,
			csList,
			lblToBid,
			liveInM,
			callArityM,
			retMask,
			i1,
		)
	}
}

// Greedily assign free caller-saved GPRs from `(10 0 1 2 6 7 8 9)` to non-interfering callee-saved GPRs in `cs-list`.
func xaBeX64RcsAssign(csList any, interf any, usedT any, remapM any, dropOffM any) any {
	if (csList == nil) {
		return alCons(remapM, dropOffM)
	} else {
		p := alHead(csList)
		cs := alHead(p)
		off := alTail(p)
		im0 := alGet(interf, cs)
		im := (func() any { if (im0 == nil) { return 0 }; return im0 }() | usedT)
		tReg := xaBeX64LvPickFreeSc(-1, im, []any{10, 0, 1, 2, 6, 7, 8, 9})
		if (tReg < 0) {
			return xaBeX64RcsAssign(alTail(csList), interf, usedT, remapM, dropOffM)
		} else {
			return xaBeX64RcsAssign(
				alTail(csList),
				interf,
				(usedT | alWrap(alShl(1, tReg))),
				alPut(remapM, cs, tReg),
				alPut(dropOffM, off, cs),
			)
		}
	}
}

// Lookup remapped GPR id for `r` in `remap-m`, returning `r` when unmapped.
func xaBeX64RcsR(r any, remapM any) any {
	h := alGet(remapM, r)
	if (h == nil) {
		return r
	} else {
		return h
	}
}

// Substitute all GPR operands of `ins` according to `remap-m` (returns `'drop` on self-move `(1 r r)`).
func xaBeX64RcsSubstIns(ins any, remapM any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 0, 5, 6, 7, 8, 9, 20, 21, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 68, 75, 82, 83, 85, 86, 87, 88, 89, 90, 91, 94, 99, 100, 101, 102, 103, 104, 105, 108, 109, 110, 112, 113, 116, 117, 118, 119, 123, 124, 125, 129, 130, 131, 133, 150, 152, 153, 154, 155, 156, 157, 158, 159, 160, 161, 162, 164, 165, 166, 167, 168, 169, 170, 172, 173, 174, 175, 176:
		return ins
	case 1:
		d := xaBeX64RcsR(nth(1, ins), remapM)
		s := xaBeX64RcsR(nth(2, ins), remapM)
		if (d == s) {
			return alSym("drop")
		} else {
			return []any{1, d, s}
		}
	case 18, 19, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 138, 141:
		return []any{op, xaBeX64RcsR(nth(1, ins), remapM)}
	case 4, 10, 11, 12, 13, 15, 16, 31, 32, 33, 34, 35, 36, 70, 80, 84, 93, 132, 137:
		return []any{op, xaBeX64RcsR(nth(1, ins), remapM), nth(2, ins)}
	case 17, 71, 79, 92:
		return []any{op, nth(1, ins), xaBeX64RcsR(nth(2, ins), remapM)}
	case 22, 23, 24, 25, 26, 27, 28, 29, 30, 37, 56, 69, 78, 139, 163:
		return []any{op, xaBeX64RcsR(nth(1, ins), remapM), xaBeX64RcsR(nth(2, ins), remapM)}
	case 2, 14, 38, 77, 135, 143:
		return []any{op, xaBeX64RcsR(nth(1, ins), remapM), xaBeX64RcsR(nth(2, ins), remapM), nth(3, ins)}
	case 3, 39, 72, 73, 74, 136, 144:
		return []any{op, xaBeX64RcsR(nth(1, ins), remapM), nth(2, ins), xaBeX64RcsR(nth(3, ins), remapM)}
	case 142:
		return []any{142, xaBeX64RcsR(nth(1, ins), remapM), nth(2, ins), nth(3, ins)}
	case 76:
		return []any{76, nth(1, ins), xaBeX64RcsR(nth(2, ins), remapM), xaBeX64RcsR(nth(3, ins), remapM)}
	case 140:
		return []any{140, nth(1, ins), xaBeX64RcsR(nth(2, ins), remapM)}
	case 145:
		return []any{145, nth(1, ins), xaBeX64RcsR(nth(2, ins), remapM), xaBeX64RcsR(nth(3, ins), remapM)}
	case 148:
		return []any{
			148,
			xaBeX64RcsR(nth(1, ins), remapM),
			xaBeX64RcsR(nth(2, ins), remapM),
			xaBeX64RcsR(nth(3, ins), remapM),
			nth(4, ins),
			nth(5, ins),
		}
	case 40, 42, 44, 120:
		t4 := alTail(alTail(alTail(alTail(ins))))
		if pairp(t4) {
			return []any{
				op,
				xaBeX64RcsR(nth(1, ins), remapM),
				xaBeX64RcsR(nth(2, ins), remapM),
				xaBeX64RcsR(nth(3, ins), remapM),
				alHead(t4),
			}
		} else {
			return []any{
				op,
				xaBeX64RcsR(nth(1, ins), remapM),
				xaBeX64RcsR(nth(2, ins), remapM),
				xaBeX64RcsR(nth(3, ins), remapM),
			}
		}
	case 41, 43, 45:
		t4 := alTail(alTail(alTail(alTail(ins))))
		if pairp(t4) {
			return []any{
				op,
				xaBeX64RcsR(nth(1, ins), remapM),
				xaBeX64RcsR(nth(2, ins), remapM),
				xaBeX64RcsR(nth(3, ins), remapM),
				alHead(t4),
			}
		} else {
			return []any{
				op,
				xaBeX64RcsR(nth(1, ins), remapM),
				xaBeX64RcsR(nth(2, ins), remapM),
				xaBeX64RcsR(nth(3, ins), remapM),
			}
		}
	case 81, 95, 97, 106, 111, 114, 121, 126, 127, 134, 171:
		return []any{op, nth(1, ins), xaBeX64RcsR(nth(2, ins), remapM), nth(3, ins)}
	case 96, 98, 107, 115, 122, 128, 151:
		return []any{op, xaBeX64RcsR(nth(1, ins), remapM), nth(2, ins), nth(3, ins)}
	default:
		return ins
	}
}

// Rewrite IR applying `remap-m` and dropping saves/restores for slots in `drop-off-m`.
func xaBeX64RcsRewrite(xs any, remapM any, dropOffM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (((op == 3) && (nth(1, ins) == 5) && alHas(dropOffM, nth(2, ins))) ||
			((op == 2) && (nth(2, ins) == 5) && alHas(dropOffM, nth(3, ins)))) {
			return xaBeX64RcsRewrite(alTail(xs), remapM, dropOffM, acc)
		} else {
			rw := xaBeX64RcsSubstIns(ins, remapM)
			return xaBeX64RcsRewrite(
				alTail(xs),
				remapM,
				dropOffM,
				func() any { if alEq(rw, alSym("drop")) { return acc }; return alCons(rw, acc) }(),
			)
		}
	}
}

// Check whether an uncounted leaf IR list uses `rbp` (5) or `rsp` (4) ONLY in canonical frame setup/teardown
// and the entry stack guard `(22 4 11)`.
func xaBeX64RcsCanStripFrameP(xs any, seenPro any) any {
	if (xs == nil) {
		return seenPro
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if alEqual(ins, []any{22, 4, 11}) {
			return xaBeX64RcsCanStripFrameP(alTail(xs), seenPro)
		} else if ((!alTruthy(seenPro)) &&
			alEqual(ins, []any{18, 5}) &&
			pairp(alTail(xs)) &&
			alEqual(nth(1, xs), []any{1, 5, 4}) &&
			pairp(alTail(alTail(xs))) &&
			alEqual(nth(2, xs), []any{20, 0})) {
			after3 := alTail(alTail(alTail(xs)))
			if (pairp(after3) && (alHead(alHead(after3)) == 12) && (nth(1, alHead(after3)) == 4)) {
				return xaBeX64RcsCanStripFrameP(alTail(after3), true)
			} else {
				return xaBeX64RcsCanStripFrameP(after3, true)
			}
		} else if (alTruthy(seenPro) &&
			alEqual(ins, []any{1, 4, 5}) &&
			pairp(alTail(xs)) &&
			alEqual(nth(1, xs), []any{19, 5})) {
			return xaBeX64RcsCanStripFrameP(alTail(alTail(xs)), true)
		} else {
			u := xaBeX64LvScRwMask(ins, 0)
			if ((op == 0) ||
				(op == 5) ||
				(op == 6) ||
				(op == 7) ||
				(op == 8) ||
				(op == 21) ||
				(op == 51) ||
				(op == 52) ||
				(op == 54) ||
				(op == 55) ||
				(op == 68) ||
				(op == 75)) {
				return xaBeX64RcsCanStripFrameP(alTail(xs), seenPro)
			} else if ((op == 57) ||
				(op == 58) ||
				(op == 63) ||
				(op == 64) ||
				(op == 65) ||
				(op == 66) ||
				(op == 67) ||
				(op == 137) ||
				(op == 138)) {
				if ((nth(1, ins) == 4) || (nth(1, ins) == 5)) {
					return nil
				} else {
					return xaBeX64RcsCanStripFrameP(alTail(xs), seenPro)
				}
			} else if ((op == 69) || (op == 78) || (op == 139)) {
				if ((nth(1, ins) == 4) || (nth(1, ins) == 5) || (nth(2, ins) == 4) || (nth(2, ins) == 5)) {
					return nil
				} else {
					return xaBeX64RcsCanStripFrameP(alTail(xs), seenPro)
				}
			} else if ((u >= 0) && ((u & 48) == 0)) {
				return xaBeX64RcsCanStripFrameP(alTail(xs), seenPro)
			} else {
				return nil
			}
		}
	}
}

// Strip canonical uncounted frame setup `(18 5) (1 5 4) (20 0) [(12 4 N)]` and epilogues `(1 4 5) (19 5)`.
func xaBeX64RcsStripFrame(xs any, seenPro any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		if ((!alTruthy(seenPro)) &&
			alEqual(ins, []any{18, 5}) &&
			pairp(alTail(xs)) &&
			alEqual(nth(1, xs), []any{1, 5, 4}) &&
			pairp(alTail(alTail(xs))) &&
			alEqual(nth(2, xs), []any{20, 0})) {
			after3 := alTail(alTail(alTail(xs)))
			if (pairp(after3) && (alHead(alHead(after3)) == 12) && (nth(1, alHead(after3)) == 4)) {
				return xaBeX64RcsStripFrame(alTail(after3), true, acc)
			} else {
				return xaBeX64RcsStripFrame(after3, true, acc)
			}
		} else if (alTruthy(seenPro) &&
			alEqual(ins, []any{1, 4, 5}) &&
			pairp(alTail(xs)) &&
			alEqual(nth(1, xs), []any{19, 5})) {
			return xaBeX64RcsStripFrame(alTail(alTail(xs)), true, acc)
		} else {
			return xaBeX64RcsStripFrame(alTail(xs), seenPro, alCons(ins, acc))
		}
	}
}

// Mark any callee-saved GPR unexpectedly live at function entry as non-remappable (65535).
func xaBeX64RcsBanEntryLive(csList any, entryIn any, interf any) any {
	if (csList == nil) {
		return interf
	} else {
		cs := alHead(alHead(csList))
		return xaBeX64RcsBanEntryLive(
			alTail(csList),
			entryIn,
			func() any { if (!((entryIn & alWrap(alShl(1, cs))) == 0)) { return alPut(interf, cs, 65535) }; return interf }(),
		)
	}
}

// Post-liveness callee-saved register remapper for uncounted framed functions: uses exact 17-bit interference to
// remap callee-saved `rbx`/`r14`/`r15` into free caller-saved GPRs, drops their saves/restores, and recovers a
// 100% frameless leaf whenever all callee-saved regs, calls, and frame accesses are eliminated.
func xaBeX64RemapCalleeSaved(ir any, fr any, cloSelfVids any, hasFpGetP any, callArityM any) any {
	if ((ir == nil) ||
		alTruthy(xaBeX64FrFramelessP(fr)) ||
		alTruthy(xaBeX64FrCountedP(fr)) ||
		(xaBeX64FrSavedRawOffs(fr) == nil) ||
		(!(xaBeX64FrProfFid(fr) == nil)) ||
		alTruthy(xaBeX64FrHasSimd(fr)) ||
		(xaBeX64FrAllocaBase(fr) < 0) ||
		alTruthy(hasFpGetP)) {
		return ir
	} else {
		sb := xaBeX64RcsBuildSaved(xaBeX64FrSavedRawOffs(fr), nil, map[any]any{}, 0)
		csList := nth(0, sb)
		csOffM := nth(1, sb)
		csMask := nth(2, sb)
		chk := xaBeX64RcsCheck(ir, csOffM, nil)
		if (!alTruthy(alHead(chk))) {
			return ir
		} else {
			hasCall := alTail(chk)
			irM := xaBeX64RcsMaskSr(ir, csOffM, nil)
			sp := xaBeX64LvSplit(irM, nil, nil, 0, nil, nil, nil, nil, nil, map[any]any{})
			blksRaw := nth(0, sp)
			lblToBid := nth(1, sp)
			retMask := (func() any { if alTruthy(nth(2, sp)) { return 61759 }; return 61497 }() & (131071 ^ csMask))
			if (blksRaw == nil) {
				return ir
			} else {
				blks := xaBeX64LvPrepBlks(blksRaw, lblToBid, callArityM, retMask, nil)
				nb := alLen(blks)
				liveInM := xaBeX64LvSolve(blks, nb, lblToBid, map[any]any{}, callArityM, retMask, 0)
				if (liveInM == nil) {
					return ir
				} else {
					entryIn0 := alGet(liveInM, 0)
					entryIn := (func() any { if (entryIn0 == nil) { return 0 }; return entryIn0 }() | func() any { if pairp(cloSelfVids) { return 1024 }; return 0 }())
					initInterf := xaBeX64RcsBanEntryLive(csList, entryIn, map[any]any{})
					i0 := xaBeX64RcsInterfBlks(blks, 0, nb, csList, lblToBid, liveInM, callArityM, retMask, initInterf)
					asgn := xaBeX64RcsAssign(
						csList,
						i0,
						func() any { if pairp(cloSelfVids) { return 1024 }; return 0 }(),
						map[any]any{},
						map[any]any{},
					)
					remapM := alHead(asgn)
					dropOffM := alTail(asgn)
					if (alLen(remapM) == 0) {
						return ir
					} else {
						irRw := xaBeX64RcsRewrite(ir, remapM, dropOffM, nil)
						if ((!alTruthy(hasCall)) &&
							(alLen(dropOffM) == xaListLen(csList)) &&
							alTruthy(xaBeX64RcsCanStripFrameP(irRw, nil))) {
							return xaBeX64RcsStripFrame(irRw, nil, nil)
						} else {
							return irRw
						}
					}
				}
			}
		}
	}
}

// Return `(cons rmask wmask)` of GPRs read/written by a pure/load/cmp instruction allowed in shrink-wrap hoisted
// prefixes or clean early-exit bodies, or nil on disallowed ops (calls, stores, push/pop, branches, or unmodeled ops).
func xaBeX64SwPureInfo(ins any, allowGsiP any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 1:
		return alCons(alWrap(alShl(1, nth(2, ins))), alWrap(alShl(1, nth(1, ins))))
	case 4, 15, 16, 70:
		return alCons(0, alWrap(alShl(1, nth(1, ins))))
	case 10, 13:
		return alCons(alWrap(alShl(1, nth(1, ins))), 0)
	case 22, 28:
		return alCons((alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins)))), 0)
	case 11, 12, 31, 32, 33, 34, 35, 36, 61, 62, 137, 138, 141:
		b := alWrap(alShl(1, nth(1, ins)))
		return alCons(b, b)
	case 23, 24, 25, 26, 37:
		db := alWrap(alShl(1, nth(1, ins)))
		return alCons((db | alWrap(alShl(1, nth(2, ins)))), db)
	case 27, 163:
		d := nth(1, ins)
		s := nth(2, ins)
		if (d == s) {
			return alCons(0, alWrap(alShl(1, d)))
		} else {
			return alCons((alWrap(alShl(1, d)) | alWrap(alShl(1, s))), alWrap(alShl(1, d)))
		}
	case 56, 69, 77, 78, 139:
		return alCons(alWrap(alShl(1, nth(2, ins))), alWrap(alShl(1, nth(1, ins))))
	case 2, 14, 38, 135, 143:
		return alCons(alWrap(alShl(1, nth(2, ins))), alWrap(alShl(1, nth(1, ins))))
	case 40, 42, 44, 120, 148:
		return alCons((alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins)))), alWrap(alShl(1, nth(1, ins))))
	case 76:
		db := alWrap(alShl(1, nth(2, ins)))
		return alCons((db | alWrap(alShl(1, nth(3, ins)))), db)
	case 140:
		b := alWrap(alShl(1, nth(2, ins)))
		return alCons(b, b)
	case 145:
		return alCons(alWrap(alShl(1, nth(3, ins))), alWrap(alShl(1, nth(2, ins))))
	case 150:
		if alTruthy(allowGsiP) {
			return alCons(0, 0)
		} else {
			return nil
		}
	default:
		return nil
	}
}

// Return the bitmask of GPRs read or written by a pure/load/cmp instruction allowed in shrink-wrap hoisted prefixes
// or clean early-exit bodies (returns -1 on disallowed ops such as calls, stores, push/pop, or branches).
func xaBeX64SwPureRw(ins any, allowGsiP any) any {
	pi := xaBeX64SwPureInfo(ins, allowGsiP)
	if (pi == nil) {
		return -1
	} else {
		return (alHead(pi) | alTail(pi))
	}
}

// True when `r` is a callee-saved GPR (`rbx`=3, `r14`=14, `r15`=15) eligible for entry-copy sinking.
func xaBeX64SwCsRegP(r any) any {
	return ((r == 3) || (r == 14) || (r == 15))
}

// True when `r` is a caller-saved GPR (`rax,rcx,rdx,rsi,rdi,r8,r9,r10`, never `rsp`/`rbp`/`r11`/`r12`/`r13`) safe as
// a sunk entry-copy source (none has low 3 bits == 4, so SIB substitution is always legal).
func xaBeX64SwCallerSrcP(r any) any {
	return ((r == 0) || (r == 1) || (r == 2) || (r == 6) || (r == 7) || (r == 8) || (r == 9) || (r == 10))
}

// Verify every callee-saved GPR in `{3, 14, 15}` read by `rmask` has an active entry copy in `cs-copy-m`.
func xaBeX64SwCsReadsOkP(rmask any, csCopyM any) any {
	return ((((rmask & 8) == 0) || alHas(csCopyM, 3)) &&
		(((rmask & 16384) == 0) || alHas(csCopyM, 14)) &&
		(((rmask & 32768) == 0) || alHas(csCopyM, 15)))
}

// Verify no callee-saved GPR read by `rmask` maps via `cs-copy-m` to a source register already overwritten in `written`.
func xaBeX64SwCsSrcsUnclobP(rmask any, csCopyM any, written any) any {
	return ((((rmask & 8) == 0) || ((written & alWrap(alShl(1, alGet(csCopyM, 3)))) == 0)) &&
		(((rmask & 16384) == 0) || ((written & alWrap(alShl(1, alGet(csCopyM, 14)))) == 0)) &&
		(((rmask & 32768) == 0) || ((written & alWrap(alShl(1, alGet(csCopyM, 15)))) == 0)))
}

// Forward-substitute `cs-copy-m` into a straight-line pure body, checking `forbid-wm` and source clobbers;
// returns `(list t rewritten-body written-mask)` or `(list nil nil 0)`.
func xaBeX64SwSubstBody(body any, csCopyM any, written any, forbidWm any, allowGsiP any, acc any) any {
	if (body == nil) {
		return []any{true, reverse(acc), written}
	} else {
		ins := alHead(body)
		pi := xaBeX64SwPureInfo(ins, allowGsiP)
		if (pi == nil) {
			return []any{nil, nil, 0}
		} else {
			rm := alHead(pi)
			wm := alTail(pi)
			if ((!((rm & 48) == 0)) ||
				(!((wm & forbidWm) == 0)) ||
				(!(alTruthy(xaBeX64SwCsReadsOkP(rm, csCopyM)))) ||
				(!(alTruthy(xaBeX64SwCsSrcsUnclobP(rm, csCopyM, written))))) {
				return []any{nil, nil, 0}
			} else {
				rw := func() any { if (alLen(csCopyM) == 0) { return ins }; return xaBeX64RcsSubstIns(ins, csCopyM) }()
				if alEq(rw, alSym("drop")) {
					return xaBeX64SwSubstBody(alTail(body), csCopyM, written, forbidWm, allowGsiP, acc)
				} else {
					return xaBeX64SwSubstBody(alTail(body), csCopyM, (written | wm), forbidWm, allowGsiP, alCons(rw, acc))
				}
			}
		}
	}
}

// Verify local label `tgt` appears in `xs` and immediately discards incoming RFLAGS.
func xaBeX64SwLblFlagsDeadP(xs any, tgt any) any {
	if (xs == nil) {
		return nil
	} else if ((alHead(alHead(xs)) == 0) && alEqual(nth(1, alHead(xs)), tgt)) {
		return xaBeX64PeepFlagsDeadNextP(alTail(xs), nil, 16)
	} else {
		return xaBeX64SwLblFlagsDeadP(alTail(xs), tgt)
	}
}

// Split a framed function IR into `(list pre-pro pro-rev rest spill-reg-mask)` for early-exit shrink-wrapping,
// absorbing up to 2 initial entry-param spills `(3 5 off caller-reg)` right after the prologue; returns nil on mismatch.
func xaBeX64SwSplitPro(xs any, phase any, preAcc any, proAcc any, nsp any, spillM any) any {
	if (xs == nil) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		__xar_case_k := phase
		switch __xar_case_k {
		case 0:
			if ((op == 0) ||
				alEqual(ins, []any{70, 11, 504}) ||
				alEqual(ins, []any{22, 4, 11}) ||
				alEqual(ins, []any{5, "be", "rt_sb_stack_err"})) {
				return xaBeX64SwSplitPro(alTail(xs), 0, alCons(ins, preAcc), proAcc, nsp, spillM)
			} else if alEqual(ins, []any{18, 5}) {
				return xaBeX64SwSplitPro(alTail(xs), 1, preAcc, alCons(ins, proAcc), nsp, spillM)
			} else {
				return nil
			}
		case 1:
			if alEqual(ins, []any{1, 5, 4}) {
				return xaBeX64SwSplitPro(alTail(xs), 2, preAcc, alCons(ins, proAcc), nsp, spillM)
			} else {
				return nil
			}
		case 2:
			if ((op == 20) && numberp(nth(1, ins))) {
				return xaBeX64SwSplitPro(alTail(xs), 3, preAcc, alCons(ins, proAcc), nsp, spillM)
			} else {
				return nil
			}
		case 3:
			if (((op == 18) &&
					alTruthy(func() any {
						r := nth(1, ins)
						return ((r == 3) || (r == 14) || (r == 15))
					}())) ||
				alEqual(ins, []any{20, 7})) {
				return xaBeX64SwSplitPro(alTail(xs), 3, preAcc, alCons(ins, proAcc), nsp, spillM)
			} else if ((op == 12) && (nth(1, ins) == 4)) {
				return xaBeX64SwSplitPro(alTail(xs), 4, preAcc, alCons(ins, proAcc), nsp, spillM)
			} else {
				return xaBeX64SwSplitPro(xs, 4, preAcc, proAcc, nsp, spillM)
			}
		case 4:
			if ((op == 3) &&
				(nth(1, ins) == 5) &&
				(nth(2, ins) < -8) &&
				alTruthy(func() any {
					r := nth(3, ins)
					return ((r == 3) || (r == 14) || (r == 15))
				}())) {
				return xaBeX64SwSplitPro(alTail(xs), 4, preAcc, alCons(ins, proAcc), nsp, spillM)
			} else if ((op == 142) && (nth(1, ins) == 5) && (nth(2, ins) < -8) && alEqual(nth(3, ins), 7)) {
				return xaBeX64SwSplitPro(alTail(xs), 4, preAcc, alCons(ins, proAcc), nsp, spillM)
			} else {
				return xaBeX64SwSplitPro(xs, 5, preAcc, proAcc, nsp, spillM)
			}
		case 5:
			if ((nsp < 2) &&
				(op == 3) &&
				(nth(1, ins) == 5) &&
				(nth(2, ins) < -8) &&
				alTruthy(func() any {
					r := nth(3, ins)
					return ((r == 0) || (r == 1) || (r == 2) || (r == 6) || (r == 7) || (r == 8) || (r == 9))
				}())) {
				return xaBeX64SwSplitPro(
					alTail(xs),
					5,
					preAcc,
					alCons(ins, proAcc),
					alWrap((nsp + 1)),
					(spillM | alWrap(alShl(1, nth(3, ins)))),
				)
			} else {
				return []any{reverse(preAcc), reverse(proAcc), xs, spillM}
			}
		default:
			return nil
		}
	}
}

// Parse a clean epilogue tail `[0..3 callee restores]; (1 4 5); (19 5); (21) | (7 ext-lbl)`, returning the terminator or nil.
func xaBeX64SwParseEpi(xs any, nrest any) any {
	if (xs == nil) {
		return nil
	} else if ((nrest < 3) &&
		(alHead(alHead(xs)) == 2) &&
		(nth(2, alHead(xs)) == 5) &&
		(nth(3, alHead(xs)) < 0) &&
		alTruthy(func() any {
			r := nth(1, alHead(xs))
			return ((r == 3) || (r == 14) || (r == 15))
		}())) {
		return xaBeX64SwParseEpi(alTail(xs), alWrap((nrest + 1)))
	} else if (alEqual(alHead(xs), []any{1, 4, 5}) &&
		pairp(alTail(xs)) &&
		alEqual(nth(1, xs), []any{19, 5}) &&
		pairp(alTail(alTail(xs)))) {
		tm := nth(2, xs)
		top := alHead(tm)
		if (top == 21) {
			return tm
		} else if ((top == 7) && (!(alTruthy(xaBeX64PeepLocalLblP(nth(1, tm)))))) {
			return tm
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Parse a clean early-exit block body (0..6 pure ops + clean epilogue), returning `(cons body term)` or nil.
// When `allow-empty-tail-p` is nil, reject empty-body external tailcalls `(7 ext)` so downstream `xa-peep-opt`
// never threads `(5 cc L); L: (7 ext)` into a cross-function `jcc` disallowed by `alien-ir-verify`.
func xaBeX64SwParseExitBody(xs any, k any, acc any, allowEmptyTailP any) any {
	epi := xaBeX64SwParseEpi(xs, 0)
	if (!(epi == nil)) {
		if ((acc == nil) && (alHead(epi) == 7) && (!alTruthy(allowEmptyTailP))) {
			return nil
		} else {
			return alCons(reverse(acc), epi)
		}
	} else if ((xs == nil) || (k >= 6)) {
		return nil
	} else {
		ins := alHead(xs)
		rw := xaBeX64SwPureRw(ins, true)
		dm := xaBeX64RcsDefMask(ins, nil)
		if ((rw >= 0) && ((rw & 48) == 0) && ((dm & 61496) == 0)) {
			return xaBeX64SwParseExitBody(alTail(xs), alWrap((k + 1)), alCons(ins, acc), allowEmptyTailP)
		} else {
			return nil
		}
	}
}

// Parse a 1-hop split early-exit block (`0..3` pure ops + `(5 cc2 L_framed)` with flags dead at `L_framed` + clean exit),
// returning `(list 'split chk-body cc2 L_framed eb)` or nil.
func xaBeX64SwParseSplitExit(xs any, k any, acc any, allowEmptyTailP any, fullRest any) any {
	if (xs == nil) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 5) &&
			alTruthy(xaBeX64PeepLocalLblP(nth(2, ins))) &&
			alTruthy(xaBeX64SwLblFlagsDeadP(fullRest, nth(2, ins)))) {
			eb := xaBeX64SwParseExitBody(alTail(xs), 0, nil, allowEmptyTailP)
			if (eb == nil) {
				return nil
			} else {
				return []any{alSym("split"), reverse(acc), nth(1, ins), nth(2, ins), eb}
			}
		} else if (k >= 3) {
			return nil
		} else {
			pi := xaBeX64SwPureInfo(ins, nil)
			if ((!(pi == nil)) && ((alHead(pi) & 48) == 0) && ((alTail(pi) & 61496) == 0)) {
				return xaBeX64SwParseSplitExit(
					alTail(xs),
					alWrap((k + 1)),
					alCons(ins, acc),
					allowEmptyTailP,
					fullRest,
				)
			} else {
				return nil
			}
		}
	}
}

// Collect candidate local `jcc` target labels reachable in the pure straight-line entry prefix (sinking entry copies
// `mov cs, caller` into `cs-copy-m`), as a fast O(1) filter before scanning exit blocks.
func xaBeX64SwPrefixCands(xs any, csCopyM any, forbidWm any, written any, candM any) any {
	if (xs == nil) {
		return candM
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (op == 5) {
			tgt := nth(2, ins)
			if alTruthy(xaBeX64PeepLocalLblP(tgt)) {
				return xaBeX64SwPrefixCands(
					alTail(xs),
					csCopyM,
					forbidWm,
					written,
					alPut(func() any { if (candM == nil) { return map[any]any{} }; return candM }(), tgt, true),
				)
			} else {
				return candM
			}
		} else if ((op == 1) &&
			alTruthy(xaBeX64SwCsRegP(nth(1, ins))) &&
			alTruthy(xaBeX64SwCallerSrcP(nth(2, ins))) &&
			(!(alHas(csCopyM, nth(1, ins)))) &&
			((written & alWrap(alShl(1, nth(2, ins)))) == 0)) {
			return xaBeX64SwPrefixCands(
				alTail(xs),
				alPut(csCopyM, nth(1, ins), nth(2, ins)),
				(forbidWm | alWrap(alShl(1, nth(2, ins)))),
				written,
				candM,
			)
		} else {
			pi := xaBeX64SwPureInfo(ins, nil)
			if ((!(pi == nil)) &&
				((alHead(pi) & 48) == 0) &&
				((alTail(pi) & forbidWm) == 0) &&
				alTruthy(xaBeX64SwCsReadsOkP(alHead(pi), csCopyM))) {
				return xaBeX64SwPrefixCands(alTail(xs), csCopyM, forbidWm, (written | alTail(pi)), candM)
			} else {
				return candM
			}
		}
	}
}

// Collect clean direct or 1-hop split early-exit blocks ONLY for local labels present in `cand-m`.
func xaBeX64SwCollectExits(xs any, fullRest any, candM any, allowEmptyTailP any, allowSplitP any, m any) any {
	if (xs == nil) {
		return m
	} else {
		ins := alHead(xs)
		if ((alHead(ins) == 0) && alHas(candM, nth(1, ins))) {
			eb := xaBeX64SwParseExitBody(alTail(xs), 0, nil, allowEmptyTailP)
			spec := func() any {
				if (!(eb == nil)) {
					return alCons(alSym("direct"), eb)
				} else if alTruthy(allowSplitP) {
					return xaBeX64SwParseSplitExit(alTail(xs), 0, nil, allowEmptyTailP, fullRest)
				} else {
					return nil
				}
			}()
			return xaBeX64SwCollectExits(
				alTail(xs),
				fullRest,
				candM,
				allowEmptyTailP,
				allowSplitP,
				func() any { if (spec == nil) { return m }; return alPut(m, nth(1, ins), spec) }(),
			)
		} else {
			return xaBeX64SwCollectExits(alTail(xs), fullRest, candM, allowEmptyTailP, allowSplitP, m)
		}
	}
}

// Build a validated frameless exit stub spec for `spec` under active `cs-copy-m`, `forbid-wm`, `sunk-movs`, and
// `allow-empty-tail-p` (re-checking emptiness after `'drop` self-move elision so `xa-peephole-o2` never threads a
// cross-function `jcc` disallowed by `alien-ir-verify`), or nil.
func xaBeX64SwBuildStub(spec any, csCopyM any, forbidWm any, sunkMovs any, allowEmptyTailP any) any {
	if alEq(alHead(spec), alSym("direct")) {
		eb := alTail(spec)
		term := alTail(eb)
		sb := xaBeX64SwSubstBody(alHead(eb), csCopyM, 0, 61496, true, nil)
		if (alTruthy(nth(0, sb)) &&
			(alTruthy(allowEmptyTailP) || (!(alHead(term) == 7)) || pairp(nth(1, sb)))) {
			return []any{alSym("direct"), nth(1, sb), term}
		} else {
			return nil
		}
	} else {
		chkBody := nth(1, spec)
		cc2 := nth(2, spec)
		lfrm := nth(3, spec)
		eb := nth(4, spec)
		term := alTail(eb)
		sb1 := xaBeX64SwSubstBody(chkBody, csCopyM, 0, forbidWm, nil, nil)
		if (!(alTruthy(nth(0, sb1)))) {
			return nil
		} else {
			sb2 := xaBeX64SwSubstBody(alHead(eb), csCopyM, nth(2, sb1), 61496, true, nil)
			if (alTruthy(nth(0, sb2)) &&
				(alTruthy(allowEmptyTailP) || (!(alHead(term) == 7)) || pairp(nth(1, sb2)))) {
				return []any{alSym("split"), nth(1, sb1), cc2, lfrm, nth(1, sb2), term, reverse(sunkMovs)}
			} else {
				return nil
			}
		}
	}
}

// Scan the straight-line entry prefix of `rest` for the longest hoistable sequence ending at a validated early-exit
// `jcc` where RFLAGS is dead before entering the prologue; sinks `mov cs, caller` copies into `sunk-movs`.
func xaBeX64SwScanPrefix(xs any, cleanExits any, csCopyM any, sunkMovs any, forbidWm any, written any, allowEt any, pfxAcc any, best any) any {
	if (xs == nil) {
		return best
	} else {
		ins := alHead(xs)
		r1 := alTail(xs)
		op := alHead(ins)
		if (op == 5) {
			lex := nth(2, ins)
			spec := func() any { if alHas(cleanExits, lex) { return alGet(cleanExits, lex) }; return nil }()
			built := func() any { if (spec == nil) { return nil }; return xaBeX64SwBuildStub(spec, csCopyM, forbidWm, sunkMovs, allowEt) }()
			if (built == nil) {
				return best
			} else {
				pfx1 := alCons([]any{alSym("sw-br"), nth(1, ins), lex, built}, pfxAcc)
				nbest := func() any { if alTruthy(xaBeX64PeepFlagsDeadNextP(r1, nil, 16)) { return []any{pfx1, r1, reverse(sunkMovs)} }; return best }()
				return xaBeX64SwScanPrefix(r1, cleanExits, csCopyM, sunkMovs, forbidWm, written, allowEt, pfx1, nbest)
			}
		} else if ((op == 1) &&
			alTruthy(xaBeX64SwCsRegP(nth(1, ins))) &&
			alTruthy(xaBeX64SwCallerSrcP(nth(2, ins))) &&
			(!(alHas(csCopyM, nth(1, ins)))) &&
			((written & alWrap(alShl(1, nth(2, ins)))) == 0)) {
			return xaBeX64SwScanPrefix(
				r1,
				cleanExits,
				alPut(csCopyM, nth(1, ins), nth(2, ins)),
				alCons(ins, sunkMovs),
				(forbidWm | alWrap(alShl(1, nth(2, ins)))),
				written,
				allowEt,
				pfxAcc,
				best,
			)
		} else {
			pi := xaBeX64SwPureInfo(ins, nil)
			if ((!(pi == nil)) &&
				((alHead(pi) & 48) == 0) &&
				((alTail(pi) & forbidWm) == 0) &&
				alTruthy(xaBeX64SwCsReadsOkP(alHead(pi), csCopyM))) {
				rw := func() any { if (alLen(csCopyM) == 0) { return ins }; return xaBeX64RcsSubstIns(ins, csCopyM) }()
				return xaBeX64SwScanPrefix(
					r1,
					cleanExits,
					csCopyM,
					sunkMovs,
					forbidWm,
					(written | alTail(pi)),
					allowEt,
					func() any { if alEq(rw, alSym("drop")) { return pfxAcc }; return alCons(rw, pfxAcc) }(),
					best,
				)
			} else {
				return best
			}
		}
	}
}

// Materialize hoisted prefix `sw-br` entries into fresh frameless local `.Lsw_` direct or split exit stubs
// (keeping all `jcc` targets strictly local for `alien-ir-verify` compatibility).
func xaBeX64SwRewritePfx(xs any, pro any, stubLblM any, cmod any, pfxAcc any, stubsAcc any) any {
	if (xs == nil) {
		return []any{reverse(pfxAcc), reverse(stubsAcc), cmod}
	} else {
		ins := alHead(xs)
		if alEq(alHead(ins), alSym("sw-br")) {
			cc := nth(1, ins)
			lex := nth(2, ins)
			built := nth(3, ins)
			if (alEq(alHead(built), alSym("direct")) &&
				alHas(stubLblM, lex) &&
				alEqual(alTail(alGet(stubLblM, lex)), built)) {
				return xaBeX64SwRewritePfx(
					alTail(xs),
					pro,
					stubLblM,
					cmod,
					alCons([]any{5, cc, alHead(alGet(stubLblM, lex))}, pfxAcc),
					stubsAcc,
				)
			} else {
				lp := xaCmodLabel(".Lsw_", cmod)
				slbl := alHead(lp)
				cmod1 := alTail(lp)
				if alEq(alHead(built), alSym("direct")) {
					st1 := alCons(nth(2, built), xaRevPrepend(nth(1, built), alCons([]any{0, slbl}, stubsAcc)))
					return xaBeX64SwRewritePfx(
						alTail(xs),
						pro,
						alPut(stubLblM, lex, alCons(slbl, built)),
						cmod1,
						alCons([]any{5, cc, slbl}, pfxAcc),
						st1,
					)
				} else {
					lp2 := xaCmodLabel(".Lswp_", cmod1)
					plbl := alHead(lp2)
					cmod2 := alTail(lp2)
					st1 := alCons(nth(5, built), xaRevPrepend(
						nth(4, built),
						alCons([]any{5, nth(2, built), plbl}, xaRevPrepend(nth(1, built), alCons([]any{0, slbl}, stubsAcc))),
					))
					st2 := alCons([]any{7, nth(3, built)}, xaRevPrepend(nth(6, built), xaRevPrepend(pro, alCons([]any{0, plbl}, st1))))
					return xaBeX64SwRewritePfx(alTail(xs), pro, stubLblM, cmod2, alCons([]any{5, cc, slbl}, pfxAcc), st2)
				}
			}
		} else {
			return xaBeX64SwRewritePfx(alTail(xs), pro, stubLblM, cmod, alCons(ins, pfxAcc), stubsAcc)
		}
	}
}

// Early-exit prologue shrink-wrapping: hoist straight-line pure entry checks and direct or 1-hop split early-exit
// branches above `push rbp` (sinking entry-param spills and `mov cs, caller` copies into the prologue) so fast-exit
// paths execute frameless with zero stack operations.
func xaBeX64ShrinkWrap(ir any, fr any, fnLbl any, noguardP any, cmod any) any {
	if ((ir == nil) ||
		alTruthy(xaBeX64FrFramelessP(fr)) ||
		(!(xaBeX64FrProfFid(fr) == nil)) ||
		(xaBeX64FrAllocaBase(fr) < 0) ||
		alTruthy(xaCmodSandboxP(cmod))) {
		return alCons(ir, cmod)
	} else {
		sp := xaBeX64SwSplitPro(ir, 0, nil, nil, 0, 0)
		if (sp == nil) {
			return alCons(ir, cmod)
		} else {
			prePro := nth(0, sp)
			pro := nth(1, sp)
			rest := nth(2, sp)
			spillM := nth(3, sp)
			forbidWm := (61496 | spillM)
			candM := xaBeX64SwPrefixCands(rest, map[any]any{}, forbidWm, 0, nil)
			if (candM == nil) {
				return alCons(ir, cmod)
			} else {
				allowEt := alAnd(
					noguardP,
					func() any {
						return (stringp(fnLbl) &&
							(alLen(fnLbl) >= 3) &&
							(alAt(fnLbl, 0) == 114) &&
							(alAt(fnLbl, 1) == 116) &&
							(alAt(fnLbl, 2) == 95))
					},
				)
				allowSplit := (xaListLen(pro) <= 16)
				cleanExits := xaBeX64SwCollectExits(rest, rest, candM, allowEt, allowSplit, map[any]any{})
				if (alLen(cleanExits) == 0) {
					return alCons(ir, cmod)
				} else {
					cut := xaBeX64SwScanPrefix(rest, cleanExits, map[any]any{}, nil, forbidWm, 0, allowEt, nil, nil)
					if (cut == nil) {
						return alCons(ir, cmod)
					} else {
						rw := xaBeX64SwRewritePfx(reverse(nth(0, cut)), pro, map[any]any{}, cmod, nil, nil)
						pfxRw := nth(0, rw)
						stubs := nth(1, rw)
						cmod1 := nth(2, rw)
						sunkMovs := nth(2, cut)
						rem := nth(1, cut)
						bodyTail := func() any { if (stubs == nil) { return rem }; return xaAppendFast(rem, stubs) }()
						proTail := func() any { if (sunkMovs == nil) { return bodyTail }; return xaAppendFast(sunkMovs, bodyTail) }()
						ir1 := xaAppendFast(prePro, xaAppendFast(pfxRw, xaAppendFast(pro, proTail)))
						return alCons(ir1, cmod1)
					}
				}
			}
		}
	}
}

// Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list with optional `sv-m`.
func xaBeX64EmitFnBodySv(airLFn any, raRes any, locMap any, vmap any, fr any, fnLblMap any, dataMap any, fnLbl any, entryAliases any, noguardP any, blkLblMap any, bmap any, useCntM any, bjoinM any, emitOrd any, target any, cloSelfVids any, cmod1 any, svM any) any {
	blks := xaAirFnBlocks(airLFn)
	fscanFl := func() any { if (alLen(fr) > 26) { return alAt(fr, 26) }; return nil }()
	hasSw := func() any { if (fscanFl == nil) { return alHead(xaBeX64FnHasJtblOrFpP(blks, 0, xaAirVNblks(blks), nil, nil)) }; return (!((fscanFl & 8) == 0)) }()
	hasFpGet := func() any { if (fscanFl == nil) { return alTail(xaBeX64FnHasJtblOrFpP(blks, 0, xaAirVNblks(blks), nil, nil)) }; return (!((fscanFl & 4) == 0)) }()
	jblRes := func() any {
		if alTruthy(hasSw) {
			return xaBeX64AllocJtblBlkLbls(
				airLFn,
				emitOrd,
				bmap,
				bjoinM,
				[]any{
					fnLblMap,
					dataMap,
					locMap,
					vmap,
					fr,
					raRes,
					blkLblMap,
					bmap,
					useCntM,
					bjoinM,
					nil,
					nil,
					nil,
				},
				cmod1,
			)
		} else {
			return alCons(nil, cmod1)
		}
	}()
	jtblBlkM := alHead(jblRes)
	cmod2 := alTail(jblRes)
	layout := xaAirOptLoopLayout(emitOrd, blks, bmap, nil, nil)
	ctx := []any{
		fnLblMap,
		dataMap,
		locMap,
		vmap,
		fr,
		raRes,
		blkLblMap,
		bmap,
		useCntM,
		bjoinM,
		alTail(layout),
		xaBeX64SavePlanMap(xaAirRaResSavePlan(raRes), map[any]any{}),
		jtblBlkM,
	}
	st0 := []any{nil, nil, cmod2}
	st1 := xaBeX64EmitPrologueOpts(fnLbl, entryAliases, noguardP, fr, st0)
	st2 := xaBeX64EmitEntryParams(airLFn, raRes, locMap, vmap, fr, target, cloSelfVids, st1)
	st3 := xaBeX64LowerBlksLoop(alHead(layout), airLFn, ctx, st2)
	irRaw := xaAppendFast(reverse(nth(0, st3)), reverse(nth(1, st3)))
	coldFirst := xaBeX64GcdLast(nth(1, st3))
	callArM := func() any { if ((func() any { if (fscanFl == nil) { return 17 }; return fscanFl }() & 17) == 0) { return nil }; return xaBeX64CollectFnArities(blks, 0, xaAirVNblks(blks), fnLblMap, map[any]any{}) }()
	irPeep := xaBeX64PeepholeSv(irRaw, fr, hasSw, hasFpGet, cmod1, nth(2, st3), coldFirst, callArM, svM)
	irRcs := xaBeX64RemapCalleeSaved(irPeep, fr, cloSelfVids, hasFpGet, callArM)
	irGcd := xaBeX64Gcd(xaBeX64TrimFrame(irRcs, fr), fr, cmod1, nth(2, st3), coldFirst)
	return xaBeX64ShrinkWrap(irGcd, fr, fnLbl, noguardP, nth(2, st3))
}

// Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list.
func xaBeX64EmitFnBodyEx(airLFn any, raRes any, locMap any, vmap any, fr any, fnLblMap any, dataMap any, fnLbl any, entryAliases any, noguardP any, blkLblMap any, bmap any, useCntM any, bjoinM any, emitOrd any, target any, cloSelfVids any, cmod1 any) any {
	return xaBeX64EmitFnBodySv(
		airLFn,
		raRes,
		locMap,
		vmap,
		fr,
		fnLblMap,
		dataMap,
		fnLbl,
		entryAliases,
		noguardP,
		blkLblMap,
		bmap,
		useCntM,
		bjoinM,
		emitOrd,
		target,
		cloSelfVids,
		cmod1,
		nil,
	)
}

// Split a counted frame's IR at the end of its prologue: entry labels, optional stack guard, push rbp,
// mov rbp, rsp, push-i N-TOT, the saved-root pushes ROOTS, exactly N-TOT - |ROOTS| nil pushes, then an optional
// sub rsp. Returns (reversed-prefix-with-push-i-of-|ROOTS| raw-sub rest), or nil for any other shape.
func xaBeX64GcdSplit(xs any, nTot any, roots any, k any, phase any, acc any) any {
	if (xs == nil) {
		return nil
	} else {
		ins := alHead(xs)
		__xar_case_k := phase
		switch __xar_case_k {
		case 0:
			if (alHead(ins) == 0) {
				return xaBeX64GcdSplit(alTail(xs), nTot, roots, k, 0, alCons(ins, acc))
			} else if alEqual(ins, []any{70, 11, 504}) {
				return xaBeX64GcdSplit(alTail(xs), nTot, roots, k, 0, alCons(ins, acc))
			} else if alEqual(ins, []any{22, 4, 11}) {
				return xaBeX64GcdSplit(alTail(xs), nTot, roots, k, 0, alCons(ins, acc))
			} else if alEqual(ins, []any{5, "be", "rt_sb_stack_err"}) {
				return xaBeX64GcdSplit(alTail(xs), nTot, roots, k, 0, alCons(ins, acc))
			} else if alEqual(ins, []any{18, 5}) {
				return xaBeX64GcdSplit(alTail(xs), nTot, roots, k, 1, alCons(ins, acc))
			} else {
				return nil
			}
		case 1:
			if alEqual(ins, []any{1, 5, 4}) {
				return xaBeX64GcdSplit(alTail(xs), nTot, roots, k, 2, alCons(ins, acc))
			} else {
				return nil
			}
		case 2:
			if alEqual(ins, []any{20, nTot}) {
				return xaBeX64GcdSplit(alTail(xs), nTot, roots, k, 3, alCons([]any{20, k}, acc))
			} else {
				return nil
			}
		case 3:
			if (!(roots == nil)) {
				if alEqual(ins, []any{18, xaBeX64GprId(alHead(roots))}) {
					return xaBeX64GcdSplit(alTail(xs), nTot, alTail(roots), k, 3, alCons(ins, acc))
				} else {
					return nil
				}
			} else {
				return xaBeX64GcdSkipNils(xs, alWrap((nTot - k)), acc)
			}
		default:
			return nil
		}
	}
}

// Drop exactly n nil pushes (push-i 7) and an optional following sub rsp (see xa-be-x64-gcd-split).
func xaBeX64GcdSkipNils(xs any, n any, acc any) any {
	if (n > 0) {
		if ((!(xs == nil)) && alEqual(alHead(xs), []any{20, 7})) {
			return xaBeX64GcdSkipNils(alTail(xs), alWrap((n - 1)), acc)
		} else {
			return nil
		}
	} else if ((!(xs == nil)) &&
		(alHead(alHead(xs)) == 12) &&
		alEqual(nth(1, alHead(xs)), 4) &&
		numberp(nth(2, alHead(xs)))) {
		return []any{acc, nth(2, alHead(xs)), alTail(xs)}
	} else {
		return []any{acc, 0, xs}
	}
}

// True when `lbl` is a machine-checked fatal runtime trap emitted by `xa-be-x64-emit-trap-call*` or fuel tick
// that never returns to the instruction after `call` (so the trailing `pause` is an unreachable exit for `xa-gcd-run`).
func xaBeX64GcdNoreturnLblP(lbl any) any {
	return (stringp(lbl) &&
		(((alLen(lbl) > 7) && alEqual(alSub(lbl, 0, 7), "rt_err_")) ||
			alEqual(lbl, "rt_prim_oob") ||
			alEqual(lbl, "rt_prim_oob_val") ||
			alEqual(lbl, "rt_div_zero") ||
			alEqual(lbl, "rt_sb_cap_err") ||
			alEqual(lbl, "rt_sb_stack_err") ||
			alEqual(lbl, "rt_sandbox_fuel_err") ||
			alEqual(lbl, "rt_gc_oom") ||
			alEqual(lbl, "rt_fatal_str")))
}

// Produce a 1-to-1 same-index shadow instruction list for `xa-gcd-run` where any `(75)` (`pause`) immediately after
// a fatal trap call becomes `(46 0)` (an unreachable exit event in `xa-gcd-fwd`), preventing GC-slot liveness from
// bleeding backward from unrelated cold blocks through `pause` to function entry.
func xaBeX64GcdMarkTraps(xs any, prevTrapP any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (alTruthy(prevTrapP) && (op == 75)) {
			return xaBeX64GcdMarkTraps(alTail(xs), nil, alCons([]any{46, 0}, acc))
		} else {
			return xaBeX64GcdMarkTraps(
				alTail(xs),
				alAnd((op == 9), func() any { return xaBeX64GcdNoreturnLblP(nth(1, ins)) }),
				alCons(ins, acc),
			)
		}
	}
}

// Running GC slot counts for a counted -O2 frame (see xa-gcd-run): the prologue pushes the saved-root count instead
// of n-tot and reserves the remaining GC slots without nil-filling them; count stores and nil fills precede the
// safepoints that need them. Returns IR unchanged when the prologue has another shape or the pass declines.
func xaBeX64Gcd(ir any, fr any, cmodIn any, cmodOut any, coldFirst any) any {
	if ((!alTruthy(xaBeX64FrCountedP(fr))) ||
		alTruthy(xaBeX64FrFramelessP(fr)) ||
		(!alTruthy(xaCmodO2P(cmodOut)))) {
		return ir
	} else {
		nTot := xaBeX64FrNTot(fr)
		roots := xaBeX64FrSavedRoots(fr)
		k := xaListLen(roots)
		sp := func() any { if (k < nTot) { return xaBeX64GcdSplit(ir, nTot, roots, k, 0, nil) }; return nil }()
		bodyGcd := func() any { if (sp == nil) { return nil }; return xaBeX64GcdMarkTraps(nth(2, sp), nil, nil) }()
		dyn := func() any {
			if (sp == nil) {
				return nil
			} else {
				return xaGcdRun(
					[]any{bodyGcd},
					nTot,
					k,
					xaCmodXcmdata(cmodOut),
					xaCmodXcmdata(cmodIn),
					map[any]any{},
					xaBeX64GcdColdIdx(nth(2, sp), coldFirst, 0),
				)
			}
		}()
		if (dyn == nil) {
			return ir
		} else {
			sub := alWrap((alWrap((8 * alWrap((nTot - k)))) + nth(1, sp)))
			pre := xaBeX64GcdSetCount(nth(0, sp), k, nth(2, dyn), nil)
			acc := func() any { if (sub > 0) { return alCons([]any{12, 4, sub}, pre) }; return pre }()
			return reverse(xaGcdRewrite(nth(2, sp), nil, 0, nth(1, dyn), xaGcdEmitFills(alHead(dyn), 0, acc)))
		}
	}
}

// Last element of a list (the first instruction of a reversed cold-code accumulator), or nil.
func xaBeX64GcdLast(xs any) any {
	if (xs == nil) {
		return nil
	} else if (alTail(xs) == nil) {
		return alHead(xs)
	} else {
		return xaBeX64GcdLast(alTail(xs))
	}
}

// Index in XS of the label instruction COLD-FIRST that starts the out-of-line cold code (xa-gcd-run treats safepoints
// from there on as slow paths), or a huge index when it is absent or not a label.
func xaBeX64GcdColdIdx(xs any, coldFirst any, i any) any {
	if ((xs == nil) || (!pairp(coldFirst)) || (!(alEq(alHead(coldFirst), 0)))) {
		return 1073741824
	} else if (alEq(alHead(alHead(xs)), 0) && alEqual(alHead(xs), coldFirst)) {
		return i
	} else {
		return xaBeX64GcdColdIdx(alTail(xs), coldFirst, alWrap((i + 1)))
	}
}

// Replace the prologue header push-i of the split prefix (a reversed list holding exactly one (20 k)) by the count
// xa-gcd-run chose (k in running mode, the largest needed count in static mode).
func xaBeX64GcdSetCount(xs any, k any, c any, acc any) any {
	if (k == c) {
		return xs
	} else if (xs == nil) {
		return reverse(acc)
	} else if alEqual(alHead(xs), []any{20, k}) {
		return xaRevPrepend(acc, alCons([]any{20, c}, alTail(xs)))
	} else {
		return xaBeX64GcdSetCount(alTail(xs), k, c, alCons(alHead(xs), acc))
	}
}

// Emit a function body via `xa-be-x64-emit-fn-body-ex` with boolean-join jump threading disabled.
func xaBeX64EmitFnBody(airLFn any, raRes any, locMap any, vmap any, fr any, fnLblMap any, dataMap any, fnLbl any, entryAliases any, noguardP any, blkLblMap any, bmap any, useCntM any, emitOrd any, target any, cloSelfVids any, cmod1 any) any {
	return xaBeX64EmitFnBodyEx(
		airLFn,
		raRes,
		locMap,
		vmap,
		fr,
		fnLblMap,
		dataMap,
		fnLbl,
		entryAliases,
		noguardP,
		blkLblMap,
		bmap,
		useCntM,
		nil,
		emitOrd,
		target,
		cloSelfVids,
		cmod1,
	)
}

// Scan one AIR-L function's block terminators for single-value return eligibility, returning `(cons ok-p tail-dep-lbls)`.
func xaBeX64SvScanBlks(blks any, i any, n any, fnLblMap any, deps any) any {
	if (i >= n) {
		return alCons(true, deps)
	} else {
		blk := xaAirVBlkAt(blks, i)
		tm := xaAirBlkTerm(blk)
		if (tm == nil) {
			return xaBeX64SvScanBlks(blks, alWrap((i + 1)), n, fnLblMap, deps)
		} else {
			top0 := xaAirTermOp(tm)
			top := func() any {
				if stringp(top0) {
					return top0
				} else if symbolp(top0) {
					return symbolToString(top0)
				} else {
					return alStr(top0)
				}
			}()
			targs := xaAirTermArgs(tm)
			if alEqual(top, "ret") {
				if (xaListLen(targs) > 1) {
					return alCons(nil, nil)
				} else {
					return xaBeX64SvScanBlks(blks, alWrap((i + 1)), n, fnLblMap, deps)
				}
			} else if (alEqual(top, "tailcall") || alEqual(top, "tailcall.u")) {
				flbl := xaBeX64FnLbl(xaAirVCalleeName(targs), fnLblMap)
				return xaBeX64SvScanBlks(blks, alWrap((i + 1)), n, fnLblMap, alCons(flbl, deps))
			} else if alEqual(top, "tailcall.rt") {
				rnm := xaAirVCalleeName(targs)
				if alTruthy(xaBeX64PeepRtSvP(rnm)) {
					return xaBeX64SvScanBlks(blks, alWrap((i + 1)), n, fnLblMap, deps)
				} else {
					return alCons(nil, nil)
				}
			} else if (alEqual(top, "tailcall.clo") || alEqual(top, "h.catch-ret")) {
				return alCons(nil, nil)
			} else {
				return xaBeX64SvScanBlks(blks, alWrap((i + 1)), n, fnLblMap, deps)
			}
		}
	}
}

// Initial optimistic scan over `funcs`, returning `(cons sv-map dep-alist)` for greatest-fixpoint single-value pruning.
func xaBeX64SvInitLoop(funcs any, fnLblMap any, svM any, deps any) any {
	if (funcs == nil) {
		return alCons(svM, deps)
	} else {
		fn := alHead(funcs)
		blks := xaAirFnBlocks(fn)
		flbl := xaBeX64FnLbl(xaAirFnName(fn), fnLblMap)
		sr := xaBeX64SvScanBlks(blks, 0, xaAirVNblks(blks), fnLblMap, nil)
		if alTruthy(alHead(sr)) {
			return xaBeX64SvInitLoop(
				alTail(funcs),
				fnLblMap,
				alPut(svM, flbl, true),
				func() any { if (alTail(sr) == nil) { return deps }; return alCons(alCons(flbl, alTail(sr)), deps) }(),
			)
		} else {
			return xaBeX64SvInitLoop(alTail(funcs), fnLblMap, svM, deps)
		}
	}
}

// Check whether every tailcall dependency label in `ds` remains present in `sv-m`.
func xaBeX64SvDepsOkP(ds any, svM any) any {
	if (ds == nil) {
		return true
	} else if (!(alHas(svM, alHead(ds)))) {
		return nil
	} else {
		return xaBeX64SvDepsOkP(alTail(ds), svM)
	}
}

// One pruning pass of greatest-fixpoint single-value analysis over `deps`, returning `(list sv-m1 next-deps changed-p)`.
func xaBeX64SvPrunePass(deps any, svM any, keep any, chg any) any {
	if (deps == nil) {
		return []any{svM, keep, chg}
	} else {
		ent := alHead(deps)
		flbl := alHead(ent)
		if (!(alHas(svM, flbl))) {
			return xaBeX64SvPrunePass(alTail(deps), svM, keep, chg)
		} else if alTruthy(xaBeX64SvDepsOkP(alTail(ent), svM)) {
			return xaBeX64SvPrunePass(alTail(deps), svM, alCons(ent, keep), chg)
		} else {
			return xaBeX64SvPrunePass(alTail(deps), alDel(svM, flbl), keep, true)
		}
	}
}

// Iterate single-value tailcall pruning to a fixed point.
func xaBeX64SvFixpoint(deps any, svM any) any {
	pr := xaBeX64SvPrunePass(deps, svM, nil, nil)
	if alTruthy(nth(2, pr)) {
		return xaBeX64SvFixpoint(nth(1, pr), nth(0, pr))
	} else {
		return nth(0, pr)
	}
}

// Compute the exact set of module function labels guaranteed to return with `gs:[224] == 0`.
func xaBeX64ComputeSvLbls(funcs any, fnLblMap any) any {
	ir := xaBeX64SvInitLoop(funcs, fnLblMap, map[any]any{}, nil)
	if (alTail(ir) == nil) {
		return alHead(ir)
	} else {
		return xaBeX64SvFixpoint(alTail(ir), alHead(ir))
	}
}

// Compile one AIR-L function to x86-64 IR with optional module-wide single-value map `sv-m`.
func xaBeX64CompileFnWithTgtSv(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, svM any) any {
	wideSite := xaBeX64WideAbiSite(airLFn)
	if (wideSite == nil) {
		return xaBeX64CompileFnRaSv(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, target, svM)
	} else {
		return xaAirErr(alCat("x64 SIMD: 256-bit vector crosses a function boundary as ", alCat(wideSite, alCat(" in ", alStr(xaAirFnName(airLFn))))))
	}
}

// Compile one AIR-L function to x86-64 IR, returning an error value (fail closed) when a 256-bit vector would cross
// a function boundary, which the SysV lowering cannot carry; otherwise `xa-be-x64-compile-fn-ra` does the work.
func xaBeX64CompileFnWithTgt(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any) any {
	return xaBeX64CompileFnWithTgtSv(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, target, nil)
}

// Lower one ABI-checked AIR-L function with optional module-wide single-value map `sv-m`.
func xaBeX64CompileFnRaSv(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, svM any) any {
	mirRes := xaBeX64BuildMir(airLFn, target)
	mfn := nth(0, mirRes)
	vmap := nth(1, mirRes)
	vrepM := nth(2, mirRes)
	bmap := nth(3, mirRes)
	cloSelfVids := nth(4, mirRes)
	raRes := func() any { if alTruthy(fastRaP) { return xaAirRaAllocateFastOpts(mfn, target, checkP) }; return xaAirRaAllocateOpts(mfn, target, checkP) }()
	raChk := func() any { if alTruthy(checkP) { return xaAirRaCheckResult(mfn, target, raRes) }; return []any{true, nil} }()
	if (nth(0, raChk) == nil) {
		return xaAirErr(alCat("Post-RA check failed in ", alCat(xaAirFnName(airLFn), alCat(": ", xaBeX64JoinErrs(nth(1, raChk))))))
	} else {
		fname := xaAirFnName(airLFn)
		fnLbl := xaBeX64FnLbl(fname, fnLblMap)
		fattrs := xaAirFnAttrs(airLFn)
		noguardP := xaAirVHasAttrP(fattrs, "noguard")
		entryAliases := xaBeX64FnEntryAliases(fattrs, nil)
		blks := xaAirFnBlocks(airLFn)
		nblks := xaAirVNblks(blks)
		blRes := xaBeX64AllocBlkLbls(0, nblks, map[any]any{}, cmod)
		blkLblMap := alHead(blRes)
		cmod1 := alTail(blRes)
		locMap := xaAirRaResLocMap(raRes)
		useCntM := xaBeX64CountFnUsesBlks(blks, 0, nblks, map[any]any{})
		bjoinM := xaBeX64BuildBoolJoins(blks, 0, nblks, useCntM, map[any]any{})
		emitOrd := xaBeX64PartitionColdOrderEx(xaAirRaResOrder(raRes), blks, bjoinM, nil, nil)
		fr0 := xaBeX64BuildFrameOpts(airLFn, mfn, raRes, vrepM, alSym("try-frameless"))
		res0 := xaBeX64EmitFnBodySv(
			airLFn,
			raRes,
			locMap,
			vmap,
			fr0,
			fnLblMap,
			dataMap,
			fnLbl,
			entryAliases,
			noguardP,
			blkLblMap,
			bmap,
			useCntM,
			bjoinM,
			emitOrd,
			target,
			cloSelfVids,
			cmod1,
			svM,
		)
		needRetry := alAnd(xaBeX64FrFramelessP(fr0), func() any { return xaBeX64IrUsesNegRbpP(alHead(res0)) })
		fr := func() any { if alTruthy(needRetry) { return xaBeX64BuildFrameOpts(airLFn, mfn, raRes, vrepM, alSym("force-frame")) }; return fr0 }()
		res1 := func() any {
			if alTruthy(needRetry) {
				return xaBeX64EmitFnBodySv(
					airLFn,
					raRes,
					locMap,
					vmap,
					fr,
					fnLblMap,
					dataMap,
					fnLbl,
					entryAliases,
					noguardP,
					blkLblMap,
					bmap,
					useCntM,
					bjoinM,
					emitOrd,
					target,
					cloSelfVids,
					cmod1,
					svM,
				)
			} else {
				return res0
			}
		}()
		irList := alHead(res1)
		newCmod := alTail(res1)
		nVregs := alLen(xaAirRaMfnVregs(mfn))
		nGcSlots := xaBeX64FrNTot(fr)
		totBytes := xaBeX64FrTotBytes(fr)
		pushi0 := xaBeX64IrFirstPushi(irList)
		nGcMin := func() any { if (numberp(pushi0) && (pushi0 < nGcSlots) && alTruthy(xaCmodO2P(cmod1))) { return xaListLen(xaBeX64FrSavedRoots(fr)) }; return nGcSlots }()
		chk := func() any { if alTruthy(checkP) { return xaBeX64CheckIrOpts(irList, xaBeX64FrCountedP(fr), nGcMin, noguardP) }; return alCons(true, nil) }()
		if (alHead(chk) == nil) {
			return xaAirErr(alCat("Post-emission IR check failed in ", alCat(fname, alCat(": ", xaBeX64JoinErrs(alTail(chk))))))
		} else {
			return xaAirOk([]any{irList, newCmod, []any{nVregs, nGcSlots, totBytes, xaAirRaResMode(raRes)}})
		}
	}
}

// Lower one ABI-checked AIR-L function: MIR build, full or fast RA, optional post-RA check, optimistic frameless
// emission with automatic framed retry on negative-rbp access, and IR check.
func xaBeX64CompileFnRa(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any) any {
	return xaBeX64CompileFnRaSv(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, target, nil)
}

// Compile one AIR-L function to x86-64 IR using the default x86-64 RA target descriptor and caller-chosen check flags.
func xaBeX64CompileFnOpts(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any) any {
	return xaBeX64CompileFnWithTgt(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, xaAirRaTargetX64())
}

// Compile one AIR-L function to x86-64 IR with post-RA and post-emission checks enabled.
func xaBeX64CompileFn(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any) any {
	return xaBeX64CompileFnOpts(airLFn, fnLblMap, dataMap, cmod, fastRaP, true)
}

// Build a lookup map from AIR module `(data name kind payload)` entries for constant lowering.
func xaBeX64BuildDataMapLoop(entries any, dm any) any {
	if (entries == nil) {
		return dm
	} else {
		d := alHead(entries)
		return xaBeX64BuildDataMapLoop(
			alTail(entries),
			alPut(dm, alStr(nth(0, d)), []any{alStr(nth(1, d)), nth(2, d)}),
		)
	}
}

// Compile every function in an AIR-L module sequentially using a hoisted target descriptor and optional `sv-m`.
func xaBeX64CompileModLoopTgtSv(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, svM any, acc any) any {
	if (funcs == nil) {
		return xaAirOk([]any{reverse(acc), cmod})
	} else {
		res := xaBeX64CompileFnWithTgtSv(alHead(funcs), fnLblMap, dataMap, cmod, fastRaP, checkP, target, svM)
		if alTruthy(xaAirErrP(res)) {
			return res
		} else {
			payload := alTail(res)
			fnIr := nth(0, payload)
			cmod1 := nth(1, payload)
			return xaBeX64CompileModLoopTgtSv(
				alTail(funcs),
				fnLblMap,
				dataMap,
				cmod1,
				fastRaP,
				checkP,
				target,
				svM,
				alCons(fnIr, acc),
			)
		}
	}
}

// Compile every function in an AIR-L module sequentially using a hoisted target descriptor.
func xaBeX64CompileModLoopTgt(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, acc any) any {
	return xaBeX64CompileModLoopTgtSv(funcs, fnLblMap, dataMap, cmod, fastRaP, checkP, target, nil, acc)
}

// Compile every function in an AIR-L module sequentially while threading updated cmod intern tables.
func xaBeX64CompileModLoopOpts(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, acc any) any {
	return xaBeX64CompileModLoopTgtSv(
		funcs,
		fnLblMap,
		dataMap,
		cmod,
		fastRaP,
		checkP,
		xaAirRaTargetX64(),
		xaBeX64ComputeSvLbls(funcs, fnLblMap),
		acc,
	)
}

// Compile a module's function list with post-RA and post-emission checks enabled.
func xaBeX64CompileModLoop(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, acc any) any {
	return xaBeX64CompileModLoopOpts(funcs, fnLblMap, dataMap, cmod, fastRaP, true, acc)
}

// Verify and compile an entire AIR-L module to x86-64 IR lists with explicit privilege and check flags.
func xaBeX64CompileModFullOpts(airLMod any, fnLblMap any, cmod any, fastRaP any, allowPrivP any, verifyP any, checkP any) any {
	vres := func() any { if alTruthy(verifyP) { return xaAirVerifyModOpts(airLMod, allowPrivP) }; return []any{true, nil} }()
	if (nth(0, vres) == nil) {
		return xaAirErr(alCat("AIR module verification failed: ", xaBeX64JoinErrs(nth(1, vres))))
	} else {
		dm := xaBeX64BuildDataMapLoop(xaAirModData(airLMod), map[any]any{})
		return xaBeX64CompileModLoopOpts(xaAirModFuncs(airLMod), fnLblMap, dm, cmod, fastRaP, checkP, nil)
	}
}

// Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission.
func xaBeX64CompileModOpts(airLMod any, fnLblMap any, cmod any, fastRaP any, allowPrivP any) any {
	return xaBeX64CompileModFullOpts(airLMod, fnLblMap, cmod, fastRaP, allowPrivP, true, true)
}

// Public entry point to verify and compile a standard (non-privileged) AIR-L module to x86-64 IR.
func xaBeX64CompileMod(airLMod any, fnLblMap any, cmod any, fastRaP any) any {
	return xaBeX64CompileModOpts(airLMod, fnLblMap, cmod, fastRaP, nil)
}

// Build the external-symbol map (host runtime name -> absolute address) from the `rt_jit_symtab` alist.
func xaBeX64JitExtTbl(symalist any, tbl any) any {
	if (symalist == nil) {
		return tbl
	} else {
		ent := alHead(symalist)
		return xaBeX64JitExtTbl(alTail(symalist), alPut(tbl, alHead(ent), alTail(ent)))
	}
}

// Seed the assembler's global label table with host symbols not shadowed by a unit-local label, so a forward
// reference to a local definition can never be pre-bound to a same-named runtime address.
func xaBeX64JitSeedTbl(symalist any, localLbls any, tbl any) any {
	if (symalist == nil) {
		return tbl
	} else {
		ent := alHead(symalist)
		return xaBeX64JitSeedTbl(
			alTail(symalist),
			localLbls,
			func() any { if alHas(localLbls, alHead(ent)) { return tbl }; return xaLblPut(alHead(ent), alTail(ent), tbl) }(),
		)
	}
}

// Look up an external host symbol address, failing closed on names missing from `rt_jit_symtab`.
func xaBeX64JitLookupExt(sym any, extTbl any) any {
	hit := alGet(extTbl, sym)
	if (hit == nil) {
		panic(alCat("Unknown x86-64 JIT symbol: ", alStr(sym)))
	} else {
		return hit
	}
}

// True iff a rel32/RIP-relative reference from anywhere inside the 32 MiB (+64 KiB) JIT buffer at `jitvbase`
// reaches `addr` without signed 32-bit displacement overflow.
func xaBeX64JitRel32SafeP(addr any, jitvbase any) any {
	return (((addr - (jitvbase + 33619968)) >= -2147483648) && ((addr - jitvbase) <= 2147483647))
}

// Record every string label defined in a normalized IR/data list (numeric labels stay function-local).
func xaBeX64JitCollectLbls(insts any, tbl any) any {
	if (insts == nil) {
		return tbl
	} else {
		ins := alHead(insts)
		if (pairp(ins) && (alHead(ins) == 0) && stringp(nth(1, ins))) {
			return xaBeX64JitCollectLbls(alTail(insts), alPut(tbl, nth(1, ins), true))
		} else {
			return xaBeX64JitCollectLbls(alTail(insts), tbl)
		}
	}
}

// Record the string labels of every normalized function IR in `irs`.
func xaBeX64JitCollectIrsLbls(irs any, tbl any) any {
	if (irs == nil) {
		return tbl
	} else {
		return xaBeX64JitCollectIrsLbls(alTail(irs), xaBeX64JitCollectLbls(alHead(irs), tbl))
	}
}

// Normalize every function IR in `irs` to numeric opcodes, preserving order.
func xaBeX64JitNormIrs(irs any, acc any) any {
	if (irs == nil) {
		return reverse(acc)
	} else {
		return xaBeX64JitNormIrs(alTail(irs), alCons(xaNormInsts(alHead(irs)), acc))
	}
}

// External target of a label operand: a string label not defined by the unit itself, else nil.
func xaBeX64JitExtTarget(lbl any, localLbls any) any {
	if (stringp(lbl) && (!(alHas(localLbls, lbl)))) {
		return lbl
	} else {
		return nil
	}
}

// Clear the hot and cold code accumulators of an xa-cmod. Plain functions stand in for `xa-cmod-upd` here: that
// macro is defined in a later module, which the single-pass Stage-0 VM cannot expand inside this file.
func xaBeX64CmodResetCode(mod any) any {
	return alCons(nil, alCons(nil, alTail(alTail(mod))))
}

// Clear only the hot code accumulator of an xa-cmod, keeping its cold code, id counter, and metadata.
func xaBeX64CmodResetHot(mod any) any {
	return alCons(nil, alTail(mod))
}

// Set the pure flag (metadata slot 20) and `xcmo2` (slot 21) of an xa-cmod, as for sandboxed JIT modules.
func xaBeX64CmodSetPureO2(mod any, o2val any) any {
	return xaCmodWithV(mod, alPut(alPut(alTail(alTail(alTail(mod))), 20, true), 21, o2val))
}

// First veneer id at or after `id` whose `.Ljit_ven_<id>` label collides with no unit-local or external label.
func xaBeX64JitFreeVenId(id any, localLbls any, extTbl any) any {
	vlbl := alCat(".Ljit_ven_", alStr(id))
	if (alHas(localLbls, vlbl) || alHas(extTbl, vlbl)) {
		return xaBeX64JitFreeVenId(alWrap((id + 1)), localLbls, extTbl)
	} else {
		return id
	}
}

// Return (label next-id ven-map ven-rev) for the deduplicated register-free far veneer
// `jmp qword ptr [rip + 2]; ud2; .quad addr` (`FF 25 02 00 00 00 0F 0B` = 796855659068007935 LE + 8-byte addr).
// Preserves every GPR (including r11 live into rt_tail_guard / rt_tail_guard_chk), flags, and stack.
func xaBeX64JitAddVeneer(sym any, jc any, nextId any, venMap any, venRev any) any {
	hit := alGet(venMap, sym)
	if (!(hit == nil)) {
		return []any{hit, nextId, venMap, venRev}
	} else {
		addr := xaBeX64JitLookupExt(sym, nth(1, jc))
		vid := xaBeX64JitFreeVenId(nextId, nth(0, jc), nth(1, jc))
		vlbl := alCat(".Ljit_ven_", alStr(vid))
		venRev2 := alCons([]any{46, addr}, alCons([]any{46, 796855659068007935}, alCons([]any{0, vlbl}, venRev)))
		return []any{vlbl, alWrap((vid + 1)), alPut(venMap, sym, vlbl), venRev2}
	}
}

// Rewrite one branch (`op`/`cc` prefix + external `ext`) as a rel32 form when near, else through a far veneer;
// short rel8 forms are widened since external targets are never within rel8 range.
func xaBeX64JitRwBranch(wop any, cc any, ext any, jc any, nextId any, venMap any, venRev any, acc any) any {
	addr := xaBeX64JitLookupExt(ext, nth(1, jc))
	if alTruthy(xaBeX64JitRel32SafeP(addr, nth(2, jc))) {
		return []any{
			alCons(func() any { if (cc == nil) { return []any{wop, ext} }; return []any{wop, cc, ext} }(), acc),
			nextId,
			venMap,
			venRev,
		}
	} else {
		vr := xaBeX64JitAddVeneer(ext, jc, nextId, venMap, venRev)
		vlbl := nth(0, vr)
		return []any{
			alCons(func() any { if (cc == nil) { return []any{wop, vlbl} }; return []any{wop, cc, vlbl} }(), acc),
			nth(1, vr),
			nth(2, vr),
			nth(3, vr),
		}
	}
}

// Rewrite one normalized instruction against the JIT link context `jc` = (local-lbls ext-tbl jitvbase), returning
// (acc next-id ven-map ven-rev): far `lea-rip`/`mov-rrip` become `movabs` (+ load), far `mov-ripr` stores go
// through r11, and external `quad-label` words become absolute quads.
func xaBeX64JitRwIns(ins any, jc any, nextId any, venMap any, venRev any, acc any) any {
	op := alHead(ins)
	localLbls := nth(0, jc)
	extTbl := nth(1, jc)
	jitvbase := nth(2, jc)
	if ((op == 7) || (op == 8) || (op == 9)) {
		ext := xaBeX64JitExtTarget(nth(1, ins), localLbls)
		if (ext == nil) {
			return []any{alCons(ins, acc), nextId, venMap, venRev}
		} else {
			return xaBeX64JitRwBranch(
				func() any { if (op == 9) { return 9 }; return 7 }(),
				nil,
				ext,
				jc,
				nextId,
				venMap,
				venRev,
				acc,
			)
		}
	} else if ((op == 5) || (op == 6)) {
		ext := xaBeX64JitExtTarget(nth(2, ins), localLbls)
		if (ext == nil) {
			return []any{alCons(ins, acc), nextId, venMap, venRev}
		} else {
			return xaBeX64JitRwBranch(5, nth(1, ins), ext, jc, nextId, venMap, venRev, acc)
		}
	} else if ((op == 15) || (op == 16)) {
		ext := xaBeX64JitExtTarget(nth(2, ins), localLbls)
		if (ext == nil) {
			return []any{alCons(ins, acc), nextId, venMap, venRev}
		} else {
			addr := xaBeX64JitLookupExt(ext, extTbl)
			reg := nth(1, ins)
			if alTruthy(xaBeX64JitRel32SafeP(addr, jitvbase)) {
				return []any{alCons(ins, acc), nextId, venMap, venRev}
			} else if (op == 15) {
				return []any{alCons([]any{4, reg, addr}, acc), nextId, venMap, venRev}
			} else {
				return []any{alCons([]any{2, reg, reg, 0}, alCons([]any{4, reg, addr}, acc)), nextId, venMap, venRev}
			}
		}
	} else if (op == 17) {
		ext := xaBeX64JitExtTarget(nth(1, ins), localLbls)
		if (ext == nil) {
			return []any{alCons(ins, acc), nextId, venMap, venRev}
		} else {
			addr := xaBeX64JitLookupExt(ext, extTbl)
			reg := nth(2, ins)
			if alTruthy(xaBeX64JitRel32SafeP(addr, jitvbase)) {
				return []any{alCons(ins, acc), nextId, venMap, venRev}
			} else if (reg == 11) {
				panic("x86-64 JIT far mov-ripr from r11 unsupported")
			} else {
				return []any{alCons([]any{3, 11, 0, reg}, alCons([]any{4, 11, addr}, acc)), nextId, venMap, venRev}
			}
		}
	} else if (op == 47) {
		ext := xaBeX64JitExtTarget(nth(1, ins), localLbls)
		if (ext == nil) {
			return []any{alCons(ins, acc), nextId, venMap, venRev}
		} else {
			return []any{alCons([]any{46, xaBeX64JitLookupExt(ext, extTbl)}, acc), nextId, venMap, venRev}
		}
	} else {
		return []any{alCons(ins, acc), nextId, venMap, venRev}
	}
}

// Rewrite normalized function IR, threading veneer state only for opcodes with possible external references.
func xaBeX64JitRwLoop(insts any, jc any, nextId any, venMap any, venRev any, acc any) any {
	if (insts == nil) {
		return []any{reverse(acc), nextId, venMap, venRev}
	} else {
		ins := alHead(insts)
		__xar_case_k := alHead(ins)
		switch __xar_case_k {
		case 5, 6, 7, 8, 9, 15, 16, 17, 47:
			r := xaBeX64JitRwIns(ins, jc, nextId, venMap, venRev, acc)
			return xaBeX64JitRwLoop(alTail(insts), jc, nth(1, r), nth(2, r), nth(3, r), nth(0, r))
		default:
			return xaBeX64JitRwLoop(alTail(insts), jc, nextId, venMap, venRev, alCons(ins, acc))
		}
	}
}

// Resolve external `quad-label` words in JIT data to absolute host addresses (all data references are absolute).
func xaBeX64JitRewriteData(dforms any, localLbls any, extTbl any, acc any) any {
	if (dforms == nil) {
		return reverse(acc)
	} else {
		ins := alHead(dforms)
		ext := func() any { if (alHead(ins) == 47) { return xaBeX64JitExtTarget(nth(1, ins), localLbls) }; return nil }()
		return xaBeX64JitRewriteData(
			alTail(dforms),
			localLbls,
			extTbl,
			alCons(func() any { if (ext == nil) { return ins }; return []any{46, xaBeX64JitLookupExt(ext, extTbl)} }(), acc),
		)
	}
}

// Rewrite and stream each function IR into `sst` (per-function numeric label scopes), threading veneer state;
// returns (sst next-id ven-map ven-rev).
func xaBeX64JitStreamIrs(irs any, jc any, nextId any, venMap any, venRev any, sst any) any {
	if (irs == nil) {
		return []any{sst, nextId, venMap, venRev}
	} else {
		rw := xaBeX64JitRwLoop(alHead(irs), jc, nextId, venMap, venRev, nil)
		return xaBeX64JitStreamIrs(
			alTail(irs),
			jc,
			nth(1, rw),
			nth(2, rw),
			nth(3, rw),
			xaStreamAddFnIr(nth(0, rw), nth(2, jc), sst),
		)
	}
}

// Link user, init, and top-level IR plus data into a W^X JIT package at `jitvbase`: user functions precede
// `xa_init_program` (the backtrace symbolization bound), top-level code and far veneers follow it.
func xaBeX64EmitJit(uIrs any, initIr any, topIrs any, udata any, symalist any, jitvbase any) any {
	uN := xaBeX64JitNormIrs(uIrs, nil)
	initN := xaNormInsts(initIr)
	topN := xaBeX64JitNormIrs(topIrs, nil)
	udataN := xaNormInsts(udata)
	localLbls := func() any {
		__th_1 := map[any]any{}
		__th_2 := xaBeX64JitCollectIrsLbls(uN, __th_1)
		__th_3 := xaBeX64JitCollectLbls(initN, __th_2)
		__th_4 := xaBeX64JitCollectIrsLbls(topN, __th_3)
		return xaBeX64JitCollectLbls(udataN, __th_4)
	}()
	extTbl := xaBeX64JitExtTbl(symalist, map[any]any{})
	jc := []any{localLbls, extTbl, jitvbase}
	sst0 := xaStreamNew(0, xaBeX64JitSeedTbl(symalist, localLbls, nil))
	r1 := xaBeX64JitStreamIrs(uN, jc, 0, map[any]any{}, nil, sst0)
	r2 := xaBeX64JitStreamIrs([]any{initN}, jc, nth(1, r1), nth(2, r1), nth(3, r1), nth(0, r1))
	r3 := xaBeX64JitStreamIrs(topN, jc, nth(1, r2), nth(2, r2), nth(3, r2), nth(0, r2))
	venRev := nth(3, r3)
	sst4 := func() any { if (venRev == nil) { return nth(0, r3) }; return xaStreamAddIr(reverse(venRev), jitvbase, nth(0, r3)) }()
	return xaStreamFinishJit(sst4, xaBeX64JitRewriteData(udataN, localLbls, extTbl, nil), jitvbase)
}

// Synthesize the JIT unit's `xa_init_program`: frame-sized gs:[504] stack check, sandbox fuel tick, counted frame,
// symbol/bigint/quote init, then a call to the post-init top-level function (no standalone const freeze or
// sandbox-worker skip: those belong to the host binary); returns (cmod . peepholed-ir).
func xaBeX64JitInitProgramIr(cmod any, topFn any, fnLblMap any) any {
	initregs := []any{3, 14, 15}
	ctx0 := makeXaFnctx("", "", nil, nil, 0, 0, nil, nil, nil, nil, nil, initregs, 0, nil)
	qmod0 := xaBeX64CmodResetCode(cmod)
	rq := xaInitQuotesLoop(reverse(xaCmodXcmquos(qmod0)), ctx0, qmod0)
	qmod1 := alTail(rq)
	quocode := reverse(xaCmodXcmcode(qmod1))
	smod2 := xaBeX64CmodResetHot(qmod1)
	objpfx := xaCmodXcmobjpfx(smod2)
	nslots0 := alWrap((3 + xaFnctxXfcmaxslot(alHead(rq))))
	nslots := func() any { if ((nslots0 & 1) == 0) { return alWrap((nslots0 + 1)) }; return nslots0 }()
	sbP := xaCmodSandboxP(smod2)
	_sbFchk := func() any { if (alTruthy(sbP) && (nslots > 4096)) { return func() any { panic("Sandbox frame size limit exceeded") }() }; return true }()
	b0 := xaAsm(
		nil,
		label("xa_init_program"),
		movRgs(11, 504),
		addRi(
			11,
			alWrap((8 * alWrap((func() any { if (nslots > 4096) { return 4096 }; return nslots }() + 4)))),
		),
		cmpRr(4, 11),
		jcc("be", "rt_sb_stack_err"),
	)
	b1 := func() any { if alTruthy(sbP) { return xaAsm(b0, movRgs(11, 328), subRi(11, 1), movGsr(328, 11), jcc("l", "rt_sandbox_fuel_err")) }; return b0 }()
	b2 := xaRtProWith(nslots, 0, b1)
	b3 := xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, b2)
	b4 := xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, b3)
	b5 := xaRevPrepend(quocode, b4)
	b6 := func() any { if (xaCmodXcmtops(smod2) == nil) { return b5 }; return xaAsm(b5, call(xaBeX64FnLbl(topFn, fnLblMap))) }()
	b7 := xaRtEpiOnto(b6)
	return alCons(smod2, xaPeepholeForMod(reverse(b7), smod2))
}

// Compile AIR-L functions to peepholed x86-64 IR lists (`o2-peep-p`: the AOT O2 peephole used for non-sandbox
// user code, else the module peephole), threading cmod intern tables; returns (irs . cmod).
func xaBeX64JitCompileIrs(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, o2PeepP any, target any, acc any) any {
	if (funcs == nil) {
		return alCons(reverse(acc), cmod)
	} else {
		res := xaBeX64CompileFnWithTgt(alHead(funcs), fnLblMap, dataMap, cmod, fastRaP, checkP, target)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			cmod1 := xaBeX64CmodResetHot(nth(1, payload))
			ir := nth(0, payload)
			opt := func() any { if alTruthy(o2PeepP) { return xaPeepholeO2(ir) }; return xaPeepholeForMod(ir, cmod1) }()
			return xaBeX64JitCompileIrs(
				alTail(funcs),
				fnLblMap,
				dataMap,
				cmod1,
				fastRaP,
				checkP,
				o2PeepP,
				target,
				alCons(opt, acc),
			)
		}
	}
}

// Lower a prepared cmod through AIR (full H/L optimization, or verify-only with fast RA and post-RA checks for
// sandboxes) to x86-64 and link a W^X JIT package; the top-level function and its lifted lambdas are split past
// `xa_init_program` exactly like the AOT layout so top-level quotes and backtraces behave identically.
func xaBeX64CompileJitFromCmod(cmod0 any, symalist any, jitvbase any) any {
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"jit", true, nil})
	hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
	hfuncs0 := xaAirModFuncs(hmod)
	fnLblMap := xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0)
	cmod0b := xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0)
	dataMap := xaAirBuildDataMapLoop(xaAirModData(hmod), map[any]any{})
	sb := (!(xaCmodSandboxP(cmod0b) == nil))
	lmod := func() any { if alTruthy(sb) { return xaAirOptVerifyHmod(true, hmod) }; return xaAirOptCompileHmod(nil, hmod) }()
	target := xaAirRaTargetX64()
	fSp := xaAirSplitTopFn(xaAirModFuncs(lmod), topFn, xaCmodXcmfuns(cmod0b), nil, nil)
	upr := xaBeX64JitCompileIrs(
		alHead(fSp),
		fnLblMap,
		dataMap,
		cmod0b,
		sb,
		sb,
		(!alTruthy(sb)),
		target,
		nil,
	)
	tpr := xaBeX64JitCompileIrs(alTail(fSp), fnLblMap, dataMap, alTail(upr), sb, sb, nil, target, nil)
	ipr := xaBeX64JitInitProgramIr(alTail(tpr), topFn, fnLblMap)
	return xaBeX64EmitJit(
		alHead(upr),
		alTail(ipr),
		alHead(tpr),
		xaBuildUserData(alHead(ipr)),
		symalist,
		jitvbase,
	)
}

// Compile raw Alien forms (user macros, std prelude, scan, shake, fixparam and type inference) into an x86-64
// AIR W^X JIT package linked against the host runtime symbols in `symalist`.
// !caps: (!jit !io !try)
func xaBeX64CompileJit(forms any, symalist any, jitvbase any) any {
	uforms := xaExpandUserMacros(forms)
	mforms := xaPrepFormsWith(uforms, xaFormsUseStdP([]any{uforms}))
	noTc := xaCliNoTypecheckP()
	strictTc := xaCliStrictTypesP()
	mod0a := xaCmodNew()
	mod0 := func() any { if (alTruthy(noTc) || alTruthy(strictTc)) { return xaCmodSetO2(mod0a, []any{nil, nil, nil, xaCflagsWithTc(nil, noTc, strictTc)}) }; return mod0a }()
	mod1 := xaScanTopLoopPre(mforms, mod0)
	mod1s := xaShakeMod(xaCheckUniqueMod(xaCheckFnCapsMod(xaCheckJitExportUniq(mod1), nil)), nil)
	mod1f := xaInferFixparams(mod1s)
	mod1ty := xaInferTypesMod(mod1f)
	return xaBeX64CompileJitFromCmod(mod1ty, symalist, jitvbase)
}

// Hardened sandbox front end (AST shape/cost budget, purity, no defmacro, no std redefinition, static caps) that
// compiles untrusted forms into a fuel-ticked x86-64 AIR W^X JIT package.
// !caps: !io
func xaBeX64CompileJitSandbox(forms0 any, symalist any, jitvbase any, caps any) any {
	forms := xaNormVecLits(forms0)
	_dchk := xaSbxCheckDepth(forms)
	_chk := xaCheckNoInternalOps(forms)
	_pchk := xaCheckPureSyntax(forms)
	_sbok := xaSbValidateAst(forms)
	_nchk := xaModChkNestedModimp(forms)
	mforms := func() any { if alTruthy(xaModHasFormsP(forms)) { return xaExpandModules(forms) }; return forms }()
	_nomac := func() any { if alTruthy(xaUmacHasDefmacroP(mforms)) { return func() any { panic("defmacro is not supported inside xa-jit-sandbox; pre-expand macros first") }() }; return true }()
	expanded := xaExpandMacrosLim(mforms, 20000)
	_dchk2 := xaSbxCheckDepth(expanded)
	_nstd := xaSbCheckNoStdRedef(expanded)
	pforms := xaAppendFast(xaPrepStdForms(expanded), expanded)
	cspec := xaSandboxCapsSpec(caps)
	cf := xaCflagsWithTc([]any{nil, cspec, true}, xaCliNoTypecheckDirectP(), xaCliStrictTypesDirectP())
	mod0a := xaCmodNew()
	mod0 := xaBeX64CmodSetPureO2(mod0a, []any{nil, nil, nil, cf})
	mod1 := xaScanTopLoop(pforms, mod0)
	mod1u := xaCheckUniqueMod(xaCheckFnCapsMod(xaCheckJitExportUniq(mod1), true))
	mod1s := xaShakeMod(mod1u, nil)
	mod1c := xaCheckCapsMod(xaCheckFnCapsMod(mod1s, true))
	mod1f := xaInferFixparams(mod1c)
	mod1ty := xaInferTypesMod(mod1f)
	return xaBeX64CompileJitFromCmod(mod1ty, symalist, jitvbase)
}

// Re-run the post-emission IR checker across every compiled function in a selftest module.
func xaBeX64CheckAllFnsIr(fnIrs any, fns any) any {
	if (fnIrs == nil) {
		return true
	} else {
		f := alHead(fns)
		counted := alAnd((!(xaAirFnAttrs(f) == nil)), func() any { return nil })
		noguardP := xaAirVHasAttrP(xaAirFnAttrs(f), "noguard")
		ir := alHead(fnIrs)
		hasPushI := xaBeX64IrHasPushiP(ir)
		c := xaBeX64CheckIrOpts(ir, hasPushI, 0, noguardP)
		if alTruthy(alHead(c)) {
			return xaBeX64CheckAllFnsIr(alTail(fnIrs), alTail(fns))
		} else {
			return nil
		}
	}
}

// Selftest helper: check whether an IR list emits a counted-frame `push imm` (opcode 20).
func xaBeX64IrHasPushiP(ir any) any {
	if (ir == nil) {
		return nil
	} else if (pairp(alHead(ir)) && (alHead(alHead(ir)) == 20)) {
		return true
	} else {
		return xaBeX64IrHasPushiP(alTail(ir))
	}
}

// Selftest helper: check whether an IR list contains any instruction with the given opcode number.
func xaBeX64IrHasOpP(ir any, op any) any {
	if (ir == nil) {
		return nil
	} else if (pairp(alHead(ir)) && (alHead(alHead(ir)) == op)) {
		return true
	} else {
		return xaBeX64IrHasOpP(alTail(ir), op)
	}
}

// Selftest helper: check whether an IR list contains an instruction matching an exact tuple.
func xaBeX64IrHasExactOpP(ir any, pat any) any {
	if (ir == nil) {
		return nil
	} else if alEqual(alHead(ir), pat) {
		return true
	} else {
		return xaBeX64IrHasExactOpP(alTail(ir), pat)
	}
}

// Selftest helper: return the 0-based index of the first IR instruction matching `pat`, or -1 if absent.
func xaBeX64IrIndexExact(ir any, pat any, idx any) any {
	if (ir == nil) {
		return -1
	} else if alEqual(alHead(ir), pat) {
		return idx
	} else {
		return xaBeX64IrIndexExact(alTail(ir), pat, alWrap((idx + 1)))
	}
}

// Selftest helper: verify that an IR list copies closure-self out of entry register r10 (id 10).
func xaBeX64IrHasR10CopyP(ir any) any {
	if (ir == nil) {
		return nil
	} else if (pairp(alHead(ir)) &&
		alTruthy(func() any {
			ins := alHead(ir)
			return (((alHead(ins) == 1) && (nth(2, ins) == 10)) || ((alHead(ins) == 3) && (nth(3, ins) == 10)))
		}())) {
		return true
	} else {
		return xaBeX64IrHasR10CopyP(alTail(ir))
	}
}

// Selftest helper: check whether an IR list references a given RIP-relative symbol label.
func xaBeX64IrHasLblRefP(ir any, lbl any) any {
	if (ir == nil) {
		return nil
	} else if (pairp(alHead(ir)) &&
		alTruthy(func() any {
			ins := alHead(ir)
			return ((((alHead(ins) == 16) || (alHead(ins) == 15)) && alEqual(nth(2, ins), lbl)) ||
				((alHead(ins) == 17) && alEqual(nth(1, ins), lbl)))
		}())) {
		return true
	} else {
		return xaBeX64IrHasLblRefP(alTail(ir), lbl)
	}
}

// Selftest helper: check whether an IR list defines a given assembly label (opcode 0).
func xaBeX64IrHasLblDefP(ir any, lbl any) any {
	if (ir == nil) {
		return nil
	} else if (pairp(alHead(ir)) && (alHead(alHead(ir)) == 0) && alEqual(nth(1, alHead(ir)), lbl)) {
		return true
	} else {
		return xaBeX64IrHasLblDefP(alTail(ir), lbl)
	}
}

// Selftest helper: check whether an IR list moves from or into a specific GPR id (e.g. hp=r12, hl=r13).
// Selftest helper: check whether an IR list references a specific GPR id in a mov/load/store/lea/alu op.
func xaBeX64IrHasMovRegP(ir any, reg any) any {
	if (ir == nil) {
		return nil
	} else if (pairp(alHead(ir)) &&
		alTruthy(func() any {
			ins := alHead(ir)
			op := alHead(ins)
			return (((op == 1) && ((nth(1, ins) == reg) || (nth(2, ins) == reg))) ||
				((op == 2) && ((nth(1, ins) == reg) || (nth(2, ins) == reg))) ||
				((op == 3) && (nth(3, ins) == reg)) ||
				((op == 14) && (nth(2, ins) == reg)) ||
				((op == 148) && ((nth(2, ins) == reg) || (nth(3, ins) == reg))) ||
				(((op == 23) || (op == 24)) && ((nth(1, ins) == reg) || (nth(2, ins) == reg))))
		}())) {
		return true
	} else {
		return xaBeX64IrHasMovRegP(alTail(ir), reg)
	}
}

// Selftest helper: check whether an IR list reads a specific GPR id as a move/store source.
func xaBeX64IrHasSrcRegP(ir any, reg any) any {
	if (ir == nil) {
		return nil
	} else if (pairp(alHead(ir)) &&
		alTruthy(func() any {
			ins := alHead(ir)
			op := alHead(ins)
			return (((op == 1) && (nth(2, ins) == reg)) || ((op == 3) && (nth(3, ins) == reg)))
		}())) {
		return true
	} else {
		return xaBeX64IrHasSrcRegP(alTail(ir), reg)
	}
}

// Selftest helper: count occurrences of a specific numeric opcode in an IR list.
func xaBeX64IrCountOp(ir any, op any, acc any) any {
	if (ir == nil) {
		return acc
	} else if (pairp(alHead(ir)) && (alHead(alHead(ir)) == op)) {
		return xaBeX64IrCountOp(alTail(ir), op, alWrap((acc + 1)))
	} else {
		return xaBeX64IrCountOp(alTail(ir), op, acc)
	}
}

// Verify tailcall frame-retention and safepoint invariants across fixture functions for x64 or a64.
func xaBeX64TailFrameTestLoop(fns any, target any, a64P any, fastP any) any {
	if (fns == nil) {
		return true
	} else {
		f := alHead(fns)
		name := xaAirFnName(f)
		retains := (alEqual(name, "closure_zero") ||
			alEqual(name, "variadic_zero") ||
			alEqual(name, "variadic_one"))
		counted := alOr(retains, func() any { return alEqual(name, "normal_call") })
		pr := func() any { if alTruthy(a64P) { return xaBeA64BuildMir(f, target) }; return xaBeX64BuildMir(f, target) }()
		mfn := nth(0, pr)
		minsts := xaAirRaMblkMinsts(alVecRef(xaAirRaMfnBlks(mfn), 0))
		flags := xaAirRaMinstFlags(alVecRef(minsts, alWrap((alLen(minsts) - 1))))
		ra := func() any { if alTruthy(fastP) { return xaAirRaAllocateFast(mfn, target) }; return xaAirRaAllocate(mfn, target) }()
		fr := func() any { if alTruthy(a64P) { return xaBeA64BuildFrame(f, mfn, ra, nth(2, pr)) }; return xaBeX64BuildFrame(f, mfn, ra, nth(2, pr)) }()
		frCounted := func() any { if alTruthy(a64P) { return xaBeA64FrCountedP(fr) }; return xaBeX64FrCountedP(fr) }()
		stage := func() any { if alTruthy(a64P) { return xaBeA64FrMaxStage(fr) }; return xaBeX64FrMaxStage(fr) }()
		rawRoots := func() any { if alTruthy(a64P) { return xaBeA64FrSavedRawOffs(fr) }; return xaBeX64FrSavedRawOffs(fr) }()
		if (alEqual((!(xaAirRaMfnHasSafepoint(mfn) == nil)), counted) &&
			alEqual((!(xaAirRaResCountedP(ra) == nil)), counted) &&
			alEqual((!(frCounted == nil)), counted) &&
			alTruthy(func() any { if alTruthy(retains) { return ((flags & 3) == 3) }; return ((flags & 1) == 0) }()) &&
			(stage == func() any { if alEqual(name, "variadic_one") { return 1 }; return 0 }()) &&
			((!alTruthy(counted)) || (rawRoots == nil)) &&
			alTruthy(alHead(xaAirRaCheckResult(mfn, target, ra)))) {
			return xaBeX64TailFrameTestLoop(alTail(fns), target, a64P, fastP)
		} else {
			panic(alCat("tail frame layout mismatch in ", xaAirRaTgtName(target), " ", name))
		}
	}
}

// Selftest helper: dense switch arm text `(k (blk))` for keys lo..hi-1.
func xaBeX64JtblArmsText(k any, hi any, blk any, acc any) any {
	if (k >= hi) {
		return stringJoin(reverse(acc), " ")
	} else {
		return xaBeX64JtblArmsText(
			alWrap((k + 1)),
			hi,
			blk,
			alCons(alCat("(", alCat(alStr(k), alCat(" (", alCat(blk, "))")))), acc),
		)
	}
}

// Selftest helper: true when an IR list compares some register against immediate `imm` (op 10).
func xaBeX64IrHasCmpImmP(ir any, imm any) any {
	if (ir == nil) {
		return nil
	} else if (pairp(alHead(ir)) && (alHead(alHead(ir)) == 10) && alEqual(nth(2, alHead(ir)), imm)) {
		return true
	} else {
		return xaBeX64IrHasCmpImmP(alTail(ir), imm)
	}
}

// Edge-copy adjacency regression: a block param holding its source's register from their shared boundary must not be
// evicted by another interval starting there (it would touch that source in the same register). Compiles the
// triggering program through the checked AIR dump pipeline (post-RA checker on), which raises on an overlap.
// !caps: (!jit !io !try)
func xaBeX64AdjEvictSelftest() any {
	src := "(def opaque (x n) (if (<= n 0) x (opaque x (- n 1))))\n              (def trigger (c a b)\n                (mv-let (p1 p2)\n                  (if c\n                    (let* ((x1 (opaque a 0)) (y1 (opaque b 0))) (values x1 y1))\n                    (let* ((x2 (opaque a 0)) (y2 (opaque b 0))) (values x2 y2)))\n                  (opaque p2 1) (opaque p2 2) (opaque p2 3) (opaque p2 4) (opaque p2 5)\n                  (opaque a 1) (opaque a 2) (opaque a 3) (opaque a 4) (opaque a 5)\n                  (opaque b 1) (opaque b 2) (opaque b 3) (opaque b 4) (opaque b 5)\n                  (opaque a 6) (opaque b 6)\n                  (if (null p1) 1 2)))\n              (print (list (trigger t 10 20) (trigger nil 30 40)))"
	return stringp(xaDumpAirMirSexpCore(xaStdParseLisp(src), nil, nil))
}

// Jump-table bounds regression: a masked switch index elides its bounds check only when the mask also clears the
// result type's sign bit (an i8 `l.and` with mask 128 is sign-extended negative and must keep `cmp idx, span`); an
// i64 index masked below the span drops it. Raises on failure.
func xaBeX64JtblMaskSelftest() any {
	src := stringJoin(
		[]any{
			"(air-module jtbl_mask (func sw_i8 ((a i8)) -> (i64) (block entry ((a i8))",
			"(= (x i8) (l.and a (i 128))) (switch x",
			xaBeX64JtblArmsText(0, 64, "b0", nil),
			"(128 (b1)) (default (bd)))) (block b0 () (ret (i 10))) (block b1 () (ret (i 128)))",
			"(block bd () (ret (i 42)))) (func sw_i64 ((a i64)) -> (i64) (block entry ((a i64))",
			"(= (x i64) (l.and a (i 7))) (switch x",
			xaBeX64JtblArmsText(0, 8, "b0", nil),
			"(default (bd)))) (block b0 () (ret (i 1))) (block bd () (ret (i 2)))))",
		},
		" ",
	)
	pr := xaAirParseStr(src)
	res := func() any { if alTruthy(alHead(pr)) { return xaBeX64CompileMod(alTail(pr), map[any]any{}, xaCmodNew(), nil) }; return xaAirErr("jtbl fixture parse") }()
	irs := func() any { if alTruthy(xaAirErrP(res)) { return nil }; return nth(0, alTail(res)) }()
	if (pairp(irs) &&
		pairp(alTail(irs)) &&
		alTruthy(xaBeX64IrHasOpP(alHead(irs), 60)) &&
		alTruthy(xaBeX64IrHasCmpImmP(alHead(irs), 129)) &&
		alTruthy(xaBeX64IrHasOpP(nth(1, irs), 60)) &&
		(!(alTruthy(xaBeX64IrHasCmpImmP(nth(1, irs), 8))))) {
		return true
	} else {
		panic("x64 selftest: jump-table mask bounds check regression")
	}
}

// Run tailcall frame-layout regression checks under both full and fast RA on x64 or a64.
func xaBeX64TailFrameSelftest(a64P any) any {
	src := "(air-module tail_frame\n             (func closure_zero ((c val)) -> (val)\n               (block entry ((c val)) (tailcall.clo c)))\n             (func variadic_zero () -> (val)\n               (block entry () (tailcall.rt (sym rt_b_vec))))\n             (func variadic_one ((v val)) -> (val)\n               (block entry ((v val)) (tailcall.rt (sym rt_b_vec) v)))\n             (func normal_call () -> (val)\n               (block entry ()\n                 (= (v val) (call.rt (sym rt_b_vec)))\n                 (ret v)))\n             (func fixed_jump ((v val)) -> (val)\n               (block entry ((v val)) (tailcall.rt (sym rt_b_car) v)))\n             (func user_jump () -> (val)\n               (block entry () (tailcall variadic_zero))))"
	parsed := xaAirParseStr(src)
	fns := func() any { if alTruthy(alHead(parsed)) { return xaAirModFuncs(alTail(parsed)) }; return func() any { panic(alCat("tail frame fixture: ", alTail(parsed))) }() }()
	target := func() any { if alTruthy(a64P) { return xaAirRaTargetA64() }; return xaAirRaTargetX64() }()
	return alAnd(
		xaBeX64TailFrameTestLoop(fns, target, a64P, nil),
		func() any {
			return xaBeX64TailFrameTestLoop(fns, target, a64P, true)
		},
	)
}

// Selftest helper: collect the `jl` targets of every contiguous sandbox fuel tick (gs:[328] load, `sub 1`, store, `jl`).
func xaBeX64IrFuelTickTgts(ir any, acc any) any {
	if (ir == nil) {
		return reverse(acc)
	} else if (alEqual(alHead(ir), []any{70, 11, 328}) &&
		alEqual(nth(1, ir), []any{12, 11, 1}) &&
		alEqual(nth(2, ir), []any{71, 328, 11}) &&
		pairp(nth(3, ir)) &&
		(alHead(nth(3, ir)) == 5) &&
		alEqual(nth(1, nth(3, ir)), "l")) {
		return xaBeX64IrFuelTickTgts(alTail(ir), alCons(nth(2, nth(3, ir)), acc))
	} else {
		return xaBeX64IrFuelTickTgts(alTail(ir), acc)
	}
}

// Selftest helper: true iff `ir` defines label `lbl` immediately followed by `call rt_sandbox_fuel_err; pause`.
func xaBeX64IrHasFuelStubP(ir any, lbl any) any {
	if (ir == nil) {
		return nil
	} else if (alEqual(alHead(ir), []any{0, lbl}) &&
		alEqual(nth(1, ir), []any{9, "rt_sandbox_fuel_err"}) &&
		alEqual(nth(2, ir), []any{75})) {
		return true
	} else {
		return xaBeX64IrHasFuelStubP(alTail(ir), lbl)
	}
}

// Selftest helper: every loop-header tick target is a direct `rt_sandbox_fuel_err` (`cold-p` nil) or a local label
// whose cold stub CALLs it (`cold-p` t).
func xaBeX64FuelLoopTgtsOkP(ir any, tgts any, coldP any) any {
	if (tgts == nil) {
		return true
	} else if alTruthy(func() any { if alTruthy(coldP) { return alAnd(numberp(alHead(tgts)), func() any { return xaBeX64IrHasFuelStubP(ir, alHead(tgts)) }) }; return alEqual(alHead(tgts), "rt_sandbox_fuel_err") }()) {
		return xaBeX64FuelLoopTgtsOkP(ir, alTail(tgts), coldP)
	} else {
		return nil
	}
}

// Selftest helper: true iff `ir` carries exactly one direct prologue fuel tick followed by `n-loop` loop-header ticks
// of the expected kind (direct `jl` when frameless, cold CALL stub when framed).
func xaBeX64FuelTicksOkP(ir any, nLoop any, coldP any) any {
	tgts := xaBeX64IrFuelTickTgts(ir, nil)
	return alAnd(
		(xaListLen(tgts) == alWrap((1 + nLoop))),
		func() any {
			return alAnd(
				alEqual(alHead(tgts), "rt_sandbox_fuel_err"),
				func() any {
					return xaBeX64FuelLoopTgtsOkP(ir, alTail(tgts), coldP)
				},
			)
		},
	)
}

// Selftest helper: true iff `ir` references the sandbox fuel trap anywhere (it must not in non-sandbox code).
func xaBeX64IrRefsFuelP(ir any) any {
	return alOr(
		xaBeX64IrHasExactOpP(ir, []any{5, "l", "rt_sandbox_fuel_err"}),
		func() any {
			return alOr(
				xaBeX64IrHasExactOpP(ir, []any{9, "rt_sandbox_fuel_err"}),
				func() any {
					return (!(xaBeX64IrFuelTickTgts(ir, nil) == nil))
				},
			)
		},
	)
}

// Selftest for the M6 x86-64 AIR JIT: sandbox prologue/loop-header fuel ticks (direct `jl` in frameless bodies,
// cold CALL stub in framed ones) that survive both peepholes and stay out of non-sandbox code, plus near/far
// external-reference rewriting, data relocation, and shadow-safe seeding. Returns t or a diagnostic list.
func xaBeX64JitSelftest(cmod0 any) any {
	pr := xaAirParseStr("(air-module jit_sb_x64\n                  (func jsb_framed ((n i64) (f f64)) -> (i64)\n                    (attrs (effects read write alloc move hp trap div) (caps))\n                    (block entry ((n i64) (f f64))\n                      (jump (lh n)))\n                    (block lh ((k i64)) (attrs loop-header)\n                      (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (= (done b1) (l.eq k1 (i 0)))\n                      (br done (ex k1) (lh k1)))\n                    (block ex ((res i64))\n                      (ret res)))\n                  (func jsb_leaf ((x i64)) -> (i64)\n                    (attrs (effects div) (caps))\n                    (block entry ((x i64))\n                      (jump (lh2 x)))\n                    (block lh2 ((k i64)) (attrs loop-header)\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (= (done b1) (l.eq k1 (i 0)))\n                      (br done (ex2 k1) (lh2 k1)))\n                    (block ex2 ((res i64))\n                      (ret res))))")
	amod := func() any { if alTruthy(alHead(pr)) { return alTail(pr) }; return nil }()
	sbCmod := xaBeX64CmodSetPureO2(cmod0, []any{nil, nil, nil, []any{nil, nil, true}})
	faRes := func() any { if (amod == nil) { return xaAirErr("jit parse") }; return xaBeX64CompileMod(amod, map[any]any{}, sbCmod, true) }()
	fuRes := func() any { if (amod == nil) { return xaAirErr("jit parse") }; return xaBeX64CompileMod(amod, map[any]any{}, sbCmod, nil) }()
	plRes := func() any { if (amod == nil) { return xaAirErr("jit parse") }; return xaBeX64CompileMod(amod, map[any]any{}, cmod0, nil) }()
	faIrs := func() any { if alTruthy(xaAirErrP(faRes)) { return nil }; return nth(0, alTail(faRes)) }()
	fuIrs := func() any { if alTruthy(xaAirErrP(fuRes)) { return nil }; return nth(0, alTail(fuRes)) }()
	plIrs := func() any { if alTruthy(xaAirErrP(plRes)) { return nil }; return nth(0, alTail(plRes)) }()
	frIr := nth(0, faIrs)
	lfIr := nth(1, fuIrs)
	fuelOk := alAnd(
		(!alTruthy(xaAirErrP(faRes))),
		func() any {
			return alAnd(
				(!alTruthy(xaAirErrP(fuRes))),
				func() any {
					return alAnd(
						(!alTruthy(xaAirErrP(plRes))),
						func() any {
							return alAnd(
								xaBeX64IrHasExactOpP(frIr, []any{18, 5}),
								func() any {
									return alAnd(
										xaBeX64FuelTicksOkP(frIr, 1, true),
										func() any {
											return alAnd(
												xaBeX64FuelTicksOkP(xaPeepholeForMod(frIr, sbCmod), 1, true),
												func() any {
													return alAnd(
														xaBeX64FuelTicksOkP(xaPeepholeO2(frIr), 1, true),
														func() any {
															return alAnd(
																(!(alTruthy(xaBeX64IrHasExactOpP(lfIr, []any{18, 5})))),
																func() any {
																	return alAnd(
																		xaBeX64FuelTicksOkP(lfIr, 1, nil),
																		func() any {
																			return alAnd(
																				xaBeX64FuelTicksOkP(xaPeepholeForMod(lfIr, sbCmod), 1, nil),
																				func() any {
																					return alAnd(
																						xaBeX64FuelTicksOkP(xaPeepholeO2(lfIr), 1, nil),
																						func() any {
																							return ((!(alTruthy(xaBeX64IrHasExactOpP(lfIr, []any{9, "rt_sandbox_fuel_err"})))) &&
																								(!(alTruthy(xaBeX64IrRefsFuelP(nth(0, plIrs))))) &&
																								(!(alTruthy(xaBeX64IrRefsFuelP(nth(1, plIrs))))))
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
	ext := xaBeX64JitExtTbl(
		[]any{alCons("rt_alloc", 4200000), alCons("rt_val_t", 4204096), alCons("rt_clo_x", 4208192)},
		map[any]any{},
	)
	lcl := alPut(map[any]any{}, "xfn_f", true)
	src := []any{
		[]any{0, "xfn_f"},
		[]any{9, "rt_alloc"},
		[]any{6, "e", "rt_alloc"},
		[]any{8, "rt_alloc"},
		[]any{16, 0, "rt_val_t"},
		[]any{15, 1, "rt_clo_x"},
		[]any{17, "rt_val_t", 2},
		[]any{9, "xfn_f"},
		[]any{21},
	}
	far := xaBeX64JitRwLoop(src, []any{lcl, ext, 139637976727552}, 0, map[any]any{}, nil, nil)
	near := xaBeX64JitRwLoop(src, []any{lcl, ext, 134217728}, 0, map[any]any{}, nil, nil)
	rwOk := alAnd(
		alEqual(nth(0, far), []any{
			[]any{0, "xfn_f"},
			[]any{9, ".Ljit_ven_0"},
			[]any{5, "e", ".Ljit_ven_0"},
			[]any{7, ".Ljit_ven_0"},
			[]any{4, 0, 4204096},
			[]any{2, 0, 0, 0},
			[]any{4, 1, 4208192},
			[]any{4, 11, 4204096},
			[]any{3, 11, 0, 2},
			[]any{9, "xfn_f"},
			[]any{21},
		}),
		func() any {
			return alAnd(
				(nth(1, far) == 1),
				func() any {
					return alAnd(
						alEqual(reverse(nth(3, far)), []any{[]any{0, ".Ljit_ven_0"}, []any{46, 796855659068007935}, []any{46, 4200000}}),
						func() any {
							return alAnd(
								alEqual(nth(0, near), []any{
									[]any{0, "xfn_f"},
									[]any{9, "rt_alloc"},
									[]any{5, "e", "rt_alloc"},
									[]any{7, "rt_alloc"},
									[]any{16, 0, "rt_val_t"},
									[]any{15, 1, "rt_clo_x"},
									[]any{17, "rt_val_t", 2},
									[]any{9, "xfn_f"},
									[]any{21},
								}),
								func() any {
									return alAnd(
										(nth(3, near) == nil),
										func() any {
											return alAnd(
												alEqual(xaBeX64JitRewriteData(
													[]any{[]any{47, "rt_clo_x"}, []any{47, "xfn_f"}, []any{46, 5}},
													lcl,
													ext,
													nil,
												), []any{[]any{46, 4208192}, []any{47, "xfn_f"}, []any{46, 5}}),
												func() any {
													return alAnd(
														func() any {
															seed := xaBeX64JitSeedTbl([]any{alCons("xfn_f", 1), alCons("rt_alloc", 4200000)}, lcl, nil)
															return (alEqual(alGet(seed, "rt_alloc"), 4200000) && (!(alHas(seed, "xfn_f"))))
														}(),
														func() any {
															return alAnd(
																func() any {
																	cv := xaBeX64JitRwLoop(
																		[]any{[]any{9, "rt_alloc"}, []any{9, ".Ljit_ven_0"}},
																		[]any{alPut(lcl, ".Ljit_ven_0", true), ext, 139637976727552},
																		0,
																		map[any]any{},
																		nil,
																		nil,
																	)
																	return (alEqual(nth(0, cv), []any{[]any{9, ".Ljit_ven_1"}, []any{9, ".Ljit_ven_0"}}) &&
																		(nth(1, cv) == 2) &&
																		alEqual(reverse(nth(3, cv)), []any{[]any{0, ".Ljit_ven_1"}, []any{46, 796855659068007935}, []any{46, 4200000}}))
																}(),
																func() any {
																	return alAnd(
																		xaBeX64JitRel32SafeP((134217728 + 2147483647), 134217728),
																		func() any {
																			return alAnd(
																				(!(alTruthy(xaBeX64JitRel32SafeP((134217728 + 2147483648), 134217728)))),
																				func() any {
																					return alAnd(
																						xaBeX64JitRel32SafeP(((134217728 + 33619968) - 2147483648), 134217728),
																						func() any {
																							return (!(alTruthy(xaBeX64JitRel32SafeP(((134217728 + 33619968) - 2147483649), 134217728))))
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
	if (alTruthy(fuelOk) && alTruthy(rwOk)) {
		return true
	} else {
		return []any{
			alSym("fuel"),
			fuelOk,
			alSym("errs"),
			[]any{
				func() any { if alTruthy(xaAirErrP(faRes)) { return alTail(faRes) }; return true }(),
				func() any { if alTruthy(xaAirErrP(fuRes)) { return alTail(fuRes) }; return true }(),
				func() any { if alTruthy(xaAirErrP(plRes)) { return alTail(plRes) }; return true }(),
			},
			alSym("framed"),
			xaBeX64IrFuelTickTgts(frIr, nil),
			alSym("leaf"),
			[]any{xaBeX64IrHasExactOpP(lfIr, []any{18, 5}), xaBeX64IrFuelTickTgts(lfIr, nil)},
			alSym("rw"),
			rwOk,
			alSym("far"),
			nth(0, far),
		}
	}
}

// Regression checks for the AIR SIMD backend fixes: memory-staged v.or/v.widen/v.extract, vfmadd213 aliasing,
// the post-emission opcode range, and fail-closed 256-bit function boundaries and operands. Returns t or failures.
func xaBeX64SimdSelftest() any {
	posSrc := "(air-module simd_pos (attrs privileged)\n              (func t_vz ((p ptr)) -> ()\n                (attrs (effects read write) noguard)\n                (block b0 ((p ptr))\n                  (= (z (vec f32 4)) (v.broadcast (type (vec f32 4)) (f 0.0)))\n                  (v.store (type (vec f32 4)) p (i 0) z)\n                  (ret)))\n              (func t_or ((p ptr)) -> ()\n                (attrs (effects read write) noguard)\n                (block b0 ((p ptr))\n                  (= (v0 (vec i8 16)) (v.load (type (vec i8 16)) p (i 0)))\n                  (= (v1 (vec i8 16)) (v.load (type (vec i8 16)) p (i 16)))\n                  (= (v2 (vec i8 16)) (v.load (type (vec i8 16)) p (i 32)))\n                  (= (v3 (vec i8 16)) (v.load (type (vec i8 16)) p (i 48)))\n                  (= (v4 (vec i8 16)) (v.load (type (vec i8 16)) p (i 64)))\n                  (= (v5 (vec i8 16)) (v.load (type (vec i8 16)) p (i 80)))\n                  (= (v6 (vec i8 16)) (v.load (type (vec i8 16)) p (i 96)))\n                  (= (v7 (vec i8 16)) (v.load (type (vec i8 16)) p (i 112)))\n                  (= (v8 (vec i8 16)) (v.load (type (vec i8 16)) p (i 128)))\n                  (= (v9 (vec i8 16)) (v.load (type (vec i8 16)) p (i 144)))\n                  (= (v10 (vec i8 16)) (v.load (type (vec i8 16)) p (i 160)))\n                  (= (v11 (vec i8 16)) (v.load (type (vec i8 16)) p (i 176)))\n                  (= (v12 (vec i8 16)) (v.load (type (vec i8 16)) p (i 192)))\n                  (= (v13 (vec i8 16)) (v.load (type (vec i8 16)) p (i 208)))\n                  (= (v14 (vec i8 16)) (v.load (type (vec i8 16)) p (i 224)))\n                  (= (v15 (vec i8 16)) (v.load (type (vec i8 16)) p (i 240)))\n                  (= (v16 (vec i8 16)) (v.load (type (vec i8 16)) p (i 256)))\n                  (= (v17 (vec i8 16)) (v.load (type (vec i8 16)) p (i 272)))\n                  (= (o1 (vec i8 16)) (v.or v17 v16))\n                  (= (o2 (vec i8 16)) (v.or o1 v15))\n                  (= (o3 (vec i8 16)) (v.or o2 v14))\n                  (= (o4 (vec i8 16)) (v.or o3 v13))\n                  (= (o5 (vec i8 16)) (v.or o4 v12))\n                  (= (o6 (vec i8 16)) (v.or o5 v11))\n                  (= (o7 (vec i8 16)) (v.or o6 v10))\n                  (= (o8 (vec i8 16)) (v.or o7 v9))\n                  (= (o9 (vec i8 16)) (v.or o8 v8))\n                  (= (o10 (vec i8 16)) (v.or o9 v7))\n                  (= (o11 (vec i8 16)) (v.or o10 v6))\n                  (= (o12 (vec i8 16)) (v.or o11 v5))\n                  (= (o13 (vec i8 16)) (v.or o12 v4))\n                  (= (o14 (vec i8 16)) (v.or o13 v3))\n                  (= (o15 (vec i8 16)) (v.or o14 v2))\n                  (= (o16 (vec i8 16)) (v.or o15 v1))\n                  (= (o17 (vec i8 16)) (v.or o16 v0))\n                  (v.store (type (vec i8 16)) p (i 0) o17)\n                  (ret)))\n              (func t_we ((p ptr)) -> (i64)\n                (attrs (effects read write) noguard)\n                (block b0 ((p ptr))\n                  (= (a (vec f32 4)) (v.load (type (vec f32 4)) p (i 0)))\n                  (= (w (vec f64 2)) (v.widen (type (vec f64 2)) a))\n                  (v.store (type (vec f64 2)) p (i 16) w)\n                  (= (b (vec i32 4)) (v.load (type (vec i32 4)) p (i 32)))\n                  (= (wi (vec i64 2)) (v.widen (type (vec i64 2)) b))\n                  (v.store (type (vec i64 2)) p (i 48) wi)\n                  (= (h (vec f64 2)) (v.extract (type (vec f64 2)) w (i 0)))\n                  (v.store (type (vec f64 2)) p (i 64) h)\n                  (= (e i32) (v.extract (type i32) b (i 2)))\n                  (= (r i64) (l.sext (type i64) e))\n                  (ret r)))\n              (func t_fma ((p ptr)) -> ()\n                (attrs (effects read write sync) noguard)\n                (block b0 ((p ptr))\n                  (= (a (vec f64 4)) (v.load (type (vec f64 4)) p (i 0)))\n                  (= (b (vec f64 4)) (v.load (type (vec f64 4)) p (i 32)))\n                  (= (c (vec f64 4)) (v.load (type (vec f64 4)) p (i 64)))\n                  (= (d (vec f64 4)) (v.fma a b c))\n                  (= (e (vec f64 4)) (v.add d c))\n                  (v.store (type (vec f64 4)) p (i 96) e)\n                  (v.zeroupper)\n                  (ret))))"
	negSrc := "(air-module simd_neg (attrs privileged)\n              (func t_p256 ((v (vec f64 4))) -> ()\n                (attrs noguard)\n                (block b0 ((v (vec f64 4)))\n                  (ret))))"
	posPr := xaAirParseStr(posSrc)
	negPr := xaAirParseStr(negSrc)
	posRes := func() any { if alTruthy(alHead(posPr)) { return xaBeX64CompileModFullOpts(alTail(posPr), map[any]any{}, xaCmodNew(), nil, true, true, true) }; return xaAirErr(alCat("parse: ", alStr(alTail(posPr)))) }()
	negRes := func() any { if alTruthy(alHead(negPr)) { return xaBeX64CompileModFullOpts(alTail(negPr), map[any]any{}, xaCmodNew(), nil, true, true, true) }; return xaAirErr(alCat("parse: ", alStr(alTail(negPr)))) }()
	negMsg := func() any { if alTruthy(xaAirErrP(negRes)) { return alStr(alTail(negRes)) }; return "" }()
	v4 := []any{alSym("vec"), "f64", 4}
	v2 := []any{alSym("vec"), "f64", 2}
	vt := alPut(alPut(map[any]any{}, "n", []any{"n", v2}), "w", []any{"w", v4})
	redWide := xaBeX64VWideInstP(
		"v.reduce",
		[]any{[]any{alSym("imm-sym"), "add"}, []any{alSym("var"), "w"}},
		"f64",
		vt,
	)
	redNarrow := xaBeX64VWideInstP(
		"v.reduce",
		[]any{[]any{alSym("imm-sym"), "add"}, []any{alSym("var"), "n"}},
		"f64",
		vt,
	)
	lgIr := reverse(nth(0, xaBeX64LoadGpr(alCons(alSym("mem-ymm"), -64), 0, []any{nil, nil, xaCmodNew()})))
	sgIr := reverse(nth(0, xaBeX64StoreGpr(alCons(alSym("mem-simd"), -48), 2, []any{nil, nil, xaCmodNew()})))
	fails := func() any {
		__th_1 := nil
		__th_2 := alCons(func() any { if alTruthy(xaAirErrP(posRes)) { return []any{alSym("pos"), alTail(posRes)} }; return nil }(), __th_1)
		__th_3 := alCons(func() any { if (alTruthy(xaAirErrP(negRes)) && alTruthy(stringFind(negMsg, "crosses a function boundary", 0))) { return nil }; return []any{alSym("neg-abi"), negMsg} }(), __th_2)
		__th_4 := alCons(func() any { if (alTruthy(redWide) && (!alTruthy(redNarrow))) { return nil }; return []any{alSym("wide-reduce"), redWide, redNarrow} }(), __th_3)
		__th_5 := alCons(func() any { if (alTruthy(xaBeA64VWideTyP(v4)) && (!alTruthy(xaBeA64VWideTyP(v2)))) { return nil }; return []any{alSym("a64-wide")} }(), __th_4)
		return alCons(func() any { if (alEqual(lgIr, []any{[]any{2, 0, 5, -64}}) && alEqual(sgIr, []any{[]any{3, 5, -48, 2}})) { return nil }; return []any{alSym("gpr-slot-moves"), lgIr, sgIr} }(), __th_5)
	}()
	bad := xaBeX64SimdStNonnil(fails, nil)
	if (bad == nil) {
		return true
	} else {
		return bad
	}
}

// Collects the non-nil entries of a failure list.
func xaBeX64SimdStNonnil(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (alHead(xs) == nil) {
		return xaBeX64SimdStNonnil(alTail(xs), acc)
	} else {
		return xaBeX64SimdStNonnil(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Regression tests for Round 2 peepholes, Rev-NeonPerf3 fixes (stale copy-m on `add d, d` and `jmp-s` edge
// recording), `imul->lea-sib`, dead-dst `and->test`, `setcc+cmovcc` collapse, and callee-saved frameless recovery.
func xaBeX64R2Selftest() any {
	fr0 := []any{
		alSym("x64-frame"),
		nil,
		nil,
		0,
		0,
		0,
		0,
		nil,
		nil,
		map[any]any{},
		-32,
		-48,
		-64,
		-80,
		96,
		96,
		map[any]any{},
		nil,
		map[any]any{},
		nil,
		0,
		0,
		map[any]any{},
		0,
		0,
		map[any]any{},
	}
	frCs := []any{
		alSym("x64-frame"),
		nil,
		nil,
		0,
		0,
		0,
		0,
		nil,
		[]any{alCons("rbx", -16)},
		map[any]any{},
		-32,
		-48,
		-64,
		-80,
		32,
		32,
		map[any]any{},
		nil,
		map[any]any{},
		nil,
		0,
		0,
		map[any]any{},
		0,
		0,
		map[any]any{},
	}
	rev1Mov := xaBeX64Peephole(
		[]any{
			[]any{0, "xfn_rev1m"},
			[]any{1, 1, 7},
			[]any{1, 1, 0},
			[]any{23, 1, 1},
			[]any{1, 0, 1},
			[]any{21},
		},
		fr0,
		nil,
		nil,
	)
	rev1Lea := xaBeX64Peephole(
		[]any{
			[]any{0, "xfn_rev1l"},
			[]any{1, 1, 7},
			[]any{14, 1, 0, 8},
			[]any{23, 1, 1},
			[]any{1, 0, 1},
			[]any{21},
		},
		fr0,
		nil,
		nil,
	)
	rev2Jmps := xaBeX64Peephole(
		[]any{
			[]any{0, "xfn_rev2"},
			[]any{1, 1, 7},
			[]any{8, 10},
			[]any{0, 11},
			[]any{4, 0, 0},
			[]any{21},
			[]any{0, 10},
			[]any{10, 1, 7},
			[]any{5, "e", 11},
			[]any{1, 0, 7},
			[]any{21},
		},
		fr0,
		nil,
		nil,
	)
	w2Ir := xaBeX64Peephole(
		[]any{
			[]any{0, "xfn_w2"},
			[]any{77, 0, 7, 5},
			[]any{1, 2, 6},
			[]any{34, 2, 1},
			[]any{1, 1, 0},
			[]any{31, 1, 7},
			[]any{5, "e", 30},
			[]any{22, 0, 2},
			[]any{140, "l", 8},
			[]any{141, 8},
			[]any{28, 8, 8},
			[]any{76, "ne", 0, 2},
			[]any{0, 30},
			[]any{21},
		},
		fr0,
		nil,
		nil,
	)
	w3Ir := xaBeX64RemapCalleeSaved(
		[]any{
			[]any{0, "xfn_w3"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 0},
			[]any{12, 4, 8},
			[]any{3, 5, -16, 3},
			[]any{1, 3, 7},
			[]any{11, 3, 1},
			[]any{1, 0, 3},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		},
		frCs,
		nil,
		nil,
		nil,
	)
	checks := []any{
		alCons(alSym("rev1m-1"), (!(alTruthy(xaBeX64IrHasExactOpP(rev1Mov, []any{148, 1, 0, 7, 0, 0}))))),
		alCons(alSym("rev1m-2"), (!(alTruthy(xaBeX64IrHasExactOpP(rev1Mov, []any{148, 0, 0, 7, 0, 0}))))),
		alCons(alSym("rev1l-1"), (!(alTruthy(xaBeX64IrHasExactOpP(rev1Lea, []any{148, 1, 0, 7, 0, 8}))))),
		alCons(alSym("rev1l-2"), (!(alTruthy(xaBeX64IrHasExactOpP(rev1Lea, []any{148, 0, 0, 7, 0, 8}))))),
		alCons(alSym("rev2-jmps"), xaBeX64IrHasExactOpP(rev2Jmps, []any{10, 7, 7})),
		alCons(alSym("w2-mul5"), xaBeX64IrHasExactOpP(w2Ir, []any{148, 0, 7, 7, 2, 0})),
		alCons(alSym("w2-shl1"), xaBeX64IrHasExactOpP(w2Ir, []any{148, 2, 6, 6, 0, 0})),
		alCons(alSym("w2-test"), xaBeX64IrHasExactOpP(w2Ir, []any{13, 0, 7})),
		alCons(alSym("w2-no-setcc"), (!(alTruthy(xaBeX64IrHasOpP(w2Ir, 140))))),
		alCons(alSym("w2-cmov"), xaBeX64IrHasExactOpP(w2Ir, []any{76, "l", 0, 2})),
		alCons(alSym("w3-no-push"), (!(alTruthy(xaBeX64IrHasOpP(w3Ir, 18))))),
		alCons(alSym("w3-no-pop"), (!(alTruthy(xaBeX64IrHasOpP(w3Ir, 19))))),
	}
	if alTruthy(xaBeX64AllPairsT(checks)) {
		return true
	} else {
		return checks
	}
}

// Selftest helper: true when some instruction of `ir` has opcode `op` and operand `val` at index `idx`.
func xaBeX64IrHasOpAtP(ir any, op any, idx any, val any) any {
	if (ir == nil) {
		return nil
	} else if (pairp(alHead(ir)) && (alHead(alHead(ir)) == op) && alEqual(nth(idx, alHead(ir)), val)) {
		return true
	} else {
		return xaBeX64IrHasOpAtP(alTail(ir), op, idx, val)
	}
}

// Round-3 codegen regressions: fused `lea`+`test` tag checks (and the multi-use mutant that must keep `and`),
// loop rotation of an aligned loop, back-edge test duplication of an unaligned loop, alignment dropped for a loop
// that calls, small return-block duplication, redundant-lea elimination and branch-free ctz/clz.
func xaBeX64Cg3Selftest() any {
	fr0 := []any{
		alSym("x64-frame"),
		nil,
		nil,
		0,
		0,
		0,
		0,
		nil,
		nil,
		map[any]any{},
		-32,
		-48,
		-64,
		-80,
		96,
		96,
		map[any]any{},
		nil,
		map[any]any{},
		nil,
		0,
		0,
		map[any]any{},
		0,
		0,
		map[any]any{},
	}
	cmod0 := xaCmodNew()
	src := "(air-module cg3_mod\n                 (func cg3_tag ((x val)) -> (val)\n                   (attrs (effects read) (caps))\n                   (block entry ((x val))\n                     (= (l0 i64) (l.val.bits x))\n                     (= (l1 i64) (l.and l0 (i 7)))\n                     (= (c b1) (l.eq l1 (i 1)))\n                     (br c yes no))\n                   (block yes () (ret x))\n                   (block no () (= (v val) (h.const nil)) (ret v)))\n                 (func cg3_tag2 ((x val)) -> (i64)\n                   (attrs (effects read) (caps))\n                   (block entry ((x val))\n                     (= (l0 i64) (l.val.bits x))\n                     (= (l1 i64) (l.and l0 (i 7)))\n                     (= (c b1) (l.eq l1 (i 1)))\n                     (br c yes no))\n                   (block yes () (ret l1))\n                   (block no () (ret l1)))\n                 (func cg3_ctz ((x i64)) -> (i64)\n                   (attrs (effects) (caps))\n                   (block entry ((x i64))\n                     (= (tz i64) (l.ctz x))\n                     (= (lz i64) (l.clz x))\n                     (= (sm i64) (l.add tz lz))\n                     (ret sm))))"
	pr := xaAirParseStr(src)
	md := func() any { if alTruthy(alHead(pr)) { return alTail(pr) }; return nil }()
	res := func() any { if (md == nil) { return xaAirErr("cg3 parse") }; return xaBeX64CompileMod(md, map[any]any{}, cmod0, nil) }()
	irs := func() any { if alTruthy(xaAirErrP(res)) { return nil }; return nth(0, alTail(res)) }()
	tagIr := func() any { if (irs == nil) { return nil }; return nth(0, irs) }()
	tag2Ir := func() any { if (irs == nil) { return nil }; return nth(1, irs) }()
	ctzIr := func() any { if (irs == nil) { return nil }; return nth(2, irs) }()
	rotIr := xaBeX64Peephole(
		[]any{
			[]any{0, "xfn_cg3r"},
			[]any{4, 0, 0},
			[]any{4, 1, 10},
			[]any{51},
			[]any{0, 20},
			[]any{22, 0, 1},
			[]any{5, "ge", 30},
			[]any{0, 21},
			[]any{11, 0, 1},
			[]any{7, 20},
			[]any{0, 30},
			[]any{21},
		},
		fr0,
		nil,
		nil,
	)
	invIr := xaBeX64Peephole(
		[]any{
			[]any{0, "xfn_cg3i"},
			[]any{4, 0, 0},
			[]any{0, 20},
			[]any{10, 0, 100},
			[]any{5, "ge", 30},
			[]any{0, 21},
			[]any{11, 0, 1},
			[]any{7, 20},
			[]any{0, 30},
			[]any{21},
		},
		fr0,
		nil,
		nil,
	)
	callIr := xaBeX64Peephole(
		[]any{
			[]any{0, "xfn_cg3c"},
			[]any{4, 3, 0},
			[]any{51},
			[]any{0, 20},
			[]any{10, 3, 100},
			[]any{5, "ge", 30},
			[]any{0, 21},
			[]any{9, "rt_cg3_probe"},
			[]any{11, 3, 1},
			[]any{7, 20},
			[]any{0, 30},
			[]any{1, 0, 3},
			[]any{21},
		},
		fr0,
		nil,
		nil,
	)
	leaIr := xaBeX64Peephole(
		[]any{
			[]any{0, "xfn_cg3l"},
			[]any{14, 0, 7, -1},
			[]any{13, 0, 7},
			[]any{5, "ne", 30},
			[]any{0, 21},
			[]any{14, 0, 7, -1},
			[]any{2, 1, 0, 16},
			[]any{23, 1, 0},
			[]any{1, 0, 1},
			[]any{21},
			[]any{0, 30},
			[]any{4, 0, 7},
			[]any{21},
		},
		fr0,
		nil,
		nil,
	)
	checks := []any{
		alCons(alSym("parse"), (!(md == nil))),
		alCons(alSym("compile"), (!alTruthy(xaAirErrP(res)))),
		alCons(alSym("ir-check"), alAnd((!(irs == nil)), func() any { return xaBeX64CheckAllFnsIr(irs, xaAirModFuncs(md)) })),
		alCons(alSym("tag-test"), xaBeX64IrHasOpAtP(tagIr, 13, 2, 7)),
		alCons(alSym("tag-lea"), xaBeX64IrHasOpAtP(tagIr, 14, 3, -1)),
		alCons(alSym("tag-no-and"), (!(alTruthy(xaBeX64IrHasOpP(tagIr, 31))))),
		alCons(alSym("tag-no-cmp1"), (!(alTruthy(xaBeX64IrHasCmpImmP(tagIr, 1))))),
		alCons(alSym("tag2-keeps-and"), xaBeX64IrHasOpP(tag2Ir, 31)),
		alCons(alSym("ctz-bsf"), xaBeX64IrHasOpP(ctzIr, 78)),
		alCons(alSym("clz-bsr"), xaBeX64IrHasOpP(ctzIr, 139)),
		alCons(alSym("ctz-cmov"), (xaBeX64IrCountOp(ctzIr, 76, 0) >= 2)),
		alCons(alSym("rot-inv"), xaBeX64IrHasExactOpP(rotIr, []any{5, "l", 21})),
		alCons(alSym("rot-no-exit"), (!(alTruthy(xaBeX64IrHasExactOpP(rotIr, []any{5, "ge", 30}))))),
		alCons(alSym("rot-entry"), xaBeX64IrHasExactOpP(rotIr, []any{7, 20})),
		alCons(alSym("rot-align"), xaBeX64IrHasOpP(rotIr, 51)),
		alCons(alSym("rot-order"), (xaBeX64IrIndexExact(rotIr, []any{0, 21}, 0) < xaBeX64IrIndexExact(rotIr, []any{0, 20}, 0))),
		alCons(alSym("inv-copy"), xaBeX64IrHasExactOpP(invIr, []any{5, "l", 21})),
		alCons(alSym("inv-ret-dup"), (xaBeX64IrCountOp(invIr, 21, 0) == 2)),
		alCons(alSym("call-no-align"), (!(alTruthy(xaBeX64IrHasOpP(callIr, 51))))),
		alCons(alSym("lea-cse"), (xaBeX64IrCountOp(leaIr, 14, 0) == 1)),
	}
	if alTruthy(xaBeX64AllPairsT(checks)) {
		return true
	} else {
		return checks
	}
}

// Return true if every `(name . ok)` pair in `xs` has a truthy `cdr`.
func xaBeX64AllPairsT(xs any) any {
	if (xs == nil) {
		return true
	} else if (!alTruthy(alTail(alHead(xs)))) {
		return nil
	} else {
		return xaBeX64AllPairsT(alTail(xs))
	}
}

// Comprehensive built-in self-test covering runtime ABIs, full/fast RA codegen, SIMD/FP/atomics,
// arenas/catches, privileged ops, SIB addressing, branch fusion, jump tables, and frameless retry.
func xaBeX64Selftest() any {
	_tailFrameCheck := xaBeX64TailFrameSelftest(nil)
	_jtblMaskCheck := xaBeX64JtblMaskSelftest()
	abiVec := xaBeX64RtAbi("rt_b_vec")
	abiCons := xaBeX64RtAbi("rt_b_cons")
	abiFxadd := xaBeX64RtAbi("rt_b_fx_add")
	abiVsum := xaBeX64RtAbi("rt_b_i64_vec_sum")
	abiAuw := xaBeX64RtAbi("rt_arena_unwind_to")
	abiSelf := xaBeX64RtAbi("rt_b_self")
	abiUnk := xaBeX64RtAbi("rt_b_custom_unknown")
	abiSchk := xaBeX64RtAbi("rt_slice_chk")
	abiSrstr := xaBeX64RtAbi("rt_str_range_to_str")
	abiSrsym := xaBeX64RtAbi("rt_str_range_to_sym")
	abiMgsr := xaBeX64RtAbi("rt_map_get_str_range")
	abiSreq := xaBeX64RtAbi("rt_str_range_eq")
	abiNump := xaBeX64RtAbi("rt_b_numberp")
	abiV2i := xaBeX64RtAbi("rt_val_to_i64")
	abiI2v := xaBeX64RtAbi("rt_i64_to_val")
	abiFbox := xaBeX64RtAbi("rt_f64_box_slow")
	abiRst := xaBeX64RtAbi("rt_b_recv_stash_take")
	abiRsp := xaBeX64RtAbi("rt_b_recv_stash_put")
	abiRdl := xaBeX64RtAbi("rt_b_recv_deadline")
	abiRmb := xaBeX64RtAbi("rt_b_recv_mbox_raw")
	abiPar := xaBeX64RtAbi("rt_b_par_run")
	abiFut := xaBeX64RtAbi("rt_b_future")
	abiFrc := xaBeX64RtAbi("rt_b_force")
	abiSpw := xaBeX64RtAbi("rt_b_spawn")
	abiSnd := xaBeX64RtAbi("rt_b_send")
	abiRcv := xaBeX64RtAbi("rt_b_recv")
	abiRtm := xaBeX64RtAbi("rt_b_recv_timeout")
	abiMon := xaBeX64RtAbi("rt_b_monitor")
	abiPmp := xaBeX64RtAbi("rt_b_pmap")
	abiPmv := xaBeX64RtAbi("rt_b_pmap_vec")
	abiPfd := xaBeX64RtAbi("rt_b_pfold")
	abiHmc := xaBeX64RtAbi("rt_b_hmac_sha256")
	hijackFm := alPut(alPut(map[any]any{}, "__xa_b_bogus", []any{"xfn_evil2", "xclo_evil2", 1}), "__xa_b_car", []any{"xfn_evil", "xclo_evil", 1})
	abiOk := (alEqual(nth(2, abiVec), true) &&
		alEq(nth(5, abiVec), alSym("variadic")) &&
		alEqual(nth(3, abiVec), true) &&
		(nth(2, abiCons) == nil) &&
		alEq(nth(5, abiCons), alSym("fixed")) &&
		alEqual(nth(1, abiCons), 2) &&
		(nth(2, abiFxadd) == nil) &&
		(nth(3, abiFxadd) == nil) &&
		alEqual(nth(3, abiVsum), true) &&
		alEqual(nth(3, abiSelf), true) &&
		(nth(3, abiAuw) == nil) &&
		(nth(2, abiUnk) == nil) &&
		alEqual(nth(3, abiUnk), true) &&
		(xaListLen(nth(4, abiUnk)) == 25) &&
		alEqual(nth(1, abiSchk), 3) &&
		(nth(2, abiSchk) == nil) &&
		(nth(3, abiSchk) == nil) &&
		alEqual(nth(1, abiSrstr), 3) &&
		(nth(2, abiSrstr) == nil) &&
		alEqual(nth(3, abiSrstr), true) &&
		alEqual(nth(1, abiSrsym), 3) &&
		(nth(2, abiSrsym) == nil) &&
		alEqual(nth(3, abiSrsym), true) &&
		alEqual(nth(1, abiMgsr), 4) &&
		(nth(2, abiMgsr) == nil) &&
		(nth(3, abiMgsr) == nil) &&
		alEqual(nth(1, abiSreq), 4) &&
		(nth(2, abiSreq) == nil) &&
		(nth(3, abiSreq) == nil) &&
		alEqual(nth(1, abiNump), 1) &&
		(nth(2, abiNump) == nil) &&
		(nth(3, abiNump) == nil) &&
		alEqual(nth(1, abiV2i), 1) &&
		(nth(2, abiV2i) == nil) &&
		(nth(3, abiV2i) == nil) &&
		alEqual(nth(1, abiI2v), 1) &&
		(nth(2, abiI2v) == nil) &&
		alEqual(nth(3, abiI2v), true) &&
		alEqual(nth(1, abiFbox), 1) &&
		(nth(2, abiFbox) == nil) &&
		alEqual(nth(3, abiFbox), true) &&
		alEqual(nth(1, abiRst), 0) &&
		(nth(2, abiRst) == nil) &&
		(nth(3, abiRst) == nil) &&
		alEqual(nth(1, abiRsp), 1) &&
		(nth(2, abiRsp) == nil) &&
		(nth(3, abiRsp) == nil) &&
		alEqual(nth(1, abiRdl), 1) &&
		(nth(2, abiRdl) == nil) &&
		(nth(3, abiRdl) == nil) &&
		alEqual(nth(1, abiRmb), 1) &&
		(nth(2, abiRmb) == nil) &&
		alEqual(nth(3, abiRmb), true) &&
		alEqual(nth(1, abiPar), 1) &&
		(nth(2, abiPar) == nil) &&
		alEqual(nth(3, abiPar), true) &&
		alEqual(nth(1, abiFut), 1) &&
		(nth(2, abiFut) == nil) &&
		alEqual(nth(3, abiFut), true) &&
		alEqual(nth(1, abiFrc), 1) &&
		(nth(2, abiFrc) == nil) &&
		alEqual(nth(3, abiFrc), true) &&
		alEqual(nth(1, abiSpw), 2) &&
		(nth(2, abiSpw) == nil) &&
		alEqual(nth(3, abiSpw), true) &&
		alEqual(nth(1, abiSnd), 2) &&
		(nth(2, abiSnd) == nil) &&
		alEqual(nth(3, abiSnd), true) &&
		alEqual(nth(1, abiRcv), 0) &&
		(nth(2, abiRcv) == nil) &&
		alEqual(nth(3, abiRcv), true) &&
		alEqual(nth(1, abiRtm), 1) &&
		(nth(2, abiRtm) == nil) &&
		alEqual(nth(3, abiRtm), true) &&
		alEqual(nth(1, abiMon), 1) &&
		(nth(2, abiMon) == nil) &&
		alEqual(nth(3, abiMon), true) &&
		alEqual(nth(1, abiPmp), 2) &&
		(nth(2, abiPmp) == nil) &&
		alEqual(nth(3, abiPmp), true) &&
		alEqual(nth(1, abiPmv), 2) &&
		(nth(2, abiPmv) == nil) &&
		alEqual(nth(3, abiPmv), true) &&
		alEqual(nth(1, abiPfd), 4) &&
		(nth(2, abiPfd) == nil) &&
		alEqual(nth(3, abiPfd), true) &&
		alEqual(nth(1, abiHmc), 2) &&
		(nth(2, abiHmc) == nil) &&
		alEqual(nth(3, abiHmc), true) &&
		alEqual(xaBeX64CloLbl("__xa_b_car", hijackFm), "rt_clo_car") &&
		(xaBeX64CloLbl("__xa_b_bogus", hijackFm) == nil))
	airSrc := "(air-module be_x64_test\n              (data d_str string \"hello\")\n              (data d_big bigint 123456789012345678901234567890)\n              (data d_f64 f64 3.5)\n              (data d_pair pair (1 . 2))\n              (func helper ((a val) (b val) (c val) (d val) (e val) (f val) (g val)) -> (val val)\n                (attrs (effects read write alloc move hp) (caps))\n                (block entry ((a val) (b val) (c val) (d val) (e val) (f val) (g val))\n                  (= (p ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p (i 8) a)\n                  (l.store (type val) p (i 16) g)\n                  (= (pv val) (l.tag p (i 1)))\n                  (l.store.wb (type val) pv (i 7) b)\n                  (ret pv g)))\n              (func arith_ops ((x i64) (y i64) (fx f64) (fy f64)) -> (i64)\n                (attrs (effects div trap) (caps))\n                (block entry ((x i64) (y i64) (fx f64) (fy f64))\n                  (= ((s i64) (ovf b1)) (l.add.ovf x y))\n                  (= (q i64) (l.sdiv s y))\n                  (= (r i64) (l.srem x y))\n                  (= (sh i64) (l.shl q r))\n                  (= (rt i32) (l.trunc q))\n                  (= (r32 i32) (l.trunc r))\n                  (= (rr i32) (l.rotr32 rt r32))\n                  (= (pc i64) (l.popcnt sh))\n                  (= (lz i64) (l.clz pc))\n                  (= (tz i64) (l.ctz lz))\n                  (= (has_sse2 b1) (l.cpu.has (sym sse2)))\n                  (= (fz f64) (l.fadd fx fy))\n                  (= (fm f64) (l.fma fx fy fz))\n                  (= (fs f64) (l.fsqrt fm))\n                  (= (fc b1) (l.fcmp (sym ult) fx fs))\n                  (= (f32a f32) (l.cvt.f32.f64 fx))\n                  (= (f32b f32) (l.cvt.f32.f64 fy))\n                  (= (f32m f32) (l.fma f32a f32b f32a))\n                  (= (f32s f32) (l.fsqrt f32m))\n                  (= (f32c b1) (l.fcmp (sym oeq) f32a f32s))\n                  (= (fc64 i64) (l.zext fc))\n                  (= (f32c64 i64) (l.zext f32c))\n                  (= (cboth i64) (l.or fc64 f32c64))\n                  (= (tzc i64) (l.add tz cboth))\n                  (= (rri i64) (l.zext rr))\n                  (= (tzi i64) (l.add tzc rri))\n                  (= (fi i64) (l.cvt.i64.f64 fm))\n                  (= (sel i64) (l.select ovf fi tzi))\n                  (switch sel ((i 0) (b0 sel)) ((i 1) (b1 sel)) (default (bdef sel))))\n                (block b0 ((v0 i64))\n                  (= (b0v i64) (l.add v0 (i 10)))\n                  (ret b0v))\n                (block b1 ((v1 i64))\n                  (= (b1v i64) (l.sub v1 (i 1)))\n                  (ret b1v))\n                (block bdef ((vd i64))\n                  (ret vd)))\n              (func fp10_mix ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val)) -> (val f64)\n                (attrs (effects) (caps))\n                (block entry ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val))\n                  (= (s89 f64) (l.fadd a8 a9))\n                  (= (s f64) (l.fadd a0 s89))\n                  (= (cinf val) (h.const (f inf)))\n                  (ret cinf s)))\n              (func simd_mem ((p ptr) (n i64)) -> (i64)\n                (attrs (effects read write alloc move hp sync) (caps))\n                (block entry ((p ptr) (n i64))\n                  (l.storex (type i64) p n (i 8) (i 0) (i 42))\n                  (= (lv i64) (l.loadx (type i64) p n (i 8) (i 0)))\n                  (= (c1 i32) (l.trunc (i 1)))\n                  (= (c2 i32) (l.trunc (i 2)))\n                  (= ((old32 i32) (ok b1)) (l.cas (type i32) p (i 0) c1 c2) (ord sc))\n                  (= (cnil val) (h.const nil))\n                  (= (dynp ptr) (l.alloc.fill (i 24) (i 6152) cnil))\n                  (= (dynt val) (l.tag dynp (i 1)))\n                  (= (va (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n                  (= (vb (vec f64 2)) (v.load (type (vec f64 2)) dynp (i 0)))\n                  (= (vc (vec f64 2)) (v.fma va vb va))\n                  (v.store (type (vec f64 2)) dynp (i 0) vc)\n                  (= (rsum f64) (v.reduce vc))\n                  (= (c7 i32) (l.trunc (i 7)))\n                  (= (vi (vec i32 4)) (v.broadcast (type (vec i32 4)) c7))\n                  (= (vj (vec i32 4)) (v.add vi vi))\n                  (= (vceq (vec i32 4)) (v.cmpeq vj vi))\n                  (= (msk i64) (v.movemask vceq))\n                  (= (ri i64) (l.cvt.i64.f64 rsum))\n                  (= (s1 i64) (l.add msk ri))\n                  (= (s2 i64) (l.add lv s1))\n                  (ret s2)))\n              (func arena_catch_mv ((x val) (n i64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps dyn))\n                (block entry ((x val) (n i64))\n                  (= cnil (h.const nil))\n                  (= ct (h.const t))\n                  (= csym (h.const (sym foo)))\n                  (= cstr (h.const \"hi\"))\n                  (= cs (h.const (data d_str)))\n                  (= cb (h.const (data d_big)))\n                  (= cf (h.const (data d_f64)))\n                  (= cp (h.const (data d_pair)))\n                  (= clo0 (h.clo.new (sym helper)))\n                  (= ((r0 val) (r1 val)) (call helper cnil ct csym cstr cs cb cf))\n                  (h.arena.enter)\n                  (= (p ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p (i 8) r0)\n                  (l.store (type val) p (i 16) r1)\n                  (= (av val) (l.tag p (i 1)))\n                  (= ((e0 val) (e1 val)) (h.arena.exit av cp))\n                  (= (vv val) (call.rt (sym rt_b_vec) e0 e1))\n                  (h.catch.enter (blk hblk))\n                  (= (cv val) (call.clo clo0 e0 vv cnil ct csym cstr cs))\n                  (h.catch.exit)\n                  (ret cv))\n                (block hblk ((hv0 val) (unused1 val) (unused2 val)) (attrs handler)\n                  (ret hv0)))\n              (func tc_catch ((c val) (a0 val) (a1 val)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync noreturn) (caps dyn))\n                (block entry ((c val) (a0 val) (a1 val))\n                  (= (x0 i64) (l.tc.load (type i64) (sym extra-argc)))\n                  (l.tc.store (sym mv-roots) (i 1) a0)\n                  (l.tc.store (type i64) (sym mv-count) x0)\n                  (h.catch.enter (blk hblk))\n                  (h.catch-ret a0 a1))\n                (block hblk ((hv0 val) (hv1 val)) (attrs handler)\n                  (tailcall.clo c hv0 hv1 c c c c c)))\n              (func tail_fp_target ((a f64) (b f64)) -> (f64)\n                (attrs (effects) (caps))\n                (block entry ((a f64) (b f64))\n                  (= (s f64) (l.fadd a b))\n                  (ret s)))\n              (func tail_fp_swap ((a f64) (b f64)) -> (f64)\n                (attrs (effects) (caps))\n                (block entry ((a f64) (b f64))\n                  (tailcall tail_fp_target b a)))\n              (func tail_leaf ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (c b1) (l.lt x y))\n                  (br c tblk fblk))\n                (block tblk ()\n                  (ret x))\n                (block fblk ()\n                  (ret y)))\n              (func self_gc ((x val)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((x val))\n                  (= (me val) (call.rt (sym rt_b_self)))\n                  (l.store.wb (type val) x (i 7) me)\n                  (ret x)))\n              (func m3_features ((x val) (y i64) (fx f64) (fy f64)) -> (val)\n                (attrs (effects read write alloc move hp) (caps) (prof-fid 42))\n                (block entry ((x val) (y i64) (fx f64) (fy f64))\n                  (= (p1 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-total 48))\n                  (l.store (type val) p1 (i 8) x)\n                  (l.store (type val) p1 (i 16) x)\n                  (= (t1 val) (l.tag p1 (i 1)))\n                  (= (p2 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-member t))\n                  (l.store (type val) p2 (i 8) t1)\n                  (l.store (type val) p2 (i 16) t1)\n                  (= (t2 val) (l.tag p2 (i 1)))\n                  (= (clo1 val) (h.clo.new (sym tail_leaf) t1 t2))\n                  (= (w1 i64) (l.shl y (i 3)))\n                  (= (v1 val) (l.fix.word w1) (attr tag0 t))\n                  (= ((s i64) (ovf b1)) (l.add.ovf y (i 1)))\n                  (br ovf (bovf s) (bfcmp s)))\n                (block bovf ((sv i64))\n                  (= (fv val) (l.fix.word sv))\n                  (ret fv))\n                (block bfcmp ((sv2 i64))\n                  (= (fc2 b1) (l.fcmp (sym oeq) fx fy))\n                  (br fc2 (bsw x) (bdef x)))\n                (block bsw ((k val))\n                  (switch k\n                    ((i 10) (barm0 k))\n                    ((i 11) (barm1 k))\n                    ((i 12) (barm0 k))\n                    ((i 13) (barm1 k))\n                    ((i 14) (barm0 k))\n                    (default (bdef k))))\n                (block barm0 ((a0 val))\n                  (ret a0))\n                (block barm1 ((a1 val))\n                  (ret a1))\n                (block bdef ((ad val))\n                  (ret ad))))"
	pr := xaAirParseStr(airSrc)
	parsedOk := alHead(pr)
	modIr := func() any { if alTruthy(parsedOk) { return alTail(pr) }; return nil }()
	fnLblMap := func() any {
		m := map[any]any{}
		m_2 := alPut(m, "helper", []any{"xfn_helper", "xclo_helper", 7})
		m_3 := alPut(m_2, "arith_ops", []any{"xfn_arith_ops", "xclo_arith_ops", 4})
		m_4 := alPut(m_3, "fp10_mix", []any{"xfn_fp10_mix", "xclo_fp10_mix", 11})
		m_5 := alPut(m_4, "simd_mem", []any{"xfn_simd_mem", "xclo_simd_mem", 2})
		m_6 := alPut(m_5, "arena_catch_mv", []any{"xfn_arena_catch_mv", "xclo_arena_catch_mv", 2})
		m_7 := alPut(m_6, "tc_catch", []any{"xfn_tc_catch", "xclo_tc_catch", 3})
		m_8 := alPut(m_7, "tail_fp_target", []any{"xfn_tail_fp_target", "xclo_tail_fp_target", 2})
		m_9 := alPut(m_8, "tail_fp_swap", []any{"xfn_tail_fp_swap", "xclo_tail_fp_swap", 2})
		m_10 := alPut(m_9, "tail_leaf", []any{"xfn_tail_leaf", "xclo_tail_leaf", 2})
		m_11 := alPut(m_10, "self_gc", []any{"xfn_self_gc", "xclo_self_gc", 1})
		m_12 := alPut(m_11, "m3_features", []any{"xfn_m3_features", "xclo_m3_features", 4})
		return m_12
	}()
	cmod0 := xaCmodNew()
	resFull := func() any { if alTruthy(parsedOk) { return xaBeX64CompileMod(modIr, fnLblMap, cmod0, nil) }; return xaAirErr("parse failed") }()
	resFast := func() any { if alTruthy(parsedOk) { return xaBeX64CompileMod(modIr, fnLblMap, cmod0, true) }; return xaAirErr("parse failed") }()
	fullOk := alAnd(
		(!alTruthy(xaAirErrP(resFull))),
		func() any {
			return xaBeX64CheckAllFnsIr(nth(0, alTail(resFull)), xaAirModFuncs(modIr))
		},
	)
	fastOk := alAnd(
		(!alTruthy(xaAirErrP(resFast))),
		func() any {
			return xaBeX64CheckAllFnsIr(nth(0, alTail(resFast)), xaAirModFuncs(modIr))
		},
	)
	m3Ir := func() any { if alTruthy(fullOk) { return alHead(reverse(nth(0, alTail(resFull)))) }; return nil }()
	arithIr := func() any { if alTruthy(fullOk) { return nth(1, nth(0, alTail(resFull))) }; return nil }()
	simdIr := func() any { if alTruthy(fullOk) { return nth(3, nth(0, alTail(resFull))) }; return nil }()
	leafIr := func() any { if alTruthy(fullOk) { return nth(8, nth(0, alTail(resFull))) }; return nil }()
	selfGcIr := func() any { if alTruthy(fullOk) { return nth(9, nth(0, alTail(resFull))) }; return nil }()
	m3Checks := alAnd(
		fullOk,
		func() any {
			return alAnd(
				xaBeX64IrHasOpP(arithIr, 161),
				func() any {
					return alAnd(
						xaBeX64IrHasOpP(arithIr, 162),
						func() any {
							return alAnd(
								(!(alTruthy(xaBeX64IrHasOpP(arithIr, 105)))),
								func() any {
									return alAnd(
										xaBeX64IrHasOpP(simdIr, 110),
										func() any {
											return alAnd(
												xaBeX64IrHasOpP(simdIr, 105),
												func() any {
													return alAnd(
														(!(alTruthy(xaBeX64IrHasOpP(leafIr, 76)))),
														func() any {
															return alAnd(
																(!(alTruthy(xaBeX64IrHasOpP(leafIr, 28)))),
																func() any {
																	return alAnd(
																		xaBeX64IrHasOpP(m3Ir, 44),
																		func() any {
																			return alAnd(
																				xaBeX64IrHasOpP(m3Ir, 60),
																				func() any {
																					return alAnd(
																						xaBeX64IrHasOpP(m3Ir, 68),
																						func() any {
																							return alAnd(
																								xaBeX64IrHasLblRefP(m3Ir, "xpc_42_c"),
																								func() any {
																									return xaBeX64IrHasLblRefP(m3Ir, "xpc_42_t")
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
	peepOk := func() any {
		if alTruthy(fullOk) {
			p0 := xaPeepholeForMod(alHead(nth(0, alTail(resFull))), nth(1, alTail(resFull)))
			return (pairp(p0) && alEqual(alHead(p0), []any{0, "xfn_helper"}))
		} else {
			return nil
		}
	}()
	vbSrc := "(air-module vb_mod\n              (func vb_test ((x val)) -> (val)\n                (attrs (effects) (caps))\n                (block entry ((x val))\n                  (= (w i64) (l.val.bits x))\n                  (= (y val) (l.fix.word w) (attr tag0 t))\n                  (ret y))))"
	vbPr := xaAirParseStr(vbSrc)
	vbRes := func() any { if alTruthy(alHead(vbPr)) { return xaBeX64CompileFn(alHead(xaAirModFuncs(alTail(vbPr))), fnLblMap, map[any]any{}, cmod0, nil) }; return xaAirErr("vb parse failed") }()
	vbOk := alAnd(
		(!alTruthy(xaAirErrP(vbRes))),
		func() any {
			return alAnd(
				alHead(xaBeX64CheckIr(nth(0, alTail(vbRes)), nil, 0)),
				func() any {
					return (!(alTruthy(xaBeX64IrHasOpP(nth(0, alTail(vbRes)), 31))))
				},
			)
		},
	)
	csSrc := "(air-module cs_mod\n              (func cs_fn ((x val)) -> (val)\n                (attrs (effects read write alloc move hp) (caps))\n                (block entry ((x val))\n                  (= (me val) (h.const nil))\n                  (= (p val) (call.rt (sym rt_b_cons) me x))\n                  (= (r val) (call.rt (sym rt_b_cons) p me))\n                  (ret r))))"
	csPr := xaAirParseStr(csSrc)
	csFn0 := func() any { if alTruthy(alHead(csPr)) { return alHead(xaAirModFuncs(alTail(csPr))) }; return nil }()
	csBlk0 := func() any { if (csFn0 == nil) { return nil }; return xaAirVBlkAt(xaAirFnBlocks(csFn0), 0) }()
	csInsts := func() any {
		if (csBlk0 == nil) {
			return nil
		} else {
			return xaAirListToVec(
				[]any{
					xaAirMkInst([]any{[]any{"me", "val"}}, "l.clo.self", nil, nil, nil, nil),
					xaAirVInstAt(xaAirBlkInsts(csBlk0), 1),
					xaAirVInstAt(xaAirBlkInsts(csBlk0), 2),
				},
			)
		}
	}()
	csFn1 := func() any {
		if (csFn0 == nil) {
			return nil
		} else {
			return xaAirMkFn(
				xaAirFnName(csFn0),
				xaAirFnParams(csFn0),
				xaAirFnRets(csFn0),
				xaAirFnEffects(csFn0),
				xaAirFnCaps(csFn0),
				xaAirListToVec(
					[]any{
						xaAirMkBlk(
							0,
							"entry",
							xaAirBlkParams(csBlk0),
							csInsts,
							xaAirBlkTerm(csBlk0),
							xaAirBlkAttrs(csBlk0),
						),
					},
				),
				xaAirFnValtbl(csFn0),
				xaAirFnValord(csFn0),
				xaAirFnBlkidx(csFn0),
				xaAirFnAttrs(csFn0),
			)
		}
	}()
	csResFull := func() any { if (csFn1 == nil) { return xaAirErr("cs parse") }; return xaBeX64CompileFn(csFn1, fnLblMap, map[any]any{}, cmod0, nil) }()
	csResFast := func() any { if (csFn1 == nil) { return xaAirErr("cs parse") }; return xaBeX64CompileFn(csFn1, fnLblMap, map[any]any{}, cmod0, true) }()
	csOk := alAnd(
		(!alTruthy(xaAirErrP(csResFull))),
		func() any {
			return alAnd(
				(!alTruthy(xaAirErrP(csResFast))),
				func() any {
					return alAnd(
						xaBeX64IrHasPushiP(nth(0, alTail(csResFull))),
						func() any {
							return alAnd(
								xaBeX64IrHasPushiP(nth(0, alTail(csResFast))),
								func() any {
									return alAnd(
										xaBeX64IrHasR10CopyP(nth(0, alTail(csResFull))),
										func() any {
											return xaBeX64IrHasR10CopyP(nth(0, alTail(csResFast)))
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
	parCmod := makeXaCmod(
		xaCmodXcmcode(cmod0),
		xaCmodXcmcold(cmod0),
		xaCmodXcmid(cmod0),
		xaCmodXcmfuns(cmod0),
		xaCmodXcmfunord(cmod0),
		xaCmodXcmglobs(cmod0),
		xaCmodXcmglobord(cmod0),
		xaCmodXcmtops(cmod0),
		xaCmodXcmlams(cmod0),
		xaCmodXcmsyms(cmod0),
		xaCmodXcmsymord(cmod0),
		xaCmodXcmstrs(cmod0),
		xaCmodXcmstrord(cmod0),
		xaCmodXcmbigs(cmod0),
		xaCmodXcmbigord(cmod0),
		xaCmodXcmquos(cmod0),
		xaCmodXcmdata(cmod0),
		xaCmodXcminline(cmod0),
		xaCmodXcmlocals(cmod0),
		xaCmodXcmexports(cmod0),
		xaCmodXcmfixparams(cmod0),
		xaCmodXcmprof(cmod0),
		"_p2_",
		xaCmodXcmpure(cmod0),
		xaCmodXcmo2(cmod0),
	)
	parLblOk := alEqual(alHead(xaBeX64NewDataLbl("xjtbl_", []any{nil, nil, parCmod})), "_p2_xjtbl_1")
	negChk := xaBeX64CheckIr([]any{[]any{0, "xfn_bad"}, []any{21}}, true, 2)
	negOk := (alHead(negChk) == nil)
	h2Src := "(air-module h2_mod\n              (func h2_fn ((x val)) -> (val)\n                (attrs (effects) (caps))\n                (block entry ((x val))\n                  (= (c val) (h.const 576460752303423488))\n                  (= (w i64) (l.val.bits c))\n                  (= (s i64) (l.shl (i 1) w))\n                  (= (r i64) (l.rotr32 (i 305419896) w))\n                  (= (sm i64) (l.add s r))\n                  (= (sh i64) (l.shl sm (i 3)))\n                  (= (out val) (l.fix.word sh) (attr tag0 t))\n                  (ret out))))"
	h2Pr := xaAirParseStr(h2Src)
	h2Opt := func() any { if alTruthy(alHead(h2Pr)) { return xaAirOptLFn(alHead(xaAirModFuncs(alTail(h2Pr)))) }; return nil }()
	h2Res := func() any { if (h2Opt == nil) { return xaAirErr("h2 parse failed") }; return xaBeX64CompileFn(h2Opt, fnLblMap, map[any]any{}, cmod0, nil) }()
	h2Ok := alAnd(
		(!alTruthy(xaAirErrP(h2Res))),
		func() any {
			return alHead(xaBeX64CheckIr(nth(0, alTail(h2Res)), nil, 0))
		},
	)
	selfCountedOk := alAnd(fullOk, func() any { return xaBeX64IrHasPushiP(selfGcIr) })
	privSrc := "(air-module priv_mod\n              (attrs privileged)\n              (func rt_priv_test ((x i64)) -> (val)\n                (attrs (effects read hp) noguard (entry \"rt_alias_test\"))\n                (block entry ((x i64))\n                  (= (hp i64) (l.hp.get))\n                  (= (hl i64) (l.hl.get))\n                  (= (fp i64) (l.fp.get))\n                  (= (p0 ptr) (l.i64.to.ptr hp))\n                  (= (p1 ptr) (l.ptr.add p0 (i 16)))\n                  (= (p2 ptr) (l.ptr.add p1 x))\n                  (= (a0 i64) (l.ptr.to.i64 p2))\n                  (= (sa i64) (l.sym.addr (sym rt_val_t)))\n                  (= (sum0 i64) (l.add a0 hl))\n                  (= (sum1 i64) (l.add sum0 fp))\n                  (= (sum2 i64) (l.add sum1 sa))\n                  (l.hp.set hp)\n                  (l.hl.set hl)\n                  (= (out val) (l.val.from.i64 sum2))\n                  (ret out))))"
	privPr := xaAirParseStr(privSrc)
	privMod := func() any { if alTruthy(alHead(privPr)) { return alTail(privPr) }; return nil }()
	privNoprivErr := func() any { if (privMod == nil) { return nil }; return xaAirErrP(xaBeX64CompileMod(privMod, fnLblMap, cmod0, nil)) }()
	privResFull := func() any { if (privMod == nil) { return xaAirErr("priv parse") }; return xaBeX64CompileModOpts(privMod, fnLblMap, cmod0, nil, true) }()
	privResFast := func() any { if (privMod == nil) { return xaAirErr("priv parse") }; return xaBeX64CompileModOpts(privMod, fnLblMap, cmod0, true, true) }()
	privIrFull := func() any { if alTruthy(xaAirErrP(privResFull)) { return nil }; return alHead(nth(0, alTail(privResFull))) }()
	privIrFast := func() any { if alTruthy(xaAirErrP(privResFast)) { return nil }; return alHead(nth(0, alTail(privResFast))) }()
	privOk := alAnd(
		(!(privMod == nil)),
		func() any {
			return alAnd(
				privNoprivErr,
				func() any {
					return alAnd(
						(!alTruthy(xaAirErrP(privResFull))),
						func() any {
							return alAnd(
								(!alTruthy(xaAirErrP(privResFast))),
								func() any {
									return alAnd(
										xaBeX64IrHasLblDefP(privIrFull, "xfn_rt_priv_test"),
										func() any {
											return alAnd(
												xaBeX64IrHasLblDefP(privIrFull, "rt_alias_test"),
												func() any {
													return alAnd(
														xaBeX64IrHasLblDefP(privIrFast, "xfn_rt_priv_test"),
														func() any {
															return alAnd(
																xaBeX64IrHasLblDefP(privIrFast, "rt_alias_test"),
																func() any {
																	return alAnd(
																		(!(alTruthy(xaBeX64IrHasOpP(privIrFull, 70)))),
																		func() any {
																			return alAnd(
																				(!(alTruthy(xaBeX64IrHasOpP(privIrFast, 70)))),
																				func() any {
																					return alAnd(
																						xaBeX64IrHasLblRefP(privIrFull, "rt_val_t"),
																						func() any {
																							return alAnd(
																								xaBeX64IrHasLblRefP(privIrFast, "rt_val_t"),
																								func() any {
																									return alAnd(
																										alOr(
																											xaBeX64IrHasOpP(privIrFull, 11),
																											func() any {
																												return alOr(xaBeX64IrHasOpP(privIrFull, 14), func() any { return xaBeX64IrHasOpP(privIrFull, 148) })
																											},
																										),
																										func() any {
																											return alAnd(
																												alOr(
																													xaBeX64IrHasOpP(privIrFast, 11),
																													func() any {
																														return alOr(xaBeX64IrHasOpP(privIrFast, 14), func() any { return xaBeX64IrHasOpP(privIrFast, 148) })
																													},
																												),
																												func() any {
																													return alAnd(
																														alOr(xaBeX64IrHasOpP(privIrFull, 23), func() any { return xaBeX64IrHasOpP(privIrFull, 148) }),
																														func() any {
																															return alAnd(
																																alOr(xaBeX64IrHasOpP(privIrFast, 23), func() any { return xaBeX64IrHasOpP(privIrFast, 148) }),
																																func() any {
																																	return alAnd(
																																		xaBeX64IrHasMovRegP(privIrFull, 12),
																																		func() any {
																																			return alAnd(
																																				xaBeX64IrHasMovRegP(privIrFast, 12),
																																				func() any {
																																					return alAnd(
																																						xaBeX64IrHasMovRegP(privIrFull, 13),
																																						func() any {
																																							return alAnd(
																																								xaBeX64IrHasMovRegP(privIrFast, 13),
																																								func() any {
																																									return alAnd(
																																										xaBeX64IrHasSrcRegP(privIrFull, 5),
																																										func() any {
																																											return alAnd(
																																												xaBeX64IrHasSrcRegP(privIrFast, 5),
																																												func() any {
																																													return alAnd(
																																														alHead(xaBeX64CheckIrOpts(privIrFull, nil, 0, true)),
																																														func() any {
																																															return alHead(xaBeX64CheckIrOpts(privIrFast, nil, 0, true))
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
	m4bSysOk := (alEqual(xaBeX64SysNum("fchmod"), 91) &&
		alEqual(xaBeX64SysNum("prctl"), 157) &&
		alEqual(xaBeX64SysNum("accept4"), 288) &&
		alEqual(xaBeX64SysNum("prlimit64"), 302) &&
		alEqual(xaBeX64SysNum("seccomp"), 317) &&
		alEqual(xaBeX64SysNum("statx"), 332) &&
		alEqual(xaBeX64SysNum("close_range"), 436))
	m4bSrc := "(air-module m4b_x64_mod (attrs privileged)\n              (func m4b_alloca_only ((n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((n i64))\n                  (= (buf0 ptr) (l.alloca (i 24)))\n                  (= (buf1 ptr) (l.alloca (i 16)))\n                  (l.store (type i64) buf0 (i 0) n)\n                  (l.store (type i64) buf1 (i 0) (i 7))\n                  (= (v0 i64) (l.load (type i64) buf0 (i 0)))\n                  (= (v1 i64) (l.load (type i64) buf1 (i 0)))\n                  (= (a0 i64) (l.ptr.to.i64 buf0))\n                  (= (a1 i64) (l.ptr.to.i64 buf1))\n                  (= (s0 i64) (l.add v0 v1))\n                  (= (s1 i64) (l.xor a0 a1))\n                  (= (out i64) (l.add s0 s1))\n                  (ret out)))\n              (func m4b_flush_only ((p i64) (n i64)) -> (i64)\n                (attrs (effects sync) (caps))\n                (block entry ((p i64) (n i64))\n                  (l.icache.flush p n)\n                  (ret n)))\n              (func m4b_sys ((p i64)) -> (i64)\n                (attrs (effects read write trap div sync) (caps io))\n                (block entry ((p i64))\n                  (= (buf ptr) (l.alloca (i 256)))\n                  (= (bi i64) (l.ptr.to.i64 buf))\n                  (= (s0 i64) (l.sys (sym prctl) (i 0) (i 0) (i 0) (i 0) (i 0)))\n                  (= (s1 i64) (l.sys (sym statx) (i -100) p (i 0) (i 0) bi))\n                  (= (s2 i64) (l.sys (sym seccomp) (i 0) (i 0) (i 0)))\n                  (= (r0 i64) (l.add s0 s1))\n                  (= (out i64) (l.add r0 s2))\n                  (ret out))))"
	m4bPr := xaAirParseStr(m4bSrc)
	m4bMod := func() any { if alTruthy(alHead(m4bPr)) { return alTail(m4bPr) }; return nil }()
	m4bRes := func() any { if (m4bMod == nil) { return xaAirErr("m4b parse") }; return xaBeX64CompileModOpts(m4bMod, fnLblMap, cmod0, nil, true) }()
	m4bIrs := func() any { if alTruthy(xaAirErrP(m4bRes)) { return nil }; return nth(0, alTail(m4bRes)) }()
	m4bAlIr := func() any { if (m4bIrs == nil) { return nil }; return nth(0, m4bIrs) }()
	m4bFlIr := func() any { if (m4bIrs == nil) { return nil }; return nth(1, m4bIrs) }()
	m4bSyIr := func() any { if (m4bIrs == nil) { return nil }; return nth(2, m4bIrs) }()
	m4bOk := alAnd(
		m4bSysOk,
		func() any {
			return alAnd(
				(!(m4bMod == nil)),
				func() any {
					return alAnd(
						(!alTruthy(xaAirErrP(m4bRes))),
						func() any {
							return alAnd(
								xaBeX64IrHasOpP(m4bAlIr, 18),
								func() any {
									return alAnd(
										xaBeX64IrHasOpP(m4bAlIr, 14),
										func() any {
											return alAnd(
												alHead(xaBeX64CheckIrOpts(m4bAlIr, nil, 0, true)),
												func() any {
													return alAnd(
														(!(alTruthy(xaBeX64IrHasOpP(m4bFlIr, 18)))),
														func() any {
															return alAnd(
																alHead(xaBeX64CheckIrOpts(m4bFlIr, nil, 0, true)),
																func() any {
																	return alAnd(
																		xaBeX64IrHasOpP(m4bSyIr, 53),
																		func() any {
																			return alHead(xaBeX64CheckIrOpts(m4bSyIr, nil, 0, true))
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
	shFr := []any{
		alSym("x64-frame"),
		nil,
		nil,
		0,
		0,
		0,
		0,
		nil,
		nil,
		map[any]any{},
		-16,
		-24,
		-32,
		-40,
		48,
		48,
		map[any]any{},
		nil,
		map[any]any{},
		nil,
		0,
		0,
		map[any]any{},
		0,
		0,
		map[any]any{},
	}
	shVm := alPut(alPut(map[any]any{}, "b", 1), "a", 0)
	shLm := alPut(alPut(map[any]any{}, 1, "rax"), 0, "rcx")
	shIr := reverse(
		nth(
			0,
			xaBeX64EmitShift(
				57,
				57,
				"shl",
				"i64",
				alCons(alSym("gpr"), 0),
				[]any{alSym("var"), "a"},
				[]any{alSym("var"), "b"},
				shLm,
				shVm,
				shFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	shOk := alAnd(
		xaBeX64IrHasExactOpP(shIr, []any{1, 11, 0}),
		func() any {
			return alAnd(
				xaBeX64IrHasExactOpP(shIr, []any{1, 0, 1}),
				func() any {
					return xaBeX64IrHasExactOpP(shIr, []any{1, 1, 11})
				},
			)
		},
	)
	limOk := alAnd(
		xaBeX64MvOffOkP(7),
		func() any {
			return alAnd(
				(!alTruthy(xaBeX64MvOffOkP(8))),
				func() any {
					return alAnd(
						xaBeX64FpRetCountOkP(8),
						func() any {
							return alAnd(
								(!alTruthy(xaBeX64FpRetCountOkP(9))),
								func() any {
									return alAnd(
										xaBeX64ExtraArgSlotOkP(1023, alSym("gpr")),
										func() any {
											return alAnd(
												(!(alTruthy(xaBeX64ExtraArgSlotOkP(1024, alSym("gpr"))))),
												func() any {
													return alAnd(
														xaBeX64ExtraArgSlotOkP(1022, alSym("simd")),
														func() any {
															return (!(alTruthy(xaBeX64ExtraArgSlotOkP(1023, alSym("simd")))))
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
	sxVm := alPut(alPut(alPut(alPut(alPut(alPut(alPut(map[any]any{}, "r12", 6), "sp", 5), "r13", 4), "bp", 3), "v", 2), "i", 1), "b", 0)
	sxLm := alPut(alPut(alPut(alPut(alPut(alPut(alPut(map[any]any{}, 6, "r12"), 5, "rsp"), 4, "r13"), 3, "rbp"), 2, "rdx"), 1, "rcx"), 0, "rax")
	sxL64 := reverse(
		nth(
			0,
			xaBeX64EmitLoadx(
				alCons(alSym("gpr"), 2),
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 0},
				},
				"i64",
				sxLm,
				sxVm,
				shFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	sxL32 := reverse(
		nth(
			0,
			xaBeX64EmitLoadx(
				alCons(alSym("gpr"), 2),
				[]any{
					[]any{alSym("imm-type"), "i32"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 4},
					[]any{alSym("imm-i"), 0},
				},
				"i32",
				sxLm,
				sxVm,
				shFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	sxL8 := reverse(
		nth(
			0,
			xaBeX64EmitLoadx(
				alCons(alSym("gpr"), 2),
				[]any{
					[]any{alSym("imm-type"), "i8"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 1},
					[]any{alSym("imm-i"), 0},
				},
				"i8",
				sxLm,
				sxVm,
				shFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	sxS64 := reverse(
		nth(
			0,
			xaBeX64EmitStorex(
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 0},
					[]any{alSym("var"), "v"},
				},
				map[any]any{},
				sxLm,
				sxVm,
				shFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	sxS32 := reverse(
		nth(
			0,
			xaBeX64EmitStorex(
				[]any{
					[]any{alSym("imm-type"), "i32"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 4},
					[]any{alSym("imm-i"), 0},
					[]any{alSym("var"), "v"},
				},
				map[any]any{},
				sxLm,
				sxVm,
				shFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	sxS8 := reverse(
		nth(
			0,
			xaBeX64EmitStorex(
				[]any{
					[]any{alSym("imm-type"), "i8"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 1},
					[]any{alSym("imm-i"), 0},
					[]any{alSym("var"), "v"},
				},
				map[any]any{},
				sxLm,
				sxVm,
				shFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	sxRbp := reverse(
		nth(
			0,
			xaBeX64EmitLoadx(
				alCons(alSym("gpr"), 2),
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "bp"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 0},
				},
				"i64",
				sxLm,
				sxVm,
				shFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	sxR13 := reverse(
		nth(
			0,
			xaBeX64EmitLoadx(
				alCons(alSym("gpr"), 2),
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "r13"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 0},
				},
				"i64",
				sxLm,
				sxVm,
				shFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	sxRsp := reverse(
		nth(
			0,
			xaBeX64EmitLoadx(
				alCons(alSym("gpr"), 2),
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "sp"},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 0},
				},
				"i64",
				sxLm,
				sxVm,
				shFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	sxR12 := reverse(
		nth(
			0,
			xaBeX64EmitLoadx(
				alCons(alSym("gpr"), 2),
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "r12"},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 0},
				},
				"i64",
				sxLm,
				sxVm,
				shFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	sxD16 := reverse(
		nth(
			0,
			xaBeX64EmitLoadx(
				alCons(alSym("gpr"), 2),
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 16},
				},
				"i64",
				sxLm,
				sxVm,
				shFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	sxSd16 := reverse(
		nth(
			0,
			xaBeX64EmitStorex(
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 16},
					[]any{alSym("var"), "v"},
				},
				map[any]any{},
				sxLm,
				sxVm,
				shFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	sxOk := alAnd(
		xaBeX64IrHasExactOpP(sxL64, []any{44, 2, 0, 1}),
		func() any {
			return alAnd(
				(xaListLen(sxL64) == 1),
				func() any {
					return alAnd(
						xaBeX64IrHasExactOpP(sxL32, []any{120, 2, 0, 1}),
						func() any {
							return alAnd(
								(xaBeX64IrCountOp(sxL32, 34, 0) == 0),
								func() any {
									return alAnd(
										(xaBeX64IrCountOp(sxL32, 36, 0) == 0),
										func() any {
											return alAnd(
												xaBeX64IrHasExactOpP(sxL8, []any{40, 2, 0, 1}),
												func() any {
													return alAnd(
														xaBeX64IrHasExactOpP(sxS64, []any{45, 0, 1, 2}),
														func() any {
															return alAnd(
																(xaListLen(sxS64) == 1),
																func() any {
																	return alAnd(
																		xaBeX64IrHasExactOpP(sxS32, []any{43, 0, 1, 2}),
																		func() any {
																			return alAnd(
																				(xaListLen(sxS32) == 1),
																				func() any {
																					return alAnd(
																						xaBeX64IrHasExactOpP(sxS8, []any{41, 0, 1, 2}),
																						func() any {
																							return alAnd(
																								(xaListLen(sxS8) == 1),
																								func() any {
																									return alAnd(
																										xaBeX64IrHasExactOpP(sxRbp, []any{44, 2, 5, 1}),
																										func() any {
																											return alAnd(
																												xaBeX64IrHasExactOpP(sxR13, []any{44, 2, 13, 1}),
																												func() any {
																													return alAnd(
																														(!(alTruthy(xaBeX64IrHasOpP(sxRsp, 44)))),
																														func() any {
																															return alAnd(
																																xaBeX64IrHasOpP(sxRsp, 34),
																																func() any {
																																	return alAnd(
																																		(!(alTruthy(xaBeX64IrHasOpP(sxR12, 44)))),
																																		func() any {
																																			return alAnd(
																																				xaBeX64IrHasOpP(sxR12, 34),
																																				func() any {
																																					return alAnd(
																																						xaBeX64IrHasExactOpP(sxD16, []any{44, 2, 0, 1, 16}),
																																						func() any {
																																							return alAnd(
																																								xaBeX64IrHasExactOpP(sxSd16, []any{45, 0, 1, 2, 16}),
																																								func() any {
																																									return alAnd(
																																										alHead(xaBeX64CheckIrOpts(
																																											alCons([]any{0, "xfn_sx"}, xaAppendFast(sxRbp, []any{[]any{21}})),
																																											nil,
																																											0,
																																											true,
																																										)),
																																										func() any {
																																											return alHead(xaBeX64CheckIrOpts(
																																												alCons([]any{0, "xfn_sx"}, xaAppendFast(sxR13, []any{[]any{21}})),
																																												nil,
																																												0,
																																												true,
																																											))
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
	r3NogcOk := ((nth(3, xaBeX64RtAbi("rt_b_lt")) == nil) &&
		(nth(3, xaBeX64RtAbi("rt_b_gt")) == nil) &&
		(nth(3, xaBeX64RtAbi("rt_b_le")) == nil) &&
		(nth(3, xaBeX64RtAbi("rt_b_ge")) == nil) &&
		(nth(3, xaBeX64RtAbi("rt_b_num_eq")) == nil) &&
		(nth(3, xaBeX64RtAbi("rt_b_nth")) == nil) &&
		(nth(3, xaBeX64RtAbi("rt_f64_both")) == nil) &&
		(nth(3, xaBeX64RtAbi("rt_big_cmp_abs")) == nil) &&
		(nth(3, xaBeX64RtAbi("rt_el_core")) == nil) &&
		(nth(3, xaBeX64RtAbi("rt_ryu_ent_mv")) == nil) &&
		alEqual(nth(3, xaBeX64RtAbi("rt_b_int")), true) &&
		alEqual(nth(3, xaBeX64RtAbi("rt_b_f64_to_int")), true) &&
		alEqual(nth(3, xaBeX64RtAbi("rt_b_string_to_number")), true) &&
		alEqual(nth(3, xaBeX64RtAbi("rt_b_string_ref")), true) &&
		alEqual(nth(3, xaBeX64RtAbi("rt_b_elt")), true))
	r3Src := "(air-module r3_mod\n              (func r3_clz_leaf ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (z i64) (l.clz x))\n                  (ret z)))\n              (func r3_sel_leaf ((c b1) (a i64) (b i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((c b1) (a i64) (b i64))\n                  (= (s i64) (l.select c a b))\n                  (ret s)))\n              (func r3_load_leaf ((p ptr)) -> (i64)\n                (attrs (effects read) (caps))\n                (block entry ((p ptr))\n                  (= (v i64) (l.load (type i64) p (i 8)))\n                  (= (w i64) (l.shl v (i 2)))\n                  (ret w)))\n              (func r3_bswap_fallback ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (y i64) (l.bswap x))\n                  (ret y)))\n              (func r3_mem_ops ((d ptr) (s ptr) (n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr) (n i64))\n                  (l.memset d (i 65) n)\n                  (l.memcpy d s n)\n                  (ret n))))"
	r3Pr := xaAirParseStr(r3Src)
	r3Mod := func() any { if alTruthy(alHead(r3Pr)) { return alTail(r3Pr) }; return nil }()
	r3FnMap := func() any {
		m := map[any]any{}
		m_2 := alPut(m, "r3_clz_leaf", []any{"xfn_r3_clz", "xclo_r3_clz", 1})
		m_3 := alPut(m_2, "r3_sel_leaf", []any{"xfn_r3_sel", "xclo_r3_sel", 3})
		m_4 := alPut(m_3, "r3_load_leaf", []any{"xfn_r3_load", "xclo_r3_load", 1})
		m_5 := alPut(m_4, "r3_bswap_fallback", []any{"xfn_r3_bswap", "xclo_r3_bswap", 1})
		m_6 := alPut(m_5, "r3_mem_ops", []any{"xfn_r3_mem", "xclo_r3_mem", 3})
		return m_6
	}()
	r3Res := func() any { if (r3Mod == nil) { return xaAirErr("r3 parse") }; return xaBeX64CompileMod(r3Mod, r3FnMap, cmod0, nil) }()
	r3Irs := func() any { if alTruthy(xaAirErrP(r3Res)) { return nil }; return nth(0, alTail(r3Res)) }()
	r3ClzIr := func() any { if (r3Irs == nil) { return nil }; return nth(0, r3Irs) }()
	r3SelIr := func() any { if (r3Irs == nil) { return nil }; return nth(1, r3Irs) }()
	r3LoadIr := func() any { if (r3Irs == nil) { return nil }; return nth(2, r3Irs) }()
	r3BswIr := func() any { if (r3Irs == nil) { return nil }; return nth(3, r3Irs) }()
	r3MemIr := func() any { if (r3Irs == nil) { return nil }; return nth(4, r3Irs) }()
	selVm := alPut(alPut(alPut(map[any]any{}, "f", 2), "t", 1), "c", 0)
	selLmC := alPut(alPut(alPut(map[any]any{}, 2, "rdx"), 1, "rcx"), 0, "rax")
	selCAlias := reverse(
		nth(
			0,
			xaBeX64EmitSelect(
				alCons(alSym("gpr"), 0),
				[]any{alSym("var"), "c"},
				[]any{alSym("var"), "t"},
				[]any{alSym("imm-i"), 9},
				selLmC,
				selVm,
				shFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	selTAlias := reverse(
		nth(
			0,
			xaBeX64EmitSelect(
				alCons(alSym("gpr"), 1),
				[]any{alSym("var"), "c"},
				[]any{alSym("var"), "t"},
				[]any{alSym("imm-i"), 9},
				selLmC,
				selVm,
				shFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	selFAlias := reverse(
		nth(
			0,
			xaBeX64EmitSelect(
				alCons(alSym("gpr"), 2),
				[]any{alSym("var"), "c"},
				[]any{alSym("imm-i"), 4},
				[]any{alSym("var"), "f"},
				selLmC,
				selVm,
				shFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	selStrC := reverse(
		nth(
			0,
			xaBeX64EmitSelect(
				alCons(alSym("gpr"), 0),
				[]any{alSym("var"), "c"},
				[]any{alSym("imm-str"), "hi"},
				[]any{alSym("imm-nil")},
				selLmC,
				selVm,
				shFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	clzAlias := reverse(
		nth(
			0,
			xaBeX64EmitClzClean(
				alCons(alSym("gpr"), 0),
				[]any{alSym("var"), "c"},
				selLmC,
				selVm,
				shFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	r3Ok := alAnd(
		r3NogcOk,
		func() any {
			return alAnd(
				(!(r3Mod == nil)),
				func() any {
					return alAnd(
						(!alTruthy(xaAirErrP(r3Res))),
						func() any {
							return alAnd(
								xaBeX64CheckAllFnsIr(r3Irs, xaAirModFuncs(r3Mod)),
								func() any {
									return alAnd(
										xaBeX64IrHasOpP(r3ClzIr, 139),
										func() any {
											return alAnd(
												xaBeX64IrHasOpP(r3ClzIr, 33),
												func() any {
													return alAnd(
														(!(alTruthy(xaBeX64IrHasOpP(r3ClzIr, 18)))),
														func() any {
															return alAnd(
																xaBeX64IrHasExactOpP(clzAlias, []any{1, 11, 0}),
																func() any {
																	return alAnd(
																		xaBeX64IrHasExactOpP(clzAlias, []any{4, 0, 127}),
																		func() any {
																			return alAnd(
																				xaBeX64IrHasExactOpP(clzAlias, []any{139, 11, 11}),
																				func() any {
																					return alAnd(
																						xaBeX64IrHasExactOpP(clzAlias, []any{76, "ne", 0, 11}),
																						func() any {
																							return alAnd(
																								xaBeX64IrHasExactOpP(r3MemIr, []any{4, 0, 72340172838076673}),
																								func() any {
																									return alAnd(
																										xaBeX64IrHasOpP(r3MemIr, 37),
																										func() any {
																											return alAnd(
																												xaBeX64IrHasExactOpP(r3MemIr, []any{3, 7, 0, 0}),
																												func() any {
																													return alAnd(
																														xaBeX64IrHasOpP(r3MemIr, 39),
																														func() any {
																															return alAnd(
																																xaBeX64IrHasOpP(r3MemIr, 55),
																																func() any {
																																	return alAnd(
																																		xaBeX64IrHasOpP(r3MemIr, 54),
																																		func() any {
																																			return alAnd(
																																				xaBeX64IrHasOpP(r3SelIr, 76),
																																				func() any {
																																					return alAnd(
																																						(xaBeX64IrCountOp(r3SelIr, 5, 0) == 1),
																																						func() any {
																																							return alAnd(
																																								(!(alTruthy(xaBeX64IrHasOpP(r3SelIr, 7)))),
																																								func() any {
																																									return alAnd(
																																										(!(alTruthy(xaBeX64IrHasOpP(r3SelIr, 18)))),
																																										func() any {
																																											return alAnd(
																																												xaBeX64IrHasExactOpP(selCAlias, []any{28, 0, 0}),
																																												func() any {
																																													return alAnd(
																																														xaBeX64IrHasExactOpP(selCAlias, []any{76, "ne", 0, 1}),
																																														func() any {
																																															return alAnd(
																																																xaBeX64IrHasExactOpP(selTAlias, []any{76, "e", 1, 11}),
																																																func() any {
																																																	return alAnd(
																																																		xaBeX64IrHasExactOpP(selFAlias, []any{76, "ne", 2, 11}),
																																																		func() any {
																																																			return alAnd(
																																																				xaBeX64IrHasOpP(selStrC, 5),
																																																				func() any {
																																																					return alAnd(
																																																						(!(alTruthy(xaBeX64IrHasOpP(r3LoadIr, 18)))),
																																																						func() any {
																																																							return xaBeX64IrHasOpP(r3BswIr, 18)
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
	r4eSrc := "(air-module r4e_mod\n              (func r4e_mcp_imm ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 15))\n                  (ret (i 15))))\n              (func r4e_call_clo_fast ((c val) (a val)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync) (caps dyn))\n                (block entry ((c val) (a val))\n                  (= (r val) (call.clo c c a))\n                  (ret r))))"
	r4ePr := xaAirParseStr(r4eSrc)
	r4eMod := func() any { if alTruthy(alHead(r4ePr)) { return alTail(r4ePr) }; return nil }()
	r4eRes := func() any { if (r4eMod == nil) { return xaAirErr("r4e parse") }; return xaBeX64CompileMod(r4eMod, map[any]any{}, cmod0, nil) }()
	r4eIrs := func() any { if alTruthy(xaAirErrP(r4eRes)) { return nil }; return nth(0, alTail(r4eRes)) }()
	r4eMcpIr := func() any { if (r4eIrs == nil) { return nil }; return nth(0, r4eIrs) }()
	r4eCloIr := func() any { if (r4eIrs == nil) { return nil }; return nth(1, r4eIrs) }()
	r4eOk := alAnd(
		(!(r4eMod == nil)),
		func() any {
			return alAnd(
				(!alTruthy(xaAirErrP(r4eRes))),
				func() any {
					return alAnd(
						xaBeX64CheckAllFnsIr(r4eIrs, xaAirModFuncs(r4eMod)),
						func() any {
							return alAnd(
								(!(alTruthy(xaBeX64IrHasOpP(r4eMcpIr, 55)))),
								func() any {
									return alAnd(
										(!(alTruthy(xaBeX64IrHasOpP(r4eMcpIr, 54)))),
										func() any {
											return alAnd(
												xaBeX64IrHasOpP(r4eMcpIr, 2),
												func() any {
													return alAnd(
														xaBeX64IrHasOpP(r4eMcpIr, 3),
														func() any {
															return alAnd(
																xaBeX64IrHasOpP(r4eMcpIr, 135),
																func() any {
																	return alAnd(
																		xaBeX64IrHasOpP(r4eMcpIr, 136),
																		func() any {
																			return alAnd(
																				xaBeX64IrHasOpP(r4eMcpIr, 38),
																				func() any {
																					return alAnd(
																						xaBeX64IrHasOpP(r4eMcpIr, 39),
																						func() any {
																							return alAnd(
																								xaBeX64IrHasCmpImmP(r3MemIr, 64),
																								func() any {
																									return alAnd(
																										xaBeX64IrHasOpP(r3MemIr, 38),
																										func() any {
																											return alAnd(
																												xaBeX64IrHasExactOpP(r4eCloIr, []any{59, 11}),
																												func() any {
																													return xaBeX64IrHasExactOpP(r4eCloIr, []any{9, "rt_call_clo"})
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
	abiF64str := xaBeX64RtAbi("rt_f64_to_str_raw")
	r5Src := "(air-module r5_mod\n              (func r5_ops ((p ptr) (x i64) (y i64)) -> (i64)\n                (attrs (effects read write div) (caps))\n                (block entry ((p ptr) (x i64) (y i64))\n                  (l.store (type i64) p (i 8) (i 0))\n                  (= (w16 i16) (l.load (type i16) p (i 16)))\n                  (l.store (type i16) p (i 16) w16)\n                  (= (w32 i32) (l.trunc x))\n                  (= (w32e i64) (l.sext w32))\n                  (= (m5 i64) (l.mul x (i 5)))\n                  (= (a3 i64) (l.add y w32e))\n                  (= (negp b1) (l.lt x (i 0)))\n                  (= (neg64 i64) (l.zext negp))\n                  (= (s0 i64) (l.add m5 a3))\n                  (= (s1 i64) (l.add s0 neg64))\n                  (jump (loop_hdr s1)))\n                (block loop_hdr ((k i64)) (attrs loop-header)\n                  (= (k1 i64) (l.sub k (i 1)))\n                  (= (done b1) (l.eq k1 (i 0)))\n                  (br done (exit_b k1) (loop_hdr k1)))\n                (block exit_b ((res i64))\n                  (ret res)))\n              (func r5_f64_str ((f f64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((f f64))\n                  (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                  (ret s)))\n              (func r5_cret ((a0 val) (a1 val)) -> (val)\n                (attrs (effects read write move hp trap noreturn) (caps))\n                (block entry ((a0 val) (a1 val))\n                  (h.catch-ret a0 a1))))"
	r5Pr := xaAirParseStr(r5Src)
	r5Mod := func() any { if alTruthy(alHead(r5Pr)) { return alTail(r5Pr) }; return nil }()
	r5Res := func() any { if (r5Mod == nil) { return xaAirErr("r5 parse") }; return xaBeX64CompileMod(r5Mod, map[any]any{}, cmod0, nil) }()
	r5Irs := func() any { if alTruthy(xaAirErrP(r5Res)) { return nil }; return nth(0, alTail(r5Res)) }()
	r5OpsIr := func() any { if (r5Irs == nil) { return nil }; return nth(0, r5Irs) }()
	r5F64Ir := func() any { if (r5Irs == nil) { return nil }; return nth(1, r5Irs) }()
	r5CrIr := func() any { if (r5Irs == nil) { return nil }; return nth(2, r5Irs) }()
	tcAuwIdx := xaBeX64IrIndexExact(r5CrIr, []any{9, "rt_arena_unwind_to"}, 0)
	tcMvcIdx := xaBeX64IrIndexExact(r5CrIr, []any{71, 216, 11}, 0)
	tcMvmIdx := xaBeX64IrIndexExact(r5CrIr, []any{71, 224, 10}, 0)
	wbOnlyPr := xaAirParseStr("(air-module wb_only_x64\n                (func wb ((p val) (v val)) -> (val)\n                  (attrs (effects write) (caps))\n                  (block entry ((p val) (v val))\n                    (l.store.wb (type val) p (i 7) v)\n                    (ret p))))")
	wbOnlyRefs := func() any { if alTruthy(alHead(wbOnlyPr)) { return xaAirRtShakeScanModFns(xaAirModFuncs(alTail(wbOnlyPr)), nil) }; return nil }()
	r5Cmp0 := reverse(
		nth(
			0,
			xaBeX64EmitCmpB1(
				"l",
				alCons(alSym("gpr"), 0),
				[]any{alSym("var"), "b"},
				[]any{alSym("imm-i"), 0},
				sxLm,
				sxVm,
				shFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	r5Ok := alAnd(
		alEqual(nth(1, abiF64str), 1),
		func() any {
			return alAnd(
				(nth(2, abiF64str) == nil),
				func() any {
					return alAnd(
						alEqual(nth(3, abiF64str), true),
						func() any {
							return alAnd(
								(!(r5Mod == nil)),
								func() any {
									return alAnd(
										(!alTruthy(xaAirErrP(r5Res))),
										func() any {
											return alAnd(
												xaBeX64CheckAllFnsIr(r5Irs, xaAirModFuncs(r5Mod)),
												func() any {
													return alAnd(
														(tcAuwIdx >= 0),
														func() any {
															return alAnd(
																(tcAuwIdx < tcMvcIdx),
																func() any {
																	return alAnd(
																		(tcAuwIdx < tcMvmIdx),
																		func() any {
																			return alAnd(
																				xaAirRtInListP("rt_rem_slot", wbOnlyRefs),
																				func() any {
																					return alAnd(
																						xaBeX64IrHasExactOpP(r5Cmp0, []any{28, 0, 0}),
																						func() any {
																							return alAnd(
																								xaBeX64IrHasExactOpP(r5Cmp0, []any{140, "s", 0}),
																								func() any {
																									return alAnd(
																										xaBeX64IrHasExactOpP(r5Cmp0, []any{141, 0}),
																										func() any {
																											return alAnd(
																												xaBeX64IrHasOpP(r5OpsIr, 140),
																												func() any {
																													return alAnd(
																														xaBeX64IrHasOpP(r5OpsIr, 141),
																														func() any {
																															return alAnd(
																																(!(alTruthy(xaBeX64IrHasOpP(r5OpsIr, 31)))),
																																func() any {
																																	return alAnd(
																																		xaBeX64IrHasOpP(r5OpsIr, 142),
																																		func() any {
																																			return alAnd(
																																				xaBeX64IrHasOpP(r5OpsIr, 143),
																																				func() any {
																																					return alAnd(
																																						xaBeX64IrHasOpP(r5OpsIr, 144),
																																						func() any {
																																							return alAnd(
																																								xaBeX64IrHasOpP(r5OpsIr, 145),
																																								func() any {
																																									return alAnd(
																																										xaBeX64IrHasOpP(r5OpsIr, 148),
																																										func() any {
																																											return alAnd(
																																												xaBeX64IrHasExactOpP(r5OpsIr, []any{150, 224, 0}),
																																												func() any {
																																													return alAnd(
																																														xaBeX64IrHasOpP(r5OpsIr, 51),
																																														func() any {
																																															return alAnd(
																																																xaBeX64IrHasExactOpP(r5F64Ir, []any{9, "rt_f64_to_str_raw"}),
																																																func() any {
																																																	return alAnd(
																																																		(!(alTruthy(xaBeX64IrHasOpP(r5F64Ir, 80)))),
																																																		func() any {
																																																			return xaBeX64IrHasExactOpP(r5F64Ir, []any{150, 224, 0})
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
	bjPr := xaAirParseStr("(air-module bj_mod (attrs privileged)\n                     (func bj_bug ((a i64) (b i64)) -> (i64)\n                       (attrs (effects div) (caps))\n                       (block entry ((a i64) (b i64))\n                         (= (c b1) (l.lt a b))\n                         (jump (j c)))\n                       (block j ((p b1))\n                         (br p (exit c) (retry)))\n                       (block retry ()\n                         (= (t1 b1) (l.eq a a))\n                         (jump (j t1)))\n                       (block exit ((res b1))\n                         (= (z i64) (l.zext res))\n                         (ret z))))")
	bjMod := func() any { if alTruthy(alHead(bjPr)) { return alTail(bjPr) }; return func() any { panic(alCat("bj parse: ", alTail(bjPr))) }() }()
	bjFmap := alPut(map[any]any{}, "bj_bug", []any{"xfn_bj_bug", "xclo_bj_bug", 2})
	bjRes := xaBeX64CompileModOpts(bjMod, bjFmap, cmod0, nil, true)
	bjIr := func() any { if alTruthy(xaAirErrP(bjRes)) { return nil }; return nth(0, nth(0, alTail(bjRes))) }()
	biAndOk := (xaBeX64AndTestInfo(
		xaAirMkInst(
			[]any{[]any{"t", "i64"}},
			"l.and",
			[]any{[]any{alSym("var"), "x"}, []any{alSym("imm-i"), 7}},
			nil,
			nil,
			nil,
		),
		xaAirMkInst(
			[]any{[]any{"c", "b1"}},
			"l.eq",
			[]any{[]any{alSym("var"), "t"}, []any{alSym("imm-i"), -9223372036854775808}},
			nil,
			nil,
			nil,
		),
		alPut(map[any]any{}, "t", 1),
		map[any]any{},
		map[any]any{},
		nil,
	) == nil)
	biBjOk := (xaBeX64BoolJoinInfo(
		[]any{
			alSym("air-blk"),
			1,
			"j",
			[]any{[]any{"p", "i64", nil}},
			xaAirListToVec(
				[]any{
					xaAirMkInst(
						[]any{[]any{"q", "b1"}},
						"l.eq",
						[]any{[]any{alSym("var"), "p"}, []any{alSym("imm-i"), -9223372036854775808}},
						nil,
						nil,
						nil,
					),
				},
			),
			xaAirMkTerm(
				alSym("br"),
				[]any{
					[]any{alSym("var"), "q"},
					[]any{alSym("blk-ref"), "t", nil},
					[]any{alSym("blk-ref"), "f", nil},
				},
				nil,
				nil,
			),
			nil,
		},
		1,
		alPut(alPut(map[any]any{}, "q", 1), "p", 1),
	) == nil)
	flPeep := xaBeX64PeepRun(
		[]any{
			[]any{23, 0, 1},
			[]any{28, 0, 0},
			[]any{5, "e", 10},
			[]any{10, 3, 0},
			[]any{0, 10},
			[]any{76, "o", 2, 1},
		},
		alCons(alPut(map[any]any{}, 10, true), map[any]any{}),
		-1000000000,
		true,
		nil,
		nil,
		nil,
		nil,
		nil,
	)
	liveFlags := []any{
		[]any{22, 2, 3},
		[]any{4, 8, 0},
		[]any{7, 10},
		[]any{0, 9},
		[]any{21},
		[]any{0, 10},
		[]any{76, "b", 8, 9},
	}
	zeroLive := xaBeX64PeepRun(
		liveFlags,
		xaBeX64PeepLabelInfo(liveFlags, map[any]any{}, map[any]any{}),
		-1000000000,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
	)
	jumpDead := []any{
		[]any{4, 8, 0},
		[]any{7, 10},
		[]any{0, 9},
		[]any{21},
		[]any{0, 10},
		[]any{22, 2, 3},
		[]any{21},
	}
	zeroJump := xaBeX64PeepRun(
		jumpDead,
		xaBeX64PeepLabelInfo(jumpDead, map[any]any{}, map[any]any{}),
		-1000000000,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
	)
	zeroDead := xaBeX64PeepRun(
		[]any{[]any{4, 8, 0}, []any{1, 3, 2}, []any{28, 8, 8}, []any{21}},
		alCons(map[any]any{}, map[any]any{}),
		-1000000000,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
	)
	removedSink := []any{
		[]any{10, 7, 0},
		[]any{4, 11, 0},
		[]any{1, 8, 9},
		[]any{1, 10, 12},
		[]any{32, 6, 0},
		[]any{5, "e", 9},
		[]any{4, 0, 7},
		[]any{0, 9},
		[]any{21},
	}
	zeroThroughO2 := xaPeepholeO2(
		xaBeX64PeepRun(
			removedSink,
			xaBeX64PeepLabelInfo(removedSink, map[any]any{}, map[any]any{}),
			-1000000000,
			nil,
			nil,
			nil,
			nil,
			nil,
			nil,
		),
	)
	testAfterNop := []any{
		[]any{32, 6, 0},
		[]any{28, 6, 6},
		[]any{5, "e", 9},
		[]any{4, 0, 1},
		[]any{0, 9},
		[]any{21},
	}
	testThroughO2 := xaPeepholeO2(
		xaBeX64PeepRun(
			testAfterNop,
			alCons(map[any]any{}, map[any]any{}),
			-1000000000,
			nil,
			nil,
			nil,
			nil,
			nil,
			nil,
		),
	)
	testO2Tail := []any{[]any{5, "e", 9}, []any{4, 0, 1}, []any{0, 9}, []any{21}}
	leaCopy := xaBeX64PeepRun(
		[]any{[]any{14, 11, 2, 8}, []any{1, 2, 11}, []any{14, 11, 2, 8}, []any{21}},
		alCons(map[any]any{}, map[any]any{}),
		-1000000000,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
	)
	leaLive := []any{[]any{14, 11, 2, 8}, []any{1, 2, 11}, []any{14, 11, 11, 8}, []any{21}}
	pInv := xaBeX64PeepRun(
		[]any{
			[]any{5, "e", 10},
			[]any{7, 20},
			[]any{51},
			[]any{0, 9},
			[]any{0, 10},
			[]any{7, 11},
			[]any{0, 11},
			[]any{0, 20},
		},
		alCons(alPut(alPut(alPut(map[any]any{}, 20, true), 11, true), 10, true), map[any]any{}),
		-1000000000,
		true,
		nil,
		nil,
		nil,
		nil,
		nil,
	)
	pDmv := xaBeX64PeepRun(
		[]any{
			[]any{1, 3, 11},
			[]any{1, 3, 10},
			[]any{4, 1, 0},
			[]any{51},
			[]any{0, 10},
			[]any{14, 2, 3, 8},
			[]any{22, 2, 1},
		},
		alCons(alPut(map[any]any{}, 10, true), map[any]any{}),
		-1000000000,
		true,
		nil,
		nil,
		nil,
		nil,
		nil,
	)
	pAdd := xaBeX64PeepRun(
		[]any{
			[]any{11, 0, 16},
			[]any{11, 0, 7},
			[]any{1, 1, 3},
			[]any{12, 1, 5},
			[]any{2, 1, 1, 16},
			[]any{21},
		},
		alCons(map[any]any{}, map[any]any{}),
		-1000000000,
		true,
		nil,
		nil,
		nil,
		nil,
		nil,
	)
	sxSpVm := alPut(alPut(alPut(map[any]any{}, "v", 2), "i", 1), "b", 0)
	sxSpLm := alPut(alPut(alPut(map[any]any{}, 2, "rdx"), 1, []any{alSym("raw-slot"), 0}), 0, "rax")
	sxSpFr := []any{
		alSym("x64-frame"),
		nil,
		nil,
		0,
		0,
		0,
		0,
		nil,
		nil,
		alPut(map[any]any{}, 0, -16),
		-32,
		-48,
		-64,
		-80,
		96,
		96,
		map[any]any{},
		nil,
		map[any]any{},
		nil,
		0,
		0,
		map[any]any{},
		0,
		0,
		map[any]any{},
	}
	sxSpSt := reverse(
		nth(
			0,
			xaBeX64EmitStorex(
				[]any{
					[]any{alSym("imm-type"), "i32"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 4},
					[]any{alSym("imm-i"), 16},
					[]any{alSym("var"), "v"},
				},
				map[any]any{},
				sxSpLm,
				sxSpVm,
				sxSpFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	sxSpLd := reverse(
		nth(
			0,
			xaBeX64EmitLoadx(
				alCons(alSym("gpr"), 2),
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 16},
				},
				"i64",
				sxSpLm,
				sxSpVm,
				sxSpFr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	advOk := alAnd(
		(!alTruthy(xaAirErrP(bjRes))),
		func() any {
			return alAnd(
				xaBeX64IrHasOpP(bjIr, 140),
				func() any {
					return alAnd(
						biAndOk,
						func() any {
							return alAnd(
								biBjOk,
								func() any {
									return alAnd(
										alEqual(zeroLive, liveFlags),
										func() any {
											return alAnd(
												alEqual(zeroJump, alCons([]any{163, 8, 8}, alTail(jumpDead))),
												func() any {
													return alAnd(
														alEqual(zeroDead, []any{[]any{163, 8, 8}, []any{1, 3, 2}, []any{28, 8, 8}, []any{21}}),
														func() any {
															return alAnd(
																xaBeX64IrHasExactOpP(zeroThroughO2, []any{32, 6, 0}),
																func() any {
																	return alAnd(
																		alOr(
																			xaBeX64IrHasExactOpP(zeroThroughO2, []any{4, 11, 0}),
																			func() any {
																				return xaBeX64IrHasExactOpP(zeroThroughO2, []any{163, 11, 11})
																			},
																		),
																		func() any {
																			return alAnd(
																				(alEqual(testThroughO2, alCons([]any{32, 6, 0}, testO2Tail)) ||
																					alEqual(testThroughO2, alCons([]any{28, 6, 6}, testO2Tail)) ||
																					alEqual(testThroughO2, alCons([]any{32, 6, 0}, alCons([]any{28, 6, 6}, testO2Tail)))),
																				func() any {
																					return alAnd(
																						alEqual(leaCopy, []any{[]any{14, 2, 2, 8}, []any{14, 11, 2, 8}, []any{21}}),
																						func() any {
																							return alAnd(
																								alEqual(leaLive, xaBeX64PeepRun(
																									leaLive,
																									alCons(map[any]any{}, map[any]any{}),
																									-1000000000,
																									nil,
																									nil,
																									nil,
																									nil,
																									nil,
																									nil,
																								)),
																								func() any {
																									return alAnd(
																										xaBeX64IrHasExactOpP(flPeep, []any{28, 0, 0}),
																										func() any {
																											return alAnd(
																												xaBeX64IrHasExactOpP(pInv, []any{5, "ne", 20}),
																												func() any {
																													return alAnd(
																														(!(alTruthy(xaBeX64IrHasOpP(pInv, 7)))),
																														func() any {
																															return alAnd(
																																(!(alTruthy(xaBeX64IrHasExactOpP(pDmv, []any{1, 3, 11})))),
																																func() any {
																																	return alAnd(
																																		xaBeX64IrHasExactOpP(pDmv, []any{163, 1, 1}),
																																		func() any {
																																			return alAnd(
																																				xaBeX64IrHasExactOpP(pAdd, []any{11, 0, 23}),
																																				func() any {
																																					return alAnd(
																																						xaBeX64IrHasExactOpP(pAdd, []any{2, 1, 3, 11}),
																																						func() any {
																																							return alAnd(
																																								xaBeX64IrHasExactOpP(sxSpSt, []any{2, 11, 5, -16}),
																																								func() any {
																																									return alAnd(
																																										xaBeX64IrHasExactOpP(sxSpSt, []any{43, 0, 11, 2, 16}),
																																										func() any {
																																											return alAnd(
																																												(xaListLen(sxSpSt) == 2),
																																												func() any {
																																													return alAnd(
																																														xaBeX64IrHasExactOpP(sxSpLd, []any{2, 11, 5, -16}),
																																														func() any {
																																															return alAnd(
																																																xaBeX64IrHasExactOpP(sxSpLd, []any{44, 2, 0, 11, 16}),
																																																func() any {
																																																	return (xaListLen(sxSpLd) == 2)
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
	p2Src := "(air-module p2_opt_mod (attrs privileged)\n              (func p2_cmp_sel ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (c b1) (l.ult x (i 4)))\n                  (= (r i64) (l.select c x (i 4)))\n                  (ret r)))\n              (func p2_sib_ld ((b ptr) (i i64)) -> (i64)\n                (attrs (effects read) (caps))\n                (block entry ((b ptr) (i i64))\n                  (= (s i64) (l.shl i (i 3)))\n                  (= (p ptr) (l.ptr.add b s))\n                  (= (v i64) (l.load (type i64) p (i 0)))\n                  (ret v)))\n              (func p2_neg ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (r i64) (l.sub (i 0) x))\n                  (ret r))))"
	p2Pr := xaAirParseStr(p2Src)
	p2Mod := func() any { if alTruthy(alHead(p2Pr)) { return alTail(p2Pr) }; return nil }()
	p2Res := func() any { if (p2Mod == nil) { return xaAirErr("p2 parse") }; return xaBeX64CompileModOpts(p2Mod, map[any]any{}, cmod0, nil, true) }()
	p2Irs := func() any { if alTruthy(xaAirErrP(p2Res)) { return nil }; return nth(0, alTail(p2Res)) }()
	p2Cs := func() any { if (p2Irs == nil) { return nil }; return nth(0, p2Irs) }()
	p2Sl := func() any { if (p2Irs == nil) { return nil }; return nth(1, p2Irs) }()
	p2Ng := func() any { if (p2Irs == nil) { return nil }; return nth(2, p2Irs) }()
	p2DupCmp := xaBeX64PeepRun(
		[]any{
			[]any{10, 0, 10},
			[]any{5, "g", 1},
			[]any{10, 0, 10},
			[]any{5, "e", 2},
			[]any{21},
			[]any{0, 1},
			[]any{21},
			[]any{0, 2},
			[]any{21},
		},
		alCons(alPut(alPut(map[any]any{}, 1, true), 2, true), map[any]any{}),
		-1000000000,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
	)
	p2Lr := xaBeX64PeepRun(
		[]any{
			[]any{15, 0, "g_sym"},
			[]any{2, 0, 0, 0},
			[]any{148, 1, 2, 3, 3, 0},
			[]any{2, 1, 1, 8},
			[]any{21},
		},
		alCons(map[any]any{}, map[any]any{}),
		-1000000000,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
	)
	p2Lv := xaBeX64LivenessOpt(
		[]any{
			[]any{0, "xfn_lv"},
			[]any{1, 8, 7},
			[]any{10, 7, 4},
			[]any{140, "b", 9},
			[]any{141, 9},
			[]any{28, 9, 9},
			[]any{5, "ne", 1},
			[]any{14, 10, 7, 8},
			[]any{1, 0, 10},
			[]any{21},
			[]any{0, 1},
			[]any{4, 0, 0},
			[]any{21},
		},
	)
	p2FwdIr := xaBeX64Peephole(
		[]any{
			[]any{0, "xfn_fwd"},
			[]any{1, 1, 7},
			[]any{10, 6, 0},
			[]any{5, "e", 10},
			[]any{10, 6, 1},
			[]any{5, "e", 10},
			[]any{4, 0, 1},
			[]any{21},
			[]any{0, 10},
			[]any{10, 1, 7},
			[]any{1, 0, 1},
			[]any{21},
		},
		sxSpFr,
		nil,
		nil,
	)
	p2LoopIr := xaBeX64Peephole(
		[]any{
			[]any{0, "xfn_lp"},
			[]any{1, 1, 7},
			[]any{0, 20},
			[]any{10, 1, 0},
			[]any{5, "e", 21},
			[]any{12, 1, 1},
			[]any{7, 20},
			[]any{0, 21},
			[]any{1, 0, 1},
			[]any{21},
		},
		sxSpFr,
		nil,
		nil,
	)
	p2DblMov := xaBeX64Peephole(
		[]any{
			[]any{0, "xfn_dm"},
			[]any{1, 8, 9},
			[]any{3, 6, 0, 8},
			[]any{1, 8, 7},
			[]any{23, 8, 8},
			[]any{1, 0, 8},
			[]any{21},
		},
		sxSpFr,
		nil,
		nil,
	)
	p2DblLea := xaBeX64Peephole(
		[]any{
			[]any{0, "xfn_dl"},
			[]any{1, 8, 9},
			[]any{3, 6, 0, 8},
			[]any{14, 8, 7, 5},
			[]any{23, 8, 8},
			[]any{1, 0, 8},
			[]any{21},
		},
		sxSpFr,
		nil,
		nil,
	)
	p2Boom5 := xaBeX64Peephole(
		[]any{
			[]any{0, "xfn_b5"},
			[]any{1, 8, 7},
			[]any{3, 6, 0, 8},
			[]any{11, 8, 5},
			[]any{23, 8, 8},
			[]any{1, 0, 8},
			[]any{21},
		},
		sxSpFr,
		nil,
		nil,
	)
	p2Jmps := xaBeX64Peephole(
		[]any{
			[]any{0, "xfn_js"},
			[]any{1, 1, 7},
			[]any{10, 6, 0},
			[]any{5, "e", 30},
			[]any{1, 1, 2},
			[]any{8, 30},
			[]any{0, 30},
			[]any{1, 0, 1},
			[]any{21},
		},
		sxSpFr,
		nil,
		nil,
	)
	p2RiprR11 := xaBeX64LivenessOpt(
		[]any{
			[]any{0, "xfn_ripr_r11"},
			[]any{4, 11, 99},
			[]any{15, 8, "ext_g"},
			[]any{3, 8, 0, 7},
			[]any{1, 0, 11},
			[]any{21},
		},
	)
	p2RiprMv11 := xaBeX64LivenessOpt(
		[]any{
			[]any{0, "xfn_ripr_mv11"},
			[]any{4, 11, 42},
			[]any{1, 8, 11},
			[]any{17, "ext_g", 8},
			[]any{21},
		},
	)
	p2RiprChain11 := xaBeX64LivenessOpt(
		[]any{
			[]any{0, "xfn_ripr_chain11"},
			[]any{4, 11, 42},
			[]any{1, 9, 11},
			[]any{15, 10, "ext_g"},
			[]any{3, 10, 0, 9},
			[]any{21},
		},
	)
	p2RiprJc := []any{
		alPut(alPut(map[any]any{}, "xfn_ripr_mv11", true), "xfn_ripr_chain11", true),
		alPut(map[any]any{}, "ext_g", 140737488355328),
		4194304,
	}
	p2RiprJitMv := xaBeX64JitRwLoop(p2RiprMv11, p2RiprJc, 0, map[any]any{}, nil, nil)
	p2RiprJitCh := xaBeX64JitRwLoop(p2RiprChain11, p2RiprJc, 0, map[any]any{}, nil, nil)
	p2SetccLive := xaBeX64LivenessOpt(
		[]any{
			[]any{0, "xfn_setcc_live"},
			[]any{22, 7, 6},
			[]any{140, "l", 8},
			[]any{141, 8},
			[]any{10, 8, 0},
			[]any{6, "e", 10},
			[]any{1, 0, 8},
			[]any{21},
			[]any{0, 10},
			[]any{14, 0, 8, 5},
			[]any{21},
		},
	)
	p2SibSt := xaBeX64Peephole(
		[]any{
			[]any{0, "xfn_sib_st"},
			[]any{3, 5, -16, 7},
			[]any{45, 5, 8, 6, -16},
			[]any{2, 0, 5, -16},
			[]any{21},
		},
		sxSpFr,
		nil,
		nil,
	)
	p2OvlSt := xaBeX64Peephole(
		[]any{
			[]any{0, "xfn_ovl_st"},
			[]any{3, 5, -16, 7},
			[]any{3, 5, -20, 6},
			[]any{2, 0, 5, -16},
			[]any{21},
		},
		sxSpFr,
		nil,
		nil,
	)
	p2SibEsc := xaBeX64Peephole(
		[]any{
			[]any{0, "xfn_sib_esc"},
			[]any{3, 5, -16, 7},
			[]any{148, 8, 5, 9, 0, -16},
			[]any{3, 8, 0, 6},
			[]any{2, 0, 5, -16},
			[]any{21},
		},
		sxSpFr,
		nil,
		nil,
	)
	p2MvTcst := xaBeX64Peephole(
		[]any{
			[]any{0, "xfn_mv_tcst"},
			[]any{9, "rt_add2"},
			[]any{70, 10, 0},
			[]any{3, 10, 224, 7},
			[]any{150, 224, 0},
			[]any{21},
		},
		sxSpFr,
		nil,
		nil,
	)
	p2SwDropEt := xaBeX64SwBuildStub(
		alCons(alSym("direct"), alCons([]any{[]any{1, 7, 3}}, []any{7, "fn_other"})),
		alPut(map[any]any{}, 3, 7),
		61496,
		nil,
		nil,
	)
	peep2Ok := alAnd(
		(!(p2Mod == nil)),
		func() any {
			return alAnd(
				(!alTruthy(xaAirErrP(p2Res))),
				func() any {
					return alAnd(
						xaBeX64IrHasExactOpP(p2MvTcst, []any{150, 224, 0}),
						func() any {
							return alAnd(
								(p2SwDropEt == nil),
								func() any {
									return alAnd(
										xaBeX64IrHasOpP(p2Cs, 76),
										func() any {
											return alAnd(
												(!(alTruthy(xaBeX64IrHasOpP(p2Cs, 140)))),
												func() any {
													return alAnd(
														(!(alTruthy(xaBeX64IrHasOpP(p2Cs, 141)))),
														func() any {
															return alAnd(
																xaBeX64IrHasOpP(p2Sl, 44),
																func() any {
																	return alAnd(
																		(!(alTruthy(xaBeX64IrHasOpP(p2Sl, 34)))),
																		func() any {
																			return alAnd(
																				xaBeX64IrHasOpP(p2Ng, 61),
																				func() any {
																					return alAnd(
																						(xaBeX64IrCountOp(p2DupCmp, 10, 0) == 1),
																						func() any {
																							return alAnd(
																								xaBeX64IrHasExactOpP(p2Lr, []any{16, 0, "g_sym"}),
																								func() any {
																									return alAnd(
																										xaBeX64IrHasExactOpP(p2Lr, []any{44, 1, 2, 3, 8}),
																										func() any {
																											return alAnd(
																												(!(alTruthy(xaBeX64IrHasExactOpP(p2Lv, []any{1, 8, 7})))),
																												func() any {
																													return alAnd(
																														(!(alTruthy(xaBeX64IrHasOpP(p2Lv, 140)))),
																														func() any {
																															return alAnd(
																																xaBeX64IrHasExactOpP(p2Lv, []any{5, "b", 1}),
																																func() any {
																																	return alAnd(
																																		xaBeX64IrHasExactOpP(p2Lv, []any{14, 0, 7, 8}),
																																		func() any {
																																			return alAnd(
																																				xaBeX64IrHasExactOpP(p2Lv, []any{163, 0, 0}),
																																				func() any {
																																					return alAnd(
																																						xaBeX64IrHasExactOpP(p2FwdIr, []any{10, 7, 7}),
																																						func() any {
																																							return alAnd(
																																								(!(alTruthy(xaBeX64IrHasExactOpP(p2FwdIr, []any{1, 1, 7})))),
																																								func() any {
																																									return alAnd(
																																										xaBeX64IrHasExactOpP(p2LoopIr, []any{10, 1, 0}),
																																										func() any {
																																											return alAnd(
																																												xaBeX64IrHasExactOpP(p2LoopIr, []any{1, 1, 7}),
																																												func() any {
																																													return alAnd(
																																														xaBeX64IrHasExactOpP(p2DblMov, []any{148, 0, 8, 7, 0, 0}),
																																														func() any {
																																															return alAnd(
																																																xaBeX64IrHasExactOpP(p2DblLea, []any{148, 0, 8, 8, 0, 0}),
																																																func() any {
																																																	return alAnd(
																																																		xaBeX64IrHasExactOpP(p2Boom5, []any{148, 0, 8, 8, 0, 0}),
																																																		func() any {
																																																			return alAnd(
																																																				xaBeX64IrHasExactOpP(p2Jmps, []any{1, 0, 1}),
																																																				func() any {
																																																					return alAnd(
																																																						(!(alTruthy(xaBeX64IrHasOpP(p2RiprR11, 17)))),
																																																						func() any {
																																																							return alAnd(
																																																								(!(alTruthy(xaBeX64IrHasExactOpP(p2RiprMv11, []any{17, "ext_g", 11})))),
																																																								func() any {
																																																									return alAnd(
																																																										(!(alTruthy(xaBeX64IrHasExactOpP(p2RiprChain11, []any{17, "ext_g", 11})))),
																																																										func() any {
																																																											return alAnd(
																																																												pairp(nth(0, p2RiprJitMv)),
																																																												func() any {
																																																													return alAnd(
																																																														pairp(nth(0, p2RiprJitCh)),
																																																														func() any {
																																																															return alAnd(
																																																																xaBeX64IrHasExactOpP(p2SetccLive, []any{140, "l", 8}),
																																																																func() any {
																																																																	return alAnd(
																																																																		xaBeX64IrHasExactOpP(p2SetccLive, []any{141, 8}),
																																																																		func() any {
																																																																			return alAnd(
																																																																				xaBeX64IrHasExactOpP(p2SetccLive, []any{6, "ge", 10}),
																																																																				func() any {
																																																																					return alAnd(
																																																																						(!(alTruthy(xaBeX64IrHasOpP(p2SetccLive, 10)))),
																																																																						func() any {
																																																																							return alAnd(
																																																																								xaBeX64IrHasExactOpP(p2SibSt, []any{2, 0, 5, -16}),
																																																																								func() any {
																																																																									return alAnd(
																																																																										xaBeX64IrHasExactOpP(p2OvlSt, []any{2, 0, 5, -16}),
																																																																										func() any {
																																																																											return alAnd(
																																																																												xaBeX64IrHasExactOpP(p2SibEsc, []any{2, 0, 5, -16}),
																																																																												func() any {
																																																																													return alAnd(
																																																																														(xaBeX64PeepFoldLeaLoad([]any{14, 8, 5, -16}, []any{148, 8, 7, 8, 0, 0}) == nil),
																																																																														func() any {
																																																																															return xaBeX64InsRbpBelowP([]any{148, 8, 7, 5, 0, -16}, -8)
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
	r2St := xaBeX64R2Selftest()
	r2Ok := alEq(r2St, true)
	cg3St := xaBeX64Cg3Selftest()
	cg3Ok := alEq(cg3St, true)
	lepSt := xaBeX64LoadExtraParams(true, nil, sxSpFr, []any{nil, nil, cmod0})
	lepOk := xaBeX64IrHasExactOpP(nth(0, lepSt), []any{150, 200, 0})
	rawOk := alAnd(
		lepOk,
		func() any {
			return alAnd(xaBeX64RawStrAlignOkP(24), func() any { return xaBeX64BcloAlignOkP() })
		},
	)
	jitRes := xaBeX64JitSelftest(cmod0)
	jitOk := alEq(jitRes, true)
	simdSt := xaBeX64SimdSelftest()
	simdOk := alEq(simdSt, true)
	allOk := alAnd(
		abiOk,
		func() any {
			return alAnd(
				parsedOk,
				func() any {
					return alAnd(
						fullOk,
						func() any {
							return alAnd(
								fastOk,
								func() any {
									return alAnd(
										m3Checks,
										func() any {
											return alAnd(
												peepOk,
												func() any {
													return alAnd(
														vbOk,
														func() any {
															return alAnd(
																csOk,
																func() any {
																	return alAnd(
																		parLblOk,
																		func() any {
																			return alAnd(
																				negOk,
																				func() any {
																					return alAnd(
																						h2Ok,
																						func() any {
																							return alAnd(
																								selfCountedOk,
																								func() any {
																									return alAnd(
																										privOk,
																										func() any {
																											return alAnd(
																												m4bOk,
																												func() any {
																													return alAnd(
																														shOk,
																														func() any {
																															return alAnd(
																																limOk,
																																func() any {
																																	return alAnd(
																																		sxOk,
																																		func() any {
																																			return alAnd(
																																				r3Ok,
																																				func() any {
																																					return alAnd(
																																						r4eOk,
																																						func() any {
																																							return alAnd(
																																								r5Ok,
																																								func() any {
																																									return alAnd(
																																										advOk,
																																										func() any {
																																											return alAnd(
																																												peep2Ok,
																																												func() any {
																																													return alAnd(
																																														r2Ok,
																																														func() any {
																																															return alAnd(
																																																cg3Ok,
																																																func() any {
																																																	return alAnd(rawOk, func() any { return alAnd(jitOk, func() any { return simdOk }) })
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
	if alTruthy(allOk) {
		return xaAirOk(
			[]any{
				alSym("abi"),
				abiOk,
				alSym("full"),
				fullOk,
				alSym("fast"),
				fastOk,
				alSym("m3"),
				m3Checks,
				alSym("peephole"),
				peepOk,
				alSym("val-bits"),
				vbOk,
				alSym("clo-self"),
				csOk,
				alSym("par-lbl"),
				parLblOk,
				alSym("neg-caught"),
				negOk,
				alSym("h2-big-shift"),
				h2Ok,
				alSym("priv"),
				privOk,
				alSym("m4b"),
				m4bOk,
				alSym("shift-clobber"),
				shOk,
				alSym("limits"),
				limOk,
				alSym("sib-loadx-storex"),
				sxOk,
				alSym("r3"),
				r3Ok,
				alSym("r4e"),
				r4eOk,
				alSym("r5"),
				r5Ok,
				alSym("peep2"),
				peep2Ok,
				alSym("r2"),
				r2Ok,
				alSym("cg3"),
				cg3Ok,
				alSym("raw-data"),
				rawOk,
				alSym("jit"),
				jitOk,
				alSym("simd"),
				simdOk,
				alSym("n-funcs"),
				func() any { if alTruthy(fullOk) { return xaListLen(nth(0, alTail(resFull))) }; return 0 }(),
			},
		)
	} else {
		return xaAirErr(
			[]any{
				alSym("abi"),
				abiOk,
				alSym("parsed"),
				func() any { if alTruthy(parsedOk) { return true }; return alTail(pr) }(),
				alSym("full"),
				func() any { if alTruthy(xaAirErrP(resFull)) { return alTail(resFull) }; return fullOk }(),
				alSym("fast"),
				func() any { if alTruthy(xaAirErrP(resFast)) { return alTail(resFast) }; return fastOk }(),
				alSym("m3"),
				m3Checks,
				alSym("peephole"),
				peepOk,
				alSym("val-bits"),
				func() any { if alTruthy(xaAirErrP(vbRes)) { return alTail(vbRes) }; return vbOk }(),
				alSym("clo-self"),
				func() any { if alTruthy(xaAirErrP(csResFull)) { return alTail(csResFull) }; return csOk }(),
				alSym("par-lbl"),
				parLblOk,
				alSym("neg-caught"),
				negOk,
				alSym("h2-big-shift"),
				func() any { if alTruthy(xaAirErrP(h2Res)) { return alTail(h2Res) }; return h2Ok }(),
				alSym("priv"),
				func() any { if alTruthy(xaAirErrP(privResFull)) { return alTail(privResFull) }; return privOk }(),
				alSym("m4b"),
				func() any {
					if alTruthy(xaAirErrP(m4bRes)) {
						return alTail(m4bRes)
					} else if alTruthy(m4bOk) {
						return true
					} else {
						return []any{
							alSym("sys"),
							m4bSysOk,
							alSym("al18"),
							xaBeX64IrHasOpP(m4bAlIr, 18),
							alSym("al14"),
							xaBeX64IrHasOpP(m4bAlIr, 14),
							alSym("alchk"),
							xaBeX64CheckIrOpts(m4bAlIr, nil, 0, true),
							alSym("fl18"),
							xaBeX64IrHasOpP(m4bFlIr, 18),
							alSym("flchk"),
							xaBeX64CheckIrOpts(m4bFlIr, nil, 0, true),
							alSym("sy53"),
							xaBeX64IrHasOpP(m4bSyIr, 53),
							alSym("sychk"),
							xaBeX64CheckIrOpts(m4bSyIr, nil, 0, true),
						}
					}
				}(),
				alSym("shift-clobber"),
				shOk,
				alSym("limits"),
				limOk,
				alSym("sib-loadx-storex"),
				[]any{
					alSym("l64"),
					xaBeX64IrHasExactOpP(sxL64, []any{44, 2, 0, 1}),
					alSym("l64len"),
					xaListLen(sxL64),
					alSym("l32"),
					xaBeX64IrHasExactOpP(sxL32, []any{120, 2, 0, 1}),
					alSym("l32sh"),
					xaBeX64IrCountOp(sxL32, 34, 0),
					alSym("l32sa"),
					xaBeX64IrCountOp(sxL32, 36, 0),
					alSym("l8"),
					xaBeX64IrHasExactOpP(sxL8, []any{40, 2, 0, 1}),
					alSym("s64"),
					xaBeX64IrHasExactOpP(sxS64, []any{45, 0, 1, 2}),
					alSym("s32"),
					xaBeX64IrHasExactOpP(sxS32, []any{43, 0, 1, 2}),
					alSym("s8"),
					xaBeX64IrHasExactOpP(sxS8, []any{41, 0, 1, 2}),
					alSym("rbp"),
					xaBeX64IrHasExactOpP(sxRbp, []any{44, 2, 5, 1}),
					alSym("r13"),
					xaBeX64IrHasExactOpP(sxR13, []any{44, 2, 13, 1}),
					alSym("rsp"),
					[]any{(!(alTruthy(xaBeX64IrHasOpP(sxRsp, 44)))), xaBeX64IrHasOpP(sxRsp, 34)},
					alSym("r12"),
					[]any{(!(alTruthy(xaBeX64IrHasOpP(sxR12, 44)))), xaBeX64IrHasOpP(sxR12, 34)},
					alSym("d16"),
					xaBeX64IrHasExactOpP(sxD16, []any{44, 2, 0, 1, 16}),
					alSym("sd16"),
					xaBeX64IrHasExactOpP(sxSd16, []any{45, 0, 1, 2, 16}),
					alSym("chk1"),
					xaBeX64CheckIrOpts(
						alCons([]any{0, "xfn_sx"}, xaAppendFast(sxRbp, []any{[]any{21}})),
						nil,
						0,
						true,
					),
					alSym("chk2"),
					xaBeX64CheckIrOpts(
						alCons([]any{0, "xfn_sx"}, xaAppendFast(sxR13, []any{[]any{21}})),
						nil,
						0,
						true,
					),
				},
				alSym("r3"),
				func() any {
					if alTruthy(xaAirErrP(r3Res)) {
						return alTail(r3Res)
					} else if alTruthy(r3Ok) {
						return true
					} else {
						return []any{
							alSym("nogc"),
							r3NogcOk,
							alSym("chk"),
							xaBeX64CheckAllFnsIr(r3Irs, xaAirModFuncs(r3Mod)),
							alSym("clz"),
							[]any{xaBeX64IrHasOpP(r3ClzIr, 139), (!(alTruthy(xaBeX64IrHasOpP(r3ClzIr, 18))))},
							alSym("mem"),
							[]any{
								xaBeX64IrHasExactOpP(r3MemIr, []any{4, 0, 72340172838076673}),
								xaBeX64IrHasOpP(r3MemIr, 37),
								xaBeX64IrHasExactOpP(r3MemIr, []any{3, 7, 0, 0}),
								xaBeX64IrHasOpP(r3MemIr, 39),
								xaBeX64IrHasOpP(r3MemIr, 55),
								xaBeX64IrHasOpP(r3MemIr, 54),
							},
							alSym("sel"),
							[]any{
								xaBeX64IrHasOpP(r3SelIr, 76),
								xaBeX64IrCountOp(r3SelIr, 5, 0),
								(!(alTruthy(xaBeX64IrHasOpP(r3SelIr, 7)))),
								(!(alTruthy(xaBeX64IrHasOpP(r3SelIr, 18)))),
								xaBeX64IrHasExactOpP(selCAlias, []any{28, 0, 0}),
								xaBeX64IrHasExactOpP(selCAlias, []any{76, "ne", 0, 1}),
								xaBeX64IrHasExactOpP(selTAlias, []any{76, "e", 1, 11}),
								xaBeX64IrHasExactOpP(selFAlias, []any{76, "ne", 2, 11}),
								xaBeX64IrHasOpP(selStrC, 5),
							},
							alSym("frameless"),
							[]any{(!(alTruthy(xaBeX64IrHasOpP(r3LoadIr, 18)))), xaBeX64IrHasOpP(r3BswIr, 18)},
						}
					}
				}(),
				alSym("r4e"),
				func() any { if alTruthy(xaAirErrP(r4eRes)) { return alTail(r4eRes) }; return r4eOk }(),
				alSym("r5"),
				func() any { if alTruthy(xaAirErrP(r5Res)) { return alTail(r5Res) }; return r5Ok }(),
				alSym("peep2"),
				func() any { if alTruthy(xaAirErrP(p2Res)) { return alTail(p2Res) }; return peep2Ok }(),
				alSym("r2"),
				r2St,
				alSym("cg3"),
				cg3St,
				alSym("raw-data"),
				rawOk,
				alSym("jit"),
				jitRes,
				alSym("simd"),
				simdSt,
			},
		)
	}
}

