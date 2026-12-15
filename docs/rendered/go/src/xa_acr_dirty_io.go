// [Alien pure view (go) | 33 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alList(xs ...any) []any { return xs }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }

// Flatten a list of Alien-S v2 form groups preserving declaration order.
// local
func xaAcrDioConcat(groups any) any {
	return reverse(xaAirRtW2pConcatRev(groups, nil))
}

// Single source of truth for the 22 dirty-I/O first-class builtin closures `(stem . arity)`.
// local
func xaAcrDioBcloSpecs() any {
	return []any{
		alCons("read_file", 1),
		alCons("write_file", 2),
		alCons("append_file", 2),
		alCons("bytes_write_file", 3),
		alCons("sys_stat", 1),
		alCons("sys_mkdir", 1),
		alCons("sys_rename", 2),
		alCons("sys_unlink", 1),
		alCons("read_line", 0),
		alCons("sys_exec", 2),
		alCons("proc_spawn", 1),
		alCons("proc_write", 2),
		alCons("proc_read_line", 1),
		alCons("proc_wait", 1),
		alCons("sys_lstat", 1),
		alCons("sys_readlink", 1),
		alCons("sys_getcwd", 0),
		alCons("sys_readdir", 1),
		alCons("shm_ring_call", 3),
		alCons("fd_flock", 2),
		alCons("fd_fdatasync", 1),
		alCons("fd_fsync_dir", 1),
	}
}

// Slow-lane scalar `.data` globals emitted before the 64-quad `acr_dio_proc_refs` array:
// - `acr_dio_d_*` / `acr_dio_deferred` / `acr_dio_retry_owner`: deferred flock FIFOs (5 ms and 25 ms) under
//   `acr_dio_q_lock` (`retry_owner`: 0 = unowned, wid+1 drains due retries, -(wid+1) owns the timer).
// - `acr_dio_base/queued/running/slow`: elastic pool accounting and workers blocked in `rt_acr_dio_wait_fd`.
// - `acr_dio_readers`: running external-readiness jobs capped at 56 so 8 of 64 workers always stay free for
//   unblocking ops (`proc-write` and OP 22 stream writes).
// - `acr_dio_stdin_mode`: cached stdin read strategy (0 = unprobed, see `rt_acr_dio_stdin_mode`).
// local
func xaAcrDioScalarGlobalsA() any {
	return []any{
		"acr_dio_inited",
		"acr_dio_init_lock",
		"acr_dio_nworkers",
		"acr_dio_q_lock",
		"acr_dio_q_head",
		"acr_dio_q_tail",
		"acr_dio_q_futex",
		"acr_dio_d_head",
		"acr_dio_d_tail",
		"acr_dio_d_backoff_head",
		"acr_dio_d_backoff_tail",
		"acr_dio_deferred",
		"acr_dio_retry_owner",
		"acr_dio_base",
		"acr_dio_queued",
		"acr_dio_running",
		"acr_dio_slow",
		"acr_dio_readers",
		"acr_dio_stdin_mode",
	}
}

// Fast-lane scalar `.data` globals emitted after `acr_dio_proc_refs` (isolated FS + SHM OP 20 queue/pool).
// local
func xaAcrDioScalarGlobalsB() any {
	return []any{
		"acr_dio_fast_inited",
		"acr_dio_fast_init_lock",
		"acr_dio_fast_nworkers",
		"acr_dio_fast_q_lock",
		"acr_dio_fast_q_head",
		"acr_dio_fast_q_tail",
		"acr_dio_fast_q_futex",
		"acr_dio_fast_base",
		"acr_dio_fast_queued",
		"acr_dio_fast_running",
		"acr_dio_fast_slow",
		"acr_dio_fast_readers",
	}
}

// Emit `(label L) (quad-data 0)` for each label in `lbls` onto `acc`.
// local
func xaAcrDioQuadZeroLabels(lbls any, acc any) any {
	if (lbls == nil) {
		return acc
	} else {
		return xaAcrDioQuadZeroLabels(alTail(lbls), xaAsm(acc, label(alHead(lbls)), quadData(0)))
	}
}

// Emit `n` consecutive `(quad-data 0)` words onto `acc`.
// local
func xaAcrDioQuadZeros(n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaAcrDioQuadZeros(alWrap((n - 1)), xaAsm(acc, quadData(0)))
	}
}

// Emit `xa-rt-data-bclo` for each `(stem . arity)` in `specs` onto `acc`.
// local
func xaAcrDioEmitBclos(specs any, acc any) any {
	if (specs == nil) {
		return acc
	} else {
		sp := alHead(specs)
		return xaAcrDioEmitBclos(
			alTail(specs),
			xaRtDataBclo(
				alCat("rt_acr_clo_io_", alHead(sp)),
				alCat("rt_acr_io_", alHead(sp)),
				alTail(sp),
				acc,
			),
		)
	}
}

// Map `(stem . arity)` specs to strings with prefix `pfx`.
// local
func xaAcrDioMapPfx(specs any, pfx any, acc any) any {
	if (specs == nil) {
		return reverse(acc)
	} else {
		return xaAcrDioMapPfx(alTail(specs), pfx, alCons(alCat(pfx, alHead(alHead(specs))), acc))
	}
}

// Emit forward normalized .data IR for dirty I/O pool state and first-class builtin closures.
// `acr_dio_proc_refs` holds 64 per-slot active dirty-I/O reference counts mirroring `rt_proc_tab[0..63]`:
// reaping (`wait4`) waits until slot refcount == 0 after `waitid(WNOWAIT)` so no concurrent
// proc-read-line/proc-write job can still advertise a reaped or reusable PID in `job+120`.
func xaAcrDioDataIr() any {
	return reverse(
		xaAsm(
			nil,
			align8(),
			xaAcrDioQuadZeroLabels(xaAcrDioScalarGlobalsA()),
			label("acr_dio_proc_refs"),
			xaAcrDioQuadZeros(64),
			xaAcrDioQuadZeroLabels(xaAcrDioScalarGlobalsB()),
			xaAcrDioEmitBclos(xaAcrDioBcloSpecs()),
		),
	)
}

// Return the exact list of static .data labels defined by xa-acr-dio-data-ir.
func xaAcrDioDataLabels() any {
	return append(
		xaAcrDioScalarGlobalsA(),
		alCons("acr_dio_proc_refs", append(xaAcrDioScalarGlobalsB(), xaAcrDioMapPfx(xaAcrDioBcloSpecs(), "rt_acr_clo_io_", nil))),
	)
}

// Return the exact quad-label relocation targets referenced by xa-acr-dio-data-ir.
func xaAcrDioRelocTargets() any {
	return xaAcrDioMapPfx(xaAcrDioBcloSpecs(), "rt_acr_io_", nil)
}

