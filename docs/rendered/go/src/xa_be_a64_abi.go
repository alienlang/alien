// [Alien pure view (go) | 149 fns, 0 structs | 0 effectful]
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

// Return the 38 caller-saved AArch64 registers (x0..x15, d0..d7, d16..d29) clobbered across calls.
func xaBeA64CClobbers() XaBeA64StrList {
	return []any{
		"x0",
		"x1",
		"x2",
		"x3",
		"x4",
		"x5",
		"x6",
		"x7",
		"x8",
		"x9",
		"x10",
		"x11",
		"x12",
		"x13",
		"x14",
		"x15",
		"d0",
		"d1",
		"d2",
		"d3",
		"d4",
		"d5",
		"d6",
		"d7",
		"d16",
		"d17",
		"d18",
		"d19",
		"d20",
		"d21",
		"d22",
		"d23",
		"d24",
		"d25",
		"d26",
		"d27",
		"d28",
		"d29",
	}
}

// Identify runtime functions using the variadic `(x0=argc, x1=argv_ptr)` ABI rather than fixed arg regs.
func xaBeA64RtVariadicP(rtName string) bool {
	__xar_case_k := alLen(rtName)
	switch __xar_case_k {
	case 8:
		return (alEqual(rtName, "rt_b_vec") ||
			alEqual(rtName, "rt_b_add") ||
			alEqual(rtName, "rt_b_sub") ||
			alEqual(rtName, "rt_b_mul"))
	case 9:
		return alEqual(rtName, "rt_b_list")
	case 10:
		return (alEqual(rtName, "rt_b_print") ||
			alEqual(rtName, "rt_b_apply") ||
			alEqual(rtName, "rt_b_error"))
	case 11:
		return alEqual(rtName, "rt_b_append")
	case 12:
		return (alEqual(rtName, "rt_b_funcall") || alEqual(rtName, "rt_b_map_new"))
	case 13:
		return alEqual(rtName, "rt_b_fx_sub_v")
	case 14:
		return alEqual(rtName, "rt_b_print_err")
	case 18:
		return alEqual(rtName, "rt_b_string_append")
	case 19:
		return alEqual(rtName, "rt_b_xa_jit_sandbox")
	case 25:
		return alEqual(rtName, "rt_b_xa_jit_sandbox_stats")
	case 28:
		return alEqual(rtName, "rt_b_xa_jit_sandbox_isolated")
	default:
		return nil
	}
}

// Whitelist runtime helpers proven not to allocate or trigger GC so call.rt sites need no safepoint.
func xaBeA64RtNogcP(rtName string) bool {
	if (alTruthy(xaWordRtNogcP(rtName)) || alTruthy(xaAirFfiNogcP(rtName))) {
		return true
	} else {
		__xar_case_k := alLen(rtName)
		switch __xar_case_k {
		case 6:
			return alEqual(rtName, "rt_cmp")
		case 7:
			return (alEqual(rtName, "rt_b_eq") ||
				alEqual(rtName, "rt_b_lt") ||
				alEqual(rtName, "rt_b_gt") ||
				alEqual(rtName, "rt_b_le") ||
				alEqual(rtName, "rt_b_ge"))
		case 8:
			return (alEqual(rtName, "rt_b_not") ||
				alEqual(rtName, "rt_cmp_i") ||
				alEqual(rtName, "rt_b_len") ||
				alEqual(rtName, "rt_b_nth"))
		case 9:
			return (alEqual(rtName, "rt_b_fxor") ||
				alEqual(rtName, "rt_b_null") ||
				alEqual(rtName, "rt_b_vecp") ||
				alEqual(rtName, "rt_b_mapp") ||
				alEqual(rtName, "rt_b_pidp") ||
				alEqual(rtName, "rt_b_f64p"))
		case 10:
			return (alEqual(rtName, "rt_b_fx_lt") ||
				alEqual(rtName, "rt_b_fx_gt") ||
				alEqual(rtName, "rt_b_fx_le") ||
				alEqual(rtName, "rt_b_fx_ge") ||
				alEqual(rtName, "rt_b_fx_eq") ||
				alEqual(rtName, "rt_b_fxand") ||
				alEqual(rtName, "rt_b_fxxor") ||
				alEqual(rtName, "rt_b_fxshl") ||
				alEqual(rtName, "rt_b_fxshr") ||
				alEqual(rtName, "rt_b_pairp") ||
				alEqual(rtName, "rt_b_equal") ||
				alEqual(rtName, "rt_el_core"))
		case 11:
			return (alEqual(rtName, "rt_b_fx_add") ||
				alEqual(rtName, "rt_b_fx_sub") ||
				alEqual(rtName, "rt_b_fx_mul") ||
				alEqual(rtName, "rt_b_fx_div") ||
				alEqual(rtName, "rt_b_fx_mod") ||
				alEqual(rtName, "rt_b_slicep") ||
				alEqual(rtName, "rt_b_length") ||
				alEqual(rtName, "rt_b_f64_lt") ||
				alEqual(rtName, "rt_b_f64_gt") ||
				alEqual(rtName, "rt_b_f64_eq") ||
				alEqual(rtName, "rt_rem_slot") ||
				alEqual(rtName, "rt_b_num_eq") ||
				alEqual(rtName, "rt_f64_both"))
		case 12:
			return (alEqual(rtName, "rt_b_symbolp") ||
				alEqual(rtName, "rt_b_stringp") ||
				alEqual(rtName, "rt_b_numberp") ||
				alEqual(rtName, "rt_b_futurep") ||
				alEqual(rtName, "rt_b_u8_vecp") ||
				alEqual(rtName, "rt_b_vec_len") ||
				alEqual(rtName, "rt_b_map_len") ||
				alEqual(rtName, "rt_slice_chk") ||
				alEqual(rtName, "rt_b_map_has") ||
				alEqual(rtName, "rt_b_map_get") ||
				alEqual(rtName, "rt_f64_unbox") ||
				alEqual(rtName, "rt_crc32c_hw"))
		case 13:
			return (alEqual(rtName, "rt_b_fx_sub_v") ||
				alEqual(rtName, "rt_b_f64_vecp") ||
				alEqual(rtName, "rt_b_i64_vecp") ||
				alEqual(rtName, "rt_b_f32_vecp") ||
				alEqual(rtName, "rt_b_i32_vecp") ||
				alEqual(rtName, "rt_equal_bool") ||
				alEqual(rtName, "rt_b_slice_eq") ||
				alEqual(rtName, "rt_val_to_i64") ||
				alEqual(rtName, "rt_ryu_ent_mv") ||
				alEqual(rtName, "rt_ryu_format"))
		case 14:
			return (alEqual(rtName, "rt_b_functionp") ||
				alEqual(rtName, "rt_b_slice_len") ||
				alEqual(rtName, "rt_b_char_code") ||
				alEqual(rtName, "rt_b_slice_ref") ||
				alEqual(rtName, "rt_arena_enter") ||
				alEqual(rtName, "rt_big_cmp_abs"))
		case 15:
			return (alEqual(rtName, "rt_b_u8_vec_len") ||
				alEqual(rtName, "rt_b_u8_vec_ref") ||
				alEqual(rtName, "rt_b_u8_vec_sum") ||
				alEqual(rtName, "rt_str_range_eq") ||
				alEqual(rtName, "rt_b_bytes_byte") ||
				alEqual(rtName, "rt_b_unix_close"))
		case 16:
			return (alEqual(rtName, "rt_b_f64_vec_len") ||
				alEqual(rtName, "rt_b_i64_vec_len") ||
				alEqual(rtName, "rt_b_f32_vec_len") ||
				alEqual(rtName, "rt_b_i32_vec_len") ||
				alEqual(rtName, "rt_b_string_find") ||
				alEqual(rtName, "rt_b_i32_vec_ref") ||
				alEqual(rtName, "rt_b_u8_vec_find") ||
				alEqual(rtName, "rt_b_map_get_raw") ||
				alEqual(rtName, "rt_b_map_has_raw") ||
				alEqual(rtName, "rt_arena_exit_mv"))
		case 17:
			return (alEqual(rtName, "rt_b_char_code_at") ||
				alEqual(rtName, "rt_b_string_eq_at") ||
				alEqual(rtName, "rt_b_bytes_u32_at") ||
				alEqual(rtName, "rt_val_to_raw_i64") ||
				alEqual(rtName, "rt_w1d_in_nursery"))
		case 18:
			return (alEqual(rtName, "rt_b_string_length") ||
				alEqual(rtName, "rt_b_bytes_skip_ws") ||
				alEqual(rtName, "rt_arena_unwind_to") ||
				alEqual(rtName, "rt_b_recv_deadline") ||
				alEqual(rtName, "rt_b_f64_vec_sum_u") ||
				alEqual(rtName, "rt_b_f64_vec_dot_u"))
		case 19:
			return (alEqual(rtName, "rt_b_recv_stash_put") ||
				alEqual(rtName, "rt_b_shm_ring_close") ||
				alEqual(rtName, "rt_w1d_vec_writable"))
		case 20:
			return (alEqual(rtName, "rt_map_get_str_range") ||
				alEqual(rtName, "rt_b_map_get_sym_raw") ||
				alEqual(rtName, "rt_b_map_has_sym_raw") ||
				alEqual(rtName, "rt_b_bytes_find_byte") ||
				alEqual(rtName, "rt_b_recv_stash_take") ||
				alEqual(rtName, "rt_b_shm_ring_attach") ||
				alEqual(rtName, "rt_sha1_blocks_shani"))
		case 22:
			return alEqual(rtName, "rt_sha256_blocks_shani")
		case 24:
			return alEqual(rtName, "rt_arena_unwind_to_depth")
		case 25:
			return alEqual(rtName, "rt_b_bytes_find_non_ascii")
		case 28:
			return alEqual(rtName, "rt_b_bytes_find_html_special")
		default:
			return nil
		}
	}
}

// Length-bucketed O(1) lookup table for all fixed-arity AArch64 runtime helpers (0, 1, 2, 3, 4, or 7 args; -1 if unknown).
func xaBeA64RtFixedArity1(rtName any) any {
	if alTruthy(xaWordRtArity2P(rtName)) {
		return 2
	} else if alTruthy(xaWordRtArity1P(rtName)) {
		return 1
	} else if alTruthy(xaWordRtArity4P(rtName)) {
		return 4
	} else if alTruthy(xaWordRtArity3P(rtName)) {
		return 3
	} else if alTruthy(xaWordRtArity5P(rtName)) {
		return 5
	} else {
		__xar_case_k := alLen(rtName)
		switch __xar_case_k {
		case 6:
			if alEqual(rtName, "rt_neg") {
				return 1
			} else if alEqual(rtName, "rt_cmp") {
				return 2
			} else {
				return -1
			}
		case 7:
			if (alEqual(rtName, "rt_add2") ||
				alEqual(rtName, "rt_b_at") ||
				alEqual(rtName, "rt_b_eq") ||
				alEqual(rtName, "rt_b_ge") ||
				alEqual(rtName, "rt_b_gt") ||
				alEqual(rtName, "rt_b_le") ||
				alEqual(rtName, "rt_b_lt") ||
				alEqual(rtName, "rt_div2") ||
				alEqual(rtName, "rt_mod2") ||
				alEqual(rtName, "rt_mul2") ||
				alEqual(rtName, "rt_sub2")) {
				return 2
			} else {
				return -1
			}
		case 8:
			if (alEqual(rtName, "rt_alloc") ||
				alEqual(rtName, "rt_b_car") ||
				alEqual(rtName, "rt_b_cdr") ||
				alEqual(rtName, "rt_b_f64") ||
				alEqual(rtName, "rt_b_int") ||
				alEqual(rtName, "rt_b_len") ||
				alEqual(rtName, "rt_b_not") ||
				alEqual(rtName, "rt_b_str") ||
				alEqual(rtName, "rt_b_sym")) {
				return 1
			} else if (alEqual(rtName, "rt_b_elt") || alEqual(rtName, "rt_b_nth") || alEqual(rtName, "rt_cmp_i")) {
				return 2
			} else if alEqual(rtName, "rt_b_put") {
				return 3
			} else {
				return -1
			}
		case 9:
			if (alEqual(rtName, "rt_b_recv") || alEqual(rtName, "rt_b_self")) {
				return 0
			} else if (alEqual(rtName, "rt_b_caar") ||
				alEqual(rtName, "rt_b_cadr") ||
				alEqual(rtName, "rt_b_cdar") ||
				alEqual(rtName, "rt_b_cddr") ||
				alEqual(rtName, "rt_b_f64p") ||
				alEqual(rtName, "rt_b_mapp") ||
				alEqual(rtName, "rt_b_null") ||
				alEqual(rtName, "rt_b_pidp") ||
				alEqual(rtName, "rt_b_vecp")) {
				return 1
			} else if (alEqual(rtName, "rt_b_cons") ||
				alEqual(rtName, "rt_b_fxor") ||
				alEqual(rtName, "rt_b_pmap") ||
				alEqual(rtName, "rt_b_send")) {
				return 2
			} else {
				return -1
			}
		case 10:
			if (alEqual(rtName, "rt_b_force") ||
				alEqual(rtName, "rt_b_pairp") ||
				alEqual(rtName, "rt_f64_box")) {
				return 1
			} else if (alEqual(rtName, "rt_b_assoc") ||
				alEqual(rtName, "rt_b_equal") ||
				alEqual(rtName, "rt_b_fx_eq") ||
				alEqual(rtName, "rt_b_fx_ge") ||
				alEqual(rtName, "rt_b_fx_gt") ||
				alEqual(rtName, "rt_b_fx_le") ||
				alEqual(rtName, "rt_b_fx_lt") ||
				alEqual(rtName, "rt_b_fxand") ||
				alEqual(rtName, "rt_b_fxshl") ||
				alEqual(rtName, "rt_b_fxshr") ||
				alEqual(rtName, "rt_b_fxxor") ||
				alEqual(rtName, "rt_b_spawn")) {
				return 2
			} else if alEqual(rtName, "rt_b_slice") {
				return 3
			} else if alEqual(rtName, "rt_b_pfold") {
				return 4
			} else {
				return -1
			}
		case 11:
			if (alEqual(rtName, "rt_b_future") ||
				alEqual(rtName, "rt_b_length") ||
				alEqual(rtName, "rt_b_sha256") ||
				alEqual(rtName, "rt_b_slicep") ||
				alEqual(rtName, "rt_b_xa_try")) {
				return 1
			} else if (alEqual(rtName, "rt_b_f64_eq") ||
				alEqual(rtName, "rt_b_f64_gt") ||
				alEqual(rtName, "rt_b_f64_lt") ||
				alEqual(rtName, "rt_b_fx_add") ||
				alEqual(rtName, "rt_b_fx_div") ||
				alEqual(rtName, "rt_b_fx_mod") ||
				alEqual(rtName, "rt_b_fx_mul") ||
				alEqual(rtName, "rt_b_fx_sub") ||
				alEqual(rtName, "rt_b_member") ||
				alEqual(rtName, "rt_b_num_eq") ||
				alEqual(rtName, "rt_rem_slot")) {
				return 2
			} else if alEqual(rtName, "rt_call_clo") {
				return 3
			} else {
				return -1
			}
		case 12:
			if (alEqual(rtName, "rt_b_futurep") ||
				alEqual(rtName, "rt_b_map_len") ||
				alEqual(rtName, "rt_b_monitor") ||
				alEqual(rtName, "rt_b_numberp") ||
				alEqual(rtName, "rt_b_par_run") ||
				alEqual(rtName, "rt_b_reverse") ||
				alEqual(rtName, "rt_b_stringp") ||
				alEqual(rtName, "rt_b_symbolp") ||
				alEqual(rtName, "rt_b_u8_vecp") ||
				alEqual(rtName, "rt_b_vec_len") ||
				alEqual(rtName, "rt_f64_unbox")) {
				return 1
			} else if (alEqual(rtName, "rt_b_f64_add") ||
				alEqual(rtName, "rt_b_f64_div") ||
				alEqual(rtName, "rt_b_f64_mul") ||
				alEqual(rtName, "rt_b_f64_sub") ||
				alEqual(rtName, "rt_b_map_del") ||
				alEqual(rtName, "rt_b_map_get") ||
				alEqual(rtName, "rt_b_map_has") ||
				alEqual(rtName, "rt_b_vec_ref") ||
				alEqual(rtName, "rt_vref_f64s") ||
				alEqual(rtName, "rt_vref_i64s") ||
				alEqual(rtName, "rt_add2_fold") ||
				alEqual(rtName, "rt_sub2_fold") ||
				alEqual(rtName, "rt_mul2_fold")) {
				return 2
			} else if (alEqual(rtName, "rt_b_map_put") ||
				alEqual(rtName, "rt_b_vec_set") ||
				alEqual(rtName, "rt_slice_chk") ||
				alEqual(rtName, "rt_crc32c_hw")) {
				return 3
			} else if alEqual(rtName, "rt_alloc_clo") {
				return 4
			} else {
				return -1
			}
		case 13:
			if (alEqual(rtName, "rt_b_cli_args") ||
				alEqual(rtName, "rt_b_make_map") ||
				alEqual(rtName, "rt_b_sys_argv")) {
				return 0
			} else if (alEqual(rtName, "rt_arena_exit") ||
				alEqual(rtName, "rt_b_f32_vecp") ||
				alEqual(rtName, "rt_b_f64_sqrt") ||
				alEqual(rtName, "rt_b_f64_vecp") ||
				alEqual(rtName, "rt_b_i32_vecp") ||
				alEqual(rtName, "rt_b_i64_vecp") ||
				alEqual(rtName, "rt_b_map_keys") ||
				alEqual(rtName, "rt_b_sys_stat") ||
				alEqual(rtName, "rt_i64_to_val") ||
				alEqual(rtName, "rt_sb_longjmp") ||
				alEqual(rtName, "rt_u64_to_val") ||
				alEqual(rtName, "rt_val_to_i64")) {
				return 1
			} else if (alEqual(rtName, "rt_b_make_pid") ||
				alEqual(rtName, "rt_b_pmap_vec") ||
				alEqual(rtName, "rt_b_slice_eq") ||
				alEqual(rtName, "rt_b_sys_exec") ||
				alEqual(rtName, "rt_equal_bool")) {
				return 2
			} else if (alEqual(rtName, "rt_b_map_fold") || alEqual(rtName, "rt_ryu_format")) {
				return 3
			} else {
				return -1
			}
		case 14:
			if (alEqual(rtName, "rt_arena_enter") || alEqual(rtName, "rt_b_read_line")) {
				return 0
			} else if (alEqual(rtName, "rt_b_bytes_u32") ||
				alEqual(rtName, "rt_b_bytes_u64") ||
				alEqual(rtName, "rt_b_char_code") ||
				alEqual(rtName, "rt_b_functionp") ||
				alEqual(rtName, "rt_b_mmap_file") ||
				alEqual(rtName, "rt_b_proc_wait") ||
				alEqual(rtName, "rt_b_read_file") ||
				alEqual(rtName, "rt_b_slice_len") ||
				alEqual(rtName, "rt_b_sys_lstat") ||
				alEqual(rtName, "rt_b_sys_mkdir")) {
				return 1
			} else if (alEqual(rtName, "rt_b_map_merge") ||
				alEqual(rtName, "rt_b_slice_ref") ||
				alEqual(rtName, "rt_cstr_to_num") ||
				alEqual(rtName, "rt_str_append2")) {
				return 2
			} else if alEqual(rtName, "rt_b_substring") {
				return 3
			} else {
				return -1
			}
		case 15:
			if alEqual(rtName, "rt_b_sys_getcwd") {
				return 0
			} else if (alEqual(rtName, "rt_b_bytes_byte") ||
				alEqual(rtName, "rt_b_f64_to_int") ||
				alEqual(rtName, "rt_b_f64_to_str") ||
				alEqual(rtName, "rt_b_parse_lisp") ||
				alEqual(rtName, "rt_b_proc_spawn") ||
				alEqual(rtName, "rt_b_sys_unlink") ||
				alEqual(rtName, "rt_b_u8_vec_len") ||
				alEqual(rtName, "rt_b_u8_vec_sum") ||
				alEqual(rtName, "rt_b_unix_close") ||
				alEqual(rtName, "rt_f64_box_slow") ||
				alEqual(rtName, "rt_fbip_reverse")) {
				return 1
			} else if (alEqual(rtName, "rt_b_proc_write") ||
				alEqual(rtName, "rt_b_string_ref") ||
				alEqual(rtName, "rt_b_sys_rename") ||
				alEqual(rtName, "rt_b_u8_vec_ref") ||
				alEqual(rtName, "rt_b_unix_write") ||
				alEqual(rtName, "rt_b_write_file") ||
				alEqual(rtName, "rt_call_clo_vec")) {
				return 2
			} else if (alEqual(rtName, "rt_b_u8_vec_set") ||
				alEqual(rtName, "rt_fbip_map_put") ||
				alEqual(rtName, "rt_fbip_vec_set")) {
				return 3
			} else if (alEqual(rtName, "rt_clone_thread") || alEqual(rtName, "rt_str_range_eq")) {
				return 4
			} else {
				return -1
			}
		case 16:
			if (alEqual(rtName, "rt_arena_exit_mv") ||
				alEqual(rtName, "rt_b_sys_time_ns") ||
				alEqual(rtName, "rt_ffi_state_get")) {
				return 0
			} else if (alEqual(rtName, "rt_b_f32_vec_len") ||
				alEqual(rtName, "rt_b_f32_vec_sum") ||
				alEqual(rtName, "rt_b_f64_vec_len") ||
				alEqual(rtName, "rt_b_f64_vec_sum") ||
				alEqual(rtName, "rt_b_format_sexp") ||
				alEqual(rtName, "rt_b_i32_vec_len") ||
				alEqual(rtName, "rt_b_i32_vec_sum") ||
				alEqual(rtName, "rt_b_i64_vec_len") ||
				alEqual(rtName, "rt_b_i64_vec_sum") ||
				alEqual(rtName, "rt_b_sys_readdir") ||
				alEqual(rtName, "rt_b_unix_accept") ||
				alEqual(rtName, "rt_b_unix_listen") ||
				alEqual(rtName, "rt_ffi_state_set") ||
				alEqual(rtName, "rt_unwind_return")) {
				return 1
			} else if (alEqual(rtName, "rt_b_append_file") ||
				alEqual(rtName, "rt_b_f32_vec_add") ||
				alEqual(rtName, "rt_b_f32_vec_dot") ||
				alEqual(rtName, "rt_b_f32_vec_ref") ||
				alEqual(rtName, "rt_b_f64_vec_add") ||
				alEqual(rtName, "rt_b_f64_vec_dot") ||
				alEqual(rtName, "rt_b_f64_vec_mul") ||
				alEqual(rtName, "rt_b_f64_vec_ref") ||
				alEqual(rtName, "rt_b_hmac_sha256") ||
				alEqual(rtName, "rt_b_i32_vec_add") ||
				alEqual(rtName, "rt_b_i32_vec_dot") ||
				alEqual(rtName, "rt_b_i32_vec_ref") ||
				alEqual(rtName, "rt_b_i64_vec_ref") ||
				alEqual(rtName, "rt_b_map_get_raw") ||
				alEqual(rtName, "rt_b_map_has_raw") ||
				alEqual(rtName, "rt_b_node_listen") ||
				alEqual(rtName, "rt_b_string_join") ||
				alEqual(rtName, "rt_b_u8_vec_make")) {
				return 2
			} else if (alEqual(rtName, "rt_b_f32_vec_set") ||
				alEqual(rtName, "rt_b_f64_vec_set") ||
				alEqual(rtName, "rt_b_i32_vec_set") ||
				alEqual(rtName, "rt_b_i64_vec_set") ||
				alEqual(rtName, "rt_b_string_find") ||
				alEqual(rtName, "rt_b_u8_vec_find") ||
				alEqual(rtName, "rt_b_xa_jit_call")) {
				return 3
			} else {
				return -1
			}
		default:
			return xaBeA64RtFixedArity1G2(rtName)
		}
	}
}

