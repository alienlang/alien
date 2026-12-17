// [Alien pure view (go) | 92 fns, 0 structs | 0 effectful]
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
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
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

// Set up the native thread/heap and find xa-cli-main in the finished export table (optional `--` list build & SSE4.1 probe).
func xaAirM4bTrampStartPrefixIrOpts(ddP any, sse41P any, acc any) any {
	__th_1 := acc
	__th_2 := xaAirM4bTrampStartPrefixIrA(__th_1)
	return xaAirM4bTrampStartPrefixIrBOpts(ddP, sse41P, __th_2)
}

// Set up the native thread/heap and find xa-cli-main in the finished export table.
func xaAirM4bTrampStartPrefixIr(acc any) any {
	return xaAirM4bTrampStartPrefixIrOpts(true, true, acc)
}

// Segment A of `xa-air-m4b-tramp-start-prefix-ir`: emits `_start`.
func xaAirM4bTrampStartPrefixIrA(acc any) any {
	return xaAsm(
		acc,
		label("_start"),
		movRm(7, 4, 0),
		leaRm(6, 4, 8),
		movRipr("rt_cli_argc", 7),
		movRipr("rt_cli_argv", 6),
		movRr(2, 7),
		addRi(2, 1),
		shlRi(2, 3),
		addRr(2, 6),
		movRipr("rt_cli_envp", 2),
		andRi(4, -16),
		movRi(15, 1),
		label(".Lm4b_pre_lp"),
		movRrip(8, "rt_cli_argc"),
		cmpRr(15, 8),
		jcc("ge", ".Lm4b_pre_dn"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 15),
		cmpRi(7, 0),
		jcc("e", ".Lm4b_pre_dn"),
		leaRip(6, "m4b_fl_dashdash"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_pre_dn"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 15),
		leaRip(6, "m4b_fl_sbworker"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_pre_gc"),
		movRi(0, 1),
		movRipr("rt_opt_sbworker", 0),
		jmp(".Lm4b_pre_nx"),
		label(".Lm4b_pre_gc"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 15),
		leaRip(6, "m4b_fl_gcsize"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_pre_gcsz"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 15),
		leaRip(6, "m4b_fl_gcthresh"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_pre_gcsz"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 15),
		leaRip(6, "m4b_fl_gcs"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_pre_nx"),
		label(".Lm4b_pre_gcsz"),
		addRi(15, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(15, 8),
		jcc("ge", ".Lm4b_pre_dn"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 15),
		cmpRi(7, 0),
		jcc("e", ".Lm4b_pre_dn"),
		movRi(0, 0),
		movRi(1, 0),
		label(".Lm4b_num_lp"),
		movzxRx8(2, 7, 1),
		cmpRi(2, 0),
		jcc("e", ".Lm4b_num_dn"),
		subRi(2, 48),
		cmpRi(2, 0),
		jcc("l", ".Lm4b_pre_nx"),
		cmpRi(2, 9),
		jcc("g", ".Lm4b_pre_nx"),
		imulRri(0, 0, 10),
		addRr(0, 2),
		cmpRi(0, 1073741824),
		jcc("le", ".Lm4b_num_nx"),
		movRi(0, 1073741824),
		label(".Lm4b_num_nx"),
		addRi(1, 1),
		jmp(".Lm4b_num_lp"),
		label(".Lm4b_num_dn"),
		cmpRi(1, 0),
		jcc("e", ".Lm4b_pre_nx"),
		cmpRi(0, 65536),
		jcc("ae", ".Lm4b_num_ok"),
		movRi(0, 65536),
		label(".Lm4b_num_ok"),
		addRi(0, 4095),
		andRi(0, -4096),
		movRipr("rt_semi_size", 0),
		label(".Lm4b_pre_nx"),
		addRi(15, 1),
		jmp(".Lm4b_pre_lp"),
		label(".Lm4b_pre_dn"),
	)
}

// Segment B of `xa-air-m4b-tramp-start-prefix-ir`: continues `_start` (`.Lm4b_env_nogc` .. `.Lm4b_chk_climain`).
func xaAirM4bTrampStartPrefixIrBOpts(ddP any, sse41P any, acc any) any {
	a0 := xaAsm(
		acc,
		movRi(7, 0),
		movRi(6, 131072),
		movRi(2, 3),
		movRi(10, 34),
		movRi(8, -1),
		movRi(9, 0),
		movRi(0, 9),
		syscall(),
		cmpRi(0, 0),
		jcc("le", ".Lm4b_oom"),
		movRr(14, 0),
		movRi(7, 4097),
		movRr(6, 14),
		movRi(0, 158),
		syscall(),
		cmpRi(0, 0),
		jcc("l", ".Lm4b_oom"),
		movGsr(0, 14),
		movRi(11, 7),
		movGsr(65480, 11),
		movRrip(3, "rt_semi_size"),
		movRr(7, 3),
		call("rt_w1s_init_heap"),
		cmpRi(0, 0),
		jcc("le", ".Lm4b_oom"),
		movRr(2, 0),
		addRr(2, 3),
		movGsr(16, 0),
		movGsr(24, 2),
		movGsr(32, 3),
		movRr(12, 0),
		movRr(13, 2),
		movRr(0, 4),
		subRi(0, 6291456),
		movGsr(504, 0),
		leaRip(0, "rt_str_empty"),
		addRi(0, 2),
		movRipr("rt_val_empty_str", 0),
		movRi(5, 0),
		movRi(3, 7),
		movRi(14, 7),
		movRi(15, 7),
		call("rt_sigaction_ign_pipe"),
		call("rt_init_main_stk"),
		call("m4b_detect_cpu_features"),
		call("rt_cli_env_telemetry"),
		testRi(0, 1),
		jcc("e", ".Lm4b_env_nogc"),
		movRi(1, 1),
		movRipr("m4b_opt_gcstats", 1),
		label(".Lm4b_env_nogc"),
		testRi(0, 2),
		jcc("e", ".Lm4b_env_noprof"),
		movRi(1, 1),
		movRipr("m4b_opt_profile", 1),
		movRipr("m4b_opt_profjson", 1),
		label(".Lm4b_env_noprof"),
		leaRip(7, "m4b_str_t_raw"),
		movRi(6, 1),
		call("rt_intern_buf"),
		movRipr("rt_val_t", 0),
	)
	a0b := xaRtDetectCallsOnto(sse41P, a0)
	a1 := func() any { if alTruthy(ddP) { return xaAsm(a0b, call("m4b_parse_cli_dashdash")) }; return a0b }()
	return xaAsm(
		a1,
		call("xa_init_program"),
		call("rt_freeze_const_globals"),
		movRrip(0, "rt_opt_sbworker"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_chk_climain"),
		jmp("rt_sandbox_worker_main"),
		label(".Lm4b_chk_climain"),
		leaRip(7, "xa_exports_table"),
		leaRip(6, "m4b_cstr_xa_cli_main"),
		call("rt_find_export"),
		cmpRi(0, 0),
	)
}

// Shared profile + GC-stats epilogue for custom CLI and generic startup paths.
// local
func xaAirM4bTrampProfGcEpi(gcLbl any, exitLbl any, acc any) any {
	return xaAsm(
		acc,
		movRrip(0, "m4b_opt_profile"),
		movRrip(1, "m4b_opt_profjson"),
		orRr(0, 1),
		cmpRi(0, 0),
		jcc("e", gcLbl),
		movRr(7, 1),
		call("rt_print_profile"),
		label(gcLbl),
		movRrip(0, "m4b_opt_gcstats"),
		cmpRi(0, 0),
		jcc("e", exitLbl),
		call("m4b_print_gc_stats"),
	)
}

// Emit a stderr string print (`rt_write_cstr(2, msg_lbl + 2)`).
// local
func xaAirM4bWriteCstrFd2(msgLbl any, acc any) any {
	return xaAsm(acc, movRi(7, 2), leaRip(6, msgLbl), addRi(6, 2), call("rt_write_cstr"))
}

// Call the custom CLI and preserve its exit status, profiling and GC-stat epilogue.
func xaAirM4bTrampStartCustomIr(acc any) any {
	return xaAsm(
		acc,
		movRr(7, 0),
		movRi(6, 0),
		movRr(2, 4),
		call("rt_call_clo"),
		movRr(14, 0),
		xaAirM4bTrampProfGcEpi(".Lm4b_climain_gc", ".Lm4b_climain_exit"),
		label(".Lm4b_climain_exit"),
		movRi(7, 0),
		testRi(14, 7),
		jcc("ne", ".Lm4b_do_exit"),
		movRr(7, 14),
		sarRi(7, 3),
		jmp(".Lm4b_do_exit"),
	)
}

// Validate generic runtime flags and dispatch --call, --jit-aln, the REPL or compile daemon.
func xaAirM4bTrampStartGenericIr(acc any) any {
	return xaAsm(
		acc,
		label(".Lm4b_nocli"),
		call("rt_cli_validate_flags"),
		call("m4b_run_cli_call"),
		xaAirM4bTrampProfGcEpi(".Lm4b_nocli_gc", ".Lm4b_exit0"),
	)
}

// Terminate with the selected status, or report startup heap mapping failure.
func xaAirM4bTrampStartExitIr(acc any) any {
	return xaAsm(
		acc,
		label(".Lm4b_exit0"),
		movRi(7, 0),
		label(".Lm4b_do_exit"),
		movRi(0, 231),
		syscall(),
		label(".Lm4b_oom"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_init_oom"),
		movRi(2, 64),
		movRi(0, 1),
		syscall(),
		movRi(7, 1),
		movRi(0, 231),
		syscall(),
	)
}

// Emit M4b low-level startup/CLI helpers with optional `m4b_parse_cli_dashdash` (only needed when `cli-args` is live).
func xaAirM4bTrampCliHelpersIrOpts(ddP any, sse41P any, acc any) any {
	a0 := xaAirM4bTrampCliHelpersIrA(acc)
	a := xaAirM4bTrampCliHelpersIrB(xaRtDetectDefsOnto(sse41P, a0))
	if alTruthy(ddP) {
		return xaAirM4bTrampCliHelpersIrC(a)
	} else {
		return a
	}
}

// Emit M4b low-level startup/CLI helpers (`m4b_detect_cpu_features`, `m4b_cstr_eq/len`, `m4b_write_u64`, `m4b_print_gc_stats`, `--` parser).
func xaAirM4bTrampCliHelpersIr(acc any) any {
	return xaAirM4bTrampCliHelpersIrOpts(true, true, acc)
}

// Emit the startup feature detector and the C-string equality helper.
func xaAirM4bTrampCliHelpersIrA(acc any) any {
	a := xaAsm(
		acc,
		label("m4b_detect_cpu_features"),
		call("m4b_detect_sse42"),
		push(3),
		movRi(0, 0),
		movRipr("rt_has_avx2_fma", 0),
		movRipr("rt_has_f16c", 0),
		movRipr("rt_has_sha_ni", 0),
		cpuid(),
		movRr(8, 0),
		cmpRi(8, 1),
		jcc("b", ".Lm4b_cpu_done"),
		movRi(0, 1),
		cpuid(),
		movRr(9, 1),
	)
	b := xaAirM4bTrampDetectF16c(a)
	c := xaAsm(
		b,
		cmpRi(8, 7),
		jcc("b", ".Lm4b_cpu_done"),
		movRr(10, 9),
		andRi(10, 402657280),
		cmpRi(10, 402657280),
		jcc("ne", ".Lm4b_cpu_chk_shani"),
		xorRr(1, 1),
		xgetbv(),
		andRi(0, 6),
		cmpRi(0, 6),
		jcc("ne", ".Lm4b_cpu_chk_shani"),
		movRi(0, 7),
		xorRr(1, 1),
		cpuid(),
		testRi(3, 32),
		jcc("e", ".Lm4b_cpu_chk_shani"),
	)
	d := xaAirM4bTrampFpxOverride("m4b_env_force_no_fma3", ".Lm4b_no_fma3", ".Lm4b_cpu_chk_shani", c)
	e := xaAirM4bTrampFpxOverride("m4b_env_no_avx2", ".Lm4b_no_avx2", ".Lm4b_cpu_chk_shani", d)
	return xaAsm(
		e,
		movRi(0, 1),
		movRipr("rt_has_avx2_fma", 0),
		label(".Lm4b_cpu_chk_shani"),
		movRr(10, 9),
		andRi(10, 524800),
		cmpRi(10, 524800),
		jcc("ne", ".Lm4b_cpu_done"),
		movRi(0, 7),
		xorRr(1, 1),
		cpuid(),
		testRi(3, 536870912),
		jcc("e", ".Lm4b_cpu_done"),
		movRrip(8, "rt_cli_envp"),
		cmpRi(8, 0),
		jcc("e", ".Lm4b_cpu_set_shani"),
		label(".Lm4b_shani_env_lp"),
		movRm(9, 8, 0),
		cmpRi(9, 0),
		jcc("e", ".Lm4b_cpu_set_shani"),
		addRi(8, 8),
		leaRip(10, "m4b_env_no_shani"),
		movRi(11, 16),
		label(".Lm4b_shani_env_cmp"),
		cmpRi(11, 0),
		jcc("e", ".Lm4b_shani_env_hit"),
		movzxRm8(0, 9, 0),
		movzxRm8(2, 10, 0),
		cmpRr(0, 2),
		jcc("ne", ".Lm4b_shani_env_lp"),
		addRi(9, 1),
		addRi(10, 1),
		subRi(11, 1),
		jmp(".Lm4b_shani_env_cmp"),
		label(".Lm4b_shani_env_hit"),
		movzxRm8(0, 9, 0),
		cmpRi(0, 49),
		jcc("ne", ".Lm4b_cpu_set_shani"),
		movzxRm8(0, 9, 1),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cpu_done"),
		label(".Lm4b_cpu_set_shani"),
		movRi(0, 1),
		movRipr("rt_has_sha_ni", 0),
		label(".Lm4b_cpu_done"),
		pop(3),
		ret(),
		label("m4b_cstr_eq"),
		movRi(2, 0),
		label(".Lm4b_ce_lp"),
		movzxRx8(0, 7, 2),
		movzxRx8(1, 6, 2),
		cmpRr(0, 1),
		jcc("ne", ".Lm4b_ce_no"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_ce_yes"),
		addRi(2, 1),
		jmp(".Lm4b_ce_lp"),
		label(".Lm4b_ce_yes"),
		movRi(0, 1),
		ret(),
		label(".Lm4b_ce_no"),
		movRi(0, 0),
		ret(),
	)
}

// Segment B of `xa-air-m4b-tramp-cli-helpers-ir`: emits `m4b_cstr_len`, `m4b_write_u64`, `m4b_print_gc_stats`.
func xaAirM4bTrampCliHelpersIrB(acc any) any {
	return xaAsm(
		acc,
		label("m4b_cstr_len"),
		movRi(0, 0),
		label(".Lm4b_cl_lp"),
		movzxRx8(1, 7, 0),
		cmpRi(1, 0),
		jcc("e", ".Lm4b_cl_dn"),
		addRi(0, 1),
		jmp(".Lm4b_cl_lp"),
		label(".Lm4b_cl_dn"),
		ret(),
		label("m4b_write_u64"),
		push(5),
		movRr(5, 4),
		subRi(4, 32),
		movMr(5, -32, 7),
		movRr(0, 6),
		movRr(8, 5),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_wu_lp"),
		subRi(8, 1),
		movRi(2, 48),
		movMr8(8, 0, 2),
		jmp(".Lm4b_wu_wr"),
		label(".Lm4b_wu_lp"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_wu_wr"),
		movRi(2, 0),
		movRi(1, 10),
		divR(1),
		addRi(2, 48),
		subRi(8, 1),
		movMr8(8, 0, 2),
		jmp(".Lm4b_wu_lp"),
		label(".Lm4b_wu_wr"),
		movRm(7, 5, -32),
		movRr(6, 8),
		movRr(2, 5),
		subRr(2, 8),
		call("rt_write_all"),
		movRr(4, 5),
		pop(5),
		ret(),
		label("m4b_gc_kv"),
		push(5),
		movRr(7, 3),
		call("m4b_cstr_len"),
		movRr(2, 0),
		movRr(6, 3),
		addRr(3, 0),
		addRi(3, 1),
		movRi(7, 2),
		call("rt_write_all"),
		pop(5),
		movRi(7, 2),
		movRr(6, 14),
		jmp("m4b_write_u64"),
		label("m4b_print_gc_stats"),
		push(5),
		movRr(5, 4),
		push(3),
		push(14),
		leaRip(3, "m4b_msg_gc_all"),
		movRgs(14, 144),
		movRgs(0, 152),
		addRr(14, 0),
		call("m4b_gc_kv"),
		movRgs(14, 168),
		call("m4b_gc_kv"),
		movRgs(14, 160),
		movRr(0, 12),
		movRgs(1, 16),
		subRr(0, 1),
		addRr(14, 0),
		call("m4b_gc_kv"),
		movRgs(14, 144),
		call("m4b_gc_kv"),
		movRgs(14, 152),
		call("m4b_gc_kv"),
		movRrip(14, "rt_weak_swept"),
		call("m4b_gc_kv"),
		movRgs(14, 69968),
		call("m4b_gc_kv"),
		movRgs(14, 69976),
		call("m4b_gc_kv"),
		movRgs(14, 69984),
		call("m4b_gc_kv"),
		movRi(7, 2),
		movRr(6, 3),
		movRi(2, 1),
		call("rt_write_all"),
		pop(14),
		pop(3),
		pop(5),
		ret(),
	)
}

// Segment C of `xa-air-m4b-tramp-cli-helpers-ir`: emits `m4b_parse_cli_dashdash`.
func xaAirM4bTrampCliHelpersIrC(acc any) any {
	return xaAsm(
		acc,
		label("m4b_parse_cli_dashdash"),
		push(5),
		movRr(5, 4),
		pushI(1),
		pushI(7),
		subRi(4, 16),
		movRrip(8, "rt_cli_argc"),
		movRrip(9, "rt_cli_argv"),
		movRi(10, 1),
		label(".Lm4b_dd_find"),
		cmpRr(10, 8),
		jcc("ge", ".Lm4b_dd_dn"),
		movMr(5, -24, 10),
		movRx64(7, 9, 10),
		leaRip(6, "m4b_fl_dashdash"),
		call("m4b_cstr_eq"),
		movRm(10, 5, -24),
		movRrip(8, "rt_cli_argc"),
		movRrip(9, "rt_cli_argv"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_dd_build"),
		addRi(10, 1),
		jmp(".Lm4b_dd_find"),
		label(".Lm4b_dd_build"),
		addRi(10, 1),
		movMr(5, -24, 10),
		subRi(8, 1),
		movMr(5, -32, 8),
		movRi(0, 7),
		movMr(5, -16, 0),
		label(".Lm4b_dd_lp"),
		movRm(1, 5, -32),
		movRm(2, 5, -24),
		cmpRr(1, 2),
		jcc("l", ".Lm4b_dd_st"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		call("rt_w1s_str_from_cstr"),
		movRr(7, 0),
		movRm(6, 5, -16),
		call("rt_b_cons"),
		movMr(5, -16, 0),
		movRm(1, 5, -32),
		subRi(1, 1),
		movMr(5, -32, 1),
		jmp(".Lm4b_dd_lp"),
		label(".Lm4b_dd_st"),
		movRm(0, 5, -16),
		movRipr("rt_user_cli_list", 0),
		label(".Lm4b_dd_dn"),
		movRr(4, 5),
		pop(5),
		ret(),
	)
}

// Compare `argv[rbp-40]` against `flag-lbl` via `m4b_cstr_eq` and branch on `jcc-kind` to `target`.
// local
func xaAirM4bCliCmp(flagLbl any, jccKind any, target any, acc any) any {
	return xaAsm(
		acc,
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, flagLbl),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc(jccKind, target),
	)
}

// Advance CLI loop index `[rbp-40]`, validate `< rt_cli_argc`, and load next `argv[i]` into `dst-reg`.
// local
func xaAirM4bCliNextArg(dstReg any, acc any) any {
	return xaAsm(
		acc,
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(dstReg, 9, 1),
	)
}

// Store immediate `rax=1` into each global option label in `opts`.
// local
func xaAirM4bCliSetOpts(opts any, acc any) any {
	if (opts == nil) {
		return acc
	} else {
		return xaAirM4bCliSetOpts(alTail(opts), xaAsm(acc, movRipr(alHead(opts), 0)))
	}
}

// Table-driven CLI flag matcher loop for `m4b_run_cli_call` (`str`, `cons`, and `bool` flag kinds).
// local
func xaAirM4bCliFlagsLoop(specs any, acc any) any {
	if (specs == nil) {
		return acc
	} else {
		sp := alHead(specs)
		kind := nth(0, sp)
		lbl := nth(1, sp)
		flag := nth(2, sp)
		nxt := nth(3, sp)
		a0 := func() any { if (lbl == nil) { return acc }; return xaAsm(acc, label(lbl)) }()
		a1 := xaAirM4bCliCmp(flag, "e", nxt, a0)
		a2 := func() any {
			if alEq(kind, alSym("str")) {
				return xaAsm(a1, xaAirM4bCliNextArg(0), movRipr(nth(4, sp), 0), jmp(".Lm4b_cf_nx"))
			} else if alEq(kind, alSym("cons")) {
				return xaAsm(
					a1,
					xaAirM4bCliNextArg(7),
					call(nth(4, sp)),
					movRr(7, 0),
					movRm(6, 5, -16),
					call("rt_b_cons"),
					movMr(5, -16, 0),
					jmp(".Lm4b_cf_nx"),
				)
			} else {
				return xaAsm(xaAirM4bCliSetOpts(nth(4, sp), xaAsm(a1, movRi(0, 1))), jmp(".Lm4b_cf_nx"))
			}
		}()
		return xaAirM4bCliFlagsLoop(alTail(specs), a2)
	}
}

// Emit `m4b_run_cli_call` parsing `--call`, `--arg`, `--int-arg`, `--args`, `--file-arg`, `--jit-aln`, `--bench`, `--out*`, and invoking exports.
func xaAirM4bTrampCliCallIr(acc any) any {
	__th_1 := acc
	__th_2 := xaAirM4bTrampCliCallIrA(__th_1)
	__th_3 := xaAirM4bTrampCliCallIrB(__th_2)
	__th_4 := xaAirM4bTrampCliCallIrC(__th_3)
	return xaAirM4bTrampCliCallIrD(__th_4)
}

// Segment A of `xa-air-m4b-tramp-cli-call-ir`: loop header and `--call` / `--arg` / `--int-arg` / `--args` / `--bench`.
// Stack slots off rbp: -16 acc args list, -24 tmp parsed list, -32 result, -40 loop idx,
// -48 bench iters, -56 bench rem, -64 clo, -72 bench ms, -80 bench frac.
// local
func xaAirM4bTrampCliCallIrA(acc any) any {
	return xaAsm(
		acc,
		label("m4b_run_cli_call"),
		push(5),
		movRr(5, 4),
		pushI(3),
		pushI(7),
		pushI(7),
		pushI(7),
		subRi(4, 48),
		movRi(0, 1),
		movMr(5, -40, 0),
		label(".Lm4b_cf_lp"),
		movRm(1, 5, -40),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_dn"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_dashdash"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_cf_dn"),
		xaAirM4bCliFlagsLoop(
			[]any{
				[]any{alSym("str"), nil, "m4b_fl_call", ".Lm4b_cf_arg", "m4b_opt_call_cstr"},
				[]any{alSym("cons"), ".Lm4b_cf_arg", "m4b_fl_arg", ".Lm4b_cf_intarg", "rt_w1s_str_from_cstr"},
			},
		),
		label(".Lm4b_cf_intarg"),
		xaAirM4bCliCmp("m4b_fl_intarg", "e", ".Lm4b_cf_args"),
		xaAirM4bCliNextArg(7),
		movMr(5, -48, 7),
		call("m4b_cstr_len"),
		movRm(7, 5, -48),
		movRr(6, 0),
		call("rt_cstr_to_num"),
		movRr(7, 0),
		movRm(6, 5, -16),
		call("rt_b_cons"),
		movMr(5, -16, 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_args"),
		xaAirM4bCliCmp("m4b_fl_args", "e", ".Lm4b_cf_bench"),
		xaAirM4bCliNextArg(7),
		call("rt_w1s_str_from_cstr"),
		movRr(7, 0),
		call("rt_b_parse_lisp"),
		movRr(7, 0),
		call("rt_cli_args_list"),
		movMr(5, -24, 0),
		label(".Lm4b_cfa_lp"),
		movRm(0, 5, -24),
		movRr(1, 0),
		andRi(1, 7),
		cmpRi(1, 1),
		jcc("ne", ".Lm4b_cf_nx"),
		movRm(7, 0, 7),
		movRm(2, 0, 15),
		movMr(5, -24, 2),
		movRm(6, 5, -16),
		call("rt_b_cons"),
		movMr(5, -16, 0),
		jmp(".Lm4b_cfa_lp"),
		label(".Lm4b_cf_bench"),
		xaAirM4bCliCmp("m4b_fl_bench", "e", ".Lm4b_cf_gcs"),
		xaAirM4bCliNextArg(7),
		movRi(0, 0),
		movRi(1, 0),
		label(".Lm4b_bn_lp"),
		movzxRx8(2, 7, 1),
		cmpRi(2, 0),
		jcc("e", ".Lm4b_bn_dn"),
		subRi(2, 48),
		cmpRi(2, 0),
		jcc("l", ".Lm4b_cf_bad"),
		cmpRi(2, 9),
		jcc("g", ".Lm4b_cf_bad"),
		imulRri(0, 0, 10),
		addRr(0, 2),
		addRi(1, 1),
		cmpRi(1, 18),
		jcc("g", ".Lm4b_cf_bad"),
		jmp(".Lm4b_bn_lp"),
		label(".Lm4b_bn_dn"),
		cmpRi(1, 0),
		jcc("e", ".Lm4b_cf_bad"),
		movRipr("m4b_opt_bench", 0),
		jmp(".Lm4b_cf_nx"),
	)
}

// Segment B of `xa-air-m4b-tramp-cli-call-ir`: table-driven boolean, file-arg, output, and REPL CLI flags.
// local
func xaAirM4bTrampCliCallIrB(acc any) any {
	return xaAsm(
		acc,
		xaAirM4bCliFlagsLoop(
			[]any{
				[]any{alSym("bool"), ".Lm4b_cf_gcs", "m4b_fl_gcstats", ".Lm4b_cf_raw", []any{"m4b_opt_gcstats"}},
				[]any{alSym("bool"), ".Lm4b_cf_raw", "m4b_fl_raw", ".Lm4b_cf_skipgc", []any{"m4b_opt_raw"}},
			},
		),
		label(".Lm4b_cf_skipgc"),
		xaAirM4bCliCmp("m4b_fl_filearg", "ne", ".Lm4b_cf_do_filearg"),
		xaAirM4bCliCmp("m4b_fl_filearg2", "e", ".Lm4b_cf_alnfilearg"),
		label(".Lm4b_cf_do_filearg"),
		xaAirM4bCliNextArg(7),
		call("rt_cli_file_arg"),
		movRr(7, 0),
		movRm(6, 5, -16),
		call("rt_b_cons"),
		movMr(5, -16, 0),
		jmp(".Lm4b_cf_nx"),
		xaAirM4bCliFlagsLoop(
			[]any{
				[]any{
					alSym("cons"),
					".Lm4b_cf_alnfilearg",
					"m4b_fl_alnfilearg",
					".Lm4b_cf_alnmanifest",
					"rt_cli_aln_file_arg",
				},
				[]any{
					alSym("cons"),
					".Lm4b_cf_alnmanifest",
					"m4b_fl_alnmanifest",
					".Lm4b_cf_out",
					"rt_cli_aln_manifest",
				},
				[]any{alSym("str"), ".Lm4b_cf_out", "m4b_fl_out", ".Lm4b_cf_outelf", "m4b_opt_out_cstr"},
				[]any{
					alSym("str"),
					".Lm4b_cf_outelf",
					"m4b_fl_outelf",
					".Lm4b_cf_outelfhex",
					"m4b_opt_outelf_cstr",
				},
				[]any{
					alSym("str"),
					".Lm4b_cf_outelfhex",
					"m4b_fl_outelfhex",
					".Lm4b_cf_jitaln",
					"m4b_opt_outelfhex_cstr",
				},
				[]any{alSym("str"), ".Lm4b_cf_jitaln", "m4b_fl_jitaln", ".Lm4b_cf_prof", "m4b_opt_jit_cstr"},
				[]any{
					alSym("bool"),
					".Lm4b_cf_prof",
					"m4b_fl_profile",
					".Lm4b_cf_profj",
					[]any{"m4b_opt_profile"},
				},
				[]any{
					alSym("bool"),
					".Lm4b_cf_profj",
					"m4b_fl_profjson",
					".Lm4b_cf_fmtp",
					[]any{"m4b_opt_profile", "m4b_opt_profjson"},
				},
				[]any{
					alSym("bool"),
					".Lm4b_cf_fmtp",
					"m4b_fl_fmtprog",
					".Lm4b_cf_compd",
					[]any{"m4b_opt_fmtprog"},
				},
				[]any{alSym("bool"), ".Lm4b_cf_compd", "m4b_fl_compd", ".Lm4b_cf_rinit", []any{"m4b_opt_compd"}},
				[]any{alSym("str"), ".Lm4b_cf_rinit", "m4b_fl_rinit", ".Lm4b_cf_rstep", "m4b_opt_rinit"},
				[]any{alSym("str"), ".Lm4b_cf_rstep", "m4b_fl_rstep", ".Lm4b_cf_rreply", "m4b_opt_rstep"},
				[]any{alSym("str"), ".Lm4b_cf_rreply", "m4b_fl_rreply", ".Lm4b_cf_tsep", "m4b_opt_rreply"},
				[]any{alSym("str"), ".Lm4b_cf_tsep", "m4b_fl_tsep", ".Lm4b_cf_sfile", "m4b_opt_tsep"},
				[]any{alSym("str"), ".Lm4b_cf_sfile", "m4b_fl_sfile", ".Lm4b_cf_skgc2", "m4b_opt_sfile"},
			},
		),
	)
}

// Segment C of `xa-air-m4b-tramp-cli-call-ir`: continues `m4b_run_cli_call` (`.Lm4b_cf_skgc2` .. `.Lm4b_rc_found`).
// local
func xaAirM4bTrampCliCallIrC(acc any) any {
	return xaAsm(
		acc,
		label(".Lm4b_cf_skgc2"),
		xaAirM4bCliCmp("m4b_fl_gcsize", "ne", ".Lm4b_cf_sk1"),
		xaAirM4bCliCmp("m4b_fl_gcthresh", "ne", ".Lm4b_cf_sk1"),
		xaAirM4bCliCmp("m4b_fl_gcs", "e", ".Lm4b_cf_nx"),
		label(".Lm4b_cf_sk1"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		label(".Lm4b_cf_nx"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movMr(5, -40, 1),
		jmp(".Lm4b_cf_lp"),
		label(".Lm4b_cf_dn"),
		movRm(7, 5, -16),
		call("rt_b_reverse"),
		movRipr("rt_cli_call_args", 0),
		movRrip(0, "m4b_opt_compd"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_rc_chkrepl"),
		call("rt_cli_run_comp_daemon"),
		jmp(".Lm4b_rc_ret"),
		label(".Lm4b_rc_chkrepl"),
		movRrip(7, "m4b_opt_rinit"),
		cmpRi(7, 0),
		jcc("e", ".Lm4b_rc_chkjit"),
		movRrip(6, "m4b_opt_rstep"),
		movRrip(2, "m4b_opt_rreply"),
		movRrip(1, "m4b_opt_tsep"),
		movRrip(8, "m4b_opt_sfile"),
		movRrip(9, "m4b_opt_raw"),
		call("rt_cli_run_repl"),
		jmp(".Lm4b_rc_ret"),
		label(".Lm4b_rc_chkjit"),
		movRrip(7, "m4b_opt_jit_cstr"),
		cmpRi(7, 0),
		jcc("e", ".Lm4b_rc_nojit"),
		call("rt_cli_aln_file_arg"),
		movRr(7, 0),
		movRrip(6, "m4b_opt_call_cstr"),
		movRrip(2, "rt_cli_call_args"),
		call("rt_w2s_jit_cli_exec"),
		movMr(5, -32, 0),
		movRrip(6, "m4b_opt_call_cstr"),
		cmpRi(6, 0),
		jcc("e", ".Lm4b_rc_ret"),
		jmp(".Lm4b_rc_out"),
		label(".Lm4b_rc_nojit"),
		movRrip(6, "m4b_opt_call_cstr"),
		cmpRi(6, 0),
		jcc("e", ".Lm4b_rc_ret"),
		leaRip(7, "xa_exports_table"),
		call("rt_find_export"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_rc_found"),
		leaRip(7, "m4b_msg_bad_call"),
		addRi(7, 2),
		call("rt_fatal_str"),
		label(".Lm4b_rc_found"),
		movMr(5, -64, 0),
		movRrip(1, "m4b_opt_bench"),
		cmpRi(1, 0),
		jcc("g", ".Lm4b_rc_hi"),
		movRi(1, 1),
	)
}

// Segment D of `xa-air-m4b-tramp-cli-call-ir`: continues `m4b_run_cli_call` (`.Lm4b_rc_hi` .. `.Lm4b_cf_bad`).
// local
func xaAirM4bTrampCliCallIrD(acc any) any {
	return xaAsm(
		acc,
		label(".Lm4b_rc_hi"),
		movMr(5, -48, 1),
		movMr(5, -56, 1),
		movRrip(0, "m4b_opt_bench"),
		cmpRi(0, 0),
		jcc("le", ".Lm4b_rc_blp"),
		movRi(0, 228),
		movRi(7, 1),
		leaRip(6, "m4b_bench_ts0"),
		syscall(),
		label(".Lm4b_rc_blp"),
		movRm(7, 5, -64),
		movRrip(6, "rt_cli_call_args"),
		call("rt_apply_list"),
		movMr(5, -32, 0),
		movRm(1, 5, -56),
		subRi(1, 1),
		movMr(5, -56, 1),
		cmpRi(1, 0),
		jcc("g", ".Lm4b_rc_blp"),
		movRrip(0, "m4b_opt_bench"),
		cmpRi(0, 0),
		jcc("le", ".Lm4b_rc_out"),
		movRi(0, 228),
		movRi(7, 1),
		leaRip(6, "m4b_bench_ts1"),
		syscall(),
		movRrip(0, "m4b_bench_ts1"),
		movRrip(1, "m4b_bench_ts0"),
		subRr(0, 1),
		movRi(2, 1000000000),
		imulRr(0, 2),
		leaRip(8, "m4b_bench_ts1"),
		movRm(1, 8, 8),
		addRr(0, 1),
		leaRip(8, "m4b_bench_ts0"),
		movRm(1, 8, 8),
		subRr(0, 1),
		movRm(1, 5, -48),
		movRi(2, 1000),
		imulRr(1, 2),
		movRi(2, 0),
		divR(1),
		movRi(1, 1000),
		movRi(2, 0),
		divR(1),
		movMr(5, -72, 0),
		movMr(5, -80, 2),
		xaAirM4bWriteCstrFd2("m4b_msg_bench_pfx"),
		movRm(6, 5, -72),
		movRi(7, 2),
		call("m4b_write_u64"),
		xaAirM4bWriteCstrFd2("m4b_msg_dot"),
		movRm(6, 5, -80),
		movRi(7, 2),
		call("m4b_write_u64"),
		xaAirM4bWriteCstrFd2("m4b_msg_nl"),
		label(".Lm4b_rc_out"),
		movRm(7, 5, -32),
		movRrip(6, "m4b_opt_fmtprog"),
		cmpRi(6, 0),
		jcc("e", ".Lm4b_rc_raw"),
		movRi(6, 2),
		jmp(".Lm4b_rc_emit"),
		label(".Lm4b_rc_raw"),
		movRrip(6, "m4b_opt_raw"),
		label(".Lm4b_rc_emit"),
		movRrip(2, "m4b_opt_out_cstr"),
		movRrip(1, "m4b_opt_outelf_cstr"),
		movRrip(8, "m4b_opt_outelfhex_cstr"),
		call("rt_cli_emit_result"),
		call("rt_w2s_jit_cli_cleanup"),
		label(".Lm4b_rc_ret"),
		movRr(4, 5),
		pop(5),
		ret(),
		label(".Lm4b_cf_bad"),
		xaAirM4bWriteCstrFd2("m4b_msg_bad_cli"),
		movRi(7, 2),
		movRi(0, 231),
		syscall(),
	)
}

// Emit shared x86-64 out-of-line slow half `rt_x64_wr_slow(r10=obj) -> r10=0|1` of `rt_w1d_vec_writable` (0 pushes,
// clobbers only r10/r11/RFLAGS; works in both gs: and tc-r15 modes).
// local
func xaAirM4bTrampWrSlowOnto(acc any) any {
	return xaAsm(
		acc,
		label("rt_x64_wr_slow"),
		movRr(11, 10),
		movRgs(10, 65488),
		testRr(10, 10),
		jcc("ne", ".Lm4b_wrs_no"),
		movRgs(10, 65496),
		testRr(10, 10),
		jcc("ne", ".Lm4b_wrs_no"),
		movRgs(10, 320),
		testRr(10, 10),
		jcc("e", ".Lm4b_wrs_sbok"),
		cmpRi(10, 3),
		jcc("ne", ".Lm4b_wrs_no"),
		label(".Lm4b_wrs_sbok"),
		movRgs(10, 40),
		cmpRr(11, 10),
		jcc("b", ".Lm4b_wrs_slab"),
		movRgs(10, 56),
		cmpRr(11, 10),
		jcc("b", ".Lm4b_wrs_yes"),
		label(".Lm4b_wrs_slab"),
		movRr(10, 11),
		andRi(10, 4095),
		cmpRi(10, 16),
		jcc("ne", ".Lm4b_wrs_no"),
		movRm(10, 11, 0),
		andRi(10, 4),
		testRr(10, 10),
		jcc("e", ".Lm4b_wrs_no"),
		movRm(10, 11, -8),
		cmpRi(10, 1),
		jcc("ne", ".Lm4b_wrs_no"),
		movRm(10, 11, 0),
		shrRi(10, 8),
		addRr(10, 11),
		movRm(10, 10, 0),
		testRr(10, 10),
		jcc("ne", ".Lm4b_wrs_no"),
		label(".Lm4b_wrs_yes"),
		movRi(10, 1),
		ret(),
		label(".Lm4b_wrs_no"),
		xorRr(10, 10),
		ret(),
	)
}

// Emit M4b `rt_gc_entry` (when `gc-p`), `rt_x64_wr_slow` (when `wr-p`), `rt_call_clo`, `rt_tail_guard*`, `rt_call_clo_vec`.
func xaAirM4bTrampCloIrShaken(acc any, tcR15P any, gcP any, tguardP any, cvecP any, wrP any) any {
	a00 := func() any {
		if (!alTruthy(gcP)) {
			return acc
		} else if alTruthy(tcR15P) {
			return xaAsm(
				acc,
				label("rt_gc_entry"),
				push(5),
				movRr(5, 4),
				pushI(2),
				push(3),
				push(14),
				call("rt_gc_run"),
				pop(14),
				pop(3),
				movRr(4, 5),
				pop(5),
				ret(),
			)
		} else {
			return xaAsm(
				acc,
				label("rt_gc_entry"),
				push(5),
				movRr(5, 4),
				pushI(3),
				push(3),
				push(14),
				push(15),
				call("rt_gc_run"),
				pop(15),
				pop(14),
				pop(3),
				movRr(4, 5),
				pop(5),
				ret(),
			)
		}
	}()
	a0 := func() any { if alTruthy(wrP) { return xaAirM4bTrampWrSlowOnto(a00) }; return a00 }()
	a1 := xaAirM4bTrampCloIrCoreA(a0)
	a2 := func() any { if alTruthy(tguardP) { return xaAirRtEmitTailGuardX64Onto(a1) }; return a1 }()
	if alTruthy(cvecP) {
		return xaAirM4bTrampCloIrOptsB(a2)
	} else {
		return a2
	}
}

// Emit M4b `rt_gc_entry`, `rt_x64_wr_slow`, `rt_call_clo`, and `rt_call_clo_vec` with optional tc-r15 2-root GC mode.
func xaAirM4bTrampCloIrOpts(acc any, tcR15P any) any {
	return xaAirM4bTrampCloIrShaken(acc, tcR15P, true, true, true, true)
}

// Segment A core of `rt_call_clo` (without `rt_tail_guard`, emitted conditionally by caller).
func xaAirM4bTrampCloIrCoreA(acc any) any {
	return xaAsm(
		acc,
		label("rt_call_clo"),
		movRr(0, 7),
		andRi(0, 7),
		cmpRi(0, 4),
		jcc("ne", "rt_err_notfn"),
		movRr(10, 7),
		movRm(11, 10, 4),
		movRm(0, 10, 12),
		cmpRi(0, -1),
		jcc("ne", ".Lm4b_cclo_chk"),
		movRr(7, 6),
		movRr(6, 2),
		jmpR(11),
		label(".Lm4b_cclo_chk"),
		cmpRr(0, 6),
		jcc("ne", "rt_err_arity_clo"),
		label(".Lm4b_cclo_unpack"),
		cmpRi(6, 6),
		jcc("le", ".Lm4b_cclo_regs"),
		movRgs(8, 0),
		addRi(8, 512),
		movRr(1, 6),
		subRi(1, 6),
		cmpRi(1, 1024),
		jcc("a", "rt_err_arity"),
		movGsr(200, 1),
		movRi(9, 0),
		label(".Lm4b_cclo_xlp"),
		cmpRr(9, 1),
		jcc("ae", ".Lm4b_cclo_regs"),
		movRr(0, 9),
		addRi(0, 6),
		movRx64(7, 2, 0),
		movXr64(8, 9, 7),
		addRi(9, 1),
		jmp(".Lm4b_cclo_xlp"),
		label(".Lm4b_cclo_regs"),
		movRr(0, 2),
		cmpRi(6, 1),
		jcc("l", ".Lm4b_cclo_go"),
		movRm(7, 0, 0),
		cmpRi(6, 2),
		jcc("l", ".Lm4b_cclo_go"),
		movRr(1, 6),
		movRm(6, 0, 8),
		cmpRi(1, 3),
		jcc("l", ".Lm4b_cclo_go"),
		movRm(2, 0, 16),
		cmpRi(1, 4),
		jcc("l", ".Lm4b_cclo_go"),
		cmpRi(1, 5),
		jcc("l", ".Lm4b_cclo_4"),
		movRm(8, 0, 32),
		cmpRi(1, 6),
		jcc("l", ".Lm4b_cclo_4"),
		movRm(9, 0, 40),
		label(".Lm4b_cclo_4"),
		movRm(1, 0, 24),
		label(".Lm4b_cclo_go"),
		jmpR(11),
	)
}

// Segment B of `xa-air-m4b-tramp-clo-ir-opts`: emits `rt_call_clo_vec`.
func xaAirM4bTrampCloIrOptsB(acc any) any {
	return xaAsm(
		acc,
		label("rt_call_clo_vec"),
		movRr(0, 7),
		andRi(0, 7),
		cmpRi(0, 4),
		jcc("ne", "rt_err_notfn"),
		movRr(0, 6),
		andRi(0, 7),
		cmpRi(0, 5),
		jcc("ne", "rt_err_type"),
		movRm(0, 6, -5),
		andRi(0, 248),
		cmpRi(0, 104),
		jcc("ne", "rt_err_type"),
		movRr(10, 7),
		movRm(11, 10, 4),
		movRm(0, 10, 12),
		movRm(2, 6, 3),
		leaRm(6, 6, 11),
		cmpRi(0, -1),
		jcc("e", ".Lm4b_ccv_var"),
		cmpRr(0, 2),
		jcc("ne", ".Lm4b_ccv_arerr"),
		movRr(0, 6),
		movRr(6, 2),
		movRr(2, 0),
		jmp(".Lm4b_cclo_unpack"),
		label(".Lm4b_ccv_arerr"),
		movRr(6, 2),
		jmp("rt_err_arity_clo"),
		label(".Lm4b_ccv_var"),
		cmpRi(2, 1030),
		jcc("a", "rt_prim_oob"),
		movRr(0, 2),
		shlRi(0, 3),
		addRi(0, 32),
		movRgs(8, 504),
		cmpRi(8, 0),
		jcc("e", ".Lm4b_ccv_stk"),
		addRr(8, 0),
		cmpRr(4, 8),
		jcc("be", "rt_sb_stack_err"),
		label(".Lm4b_ccv_stk"),
		push(5),
		movRr(5, 4),
		movRr(1, 2),
		orRi(1, 1),
		push(1),
		movRr(0, 1),
		shlRi(0, 3),
		subRr(4, 0),
		movRi(0, 7),
		movMr(5, -16, 0),
		movRi(8, 0),
		label(".Lm4b_ccv_cp"),
		cmpRr(8, 2),
		jcc("ae", ".Lm4b_ccv_call"),
		movRx64(0, 6, 8),
		movXr64(4, 8, 0),
		addRi(8, 1),
		jmp(".Lm4b_ccv_cp"),
		label(".Lm4b_ccv_call"),
		movRr(7, 2),
		movRr(6, 4),
		callR(11),
		movRgs(11, 224),
		cmpRr(11, 4),
		jcc("ne", ".Lm4b_ccv_nomv"),
		leaRm(11, 5, 16),
		movGsr(224, 11),
		label(".Lm4b_ccv_nomv"),
		movRr(4, 5),
		pop(5),
		ret(),
	)
}

// Save a list of `(tc-off . fp-off)` TC slots onto `[rbp + fp-off]` via scratch `reg`.
// local
func xaAirM4bTcSaveLoop(reg any, pairs any, acc any) any {
	if (pairs == nil) {
		return acc
	} else {
		p := alHead(pairs)
		return xaAirM4bTcSaveLoop(
			reg,
			alTail(pairs),
			xaAsm(acc, movRgs(reg, alHead(p)), movMr(5, alTail(p), reg)),
		)
	}
}

// Restore a list of `(tc-off . fp-off)` TC slots from `[rbp + fp-off]` via scratch `reg`.
// local
func xaAirM4bTcRestoreLoop(reg any, pairs any, acc any) any {
	if (pairs == nil) {
		return acc
	} else {
		p := alHead(pairs)
		return xaAirM4bTcRestoreLoop(
			reg,
			alTail(pairs),
			xaAsm(acc, movRm(reg, 5, alTail(p)), movGsr(alHead(p), reg)),
		)
	}
}

// TC-offset/frame-offset pairs saved and restored by `rt_b_xa_try` / `rt_try_catch`.
// local
func xaAirM4bTryTcPairs(withAdepth any) any {
	return append(
		[]any{
			alCons(320, -56),
			alCons(344, -64),
			alCons(352, -72),
			alCons(360, -80),
			alCons(376, -88),
			alCons(384, -96),
			alCons(392, -104),
			alCons(208, -112),
			alCons(224, -120),
			alCons(504, -128),
		},
		func() any { if alTruthy(withAdepth) { return []any{alCons(65496, -136)} }; return nil }(),
		[]any{
			alCons(496, -144),
			alCons(63400, -152),
			alCons(65528, -160),
			alCons(69696, -168),
			alCons(63408, -176),
			alCons(69656, -184),
			alCons(69664, -192),
			alCons(69672, -200),
			alCons(69680, -208),
			alCons(69688, -216),
		},
	)
}

// TC-offset/frame-offset pairs saved and restored by `rt_jit_invoke_tramp` / `rt_sb_catch`.
// local
func xaAirM4bJitTcPairs(withExtra any) any {
	return append(
		[]any{
			alCons(320, -112),
			alCons(344, -120),
			alCons(352, -128),
			alCons(360, -136),
			alCons(376, -144),
			alCons(384, -152),
			alCons(392, -160),
			alCons(208, -168),
			alCons(224, -176),
			alCons(496, -184),
			alCons(504, -192),
		},
		func() any { if alTruthy(withExtra) { return []any{alCons(65496, -200), alCons(408, -208), alCons(416, -216), alCons(424, -224)} }; return nil }(),
		[]any{alCons(368, -232)},
	)
}

// Emit `rt_m4b_ur_arena_r15(rdi=val, r9=catch_frame)`: rt_arena_unwind_to(frame rbp, frame) on a 16-aligned stack,
// preserving rdi and r9; rbp-framed so the Win64 unwinder never depends on the dynamic `and rsp, -16`.
// local
func xaAirM4bUrArenaR15Onto(acc any) any {
	return xaAsm(
		acc,
		label("rt_m4b_ur_arena_r15"),
		push(5),
		movRr(5, 4),
		push(7),
		push(9),
		andRi(4, -16),
		movRm(7, 9, 8),
		movRr(6, 9),
		call("rt_arena_unwind_to"),
		leaRm(4, 5, -16),
		pop(9),
		pop(7),
		pop(5),
		ret(),
	)
}

// Emit `rt_sb_longjmp(rdi=msg)` honoring `tc-r15-p` (never clobbering r15 under tc-r15).
// local
func xaAirM4bTrampSbljOnto(tcR15P any, acc any) any {
	a1 := xaAsm(
		acc,
		label("rt_sb_longjmp"),
		movRr(0, 7),
		movRgs(5, 344),
		movRgs(4, 352),
		movRgs(3, 376),
		movRgs(14, 384),
	)
	return xaAsm(
		func() any { if alTruthy(tcR15P) { return a1 }; return xaAsm(a1, movRgs(15, 392)) }(),
		movRgs(11, 360),
		jmpR(11),
	)
}

// Emit M4b structured unwind and error-trapping trampolines: `rt_catch_barrier`, `rt_unwind_return`, and `rt_b_xa_try`.
func xaAirM4bTrampTryUnwindIr(acc any) any {
	return xaAirM4bTrampTryUnwindIrOpts(acc, nil)
}

// Emit the M4b unwind and try trampolines. ffi-p (relocatable objects with C FFI or --lib) also saves TC[70064]
// (ffi-cleanup-top) at try entry and, when the try catches a trap, unwinds the c-str buffers marshaled inside the
// thunk back to that saved top (static builds never marshal C strings and keep the plain trampoline).
func xaAirM4bTrampTryUnwindIrOpts(acc any, ffiP any) any {
	__th_1 := acc
	__th_2 := xaAirM4bTrampTryIrA(__th_1)
	__th_3 := xaAirM4bTrampTryFfiSave(ffiP, __th_2)
	__th_4 := xaAirM4bTrampTryIrB(__th_3)
	__th_5 := xaAirM4bTrampTryFfiUnwind(ffiP, __th_4)
	return xaAirM4bTrampTryIrC(__th_5)
}

// Try trampoline segment A: rt_catch_barrier, rt_bad_ret, rt_unwind_return, and rt_b_xa_try entry through the
// TC state saves into its frame.
func xaAirM4bTrampTryIrA(acc any) any {
	return xaAsm(
		acc,
		label("rt_catch_barrier"),
		push(0),
		push(1),
		push(2),
		movRgs(1, 208),
		cmpRi(1, 0),
		jcc("e", ".Lm4b_cb_zero"),
		leaRm(2, 1, 32),
		movRgs(0, 0),
		addRi(0, 63392),
		cmpRr(2, 0),
		jcc("ne", ".Lm4b_cb_nj"),
		movRgs(2, 0),
		addRi(2, 66624),
		jmp(".Lm4b_cb_push"),
		label(".Lm4b_cb_nj"),
		cmpRr(2, 0),
		jcc("b", ".Lm4b_cb_push"),
		movRgs(0, 0),
		addRi(0, 69632),
		cmpRr(2, 0),
		jcc("ae", "rt_err_catch_depth"),
		jmp(".Lm4b_cb_push"),
		label(".Lm4b_cb_zero"),
		movRgs(2, 0),
		addRi(2, 8704),
		label(".Lm4b_cb_push"),
		movMr(2, 0, 1),
		movMr(2, 8, 5),
		leaRm(0, 4, 32),
		movMr(2, 16, 0),
		leaRip(0, "rt_bad_ret"),
		movMr(2, 24, 0),
		movGsr(208, 2),
		pop(2),
		pop(1),
		pop(0),
		ret(),
		label("rt_bad_ret"),
		leaRip(7, "m4b_msg_bad_ret"),
		addRi(7, 2),
		jmp("rt_fatal_str"),
		label("rt_unwind_return"),
		movRgs(9, 208),
		cmpRi(9, 0),
		jcc("e", "rt_bad_ret"),
		movRgs(0, 65496),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_ur_noar"),
		push(7),
		push(9),
		movRr(10, 4),
		andRi(4, -16),
		push(10),
		subRi(4, 8),
		movRm(7, 9, 8),
		movRr(6, 9),
		call("rt_arena_unwind_to"),
		addRi(4, 8),
		pop(10),
		movRr(4, 10),
		pop(9),
		pop(7),
		label(".Lm4b_ur_noar"),
		movRm(10, 9, 0),
		movGsr(208, 10),
		movRm(5, 9, 8),
		movRm(4, 9, 16),
		movRi(11, 0),
		movGsr(224, 11),
		movRm(11, 9, 24),
		movRr(0, 7),
		jmpR(11),
		label("rt_b_xa_try"),
		movRgs(0, 320),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_try_mok"),
		cmpRi(0, 3),
		jcc("ne", ".Lm4b_try_nested"),
		label(".Lm4b_try_mok"),
		movRr(0, 7),
		andRi(0, 7),
		cmpRi(0, 4),
		jcc("ne", ".Lm4b_try_notfn"),
		movRgs(0, 504),
		cmpRr(4, 0),
		jcc("be", "rt_sb_stack_err"),
		push(5),
		movRr(5, 4),
		pushI(5),
		push(3),
		push(14),
		push(15),
		push(7),
		pushI(7),
		subRi(4, 176),
		xaAirM4bTcSaveLoop(8, xaAirM4bTryTcPairs(true)),
	)
}

// Save TC[70064] (ffi-cleanup-top) into the free try-frame slot [rbp-224] when ffi-p.
func xaAirM4bTrampTryFfiSave(ffiP any, acc any) any {
	if alTruthy(ffiP) {
		return xaAsm(acc, movRgs(8, 70064), movMr(5, -224, 8))
	} else {
		return acc
	}
}

// Try trampoline segment B: catch barrier and handler install, thunk call, normal-return restore, and the
// rt_try_catch TC restore.
func xaAirM4bTrampTryIrB(acc any) any {
	rpairs := xaAirM4bTryTcPairs(nil)
	return xaAsm(
		acc,
		call("rt_catch_barrier"),
		movGsr(344, 5),
		movGsr(352, 4),
		leaRip(0, "rt_try_catch"),
		movGsr(360, 0),
		movGsr(376, 3),
		movGsr(384, 14),
		movGsr(392, 15),
		movRi(0, 0),
		movGsr(69656, 0),
		movGsr(69664, 0),
		movGsr(69672, 0),
		movGsr(69680, 0),
		movGsr(69688, 0),
		movGsr(69696, 0),
		movRgs(0, 400),
		movGsr(63408, 0),
		movRr(0, 4),
		subRi(0, 1048576),
		cmpRr(0, 4),
		jcc("b", ".Lm4b_try_nw"),
		movRi(0, 0),
		label(".Lm4b_try_nw"),
		movRgs(1, 504),
		cmpRi(1, 0),
		jcc("e", ".Lm4b_try_fok"),
		cmpRr(0, 1),
		jcc("ae", ".Lm4b_try_fok"),
		movRr(0, 1),
		label(".Lm4b_try_fok"),
		movGsr(504, 0),
		movRi(0, 3),
		movGsr(320, 0),
		movRm(7, 5, -40),
		movRi(6, 0),
		movRr(2, 4),
		call("rt_call_clo"),
		movMr(5, -40, 0),
		xaAirM4bTcRestoreLoop(8, rpairs),
		movRi(8, 0),
		movGsr(200, 8),
		leaRip(7, "m4b_str_ok_raw"),
		movRi(6, 2),
		call("rt_intern_buf"),
		movMr(5, -48, 0),
		jmp(".Lm4b_try_mkvec"),
		label("rt_try_catch"),
		movRm(3, 5, -16),
		movRm(14, 5, -24),
		movRm(15, 5, -32),
		movMr(5, -40, 0),
		xaAirM4bTcRestoreLoop(8, rpairs),
		movRi(8, 0),
		movGsr(200, 8),
	)
}

// On a caught trap, unwind the c-str cleanup list back to the top saved at try entry when ffi-p.
func xaAirM4bTrampTryFfiUnwind(ffiP any, acc any) any {
	if alTruthy(ffiP) {
		return xaAsm(
			acc,
			movRgs(0, 70064),
			movRm(7, 5, -224),
			cmpRr(0, 7),
			jcc("e", ".Lm4b_try_noffi"),
			call("rt_ffi_cleanup_unwind"),
			label(".Lm4b_try_noffi"),
		)
	} else {
		return acc
	}
}

// Try trampoline segment C: arena unwind, result vector build, epilogue, and the error entry stubs.
func xaAirM4bTrampTryIrC(acc any) any {
	return xaAsm(
		acc,
		movRgs(0, 65496),
		movRm(1, 5, -136),
		cmpRr(0, 1),
		jcc("be", ".Lm4b_try_noar"),
		movRr(7, 5),
		movRi(6, 0),
		call("rt_arena_unwind_to"),
		label(".Lm4b_try_noar"),
		leaRip(7, "m4b_str_err_raw"),
		movRi(6, 3),
		call("rt_intern_buf"),
		movMr(5, -48, 0),
		label(".Lm4b_try_mkvec"),
		movRi(7, 2),
		leaRm(6, 5, -48),
		call("rt_b_vec"),
		movRm(3, 5, -16),
		movRm(14, 5, -24),
		movRm(15, 5, -32),
		movRr(4, 5),
		pop(5),
		ret(),
		label(".Lm4b_try_notfn"),
		leaRip(7, "m4b_msg_bad_try"),
		addRi(7, 2),
		jmp("rt_fatal_str"),
		label(".Lm4b_try_nested"),
		leaRip(7, "m4b_msg_sb_try"),
		addRi(7, 2),
		jmp("rt_fatal_str"),
	)
}

// Patch forward numeric M4b try/unwind IR for tc-r15: push 15 (18 15) becomes push-i 7 (20 7); r15 save/reload is dropped.
// The 14-instruction realigned arena-unwind call of rt_unwind_return (push rdi; push r9; ...; pop rdi) becomes a call
// to rt_m4b_ur_arena_r15, an rbp-framed helper whose Win64 SEH record can describe its dynamic stack alignment.
func xaAirM4bPatchR15TryLoop(ir any, acc any) any {
	if (ir == nil) {
		return reverse(acc)
	} else {
		ins := alHead(ir)
		if alEqual(ins, []any{18, 15}) {
			return xaAirM4bPatchR15TryLoop(alTail(ir), alCons([]any{20, 7}, acc))
		} else if (alEqual(ins, []any{18, 7}) &&
			pairp(alTail(ir)) &&
			alEqual(alHead(alTail(ir)), []any{18, 9}) &&
			alEqual(nth(8, ir), []any{9, "rt_arena_unwind_to"}) &&
			alEqual(nth(13, ir), []any{19, 7})) {
			return xaAirM4bPatchR15TryLoop(xaGtypDropN(14, ir), alCons([]any{9, "rt_m4b_ur_arena_r15"}, acc))
		} else if (alEqual(ins, []any{71, 392, 15}) || alEqual(ins, []any{2, 15, 5, -32})) {
			return xaAirM4bPatchR15TryLoop(alTail(ir), acc)
		} else {
			return xaAirM4bPatchR15TryLoop(alTail(ir), alCons(ins, acc))
		}
	}
}

// Take instructions from forward IR `ir` up to `(0 stop-lbl)`, returning reversed onto `acc`.
// local
func xaAirM4bTakeUntilLbl(ir any, stopLbl any, acc any) any {
	if (ir == nil) {
		return acc
	} else if (pairp(alHead(ir)) && (alHead(alHead(ir)) == 0) && alEqual(nth(1, alHead(ir)), stopLbl)) {
		return acc
	} else {
		return xaAirM4bTakeUntilLbl(alTail(ir), stopLbl, alCons(alHead(ir), acc))
	}
}

// Emit only `rt_catch_barrier`, `rt_bad_ret`, and `rt_unwind_return` (without `rt_b_xa_try`), honoring `tc-r15-p`.
func xaAirM4bTrampCatchOnlyIrTd(acc any, tcR15P any) any {
	fwd := reverse(xaAirM4bTakeUntilLbl(reverse(xaAirM4bTrampTryIrA(nil)), "rt_b_xa_try", nil))
	if alTruthy(tcR15P) {
		return xaAirM4bUrArenaR15Onto(xaRevPrepend(xaAirM4bPatchR15TryLoop(fwd, nil), acc))
	} else {
		return xaRevPrepend(fwd, acc)
	}
}

// Emit M4b try/unwind trampolines with optional tc-r15 2-root mode (preserving exact stack frame offsets);
// ffi-p selects the try trampoline that also unwinds c-str FFI buffers (see xa-air-m4b-tramp-try-unwind-ir-opts).
func xaAirM4bTrampTryUnwindIrTd(acc any, tcR15P any, ffiP any) any {
	if alTruthy(tcR15P) {
		return xaAirM4bUrArenaR15Onto(
			xaRevPrepend(
				xaAirM4bPatchR15TryLoop(reverse(xaAirM4bTrampTryUnwindIrOpts(nil, ffiP)), nil),
				acc,
			),
		)
	} else {
		return xaAirM4bTrampTryUnwindIrOpts(acc, ffiP)
	}
}

// Emit M4b concurrency and sandbox trampolines for target flags: x86-64 Android (android-p, tc-r15) gets a raw-mode
// `rt_jit_invoke_tramp` that tail-jumps to the entry with its arguments unpacked (the actor error hook runs through
// it, so a trapping actor unwinds to its catch point instead of exiting the process) and returns nil for every
// sandboxed (!jit) mode; Win64 and SysV keep xa-air-m4b-tramp-par-sb-ir-opts.
func xaAirM4bTrampParSbIrTd(acc any, tcR15P any, androidP any) any {
	if (alTruthy(tcR15P) && alTruthy(androidP)) {
		return xaAsm(
			acc,
			label("rt_clone_thread"),
			movRi(0, -38),
			ret(),
			xaAirM4bTrampSbljOnto(true),
			label("rt_jit_invoke_tramp"),
			cmpRi(1, 0),
			jcc("ne", ".Lm4b_jit_r15_deny"),
			movRi(0, 0),
			movGsr(200, 0),
			movRr(11, 7),
			jmp(".Lm4b_cclo_unpack"),
			label(".Lm4b_jit_r15_deny"),
			movRi(0, 7),
			ret(),
		)
	} else {
		return xaAirM4bTrampParSbIrOpts(acc, tcR15P)
	}
}

// Emit M4b concurrency and sandbox trampolines with optional tc-r15 mode (no Linux syscall/arch_prctl or r15 clobber).
// Under tc-r15 (Win64/Android), !jit is denied and r15 is never touched.
func xaAirM4bTrampParSbIrOpts(acc any, tcR15P any) any {
	if alTruthy(tcR15P) {
		return xaAsm(
			acc,
			label("rt_clone_thread"),
			movRi(0, -38),
			ret(),
			xaAirM4bTrampSbljOnto(true),
			label("rt_jit_invoke_tramp"),
			movRi(0, 7),
			ret(),
		)
	} else {
		return xaAirM4bTrampParSbIr(acc)
	}
}

// Emit M4b concurrency and sandbox trampolines: `rt_clone_thread` (Linux `clone`), `rt_sb_longjmp`, and `rt_jit_invoke_tramp`.
func xaAirM4bTrampParSbIr(acc any) any {
	__th_1 := acc
	__th_2 := xaAirM4bTrampCloneOnlyIr(__th_1)
	__th_3 := xaAirM4bTrampSbljOnto(nil, __th_2)
	__th_4 := xaAirM4bTrampParSbIrA(__th_3)
	return xaAirM4bTrampParSbIrB(__th_4)
}

// Segment A of `xa-air-m4b-tramp-par-sb-ir`: emits `rt_jit_invoke_tramp` entry, TC saves, sandbox setup, and invocation.
// ABI: rt_jit_invoke_tramp(rdi=entry, rsi=argc, rdx=argv_i, rcx=sb_mode, r8=fuel, r9=mem, gs:[512]=caps).
// local
func xaAirM4bTrampParSbIrA(acc any) any {
	return xaAsm(
		acc,
		label("rt_jit_invoke_tramp"),
		movRgs(10, 512),
		movRi(0, 0),
		movGsr(200, 0),
		cmpRi(1, 0),
		jcc("ne", ".Lm4b_jit_sb"),
		movRr(11, 7),
		jmp(".Lm4b_cclo_unpack"),
		label(".Lm4b_jit_sb"),
		movRgs(0, 504),
		cmpRr(4, 0),
		jcc("be", "rt_sb_stack_err"),
		push(5),
		movRr(5, 4),
		pushI(5),
		push(3),
		push(14),
		push(15),
		pushI(7),
		pushI(7),
		subRi(4, 192),
		movMr(5, -56, 7),
		movMr(5, -64, 6),
		movMr(5, -72, 2),
		movMr(5, -80, 1),
		movMr(5, -88, 8),
		movMr(5, -96, 9),
		movMr(5, -104, 10),
		xaAirM4bTcSaveLoop(11, xaAirM4bJitTcPairs(true)),
		call("rt_catch_barrier"),
		movGsr(344, 5),
		movGsr(352, 4),
		leaRip(0, "rt_sb_catch"),
		movGsr(360, 0),
		movGsr(376, 3),
		movGsr(384, 14),
		movGsr(392, 15),
		movRm(0, 5, -88),
		movGsr(328, 0),
		movRm(0, 5, -96),
		movGsr(336, 0),
		movRm(0, 5, -104),
		movGsr(496, 0),
		movRm(0, 5, -80),
		movGsr(320, 0),
		cmpRi(0, 2),
		jcc("ne", ".Lm4b_jit_stk"),
		movGsr(408, 12),
		movGsr(368, 13),
		movRi(0, 0),
		movGsr(416, 0),
		movGsr(424, 0),
		movRr(0, 12),
		movRm(1, 5, -96),
		addRr(0, 1),
		jcc("b", ".Lm4b_jit_stk"),
		cmpRr(0, 13),
		jcc("ae", ".Lm4b_jit_stk"),
		movRr(13, 0),
		label(".Lm4b_jit_stk"),
		movRgs(0, 65472),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_jit_hstk"),
		movGsr(504, 0),
		addRi(0, 16646128),
		movRr(4, 0),
		jmp(".Lm4b_jit_invoke"),
		label(".Lm4b_jit_hstk"),
		movRr(0, 4),
		movRi(1, 1048576),
		cmpRr(0, 1),
		jcc("ae", ".Lm4b_jit_sub"),
		movRi(0, 0),
		jmp(".Lm4b_jit_max"),
		label(".Lm4b_jit_sub"),
		subRr(0, 1),
		label(".Lm4b_jit_max"),
		movRgs(1, 504),
		cmpRr(1, 0),
		jcc("ae", ".Lm4b_jit_invoke"),
		movGsr(504, 0),
		label(".Lm4b_jit_invoke"),
		movRm(11, 5, -56),
		movRm(6, 5, -64),
		movRm(2, 5, -72),
		call(".Lm4b_cclo_unpack"),
		movRgs(4, 352),
		movMr(5, -40, 0),
		movRm(0, 5, -80),
		cmpRi(0, 2),
		jcc("ne", ".Lm4b_jit_rst"),
		movRgs(0, 368),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_jit_rst"),
		movRr(13, 0),
	)
}

// Segment B of `xa-air-m4b-tramp-par-sb-ir`: finishes `rt_jit_invoke_tramp`, then emits `rt_sb_catch`.
// local
func xaAirM4bTrampParSbIrB(acc any) any {
	rpairs := xaAirM4bJitTcPairs(nil)
	return xaAsm(
		acc,
		label(".Lm4b_jit_rst"),
		xaAirM4bTcRestoreLoop(8, rpairs),
		movRi(8, 0),
		movGsr(200, 8),
		movRgs(0, 65496),
		movRm(1, 5, -200),
		cmpRr(0, 1),
		jcc("be", ".Lm4b_jit_noar"),
		movRm(7, 5, -200),
		movRi(6, 0),
		call("rt_arena_unwind_to_depth"),
		label(".Lm4b_jit_noar"),
		leaRip(7, "m4b_str_ok_raw"),
		movRi(6, 2),
		call("rt_intern_buf"),
		movMr(5, -48, 0),
		jmp(".Lm4b_jit_mkvec"),
		label("rt_sb_catch"),
		movRm(3, 5, -16),
		movRm(14, 5, -24),
		movRm(15, 5, -32),
		movMr(5, -40, 0),
		movRm(0, 5, -80),
		cmpRi(0, 2),
		jcc("ne", ".Lm4b_jcat_rst"),
		movRgs(0, 368),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_jcat_rst"),
		movRr(13, 0),
		label(".Lm4b_jcat_rst"),
		xaAirM4bTcRestoreLoop(8, rpairs),
		movRi(8, 0),
		movGsr(200, 8),
		movRgs(0, 65496),
		movRm(1, 5, -200),
		cmpRr(0, 1),
		jcc("be", ".Lm4b_jcat_noar"),
		movRm(7, 5, -200),
		movRi(6, 0),
		call("rt_arena_unwind_to_depth"),
		label(".Lm4b_jcat_noar"),
		leaRip(7, "m4b_str_err_raw"),
		movRi(6, 3),
		call("rt_intern_buf"),
		movMr(5, -48, 0),
		label(".Lm4b_jit_mkvec"),
		movRi(7, 2),
		leaRm(6, 5, -48),
		call("rt_b_vec"),
		movRm(3, 5, -16),
		movRm(14, 5, -24),
		movRm(15, 5, -32),
		movRr(4, 5),
		pop(5),
		ret(),
	)
}

// Emit only the x86-64 SHA-NI multi-block SHA-256 compressor leaf `rt_sha256_blocks_shani(rdi=st_u32x8, rsi=blk, rdx=nblocks)`.
// Frameless leaf: preserves all callee-saved registers and clobbers only rsi, rdx, r8, xmm0..xmm10, which are zeroed
// before return so no hash state or message words survive.
func xaAirM4bTrampShaniOnlyIr(acc any) any {
	return xaAsm(
		acc,
		label("rt_sha256_blocks_shani"),
		cmpRi(2, 0),
		jcc("le", ".Lm4b_shani_ret"),
		movdquXm(4, 7, 0),
		movdquXm(5, 7, 16),
		pshufdXxi(4, 4, 27),
		pshufdXxi(5, 5, 27),
		movdqaXx(1, 5),
		punpckhqdqXx(1, 4),
		movdqaXx(2, 5),
		punpcklqdqXx(2, 4),
		leaRip(8, "m4b_shani_shuf"),
		movdquXm(8, 8, 0),
		leaRip(8, "m4b_shani_k32"),
		movdquXm(11, 8, 0),
		movdquXm(12, 8, 16),
		movdquXm(13, 8, 32),
		movdquXm(14, 8, 48),
		align16(),
		label(".Lm4b_shani_blk_lp"),
		xaRtActEmitShani64roundsOnto,
		addRi(6, 64),
		subRi(2, 1),
		jcc("ne", ".Lm4b_shani_blk_lp"),
		movdqaXx(4, 2),
		punpckhqdqXx(4, 1),
		movdqaXx(5, 2),
		punpcklqdqXx(5, 1),
		pshufdXxi(4, 4, 27),
		pshufdXxi(5, 5, 27),
		movdquMx(7, 0, 4),
		movdquMx(7, 16, 5),
		pxorXx(0, 0),
		pxorXx(1, 1),
		pxorXx(2, 2),
		pxorXx(3, 3),
		pxorXx(4, 4),
		pxorXx(5, 5),
		pxorXx(6, 6),
		pxorXx(7, 7),
		pxorXx(8, 8),
		pxorXx(9, 9),
		pxorXx(10, 10),
		pxorXx(11, 11),
		pxorXx(12, 12),
		pxorXx(13, 13),
		pxorXx(14, 14),
		label(".Lm4b_shani_ret"),
		ret(),
	)
}

// Emit only `rt_clone_thread(rdi=entry, rsi=arg, rdx=child_stack_top, rcx=tc_ptr) -> rax=tid` (Linux `clone`).
func xaAirM4bTrampCloneOnlyIr(acc any) any {
	return xaAsm(
		acc,
		label("rt_clone_thread"),
		andRi(2, -16),
		subRi(2, 32),
		movMr(2, 0, 7),
		movMr(2, 8, 6),
		movMr(2, 16, 1),
		movRi(0, 0),
		movMr(2, 24, 0),
		movRi(7, 331520),
		movRr(6, 2),
		movRi(2, 0),
		movRi(10, 0),
		movRi(8, 0),
		movRi(0, 56),
		syscall(),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_ct_parent"),
		movRm(14, 4, 0),
		movRm(15, 4, 8),
		movRm(3, 4, 16),
		addRi(4, 32),
		movRi(7, 4097),
		movRr(6, 3),
		movRi(0, 158),
		syscall(),
		cmpRi(0, 0),
		jcc("l", ".Lm4b_ct_fail"),
		movGsr(0, 3),
		movRi(5, 0),
		movRgs(12, 16),
		movRgs(13, 24),
		movRgs(0, 504),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_ct_slok"),
		movRr(0, 4),
		subRi(0, 262144),
		movGsr(504, 0),
		label(".Lm4b_ct_slok"),
		movRr(0, 14),
		movRr(7, 15),
		movRi(3, 7),
		movRi(14, 7),
		movRi(15, 7),
		callR(0),
		xorRr(7, 7),
		movRi(0, 60),
		syscall(),
		label(".Lm4b_ct_fail"),
		movRi(7, 1),
		movRi(0, 60),
		syscall(),
		label(".Lm4b_ct_parent"),
		ret(),
	)
}

// Emit compact non-JIT `rt_sb_longjmp` and raw-mode `rt_jit_invoke_tramp` (24 B; denies sandbox modes != 0).
func xaAirM4bTrampSbljRawIr(acc any, tcR15P any) any {
	return xaAsm(
		xaAirM4bTrampSbljOnto(tcR15P, acc),
		label("rt_jit_invoke_tramp"),
		cmpRi(1, 0),
		jcc("ne", ".Lm4b_jit_raw_deny"),
		movRi(0, 0),
		movGsr(200, 0),
		movRr(11, 7),
		jmp(".Lm4b_cclo_unpack"),
		label(".Lm4b_jit_raw_deny"),
		movRi(0, 7),
		ret(),
	)
}

// Emit shaken x86-64 concurrency/sandbox trampolines for object builds (`--out-obj`).
func xaAirM4bTrampParSbIrShaken(acc any, tcR15P any, androidP any, cloneP any, sbljP any, fullSbP any) any {
	if alTruthy(fullSbP) {
		return xaAirM4bTrampParSbIrTd(acc, tcR15P, androidP)
	} else {
		a1 := func() any {
			if (!alTruthy(cloneP)) {
				return acc
			} else if alTruthy(tcR15P) {
				return xaAsm(acc, label("rt_clone_thread"), movRi(0, -38), ret())
			} else {
				return xaAirM4bTrampCloneOnlyIr(acc)
			}
		}()
		if alTruthy(sbljP) {
			return xaAirM4bTrampSbljRawIr(a1, tcR15P)
		} else {
			return a1
		}
	}
}

// Assemble the x86-64 static ELF startup and trampoline prefix according to bitmask `mask`:
// 1=cli-main, 2=gc_entry, 4=try/unwind, 8=clone_thread, 16=full-sb-jit, 32=tail_guard, 64=call_clo_vec, 128=dashdash, 256=sblj+raw-jit, 512=crc32c.
func xaAirM4bTrampolineIrMask(mask any) any {
	cliMainP := (!((mask & 1) == 0))
	gcP := (!((mask & 2) == 0))
	tryP := (!((mask & 4) == 0))
	cloneP := (!((mask & 8) == 0))
	fullSbP := (!((mask & 16) == 0))
	tguardP := (!((mask & 32) == 0))
	cvecP := (!((mask & 64) == 0))
	ddP := (!((mask & 128) == 0))
	sbljP := (!((mask & 256) == 0))
	crcP := (!((mask & 512) == 0))
	catchP := (!((mask & 1024) == 0))
	wrP := (!((mask & 2048) == 0))
	sse41P := (func() any { if (!((mask & 4096) == 0)) { return 1 }; return 0 }() | func() any { if (!((mask & 8192) == 0)) { return 2 }; return 0 }())
	a0 := xaAirM4bTrampStartPrefixIrOpts(ddP, sse41P, nil)
	a1 := xaAsm(
		a0,
		jcc("e", func() any { if alTruthy(cliMainP) { return ".Lm4b_exit0" }; return ".Lm4b_nocli" }()),
	)
	a2 := xaAirM4bTrampStartCustomIr(a1)
	a3 := func() any { if alTruthy(cliMainP) { return a2 }; return xaAirM4bTrampStartGenericIr(a2) }()
	a4 := xaAirM4bTrampCliHelpersIrOpts(ddP, sse41P, xaAirM4bTrampStartExitIr(a3))
	a5 := func() any { if alTruthy(cliMainP) { return a4 }; return xaAirM4bTrampCliCallIr(a4) }()
	a6 := xaAirM4bTrampCloIrShaken(a5, nil, gcP, tguardP, cvecP, wrP)
	a7 := func() any {
		if alTruthy(tryP) {
			return xaAirM4bTrampTryUnwindIr(a6)
		} else if alTruthy(catchP) {
			return xaAirM4bTrampCatchOnlyIrTd(a6, nil)
		} else {
			return a6
		}
	}()
	a8 := func() any {
		if alTruthy(fullSbP) {
			return xaAirM4bTrampParSbIr(a7)
		} else {
			b0 := func() any { if alTruthy(cloneP) { return xaAirM4bTrampCloneOnlyIr(a7) }; return a7 }()
			if alTruthy(sbljP) {
				return xaAirM4bTrampSbljRawIr(b0, nil)
			} else {
				return b0
			}
		}
	}()
	a9 := func() any { if alTruthy(crcP) { return xaRtCrc32cHwOnto(a8) }; return xaRtCrc32cDetectOnto(a8) }()
	a10 := func() any { if (!((mask & 16384) == 0)) { return xaRtX64SysTimeNsOnto(a9) }; return a9 }()
	a11 := func() any { if (!((mask & 32768) == 0)) { return xaRtX64U8CopyAvx512Onto(a10) }; return a10 }()
	return reverse(a11)
}

// Assemble the startup path, leaving out the generic dispatcher only for a proven custom CLI export.
func xaAirM4bTrampolineIrOpts(cliMainP any) any {
	return xaAirM4bTrampolineIrMask(func() any { if alTruthy(cliMainP) { return 64511 }; return 64510 }())
}

// General-purpose trampoline layout used by JIT hosts and by template/self-test tooling.
func xaAirM4bTrampolineIr() any {
	return xaAirM4bTrampolineIrOpts(nil)
}

// Environment key whose value `1` makes `rt_ffi_bmi2_probe` pick the portable LEB128/ZigZag path (14 bytes).
func xaRtBmi2EnvKey() any {
	return "ALIEN_NO_BMI2="
}

// Little-endian 32-bit word of env-key bytes `i..i+3`, so the probe's stack copy of the key always spells it
// (hand-typed immediates once stored "ALIEN_NO?BMI2=" and silently ignored ALIEN_NO_BMI2=1).
// local
func xaRtBmi2KeyLe32(i any) any {
	k := xaRtBmi2EnvKey()
	return (alAt(k, i) | (alWrap(alShl(alAt(k, alWrap((i + 1))), 8)) | (alWrap(alShl(alAt(k, alWrap((i + 2))), 16)) | alWrap(alShl(alAt(k, alWrap((i + 3))), 24)))))
}

// Emit `rt_ffi_bmi2_probe(rdi=dummy) -> rax` (1=BMI1+BMI2 available, 2=portable fallback).
// local
func xaRtFfiBmi2ProbeOnto(acc any) any {
	return xaAsm(
		acc,
		label("rt_ffi_bmi2_probe"),
		movRrip(8, "rt_cli_envp"),
		cmpRi(8, 0),
		jcc("e", ".Lbmi2_cpuid"),
		subRi(4, 24),
		movRi(0, xaRtBmi2KeyLe32(0)),
		movMr32(4, 0, 0),
		movRi(0, xaRtBmi2KeyLe32(4)),
		movMr32(4, 4, 0),
		movRi(0, xaRtBmi2KeyLe32(8)),
		movMr32(4, 8, 0),
		movRi(0, alAt(xaRtBmi2EnvKey(), 12)),
		movMr8(4, 12, 0),
		movRi(0, alAt(xaRtBmi2EnvKey(), 13)),
		movMr8(4, 13, 0),
		label(".Lbmi2_env_lp"),
		movRm(9, 8, 0),
		cmpRi(9, 0),
		jcc("e", ".Lbmi2_env_none"),
		addRi(8, 8),
		movRr(10, 4),
		movRi(11, 14),
		label(".Lbmi2_env_cmp"),
		cmpRi(11, 0),
		jcc("e", ".Lbmi2_env_hit"),
		movzxRm8(0, 9, 0),
		movzxRm8(2, 10, 0),
		cmpRr(0, 2),
		jcc("ne", ".Lbmi2_env_lp"),
		addRi(9, 1),
		addRi(10, 1),
		subRi(11, 1),
		jmp(".Lbmi2_env_cmp"),
		label(".Lbmi2_env_hit"),
		movzxRm8(0, 9, 0),
		cmpRi(0, 49),
		jcc("ne", ".Lbmi2_env_lp"),
		movzxRm8(0, 9, 1),
		cmpRi(0, 0),
		jcc("ne", ".Lbmi2_env_lp"),
		addRi(4, 24),
		movRi(0, 2),
		ret(),
		label(".Lbmi2_env_none"),
		addRi(4, 24),
		label(".Lbmi2_cpuid"),
		push(3),
		movRi(0, 0),
		cpuid(),
		cmpRi(0, 7),
		jcc("b", ".Lbmi2_no"),
		movRi(0, 7),
		xorRr(1, 1),
		cpuid(),
		andRi(3, 264),
		cmpRi(3, 264),
		jcc("ne", ".Lbmi2_no"),
		pop(3),
		movRi(0, 1),
		ret(),
		label(".Lbmi2_no"),
		pop(3),
		movRi(0, 2),
		ret(),
	)
}

// Emit shared 9/10-byte PEXT continuation and bounded byte-by-byte LEB128 tail decoder.
// local
func xaRtFfiBmi2Dec910TailOnto(pextRbx any, l910 any, l10 any, lTail any, lTb any, lTb9 any, lSt any, lDone any, acc any) any {
	return xaAsm(
		acc,
		label(l910),
		ascii(pextRbx),
		movzxRm8(10, 6, 8),
		cmpRi(10, 128),
		jcc("ae", l10),
		shlRi(10, 56),
		orRr(0, 10),
		addRi(6, 9),
		jmp(lSt),
		label(l10),
		andRi(10, 127),
		shlRi(10, 56),
		orRr(0, 10),
		movzxRm8(11, 6, 9),
		cmpRi(11, 1),
		jcc("a", ".Lbd_err"),
		shlRi(11, 63),
		orRr(0, 11),
		addRi(6, 10),
		jmp(lSt),
		label(lTail),
		xorRr(0, 0),
		xorRr(1, 1),
		label(lTb),
		cmpRr(6, 2),
		jcc("ae", ".Lbd_err"),
		movzxRm8(10, 6, 0),
		addRi(6, 1),
		cmpRi(1, 63),
		jcc("e", lTb9),
		movRr(11, 10),
		andRi(11, 127),
		shlRcl(11),
		orRr(0, 11),
		cmpRi(10, 128),
		jcc("b", lDone),
		addRi(1, 7),
		jmp(lTb),
		label(lTb9),
		cmpRi(10, 1),
		jcc("a", ".Lbd_err"),
		shlRi(10, 63),
		orRr(0, 10),
	)
}

// Emit `rt_ffi_leb128_dec_bmi2` part A: frameless 1-byte single fast path + bulk ZigZag array PEXT loop.
// local
func xaRtFfiBmi2DecArrOnto(acc any) any {
	pextRaxR11 := xaMdBytesLoop([]any{196, 194, 250, 245, 195}, nil)
	pextRaxRbx := xaMdBytesLoop([]any{196, 226, 250, 245, 195}, nil)
	return xaAsm(
		acc,
		label("rt_ffi_leb128_dec_bmi2"),
		cmpRi(8, 0),
		jcc("ge", ".Lbd_multi"),
		cmpRr(6, 2),
		jcc("ae", ".Lbd_err0"),
		movzxRx8(0, 7, 6),
		cmpRi(0, 128),
		jcc("ae", ".Lbd_multi"),
		cmpRi(8, -1),
		jcc("e", ".Lbd_1b_raw"),
		movRr(10, 0),
		shrRi(0, 1),
		andRi(10, 1),
		negR(10),
		xorRr(0, 10),
		label(".Lbd_1b_raw"),
		movMr(1, 0, 0),
		leaRm(0, 6, 1),
		shlRi(0, 3),
		ret(),
		label(".Lbd_err0"),
		movRi(0, -8),
		ret(),
		label(".Lbd_multi"),
		push(3),
		push(12),
		movRr(12, 1),
		addRr(2, 7),
		addRr(6, 7),
		cmpRi(8, 0),
		jcc("e", ".Lbd_done"),
		movRi(9, -9187201950435737472),
		movRi(3, 9187201950435737471),
		cmpRi(8, 0),
		jcc("l", ".Lbd_one"),
		label(".Lbd_arr_lp"),
		movRr(0, 2),
		subRr(0, 6),
		cmpRi(0, 10),
		jcc("b", ".Lbd_arr_tail"),
		movRm(0, 6, 0),
		movRr(10, 0),
		notR(10),
		andRr(10, 9),
		jcc("e", ".Lbd_arr_910"),
		leaRm(11, 10, -1),
		xorRr(11, 10),
		andRr(11, 3),
		ascii(pextRaxR11),
		bsfRr(10, 10),
		addRi(10, 1),
		shrRi(10, 3),
		addRr(6, 10),
		label(".Lbd_arr_zz"),
		movRr(11, 0),
		shrRi(0, 1),
		andRi(11, 1),
		negR(11),
		xorRr(0, 11),
		movMr(12, 0, 0),
		addRi(12, 8),
		subRi(8, 1),
		jcc("ne", ".Lbd_arr_lp"),
		jmp(".Lbd_done"),
		xaRtFfiBmi2Dec910TailOnto(
			pextRaxRbx,
			".Lbd_arr_910",
			".Lbd_arr_10",
			".Lbd_arr_tail",
			".Lbd_at_b",
			".Lbd_at_b9",
			".Lbd_arr_zz",
			".Lbd_at_st",
		),
		label(".Lbd_at_st"),
		movRr(11, 0),
		shrRi(0, 1),
		andRi(11, 1),
		negR(11),
		xorRr(0, 11),
		movMr(12, 0, 0),
		addRi(12, 8),
		subRi(8, 1),
		jcc("ne", ".Lbd_arr_tail"),
		jmp(".Lbd_done"),
	)
}

// Emit `rt_ffi_leb128_dec_bmi2` part B: multi-byte single scalar PEXT decoder (-1 unsigned, -2 zigzag) + exit.
// local
func xaRtFfiBmi2DecOneOnto(acc any) any {
	pextRaxR11 := xaMdBytesLoop([]any{196, 194, 250, 245, 195}, nil)
	pextRaxRbx := xaMdBytesLoop([]any{196, 226, 250, 245, 195}, nil)
	return xaAsm(
		acc,
		label(".Lbd_one"),
		movRr(0, 2),
		subRr(0, 6),
		cmpRi(0, 10),
		jcc("b", ".Lbd_one_tail"),
		movRm(0, 6, 0),
		movRr(10, 0),
		notR(10),
		andRr(10, 9),
		jcc("e", ".Lbd_one_910"),
		leaRm(11, 10, -1),
		xorRr(11, 10),
		andRr(11, 3),
		ascii(pextRaxR11),
		bsfRr(10, 10),
		addRi(10, 1),
		shrRi(10, 3),
		addRr(6, 10),
		jmp(".Lbd_one_st"),
		xaRtFfiBmi2Dec910TailOnto(
			pextRaxRbx,
			".Lbd_one_910",
			".Lbd_one_10",
			".Lbd_one_tail",
			".Lbd_ot_b",
			".Lbd_ot_b9",
			".Lbd_one_st",
			".Lbd_one_st",
		),
		label(".Lbd_one_st"),
		cmpRi(8, -1),
		jcc("e", ".Lbd_one_raw"),
		movRr(11, 0),
		shrRi(0, 1),
		andRi(11, 1),
		negR(11),
		xorRr(0, 11),
		label(".Lbd_one_raw"),
		movMr(12, 0, 0),
		label(".Lbd_done"),
		movRr(0, 6),
		subRr(0, 7),
		shlRi(0, 3),
		pop(12),
		pop(3),
		ret(),
		label(".Lbd_err"),
		movRi(0, -8),
		pop(12),
		pop(3),
		ret(),
	)
}

// Emit `rt_ffi_leb128_enc_bmi2` part A: zero-push frameless array & 1-byte single encoder (atomic on cap full).
// local
func xaRtFfiBmi2EncArrOnto(acc any) any {
	return xaAsm(
		acc,
		label("rt_ffi_leb128_enc_bmi2"),
		cmpRi(6, 0),
		jcc("ge", ".Lbe_arr_entry"),
		cmpRr(1, 8),
		jcc("ae", ".Lbe_err0"),
		movRr(0, 7),
		cmpRi(6, -1),
		jcc("e", ".Lbe_1b_chk"),
		movRr(10, 0),
		shlRi(0, 1),
		sarRi(10, 63),
		xorRr(0, 10),
		label(".Lbe_1b_chk"),
		cmpRi(0, 128),
		jcc("ae", ".Lbe_one_mb"),
		movXr8(2, 1, 0),
		leaRm(0, 1, 1),
		shlRi(0, 3),
		ret(),
		label(".Lbe_err0"),
		movRi(0, -8),
		ret(),
		label(".Lbe_arr_entry"),
		movRr(11, 2),
		addRr(11, 1),
		addRr(8, 2),
		cmpRi(6, 0),
		jcc("e", ".Lbe_done"),
		label(".Lbe_arr_lp"),
		movRr(0, 8),
		subRr(0, 11),
		cmpRi(0, 10),
		jcc("b", ".Lbe_arr_tail"),
		movRm(0, 7, 0),
		addRi(7, 8),
		movRr(1, 0),
		shlRi(0, 1),
		sarRi(1, 63),
		xorRr(0, 1),
		cmpRi(0, 128),
		jcc("ae", ".Lbe_arr_mb"),
		movMr8(11, 0, 0),
		addRi(11, 1),
		subRi(6, 1),
		jcc("ne", ".Lbe_arr_lp"),
		jmp(".Lbe_done"),
		label(".Lbe_arr_mb"),
		movRr(1, 0),
		orRi(1, 128),
		movMr8(11, 0, 1),
		shrRi(0, 7),
		addRi(11, 1),
		cmpRi(0, 128),
		jcc("ae", ".Lbe_arr_mb"),
		movMr8(11, 0, 0),
		addRi(11, 1),
		subRi(6, 1),
		jcc("ne", ".Lbe_arr_lp"),
		jmp(".Lbe_done"),
		label(".Lbe_arr_tail"),
		movRm(0, 7, 0),
		addRi(7, 8),
		movRr(1, 0),
		shlRi(0, 1),
		sarRi(1, 63),
		xorRr(0, 1),
		movRr(9, 0),
		movRi(10, 1),
		label(".Lbe_at_cnt"),
		cmpRi(9, 128),
		jcc("b", ".Lbe_at_chk"),
		shrRi(9, 7),
		addRi(10, 1),
		jmp(".Lbe_at_cnt"),
		label(".Lbe_at_chk"),
		movRr(9, 8),
		subRr(9, 11),
		cmpRr(9, 10),
		jcc("b", ".Lbe_err0"),
		label(".Lbe_at_wr"),
		cmpRi(0, 128),
		jcc("b", ".Lbe_at_last"),
		movRr(1, 0),
		orRi(1, 128),
		movMr8(11, 0, 1),
		shrRi(0, 7),
		addRi(11, 1),
		jmp(".Lbe_at_wr"),
		label(".Lbe_at_last"),
		movMr8(11, 0, 0),
		addRi(11, 1),
		subRi(6, 1),
		jcc("ne", ".Lbe_arr_tail"),
		jmp(".Lbe_done"),
	)
}

// Emit `rt_ffi_leb128_enc_bmi2` part B: zero-push multi-byte single scalar encoder (atomic on cap full).
// local
func xaRtFfiBmi2EncOneOnto(acc any) any {
	return xaAsm(
		acc,
		label(".Lbe_one_mb"),
		movRr(11, 2),
		addRr(11, 1),
		addRr(8, 2),
		movRr(9, 8),
		subRr(9, 11),
		cmpRi(9, 10),
		jcc("b", ".Lbe_one_tail"),
		label(".Lbe_one_lp"),
		movRr(1, 0),
		orRi(1, 128),
		movMr8(11, 0, 1),
		shrRi(0, 7),
		addRi(11, 1),
		cmpRi(0, 128),
		jcc("ae", ".Lbe_one_lp"),
		movMr8(11, 0, 0),
		addRi(11, 1),
		label(".Lbe_done"),
		movRr(0, 11),
		subRr(0, 2),
		shlRi(0, 3),
		ret(),
		label(".Lbe_one_tail"),
		movRr(9, 0),
		movRi(10, 1),
		label(".Lbe_ot_cnt"),
		cmpRi(9, 128),
		jcc("b", ".Lbe_ot_chk"),
		shrRi(9, 7),
		addRi(10, 1),
		jmp(".Lbe_ot_cnt"),
		label(".Lbe_ot_chk"),
		movRr(9, 8),
		subRr(9, 11),
		cmpRr(9, 10),
		jcc("b", ".Lbe_err0"),
		jmp(".Lbe_one_lp"),
	)
}

// True when any LEB128/ZigZag FFI runtime routine is in the shaken runtime routine set `rt-names`.
func xaRtFfiBmi2NeededP(rtNames any) any {
	return ((!(xaSbHasP("rt_ffi_read_leb128_core", rtNames) == nil)) ||
		(!(xaSbHasP("rt_ffi_read_zigzag_arr_core", rtNames) == nil)) ||
		(!(xaSbHasP("rt_ffi_write_leb128_core", rtNames) == nil)) ||
		(!(xaSbHasP("rt_ffi_write_zigzag_arr_core", rtNames) == nil)))
}

// True when any LEB128/ZigZag FFI runtime routine appears in AIR-L function list `fns`.
func xaRtFfiBmi2NeededPFns(fns any) any {
	if (fns == nil) {
		return nil
	} else {
		nm := alStr(xaAirFnName(alHead(fns)))
		if (alEqual(nm, "rt_ffi_read_leb128_core") ||
			alEqual(nm, "rt_ffi_read_zigzag_arr_core") ||
			alEqual(nm, "rt_ffi_write_leb128_core") ||
			alEqual(nm, "rt_ffi_write_zigzag_arr_core")) {
			return true
		} else {
			return xaRtFfiBmi2NeededPFns(alTail(fns))
		}
	}
}

// Emit the x86-64 BMI1/BMI2 LEB128/ZigZag hardware leaf suite as an xa-asm IR list.
func xaRtFfiBmi2X64Ir() any {
	return reverse(
		func() any {
			__th_1 := nil
			__th_2 := xaRtFfiBmi2ProbeOnto(__th_1)
			__th_3 := xaRtFfiBmi2DecArrOnto(__th_2)
			__th_4 := xaRtFfiBmi2DecOneOnto(__th_3)
			__th_5 := xaRtFfiBmi2EncArrOnto(__th_4)
			return xaRtFfiBmi2EncOneOnto(__th_5)
		}(),
	)
}

// Skip a feature's set-to-one block if the environment contains an exact override string.
// Keep r8 (maximum CPUID leaf) and r9 (CPUID.1 ECX) live across the scan.
// local
func xaAirM4bTrampFpxOverride(word any, prefix any, disabled any, acc any) any {
	lp := alCat(prefix, "_next")
	cmp := alCat(prefix, "_cmp")
	done := alCat(prefix, "_done")
	return xaAsm(
		acc,
		movRrip(11, "rt_cli_envp"),
		cmpRi(11, 0),
		jcc("e", done),
		label(lp),
		movRm(1, 11, 0),
		addRi(11, 8),
		cmpRi(1, 0),
		jcc("e", done),
		leaRip(10, word),
		label(cmp),
		movzxRm8(0, 1, 0),
		movzxRm8(2, 10, 0),
		cmpRr(0, 2),
		jcc("ne", lp),
		cmpRi(0, 0),
		jcc("e", disabled),
		addRi(1, 1),
		addRi(10, 1),
		jmp(cmp),
		label(done),
	)
}

// Detect F16C independently of AVX2 or FMA, including operating system support for XMM/YMM state.
// local
func xaAirM4bTrampDetectF16c(acc any) any {
	a := xaAsm(
		acc,
		movRr(10, 9),
		andRi(10, 939524096),
		cmpRi(10, 939524096),
		jcc("ne", ".Lm4b_cpu_chk_avx2"),
		xorRr(1, 1),
		xgetbv(),
		andRi(0, 6),
		cmpRi(0, 6),
		jcc("ne", ".Lm4b_cpu_chk_avx2"),
	)
	b := xaAirM4bTrampFpxOverride("m4b_env_force_no_f16c", ".Lm4b_no_f16c", ".Lm4b_cpu_chk_avx2", a)
	return xaAsm(b, movRi(0, 1), movRipr("rt_has_f16c", 0), label(".Lm4b_cpu_chk_avx2"))
}

// Report whether target descriptor `td` enables the x86-64 Linux ELF zero-copy `c-str`/`c-bytes`/shallow Tier-0 leaf entry (`gs:` and `--lib-tc=r15`).
func xaFfiCstrLeafTargetP(td any) any {
	return alOr(
		(td == nil),
		func() any {
			return alAnd(
				xaTgtX64P(td),
				func() any {
					return ((!alTruthy(xaTgtWin64AbiP(td))) && (!alTruthy(xaTgtAndroidP(td))))
				},
			)
		},
	)
}

// Report whether `ret-ty` is a scalar C return type supported by the zero-copy `c-str` leaf wrapper.
func xaFfiCstrRetOkP(retTy any) any {
	return xaBeX64LeafInP(retTy, []any{"i64", "int", "u64", "c-ptr", "i32", "u32", "bool", "void"})
}

// Report whether `ret-ty` requires the AIR-L closure to prove a tagged fixnum return value.
func xaFfiCstrRetFixP(retTy any) any {
	return xaBeX64LeafInP(retTy, []any{"i64", "int", "u64", "c-ptr", "i32", "u32"})
}

// Check `export-c` signature eligibility: 0..6 SysV GPR slots (`c-str`, `c-bytes` [2 GPRs], scalar ints, `bool`) and scalar/void return.
func xaFfiCstrSigOkP(params any, retTy any, n any, hasCstr any) any {
	if (params == nil) {
		return xaFfiCstrRetOkP(retTy)
	} else {
		fty := xaBeX64ParamFty(alHead(params))
		if alEqual(fty, "c-bytes") {
			return alAnd(
				(alWrap((n + 2)) <= 6),
				func() any {
					return xaFfiCstrSigOkP(alTail(params), retTy, alWrap((n + 2)), true)
				},
			)
		} else if (n >= 6) {
			return nil
		} else if alEqual(fty, "c-str") {
			return xaFfiCstrSigOkP(alTail(params), retTy, alWrap((n + 1)), true)
		} else if (alTruthy(xaBeX64LeafIntFtyP(fty)) || alEqual(fty, "bool")) {
			return xaFfiCstrSigOkP(alTail(params), retTy, alWrap((n + 1)), hasCstr)
		} else {
			return nil
		}
	}
}

// Return Alien parameter GPR numbers holding `c-str`/`c-bytes` parameters at root entry (indexed by Alien param position).
// local
func xaFfiCstrCstrRegs(params any, pi any, acc any) any {
	if (params == nil) {
		return acc
	} else {
		fty := xaBeX64ParamFty(alHead(params))
		return xaFfiCstrCstrRegs(
			alTail(params),
			alWrap((pi + 1)),
			func() any { if (alEqual(fty, "c-str") || alEqual(fty, "c-bytes")) { return alCons(nth(pi, []any{7, 6, 2, 1, 8, 9}), acc) }; return acc }(),
		)
	}
}

// Count `c-str`/`c-bytes` borrowed parameters in `params`.
// local
func xaFfiCstrCntCstr(params any, n any) any {
	if (params == nil) {
		return n
	} else {
		fty := xaBeX64ParamFty(alHead(params))
		return xaFfiCstrCntCstr(
			alTail(params),
			func() any { if (alEqual(fty, "c-str") || alEqual(fty, "c-bytes")) { return alWrap((n + 1)) }; return n }(),
		)
	}
}

// Count total incoming C SysV GPR registers consumed by `params` (`c-bytes` consumes 2 GPRs).
// local
func xaFfiCstrCntGprs(params any, n any) any {
	if (params == nil) {
		return n
	} else {
		fty := xaBeX64ParamFty(alHead(params))
		return xaFfiCstrCntGprs(
			alTail(params),
			alWrap((n + func() any { if alEqual(fty, "c-bytes") { return 2 }; return 1 }())),
		)
	}
}

// Check whether `params` has strictly one `c-str` parameter and no other parameters.
// local
func xaFfiCstrOneCstrP(params any) any {
	return (pairp(params) && (alTail(params) == nil) && alEqual(xaBeX64ParamFty(alHead(params)), "c-str"))
}

// Compute wrapper stack frame size `W >= raw` with `W % 16 == 8` (24 bytes for single `c-str` arg).
// local
func xaFfiCstrFrameSize(ng any, nc any, oneCstr any) any {
	if alTruthy(oneCstr) {
		return 24
	} else {
		raw := alWrap((alWrap((ng * 8)) + alWrap((nc * 24))))
		raw1 := func() any { if (raw == 0) { return 8 }; return raw }()
		rem := (raw1 & 15)
		if (rem <= 8) {
			return alWrap((alWrap((raw1 - rem)) + 8))
		} else {
			return alWrap((alWrap((raw1 - rem)) + 24))
		}
	}
}

// Emit NULL checks (`test r, r; je l-slow`) for `c-str` and bounds checks for `c-bytes` / fixnum scalars onto reversed `acc`.
// local
func xaFfiCstrArgChks(params any, gi any, lSlow any, cSym any, acc any) any {
	if (params == nil) {
		return acc
	} else {
		fty := xaBeX64ParamFty(alHead(params))
		reg := nth(gi, []any{7, 6, 2, 1, 8, 9})
		if alEqual(fty, "c-str") {
			return xaFfiCstrArgChks(
				alTail(params),
				alWrap((gi + 1)),
				lSlow,
				cSym,
				alCons([]any{5, "e", lSlow}, alCons([]any{28, reg, reg}, acc)),
			)
		} else if alEqual(fty, "c-bytes") {
			nreg := nth(alWrap((gi + 1)), []any{7, 6, 2, 1, 8, 9})
			lOk := alCat(".Lcz_cbok_", alCat(cSym, alCat("_", alStr(gi))))
			return xaFfiCstrArgChks(
				alTail(params),
				alWrap((gi + 2)),
				lSlow,
				cSym,
				func() any {
					__th_1 := acc
					__th_2 := alCons([]any{28, nreg, nreg}, __th_1)
					__th_3 := alCons([]any{5, "e", lOk}, __th_2)
					__th_4 := alCons([]any{28, reg, reg}, __th_3)
					__th_5 := alCons([]any{5, "e", lSlow}, __th_4)
					__th_6 := alCons([]any{14, 11, nreg, -1}, __th_5)
					__th_7 := alCons([]any{10, 11, 67108863}, __th_6)
					__th_8 := alCons([]any{5, "a", lSlow}, __th_7)
					__th_9 := alCons([]any{1, 11, reg}, __th_8)
					__th_10 := alCons([]any{23, 11, nreg}, __th_9)
					__th_11 := alCons([]any{22, 11, reg}, __th_10)
					__th_12 := alCons([]any{5, "b", lSlow}, __th_11)
					return alCons([]any{0, lOk}, __th_12)
				}(),
			)
		} else if (alEqual(fty, "u64") || alEqual(fty, "c-ptr")) {
			return xaFfiCstrArgChks(
				alTail(params),
				alWrap((gi + 1)),
				lSlow,
				cSym,
				func() any {
					__th_1 := acc
					__th_2 := alCons([]any{1, 11, reg}, __th_1)
					__th_3 := alCons([]any{35, 11, 60}, __th_2)
					__th_4 := alCons([]any{28, 11, 11}, __th_3)
					return alCons([]any{5, "ne", lSlow}, __th_4)
				}(),
			)
		} else if (alEqual(fty, "i64") || alEqual(fty, "int")) {
			return xaFfiCstrArgChks(
				alTail(params),
				alWrap((gi + 1)),
				lSlow,
				cSym,
				func() any {
					__th_1 := acc
					__th_2 := alCons([]any{1, 11, reg}, __th_1)
					__th_3 := alCons([]any{34, 11, 3}, __th_2)
					__th_4 := alCons([]any{36, 11, 3}, __th_3)
					__th_5 := alCons([]any{22, reg, 11}, __th_4)
					return alCons([]any{5, "ne", lSlow}, __th_5)
				}(),
			)
		} else {
			return xaFfiCstrArgChks(alTail(params), alWrap((gi + 1)), lSlow, cSym, acc)
		}
	}
}

// Save all original SysV C GPR arguments to `[rsp + i*8]` (or `[rsp + 16]` for the single `c-str` fast frame).
// local
func xaFfiCstrSaveArgs(ng any, oneCstr any, i any, acc any) any {
	if alTruthy(oneCstr) {
		return alCons([]any{3, 4, 16, 7}, acc)
	} else if (i >= ng) {
		return acc
	} else {
		return xaFfiCstrSaveArgs(
			ng,
			nil,
			alWrap((i + 1)),
			alCons([]any{3, 4, alWrap((i * 8)), nth(i, []any{7, 6, 2, 1, 8, 9})}, acc),
		)
	}
}

// Restore all original SysV C GPR arguments from the wrapper frame onto reversed `acc`.
// local
func xaFfiCstrRestoreArgs(ng any, oneCstr any, i any, acc any) any {
	if alTruthy(oneCstr) {
		return alCons([]any{2, 7, 4, 16}, acc)
	} else if (i >= ng) {
		return acc
	} else {
		return xaFfiCstrRestoreArgs(
			ng,
			nil,
			alWrap((i + 1)),
			alCons([]any{2, nth(i, []any{7, 6, 2, 1, 8, 9}), 4, alWrap((i * 8))}, acc),
		)
	}
}

// Emit borrowed 24-byte stack descriptor stores for each `c-str` (via `rt_lib_cstr_len`) and `c-bytes` (direct `(ptr, len)`) onto reversed `acc`.
// local
func xaFfiCstrEmitDescs(params any, gi any, ng any, oneCstr any, doff any, lBail any, firstP any, acc any) any {
	if (params == nil) {
		return acc
	} else if alEqual(xaBeX64ParamFty(alHead(params)), "c-str") {
		a0 := func() any { if (alTruthy(firstP) && (gi == 0)) { return acc }; return alCons([]any{2, 7, 4, alWrap((gi * 8))}, acc) }()
		a1 := func() any {
			__th_1 := a0
			__th_2 := alCons([]any{9, "rt_lib_cstr_len"}, __th_1)
			__th_3 := alCons([]any{28, 0, 0}, __th_2)
			__th_4 := alCons([]any{5, "s", lBail}, __th_3)
			__th_5 := alCons([]any{142, 4, doff, -1}, __th_4)
			return alCons([]any{3, 4, alWrap((doff + 8)), 0}, __th_5)
		}()
		a2 := func() any { if alTruthy(oneCstr) { return a1 }; return alCons([]any{3, 4, alWrap((doff + 16)), 11}, alCons([]any{2, 11, 4, alWrap((gi * 8))}, a1)) }()
		return xaFfiCstrEmitDescs(
			alTail(params),
			alWrap((gi + 1)),
			ng,
			oneCstr,
			alWrap((doff + 24)),
			lBail,
			nil,
			a2,
		)
	} else if alEqual(xaBeX64ParamFty(alHead(params)), "c-bytes") {
		a1 := func() any {
			__th_1 := acc
			__th_2 := alCons([]any{142, 4, doff, -1}, __th_1)
			__th_3 := alCons([]any{2, 11, 4, alWrap((alWrap((gi + 1)) * 8))}, __th_2)
			__th_4 := alCons([]any{3, 4, alWrap((doff + 8)), 11}, __th_3)
			__th_5 := alCons([]any{2, 11, 4, alWrap((gi * 8))}, __th_4)
			return alCons([]any{3, 4, alWrap((doff + 16)), 11}, __th_5)
		}()
		return xaFfiCstrEmitDescs(
			alTail(params),
			alWrap((gi + 2)),
			ng,
			oneCstr,
			alWrap((doff + 24)),
			lBail,
			firstP,
			a1,
		)
	} else {
		return xaFfiCstrEmitDescs(alTail(params), alWrap((gi + 1)), ng, oneCstr, doff, lBail, firstP, acc)
	}
}

// Load Alien argument registers `rdi..r9` (indexed by Alien param position `pi`, reading C GPR save slot `gi`) onto reversed `acc`.
// local
func xaFfiCstrLoadArgs(params any, pi any, gi any, doff any, acc any) any {
	if (params == nil) {
		return acc
	} else {
		fty := xaBeX64ParamFty(alHead(params))
		reg := nth(pi, []any{7, 6, 2, 1, 8, 9})
		if alEqual(fty, "c-str") {
			return xaFfiCstrLoadArgs(
				alTail(params),
				alWrap((pi + 1)),
				alWrap((gi + 1)),
				alWrap((doff + 24)),
				alCons([]any{14, reg, 4, alWrap((doff + 2))}, acc),
			)
		} else if alEqual(fty, "c-bytes") {
			return xaFfiCstrLoadArgs(
				alTail(params),
				alWrap((pi + 1)),
				alWrap((gi + 2)),
				alWrap((doff + 24)),
				alCons([]any{14, reg, 4, alWrap((doff + 2))}, acc),
			)
		} else if (alEqual(fty, "i64") || alEqual(fty, "int") || alEqual(fty, "u64") || alEqual(fty, "c-ptr")) {
			return xaFfiCstrLoadArgs(
				alTail(params),
				alWrap((pi + 1)),
				alWrap((gi + 1)),
				doff,
				alCons([]any{34, reg, 3}, alCons([]any{2, reg, 4, alWrap((gi * 8))}, acc)),
			)
		} else if alEqual(fty, "i32") {
			return xaFfiCstrLoadArgs(
				alTail(params),
				alWrap((pi + 1)),
				alWrap((gi + 1)),
				doff,
				alCons([]any{34, reg, 3}, alCons([]any{145, 32, reg, reg}, alCons([]any{2, reg, 4, alWrap((gi * 8))}, acc))),
			)
		} else if alEqual(fty, "u32") {
			return xaFfiCstrLoadArgs(
				alTail(params),
				alWrap((pi + 1)),
				alWrap((gi + 1)),
				doff,
				alCons([]any{34, reg, 3}, alCons([]any{56, reg, reg}, alCons([]any{2, reg, 4, alWrap((gi * 8))}, acc))),
			)
		} else if alEqual(fty, "bool") {
			return xaFfiCstrLoadArgs(
				alTail(params),
				alWrap((pi + 1)),
				alWrap((gi + 1)),
				doff,
				func() any {
					__th_1 := acc
					__th_2 := alCons([]any{38, reg, 4, alWrap((gi * 8))}, __th_1)
					__th_3 := alCons([]any{141, reg}, __th_2)
					__th_4 := alCons([]any{28, reg, reg}, __th_3)
					__th_5 := alCons([]any{4, 11, 7}, __th_4)
					__th_6 := alCons([]any{16, 10, "rt_val_t"}, __th_5)
					__th_7 := alCons([]any{76, "ne", 11, 10}, __th_6)
					return alCons([]any{1, reg, 11}, __th_7)
				}(),
			)
		} else {
			return xaFfiCstrLoadArgs(alTail(params), alWrap((pi + 1)), alWrap((gi + 1)), doff, acc)
		}
	}
}

// Emit scalar C return conversion and range-check bailout for `ret-ty` onto reversed `acc`.
// local
func xaFfiCstrRetConv(retTy any, lBail any, acc any) any {
	if (alEqual(retTy, "i64") || alEqual(retTy, "int")) {
		return alCons([]any{36, 0, 3}, acc)
	} else if (alEqual(retTy, "u64") || alEqual(retTy, "c-ptr")) {
		return alCons([]any{5, "s", lBail}, alCons([]any{28, 0, 0}, alCons([]any{36, 0, 3}, acc)))
	} else if alEqual(retTy, "i32") {
		__th_1 := acc
		__th_2 := alCons([]any{36, 0, 3}, __th_1)
		__th_3 := alCons([]any{145, 32, 11, 0}, __th_2)
		__th_4 := alCons([]any{22, 0, 11}, __th_3)
		return alCons([]any{5, "ne", lBail}, __th_4)
	} else if alEqual(retTy, "u32") {
		__th_1 := acc
		__th_2 := alCons([]any{36, 0, 3}, __th_1)
		__th_3 := alCons([]any{1, 11, 0}, __th_2)
		__th_4 := alCons([]any{35, 11, 32}, __th_3)
		__th_5 := alCons([]any{28, 11, 11}, __th_4)
		return alCons([]any{5, "ne", lBail}, __th_5)
	} else if alEqual(retTy, "bool") {
		return alCons([]any{141, 0}, alCons([]any{140, "ne", 0}, alCons([]any{10, 0, 7}, acc)))
	} else {
		return acc
	}
}

// Assign unique STB_LOCAL clone symbols `xa_cz_<c-sym>_<k>` so each clone receives its own DWARF FDE.
// local
func xaFfiCstrClMap(order any, cSym any, k any, m any) any {
	if (order == nil) {
		return m
	} else {
		return xaFfiCstrClMap(
			alTail(order),
			cSym,
			alWrap((k + 1)),
			alPut(m, alHead(order), alCat("xa_cz_", alCat(cSym, alCat("_", alStr(k))))),
		)
	}
}

// Clone every verified user function in `order`, returning concatenated MIR or nil if any clone fails.
// local
func xaFfiCstrCloneAll(order any, idx any, clMap any, onlyBor any, rootLbl any, rootCregs any, cSym any, k any, acc any) any {
	if (order == nil) {
		return xaObjFlattenIrsRev(reverse(acc), nil)
	} else {
		hlbl := alHead(order)
		hit := alGet(idx, hlbl)
		lCl := alGet(clMap, hlbl)
		pfx := alCat(".Lcz_b_", alCat(cSym, alCat("_", alCat(alStr(k), "_"))))
		cregs := func() any { if alEqual(hlbl, rootLbl) { return rootCregs }; return nil }()
		cir := func() any { if (hit == nil) { return nil }; return xaFfiCstrCloneOne(hlbl, alTail(hit), clMap, onlyBor, cregs, lCl, pfx) }()
		if (cir == nil) {
			return nil
		} else {
			return xaFfiCstrCloneAll(
				alTail(order),
				idx,
				clMap,
				onlyBor,
				rootLbl,
				rootCregs,
				cSym,
				alWrap((k + 1)),
				alCons(cir, acc),
			)
		}
	}
}

// Emit inline page-safe 0..32B SSE2 strnlen fast path (3 aligned 16B loads cover 0..32B at any alignment), else call.
// local
func xaFfiCstrEmitLenFast(lLen0 any, lLen1 any, lLens any, lDn any, acc any) any {
	return xaRevPrepend(
		[]any{
			[]any{1, 0, 7},
			[]any{31, 0, -16},
			[]any{1, 1, 7},
			[]any{31, 1, 15},
			[]any{168, 0, 0},
			[]any{81, 1, 0, 0},
			[]any{82, 1, 0},
			[]any{84, 11, 1},
			[]any{58, 11},
			[]any{28, 11, 11},
			[]any{5, "ne", lLen0},
			[]any{81, 1, 0, 16},
			[]any{82, 1, 0},
			[]any{84, 2, 1},
			[]any{28, 2, 2},
			[]any{5, "ne", lLen1},
			[]any{81, 1, 0, 32},
			[]any{82, 1, 0},
			[]any{84, 2, 1},
			[]any{28, 2, 2},
			[]any{5, "e", lLens},
			[]any{189, 0, 2},
			[]any{11, 0, 32},
			[]any{24, 0, 1},
			[]any{0, lDn},
			[]any{142, 4, 0, -1},
			[]any{3, 4, 8, 0},
		},
		acc,
	)
}

// Emit cold inline-strnlen tails (`l-len0` for chunk 0, `l-len1` for chunk 1, `l-lens` calling `rt_lib_cstr_len`).
// local
func xaFfiCstrEmitLenTails(lLen0 any, lLen1 any, lLens any, lDn any, lBail any, acc any) any {
	return xaRevPrepend(
		[]any{
			[]any{0, lLen0},
			[]any{189, 0, 11},
			[]any{7, lDn},
			[]any{0, lLen1},
			[]any{189, 0, 2},
			[]any{11, 0, 16},
			[]any{24, 0, 1},
			[]any{7, lDn},
			[]any{0, lLens},
			[]any{9, "rt_lib_cstr_len"},
			[]any{28, 0, 0},
			[]any{5, "s", lBail},
			[]any{7, lDn},
		},
		acc,
	)
}

// Assemble the zero-copy `c-str`/`c-bytes`/shallow Tier-0 leaf-entry trampoline ahead of `slow0`, placing `xa_cz_*` FDEs after `slow0`.
// local
func xaFfiCstrEmitTramp(cSym any, flbl any, params any, retTy any, tcR15P any, onErr any, lCl0 any, clones any) any {
	lSlow := alCat(".Ltramp_slow_", cSym)
	lBail := alCat(".Lcz_bail_", cSym)
	slow0 := xaBeX64EmitExportCTrampSysvV2Opt(cSym, flbl, params, retTy, tcR15P, onErr, true)
	ng := xaFfiCstrCntGprs(params, 0)
	nc := xaFfiCstrCntCstr(params, 0)
	oneCstr := xaFfiCstrOneCstrP(params)
	w := xaFfiCstrFrameSize(ng, nc, oneCstr)
	doff0 := func() any { if alTruthy(oneCstr) { return 0 }; return alWrap((ng * 8)) }()
	lLen0 := alCat(".Lcz_l0_", cSym)
	lLen1 := alCat(".Lcz_l1_", cSym)
	lLens := alCat(".Lcz_ls_", cSym)
	lDn := alCat(".Lcz_ld_", cSym)
	g0 := xaRevPrepend(
		[]any{
			[]any{0, cSym},
			[]any{16, 11, "rt_lib_init_state"},
			[]any{33, 11, 1},
			[]any{16, 10, "rt_lib_err_active"},
			[]any{25, 11, 10},
			[]any{16, 10, "rt_lib_init_errbuf"},
			[]any{25, 11, 10},
		},
		nil,
	)
	g1 := xaFfiCstrArgChks(params, 0, lSlow, cSym, alCons([]any{5, "ne", lSlow}, g0))
	g1b := xaFfiCstrSaveArgs(ng, oneCstr, 0, alCons([]any{12, 4, w}, g1))
	g1c := func() any {
		if alTruthy(oneCstr) {
			return xaFfiCstrEmitLenFast(lLen0, lLen1, lLens, lDn, g1b)
		} else if (nc > 0) {
			return xaFfiCstrEmitDescs(params, 0, ng, nil, doff0, lBail, true, g1b)
		} else {
			return g1b
		}
	}()
	g2a := func() any {
		__th_1 := g1c
		__th_2 := xaFfiCstrLoadArgs(params, 0, 0, doff0, __th_1)
		__th_3 := alCons([]any{9, lCl0}, __th_2)
		__th_4 := alCons([]any{10, 0, 15}, __th_3)
		__th_5 := alCons([]any{5, "e", lBail}, __th_4)
		__th_6 := xaFfiCstrRetConv(retTy, lBail, __th_5)
		__th_7 := alCons([]any{11, 4, w}, __th_6)
		return alCons([]any{21}, __th_7)
	}()
	g2b := func() any { if alTruthy(oneCstr) { return xaFfiCstrEmitLenTails(lLen0, lLen1, lLens, lDn, lBail, g2a) }; return g2a }()
	g2 := func() any {
		__th_1 := alCons([]any{0, lBail}, g2b)
		__th_2 := xaFfiCstrRestoreArgs(ng, oneCstr, 0, __th_1)
		__th_3 := alCons([]any{11, 4, w}, __th_2)
		return alCons([]any{7, lSlow}, __th_3)
	}()
	if alEqual(alHead(slow0), []any{0, cSym}) {
		return xaRevPrepend(g2, xaAppendFast(alCons([]any{0, lSlow}, alTail(slow0)), clones))
	} else {
		panic(alCat("xa-ffi-cstr-emit-tramp: general trampoline must start at its C symbol: ", cSym))
	}
}

// Dispatch x86-64 `--lib` leaf trampoline: scalar/f64 leaf first, falling back to zero-copy borrowed `c-str`/`c-bytes`/shallow Tier-0 leaf.
func xaFfiCstrLeafOrScalar(d any, flbl any, fnLblMap any, idx any, td any) any {
	s := xaBeX64LeafTrampTry(d, flbl, idx, td)
	if (!(s == nil)) {
		return s
	} else {
		return xaFfiCstrLeafTrampTry(d, flbl, fnLblMap, idx, td)
	}
}

// Try to build a TC-free zero-copy borrowed `c-str`/`c-bytes` or shallow non-allocating Tier-0 leaf trampoline for export `d`, returning MIR or nil when declined.
func xaFfiCstrLeafTrampTry(d any, flbl any, fnLblMap any, idx any, td any) any {
	params := xaFfiExpParams(d)
	retTy := alStr(xaFfiExpRet(d))
	cSym := xaFfiExpCSym(d)
	tcR15P := alAnd((!(td == nil)), func() any { return xaTgtTcR15P(td) })
	hit := alGet(idx, flbl)
	if (!(alTruthy(xaFfiCstrLeafTargetP(td)) &&
		pairp(hit) &&
		alTruthy(xaFfiCstrSigOkP(params, retTy, 0, nil)) &&
		alEqual(stringDowncase(alStr(xaAirFnName(alHead(hit)))), stringDowncase(alStr(xaFfiExpAlienFn(d)))))) {
		return nil
	} else {
		ar := xaFfiCstrAirClosureOk(flbl, params, retTy, fnLblMap, idx)
		if (ar == nil) {
			return nil
		} else {
			order := nth(0, ar)
			hasBor := (xaFfiCstrCntCstr(params, 0) > 0)
			onlyBor := func() any {
				if (!alTruthy(hasBor)) {
					return alSym("raw")
				} else if (!(alTruthy(nth(1, ar)))) {
					return true
				} else {
					return nil
				}
			}()
			rcalled := nth(2, ar)
			clMap := xaFfiCstrClMap(order, cSym, 0, map[any]any{})
			cregs := func() any { if (alTruthy(rcalled) || (!alTruthy(hasBor))) { return nil }; return xaFfiCstrCstrRegs(params, 0, nil) }()
			clones := xaFfiCstrCloneAll(order, idx, clMap, onlyBor, flbl, cregs, cSym, 0, nil)
			if (clones == nil) {
				return nil
			} else {
				return xaFfiCstrEmitTramp(
					cSym,
					flbl,
					params,
					retTy,
					tcR15P,
					xaFfiExpOnError(d),
					alGet(clMap, flbl),
					clones,
				)
			}
		}
	}
}