// Return static AIR (data ...) forms for dirty I/O env key, empty string, and errors.
// local
func xaAcrDioDataForms() any {
	return []any{
		[]any{alSym("data"), "acr_d_env_dirty_workers", "raw", "ALIEN_ACR_DIRTY_WORKERS="},
		[]any{alSym("data"), "acr_d_dio_empty", "string", ""},
		[]any{alSym("data"), "acr_d_dio_stdin_path", "raw", "/proc/self/fd/0"},
		[]any{
			alSym("data"),
			"acr_d_msg_dio_init_err",
			"string",
			"ACR dirty I/O pool initialization error\n",
		},
		[]any{alSym("data"), "acr_d_dio_usrbin", "string", "/usr/bin/"},
		[]any{alSym("data"), "acr_d_dio_bin", "string", "/bin/"},
		[]any{alSym("data"), "acr_d_dio_usrlocbin", "string", "/usr/local/bin/"},
		[]any{alSym("data"), "acr_d_dio_sexec_pre", "string", "sys-exec: cannot execute '"},
		[]any{alSym("data"), "acr_d_dio_pspawn_pre", "string", "proc-spawn: cannot execute '"},
		[]any{
			alSym("data"),
			"acr_d_dio_sexec_post",
			"string",
			"' (bare names resolve only in /usr/bin:/bin:/usr/local/bin; use ./x or an absolute path)",
		},
		[]any{alSym("data"), "acr_d_dio_sexec_post2", "string", "'"},
		[]any{alSym("data"), "acr_d_dio_nl", "string", "\n"},
		[]any{alSym("data"), "acr_d_dio_rl_toolarge", "string", "read-line exceeded 16 MiB limit\n"},
		[]any{alSym("data"), "acr_d_dio_proc_handle", "string", "proc: invalid or closed handle\n"},
		[]any{alSym("data"), "acr_d_dio_proc_full", "string", "proc-spawn: process table full\n"},
		[]any{
			alSym("data"),
			"acr_d_dio_argv_big",
			"string",
			"sys-exec/proc-spawn: argv exceeds 1048576 entries\n",
		},
		[]any{
			alSym("data"),
			"acr_d_dio_argv_bytes",
			"string",
			"sys-exec/proc-spawn: argv exceeds 16777216 bytes\n",
		},
	}
}

// Emit the actor-side read-file wrapper that parks the caller during blocking reads.
// local
func xaAcrDioAbiRead() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_io_read_file",
			[]any{[]any{alSym("path"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 2},
			[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}},
					[]any{alSym("po"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}},
					[]any{
						alSym("plen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("po")}, 8},
					},
					[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
					[]any{alSym("pstack"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
					[]any{alSym("rstack"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
					[]any{alSym("job"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("pbuf"), alSym("i64")}, []any{alSym("pcap"), alSym("i64")}},
					[]any{
						alSym("call"),
						"rt_acr_dio_detach_cstr",
						[]any{alSym("+"), alSym("po"), 16},
						alSym("plen"),
						alSym("pstack"),
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("pbuf"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1s_io_err"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 16, 1},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 24, alSym("pbuf")},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32, alSym("rstack")},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40, 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48, alSym("sb")},
					[]any{alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")},
					[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("pbuf"), alSym("pcap")},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 88},
							7,
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("sfd"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 56},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("call"), "rt_acr_dio_cancelled", alSym("job")}, 0},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("close"), alSym("sfd")},
									[]any{alSym("call-void"), "rt_w1s_io_err"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 16, 21},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 24, alSym("sfd")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32, alSym("rstack")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40, 0},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48, alSym("sb")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 56, 0},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 64, 0},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 72, 0},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 88, 0},
							[]any{alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 88},
							0,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1s_io_err"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rbuf"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 56},
							},
							[]any{
								alSym("rlen"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 64},
							},
							[]any{
								alSym("rcap"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 72},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("rlen"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("rbuf"), alSym("rcap")},
								[]any{alSym("ret"), []any{alSym("data"), "acr_d_dio_empty"}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sb"), 2},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
									[]any{
										alSym("totb"),
										alSym("i64"),
										[]any{alSym("and"), []any{alSym("+"), alSym("rlen"), 24}, -8},
									},
									[]any{
										alSym("used_sb"),
										alSym("i64"),
										[]any{
											alSym("-"),
											[]any{alSym("hp-get")},
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
												0,
											},
										},
									},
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
									[]any{
										alSym("or"),
										[]any{alSym("u>"), alSym("used_sb"), alSym("mlft")},
										[]any{alSym("u>"), alSym("totb"), []any{alSym("-"), alSym("mlft"), alSym("used_sb")}},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("rbuf"), alSym("rcap")},
										[]any{alSym("call-void"), "rt_w1s_fatal_sb_mem"},
										[]any{alSym("ret"), []any{nil}},
									},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("out"),
									alSym("val"),
									[]any{alSym("call"), "rt_w1s_str_alloc_large", alSym("rlen"), 0},
								},
								[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
							},
							[]any{
								alSym("call-void"),
								"rt_acr_dio_memcpy",
								[]any{alSym("+"), alSym("oo"), 16},
								alSym("rbuf"),
								alSym("rlen"),
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oo")}, 8, alSym("rlen")},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
								alSym("rlen"),
								[]any{alSym("trunc"), alSym("i8"), 0},
							},
							[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("rbuf"), alSym("rcap")},
							[]any{alSym("ret"), alSym("out")},
						},
					},
				},
			},
		},
	}
}

// Emit `(store i64 (i64->ptr job) off val)` statements for a list of `(off val)` pairs.
// local
func xaAcrDioJobInit(pairs any, acc any) any {
	if (pairs == nil) {
		return reverse(acc)
	} else {
		p := alHead(pairs)
		return xaAcrDioJobInit(
			alTail(pairs),
			alCons(alQuasiquote(alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("job")), alUnquote(alHead(p)), alUnquote(alHead(alTail(p))))), acc),
		)
	}
}