// Dispatch group 2 of `xa-be-a64-rt-fixed-arity-1` covering the `17` through `27` arms, split out to
// respect the function size cap; it also holds the original fallback.
// local
func xaBeA64RtFixedArity1G2(rtName any) any {
	__xar_case_k := alLen(rtName)
	switch __xar_case_k {
	case 17:
		if (alEqual(rtName, "rt_b_bytes_concat") ||
			alEqual(rtName, "rt_b_recv_timeout") ||
			alEqual(rtName, "rt_b_sys_readlink") ||
			alEqual(rtName, "rt_b_unix_connect") ||
			alEqual(rtName, "rt_b_write_stdout") ||
			alEqual(rtName, "rt_f64_to_str_raw") ||
			alEqual(rtName, "rt_val_to_raw_i64")) {
			return 1
		} else if (alEqual(rtName, "rt_b_bytes_i64_at") ||
			alEqual(rtName, "rt_b_bytes_u32_at") ||
			alEqual(rtName, "rt_b_bytes_u64_at") ||
			alEqual(rtName, "rt_b_bytes_find_non_ascii") ||
			alEqual(rtName, "rt_b_char_code_at") ||
			alEqual(rtName, "rt_b_f32_vec_make") ||
			alEqual(rtName, "rt_b_i32_vec_make") ||
			alEqual(rtName, "rt_b_i64_vec_make")) {
			return 2
		} else if (alEqual(rtName, "rt_b_f64_vec_axpy") ||
			alEqual(rtName, "rt_b_node_connect") ||
			alEqual(rtName, "rt_b_string_eq_at")) {
			return 3
		} else {
			return -1
		}
	case 18:
		if (alEqual(rtName, "rt_b_recv_deadline") ||
			alEqual(rtName, "rt_b_recv_mbox_raw") ||
			alEqual(rtName, "rt_b_string_length") ||
			alEqual(rtName, "rt_b_f64_vec_sum_u")) {
			return 1
		} else if (alEqual(rtName, "rt_arena_unwind_to") ||
			alEqual(rtName, "rt_b_bytes_skip_ws") ||
			alEqual(rtName, "rt_b_f32_vec_scale") ||
			alEqual(rtName, "rt_b_f64_vec_scale") ||
			alEqual(rtName, "rt_b_write_elf_raw") ||
			alEqual(rtName, "rt_b_f64_vec_dot_u")) {
			return 2
		} else if alEqual(rtName, "rt_b_shm_ring_call") {
			return 3
		} else {
			return -1
		}
	case 19:
		if (alEqual(rtName, "rt_b_format_program") ||
			alEqual(rtName, "rt_b_map_from_pairs") ||
			alEqual(rtName, "rt_b_proc_read_line") ||
			alEqual(rtName, "rt_b_recv_stash_put") ||
			alEqual(rtName, "rt_b_shm_ring_close") ||
			alEqual(rtName, "rt_b_unix_read_line")) {
			return 1
		} else if (alEqual(rtName, "rt_str_range_to_str") || alEqual(rtName, "rt_str_range_to_sym")) {
			return 3
		} else if alEqual(rtName, "rt_jit_invoke_tramp") {
			return 7
		} else if alEqual(rtName, "rt_b_f64_vec_axpy_u") {
			return 2
		} else {
			return -1
		}
	case 20:
		if alEqual(rtName, "rt_b_recv_stash_take") {
			return 0
		} else if (alEqual(rtName, "rt_b_shm_ring_attach") ||
			alEqual(rtName, "rt_b_slice_to_string") ||
			alEqual(rtName, "rt_b_slice_to_symbol") ||
			alEqual(rtName, "rt_b_string_downcase") ||
			alEqual(rtName, "rt_b_f64_vec_scale_u")) {
			return 1
		} else if (alEqual(rtName, "rt_b_bytes_scan_atom") ||
			alEqual(rtName, "rt_b_map_get_sym_raw") ||
			alEqual(rtName, "rt_b_map_has_sym_raw")) {
			return 2
		} else if (alEqual(rtName, "rt_b_bytes_find_byte") ||
			alEqual(rtName, "rt_b_bytes_patch_u32") ||
			alEqual(rtName, "rt_ffi_f64_dot_ptr_u") ||
			alEqual(rtName, "rt_sha1_blocks_shani")) {
			return 3
		} else if alEqual(rtName, "rt_map_get_str_range") {
			return 4
		} else {
			return -1
		}
	case 21:
		if alEqual(rtName, "rt_b_sys_wall_seconds") {
			return 0
		} else if (alEqual(rtName, "rt_b_number_to_string") ||
			alEqual(rtName, "rt_b_string_to_number") ||
			alEqual(rtName, "rt_b_string_to_symbol") ||
			alEqual(rtName, "rt_b_symbol_to_string") ||
			alEqual(rtName, "rt_b_u8_vec_from_list")) {
			return 1
		} else if alEqual(rtName, "rt_b_bytes_write_file") {
			return 3
		} else {
			return -1
		}
	case 22:
		if (alEqual(rtName, "rt_b_f32_vec_from_list") ||
			alEqual(rtName, "rt_b_f64_vec_from_list") ||
			alEqual(rtName, "rt_b_i32_vec_from_list") ||
			alEqual(rtName, "rt_b_i64_vec_from_list")) {
			return 1
		} else if alEqual(rtName, "rt_fbip_f64_vec_axpy_u") {
			return 2
		} else if alEqual(rtName, "rt_sha256_blocks_shani") {
			return 3
		} else {
			return -1
		}
	case 23:
		if alEqual(rtName, "rt_b_unix_write_bounded") {
			return 3
		} else {
			return -1
		}
	case 24:
		if alEqual(rtName, "rt_arena_unwind_to_depth") {
			return 2
		} else {
			return -1
		}
	case 27:
		if alEqual(rtName, "rt_b_unix_read_line_bounded") {
			return 3
		} else {
			return -1
		}
	case 28:
		if alEqual(rtName, "rt_b_bytes_find_html_special") {
			return 2
		} else {
			return -1
		}
	default:
		return -1
	}
}

// Legacy alias forwarding to O(1) length-bucketed `xa-be-a64-rt-fixed-arity-1`.
func xaBeA64RtFixedArity2(rtName any) any {
	return xaBeA64RtFixedArity1(rtName)
}

// Build the AArch64 runtime ABI descriptor `(name arity variadic-p gc-p clobbers kind)`.
func xaBeA64RtAbi(rtName any) any {
	varP := xaBeA64RtVariadicP(rtName)
	arity := func() any { if alTruthy(varP) { return -1 }; return xaBeA64RtFixedArity1(rtName) }()
	gcP := (!alTruthy(xaBeA64RtNogcP(rtName)))
	clobs := xaBeA64CClobbers()
	kind := func() any { if alTruthy(varP) { return alSym("variadic") }; return alSym("fixed") }()
	return []any{rtName, arity, varP, gcP, clobs, kind}
}

// Map an AArch64 GPR name (`"x0"`..`"x30"`, `"sp"`) to register number 0..31, or -1.
func xaBeA64GprId(rname any) any {
	if (!stringp(rname)) {
		return -1
	} else {
		n := alLen(rname)
		if (n == 2) {
			c0 := alAt(rname, 0)
			c1 := alAt(rname, 1)
			if ((c0 == 120) && (c1 >= 48) && (c1 <= 57)) {
				return alWrap((c1 - 48))
			} else if ((c0 == 115) && (c1 == 112)) {
				return 31
			} else {
				return -1
			}
		} else if ((n == 3) && (alAt(rname, 0) == 120)) {
			c1 := alAt(rname, 1)
			c2 := alAt(rname, 2)
			if ((c1 == 49) && (c2 >= 48) && (c2 <= 57)) {
				return alWrap((10 + alWrap((c2 - 48))))
			} else if ((c1 == 50) && (c2 >= 48) && (c2 <= 57)) {
				return alWrap((20 + alWrap((c2 - 48))))
			} else if ((c1 == 51) && (c2 == 48)) {
				return 30
			} else {
				return -1
			}
		} else {
			return -1
		}
	}
}

// Map an AArch64 FP/SIMD register name (`"d0"`..`"d31"`) to register number 0..31, or -1.
func xaBeA64FprId(rname any) any {
	if (!stringp(rname)) {
		return -1
	} else {
		n := alLen(rname)
		if ((n == 2) && (alAt(rname, 0) == 100)) {
			c1 := alAt(rname, 1)
			if ((c1 >= 48) && (c1 <= 57)) {
				return alWrap((c1 - 48))
			} else {
				return -1
			}
		} else if ((n == 3) && (alAt(rname, 0) == 100)) {
			c1 := alAt(rname, 1)
			c2 := alAt(rname, 2)
			if ((c1 == 49) && (c2 >= 48) && (c2 <= 57)) {
				return alWrap((10 + alWrap((c2 - 48))))
			} else if ((c1 == 50) && (c2 >= 48) && (c2 <= 57)) {
				return alWrap((20 + alWrap((c2 - 48))))
			} else if ((c1 == 51) && ((c2 == 48) || (c2 == 49))) {
				return alWrap((30 + alWrap((c2 - 48))))
			} else {
				return -1
			}
		} else {
			return -1
		}
	}
}

// Frame descriptor (27-element vector, indices 0..26):
// (vec 'a64-frame counted-p frameless-p n-gc-ra max-stage-slots n-tot
//      stage-start saved-roots saved-raw-offs saved-rawsave-offs saved-fpsave-offs
//      raw-off-map tmp0-off tmp1-off tmp2-off tmp3-off total-below vrep-m has-simd live-m
//      prof-fid prof-off alloca-base alloca-map pos-after-prof xloc-map tier2-out-bytes)
// Frame accessor: whether the prologue writes a GC-scanned slot count at `[x29 - 8]`.
func xaBeA64FrCountedP(fr any) any {
	return alAt(fr, 1)
}

// Frame accessor: whether the leaf function omits `stp x29, x30` and stack frame allocation.
func xaBeA64FrFramelessP(fr any) any {
	return alAt(fr, 2)
}

// Frame accessor: number of RA-allocated GC spill slots plus saved callee-root slots.
func xaBeA64FrNGcRa(fr any) any {
	return alAt(fr, 3)
}

// Frame accessor: peak GC-rooted staging slots needed for variadic/closure calls, closures, or arena exits.
func xaBeA64FrMaxStage(fr any) any {
	return alAt(fr, 4)
}

// Frame accessor: total GC-scanned slots below `[x29 - 8]`, padded so `(1 + n-tot)` is even for 16B alignment.
func xaBeA64FrNTot(fr any) any {
	return alAt(fr, 5)
}

// Frame accessor: starting GC-slot index of the reusable call/closure staging area.
func xaBeA64FrStageStart(fr any) any {
	return alAt(fr, 6)
}

// Frame accessor: callee-saved GC-root GPR names (`x19..x22`) preserved by this function.
func xaBeA64FrSavedRoots(fr any) any {
	return alAt(fr, 7)
}

// Frame accessor: `(reg . fp-off)` save offsets for callee-saved root GPRs in uncounted frames.
func xaBeA64FrSavedRawOffs(fr any) any {
	return alAt(fr, 8)
}

// Frame accessor: `(reg . fp-off)` save offsets for raw callee-saved GPRs (`x23..x25`).
func xaBeA64FrSavedRawsave(fr any) any {
	return alAt(fr, 9)
}

// Frame accessor: `(reg . fp-off)` save offsets for callee-saved FP registers (`d8..d15`).
func xaBeA64FrSavedFpsave(fr any) any {
	return alAt(fr, 10)
}

// Frame accessor: map from RA raw/SIMD spill slot index to negative `x29` byte offset.
func xaBeA64FrRawMap(fr any) any {
	return alAt(fr, 11)
}

// Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp0.
func xaBeA64FrTmp0(fr any) any {
	return alAt(fr, 12)
}

// Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp1.
func xaBeA64FrTmp1(fr any) any {
	return alAt(fr, 13)
}

// Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp2.
func xaBeA64FrTmp2(fr any) any {
	return alAt(fr, 14)
}

// Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp3.
func xaBeA64FrTmp3(fr any) any {
	return alAt(fr, 15)
}

// Frame accessor: total 16B-aligned bytes subtracted from `sp` below saved `(x29, x30)`.
func xaBeA64FrTotBelow(fr any) any {
	return alAt(fr, 16)
}

// Frame accessor: map from vreg id to normalized representation (`"val"`, `"f64"`, `"simd"`, etc.).
func xaBeA64FrVrepM(fr any) any {
	return alAt(fr, 17)
}

// Frame accessor: whether any vreg uses 128-bit SIMD, forcing 16-byte Q-register saves/moves.
func xaBeA64FrHasSimd(fr any) any {
	return alAt(fr, 18)
}

// Frame accessor: lookup set of live vreg ids used to elide stores to dead parameters/destinations.
func xaBeA64FrLiveM(fr any) any {
	return alAt(fr, 19)
}

// Frame accessor: profiler function id from `(prof-fid N)`, or nil when unprofiled.
func xaBeA64FrProfFid(fr any) any {
	return alAt(fr, 20)
}

// Frame accessor: negative `x29` offset of the 8-byte `CNTVCT_EL0` entry timestamp slot.
func xaBeA64FrProfOff(fr any) any {
	return alAt(fr, 21)
}

// Frame accessor: lowest negative `x29` offset anchoring `l.alloca` raw stack buffers.
func xaBeA64FrAllocaBase(fr any) any {
	return alAt(fr, 22)
}

// Frame accessor: map from `l.alloca` destination vreg name to offset relative to `alloca-base`.
func xaBeA64FrAllocaMap(fr any) any {
	return alAt(fr, 23)
}

// Frame accessor: byte offset below `x29` immediately after spills and optional profiler slot.
func xaBeA64FrPosAfterProf(fr any) any {
	return alAt(fr, 24)
}

// Frame accessor: pre-resolved `vname -> xloc` operand map built once per function.
func xaBeA64FrXlocMap(fr any) any {
	return alAt(fr, 25)
}

// Frame accessor: bytes of the Tier-2 outgoing argument area reserved below the frame (0 for hand-built frames), so
// frame trimming never shrinks it.
func xaBeA64FrTier2OutBytes(fr any) any {
	if (alLen(fr) > 26) {
		return alAt(fr, 26)
	} else {
		return 0
	}
}

// Test whether an AIR attribute list has a truthy flag (bare attribute or `(key val)`).
func xaBeA64AttrFlagP(attrs any, key any) any {
	h := xaAirVGetAttr(attrs, key)
	if (h == nil) {
		return xaAirVHasAttrP(attrs, key)
	} else {
		return (!(alTail(h) == nil))
	}
}

// Validate that all switch arms have fixnum-sized integer keys and compute their `[min, max]` range.
func xaBeA64SwitchJtblScan(arms any, mn any, mx any, n any) any {
	if (arms == nil) {
		return []any{n, mn, mx}
	} else {
		key := xaAirVOpArg1(alHead(arms))
		if ((!numberp(key)) || f64p(key) || (!alTruthy(xaBeA64FixnumFits(key)))) {
			return nil
		} else {
			nmn := func() any { if ((mn == nil) || (key < mn)) { return key }; return mn }()
			nmx := func() any { if ((mx == nil) || (key > mx)) { return key }; return mx }()
			return xaBeA64SwitchJtblScan(alTail(arms), nmn, nmx, alWrap((n + 1)))
		}
	}
}

