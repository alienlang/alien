// [Alien pure view (go) | 42 fns, 0 structs | 0 effectful]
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
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Tail-recursively reverse-prepend elements of rxs onto acc.
// local
func xaAcrReactorRevPrepend(rxs any, acc any) any {
	if (rxs == nil) {
		return acc
	} else {
		return xaAcrReactorRevPrepend(alTail(rxs), alCons(alHead(rxs), acc))
	}
}

// Tail-recursively fold a list of form groups into a single reversed accumulator.
// local
func xaAcrReactorConcatRev(groups any, acc any) any {
	if (groups == nil) {
		return acc
	} else {
		return xaAcrReactorConcatRev(alTail(groups), xaAcrReactorRevPrepend(alHead(groups), acc))
	}
}

// Flatten a list of Alien-S v2 form groups preserving declaration order.
// local
func xaAcrReactorConcat(groups any) any {
	return reverse(xaAcrReactorConcatRev(groups, nil))
}

// Emit forward normalized static .data IR for reactor state, 8 unix-* closures, and 2 node closures.
func xaAcrReactorDataIr() any {
	return reverse(
		func() any {
			__th_1 := xaAsm(
				nil,
				align8(),
				label("acr_reactor_inited"),
				quadData(0),
				label("acr_reactor_init_lock"),
				quadData(0),
				label("acr_reactor_nshards"),
				quadData(0),
				label("acr_reactor_shard_base"),
				quadData(0),
				label("acr_reactor_fdst"),
				quadData(0),
				label("acr_reactor_rspin"),
				quadData(0),
				label("acr_reactor_k2n"),
				quadData(0),
				label("acr_reactor_no_pwait2"),
				quadData(0),
				label("acr_reactor_home_rr"),
				quadData(0),
				label("acr_tcp_fd_lock"),
				quadData(0),
				label("acr_tcp_fd_locks"),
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
				label("acr_tcp_fd_tbl"),
				quadData(0),
				label("acr_node_listen_claimed"),
				quadData(0),
				label("acr_ctrl_inited"),
				quadData(0),
				label("acr_ctrl_init_lock"),
				quadData(0),
				label("acr_ctrl_q_lock"),
				quadData(0),
				label("acr_ctrl_q_head"),
				quadData(0),
				label("acr_ctrl_q_tail"),
				quadData(0),
				label("acr_ctrl_q_futex"),
				quadData(0),
				label("acr_ctrl_q_len"),
				quadData(0),
				label("acr_ctrl_fl_lock"),
				quadData(0),
				label("acr_ctrl_fl_head"),
				quadData(0),
			)
			__th_2 := xaRtDataBclo("rt_acr_clo_unix_listen", "rt_acr_unix_listen", 1, __th_1)
			__th_3 := xaRtDataBclo("rt_acr_clo_unix_connect", "rt_acr_unix_connect", 1, __th_2)
			__th_4 := xaRtDataBclo("rt_acr_clo_unix_accept", "rt_acr_unix_accept", 1, __th_3)
			__th_5 := xaRtDataBclo("rt_acr_clo_unix_read_line", "rt_acr_unix_read_line", 1, __th_4)
			__th_6 := xaRtDataBclo("rt_acr_clo_unix_read_line_bounded", "rt_acr_unix_read_line_bounded", 3, __th_5)
			__th_7 := xaRtDataBclo("rt_acr_clo_unix_write", "rt_acr_unix_write", 2, __th_6)
			__th_8 := xaRtDataBclo("rt_acr_clo_unix_write_bounded", "rt_acr_unix_write_bounded", 3, __th_7)
			__th_9 := xaRtDataBclo("rt_acr_clo_unix_close", "rt_acr_unix_close", 1, __th_8)
			__th_10 := xaRtDataBclo("rt_acr_clo_node_listen", "rt_acr_node_listen", 2, __th_9)
			return xaRtDataBclo("rt_acr_clo_node_connect", "rt_acr_node_connect", 3, __th_10)
		}(),
	)
}

// Return the exact list of static .data labels defined by xa-acr-reactor-data-ir.
func xaAcrReactorDataLabels() any {
	return []any{
		"acr_reactor_inited",
		"acr_reactor_init_lock",
		"acr_reactor_nshards",
		"acr_reactor_shard_base",
		"acr_reactor_fdst",
		"acr_reactor_rspin",
		"acr_reactor_k2n",
		"acr_reactor_no_pwait2",
		"acr_reactor_home_rr",
		"acr_tcp_fd_lock",
		"acr_tcp_fd_locks",
		"acr_tcp_fd_tbl",
		"acr_node_listen_claimed",
		"acr_ctrl_inited",
		"acr_ctrl_init_lock",
		"acr_ctrl_q_lock",
		"acr_ctrl_q_head",
		"acr_ctrl_q_tail",
		"acr_ctrl_q_futex",
		"acr_ctrl_q_len",
		"acr_ctrl_fl_lock",
		"acr_ctrl_fl_head",
		"rt_acr_clo_unix_listen",
		"rt_acr_clo_unix_connect",
		"rt_acr_clo_unix_accept",
		"rt_acr_clo_unix_read_line",
		"rt_acr_clo_unix_read_line_bounded",
		"rt_acr_clo_unix_write",
		"rt_acr_clo_unix_write_bounded",
		"rt_acr_clo_unix_close",
		"rt_acr_clo_node_listen",
		"rt_acr_clo_node_connect",
	}
}

// Append uring-only state after the existing runtime data to preserve hot epoll offsets.
func xaAcrUringDataIr() any {
	return reverse(xaAsm(nil, label("acr_uring_eexist"), quadData(0)))
}

// Declare the trailing uring-only data for manifest validation.
func xaAcrUringDataLabels() any {
	return []any{"acr_uring_eexist"}
}

// Split the uring-only suffix from the normalized manifest so emitters can place it
// after user data without shifting any pre-existing .data symbol.
func xaAcrUringSplitData(xs any) any {
	rev := reverse(xs)
	tailIr := xaNormInsts(xaAcrUringDataIr())
	if (pairp(rev) &&
		pairp(alTail(rev)) &&
		alEqual(alHead(rev), alHead(alTail(tailIr))) &&
		alEqual(alHead(alTail(rev)), alHead(tailIr))) {
		return alCons(reverse(alTail(alTail(rev))), alCons([]any{xaOpId("align8")}, tailIr))
	} else {
		panic("acr-compile: missing uring data suffix")
	}
}

// Return the exact quad-label relocation targets referenced by xa-acr-reactor-data-ir.
func xaAcrReactorRelocTargets() any {
	return []any{
		"rt_acr_unix_listen",
		"rt_acr_unix_connect",
		"rt_acr_unix_accept",
		"rt_acr_unix_read_line",
		"rt_acr_unix_read_line_bounded",
		"rt_acr_unix_write",
		"rt_acr_unix_write_bounded",
		"rt_acr_unix_close",
		"rt_acr_node_listen",
		"rt_acr_node_connect",
	}
}

// Emit forward normalized x86-64 ASM IR for raw Linux epoll/eventfd2/getsockname/sendmsg syscalls.
// Linux x86-64 numbers: epoll_create1=291, epoll_ctl=233, epoll_pwait=281, eventfd2=290, getsockname=51,
// sendmsg=46, sendfile=40, splice=275, io_uring setup/enter/register=425/426/427, epoll_pwait2=441.
// SysV 4th arg is rcx (reg 1); Linux syscall ABI expects 4th arg in r10 (reg 10), 5th in r8, 6th in r9.
func xaAcrReactorX64AsmIr() any {
	return reverse(
		xaAsm(
			nil,
			label("rt_acr_sys_epoll_create1"),
			movRi(0, 291),
			syscall(),
			ret(),
			label("rt_acr_sys_epoll_ctl"),
			movRr(10, 1),
			movRi(0, 233),
			syscall(),
			ret(),
			label("rt_acr_sys_epoll_pwait"),
			movRr(10, 1),
			movRi(0, 281),
			syscall(),
			ret(),
			label("rt_acr_sys_eventfd2"),
			movRi(0, 290),
			syscall(),
			ret(),
			label("rt_acr_sys_getsockname"),
			movRi(0, 51),
			syscall(),
			ret(),
			label("rt_acr_sys_sendmsg"),
			movRi(0, 46),
			syscall(),
			ret(),
			label("rt_acr_sys_sendfile"),
			movRr(10, 1),
			movRi(0, 40),
			syscall(),
			ret(),
			label("rt_acr_sys_splice"),
			movRr(10, 1),
			movRi(0, 275),
			syscall(),
			ret(),
			label("rt_acr_sys_io_uring_setup"),
			movRi(0, 425),
			syscall(),
			ret(),
			label("rt_acr_sys_io_uring_enter"),
			movRr(10, 1),
			movRi(0, 426),
			syscall(),
			ret(),
			label("rt_acr_sys_io_uring_register"),
			movRr(10, 1),
			movRi(0, 427),
			syscall(),
			ret(),
			label("rt_acr_sys_epoll_pwait2"),
			movRr(10, 1),
			movRi(0, 441),
			syscall(),
			ret(),
		),
	)
}

// Emit forward AArch64 ASM IR for raw Linux epoll/eventfd2/getsockname/sendmsg syscalls.
// Linux AArch64 numbers: epoll_create1=20, epoll_ctl=21, epoll_pwait=22, eventfd2=19, getsockname=204,
// sendmsg=211, sendfile=71, splice=76, io_uring setup/enter/register=425/426/427, epoll_pwait2=441.
// On AArch64 Linux syscall ABI, arguments 0..5 are already in x0..x5.
func xaAcrReactorA64AsmIr() any {
	return []any{
		[]any{alSym("lbl"), "rt_acr_sys_epoll_create1"},
		[]any{alSym("movz"), 8, 20, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_acr_sys_epoll_ctl"},
		[]any{alSym("movz"), 8, 21, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_acr_sys_epoll_pwait"},
		[]any{alSym("movz"), 8, 22, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_acr_sys_eventfd2"},
		[]any{alSym("movz"), 8, 19, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_acr_sys_getsockname"},
		[]any{alSym("movz"), 8, 204, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_acr_sys_sendmsg"},
		[]any{alSym("movz"), 8, 211, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_acr_sys_sendfile"},
		[]any{alSym("movz"), 8, 71, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_acr_sys_splice"},
		[]any{alSym("movz"), 8, 76, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_acr_sys_io_uring_setup"},
		[]any{alSym("movz"), 8, 425, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_acr_sys_io_uring_enter"},
		[]any{alSym("movz"), 8, 426, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_acr_sys_io_uring_register"},
		[]any{alSym("movz"), 8, 427, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_acr_sys_epoll_pwait2"},
		[]any{alSym("movz"), 8, 441, 0},
		[]any{alSym("svc"), 0},
		[]any{alSym("ret")},
	}
}

// True for the raw syscall stubs Android app seccomp policy kills with SIGSYS (io_uring setup/enter/register on every
// release, epoll_pwait2 before Android 15); Android objects replace their bodies with an -ENOSYS return.
func xaAcrAndroidBlockedStubP(lbl any) any {
	return (alEqual(lbl, "rt_acr_sys_io_uring_setup") ||
		alEqual(lbl, "rt_acr_sys_io_uring_enter") ||
		alEqual(lbl, "rt_acr_sys_io_uring_register") ||
		alEqual(lbl, "rt_acr_sys_epoll_pwait2"))
}

// Drop normalized x86-64 IR up to and including the next ret (op 21).
// local
func xaAcrX64DropToRet(ir any) any {
	if (ir == nil) {
		return nil
	} else if (alHead(alHead(ir)) == 21) {
		return alTail(ir)
	} else {
		return xaAcrX64DropToRet(alTail(ir))
	}
}

// Rewrite Android-blocked x86-64 stubs in normalized IR to `mov rax, -38; ret` (zero blocked syscall instructions).
// local
func xaAcrX64AndroidStubLoop(ir any, acc any) any {
	if (ir == nil) {
		return reverse(acc)
	} else if ((alHead(alHead(ir)) == 0) && alTruthy(xaAcrAndroidBlockedStubP(nth(1, alHead(ir))))) {
		return xaAcrX64AndroidStubLoop(
			xaAcrX64DropToRet(alTail(ir)),
			alCons([]any{21}, alCons([]any{4, 0, -38}, alCons(alHead(ir), acc))),
		)
	} else {
		return xaAcrX64AndroidStubLoop(alTail(ir), alCons(alHead(ir), acc))
	}
}

// x86-64 reactor syscall stubs for x86-64 Android: io_uring and epoll_pwait2 return -ENOSYS without a syscall.
func xaAcrReactorX64AsmIrAndroid() any {
	return xaAcrX64AndroidStubLoop(xaAcrReactorX64AsmIr(), nil)
}

// Drop AArch64 ASM IR up to and including the next (ret).
// local
func xaAcrA64DropToRet(ir any) any {
	if (ir == nil) {
		return nil
	} else if alEqual(alHead(ir), []any{alSym("ret")}) {
		return alTail(ir)
	} else {
		return xaAcrA64DropToRet(alTail(ir))
	}
}

// Rewrite Android-blocked AArch64 stubs to `movn x0, #37; ret` (-ENOSYS, zero blocked svc instructions).
// local
func xaAcrA64AndroidStubLoop(ir any, acc any) any {
	if (ir == nil) {
		return reverse(acc)
	} else if (alEq(alHead(alHead(ir)), alSym("lbl")) &&
		alTruthy(xaAcrAndroidBlockedStubP(nth(1, alHead(ir))))) {
		return xaAcrA64AndroidStubLoop(
			xaAcrA64DropToRet(alTail(ir)),
			alCons([]any{alSym("ret")}, alCons([]any{alSym("movn"), 0, 37, 0}, alCons(alHead(ir), acc))),
		)
	} else {
		return xaAcrA64AndroidStubLoop(alTail(ir), alCons(alHead(ir), acc))
	}
}

// AArch64 reactor syscall stubs for aarch64-linux-android: io_uring and epoll_pwait2 return -ENOSYS without an svc.
func xaAcrReactorA64AsmIrAndroid() any {
	return xaAcrA64AndroidStubLoop(xaAcrReactorA64AsmIr(), nil)
}

// Declare handwritten ASM root signatures checked by xa-acr-c-check-asm-calls.
func xaAcrReactorAsmRoots() any {
	return []any{
		[]any{"rt_acr_sys_epoll_create1", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_sys_epoll_ctl", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_sys_epoll_pwait", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_sys_eventfd2", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_sys_getsockname", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_sys_sendmsg", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_sys_sendfile", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_sys_splice", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_sys_io_uring_setup", []any{"i64", "i64"}, []any{"i64"}},
		[]any{
			"rt_acr_sys_io_uring_enter",
			[]any{"i64", "i64", "i64", "i64", "i64", "i64"},
			[]any{"i64"},
		},
		[]any{"rt_acr_sys_io_uring_register", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_sys_epoll_pwait2", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
	}
}

// Return static AIR (data ...) forms for reactor empty string, localhost, and fatal error message.
// local
func xaAcrReactorDataForms() any {
	return []any{
		[]any{alSym("data"), "acr_d_reactor_empty", "string", ""},
		[]any{alSym("data"), "acr_d_reactor_localhost", "raw", "localhost"},
		[]any{
			alSym("data"),
			"acr_d_msg_reactor_init_err",
			"string",
			"ACR epoll reactor initialization error\n",
		},
		[]any{alSym("data"), "acr_d_env_reactors", "raw", "ALIEN_ACR_REACTORS="},
		[]any{alSym("data"), "acr_d_env_rspin", "raw", "ALIEN_ACR_REACTOR_SPIN="},
		[]any{alSym("data"), "acr_d_env_uring", "raw", "ALIEN_ACR_IO_URING="},
		[]any{alSym("data"), "acr_d_env_uring_defer", "raw", "ALIEN_ACR_IO_URING_DEFER="},
		[]any{alSym("data"), "acr_d_env_uring_test_gen", "raw", "ALIEN_ACR_TEST_URING_GEN="},
		[]any{alSym("data"), "acr_d_env_uring_test_fail", "raw", "ALIEN_ACR_TEST_URING_FAIL_AFTER="},
		[]any{alSym("data"), "acr_d_r_env_workers", "raw", "ALIEN_ACR_WORKERS="},
	}
}

// Return the optional ring backends: dedicated oneshot or worker-integrated multishot.
// Inline ring metadata: +168 SQ flags pointer, +176 bridge (0 new, 1 armed, 2 ready), +184 watch list,
// +192/+200/+208 ADD/MORE/forget counters, +216 retirement requested, +224 queue tail block,
// +232 enabled, +240 setup flags, +248 foreign forgets, +256 undrained cancels, +264 live kernel polls,
// +272 spin credit, +288/+296 cancel tickets taken/drained, +304 stalled-owner mark (drained ticket + 1),
// +312 close drain requested, +384 first queue block.
// local
func xaAcrReactorUringRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_uring_dispose",
			[]any{[]any{alSym("r"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("sq"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 8},
					},
					[]any{
						alSym("cq"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 16},
					},
					[]any{
						alSym("es"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 24},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("es"), 0},
					[]any{
						alSym("sys-void"),
						alSym("munmap"),
						alSym("es"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 48},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("cq"), 0},
						[]any{alSym("!="), alSym("cq"), alSym("sq")},
					},
					[]any{
						alSym("sys-void"),
						alSym("munmap"),
						alSym("cq"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 40},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("sq"), 0},
					[]any{
						alSym("sys-void"),
						alSym("munmap"),
						alSym("sq"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 32},
					},
				},
				[]any{
					alSym("sys-void"),
					alSym("close"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 0},
				},
				[]any{alSym("call-void"), "rt_acr_uring_clear_queue", alSym("r")},
				[]any{alSym("sys-void"), alSym("munmap"), alSym("r"), 4096},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_open",
			[]any{[]any{alSym("multi"), alSym("i64")}, []any{alSym("mode"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("test_gen"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_parse_env_u64",
							[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_uring_test_gen"}},
							25,
							0,
							0,
							2147483646,
						},
					},
					[]any{
						alSym("test_fail"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_parse_env_u64",
							[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_uring_test_fail"}},
							32,
							0,
							0,
							2147483646,
						},
					},
					[]any{alSym("p"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 120}}},
					[]any{alSym("probe"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 136}}},
					[]any{
						alSym("ops"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("!="), alSym("multi"), 0}, 15, 8},
					},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), 120},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, alSym("i"), 0},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("mode"), 0},
					[]any{
						alSym("store"),
						alSym("i32"),
						[]any{alSym("i64->ptr"), alSym("p")},
						8,
						[]any{alSym("trunc"), alSym("i32"), []any{alSym("or"), alSym("mode"), 64}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("fd"),
							alSym("i64"),
							[]any{alSym("call"), "rt_acr_sys_io_uring_setup", 256, alSym("p")},
						},
						[]any{
							alSym("feat"),
							alSym("i64"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 20},
							},
						},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), 0}},
					[]any{alSym("set!"), alSym("i"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("ops"), 3}}},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("probe")}, alSym("i"), 0},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("cancel"), alSym("i64"), []any{alSym("-"), alSym("ops"), 1}},
							[]any{
								alSym("off"),
								alSym("i64"),
								[]any{alSym("+"), 16, []any{alSym("shl"), alSym("cancel"), 3}},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("!="), []any{alSym("and"), alSym("feat"), 258}, 258},
								[]any{
									alSym("<"),
									[]any{
										alSym("call"),
										"rt_acr_sys_io_uring_register",
										alSym("fd"),
										8,
										alSym("probe"),
										alSym("ops"),
									},
									0,
								},
								[]any{
									alSym("<"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("probe")}, 1},
									},
									alSym("ops"),
								},
								[]any{
									alSym("!="),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("probe")}, 64},
									},
									6,
								},
								[]any{
									alSym("!="),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("probe")}, alSym("off")},
									},
									alSym("cancel"),
								},
								[]any{
									alSym("=="),
									[]any{
										alSym("and"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("probe")}, 66},
										},
										1,
									},
									0,
								},
								[]any{
									alSym("=="),
									[]any{
										alSym("and"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i16"),
												[]any{alSym("i64->ptr"), alSym("probe")},
												[]any{alSym("+"), alSym("off"), 2},
											},
										},
										1,
									},
									0,
								},
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("mode"), 0},
									[]any{
										alSym("<"),
										[]any{alSym("call"), "rt_acr_sys_io_uring_enter", alSym("fd"), 0, 0, 0, 0, 0},
										0,
									},
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
								[]any{alSym("ret"), 0},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("ne"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 0},
								},
							},
							[]any{
								alSym("nc"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 4},
								},
							},
							[]any{
								alSym("arr"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 64},
								},
							},
							[]any{
								alSym("cqe"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 100},
								},
							},
							[]any{
								alSym("sl"),
								alSym("i64"),
								[]any{alSym("+"), alSym("arr"), []any{alSym("*"), alSym("ne"), 4}},
							},
							[]any{
								alSym("cl"),
								alSym("i64"),
								[]any{alSym("+"), alSym("cqe"), []any{alSym("*"), alSym("nc"), 16}},
							},
							[]any{alSym("one"), alSym("i64"), []any{alSym("and"), alSym("feat"), 1}},
							[]any{
								alSym("slen"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("one"), 0},
										[]any{alSym(">"), alSym("cl"), alSym("sl")},
									},
									alSym("cl"),
									alSym("sl"),
								},
							},
							[]any{alSym("elen"), alSym("i64"), []any{alSym("*"), alSym("ne"), 64}},
							[]any{alSym("r"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<="), alSym("ne"), 0},
								[]any{alSym(">"), alSym("ne"), 256},
								[]any{alSym("!="), []any{alSym("and"), alSym("ne"), []any{alSym("-"), alSym("ne"), 1}}, 0},
								[]any{alSym("<"), alSym("nc"), alSym("ne")},
								[]any{alSym("!="), []any{alSym("and"), alSym("nc"), []any{alSym("-"), alSym("nc"), 1}}, 0},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{alSym("set!"), alSym("r"), []any{alSym("sys"), alSym("mmap"), 0, 4096, 3, 34, -1, 0}},
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("r"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 0, alSym("fd")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 32, alSym("slen")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 40, alSym("cl")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 48, alSym("elen")},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("r")},
							224,
							[]any{alSym("+"), alSym("r"), 384},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("r")},
							232,
							[]any{alSym("if"), []any{alSym("=="), alSym("mode"), 0}, 1, 0},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 240, alSym("mode")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("sq"),
									alSym("i64"),
									[]any{alSym("sys"), alSym("mmap"), 0, alSym("slen"), 3, 1, alSym("fd"), 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("sq"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_acr_uring_dispose", alSym("r")},
									[]any{alSym("ret"), 0},
								},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 8, alSym("sq")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("cq"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("one"), 0},
											alSym("sq"),
											[]any{alSym("sys"), alSym("mmap"), 0, alSym("cl"), 3, 1, alSym("fd"), 134217728},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<="), alSym("cq"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_acr_uring_dispose", alSym("r")},
										[]any{alSym("ret"), 0},
									},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 16, alSym("cq")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("es"),
											alSym("i64"),
											[]any{alSym("sys"), alSym("mmap"), 0, alSym("elen"), 3, 1, alSym("fd"), 268435456},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<="), alSym("es"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_acr_uring_dispose", alSym("r")},
											[]any{alSym("ret"), 0},
										},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 24, alSym("es")},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("cq"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 16},
									},
									[]any{
										alSym("sm"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i32"),
												[]any{
													alSym("i64->ptr"),
													[]any{
														alSym("+"),
														alSym("sq"),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 48},
														},
													},
												},
												0,
											},
										},
									},
									[]any{
										alSym("cm"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i32"),
												[]any{
													alSym("i64->ptr"),
													[]any{
														alSym("+"),
														alSym("cq"),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 88},
														},
													},
												},
												0,
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("!="), alSym("sm"), []any{alSym("-"), alSym("ne"), 1}},
										[]any{alSym("!="), alSym("cm"), []any{alSym("-"), alSym("nc"), 1}},
										[]any{
											alSym("!="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i32"),
													[]any{
														alSym("i64->ptr"),
														[]any{
															alSym("+"),
															alSym("sq"),
															[]any{
																alSym("zext"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 52},
															},
														},
													},
													0,
												},
											},
											alSym("ne"),
										},
										[]any{
											alSym("!="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i32"),
													[]any{
														alSym("i64->ptr"),
														[]any{
															alSym("+"),
															alSym("cq"),
															[]any{
																alSym("zext"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 92},
															},
														},
													},
													0,
												},
											},
											alSym("nc"),
										},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_acr_uring_dispose", alSym("r")},
										[]any{alSym("ret"), 0},
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("r")},
									56,
									[]any{
										alSym("+"),
										alSym("sq"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 40},
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("r")},
									64,
									[]any{
										alSym("+"),
										alSym("sq"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 44},
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("r")},
									168,
									[]any{
										alSym("+"),
										alSym("sq"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 56},
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("r")},
									72,
									[]any{alSym("+"), alSym("sq"), alSym("arr")},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 80, alSym("sm")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 88, alSym("ne")},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("r")},
									96,
									[]any{
										alSym("+"),
										alSym("cq"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 80},
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("r")},
									104,
									[]any{
										alSym("+"),
										alSym("cq"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 84},
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("r")},
									112,
									[]any{alSym("+"), alSym("cq"), alSym("cqe")},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 120, alSym("cm")},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("r")},
									136,
									[]any{
										alSym("+"),
										alSym("cq"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 96},
										},
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("r")},
								128,
								alSym("test_gen"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("r")},
								160,
								alSym("test_fail"),
							},
							[]any{alSym("ret"), alSym("r")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_init_shards",
			[]any{[]any{alSym("shards"), alSym("i64")}, []any{alSym("ns"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("i"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("ns")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ring"), alSym("i64"), []any{alSym("call"), "rt_acr_uring_open", 0, 0}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("ring"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("while"),
									[]any{alSym(">"), alSym("i"), 0},
									[]any{alSym("set!"), alSym("i"), []any{alSym("-"), alSym("i"), 1}},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("sb"),
												alSym("i64"),
												[]any{alSym("+"), alSym("shards"), []any{alSym("shl"), alSym("i"), 7}},
											},
										},
										[]any{
											alSym("call-void"),
											"rt_acr_uring_dispose",
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 40},
										},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 40, 0},
									},
								},
								[]any{alSym("ret")},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("shards"), []any{alSym("shl"), alSym("i"), 7}}},
							40,
							alSym("ring"),
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_queue_locked",
			[]any{[]any{alSym("sb"), alSym("i64")}, []any{alSym("w"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("last"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 56},
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 96, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 56, alSym("w")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("last"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 48, alSym("w")},
						[]any{alSym("call-void"), "rt_acr_uring_kick", alSym("sb")},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("last")}, 96, alSym("w")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_enable_locked",
			[]any{[]any{alSym("r"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 232},
					0,
				},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("rc"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_sys_io_uring_register",
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 0},
							12,
							0,
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("rc"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216, 1},
						[]any{alSym("ret"), 0},
					},
				},
			},
			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 232, 1},
			[]any{alSym("ret"), 1},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_probe_mode",
			[]any{[]any{alSym("mode"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("apple"), []any{alSym("ret"), 0}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("r"), alSym("i64"), []any{alSym("call"), "rt_acr_uring_open", 1, alSym("mode")}},
							[]any{alSym("ok"), alSym("i64"), 0},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("r"), 0}, []any{alSym("ret"), 0}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("ev"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("call"), "rt_acr_uring_enable_locked", alSym("r")}, 0},
										[]any{alSym("call"), "rt_acr_sys_eventfd2", 1, 526336},
										-1,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("ev"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
										[]any{alSym("arg"), alSym("ptr"), []any{alSym("alloca"), 24}},
									},
									[]any{alSym("call-void"), "rt_acr_uring_sqe", alSym("r"), 0, 6, alSym("ev"), 4294967297, 1},
									[]any{
										alSym("store-rel"),
										alSym("i32"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 64},
										},
										0,
										[]any{alSym("trunc"), alSym("i32"), 1},
									},
									[]any{alSym("store"), alSym("i64"), alSym("ts"), 0, 0},
									[]any{alSym("store"), alSym("i64"), alSym("ts"), 8, 100000000},
									[]any{alSym("store"), alSym("i64"), alSym("arg"), 0, 0},
									[]any{alSym("store"), alSym("i64"), alSym("arg"), 8, 0},
									[]any{alSym("store"), alSym("i64"), alSym("arg"), 16, []any{alSym("ptr->i64"), alSym("ts")}},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{
												alSym(">="),
												[]any{
													alSym("call"),
													"rt_acr_sys_io_uring_enter",
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 0},
													1,
													1,
													9,
													[]any{alSym("ptr->i64"), alSym("arg")},
													24,
												},
												0,
											},
											[]any{
												alSym("!="),
												[]any{
													alSym("load-acq"),
													alSym("i32"),
													[]any{
														alSym("i64->ptr"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 104},
													},
													0,
												},
												[]any{alSym("trunc"), alSym("i32"), 0},
											},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("c"),
													alSym("ptr"),
													[]any{
														alSym("i64->ptr"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 112},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("c"), 0}, 1},
													[]any{
														alSym("!="),
														[]any{
															alSym("and"),
															[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("c"), 12}},
															2,
														},
														0,
													},
												},
												[]any{alSym("set!"), alSym("ok"), 1},
											},
										},
									},
								},
							},
							[]any{alSym("call-void"), "rt_acr_uring_dispose", alSym("r")},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("ev"), 0},
								[]any{alSym("sys-void"), alSym("close"), alSym("ev")},
							},
						},
						[]any{alSym("ret"), alSym("ok")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_choose_mode",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{
						alSym("!="),
						[]any{
							alSym("call"),
							"rt_acr_parse_env_u64",
							[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_uring_defer"}},
							25,
							1,
							0,
							1,
						},
						0,
					},
					[]any{alSym("!="), []any{alSym("call"), "rt_acr_uring_probe_mode", 12800}, 0},
				},
				[]any{alSym("ret"), 12801},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("call"), "rt_acr_uring_probe_mode", 768}, 0},
				[]any{alSym("ret"), 769},
			},
			[]any{alSym("ret"), []any{alSym("call"), "rt_acr_uring_probe_mode", 0}},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_probe_multi",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("ret"),
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("call"), "rt_acr_uring_choose_mode"}, 0},
					1,
					0,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_put_locked",
			[]any{
				[]any{alSym("r"), alSym("i64")},
				[]any{alSym("op"), alSym("i64")},
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("arg"), alSym("i64")},
				[]any{alSym("id"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216},
					0,
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{
						alSym(">="),
						[]any{alSym("call"), "rt_acr_uring_pending", alSym("r")},
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 88},
					},
					[]any{alSym("=="), []any{alSym("call"), "rt_acr_uring_flush_locked", alSym("r")}, 0},
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("st"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 64},
						},
					},
					[]any{
						alSym("tail"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 0}},
					},
				},
				[]any{
					alSym("call-void"),
					"rt_acr_uring_sqe",
					alSym("r"),
					alSym("tail"),
					alSym("op"),
					alSym("fd"),
					alSym("arg"),
					alSym("id"),
				},
				[]any{
					alSym("store-rel"),
					alSym("i32"),
					alSym("st"),
					0,
					[]any{alSym("trunc"), alSym("i32"), []any{alSym("+"), alSym("tail"), 1}},
				},
				[]any{alSym("ret"), []any{alSym("+"), alSym("tail"), 1}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_pending",
			[]any{[]any{alSym("r"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("ret"),
				[]any{
					alSym("and"),
					[]any{
						alSym("-"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i32"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 64},
								},
								0,
							},
						},
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i32"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 56},
								},
								0,
							},
						},
					},
					4294967295,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_enter",
			[]any{
				[]any{alSym("r"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("minc"), alSym("i64")},
				[]any{alSym("flags"), alSym("i64")},
				[]any{alSym("arg"), alSym("i64")},
				[]any{alSym("len"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("rc"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_sys_io_uring_enter",
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 0},
							alSym("n"),
							alSym("minc"),
							alSym("flags"),
							alSym("arg"),
							alSym("len"),
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("rc"), -17},
					[]any{
						alSym("xadd"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_uring_eexist"}},
						0,
						1,
					},
				},
				[]any{alSym("ret"), alSym("rc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_flush_locked",
			[]any{[]any{alSym("r"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_acr_uring_pending", alSym("r")}}},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("n"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{alSym("call"), "rt_acr_uring_enter", alSym("r"), alSym("n"), 0, 1, 0, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("<"), alSym("rc"), 0}, []any{alSym("!="), alSym("rc"), -4}},
							[]any{
								alSym("progn"),
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216, 1},
								[]any{alSym("ret"), 0},
							},
						},
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("call"), "rt_acr_uring_pending", alSym("r")}},
				},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_clear_queue",
			[]any{[]any{alSym("r"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("first"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("r"), 384}},
					},
					[]any{alSym("b"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("first"), 0}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("b"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("next"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("b")}, 0},
							},
						},
						[]any{alSym("sys-void"), alSym("munmap"), alSym("b"), 4096},
						[]any{alSym("set!"), alSym("b"), alSym("next")},
					},
				},
				[]any{alSym("store"), alSym("i64"), alSym("first"), 0, 0},
				[]any{alSym("store-rel"), alSym("i64"), alSym("first"), 8, 0},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("r")},
					224,
					[]any{alSym("+"), alSym("r"), 384},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_enqueue_locked",
			[]any{
				[]any{alSym("r"), alSym("i64")},
				[]any{alSym("id"), alSym("i64")},
				[]any{alSym("out"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216},
					0,
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("b"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 224},
					},
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("b")}, 8},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						alSym("n"),
						[]any{alSym("if"), []any{alSym("=="), alSym("b"), []any{alSym("+"), alSym("r"), 384}}, 231, 255},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("next"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 4096, 3, 34, -1, 0}}},
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("next"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216, 1},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("b")}, 0, alSym("next")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 224, alSym("next")},
						[]any{alSym("set!"), alSym("b"), alSym("next")},
						[]any{alSym("set!"), alSym("n"), 0},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("entry"),
							alSym("ptr"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), []any{alSym("+"), alSym("b"), 16}, []any{alSym("shl"), alSym("n"), 4}},
							},
						},
					},
					[]any{alSym("store"), alSym("i64"), alSym("entry"), 0, alSym("id")},
					[]any{alSym("store"), alSym("i64"), alSym("entry"), 8, alSym("out")},
				},
				[]any{
					alSym("store-rel"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("b")},
					8,
					[]any{alSym("+"), alSym("n"), 1},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("id"), 0},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("r")},
						256,
						[]any{
							alSym("+"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 256},
							1,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("id"), 0},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("r")},
						288,
						[]any{
							alSym("+"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 288},
							1,
						},
					},
				},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_submit_locked",
			[]any{[]any{alSym("sb"), alSym("i64")}, []any{alSym("r"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("b"), alSym("i64"), []any{alSym("+"), alSym("r"), 384}},
					[]any{
						alSym("owner"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 64},
					},
					[]any{
						alSym("tk"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 288},
					},
					[]any{
						alSym("tbl"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_fdst"}},
							0,
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("b"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("i"), alSym("i64"), 0},
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("b")}, 8},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("entry"),
										alSym("ptr"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), []any{alSym("+"), alSym("b"), 16}, []any{alSym("shl"), alSym("i"), 4}},
										},
									},
									[]any{alSym("id"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("entry"), 0}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("id"), 0},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{
												alSym("call"),
												"rt_acr_uring_put_locked",
												alSym("r"),
												14,
												-1,
												[]any{alSym("xor"), alSym("id"), -1},
												alSym("id"),
											},
											0,
										},
										[]any{alSym("ret"), 0},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("fd"), alSym("i64"), []any{alSym("-"), []any{alSym("and"), alSym("id"), 131071}, 1}},
											[]any{
												alSym("sp"),
												alSym("i64"),
												[]any{alSym("+"), alSym("tbl"), []any{alSym("shl"), alSym("fd"), 6}},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{
													alSym("=="),
													[]any{
														alSym("and"),
														[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 16},
														255,
													},
													alSym("owner"),
												},
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 24},
													alSym("id"),
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("arg"),
														alSym("i64"),
														[]any{
															alSym("or"),
															[]any{
																alSym("shl"),
																[]any{alSym("or"), 8219, []any{alSym("load"), alSym("i64"), alSym("entry"), 8}},
																32,
															},
															1,
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("=="),
														[]any{
															alSym("call"),
															"rt_acr_uring_put_locked",
															alSym("r"),
															6,
															alSym("fd"),
															alSym("arg"),
															alSym("id"),
														},
														0,
													},
													[]any{alSym("ret"), 0},
												},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 48, 1},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("r")},
													264,
													[]any{
														alSym("+"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 264},
														1,
													},
												},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("b"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("b")}, 0},
					},
				},
				[]any{alSym("call-void"), "rt_acr_uring_clear_queue", alSym("r")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("call"), "rt_acr_uring_flush_locked", alSym("r")}, 0},
					[]any{alSym("ret"), 0},
				},
				[]any{alSym("tailcall"), "rt_acr_uring_drain_locked", alSym("r"), alSym("tk")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_local_p",
			[]any{[]any{alSym("sb"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("cw"),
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
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("cw"), 0},
							[]any{
								alSym("=="),
								[]any{
									alSym("+"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cw")}, 72},
									1,
								},
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 64},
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
			"rt_acr_uring_kick",
			[]any{[]any{alSym("sb"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("one"), alSym("ptr"), []any{alSym("alloca"), 8}},
					[]any{
						alSym("fd"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 16},
					},
				},
				[]any{alSym("store"), alSym("i64"), alSym("one"), 0, 1},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("rc"),
							alSym("i64"),
							[]any{alSym("sys"), alSym("write"), alSym("fd"), []any{alSym("ptr->i64"), alSym("one")}, 8},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), alSym("rc"), -4},
						[]any{
							alSym("set!"),
							alSym("rc"),
							[]any{alSym("sys"), alSym("write"), alSym("fd"), []any{alSym("ptr->i64"), alSym("one")}, 8},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_evfd_drain",
			[]any{[]any{alSym("sb"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("buf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
					[]any{
						alSym("fd"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 16},
					},
					[]any{
						alSym("rc"),
						alSym("i64"),
						[]any{alSym("sys"), alSym("read"), alSym("fd"), alSym("buf"), 8},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), alSym("rc"), -4},
					[]any{
						alSym("set!"),
						alSym("rc"),
						[]any{alSym("sys"), alSym("read"), alSym("fd"), alSym("buf"), 8},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_unwatch_locked",
			[]any{[]any{alSym("r"), alSym("i64")}, []any{alSym("sp"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("p"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 32},
					},
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 40},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("p"), 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 40, alSym("n")},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 184, alSym("n")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("n"), 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n")}, 32, alSym("p")},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 24, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 48, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 56, 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_cancel_token_locked",
			[]any{[]any{alSym("r"), alSym("i64")}, []any{alSym("id"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("tailcall"),
				"rt_acr_uring_enqueue_locked",
				alSym("r"),
				[]any{alSym("xor"), alSym("id"), -1},
				0,
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_forget_locked",
			[]any{[]any{alSym("sb"), alSym("i64")}, []any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("owner"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 64},
					},
					[]any{
						alSym("r"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("owner"), 0},
							0,
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 48},
						},
					},
					[]any{alSym("sp"), alSym("i64"), []any{alSym("call"), "rt_acr_reactor_fdst_ptr", alSym("fd")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("r"), 0}, []any{alSym("=="), alSym("sp"), 0}},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("id"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 24},
						},
						[]any{
							alSym("armed"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 48},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("id"), 0},
						[]any{
							alSym("ret"),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216},
						},
					},
					[]any{alSym("call-void"), "rt_acr_uring_unwatch_locked", alSym("r"), alSym("sp")},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("r")},
						208,
						[]any{
							alSym("+"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 208},
							1,
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("armed"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("call"), "rt_acr_uring_cancel_token_locked", alSym("r"), alSym("id")},
									0,
								},
								[]any{alSym("ret"), 1},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("call"), "rt_acr_uring_local_p", alSym("sb")}, 0},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("call"), "rt_acr_uring_submit_locked", alSym("sb"), alSym("r")},
										0,
									},
									[]any{alSym("ret"), 1},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("r")},
										248,
										[]any{
											alSym("+"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 248},
											1,
										},
									},
									[]any{alSym("call-void"), "rt_acr_uring_kick", alSym("sb")},
								},
							},
						},
					},
					[]any{
						alSym("ret"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_watch_locked",
			[]any{
				[]any{alSym("r"), alSym("i64")},
				[]any{alSym("sp"), alSym("i64")},
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("out"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("old_id"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 24},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("old_id"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								alSym("out"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 56},
							},
							[]any{alSym("ret"), 1},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{
									alSym("!="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 48},
									0,
								},
								[]any{
									alSym("=="),
									[]any{alSym("call"), "rt_acr_uring_cancel_token_locked", alSym("r"), alSym("old_id")},
									0,
								},
							},
							[]any{alSym("ret"), 0},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("gen"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 128},
							1,
						},
					},
					[]any{
						alSym("id"),
						alSym("i64"),
						[]any{alSym("or"), []any{alSym("shl"), alSym("gen"), 17}, []any{alSym("+"), alSym("fd"), 1}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("gen"), 70368744177664},
					[]any{
						alSym("progn"),
						[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216, 1},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{alSym("call"), "rt_acr_uring_enqueue_locked", alSym("r"), alSym("id"), alSym("out")},
						0,
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("st"),
							alSym("i64"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 24},
							0,
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("old"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 184},
								},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 32, 0},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 40, alSym("old")},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("old"), 0},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("old")}, 32, alSym("sp")},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 184, alSym("sp")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), alSym("st"), 64}, 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store-rel"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("sp")},
								4,
								[]any{
									alSym("trunc"),
									alSym("i32"),
									[]any{
										alSym("and"),
										[]any{
											alSym("+"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("sp")}, 4},
											},
											1,
										},
										2147483647,
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("sp")},
								0,
								[]any{alSym("trunc"), alSym("i32"), []any{alSym("or"), alSym("st"), 64}},
							},
						},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 24, alSym("id")},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 48, 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 56, alSym("out")},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 128, alSym("gen")},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("r")},
					192,
					[]any{
						alSym("+"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 192},
						1,
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("inject"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 160},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("inject"), 0},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("r")},
							160,
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("inject"), 1},
								-1,
								[]any{alSym("-"), alSym("inject"), 1},
							},
						},
					},
				},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_refresh_locked",
			[]any{
				[]any{alSym("r"), alSym("i64")},
				[]any{alSym("sp"), alSym("i64")},
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("more"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("w"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 8},
					},
					[]any{alSym("active"), alSym("i64"), 0},
					[]any{alSym("out"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("w"), 0},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 112},
							2,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("active"), 1},
							[]any{
								alSym("set!"),
								alSym("out"),
								[]any{
									alSym("and"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 24},
									4,
								},
							},
							[]any{alSym("if"), []any{alSym("!="), alSym("out"), 0}, []any{alSym("break")}},
						},
					},
					[]any{
						alSym("set!"),
						alSym("w"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 120},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("more"), 0},
					[]any{alSym("call-void"), "rt_acr_uring_unwatch_locked", alSym("r"), alSym("sp")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("!="), alSym("more"), 0}, []any{alSym("!="), alSym("active"), 0}},
					[]any{
						alSym("call"),
						"rt_acr_uring_watch_locked",
						alSym("r"),
						alSym("sp"),
						alSym("fd"),
						alSym("out"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_writer_left_locked",
			[]any{[]any{alSym("sb"), alSym("i64")}, []any{alSym("w"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{
						alSym("=="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 112},
						2,
					},
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 24},
							4,
						},
						0,
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("r"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 48},
						},
						[]any{
							alSym("fd"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 16},
						},
						[]any{alSym("sp"), alSym("i64"), []any{alSym("call"), "rt_acr_reactor_fdst_ptr", alSym("fd")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("r"), 0},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 56},
								0,
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("call-void"),
								"rt_acr_uring_refresh_locked",
								alSym("r"),
								alSym("sp"),
								alSym("fd"),
								2,
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("call"), "rt_acr_uring_local_p", alSym("sb")}, 0},
								[]any{alSym("call-void"), "rt_acr_uring_kick", alSym("sb")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_migrate_locked",
			[]any{
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("r"), alSym("i64")},
				[]any{alSym("wake0"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wake"), alSym("i64"), alSym("wake0")},
					[]any{alSym("whd"), alSym("i64"), []any{alSym("+"), alSym("sb"), 24}},
					[]any{
						alSym("sp"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 184},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("sp"), 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 24, 0},
					[]any{
						alSym("store"),
						alSym("i32"),
						[]any{alSym("i64->ptr"), alSym("sp")},
						0,
						[]any{
							alSym("trunc"),
							alSym("i32"),
							[]any{
								alSym("and"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
								},
								-224,
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("sp"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 40},
					},
				},
				[]any{alSym("call-void"), "rt_acr_uring_dispose", alSym("r")},
				[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 48, 0},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("w"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("whd")}, 0},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("w"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 112},
									2,
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_acr_reactor_unlink_locked", alSym("whd"), alSym("w")},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 112, 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("rc"),
												alSym("i64"),
												[]any{alSym("call"), "rt_acr_reactor_epoll_link_locked", alSym("sb"), alSym("w"), 1},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("rc"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48, alSym("rc")},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0, alSym("wake")},
												[]any{alSym("set!"), alSym("wake"), alSym("w")},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("!="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 32},
													0,
												},
												[]any{alSym("call"), "rt_acr_reactor_heap_push", alSym("sb"), alSym("w")},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("w"), alSym("n")},
						},
					},
				},
				[]any{
					alSym("store-rel"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("sb")},
					40,
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 104},
							0,
						},
						0,
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 96},
							},
							0,
						},
					},
				},
				[]any{alSym("ret"), alSym("wake")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_harvest_locked",
			[]any{
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("r"), alSym("i64")},
				[]any{alSym("wake0"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("ch"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 96},
					},
					[]any{
						alSym("h"),
						alSym("i64"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("ch")}, 0},
						},
					},
					[]any{
						alSym("end"),
						alSym("i64"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i32"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 104},
								},
								0,
							},
						},
					},
					[]any{
						alSym("cq"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 112},
					},
					[]any{
						alSym("cm"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 120},
					},
					[]any{alSym("whd"), alSym("i64"), []any{alSym("+"), alSym("sb"), 24}},
					[]any{
						alSym("owner"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 64},
					},
					[]any{
						alSym("tbl"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_fdst"}},
							0,
						},
					},
					[]any{alSym("more_count"), alSym("i64"), 0},
					[]any{alSym("wake"), alSym("i64"), alSym("wake0")},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("h"), alSym("end")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("p"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										alSym("cq"),
										[]any{alSym("shl"), []any{alSym("and"), alSym("h"), alSym("cm")}, 4},
									},
								},
							},
							[]any{alSym("id"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 0}},
							[]any{
								alSym("rev"),
								alSym("i64"),
								[]any{alSym("sext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), 8}},
							},
							[]any{
								alSym("more"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), 12}},
									2,
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("h"),
							[]any{alSym("and"), []any{alSym("+"), alSym("h"), 1}, 4294967295},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("id"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 176, 2},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("rev"), 0},
									[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216, 1},
								},
								[]any{alSym("continue")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("id"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("r")},
									256,
									[]any{
										alSym("-"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 256},
										1,
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("rev"), -114},
									[]any{
										alSym("call"),
										"rt_acr_uring_cancel_token_locked",
										alSym("r"),
										[]any{alSym("xor"), alSym("id"), -1},
									},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym("<"), alSym("rev"), 0}, []any{alSym("!="), alSym("rev"), -2}},
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216, 1},
									},
								},
								[]any{alSym("continue")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("more"), 0},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("r")},
								264,
								[]any{
									alSym("-"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 264},
									1,
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("fd"), alSym("i64"), []any{alSym("-"), []any{alSym("and"), alSym("id"), 131071}, 1}},
								[]any{
									alSym("sp"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("fd"), 65536},
										[]any{alSym("+"), alSym("tbl"), []any{alSym("shl"), alSym("fd"), 6}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("sp"), 0},
									[]any{
										alSym("!="),
										[]any{
											alSym("and"),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 16},
											255,
										},
										alSym("owner"),
									},
									[]any{
										alSym("!="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 24},
										alSym("id"),
									},
								},
								[]any{alSym("continue")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("rev"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216, 1},
									[]any{alSym("break")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("more"), 0},
								[]any{alSym("set!"), alSym("more_count"), []any{alSym("+"), alSym("more_count"), 1}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("w"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 8},
									},
									[]any{alSym("taken"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("!="), alSym("w"), 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("n"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 120},
											},
											[]any{
												alSym("em"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 24},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 112},
												2,
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("!="), []any{alSym("and"), alSym("em"), alSym("rev")}, 0},
													[]any{alSym("!="), []any{alSym("and"), alSym("rev"), 24}, 0},
													[]any{
														alSym("and"),
														[]any{alSym("!="), []any{alSym("and"), alSym("em"), 1}, 0},
														[]any{alSym("!="), []any{alSym("and"), alSym("rev"), 8192}, 0},
													},
												},
												[]any{
													alSym("progn"),
													[]any{alSym("set!"), alSym("taken"), []any{alSym("or"), alSym("taken"), alSym("em")}},
													[]any{alSym("call-void"), "rt_acr_reactor_unlink_locked", alSym("whd"), alSym("w")},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48, alSym("rev")},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0, alSym("wake")},
													[]any{alSym("set!"), alSym("wake"), alSym("w")},
												},
											},
										},
										[]any{alSym("set!"), alSym("w"), alSym("n")},
									},
								},
								[]any{
									alSym("call-void"),
									"rt_acr_reactor_cache_edge_locked",
									alSym("sp"),
									[]any{alSym("and"), alSym("rev"), -5},
									alSym("taken"),
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("=="), alSym("more"), 0},
										[]any{
											alSym("!="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 56},
											0,
										},
									},
									[]any{
										alSym("call-void"),
										"rt_acr_uring_refresh_locked",
										alSym("r"),
										alSym("sp"),
										alSym("fd"),
										alSym("more"),
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("more_count"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("r")},
							200,
							[]any{
								alSym("+"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 200},
								alSym("more_count"),
							},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 272, 1},
					},
				},
				[]any{
					alSym("store-rel"),
					alSym("i32"),
					[]any{alSym("i64->ptr"), alSym("ch")},
					0,
					[]any{alSym("trunc"), alSym("i32"), alSym("h")},
				},
				[]any{alSym("ret"), alSym("wake")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_retire",
			[]any{[]any{alSym("sb"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("held"), alSym("i64"), 0}, []any{alSym("wake"), alSym("i64"), 0}},
				[]any{alSym("call-void"), "rt_acr_uring_kick", alSym("sb")},
				[]any{
					alSym("while"),
					[]any{alSym("=="), alSym("held"), 0},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 48},
							0,
						},
						[]any{alSym("ret")},
					},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("_old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
						[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 88, 0, 1},
						[]any{
							alSym("if"),
							alSym("ok"),
							[]any{alSym("set!"), alSym("held"), 1},
							[]any{alSym("spin-hint")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("sb")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("r"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 48},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("r"), 0},
							[]any{
								alSym("!="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216},
								0,
							},
						},
						[]any{
							alSym("set!"),
							alSym("wake"),
							[]any{alSym("call"), "rt_acr_uring_migrate_locked", alSym("sb"), alSym("r"), 0},
						},
					},
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
				[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 88, 0},
				[]any{alSym("call-void"), "rt_acr_reactor_wake_list", alSym("wake")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_bridge_locked",
			[]any{
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("r"), alSym("i64")},
				[]any{alSym("wake0"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("bridge"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 176},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("bridge"), 1}, []any{alSym("ret"), alSym("wake0")}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("epfd"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 8},
						},
						[]any{alSym("buf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 1024}}},
						[]any{alSym("wake"), alSym("i64"), alSym("wake0")},
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("bridge"), 0},
								0,
								[]any{alSym("call"), "rt_acr_sys_epoll_pwait", alSym("epfd"), alSym("buf"), 64, 0, 0, 8},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 0},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("ready"), alSym("i64")}, []any{alSym("info"), alSym("i64")}},
							[]any{
								alSym("call"),
								"rt_acr_reactor_dispatch_locked",
								alSym("sb"),
								alSym("buf"),
								alSym("n"),
								alSym("wake"),
							},
							[]any{alSym("set!"), alSym("wake"), alSym("ready")},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("info"), 1}, 0},
								[]any{alSym("call-void"), "rt_acr_reactor_evfd_drain", alSym("sb")},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_acr_uring_put_locked",
								alSym("r"),
								6,
								alSym("epfd"),
								[]any{alSym("shl"), 1, 32},
								0,
							},
							0,
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 176, 1},
					},
					[]any{alSym("ret"), alSym("wake")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_cq_ready",
			[]any{[]any{alSym("r"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("ret"),
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i32"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 96},
							},
							0,
						},
						[]any{
							alSym("load-acq"),
							alSym("i32"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 104},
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
			alSym("routine"),
			"rt_acr_uring_needs_enter",
			[]any{[]any{alSym("r"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("ret"),
				[]any{
					alSym("and"),
					[]any{
						alSym("zext"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i32"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 168},
							},
							0,
						},
					},
					6,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_wait",
			[]any{[]any{alSym("r"), alSym("i64")}, []any{alSym("ns"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("rc"), alSym("i64"), 0}},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("ns"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
							[]any{alSym("arg"), alSym("ptr"), []any{alSym("alloca"), 24}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("ts"),
							0,
							[]any{alSym("sdiv"), alSym("ns"), 1000000000},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("ts"),
							8,
							[]any{alSym("urem"), alSym("ns"), 1000000000},
						},
						[]any{alSym("store"), alSym("i64"), alSym("arg"), 0, 0},
						[]any{alSym("store"), alSym("i64"), alSym("arg"), 8, 0},
						[]any{alSym("store"), alSym("i64"), alSym("arg"), 16, []any{alSym("ptr->i64"), alSym("ts")}},
						[]any{
							alSym("set!"),
							alSym("rc"),
							[]any{
								alSym("call"),
								"rt_acr_uring_enter",
								alSym("r"),
								0,
								1,
								9,
								[]any{alSym("ptr->i64"), alSym("arg")},
								24,
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("rc"),
						[]any{
							alSym("call"),
							"rt_acr_uring_enter",
							alSym("r"),
							0,
							[]any{alSym("if"), []any{alSym("=="), alSym("ns"), 0}, 0, 1},
							1,
							0,
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("<"), alSym("rc"), 0},
						[]any{alSym("!="), alSym("rc"), -4},
						[]any{alSym("!="), alSym("rc"), -62},
						[]any{alSym("!="), alSym("rc"), -11},
						[]any{alSym("!="), alSym("rc"), -16},
					},
					[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216, 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_spin",
			[]any{[]any{alSym("r"), alSym("i64")}, []any{alSym("ns"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{
						alSym("=="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 272},
						0,
					},
					[]any{alSym("and"), []any{alSym(">="), alSym("ns"), 0}, []any{alSym("<"), alSym("ns"), 50000}},
				},
				[]any{alSym("ret")},
			},
			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 272, 0},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("i"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("<"), alSym("i"), 32},
						[]any{alSym("=="), []any{alSym("call"), "rt_acr_uring_cq_ready", alSym("r")}, 0},
						[]any{alSym("=="), []any{alSym("call"), "rt_acr_uring_needs_enter", alSym("r")}, 0},
					},
					[]any{alSym("spin-hint")},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_peer_locked",
			[]any{[]any{alSym("sb"), alSym("i64")}, []any{alSym("r"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wake"), alSym("i64"), 0},
					[]any{
						alSym("raw"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 176},
								1,
							},
							0,
							1,
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("whd"), alSym("i64"), []any{alSym("+"), alSym("sb"), 24}},
						[]any{
							alSym("cursor"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 280},
						},
						[]any{
							alSym("w"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("cursor"), 0},
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("whd")}, 0},
								alSym("cursor"),
							},
						},
						[]any{alSym("pfds"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 512}}},
						[]any{alSym("waiters"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 512}}},
						[]any{alSym("ts"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
						[]any{alSym("n"), alSym("i64"), 0},
						[]any{alSym("visited"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("and"), []any{alSym("!="), alSym("w"), 0}, []any{alSym("<"), alSym("visited"), 64}},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 112},
								2,
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("off"), alSym("i64"), []any{alSym("shl"), alSym("n"), 3}},
									[]any{
										alSym("em"),
										alSym("i64"),
										[]any{
											alSym("and"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 24},
											65535,
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("waiters")},
									alSym("off"),
									alSym("w"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("pfds")},
									alSym("off"),
									[]any{
										alSym("or"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 16},
										[]any{
											alSym("shl"),
											[]any{
												alSym("or"),
												alSym("em"),
												[]any{alSym("if"), []any{alSym("!="), []any{alSym("and"), alSym("em"), 1}, 0}, 8192, 0},
											},
											32,
										},
									},
								},
								[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
							},
							[]any{alSym("set!"), alSym("raw"), 1},
						},
						[]any{
							alSym("set!"),
							alSym("w"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0},
						},
						[]any{alSym("set!"), alSym("visited"), []any{alSym("+"), alSym("visited"), 1}},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 280, alSym("w")},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts")}, 0, 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts")}, 8, 0},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("n"), 0},
							[]any{
								alSym(">"),
								[]any{alSym("sys"), alSym("ppoll"), alSym("pfds"), alSym("n"), alSym("ts"), 0, 8},
								0,
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("i"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("n")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rev"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i16"),
													[]any{alSym("i64->ptr"), alSym("pfds")},
													[]any{alSym("+"), []any{alSym("shl"), alSym("i"), 3}, 6},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("rev"), 0},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("ready"),
													alSym("i64"),
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("waiters")},
														[]any{alSym("shl"), alSym("i"), 3},
													},
												},
											},
											[]any{alSym("call-void"), "rt_acr_reactor_unlink_locked", alSym("whd"), alSym("ready")},
											[]any{alSym("call-void"), "rt_acr_uring_writer_left_locked", alSym("sb"), alSym("ready")},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("ready")},
												48,
												[]any{
													alSym("if"),
													[]any{alSym("!="), []any{alSym("and"), alSym("rev"), 32}, 0},
													-9,
													alSym("rev"),
												},
											},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ready")}, 0, alSym("wake")},
											[]any{alSym("set!"), alSym("wake"), alSym("ready")},
										},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("raw"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("buf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 1024}}},
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_acr_sys_epoll_pwait",
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 8},
									alSym("buf"),
									64,
									0,
									0,
									8,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("n"), 0},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("ready"), alSym("i64")}, []any{alSym("_info"), alSym("i64")}},
								[]any{
									alSym("call"),
									"rt_acr_reactor_dispatch_locked",
									alSym("sb"),
									alSym("buf"),
									alSym("n"),
									alSym("wake"),
								},
								[]any{alSym("set!"), alSym("wake"), alSym("ready")},
							},
						},
					},
				},
				[]any{alSym("ret"), alSym("wake")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_inline_poll",
			[]any{
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("r"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("own"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wake"), alSym("i64"), 0},
					[]any{alSym("may_wait"), alSym("i64"), alSym("ns")},
					[]any{alSym("pass"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("own"), 0},
						[]any{
							alSym("=="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 176},
							1,
						},
						[]any{
							alSym("=="),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 392},
							0,
						},
						[]any{
							alSym("=="),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 312},
							0,
						},
						[]any{
							alSym("=="),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216},
							0,
						},
						[]any{
							alSym("=="),
							[]any{
								alSym("load-acq"),
								alSym("i32"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 136},
								},
								0,
							},
							[]any{alSym("trunc"), alSym("i32"), 0},
						},
						[]any{alSym("=="), []any{alSym("call"), "rt_acr_uring_cq_ready", alSym("r")}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("ns"), 0},
							[]any{alSym("call-void"), "rt_acr_uring_spin", alSym("r"), alSym("ns")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("call"), "rt_acr_uring_cq_ready", alSym("r")}, 0},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("!="), alSym("ns"), 0},
									[]any{alSym("!="), []any{alSym("call"), "rt_acr_uring_needs_enter", alSym("r")}, 0},
								},
								[]any{alSym("call-void"), "rt_acr_uring_wait", alSym("r"), alSym("ns")},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), []any{alSym("call"), "rt_acr_uring_cq_ready", alSym("r")}, 0},
								[]any{
									alSym("=="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216},
									0,
								},
								[]any{
									alSym("=="),
									[]any{
										alSym("load-acq"),
										alSym("i32"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 136},
										},
										0,
									},
									[]any{alSym("trunc"), alSym("i32"), 0},
								},
							},
							[]any{alSym("ret"), 0},
						},
						[]any{alSym("set!"), alSym("may_wait"), 0},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("pass"), 2},
					[]any{alSym("call-void"), "rt_spin_lock", alSym("sb")},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("call"), "rt_acr_uring_cq_ready", alSym("r")}, 0},
						[]any{
							alSym("set!"),
							alSym("wake"),
							[]any{alSym("call"), "rt_acr_uring_harvest_locked", alSym("sb"), alSym("r"), alSym("wake")},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("own"), 0},
							[]any{alSym("=="), alSym("pass"), 0},
							[]any{
								alSym("=="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216},
								0,
							},
							[]any{
								alSym(">="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 160},
								0,
							},
							[]any{alSym("!="), []any{alSym("call"), "rt_acr_uring_enable_locked", alSym("r")}, 0},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("bridge"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 176},
								},
								[]any{
									alSym("queued"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 392},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("bridge"), 2},
								[]any{alSym("set!"), alSym("may_wait"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("bridge"), 1},
								[]any{
									alSym("set!"),
									alSym("wake"),
									[]any{alSym("call"), "rt_acr_uring_bridge_locked", alSym("sb"), alSym("r"), alSym("wake")},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("!="), alSym("queued"), 0},
									[]any{alSym("!="), alSym("bridge"), 1},
									[]any{
										alSym("!="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 312},
										0,
									},
								},
								[]any{alSym("call"), "rt_acr_uring_submit_locked", alSym("sb"), alSym("r")},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{
								alSym("!="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216},
								0,
							},
							[]any{
								alSym("<"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 160},
								0,
							},
							[]any{
								alSym("!="),
								[]any{
									alSym("load-acq"),
									alSym("i32"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 136},
									},
									0,
								},
								[]any{alSym("trunc"), alSym("i32"), 0},
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("wake"),
								[]any{alSym("call"), "rt_acr_uring_migrate_locked", alSym("sb"), alSym("r"), alSym("wake")},
							},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
							[]any{alSym("ret"), alSym("wake")},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("own"), 0},
							[]any{alSym("=="), alSym("wake"), 0},
							[]any{
								alSym(">"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 32},
								0,
							},
						},
						[]any{
							alSym("set!"),
							alSym("wake"),
							[]any{alSym("call"), "rt_acr_uring_peer_locked", alSym("sb"), alSym("r")},
						},
					},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("own"), 0},
							[]any{alSym("!="), alSym("pass"), 0},
							[]any{alSym("!="), alSym("wake"), 0},
						},
						[]any{alSym("ret"), alSym("wake")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("call"), "rt_acr_uring_cq_ready", alSym("r")}, 0},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("!="), alSym("may_wait"), 0},
								[]any{alSym("!="), []any{alSym("call"), "rt_acr_uring_needs_enter", alSym("r")}, 0},
							},
							[]any{alSym("call-void"), "rt_acr_uring_wait", alSym("r"), alSym("may_wait")},
							[]any{alSym("ret"), alSym("wake")},
						},
					},
					[]any{alSym("set!"), alSym("pass"), 1},
				},
				[]any{alSym("ret"), alSym("wake")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_cancel_locked",
			[]any{
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("res"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("id"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 104},
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48, alSym("res")},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("w")},
					104,
					[]any{alSym("xor"), alSym("id"), -1},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("id"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("r"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 40},
							},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72, 7},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("w")},
							0,
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 144},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 144, alSym("w")},
						[]any{alSym("call-void"), "rt_acr_uring_queue_locked", alSym("sb"), alSym("w")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_cancel_slot",
			[]any{[]any{alSym("r"), alSym("i64")}, []any{alSym("id"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("slot"), alSym("i64"), []any{alSym("+"), alSym("r"), 144}}},
				[]any{
					alSym("while"),
					[]any{
						alSym("!="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0},
						0,
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("w"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 104},
								alSym("id"),
							},
							[]any{alSym("ret"), alSym("slot")},
						},
						[]any{alSym("set!"), alSym("slot"), alSym("w")},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_cancel_done",
			[]any{
				[]any{alSym("slot"), alSym("i64")},
				[]any{alSym("clear"), alSym("i64")},
				[]any{alSym("wake"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("w"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0},
					},
					[]any{
						alSym("state"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72},
							[]any{alSym("xor"), alSym("clear"), -1},
						},
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72, alSym("state")},
				[]any{alSym("if"), []any{alSym("!="), alSym("state"), 0}, []any{alSym("ret"), alSym("wake")}},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("slot")},
					0,
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0, alSym("wake")},
				[]any{alSym("ret"), alSym("w")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_sqe",
			[]any{
				[]any{alSym("r"), alSym("i64")},
				[]any{alSym("tail"), alSym("i64")},
				[]any{alSym("op"), alSym("i64")},
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("arg"), alSym("i64")},
				[]any{alSym("id"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("slot"),
						alSym("i64"),
						[]any{
							alSym("and"),
							alSym("tail"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 80},
						},
					},
					[]any{
						alSym("p"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{
								alSym("+"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 24},
								[]any{alSym("shl"), alSym("slot"), 6},
							},
						},
					},
					[]any{
						alSym("arr"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{
								alSym("+"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 72},
								[]any{alSym("shl"), alSym("slot"), 2},
							},
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("p"),
					0,
					[]any{alSym("or"), alSym("op"), []any{alSym("shl"), alSym("fd"), 32}},
				},
				[]any{alSym("store"), alSym("i64"), alSym("p"), 8, 0},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("p"),
					16,
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("op"), 7}, []any{alSym("=="), alSym("op"), 14}},
						alSym("arg"),
						0,
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("p"),
					24,
					[]any{alSym("if"), []any{alSym("=="), alSym("op"), 6}, alSym("arg"), 0},
				},
				[]any{alSym("store"), alSym("i64"), alSym("p"), 32, alSym("id")},
				[]any{alSym("store"), alSym("i64"), alSym("p"), 40, 0},
				[]any{alSym("store"), alSym("i64"), alSym("p"), 48, 0},
				[]any{alSym("store"), alSym("i64"), alSym("p"), 56, 0},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("arr"),
					0,
					[]any{alSym("trunc"), alSym("i32"), alSym("slot")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_find_locked",
			[]any{[]any{alSym("whd"), alSym("i64")}, []any{alSym("id"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("fd"),
						alSym("i64"),
						[]any{alSym("-"), []any{alSym("and"), alSym("id"), 4294967295}, 1},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_acr_reactor_shard_ptr", alSym("fd")},
						[]any{alSym("-"), alSym("whd"), 24},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("c0"), alSym("i64")}, []any{alSym("noff"), alSym("i64")}},
					[]any{alSym("call"), "rt_acr_reactor_fd_iter", alSym("whd"), alSym("fd")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("w"), alSym("i64"), alSym("c0")}},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("w"), 0},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 104},
									alSym("id"),
								},
								[]any{alSym("ret"), alSym("w")},
							},
							[]any{
								alSym("set!"),
								alSym("w"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("noff")}},
									0,
								},
							},
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_token_locked",
			[]any{
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("r"), alSym("i64")},
				[]any{alSym("fd"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("gen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 128},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{alSym("set!"), alSym("gen"), []any{alSym("+"), alSym("gen"), 1}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("gen"), 2147483646},
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("gen"), 1},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 152, 1},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("token"),
								alSym("i64"),
								[]any{alSym("or"), []any{alSym("shl"), alSym("gen"), 32}, []any{alSym("+"), alSym("fd"), 1}},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 152},
									0,
								},
								[]any{
									alSym("and"),
									[]any{
										alSym("=="),
										[]any{
											alSym("call"),
											"rt_acr_uring_find_locked",
											[]any{alSym("+"), alSym("sb"), 24},
											alSym("token"),
										},
										0,
									},
									[]any{
										alSym("=="),
										[]any{
											alSym("call"),
											"rt_acr_uring_cancel_slot",
											alSym("r"),
											[]any{alSym("xor"), alSym("token"), -1},
										},
										0,
									},
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 128, alSym("gen")},
								[]any{alSym("ret"), alSym("token")},
							},
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_expire_locked",
			[]any{
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("now"), alSym("i64")},
				[]any{alSym("wake0"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("hint"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 64},
								0,
							},
							32,
							40,
						},
					},
					[]any{alSym("whd"), alSym("i64"), []any{alSym("+"), alSym("sb"), 24}},
					[]any{
						alSym("hp"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 96},
					},
					[]any{alSym("wake"), alSym("i64"), alSym("wake0")},
					[]any{alSym("cnt"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{
						alSym(">"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 104},
						0,
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym(">="), alSym("cnt"), 256},
							[]any{
								alSym(">"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hp")}, 0},
								alSym("now"),
							},
						},
						[]any{alSym("break")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("w"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hp")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{
									alSym("!="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 144},
									0,
								},
								[]any{alSym("<"), alSym("now"), 4611686018427387904},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("w")},
									32,
									[]any{
										alSym("+"),
										alSym("now"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 144},
									},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 144, 0},
								[]any{alSym("call-void"), "rt_acr_reactor_heap_remove", alSym("sb"), alSym("w")},
								[]any{alSym("call"), "rt_acr_reactor_heap_push", alSym("sb"), alSym("w")},
								[]any{
									alSym("set!"),
									alSym("hp"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 96},
								},
								[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
								[]any{alSym("continue")},
							},
						},
						[]any{alSym("call-void"), "rt_acr_reactor_unlink_locked", alSym("whd"), alSym("w")},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 112},
								2,
							},
							[]any{alSym("call-void"), "rt_acr_uring_writer_left_locked", alSym("sb"), alSym("w")},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 112},
								1,
							},
							[]any{alSym("call-void"), "rt_acr_uring_cancel_locked", alSym("sb"), alSym("w"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("fd"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 16},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 112},
											0,
										},
										[]any{alSym("=="), []any{alSym("call"), "rt_acr_reactor_fd_et_locked", alSym("fd")}, 0},
									},
									[]any{
										alSym("call-void"),
										"rt_acr_reactor_rearm_or_del_locked",
										alSym("whd"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 8},
										alSym("fd"),
									},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48, 0},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0, alSym("wake")},
								[]any{alSym("set!"), alSym("wake"), alSym("w")},
							},
						},
					},
					[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("next"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym(">"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 104},
									0,
								},
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hp")}, 0},
								0,
							},
						},
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sb"), alSym("hint")}},
						0,
						alSym("next"),
					},
					[]any{alSym("ret"), alSym("next"), alSym("wake")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_stage_locked",
			[]any{
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("r"), alSym("i64")},
				[]any{alSym("tail0"), alSym("i64")},
				[]any{alSym("arm"), alSym("i64")},
				[]any{alSym("wake0"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("tail"), alSym("i64"), alSym("tail0")},
					[]any{alSym("wake"), alSym("i64"), alSym("wake0")},
					[]any{
						alSym("left"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 88},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("arm"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("call-void"),
							"rt_acr_uring_sqe",
							alSym("r"),
							alSym("tail"),
							6,
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 8},
							[]any{alSym("shl"), 1, 32},
							0,
						},
						[]any{alSym("set!"), alSym("tail"), []any{alSym("+"), alSym("tail"), 1}},
						[]any{alSym("set!"), alSym("left"), []any{alSym("-"), alSym("left"), 1}},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("left"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("w"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 48},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("w"), 0}, []any{alSym("break")}},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 96},
								},
								[]any{
									alSym("id"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 104},
								},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 48, alSym("n")},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("n"), 0},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 56, 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("id"), 0},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("id"), -1},
									[]any{
										alSym("progn"),
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0, alSym("wake")},
										[]any{alSym("set!"), alSym("wake"), alSym("w")},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("slot"),
												alSym("i64"),
												[]any{alSym("call"), "rt_acr_uring_cancel_slot", alSym("r"), alSym("id")},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{
													alSym("and"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72},
													1,
												},
												0,
											},
											[]any{
												alSym("set!"),
												alSym("wake"),
												[]any{alSym("call"), "rt_acr_uring_cancel_done", alSym("slot"), 6, alSym("wake")},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("call-void"),
													"rt_acr_uring_sqe",
													alSym("r"),
													alSym("tail"),
													7,
													-1,
													[]any{alSym("xor"), alSym("id"), -1},
													alSym("id"),
												},
												[]any{alSym("set!"), alSym("tail"), []any{alSym("+"), alSym("tail"), 1}},
												[]any{alSym("set!"), alSym("left"), []any{alSym("-"), alSym("left"), 1}},
												[]any{
													alSym("set!"),
													alSym("wake"),
													[]any{alSym("call"), "rt_acr_uring_cancel_done", alSym("slot"), 4, alSym("wake")},
												},
											},
										},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("fd"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 16},
										},
										[]any{
											alSym("token"),
											alSym("i64"),
											[]any{alSym("call"), "rt_acr_uring_token_locked", alSym("sb"), alSym("r"), alSym("fd")},
										},
										[]any{
											alSym("inject"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 160},
										},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 104, alSym("token")},
									[]any{
										alSym("call-void"),
										"rt_acr_uring_sqe",
										alSym("r"),
										alSym("tail"),
										6,
										alSym("fd"),
										[]any{
											alSym("shl"),
											[]any{
												alSym("and"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 24},
												65535,
											},
											32,
										},
										alSym("token"),
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("inject"), 0},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("r")},
											160,
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("inject"), 1},
												-1,
												[]any{alSym("-"), alSym("inject"), 1},
											},
										},
									},
									[]any{alSym("set!"), alSym("tail"), []any{alSym("+"), alSym("tail"), 1}},
									[]any{alSym("set!"), alSym("left"), []any{alSym("-"), alSym("left"), 1}},
								},
							},
						},
					},
				},
				[]any{
					alSym("store-rel"),
					alSym("i32"),
					[]any{
						alSym("i64->ptr"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 64},
					},
					0,
					[]any{alSym("trunc"), alSym("i32"), alSym("tail")},
				},
				[]any{
					alSym("ret"),
					[]any{alSym("-"), alSym("tail"), alSym("tail0")},
					alSym("wake"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 48},
							0,
						},
						0,
						1,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_fail",
			[]any{[]any{alSym("sb"), alSym("i64")}, []any{alSym("r"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("whd"), alSym("i64"), []any{alSym("+"), alSym("sb"), 24}},
					[]any{alSym("wake"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("sb")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("w"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 48},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("w"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 96},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 104},
									-1,
								},
								[]any{
									alSym("progn"),
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0, alSym("wake")},
									[]any{alSym("set!"), alSym("wake"), alSym("w")},
								},
							},
							[]any{alSym("set!"), alSym("w"), alSym("n")},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("w"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 144},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("w"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0},
								},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0, alSym("wake")},
							[]any{alSym("set!"), alSym("wake"), alSym("w")},
							[]any{alSym("set!"), alSym("w"), alSym("n")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_acr_uring_dispose", alSym("r")},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 48, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 56, 0},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("w"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("whd")}, 0},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("w"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 112},
									0,
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_acr_reactor_unlink_locked", alSym("whd"), alSym("w")},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 112, 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("rc"),
												alSym("i64"),
												[]any{alSym("call"), "rt_acr_reactor_epoll_link_locked", alSym("sb"), alSym("w"), 1},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("rc"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48, alSym("rc")},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0, alSym("wake")},
												[]any{alSym("set!"), alSym("wake"), alSym("w")},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("!="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 32},
													0,
												},
												[]any{alSym("call"), "rt_acr_reactor_heap_push", alSym("sb"), alSym("w")},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("w"), alSym("n")},
						},
					},
				},
				[]any{
					alSym("store-rel"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("sb")},
					32,
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 104},
							0,
						},
						0,
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 96},
							},
							0,
						},
					},
				},
				[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 40, 0},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
				[]any{alSym("call-void"), "rt_acr_reactor_wake_list", alSym("wake")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_entry",
			[]any{[]any{alSym("sb"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("r"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 40},
					},
					[]any{
						alSym("fd"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 0},
					},
					[]any{
						alSym("epfd"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 8},
					},
					[]any{alSym("whd"), alSym("i64"), []any{alSym("+"), alSym("sb"), 24}},
					[]any{
						alSym("sh"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 56},
					},
					[]any{
						alSym("st"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 64},
					},
					[]any{
						alSym("ch"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 96},
					},
					[]any{
						alSym("ct"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 104},
					},
					[]any{
						alSym("cq"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 112},
					},
					[]any{
						alSym("cm"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 120},
					},
					[]any{
						alSym("overflow"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 136},
					},
					[]any{alSym("evbuf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 1024}}},
					[]any{alSym("arg"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 24}}},
					[]any{alSym("ts"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
					[]any{alSym("retry_ts"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
					[]any{alSym("arm"), alSym("i64"), 1},
					[]any{alSym("retries"), alSym("i64"), 0},
					[]any{alSym("failed"), alSym("i64"), 0},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("retry_ts")}, 0, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("retry_ts")}, 8, 1000000},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("arg")}, 0, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("arg")}, 8, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("arg")}, 16, alSym("ts")},
				[]any{
					alSym("while"),
					[]any{alSym("=="), alSym("failed"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("wake"), alSym("i64"), 0},
							[]any{alSym("submit"), alSym("i64"), 0},
							[]any{alSym("more"), alSym("i64"), 0},
							[]any{alSym("next"), alSym("i64"), 0},
						},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("sb")},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("load-acq"), alSym("i32"), []any{alSym("i64->ptr"), alSym("overflow")}, 0},
								[]any{alSym("trunc"), alSym("i32"), 0},
							},
							[]any{alSym("set!"), alSym("failed"), 1},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("h"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("ch")}, 0},
									},
								},
								[]any{
									alSym("t0"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load-acq"), alSym("i32"), []any{alSym("i64->ptr"), alSym("ct")}, 0},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("h"), alSym("t0")},
								[]any{alSym("set!"), alSym("retries"), 0},
							},
							[]any{
								alSym("while"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("failed"), 0},
									[]any{alSym("!="), alSym("h"), alSym("t0")},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("p"),
											alSym("ptr"),
											[]any{
												alSym("i64->ptr"),
												[]any{
													alSym("+"),
													alSym("cq"),
													[]any{alSym("shl"), []any{alSym("and"), alSym("h"), alSym("cm")}, 4},
												},
											},
										},
										[]any{alSym("id"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 0}},
										[]any{
											alSym("res"),
											alSym("i64"),
											[]any{alSym("sext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), 8}},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("id"), 0},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("res"), 0},
											[]any{alSym("set!"), alSym("failed"), 1},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("n"),
														alSym("i64"),
														[]any{alSym("call"), "rt_acr_sys_epoll_pwait", alSym("epfd"), alSym("evbuf"), 64, 0, 0, 8},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym(">"), alSym("n"), 0},
													[]any{
														alSym("let-mv"),
														[]any{[]any{alSym("ready"), alSym("i64")}, []any{alSym("info"), alSym("i64")}},
														[]any{
															alSym("call"),
															"rt_acr_reactor_dispatch_locked",
															alSym("sb"),
															alSym("evbuf"),
															alSym("n"),
															alSym("wake"),
														},
														[]any{alSym("set!"), alSym("wake"), alSym("ready")},
														[]any{
															alSym("if"),
															[]any{alSym("!="), []any{alSym("and"), alSym("info"), 1}, 0},
															[]any{alSym("call-void"), "rt_acr_reactor_evfd_drain", alSym("sb")},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("and"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("!="), alSym("n"), -4}},
														[]any{alSym("set!"), alSym("failed"), 1},
													},
												},
												[]any{alSym("set!"), alSym("arm"), 1},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("id"), 0},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("<"), alSym("res"), 0},
													[]any{alSym("!="), alSym("res"), -2},
													[]any{alSym("!="), alSym("res"), -114},
												},
												[]any{alSym("set!"), alSym("failed"), 1},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("slot"),
															alSym("i64"),
															[]any{alSym("call"), "rt_acr_uring_cancel_slot", alSym("r"), alSym("id")},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("slot"), 0},
														[]any{
															alSym("set!"),
															alSym("wake"),
															[]any{alSym("call"), "rt_acr_uring_cancel_done", alSym("slot"), 2, alSym("wake")},
														},
													},
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("w"),
														alSym("i64"),
														[]any{alSym("call"), "rt_acr_uring_find_locked", alSym("whd"), alSym("id")},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("w"), 0},
													[]any{
														alSym("if"),
														[]any{alSym("<"), alSym("res"), 0},
														[]any{alSym("set!"), alSym("failed"), 1},
														[]any{
															alSym("progn"),
															[]any{alSym("call-void"), "rt_acr_reactor_unlink_locked", alSym("whd"), alSym("w")},
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48, alSym("res")},
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0, alSym("wake")},
															[]any{alSym("set!"), alSym("wake"), alSym("w")},
														},
													},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("slot"),
																alSym("i64"),
																[]any{
																	alSym("call"),
																	"rt_acr_uring_cancel_slot",
																	alSym("r"),
																	[]any{alSym("xor"), alSym("id"), -1},
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("slot"), 0},
															[]any{
																alSym("set!"),
																alSym("wake"),
																[]any{alSym("call"), "rt_acr_uring_cancel_done", alSym("slot"), 1, alSym("wake")},
															},
														},
													},
												},
											},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("h"),
									[]any{alSym("and"), []any{alSym("+"), alSym("h"), 1}, 4294967295},
								},
							},
							[]any{
								alSym("store-rel"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("ch")},
								0,
								[]any{alSym("trunc"), alSym("i32"), alSym("h")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("failed"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 32},
										0,
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}},
											[]any{
												alSym("sample"),
												alSym("i64"),
												[]any{alSym("if"), []any{alSym("<"), alSym("now"), 0}, 9223372036854775807, alSym("now")},
											},
										},
										[]any{
											alSym("while"),
											[]any{alSym("=="), 1, 1},
											[]any{
												alSym("let-mv"),
												[]any{[]any{alSym("deadline"), alSym("i64")}, []any{alSym("ready"), alSym("i64")}},
												[]any{
													alSym("call"),
													"rt_acr_reactor_expire_locked",
													alSym("sb"),
													alSym("sample"),
													alSym("wake"),
												},
												[]any{alSym("set!"), alSym("next"), alSym("deadline")},
												[]any{alSym("set!"), alSym("wake"), alSym("ready")},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("=="), alSym("next"), 0},
													[]any{alSym(">"), alSym("next"), alSym("sample")},
												},
												[]any{alSym("break")},
											},
											[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
											[]any{alSym("call-void"), "rt_acr_reactor_wake_list", alSym("wake")},
											[]any{alSym("set!"), alSym("wake"), 0},
											[]any{alSym("call-void"), "rt_spin_lock", alSym("sb")},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("tail"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("st")}, 0},
											},
										},
										[]any{
											alSym("head"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load-acq"), alSym("i32"), []any{alSym("i64->ptr"), alSym("sh")}, 0},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("head"), alSym("tail")},
										[]any{
											alSym("if"),
											[]any{
												alSym("<"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 160},
												0,
											},
											[]any{alSym("set!"), alSym("failed"), 1},
											[]any{
												alSym("let-mv"),
												[]any{
													[]any{alSym("count"), alSym("i64")},
													[]any{alSym("ready"), alSym("i64")},
													[]any{alSym("backlog"), alSym("i64")},
												},
												[]any{
													alSym("call"),
													"rt_acr_uring_stage_locked",
													alSym("sb"),
													alSym("r"),
													alSym("tail"),
													alSym("arm"),
													alSym("wake"),
												},
												[]any{alSym("set!"), alSym("submit"), alSym("count")},
												[]any{alSym("set!"), alSym("wake"), alSym("ready")},
												[]any{
													alSym("set!"),
													alSym("more"),
													[]any{
														alSym("if"),
														[]any{
															alSym("<"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 160},
															0,
														},
														1,
														alSym("backlog"),
													},
												},
												[]any{alSym("set!"), alSym("arm"), 0},
											},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("set!"),
												alSym("submit"),
												[]any{alSym("and"), []any{alSym("-"), alSym("tail"), alSym("head")}, 4294967295},
											},
											[]any{alSym("set!"), alSym("more"), 1},
										},
									},
								},
							},
						},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
						[]any{alSym("call-void"), "rt_acr_reactor_wake_list", alSym("wake")},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("failed"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("flags"), alSym("i64"), 1},
									[]any{alSym("ap"), alSym("i64"), 0},
									[]any{alSym("alen"), alSym("i64"), 0},
									[]any{
										alSym("minc"),
										alSym("i64"),
										[]any{alSym("if"), []any{alSym("=="), alSym("more"), 0}, 1, 0},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym("!="), alSym("minc"), 0}, []any{alSym("!="), alSym("next"), 0}},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("ns"),
												alSym("i64"),
												[]any{alSym("-"), alSym("next"), []any{alSym("call"), "rt_w1s_now_ns"}},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("<="), alSym("ns"), 0},
											[]any{alSym("set!"), alSym("minc"), 0},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("ts")},
													0,
													[]any{alSym("sdiv"), alSym("ns"), 1000000000},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("ts")},
													8,
													[]any{alSym("urem"), alSym("ns"), 1000000000},
												},
												[]any{alSym("set!"), alSym("flags"), 9},
												[]any{alSym("set!"), alSym("ap"), alSym("arg")},
												[]any{alSym("set!"), alSym("alen"), 24},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), alSym("minc"), 0},
										[]any{alSym("=="), alSym("submit"), 0},
										[]any{
											alSym("=="),
											[]any{
												alSym("and"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{
														alSym("load-acq"),
														alSym("i32"),
														[]any{
															alSym("i64->ptr"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 168},
														},
														0,
													},
												},
												6,
											},
											0,
										},
									},
									[]any{alSym("continue")},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rc"),
											alSym("i64"),
											[]any{
												alSym("call"),
												"rt_acr_sys_io_uring_enter",
												alSym("fd"),
												alSym("submit"),
												alSym("minc"),
												alSym("flags"),
												alSym("ap"),
												alSym("alen"),
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("=="), alSym("rc"), -11}, []any{alSym("=="), alSym("rc"), -16}},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("retries"), []any{alSym("+"), alSym("retries"), 1}},
											[]any{
												alSym("if"),
												[]any{alSym(">="), alSym("retries"), 64},
												[]any{alSym("set!"), alSym("failed"), 1},
												[]any{alSym("sys-void"), alSym("nanosleep"), alSym("retry_ts"), 0},
											},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("retries"), 0},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("<"), alSym("rc"), 0},
													[]any{alSym("!="), alSym("rc"), -4},
													[]any{alSym("!="), alSym("rc"), -62},
												},
												[]any{alSym("set!"), alSym("failed"), 1},
											},
										},
									},
								},
							},
						},
					},
				},
				[]any{alSym("call-void"), "rt_acr_uring_fail", alSym("sb"), alSym("r")},
				[]any{alSym("tailcall"), "rt_acr_reactor_entry", alSym("sb")},
			},
		},
	}
}

// Return the close-release routines: a ring owner's multishot poll pins its socket until that owner runs the cancel.
// local
func xaAcrReactorCloseRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_uring_drain_locked",
			[]any{[]any{alSym("r"), alSym("i64")}, []any{alSym("tk"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("live"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 264},
					},
					[]any{
						alSym("left"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{
									alSym("and"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 240},
									8192,
								},
								0,
							},
							0,
							[]any{
								alSym("+"),
								[]any{
									alSym("shr"),
									[]any{alSym("if"), []any{alSym("<"), alSym("live"), 0}, 0, alSym("live")},
									3,
								},
								4,
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym(">"), alSym("left"), 0},
						[]any{
							alSym("=="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 312},
							0,
						},
					},
					[]any{alSym("ret"), 1},
				},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym(">"), alSym("left"), 0},
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("call"), "rt_acr_uring_needs_enter", alSym("r")}, 4},
							0,
						},
					},
					[]any{alSym("call-void"), "rt_acr_uring_wait", alSym("r"), 0},
					[]any{alSym("set!"), alSym("left"), []any{alSym("-"), alSym("left"), 1}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216},
						0,
					},
					[]any{alSym("ret"), 0},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 312, 0},
				[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 296, alSym("tk")},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_close_sync",
			[]any{
				[]any{alSym("sp"), alSym("i64")},
				[]any{alSym("moved"), alSym("i64")},
				[]any{alSym("req"), alSym("i64")},
			},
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
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("moved"), 0},
							1,
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_nwshards"}},
								0,
							},
						},
					},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sb"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("moved"), 0},
									alSym("sp"),
									[]any{alSym("+"), alSym("shs"), []any{alSym("shl"), alSym("i"), 7}},
								},
							},
							[]any{alSym("r"), alSym("i64"), 0},
							[]any{alSym("tk"), alSym("i64"), 0},
							[]any{alSym("own"), alSym("i64"), 0},
							[]any{alSym("bad"), alSym("i64"), 0},
						},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("sb")},
						[]any{
							alSym("set!"),
							alSym("r"),
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 64},
									0,
								},
								0,
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 48},
							},
						},
						[]any{
							alSym("set!"),
							alSym("bad"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("r"), 0},
									[]any{
										alSym("!="),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216},
										0,
									},
								},
								1,
								0,
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("bad"), 0},
								[]any{alSym("!="), alSym("r"), 0},
								[]any{
									alSym("!="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 232},
									0,
								},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("req"), 0},
										[]any{
											alSym("!="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 296},
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 288},
										},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 312, 1},
										[]any{
											alSym("set!"),
											alSym("tk"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 288},
										},
									},
								},
								[]any{alSym("set!"), alSym("own"), []any{alSym("call"), "rt_acr_uring_local_p", alSym("sb")}},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym("=="), alSym("own"), 0}, []any{alSym("!="), alSym("tk"), 0}},
									[]any{alSym("call-void"), "rt_acr_uring_kick", alSym("sb")},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("own"), 0},
										[]any{
											alSym("or"),
											[]any{
												alSym("!="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 392},
												0,
											},
											[]any{
												alSym("!="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 312},
												0,
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("bad"),
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{alSym("call"), "rt_acr_uring_submit_locked", alSym("sb"), alSym("r")},
												0,
											},
											1,
											0,
										},
									},
								},
							},
						},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("bad"), 0},
							[]any{alSym("call-void"), "rt_acr_uring_retire", alSym("sb")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("!="), alSym("tk"), 0}, []any{alSym("=="), alSym("own"), 0}},
							[]any{alSym("call-void"), "rt_acr_uring_await_ack", alSym("sb"), alSym("r"), alSym("tk")},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_await_ack",
			[]any{
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("r"), alSym("i64")},
				[]any{alSym("tk"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("ts"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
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
						alSym("w"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("warr"), 0},
							0,
							[]any{
								alSym("+"),
								alSym("warr"),
								[]any{
									alSym("*"),
									[]any{
										alSym("-"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 64},
										1,
									},
									192,
								},
							},
						},
					},
					[]any{
						alSym("cw"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122896}},
							0,
						},
					},
					[]any{
						alSym("wid"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("cw"), 0},
							-1,
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cw")}, 72},
						},
					},
					[]any{
						alSym("me"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("wid"), 0},
								[]any{
									alSym(">="),
									alSym("wid"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_nwshards"}},
										0,
									},
								},
							},
							0,
							[]any{
								alSym("+"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_wshards"}},
									0,
								},
								[]any{alSym("shl"), alSym("wid"), 7},
							},
						},
					},
					[]any{alSym("i"), alSym("i64"), 0},
					[]any{alSym("t0"), alSym("i64"), 0},
					[]any{alSym("tp"), alSym("i64"), 0},
					[]any{alSym("tick"), alSym("i64"), -1},
					[]any{alSym("now"), alSym("i64"), 0},
					[]any{alSym("bad"), alSym("i64"), 0},
					[]any{alSym("done"), alSym("i64"), 0},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts")}, 0, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts")}, 8, 20000},
				[]any{
					alSym("while"),
					[]any{alSym("=="), alSym("done"), 0},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("i"), 64},
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("now"), []any{alSym("call"), "rt_w1s_now_ns"}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("t0"), 0},
								[]any{alSym("set!"), alSym("t0"), alSym("now")},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym(">="), alSym("i"), 64},
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("w"), 0},
								[]any{
									alSym("=="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 176},
									2,
								},
								[]any{
									alSym("!="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 144},
									alSym("tick"),
								},
							},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("tp"), alSym("now")},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("w"), 0},
								[]any{
									alSym("set!"),
									alSym("tick"),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 144},
								},
							},
						},
					},
					[]any{alSym("call-void"), "rt_spin_lock", alSym("sb")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("on"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 48},
										alSym("r"),
									},
									1,
									0,
								},
							},
							[]any{
								alSym("ack"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("on"), 0},
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 296},
									0,
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("bad"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("on"), 0},
									[]any{
										alSym("!="),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216},
										0,
									},
								},
								1,
								0,
							},
						},
						[]any{
							alSym("set!"),
							alSym("done"),
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("on"), 0},
									[]any{alSym("!="), alSym("bad"), 0},
									[]any{alSym(">="), []any{alSym("-"), alSym("ack"), alSym("tk")}, 0},
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 304},
										[]any{alSym("+"), alSym("ack"), 1},
									},
								},
								1,
								0,
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("done"), 0},
								[]any{alSym("!="), alSym("t0"), 0},
								[]any{
									alSym("or"),
									[]any{alSym("<"), alSym("now"), alSym("t0")},
									[]any{alSym(">"), []any{alSym("-"), alSym("now"), alSym("t0")}, 1000000000},
									[]any{alSym(">"), []any{alSym("-"), alSym("now"), alSym("tp")}, 50000000},
								},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("r")},
									304,
									[]any{alSym("+"), alSym("ack"), 1},
								},
								[]any{alSym("set!"), alSym("done"), 1},
							},
						},
					},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("bad"), 0},
						[]any{alSym("call-void"), "rt_acr_uring_retire", alSym("sb")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("=="), alSym("done"), 0}, []any{alSym("!="), alSym("me"), 0}},
						[]any{alSym("call-void"), "rt_acr_uring_close_sync", alSym("me"), 0, 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("=="), alSym("done"), 0}, []any{alSym("<"), alSym("i"), 64}},
						[]any{alSym("spin-hint")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("done"), 0},
							[]any{alSym(">="), alSym("i"), 64},
							[]any{alSym("=="), []any{alSym("and"), alSym("i"), 255}, 0},
						},
						[]any{alSym("call-void"), "rt_acr_uring_kick", alSym("sb")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("=="), alSym("done"), 0}, []any{alSym(">="), alSym("i"), 64}},
						[]any{alSym("sys-void"), alSym("nanosleep"), alSym("ts"), 0},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
			},
		},
	}
}

// Return Alien-S v2 routines shared by the sharded reactor threads.
// local
func xaAcrReactorCoreRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_monotonic_ns",
			[]any{[]any{alSym("unused"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 1},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym(">="), alSym("now"), 0},
						[]any{alSym("=="), []any{alSym("sar"), []any{alSym("shl"), alSym("now"), 3}, 3}, alSym("now")},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("now"), 3}}},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("call-rt"),
						"rt_u64_to_val",
						[]any{alSym("if"), []any{alSym("<"), alSym("now"), 0}, 0, alSym("now")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_shard_ptr",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("hp"), alSym("i64"), []any{alSym("call"), "rt_acr_reactor_fdsh_ptr", alSym("fd")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("hp"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("h"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hp")}, 0},
									255,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("h"), 0},
							[]any{
								alSym("ret"),
								[]any{
									alSym("+"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_wshards"}},
										0,
									},
									[]any{alSym("shl"), []any{alSym("-"), alSym("h"), 1}, 7},
								},
							},
						},
					},
				},
			},
			[]any{alSym("tailcall"), "rt_acr_reactor_default_shard", alSym("fd")},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_default_shard",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("ns"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_nshards"}},
							0,
						},
					},
					[]any{
						alSym("base"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_shard_base"}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("=="), alSym("base"), 0}},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("mask"), alSym("i64"), []any{alSym("-"), alSym("ns"), 1}},
						[]any{
							alSym("nfd"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, 0, alSym("fd")},
						},
						[]any{
							alSym("idx"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("ns"), alSym("mask")}, 0},
								[]any{alSym("and"), alSym("nfd"), alSym("mask")},
								[]any{alSym("urem"), alSym("nfd"), alSym("ns")},
							},
						},
					},
					[]any{alSym("ret"), []any{alSym("+"), alSym("base"), []any{alSym("shl"), alSym("idx"), 7}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_fdsh_ptr",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym(">="), alSym("fd"), 65536}},
				[]any{alSym("ret"), 0},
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
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_fdst"}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tbl"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("ret"),
					[]any{alSym("+"), []any{alSym("+"), alSym("tbl"), 16}, []any{alSym("shl"), alSym("fd"), 6}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_lock_home",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("while"),
				[]any{alSym("=="), 1, 1},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sp"), alSym("i64"), []any{alSym("call"), "rt_acr_reactor_shard_ptr", alSym("fd")}}},
					[]any{alSym("call-void"), "rt_spin_lock", alSym("sp")},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("call"), "rt_acr_reactor_shard_ptr", alSym("fd")}, alSym("sp")},
						[]any{alSym("ret"), alSym("sp")},
					},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("sp")},
				},
			},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_rehome",
			[]any{
				[]any{alSym("sp"), alSym("i64")},
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("hp"), alSym("i64")},
				[]any{alSym("cell"), alSym("i64")},
				[]any{alSym("want"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("base"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_wshards"}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("base"), 0},
						[]any{
							alSym(">"),
							alSym("want"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_nwshards"}},
								0,
							},
						},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{
							alSym("=="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 64},
							0,
						},
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 40},
							0,
						},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("call"), "rt_acr_reactor_fdwt_ptr", alSym("fd")}},
							0,
						},
						0,
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("stp"), alSym("i64"), []any{alSym("call"), "rt_acr_reactor_fdst_ptr", alSym("fd")}},
						[]any{
							alSym("wt"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("stp")}, 24},
						},
						[]any{
							alSym("st"),
							alSym("i64"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("stp")}, 0},
							},
						},
						[]any{
							alSym("r"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 64},
									0,
								},
								0,
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 48},
							},
						},
						[]any{
							alSym("nsb"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("want"), 0},
								[]any{alSym("call"), "rt_acr_reactor_default_shard", alSym("fd")},
								[]any{alSym("+"), alSym("base"), []any{alSym("shl"), []any{alSym("-"), alSym("want"), 1}, 7}},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("wt"), 0},
							[]any{alSym("!="), alSym("want"), 0},
							[]any{alSym("<"), []any{alSym("shr"), alSym("cell"), 8}, 1},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("hp")},
								0,
								[]any{alSym("+"), alSym("cell"), 256},
							},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("wt"), 0},
							[]any{
								alSym("!="),
								[]any{alSym("call"), "rt_acr_uring_forget_locked", alSym("sp"), alSym("fd")},
								0,
							},
						},
						[]any{alSym("ret"), 3},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), alSym("wt"), 0},
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("r"), 0},
								[]any{alSym("=="), []any{alSym("and"), alSym("st"), 128}, 0},
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("stp")},
								0,
								[]any{
									alSym("trunc"),
									alSym("i32"),
									[]any{
										alSym("or"),
										[]any{alSym("and"), alSym("st"), -224},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("r"), 0},
												[]any{
													alSym("!="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 296},
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 288},
												},
											},
											32,
											0,
										},
									},
								},
							},
							[]any{
								alSym("store-rel"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("stp")},
								4,
								[]any{
									alSym("trunc"),
									alSym("i32"),
									[]any{
										alSym("+"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("stp")}, 4},
										},
										1,
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("wt"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hp")}, 0, alSym("want")},
							[]any{alSym("ret"), 1},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), alSym("st"), 128}, 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("nws"),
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
								[]any{alSym("or"), []any{alSym("=="), alSym("want"), 0}, []any{alSym("<="), alSym("nws"), 1}},
								[]any{
									alSym("progn"),
									[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hp")}, 0, alSym("want")},
									[]any{alSym("ret"), 1},
								},
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("hp")},
								0,
								[]any{
									alSym("+"),
									[]any{
										alSym("urem"),
										[]any{
											alSym("xadd"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_home_rr"}},
											0,
											1,
										},
										alSym("nws"),
									},
									1,
								},
							},
							[]any{alSym("ret"), 2},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("want"), 0},
							[]any{alSym("<"), []any{alSym("shr"), alSym("cell"), 8}, 1},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("hp")},
								0,
								[]any{alSym("+"), alSym("cell"), 256},
							},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("held"), alSym("i64"), 0}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("want"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_spin_lock", alSym("nsb")},
								[]any{alSym("set!"), alSym("held"), 1},
							},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("_seen"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
								[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nsb")}, 0, 0, 1},
								[]any{alSym("if"), alSym("ok"), []any{alSym("set!"), alSym("held"), 1}},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("held"), 0}, []any{alSym("ret"), 0}},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("ev"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
								[]any{
									alSym("g1"),
									alSym("i64"),
									[]any{alSym("and"), []any{alSym("+"), []any{alSym("shr"), alSym("st"), 8}, 1}, 16777215},
								},
								[]any{
									alSym("gen"),
									alSym("i64"),
									[]any{alSym("if"), []any{alSym("=="), alSym("g1"), 0}, 1, alSym("g1")},
								},
								[]any{
									alSym("epfd"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nsb")}, 8},
								},
							},
							[]any{
								alSym("call-void"),
								"rt_acr_reactor_pack_ev",
								alSym("ev"),
								2147491847,
								[]any{alSym("or"), []any{alSym("shl"), alSym("gen"), 32}, []any{alSym("+"), alSym("fd"), 1}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("rc"),
										alSym("i64"),
										[]any{alSym("call"), "rt_acr_sys_epoll_ctl", alSym("epfd"), 1, alSym("fd"), alSym("ev")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("rc"), -17},
									[]any{
										alSym("set!"),
										alSym("rc"),
										[]any{alSym("call"), "rt_acr_sys_epoll_ctl", alSym("epfd"), 3, alSym("fd"), alSym("ev")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("rc"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("nsb")},
										[]any{alSym("ret"), 0},
									},
								},
							},
							[]any{
								alSym("call"),
								"rt_acr_sys_epoll_ctl",
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 8},
								2,
								alSym("fd"),
								0,
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("stp")},
								0,
								[]any{
									alSym("trunc"),
									alSym("i32"),
									[]any{alSym("or"), []any{alSym("shl"), alSym("gen"), 8}, []any{alSym("and"), alSym("st"), 255}},
								},
							},
						},
						[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hp")}, 0, alSym("want")},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("nsb")},
						[]any{alSym("ret"), 1},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_lock_route",
			[]any{[]any{alSym("fd"), alSym("i64")}, []any{alSym("persist"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("hp"), alSym("i64"), []any{alSym("call"), "rt_acr_reactor_fdsh_ptr", alSym("fd")}},
					[]any{
						alSym("cw"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("persist"), 0},
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122896}},
								0,
							},
							0,
						},
					},
					[]any{alSym("moves"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("tag"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("hp"), 0},
									0,
									[]any{
										alSym("and"),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hp")}, 0},
										255,
									},
								},
							},
							[]any{
								alSym("shs"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("tag"), 0},
									0,
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_wshards"}},
										0,
									},
								},
							},
							[]any{
								alSym("sp"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("tag"), 0},
									[]any{alSym("call"), "rt_acr_reactor_default_shard", alSym("fd")},
									[]any{alSym("+"), alSym("shs"), []any{alSym("shl"), []any{alSym("-"), alSym("tag"), 1}, 7}},
								},
							},
						},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("sp")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("cell"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("hp"), 0},
										0,
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hp")}, 0},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), []any{alSym("and"), alSym("cell"), 255}, alSym("tag")},
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 64},
										alSym("tag"),
									},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("=="), alSym("hp"), 0},
											[]any{alSym(">="), alSym("moves"), 2},
											[]any{alSym("=="), alSym("persist"), 0},
										},
										[]any{alSym("ret"), alSym("sp")},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("cw"), 0},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("workers"),
													alSym("i64"),
													[]any{
														alSym("load-acq"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_workers_ptr"}},
														0,
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("=="), alSym("tag"), 1},
													[]any{alSym("!="), alSym("workers"), 0},
													[]any{
														alSym("=="),
														[]any{
															alSym("load-acq"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nworkers"}},
															0,
														},
														1,
													},
													[]any{
														alSym("=="),
														[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("workers")}, 176},
														0,
													},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("rh"),
															alSym("i64"),
															[]any{
																alSym("call"),
																"rt_acr_reactor_rehome",
																alSym("sp"),
																alSym("fd"),
																alSym("hp"),
																alSym("cell"),
																0,
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("rh"), 0},
														[]any{
															alSym("progn"),
															[]any{alSym("call-void"), "rt_spin_unlock", alSym("sp")},
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("rh"), 3},
																[]any{alSym("call-void"), "rt_acr_uring_retire", alSym("sp")},
																[]any{alSym("set!"), alSym("moves"), []any{alSym("+"), alSym("moves"), 1}},
															},
															[]any{alSym("continue")},
														},
													},
												},
											},
											[]any{alSym("ret"), alSym("sp")},
										},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("want"),
												alSym("i64"),
												[]any{
													alSym("+"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cw")}, 72},
													1,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("want"), alSym("tag")},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("cell"), alSym("tag")},
													[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hp")}, 0, alSym("tag")},
												},
												[]any{alSym("ret"), alSym("sp")},
											},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("rh"),
													alSym("i64"),
													[]any{
														alSym("call"),
														"rt_acr_reactor_rehome",
														alSym("sp"),
														alSym("fd"),
														alSym("hp"),
														alSym("cell"),
														alSym("want"),
													},
												},
											},
											[]any{alSym("if"), []any{alSym("=="), alSym("rh"), 0}, []any{alSym("ret"), alSym("sp")}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("rh"), 3},
												[]any{
													alSym("progn"),
													[]any{alSym("call-void"), "rt_spin_unlock", alSym("sp")},
													[]any{alSym("call-void"), "rt_acr_uring_retire", alSym("sp")},
													[]any{alSym("continue")},
												},
											},
											[]any{
												alSym("set!"),
												alSym("moves"),
												[]any{alSym("if"), []any{alSym("=="), alSym("rh"), 2}, 2, []any{alSym("+"), alSym("moves"), 1}},
											},
										},
									},
								},
							},
						},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("sp")},
					},
				},
			},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_pack_ev",
			[]any{
				[]any{alSym("ev_ptr"), alSym("i64")},
				[]any{alSym("ev_mask"), alSym("i64")},
				[]any{alSym("data_val"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("store"),
				alSym("i32"),
				[]any{alSym("i64->ptr"), alSym("ev_ptr")},
				0,
				[]any{alSym("trunc"), alSym("i32"), alSym("ev_mask")},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("arch-id")}, 0},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("ev_ptr")},
					4,
					alSym("data_val"),
				},
				[]any{
					alSym("progn"),
					[]any{
						alSym("store"),
						alSym("i32"),
						[]any{alSym("i64->ptr"), alSym("ev_ptr")},
						4,
						[]any{alSym("trunc"), alSym("i32"), 0},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("ev_ptr")},
						8,
						alSym("data_val"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_fdwt_ptr",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym(">="), alSym("fd"), 65536}},
				[]any{alSym("ret"), 0},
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
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_fdst"}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tbl"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("ret"),
					[]any{alSym("+"), []any{alSym("+"), alSym("tbl"), 8}, []any{alSym("shl"), alSym("fd"), 6}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_heap_place",
			[]any{
				[]any{alSym("hp"), alSym("i64")},
				[]any{alSym("i"), alSym("i64")},
				[]any{alSym("dl"), alSym("i64")},
				[]any{alSym("w"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("e"),
						alSym("i64"),
						[]any{alSym("+"), alSym("hp"), []any{alSym("shl"), alSym("i"), 4}},
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("e")}, 0, alSym("dl")},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("e")}, 8, alSym("w")},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("w")},
					88,
					[]any{alSym("+"), alSym("i"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_heap_up",
			[]any{
				[]any{alSym("hp"), alSym("i64")},
				[]any{alSym("i0"), alSym("i64")},
				[]any{alSym("dl"), alSym("i64")},
				[]any{alSym("w"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("i"), alSym("i64"), alSym("i0")}},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("i"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("p"), alSym("i64"), []any{alSym("shr"), []any{alSym("-"), alSym("i"), 1}, 1}},
							[]any{
								alSym("pe"),
								alSym("i64"),
								[]any{alSym("+"), alSym("hp"), []any{alSym("shl"), alSym("p"), 4}},
							},
							[]any{
								alSym("pdl"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pe")}, 0},
							},
						},
						[]any{alSym("if"), []any{alSym("<="), alSym("pdl"), alSym("dl")}, []any{alSym("break")}},
						[]any{
							alSym("call-void"),
							"rt_acr_reactor_heap_place",
							alSym("hp"),
							alSym("i"),
							alSym("pdl"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pe")}, 8},
						},
						[]any{alSym("set!"), alSym("i"), alSym("p")},
					},
				},
				[]any{
					alSym("call-void"),
					"rt_acr_reactor_heap_place",
					alSym("hp"),
					alSym("i"),
					alSym("dl"),
					alSym("w"),
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_heap_down",
			[]any{
				[]any{alSym("hp"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("i0"), alSym("i64")},
				[]any{alSym("dl"), alSym("i64")},
				[]any{alSym("w"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("i"), alSym("i64"), alSym("i0")}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("c"), alSym("i64"), []any{alSym("+"), []any{alSym("shl"), alSym("i"), 1}, 1}}},
						[]any{alSym("if"), []any{alSym(">="), alSym("c"), alSym("n")}, []any{alSym("break")}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("cdl"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("hp"), []any{alSym("shl"), alSym("c"), 4}}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), []any{alSym("+"), alSym("c"), 1}, alSym("n")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rdl"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{
													alSym("i64->ptr"),
													[]any{alSym("+"), alSym("hp"), []any{alSym("shl"), []any{alSym("+"), alSym("c"), 1}, 4}},
												},
												0,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("rdl"), alSym("cdl")},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
											[]any{alSym("set!"), alSym("cdl"), alSym("rdl")},
										},
									},
								},
							},
							[]any{alSym("if"), []any{alSym("<="), alSym("dl"), alSym("cdl")}, []any{alSym("break")}},
							[]any{
								alSym("call-void"),
								"rt_acr_reactor_heap_place",
								alSym("hp"),
								alSym("i"),
								alSym("cdl"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("hp"), []any{alSym("shl"), alSym("c"), 4}}},
									8,
								},
							},
							[]any{alSym("set!"), alSym("i"), alSym("c")},
						},
					},
				},
				[]any{
					alSym("call-void"),
					"rt_acr_reactor_heap_place",
					alSym("hp"),
					alSym("i"),
					alSym("dl"),
					alSym("w"),
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_heap_push",
			[]any{[]any{alSym("sb"), alSym("i64")}, []any{alSym("w"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 104},
					},
					[]any{
						alSym("cap"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 112},
					},
					[]any{
						alSym("hp"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 96},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("n"), alSym("cap")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ncap"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("cap"), 0},
									256,
									[]any{alSym("shl"), alSym("cap"), 1},
								},
							},
						},
						[]any{alSym("if"), []any{alSym(">"), alSym("ncap"), 268435456}, []any{alSym("ret"), -12}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("nb"),
									alSym("i64"),
									[]any{alSym("sys"), alSym("mmap"), 0, []any{alSym("shl"), alSym("ncap"), 4}, 3, 34, -1, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<="), alSym("nb"), 0}, []any{alSym("u>"), alSym("nb"), -4096}},
								[]any{alSym("ret"), -12},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("n"), 0},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), alSym("nb")},
									[]any{alSym("i64->ptr"), alSym("hp")},
									[]any{alSym("shl"), alSym("n"), 4},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("hp"), 0},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("hp"), []any{alSym("shl"), alSym("cap"), 4}},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 96, alSym("nb")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 112, alSym("ncap")},
							[]any{alSym("set!"), alSym("hp"), alSym("nb")},
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("sb")},
					104,
					[]any{alSym("+"), alSym("n"), 1},
				},
				[]any{
					alSym("call-void"),
					"rt_acr_reactor_heap_up",
					alSym("hp"),
					alSym("n"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 32},
					alSym("w"),
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_heap_remove",
			[]any{[]any{alSym("sb"), alSym("i64")}, []any{alSym("w"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("hi"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 88},
					},
					[]any{
						alSym("cnt"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 104},
					},
					[]any{
						alSym("hp"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 96},
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 88, 0},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<="), alSym("hi"), 0},
						[]any{alSym(">"), alSym("hi"), alSym("cnt")},
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), alSym("hp"), []any{alSym("shl"), []any{alSym("-"), alSym("hi"), 1}, 4}},
							},
							8,
						},
						alSym("w"),
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("i"), alSym("i64"), []any{alSym("-"), alSym("hi"), 1}},
						[]any{alSym("n"), alSym("i64"), []any{alSym("-"), alSym("cnt"), 1}},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 104, alSym("n")},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("n"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("hint"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 64},
											0,
										},
										32,
										40,
									},
								},
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sb"), alSym("hint")}},
								0,
								0,
							},
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("i"), alSym("n")}, []any{alSym("ret")}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("le"),
								alSym("i64"),
								[]any{alSym("+"), alSym("hp"), []any{alSym("shl"), alSym("n"), 4}},
							},
							[]any{
								alSym("ldl"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("le")}, 0},
							},
							[]any{
								alSym("lw"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("le")}, 8},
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
										alSym("load"),
										alSym("i64"),
										[]any{
											alSym("i64->ptr"),
											[]any{
												alSym("+"),
												alSym("hp"),
												[]any{alSym("shl"), []any{alSym("shr"), []any{alSym("-"), alSym("i"), 1}, 1}, 4},
											},
										},
										0,
									},
								},
							},
							[]any{
								alSym("call-void"),
								"rt_acr_reactor_heap_up",
								alSym("hp"),
								alSym("i"),
								alSym("ldl"),
								alSym("lw"),
							},
							[]any{
								alSym("call-void"),
								"rt_acr_reactor_heap_down",
								alSym("hp"),
								alSym("n"),
								alSym("i"),
								alSym("ldl"),
								alSym("lw"),
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_link_locked",
			[]any{[]any{alSym("whd"), alSym("i64")}, []any{alSym("w"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("old_hd"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("whd")}, 0},
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0, alSym("old_hd")},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8, 0},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("old_hd"), 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("old_hd")}, 8, alSym("w")},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("whd")}, 0, alSym("w")},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 120, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 128, 0},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("wp"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_acr_reactor_fdwt_ptr",
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 16},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("wp"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("fh"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wp")}, 0},
								},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 120, alSym("fh")},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("fh"), 0},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fh")}, 128, alSym("w")},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wp")}, 0, alSym("w")},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("sb"), alSym("i64"), []any{alSym("-"), alSym("whd"), 24}},
					[]any{
						alSym("owner"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 64},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("owner"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cw"),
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
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("cw"), 0},
								[]any{
									alSym("=="),
									[]any{
										alSym("+"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cw")}, 72},
										1,
									},
									alSym("owner"),
								},
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("sb")},
								32,
								[]any{
									alSym("+"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 32},
									1,
								},
							},
							[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 32, 1},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_unlink_locked",
			[]any{[]any{alSym("whd"), alSym("i64")}, []any{alSym("w"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 88},
					0,
				},
				[]any{
					alSym("call-void"),
					"rt_acr_reactor_heap_remove",
					[]any{alSym("-"), alSym("whd"), 24},
					alSym("w"),
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("nxt"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0},
					},
					[]any{
						alSym("prv"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
					},
					[]any{
						alSym("wp"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_reactor_fdwt_ptr",
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 16},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("prv"), 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prv")}, 0, alSym("nxt")},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("whd")}, 0, alSym("nxt")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("nxt"), 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nxt")}, 8, alSym("prv")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("wp"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("fn"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 120},
							},
							[]any{
								alSym("fp"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 128},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("fp"), 0},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 120, alSym("fn")},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wp")}, 0},
									alSym("w"),
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wp")}, 0, alSym("fn")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("fn"), 0},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fn")}, 128, alSym("fp")},
						},
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 120, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 128, 0},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sb"), alSym("i64"), []any{alSym("-"), alSym("whd"), 24}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 64},
							0,
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("ring"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 48},
								},
								[]any{
									alSym("remaining"),
									alSym("i64"),
									[]any{
										alSym("-"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 32},
										1,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("ring"), 0},
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ring")}, 280},
										alSym("w"),
									},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ring")}, 280, alSym("nxt")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("remaining"), 0},
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 80, 0},
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("sb")},
								32,
								alSym("remaining"),
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_fd_iter",
			[]any{[]any{alSym("whd"), alSym("i64")}, []any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wp"), alSym("i64"), []any{alSym("call"), "rt_acr_reactor_fdwt_ptr", alSym("fd")}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("wp"), 0},
					[]any{
						alSym("ret"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("whd")}, 0},
						0,
					},
				},
				[]any{
					alSym("ret"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wp")}, 0},
					120,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_rearm_or_del_locked",
			[]any{
				[]any{alSym("whd"), alSym("i64")},
				[]any{alSym("epfd"), alSym("i64")},
				[]any{alSym("fd"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("c0"), alSym("i64")}, []any{alSym("noff"), alSym("i64")}},
				[]any{alSym("call"), "rt_acr_reactor_fd_iter", alSym("whd"), alSym("fd")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("cur"), alSym("i64"), alSym("c0")},
						[]any{alSym("mask"), alSym("i64"), 0},
						[]any{alSym("rep"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("cur"), 0},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
									alSym("fd"),
								},
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 112},
									0,
								},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("set!"),
									alSym("mask"),
									[]any{
										alSym("or"),
										alSym("mask"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("rep"), 0},
									[]any{alSym("set!"), alSym("rep"), alSym("cur")},
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("cur"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), alSym("noff")}},
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("rep"), 0},
						[]any{alSym("call"), "rt_acr_sys_epoll_ctl", alSym("epfd"), 2, alSym("fd"), 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("ev_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}}},
							[]any{
								alSym("call-void"),
								"rt_acr_reactor_pack_ev",
								alSym("ev_i"),
								[]any{alSym("or"), alSym("mask"), 1073741824},
								[]any{
									alSym("or"),
									[]any{
										alSym("shl"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rep")}, 136},
										32,
									},
									[]any{alSym("+"), alSym("fd"), 1},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("rc"),
										alSym("i64"),
										[]any{alSym("call"), "rt_acr_sys_epoll_ctl", alSym("epfd"), 3, alSym("fd"), alSym("ev_i")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("rc"), -2},
									[]any{alSym("call"), "rt_acr_sys_epoll_ctl", alSym("epfd"), 1, alSym("fd"), alSym("ev_i")},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_fdst_ptr",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym(">="), alSym("fd"), 65536}},
				[]any{alSym("ret"), 0},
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
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_fdst"}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tbl"), 0}, []any{alSym("ret"), 0}},
				[]any{alSym("ret"), []any{alSym("+"), alSym("tbl"), []any{alSym("shl"), alSym("fd"), 6}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_fdep_ptr",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym(">="), alSym("fd"), 65536}},
				[]any{alSym("ret"), 0},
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
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_fdst"}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tbl"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("ret"),
					[]any{alSym("+"), []any{alSym("+"), alSym("tbl"), 4}, []any{alSym("shl"), alSym("fd"), 6}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_fd_et_locked",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sp"), alSym("i64"), []any{alSym("call"), "rt_acr_reactor_fdst_ptr", alSym("fd")}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("sp"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
								},
								128,
							},
							0,
						},
						1,
						0,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_wake_list",
			[]any{[]any{alSym("wake_head"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur"), alSym("i64"), alSym("wake_head")}},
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
								alSym("act"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 40},
							},
						},
						[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 208, 1},
						[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 56, 1},
						[]any{alSym("call-void"), "rt_acr_wake_from_io", alSym("act")},
						[]any{alSym("call-void"), "rt_acr_desc_release", alSym("act")},
						[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_timeout_ns",
			[]any{[]any{alSym("dl"), alSym("i64")}, []any{alSym("now"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("dl"), 0}, []any{alSym("ret"), -1}},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<"), alSym("now"), 0},
					[]any{alSym("<="), alSym("dl"), alSym("now")},
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("d"), alSym("i64"), []any{alSym("-"), alSym("dl"), alSym("now")}}},
				[]any{
					alSym("ret"),
					[]any{alSym("if"), []any{alSym(">="), alSym("d"), 1000000000}, 1000000000, alSym("d")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_epoll_wait",
			[]any{
				[]any{alSym("epfd"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("ts"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("android"),
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("ns"), 0},
						[]any{
							alSym("tailcall"),
							"rt_acr_sys_epoll_pwait",
							alSym("epfd"),
							alSym("buf"),
							64,
							alSym("ns"),
							0,
							8,
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_acr_sys_epoll_pwait",
						alSym("epfd"),
						alSym("buf"),
						64,
						[]any{alSym("sdiv"), []any{alSym("+"), alSym("ns"), 999999}, 1000000},
						0,
						8,
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("ns"), 0},
						[]any{
							alSym("tailcall"),
							"rt_acr_sys_epoll_pwait",
							alSym("epfd"),
							alSym("buf"),
							64,
							alSym("ns"),
							0,
							8,
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("disabled"), alSym("i64"), []any{alSym("sym-addr"), "acr_reactor_no_pwait2"}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("disabled")}, 0},
								0,
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("sec"),
										alSym("i64"),
										[]any{alSym("if"), []any{alSym(">="), alSym("ns"), 1000000000}, 1, 0},
									},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts")}, 0, alSym("sec")},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("ts")},
									8,
									[]any{alSym("-"), alSym("ns"), []any{alSym("*"), alSym("sec"), 1000000000}},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rc"),
											alSym("i64"),
											[]any{
												alSym("call"),
												"rt_acr_sys_epoll_pwait2",
												alSym("epfd"),
												alSym("buf"),
												64,
												alSym("ts"),
												0,
												8,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("rc"), -38},
											[]any{alSym("!="), alSym("rc"), -1},
											[]any{alSym("!="), alSym("rc"), -13},
										},
										[]any{alSym("ret"), alSym("rc")},
									},
									[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("disabled")}, 0, 1},
								},
							},
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_acr_sys_epoll_pwait",
						alSym("epfd"),
						alSym("buf"),
						64,
						[]any{alSym("sdiv"), []any{alSym("+"), alSym("ns"), 999999}, 1000000},
						0,
						8,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_poll_shard_ex",
			[]any{
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("sid"), alSym("i64")},
				[]any{alSym("blocking"), alSym("i64")},
				[]any{alSym("timer_dl"), alSym("i64")},
				[]any{alSym("take_first"), alSym("i64")},
				[]any{alSym("out_act"), alSym("i64")},
			},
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
							[]any{alSym("<"), alSym("sid"), 0},
							[]any{alSym(">="), alSym("sid"), alSym("nsh")},
						},
						[]any{alSym("ret")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sh"),
								alSym("i64"),
								[]any{alSym("+"), alSym("shs"), []any{alSym("shl"), alSym("sid"), 7}},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{
									alSym("<="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 32},
									0,
								},
								[]any{
									alSym("=="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 48},
									0,
								},
							},
							[]any{alSym("ret")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("held"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{alSym("=="), alSym("held"), 0},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("_old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
									[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 88, 0, 1},
									[]any{
										alSym("if"),
										alSym("ok"),
										[]any{alSym("set!"), alSym("held"), 1},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("blocking"), 0},
											[]any{alSym("ret")},
											[]any{alSym("spin-hint")},
										},
									},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("first_act"), alSym("i64"), 0},
								[]any{
									alSym("ndl"),
									alSym("i64"),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 40},
								},
								[]any{
									alSym("now"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("!="), alSym("ndl"), 0},
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("blocking"), 0},
												[]any{alSym(">"), alSym("timer_dl"), 0},
											},
										},
										[]any{alSym("call"), "rt_w1s_now_ns"},
										0,
									},
								},
								[]any{alSym("ns"), alSym("i64"), 0},
								[]any{alSym("do_wait"), alSym("i64"), 1},
							},
							[]any{
								alSym("while"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("ndl"), 0},
									[]any{
										alSym("or"),
										[]any{alSym("<"), alSym("now"), 0},
										[]any{alSym(">="), alSym("now"), alSym("ndl")},
									},
								},
								[]any{alSym("call-void"), "rt_spin_lock", alSym("sh")},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("next"), alSym("i64")}, []any{alSym("wake"), alSym("i64")}},
									[]any{
										alSym("call"),
										"rt_acr_reactor_expire_locked",
										alSym("sh"),
										[]any{alSym("if"), []any{alSym("<"), alSym("now"), 0}, 9223372036854775807, alSym("now")},
										0,
									},
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("sh")},
									[]any{alSym("set!"), alSym("ndl"), alSym("next")},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("wake"), 0},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("first"),
													alSym("i64"),
													[]any{
														alSym("call"),
														"rt_acr_wake_batch_on_worker",
														alSym("w"),
														alSym("wake"),
														[]any{alSym("if"), []any{alSym("=="), alSym("first_act"), 0}, alSym("take_first"), 0},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("first"), 0},
												[]any{alSym("set!"), alSym("first_act"), alSym("first")},
											},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("first_act"), 0},
									[]any{alSym("!="), alSym("do_wait"), 0},
									[]any{alSym("!="), alSym("blocking"), 0},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("early"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym(">"), alSym("timer_dl"), 0},
													[]any{
														alSym("or"),
														[]any{alSym("=="), alSym("ndl"), 0},
														[]any{alSym("<"), alSym("timer_dl"), alSym("ndl")},
													},
												},
												alSym("timer_dl"),
												alSym("ndl"),
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("ns"),
										[]any{alSym("call"), "rt_acr_reactor_timeout_ns", alSym("early"), alSym("now")},
									},
									[]any{
										alSym("xchg"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("sh")},
										72,
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("ns"), 0},
											0,
											[]any{
												alSym("+"),
												alSym("now"),
												[]any{
													alSym("*"),
													[]any{alSym("sdiv"), []any{alSym("+"), alSym("ns"), 999999}, 1000000},
													1000000,
												},
											},
										},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("ndl2"),
												alSym("i64"),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 40},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("ndl2"), 0},
												[]any{
													alSym("or"),
													[]any{alSym("=="), alSym("early"), 0},
													[]any{alSym("<"), alSym("ndl2"), alSym("early")},
												},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("now"), 0},
													[]any{alSym("set!"), alSym("now"), []any{alSym("call"), "rt_w1s_now_ns"}},
												},
												[]any{
													alSym("set!"),
													alSym("ns"),
													[]any{alSym("call"), "rt_acr_reactor_timeout_ns", alSym("ndl2"), alSym("now")},
												},
												[]any{
													alSym("xchg"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("sh")},
													72,
													[]any{
														alSym("+"),
														alSym("now"),
														[]any{
															alSym("*"),
															[]any{alSym("sdiv"), []any{alSym("+"), alSym("ns"), 999999}, 1000000},
															1000000,
														},
													},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 176},
											2,
										},
										[]any{alSym("set!"), alSym("do_wait"), 0},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ring"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 48},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("ring"), 0},
										[]any{alSym("=="), alSym("first_act"), 0},
										[]any{alSym("!="), alSym("do_wait"), 0},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("own"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{
														alSym("=="),
														alSym("sid"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72},
													},
													1,
													0,
												},
											},
											[]any{
												alSym("wake"),
												alSym("i64"),
												[]any{
													alSym("call"),
													"rt_acr_uring_inline_poll",
													alSym("sh"),
													alSym("ring"),
													alSym("ns"),
													alSym("own"),
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("wake"), 0},
											[]any{
												alSym("set!"),
												alSym("first_act"),
												[]any{
													alSym("call"),
													"rt_acr_wake_batch_on_worker",
													alSym("w"),
													alSym("wake"),
													alSym("take_first"),
												},
											},
										},
										[]any{alSym("set!"), alSym("do_wait"), 0},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("first_act"), 0},
									[]any{alSym("!="), alSym("do_wait"), 0},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("ev_buf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 1024}}},
										[]any{alSym("ts"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
										[]any{
											alSym("n"),
											alSym("i64"),
											[]any{
												alSym("call"),
												"rt_acr_reactor_epoll_wait",
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 8},
												alSym("ev_buf"),
												alSym("ns"),
												alSym("ts"),
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("n"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_spin_lock", alSym("sh")},
											[]any{
												alSym("let-mv"),
												[]any{[]any{alSym("wake"), alSym("i64")}, []any{alSym("info"), alSym("i64")}},
												[]any{
													alSym("call"),
													"rt_acr_reactor_dispatch_locked",
													alSym("sh"),
													alSym("ev_buf"),
													alSym("n"),
													0,
												},
												[]any{alSym("call-void"), "rt_spin_unlock", alSym("sh")},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("!="), []any{alSym("and"), alSym("info"), 1}, 0},
														[]any{
															alSym("=="),
															alSym("sid"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72},
														},
													},
													[]any{alSym("call-void"), "rt_acr_reactor_evfd_drain", alSym("sh")},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("wake"), 0},
													[]any{
														alSym("set!"),
														alSym("first_act"),
														[]any{
															alSym("call"),
															"rt_acr_wake_batch_on_worker",
															alSym("w"),
															alSym("wake"),
															alSym("take_first"),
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
								[]any{alSym("!="), alSym("blocking"), 0},
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 72, 0},
							},
							[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 88, 0},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("out_act"), 0},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("out_act")},
									0,
									alSym("first_act"),
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_poll_shard",
			[]any{
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("blocking"), alSym("i64")},
				[]any{alSym("timer_dl"), alSym("i64")},
				[]any{alSym("take_first"), alSym("i64")},
				[]any{alSym("out_act"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("tailcall"),
				"rt_acr_reactor_poll_shard_ex",
				alSym("w"),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72},
				alSym("blocking"),
				alSym("timer_dl"),
				alSym("take_first"),
				alSym("out_act"),
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_peer_stalled",
			[]any{
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("sid"), alSym("i64")},
				[]any{alSym("own"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("snap"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{
								alSym("+"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48},
								125440,
							},
							[]any{alSym("shl"), []any{alSym("and"), alSym("sid"), 63}, 4},
						},
					},
					[]any{
						alSym("tk"),
						alSym("i64"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("own")}, 144},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						alSym("tk"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("snap")}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("snap")}, 0, alSym("tk")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("snap")}, 8, 0},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}},
						[]any{
							alSym("t0"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("snap")}, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("t0"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("snap")},
								8,
								[]any{alSym("if"), []any{alSym("<="), alSym("now"), 0}, 1, alSym("now")},
							},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("now"), alSym("t0")},
								[]any{alSym(">="), []any{alSym("-"), alSym("now"), alSym("t0")}, 200000},
							},
							1,
							0,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_steal_poll_peers",
			[]any{
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("take_first"), alSym("i64")},
				[]any{alSym("out_act"), alSym("i64")},
				[]any{alSym("out_dl"), alSym("i64")},
			},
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
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("shs"), 0},
						[]any{alSym("<="), alSym("nsh"), 1},
						[]any{alSym("=="), alSym("warr"), 0},
						[]any{alSym("<="), alSym("nw"), 1},
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("wid"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72},
						},
						[]any{
							alSym("lim"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("<"), alSym("nsh"), alSym("nw")}, alSym("nsh"), alSym("nw")},
						},
						[]any{alSym("now_p"), alSym("i64"), 0},
						[]any{alSym("sid"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("sid"), alSym("lim")},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("sid"), alSym("wid")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("sh"),
										alSym("i64"),
										[]any{alSym("+"), alSym("shs"), []any{alSym("shl"), alSym("sid"), 7}},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym(">"),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 32},
										0,
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("own"),
												alSym("i64"),
												[]any{alSym("+"), alSym("warr"), []any{alSym("*"), alSym("sid"), 192}},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{
													alSym("!="),
													[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("own")}, 176},
													2,
												},
												[]any{
													alSym("!="),
													[]any{alSym("call"), "rt_acr_reactor_peer_stalled", alSym("w"), alSym("sid"), alSym("own")},
													0,
												},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("call-void"),
													"rt_acr_reactor_poll_shard_ex",
													alSym("w"),
													alSym("sid"),
													0,
													0,
													alSym("take_first"),
													alSym("out_act"),
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("!="), alSym("out_act"), 0},
														[]any{
															alSym("!="),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("out_act")}, 0},
															0,
														},
													},
													[]any{alSym("ret")},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("out_dl"), 0},
												[]any{
													alSym(">"),
													[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 32},
													0,
												},
												[]any{
													alSym("or"),
													[]any{
														alSym("!="),
														[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("own")}, 176},
														2,
													},
													[]any{
														alSym("!="),
														[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 80},
														0,
													},
												},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("now_p"), 0},
													[]any{alSym("set!"), alSym("now_p"), []any{alSym("call"), "rt_w1s_now_ns"}},
												},
												[]any{
													alSym("if"),
													[]any{alSym(">"), alSym("now_p"), 0},
													[]any{
														alSym("let*"),
														[]any{
															[]any{
																alSym("sdl"),
																alSym("i64"),
																[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 40},
															},
															[]any{alSym("cap_dl"), alSym("i64"), []any{alSym("+"), alSym("now_p"), 2000000}},
															[]any{
																alSym("want"),
																alSym("i64"),
																[]any{
																	alSym("if"),
																	[]any{
																		alSym("and"),
																		[]any{alSym(">"), alSym("sdl"), alSym("now_p")},
																		[]any{alSym("<"), alSym("sdl"), alSym("cap_dl")},
																	},
																	alSym("sdl"),
																	alSym("cap_dl"),
																},
															},
															[]any{
																alSym("cur_d"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("out_dl")}, 0},
															},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("or"),
																[]any{alSym("=="), alSym("cur_d"), 0},
																[]any{alSym("<"), alSym("want"), alSym("cur_d")},
															},
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("out_dl")}, 0, alSym("want")},
														},
													},
												},
											},
										},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("sid"), []any{alSym("+"), alSym("sid"), 1}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_del_fd",
			[]any{[]any{alSym("fd"), alSym("i64")}, []any{alSym("sync"), alSym("i64")}},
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
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_inited"}},
						0,
					},
					0,
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("sp"), alSym("i64"), []any{alSym("call"), "rt_acr_reactor_lock_home", alSym("fd")}},
					[]any{
						alSym("epfd"),
						alSym("i64"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 8},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("whd"), alSym("i64"), []any{alSym("+"), alSym("sp"), 24}},
						[]any{alSym("wake_head"), alSym("i64"), 0},
						[]any{alSym("moved"), alSym("i64"), 0},
						[]any{
							alSym("ring"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 64},
									0,
								},
								0,
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 48},
							},
						},
						[]any{
							alSym("retire"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{
										alSym("!="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 64},
										0,
									},
									[]any{
										alSym("!="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 48},
										0,
									},
								},
								[]any{alSym("call"), "rt_acr_uring_forget_locked", alSym("sp"), alSym("fd")},
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("retire"), 0},
							[]any{alSym("!="), alSym("ring"), 0},
							[]any{
								alSym("!="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ring")}, 392},
								0,
							},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ring")}, 232},
								0,
							},
							[]any{alSym("!="), []any{alSym("call"), "rt_acr_uring_local_p", alSym("sp")}, 0},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("call"), "rt_acr_uring_submit_locked", alSym("sp"), alSym("ring")},
								0,
							},
							[]any{alSym("set!"), alSym("retire"), 1},
						},
					},
					[]any{alSym("call"), "rt_acr_sys_epoll_ctl", alSym("epfd"), 2, alSym("fd"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("stp"), alSym("i64"), []any{alSym("call"), "rt_acr_reactor_fdst_ptr", alSym("fd")}},
							[]any{
								alSym("st"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("stp"), 0},
									0,
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("stp")}, 0},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("moved"), []any{alSym("and"), alSym("st"), 32}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("stp"), 0},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("stp")},
								0,
								[]any{alSym("trunc"), alSym("i32"), []any{alSym("and"), alSym("st"), -256}},
							},
						},
					},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("c0"), alSym("i64")}, []any{alSym("noff"), alSym("i64")}},
						[]any{alSym("call"), "rt_acr_reactor_fd_iter", alSym("whd"), alSym("fd")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("cur"), alSym("i64"), alSym("c0")}},
							[]any{
								alSym("while"),
								[]any{alSym("!="), alSym("cur"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("nxt"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), alSym("noff")}},
												0,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
											alSym("fd"),
										},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_acr_reactor_unlink_locked", alSym("whd"), alSym("cur")},
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 112},
													1,
												},
												[]any{alSym("call-void"), "rt_acr_uring_cancel_locked", alSym("sp"), alSym("cur"), -9},
												[]any{
													alSym("progn"),
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 48, -9},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("cur")},
														0,
														alSym("wake_head"),
													},
													[]any{alSym("set!"), alSym("wake_head"), alSym("cur")},
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
								},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("hp"), alSym("i64"), []any{alSym("call"), "rt_acr_reactor_fdsh_ptr", alSym("fd")}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("hp"), 0},
							[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hp")}, 0, 0},
						},
					},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("sp")},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("retire"), 0},
						[]any{alSym("call-void"), "rt_acr_uring_retire", alSym("sp")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("wake_head"), 0},
						[]any{alSym("call-void"), "rt_acr_reactor_wake_list", alSym("wake_head")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("sync"), 0},
							[]any{alSym("or"), []any{alSym("!="), alSym("ring"), 0}, []any{alSym("!="), alSym("moved"), 0}},
						},
						[]any{alSym("call-void"), "rt_acr_uring_close_sync", alSym("sp"), alSym("moved"), 1},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_cancel_where",
			[]any{
				[]any{alSym("off"), alSym("i64")},
				[]any{alSym("key"), alSym("i64")},
				[]any{alSym("res"), alSym("i64")},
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
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_inited"}},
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
						alSym("ns"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_nshards"}},
							0,
						},
					},
					[]any{
						alSym("base"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_shard_base"}},
							0,
						},
					},
					[]any{alSym("si"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("and"), []any{alSym(">"), alSym("ns"), 0}, []any{alSym("!="), alSym("base"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("si"), alSym("ns")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("sb"),
									alSym("i64"),
									[]any{alSym("+"), alSym("base"), []any{alSym("shl"), alSym("si"), 7}},
								},
								[]any{alSym("rlk"), alSym("i64"), alSym("sb")},
								[]any{
									alSym("epfd"),
									alSym("i64"),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 8},
								},
								[]any{alSym("whd"), alSym("i64"), []any{alSym("+"), alSym("sb"), 24}},
								[]any{alSym("wake_head"), alSym("i64"), 0},
							},
							[]any{alSym("call-void"), "rt_spin_lock", alSym("rlk")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("cur"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("whd")}, 0},
									},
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
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{
													alSym("=="),
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), alSym("off")}},
														0,
													},
													alSym("key"),
												},
												[]any{
													alSym("and"),
													[]any{alSym("=="), alSym("off"), 64},
													[]any{
														alSym("=="),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 80},
														alSym("key"),
													},
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("wfd"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
													},
												},
												[]any{alSym("call-void"), "rt_acr_reactor_unlink_locked", alSym("whd"), alSym("cur")},
												[]any{
													alSym("if"),
													[]any{
														alSym("!="),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 112},
														0,
													},
													[]any{alSym("call-void"), "rt_acr_uring_cancel_locked", alSym("sb"), alSym("cur"), alSym("res")},
													[]any{
														alSym("progn"),
														[]any{
															alSym("if"),
															[]any{alSym("=="), []any{alSym("call"), "rt_acr_reactor_fd_et_locked", alSym("wfd")}, 0},
															[]any{
																alSym("call-void"),
																"rt_acr_reactor_rearm_or_del_locked",
																alSym("whd"),
																alSym("epfd"),
																alSym("wfd"),
															},
														},
														[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 48, alSym("res")},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("cur")},
															0,
															alSym("wake_head"),
														},
														[]any{alSym("set!"), alSym("wake_head"), alSym("cur")},
													},
												},
											},
										},
										[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
									},
								},
							},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("rlk")},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("wake_head"), 0},
								[]any{alSym("call-void"), "rt_acr_reactor_wake_list", alSym("wake_head")},
							},
						},
						[]any{alSym("set!"), alSym("si"), []any{alSym("+"), alSym("si"), 1}},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("wshs"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_wshards"}},
							0,
						},
					},
					[]any{
						alSym("nwsh"),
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
					[]any{alSym("and"), []any{alSym("!="), alSym("wshs"), 0}, []any{alSym(">"), alSym("nwsh"), 0}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ws"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("ws"), alSym("nwsh")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("sh"),
										alSym("i64"),
										[]any{alSym("+"), alSym("wshs"), []any{alSym("shl"), alSym("ws"), 7}},
									},
									[]any{alSym("wh2"), alSym("i64"), 0},
									[]any{alSym("retire"), alSym("i64"), 0},
								},
								[]any{alSym("call-void"), "rt_spin_lock", alSym("sh")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("swhd"), alSym("i64"), []any{alSym("+"), alSym("sh"), 24}},
										[]any{
											alSym("cur"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("swhd")}, 0},
										},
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
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{
														alSym("=="),
														[]any{
															alSym("load"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), alSym("off")}},
															0,
														},
														alSym("key"),
													},
													[]any{
														alSym("and"),
														[]any{alSym("=="), alSym("off"), 64},
														[]any{
															alSym("=="),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 80},
															alSym("key"),
														},
													},
												},
												[]any{
													alSym("progn"),
													[]any{alSym("call-void"), "rt_acr_reactor_unlink_locked", alSym("swhd"), alSym("cur")},
													[]any{
														alSym("if"),
														[]any{
															alSym("=="),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 112},
															2,
														},
														[]any{
															alSym("let*"),
															[]any{
																[]any{
																	alSym("fd"),
																	alSym("i64"),
																	[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
																},
																[]any{alSym("sp"), alSym("i64"), []any{alSym("call"), "rt_acr_reactor_fdst_ptr", alSym("fd")}},
															},
															[]any{
																alSym("if"),
																[]any{
																	alSym("and"),
																	[]any{alSym("=="), alSym("off"), 40},
																	[]any{
																		alSym("=="),
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 8},
																		0,
																	},
																},
																[]any{
																	alSym("set!"),
																	alSym("retire"),
																	[]any{
																		alSym("or"),
																		alSym("retire"),
																		[]any{alSym("call"), "rt_acr_uring_forget_locked", alSym("sh"), alSym("fd")},
																	},
																},
																[]any{alSym("call-void"), "rt_acr_uring_writer_left_locked", alSym("sh"), alSym("cur")},
															},
														},
													},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 48, alSym("res")},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0, alSym("wh2")},
													[]any{alSym("set!"), alSym("wh2"), alSym("cur")},
												},
											},
											[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
										},
									},
								},
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("sh")},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("retire"), 0},
									[]any{alSym("call-void"), "rt_acr_uring_retire", alSym("sh")},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("wh2"), 0},
									[]any{alSym("call-void"), "rt_acr_reactor_wake_list", alSym("wh2")},
								},
							},
							[]any{alSym("set!"), alSym("ws"), []any{alSym("+"), alSym("ws"), 1}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_cancel_key",
			[]any{[]any{alSym("close_key"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), alSym("close_key"), 0},
				[]any{alSym("call-void"), "rt_acr_reactor_cancel_where", 64, alSym("close_key"), -9},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_cancel_key_fd",
			[]any{[]any{alSym("close_key"), alSym("i64")}, []any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("close_key"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_inited"}},
						0,
					},
					0,
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wp"), alSym("i64"), []any{alSym("call"), "rt_acr_reactor_fdwt_ptr", alSym("fd")}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("wp"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_acr_reactor_cancel_where", 64, alSym("close_key"), -9},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("sp"), alSym("i64"), []any{alSym("call"), "rt_acr_reactor_lock_home", alSym("fd")}},
						[]any{alSym("rlk"), alSym("i64"), alSym("sp")},
						[]any{
							alSym("epfd"),
							alSym("i64"),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 8},
						},
						[]any{alSym("whd"), alSym("i64"), []any{alSym("+"), alSym("sp"), 24}},
						[]any{alSym("wake_head"), alSym("i64"), 0},
						[]any{alSym("hit"), alSym("i64"), 0},
						[]any{alSym("cur"), alSym("i64"), 0},
					},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wp")}, 0},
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
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 120},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 64},
										alSym("close_key"),
									},
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 80},
										alSym("close_key"),
									},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_acr_reactor_unlink_locked", alSym("whd"), alSym("cur")},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 112},
											2,
										},
										[]any{alSym("call-void"), "rt_acr_uring_writer_left_locked", alSym("sp"), alSym("cur")},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 112},
											1,
										},
										[]any{alSym("call-void"), "rt_acr_uring_cancel_locked", alSym("sp"), alSym("cur"), -9},
										[]any{
											alSym("progn"),
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 48, -9},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("cur")},
												0,
												alSym("wake_head"),
											},
											[]any{alSym("set!"), alSym("wake_head"), alSym("cur")},
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 112},
													0,
												},
												[]any{alSym("set!"), alSym("hit"), 1},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("hit"), 0},
							[]any{alSym("=="), []any{alSym("call"), "rt_acr_reactor_fd_et_locked", alSym("fd")}, 0},
						},
						[]any{
							alSym("call-void"),
							"rt_acr_reactor_rearm_or_del_locked",
							alSym("whd"),
							alSym("epfd"),
							alSym("fd"),
						},
					},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("rlk")},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("wake_head"), 0},
						[]any{alSym("call-void"), "rt_acr_reactor_wake_list", alSym("wake_head")},
					},
					[]any{alSym("fence")},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_k2n"}},
								0,
							},
							0,
						},
						[]any{alSym("call-void"), "rt_acr_reactor_cancel_where", 64, alSym("close_key"), -9},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_cancel_actor",
			[]any{[]any{alSym("act"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), alSym("act"), 0},
				[]any{alSym("call-void"), "rt_acr_reactor_cancel_where", 40, alSym("act"), -4},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_expire",
			[]any{[]any{alSym("sb"), alSym("i64")}, []any{alSym("now"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("while"),
				[]any{alSym("=="), 1, 1},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("sb")},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("next"), alSym("i64")}, []any{alSym("wake"), alSym("i64")}},
					[]any{alSym("call"), "rt_acr_reactor_expire_locked", alSym("sb"), alSym("now"), 0},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("wake"), 0},
						[]any{alSym("call-void"), "rt_acr_reactor_wake_list", alSym("wake")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("next"), 0},
							[]any{alSym(">"), alSym("next"), alSym("now")},
						},
						[]any{alSym("ret"), alSym("next")},
					},
				},
			},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_cache_edge_locked",
			[]any{
				[]any{alSym("sp"), alSym("i64")},
				[]any{alSym("rev"), alSym("i64")},
				[]any{alSym("taken"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("rev"), 8219}, 0},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("e1"),
							alSym("i64"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("sp")}, 4},
							},
						},
					},
					[]any{
						alSym("store-rel"),
						alSym("i32"),
						[]any{alSym("i64->ptr"), alSym("sp")},
						4,
						[]any{
							alSym("trunc"),
							alSym("i32"),
							[]any{
								alSym("or"),
								[]any{
									alSym("or"),
									[]any{alSym("and"), []any{alSym("+"), alSym("e1"), 1}, 2147483647},
									[]any{alSym("and"), alSym("e1"), 2147483648},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("rev"), 8218}, 0},
									2147483648,
									0,
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("store"),
				alSym("i32"),
				[]any{alSym("i64->ptr"), alSym("sp")},
				0,
				[]any{
					alSym("trunc"),
					alSym("i32"),
					[]any{
						alSym("or"),
						[]any{
							alSym("or"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("taken"), 0},
								[]any{alSym("and"), alSym("rev"), 24},
								0,
							},
						},
						[]any{
							alSym("and"),
							[]any{alSym("and"), alSym("rev"), 5},
							[]any{alSym("xor"), alSym("taken"), -1},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_dispatch_locked",
			[]any{
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("ev_buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("wake0"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("epfd"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 8},
					},
					[]any{alSym("whd"), alSym("i64"), []any{alSym("+"), alSym("sb"), 24}},
					[]any{
						alSym("stride"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, 12, 16},
					},
					[]any{
						alSym("data_off"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, 4, 8},
					},
					[]any{
						alSym("tbl"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_fdst"}},
							0,
						},
					},
					[]any{
						alSym("owner"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 64},
					},
					[]any{alSym("w_ready"), alSym("i64"), alSym("wake0")},
					[]any{alSym("drain"), alSym("i64"), 0},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("ep"),
								alSym("i64"),
								[]any{alSym("+"), alSym("ev_buf"), []any{alSym("*"), alSym("i"), alSym("stride")}},
							},
							[]any{
								alSym("rev"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("ep")}, 0},
									},
									4294967295,
								},
							},
							[]any{
								alSym("dat"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, alSym("data_off")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("dat"), 0},
							[]any{alSym("set!"), alSym("drain"), 1},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("wfd"),
										alSym("i64"),
										[]any{alSym("-"), []any{alSym("and"), alSym("dat"), 4294967295}, 1},
									},
									[]any{
										alSym("slot"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("u<"), alSym("wfd"), 65536},
											[]any{alSym("+"), alSym("tbl"), []any{alSym("shl"), alSym("wfd"), 6}},
											0,
										},
									},
									[]any{
										alSym("tag"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("slot"), 0},
											0,
											[]any{
												alSym("and"),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 16},
												255,
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym(">"), alSym("dat"), 0},
										[]any{alSym(">="), alSym("wfd"), 0},
										[]any{alSym("=="), alSym("tag"), alSym("owner")},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("egen"), alSym("i64"), []any{alSym("shr"), alSym("dat"), 32}},
											[]any{alSym("sp"), alSym("i64"), alSym("slot")},
											[]any{
												alSym("st"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("sp"), 0},
													0,
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
													},
												},
											},
											[]any{alSym("et"), alSym("i64"), []any{alSym("and"), alSym("st"), 128}},
											[]any{alSym("taken"), alSym("i64"), 0},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("et"), 0},
												[]any{alSym("=="), alSym("egen"), []any{alSym("shr"), alSym("st"), 8}},
												[]any{alSym(">="), alSym("egen"), 1073741824},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("c2"),
														alSym("i64"),
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("slot"), 0},
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("whd")}, 0},
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 8},
														},
													},
													[]any{
														alSym("noff"),
														alSym("i64"),
														[]any{alSym("if"), []any{alSym("=="), alSym("slot"), 0}, 0, 120},
													},
												},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("matched"), alSym("i64"), 0}},
													[]any{
														alSym("while"),
														[]any{alSym("!="), alSym("c2"), 0},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("n2"),
																	alSym("i64"),
																	[]any{
																		alSym("load"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("c2"), alSym("noff")}},
																		0,
																	},
																},
															},
															[]any{
																alSym("if"),
																[]any{
																	alSym("and"),
																	[]any{
																		alSym("=="),
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c2")}, 16},
																		alSym("wfd"),
																	},
																	[]any{
																		alSym("=="),
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c2")}, 112},
																		0,
																	},
																	[]any{
																		alSym("or"),
																		[]any{alSym("!="), alSym("et"), 0},
																		[]any{
																			alSym("=="),
																			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c2")}, 136},
																			alSym("egen"),
																		},
																	},
																},
																[]any{
																	alSym("let"),
																	[]any{
																		[]any{
																			alSym("em"),
																			alSym("i64"),
																			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c2")}, 24},
																		},
																	},
																	[]any{alSym("set!"), alSym("matched"), 1},
																	[]any{
																		alSym("if"),
																		[]any{
																			alSym("or"),
																			[]any{alSym("!="), []any{alSym("and"), alSym("em"), alSym("rev")}, 0},
																			[]any{alSym("!="), []any{alSym("and"), alSym("rev"), 24}, 0},
																			[]any{
																				alSym("and"),
																				[]any{alSym("!="), []any{alSym("and"), alSym("em"), 1}, 0},
																				[]any{alSym("!="), []any{alSym("and"), alSym("rev"), 8192}, 0},
																			},
																		},
																		[]any{
																			alSym("progn"),
																			[]any{alSym("set!"), alSym("taken"), []any{alSym("or"), alSym("taken"), alSym("em")}},
																			[]any{alSym("call-void"), "rt_acr_reactor_unlink_locked", alSym("whd"), alSym("c2")},
																			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c2")}, 48, alSym("rev")},
																			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c2")}, 0, alSym("w_ready")},
																			[]any{alSym("set!"), alSym("w_ready"), alSym("c2")},
																		},
																	},
																},
															},
															[]any{alSym("set!"), alSym("c2"), alSym("n2")},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("!="), alSym("et"), 0},
															[]any{alSym("!="), []any{alSym("and"), alSym("rev"), 8219}, 0},
														},
														[]any{
															alSym("let*"),
															[]any{
																[]any{alSym("epp"), alSym("i64"), []any{alSym("+"), alSym("slot"), 4}},
																[]any{
																	alSym("e1"),
																	alSym("i64"),
																	[]any{
																		alSym("zext"),
																		alSym("i64"),
																		[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("epp")}, 0},
																	},
																},
															},
															[]any{
																alSym("store-rel"),
																alSym("i32"),
																[]any{alSym("i64->ptr"), alSym("epp")},
																0,
																[]any{
																	alSym("trunc"),
																	alSym("i32"),
																	[]any{
																		alSym("or"),
																		[]any{
																			alSym("or"),
																			[]any{alSym("and"), []any{alSym("+"), alSym("e1"), 1}, 2147483647},
																			[]any{alSym("and"), alSym("e1"), 2147483648},
																		},
																		[]any{
																			alSym("if"),
																			[]any{alSym("!="), []any{alSym("and"), alSym("rev"), 8218}, 0},
																			2147483648,
																			0,
																		},
																	},
																},
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("et"), 0},
														[]any{
															alSym("store"),
															alSym("i32"),
															[]any{alSym("i64->ptr"), alSym("sp")},
															0,
															[]any{
																alSym("trunc"),
																alSym("i32"),
																[]any{
																	alSym("or"),
																	[]any{
																		alSym("or"),
																		alSym("st"),
																		[]any{
																			alSym("if"),
																			[]any{alSym("=="), alSym("taken"), 0},
																			[]any{alSym("and"), alSym("rev"), 24},
																			0,
																		},
																	},
																	[]any{
																		alSym("and"),
																		[]any{alSym("and"), alSym("rev"), 5},
																		[]any{alSym("xor"), alSym("taken"), -1},
																	},
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("matched"), 0},
															[]any{
																alSym("call-void"),
																"rt_acr_reactor_rearm_or_del_locked",
																alSym("whd"),
																alSym("epfd"),
																alSym("wfd"),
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
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), alSym("w_ready"), alSym("drain")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_dispatch",
			[]any{
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("ev_buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("call-void"), "rt_spin_lock", alSym("sb")},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("wake"), alSym("i64")}, []any{alSym("info"), alSym("i64")}},
				[]any{
					alSym("call"),
					"rt_acr_reactor_dispatch_locked",
					alSym("sb"),
					alSym("ev_buf"),
					alSym("n"),
					0,
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("wake"), 0},
					[]any{alSym("call-void"), "rt_acr_reactor_wake_list", alSym("wake")},
				},
				[]any{alSym("ret"), alSym("info")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_entry",
			[]any{[]any{alSym("sb"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("epfd"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 8},
					},
					[]any{alSym("ev_buf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 1024}}},
					[]any{alSym("ts"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
					[]any{alSym("need_drain"), alSym("i64"), 0},
					[]any{alSym("spin"), alSym("i64"), 0},
					[]any{
						alSym("rspin"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_rspin"}},
							0,
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("impl"),
						[]any{
							alSym("acr-lib"),
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_lib_stopping"}},
										0,
									},
									0,
								},
								[]any{alSym("break")},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("need_drain"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_acr_reactor_evfd_drain", alSym("sb")},
							[]any{alSym("set!"), alSym("need_drain"), 0},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("next"),
								alSym("i64"),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 32},
							},
							[]any{
								alSym("now"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("next"), 0},
									0,
									[]any{alSym("call"), "rt_w1s_now_ns"},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("next"), 0},
								[]any{
									alSym("or"),
									[]any{alSym("<"), alSym("now"), 0},
									[]any{alSym("<="), alSym("next"), alSym("now")},
								},
							},
							[]any{
								alSym("set!"),
								alSym("next"),
								[]any{
									alSym("call"),
									"rt_acr_reactor_expire",
									alSym("sb"),
									[]any{alSym("if"), []any{alSym("<"), alSym("now"), 0}, 9223372036854775807, alSym("now")},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("ns"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("spin"), 0},
										0,
										[]any{alSym("call"), "rt_acr_reactor_timeout_ns", alSym("next"), alSym("now")},
									},
								},
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_acr_reactor_epoll_wait",
										alSym("epfd"),
										alSym("ev_buf"),
										alSym("ns"),
										alSym("ts"),
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("and"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("!="), alSym("n"), -4}},
								[]any{
									alSym("progn"),
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts")}, 0, 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts")}, 8, 1000000},
									[]any{alSym("sys-void"), alSym("nanosleep"), alSym("ts"), 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("n"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("set!"),
										alSym("need_drain"),
										[]any{
											alSym("and"),
											[]any{alSym("call"), "rt_acr_reactor_dispatch", alSym("sb"), alSym("ev_buf"), alSym("n")},
											1,
										},
									},
									[]any{alSym("set!"), alSym("spin"), alSym("rspin")},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("spin"), 0},
									[]any{alSym("set!"), alSym("spin"), []any{alSym("-"), alSym("spin"), 1}},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_ensure",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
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
				[]any{alSym("ret")},
			},
			[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_reactor_init_lock"}}},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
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
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("uring_req"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_acr_parse_env_u64",
								[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_uring"}},
								19,
								0,
								0,
								1,
							},
						},
						[]any{
							alSym("explicit_n"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_acr_parse_env_u64",
								[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_reactors"}},
								19,
								0,
								1,
								16,
							},
						},
						[]any{
							alSym("sim_on"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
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
									[]any{alSym("!="), []any{alSym("call"), "rt_acr_parse_sim_seed"}, 0},
								},
								1,
								0,
							},
						},
						[]any{
							alSym("inline_ring"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("uring_req"), 0},
									[]any{alSym("=="), alSym("explicit_n"), 0},
									[]any{alSym("=="), alSym("sim_on"), 0},
								},
								[]any{alSym("call"), "rt_acr_uring_choose_mode"},
								0,
							},
						},
						[]any{
							alSym("nshards"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("explicit_n"), 0},
								alSym("explicit_n"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("uring_req"), 0},
										[]any{alSym("=="), alSym("inline_ring"), 0},
									},
									4,
									1,
								},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("shards"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 4096, 3, 34, -1, 0}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<="), alSym("shards"), 0},
								[]any{alSym("u>"), alSym("shards"), -4096},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_reactor_init_err"}},
								[]any{alSym("ret")},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("fst"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 4194304, 3, 34, -1, 0}}},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<="), alSym("fst"), 0}, []any{alSym("u>"), alSym("fst"), -4096}},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("munmap"), alSym("shards"), 4096},
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_reactor_init_err"}},
									[]any{alSym("ret")},
								},
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_fdst"}},
								0,
								alSym("fst"),
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("rspin_n"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_acr_parse_env_u64",
											[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_rspin"}},
											23,
											0,
											0,
											4096,
										},
									},
								},
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_rspin"}},
									0,
									alSym("rspin_n"),
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("si"), alSym("i64"), 0},
									[]any{alSym("ev_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("si"), alSym("nshards")},
									[]any{
										alSym("impl"),
										[]any{
											alSym("apple"),
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("sb"),
														alSym("i64"),
														[]any{alSym("+"), alSym("shards"), []any{alSym("shl"), alSym("si"), 7}},
													},
													[]any{alSym("epfd"), alSym("i64"), []any{alSym("call"), "rt_acr_sys_epoll_create1", 524288}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("<"), alSym("epfd"), 0},
													[]any{
														alSym("progn"),
														[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
														[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_reactor_init_err"}},
														[]any{alSym("ret")},
													},
												},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 8, alSym("epfd")},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 16, -1},
											},
										},
										[]any{
											alSym("portable"),
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("sb"),
														alSym("i64"),
														[]any{alSym("+"), alSym("shards"), []any{alSym("shl"), alSym("si"), 7}},
													},
													[]any{alSym("epfd"), alSym("i64"), []any{alSym("call"), "rt_acr_sys_epoll_create1", 524288}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("<"), alSym("epfd"), 0},
													[]any{
														alSym("progn"),
														[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
														[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_reactor_init_err"}},
														[]any{alSym("ret")},
													},
												},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("evfd"), alSym("i64"), []any{alSym("call"), "rt_acr_sys_eventfd2", 0, 526336}}},
													[]any{
														alSym("if"),
														[]any{alSym("<"), alSym("evfd"), 0},
														[]any{
															alSym("progn"),
															[]any{alSym("sys-void"), alSym("close"), alSym("epfd")},
															[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
															[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_reactor_init_err"}},
															[]any{alSym("ret")},
														},
													},
													[]any{alSym("call-void"), "rt_acr_reactor_pack_ev", alSym("ev_i"), 1, 0},
													[]any{
														alSym("if"),
														[]any{
															alSym("<"),
															[]any{alSym("call"), "rt_acr_sys_epoll_ctl", alSym("epfd"), 1, alSym("evfd"), alSym("ev_i")},
															0,
														},
														[]any{
															alSym("progn"),
															[]any{alSym("sys-void"), alSym("close"), alSym("evfd")},
															[]any{alSym("sys-void"), alSym("close"), alSym("epfd")},
															[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
															[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_reactor_init_err"}},
															[]any{alSym("ret")},
														},
													},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 8, alSym("epfd")},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 16, alSym("evfd")},
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("si"), []any{alSym("+"), alSym("si"), 1}},
								},
								[]any{
									alSym("impl"),
									[]any{alSym("apple"), []any{alSym("progn")}},
									[]any{alSym("android"), []any{alSym("progn")}},
									[]any{
										alSym("portable"),
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("uring_req"), 0},
												[]any{alSym("=="), alSym("inline_ring"), 0},
											},
											[]any{alSym("call-void"), "rt_acr_uring_init_shards", alSym("shards"), alSym("nshards")},
										},
									},
								},
								[]any{alSym("set!"), alSym("si"), 0},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("si"), alSym("nshards")},
									[]any{
										alSym("impl"),
										[]any{
											alSym("apple"),
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("sb"),
														alSym("i64"),
														[]any{alSym("+"), alSym("shards"), []any{alSym("shl"), alSym("si"), 7}},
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
														[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
														[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_reactor_init_err"}},
														[]any{alSym("ret")},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("<"),
														[]any{
															alSym("call"),
															"rt_pal_thread_spawn_tc",
															[]any{alSym("sym-addr"), "rt_acr_reactor_entry"},
															alSym("sb"),
															alSym("tc"),
															alSym("tid_out"),
														},
														0,
													},
													[]any{
														alSym("progn"),
														[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
														[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
														[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_reactor_init_err"}},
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
														alSym("sb"),
														alSym("i64"),
														[]any{alSym("+"), alSym("shards"), []any{alSym("shl"), alSym("si"), 7}},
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
														[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
														[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_reactor_init_err"}},
														[]any{alSym("ret")},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("<"),
														[]any{
															alSym("call"),
															"rt_pal_thread_spawn_tc",
															[]any{alSym("sym-addr"), "rt_acr_reactor_entry"},
															alSym("sb"),
															alSym("tc"),
															alSym("tid_out"),
														},
														0,
													},
													[]any{
														alSym("progn"),
														[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
														[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
														[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_reactor_init_err"}},
														[]any{alSym("ret")},
													},
												},
											},
										},
										[]any{
											alSym("portable"),
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("sb"),
														alSym("i64"),
														[]any{alSym("+"), alSym("shards"), []any{alSym("shl"), alSym("si"), 7}},
													},
													[]any{alSym("stk"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 524288, 3, 34, -1, 0}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("or"), []any{alSym("<="), alSym("stk"), 0}, []any{alSym("u>"), alSym("stk"), -4096}},
													[]any{
														alSym("progn"),
														[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
														[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_reactor_init_err"}},
														[]any{alSym("ret")},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("<"), []any{alSym("sys"), alSym("mprotect"), alSym("stk"), 4096, 0}, 0},
													[]any{
														alSym("progn"),
														[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 524288},
														[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
														[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_reactor_init_err"}},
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
																[]any{alSym("+"), alSym("stk"), 65536},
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
															[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 524288},
															[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
															[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_reactor_init_err"}},
															[]any{alSym("ret")},
														},
													},
													[]any{
														alSym("let*"),
														[]any{
															[]any{
																alSym("ring"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 40},
															},
															[]any{
																alSym("entry"),
																alSym("i64"),
																[]any{
																	alSym("if"),
																	[]any{alSym("=="), alSym("ring"), 0},
																	[]any{alSym("sym-addr"), "rt_acr_reactor_entry"},
																	[]any{alSym("sym-addr"), "rt_acr_uring_entry"},
																},
															},
															[]any{
																alSym("tid"),
																alSym("i64"),
																[]any{
																	alSym("call"),
																	"rt_clone_thread",
																	alSym("entry"),
																	alSym("sb"),
																	[]any{alSym("+"), alSym("stk"), 524272},
																	alSym("tc"),
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("<"), alSym("tid"), 0},
															[]any{
																alSym("progn"),
																[]any{
																	alSym("if"),
																	[]any{alSym("!="), alSym("ring"), 0},
																	[]any{alSym("call-void"), "rt_acr_uring_dispose", alSym("ring")},
																},
																[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
																[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 524288},
																[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
																[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_reactor_init_err"}},
																[]any{alSym("ret")},
															},
														},
													},
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("si"), []any{alSym("+"), alSym("si"), 1}},
								},
								[]any{
									alSym("impl"),
									[]any{alSym("apple"), []any{alSym("progn")}},
									[]any{
										alSym("portable"),
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("=="), alSym("sim_on"), 0},
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("shards")}, 40},
													0,
												},
											},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("nw0"),
														alSym("i64"),
														[]any{
															alSym("load-acq"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nworkers"}},
															0,
														},
													},
													[]any{
														alSym("ncpu_r"),
														alSym("i64"),
														[]any{
															alSym("if"),
															[]any{alSym(">"), alSym("nw0"), 0},
															alSym("nw0"),
															[]any{alSym("call"), "rt_w2p_count_online_cpus"},
														},
													},
													[]any{
														alSym("def_wr"),
														alSym("i64"),
														[]any{
															alSym("if"),
															[]any{alSym("<="), alSym("ncpu_r"), 0},
															1,
															[]any{alSym("if"), []any{alSym(">"), alSym("ncpu_r"), 4}, 4, alSym("ncpu_r")},
														},
													},
													[]any{
														alSym("nw_sh"),
														alSym("i64"),
														[]any{
															alSym("if"),
															[]any{alSym(">"), alSym("nw0"), 0},
															alSym("nw0"),
															[]any{
																alSym("call"),
																"rt_acr_parse_env_u64",
																[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_r_env_workers"}},
																18,
																alSym("def_wr"),
																1,
																64,
															},
														},
													},
													[]any{
														alSym("wbytes"),
														alSym("i64"),
														[]any{alSym("and"), []any{alSym("+"), []any{alSym("shl"), alSym("nw_sh"), 7}, 4095}, -4096},
													},
													[]any{
														alSym("wshs"),
														alSym("i64"),
														[]any{alSym("sys"), alSym("mmap"), 0, alSym("wbytes"), 3, 34, -1, 0},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym(">"), alSym("wshs"), 0},
														[]any{alSym("u<="), alSym("wshs"), -4096},
													},
													[]any{
														alSym("let"),
														[]any{[]any{alSym("wi"), alSym("i64"), 0}, []any{alSym("ok_w"), alSym("i64"), 1}},
														[]any{
															alSym("while"),
															[]any{alSym("<"), alSym("wi"), alSym("nw_sh")},
															[]any{
																alSym("let*"),
																[]any{
																	[]any{
																		alSym("wsh"),
																		alSym("i64"),
																		[]any{alSym("+"), alSym("wshs"), []any{alSym("shl"), alSym("wi"), 7}},
																	},
																	[]any{alSym("wep"), alSym("i64"), []any{alSym("call"), "rt_acr_sys_epoll_create1", 524288}},
																	[]any{
																		alSym("wev"),
																		alSym("i64"),
																		[]any{
																			alSym("if"),
																			[]any{alSym(">="), alSym("wep"), 0},
																			[]any{alSym("call"), "rt_acr_sys_eventfd2", 0, 526336},
																			-1,
																		},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("or"), []any{alSym("<"), alSym("wep"), 0}, []any{alSym("<"), alSym("wev"), 0}},
																	[]any{
																		alSym("progn"),
																		[]any{
																			alSym("if"),
																			[]any{alSym(">="), alSym("wep"), 0},
																			[]any{alSym("sys-void"), alSym("close"), alSym("wep")},
																		},
																		[]any{alSym("set!"), alSym("ok_w"), 0},
																		[]any{alSym("break")},
																	},
																},
																[]any{alSym("call-void"), "rt_acr_reactor_pack_ev", alSym("ev_i"), 1, 0},
																[]any{
																	alSym("if"),
																	[]any{
																		alSym("<"),
																		[]any{alSym("call"), "rt_acr_sys_epoll_ctl", alSym("wep"), 1, alSym("wev"), alSym("ev_i")},
																		0,
																	},
																	[]any{
																		alSym("progn"),
																		[]any{alSym("sys-void"), alSym("close"), alSym("wev")},
																		[]any{alSym("sys-void"), alSym("close"), alSym("wep")},
																		[]any{alSym("set!"), alSym("ok_w"), 0},
																		[]any{alSym("break")},
																	},
																},
																[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wsh")}, 8, alSym("wep")},
																[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wsh")}, 16, alSym("wev")},
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), alSym("wsh")},
																	64,
																	[]any{alSym("+"), alSym("wi"), 1},
																},
															},
															[]any{alSym("set!"), alSym("wi"), []any{alSym("+"), alSym("wi"), 1}},
														},
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("ok_w"), 0},
															[]any{
																alSym("progn"),
																[]any{
																	alSym("if"),
																	[]any{alSym("!="), alSym("inline_ring"), 0},
																	[]any{
																		alSym("let"),
																		[]any{[]any{alSym("ri"), alSym("i64"), 0}},
																		[]any{
																			alSym("while"),
																			[]any{alSym("<"), alSym("ri"), alSym("nw_sh")},
																			[]any{
																				alSym("let"),
																				[]any{
																					[]any{
																						alSym("ring"),
																						alSym("i64"),
																						[]any{alSym("call"), "rt_acr_uring_open", 1, []any{alSym("-"), alSym("inline_ring"), 1}},
																					},
																				},
																				[]any{
																					alSym("store"),
																					alSym("i64"),
																					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wshs"), []any{alSym("shl"), alSym("ri"), 7}}},
																					48,
																					alSym("ring"),
																				},
																			},
																			[]any{alSym("set!"), alSym("ri"), []any{alSym("+"), alSym("ri"), 1}},
																		},
																	},
																},
																[]any{
																	alSym("store-rel"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_nwshards"}},
																	0,
																	alSym("nw_sh"),
																},
																[]any{
																	alSym("store-rel"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_wshards"}},
																	0,
																	alSym("wshs"),
																},
															},
															[]any{
																alSym("let"),
																[]any{[]any{alSym("ci"), alSym("i64"), 0}},
																[]any{
																	alSym("while"),
																	[]any{alSym("<"), alSym("ci"), alSym("wi")},
																	[]any{
																		alSym("let"),
																		[]any{
																			[]any{
																				alSym("wsh"),
																				alSym("i64"),
																				[]any{alSym("+"), alSym("wshs"), []any{alSym("shl"), alSym("ci"), 7}},
																			},
																		},
																		[]any{
																			alSym("sys-void"),
																			alSym("close"),
																			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wsh")}, 16},
																		},
																		[]any{
																			alSym("sys-void"),
																			alSym("close"),
																			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wsh")}, 8},
																		},
																	},
																	[]any{alSym("set!"), alSym("ci"), []any{alSym("+"), alSym("ci"), 1}},
																},
																[]any{alSym("sys-void"), alSym("munmap"), alSym("wshs"), alSym("wbytes")},
															},
														},
													},
												},
											},
										},
									},
								},
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_nshards"}},
									0,
									alSym("nshards"),
								},
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_shard_base"}},
									0,
									alSym("shards"),
								},
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_inited"}},
									0,
									1,
								},
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_test_stat",
			[]any{[]any{alSym("which"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("which"), 5},
				[]any{alSym("tailcall"), "rt_acr_uring_probe_multi"},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("which"), 8},
				[]any{
					alSym("ret"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_uring_eexist"}},
						0,
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("u>"), alSym("which"), 13},
					[]any{
						alSym("=="),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_inited"}},
							0,
						},
						0,
					},
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("ws"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_wshards"}},
							0,
						},
					},
					[]any{
						alSym("nw"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_nwshards"}},
							0,
						},
					},
					[]any{alSym("i"), alSym("i64"), 0},
					[]any{alSym("n"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("ws"), 0},
						[]any{alSym("<"), alSym("i"), alSym("nw")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sb"),
								alSym("i64"),
								[]any{alSym("+"), alSym("ws"), []any{alSym("shl"), alSym("i"), 7}},
							},
						},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("sb")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("r"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 48},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("r"), 0},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("=="), alSym("which"), 7},
										[]any{alSym("=="), alSym("which"), 11},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{
												alSym("!="),
												[]any{
													alSym("and"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 240},
													8192,
												},
												0,
											},
											[]any{
												alSym("or"),
												[]any{alSym("=="), alSym("which"), 7},
												[]any{
													alSym("!="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 232},
													0,
												},
											},
										},
										[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">="), alSym("which"), 9},
										[]any{
											alSym("set!"),
											alSym("n"),
											[]any{
												alSym("+"),
												alSym("n"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("r")},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("which"), 12},
														264,
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("which"), 13},
															312,
															[]any{alSym("+"), 248, []any{alSym("shl"), []any{alSym("-"), alSym("which"), 9}, 3}},
														},
													},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">="), alSym("which"), 4},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("sp"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 184},
													},
												},
												[]any{
													alSym("while"),
													[]any{alSym("!="), alSym("sp"), 0},
													[]any{
														alSym("if"),
														[]any{
															alSym("or"),
															[]any{alSym("=="), alSym("which"), 4},
															[]any{
																alSym("!="),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 56},
																0,
															},
														},
														[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
													},
													[]any{
														alSym("set!"),
														alSym("sp"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 40},
													},
												},
											},
											[]any{
												alSym("set!"),
												alSym("n"),
												[]any{
													alSym("+"),
													alSym("n"),
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("which"), 0},
														1,
														[]any{
															alSym("load"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("r")},
															[]any{alSym("+"), 184, []any{alSym("shl"), alSym("which"), 3}},
														},
													},
												},
											},
										},
									},
								},
							},
						},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), alSym("n")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_shards",
			nil,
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
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_inited"}},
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
						alSym("base"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_shard_base"}},
							0,
						},
					},
					[]any{
						alSym("ns"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_nshards"}},
							0,
						},
					},
					[]any{alSym("i"), alSym("i64"), 0},
					[]any{alSym("n"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("ns")},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("base"), []any{alSym("shl"), alSym("i"), 7}}},
								40,
							},
							0,
						},
						[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("ws"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_wshards"}},
								0,
							},
						},
						[]any{
							alSym("nw"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_nwshards"}},
								0,
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), 0},
					[]any{
						alSym("while"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("ws"), 0},
							[]any{alSym("<"), alSym("i"), alSym("nw")},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), []any{alSym("shl"), alSym("i"), 7}}},
									48,
								},
								0,
							},
							[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), alSym("n")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_wait_fd_key",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("events_mask"), alSym("i64")},
				[]any{alSym("timeout_ms"), alSym("i64")},
				[]any{alSym("close_key"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), -9}},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("timeout_ms"), 0},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("pfd"), alSym("ptr"), []any{alSym("alloca"), 8}},
						[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("pfd"),
						0,
						[]any{alSym("trunc"), alSym("i32"), alSym("fd")},
					},
					[]any{
						alSym("store"),
						alSym("i16"),
						alSym("pfd"),
						4,
						[]any{alSym("trunc"), alSym("i16"), alSym("events_mask")},
					},
					[]any{alSym("store"), alSym("i16"), alSym("pfd"), 6, []any{alSym("trunc"), alSym("i16"), 0}},
					[]any{alSym("store"), alSym("i64"), alSym("ts"), 0, 0},
					[]any{alSym("store"), alSym("i64"), alSym("ts"), 8, 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("prc"),
								alSym("i64"),
								[]any{
									alSym("sys"),
									alSym("ppoll"),
									[]any{alSym("ptr->i64"), alSym("pfd")},
									1,
									[]any{alSym("ptr->i64"), alSym("ts")},
									0,
									8,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("prc"), 0},
							[]any{
								alSym("ret"),
								[]any{
									alSym("and"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("pfd"), 6}},
									65535,
								},
							},
							[]any{alSym("ret"), alSym("prc")},
						},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("dl"), alSym("i64"), 0}},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("timeout_ms"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
						[]any{alSym("if"), []any{alSym("<"), alSym("now"), 0}, []any{alSym("ret"), alSym("now")}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("tc"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("timeout_ms"), 86400000},
										86400000,
										alSym("timeout_ms"),
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("dl"),
								[]any{alSym("+"), alSym("now"), []any{alSym("*"), alSym("tc"), 1000000}},
							},
						},
					},
				},
				[]any{
					alSym("tailcall"),
					"rt_acr_reactor_wait_impl",
					alSym("fd"),
					alSym("events_mask"),
					alSym("dl"),
					alSym("close_key"),
					0,
					0,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_wait_fd_dl",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("events_mask"), alSym("i64")},
				[]any{alSym("dl_ns"), alSym("i64")},
				[]any{alSym("close_key"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), -9}},
			[]any{
				alSym("tailcall"),
				"rt_acr_reactor_wait_impl",
				alSym("fd"),
				alSym("events_mask"),
				[]any{alSym("if"), []any{alSym("<"), alSym("dl_ns"), 0}, 0, alSym("dl_ns")},
				alSym("close_key"),
				0,
				1,
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_wait_fd_tok",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("events_mask"), alSym("i64")},
				[]any{alSym("dl_ns"), alSym("i64")},
				[]any{alSym("close_key"), alSym("i64")},
				[]any{alSym("dtok"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), -9}},
			[]any{
				alSym("tailcall"),
				"rt_acr_reactor_wait_impl",
				alSym("fd"),
				alSym("events_mask"),
				[]any{alSym("if"), []any{alSym("<"), alSym("dl_ns"), 0}, 0, alSym("dl_ns")},
				alSym("close_key"),
				0,
				[]any{alSym("or"), 1, []any{alSym("shl"), alSym("dtok"), 1}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_wait_fd_rel",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("events_mask"), alSym("i64")},
				[]any{alSym("rel_p"), alSym("i64")},
				[]any{alSym("close_key"), alSym("i64")},
				[]any{alSym("dtok"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), -9}},
			[]any{
				alSym("tailcall"),
				"rt_acr_reactor_wait_impl",
				alSym("fd"),
				alSym("events_mask"),
				[]any{alSym("-"), 0, alSym("rel_p")},
				alSym("close_key"),
				0,
				[]any{alSym("or"), 1, []any{alSym("shl"), alSym("dtok"), 1}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_wait_op",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("events_mask"), alSym("i64")},
				[]any{alSym("deadline"), alSym("i64")},
				[]any{alSym("tmo_ms"), alSym("i64")},
				[]any{alSym("close_key"), alSym("i64")},
				[]any{alSym("key2"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("<"), alSym("fd"), 0},
				[]any{alSym("ret"), -9, alSym("deadline")},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), alSym("tmo_ms"), 0},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("r0"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_acr_reactor_wait_impl",
								alSym("fd"),
								alSym("events_mask"),
								0,
								alSym("close_key"),
								alSym("key2"),
								1,
							},
						},
					},
					[]any{alSym("ret"), alSym("r0"), alSym("deadline")},
				},
			},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("d2"), alSym("i64")}, []any{alSym("w2"), alSym("i64")}},
				[]any{alSym("call"), "rt_acr_net_wait_dl", alSym("deadline"), alSym("tmo_ms")},
				[]any{alSym("if"), []any{alSym("<"), alSym("w2"), 0}, []any{alSym("ret"), 0, alSym("deadline")}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("r2"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_acr_reactor_wait_impl",
								alSym("fd"),
								alSym("events_mask"),
								alSym("w2"),
								alSym("close_key"),
								alSym("key2"),
								1,
							},
						},
					},
					[]any{alSym("ret"), alSym("r2"), alSym("d2")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_epoll_link_locked",
			[]any{
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("w"), alSym("i64")},
				[]any{alSym("persist"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("epfd"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 8},
					},
					[]any{alSym("whd"), alSym("i64"), []any{alSym("+"), alSym("sb"), 24}},
					[]any{
						alSym("fd"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 16},
					},
					[]any{
						alSym("events"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 24},
					},
					[]any{alSym("ev"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), alSym("persist"), 0},
						[]any{alSym("!="), []any{alSym("call"), "rt_acr_reactor_fd_et_locked", alSym("fd")}, 0},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("sp"), alSym("i64"), []any{alSym("call"), "rt_acr_reactor_fdst_ptr", alSym("fd")}},
							[]any{
								alSym("st"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sp"), 0},
									0,
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
									},
								},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("sp"), 0}, []any{alSym("ret"), -9}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("st"), 128}, 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("g1"),
										alSym("i64"),
										[]any{alSym("and"), []any{alSym("+"), []any{alSym("shr"), alSym("st"), 8}, 1}, 16777215},
									},
									[]any{
										alSym("gen"),
										alSym("i64"),
										[]any{alSym("if"), []any{alSym("=="), alSym("g1"), 0}, 1, alSym("g1")},
									},
								},
								[]any{
									alSym("call-void"),
									"rt_acr_reactor_pack_ev",
									alSym("ev"),
									2147491847,
									[]any{alSym("or"), []any{alSym("shl"), alSym("gen"), 32}, []any{alSym("+"), alSym("fd"), 1}},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rc"),
											alSym("i64"),
											[]any{alSym("call"), "rt_acr_sys_epoll_ctl", alSym("epfd"), 1, alSym("fd"), alSym("ev")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("rc"), -17},
										[]any{
											alSym("set!"),
											alSym("rc"),
											[]any{alSym("call"), "rt_acr_sys_epoll_ctl", alSym("epfd"), 3, alSym("fd"), alSym("ev")},
										},
									},
									[]any{alSym("if"), []any{alSym("<"), alSym("rc"), 0}, []any{alSym("ret"), alSym("rc")}},
								},
								[]any{
									alSym("store-rel"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), alSym("sp")},
									4,
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{
											alSym("and"),
											[]any{
												alSym("+"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("sp")}, 4},
												},
												1,
											},
											2147483647,
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("st"),
									[]any{
										alSym("or"),
										[]any{alSym("shl"), alSym("gen"), 8},
										[]any{alSym("or"), 128, []any{alSym("and"), alSym("st"), 32}},
									},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), alSym("sp")},
									0,
									[]any{alSym("trunc"), alSym("i32"), alSym("st")},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("mask"),
									alSym("i64"),
									[]any{alSym("or"), []any{alSym("and"), alSym("events"), 5}, 24},
								},
								[]any{alSym("ready"), alSym("i64"), []any{alSym("and"), alSym("st"), alSym("mask")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("ready"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), alSym("sp")},
										0,
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{alSym("and"), alSym("st"), []any{alSym("xor"), alSym("mask"), -1}},
										},
									},
									[]any{alSym("ret"), alSym("ready")},
								},
							},
						},
						[]any{alSym("call-void"), "rt_acr_reactor_link_locked", alSym("whd"), alSym("w")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("comb"), alSym("i64"), alSym("events")}, []any{alSym("gen"), alSym("i64"), 0}},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("s0"), alSym("i64")}, []any{alSym("noff"), alSym("i64")}},
							[]any{alSym("call"), "rt_acr_reactor_fd_iter", alSym("whd"), alSym("fd")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("scan"), alSym("i64"), alSym("s0")}},
								[]any{
									alSym("while"),
									[]any{alSym("!="), alSym("scan"), 0},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{
												alSym("=="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scan")}, 16},
												alSym("fd"),
											},
											[]any{
												alSym("=="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scan")}, 112},
												0,
											},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("set!"),
												alSym("comb"),
												[]any{
													alSym("or"),
													alSym("comb"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scan")}, 24},
												},
											},
											[]any{
												alSym("set!"),
												alSym("gen"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scan")}, 136},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("scan"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("scan"), alSym("noff")}},
											0,
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("gen"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("set!"),
									alSym("gen"),
									[]any{
										alSym("or"),
										[]any{
											alSym("and"),
											[]any{
												alSym("+"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 120},
												1,
											},
											1073741823,
										},
										1073741824,
									},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 120, alSym("gen")},
							},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 136, alSym("gen")},
						[]any{
							alSym("call-void"),
							"rt_acr_reactor_pack_ev",
							alSym("ev"),
							[]any{alSym("or"), alSym("comb"), 1073741824},
							[]any{alSym("or"), []any{alSym("shl"), alSym("gen"), 32}, []any{alSym("+"), alSym("fd"), 1}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("rc"),
									alSym("i64"),
									[]any{alSym("call"), "rt_acr_sys_epoll_ctl", alSym("epfd"), 1, alSym("fd"), alSym("ev")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("rc"), -17},
								[]any{
									alSym("set!"),
									alSym("rc"),
									[]any{alSym("call"), "rt_acr_sys_epoll_ctl", alSym("epfd"), 3, alSym("fd"), alSym("ev")},
								},
							},
							[]any{alSym("if"), []any{alSym("<"), alSym("rc"), 0}, []any{alSym("ret"), alSym("rc")}},
						},
						[]any{alSym("call-void"), "rt_acr_reactor_link_locked", alSym("whd"), alSym("w")},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_wait_impl",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("events_mask"), alSym("i64")},
				[]any{alSym("dl0"), alSym("i64")},
				[]any{alSym("close_key"), alSym("i64")},
				[]any{alSym("key2"), alSym("i64")},
				[]any{alSym("persist"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("key2"), 0},
				[]any{
					alSym("tailcall"),
					"rt_acr_reactor_wait_park",
					alSym("fd"),
					alSym("events_mask"),
					alSym("dl0"),
					alSym("close_key"),
					0,
					alSym("persist"),
				},
			},
			[]any{
				alSym("xadd"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_k2n"}},
				0,
				1,
			},
			[]any{alSym("fence")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("r"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_reactor_wait_park",
							alSym("fd"),
							alSym("events_mask"),
							alSym("dl0"),
							alSym("close_key"),
							alSym("key2"),
							alSym("persist"),
						},
					},
				},
				[]any{
					alSym("xadd"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_k2n"}},
					0,
					-1,
				},
				[]any{alSym("ret"), alSym("r")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_publish_wait",
			[]any{
				[]any{alSym("sb"), alSym("i64")},
				[]any{alSym("owner"), alSym("i64")},
				[]any{alSym("dl"), alSym("i64")},
				[]any{alSym("on_ring"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("earlier"), alSym("i64"), 0},
					[]any{alSym("kick"), alSym("i64"), 0},
					[]any{alSym("target"), alSym("i64"), 0},
					[]any{alSym("mode"), alSym("i64"), 0},
					[]any{alSym("wake_peer"), alSym("i64"), 0},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("cw"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("owner"), 0},
								0,
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122896}},
									0,
								},
							},
						},
						[]any{
							alSym("local"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("cw"), 0},
									[]any{
										alSym("=="),
										[]any{
											alSym("+"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cw")}, 72},
											1,
										},
										alSym("owner"),
									},
								},
								1,
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("dl"), 0},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("hint"),
									alSym("ptr"),
									[]any{
										alSym("i64->ptr"),
										[]any{
											alSym("+"),
											alSym("sb"),
											[]any{alSym("if"), []any{alSym("=="), alSym("owner"), 0}, 32, 40},
										},
									},
								},
								[]any{alSym("old"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("hint"), 0}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("old"), 0},
									[]any{alSym("<"), alSym("dl"), alSym("old")},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("earlier"), 1},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("=="), alSym("owner"), 0}, []any{alSym("!="), alSym("local"), 0}},
										[]any{alSym("store-rel"), alSym("i64"), alSym("hint"), 0, alSym("dl")},
										[]any{alSym("xchg"), alSym("i64"), alSym("hint"), 0, alSym("dl")},
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("owner"), 0},
						[]any{
							alSym("set!"),
							alSym("kick"),
							[]any{alSym("if"), []any{alSym("=="), alSym("on_ring"), 0}, alSym("earlier"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("local"), 0},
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
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("warr"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("set!"),
											alSym("target"),
											[]any{alSym("+"), alSym("warr"), []any{alSym("*"), []any{alSym("-"), alSym("owner"), 1}, 192}},
										},
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 80, 1},
										[]any{alSym("set!"), alSym("wake_peer"), 1},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("sleep_mode"),
													alSym("i64"),
													[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 176},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("sleep_mode"), 1},
												[]any{
													alSym("set!"),
													alSym("mode"),
													[]any{alSym("call"), "rt_acr_claim_worker_wake_ex", alSym("target")},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("sleep_mode"), 2},
													[]any{
														alSym("set!"),
														alSym("kick"),
														[]any{
															alSym("or"),
															alSym("earlier"),
															[]any{alSym("if"), []any{alSym("=="), alSym("on_ring"), 3}, 1, 0},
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
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("mode"), 0},
					[]any{alSym("call-void"), "rt_acr_signal_worker", alSym("target"), alSym("mode")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("wake_peer"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("fence")},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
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
							[]any{alSym("call-void"), "rt_acr_signal_sleeping_peer", alSym("target")},
						},
					},
				},
				[]any{
					alSym("impl"),
					[]any{
						alSym("apple"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("kick"), 0},
							[]any{
								alSym("call-void"),
								"rt_acr_kqueue_wake",
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 8},
							},
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("kick"), 0},
							[]any{alSym("call-void"), "rt_acr_uring_kick", alSym("sb")},
						},
					},
				},
			},
		},
	}
}

// Return the reactor park and wait-fd routines (kept right after xa-acr-reactor-core-routines in the forms order).
// local
func xaAcrReactorWaitRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_reactor_wait_park",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("events_mask"), alSym("i64")},
				[]any{alSym("dl0"), alSym("i64")},
				[]any{alSym("close_key"), alSym("i64")},
				[]any{alSym("key2"), alSym("i64")},
				[]any{alSym("persist0"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("call-void"), "rt_acr_reactor_ensure"},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("persist"), alSym("i64"), []any{alSym("and"), alSym("persist0"), 1}},
					[]any{alSym("dtok"), alSym("i64"), []any{alSym("shr"), alSym("persist0"), 1}},
					[]any{
						alSym("rel_p"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("<"), alSym("dl0"), 0}, []any{alSym("-"), 0, alSym("dl0")}, 0},
					},
					[]any{
						alSym("tns"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("rel_p"), 0},
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rel_p")}, 0},
							0,
						},
					},
					[]any{alSym("act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}},
					[]any{
						alSym("dl"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("<="), alSym("dl0"), 0}, 0, alSym("dl0")},
					},
					[]any{
						alSym("sb"),
						alSym("i64"),
						[]any{alSym("call"), "rt_acr_reactor_lock_route", alSym("fd"), alSym("persist")},
					},
					[]any{
						alSym("owner"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 64},
					},
					[]any{alSym("whd"), alSym("i64"), []any{alSym("+"), alSym("sb"), 24}},
					[]any{alSym("w"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 152}}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("rel_p"), 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rel_p")}, 0, 0},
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
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
						[]any{alSym("ret"), -4},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("close_key"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ux_bit"), alSym("i64"), []any{alSym("shl"), 1, 62}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("close_key"), alSym("ux_bit")}, 0},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<"), alSym("close_key"), 4097},
									[]any{alSym("u>"), alSym("close_key"), 1152921504606846976},
									[]any{
										alSym("=="),
										[]any{alSym("call"), "rt_acr_tcp_fd_live_p", []any{alSym("-"), alSym("close_key"), 1}},
										0,
									},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
									[]any{alSym("ret"), -9},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("uh"),
										alSym("i64"),
										[]any{
											alSym("-"),
											[]any{alSym("and"), alSym("close_key"), []any{alSym("-"), alSym("ux_bit"), 1}},
											1,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("<"), alSym("uh"), 4096},
										[]any{
											alSym("!="),
											[]any{
												alSym("load-acq"),
												alSym("i64"),
												[]any{
													alSym("i64->ptr"),
													[]any{
														alSym("+"),
														[]any{alSym("sym-addr"), "rt_unix_fd_tab"},
														[]any{alSym("shl"), []any{alSym("and"), alSym("uh"), 4095}, 3},
													},
												},
												0,
											},
											alSym("uh"),
										},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
										[]any{alSym("ret"), -9},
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
						[]any{alSym("!="), alSym("key2"), 0},
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("key2"), 4097},
							[]any{alSym("u>"), alSym("key2"), 1152921504606846976},
							[]any{
								alSym("=="),
								[]any{alSym("call"), "rt_acr_tcp_fd_live_p", []any{alSym("-"), alSym("key2"), 1}},
								0,
							},
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
						[]any{alSym("ret"), -9},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("dtok"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("epp"), alSym("i64"), []any{alSym("call"), "rt_acr_reactor_fdep_ptr", alSym("fd")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("epp"), 0},
								[]any{
									alSym("!="),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("epp")}, 0},
									},
									[]any{alSym("-"), alSym("dtok"), 1},
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
								[]any{alSym("ret"), 1},
							},
						},
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 144, 0},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("rel_p"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cw"),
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
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("owner"), 0},
								[]any{alSym("!="), alSym("cw"), 0},
								[]any{
									alSym("=="),
									[]any{
										alSym("+"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cw")}, 72},
										1,
									},
									alSym("owner"),
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("dl"), 1},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 144, alSym("tns")},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("now"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
										[]any{alSym("ret"), 0},
									},
								},
								[]any{alSym("set!"), alSym("dl"), []any{alSym("+"), alSym("now"), alSym("tns")}},
							},
						},
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 16, alSym("fd")},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("w")},
					24,
					alSym("events_mask"),
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 32, alSym("dl")},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 40, alSym("act")},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 56, 0},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("w")},
					64,
					alSym("close_key"),
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 80, alSym("key2")},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 88, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 104, 0},
				[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 216, 0},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("dl"), 0},
						[]any{alSym("<"), []any{alSym("call"), "rt_acr_reactor_heap_push", alSym("sb"), alSym("w")}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
						[]any{alSym("ret"), -12},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("ring"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("owner"), 0},
									[]any{alSym("!="), alSym("persist"), 0},
								},
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 48},
								0,
							},
						},
						[]any{
							alSym("sp"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("ring"), 0},
								[]any{alSym("call"), "rt_acr_reactor_fdst_ptr", alSym("fd")},
								0,
							},
						},
						[]any{
							alSym("on_ring"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("owner"), 0},
									[]any{alSym("!="), alSym("persist"), 0},
									[]any{
										alSym("!="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb")}, 40},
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
						[]any{alSym("!="), alSym("sp"), 0},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("st"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
									},
								},
								[]any{
									alSym("mask"),
									alSym("i64"),
									[]any{alSym("or"), []any{alSym("and"), alSym("events_mask"), 5}, 24},
								},
								[]any{alSym("ready"), alSym("i64"), []any{alSym("and"), alSym("st"), alSym("mask")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("st"), 128}, 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("ready"), 0},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), alSym("sp")},
												0,
												[]any{
													alSym("trunc"),
													alSym("i32"),
													[]any{alSym("and"), alSym("st"), []any{alSym("xor"), alSym("mask"), -1}},
												},
											},
											[]any{alSym("call-void"), "rt_acr_reactor_heap_remove", alSym("sb"), alSym("w")},
											[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
											[]any{alSym("ret"), alSym("ready")},
										},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("out"), alSym("i64"), []any{alSym("and"), alSym("events_mask"), 4}}},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{
													alSym("!="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 24},
													0,
												},
												[]any{
													alSym("or"),
													[]any{alSym("=="), alSym("out"), 0},
													[]any{
														alSym("!="),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 56},
														0,
													},
												},
											},
											[]any{alSym("set!"), alSym("on_ring"), 2},
											[]any{
												alSym("progn"),
												[]any{
													alSym("call"),
													"rt_acr_uring_watch_locked",
													alSym("ring"),
													alSym("sp"),
													alSym("fd"),
													alSym("out"),
												},
												[]any{alSym("set!"), alSym("on_ring"), 3},
											},
										},
									},
								},
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("w")},
						112,
						[]any{alSym("if"), []any{alSym("=="), alSym("on_ring"), 3}, 2, alSym("on_ring")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("on_ring"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_acr_reactor_link_locked", alSym("whd"), alSym("w")},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("on_ring"), 1},
								[]any{alSym("call-void"), "rt_acr_uring_queue_locked", alSym("sb"), alSym("w")},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("rc"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_acr_reactor_epoll_link_locked",
										alSym("sb"),
										alSym("w"),
										alSym("persist"),
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("rc"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_acr_reactor_heap_remove", alSym("sb"), alSym("w")},
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("sb")},
									[]any{alSym("ret"), alSym("rc")},
								},
							},
						},
					},
					[]any{
						alSym("call-void"),
						"rt_acr_reactor_publish_wait",
						alSym("sb"),
						alSym("owner"),
						alSym("dl"),
						alSym("on_ring"),
					},
				},
				[]any{alSym("call-void"), "rt_acr_park_wait_io", alSym("act")},
				[]any{
					alSym("while"),
					[]any{
						alSym("=="),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 56},
						0,
					},
					[]any{alSym("call-void"), "rt_acr_park_wait_io", alSym("act")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("rel_p"), 0},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("rel_p")},
						0,
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 144},
								0,
							},
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 32},
							0,
						},
					},
				},
				[]any{
					alSym("ret"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_wait_fd",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("events_mask"), alSym("i64")},
				[]any{alSym("timeout_ms"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("tailcall"),
				"rt_acr_reactor_wait_fd_key",
				alSym("fd"),
				alSym("events_mask"),
				alSym("timeout_ms"),
				0,
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_epoll_wait_fd",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("events"), alSym("i64")},
				[]any{alSym("timeout_ms"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("tailcall"),
				"rt_acr_reactor_wait_fd",
				alSym("fd"),
				alSym("events"),
				alSym("timeout_ms"),
			},
		},
	}
}

// Return Alien-S v2 routines for all 8 non-blocking green-actor unix-* builtins.
// local
func xaAcrReactorUnixRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_ux_lstat",
			[]any{[]any{alSym("cpath"), alSym("i64")}, []any{alSym("out_i"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("android"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 256}}},
						[]any{alSym("memset"), alSym("buf"), 0, 256},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("rc"),
									alSym("i64"),
									[]any{
										alSym("sys"),
										alSym("newfstatat"),
										-100,
										alSym("cpath"),
										[]any{alSym("ptr->i64"), alSym("buf")},
										256,
									},
								},
							},
							[]any{alSym("if"), []any{alSym("!="), alSym("rc"), 0}, []any{alSym("ret"), alSym("rc")}},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("st_dev"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("buf"), 0}},
									[]any{
										alSym("maj"),
										alSym("i64"),
										[]any{
											alSym("or"),
											[]any{alSym("and"), []any{alSym("shr"), alSym("st_dev"), 8}, 4095},
											[]any{alSym("and"), []any{alSym("shr"), alSym("st_dev"), 32}, 4294963200},
										},
									},
									[]any{
										alSym("min"),
										alSym("i64"),
										[]any{
											alSym("or"),
											[]any{alSym("and"), alSym("st_dev"), 255},
											[]any{alSym("and"), []any{alSym("shr"), alSym("st_dev"), 12}, 4294967040},
										},
									},
									[]any{
										alSym("mode"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("arch-id")}, 0},
											[]any{
												alSym("and"),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("buf"), 24}},
												4294967295,
											},
											[]any{
												alSym("and"),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("buf"), 16}},
												4294967295,
											},
										},
									},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("out_i")}, 0, alSym("mode")},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("out_i")},
									24,
									[]any{alSym("load"), alSym("i64"), alSym("buf"), 8},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("out_i")},
									32,
									[]any{alSym("or"), []any{alSym("shl"), alSym("maj"), 32}, alSym("min")},
								},
								[]any{alSym("ret"), 0},
							},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 256}}},
						[]any{alSym("memset"), alSym("buf"), 0, 256},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("rc"),
									alSym("i64"),
									[]any{
										alSym("sys"),
										alSym("statx"),
										-100,
										alSym("cpath"),
										2304,
										2047,
										[]any{alSym("ptr->i64"), alSym("buf")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("rc"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("out_i")},
										0,
										[]any{
											alSym("and"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("buf"), 28}},
											65535,
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("out_i")},
										24,
										[]any{alSym("load"), alSym("i64"), alSym("buf"), 32},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("out_i")},
										32,
										[]any{
											alSym("or"),
											[]any{
												alSym("shl"),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("buf"), 136}},
												32,
											},
											[]any{
												alSym("and"),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("buf"), 140}},
												4294967295,
											},
										},
									},
									[]any{alSym("ret"), 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("=="), alSym("rc"), -38}, []any{alSym("=="), alSym("rc"), -1}},
								[]any{
									alSym("progn"),
									[]any{alSym("memset"), alSym("buf"), 0, 256},
									[]any{
										alSym("set!"),
										alSym("rc"),
										[]any{
											alSym("sys"),
											alSym("newfstatat"),
											-100,
											alSym("cpath"),
											[]any{alSym("ptr->i64"), alSym("buf")},
											256,
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("rc"), 0},
										[]any{
											alSym("let*"),
											[]any{
												[]any{alSym("st_dev"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("buf"), 0}},
												[]any{
													alSym("maj"),
													alSym("i64"),
													[]any{
														alSym("or"),
														[]any{alSym("and"), []any{alSym("shr"), alSym("st_dev"), 8}, 4095},
														[]any{alSym("and"), []any{alSym("shr"), alSym("st_dev"), 32}, 4294963200},
													},
												},
												[]any{
													alSym("min"),
													alSym("i64"),
													[]any{
														alSym("or"),
														[]any{alSym("and"), alSym("st_dev"), 255},
														[]any{alSym("and"), []any{alSym("shr"), alSym("st_dev"), 12}, 4294967040},
													},
												},
												[]any{
													alSym("mode"),
													alSym("i64"),
													[]any{
														alSym("if"),
														[]any{alSym("=="), []any{alSym("arch-id")}, 0},
														[]any{
															alSym("and"),
															[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("buf"), 24}},
															4294967295,
														},
														[]any{
															alSym("and"),
															[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("buf"), 16}},
															4294967295,
														},
													},
												},
											},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("out_i")}, 0, alSym("mode")},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("out_i")},
												24,
												[]any{alSym("load"), alSym("i64"), alSym("buf"), 8},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("out_i")},
												32,
												[]any{alSym("or"), []any{alSym("shl"), alSym("maj"), 32}, alSym("min")},
											},
											[]any{alSym("ret"), 0},
										},
									},
								},
							},
							[]any{alSym("ret"), alSym("rc")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_unix_listen",
			[]any{[]any{alSym("path"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_ux_sb_chk"},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("path")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("slen"), 1}, []any{alSym(">"), alSym("slen"), 107}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sfd"), alSym("i64"), []any{alSym("sys"), alSym("socket"), 1, 526337, 0}}},
						[]any{alSym("if"), []any{alSym("<"), alSym("sfd"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{
							alSym("if"),
							[]any{alSym("u>="), alSym("sfd"), 4096},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("close"), alSym("sfd")},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("sa"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 112}}},
								[]any{alSym("st_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 48}}},
							},
							[]any{alSym("call-void"), "rt_w1s_fill_sockaddr", alSym("sa"), alSym("path")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("path_cstr"), alSym("i64"), []any{alSym("+"), alSym("sa"), 2}}},
								[]any{
									alSym("if"),
									[]any{alSym("<"), []any{alSym("sys"), alSym("bind"), alSym("sfd"), alSym("sa"), 110}, 0},
									[]any{
										alSym("progn"),
										[]any{alSym("sys-void"), alSym("close"), alSym("sfd")},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), []any{alSym("call"), "rt_acr_ux_lstat", alSym("path_cstr"), alSym("st_i")}, 0},
									[]any{
										alSym("progn"),
										[]any{alSym("sys-void"), alSym("close"), alSym("sfd")},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("mode"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st_i")}, 0},
										},
										[]any{
											alSym("ino"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st_i")}, 24},
										},
										[]any{
											alSym("dev"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st_i")}, 32},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("mode"), 61440}, 49152},
										[]any{
											alSym("progn"),
											[]any{alSym("sys-void"), alSym("close"), alSym("sfd")},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("<"), []any{alSym("sys"), alSym("fchmodat"), -100, alSym("path_cstr"), 384, 0}, 0},
											[]any{alSym("<"), []any{alSym("sys"), alSym("listen"), alSym("sfd"), 128}, 0},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{alSym("call"), "rt_acr_ux_lstat", alSym("path_cstr"), alSym("st_i")},
													0,
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("cur_mode"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st_i")}, 0},
														},
														[]any{
															alSym("cur_ino"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st_i")}, 24},
														},
														[]any{
															alSym("cur_dev"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st_i")}, 32},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("=="), []any{alSym("and"), alSym("cur_mode"), 61440}, 49152},
															[]any{alSym("=="), alSym("cur_ino"), alSym("ino")},
															[]any{alSym("=="), alSym("cur_dev"), alSym("dev")},
														},
														[]any{alSym("sys-void"), alSym("unlinkat"), -100, alSym("path_cstr"), 0},
													},
												},
											},
											[]any{alSym("sys-void"), alSym("close"), alSym("sfd")},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("pub"), alSym("val"), []any{alSym("call"), "rt_w1s_ux_fd_publish", alSym("sfd")}}},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("val->i64"), alSym("pub")}, 7},
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{alSym("call"), "rt_acr_ux_lstat", alSym("path_cstr"), alSym("st_i")},
													0,
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("cur_mode"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st_i")}, 0},
														},
														[]any{
															alSym("cur_ino"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st_i")}, 24},
														},
														[]any{
															alSym("cur_dev"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st_i")}, 32},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("=="), []any{alSym("and"), alSym("cur_mode"), 61440}, 49152},
															[]any{alSym("=="), alSym("cur_ino"), alSym("ino")},
															[]any{alSym("=="), alSym("cur_dev"), alSym("dev")},
														},
														[]any{alSym("sys-void"), alSym("unlinkat"), -100, alSym("path_cstr"), 0},
													},
												},
											},
										},
										[]any{alSym("ret"), alSym("pub")},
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
			"rt_acr_unix_connect",
			[]any{[]any{alSym("path"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_ux_sb_chk"},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("path")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("slen"), 1}, []any{alSym(">"), alSym("slen"), 107}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sfd"), alSym("i64"), []any{alSym("sys"), alSym("socket"), 1, 526337, 0}}},
						[]any{alSym("if"), []any{alSym("<"), alSym("sfd"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{
							alSym("if"),
							[]any{alSym("u>="), alSym("sfd"), 4096},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("close"), alSym("sfd")},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("sa"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 112}}},
								[]any{alSym("retries"), alSym("i64"), 0},
							},
							[]any{alSym("call-void"), "rt_w1s_fill_sockaddr", alSym("sa"), alSym("path")},
							[]any{
								alSym("while"),
								[]any{alSym("=="), 1, 1},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rc"),
											alSym("i64"),
											[]any{alSym("sys"), alSym("connect"), alSym("sfd"), alSym("sa"), 110},
										},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("break")}},
									[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("rc"), -115},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("ev"),
													alSym("i64"),
													[]any{alSym("call"), "rt_acr_reactor_wait_fd", alSym("sfd"), 4, -1},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("<="), alSym("ev"), 0},
												[]any{
													alSym("progn"),
													[]any{alSym("sys-void"), alSym("close"), alSym("sfd")},
													[]any{alSym("ret"), []any{nil}},
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{alSym("so_err"), alSym("ptr"), []any{alSym("alloca"), 8}},
													[]any{alSym("optlen"), alSym("ptr"), []any{alSym("alloca"), 8}},
												},
												[]any{alSym("store"), alSym("i32"), alSym("so_err"), 0, []any{alSym("trunc"), alSym("i32"), 0}},
												[]any{alSym("store"), alSym("i32"), alSym("optlen"), 0, []any{alSym("trunc"), alSym("i32"), 4}},
												[]any{
													alSym("impl"),
													[]any{
														alSym("apple"),
														[]any{
															alSym("if"),
															[]any{
																alSym("or"),
																[]any{
																	alSym("<"),
																	[]any{
																		alSym("call"),
																		"rt_pal_getsockopt",
																		alSym("sfd"),
																		1,
																		4,
																		[]any{alSym("ptr->i64"), alSym("so_err")},
																		[]any{alSym("ptr->i64"), alSym("optlen")},
																	},
																	0,
																},
																[]any{
																	alSym("!="),
																	[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("so_err"), 0}},
																	0,
																},
															},
															[]any{
																alSym("progn"),
																[]any{alSym("sys-void"), alSym("close"), alSym("sfd")},
																[]any{alSym("ret"), []any{nil}},
															},
														},
													},
													[]any{
														alSym("portable"),
														[]any{
															alSym("if"),
															[]any{
																alSym("or"),
																[]any{
																	alSym("<"),
																	[]any{
																		alSym("sys"),
																		alSym("getsockopt"),
																		alSym("sfd"),
																		1,
																		4,
																		[]any{alSym("ptr->i64"), alSym("so_err")},
																		[]any{alSym("ptr->i64"), alSym("optlen")},
																	},
																	0,
																},
																[]any{
																	alSym("!="),
																	[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("so_err"), 0}},
																	0,
																},
															},
															[]any{
																alSym("progn"),
																[]any{alSym("sys-void"), alSym("close"), alSym("sfd")},
																[]any{alSym("ret"), []any{nil}},
															},
														},
													},
												},
												[]any{alSym("break")},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("rc"), -11},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("retries"), []any{alSym("+"), alSym("retries"), 1}},
											[]any{
												alSym("if"),
												[]any{alSym(">"), alSym("retries"), 500},
												[]any{
													alSym("progn"),
													[]any{alSym("sys-void"), alSym("close"), alSym("sfd")},
													[]any{alSym("ret"), []any{nil}},
												},
											},
											[]any{alSym("call"), "rt_acr_reactor_wait_fd", alSym("sfd"), 4, 10},
											[]any{alSym("continue")},
										},
									},
									[]any{alSym("sys-void"), alSym("close"), alSym("sfd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("tailcall"), "rt_w1s_ux_fd_publish", alSym("sfd")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_unix_accept",
			[]any{[]any{alSym("h"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_ux_sb_chk"},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("h")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("lfd"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1s_ux_fd_get", []any{alSym("sar"), alSym("hw"), 3}, 0},
						},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("lfd"), 0}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("cfd"), alSym("i64"), -1}},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("set!"),
								alSym("cfd"),
								[]any{alSym("sys"), alSym("accept4"), alSym("lfd"), 0, 0, 526336},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("cfd"), -4}, []any{alSym("continue")}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("cfd"), -11},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("ev"),
											alSym("i64"),
											[]any{
												alSym("call"),
												"rt_acr_reactor_wait_fd_key",
												alSym("lfd"),
												1,
												-1,
												[]any{
													alSym("or"),
													[]any{alSym("shl"), 1, 62},
													[]any{alSym("+"), []any{alSym("sar"), alSym("hw"), 3}, 1},
												},
											},
										},
									},
									[]any{alSym("if"), []any{alSym(">"), alSym("ev"), 0}, []any{alSym("continue")}},
									[]any{alSym("set!"), alSym("cfd"), -1},
									[]any{alSym("break")},
								},
							},
							[]any{alSym("break")},
						},
						[]any{alSym("call-void"), "rt_acr_reactor_del_fd", alSym("lfd"), 1},
						[]any{alSym("sys-void"), alSym("close"), alSym("lfd")},
						[]any{alSym("if"), []any{alSym("<"), alSym("cfd"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{alSym("tailcall"), "rt_w1s_ux_fd_publish", alSym("cfd")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_ux_read_line_impl",
			[]any{
				[]any{alSym("h"), alSym("val")},
				[]any{alSym("max_b"), alSym("i64")},
				[]any{alSym("tmo_ms"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_ux_sb_chk"},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("h")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("fd"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1s_ux_fd_get", []any{alSym("sar"), alSym("hw"), 3}, 0},
						},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
							[]any{alSym("deadline"), alSym("i64"), -1},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
							0,
							[]any{alSym("+"), alSym("fd"), 1},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("tmo_ms"), 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("now"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
											0,
											0,
										},
										[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("dl"), alSym("i64")}, []any{alSym("ovf"), alSym("b1")}},
									[]any{alSym("add-ovf"), alSym("now"), []any{alSym("*"), alSym("tmo_ms"), 1000000}},
									[]any{
										alSym("if"),
										alSym("ovf"),
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
												0,
												0,
											},
											[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{alSym("set!"), alSym("deadline"), alSym("dl")},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("cap"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym(">="), alSym("tmo_ms"), 0},
										[]any{alSym("+"), alSym("max_b"), 1},
										alSym("max_b"),
									},
								},
								[]any{alSym("buf"), alSym("i64"), []any{alSym("call"), "rt_w1s_mmap_anon", alSym("cap"), 1}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("buf"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
										0,
										0,
									},
									[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
								0,
								alSym("buf"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
								0,
								alSym("cap"),
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("n"), alSym("i64"), 0},
									[]any{alSym("got"), alSym("i64"), 0},
									[]any{alSym("failed"), alSym("i64"), 0},
									[]any{alSym("peek_buf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("=="), 1, 1},
									[]any{
										alSym("if"),
										[]any{alSym(">="), alSym("deadline"), 0},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("left"),
													alSym("i64"),
													[]any{alSym("-"), alSym("deadline"), []any{alSym("call"), "rt_w1s_now_ns"}},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("<="), alSym("left"), 0},
												[]any{alSym("progn"), []any{alSym("set!"), alSym("failed"), 1}, []any{alSym("break")}},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u>="), alSym("n"), alSym("cap")},
										[]any{alSym("progn"), []any{alSym("set!"), alSym("failed"), 1}, []any{alSym("break")}},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("rem_cap"), alSym("i64"), []any{alSym("-"), alSym("cap"), alSym("n")}},
											[]any{
												alSym("want"),
												alSym("i64"),
												[]any{alSym("if"), []any{alSym(">"), alSym("rem_cap"), 4096}, 4096, alSym("rem_cap")},
											},
											[]any{
												alSym("rc"),
												alSym("i64"),
												[]any{alSym("sys"), alSym("recvfrom"), alSym("fd"), alSym("peek_buf"), alSym("want"), 66, 0, 0},
											},
										},
										[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("rc"), -11},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("wms"), alSym("i64"), -1}},
												[]any{
													alSym("if"),
													[]any{alSym(">="), alSym("deadline"), 0},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("left"),
																alSym("i64"),
																[]any{alSym("-"), alSym("deadline"), []any{alSym("call"), "rt_w1s_now_ns"}},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("<="), alSym("left"), 0},
															[]any{alSym("progn"), []any{alSym("set!"), alSym("failed"), 1}, []any{alSym("break")}},
														},
														[]any{
															alSym("set!"),
															alSym("wms"),
															[]any{alSym("sdiv"), []any{alSym("+"), alSym("left"), 999999}, 1000000},
														},
														[]any{alSym("if"), []any{alSym("<"), alSym("wms"), 1}, []any{alSym("set!"), alSym("wms"), 1}},
													},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("ev"),
															alSym("i64"),
															[]any{
																alSym("call"),
																"rt_acr_reactor_wait_fd_key",
																alSym("fd"),
																1,
																alSym("wms"),
																[]any{
																	alSym("or"),
																	[]any{alSym("shl"), 1, 62},
																	[]any{alSym("+"), []any{alSym("sar"), alSym("hw"), 3}, 1},
																},
															},
														},
													},
													[]any{alSym("if"), []any{alSym(">"), alSym("ev"), 0}, []any{alSym("continue")}},
													[]any{alSym("set!"), alSym("failed"), 1},
													[]any{alSym("break")},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("rc"), 0},
											[]any{alSym("progn"), []any{alSym("set!"), alSym("failed"), 1}, []any{alSym("break")}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("rc"), 0},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{alSym(">="), alSym("deadline"), 0},
													[]any{alSym("set!"), alSym("failed"), 1},
												},
												[]any{alSym("break")},
											},
										},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("j"), alSym("i64"), 0}, []any{alSym("found_nl"), alSym("i64"), 0}},
											[]any{
												alSym("while"),
												[]any{alSym("<"), alSym("j"), alSym("rc")},
												[]any{
													alSym("if"),
													[]any{
														alSym("=="),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("peek_buf")}, alSym("j")},
														},
														10,
													},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("found_nl"), 1}, []any{alSym("break")}},
												},
												[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("consume"),
														alSym("i64"),
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("found_nl"), 0},
															[]any{alSym("+"), alSym("j"), 1},
															alSym("rc"),
														},
													},
													[]any{alSym("off"), alSym("i64"), 0},
													[]any{alSym("c_err"), alSym("i64"), 0},
												},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("off"), alSym("consume")},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("crc"),
																alSym("i64"),
																[]any{
																	alSym("sys"),
																	alSym("recvfrom"),
																	alSym("fd"),
																	[]any{alSym("+"), []any{alSym("+"), alSym("buf"), alSym("n")}, alSym("off")},
																	[]any{alSym("-"), alSym("consume"), alSym("off")},
																	64,
																	0,
																	0,
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("crc"), -4},
															[]any{
																alSym("progn"),
																[]any{
																	alSym("if"),
																	[]any{
																		alSym("and"),
																		[]any{alSym(">="), alSym("deadline"), 0},
																		[]any{
																			alSym("<="),
																			[]any{alSym("-"), alSym("deadline"), []any{alSym("call"), "rt_w1s_now_ns"}},
																			0,
																		},
																	},
																	[]any{alSym("progn"), []any{alSym("set!"), alSym("c_err"), 1}, []any{alSym("break")}},
																},
																[]any{alSym("continue")},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("crc"), -11},
															[]any{
																alSym("let"),
																[]any{[]any{alSym("wms"), alSym("i64"), -1}},
																[]any{
																	alSym("if"),
																	[]any{alSym(">="), alSym("deadline"), 0},
																	[]any{
																		alSym("let"),
																		[]any{
																			[]any{
																				alSym("left"),
																				alSym("i64"),
																				[]any{alSym("-"), alSym("deadline"), []any{alSym("call"), "rt_w1s_now_ns"}},
																			},
																		},
																		[]any{
																			alSym("if"),
																			[]any{alSym("<="), alSym("left"), 0},
																			[]any{alSym("progn"), []any{alSym("set!"), alSym("c_err"), 1}, []any{alSym("break")}},
																		},
																		[]any{
																			alSym("set!"),
																			alSym("wms"),
																			[]any{alSym("sdiv"), []any{alSym("+"), alSym("left"), 999999}, 1000000},
																		},
																		[]any{alSym("if"), []any{alSym("<"), alSym("wms"), 1}, []any{alSym("set!"), alSym("wms"), 1}},
																	},
																},
																[]any{
																	alSym("let"),
																	[]any{
																		[]any{
																			alSym("ev"),
																			alSym("i64"),
																			[]any{
																				alSym("call"),
																				"rt_acr_reactor_wait_fd_key",
																				alSym("fd"),
																				1,
																				alSym("wms"),
																				[]any{
																					alSym("or"),
																					[]any{alSym("shl"), 1, 62},
																					[]any{alSym("+"), []any{alSym("sar"), alSym("hw"), 3}, 1},
																				},
																			},
																		},
																	},
																	[]any{alSym("if"), []any{alSym(">"), alSym("ev"), 0}, []any{alSym("continue")}},
																	[]any{alSym("set!"), alSym("c_err"), 1},
																	[]any{alSym("break")},
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("<="), alSym("crc"), 0},
															[]any{alSym("progn"), []any{alSym("set!"), alSym("c_err"), 1}, []any{alSym("break")}},
														},
														[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("crc")}},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("c_err"), 0},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("failed"), 1}, []any{alSym("break")}},
												},
												[]any{alSym("set!"), alSym("got"), 1},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("found_nl"), 0},
													[]any{
														alSym("progn"),
														[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), alSym("j")}},
														[]any{alSym("break")},
													},
												},
												[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), alSym("consume")}},
											},
										},
									},
								},
								[]any{alSym("call-void"), "rt_acr_reactor_del_fd", alSym("fd"), 1},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
									0,
									0,
								},
								[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("!="), alSym("failed"), 0}, []any{alSym("=="), alSym("got"), 0}},
									[]any{
										alSym("progn"),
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
										[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("cap")},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym(">"), alSym("n"), 0},
										[]any{
											alSym("=="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i8"),
													[]any{alSym("i64->ptr"), alSym("buf")},
													[]any{alSym("-"), alSym("n"), 1},
												},
											},
											13,
										},
									},
									[]any{alSym("set!"), alSym("n"), []any{alSym("-"), alSym("n"), 1}},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("s"),
											alSym("val"),
											[]any{alSym("call"), "rt_w1s_str_from_buf", alSym("buf"), alSym("n")},
										},
									},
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
									[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("cap")},
									[]any{alSym("ret"), alSym("s")},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_unix_read_line",
			[]any{[]any{alSym("h"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_acr_ux_read_line_impl", alSym("h"), 16777216, -1},
		},
		[]any{
			alSym("routine"),
			"rt_acr_unix_read_line_bounded",
			[]any{
				[]any{alSym("h"), alSym("val")},
				[]any{alSym("max_bytes"), alSym("val")},
				[]any{alSym("timeout_ms"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_ux_sb_chk"},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("mw"), alSym("i64"), []any{alSym("val->i64"), alSym("max_bytes")}},
					[]any{alSym("tw"), alSym("i64"), []any{alSym("val->i64"), alSym("timeout_ms")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("mw"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("tw"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("mb"), alSym("i64"), []any{alSym("sar"), alSym("mw"), 3}},
						[]any{alSym("tm"), alSym("i64"), []any{alSym("sar"), alSym("tw"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("mb"), 1},
							[]any{alSym(">"), alSym("mb"), 16777216},
							[]any{alSym("<"), alSym("tm"), 1},
							[]any{alSym(">"), alSym("tm"), 60000},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{alSym("tailcall"), "rt_acr_ux_read_line_impl", alSym("h"), alSym("mb"), alSym("tm")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_ux_write_impl",
			[]any{
				[]any{alSym("h"), alSym("val")},
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("tmo_ms"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("h")}},
					[]any{alSym("sw"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("fd"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1s_ux_fd_get", []any{alSym("sar"), alSym("hw"), 3}, 0},
						},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("deadline"), alSym("i64"), -1}},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("tmo_ms"), 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("now"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("dl"), alSym("i64")}, []any{alSym("ovf"), alSym("b1")}},
									[]any{alSym("add-ovf"), alSym("now"), []any{alSym("*"), alSym("tmo_ms"), 1000000}},
									[]any{
										alSym("if"),
										alSym("ovf"),
										[]any{
											alSym("progn"),
											[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{alSym("set!"), alSym("deadline"), alSym("dl")},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("slen"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
										8,
									},
								},
								[]any{alSym("off"), alSym("i64"), 0},
								[]any{alSym("ok"), alSym("i64"), 1},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("off"), alSym("slen")},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("deadline"), 0},
									[]any{
										alSym("if"),
										[]any{
											alSym("<="),
											[]any{alSym("-"), alSym("deadline"), []any{alSym("call"), "rt_w1s_now_ns"}},
											0,
										},
										[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("p"),
											alSym("i64"),
											[]any{
												alSym("+"),
												[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}, 16},
												alSym("off"),
											},
										},
										[]any{
											alSym("rc"),
											alSym("i64"),
											[]any{
												alSym("sys"),
												alSym("sendto"),
												alSym("fd"),
												alSym("p"),
												[]any{alSym("-"), alSym("slen"), alSym("off")},
												16448,
												0,
												0,
											},
										},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("rc"), -11},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("wms"), alSym("i64"), -1}},
											[]any{
												alSym("if"),
												[]any{alSym(">="), alSym("deadline"), 0},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("left"),
															alSym("i64"),
															[]any{alSym("-"), alSym("deadline"), []any{alSym("call"), "rt_w1s_now_ns"}},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("<="), alSym("left"), 0},
														[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
													},
													[]any{
														alSym("set!"),
														alSym("wms"),
														[]any{alSym("sdiv"), []any{alSym("+"), alSym("left"), 999999}, 1000000},
													},
													[]any{alSym("if"), []any{alSym("<"), alSym("wms"), 1}, []any{alSym("set!"), alSym("wms"), 1}},
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("ev"),
														alSym("i64"),
														[]any{
															alSym("call"),
															"rt_acr_reactor_wait_fd_key",
															alSym("fd"),
															4,
															alSym("wms"),
															[]any{
																alSym("or"),
																[]any{alSym("shl"), 1, 62},
																[]any{alSym("+"), []any{alSym("sar"), alSym("hw"), 3}, 1},
															},
														},
													},
												},
												[]any{alSym("if"), []any{alSym(">"), alSym("ev"), 0}, []any{alSym("continue")}},
												[]any{alSym("set!"), alSym("ok"), 0},
												[]any{alSym("break")},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<="), alSym("rc"), 0},
										[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
									},
									[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
								},
							},
							[]any{alSym("call-void"), "rt_acr_reactor_del_fd", alSym("fd"), 1},
							[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
							[]any{
								alSym("ret"),
								[]any{alSym("if"), []any{alSym("!="), alSym("ok"), 0}, []any{alSym("true")}, []any{nil}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_unix_write",
			[]any{[]any{alSym("h"), alSym("val")}, []any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_ux_sb_chk"},
			[]any{alSym("tailcall"), "rt_acr_ux_write_impl", alSym("h"), alSym("s"), -1},
		},
		[]any{
			alSym("routine"),
			"rt_acr_unix_write_bounded",
			[]any{
				[]any{alSym("h"), alSym("val")},
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("timeout_ms"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_ux_sb_chk"},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tw"), alSym("i64"), []any{alSym("val->i64"), alSym("timeout_ms")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("tw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("tm"), alSym("i64"), []any{alSym("sar"), alSym("tw"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("tm"), 1}, []any{alSym(">"), alSym("tm"), 60000}},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{alSym("tailcall"), "rt_acr_ux_write_impl", alSym("h"), alSym("s"), alSym("tm")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_unix_close",
			[]any{[]any{alSym("h"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_ux_sb_chk"},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("h")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("uh"), alSym("i64"), []any{alSym("sar"), alSym("hw"), 3}},
						[]any{alSym("fd"), alSym("i64"), []any{alSym("call"), "rt_w1s_ux_fd_get", alSym("uh"), 1}},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
					[]any{alSym("sys-void"), alSym("shutdown"), alSym("fd"), 2},
					[]any{
						alSym("call-void"),
						"rt_acr_reactor_cancel_key",
						[]any{alSym("or"), []any{alSym("shl"), 1, 62}, []any{alSym("+"), alSym("uh"), 1}},
					},
					[]any{alSym("call-void"), "rt_acr_reactor_del_fd", alSym("fd"), 1},
					[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
					[]any{alSym("ret"), []any{alSym("true")}},
				},
			},
		},
	}
}

// Return Alien-S v2 routines for the owned TCP handle table and all 6 non-blocking IPv4 TCP primitives.
// local
func xaAcrReactorTcpRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_tcp_fd_lock_ptr",
			[]any{[]any{alSym("h"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("ret"),
				[]any{
					alSym("+"),
					[]any{alSym("sym-addr"), "acr_tcp_fd_locks"},
					[]any{alSym("shl"), []any{alSym("and"), alSym("h"), 7}, 6},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_fd_publish",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_acr_tcp_fd_publish_kind", alSym("fd"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_fd_publish_stream",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_acr_tcp_fd_publish_kind", alSym("fd"), 1},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_fd_publish_kind",
			[]any{[]any{alSym("fd"), alSym("i64")}, []any{alSym("kind"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("u>="), alSym("fd"), 65536}},
				[]any{
					alSym("progn"),
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("fd"), 0},
						[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
					},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("init_lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_tcp_fd_lock"}},
					[]any{alSym("tp"), alSym("i64"), []any{alSym("sym-addr"), "acr_tcp_fd_tbl"}},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("init_lk")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("tbl"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tp")}, 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tbl"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("tbl"), []any{alSym("sys"), alSym("mmap"), 0, 262144, 3, 34, -1, 0}},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<="), alSym("tbl"), 0}, []any{alSym("u>"), alSym("tbl"), -4096}},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("init_lk")},
									[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tp")}, 0, alSym("tbl")},
						},
					},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("init_lk")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("i"), alSym("i64"), 0}, []any{alSym("h"), alSym("i64"), -1}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), 4096},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("lk"), alSym("i64"), []any{alSym("call"), "rt_acr_tcp_fd_lock_ptr", alSym("i")}},
									[]any{
										alSym("ep"),
										alSym("i64"),
										[]any{alSym("+"), alSym("tbl"), []any{alSym("shl"), alSym("i"), 6}},
									},
								},
								[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 8},
										0,
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("gen"),
												alSym("i64"),
												[]any{
													alSym("and"),
													[]any{
														alSym("+"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 0},
														1,
													},
													281474976710655,
												},
											},
										},
										[]any{alSym("if"), []any{alSym("=="), alSym("gen"), 0}, []any{alSym("set!"), alSym("gen"), 1}},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 0, alSym("gen")},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 16, 0},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 24, alSym("kind")},
										[]any{
											alSym("store-rel"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("ep")},
											8,
											[]any{alSym("+"), alSym("fd"), 1},
										},
										[]any{
											alSym("set!"),
											alSym("h"),
											[]any{alSym("or"), alSym("i"), []any{alSym("shl"), alSym("gen"), 12}},
										},
									},
								},
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
							},
							[]any{alSym("if"), []any{alSym(">="), alSym("h"), 0}, []any{alSym("break")}},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("h"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("h"), 3}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_fd_slot_locked",
			[]any{[]any{alSym("h"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<"), alSym("h"), 4096},
					[]any{alSym("u>="), alSym("h"), 1152921504606846976},
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("tbl"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tcp_fd_tbl"}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tbl"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("ep"),
							alSym("i64"),
							[]any{alSym("+"), alSym("tbl"), []any{alSym("shl"), []any{alSym("and"), alSym("h"), 4095}, 6}},
						},
						[]any{
							alSym("st"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), []any{alSym("and"), alSym("st"), 131071}, 0},
							[]any{alSym("!="), []any{alSym("and"), alSym("st"), 131072}, 0},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 0},
								[]any{alSym("shr"), alSym("h"), 12},
							},
						},
						[]any{alSym("ret"), 0},
					},
					[]any{alSym("ret"), alSym("ep")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_fd_live_p",
			[]any{[]any{alSym("h"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<"), alSym("h"), 4096},
					[]any{alSym("u>="), alSym("h"), 1152921504606846976},
				},
				[]any{alSym("ret"), 0},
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
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tcp_fd_tbl"}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tbl"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("ep"),
							alSym("i64"),
							[]any{alSym("+"), alSym("tbl"), []any{alSym("shl"), []any{alSym("and"), alSym("h"), 4095}, 6}},
						},
						[]any{
							alSym("st"),
							alSym("i64"),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 8},
						},
						[]any{
							alSym("gen"),
							alSym("i64"),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 0},
						},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), []any{alSym("and"), alSym("st"), 131071}, 0},
								[]any{alSym("=="), []any{alSym("and"), alSym("st"), 131072}, 0},
								[]any{alSym("=="), alSym("gen"), []any{alSym("shr"), alSym("h"), 12}},
							},
							1,
							0,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_fd_get",
			[]any{[]any{alSym("h"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<"), alSym("h"), 4096},
					[]any{alSym("u>="), alSym("h"), 1152921504606846976},
				},
				[]any{alSym("ret"), -1},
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
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tcp_fd_tbl"}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tbl"), 0}, []any{alSym("ret"), -1}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("ep"),
							alSym("i64"),
							[]any{alSym("+"), alSym("tbl"), []any{alSym("shl"), []any{alSym("and"), alSym("h"), 4095}, 6}},
						},
						[]any{alSym("want_gen"), alSym("i64"), []any{alSym("shr"), alSym("h"), 12}},
						[]any{alSym("fd_res"), alSym("i64"), -1},
						[]any{alSym("done"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), alSym("done"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("st"),
									alSym("i64"),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 8},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), []any{alSym("and"), alSym("st"), 131071}, 0},
									[]any{alSym("!="), []any{alSym("and"), alSym("st"), 131072}, 0},
									[]any{
										alSym(">="),
										[]any{alSym("and"), []any{alSym("shr"), alSym("st"), 20}, 4294967295},
										4294967294,
									},
								},
								[]any{alSym("ret"), -1},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 0},
									alSym("want_gen"),
								},
								[]any{alSym("ret"), -1},
							},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("seen"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
								[]any{
									alSym("cas"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("ep")},
									8,
									alSym("st"),
									[]any{alSym("+"), alSym("st"), 1048576},
								},
								[]any{
									alSym("if"),
									alSym("ok"),
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("g2"),
												alSym("i64"),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 0},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("g2"), alSym("want_gen")},
											[]any{
												alSym("progn"),
												[]any{
													alSym("set!"),
													alSym("fd_res"),
													[]any{alSym("-"), []any{alSym("and"), alSym("st"), 131071}, 1},
												},
												[]any{alSym("set!"), alSym("done"), 1},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("call-void"),
													"rt_acr_tcp_fd_put",
													[]any{alSym("or"), []any{alSym("and"), alSym("h"), 4095}, []any{alSym("shl"), alSym("g2"), 12}},
												},
												[]any{alSym("ret"), -1},
											},
										},
									},
								},
							},
						},
					},
					[]any{alSym("ret"), alSym("fd_res")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_fd_take",
			[]any{[]any{alSym("h"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("lk"), alSym("i64"), []any{alSym("call"), "rt_acr_tcp_fd_lock_ptr", alSym("h")}}},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("ep"), alSym("i64"), 0},
						[]any{alSym("fd_res"), alSym("i64"), -1},
						[]any{alSym("done"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), alSym("done"), 0},
						[]any{alSym("set!"), alSym("ep"), []any{alSym("call"), "rt_acr_tcp_fd_slot_locked", alSym("h")}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("ep"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
								[]any{alSym("ret"), -1},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("st"),
									alSym("i64"),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 8},
								},
							},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("seen"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
								[]any{
									alSym("cas"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("ep")},
									8,
									alSym("st"),
									[]any{alSym("+"), []any{alSym("or"), alSym("st"), 131072}, 1048576},
								},
								[]any{
									alSym("if"),
									alSym("ok"),
									[]any{
										alSym("progn"),
										[]any{
											alSym("set!"),
											alSym("fd_res"),
											[]any{alSym("-"), []any{alSym("and"), alSym("st"), 131071}, 1},
										},
										[]any{alSym("set!"), alSym("done"), 1},
									},
								},
							},
						},
					},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
					[]any{alSym("ret"), alSym("fd_res")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_fd_put",
			[]any{[]any{alSym("h"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<"), alSym("h"), 4096},
					[]any{alSym("u>="), alSym("h"), 1152921504606846976},
				},
				[]any{alSym("ret")},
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
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tcp_fd_tbl"}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tbl"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("ep"),
							alSym("i64"),
							[]any{alSym("+"), alSym("tbl"), []any{alSym("shl"), []any{alSym("and"), alSym("h"), 4095}, 6}},
						},
						[]any{alSym("want_gen"), alSym("i64"), []any{alSym("shr"), alSym("h"), 12}},
						[]any{alSym("done"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), alSym("done"), 0},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("st"),
									alSym("i64"),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 8},
								},
								[]any{
									alSym("refs"),
									alSym("i64"),
									[]any{alSym("and"), []any{alSym("shr"), alSym("st"), 20}, 4294967295},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), []any{alSym("and"), alSym("st"), 131071}, 0},
									[]any{alSym("=="), alSym("refs"), 0},
									[]any{
										alSym("!="),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 0},
										alSym("want_gen"),
									},
								},
								[]any{alSym("ret")},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), []any{alSym("and"), alSym("st"), 131072}, 0},
									[]any{alSym("=="), alSym("refs"), 1},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("lk"), alSym("i64"), []any{alSym("call"), "rt_acr_tcp_fd_lock_ptr", alSym("h")}},
										[]any{alSym("cfd"), alSym("i64"), -1},
										[]any{
											alSym("dgram"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 24},
													2,
												},
												1,
												0,
											},
										},
									},
									[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("st2"),
												alSym("i64"),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 8},
											},
											[]any{
												alSym("refs2"),
												alSym("i64"),
												[]any{alSym("and"), []any{alSym("shr"), alSym("st2"), 20}, 4294967295},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym("=="), []any{alSym("and"), alSym("st2"), 131071}, 0},
												[]any{alSym("=="), alSym("refs2"), 0},
												[]any{
													alSym("!="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 0},
													alSym("want_gen"),
												},
											},
											[]any{alSym("set!"), alSym("done"), 1},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("!="), []any{alSym("and"), alSym("st2"), 131072}, 0},
													[]any{alSym("=="), alSym("refs2"), 1},
												},
												[]any{
													alSym("let-mv"),
													[]any{[]any{alSym("seen"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
													[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 8, alSym("st2"), 0},
													[]any{
														alSym("if"),
														alSym("ok"),
														[]any{
															alSym("progn"),
															[]any{
																alSym("set!"),
																alSym("cfd"),
																[]any{alSym("-"), []any{alSym("and"), alSym("st2"), 131071}, 1},
															},
															[]any{alSym("set!"), alSym("done"), 1},
														},
													},
												},
												[]any{
													alSym("let-mv"),
													[]any{[]any{alSym("seen"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
													[]any{
														alSym("cas"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("ep")},
														8,
														alSym("st2"),
														[]any{alSym("-"), alSym("st2"), 1048576},
													},
													[]any{alSym("if"), alSym("ok"), []any{alSym("set!"), alSym("done"), 1}},
												},
											},
										},
									},
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
									[]any{
										alSym("if"),
										[]any{alSym(">="), alSym("cfd"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_acr_reactor_del_fd", alSym("cfd"), alSym("dgram")},
											[]any{alSym("sys-void"), alSym("close"), alSym("cfd")},
										},
									},
								},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("seen"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
									[]any{
										alSym("cas"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("ep")},
										8,
										alSym("st"),
										[]any{alSym("-"), alSym("st"), 1048576},
									},
									[]any{alSym("if"), alSym("ok"), []any{alSym("set!"), alSym("done"), 1}},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_net_wait_dl",
			[]any{[]any{alSym("deadline"), alSym("i64")}, []any{alSym("tmo_ms"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
				[]any{alSym("if"), []any{alSym("<"), alSym("now"), 0}, []any{alSym("ret"), -1, -1}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("dl0"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("deadline"), 0},
								[]any{
									alSym("+"),
									alSym("now"),
									[]any{
										alSym("*"),
										[]any{alSym("if"), []any{alSym(">"), alSym("tmo_ms"), 86400000}, 86400000, alSym("tmo_ms")},
										1000000,
									},
								},
								alSym("deadline"),
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("left"), alSym("i64"), []any{alSym("-"), alSym("dl0"), alSym("now")}}},
						[]any{alSym("if"), []any{alSym("<="), alSym("left"), 0}, []any{alSym("ret"), -1, -1}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("wms"),
									alSym("i64"),
									[]any{alSym("sdiv"), []any{alSym("+"), alSym("left"), 999999}, 1000000},
								},
							},
							[]any{
								alSym("ret"),
								alSym("dl0"),
								[]any{
									alSym("+"),
									alSym("now"),
									[]any{
										alSym("*"),
										[]any{alSym("if"), []any{alSym("<"), alSym("wms"), 1}, 1, alSym("wms")},
										1000000,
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
			"rt_acr_connect_wait",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("tmo_ms"), alSym("i64")},
				[]any{alSym("deadline"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("so_err"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
					[]any{alSym("optlen"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
					[]any{alSym("pfd"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
					[]any{alSym("ts"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wms"), alSym("i64"), -1}},
						[]any{alSym("if"), []any{alSym("=="), alSym("tmo_ms"), 0}, []any{alSym("ret"), 0}},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("tmo_ms"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("left"),
										alSym("i64"),
										[]any{alSym("-"), alSym("deadline"), []any{alSym("call"), "rt_w1s_now_ns"}},
									},
								},
								[]any{alSym("if"), []any{alSym("<="), alSym("left"), 0}, []any{alSym("ret"), 0}},
								[]any{
									alSym("set!"),
									alSym("wms"),
									[]any{alSym("sdiv"), []any{alSym("+"), alSym("left"), 999999}, 1000000},
								},
								[]any{alSym("if"), []any{alSym("<"), alSym("wms"), 1}, []any{alSym("set!"), alSym("wms"), 1}},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("<="),
								[]any{alSym("call"), "rt_acr_reactor_wait_fd", alSym("fd"), 4, alSym("wms")},
								0,
							},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("store"),
							alSym("i32"),
							[]any{alSym("i64->ptr"), alSym("so_err")},
							0,
							[]any{alSym("trunc"), alSym("i32"), 0},
						},
						[]any{
							alSym("store"),
							alSym("i32"),
							[]any{alSym("i64->ptr"), alSym("optlen")},
							0,
							[]any{alSym("trunc"), alSym("i32"), 4},
						},
						[]any{
							alSym("impl"),
							[]any{
								alSym("apple"),
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{
											alSym("<"),
											[]any{alSym("call"), "rt_pal_getsockopt", alSym("fd"), 1, 4, alSym("so_err"), alSym("optlen")},
											0,
										},
										[]any{
											alSym("!="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("so_err")}, 0},
											},
											0,
										},
									},
									[]any{alSym("ret"), 0},
								},
							},
							[]any{
								alSym("portable"),
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{
											alSym("<"),
											[]any{alSym("sys"), alSym("getsockopt"), alSym("fd"), 1, 4, alSym("so_err"), alSym("optlen")},
											0,
										},
										[]any{
											alSym("!="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("so_err")}, 0},
											},
											0,
										},
									},
									[]any{alSym("ret"), 0},
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i32"),
							[]any{alSym("i64->ptr"), alSym("pfd")},
							0,
							[]any{alSym("trunc"), alSym("i32"), alSym("fd")},
						},
						[]any{
							alSym("store"),
							alSym("i16"),
							[]any{alSym("i64->ptr"), alSym("pfd")},
							4,
							[]any{alSym("trunc"), alSym("i16"), 4},
						},
						[]any{
							alSym("store"),
							alSym("i16"),
							[]any{alSym("i64->ptr"), alSym("pfd")},
							6,
							[]any{alSym("trunc"), alSym("i16"), 0},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts")}, 0, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts")}, 8, 0},
						[]any{
							alSym("if"),
							[]any{alSym(">"), []any{alSym("sys"), alSym("ppoll"), alSym("pfd"), 1, alSym("ts"), 0, 8}, 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("rev"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("pfd")}, 6},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("rev"), 24}, 0},
									[]any{alSym("ret"), 0},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("rev"), 4}, 0},
									[]any{alSym("ret"), 1},
								},
							},
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_listen_publish",
			[]any{[]any{alSym("lfd"), alSym("i64")}, []any{alSym("salen"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("sa_out_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}},
					[]any{alSym("alen_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
				},
				[]any{alSym("memset"), []any{alSym("i64->ptr"), alSym("sa_out_i")}, 0, 32},
				[]any{
					alSym("store"),
					alSym("i32"),
					[]any{alSym("i64->ptr"), alSym("alen_i")},
					0,
					[]any{alSym("trunc"), alSym("i32"), alSym("salen")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("<"),
						[]any{alSym("call"), "rt_acr_sys_getsockname", alSym("lfd"), alSym("sa_out_i"), alSym("alen_i")},
						0,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("sys-void"), alSym("close"), alSym("lfd")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("hi"),
							alSym("i64"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sa_out_i")}, 2},
							},
						},
						[]any{
							alSym("lo"),
							alSym("i64"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sa_out_i")}, 3},
							},
						},
						[]any{
							alSym("bport"),
							alSym("i64"),
							[]any{alSym("or"), []any{alSym("shl"), alSym("hi"), 8}, alSym("lo")},
						},
						[]any{alSym("pub"), alSym("val"), []any{alSym("call"), "rt_acr_tcp_fd_publish", alSym("lfd")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("val->i64"), alSym("pub")}, 7},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("tailcall"),
						"rt_b_cons",
						alSym("pub"),
						[]any{alSym("fix-word"), []any{alSym("shl"), alSym("bport"), 3}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_listen",
			[]any{[]any{alSym("port_val"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("pw"), alSym("i64"), []any{alSym("val->i64"), alSym("port_val")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("pw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("raw_p"), alSym("i64"), []any{alSym("sar"), alSym("pw"), 3}},
						[]any{
							alSym("bind_ip"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("<"), alSym("raw_p"), 0}, 0, 16777343},
						},
						[]any{
							alSym("port"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("raw_p"), 0},
								[]any{alSym("-"), 0, alSym("raw_p")},
								alSym("raw_p"),
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("port"), 0}, []any{alSym(">"), alSym("port"), 65535}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("lfd"), alSym("i64"), []any{alSym("sys"), alSym("socket"), 2, 526337, 0}}},
						[]any{alSym("if"), []any{alSym("<"), alSym("lfd"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("one_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
								[]any{alSym("sa_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("one_i")},
								0,
								[]any{alSym("trunc"), alSym("i32"), 1},
							},
							[]any{alSym("sys-void"), alSym("setsockopt"), alSym("lfd"), 1, 2, alSym("one_i"), 4},
							[]any{alSym("memset"), []any{alSym("i64->ptr"), alSym("sa_i")}, 0, 16},
							[]any{
								alSym("store"),
								alSym("i16"),
								[]any{alSym("i64->ptr"), alSym("sa_i")},
								0,
								[]any{alSym("trunc"), alSym("i16"), 2},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("sa_i")},
								2,
								[]any{
									alSym("trunc"),
									alSym("i8"),
									[]any{alSym("and"), []any{alSym("shr"), alSym("port"), 8}, 255},
								},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("sa_i")},
								3,
								[]any{alSym("trunc"), alSym("i8"), []any{alSym("and"), alSym("port"), 255}},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("sa_i")},
								4,
								[]any{alSym("trunc"), alSym("i32"), alSym("bind_ip")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), []any{alSym("sys"), alSym("bind"), alSym("lfd"), alSym("sa_i"), 16}, 0},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("close"), alSym("lfd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), []any{alSym("sys"), alSym("listen"), alSym("lfd"), 1024}, 0},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("close"), alSym("lfd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("tailcall"), "rt_acr_tcp_listen_publish", alSym("lfd"), 16},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_listen_reuseport",
			[]any{[]any{alSym("port_val"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("pw"), alSym("i64"), []any{alSym("val->i64"), alSym("port_val")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("pw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("raw_p"), alSym("i64"), []any{alSym("sar"), alSym("pw"), 3}},
						[]any{
							alSym("bind_ip"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("<"), alSym("raw_p"), 0}, 0, 16777343},
						},
						[]any{
							alSym("port"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("raw_p"), 0},
								[]any{alSym("-"), 0, alSym("raw_p")},
								alSym("raw_p"),
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("port"), 0}, []any{alSym(">"), alSym("port"), 65535}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("lfd"), alSym("i64"), []any{alSym("sys"), alSym("socket"), 2, 526337, 0}}},
						[]any{alSym("if"), []any{alSym("<"), alSym("lfd"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("one_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
								[]any{alSym("sa_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("one_i")},
								0,
								[]any{alSym("trunc"), alSym("i32"), 1},
							},
							[]any{alSym("sys-void"), alSym("setsockopt"), alSym("lfd"), 1, 2, alSym("one_i"), 4},
							[]any{
								alSym("if"),
								[]any{
									alSym("<"),
									[]any{alSym("sys"), alSym("setsockopt"), alSym("lfd"), 1, 15, alSym("one_i"), 4},
									0,
								},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("close"), alSym("lfd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("memset"), []any{alSym("i64->ptr"), alSym("sa_i")}, 0, 16},
							[]any{
								alSym("store"),
								alSym("i16"),
								[]any{alSym("i64->ptr"), alSym("sa_i")},
								0,
								[]any{alSym("trunc"), alSym("i16"), 2},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("sa_i")},
								2,
								[]any{
									alSym("trunc"),
									alSym("i8"),
									[]any{alSym("and"), []any{alSym("shr"), alSym("port"), 8}, 255},
								},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("sa_i")},
								3,
								[]any{alSym("trunc"), alSym("i8"), []any{alSym("and"), alSym("port"), 255}},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("sa_i")},
								4,
								[]any{alSym("trunc"), alSym("i32"), alSym("bind_ip")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), []any{alSym("sys"), alSym("bind"), alSym("lfd"), alSym("sa_i"), 16}, 0},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("close"), alSym("lfd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), []any{alSym("sys"), alSym("listen"), alSym("lfd"), 1024}, 0},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("close"), alSym("lfd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("tailcall"), "rt_acr_tcp_listen_publish", alSym("lfd"), 16},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp6_listen_reuseport",
			[]any{[]any{alSym("port_val"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("pw"), alSym("i64"), []any{alSym("val->i64"), alSym("port_val")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("pw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("raw_p"), alSym("i64"), []any{alSym("sar"), alSym("pw"), 3}},
						[]any{
							alSym("loopback"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("<"), alSym("raw_p"), 0}, 0, 1},
						},
						[]any{
							alSym("port"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("raw_p"), 0},
								[]any{alSym("-"), 0, alSym("raw_p")},
								alSym("raw_p"),
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("port"), 0}, []any{alSym(">"), alSym("port"), 65535}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("lfd"), alSym("i64"), []any{alSym("sys"), alSym("socket"), 10, 526337, 0}}},
						[]any{alSym("if"), []any{alSym("<"), alSym("lfd"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("one_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
								[]any{alSym("sa_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("one_i")},
								0,
								[]any{alSym("trunc"), alSym("i32"), 1},
							},
							[]any{alSym("sys-void"), alSym("setsockopt"), alSym("lfd"), 1, 2, alSym("one_i"), 4},
							[]any{
								alSym("if"),
								[]any{
									alSym("<"),
									[]any{alSym("sys"), alSym("setsockopt"), alSym("lfd"), 1, 15, alSym("one_i"), 4},
									0,
								},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("close"), alSym("lfd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("memset"), []any{alSym("i64->ptr"), alSym("sa_i")}, 0, 28},
							[]any{
								alSym("store"),
								alSym("i16"),
								[]any{alSym("i64->ptr"), alSym("sa_i")},
								0,
								[]any{alSym("trunc"), alSym("i16"), 10},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("sa_i")},
								2,
								[]any{
									alSym("trunc"),
									alSym("i8"),
									[]any{alSym("and"), []any{alSym("shr"), alSym("port"), 8}, 255},
								},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("sa_i")},
								3,
								[]any{alSym("trunc"), alSym("i8"), []any{alSym("and"), alSym("port"), 255}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("loopback"), 0},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("sa_i")},
									23,
									[]any{alSym("trunc"), alSym("i8"), 1},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), []any{alSym("sys"), alSym("bind"), alSym("lfd"), alSym("sa_i"), 28}, 0},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("close"), alSym("lfd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), []any{alSym("sys"), alSym("listen"), alSym("lfd"), 1024}, 0},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("close"), alSym("lfd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("tailcall"), "rt_acr_tcp_listen_publish", alSym("lfd"), 28},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_accept",
			[]any{[]any{alSym("lfd_val"), alSym("val")}, []any{alSym("timeout_ms_val"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lw"), alSym("i64"), []any{alSym("val->i64"), alSym("lfd_val")}},
					[]any{alSym("tw"), alSym("i64"), []any{alSym("val->i64"), alSym("timeout_ms_val")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("lw"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("tw"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("lh"), alSym("i64"), []any{alSym("sar"), alSym("lw"), 3}},
						[]any{alSym("lfd"), alSym("i64"), []any{alSym("call"), "rt_acr_tcp_fd_get", alSym("lh")}},
						[]any{alSym("tmo_ms"), alSym("i64"), []any{alSym("sar"), alSym("tw"), 3}},
						[]any{alSym("deadline"), alSym("i64"), -1},
						[]any{alSym("cfd"), alSym("i64"), -1},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("lfd"), 0}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("set!"),
							alSym("cfd"),
							[]any{alSym("sys"), alSym("accept4"), alSym("lfd"), 0, 0, 526336},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("cfd"), -4}, []any{alSym("continue")}},
						[]any{alSym("if"), []any{alSym(">="), alSym("cfd"), 0}, []any{alSym("break")}},
						[]any{alSym("if"), []any{alSym("!="), alSym("cfd"), -11}, []any{alSym("break")}},
						[]any{alSym("if"), []any{alSym("=="), alSym("tmo_ms"), 0}, []any{alSym("break")}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("wdl"), alSym("i64"), -1}},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("tmo_ms"), 0},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("d2"), alSym("i64")}, []any{alSym("w2"), alSym("i64")}},
									[]any{alSym("call"), "rt_acr_net_wait_dl", alSym("deadline"), alSym("tmo_ms")},
									[]any{alSym("set!"), alSym("deadline"), alSym("d2")},
									[]any{alSym("set!"), alSym("wdl"), alSym("w2")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("and"), []any{alSym(">"), alSym("tmo_ms"), 0}, []any{alSym("<"), alSym("wdl"), 0}},
								[]any{alSym("break")},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("<="),
									[]any{
										alSym("call"),
										"rt_acr_reactor_wait_fd_dl",
										alSym("lfd"),
										1,
										alSym("wdl"),
										[]any{alSym("+"), alSym("lh"), 1},
									},
									0,
								},
								[]any{alSym("break")},
							},
						},
					},
					[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("lh")},
					[]any{alSym("if"), []any{alSym("<"), alSym("cfd"), 0}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("one_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}}},
						[]any{
							alSym("store"),
							alSym("i32"),
							[]any{alSym("i64->ptr"), alSym("one_i")},
							0,
							[]any{alSym("trunc"), alSym("i32"), 1},
						},
						[]any{alSym("sys-void"), alSym("setsockopt"), alSym("cfd"), 6, 1, alSym("one_i"), 4},
						[]any{alSym("tailcall"), "rt_acr_tcp_fd_publish_stream", alSym("cfd")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_connect",
			[]any{
				[]any{alSym("host_str"), alSym("val")},
				[]any{alSym("port_val"), alSym("val")},
				[]any{alSym("timeout_ms_val"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("host_str")}},
					[]any{alSym("pw"), alSym("i64"), []any{alSym("val->i64"), alSym("port_val")}},
					[]any{alSym("tw"), alSym("i64"), []any{alSym("val->i64"), alSym("timeout_ms_val")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("pw"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("tw"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ho"), alSym("i64"), []any{alSym("-"), alSym("hw"), 2}},
						[]any{
							alSym("hlen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ho")}, 8},
						},
						[]any{alSym("port"), alSym("i64"), []any{alSym("sar"), alSym("pw"), 3}},
						[]any{alSym("tmo_ms"), alSym("i64"), []any{alSym("sar"), alSym("tw"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("port"), 1}, []any{alSym(">"), alSym("port"), 65535}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ip"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w2p_parse_ipv4", []any{alSym("+"), alSym("ho"), 16}, alSym("hlen")},
							},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("ip"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("fd"), alSym("i64"), []any{alSym("sys"), alSym("socket"), 2, 526337, 0}}},
							[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("one_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
									[]any{alSym("sa_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
									[]any{alSym("deadline"), alSym("i64"), -1},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), alSym("one_i")},
									0,
									[]any{alSym("trunc"), alSym("i32"), 1},
								},
								[]any{alSym("sys-void"), alSym("setsockopt"), alSym("fd"), 6, 1, alSym("one_i"), 4},
								[]any{alSym("memset"), []any{alSym("i64->ptr"), alSym("sa_i")}, 0, 16},
								[]any{
									alSym("store"),
									alSym("i16"),
									[]any{alSym("i64->ptr"), alSym("sa_i")},
									0,
									[]any{alSym("trunc"), alSym("i16"), 2},
								},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("sa_i")},
									2,
									[]any{
										alSym("trunc"),
										alSym("i8"),
										[]any{alSym("and"), []any{alSym("shr"), alSym("port"), 8}, 255},
									},
								},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("sa_i")},
									3,
									[]any{alSym("trunc"), alSym("i8"), []any{alSym("and"), alSym("port"), 255}},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), alSym("sa_i")},
									4,
									[]any{alSym("trunc"), alSym("i32"), alSym("ip")},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("tmo_ms"), 0},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("now"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
												[]any{alSym("ret"), []any{nil}},
											},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("tc"),
													alSym("i64"),
													[]any{alSym("if"), []any{alSym(">"), alSym("tmo_ms"), 86400000}, 86400000, alSym("tmo_ms")},
												},
											},
											[]any{
												alSym("set!"),
												alSym("deadline"),
												[]any{alSym("+"), alSym("now"), []any{alSym("*"), alSym("tc"), 1000000}},
											},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rc"),
											alSym("i64"),
											[]any{alSym("sys"), alSym("connect"), alSym("fd"), alSym("sa_i"), 16},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("rc"), 0},
										[]any{alSym("tailcall"), "rt_acr_tcp_fd_publish_stream", alSym("fd")},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("=="), alSym("rc"), -115},
											[]any{alSym("=="), alSym("rc"), -114},
											[]any{alSym("=="), alSym("rc"), -4},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{alSym("call"), "rt_acr_connect_wait", alSym("fd"), alSym("tmo_ms"), alSym("deadline")},
													0,
												},
												[]any{
													alSym("progn"),
													[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
													[]any{alSym("ret"), []any{nil}},
												},
											},
											[]any{alSym("tailcall"), "rt_acr_tcp_fd_publish_stream", alSym("fd")},
										},
									},
									[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_read",
			[]any{
				[]any{alSym("fd_val"), alSym("val")},
				[]any{alSym("max_bytes_val"), alSym("val")},
				[]any{alSym("timeout_ms_val"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("fw"), alSym("i64"), []any{alSym("val->i64"), alSym("fd_val")}},
					[]any{alSym("mw"), alSym("i64"), []any{alSym("val->i64"), alSym("max_bytes_val")}},
					[]any{alSym("tw"), alSym("i64"), []any{alSym("val->i64"), alSym("timeout_ms_val")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("fw"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("mw"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("tw"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("max_b"), alSym("i64"), []any{alSym("sar"), alSym("mw"), 3}},
						[]any{alSym("tmo_ms"), alSym("i64"), []any{alSym("sar"), alSym("tw"), 3}},
						[]any{alSym("th"), alSym("i64"), []any{alSym("sar"), alSym("fw"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("max_b"), 0},
							[]any{alSym(">"), alSym("max_b"), 16777216},
						},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("fd"), alSym("i64"), []any{alSym("call"), "rt_acr_tcp_fd_get", alSym("th")}}},
						[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("max_b"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("th")},
								[]any{alSym("ret"), []any{alSym("data"), "acr_d_reactor_empty"}},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("sbuf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
								[]any{alSym("buf"), alSym("i64"), 0},
								[]any{alSym("mcap"), alSym("i64"), 0},
								[]any{alSym("deadline"), alSym("i64"), -1},
								[]any{alSym("rc"), alSym("i64"), -1},
								[]any{
									alSym("tslot"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{
											alSym("load-acq"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tcp_fd_tbl"}},
											0,
										},
										[]any{alSym("shl"), []any{alSym("and"), alSym("th"), 4095}, 6},
									},
								},
								[]any{alSym("epp"), alSym("i64"), []any{alSym("call"), "rt_acr_reactor_fdep_ptr", alSym("fd")}},
								[]any{
									alSym("dtok"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tslot")}, 16},
								},
								[]any{
									alSym("wtok"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("dtok"), 0},
											[]any{alSym("!="), alSym("epp"), 0},
											[]any{alSym("!="), alSym("tmo_ms"), 0},
										},
										alSym("dtok"),
										0,
									},
								},
								[]any{alSym("dlp"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
								[]any{alSym("rel_used"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("dtok"), 0},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tslot")}, 16, 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("max_b"), 4096},
								[]any{alSym("set!"), alSym("buf"), alSym("sbuf")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("cap"),
											alSym("i64"),
											[]any{alSym("and"), []any{alSym("+"), alSym("max_b"), 4095}, -4096},
										},
										[]any{
											alSym("m"),
											alSym("i64"),
											[]any{alSym("sys"), alSym("mmap"), 0, alSym("cap"), 3, 34, -1, 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("th")},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{alSym("set!"), alSym("buf"), alSym("m")},
									[]any{alSym("set!"), alSym("mcap"), alSym("cap")},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("=="), 1, 1},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("e0"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("epp"), 0},
												0,
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load-acq"), alSym("i32"), []any{alSym("i64->ptr"), alSym("epp")}, 0},
												},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("rc"),
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("wtok"), 0},
											-11,
											[]any{alSym("sys"), alSym("recvfrom"), alSym("fd"), alSym("buf"), alSym("max_b"), 64, 0, 0},
										},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("rc"), -11},
										[]any{
											alSym("progn"),
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym(">"), alSym("rc"), 0},
													[]any{alSym("<"), alSym("rc"), alSym("max_b")},
													[]any{alSym("!="), alSym("epp"), 0},
													[]any{alSym("<"), alSym("e0"), 2147483648},
													[]any{
														alSym("=="),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tslot")}, 24},
														1,
													},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("tslot")},
													16,
													[]any{alSym("+"), alSym("e0"), 1},
												},
											},
											[]any{alSym("break")},
										},
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("tmo_ms"), 0}, []any{alSym("break")}},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("wdl"), alSym("i64"), -1},
										[]any{alSym("tk"), alSym("i64"), alSym("wtok")},
										[]any{alSym("relp"), alSym("i64"), 0},
									},
									[]any{alSym("set!"), alSym("wtok"), 0},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("tmo_ms"), 0},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("rel_used"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("rel_used"), 1},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("dlp")},
													0,
													[]any{
														alSym("*"),
														[]any{alSym("if"), []any{alSym(">"), alSym("tmo_ms"), 86400000}, 86400000, alSym("tmo_ms")},
														1000000,
													},
												},
												[]any{alSym("set!"), alSym("relp"), alSym("dlp")},
											},
											[]any{
												alSym("let-mv"),
												[]any{[]any{alSym("d2"), alSym("i64")}, []any{alSym("w2"), alSym("i64")}},
												[]any{alSym("call"), "rt_acr_net_wait_dl", alSym("deadline"), alSym("tmo_ms")},
												[]any{alSym("set!"), alSym("deadline"), alSym("d2")},
												[]any{alSym("set!"), alSym("wdl"), alSym("w2")},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym(">"), alSym("tmo_ms"), 0},
											[]any{alSym("=="), alSym("relp"), 0},
											[]any{alSym("<"), alSym("wdl"), 0},
										},
										[]any{alSym("break")},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("wr"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("relp"), 0},
													[]any{
														alSym("call"),
														"rt_acr_reactor_wait_fd_rel",
														alSym("fd"),
														1,
														alSym("relp"),
														[]any{alSym("+"), alSym("th"), 1},
														alSym("tk"),
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("tk"), 0},
														[]any{
															alSym("call"),
															"rt_acr_reactor_wait_fd_dl",
															alSym("fd"),
															1,
															alSym("wdl"),
															[]any{alSym("+"), alSym("th"), 1},
														},
														[]any{
															alSym("call"),
															"rt_acr_reactor_wait_fd_tok",
															alSym("fd"),
															1,
															alSym("wdl"),
															[]any{alSym("+"), alSym("th"), 1},
															alSym("tk"),
														},
													},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("relp"), 0},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("d"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dlp")}, 0},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym(">"), alSym("d"), 0},
													[]any{alSym("set!"), alSym("deadline"), alSym("d")},
												},
											},
										},
										[]any{alSym("if"), []any{alSym("<="), alSym("wr"), 0}, []any{alSym("break")}},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("rc"), 0},
									[]any{
										alSym("!="),
										[]any{
											alSym("and"),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tslot")}, 8},
											131072,
										},
										0,
									},
								},
								[]any{alSym("set!"), alSym("rc"), -1},
							},
							[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("th")},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("rc"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("mcap"), 0},
										[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("mcap")},
									},
									[]any{
										alSym("ret"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("rc"), 0},
											[]any{alSym("data"), "acr_d_reactor_empty"},
											[]any{nil},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("out"),
										alSym("val"),
										[]any{alSym("call"), "rt_w1s_str_from_buf", alSym("buf"), alSym("rc")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("mcap"), 0},
									[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("mcap")},
								},
								[]any{alSym("ret"), alSym("out")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_write",
			[]any{
				[]any{alSym("fd_val"), alSym("val")},
				[]any{alSym("data_str"), alSym("val")},
				[]any{alSym("timeout_ms_val"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("fw"), alSym("i64"), []any{alSym("val->i64"), alSym("fd_val")}},
					[]any{alSym("dw"), alSym("i64"), []any{alSym("val->i64"), alSym("data_str")}},
					[]any{alSym("tw"), alSym("i64"), []any{alSym("val->i64"), alSym("timeout_ms_val")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("fw"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("tw"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("and"), alSym("dw"), 7}, 5},
					[]any{
						alSym("tailcall"),
						"rt_acr_tcp_xfer",
						alSym("fd_val"),
						alSym("data_str"),
						alSym("timeout_ms_val"),
						0,
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("dw"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("th"), alSym("i64"), []any{alSym("sar"), alSym("fw"), 3}},
						[]any{alSym("fd"), alSym("i64"), []any{alSym("call"), "rt_acr_tcp_fd_get", alSym("th")}},
						[]any{alSym("tmo_ms"), alSym("i64"), []any{alSym("sar"), alSym("tw"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("dw"), 2}},
								8,
							},
						},
						[]any{alSym("deadline"), alSym("i64"), -1},
						[]any{alSym("off"), alSym("i64"), 0},
						[]any{alSym("ok"), alSym("i64"), 1},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("off"), alSym("slen")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("p"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("data_str")}, 2}, 16},
										alSym("off"),
									},
								},
								[]any{
									alSym("rc"),
									alSym("i64"),
									[]any{
										alSym("sys"),
										alSym("sendto"),
										alSym("fd"),
										alSym("p"),
										[]any{alSym("-"), alSym("slen"), alSym("off")},
										16448,
										0,
										0,
									},
								},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("rc"), -11},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("wdl"), alSym("i64"), -1}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("tmo_ms"), 0},
										[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("tmo_ms"), 0},
										[]any{
											alSym("let-mv"),
											[]any{[]any{alSym("d2"), alSym("i64")}, []any{alSym("w2"), alSym("i64")}},
											[]any{alSym("call"), "rt_acr_net_wait_dl", alSym("deadline"), alSym("tmo_ms")},
											[]any{alSym("set!"), alSym("deadline"), alSym("d2")},
											[]any{alSym("set!"), alSym("wdl"), alSym("w2")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym(">"), alSym("tmo_ms"), 0}, []any{alSym("<"), alSym("wdl"), 0}},
										[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("<="),
											[]any{
												alSym("call"),
												"rt_acr_reactor_wait_fd_dl",
												alSym("fd"),
												4,
												alSym("wdl"),
												[]any{alSym("+"), alSym("th"), 1},
											},
											0,
										},
										[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
									},
									[]any{alSym("continue")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("rc"), 0},
								[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
							},
							[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
						},
					},
					[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("th")},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("ok"), 0},
							[]any{alSym("fix-word"), []any{alSym("shl"), alSym("off"), 3}},
							[]any{nil},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_sendfile",
			[]any{
				[]any{alSym("fd_val"), alSym("val")},
				[]any{alSym("spec"), alSym("val")},
				[]any{alSym("timeout_ms_val"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 2},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("fw"), alSym("i64"), []any{alSym("val->i64"), alSym("fd_val")}},
					[]any{alSym("sw"), alSym("i64"), []any{alSym("val->i64"), alSym("spec")}},
					[]any{alSym("tw"), alSym("i64"), []any{alSym("val->i64"), alSym("timeout_ms_val")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("fw"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("tw"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("tailcall"),
					"rt_acr_tcp_xfer",
					alSym("fd_val"),
					alSym("spec"),
					alSym("timeout_ms_val"),
					1,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_xfer_live",
			[]any{[]any{alSym("act"), alSym("i64")}, []any{alSym("deadline"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 192},
					2,
				},
				[]any{alSym("ret"), 0},
			},
			[]any{alSym("if"), []any{alSym("<"), alSym("deadline"), 0}, []any{alSym("ret"), 1}},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("now"), 0},
							[]any{alSym(">="), alSym("now"), alSym("deadline")},
						},
						0,
						1,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_xfer_deadline",
			[]any{[]any{alSym("tmo_ms"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("<="), alSym("tmo_ms"), 0}, []any{alSym("ret"), -1}},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
				[]any{alSym("if"), []any{alSym("<"), alSym("now"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("ret"),
					[]any{
						alSym("+"),
						alSym("now"),
						[]any{
							alSym("*"),
							[]any{alSym("if"), []any{alSym(">"), alSym("tmo_ms"), 86400000}, 86400000, alSym("tmo_ms")},
							1000000,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_xfer",
			[]any{
				[]any{alSym("fd_val"), alSym("val")},
				[]any{alSym("spec"), alSym("val")},
				[]any{alSym("timeout_ms_val"), alSym("val")},
				[]any{alSym("allow_file"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("fw"), alSym("i64"), []any{alSym("val->i64"), alSym("fd_val")}},
					[]any{alSym("sw"), alSym("i64"), []any{alSym("val->i64"), alSym("spec")}},
					[]any{alSym("tw"), alSym("i64"), []any{alSym("val->i64"), alSym("timeout_ms_val")}},
					[]any{alSym("so"), alSym("i64"), []any{alSym("-"), alSym("sw"), 5}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 0},
								248,
							},
							104,
						},
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 8},
							5,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("e0"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 16},
						},
						[]any{
							alSym("e1"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 24},
						},
						[]any{
							alSym("e2"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 32},
						},
						[]any{
							alSym("e3"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 40},
						},
						[]any{
							alSym("e4"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 48},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("e0"), 7}, 0},
							[]any{alSym("!="), []any{alSym("and"), alSym("e1"), 7}, 2},
							[]any{alSym("!="), []any{alSym("and"), alSym("e2"), 7}, 0},
							[]any{alSym("!="), []any{alSym("and"), alSym("e3"), 7}, 0},
							[]any{alSym("!="), []any{alSym("and"), alSym("e4"), 7}, 2},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_num"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("op"), alSym("i64"), []any{alSym("sar"), alSym("e0"), 3}},
							[]any{alSym("th"), alSym("i64"), []any{alSym("sar"), alSym("fw"), 3}},
							[]any{alSym("tmo_ms"), alSym("i64"), []any{alSym("sar"), alSym("tw"), 3}},
							[]any{alSym("a"), alSym("i64"), []any{alSym("sar"), alSym("e2"), 3}},
							[]any{alSym("b"), alSym("i64"), []any{alSym("sar"), alSym("e3"), 3}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("if"), []any{alSym("=="), alSym("op"), 1}, 1, 0},
								alSym("allow_file"),
							},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("op"), 3},
							[]any{
								alSym("ret"),
								[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("call"), "rt_acr_uring_probe"}, 3}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("op"), 4},
							[]any{
								alSym("ret"),
								[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("call"), "rt_acr_uring_shards"}, 3}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("op"), 5},
							[]any{
								alSym("ret"),
								[]any{
									alSym("fix-word"),
									[]any{alSym("shl"), []any{alSym("call"), "rt_acr_uring_test_stat", alSym("a")}, 3},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("op"), 6},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("fd"), alSym("i64"), []any{alSym("call"), "rt_acr_tcp_fd_get", alSym("th")}}},
								[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("rc"), alSym("i64"), []any{alSym("sys"), alSym("shutdown"), alSym("fd"), 1}}},
									[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("th")},
									[]any{
										alSym("ret"),
										[]any{alSym("if"), []any{alSym("<"), alSym("rc"), 0}, []any{nil}, []any{alSym("fix-word"), 0}},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("op"), 1},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w1s_chk_cap", 2},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("po"),
											alSym("i64"),
											[]any{
												alSym("-"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("spec")}, 5}},
													24,
												},
												2,
											},
										},
										[]any{
											alSym("plen"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("po")}, 8},
										},
										[]any{alSym("pstack"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("<"), alSym("a"), 0},
											[]any{alSym("<="), alSym("plen"), 0},
											[]any{alSym(">="), alSym("plen"), 4096},
										},
										[]any{alSym("ret"), []any{alSym("fix-word"), -8}},
									},
									[]any{
										alSym("let-mv"),
										[]any{[]any{alSym("cpath"), alSym("i64")}, []any{alSym("_pcap"), alSym("i64")}},
										[]any{
											alSym("call"),
											"rt_acr_dio_detach_cstr",
											[]any{alSym("+"), alSym("po"), 16},
											alSym("plen"),
											alSym("pstack"),
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("cpath"), 0},
											[]any{alSym("ret"), []any{alSym("fix-word"), -8}},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("deadline"),
													alSym("i64"),
													[]any{alSym("call"), "rt_acr_xfer_deadline", alSym("tmo_ms")},
												},
												[]any{alSym("act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}},
												[]any{alSym("fd"), alSym("i64"), []any{alSym("call"), "rt_acr_tcp_fd_get", alSym("th")}},
											},
											[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
											[]any{
												alSym("let-mv"),
												[]any{[]any{alSym("ffd"), alSym("i64")}, []any{alSym("rem"), alSym("i64")}},
												[]any{alSym("call"), "rt_acr_tcp_file_open", alSym("cpath"), alSym("a"), alSym("b")},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("xlen"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i64"),
																[]any{
																	alSym("i64->ptr"),
																	[]any{
																		alSym("-"),
																		[]any{
																			alSym("load"),
																			alSym("i64"),
																			[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("spec")}, 5}},
																			48,
																		},
																		2,
																	},
																},
																8,
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("<"), alSym("ffd"), 0},
														[]any{
															alSym("progn"),
															[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("th")},
															[]any{alSym("ret"), []any{alSym("fix-word"), -8}},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym(">="), []any{alSym("+"), alSym("rem"), alSym("xlen")}, 1152921504606846976},
														[]any{
															alSym("progn"),
															[]any{alSym("sys-void"), alSym("close"), alSym("ffd")},
															[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("th")},
															[]any{alSym("ret"), []any{alSym("fix-word"), -8}},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), []any{alSym("call"), "rt_acr_xfer_live", alSym("act"), alSym("deadline")}, 0},
														[]any{
															alSym("progn"),
															[]any{alSym("sys-void"), alSym("close"), alSym("ffd")},
															[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("th")},
															[]any{alSym("ret"), []any{nil}},
														},
													},
													[]any{
														alSym("let"),
														[]any{[]any{alSym("off"), alSym("i64"), 0}, []any{alSym("ok"), alSym("i64"), 1}},
														[]any{
															alSym("while"),
															[]any{alSym("<"), alSym("off"), alSym("xlen")},
															[]any{
																alSym("if"),
																[]any{alSym("=="), []any{alSym("call"), "rt_acr_xfer_live", alSym("act"), alSym("deadline")}, 0},
																[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
															},
															[]any{
																alSym("let*"),
																[]any{
																	[]any{
																		alSym("xs"),
																		alSym("i64"),
																		[]any{
																			alSym("load"),
																			alSym("i64"),
																			[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("spec")}, 5}},
																			48,
																		},
																	},
																	[]any{
																		alSym("p"),
																		alSym("i64"),
																		[]any{alSym("+"), []any{alSym("+"), []any{alSym("-"), alSym("xs"), 2}, 16}, alSym("off")},
																	},
																	[]any{alSym("left"), alSym("i64"), []any{alSym("-"), alSym("xlen"), alSym("off")}},
																	[]any{
																		alSym("chunk"),
																		alSym("i64"),
																		[]any{alSym("if"), []any{alSym(">"), alSym("left"), 262144}, 262144, alSym("left")},
																	},
																	[]any{
																		alSym("rc"),
																		alSym("i64"),
																		[]any{
																			alSym("sys"),
																			alSym("sendto"),
																			alSym("fd"),
																			alSym("p"),
																			alSym("chunk"),
																			[]any{
																				alSym("if"),
																				[]any{
																					alSym("or"),
																					[]any{alSym(">"), alSym("rem"), 0},
																					[]any{alSym("<"), alSym("chunk"), alSym("left")},
																				},
																				49216,
																				16448,
																			},
																			0,
																			0,
																		},
																	},
																},
																[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
																[]any{
																	alSym("if"),
																	[]any{alSym("=="), alSym("rc"), -11},
																	[]any{
																		alSym("progn"),
																		[]any{
																			alSym("if"),
																			[]any{alSym("=="), alSym("tmo_ms"), 0},
																			[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
																		},
																		[]any{
																			alSym("let-mv"),
																			[]any{[]any{alSym("wr"), alSym("i64")}, []any{alSym("d2"), alSym("i64")}},
																			[]any{
																				alSym("call"),
																				"rt_acr_reactor_wait_op",
																				alSym("fd"),
																				4,
																				alSym("deadline"),
																				alSym("tmo_ms"),
																				[]any{alSym("+"), alSym("th"), 1},
																				0,
																			},
																			[]any{alSym("set!"), alSym("deadline"), alSym("d2")},
																			[]any{
																				alSym("if"),
																				[]any{alSym("<="), alSym("wr"), 0},
																				[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
																			},
																		},
																		[]any{alSym("continue")},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("<="), alSym("rc"), 0},
																	[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
																},
																[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
															},
														},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("stp"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}}},
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("stp")}, 0, alSym("a")},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), alSym("stp")},
																8,
																alSym("deadline"),
															},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("sent"),
																		alSym("i64"),
																		[]any{
																			alSym("if"),
																			[]any{alSym("!="), alSym("ok"), 0},
																			[]any{
																				alSym("call"),
																				"rt_acr_tcp_sendfile_impl",
																				alSym("th"),
																				alSym("fd"),
																				alSym("ffd"),
																				alSym("rem"),
																				alSym("tmo_ms"),
																				alSym("stp"),
																			},
																			-1,
																		},
																	},
																},
																[]any{alSym("sys-void"), alSym("close"), alSym("ffd")},
																[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("th")},
																[]any{
																	alSym("ret"),
																	[]any{
																		alSym("if"),
																		[]any{alSym("<"), alSym("sent"), 0},
																		[]any{nil},
																		[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("off"), alSym("sent")}, 3}},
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
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("op"), 2},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("fd"), alSym("i64"), []any{alSym("call"), "rt_acr_tcp_fd_get", alSym("th")}}},
								[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("sfd"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("a"), alSym("th")},
												-1,
												[]any{alSym("call"), "rt_acr_tcp_fd_get", alSym("a")},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("sfd"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("th")},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("tot"),
												alSym("i64"),
												[]any{
													alSym("call"),
													"rt_acr_tcp_splice_impl",
													alSym("th"),
													alSym("fd"),
													alSym("a"),
													alSym("sfd"),
													alSym("b"),
													alSym("tmo_ms"),
												},
											},
										},
										[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("a")},
										[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("th")},
										[]any{
											alSym("ret"),
											[]any{
												alSym("if"),
												[]any{alSym("<"), alSym("tot"), 0},
												[]any{nil},
												[]any{alSym("fix-word"), []any{alSym("shl"), alSym("tot"), 3}},
											},
										},
									},
								},
							},
						},
						[]any{alSym("ret"), []any{nil}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_file_open",
			[]any{
				[]any{alSym("cpath"), alSym("i64")},
				[]any{alSym("off"), alSym("i64")},
				[]any{alSym("cnt"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("nofollow"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, 131072, 32768},
					},
					[]any{
						alSym("oflags"),
						alSym("i64"),
						[]any{
							alSym("or"),
							526336,
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								alSym("nofollow"),
								0,
							},
						},
					},
					[]any{
						alSym("ffd"),
						alSym("i64"),
						[]any{alSym("sys"), alSym("openat"), -100, alSym("cpath"), alSym("oflags"), 0},
					},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("ffd"), 0}, []any{alSym("ret"), -1, 0}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("st_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 48}}},
						[]any{
							alSym("src"),
							alSym("i64"),
							[]any{alSym("call"), "rt_acr_dio_stat_fd", alSym("ffd"), alSym("st_i")},
						},
						[]any{
							alSym("mode"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("src"), 0},
								0,
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st_i")}, 0},
							},
						},
						[]any{
							alSym("fsize"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("src"), 0},
								0,
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st_i")}, 8},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("src"), 0},
							[]any{alSym("!="), []any{alSym("and"), alSym("mode"), 61440}, 32768},
							[]any{alSym("<"), alSym("fsize"), 0},
							[]any{alSym(">="), alSym("fsize"), 1152921504606846976},
							[]any{alSym(">"), alSym("off"), alSym("fsize")},
							[]any{
								alSym("and"),
								[]any{alSym(">="), alSym("cnt"), 0},
								[]any{alSym(">"), alSym("cnt"), []any{alSym("-"), alSym("fsize"), alSym("off")}},
							},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("sys-void"), alSym("close"), alSym("ffd")},
							[]any{alSym("ret"), -1, 0},
						},
					},
					[]any{
						alSym("ret"),
						alSym("ffd"),
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("cnt"), 0},
							[]any{alSym("-"), alSym("fsize"), alSym("off")},
							alSym("cnt"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_sendfile_impl",
			[]any{
				[]any{alSym("th"), alSym("i64")},
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("ffd"), alSym("i64")},
				[]any{alSym("rem0"), alSym("i64")},
				[]any{alSym("tmo_ms"), alSym("i64")},
				[]any{alSym("stp"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("offp"), alSym("i64"), alSym("stp")},
					[]any{alSym("act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}},
					[]any{alSym("rem"), alSym("i64"), alSym("rem0")},
					[]any{alSym("tot"), alSym("i64"), 0},
					[]any{
						alSym("deadline"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("stp")}, 8},
					},
					[]any{alSym("ok"), alSym("i64"), 1},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("rem"), 0},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("call"), "rt_acr_xfer_live", alSym("act"), alSym("deadline")}, 0},
						[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_acr_sys_sendfile",
									alSym("fd"),
									alSym("ffd"),
									alSym("offp"),
									[]any{alSym("if"), []any{alSym(">"), alSym("rem"), 1048576}, 1048576, alSym("rem")},
								},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("rc"), -11},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("tmo_ms"), 0},
									[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
								},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("wr"), alSym("i64")}, []any{alSym("d2"), alSym("i64")}},
									[]any{
										alSym("call"),
										"rt_acr_reactor_wait_op",
										alSym("fd"),
										4,
										alSym("deadline"),
										alSym("tmo_ms"),
										[]any{alSym("+"), alSym("th"), 1},
										0,
									},
									[]any{alSym("set!"), alSym("deadline"), alSym("d2")},
									[]any{
										alSym("if"),
										[]any{alSym("<="), alSym("wr"), 0},
										[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
									},
								},
								[]any{alSym("continue")},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("break")}},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
						},
						[]any{alSym("set!"), alSym("tot"), []any{alSym("+"), alSym("tot"), alSym("rc")}},
						[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), alSym("rc")}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("ok"), 0},
						[]any{alSym("=="), []any{alSym("call"), "rt_acr_xfer_live", alSym("act"), alSym("deadline")}, 0},
					},
					[]any{alSym("set!"), alSym("ok"), 0},
				},
				[]any{alSym("ret"), []any{alSym("if"), []any{alSym("!="), alSym("ok"), 0}, alSym("tot"), -1}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_splice_impl",
			[]any{
				[]any{alSym("th"), alSym("i64")},
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("sh"), alSym("i64")},
				[]any{alSym("sfd"), alSym("i64")},
				[]any{alSym("cnt"), alSym("i64")},
				[]any{alSym("tmo_ms"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("pfds"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
					[]any{
						alSym("deadline"),
						alSym("i64"),
						[]any{alSym("call"), "rt_acr_xfer_deadline", alSym("tmo_ms")},
					},
					[]any{alSym("act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}},
					[]any{alSym("prc"), alSym("i64"), []any{alSym("sys"), alSym("pipe2"), alSym("pfds"), 526336}},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("prc"), 0}, []any{alSym("ret"), -1}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("pr"),
							alSym("i64"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("pfds")}, 0},
							},
						},
						[]any{
							alSym("pw"),
							alSym("i64"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("pfds")}, 4},
							},
						},
						[]any{alSym("tot"), alSym("i64"), 0},
						[]any{alSym("since"), alSym("i64"), 0},
						[]any{alSym("inpipe"), alSym("i64"), 0},
						[]any{alSym("eof"), alSym("i64"), 0},
						[]any{alSym("ok"), alSym("i64"), 1},
					},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("ok"), 0},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("call"), "rt_acr_xfer_live", alSym("act"), alSym("deadline")}, 0},
							[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("since"), 65536},
							[]any{alSym("set!"), alSym("since"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("inpipe"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("!="), alSym("eof"), 0},
										[]any{
											alSym("and"),
											[]any{alSym(">="), alSym("cnt"), 0},
											[]any{alSym(">="), alSym("tot"), alSym("cnt")},
										},
									},
									[]any{alSym("break")},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("want"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("<"), alSym("cnt"), 0},
													[]any{alSym(">"), []any{alSym("-"), alSym("cnt"), alSym("tot")}, 65536},
												},
												65536,
												[]any{alSym("-"), alSym("cnt"), alSym("tot")},
											},
										},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("rc"),
												alSym("i64"),
												[]any{alSym("call"), "rt_acr_sys_splice", alSym("sfd"), 0, alSym("pw"), 0, alSym("want"), 3},
											},
										},
										[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("rc"), -11},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("tmo_ms"), 0},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
												},
												[]any{
													alSym("let-mv"),
													[]any{[]any{alSym("wr"), alSym("i64")}, []any{alSym("d2"), alSym("i64")}},
													[]any{
														alSym("call"),
														"rt_acr_reactor_wait_op",
														alSym("sfd"),
														1,
														alSym("deadline"),
														alSym("tmo_ms"),
														[]any{alSym("+"), alSym("sh"), 1},
														[]any{alSym("+"), alSym("th"), 1},
													},
													[]any{alSym("set!"), alSym("deadline"), alSym("d2")},
													[]any{alSym("if"), []any{alSym("<="), alSym("wr"), 0}, []any{alSym("set!"), alSym("ok"), 0}},
												},
												[]any{alSym("continue")},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("rc"), 0},
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("=="), []any{alSym("call"), "rt_acr_tcp_fd_live_p", alSym("sh")}, 0},
													[]any{alSym("=="), []any{alSym("call"), "rt_acr_tcp_fd_live_p", alSym("th")}, 0},
												},
												[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
												[]any{alSym("progn"), []any{alSym("set!"), alSym("eof"), 1}, []any{alSym("continue")}},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("rc"), 0},
											[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
										},
										[]any{alSym("set!"), alSym("inpipe"), alSym("rc")},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("rc"),
										alSym("i64"),
										[]any{alSym("call"), "rt_acr_sys_splice", alSym("pr"), 0, alSym("fd"), 0, alSym("inpipe"), 3},
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("rc"), -11},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("tmo_ms"), 0},
											[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
										},
										[]any{
											alSym("let-mv"),
											[]any{[]any{alSym("wr"), alSym("i64")}, []any{alSym("d2"), alSym("i64")}},
											[]any{
												alSym("call"),
												"rt_acr_reactor_wait_op",
												alSym("fd"),
												4,
												alSym("deadline"),
												alSym("tmo_ms"),
												[]any{alSym("+"), alSym("th"), 1},
												[]any{alSym("+"), alSym("sh"), 1},
											},
											[]any{alSym("set!"), alSym("deadline"), alSym("d2")},
											[]any{alSym("if"), []any{alSym("<="), alSym("wr"), 0}, []any{alSym("set!"), alSym("ok"), 0}},
										},
										[]any{alSym("continue")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<="), alSym("rc"), 0},
									[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
								},
								[]any{alSym("set!"), alSym("inpipe"), []any{alSym("-"), alSym("inpipe"), alSym("rc")}},
								[]any{alSym("set!"), alSym("since"), []any{alSym("+"), alSym("since"), alSym("rc")}},
								[]any{alSym("set!"), alSym("tot"), []any{alSym("+"), alSym("tot"), alSym("rc")}},
							},
						},
					},
					[]any{alSym("sys-void"), alSym("close"), alSym("pr")},
					[]any{alSym("sys-void"), alSym("close"), alSym("pw")},
					[]any{alSym("ret"), []any{alSym("if"), []any{alSym("!="), alSym("ok"), 0}, alSym("tot"), -1}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_uring_probe",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("android"), []any{alSym("ret"), -38}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("params"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), 128},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("params"), alSym("i")}},
								0,
								0,
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("rfd"),
									alSym("i64"),
									[]any{alSym("call"), "rt_acr_sys_io_uring_setup", 4, alSym("params")},
								},
							},
							[]any{alSym("if"), []any{alSym("<"), alSym("rfd"), 0}, []any{alSym("ret"), alSym("rfd")}},
							[]any{alSym("sys-void"), alSym("close"), alSym("rfd")},
							[]any{alSym("ret"), 1},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_close",
			[]any{[]any{alSym("fd_val"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("fw"), alSym("i64"), []any{alSym("val->i64"), alSym("fd_val")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("fw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("th"), alSym("i64"), []any{alSym("sar"), alSym("fw"), 3}},
						[]any{alSym("fd"), alSym("i64"), []any{alSym("call"), "rt_acr_tcp_fd_take", alSym("th")}},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("call-void"),
						"rt_acr_reactor_cancel_key_fd",
						[]any{alSym("+"), alSym("th"), 1},
						alSym("fd"),
					},
					[]any{alSym("sys-void"), alSym("shutdown"), alSym("fd"), 2},
					[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("th")},
					[]any{alSym("ret"), []any{alSym("true")}},
				},
			},
		},
	}
}

// Return Alien-S v2 routines for IPv6 parsing/formatting, IPv6 TCP, and non-blocking UDP.
// local
func xaAcrReactorV6UdpRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_parse_ipv6",
			[]any{
				[]any{alSym("s_ptr"), alSym("i64")},
				[]any{alSym("slen"), alSym("i64")},
				[]any{alSym("out16"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("slen"), 9},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("lc"),
							alSym("i64"),
							[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_reactor_localhost"}},
						},
						[]any{alSym("eq_p"), alSym("i64"), 1},
						[]any{alSym("k"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), 9},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("s_ptr")}, alSym("k")},
								},
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("lc")}, alSym("k")},
								},
							},
							[]any{alSym("progn"), []any{alSym("set!"), alSym("eq_p"), 0}, []any{alSym("break")}},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("eq_p"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("memset"), []any{alSym("i64->ptr"), alSym("out16")}, 0, 16},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("out16")},
								15,
								[]any{alSym("trunc"), alSym("i8"), 1},
							},
							[]any{alSym("ret"), 1},
						},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("<"), alSym("slen"), 2}, []any{alSym(">"), alSym("slen"), 45}},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("groups"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
					[]any{alSym("ng"), alSym("i64"), 0},
					[]any{alSym("dc_idx"), alSym("i64"), -1},
					[]any{alSym("pos"), alSym("i64"), 0},
				},
				[]any{alSym("memset"), []any{alSym("i64->ptr"), alSym("groups")}, 0, 16},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("s_ptr")}, 0},
						},
						58,
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("s_ptr")}, 1},
								},
								58,
							},
							[]any{alSym("ret"), 0},
						},
						[]any{alSym("set!"), alSym("dc_idx"), 0},
						[]any{alSym("set!"), alSym("pos"), 2},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("pos"), alSym("slen")},
					[]any{alSym("if"), []any{alSym(">="), alSym("ng"), 8}, []any{alSym("ret"), 0}},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("gstart"), alSym("i64"), alSym("pos")},
							[]any{alSym("gval"), alSym("i64"), 0},
							[]any{alSym("nd"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("pos"), alSym("slen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("s_ptr")}, alSym("pos")},
										},
									},
									[]any{alSym("d"), alSym("i64"), -1},
								},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym(">="), alSym("c"), 48}, []any{alSym("<="), alSym("c"), 57}},
									[]any{alSym("set!"), alSym("d"), []any{alSym("-"), alSym("c"), 48}},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym(">="), alSym("c"), 97}, []any{alSym("<="), alSym("c"), 102}},
										[]any{alSym("set!"), alSym("d"), []any{alSym("-"), alSym("c"), 87}},
										[]any{
											alSym("if"),
											[]any{alSym("and"), []any{alSym(">="), alSym("c"), 65}, []any{alSym("<="), alSym("c"), 70}},
											[]any{alSym("set!"), alSym("d"), []any{alSym("-"), alSym("c"), 55}},
										},
									},
								},
								[]any{alSym("if"), []any{alSym("<"), alSym("d"), 0}, []any{alSym("break")}},
								[]any{
									alSym("set!"),
									alSym("gval"),
									[]any{alSym("or"), []any{alSym("shl"), alSym("gval"), 4}, alSym("d")},
								},
								[]any{alSym("set!"), alSym("nd"), []any{alSym("+"), alSym("nd"), 1}},
								[]any{alSym("if"), []any{alSym(">"), alSym("nd"), 4}, []any{alSym("ret"), 0}},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("nd"), 0}, []any{alSym("ret"), 0}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("<"), alSym("pos"), alSym("slen")},
								[]any{
									alSym("=="),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("s_ptr")}, alSym("pos")},
									},
									46,
								},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("and"), []any{alSym("=="), alSym("ng"), 0}, []any{alSym("<"), alSym("dc_idx"), 0}},
										[]any{alSym(">"), alSym("ng"), 6},
									},
									[]any{alSym("ret"), 0},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("ip4"),
											alSym("i64"),
											[]any{
												alSym("call"),
												"rt_w2p_parse_ipv4",
												[]any{alSym("+"), alSym("s_ptr"), alSym("gstart")},
												[]any{alSym("-"), alSym("slen"), alSym("gstart")},
											},
										},
									},
									[]any{alSym("if"), []any{alSym("<"), alSym("ip4"), 0}, []any{alSym("ret"), 0}},
									[]any{
										alSym("store"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), alSym("groups")},
										[]any{alSym("*"), alSym("ng"), 2},
										[]any{alSym("trunc"), alSym("i8"), []any{alSym("and"), alSym("ip4"), 255}},
									},
									[]any{
										alSym("store"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), alSym("groups")},
										[]any{alSym("+"), []any{alSym("*"), alSym("ng"), 2}, 1},
										[]any{
											alSym("trunc"),
											alSym("i8"),
											[]any{alSym("and"), []any{alSym("shr"), alSym("ip4"), 8}, 255},
										},
									},
									[]any{
										alSym("store"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), alSym("groups")},
										[]any{alSym("+"), []any{alSym("*"), alSym("ng"), 2}, 2},
										[]any{
											alSym("trunc"),
											alSym("i8"),
											[]any{alSym("and"), []any{alSym("shr"), alSym("ip4"), 16}, 255},
										},
									},
									[]any{
										alSym("store"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), alSym("groups")},
										[]any{alSym("+"), []any{alSym("*"), alSym("ng"), 2}, 3},
										[]any{
											alSym("trunc"),
											alSym("i8"),
											[]any{alSym("and"), []any{alSym("shr"), alSym("ip4"), 24}, 255},
										},
									},
									[]any{alSym("set!"), alSym("ng"), []any{alSym("+"), alSym("ng"), 2}},
									[]any{alSym("set!"), alSym("pos"), alSym("slen")},
									[]any{alSym("break")},
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), alSym("groups")},
							[]any{alSym("*"), alSym("ng"), 2},
							[]any{
								alSym("trunc"),
								alSym("i8"),
								[]any{alSym("and"), []any{alSym("shr"), alSym("gval"), 8}, 255},
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), alSym("groups")},
							[]any{alSym("+"), []any{alSym("*"), alSym("ng"), 2}, 1},
							[]any{alSym("trunc"), alSym("i8"), []any{alSym("and"), alSym("gval"), 255}},
						},
						[]any{alSym("set!"), alSym("ng"), []any{alSym("+"), alSym("ng"), 1}},
						[]any{alSym("if"), []any{alSym("=="), alSym("pos"), alSym("slen")}, []any{alSym("break")}},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("s_ptr")}, alSym("pos")},
								},
								58,
							},
							[]any{alSym("ret"), 0},
						},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
						[]any{alSym("if"), []any{alSym("=="), alSym("pos"), alSym("slen")}, []any{alSym("ret"), 0}},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("s_ptr")}, alSym("pos")},
								},
								58,
							},
							[]any{
								alSym("progn"),
								[]any{alSym("if"), []any{alSym(">="), alSym("dc_idx"), 0}, []any{alSym("ret"), 0}},
								[]any{alSym("set!"), alSym("dc_idx"), alSym("ng")},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
								[]any{alSym("if"), []any{alSym("=="), alSym("pos"), alSym("slen")}, []any{alSym("break")}},
							},
						},
					},
				},
				[]any{alSym("memset"), []any{alSym("i64->ptr"), alSym("out16")}, 0, 16},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("dc_idx"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("if"), []any{alSym("!="), alSym("ng"), 8}, []any{alSym("ret"), 0}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("i"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), 16},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("out16")},
									alSym("i"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("groups")}, alSym("i")},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{alSym("ret"), 1},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("if"), []any{alSym(">="), alSym("ng"), 8}, []any{alSym("ret"), 0}},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("head_b"), alSym("i64"), []any{alSym("*"), alSym("dc_idx"), 2}},
								[]any{alSym("zero_b"), alSym("i64"), []any{alSym("*"), []any{alSym("-"), 8, alSym("ng")}, 2}},
								[]any{
									alSym("tail_b"),
									alSym("i64"),
									[]any{alSym("*"), []any{alSym("-"), alSym("ng"), alSym("dc_idx")}, 2},
								},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("head_b")},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("out16")},
									alSym("i"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("groups")}, alSym("i")},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{alSym("set!"), alSym("i"), 0},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("tail_b")},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("out16")},
									[]any{alSym("+"), []any{alSym("+"), alSym("head_b"), alSym("zero_b")}, alSym("i")},
									[]any{
										alSym("load"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), alSym("groups")},
										[]any{alSym("+"), alSym("head_b"), alSym("i")},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{alSym("ret"), 1},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_fmt_ipv4",
			[]any{[]any{alSym("ip_ptr"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("buf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 24}}},
					[]any{alSym("pos"), alSym("i64"), 0},
					[]any{alSym("oct"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("oct"), 4},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("oct"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("buf")},
								alSym("pos"),
								[]any{alSym("trunc"), alSym("i8"), 46},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("v"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("ip_ptr")}, alSym("oct")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("v"), 100},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("d0"), alSym("i64"), []any{alSym("sdiv"), alSym("v"), 100}},
									[]any{
										alSym("r0"),
										alSym("i64"),
										[]any{alSym("-"), alSym("v"), []any{alSym("*"), alSym("d0"), 100}},
									},
									[]any{alSym("d1"), alSym("i64"), []any{alSym("sdiv"), alSym("r0"), 10}},
									[]any{
										alSym("d2"),
										alSym("i64"),
										[]any{alSym("-"), alSym("r0"), []any{alSym("*"), alSym("d1"), 10}},
									},
								},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("buf")},
									alSym("pos"),
									[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), 48, alSym("d0")}},
								},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("buf")},
									[]any{alSym("+"), alSym("pos"), 1},
									[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), 48, alSym("d1")}},
								},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("buf")},
									[]any{alSym("+"), alSym("pos"), 2},
									[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), 48, alSym("d2")}},
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 3}},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("v"), 10},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("d1"), alSym("i64"), []any{alSym("sdiv"), alSym("v"), 10}},
										[]any{
											alSym("d2"),
											alSym("i64"),
											[]any{alSym("-"), alSym("v"), []any{alSym("*"), alSym("d1"), 10}},
										},
									},
									[]any{
										alSym("store"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), alSym("buf")},
										alSym("pos"),
										[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), 48, alSym("d1")}},
									},
									[]any{
										alSym("store"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), alSym("buf")},
										[]any{alSym("+"), alSym("pos"), 1},
										[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), 48, alSym("d2")}},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 2}},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), alSym("buf")},
										alSym("pos"),
										[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), 48, alSym("v")}},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("oct"), []any{alSym("+"), alSym("oct"), 1}},
				},
				[]any{alSym("ret"), []any{alSym("call"), "rt_w1s_str_from_buf", alSym("buf"), alSym("pos")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_fmt_ipv6",
			[]any{[]any{alSym("addr16"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 64}}},
					[]any{alSym("buf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 48}}},
					[]any{alSym("i"), alSym("i64"), 0},
					[]any{alSym("best_pos"), alSym("i64"), -1},
					[]any{alSym("best_len"), alSym("i64"), 0},
					[]any{alSym("cur_pos"), alSym("i64"), -1},
					[]any{alSym("cur_len"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), 8},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("hi"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), alSym("addr16")},
										[]any{alSym("*"), alSym("i"), 2},
									},
								},
							},
							[]any{
								alSym("lo"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), alSym("addr16")},
										[]any{alSym("+"), []any{alSym("*"), alSym("i"), 2}, 1},
									},
								},
							},
							[]any{
								alSym("w"),
								alSym("i64"),
								[]any{alSym("or"), []any{alSym("shl"), alSym("hi"), 8}, alSym("lo")},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("ws")},
							[]any{alSym("*"), alSym("i"), 8},
							alSym("w"),
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("w"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("cur_pos"), 0},
									[]any{alSym("set!"), alSym("cur_pos"), alSym("i")},
								},
								[]any{alSym("set!"), alSym("cur_len"), []any{alSym("+"), alSym("cur_len"), 1}},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym(">="), alSym("cur_len"), 2},
										[]any{alSym(">"), alSym("cur_len"), alSym("best_len")},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("best_pos"), alSym("cur_pos")},
										[]any{alSym("set!"), alSym("best_len"), alSym("cur_len")},
									},
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("cur_pos"), -1},
								[]any{alSym("set!"), alSym("cur_len"), 0},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("pos"), alSym("i64"), 0}},
					[]any{alSym("set!"), alSym("i"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), 8},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">="), alSym("best_len"), 2},
								[]any{alSym("=="), alSym("i"), alSym("best_pos")},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("buf")},
									alSym("pos"),
									[]any{alSym("trunc"), alSym("i8"), 58},
								},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("buf")},
									[]any{alSym("+"), alSym("pos"), 1},
									[]any{alSym("trunc"), alSym("i8"), 58},
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 2}},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("best_len")}},
								[]any{alSym("continue")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("i"), 0},
								[]any{
									alSym("not"),
									[]any{
										alSym("and"),
										[]any{alSym(">="), alSym("best_len"), 2},
										[]any{alSym("=="), alSym("i"), []any{alSym("+"), alSym("best_pos"), alSym("best_len")}},
									},
								},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("buf")},
									alSym("pos"),
									[]any{alSym("trunc"), alSym("i8"), 58},
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
							},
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
										[]any{alSym("i64->ptr"), alSym("ws")},
										[]any{alSym("*"), alSym("i"), 8},
									},
								},
								[]any{alSym("started"), alSym("i64"), 0},
								[]any{alSym("sh"), alSym("i64"), 12},
							},
							[]any{
								alSym("while"),
								[]any{alSym(">="), alSym("sh"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("nib"),
											alSym("i64"),
											[]any{alSym("and"), []any{alSym("shr"), alSym("w"), alSym("sh")}, 15},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("!="), alSym("nib"), 0},
											[]any{alSym("!="), alSym("started"), 0},
											[]any{alSym("=="), alSym("sh"), 0},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("ch"),
													alSym("i64"),
													[]any{
														alSym("if"),
														[]any{alSym("<"), alSym("nib"), 10},
														[]any{alSym("+"), 48, alSym("nib")},
														[]any{alSym("+"), 87, alSym("nib")},
													},
												},
											},
											[]any{
												alSym("store"),
												alSym("i8"),
												[]any{alSym("i64->ptr"), alSym("buf")},
												alSym("pos"),
												[]any{alSym("trunc"), alSym("i8"), alSym("ch")},
											},
											[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
											[]any{alSym("set!"), alSym("started"), 1},
										},
									},
								},
								[]any{alSym("set!"), alSym("sh"), []any{alSym("-"), alSym("sh"), 4}},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret"), []any{alSym("call"), "rt_w1s_str_from_buf", alSym("buf"), alSym("pos")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp6_listen",
			[]any{[]any{alSym("port_val"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("pw"), alSym("i64"), []any{alSym("val->i64"), alSym("port_val")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("pw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("raw_p"), alSym("i64"), []any{alSym("sar"), alSym("pw"), 3}},
						[]any{
							alSym("loopback"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("<"), alSym("raw_p"), 0}, 0, 1},
						},
						[]any{
							alSym("port"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("raw_p"), 0},
								[]any{alSym("-"), 0, alSym("raw_p")},
								alSym("raw_p"),
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("port"), 0}, []any{alSym(">"), alSym("port"), 65535}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("lfd"), alSym("i64"), []any{alSym("sys"), alSym("socket"), 10, 526337, 0}}},
						[]any{alSym("if"), []any{alSym("<"), alSym("lfd"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("one_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
								[]any{alSym("sa_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("one_i")},
								0,
								[]any{alSym("trunc"), alSym("i32"), 1},
							},
							[]any{alSym("sys-void"), alSym("setsockopt"), alSym("lfd"), 1, 2, alSym("one_i"), 4},
							[]any{alSym("memset"), []any{alSym("i64->ptr"), alSym("sa_i")}, 0, 28},
							[]any{
								alSym("store"),
								alSym("i16"),
								[]any{alSym("i64->ptr"), alSym("sa_i")},
								0,
								[]any{alSym("trunc"), alSym("i16"), 10},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("sa_i")},
								2,
								[]any{
									alSym("trunc"),
									alSym("i8"),
									[]any{alSym("and"), []any{alSym("shr"), alSym("port"), 8}, 255},
								},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("sa_i")},
								3,
								[]any{alSym("trunc"), alSym("i8"), []any{alSym("and"), alSym("port"), 255}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("loopback"), 0},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("sa_i")},
									23,
									[]any{alSym("trunc"), alSym("i8"), 1},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), []any{alSym("sys"), alSym("bind"), alSym("lfd"), alSym("sa_i"), 28}, 0},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("close"), alSym("lfd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), []any{alSym("sys"), alSym("listen"), alSym("lfd"), 1024}, 0},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("close"), alSym("lfd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("tailcall"), "rt_acr_tcp_listen_publish", alSym("lfd"), 28},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp6_connect",
			[]any{
				[]any{alSym("host_str"), alSym("val")},
				[]any{alSym("port_val"), alSym("val")},
				[]any{alSym("timeout_ms_val"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("host_str")}},
					[]any{alSym("pw"), alSym("i64"), []any{alSym("val->i64"), alSym("port_val")}},
					[]any{alSym("tw"), alSym("i64"), []any{alSym("val->i64"), alSym("timeout_ms_val")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("pw"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("tw"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ho"), alSym("i64"), []any{alSym("-"), alSym("hw"), 2}},
						[]any{
							alSym("hlen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ho")}, 8},
						},
						[]any{alSym("port"), alSym("i64"), []any{alSym("sar"), alSym("pw"), 3}},
						[]any{alSym("tmo_ms"), alSym("i64"), []any{alSym("sar"), alSym("tw"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("port"), 1}, []any{alSym(">"), alSym("port"), 65535}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sa_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}}},
						[]any{alSym("memset"), []any{alSym("i64->ptr"), alSym("sa_i")}, 0, 28},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{
									alSym("call"),
									"rt_acr_parse_ipv6",
									[]any{alSym("+"), alSym("ho"), 16},
									alSym("hlen"),
									[]any{alSym("+"), alSym("sa_i"), 8},
								},
								0,
							},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("fd"), alSym("i64"), []any{alSym("sys"), alSym("socket"), 10, 526337, 0}}},
							[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("one_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
									[]any{alSym("deadline"), alSym("i64"), -1},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), alSym("one_i")},
									0,
									[]any{alSym("trunc"), alSym("i32"), 1},
								},
								[]any{alSym("sys-void"), alSym("setsockopt"), alSym("fd"), 6, 1, alSym("one_i"), 4},
								[]any{
									alSym("store"),
									alSym("i16"),
									[]any{alSym("i64->ptr"), alSym("sa_i")},
									0,
									[]any{alSym("trunc"), alSym("i16"), 10},
								},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("sa_i")},
									2,
									[]any{
										alSym("trunc"),
										alSym("i8"),
										[]any{alSym("and"), []any{alSym("shr"), alSym("port"), 8}, 255},
									},
								},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("sa_i")},
									3,
									[]any{alSym("trunc"), alSym("i8"), []any{alSym("and"), alSym("port"), 255}},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("tmo_ms"), 0},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("now"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
												[]any{alSym("ret"), []any{nil}},
											},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("tc"),
													alSym("i64"),
													[]any{alSym("if"), []any{alSym(">"), alSym("tmo_ms"), 86400000}, 86400000, alSym("tmo_ms")},
												},
											},
											[]any{
												alSym("set!"),
												alSym("deadline"),
												[]any{alSym("+"), alSym("now"), []any{alSym("*"), alSym("tc"), 1000000}},
											},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rc"),
											alSym("i64"),
											[]any{alSym("sys"), alSym("connect"), alSym("fd"), alSym("sa_i"), 28},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("rc"), 0},
										[]any{alSym("tailcall"), "rt_acr_tcp_fd_publish_stream", alSym("fd")},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("=="), alSym("rc"), -115},
											[]any{alSym("=="), alSym("rc"), -114},
											[]any{alSym("=="), alSym("rc"), -4},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{alSym("call"), "rt_acr_connect_wait", alSym("fd"), alSym("tmo_ms"), alSym("deadline")},
													0,
												},
												[]any{
													alSym("progn"),
													[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
													[]any{alSym("ret"), []any{nil}},
												},
											},
											[]any{alSym("tailcall"), "rt_acr_tcp_fd_publish_stream", alSym("fd")},
										},
									},
									[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_udp_bind",
			[]any{[]any{alSym("host_str"), alSym("val")}, []any{alSym("port_val"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("host_str")}},
					[]any{alSym("pw"), alSym("i64"), []any{alSym("val->i64"), alSym("port_val")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("pw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ho"), alSym("i64"), []any{alSym("-"), alSym("hw"), 2}},
						[]any{
							alSym("hlen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ho")}, 8},
						},
						[]any{alSym("port"), alSym("i64"), []any{alSym("sar"), alSym("pw"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("port"), 0}, []any{alSym(">"), alSym("port"), 65535}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("sa_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}},
							[]any{alSym("sa_out_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}},
							[]any{alSym("alen_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
							[]any{alSym("af"), alSym("i64"), 0},
							[]any{alSym("salen"), alSym("i64"), 0},
						},
						[]any{alSym("memset"), []any{alSym("i64->ptr"), alSym("sa_i")}, 0, 28},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("hlen"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("af"), 2},
								[]any{alSym("set!"), alSym("salen"), 16},
								[]any{
									alSym("store"),
									alSym("i16"),
									[]any{alSym("i64->ptr"), alSym("sa_i")},
									0,
									[]any{alSym("trunc"), alSym("i16"), 2},
								},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("sa_i")},
									2,
									[]any{
										alSym("trunc"),
										alSym("i8"),
										[]any{alSym("and"), []any{alSym("shr"), alSym("port"), 8}, 255},
									},
								},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("sa_i")},
									3,
									[]any{alSym("trunc"), alSym("i8"), []any{alSym("and"), alSym("port"), 255}},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), alSym("sa_i")},
									4,
									[]any{alSym("trunc"), alSym("i32"), 0},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ip4"),
										alSym("i64"),
										[]any{alSym("call"), "rt_w2p_parse_ipv4", []any{alSym("+"), alSym("ho"), 16}, alSym("hlen")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("ip4"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("af"), 2},
										[]any{alSym("set!"), alSym("salen"), 16},
										[]any{
											alSym("store"),
											alSym("i16"),
											[]any{alSym("i64->ptr"), alSym("sa_i")},
											0,
											[]any{alSym("trunc"), alSym("i16"), 2},
										},
										[]any{
											alSym("store"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), alSym("sa_i")},
											2,
											[]any{
												alSym("trunc"),
												alSym("i8"),
												[]any{alSym("and"), []any{alSym("shr"), alSym("port"), 8}, 255},
											},
										},
										[]any{
											alSym("store"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), alSym("sa_i")},
											3,
											[]any{alSym("trunc"), alSym("i8"), []any{alSym("and"), alSym("port"), 255}},
										},
										[]any{
											alSym("store"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), alSym("sa_i")},
											4,
											[]any{alSym("trunc"), alSym("i32"), alSym("ip4")},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{
												alSym("call"),
												"rt_acr_parse_ipv6",
												[]any{alSym("+"), alSym("ho"), 16},
												alSym("hlen"),
												[]any{alSym("+"), alSym("sa_i"), 8},
											},
											0,
										},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("af"), 10},
											[]any{alSym("set!"), alSym("salen"), 28},
											[]any{
												alSym("store"),
												alSym("i16"),
												[]any{alSym("i64->ptr"), alSym("sa_i")},
												0,
												[]any{alSym("trunc"), alSym("i16"), 10},
											},
											[]any{
												alSym("store"),
												alSym("i8"),
												[]any{alSym("i64->ptr"), alSym("sa_i")},
												2,
												[]any{
													alSym("trunc"),
													alSym("i8"),
													[]any{alSym("and"), []any{alSym("shr"), alSym("port"), 8}, 255},
												},
											},
											[]any{
												alSym("store"),
												alSym("i8"),
												[]any{alSym("i64->ptr"), alSym("sa_i")},
												3,
												[]any{alSym("trunc"), alSym("i8"), []any{alSym("and"), alSym("port"), 255}},
											},
										},
										[]any{alSym("ret"), []any{nil}},
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("fd"), alSym("i64"), []any{alSym("sys"), alSym("socket"), alSym("af"), 526338, 0}}},
							[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("<"),
									[]any{alSym("sys"), alSym("bind"), alSym("fd"), alSym("sa_i"), alSym("salen")},
									0,
								},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("memset"), []any{alSym("i64->ptr"), alSym("sa_out_i")}, 0, 28},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("alen_i")},
								0,
								[]any{alSym("trunc"), alSym("i32"), 28},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("<"),
									[]any{alSym("call"), "rt_acr_sys_getsockname", alSym("fd"), alSym("sa_out_i"), alSym("alen_i")},
									0,
								},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("hi"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sa_out_i")}, 2},
										},
									},
									[]any{
										alSym("lo"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sa_out_i")}, 3},
										},
									},
									[]any{
										alSym("bport"),
										alSym("i64"),
										[]any{alSym("or"), []any{alSym("shl"), alSym("hi"), 8}, alSym("lo")},
									},
									[]any{
										alSym("pub"),
										alSym("val"),
										[]any{alSym("call"), "rt_acr_tcp_fd_publish_kind", alSym("fd"), 2},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("val->i64"), alSym("pub")}, 7},
									[]any{alSym("ret"), []any{nil}},
								},
								[]any{
									alSym("tailcall"),
									"rt_b_cons",
									alSym("pub"),
									[]any{alSym("fix-word"), []any{alSym("shl"), alSym("bport"), 3}},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_udp_send_to",
			[]any{
				[]any{alSym("fd_val"), alSym("val")},
				[]any{alSym("host_str"), alSym("val")},
				[]any{alSym("port_val"), alSym("val")},
				[]any{alSym("data_str"), alSym("val")},
				[]any{alSym("timeout_ms_val"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("fw"), alSym("i64"), []any{alSym("val->i64"), alSym("fd_val")}},
					[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("host_str")}},
					[]any{alSym("pw"), alSym("i64"), []any{alSym("val->i64"), alSym("port_val")}},
					[]any{alSym("dw"), alSym("i64"), []any{alSym("val->i64"), alSym("data_str")}},
					[]any{alSym("tw"), alSym("i64"), []any{alSym("val->i64"), alSym("timeout_ms_val")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("fw"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("pw"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("tw"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("dw"), 7}, 2},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ho"), alSym("i64"), []any{alSym("-"), alSym("hw"), 2}},
						[]any{
							alSym("hlen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ho")}, 8},
						},
						[]any{alSym("port"), alSym("i64"), []any{alSym("sar"), alSym("pw"), 3}},
						[]any{alSym("tmo_ms"), alSym("i64"), []any{alSym("sar"), alSym("tw"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("port"), 1}, []any{alSym(">"), alSym("port"), 65535}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("sa_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}},
							[]any{alSym("salen"), alSym("i64"), 0},
						},
						[]any{alSym("memset"), []any{alSym("i64->ptr"), alSym("sa_i")}, 0, 28},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("ip4"),
									alSym("i64"),
									[]any{alSym("call"), "rt_w2p_parse_ipv4", []any{alSym("+"), alSym("ho"), 16}, alSym("hlen")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("ip4"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("salen"), 16},
									[]any{
										alSym("store"),
										alSym("i16"),
										[]any{alSym("i64->ptr"), alSym("sa_i")},
										0,
										[]any{alSym("trunc"), alSym("i16"), 2},
									},
									[]any{
										alSym("store"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), alSym("sa_i")},
										2,
										[]any{
											alSym("trunc"),
											alSym("i8"),
											[]any{alSym("and"), []any{alSym("shr"), alSym("port"), 8}, 255},
										},
									},
									[]any{
										alSym("store"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), alSym("sa_i")},
										3,
										[]any{alSym("trunc"), alSym("i8"), []any{alSym("and"), alSym("port"), 255}},
									},
									[]any{
										alSym("store"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), alSym("sa_i")},
										4,
										[]any{alSym("trunc"), alSym("i32"), alSym("ip4")},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("call"),
											"rt_acr_parse_ipv6",
											[]any{alSym("+"), alSym("ho"), 16},
											alSym("hlen"),
											[]any{alSym("+"), alSym("sa_i"), 8},
										},
										0,
									},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("salen"), 28},
										[]any{
											alSym("store"),
											alSym("i16"),
											[]any{alSym("i64->ptr"), alSym("sa_i")},
											0,
											[]any{alSym("trunc"), alSym("i16"), 10},
										},
										[]any{
											alSym("store"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), alSym("sa_i")},
											2,
											[]any{
												alSym("trunc"),
												alSym("i8"),
												[]any{alSym("and"), []any{alSym("shr"), alSym("port"), 8}, 255},
											},
										},
										[]any{
											alSym("store"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), alSym("sa_i")},
											3,
											[]any{alSym("trunc"), alSym("i8"), []any{alSym("and"), alSym("port"), 255}},
										},
									},
									[]any{alSym("ret"), []any{nil}},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("th"), alSym("i64"), []any{alSym("sar"), alSym("fw"), 3}},
								[]any{alSym("fd"), alSym("i64"), []any{alSym("call"), "rt_acr_tcp_fd_get", alSym("th")}},
								[]any{alSym("deadline"), alSym("i64"), -1},
								[]any{alSym("rc"), alSym("i64"), -1},
							},
							[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
							[]any{
								alSym("while"),
								[]any{alSym("=="), 1, 1},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("doff"),
											alSym("i64"),
											[]any{alSym("-"), []any{alSym("val->i64"), alSym("data_str")}, 2},
										},
										[]any{
											alSym("slen"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("doff")}, 8},
										},
									},
									[]any{
										alSym("set!"),
										alSym("rc"),
										[]any{
											alSym("sys"),
											alSym("sendto"),
											alSym("fd"),
											[]any{alSym("+"), alSym("doff"), 16},
											alSym("slen"),
											16448,
											alSym("sa_i"),
											alSym("salen"),
										},
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
								[]any{alSym("if"), []any{alSym("!="), alSym("rc"), -11}, []any{alSym("break")}},
								[]any{alSym("if"), []any{alSym("=="), alSym("tmo_ms"), 0}, []any{alSym("break")}},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("wdl"), alSym("i64"), -1}},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("tmo_ms"), 0},
										[]any{
											alSym("let-mv"),
											[]any{[]any{alSym("d2"), alSym("i64")}, []any{alSym("w2"), alSym("i64")}},
											[]any{alSym("call"), "rt_acr_net_wait_dl", alSym("deadline"), alSym("tmo_ms")},
											[]any{alSym("set!"), alSym("deadline"), alSym("d2")},
											[]any{alSym("set!"), alSym("wdl"), alSym("w2")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym(">"), alSym("tmo_ms"), 0}, []any{alSym("<"), alSym("wdl"), 0}},
										[]any{alSym("break")},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("<="),
											[]any{
												alSym("call"),
												"rt_acr_reactor_wait_fd_dl",
												alSym("fd"),
												4,
												alSym("wdl"),
												[]any{alSym("+"), alSym("th"), 1},
											},
											0,
										},
										[]any{alSym("break")},
									},
								},
							},
							[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("th")},
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("rc"), 0},
									[]any{nil},
									[]any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_udp_recv_from",
			[]any{
				[]any{alSym("fd_val"), alSym("val")},
				[]any{alSym("max_bytes_val"), alSym("val")},
				[]any{alSym("timeout_ms_val"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("fw"), alSym("i64"), []any{alSym("val->i64"), alSym("fd_val")}},
					[]any{alSym("mw"), alSym("i64"), []any{alSym("val->i64"), alSym("max_bytes_val")}},
					[]any{alSym("tw"), alSym("i64"), []any{alSym("val->i64"), alSym("timeout_ms_val")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("fw"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("mw"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("tw"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("max_b"), alSym("i64"), []any{alSym("sar"), alSym("mw"), 3}},
						[]any{alSym("tmo_ms"), alSym("i64"), []any{alSym("sar"), alSym("tw"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("max_b"), 0},
							[]any{alSym(">"), alSym("max_b"), 16777216},
						},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("th"), alSym("i64"), []any{alSym("sar"), alSym("fw"), 3}},
							[]any{alSym("fd"), alSym("i64"), []any{alSym("call"), "rt_acr_tcp_fd_get", alSym("th")}},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("sbuf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
								[]any{alSym("sa_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
								[]any{alSym("alen_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
								[]any{alSym("buf"), alSym("i64"), 0},
								[]any{alSym("mcap"), alSym("i64"), 0},
								[]any{alSym("deadline"), alSym("i64"), -1},
								[]any{alSym("rc"), alSym("i64"), -1},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("max_b"), 4096},
								[]any{alSym("set!"), alSym("buf"), alSym("sbuf")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("cap"),
											alSym("i64"),
											[]any{alSym("and"), []any{alSym("+"), alSym("max_b"), 4095}, -4096},
										},
										[]any{
											alSym("m"),
											alSym("i64"),
											[]any{alSym("sys"), alSym("mmap"), 0, alSym("cap"), 3, 34, -1, 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("th")},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{alSym("set!"), alSym("buf"), alSym("m")},
									[]any{alSym("set!"), alSym("mcap"), alSym("cap")},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("=="), 1, 1},
								[]any{alSym("memset"), []any{alSym("i64->ptr"), alSym("sa_i")}, 0, 128},
								[]any{
									alSym("store"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), alSym("alen_i")},
									0,
									[]any{alSym("trunc"), alSym("i32"), 128},
								},
								[]any{
									alSym("set!"),
									alSym("rc"),
									[]any{
										alSym("sys"),
										alSym("recvfrom"),
										alSym("fd"),
										alSym("buf"),
										alSym("max_b"),
										64,
										alSym("sa_i"),
										alSym("alen_i"),
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
								[]any{alSym("if"), []any{alSym("!="), alSym("rc"), -11}, []any{alSym("break")}},
								[]any{alSym("if"), []any{alSym("=="), alSym("tmo_ms"), 0}, []any{alSym("break")}},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("wdl"), alSym("i64"), -1}},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("tmo_ms"), 0},
										[]any{
											alSym("let-mv"),
											[]any{[]any{alSym("d2"), alSym("i64")}, []any{alSym("w2"), alSym("i64")}},
											[]any{alSym("call"), "rt_acr_net_wait_dl", alSym("deadline"), alSym("tmo_ms")},
											[]any{alSym("set!"), alSym("deadline"), alSym("d2")},
											[]any{alSym("set!"), alSym("wdl"), alSym("w2")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym(">"), alSym("tmo_ms"), 0}, []any{alSym("<"), alSym("wdl"), 0}},
										[]any{alSym("break")},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("<="),
											[]any{
												alSym("call"),
												"rt_acr_reactor_wait_fd_dl",
												alSym("fd"),
												1,
												alSym("wdl"),
												[]any{alSym("+"), alSym("th"), 1},
											},
											0,
										},
										[]any{alSym("break")},
									},
								},
							},
							[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("th")},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("rc"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("mcap"), 0},
										[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("mcap")},
									},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("payload"),
										alSym("val"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("rc"), 0},
											[]any{alSym("data"), "acr_d_reactor_empty"},
											[]any{alSym("call"), "rt_w1s_str_from_buf", alSym("buf"), alSym("rc")},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("mcap"), 0},
									[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("mcap")},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("fam"),
											alSym("i64"),
											[]any{
												alSym("and"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("sa_i")}, 0},
												},
												65535,
											},
										},
										[]any{
											alSym("phi"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sa_i")}, 2},
											},
										},
										[]any{
											alSym("plo"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sa_i")}, 3},
											},
										},
										[]any{
											alSym("pport"),
											alSym("i64"),
											[]any{alSym("or"), []any{alSym("shl"), alSym("phi"), 8}, alSym("plo")},
										},
										[]any{
											alSym("peer_ip"),
											alSym("val"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("fam"), 2},
												[]any{alSym("call"), "rt_acr_fmt_ipv4", []any{alSym("+"), alSym("sa_i"), 4}},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("fam"), 10},
													[]any{alSym("call"), "rt_acr_fmt_ipv6", []any{alSym("+"), alSym("sa_i"), 8}},
													[]any{alSym("data"), "acr_d_reactor_empty"},
												},
											},
										},
										[]any{
											alSym("l2"),
											alSym("val"),
											[]any{
												alSym("call"),
												"rt_b_cons",
												[]any{alSym("fix-word"), []any{alSym("shl"), alSym("pport"), 3}},
												[]any{nil},
											},
										},
										[]any{
											alSym("l1"),
											alSym("val"),
											[]any{alSym("call"), "rt_b_cons", alSym("peer_ip"), alSym("l2")},
										},
									},
									[]any{alSym("tailcall"), "rt_b_cons", alSym("payload"), alSym("l1")},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_udp_close",
			[]any{[]any{alSym("fd_val"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_acr_tcp_close", alSym("fd_val")},
		},
	}
}

// Return additional static .data forms for distributed node diagnostics and ALNODE02 handshake labels.
// local
func xaAcrReactorNodeDataForms() any {
	return []any{
		[]any{
			alSym("data"),
			"acr_d_node_msg_cookie",
			"string",
			"node-listen/node-connect require env ALIEN_NODE_COOKIE (shared secret, 16..256 bytes)\n",
		},
		[]any{alSym("data"), "acr_d_node_msg_net_err", "string", "ACR node network error\n"},
		[]any{
			alSym("data"),
			"acr_d_node_msg_no_peer",
			"string",
			"send: no node-connect connection to the destination node\n",
		},
		[]any{
			alSym("data"),
			"acr_d_node_msg_send_err",
			"string",
			"send: remote node connection failed or stayed full for 1 s (dropped; node-connect again)\n",
		},
		[]any{
			alSym("data"),
			"acr_d_node_msg_bind_err",
			"string",
			"node-listen: cannot bind or listen on the node port (address already in use?)\n",
		},
		[]any{
			alSym("data"),
			"acr_d_node_msg_host",
			"string",
			"node-connect: host must be a dotted-quad IPv4 address or localhost\n",
		},
		[]any{
			alSym("data"),
			"acr_d_node_msg_auth",
			"string",
			"node-connect: peer failed ALIEN_NODE_COOKIE authentication (wrong cookie, or not an Alien node)\n",
		},
		[]any{
			alSym("data"),
			"acr_d_node_msg_nc_cap",
			"string",
			"node-connect: listener closed or refused the connection (listener at capacity, or not an Alien node); retry later\n",
		},
		[]any{
			alSym("data"),
			"acr_d_node_msg_nc_to",
			"string",
			"node-connect: timed out waiting for the listener's handshake greeting (not an Alien node, or listener overloaded)\n",
		},
		[]any{
			alSym("data"),
			"acr_d_node_msg_nc_sh",
			"string",
			"node-connect: truncated handshake greeting (listener closed the connection or timed out mid-greeting; not an Alien node?)\n",
		},
		[]any{
			alSym("data"),
			"acr_d_node_msg_nc_rst",
			"string",
			"node-connect: network error during the handshake (connection reset)\n",
		},
		[]any{
			alSym("data"),
			"acr_d_node_msg_nc_conn",
			"string",
			"node-connect: cannot reach the listener (connection refused, unreachable, or 10 s connect timeout)\n",
		},
		[]any{alSym("data"), "acr_d_node_msg_clone_err", "string", "ACR node thread creation error\n"},
		[]any{
			alSym("data"),
			"acr_d_node_msg_relisten",
			"string",
			"node-listen: this node is already listening (a repeat call needs the same node-id and port 0 or the bound port)\n",
		},
		[]any{
			alSym("data"),
			"acr_d_node_msg_id0",
			"string",
			"node-listen/node-connect: node ids 0 (the local alias of pids minted before node-listen) and 4294967295 (unroutable remote pids) are reserved; use 1..4294967294\n",
		},
		[]any{alSym("data"), "acr_d_node_magic", "raw", []any{65, 76, 78, 79, 68, 69, 48, 50}},
		[]any{alSym("data"), "acr_d_node_lbl_c", "raw", []any{65, 76, 78, 79, 68, 69, 45, 67}},
		[]any{alSym("data"), "acr_d_node_lbl_s", "raw", []any{65, 76, 78, 79, 68, 69, 45, 83}},
	}
}

// Return Alien-S v2 routines for ACR distributed node-listen, node-connect and remote send primitives.
// local
func xaAcrReactorNodeRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_node_backoff",
			[]any{[]any{alSym("wake_ns"), alSym("i64")}},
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
						alSym("let"),
						[]any{[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}}},
						[]any{alSym("store"), alSym("i64"), alSym("ts"), 0, 0},
						[]any{alSym("store"), alSym("i64"), alSym("ts"), 8, 50000},
						[]any{alSym("sys-void"), alSym("nanosleep"), []any{alSym("ptr->i64"), alSym("ts")}, 0},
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
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122928}},
						0,
						2,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122936}},
						0,
						alSym("wake_ns"),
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
			alSym("routine"),
			"rt_acr_node_lock_peer",
			[]any{[]any{alSym("peer"), alSym("i64")}, []any{alSym("dl_ns"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("lk"), alSym("i64"), []any{alSym("+"), alSym("peer"), 16}}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0},
							0,
						},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
							[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 0, 1},
							[]any{alSym("if"), alSym("ok"), []any{alSym("ret"), 0}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("now"), 0},
								[]any{alSym(">="), alSym("now"), alSym("dl_ns")},
							},
							[]any{alSym("ret"), -1},
						},
						[]any{alSym("call-void"), "rt_acr_node_backoff", []any{alSym("+"), alSym("now"), 50000}},
					},
				},
				[]any{alSym("ret"), -1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_node_wait_dl",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("events"), alSym("i64")},
				[]any{alSym("dl_ns"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("now"), 0},
						[]any{alSym(">="), alSym("now"), alSym("dl_ns")},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("wms"),
							alSym("i64"),
							[]any{
								alSym("sdiv"),
								[]any{alSym("+"), []any{alSym("-"), alSym("dl_ns"), alSym("now")}, 999999},
								1000000,
							},
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_acr_reactor_wait_fd",
						alSym("fd"),
						alSym("events"),
						[]any{alSym("if"), []any{alSym("<"), alSym("wms"), 1}, 1, alSym("wms")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_node_xfer",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("is_write"), alSym("i64")},
				[]any{alSym("dl_ns"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("off"), alSym("i64"), 0}, []any{alSym("rc"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("off"), alSym("n")},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("is_write"), 0},
						[]any{
							alSym("set!"),
							alSym("rc"),
							[]any{
								alSym("sys"),
								alSym("sendto"),
								alSym("fd"),
								[]any{alSym("+"), alSym("buf"), alSym("off")},
								[]any{alSym("-"), alSym("n"), alSym("off")},
								16448,
								0,
								0,
							},
						},
						[]any{
							alSym("set!"),
							alSym("rc"),
							[]any{
								alSym("sys"),
								alSym("recvfrom"),
								alSym("fd"),
								[]any{alSym("+"), alSym("buf"), alSym("off")},
								[]any{alSym("-"), alSym("n"), alSym("off")},
								64,
								0,
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("rc"), 0},
						[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("rc"), -4},
							[]any{
								alSym("progn"),
								[]any{alSym("if"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("ret"), alSym("off"), 0}},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("rc"), -11},
									[]any{alSym("ret"), alSym("off"), alSym("rc")},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("wr"),
											alSym("i64"),
											[]any{
												alSym("call"),
												"rt_acr_node_wait_dl",
												alSym("fd"),
												[]any{alSym("if"), []any{alSym("!="), alSym("is_write"), 0}, 4, 1},
												alSym("dl_ns"),
											},
										},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("wr"), 0}, []any{alSym("ret"), alSym("off"), -11}},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("wr"), 0},
										[]any{alSym("ret"), alSym("off"), alSym("wr")},
									},
								},
							},
						},
					},
				},
				[]any{alSym("ret"), alSym("off"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_node_client_hs",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("ck_p"), alSym("i64")}, []any{alSym("ck_l"), alSym("i64")}},
				[]any{alSym("call"), "rt_w2p_cookie_get"},
				[]any{alSym("if"), []any{alSym("=="), alSym("ck_p"), 0}, []any{alSym("ret"), 0}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("sbuf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 40}}},
					[]any{alSym("ns_p"), alSym("i64"), []any{alSym("+"), alSym("sbuf"), 8}},
					[]any{alSym("cbuf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 64}}},
					[]any{alSym("cmac_p"), alSym("i64"), []any{alSym("+"), alSym("cbuf"), 32}},
					[]any{alSym("smac_rx"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}},
					[]any{alSym("smac_exp"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}},
					[]any{alSym("now1"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("now1"), 0}, []any{alSym("ret"), 5}},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("g1"), alSym("i64")}, []any{alSym("s1"), alSym("i64")}},
					[]any{
						alSym("call"),
						"rt_acr_node_xfer",
						alSym("fd"),
						alSym("sbuf"),
						40,
						0,
						[]any{alSym("+"), alSym("now1"), 5000000000},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("s1"), 1},
						[]any{
							alSym("progn"),
							[]any{alSym("if"), []any{alSym(">"), alSym("g1"), 0}, []any{alSym("ret"), 4}},
							[]any{alSym("if"), []any{alSym("=="), alSym("s1"), 0}, []any{alSym("ret"), 2}},
							[]any{alSym("if"), []any{alSym("=="), alSym("s1"), -11}, []any{alSym("ret"), 3}},
							[]any{alSym("ret"), 5},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sbuf")}, 0},
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "acr_d_node_magic"}}},
							0,
						},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("sys"), alSym("getrandom"), alSym("cbuf"), 32, 0}, 32},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{
							alSym("call"),
							"rt_w2p_mac",
							[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_node_lbl_c"}},
							alSym("ns_p"),
							alSym("cbuf"),
							alSym("cmac_p"),
						},
						0,
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("now2"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
					[]any{alSym("if"), []any{alSym("<"), alSym("now2"), 0}, []any{alSym("ret"), 5}},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("g2"), alSym("i64")}, []any{alSym("s2"), alSym("i64")}},
						[]any{
							alSym("call"),
							"rt_acr_node_xfer",
							alSym("fd"),
							alSym("cbuf"),
							64,
							1,
							[]any{alSym("+"), alSym("now2"), 5000000000},
						},
						[]any{alSym("if"), []any{alSym("!="), alSym("s2"), 1}, []any{alSym("ret"), 5}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("now3"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
					[]any{alSym("if"), []any{alSym("<"), alSym("now3"), 0}, []any{alSym("ret"), 5}},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("g3"), alSym("i64")}, []any{alSym("s3"), alSym("i64")}},
						[]any{
							alSym("call"),
							"rt_acr_node_xfer",
							alSym("fd"),
							alSym("smac_rx"),
							32,
							0,
							[]any{alSym("+"), alSym("now3"), 5000000000},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("s3"), 1},
							[]any{alSym("ret"), []any{alSym("if"), []any{alSym(">"), alSym("g3"), 0}, 2, 0}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{
							alSym("call"),
							"rt_w2p_mac",
							[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_node_lbl_s"}},
							alSym("cbuf"),
							alSym("ns_p"),
							alSym("smac_exp"),
						},
						0,
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{alSym("call"), "rt_w2p_ct_eq", alSym("smac_exp"), alSym("smac_rx"), 32},
						0,
					},
					[]any{alSym("ret"), 0},
				},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_node_dial",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("ip"), alSym("i64")},
				[]any{alSym("pi"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("one"), alSym("ptr"), []any{alSym("alloca"), 8}},
					[]any{alSym("sa"), alSym("ptr"), []any{alSym("alloca"), 16}},
				},
				[]any{alSym("store"), alSym("i32"), alSym("one"), 0, []any{alSym("trunc"), alSym("i32"), 1}},
				[]any{
					alSym("sys-void"),
					alSym("setsockopt"),
					alSym("fd"),
					6,
					1,
					[]any{alSym("ptr->i64"), alSym("one")},
					4,
				},
				[]any{alSym("memset"), alSym("sa"), []any{alSym("trunc"), alSym("i8"), 0}, 16},
				[]any{alSym("store"), alSym("i16"), alSym("sa"), 0, []any{alSym("trunc"), alSym("i16"), 2}},
				[]any{
					alSym("store"),
					alSym("i8"),
					alSym("sa"),
					2,
					[]any{alSym("trunc"), alSym("i8"), []any{alSym("shr"), alSym("pi"), 8}},
				},
				[]any{
					alSym("store"),
					alSym("i8"),
					alSym("sa"),
					3,
					[]any{alSym("trunc"), alSym("i8"), alSym("pi")},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("sa"),
					4,
					[]any{alSym("trunc"), alSym("i32"), alSym("ip")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("rc"),
							alSym("i64"),
							[]any{alSym("sys"), alSym("connect"), alSym("fd"), []any{alSym("ptr->i64"), alSym("sa")}, 16},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("rc"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("rc"), -115},
									[]any{alSym("!="), alSym("rc"), -114},
									[]any{alSym("!="), alSym("rc"), -4},
								},
								[]any{alSym("ret"), 6},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
								[]any{alSym("if"), []any{alSym("<"), alSym("now"), 0}, []any{alSym("ret"), 6}},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{
											alSym("call"),
											"rt_acr_connect_wait",
											alSym("fd"),
											10000,
											[]any{alSym("+"), alSym("now"), 10000000000},
										},
										0,
									},
									[]any{alSym("ret"), 6},
								},
							},
						},
					},
				},
				[]any{alSym("tailcall"), "rt_acr_node_client_hs", alSym("fd")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_node_peer_get",
			[]any{[]any{alSym("ni"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("plk"), alSym("i64"), []any{alSym("sym-addr"), "rt_peer_lock"}},
					[]any{alSym("bkt"), alSym("i64"), []any{alSym("and"), alSym("ni"), 255}},
					[]any{alSym("bkts_i"), alSym("i64"), []any{alSym("sym-addr"), "rt_peer_buckets"}},
					[]any{alSym("peer"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("plk")},
				[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 64},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("cur"),
							alSym("i64"),
							[]any{
								alSym("loadx"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("bkts_i")},
								alSym("bkt"),
								8,
								0,
							},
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
								alSym("ni"),
							},
							[]any{alSym("break")},
						},
						[]any{
							alSym("set!"),
							alSym("cur"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("cur"), 0},
						[]any{alSym("set!"), alSym("peer"), alSym("cur")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("new_p"), alSym("i64"), []any{alSym("call"), "rt_perm_alloc_try", 48}}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("new_p"), 0},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("np"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("new_p")}}},
									[]any{alSym("store"), alSym("i64"), alSym("np"), 0, alSym("ni")},
									[]any{alSym("store-rel"), alSym("i64"), alSym("np"), 8, -1},
									[]any{alSym("store"), alSym("i64"), alSym("np"), 16, 0},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("np"),
										24,
										[]any{
											alSym("loadx"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("bkts_i")},
											alSym("bkt"),
											8,
											0,
										},
									},
									[]any{alSym("store-rel"), alSym("i64"), alSym("np"), 32, 0},
									[]any{alSym("store"), alSym("i64"), alSym("np"), 40, 0},
									[]any{
										alSym("storex"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("bkts_i")},
										alSym("bkt"),
										8,
										0,
										alSym("new_p"),
									},
									[]any{alSym("set!"), alSym("peer"), alSym("new_p")},
								},
							},
						},
					},
				},
				[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 64},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
				[]any{alSym("ret"), alSym("peer")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_node_drop_fd_locked",
			[]any{[]any{alSym("peer"), alSym("i64")}, []any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8, -1},
			[]any{alSym("call-void"), "rt_acr_reactor_del_fd", alSym("fd"), 0},
			[]any{alSym("sys-void"), alSym("shutdown"), alSym("fd"), 2},
		},
		[]any{
			alSym("routine"),
			"rt_acr_node_write_frame",
			[]any{
				[]any{alSym("peer"), alSym("i64")},
				[]any{alSym("hdr"), alSym("i64")},
				[]any{alSym("enc"), alSym("i64")},
				[]any{alSym("plen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("mh"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 56}}},
					[]any{alSym("iov"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}},
					[]any{alSym("lk"), alSym("i64"), []any{alSym("+"), alSym("peer"), 16}},
					[]any{alSym("total"), alSym("i64"), []any{alSym("+"), alSym("plen"), 12}},
					[]any{alSym("dl"), alSym("i64"), 0},
					[]any{alSym("off"), alSym("i64"), 0},
					[]any{alSym("got"), alSym("i64"), 0},
					[]any{alSym("fd"), alSym("i64"), -1},
				},
				[]any{
					alSym("memset"),
					[]any{alSym("i64->ptr"), alSym("mh")},
					[]any{alSym("trunc"), alSym("i8"), 0},
					56,
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mh")}, 16, alSym("iov")},
				[]any{
					alSym("while"),
					[]any{alSym("=="), alSym("got"), 0},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0},
							0,
						},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
							[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 0, 1},
							[]any{alSym("if"), alSym("ok"), []any{alSym("set!"), alSym("got"), 1}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("got"), 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
							[]any{alSym("if"), []any{alSym("<"), alSym("now"), 0}, []any{alSym("ret"), 1}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("dl"), 0},
								[]any{alSym("set!"), alSym("dl"), []any{alSym("+"), alSym("now"), 999999999}},
							},
							[]any{alSym("if"), []any{alSym(">="), alSym("now"), alSym("dl")}, []any{alSym("ret"), 1}},
							[]any{alSym("call-void"), "rt_acr_node_backoff", []any{alSym("+"), alSym("now"), 50000}},
						},
					},
				},
				[]any{
					alSym("set!"),
					alSym("fd"),
					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("fd"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
						[]any{alSym("ret"), 1},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("off"), 12},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("iov")},
								0,
								[]any{alSym("+"), alSym("hdr"), alSym("off")},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("iov")},
								8,
								[]any{alSym("-"), 12, alSym("off")},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("iov")},
								16,
								[]any{alSym("+"), alSym("enc"), 24},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("iov")}, 24, alSym("plen")},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("mh")},
								24,
								[]any{alSym("if"), []any{alSym(">"), alSym("plen"), 0}, 2, 1},
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("iov")},
								0,
								[]any{alSym("+"), []any{alSym("+"), alSym("enc"), 12}, alSym("off")},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("iov")},
								8,
								[]any{alSym("-"), alSym("total"), alSym("off")},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mh")}, 24, 1},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{alSym("call"), "rt_acr_sys_sendmsg", alSym("fd"), alSym("mh"), 16448},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("rc"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("off"), alSym("total")},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
										[]any{alSym("ret"), 0},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("rc"), -4},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("rc"), -11},
										[]any{
											alSym("progn"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("dl"), 0},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("now0"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
													[]any{
														alSym("set!"),
														alSym("dl"),
														[]any{
															alSym("if"),
															[]any{alSym("<"), alSym("now0"), 0},
															1,
															[]any{alSym("+"), alSym("now0"), 999999999},
														},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym(">"), []any{alSym("call"), "rt_acr_node_wait_dl", alSym("fd"), 4, alSym("dl")}, 0},
												[]any{alSym("continue")},
											},
										},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("pnid"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 0},
											},
											[]any{
												alSym("cgen"),
												alSym("i64"),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 32},
											},
										},
										[]any{alSym("call-void"), "rt_acr_node_drop_fd_locked", alSym("peer"), alSym("fd")},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
										[]any{alSym("call-void"), "rt_acr_rmon_flush_node_gen", alSym("pnid"), alSym("cgen")},
										[]any{alSym("ret"), 1},
									},
								},
							},
						},
					},
				},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_node_send_remote",
			[]any{
				[]any{alSym("raw_pid"), alSym("i64")},
				[]any{alSym("dst_node"), alSym("i64")},
				[]any{alSym("msg"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("peer"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w2p_peer_lookup", alSym("dst_node")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("peer"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_no_peer"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{alSym("call-void"), "rt_acr_reactor_ensure"},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("enc"), alSym("i64"), []any{alSym("call"), "rt_wire_encode", alSym("msg"), 1}},
						[]any{
							alSym("plen"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("enc")}, 16},
								4294967295,
							},
						},
						[]any{alSym("hdr"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						[]any{alSym("i64->ptr"), alSym("hdr")},
						0,
						[]any{alSym("trunc"), alSym("i32"), alSym("plen")},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hdr")}, 4, alSym("raw_pid")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("st"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_acr_node_write_frame",
									alSym("peer"),
									alSym("hdr"),
									alSym("enc"),
									alSym("plen"),
								},
							},
						},
						[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("enc")},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("st"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_send_err"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{alSym("ret"), alSym("msg")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_node_send_mon_req",
			[]any{
				[]any{alSym("raw_pid"), alSym("i64")},
				[]any{alSym("dst_node"), alSym("i64")},
				[]any{alSym("peer"), alSym("i64")},
				[]any{alSym("my_node"), alSym("i64")},
				[]any{alSym("my_lid"), alSym("i64")},
				[]any{alSym("ref"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("now0"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
				[]any{alSym("if"), []any{alSym("<"), alSym("now0"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("dl"), alSym("i64"), []any{alSym("+"), alSym("now0"), 999999999}},
						[]any{alSym("lk"), alSym("i64"), []any{alSym("+"), alSym("peer"), 16}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("call"), "rt_acr_node_lock_peer", alSym("peer"), alSym("dl")}, 0},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("fd"),
								alSym("i64"),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8},
							},
							[]any{
								alSym("cgen"),
								alSym("i64"),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 32},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("<="), alSym("cgen"), 0}},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{
									alSym("call"),
									"rt_acr_rmon_add",
									alSym("ref"),
									alSym("my_node"),
									alSym("my_lid"),
									alSym("raw_pid"),
									alSym("dst_node"),
									alSym("cgen"),
								},
								0,
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
								[]any{alSym("ret"), -1},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("cbuf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 48}}},
								[]any{alSym("mh"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 56}}},
								[]any{alSym("iov"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
								[]any{alSym("off"), alSym("i64"), 0},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("cbuf")},
								0,
								[]any{alSym("trunc"), alSym("i32"), 2147483649},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("cbuf")},
								4,
								alSym("raw_pid"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("cbuf")},
								12,
								alSym("my_node"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("cbuf")},
								20,
								alSym("my_lid"),
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cbuf")}, 28, alSym("ref")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cbuf")}, 36, 0},
							[]any{
								alSym("memset"),
								[]any{alSym("i64->ptr"), alSym("mh")},
								[]any{alSym("trunc"), alSym("i8"), 0},
								56,
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mh")}, 16, alSym("iov")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mh")}, 24, 1},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("off"), 44},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("iov")},
									0,
									[]any{alSym("+"), alSym("cbuf"), alSym("off")},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("iov")},
									8,
									[]any{alSym("-"), 44, alSym("off")},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rc"),
											alSym("i64"),
											[]any{alSym("call"), "rt_acr_sys_sendmsg", alSym("fd"), alSym("mh"), 16448},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("rc"), 0},
										[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("rc"), -4},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("rc"), -11},
													[]any{
														alSym("if"),
														[]any{alSym(">"), []any{alSym("call"), "rt_acr_node_wait_dl", alSym("fd"), 4, alSym("dl")}, 0},
														[]any{alSym("continue")},
													},
												},
												[]any{alSym("call-void"), "rt_acr_node_drop_fd_locked", alSym("peer"), alSym("fd")},
												[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
												[]any{alSym("call-void"), "rt_acr_rmon_flush_node_gen", alSym("dst_node"), alSym("cgen")},
												[]any{alSym("ret"), 2},
											},
										},
									},
								},
							},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
							[]any{alSym("ret"), 1},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_node_read_exact_dl",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("timeout_ns"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("now0"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
				[]any{alSym("if"), []any{alSym("<"), alSym("now0"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("dl"), alSym("i64"), []any{alSym("+"), alSym("now0"), alSym("timeout_ns")}},
						[]any{alSym("off"), alSym("i64"), 0},
						[]any{alSym("pfd_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
						[]any{alSym("ts_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("off"), alSym("n")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("rc"),
									alSym("i64"),
									[]any{
										alSym("sys"),
										alSym("recvfrom"),
										alSym("fd"),
										[]any{alSym("+"), alSym("buf"), alSym("off")},
										[]any{alSym("-"), alSym("n"), alSym("off")},
										64,
										0,
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("rc"), 0},
								[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("rc"), -4},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym("or"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("!="), alSym("rc"), -11}},
											[]any{alSym("ret"), 0},
										},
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
												[]any{alSym("ret"), 0},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("dl"), alSym("now")}}},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("ts_i")},
													0,
													[]any{alSym("udiv"), alSym("rem"), 1000000000},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("ts_i")},
													8,
													[]any{alSym("urem"), alSym("rem"), 1000000000},
												},
												[]any{
													alSym("store"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), alSym("pfd_i")},
													0,
													[]any{alSym("trunc"), alSym("i32"), alSym("fd")},
												},
												[]any{
													alSym("store"),
													alSym("i16"),
													[]any{alSym("i64->ptr"), alSym("pfd_i")},
													4,
													[]any{alSym("trunc"), alSym("i16"), 1},
												},
												[]any{
													alSym("store"),
													alSym("i16"),
													[]any{alSym("i64->ptr"), alSym("pfd_i")},
													6,
													[]any{alSym("trunc"), alSym("i16"), 0},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("prc"),
															alSym("i64"),
															[]any{alSym("sys"), alSym("ppoll"), alSym("pfd_i"), 1, alSym("ts_i"), 0, 8},
														},
													},
													[]any{alSym("if"), []any{alSym("=="), alSym("prc"), -4}, []any{alSym("continue")}},
													[]any{alSym("if"), []any{alSym("<="), alSym("prc"), 0}, []any{alSym("ret"), 0}},
												},
											},
										},
									},
								},
							},
						},
					},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_ctrl_write_exact",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("dl_ns"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("off"), alSym("i64"), 0},
					[]any{alSym("pfd_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
					[]any{alSym("ts_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("off"), alSym("n")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("sys"),
									alSym("sendto"),
									alSym("fd"),
									[]any{alSym("+"), alSym("buf"), alSym("off")},
									[]any{alSym("-"), alSym("n"), alSym("off")},
									16448,
									0,
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("rc"), 0},
							[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("rc"), -4},
								[]any{
									alSym("progn"),
									[]any{alSym("if"), []any{alSym("!="), alSym("rc"), -11}, []any{alSym("ret"), -1}},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym("<"), alSym("now"), 0},
												[]any{alSym(">="), alSym("now"), alSym("dl_ns")},
											},
											[]any{alSym("ret"), []any{alSym("if"), []any{alSym(">"), alSym("off"), 0}, -1, 0}},
										},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("dl_ns"), alSym("now")}}},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("ts_i")},
												0,
												[]any{alSym("udiv"), alSym("rem"), 1000000000},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("ts_i")},
												8,
												[]any{alSym("urem"), alSym("rem"), 1000000000},
											},
											[]any{
												alSym("store"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), alSym("pfd_i")},
												0,
												[]any{alSym("trunc"), alSym("i32"), alSym("fd")},
											},
											[]any{
												alSym("store"),
												alSym("i16"),
												[]any{alSym("i64->ptr"), alSym("pfd_i")},
												4,
												[]any{alSym("trunc"), alSym("i16"), 4},
											},
											[]any{
												alSym("store"),
												alSym("i16"),
												[]any{alSym("i64->ptr"), alSym("pfd_i")},
												6,
												[]any{alSym("trunc"), alSym("i16"), 0},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("prc"),
														alSym("i64"),
														[]any{alSym("sys"), alSym("ppoll"), alSym("pfd_i"), 1, alSym("ts_i"), 0, 8},
													},
												},
												[]any{alSym("if"), []any{alSym("=="), alSym("prc"), -4}, []any{alSym("continue")}},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("prc"), 0},
													[]any{alSym("ret"), []any{alSym("if"), []any{alSym(">"), alSym("off"), 0}, -1, 0}},
												},
												[]any{alSym("if"), []any{alSym("<"), alSym("prc"), 0}, []any{alSym("ret"), -1}},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("rev"),
															alSym("i64"),
															[]any{
																alSym("and"),
																[]any{
																	alSym("zext"),
																	alSym("i64"),
																	[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("pfd_i")}, 6},
																},
																65535,
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("!="), []any{alSym("and"), alSym("rev"), 56}, 0},
														[]any{alSym("ret"), -1},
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
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_ctrl_alloc",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_ctrl_fl_lock"}},
					[]any{alSym("fl"), alSym("i64"), []any{alSym("sym-addr"), "acr_ctrl_fl_head"}},
					[]any{alSym("n"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("set!"),
					alSym("n"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fl")}, 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("n"), 0},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("fl")},
						0,
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n")}, 0},
					},
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 0},
					[]any{alSym("set!"), alSym("n"), []any{alSym("call"), "rt_perm_alloc_try", 64}},
				},
				[]any{alSym("ret"), alSym("n")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_ctrl_free",
			[]any{[]any{alSym("job"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("job"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_ctrl_fl_lock"}},
					[]any{alSym("fl"), alSym("i64"), []any{alSym("sym-addr"), "acr_ctrl_fl_head"}},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("job")},
					0,
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fl")}, 0},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fl")}, 0, alSym("job")},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_ctrl_worker_entry",
			[]any{[]any{alSym("unused"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("qlk"), alSym("i64"), []any{alSym("sym-addr"), "acr_ctrl_q_lock"}},
					[]any{alSym("qhd"), alSym("i64"), []any{alSym("sym-addr"), "acr_ctrl_q_head"}},
					[]any{alSym("qtl"), alSym("i64"), []any{alSym("sym-addr"), "acr_ctrl_q_tail"}},
					[]any{alSym("qft"), alSym("i64"), []any{alSym("sym-addr"), "acr_ctrl_q_futex"}},
					[]any{alSym("qln"), alSym("i64"), []any{alSym("sym-addr"), "acr_ctrl_q_len"}},
					[]any{alSym("fbuf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 48}}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("job"), alSym("i64"), 0}, []any{alSym("seq"), alSym("i64"), 0}},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("qlk")},
						[]any{
							alSym("set!"),
							alSym("job"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("qhd")}, 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("job"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("nxt"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 0},
									},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 0, 0},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("qhd")}, 0, alSym("nxt")},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("nxt"), 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("qtl")}, 0, 0},
								},
								[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("qln")}, 0, -1},
							},
							[]any{
								alSym("set!"),
								alSym("seq"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("qft")}, 0},
							},
						},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("qlk")},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("job"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("impl"),
									[]any{
										alSym("acr-lib"),
										[]any{
											alSym("if"),
											[]any{
												alSym("!="),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_lib_stopping"}},
													0,
												},
												0,
											},
											[]any{alSym("break")},
										},
									},
								},
								[]any{alSym("sys-void"), alSym("futex"), alSym("qft"), 128, alSym("seq"), 0, 0, 0},
								[]any{alSym("continue")},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("jp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("job")}},
								[]any{alSym("kind"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("jp"), 8}},
								[]any{alSym("a0"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("jp"), 16}},
								[]any{alSym("a1"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("jp"), 24}},
								[]any{alSym("a2"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("jp"), 32}},
								[]any{alSym("a3"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("jp"), 40}},
								[]any{alSym("a4"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("jp"), 48}},
								[]any{alSym("a5"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("jp"), 56}},
							},
							[]any{alSym("call-void"), "rt_acr_ctrl_free", alSym("job")},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("kind"), 1},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym("!="), alSym("a0"), 0}, []any{alSym(">="), alSym("now"), 0}},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("dl"), alSym("i64"), []any{alSym("+"), alSym("now"), 250000000}}},
											[]any{
												alSym("store"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), alSym("fbuf")},
												0,
												[]any{alSym("trunc"), alSym("i32"), 2147483650},
											},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fbuf")}, 4, alSym("a1")},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fbuf")}, 12, alSym("a2")},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fbuf")}, 20, alSym("a3")},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fbuf")}, 28, alSym("a4")},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fbuf")}, 36, 0},
											[]any{alSym("call-void"), "rt_spin_lock", alSym("a0")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("cfd"),
														alSym("i64"),
														[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("a0")}, 8},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym(">="), alSym("cfd"), 0},
													[]any{
														alSym("if"),
														[]any{
															alSym("<="),
															[]any{alSym("call"), "rt_acr_ctrl_write_exact", alSym("cfd"), alSym("fbuf"), 44, alSym("dl")},
															0,
														},
														[]any{alSym("sys-void"), alSym("shutdown"), alSym("cfd"), 2},
													},
												},
											},
											[]any{alSym("call-void"), "rt_spin_unlock", alSym("a0")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("a0"), 0},
										[]any{alSym("call-void"), "rt_acr_conn_release", alSym("a0")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("kind"), 2},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("peer"), alSym("i64"), []any{alSym("call"), "rt_w2p_peer_lookup", alSym("a0")}},
										[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("peer"), 0},
											[]any{alSym(">="), alSym("now"), 0},
											[]any{
												alSym("=="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 32},
												alSym("a5"),
											},
											[]any{
												alSym(">="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8},
												0,
											},
										},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("dl"), alSym("i64"), []any{alSym("+"), alSym("now"), 250000000}}},
											[]any{
												alSym("store"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), alSym("fbuf")},
												0,
												[]any{alSym("trunc"), alSym("i32"), 2147483651},
											},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fbuf")}, 4, alSym("a1")},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fbuf")}, 12, alSym("a4")},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fbuf")}, 20, alSym("a2")},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fbuf")}, 28, alSym("a3")},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fbuf")}, 36, 0},
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("call"), "rt_acr_node_lock_peer", alSym("peer"), alSym("dl")}, 0},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("pfd"),
															alSym("i64"),
															[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8},
														},
														[]any{
															alSym("pgen"),
															alSym("i64"),
															[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 32},
														},
														[]any{alSym("dropped"), alSym("i64"), 0},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym(">="), alSym("pfd"), 0},
															[]any{alSym("=="), alSym("pgen"), alSym("a5")},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("<"),
																[]any{alSym("call"), "rt_acr_ctrl_write_exact", alSym("pfd"), alSym("fbuf"), 44, alSym("dl")},
																0,
															},
															[]any{
																alSym("progn"),
																[]any{alSym("call-void"), "rt_acr_node_drop_fd_locked", alSym("peer"), alSym("pfd")},
																[]any{alSym("set!"), alSym("dropped"), 1},
															},
														},
													},
													[]any{alSym("call-void"), "rt_spin_unlock", []any{alSym("+"), alSym("peer"), 16}},
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("dropped"), 0},
														[]any{alSym("call-void"), "rt_acr_rmon_flush_node_gen", alSym("a0"), alSym("a5")},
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
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_ctrl_ensure",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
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
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_ctrl_init_lock"}}},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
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
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("impl"),
					[]any{
						alSym("apple"),
						[]any{
							alSym("let"),
							[]any{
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
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
									[]any{alSym("ret")},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("<"),
									[]any{
										alSym("call"),
										"rt_pal_thread_spawn_tc",
										[]any{alSym("sym-addr"), "rt_acr_ctrl_worker_entry"},
										0,
										alSym("tc"),
										alSym("tid_out"),
									},
									0,
								},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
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
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
									[]any{alSym("ret")},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("<"),
									[]any{
										alSym("call"),
										"rt_pal_thread_spawn_tc",
										[]any{alSym("sym-addr"), "rt_acr_ctrl_worker_entry"},
										0,
										alSym("tc"),
										alSym("tid_out"),
									},
									0,
								},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
									[]any{alSym("ret")},
								},
							},
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("let"),
							[]any{[]any{alSym("stk"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 524288, 3, 34, -1, 0}}},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<="), alSym("stk"), 0}, []any{alSym("u>"), alSym("stk"), -4096}},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
									[]any{alSym("ret")},
								},
							},
							[]any{alSym("sys-void"), alSym("mprotect"), alSym("stk"), 4096, 0},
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
											[]any{alSym("+"), alSym("stk"), 65536},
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
										[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 524288},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
										[]any{alSym("ret")},
									},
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
												[]any{alSym("sym-addr"), "rt_acr_ctrl_worker_entry"},
												0,
												[]any{alSym("+"), alSym("stk"), 524272},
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
											[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 524288},
											[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
											[]any{alSym("ret")},
										},
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("store-rel"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_ctrl_inited"}},
					0,
					1,
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_ctrl_submit",
			[]any{[]any{alSym("job"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("job"), 0}, []any{alSym("ret"), 0}},
			[]any{alSym("call-void"), "rt_acr_ctrl_ensure"},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_ctrl_inited"}},
						0,
					},
					0,
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("qlk"), alSym("i64"), []any{alSym("sym-addr"), "acr_ctrl_q_lock"}},
					[]any{alSym("qhd"), alSym("i64"), []any{alSym("sym-addr"), "acr_ctrl_q_head"}},
					[]any{alSym("qtl"), alSym("i64"), []any{alSym("sym-addr"), "acr_ctrl_q_tail"}},
					[]any{alSym("qft"), alSym("i64"), []any{alSym("sym-addr"), "acr_ctrl_q_futex"}},
					[]any{alSym("qln"), alSym("i64"), []any{alSym("sym-addr"), "acr_ctrl_q_len"}},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 0, 0},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("qlk")},
				[]any{
					alSym("if"),
					[]any{
						alSym(">="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("qln")}, 0},
						16384,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("qlk")},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("tl"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("qtl")}, 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tl"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("qhd")}, 0, alSym("job")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("qtl")}, 0, alSym("job")},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tl")}, 0, alSym("job")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("qtl")}, 0, alSym("job")},
						},
					},
				},
				[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("qln")}, 0, 1},
				[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("qft")}, 0, 1},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("qlk")},
				[]any{alSym("sys-void"), alSym("futex"), alSym("qft"), 129, 1, 0, 0, 0},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_node_send_down_async",
			[]any{
				[]any{alSym("conn"), alSym("i64")},
				[]any{alSym("remote_pid"), alSym("i64")},
				[]any{alSym("watcher_lid"), alSym("i64")},
				[]any{alSym("ref"), alSym("i64")},
				[]any{alSym("reason_code"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("job"), alSym("i64"), []any{alSym("call"), "rt_acr_ctrl_alloc"}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("job"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("conn"), 0},
							[]any{alSym("call-void"), "rt_acr_conn_release", alSym("conn")},
						},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("jp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("job")}}},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 8, 1},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 16, alSym("conn")},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 24, alSym("remote_pid")},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 32, alSym("watcher_lid")},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 40, alSym("ref")},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 48, alSym("reason_code")},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 56, 0},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("call"), "rt_acr_ctrl_submit", alSym("job")}, 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_acr_ctrl_free", alSym("job")},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("conn"), 0},
								[]any{alSym("call-void"), "rt_acr_conn_release", alSym("conn")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_node_send_demon_async",
			[]any{
				[]any{alSym("raw_pid"), alSym("i64")},
				[]any{alSym("dst_node"), alSym("i64")},
				[]any{alSym("watcher_node"), alSym("i64")},
				[]any{alSym("watcher_lid"), alSym("i64")},
				[]any{alSym("ref"), alSym("i64")},
				[]any{alSym("conn_gen"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("job"), alSym("i64"), []any{alSym("call"), "rt_acr_ctrl_alloc"}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("job"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("jp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("job")}}},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 8, 2},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 16, alSym("dst_node")},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 24, alSym("raw_pid")},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 32, alSym("watcher_lid")},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 40, alSym("ref")},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 48, alSym("watcher_node")},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 56, alSym("conn_gen")},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("call"), "rt_acr_ctrl_submit", alSym("job")}, 0},
						[]any{alSym("call-void"), "rt_acr_ctrl_free", alSym("job")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_peer_watch_read_hdr",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("peer"), alSym("i64")},
				[]any{alSym("my_gen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("off"), alSym("i64"), 0},
					[]any{alSym("dl"), alSym("i64"), 0},
					[]any{alSym("pfd_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
					[]any{alSym("ts_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("off"), 12},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("sys"),
									alSym("recvfrom"),
									alSym("fd"),
									[]any{alSym("+"), alSym("buf"), alSym("off")},
									[]any{alSym("-"), 12, alSym("off")},
									64,
									0,
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("rc"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("off"), 0},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("now0"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
										[]any{alSym("if"), []any{alSym("<"), alSym("now0"), 0}, []any{alSym("ret"), 0}},
										[]any{alSym("set!"), alSym("dl"), []any{alSym("+"), alSym("now0"), 5000000000}},
									},
								},
								[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("rc"), -4},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("!="), alSym("rc"), -11}},
										[]any{alSym("ret"), 0},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("off"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts_i")}, 0, 5},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts_i")}, 8, 0},
										},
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
												[]any{alSym("ret"), 0},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("dl"), alSym("now")}}},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("ts_i")},
													0,
													[]any{alSym("udiv"), alSym("rem"), 1000000000},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("ts_i")},
													8,
													[]any{alSym("urem"), alSym("rem"), 1000000000},
												},
											},
										},
									},
									[]any{
										alSym("store"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), alSym("pfd_i")},
										0,
										[]any{alSym("trunc"), alSym("i32"), alSym("fd")},
									},
									[]any{
										alSym("store"),
										alSym("i16"),
										[]any{alSym("i64->ptr"), alSym("pfd_i")},
										4,
										[]any{alSym("trunc"), alSym("i16"), 1},
									},
									[]any{
										alSym("store"),
										alSym("i16"),
										[]any{alSym("i64->ptr"), alSym("pfd_i")},
										6,
										[]any{alSym("trunc"), alSym("i16"), 0},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("prc"),
												alSym("i64"),
												[]any{alSym("sys"), alSym("ppoll"), alSym("pfd_i"), 1, alSym("ts_i"), 0, 8},
											},
										},
										[]any{alSym("if"), []any{alSym("=="), alSym("prc"), -4}, []any{alSym("continue")}},
										[]any{alSym("if"), []any{alSym("<"), alSym("prc"), 0}, []any{alSym("ret"), 0}},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("prc"), 0},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("off"), 0},
												[]any{alSym("ret"), 0},
												[]any{
													alSym("if"),
													[]any{
														alSym("or"),
														[]any{
															alSym("!="),
															[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8},
															alSym("fd"),
														},
														[]any{
															alSym("!="),
															[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 32},
															alSym("my_gen"),
														},
													},
													[]any{alSym("ret"), 0},
												},
											},
										},
									},
								},
							},
						},
					},
				},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_peer_watch_loop",
			[]any{[]any{alSym("ctx"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("acr-lib"), []any{alSym("call-void"), "rt_acr_lib_thr_forget"}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("my_fd"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx")}, 0},
					},
					[]any{
						alSym("peer"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx")}, 8},
					},
					[]any{
						alSym("peer_nid"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx")}, 24},
					},
					[]any{
						alSym("my_gen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx")}, 32},
					},
					[]any{alSym("hdr_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
					[]any{alSym("body_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}},
				},
				[]any{alSym("call-void"), "rt_acr_conn_release", alSym("ctx")},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("call"),
								"rt_acr_peer_watch_read_hdr",
								alSym("my_fd"),
								alSym("hdr_i"),
								alSym("peer"),
								alSym("my_gen"),
							},
							0,
						},
						[]any{alSym("break")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("hp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hdr_i")}},
							[]any{
								alSym("tag"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("hp"), 0}},
							},
							[]any{alSym("rpid"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("hp"), 4}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("tag"), 2147483650},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{
											alSym("call"),
											"rt_acr_node_read_exact_dl",
											alSym("my_fd"),
											alSym("body_i"),
											32,
											5000000000,
										},
										0,
									},
									[]any{alSym("break")},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("body_i")}},
										[]any{alSym("ref"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 8}},
										[]any{alSym("reason"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 16}},
									},
									[]any{
										alSym("call-void"),
										"rt_acr_rmon_handle_down",
										alSym("peer_nid"),
										alSym("my_gen"),
										alSym("ref"),
										alSym("rpid"),
										alSym("reason"),
									},
								},
							},
							[]any{alSym("break")},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{
							alSym("=="),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8},
							alSym("my_fd"),
						},
						[]any{
							alSym("=="),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 32},
							alSym("my_gen"),
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("locked"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("=="), alSym("locked"), 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{
											alSym("call"),
											"rt_acr_node_lock_peer",
											alSym("peer"),
											[]any{
												alSym("if"),
												[]any{alSym("<"), alSym("now"), 0},
												1,
												[]any{alSym("+"), alSym("now"), 1000000000},
											},
										},
										0,
									},
									[]any{alSym("set!"), alSym("locked"), 1},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{
												alSym("!="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8},
												alSym("my_fd"),
											},
											[]any{
												alSym("!="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 32},
												alSym("my_gen"),
											},
										},
										[]any{alSym("break")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("locked"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{
											alSym("=="),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8},
											alSym("my_fd"),
										},
										[]any{
											alSym("=="),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 32},
											alSym("my_gen"),
										},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8, -1},
										[]any{alSym("call-void"), "rt_acr_reactor_del_fd", alSym("my_fd"), 0},
									},
								},
								[]any{alSym("call-void"), "rt_spin_unlock", []any{alSym("+"), alSym("peer"), 16}},
							},
						},
					},
				},
				[]any{alSym("sys-void"), alSym("close"), alSym("my_fd")},
				[]any{alSym("call-void"), "rt_acr_rmon_flush_node_gen", alSym("peer_nid"), alSym("my_gen")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
						[]any{
							alSym("sb"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 584},
						},
						[]any{
							alSym("ssz"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 592},
						},
						[]any{alSym("tid"), alSym("i64"), []any{alSym("sys"), alSym("gettid")}},
					},
					[]any{
						alSym("impl"),
						[]any{
							alSym("apple"),
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("tid"), 0},
								[]any{
									alSym("call-void"),
									"rt_w2p_dead_push",
									alSym("sb"),
									alSym("ssz"),
									alSym("tc"),
									alSym("tid"),
								},
							},
						},
						[]any{
							alSym("android"),
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("tid"), 0},
								[]any{
									alSym("call-void"),
									"rt_w2p_dead_push",
									alSym("sb"),
									alSym("ssz"),
									alSym("tc"),
									alSym("tid"),
								},
							},
						},
						[]any{
							alSym("portable"),
							[]any{
								alSym("if"),
								[]any{alSym("and"), []any{alSym("!="), alSym("sb"), 0}, []any{alSym(">"), alSym("tid"), 0}},
								[]any{
									alSym("call-void"),
									"rt_w2p_dead_push",
									alSym("sb"),
									alSym("ssz"),
									alSym("tc"),
									alSym("tid"),
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_node_read_hdr",
			[]any{[]any{alSym("fd"), alSym("i64")}, []any{alSym("buf"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("off"), alSym("i64"), 0}, []any{alSym("rc"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("off"), 12},
					[]any{
						alSym("set!"),
						alSym("rc"),
						[]any{
							alSym("sys"),
							alSym("read"),
							alSym("fd"),
							[]any{alSym("+"), alSym("buf"), alSym("off")},
							[]any{alSym("-"), 12, alSym("off")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("rc"), 0},
						[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("rc"), -4},
								[]any{alSym("or"), []any{alSym("!="), alSym("rc"), -11}, []any{alSym("!="), alSym("off"), 0}},
							},
							[]any{alSym("ret"), 0},
						},
					},
				},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_node_conn_loop",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("acr-lib"), []any{alSym("call-void"), "rt_acr_lib_thr_forget"}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("hs_ok"), alSym("i64"), 0},
					[]any{alSym("tok"), alSym("i64"), 0},
					[]any{alSym("claimed"), alSym("i64"), 0},
					[]any{alSym("conn"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("u<"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_tcp_conn_cnt"}},
							0,
						},
						128,
					},
					[]any{alSym("set!"), alSym("hs_ok"), []any{alSym("call"), "rt_w2p_nsec_server_hs", alSym("fd")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("hs_ok"), 1},
					[]any{alSym("call"), "rt_w2p_hs_rel", alSym("fd")},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("conn"), []any{alSym("call"), "rt_acr_conn_alloc"}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("conn"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("conn")}, 8, alSym("fd")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("conn")}, 24, -1},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("conn")}, 32, 0},
								[]any{alSym("set!"), alSym("tok"), []any{alSym("call"), "rt_w2p_cpend_claim"}},
								[]any{alSym("set!"), alSym("claimed"), 1},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("hdr_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
										[]any{alSym("body_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}},
										[]any{alSym("bgt_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 24}}},
									},
									[]any{
										alSym("while"),
										[]any{alSym("=="), 1, 1},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("call"), "rt_acr_node_read_hdr", alSym("fd"), alSym("hdr_i")}, 0},
											[]any{alSym("break")},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{alSym("hp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hdr_i")}},
												[]any{
													alSym("plen"),
													alSym("i64"),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("hp"), 0}},
												},
												[]any{alSym("dst_pid"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("hp"), 4}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("plen"), 2147483649},
												[]any{
													alSym("progn"),
													[]any{
														alSym("if"),
														[]any{
															alSym("=="),
															[]any{alSym("call"), "rt_acr_node_read_exact_dl", alSym("fd"), alSym("body_i"), 32, 5000000000},
															0,
														},
														[]any{alSym("break")},
													},
													[]any{
														alSym("let*"),
														[]any{
															[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("body_i")}},
															[]any{alSym("wn"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 0}},
															[]any{alSym("wl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 8}},
															[]any{alSym("ref"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 16}},
															[]any{alSym("dst_node"), alSym("i64"), []any{alSym("shr"), alSym("dst_pid"), 32}},
															[]any{alSym("dst_local"), alSym("i64"), []any{alSym("and"), alSym("dst_pid"), 4294967295}},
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
															[]any{
																alSym("cpn"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("conn")}, 24},
															},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("or"),
																[]any{alSym("<"), alSym("wn"), 0},
																[]any{alSym("u>"), alSym("wn"), 4294967295},
																[]any{alSym("<="), alSym("wl"), 0},
																[]any{alSym("<="), alSym("ref"), 0},
															},
															[]any{alSym("break")},
														},
														[]any{
															alSym("if"),
															[]any{alSym("<"), alSym("cpn"), 0},
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("conn")}, 24, alSym("wn")},
															[]any{alSym("if"), []any{alSym("!="), alSym("cpn"), alSym("wn")}, []any{alSym("break")}},
														},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("st"),
																	alSym("i64"),
																	[]any{
																		alSym("if"),
																		[]any{alSym("=="), alSym("dst_node"), alSym("my_node")},
																		[]any{
																			alSym("call"),
																			"rt_acr_rwatch_attach",
																			alSym("dst_local"),
																			alSym("dst_pid"),
																			alSym("wn"),
																			alSym("wl"),
																			alSym("ref"),
																			alSym("conn"),
																		},
																		0,
																	},
																},
															},
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("st"), 0},
																[]any{
																	alSym("progn"),
																	[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("conn")}, 16, 1},
																	[]any{
																		alSym("call-void"),
																		"rt_acr_node_send_down_async",
																		alSym("conn"),
																		alSym("dst_pid"),
																		alSym("wl"),
																		alSym("ref"),
																		2,
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("<"), alSym("st"), 0},
																	[]any{
																		alSym("progn"),
																		[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("conn")}, 16, 1},
																		[]any{
																			alSym("call-void"),
																			"rt_acr_node_send_down_async",
																			alSym("conn"),
																			alSym("dst_pid"),
																			alSym("wl"),
																			alSym("ref"),
																			3,
																		},
																	},
																},
															},
														},
													},
													[]any{alSym("continue")},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("plen"), 2147483651},
												[]any{
													alSym("progn"),
													[]any{
														alSym("if"),
														[]any{
															alSym("=="),
															[]any{alSym("call"), "rt_acr_node_read_exact_dl", alSym("fd"), alSym("body_i"), 32, 5000000000},
															0,
														},
														[]any{alSym("break")},
													},
													[]any{
														alSym("let*"),
														[]any{
															[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("body_i")}},
															[]any{alSym("wn"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 0}},
															[]any{alSym("wl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 8}},
															[]any{alSym("ref"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 16}},
															[]any{alSym("dst_local"), alSym("i64"), []any{alSym("and"), alSym("dst_pid"), 4294967295}},
															[]any{
																alSym("cpn"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("conn")}, 24},
															},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("or"),
																[]any{alSym("<"), alSym("wn"), 0},
																[]any{alSym("u>"), alSym("wn"), 4294967295},
																[]any{alSym("<="), alSym("wl"), 0},
																[]any{alSym("<="), alSym("ref"), 0},
															},
															[]any{alSym("break")},
														},
														[]any{
															alSym("if"),
															[]any{alSym(">="), alSym("cpn"), 0},
															[]any{
																alSym("if"),
																[]any{alSym("!="), alSym("cpn"), alSym("wn")},
																[]any{alSym("break")},
																[]any{
																	alSym("call-void"),
																	"rt_acr_rwatch_remove",
																	alSym("conn"),
																	alSym("dst_local"),
																	alSym("wn"),
																	alSym("wl"),
																	alSym("ref"),
																},
															},
														},
													},
													[]any{alSym("continue")},
												},
											},
											[]any{alSym("if"), []any{alSym("u>"), alSym("plen"), 16777216}, []any{alSym("break")}},
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{alSym("call"), "rt_w2p_tcl_reserve", alSym("fd"), alSym("tok"), alSym("plen")},
													0,
												},
												[]any{alSym("break")},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("msg"), alSym("i64"), []any{alSym("call"), "rt_w2p_msg_alloc", alSym("plen")}}},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("msg"), 0},
													[]any{
														alSym("let*"),
														[]any{
															[]any{
																alSym("raw_ab"),
																alSym("i64"),
																[]any{alSym("and"), []any{alSym("+"), alSym("plen"), 4119}, -4096},
															},
															[]any{
																alSym("nsz"),
																alSym("i64"),
																[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 4096},
															},
															[]any{
																alSym("ab"),
																alSym("i64"),
																[]any{
																	alSym("if"),
																	[]any{alSym("<="), alSym("raw_ab"), alSym("nsz")},
																	alSym("nsz"),
																	alSym("raw_ab"),
																},
															},
															[]any{alSym("cidx"), alSym("i64"), []any{alSym("and"), alSym("tok"), 255}},
															[]any{alSym("cgen0"), alSym("i64"), []any{alSym("shr"), alSym("tok"), 8}},
														},
														[]any{
															alSym("xadd"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_remote_pend"}},
															0,
															[]any{alSym("-"), 0, alSym("ab")},
														},
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("cidx"), 0},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("csp"),
																		alSym("ptr"),
																		[]any{
																			alSym("i64->ptr"),
																			[]any{
																				alSym("+"),
																				[]any{alSym("sym-addr"), "rt_conn_pend"},
																				[]any{alSym("shl"), alSym("cidx"), 3},
																			},
																		},
																	},
																},
																[]any{
																	alSym("while"),
																	[]any{alSym("=="), 1, 1},
																	[]any{
																		alSym("let*"),
																		[]any{
																			[]any{alSym("cur"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("csp"), 0}},
																			[]any{
																				alSym("cg"),
																				alSym("i64"),
																				[]any{alSym("and"), []any{alSym("shr"), alSym("cur"), 48}, 8191},
																			},
																			[]any{alSym("cnt"), alSym("i64"), []any{alSym("and"), alSym("cur"), 1099511627775}},
																		},
																		[]any{
																			alSym("if"),
																			[]any{
																				alSym("or"),
																				[]any{alSym("!="), alSym("cg"), alSym("cgen0")},
																				[]any{alSym("u<"), alSym("cnt"), alSym("ab")},
																			},
																			[]any{alSym("break")},
																		},
																		[]any{
																			alSym("let-mv"),
																			[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
																			[]any{
																				alSym("cas"),
																				alSym("i64"),
																				alSym("csp"),
																				0,
																				alSym("cur"),
																				[]any{alSym("-"), alSym("cur"), alSym("ab")},
																			},
																			[]any{alSym("if"), alSym("ok"), []any{alSym("break")}},
																		},
																	},
																},
															},
														},
														[]any{alSym("break")},
													},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("msg")},
													16,
													[]any{
														alSym("or"),
														[]any{alSym("shl"), 1, 62},
														[]any{alSym("shl"), 1, 61},
														[]any{alSym("shl"), alSym("tok"), 32},
														alSym("plen"),
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym(">"), alSym("plen"), 0},
														[]any{
															alSym("=="),
															[]any{
																alSym("call"),
																"rt_w2p_read_exact",
																alSym("fd"),
																[]any{alSym("+"), alSym("msg"), 24},
																alSym("plen"),
															},
															0,
														},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("msg")},
														[]any{alSym("break")},
													},
												},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bgt_i")}, 0, 1024},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bgt_i")}, 8, 262144},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bgt_i")}, 16, 65536},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("vend"),
															alSym("i64"),
															[]any{
																alSym("call"),
																"rt_w2p_validate_wire",
																[]any{alSym("+"), alSym("msg"), 24},
																[]any{alSym("+"), []any{alSym("+"), alSym("msg"), 24}, alSym("plen")},
																0,
																alSym("bgt_i"),
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("!="),
															alSym("vend"),
															[]any{alSym("+"), []any{alSym("+"), alSym("msg"), 24}, alSym("plen")},
														},
														[]any{
															alSym("progn"),
															[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("msg")},
															[]any{alSym("break")},
														},
													},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{alSym("dst_node"), alSym("i64"), []any{alSym("shr"), alSym("dst_pid"), 32}},
														[]any{alSym("dst_local"), alSym("i64"), []any{alSym("and"), alSym("dst_pid"), 4294967295}},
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
														[]any{alSym("=="), alSym("dst_node"), alSym("my_node")},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("act"), alSym("i64"), []any{alSym("call"), "rt_acr_tbl_lookup", alSym("dst_local")}}},
															[]any{
																alSym("if"),
																[]any{alSym("!="), alSym("act"), 0},
																[]any{
																	alSym("let"),
																	[]any{
																		[]any{
																			alSym("dres"),
																			alSym("i64"),
																			[]any{alSym("call"), "rt_acr_deliver_msg", alSym("act"), alSym("msg"), 0},
																		},
																		[]any{alSym("tries"), alSym("i64"), 0},
																		[]any{alSym("bts_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
																	},
																	[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bts_i")}, 0, 0},
																	[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bts_i")}, 8, 1000000},
																	[]any{
																		alSym("while"),
																		[]any{
																			alSym("and"),
																			[]any{alSym("=="), alSym("dres"), -1},
																			[]any{alSym("<"), alSym("tries"), 2000},
																		},
																		[]any{alSym("sys-void"), alSym("nanosleep"), alSym("bts_i"), 0},
																		[]any{
																			alSym("set!"),
																			alSym("dres"),
																			[]any{alSym("call"), "rt_acr_deliver_msg", alSym("act"), alSym("msg"), 0},
																		},
																		[]any{alSym("set!"), alSym("tries"), []any{alSym("+"), alSym("tries"), 1}},
																	},
																	[]any{alSym("call-void"), "rt_acr_desc_release", alSym("act")},
																	[]any{
																		alSym("if"),
																		[]any{alSym("<="), alSym("dres"), 0},
																		[]any{
																			alSym("progn"),
																			[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("msg")},
																			[]any{alSym("if"), []any{alSym("=="), alSym("dres"), -1}, []any{alSym("break")}},
																		},
																	},
																},
																[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("msg")},
															},
														},
														[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("msg")},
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
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("claimed"), 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("tok"), 255}, 0},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("idx"), alSym("i64"), []any{alSym("and"), alSym("tok"), 255}},
							[]any{
								alSym("sp"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("sym-addr"), "rt_conn_pend"},
										[]any{alSym("shl"), alSym("idx"), 3},
									},
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("cur"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}}},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
									[]any{
										alSym("cas"),
										alSym("i64"),
										alSym("sp"),
										0,
										alSym("cur"),
										[]any{alSym("and"), alSym("cur"), []any{alSym("xor"), -1, []any{alSym("shl"), 1, 62}}},
									},
									[]any{alSym("if"), alSym("ok"), []any{alSym("break")}},
								},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("hs_ok"), 1},
					[]any{
						alSym("xadd"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_tcp_conn_cnt"}},
						0,
						-1,
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("conn"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_acr_rwatch_purge_conn", alSym("conn")},
						[]any{alSym("call-void"), "rt_acr_conn_close", alSym("conn")},
						[]any{alSym("call-void"), "rt_acr_conn_release", alSym("conn")},
					},
					[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
						[]any{
							alSym("sb"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 584},
						},
						[]any{
							alSym("ssz"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 592},
						},
						[]any{alSym("tid"), alSym("i64"), []any{alSym("sys"), alSym("gettid")}},
					},
					[]any{
						alSym("impl"),
						[]any{
							alSym("apple"),
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("tid"), 0},
								[]any{
									alSym("call-void"),
									"rt_w2p_dead_push",
									alSym("sb"),
									alSym("ssz"),
									alSym("tc"),
									alSym("tid"),
								},
							},
						},
						[]any{
							alSym("android"),
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("tid"), 0},
								[]any{
									alSym("call-void"),
									"rt_w2p_dead_push",
									alSym("sb"),
									alSym("ssz"),
									alSym("tc"),
									alSym("tid"),
								},
							},
						},
						[]any{
							alSym("portable"),
							[]any{
								alSym("if"),
								[]any{alSym("and"), []any{alSym("!="), alSym("sb"), 0}, []any{alSym(">"), alSym("tid"), 0}},
								[]any{
									alSym("call-void"),
									"rt_w2p_dead_push",
									alSym("sb"),
									alSym("ssz"),
									alSym("tc"),
									alSym("tid"),
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_node_accept_loop",
			[]any{[]any{alSym("lfd"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("acr-lib"), []any{alSym("call-void"), "rt_acr_lib_thr_forget"}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("one_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4}}},
					[]any{alSym("ts_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					[]any{alSym("i64->ptr"), alSym("one_i")},
					0,
					[]any{alSym("trunc"), alSym("i32"), 1},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts_i")}, 0, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts_i")}, 8, 50000000},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{alSym("call-void"), "rt_w2p_reap_dead_threads"},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cfd"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("accept4"), alSym("lfd"), 0, 0, 524288},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("cfd"), -4}, []any{alSym("continue")}},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("cfd"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("=="), alSym("cfd"), -9},
										[]any{alSym("=="), alSym("cfd"), -22},
										[]any{alSym("=="), alSym("cfd"), -88},
									},
									[]any{alSym("break")},
								},
								[]any{alSym("sys-void"), alSym("nanosleep"), alSym("ts_i"), 0},
								[]any{alSym("continue")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("call"), "rt_w2p_hs_reg", alSym("cfd")}, 0},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("close"), alSym("cfd")},
								[]any{alSym("continue")},
							},
						},
						[]any{alSym("sys-void"), alSym("setsockopt"), alSym("cfd"), 6, 1, alSym("one_i"), 4},
						[]any{
							alSym("impl"),
							[]any{
								alSym("apple"),
								[]any{
									alSym("let"),
									[]any{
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
											[]any{alSym("call"), "rt_w2p_hs_rel", alSym("cfd")},
											[]any{alSym("sys-void"), alSym("close"), alSym("cfd")},
											[]any{alSym("continue")},
										},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 584, 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 592, 0},
									[]any{
										alSym("if"),
										[]any{
											alSym("<"),
											[]any{
												alSym("call"),
												"rt_pal_thread_spawn_tc",
												[]any{alSym("sym-addr"), "rt_acr_node_conn_loop"},
												alSym("cfd"),
												alSym("tc"),
												alSym("tid_out"),
											},
											0,
										},
										[]any{
											alSym("progn"),
											[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
											[]any{alSym("call"), "rt_w2p_hs_rel", alSym("cfd")},
											[]any{alSym("sys-void"), alSym("close"), alSym("cfd")},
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
											[]any{alSym("call"), "rt_w2p_hs_rel", alSym("cfd")},
											[]any{alSym("sys-void"), alSym("close"), alSym("cfd")},
											[]any{alSym("continue")},
										},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 584, 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 592, 0},
									[]any{
										alSym("if"),
										[]any{
											alSym("<"),
											[]any{
												alSym("call"),
												"rt_pal_thread_spawn_tc",
												[]any{alSym("sym-addr"), "rt_acr_node_conn_loop"},
												alSym("cfd"),
												alSym("tc"),
												alSym("tid_out"),
											},
											0,
										},
										[]any{
											alSym("progn"),
											[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
											[]any{alSym("call"), "rt_w2p_hs_rel", alSym("cfd")},
											[]any{alSym("sys-void"), alSym("close"), alSym("cfd")},
										},
									},
								},
							},
							[]any{
								alSym("portable"),
								[]any{
									alSym("let"),
									[]any{[]any{alSym("stk"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 2097152, 3, 34, -1, 0}}},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("<="), alSym("stk"), 0}, []any{alSym("u>"), alSym("stk"), -4096}},
										[]any{
											alSym("progn"),
											[]any{alSym("call"), "rt_w2p_hs_rel", alSym("cfd")},
											[]any{alSym("sys-void"), alSym("close"), alSym("cfd")},
											[]any{alSym("continue")},
										},
									},
									[]any{alSym("sys-void"), alSym("mprotect"), alSym("stk"), 4096, 0},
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
												[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 2097152},
												[]any{alSym("call"), "rt_w2p_hs_rel", alSym("cfd")},
												[]any{alSym("sys-void"), alSym("close"), alSym("cfd")},
												[]any{alSym("continue")},
											},
										},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 584, alSym("stk")},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 592, 2097152},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("tid"),
													alSym("i64"),
													[]any{
														alSym("call"),
														"rt_clone_thread",
														[]any{alSym("sym-addr"), "rt_acr_node_conn_loop"},
														alSym("cfd"),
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
													[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 2097152},
													[]any{alSym("call"), "rt_w2p_hs_rel", alSym("cfd")},
													[]any{alSym("sys-void"), alSym("close"), alSym("cfd")},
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
		},
		[]any{
			alSym("routine"),
			"rt_acr_node_listen",
			[]any{[]any{alSym("node_id"), alSym("val")}, []any{alSym("port"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("node_id")}},
					[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("port")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wp"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("ni"), alSym("i64"), []any{alSym("sar"), alSym("wn"), 3}},
						[]any{alSym("pi"), alSym("i64"), []any{alSym("sar"), alSym("wp"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("ni"), 0},
							[]any{alSym("=="), alSym("ni"), 4294967295},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_id0"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("ni"), 0},
							[]any{alSym("u>"), alSym("ni"), 4294967295},
							[]any{alSym("<"), alSym("pi"), 0},
							[]any{alSym(">"), alSym("pi"), 65535},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("ck_p"), alSym("i64")}, []any{alSym("ck_l"), alSym("i64")}},
						[]any{alSym("call"), "rt_w2p_cookie_get"},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("ck_p"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_cookie"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("baddr"), alSym("i64"), []any{alSym("call"), "rt_w2p_bind_addr"}},
							[]any{alSym("claim_a"), alSym("i64"), []any{alSym("sym-addr"), "acr_node_listen_claimed"}},
							[]any{alSym("wts_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
							[]any{alSym("spins"), alSym("i64"), 0},
						},
						[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
						[]any{alSym("call-void"), "rt_acr_ensure_sched"},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wts_i")}, 0, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wts_i")}, 8, 100000},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("old_c"), alSym("i64")}, []any{alSym("claimed_ok"), alSym("b1")}},
								[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("claim_a")}, 0, 0, 1},
								[]any{alSym("if"), alSym("claimed_ok"), []any{alSym("break")}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("old_c"), 2},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("cur_nid"),
												alSym("i64"),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
													0,
												},
											},
											[]any{
												alSym("cur_port"),
												alSym("i64"),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_port"}},
													0,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("=="), alSym("ni"), alSym("cur_nid")},
												[]any{
													alSym("or"),
													[]any{alSym("=="), alSym("pi"), 0},
													[]any{alSym("=="), alSym("pi"), alSym("cur_port")},
												},
											},
											[]any{alSym("ret"), []any{alSym("true")}},
											[]any{
												alSym("progn"),
												[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_relisten"}},
												[]any{alSym("ret"), []any{nil}},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("spins"), []any{alSym("+"), alSym("spins"), 1}},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("spins"), 100000},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_relisten"}},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{alSym("sys-void"), alSym("nanosleep"), alSym("wts_i"), 0},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("cur_nid"),
									alSym("i64"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
										0,
									},
								},
								[]any{
									alSym("cur_lfd"),
									alSym("i64"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_fd"}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("cur_nid"), 0},
										[]any{alSym("!="), alSym("cur_nid"), alSym("ni")},
									},
									[]any{alSym(">="), alSym("cur_lfd"), 0},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("claim_a")}, 0, 0},
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_relisten"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("fd"), alSym("i64"), []any{alSym("sys"), alSym("socket"), 2, 524289, 0}}},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("fd"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("claim_a")}, 0, 0},
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_net_err"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("one"), alSym("ptr"), []any{alSym("alloca"), 4}},
									[]any{alSym("sa"), alSym("ptr"), []any{alSym("alloca"), 16}},
									[]any{alSym("sa_out_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
									[]any{alSym("alen_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
									[]any{alSym("bport"), alSym("i64"), alSym("pi")},
								},
								[]any{alSym("store"), alSym("i32"), alSym("one"), 0, []any{alSym("trunc"), alSym("i32"), 1}},
								[]any{
									alSym("sys-void"),
									alSym("setsockopt"),
									alSym("fd"),
									1,
									2,
									[]any{alSym("ptr->i64"), alSym("one")},
									4,
								},
								[]any{alSym("memset"), alSym("sa"), []any{alSym("trunc"), alSym("i8"), 0}, 16},
								[]any{alSym("store"), alSym("i16"), alSym("sa"), 0, []any{alSym("trunc"), alSym("i16"), 2}},
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("sa"),
									2,
									[]any{alSym("trunc"), alSym("i8"), []any{alSym("shr"), alSym("pi"), 8}},
								},
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("sa"),
									3,
									[]any{alSym("trunc"), alSym("i8"), alSym("pi")},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									alSym("sa"),
									4,
									[]any{alSym("trunc"), alSym("i32"), alSym("baddr")},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("<"),
										[]any{alSym("sys"), alSym("bind"), alSym("fd"), []any{alSym("ptr->i64"), alSym("sa")}, 16},
										0,
									},
									[]any{
										alSym("progn"),
										[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("claim_a")}, 0, 0},
										[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_bind_err"}},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), []any{alSym("sys"), alSym("listen"), alSym("fd"), 64}, 0},
									[]any{
										alSym("progn"),
										[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("claim_a")}, 0, 0},
										[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_bind_err"}},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("memset"),
									[]any{alSym("i64->ptr"), alSym("sa_out_i")},
									[]any{alSym("trunc"), alSym("i8"), 0},
									16,
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), alSym("alen_i")},
									0,
									[]any{alSym("trunc"), alSym("i32"), 16},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym(">="),
										[]any{alSym("call"), "rt_acr_sys_getsockname", alSym("fd"), alSym("sa_out_i"), alSym("alen_i")},
										0,
									},
									[]any{
										alSym("set!"),
										alSym("bport"),
										[]any{
											alSym("or"),
											[]any{
												alSym("shl"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sa_out_i")}, 2},
												},
												8,
											},
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sa_out_i")}, 3},
											},
										},
									},
								},
								[]any{
									alSym("impl"),
									[]any{
										alSym("apple"),
										[]any{
											alSym("let"),
											[]any{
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
													[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
													[]any{
														alSym("store-rel"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_node_listen_claimed"}},
														0,
														0,
													},
													[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_clone_err"}},
													[]any{alSym("ret"), []any{nil}},
												},
											},
											[]any{
												alSym("store-rel"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
												0,
												alSym("ni"),
											},
											[]any{
												alSym("store-rel"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_port"}},
												0,
												alSym("bport"),
											},
											[]any{
												alSym("store-rel"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_fd"}},
												0,
												alSym("fd"),
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("<"),
													[]any{
														alSym("call"),
														"rt_pal_thread_spawn_tc",
														[]any{alSym("sym-addr"), "rt_acr_node_accept_loop"},
														alSym("fd"),
														alSym("tc"),
														alSym("tid_out"),
													},
													0,
												},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store-rel"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_fd"}},
														0,
														-1,
													},
													[]any{
														alSym("store-rel"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_port"}},
														0,
														0,
													},
													[]any{
														alSym("store-rel"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
														0,
														0,
													},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
													[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
													[]any{
														alSym("store-rel"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_node_listen_claimed"}},
														0,
														0,
													},
													[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_clone_err"}},
													[]any{alSym("ret"), []any{nil}},
												},
											},
										},
										[]any{
											alSym("store-rel"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_node_listen_claimed"}},
											0,
											2,
										},
										[]any{alSym("ret"), []any{alSym("true")}},
									},
									[]any{
										alSym("android"),
										[]any{
											alSym("let"),
											[]any{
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
													[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
													[]any{
														alSym("store-rel"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_node_listen_claimed"}},
														0,
														0,
													},
													[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_clone_err"}},
													[]any{alSym("ret"), []any{nil}},
												},
											},
											[]any{
												alSym("store-rel"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
												0,
												alSym("ni"),
											},
											[]any{
												alSym("store-rel"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_port"}},
												0,
												alSym("bport"),
											},
											[]any{
												alSym("store-rel"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_fd"}},
												0,
												alSym("fd"),
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("<"),
													[]any{
														alSym("call"),
														"rt_pal_thread_spawn_tc",
														[]any{alSym("sym-addr"), "rt_acr_node_accept_loop"},
														alSym("fd"),
														alSym("tc"),
														alSym("tid_out"),
													},
													0,
												},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store-rel"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_fd"}},
														0,
														-1,
													},
													[]any{
														alSym("store-rel"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_port"}},
														0,
														0,
													},
													[]any{
														alSym("store-rel"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
														0,
														0,
													},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
													[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
													[]any{
														alSym("store-rel"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_node_listen_claimed"}},
														0,
														0,
													},
													[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_clone_err"}},
													[]any{alSym("ret"), []any{nil}},
												},
											},
										},
										[]any{
											alSym("store-rel"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_node_listen_claimed"}},
											0,
											2,
										},
										[]any{alSym("ret"), []any{alSym("true")}},
									},
									[]any{
										alSym("portable"),
										[]any{
											alSym("let"),
											[]any{[]any{alSym("stk"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 2097152, 3, 34, -1, 0}}},
											[]any{
												alSym("if"),
												[]any{alSym("or"), []any{alSym("<="), alSym("stk"), 0}, []any{alSym("u>"), alSym("stk"), -4096}},
												[]any{
													alSym("progn"),
													[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
													[]any{
														alSym("store-rel"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_node_listen_claimed"}},
														0,
														0,
													},
													[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_clone_err"}},
													[]any{alSym("ret"), []any{nil}},
												},
											},
											[]any{alSym("sys-void"), alSym("mprotect"), alSym("stk"), 4096, 0},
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
														[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 2097152},
														[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
														[]any{
															alSym("store-rel"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_node_listen_claimed"}},
															0,
															0,
														},
														[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_clone_err"}},
														[]any{alSym("ret"), []any{nil}},
													},
												},
												[]any{
													alSym("store-rel"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
													0,
													alSym("ni"),
												},
												[]any{
													alSym("store-rel"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_port"}},
													0,
													alSym("bport"),
												},
												[]any{
													alSym("store-rel"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_fd"}},
													0,
													alSym("fd"),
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
																[]any{alSym("sym-addr"), "rt_acr_node_accept_loop"},
																alSym("fd"),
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
															[]any{
																alSym("store-rel"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_fd"}},
																0,
																-1,
															},
															[]any{
																alSym("store-rel"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_port"}},
																0,
																0,
															},
															[]any{
																alSym("store-rel"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
																0,
																0,
															},
															[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
															[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 2097152},
															[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
															[]any{
																alSym("store-rel"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_node_listen_claimed"}},
																0,
																0,
															},
															[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_clone_err"}},
															[]any{alSym("ret"), []any{nil}},
														},
													},
												},
											},
										},
										[]any{
											alSym("store-rel"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_node_listen_claimed"}},
											0,
											2,
										},
										[]any{alSym("ret"), []any{alSym("true")}},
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
			"rt_acr_node_connect",
			[]any{
				[]any{alSym("node_id"), alSym("val")},
				[]any{alSym("host"), alSym("val")},
				[]any{alSym("port"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("node_id")}},
					[]any{alSym("wh"), alSym("i64"), []any{alSym("val->i64"), alSym("host")}},
					[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("port")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wp"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wh"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("ni"), alSym("i64"), []any{alSym("sar"), alSym("wn"), 3}},
						[]any{alSym("pi"), alSym("i64"), []any{alSym("sar"), alSym("wp"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("ni"), 0},
							[]any{alSym("=="), alSym("ni"), 4294967295},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_id0"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("ni"), 0},
							[]any{alSym("u>"), alSym("ni"), 4294967295},
							[]any{alSym("<"), alSym("pi"), 1},
							[]any{alSym(">"), alSym("pi"), 65535},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("ck_p"), alSym("i64")}, []any{alSym("ck_l"), alSym("i64")}},
						[]any{alSym("call"), "rt_w2p_cookie_get"},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("ck_p"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_cookie"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
					[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
					[]any{alSym("call-void"), "rt_acr_ensure_sched"},
					[]any{alSym("call-void"), "rt_acr_reactor_ensure"},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ho"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("host")}, 2}},
							[]any{
								alSym("hlen"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ho")}, 8},
							},
							[]any{
								alSym("ip"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w2p_parse_ipv4", []any{alSym("+"), alSym("ho"), 16}, alSym("hlen")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("ip"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_host"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("fd"), alSym("i64"), []any{alSym("sys"), alSym("socket"), 2, 526337, 0}}},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("fd"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_net_err"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("hrc"),
										alSym("i64"),
										[]any{alSym("call"), "rt_acr_node_dial", alSym("fd"), alSym("ip"), alSym("pi")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("hrc"), 1},
									[]any{
										alSym("progn"),
										[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("emsg"), alSym("val"), []any{alSym("data"), "acr_d_node_msg_auth"}}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("hrc"), 2},
												[]any{alSym("set!"), alSym("emsg"), []any{alSym("data"), "acr_d_node_msg_nc_cap"}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("hrc"), 3},
												[]any{alSym("set!"), alSym("emsg"), []any{alSym("data"), "acr_d_node_msg_nc_to"}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("hrc"), 4},
												[]any{alSym("set!"), alSym("emsg"), []any{alSym("data"), "acr_d_node_msg_nc_sh"}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("hrc"), 5},
												[]any{alSym("set!"), alSym("emsg"), []any{alSym("data"), "acr_d_node_msg_nc_rst"}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("hrc"), 6},
												[]any{alSym("set!"), alSym("emsg"), []any{alSym("data"), "acr_d_node_msg_nc_conn"}},
											},
											[]any{alSym("call-void"), "rt_fatal_str", alSym("emsg")},
										},
										[]any{alSym("ret"), []any{nil}},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("peer"), alSym("i64"), []any{alSym("call"), "rt_acr_node_peer_get", alSym("ni")}}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("peer"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
										[]any{alSym("call-void"), "rt_gc_oom"},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{alSym("call-void"), "rt_w2p_reap_dead_threads"},
								[]any{
									alSym("impl"),
									[]any{
										alSym("apple"),
										[]any{
											alSym("let"),
											[]any{[]any{alSym("ctx"), alSym("i64"), []any{alSym("call"), "rt_acr_conn_alloc"}}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("ctx"), 0},
												[]any{
													alSym("progn"),
													[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
													[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_clone_err"}},
													[]any{alSym("ret"), []any{nil}},
												},
											},
											[]any{
												alSym("let"),
												[]any{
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
														[]any{alSym("call-void"), "rt_acr_conn_release", alSym("ctx")},
														[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
														[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_clone_err"}},
														[]any{alSym("ret"), []any{nil}},
													},
												},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 584, 0},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 592, 0},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
													[]any{
														alSym("if"),
														[]any{
															alSym("or"),
															[]any{alSym("<"), alSym("now"), 0},
															[]any{
																alSym("!="),
																[]any{
																	alSym("call"),
																	"rt_acr_node_lock_peer",
																	alSym("peer"),
																	[]any{alSym("+"), alSym("now"), 10000000000},
																},
																0,
															},
														},
														[]any{
															alSym("progn"),
															[]any{alSym("call-void"), "rt_acr_conn_release", alSym("ctx")},
															[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
															[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
															[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_net_err"}},
															[]any{alSym("ret"), []any{nil}},
														},
													},
												},
												[]any{
													alSym("let*"),
													[]any{
														[]any{
															alSym("old_fd"),
															alSym("i64"),
															[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8},
														},
														[]any{
															alSym("old_gen"),
															alSym("i64"),
															[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 32},
														},
														[]any{alSym("new_gen"), alSym("i64"), []any{alSym("+"), alSym("old_gen"), 1}},
													},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx")}, 0, alSym("fd")},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx")}, 8, alSym("peer")},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx")}, 24, alSym("ni")},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("ctx")},
														32,
														alSym("new_gen"),
													},
													[]any{
														alSym("store-rel"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("peer")},
														32,
														alSym("new_gen"),
													},
													[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8, alSym("fd")},
													[]any{
														alSym("if"),
														[]any{alSym(">="), alSym("old_fd"), 0},
														[]any{
															alSym("progn"),
															[]any{alSym("call-void"), "rt_acr_reactor_del_fd", alSym("old_fd"), 0},
															[]any{alSym("sys-void"), alSym("shutdown"), alSym("old_fd"), 2},
														},
													},
													[]any{alSym("call-void"), "rt_spin_unlock", []any{alSym("+"), alSym("peer"), 16}},
													[]any{
														alSym("if"),
														[]any{alSym(">="), alSym("old_fd"), 0},
														[]any{alSym("call-void"), "rt_acr_rmon_flush_node_gen", alSym("ni"), alSym("old_gen")},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("<"),
															[]any{
																alSym("call"),
																"rt_pal_thread_spawn_tc",
																[]any{alSym("sym-addr"), "rt_acr_peer_watch_loop"},
																alSym("ctx"),
																alSym("tc"),
																alSym("tid_out"),
															},
															0,
														},
														[]any{
															alSym("progn"),
															[]any{
																alSym("let"),
																[]any{[]any{alSym("now2"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
																[]any{
																	alSym("if"),
																	[]any{
																		alSym("and"),
																		[]any{alSym(">="), alSym("now2"), 0},
																		[]any{
																			alSym("=="),
																			[]any{
																				alSym("call"),
																				"rt_acr_node_lock_peer",
																				alSym("peer"),
																				[]any{alSym("+"), alSym("now2"), 2000000000},
																			},
																			0,
																		},
																	},
																	[]any{
																		alSym("progn"),
																		[]any{
																			alSym("if"),
																			[]any{
																				alSym("and"),
																				[]any{
																					alSym("=="),
																					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8},
																					alSym("fd"),
																				},
																				[]any{
																					alSym("=="),
																					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 32},
																					alSym("new_gen"),
																				},
																			},
																			[]any{
																				alSym("progn"),
																				[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8, -1},
																				[]any{alSym("call-void"), "rt_acr_reactor_del_fd", alSym("fd"), 0},
																			},
																		},
																		[]any{alSym("call-void"), "rt_spin_unlock", []any{alSym("+"), alSym("peer"), 16}},
																	},
																},
															},
															[]any{alSym("call-void"), "rt_acr_conn_release", alSym("ctx")},
															[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
															[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
															[]any{alSym("call-void"), "rt_acr_rmon_flush_node_gen", alSym("ni"), alSym("new_gen")},
															[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_clone_err"}},
															[]any{alSym("ret"), []any{nil}},
														},
													},
												},
												[]any{alSym("ret"), []any{alSym("true")}},
											},
										},
									},
									[]any{
										alSym("android"),
										[]any{
											alSym("let"),
											[]any{[]any{alSym("ctx"), alSym("i64"), []any{alSym("call"), "rt_acr_conn_alloc"}}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("ctx"), 0},
												[]any{
													alSym("progn"),
													[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
													[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_clone_err"}},
													[]any{alSym("ret"), []any{nil}},
												},
											},
											[]any{
												alSym("let"),
												[]any{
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
														[]any{alSym("call-void"), "rt_acr_conn_release", alSym("ctx")},
														[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
														[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_clone_err"}},
														[]any{alSym("ret"), []any{nil}},
													},
												},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 584, 0},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 592, 0},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
													[]any{
														alSym("if"),
														[]any{
															alSym("or"),
															[]any{alSym("<"), alSym("now"), 0},
															[]any{
																alSym("!="),
																[]any{
																	alSym("call"),
																	"rt_acr_node_lock_peer",
																	alSym("peer"),
																	[]any{alSym("+"), alSym("now"), 10000000000},
																},
																0,
															},
														},
														[]any{
															alSym("progn"),
															[]any{alSym("call-void"), "rt_acr_conn_release", alSym("ctx")},
															[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
															[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
															[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_net_err"}},
															[]any{alSym("ret"), []any{nil}},
														},
													},
												},
												[]any{
													alSym("let*"),
													[]any{
														[]any{
															alSym("old_fd"),
															alSym("i64"),
															[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8},
														},
														[]any{
															alSym("old_gen"),
															alSym("i64"),
															[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 32},
														},
														[]any{alSym("new_gen"), alSym("i64"), []any{alSym("+"), alSym("old_gen"), 1}},
													},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx")}, 0, alSym("fd")},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx")}, 8, alSym("peer")},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx")}, 24, alSym("ni")},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("ctx")},
														32,
														alSym("new_gen"),
													},
													[]any{
														alSym("store-rel"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("peer")},
														32,
														alSym("new_gen"),
													},
													[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8, alSym("fd")},
													[]any{
														alSym("if"),
														[]any{alSym(">="), alSym("old_fd"), 0},
														[]any{
															alSym("progn"),
															[]any{alSym("call-void"), "rt_acr_reactor_del_fd", alSym("old_fd"), 0},
															[]any{alSym("sys-void"), alSym("shutdown"), alSym("old_fd"), 2},
														},
													},
													[]any{alSym("call-void"), "rt_spin_unlock", []any{alSym("+"), alSym("peer"), 16}},
													[]any{
														alSym("if"),
														[]any{alSym(">="), alSym("old_fd"), 0},
														[]any{alSym("call-void"), "rt_acr_rmon_flush_node_gen", alSym("ni"), alSym("old_gen")},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("<"),
															[]any{
																alSym("call"),
																"rt_pal_thread_spawn_tc",
																[]any{alSym("sym-addr"), "rt_acr_peer_watch_loop"},
																alSym("ctx"),
																alSym("tc"),
																alSym("tid_out"),
															},
															0,
														},
														[]any{
															alSym("progn"),
															[]any{
																alSym("let"),
																[]any{[]any{alSym("now2"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
																[]any{
																	alSym("if"),
																	[]any{
																		alSym("and"),
																		[]any{alSym(">="), alSym("now2"), 0},
																		[]any{
																			alSym("=="),
																			[]any{
																				alSym("call"),
																				"rt_acr_node_lock_peer",
																				alSym("peer"),
																				[]any{alSym("+"), alSym("now2"), 2000000000},
																			},
																			0,
																		},
																	},
																	[]any{
																		alSym("progn"),
																		[]any{
																			alSym("if"),
																			[]any{
																				alSym("and"),
																				[]any{
																					alSym("=="),
																					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8},
																					alSym("fd"),
																				},
																				[]any{
																					alSym("=="),
																					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 32},
																					alSym("new_gen"),
																				},
																			},
																			[]any{
																				alSym("progn"),
																				[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8, -1},
																				[]any{alSym("call-void"), "rt_acr_reactor_del_fd", alSym("fd"), 0},
																			},
																		},
																		[]any{alSym("call-void"), "rt_spin_unlock", []any{alSym("+"), alSym("peer"), 16}},
																	},
																},
															},
															[]any{alSym("call-void"), "rt_acr_conn_release", alSym("ctx")},
															[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
															[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
															[]any{alSym("call-void"), "rt_acr_rmon_flush_node_gen", alSym("ni"), alSym("new_gen")},
															[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_clone_err"}},
															[]any{alSym("ret"), []any{nil}},
														},
													},
												},
												[]any{alSym("ret"), []any{alSym("true")}},
											},
										},
									},
									[]any{
										alSym("portable"),
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("ctx"), alSym("i64"), []any{alSym("call"), "rt_acr_conn_alloc"}},
												[]any{alSym("stk"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 524288, 3, 34, -1, 0}},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("=="), alSym("ctx"), 0},
													[]any{alSym("<="), alSym("stk"), 0},
													[]any{alSym("u>"), alSym("stk"), -4096},
												},
												[]any{
													alSym("progn"),
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("ctx"), 0},
														[]any{alSym("call-void"), "rt_acr_conn_release", alSym("ctx")},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym(">"), alSym("stk"), 0},
															[]any{alSym("u<="), alSym("stk"), -4096},
														},
														[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 524288},
													},
													[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
													[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_clone_err"}},
													[]any{alSym("ret"), []any{nil}},
												},
											},
											[]any{alSym("sys-void"), alSym("mprotect"), alSym("stk"), 4096, 0},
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
															[]any{alSym("+"), alSym("stk"), 65536},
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
														[]any{alSym("call-void"), "rt_acr_conn_release", alSym("ctx")},
														[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 524288},
														[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
														[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_clone_err"}},
														[]any{alSym("ret"), []any{nil}},
													},
												},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 584, alSym("stk")},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 592, 524288},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
													[]any{
														alSym("if"),
														[]any{
															alSym("or"),
															[]any{alSym("<"), alSym("now"), 0},
															[]any{
																alSym("!="),
																[]any{
																	alSym("call"),
																	"rt_acr_node_lock_peer",
																	alSym("peer"),
																	[]any{alSym("+"), alSym("now"), 10000000000},
																},
																0,
															},
														},
														[]any{
															alSym("progn"),
															[]any{alSym("call-void"), "rt_acr_conn_release", alSym("ctx")},
															[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
															[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 524288},
															[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
															[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_net_err"}},
															[]any{alSym("ret"), []any{nil}},
														},
													},
												},
												[]any{
													alSym("let*"),
													[]any{
														[]any{
															alSym("old_fd"),
															alSym("i64"),
															[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8},
														},
														[]any{
															alSym("old_gen"),
															alSym("i64"),
															[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 32},
														},
														[]any{alSym("new_gen"), alSym("i64"), []any{alSym("+"), alSym("old_gen"), 1}},
													},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx")}, 0, alSym("fd")},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx")}, 8, alSym("peer")},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ctx")}, 24, alSym("ni")},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("ctx")},
														32,
														alSym("new_gen"),
													},
													[]any{
														alSym("store-rel"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("peer")},
														32,
														alSym("new_gen"),
													},
													[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8, alSym("fd")},
													[]any{
														alSym("if"),
														[]any{alSym(">="), alSym("old_fd"), 0},
														[]any{
															alSym("progn"),
															[]any{alSym("call-void"), "rt_acr_reactor_del_fd", alSym("old_fd"), 0},
															[]any{alSym("sys-void"), alSym("shutdown"), alSym("old_fd"), 2},
														},
													},
													[]any{alSym("call-void"), "rt_spin_unlock", []any{alSym("+"), alSym("peer"), 16}},
													[]any{
														alSym("if"),
														[]any{alSym(">="), alSym("old_fd"), 0},
														[]any{alSym("call-void"), "rt_acr_rmon_flush_node_gen", alSym("ni"), alSym("old_gen")},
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
																	[]any{alSym("sym-addr"), "rt_acr_peer_watch_loop"},
																	alSym("ctx"),
																	[]any{alSym("+"), alSym("stk"), 524272},
																	alSym("tc"),
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("<"), alSym("tid"), 0},
															[]any{
																alSym("progn"),
																[]any{
																	alSym("let"),
																	[]any{[]any{alSym("now2"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
																	[]any{
																		alSym("if"),
																		[]any{
																			alSym("and"),
																			[]any{alSym(">="), alSym("now2"), 0},
																			[]any{
																				alSym("=="),
																				[]any{
																					alSym("call"),
																					"rt_acr_node_lock_peer",
																					alSym("peer"),
																					[]any{alSym("+"), alSym("now2"), 2000000000},
																				},
																				0,
																			},
																		},
																		[]any{
																			alSym("progn"),
																			[]any{
																				alSym("if"),
																				[]any{
																					alSym("and"),
																					[]any{
																						alSym("=="),
																						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8},
																						alSym("fd"),
																					},
																					[]any{
																						alSym("=="),
																						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 32},
																						alSym("new_gen"),
																					},
																				},
																				[]any{
																					alSym("progn"),
																					[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8, -1},
																					[]any{alSym("call-void"), "rt_acr_reactor_del_fd", alSym("fd"), 0},
																				},
																			},
																			[]any{alSym("call-void"), "rt_spin_unlock", []any{alSym("+"), alSym("peer"), 16}},
																		},
																	},
																},
																[]any{alSym("call-void"), "rt_acr_conn_release", alSym("ctx")},
																[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
																[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 524288},
																[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
																[]any{alSym("call-void"), "rt_acr_rmon_flush_node_gen", alSym("ni"), alSym("new_gen")},
																[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_node_msg_clone_err"}},
																[]any{alSym("ret"), []any{nil}},
															},
														},
													},
												},
												[]any{alSym("ret"), []any{alSym("true")}},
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
	}
}

// Return Alien-S v2 routines that replace the Linux epoll/eventfd/socket ASM stubs on Apple targets.
// local
func xaAcrReactorAppleRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_kqueue_pack_ev",
			[]any{
				[]any{alSym("kev_ptr"), alSym("i64")},
				[]any{alSym("ident"), alSym("i64")},
				[]any{alSym("filter"), alSym("i64")},
				[]any{alSym("flags"), alSym("i64")},
				[]any{alSym("fflags"), alSym("i64")},
				[]any{alSym("udata"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("kp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("kev_ptr")}}},
				[]any{alSym("store"), alSym("i64"), alSym("kp"), 0, alSym("ident")},
				[]any{
					alSym("store"),
					alSym("i16"),
					alSym("kp"),
					8,
					[]any{alSym("trunc"), alSym("i16"), alSym("filter")},
				},
				[]any{
					alSym("store"),
					alSym("i16"),
					alSym("kp"),
					10,
					[]any{alSym("trunc"), alSym("i16"), alSym("flags")},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("kp"),
					12,
					[]any{alSym("trunc"), alSym("i32"), alSym("fflags")},
				},
				[]any{alSym("store"), alSym("i64"), alSym("kp"), 16, 0},
				[]any{alSym("store"), alSym("i64"), alSym("kp"), 24, alSym("udata")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_kqueue_apply",
			[]any{
				[]any{alSym("kq"), alSym("i64")},
				[]any{alSym("kevs"), alSym("i64")},
				[]any{alSym("nch"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ts"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
					[]any{alSym("rc"), alSym("i64"), 0},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts")}, 0, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts")}, 8, 0},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("set!"),
						alSym("rc"),
						[]any{
							alSym("sext"),
							alSym("i64"),
							[]any{
								alSym("trunc"),
								alSym("i32"),
								[]any{
									alSym("call-ext-raw"),
									"kevent",
									0,
									alSym("kq"),
									alSym("kevs"),
									alSym("nch"),
									alSym("kevs"),
									alSym("nch"),
									alSym("ts"),
								},
							},
						},
					},
					[]any{alSym("if"), []any{alSym(">="), alSym("rc"), 0}, []any{alSym("break")}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("e"), alSym("i64"), []any{alSym("call"), "rt_pal_neg_errno"}}},
						[]any{alSym("if"), []any{alSym("!="), alSym("e"), -4}, []any{alSym("ret"), alSym("e")}},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("rc")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("kp"),
								alSym("i64"),
								[]any{alSym("+"), alSym("kevs"), []any{alSym("shl"), alSym("i"), 5}},
							},
							[]any{
								alSym("kfl"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("kp")}, 10},
									},
									65535,
								},
							},
							[]any{
								alSym("err"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("kp")}, 16},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), []any{alSym("and"), alSym("kfl"), 16384}, 0},
								[]any{alSym("and"), []any{alSym("!="), alSym("err"), 0}, []any{alSym("!="), alSym("err"), 2}},
							},
							[]any{
								alSym("ret"),
								[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("err")}},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_arm_fd",
			[]any{
				[]any{alSym("kq"), alSym("i64")},
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("mask"), alSym("i64")},
				[]any{alSym("udata"), alSym("i64")},
				[]any{alSym("persist"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("kevs"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
					[]any{alSym("rfl"), alSym("i64"), 66},
					[]any{alSym("wfl"), alSym("i64"), 66},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("persist"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("rfl"), 97},
						[]any{alSym("set!"), alSym("wfl"), 97},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("mask"), 1}, 0},
							[]any{alSym("set!"), alSym("rfl"), 81},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("mask"), 4}, 0},
							[]any{alSym("set!"), alSym("wfl"), 81},
						},
					},
				},
				[]any{alSym("call-void"), "rt_acr_kqueue_pack_ev", alSym("kevs"), alSym("fd"), -1, 66, 0, 0},
				[]any{
					alSym("call-void"),
					"rt_acr_kqueue_pack_ev",
					[]any{alSym("+"), alSym("kevs"), 32},
					alSym("fd"),
					-2,
					66,
					0,
					0,
				},
				[]any{
					alSym("call-void"),
					"rt_acr_kqueue_pack_ev",
					[]any{alSym("+"), alSym("kevs"), 64},
					alSym("fd"),
					-1,
					alSym("rfl"),
					0,
					alSym("udata"),
				},
				[]any{
					alSym("call-void"),
					"rt_acr_kqueue_pack_ev",
					[]any{alSym("+"), alSym("kevs"), 96},
					alSym("fd"),
					-2,
					alSym("wfl"),
					0,
					alSym("udata"),
				},
				[]any{alSym("ret"), []any{alSym("call"), "rt_acr_kqueue_apply", alSym("kq"), alSym("kevs"), 4}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_kqueue_del_fd",
			[]any{[]any{alSym("kq"), alSym("i64")}, []any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("kevs"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 64}}}},
				[]any{alSym("call-void"), "rt_acr_kqueue_pack_ev", alSym("kevs"), alSym("fd"), -1, 66, 0, 0},
				[]any{
					alSym("call-void"),
					"rt_acr_kqueue_pack_ev",
					[]any{alSym("+"), alSym("kevs"), 32},
					alSym("fd"),
					-2,
					66,
					0,
					0,
				},
				[]any{alSym("call-void"), "rt_acr_kqueue_apply", alSym("kq"), alSym("kevs"), 2},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_kqueue_wake",
			[]any{[]any{alSym("kq"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("kev"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}}},
				[]any{alSym("call-void"), "rt_acr_kqueue_pack_ev", alSym("kev"), 1, -10, 0, 16777216, 0},
				[]any{
					alSym("while"),
					[]any{
						alSym("<"),
						[]any{
							alSym("sext"),
							alSym("i64"),
							[]any{
								alSym("trunc"),
								alSym("i32"),
								[]any{alSym("call-ext-raw"), "kevent", 0, alSym("kq"), alSym("kev"), 1, 0, 0, 0},
							},
						},
						0,
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("call"), "rt_pal_neg_errno"}, -4},
						[]any{alSym("break")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_sys_epoll_create1",
			[]any{[]any{alSym("flags"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("kq"), alSym("i64"), -1},
					[]any{alSym("kev"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("set!"),
						alSym("kq"),
						[]any{
							alSym("sext"),
							alSym("i64"),
							[]any{alSym("trunc"), alSym("i32"), []any{alSym("call-ext-raw"), "kqueue", 0}},
						},
					},
					[]any{alSym("if"), []any{alSym(">="), alSym("kq"), 0}, []any{alSym("break")}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("e"), alSym("i64"), []any{alSym("call"), "rt_pal_neg_errno"}}},
						[]any{alSym("if"), []any{alSym("!="), alSym("e"), -4}, []any{alSym("ret"), alSym("e")}},
					},
				},
				[]any{alSym("call-void"), "rt_pal_fcntl_cloexec", alSym("kq")},
				[]any{alSym("call-void"), "rt_acr_kqueue_pack_ev", alSym("kev"), 1, -10, 33, 0, 0},
				[]any{
					alSym("while"),
					[]any{
						alSym("<"),
						[]any{
							alSym("sext"),
							alSym("i64"),
							[]any{
								alSym("trunc"),
								alSym("i32"),
								[]any{alSym("call-ext-raw"), "kevent", 0, alSym("kq"), alSym("kev"), 1, 0, 0, 0},
							},
						},
						0,
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("e"), alSym("i64"), []any{alSym("call"), "rt_pal_neg_errno"}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("e"), -4},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("close"), alSym("kq")},
								[]any{alSym("ret"), alSym("e")},
							},
						},
					},
				},
				[]any{alSym("ret"), alSym("kq")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_sys_epoll_ctl",
			[]any{
				[]any{alSym("kq"), alSym("i64")},
				[]any{alSym("op"), alSym("i64")},
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("ev"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("op"), 2},
				[]any{alSym("tailcall"), "rt_acr_kqueue_del_fd", alSym("kq"), alSym("fd")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("em"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("ev")}, 0},
							},
							4294967295,
						},
					},
					[]any{
						alSym("dat"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{
								alSym("i64->ptr"),
								[]any{
									alSym("+"),
									alSym("ev"),
									[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, 4, 8},
								},
							},
							0,
						},
					},
				},
				[]any{
					alSym("tailcall"),
					"rt_acr_reactor_arm_fd",
					alSym("kq"),
					alSym("fd"),
					alSym("em"),
					alSym("dat"),
					[]any{alSym("if"), []any{alSym("!="), []any{alSym("and"), alSym("em"), 2147483648}, 0}, 1, 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_sys_epoll_pwait",
			[]any{
				[]any{alSym("kq"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("maxev"), alSym("i64")},
				[]any{alSym("tmo"), alSym("i64")},
				[]any{alSym("sm"), alSym("i64")},
				[]any{alSym("ssz"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("one"), alSym("ptr"), []any{alSym("alloca"), 32}},
					[]any{alSym("ts_i"), alSym("i64"), 0},
					[]any{alSym("nk"), alSym("i64"), []any{alSym("shr"), alSym("maxev"), 1}},
					[]any{alSym("kbuf"), alSym("i64"), alSym("buf")},
					[]any{
						alSym("stride"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, 12, 16},
					},
					[]any{alSym("n"), alSym("i64"), 0},
					[]any{alSym("i"), alSym("i64"), 0},
					[]any{alSym("o"), alSym("i64"), 0},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("maxev"), 1}, []any{alSym("ret"), -22}},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("tmo"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("store"), alSym("i64"), alSym("ts"), 0, []any{alSym("sdiv"), alSym("tmo"), 1000}},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("ts"),
							8,
							[]any{alSym("*"), []any{alSym("srem"), alSym("tmo"), 1000}, 1000000},
						},
						[]any{alSym("set!"), alSym("ts_i"), []any{alSym("ptr->i64"), alSym("ts")}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("nk"), 1},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("nk"), 1},
						[]any{alSym("set!"), alSym("kbuf"), []any{alSym("ptr->i64"), alSym("one")}},
					},
				},
				[]any{
					alSym("set!"),
					alSym("n"),
					[]any{
						alSym("sext"),
						alSym("i64"),
						[]any{
							alSym("trunc"),
							alSym("i32"),
							[]any{
								alSym("call-ext-raw"),
								"kevent",
								0,
								alSym("kq"),
								0,
								0,
								alSym("kbuf"),
								alSym("nk"),
								alSym("ts_i"),
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("n"), 0},
					[]any{alSym("tailcall"), "rt_pal_neg_errno"},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("kp"),
								alSym("i64"),
								[]any{alSym("+"), alSym("kbuf"), []any{alSym("shl"), alSym("i"), 5}},
							},
							[]any{
								alSym("filt"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("kp")}, 8},
								},
							},
							[]any{
								alSym("kfl"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("kp")}, 10},
									},
									65535,
								},
							},
							[]any{
								alSym("kff"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("kp")}, 12},
								},
							},
							[]any{
								alSym("ud"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("kp")}, 24},
							},
							[]any{alSym("rev"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("filt"), -10},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("filt"), -1},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("rev"), 1},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), alSym("kfl"), 32768}, 0},
											[]any{alSym("set!"), alSym("rev"), []any{alSym("or"), alSym("rev"), 16}},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("filt"), -2},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("rev"), 4},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), []any{alSym("and"), alSym("kfl"), 32768}, 0},
												[]any{alSym("!="), alSym("kff"), 0},
											},
											[]any{alSym("set!"), alSym("rev"), []any{alSym("or"), alSym("rev"), 8}},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("kfl"), 16384}, 0},
									[]any{alSym("set!"), alSym("rev"), []any{alSym("or"), alSym("rev"), 8}},
								},
								[]any{
									alSym("call-void"),
									"rt_acr_reactor_pack_ev",
									[]any{alSym("+"), alSym("buf"), []any{alSym("*"), alSym("o"), alSym("stride")}},
									alSym("rev"),
									alSym("ud"),
								},
								[]any{alSym("set!"), alSym("o"), []any{alSym("+"), alSym("o"), 1}},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), alSym("o")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_sys_epoll_pwait2",
			[]any{
				[]any{alSym("kq"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("maxev"), alSym("i64")},
				[]any{alSym("ts"), alSym("i64")},
				[]any{alSym("sm"), alSym("i64")},
				[]any{alSym("ssz"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), -38},
		},
		[]any{
			alSym("routine"),
			"rt_acr_sys_getsockname",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("sa"), alSym("i64")},
				[]any{alSym("alen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_pal_getsockname", alSym("fd"), alSym("sa"), alSym("alen")},
		},
		[]any{
			alSym("routine"),
			"rt_acr_sys_sendmsg",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("mh"), alSym("i64")},
				[]any{alSym("flags"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_pal_sendmsg", alSym("fd"), alSym("mh"), alSym("flags")},
		},
		[]any{
			alSym("routine"),
			"rt_acr_sys_sendfile",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("ffd"), alSym("i64")},
				[]any{alSym("offp"), alSym("i64")},
				[]any{alSym("count"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lenp"), alSym("ptr"), []any{alSym("alloca"), 8}},
					[]any{
						alSym("off"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("offp")}, 0},
					},
				},
				[]any{alSym("store"), alSym("i64"), alSym("lenp"), 0, alSym("count")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("rc"),
							alSym("i64"),
							[]any{
								alSym("sext"),
								alSym("i64"),
								[]any{
									alSym("trunc"),
									alSym("i32"),
									[]any{
										alSym("call-ext-raw"),
										"sendfile",
										0,
										alSym("ffd"),
										alSym("fd"),
										alSym("off"),
										[]any{alSym("ptr->i64"), alSym("lenp")},
										0,
										0,
									},
								},
							},
						},
						[]any{alSym("sent"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("lenp"), 0}},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("sent"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("offp")},
								0,
								[]any{alSym("+"), alSym("off"), alSym("sent")},
							},
							[]any{alSym("ret"), alSym("sent")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("rc"), 0},
						[]any{alSym("tailcall"), "rt_pal_neg_errno"},
					},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_sys_splice",
			[]any{
				[]any{alSym("fi"), alSym("i64")},
				[]any{alSym("oi"), alSym("i64")},
				[]any{alSym("fo"), alSym("i64")},
				[]any{alSym("oo"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("fl"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), -38},
		},
		[]any{
			alSym("routine"),
			"rt_acr_sys_io_uring_setup",
			[]any{[]any{alSym("entries"), alSym("i64")}, []any{alSym("params"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), -38},
		},
		[]any{
			alSym("routine"),
			"rt_acr_sys_io_uring_enter",
			[]any{
				[]any{alSym("rfd"), alSym("i64")},
				[]any{alSym("sub"), alSym("i64")},
				[]any{alSym("minc"), alSym("i64")},
				[]any{alSym("fl"), alSym("i64")},
				[]any{alSym("sig"), alSym("i64")},
				[]any{alSym("ssz"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), -38},
		},
		[]any{
			alSym("routine"),
			"rt_acr_sys_io_uring_register",
			[]any{
				[]any{alSym("rfd"), alSym("i64")},
				[]any{alSym("op"), alSym("i64")},
				[]any{alSym("arg"), alSym("i64")},
				[]any{alSym("nargs"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), -38},
		},
	}
}

// Return the signature allowlist for xa-acr-reactor-apple-routines (Apple manifests only).
func xaAcrReactorAppleExpectedSigs() any {
	return []any{
		[]any{"rt_acr_kqueue_pack_ev", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, nil},
		[]any{"rt_acr_kqueue_apply", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_arm_fd", []any{"i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_kqueue_del_fd", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_kqueue_wake", []any{"i64"}, nil},
		[]any{"rt_acr_sys_epoll_create1", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_sys_epoll_ctl", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_sys_epoll_pwait", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_sys_epoll_pwait2", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_sys_getsockname", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_sys_sendmsg", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_sys_sendfile", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_sys_splice", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_sys_io_uring_setup", []any{"i64", "i64"}, []any{"i64"}},
		[]any{
			"rt_acr_sys_io_uring_enter",
			[]any{"i64", "i64", "i64", "i64", "i64", "i64"},
			[]any{"i64"},
		},
		[]any{"rt_acr_sys_io_uring_register", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
	}
}

// Return the Apple-only reactor forms (kqueue shims) for target descriptor td, or nil for non-Apple targets.
func xaAcrReactorAppleFormsFor(td any) any {
	if (pairp(td) && alTruthy(xaTgtAppleP(td))) {
		return xaAcrReactorAppleRoutines()
	} else {
		return nil
	}
}

// Return the Apple-only reactor signatures for target descriptor td, or nil for non-Apple targets.
func xaAcrReactorAppleSigsFor(td any) any {
	if (pairp(td) && alTruthy(xaTgtAppleP(td))) {
		return xaAcrReactorAppleExpectedSigs()
	} else {
		return nil
	}
}

// Return the complete list of trusted Alien-S v2 forms for the ACR epoll reactor module.
func xaAcrReactorForms() any {
	return xaAcrReactorConcat(
		[]any{
			xaAcrReactorDataForms(),
			xaAcrReactorUringRoutines(),
			xaAcrReactorCloseRoutines(),
			xaAcrReactorCoreRoutines(),
			xaAcrReactorWaitRoutines(),
			xaAcrReactorUnixRoutines(),
			xaAcrReactorTcpRoutines(),
			xaAcrReactorV6UdpRoutines(),
			xaAcrReactorNodeDataForms(),
			xaAcrReactorNodeRoutines(),
		},
	)
}

// Return the exact signature allowlist matching every (routine ...) in xa-acr-reactor-forms.
func xaAcrReactorExpectedSigs() any {
	return []any{
		[]any{"rt_acr_uring_probe_multi", nil, []any{"i64"}},
		[]any{"rt_acr_uring_choose_mode", nil, []any{"i64"}},
		[]any{"rt_acr_uring_probe_mode", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_enable_locked", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_enter", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_clear_queue", []any{"i64"}, nil},
		[]any{"rt_acr_uring_enqueue_locked", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_submit_locked", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_drain_locked", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_close_sync", []any{"i64", "i64", "i64"}, nil},
		[]any{"rt_acr_uring_await_ack", []any{"i64", "i64", "i64"}, nil},
		[]any{"rt_acr_uring_local_p", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_kick", []any{"i64"}, nil},
		[]any{"rt_acr_reactor_evfd_drain", []any{"i64"}, nil},
		[]any{"rt_acr_uring_put_locked", []any{"i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_pending", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_flush_locked", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_unwatch_locked", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_uring_forget_locked", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_cancel_token_locked", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_watch_locked", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_refresh_locked", []any{"i64", "i64", "i64", "i64"}, nil},
		[]any{"rt_acr_uring_writer_left_locked", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_uring_migrate_locked", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_retire", []any{"i64"}, nil},
		[]any{"rt_acr_uring_harvest_locked", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_bridge_locked", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_cq_ready", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_needs_enter", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_wait", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_uring_spin", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_uring_peer_locked", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_inline_poll", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_cache_edge_locked", []any{"i64", "i64", "i64"}, nil},
		[]any{"rt_acr_uring_dispose", []any{"i64"}, nil},
		[]any{"rt_acr_uring_open", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_init_shards", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_uring_queue_locked", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_uring_cancel_locked", []any{"i64", "i64", "i64"}, nil},
		[]any{"rt_acr_uring_cancel_slot", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_cancel_done", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_sqe", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, nil},
		[]any{"rt_acr_uring_find_locked", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_token_locked", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_expire_locked", []any{"i64", "i64", "i64"}, []any{"i64", "i64"}},
		[]any{"rt_acr_reactor_dispatch_locked", []any{"i64", "i64", "i64", "i64"}, []any{"i64", "i64"}},
		[]any{
			"rt_acr_uring_stage_locked",
			[]any{"i64", "i64", "i64", "i64", "i64"},
			[]any{"i64", "i64", "i64"},
		},
		[]any{"rt_acr_uring_fail", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_uring_entry", []any{"i64"}, nil},
		[]any{"rt_acr_uring_shards", nil, []any{"i64"}},
		[]any{"rt_acr_uring_test_stat", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_shard_ptr", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_default_shard", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_timeout_ns", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_epoll_wait", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_publish_wait", []any{"i64", "i64", "i64", "i64"}, nil},
		[]any{"rt_acr_reactor_fdsh_ptr", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_lock_home", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_rehome", []any{"i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_lock_route", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_pack_ev", []any{"i64", "i64", "i64"}, nil},
		[]any{"rt_acr_reactor_fdwt_ptr", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_heap_place", []any{"i64", "i64", "i64", "i64"}, nil},
		[]any{"rt_acr_reactor_heap_up", []any{"i64", "i64", "i64", "i64"}, nil},
		[]any{"rt_acr_reactor_heap_down", []any{"i64", "i64", "i64", "i64", "i64"}, nil},
		[]any{"rt_acr_reactor_heap_push", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_heap_remove", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_reactor_poll_shard_ex", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, nil},
		[]any{"rt_acr_reactor_poll_shard", []any{"i64", "i64", "i64", "i64", "i64"}, nil},
		[]any{"rt_acr_reactor_steal_poll_peers", []any{"i64", "i64", "i64", "i64"}, nil},
		[]any{"rt_acr_reactor_peer_stalled", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_link_locked", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_reactor_unlink_locked", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_reactor_fd_iter", []any{"i64", "i64"}, []any{"i64", "i64"}},
		[]any{"rt_acr_reactor_rearm_or_del_locked", []any{"i64", "i64", "i64"}, nil},
		[]any{"rt_acr_reactor_fdst_ptr", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_fd_et_locked", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_wake_list", []any{"i64"}, nil},
		[]any{"rt_acr_reactor_del_fd", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_reactor_cancel_where", []any{"i64", "i64", "i64"}, nil},
		[]any{"rt_acr_reactor_cancel_key", []any{"i64"}, nil},
		[]any{"rt_acr_reactor_cancel_key_fd", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_reactor_cancel_actor", []any{"i64"}, nil},
		[]any{"rt_acr_reactor_expire", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_dispatch", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_entry", []any{"i64"}, nil},
		[]any{"rt_acr_reactor_ensure", nil, nil},
		[]any{"rt_acr_reactor_wait_fd_key", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_wait_fd_dl", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{
			"rt_acr_reactor_wait_op",
			[]any{"i64", "i64", "i64", "i64", "i64", "i64"},
			[]any{"i64", "i64"},
		},
		[]any{"rt_acr_reactor_epoll_link_locked", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_wait_impl", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_wait_fd_tok", []any{"i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_wait_fd_rel", []any{"i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_fdep_ptr", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_tcp_fd_publish_stream", []any{"i64"}, []any{"val"}},
		[]any{"rt_acr_tcp_fd_publish_kind", []any{"i64", "i64"}, []any{"val"}},
		[]any{"rt_acr_reactor_wait_park", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_reactor_wait_fd", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_epoll_wait_fd", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_ux_lstat", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_unix_listen", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_unix_connect", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_unix_accept", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_ux_read_line_impl", []any{"val", "i64", "i64"}, []any{"val"}},
		[]any{"rt_acr_unix_read_line", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_unix_read_line_bounded", []any{"val", "val", "val"}, []any{"val"}},
		[]any{"rt_acr_ux_write_impl", []any{"val", "val", "i64"}, []any{"val"}},
		[]any{"rt_acr_unix_write", []any{"val", "val"}, []any{"val"}},
		[]any{"rt_acr_unix_write_bounded", []any{"val", "val", "val"}, []any{"val"}},
		[]any{"rt_acr_unix_close", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_tcp_fd_lock_ptr", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_tcp_fd_publish", []any{"i64"}, []any{"val"}},
		[]any{"rt_acr_tcp_fd_slot_locked", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_tcp_fd_live_p", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_tcp_fd_get", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_tcp_fd_take", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_tcp_fd_put", []any{"i64"}, nil},
		[]any{"rt_acr_net_wait_dl", []any{"i64", "i64"}, []any{"i64", "i64"}},
		[]any{"rt_acr_connect_wait", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_monotonic_ns", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_tcp_listen_publish", []any{"i64", "i64"}, []any{"val"}},
		[]any{"rt_acr_tcp_listen", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_tcp_listen_reuseport", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_tcp_accept", []any{"val", "val"}, []any{"val"}},
		[]any{"rt_acr_tcp_connect", []any{"val", "val", "val"}, []any{"val"}},
		[]any{"rt_acr_tcp_read", []any{"val", "val", "val"}, []any{"val"}},
		[]any{"rt_acr_tcp_write", []any{"val", "val", "val"}, []any{"val"}},
		[]any{"rt_acr_tcp_sendfile", []any{"val", "val", "val"}, []any{"val"}},
		[]any{"rt_acr_xfer_live", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_xfer_deadline", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_tcp_xfer", []any{"val", "val", "val", "i64"}, []any{"val"}},
		[]any{"rt_acr_tcp_file_open", []any{"i64", "i64", "i64"}, []any{"i64", "i64"}},
		[]any{"rt_acr_tcp_sendfile_impl", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_tcp_splice_impl", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_uring_probe", nil, []any{"i64"}},
		[]any{"rt_acr_tcp_close", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_parse_ipv6", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_fmt_ipv4", []any{"i64"}, []any{"val"}},
		[]any{"rt_acr_fmt_ipv6", []any{"i64"}, []any{"val"}},
		[]any{"rt_acr_tcp6_listen", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_tcp6_listen_reuseport", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_tcp6_connect", []any{"val", "val", "val"}, []any{"val"}},
		[]any{"rt_acr_udp_bind", []any{"val", "val"}, []any{"val"}},
		[]any{"rt_acr_udp_send_to", []any{"val", "val", "val", "val", "val"}, []any{"val"}},
		[]any{"rt_acr_udp_recv_from", []any{"val", "val", "val"}, []any{"val"}},
		[]any{"rt_acr_udp_close", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_node_backoff", []any{"i64"}, nil},
		[]any{"rt_acr_node_lock_peer", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_node_wait_dl", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_node_xfer", []any{"i64", "i64", "i64", "i64", "i64"}, []any{"i64", "i64"}},
		[]any{"rt_acr_node_client_hs", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_node_dial", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_node_peer_get", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_node_drop_fd_locked", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_node_write_frame", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_node_send_remote", []any{"i64", "i64", "val"}, []any{"val"}},
		[]any{"rt_acr_node_send_mon_req", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_node_read_exact_dl", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_ctrl_write_exact", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_ctrl_alloc", nil, []any{"i64"}},
		[]any{"rt_acr_ctrl_free", []any{"i64"}, nil},
		[]any{"rt_acr_ctrl_worker_entry", []any{"i64"}, nil},
		[]any{"rt_acr_ctrl_ensure", nil, nil},
		[]any{"rt_acr_ctrl_submit", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_node_send_down_async", []any{"i64", "i64", "i64", "i64", "i64"}, nil},
		[]any{"rt_acr_node_send_demon_async", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, nil},
		[]any{"rt_acr_peer_watch_read_hdr", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_peer_watch_loop", []any{"i64"}, nil},
		[]any{"rt_acr_node_read_hdr", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_node_conn_loop", []any{"i64"}, nil},
		[]any{"rt_acr_node_accept_loop", []any{"i64"}, nil},
		[]any{"rt_acr_node_listen", []any{"val", "val"}, []any{"val"}},
		[]any{"rt_acr_node_connect", []any{"val", "val", "val"}, []any{"val"}},
	}
}

// Extend fn-lbl-map with first-class ACR non-blocking unix-*, and node-* builtin closure mappings.
func xaAcrReactorBcloFnLbls(fnLblMap any) any {
	__th_1 := fnLblMap
	__th_2 := xaSbPut("__acr_b_unix_listen", []any{"rt_acr_unix_listen", "rt_acr_clo_unix_listen", 1}, __th_1)
	__th_3 := xaSbPut(
		"__acr_b_unix_connect",
		[]any{"rt_acr_unix_connect", "rt_acr_clo_unix_connect", 1},
		__th_2,
	)
	__th_4 := xaSbPut("__acr_b_unix_accept", []any{"rt_acr_unix_accept", "rt_acr_clo_unix_accept", 1}, __th_3)
	__th_5 := xaSbPut(
		"__acr_b_unix_read_line",
		[]any{"rt_acr_unix_read_line", "rt_acr_clo_unix_read_line", 1},
		__th_4,
	)
	__th_6 := xaSbPut(
		"__acr_b_unix_read_line_bounded",
		[]any{"rt_acr_unix_read_line_bounded", "rt_acr_clo_unix_read_line_bounded", 3},
		__th_5,
	)
	__th_7 := xaSbPut("__acr_b_unix_write", []any{"rt_acr_unix_write", "rt_acr_clo_unix_write", 2}, __th_6)
	__th_8 := xaSbPut(
		"__acr_b_unix_write_bounded",
		[]any{"rt_acr_unix_write_bounded", "rt_acr_clo_unix_write_bounded", 3},
		__th_7,
	)
	__th_9 := xaSbPut("__acr_b_unix_close", []any{"rt_acr_unix_close", "rt_acr_clo_unix_close", 1}, __th_8)
	__th_10 := xaSbPut("__acr_b_node_listen", []any{"rt_acr_node_listen", "rt_acr_clo_node_listen", 2}, __th_9)
	return xaSbPut(
		"__acr_b_node_connect",
		[]any{"rt_acr_node_connect", "rt_acr_clo_node_connect", 3},
		__th_10,
	)
}

// Construct the standalone reactor manifest for a target descriptor or name ("x86-64", "aarch64", a triple).
// Raw Linux syscall stubs are emitted only for Linux-kernel targets; Apple gets the kqueue shims (zero svc).
func xaAcrReactorManifestFor(target any) any {
	td := func() any { if stringp(target) { return xaTgtLookup(target) }; return target }()
	_chk := func() any { if (td == nil) { return func() any { panic(alCat("acr-reactor: unsupported target: ", alStr(target))) }() }; return true }()
	linuxK := xaTgtLinuxKernelP(td)
	isa := xaTgtIsa(td)
	asmIr := func() any {
		if (!alTruthy(linuxK)) {
			return nil
		} else if alEqual(isa, "x86-64") {
			return xaAcrReactorX64AsmIr()
		} else if alEqual(isa, "aarch64") {
			return xaAcrReactorA64AsmIr()
		} else {
			panic(alCat("acr-reactor: unsupported arch: ", alStr(target)))
		}
	}()
	return xaAcrMkManifest(
		"xa_acr_reactor",
		xaAppendFast(xaAcrReactorForms(), xaAcrReactorAppleFormsFor(td)),
		xaAppendFast(xaAcrReactorExpectedSigs(), xaAcrReactorAppleSigsFor(td)),
		nil,
		asmIr,
		func() any { if alTruthy(linuxK) { return xaAcrReactorAsmRoots() }; return nil }(),
		xaAppendFast(xaAcrReactorDataIr(), xaAcrUringDataIr()),
		xaAppendFast(xaAcrReactorDataLabels(), xaAcrUringDataLabels()),
		xaAcrReactorRelocTargets(),
	)
}

// Construct the default x86-64 standalone reactor manifest.
func xaAcrReactorManifest() any {
	return xaAcrReactorManifestFor("x86-64")
}

// Collect label names defined by (lbl "name") forms in an AArch64 ASM IR list.
// local
func xaAcrReactorA64Lbls(insts any, acc any) any {
	if (insts == nil) {
		return acc
	} else {
		ins := alHead(insts)
		if (pairp(ins) && alEq(alHead(ins), alSym("lbl")) && pairp(alTail(ins)) && stringp(nth(1, ins))) {
			return xaAcrReactorA64Lbls(alTail(insts), xaSbPut(nth(1, ins), true, acc))
		} else {
			return xaAcrReactorA64Lbls(alTail(insts), acc)
		}
	}
}

// Verify every ASM root label is present in lbls-map.
// local
func xaAcrReactorCheckLbls(roots any, lblsMap any) any {
	if (roots == nil) {
		return true
	} else if (xaSbGet(alHead(alHead(roots)), lblsMap) == nil) {
		panic(alCat("acr-reactor-selftest: missing aarch64 ASM root: ", alHead(alHead(roots))))
	} else {
		return xaAcrReactorCheckLbls(alTail(roots), lblsMap)
	}
}

// Add ACR core runtime routine return signatures needed when lowering acr-reactor standalone.
// local
func xaAcrReactorRtDepSigs(sigs any) any {
	__th_1 := sigs
	__th_2 := xaSbPut("rt_acr_current_actor", []any{"i64"}, __th_1)
	__th_3 := xaSbPut("rt_acr_park_wait_io", nil, __th_2)
	__th_4 := xaSbPut("rt_acr_wake_from_io", nil, __th_3)
	__th_5 := xaSbPut("rt_acr_desc_release", nil, __th_4)
	__th_6 := xaSbPut("rt_acr_ctx_switch", nil, __th_5)
	__th_7 := xaSbPut("rt_acr_finish_handoff", nil, __th_6)
	__th_8 := xaSbPut("rt_acr_tbl_lookup", []any{"i64"}, __th_7)
	__th_9 := xaSbPut("rt_acr_deliver_msg", []any{"i64"}, __th_8)
	__th_10 := xaSbPut("rt_acr_ensure_sched", nil, __th_9)
	__th_11 := xaSbPut("rt_acr_conn_alloc", []any{"i64"}, __th_10)
	__th_12 := xaSbPut("rt_acr_conn_close", nil, __th_11)
	__th_13 := xaSbPut("rt_acr_conn_release", nil, __th_12)
	__th_14 := xaSbPut("rt_acr_rmon_add", []any{"i64"}, __th_13)
	__th_15 := xaSbPut("rt_acr_rmon_handle_down", nil, __th_14)
	__th_16 := xaSbPut("rt_acr_rmon_flush_node_gen", nil, __th_15)
	__th_17 := xaSbPut("rt_acr_rwatch_attach", []any{"i64"}, __th_16)
	__th_18 := xaSbPut("rt_acr_rwatch_remove", nil, __th_17)
	__th_19 := xaSbPut("rt_acr_rwatch_purge_conn", nil, __th_18)
	__th_20 := xaSbPut("rt_w2p_tcl_reserve", []any{"i64"}, __th_19)
	__th_21 := xaSbPut("rt_w2p_cpend_claim", []any{"i64"}, __th_20)
	__th_22 := xaSbPut("rt_acr_parse_env_u64", []any{"i64"}, __th_21)
	__th_23 := xaSbPut("rt_acr_parse_sim_seed", []any{"i64"}, __th_22)
	__th_24 := xaSbPut("rt_acr_claim_worker_wake_ex", []any{"i64"}, __th_23)
	__th_25 := xaSbPut("rt_acr_signal_worker", nil, __th_24)
	__th_26 := xaSbPut("rt_acr_signal_sleeping_peer", nil, __th_25)
	__th_27 := xaSbPut("rt_acr_wake_batch_on_worker", []any{"i64"}, __th_26)
	__th_28 := xaSbPut("rt_acr_dio_stat_fd", []any{"i64"}, __th_27)
	return xaSbPut("rt_acr_dio_detach_cstr", []any{"i64", "i64"}, __th_28)
}

// Verify reactor manifest validation, dual-arch (x86-64 & aarch64) Alien-S v2 lowering,
// ASM root signatures, AArch64 ASM labels, bclo mappings, and privileged AIR verification.
func xaAcrSelftestReactor() any {
	manX64 := xaAcrReactorManifestFor("x86-64")
	manA64 := xaAcrReactorManifestFor("aarch64")
	vr := xaAcrValidateManifest(manX64)
	if (!alTruthy(xaAcrOkP(vr))) {
		panic(alCat("acr-reactor-selftest: x64 manifest validation failed: ", alTail(vr)))
	} else {
		vv := alTail(vr)
		optData := nth(0, vv)
		optRforms := nth(1, vv)
		optSigs := nth(2, vv)
		bmap := xaAcrReactorBcloFnLbls(map[any]any{})
		bUl := xaSbGet("__acr_b_unix_listen", bmap)
		bUc := xaSbGet("__acr_b_unix_close", bmap)
		a64Lbls := xaAcrReactorA64Lbls(xaAcrManExtraAsmIr(manA64), map[any]any{})
		_a64Ok := xaAcrReactorCheckLbls(xaAcrManAsmRoots(manA64), a64Lbls)
		if (!(alEqual(alTail(bUl), []any{"rt_acr_unix_listen", "rt_acr_clo_unix_listen", 1}) &&
			alEqual(alTail(bUc), []any{"rt_acr_unix_close", "rt_acr_clo_unix_close", 1}))) {
			panic("acr-reactor-selftest: bclo-fn-lbls mismatch")
		} else {
			stockRaw := xaAirRtFullRawAndLblMap()
			mergedSigs := xaAcrReactorRtDepSigs(xaAcrMergeMap(optSigs, nth(2, stockRaw)))
			fnsX640 := xaAirRtLowerRoutines(optRforms, "x86-64", mergedSigs)
			fnsX64 := xaAirLFixEffectsOpts(fnsX640, true)
			_asmX64 := xaAcrCheckAsmCalls(fnsX64, xaAcrManAsmRoots(manX64))
			modX64 := xaAirMkMod("xa_acr_reactor_x64", optData, fnsX64, []any{"privileged"})
			verX64 := xaAirVerifyModOpts(modX64, true)
			fnsA640 := xaAirRtLowerRoutines(optRforms, "aarch64", mergedSigs)
			fnsA64 := xaAirLFixEffectsOpts(fnsA640, true)
			_asmA64 := xaAcrCheckAsmCalls(fnsA64, xaAcrManAsmRoots(manA64))
			modA64 := xaAirMkMod("xa_acr_reactor_a64", optData, fnsA64, []any{"privileged"})
			verA64 := xaAirVerifyModOpts(modA64, true)
			if (nth(0, verX64) == nil) {
				panic(alCat("acr-reactor-selftest: x86-64 AIR verify failed: ", xaBeX64JoinErrs(nth(1, verX64))))
			} else if (nth(0, verA64) == nil) {
				panic(alCat("acr-reactor-selftest: aarch64 AIR verify failed: ", xaBeX64JoinErrs(nth(1, verA64))))
			} else {
				return alCat("acr-reactor-selftest ok (", alStr(xaListLen(fnsX64)), " routines, ", alStr(xaListLen(xaAcrManAsmRoots(manX64))), " dual-arch asm roots, ", alStr(xaListLen(xaAcrManDataLabels(manX64))), " data labels, x86-64+aarch64 AIR verified)")
			}
		}
	}
}