// Build `rt_acr_io_write_file` (op=2) or `rt_acr_io_append_file` (op=3).
// local
func xaAcrDioMkWriteRoutine(rname any, op any) any {
	return alQuasiquote(alList(alSym("routine"), alUnquote(rname), alList(alList(alSym("path"), alSym("val")), alList(alSym("content"), alSym("val"))), alSym("->"), alList(alSym("val")), alList(alSym("call-void"), "rt_w1s_chk_cap", 4), alList(alSym("if"), alList(alSym("!="), alList(alSym("and"), alList(alSym("val->i64"), alSym("path")), 7), 2), alList(alSym("progn"), alList(alSym("call-void"), "rt_err_not_str"), alList(alSym("ret"), alList(nil)))), alList(alSym("if"), alList(alSym("!="), alList(alSym("and"), alList(alSym("val->i64"), alSym("content")), 7), 2), alList(alSym("progn"), alList(alSym("call-void"), "rt_err_not_str"), alList(alSym("ret"), alList(nil)))), alList(alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")), alList(alSym("let*"), alList(alList(alSym("act"), alSym("i64"), alList(alSym("call"), "rt_acr_current_actor")), alList(alSym("po"), alSym("i64"), alList(alSym("-"), alList(alSym("val->i64"), alSym("path")), 2)), alList(alSym("plen"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("po")), 8)), alList(alSym("co"), alSym("i64"), alList(alSym("-"), alList(alSym("val->i64"), alSym("content")), 2)), alList(alSym("clen"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("co")), 8)), alList(alSym("sb"), alSym("i64"), alList(alSym("tc-load"), alSym("sandbox"))), alList(alSym("pstack"), alSym("i64"), alList(alSym("ptr->i64"), alList(alSym("alloca"), 4096))), alList(alSym("dstack"), alSym("i64"), alList(alSym("ptr->i64"), alList(alSym("alloca"), 4096))), alList(alSym("job"), alSym("i64"), alList(alSym("ptr->i64"), alList(alSym("alloca"), 128)))), alList(alSym("let-mv"), alList(alList(alSym("pbuf"), alSym("i64")), alList(alSym("pcap"), alSym("i64"))), alList(alSym("call"), "rt_acr_dio_detach_cstr", alList(alSym("+"), alSym("po"), 16), alSym("plen"), alSym("pstack")), alList(alSym("if"), alList(alSym("=="), alSym("pbuf"), 0), alList(alSym("progn"), alList(alSym("call-void"), "rt_w1s_io_err"), alList(alSym("ret"), alList(nil)))), alList(alSym("let-mv"), alList(alList(alSym("dbuf"), alSym("i64")), alList(alSym("dcap"), alSym("i64"))), alList(alSym("call"), "rt_acr_dio_detach_bytes", alList(alSym("+"), alSym("co"), 16), alSym("clen"), alSym("dstack")), alList(alSym("if"), alList(alSym("=="), alSym("dbuf"), 0), alList(alSym("progn"), alList(alSym("call-void"), "rt_acr_dio_free_buf", alSym("pbuf"), alSym("pcap")), alList(alSym("call-void"), "rt_w1s_io_err"), alList(alSym("ret"), alList(nil)))), alUnquoteSplice(xaAcrDioJobInit(
		alQuasiquote(alList(alList(16, alUnquote(op)), alList(24, alSym("pbuf")), alList(32, alSym("dbuf")), alList(40, alSym("clen")), alList(48, alSym("sb")), alList(56, 0), alList(64, 0), alList(88, 0))),
		nil,
	)), alList(alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")), alList(alSym("if"), alList(alSym("=="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("job")), 88), 7), alList(alSym("call-void"), "rt_acr_dio_finish_write_handoff", alSym("act"), alSym("job"), alSym("pbuf"), alSym("dbuf"), alSym("clen"), 420)), alList(alSym("call-void"), "rt_acr_dio_free_buf", alSym("dbuf"), alSym("dcap")), alList(alSym("call-void"), "rt_acr_dio_free_buf", alSym("pbuf"), alSym("pcap")), alList(alSym("if"), alList(alSym("!="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("job")), 88), 0), alList(alSym("progn"), alList(alSym("call-void"), "rt_w1s_io_err"), alList(alSym("ret"), alList(nil)))), alList(alSym("ret"), alList(alSym("true"))))))))
}

// Emit the shared slow-lane handoff and the write/append wrappers.
// local
func xaAcrDioAbiWrite() any {
	return []any{
		alQuasiquote(alList(alSym("routine"), "rt_acr_dio_finish_write_handoff", alList(alList(alSym("act"), alSym("i64")), alList(alSym("job"), alSym("i64")), alList(alSym("pbuf"), alSym("i64")), alList(alSym("dbuf"), alSym("i64")), alList(alSym("dlen"), alSym("i64")), alList(alSym("mflags"), alSym("i64"))), alSym("->"), nil, alList(alSym("attrs"), alSym("noguard")), alList(alSym("let"), alList(alList(alSym("sfd"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("job")), 56)), alList(alSym("soff"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("job")), 64)), alList(alSym("oflags"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("job")), 104))), alList(alSym("while"), alList(alSym("=="), 1, 1), alList(alSym("if"), alList(alSym("!="), alList(alSym("call"), "rt_acr_dio_cancelled", alSym("job")), 0), alList(alSym("progn"), alList(alSym("if"), alList(alSym(">="), alSym("sfd"), 0), alList(alSym("sys-void"), alSym("close"), alSym("sfd"))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("job")), 88, 1), alList(alSym("ret")))), alUnquoteSplice(xaAcrDioJobInit(
			[]any{
				[]any{16, 22},
				[]any{24, alSym("sfd")},
				[]any{32, []any{alSym("+"), alSym("dbuf"), alSym("soff")}},
				[]any{40, []any{alSym("-"), alSym("dlen"), alSym("soff")}},
				[]any{48, alSym("mflags")},
				[]any{56, -1},
				[]any{64, 0},
				[]any{88, 0},
				[]any{96, alSym("pbuf")},
				[]any{104, alSym("oflags")},
			},
			nil,
		)), alList(alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")), alList(alSym("let"), alList(alList(alSym("err"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("job")), 88))), alList(alSym("if"), alList(alSym("!="), alSym("err"), 8), alList(alSym("ret"))), alList(alSym("set!"), alSym("sfd"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("job")), 56)), alList(alSym("set!"), alSym("soff"), alList(alSym("+"), alSym("soff"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("job")), 64)))))))),
		xaAcrDioMkWriteRoutine("rt_acr_io_write_file", 2),
		xaAcrDioMkWriteRoutine("rt_acr_io_append_file", 3),
	}
}

// Emit the bytes-write-file wrapper, which preserves the requested file mode.
// local
func xaAcrDioAbiBytesWrite() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_io_bytes_write_file",
			[]any{
				[]any{alSym("data_v"), alSym("val")},
				[]any{alSym("path"), alSym("val")},
				[]any{alSym("mode"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_sb_chk_cap", 4},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
					[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("path")}},
					[]any{alSym("wd"), alSym("i64"), []any{alSym("val->i64"), alSym("data_v")}},
					[]any{alSym("wm"), alSym("i64"), []any{alSym("val->i64"), alSym("mode")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wp"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wd"), 7}, 2},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wm"), 7}, 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("po"), alSym("i64"), []any{alSym("-"), alSym("wp"), 2}},
						[]any{
							alSym("plen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("po")}, 8},
						},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("plen")},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("po"), 16}},
										alSym("i"),
									},
								},
								0,
							},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_nul"}, []any{alSym("ret"), []any{nil}}},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}},
							[]any{alSym("do_"), alSym("i64"), []any{alSym("-"), alSym("wd"), 2}},
							[]any{
								alSym("dlen"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("do_")}, 8},
							},
							[]any{alSym("m"), alSym("i64"), []any{alSym("and"), []any{alSym("sar"), alSym("wm"), 3}, 4095}},
							[]any{alSym("pstack"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
							[]any{alSym("dstack"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
							[]any{alSym("job"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
						},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("pbuf"), alSym("i64")}, []any{alSym("pcap"), alSym("i64")}},
							[]any{
								alSym("call"),
								"rt_acr_dio_detach_cstr",
								[]any{alSym("+"), alSym("po"), 16},
								alSym("plen"),
								alSym("pstack"),
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("pbuf"), 0},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_io"}, []any{alSym("ret"), []any{nil}}},
							},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("dbuf"), alSym("i64")}, []any{alSym("dcap"), alSym("i64")}},
								[]any{
									alSym("call"),
									"rt_acr_dio_detach_bytes",
									[]any{alSym("+"), alSym("do_"), 16},
									alSym("dlen"),
									alSym("dstack"),
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("dbuf"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("pbuf"), alSym("pcap")},
										[]any{alSym("call-void"), "rt_err_io"},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 16, 4},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 24, alSym("pbuf")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32, alSym("dbuf")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40, alSym("dlen")},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("job")},
									48,
									[]any{alSym("or"), alSym("m"), []any{alSym("shl"), alSym("sb"), 16}},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 56, 0},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 64, 0},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 88, 0},
								[]any{alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 88},
										7,
									},
									[]any{
										alSym("call-void"),
										"rt_acr_dio_finish_write_handoff",
										alSym("act"),
										alSym("job"),
										alSym("pbuf"),
										alSym("dbuf"),
										alSym("dlen"),
										[]any{alSym("or"), alSym("m"), 65536},
									},
								},
								[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("dbuf"), alSym("dcap")},
								[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("pbuf"), alSym("pcap")},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 88},
										0,
									},
									[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_io"}, []any{alSym("ret"), []any{nil}}},
								},
								[]any{alSym("ret"), []any{alSym("true")}},
							},
						},
					},
				},
			},
		},
	}
}