// Check if a switch qualifies for dense jump-table dispatch (>=4 integer arms, span <= 256, dense)
// and return its jump-table metadata.
func xaBeA64SwitchJtblInfo(args any, valtbl any) any {
	if (!pairp(args)) {
		return nil
	} else {
		opScrut := alHead(args)
		sty := xaAirVOpType(opScrut, valtbl)
		scrutValP := xaAirVTypeIsP(sty, "val")
		revRest := reverse(alTail(args))
		defBref := alHead(revRest)
		arms := reverse(alTail(revRest))
		sc := xaBeA64SwitchJtblScan(arms, nil, nil, 0)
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

// Find the maximum raw spill slot index across allocated vregs and mark which indices are 16B SIMD slots.
func xaBeA64ScanRawSlots(vregs any, i any, n any, locMap any, simdM any, maxIdx any) any {
	if (i >= n) {
		return alCons(simdM, maxIdx)
	} else {
		vr := alVecRef(vregs, i)
		vid := xaAirRaVregId(vr)
		rep := xaAirRaVregRep(vr)
		loc := xaBeA64RaLoc(locMap, vid)
		if ((!(loc == nil)) && alTruthy(xaAirRaRawSlotP(loc))) {
			sidx := nth(1, loc)
			nmax := func() any { if (sidx > maxIdx) { return sidx }; return maxIdx }()
			nsm := func() any { if alEqual(rep, "simd") { return alPut(simdM, sidx, true) }; return simdM }()
			return xaBeA64ScanRawSlots(vregs, alWrap((i + 1)), n, locMap, nsm, nmax)
		} else {
			return xaBeA64ScanRawSlots(vregs, alWrap((i + 1)), n, locMap, simdM, maxIdx)
		}
	}
}

// Detect whether any MIR vreg has `"simd"` representation so FPR moves preserve all 128 bits.
func xaBeA64VregsHasSimdP(vregs any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alEqual(xaAirRaVregRep(alVecRef(vregs, i)), "simd") {
		return true
	} else {
		return xaBeA64VregsHasSimdP(vregs, alWrap((i + 1)), n)
	}
}

// Partition raw spill slot indices 0..max into 16-byte SIMD slots and 8-byte scalar slots.
func xaBeA64SplitRawSlots(i int64, maxIdx int64, simdM any, s16Acc XaBeA64I64List, s8Acc XaBeA64I64List) struct{ Head XaBeA64I64List; Tail XaBeA64I64List } {
	if (i > maxIdx) {
		return struct{ Head XaBeA64I64List; Tail XaBeA64I64List }{Head: reverse(s16Acc), Tail: reverse(s8Acc)}
	} else if alHas(simdM, i) {
		return xaBeA64SplitRawSlots(alWrap((i + 1)), maxIdx, simdM, alCons(i, s16Acc), s8Acc)
	} else {
		return xaBeA64SplitRawSlots(alWrap((i + 1)), maxIdx, simdM, s16Acc, alCons(i, s8Acc))
	}
}

// Assign 16-byte-aligned negative `x29` offsets to SIMD spill slots.
func xaBeA64Map16bSlots(slots XaBeA64I64List, basePos int64, m XaBeA64SlotMap) XaBeA64SlotMap {
	if (slots == nil) {
		return m
	} else {
		npos := alWrap((basePos + 16))
		return xaBeA64Map16bSlots(alTail(slots), npos, alPut(m, alHead(slots), alWrap((0 - npos))))
	}
}

// Assign 8-byte negative `x29` offsets to scalar raw spill slots.
func xaBeA64Map8bSlots(slots XaBeA64I64List, basePos int64, m XaBeA64SlotMap) XaBeA64SlotMap {
	if (slots == nil) {
		return m
	} else {
		npos := alWrap((basePos + 8))
		return xaBeA64Map8bSlots(alTail(slots), npos, alPut(m, alHead(slots), alWrap((0 - npos))))
	}
}

// Extract callee-saved GC-root register names from RA's `saved-roots` descriptor list.
func xaBeA64ExtractRootRegs(savedRoots any, acc XaBeA64StrList) XaBeA64StrList {
	if (savedRoots == nil) {
		return reverse(acc)
	} else {
		it := alHead(savedRoots)
		r := func() any { if pairp(it) { return alTail(it) }; return it }()
		return xaBeA64ExtractRootRegs(alTail(savedRoots), alCons(r, acc))
	}
}

// Assign 8-byte negative `x29` save offsets to a list of callee-saved register names.
func xaBeA64MapSavedRegs(regs XaBeA64StrList, basePos int64, acc XaBeA64RegOffList) XaBeA64RegOffList {
	if (regs == nil) {
		return reverse(acc)
	} else {
		npos := alWrap((basePos + 8))
		return xaBeA64MapSavedRegs(alTail(regs), npos, alCons(alCons(alHead(regs), alWrap((0 - npos))), acc))
	}
}

// Count GPR versus FP/SIMD function parameters.
func xaBeA64CountParamsKinds(params any, gcnt int64, fcnt int64) XaBeA64I64Pair {
	if (params == nil) {
		return alCons(gcnt, fcnt)
	} else {
		pty := xaAirVParamType(alHead(params))
		rk := xaAirRaRepKind(xaAirRaNormRep(func() any { if (pty == nil) { return "val" }; return pty }()))
		if (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd"))) {
			return xaBeA64CountParamsKinds(alTail(params), gcnt, alWrap((fcnt + 1)))
		} else {
			return xaBeA64CountParamsKinds(alTail(params), alWrap((gcnt + 1)), fcnt)
		}
	}
}

// Count GPR versus FP/SIMD arguments to detect register-ABI overflow (>8 GPR or >8 FPR).
func xaBeA64CountArgsKinds(args any, gcnt int64, fcnt int64, valtbl any) XaBeA64I64Pair {
	if (args == nil) {
		return alCons(gcnt, fcnt)
	} else {
		oty := xaAirVOpType(alHead(args), valtbl)
		rk := xaAirRaRepKind(xaAirRaNormRep(func() any { if (oty == nil) { return "val" }; return oty }()))
		if (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd"))) {
			return xaBeA64CountArgsKinds(alTail(args), gcnt, alWrap((fcnt + 1)), valtbl)
		} else {
			return xaBeA64CountArgsKinds(alTail(args), alWrap((gcnt + 1)), fcnt, valtbl)
		}
	}
}

// Scan all blocks and terminators to determine if the function makes any call (disqualifying frameless leaves).
func xaBeA64FnHasAnyCallP(blks any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		ni := xaAirVNinsts(insts)
		term := xaAirBlkTerm(blk)
		tmOp := func() any { if (term == nil) { return "" }; return alStr(xaAirTermOp(term)) }()
		if (alTruthy(xaBeA64InstsHaveCallP(insts, 0, ni)) ||
			alEqual(tmOp, "tailcall.clo") ||
			alEqual(tmOp, "tailcall.rt") ||
			alEqual(tmOp, "h.catch-ret") ||
			(alEqual(tmOp, "trap") &&
				pairp(xaAirTermArgs(term)) &&
				alEqual(alStr(xaAirVOpArg1(alHead(xaAirTermArgs(term)))), "user"))) {
			return true
		} else {
			return xaBeA64FnHasAnyCallP(blks, alWrap((i + 1)), n)
		}
	}
}

// Check whether a block contains any `call.ext.raw` instruction.
func xaBeA64BlkHasRawExtP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alEqual(alStr(xaAirInstOp(xaAirVInstAt(insts, i))), "call.ext.raw") {
		return true
	} else {
		return xaBeA64BlkHasRawExtP(insts, alWrap((i + 1)), n)
	}
}

// Check whether any block in `blks` contains `call.ext.raw`.
func xaBeA64BlksHaveRawExtP(blks any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		insts := xaAirBlkInsts(xaAirVBlkAt(blks, i))
		if alTruthy(xaBeA64BlkHasRawExtP(insts, 0, xaAirVNinsts(insts))) {
			return true
		} else {
			return xaBeA64BlksHaveRawExtP(blks, alWrap((i + 1)), n)
		}
	}
}

// Return true when `air-fn` runs without an Alien TC (`no-tc` attr or `noguard` + `call.ext.raw`),
// so `ret` must never touch `[x28 + 224]`.
func xaBeA64FnNoTcP(airFn any) any {
	fattrs := xaAirFnAttrs(airFn)
	return alOr(
		xaAirVHasAttrP(fattrs, "no-tc"),
		func() any {
			return alAnd(
				xaAirVHasAttrP(fattrs, "noguard"),
				func() any {
					return func() any {
						blks := xaAirFnBlocks(airFn)
						return xaBeA64BlksHaveRawExtP(blks, 0, xaAirVNblks(blks))
					}()
				},
			)
		},
	)
}

// Check whether a block contains any call, allocation, write barrier, arena, catch, or memset op.
func xaBeA64InstsHaveCallP(insts any, i any, n any) any {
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
			alEqual(op, "call.ext") ||
			alEqual(op, "call.ext.raw") ||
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
			return xaBeA64InstsHaveCallP(insts, alWrap((i + 1)), n)
		}
	}
}

// Compute peak GC-rooted staging slots required by one instruction across a safepoint.
func xaBeA64InstStageNeed(ins any) any {
	op := alStr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	if (alEqual(op, "call.clo") || alEqual(op, "h.mv.call")) {
		return xaBeA64Max2(0, alWrap((xaListLen(args) - 1)))
	} else if alEqual(op, "call.rt") {
		rtName := xaAirVCalleeName(args)
		if (stringp(rtName) && alTruthy(xaBeA64RtVariadicP(rtName))) {
			return xaBeA64Max2(0, alWrap((xaListLen(args) - 1)))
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

// Compute GC-rooted staging slots required by `tailcall.clo`, variadic `tailcall.rt`, or user `trap`.
func xaBeA64TermStageNeed(term any) any {
	if (term == nil) {
		return 0
	} else {
		op := alStr(xaAirTermOp(term))
		args := xaAirTermArgs(term)
		if alEqual(op, "tailcall.clo") {
			return xaBeA64Max2(0, alWrap((xaListLen(args) - 1)))
		} else if alEqual(op, "tailcall.rt") {
			rtName := xaAirVCalleeName(args)
			if (stringp(rtName) && alTruthy(xaBeA64RtVariadicP(rtName))) {
				return xaBeA64Max2(0, alWrap((xaListLen(args) - 1)))
			} else {
				return 0
			}
		} else if alEqual(op, "trap") {
			if (pairp(args) && alEqual(alStr(xaAirVOpArg1(alHead(args))), "user")) {
				return xaBeA64Max2(0, alWrap((xaListLen(args) - 1)))
			} else {
				return 0
			}
		} else {
			return 0
		}
	}
}

// Compute the maximum staging slot requirement across a block's instructions.
func xaBeA64BlkMaxStage(insts any, i any, n any, mx any) any {
	if (i >= n) {
		return mx
	} else {
		need := xaBeA64InstStageNeed(xaAirVInstAt(insts, i))
		return xaBeA64BlkMaxStage(insts, alWrap((i + 1)), n, xaBeA64Max2(mx, need))
	}
}

// Compute the peak GC-rooted staging slot count across all blocks and terminators of a function.
func xaBeA64FnMaxStage(blks any, i any, n any, mx any) any {
	if (i >= n) {
		return mx
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		m1 := xaBeA64BlkMaxStage(insts, 0, xaAirVNinsts(insts), mx)
		m2 := xaBeA64TermStageNeed(xaAirBlkTerm(blk))
		return xaBeA64FnMaxStage(blks, alWrap((i + 1)), n, xaBeA64Max2(m1, m2))
	}
}

// Check whether a resolved parallel-copy move list references frame-relative scratch slots.
func xaBeA64MovsNeedTmpP(movs any) any {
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
					alEq(alHead(d), alSym("simd-tmp2")))) ||
			(pairp(s) &&
				(alEq(alHead(s), alSym("scratch-slot")) ||
					alEq(alHead(s), alSym("fp-tmp")) ||
					alEq(alHead(s), alSym("fp-tmp2")) ||
					alEq(alHead(s), alSym("simd-tmp")) ||
					alEq(alHead(s), alSym("simd-tmp2")))))
	}()) {
		return true
	} else {
		return xaBeA64MovsNeedTmpP(alTail(movs))
	}
}

// Check whether any RA parallel copy in the function requires frame scratch slots.
func xaBeA64ParcopiesNeedTmpP(pcs any) any {
	if (pcs == nil) {
		return nil
	} else if alTruthy(xaBeA64MovsNeedTmpP(nth(2, alHead(pcs)))) {
		return true
	} else {
		return xaBeA64ParcopiesNeedTmpP(alTail(pcs))
	}
}

// Detect terminators (>8 GPR / >=2 FP tailcalls, jump-table switches, MV ret) that may need `x29` scratch slots.
func xaBeA64TermMayUseTmpP(tm any, valtbl any) any {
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
								kc := xaBeA64CountArgsKinds(alTail(args), 0, 0, valtbl)
								return ((alHead(kc) > 8) || (alTail(kc) >= 2))
							}()
						},
					)
				},
			),
			func() any {
				return ((alEqual(op, "switch") &&
						pairp(args) &&
						((!(alEq(xaAirVOpTag(alHead(args)), alSym("var")))) ||
							(!(xaBeA64SwitchJtblInfo(args, valtbl) == nil)))) ||
					(alEqual(op, "ret") && (xaListLen(args) > 1)))
			},
		)
	}
}

// Check whether any block terminator in a function may require frame scratch slots.
func xaBeA64FnUsesTmpP(blks any, i any, n any, valtbl any) any {
	if (i >= n) {
		return nil
	} else {
		blk := xaAirVBlkAt(blks, i)
		if alTruthy(xaBeA64TermMayUseTmpP(xaAirBlkTerm(blk), valtbl)) {
			return true
		} else {
			return xaBeA64FnUsesTmpP(blks, alWrap((i + 1)), n, valtbl)
		}
	}
}

// Build a lookup set of vreg ids with valid live-interval starts (filtering unused params/defs).
func xaBeA64LiveVidsMap(ivs any, m any) any {
	if (ivs == nil) {
		return m
	} else {
		iv := alHead(ivs)
		s := xaAirRaIvStart(iv)
		return xaBeA64LiveVidsMap(
			alTail(ivs),
			func() any { if (s >= 0) { return alPut(m, xaAirRaIvVid(iv), true) }; return m }(),
		)
	}
}

// Single-pass scan for `(list max-stage has-call has-sw has-fp)` over all A64 blocks/instructions.
func xaBeA64ScanBlkFrame(insts any, i any, n any, mx any, hc any, hfp any) any {
	if (i >= n) {
		return []any{mx, hc, hfp}
	} else {
		ins := xaAirVInstAt(insts, i)
		op := xaBeA64OpStr(xaAirInstOp(ins))
		c0 := func() any { if (alLen(op) > 0) { return alAt(op, 0) }; return 0 }()
		if (c0 == 108) {
			c2 := func() any { if (alLen(op) > 2) { return alAt(op, 2) }; return 0 }()
			if ((c2 == 97) && alEqual(op, "l.alloc")) {
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, true, hfp)
			} else if ((c2 == 97) && alEqual(op, "l.alloc.fill")) {
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, xaBeA64Max2(mx, 1), true, hfp)
			} else if (((c2 == 115) && alEqual(op, "l.store.wb")) || ((c2 == 109) && alEqual(op, "l.memset"))) {
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, true, hfp)
			} else if ((c2 == 102) && alEqual(op, "l.fp.get")) {
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, hc, true)
			} else {
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, hc, hfp)
			}
		} else if (c0 == 99) {
			if (alEqual(op, "call") ||
				alEqual(op, "call.u") ||
				alEqual(op, "call.ext") ||
				alEqual(op, "call.ext.raw")) {
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, true, hfp)
			} else if alEqual(op, "call.clo") {
				need := xaBeA64Max2(0, alWrap((xaListLen(xaAirInstArgs(ins)) - 1)))
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, xaBeA64Max2(mx, need), true, hfp)
			} else if alEqual(op, "call.rt") {
				args := xaAirInstArgs(ins)
				rtName := xaAirVCalleeName(args)
				need := func() any { if (stringp(rtName) && alTruthy(xaBeA64RtVariadicP(rtName))) { return xaBeA64Max2(0, alWrap((xaListLen(args) - 1))) }; return 0 }()
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, xaBeA64Max2(mx, need), true, hfp)
			} else {
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, hc, hfp)
			}
		} else if (c0 == 104) {
			if alEqual(op, "h.mv.call") {
				need := xaBeA64Max2(0, alWrap((xaListLen(xaAirInstArgs(ins)) - 1)))
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, xaBeA64Max2(mx, need), true, hfp)
			} else if alEqual(op, "h.arena.exit") {
				need := func() any { if (xaListLen(xaAirInstDsts(ins)) > 1) { return xaListLen(xaAirInstArgs(ins)) }; return 0 }()
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, xaBeA64Max2(mx, need), true, hfp)
			} else if alEqual(op, "h.clo.new") {
				na := xaListLen(xaAirInstArgs(ins))
				if (na > 1) {
					return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, xaBeA64Max2(mx, na), true, hfp)
				} else {
					return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, hc, hfp)
				}
			} else if (alEqual(op, "h.arena.enter") || alEqual(op, "h.catch.enter")) {
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, true, hfp)
			} else {
				return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, hc, hfp)
			}
		} else {
			return xaBeA64ScanBlkFrame(insts, alWrap((i + 1)), n, mx, hc, hfp)
		}
	}
}

// Scan all blocks for peak staging slots, call presence, switch presence, and `l.fp.get` usage in one pass.
func xaBeA64ScanFnFrame(blks any, i any, n any, mx any, hc any, hsw any, hfp any) any {
	if (i >= n) {
		return []any{mx, hc, hsw, hfp}
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		r1 := xaBeA64ScanBlkFrame(insts, 0, xaAirVNinsts(insts), mx, hc, hfp)
		mx1 := nth(0, r1)
		hc1 := nth(1, r1)
		hfp1 := nth(2, r1)
		term := xaAirBlkTerm(blk)
		if (term == nil) {
			return xaBeA64ScanFnFrame(blks, alWrap((i + 1)), n, mx1, hc1, hsw, hfp1)
		} else {
			tmOp := xaBeA64OpStr(xaAirTermOp(term))
			if (alEqual(tmOp, "tailcall.clo") || alEqual(tmOp, "tailcall.rt")) {
				tneed := xaBeA64TermStageNeed(term)
				return xaBeA64ScanFnFrame(blks, alWrap((i + 1)), n, xaBeA64Max2(mx1, tneed), true, hsw, hfp1)
			} else if alEqual(tmOp, "trap") {
				targs := xaAirTermArgs(term)
				userP := (pairp(targs) && alEqual(xaBeA64OpStr(xaAirVOpArg1(alHead(targs))), "user"))
				tneed := func() any { if alTruthy(userP) { return xaBeA64Max2(0, alWrap((xaListLen(targs) - 1))) }; return 0 }()
				return xaBeA64ScanFnFrame(
					blks,
					alWrap((i + 1)),
					n,
					xaBeA64Max2(mx1, tneed),
					alOr(hc1, func() any { return userP }),
					hsw,
					hfp1,
				)
			} else if alEqual(tmOp, "h.catch-ret") {
				return xaBeA64ScanFnFrame(blks, alWrap((i + 1)), n, mx1, true, hsw, hfp1)
			} else if alEqual(tmOp, "switch") {
				return xaBeA64ScanFnFrame(blks, alWrap((i + 1)), n, mx1, hc1, true, hfp1)
			} else {
				return xaBeA64ScanFnFrame(blks, alWrap((i + 1)), n, mx1, hc1, hsw, hfp1)
			}
		}
	}
}

// Read a vreg's allocated location from the dense RA result, or a legacy fixture map.
func xaBeA64RaLoc(locs any, vid any) any {
	if vecp(locs) {
		if (vid == nil) {
			return nil
		} else {
			return alVecRef(locs, vid)
		}
	} else {
		return alGet(locs, vid)
	}
}

// Resolve static locations once in vreg order, including nil for unallocated registers.
// local
func xaBeA64BuildXlocs(vregs any, i any, n any, locs any, fr any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		vr := alVecRef(vregs, i)
		loc := xaBeA64RaLoc(locs, xaAirRaVregId(vr))
		xloc := func() any { if (loc == nil) { return nil }; return xaBeA64ResolveLocTyped(loc, alEqual(xaAirRaVregRep(vr), "simd"), fr) }()
		return xaBeA64BuildXlocs(vregs, alWrap((i + 1)), n, locs, fr, alCons(xloc, acc))
	}
}

