// [Alien pure view (go) | 27 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Tail-recursively reverse-prepend elements of rxs onto acc.
// local
func xaAcrRtRevPrepend(rxs any, acc any) any {
	if (rxs == nil) {
		return acc
	} else {
		return xaAcrRtRevPrepend(alTail(rxs), alCons(alHead(rxs), acc))
	}
}

// Tail-recursively fold a list of form groups into a single reversed accumulator.
// local
func xaAcrRtConcatRev(groups any, acc any) any {
	if (groups == nil) {
		return acc
	} else {
		return xaAcrRtConcatRev(alTail(groups), xaAcrRtRevPrepend(alHead(groups), acc))
	}
}

// Flatten a list of Alien-S v2 form groups preserving declaration order.
// local
func xaAcrRtConcat(groups any) any {
	return reverse(xaAcrRtConcatRev(groups, nil))
}

// Emit forward normalized x86-64 .data IR for ACR scheduler globals, spinlocks,
// configuration variables, and the 7 first-class ACR actor builtin closures.
func xaAcrRtDataIr() any {
	return reverse(
		func() any {
			__th_1 := xaAsm(
				nil,
				align8(),
				label("acr_inited"),
				quadData(0),
				label("acr_sched_lock"),
				quadData(0),
				label("acr_nworkers"),
				quadData(0),
				label("acr_slice_budget"),
				quadData(2000),
				label("acr_stack_bytes"),
				quadData(262144),
				label("acr_max_frame"),
				quadData(0),
				label("acr_guard_bytes"),
				quadData(36864),
				label("acr_max_live"),
				quadData(100000),
				label("acr_max_mbox"),
				quadData(1000000),
				label("acr_workers_ptr"),
				quadData(0),
				label("acr_tbl_lock"),
				quadData(0),
				label("acr_tbl_ptr"),
				quadData(0),
				label("acr_desc_lock"),
				quadData(0),
				label("acr_desc_ptr"),
				quadData(0),
				label("acr_desc_end"),
				quadData(0),
				label("acr_desc_free"),
				quadData(0),
				label("acr_rr_seed"),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				label("acr_main_lock"),
				quadData(0),
				label("acr_main_act"),
				quadData(0),
				label("acr_use_fsgsbase"),
				quadData(0),
				label("acr_tc_pgsz"),
				quadData(0),
				label("acr_pool_cap"),
				quadData(64),
				label("acr_steal_enabled"),
				quadData(1),
				label("acr_slab_enabled"),
				quadData(1),
				label("acr_nursery_bytes"),
				quadData(16384),
				label("acr_slab_free"),
				quadData(0),
				label("acr_slab_lock"),
				quadData(0),
				label("acr_slab_cur"),
				quadData(0),
				label("acr_slab_end"),
				quadData(0),
				label("acr_sarg_lock"),
				quadData(0),
				label("acr_sarg_free"),
				quadData(0),
				label("acr_sarg_ptr"),
				quadData(0),
				label("acr_sarg_end"),
				quadData(0),
				label("acr_desc_batches"),
				quadData(0),
				label("acr_sarg_batches"),
				quadData(0),
				label("acr_slab_batches"),
				quadData(0),
				label("acr_tcp_lock"),
				quadData(0),
				label("acr_tcp_free"),
				quadData(0),
				label("acr_tcp_cur"),
				quadData(0),
				label("acr_tcp_end"),
				quadData(0),
				label("acr_tcp_batches"),
				quadData(0),
				label("acr_tc_cache"),
				quadData(1024),
				label("acr_cblk_lock"),
				quadData(0),
				label("acr_cblk_ptr"),
				quadData(0),
				label("acr_cblk_end"),
				quadData(0),
				label("acr_cblk_free"),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				label("acr_cblk_batches"),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				label("acr_sim_seed"),
				quadData(0),
				label("acr_sim_rng"),
				quadData(0),
				label("acr_sim_started"),
				quadData(0),
				label("acr_sim_tc_oom"),
				quadData(0),
				label("acr_rmon_lock"),
				quadData(0),
				label("acr_rmon_head"),
				quadData(0),
				label("acr_rmon_next_ref"),
				quadData(1),
				label("acr_rmon_fl_lock"),
				quadData(0),
				label("acr_rmon_fl_head"),
				quadData(0),
				label("acr_rwatch_lock"),
				quadData(0),
				label("acr_rwatch_head"),
				quadData(0),
				label("acr_rwatch_cnt"),
				quadData(0),
				label("acr_rwatch_fl_lock"),
				quadData(0),
				label("acr_rwatch_fl_head"),
				quadData(0),
				label("acr_conn_fl_lock"),
				quadData(0),
				label("acr_conn_fl_head"),
				quadData(0),
				label("acr_sym_ok"),
				quadData(0),
				label("acr_sym_down"),
				quadData(0),
				label("acr_sym_normal"),
				quadData(0),
				label("acr_sym_error"),
				quadData(0),
				label("acr_mv_pin_budget"),
				quadData(4096),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				label("acr_tc_attached"),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				label("acr_live_actors"),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				label("acr_slab_cold_pages"),
				quadData(0),
				label("acr_slab_warm_count"),
				quadData(0),
				label("acr_reactor_wshards"),
				quadData(0),
				label("acr_reactor_nwshards"),
				quadData(0),
				label("acr_idle_sleepers"),
				quadData(0),
				label("acr_idle_nappers"),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
				quadData(0),
			)
			__th_2 := xaRtDataBclo("acr_apply_list_clo", "rt_acr_apply_list_entry", 0, __th_1)
			__th_3 := xaRtDataBclo("rt_acr_clo_self", "rt_acr_self", 0, __th_2)
			__th_4 := xaRtDataBclo("rt_acr_clo_spawn", "rt_acr_spawn", 2, __th_3)
			__th_5 := xaRtDataBclo("rt_acr_clo_send", "rt_acr_send", 2, __th_4)
			__th_6 := xaRtDataBclo("rt_acr_clo_recv", "rt_acr_recv", 0, __th_5)
			__th_7 := xaRtDataBclo("rt_acr_clo_recv_timeout", "rt_acr_recv_timeout", 1, __th_6)
			__th_8 := xaRtDataBclo("rt_acr_clo_recv_mbox_raw", "rt_acr_recv_mbox_raw", 1, __th_7)
			return xaRtDataBclo("rt_acr_clo_monitor", "rt_acr_monitor", 1, __th_8)
		}(),
	)
}

// Return the exact list of static .data labels defined by xa-acr-rt-data-ir.
func xaAcrRtDataLabels() any {
	return []any{
		"acr_inited",
		"acr_sched_lock",
		"acr_nworkers",
		"acr_slice_budget",
		"acr_stack_bytes",
		"acr_max_frame",
		"acr_guard_bytes",
		"acr_max_live",
		"acr_max_mbox",
		"acr_workers_ptr",
		"acr_tbl_lock",
		"acr_tbl_ptr",
		"acr_desc_lock",
		"acr_desc_ptr",
		"acr_desc_end",
		"acr_desc_free",
		"acr_live_actors",
		"acr_rr_seed",
		"acr_main_lock",
		"acr_main_act",
		"acr_use_fsgsbase",
		"acr_tc_pgsz",
		"acr_pool_cap",
		"acr_steal_enabled",
		"acr_slab_enabled",
		"acr_nursery_bytes",
		"acr_slab_free",
		"acr_slab_lock",
		"acr_slab_cur",
		"acr_slab_end",
		"acr_slab_cold_pages",
		"acr_slab_warm_count",
		"acr_reactor_wshards",
		"acr_reactor_nwshards",
		"acr_sarg_lock",
		"acr_sarg_free",
		"acr_sarg_ptr",
		"acr_sarg_end",
		"acr_desc_batches",
		"acr_sarg_batches",
		"acr_slab_batches",
		"acr_tcp_lock",
		"acr_tcp_free",
		"acr_tcp_cur",
		"acr_tcp_end",
		"acr_tcp_batches",
		"acr_tc_attached",
		"acr_tc_cache",
		"acr_cblk_lock",
		"acr_cblk_ptr",
		"acr_cblk_end",
		"acr_cblk_free",
		"acr_cblk_batches",
		"acr_sim_seed",
		"acr_sim_rng",
		"acr_sim_started",
		"acr_sim_tc_oom",
		"acr_idle_sleepers",
		"acr_idle_nappers",
		"acr_rmon_lock",
		"acr_rmon_head",
		"acr_rmon_next_ref",
		"acr_rmon_fl_lock",
		"acr_rmon_fl_head",
		"acr_rwatch_lock",
		"acr_rwatch_head",
		"acr_rwatch_cnt",
		"acr_rwatch_fl_lock",
		"acr_rwatch_fl_head",
		"acr_conn_fl_lock",
		"acr_conn_fl_head",
		"acr_sym_ok",
		"acr_sym_down",
		"acr_sym_normal",
		"acr_sym_error",
		"acr_mv_pin_budget",
		"acr_apply_list_clo",
		"rt_acr_clo_self",
		"rt_acr_clo_spawn",
		"rt_acr_clo_send",
		"rt_acr_clo_recv",
		"rt_acr_clo_recv_timeout",
		"rt_acr_clo_recv_mbox_raw",
		"rt_acr_clo_monitor",
	}
}

// Return the exact quad-label relocation targets referenced by xa-acr-rt-data-ir.
func xaAcrRtRelocTargets() any {
	return []any{
		"rt_acr_self",
		"rt_acr_spawn",
		"rt_acr_send",
		"rt_acr_recv",
		"rt_acr_recv_timeout",
		"rt_acr_recv_mbox_raw",
		"rt_acr_monitor",
		"rt_acr_apply_list_entry",
	}
}

// Subtract one reduction directly in GS-relative memory without clobbering a register.
// local
func xaAcrX64DecrementReds(acc any) any {
	return xaOp1(
		"ascii",
		bytesConcat([]any{bytesU32(746801253), bytesByte(37), bytesU32(122880), bytesByte(1)}),
		acc,
	)
}

// Emit the three-instruction poll, preserving the signed <= 0 slow-path check.
func xaAcrX64PollIr() any {
	return reverse(xaAsm(nil, label("rt_acr_poll"), xaAcrX64DecrementReds, jcc("le", "rt_acr_poll_slow"), ret()))
}

// Subtract one reduction from the r15-pinned TC (tc-r15 x86-64 Android) without touching %gs or a register.
// local
func xaAcrX64DecrementRedsR15(acc any) any {
	return xaOp1(
		"ascii",
		bytesConcat([]any{bytesByte(73), bytesByte(131), bytesByte(175), bytesU32(122880), bytesByte(1)}),
		acc,
	)
}

// Emit the tc-r15 poll fast path (x86-64 Android), with the same signed <= 0 slow-path check.
// local
func xaAcrX64PollIrR15() any {
	return reverse(xaAsm(nil, label("rt_acr_poll"), xaAcrX64DecrementRedsR15, jcc("le", "rt_acr_poll_slow"), ret()))
}

// Drop a lookup/owner reference; only the last reference takes the freelist lock.
// local
func xaAcrX64DescReleaseIr() any {
	return reverse(
		xaAsm(
			nil,
			label("rt_acr_desc_release"),
			movRi(0, -1),
			lockXaddMr(7, 208, 0),
			cmpRi(0, 1),
			jcc("e", "rt_acr_desc_recycle"),
			ret(),
		),
	)
}

// Raw Linux mremap (x86-64 syscall 25; the SysV 4th argument moves from rcx to r10) for the page-table moves of
// linear packed-vector sends (rt_acr_mv_detach / rt_acr_mv_adopt), and madvise (28) for their copy fallback.
// local
func xaAcrX64MremapIr() any {
	return reverse(
		xaAsm(
			nil,
			label("rt_acr_sys_mremap"),
			movRr(10, 1),
			movRi(0, 25),
			syscall(),
			ret(),
			label("rt_acr_madvise"),
			movRi(0, 28),
			syscall(),
			ret(),
		),
	)
}

// Prepend n qword stores of rax ([rdi+off], [rdi+off+8], ...) onto the reverse x86-64 IR accumulator acc.
// local
func xaAcrX64ZeroQwords(off any, n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaAcrX64ZeroQwords(alWrap((off + 8)), alWrap((n - 1)), xaOp3("mov-mr", 7, off, 0, acc))
	}
}

// Clear a retired descriptor (32 qwords) or the five control/root regions of an off-stack TC (as xa-acr-a64-clear-ir
// does) with straight-line stores of a zeroed rax, clobbering only rax: short rep stosq runs pay microcode startup.
// local
func xaAcrX64ClearIr() any {
	return reverse(
		xaAsm(
			nil,
			label("rt_acr_clear_desc"),
			xorRr(0, 0),
			xaAcrX64ZeroQwords(0, 32),
			ret(),
			label("rt_acr_clear_tc"),
			xorRr(0, 0),
			xaAcrX64ZeroQwords(0, 64),
			xaAcrX64ZeroQwords(63392, 4),
			xaAcrX64ZeroQwords(65472, 8),
			xaAcrX64ZeroQwords(69632, 21),
			xaAcrX64ZeroQwords(122880, 16),
			ret(),
		),
	)
}

// Combine the context switch, scheduler fast paths, and the off-stack reset helper.
func xaAcrRtAsmIr() any {
	return xaAcrRtConcat(
		[]any{
			xaAcrX64SwitchIr(),
			xaAcrX64TrampolineIr(),
			xaAcrX64InitFrameIr(),
			xaAcrX64PollIr(),
			xaAcrX64DescReleaseIr(),
			xaAcrX64ClearIr(),
			xaAcrX64MremapIr(),
		},
	)
}

// Combine the tc-r15 (x86-64 Android) context switch and poll with the shared x86-64 ACR stubs: zero %gs access,
// FSGSBASE or arch_prctl.
func xaAcrRtAsmIrR15() any {
	return xaAcrRtConcat(
		[]any{
			xaAcrX64SwitchIrR15(),
			xaAcrX64TrampolineIr(),
			xaAcrX64InitFrameIr(),
			xaAcrX64PollIrR15(),
			xaAcrX64DescReleaseIr(),
			xaAcrX64ClearIr(),
			xaAcrX64MremapIr(),
		},
	)
}

// Declare handwritten ASM root signatures checked by xa-acr-check-asm-calls.
func xaAcrRtAsmRoots() any {
	return []any{
		[]any{"rt_acr_ctx_switch", []any{"i64", "i64", "i64"}, nil},
		[]any{"rt_acr_ctx_init_frame", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_poll", nil, nil},
		[]any{"rt_acr_desc_release", []any{"i64"}, nil},
		[]any{"rt_acr_clear_tc", []any{"i64"}, nil},
		[]any{"rt_acr_clear_desc", []any{"i64"}, nil},
		[]any{"rt_acr_sys_mremap", []any{"i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_madvise", []any{"i64", "i64", "i64"}, []any{"i64"}},
	}
}

// Return any stock runtime routines referenced directly from handwritten ASM IR.
func xaAcrRtStockAsmRefs() any {
	return nil
}

// Return static AIR (data ...) forms for ACR env keys, symbols, and diagnostics.
// local
func xaAcrRtDataForms() any {
	return []any{
		[]any{alSym("data"), "acr_d_env_workers", "raw", "ALIEN_ACR_WORKERS="},
		[]any{alSym("data"), "acr_d_env_budget", "raw", "ALIEN_ACR_BUDGET="},
		[]any{alSym("data"), "acr_d_env_stack_kb", "raw", "ALIEN_ACR_STACK_KB="},
		[]any{alSym("data"), "acr_d_env_max_live", "raw", "ALIEN_ACR_MAX_LIVE="},
		[]any{alSym("data"), "acr_d_env_max_mbox", "raw", "ALIEN_ACR_MAX_MBOX="},
		[]any{alSym("data"), "acr_d_env_fsgsbase", "raw", "ALIEN_ACR_FSGSBASE="},
		[]any{alSym("data"), "acr_d_env_pool_cap", "raw", "ALIEN_ACR_POOL_CAP="},
		[]any{alSym("data"), "acr_d_env_work_steal", "raw", "ALIEN_ACR_WORK_STEAL="},
		[]any{alSym("data"), "acr_d_env_slab", "raw", "ALIEN_ACR_SLAB="},
		[]any{alSym("data"), "acr_d_env_guard_pages", "raw", "ALIEN_ACR_GUARD_PAGES="},
		[]any{alSym("data"), "acr_d_env_nursery_kb", "raw", "ALIEN_ACR_NURSERY_KB="},
		[]any{alSym("data"), "acr_d_env_sim_seed", "raw", "ALIEN_ACR_SIM_SEED="},
		[]any{alSym("data"), "acr_d_env_sim_tc_oom", "raw", "ALIEN_ACR_SIM_TC_OOM="},
		[]any{alSym("data"), "acr_d_env_tc_cache", "raw", "ALIEN_ACR_TC_CACHE="},
		[]any{alSym("data"), "acr_d_auxv_path", "raw", "/proc/self/auxv"},
		[]any{
			alSym("data"),
			"acr_d_down_normal",
			"raw",
			[]any{
				5,
				4,
				4,
				0,
				0,
				0,
				100,
				111,
				119,
				110,
				5,
				8,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				5,
				4,
				6,
				0,
				0,
				0,
				110,
				111,
				114,
				109,
				97,
				108,
			},
		},
		[]any{
			alSym("data"),
			"acr_d_down_error",
			"raw",
			[]any{
				5,
				4,
				4,
				0,
				0,
				0,
				100,
				111,
				119,
				110,
				5,
				8,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				0,
				5,
				4,
				5,
				0,
				0,
				0,
				101,
				114,
				114,
				111,
				114,
				0,
			},
		},
		[]any{alSym("data"), "acr_d_sym_ok", "string", "ok"},
		[]any{alSym("data"), "acr_d_sym_err", "string", "err"},
		[]any{alSym("data"), "acr_d_sym_down", "string", "down"},
		[]any{alSym("data"), "acr_d_sym_normal", "string", "normal"},
		[]any{alSym("data"), "acr_d_sym_error", "string", "error"},
		[]any{alSym("data"), "acr_d_sym_noproc", "string", "noproc"},
		[]any{alSym("data"), "acr_d_msg_not_pid", "string", "Expected pid\n"},
		[]any{alSym("data"), "acr_d_msg_sched_err", "string", "ACR scheduler initialization error\n"},
		[]any{alSym("data"), "acr_d_msg_spawn_err", "string", "ACR actor spawn error\n"},
		[]any{alSym("data"), "acr_d_msg_max_live", "string", "ACR max live actors limit exceeded\n"},
		[]any{alSym("data"), "acr_d_msg_cap_err", "string", "ACR actor capture copy error\n"},
		[]any{
			alSym("data"),
			"acr_d_msg_net_err",
			"string",
			"Remote actor send is not supported in ACR mode\n",
		},
		[]any{
			alSym("data"),
			"acr_d_msg_not_actor",
			"string",
			"Actor operation called from non-actor native thread\n",
		},
		[]any{alSym("data"), "acr_d_msg_id_ovf", "string", "ACR local actor ID space exhausted\n"},
		[]any{alSym("data"), "acr_d_msg_mbox_full", "string", "ACR actor mailbox capacity exceeded\n"},
		[]any{
			alSym("data"),
			"acr_d_msg_mv_timeout",
			"string",
			"recv-i64-vec/recv-f64-vec: timed out waiting for a packed vector\n",
		},
		[]any{
			alSym("data"),
			"acr_d_msg_mv_kind",
			"string",
			"recv-i64-vec/recv-f64-vec: message is not the expected packed vector\n",
		},
		[]any{
			alSym("data"),
			"acr_d_msg_mv_remap",
			"string",
			"ACR linear send: heap pages could not be restored after a failed remap",
		},
		[]any{alSym("data"), "acr_d_err_pfx", "string", "Error: "},
		[]any{alSym("data"), "acr_d_nl", "string", "\n"},
	}
}

// Return Alien-S v2 routines for env config parsing, the refcounted descriptor pool,
// 65536-bucket actor hash table, runqueue helpers, and lazy main actor setup.
// local
func xaAcrRtCoreRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_parse_env_u64",
			[]any{
				[]any{alSym("key_ptr"), alSym("i64")},
				[]any{alSym("key_len"), alSym("i64")},
				[]any{alSym("def_val"), alSym("i64")},
				[]any{alSym("min_val"), alSym("i64")},
				[]any{alSym("max_val"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("vp"), alSym("i64")}, []any{alSym("vl"), alSym("i64")}},
				[]any{alSym("call"), "rt_w2p_env_get", alSym("key_ptr"), alSym("key_len")},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("vp"), 0}, []any{alSym("<="), alSym("vl"), 0}},
					[]any{alSym("ret"), alSym("def_val")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("acc"), alSym("i64"), 0}, []any{alSym("i"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("vl")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("c"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("vp")}, alSym("i")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<"), alSym("c"), 48}, []any{alSym(">"), alSym("c"), 57}},
								[]any{alSym("ret"), alSym("def_val")},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("acc"), 900000000000000000},
								[]any{alSym("set!"), alSym("acc"), alSym("max_val")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("+"), []any{alSym("*"), alSym("acc"), 10}, []any{alSym("-"), alSym("c"), 48}},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("acc"), alSym("max_val")},
										[]any{alSym("set!"), alSym("acc"), alSym("max_val")},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("acc"), alSym("min_val")},
						[]any{alSym("ret"), alSym("min_val")},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("acc"), alSym("max_val")},
						[]any{alSym("ret"), alSym("max_val")},
					},
					[]any{alSym("ret"), alSym("acc")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_parse_sim_seed",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("vp"), alSym("i64")}, []any{alSym("vl"), alSym("i64")}},
				[]any{
					alSym("call"),
					"rt_w2p_env_get",
					[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_sim_seed"}},
					19,
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("vp"), 0}, []any{alSym("<="), alSym("vl"), 0}},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("acc"), alSym("i64"), 0}, []any{alSym("i"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("vl")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("c"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("vp")}, alSym("i")},
									},
								},
								[]any{alSym("digit"), alSym("i64"), []any{alSym("-"), alSym("c"), 48}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<"), alSym("c"), 48}, []any{alSym(">"), alSym("c"), 57}},
								[]any{alSym("ret"), 0},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("u>"),
									alSym("acc"),
									[]any{alSym("udiv"), []any{alSym("-"), -1, alSym("digit")}, 10},
								},
								[]any{alSym("ret"), 0},
							},
							[]any{
								alSym("set!"),
								alSym("acc"),
								[]any{alSym("+"), []any{alSym("*"), alSym("acc"), 10}, alSym("digit")},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret"), alSym("acc")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_sim_rand",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("rp"), alSym("i64"), []any{alSym("sym-addr"), "acr_sim_rng"}},
					[]any{
						alSym("x0"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rp")}, 0},
					},
					[]any{
						alSym("x1"),
						alSym("i64"),
						[]any{alSym("xor"), alSym("x0"), []any{alSym("shr"), alSym("x0"), 12}},
					},
					[]any{
						alSym("x2"),
						alSym("i64"),
						[]any{alSym("xor"), alSym("x1"), []any{alSym("shl"), alSym("x1"), 25}},
					},
					[]any{
						alSym("x3"),
						alSym("i64"),
						[]any{alSym("xor"), alSym("x2"), []any{alSym("shr"), alSym("x2"), 27}},
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rp")}, 0, alSym("x3")},
				[]any{alSym("ret"), []any{alSym("*"), alSym("x3"), 2685821657736338717}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_scrub_qwords",
			[]any{[]any{alSym("p"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("i"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, alSym("i"), 8, 0},
							0,
						},
						[]any{alSym("storex"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, alSym("i"), 8, 0, 0},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_scrub_tc",
			[]any{[]any{alSym("tc"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("call-void"), "rt_acr_scrub_qwords", alSym("tc"), 64},
			[]any{alSym("call-void"), "rt_acr_scrub_qwords", []any{alSym("+"), alSym("tc"), 63392}, 4},
			[]any{alSym("call-void"), "rt_acr_scrub_qwords", []any{alSym("+"), alSym("tc"), 65472}, 8},
			[]any{alSym("call-void"), "rt_acr_scrub_qwords", []any{alSym("+"), alSym("tc"), 69632}, 21},
			[]any{alSym("call-void"), "rt_acr_scrub_qwords", []any{alSym("+"), alSym("tc"), 122880}, 16},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tc_ffi_release",
			[]any{[]any{alSym("tc"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("cur"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 70064}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("cur"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 70064}},
							0,
							0,
						},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("cur"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("nxt"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
									[]any{
										alSym("sz"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("sz"), 0},
									[]any{alSym("sys-void"), alSym("munmap"), alSym("cur"), alSym("sz")},
								},
								[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
							},
						},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 70080}},
						0,
					},
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 70080}},
					0,
					0,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_slab_cold_push_locked",
			[]any{[]any{alSym("stk"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("cp"), alSym("i64"), []any{alSym("sym-addr"), "acr_slab_cold_pages"}},
					[]any{
						alSym("pg"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cp")}, 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("pg"), 0},
						[]any{
							alSym(">="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pg")}, 8},
							510,
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("np"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 4096, 3, 34, -1, 0}}},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("np"), 0}, []any{alSym("u>"), alSym("np"), -4096}},
							[]any{alSym("ret")},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("np")}, 0, alSym("pg")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("np")}, 8, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cp")}, 0, alSym("np")},
						[]any{alSym("set!"), alSym("pg"), alSym("np")},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("cnt"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pg")}, 8},
						},
					},
					[]any{
						alSym("storex"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("pg")},
						alSym("cnt"),
						8,
						16,
						alSym("stk"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("pg")},
						8,
						[]any{alSym("+"), alSym("cnt"), 1},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_slab_cold_pop_locked",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("cp"), alSym("i64"), []any{alSym("sym-addr"), "acr_slab_cold_pages"}},
					[]any{
						alSym("pg"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cp")}, 0},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("pg"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("cnt"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pg")}, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("cnt"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("cp")},
								0,
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pg")}, 0},
							},
							[]any{alSym("sys-void"), alSym("munmap"), alSym("pg"), 4096},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ni"), alSym("i64"), []any{alSym("-"), alSym("cnt"), 1}},
							[]any{
								alSym("stk"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pg")}, alSym("ni"), 8, 16},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("ni"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("cp")},
									0,
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pg")}, 0},
								},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("pg"), 4096},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pg")}, 8, alSym("ni")},
						},
						[]any{alSym("ret"), alSym("stk")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_alloc_actor_region",
			nil,
			alSym("->"),
			[]any{alSym("i64"), alSym("i64"), alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("ssz"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_stack_bytes"}},
							0,
						},
					},
					[]any{
						alSym("nsz"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nursery_bytes"}},
							0,
						},
					},
					[]any{
						alSym("slab"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_enabled"}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("slab"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("slot_sz"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{
										alSym("+"),
										alSym("ssz"),
										[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 147456, 135168},
									},
									alSym("nsz"),
								},
							},
							[]any{
								alSym("m"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("mmap"), 0, alSym("slot_sz"), 3, 34, -1, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
							[]any{alSym("ret"), 0, 0, 0, 0},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("<"),
								[]any{
									alSym("sys"),
									alSym("mprotect"),
									alSym("m"),
									[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 4096},
									0,
								},
								0,
							},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("munmap"), alSym("m"), alSym("slot_sz")},
								[]any{alSym("ret"), 0, 0, 0, 0},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("tc"), alSym("i64"), []any{alSym("+"), alSym("m"), alSym("ssz")}},
								[]any{alSym("ns"), alSym("i64"), []any{alSym("+"), alSym("tc"), 123008}},
							},
							[]any{
								alSym("ret"),
								alSym("m"),
								alSym("tc"),
								alSym("ns"),
								[]any{alSym("+"), alSym("ns"), alSym("nsz")},
							},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("slot_sz"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{alSym("+"), alSym("ssz"), alSym("nsz")},
								[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 12288},
							},
						},
						[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_slab_lock"}},
						[]any{alSym("fp"), alSym("i64"), []any{alSym("sym-addr"), "acr_slab_free"}},
						[]any{alSym("stk"), alSym("i64"), 0},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("mslot"), alSym("i64"), []any{alSym("call"), "rt_acr_mag_slot", 124064}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("mslot"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("b"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_acr_mag_pop",
											alSym("mslot"),
											112,
											120,
											alSym("lk"),
											[]any{alSym("sym-addr"), "acr_slab_batches"},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("b"), 0},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("ns"), alSym("i64"), []any{alSym("+"), alSym("b"), 896}}},
										[]any{
											alSym("ret"),
											[]any{alSym("-"), []any{alSym("-"), alSym("b"), alSym("ssz")}, 2560},
											0,
											alSym("ns"),
											[]any{alSym("+"), alSym("ns"), alSym("nsz")},
										},
									},
								},
							},
						},
					},
					[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("b"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_acr_glob_pop",
									alSym("fp"),
									[]any{alSym("sym-addr"), "acr_slab_batches"},
									112,
									120,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("b"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_acr_slab_warm_add_locked", -1},
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("ns"), alSym("i64"), []any{alSym("+"), alSym("b"), 896}}},
									[]any{
										alSym("ret"),
										[]any{alSym("-"), []any{alSym("-"), alSym("b"), alSym("ssz")}, 2560},
										0,
										alSym("ns"),
										[]any{alSym("+"), alSym("ns"), alSym("nsz")},
									},
								},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("cstk"), alSym("i64"), []any{alSym("call"), "rt_acr_slab_cold_pop_locked"}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("cstk"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("ns"),
											alSym("i64"),
											[]any{alSym("+"), []any{alSym("+"), alSym("cstk"), alSym("ssz")}, 3456},
										},
									},
									[]any{alSym("ret"), alSym("cstk"), 0, alSym("ns"), []any{alSym("+"), alSym("ns"), alSym("nsz")}},
								},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cur"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_cur"}},
									0,
								},
							},
							[]any{
								alSym("end"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_end"}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("cur"), 0},
								[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), alSym("slot_sz")}, alSym("end")},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("chunk_sz"), alSym("i64"), []any{alSym("*"), alSym("slot_sz"), 256}},
									[]any{
										alSym("m"),
										alSym("i64"),
										[]any{alSym("sys"), alSym("mmap"), 0, alSym("chunk_sz"), 3, 34, -1, 0},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
										[]any{alSym("ret"), 0, 0, 0, 0},
									},
								},
								[]any{alSym("set!"), alSym("cur"), alSym("m")},
								[]any{alSym("set!"), alSym("end"), []any{alSym("+"), alSym("m"), alSym("chunk_sz")}},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_end"}},
									0,
									alSym("end"),
								},
							},
						},
						[]any{alSym("set!"), alSym("stk"), alSym("cur")},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_cur"}},
							0,
							[]any{alSym("+"), alSym("cur"), alSym("slot_sz")},
						},
					},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ns"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("+"), alSym("stk"), alSym("ssz")}, 3456},
							},
						},
						[]any{alSym("ret"), alSym("stk"), 0, alSym("ns"), []any{alSym("+"), alSym("ns"), alSym("nsz")}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_free_actor_region",
			[]any{
				[]any{alSym("stk"), alSym("i64")},
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("rb"), alSym("i64")},
				[]any{alSym("ssz"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("stk"), 0}, []any{alSym("<="), alSym("ssz"), 0}},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("nsz"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nursery_bytes"}},
							0,
						},
					},
					[]any{
						alSym("slab"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_enabled"}},
							0,
						},
					},
					[]any{
						alSym("b"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("+"), alSym("stk"), alSym("ssz")}, 2560},
					},
					[]any{
						alSym("cns"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("slab"), 0},
							[]any{alSym("+"), alSym("tc"), 123008},
							[]any{alSym("+"), alSym("b"), 896},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("ns"), 0},
						[]any{alSym("!="), alSym("ns"), alSym("cns")},
					},
					[]any{alSym("sys-void"), alSym("munmap"), alSym("ns"), alSym("nsz")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("rb"), 0},
						[]any{alSym("!="), alSym("rb"), []any{alSym("+"), alSym("cns"), alSym("nsz")}},
					},
					[]any{alSym("sys-void"), alSym("munmap"), alSym("rb"), 4096},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("slab"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_slab_lock"}},
							[]any{alSym("fp"), alSym("i64"), []any{alSym("sym-addr"), "acr_slab_free"}},
							[]any{alSym("mslot"), alSym("i64"), []any{alSym("call"), "rt_acr_mag_slot", 124064}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("mslot"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("call-void"),
									"rt_acr_mag_push",
									alSym("mslot"),
									alSym("b"),
									112,
									120,
									alSym("lk"),
									[]any{alSym("sym-addr"), "acr_slab_batches"},
								},
								[]any{alSym("ret")},
							},
						},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("b")},
							112,
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0, alSym("b")},
						[]any{alSym("call-void"), "rt_acr_slab_warm_add_locked", 1},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tc"), []any{alSym("+"), alSym("stk"), alSym("ssz")}},
					[]any{
						alSym("sys-void"),
						alSym("munmap"),
						alSym("stk"),
						[]any{
							alSym("+"),
							[]any{
								alSym("+"),
								alSym("ssz"),
								[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 147456, 135168},
							},
							alSym("nsz"),
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
						[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), alSym("ssz")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_slab_warm_add_locked",
			[]any{[]any{alSym("delta"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("p"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_warm_count"}},
					},
				},
				[]any{
					alSym("store-rel"),
					alSym("i64"),
					alSym("p"),
					0,
					[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("p"), 0}, alSym("delta")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_slab_detach_excess",
			[]any{
				[]any{alSym("gb"), alSym("i64")},
				[]any{alSym("fp"), alSym("i64")},
				[]any{alSym("keep"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("bp"), alSym("i64"), alSym("gb")},
					[]any{alSym("sp"), alSym("i64"), alSym("fp")},
					[]any{alSym("room"), alSym("i64"), alSym("keep")},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">="), alSym("room"), 32},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("b"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bp")}, 0},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("b"), 0}, []any{alSym("break")}},
						[]any{alSym("set!"), alSym("bp"), []any{alSym("+"), alSym("b"), 120}},
						[]any{alSym("set!"), alSym("room"), []any{alSym("-"), alSym("room"), 32}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("b"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bp")}, 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("b"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("bp")},
								0,
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("b")}, 120},
							},
							[]any{alSym("call-void"), "rt_acr_slab_warm_add_locked", -32},
							[]any{alSym("ret"), alSym("b")},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("room"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("s"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("s"), 0}, []any{alSym("ret"), 0}},
						[]any{alSym("set!"), alSym("sp"), []any{alSym("+"), alSym("s"), 112}},
						[]any{alSym("set!"), alSym("room"), []any{alSym("-"), alSym("room"), 1}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("s"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("s"), 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("last"), alSym("i64"), alSym("s")}, []any{alSym("k"), alSym("i64"), 1}},
							[]any{
								alSym("while"),
								[]any{
									alSym("and"),
									[]any{alSym("<"), alSym("k"), 32},
									[]any{
										alSym("!="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("last")}, 112},
										0,
									},
								},
								[]any{
									alSym("set!"),
									alSym("last"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("last")}, 112},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("sp")},
								0,
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("last")}, 112},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("last")}, 112, 0},
							[]any{alSym("call-void"), "rt_acr_slab_warm_add_locked", []any{alSym("-"), 0, alSym("k")}},
						},
					},
					[]any{alSym("ret"), alSym("s")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_slab_reclaim_yield",
			[]any{
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("wseq_s"), alSym("i64")},
				[]any{alSym("dl"), alSym("i64")},
				[]any{alSym("epfd"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 32},
					alSym("wseq_s"),
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("dl"), 0},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("now"), 0},
							[]any{alSym(">="), alSym("now"), alSym("dl")},
						},
						[]any{alSym("ret"), 1},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym(">="), alSym("epfd"), 0},
				[]any{
					alSym("if"),
					[]any{alSym(">"), []any{alSym("call"), "rt_w1s_ppoll_fd", alSym("epfd"), 1, 0}, 0},
					[]any{alSym("ret"), 1},
				},
			},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_acr_slab_reclaim_idle",
			[]any{
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("wseq_s"), alSym("i64")},
				[]any{alSym("dl"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_enabled"}},
						0,
					},
					0,
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("ssz"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_stack_bytes"}},
							0,
						},
					},
					[]any{
						alSym("nsz"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nursery_bytes"}},
							0,
						},
					},
					[]any{
						alSym("slot_sz"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("+"), alSym("ssz"), alSym("nsz")},
							[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 12288},
						},
					},
					[]any{
						alSym("pcap"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_pool_cap"}},
							0,
						},
					},
					[]any{
						alSym("keep"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("<="), alSym("pcap"), 16}, 0, 64},
					},
					[]any{alSym("warm"), alSym("i64"), []any{alSym("sym-addr"), "acr_slab_warm_count"}},
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_slab_lock"}},
					[]any{alSym("gb"), alSym("i64"), []any{alSym("sym-addr"), "acr_slab_batches"}},
					[]any{alSym("fp"), alSym("i64"), []any{alSym("sym-addr"), "acr_slab_free"}},
					[]any{alSym("sp_buf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 256}}},
					[]any{
						alSym("shs"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_wshards"}},
							0,
						},
					},
					[]any{
						alSym("wid"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72},
					},
					[]any{
						alSym("sh"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("shs"), 0},
								[]any{alSym(">="), alSym("wid"), 0},
								[]any{
									alSym("<"),
									alSym("wid"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_nwshards"}},
										0,
									},
								},
							},
							[]any{alSym("+"), alSym("shs"), []any{alSym("shl"), alSym("wid"), 7}},
							0,
						},
					},
					[]any{
						alSym("epfd"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("sh"), 0},
								[]any{
									alSym(">"),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 32},
									0,
								},
							},
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 8},
							-1,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<="), alSym("pcap"), 16},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("mslot"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48},
									124064,
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{
									alSym(">"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mslot")}, 8},
									alSym("pcap"),
								},
								[]any{
									alSym("=="),
									[]any{
										alSym("call"),
										"rt_acr_slab_reclaim_yield",
										alSym("w"),
										alSym("wseq_s"),
										alSym("dl"),
										alSym("epfd"),
									},
									0,
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("b"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mslot")}, 0},
									},
									[]any{
										alSym("nxt"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("b")}, 112},
									},
									[]any{
										alSym("s0"),
										alSym("i64"),
										[]any{alSym("-"), []any{alSym("-"), alSym("b"), alSym("ssz")}, 2560},
									},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mslot")}, 0, alSym("nxt")},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("mslot")},
									8,
									[]any{
										alSym("-"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mslot")}, 8},
										1,
									},
								},
								[]any{
									alSym("call-void"),
									"rt_acr_madvise_inward",
									alSym("s0"),
									[]any{alSym("+"), alSym("s0"), alSym("slot_sz")},
								},
								[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
								[]any{alSym("call-void"), "rt_acr_slab_cold_push_locked", alSym("s0")},
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
							},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{
							alSym(">"),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("warm")}, 0},
							alSym("keep"),
						},
						[]any{
							alSym("=="),
							[]any{
								alSym("call"),
								"rt_acr_slab_reclaim_yield",
								alSym("w"),
								alSym("wseq_s"),
								alSym("dl"),
								alSym("epfd"),
							},
							0,
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("batch"), alSym("i64"), 0}, []any{alSym("cnt"), alSym("i64"), 0}},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{
									alSym("=="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 32},
									alSym("wseq_s"),
								},
								[]any{
									alSym(">"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("warm")}, 0},
									alSym("keep"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("batch"),
								[]any{alSym("call"), "rt_acr_slab_detach_excess", alSym("gb"), alSym("fp"), alSym("keep")},
							},
						},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
						[]any{alSym("if"), []any{alSym("=="), alSym("batch"), 0}, []any{alSym("break")}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("cur"), alSym("i64"), alSym("batch")}},
							[]any{
								alSym("while"),
								[]any{alSym("!="), alSym("cur"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("nxt"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 112},
										},
										[]any{
											alSym("s0"),
											alSym("i64"),
											[]any{alSym("-"), []any{alSym("-"), alSym("cur"), alSym("ssz")}, 2560},
										},
									},
									[]any{
										alSym("call-void"),
										"rt_acr_madvise_inward",
										alSym("s0"),
										[]any{alSym("+"), alSym("s0"), alSym("slot_sz")},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("cnt"), 32},
										[]any{
											alSym("progn"),
											[]any{
												alSym("storex"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("sp_buf")},
												alSym("cnt"),
												8,
												0,
												alSym("s0"),
											},
											[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
											[]any{alSym("call-void"), "rt_acr_slab_cold_push_locked", alSym("s0")},
											[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
										},
									},
									[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("cnt"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("j"), alSym("i64"), 0}},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("j"), alSym("cnt")},
										[]any{
											alSym("call-void"),
											"rt_acr_slab_cold_push_locked",
											[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp_buf")}, alSym("j"), 8, 0},
										},
										[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
									},
								},
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("tlk"), alSym("i64"), []any{alSym("sym-addr"), "acr_tcp_lock"}},
						[]any{alSym("tgb"), alSym("i64"), []any{alSym("sym-addr"), "acr_tcp_batches"}},
						[]any{
							alSym("keep_b"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("<="), alSym("pcap"), 16}, 0, 2},
						},
					},
					[]any{
						alSym("while"),
						[]any{
							alSym("and"),
							[]any{
								alSym("!="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tgb")}, 0},
								0,
							},
							[]any{
								alSym("=="),
								[]any{
									alSym("call"),
									"rt_acr_slab_reclaim_yield",
									alSym("w"),
									alSym("wseq_s"),
									alSym("dl"),
									alSym("epfd"),
								},
								0,
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("tb"), alSym("i64"), 0}},
							[]any{alSym("call-void"), "rt_spin_lock", alSym("tlk")},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 32},
									alSym("wseq_s"),
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("prev"), alSym("i64"), 0},
										[]any{
											alSym("cur"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tgb")}, 0},
										},
										[]any{alSym("seen"), alSym("i64"), 0},
									},
									[]any{
										alSym("while"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("cur"), 0},
											[]any{alSym("<"), alSym("seen"), alSym("keep_b")},
										},
										[]any{alSym("set!"), alSym("prev"), alSym("cur")},
										[]any{
											alSym("set!"),
											alSym("cur"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 122952}},
												0,
											},
										},
										[]any{alSym("set!"), alSym("seen"), []any{alSym("+"), alSym("seen"), 1}},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("cur"), 0},
											[]any{
												alSym("=="),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 122992}},
													0,
												},
												0,
											},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("nxt"),
													alSym("i64"),
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 122952}},
														0,
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("prev"), 0},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tgb")}, 0, alSym("nxt")},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("prev"), 122952}},
													0,
													alSym("nxt"),
												},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 122952}},
												0,
												0,
											},
											[]any{alSym("set!"), alSym("tb"), alSym("cur")},
										},
									},
								},
							},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("tlk")},
							[]any{alSym("if"), []any{alSym("=="), alSym("tb"), 0}, []any{alSym("break")}},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("c"), alSym("i64"), alSym("tb")}},
								[]any{
									alSym("while"),
									[]any{alSym("!="), alSym("c"), 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("nx"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("c"), 122944}},
													0,
												},
											},
										},
										[]any{alSym("call-void"), "rt_acr_tc_drop_cold_pages", alSym("c")},
										[]any{alSym("set!"), alSym("c"), alSym("nx")},
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tb"), 122992}},
								0,
								1,
							},
							[]any{alSym("call-void"), "rt_spin_lock", alSym("tlk")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("tail"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tgb")}, 0},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("tail"), 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tgb")}, 0, alSym("tb")},
									[]any{
										alSym("progn"),
										[]any{
											alSym("while"),
											[]any{
												alSym("!="),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tail"), 122952}},
													0,
												},
												0,
											},
											[]any{
												alSym("set!"),
												alSym("tail"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tail"), 122952}},
													0,
												},
											},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tail"), 122952}},
											0,
											alSym("tb"),
										},
									},
								},
							},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("tlk")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_glob_pop",
			[]any{
				[]any{alSym("fp"), alSym("i64")},
				[]any{alSym("gbatch"), alSym("i64")},
				[]any{alSym("link"), alSym("i64")},
				[]any{alSym("blink"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("h"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("h"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("fp")},
							0,
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("h"), alSym("link")}},
								0,
							},
						},
						[]any{alSym("ret"), alSym("h")},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("b"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("gbatch")}, 0},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("b"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("gbatch")},
					0,
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("b"), alSym("blink")}},
						0,
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("fp")},
					0,
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("b"), alSym("link")}},
						0,
					},
				},
				[]any{alSym("ret"), alSym("b")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tc_get",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_tcp_lock"}},
					[]any{alSym("fp"), alSym("i64"), []any{alSym("sym-addr"), "acr_tcp_free"}},
					[]any{alSym("batches"), alSym("i64"), []any{alSym("sym-addr"), "acr_tcp_batches"}},
					[]any{alSym("mslot"), alSym("i64"), []any{alSym("call"), "rt_acr_mag_slot", 124088}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("mslot"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("tc"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_acr_mag_pop",
									alSym("mslot"),
									122944,
									122952,
									alSym("lk"),
									alSym("batches"),
								},
							},
						},
						[]any{alSym("if"), []any{alSym("!="), alSym("tc"), 0}, []any{alSym("ret"), alSym("tc")}},
					},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("tc"),
							alSym("i64"),
							[]any{alSym("call"), "rt_acr_glob_pop", alSym("fp"), alSym("batches"), 122944, 122952},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("tc"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
							[]any{alSym("ret"), alSym("tc")},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("cur"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tcp_cur"}},
								0,
							},
						},
						[]any{
							alSym("end"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tcp_end"}},
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("cur"), alSym("end")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("m"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 4325376, 3, 34, -1, 0}}},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
									[]any{alSym("ret"), 0},
								},
							},
							[]any{alSym("set!"), alSym("cur"), alSym("m")},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tcp_end"}},
								0,
								[]any{alSym("+"), alSym("m"), 4325376},
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tcp_cur"}},
						0,
						[]any{alSym("+"), alSym("cur"), 135168},
					},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
					[]any{alSym("ret"), alSym("cur")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_madvise_pages",
			[]any{
				[]any{alSym("lo"), alSym("i64")},
				[]any{alSym("hi"), alSym("i64")},
				[]any{alSym("pg"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("a"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{alSym("+"), alSym("lo"), []any{alSym("-"), alSym("pg"), 1}},
							[]any{alSym("-"), 0, alSym("pg")},
						},
					},
					[]any{
						alSym("b"),
						alSym("i64"),
						[]any{alSym("and"), alSym("hi"), []any{alSym("-"), 0, alSym("pg")}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("a"), alSym("b")},
					[]any{alSym("call"), "rt_acr_madvise", alSym("a"), []any{alSym("-"), alSym("b"), alSym("a")}, 4},
				},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_madvise_inward",
			[]any{[]any{alSym("lo"), alSym("i64")}, []any{alSym("hi"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("pg"), alSym("i64"), 0}},
				[]any{
					alSym("impl"),
					[]any{alSym("apple"), []any{alSym("set!"), alSym("pg"), 16384}},
					[]any{
						alSym("portable"),
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("pg"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_pgsz"}},
									0,
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("pg"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("pg"), []any{alSym("call"), "rt_acr_probe_pagesz"}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("pg"), 0},
										[]any{
											alSym("store-rel"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_pgsz"}},
											0,
											alSym("pg"),
										},
									},
								},
							},
						},
					},
				},
				[]any{alSym("call-void"), "rt_acr_madvise_pages", alSym("lo"), alSym("hi"), alSym("pg")},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tc_drop_cold_pages",
			[]any{[]any{alSym("tc"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("pg"), alSym("i64"), 0},
					[]any{
						alSym("room"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("u<"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69936}},
									0,
								},
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69944}},
									0,
								},
							},
							1,
							0,
						},
					},
				},
				[]any{
					alSym("impl"),
					[]any{alSym("apple"), []any{alSym("set!"), alSym("pg"), 16384}},
					[]any{
						alSym("portable"),
						[]any{
							alSym("set!"),
							alSym("pg"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_pgsz"}},
								0,
							},
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("pg"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("room"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("call-void"),
							"rt_acr_madvise_pages",
							alSym("tc"),
							[]any{alSym("+"), alSym("tc"), 69632},
							alSym("pg"),
						},
						[]any{
							alSym("call-void"),
							"rt_acr_madvise_pages",
							[]any{alSym("+"), alSym("tc"), 73728},
							[]any{alSym("+"), alSym("tc"), 122880},
							alSym("pg"),
						},
					},
					[]any{
						alSym("call-void"),
						"rt_acr_madvise_pages",
						alSym("tc"),
						[]any{alSym("+"), alSym("tc"), 122880},
						alSym("pg"),
					},
				},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tc_put",
			[]any{[]any{alSym("tc"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_tcp_lock"}},
					[]any{alSym("fp"), alSym("i64"), []any{alSym("sym-addr"), "acr_tcp_free"}},
					[]any{alSym("mslot"), alSym("i64"), []any{alSym("call"), "rt_acr_mag_slot", 124088}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("mslot"), 0},
						[]any{
							alSym(">="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_cache"}},
								0,
							},
							64,
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("dp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("mslot"), 24}},
							},
							[]any{
								alSym("d"),
								alSym("i64"),
								[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("dp"), 0}, 1},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("d"), -16},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, 0},
								[]any{
									alSym("xadd"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_attached"}},
									0,
									alSym("d"),
								},
							},
							[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("d")},
						},
					},
					[]any{
						alSym("xadd"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_attached"}},
						0,
						-1,
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122992}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 123000}},
					0,
					0,
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("<="),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_pool_cap"}},
							0,
						},
						16,
					},
					[]any{alSym("call-void"), "rt_acr_tc_drop_cold_pages", alSym("tc")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("mslot"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("call-void"),
							"rt_acr_mag_push",
							alSym("mslot"),
							alSym("tc"),
							122944,
							122952,
							alSym("lk"),
							[]any{alSym("sym-addr"), "acr_tcp_batches"},
						},
						[]any{alSym("ret")},
					},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122944}},
					0,
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0, alSym("tc")},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tc_fresh",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("call"), "rt_acr_tc_alloc"}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("tc"), 0}, []any{alSym("ret"), 0}},
				[]any{alSym("call-void"), "rt_acr_clear_tc", alSym("tc")},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 0, alSym("tc")},
				[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("tc")}, 65480, []any{nil}},
				[]any{alSym("ret"), alSym("tc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tc_alloc",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("call"), "rt_acr_tc_get"}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("tc"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("mslot"), alSym("i64"), []any{alSym("call"), "rt_acr_mag_slot", 124088}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("mslot"), 0},
								[]any{
									alSym(">="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_cache"}},
										0,
									},
									64,
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("dp"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("mslot"), 24}},
									},
									[]any{
										alSym("d"),
										alSym("i64"),
										[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("dp"), 0}, 1},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("d"), 16},
									[]any{
										alSym("progn"),
										[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, 0},
										[]any{
											alSym("xadd"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_attached"}},
											0,
											alSym("d"),
										},
									},
									[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("d")},
								},
							},
							[]any{
								alSym("xadd"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_attached"}},
								0,
								1,
							},
						},
					},
				},
				[]any{alSym("ret"), alSym("tc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_fn_needs_tc",
			[]any{[]any{alSym("fn"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("fn")}, 4}},
					[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("hp"), alSym("i64"), []any{alSym("hp-get")}},
					[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
					[]any{alSym("ob"), alSym("i64"), []any{alSym("tc-load"), alSym("old-bump")}},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("ns"), 0},
								[]any{alSym("u>="), alSym("obj"), alSym("ns")},
								[]any{alSym("u<"), alSym("obj"), alSym("hp")},
							},
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("os"), 0},
								[]any{alSym("u>="), alSym("obj"), alSym("os")},
								[]any{alSym("u<"), alSym("obj"), alSym("ob")},
							},
						},
						1,
						0,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tc_clean",
			[]any{[]any{alSym("tc"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("tc")}}},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 208}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 200}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 320}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 400}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 65472}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 65496}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 69632}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 70040}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 70056}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 70064}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 122904}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 122984}, 0},
						},
						0,
						1,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tc_snapshot",
			[]any{
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("b"), alSym("i64")},
				[]any{alSym("restore"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("restore"), 0},
				[]any{
					alSym("progn"),
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("b")},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122880}},
						112,
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("b"), 112}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 8}},
						504,
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("b"), 616}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63392}},
						32,
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("b"), 648}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65472}},
						64,
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("b"), 712}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69632}},
						168,
					},
				},
				[]any{
					alSym("progn"),
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122880}},
						[]any{alSym("i64->ptr"), alSym("b")},
						112,
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 8}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("b"), 112}},
						504,
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63392}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("b"), 616}},
						32,
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65472}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("b"), 648}},
						64,
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69632}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("b"), 712}},
						168,
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 0, alSym("tc")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_cblk_alloc",
			[]any{[]any{alSym("cls"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_cblk_lock"}},
					[]any{
						alSym("fp"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("sym-addr"), "acr_cblk_free"},
							[]any{alSym("shl"), alSym("cls"), 3},
						},
					},
					[]any{
						alSym("gb"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("sym-addr"), "acr_cblk_batches"},
							[]any{alSym("shl"), alSym("cls"), 3},
						},
					},
					[]any{alSym("bsz"), alSym("i64"), []any{alSym("shl"), []any{alSym("+"), alSym("cls"), 1}, 6}},
					[]any{
						alSym("mslot"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_mag_slot",
							[]any{alSym("+"), 124128, []any{alSym("shl"), alSym("cls"), 4}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("mslot"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("mb"),
								alSym("i64"),
								[]any{alSym("call"), "rt_acr_mag_pop", alSym("mslot"), 0, 8, alSym("lk"), alSym("gb")},
							},
						},
						[]any{alSym("if"), []any{alSym("!="), alSym("mb"), 0}, []any{alSym("ret"), alSym("mb")}},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("bp"), alSym("i64"), []any{alSym("call"), "rt_acr_mag_slot", 124640}},
								[]any{
									alSym("p"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bp")}, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("p"), 0},
									[]any{
										alSym("u>"),
										[]any{alSym("+"), alSym("p"), alSym("bsz")},
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bp")}, 8},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("m"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 262144, 3, 32802, -1, 0}}},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
										[]any{alSym("ret"), 0},
									},
									[]any{alSym("set!"), alSym("p"), alSym("m")},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("bp")},
										8,
										[]any{alSym("+"), alSym("m"), 262144},
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("bp")},
								0,
								[]any{alSym("+"), alSym("p"), alSym("bsz")},
							},
							[]any{alSym("ret"), alSym("p")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("gbk"),
							alSym("i64"),
							[]any{alSym("call"), "rt_acr_glob_pop", alSym("fp"), alSym("gb"), 0, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("gbk"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
							[]any{alSym("ret"), alSym("gbk")},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("p"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_cblk_ptr"}},
								0,
							},
						},
						[]any{
							alSym("e"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_cblk_end"}},
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("p"), 0},
							[]any{alSym("u>"), []any{alSym("+"), alSym("p"), alSym("bsz")}, alSym("e")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("m"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 1048576, 3, 34, -1, 0}}},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
									[]any{alSym("ret"), 0},
								},
							},
							[]any{alSym("set!"), alSym("p"), alSym("m")},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_cblk_end"}},
								0,
								[]any{alSym("+"), alSym("m"), 1048576},
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_cblk_ptr"}},
						0,
						[]any{alSym("+"), alSym("p"), alSym("bsz")},
					},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
					[]any{alSym("ret"), alSym("p")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_cblk_shrink",
			[]any{[]any{alSym("b"), alSym("i64")}, []any{alSym("ncls"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("cls"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("b")}, 0},
					},
					[]any{alSym("bp"), alSym("i64"), []any{alSym("call"), "rt_acr_mag_slot", 124640}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("bp"), 0},
						[]any{alSym(">="), alSym("ncls"), alSym("cls")},
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bp")}, 0},
						[]any{alSym("+"), alSym("b"), []any{alSym("shl"), []any{alSym("+"), alSym("cls"), 1}, 6}},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("bp")},
							0,
							[]any{alSym("+"), alSym("b"), []any{alSym("shl"), []any{alSym("+"), alSym("ncls"), 1}, 6}},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("b")}, 0, alSym("ncls")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_cblk_free",
			[]any{[]any{alSym("b"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("cls"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("b")}, 0},
					},
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_cblk_lock"}},
					[]any{
						alSym("fp"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("sym-addr"), "acr_cblk_free"},
							[]any{alSym("shl"), alSym("cls"), 3},
						},
					},
					[]any{
						alSym("mslot"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_mag_slot",
							[]any{alSym("+"), 124128, []any{alSym("shl"), alSym("cls"), 4}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("mslot"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("call-void"),
							"rt_acr_mag_push",
							alSym("mslot"),
							alSym("b"),
							0,
							8,
							alSym("lk"),
							[]any{
								alSym("+"),
								[]any{alSym("sym-addr"), "acr_cblk_batches"},
								[]any{alSym("shl"), alSym("cls"), 3},
							},
						},
						[]any{alSym("ret")},
					},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("b")},
					0,
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0, alSym("b")},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_nz_range",
			[]any{[]any{alSym("p"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("i"), alSym("i64"), 0}, []any{alSym("c"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, alSym("i"), 8, 0},
							0,
						},
						[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), alSym("c")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_snap_nnz",
			[]any{[]any{alSym("tc"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("ret"),
				[]any{
					alSym("+"),
					[]any{
						alSym("+"),
						[]any{
							alSym("+"),
							[]any{alSym("call"), "rt_acr_nz_range", []any{alSym("+"), alSym("tc"), 122880}, 14},
							[]any{alSym("call"), "rt_acr_nz_range", []any{alSym("+"), alSym("tc"), 8}, 63},
						},
						[]any{
							alSym("+"),
							[]any{alSym("call"), "rt_acr_nz_range", []any{alSym("+"), alSym("tc"), 63392}, 4},
							[]any{alSym("call"), "rt_acr_nz_range", []any{alSym("+"), alSym("tc"), 65472}, 8},
						},
					},
					[]any{alSym("call"), "rt_acr_nz_range", []any{alSym("+"), alSym("tc"), 69632}, 21},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_spk_pack",
			[]any{
				[]any{alSym("p"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("bm"), alSym("i64")},
				[]any{alSym("bit0"), alSym("i64")},
				[]any{alSym("d"), alSym("i64")},
				[]any{alSym("lim"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("d"), 0}, []any{alSym("ret"), 0}},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("i"), alSym("i64"), 0}, []any{alSym("q"), alSym("i64"), alSym("d")}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("v"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, alSym("i"), 8, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("v"), 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("bit"), alSym("i64"), []any{alSym("+"), alSym("bit0"), alSym("i")}},
									[]any{
										alSym("wp"),
										alSym("i64"),
										[]any{alSym("+"), alSym("bm"), []any{alSym("shl"), []any{alSym("shr"), alSym("bit"), 6}, 3}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u>"), []any{alSym("+"), alSym("q"), 8}, alSym("lim")},
									[]any{alSym("ret"), 0},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("wp")},
									0,
									[]any{
										alSym("or"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wp")}, 0},
										[]any{alSym("shl"), 1, []any{alSym("and"), alSym("bit"), 63}},
									},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("q")}, 0, alSym("v")},
								[]any{alSym("set!"), alSym("q"), []any{alSym("+"), alSym("q"), 8}},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), alSym("q")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_spk_unpack",
			[]any{
				[]any{alSym("p"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("bm"), alSym("i64")},
				[]any{alSym("bit0"), alSym("i64")},
				[]any{alSym("q0"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("i"), alSym("i64"), 0}, []any{alSym("q"), alSym("i64"), alSym("q0")}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("bit"), alSym("i64"), []any{alSym("+"), alSym("bit0"), alSym("i")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), alSym("bm"), []any{alSym("shl"), []any{alSym("shr"), alSym("bit"), 6}, 3}},
										},
										0,
									},
									[]any{alSym("shl"), 1, []any{alSym("and"), alSym("bit"), 63}},
								},
								0,
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("storex"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("p")},
									alSym("i"),
									8,
									0,
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("q")}, 0},
								},
								[]any{alSym("set!"), alSym("q"), []any{alSym("+"), alSym("q"), 8}},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), alSym("q")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_snap_sparse",
			[]any{
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("s"), alSym("i64")},
				[]any{alSym("restore"), alSym("i64")},
				[]any{alSym("lim"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("restore"), 0},
				[]any{
					alSym("progn"),
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("s")}, 0, 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("s")}, 8, 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("d0"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_acr_spk_pack",
									[]any{alSym("+"), alSym("tc"), 122880},
									14,
									alSym("s"),
									0,
									[]any{alSym("+"), alSym("s"), 16},
									alSym("lim"),
								},
							},
							[]any{
								alSym("d1"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_acr_spk_pack",
									[]any{alSym("+"), alSym("tc"), 8},
									63,
									alSym("s"),
									14,
									alSym("d0"),
									alSym("lim"),
								},
							},
							[]any{
								alSym("d2"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_acr_spk_pack",
									[]any{alSym("+"), alSym("tc"), 63392},
									4,
									alSym("s"),
									77,
									alSym("d1"),
									alSym("lim"),
								},
							},
							[]any{
								alSym("d3"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_acr_spk_pack",
									[]any{alSym("+"), alSym("tc"), 65472},
									8,
									alSym("s"),
									81,
									alSym("d2"),
									alSym("lim"),
								},
							},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("call"),
								"rt_acr_spk_pack",
								[]any{alSym("+"), alSym("tc"), 69632},
								21,
								alSym("s"),
								89,
								alSym("d3"),
								alSym("lim"),
							},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("q0"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_spk_unpack",
							[]any{alSym("+"), alSym("tc"), 122880},
							14,
							alSym("s"),
							0,
							[]any{alSym("+"), alSym("s"), 16},
						},
					},
					[]any{
						alSym("q1"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_spk_unpack",
							[]any{alSym("+"), alSym("tc"), 8},
							63,
							alSym("s"),
							14,
							alSym("q0"),
						},
					},
					[]any{
						alSym("q2"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_spk_unpack",
							[]any{alSym("+"), alSym("tc"), 63392},
							4,
							alSym("s"),
							77,
							alSym("q1"),
						},
					},
					[]any{
						alSym("q3"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_spk_unpack",
							[]any{alSym("+"), alSym("tc"), 65472},
							8,
							alSym("s"),
							81,
							alSym("q2"),
						},
					},
					[]any{
						alSym("q4"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_spk_unpack",
							[]any{alSym("+"), alSym("tc"), 69632},
							21,
							alSym("s"),
							89,
							alSym("q3"),
						},
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 0, alSym("tc")},
				[]any{alSym("ret"), alSym("q4")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_stk_detach",
			[]any{
				[]any{alSym("act"), alSym("i64")},
				[]any{alSym("atc"), alSym("i64")},
				[]any{alSym("blk"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("stk"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40},
					},
					[]any{
						alSym("top"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{
								alSym("+"),
								alSym("stk"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 48},
							},
							2560,
						},
					},
					[]any{
						alSym("srsp"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 24},
					},
					[]any{alSym("used"), alSym("i64"), []any{alSym("-"), alSym("top"), alSym("srsp")}},
					[]any{alSym("prev"), alSym("i64"), alSym("srsp")},
					[]any{
						alSym("fp"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{
								alSym("i64->ptr"),
								[]any{
									alSym("+"),
									alSym("srsp"),
									[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, 40, 0},
								},
							},
							0,
						},
					},
					[]any{
						alSym("sv"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122920}},
							0,
						},
					},
					[]any{
						alSym("cap"),
						alSym("i64"),
						[]any{
							alSym("shl"),
							[]any{
								alSym("+"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0},
								1,
							},
							6,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 24},
							0,
						},
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("atc")}, 128},
							0,
						},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<="), alSym("used"), 0},
						[]any{alSym(">"), alSym("used"), 4096},
						[]any{alSym("!="), []any{alSym("and"), alSym("used"), 7}, 0},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u<"), alSym("sv"), alSym("srsp")},
						[]any{alSym("u>"), []any{alSym("+"), alSym("sv"), 48}, alSym("top")},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("fp"), 0},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("fp"), 7}, 0},
							[]any{alSym("u<="), alSym("fp"), alSym("prev")},
							[]any{alSym("u>"), []any{alSym("+"), alSym("fp"), 16}, alSym("top")},
						},
						[]any{alSym("ret"), 0},
					},
					[]any{alSym("set!"), alSym("prev"), alSym("fp")},
					[]any{
						alSym("set!"),
						alSym("fp"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("u>"),
						[]any{
							alSym("+"),
							[]any{
								alSym("+"),
								96,
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 16},
							},
							alSym("used"),
						},
						alSym("cap"),
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("soff"),
							alSym("i64"),
							[]any{
								alSym("+"),
								64,
								[]any{
									alSym("and"),
									[]any{
										alSym("+"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 16},
										15,
									},
									-16,
								},
							},
						},
						[]any{
							alSym("send"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_acr_snap_sparse",
								alSym("atc"),
								[]any{alSym("+"), alSym("blk"), alSym("soff")},
								0,
								[]any{
									alSym("+"),
									alSym("blk"),
									[]any{alSym("and"), []any{alSym("-"), alSym("cap"), alSym("used")}, -16},
								},
							},
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("send"), 0}, []any{alSym("ret"), 0}},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("stoff"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("+"), []any{alSym("-"), alSym("send"), alSym("blk")}, 15}, -16},
							},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("blk"), alSym("stoff")}},
							[]any{alSym("i64->ptr"), alSym("srsp")},
							alSym("used"),
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 32, alSym("used")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 40, alSym("top")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 48, alSym("soff")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 56, alSym("stoff")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 24, 1},
						[]any{
							alSym("call-void"),
							"rt_acr_cblk_shrink",
							alSym("blk"),
							[]any{alSym("shr"), []any{alSym("-"), []any{alSym("+"), alSym("stoff"), alSym("used")}, 1}, 6},
						},
						[]any{alSym("ret"), 1},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_snap_word",
			[]any{[]any{alSym("s"), alSym("i64")}, []any{alSym("idx"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("i"), alSym("i64"), 0},
					[]any{alSym("q"), alSym("i64"), []any{alSym("+"), alSym("s"), 16}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("idx")},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), alSym("s"), []any{alSym("shl"), []any{alSym("shr"), alSym("i"), 6}, 3}},
									},
									0,
								},
								[]any{alSym("shl"), 1, []any{alSym("and"), alSym("i"), 63}},
							},
							0,
						},
						[]any{alSym("set!"), alSym("q"), []any{alSym("+"), alSym("q"), 8}},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), alSym("s"), []any{alSym("shl"), []any{alSym("shr"), alSym("idx"), 6}, 3}},
								},
								0,
							},
							[]any{alSym("shl"), 1, []any{alSym("and"), alSym("idx"), 63}},
						},
						0,
					},
					[]any{alSym("ret"), 0},
				},
				[]any{alSym("ret"), []any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("q")}, 0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_stk_drop",
			[]any{[]any{alSym("act"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("blk"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 248},
					},
					[]any{
						alSym("sn"),
						alSym("i64"),
						[]any{
							alSym("+"),
							alSym("blk"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 48},
						},
					},
					[]any{alSym("os"), alSym("i64"), []any{alSym("call"), "rt_acr_snap_word", alSym("sn"), 18}},
					[]any{alSym("oe"), alSym("i64"), []any{alSym("call"), "rt_acr_snap_word", alSym("sn"), 19}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("os"), 0},
						[]any{alSym("u>"), alSym("oe"), alSym("os")},
					},
					[]any{
						alSym("sys-void"),
						alSym("munmap"),
						alSym("os"),
						[]any{alSym("-"), alSym("oe"), alSym("os")},
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 248, 0},
				[]any{alSym("call-void"), "rt_acr_cblk_free", alSym("blk")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_stk_attach",
			[]any{[]any{alSym("act"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("blk"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 248},
					},
					[]any{
						alSym("ntc"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sim_tc_oom"}},
									0,
								},
								0,
							},
							[]any{alSym("call"), "rt_acr_tc_alloc"},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ntc"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_acr_stk_drop", alSym("act")},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("let-mv"),
					[]any{
						[]any{alSym("stk"), alSym("i64")},
						[]any{alSym("_tc0"), alSym("i64")},
						[]any{alSym("ns"), alSym("i64")},
						[]any{alSym("rb"), alSym("i64")},
					},
					[]any{alSym("call"), "rt_acr_alloc_actor_region"},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("stk"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_acr_tc_put", alSym("ntc")},
							[]any{alSym("call-void"), "rt_acr_stk_drop", alSym("act")},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("ssz"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 48},
							},
							[]any{
								alSym("top"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("+"), alSym("stk"), alSym("ssz")}, 2560},
							},
							[]any{
								alSym("used"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 32},
							},
							[]any{
								alSym("otop"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 40},
							},
							[]any{
								alSym("ostk"),
								alSym("i64"),
								[]any{alSym("-"), []any{alSym("-"), alSym("otop"), 2560}, alSym("ssz")},
							},
							[]any{alSym("delta"), alSym("i64"), []any{alSym("-"), alSym("top"), alSym("otop")}},
							[]any{
								alSym("srsp"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 24},
									alSym("delta"),
								},
							},
							[]any{
								alSym("nsz"),
								alSym("i64"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nursery_bytes"}},
									0,
								},
							},
							[]any{
								alSym("x64"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, 1, 0},
							},
							[]any{
								alSym("slot"),
								alSym("i64"),
								[]any{alSym("+"), alSym("srsp"), []any{alSym("if"), []any{alSym("!="), alSym("x64"), 0}, 40, 0}},
							},
						},
						[]any{alSym("call-void"), "rt_acr_clear_tc", alSym("ntc")},
						[]any{
							alSym("call"),
							"rt_acr_snap_sparse",
							alSym("ntc"),
							[]any{
								alSym("+"),
								alSym("blk"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 48},
							},
							1,
							0,
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("top"), alSym("used")}},
							[]any{
								alSym("i64->ptr"),
								[]any{
									alSym("+"),
									alSym("blk"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 56},
								},
							},
							alSym("used"),
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ofp"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0},
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("ofp"), 0}, []any{alSym("break")}},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("slot")},
									0,
									[]any{alSym("+"), alSym("ofp"), alSym("delta")},
								},
								[]any{alSym("set!"), alSym("slot"), []any{alSym("+"), alSym("ofp"), alSym("delta")}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("sv"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 122920}},
										0,
									},
								},
								[]any{
									alSym("mvm"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 224}},
										0,
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 122920}},
								0,
								[]any{alSym("+"), alSym("sv"), alSym("delta")},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("u>="), alSym("mvm"), alSym("ostk")},
									[]any{alSym("u<"), alSym("mvm"), alSym("otop")},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 224}},
									0,
									[]any{alSym("+"), alSym("mvm"), alSym("delta")},
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 16}},
							0,
							alSym("ns"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 24}},
							0,
							[]any{alSym("+"), alSym("ns"), alSym("nsz")},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 120}},
							0,
							alSym("rb"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 504}},
							0,
							[]any{
								alSym("+"),
								alSym("stk"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_guard_bytes"}},
									0,
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{
								alSym("i64->ptr"),
								[]any{
									alSym("+"),
									alSym("srsp"),
									[]any{alSym("if"), []any{alSym("!="), alSym("x64"), 0}, 24, 80},
								},
							},
							0,
							alSym("ns"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{
								alSym("i64->ptr"),
								[]any{
									alSym("+"),
									alSym("srsp"),
									[]any{alSym("if"), []any{alSym("!="), alSym("x64"), 0}, 16, 72},
								},
							},
							0,
							[]any{alSym("+"), alSym("ns"), alSym("nsz")},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 24, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 24, alSym("srsp")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40, alSym("stk")},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("act")},
							32,
							alSym("ntc"),
						},
						[]any{alSym("ret"), 1},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_sarg_try_inline",
			[]any{[]any{alSym("args"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("aw"), alSym("i64"), []any{alSym("val->i64"), alSym("args")}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("aw"), 7}, []any{alSym("ret"), 0, 0, 0}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("aw"), 7}, 1},
					[]any{alSym("ret"), -1, 0, 0},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("true_w"), alSym("i64"), []any{alSym("val->i64"), []any{alSym("true")}}},
						[]any{
							alSym("a0"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("aw"), 1}},
								8,
							},
						},
						[]any{
							alSym("tl1"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("aw"), 1}},
								16,
							},
						},
						[]any{alSym("w0"), alSym("i64"), 0},
						[]any{alSym("p0"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), []any{alSym("and"), alSym("a0"), 7}, 0},
							[]any{alSym("=="), []any{alSym("and"), alSym("a0"), 7}, 3},
							[]any{alSym("=="), alSym("a0"), 7},
							[]any{alSym("=="), alSym("a0"), alSym("true_w")},
						},
						[]any{
							alSym("set!"),
							alSym("w0"),
							[]any{alSym("if"), []any{alSym("=="), alSym("a0"), alSym("true_w")}, 6, alSym("a0")},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), []any{alSym("and"), alSym("a0"), 7}, 5},
								[]any{
									alSym("=="),
									[]any{
										alSym("and"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("a0"), 5}},
											0,
										},
										248,
									},
									72,
								},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("set!"),
									alSym("w0"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("a0"), 5}},
										8,
									},
								},
								[]any{alSym("set!"), alSym("p0"), 4},
							},
							[]any{alSym("ret"), -1, 0, 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tl1"), 7},
						[]any{alSym("ret"), []any{alSym("or"), 1, alSym("p0")}, alSym("w0"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("tl1"), 7}, 1},
						[]any{alSym("ret"), -1, 0, 0},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("tl2"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("tl1"), 1}},
									16,
								},
							},
						},
						[]any{alSym("if"), []any{alSym("!="), alSym("tl2"), 7}, []any{alSym("ret"), -1, 0, 0}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("a1"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("tl1"), 1}},
										8,
									},
								},
								[]any{alSym("w1"), alSym("i64"), 0},
								[]any{alSym("p1"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), []any{alSym("and"), alSym("a1"), 7}, 0},
									[]any{alSym("=="), []any{alSym("and"), alSym("a1"), 7}, 3},
									[]any{alSym("=="), alSym("a1"), 7},
									[]any{alSym("=="), alSym("a1"), alSym("true_w")},
								},
								[]any{
									alSym("set!"),
									alSym("w1"),
									[]any{alSym("if"), []any{alSym("=="), alSym("a1"), alSym("true_w")}, 6, alSym("a1")},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), []any{alSym("and"), alSym("a1"), 7}, 5},
										[]any{
											alSym("=="),
											[]any{
												alSym("and"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("a1"), 5}},
													0,
												},
												248,
											},
											72,
										},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("set!"),
											alSym("w1"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("a1"), 5}},
												8,
											},
										},
										[]any{alSym("set!"), alSym("p1"), 8},
									},
									[]any{alSym("ret"), -1, 0, 0},
								},
							},
							[]any{
								alSym("ret"),
								[]any{alSym("or"), []any{alSym("or"), 2, alSym("p0")}, alSym("p1")},
								alSym("w0"),
								alSym("w1"),
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_sarg_compact",
			[]any{[]any{alSym("m"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("u<="), alSym("m"), 15}, []any{alSym("ret"), alSym("m")}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("fl"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 16},
					},
					[]any{alSym("plen"), alSym("i64"), []any{alSym("and"), alSym("fl"), 4294967295}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("shr"), alSym("fl"), 32}, 0},
						[]any{alSym("u>"), alSym("plen"), 232},
					},
					[]any{alSym("ret"), alSym("m")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_sarg_lock"}},
						[]any{alSym("fp"), alSym("i64"), []any{alSym("sym-addr"), "acr_sarg_free"}},
						[]any{alSym("slot"), alSym("i64"), []any{alSym("call"), "rt_acr_mag_slot", 124048}},
						[]any{alSym("c"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("slot"), 0},
						[]any{
							alSym("set!"),
							alSym("c"),
							[]any{
								alSym("call"),
								"rt_acr_mag_pop",
								alSym("slot"),
								0,
								16,
								alSym("lk"),
								[]any{alSym("sym-addr"), "acr_sarg_batches"},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("c"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
							[]any{
								alSym("set!"),
								alSym("c"),
								[]any{
									alSym("call"),
									"rt_acr_glob_pop",
									alSym("fp"),
									[]any{alSym("sym-addr"), "acr_sarg_batches"},
									0,
									16,
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("c"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("p"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sarg_ptr"}},
												0,
											},
										},
										[]any{
											alSym("e"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sarg_end"}},
												0,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("=="), alSym("p"), 0},
											[]any{alSym("u>"), []any{alSym("+"), alSym("p"), 256}, alSym("e")},
										},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("nm"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 1048576, 3, 34, -1, 0}}},
											[]any{
												alSym("if"),
												[]any{alSym("or"), []any{alSym("<="), alSym("nm"), 0}, []any{alSym("u>"), alSym("nm"), -4096}},
												[]any{
													alSym("progn"),
													[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
													[]any{alSym("ret"), alSym("m")},
												},
											},
											[]any{alSym("set!"), alSym("p"), alSym("nm")},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sarg_end"}},
												0,
												[]any{alSym("+"), alSym("nm"), 1048576},
											},
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sarg_ptr"}},
										0,
										[]any{alSym("+"), alSym("p"), 256},
									},
									[]any{alSym("set!"), alSym("c"), alSym("p")},
								},
							},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
						},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 0, 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 8, 256},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 16, alSym("fl")},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("c"), 24}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("m"), 24}},
						alSym("plen"),
					},
					[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("m")},
					[]any{alSym("ret"), alSym("c")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_sarg_free",
			[]any{[]any{alSym("m"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("u<="), alSym("m"), 15}, []any{alSym("ret")}},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 8},
					256,
				},
				[]any{alSym("tailcall"), "rt_w2p_msg_free", alSym("m")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_sarg_lock"}},
					[]any{alSym("fp"), alSym("i64"), []any{alSym("sym-addr"), "acr_sarg_free"}},
					[]any{alSym("slot"), alSym("i64"), []any{alSym("call"), "rt_acr_mag_slot", 124048}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("slot"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("call-void"),
							"rt_acr_mag_push",
							alSym("slot"),
							alSym("m"),
							0,
							16,
							alSym("lk"),
							[]any{alSym("sym-addr"), "acr_sarg_batches"},
						},
						[]any{alSym("ret")},
					},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("m")},
					0,
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0, alSym("m")},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_mag_slot",
			[]any{[]any{alSym("off"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("w"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122896}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("w"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("ret"),
					[]any{
						alSym("+"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48},
						alSym("off"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_mag_pop",
			[]any{
				[]any{alSym("slot"), alSym("i64")},
				[]any{alSym("link"), alSym("i64")},
				[]any{alSym("blink"), alSym("i64")},
				[]any{alSym("glock"), alSym("i64")},
				[]any{alSym("gbatch"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("h"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("h"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("slot")},
							0,
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("h"), alSym("link")}},
								0,
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("slot")},
							8,
							[]any{
								alSym("-"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 8},
								1,
							},
						},
						[]any{alSym("ret"), alSym("h")},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("gbatch")}, 0},
					0,
				},
				[]any{alSym("ret"), 0},
			},
			[]any{alSym("call-void"), "rt_spin_lock", alSym("glock")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("b"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("gbatch")}, 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("b"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("gbatch")},
							0,
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("b"), alSym("blink")}},
								0,
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("gbatch"), []any{alSym("sym-addr"), "acr_slab_batches"}},
							[]any{alSym("call-void"), "rt_acr_slab_warm_add_locked", -32},
						},
					},
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("glock")},
				[]any{alSym("if"), []any{alSym("=="), alSym("b"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("slot")},
					0,
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("b"), alSym("link")}},
						0,
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 8, 31},
				[]any{alSym("ret"), alSym("b")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_mag_push",
			[]any{
				[]any{alSym("slot"), alSym("i64")},
				[]any{alSym("node"), alSym("i64")},
				[]any{alSym("link"), alSym("i64")},
				[]any{alSym("blink"), alSym("i64")},
				[]any{alSym("glock"), alSym("i64")},
				[]any{alSym("gbatch"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), alSym("link")}},
				0,
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0},
			},
			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0, alSym("node")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("c"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 8},
							1,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("c"), 64},
					[]any{
						alSym("progn"),
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 8, alSym("c")},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("last"), alSym("i64"), alSym("node")}, []any{alSym("i"), alSym("i64"), 1}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), 32},
						[]any{
							alSym("set!"),
							alSym("last"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("last"), alSym("link")}},
								0,
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("slot")},
						0,
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("last"), alSym("link")}},
							0,
						},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 8, 32},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("last"), alSym("link")}},
						0,
						0,
					},
					[]any{alSym("call-void"), "rt_spin_lock", alSym("glock")},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), alSym("blink")}},
						0,
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("gbatch")}, 0},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("gbatch")}, 0, alSym("node")},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("gbatch"), []any{alSym("sym-addr"), "acr_slab_batches"}},
						[]any{alSym("call-void"), "rt_acr_slab_warm_add_locked", 32},
					},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("glock")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_desc_alloc",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_desc_lock"}},
					[]any{alSym("pp"), alSym("i64"), []any{alSym("sym-addr"), "acr_desc_ptr"}},
					[]any{alSym("pe"), alSym("i64"), []any{alSym("sym-addr"), "acr_desc_end"}},
					[]any{alSym("fp"), alSym("i64"), []any{alSym("sym-addr"), "acr_desc_free"}},
					[]any{alSym("slot"), alSym("i64"), []any{alSym("call"), "rt_acr_mag_slot", 124032}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("slot"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("mp"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_acr_mag_pop",
									alSym("slot"),
									160,
									168,
									alSym("lk"),
									[]any{alSym("sym-addr"), "acr_desc_batches"},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("mp"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_acr_clear_desc", alSym("mp")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mp")}, 208, 1},
								[]any{alSym("ret"), alSym("mp")},
							},
						},
					},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("free"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_acr_glob_pop",
								alSym("fp"),
								[]any{alSym("sym-addr"), "acr_desc_batches"},
								160,
								168,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("free"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
							[]any{alSym("call-void"), "rt_acr_clear_desc", alSym("free")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("free")}, 208, 1},
							[]any{alSym("ret"), alSym("free")},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("p"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pp")}, 0},
						},
						[]any{
							alSym("e"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pe")}, 0},
						},
						[]any{
							alSym("want"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("!="), alSym("slot"), 0}, 8192, 256},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("p"), 0},
							[]any{alSym("u>"), []any{alSym("+"), alSym("p"), alSym("want")}, alSym("e")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("m"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 1048576, 3, 34, -1, 0}}},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
									[]any{alSym("ret"), 0},
								},
							},
							[]any{alSym("set!"), alSym("p"), alSym("m")},
							[]any{alSym("set!"), alSym("e"), []any{alSym("+"), alSym("m"), 1048576}},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pe")}, 0, alSym("e")},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("pp")},
						0,
						[]any{alSym("+"), alSym("p"), alSym("want")},
					},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("slot"), 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("i"), alSym("i64"), 1}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), 32},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("d"),
											alSym("i64"),
											[]any{alSym("+"), alSym("p"), []any{alSym("*"), alSym("i"), 256}},
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("d")},
										160,
										[]any{alSym("if"), []any{alSym("<"), alSym("i"), 31}, []any{alSym("+"), alSym("d"), 256}, 0},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("slot")},
								0,
								[]any{alSym("+"), alSym("p"), 256},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 8, 31},
						},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 208, 1},
					[]any{alSym("ret"), alSym("p")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_desc_recycle",
			[]any{[]any{alSym("act"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_desc_lock"}},
					[]any{alSym("fp"), alSym("i64"), []any{alSym("sym-addr"), "acr_desc_free"}},
					[]any{alSym("slot"), alSym("i64"), []any{alSym("call"), "rt_acr_mag_slot", 124032}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("slot"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("call-void"),
							"rt_acr_mag_push",
							alSym("slot"),
							alSym("act"),
							160,
							168,
							alSym("lk"),
							[]any{alSym("sym-addr"), "acr_desc_batches"},
						},
						[]any{alSym("ret")},
					},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("act")},
					160,
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0, alSym("act")},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tbl_ensure",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tp"), alSym("i64"), []any{alSym("sym-addr"), "acr_tbl_ptr"}},
					[]any{
						alSym("tbl"),
						alSym("i64"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tp")}, 0},
					},
				},
				[]any{alSym("if"), []any{alSym("!="), alSym("tbl"), 0}, []any{alSym("ret"), alSym("tbl")}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_tbl_lock"}}},
					[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
					[]any{
						alSym("set!"),
						alSym("tbl"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tp")}, 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("tbl"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
							[]any{alSym("ret"), alSym("tbl")},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("m"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 540672, 3, 34, -1, 0}}},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
								[]any{alSym("call-void"), "rt_gc_oom"},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tp")}, 0, alSym("m")},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
						[]any{alSym("ret"), alSym("m")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tbl_insert",
			[]any{[]any{alSym("act"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tbl"), alSym("i64"), []any{alSym("call"), "rt_acr_tbl_ensure"}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("tbl"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("lid"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 0},
								4294967295,
							},
						},
						[]any{alSym("bkt"), alSym("i64"), []any{alSym("and"), alSym("lid"), 65535}},
						[]any{
							alSym("lk"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{alSym("+"), alSym("tbl"), 524288},
								[]any{alSym("shl"), []any{alSym("and"), alSym("bkt"), 255}, 6},
							},
						},
					},
					[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("bkts"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("tbl")}}},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("act")},
							160,
							[]any{alSym("loadx"), alSym("i64"), alSym("bkts"), alSym("bkt"), 8, 0},
						},
						[]any{alSym("storex"), alSym("i64"), alSym("bkts"), alSym("bkt"), 8, 0, alSym("act")},
					},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tbl_lookup",
			[]any{[]any{alSym("local_id"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("local_id"), 1},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("main"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_main_act"}},
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("main"), 0},
						[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("main")}, 208, 1},
					},
					[]any{alSym("ret"), alSym("main")},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("tbl"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tbl_ptr"}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tbl"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("lid"), alSym("i64"), []any{alSym("and"), alSym("local_id"), 4294967295}},
						[]any{alSym("bkt"), alSym("i64"), []any{alSym("and"), alSym("lid"), 65535}},
						[]any{
							alSym("lk"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{alSym("+"), alSym("tbl"), 524288},
								[]any{alSym("shl"), []any{alSym("and"), alSym("bkt"), 255}, 6},
							},
						},
					},
					[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cur"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tbl")}, alSym("bkt"), 8, 0},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("cur"), 0},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									alSym("lid"),
								},
								[]any{
									alSym("progn"),
									[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 208, 1},
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
									[]any{alSym("ret"), alSym("cur")},
								},
							},
							[]any{
								alSym("set!"),
								alSym("cur"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 160},
							},
						},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
						[]any{alSym("ret"), 0},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tbl_unlink",
			[]any{[]any{alSym("act"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("tbl"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tbl_ptr"}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tbl"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("lid"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 0},
								4294967295,
							},
						},
						[]any{alSym("bkt"), alSym("i64"), []any{alSym("and"), alSym("lid"), 65535}},
						[]any{
							alSym("lk"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{alSym("+"), alSym("tbl"), 524288},
								[]any{alSym("shl"), []any{alSym("and"), alSym("bkt"), 255}, 6},
							},
						},
					},
					[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cur"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tbl")}, alSym("bkt"), 8, 0},
							},
							[]any{alSym("prev"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("cur"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("nxt"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 160},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("cur"), alSym("act")},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("prev"), 0},
											[]any{
												alSym("storex"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("tbl")},
												alSym("bkt"),
												8,
												0,
												alSym("nxt"),
											},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 160, alSym("nxt")},
										},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 160, 0},
										[]any{alSym("break")},
									},
								},
								[]any{alSym("set!"), alSym("prev"), alSym("cur")},
								[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
							},
						},
					},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_runq_push_locked",
			[]any{[]any{alSym("w"), alSym("i64")}, []any{alSym("act"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("w")}},
					[]any{alSym("ap"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("act")}},
				},
				[]any{alSym("store"), alSym("i64"), alSym("ap"), 56, 0},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("wp"),
					152,
					[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("wp"), 152}, 1},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("tl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("wp"), 16}}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tl"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i64"), alSym("wp"), 8, alSym("act")},
							[]any{alSym("store"), alSym("i64"), alSym("wp"), 16, alSym("act")},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tl")}, 56, alSym("act")},
							[]any{alSym("store"), alSym("i64"), alSym("wp"), 16, alSym("act")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_theap_up",
			[]any{
				[]any{alSym("h"), alSym("i64")},
				[]any{alSym("i"), alSym("i64")},
				[]any{alSym("dl"), alSym("i64")},
				[]any{alSym("act"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("hp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("h")}},
					[]any{alSym("j"), alSym("i64"), alSym("i")},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("j"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("p"), alSym("i64"), []any{alSym("shr"), []any{alSym("-"), alSym("j"), 1}, 1}},
							[]any{
								alSym("pdl"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i64"), alSym("hp"), []any{alSym("shl"), alSym("p"), 1}, 8, 16},
							},
						},
						[]any{alSym("if"), []any{alSym("<="), alSym("pdl"), alSym("dl")}, []any{alSym("break")}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("pact"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i64"), alSym("hp"), []any{alSym("shl"), alSym("p"), 1}, 8, 24},
								},
							},
							[]any{
								alSym("storex"),
								alSym("i64"),
								alSym("hp"),
								[]any{alSym("shl"), alSym("j"), 1},
								8,
								16,
								alSym("pdl"),
							},
							[]any{
								alSym("storex"),
								alSym("i64"),
								alSym("hp"),
								[]any{alSym("shl"), alSym("j"), 1},
								8,
								24,
								alSym("pact"),
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pact")}, 136, alSym("j")},
						},
						[]any{alSym("set!"), alSym("j"), alSym("p")},
					},
				},
				[]any{
					alSym("storex"),
					alSym("i64"),
					alSym("hp"),
					[]any{alSym("shl"), alSym("j"), 1},
					8,
					16,
					alSym("dl"),
				},
				[]any{
					alSym("storex"),
					alSym("i64"),
					alSym("hp"),
					[]any{alSym("shl"), alSym("j"), 1},
					8,
					24,
					alSym("act"),
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 136, alSym("j")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_theap_down",
			[]any{
				[]any{alSym("h"), alSym("i64")},
				[]any{alSym("i"), alSym("i64")},
				[]any{alSym("dl"), alSym("i64")},
				[]any{alSym("act"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("hp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("h")}},
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("h")}, 0},
					},
					[]any{alSym("j"), alSym("i64"), alSym("i")},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("c"), alSym("i64"), []any{alSym("+"), []any{alSym("shl"), alSym("j"), 1}, 1}}},
						[]any{alSym("if"), []any{alSym(">="), alSym("c"), alSym("n")}, []any{alSym("break")}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("cdl"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i64"), alSym("hp"), []any{alSym("shl"), alSym("c"), 1}, 8, 16},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), []any{alSym("+"), alSym("c"), 1}, alSym("n")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("c2dl"),
											alSym("i64"),
											[]any{
												alSym("loadx"),
												alSym("i64"),
												alSym("hp"),
												[]any{alSym("shl"), []any{alSym("+"), alSym("c"), 1}, 1},
												8,
												16,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("c2dl"), alSym("cdl")},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
											[]any{alSym("set!"), alSym("cdl"), alSym("c2dl")},
										},
									},
								},
							},
							[]any{alSym("if"), []any{alSym(">="), alSym("cdl"), alSym("dl")}, []any{alSym("break")}},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("cact"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i64"), alSym("hp"), []any{alSym("shl"), alSym("c"), 1}, 8, 24},
									},
								},
								[]any{
									alSym("storex"),
									alSym("i64"),
									alSym("hp"),
									[]any{alSym("shl"), alSym("j"), 1},
									8,
									16,
									alSym("cdl"),
								},
								[]any{
									alSym("storex"),
									alSym("i64"),
									alSym("hp"),
									[]any{alSym("shl"), alSym("j"), 1},
									8,
									24,
									alSym("cact"),
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cact")}, 136, alSym("j")},
							},
							[]any{alSym("set!"), alSym("j"), alSym("c")},
						},
					},
				},
				[]any{
					alSym("storex"),
					alSym("i64"),
					alSym("hp"),
					[]any{alSym("shl"), alSym("j"), 1},
					8,
					16,
					alSym("dl"),
				},
				[]any{
					alSym("storex"),
					alSym("i64"),
					alSym("hp"),
					[]any{alSym("shl"), alSym("j"), 1},
					8,
					24,
					alSym("act"),
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 136, alSym("j")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_theap_delete",
			[]any{[]any{alSym("h"), alSym("i64")}, []any{alSym("i"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("hp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("h")}},
					[]any{
						alSym("last"),
						alSym("i64"),
						[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("hp"), 0}, 1},
					},
				},
				[]any{alSym("store"), alSym("i64"), alSym("hp"), 0, alSym("last")},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("i"), alSym("last")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ldl"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i64"), alSym("hp"), []any{alSym("shl"), alSym("last"), 1}, 8, 16},
							},
							[]any{
								alSym("lact"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i64"), alSym("hp"), []any{alSym("shl"), alSym("last"), 1}, 8, 24},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("i"), 0},
								[]any{
									alSym("<"),
									alSym("ldl"),
									[]any{
										alSym("loadx"),
										alSym("i64"),
										alSym("hp"),
										[]any{alSym("shl"), []any{alSym("shr"), []any{alSym("-"), alSym("i"), 1}, 1}, 1},
										8,
										16,
									},
								},
							},
							[]any{
								alSym("call-void"),
								"rt_acr_theap_up",
								alSym("h"),
								alSym("i"),
								alSym("ldl"),
								alSym("lact"),
							},
							[]any{
								alSym("call-void"),
								"rt_acr_theap_down",
								alSym("h"),
								alSym("i"),
								alSym("ldl"),
								alSym("lact"),
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_timer_insert_locked",
			[]any{
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("act"), alSym("i64")},
				[]any{alSym("dl"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("h"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 24},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("h"), 0},
						[]any{
							alSym(">="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("h")}, 0},
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("h")}, 8},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("ocap"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("h"), 0},
									0,
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("h")}, 8},
								},
							},
							[]any{
								alSym("obytes"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("shl"), alSym("ocap"), 4}, 16},
							},
							[]any{
								alSym("nbytes"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("h"), 0},
									4096,
									[]any{alSym("shl"), alSym("obytes"), 1},
								},
							},
							[]any{
								alSym("m"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("mmap"), 0, alSym("nbytes"), 3, 34, -1, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("h"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), alSym("m")},
									[]any{alSym("i64->ptr"), alSym("h")},
									[]any{
										alSym("+"),
										[]any{
											alSym("shl"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("h")}, 0},
											4,
										},
										16,
									},
								},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("h"), alSym("obytes")},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("m")},
							8,
							[]any{alSym("-"), []any{alSym("shr"), alSym("nbytes"), 4}, 1},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 24, alSym("m")},
						[]any{alSym("set!"), alSym("h"), alSym("m")},
					},
				},
				[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 208, 1},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 144, 1},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("h")}, 0},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("h")},
						0,
						[]any{alSym("+"), alSym("n"), 1},
					},
					[]any{alSym("call-void"), "rt_acr_theap_up", alSym("h"), alSym("n"), alSym("dl"), alSym("act")},
				},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_timer_update_locked",
			[]any{
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("act"), alSym("i64")},
				[]any{alSym("dl"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("h"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 24},
					},
					[]any{
						alSym("i"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 136},
					},
					[]any{
						alSym("old"),
						alSym("i64"),
						[]any{
							alSym("loadx"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("h")},
							[]any{alSym("shl"), alSym("i"), 1},
							8,
							16,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("dl"), alSym("old")},
					[]any{alSym("call-void"), "rt_acr_theap_up", alSym("h"), alSym("i"), alSym("dl"), alSym("act")},
					[]any{
						alSym("call-void"),
						"rt_acr_theap_down",
						alSym("h"),
						alSym("i"),
						alSym("dl"),
						alSym("act"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_timer_remove_locked",
			[]any{[]any{alSym("w"), alSym("i64")}, []any{alSym("act"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 144},
					0,
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("h"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 24},
					},
					[]any{
						alSym("i"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 136},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("h"), 0},
						[]any{
							alSym("u>="),
							alSym("i"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("h")}, 0},
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("loadx"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("h")},
								[]any{alSym("shl"), alSym("i"), 1},
								8,
								24,
							},
							alSym("act"),
						},
					},
					[]any{alSym("progn"), []any{alSym("sys-void"), alSym("exit_group"), 125}, []any{alSym("ret")}},
				},
				[]any{alSym("call-void"), "rt_acr_theap_delete", alSym("h"), alSym("i")},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 144, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 136, 0},
				[]any{alSym("call-void"), "rt_acr_desc_release", alSym("act")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_runq_dec_locked",
			[]any{[]any{alSym("w"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("l"),
						alSym("i64"),
						[]any{
							alSym("-"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 152},
							alSym("n"),
						},
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 152, alSym("l")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("l"), 0},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("w")},
						160,
						[]any{
							alSym("+"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 160},
							1,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_pop_ready",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("w")}},
					[]any{
						alSym("sim"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 184},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sim"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("act"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("wp"), 80}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("act"), 0},
							[]any{alSym("store"), alSym("i64"), alSym("wp"), 80, 0},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("act"), []any{alSym("load"), alSym("i64"), alSym("wp"), 8}},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("act"), 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("nxt"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 56},
											},
										},
										[]any{alSym("store"), alSym("i64"), alSym("wp"), 8, alSym("nxt")},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("wp"),
											152,
											[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("wp"), 152}, 1},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("wp"), 152}, 0},
											[]any{
												alSym("store-rel"),
												alSym("i64"),
												alSym("wp"),
												160,
												[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("wp"), 160}, 1},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("nxt"), 0},
											[]any{alSym("store"), alSym("i64"), alSym("wp"), 16, 0},
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("act"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 56, 0},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 1},
							},
						},
						[]any{alSym("ret"), alSym("act")},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("rn"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("wp"), 80}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("rn"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i64"), alSym("wp"), 80, 0},
							[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("w"), alSym("rn")},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("head"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("wp"), 8}}},
					[]any{alSym("if"), []any{alSym("=="), alSym("head"), 0}, []any{alSym("ret"), 0}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("qlen"), alSym("i64"), 0}, []any{alSym("cur"), alSym("i64"), alSym("head")}},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("cur"), 0},
							[]any{alSym("set!"), alSym("qlen"), []any{alSym("+"), alSym("qlen"), 1}},
							[]any{
								alSym("set!"),
								alSym("cur"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 56},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("pick"),
									alSym("i64"),
									[]any{alSym("urem"), []any{alSym("call"), "rt_acr_sim_rand"}, alSym("qlen")},
								},
								[]any{alSym("prev"), alSym("i64"), 0},
							},
							[]any{alSym("set!"), alSym("cur"), alSym("head")},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("pick"), 0},
								[]any{alSym("set!"), alSym("prev"), alSym("cur")},
								[]any{
									alSym("set!"),
									alSym("cur"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 56},
								},
								[]any{alSym("set!"), alSym("pick"), []any{alSym("-"), alSym("pick"), 1}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("nxt"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 56},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("prev"), 0},
									[]any{alSym("store"), alSym("i64"), alSym("wp"), 8, alSym("nxt")},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 56, alSym("nxt")},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("wp"),
									152,
									[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("wp"), 152}, 1},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("wp"), 152}, 0},
									[]any{
										alSym("store-rel"),
										alSym("i64"),
										alSym("wp"),
										160,
										[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("wp"), 160}, 1},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("wp"), 16}, alSym("cur")},
									[]any{alSym("store"), alSym("i64"), alSym("wp"), 16, alSym("prev")},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 56, 0},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16, 1},
								[]any{alSym("ret"), alSym("cur")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_wake_sleeping_peer",
			[]any{[]any{alSym("skip_w"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_steal_enabled"}},
						0,
					},
					0,
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("ql"),
						alSym("i64"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("skip_w")}, 152},
					},
				},
				[]any{alSym("if"), []any{alSym("<="), alSym("ql"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("ql"), 2},
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("ql"), 256},
							[]any{alSym("!="), []any{alSym("and"), alSym("ql"), 255}, 0},
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("fence")},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_idle_sleepers"}},
									0,
								},
								0,
							},
							[]any{alSym("ret")},
						},
					},
				},
			},
			[]any{alSym("tailcall"), "rt_acr_signal_sleeping_peer", alSym("skip_w")},
		},
		[]any{
			alSym("routine"),
			"rt_acr_wake_sleeping_peer_io",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_steal_enabled"}},
						0,
					},
					0,
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("ql"),
						alSym("i64"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 152},
					},
				},
				[]any{alSym("if"), []any{alSym("<="), alSym("ql"), 0}, []any{alSym("ret")}},
				[]any{alSym("fence")},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_idle_sleepers"}},
							0,
						},
						0,
					},
					[]any{alSym("tailcall"), "rt_acr_signal_sleeping_peer", alSym("w")},
				},
				[]any{alSym("if"), []any{alSym("<="), alSym("ql"), 1}, []any{alSym("ret")}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("ep"),
						alSym("i64"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 160},
					},
					[]any{
						alSym("slot"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48},
							124120,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						alSym("ep"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0, alSym("ep")},
						[]any{alSym("ret")},
					},
				},
			},
			[]any{alSym("tailcall"), "rt_acr_wake_sleeping_peer", alSym("w")},
		},
		[]any{
			alSym("routine"),
			"rt_acr_signal_sleeping_peer",
			[]any{[]any{alSym("skip_w"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("nw"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nworkers"}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("<="), alSym("nw"), 1}, []any{alSym("ret")}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("warr"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_workers_ptr"}},
								0,
							},
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("warr"), 0}, []any{alSym("ret")}},
					[]any{alSym("fence")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("base_id"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("skip_w")}, 72},
							},
							[]any{alSym("k"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), []any{alSym("-"), alSym("nw"), 1}},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("pid"),
										alSym("i64"),
										[]any{
											alSym("urem"),
											[]any{alSym("+"), []any{alSym("+"), alSym("base_id"), 1}, alSym("k")},
											alSym("nw"),
										},
									},
									[]any{
										alSym("peer"),
										alSym("i64"),
										[]any{alSym("+"), alSym("warr"), []any{alSym("*"), alSym("pid"), 192}},
									},
									[]any{
										alSym("wk"),
										alSym("i64"),
										[]any{alSym("call"), "rt_acr_claim_worker_wake_ex", alSym("peer")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("wk"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_acr_signal_worker", alSym("peer"), alSym("wk")},
										[]any{alSym("ret")},
									},
								},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_peer_runnext_locked",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("nw"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nworkers"}},
							0,
						},
					},
					[]any{
						alSym("warr"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_workers_ptr"}},
							0,
						},
					},
					[]any{alSym("k"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<="), alSym("nw"), 1}, []any{alSym("=="), alSym("warr"), 0}},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("k"), alSym("nw")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("peer"),
								alSym("i64"),
								[]any{alSym("+"), alSym("warr"), []any{alSym("*"), alSym("k"), 192}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("peer"), alSym("w")},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_spin_lock", alSym("peer")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rn"),
											alSym("i64"),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 80},
										},
									},
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("peer")},
									[]any{alSym("if"), []any{alSym("!="), alSym("rn"), 0}, []any{alSym("ret"), 1}},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_rn_tag",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("ret"),
				[]any{
					alSym("or"),
					[]any{
						alSym("shl"),
						[]any{
							alSym("+"),
							[]any{
								alSym("shl"),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 144},
								7,
							},
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 120},
						},
						1,
					},
					1,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_try_steal",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_steal_enabled"}},
						0,
					},
					0,
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("nw_s"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nworkers"}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("<="), alSym("nw_s"), 1}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("wid"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72},
						},
						[]any{
							alSym("warr_s"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_workers_ptr"}},
								0,
							},
						},
						[]any{
							alSym("stc"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48},
						},
						[]any{alSym("seen"), alSym("i64"), 0},
						[]any{alSym("k"), alSym("i64"), 0},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("warr_s"), 0}, []any{alSym("ret"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), []any{alSym("-"), alSym("nw_s"), 1}},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("vid"),
									alSym("i64"),
									[]any{
										alSym("urem"),
										[]any{alSym("+"), []any{alSym("+"), alSym("wid"), 1}, alSym("k")},
										alSym("nw_s"),
									},
								},
								[]any{
									alSym("victim"),
									alSym("i64"),
									[]any{alSym("+"), alSym("warr_s"), []any{alSym("*"), alSym("vid"), 192}},
								},
								[]any{
									alSym("vlen"),
									alSym("i64"),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("victim")}, 152},
								},
								[]any{
									alSym("vrn_h"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("vlen"), 0},
										0,
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("victim")}, 80},
									},
								},
								[]any{
									alSym("snap"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("+"), alSym("stc"), 123008}, []any{alSym("shl"), alSym("vid"), 4}},
								},
								[]any{
									alSym("go"),
									alSym("i64"),
									[]any{alSym("if"), []any{alSym(">="), alSym("vlen"), 256}, 1, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("vlen"), 0},
								[]any{alSym("set!"), alSym("seen"), []any{alSym("or"), alSym("seen"), 1}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("victim")}, 176},
									0,
								},
								[]any{alSym("set!"), alSym("seen"), []any{alSym("or"), alSym("seen"), 2}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("or"), []any{alSym(">"), alSym("vlen"), 0}, []any{alSym("!="), alSym("vrn_h"), 0}},
									[]any{alSym("=="), alSym("go"), 0},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("tag"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym(">"), alSym("vlen"), 0},
												[]any{
													alSym("shl"),
													[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("victim")}, 160},
													1,
												},
												[]any{alSym("call"), "rt_acr_rn_tag", alSym("victim")},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											alSym("tag"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("snap")}, 0},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("snap")}, 0, alSym("tag")},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("snap")}, 8, 0},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("vrn_h"), 0},
												[]any{alSym("set!"), alSym("seen"), []any{alSym("or"), alSym("seen"), 2}},
											},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_acr_clock_now", alSym("stc")}},
												[]any{
													alSym("t0"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("snap")}, 8},
												},
											},
											[]any{alSym("set!"), alSym("seen"), []any{alSym("or"), alSym("seen"), 1}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("t0"), 0},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("snap")},
													8,
													[]any{alSym("if"), []any{alSym("=="), alSym("now"), 0}, 1, alSym("now")},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("or"),
														[]any{alSym("<"), alSym("now"), alSym("t0")},
														[]any{alSym(">="), []any{alSym("-"), alSym("now"), alSym("t0")}, 200000},
													},
													[]any{alSym("set!"), alSym("go"), 1},
												},
											},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("go"), 0},
									[]any{
										alSym("or"),
										[]any{
											alSym("!="),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("victim")}, 8},
											0,
										},
										[]any{
											alSym("!="),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("victim")}, 80},
											0,
										},
									},
									[]any{
										alSym("=="),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("victim")}, 0},
										0,
									},
								},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("old_lk"), alSym("i64")}, []any{alSym("got_lk"), alSym("b1")}},
									[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("victim")}, 0, 0, 1},
									[]any{
										alSym("if"),
										alSym("got_lk"),
										[]any{
											alSym("let*"),
											[]any{
												[]any{alSym("cur"), alSym("i64"), 0},
												[]any{alSym("prev"), alSym("i64"), 0},
												[]any{
													alSym("want"),
													alSym("i64"),
													[]any{
														alSym("shr"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("victim")}, 152},
														1,
													},
												},
												[]any{
													alSym("lim"),
													alSym("i64"),
													[]any{
														alSym("if"),
														[]any{alSym("<"), alSym("want"), 1},
														1,
														[]any{alSym("if"), []any{alSym(">"), alSym("want"), 32}, 32, alSym("want")},
													},
												},
												[]any{alSym("got"), alSym("i64"), 0},
												[]any{alSym("scanned"), alSym("i64"), 0},
												[]any{alSym("first"), alSym("i64"), 0},
												[]any{alSym("last"), alSym("i64"), 0},
											},
											[]any{
												alSym("set!"),
												alSym("cur"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("victim")}, 8},
											},
											[]any{
												alSym("while"),
												[]any{
													alSym("and"),
													[]any{alSym("!="), alSym("cur"), 0},
													[]any{alSym("<"), alSym("got"), alSym("lim")},
													[]any{alSym("<"), alSym("scanned"), 64},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("vnxt"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 56},
														},
													},
													[]any{alSym("set!"), alSym("scanned"), []any{alSym("+"), alSym("scanned"), 1}},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{
																alSym("=="),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
																0,
															},
															[]any{
																alSym("=="),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 144},
																0,
															},
														},
														[]any{
															alSym("progn"),
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("prev"), 0},
																[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("victim")}, 8, alSym("vnxt")},
																[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 56, alSym("vnxt")},
															},
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("vnxt"), 0},
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), alSym("victim")},
																	16,
																	alSym("prev"),
																},
															},
															[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8, alSym("wid")},
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("first"), 0},
																[]any{alSym("set!"), alSym("first"), alSym("cur")},
																[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("last")}, 56, alSym("cur")},
															},
															[]any{alSym("set!"), alSym("last"), alSym("cur")},
															[]any{alSym("set!"), alSym("got"), []any{alSym("+"), alSym("got"), 1}},
														},
														[]any{alSym("set!"), alSym("prev"), alSym("cur")},
													},
													[]any{alSym("set!"), alSym("cur"), alSym("vnxt")},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym(">"), alSym("got"), 0},
												[]any{
													alSym("progn"),
													[]any{alSym("call-void"), "rt_acr_runq_dec_locked", alSym("victim"), alSym("got")},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("last")}, 56, 0},
													[]any{alSym("call-void"), "rt_spin_unlock", alSym("victim")},
													[]any{
														alSym("xadd"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("victim")},
														56,
														[]any{alSym("-"), 0, alSym("got")},
													},
													[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 56, alSym("got")},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("snap")}, 8, 0},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("first")}, 16, 1},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("rest"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("first")}, 56},
															},
														},
														[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("first")}, 56, 0},
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("rest"), 0},
															[]any{
																alSym("progn"),
																[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
																[]any{
																	alSym("while"),
																	[]any{alSym("!="), alSym("rest"), 0},
																	[]any{
																		alSym("let"),
																		[]any{
																			[]any{
																				alSym("rn"),
																				alSym("i64"),
																				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rest")}, 56},
																			},
																		},
																		[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("w"), alSym("rest")},
																		[]any{alSym("set!"), alSym("rest"), alSym("rn")},
																	},
																},
																[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
																[]any{alSym("call-void"), "rt_acr_wake_sleeping_peer", alSym("w")},
															},
														},
													},
													[]any{alSym("ret"), alSym("first")},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("vrn"),
															alSym("i64"),
															[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("victim")}, 80},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("!="), alSym("vrn"), 0},
															[]any{
																alSym("=="),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vrn")}, 16},
																0,
															},
															[]any{
																alSym("=="),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vrn")}, 144},
																0,
															},
															[]any{
																alSym("=="),
																[]any{alSym("call"), "rt_acr_rn_tag", alSym("victim")},
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("snap")}, 0},
															},
														},
														[]any{
															alSym("let-mv"),
															[]any{[]any{alSym("_old_rn"), alSym("i64")}, []any{alSym("rn_ok"), alSym("b1")}},
															[]any{
																alSym("cas"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), alSym("victim")},
																80,
																alSym("vrn"),
																0,
															},
															[]any{
																alSym("if"),
																alSym("rn_ok"),
																[]any{
																	alSym("progn"),
																	[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vrn")}, 8, alSym("wid")},
																	[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vrn")}, 56, 0},
																	[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vrn")}, 16, 1},
																	[]any{alSym("call-void"), "rt_spin_unlock", alSym("victim")},
																	[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("victim")}, 56, -1},
																	[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 56, 1},
																	[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("snap")}, 8, 0},
																	[]any{alSym("ret"), alSym("vrn")},
																},
																[]any{alSym("call-void"), "rt_spin_unlock", alSym("victim")},
															},
														},
														[]any{alSym("call-void"), "rt_spin_unlock", alSym("victim")},
													},
												},
											},
										},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 168, alSym("seen")},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_claim_worker_wake_ex",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("wp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("w")}},
					[]any{alSym("sf"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("wp"), 176}},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("sf"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sf"), 1},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("_old"), alSym("i64")}, []any{alSym("claimed"), alSym("b1")}},
						[]any{alSym("cas"), alSym("i64"), alSym("wp"), 176, 1, 0},
						[]any{
							alSym("if"),
							alSym("claimed"),
							[]any{
								alSym("progn"),
								[]any{alSym("xadd"), alSym("i64"), alSym("wp"), 32, 1},
								[]any{alSym("ret"), 1},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sf"), 2},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("_old2"), alSym("i64")}, []any{alSym("claimed2"), alSym("b1")}},
						[]any{alSym("cas"), alSym("i64"), alSym("wp"), 176, 2, 0},
						[]any{
							alSym("if"),
							alSym("claimed2"),
							[]any{
								alSym("progn"),
								[]any{alSym("xadd"), alSym("i64"), alSym("wp"), 32, 1},
								[]any{alSym("ret"), 2},
							},
						},
					},
				},
			},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_acr_claim_worker_wake",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("k"), alSym("i64"), []any{alSym("call"), "rt_acr_claim_worker_wake_ex", alSym("w")}}},
				[]any{alSym("ret"), []any{alSym("if"), []any{alSym("!="), alSym("k"), 0}, 1, 0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_shard_has_waiters",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("shs"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_wshards"}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("shs"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("wid"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72},
						},
						[]any{
							alSym("nsh"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_nwshards"}},
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("wid"), 0},
							[]any{alSym(">="), alSym("wid"), alSym("nsh")},
						},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sh"),
								alSym("i64"),
								[]any{alSym("+"), alSym("shs"), []any{alSym("shl"), alSym("wid"), 7}},
							},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{
										alSym(">"),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 32},
										0,
									},
									[]any{
										alSym("!="),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 48},
										0,
									},
								},
								1,
								0,
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_kick_worker",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("shs"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_wshards"}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("shs"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("wid"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72},
						},
						[]any{
							alSym("nsh"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_nwshards"}},
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("wid"), 0},
							[]any{alSym(">="), alSym("wid"), alSym("nsh")},
						},
						[]any{alSym("ret")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("evfd"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("shs"), []any{alSym("shl"), alSym("wid"), 7}}},
									16,
								},
							},
							[]any{alSym("one"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("evfd"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("one")}, 0, 1},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rc"),
											alSym("i64"),
											[]any{alSym("sys"), alSym("write"), alSym("evfd"), alSym("one"), 8},
										},
									},
									[]any{
										alSym("while"),
										[]any{alSym("=="), alSym("rc"), -4},
										[]any{
											alSym("set!"),
											alSym("rc"),
											[]any{alSym("sys"), alSym("write"), alSym("evfd"), alSym("one"), 8},
										},
									},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_signal_worker",
			[]any{[]any{alSym("w"), alSym("i64")}, []any{alSym("kind"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("kind"), 1},
				[]any{alSym("sys-void"), alSym("futex"), []any{alSym("+"), alSym("w"), 32}, 129, 1, 0, 0, 0},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("kind"), 2},
					[]any{alSym("call-void"), "rt_acr_reactor_kick_worker", alSym("w")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_wake_local_io",
			[]any{
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("wid"), alSym("i64")},
				[]any{alSym("act"), alSym("i64")},
				[]any{alSym("waiter"), alSym("i64")},
				[]any{alSym("take"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{
						alSym("!="),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 8},
						alSym("wid"),
					},
					[]any{
						alSym("!="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16},
						5,
					},
				},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
					[]any{alSym("ret"), 0},
				},
			},
			[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("waiter")}, 56, 1},
			[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 216, 1},
			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, 0},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), alSym("act")},
				16,
				[]any{alSym("if"), []any{alSym("!="), alSym("take"), 0}, 1, 0},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("take"), 0},
				[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("w"), alSym("act")},
			},
			[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
			[]any{alSym("ret"), []any{alSym("if"), []any{alSym("!="), alSym("take"), 0}, 2, 1}},
		},
		[]any{
			alSym("routine"),
			"rt_acr_wake_batch_on_worker",
			[]any{
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("wlist"), alSym("i64")},
				[]any{alSym("take_first"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("warr"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_workers_ptr"}},
							0,
						},
					},
					[]any{
						alSym("wid"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72},
					},
					[]any{alSym("first_act"), alSym("i64"), 0},
					[]any{alSym("pushed_w"), alSym("i64"), 0},
					[]any{alSym("cur"), alSym("i64"), alSym("wlist")},
					[]any{alSym("rest_head"), alSym("i64"), 0},
					[]any{alSym("rest_tail"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("cur"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("nxt"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
							},
							[]any{
								alSym("act"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 40},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("act"), 0},
								[]any{
									alSym("=="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 8},
									alSym("wid"),
								},
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16},
									5,
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("take"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("=="), alSym("first_act"), 0},
												[]any{alSym("!="), alSym("take_first"), 0},
											},
											1,
											0,
										},
									},
								},
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 56, 1},
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 216, 1},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, 0},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, alSym("take")},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("take"), 0},
									[]any{alSym("set!"), alSym("first_act"), alSym("act")},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("w"), alSym("act")},
										[]any{alSym("set!"), alSym("pushed_w"), 1},
									},
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0, 0},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("rest_tail"), 0},
									[]any{alSym("set!"), alSym("rest_head"), alSym("cur")},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("rest_tail")},
										0,
										alSym("cur"),
									},
								},
								[]any{alSym("set!"), alSym("rest_tail"), alSym("cur")},
							},
						},
						[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
					},
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
				[]any{alSym("set!"), alSym("cur"), alSym("rest_head")},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("cur"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("nxt"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
							},
							[]any{
								alSym("act"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 40},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("act"), 0},
								[]any{
									alSym("=="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 8},
									alSym("wid"),
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("local"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_acr_wake_local_io",
											alSym("w"),
											alSym("wid"),
											alSym("act"),
											alSym("cur"),
											[]any{alSym("if"), []any{alSym("=="), alSym("first_act"), 0}, alSym("take_first"), 0},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("local"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("local"), 2},
											[]any{alSym("set!"), alSym("first_act"), alSym("act")},
											[]any{alSym("set!"), alSym("pushed_w"), 1},
										},
										[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
										[]any{alSym("continue")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("act"), 0},
							[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 208, 1},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0, 0},
						[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 56, 1},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("act"), 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("mlk"), alSym("i64"), []any{alSym("+"), alSym("act"), 64}}},
								[]any{alSym("call-void"), "rt_spin_lock", alSym("mlk")},
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 216, 1},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("widx"),
											alSym("i64"),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 8},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("widx"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
											[]any{alSym("sys-void"), alSym("futex"), []any{alSym("+"), alSym("act"), 216}, 129, 1, 0, 0, 0},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("ow"), alSym("i64"), 0},
												[]any{alSym("taken"), alSym("i64"), 0},
												[]any{alSym("need_wake"), alSym("i64"), 0},
												[]any{alSym("wake_peer"), alSym("i64"), 0},
											},
											[]any{
												alSym("while"),
												[]any{alSym("=="), 1, 1},
												[]any{
													alSym("set!"),
													alSym("ow"),
													[]any{alSym("+"), alSym("warr"), []any{alSym("*"), alSym("widx"), 192}},
												},
												[]any{alSym("call-void"), "rt_spin_lock", alSym("ow")},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("widx2"),
															alSym("i64"),
															[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 8},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("widx2"), alSym("widx")},
														[]any{
															alSym("progn"),
															[]any{
																alSym("if"),
																[]any{
																	alSym("=="),
																	[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16},
																	5,
																},
																[]any{
																	alSym("progn"),
																	[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, 0},
																	[]any{
																		alSym("if"),
																		[]any{
																			alSym("and"),
																			[]any{alSym("!="), alSym("ow"), alSym("w")},
																			[]any{
																				alSym("=="),
																				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 144},
																				0,
																			},
																		},
																		[]any{
																			alSym("progn"),
																			[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 8, alSym("wid")},
																			[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ow")}, 56, -1},
																			[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 56, 1},
																			[]any{alSym("call-void"), "rt_spin_unlock", alSym("ow")},
																			[]any{alSym("set!"), alSym("ow"), alSym("w")},
																			[]any{alSym("call-void"), "rt_spin_lock", alSym("ow")},
																		},
																	},
																	[]any{
																		alSym("if"),
																		[]any{
																			alSym("and"),
																			[]any{alSym("=="), alSym("ow"), alSym("w")},
																			[]any{alSym("!="), alSym("take_first"), 0},
																			[]any{alSym("=="), alSym("first_act"), 0},
																		},
																		[]any{
																			alSym("progn"),
																			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 1},
																			[]any{alSym("set!"), alSym("first_act"), alSym("act")},
																			[]any{alSym("set!"), alSym("taken"), 1},
																		},
																		[]any{
																			alSym("progn"),
																			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 0},
																			[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("ow"), alSym("act")},
																			[]any{
																				alSym("if"),
																				[]any{alSym("=="), alSym("ow"), alSym("w")},
																				[]any{alSym("set!"), alSym("pushed_w"), 1},
																				[]any{
																					alSym("progn"),
																					[]any{alSym("set!"), alSym("wake_peer"), 1},
																					[]any{
																						alSym("set!"),
																						alSym("need_wake"),
																						[]any{alSym("call"), "rt_acr_claim_worker_wake_ex", alSym("ow")},
																					},
																					[]any{
																						alSym("if"),
																						[]any{
																							alSym("and"),
																							[]any{alSym("!="), alSym("need_wake"), 0},
																							[]any{
																								alSym("=="),
																								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ow")}, 8},
																								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ow")}, 16},
																							},
																						},
																						[]any{alSym("set!"), alSym("wake_peer"), 0},
																					},
																				},
																			},
																		},
																	},
																},
															},
															[]any{alSym("call-void"), "rt_spin_unlock", alSym("ow")},
															[]any{alSym("break")},
														},
														[]any{
															alSym("progn"),
															[]any{alSym("call-void"), "rt_spin_unlock", alSym("ow")},
															[]any{alSym("set!"), alSym("widx"), alSym("widx2")},
															[]any{alSym("if"), []any{alSym("<"), alSym("widx"), 0}, []any{alSym("break")}},
														},
													},
												},
											},
											[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("need_wake"), 0},
												[]any{alSym("call-void"), "rt_acr_signal_worker", alSym("ow"), alSym("need_wake")},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("wake_peer"), 0},
												[]any{alSym("call-void"), "rt_acr_wake_sleeping_peer", alSym("ow")},
											},
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("act"), 0},
							[]any{alSym("call-void"), "rt_acr_desc_release", alSym("act")},
						},
						[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("pushed_w"), 0},
					[]any{alSym("call-void"), "rt_acr_wake_sleeping_peer_io", alSym("w")},
				},
				[]any{alSym("ret"), alSym("first_act")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_no_thp_main",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("linux-kernel"),
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 123000}},
						0,
						1,
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{
								alSym("=="),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_opt_sbworker"}},
									0,
								},
								0,
							},
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
								[]any{
									alSym("rb"),
									alSym("i64"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_base"}},
										0,
									},
								},
								[]any{
									alSym("re"),
									alSym("i64"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_nur_rsv_end"}},
										0,
									},
								},
								[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
								[]any{alSym("oe"), alSym("i64"), []any{alSym("tc-load"), alSym("old-end")}},
								[]any{alSym("as"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-start")}},
								[]any{alSym("ae"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-end")}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("rb"), 0},
									[]any{alSym("=="), alSym("rb"), alSym("ns")},
									[]any{alSym("u>"), alSym("re"), alSym("rb")},
								},
								[]any{
									alSym("sys-void"),
									alSym("madvise"),
									alSym("rb"),
									[]any{alSym("-"), alSym("re"), alSym("rb")},
									15,
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("as"), 1}, 0},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("sb"), alSym("i64"), []any{alSym("and"), alSym("as"), -2}},
										[]any{alSym("rr"), alSym("i64"), []any{alSym("-"), alSym("ae"), alSym("sb")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym("!="), alSym("os"), 0}, []any{alSym("u>"), alSym("rr"), 0}},
										[]any{alSym("sys-void"), alSym("madvise"), alSym("os"), alSym("rr"), 15},
									},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym("!="), alSym("sb"), 0}, []any{alSym("u>"), alSym("rr"), 0}},
										[]any{alSym("sys-void"), alSym("madvise"), alSym("sb"), alSym("rr"), 15},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("os"), 0},
										[]any{alSym("u>"), alSym("oe"), alSym("os")},
									},
									[]any{
										alSym("sys-void"),
										alSym("madvise"),
										alSym("os"),
										[]any{alSym("-"), alSym("oe"), alSym("os")},
										15,
									},
								},
							},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_ensure_main",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("mp"), alSym("i64"), []any{alSym("sym-addr"), "acr_main_act"}},
					[]any{
						alSym("cur"),
						alSym("i64"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mp")}, 0},
					},
				},
				[]any{alSym("if"), []any{alSym("!="), alSym("cur"), 0}, []any{alSym("ret"), alSym("cur")}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_main_lock"}}},
					[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mp")}, 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("cur"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
							[]any{alSym("ret"), alSym("cur")},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("act"), alSym("i64"), []any{alSym("call"), "rt_acr_desc_alloc"}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("act"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
								[]any{alSym("call-void"), "rt_gc_oom"},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("ap"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("act")}}},
							[]any{alSym("store"), alSym("i64"), alSym("ap"), 0, 1},
							[]any{alSym("store"), alSym("i64"), alSym("ap"), 8, -1},
							[]any{alSym("store"), alSym("i64"), alSym("ap"), 16, 7},
							[]any{alSym("store"), alSym("i64"), alSym("ap"), 32, 0},
							[]any{alSym("store-rel"), alSym("i64"), alSym("ap"), 88, 1},
							[]any{alSym("store"), alSym("val"), alSym("ap"), 104, []any{nil}},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("tk"), alSym("i64"), []any{alSym("tc-load"), alSym("thread-kind")}}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("tk"), 4294967295}, 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("nid"),
											alSym("i64"),
											[]any{
												alSym("load-acq"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
												0,
											},
										},
									},
									[]any{
										alSym("tc-store"),
										alSym("thread-kind"),
										[]any{alSym("or"), []any{alSym("shl"), alSym("nid"), 32}, 1},
									},
								},
							},
						},
						[]any{alSym("call-void"), "rt_acr_tbl_insert", alSym("act")},
						[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mp")}, 0, alSym("act")},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
						[]any{alSym("call-void"), "rt_acr_no_thp_main"},
						[]any{alSym("ret"), alSym("act")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_current_actor",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{
						alSym("act"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122888}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("!="), alSym("act"), 0}, []any{alSym("ret"), alSym("act")}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{
							alSym("!="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122896}},
								0,
							},
							0,
						},
						[]any{
							alSym("and"),
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("thread-kind")}, 0},
							[]any{
								alSym("!="),
								[]any{alSym("and"), []any{alSym("tc-load"), alSym("thread-kind")}, 4294967295},
								1,
							},
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_not_actor"}},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{alSym("tailcall"), "rt_acr_ensure_main"},
			},
		},
	}
}

// Return Alien-S v2 routines for message delivery, off-stack reaping, worker scheduling loop,
// lazy scheduler startup, green-actor entry/catch, and preemption slow path.
// local
func xaAcrRtSchedRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_pool_pop",
			[]any{[]any{alSym("w"), alSym("i64")}, []any{alSym("ssz"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64"), alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("phead"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 128},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("phead"), 0},
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("phead"), 122960}},
								0,
							},
							alSym("ssz"),
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("pcnt"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 136},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("w")},
							128,
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("phead"), 122944}},
								0,
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("pcnt"), 0},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("w")},
								136,
								[]any{alSym("-"), alSym("pcnt"), 1},
							},
						},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
						[]any{
							alSym("ret"),
							alSym("phead"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("phead"), 122952}},
								0,
							},
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("phead"), 122968}},
								0,
							},
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("phead"), 122976}},
								0,
							},
						},
					},
				},
			},
			[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
			[]any{alSym("ret"), 0, 0, 0, 0},
		},
		[]any{
			alSym("routine"),
			"rt_acr_init_tc",
			[]any{
				[]any{alSym("act"), alSym("i64")},
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("rb"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("tc"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 32},
					},
					[]any{
						alSym("stk"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40},
					},
					[]any{
						alSym("ssz"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 48},
					},
					[]any{
						alSym("slab_on"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_enabled"}},
							0,
						},
					},
					[]any{
						alSym("top"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("slab_on"), 0},
							alSym("tc"),
							[]any{alSym("+"), []any{alSym("+"), alSym("stk"), alSym("ssz")}, 2560},
						},
					},
					[]any{alSym("tp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("tc")}},
					[]any{
						alSym("nsz"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nursery_bytes"}},
							0,
						},
					},
					[]any{
						alSym("guard_off"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_guard_bytes"}},
							0,
						},
					},
					[]any{
						alSym("nid"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
							0,
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63392}},
					0,
					0,
				},
				[]any{alSym("store"), alSym("i64"), alSym("tp"), 0, alSym("tc")},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("tp"),
					8,
					[]any{
						alSym("or"),
						[]any{alSym("shl"), alSym("nid"), 32},
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 0},
							4294967295,
						},
					},
				},
				[]any{alSym("store"), alSym("i64"), alSym("tp"), 16, alSym("ns")},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("tp"),
					24,
					[]any{alSym("+"), alSym("ns"), alSym("nsz")},
				},
				[]any{alSym("store"), alSym("i64"), alSym("tp"), 32, alSym("nsz")},
				[]any{alSym("store"), alSym("i64"), alSym("tp"), 80, alSym("nsz")},
				[]any{alSym("store"), alSym("i64"), alSym("tp"), 120, alSym("rb")},
				[]any{alSym("store"), alSym("i64"), alSym("tp"), 136, 512},
				[]any{alSym("store"), alSym("val"), alSym("tp"), 232, []any{nil}},
				[]any{alSym("store"), alSym("val"), alSym("tp"), 240, []any{nil}},
				[]any{alSym("store"), alSym("val"), alSym("tp"), 248, []any{nil}},
				[]any{alSym("store"), alSym("val"), alSym("tp"), 256, []any{nil}},
				[]any{alSym("store"), alSym("i64"), alSym("tp"), 272, 1},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("tp"),
					504,
					[]any{alSym("+"), alSym("stk"), alSym("guard_off")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122880}},
					0,
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slice_budget"}},
						0,
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122888}},
					0,
					alSym("act"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122896}},
					0,
					alSym("w"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122904}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122912}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122920}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122928}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122936}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122944}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122952}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122960}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122968}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122976}},
					0,
					0,
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("call"),
						"rt_acr_ctx_init_frame",
						alSym("top"),
						[]any{alSym("sym-addr"), "rt_acr_actor_entry"},
						alSym("ns"),
						[]any{alSym("+"), alSym("ns"), alSym("nsz")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_deliver_msg",
			[]any{
				[]any{alSym("act"), alSym("i64")},
				[]any{alSym("payload"), alSym("i64")},
				[]any{alSym("immediate"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("mlk"), alSym("i64"), []any{alSym("+"), alSym("act"), 64}},
					[]any{alSym("notify"), alSym("i64"), 0},
					[]any{alSym("can_direct"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mlk")}, 0, 1},
						0,
					},
					[]any{alSym("call-void"), "rt_spin_lock", alSym("mlk")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 88},
						0,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mlk")}, 0, 0},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("mlen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 168},
						},
						[]any{
							alSym("plen"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 112},
									0,
								},
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 224},
								0,
							},
						},
						[]any{
							alSym("mcap"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_max_mbox"}},
								0,
							},
						},
						[]any{alSym("tot"), alSym("i64"), []any{alSym("+"), alSym("mlen"), alSym("plen")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), []any{alSym("+"), alSym("tot"), 1}, alSym("mcap")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("dlen"), alSym("i64"), 0}},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("tot"), alSym("mcap")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("btc0"),
											alSym("i64"),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 32},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("btc0"), 0},
											[]any{
												alSym("!="),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("btc0"), 122960}},
													0,
												},
												0,
											},
										},
										[]any{alSym("set!"), alSym("dlen"), 1},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">="), []any{alSym("+"), alSym("tot"), alSym("dlen")}, alSym("mcap")},
								[]any{
									alSym("progn"),
									[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mlk")}, 0, 0},
									[]any{alSym("ret"), -1},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("immediate"), 1},
							[]any{alSym("=="), alSym("mlen"), 0},
							[]any{alSym("=="), alSym("plen"), 0},
							[]any{alSym(">"), alSym("mcap"), 1},
							[]any{
								alSym("=="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16},
								4,
							},
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 144},
								0,
							},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128},
								-2,
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("cur_tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
								[]any{
									alSym("cur_act"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur_tc"), 122888}},
										0,
									},
								},
								[]any{
									alSym("cur_w"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur_tc"), 122896}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("cur_act"), 0},
									[]any{alSym("!="), alSym("cur_w"), 0},
									[]any{
										alSym("=="),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 8},
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 72},
									},
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 80},
										0,
									},
									[]any{
										alSym("=="),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 8},
										0,
									},
									[]any{
										alSym("=="),
										[]any{
											alSym("load-acq"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sim_seed"}},
											0,
										},
										0,
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("btc"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 32},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("btc"), 0},
											[]any{
												alSym("!="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 24},
												0,
											},
											[]any{
												alSym("=="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 248},
												0,
											},
											[]any{
												alSym("=="),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("btc"), 122960}},
													0,
												},
												0,
											},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 0},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("btc"), 122960}},
												0,
												[]any{alSym("xor"), alSym("payload"), 3},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("old_rn"),
														alSym("i64"),
														[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 80, alSym("act")},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("old_rn"), 0},
													[]any{
														alSym("progn"),
														[]any{alSym("call-void"), "rt_spin_lock", alSym("cur_w")},
														[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("cur_w"), alSym("old_rn")},
														[]any{alSym("call-void"), "rt_spin_unlock", alSym("cur_w")},
													},
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("wake_i"),
														alSym("i64"),
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{
																	alSym("=="),
																	[]any{
																		alSym("load-acq"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_idle_nappers"}},
																		0,
																	},
																	0,
																},
																[]any{
																	alSym("!="),
																	[]any{
																		alSym("load-acq"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_idle_sleepers"}},
																		0,
																	},
																	0,
																},
															},
															1,
															0,
														},
													},
												},
												[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mlk")}, 0, 0},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("wake_i"), 0},
													[]any{alSym("call-void"), "rt_acr_signal_sleeping_peer", alSym("cur_w")},
												},
												[]any{alSym("ret"), 1},
											},
										},
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("immediate"), 1},
							[]any{alSym("=="), alSym("mlen"), 0},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("act")},
								200,
								[]any{alSym("xor"), alSym("payload"), 3},
							},
							[]any{
								alSym("if"),
								[]any{alSym("and"), []any{alSym("=="), alSym("plen"), 0}, []any{alSym(">"), alSym("mcap"), 1}},
								[]any{alSym("set!"), alSym("can_direct"), 1},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("tl"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 80},
								},
								[]any{alSym("msg"), alSym("i64"), alSym("payload")},
								[]any{alSym("append_node"), alSym("i64"), 1},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("immediate"), 1},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("wi"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("!="), alSym("tl"), 0},
													[]any{
														alSym("!="),
														[]any{
															alSym("and"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tl")}, 16},
															[]any{alSym("shl"), 1, 59},
														},
														0,
													},
												},
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tl")}, 32},
												256,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("wi"), 256},
										[]any{
											alSym("progn"),
											[]any{
												alSym("storex"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("tl")},
												alSym("wi"),
												8,
												40,
												alSym("payload"),
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("tl")},
												32,
												[]any{alSym("+"), alSym("wi"), 1},
											},
											[]any{alSym("set!"), alSym("append_node"), 0},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("msg"), []any{alSym("call"), "rt_w2p_msg_alloc", 0}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("msg"), 0},
												[]any{
													alSym("progn"),
													[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
													[]any{alSym("ret"), -2},
												},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("msg")},
												16,
												[]any{alSym("shl"), 1, 59},
											},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 24, 0},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 32, 1},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("msg")},
												40,
												alSym("payload"),
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("immediate"), 2},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("c0"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("payload")}, 0},
											},
											[]any{
												alSym("c1"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("payload")}, 8},
											},
											[]any{
												alSym("wi"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("!="), alSym("tl"), 0},
														[]any{
															alSym("!="),
															[]any{
																alSym("and"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tl")}, 16},
																[]any{alSym("shl"), 1, 59},
															},
															0,
														},
													},
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tl")}, 32},
													256,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("<="), alSym("wi"), 253},
											[]any{
												alSym("progn"),
												[]any{
													alSym("storex"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("tl")},
													alSym("wi"),
													8,
													40,
													4,
												},
												[]any{
													alSym("storex"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("tl")},
													[]any{alSym("+"), alSym("wi"), 1},
													8,
													40,
													alSym("c0"),
												},
												[]any{
													alSym("storex"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("tl")},
													[]any{alSym("+"), alSym("wi"), 2},
													8,
													40,
													alSym("c1"),
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("tl")},
													32,
													[]any{alSym("+"), alSym("wi"), 3},
												},
												[]any{alSym("set!"), alSym("append_node"), 0},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("msg"), []any{alSym("call"), "rt_w2p_msg_alloc", 0}},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("msg"), 0},
													[]any{
														alSym("progn"),
														[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
														[]any{alSym("ret"), -2},
													},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("msg")},
													16,
													[]any{alSym("shl"), 1, 59},
												},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 24, 0},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 32, 3},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 40, 4},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 48, alSym("c0")},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 56, alSym("c1")},
											},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("append_node"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 0, 0},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("tl"), 0},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 72, alSym("msg")},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tl")}, 0, alSym("msg")},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 80, alSym("msg")},
								},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("notify"),
						[]any{alSym("if"), []any{alSym("=="), alSym("mlen"), 0}, 1, 0},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("act")},
						168,
						[]any{alSym("+"), alSym("mlen"), 1},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("<"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 8},
						0,
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("notify"), 0},
							[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 152, 1},
						},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("notify"), 0},
								[]any{
									alSym("!="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 120},
									0,
								},
							},
							[]any{alSym("sys-void"), alSym("futex"), []any{alSym("+"), alSym("act"), 152}, 129, 1, 0, 0, 0},
						},
						[]any{alSym("ret"), 1},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16},
						4,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
						[]any{alSym("ret"), 1},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("widx"),
							alSym("i64"),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 8},
						},
						[]any{
							alSym("warr"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_workers_ptr"}},
								0,
							},
						},
						[]any{alSym("cur_tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
						[]any{
							alSym("cur_act"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur_tc"), 122888}},
								0,
							},
						},
						[]any{
							alSym("cur_w"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur_tc"), 122896}},
								0,
							},
						},
						[]any{alSym("w"), alSym("i64"), 0},
						[]any{alSym("need_wake"), alSym("i64"), 0},
						[]any{alSym("wake_peer"), alSym("i64"), 0},
						[]any{alSym("wake_idle"), alSym("i64"), 0},
						[]any{alSym("handoff"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("cur_act"), 0},
							[]any{alSym("!="), alSym("cur_w"), 0},
							[]any{
								alSym("=="),
								alSym("widx"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 72},
							},
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 144},
								0,
							},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128},
								-2,
							},
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 80},
								0,
							},
							[]any{
								alSym("=="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 8},
								0,
							},
							[]any{
								alSym("=="),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sim_seed"}},
									0,
								},
								0,
							},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 0},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("can_direct"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("btc"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 32},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("btc"), 0},
											[]any{
												alSym("!="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 24},
												0,
											},
											[]any{
												alSym("=="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 248},
												0,
											},
											[]any{
												alSym("=="),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("btc"), 122960}},
													0,
												},
												0,
											},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("btc"), 122960}},
												0,
												[]any{alSym("xor"), alSym("payload"), 3},
											},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 200, 0},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 168, 0},
										},
									},
								},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, 0},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 56, 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("old_rn"),
										alSym("i64"),
										[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 80, alSym("act")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("old_rn"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_spin_lock", alSym("cur_w")},
										[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("cur_w"), alSym("old_rn")},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("cur_w")},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("wake_i"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{
													alSym("=="),
													[]any{
														alSym("load-acq"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_idle_nappers"}},
														0,
													},
													0,
												},
												[]any{
													alSym("!="),
													[]any{
														alSym("load-acq"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_idle_sleepers"}},
														0,
													},
													0,
												},
											},
											1,
											0,
										},
									},
								},
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mlk")}, 0, 0},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("wake_i"), 0},
									[]any{alSym("call-void"), "rt_acr_signal_sleeping_peer", alSym("cur_w")},
								},
								[]any{alSym("ret"), 1},
							},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("set!"),
							alSym("w"),
							[]any{alSym("+"), alSym("warr"), []any{alSym("*"), alSym("widx"), 192}},
						},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("widx2"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 8},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("widx2"), alSym("widx")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("timed"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{
														alSym("!="),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 144},
														0,
													},
													[]any{
														alSym("=="),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128},
														-2,
													},
												},
												1,
												0,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("timed"), 0},
											[]any{
												alSym("=="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16},
												4,
											},
										},
										[]any{alSym("call-void"), "rt_acr_timer_remove_locked", alSym("w"), alSym("act")},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16},
											4,
										},
										[]any{
											alSym("progn"),
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 0},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("!="), alSym("can_direct"), 0},
													[]any{alSym("=="), alSym("timed"), 0},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("btc"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 32},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("!="), alSym("btc"), 0},
															[]any{
																alSym("!="),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 24},
																0,
															},
															[]any{
																alSym("=="),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 248},
																0,
															},
															[]any{
																alSym("=="),
																[]any{
																	alSym("load"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("btc"), 122960}},
																	0,
																},
																0,
															},
														},
														[]any{
															alSym("progn"),
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("btc"), 122960}},
																0,
																[]any{alSym("xor"), alSym("payload"), 3},
															},
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 200, 0},
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 168, 0},
														},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("!="), alSym("cur_act"), 0},
													[]any{alSym("!="), alSym("cur_w"), 0},
													[]any{alSym("=="), alSym("timed"), 0},
													[]any{
														alSym("=="),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 80},
														0,
													},
													[]any{
														alSym("=="),
														[]any{
															alSym("load-acq"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sim_seed"}},
															0,
														},
														0,
													},
												},
												[]any{
													alSym("progn"),
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, 0},
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("w"), alSym("cur_w")},
														[]any{
															alSym("progn"),
															[]any{
																alSym("store-rel"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), alSym("act")},
																8,
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 72},
															},
															[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 56, -1},
															[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 56, 1},
															[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
															[]any{alSym("set!"), alSym("w"), alSym("cur_w")},
															[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
														},
													},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 56, 0},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("old_next"),
																alSym("i64"),
																[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 80, alSym("act")},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("old_next"), 0},
															[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("w"), alSym("old_next")},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("!="),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
															0,
														},
														[]any{alSym("set!"), alSym("wake_peer"), 1},
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{
																	alSym("!="),
																	[]any{
																		alSym("load-acq"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_idle_sleepers"}},
																		0,
																	},
																	0,
																},
																[]any{
																	alSym("=="),
																	[]any{
																		alSym("load-acq"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_idle_nappers"}},
																		0,
																	},
																	0,
																},
															},
															[]any{alSym("set!"), alSym("wake_idle"), 1},
														},
													},
													[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0, 0},
													[]any{alSym("set!"), alSym("handoff"), 1},
												},
												[]any{
													alSym("progn"),
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, 0},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("nwk"),
																alSym("i64"),
																[]any{
																	alSym("load-acq"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nworkers"}},
																	0,
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{alSym("=="), alSym("w"), alSym("cur_w")},
																[]any{alSym("!="), alSym("cur_act"), 0},
																[]any{alSym(">"), alSym("nwk"), 1},
																[]any{alSym("=="), alSym("timed"), 0},
															},
															[]any{
																alSym("let*"),
																[]any{
																	[]any{
																		alSym("cidx"),
																		alSym("i64"),
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 72},
																	},
																	[]any{
																		alSym("oidx"),
																		alSym("i64"),
																		[]any{
																			alSym("urem"),
																			[]any{
																				alSym("+"),
																				[]any{alSym("+"), alSym("cidx"), 1},
																				[]any{
																					alSym("urem"),
																					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 0},
																					[]any{alSym("-"), alSym("nwk"), 1},
																				},
																			},
																			alSym("nwk"),
																		},
																	},
																	[]any{
																		alSym("ow"),
																		alSym("i64"),
																		[]any{alSym("+"), alSym("warr"), []any{alSym("*"), alSym("oidx"), 192}},
																	},
																},
																[]any{
																	alSym("store-rel"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), alSym("act")},
																	8,
																	alSym("oidx"),
																},
																[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 56, -1},
																[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ow")}, 56, 1},
																[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
																[]any{alSym("set!"), alSym("w"), alSym("ow")},
																[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
															},
														},
													},
													[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("w"), alSym("act")},
													[]any{
														alSym("if"),
														[]any{
															alSym("!="),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 16},
														},
														[]any{alSym("set!"), alSym("wake_peer"), 1},
													},
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("w"), alSym("cur_w")},
														[]any{
															alSym("set!"),
															alSym("need_wake"),
															[]any{alSym("call"), "rt_acr_claim_worker_wake_ex", alSym("w")},
														},
													},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("handoff"), 0},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
									},
									[]any{alSym("break")},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
									[]any{alSym("set!"), alSym("widx"), alSym("widx2")},
								},
							},
						},
					},
					[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mlk")}, 0, 0},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("need_wake"), 0},
						[]any{alSym("call-void"), "rt_acr_signal_worker", alSym("w"), alSym("need_wake")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), alSym("wake_peer"), 0},
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("handoff"), 0},
								[]any{alSym("=="), alSym("need_wake"), 0},
							},
						},
						[]any{alSym("call-void"), "rt_acr_wake_sleeping_peer", alSym("w")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("wake_idle"), 0},
						[]any{alSym("call-void"), "rt_acr_signal_sleeping_peer", alSym("w")},
					},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_finish_handoff",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("w"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122896}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("w"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("prev"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 96},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("prev"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 96, 0},
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 64, 0},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_try_recv_handoff",
			[]any{[]any{alSym("act"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{
						alSym("w"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122896}},
							0,
						},
					},
					[]any{alSym("mlk"), alSym("i64"), []any{alSym("+"), alSym("act"), 64}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("w"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("streak"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 120},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym(">="), alSym("streak"), 64},
							[]any{
								alSym("=="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 80},
								0,
							},
							[]any{
								alSym("=="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 192},
								2,
							},
							[]any{
								alSym(">"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_attached"}},
									0,
								},
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_cache"}},
									0,
								},
							},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mlk")}, 0, 0},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("next"),
								alSym("i64"),
								[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 80, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("next"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mlk")}, 0, 0},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("next")}, 24},
									0,
								},
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("next")}, 32},
									0,
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 80, alSym("next")},
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mlk")}, 0, 0},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("ntc"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("next")}, 32},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 122896}},
								0,
								alSym("w"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("act")},
								120,
								[]any{
									alSym("+"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 120},
									1,
								},
							},
							[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 4},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, 0},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("next")}, 16, 1},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 122912}},
								0,
								0,
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 122928}},
								0,
								0,
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("next")}, 192},
									2,
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 122880}},
									0,
									0,
								},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 88, alSym("next")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 96, alSym("act")},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("w")},
								120,
								[]any{alSym("+"), alSym("streak"), 1},
							},
							[]any{
								alSym("call-void"),
								"rt_acr_ctx_switch",
								[]any{alSym("+"), alSym("act"), 24},
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("next")}, 24},
								alSym("ntc"),
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("w2"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122896}},
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("w2"), 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("prev"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w2")}, 96},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("prev"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w2")}, 96, 0},
												[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 64, 0},
											},
										},
									},
								},
							},
							[]any{alSym("ret"), 1},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_decode_local_down",
			[]any{[]any{alSym("word"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("lid"), alSym("i64"), []any{alSym("shr"), alSym("word"), 4}},
					[]any{
						alSym("err_bit"),
						alSym("i64"),
						[]any{alSym("and"), []any{alSym("shr"), alSym("word"), 3}, 1},
					},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 16}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("p"), 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0, 4168},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 8, alSym("lid")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("pid_val"),
							alSym("val"),
							[]any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}},
						},
						[]any{
							alSym("dn_w"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sym_down"}},
								0,
							},
						},
						[]any{
							alSym("rsn_addr"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("err_bit"), 0},
								[]any{alSym("sym-addr"), "acr_sym_normal"},
								[]any{alSym("sym-addr"), "acr_sym_error"},
							},
						},
						[]any{alSym("rsn_w"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("dn_w"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("dn_w"),
								[]any{
									alSym("val->i64"),
									[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "acr_d_sym_down"}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("dn_w"), 7}, 3},
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sym_down"}},
									0,
									alSym("dn_w"),
								},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("rsn_w"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rsn_addr")}, 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("rsn_w"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("rsn_w"),
								[]any{
									alSym("val->i64"),
									[]any{
										alSym("call"),
										"rt_b_string_to_symbol",
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("err_bit"), 0},
											[]any{alSym("data"), "acr_d_sym_normal"},
											[]any{alSym("data"), "acr_d_sym_error"},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("rsn_w"), 7}, 3},
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("rsn_addr")},
									0,
									alSym("rsn_w"),
								},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("tail1"),
								alSym("val"),
								[]any{alSym("call"), "rt_b_cons", []any{alSym("i64->val"), alSym("rsn_w")}, []any{nil}},
							},
							[]any{
								alSym("tail2"),
								alSym("val"),
								[]any{alSym("call"), "rt_b_cons", alSym("pid_val"), alSym("tail1")},
							},
						},
						[]any{
							alSym("ret"),
							[]any{alSym("call"), "rt_b_cons", []any{alSym("i64->val"), alSym("dn_w")}, alSym("tail2")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_deliver_local_down",
			[]any{
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("wid"), alSym("i64")},
				[]any{alSym("raw_pid"), alSym("i64")},
				[]any{alSym("is_err"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("cached"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 104},
					},
					[]any{
						alSym("borrowed"),
						alSym("b1"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("cached"), 0},
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 112},
								alSym("wid"),
							},
							[]any{
								alSym("!="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cached")}, 88},
								0,
							},
						},
					},
					[]any{
						alSym("wact"),
						alSym("i64"),
						[]any{
							alSym("if"),
							alSym("borrowed"),
							alSym("cached"),
							[]any{alSym("call"), "rt_acr_tbl_lookup", alSym("wid")},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("wact"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wact")}, 88},
								0,
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("shr"), alSym("raw_pid"), 32}, 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("packed"),
											alSym("i64"),
											[]any{
												alSym("or"),
												[]any{alSym("shl"), alSym("raw_pid"), 4},
												[]any{alSym("or"), []any{alSym("if"), []any{alSym("=="), alSym("is_err"), 0}, 0, 8}, 2},
											},
										},
									},
									[]any{alSym("call"), "rt_acr_deliver_msg", alSym("wact"), alSym("packed"), 1},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("enc"), alSym("i64"), []any{alSym("call"), "rt_w2p_msg_alloc", 0}}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("enc"), 0},
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("enc"), 24}}},
												[]any{
													alSym("msg"),
													alSym("i64"),
													[]any{
														alSym("val->i64"),
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("is_err"), 0},
															[]any{alSym("data"), "acr_d_down_normal"},
															[]any{alSym("data"), "acr_d_down_error"},
														},
													},
												},
											},
											[]any{alSym("memcpy"), alSym("p"), []any{alSym("i64->ptr"), alSym("msg")}, 32},
											[]any{alSym("store"), alSym("i64"), alSym("p"), 12, alSym("raw_pid")},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("is_err"), 0},
												[]any{alSym("store"), alSym("i8"), alSym("p"), 32, []any{alSym("trunc"), alSym("i8"), 0}},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("enc")},
												16,
												[]any{alSym("if"), []any{alSym("=="), alSym("is_err"), 0}, 33, 32},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("<="),
													[]any{alSym("call"), "rt_acr_deliver_msg", alSym("wact"), alSym("enc"), 0},
													0,
												},
												[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("enc")},
											},
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("not"), alSym("borrowed")},
							[]any{alSym("call-void"), "rt_acr_desc_release", alSym("wact")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reap_actor",
			[]any{
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("act"), alSym("i64")},
				[]any{alSym("is_err"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("sb"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40},
					},
					[]any{
						alSym("ssz"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 48},
					},
					[]any{
						alSym("atc"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 32},
					},
					[]any{
						alSym("saved_ns"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("atc"), 0},
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122968}},
								0,
							},
							0,
						},
					},
					[]any{
						alSym("saved_rb"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("atc"), 0},
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122976}},
								0,
							},
							0,
						},
					},
					[]any{
						alSym("pcap"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_pool_cap"}},
							0,
						},
					},
					[]any{
						alSym("cur_stk_sz"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_stack_bytes"}},
							0,
						},
					},
					[]any{alSym("pooled"), alSym("i64"), 0},
					[]any{alSym("mlk"), alSym("i64"), []any{alSym("+"), alSym("act"), 64}},
					[]any{alSym("mons"), alSym("i64"), 0},
					[]any{alSym("imon"), alSym("i64"), 0},
					[]any{alSym("mhead"), alSym("i64"), 0},
					[]any{alSym("amsg"), alSym("i64"), 0},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 24, 0},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("pblk"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 248},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("pblk"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 248, 0},
							[]any{alSym("call-void"), "rt_acr_cblk_free", alSym("pblk")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("mlk")},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 32, 0},
				[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 88, 0},
				[]any{
					alSym("set!"),
					alSym("mons"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 96},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 96, 0},
				[]any{
					alSym("set!"),
					alSym("imon"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 240},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 240, 0},
				[]any{
					alSym("set!"),
					alSym("mhead"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 72},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 72, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 80, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 168, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 200, 0},
				[]any{
					alSym("set!"),
					alSym("amsg"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 112},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 112, 0},
				[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("act")}, 104, []any{nil}},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 48, 0},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("atc"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sc_act"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122944}},
									0,
								},
							},
							[]any{
								alSym("sc_lid"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122952}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("sc_act"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122944}},
									0,
									0,
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122952}},
									0,
									0,
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("old_wc"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 104},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("=="), alSym("sc_act"), alSym("act")},
											[]any{alSym("=="), alSym("old_wc"), alSym("sc_act")},
											[]any{
												alSym("=="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sc_act")}, 88},
												0,
											},
										},
										[]any{alSym("call-void"), "rt_acr_desc_release", alSym("sc_act")},
										[]any{
											alSym("progn"),
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 104, alSym("sc_act")},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 112, alSym("sc_lid")},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("old_wc"), 0},
												[]any{alSym("call-void"), "rt_acr_desc_release", alSym("old_wc")},
											},
										},
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("atc"), 0},
					[]any{alSym("call-void"), "rt_acr_tc_ffi_release", alSym("atc")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("atc"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("slab_r"),
								alSym("i64"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_enabled"}},
									0,
								},
							},
							[]any{
								alSym("cns"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("slab_r"), 0},
									[]any{alSym("+"), alSym("atc"), 123008},
									[]any{alSym("+"), []any{alSym("+"), alSym("sb"), alSym("ssz")}, 3456},
								},
							},
							[]any{
								alSym("bnsz"),
								alSym("i64"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nursery_bytes"}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("saved_ns"), 0},
								[]any{alSym("!="), alSym("saved_ns"), alSym("cns")},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("munmap"), alSym("saved_ns"), alSym("bnsz")},
								[]any{alSym("set!"), alSym("saved_ns"), 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("saved_rb"), 0},
								[]any{alSym("!="), alSym("saved_rb"), []any{alSym("+"), alSym("cns"), alSym("bnsz")}},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("munmap"), alSym("saved_rb"), 4096},
								[]any{alSym("set!"), alSym("saved_rb"), 0},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym(">"), alSym("pcap"), 0},
						[]any{alSym("!="), alSym("sb"), 0},
						[]any{alSym("!="), alSym("atc"), 0},
						[]any{alSym("=="), alSym("ssz"), alSym("cur_stk_sz")},
						[]any{alSym(">"), alSym("ssz"), 4096},
						[]any{
							alSym("=="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_enabled"}},
								0,
							},
							0,
						},
						[]any{
							alSym("<"),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 136},
							alSym("pcap"),
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_acr_scrub_tc", alSym("atc")},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("pcnt"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 136},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("pcnt"), alSym("pcap")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("phead"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 128},
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122944}},
										0,
										alSym("phead"),
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122952}},
										0,
										alSym("sb"),
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122960}},
										0,
										alSym("ssz"),
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122968}},
										0,
										alSym("saved_ns"),
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122976}},
										0,
										alSym("saved_rb"),
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 128, alSym("atc")},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("w")},
										136,
										[]any{alSym("+"), alSym("pcnt"), 1},
									},
									[]any{alSym("set!"), alSym("pooled"), 1},
								},
							},
						},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{
							alSym("!="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_enabled"}},
								0,
							},
							0,
						},
						[]any{alSym("!="), alSym("atc"), 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							alSym("atc"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48},
								},
								124104,
							},
						},
						[]any{alSym("call-void"), "rt_acr_tc_put", alSym("atc")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("pooled"), 0},
					[]any{
						alSym("call-void"),
						"rt_acr_free_actor_region",
						alSym("sb"),
						alSym("atc"),
						alSym("saved_ns"),
						alSym("saved_rb"),
						alSym("ssz"),
					},
				},
				[]any{alSym("call-void"), "rt_acr_tbl_unlink", alSym("act")},
				[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 56, -1},
				[]any{
					alSym("xadd"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_live_actors"}},
					0,
					-1,
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("amsg"), 15},
					[]any{alSym("call-void"), "rt_acr_sarg_free", alSym("amsg")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("cur"), alSym("i64"), alSym("mhead")}},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("cur"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("nxt"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("and"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
										[]any{alSym("shl"), 1, 57},
									},
									0,
								},
								[]any{alSym("call-void"), "rt_acr_mv_drop", alSym("cur")},
								[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("cur")},
							},
							[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 176},
						0,
					},
					[]any{alSym("call-void"), "rt_acr_propagate_links", alSym("act"), alSym("is_err")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("lid_r"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 0},
								4294967295,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_rwatch_cnt"}},
								0,
							},
							0,
						},
						[]any{alSym("call-void"), "rt_acr_rwatch_on_exit", alSym("lid_r"), alSym("is_err")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_rmon_head"}},
								0,
							},
							0,
						},
						[]any{alSym("call-void"), "rt_acr_rmon_purge_watcher", alSym("lid_r")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("!="), alSym("imon"), 0}, []any{alSym("!="), alSym("mons"), 0}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("nid"),
								alSym("i64"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
									0,
								},
							},
							[]any{
								alSym("lid"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 0},
									4294967295,
								},
							},
							[]any{
								alSym("raw_pid"),
								alSym("i64"),
								[]any{alSym("or"), []any{alSym("shl"), alSym("nid"), 32}, alSym("lid")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("imon"), 0},
							[]any{
								alSym("call-void"),
								"rt_acr_deliver_local_down",
								alSym("w"),
								alSym("imon"),
								alSym("raw_pid"),
								alSym("is_err"),
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("mc"), alSym("i64"), alSym("mons")}},
							[]any{
								alSym("while"),
								[]any{alSym("!="), alSym("mc"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("wid"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mc")}, 0},
										},
										[]any{
											alSym("nxt"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mc")}, 8},
										},
									},
									[]any{alSym("call-void"), "rt_w2p_mon_free", alSym("mc")},
									[]any{
										alSym("call-void"),
										"rt_acr_deliver_local_down",
										alSym("w"),
										alSym("wid"),
										alSym("raw_pid"),
										alSym("is_err"),
									},
									[]any{alSym("set!"), alSym("mc"), alSym("nxt")},
								},
							},
						},
					},
				},
				[]any{alSym("call-void"), "rt_acr_desc_release", alSym("act")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_slot_oom",
			[]any{[]any{alSym("w"), alSym("i64")}, []any{alSym("act"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("tc"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 32},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("tc"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("os"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 40},
							},
							[]any{
								alSym("oe"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 48},
							},
						},
						[]any{alSym("call-void"), "rt_w2p_sbin_release_all_tc", alSym("tc"), 1},
						[]any{alSym("call-void"), "rt_w1s_fut_weak_release_all", alSym("tc"), 0},
						[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", alSym("tc")},
						[]any{alSym("call-void"), "rt_w1s_fut_weak_unmap_tab", alSym("tc")},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("os"), 0},
								[]any{alSym("u>"), alSym("oe"), alSym("os")},
							},
							[]any{
								alSym("sys-void"),
								alSym("munmap"),
								alSym("os"),
								[]any{alSym("-"), alSym("oe"), alSym("os")},
							},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 40, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 48, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 56, 0},
					},
				},
				[]any{alSym("call-void"), "rt_acr_reap_actor", alSym("w"), alSym("act"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_worker_entry",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{alSym("ts_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
					[]any{alSym("oa_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
					[]any{alSym("pdl_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
					[]any{alSym("probing"), alSym("i64"), 0},
					[]any{alSym("ran"), alSym("i64"), 0},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48, alSym("tc")},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122888}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122896}},
					0,
					alSym("w"),
				},
				[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 64, 1},
				[]any{
					alSym("sys-void"),
					alSym("futex"),
					[]any{alSym("+"), alSym("w"), 64},
					129,
					2147483647,
					0,
					0,
					0,
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("act"), alSym("i64"), 0},
							[]any{alSym("min_dl"), alSym("i64"), 0},
							[]any{alSym("pushed_timer"), alSym("i64"), 0},
							[]any{alSym("wake_peer_t"), alSym("i64"), 0},
							[]any{
								alSym("sim"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 184},
							},
						},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("tk"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 144},
										1,
									},
								},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 144, alSym("tk")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("th"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 24},
									},
									[]any{alSym("now"), alSym("i64"), 0},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 126472}},
											0,
										},
										0,
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("all_p"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{
														alSym("or"),
														[]any{alSym("=="), []any{alSym("and"), alSym("tk"), 15}, 0},
														[]any{
															alSym("and"),
															[]any{
																alSym("=="),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 80},
																0,
															},
															[]any{
																alSym("=="),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
																0,
															},
														},
													},
													1,
													0,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym("!="), alSym("all_p"), 0},
												[]any{
													alSym(">="),
													[]any{
														alSym("-"),
														alSym("tk"),
														[]any{
															alSym("load"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 126480}},
															0,
														},
													},
													2,
												},
											},
											[]any{
												alSym("let-mv"),
												[]any{[]any{alSym("rq"), alSym("i64")}, []any{alSym("anow"), alSym("i64")}},
												[]any{
													alSym("call"),
													"rt_acr_arm_pending_locked",
													alSym("w"),
													alSym("tc"),
													alSym("tk"),
													alSym("all_p"),
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("rq"), 0},
													[]any{alSym("set!"), alSym("pushed_timer"), 1},
												},
												[]any{alSym("set!"), alSym("now"), alSym("anow")},
												[]any{
													alSym("set!"),
													alSym("th"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 24},
												},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("th"), 0},
										[]any{
											alSym("!="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("th")}, 0},
											0,
										},
										[]any{
											alSym("or"),
											[]any{alSym("=="), []any{alSym("and"), alSym("tk"), 15}, 0},
											[]any{
												alSym("and"),
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 80},
													0,
												},
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
													0,
												},
											},
										},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("fired"), alSym("i64"), 0}},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("now"), 0},
											[]any{alSym("set!"), alSym("now"), []any{alSym("call"), "rt_acr_clock_now", alSym("tc")}},
										},
										[]any{
											alSym("while"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("th"), 0},
												[]any{
													alSym("!="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("th")}, 0},
													0,
												},
												[]any{alSym("<"), alSym("fired"), 1024},
												[]any{
													alSym("or"),
													[]any{alSym("<"), alSym("now"), 0},
													[]any{
														alSym(">="),
														alSym("now"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("th")}, 16},
													},
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("cur"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("th")}, 24},
													},
													[]any{
														alSym("dl"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("th")}, 16},
													},
												},
												[]any{alSym("call-void"), "rt_acr_theap_delete", alSym("th"), 0},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 136, 0},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 144, 0},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{
															alSym("=="),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
															4,
														},
														[]any{
															alSym("=="),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 128},
															alSym("dl"),
														},
													},
													[]any{
														alSym("let-mv"),
														[]any{[]any{alSym("_old_tm"), alSym("i64")}, []any{alSym("tm_ok"), alSym("b1")}},
														[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16, 4, 0},
														[]any{
															alSym("if"),
															alSym("tm_ok"),
															[]any{
																alSym("progn"),
																[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 128, -1},
																[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("w"), alSym("cur")},
																[]any{alSym("set!"), alSym("pushed_timer"), 1},
															},
														},
													},
												},
												[]any{alSym("call-void"), "rt_acr_desc_release", alSym("cur")},
												[]any{alSym("set!"), alSym("fired"), []any{alSym("+"), alSym("fired"), 1}},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("th"), 0},
												[]any{
													alSym("!="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("th")}, 0},
													0,
												},
											},
											[]any{
												alSym("set!"),
												alSym("min_dl"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("th")}, 16},
											},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("sim"), 0},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("load-acq"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sim_started"}},
											0,
										},
										0,
									},
									[]any{alSym("set!"), alSym("act"), []any{alSym("call"), "rt_acr_pop_ready", alSym("w")}},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("streak"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 120},
										},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 120, 0},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{
												alSym("!="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
												0,
											},
											[]any{
												alSym("or"),
												[]any{alSym("!="), alSym("pushed_timer"), 0},
												[]any{alSym(">="), alSym("streak"), 64},
												[]any{alSym("=="), []any{alSym("and"), alSym("tk"), 15}, 0},
											},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("rn"),
													alSym("i64"),
													[]any{
														alSym("if"),
														[]any{
															alSym("!="),
															[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 80},
															0,
														},
														[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 80, 0},
														0,
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("rn"), 0},
												[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("w"), alSym("rn")},
											},
											[]any{
												alSym("set!"),
												alSym("act"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("nxt"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 56},
													},
												},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 56, 0},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8, alSym("nxt")},
												[]any{alSym("call-void"), "rt_acr_runq_dec_locked", alSym("w"), 1},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("nxt"), 0},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 16, 0},
												},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 1},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("!="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
													0,
												},
												[]any{alSym("set!"), alSym("wake_peer_t"), 1},
											},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("set!"),
												alSym("act"),
												[]any{
													alSym("if"),
													[]any{
														alSym("!="),
														[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 80},
														0,
													},
													[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 80, 0},
													0,
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("act"), 0},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 1},
												[]any{
													alSym("progn"),
													[]any{
														alSym("set!"),
														alSym("act"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
													},
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("act"), 0},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("nxt"),
																	alSym("i64"),
																	[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 56},
																},
															},
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 56, 0},
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8, alSym("nxt")},
															[]any{alSym("call-void"), "rt_acr_runq_dec_locked", alSym("w"), 1},
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("nxt"), 0},
																[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 16, 0},
															},
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 1},
														},
													},
												},
											},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("pushed_timer"), 0},
									[]any{
										alSym("!="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
										0,
									},
								},
								[]any{alSym("set!"), alSym("wake_peer_t"), 1},
							},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("wake_peer_t"), 0},
								[]any{alSym("call-void"), "rt_acr_wake_sleeping_peer", alSym("w")},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("act"), 0},
									[]any{alSym("=="), alSym("sim"), 0},
									[]any{alSym("=="), []any{alSym("and"), alSym("tk"), 7}, 0},
									[]any{
										alSym("!="),
										[]any{
											alSym("load-acq"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_wshards"}},
											0,
										},
										0,
									},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("call"), "rt_acr_reactor_shard_has_waiters", alSym("w")}, 0},
										[]any{alSym("call-void"), "rt_acr_reactor_poll_shard", alSym("w"), 0, 0, 0, 0},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("and"), alSym("tk"), 63}, 0},
										[]any{alSym("call-void"), "rt_acr_reactor_steal_poll_peers", alSym("w"), 0, 0, 0},
									},
								},
							},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pdl_i")}, 0, 0},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("=="), alSym("act"), 0}, []any{alSym("=="), alSym("sim"), 0}},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("call"), "rt_acr_reactor_shard_has_waiters", alSym("w")}, 0},
									[]any{
										alSym("progn"),
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oa_i")}, 0, 0},
										[]any{alSym("call-void"), "rt_acr_reactor_poll_shard", alSym("w"), 0, 0, 1, alSym("oa_i")},
										[]any{
											alSym("set!"),
											alSym("act"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oa_i")}, 0},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("act"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oa_i")}, 0, 0},
										[]any{
											alSym("call-void"),
											"rt_acr_reactor_steal_poll_peers",
											alSym("w"),
											1,
											alSym("oa_i"),
											alSym("pdl_i"),
										},
										[]any{
											alSym("set!"),
											alSym("act"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oa_i")}, 0},
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("act"), 0},
							[]any{alSym("set!"), alSym("act"), []any{alSym("call"), "rt_acr_try_steal", alSym("w")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("act"), 0},
								[]any{alSym("!="), alSym("ran"), 0},
								[]any{alSym("=="), alSym("sim"), 0},
								[]any{alSym("=="), []any{alSym("call"), "rt_acr_reactor_shard_has_waiters", alSym("w")}, 0},
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pdl_i")}, 0},
									0,
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("sp"), alSym("i64"), 0}},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("sp"), 4096},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{
												alSym("!="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 80},
												0,
											},
											[]any{
												alSym("!="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
												0,
											},
										},
										[]any{alSym("break")},
									},
									[]any{alSym("spin-hint")},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("and"), alSym("sp"), 255}, 255},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("act"), []any{alSym("call"), "rt_acr_try_steal", alSym("w")}},
											[]any{alSym("if"), []any{alSym("!="), alSym("act"), 0}, []any{alSym("break")}},
										},
									},
									[]any{alSym("set!"), alSym("sp"), []any{alSym("+"), alSym("sp"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), alSym("act"), 0},
										[]any{
											alSym("or"),
											[]any{
												alSym("!="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 80},
												0,
											},
											[]any{
												alSym("!="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
												0,
											},
										},
									},
									[]any{alSym("continue")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("act"), 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("wseq_s"),
										alSym("i64"),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 32},
									},
									[]any{
										alSym("has_wsh"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("sim"), 0},
											[]any{alSym("call"), "rt_acr_reactor_shard_has_waiters", alSym("w")},
											0,
										},
									},
									[]any{
										alSym("smode"),
										alSym("i64"),
										[]any{alSym("if"), []any{alSym("!="), alSym("has_wsh"), 0}, 2, 1},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("tdp"),
											alSym("ptr"),
											[]any{
												alSym("i64->ptr"),
												[]any{
													alSym("+"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48},
													124112,
												},
											},
										},
										[]any{alSym("td"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("tdp"), 0}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("td"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("store"), alSym("i64"), alSym("tdp"), 0, 0},
											[]any{
												alSym("xadd"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_attached"}},
												0,
												alSym("td"),
											},
										},
									},
								},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("_sf_old"), alSym("i64")}, []any{alSym("_sf_ok"), alSym("b1")}},
									[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 176, 0, alSym("smode")},
									[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("local_head"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
											},
											[]any{
												alSym("local_next"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 80},
											},
										},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{
													alSym("or"),
													[]any{alSym("!="), alSym("local_head"), 0},
													[]any{alSym("!="), alSym("local_next"), 0},
												},
												[]any{
													alSym("or"),
													[]any{alSym("=="), alSym("sim"), 0},
													[]any{
														alSym("!="),
														[]any{
															alSym("load-acq"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sim_started"}},
															0,
														},
														0,
													},
												},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 176, 0},
												[]any{alSym("continue")},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("smode"), 1},
											[]any{alSym("=="), alSym("sim"), 0},
											[]any{alSym("!="), []any{alSym("call"), "rt_acr_reactor_shard_has_waiters", alSym("w")}, 0},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 176, 0},
											[]any{alSym("continue")},
										},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("lg_p"),
												alSym("i64"),
												[]any{
													alSym("+"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48},
													124080,
												},
											},
											[]any{
												alSym("lg"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lg_p")}, 0},
											},
											[]any{
												alSym("mw"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{
															alSym("!="),
															[]any{
																alSym("load-acq"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_steal_enabled"}},
																0,
															},
															0,
														},
														[]any{
															alSym(">"),
															[]any{
																alSym("load-acq"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nworkers"}},
																0,
															},
															1,
														},
													},
													1,
													0,
												},
											},
											[]any{
												alSym("cand"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{alSym("and"), []any{alSym("!="), alSym("mw"), 0}, []any{alSym("=="), alSym("lg"), 0}},
													1,
													0,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("cand"), 0},
											[]any{
												alSym("progn"),
												[]any{
													alSym("xadd"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_idle_sleepers"}},
													0,
													1,
												},
												[]any{alSym("fence")},
											},
										},
										[]any{alSym("set!"), alSym("act"), []any{alSym("call"), "rt_acr_try_steal", alSym("w")}},
										[]any{
											alSym("if"),
											[]any{alSym("and"), []any{alSym("=="), alSym("act"), 0}, []any{alSym("=="), alSym("sim"), 0}},
											[]any{
												alSym("progn"),
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oa_i")}, 0, 0},
												[]any{
													alSym("call-void"),
													"rt_acr_reactor_steal_poll_peers",
													alSym("w"),
													1,
													alSym("oa_i"),
													alSym("pdl_i"),
												},
												[]any{
													alSym("set!"),
													alSym("act"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oa_i")}, 0},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("act"), 0},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("cand"), 0},
													[]any{
														alSym("xadd"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_idle_sleepers"}},
														0,
														-1,
													},
												},
												[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 176, 0},
											},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("seen"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 168},
													},
													[]any{
														alSym("pdl"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pdl_i")}, 0},
													},
													[]any{
														alSym("short"),
														alSym("i64"),
														[]any{
															alSym("if"),
															[]any{
																alSym("or"),
																[]any{alSym("!="), []any{alSym("and"), alSym("seen"), 1}, 0},
																[]any{alSym("and"), []any{alSym("!="), alSym("mw"), 0}, []any{alSym("=="), alSym("cand"), 0}},
															},
															1,
															0,
														},
													},
													[]any{
														alSym("watch"),
														alSym("i64"),
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{alSym("=="), alSym("short"), 0},
																[]any{alSym("!="), []any{alSym("and"), alSym("seen"), 2}, 0},
																[]any{alSym("!="), alSym("cand"), 0},
																[]any{
																	alSym("=="),
																	[]any{
																		alSym("-"),
																		[]any{
																			alSym("load-acq"),
																			alSym("i64"),
																			[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_idle_nappers"}},
																			0,
																		},
																		alSym("probing"),
																	},
																	0,
																},
															},
															1,
															0,
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym(">"), alSym("pdl"), 0},
														[]any{
															alSym("or"),
															[]any{alSym("=="), alSym("min_dl"), 0},
															[]any{alSym("<"), alSym("pdl"), alSym("min_dl")},
														},
													},
													[]any{alSym("set!"), alSym("min_dl"), alSym("pdl")},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("=="), alSym("short"), 0},
														[]any{alSym("=="), alSym("watch"), 0},
														[]any{alSym("!="), alSym("cand"), 0},
													},
													[]any{
														alSym("progn"),
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("probing"), 0},
															[]any{
																alSym("progn"),
																[]any{alSym("set!"), alSym("probing"), 0},
																[]any{
																	alSym("xadd"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_idle_nappers"}},
																	0,
																	-1,
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("!="), []any{alSym("call"), "rt_acr_peer_runnext_locked", alSym("w")}, 0},
															[]any{alSym("set!"), alSym("watch"), 1},
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("or"), []any{alSym("!="), alSym("short"), 0}, []any{alSym("!="), alSym("watch"), 0}},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("bd"),
																alSym("i64"),
																[]any{
																	alSym("+"),
																	[]any{alSym("call"), "rt_acr_clock_now", alSym("tc")},
																	[]any{alSym("if"), []any{alSym("!="), alSym("short"), 0}, 250000, 2000000},
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("probing"), 0},
															[]any{
																alSym("progn"),
																[]any{alSym("set!"), alSym("probing"), 1},
																[]any{
																	alSym("xadd"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_idle_nappers"}},
																	0,
																	1,
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("cand"), 0},
															[]any{
																alSym("xadd"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_idle_sleepers"}},
																0,
																-1,
															},
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("lg_p")},
															0,
															[]any{
																alSym("if"),
																[]any{alSym("!="), []any{alSym("and"), alSym("seen"), 1}, 0},
																4,
																[]any{alSym("if"), []any{alSym(">"), alSym("lg"), 0}, []any{alSym("-"), alSym("lg"), 1}, 0},
															},
														},
														[]any{alSym("set!"), alSym("cand"), 0},
														[]any{
															alSym("if"),
															[]any{
																alSym("or"),
																[]any{alSym("=="), alSym("min_dl"), 0},
																[]any{alSym("<"), alSym("bd"), alSym("min_dl")},
															},
															[]any{alSym("set!"), alSym("min_dl"), alSym("bd")},
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("=="), alSym("sim"), 0},
														[]any{alSym("=="), []any{alSym("and"), alSym("seen"), 1}, 0},
														[]any{alSym("=="), alSym("lg"), 0},
													},
													[]any{
														alSym("call-void"),
														"rt_acr_slab_reclaim_idle",
														alSym("w"),
														alSym("wseq_s"),
														alSym("min_dl"),
													},
												},
												[]any{alSym("set!"), alSym("ran"), 0},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("smode"), 2},
													[]any{
														alSym("progn"),
														[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oa_i")}, 0, 0},
														[]any{
															alSym("call-void"),
															"rt_acr_reactor_poll_shard",
															alSym("w"),
															1,
															alSym("min_dl"),
															1,
															alSym("oa_i"),
														},
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("cand"), 0},
															[]any{
																alSym("progn"),
																[]any{
																	alSym("xadd"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_idle_sleepers"}},
																	0,
																	-1,
																},
																[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lg_p")}, 0, 4},
															},
														},
														[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 176, 0},
														[]any{
															alSym("set!"),
															alSym("act"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oa_i")}, 0},
														},
														[]any{alSym("if"), []any{alSym("=="), alSym("act"), 0}, []any{alSym("continue")}},
													},
													[]any{
														alSym("progn"),
														[]any{
															alSym("if"),
															[]any{alSym(">"), alSym("min_dl"), 0},
															[]any{
																alSym("let*"),
																[]any{
																	[]any{alSym("sec"), alSym("i64"), []any{alSym("udiv"), alSym("min_dl"), 1000000000}},
																	[]any{
																		alSym("nsec"),
																		alSym("i64"),
																		[]any{alSym("-"), alSym("min_dl"), []any{alSym("*"), alSym("sec"), 1000000000}},
																	},
																	[]any{alSym("tsp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ts_i")}},
																},
																[]any{alSym("store"), alSym("i64"), alSym("tsp"), 0, alSym("sec")},
																[]any{alSym("store"), alSym("i64"), alSym("tsp"), 8, alSym("nsec")},
																[]any{
																	alSym("sys-void"),
																	alSym("futex"),
																	[]any{alSym("+"), alSym("w"), 32},
																	137,
																	alSym("wseq_s"),
																	alSym("ts_i"),
																	0,
																	-1,
																},
															},
															[]any{
																alSym("sys-void"),
																alSym("futex"),
																[]any{alSym("+"), alSym("w"), 32},
																128,
																alSym("wseq_s"),
																0,
																0,
																0,
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("cand"), 0},
															[]any{
																alSym("progn"),
																[]any{
																	alSym("xadd"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_idle_sleepers"}},
																	0,
																	-1,
																},
																[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lg_p")}, 0, 4},
															},
														},
														[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 176, 0},
														[]any{alSym("continue")},
													},
												},
											},
										},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("ran"), 1},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("probing"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("probing"), 0},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{
											alSym("=="),
											[]any{
												alSym("xadd"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_idle_nappers"}},
												0,
												-1,
											},
											1,
										},
										[]any{
											alSym("!="),
											[]any{
												alSym("load-acq"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_idle_sleepers"}},
												0,
											},
											0,
										},
										[]any{alSym("!="), []any{alSym("call"), "rt_acr_peer_runnext_locked", alSym("w")}, 0},
									},
									[]any{alSym("call-void"), "rt_acr_signal_sleeping_peer", alSym("w")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 32},
									0,
								},
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40},
									0,
								},
								[]any{
									alSym("!="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 24},
									0,
								},
								[]any{
									alSym("!="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 248},
									0,
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("call"), "rt_acr_stk_attach", alSym("act")}, 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_acr_reap_actor", alSym("w"), alSym("act"), 1},
									[]any{alSym("continue")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 32},
								0,
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("started"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 24},
									},
									[]any{
										alSym("ntc"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("started"), 0},
											[]any{alSym("call"), "rt_acr_tc_fresh"},
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sim_tc_oom"}},
														0,
													},
													0,
												},
												[]any{alSym("call"), "rt_acr_tc_alloc"},
												0,
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("ntc"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("set!"),
											alSym("ntc"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{
													alSym("i64->ptr"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48},
												},
												124104,
											},
										},
										[]any{alSym("call-void"), "rt_acr_clear_tc", alSym("ntc")},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ntc")}, 0, alSym("ntc")},
										[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("ntc")}, 65480, []any{nil}},
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 192, 2},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("started"), 0},
									[]any{
										alSym("call-void"),
										"rt_acr_tc_snapshot",
										alSym("ntc"),
										[]any{
											alSym("+"),
											[]any{
												alSym("+"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40},
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 48},
											},
											2560,
										},
										1,
									},
								},
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("act")},
									32,
									alSym("ntc"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 24},
									0,
								},
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40},
									0,
								},
							},
							[]any{
								alSym("let-mv"),
								[]any{
									[]any{alSym("fstk"), alSym("i64")},
									[]any{alSym("_ftc"), alSym("i64")},
									[]any{alSym("_fns"), alSym("i64")},
									[]any{alSym("_frb"), alSym("i64")},
								},
								[]any{alSym("call"), "rt_acr_alloc_actor_region"},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("fstk"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_acr_slot_oom", alSym("w"), alSym("act")},
										[]any{alSym("continue")},
									},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40, alSym("fstk")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 24},
								0,
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("lns"),
										alSym("i64"),
										[]any{
											alSym("+"),
											[]any{
												alSym("+"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40},
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 48},
											},
											3456,
										},
									},
									[]any{
										alSym("srsp"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_acr_init_tc",
											alSym("act"),
											alSym("w"),
											alSym("lns"),
											[]any{
												alSym("+"),
												alSym("lns"),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nursery_bytes"}},
													0,
												},
											},
										},
									},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 24, alSym("srsp")},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("atc"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 32},
								},
								[]any{
									alSym("budget"),
									alSym("i64"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slice_budget"}},
										0,
									},
								},
								[]any{
									alSym("slice"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 184},
											0,
										},
										alSym("budget"),
										[]any{
											alSym("+"),
											1,
											[]any{alSym("urem"), []any{alSym("call"), "rt_acr_sim_rand"}, alSym("budget")},
										},
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122880}},
								0,
								alSym("slice"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122896}},
								0,
								alSym("w"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122912}},
								0,
								0,
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122928}},
								0,
								0,
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 88, alSym("act")},
							[]any{
								alSym("call-void"),
								"rt_acr_ctx_switch",
								[]any{alSym("+"), alSym("w"), 40},
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 24},
								alSym("atc"),
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("hprev"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 96},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("hprev"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 96, 0},
										[]any{alSym("call-void"), "rt_spin_unlock", []any{alSym("+"), alSym("hprev"), 64}},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("act"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 88},
							},
							[]any{
								alSym("set!"),
								alSym("atc"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 32},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("yk"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122928}},
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("yk"), 1},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("wake_p"), alSym("i64"), 0}},
										[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 0},
										[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("w"), alSym("act")},
										[]any{
											alSym("if"),
											[]any{
												alSym("!="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 16},
											},
											[]any{alSym("set!"), alSym("wake_p"), 1},
										},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("wake_p"), 0},
											[]any{alSym("call-void"), "rt_acr_wake_sleeping_peer", alSym("w")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("=="), alSym("yk"), 2}, []any{alSym("=="), alSym("yk"), 6}},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("park_dl"),
													alSym("i64"),
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122936}},
														0,
													},
												},
												[]any{
													alSym("stk_c"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40},
												},
												[]any{
													alSym("ssz_c"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 48},
												},
												[]any{
													alSym("detach"),
													alSym("i64"),
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("=="), alSym("yk"), 6},
															[]any{
																alSym("!="),
																[]any{
																	alSym("load-acq"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_enabled"}},
																	0,
																},
																0,
															},
															[]any{alSym("!="), alSym("stk_c"), 0},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{
																	alSym(">"),
																	[]any{
																		alSym("load"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_attached"}},
																		0,
																	},
																	[]any{
																		alSym("load"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_cache"}},
																		0,
																	},
																},
																[]any{
																	alSym("=="),
																	[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 168},
																	0,
																},
																[]any{
																	alSym("!="),
																	[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 192},
																	2,
																},
																[]any{alSym("!="), []any{alSym("call"), "rt_acr_tc_clean", alSym("atc")}, 0},
															},
															1,
															0,
														},
														0,
													},
												},
												[]any{
													alSym("b"),
													alSym("i64"),
													[]any{
														alSym("+"),
														[]any{
															alSym("+"),
															alSym("stk_c"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 48},
														},
														2560,
													},
												},
												[]any{
													alSym("blk_c"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 248},
												},
												[]any{alSym("sdet"), alSym("i64"), 0},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("detach"), 0},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("sc_act"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122944}},
																0,
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("sc_act"), 0},
														[]any{
															alSym("progn"),
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122944}},
																0,
																0,
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122952}},
																0,
																0,
															},
															[]any{alSym("call-void"), "rt_acr_desc_release", alSym("sc_act")},
														},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("!="), alSym("detach"), 0},
													[]any{alSym("!="), alSym("blk_c"), 0},
												},
												[]any{
													alSym("set!"),
													alSym("sdet"),
													[]any{alSym("call"), "rt_acr_stk_detach", alSym("act"), alSym("atc"), alSym("blk_c")},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("!="), alSym("detach"), 0},
													[]any{alSym("=="), alSym("sdet"), 0},
												},
												[]any{alSym("call-void"), "rt_acr_tc_snapshot", alSym("atc"), alSym("b"), 0},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{alSym("mlk"), alSym("i64"), []any{alSym("+"), alSym("act"), 64}},
													[]any{alSym("wake_p"), alSym("i64"), 0},
												},
												[]any{alSym("call-void"), "rt_spin_lock", alSym("mlk")},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("detach"), 0},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 32, 0},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("sdet"), 0},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40, 0},
												},
												[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
												[]any{
													alSym("if"),
													[]any{
														alSym("or"),
														[]any{
															alSym("!="),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 168},
															0,
														},
														[]any{
															alSym("=="),
															[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 192},
															2,
														},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("call-void"), "rt_acr_timer_remove_locked", alSym("w"), alSym("act")},
														[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 0},
														[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, 0},
														[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("w"), alSym("act")},
														[]any{
															alSym("if"),
															[]any{
																alSym("!="),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 16},
															},
															[]any{alSym("set!"), alSym("wake_p"), 1},
														},
													},
													[]any{
														alSym("progn"),
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("act")},
															120,
															[]any{
																alSym("+"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 120},
																1,
															},
														},
														[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 4},
														[]any{
															alSym("if"),
															[]any{
																alSym("=="),
																[]any{alSym("call"), "rt_acr_park_timer_locked", alSym("w"), alSym("act"), alSym("park_dl")},
																0,
															},
															[]any{
																alSym("progn"),
																[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 0},
																[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, 0},
																[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("w"), alSym("act")},
															},
														},
													},
												},
												[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
												[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("detach"), 0},
													[]any{alSym("call-void"), "rt_acr_tc_put", alSym("atc")},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("sdet"), 0},
													[]any{
														alSym("let"),
														[]any{[]any{alSym("cn"), alSym("i64"), []any{alSym("+"), alSym("b"), 896}}},
														[]any{
															alSym("call-void"),
															"rt_acr_free_actor_region",
															alSym("stk_c"),
															0,
															alSym("cn"),
															[]any{
																alSym("+"),
																alSym("cn"),
																[]any{
																	alSym("load-acq"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nursery_bytes"}},
																	0,
																},
															},
															alSym("ssz_c"),
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("wake_p"), 0},
													[]any{alSym("call-void"), "rt_acr_wake_sleeping_peer", alSym("w")},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("or"), []any{alSym("=="), alSym("yk"), 3}, []any{alSym("=="), alSym("yk"), 4}},
											[]any{
												alSym("call-void"),
												"rt_acr_reap_actor",
												alSym("w"),
												alSym("act"),
												[]any{alSym("if"), []any{alSym("=="), alSym("yk"), 3}, 0, 1},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("yk"), 5},
												[]any{
													alSym("let"),
													[]any{
														[]any{alSym("mlk"), alSym("i64"), []any{alSym("+"), alSym("act"), 64}},
														[]any{alSym("wake_p"), alSym("i64"), 0},
													},
													[]any{alSym("call-void"), "rt_spin_lock", alSym("mlk")},
													[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
													[]any{alSym("call-void"), "rt_acr_timer_remove_locked", alSym("w"), alSym("act")},
													[]any{
														alSym("if"),
														[]any{
															alSym("!="),
															[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 216},
															0,
														},
														[]any{
															alSym("progn"),
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 0},
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, 0},
															[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("w"), alSym("act")},
															[]any{
																alSym("if"),
																[]any{
																	alSym("!="),
																	[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
																	[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 16},
																},
																[]any{alSym("set!"), alSym("wake_p"), 1},
															},
														},
														[]any{
															alSym("progn"),
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 5},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), alSym("act")},
																120,
																[]any{
																	alSym("+"),
																	[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 120},
																	1,
																},
															},
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, 0},
														},
													},
													[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
													[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("wake_p"), 0},
														[]any{alSym("call-void"), "rt_acr_wake_sleeping_peer", alSym("w")},
													},
												},
												[]any{alSym("sys-void"), alSym("exit_group"), 125},
											},
										},
									},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_sim_release",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sim_seed"}},
						0,
					},
					0,
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("sw"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_workers_ptr"}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("sw"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sim_started"}},
							0,
						},
						0,
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sim_started"}},
							0,
							1,
						},
						[]any{alSym("fence")},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("wk"),
							alSym("i64"),
							[]any{alSym("call"), "rt_acr_claim_worker_wake_ex", alSym("sw")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("wk"), 0},
						[]any{alSym("call-void"), "rt_acr_signal_worker", alSym("sw"), alSym("wk")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_park_wait_io",
			[]any{[]any{alSym("act"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("while"),
				[]any{
					alSym("=="),
					[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 216, 0},
					0,
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("<"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 8},
						0,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_acr_sim_release"},
						[]any{alSym("sys-void"), alSym("futex"), []any{alSym("+"), alSym("act"), 216}, 128, 0, 0, 0, 0},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
							[]any{
								alSym("w"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122896}},
									0,
								},
							},
							[]any{
								alSym("sched_rsp"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 40},
							},
							[]any{
								alSym("sched_tc"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122928}},
							0,
							5,
						},
						[]any{
							alSym("call-void"),
							"rt_acr_ctx_switch",
							[]any{alSym("+"), alSym("act"), 24},
							alSym("sched_rsp"),
							alSym("sched_tc"),
						},
						[]any{alSym("call-void"), "rt_acr_finish_handoff"},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{
						alSym(">="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 8},
						0,
					},
					[]any{
						alSym("=="),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 192},
						2,
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122880}},
					0,
					0,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_wake_from_io",
			[]any{[]any{alSym("act"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("mlk"), alSym("i64"), []any{alSym("+"), alSym("act"), 64}}},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("mlk")},
				[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 216, 1},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("widx"),
							alSym("i64"),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("widx"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
							[]any{alSym("sys-void"), alSym("futex"), []any{alSym("+"), alSym("act"), 216}, 129, 1, 0, 0, 0},
							[]any{alSym("ret")},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("warr"),
									alSym("i64"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_workers_ptr"}},
										0,
									},
								},
								[]any{alSym("w"), alSym("i64"), 0},
								[]any{alSym("need_wake"), alSym("i64"), 0},
								[]any{alSym("wake_peer"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("=="), 1, 1},
								[]any{
									alSym("set!"),
									alSym("w"),
									[]any{alSym("+"), alSym("warr"), []any{alSym("*"), alSym("widx"), 192}},
								},
								[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("widx2"),
											alSym("i64"),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 8},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("widx2"), alSym("widx")},
										[]any{
											alSym("progn"),
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16},
													5,
												},
												[]any{
													alSym("progn"),
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 0},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, 0},
													[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("w"), alSym("act")},
													[]any{alSym("set!"), alSym("wake_peer"), 1},
													[]any{
														alSym("set!"),
														alSym("need_wake"),
														[]any{alSym("call"), "rt_acr_claim_worker_wake_ex", alSym("w")},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("!="), alSym("need_wake"), 0},
															[]any{
																alSym("=="),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 16},
															},
														},
														[]any{alSym("set!"), alSym("wake_peer"), 0},
													},
												},
											},
											[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
											[]any{alSym("break")},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
											[]any{alSym("set!"), alSym("widx"), alSym("widx2")},
											[]any{alSym("if"), []any{alSym("<"), alSym("widx"), 0}, []any{alSym("break")}},
										},
									},
								},
							},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("need_wake"), 0},
								[]any{alSym("call-void"), "rt_acr_signal_worker", alSym("w"), alSym("need_wake")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("wake_peer"), 0},
								[]any{alSym("call-void"), "rt_acr_wake_sleeping_peer", alSym("w")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_probe_fsgsbase",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("!="), []any{alSym("arch-id")}, 0}, []any{alSym("ret"), 0}},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("afd"),
						alSym("i64"),
						[]any{
							alSym("sys"),
							alSym("openat"),
							-100,
							[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_auxv_path"}},
							524288,
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("afd"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("abuf"), alSym("ptr"), []any{alSym("alloca"), 1024}},
						[]any{alSym("rem"), alSym("i64"), 0},
						[]any{alSym("use_fsgs"), alSym("i64"), 0},
						[]any{alSym("done_aux"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), alSym("done_aux"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("nr"),
									alSym("i64"),
									[]any{
										alSym("sys"),
										alSym("read"),
										alSym("afd"),
										[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("abuf")}, alSym("rem")},
										[]any{alSym("-"), 1024, alSym("rem")},
									},
								},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("nr"), -4}, []any{alSym("continue")}},
							[]any{alSym("if"), []any{alSym("<="), alSym("nr"), 0}, []any{alSym("break")}},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("tot"), alSym("i64"), []any{alSym("+"), alSym("rem"), alSym("nr")}},
									[]any{alSym("off"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("off"), 16}, alSym("tot")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("at"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), alSym("abuf"), alSym("off")},
											},
											[]any{
												alSym("av"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), alSym("abuf"), []any{alSym("+"), alSym("off"), 8}},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("at"), 0},
											[]any{alSym("progn"), []any{alSym("set!"), alSym("done_aux"), 1}, []any{alSym("break")}},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("=="), alSym("at"), 26},
												[]any{alSym("!="), []any{alSym("and"), alSym("av"), 2}, 0},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("use_fsgs"), 1},
												[]any{alSym("set!"), alSym("done_aux"), 1},
												[]any{alSym("break")},
											},
										},
									},
									[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 16}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("done_aux"), 0},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("new_rem"), alSym("i64"), []any{alSym("-"), alSym("tot"), alSym("off")}}},
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("off"), 0},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("j"), alSym("i64"), 0}},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("j"), alSym("new_rem")},
													[]any{
														alSym("store"),
														alSym("i8"),
														alSym("abuf"),
														alSym("j"),
														[]any{alSym("load"), alSym("i8"), alSym("abuf"), []any{alSym("+"), alSym("off"), alSym("j")}},
													},
													[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
												},
											},
										},
										[]any{alSym("set!"), alSym("rem"), alSym("new_rem")},
									},
								},
							},
						},
					},
					[]any{alSym("sys-void"), alSym("close"), alSym("afd")},
					[]any{alSym("ret"), alSym("use_fsgs")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_probe_pagesz",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("apple"), []any{alSym("ret"), 16384}},
				[]any{
					alSym("portable"),
					[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, []any{alSym("ret"), 4096}},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("afd"),
								alSym("i64"),
								[]any{
									alSym("sys"),
									alSym("openat"),
									-100,
									[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_auxv_path"}},
									524288,
									0,
								},
							},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("afd"), 0}, []any{alSym("ret"), 65536}},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("abuf"), alSym("ptr"), []any{alSym("alloca"), 1024}},
								[]any{alSym("tot"), alSym("i64"), 0},
								[]any{alSym("pg"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("tot"), 1024},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("nr"),
											alSym("i64"),
											[]any{
												alSym("sys"),
												alSym("read"),
												alSym("afd"),
												[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("abuf")}, alSym("tot")},
												[]any{alSym("-"), 1024, alSym("tot")},
											},
										},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("nr"), -4}, []any{alSym("continue")}},
									[]any{alSym("if"), []any{alSym("<="), alSym("nr"), 0}, []any{alSym("break")}},
									[]any{alSym("set!"), alSym("tot"), []any{alSym("+"), alSym("tot"), alSym("nr")}},
								},
							},
							[]any{alSym("sys-void"), alSym("close"), alSym("afd")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("off"), alSym("i64"), 0}},
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("off"), 16}, alSym("tot")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("at"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), alSym("abuf"), alSym("off")},
											},
										},
										[]any{alSym("if"), []any{alSym("=="), alSym("at"), 0}, []any{alSym("break")}},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("at"), 6},
											[]any{
												alSym("progn"),
												[]any{
													alSym("set!"),
													alSym("pg"),
													[]any{alSym("load"), alSym("i64"), alSym("abuf"), []any{alSym("+"), alSym("off"), 8}},
												},
												[]any{alSym("break")},
											},
										},
									},
									[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 16}},
								},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("pg"), 0}, []any{alSym("ret"), 65536}},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("pg"), 4096},
									[]any{alSym("=="), alSym("pg"), 16384},
									[]any{alSym("=="), alSym("pg"), 65536},
								},
								[]any{alSym("ret"), alSym("pg")},
							},
							[]any{alSym("ret"), 0},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_ensure_sched",
			nil,
			alSym("->"),
			nil,
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_inited"}},
						0,
					},
					0,
				},
				[]any{alSym("ret")},
			},
			[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
			[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "acr_d_sym_ok"}},
			[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "acr_d_sym_err"}},
			[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "acr_d_sym_down"}},
			[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "acr_d_sym_normal"}},
			[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "acr_d_sym_error"}},
			[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "acr_d_sym_noproc"}},
			[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "acr_d_sym_exit"}},
			[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "acr_d_sym_kill"}},
			[]any{alSym("call"), "rt_acr_tbl_ensure"},
			[]any{alSym("call"), "rt_acr_ensure_main"},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("slk"), alSym("i64"), []any{alSym("sym-addr"), "acr_sched_lock"}}},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("slk")},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_inited"}},
							0,
						},
						0,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("slk")},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("tfd"), alSym("i64"), []any{alSym("sys"), alSym("fcntl"), 0, 1030, 512}}},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("tfd"), 0},
						[]any{alSym("sys-void"), alSym("close"), alSym("tfd")},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ncpu"), alSym("i64"), []any{alSym("call"), "rt_w2p_count_online_cpus"}},
						[]any{
							alSym("def_w"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("ncpu"), 0},
								1,
								[]any{alSym("if"), []any{alSym(">"), alSym("ncpu"), 4}, 4, alSym("ncpu")},
							},
						},
						[]any{alSym("sim_seed"), alSym("i64"), []any{alSym("call"), "rt_acr_parse_sim_seed"}},
						[]any{
							alSym("nw_env"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_acr_parse_env_u64",
								[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_workers"}},
								18,
								alSym("def_w"),
								1,
								64,
							},
						},
						[]any{
							alSym("nw"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("!="), alSym("sim_seed"), 0}, 1, alSym("nw_env")},
						},
						[]any{
							alSym("budget"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_acr_parse_env_u64",
								[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_budget"}},
								17,
								2000,
								1,
								100000000,
							},
						},
						[]any{
							alSym("stk_kb"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_acr_parse_env_u64",
								[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_stack_kb"}},
								19,
								256,
								64,
								2048,
							},
						},
						[]any{
							alSym("mframe"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_max_frame"}},
								0,
							},
						},
						[]any{
							alSym("guard_bytes"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("arch-id")}, 1},
								[]any{
									alSym("+"),
									278528,
									[]any{alSym("and"), []any{alSym("+"), alSym("mframe"), 16383}, -16384},
								},
								[]any{alSym("+"), 266240, []any{alSym("and"), []any{alSym("+"), alSym("mframe"), 4095}, -4096}},
							},
						},
						[]any{
							alSym("stk_bytes"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("arch-id")}, 1},
									[]any{alSym("and"), []any{alSym("+"), []any{alSym("*"), alSym("stk_kb"), 1024}, 16383}, -16384},
									[]any{alSym("and"), []any{alSym("+"), []any{alSym("*"), alSym("stk_kb"), 1024}, 4095}, -4096},
								},
								alSym("guard_bytes"),
							},
						},
						[]any{
							alSym("max_live"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_acr_parse_env_u64",
								[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_max_live"}},
								19,
								100000,
								1,
								1000000,
							},
						},
						[]any{
							alSym("max_mbox"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_acr_parse_env_u64",
								[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_max_mbox"}},
								19,
								1000000,
								1,
								100000000,
							},
						},
						[]any{
							alSym("pool_cap"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_acr_parse_env_u64",
								[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_pool_cap"}},
								19,
								256,
								0,
								256,
							},
						},
						[]any{
							alSym("steal_env"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_acr_parse_env_u64",
								[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_work_steal"}},
								21,
								1,
								0,
								1,
							},
						},
						[]any{
							alSym("steal_en"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("!="), alSym("sim_seed"), 0}, 0, alSym("steal_env")},
						},
						[]any{
							alSym("guard_pg"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_acr_parse_env_u64",
								[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_guard_pages"}},
								22,
								0,
								0,
								1,
							},
						},
						[]any{
							alSym("slab_en"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("guard_pg"), 0},
								0,
								[]any{
									alSym("call"),
									"rt_acr_parse_env_u64",
									[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_slab"}},
									15,
									1,
									0,
									1,
								},
							},
						},
						[]any{
							alSym("nur_kb"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_acr_parse_env_u64",
								[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_nursery_kb"}},
								21,
								16,
								16,
								256,
							},
						},
						[]any{
							alSym("nur_bytes"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("arch-id")}, 1},
								[]any{alSym("and"), []any{alSym("+"), []any{alSym("*"), alSym("nur_kb"), 1024}, 16383}, -16384},
								[]any{alSym("and"), []any{alSym("+"), []any{alSym("*"), alSym("nur_kb"), 1024}, 4095}, -4096},
							},
						},
						[]any{
							alSym("tc_cache"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_acr_parse_env_u64",
								[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_tc_cache"}},
								19,
								1024,
								0,
								1000000,
							},
						},
						[]any{
							alSym("fsgs_env"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_acr_parse_env_u64",
								[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_fsgsbase"}},
								19,
								1,
								0,
								1,
							},
						},
						[]any{
							alSym("use_fsgs"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("fsgs_env"), 0},
								[]any{alSym("call"), "rt_acr_probe_fsgsbase"},
								0,
							},
						},
						[]any{alSym("tc_pgsz"), alSym("i64"), []any{alSym("call"), "rt_acr_probe_pagesz"}},
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_use_fsgsbase"}},
						0,
						alSym("use_fsgs"),
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_pgsz"}},
						0,
						alSym("tc_pgsz"),
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sim_seed"}},
						0,
						alSym("sim_seed"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sim_rng"}},
						0,
						alSym("sim_seed"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sim_started"}},
						0,
						0,
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("sim_seed"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("fail_reattach"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_acr_parse_env_u64",
										[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_sim_tc_oom"}},
										21,
										0,
										0,
										1,
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sim_tc_oom"}},
								0,
								alSym("fail_reattach"),
							},
						},
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_enabled"}},
						0,
						alSym("slab_en"),
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nursery_bytes"}},
						0,
						alSym("nur_bytes"),
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_cache"}},
						0,
						alSym("tc_cache"),
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_pool_cap"}},
						0,
						alSym("pool_cap"),
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_steal_enabled"}},
						0,
						alSym("steal_en"),
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nworkers"}},
						0,
						alSym("nw"),
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slice_budget"}},
						0,
						alSym("budget"),
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_stack_bytes"}},
						0,
						alSym("stk_bytes"),
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_guard_bytes"}},
						0,
						alSym("guard_bytes"),
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_max_live"}},
						0,
						alSym("max_live"),
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_max_mbox"}},
						0,
						alSym("max_mbox"),
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("wbytes"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("+"), []any{alSym("*"), alSym("nw"), 192}, 4095}, -4096},
							},
							[]any{
								alSym("warr"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("mmap"), 0, alSym("wbytes"), 3, 34, -1, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<="), alSym("warr"), 0},
								[]any{alSym("u>"), alSym("warr"), -4096},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("slk")},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_sched_err"}},
								[]any{alSym("ret")},
							},
						},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_workers_ptr"}},
							0,
							alSym("warr"),
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("i"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("nw")},
								[]any{
									alSym("impl"),
									[]any{
										alSym("apple"),
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("w"),
													alSym("i64"),
													[]any{alSym("+"), alSym("warr"), []any{alSym("*"), alSym("i"), 192}},
												},
												[]any{
													alSym("tc"),
													alSym("i64"),
													[]any{alSym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0},
												},
												[]any{alSym("tid_out"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("tc"), 0},
												[]any{
													alSym("progn"),
													[]any{alSym("call-void"), "rt_spin_unlock", alSym("slk")},
													[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_sched_err"}},
													[]any{alSym("ret")},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("slab_en"), 0},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("etc"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 131072, 3, 34, -1, 0}}},
													[]any{
														alSym("if"),
														[]any{alSym("or"), []any{alSym("<="), alSym("etc"), 0}, []any{alSym("u>"), alSym("etc"), -4096}},
														[]any{
															alSym("progn"),
															[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
															[]any{alSym("call-void"), "rt_spin_unlock", alSym("slk")},
															[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_sched_err"}},
															[]any{alSym("ret")},
														},
													},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 124104, alSym("etc")},
												},
											},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72, alSym("i")},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("w")},
												184,
												alSym("sim_seed"),
											},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48, alSym("tc")},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122880}},
												0,
												1125899906842624,
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122888}},
												0,
												0,
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122896}},
												0,
												alSym("w"),
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("<"),
													[]any{
														alSym("call"),
														"rt_pal_thread_spawn_tc",
														[]any{alSym("sym-addr"), "rt_acr_worker_entry"},
														alSym("w"),
														alSym("tc"),
														alSym("tid_out"),
													},
													0,
												},
												[]any{
													alSym("progn"),
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("slab_en"), 0},
														[]any{
															alSym("sys-void"),
															alSym("munmap"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 124104},
															131072,
														},
													},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
													[]any{alSym("call-void"), "rt_spin_unlock", alSym("slk")},
													[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_sched_err"}},
													[]any{alSym("ret")},
												},
											},
										},
									},
									[]any{
										alSym("android"),
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("w"),
													alSym("i64"),
													[]any{alSym("+"), alSym("warr"), []any{alSym("*"), alSym("i"), 192}},
												},
												[]any{
													alSym("tc"),
													alSym("i64"),
													[]any{alSym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0},
												},
												[]any{alSym("tid_out"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("tc"), 0},
												[]any{
													alSym("progn"),
													[]any{alSym("call-void"), "rt_spin_unlock", alSym("slk")},
													[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_sched_err"}},
													[]any{alSym("ret")},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("slab_en"), 0},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("etc"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 131072, 3, 34, -1, 0}}},
													[]any{
														alSym("if"),
														[]any{alSym("or"), []any{alSym("<="), alSym("etc"), 0}, []any{alSym("u>"), alSym("etc"), -4096}},
														[]any{
															alSym("progn"),
															[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
															[]any{alSym("call-void"), "rt_spin_unlock", alSym("slk")},
															[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_sched_err"}},
															[]any{alSym("ret")},
														},
													},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 124104, alSym("etc")},
												},
											},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72, alSym("i")},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("w")},
												184,
												alSym("sim_seed"),
											},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48, alSym("tc")},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122880}},
												0,
												1125899906842624,
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122888}},
												0,
												0,
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122896}},
												0,
												alSym("w"),
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("<"),
													[]any{
														alSym("call"),
														"rt_pal_thread_spawn_tc",
														[]any{alSym("sym-addr"), "rt_acr_worker_entry"},
														alSym("w"),
														alSym("tc"),
														alSym("tid_out"),
													},
													0,
												},
												[]any{
													alSym("progn"),
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("slab_en"), 0},
														[]any{
															alSym("sys-void"),
															alSym("munmap"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 124104},
															131072,
														},
													},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
													[]any{alSym("call-void"), "rt_spin_unlock", alSym("slk")},
													[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_sched_err"}},
													[]any{alSym("ret")},
												},
											},
										},
									},
									[]any{
										alSym("portable"),
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("w"),
													alSym("i64"),
													[]any{alSym("+"), alSym("warr"), []any{alSym("*"), alSym("i"), 192}},
												},
												[]any{
													alSym("map_sz"),
													alSym("i64"),
													[]any{alSym("if"), []any{alSym("=="), alSym("slab_en"), 0}, 2097152, 2228224},
												},
												[]any{
													alSym("stk"),
													alSym("i64"),
													[]any{alSym("sys"), alSym("mmap"), 0, alSym("map_sz"), 3, 34, -1, 0},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("or"), []any{alSym("<="), alSym("stk"), 0}, []any{alSym("u>"), alSym("stk"), -4096}},
												[]any{
													alSym("progn"),
													[]any{alSym("call-void"), "rt_spin_unlock", alSym("slk")},
													[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_sched_err"}},
													[]any{alSym("ret")},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("<"), []any{alSym("sys"), alSym("mprotect"), alSym("stk"), 4096, 0}, 0},
												[]any{
													alSym("progn"),
													[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), alSym("map_sz")},
													[]any{alSym("call-void"), "rt_spin_unlock", alSym("slk")},
													[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_sched_err"}},
													[]any{alSym("ret")},
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("tc"),
														alSym("i64"),
														[]any{
															alSym("call"),
															"rt_w2p_alloc_thread_tc",
															0,
															3,
															0,
															[]any{alSym("+"), alSym("stk"), 131072},
															0,
															0,
															0,
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("tc"), 0},
													[]any{
														alSym("progn"),
														[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), alSym("map_sz")},
														[]any{alSym("call-void"), "rt_spin_unlock", alSym("slk")},
														[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_sched_err"}},
														[]any{alSym("ret")},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("slab_en"), 0},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("tc")},
														124104,
														[]any{alSym("+"), alSym("stk"), 2097152},
													},
												},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72, alSym("i")},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("w")},
													184,
													alSym("sim_seed"),
												},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48, alSym("tc")},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122880}},
													0,
													1125899906842624,
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122888}},
													0,
													0,
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122896}},
													0,
													alSym("w"),
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("tid"),
															alSym("i64"),
															[]any{
																alSym("call"),
																"rt_clone_thread",
																[]any{alSym("sym-addr"), "rt_acr_worker_entry"},
																alSym("w"),
																[]any{alSym("+"), alSym("stk"), 2097136},
																alSym("tc"),
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("<"), alSym("tid"), 0},
														[]any{
															alSym("progn"),
															[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
															[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), alSym("map_sz")},
															[]any{alSym("call-void"), "rt_spin_unlock", alSym("slk")},
															[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_sched_err"}},
															[]any{alSym("ret")},
														},
													},
												},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("j"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("j"), alSym("nw")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("w"),
											alSym("i64"),
											[]any{alSym("+"), alSym("warr"), []any{alSym("*"), alSym("j"), 192}},
										},
									},
									[]any{
										alSym("while"),
										[]any{
											alSym("=="),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 64},
											0,
										},
										[]any{alSym("sys-void"), alSym("futex"), []any{alSym("+"), alSym("w"), 64}, 128, 0, 0, 0, 0},
									},
								},
								[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
							},
						},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_inited"}},
							0,
							1,
						},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("slk")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reclaim_heap_keep_rb",
			[]any{[]any{alSym("tc"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("call-void"), "rt_w2p_pool_reset_scratch"},
			[]any{alSym("tc-store"), alSym("is-major"), 0},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69632}},
						0,
					},
					0,
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
						[]any{alSym("oe"), alSym("i64"), []any{alSym("tc-load"), alSym("old-end")}},
						[]any{alSym("alt_s"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-start")}},
						[]any{alSym("alt_e"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-end")}},
						[]any{alSym("rb"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-buf")}},
						[]any{alSym("rc"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-cap")}},
						[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("os"), 0},
							[]any{alSym("u>"), alSym("oe"), alSym("os")},
						},
						[]any{
							alSym("sys-void"),
							alSym("munmap"),
							alSym("os"),
							[]any{alSym("-"), alSym("oe"), alSym("os")},
						},
					},
					[]any{alSym("tc-store"), alSym("old-start"), 0},
					[]any{alSym("tc-store"), alSym("old-end"), 0},
					[]any{alSym("tc-store"), alSym("old-bump"), 0},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("alt_s"), 0},
							[]any{alSym("!="), alSym("alt_s"), alSym("os")},
							[]any{alSym("!="), alSym("alt_s"), alSym("ns")},
							[]any{alSym("u>"), alSym("alt_e"), alSym("alt_s")},
						},
						[]any{
							alSym("sys-void"),
							alSym("munmap"),
							alSym("alt_s"),
							[]any{alSym("-"), alSym("alt_e"), alSym("alt_s")},
						},
					},
					[]any{alSym("tc-store"), alSym("old-alt-start"), 0},
					[]any{alSym("tc-store"), alSym("old-alt-end"), 0},
					[]any{alSym("tc-store"), alSym("remset-count"), 0},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("!="), alSym("rb"), 0}, []any{alSym("!="), alSym("rc"), 512}},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("rc"), 0},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("rb"), []any{alSym("shl"), alSym("rc"), 3}},
							},
							[]any{alSym("tc-store"), alSym("remset-buf"), 0},
							[]any{alSym("tc-store"), alSym("remset-cap"), 0},
						},
					},
					[]any{
						alSym("tc-store"),
						alSym("semi-size"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nursery_bytes"}},
							0,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_actor_catch",
			[]any{[]any{alSym("msg"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{
						alSym("sv"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122920}},
							0,
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122904}},
					0,
					[]any{
						alSym("+"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122904}},
							0,
						},
						1,
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63392}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 504}},
					0,
					0,
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69632}},
							0,
						},
						0,
					},
					[]any{alSym("progn"), []any{alSym("sys-void"), alSym("exit_group"), 125}, []any{alSym("ret")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sv"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "acr_d_err_pfx"}},
						[]any{alSym("call-void"), "rt_write_cstr", 2, alSym("msg")},
						[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "acr_d_nl"}},
						[]any{alSym("sys-void"), alSym("exit_group"), 1},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 344}},
					0,
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sv")}, 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 352}},
					0,
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sv")}, 8},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 360}},
					0,
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sv")}, 16},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 376}},
					0,
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sv")}, 24},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 384}},
					0,
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sv")}, 32},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 392}},
					0,
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sv")}, 40},
				},
				[]any{alSym("call-void"), "rt_sb_unlock_locks", alSym("msg")},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("node"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
									0,
								},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("node"), 0}, []any{alSym("break")}},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
							0,
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), 33554424}},
								0,
							},
						},
						[]any{alSym("sys-void"), alSym("munmap"), alSym("node"), 33554432},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 280}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 288}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 296}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 304}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 480}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 488}},
					0,
					0,
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sblim"), alSym("i64"), []any{alSym("tc-load"), alSym("sb-stack-limit")}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("sblim"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("tc-store"), alSym("sb-stack-limit"), 0},
							[]any{alSym("sys-void"), alSym("munmap"), []any{alSym("-"), alSym("sblim"), 131072}, 16777216},
						},
					},
				},
				[]any{alSym("call-void"), "rt_acr_reclaim_heap_keep_rb", alSym("tc")},
				[]any{alSym("hp-set"), []any{alSym("tc-load"), alSym("nursery-start")}},
				[]any{alSym("hl-set"), []any{alSym("tc-load"), alSym("nursery-end")}},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122904}},
					0,
					0,
				},
				[]any{alSym("call-void"), "rt_acr_actor_finish", 1},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_apply_list_entry",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc0"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{
						alSym("act"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 122888}},
							0,
						},
					},
					[]any{alSym("sv"), alSym("ptr"), []any{alSym("alloca"), 48}},
					[]any{
						alSym("sw0"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 224},
					},
					[]any{
						alSym("sw1"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 232},
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 232, 0},
				[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 224, 0},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("sv"),
					0,
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 344}},
						0,
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("sv"),
					8,
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 352}},
						0,
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("sv"),
					16,
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 360}},
						0,
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("sv"),
					24,
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 376}},
						0,
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("sv"),
					32,
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 384}},
						0,
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("sv"),
					40,
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 392}},
						0,
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 122920}},
					0,
					[]any{alSym("ptr->i64"), alSym("sv")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 192},
						2,
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("kmsg"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 112},
							},
						},
						[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("act")}, 104, []any{nil}},
						[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 112, 0},
						[]any{alSym("call-void"), "rt_acr_sarg_free", alSym("kmsg")},
						[]any{alSym("call-void"), "rt_acr_actor_finish", 1},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 63392}},
					0,
					[]any{alSym("sym-addr"), "rt_acr_actor_catch"},
				},
				[]any{alSym("tc-store"), alSym("sandbox"), 0},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("fn"),
							alSym("val"),
							[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("act")}, 104},
						},
						[]any{
							alSym("amsg"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 112},
						},
					},
					[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("act")}, 104, []any{nil}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("args"), alSym("val"), []any{nil}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("amsg"), 0},
							[]any{
								alSym("if"),
								[]any{alSym("u<="), alSym("amsg"), 15},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("w0"), alSym("i64"), alSym("sw0")},
										[]any{alSym("w1"), alSym("i64"), alSym("sw1")},
										[]any{alSym("argc"), alSym("i64"), []any{alSym("and"), alSym("amsg"), 3}},
										[]any{alSym("v0"), alSym("val"), []any{nil}},
									},
									[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 112, 0},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("amsg"), 4}, 0},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("p0"), alSym("i64"), []any{alSym("call"), "rt_alloc", 16}}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("p0"), 0},
												[]any{alSym("call-void"), "rt_gc_oom"},
												[]any{
													alSym("progn"),
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p0")}, 0, 4168},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p0")}, 8, alSym("w0")},
													[]any{alSym("set!"), alSym("v0"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p0"), 5}}},
												},
											},
										},
										[]any{
											alSym("set!"),
											alSym("v0"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("w0"), 6},
												[]any{alSym("true")},
												[]any{alSym("i64->val"), alSym("w0")},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("argc"), 1},
										[]any{alSym("set!"), alSym("args"), []any{alSym("call"), "rt_b_cons", alSym("v0"), []any{nil}}},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("v1"), alSym("val"), []any{nil}}},
											[]any{
												alSym("if"),
												[]any{alSym("!="), []any{alSym("and"), alSym("amsg"), 8}, 0},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("p1"), alSym("i64"), []any{alSym("call"), "rt_alloc", 16}}},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("p1"), 0},
														[]any{alSym("call-void"), "rt_gc_oom"},
														[]any{
															alSym("progn"),
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p1")}, 0, 4168},
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p1")}, 8, alSym("w1")},
															[]any{alSym("set!"), alSym("v1"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p1"), 5}}},
														},
													},
												},
												[]any{
													alSym("set!"),
													alSym("v1"),
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("w1"), 6},
														[]any{alSym("true")},
														[]any{alSym("i64->val"), alSym("w1")},
													},
												},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("tail1"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("v1"), []any{nil}}}},
												[]any{
													alSym("set!"),
													alSym("args"),
													[]any{alSym("call"), "rt_b_cons", alSym("v0"), alSym("tail1")},
												},
											},
										},
									},
								},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("dec"), alSym("val")}, []any{alSym("ok"), alSym("i64")}},
									[]any{alSym("call"), "rt_wire_decode", alSym("amsg")},
									[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 112, 0},
									[]any{alSym("call-void"), "rt_acr_sarg_free", alSym("amsg")},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("ok"), 0},
										[]any{alSym("set!"), alSym("args"), alSym("dec")},
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("_ign"),
									alSym("val"),
									[]any{alSym("call-rt"), "rt_apply_list", alSym("fn"), alSym("args")},
								},
							},
							[]any{alSym("ret"), []any{nil}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_actor_entry",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_acr_finish_handoff"},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("_res"), alSym("val"), []any{alSym("call"), "rt_acr_apply_list_entry"}}},
				[]any{alSym("call-void"), "rt_acr_actor_finish", 0},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_actor_finish",
			[]any{[]any{alSym("err_in"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc1"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{
						alSym("act"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 122888}},
							0,
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("is_err"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("err_in"), 0},
									[]any{
										alSym("!="),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 192},
										2,
									},
								},
								0,
								1,
							},
						},
						[]any{
							alSym("pbatch"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 232},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("pbatch"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 224, 0},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 232, 0},
							[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("pbatch")},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 63392}},
						0,
						0,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 122920}},
						0,
						0,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 122904}},
						0,
						1,
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("node"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 400}},
										0,
									},
								},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("node"), 0}, []any{alSym("break")}},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 400}},
								0,
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), 33554424}},
									0,
								},
							},
							[]any{alSym("sys-void"), alSym("munmap"), alSym("node"), 33554432},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sblim"), alSym("i64"), []any{alSym("tc-load"), alSym("sb-stack-limit")}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("sblim"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("tc-store"), alSym("sb-stack-limit"), 0},
								[]any{alSym("sys-void"), alSym("munmap"), []any{alSym("-"), alSym("sblim"), 131072}, 16777216},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69648}},
								0,
							},
							0,
						},
						[]any{alSym("call-void"), "rt_w2p_sbin_release_all", 1},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69704}},
										0,
									},
									0,
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69704}},
									0,
									0,
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69712}},
										0,
									},
									0,
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69712}},
									0,
									0,
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69720}},
								0,
							},
							0,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1s_fut_weak_release_all", alSym("tc1"), 0},
							[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", alSym("tc1")},
							[]any{alSym("call-void"), "rt_w1s_fut_weak_unmap_tab", alSym("tc1")},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
							[]any{alSym("nsz"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-size")}},
							[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
							[]any{alSym("oe"), alSym("i64"), []any{alSym("tc-load"), alSym("old-end")}},
							[]any{alSym("alt_s"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-start")}},
							[]any{alSym("alt_e"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-end")}},
							[]any{alSym("rb"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-buf")}},
							[]any{alSym("rc"), alSym("i64"), []any{alSym("tc-load"), alSym("remset-cap")}},
						},
						[]any{alSym("hp-set"), 0},
						[]any{alSym("hl-set"), 0},
						[]any{alSym("tc-store"), alSym("nursery-start"), 0},
						[]any{alSym("tc-store"), alSym("nursery-end"), 0},
						[]any{alSym("tc-store"), alSym("nursery-size"), 0},
						[]any{alSym("tc-store"), alSym("old-start"), 0},
						[]any{alSym("tc-store"), alSym("old-end"), 0},
						[]any{alSym("tc-store"), alSym("old-bump"), 0},
						[]any{alSym("tc-store"), alSym("old-alt-start"), 0},
						[]any{alSym("tc-store"), alSym("old-alt-end"), 0},
						[]any{alSym("tc-store"), alSym("remset-buf"), 0},
						[]any{alSym("tc-store"), alSym("remset-count"), 0},
						[]any{alSym("tc-store"), alSym("remset-cap"), 0},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("base_nsz"),
									alSym("i64"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nursery_bytes"}},
										0,
									},
								},
								[]any{
									alSym("stk1"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40},
								},
								[]any{
									alSym("ssz1"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 48},
								},
								[]any{
									alSym("slab1"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("stk1"), 0},
											[]any{
												alSym("!="),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_enabled"}},
													0,
												},
												0,
											},
										},
										1,
										0,
									},
								},
								[]any{
									alSym("cns"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("slab1"), 0},
										[]any{alSym("+"), []any{alSym("+"), alSym("stk1"), alSym("ssz1")}, 3456},
										[]any{alSym("+"), alSym("tc1"), 123008},
									},
								},
								[]any{
									alSym("keep_ns"),
									alSym("i64"),
									[]any{alSym("if"), []any{alSym("=="), alSym("ns"), alSym("cns")}, 1, 0},
								},
								[]any{
									alSym("keep_rb"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("rb"), []any{alSym("+"), alSym("cns"), alSym("base_nsz")}},
										1,
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("keep_ns"), 0},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 122968}},
									0,
									alSym("ns"),
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 122968}},
										0,
										0,
									},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym("!="), alSym("ns"), 0}, []any{alSym(">"), alSym("nsz"), 0}},
										[]any{alSym("sys-void"), alSym("munmap"), alSym("ns"), alSym("nsz")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("keep_rb"), 0},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 122976}},
									0,
									alSym("rb"),
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 122976}},
										0,
										0,
									},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym("!="), alSym("rb"), 0}, []any{alSym(">"), alSym("rc"), 0}},
										[]any{alSym("sys-void"), alSym("munmap"), alSym("rb"), []any{alSym("shl"), alSym("rc"), 3}},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("os"), 0},
								[]any{alSym("u>"), alSym("oe"), alSym("os")},
							},
							[]any{
								alSym("sys-void"),
								alSym("munmap"),
								alSym("os"),
								[]any{alSym("-"), alSym("oe"), alSym("os")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("alt_s"), 0},
								[]any{alSym("!="), alSym("alt_s"), alSym("os")},
								[]any{alSym("!="), alSym("alt_s"), alSym("ns")},
								[]any{alSym("u>"), alSym("alt_e"), alSym("alt_s")},
							},
							[]any{
								alSym("sys-void"),
								alSym("munmap"),
								alSym("alt_s"),
								[]any{alSym("-"), alSym("alt_e"), alSym("alt_s")},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("is_err"), 0},
							[]any{
								alSym("=="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 192},
								2,
							},
						},
						[]any{alSym("set!"), alSym("is_err"), 1},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 122928}},
						0,
						[]any{alSym("if"), []any{alSym("=="), alSym("is_err"), 0}, 3, 4},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("w1"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 122896}},
									0,
								},
							},
							[]any{
								alSym("sched_rsp"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w1")}, 40},
							},
							[]any{
								alSym("sched_tc"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w1")}, 48},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_acr_ctx_switch",
							[]any{alSym("+"), alSym("act"), 24},
							alSym("sched_rsp"),
							alSym("sched_tc"),
						},
					},
					[]any{alSym("sys-void"), alSym("exit_group"), 124},
					[]any{alSym("ret")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_poll_slow",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{
						alSym("act"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122888}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("act"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122880}},
							0,
							1125899906842624,
						},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym(">"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122904}},
							0,
						},
						0,
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122912}},
							0,
							1,
						},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 192},
						2,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_killed"}},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("w"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122896}},
								0,
							},
						},
						[]any{
							alSym("sched_rsp"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 40},
						},
						[]any{
							alSym("sched_tc"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122912}},
						0,
						0,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122928}},
						0,
						1,
					},
					[]any{
						alSym("call-void"),
						"rt_acr_ctx_switch",
						[]any{alSym("+"), alSym("act"), 24},
						alSym("sched_rsp"),
						alSym("sched_tc"),
					},
					[]any{alSym("call-void"), "rt_acr_finish_handoff"},
					[]any{alSym("ret")},
				},
			},
		},
	}
}

// Return Alien-S v2 routines implementing the 7 ACR actor ABI entries and mailbox recv engine.
// local
func xaAcrRtAbiRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_park_evac",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{
						alSym("act"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122888}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("act"), 0},
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 248},
							0,
						},
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_enabled"}},
							0,
						},
						0,
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("<="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_attached"}},
							0,
						},
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_cache"}},
							0,
						},
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("stk"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40},
						},
						[]any{
							alSym("ssz"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 48},
						},
						[]any{
							alSym("top"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("+"), alSym("stk"), alSym("ssz")}, 2560},
						},
						[]any{alSym("cns"), alSym("i64"), []any{alSym("+"), alSym("top"), 896}},
						[]any{
							alSym("nsz"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nursery_bytes"}},
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("stk"), 0},
							[]any{alSym("=="), alSym("tc"), []any{alSym("+"), alSym("stk"), alSym("ssz")}},
						},
						[]any{alSym("ret")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{
								alSym("!="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 168},
								0,
							},
							[]any{
								alSym("=="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 192},
								2,
							},
						},
						[]any{alSym("ret")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("call"), "rt_acr_tc_clean", alSym("tc")}, 0},
						[]any{alSym("ret")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 16},
								alSym("cns"),
							},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 24},
								[]any{alSym("+"), alSym("cns"), alSym("nsz")},
							},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 120},
								[]any{alSym("+"), alSym("cns"), alSym("nsz")},
							},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 136},
								512,
							},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 64},
								0,
							},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 96},
								0,
							},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 280},
								0,
							},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 480},
								0,
							},
							[]any{
								alSym("!="),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69648}},
									0,
								},
								0,
							},
							[]any{
								alSym("!="),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
									0,
								},
								0,
							},
						},
						[]any{alSym("ret")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 344},
								0,
							},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 352},
								0,
							},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 360},
								0,
							},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 376},
								0,
							},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 384},
								0,
							},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 392},
								0,
							},
						},
						[]any{alSym("ret")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sv"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122920}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("u<"), alSym("sv"), alSym("stk")},
								[]any{alSym("u>"), []any{alSym("+"), alSym("sv"), 48}, alSym("top")},
							},
							[]any{alSym("ret")},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{
									alSym("!="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sv")}, 0},
									0,
								},
								[]any{
									alSym("!="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sv")}, 8},
									0,
								},
								[]any{
									alSym("!="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sv")}, 16},
									0,
								},
								[]any{
									alSym("!="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sv")}, 24},
									0,
								},
								[]any{
									alSym("!="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sv")}, 32},
									0,
								},
								[]any{
									alSym("!="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sv")}, 40},
									0,
								},
							},
							[]any{alSym("ret")},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("used"), alSym("i64"), []any{alSym("-"), []any{alSym("hp-get")}, alSym("cns")}},
							[]any{alSym("fpv"), alSym("i64"), []any{alSym("fp-get")}},
							[]any{
								alSym("os"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 40},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("used"), 0},
								[]any{alSym(">"), alSym("used"), alSym("nsz")},
								[]any{alSym("u<="), alSym("fpv"), alSym("stk")},
								[]any{alSym("u>="), alSym("fpv"), alSym("top")},
							},
							[]any{alSym("ret")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("os"), 0},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym(">"), alSym("used"), 1024},
									[]any{
										alSym("!="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 104},
										0,
									},
									[]any{
										alSym("!="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 112},
										0,
									},
									[]any{
										alSym("!="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 128},
										0,
									},
								},
								[]any{alSym("ret")},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("u>"),
									[]any{
										alSym("+"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 56},
										alSym("used"),
									},
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 48},
								},
								[]any{alSym("ret")},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("himg"),
									alSym("i64"),
									[]any{alSym("if"), []any{alSym("=="), alSym("os"), 0}, alSym("used"), 0},
								},
								[]any{
									alSym("need"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{
											alSym("+"),
											[]any{alSym("+"), 64, alSym("himg")},
											[]any{
												alSym("+"),
												32,
												[]any{alSym("shl"), []any{alSym("call"), "rt_acr_snap_nnz", alSym("tc")}, 3},
											},
										},
										[]any{alSym("+"), []any{alSym("-"), alSym("top"), alSym("fpv")}, 256},
									},
								},
								[]any{alSym("cls"), alSym("i64"), []any{alSym("shr"), []any{alSym("-"), alSym("need"), 1}, 6}},
							},
							[]any{alSym("if"), []any{alSym(">"), alSym("cls"), 31}, []any{alSym("ret")}},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("blk"), alSym("i64"), []any{alSym("call"), "rt_acr_cblk_alloc", alSym("cls")}}},
								[]any{alSym("if"), []any{alSym("=="), alSym("blk"), 0}, []any{alSym("ret")}},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0, alSym("cls")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 24, 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("hlen"), alSym("i64"), 0},
										[]any{
											alSym("remcnt"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 128},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym(">"), alSym("used"), 0}, []any{alSym("!="), alSym("remcnt"), 0}},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("os"), 0},
											[]any{alSym("call-void"), "rt_gc_entry"},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("g0"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 144},
													},
													[]any{
														alSym("g1"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 152},
													},
													[]any{
														alSym("g2"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 160},
													},
													[]any{
														alSym("g3"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 168},
													},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("tc")},
													40,
													[]any{alSym("+"), alSym("blk"), 64},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("tc")},
													56,
													[]any{alSym("+"), alSym("blk"), 64},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("tc")},
													48,
													[]any{alSym("+"), []any{alSym("+"), alSym("blk"), 64}, alSym("used")},
												},
												[]any{alSym("call-void"), "rt_gc_entry"},
												[]any{
													alSym("set!"),
													alSym("hlen"),
													[]any{
														alSym("-"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 56},
														[]any{alSym("+"), alSym("blk"), 64},
													},
												},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 40, 0},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 48, 0},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 56, 0},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 144, alSym("g0")},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 152, alSym("g1")},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 160, alSym("g2")},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 168, alSym("g3")},
											},
										},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 16, alSym("hlen")},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("!="), []any{alSym("hp-get")}, alSym("cns")},
											[]any{
												alSym("!="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 128},
												0,
											},
										},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 24, 2},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 248, alSym("blk")},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_park_restore",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{
						alSym("act"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122888}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("act"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("blk"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 248},
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("blk"), 0}, []any{alSym("ret")}},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hlen"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 16},
							},
							[]any{
								alSym("fl"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 24},
							},
							[]any{
								alSym("ns"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 16},
							},
							[]any{
								alSym("ne"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 24},
							},
							[]any{
								alSym("nb"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 16},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("hlen"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("g0"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 144},
									},
									[]any{
										alSym("g1"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 152},
									},
									[]any{
										alSym("g2"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 160},
									},
									[]any{
										alSym("g3"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 168},
									},
									[]any{
										alSym("nsz0"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 32},
									},
									[]any{alSym("hb"), alSym("i64"), []any{alSym("+"), alSym("blk"), 64}},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 40, alSym("ns")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 56, alSym("ns")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 48, alSym("ne")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 16, alSym("hb")},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("tc")},
									24,
									[]any{alSym("+"), alSym("hb"), alSym("hlen")},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 32, alSym("hlen")},
								[]any{alSym("hp-set"), []any{alSym("+"), alSym("hb"), alSym("hlen")}},
								[]any{alSym("hl-set"), []any{alSym("+"), alSym("hb"), alSym("hlen")}},
								[]any{alSym("call-void"), "rt_gc_entry"},
								[]any{
									alSym("set!"),
									alSym("nb"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 56},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 16, alSym("ns")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 24, alSym("ne")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 32, alSym("nsz0")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 40, 0},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 48, 0},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 56, 0},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 144, alSym("g0")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 152, alSym("g1")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 160, alSym("g2")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 168, alSym("g3")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym(">"), alSym("hlen"), 0},
								[]any{alSym("=="), []any{alSym("and"), alSym("fl"), 2}, 0},
							},
							[]any{alSym("progn"), []any{alSym("hp-set"), alSym("nb")}, []any{alSym("hl-set"), alSym("ne")}},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 248, 0},
						[]any{alSym("call-void"), "rt_acr_cblk_free", alSym("blk")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_clock_now",
			[]any{[]any{alSym("stc"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
				[]any{
					alSym("if"),
					[]any{
						alSym(">"),
						alSym("now"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("stc"), 126464}},
							0,
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("stc"), 126464}},
						0,
						alSym("now"),
					},
				},
				[]any{alSym("ret"), alSym("now")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_dl_after",
			[]any{[]any{alSym("now"), alSym("i64")}, []any{alSym("rel_ns"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("<"), alSym("now"), 0}, []any{alSym("ret"), 1}},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("rel_ns"), []any{alSym("-"), 9223372036854775807, alSym("now")}},
				[]any{alSym("ret"), 9223372036854775807},
			},
			[]any{alSym("ret"), []any{alSym("+"), alSym("now"), alSym("rel_ns")}},
		},
		[]any{
			alSym("routine"),
			"rt_acr_park_timer_locked",
			[]any{
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("act"), alSym("i64")},
				[]any{alSym("park_dl"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("park_dl"), 0},
				[]any{
					alSym("progn"),
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("act")},
						128,
						alSym("park_dl"),
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 144},
							0,
						},
						[]any{
							alSym("ret"),
							[]any{alSym("call"), "rt_acr_timer_insert_locked", alSym("w"), alSym("act"), alSym("park_dl")},
						},
					},
					[]any{
						alSym("call-void"),
						"rt_acr_timer_update_locked",
						alSym("w"),
						alSym("act"),
						alSym("park_dl"),
					},
					[]any{alSym("ret"), 1},
				},
			},
			[]any{alSym("call-void"), "rt_acr_timer_remove_locked", alSym("w"), alSym("act")},
			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, 0},
			[]any{alSym("if"), []any{alSym(">"), alSym("park_dl"), -2}, []any{alSym("ret"), 1}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("stc"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48},
					},
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("stc"), 126472}},
							0,
						},
					},
					[]any{alSym("rel"), alSym("i64"), []any{alSym("-"), -2, alSym("park_dl")}},
					[]any{
						alSym("tk"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 144},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("n"), 32},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("dl"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_acr_dl_after",
									[]any{alSym("call"), "rt_acr_clock_now", alSym("stc")},
									alSym("rel"),
								},
							},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, alSym("dl")},
						[]any{
							alSym("ret"),
							[]any{alSym("call"), "rt_acr_timer_insert_locked", alSym("w"), alSym("act"), alSym("dl")},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("e"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("+"), alSym("stc"), 126488}, []any{alSym("shl"), alSym("n"), 5}},
						},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, -2},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("n"), 0},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("stc"), 126480}},
							0,
							alSym("tk"),
						},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("e")}, 0, alSym("act")},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("e")},
						8,
						[]any{alSym("call"), "rt_acr_park_key", alSym("act")},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("e")}, 16, alSym("rel")},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("e")}, 24, alSym("tk")},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("stc"), 126472}},
						0,
						[]any{alSym("+"), alSym("n"), 1},
					},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_park_key",
			[]any{[]any{alSym("act"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("ret"),
				[]any{
					alSym("or"),
					[]any{
						alSym("shl"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 0},
						32,
					},
					[]any{
						alSym("and"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 120},
						4294967295,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_arm_pending_locked",
			[]any{
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("stc"), alSym("i64")},
				[]any{alSym("tk"), alSym("i64")},
				[]any{alSym("all_p"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("stc"), 126472}},
							0,
						},
					},
					[]any{alSym("i"), alSym("i64"), 0},
					[]any{alSym("kept"), alSym("i64"), 0},
					[]any{alSym("now"), alSym("i64"), 0},
					[]any{alSym("requeued"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("e"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("+"), alSym("stc"), 126488}, []any{alSym("shl"), alSym("i"), 5}},
							},
							[]any{
								alSym("act"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("e")}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{
									alSym("=="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16},
									4,
								},
								[]any{
									alSym("=="),
									[]any{alSym("call"), "rt_acr_park_key", alSym("act")},
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("e")}, 8},
								},
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 8},
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72},
								},
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128},
									-2,
								},
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 144},
									0,
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("!="), alSym("all_p"), 0},
									[]any{
										alSym(">="),
										[]any{
											alSym("-"),
											alSym("tk"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("e"), 24}},
												0,
											},
										},
										2,
									},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("now"), 0},
										[]any{alSym("set!"), alSym("now"), []any{alSym("call"), "rt_acr_clock_now", alSym("stc")}},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("dl"),
												alSym("i64"),
												[]any{
													alSym("call"),
													"rt_acr_dl_after",
													alSym("now"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("e")}, 16},
												},
											},
										},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, alSym("dl")},
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{alSym("call"), "rt_acr_timer_insert_locked", alSym("w"), alSym("act"), alSym("dl")},
												0,
											},
											[]any{
												alSym("progn"),
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 0},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, 0},
												[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("w"), alSym("act")},
												[]any{alSym("set!"), alSym("requeued"), 1},
											},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("ke"),
											alSym("i64"),
											[]any{
												alSym("+"),
												[]any{alSym("+"), alSym("stc"), 126488},
												[]any{alSym("shl"), alSym("kept"), 5},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("ke"), alSym("e")},
										[]any{
											alSym("progn"),
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ke")}, 0, alSym("act")},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("ke")},
												8,
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("e")}, 8},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("ke")},
												16,
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("e")}, 16},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("ke")},
												24,
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("e")}, 24},
											},
										},
									},
									[]any{alSym("set!"), alSym("kept"), []any{alSym("+"), alSym("kept"), 1}},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("stc"), 126472}},
					0,
					alSym("kept"),
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("kept"), 0},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("stc"), 126480}},
						0,
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("stc"), 126512}},
							0,
						},
					},
				},
				[]any{alSym("ret"), alSym("requeued"), alSym("now")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_recv_mbox_impl",
			[]any{[]any{alSym("dl_ns"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val"), alSym("i64")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tc0"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("act0"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 122888}},
								0,
							},
						},
						[]any{
							alSym("is_green"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("!="), alSym("act0"), 0}, 1, 0},
						},
						[]any{
							alSym("act"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("act0"), 0},
								alSym("act0"),
								[]any{alSym("call"), "rt_acr_current_actor"},
							},
						},
						[]any{alSym("ts_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("is_green"), 0},
								[]any{
									alSym("=="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 192},
									2,
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_killed"}},
								[]any{alSym("ret"), []any{nil}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("is_green"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("hw"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 122960}},
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("hw"), 0},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("word"), alSym("i64"), []any{alSym("xor"), alSym("hw"), 3}}},
										[]any{
											alSym("store-rel"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 122960}},
											0,
											0,
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("and"), alSym("word"), 7}, 0},
											[]any{alSym("ret"), []any{alSym("i64->val"), alSym("word")}, 1},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("and"), alSym("word"), 7}, 2},
											[]any{alSym("ret"), []any{alSym("call"), "rt_acr_decode_local_down", alSym("word")}, 1},
										},
										[]any{
											alSym("ret"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("word"), 6},
												[]any{alSym("true")},
												[]any{alSym("i64->val"), alSym("word")},
											},
											1,
										},
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("sp"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 232},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("sp"), 0},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("ri"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 24},
										},
										[]any{
											alSym("word"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, alSym("ri"), 8, 40},
										},
										[]any{alSym("next_i"), alSym("i64"), []any{alSym("+"), alSym("ri"), 1}},
										[]any{alSym("p_car"), alSym("i64"), 0},
										[]any{alSym("p_cdr"), alSym("i64"), 0},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("word"), 4},
										[]any{
											alSym("progn"),
											[]any{
												alSym("set!"),
												alSym("p_car"),
												[]any{
													alSym("loadx"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("sp")},
													[]any{alSym("+"), alSym("ri"), 1},
													8,
													40,
												},
											},
											[]any{
												alSym("set!"),
												alSym("p_cdr"),
												[]any{
													alSym("loadx"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("sp")},
													[]any{alSym("+"), alSym("ri"), 2},
													8,
													40,
												},
											},
											[]any{alSym("set!"), alSym("next_i"), []any{alSym("+"), alSym("ri"), 3}},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("<"),
											alSym("next_i"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 32},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 24, alSym("next_i")},
											[]any{
												alSym("store-rel"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("act")},
												224,
												[]any{
													alSym("-"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 224},
													1,
												},
											},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 224, 0},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 232, 0},
											[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("sp")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("word"), 4},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("vc"),
													alSym("val"),
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("p_car"), 6},
														[]any{alSym("true")},
														[]any{alSym("i64->val"), alSym("p_car")},
													},
												},
												[]any{
													alSym("vd"),
													alSym("val"),
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("p_cdr"), 6},
														[]any{alSym("true")},
														[]any{alSym("i64->val"), alSym("p_cdr")},
													},
												},
											},
											[]any{alSym("ret"), []any{alSym("call"), "rt_b_cons", alSym("vc"), alSym("vd")}, 1},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("and"), alSym("word"), 7}, 2},
										[]any{alSym("ret"), []any{alSym("call"), "rt_acr_decode_local_down", alSym("word")}, 1},
									},
									[]any{
										alSym("ret"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("word"), 6},
											[]any{alSym("true")},
											[]any{alSym("i64->val"), alSym("word")},
										},
										1,
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("mlk"), alSym("i64"), []any{alSym("+"), alSym("act"), 64}},
								[]any{alSym("m"), alSym("i64"), 0},
								[]any{alSym("mseq"), alSym("i64"), 0},
							},
							[]any{alSym("call-void"), "rt_spin_lock", alSym("mlk")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("inline_word"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 200},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("inline_word"), 0},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("word"), alSym("i64"), []any{alSym("xor"), alSym("inline_word"), 3}}},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 200, 0},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("act")},
											168,
											[]any{
												alSym("-"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 168},
												1,
											},
										},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("and"), alSym("word"), 7}, 0},
											[]any{alSym("ret"), []any{alSym("i64->val"), alSym("word")}, 1},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("and"), alSym("word"), 7}, 2},
											[]any{alSym("ret"), []any{alSym("call"), "rt_acr_decode_local_down", alSym("word")}, 1},
										},
										[]any{
											alSym("ret"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("word"), 6},
												[]any{alSym("true")},
												[]any{alSym("i64->val"), alSym("word")},
											},
											1,
										},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("m"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 72},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("m"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("detach"), alSym("i64"), 1},
										[]any{
											alSym("immediate"),
											alSym("i64"),
											[]any{
												alSym("and"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 16},
												[]any{alSym("shl"), 1, 59},
											},
										},
										[]any{alSym("word"), alSym("i64"), 0},
										[]any{alSym("p_car"), alSym("i64"), 0},
										[]any{alSym("p_cdr"), alSym("i64"), 0},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("act")},
										168,
										[]any{
											alSym("-"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 168},
											1,
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("immediate"), 0},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("ri"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 24},
												},
												[]any{alSym("next_i"), alSym("i64"), []any{alSym("+"), alSym("ri"), 1}},
											},
											[]any{
												alSym("set!"),
												alSym("word"),
												[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, alSym("ri"), 8, 40},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("word"), 4},
												[]any{
													alSym("progn"),
													[]any{
														alSym("set!"),
														alSym("p_car"),
														[]any{
															alSym("loadx"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("m")},
															[]any{alSym("+"), alSym("ri"), 1},
															8,
															40,
														},
													},
													[]any{
														alSym("set!"),
														alSym("p_cdr"),
														[]any{
															alSym("loadx"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("m")},
															[]any{alSym("+"), alSym("ri"), 2},
															8,
															40,
														},
													},
													[]any{alSym("set!"), alSym("next_i"), []any{alSym("+"), alSym("ri"), 3}},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("<"),
													alSym("next_i"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 32},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("end"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 32},
														},
														[]any{alSym("j"), alSym("i64"), alSym("next_i")},
														[]any{alSym("k"), alSym("i64"), 0},
													},
													[]any{
														alSym("while"),
														[]any{alSym("<"), alSym("j"), alSym("end")},
														[]any{
															alSym("set!"),
															alSym("j"),
															[]any{
																alSym("+"),
																alSym("j"),
																[]any{
																	alSym("if"),
																	[]any{
																		alSym("=="),
																		[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, alSym("j"), 8, 40},
																		4,
																	},
																	3,
																	1,
																},
															},
														},
														[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("act")},
														168,
														[]any{
															alSym("-"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 168},
															alSym("k"),
														},
													},
													[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 224, alSym("k")},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 24, alSym("next_i")},
													[]any{alSym("set!"), alSym("detach"), 2},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("detach"), 0},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("nxt"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 0},
												},
											},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 72, alSym("nxt")},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("nxt"), 0},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 80, 0},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("immediate"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("detach"), 2},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 232, alSym("m")},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("detach"), 1},
												[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("m")},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("word"), 4},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("vc"),
															alSym("val"),
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("p_car"), 6},
																[]any{alSym("true")},
																[]any{alSym("i64->val"), alSym("p_car")},
															},
														},
														[]any{
															alSym("vd"),
															alSym("val"),
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("p_cdr"), 6},
																[]any{alSym("true")},
																[]any{alSym("i64->val"), alSym("p_cdr")},
															},
														},
													},
													[]any{alSym("ret"), []any{alSym("call"), "rt_b_cons", alSym("vc"), alSym("vd")}, 1},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("and"), alSym("word"), 7}, 2},
												[]any{alSym("ret"), []any{alSym("call"), "rt_acr_decode_local_down", alSym("word")}, 1},
											},
											[]any{
												alSym("ret"),
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("word"), 6},
													[]any{alSym("true")},
													[]any{alSym("i64->val"), alSym("word")},
												},
												1,
											},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("mseq"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 152},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("m"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("is_green"), 0},
											[]any{alSym("=="), alSym("dl_ns"), -1},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("call"), "rt_acr_try_recv_handoff", alSym("act")}, 0},
											[]any{alSym("continue")},
										},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("dl_ns"), 0}, []any{alSym("ret"), []any{nil}, 0}},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("now"), alSym("i64"), 0}},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("is_green"), 0},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("dl_ns"), -1},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("stc"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i64"),
																[]any{
																	alSym("i64->ptr"),
																	[]any{
																		alSym("+"),
																		[]any{
																			alSym("load"),
																			alSym("i64"),
																			[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122896}},
																			0,
																		},
																		48,
																	},
																},
																0,
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("=="), alSym("is_green"), 2},
															[]any{
																alSym("=="),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128},
																-1,
															},
														},
														[]any{
															alSym("progn"),
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, 0},
															[]any{alSym("ret"), []any{nil}, 0},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("<"), alSym("dl_ns"), -1},
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("is_green"), 2},
															[]any{
																alSym("set!"),
																alSym("dl_ns"),
																[]any{
																	alSym("call"),
																	"rt_acr_dl_after",
																	[]any{alSym("call"), "rt_acr_clock_now", alSym("stc")},
																	[]any{alSym("-"), -2, alSym("dl_ns")},
																},
															},
														},
														[]any{
															alSym("progn"),
															[]any{
																alSym("if"),
																[]any{
																	alSym(">="),
																	[]any{
																		alSym("load"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("stc"), 126464}},
																		0,
																	},
																	alSym("dl_ns"),
																},
																[]any{alSym("ret"), []any{nil}, 0},
															},
															[]any{alSym("set!"), alSym("now"), []any{alSym("call"), "rt_acr_clock_now", alSym("stc")}},
															[]any{
																alSym("if"),
																[]any{
																	alSym("or"),
																	[]any{alSym("<"), alSym("now"), 0},
																	[]any{alSym(">="), alSym("now"), alSym("dl_ns")},
																},
																[]any{alSym("ret"), []any{nil}, 0},
															},
														},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym(">"), alSym("dl_ns"), 0},
												[]any{
													alSym("progn"),
													[]any{alSym("set!"), alSym("now"), []any{alSym("call"), "rt_w1s_now_ns"}},
													[]any{
														alSym("if"),
														[]any{
															alSym("or"),
															[]any{alSym("<"), alSym("now"), 0},
															[]any{alSym(">="), alSym("now"), alSym("dl_ns")},
														},
														[]any{alSym("ret"), []any{nil}, 0},
													},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("is_green"), 0},
											[]any{
												alSym("let*"),
												[]any{
													[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
													[]any{
														alSym("w"),
														alSym("i64"),
														[]any{
															alSym("load"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122896}},
															0,
														},
													},
													[]any{
														alSym("sched_rsp"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 40},
													},
													[]any{
														alSym("sched_tc"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("!="),
														[]any{
															alSym("load"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
															0,
														},
														0,
													},
													[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", alSym("tc")},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym(">"),
														[]any{
															alSym("load"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_attached"}},
															0,
														},
														[]any{
															alSym("load"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_cache"}},
															0,
														},
													},
													[]any{alSym("call-void"), "rt_acr_park_evac"},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122928}},
													0,
													6,
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122936}},
													0,
													alSym("dl_ns"),
												},
												[]any{
													alSym("call-void"),
													"rt_acr_ctx_switch",
													[]any{alSym("+"), alSym("act"), 24},
													alSym("sched_rsp"),
													alSym("sched_tc"),
												},
												[]any{alSym("call-void"), "rt_acr_finish_handoff"},
												[]any{
													alSym("if"),
													[]any{
														alSym("!="),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 248},
														0,
													},
													[]any{alSym("call-void"), "rt_acr_park_restore"},
												},
												[]any{alSym("set!"), alSym("tc0"), []any{alSym("tc-load"), alSym("base")}},
												[]any{alSym("set!"), alSym("is_green"), 2},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("call-void"), "rt_acr_sim_release"},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("sp"), alSym("i64"), 0}},
													[]any{
														alSym("while"),
														[]any{
															alSym("and"),
															[]any{alSym("<"), alSym("sp"), 4096},
															[]any{
																alSym("=="),
																[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 168},
																0,
															},
														},
														[]any{alSym("set!"), alSym("sp"), []any{alSym("+"), alSym("sp"), 1}},
													},
													[]any{
														alSym("if"),
														[]any{alSym(">="), alSym("sp"), 4096},
														[]any{
															alSym("progn"),
															[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 120, 1},
															[]any{
																alSym("if"),
																[]any{alSym(">"), alSym("dl_ns"), 0},
																[]any{
																	alSym("let*"),
																	[]any{
																		[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("dl_ns"), alSym("now")}},
																		[]any{alSym("sec"), alSym("i64"), []any{alSym("udiv"), alSym("rem"), 1000000000}},
																		[]any{
																			alSym("nsec"),
																			alSym("i64"),
																			[]any{alSym("-"), alSym("rem"), []any{alSym("*"), alSym("sec"), 1000000000}},
																		},
																		[]any{alSym("tsp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ts_i")}},
																	},
																	[]any{alSym("store"), alSym("i64"), alSym("tsp"), 0, alSym("sec")},
																	[]any{alSym("store"), alSym("i64"), alSym("tsp"), 8, alSym("nsec")},
																	[]any{
																		alSym("sys-void"),
																		alSym("futex"),
																		[]any{alSym("+"), alSym("act"), 152},
																		128,
																		alSym("mseq"),
																		alSym("ts_i"),
																		0,
																		0,
																	},
																},
																[]any{
																	alSym("sys-void"),
																	alSym("futex"),
																	[]any{alSym("+"), alSym("act"), 152},
																	128,
																	alSym("mseq"),
																	0,
																	0,
																	0,
																},
															},
															[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 120, 0},
														},
													},
												},
											},
										},
									},
									[]any{alSym("continue")},
								},
							},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("and"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 16},
										[]any{alSym("shl"), 1, 57},
									},
									0,
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("av"), alSym("val"), []any{alSym("call"), "rt_acr_mv_adopt", alSym("m")}}},
									[]any{alSym("ret"), alSym("av"), 1},
								},
							},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("mv"), alSym("val")}, []any{alSym("ok"), alSym("i64")}},
								[]any{alSym("call"), "rt_wire_decode", alSym("m")},
								[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("m")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("tc1"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69720}},
												0,
											},
											0,
										},
										[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", alSym("tc1")},
									},
								},
								[]any{alSym("if"), []any{alSym("!="), alSym("ok"), 0}, []any{alSym("ret"), alSym("mv"), 1}},
							},
						},
					},
					[]any{alSym("ret"), []any{nil}, 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_self",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 32},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}},
					[]any{
						alSym("nid"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
							0,
						},
					},
					[]any{
						alSym("lid"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 0},
							4294967295,
						},
					},
					[]any{
						alSym("raw"),
						alSym("i64"),
						[]any{alSym("or"), []any{alSym("shl"), alSym("nid"), 32}, alSym("lid")},
					},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 16}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("p"), 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0, 4168},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 8, alSym("raw")},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_spawn",
			[]any{[]any{alSym("fn"), alSym("val")}, []any{alSym("args"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 32},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_spawn_err"}},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fn")}, 7}, 4},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_notfn"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_inited"}},
						0,
					},
					0,
				},
				[]any{alSym("call-void"), "rt_acr_ensure_sched"},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("fn_keep"), alSym("val"), alSym("fn")},
					[]any{alSym("args_keep"), alSym("val"), alSym("args")},
					[]any{alSym("lid"), alSym("i64"), []any{alSym("call"), "rt_w2p_alloc_local_id"}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<="), alSym("lid"), 0},
						[]any{alSym("u>="), alSym("lid"), 4294967295},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_id_ovf"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("nid"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
								0,
							},
						},
						[]any{
							alSym("raw_pid"),
							alSym("i64"),
							[]any{
								alSym("or"),
								[]any{alSym("shl"), alSym("nid"), 32},
								[]any{alSym("and"), alSym("lid"), 4294967295},
							},
						},
						[]any{alSym("pid_p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 16}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("pid_p"), 0},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pid_p")}, 0, 4168},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("pid_p")},
						8,
						alSym("raw_pid"),
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("pid_val"),
								alSym("val"),
								[]any{alSym("i64->val"), []any{alSym("or"), alSym("pid_p"), 5}},
							},
						},
						[]any{
							alSym("let-mv"),
							[]any{
								[]any{alSym("stag"), alSym("i64")},
								[]any{alSym("sw0"), alSym("i64")},
								[]any{alSym("sw1"), alSym("i64")},
							},
							[]any{alSym("call"), "rt_acr_sarg_try_inline", alSym("args_keep")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("amsg"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym(">="), alSym("stag"), 0},
											alSym("stag"),
											[]any{alSym("call"), "rt_wire_encode", alSym("args_keep"), 256},
										},
									},
									[]any{
										alSym("max_l"),
										alSym("i64"),
										[]any{
											alSym("load-acq"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_max_live"}},
											0,
										},
									},
									[]any{
										alSym("prev_l"),
										alSym("i64"),
										[]any{
											alSym("xadd"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_live_actors"}},
											0,
											1,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("prev_l"), alSym("max_l")},
									[]any{
										alSym("progn"),
										[]any{
											alSym("xadd"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_live_actors"}},
											0,
											-1,
										},
										[]any{
											alSym("if"),
											[]any{alSym("u>"), alSym("amsg"), 15},
											[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("amsg")},
										},
										[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_max_live"}},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("nw"),
											alSym("i64"),
											[]any{
												alSym("load-acq"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nworkers"}},
												0,
											},
										},
										[]any{
											alSym("warr"),
											alSym("i64"),
											[]any{
												alSym("load-acq"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_workers_ptr"}},
												0,
											},
										},
										[]any{
											alSym("cur_w"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122896}},
												0,
											},
										},
										[]any{
											alSym("widx"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("cur_w"), 0},
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 72},
												0,
											},
										},
										[]any{
											alSym("moff"),
											alSym("i64"),
											[]any{alSym("if"), []any{alSym("!="), alSym("cur_w"), 0}, 152, 56},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym(">"), alSym("nw"), 1},
											[]any{
												alSym("or"),
												[]any{alSym("=="), alSym("cur_w"), 0},
												[]any{
													alSym(">="),
													[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 152},
													64,
												},
											},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("s"),
													alSym("i64"),
													[]any{
														alSym("xadd"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_rr_seed"}},
														0,
														1,
													},
												},
												[]any{alSym("i1"), alSym("i64"), []any{alSym("urem"), alSym("s"), alSym("nw")}},
												[]any{
													alSym("h"),
													alSym("i64"),
													[]any{alSym("shr"), []any{alSym("*"), alSym("s"), 2654435761}, 16},
												},
												[]any{
													alSym("i2"),
													alSym("i64"),
													[]any{
														alSym("urem"),
														[]any{
															alSym("+"),
															[]any{alSym("+"), alSym("i1"), 1},
															[]any{alSym("urem"), alSym("h"), []any{alSym("-"), alSym("nw"), 1}},
														},
														alSym("nw"),
													},
												},
												[]any{
													alSym("l1"),
													alSym("i64"),
													[]any{
														alSym("load-acq"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("warr"), []any{alSym("*"), alSym("i1"), 192}}},
														alSym("moff"),
													},
												},
												[]any{
													alSym("l2"),
													alSym("i64"),
													[]any{
														alSym("load-acq"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("warr"), []any{alSym("*"), alSym("i2"), 192}}},
														alSym("moff"),
													},
												},
												[]any{
													alSym("pick"),
													alSym("i64"),
													[]any{alSym("if"), []any{alSym("<="), alSym("l1"), alSym("l2")}, alSym("i1"), alSym("i2")},
												},
											},
											[]any{
												alSym("set!"),
												alSym("widx"),
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("!="), alSym("cur_w"), 0},
														[]any{alSym("=="), alSym("pick"), alSym("widx")},
													},
													[]any{alSym("urem"), []any{alSym("+"), alSym("pick"), 1}, alSym("nw")},
													alSym("pick"),
												},
											},
										},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("w"),
												alSym("i64"),
												[]any{alSym("+"), alSym("warr"), []any{alSym("*"), alSym("widx"), 192}},
											},
											[]any{
												alSym("stk_bytes"),
												alSym("i64"),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_stack_bytes"}},
													0,
												},
											},
											[]any{
												alSym("nur_bytes"),
												alSym("i64"),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nursery_bytes"}},
													0,
												},
											},
											[]any{
												alSym("slab"),
												alSym("i64"),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_enabled"}},
													0,
												},
											},
											[]any{alSym("stk"), alSym("i64"), 0},
											[]any{alSym("tc"), alSym("i64"), 0},
											[]any{alSym("ns0"), alSym("i64"), 0},
											[]any{alSym("rb0"), alSym("i64"), 0},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("=="), alSym("slab"), 0},
												[]any{
													alSym(">"),
													[]any{
														alSym("load-acq"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_pool_cap"}},
														0,
													},
													0,
												},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("pk"), alSym("i64"), 0}},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("pk"), alSym("nw")},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("pw"),
																alSym("i64"),
																[]any{
																	alSym("+"),
																	alSym("warr"),
																	[]any{
																		alSym("*"),
																		[]any{alSym("urem"), []any{alSym("+"), alSym("widx"), alSym("pk")}, alSym("nw")},
																		192,
																	},
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym(">"),
																[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pw")}, 136},
																0,
															},
															[]any{
																alSym("let-mv"),
																[]any{
																	[]any{alSym("ptc"), alSym("i64")},
																	[]any{alSym("psb"), alSym("i64")},
																	[]any{alSym("pns"), alSym("i64")},
																	[]any{alSym("prb"), alSym("i64")},
																},
																[]any{alSym("call"), "rt_acr_pool_pop", alSym("pw"), alSym("stk_bytes")},
																[]any{
																	alSym("if"),
																	[]any{alSym("!="), alSym("ptc"), 0},
																	[]any{
																		alSym("progn"),
																		[]any{alSym("set!"), alSym("tc"), alSym("ptc")},
																		[]any{alSym("set!"), alSym("stk"), alSym("psb")},
																		[]any{alSym("set!"), alSym("ns0"), alSym("pns")},
																		[]any{alSym("set!"), alSym("rb0"), alSym("prb")},
																		[]any{alSym("break")},
																	},
																},
															},
														},
													},
													[]any{alSym("set!"), alSym("pk"), []any{alSym("+"), alSym("pk"), 1}},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("=="), alSym("tc"), 0},
												[]any{
													alSym("or"),
													[]any{alSym("=="), alSym("slab"), 0},
													[]any{
														alSym("<="),
														alSym("prev_l"),
														[]any{
															alSym("load"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_cache"}},
															0,
														},
													},
												},
											},
											[]any{
												alSym("let-mv"),
												[]any{
													[]any{alSym("astk"), alSym("i64")},
													[]any{alSym("atc"), alSym("i64")},
													[]any{alSym("ans"), alSym("i64")},
													[]any{alSym("arb"), alSym("i64")},
												},
												[]any{alSym("call"), "rt_acr_alloc_actor_region"},
												[]any{alSym("set!"), alSym("stk"), alSym("astk")},
												[]any{alSym("set!"), alSym("tc"), alSym("atc")},
												[]any{alSym("set!"), alSym("ns0"), alSym("ans")},
												[]any{alSym("set!"), alSym("rb0"), alSym("arb")},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("stk"), 0},
													[]any{
														alSym("progn"),
														[]any{
															alSym("xadd"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_live_actors"}},
															0,
															-1,
														},
														[]any{
															alSym("if"),
															[]any{alSym("u>"), alSym("amsg"), 15},
															[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("amsg")},
														},
														[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_spawn_err"}},
														[]any{alSym("ret"), []any{nil}},
													},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("slab"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("ns0"), []any{alSym("+"), alSym("tc"), 123008}},
												[]any{alSym("set!"), alSym("rb0"), []any{alSym("+"), alSym("ns0"), alSym("nur_bytes")}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), []any{alSym("call"), "rt_acr_fn_needs_tc", alSym("fn_keep")}, 0},
												[]any{
													alSym("progn"),
													[]any{alSym("set!"), alSym("tc"), []any{alSym("call"), "rt_acr_tc_fresh"}},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("tc"), 0},
														[]any{
															alSym("progn"),
															[]any{
																alSym("call-void"),
																"rt_acr_free_actor_region",
																alSym("stk"),
																0,
																alSym("ns0"),
																alSym("rb0"),
																alSym("stk_bytes"),
															},
															[]any{
																alSym("xadd"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_live_actors"}},
																0,
																-1,
															},
															[]any{
																alSym("if"),
																[]any{alSym("u>"), alSym("amsg"), 15},
																[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("amsg")},
															},
															[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_spawn_err"}},
															[]any{alSym("ret"), []any{nil}},
														},
													},
												},
											},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("c_fn"), alSym("val"), alSym("fn_keep")},
												[]any{alSym("cap_b"), alSym("i64"), 0},
												[]any{alSym("cap_bump"), alSym("i64"), 0},
												[]any{alSym("cap_e"), alSym("i64"), 0},
											},
											[]any{
												alSym("if"),
												[]any{alSym("or"), []any{alSym("=="), alSym("slab"), 0}, []any{alSym("!="), alSym("tc"), 0}},
												[]any{
													alSym("let-mv"),
													[]any{
														[]any{alSym("cf"), alSym("val")},
														[]any{alSym("cb"), alSym("i64")},
														[]any{alSym("cbump"), alSym("i64")},
														[]any{alSym("ce"), alSym("i64")},
													},
													[]any{alSym("call"), "rt_w2p_copy_capture", alSym("fn_keep"), alSym("tc")},
													[]any{alSym("set!"), alSym("c_fn"), alSym("cf")},
													[]any{alSym("set!"), alSym("cap_b"), alSym("cb")},
													[]any{alSym("set!"), alSym("cap_bump"), alSym("cbump")},
													[]any{alSym("set!"), alSym("cap_e"), alSym("ce")},
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("act"),
														alSym("i64"),
														[]any{
															alSym("if"),
															[]any{alSym("<"), alSym("cap_b"), 0},
															0,
															[]any{alSym("call"), "rt_acr_desc_alloc"},
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("act"), 0},
													[]any{
														alSym("progn"),
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("tc"), 0},
															[]any{
																alSym("progn"),
																[]any{alSym("call-void"), "rt_w2p_sbin_release_all_tc", alSym("tc"), 1},
																[]any{alSym("call-void"), "rt_w1s_fut_weak_release_all", alSym("tc"), 0},
																[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", alSym("tc")},
																[]any{alSym("call-void"), "rt_w1s_fut_weak_unmap_tab", alSym("tc")},
																[]any{
																	alSym("if"),
																	[]any{alSym("!="), alSym("slab"), 0},
																	[]any{alSym("call-void"), "rt_acr_tc_put", alSym("tc")},
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym(">"), alSym("cap_b"), 0},
															[]any{
																alSym("sys-void"),
																alSym("munmap"),
																alSym("cap_b"),
																[]any{alSym("-"), alSym("cap_e"), alSym("cap_b")},
															},
														},
														[]any{
															alSym("call-void"),
															"rt_acr_free_actor_region",
															alSym("stk"),
															alSym("tc"),
															alSym("ns0"),
															alSym("rb0"),
															alSym("stk_bytes"),
														},
														[]any{
															alSym("xadd"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_live_actors"}},
															0,
															-1,
														},
														[]any{
															alSym("if"),
															[]any{alSym("u>"), alSym("amsg"), 15},
															[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("amsg")},
														},
														[]any{
															alSym("if"),
															[]any{alSym("<"), alSym("cap_b"), 0},
															[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_cap_err"}},
															[]any{alSym("call-void"), "rt_gc_oom"},
														},
														[]any{alSym("ret"), []any{nil}},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym(">"), alSym("cap_b"), 0},
													[]any{
														alSym("let"),
														[]any{[]any{alSym("tp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("tc")}}},
														[]any{alSym("store"), alSym("i64"), alSym("tp"), 40, alSym("cap_b")},
														[]any{alSym("store"), alSym("i64"), alSym("tp"), 48, alSym("cap_e")},
														[]any{alSym("store"), alSym("i64"), alSym("tp"), 56, alSym("cap_bump")},
														[]any{alSym("store"), alSym("i64"), alSym("tp"), 64, 0},
														[]any{alSym("store"), alSym("i64"), alSym("tp"), 72, 0},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("u>"), alSym("amsg"), 15},
													[]any{alSym("set!"), alSym("amsg"), []any{alSym("call"), "rt_acr_sarg_compact", alSym("amsg")}},
												},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("ap"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("act")}}},
													[]any{alSym("store"), alSym("i64"), alSym("ap"), 0, alSym("lid")},
													[]any{alSym("store"), alSym("i64"), alSym("ap"), 8, alSym("widx")},
													[]any{alSym("store"), alSym("i64"), alSym("ap"), 16, 0},
													[]any{alSym("store"), alSym("i64"), alSym("ap"), 32, alSym("tc")},
													[]any{alSym("store"), alSym("i64"), alSym("ap"), 40, alSym("stk")},
													[]any{alSym("store"), alSym("i64"), alSym("ap"), 48, alSym("stk_bytes")},
													[]any{alSym("store-rel"), alSym("i64"), alSym("ap"), 88, 1},
													[]any{alSym("store"), alSym("val"), alSym("ap"), 104, alSym("c_fn")},
													[]any{alSym("store"), alSym("i64"), alSym("ap"), 112, alSym("amsg")},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("!="), alSym("amsg"), 0},
															[]any{alSym("u<="), alSym("amsg"), 15},
														},
														[]any{
															alSym("progn"),
															[]any{alSym("store"), alSym("i64"), alSym("ap"), 224, alSym("sw0")},
															[]any{alSym("store"), alSym("i64"), alSym("ap"), 232, alSym("sw1")},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("slab"), 0},
														[]any{alSym("store"), alSym("i64"), alSym("ap"), 24, 0},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("srsp"),
																	alSym("i64"),
																	[]any{alSym("call"), "rt_acr_init_tc", alSym("act"), alSym("w"), alSym("ns0"), alSym("rb0")},
																},
															},
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 24, alSym("srsp")},
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("cur_w"), 0},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("old_cached"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 104},
															},
														},
														[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 208, 2},
														[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 104, alSym("act")},
														[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 112, alSym("lid")},
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("old_cached"), 0},
															[]any{alSym("call-void"), "rt_acr_desc_release", alSym("old_cached")},
														},
													},
												},
												[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 56, 1},
												[]any{alSym("call-void"), "rt_acr_tbl_insert", alSym("act")},
												[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
												[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("w"), alSym("act")},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("sim_main"),
															alSym("b1"),
															[]any{
																alSym("and"),
																[]any{
																	alSym("!="),
																	[]any{
																		alSym("load-acq"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sim_seed"}},
																		0,
																	},
																	0,
																},
																[]any{
																	alSym("=="),
																	[]any{
																		alSym("load"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122888}},
																		0,
																	},
																	0,
																},
																[]any{
																	alSym("=="),
																	[]any{
																		alSym("load-acq"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sim_started"}},
																		0,
																	},
																	0,
																},
															},
														},
														[]any{
															alSym("queued"),
															alSym("b1"),
															[]any{
																alSym("!="),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 16},
															},
														},
													},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("wake"),
																alSym("i64"),
																[]any{
																	alSym("if"),
																	[]any{alSym("or"), alSym("sim_main"), []any{alSym("=="), alSym("w"), alSym("cur_w")}},
																	0,
																	[]any{alSym("call"), "rt_acr_claim_worker_wake_ex", alSym("w")},
																},
															},
														},
														[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("wake"), 0},
															[]any{alSym("call-void"), "rt_acr_signal_worker", alSym("w"), alSym("wake")},
														},
														[]any{
															alSym("if"),
															[]any{alSym("or"), alSym("queued"), []any{alSym("=="), alSym("wake"), 0}},
															[]any{alSym("call-void"), "rt_acr_wake_sleeping_peer", alSym("w")},
														},
													},
												},
												[]any{alSym("ret"), alSym("pid_val")},
											},
										},
									},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_send",
			[]any{[]any{alSym("pid"), alSym("val")}, []any{alSym("msg"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 32},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("pid")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wp"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wp"), 5}},
									0,
								},
								248,
							},
							72,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_not_pid"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("raw_pid"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wp"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_multicore_active"}},
								0,
							},
							0,
						},
						[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("cur_tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
							[]any{
								alSym("cur_act"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur_tc"), 122888}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("cur_act"), 0},
							[]any{alSym("call"), "rt_acr_current_actor"},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("dst_node"), alSym("i64"), []any{alSym("shr"), alSym("raw_pid"), 32}},
								[]any{alSym("dst_local"), alSym("i64"), []any{alSym("and"), alSym("raw_pid"), 4294967295}},
								[]any{
									alSym("my_node"),
									alSym("i64"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("dst_node"), alSym("my_node")},
									[]any{alSym("!="), alSym("dst_node"), 0},
								},
								[]any{
									alSym("tailcall"),
									"rt_acr_node_send_remote",
									alSym("raw_pid"),
									alSym("dst_node"),
									alSym("msg"),
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("mw"), alSym("i64"), []any{alSym("val->i64"), alSym("msg")}},
									[]any{alSym("pair_buf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
									[]any{alSym("imm"), alSym("i64"), 1},
									[]any{alSym("enc"), alSym("i64"), 0},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("and"), alSym("mw"), 7}, 0},
									[]any{alSym("set!"), alSym("enc"), alSym("mw")},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("true_w"), alSym("i64"), []any{alSym("val->i64"), []any{alSym("true")}}}},
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym("=="), []any{alSym("and"), alSym("mw"), 7}, 3},
												[]any{alSym("=="), alSym("mw"), 7},
												[]any{alSym("=="), alSym("mw"), alSym("true_w")},
											},
											[]any{
												alSym("set!"),
												alSym("enc"),
												[]any{alSym("if"), []any{alSym("=="), alSym("mw"), alSym("true_w")}, 6, alSym("mw")},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("imm"), 0},
												[]any{
													alSym("if"),
													[]any{alSym("=="), []any{alSym("and"), alSym("mw"), 7}, 1},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("cw"),
																alSym("i64"),
																[]any{
																	alSym("load"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("mw"), 1}},
																	8,
																},
															},
															[]any{
																alSym("dw"),
																alSym("i64"),
																[]any{
																	alSym("load"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("mw"), 1}},
																	16,
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{
																	alSym("or"),
																	[]any{alSym("=="), []any{alSym("and"), alSym("cw"), 7}, 0},
																	[]any{alSym("=="), []any{alSym("and"), alSym("cw"), 7}, 3},
																	[]any{alSym("=="), alSym("cw"), 7},
																	[]any{alSym("=="), alSym("cw"), alSym("true_w")},
																},
																[]any{
																	alSym("or"),
																	[]any{alSym("=="), []any{alSym("and"), alSym("dw"), 7}, 0},
																	[]any{alSym("=="), []any{alSym("and"), alSym("dw"), 7}, 3},
																	[]any{alSym("=="), alSym("dw"), 7},
																	[]any{alSym("=="), alSym("dw"), alSym("true_w")},
																},
															},
															[]any{
																alSym("progn"),
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), alSym("pair_buf")},
																	0,
																	[]any{alSym("if"), []any{alSym("=="), alSym("cw"), alSym("true_w")}, 6, alSym("cw")},
																},
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), alSym("pair_buf")},
																	8,
																	[]any{alSym("if"), []any{alSym("=="), alSym("dw"), alSym("true_w")}, 6, alSym("dw")},
																},
																[]any{alSym("set!"), alSym("imm"), 2},
																[]any{alSym("set!"), alSym("enc"), alSym("pair_buf")},
															},
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("imm"), 0},
													[]any{alSym("set!"), alSym("enc"), []any{alSym("call"), "rt_wire_encode", alSym("msg"), 256}},
												},
											},
										},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("is_main"), alSym("b1"), []any{alSym("=="), alSym("dst_local"), 1}},
										[]any{
											alSym("ac"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("not"), alSym("is_main")},
													[]any{alSym("!="), alSym("cur_act"), 0},
												},
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur_tc"), 122944}},
													0,
												},
												0,
											},
										},
										[]any{
											alSym("ac_hit"),
											alSym("b1"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("ac"), 0},
												[]any{
													alSym("=="),
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur_tc"), 122952}},
														0,
													},
													alSym("dst_local"),
												},
												[]any{
													alSym("!="),
													[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ac")}, 88},
													0,
												},
											},
										},
										[]any{
											alSym("cur_w"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("not"), alSym("is_main")},
													[]any{alSym("not"), alSym("ac_hit")},
													[]any{alSym("!="), alSym("cur_act"), 0},
												},
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur_tc"), 122896}},
													0,
												},
												0,
											},
										},
										[]any{
											alSym("wc"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("cur_w"), 0},
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 104},
												0,
											},
										},
										[]any{
											alSym("wc_hit"),
											alSym("b1"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("wc"), 0},
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 112},
													alSym("dst_local"),
												},
												[]any{
													alSym("!="),
													[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wc")}, 88},
													0,
												},
											},
										},
										[]any{alSym("cache_hit"), alSym("b1"), []any{alSym("or"), alSym("ac_hit"), alSym("wc_hit")}},
										[]any{
											alSym("act"),
											alSym("i64"),
											[]any{
												alSym("if"),
												alSym("is_main"),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_main_act"}},
													0,
												},
												[]any{
													alSym("if"),
													alSym("ac_hit"),
													alSym("ac"),
													[]any{
														alSym("if"),
														alSym("wc_hit"),
														alSym("wc"),
														[]any{alSym("call"), "rt_acr_tbl_lookup", alSym("dst_local")},
													},
												},
											},
										},
										[]any{alSym("dres"), alSym("i64"), 0},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("act"), 0},
										[]any{
											alSym("progn"),
											[]any{
												alSym("set!"),
												alSym("dres"),
												[]any{alSym("call"), "rt_acr_deliver_msg", alSym("act"), alSym("enc"), alSym("imm")},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("not"), alSym("is_main")},
													[]any{alSym("not"), alSym("cache_hit")},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("cur_act"), 0},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("old_ac"),
																alSym("i64"),
																[]any{
																	alSym("load"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur_tc"), 122944}},
																	0,
																},
															},
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur_tc"), 122944}},
															0,
															alSym("act"),
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur_tc"), 122952}},
															0,
															alSym("dst_local"),
														},
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("old_ac"), 0},
															[]any{alSym("call-void"), "rt_acr_desc_release", alSym("old_ac")},
														},
													},
													[]any{alSym("call-void"), "rt_acr_desc_release", alSym("act")},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym("<="), alSym("dres"), 0}, []any{alSym("=="), alSym("imm"), 0}},
										[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("enc")},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("dres"), -2},
										[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), []any{nil}}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("dres"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_mbox_full"}},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{alSym("ret"), alSym("msg")},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_mv_detach",
			[]any{[]any{alSym("msg"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("mw"), alSym("i64"), []any{alSym("val->i64"), alSym("msg")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("mw"), 7}, 5},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("mw"), 5}},
						[]any{
							alSym("hdr"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
						},
						[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 255}},
						[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("and"), []any{alSym("!="), alSym("sub"), 136}, []any{alSym("!="), alSym("sub"), 56}},
							[]any{alSym("u<"), alSym("totb"), 65536},
							[]any{alSym("u>"), alSym("totb"), 268435472},
							[]any{
								alSym("!="),
								alSym("totb"),
								[]any{
									alSym("+"),
									16,
									[]any{
										alSym("shl"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
										3,
									},
								},
							},
						},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
							[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
							[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
							[]any{alSym("ob"), alSym("i64"), []any{alSym("tc-load"), alSym("old-bump")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("not"),
								[]any{
									alSym("or"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("ns"), 0},
										[]any{alSym("u>="), alSym("obj"), alSym("ns")},
										[]any{alSym("u<="), []any{alSym("+"), alSym("obj"), alSym("totb")}, alSym("ne")},
									},
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("os"), 0},
										[]any{alSym("u>="), alSym("obj"), alSym("os")},
										[]any{alSym("u<="), []any{alSym("+"), alSym("obj"), alSym("totb")}, alSym("ob")},
									},
								},
							},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("a"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("arch-id")}, 1},
									[]any{alSym("and"), []any{alSym("+"), alSym("obj"), 16399}, -16384},
									[]any{alSym("and"), []any{alSym("+"), alSym("obj"), 4111}, -4096},
								},
							},
							[]any{
								alSym("b"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("arch-id")}, 1},
									[]any{alSym("and"), []any{alSym("+"), alSym("obj"), alSym("totb")}, -16384},
									[]any{alSym("and"), []any{alSym("+"), alSym("obj"), alSym("totb")}, -4096},
								},
							},
							[]any{alSym("len"), alSym("i64"), []any{alSym("-"), alSym("b"), alSym("a")}},
							[]any{alSym("h"), alSym("i64"), []any{alSym("-"), alSym("a"), alSym("obj")}},
							[]any{
								alSym("tl"),
								alSym("i64"),
								[]any{alSym("-"), []any{alSym("+"), alSym("obj"), alSym("totb")}, alSym("b")},
							},
							[]any{
								alSym("tok"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_w2p_msg_alloc",
									[]any{alSym("+"), 40, []any{alSym("+"), alSym("h"), alSym("tl")}},
								},
							},
							[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
							[]any{
								alSym("pinned"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("os"), 0},
										[]any{alSym("u>="), alSym("obj"), alSym("os")},
										[]any{
											alSym("u<="),
											[]any{alSym("+"), alSym("obj"), alSym("totb")},
											[]any{alSym("tc-load"), alSym("old-bump")},
										},
										[]any{alSym("=="), []any{alSym("and"), []any{alSym("tc-load"), alSym("old-alt-start")}, 1}, 0},
									},
									0,
									1,
								},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("tok"), 0}, []any{alSym("ret"), 0}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("pg"), alSym("i64"), -1}},
							[]any{
								alSym("impl"),
								[]any{
									alSym("x86-64"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("call"), "rt_acr_mv_pin_ok", alSym("pinned")}, 0},
										[]any{
											alSym("set!"),
											alSym("pg"),
											[]any{alSym("call"), "rt_acr_sys_mremap", alSym("a"), alSym("len"), alSym("len"), 5, 0},
										},
									},
								},
								[]any{alSym("portable"), []any{alSym("set!"), alSym("pg"), -1}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<="), alSym("pg"), 0},
									[]any{alSym("u>"), alSym("pg"), -4096},
									[]any{alSym("!="), []any{alSym("and"), alSym("pg"), 4095}, 0},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("set!"),
										alSym("pg"),
										[]any{alSym("sys"), alSym("mmap"), 0, alSym("len"), 3, 34, -1, 0},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("<="), alSym("pg"), 0}, []any{alSym("u>"), alSym("pg"), -4096}},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("tok")},
											[]any{alSym("ret"), 0},
										},
									},
									[]any{
										alSym("memcpy"),
										[]any{alSym("i64->ptr"), alSym("pg")},
										[]any{alSym("i64->ptr"), alSym("a")},
										alSym("len"),
									},
									[]any{alSym("call-void"), "rt_acr_madvise_inward", alSym("a"), alSym("b")},
								},
							},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tok"), 64}},
								[]any{alSym("i64->ptr"), alSym("obj")},
								alSym("h"),
							},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("tok"), 64}, alSym("h")}},
								[]any{alSym("i64->ptr"), alSym("b")},
								alSym("tl"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("obj")},
								0,
								[]any{alSym("or"), 4096, alSym("sub")},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8, 0},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("obj")},
								16,
								[]any{alSym("or"), []any{alSym("shl"), []any{alSym("-"), alSym("totb"), 16}, 8}, 16},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("tok")},
								16,
								[]any{alSym("shl"), 1, 57},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tok")}, 24, alSym("pg")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tok")}, 32, alSym("len")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tok")}, 40, alSym("h")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tok")}, 48, alSym("tl")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tok")}, 56, alSym("totb")},
							[]any{alSym("ret"), alSym("tok")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_mv_drop",
			[]any{[]any{alSym("m"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("pg"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 24},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("pg"), 0},
					[]any{
						alSym("sys-void"),
						alSym("munmap"),
						alSym("pg"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 32},
					},
				},
			},
			[]any{alSym("tailcall"), "rt_w2p_msg_free", alSym("m")},
		},
		[]any{
			alSym("routine"),
			"rt_acr_mv_pin_ok",
			[]any{[]any{alSym("pinned"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("pinned"), 0}, []any{alSym("ret"), 1}},
			[]any{
				alSym("if"),
				[]any{
					alSym("<="),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_mv_pin_budget"}},
						0,
					},
					0,
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("ret"),
				[]any{
					alSym("if"),
					[]any{
						alSym(">"),
						[]any{
							alSym("xadd"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_mv_pin_budget"}},
							0,
							-1,
						},
						0,
					},
					1,
					0,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_mv_old_bump",
			[]any{[]any{alSym("sz0"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("u>"), alSym("sz0"), 536870912}, []any{alSym("ret"), 0}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("sz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("sz0"), 0},
							8,
							[]any{alSym("and"), []any{alSym("+"), alSym("sz0"), 7}, -8},
						},
					},
					[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("os"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("alt_s"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-start")}},
							[]any{alSym("alt_e"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-end")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("alt_s"), 1}, 0},
							[]any{alSym("call-void"), "rt_w1s_ring_leave", 0, 0},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("alt_s"), 0},
									[]any{alSym("u>"), alSym("alt_e"), alSym("alt_s")},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("sys-void"),
										alSym("munmap"),
										alSym("alt_s"),
										[]any{alSym("-"), alSym("alt_e"), alSym("alt_s")},
									},
									[]any{alSym("tc-store"), alSym("old-alt-start"), 0},
									[]any{alSym("tc-store"), alSym("old-alt-end"), 0},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("nsz"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-size")}},
								[]any{
									alSym("base_sz"),
									alSym("i64"),
									[]any{alSym("if"), []any{alSym("u>"), alSym("nsz"), 1048576}, alSym("nsz"), 1048576},
								},
								[]any{
									alSym("need_sz"),
									alSym("i64"),
									[]any{alSym("and"), []any{alSym("+"), alSym("sz"), 4095}, -4096},
								},
								[]any{
									alSym("isz"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("base_sz"), alSym("need_sz")},
										alSym("need_sz"),
										alSym("base_sz"),
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("call"), "rt_w1s_old_try_init", alSym("isz")}, 0},
								[]any{alSym("ret"), 0},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("ob"), alSym("i64"), []any{alSym("tc-load"), alSym("old-bump")}},
						[]any{alSym("oe"), alSym("i64"), []any{alSym("tc-load"), alSym("old-end")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>"), []any{alSym("+"), alSym("ob"), alSym("sz")}, alSym("oe")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
								[]any{alSym("os1"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
								[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
								[]any{alSym("cur_hp"), alSym("i64"), []any{alSym("hp-get")}},
								[]any{
									alSym("used_n"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("ns"), 0},
											[]any{alSym("u>="), alSym("cur_hp"), alSym("ns")},
										},
										[]any{alSym("-"), alSym("cur_hp"), alSym("ns")},
										0,
									},
								},
								[]any{
									alSym("old_used"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("u>="), alSym("ob"), alSym("os1")},
										[]any{alSym("-"), alSym("ob"), alSym("os1")},
										0,
									},
								},
								[]any{
									alSym("need0"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("+"), alSym("old_used"), alSym("used_n")}, alSym("sz")},
										4096,
									},
								},
								[]any{
									alSym("min_sz"),
									alSym("i64"),
									[]any{alSym("and"), []any{alSym("+"), alSym("need0"), 4095}, -4096},
								},
							},
							[]any{alSym("if"), []any{alSym("u>"), alSym("min_sz"), 4294967296}, []any{alSym("ret"), 0}},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), []any{alSym("and"), []any{alSym("tc-load"), alSym("old-alt-start")}, 1}, 0},
									[]any{alSym("u>"), alSym("min_sz"), 1073741824},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("pm"),
											alSym("i64"),
											[]any{alSym("sys"), alSym("mmap"), 0, alSym("min_sz"), 3, 34, -1, 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("<="), alSym("pm"), 0}, []any{alSym("u>"), alSym("pm"), -4096}},
										[]any{alSym("ret"), 0},
									},
									[]any{alSym("sys-void"), alSym("munmap"), alSym("pm"), alSym("min_sz")},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 320}},
										0,
									},
									2,
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("cur_hp"), alSym("i64"), []any{alSym("hp-get")}},
										[]any{
											alSym("sbhp"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
												0,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u>"), alSym("cur_hp"), alSym("sbhp")},
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("used"), alSym("i64"), []any{alSym("-"), alSym("cur_hp"), alSym("sbhp")}},
												[]any{
													alSym("mlft"),
													alSym("i64"),
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
														0,
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("u>"), alSym("used"), alSym("mlft")},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
														0,
														0,
													},
													[]any{alSym("ret"), 0},
												},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
												0,
												[]any{alSym("-"), alSym("mlft"), alSym("used")},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
												0,
												alSym("cur_hp"),
											},
										},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("orig_hl"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 368}},
													0,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("orig_hl"), 0},
											[]any{alSym("hl-set"), alSym("orig_hl")},
										},
									},
								},
							},
							[]any{alSym("tc-store"), alSym("is-major"), alSym("sz")},
							[]any{alSym("call-void"), "rt_gc_entry"},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 320}},
										0,
									},
									2,
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("nhp"), alSym("i64"), []any{alSym("hp-get")}},
										[]any{alSym("nhl"), alSym("i64"), []any{alSym("hl-get")}},
										[]any{
											alSym("mlft2"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
												0,
											},
										},
										[]any{
											alSym("avail2"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym("u>="), alSym("nhl"), alSym("nhp")},
												[]any{alSym("-"), alSym("nhl"), alSym("nhp")},
												0,
											},
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 368}},
										0,
										alSym("nhl"),
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
										0,
										alSym("nhp"),
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 416}},
										0,
										alSym("nhp"),
									},
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("mlft2"), alSym("avail2")},
										[]any{alSym("hl-set"), []any{alSym("+"), alSym("nhp"), alSym("mlft2")}},
									},
								},
							},
							[]any{alSym("set!"), alSym("ob"), []any{alSym("tc-load"), alSym("old-bump")}},
							[]any{alSym("set!"), alSym("oe"), []any{alSym("tc-load"), alSym("old-end")}},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), []any{alSym("tc-load"), alSym("old-start")}, 0},
									[]any{alSym("u>"), []any{alSym("+"), alSym("ob"), alSym("sz")}, alSym("oe")},
								},
								[]any{alSym("ret"), 0},
							},
						},
					},
					[]any{alSym("tc-store"), alSym("old-bump"), []any{alSym("+"), alSym("ob"), alSym("sz")}},
					[]any{
						alSym("tc-store"),
						alSym("gc-bytes-alloc"),
						[]any{alSym("+"), []any{alSym("tc-load"), alSym("gc-bytes-alloc")}, alSym("sz")},
					},
					[]any{alSym("ret"), alSym("ob")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_mv_adopt",
			[]any{[]any{alSym("m"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{
						alSym("pg"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 24},
					},
					[]any{
						alSym("len"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 32},
					},
					[]any{
						alSym("h"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 40},
					},
					[]any{
						alSym("tl"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 48},
					},
					[]any{
						alSym("totb"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 56},
					},
					[]any{
						alSym("al"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("u>="), alSym("totb"), 4194304},
							2097152,
							[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 4096},
						},
					},
					[]any{alSym("sz"), alSym("i64"), []any{alSym("+"), alSym("totb"), alSym("al")}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
					0,
					alSym("pg"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
					0,
					alSym("len"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65504}},
					0,
					alSym("m"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65512}},
					0,
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 8},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_acr_mv_old_bump", alSym("sz")}}},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
						0,
						0,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
						0,
						0,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65504}},
						0,
						0,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65512}},
						0,
						0,
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("p"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_acr_mv_drop", alSym("m")},
							[]any{alSym("call-void"), "rt_gc_oom"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("q2"),
								alSym("i64"),
								[]any{
									alSym("+"),
									alSym("p"),
									[]any{
										alSym("and"),
										[]any{alSym("-"), []any{alSym("-"), alSym("pg"), alSym("h")}, alSym("p")},
										[]any{alSym("-"), alSym("al"), 1},
									},
								},
							},
							[]any{alSym("dst"), alSym("i64"), []any{alSym("+"), alSym("q2"), alSym("h")}},
							[]any{alSym("gap"), alSym("i64"), []any{alSym("-"), alSym("q2"), alSym("p")}},
							[]any{
								alSym("tail"),
								alSym("i64"),
								[]any{
									alSym("-"),
									[]any{alSym("+"), alSym("p"), alSym("sz")},
									[]any{alSym("+"), alSym("q2"), alSym("totb")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("gap"), 0},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("p")},
								0,
								[]any{alSym("or"), []any{alSym("shl"), alSym("gap"), 8}, 16},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("tail"), 0},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("q2"), alSym("totb")}},
								0,
								[]any{alSym("or"), []any{alSym("shl"), alSym("tail"), 8}, 16},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("rc"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{
												alSym("call"),
												"rt_acr_mv_pin_ok",
												[]any{alSym("and"), []any{alSym("tc-load"), alSym("old-alt-start")}, 1},
											},
											0,
										},
										-22,
										[]any{
											alSym("call"),
											"rt_acr_sys_mremap",
											alSym("pg"),
											alSym("len"),
											alSym("len"),
											3,
											alSym("dst"),
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("rc"), alSym("dst")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 24, 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("rc"), -22},
											[]any{alSym("!="), alSym("rc"), -1},
											[]any{alSym("!="), alSym("rc"), -38},
											[]any{alSym("!="), alSym("rc"), -13},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("rr"),
													alSym("i64"),
													[]any{alSym("sys"), alSym("mmap"), alSym("dst"), alSym("len"), 3, 1048610, -1, 0},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("rr"), alSym("dst")},
												[]any{
													alSym("progn"),
													[]any{
														alSym("if"),
														[]any{alSym("and"), []any{alSym(">"), alSym("rr"), 0}, []any{alSym("u<="), alSym("rr"), -4096}},
														[]any{alSym("sys-void"), alSym("munmap"), alSym("rr"), alSym("len")},
													},
													[]any{
														alSym("if"),
														[]any{alSym("!="), []any{alSym("and"), []any{alSym("tc-load"), alSym("old-alt-start")}, 1}, 0},
														[]any{
															alSym("call-void"),
															"rt_w1s_ring_leave",
															[]any{alSym("tc-load"), alSym("old-start")},
															[]any{alSym("tc-load"), alSym("old-end")},
														},
													},
													[]any{alSym("call-void"), "rt_acr_mv_drop", alSym("m")},
													[]any{
														alSym("if"),
														[]any{alSym("or"), []any{alSym("=="), alSym("rc"), -12}, []any{alSym("=="), alSym("rr"), -12}},
														[]any{alSym("call-void"), "rt_gc_oom"},
														[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_mv_remap"}},
													},
													[]any{alSym("ret"), []any{nil}},
												},
											},
										},
									},
									[]any{
										alSym("memcpy"),
										[]any{alSym("i64->ptr"), alSym("dst")},
										[]any{alSym("i64->ptr"), alSym("pg")},
										alSym("len"),
									},
								},
							},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("q2")},
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("m"), 64}},
							alSym("h"),
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dst"), alSym("len")}},
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("m"), 64}, alSym("h")}},
							alSym("tl"),
						},
						[]any{alSym("call-void"), "rt_acr_mv_drop", alSym("m")},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("q2"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_send_move",
			[]any{[]any{alSym("pid"), alSym("val")}, []any{alSym("msg"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 32},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("pid")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wp"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wp"), 5}},
									0,
								},
								248,
							},
							72,
						},
					},
					[]any{alSym("tailcall"), "rt_acr_send", alSym("pid"), alSym("msg")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("raw_pid"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wp"), 5}},
								8,
							},
						},
						[]any{alSym("dst_node"), alSym("i64"), []any{alSym("shr"), alSym("raw_pid"), 32}},
						[]any{
							alSym("my_node"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("dst_node"), alSym("my_node")},
							[]any{alSym("!="), alSym("dst_node"), 0},
						},
						[]any{alSym("tailcall"), "rt_acr_send", alSym("pid"), alSym("msg")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_multicore_active"}},
								0,
							},
							0,
						},
						[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("tc-load"), alSym("base")}},
								122888,
							},
							0,
						},
						[]any{alSym("call"), "rt_acr_current_actor"},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("tok"), alSym("i64"), []any{alSym("call"), "rt_acr_mv_detach", alSym("msg")}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("tok"), 0},
							[]any{alSym("tailcall"), "rt_acr_send", alSym("pid"), alSym("msg")},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("dst_local"), alSym("i64"), []any{alSym("and"), alSym("raw_pid"), 4294967295}},
								[]any{alSym("is_main"), alSym("b1"), []any{alSym("=="), alSym("dst_local"), 1}},
								[]any{
									alSym("act"),
									alSym("i64"),
									[]any{
										alSym("if"),
										alSym("is_main"),
										[]any{
											alSym("load-acq"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_main_act"}},
											0,
										},
										[]any{alSym("call"), "rt_acr_tbl_lookup", alSym("dst_local")},
									},
								},
								[]any{alSym("dres"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("act"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("set!"),
										alSym("dres"),
										[]any{alSym("call"), "rt_acr_deliver_msg", alSym("act"), alSym("tok"), 0},
									},
									[]any{
										alSym("if"),
										[]any{alSym("not"), alSym("is_main")},
										[]any{alSym("call-void"), "rt_acr_desc_release", alSym("act")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("dres"), 0},
								[]any{alSym("call-void"), "rt_acr_mv_drop", alSym("tok")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("dres"), -2},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), []any{nil}}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("dres"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_mbox_full"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("ret"), alSym("msg")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_recv_vec_kind",
			[]any{[]any{alSym("ms"), alSym("val")}, []any{alSym("sub"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 32},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wm"), alSym("i64"), []any{alSym("val->i64"), alSym("ms")}},
					[]any{alSym("v"), alSym("val"), []any{nil}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wm"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("wm"), 0},
					[]any{alSym("set!"), alSym("v"), []any{alSym("call"), "rt_acr_recv"}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("r"), alSym("val"), []any{alSym("call"), "rt_acr_recv_timeout", alSym("ms")}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("val->i64"), alSym("r")}, 7},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_mv_timeout"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("set!"),
							alSym("v"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("r")}, 1}},
								16,
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("vw"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("vw"), 7}, 5},
							[]any{
								alSym("!="),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("vw"), 5}},
										0,
									},
									255,
								},
								alSym("sub"),
							},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_mv_kind"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{alSym("ret"), alSym("v")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_recv_i64_vec",
			[]any{[]any{alSym("ms"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_acr_recv_vec_kind", alSym("ms"), 136},
		},
		[]any{
			alSym("routine"),
			"rt_acr_recv_f64_vec",
			[]any{[]any{alSym("ms"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_acr_recv_vec_kind", alSym("ms"), 56},
		},
		[]any{
			alSym("routine"),
			"rt_acr_recv_slow",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("mv"), alSym("val")}, []any{alSym("ok"), alSym("i64")}},
				[]any{alSym("call"), "rt_acr_recv_mbox_impl", -1},
				[]any{alSym("ret"), alSym("mv")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_recv",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 32},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("st"), alSym("val"), []any{alSym("tc-load"), alSym("root-stash")}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("st")}, 7}, 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hd"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("st")}, 1}},
									8,
								},
							},
							[]any{
								alSym("tl"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("st")}, 1}},
									16,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("hd")}, 7}, 1},
							[]any{alSym("tailcall"), "rt_w2p_err_type_val"},
						},
						[]any{alSym("tc-store"), alSym("root-stash"), alSym("tl")},
						[]any{
							alSym("ret"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hd")}, 1}},
								8,
							},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{
						alSym("act"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122888}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("act"), 0},
						[]any{
							alSym("!="),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 192},
							2,
						},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("hw"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122960}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("hw"), 0},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("word"), alSym("i64"), []any{alSym("xor"), alSym("hw"), 3}}},
									[]any{
										alSym("store-rel"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122960}},
										0,
										0,
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("and"), alSym("word"), 7}, 0},
										[]any{alSym("ret"), []any{alSym("i64->val"), alSym("word")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("and"), alSym("word"), 7}, 2},
										[]any{alSym("ret"), []any{alSym("call"), "rt_acr_decode_local_down", alSym("word")}},
									},
									[]any{
										alSym("ret"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("word"), 6},
											[]any{alSym("true")},
											[]any{alSym("i64->val"), alSym("word")},
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 232},
									0,
								},
								[]any{
									alSym("<="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_attached"}},
										0,
									},
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_cache"}},
										0,
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("mlk"), alSym("i64"), []any{alSym("+"), alSym("act"), 64}}},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mlk")}, 0, 1},
										0,
									},
									[]any{alSym("call-void"), "rt_spin_lock", alSym("mlk")},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 192},
										2,
									},
									[]any{
										alSym("progn"),
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mlk")}, 0, 0},
										[]any{alSym("tailcall"), "rt_acr_recv_slow"},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("iw"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 200},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("iw"), 0},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("word"), alSym("i64"), []any{alSym("xor"), alSym("iw"), 3}}},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 200, 0},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("act")},
												168,
												[]any{
													alSym("-"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 168},
													1,
												},
											},
											[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mlk")}, 0, 0},
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("and"), alSym("word"), 7}, 0},
												[]any{alSym("ret"), []any{alSym("i64->val"), alSym("word")}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("and"), alSym("word"), 7}, 2},
												[]any{alSym("ret"), []any{alSym("call"), "rt_acr_decode_local_down", alSym("word")}},
											},
											[]any{
												alSym("ret"),
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("word"), 6},
													[]any{alSym("true")},
													[]any{alSym("i64->val"), alSym("word")},
												},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 72},
										0,
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("w"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122896}},
													0,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("w"), 0},
												[]any{
													alSym("<"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 120},
													64,
												},
												[]any{
													alSym("!="),
													[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 80},
													0,
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("next"),
														alSym("i64"),
														[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 80, 0},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("next"), 0},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("nsp"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("next")}, 24},
															},
															[]any{
																alSym("ntc"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("next")}, 32},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("and"), []any{alSym("!="), alSym("nsp"), 0}, []any{alSym("!="), alSym("ntc"), 0}},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("streak"),
																		alSym("i64"),
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 120},
																	},
																},
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 122896}},
																	0,
																	alSym("w"),
																},
																[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 4},
																[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("next")}, 16, 1},
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 122912}},
																	0,
																	0,
																},
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 122928}},
																	0,
																	0,
																},
																[]any{
																	alSym("if"),
																	[]any{
																		alSym("=="),
																		[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("next")}, 192},
																		2,
																	},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 122880}},
																		0,
																		0,
																	},
																},
																[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 88, alSym("next")},
																[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 96, alSym("act")},
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), alSym("w")},
																	120,
																	[]any{alSym("+"), alSym("streak"), 1},
																},
																[]any{
																	alSym("call-void"),
																	"rt_acr_ctx_switch",
																	[]any{alSym("+"), alSym("act"), 24},
																	alSym("nsp"),
																	alSym("ntc"),
																},
																[]any{
																	alSym("let*"),
																	[]any{
																		[]any{alSym("tc2"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
																		[]any{
																			alSym("w2"),
																			alSym("i64"),
																			[]any{
																				alSym("load"),
																				alSym("i64"),
																				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc2"), 122896}},
																				0,
																			},
																		},
																	},
																	[]any{
																		alSym("if"),
																		[]any{alSym("!="), alSym("w2"), 0},
																		[]any{
																			alSym("let"),
																			[]any{
																				[]any{
																					alSym("prev"),
																					alSym("i64"),
																					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w2")}, 96},
																				},
																			},
																			[]any{
																				alSym("if"),
																				[]any{alSym("!="), alSym("prev"), 0},
																				[]any{
																					alSym("progn"),
																					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w2")}, 96, 0},
																					[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 64, 0},
																				},
																			},
																		},
																	},
																	[]any{
																		alSym("if"),
																		[]any{
																			alSym("!="),
																			[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 192},
																			2,
																		},
																		[]any{
																			alSym("let"),
																			[]any{
																				[]any{
																					alSym("hw2"),
																					alSym("i64"),
																					[]any{
																						alSym("load"),
																						alSym("i64"),
																						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc2"), 122960}},
																						0,
																					},
																				},
																			},
																			[]any{
																				alSym("if"),
																				[]any{alSym("!="), alSym("hw2"), 0},
																				[]any{
																					alSym("let"),
																					[]any{[]any{alSym("word2"), alSym("i64"), []any{alSym("xor"), alSym("hw2"), 3}}},
																					[]any{
																						alSym("store-rel"),
																						alSym("i64"),
																						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc2"), 122960}},
																						0,
																						0,
																					},
																					[]any{
																						alSym("if"),
																						[]any{alSym("=="), []any{alSym("and"), alSym("word2"), 7}, 0},
																						[]any{alSym("ret"), []any{alSym("i64->val"), alSym("word2")}},
																					},
																					[]any{
																						alSym("if"),
																						[]any{alSym("=="), []any{alSym("and"), alSym("word2"), 7}, 2},
																						[]any{alSym("ret"), []any{alSym("call"), "rt_acr_decode_local_down", alSym("word2")}},
																					},
																					[]any{
																						alSym("ret"),
																						[]any{
																							alSym("if"),
																							[]any{alSym("=="), alSym("word2"), 6},
																							[]any{alSym("true")},
																							[]any{alSym("i64->val"), alSym("word2")},
																						},
																					},
																				},
																			},
																		},
																	},
																},
																[]any{alSym("tailcall"), "rt_acr_recv_slow"},
															},
															[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 80, alSym("next")},
														},
													},
												},
											},
										},
									},
								},
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mlk")}, 0, 0},
							},
						},
					},
				},
			},
			[]any{alSym("tailcall"), "rt_acr_recv_slow"},
		},
		[]any{
			alSym("routine"),
			"rt_acr_recv_timeout",
			[]any{[]any{alSym("ms"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 32},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wm"), alSym("i64"), []any{alSym("val->i64"), alSym("ms")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wm"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("st"), alSym("val"), []any{alSym("tc-load"), alSym("root-stash")}}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("st")}, 7}, 1},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("env"),
									alSym("val"),
									[]any{
										alSym("load"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("st")}, 1}},
										8,
									},
								},
								[]any{
									alSym("tl"),
									alSym("val"),
									[]any{
										alSym("load"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("st")}, 1}},
										16,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("env")}, 7}, 1},
								[]any{alSym("tailcall"), "rt_w2p_err_type_val"},
							},
							[]any{alSym("tc-store"), alSym("root-stash"), alSym("tl")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("hd"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("env")}, 1}},
											8,
										},
									},
									[]any{
										alSym("ok_s"),
										alSym("val"),
										[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "acr_d_sym_ok"}},
									},
								},
								[]any{alSym("ret"), []any{alSym("call"), "rt_b_cons", alSym("ok_s"), alSym("hd")}},
							},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("m"), alSym("i64"), []any{alSym("sar"), alSym("wm"), 3}},
						[]any{
							alSym("mc"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym(">"), alSym("m"), 4611686018427}, 4611686018427, alSym("m")},
						},
						[]any{alSym("dl"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("m"), 0},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122888}},
									0,
								},
								0,
							},
							[]any{
								alSym("set!"),
								alSym("dl"),
								[]any{alSym("-"), -2, []any{alSym("*"), alSym("mc"), 1000000}},
							},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("mv0"), alSym("val")}, []any{alSym("ok0"), alSym("i64")}},
								[]any{alSym("call"), "rt_acr_recv_mbox_impl", 0},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("ok0"), 0},
									[]any{alSym("tailcall"), "rt_acr_ok_cons", alSym("mv0")},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
									[]any{
										alSym("if"),
										[]any{alSym(">="), alSym("now"), 0},
										[]any{
											alSym("set!"),
											alSym("dl"),
											[]any{alSym("call"), "rt_acr_dl_after", alSym("now"), []any{alSym("*"), alSym("mc"), 1000000}},
										},
									},
								},
							},
						},
					},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("mv"), alSym("val")}, []any{alSym("ok"), alSym("i64")}},
						[]any{alSym("call"), "rt_acr_recv_mbox_impl", alSym("dl")},
						[]any{alSym("if"), []any{alSym("=="), alSym("ok"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{alSym("tailcall"), "rt_acr_ok_cons", alSym("mv")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_ok_cons",
			[]any{[]any{alSym("msg"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("msg_keep"), alSym("val"), alSym("msg")},
					[]any{
						alSym("ok_w"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sym_ok"}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ok_w"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("set!"),
							alSym("ok_w"),
							[]any{
								alSym("val->i64"),
								[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "acr_d_sym_ok"}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("ok_w"), 7}, 3},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sym_ok"}},
								0,
								alSym("ok_w"),
							},
						},
					},
				},
				[]any{
					alSym("ret"),
					[]any{alSym("call"), "rt_b_cons", []any{alSym("i64->val"), alSym("ok_w")}, alSym("msg_keep")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_recv_mbox_raw",
			[]any{[]any{alSym("dl"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 32},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wd"), alSym("i64"), []any{alSym("val->i64"), alSym("dl")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wd"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("mv"), alSym("val")}, []any{alSym("ok"), alSym("i64")}},
					[]any{
						alSym("call"),
						"rt_acr_recv_mbox_impl",
						[]any{alSym("if"), []any{alSym("<"), alSym("wd"), 0}, -1, []any{alSym("sar"), alSym("wd"), 3}},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("ok"), 0}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("mv_keep"), alSym("val"), alSym("mv")},
							[]any{
								alSym("ok_s"),
								alSym("val"),
								[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "acr_d_sym_ok"}},
							},
						},
						[]any{alSym("ret"), []any{alSym("call"), "rt_b_cons", alSym("ok_s"), alSym("mv_keep")}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_monitor",
			[]any{[]any{alSym("pid"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 32},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("pid")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wp"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wp"), 5}},
									0,
								},
								248,
							},
							72,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_not_pid"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_multicore_active"}},
							0,
						},
						0,
					},
					[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("tc0"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
						[]any{
							alSym("self_act0"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 122888}},
								0,
							},
						},
						[]any{
							alSym("self_act"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("self_act0"), 0},
								alSym("self_act0"),
								[]any{alSym("call"), "rt_acr_current_actor"},
							},
						},
						[]any{
							alSym("raw_pid"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pid")}, 5}},
								8,
							},
						},
						[]any{alSym("dst_node"), alSym("i64"), []any{alSym("shr"), alSym("raw_pid"), 32}},
						[]any{alSym("dst_local"), alSym("i64"), []any{alSym("and"), alSym("raw_pid"), 4294967295}},
						[]any{
							alSym("my_node"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("dst_node"), alSym("my_node")},
							[]any{alSym("=="), alSym("dst_node"), 0},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("cur_w"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 122896}},
											0,
										},
									},
									[]any{
										alSym("cached"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("cur_w"), 0},
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 104},
											0,
										},
									},
									[]any{
										alSym("cache_hit"),
										alSym("b1"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("cached"), 0},
											[]any{
												alSym("=="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 112},
												alSym("dst_local"),
											},
											[]any{
												alSym("!="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cached")}, 88},
												0,
											},
										},
									},
									[]any{
										alSym("target"),
										alSym("i64"),
										[]any{
											alSym("if"),
											alSym("cache_hit"),
											alSym("cached"),
											[]any{alSym("call"), "rt_acr_tbl_lookup", alSym("dst_local")},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("target"), 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{alSym("mlk"), alSym("i64"), []any{alSym("+"), alSym("target"), 64}},
											[]any{
												alSym("wid"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("self_act")}, 0},
											},
											[]any{alSym("spill"), alSym("i64"), 0},
										},
										[]any{alSym("call-void"), "rt_spin_lock", alSym("mlk")},
										[]any{
											alSym("if"),
											[]any{
												alSym("!="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 88},
												0,
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 240},
													0,
												},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("target")},
														240,
														alSym("wid"),
													},
													[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
													[]any{
														alSym("if"),
														[]any{alSym("not"), alSym("cache_hit")},
														[]any{alSym("call-void"), "rt_acr_desc_release", alSym("target")},
													},
													[]any{alSym("ret"), []any{alSym("true")}},
												},
												[]any{alSym("set!"), alSym("spill"), 1},
											},
										},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("spill"), 0},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("mn"), alSym("i64"), []any{alSym("call"), "rt_w2p_mon_alloc"}}},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("mn"), 0},
													[]any{
														alSym("progn"),
														[]any{
															alSym("if"),
															[]any{alSym("not"), alSym("cache_hit")},
															[]any{alSym("call-void"), "rt_acr_desc_release", alSym("target")},
														},
														[]any{alSym("call-void"), "rt_gc_oom"},
														[]any{alSym("ret"), []any{nil}},
													},
												},
												[]any{alSym("call-void"), "rt_spin_lock", alSym("mlk")},
												[]any{
													alSym("if"),
													[]any{
														alSym("!="),
														[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 88},
														0,
													},
													[]any{
														alSym("progn"),
														[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mn")}, 0, alSym("wid")},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("mn")},
															8,
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 96},
														},
														[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 96, alSym("mn")},
														[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
														[]any{
															alSym("if"),
															[]any{alSym("not"), alSym("cache_hit")},
															[]any{alSym("call-void"), "rt_acr_desc_release", alSym("target")},
														},
														[]any{alSym("ret"), []any{alSym("true")}},
													},
												},
												[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
												[]any{alSym("call-void"), "rt_w2p_mon_free", alSym("mn")},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("not"), alSym("cache_hit")},
											[]any{alSym("call-void"), "rt_acr_desc_release", alSym("target")},
										},
									},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("pid_keep"), alSym("val"), alSym("pid")},
									[]any{
										alSym("np"),
										alSym("val"),
										[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "acr_d_sym_noproc"}},
									},
									[]any{
										alSym("dn"),
										alSym("val"),
										[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "acr_d_sym_down"}},
									},
									[]any{alSym("tail1"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("np"), []any{nil}}},
									[]any{
										alSym("tail2"),
										alSym("val"),
										[]any{alSym("call"), "rt_b_cons", alSym("pid_keep"), alSym("tail1")},
									},
									[]any{
										alSym("msg_val"),
										alSym("val"),
										[]any{alSym("call"), "rt_b_cons", alSym("dn"), alSym("tail2")},
									},
									[]any{alSym("enc"), alSym("i64"), []any{alSym("call"), "rt_wire_encode", alSym("msg_val"), 0}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("<="),
										[]any{alSym("call"), "rt_acr_deliver_msg", alSym("self_act"), alSym("enc"), 0},
										0,
									},
									[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("enc")},
								},
								[]any{alSym("ret"), []any{alSym("true")}},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("my_lid"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("self_act")}, 0},
									4294967295,
								},
							},
							[]any{
								alSym("ref"),
								alSym("i64"),
								[]any{
									alSym("xadd"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_rmon_next_ref"}},
									0,
									1,
								},
							},
							[]any{
								alSym("peer"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w2p_peer_lookup", alSym("dst_node")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("peer"), 0},
								[]any{
									alSym("<"),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8},
									0,
								},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("call-void"),
									"rt_acr_deliver_rmon_down",
									alSym("self_act"),
									alSym("ref"),
									alSym("raw_pid"),
									3,
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("ref"), 3}}},
							},
						},
						[]any{alSym("call-void"), "rt_acr_reactor_ensure"},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("rc"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_acr_node_send_mon_req",
										alSym("raw_pid"),
										alSym("dst_node"),
										alSym("peer"),
										alSym("my_node"),
										alSym("my_lid"),
										alSym("ref"),
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("rc"), 0},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), []any{nil}}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("rc"), 0},
								[]any{
									alSym("call-void"),
									"rt_acr_deliver_rmon_down",
									alSym("self_act"),
									alSym("ref"),
									alSym("raw_pid"),
									3,
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("ref"), 3}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_lib_shutdown",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_inited"}},
						0,
					},
					0,
				},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_inited"}},
						0,
					},
					0,
				},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_ctrl_inited"}},
						0,
					},
					0,
				},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_dio_inited"}},
						0,
					},
					0,
				},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_dio_fast_inited"}},
						0,
					},
					0,
				},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_node_listen_claimed"}},
						0,
					},
					0,
				},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("bk"), alSym("i64"), []any{alSym("sym-addr"), "rt_peer_buckets"}},
					[]any{alSym("b"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("b"), 256},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bk"), []any{alSym("shl"), alSym("b"), 3}}},
								0,
							},
							0,
						},
						[]any{alSym("ret"), -1},
					},
					[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), 1}},
				},
			},
			[]any{alSym("tailcall"), "rt_lib_shutdown"},
		},
	}
}

// Return the complete list of trusted Alien-S v2 (data ...) and (routine ...) forms for the ACR runtime.
func xaAcrRtForms() any {
	return xaAcrRtConcat(
		[]any{
			xaAcrRtDataForms(),
			xaAcrLinksDataForms(),
			xaAcrRtCoreRoutines(),
			xaAcrRtSchedRoutines(),
			xaAcrRtAbiRoutines(),
			xaAcrLinksRoutines(),
		},
	)
}

// Return the exact signature allowlist matching every (routine ...) in xa-acr-rt-forms.
func xaAcrRtExpectedSigs() any {
	return xaAppendFast(
		[]any{
			[]any{"rt_acr_parse_env_u64", []any{"i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
			[]any{"rt_acr_parse_sim_seed", nil, []any{"i64"}},
			[]any{"rt_acr_sim_rand", nil, []any{"i64"}},
			[]any{"rt_acr_scrub_qwords", []any{"i64", "i64"}, nil},
			[]any{"rt_acr_scrub_tc", []any{"i64"}, nil},
			[]any{"rt_acr_tc_ffi_release", []any{"i64"}, nil},
			[]any{"rt_acr_slab_cold_push_locked", []any{"i64"}, nil},
			[]any{"rt_acr_slab_cold_pop_locked", nil, []any{"i64"}},
			[]any{"rt_acr_alloc_actor_region", nil, []any{"i64", "i64", "i64", "i64"}},
			[]any{"rt_acr_free_actor_region", []any{"i64", "i64", "i64", "i64", "i64"}, nil},
			[]any{"rt_acr_slab_warm_add_locked", []any{"i64"}, nil},
			[]any{"rt_acr_slab_detach_excess", []any{"i64", "i64", "i64"}, []any{"i64"}},
			[]any{"rt_acr_slab_reclaim_yield", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
			[]any{"rt_acr_slab_reclaim_idle", []any{"i64", "i64", "i64"}, nil},
			[]any{"rt_acr_tc_get", nil, []any{"i64"}},
			[]any{"rt_acr_tc_alloc", nil, []any{"i64"}},
			[]any{"rt_acr_madvise_pages", []any{"i64", "i64", "i64"}, nil},
			[]any{"rt_acr_madvise_inward", []any{"i64", "i64"}, nil},
			[]any{"rt_acr_tc_drop_cold_pages", []any{"i64"}, nil},
			[]any{"rt_acr_tc_put", []any{"i64"}, nil},
			[]any{"rt_acr_tc_fresh", nil, []any{"i64"}},
			[]any{"rt_acr_fn_needs_tc", []any{"val"}, []any{"i64"}},
			[]any{"rt_acr_tc_clean", []any{"i64"}, []any{"i64"}},
			[]any{"rt_acr_tc_snapshot", []any{"i64", "i64", "i64"}, nil},
			[]any{"rt_acr_cblk_alloc", []any{"i64"}, []any{"i64"}},
			[]any{"rt_acr_cblk_shrink", []any{"i64", "i64"}, nil},
			[]any{"rt_acr_cblk_free", []any{"i64"}, nil},
			[]any{"rt_acr_nz_range", []any{"i64", "i64"}, []any{"i64"}},
			[]any{"rt_acr_snap_nnz", []any{"i64"}, []any{"i64"}},
			[]any{"rt_acr_spk_pack", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
			[]any{"rt_acr_spk_unpack", []any{"i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
			[]any{"rt_acr_snap_sparse", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
			[]any{"rt_acr_stk_detach", []any{"i64", "i64", "i64"}, []any{"i64"}},
			[]any{"rt_acr_snap_word", []any{"i64", "i64"}, []any{"i64"}},
			[]any{"rt_acr_stk_drop", []any{"i64"}, nil},
			[]any{"rt_acr_stk_attach", []any{"i64"}, []any{"i64"}},
			[]any{"rt_acr_glob_pop", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
			[]any{"rt_acr_sarg_try_inline", []any{"val"}, []any{"i64", "i64", "i64"}},
			[]any{"rt_acr_sarg_compact", []any{"i64"}, []any{"i64"}},
			[]any{"rt_acr_sarg_free", []any{"i64"}, nil},
			[]any{"rt_acr_mag_slot", []any{"i64"}, []any{"i64"}},
			[]any{"rt_acr_mag_pop", []any{"i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
			[]any{"rt_acr_mag_push", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, nil},
			[]any{"rt_acr_desc_alloc", nil, []any{"i64"}},
			[]any{"rt_acr_desc_recycle", []any{"i64"}, nil},
			[]any{"rt_acr_tbl_ensure", nil, []any{"i64"}},
			[]any{"rt_acr_tbl_insert", []any{"i64"}, nil},
			[]any{"rt_acr_tbl_lookup", []any{"i64"}, []any{"i64"}},
			[]any{"rt_acr_tbl_unlink", []any{"i64"}, nil},
			[]any{"rt_acr_theap_up", []any{"i64", "i64", "i64", "i64"}, nil},
			[]any{"rt_acr_theap_down", []any{"i64", "i64", "i64", "i64"}, nil},
			[]any{"rt_acr_theap_delete", []any{"i64", "i64"}, nil},
			[]any{"rt_acr_timer_insert_locked", []any{"i64", "i64", "i64"}, []any{"i64"}},
			[]any{"rt_acr_timer_update_locked", []any{"i64", "i64", "i64"}, nil},
			[]any{"rt_acr_timer_remove_locked", []any{"i64", "i64"}, nil},
			[]any{"rt_acr_runq_push_locked", []any{"i64", "i64"}, nil},
			[]any{"rt_acr_runq_dec_locked", []any{"i64", "i64"}, nil},
			[]any{"rt_acr_pop_ready", []any{"i64"}, []any{"i64"}},
			[]any{"rt_acr_wake_sleeping_peer", []any{"i64"}, nil},
			[]any{"rt_acr_wake_sleeping_peer_io", []any{"i64"}, nil},
			[]any{"rt_acr_signal_sleeping_peer", []any{"i64"}, nil},
			[]any{"rt_acr_peer_runnext_locked", []any{"i64"}, []any{"i64"}},
			[]any{"rt_acr_rn_tag", []any{"i64"}, []any{"i64"}},
			[]any{"rt_acr_try_steal", []any{"i64"}, []any{"i64"}},
			[]any{"rt_acr_no_thp_main", nil, nil},
			[]any{"rt_acr_ensure_main", nil, []any{"i64"}},
			[]any{"rt_acr_current_actor", nil, []any{"i64"}},
			[]any{"rt_acr_claim_worker_wake_ex", []any{"i64"}, []any{"i64"}},
			[]any{"rt_acr_claim_worker_wake", []any{"i64"}, []any{"i64"}},
			[]any{"rt_acr_reactor_shard_has_waiters", []any{"i64"}, []any{"i64"}},
			[]any{"rt_acr_reactor_kick_worker", []any{"i64"}, nil},
			[]any{"rt_acr_signal_worker", []any{"i64", "i64"}, nil},
			[]any{"rt_acr_wake_local_io", []any{"i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
			[]any{"rt_acr_wake_batch_on_worker", []any{"i64", "i64", "i64"}, []any{"i64"}},
			[]any{"rt_acr_pool_pop", []any{"i64", "i64"}, []any{"i64", "i64", "i64", "i64"}},
			[]any{"rt_acr_init_tc", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
			[]any{"rt_acr_deliver_msg", []any{"i64", "i64", "i64"}, []any{"i64"}},
			[]any{"rt_acr_finish_handoff", nil, nil},
			[]any{"rt_acr_try_recv_handoff", []any{"i64"}, []any{"i64"}},
			[]any{"rt_acr_decode_local_down", []any{"i64"}, []any{"val"}},
			[]any{"rt_acr_deliver_local_down", []any{"i64", "i64", "i64", "i64"}, nil},
			[]any{"rt_acr_reap_actor", []any{"i64", "i64", "i64"}, nil},
			[]any{"rt_acr_slot_oom", []any{"i64", "i64"}, nil},
			[]any{"rt_acr_worker_entry", []any{"i64"}, nil},
			[]any{"rt_acr_sim_release", nil, nil},
			[]any{"rt_acr_park_wait_io", []any{"i64"}, nil},
			[]any{"rt_acr_wake_from_io", []any{"i64"}, nil},
			[]any{"rt_acr_probe_fsgsbase", nil, []any{"i64"}},
			[]any{"rt_acr_probe_pagesz", nil, []any{"i64"}},
			[]any{"rt_acr_ensure_sched", nil, nil},
			[]any{"rt_acr_reclaim_heap_keep_rb", []any{"i64"}, nil},
			[]any{"rt_acr_actor_catch", []any{"val"}, nil},
			[]any{"rt_acr_apply_list_entry", nil, []any{"val"}},
			[]any{"rt_acr_actor_entry", nil, nil},
			[]any{"rt_acr_actor_finish", []any{"i64"}, nil},
			[]any{"rt_acr_poll_slow", nil, nil},
			[]any{"rt_acr_park_evac", nil, nil},
			[]any{"rt_acr_park_restore", nil, nil},
			[]any{"rt_acr_clock_now", []any{"i64"}, []any{"i64"}},
			[]any{"rt_acr_dl_after", []any{"i64", "i64"}, []any{"i64"}},
			[]any{"rt_acr_park_timer_locked", []any{"i64", "i64", "i64"}, []any{"i64"}},
			[]any{"rt_acr_park_key", []any{"i64"}, []any{"i64"}},
			[]any{"rt_acr_arm_pending_locked", []any{"i64", "i64", "i64", "i64"}, []any{"i64", "i64"}},
			[]any{"rt_acr_recv_mbox_impl", []any{"i64"}, []any{"val", "i64"}},
			[]any{"rt_acr_self", nil, []any{"val"}},
			[]any{"rt_acr_spawn", []any{"val", "val"}, []any{"val"}},
			[]any{"rt_acr_send", []any{"val", "val"}, []any{"val"}},
			[]any{"rt_acr_mv_detach", []any{"val"}, []any{"i64"}},
			[]any{"rt_acr_mv_drop", []any{"i64"}, nil},
			[]any{"rt_acr_mv_pin_ok", []any{"i64"}, []any{"i64"}},
			[]any{"rt_acr_mv_old_bump", []any{"i64"}, []any{"i64"}},
			[]any{"rt_acr_mv_adopt", []any{"i64"}, []any{"val"}},
			[]any{"rt_acr_send_move", []any{"val", "val"}, []any{"val"}},
			[]any{"rt_acr_recv_vec_kind", []any{"val", "i64"}, []any{"val"}},
			[]any{"rt_acr_recv_i64_vec", []any{"val"}, []any{"val"}},
			[]any{"rt_acr_recv_f64_vec", []any{"val"}, []any{"val"}},
			[]any{"rt_acr_recv_slow", nil, []any{"val"}},
			[]any{"rt_acr_recv", nil, []any{"val"}},
			[]any{"rt_acr_recv_timeout", []any{"val"}, []any{"val"}},
			[]any{"rt_acr_ok_cons", []any{"val"}, []any{"val"}},
			[]any{"rt_acr_recv_mbox_raw", []any{"val"}, []any{"val"}},
			[]any{"rt_acr_monitor", []any{"val"}, []any{"val"}},
			[]any{"rt_acr_lib_shutdown", nil, []any{"i64"}},
		},
		xaAcrLinksExpectedSigs(),
	)
}

// Construct the checked 9-tuple runtime manifest for the ACR M:N green-actor runtime.
func xaAcrRtManifest() any {
	return xaAcrMkManifest(
		"xa_acr_runtime",
		xaAcrRtForms(),
		xaAcrRtExpectedSigs(),
		nil,
		xaAcrRtAsmIr(),
		xaAcrRtAsmRoots(),
		xaAcrRtDataIr(),
		xaAcrRtDataLabels(),
		xaAcrRtRelocTargets(),
	)
}

// Extend fn-lbl-map with first-class ACR builtin closure mappings (__acr_b_*).
func xaAcrRtBcloFnLbls(fnLblMap any) any {
	__th_1 := fnLblMap
	__th_2 := xaSbPut("__acr_b_self", []any{"rt_acr_self", "rt_acr_clo_self", 0}, __th_1)
	__th_3 := xaSbPut("__acr_b_spawn", []any{"rt_acr_spawn", "rt_acr_clo_spawn", 2}, __th_2)
	__th_4 := xaSbPut("__acr_b_send", []any{"rt_acr_send", "rt_acr_clo_send", 2}, __th_3)
	__th_5 := xaSbPut("__acr_b_recv", []any{"rt_acr_recv", "rt_acr_clo_recv", 0}, __th_4)
	__th_6 := xaSbPut(
		"__acr_b_recv_timeout",
		[]any{"rt_acr_recv_timeout", "rt_acr_clo_recv_timeout", 1},
		__th_5,
	)
	__th_7 := xaSbPut(
		"__acr_b_recv_mbox_raw",
		[]any{"rt_acr_recv_mbox_raw", "rt_acr_clo_recv_mbox_raw", 1},
		__th_6,
	)
	return xaSbPut("__acr_b_monitor", []any{"rt_acr_monitor", "rt_acr_clo_monitor", 1}, __th_7)
}

// Verify ACR runtime manifest validation, bclo map entries, live Alien-S v2 lowering,
// handwritten ASM root signature checking, and stock privileged AIR verification.
func xaAcrSelftestRuntime() any {
	man := xaAcrRtManifest()
	vr := xaAcrValidateManifest(man)
	if (!alTruthy(xaAcrOkP(vr))) {
		panic(alCat("acr-runtime-selftest: manifest validation failed: ", alTail(vr)))
	} else {
		vv := alTail(vr)
		optData := nth(0, vv)
		optRforms := nth(1, vv)
		optSigs := nth(2, vv)
		bmap := xaAcrRtBcloFnLbls(map[any]any{})
		bSelf := xaSbGet("__acr_b_self", bmap)
		bSpawn := xaSbGet("__acr_b_spawn", bmap)
		bMon := xaSbGet("__acr_b_monitor", bmap)
		if (!(alEqual(alTail(bSelf), []any{"rt_acr_self", "rt_acr_clo_self", 0}) &&
			alEqual(alTail(bSpawn), []any{"rt_acr_spawn", "rt_acr_clo_spawn", 2}) &&
			alEqual(alTail(bMon), []any{"rt_acr_monitor", "rt_acr_clo_monitor", 1}) &&
			(xaAcrRtStockAsmRefs() == nil))) {
			panic("acr-runtime-selftest: bclo-fn-lbls or stock-asm-refs mismatch")
		} else {
			stockRaw := xaAirRtFullRawAndLblMap()
			mergedSigs := func() any {
				__th_1 := xaAcrMergeMap(optSigs, nth(2, stockRaw))
				__th_2 := xaSbPut("rt_acr_reactor_ensure", nil, __th_1)
				__th_3 := xaSbPut("rt_acr_reactor_poll_shard", nil, __th_2)
				__th_4 := xaSbPut("rt_acr_reactor_steal_poll_peers", nil, __th_3)
				__th_5 := xaSbPut("rt_acr_node_send_remote", []any{"val"}, __th_4)
				__th_6 := xaSbPut("rt_acr_node_send_mon_req", []any{"i64"}, __th_5)
				__th_7 := xaSbPut("rt_acr_node_send_down_async", nil, __th_6)
				return xaSbPut("rt_acr_node_send_demon_async", nil, __th_7)
			}()
			optFns0 := xaAirRtLowerRoutines(optRforms, "x86-64", mergedSigs)
			optFns := xaAirLFixEffectsOpts(optFns0, true)
			asmOk := xaAcrCheckAsmCalls(optFns, xaAcrManAsmRoots(man))
			optLmod := xaAirMkMod(xaAcrManName(man), optData, optFns, []any{"privileged"})
			ver := xaAirVerifyModOpts(optLmod, true)
			if (nth(0, ver) == nil) {
				panic(alCat("acr-runtime-selftest: AIR verify failed: ", xaBeX64JoinErrs(nth(1, ver))))
			} else {
				return alCat("acr-runtime-selftest ok (", alStr(xaListLen(optFns)), " routines, ", alStr(xaListLen(xaAcrManAsmRoots(man))), " asm roots, ", alStr(xaListLen(xaAcrManDataLabels(man))), " data labels, AIR verified)")
			}
		}
	}
}