// Build `rt_acr_io_sys_stat` (op=5) or `rt_acr_io_sys_lstat` (op=10).
// local
func xaAcrDioMkStatRoutine(rname any, op any) any {
	return alQuasiquote(alList(alSym("routine"), alUnquote(rname), alList(alList(alSym("path"), alSym("val"))), alSym("->"), alList(alSym("val")), alList(alSym("call-void"), "rt_w1s_chk_cap", 2), alList(alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")), alList(alSym("let*"), alList(alList(alSym("act"), alSym("i64"), alList(alSym("call"), "rt_acr_current_actor")), alList(alSym("po"), alSym("i64"), alList(alSym("-"), alList(alSym("val->i64"), alSym("path")), 2)), alList(alSym("plen"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("po")), 8)), alList(alSym("pstack"), alSym("i64"), alList(alSym("ptr->i64"), alList(alSym("alloca"), 4096))), alList(alSym("job"), alSym("i64"), alList(alSym("ptr->i64"), alList(alSym("alloca"), 128)))), alList(alSym("let-mv"), alList(alList(alSym("pbuf"), alSym("i64")), alList(alSym("pcap"), alSym("i64"))), alList(alSym("call"), "rt_acr_dio_detach_cstr", alList(alSym("+"), alSym("po"), 16), alSym("plen"), alSym("pstack")), alList(alSym("if"), alList(alSym("=="), alSym("pbuf"), 0), alList(alSym("progn"), alList(alSym("call-void"), "rt_w1s_io_err"), alList(alSym("ret"), alList(nil)))), alUnquoteSplice(xaAcrDioJobInit(
		alQuasiquote(alList(alList(16, alUnquote(op)), alList(24, alSym("pbuf")), alList(32, 0), alList(40, 0), alList(48, 0))),
		nil,
	)), alList(alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")), alList(alSym("call-void"), "rt_acr_dio_free_buf", alSym("pbuf"), alSym("pcap")), alList(alSym("let"), alList(alList(alSym("rc"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("job")), 56))), alList(alSym("if"), alList(alSym("<"), alSym("rc"), 0), alList(alSym("if"), alList(alSym("or"), alList(alSym("=="), alSym("rc"), -2), alList(alSym("=="), alSym("rc"), -20), alList(alSym("=="), alSym("rc"), -36)), alList(alSym("ret"), alList(nil)), alList(alSym("progn"), alList(alSym("call-void"), "rt_w1s_io_err"), alList(alSym("ret"), alList(nil))))), alList(alSym("let*"), alList(alList(alSym("mode"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("job")), 64)), alList(alSym("fsize"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("job")), 72)), alList(alSym("mtime"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("job")), 80)), alList(alSym("dir_v"), alSym("val"), alList(alSym("if"), alList(alSym("=="), alList(alSym("and"), alSym("mode"), 61440), 16384), alList(alSym("true")), alList(nil))), alList(alSym("l1"), alSym("val"), alList(alSym("call"), "rt_b_cons", alSym("dir_v"), alList(nil))), alList(alSym("l2"), alSym("val"), alList(alSym("call"), "rt_b_cons", alList(alSym("fix-word"), alList(alSym("shl"), alSym("mode"), 3)), alSym("l1"))), alList(alSym("mt_v"), alSym("val"), alList(alSym("call"), "rt_i64_to_val", alSym("mtime"))), alList(alSym("l3"), alSym("val"), alList(alSym("call"), "rt_b_cons", alSym("mt_v"), alSym("l2"))), alList(alSym("sz_v"), alSym("val"), alList(alSym("call"), "rt_i64_to_val", alSym("fsize")))), alList(alSym("tailcall"), "rt_b_cons", alSym("sz_v"), alSym("l3"))))))))
}

// Build a 1-path bool-returning dirty-pool wrapper (`rt_acr_io_sys_mkdir`, `rt_acr_io_sys_unlink`).
// local
func xaAcrDioMkPathBoolRoutine(rname any, op any, resForm any) any {
	return alQuasiquote(alList(alSym("routine"), alUnquote(rname), alList(alList(alSym("path"), alSym("val"))), alSym("->"), alList(alSym("val")), alList(alSym("call-void"), "rt_w1s_chk_cap", 4), alList(alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")), alList(alSym("let*"), alList(alList(alSym("act"), alSym("i64"), alList(alSym("call"), "rt_acr_current_actor")), alList(alSym("po"), alSym("i64"), alList(alSym("-"), alList(alSym("val->i64"), alSym("path")), 2)), alList(alSym("plen"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("po")), 8)), alList(alSym("pstack"), alSym("i64"), alList(alSym("ptr->i64"), alList(alSym("alloca"), 4096))), alList(alSym("job"), alSym("i64"), alList(alSym("ptr->i64"), alList(alSym("alloca"), 128)))), alList(alSym("let-mv"), alList(alList(alSym("pbuf"), alSym("i64")), alList(alSym("pcap"), alSym("i64"))), alList(alSym("call"), "rt_acr_dio_detach_cstr", alList(alSym("+"), alSym("po"), 16), alSym("plen"), alSym("pstack")), alList(alSym("if"), alList(alSym("=="), alSym("pbuf"), 0), alList(alSym("ret"), alList(nil))), alUnquoteSplice(xaAcrDioJobInit(
		alQuasiquote(alList(alList(16, alUnquote(op)), alList(24, alSym("pbuf")), alList(32, 0), alList(40, 0), alList(48, 0))),
		nil,
	)), alList(alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")), alList(alSym("call-void"), "rt_acr_dio_free_buf", alSym("pbuf"), alSym("pcap")), alUnquote(resForm)))))
}

// Emit the stat, mkdir, rename, and unlink wrappers.
// local
func xaAcrDioAbiMetadata() any {
	return []any{
		xaAcrDioMkStatRoutine("rt_acr_io_sys_stat", 5),
		xaAcrDioMkPathBoolRoutine(
			"rt_acr_io_sys_mkdir",
			6,
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("rc"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 56},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("=="), alSym("rc"), -17}},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		),
		alQuasiquote(alList(alSym("routine"), "rt_acr_io_sys_rename", alList(alList(alSym("src"), alSym("val")), alList(alSym("dst"), alSym("val"))), alSym("->"), alList(alSym("val")), alList(alSym("call-void"), "rt_w1s_chk_cap", 4), alList(alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("src")), alList(alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("dst")), alList(alSym("let*"), alList(alList(alSym("act"), alSym("i64"), alList(alSym("call"), "rt_acr_current_actor")), alList(alSym("so"), alSym("i64"), alList(alSym("-"), alList(alSym("val->i64"), alSym("src")), 2)), alList(alSym("slen"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("so")), 8)), alList(alSym("do_"), alSym("i64"), alList(alSym("-"), alList(alSym("val->i64"), alSym("dst")), 2)), alList(alSym("dlen"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("do_")), 8)), alList(alSym("sstack"), alSym("i64"), alList(alSym("ptr->i64"), alList(alSym("alloca"), 4096))), alList(alSym("dstack"), alSym("i64"), alList(alSym("ptr->i64"), alList(alSym("alloca"), 4096))), alList(alSym("job"), alSym("i64"), alList(alSym("ptr->i64"), alList(alSym("alloca"), 128)))), alList(alSym("let-mv"), alList(alList(alSym("sbuf"), alSym("i64")), alList(alSym("scap"), alSym("i64"))), alList(alSym("call"), "rt_acr_dio_detach_cstr", alList(alSym("+"), alSym("so"), 16), alSym("slen"), alSym("sstack")), alList(alSym("if"), alList(alSym("=="), alSym("sbuf"), 0), alList(alSym("ret"), alList(nil))), alList(alSym("let-mv"), alList(alList(alSym("dbuf"), alSym("i64")), alList(alSym("dcap"), alSym("i64"))), alList(alSym("call"), "rt_acr_dio_detach_cstr", alList(alSym("+"), alSym("do_"), 16), alSym("dlen"), alSym("dstack")), alList(alSym("if"), alList(alSym("=="), alSym("dbuf"), 0), alList(alSym("progn"), alList(alSym("call-void"), "rt_acr_dio_free_buf", alSym("sbuf"), alSym("scap")), alList(alSym("ret"), alList(nil)))), alUnquoteSplice(xaAcrDioJobInit(
			[]any{
				[]any{16, 7},
				[]any{24, alSym("sbuf")},
				[]any{32, alSym("dbuf")},
				[]any{40, 0},
				[]any{48, 0},
			},
			nil,
		)), alList(alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")), alList(alSym("call-void"), "rt_acr_dio_free_buf", alSym("dbuf"), alSym("dcap")), alList(alSym("call-void"), "rt_acr_dio_free_buf", alSym("sbuf"), alSym("scap")), alList(alSym("ret"), alList(alSym("if"), alList(alSym("=="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("job")), 56), 0), alList(alSym("true")), alList(nil)))))))),
		xaAcrDioMkPathBoolRoutine(
			"rt_acr_io_sys_unlink",
			8,
			[]any{
				alSym("ret"),
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 56},
						0,
					},
					[]any{alSym("true")},
					[]any{nil},
				},
			},
		),
	}
}

// Emit the lstat, readlink, and getcwd wrappers.
// local
func xaAcrDioAbiPaths() any {
	return []any{
		xaAcrDioMkStatRoutine("rt_acr_io_sys_lstat", 10),
		alQuasiquote(alList(alSym("routine"), "rt_acr_io_sys_readlink", alList(alList(alSym("path"), alSym("val"))), alSym("->"), alList(alSym("val")), alList(alSym("call-void"), "rt_w1s_chk_cap", 2), alList(alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")), alList(alSym("let*"), alList(alList(alSym("act"), alSym("i64"), alList(alSym("call"), "rt_acr_current_actor")), alList(alSym("po"), alSym("i64"), alList(alSym("-"), alList(alSym("val->i64"), alSym("path")), 2)), alList(alSym("plen"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("po")), 8)), alList(alSym("pstack"), alSym("i64"), alList(alSym("ptr->i64"), alList(alSym("alloca"), 4096))), alList(alSym("ostack"), alSym("i64"), alList(alSym("ptr->i64"), alList(alSym("alloca"), 4096))), alList(alSym("job"), alSym("i64"), alList(alSym("ptr->i64"), alList(alSym("alloca"), 128)))), alList(alSym("let-mv"), alList(alList(alSym("pbuf"), alSym("i64")), alList(alSym("pcap"), alSym("i64"))), alList(alSym("call"), "rt_acr_dio_detach_cstr", alList(alSym("+"), alSym("po"), 16), alSym("plen"), alSym("pstack")), alList(alSym("if"), alList(alSym("=="), alSym("pbuf"), 0), alList(alSym("ret"), alList(nil))), alUnquoteSplice(xaAcrDioJobInit(
			[]any{
				[]any{16, 11},
				[]any{24, alSym("pbuf")},
				[]any{32, alSym("ostack")},
				[]any{40, 0},
				[]any{48, 0},
			},
			nil,
		)), alList(alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")), alList(alSym("call-void"), "rt_acr_dio_free_buf", alSym("pbuf"), alSym("pcap")), alList(alSym("let"), alList(alList(alSym("rc"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("job")), 56))), alList(alSym("if"), alList(alSym("or"), alList(alSym("<"), alSym("rc"), 0), alList(alSym(">="), alSym("rc"), 4096)), alList(alSym("ret"), alList(nil))), alList(alSym("ret"), alList(alSym("call"), "rt_w1s_str_from_buf", alSym("ostack"), alSym("rc")))))))),
		alQuasiquote(alList(alSym("routine"), "rt_acr_io_sys_getcwd", nil, alSym("->"), alList(alSym("val")), alList(alSym("call-void"), "rt_w1s_chk_cap", 2), alList(alSym("let*"), alList(alList(alSym("act"), alSym("i64"), alList(alSym("call"), "rt_acr_current_actor")), alList(alSym("ostack"), alSym("i64"), alList(alSym("ptr->i64"), alList(alSym("alloca"), 4096))), alList(alSym("job"), alSym("i64"), alList(alSym("ptr->i64"), alList(alSym("alloca"), 128)))), alUnquoteSplice(xaAcrDioJobInit(
			[]any{[]any{16, 12}, []any{24, alSym("ostack")}, []any{32, 0}, []any{40, 0}, []any{48, 0}},
			nil,
		)), alList(alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")), alList(alSym("let"), alList(alList(alSym("rc"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("job")), 56))), alList(alSym("if"), alList(alSym("or"), alList(alSym("<"), alSym("rc"), 2), alList(alSym("!="), alList(alSym("zext"), alSym("i64"), alList(alSym("load"), alSym("i8"), alList(alSym("i64->ptr"), alSym("ostack")), 0)), 47)), alList(alSym("progn"), alList(alSym("call-void"), "rt_w1s_io_err"), alList(alSym("ret"), alList(nil)))), alList(alSym("ret"), alList(alSym("call"), "rt_w1s_str_from_buf", alSym("ostack"), alList(alSym("-"), alSym("rc"), 1))))))),
	}
}

// Emit the readdir wrapper that unpacks names on the actor heap.
// local
func xaAcrDioAbiDirectory() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_io_sys_readdir",
			[]any{[]any{alSym("path"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 2},
			[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}},
					[]any{alSym("po"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}},
					[]any{
						alSym("plen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("po")}, 8},
					},
					[]any{alSym("pstack"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
					[]any{alSym("ostack"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
					[]any{alSym("job"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("pbuf"), alSym("i64")}, []any{alSym("pcap"), alSym("i64")}},
					[]any{
						alSym("call"),
						"rt_acr_dio_detach_cstr",
						[]any{alSym("+"), alSym("po"), 16},
						alSym("plen"),
						alSym("pstack"),
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("pbuf"), 0}, []any{alSym("ret"), []any{nil}}},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 16, 13},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 24, alSym("pbuf")},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32, alSym("ostack")},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40, 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48, 0},
					[]any{alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")},
					[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("pbuf"), alSym("pcap")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("err"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 88},
							},
							[]any{
								alSym("rbuf"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 56},
							},
							[]any{
								alSym("rused"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 64},
							},
							[]any{
								alSym("rcap"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 72},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("err"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("rbuf"), alSym("rcap")},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("acc"), alSym("val"), []any{nil}}, []any{alSym("off"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("off"), alSym("rused")},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("nlen"), alSym("i64"), 0},
										[]any{alSym("np"), alSym("i64"), []any{alSym("+"), alSym("rbuf"), alSym("off")}},
									},
									[]any{
										alSym("while"),
										[]any{
											alSym("!="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("np")}, alSym("nlen")},
											},
											0,
										},
										[]any{alSym("set!"), alSym("nlen"), []any{alSym("+"), alSym("nlen"), 1}},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("s"),
												alSym("val"),
												[]any{alSym("call"), "rt_w1s_str_from_buf", alSym("np"), alSym("nlen")},
											},
										},
										[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_b_cons", alSym("s"), alSym("acc")}},
									},
									[]any{
										alSym("set!"),
										alSym("off"),
										[]any{alSym("+"), []any{alSym("+"), alSym("off"), alSym("nlen")}, 1},
									},
								},
							},
							[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("rbuf"), alSym("rcap")},
							[]any{alSym("ret"), alSym("acc")},
						},
					},
				},
			},
		},
	}
}