// Compute the complete 16B-aligned AArch64 stack frame layout using a precomputed `(max-stage has-call has-sw has-fp)` scan.
func xaBeA64BuildFrameWithScan(airFn any, mfn any, raRes any, vrepM any, fscan any, forceFrameP any) any {
	blks := xaAirFnBlocks(airFn)
	nb := xaAirVNblks(blks)
	vregs := xaAirRaMfnVregs(mfn)
	nv := alLen(vregs)
	locMap := alOr(xaAirRaResLocVec(raRes), func() any { return xaAirRaResLocMap(raRes) })
	raCounted := xaAirRaResCountedP(raRes)
	raNgc := xaAirRaResNGcSlots(raRes)
	fscan1 := func() any { if (fscan == nil) { return xaBeA64ScanFnFrame(blks, 0, nb, 0, nil, nil, nil) }; return fscan }()
	maxStage := nth(0, fscan1)
	hasCall := nth(1, fscan1)
	hasSimd := xaBeA64VregsHasSimdP(vregs, 0, nv)
	liveM := xaBeA64LiveVidsMap(xaAirRaIvinfoIvs(xaAirRaResIvinfo(raRes)), map[any]any{})
	savedRoots := xaBeA64ExtractRootRegs(xaAirRaResSavedRoots(raRes), nil)
	savedRawsave := xaAirRaResSavedRawsave(raRes)
	savedFpsave := xaAirRaResSavedFpsave(raRes)
	kRoots := xaListLen(savedRoots)
	effCounted := alOr(raCounted, func() any { return (maxStage > 0) })
	effNgcRa := func() any { if alTruthy(effCounted) { return func() any { if alTruthy(raCounted) { return raNgc }; return kRoots }() }; return 0 }()
	nTot0 := func() any { if alTruthy(effCounted) { return alWrap((effNgcRa + maxStage)) }; return 0 }()
	nTot := func() any { if (alTruthy(effCounted) && (alMod(alWrap((1 + nTot0)), 2) == 1)) { return alWrap((nTot0 + 1)) }; return nTot0 }()
	stageStart := effNgcRa
	rscan := xaBeA64ScanRawSlots(vregs, 0, nv, locMap, map[any]any{}, -1)
	simdM := alHead(rscan)
	maxRawIdx := xaBeA64PlanMaxRaw(xaAirRaResSavePlan(raRes), alTail(rscan))
	hasRaw := (maxRawIdx >= 0)
	profH := xaAirVGetAttr(xaAirFnAttrs(airFn), "prof-fid")
	profFid := func() any { if ((!(profH == nil)) && numberp(alTail(profH))) { return alTail(profH) }; return nil }()
	allocaScan := xaAirRaScanAllocas(airFn)
	totalAllocaBytes := alHead(allocaScan)
	allocaOffsMap := alTail(allocaScan)
	hasAlloca := (totalAllocaBytes > 0)
	isrP := xaAirVHasAttrP(xaAirFnAttrs(airFn), "isr")
	t2Out := xaBeA64Tier2OutBytes(airFn)
	canFramelessBase := ((!alTruthy(forceFrameP)) &&
		(t2Out == 0) &&
		(!alTruthy(xaBeA64Tier2InP(airFn))) &&
		(!alTruthy(effCounted)) &&
		(!alTruthy(isrP)) &&
		(!alTruthy(hasCall)) &&
		(!alTruthy(hasSimd)) &&
		(savedRoots == nil) &&
		(savedRawsave == nil) &&
		(savedFpsave == nil) &&
		(!alTruthy(hasRaw)) &&
		(profFid == nil) &&
		(!alTruthy(hasAlloca)))
	framelessP := alAnd(
		canFramelessBase,
		func() any {
			return ((!alTruthy(xaBeA64ParcopiesNeedTmpP(xaAirRaResParcopies(raRes)))) &&
				(!(alTruthy(xaBeA64FnUsesTmpP(blks, 0, nb, xaAirFnValtbl(airFn))))))
		},
	)
	rsplit := func() any { if alTruthy(hasRaw) { return xaBeA64SplitRawSlots(0, maxRawIdx, simdM, nil, nil) }; return alCons(nil, nil) }()
	s16 := alHead(rsplit)
	s8 := alTail(rsplit)
	n16 := xaListLen(s16)
	n8 := xaListLen(s8)
	topUsed := alWrap((8 * alWrap((1 + nTot))))
	posAfter16 := func() any {
		if (n16 > 0) {
			first16 := xaBeA64AlignUp(topUsed, 16)
			return alWrap((first16 + alWrap((16 * n16))))
		} else {
			return topUsed
		}
	}()
	rmap0 := func() any { if (n16 > 0) { return xaBeA64Map16bSlots(s16, xaBeA64AlignUp(topUsed, 16), map[any]any{}) }; return map[any]any{} }()
	savedRawRegs := func() any {
		if alTruthy(effCounted) {
			return nil
		} else if alTruthy(isrP) {
			return xaAppendFast(
				savedRoots,
				[]any{
					"x16",
					"x17",
					"x1",
					"x2",
					"x3",
					"x4",
					"x5",
					"x6",
					"x7",
					"x8",
					"x9",
					"x10",
					"x11",
					"x12",
					"x13",
					"x14",
					"x15",
				},
			)
		} else {
			return savedRoots
		}
	}()
	savedRawOffs := xaBeA64MapSavedRegs(savedRawRegs, posAfter16, nil)
	posAfterRr := alWrap((posAfter16 + alWrap((8 * xaListLen(savedRawRegs)))))
	savedRawsaveOffs := xaBeA64MapSavedRegs(savedRawsave, posAfterRr, nil)
	posAfterRs := alWrap((posAfterRr + alWrap((8 * xaListLen(savedRawsave)))))
	savedFpsaveOffs := xaBeA64MapSavedRegs(savedFpsave, posAfterRs, nil)
	posAfterFs := alWrap((posAfterRs + alWrap((8 * xaListLen(savedFpsave)))))
	rmap1 := xaBeA64Map8bSlots(s8, posAfterFs, rmap0)
	posAfter8 := alWrap((posAfterFs + alWrap((8 * n8))))
	profOff := func() any { if (profFid == nil) { return 0 }; return alWrap((0 - alWrap((posAfter8 + 8)))) }()
	posAfterProf := func() any { if (profFid == nil) { return posAfter8 }; return alWrap((posAfter8 + 8)) }()
	tmpBase := xaBeA64AlignUp(posAfterProf, 16)
	tmp0Off := alWrap((0 - alWrap((tmpBase + 16))))
	tmp1Off := alWrap((0 - alWrap((tmpBase + 32))))
	tmp2Off := alWrap((0 - alWrap((tmpBase + 48))))
	tmp3Off := alWrap((0 - alWrap((tmpBase + 64))))
	allocaStartPos := xaBeA64AlignUp(alWrap((tmpBase + 64)), 16)
	allocaEndPos := xaBeA64AlignUp(alWrap((allocaStartPos + totalAllocaBytes)), 16)
	allocaBaseFpOff := func() any { if alTruthy(hasAlloca) { return alWrap((0 - allocaEndPos)) }; return 0 }()
	totalBelow := func() any {
		if alTruthy(framelessP) {
			return 0
		} else if alTruthy(hasAlloca) {
			return alWrap((allocaEndPos + t2Out))
		} else {
			return alWrap((xaBeA64AlignUp(alWrap((tmpBase + 64)), 16) + t2Out))
		}
	}()
	fr := []any{
		alSym("a64-frame"),
		effCounted,
		framelessP,
		effNgcRa,
		maxStage,
		nTot,
		stageStart,
		savedRoots,
		savedRawOffs,
		savedRawsaveOffs,
		savedFpsaveOffs,
		rmap1,
		tmp0Off,
		tmp1Off,
		tmp2Off,
		tmp3Off,
		totalBelow,
		vrepM,
		hasSimd,
		liveM,
		profFid,
		profOff,
		allocaBaseFpOff,
		allocaOffsMap,
		posAfterProf,
		nil,
		t2Out,
	}
	return alPut(fr, 25, xaBeA64BuildXlocs(vregs, 0, nv, locMap, fr, nil))
}

// Compute the complete 16B-aligned AArch64 stack frame layout: counted GC area, callee-saved
// roots/raw/FP regs, 16B SIMD + 8B raw spill offsets, tmp0..tmp3, prof slot, and l.alloca area.
func xaBeA64BuildFrameOpts(airFn any, mfn any, raRes any, vrepM any, forceFrameP any) any {
	return xaBeA64BuildFrameWithScan(airFn, mfn, raRes, vrepM, nil, forceFrameP)
}

// Build an AArch64 frame descriptor allowing optimistic frameless leaf emission.
func xaBeA64BuildFrame(airFn any, mfn any, raRes any, vrepM any) any {
	return xaBeA64BuildFrameOpts(airFn, mfn, raRes, vrepM, nil)
}

// Convert an RA location (reg name, gc-slot, raw/simd-slot, scratch/tmp) into a concrete AArch64 operand.
func xaBeA64ResolveLocTyped(loc any, simdP any, fr any) any {
	if stringp(loc) {
		gid := xaBeA64GprId(loc)
		if (gid >= 0) {
			return alCons(alSym("gpr"), gid)
		} else {
			fid := xaBeA64FprId(loc)
			if (fid >= 0) {
				return alCons(alSym("fpr"), fid)
			} else {
				panic(alCat("Unknown A64 register: ", loc))
			}
		}
	} else if pairp(loc) {
		tag := alHead(loc)
		if alEq(tag, alSym("gc-slot")) {
			return alCons(alSym("mem"), alWrap((-16 - alWrap((8 * nth(1, loc))))))
		} else if alEq(tag, alSym("raw-slot")) {
			off := alGet(xaBeA64FrRawMap(fr), nth(1, loc))
			if (off == nil) {
				panic(alCat("Missing raw-slot offset: ", alStr(nth(1, loc))))
			} else {
				return alCons(func() any { if alTruthy(simdP) { return alSym("mem-simd") }; return alSym("mem") }(), off)
			}
		} else if alEq(tag, alSym("simd-slot")) {
			off := alGet(xaBeA64FrRawMap(fr), nth(1, loc))
			if (off == nil) {
				panic(alCat("Missing simd-slot offset: ", alStr(nth(1, loc))))
			} else {
				return alCons(alSym("mem-simd"), off)
			}
		} else if alEq(tag, alSym("scratch-slot")) {
			return alCons(alSym("mem"), xaBeA64FrTmp0(fr))
		} else if alEq(tag, alSym("fp-tmp")) {
			return alCons(alSym("mem-16tmp"), xaBeA64FrTmp0(fr))
		} else if alEq(tag, alSym("fp-tmp2")) {
			return alCons(alSym("mem-16tmp"), xaBeA64FrTmp1(fr))
		} else if alEq(tag, alSym("simd-tmp")) {
			return alCons(alSym("mem-simd"), xaBeA64FrTmp0(fr))
		} else if alEq(tag, alSym("simd-tmp2")) {
			return alCons(alSym("mem-simd"), xaBeA64FrTmp1(fr))
		} else {
			panic(alCat("Unsupported A64 loc: ", formatSexp(loc)))
		}
	} else {
		panic(alCat("Invalid A64 loc: ", formatSexp(loc)))
	}
}

// Resolve an RA location to a non-SIMD concrete AArch64 operand.
func xaBeA64ResolveLoc(loc any, fr any) any {
	return xaBeA64ResolveLocTyped(loc, nil, fr)
}

// Compute the `x29` byte offset for counted GC slot `s`: `-16 - 8*s` (below `[x29 - 8]` slot count).
func xaBeA64GcSlotOff(s any) any {
	return alWrap((-16 - alWrap((8 * s))))
}

// Compute the `x29` byte offset for reusable GC staging slot `idx`.
func xaBeA64StageSlotOff(fr any, idx any) any {
	return xaBeA64GcSlotOff(alWrap((xaBeA64FrStageStart(fr) + idx)))
}

// Return the lowest `x29` offset of a reverse-staged argv array so `[argv + 8*j]` increases with `j`.
func xaBeA64StageArgvOff(fr any, argc any) any {
	return xaBeA64GcSlotOff(alWrap((xaBeA64FrStageStart(fr) + alWrap((argc - 1)))))
}

// State threaded through codegen: (list acc cold-acc cmod)
// Prepend one AArch64 IR instruction onto the hot code accumulator.
func xaBeA64Emit(ins any, st any) any {
	return alCons(alCons(ins, alHead(st)), alTail(st))
}

// Prepend one AArch64 IR instruction onto the out-of-line cold code accumulator.
func xaBeA64EmitCold(ins any, st any) any {
	t1 := alTail(st)
	return alCons(alHead(st), alCons(alCons(ins, alHead(t1)), alTail(t1)))
}

// Allocate a fresh numeric/local code label from `cmod` while preserving codegen accumulators.
func xaBeA64NewLbl(pfx any, st any) any {
	t1 := alTail(st)
	lp := xaCmodLabel(pfx, alHead(alTail(t1)))
	return alCons(alHead(lp), alCons(alHead(st), alCons(alHead(t1), alCons(alTail(lp), nil))))
}

// Allocate a unique parallel-safe static data label carrying the module's object prefix.
func xaBeA64NewDataLbl(pfx any, st any) any {
	t1 := alTail(st)
	lp := xaCmodNextId(alHead(alTail(t1)))
	cm1 := alTail(lp)
	return alCons(xaObjSym(pfx, alHead(lp), cm1), alCons(alHead(st), alCons(alHead(t1), alCons(cm1, nil))))
}

// Emit a 64-bit immediate load into `reg` directly onto codegen state.
func xaBeA64EmitImm64(reg any, val any, st any) any {
	return alCons(xaBeA64EmitImm64Onto(reg, val, alHead(st)), alTail(st))
}

// Emit `rd = rn + off` directly onto codegen state.
func xaBeA64EmitAddOff(rd any, rn any, off any, tmp any, st any) any {
	return alCons(xaBeA64EmitAddOffOnto(rd, rn, off, tmp, alHead(st)), alTail(st))
}

// Emit a typed load from `[rn + off]` directly onto codegen state.
func xaBeA64EmitLoadOff(wk any, rt any, rn any, off any, tmpHint any, st any) any {
	return alCons(xaBeA64EmitLoadOffOnto(wk, rt, rn, off, tmpHint, alHead(st)), alTail(st))
}

// Emit a typed store to `[rn + off]` directly onto codegen state.
func xaBeA64EmitStoreOff(wk any, rt any, rn any, off any, tmpHint any, st any) any {
	return alCons(xaBeA64EmitStoreOffOnto(wk, rt, rn, off, tmpHint, alHead(st)), alTail(st))
}

// Emit a logical bitmask operation (immediate or materialized via `tmp`) onto codegen state.
func xaBeA64EmitBitm(bmOp any, rrOp any, rd any, rn any, val any, tmp any, st any) any {
	return alCons(xaBeA64EmitBitmOpOnto(bmOp, rrOp, rd, rn, val, tmp, alHead(st)), alTail(st))
}

// Extract the GPR number (0..30) from a resolved operand, or -1 if memory/FPR.
func xaBeA64OpGprId(xloc any) any {
	if (pairp(xloc) && alEq(alHead(xloc), alSym("gpr"))) {
		return alTail(xloc)
	} else {
		return -1
	}
}

// Extract the FPR/SIMD register number (0..31) from a resolved operand, or -1 if memory/GPR.
func xaBeA64OpFprId(xloc any) any {
	if (pairp(xloc) && alEq(alHead(xloc), alSym("fpr"))) {
		return alTail(xloc)
	} else {
		return -1
	}
}

// Return the first candidate register id not in the forbidden list (defaulting to x8).
func xaBeA64PickTempLoop(cands XaBeA64I64List, forbid XaBeA64I64List) int64 {
	if (cands == nil) {
		return 8
	} else if alTruthy(xaBeA64InListP(alHead(cands), forbid)) {
		return xaBeA64PickTempLoop(alTail(cands), forbid)
	} else {
		return alHead(cands)
	}
}

// Scratch temps from caller-saved x8..x15, x0..x7 (never x16/x17/x18/x26..x31)
func xaBeA64PickGprTemp(forbid XaBeA64I64List) int64 {
	return xaBeA64PickTempLoop([]any{11, 12, 13, 14, 15, 8, 9, 10, 0, 1, 2, 3, 4, 5, 6, 7}, forbid)
}

// Pick a temporary caller-saved FPR outside the forbidden list (preferring d29..d22, never d30/d31).
func xaBeA64PickFprTemp(forbid XaBeA64I64List) int64 {
	return xaBeA64PickTempLoop([]any{29, 28, 27, 26, 25, 24, 23, 22, 0, 1, 2, 3, 4, 5}, forbid)
}

// Load a resolved GPR, any `x29`-relative slot (8 bytes, the low lane of a 16-byte `mem-simd`/`mem-16tmp` slot such as
// a parcopy FP cycle temp), or FPR operand into GPR `reg`; a dead (nil) location is a no-op, anything else fails closed.
func xaBeA64LoadGpr(xloc any, reg any, st any) any {
	tag := alHead(xloc)
	val := alTail(xloc)
	if alEq(tag, alSym("gpr")) {
		if (val == reg) {
			return st
		} else {
			return xaBeA64Emit([]any{alSym("mov-rr"), reg, val}, st)
		}
	} else if (alEq(tag, alSym("mem")) || alEq(tag, alSym("mem-simd")) || alEq(tag, alSym("mem-16tmp"))) {
		return xaBeA64EmitLoadOff(
			alSym("x"),
			reg,
			29,
			val,
			func() any { if (reg == 17) { return 16 }; return 17 }(),
			st,
		)
	} else if alEq(tag, alSym("fpr")) {
		return xaBeA64Emit([]any{alSym("fmov-xd"), reg, val}, st)
	} else if (tag == nil) {
		return st
	} else {
		panic(alCat("a64: GPR load from unsupported location ", formatSexp(xloc)))
	}
}

// Store GPR `reg` into a resolved GPR, any `x29`-relative slot (8 bytes, including `mem-simd`/`mem-16tmp`), or FPR,
// preserving `x16` via a temporary stack push if storing `x17` to a deep frame offset; nil is a no-op, else fail closed.
func xaBeA64StoreGpr(xloc any, reg any, st any) any {
	tag := alHead(xloc)
	val := alTail(xloc)
	if alEq(tag, alSym("gpr")) {
		if (val == reg) {
			return st
		} else {
			return xaBeA64Emit([]any{alSym("mov-rr"), val, reg}, st)
		}
	} else if (alEq(tag, alSym("mem")) || alEq(tag, alSym("mem-simd")) || alEq(tag, alSym("mem-16tmp"))) {
		if ((reg == 17) && (!(alTruthy(xaBeA64OffDirectP(val, 8))))) {
			__th_1 := st
			__th_2 := xaBeA64Emit([]any{alSym("sub-i"), 31, 31, 16}, __th_1)
			__th_3 := xaBeA64Emit([]any{alSym("str-x"), 16, 31, 0}, __th_2)
			__th_4 := xaBeA64EmitAddOff(16, 29, val, 16, __th_3)
			__th_5 := xaBeA64Emit([]any{alSym("str-x"), 17, 16, 0}, __th_4)
			__th_6 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 31, 0}, __th_5)
			return xaBeA64Emit([]any{alSym("add-i"), 31, 31, 16}, __th_6)
		} else {
			return xaBeA64EmitStoreOff(
				alSym("x"),
				reg,
				29,
				val,
				func() any { if (reg == 17) { return 16 }; return 17 }(),
				st,
			)
		}
	} else if alEq(tag, alSym("fpr")) {
		return xaBeA64Emit([]any{alSym("fmov-dx"), val, reg}, st)
	} else if (tag == nil) {
		return st
	} else {
		panic(alCat("a64: GPR store to unsupported location ", formatSexp(xloc)))
	}
}

// Load a resolved operand into FPR `freg`; FPR->FPR copies keep all 128 bits (`v-mov`) when SIMD is active. A dead
// (nil) location is a no-op and any unknown location fails closed.
func xaBeA64LoadFpr(xloc any, freg any, fr any, st any) any {
	tag := alHead(xloc)
	val := alTail(xloc)
	if alEq(tag, alSym("fpr")) {
		if (val == freg) {
			return st
		} else if alTruthy(xaBeA64FrHasSimd(fr)) {
			return xaBeA64Emit([]any{alSym("v-mov"), freg, val}, st)
		} else {
			return xaBeA64Emit([]any{alSym("fmov-dd"), freg, val}, st)
		}
	} else if alEq(tag, alSym("mem")) {
		return xaBeA64EmitLoadOff(alSym("d"), freg, 29, val, 17, st)
	} else if (alEq(tag, alSym("mem-simd")) || alEq(tag, alSym("mem-16tmp"))) {
		return xaBeA64EmitLoadOff(alSym("q"), freg, 29, val, 17, st)
	} else if alEq(tag, alSym("gpr")) {
		return xaBeA64Emit([]any{alSym("fmov-dx"), freg, val}, st)
	} else if (tag == nil) {
		return st
	} else {
		panic(alCat("a64: FPR load from unsupported location ", formatSexp(xloc)))
	}
}

// Save an FPR to `[base + off]` using 16B `str-q`/`stur-q` when SIMD is active, else 8B `str-d`/`stur-d`.
func xaBeA64FprSaveSt(fr any, base any, off any, freg any, st any) any {
	return xaBeA64EmitStoreOff(
		func() any { if alTruthy(xaBeA64FrHasSimd(fr)) { return alSym("q") }; return alSym("d") }(),
		freg,
		base,
		off,
		17,
		st,
	)
}

// Restore an FPR from `[base + off]` using 16B `ldr-q`/`ldur-q` when SIMD is active, else 8B `ldr-d`/`ldur-d`.
func xaBeA64FprRestSt(fr any, freg any, base any, off any, st any) any {
	return xaBeA64EmitLoadOff(
		func() any { if alTruthy(xaBeA64FrHasSimd(fr)) { return alSym("q") }; return alSym("d") }(),
		freg,
		base,
		off,
		17,
		st,
	)
}

// Store FPR `freg` into a resolved destination, preserving full 128-bit lanes when SIMD is active. A dead (nil)
// location is a no-op and any unknown location fails closed.
func xaBeA64StoreFpr(xloc any, freg any, fr any, st any) any {
	tag := alHead(xloc)
	val := alTail(xloc)
	if alEq(tag, alSym("fpr")) {
		if (val == freg) {
			return st
		} else if alTruthy(xaBeA64FrHasSimd(fr)) {
			return xaBeA64Emit([]any{alSym("v-mov"), val, freg}, st)
		} else {
			return xaBeA64Emit([]any{alSym("fmov-dd"), val, freg}, st)
		}
	} else if alEq(tag, alSym("mem")) {
		return xaBeA64EmitStoreOff(alSym("d"), freg, 29, val, 17, st)
	} else if (alEq(tag, alSym("mem-simd")) || alEq(tag, alSym("mem-16tmp"))) {
		return xaBeA64EmitStoreOff(alSym("q"), freg, 29, val, 17, st)
	} else if alEq(tag, alSym("gpr")) {
		return xaBeA64Emit([]any{alSym("fmov-xd"), val, freg}, st)
	} else if (tag == nil) {
		return st
	} else {
		panic(alCat("a64: FPR store to unsupported location ", formatSexp(xloc)))
	}
}

// Never clobbers x16 (parcopy cycle temp)!
// Emit a move between any two resolved AArch64 locations (routing mem-to-mem via x17 or q30)
// while strictly preserving parcopy cycle temporary `x16`.
func xaBeA64MovXloc(dstXloc any, srcXloc any, fr any, st any) any {
	if alEqual(dstXloc, srcXloc) {
		return st
	} else {
		dt := alHead(dstXloc)
		dv := alTail(dstXloc)
		sT := alHead(srcXloc)
		sv := alTail(srcXloc)
		if alEq(dt, alSym("gpr")) {
			return xaBeA64LoadGpr(srcXloc, dv, st)
		} else if alEq(sT, alSym("gpr")) {
			return xaBeA64StoreGpr(dstXloc, sv, st)
		} else if alEq(dt, alSym("fpr")) {
			return xaBeA64LoadFpr(srcXloc, dv, fr, st)
		} else if alEq(sT, alSym("fpr")) {
			return xaBeA64StoreFpr(dstXloc, sv, fr, st)
		} else if ((alEq(dt, alSym("mem-simd")) || alEq(dt, alSym("mem-16tmp"))) &&
			(alEq(sT, alSym("mem-simd")) || alEq(sT, alSym("mem-16tmp")))) {
			if (alTruthy(xaBeA64OffDirectP(sv, 16)) && alTruthy(xaBeA64OffDirectP(dv, 16))) {
				__th_1 := st
				__th_2 := xaBeA64EmitLoadOff(alSym("q"), 30, 29, sv, 17, __th_1)
				return xaBeA64EmitStoreOff(alSym("q"), 30, 29, dv, 17, __th_2)
			} else {
				__th_1 := st
				__th_2 := xaBeA64Emit([]any{alSym("sub-i"), 31, 31, 16}, __th_1)
				__th_3 := xaBeA64Emit([]any{alSym("str-x"), 16, 31, 0}, __th_2)
				__th_4 := xaBeA64EmitLoadOff(alSym("q"), 30, 29, sv, 17, __th_3)
				__th_5 := xaBeA64EmitStoreOff(alSym("q"), 30, 29, dv, 17, __th_4)
				__th_6 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 31, 0}, __th_5)
				return xaBeA64Emit([]any{alSym("add-i"), 31, 31, 16}, __th_6)
			}
		} else {
			st1 := xaBeA64EmitLoadOff(alSym("x"), 17, 29, sv, 17, st)
			if alTruthy(xaBeA64OffDirectP(dv, 8)) {
				return xaBeA64EmitStoreOff(alSym("x"), 17, 29, dv, 17, st1)
			} else {
				__th_1 := st1
				__th_2 := xaBeA64Emit([]any{alSym("sub-i"), 31, 31, 16}, __th_1)
				__th_3 := xaBeA64Emit([]any{alSym("str-x"), 16, 31, 0}, __th_2)
				__th_4 := xaBeA64EmitAddOff(16, 29, dv, 16, __th_3)
				__th_5 := xaBeA64Emit([]any{alSym("str-x"), 17, 16, 0}, __th_4)
				__th_6 := xaBeA64Emit([]any{alSym("ldr-x"), 16, 31, 0}, __th_5)
				return xaBeA64Emit([]any{alSym("add-i"), 31, 31, 16}, __th_6)
			}
		}
	}
}

// Fast O(1) resolver for 0- and 1-move parallel copies, delegating 2+ moves to `xa-air-ra-resolve-parcopy`.
func xaBeA64ResolveParcopyFast(pairs any) any {
	if (pairs == nil) {
		return nil
	} else if (alTail(pairs) == nil) {
		p := alHead(pairs)
		if alEqual(alHead(p), alTail(p)) {
			return nil
		} else {
			return []any{[]any{alSym("mov"), alHead(p), alTail(p)}}
		}
	} else {
		return xaAirRaResolveParcopy(pairs, "x16")
	}
}

// Lower a cycle-free RA parallel-copy move list into AArch64 instructions.
func xaBeA64EmitParcopyMovs(movs any, fr any, st any) any {
	if (movs == nil) {
		return st
	} else {
		m := alHead(movs)
		dloc := xaBeA64ResolveLoc(nth(1, m), fr)
		sloc := xaBeA64ResolveLoc(nth(2, m), fr)
		return xaBeA64EmitParcopyMovs(alTail(movs), fr, xaBeA64MovXloc(dloc, sloc, fr, st))
	}
}

// Emit an 8B-aligned immutable f64 heap box (header 4312 + bits) in `.data` and load its tag-5 pointer.
func xaBeA64EmitStaticF64Box(bits any, reg any, st any) any {
	lp := xaBeA64NewDataLbl("xba_df64_", st)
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
	return xaBeA64Emit([]any{alSym("adr-lbl-add"), reg, lbl, 5}, __th_2)
}

// Append a raw string .data record: 8-aligned label, the bytes, then 1..8 NULs so it stays NUL-terminated AND ends
// 8-aligned. Records after it assume an aligned start (a static closure at an odd address tags as 5, "Not callable").
func xaBeA64EmitRawStrData(lbl any, payload any, cm any) any {
	n := alLen(payload)
	__th_1 := cm
	__th_2 := xaCmodEmitData([]any{50}, __th_1)
	__th_3 := xaCmodEmitData([]any{0, lbl}, __th_2)
	__th_4 := xaCmodEmitData([]any{48, payload}, __th_3)
	return xaCmodEmitData([]any{49, (xaBeA64AlignUp((n + 1), 8) - n)}, __th_4)
}

// Self-test helper: a (data "rs" "raw" s) operand of every length n..0, materialized by xa-be-a64-load-const-reg and laid
// out by the AArch64 data pipeline from an odd offset, must get an 8-aligned label and >= 1 NUL, and end 8-aligned.
func xaBeA64RawStrAlignOkP(n any) any {
	if (n < 0) {
		return true
	} else {
		dm := xaSbPut("rs", []any{"raw", alSub("0123456789abcdefghijklmnopqrstuvwxyz", 0, n)}, map[any]any{})
		st := xaBeA64LoadConstReg([]any{alSym("imm-data"), "rs"}, 0, nil, dm, []any{nil, nil, xaCmodNew()})
		forms := xaBeA64X86dataToA64Loop(reverse(xaCmodXcmdata(nth(2, st))), nil)
		lay := xaBeA64LayoutLoop(forms, 3, 0, nil, map[any]any{})
		li := nth(1, forms)
		if (alEq(alHead(li), alSym("lbl")) &&
			(xaBeA64LookupLbl(nth(1, li), alTail(lay), nil) == 8) &&
			(alHead(lay) == (8 + xaBeA64AlignUp((n + 1), 8)))) {
			return xaBeA64RawStrAlignOkP((n - 1))
		} else {
			return nil
		}
	}
}

// Self-test helper: an xa-rt-data-bclo static closure record, converted and laid out like AArch64 .data from an odd
// offset, must self-align to 8 (its tagged value is address + 4) and span exactly 40 bytes.
func xaBeA64BcloAlignOkP() any {
	lay := xaBeA64LayoutLoop(
		xaBeA64X86dataToA64Loop(reverse(xaRtDataBclo("c", "f", 1, nil)), nil),
		3,
		0,
		nil,
		map[any]any{},
	)
	return ((xaBeA64LookupLbl("c", alTail(lay), nil) == 8) && (alHead(lay) == 48))
}

// Pack a list of bytes little-endian into 64-bit data words in the module data section.
func xaBeA64EmitByteListData(xs any, cm any) any {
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
		qw := xaBeA64U64ToI64((lo32 + (hi32 * 4294967296)))
		return xaBeA64EmitByteListData(rest, xaCmodEmitData([]any{46, qw}, cm))
	}
}

// Emit a sequence of 64-bit integer words into the module data section.
func xaBeA64EmitI64ListData(xs any, cm any) any {
	if (xs == nil) {
		return cm
	} else {
		return xaBeA64EmitI64ListData(alTail(xs), xaCmodEmitData([]any{46, alHead(xs)}, cm))
	}
}

// Pack pairs of 32-bit integers little-endian into 64-bit words in the module data section.
func xaBeA64EmitI32ListData(xs any, cm any) any {
	if (xs == nil) {
		return cm
	} else {
		w0 := alMod((alHead(xs) + 4294967296), 4294967296)
		w1 := func() any { if pairp(alTail(xs)) { return alMod((alHead(alTail(xs)) + 4294967296), 4294967296) }; return 0 }()
		rest := func() any { if pairp(alTail(xs)) { return alTail(alTail(xs)) }; return nil }()
		qw := xaBeA64U64ToI64((w0 + (w1 * 4294967296)))
		return xaBeA64EmitI32ListData(rest, xaCmodEmitData([]any{46, qw}, cm))
	}
}

// Load constant operand into GPR `reg` (reg != x17 if cmod load/adr needed)
func xaBeA64LoadConstReg(op any, reg any, boxIntP any, dataMap any, st any) any {
	tag := xaAirVOpTag(op)
	a1 := xaAirVOpArg1(op)
	if alEq(tag, alSym("imm-nil")) {
		return xaBeA64Emit([]any{alSym("movz"), reg, 7, 0}, st)
	} else if alEq(tag, alSym("imm-t")) {
		return xaBeA64Emit([]any{alSym("adr-ldr-x"), reg, "rt_val_t"}, st)
	} else if alEq(tag, alSym("imm-i")) {
		if alTruthy(boxIntP) {
			if alTruthy(xaBeA64FixnumFits(a1)) {
				return xaBeA64EmitImm64(reg, (a1 * 8), st)
			} else {
				pair := xaCmodInternBig(alStr(a1), nth(2, st))
				lbl := xaObjSym("xbig_", alHead(pair), alTail(pair))
				st1 := []any{nth(0, st), nth(1, st), alTail(pair)}
				return xaBeA64Emit([]any{alSym("adr-ldr-x"), reg, lbl}, st1)
			}
		} else {
			return xaBeA64EmitImm64(reg, a1, st)
		}
	} else if alEq(tag, alSym("imm-sym")) {
		low := stringDowncase(a1)
		if alEqual(low, "t") {
			return xaBeA64Emit([]any{alSym("adr-ldr-x"), reg, "rt_val_t"}, st)
		} else {
			pair := xaCmodInternSym(low, nth(2, st))
			lbl := xaObjSym("xsym_", alHead(pair), alTail(pair))
			st1 := []any{nth(0, st), nth(1, st), alTail(pair)}
			return xaBeA64Emit([]any{alSym("adr-ldr-x"), reg, lbl}, st1)
		}
	} else if alEq(tag, alSym("imm-str")) {
		if (alLen(a1) == 0) {
			return xaBeA64Emit([]any{alSym("adr-ldr-x"), reg, "rt_val_empty_str"}, st)
		} else {
			pair := xaCmodInternStr(a1, nth(2, st))
			lbl := xaObjSym("xstr_", alHead(pair), alTail(pair))
			st1 := []any{nth(0, st), nth(1, st), alTail(pair)}
			return xaBeA64Emit([]any{alSym("adr-lbl-add"), reg, lbl, 2}, st1)
		}
	} else if alEq(tag, alSym("imm-f")) {
		spbits := xaBeA64FloatSpecialBits(a1)
		if (!(spbits == nil)) {
			if alTruthy(boxIntP) {
				return xaBeA64EmitStaticF64Box(spbits, reg, st)
			} else {
				return xaBeA64EmitImm64(reg, spbits, st)
			}
		} else if alTruthy(xaAirHexImmP(a1)) {
			hbits := xaBeA64ParseHexI64(a1)
			if alTruthy(boxIntP) {
				return xaBeA64EmitStaticF64Box(hbits, reg, st)
			} else {
				return xaBeA64EmitImm64(reg, hbits, st)
			}
		} else {
			bits := xaBeA64F64ToBits(f64(a1))
			if alTruthy(boxIntP) {
				return xaBeA64EmitStaticF64Box(bits, reg, st)
			} else {
				return xaBeA64EmitImm64(reg, bits, st)
			}
		}
	} else if alEq(tag, alSym("imm-data")) {
		entry := func() any { if (dataMap == nil) { return nil }; return alGet(dataMap, a1) }()
		if (entry == nil) {
			return xaBeA64Emit([]any{alSym("movz"), reg, 7, 0}, st)
		} else {
			kind := nth(0, entry)
			payload := nth(1, entry)
			if alEqual(kind, "string") {
				return xaBeA64LoadConstReg([]any{alSym("imm-str"), payload}, reg, boxIntP, dataMap, st)
			} else if alEqual(kind, "bytes") {
				if stringp(payload) {
					return xaBeA64LoadConstReg([]any{alSym("imm-str"), payload}, reg, boxIntP, dataMap, st)
				} else {
					lp := xaBeA64NewDataLbl("xba_db_", st)
					lbl := alHead(lp)
					st1 := alTail(lp)
					bs := xaBeA64VecToList(payload)
					n := xaListLen(bs)
					aligned := xaBeA64AlignUp((17 + n), 8)
					hdr := (16 + (aligned * 256))
					cm0 := func() any {
						__th_1 := nth(2, st1)
						__th_2 := xaCmodEmitData([]any{50}, __th_1)
						__th_3 := xaCmodEmitData([]any{0, lbl}, __th_2)
						__th_4 := xaCmodEmitData([]any{46, hdr}, __th_3)
						__th_5 := xaCmodEmitData([]any{46, n}, __th_4)
						return xaBeA64EmitByteListData(bs, __th_5)
					}()
					cm1 := func() any { if (alMod(n, 8) == 0) { return xaCmodEmitData([]any{46, 0}, cm0) }; return cm0 }()
					return xaBeA64Emit([]any{alSym("adr-lbl-add"), reg, lbl, 2}, []any{nth(0, st1), nth(1, st1), cm1})
				}
			} else if alEqual(kind, "raw") {
				if numberp(payload) {
					return xaBeA64EmitImm64(reg, payload, st)
				} else if stringp(payload) {
					lp := xaBeA64NewDataLbl("xba_dr_", st)
					lbl := alHead(lp)
					st1 := alTail(lp)
					cm1 := xaBeA64EmitRawStrData(lbl, payload, nth(2, st1))
					return xaBeA64Emit([]any{alSym("adr-lbl"), reg, lbl}, []any{nth(0, st1), nth(1, st1), cm1})
				} else if (pairp(payload) || vecp(payload)) {
					lp := xaBeA64NewDataLbl("xba_dr_", st)
					lbl := alHead(lp)
					st1 := alTail(lp)
					bs := xaBeA64VecToList(payload)
					cm1 := xaBeA64EmitByteListData(
						bs,
						xaCmodEmitData([]any{0, lbl}, xaCmodEmitData([]any{50}, nth(2, st1))),
					)
					return xaBeA64Emit([]any{alSym("adr-lbl"), reg, lbl}, []any{nth(0, st1), nth(1, st1), cm1})
				} else {
					return xaBeA64Emit([]any{alSym("movz"), reg, 0, 0}, st)
				}
			} else if alEqual(kind, "symbol") {
				return xaBeA64LoadConstReg([]any{alSym("imm-sym"), alStr(payload)}, reg, boxIntP, dataMap, st)
			} else if alEqual(kind, "bigint") {
				dec := func() any { if stringp(payload) { return payload }; return alStr(payload) }()
				pair := xaCmodInternBig(dec, nth(2, st))
				lbl := xaObjSym("xbig_", alHead(pair), alTail(pair))
				st1 := []any{nth(0, st), nth(1, st), alTail(pair)}
				return xaBeA64Emit([]any{alSym("adr-ldr-x"), reg, lbl}, st1)
			} else if alEqual(kind, "f64") {
				s := func() any { if f64p(payload) { return alStr(payload) }; return alStr(payload) }()
				if (alTruthy(boxIntP) && f64p(payload) && (xaBeA64FloatSpecialBits(s) == nil)) {
					pair := xaBeA64DataQuote(kind, a1, payload, nth(2, st))
					lbl := xaObjSym("xq_", alHead(pair), alTail(pair))
					st1 := []any{nth(0, st), nth(1, st), alTail(pair)}
					return xaBeA64Emit([]any{alSym("adr-ldr-x"), reg, lbl}, st1)
				} else {
					return xaBeA64LoadConstReg([]any{alSym("imm-f"), s}, reg, boxIntP, dataMap, st)
				}
			} else if (alEqual(kind, "u8-vec") || alEqual(kind, "i32-vec") || alEqual(kind, "i64-vec")) {
				lp := xaBeA64NewDataLbl("xba_dtv_", st)
				lbl := alHead(lp)
				st1 := alTail(lp)
				xs := func() any { if (payload == nil) { return nil }; return xaBeA64VecToList(payload) }()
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
				aligned := xaBeA64AlignUp((16 + (n * eb)), 8)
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
						return xaBeA64EmitByteListData(xs, cm1)
					} else if alEqual(kind, "i32-vec") {
						return xaBeA64EmitI32ListData(xs, cm1)
					} else {
						return xaBeA64EmitI64ListData(xs, cm1)
					}
				}()
				__th_2 := []any{nth(0, st1), nth(1, st1), __th_1}
				return xaBeA64Emit([]any{alSym("adr-lbl-add"), reg, lbl, 5}, __th_2)
			} else if (alEqual(kind, "pair") || alEqual(kind, "vec") || alEqual(kind, "map")) {
				cm := nth(2, st)
				pair := xaBeA64DataQuote(kind, a1, payload, cm)
				lbl := xaObjSym("xq_", alHead(pair), alTail(pair))
				st1 := []any{nth(0, st), nth(1, st), alTail(pair)}
				return xaBeA64Emit([]any{alSym("adr-ldr-x"), reg, lbl}, st1)
			} else {
				return xaBeA64Emit([]any{alSym("movz"), reg, 7, 0}, st)
			}
		}
	} else {
		return xaBeA64Emit([]any{alSym("movz"), reg, 7, 0}, st)
	}
}

// Look up an AIR vreg's concrete AArch64 operand by id, preserving missing-vreg diagnostics.
func xaBeA64VregLoc(vname any, locMap any, vmap any, fr any) any {
	vid := xaAirRaVmapGet(vmap, vname)
	if (vid == nil) {
		panic(alCat("Unknown AIR vreg: ", vname))
	} else {
		tbl := alAt(fr, 25)
		xloc := func() any { if vecp(tbl) { return alVecRef(tbl, vid) }; return alGet(tbl, vname) }()
		if (!(xloc == nil)) {
			return xloc
		} else {
			loc := xaBeA64RaLoc(locMap, vid)
			if (loc == nil) {
				panic(alCat("Unallocated AIR vreg: ", vname))
			} else {
				return xaBeA64ResolveLocTyped(loc, alEqual(xaAirRaVrepGet(xaBeA64FrVrepM(fr), vid), "simd"), fr)
			}
		}
	}
}

// Load either a vreg or a constant AIR operand into target GPR `reg`.
func xaBeA64LoadOpGpr(op any, reg any, locMap any, vmap any, fr any, boxIntP any, dataMap any, st any) any {
	if alEq(xaAirVOpTag(op), alSym("var")) {
		return xaBeA64LoadGpr(xaBeA64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr), reg, st)
	} else {
		return xaBeA64LoadConstReg(op, reg, boxIntP, dataMap, st)
	}
}