// Emit stdin read-line and the shared result conversion for subprocess pipes.
// local
func xaAcrDioAbiReadLine() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_dio_finish_read_line",
			[]any{[]any{alSym("job"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("err"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 88},
					},
					[]any{
						alSym("buf"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 56},
					},
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 64},
					},
					[]any{
						alSym("cap"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 72},
					},
					[]any{
						alSym("got"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 80},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("err"), 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_dio_proc_handle"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("err"), 3},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_dio_rl_toolarge"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("err"), 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_sandbox_mem_err"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("err"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_io_err"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("got"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("buf"), alSym("cap")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym(">"), alSym("n"), 0},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
							[]any{
								alSym("used_sb"),
								alSym("i64"),
								[]any{
									alSym("-"),
									[]any{alSym("hp-get")},
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
										0,
									},
								},
							},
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
							[]any{
								alSym("or"),
								[]any{alSym("u>"), alSym("used_sb"), alSym("mlft")},
								[]any{
									alSym("u>"),
									[]any{alSym("+"), alSym("cap"), []any{alSym("and"), []any{alSym("+"), alSym("n"), 24}, -8}},
									[]any{alSym("-"), alSym("mlft"), alSym("used_sb")},
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("buf"), alSym("cap")},
								[]any{alSym("call-void"), "rt_sandbox_mem_err"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("s"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("n"), 0},
								[]any{alSym("data"), "acr_d_dio_empty"},
								[]any{alSym("call"), "rt_w1s_str_from_buf", alSym("buf"), alSym("n")},
							},
						},
					},
					[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("buf"), alSym("cap")},
					[]any{alSym("ret"), alSym("s")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_io_read_line",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 1},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_rl_stdin_poison"}},
						0,
					},
					0,
				},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_dio_rl_toolarge"}},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}},
					[]any{alSym("sb_rem"), alSym("i64"), []any{alSym("call"), "rt_acr_dio_sb_rem"}},
					[]any{alSym("job"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 16, 14},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 24, alSym("sb_rem")},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 56, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 64, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 72, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 80, 0},
				[]any{alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")},
				[]any{alSym("ret"), []any{alSym("call"), "rt_acr_dio_finish_read_line", alSym("job")}},
			},
		},
	}
}