// Load a vreg or constant AIR operand into FPR `freg`; f64 immediates take the shortest `movi`/`fmov #imm`/pool form and
// other constants are staged through `tmp-gpr` (see `xa-be-a64-load-const-fpr`).
func xaBeA64LoadOpFprWithTmp(op any, freg any, tmpGpr any, locMap any, vmap any, fr any, dataMap any, st any) any {
	tag := xaAirVOpTag(op)
	if alEq(tag, alSym("var")) {
		return xaBeA64LoadFpr(xaBeA64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr), freg, fr, st)
	} else {
		return xaBeA64LoadConstFpr(op, freg, tmpGpr, dataMap, st)
	}
}

// Load a vreg or constant AIR operand into FPR `freg` using default scratch `x16`.
func xaBeA64LoadOpFpr(op any, freg any, locMap any, vmap any, fr any, dataMap any, st any) any {
	return xaBeA64LoadOpFprWithTmp(op, freg, 16, locMap, vmap, fr, dataMap, st)
}

// Materialize a constant AIR operand into a GPR or memory destination (routing mem stores through `x16`).
func xaBeA64StoreConstXloc(dstXloc any, op any, boxIntP any, dataMap any, st any) any {
	if alEq(alHead(dstXloc), alSym("gpr")) {
		return xaBeA64LoadConstReg(op, alTail(dstXloc), boxIntP, dataMap, st)
	} else {
		__th_1 := st
		__th_2 := xaBeA64LoadConstReg(op, 16, boxIntP, dataMap, __th_1)
		return xaBeA64StoreGpr(dstXloc, 16, __th_2)
	}
}

// Move any AIR operand (vreg or constant) into any resolved AArch64 destination.
func xaBeA64MoveOpToXloc(dstXloc any, op any, locMap any, vmap any, fr any, boxIntP any, dataMap any, st any) any {
	if alEq(xaAirVOpTag(op), alSym("var")) {
		sloc := xaBeA64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr)
		return xaBeA64MovXloc(dstXloc, sloc, fr, st)
	} else if alEq(alHead(dstXloc), alSym("fpr")) {
		return xaBeA64LoadOpFpr(op, alTail(dstXloc), locMap, vmap, fr, dataMap, st)
	} else {
		return xaBeA64StoreConstXloc(dstXloc, op, boxIntP, dataMap, st)
	}
}

// Classify an AIR-L opcode's fixed AArch64 input register constraint family (0 none, 1 memcpy/memset, 2 l.sys).
func xaBeA64MirUseKind(opstr any) any {
	n := alLen(opstr)
	if ((n < 5) || (!(alAt(opstr, 0) == 108))) {
		return 0
	} else {
		__xar_case_k := alAt(opstr, 2)
		switch __xar_case_k {
		case 109:
			if (alEqual(opstr, "l.memcpy") || alEqual(opstr, "l.memset")) {
				return 1
			} else {
				return 0
			}
		case 115:
			if alEqual(opstr, "l.sys") {
				return 2
			} else {
				return 0
			}
		default:
			return 0
		}
	}
}

// Bundle per-instruction AArch64 RA use-constraint parameters (op name, arg/ret regs, FP regs, call flag).
func xaBeA64MirMkUseCfg(opstr any, target any, fixedCallP any, retP any, lay any) any {
	ukind := func() any { if alTruthy(fixedCallP) { return 0 }; return xaBeA64MirUseKind(opstr) }()
	argRegs := func() any { if alTruthy(fixedCallP) { return func() any { if alTruthy(retP) { return xaAirRaTgtRets(target) }; return xaAirRaTgtArgs(target) }() }; return nil }()
	nTargs := func() any { if (argRegs == nil) { return 0 }; return xaListLen(argRegs) }()
	tfp := func() any { if alTruthy(fixedCallP) { return xaAirRaTgtFp(target) }; return nil }()
	return []any{ukind, argRegs, tfp, fixedCallP, nTargs, lay, retP}
}

// Fast O(1) first-byte check whether a normalized RA representation string is `"f64"`, `"f32"`, or `"simd"`.
func xaBeA64RepFpSimdP(rh any) any {
	return alAnd(
		(!(rh == nil)),
		func() any {
			return func() any {
				c0 := alAt(rh, 0)
				return (((c0 == 102) && (alEqual(rh, "f64") || alEqual(rh, "f32"))) ||
					((c0 == 115) && alEqual(rh, "simd")))
			}()
		},
	)
}

// Fast-path operand use builder for integer/val-only functions (no FP/SIMD vregs, skips `vrep-m` lookups).
// local
func xaBeA64MirAddUsesNofixedInt(rawArgs any, vmap any, acc any) any {
	if (rawArgs == nil) {
		return reverse(acc)
	} else {
		a := alHead(rawArgs)
		if (!(alEq(xaAirVOpTag(a), alSym("var")))) {
			return xaBeA64MirAddUsesNofixedInt(alTail(rawArgs), vmap, acc)
		} else {
			vid := xaAirRaVmapGet(vmap, xaAirVOpArg1(a))
			if (vid == nil) {
				return xaBeA64MirAddUsesNofixedInt(alTail(rawArgs), vmap, acc)
			} else {
				return xaBeA64MirAddUsesNofixedInt(alTail(rawArgs), vmap, alCons(xaAirRaMkUse(vid, alSym("any")), acc))
			}
		}
	}
}

// Fast path translating AIR operand uses with no fixed-register constraints into `'any`/`'fp` MIR use descriptors.
func xaBeA64MirAddUsesNofixed(rawArgs any, vmap any, vrepM any, acc any) any {
	if (vrepM == nil) {
		return xaBeA64MirAddUsesNofixedInt(rawArgs, vmap, acc)
	} else if (rawArgs == nil) {
		return reverse(acc)
	} else {
		a := alHead(rawArgs)
		if (!(alEq(xaAirVOpTag(a), alSym("var")))) {
			return xaBeA64MirAddUsesNofixed(alTail(rawArgs), vmap, vrepM, acc)
		} else {
			vid := xaAirRaVmapGet(vmap, xaAirVOpArg1(a))
			if (vid == nil) {
				return xaBeA64MirAddUsesNofixed(alTail(rawArgs), vmap, vrepM, acc)
			} else {
				con := func() any { if alTruthy(xaBeA64RepFpSimdP(xaAirRaVrepGet(vrepM, vid))) { return alSym("fp") }; return alSym("any") }()
				return xaBeA64MirAddUsesNofixed(alTail(rawArgs), vmap, vrepM, alCons(xaAirRaMkUse(vid, con), acc))
			}
		}
	}
}