// Emit the sys-exec wrapper that marshals input and reconstructs the result.
// local
func xaAcrDioAbiExec() any {
	return []any{[]any{
		alSym("routine"),
		"rt_acr_io_sys_exec",
		[]any{[]any{alSym("argv"), alSym("val")}, []any{alSym("stdin_str"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("call-void"), "rt_w1s_chk_cap", 16},
		[]any{
			alSym("if"),
			[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("stdin_str")}, 7}, 2},
			[]any{
				alSym("progn"),
				[]any{alSym("call-void"), "rt_err_not_str"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}},
				[]any{
					alSym("so"),
					alSym("i64"),
					[]any{alSym("-"), []any{alSym("val->i64"), alSym("stdin_str")}, 2},
				},
				[]any{
					alSym("sin_len"),
					alSym("i64"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 8},
				},
				[]any{alSym("sb_rem"), alSym("i64"), []any{alSym("call"), "rt_acr_dio_sb_rem"}},
				[]any{alSym("avstack"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
				[]any{alSym("instack"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
				[]any{alSym("job"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
			},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("av_buf"), alSym("i64")}, []any{alSym("av_cap"), alSym("i64")}},
				[]any{alSym("call"), "rt_acr_dio_detach_argv", alSym("argv"), alSym("avstack")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("av_buf"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_io_err"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("in_buf"), alSym("i64")}, []any{alSym("in_cap"), alSym("i64")}},
					[]any{
						alSym("call"),
						"rt_acr_dio_detach_bytes",
						[]any{alSym("+"), alSym("so"), 16},
						alSym("sin_len"),
						alSym("instack"),
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("in_buf"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("av_buf"), alSym("av_cap")},
							[]any{alSym("call-void"), "rt_w1s_io_err"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 16, 15},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 24, alSym("av_buf")},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32, alSym("in_buf")},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("job")},
						40,
						alSym("sin_len"),
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48, alSym("sb_rem")},
					[]any{alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")},
					[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("in_buf"), alSym("in_cap")},
					[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("av_buf"), alSym("av_cap")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("err"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 88},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("err"), 2},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w1s_fatal_sb_mem"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("err"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w1s_io_err"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("code"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 56},
								},
								[]any{
									alSym("out_buf"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 64},
								},
								[]any{
									alSym("out_used"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 72},
								},
								[]any{
									alSym("out_cap"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 80},
								},
								[]any{
									alSym("err_buf"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 96},
								},
								[]any{
									alSym("err_used"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 104},
								},
								[]any{
									alSym("err_cap"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 112},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("u>"), alSym("out_used"), 536870880},
									[]any{alSym("u>"), alSym("err_used"), 536870880},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("out_buf"), alSym("out_cap")},
									[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("err_buf"), alSym("err_cap")},
									[]any{alSym("call-void"), "rt_prim_oob"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
										[]any{
											alSym("need"),
											alSym("i64"),
											[]any{alSym("+"), []any{alSym("+"), alSym("out_used"), alSym("err_used")}, 256},
										},
										[]any{
											alSym("used_sb"),
											alSym("i64"),
											[]any{
												alSym("-"),
												[]any{alSym("hp-get")},
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
													0,
												},
											},
										},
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
										[]any{
											alSym("or"),
											[]any{alSym("u>"), alSym("used_sb"), alSym("mlft")},
											[]any{alSym("u>"), alSym("need"), []any{alSym("-"), alSym("mlft"), alSym("used_sb")}},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("out_buf"), alSym("out_cap")},
											[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("err_buf"), alSym("err_cap")},
											[]any{alSym("call-void"), "rt_w1s_fatal_sb_mem"},
											[]any{alSym("ret"), []any{nil}},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("out_s"),
										alSym("val"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("out_used"), 0},
											[]any{alSym("data"), "acr_d_dio_empty"},
											[]any{alSym("call"), "rt_w1s_str_from_buf", alSym("out_buf"), alSym("out_used")},
										},
									},
								},
								[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("out_buf"), alSym("out_cap")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("err_s"),
											alSym("val"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("err_used"), 0},
												[]any{alSym("data"), "acr_d_dio_empty"},
												[]any{alSym("call"), "rt_w1s_str_from_buf", alSym("err_buf"), alSym("err_used")},
											},
										},
									},
									[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("err_buf"), alSym("err_cap")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("l1"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("err_s"), []any{nil}}},
											[]any{alSym("l2"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("out_s"), alSym("l1")}},
										},
										[]any{
											alSym("tailcall"),
											"rt_b_cons",
											[]any{alSym("fix-word"), []any{alSym("shl"), alSym("code"), 3}},
											alSym("l2"),
										},
									},
								},
							},
						},
					},
				},
			},
		},
	}}
}

// Emit the proc-spawn and proc-write wrappers.
// local
func xaAcrDioAbiProcInput() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_io_proc_spawn",
			[]any{[]any{alSym("argv"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 16},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}},
					[]any{alSym("avstack"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
					[]any{alSym("job"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("av_buf"), alSym("i64")}, []any{alSym("av_cap"), alSym("i64")}},
					[]any{alSym("call"), "rt_acr_dio_detach_argv", alSym("argv"), alSym("avstack")},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("av_buf"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1s_io_err"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 16, 16},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 24, alSym("av_buf")},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32, 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40, 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48, 0},
					[]any{alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")},
					[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("av_buf"), alSym("av_cap")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("err"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 88},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("err"), 4},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_dio_proc_full"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("err"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w1s_io_err"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("fix-word"),
								[]any{
									alSym("shl"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 56},
									3,
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_io_proc_write",
			[]any{[]any{alSym("h"), alSym("val")}, []any{alSym("data"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 16},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("h")}},
					[]any{alSym("dw"), alSym("i64"), []any{alSym("val->i64"), alSym("data")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_dio_proc_handle"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("hw"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("hi"), 64},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_dio_proc_handle"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}},
							[]any{alSym("job"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("dw"), 7},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 16, 17},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 24, alSym("hi")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32, 0},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40, -1},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48, 0},
								[]any{alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("err"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 88},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("err"), 5},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_dio_proc_handle"}},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("err"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_w1s_io_err"},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{alSym("ret"), []any{alSym("true")}},
								},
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
								[]any{alSym("so"), alSym("i64"), []any{alSym("-"), alSym("dw"), 2}},
								[]any{
									alSym("slen"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 8},
								},
								[]any{alSym("dstack"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
							},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("dbuf"), alSym("i64")}, []any{alSym("dcap"), alSym("i64")}},
								[]any{
									alSym("call"),
									"rt_acr_dio_detach_bytes",
									[]any{alSym("+"), alSym("so"), 16},
									alSym("slen"),
									alSym("dstack"),
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("dbuf"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w1s_io_err"},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 16, 17},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 24, alSym("hi")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32, alSym("dbuf")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40, alSym("slen")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48, 0},
								[]any{alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")},
								[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("dbuf"), alSym("dcap")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("err"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 88},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("err"), 5},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_dio_proc_handle"}},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("err"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_w1s_io_err"},
											[]any{alSym("ret"), []any{nil}},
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
	}
}

// Emit the proc-read-line and proc-wait wrappers.
// local
func xaAcrDioAbiProcOutput() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_io_proc_read_line",
			[]any{[]any{alSym("h"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 16},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("h")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_dio_proc_handle"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("hw"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("hi"), 64},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_dio_proc_handle"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}},
							[]any{alSym("sb_rem"), alSym("i64"), []any{alSym("call"), "rt_acr_dio_sb_rem"}},
							[]any{alSym("job"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 16, 18},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 24, alSym("hi")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32, alSym("sb_rem")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 56, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 64, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 72, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 80, 0},
						[]any{alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")},
						[]any{alSym("ret"), []any{alSym("call"), "rt_acr_dio_finish_read_line", alSym("job")}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_io_proc_wait",
			[]any{[]any{alSym("h"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 16},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("h")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_dio_proc_handle"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("hi"), alSym("i64"), []any{alSym("sar"), alSym("hw"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("hi"), 64},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_dio_proc_handle"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}},
							[]any{alSym("job"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 16, 19},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 24, alSym("hi")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48, 0},
						[]any{alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("err"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 88},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("err"), 5},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_dio_proc_handle"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("err"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w1s_io_err"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("fix-word"),
									[]any{
										alSym("shl"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 56},
										3,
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

// Emit the SHM call wrapper that parks the actor only for a pending response.
// local
func xaAcrDioAbiShm() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_io_shm_ring_call",
			[]any{
				[]any{alSym("h"), alSym("val")},
				[]any{alSym("req"), alSym("val")},
				[]any{alSym("timeout_ms"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}},
					[]any{
						alSym("idx"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1s_shm_call_begin", alSym("h"), alSym("req"), alSym("timeout_ms")},
					},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("idx"), 0}, []any{alSym("ret"), []any{nil}}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("dl"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_w1s_shm_deadline",
								[]any{alSym("sar"), []any{alSym("val->i64"), alSym("timeout_ms")}, 3},
							},
						},
						[]any{
							alSym("wst"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1s_shm_call_wait", alSym("idx"), 256, -1},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("=="), alSym("wst"), 0}, []any{alSym(">="), alSym("dl"), 0}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("job"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}}},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 16, 20},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 24, alSym("idx")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32, alSym("dl")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40, 0},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48, 0},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 56, 0},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 88, 0},
							[]any{alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")},
							[]any{
								alSym("set!"),
								alSym("wst"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 56},
							},
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1s_shm_call_finish",
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("h")}, 3},
						alSym("idx"),
						alSym("wst"),
					},
				},
			},
		},
	}
}

// Emit the fd job submission helper and actor-side fast paths.
// local
func xaAcrDioAbiFd() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_dio_fd_job",
			[]any{
				[]any{alSym("act"), alSym("i64")},
				[]any{alSym("op"), alSym("i64")},
				[]any{alSym("arg0"), alSym("i64")},
				[]any{alSym("arg1"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("job"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}}},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 16, alSym("op")},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 24, alSym("arg0")},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32, alSym("arg1")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("op"), 23},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("call"), "rt_acr_dio_flock_identity", alSym("job"), alSym("arg0"), 1},
								0,
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 104, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48, 0},
					},
				},
				[]any{alSym("call-void"), "rt_acr_dio_submit_and_wait", alSym("act"), alSym("job")},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("op"), 23},
						[]any{
							alSym("=="),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 192},
							2,
						},
					},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_killed"}},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("fix-word"),
						[]any{
							alSym("shl"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 56},
							3,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_io_fd_flock",
			[]any{[]any{alSym("fd_v"), alSym("val")}, []any{alSym("op_v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("act"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122888}},
							0,
						},
					},
					[]any{alSym("opw"), alSym("i64"), []any{alSym("val->i64"), alSym("op_v")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("act"), 0},
						[]any{alSym("and"), []any{alSym("!="), alSym("opw"), 8}, []any{alSym("!="), alSym("opw"), 16}},
					},
					[]any{alSym("tailcall"), "rt_b_fd_flock", alSym("fd_v"), alSym("op_v")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("nb"), alSym("i64"), []any{alSym("or"), alSym("opw"), 32}},
						[]any{
							alSym("probe"),
							alSym("val"),
							[]any{alSym("call"), "rt_b_fd_flock", alSym("fd_v"), []any{alSym("fix-word"), alSym("nb")}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("val->i64"), alSym("probe")}, []any{alSym("shl"), -11, 3}},
						[]any{alSym("ret"), alSym("probe")},
					},
					[]any{
						alSym("tailcall"),
						"rt_acr_dio_fd_job",
						alSym("act"),
						23,
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("fd_v")}, 3},
						[]any{alSym("sar"), alSym("nb"), 3},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_io_fd_fdatasync",
			[]any{[]any{alSym("fd_v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("impl"),
				[]any{alSym("apple"), []any{alSym("tailcall"), "rt_b_fd_fdatasync", alSym("fd_v")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("act"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122888}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("act"), 0},
							[]any{alSym("tailcall"), "rt_b_fd_fdatasync", alSym("fd_v")},
						},
						[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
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
									[]any{alSym("sar"), []any{alSym("val->i64"), alSym("fd_v")}, 3},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u>"), alSym("fd"), 2147483647},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
							},
							[]any{alSym("tailcall"), "rt_acr_dio_fd_job", alSym("act"), 24, alSym("fd"), 0},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_io_fd_fsync_dir",
			[]any{[]any{alSym("path"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("impl"),
				[]any{alSym("apple"), []any{alSym("tailcall"), "rt_b_fd_fsync_dir", alSym("path")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("act"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122888}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("act"), 0},
							[]any{alSym("tailcall"), "rt_b_fd_fsync_dir", alSym("path")},
						},
						[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
						[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}},
								[]any{alSym("scratch"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
							},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("cap"), alSym("i64")}},
								[]any{
									alSym("call"),
									"rt_acr_dio_detach_cstr",
									[]any{alSym("+"), alSym("obj"), 16},
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
									alSym("scratch"),
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("buf"), 0},
									[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -12, 3}}},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("res"),
											alSym("val"),
											[]any{alSym("call"), "rt_acr_dio_fd_job", alSym("act"), 25, alSym("buf"), 0},
										},
									},
									[]any{alSym("call-void"), "rt_acr_dio_free_buf", alSym("buf"), alSym("cap")},
									[]any{alSym("ret"), alSym("res")},
								},
							},
						},
					},
				},
			},
		},
	}
}