// Translate AIR operand uses into AArch64 RA constraints (x0..x7 / d0..d7 for calls/rets,
// x0..x2 for memcpy/memset, x8+x0..x5 for Linux AArch64 syscalls), relaxing duplicate fixed vreg uses.
func xaBeA64MirAddUsesRaw(rawArgs any, rawIdx any, vmap any, vrepM any, ucfg any, gidx any, fidx any, fixedSeen any, acc any) any {
	if (rawArgs == nil) {
		return reverse(acc)
	} else {
		a := alHead(rawArgs)
		if (!(alEq(xaAirVOpTag(a), alSym("var")))) {
			return xaBeA64MirAddUsesRaw(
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
			vid := xaAirRaVmapGet(vmap, xaAirVOpArg1(a))
			if (vid == nil) {
				return xaBeA64MirAddUsesRaw(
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
				fpOrSimd := alAnd((!(vrepM == nil)), func() any { return xaBeA64RepFpSimdP(xaAirRaVrepGet(vrepM, vid)) })
				ukind := nth(0, ucfg)
				targs := nth(1, ucfg)
				tfp := nth(2, ucfg)
				fixedCallP := nth(3, ucfg)
				nTargs := nth(4, ucfg)
				conRaw := func() any {
					if alTruthy(fixedCallP) {
						if alTruthy(fpOrSimd) {
							if alTruthy(func() any { if alTruthy(nth(6, ucfg)) { return xaAirIntFpRetRegP(nth(5, ucfg), fidx) }; return xaAirIntFpArgRegP(nth(5, ucfg), fidx) }()) {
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
					} else if ((ukind == 1) && (rawIdx < 3)) {
						return []any{alSym("fixed"), nth(rawIdx, []any{"x0", "x1", "x2"})}
					} else if ((ukind == 2) && (rawIdx < 7)) {
						return []any{alSym("fixed"), nth(rawIdx, []any{"x8", "x0", "x1", "x2", "x3", "x4", "x5"})}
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
				return xaBeA64MirAddUsesRaw(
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

// Attach AArch64 RA definition constraints (x0 for `l.sys`, x0..x7 / d0..d7 for calls/rets) to instruction defs.
func xaBeA64MirBuildDefsLoop(dvids any, idx any, vrepM any, sysP any, trets any, nTrets any, tfp any, callOrRet any, gidx any, fidx any, acc any, lay any) any {
	if (dvids == nil) {
		return reverse(acc)
	} else {
		vid := alHead(dvids)
		fpOrSimd := alAnd((!(vrepM == nil)), func() any { return xaBeA64RepFpSimdP(xaAirRaVrepGet(vrepM, vid)) })
		con := func() any {
			if ((idx == 0) && alTruthy(sysP)) {
				return []any{alSym("fixed"), "x0"}
			} else if alTruthy(callOrRet) {
				if alTruthy(fpOrSimd) {
					if alTruthy(xaAirIntFpRetRegP(lay, fidx)) {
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
		return xaBeA64MirBuildDefsLoop(
			alTail(dvids),
			alWrap((idx + 1)),
			vrepM,
			sysP,
			trets,
			nTrets,
			tfp,
			callOrRet,
			gidx1,
			fidx1,
			alCons(xaAirRaMkDef(vid, con), acc),
			lay,
		)
	}
}

// Build RA MIR definition constraints for an AArch64 instruction using its opcode and call/return ABI registers (the
// result half of the call's layout `lay`, nil for today's convention).
func xaBeA64MirBuildDefs(dvids any, idx any, vrepM any, opstr any, target any, callP any, retP any, gidx any, fidx any, acc any, lay any) any {
	callOrRet := alOr(callP, func() any { return retP })
	sysP := ((!alTruthy(callOrRet)) && alEqual(opstr, "l.sys"))
	trets := func() any { if alTruthy(callOrRet) { return xaAirRaTgtRets(target) }; return nil }()
	nTrets := func() any { if alTruthy(callOrRet) { return xaListLen(trets) }; return 0 }()
	tfp := func() any { if alTruthy(callOrRet) { return xaAirRaTgtFp(target) }; return nil }()
	return xaBeA64MirBuildDefsLoop(
		dvids,
		idx,
		vrepM,
		sysP,
		trets,
		nTrets,
		tfp,
		callOrRet,
		gidx,
		fidx,
		acc,
		lay,
	)
}

// Check whether any vreg in a function carries an FP or SIMD representation so integer-only functions skip `vrep-m` lookups.
// local
func xaBeA64VregsHasFpP(vregs any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaBeA64RepFpSimdP(alVecRef(alVecRef(vregs, i), 2))) {
		return true
	} else {
		return xaBeA64VregsHasFpP(vregs, alWrap((i + 1)), n)
	}
}

// Return true when plain `l.alloc` arguments qualify for the constant-size bump-pointer fast path.
func xaBeA64AllocConstFastP(args any) any {
	if ((args == nil) || (alTail(args) == nil)) {
		return nil
	} else {
		opSz := nth(0, args)
		opHdr := nth(1, args)
		szImmP := alAnd(
			alEq(xaAirVOpTag(opSz), alSym("imm-i")),
			func() any {
				return xaBeA64I32Fits(xaAirVOpArg1(opSz))
			},
		)
		immRawSz := func() any { if alTruthy(szImmP) { return xaAirVOpArg1(opSz) }; return 0 }()
		return alAnd(
			szImmP,
			func() any {
				return ((immRawSz > 0) &&
					(immRawSz <= 536870912) &&
					(alMod(immRawSz, 8) == 0) &&
					alEq(xaAirVOpTag(opHdr), alSym("imm-i")))
			},
		)
	}
}

// Lower one AIR instruction into an RA MIR instruction with safepoint/call/arena/catch flags and clobbers.
func xaBeA64MirInst(ins any, vmap any, vrepM any, target any, allCallerClobs any) any {
	opstr := xaBeA64OpStr(xaAirInstOp(ins))
	c0 := func() any { if (alLen(opstr) > 0) { return alAt(opstr, 0) }; return 0 }()
	return xaBeA64MirInstOp(ins, opstr, c0, vmap, vrepM, target, allCallerClobs)
}

// Build MIR defs for a normal non-call non-syscall instruction without loop allocation on 0/1 integer defs.
// local
func xaBeA64MirPlainDefs(defVids any, vrepM any) any {
	if (defVids == nil) {
		return nil
	} else if ((vrepM == nil) && (alTail(defVids) == nil)) {
		return []any{xaAirRaMkDef(alHead(defVids), alSym("any"))}
	} else {
		return xaBeA64MirBuildDefsLoop(defVids, 0, vrepM, nil, nil, 0, nil, nil, 0, 0, nil, nil)
	}
}

// Lower one AIR instruction using its already-decoded opcode string and leading byte without symbol interning.
// local
func xaBeA64MirInstOp(ins any, opstr any, c0 any, vmap any, vrepM any, target any, allCallerClobs any) any {
	rawArgs := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	defVids := func() any {
		if (dsts == nil) {
			return nil
		} else if (alTail(dsts) == nil) {
			dv := xaAirRaVmapGet(vmap, xaAirVDstName(alHead(dsts)))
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
		if ((c2 == 99) && alEqual(opstr, "l.clo.self")) {
			return xaAirRaMkMinst(opstr, xaBeA64MirAddUsesNofixed(rawArgs, vmap, vrepM, nil), nil, nil, 0)
		} else if ((c2 == 97) && alEqual(opstr, "l.alloc")) {
			coldConstP := xaBeA64AllocConstFastP(rawArgs)
			clobbers := func() any { if alTruthy(coldConstP) { return nil }; return []any{"x0", "x1"} }()
			uses := xaBeA64MirAddUsesNofixed(rawArgs, vmap, vrepM, nil)
			defs := xaBeA64MirPlainDefs(defVids, vrepM)
			return xaAirRaMkMinst(opstr, uses, defs, clobbers, 257)
		} else if ((c2 == 97) && alEqual(opstr, "l.alloc.fill")) {
			uses := xaBeA64MirAddUsesNofixed(rawArgs, vmap, vrepM, nil)
			defs := xaBeA64MirPlainDefs(defVids, vrepM)
			return xaAirRaMkMinst(opstr, uses, defs, allCallerClobs, 1)
		} else if ((c2 == 115) && alEqual(opstr, "l.store.wb")) {
			return xaAirRaMkMinst(
				opstr,
				xaBeA64MirAddUsesNofixed(rawArgs, vmap, vrepM, nil),
				nil,
				allCallerClobs,
				0,
			)
		} else if ((c2 == 109) && (alEqual(opstr, "l.memcpy") || alEqual(opstr, "l.memset"))) {
			uses := xaBeA64MirAddUsesRaw(rawArgs, 0, vmap, vrepM, []any{1, nil, nil, nil, 0}, 0, 0, nil, nil)
			clobbers := func() any { if alEqual(opstr, "l.memset") { return allCallerClobs }; return []any{"x0", "x1", "x2", "x3"} }()
			return xaAirRaMkMinst(opstr, uses, nil, clobbers, 0)
		} else if ((c2 == 115) && alEqual(opstr, "l.sys")) {
			uses := xaBeA64MirAddUsesRaw(rawArgs, 0, vmap, vrepM, []any{2, nil, nil, nil, 0}, 0, 0, nil, nil)
			defs := func() any { if (defVids == nil) { return nil }; return xaBeA64MirBuildDefsLoop(defVids, 0, vrepM, true, nil, 0, nil, nil, 0, 0, nil, nil) }()
			return xaAirRaMkMinst(opstr, uses, defs, []any{"x0", "x1", "x2", "x3", "x4", "x5", "x8"}, 0)
		} else if ((c2 == 105) && alEqual(opstr, "l.isa")) {
			ka := xaAirVGetAttr(xaAirInstAttrs(ins), "isa")
			kind := func() any { if ((!(ka == nil)) && stringp(alTail(ka))) { return alTail(ka) }; return "" }()
			clobbers := func() any {
				if (alEqual(kind, "a64-hvc0") || alEqual(kind, "a64-smc0")) {
					return alCons("flags", allCallerClobs)
				} else if (alEqual(kind, "a64-rndr") || alEqual(kind, "a64-rndrrs")) {
					return []any{"flags"}
				} else {
					return nil
				}
			}()
			uses := xaBeA64MirAddUsesNofixed(rawArgs, vmap, vrepM, nil)
			defs := xaBeA64MirPlainDefs(defVids, vrepM)
			return xaAirRaMkMinst(opstr, uses, defs, clobbers, 0)
		} else {
			uses := xaBeA64MirAddUsesNofixed(rawArgs, vmap, vrepM, nil)
			defs := xaBeA64MirPlainDefs(defVids, vrepM)
			return xaAirRaMkMinst(opstr, uses, defs, nil, 0)
		}
	} else if ((c0 == 118) || ((c0 == 104) && (alEqual(opstr, "h.const") || alEqual(opstr, "h.refine")))) {
		uses := xaBeA64MirAddUsesNofixed(rawArgs, vmap, vrepM, nil)
		defs := xaBeA64MirPlainDefs(defVids, vrepM)
		return xaAirRaMkMinst(opstr, uses, defs, nil, 0)
	} else if ((c0 == 99) && alEqual(opstr, "call.ext")) {
		cargs := func() any { if (pairp(rawArgs) && pairp(alTail(rawArgs))) { return alTail(alTail(rawArgs)) }; return nil }()
		uses := xaBeA64MirAddUsesNofixed(cargs, vmap, vrepM, nil)
		defs := func() any { if (defVids == nil) { return nil }; return xaBeA64MirBuildDefs(defVids, 0, vrepM, opstr, target, true, nil, 0, 0, nil, nil) }()
		clobs := xaAppendFast(allCallerClobs, xaAirRaTgtRoot(target))
		return xaAirRaMkMinst(opstr, uses, defs, clobs, 3)
	} else if ((c0 == 99) && alEqual(opstr, "call.ext.raw")) {
		cargs := func() any { if (pairp(rawArgs) && pairp(alTail(rawArgs))) { return alTail(alTail(rawArgs)) }; return nil }()
		uses := xaBeA64MirAddUsesNofixed(cargs, vmap, vrepM, nil)
		defs := func() any { if (defVids == nil) { return nil }; return xaBeA64MirBuildDefs(defVids, 0, vrepM, opstr, target, true, nil, 0, 0, nil, nil) }()
		return xaAirRaMkMinst(opstr, uses, defs, allCallerClobs, 2)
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
		rtGcP := func() any { if (rtCallee == nil) { return true }; return (!alTruthy(xaBeA64RtNogcP(rtCallee))) }()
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
				return alAnd((!(rtCallee == nil)), func() any { return xaBeA64RtVariadicP(rtCallee) })
			},
		)
		lay := func() any { if alTruthy(callP) { return xaAirIntCallLayout(ins, target) }; return nil }()
		fixedCallP := alAnd(callP, func() any { return ((!alTruthy(cloCallP)) && (!alTruthy(varRtP))) })
		uses := func() any {
			if alTruthy(fixedCallP) {
				ucfg := xaBeA64MirMkUseCfg(opstr, target, true, nil, lay)
				return xaBeA64MirAddUsesRaw(rawArgs, 0, vmap, vrepM, ucfg, 0, 0, nil, nil)
			} else {
				return xaBeA64MirAddUsesNofixed(rawArgs, vmap, vrepM, nil)
			}
		}()
		defs := func() any { if (defVids == nil) { return nil }; return xaBeA64MirBuildDefs(defVids, 0, vrepM, opstr, target, callP, nil, 0, 0, nil, lay) }()
		return xaAirRaMkMinst(opstr, uses, defs, clobbers, flags)
	}
}

// Collect `l.clo.self` destination vreg ids in one block so closure-self is captured from `x9` at entry.
func xaBeA64CollectCloSelfInsts(insts any, i any, n any, vmap any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		ins := xaAirVInstAt(insts, i)
		op := xaAirInstOp(ins)
		if (alEq(op, alSym("l.clo.self")) || alEqual(op, "l.clo.self")) {
			dvids := xaAirRaBridgeDstVids(xaAirInstDsts(ins), vmap, nil)
			return xaBeA64CollectCloSelfInsts(insts, alWrap((i + 1)), n, vmap, xaRevPrepend(dvids, acc))
		} else {
			return xaBeA64CollectCloSelfInsts(insts, alWrap((i + 1)), n, vmap, acc)
		}
	}
}

// Scan all blocks for `l.clo.self` destinations to attach them to the entry block's live parameters.
func xaBeA64CollectCloSelfBlks(blocks any, i any, n any, vmap any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		blk := xaAirVBlkAt(blocks, i)
		insts := xaAirBlkInsts(blk)
		acc1 := xaBeA64CollectCloSelfInsts(insts, 0, xaAirVNinsts(insts), vmap, acc)
		return xaBeA64CollectCloSelfBlks(blocks, alWrap((i + 1)), n, vmap, acc1)
	}
}

// Lower a block's AIR instructions into a list of RA MIR instructions.
func xaBeA64MirInstsLoop(insts any, i any, n any, vmap any, vrepM any, target any, allCallerClobs any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaBeA64MirInstsLoop(
			insts,
			alWrap((i + 1)),
			n,
			vmap,
			vrepM,
			target,
			allCallerClobs,
			alCons(xaBeA64MirInst(xaAirVInstAt(insts, i), vmap, vrepM, target, allCallerClobs), acc),
		)
	}
}

// Lower a block's AIR instructions into reversed RA MIR order while collecting flag bitmask (bit 512 for `h.case`)
// and `l.clo.self` destination vreg ids in one pass.
// local
func xaBeA64MirInstsRevCs(insts any, i any, n any, vmap any, vrepM any, target any, allCallerClobs any, acc any, fmask any, csAcc any) any {
	if (i >= n) {
		return []any{acc, fmask, csAcc}
	} else {
		ins := xaAirVInstAt(insts, i)
		op := xaBeA64OpStr(xaAirInstOp(ins))
		c0 := func() any { if (alLen(op) > 0) { return alAt(op, 0) }; return 0 }()
		mi := xaBeA64MirInstOp(ins, op, c0, vmap, vrepM, target, allCallerClobs)
		cs1 := func() any { if ((c0 == 108) && (alLen(op) > 2) && (alAt(op, 2) == 99) && alEqual(op, "l.clo.self")) { return xaRevPrepend(xaAirRaBridgeDstVids(xaAirInstDsts(ins), vmap, nil), csAcc) }; return csAcc }()
		extra := func() any { if ((c0 == 104) && alEqual(op, "h.case")) { return 512 }; return 0 }()
		return xaBeA64MirInstsRevCs(
			insts,
			alWrap((i + 1)),
			n,
			vmap,
			vrepM,
			target,
			allCallerClobs,
			alCons(mi, acc),
			(fmask | (xaAirRaMinstFlags(mi) | extra)),
			cs1,
		)
	}
}

// Lower a block's AIR instructions into reversed RA MIR order while OR-ing their safepoint/call/catch flag bitmask.
func xaBeA64MirInstsRev(insts any, i any, n any, vmap any, vrepM any, target any, allCallerClobs any, acc any, fmask any) any {
	r := xaBeA64MirInstsRevCs(insts, i, n, vmap, vrepM, target, allCallerClobs, acc, fmask, nil)
	return alCons(alHead(r), alHead(alTail(r)))
}

// Lower all AIR blocks and terminators into RA MIR blocks while collecting `l.clo.self` vreg ids,
// `h.case` hints, frame-retaining tailcall safepoints, and abnormal catch edges in a single pass.
// local
func xaBeA64MirBlocksLoopCs(blocks any, i any, n any, bmap any, bpvids any, vmap any, vrepM any, abnEdgesM any, target any, allCallerClobs any, blkAcc any, spP any, catchP any, csAcc any, fnLay any) any {
	if (i >= n) {
		csVids := func() any { if (csAcc == nil) { return nil }; return reverse(csAcc) }()
		mblks0 := xaAirListToVec(reverse(blkAcc))
		mblks := func() any {
			if (pairp(csVids) && (alLen(mblks0) > 0)) {
				b0 := alVecRef(mblks0, 0)
				return alPut(mblks0, 0, alPut(b0, 3, xaAppendFast(alVecRef(b0, 3), csVids)))
			} else {
				return mblks0
			}
		}()
		return []any{mblks, spP, catchP, csVids}
	} else {
		blk := xaAirVBlkAt(blocks, i)
		bname := xaAirBlkName(blk)
		battrs := xaAirBlkAttrs(blk)
		coldP := alAnd(pairp(battrs), func() any { return xaAirVHasAttrP(battrs, "cold") })
		handlerP := alAnd(pairp(battrs), func() any { return xaAirVHasAttrP(battrs, "handler") })
		params := alVecRef(bpvids, i)
		insts := xaAirBlkInsts(blk)
		ni := xaAirVNinsts(insts)
		miRes := xaBeA64MirInstsRevCs(insts, 0, ni, vmap, vrepM, target, allCallerClobs, nil, 0, csAcc)
		minstsRev := nth(0, miRes)
		bodyFmask := nth(1, miRes)
		csAcc1 := nth(2, miRes)
		tm := xaAirBlkTerm(blk)
		tmOp := xaBeA64OpStr(xaAirTermOp(tm))
		tmArgs := xaAirTermArgs(tm)
		tcallP := xaAirVTailcallOpP(tmOp)
		cloTcallP := alEqual(tmOp, "tailcall.clo")
		retP := alEqual(tmOp, "ret")
		cretP := alEqual(tmOp, "h.catch-ret")
		userTrapP := (alEqual(tmOp, "trap") &&
			pairp(tmArgs) &&
			alEqual(xaBeA64OpStr(xaAirVOpArg1(alHead(tmArgs))), "user"))
		varTrtP := alAnd(
			alEqual(tmOp, "tailcall.rt"),
			func() any {
				return alAnd(pairp(tmArgs), func() any { return xaBeA64RtVariadicP(xaAirVCalleeName(tmArgs)) })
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
				tmUcfg := xaBeA64MirMkUseCfg(tmOp, target, true, retP, xaAirIntTermLayout(tm, tmOp, fnLay, target))
				return xaBeA64MirAddUsesRaw(tmArgs, 0, vmap, vrepM, tmUcfg, 0, 0, nil, nil)
			} else {
				return xaBeA64MirAddUsesNofixed(tmArgs, vmap, vrepM, nil)
			}
		}()
		tmFlags := (func() any { if alTruthy(tcallP) { return 2 }; return 0 }() | func() any { if (alTruthy(cloTcallP) || alTruthy(varTrtP) || alTruthy(cretP) || alTruthy(userTrapP)) { return 1 }; return 0 }())
		tmMinst := xaAirRaMkMinst(tmOp, tmUses, nil, nil, tmFlags)
		minsts := reverse(alCons(tmMinst, minstsRev))
		allFmask := (bodyFmask | tmFlags)
		hcaseRefs := func() any { if ((bodyFmask & 512) == 0) { return alCons(nil, nil) }; return xaAirRaBridgeHcaseRefsInsts(insts, 0, ni, bmap, bpvids, vmap, nil, nil) }()
		trefs := xaAirRaBridgeBlkRefsLoop(tmArgs, bmap, bpvids, vmap, nil, nil)
		abnSuccs := alGet(abnEdgesM, i)
		normSuccs := xaAirRaIsetFromList(func() any { if (alHead(hcaseRefs) == nil) { return alHead(trefs) }; return xaAppendFast(alHead(hcaseRefs), alHead(trefs)) }())
		succs := func() any { if (abnSuccs == nil) { return normSuccs }; return xaAirRaIsetUnion(abnSuccs, normSuccs) }()
		ecs := func() any { if (alTail(hcaseRefs) == nil) { return alTail(trefs) }; return xaAppendFast(alTail(hcaseRefs), alTail(trefs)) }()
		ceTargets := func() any { if (!((bodyFmask & 64) == 0)) { return xaAirRaBridgeCatchEntersInsts(insts, 0, ni, bmap, nil) }; return nil }()
		blkCatch := alOr(
			handlerP,
			func() any {
				return alOr((!((allFmask & 192) == 0)), func() any { return cretP })
			},
		)
		blkSp := alOr(blkCatch, func() any { return (!((allFmask & 1) == 0)) })
		mblk := func() any { if (abnSuccs == nil) { return xaAirRaMkMblkHc(i, bname, coldP, handlerP, params, minsts, succs, ecs, ceTargets) }; return xaAirRaMkMblkHca(i, bname, coldP, handlerP, params, minsts, succs, ecs, ceTargets, normSuccs) }()
		return xaBeA64MirBlocksLoopCs(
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
			alCons(mblk, blkAcc),
			alOr(spP, func() any { return blkSp }),
			alOr(catchP, func() any { return blkCatch }),
			csAcc1,
			fnLay,
		)
	}
}

// Lower all AIR blocks and terminators into RA MIR blocks, marking frame-retaining tailcalls
// (`tailcall.clo`, variadic `tailcall.rt`) as safepoints and attaching abnormal catch edges.
func xaBeA64MirBlocksLoop(blocks any, i any, n any, bmap any, bpvids any, vmap any, vrepM any, abnEdgesM any, target any, allCallerClobs any, cloSelfVids any, blkAcc any, spP any, catchP any) any {
	res := xaBeA64MirBlocksLoopCs(
		blocks,
		i,
		n,
		bmap,
		bpvids,
		vmap,
		vrepM,
		abnEdgesM,
		target,
		allCallerClobs,
		blkAcc,
		spP,
		catchP,
		nil,
		nil,
	)
	mblks0 := nth(0, res)
	mblks := func() any {
		if (pairp(cloSelfVids) && (nth(3, res) == nil) && (alLen(mblks0) > 0)) {
			b0 := alVecRef(mblks0, 0)
			return alPut(mblks0, 0, alPut(b0, 3, xaAppendFast(alVecRef(b0, 3), cloSelfVids)))
		} else {
			return mblks0
		}
	}()
	return []any{mblks, nth(1, res), nth(2, res)}
}

// Fast pre-check for any `handler` block so catch-reachability worklist is skipped in non-catching functions.
func xaBeA64AnyHandlerBlkP(blocks any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(xaAirVBlkAt(blocks, i)), "handler")) {
		return true
	} else {
		return xaBeA64AnyHandlerBlkP(blocks, alWrap((i + 1)), n)
	}
}

// Read vreg use count from either a dense `(vmap . i64-vec)` pair or a legacy HAMT map (nil when 0/absent).
func xaBeA64UseCntGet(useCnt any, vname any) any {
	if mapp(useCnt) {
		return alGet(useCnt, vname)
	} else {
		vid := xaAirRaVmapGet(alHead(useCnt), vname)
		if (vid == nil) {
			return nil
		} else {
			c := alVecRef(alTail(useCnt), vid)
			if (c > 0) {
				return c
			} else {
				return nil
			}
		}
	}
}

// Test whether `vname` has at least one recorded use in either a dense `(vmap . i64-vec)` pair or a legacy HAMT map.
func xaBeA64UseCntHas(useCnt any, vname any) any {
	if mapp(useCnt) {
		return alHas(useCnt, vname)
	} else {
		vid := xaAirRaVmapGet(alHead(useCnt), vname)
		return ((!(vid == nil)) && (alVecRef(alTail(useCnt), vid) > 0))
	}
}

// Single self-tail-recursive 6-arg scanner counting all vreg uses across all blocks directly into mutable `!i64-vec` `uvec`
// (`binfo = (vec blks nb vmap)`, `iinfo = (cons insts ni)`). Zero HAMT allocations and zero cross-function `!i64-vec` calls.
// local
// !unique: uvec: !i64-vec
func xaBeA64CountFnUsesLoop(binfo any, bi any, iinfo any, ii any, ops any, uvec []int64) any {
	if pairp(ops) {
		op := alHead(ops)
		rest := alTail(ops)
		tag := xaAirVOpTag(op)
		if alEq(tag, alSym("var")) {
			vid := xaAirRaVmapGet(alAt(binfo, 2), xaAirVOpArg1(op))
			return xaBeA64CountFnUsesLoop(
				binfo,
				bi,
				iinfo,
				ii,
				rest,
				func() any { if (vid == nil) { return uvec }; return i64VecSet(uvec, vid, alWrap((alVecRef(uvec, vid) + 1))) }(),
			)
		} else if alEq(tag, alSym("blk-ref")) {
			ba := xaAirVOpArg2(op)
			return xaBeA64CountFnUsesLoop(
				binfo,
				bi,
				iinfo,
				ii,
				func() any { if (ba == nil) { return rest }; return xaAppendFast(ba, rest) }(),
				uvec,
			)
		} else if alEq(tag, alSym("sw-arm")) {
			ba := xaAirVOpArg2(xaAirVOpArg2(op))
			return xaBeA64CountFnUsesLoop(
				binfo,
				bi,
				iinfo,
				ii,
				func() any { if (ba == nil) { return rest }; return xaAppendFast(ba, rest) }(),
				uvec,
			)
		} else {
			return xaBeA64CountFnUsesLoop(binfo, bi, iinfo, ii, rest, uvec)
		}
	} else if ((!(iinfo == nil)) && (ii < alTail(iinfo))) {
		return xaBeA64CountFnUsesLoop(
			binfo,
			bi,
			iinfo,
			alWrap((ii + 1)),
			xaAirInstArgs(xaAirVInstAt(alHead(iinfo), ii)),
			uvec,
		)
	} else if (!(iinfo == nil)) {
		tm := xaAirBlkTerm(xaAirVBlkAt(alAt(binfo, 0), bi))
		return xaBeA64CountFnUsesLoop(
			binfo,
			alWrap((bi + 1)),
			nil,
			0,
			func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }(),
			uvec,
		)
	} else if (bi < alAt(binfo, 1)) {
		blk := xaAirVBlkAt(alAt(binfo, 0), bi)
		insts := xaAirBlkInsts(blk)
		ni := xaAirVNinsts(insts)
		if (ni > 0) {
			return xaBeA64CountFnUsesLoop(
				binfo,
				bi,
				alCons(insts, ni),
				1,
				xaAirInstArgs(xaAirVInstAt(insts, 0)),
				uvec,
			)
		} else {
			tm := xaAirBlkTerm(blk)
			return xaBeA64CountFnUsesLoop(
				binfo,
				alWrap((bi + 1)),
				nil,
				0,
				func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }(),
				uvec,
			)
		}
	} else {
		return uvec
	}
}

// Accumulate per-vreg use counts across all blocks into a dense `!i64-vec` with zero HAMT allocations.
func xaBeA64CountFnUsesV(blks any, nblks any, vmap any, nVregs any) any {
	return xaBeA64CountFnUsesLoop([]any{blks, nblks, vmap}, 0, nil, 0, nil, i64VecMake(nVregs, 0))
}

// Update fused `(mx hc hfp cmap)` scan tuple for one instruction during MIR lowering (zero allocation on plain ALU/mem ops).
// local
func xaBeA64MirScanInst(ins any, op any, c0 any, valtbl any, fnLblMap any, sc any) any {
	if (c0 == 108) {
		c2 := func() any { if (alLen(op) > 2) { return alAt(op, 2) }; return 0 }()
		if ((c2 == 97) && alEqual(op, "l.alloc")) {
			return []any{nth(0, sc), true, nth(2, sc), xaBeA64CallUsePut(nth(3, sc), "rt_alloc", 1)}
		} else if ((c2 == 97) && alEqual(op, "l.alloc.fill")) {
			return []any{
				xaBeA64Max2(nth(0, sc), 1),
				true,
				nth(2, sc),
				xaBeA64CallUsePut(xaBeA64CallUsePut(nth(3, sc), "rt_alloc", 1), "rt_rem_slot", 3),
			}
		} else if ((c2 == 115) && alEqual(op, "l.store.wb")) {
			return []any{nth(0, sc), true, nth(2, sc), xaBeA64CallUsePut(nth(3, sc), "rt_rem_slot", 3)}
		} else if ((c2 == 109) && alEqual(op, "l.memset")) {
			if alTruthy(nth(1, sc)) {
				return sc
			} else {
				return []any{nth(0, sc), true, nth(2, sc), nth(3, sc)}
			}
		} else if ((c2 == 102) && alEqual(op, "l.fp.get")) {
			if alTruthy(nth(2, sc)) {
				return sc
			} else {
				return []any{nth(0, sc), nth(1, sc), true, nth(3, sc)}
			}
		} else {
			return sc
		}
	} else if (c0 == 99) {
		args := xaAirInstArgs(ins)
		if (alEqual(op, "call") || alEqual(op, "call.u")) {
			flbl := xaBeA64FnLbl(xaAirVCalleeName(args), fnLblMap)
			return []any{
				nth(0, sc),
				true,
				nth(2, sc),
				xaBeA64CallUsePut(nth(3, sc), flbl, xaBeA64ArgsGprMask(alTail(args), valtbl)),
			}
		} else if (alEqual(op, "call.ext") || alEqual(op, "call.ext.raw")) {
			if alTruthy(nth(1, sc)) {
				return sc
			} else {
				return []any{nth(0, sc), true, nth(2, sc), nth(3, sc)}
			}
		} else if alEqual(op, "call.rt") {
			rtName := xaAirVCalleeName(args)
			varP := alAnd(stringp(rtName), func() any { return xaBeA64RtVariadicP(rtName) })
			need := func() any { if alTruthy(varP) { return xaBeA64Max2(0, alWrap((xaListLen(args) - 1))) }; return 0 }()
			cm1 := func() any {
				if stringp(rtName) {
					return xaBeA64CallUsePut(
						nth(3, sc),
						rtName,
						func() any { if alTruthy(varP) { return 3 }; return xaBeA64ArgsGprMask(alTail(args), valtbl) }(),
					)
				} else {
					return nth(3, sc)
				}
			}()
			return []any{xaBeA64Max2(nth(0, sc), need), true, nth(2, sc), cm1}
		} else if alEqual(op, "call.clo") {
			need := xaBeA64Max2(0, alWrap((xaListLen(args) - 1)))
			return []any{
				xaBeA64Max2(nth(0, sc), need),
				true,
				nth(2, sc),
				xaBeA64CallUsePut(nth(3, sc), "rt_call_clo", 7),
			}
		} else {
			return sc
		}
	} else if (c0 == 104) {
		args := xaAirInstArgs(ins)
		if alEqual(op, "h.mv.call") {
			need := xaBeA64Max2(0, alWrap((xaListLen(args) - 1)))
			return []any{
				xaBeA64Max2(nth(0, sc), need),
				true,
				nth(2, sc),
				xaBeA64CallUsePut(nth(3, sc), "rt_call_clo", 7),
			}
		} else if alEqual(op, "h.arena.enter") {
			return []any{nth(0, sc), true, nth(2, sc), xaBeA64CallUsePut(nth(3, sc), "rt_arena_enter", 0)}
		} else if alEqual(op, "h.arena.exit") {
			mvP := (xaListLen(xaAirInstDsts(ins)) > 1)
			need := func() any { if alTruthy(mvP) { return xaListLen(args) }; return 0 }()
			return []any{
				xaBeA64Max2(nth(0, sc), need),
				true,
				nth(2, sc),
				xaBeA64CallUsePut(
					nth(3, sc),
					func() any { if alTruthy(mvP) { return "rt_arena_exit_mv" }; return "rt_arena_exit" }(),
					func() any { if alTruthy(mvP) { return 0 }; return 1 }(),
				),
			}
		} else if alEqual(op, "h.clo.new") {
			na := xaListLen(args)
			if (na > 1) {
				return []any{
					xaBeA64Max2(nth(0, sc), na),
					true,
					nth(2, sc),
					xaBeA64CallUsePut(xaBeA64CallUsePut(nth(3, sc), "rt_alloc_clo", 15), "rt_rem_slot", 3),
				}
			} else {
				return sc
			}
		} else if alEqual(op, "h.catch.enter") {
			if alTruthy(nth(1, sc)) {
				return sc
			} else {
				return []any{nth(0, sc), true, nth(2, sc), nth(3, sc)}
			}
		} else {
			return sc
		}
	} else {
		return sc
	}
}

// Compact 7-arg fused MIR + frame/callee-mask instruction loop
// (`menv = (vec blocks bmap bpvids vmap vrep-m abn target clobs valtbl fn-lbl-map nhr-m fn-lay)`).
// local
func xaBeA64MirInstsRevScan(insts any, i any, n any, menv any, acc any, fmask any, csSc any) any {
	if (i >= n) {
		return []any{acc, fmask, alHead(csSc), alTail(csSc)}
	} else {
		ins := xaAirVInstAt(insts, i)
		op := xaBeA64OpStr(xaAirInstOp(ins))
		c0 := func() any { if (alLen(op) > 0) { return alAt(op, 0) }; return 0 }()
		vmap := alAt(menv, 3)
		mi := xaBeA64NhrDemoteCall(
			xaBeA64MirInstOp(ins, op, c0, vmap, alAt(menv, 4), alAt(menv, 6), alAt(menv, 7)),
			ins,
			op,
			c0,
			alAt(menv, 10),
		)
		cs0 := alHead(csSc)
		sc0 := alTail(csSc)
		cs1 := func() any { if ((c0 == 108) && (alLen(op) > 2) && (alAt(op, 2) == 99) && alEqual(op, "l.clo.self")) { return xaRevPrepend(xaAirRaBridgeDstVids(xaAirInstDsts(ins), vmap, nil), cs0) }; return cs0 }()
		sc1 := xaBeA64MirScanInst(ins, op, c0, alAt(menv, 8), alAt(menv, 9), sc0)
		extra := func() any { if ((c0 == 104) && alEqual(op, "h.case")) { return 512 }; return 0 }()
		return xaBeA64MirInstsRevScan(
			insts,
			alWrap((i + 1)),
			n,
			menv,
			alCons(mi, acc),
			(fmask | (xaAirRaMinstFlags(mi) | extra)),
			func() any { if (alEq(cs1, cs0) && alEq(sc1, sc0)) { return csSc }; return alCons(cs1, sc1) }(),
		)
	}
}

// Compact 7-arg fused MIR + frame/callee-mask block loop skipping `blk-refs-loop` on non-CFG terminators.
// `bflags`: bit 0 = `sp-p`, bit 1 = `catch-p`, bit 2 = `has-sw`.
// local
func xaBeA64MirBlocksLoopScan(i any, n any, menv any, blkAcc any, bflags any, csAcc any, sc any) any {
	if (i >= n) {
		csVids := func() any { if (csAcc == nil) { return nil }; return reverse(csAcc) }()
		mblks0 := xaAirListToVec(reverse(blkAcc))
		mblks := func() any {
			if (pairp(csVids) && (alLen(mblks0) > 0)) {
				b0 := alVecRef(mblks0, 0)
				return alPut(mblks0, 0, alPut(b0, 3, xaAppendFast(alVecRef(b0, 3), csVids)))
			} else {
				return mblks0
			}
		}()
		return []any{
			mblks,
			(!((bflags & 1) == 0)),
			(!((bflags & 2) == 0)),
			csVids,
			[]any{nth(0, sc), nth(1, sc), (!((bflags & 4) == 0)), nth(2, sc)},
			nth(3, sc),
		}
	} else {
		blocks := alAt(menv, 0)
		bmap := alAt(menv, 1)
		bpvids := alAt(menv, 2)
		vmap := alAt(menv, 3)
		vrepM := alAt(menv, 4)
		abnEdgesM := alAt(menv, 5)
		target := alAt(menv, 6)
		valtbl := alAt(menv, 8)
		fnLblMap := alAt(menv, 9)
		blk := xaAirVBlkAt(blocks, i)
		bname := xaAirBlkName(blk)
		battrs := xaAirBlkAttrs(blk)
		coldP := alAnd(pairp(battrs), func() any { return xaAirVHasAttrP(battrs, "cold") })
		handlerP := alAnd(pairp(battrs), func() any { return xaAirVHasAttrP(battrs, "handler") })
		params := alVecRef(bpvids, i)
		insts := xaAirBlkInsts(blk)
		ni := xaAirVNinsts(insts)
		miRes := xaBeA64MirInstsRevScan(insts, 0, ni, menv, nil, 0, alCons(csAcc, sc))
		minstsRev := nth(0, miRes)
		bodyFmask := nth(1, miRes)
		csAcc1 := nth(2, miRes)
		sc1 := nth(3, miRes)
		tm := xaAirBlkTerm(blk)
		tmOp := xaBeA64OpStr(xaAirTermOp(tm))
		tmArgs := xaAirTermArgs(tm)
		tc0 := func() any { if (alLen(tmOp) > 0) { return alAt(tmOp, 0) }; return 0 }()
		tcallP := alAnd((tc0 == 116), func() any { return xaAirVTailcallOpP(tmOp) })
		cloTcallP := alAnd(tcallP, func() any { return alEqual(tmOp, "tailcall.clo") })
		retP := ((tc0 == 114) && alEqual(tmOp, "ret"))
		cretP := ((tc0 == 104) && alEqual(tmOp, "h.catch-ret"))
		userTrapP := ((tc0 == 116) &&
			alEqual(tmOp, "trap") &&
			pairp(tmArgs) &&
			alEqual(xaBeA64OpStr(xaAirVOpArg1(alHead(tmArgs))), "user"))
		varTrtP := alAnd(
			tcallP,
			func() any {
				return alAnd(
					alEqual(tmOp, "tailcall.rt"),
					func() any {
						return alAnd(pairp(tmArgs), func() any { return xaBeA64RtVariadicP(xaAirVCalleeName(tmArgs)) })
					},
				)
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
				tmUcfg := xaBeA64MirMkUseCfg(
					tmOp,
					target,
					true,
					retP,
					xaAirIntTermLayout(tm, tmOp, alAt(menv, 11), target),
				)
				return xaBeA64MirAddUsesRaw(tmArgs, 0, vmap, vrepM, tmUcfg, 0, 0, nil, nil)
			} else {
				return xaBeA64MirAddUsesNofixed(tmArgs, vmap, vrepM, nil)
			}
		}()
		tmFlags := (func() any { if alTruthy(tcallP) { return 2 }; return 0 }() | func() any { if (alTruthy(cloTcallP) || alTruthy(varTrtP) || alTruthy(cretP) || alTruthy(userTrapP)) { return 1 }; return 0 }())
		tmMinst := xaAirRaMkMinst(tmOp, tmUses, nil, nil, tmFlags)
		minsts := reverse(alCons(tmMinst, minstsRev))
		allFmask := (bodyFmask | tmFlags)
		hcaseRefs := func() any { if ((bodyFmask & 512) == 0) { return alCons(nil, nil) }; return xaAirRaBridgeHcaseRefsInsts(insts, 0, ni, bmap, bpvids, vmap, nil, nil) }()
		hasCfgP := (((tc0 == 98) && alEqual(tmOp, "br")) ||
			((tc0 == 106) && alEqual(tmOp, "jump")) ||
			((tc0 == 115) && alEqual(tmOp, "switch")))
		trefs := func() any { if alTruthy(hasCfgP) { return xaAirRaBridgeBlkRefsLoop(tmArgs, bmap, bpvids, vmap, nil, nil) }; return alCons(nil, nil) }()
		abnSuccs := alGet(abnEdgesM, i)
		normSuccs := xaAirRaIsetFromList(func() any { if (alHead(hcaseRefs) == nil) { return alHead(trefs) }; return xaAppendFast(alHead(hcaseRefs), alHead(trefs)) }())
		succs := func() any { if (abnSuccs == nil) { return normSuccs }; return xaAirRaIsetUnion(abnSuccs, normSuccs) }()
		ecs := func() any { if (alTail(hcaseRefs) == nil) { return alTail(trefs) }; return xaAppendFast(alTail(hcaseRefs), alTail(trefs)) }()
		ceTargets := func() any { if (!((bodyFmask & 64) == 0)) { return xaAirRaBridgeCatchEntersInsts(insts, 0, ni, bmap, nil) }; return nil }()
		blkCatch := alOr(
			handlerP,
			func() any {
				return alOr((!((allFmask & 192) == 0)), func() any { return cretP })
			},
		)
		blkSp := alOr(blkCatch, func() any { return (!((allFmask & 1) == 0)) })
		isSw := ((tc0 == 115) && alEqual(tmOp, "switch"))
		bf1 := (bflags | (func() any { if alTruthy(blkSp) { return 1 }; return 0 }() | (func() any { if alTruthy(blkCatch) { return 2 }; return 0 }() | func() any { if alTruthy(isSw) { return 4 }; return 0 }())))
		sc2 := func() any {
			if alTruthy(tcallP) {
				if (alEqual(tmOp, "tailcall") || alEqual(tmOp, "tailcall.u")) {
					flbl := xaBeA64FnLbl(xaAirVCalleeName(tmArgs), fnLblMap)
					return []any{
						nth(0, sc1),
						nth(1, sc1),
						nth(2, sc1),
						xaBeA64CallUsePut(nth(3, sc1), flbl, xaBeA64ArgsGprMask(alTail(tmArgs), valtbl)),
					}
				} else if alTruthy(cloTcallP) {
					tneed := xaBeA64Max2(0, alWrap((xaListLen(tmArgs) - 1)))
					return []any{
						xaBeA64Max2(nth(0, sc1), tneed),
						true,
						nth(2, sc1),
						xaBeA64CallUsePut(nth(3, sc1), "rt_call_clo", 7),
					}
				} else if alEqual(tmOp, "tailcall.rt") {
					rtName := xaAirVCalleeName(tmArgs)
					tneed := func() any { if alTruthy(varTrtP) { return xaBeA64Max2(0, alWrap((xaListLen(tmArgs) - 1))) }; return 0 }()
					cm2 := func() any {
						if stringp(rtName) {
							return xaBeA64CallUsePut(
								nth(3, sc1),
								rtName,
								func() any { if alTruthy(varTrtP) { return 3 }; return xaBeA64ArgsGprMask(alTail(tmArgs), valtbl) }(),
							)
						} else {
							return nth(3, sc1)
						}
					}()
					return []any{xaBeA64Max2(nth(0, sc1), tneed), true, nth(2, sc1), cm2}
				} else {
					return sc1
				}
			} else if alTruthy(userTrapP) {
				tneed := xaBeA64Max2(0, alWrap((xaListLen(tmArgs) - 1)))
				return []any{
					xaBeA64Max2(nth(0, sc1), tneed),
					true,
					nth(2, sc1),
					xaBeA64CallUsePut(nth(3, sc1), "rt_b_error", 3),
				}
			} else if alTruthy(cretP) {
				return []any{nth(0, sc1), true, nth(2, sc1), xaBeA64CallUsePut(nth(3, sc1), "rt_arena_unwind_to", 3)}
			} else {
				return sc1
			}
		}()
		mblk := func() any { if (abnSuccs == nil) { return xaAirRaMkMblkHc(i, bname, coldP, handlerP, params, minsts, succs, ecs, ceTargets) }; return xaAirRaMkMblkHca(i, bname, coldP, handlerP, params, minsts, succs, ecs, ceTargets, normSuccs) }()
		return xaBeA64MirBlocksLoopScan(alWrap((i + 1)), n, menv, alCons(mblk, blkAcc), bf1, csAcc1, sc2)
	}
}

// Build AArch64 MIR together with fused frame scan `(max-stage has-call has-sw has-fp)` and `call-use-m` in one pass.
func xaBeA64BuildMirWithScan(airFn any, target any, fnLblMap any) any {
	return xaBeA64BuildMirWithScanNhr(airFn, target, fnLblMap, nil)
}

// `xa-be-a64-build-mir-with-scan` with an NHR callee map `nhr-m`: direct calls to its members are not GC safepoints.
func xaBeA64BuildMirWithScanNhr(airFn any, target any, fnLblMap any, nhrM any) any {
	blocks := xaAirFnBlocks(airFn)
	nblks := xaAirVNblks(blocks)
	valtbl := xaAirFnValtbl(airFn)
	vars := xaAirVOrderedVars(airFn)
	vr := xaAirRaBridgeVregsV(vars, valtbl)
	vmap := nth(0, vr)
	vrepM := nth(1, vr)
	vregs := nth(2, vr)
	bmap := xaAirRaBridgeBlkMapLoop(blocks, 0, nblks, map[any]any{})
	bpvids := xaAirRaBridgeBlkParamVidsLoop(blocks, 0, nblks, vmap, nil)
	abnEdgesM := func() any {
		if ((nblks == 0) || (!(alTruthy(xaBeA64AnyHandlerBlkP(blocks, 0, nblks))))) {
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
	allCallerClobs := xaAirRaTgtAllCaller(target)
	mirVrepM := func() any { if alTruthy(xaBeA64VregsHasFpP(vregs, 0, alLen(vregs))) { return vrepM }; return nil }()
	menv := []any{
		blocks,
		bmap,
		bpvids,
		vmap,
		mirVrepM,
		abnEdgesM,
		target,
		allCallerClobs,
		valtbl,
		fnLblMap,
		nhrM,
		xaAirIntFnLayout(airFn, target),
	}
	bres := xaBeA64MirBlocksLoopScan(0, nblks, menv, nil, 0, nil, []any{0, nil, nil, map[any]any{}})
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
		nth(3, bres),
		nth(4, bres),
		nth(5, bres),
	}
}

// Build the AArch64 MIR function, vreg/block maps, representation map, and closure-self vregs for RA.
func xaBeA64BuildMir(airFn any, target any) any {
	blocks := xaAirFnBlocks(airFn)
	nblks := xaAirVNblks(blocks)
	valtbl := xaAirFnValtbl(airFn)
	vars := xaAirVOrderedVars(airFn)
	vr := xaAirRaBridgeVregsV(vars, valtbl)
	vmap := nth(0, vr)
	vrepM := nth(1, vr)
	vregs := nth(2, vr)
	bmap := xaAirRaBridgeBlkMapLoop(blocks, 0, nblks, map[any]any{})
	bpvids := xaAirRaBridgeBlkParamVidsLoop(blocks, 0, nblks, vmap, nil)
	abnEdgesM := func() any {
		if ((nblks == 0) || (!(alTruthy(xaBeA64AnyHandlerBlkP(blocks, 0, nblks))))) {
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
	allCallerClobs := xaAirRaTgtAllCaller(target)
	mirVrepM := func() any { if alTruthy(xaBeA64VregsHasFpP(vregs, 0, alLen(vregs))) { return vrepM }; return nil }()
	bres := xaBeA64MirBlocksLoopCs(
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
		nil,
		nil,
		nil,
		nil,
		xaAirIntFnLayout(airFn, target),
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
		nth(3, bres),
	}
}

// Lower one AIR `c` instruction (`call`, `call.u`, `call.rt`, `call.ext*`, `call.clo`); direct calls stage arguments and
// receive results only through the B-owned xa-be-a64-call-stage-args / xa-be-a64-call-recv protocol helpers.
func xaBeA64LowerInstOpC(ins any, ctx any, st any, opstr any, args any, dsts any, valtbl any) any {
	fnLblMap := alAt(ctx, 0)
	dataMap := alAt(ctx, 1)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	fr := alAt(ctx, 4)
	if (alEqual(opstr, "call") || alEqual(opstr, "call.u")) {
		cname := xaAirVCalleeName(args)
		flbl := xaBeA64FnLbl(cname, fnLblMap)
		useCntM := alAt(ctx, 8)
		st0 := func() any { if alTruthy(xaBeA64DstsNeedMvP(dsts, useCntM, nil)) { return xaBeA64Emit([]any{alSym("str-x"), 31, 28, 224}, st) }; return st }()
		st1 := func() any {
			__th_1 := st0
			__th_2 := xaBeA64CallStageArgs(ins, args, valtbl, locMap, vmap, fr, dataMap, __th_1)
			return xaBeA64Emit([]any{alSym("bl"), flbl}, __th_2)
		}()
		return xaBeA64CallRecv(ins, dsts, locMap, vmap, fr, useCntM, st1)
	} else if alEqual(opstr, "call.rt") {
		return xaBeA64EmitCallRtEx(dsts, args, locMap, vmap, fr, valtbl, dataMap, alAt(ctx, 8), st)
	} else if (alEqual(opstr, "call.ext") || alEqual(opstr, "call.ext.raw")) {
		cmodC := func() any { if (alLen(ctx) > 13) { return alAt(ctx, 13) }; return nil }()
		td := func() any { if (cmodC == nil) { return nil }; return xaCmodTargetDesc(cmodC) }()
		return xaBeA64EmitCallExt(
			alEqual(opstr, "call.ext.raw"),
			dsts,
			args,
			locMap,
			vmap,
			fr,
			valtbl,
			dataMap,
			cmodC,
			td,
			st,
		)
	} else if alEqual(opstr, "call.clo") {
		return xaBeA64EmitCallCloEx(dsts, args, locMap, vmap, fr, valtbl, dataMap, alAt(ctx, 8), st)
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_a64: ", opstr))
	}
}

// Root symbol of AArch64 MIR dumps: `xa-air-a64-mir-dump` until W13-A switches to `xa-air-a64-mir-dump-v2`.
func xaBeA64MirDumpRoot() any {
	return "xa-air-a64-mir-dump"
}

// Collect all rodata pool labels referenced by `adr-lbl`/`adrp`/`add-lo12` in AArch64 MIR `insts`.
func xaBeA64T2CollectRoLbls(insts any, acc any) any {
	if (insts == nil) {
		return acc
	} else {
		ins := alHead(insts)
		op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
		lbl := func() any {
			if ((alEq(op, alSym("adr-lbl")) || alEq(op, alSym("adrp"))) &&
				(xaListLen(ins) >= 3) &&
				stringp(nth(2, ins))) {
				return nth(2, ins)
			} else if (alEq(op, alSym("add-lo12")) && (xaListLen(ins) >= 4) && stringp(nth(3, ins))) {
				return nth(3, ins)
			} else {
				return nil
			}
		}()
		return xaBeA64T2CollectRoLbls(
			alTail(insts),
			func() any { if stringp(lbl) { return alPut(acc, lbl, true) }; return acc }(),
		)
	}
}

// Scan reversed `xcmdata` for immutable 8B AArch64 pool entries `(50) (0 lbl) (46 bits)` whose `lbl` is in `want`.
func xaBeA64T2RodataScan(xs any, want any, seen any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		d0 := alHead(xs)
		r1 := alTail(xs)
		if (pairp(d0) &&
			alEq(alHead(d0), 46) &&
			numberp(alHead(alTail(d0))) &&
			pairp(r1) &&
			pairp(alHead(r1)) &&
			alEq(alHead(alHead(r1)), 0) &&
			stringp(alHead(alTail(alHead(r1)))) &&
			alHas(want, alHead(alTail(alHead(r1)))) &&
			(!(alHas(seen, alHead(alTail(alHead(r1)))))) &&
			pairp(alTail(r1)) &&
			alEqual(alHead(alTail(r1)), []any{50})) {
			lbl := alHead(alTail(alHead(r1)))
			bits := alHead(alTail(d0))
			row := alCat(" (", alCat(xaIrSexpEsc(lbl), alCat(" ", alCat(alStr(bits), ")"))))
			return xaBeA64T2RodataScan(alTail(r1), want, alPut(seen, lbl, true), alCat(row, acc))
		} else {
			return xaBeA64T2RodataScan(r1, want, seen, acc)
		}
	}
}

// Format optional ` (rodata (LBL BITS) ...)` evidence section for AArch64 rodata constants referenced in `ir-list`.
func xaBeA64T2FmtRodata(irList any, xcmdata any) any {
	if (xcmdata == nil) {
		return ""
	} else {
		want := xaBeA64T2CollectRoLbls(irList, map[any]any{})
		if (alLen(want) == 0) {
			return ""
		} else {
			rows := xaBeA64T2RodataScan(xcmdata, want, map[any]any{}, "")
			if alEqual(rows, "") {
				return ""
			} else {
				return alCat(" (rodata", alCat(rows, ")"))
			}
		}
	}
}

// Text appended to one AArch64 dump entry for AIR function `afn`, MIR `ir-list` and `xcmdata`: includes `(rodata ...)`
// when `ir-list` loads rodata pool constants for Tier-2 out-slot calls.
func xaBeA64MirDumpEvData(afn any, irList any, xcmdata any) any {
	t2 := xaBeA64Tier2DumpEv(afn, irList)
	if alEqual(t2, "") {
		return ""
	} else {
		ro := func() any { if (xaBeA64Tier2OutBytes(afn) > 0) { return xaBeA64T2FmtRodata(irList, xcmdata) }; return "" }()
		return alCat(" (ev 1 ", alCat(t2, alCat(ro, ")")))
	}
}

// Text appended to one AArch64 dump entry for AIR function `afn` and its MIR `ir-list`: the evidence element
// ` (ev 1 (air-fn ...) (tier2-v1 ...))` of xa-be-a64-mir-dump-ev-data, carried under today's `-v1` root too (W13-A adds
// `csp-v1` with the `-v2` root).
func xaBeA64MirDumpEv(afn any, irList any) any {
	return xaBeA64MirDumpEvData(afn, irList, nil)
}

// Header of a Typed Alien-S AArch64 MIR dump in `mode`: today's `-v1` root with no AIR-H and no AIR-L (W13-A prints
// the `-v2` root with the verified AIR-L module `air-l`).
func xaBeA64MirDumpHead(mode any, airH any, airL any) any {
	return alCat("(", alCat(xaBeA64MirDumpRoot(), alCat(" \"", alCat(mode, "\" nil nil\n"))))
}