// Collect actor-side wrappers in declaration order for both runtime manifests.
// local
func xaAcrDioAbiRoutines() any {
	return xaAcrDioConcat(
		[]any{
			xaAcrDioAbiRead(),
			xaAcrDioAbiWrite(),
			xaAcrDioAbiBytesWrite(),
			xaAcrDioAbiMetadata(),
			xaAcrDioAbiPaths(),
			xaAcrDioAbiDirectory(),
			xaAcrDioAbiReadLine(),
			xaAcrDioAbiExec(),
			xaAcrDioAbiProcInput(),
			xaAcrDioAbiProcOutput(),
			xaAcrDioAbiShm(),
			xaAcrDioAbiFd(),
		},
	)
}

// Return the complete list of trusted Alien-S v2 forms for the ACR dirty I/O module.
func xaAcrDioForms() any {
	return xaAcrDioConcat([]any{xaAcrDioDataForms(), xaAcrDioPoolRoutines(), xaAcrDioAbiRoutines()})
}

// Return the exact signature allowlist matching every (routine ...) in xa-acr-dio-forms.
func xaAcrDioExpectedSigs() any {
	return []any{
		[]any{"rt_acr_dio_memcpy", []any{"i64", "i64", "i64"}, nil},
		[]any{"rt_acr_dio_detach_cstr", []any{"i64", "i64", "i64"}, []any{"i64", "i64"}},
		[]any{"rt_acr_dio_detach_bytes", []any{"i64", "i64", "i64"}, []any{"i64", "i64"}},
		[]any{"rt_acr_dio_free_buf", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_dio_read_stream", []any{"i64", "i64"}, []any{"i64", "i64", "i64", "i64"}},
		[]any{
			"rt_acr_dio_read_stream_slow",
			[]any{"i64", "i64", "i64"},
			[]any{"i64", "i64", "i64", "i64"},
		},
		[]any{"rt_acr_dio_stat_at", []any{"i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_dio_stat_fd", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_dio_stat_path", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_dio_sb_rem", nil, []any{"i64"}},
		[]any{"rt_acr_dio_detach_argv", []any{"val", "i64"}, []any{"i64", "i64"}},
		[]any{"rt_acr_dio_grow_buf", []any{"i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_dio_wait_fd", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_dio_rl_lookahead", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_dio_stdin_mode", nil, []any{"i64"}},
		[]any{"rt_acr_dio_stdin_read1", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_dio_rl_poison", []any{"i64"}, nil},
		[]any{"rt_acr_dio_fd_read_line", []any{"i64", "i64", "i64", "i64"}, nil},
		[]any{"rt_acr_dio_exec_readdir", []any{"i64", "i64", "i64"}, nil},
		[]any{
			"rt_acr_dio_exec_fail_job",
			[]any{"i64", "i64", "i64", "i64", "i64", "i64", "i64", "i64"},
			nil,
		},
		[]any{"rt_acr_dio_exec_sys_exec", []any{"i64"}, nil},
		[]any{"rt_acr_dio_publish_child", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_dio_cancelled", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_dio_unpublish_child", []any{"i64"}, nil},
		[]any{"rt_acr_dio_reap_child", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_dio_write_nonblock", []any{"i64", "i64", "i64"}, []any{"i64", "i64"}},
		[]any{"rt_acr_dio_write_all", []any{"i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_dio_cancel_proc", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_dio_exec_proc_spawn", []any{"i64"}, nil},
		[]any{"rt_acr_dio_exec_proc_write", []any{"i64"}, nil},
		[]any{"rt_acr_dio_exec_proc_read_line", []any{"i64"}, nil},
		[]any{"rt_acr_dio_exec_proc_wait", []any{"i64"}, nil},
		[]any{"rt_acr_dio_exec_write_slow", []any{"i64"}, nil},
		[]any{"rt_acr_dio_flock_identity", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_dio_flock_wait", []any{"i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_dio_sync_dir", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_dio_exec_fd", []any{"i64", "i64", "i64", "i64"}, nil},
		[]any{"rt_acr_dio_exec_job", []any{"i64"}, nil},
		[]any{"rt_acr_dio_op_is_fast", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_dio_spawn_worker", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_dio_maybe_grow", nil, nil},
		[]any{"rt_acr_dio_blocked_maybe_grow", nil, nil},
		[]any{"rt_acr_dio_fast_maybe_grow", nil, nil},
		[]any{"rt_acr_dio_job_blocking", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_dio_cancel_job", []any{"i64"}, nil},
		[]any{"rt_acr_dio_append_locked", []any{"i64", "i64", "i64"}, nil},
		[]any{"rt_acr_dio_unlink_locked", []any{"i64", "i64", "i64", "i64"}, nil},
		[]any{"rt_acr_dio_retry_head_locked", nil, []any{"i64", "i64", "i64"}},
		[]any{"rt_acr_dio_defer_flock", []any{"i64"}, []any{"i64"}},
		[]any{"rt_acr_dio_worker_loop", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_dio_worker_entry", []any{"i64"}, nil},
		[]any{"rt_acr_dio_fast_worker_entry", []any{"i64"}, nil},
		[]any{"rt_acr_dio_ensure", nil, nil},
		[]any{"rt_acr_dio_fast_ensure", nil, nil},
		[]any{"rt_acr_dio_enqueue", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_dio_submit_and_wait", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_io_read_file", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_dio_finish_write_handoff", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, nil},
		[]any{"rt_acr_io_write_file", []any{"val", "val"}, []any{"val"}},
		[]any{"rt_acr_io_append_file", []any{"val", "val"}, []any{"val"}},
		[]any{"rt_acr_io_bytes_write_file", []any{"val", "val", "val"}, []any{"val"}},
		[]any{"rt_acr_io_sys_stat", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_io_sys_mkdir", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_io_sys_rename", []any{"val", "val"}, []any{"val"}},
		[]any{"rt_acr_io_sys_unlink", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_io_sys_lstat", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_io_sys_readlink", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_io_sys_getcwd", nil, []any{"val"}},
		[]any{"rt_acr_io_sys_readdir", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_dio_finish_read_line", []any{"i64"}, []any{"val"}},
		[]any{"rt_acr_io_read_line", nil, []any{"val"}},
		[]any{"rt_acr_io_sys_exec", []any{"val", "val"}, []any{"val"}},
		[]any{"rt_acr_io_proc_spawn", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_io_proc_write", []any{"val", "val"}, []any{"val"}},
		[]any{"rt_acr_io_proc_read_line", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_io_proc_wait", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_io_shm_ring_call", []any{"val", "val", "val"}, []any{"val"}},
		[]any{"rt_acr_dio_fd_job", []any{"i64", "i64", "i64", "i64"}, []any{"val"}},
		[]any{"rt_acr_io_fd_flock", []any{"val", "val"}, []any{"val"}},
		[]any{"rt_acr_io_fd_fdatasync", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_io_fd_fsync_dir", []any{"val"}, []any{"val"}},
	}
}

// Insert each `(stem . arity)` dirty I/O builtin closure mapping into `m`.
// local
func xaAcrDioPutBclos(specs any, m any) any {
	if (specs == nil) {
		return m
	} else {
		sp := alHead(specs)
		s := alHead(sp)
		return xaAcrDioPutBclos(
			alTail(specs),
			xaSbPut(
				alCat("__acr_b_", s),
				[]any{alCat("rt_acr_io_", s), alCat("rt_acr_clo_io_", s), alTail(sp)},
				m,
			),
		)
	}
}

// Extend fn-lbl-map with first-class ACR dirty I/O builtin closure mappings.
func xaAcrDioBcloFnLbls(fnLblMap any) any {
	return xaAcrDioPutBclos(xaAcrDioBcloSpecs(), fnLblMap)
}

