// [Alien pure view (go) | 32 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Stage-0 tail-recursive reverse-prepend helper used to flatten Wave 2 Parallel routine lists.
func xaAirRtW2pRevPrepend(rxs any, acc any) any {
	if (rxs == nil) {
		return acc
	} else {
		return xaAirRtW2pRevPrepend(alTail(rxs), alCons(alHead(rxs), acc))
	}
}

// Stage-0 tail-recursive list append preserving element order without stack growth.
func xaAirRtW2pAppend(xs any, ys any) any {
	return xaAirRtW2pRevPrepend(reverse(xs), ys)
}

// Tail-recursively folds a list of routine groups into a single reversed accumulator.
func xaAirRtW2pConcatRev(groups any, acc any) any {
	if (groups == nil) {
		return acc
	} else {
		return xaAirRtW2pConcatRev(alTail(groups), xaAirRtW2pRevPrepend(alHead(groups), acc))
	}
}

// Flattens Wave 2 Parallel routine-group lists in declaration order.
func xaAirRtW2pConcat(groups any) any {
	return reverse(xaAirRtW2pConcatRev(groups, nil))
}

// Builds the 256-byte ASCII lowercase map rt_intern_buf_ptr folds 1..4-byte names through (A-Z -> a-z, every
// other byte unchanged, matching rt_w2p_copy_lower) in reverse countdown order.
func xaAirRtW2pLc256Rev(i any, acc any) any {
	if (i < 0) {
		return acc
	} else {
		return xaAirRtW2pLc256Rev(
			(i - 1),
			alCons(func() any { if ((i < 65) || (i > 90)) { return i }; return (i + 32) }(), acc),
		)
	}
}

// Appends 8 little-endian mask bytes for one entry of rt_d_w2p_mask8 (low k bytes 255, high 8-k bytes 0).
func xaAirRtW2pMask8EntryRev(k any, b any, acc any) any {
	if (b < 0) {
		return acc
	} else {
		return xaAirRtW2pMask8EntryRev(
			k,
			(b - 1),
			alCons(func() any { if (b < k) { return 255 }; return 0 }(), acc),
		)
	}
}

// Builds the 64-byte little-endian u64 mask table rt_d_w2p_mask8[0..7] = (1 << (8*k)) - 1 for branchless 1..7B loads.
func xaAirRtW2pMask8Rev(k any, acc any) any {
	if (k < 0) {
		return acc
	} else {
		return xaAirRtW2pMask8Rev((k - 1), xaAirRtW2pMask8EntryRev(k, 7, acc))
	}
}

// Public export returning Wave 2 Parallel static (data ...) forms: actor/future/network errors,
// monitor/result symbols, ALNODE02 handshake tags, /proc or /sys paths, and the symbol-interning lowercase/mask maps.
func xaAirRtW2pData() any {
	return alCons([]any{alSym("data"), "rt_d_w2p_lc256", "raw", xaAirRtW2pLc256Rev(255, nil)}, alCons([]any{alSym("data"), "rt_d_w2p_mask8", "raw", xaAirRtW2pMask8Rev(7, nil)}, []any{
		[]any{alSym("data"), "rt_d_w2p_msg_not_pid", "string", "Expected pid\n"},
		[]any{
			alSym("data"),
			"rt_d_w2p_msg_pid_rng",
			"string",
			"make-pid expects node and local ids in 0..4294967295\n",
		},
		[]any{alSym("data"), "rt_d_w2p_msg_not_fut", "string", "Expected future\n"},
		[]any{alSym("data"), "rt_d_w2p_msg_msg_err", "string", "Message encoding/decoding error"},
		[]any{alSym("data"), "rt_d_w2p_msg_unser", "string", "Unserializable message value\n"},
		[]any{alSym("data"), "rt_d_w2p_msg_clone_err", "string", "Thread spawn/pool error"},
		[]any{
			alSym("data"),
			"rt_d_w2p_msg_jit_spawn",
			"string",
			"spawn is not allowed inside xa-jit-call",
		},
		[]any{alSym("data"), "rt_d_w2p_spawn_list", "string", "spawn: expected proper list, got "},
		[]any{alSym("data"), "rt_d_w2p_msg_net_err", "string", "Actor network error"},
		[]any{
			alSym("data"),
			"rt_d_w2p_msg_sb_fut",
			"string",
			"Cannot force pending future inside sandbox",
		},
		[]any{
			alSym("data"),
			"rt_d_w2p_msg_cookie",
			"string",
			"node-listen/node-connect require env ALIEN_NODE_COOKIE (shared secret, 16..256 bytes)\n",
		},
		[]any{
			alSym("data"),
			"rt_d_w2p_msg_bind",
			"string",
			"ALIEN_NODE_BIND must be a dotted-quad IPv4 address (node-listen binds 127.0.0.1 by default)\n",
		},
		[]any{
			alSym("data"),
			"rt_d_w2p_msg_nc_cap",
			"string",
			"node-connect: listener closed or refused the connection (listener at capacity, or not an Alien node); retry later\n",
		},
		[]any{
			alSym("data"),
			"rt_d_w2p_msg_nc_to",
			"string",
			"node-connect: timed out waiting for the listener's handshake greeting (not an Alien node, or listener overloaded)\n",
		},
		[]any{
			alSym("data"),
			"rt_d_w2p_msg_nc_sh",
			"string",
			"node-connect: truncated handshake greeting (listener closed the connection or timed out mid-greeting; not an Alien node?)\n",
		},
		[]any{
			alSym("data"),
			"rt_d_w2p_msg_nc_rst",
			"string",
			"node-connect: network error while reading the listener's handshake greeting (connection reset)\n",
		},
		[]any{
			alSym("data"),
			"rt_d_w2p_msg_auth",
			"string",
			"node-connect: peer failed ALIEN_NODE_COOKIE authentication (wrong cookie, not an Alien node, or handshake timeout)\n",
		},
		[]any{
			alSym("data"),
			"rt_d_w2p_msg_id0",
			"string",
			"node-listen/node-connect: node ids 0 (the local alias of pids minted before node-listen) and 4294967295 (unroutable remote pids) are reserved; use 1..4294967294\n",
		},
		[]any{
			alSym("data"),
			"rt_d_w2p_msg_xfer_big",
			"string",
			"Task value too large to transfer between threads (over 512 MiB)\n",
		},
		[]any{
			alSym("data"),
			"rt_d_w2p_msg_xfer_cell",
			"string",
			"Task value holds a mutable cell and cannot be transferred between threads\n",
		},
		[]any{
			alSym("data"),
			"rt_d_w2p_msg_xfer_bad",
			"string",
			"Task value has a corrupt object header\n",
		},
		[]any{
			alSym("data"),
			"rt_d_w2p_msg_intern_heap",
			"string",
			"rt_intern_buf: on-heap buffer > 512 bytes",
		},
		[]any{alSym("data"), "rt_d_w2p_sym_ok", "string", "ok"},
		[]any{alSym("data"), "rt_d_w2p_sym_err", "string", "err"},
		[]any{alSym("data"), "rt_d_w2p_sym_down", "string", "down"},
		[]any{alSym("data"), "rt_d_w2p_sym_normal", "string", "normal"},
		[]any{alSym("data"), "rt_d_w2p_sym_error", "string", "error"},
		[]any{alSym("data"), "rt_d_w2p_sym_noproc", "string", "noproc"},
		[]any{alSym("data"), "rt_d_w2p_nsec_magic", "raw", []any{65, 76, 78, 79, 68, 69, 48, 50}},
		[]any{alSym("data"), "rt_d_w2p_nsec_lbl_c", "raw", []any{65, 76, 78, 79, 68, 69, 45, 67}},
		[]any{alSym("data"), "rt_d_w2p_nsec_lbl_s", "raw", []any{65, 76, 78, 79, 68, 69, 45, 83}},
		[]any{alSym("data"), "rt_d_w2p_env_cookie", "raw", "ALIEN_NODE_COOKIE="},
		[]any{alSym("data"), "rt_d_w2p_env_bind", "raw", "ALIEN_NODE_BIND="},
		[]any{alSym("data"), "rt_d_w2p_thread_status", "raw", "/proc/thread-self/status"},
		[]any{alSym("data"), "rt_d_w2p_cpu_online", "raw", "/sys/devices/system/cpu/online"},
		[]any{alSym("data"), "rt_d_w2p_proc_task", "raw", "/proc/self/task/"},
		[]any{alSym("data"), "rt_d_w2p_localhost", "raw", "localhost"},
	}))
}

// Returns Wave 2 Parallel TTAS spinlocks, permanent allocator, multicore symbol interning,
// per-thread TC/dead-thread reaping, shared-bin lifecycle, and cross-heap wire codec routines.
func xaAirRtW2pLockCodecRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_spin_lock",
			[]any{[]any{alSym("lock_ptr"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("lp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("lock_ptr")}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("xchg"), alSym("i64"), alSym("lp"), 0, 1}, 0},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("while"),
						[]any{alSym("!="), []any{alSym("load-acq"), alSym("i64"), alSym("lp"), 0}, 0},
						[]any{alSym("spin-hint")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("xchg"), alSym("i64"), alSym("lp"), 0, 1}, 0},
						[]any{alSym("ret")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_spin_unlock",
			[]any{[]any{alSym("lock_ptr"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lock_ptr")}, 0, 0},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_tc_lock_set",
			[]any{[]any{alSym("bit"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("lp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 432}},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("lp"),
					0,
					[]any{alSym("or"), []any{alSym("load"), alSym("i64"), alSym("lp"), 0}, alSym("bit")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_tc_lock_clr",
			[]any{[]any{alSym("bit"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("lp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 432}},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("lp"),
					0,
					[]any{
						alSym("and"),
						[]any{alSym("load"), alSym("i64"), alSym("lp"), 0},
						[]any{alSym("xor"), -1, alSym("bit")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_perm_alloc_try",
			[]any{[]any{alSym("nbytes"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("u>"), alSym("nbytes"), 536870912}, []any{alSym("ret"), 0}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("sz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("nbytes"), 0},
							8,
							[]any{alSym("and"), []any{alSym("+"), alSym("nbytes"), 7}, -8},
						},
					},
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{
						alSym("sb"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 320}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("and"), []any{alSym("!="), alSym("sb"), 2}, []any{alSym("u<="), alSym("sz"), 4096}},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("tp"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69936}},
									0,
								},
							},
							[]any{
								alSym("te"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69944}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u<="), alSym("tp"), alSym("te")},
								[]any{alSym("u<="), alSym("sz"), []any{alSym("-"), alSym("te"), alSym("tp")}},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69936}},
									0,
									[]any{alSym("+"), alSym("tp"), alSym("sz")},
								},
								[]any{alSym("ret"), alSym("tp")},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("laddr"), alSym("i64"), []any{alSym("sym-addr"), "rt_perm_lock"}},
								[]any{alSym("lp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("laddr")}},
								[]any{alSym("tlp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 432}}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("xchg"), alSym("i64"), alSym("lp"), 0, 1}, 0},
								[]any{alSym("call-void"), "rt_spin_lock", alSym("laddr")},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("tlp"),
								0,
								[]any{alSym("or"), []any{alSym("load"), alSym("i64"), alSym("tlp"), 0}, 1},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("pp_addr"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_ptr"}},
									},
									[]any{
										alSym("pe_addr"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_end"}},
									},
									[]any{alSym("p"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp_addr"), 0}},
									[]any{alSym("pend"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pe_addr"), 0}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u>"), []any{alSym("+"), alSym("p"), 32768}, alSym("pend")},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("m"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 8388608, 3, 34, -1, 0}}},
										[]any{
											alSym("if"),
											[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i64"),
													alSym("tlp"),
													0,
													[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("tlp"), 0}, -2},
												},
												[]any{alSym("store-rel"), alSym("i64"), alSym("lp"), 0, 0},
												[]any{alSym("ret"), 0},
											},
										},
										[]any{
											alSym("impl"),
											[]any{
												alSym("static"),
												[]any{alSym("set!"), alSym("p"), alSym("m")},
												[]any{alSym("set!"), alSym("pend"), []any{alSym("+"), alSym("m"), 8388608}},
												[]any{alSym("store"), alSym("i64"), alSym("pe_addr"), 0, alSym("pend")},
											},
											[]any{
												alSym("portable"),
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("hp_addr"),
															alSym("ptr"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_chunk_head"}},
														},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("m")},
														0,
														[]any{alSym("load"), alSym("i64"), alSym("hp_addr"), 0},
													},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 8, 8388608},
													[]any{alSym("store"), alSym("i64"), alSym("hp_addr"), 0, alSym("m")},
												},
												[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("m"), 16}},
												[]any{alSym("set!"), alSym("pend"), []any{alSym("+"), alSym("m"), 8388608}},
												[]any{alSym("store"), alSym("i64"), alSym("pe_addr"), 0, alSym("pend")},
											},
										},
									},
								},
								[]any{alSym("store"), alSym("i64"), alSym("pp_addr"), 0, []any{alSym("+"), alSym("p"), 32768}},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("tlp"),
									0,
									[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("tlp"), 0}, -2},
								},
								[]any{alSym("store-rel"), alSym("i64"), alSym("lp"), 0, 0},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69936}},
									0,
									[]any{alSym("+"), alSym("p"), alSym("sz")},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69944}},
									0,
									[]any{alSym("+"), alSym("p"), 32768},
								},
								[]any{alSym("ret"), alSym("p")},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sb"), 2},
					[]any{
						alSym("let*"),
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
							[]any{
								alSym("used"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("u>"), alSym("cur_hp"), alSym("sbhp")},
									[]any{alSym("-"), alSym("cur_hp"), alSym("sbhp")},
									0,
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
								[]any{alSym("u>"), alSym("used"), alSym("mlft")},
								[]any{alSym("u>"), alSym("sz"), []any{alSym("-"), alSym("mlft"), alSym("used")}},
							},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_sandbox_mem_err"}, []any{alSym("ret"), 0}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("nrem"),
									alSym("i64"),
									[]any{alSym("-"), []any{alSym("-"), alSym("mlft"), alSym("used")}, alSym("sz")},
								},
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
								[]any{
									alSym("avail"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("u>="), alSym("orig_hl"), alSym("cur_hp")},
										[]any{alSym("-"), alSym("orig_hl"), alSym("cur_hp")},
										0,
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
								0,
								alSym("nrem"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
								0,
								alSym("cur_hp"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 416}},
								0,
								alSym("cur_hp"),
							},
							[]any{
								alSym("hl-set"),
								[]any{
									alSym("if"),
									[]any{alSym("u<"), alSym("nrem"), alSym("avail")},
									[]any{alSym("+"), alSym("cur_hp"), alSym("nrem")},
									alSym("orig_hl"),
								},
							},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("laddr"), alSym("i64"), []any{alSym("sym-addr"), "rt_perm_lock"}},
						[]any{alSym("lp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("laddr")}},
						[]any{alSym("tlp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 432}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("xchg"), alSym("i64"), alSym("lp"), 0, 1}, 0},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("laddr")},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("tlp"),
						0,
						[]any{alSym("or"), []any{alSym("load"), alSym("i64"), alSym("tlp"), 0}, 1},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("pp_addr"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_ptr"}},
							},
							[]any{
								alSym("pe_addr"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_end"}},
							},
							[]any{alSym("p"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp_addr"), 0}},
							[]any{alSym("pend"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pe_addr"), 0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), []any{alSym("+"), alSym("p"), alSym("sz")}, alSym("pend")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("need"), alSym("i64"), []any{alSym("+"), alSym("sz"), 16}},
									[]any{
										alSym("chunk"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("u<"), alSym("need"), 8388608},
											8388608,
											[]any{alSym("and"), []any{alSym("+"), alSym("need"), 4095}, -4096},
										},
									},
									[]any{
										alSym("m"),
										alSym("i64"),
										[]any{alSym("sys"), alSym("mmap"), 0, alSym("chunk"), 3, 34, -1, 0},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("tlp"),
											0,
											[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("tlp"), 0}, -2},
										},
										[]any{alSym("store-rel"), alSym("i64"), alSym("lp"), 0, 0},
										[]any{alSym("ret"), 0},
									},
								},
								[]any{
									alSym("impl"),
									[]any{
										alSym("static"),
										[]any{alSym("set!"), alSym("p"), alSym("m")},
										[]any{alSym("set!"), alSym("pend"), []any{alSym("+"), alSym("m"), alSym("chunk")}},
										[]any{alSym("store"), alSym("i64"), alSym("pe_addr"), 0, alSym("pend")},
									},
									[]any{
										alSym("portable"),
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("hp_addr"),
													alSym("ptr"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_chunk_head"}},
												},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("m")},
												0,
												[]any{alSym("load"), alSym("i64"), alSym("hp_addr"), 0},
											},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 8, alSym("chunk")},
											[]any{alSym("store"), alSym("i64"), alSym("hp_addr"), 0, alSym("m")},
										},
										[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("m"), 16}},
										[]any{alSym("set!"), alSym("pend"), []any{alSym("+"), alSym("m"), alSym("chunk")}},
										[]any{alSym("store"), alSym("i64"), alSym("pe_addr"), 0, alSym("pend")},
									},
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp_addr"),
							0,
							[]any{alSym("+"), alSym("p"), alSym("sz")},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("tlp"),
							0,
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("tlp"), 0}, -2},
						},
						[]any{alSym("store-rel"), alSym("i64"), alSym("lp"), 0, 0},
						[]any{alSym("ret"), alSym("p")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_perm_alloc",
			[]any{[]any{alSym("nbytes"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("nbytes"), 536870912},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), 0}},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_perm_alloc_try", alSym("nbytes")}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("p"), 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), 0}},
				},
				[]any{alSym("ret"), alSym("p")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_alloc_local_id",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("ap"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_next_local_id"}},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("cur"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("ap"), 0}},
							[]any{
								alSym("base"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("<"), alSym("cur"), 2}, 2, alSym("cur")},
							},
							[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("base"), 1}},
						},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
							[]any{alSym("cas"), alSym("i64"), alSym("ap"), 0, alSym("cur"), alSym("nxt")},
							[]any{alSym("if"), alSym("ok"), []any{alSym("ret"), alSym("base")}},
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_semi_sz",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("s"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_semi_size"}},
							0,
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("if"), []any{alSym("<="), alSym("s"), 0}, 33554432, alSym("s")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_sym_find_range",
			[]any{
				[]any{alSym("cur_in"), alSym("i64")},
				[]any{alSym("stop"), alSym("i64")},
				[]any{alSym("src_bytes"), alSym("i64")},
				[]any{alSym("slen"), alSym("i64")},
				[]any{alSym("h"), alSym("i64")},
				[]any{alSym("downcase_src"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("m80"), alSym("i64"), -9187201950435737472},
					[]any{alSym("c3f"), alSym("i64"), 4557430888798830399},
					[]any{alSym("c25"), alSym("i64"), 2676586395008836901},
					[]any{alSym("cur"), alSym("i64"), alSym("cur_in")},
				},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("cur"), 0},
						[]any{alSym("!="), alSym("cur"), alSym("stop")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
							alSym("h"),
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("nv"),
									alSym("val"),
									[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
								},
								[]any{alSym("no"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nv")}, 2}},
								[]any{
									alSym("nl"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("no")}, 8},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("nl"), alSym("slen")},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("sb"), alSym("i64"), []any{alSym("+"), alSym("no"), 16}},
										[]any{alSym("k"), alSym("i64"), 0},
										[]any{alSym("ok"), alSym("i64"), 1},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("slen")},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("q1"),
													alSym("i64"),
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("src_bytes"), alSym("k")}},
														0,
													},
												},
												[]any{
													alSym("q2"),
													alSym("i64"),
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sb"), alSym("k")}},
														0,
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("q1"), alSym("q2")},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("!="), alSym("downcase_src"), 0},
														[]any{alSym("=="), []any{alSym("and"), alSym("q1"), alSym("m80")}, 0},
													},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("up"),
																alSym("i64"),
																[]any{
																	alSym("and"),
																	[]any{
																		alSym("xor"),
																		[]any{alSym("+"), alSym("q1"), alSym("c3f")},
																		[]any{alSym("+"), alSym("q1"), alSym("c25")},
																	},
																	alSym("m80"),
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("!="),
																[]any{alSym("or"), alSym("q1"), []any{alSym("shr"), alSym("up"), 2}},
																alSym("q2"),
															},
															[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("downcase_src"), 0},
														[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
														[]any{alSym("break")},
													},
												},
											},
										},
										[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("ok"), 0},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("k"), alSym("slen")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("c1"),
														alSym("i64"),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("src_bytes")}, alSym("k")},
														},
													},
													[]any{
														alSym("c2"),
														alSym("i64"),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sb")}, alSym("k")},
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("c1"), alSym("c2")},
													[]any{
														alSym("if"),
														[]any{
															alSym("or"),
															[]any{alSym("=="), alSym("downcase_src"), 0},
															[]any{alSym("u>="), []any{alSym("-"), alSym("c1"), 65}, 26},
															[]any{alSym("!="), []any{alSym("+"), alSym("c1"), 32}, alSym("c2")},
														},
														[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
													},
												},
												[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("ok"), 0},
										[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 3}}},
									},
								},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
					},
				},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_sym_find_bucket",
			[]any{
				[]any{alSym("bkt"), alSym("i64")},
				[]any{alSym("src_bytes"), alSym("i64")},
				[]any{alSym("slen"), alSym("i64")},
				[]any{alSym("h"), alSym("i64")},
				[]any{alSym("downcase_src"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("bkts"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
							0,
						},
					},
					[]any{
						alSym("cur"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bkts"), []any{alSym("shl"), alSym("bkt"), 3}}},
							0,
						},
					},
				},
				[]any{
					alSym("tailcall"),
					"rt_w2p_sym_find_range",
					alSym("cur"),
					0,
					alSym("src_bytes"),
					alSym("slen"),
					alSym("h"),
					alSym("downcase_src"),
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_copy_lower",
			[]any{
				[]any{alSym("dst"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("slen"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("m80"), alSym("i64"), -9187201950435737472},
					[]any{alSym("c3f"), alSym("i64"), 4557430888798830399},
					[]any{alSym("c25"), alSym("i64"), 2676586395008836901},
					[]any{alSym("j"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<="), []any{alSym("+"), alSym("j"), 8}, alSym("slen")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("w"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("buf"), alSym("j")}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("w"), alSym("m80")}, 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("up"),
										alSym("i64"),
										[]any{
											alSym("and"),
											[]any{
												alSym("xor"),
												[]any{alSym("+"), alSym("w"), alSym("c3f")},
												[]any{alSym("+"), alSym("w"), alSym("c25")},
											},
											alSym("m80"),
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dst"), alSym("j")}},
									0,
									[]any{alSym("or"), alSym("w"), []any{alSym("shr"), alSym("up"), 2}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("e8"), alSym("i64"), []any{alSym("+"), alSym("j"), 8}},
									[]any{alSym("k"), alSym("i64"), alSym("j")},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("e8")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("c"),
												alSym("i64"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("k")},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("u<"), []any{alSym("-"), alSym("c"), 65}, 26},
											[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 32}},
										},
										[]any{
											alSym("store"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), alSym("dst")},
											alSym("k"),
											[]any{alSym("trunc"), alSym("i8"), alSym("c")},
										},
										[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
									},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 8}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("j"), alSym("slen")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("c"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("j")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), []any{alSym("-"), alSym("c"), 65}, 26},
							[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 32}},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), alSym("dst")},
							alSym("j"),
							[]any{alSym("trunc"), alSym("i8"), alSym("c")},
						},
						[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_perm_sym_str_ptr",
			[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("slen"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("stot"),
						alSym("i64"),
						[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("slen")}, 8}, -8},
					},
					[]any{alSym("sp"), alSym("i64"), []any{alSym("call"), "rt_perm_alloc", alSym("stot")}},
					[]any{alSym("spp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sp")}},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("sp"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("spp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("stot"), 8}, 16},
				},
				[]any{alSym("store"), alSym("i64"), alSym("spp"), 8, alSym("slen")},
				[]any{
					alSym("call-void"),
					"rt_w2p_copy_lower",
					[]any{alSym("+"), alSym("sp"), 16},
					alSym("buf"),
					alSym("slen"),
				},
				[]any{
					alSym("store"),
					alSym("i8"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sp"), 16}},
					alSym("slen"),
					[]any{alSym("trunc"), alSym("i8"), 0},
				},
				[]any{alSym("ret"), alSym("sp")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_perm_sym_str",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("slen"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("os3"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}}},
				[]any{
					alSym("tailcall"),
					"rt_w2p_perm_sym_str_ptr",
					[]any{alSym("+"), alSym("os3"), 16},
					alSym("slen"),
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_perm_alloc_sym",
			[]any{[]any{alSym("tot"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("u<="), alSym("tot"), 64},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
						[]any{
							alSym("sb"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 320}},
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("sb"), 2},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("tp"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69936}},
										0,
									},
								},
								[]any{
									alSym("te"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69944}},
										0,
									},
								},
								[]any{alSym("ap"), alSym("i64"), []any{alSym("and"), []any{alSym("+"), alSym("tp"), 63}, -64}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("u>="), alSym("ap"), alSym("tp")},
									[]any{alSym("u<="), []any{alSym("+"), alSym("ap"), 64}, alSym("te")},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69936}},
										0,
										[]any{alSym("+"), alSym("ap"), 64},
									},
									[]any{alSym("ret"), alSym("ap")},
								},
							},
						},
					},
				},
			},
			[]any{alSym("tailcall"), "rt_perm_alloc", alSym("tot")},
		},
		[]any{
			alSym("routine"),
			"rt_intern_buf_miss",
			[]any{
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("bkt"), alSym("i64")},
				[]any{alSym("h"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_multicore_active"}},
						0,
					},
					0,
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("bkts"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
								0,
							},
						},
						[]any{
							alSym("slot_a"),
							alSym("i64"),
							[]any{alSym("+"), alSym("bkts"), []any{alSym("shl"), alSym("bkt"), 3}},
						},
						[]any{
							alSym("head0"),
							alSym("i64"),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot_a")}, 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("head0"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("found"),
									alSym("val"),
									[]any{
										alSym("call"),
										"rt_w2p_sym_find_range",
										alSym("head0"),
										0,
										alSym("buf"),
										alSym("n"),
										alSym("h"),
										1,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("val->i64"), alSym("found")}, 7},
								[]any{alSym("ret"), alSym("found")},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("stot"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("n")}, 8}, -8},
							},
							[]any{
								alSym("np"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w2p_perm_alloc_sym", []any{alSym("+"), 32, alSym("stot")}},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("np"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("sp"), alSym("i64"), []any{alSym("+"), alSym("np"), 32}}},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("sp")},
								0,
								[]any{alSym("or"), []any{alSym("shl"), alSym("stot"), 8}, 16},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 8, alSym("n")},
							[]any{
								alSym("call-void"),
								"rt_w2p_copy_lower",
								[]any{alSym("+"), alSym("sp"), 16},
								alSym("buf"),
								alSym("n"),
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sp"), 16}},
								alSym("n"),
								[]any{alSym("trunc"), alSym("i8"), 0},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("np")}, 0, 8216},
							[]any{
								alSym("store"),
								alSym("val"),
								[]any{alSym("i64->ptr"), alSym("np")},
								8,
								[]any{alSym("i64->val"), []any{alSym("or"), alSym("sp"), 2}},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("np")}, 16, alSym("h")},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("head"), alSym("i64"), alSym("head0")},
									[]any{alSym("checked"), alSym("i64"), alSym("head0")},
								},
								[]any{
									alSym("while"),
									[]any{alSym("=="), 1, 1},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("head"), alSym("checked")},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("f2"),
													alSym("val"),
													[]any{
														alSym("call"),
														"rt_w2p_sym_find_range",
														alSym("head"),
														alSym("checked"),
														alSym("buf"),
														alSym("n"),
														alSym("h"),
														1,
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), []any{alSym("val->i64"), alSym("f2")}, 7},
												[]any{alSym("ret"), alSym("f2")},
											},
											[]any{alSym("set!"), alSym("checked"), alSym("head")},
										},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("np")}, 24, alSym("head")},
									[]any{
										alSym("let-mv"),
										[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
										[]any{
											alSym("cas"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("slot_a")},
											0,
											alSym("head"),
											alSym("np"),
										},
										[]any{
											alSym("if"),
											alSym("ok"),
											[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("np"), 3}}},
										},
										[]any{alSym("set!"), alSym("head"), alSym("old")},
									},
								},
							},
							[]any{alSym("ret"), []any{nil}},
						},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym(">"), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("stot"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("n")}, 8}, -8},
						},
						[]any{
							alSym("np"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w2p_perm_alloc_sym", []any{alSym("+"), 32, alSym("stot")}},
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("np"), 0}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("sp"), alSym("i64"), []any{alSym("+"), alSym("np"), 32}},
							[]any{alSym("spp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sp")}},
							[]any{alSym("npp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("np")}},
							[]any{
								alSym("bkts"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
									0,
								},
							},
							[]any{
								alSym("slot_a"),
								alSym("i64"),
								[]any{alSym("+"), alSym("bkts"), []any{alSym("shl"), alSym("bkt"), 3}},
							},
							[]any{
								alSym("head"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot_a")}, 0},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("spp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("stot"), 8}, 16},
						},
						[]any{alSym("store"), alSym("i64"), alSym("spp"), 8, alSym("n")},
						[]any{
							alSym("call-void"),
							"rt_w2p_copy_lower",
							[]any{alSym("+"), alSym("sp"), 16},
							alSym("buf"),
							alSym("n"),
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sp"), 16}},
							alSym("n"),
							[]any{alSym("trunc"), alSym("i8"), 0},
						},
						[]any{alSym("store"), alSym("i64"), alSym("npp"), 0, 8216},
						[]any{
							alSym("store"),
							alSym("val"),
							alSym("npp"),
							8,
							[]any{alSym("i64->val"), []any{alSym("or"), alSym("sp"), 2}},
						},
						[]any{alSym("store"), alSym("i64"), alSym("npp"), 16, alSym("h")},
						[]any{alSym("store"), alSym("i64"), alSym("npp"), 24, alSym("head")},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("slot_a")},
							0,
							alSym("np"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("np"), 3}}},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("nm"), alSym("val"), []any{alSym("data"), "rt_d_empty"}}},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("n"), 0},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("n"), 512},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("tmp_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 512}}}},
							[]any{alSym("call-void"), "rt_w2p_copy_lower", alSym("tmp_i"), alSym("buf"), alSym("n")},
							[]any{alSym("set!"), alSym("nm"), []any{alSym("call"), "rt_str_alloc", alSym("n")}},
							[]any{
								alSym("memcpy"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nm")}, 2}, 16},
								},
								[]any{alSym("i64->ptr"), alSym("tmp_i")},
								alSym("n"),
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
									[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
									[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
									[]any{alSym("oe"), alSym("i64"), []any{alSym("tc-load"), alSym("old-end")}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("ns"), 0},
											[]any{alSym("u>="), alSym("buf"), alSym("ns")},
											[]any{alSym("u<"), alSym("buf"), alSym("ne")},
										},
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("os"), 0},
											[]any{alSym("u>="), alSym("buf"), alSym("os")},
											[]any{alSym("u<"), alSym("buf"), alSym("oe")},
										},
									},
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_intern_heap"}},
								},
							},
							[]any{alSym("set!"), alSym("nm"), []any{alSym("call"), "rt_str_alloc", alSym("n")}},
							[]any{
								alSym("call-void"),
								"rt_w2p_copy_lower",
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nm")}, 2}, 16},
								alSym("buf"),
								alSym("n"),
							},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 32}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						[]any{
							alSym("slot_a"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
									0,
								},
								[]any{alSym("shl"), alSym("bkt"), 3},
							},
						},
						[]any{
							alSym("head"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot_a")}, 0},
						},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 8216},
					[]any{alSym("store"), alSym("val"), alSym("pp"), 8, alSym("nm")},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, alSym("h")},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 24, alSym("head")},
					[]any{
						alSym("call-void"),
						"rt_rem_slot",
						[]any{alSym("+"), alSym("p"), 8},
						[]any{alSym("val->i64"), alSym("nm")},
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("slot_a")},
						0,
						alSym("p"),
					},
					[]any{
						alSym("tc-store"),
						alSym("weak-sym-dirty"),
						[]any{alSym("or"), []any{alSym("tc-load"), alSym("weak-sym-dirty")}, 1},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 3}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_enter_multicore",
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
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_multicore_active"}},
						0,
					},
					0,
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("slk"), alSym("i64"), []any{alSym("sym-addr"), "rt_sym_lock"}}},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("slk")},
				[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 2},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_multicore_active"}},
							0,
						},
						0,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 2},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("slk")},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("weak-sym-dirty")}, 0},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("weak-sym-head")}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("bkts0"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
										0,
									},
								},
								[]any{alSym("poff"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("poff"), 131072},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("p"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bkts0"), alSym("poff")}},
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("p"),
										0,
										[]any{alSym("load"), alSym("i64"), alSym("p"), 0},
									},
								},
								[]any{alSym("set!"), alSym("poff"), []any{alSym("+"), alSym("poff"), 4096}},
							},
						},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_multicore_active"}},
							0,
							1,
						},
						[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 2},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("slk")},
						[]any{alSym("tailcall"), "rt_w2s_freeze_chain_gc"},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("bkts"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
								0,
							},
						},
						[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
						[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
						[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
						[]any{alSym("oe"), alSym("i64"), []any{alSym("tc-load"), alSym("old-end")}},
						[]any{alSym("sb_mc"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
						[]any{alSym("need_gc"), alSym("i64"), 0},
						[]any{alSym("bkt"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sb_mc"), 3},
						[]any{alSym("tc-store"), alSym("sandbox"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("bkt"), 16384},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("pa"),
									alSym("i64"),
									[]any{alSym("+"), alSym("bkts"), []any{alSym("shl"), alSym("bkt"), 3}},
								},
								[]any{
									alSym("cur"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa")}, 0},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("!="), alSym("cur"), 0},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("nxt"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
										},
										[]any{
											alSym("h"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
										},
										[]any{
											alSym("in_n"),
											alSym("b1"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("ns"), 0},
												[]any{alSym("u>="), alSym("cur"), alSym("ns")},
												[]any{alSym("u<"), alSym("cur"), alSym("ne")},
											},
										},
										[]any{
											alSym("in_o"),
											alSym("b1"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("os"), 0},
												[]any{alSym("u>="), alSym("cur"), alSym("os")},
												[]any{alSym("u<"), alSym("cur"), alSym("oe")},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), alSym("in_n"), alSym("in_o")},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("nv"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
												},
												[]any{alSym("fnv"), alSym("i64"), []any{alSym("call"), "rt_w1s_freeze_val", alSym("nv")}},
												[]any{alSym("np"), alSym("i64"), []any{alSym("call"), "rt_perm_alloc", 32}},
												[]any{alSym("npp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("np")}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("np"), 0},
												[]any{
													alSym("progn"),
													[]any{alSym("store"), alSym("i64"), alSym("npp"), 0, 8216},
													[]any{alSym("store"), alSym("i64"), alSym("npp"), 8, alSym("fnv")},
													[]any{alSym("store"), alSym("i64"), alSym("npp"), 16, alSym("h")},
													[]any{alSym("store"), alSym("i64"), alSym("npp"), 24, alSym("nxt")},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa")}, 0, alSym("np")},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("cur")},
														0,
														[]any{alSym("or"), alSym("np"), 1},
													},
													[]any{alSym("set!"), alSym("pa"), []any{alSym("+"), alSym("np"), 24}},
													[]any{alSym("set!"), alSym("need_gc"), 1},
												},
												[]any{alSym("set!"), alSym("pa"), []any{alSym("+"), alSym("cur"), 24}},
											},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("nv"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
												},
												[]any{alSym("fnv"), alSym("i64"), []any{alSym("call"), "rt_w1s_freeze_val", alSym("nv")}},
											},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8, alSym("fnv")},
											[]any{alSym("set!"), alSym("pa"), []any{alSym("+"), alSym("cur"), 24}},
										},
									},
									[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
								},
							},
						},
						[]any{alSym("set!"), alSym("bkt"), []any{alSym("+"), alSym("bkt"), 1}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wcur"), alSym("i64"), []any{alSym("tc-load"), alSym("weak-sym-head")}}},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("wcur"), 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("nxt"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wcur")}, 24},
									},
									[]any{
										alSym("h"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wcur")}, 16},
									},
									[]any{alSym("wbkt"), alSym("i64"), []any{alSym("and"), alSym("h"), 16383}},
									[]any{
										alSym("in_n"),
										alSym("b1"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("ns"), 0},
											[]any{alSym("u>="), alSym("wcur"), alSym("ns")},
											[]any{alSym("u<"), alSym("wcur"), alSym("ne")},
										},
									},
									[]any{
										alSym("in_o"),
										alSym("b1"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("os"), 0},
											[]any{alSym("u>="), alSym("wcur"), alSym("os")},
											[]any{alSym("u<"), alSym("wcur"), alSym("oe")},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), alSym("in_n"), alSym("in_o")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("nv"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wcur")}, 8},
											},
											[]any{alSym("fnv"), alSym("i64"), []any{alSym("call"), "rt_w1s_freeze_val", alSym("nv")}},
											[]any{alSym("np"), alSym("i64"), []any{alSym("call"), "rt_perm_alloc", 32}},
											[]any{alSym("npp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("np")}},
											[]any{
												alSym("head"),
												alSym("i64"),
												[]any{
													alSym("loadx"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("bkts")},
													alSym("wbkt"),
													8,
													0,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("np"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("store"), alSym("i64"), alSym("npp"), 0, 8216},
												[]any{alSym("store"), alSym("i64"), alSym("npp"), 8, alSym("fnv")},
												[]any{alSym("store"), alSym("i64"), alSym("npp"), 16, alSym("h")},
												[]any{alSym("store"), alSym("i64"), alSym("npp"), 24, alSym("head")},
												[]any{
													alSym("storex"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("bkts")},
													alSym("wbkt"),
													8,
													0,
													alSym("np"),
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("wcur")},
													0,
													[]any{alSym("or"), alSym("np"), 1},
												},
												[]any{alSym("set!"), alSym("need_gc"), 1},
											},
										},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("nv"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wcur")}, 8},
											},
											[]any{alSym("fnv"), alSym("i64"), []any{alSym("call"), "rt_w1s_freeze_val", alSym("nv")}},
											[]any{
												alSym("head"),
												alSym("i64"),
												[]any{
													alSym("loadx"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("bkts")},
													alSym("wbkt"),
													8,
													0,
												},
											},
										},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wcur")}, 8, alSym("fnv")},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wcur")}, 24, alSym("head")},
										[]any{
											alSym("storex"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("bkts")},
											alSym("wbkt"),
											8,
											0,
											alSym("wcur"),
										},
									},
								},
								[]any{alSym("set!"), alSym("wcur"), alSym("nxt")},
							},
						},
						[]any{alSym("tc-store"), alSym("weak-sym-head"), 0},
						[]any{alSym("tc-store"), alSym("weak-sym-dirty"), 0},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("poff"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("poff"), 131072},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("p"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bkts"), alSym("poff")}},
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("p"),
									0,
									[]any{alSym("load"), alSym("i64"), alSym("p"), 0},
								},
							},
							[]any{alSym("set!"), alSym("poff"), []any{alSym("+"), alSym("poff"), 4096}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("tc_mc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc_mc"), 73712}},
							0,
							-1,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc_mc"), 73720}},
							0,
							-1,
						},
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_multicore_active"}},
						0,
						1,
					},
					[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 2},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("slk")},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("or"), []any{alSym("call"), "rt_w2s_freeze_chain_roots"}, alSym("need_gc")},
							0,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("tc-store"), alSym("is-major"), 1},
							[]any{alSym("call-void"), "rt_gc_entry"},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sb_mc"), 3},
						[]any{alSym("tc-store"), alSym("sandbox"), 3},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_alloc_thread_tc",
			[]any{
				[]any{alSym("local_id"), alSym("i64")},
				[]any{alSym("kind"), alSym("i64")},
				[]any{alSym("nursery_sz"), alSym("i64")},
				[]any{alSym("stack_guard"), alSym("i64")},
				[]any{alSym("cap_base"), alSym("i64")},
				[]any{alSym("cap_bump"), alSym("i64")},
				[]any{alSym("cap_end"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 131072, 3, 34, -1, 0}}},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<="), alSym("tc"), 0}, []any{alSym("u>"), alSym("tc"), -4096}},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("ns"), alSym("i64"), 0},
						[]any{alSym("ne"), alSym("i64"), 0},
						[]any{alSym("os"), alSym("i64"), alSym("cap_base")},
						[]any{alSym("oe"), alSym("i64"), alSym("cap_end")},
						[]any{alSym("ob"), alSym("i64"), alSym("cap_bump")},
						[]any{alSym("rb"), alSym("i64"), 0},
						[]any{alSym("rcap"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("nursery_sz"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("ns"),
								[]any{alSym("sys"), alSym("mmap"), 0, alSym("nursery_sz"), 3, 34, -1, 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
									[]any{alSym("ret"), 0},
								},
							},
							[]any{alSym("set!"), alSym("ne"), []any{alSym("+"), alSym("ns"), alSym("nursery_sz")}},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("rbytes"),
										alSym("i64"),
										[]any{alSym("if"), []any{alSym("=="), alSym("kind"), 2}, 16384, 4096},
									},
								},
								[]any{alSym("set!"), alSym("rcap"), []any{alSym("shr"), alSym("rbytes"), 3}},
								[]any{
									alSym("set!"),
									alSym("rb"),
									[]any{alSym("sys"), alSym("mmap"), 0, alSym("rbytes"), 3, 34, -1, 0},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("<="), alSym("rb"), 0}, []any{alSym("u>"), alSym("rb"), -4096}},
									[]any{
										alSym("progn"),
										[]any{alSym("sys-void"), alSym("munmap"), alSym("ns"), alSym("nursery_sz")},
										[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
										[]any{alSym("ret"), 0},
									},
								},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("tp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("tc")}},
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
						[]any{alSym("store"), alSym("i64"), alSym("tp"), 0, alSym("tc")},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("tp"),
							8,
							[]any{
								alSym("or"),
								[]any{alSym("shl"), alSym("nid"), 32},
								[]any{alSym("and"), alSym("local_id"), 4294967295},
							},
						},
						[]any{alSym("store"), alSym("i64"), alSym("tp"), 16, alSym("ns")},
						[]any{alSym("store"), alSym("i64"), alSym("tp"), 24, alSym("ne")},
						[]any{alSym("store"), alSym("i64"), alSym("tp"), 32, alSym("nursery_sz")},
						[]any{alSym("store"), alSym("i64"), alSym("tp"), 40, alSym("os")},
						[]any{alSym("store"), alSym("i64"), alSym("tp"), 48, alSym("oe")},
						[]any{alSym("store"), alSym("i64"), alSym("tp"), 56, alSym("ob")},
						[]any{alSym("store"), alSym("i64"), alSym("tp"), 64, 0},
						[]any{alSym("store"), alSym("i64"), alSym("tp"), 72, 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("fb_nsz"), alSym("i64"), alSym("nursery_sz")}},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("fb_nsz"), 0},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("s"), alSym("i64"), []any{alSym("call"), "rt_w2p_semi_sz"}}},
									[]any{
										alSym("set!"),
										alSym("fb_nsz"),
										[]any{alSym("if"), []any{alSym("u>"), alSym("s"), 2097152}, 2097152, alSym("s")},
									},
								},
							},
							[]any{alSym("store"), alSym("i64"), alSym("tp"), 80, alSym("fb_nsz")},
						},
						[]any{alSym("store"), alSym("i64"), alSym("tp"), 120, alSym("rb")},
						[]any{alSym("store"), alSym("i64"), alSym("tp"), 136, alSym("rcap")},
						[]any{alSym("store"), alSym("val"), alSym("tp"), 232, []any{nil}},
						[]any{alSym("store"), alSym("val"), alSym("tp"), 240, []any{nil}},
						[]any{alSym("store"), alSym("val"), alSym("tp"), 248, []any{nil}},
						[]any{alSym("store"), alSym("val"), alSym("tp"), 256, []any{nil}},
						[]any{alSym("store"), alSym("i64"), alSym("tp"), 272, alSym("kind")},
						[]any{alSym("store"), alSym("i64"), alSym("tp"), 504, alSym("stack_guard")},
						[]any{alSym("store"), alSym("val"), alSym("tp"), 65480, []any{nil}},
						[]any{alSym("store"), alSym("i64"), alSym("tp"), 69648, 0},
						[]any{alSym("ret"), alSym("tc")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_dead_push",
			[]any{
				[]any{alSym("sbase"), alSym("i64")},
				[]any{alSym("ssz"), alSym("i64")},
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("tid"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("node"), alSym("i64"), []any{alSym("call"), "rt_perm_alloc_try", 40}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("node"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("np"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("node")}},
							[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "rt_dead_thr_lock"}},
							[]any{
								alSym("hd_addr"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_dead_thr_head"}},
							},
						},
						[]any{alSym("store"), alSym("i64"), alSym("np"), 0, alSym("sbase")},
						[]any{alSym("store"), alSym("i64"), alSym("np"), 8, alSym("ssz")},
						[]any{alSym("store"), alSym("i64"), alSym("np"), 16, alSym("tc")},
						[]any{alSym("store"), alSym("i64"), alSym("np"), 24, alSym("tid")},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("np"),
							32,
							[]any{alSym("load"), alSym("i64"), alSym("hd_addr"), 0},
						},
						[]any{alSym("store"), alSym("i64"), alSym("hd_addr"), 0, alSym("node")},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
					},
				},
			},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
				[]any{
					alSym("linux"),
					[]any{
						alSym("xadd"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_thr_live"}},
						0,
						-1,
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("apple"),
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("tid"), 0},
						[]any{
							alSym("xadd"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_thr_live"}},
							0,
							-1,
						},
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("android"),
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("tid"), 0},
						[]any{
							alSym("xadd"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_thr_live"}},
							0,
							-1,
						},
					},
					[]any{alSym("ret")},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_tid_dead_p",
			[]any{[]any{alSym("tid"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("tid"), 0}, []any{alSym("ret"), 0}},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("progn")}},
				[]any{
					alSym("linux"),
					[]any{alSym("ret"), []any{alSym("call"), "rt_pal_thread_tryjoin", alSym("tid")}},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("pbuf"), alSym("ptr"), []any{alSym("alloca"), 64}},
					[]any{
						alSym("pfx"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_proc_task"}}},
					},
				},
				[]any{alSym("memcpy"), alSym("pbuf"), alSym("pfx"), 16},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("tmp"), alSym("ptr"), []any{alSym("alloca"), 32}},
						[]any{alSym("u"), alSym("i64"), alSym("tid")},
						[]any{alSym("len_d"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym(">"), alSym("u"), 0},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("tmp"),
							alSym("len_d"),
							[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), []any{alSym("urem"), alSym("u"), 10}, 48}},
						},
						[]any{alSym("set!"), alSym("u"), []any{alSym("udiv"), alSym("u"), 10}},
						[]any{alSym("set!"), alSym("len_d"), []any{alSym("+"), alSym("len_d"), 1}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("i"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("len_d")},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("pbuf"),
								[]any{alSym("+"), 16, alSym("i")},
								[]any{
									alSym("load"),
									alSym("i8"),
									alSym("tmp"),
									[]any{alSym("-"), []any{alSym("-"), alSym("len_d"), 1}, alSym("i")},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{
						alSym("store"),
						alSym("i8"),
						alSym("pbuf"),
						[]any{alSym("+"), 16, alSym("len_d")},
						[]any{alSym("trunc"), alSym("i8"), 0},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("fd"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("openat"), -100, []any{alSym("ptr->i64"), alSym("pbuf")}, 0, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("fd"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("fd"), -2},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("dfd"),
										alSym("i64"),
										[]any{
											alSym("sys"),
											alSym("openat"),
											-100,
											[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_proc_task"}},
											0,
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("dfd"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("sys-void"), alSym("close"), alSym("dfd")},
										[]any{alSym("ret"), 1},
									},
								},
							},
						},
						[]any{alSym("ret"), 0},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_reap_dead_threads",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("progn")}},
				[]any{alSym("portable"), []any{alSym("call-void"), "rt_lib_drain_orphans"}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "rt_dead_thr_lock"}},
					[]any{
						alSym("hd_addr"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_dead_thr_head"}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("load-acq"), alSym("i64"), alSym("hd_addr"), 0}, 0},
					[]any{alSym("ret")},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("list"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("hd_addr"), 0}}},
					[]any{alSym("store"), alSym("i64"), alSym("hd_addr"), 0, 0},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("keep"), alSym("i64"), 0}, []any{alSym("cur"), alSym("i64"), alSym("list")}},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("cur"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("nxt"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 32},
									},
									[]any{
										alSym("tid"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
									},
								},
								[]any{
									alSym("impl"),
									[]any{
										alSym("apple"),
										[]any{
											alSym("if"),
											[]any{
												alSym("!="),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{
														alSym("i64->ptr"),
														[]any{
															alSym("+"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
															192,
														},
													},
													0,
												},
												0,
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("sb"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
													},
													[]any{
														alSym("ssz"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
													},
													[]any{
														alSym("tc"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
													},
												},
												[]any{alSym("call-void"), "rt_pal_thread_join", alSym("tid")},
												[]any{
													alSym("if"),
													[]any{alSym("and"), []any{alSym("!="), alSym("sb"), 0}, []any{alSym(">"), alSym("ssz"), 0}},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("sb"), alSym("ssz")},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("tc"), 0},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
												},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 32, alSym("keep")},
												[]any{alSym("set!"), alSym("keep"), alSym("cur")},
											},
										},
									},
									[]any{
										alSym("android"),
										[]any{
											alSym("if"),
											[]any{
												alSym("!="),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{
														alSym("i64->ptr"),
														[]any{
															alSym("+"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
															192,
														},
													},
													0,
												},
												0,
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("sb"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
													},
													[]any{
														alSym("ssz"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
													},
													[]any{
														alSym("tc"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("<"), alSym("tid"), 0},
													[]any{alSym("call-void"), "rt_pal_thread_join", alSym("tid")},
												},
												[]any{
													alSym("if"),
													[]any{alSym("and"), []any{alSym("!="), alSym("sb"), 0}, []any{alSym(">"), alSym("ssz"), 0}},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("sb"), alSym("ssz")},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("tc"), 0},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
												},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 32, alSym("keep")},
												[]any{alSym("set!"), alSym("keep"), alSym("cur")},
											},
										},
									},
									[]any{
										alSym("portable"),
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("call"), "rt_w2p_tid_dead_p", alSym("tid")}, 0},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("sb"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
													},
													[]any{
														alSym("ssz"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
													},
													[]any{
														alSym("tc"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("and"), []any{alSym("!="), alSym("sb"), 0}, []any{alSym(">"), alSym("ssz"), 0}},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("sb"), alSym("ssz")},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("tc"), 0},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
												},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 32, alSym("keep")},
												[]any{alSym("set!"), alSym("keep"), alSym("cur")},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("keep"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("tail"), alSym("i64"), alSym("keep")}},
									[]any{
										alSym("while"),
										[]any{
											alSym("!="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tail")}, 32},
											0,
										},
										[]any{
											alSym("set!"),
											alSym("tail"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tail")}, 32},
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("tail")},
										32,
										[]any{alSym("load"), alSym("i64"), alSym("hd_addr"), 0},
									},
									[]any{alSym("store"), alSym("i64"), alSym("hd_addr"), 0, alSym("keep")},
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
			"rt_w2p_msg_alloc",
			[]any{[]any{alSym("cap_hint"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("cap_hint"), 67108864},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), 0}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("need"),
						alSym("i64"),
						[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), alSym("cap_hint"), 24}, 4095}, -4096},
					},
					[]any{
						alSym("nsz"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 4096},
					},
					[]any{
						alSym("nsh"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 14, 12},
					},
					[]any{
						alSym("ncap"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 64, 256},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<="), alSym("need"), alSym("nsz")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "rt_msg_slab_lock"}},
							[]any{alSym("lkp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("lk")}},
							[]any{
								alSym("hd_a"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_msg_slab_head"}},
							},
							[]any{
								alSym("cnt_a"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_msg_slab_cnt"}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("xchg"), alSym("i64"), alSym("lkp"), 0, 1}, 0},
							[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("hd_a"), 0}}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("n"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("hd_a"),
										0,
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n")}, 0},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("cnt_a"),
										0,
										[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("cnt_a"), 0}, 1},
									},
									[]any{alSym("store-rel"), alSym("i64"), alSym("lkp"), 0, 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n")}, 0, 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n")}, 8, alSym("nsz")},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n")}, 16, 0},
									[]any{alSym("ret"), alSym("n")},
								},
							},
						},
						[]any{alSym("store-rel"), alSym("i64"), alSym("lkp"), 0, 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("bm"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 65536, 3, 34, -1, 0}},
								[]any{alSym("nper"), alSym("i64"), []any{alSym("shr"), 65536, alSym("nsh")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("and"), []any{alSym(">"), alSym("bm"), 0}, []any{alSym("u<="), alSym("bm"), -4096}},
								[]any{
									alSym("progn"),
									[]any{
										alSym("let"),
										[]any{[]any{alSym("k"), alSym("i64"), 1}},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("k"), []any{alSym("-"), alSym("nper"), 1}},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{
													alSym("i64->ptr"),
													[]any{alSym("+"), alSym("bm"), []any{alSym("shl"), alSym("k"), alSym("nsh")}},
												},
												0,
												[]any{
													alSym("+"),
													alSym("bm"),
													[]any{alSym("shl"), []any{alSym("+"), alSym("k"), 1}, alSym("nsh")},
												},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("xchg"), alSym("i64"), alSym("lkp"), 0, 1}, 0},
										[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("cnt"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cnt_a"), 0}}},
										[]any{
											alSym("if"),
											[]any{
												alSym("<"),
												[]any{alSym("+"), alSym("cnt"), []any{alSym("-"), alSym("nper"), 1}},
												alSym("ncap"),
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bm"), []any{alSym("-"), 65536, alSym("nsz")}}},
													0,
													[]any{alSym("load"), alSym("i64"), alSym("hd_a"), 0},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													alSym("hd_a"),
													0,
													[]any{alSym("+"), alSym("bm"), alSym("nsz")},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													alSym("cnt_a"),
													0,
													[]any{alSym("+"), alSym("cnt"), []any{alSym("-"), alSym("nper"), 1}},
												},
												[]any{alSym("store-rel"), alSym("i64"), alSym("lkp"), 0, 0},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("store-rel"), alSym("i64"), alSym("lkp"), 0, 0},
												[]any{
													alSym("sys-void"),
													alSym("munmap"),
													[]any{alSym("+"), alSym("bm"), alSym("nsz")},
													[]any{alSym("-"), 65536, alSym("nsz")},
												},
											},
										},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bm")}, 0, 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bm")}, 8, alSym("nsz")},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bm")}, 16, 0},
									[]any{alSym("ret"), alSym("bm")},
								},
							},
						},
						[]any{alSym("set!"), alSym("need"), alSym("nsz")},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("m"),
							alSym("i64"),
							[]any{alSym("sys"), alSym("mmap"), 0, alSym("need"), 3, 34, -1, 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
						[]any{alSym("ret"), 0},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 0, 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 8, alSym("need")},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 16, 0},
					[]any{alSym("ret"), alSym("m")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_msg_free_sbins",
			[]any{
				[]any{alSym("cur_in"), alSym("i64")},
				[]any{alSym("end"), alSym("i64")},
				[]any{alSym("depth"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym(">="), alSym("depth"), 260},
					[]any{alSym("u>="), alSym("cur_in"), alSym("end")},
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("op"),
						alSym("i64"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("cur_in")}, 0},
						},
					},
					[]any{alSym("cur"), alSym("i64"), []any{alSym("+"), alSym("cur_in"), 1}},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("op"), 0}, []any{alSym("ret"), alSym("cur")}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("op"), 1},
						[]any{alSym("=="), alSym("op"), 8},
						[]any{alSym("=="), alSym("op"), 11},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 8}, alSym("end")},
							0,
							[]any{alSym("+"), alSym("cur"), 8},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("op"), 10},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 8}, alSym("end")},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("sv"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
								},
								[]any{alSym("m"), alSym("i64"), []any{alSym("-"), []any{alSym("-"), alSym("sv"), 2}, 16}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 8, -1},
									1,
								},
								[]any{
									alSym("sys-void"),
									alSym("munmap"),
									alSym("m"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 0},
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("+"), alSym("cur"), 8}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("op"), 3},
						[]any{alSym("=="), alSym("op"), 4},
						[]any{alSym("=="), alSym("op"), 15},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
								},
								[]any{alSym("p0"), alSym("i64"), []any{alSym("+"), alSym("cur"), 4}},
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{alSym("u>"), alSym("n"), []any{alSym("-"), alSym("end"), alSym("p0")}},
									0,
									[]any{alSym("+"), alSym("p0"), alSym("n")},
								},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("op"), 2},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 12}, alSym("end")},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("nl"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
									},
								},
								[]any{alSym("p0"), alSym("i64"), []any{alSym("+"), alSym("cur"), 12}},
								[]any{alSym("lb"), alSym("i64"), []any{alSym("shl"), alSym("nl"), 2}},
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{alSym("u>"), alSym("lb"), []any{alSym("-"), alSym("end"), alSym("p0")}},
									0,
									[]any{alSym("+"), alSym("p0"), alSym("lb")},
								},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("op"), 5},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("c"), alSym("i64"), alSym("cur")}},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("set!"),
								alSym("c"),
								[]any{
									alSym("call"),
									"rt_w2p_msg_free_sbins",
									alSym("c"),
									alSym("end"),
									[]any{alSym("+"), alSym("depth"), 1},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("c"), 0},
									[]any{alSym("u>="), alSym("c"), alSym("end")},
								},
								[]any{alSym("ret"), 0},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("c")}, 0},
									},
									5,
								},
								[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
								[]any{
									alSym("ret"),
									[]any{
										alSym("call"),
										"rt_w2p_msg_free_sbins",
										alSym("c"),
										alSym("end"),
										[]any{alSym("+"), alSym("depth"), 1},
									},
								},
							},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("op"), 6}, []any{alSym("=="), alSym("op"), 7}},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("cnt"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
								},
								[]any{alSym("c"), alSym("i64"), []any{alSym("+"), alSym("cur"), 4}},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("op"), 7},
								[]any{alSym("set!"), alSym("cnt"), []any{alSym("shl"), alSym("cnt"), 1}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("cnt")},
								[]any{
									alSym("set!"),
									alSym("c"),
									[]any{
										alSym("call"),
										"rt_w2p_msg_free_sbins",
										alSym("c"),
										alSym("end"),
										[]any{alSym("+"), alSym("depth"), 1},
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("c"), 0}, []any{alSym("ret"), 0}},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{alSym("ret"), alSym("c")},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("op"), 12},
						[]any{alSym("=="), alSym("op"), 21},
						[]any{alSym("=="), alSym("op"), 16},
						[]any{alSym("=="), alSym("op"), 17},
						[]any{alSym("=="), alSym("op"), 18},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("cnt"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
								},
								[]any{alSym("p0"), alSym("i64"), []any{alSym("+"), alSym("cur"), 4}},
								[]any{
									alSym("eb"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("=="), alSym("op"), 12}, []any{alSym("=="), alSym("op"), 21}},
										8,
										[]any{
											alSym("if"),
											[]any{alSym("or"), []any{alSym("=="), alSym("op"), 16}, []any{alSym("=="), alSym("op"), 17}},
											4,
											1,
										},
									},
								},
								[]any{alSym("db"), alSym("i64"), []any{alSym("*"), alSym("cnt"), alSym("eb")}},
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{alSym("u>"), alSym("db"), []any{alSym("-"), alSym("end"), alSym("p0")}},
									0,
									[]any{alSym("+"), alSym("p0"), alSym("db")},
								},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("op"), 13}, []any{alSym("=="), alSym("op"), 14}},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("nf"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
								},
								[]any{
									alSym("c"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_w2p_msg_free_sbins",
										[]any{alSym("+"), alSym("cur"), 4},
										alSym("end"),
										[]any{alSym("+"), alSym("depth"), 1},
									},
								},
								[]any{alSym("db"), alSym("i64"), []any{alSym("shl"), alSym("nf"), 3}},
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("=="), alSym("c"), 0},
										[]any{alSym("u>"), alSym("db"), []any{alSym("-"), alSym("end"), alSym("c")}},
									},
									0,
									[]any{alSym("+"), alSym("c"), alSym("db")},
								},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("op"), 19},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 8}, alSym("end")},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("pend"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("pend"), 0},
									[]any{alSym("!="), alSym("pend"), 1},
									[]any{alSym("!="), alSym("pend"), 2},
								},
								[]any{alSym("call-void"), "rt_w2p_fut_release_blk", alSym("pend")},
							},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("call"),
								"rt_w2p_msg_free_sbins",
								[]any{alSym("+"), alSym("cur"), 8},
								alSym("end"),
								[]any{alSym("+"), alSym("depth"), 1},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("op"), 20},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 20}, alSym("end")},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("cnt"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
										},
										1,
									},
								},
								[]any{alSym("c"), alSym("i64"), []any{alSym("+"), alSym("cur"), 20}},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("cnt")},
								[]any{
									alSym("set!"),
									alSym("c"),
									[]any{
										alSym("call"),
										"rt_w2p_msg_free_sbins",
										alSym("c"),
										alSym("end"),
										[]any{alSym("+"), alSym("depth"), 1},
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("c"), 0}, []any{alSym("ret"), 0}},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{alSym("ret"), alSym("c")},
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_msg_free",
			[]any{[]any{alSym("msg"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("msg"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("msg")}},
					[]any{alSym("fl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("mp"), 16}},
					[]any{alSym("ab"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("mp"), 8}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 3746994889972252672}, 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), []any{alSym("shr"), alSym("fl"), 58}, 1}, 0},
							[]any{
								alSym("call-void"),
								"rt_w2p_xf_release_refs",
								[]any{
									alSym("+"),
									[]any{alSym("+"), alSym("msg"), 48},
									[]any{alSym("load"), alSym("i64"), alSym("mp"), 32},
								},
								[]any{alSym("load"), alSym("i64"), alSym("mp"), 40},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), []any{alSym("and"), []any{alSym("shr"), alSym("fl"), 62}, 1}, 0},
								[]any{alSym("!="), []any{alSym("and"), []any{alSym("shr"), alSym("fl"), 60}, 1}, 0},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("plen"), alSym("i64"), []any{alSym("and"), alSym("fl"), 4294967295}}},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("plen"), 0},
									[]any{
										alSym("call"),
										"rt_w2p_msg_free_sbins",
										[]any{alSym("+"), alSym("msg"), 24},
										[]any{alSym("+"), []any{alSym("+"), alSym("msg"), 24}, alSym("plen")},
										0,
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), []any{alSym("shr"), alSym("fl"), 61}, 1}, 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("tok"),
										alSym("i64"),
										[]any{alSym("and"), []any{alSym("shr"), alSym("fl"), 32}, 2097151},
									},
									[]any{alSym("gen"), alSym("i64"), 0},
									[]any{alSym("idx"), alSym("i64"), 0},
								},
								[]any{
									alSym("xadd"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_remote_pend"}},
									0,
									[]any{alSym("-"), 0, alSym("ab")},
								},
								[]any{alSym("set!"), alSym("gen"), []any{alSym("shr"), alSym("tok"), 8}},
								[]any{alSym("set!"), alSym("idx"), []any{alSym("and"), alSym("tok"), 255}},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("slot_p"),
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
											alSym("let*"),
											[]any{
												[]any{alSym("cur"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("slot_p"), 0}},
												[]any{
													alSym("cgen"),
													alSym("i64"),
													[]any{alSym("and"), []any{alSym("shr"), alSym("cur"), 48}, 8191},
												},
												[]any{alSym("cnt"), alSym("i64"), []any{alSym("and"), alSym("cur"), 1099511627775}},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("!="), alSym("cgen"), alSym("gen")},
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
													alSym("slot_p"),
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
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ab"), 256},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sc"),
								alSym("i64"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_scratch"}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("sc"), 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("slk"), alSym("i64"), []any{alSym("+"), alSym("sc"), 2128}},
									[]any{alSym("slkp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("slk")}},
									[]any{
										alSym("shd_a"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc"), 2136}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("xchg"), alSym("i64"), alSym("slkp"), 0, 1}, 0},
									[]any{alSym("call-void"), "rt_spin_lock", alSym("slk")},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("mp"),
									0,
									[]any{alSym("load"), alSym("i64"), alSym("shd_a"), 0},
								},
								[]any{alSym("store"), alSym("i64"), alSym("shd_a"), 0, alSym("msg")},
								[]any{alSym("store-rel"), alSym("i64"), alSym("slkp"), 0, 0},
								[]any{alSym("ret")},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						alSym("ab"),
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 4096},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "rt_msg_slab_lock"}},
							[]any{alSym("lkp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("lk")}},
							[]any{
								alSym("hd_a"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_msg_slab_head"}},
							},
							[]any{
								alSym("cnt_a"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_msg_slab_cnt"}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("xchg"), alSym("i64"), alSym("lkp"), 0, 1}, 0},
							[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("cnt"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cnt_a"), 0}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("<"),
									alSym("cnt"),
									[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 64, 256},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("mp"),
										0,
										[]any{alSym("load"), alSym("i64"), alSym("hd_a"), 0},
									},
									[]any{alSym("store"), alSym("i64"), alSym("hd_a"), 0, alSym("msg")},
									[]any{alSym("store"), alSym("i64"), alSym("cnt_a"), 0, []any{alSym("+"), alSym("cnt"), 1}},
									[]any{alSym("store-rel"), alSym("i64"), alSym("lkp"), 0, 0},
									[]any{alSym("ret")},
								},
							},
						},
						[]any{alSym("store-rel"), alSym("i64"), alSym("lkp"), 0, 0},
					},
				},
				[]any{alSym("tailcall"), "rt_w2p_xf_blk_release", alSym("msg"), alSym("ab")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_fut_drain_dead",
			[]any{[]any{alSym("tc"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("tab"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tab"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("cur"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 16},
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("cur"), 0}, []any{alSym("ret")}},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 16, 0},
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
									alSym("enc"),
									alSym("i64"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cur"), 40}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), []any{alSym("and"), alSym("enc"), 7}, 0},
									[]any{alSym("!="), alSym("enc"), 7},
								},
								[]any{alSym("call-void"), "rt_w2p_msg_free", []any{alSym("and"), alSym("enc"), -8}},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8, 4096},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16, 0},
							[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("cur")},
							[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_sbin_register_tc",
			[]any{[]any{alSym("tc"), alSym("i64")}, []any{alSym("m"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("tab"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69648}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("tab"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("len"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 8},
							},
							[]any{
								alSym("cap"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 0},
							},
							[]any{alSym("ep"), alSym("i64"), []any{alSym("+"), alSym("tab"), 16}},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("len")},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("ep")},
										[]any{alSym("shl"), alSym("i"), 4},
									},
									alSym("m"),
								},
								[]any{alSym("ret"), 1},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("len"), alSym("cap")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("old_bytes"),
										alSym("i64"),
										[]any{
											alSym("and"),
											[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("cap"), 4}}, 4095},
											-4096,
										},
									},
									[]any{alSym("new_bytes"), alSym("i64"), []any{alSym("shl"), alSym("old_bytes"), 1}},
									[]any{
										alSym("new_cap"),
										alSym("i64"),
										[]any{alSym("shr"), []any{alSym("-"), alSym("new_bytes"), 16}, 4},
									},
									[]any{
										alSym("ntab"),
										alSym("i64"),
										[]any{alSym("sys"), alSym("mmap"), 0, alSym("new_bytes"), 3, 34, -1, 0},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("<="), alSym("ntab"), 0},
										[]any{alSym("u>"), alSym("ntab"), -4096},
									},
									[]any{alSym("ret"), 0},
								},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), alSym("ntab")},
									[]any{alSym("i64->ptr"), alSym("tab")},
									[]any{alSym("+"), 16, []any{alSym("shl"), alSym("len"), 4}},
								},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("tab"), alSym("old_bytes")},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("ntab")},
									0,
									alSym("new_cap"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69648}},
									0,
									alSym("ntab"),
								},
								[]any{alSym("set!"), alSym("tab"), alSym("ntab")},
							},
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("tab"), []any{alSym("sys"), alSym("mmap"), 0, 4096, 3, 34, -1, 0}},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("tab"), 0}, []any{alSym("u>"), alSym("tab"), -4096}},
							[]any{alSym("ret"), 0},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 0, 255},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 8, 0},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69648}},
							0,
							alSym("tab"),
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("len2"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 8},
						},
						[]any{alSym("woff"), alSym("i64"), []any{alSym("shl"), alSym("len2"), 4}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 16}},
						alSym("woff"),
						alSym("m"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 16}},
						[]any{alSym("+"), alSym("woff"), 8},
						0,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("tab")},
						8,
						[]any{alSym("+"), alSym("len2"), 1},
					},
					[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 8, 1},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69704}},
						0,
						[]any{
							alSym("+"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69704}},
								0,
							},
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 0},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69712}},
						0,
						[]any{
							alSym("+"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69712}},
								0,
							},
							1,
						},
					},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_sbin_register",
			[]any{[]any{alSym("m"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("tailcall"),
				"rt_w2p_sbin_register_tc",
				[]any{alSym("tc-load"), alSym("base")},
				alSym("m"),
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_sbin_release_all_tc",
			[]any{[]any{alSym("tc"), alSym("i64")}, []any{alSym("unmap_tab"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69704}},
				0,
				0,
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69712}},
				0,
				0,
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("tab"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69648}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tab"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("len"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 8},
						},
						[]any{
							alSym("cap"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 0},
						},
						[]any{alSym("ep"), alSym("i64"), []any{alSym("+"), alSym("tab"), 16}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("len")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("m"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("ep")},
										[]any{alSym("shl"), alSym("i"), 4},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 8, -1},
									1,
								},
								[]any{
									alSym("impl"),
									[]any{
										alSym("apple"),
										[]any{
											alSym("call-void"),
											"rt_pal_munmap_raw",
											alSym("m"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 0},
										},
									},
									[]any{
										alSym("portable"),
										[]any{
											alSym("sys-void"),
											alSym("munmap"),
											alSym("m"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 0},
										},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 8, 0},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("unmap_tab"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("bytes"),
									alSym("i64"),
									[]any{
										alSym("and"),
										[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("cap"), 4}}, 4095},
										-4096,
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69648}},
								0,
								0,
							},
							[]any{
								alSym("impl"),
								[]any{
									alSym("apple"),
									[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("tab"), alSym("bytes")},
								},
								[]any{
									alSym("portable"),
									[]any{alSym("sys-void"), alSym("munmap"), alSym("tab"), alSym("bytes")},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_sbin_release_all",
			[]any{[]any{alSym("unmap_tab"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("tailcall"),
				"rt_w2p_sbin_release_all_tc",
				[]any{alSym("tc-load"), alSym("base")},
				alSym("unmap_tab"),
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_enc_abort",
			[]any{[]any{alSym("est"), alSym("i64")}, []any{alSym("err_kind"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
					[]any{alSym("m"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 0}},
					[]any{alSym("used"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 8}},
					[]any{alSym("no_throw"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 32}},
				},
				[]any{alSym("store"), alSym("i64"), alSym("ep"), 40, alSym("err_kind")},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("m"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("old_fl"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 16},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("m")},
							16,
							[]any{
								alSym("or"),
								[]any{alSym("and"), alSym("old_fl"), []any{alSym("shl"), 1, 60}},
								alSym("used"),
							},
						},
						[]any{alSym("store"), alSym("i64"), alSym("ep"), 0, 0},
						[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("m")},
					},
				},
				[]any{alSym("if"), []any{alSym("!="), alSym("no_throw"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("err_kind"), 1},
					[]any{alSym("call-void"), "rt_prim_oob"},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("err_kind"), 2},
						[]any{alSym("call-void"), "rt_gc_oom"},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("err_kind"), 3},
							[]any{alSym("call-void"), "rt_sb_stack_err"},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("err_kind"), 4},
								[]any{alSym("call-void"), "rt_sandbox_fuel_err"},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_unser"}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_enc_reserve",
			[]any{[]any{alSym("est"), alSym("i64")}, []any{alSym("need"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
					[]any{alSym("old_msg"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 0}},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("old_msg"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("used"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 8}},
						[]any{alSym("cap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 16}},
						[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("cap"), alSym("used")}},
					},
					[]any{alSym("if"), []any{alSym("u>="), alSym("rem"), alSym("need")}, []any{alSym("ret")}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("is_rem"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 24}},
							[]any{
								alSym("lim"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("=="), alSym("is_rem"), 1}, 16781312, 67108864},
							},
							[]any{
								alSym("old_ab"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("old_msg")}, 8},
							},
							[]any{
								alSym("req"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("+"), 24, alSym("used")}, alSym("need")},
							},
							[]any{alSym("new_ab"), alSym("i64"), []any{alSym("shl"), alSym("old_ab"), 1}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u<"), alSym("new_ab"), alSym("req")},
							[]any{alSym("set!"), alSym("new_ab"), []any{alSym("shl"), alSym("new_ab"), 1}},
						},
						[]any{
							alSym("set!"),
							alSym("new_ab"),
							[]any{alSym("and"), []any{alSym("+"), alSym("new_ab"), 4095}, -4096},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("new_ab"), alSym("lim")},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w2p_enc_abort", alSym("est"), 0},
								[]any{alSym("ret")},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("nm"),
									alSym("i64"),
									[]any{alSym("call"), "rt_w2p_msg_alloc", []any{alSym("-"), alSym("new_ab"), 24}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("nm"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w2p_enc_abort", alSym("est"), 2},
									[]any{alSym("ret")},
								},
							},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), alSym("nm")},
								[]any{alSym("i64->ptr"), alSym("old_msg")},
								[]any{alSym("+"), 24, alSym("used")},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nm")}, 8, alSym("new_ab")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("old_msg")}, 16, 0},
							[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("old_msg")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("ep2"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}}},
								[]any{alSym("store"), alSym("i64"), alSym("ep2"), 0, alSym("nm")},
								[]any{alSym("store"), alSym("i64"), alSym("ep2"), 16, []any{alSym("-"), alSym("new_ab"), 24}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_enc_u8",
			[]any{[]any{alSym("est"), alSym("i64")}, []any{alSym("b"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("m"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
					},
					[]any{
						alSym("u"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 8},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("m"), 0},
						[]any{
							alSym("u>="),
							alSym("u"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 16},
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w2p_enc_reserve", alSym("est"), 1},
						[]any{
							alSym("set!"),
							alSym("m"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("m"), 0}, []any{alSym("ret")}},
					},
				},
				[]any{
					alSym("store"),
					alSym("i8"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("m"), 24}},
					alSym("u"),
					[]any{alSym("trunc"), alSym("i8"), alSym("b")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("est")},
					8,
					[]any{alSym("+"), alSym("u"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_enc_u32",
			[]any{[]any{alSym("est"), alSym("i64")}, []any{alSym("v"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("m"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
					},
					[]any{
						alSym("u"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 8},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("m"), 0},
						[]any{
							alSym("u>"),
							[]any{alSym("+"), alSym("u"), 4},
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 16},
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w2p_enc_reserve", alSym("est"), 4},
						[]any{
							alSym("set!"),
							alSym("m"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("m"), 0}, []any{alSym("ret")}},
					},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("m"), 24}},
					alSym("u"),
					[]any{alSym("trunc"), alSym("i32"), alSym("v")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("est")},
					8,
					[]any{alSym("+"), alSym("u"), 4},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_enc_u64",
			[]any{[]any{alSym("est"), alSym("i64")}, []any{alSym("v"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("m"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
					},
					[]any{
						alSym("u"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 8},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("m"), 0},
						[]any{
							alSym("u>"),
							[]any{alSym("+"), alSym("u"), 8},
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 16},
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w2p_enc_reserve", alSym("est"), 8},
						[]any{
							alSym("set!"),
							alSym("m"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("m"), 0}, []any{alSym("ret")}},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("m"), 24}},
					alSym("u"),
					alSym("v"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("est")},
					8,
					[]any{alSym("+"), alSym("u"), 8},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_enc_bytes",
			[]any{
				[]any{alSym("est"), alSym("i64")},
				[]any{alSym("src"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("<="), alSym("n"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
					[]any{alSym("m"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 0}},
					[]any{alSym("u"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 8}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("m"), 0},
						[]any{
							alSym("u>"),
							[]any{alSym("+"), alSym("u"), alSym("n")},
							[]any{alSym("load"), alSym("i64"), alSym("ep"), 16},
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w2p_enc_reserve", alSym("est"), alSym("n")},
						[]any{
							alSym("set!"),
							alSym("m"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("m"), 0}, []any{alSym("ret")}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("dst"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("+"), alSym("m"), 24}, alSym("u")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("n"), 64},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dst")}},
								[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("src")}},
								[]any{alSym("k"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("n")},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("dp"),
									alSym("k"),
									[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("k")},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), alSym("n")},
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("dp"),
									alSym("k"),
									[]any{alSym("load"), alSym("i8"), alSym("sp"), alSym("k")},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
							},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("dst")},
							[]any{alSym("i64->ptr"), alSym("src")},
							alSym("n"),
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("est")},
					8,
					[]any{alSym("+"), alSym("u"), alSym("n")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_enc_str",
			[]any{[]any{alSym("est"), alSym("i64")}, []any{alSym("s"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("w"), 2}},
					[]any{
						alSym("hdr"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
					},
					[]any{
						alSym("slen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
					},
					[]any{
						alSym("is_rem"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 24},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("is_rem"), 0},
						[]any{alSym("u>="), alSym("slen"), 4096},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("hdr"), 248}, 144},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w2p_enc_reserve", alSym("est"), 9},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
										0,
									},
									[]any{alSym("ret")},
								},
								[]any{
									alSym("xadd"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("obj"), 16}},
									8,
									1,
								},
								[]any{alSym("call-void"), "rt_w2p_enc_u8", alSym("est"), 10},
								[]any{alSym("call-void"), "rt_w2p_enc_u64", alSym("est"), alSym("w")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("m_cur"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("m_cur"), 0},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("m_cur")},
											16,
											[]any{
												alSym("or"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m_cur")}, 16},
												[]any{alSym("shl"), 1, 60},
											},
										},
									},
								},
								[]any{alSym("ret")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("slen"), 67108864},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w2p_enc_abort", alSym("est"), 1},
								[]any{alSym("ret")},
							},
						},
						[]any{alSym("call-void"), "rt_w2p_enc_reserve", alSym("est"), 9},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
								0,
							},
							[]any{alSym("ret")},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("mbytes"),
									alSym("i64"),
									[]any{alSym("and"), []any{alSym("+"), alSym("slen"), 4128}, -4096},
								},
								[]any{
									alSym("m"),
									alSym("i64"),
									[]any{alSym("sys"), alSym("mmap"), 0, alSym("mbytes"), 3, 34, -1, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w2p_enc_abort", alSym("est"), 2},
									[]any{alSym("ret")},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("m")}},
									[]any{
										alSym("atotb"),
										alSym("i64"),
										[]any{alSym("and"), []any{alSym("+"), alSym("slen"), 24}, -8},
									},
									[]any{
										alSym("shdr"),
										alSym("i64"),
										[]any{alSym("or"), []any{alSym("shl"), alSym("atotb"), 8}, 144},
									},
									[]any{alSym("obj2"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
								},
								[]any{alSym("store"), alSym("i64"), alSym("mp"), 0, alSym("mbytes")},
								[]any{alSym("store"), alSym("i64"), alSym("mp"), 8, 1},
								[]any{alSym("store"), alSym("i64"), alSym("mp"), 16, alSym("shdr")},
								[]any{alSym("store"), alSym("i64"), alSym("mp"), 24, alSym("slen")},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("m"), 32}},
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj2"), 16}},
									alSym("slen"),
								},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("m"), 32}},
									alSym("slen"),
									[]any{alSym("trunc"), alSym("i8"), 0},
								},
								[]any{alSym("call-void"), "rt_w2p_enc_u8", alSym("est"), 10},
								[]any{
									alSym("call-void"),
									"rt_w2p_enc_u64",
									alSym("est"),
									[]any{alSym("or"), []any{alSym("+"), alSym("m"), 16}, 2},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("m_cur"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("m_cur"), 0},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("m_cur")},
											16,
											[]any{
												alSym("or"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m_cur")}, 16},
												[]any{alSym("shl"), 1, 60},
											},
										},
									},
								},
								[]any{alSym("ret")},
							},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
						[]any{alSym("m"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 0}},
						[]any{alSym("u"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 8}},
						[]any{alSym("need"), alSym("i64"), []any{alSym("+"), 5, alSym("slen")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("m"), 0},
							[]any{
								alSym("u>"),
								[]any{alSym("+"), alSym("u"), alSym("need")},
								[]any{alSym("load"), alSym("i64"), alSym("ep"), 16},
							},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w2p_enc_reserve", alSym("est"), alSym("need")},
							[]any{
								alSym("set!"),
								alSym("m"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("m"), 0}, []any{alSym("ret")}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("bp"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("+"), alSym("m"), 24}, alSym("u")},
							},
							[]any{
								alSym("src"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}, 16},
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), alSym("bp")},
							0,
							[]any{alSym("trunc"), alSym("i8"), 3},
						},
						[]any{
							alSym("store"),
							alSym("i32"),
							[]any{alSym("i64->ptr"), alSym("bp")},
							1,
							[]any{alSym("trunc"), alSym("i32"), alSym("slen")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("slen"), 64},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("bp"), 5}}},
									[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("src")}},
									[]any{alSym("k"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("slen")},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dp"),
										alSym("k"),
										[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("k")},
									},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("slen")},
									[]any{
										alSym("store"),
										alSym("i8"),
										alSym("dp"),
										alSym("k"),
										[]any{alSym("load"), alSym("i8"), alSym("sp"), alSym("k")},
									},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
							},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bp"), 5}},
								[]any{alSym("i64->ptr"), alSym("src")},
								alSym("slen"),
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("est")},
							8,
							[]any{alSym("+"), alSym("u"), alSym("need")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_enc_hnode",
			[]any{
				[]any{alSym("est"), alSym("i64")},
				[]any{alSym("hn"), alSym("val")},
				[]any{alSym("depth"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("hn")}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("w"), 7}, []any{alSym("ret")}},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
						[]any{
							alSym("sb_fast"),
							alSym("b1"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("<="), alSym("depth"), 256},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 1},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 1}}},
								[]any{alSym("pk"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("pp"), 8}},
								[]any{alSym("pv"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("pp"), 16}},
							},
							[]any{alSym("call-void"), "rt_w2p_enc_val", alSym("est"), alSym("pk"), alSym("depth")},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
									0,
								},
								[]any{alSym("ret")},
							},
							[]any{alSym("call-void"), "rt_w2p_enc_val", alSym("est"), alSym("pv"), alSym("depth")},
							[]any{alSym("ret")},
						},
					},
					[]any{alSym("if"), []any{alSym("!="), alSym("tg"), 5}, []any{alSym("ret")}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("totb"),
								alSym("i64"),
								[]any{
									alSym("shr"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
										0,
									},
									8,
								},
							},
							[]any{alSym("off"), alSym("i64"), 16},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u<"), alSym("off"), alSym("totb")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("el"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
											alSym("off"),
										},
									},
									[]any{alSym("ew"), alSym("i64"), []any{alSym("val->i64"), alSym("el")}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("and"), alSym("ew"), 7}, 1},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("ew"), 1}}},
											[]any{alSym("pk"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("pp"), 8}},
											[]any{alSym("pv"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("pp"), 16}},
											[]any{alSym("pkw"), alSym("i64"), []any{alSym("val->i64"), alSym("pk")}},
											[]any{alSym("kdone"), alSym("i64"), 0},
										},
										[]any{
											alSym("if"),
											alSym("sb_fast"),
											[]any{
												alSym("let*"),
												[]any{
													[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
													[]any{alSym("m"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 0}},
													[]any{alSym("u"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 8}},
													[]any{alSym("cap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 16}},
												},
												[]any{alSym("if"), []any{alSym("=="), alSym("m"), 0}, []any{alSym("ret")}},
												[]any{
													alSym("if"),
													[]any{alSym("=="), []any{alSym("and"), alSym("pkw"), 7}, 3},
													[]any{
														alSym("let*"),
														[]any{
															[]any{
																alSym("ns"),
																alSym("val"),
																[]any{
																	alSym("load"),
																	alSym("val"),
																	[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("pkw"), 3}},
																	8,
																},
															},
															[]any{alSym("no"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ns")}, 2}},
															[]any{
																alSym("nl"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("no")}, 8},
															},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{alSym("u<="), alSym("nl"), 56},
																[]any{
																	alSym("u<="),
																	[]any{alSym("+"), []any{alSym("+"), alSym("u"), 13}, alSym("nl")},
																	alSym("cap"),
																},
															},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("bp"),
																		alSym("i64"),
																		[]any{alSym("+"), []any{alSym("+"), alSym("m"), 24}, alSym("u")},
																	},
																},
																[]any{
																	alSym("store"),
																	alSym("i8"),
																	[]any{alSym("i64->ptr"), alSym("bp")},
																	0,
																	[]any{alSym("trunc"), alSym("i8"), 4},
																},
																[]any{
																	alSym("store"),
																	alSym("i32"),
																	[]any{alSym("i64->ptr"), alSym("bp")},
																	1,
																	[]any{alSym("trunc"), alSym("i32"), alSym("nl")},
																},
																[]any{
																	alSym("let"),
																	[]any{
																		[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("bp"), 5}}},
																		[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("no"), 16}}},
																		[]any{alSym("k"), alSym("i64"), 0},
																	},
																	[]any{
																		alSym("while"),
																		[]any{alSym("<"), alSym("k"), alSym("nl")},
																		[]any{
																			alSym("store"),
																			alSym("i64"),
																			alSym("dp"),
																			alSym("k"),
																			[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("k")},
																		},
																		[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
																	},
																},
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	alSym("ep"),
																	8,
																	[]any{alSym("+"), []any{alSym("+"), alSym("u"), 5}, alSym("nl")},
																},
																[]any{alSym("set!"), alSym("kdone"), 1},
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("=="), []any{alSym("and"), alSym("pkw"), 7}, 0},
															[]any{alSym("u<="), []any{alSym("+"), alSym("u"), 9}, alSym("cap")},
														},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("bp"),
																	alSym("ptr"),
																	[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("m"), 24}, alSym("u")}},
																},
															},
															[]any{alSym("store"), alSym("i8"), alSym("bp"), 0, []any{alSym("trunc"), alSym("i8"), 1}},
															[]any{alSym("store"), alSym("i64"), alSym("bp"), 1, []any{alSym("sar"), alSym("pkw"), 3}},
															[]any{alSym("store"), alSym("i64"), alSym("ep"), 8, []any{alSym("+"), alSym("u"), 9}},
															[]any{alSym("set!"), alSym("kdone"), 1},
														},
													},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("kdone"), 0},
											[]any{alSym("call-void"), "rt_w2p_enc_val", alSym("est"), alSym("pk"), alSym("depth")},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
												[]any{alSym("m"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 0}},
												[]any{alSym("vdone"), alSym("i64"), 0},
											},
											[]any{alSym("if"), []any{alSym("=="), alSym("m"), 0}, []any{alSym("ret")}},
											[]any{
												alSym("if"),
												alSym("sb_fast"),
												[]any{
													alSym("let"),
													[]any{
														[]any{alSym("pvw"), alSym("i64"), []any{alSym("val->i64"), alSym("pv")}},
														[]any{alSym("u"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 8}},
														[]any{alSym("cap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 16}},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("=="), []any{alSym("and"), alSym("pvw"), 7}, 0},
															[]any{alSym("u<="), []any{alSym("+"), alSym("u"), 9}, alSym("cap")},
														},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("bp"),
																	alSym("ptr"),
																	[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("m"), 24}, alSym("u")}},
																},
															},
															[]any{alSym("store"), alSym("i8"), alSym("bp"), 0, []any{alSym("trunc"), alSym("i8"), 1}},
															[]any{alSym("store"), alSym("i64"), alSym("bp"), 1, []any{alSym("sar"), alSym("pvw"), 3}},
															[]any{alSym("store"), alSym("i64"), alSym("ep"), 8, []any{alSym("+"), alSym("u"), 9}},
															[]any{alSym("set!"), alSym("vdone"), 1},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{alSym("=="), alSym("pvw"), 7},
																[]any{alSym("u<"), alSym("u"), alSym("cap")},
															},
															[]any{
																alSym("progn"),
																[]any{
																	alSym("store"),
																	alSym("i8"),
																	[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("m"), 24}},
																	alSym("u"),
																	[]any{alSym("trunc"), alSym("i8"), 0},
																},
																[]any{alSym("store"), alSym("i64"), alSym("ep"), 8, []any{alSym("+"), alSym("u"), 1}},
																[]any{alSym("set!"), alSym("vdone"), 1},
															},
															[]any{
																alSym("if"),
																[]any{alSym("=="), []any{alSym("and"), alSym("pvw"), 7}, 2},
																[]any{
																	alSym("let*"),
																	[]any{
																		[]any{alSym("so"), alSym("i64"), []any{alSym("-"), alSym("pvw"), 2}},
																		[]any{
																			alSym("sl"),
																			alSym("i64"),
																			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 8},
																		},
																	},
																	[]any{
																		alSym("if"),
																		[]any{
																			alSym("and"),
																			[]any{alSym("u<="), alSym("sl"), 56},
																			[]any{
																				alSym("u<="),
																				[]any{alSym("+"), []any{alSym("+"), alSym("u"), 13}, alSym("sl")},
																				alSym("cap"),
																			},
																		},
																		[]any{
																			alSym("let"),
																			[]any{
																				[]any{
																					alSym("bp"),
																					alSym("i64"),
																					[]any{alSym("+"), []any{alSym("+"), alSym("m"), 24}, alSym("u")},
																				},
																			},
																			[]any{
																				alSym("store"),
																				alSym("i8"),
																				[]any{alSym("i64->ptr"), alSym("bp")},
																				0,
																				[]any{alSym("trunc"), alSym("i8"), 3},
																			},
																			[]any{
																				alSym("store"),
																				alSym("i32"),
																				[]any{alSym("i64->ptr"), alSym("bp")},
																				1,
																				[]any{alSym("trunc"), alSym("i32"), alSym("sl")},
																			},
																			[]any{
																				alSym("let"),
																				[]any{
																					[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("bp"), 5}}},
																					[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("so"), 16}}},
																					[]any{alSym("k"), alSym("i64"), 0},
																				},
																				[]any{
																					alSym("while"),
																					[]any{alSym("<"), alSym("k"), alSym("sl")},
																					[]any{
																						alSym("store"),
																						alSym("i64"),
																						alSym("dp"),
																						alSym("k"),
																						[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("k")},
																					},
																					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
																				},
																			},
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				alSym("ep"),
																				8,
																				[]any{alSym("+"), []any{alSym("+"), alSym("u"), 5}, alSym("sl")},
																			},
																			[]any{alSym("set!"), alSym("vdone"), 1},
																		},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("=="), []any{alSym("and"), alSym("pvw"), 7}, 3},
																	[]any{
																		alSym("let*"),
																		[]any{
																			[]any{
																				alSym("ns"),
																				alSym("val"),
																				[]any{
																					alSym("load"),
																					alSym("val"),
																					[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("pvw"), 3}},
																					8,
																				},
																			},
																			[]any{alSym("no"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ns")}, 2}},
																			[]any{
																				alSym("nl"),
																				alSym("i64"),
																				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("no")}, 8},
																			},
																		},
																		[]any{
																			alSym("if"),
																			[]any{
																				alSym("and"),
																				[]any{alSym("u<="), alSym("nl"), 56},
																				[]any{
																					alSym("u<="),
																					[]any{alSym("+"), []any{alSym("+"), alSym("u"), 13}, alSym("nl")},
																					alSym("cap"),
																				},
																			},
																			[]any{
																				alSym("let"),
																				[]any{
																					[]any{
																						alSym("bp"),
																						alSym("i64"),
																						[]any{alSym("+"), []any{alSym("+"), alSym("m"), 24}, alSym("u")},
																					},
																				},
																				[]any{
																					alSym("store"),
																					alSym("i8"),
																					[]any{alSym("i64->ptr"), alSym("bp")},
																					0,
																					[]any{alSym("trunc"), alSym("i8"), 4},
																				},
																				[]any{
																					alSym("store"),
																					alSym("i32"),
																					[]any{alSym("i64->ptr"), alSym("bp")},
																					1,
																					[]any{alSym("trunc"), alSym("i32"), alSym("nl")},
																				},
																				[]any{
																					alSym("let"),
																					[]any{
																						[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("bp"), 5}}},
																						[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("no"), 16}}},
																						[]any{alSym("k"), alSym("i64"), 0},
																					},
																					[]any{
																						alSym("while"),
																						[]any{alSym("<"), alSym("k"), alSym("nl")},
																						[]any{
																							alSym("store"),
																							alSym("i64"),
																							alSym("dp"),
																							alSym("k"),
																							[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("k")},
																						},
																						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
																					},
																				},
																				[]any{
																					alSym("store"),
																					alSym("i64"),
																					alSym("ep"),
																					8,
																					[]any{alSym("+"), []any{alSym("+"), alSym("u"), 5}, alSym("nl")},
																				},
																				[]any{alSym("set!"), alSym("vdone"), 1},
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
												[]any{alSym("=="), alSym("vdone"), 0},
												[]any{
													alSym("progn"),
													[]any{alSym("call-void"), "rt_w2p_enc_val", alSym("est"), alSym("pv"), alSym("depth")},
													[]any{
														alSym("if"),
														[]any{
															alSym("=="),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
															0,
														},
														[]any{alSym("ret")},
													},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("and"), alSym("ew"), 7}, 5},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_w2p_enc_hnode", alSym("est"), alSym("el"), alSym("depth")},
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
													0,
												},
												[]any{alSym("ret")},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_enc_val",
			[]any{
				[]any{alSym("est"), alSym("i64")},
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("depth"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{alSym("slim"), alSym("i64"), []any{alSym("tc-load"), alSym("stack-limit")}},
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
							[]any{
								alSym("f"),
								alSym("i64"),
								[]any{
									alSym("-"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
										0,
									},
									1,
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
							0,
							alSym("f"),
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("f"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w2p_enc_abort", alSym("est"), 4},
								[]any{alSym("ret")},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("slim"), 0},
						[]any{alSym("u<="), []any{alSym("fp-get")}, alSym("slim")},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w2p_enc_abort", alSym("est"), 3},
						[]any{alSym("ret")},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
					0,
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("depth"), 256},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_w2p_enc_abort", alSym("est"), 0},
					[]any{alSym("ret")},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
							[]any{alSym("m"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 0}},
							[]any{alSym("u"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 8}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("u<="),
								[]any{alSym("+"), alSym("u"), 9},
								[]any{alSym("load"), alSym("i64"), alSym("ep"), 16},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("bp"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("m"), 24}, alSym("u")}},
									},
								},
								[]any{alSym("store"), alSym("i8"), alSym("bp"), 0, []any{alSym("trunc"), alSym("i8"), 1}},
								[]any{alSym("store"), alSym("i64"), alSym("bp"), 1, []any{alSym("sar"), alSym("w"), 3}},
								[]any{alSym("store"), alSym("i64"), alSym("ep"), 8, []any{alSym("+"), alSym("u"), 9}},
								[]any{alSym("ret")},
							},
						},
						[]any{alSym("call-void"), "rt_w2p_enc_u8", alSym("est"), 1},
						[]any{alSym("call-void"), "rt_w2p_enc_u64", alSym("est"), []any{alSym("sar"), alSym("w"), 3}},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("w"), 7},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
							[]any{alSym("m"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 0}},
							[]any{alSym("u"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 8}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("u"), []any{alSym("load"), alSym("i64"), alSym("ep"), 16}},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("m"), 24}},
									alSym("u"),
									[]any{alSym("trunc"), alSym("i8"), 0},
								},
								[]any{alSym("store"), alSym("i64"), alSym("ep"), 8, []any{alSym("+"), alSym("u"), 1}},
								[]any{alSym("ret")},
							},
						},
						[]any{alSym("call-void"), "rt_w2p_enc_u8", alSym("est"), 0},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("cur"), alSym("val"), alSym("v")},
							[]any{
								alSym("sb_fast"),
								alSym("b1"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
									[]any{alSym("<"), alSym("depth"), 256},
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("cp"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
									},
									[]any{alSym("hd"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 8}},
									[]any{alSym("tl"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 16}},
									[]any{alSym("hw"), alSym("i64"), []any{alSym("val->i64"), alSym("hd")}},
									[]any{alSym("htg"), alSym("i64"), []any{alSym("and"), alSym("hw"), 7}},
									[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
									[]any{alSym("m"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 0}},
									[]any{alSym("u"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 8}},
									[]any{alSym("cap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 16}},
									[]any{alSym("done"), alSym("i64"), 0},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("m"), 0}, []any{alSym("ret")}},
								[]any{
									alSym("if"),
									alSym("sb_fast"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("htg"), 0},
											[]any{alSym("u<="), []any{alSym("+"), alSym("u"), 10}, alSym("cap")},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("bp"),
													alSym("ptr"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("m"), 24}, alSym("u")}},
												},
											},
											[]any{alSym("store"), alSym("i8"), alSym("bp"), 0, []any{alSym("trunc"), alSym("i8"), 5}},
											[]any{alSym("store"), alSym("i8"), alSym("bp"), 1, []any{alSym("trunc"), alSym("i8"), 1}},
											[]any{alSym("store"), alSym("i64"), alSym("bp"), 2, []any{alSym("sar"), alSym("hw"), 3}},
											[]any{alSym("store"), alSym("i64"), alSym("ep"), 8, []any{alSym("+"), alSym("u"), 10}},
											[]any{alSym("set!"), alSym("done"), 1},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("=="), alSym("hw"), 7},
												[]any{alSym("u<="), []any{alSym("+"), alSym("u"), 2}, alSym("cap")},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("bp"),
														alSym("ptr"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("m"), 24}, alSym("u")}},
													},
												},
												[]any{alSym("store"), alSym("i8"), alSym("bp"), 0, []any{alSym("trunc"), alSym("i8"), 5}},
												[]any{alSym("store"), alSym("i8"), alSym("bp"), 1, []any{alSym("trunc"), alSym("i8"), 0}},
												[]any{alSym("store"), alSym("i64"), alSym("ep"), 8, []any{alSym("+"), alSym("u"), 2}},
												[]any{alSym("set!"), alSym("done"), 1},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("htg"), 3},
												[]any{
													alSym("let*"),
													[]any{
														[]any{
															alSym("ns"),
															alSym("val"),
															[]any{
																alSym("load"),
																alSym("val"),
																[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("hw"), 3}},
																8,
															},
														},
														[]any{alSym("no"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ns")}, 2}},
														[]any{
															alSym("nl"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("no")}, 8},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("u<="), alSym("nl"), 56},
															[]any{
																alSym("u<="),
																[]any{alSym("+"), []any{alSym("+"), alSym("u"), 14}, alSym("nl")},
																alSym("cap"),
															},
														},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("bp"),
																	alSym("i64"),
																	[]any{alSym("+"), []any{alSym("+"), alSym("m"), 24}, alSym("u")},
																},
															},
															[]any{
																alSym("store"),
																alSym("i8"),
																[]any{alSym("i64->ptr"), alSym("bp")},
																0,
																[]any{alSym("trunc"), alSym("i8"), 5},
															},
															[]any{
																alSym("store"),
																alSym("i8"),
																[]any{alSym("i64->ptr"), alSym("bp")},
																1,
																[]any{alSym("trunc"), alSym("i8"), 4},
															},
															[]any{
																alSym("store"),
																alSym("i32"),
																[]any{alSym("i64->ptr"), alSym("bp")},
																2,
																[]any{alSym("trunc"), alSym("i32"), alSym("nl")},
															},
															[]any{
																alSym("let"),
																[]any{
																	[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("bp"), 6}}},
																	[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("no"), 16}}},
																	[]any{alSym("k"), alSym("i64"), 0},
																},
																[]any{
																	alSym("while"),
																	[]any{alSym("<"), alSym("k"), alSym("nl")},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		alSym("dp"),
																		alSym("k"),
																		[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("k")},
																	},
																	[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
																},
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																alSym("ep"),
																8,
																[]any{alSym("+"), []any{alSym("+"), alSym("u"), 6}, alSym("nl")},
															},
															[]any{alSym("set!"), alSym("done"), 1},
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("htg"), 2},
													[]any{
														alSym("let*"),
														[]any{
															[]any{alSym("so"), alSym("i64"), []any{alSym("-"), alSym("hw"), 2}},
															[]any{
																alSym("sl"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 8},
															},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{alSym("u<="), alSym("sl"), 56},
																[]any{
																	alSym("u<="),
																	[]any{alSym("+"), []any{alSym("+"), alSym("u"), 14}, alSym("sl")},
																	alSym("cap"),
																},
															},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("bp"),
																		alSym("i64"),
																		[]any{alSym("+"), []any{alSym("+"), alSym("m"), 24}, alSym("u")},
																	},
																},
																[]any{
																	alSym("store"),
																	alSym("i8"),
																	[]any{alSym("i64->ptr"), alSym("bp")},
																	0,
																	[]any{alSym("trunc"), alSym("i8"), 5},
																},
																[]any{
																	alSym("store"),
																	alSym("i8"),
																	[]any{alSym("i64->ptr"), alSym("bp")},
																	1,
																	[]any{alSym("trunc"), alSym("i8"), 3},
																},
																[]any{
																	alSym("store"),
																	alSym("i32"),
																	[]any{alSym("i64->ptr"), alSym("bp")},
																	2,
																	[]any{alSym("trunc"), alSym("i32"), alSym("sl")},
																},
																[]any{
																	alSym("let"),
																	[]any{
																		[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("bp"), 6}}},
																		[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("so"), 16}}},
																		[]any{alSym("k"), alSym("i64"), 0},
																	},
																	[]any{
																		alSym("while"),
																		[]any{alSym("<"), alSym("k"), alSym("sl")},
																		[]any{
																			alSym("store"),
																			alSym("i64"),
																			alSym("dp"),
																			alSym("k"),
																			[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("k")},
																		},
																		[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
																	},
																},
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	alSym("ep"),
																	8,
																	[]any{alSym("+"), []any{alSym("+"), alSym("u"), 6}, alSym("sl")},
																},
																[]any{alSym("set!"), alSym("done"), 1},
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
									[]any{alSym("=="), alSym("done"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym("u<"), alSym("u"), alSym("cap")},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i8"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("m"), 24}},
													alSym("u"),
													[]any{alSym("trunc"), alSym("i8"), 5},
												},
												[]any{alSym("store"), alSym("i64"), alSym("ep"), 8, []any{alSym("+"), alSym("u"), 1}},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("call-void"), "rt_w2p_enc_u8", alSym("est"), 5},
												[]any{
													alSym("if"),
													[]any{
														alSym("=="),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
														0,
													},
													[]any{alSym("ret")},
												},
											},
										},
										[]any{
											alSym("call-void"),
											"rt_w2p_enc_val",
											alSym("est"),
											alSym("hd"),
											[]any{alSym("+"), alSym("depth"), 1},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
												0,
											},
											[]any{alSym("ret")},
										},
									},
								},
								[]any{alSym("set!"), alSym("cur"), alSym("tl")},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("cw"), alSym("i64"), []any{alSym("val->i64"), alSym("cur")}},
								[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
								[]any{alSym("m"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 0}},
								[]any{alSym("u"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 8}},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("m"), 0}, []any{alSym("ret")}},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									alSym("sb_fast"),
									[]any{alSym("=="), alSym("cw"), 7},
									[]any{alSym("u<"), alSym("u"), []any{alSym("load"), alSym("i64"), alSym("ep"), 16}},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("m"), 24}},
										alSym("u"),
										[]any{alSym("trunc"), alSym("i8"), 0},
									},
									[]any{alSym("store"), alSym("i64"), alSym("ep"), 8, []any{alSym("+"), alSym("u"), 1}},
									[]any{alSym("ret")},
								},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_w2p_enc_val",
							alSym("est"),
							alSym("cur"),
							[]any{alSym("+"), alSym("depth"), 1},
						},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 3},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("ns"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 3}},
									8,
								},
							},
							[]any{alSym("no"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ns")}, 2}},
							[]any{
								alSym("nl"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("no")}, 8},
							},
							[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
							[]any{alSym("m"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 0}},
							[]any{alSym("u"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 8}},
							[]any{alSym("need"), alSym("i64"), []any{alSym("+"), 5, alSym("nl")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("m"), 0},
								[]any{
									alSym("u>"),
									[]any{alSym("+"), alSym("u"), alSym("need")},
									[]any{alSym("load"), alSym("i64"), alSym("ep"), 16},
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w2p_enc_reserve", alSym("est"), alSym("need")},
								[]any{
									alSym("set!"),
									alSym("m"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("m"), 0}, []any{alSym("ret")}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("bp"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("+"), alSym("m"), 24}, alSym("u")},
								},
								[]any{
									alSym("cap2"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 16},
								},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("bp")},
								0,
								[]any{alSym("trunc"), alSym("i8"), 4},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("bp")},
								1,
								[]any{alSym("trunc"), alSym("i32"), alSym("nl")},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("<"), alSym("nl"), 64},
									[]any{
										alSym("u<="),
										[]any{alSym("+"), []any{alSym("+"), alSym("u"), alSym("need")}, 8},
										alSym("cap2"),
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("bp"), 5}}},
										[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("no"), 16}}},
										[]any{alSym("k"), alSym("i64"), 0},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("k"), alSym("nl")},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("dp"),
											alSym("k"),
											[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("k")},
										},
										[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
									},
								},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bp"), 5}},
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("no"), 16}},
									alSym("nl"),
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("est")},
								8,
								[]any{alSym("+"), alSym("u"), alSym("need")},
							},
							[]any{alSym("ret")},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 2},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("w"), 2}},
							[]any{
								alSym("slen"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
							},
							[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("ep"), 24}, 0},
								[]any{alSym("u>="), alSym("slen"), 4096},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w2p_enc_str", alSym("est"), alSym("v")},
								[]any{alSym("ret")},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("m"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 0}},
								[]any{alSym("u"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 8}},
								[]any{alSym("need"), alSym("i64"), []any{alSym("+"), 5, alSym("slen")}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("m"), 0},
									[]any{
										alSym("u>"),
										[]any{alSym("+"), alSym("u"), alSym("need")},
										[]any{alSym("load"), alSym("i64"), alSym("ep"), 16},
									},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w2p_enc_reserve", alSym("est"), alSym("need")},
									[]any{
										alSym("set!"),
										alSym("m"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("m"), 0}, []any{alSym("ret")}},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("bp"),
										alSym("i64"),
										[]any{alSym("+"), []any{alSym("+"), alSym("m"), 24}, alSym("u")},
									},
									[]any{
										alSym("src"),
										alSym("i64"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 2}, 16},
									},
									[]any{
										alSym("cap2"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 16},
									},
								},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("bp")},
									0,
									[]any{alSym("trunc"), alSym("i8"), 3},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), alSym("bp")},
									1,
									[]any{alSym("trunc"), alSym("i32"), alSym("slen")},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("<"), alSym("slen"), 64},
										[]any{
											alSym("u<="),
											[]any{alSym("+"), []any{alSym("+"), alSym("u"), alSym("need")}, 8},
											alSym("cap2"),
										},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("bp"), 5}}},
											[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("src")}},
											[]any{alSym("k"), alSym("i64"), 0},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("k"), alSym("slen")},
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("dp"),
												alSym("k"),
												[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("k")},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
										},
									},
									[]any{
										alSym("memcpy"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bp"), 5}},
										[]any{alSym("i64->ptr"), alSym("src")},
										alSym("slen"),
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("est")},
									8,
									[]any{alSym("+"), alSym("u"), alSym("need")},
								},
								[]any{alSym("ret")},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("hdr"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
							},
							[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 104},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("n"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
											8,
										},
									},
									[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
									[]any{alSym("m"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 0}},
									[]any{alSym("u"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 8}},
									[]any{
										alSym("sb_fast"),
										alSym("b1"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
											[]any{alSym("<"), alSym("depth"), 256},
										},
									},
									[]any{alSym("i"), alSym("i64"), 0},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("u<="),
										[]any{alSym("+"), alSym("u"), 5},
										[]any{alSym("load"), alSym("i64"), alSym("ep"), 16},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("bp"),
												alSym("ptr"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("m"), 24}, alSym("u")}},
											},
										},
										[]any{alSym("store"), alSym("i8"), alSym("bp"), 0, []any{alSym("trunc"), alSym("i8"), 6}},
										[]any{
											alSym("store"),
											alSym("i32"),
											alSym("bp"),
											1,
											[]any{alSym("trunc"), alSym("i32"), alSym("n")},
										},
										[]any{alSym("store"), alSym("i64"), alSym("ep"), 8, []any{alSym("+"), alSym("u"), 5}},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w2p_enc_u8", alSym("est"), 6},
										[]any{alSym("call-void"), "rt_w2p_enc_u32", alSym("est"), alSym("n")},
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
												0,
											},
											[]any{alSym("ret")},
										},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("n")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("el"),
												alSym("val"),
												[]any{
													alSym("loadx"),
													alSym("val"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
													alSym("i"),
													8,
													16,
												},
											},
											[]any{alSym("ew"), alSym("i64"), []any{alSym("val->i64"), alSym("el")}},
											[]any{alSym("etg"), alSym("i64"), []any{alSym("and"), alSym("ew"), 7}},
											[]any{alSym("ep2"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
											[]any{alSym("m2"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep2"), 0}},
											[]any{alSym("u2"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep2"), 8}},
											[]any{alSym("cap2"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep2"), 16}},
											[]any{alSym("done"), alSym("i64"), 0},
										},
										[]any{alSym("if"), []any{alSym("=="), alSym("m2"), 0}, []any{alSym("ret")}},
										[]any{
											alSym("if"),
											alSym("sb_fast"),
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("=="), alSym("etg"), 0},
													[]any{alSym("u<="), []any{alSym("+"), alSym("u2"), 9}, alSym("cap2")},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("bp2"),
															alSym("ptr"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("m2"), 24}, alSym("u2")}},
														},
													},
													[]any{alSym("store"), alSym("i8"), alSym("bp2"), 0, []any{alSym("trunc"), alSym("i8"), 1}},
													[]any{alSym("store"), alSym("i64"), alSym("bp2"), 1, []any{alSym("sar"), alSym("ew"), 3}},
													[]any{alSym("store"), alSym("i64"), alSym("ep2"), 8, []any{alSym("+"), alSym("u2"), 9}},
													[]any{alSym("set!"), alSym("done"), 1},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("=="), alSym("ew"), 7},
														[]any{alSym("u<"), alSym("u2"), alSym("cap2")},
													},
													[]any{
														alSym("progn"),
														[]any{
															alSym("store"),
															alSym("i8"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("m2"), 24}},
															alSym("u2"),
															[]any{alSym("trunc"), alSym("i8"), 0},
														},
														[]any{alSym("store"), alSym("i64"), alSym("ep2"), 8, []any{alSym("+"), alSym("u2"), 1}},
														[]any{alSym("set!"), alSym("done"), 1},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("etg"), 3},
														[]any{
															alSym("let*"),
															[]any{
																[]any{
																	alSym("ns"),
																	alSym("val"),
																	[]any{
																		alSym("load"),
																		alSym("val"),
																		[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ew"), 3}},
																		8,
																	},
																},
																[]any{alSym("no"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ns")}, 2}},
																[]any{
																	alSym("nl"),
																	alSym("i64"),
																	[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("no")}, 8},
																},
															},
															[]any{
																alSym("if"),
																[]any{
																	alSym("and"),
																	[]any{alSym("u<="), alSym("nl"), 56},
																	[]any{
																		alSym("u<="),
																		[]any{alSym("+"), []any{alSym("+"), alSym("u2"), 13}, alSym("nl")},
																		alSym("cap2"),
																	},
																},
																[]any{
																	alSym("let"),
																	[]any{
																		[]any{
																			alSym("bp2"),
																			alSym("i64"),
																			[]any{alSym("+"), []any{alSym("+"), alSym("m2"), 24}, alSym("u2")},
																		},
																	},
																	[]any{
																		alSym("store"),
																		alSym("i8"),
																		[]any{alSym("i64->ptr"), alSym("bp2")},
																		0,
																		[]any{alSym("trunc"), alSym("i8"), 4},
																	},
																	[]any{
																		alSym("store"),
																		alSym("i32"),
																		[]any{alSym("i64->ptr"), alSym("bp2")},
																		1,
																		[]any{alSym("trunc"), alSym("i32"), alSym("nl")},
																	},
																	[]any{
																		alSym("let"),
																		[]any{
																			[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("bp2"), 5}}},
																			[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("no"), 16}}},
																			[]any{alSym("k"), alSym("i64"), 0},
																		},
																		[]any{
																			alSym("while"),
																			[]any{alSym("<"), alSym("k"), alSym("nl")},
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				alSym("dp"),
																				alSym("k"),
																				[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("k")},
																			},
																			[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
																		},
																	},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		alSym("ep2"),
																		8,
																		[]any{alSym("+"), []any{alSym("+"), alSym("u2"), 5}, alSym("nl")},
																	},
																	[]any{alSym("set!"), alSym("done"), 1},
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("etg"), 2},
															[]any{
																alSym("let*"),
																[]any{
																	[]any{alSym("so"), alSym("i64"), []any{alSym("-"), alSym("ew"), 2}},
																	[]any{
																		alSym("sl"),
																		alSym("i64"),
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 8},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{
																		alSym("and"),
																		[]any{alSym("u<="), alSym("sl"), 56},
																		[]any{
																			alSym("u<="),
																			[]any{alSym("+"), []any{alSym("+"), alSym("u2"), 13}, alSym("sl")},
																			alSym("cap2"),
																		},
																	},
																	[]any{
																		alSym("let"),
																		[]any{
																			[]any{
																				alSym("bp2"),
																				alSym("i64"),
																				[]any{alSym("+"), []any{alSym("+"), alSym("m2"), 24}, alSym("u2")},
																			},
																		},
																		[]any{
																			alSym("store"),
																			alSym("i8"),
																			[]any{alSym("i64->ptr"), alSym("bp2")},
																			0,
																			[]any{alSym("trunc"), alSym("i8"), 3},
																		},
																		[]any{
																			alSym("store"),
																			alSym("i32"),
																			[]any{alSym("i64->ptr"), alSym("bp2")},
																			1,
																			[]any{alSym("trunc"), alSym("i32"), alSym("sl")},
																		},
																		[]any{
																			alSym("let"),
																			[]any{
																				[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("bp2"), 5}}},
																				[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("so"), 16}}},
																				[]any{alSym("k"), alSym("i64"), 0},
																			},
																			[]any{
																				alSym("while"),
																				[]any{alSym("<"), alSym("k"), alSym("sl")},
																				[]any{
																					alSym("store"),
																					alSym("i64"),
																					alSym("dp"),
																					alSym("k"),
																					[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("k")},
																				},
																				[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
																			},
																		},
																		[]any{
																			alSym("store"),
																			alSym("i64"),
																			alSym("ep2"),
																			8,
																			[]any{alSym("+"), []any{alSym("+"), alSym("u2"), 5}, alSym("sl")},
																		},
																		[]any{alSym("set!"), alSym("done"), 1},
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
											[]any{alSym("=="), alSym("done"), 0},
											[]any{
												alSym("progn"),
												[]any{
													alSym("call-void"),
													"rt_w2p_enc_val",
													alSym("est"),
													alSym("el"),
													[]any{alSym("+"), alSym("depth"), 1},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("=="),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
														0,
													},
													[]any{alSym("ret")},
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{alSym("ret")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 168},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("cnt"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
											8,
										},
									},
									[]any{
										alSym("root"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
											16,
										},
									},
									[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
									[]any{alSym("m"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 0}},
									[]any{alSym("u"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 8}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("u<="),
										[]any{alSym("+"), alSym("u"), 5},
										[]any{alSym("load"), alSym("i64"), alSym("ep"), 16},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("bp"),
												alSym("ptr"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("m"), 24}, alSym("u")}},
											},
										},
										[]any{alSym("store"), alSym("i8"), alSym("bp"), 0, []any{alSym("trunc"), alSym("i8"), 7}},
										[]any{
											alSym("store"),
											alSym("i32"),
											alSym("bp"),
											1,
											[]any{alSym("trunc"), alSym("i32"), alSym("cnt")},
										},
										[]any{alSym("store"), alSym("i64"), alSym("ep"), 8, []any{alSym("+"), alSym("u"), 5}},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w2p_enc_u8", alSym("est"), 7},
										[]any{alSym("call-void"), "rt_w2p_enc_u32", alSym("est"), alSym("cnt")},
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
												0,
											},
											[]any{alSym("ret")},
										},
									},
								},
								[]any{
									alSym("call-void"),
									"rt_w2p_enc_hnode",
									alSym("est"),
									alSym("root"),
									[]any{alSym("+"), alSym("depth"), 1},
								},
								[]any{alSym("ret")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 72}, []any{alSym("=="), alSym("sub"), 216}},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("raw0"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
											8,
										},
									},
									[]any{
										alSym("op"),
										alSym("i64"),
										[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 72}, 8, 11},
									},
									[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
									[]any{
										alSym("raw_v"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("=="), alSym("sub"), 72},
												[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("ep"), 24}, 1},
												[]any{alSym("=="), []any{alSym("shr"), alSym("raw0"), 32}, 0},
											},
											[]any{
												alSym("or"),
												alSym("raw0"),
												[]any{
													alSym("shl"),
													[]any{
														alSym("load-acq"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
														0,
													},
													32,
												},
											},
											alSym("raw0"),
										},
									},
									[]any{alSym("m"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 0}},
									[]any{alSym("u"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep"), 8}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("u<="),
										[]any{alSym("+"), alSym("u"), 9},
										[]any{alSym("load"), alSym("i64"), alSym("ep"), 16},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("bp"),
												alSym("ptr"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("m"), 24}, alSym("u")}},
											},
										},
										[]any{
											alSym("store"),
											alSym("i8"),
											alSym("bp"),
											0,
											[]any{alSym("trunc"), alSym("i8"), alSym("op")},
										},
										[]any{alSym("store"), alSym("i64"), alSym("bp"), 1, alSym("raw_v")},
										[]any{alSym("store"), alSym("i64"), alSym("ep"), 8, []any{alSym("+"), alSym("u"), 9}},
										[]any{alSym("ret")},
									},
								},
								[]any{alSym("call-void"), "rt_w2p_enc_u8", alSym("est"), alSym("op")},
								[]any{alSym("call-void"), "rt_w2p_enc_u64", alSym("est"), alSym("raw_v")},
								[]any{alSym("ret")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 136}, []any{alSym("=="), alSym("sub"), 56}},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("n"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
											8,
										},
									},
								},
								[]any{
									alSym("call-void"),
									"rt_w2p_enc_u8",
									alSym("est"),
									[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 136}, 12, 21},
								},
								[]any{alSym("call-void"), "rt_w2p_enc_u32", alSym("est"), alSym("n")},
								[]any{
									alSym("call-void"),
									"rt_w2p_enc_bytes",
									alSym("est"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}, 16},
									[]any{alSym("shl"), alSym("n"), 3},
								},
								[]any{alSym("ret")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 88}, []any{alSym("=="), alSym("sub"), 184}},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("n"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
											8,
										},
									},
								},
								[]any{
									alSym("call-void"),
									"rt_w2p_enc_u8",
									alSym("est"),
									[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 88}, 16, 17},
								},
								[]any{alSym("call-void"), "rt_w2p_enc_u32", alSym("est"), alSym("n")},
								[]any{
									alSym("call-void"),
									"rt_w2p_enc_bytes",
									alSym("est"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}, 16},
									[]any{alSym("shl"), alSym("n"), 2},
								},
								[]any{alSym("ret")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 248},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("n"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
											8,
										},
									},
								},
								[]any{alSym("call-void"), "rt_w2p_enc_u8", alSym("est"), 18},
								[]any{alSym("call-void"), "rt_w2p_enc_u32", alSym("est"), alSym("n")},
								[]any{
									alSym("call-void"),
									"rt_w2p_enc_bytes",
									alSym("est"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}, 16},
									alSym("n"),
								},
								[]any{alSym("ret")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 120}, []any{alSym("=="), alSym("sub"), 152}},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("nf"),
										alSym("i64"),
										[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 16}, 3},
									},
									[]any{
										alSym("tval"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
											8,
										},
									},
								},
								[]any{
									alSym("call-void"),
									"rt_w2p_enc_u8",
									alSym("est"),
									[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 120}, 13, 14},
								},
								[]any{alSym("call-void"), "rt_w2p_enc_u32", alSym("est"), alSym("nf")},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
										0,
									},
									[]any{alSym("ret")},
								},
								[]any{
									alSym("call-void"),
									"rt_w2p_enc_val",
									alSym("est"),
									alSym("tval"),
									[]any{alSym("+"), alSym("depth"), 1},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
										0,
									},
									[]any{alSym("ret")},
								},
								[]any{
									alSym("call-void"),
									"rt_w2p_enc_bytes",
									alSym("est"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}, 16},
									[]any{alSym("shl"), alSym("nf"), 3},
								},
								[]any{alSym("ret")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 200},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("op2"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}},
									[]any{alSym("bstr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("op2"), 8}},
									[]any{alSym("off"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op2"), 16}},
									[]any{alSym("slen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op2"), 24}},
								},
								[]any{alSym("call-void"), "rt_w2p_enc_u8", alSym("est"), 15},
								[]any{alSym("call-void"), "rt_w2p_enc_u32", alSym("est"), alSym("slen")},
								[]any{
									alSym("call-void"),
									"rt_w2p_enc_bytes",
									alSym("est"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2}, 16},
										alSym("off"),
									},
									alSym("slen"),
								},
								[]any{alSym("ret")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 176},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("is_rem"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 24},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("is_rem"), 1},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w2p_enc_abort", alSym("est"), 0},
										[]any{alSym("ret")},
									},
								},
								[]any{alSym("call-void"), "rt_w2p_enc_reserve", alSym("est"), 9},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
										0,
									},
									[]any{alSym("ret")},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("pend"),
											alSym("i64"),
											[]any{
												alSym("load-acq"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
												16,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("pend"), 0},
											[]any{alSym("!="), alSym("pend"), 1},
											[]any{alSym("!="), alSym("pend"), 2},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store-rel"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pend"), 64}},
												0,
												1,
											},
											[]any{
												alSym("xadd"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pend"), 56}},
												0,
												1,
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("m_cur"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("m_cur"), 0},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("m_cur")},
														16,
														[]any{
															alSym("or"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m_cur")}, 16},
															[]any{alSym("shl"), 1, 60},
														},
													},
												},
											},
										},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("fslot"),
												alSym("val"),
												[]any{
													alSym("load"),
													alSym("val"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
													8,
												},
											},
										},
										[]any{alSym("call-void"), "rt_w2p_enc_u8", alSym("est"), 19},
										[]any{alSym("call-void"), "rt_w2p_enc_u64", alSym("est"), alSym("pend")},
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
												0,
											},
											[]any{alSym("ret")},
										},
										[]any{
											alSym("call-void"),
											"rt_w2p_enc_val",
											alSym("est"),
											alSym("fslot"),
											[]any{alSym("+"), alSym("depth"), 1},
										},
										[]any{alSym("ret")},
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 6},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 6}}},
							[]any{alSym("sign"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 8}},
							[]any{alSym("nl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 16}},
						},
						[]any{alSym("call-void"), "rt_w2p_enc_u8", alSym("est"), 2},
						[]any{alSym("call-void"), "rt_w2p_enc_u64", alSym("est"), alSym("sign")},
						[]any{alSym("call-void"), "rt_w2p_enc_u32", alSym("est"), alSym("nl")},
						[]any{
							alSym("call-void"),
							"rt_w2p_enc_bytes",
							alSym("est"),
							[]any{alSym("+"), []any{alSym("-"), alSym("w"), 6}, 24},
							[]any{alSym("shl"), alSym("nl"), 2},
						},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 4},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("is_rem"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 24},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("is_rem"), 1},
								[]any{
									alSym("!="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 48},
									0,
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w2p_enc_abort", alSym("est"), 0},
								[]any{alSym("ret")},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 4}}},
								[]any{alSym("fn_p"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 8}},
								[]any{alSym("ar"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 16}},
								[]any{alSym("nenv"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 24}},
								[]any{alSym("sv"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 32}},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{alSym("call-void"), "rt_w2p_enc_u8", alSym("est"), 20},
							[]any{alSym("call-void"), "rt_w2p_enc_u64", alSym("est"), alSym("fn_p")},
							[]any{alSym("call-void"), "rt_w2p_enc_u64", alSym("est"), alSym("ar")},
							[]any{alSym("call-void"), "rt_w2p_enc_u32", alSym("est"), alSym("nenv")},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
									0,
								},
								[]any{alSym("ret")},
							},
							[]any{
								alSym("call-void"),
								"rt_w2p_enc_val",
								alSym("est"),
								alSym("sv"),
								[]any{alSym("+"), alSym("depth"), 1},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
									0,
								},
								[]any{alSym("ret")},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("nenv")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("ev"),
											alSym("val"),
											[]any{
												alSym("loadx"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 4}},
												alSym("i"),
												8,
												40,
											},
										},
									},
									[]any{
										alSym("call-void"),
										"rt_w2p_enc_val",
										alSym("est"),
										alSym("ev"),
										[]any{alSym("+"), alSym("depth"), 1},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("est")}, 0},
											0,
										},
										[]any{alSym("ret")},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{alSym("ret")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_w2p_enc_abort", alSym("est"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_encode_impl",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("is_remote"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("msg"), alSym("i64"), []any{alSym("call"), "rt_w2p_msg_alloc", 0}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("msg"), 0}, []any{alSym("ret"), 0, 2}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("est"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 56}}},
						[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
					},
					[]any{alSym("store"), alSym("i64"), alSym("ep"), 0, alSym("msg")},
					[]any{alSym("store"), alSym("i64"), alSym("ep"), 8, 0},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("ep"),
						16,
						[]any{
							alSym("-"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 8},
							24,
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("ep"),
						24,
						[]any{alSym("and"), alSym("is_remote"), 255},
					},
					[]any{alSym("store"), alSym("i64"), alSym("ep"), 32, 1},
					[]any{alSym("store"), alSym("i64"), alSym("ep"), 40, 0},
					[]any{alSym("store"), alSym("i64"), alSym("ep"), 48, []any{alSym("shr"), alSym("is_remote"), 8}},
					[]any{alSym("call-void"), "rt_w2p_enc_val", alSym("est"), alSym("v"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ep2"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
							[]any{alSym("fmsg"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep2"), 0}},
							[]any{alSym("used"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep2"), 8}},
							[]any{alSym("ek"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ep2"), 40}},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("fmsg"), 0}, []any{alSym("ret"), 0, alSym("ek")}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("old_fl"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fmsg")}, 16},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("fmsg")},
								16,
								[]any{
									alSym("or"),
									[]any{alSym("and"), alSym("old_fl"), []any{alSym("shl"), 1, 60}},
									alSym("used"),
								},
							},
							[]any{alSym("ret"), alSym("fmsg"), 0},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_wire_encode_status",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("is_remote"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("fmsg"), alSym("i64")}, []any{alSym("ek"), alSym("i64")}},
				[]any{alSym("call"), "rt_w2p_encode_impl", alSym("v"), alSym("is_remote")},
				[]any{
					alSym("ret"),
					alSym("fmsg"),
					[]any{alSym("if"), []any{alSym("!="), alSym("fmsg"), 0}, 1, 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_wire_encode",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("is_remote"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("fmsg"), alSym("i64")}, []any{alSym("ek"), alSym("i64")}},
				[]any{alSym("call"), "rt_w2p_encode_impl", alSym("v"), alSym("is_remote")},
				[]any{alSym("if"), []any{alSym("!="), alSym("fmsg"), 0}, []any{alSym("ret"), alSym("fmsg")}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ek"), 1},
					[]any{alSym("call-void"), "rt_prim_oob"},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ek"), 2},
						[]any{alSym("call-void"), "rt_gc_oom"},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("ek"), 3},
							[]any{alSym("call-void"), "rt_sb_stack_err"},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("ek"), 4},
								[]any{alSym("call-void"), "rt_sandbox_fuel_err"},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_unser"}},
							},
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_dec_fail",
			[]any{[]any{alSym("cst"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cst")}}},
				[]any{alSym("store"), alSym("i64"), alSym("cp"), 16, 0},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("cp"), 24}, 0},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_msg_err"}},
				},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_dec_val",
			[]any{[]any{alSym("cst"), alSym("i64")}, []any{alSym("depth"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("depth"), 256},
				[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("call-void"), "rt_w1s_sb_tick"},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cst")}},
					[]any{alSym("cur"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 0}},
					[]any{alSym("end"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 8}},
					[]any{alSym("is_rem"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 24}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("cur"), alSym("end")},
					[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("op"),
							alSym("i64"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
							},
						},
					},
					[]any{alSym("set!"), alSym("cur"), []any{alSym("+"), alSym("cur"), 1}},
					[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, alSym("cur")},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("op"), 1},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 8}, alSym("end")},
								[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("xv"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
								},
								[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, []any{alSym("+"), alSym("cur"), 8}},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("sar"), []any{alSym("shl"), alSym("xv"), 3}, 3}, alSym("xv")},
									[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("xv"), 3}}},
							},
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("op"), 0}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("op"), 5},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("rlst"), alSym("val"), []any{nil}},
								[]any{alSym("cont"), alSym("i64"), 1},
								[]any{
									alSym("sb_fast"),
									alSym("b1"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
										[]any{alSym("<"), alSym("depth"), 256},
									},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("!="), alSym("cont"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("el"), alSym("val"), []any{nil}},
										[]any{
											alSym("c0"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 0},
										},
										[]any{
											alSym("e0"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 8},
										},
										[]any{alSym("fast"), alSym("i64"), 0},
									},
									[]any{
										alSym("if"),
										[]any{alSym("and"), alSym("sb_fast"), []any{alSym("u<"), alSym("c0"), alSym("e0")}},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("eop"),
													alSym("i64"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("c0")}, 0},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("eop"), 0},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("cst")},
														0,
														[]any{alSym("+"), alSym("c0"), 1},
													},
													[]any{alSym("set!"), alSym("fast"), 1},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("=="), alSym("eop"), 1},
														[]any{alSym("u<="), []any{alSym("+"), alSym("c0"), 9}, alSym("e0")},
													},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("xv"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c0")}, 1},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), []any{alSym("sar"), []any{alSym("shl"), alSym("xv"), 3}, 3}, alSym("xv")},
															[]any{
																alSym("progn"),
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), alSym("cst")},
																	0,
																	[]any{alSym("+"), alSym("c0"), 9},
																},
																[]any{alSym("set!"), alSym("el"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("xv"), 3}}},
																[]any{alSym("set!"), alSym("fast"), 1},
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("=="), alSym("eop"), 4},
															[]any{alSym("u<="), []any{alSym("+"), alSym("c0"), 5}, alSym("e0")},
														},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("slen"),
																	alSym("i64"),
																	[]any{
																		alSym("zext"),
																		alSym("i64"),
																		[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("c0")}, 1},
																	},
																},
																[]any{alSym("p0"), alSym("i64"), []any{alSym("+"), alSym("c0"), 5}},
															},
															[]any{
																alSym("if"),
																[]any{
																	alSym("and"),
																	[]any{alSym("u<="), alSym("slen"), 4096},
																	[]any{alSym("u<="), []any{alSym("+"), alSym("p0"), alSym("slen")}, alSym("e0")},
																},
																[]any{
																	alSym("progn"),
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), alSym("cst")},
																		0,
																		[]any{alSym("+"), alSym("p0"), alSym("slen")},
																	},
																	[]any{
																		alSym("set!"),
																		alSym("el"),
																		[]any{alSym("call"), "rt_intern_buf_ptr", alSym("p0"), alSym("slen")},
																	},
																	[]any{alSym("set!"), alSym("fast"), 1},
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{alSym("=="), alSym("eop"), 3},
																[]any{alSym("u<="), []any{alSym("+"), alSym("c0"), 5}, alSym("e0")},
															},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("slen"),
																		alSym("i64"),
																		[]any{
																			alSym("zext"),
																			alSym("i64"),
																			[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("c0")}, 1},
																		},
																	},
																	[]any{alSym("p0"), alSym("i64"), []any{alSym("+"), alSym("c0"), 5}},
																},
																[]any{
																	alSym("if"),
																	[]any{
																		alSym("and"),
																		[]any{alSym("u<="), alSym("slen"), 67108864},
																		[]any{alSym("u<="), []any{alSym("+"), alSym("p0"), alSym("slen")}, alSym("e0")},
																	},
																	[]any{
																		alSym("progn"),
																		[]any{
																			alSym("store"),
																			alSym("i64"),
																			[]any{alSym("i64->ptr"), alSym("cst")},
																			0,
																			[]any{alSym("+"), alSym("p0"), alSym("slen")},
																		},
																		[]any{
																			alSym("set!"),
																			alSym("el"),
																			[]any{alSym("call"), "rt_w1s_str_from_buf", alSym("p0"), alSym("slen")},
																		},
																		[]any{alSym("set!"), alSym("fast"), 1},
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
										[]any{alSym("=="), alSym("fast"), 0},
										[]any{
											alSym("progn"),
											[]any{
												alSym("set!"),
												alSym("el"),
												[]any{alSym("call"), "rt_w2p_dec_val", alSym("cst"), []any{alSym("+"), alSym("depth"), 1}},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 16},
													0,
												},
												[]any{alSym("ret"), []any{nil}},
											},
										},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("hp0"), alSym("i64"), []any{alSym("hp-get")}},
											[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("hp0"), 24}},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("u>="), alSym("nxt"), alSym("hp0")},
												[]any{alSym("u<="), alSym("nxt"), []any{alSym("hl-get")}},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("hp0")}}},
												[]any{alSym("hp-set"), alSym("nxt")},
												[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 6152},
												[]any{alSym("store"), alSym("val"), alSym("pp"), 8, alSym("el")},
												[]any{alSym("store"), alSym("val"), alSym("pp"), 16, alSym("rlst")},
												[]any{
													alSym("set!"),
													alSym("rlst"),
													[]any{alSym("i64->val"), []any{alSym("or"), alSym("hp0"), 1}},
												},
											},
											[]any{
												alSym("set!"),
												alSym("rlst"),
												[]any{alSym("call"), "rt_b_cons", alSym("el"), alSym("rlst")},
											},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("nc"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 0},
										},
										[]any{
											alSym("ne"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 8},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u>="), alSym("nc"), alSym("ne")},
										[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("nc")}, 0},
											},
											5,
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("cst")},
											0,
											[]any{alSym("+"), alSym("nc"), 1},
										},
										[]any{alSym("set!"), alSym("cont"), 0},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("tl"), alSym("val"), []any{nil}},
									[]any{
										alSym("c1"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 0},
									},
									[]any{
										alSym("e1"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 8},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										alSym("sb_fast"),
										[]any{alSym("u<"), alSym("c1"), alSym("e1")},
										[]any{
											alSym("=="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("c1")}, 0},
											},
											0,
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("cst")},
										0,
										[]any{alSym("+"), alSym("c1"), 1},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("set!"),
											alSym("tl"),
											[]any{alSym("call"), "rt_w2p_dec_val", alSym("cst"), []any{alSym("+"), alSym("depth"), 1}},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 16},
												0,
											},
											[]any{alSym("ret"), []any{nil}},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("acc"), alSym("val"), alSym("tl")},
										[]any{alSym("rc"), alSym("val"), alSym("rlst")},
										[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
										[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
									},
									[]any{
										alSym("while"),
										[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("rc")}, 7}, 1},
										[]any{
											alSym("let*"),
											[]any{
												[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("rc")}, 1}},
												[]any{
													alSym("nx"),
													alSym("val"),
													[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("u>="), alSym("obj"), alSym("ns")},
													[]any{alSym("u<"), alSym("obj"), alSym("ne")},
												},
												[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("obj")}, 16, alSym("acc")},
												[]any{
													alSym("call-void"),
													"rt_rem_slot",
													[]any{alSym("+"), alSym("obj"), 16},
													[]any{alSym("val->i64"), alSym("acc")},
												},
											},
											[]any{alSym("set!"), alSym("acc"), alSym("rc")},
											[]any{alSym("set!"), alSym("rc"), alSym("nx")},
										},
									},
									[]any{alSym("ret"), alSym("acc")},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("op"), 3},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
								[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("slen"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
										},
									},
									[]any{alSym("p0"), alSym("i64"), []any{alSym("+"), alSym("cur"), 4}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u>"), alSym("slen"), 67108864},
										[]any{alSym("u>"), []any{alSym("+"), alSym("p0"), alSym("slen")}, alSym("end")},
									},
									[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("cp"),
									0,
									[]any{alSym("+"), alSym("p0"), alSym("slen")},
								},
								[]any{alSym("ret"), []any{alSym("call"), "rt_w1s_str_from_buf", alSym("p0"), alSym("slen")}},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("op"), 4},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
								[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("slen"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
										},
									},
									[]any{alSym("p0"), alSym("i64"), []any{alSym("+"), alSym("cur"), 4}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u>"), alSym("slen"), 4096},
										[]any{alSym("u>"), []any{alSym("+"), alSym("p0"), alSym("slen")}, alSym("end")},
									},
									[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("cp"),
									0,
									[]any{alSym("+"), alSym("p0"), alSym("slen")},
								},
								[]any{alSym("ret"), []any{alSym("call"), "rt_intern_buf_ptr", alSym("p0"), alSym("slen")}},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("op"), 6},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
								[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("cnt"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
										},
									},
									[]any{alSym("p0"), alSym("i64"), []any{alSym("+"), alSym("cur"), 4}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u>"), alSym("cnt"), 33554432},
										[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("end"), alSym("p0")}},
									},
									[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
								},
								[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, alSym("p0")},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("cnt")}},
										[]any{
											alSym("sb_fast"),
											alSym("b1"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
												[]any{alSym("<"), alSym("depth"), 256},
											},
										},
										[]any{alSym("i"), alSym("i64"), 0},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("i"), alSym("cnt")},
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("el"), alSym("val"), []any{nil}},
												[]any{
													alSym("c0"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 0},
												},
												[]any{
													alSym("e0"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 8},
												},
												[]any{alSym("fast"), alSym("i64"), 0},
											},
											[]any{
												alSym("if"),
												[]any{alSym("and"), alSym("sb_fast"), []any{alSym("u<"), alSym("c0"), alSym("e0")}},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("eop"),
															alSym("i64"),
															[]any{
																alSym("zext"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("c0")}, 0},
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("eop"), 0},
														[]any{
															alSym("progn"),
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), alSym("cst")},
																0,
																[]any{alSym("+"), alSym("c0"), 1},
															},
															[]any{alSym("set!"), alSym("fast"), 1},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{alSym("=="), alSym("eop"), 1},
																[]any{alSym("u<="), []any{alSym("+"), alSym("c0"), 9}, alSym("e0")},
															},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("xv"),
																		alSym("i64"),
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c0")}, 1},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("=="), []any{alSym("sar"), []any{alSym("shl"), alSym("xv"), 3}, 3}, alSym("xv")},
																	[]any{
																		alSym("progn"),
																		[]any{
																			alSym("store"),
																			alSym("i64"),
																			[]any{alSym("i64->ptr"), alSym("cst")},
																			0,
																			[]any{alSym("+"), alSym("c0"), 9},
																		},
																		[]any{alSym("set!"), alSym("el"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("xv"), 3}}},
																		[]any{alSym("set!"), alSym("fast"), 1},
																	},
																},
															},
															[]any{
																alSym("if"),
																[]any{
																	alSym("and"),
																	[]any{alSym("=="), alSym("eop"), 4},
																	[]any{alSym("u<="), []any{alSym("+"), alSym("c0"), 5}, alSym("e0")},
																},
																[]any{
																	alSym("let"),
																	[]any{
																		[]any{
																			alSym("slen"),
																			alSym("i64"),
																			[]any{
																				alSym("zext"),
																				alSym("i64"),
																				[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("c0")}, 1},
																			},
																		},
																		[]any{alSym("sp0"), alSym("i64"), []any{alSym("+"), alSym("c0"), 5}},
																	},
																	[]any{
																		alSym("if"),
																		[]any{
																			alSym("and"),
																			[]any{alSym("u<="), alSym("slen"), 4096},
																			[]any{alSym("u<="), []any{alSym("+"), alSym("sp0"), alSym("slen")}, alSym("e0")},
																		},
																		[]any{
																			alSym("progn"),
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				[]any{alSym("i64->ptr"), alSym("cst")},
																				0,
																				[]any{alSym("+"), alSym("sp0"), alSym("slen")},
																			},
																			[]any{
																				alSym("set!"),
																				alSym("el"),
																				[]any{alSym("call"), "rt_intern_buf_ptr", alSym("sp0"), alSym("slen")},
																			},
																			[]any{alSym("set!"), alSym("fast"), 2},
																		},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{
																		alSym("and"),
																		[]any{alSym("=="), alSym("eop"), 3},
																		[]any{alSym("u<="), []any{alSym("+"), alSym("c0"), 5}, alSym("e0")},
																	},
																	[]any{
																		alSym("let"),
																		[]any{
																			[]any{
																				alSym("slen"),
																				alSym("i64"),
																				[]any{
																					alSym("zext"),
																					alSym("i64"),
																					[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("c0")}, 1},
																				},
																			},
																			[]any{alSym("sp0"), alSym("i64"), []any{alSym("+"), alSym("c0"), 5}},
																		},
																		[]any{
																			alSym("if"),
																			[]any{
																				alSym("and"),
																				[]any{alSym("u<="), alSym("slen"), 67108864},
																				[]any{alSym("u<="), []any{alSym("+"), alSym("sp0"), alSym("slen")}, alSym("e0")},
																			},
																			[]any{
																				alSym("progn"),
																				[]any{
																					alSym("store"),
																					alSym("i64"),
																					[]any{alSym("i64->ptr"), alSym("cst")},
																					0,
																					[]any{alSym("+"), alSym("sp0"), alSym("slen")},
																				},
																				[]any{
																					alSym("set!"),
																					alSym("el"),
																					[]any{alSym("call"), "rt_w1s_str_from_buf", alSym("sp0"), alSym("slen")},
																				},
																				[]any{alSym("set!"), alSym("fast"), 2},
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
												[]any{alSym("=="), alSym("fast"), 1},
												[]any{
													alSym("storex"),
													alSym("val"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5}},
													alSym("i"),
													8,
													16,
													alSym("el"),
												},
												[]any{
													alSym("progn"),
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("fast"), 0},
														[]any{
															alSym("progn"),
															[]any{
																alSym("set!"),
																alSym("el"),
																[]any{alSym("call"), "rt_w2p_dec_val", alSym("cst"), []any{alSym("+"), alSym("depth"), 1}},
															},
															[]any{
																alSym("if"),
																[]any{
																	alSym("=="),
																	[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 16},
																	0,
																},
																[]any{alSym("ret"), []any{nil}},
															},
														},
													},
													[]any{
														alSym("let"),
														[]any{
															[]any{alSym("vobj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5}},
															[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
															[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{alSym("u>="), alSym("vobj"), alSym("ns")},
																[]any{alSym("u<"), alSym("vobj"), alSym("ne")},
															},
															[]any{
																alSym("storex"),
																alSym("val"),
																[]any{alSym("i64->ptr"), alSym("vobj")},
																alSym("i"),
																8,
																16,
																alSym("el"),
															},
															[]any{
																alSym("call-void"),
																"rt_rem_slot",
																[]any{alSym("+"), alSym("vobj"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("i"), 3}}},
																[]any{alSym("val->i64"), alSym("el")},
															},
														},
													},
												},
											},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
									[]any{alSym("ret"), alSym("out")},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("op"), 7},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
								[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("cnt"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
										},
									},
									[]any{alSym("p0"), alSym("i64"), []any{alSym("+"), alSym("cur"), 4}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u>"), alSym("cnt"), 16777216},
										[]any{
											alSym("u>"),
											[]any{alSym("shl"), alSym("cnt"), 1},
											[]any{alSym("-"), alSym("end"), alSym("p0")},
										},
									},
									[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
								},
								[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, alSym("p0")},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("m"), alSym("val"), []any{alSym("call"), "rt_b_make_map"}},
										[]any{
											alSym("sb_fast"),
											alSym("b1"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
												[]any{alSym("<"), alSym("depth"), 256},
											},
										},
										[]any{alSym("i"), alSym("i64"), 0},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("i"), alSym("cnt")},
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("mk"), alSym("val"), []any{nil}},
												[]any{
													alSym("c0"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 0},
												},
												[]any{
													alSym("e0"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 8},
												},
												[]any{alSym("kfast"), alSym("i64"), 0},
											},
											[]any{
												alSym("if"),
												[]any{alSym("and"), alSym("sb_fast"), []any{alSym("u<"), alSym("c0"), alSym("e0")}},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("kop"),
															alSym("i64"),
															[]any{
																alSym("zext"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("c0")}, 0},
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("=="), alSym("kop"), 4},
															[]any{alSym("u<="), []any{alSym("+"), alSym("c0"), 5}, alSym("e0")},
														},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("slen"),
																	alSym("i64"),
																	[]any{
																		alSym("zext"),
																		alSym("i64"),
																		[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("c0")}, 1},
																	},
																},
																[]any{alSym("kp0"), alSym("i64"), []any{alSym("+"), alSym("c0"), 5}},
															},
															[]any{
																alSym("if"),
																[]any{
																	alSym("and"),
																	[]any{alSym("u<="), alSym("slen"), 4096},
																	[]any{alSym("u<="), []any{alSym("+"), alSym("kp0"), alSym("slen")}, alSym("e0")},
																},
																[]any{
																	alSym("progn"),
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), alSym("cst")},
																		0,
																		[]any{alSym("+"), alSym("kp0"), alSym("slen")},
																	},
																	[]any{
																		alSym("set!"),
																		alSym("mk"),
																		[]any{alSym("call"), "rt_intern_buf_ptr", alSym("kp0"), alSym("slen")},
																	},
																	[]any{alSym("set!"), alSym("kfast"), 1},
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{alSym("=="), alSym("kop"), 1},
																[]any{alSym("u<="), []any{alSym("+"), alSym("c0"), 9}, alSym("e0")},
															},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("xv"),
																		alSym("i64"),
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c0")}, 1},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("=="), []any{alSym("sar"), []any{alSym("shl"), alSym("xv"), 3}, 3}, alSym("xv")},
																	[]any{
																		alSym("progn"),
																		[]any{
																			alSym("store"),
																			alSym("i64"),
																			[]any{alSym("i64->ptr"), alSym("cst")},
																			0,
																			[]any{alSym("+"), alSym("c0"), 9},
																		},
																		[]any{alSym("set!"), alSym("mk"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("xv"), 3}}},
																		[]any{alSym("set!"), alSym("kfast"), 1},
																	},
																},
															},
														},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("kfast"), 0},
												[]any{
													alSym("progn"),
													[]any{
														alSym("set!"),
														alSym("mk"),
														[]any{alSym("call"), "rt_w2p_dec_val", alSym("cst"), []any{alSym("+"), alSym("depth"), 1}},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("=="),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 16},
															0,
														},
														[]any{alSym("ret"), []any{nil}},
													},
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{alSym("mv"), alSym("val"), []any{nil}},
													[]any{
														alSym("c1"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 0},
													},
													[]any{
														alSym("e1"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 8},
													},
													[]any{alSym("vfast"), alSym("i64"), 0},
												},
												[]any{
													alSym("if"),
													[]any{alSym("and"), alSym("sb_fast"), []any{alSym("u<"), alSym("c1"), alSym("e1")}},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("vop"),
																alSym("i64"),
																[]any{
																	alSym("zext"),
																	alSym("i64"),
																	[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("c1")}, 0},
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("vop"), 0},
															[]any{
																alSym("progn"),
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), alSym("cst")},
																	0,
																	[]any{alSym("+"), alSym("c1"), 1},
																},
																[]any{alSym("set!"), alSym("vfast"), 1},
															},
															[]any{
																alSym("if"),
																[]any{
																	alSym("and"),
																	[]any{alSym("=="), alSym("vop"), 1},
																	[]any{alSym("u<="), []any{alSym("+"), alSym("c1"), 9}, alSym("e1")},
																},
																[]any{
																	alSym("let"),
																	[]any{
																		[]any{
																			alSym("xv"),
																			alSym("i64"),
																			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c1")}, 1},
																		},
																	},
																	[]any{
																		alSym("if"),
																		[]any{alSym("=="), []any{alSym("sar"), []any{alSym("shl"), alSym("xv"), 3}, 3}, alSym("xv")},
																		[]any{
																			alSym("progn"),
																			[]any{
																				alSym("store"),
																				alSym("i64"),
																				[]any{alSym("i64->ptr"), alSym("cst")},
																				0,
																				[]any{alSym("+"), alSym("c1"), 9},
																			},
																			[]any{alSym("set!"), alSym("mv"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("xv"), 3}}},
																			[]any{alSym("set!"), alSym("vfast"), 1},
																		},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{
																		alSym("and"),
																		[]any{alSym("=="), alSym("vop"), 3},
																		[]any{alSym("u<="), []any{alSym("+"), alSym("c1"), 5}, alSym("e1")},
																	},
																	[]any{
																		alSym("let"),
																		[]any{
																			[]any{
																				alSym("slen"),
																				alSym("i64"),
																				[]any{
																					alSym("zext"),
																					alSym("i64"),
																					[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("c1")}, 1},
																				},
																			},
																			[]any{alSym("vp0"), alSym("i64"), []any{alSym("+"), alSym("c1"), 5}},
																		},
																		[]any{
																			alSym("if"),
																			[]any{
																				alSym("and"),
																				[]any{alSym("u<="), alSym("slen"), 67108864},
																				[]any{alSym("u<="), []any{alSym("+"), alSym("vp0"), alSym("slen")}, alSym("e1")},
																			},
																			[]any{
																				alSym("progn"),
																				[]any{
																					alSym("store"),
																					alSym("i64"),
																					[]any{alSym("i64->ptr"), alSym("cst")},
																					0,
																					[]any{alSym("+"), alSym("vp0"), alSym("slen")},
																				},
																				[]any{
																					alSym("set!"),
																					alSym("mv"),
																					[]any{alSym("call"), "rt_w1s_str_from_buf", alSym("vp0"), alSym("slen")},
																				},
																				[]any{alSym("set!"), alSym("vfast"), 1},
																			},
																		},
																	},
																	[]any{
																		alSym("if"),
																		[]any{
																			alSym("and"),
																			[]any{alSym("=="), alSym("vop"), 4},
																			[]any{alSym("u<="), []any{alSym("+"), alSym("c1"), 5}, alSym("e1")},
																		},
																		[]any{
																			alSym("let"),
																			[]any{
																				[]any{
																					alSym("slen"),
																					alSym("i64"),
																					[]any{
																						alSym("zext"),
																						alSym("i64"),
																						[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("c1")}, 1},
																					},
																				},
																				[]any{alSym("vp0"), alSym("i64"), []any{alSym("+"), alSym("c1"), 5}},
																			},
																			[]any{
																				alSym("if"),
																				[]any{
																					alSym("and"),
																					[]any{alSym("u<="), alSym("slen"), 4096},
																					[]any{alSym("u<="), []any{alSym("+"), alSym("vp0"), alSym("slen")}, alSym("e1")},
																				},
																				[]any{
																					alSym("progn"),
																					[]any{
																						alSym("store"),
																						alSym("i64"),
																						[]any{alSym("i64->ptr"), alSym("cst")},
																						0,
																						[]any{alSym("+"), alSym("vp0"), alSym("slen")},
																					},
																					[]any{
																						alSym("set!"),
																						alSym("mv"),
																						[]any{alSym("call"), "rt_intern_buf_ptr", alSym("vp0"), alSym("slen")},
																					},
																					[]any{alSym("set!"), alSym("vfast"), 1},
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
													[]any{alSym("=="), alSym("vfast"), 0},
													[]any{
														alSym("progn"),
														[]any{
															alSym("set!"),
															alSym("mv"),
															[]any{alSym("call"), "rt_w2p_dec_val", alSym("cst"), []any{alSym("+"), alSym("depth"), 1}},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("=="),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 16},
																0,
															},
															[]any{alSym("ret"), []any{nil}},
														},
													},
												},
												[]any{
													alSym("set!"),
													alSym("m"),
													[]any{alSym("call"), "rt_fbip_map_put", alSym("m"), alSym("mk"), alSym("mv")},
												},
											},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
									[]any{alSym("ret"), alSym("m")},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("op"), 10},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("!="), alSym("is_rem"), 0},
									[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 8}, alSym("end")},
								},
								[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("sv"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
									[]any{alSym("m"), alSym("i64"), []any{alSym("-"), []any{alSym("-"), alSym("sv"), 2}, 16}},
								},
								[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, []any{alSym("+"), alSym("cur"), 8}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("call"), "rt_w2p_sbin_register", alSym("m")}, 0},
									[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
								},
								[]any{
									alSym("ret"),
									[]any{alSym("i64->val"), []any{alSym("or"), []any{alSym("+"), alSym("m"), 16}, 2}},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("op"), 8}, []any{alSym("=="), alSym("op"), 11}},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 8}, alSym("end")},
								[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("raw0"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
									[]any{
										alSym("hdr"),
										alSym("i64"),
										[]any{alSym("if"), []any{alSym("=="), alSym("op"), 8}, 4168, 4312},
									},
									[]any{
										alSym("raw_v"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("=="), alSym("op"), 8},
												[]any{alSym("!="), alSym("is_rem"), 0},
												[]any{alSym("=="), []any{alSym("shr"), alSym("raw0"), 32}, 0},
											},
											[]any{alSym("or"), alSym("raw0"), -4294967296},
											alSym("raw0"),
										},
									},
								},
								[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, []any{alSym("+"), alSym("cur"), 8}},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 16}}},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0, alSym("hdr")},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 8, alSym("raw_v")},
									[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("op"), 2},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 12}, alSym("end")},
								[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("sign"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
									[]any{
										alSym("nl"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
										},
									},
									[]any{alSym("p0"), alSym("i64"), []any{alSym("+"), alSym("cur"), 12}},
									[]any{alSym("lbytes"), alSym("i64"), []any{alSym("shl"), alSym("nl"), 2}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("and"), []any{alSym("!="), alSym("sign"), 1}, []any{alSym("!="), alSym("sign"), -1}},
										[]any{alSym("=="), alSym("nl"), 0},
										[]any{alSym("u>"), alSym("nl"), 65536},
										[]any{alSym("u>"), []any{alSym("+"), alSym("p0"), alSym("lbytes")}, alSym("end")},
									},
									[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{
											alSym("loadx"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), alSym("p0")},
											[]any{alSym("-"), alSym("nl"), 1},
											4,
											0,
										},
										0,
									},
									[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("cp"),
									0,
									[]any{alSym("+"), alSym("p0"), alSym("lbytes")},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("totb"),
											alSym("i64"),
											[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 24, alSym("lbytes")}, 7}, -8},
										},
										[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
										[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("pp"),
										0,
										[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 48},
									},
									[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("sign")},
									[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, alSym("nl")},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("totb"), 24},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), alSym("totb")}},
											-8,
											0,
										},
									},
									[]any{
										alSym("memcpy"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 24}},
										[]any{alSym("i64->ptr"), alSym("p0")},
										alSym("lbytes"),
									},
									[]any{
										alSym("ret"),
										[]any{alSym("call"), "rt_big_norm", []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 6}}},
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("op"), 12},
							[]any{alSym("=="), alSym("op"), 21},
							[]any{alSym("=="), alSym("op"), 16},
							[]any{alSym("=="), alSym("op"), 17},
							[]any{alSym("=="), alSym("op"), 18},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
								[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("cnt"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
										},
									},
									[]any{alSym("p0"), alSym("i64"), []any{alSym("+"), alSym("cur"), 4}},
									[]any{
										alSym("eb"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("or"), []any{alSym("=="), alSym("op"), 12}, []any{alSym("=="), alSym("op"), 21}},
											8,
											[]any{alSym("if"), []any{alSym("=="), alSym("op"), 18}, 1, 4},
										},
									},
									[]any{
										alSym("maxc"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("or"), []any{alSym("=="), alSym("op"), 12}, []any{alSym("=="), alSym("op"), 21}},
											33554430,
											[]any{alSym("if"), []any{alSym("=="), alSym("op"), 18}, 268435456, 134217724},
										},
									},
									[]any{
										alSym("sub"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("op"), 12},
											136,
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("op"), 21},
												56,
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("op"), 16},
													88,
													[]any{alSym("if"), []any{alSym("=="), alSym("op"), 17}, 184, 248},
												},
											},
										},
									},
									[]any{alSym("dbytes"), alSym("i64"), []any{alSym("*"), alSym("cnt"), alSym("eb")}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u>"), alSym("cnt"), alSym("maxc")},
										[]any{alSym("u>"), []any{alSym("+"), alSym("p0"), alSym("dbytes")}, alSym("end")},
									},
									[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("cp"),
									0,
									[]any{alSym("+"), alSym("p0"), alSym("dbytes")},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("totb"),
											alSym("i64"),
											[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("dbytes")}, 7}, -8},
										},
										[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("p")},
										0,
										[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, alSym("sub")},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 8, alSym("cnt")},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("totb"), 16},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), alSym("totb")}},
											-8,
											0,
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("dbytes"), 0},
										[]any{
											alSym("memcpy"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}},
											[]any{alSym("i64->ptr"), alSym("p0")},
											alSym("dbytes"),
										},
									},
									[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("op"), 13}, []any{alSym("=="), alSym("op"), 14}},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
								[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("nf"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
										},
									},
									[]any{
										alSym("sub"),
										alSym("i64"),
										[]any{alSym("if"), []any{alSym("=="), alSym("op"), 13}, 120, 152},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u>"), alSym("nf"), 33554432},
									[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
								},
								[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, []any{alSym("+"), alSym("cur"), 4}},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("tval"),
											alSym("val"),
											[]any{alSym("call"), "rt_w2p_dec_val", alSym("cst"), []any{alSym("+"), alSym("depth"), 1}},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 16},
											0,
										},
										[]any{alSym("ret"), []any{nil}},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("c2"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 0},
											},
											[]any{
												alSym("e2"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 8},
											},
											[]any{alSym("dbytes"), alSym("i64"), []any{alSym("shl"), alSym("nf"), 3}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("u>"), []any{alSym("+"), alSym("c2"), alSym("dbytes")}, alSym("e2")},
											[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("cst")},
											0,
											[]any{alSym("+"), alSym("c2"), alSym("dbytes")},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, alSym("dbytes")}},
												[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("p")},
												0,
												[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, alSym("sub")},
											},
											[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("p")}, 8, alSym("tval")},
											[]any{
												alSym("if"),
												[]any{alSym(">"), alSym("dbytes"), 0},
												[]any{
													alSym("memcpy"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}},
													[]any{alSym("i64->ptr"), alSym("c2")},
													alSym("dbytes"),
												},
											},
											[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
										},
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("op"), 15},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
								[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("slen"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
										},
									},
									[]any{alSym("p0"), alSym("i64"), []any{alSym("+"), alSym("cur"), 4}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u>"), alSym("slen"), 67108864},
										[]any{alSym("u>"), []any{alSym("+"), alSym("p0"), alSym("slen")}, alSym("end")},
									},
									[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("cp"),
									0,
									[]any{alSym("+"), alSym("p0"), alSym("slen")},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("bstr"),
											alSym("val"),
											[]any{alSym("call"), "rt_w1s_str_from_buf", alSym("p0"), alSym("slen")},
										},
										[]any{alSym("sp"), alSym("i64"), []any{alSym("call"), "rt_alloc", 32}},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 0, 8392},
									[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("sp")}, 8, alSym("bstr")},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 16, 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 24, alSym("slen")},
									[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("sp"), 5}}},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("op"), 19},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("!="), alSym("is_rem"), 0},
									[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 8}, alSym("end")},
								},
								[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("pend"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
								},
								[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, []any{alSym("+"), alSym("cur"), 8}},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("fslot"),
											alSym("val"),
											[]any{alSym("call"), "rt_w2p_dec_val", alSym("cst"), []any{alSym("+"), alSym("depth"), 1}},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 16},
											0,
										},
										[]any{alSym("ret"), []any{nil}},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("fp"), alSym("i64"), []any{alSym("call"), "rt_alloc", 24}}},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0, 6320},
										[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("fp")}, 8, alSym("fslot")},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 16, alSym("pend")},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("pend"), 0},
												[]any{alSym("!="), alSym("pend"), 1},
												[]any{alSym("!="), alSym("pend"), 2},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{alSym("call"), "rt_w1s_fut_weak_reg", alSym("fp"), alSym("pend"), 0},
													0,
												},
												[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
												[]any{
													alSym("xadd"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pend"), 56}},
													0,
													1,
												},
											},
										},
										[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("fp"), 5}}},
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("op"), 20},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("!="), alSym("is_rem"), 0},
									[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 20}, alSym("end")},
								},
								[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("fn_p"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
									[]any{
										alSym("ar"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
									},
									[]any{
										alSym("nenv"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
										},
									},
									[]any{alSym("p0"), alSym("i64"), []any{alSym("+"), alSym("cur"), 20}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u>"), alSym("nenv"), 65536},
										[]any{alSym("u>"), alSym("nenv"), []any{alSym("-"), alSym("end"), alSym("p0")}},
									},
									[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
								},
								[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, alSym("p0")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("sv"),
											alSym("val"),
											[]any{alSym("call"), "rt_w2p_dec_val", alSym("cst"), []any{alSym("+"), alSym("depth"), 1}},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 16},
											0,
										},
										[]any{alSym("ret"), []any{nil}},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("clo"),
												alSym("val"),
												[]any{alSym("call"), "rt_alloc_clo", alSym("fn_p"), alSym("ar"), alSym("nenv"), alSym("sv")},
											},
											[]any{alSym("i"), alSym("i64"), 0},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("i"), alSym("nenv")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("ev"),
														alSym("val"),
														[]any{alSym("call"), "rt_w2p_dec_val", alSym("cst"), []any{alSym("+"), alSym("depth"), 1}},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("=="),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cst")}, 16},
														0,
													},
													[]any{alSym("ret"), []any{nil}},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{alSym("cobj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("clo")}, 4}},
														[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
														[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("u>="), alSym("cobj"), alSym("ns")},
															[]any{alSym("u<"), alSym("cobj"), alSym("ne")},
														},
														[]any{
															alSym("storex"),
															alSym("val"),
															[]any{alSym("i64->ptr"), alSym("cobj")},
															alSym("i"),
															8,
															40,
															alSym("ev"),
														},
														[]any{
															alSym("call-void"),
															"rt_rem_slot",
															[]any{alSym("+"), alSym("cobj"), []any{alSym("+"), 40, []any{alSym("shl"), alSym("i"), 3}}},
															[]any{alSym("val->i64"), alSym("ev")},
														},
													},
												},
											},
											[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
										},
										[]any{alSym("ret"), alSym("clo")},
									},
								},
							},
						},
					},
					[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_dec_fail", alSym("cst")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_wire_decode",
			[]any{[]any{alSym("msg"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val"), alSym("i64")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("msg")}},
					[]any{alSym("fl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("mp"), 16}},
					[]any{
						alSym("is_rem"),
						alSym("i64"),
						[]any{alSym("and"), []any{alSym("shr"), alSym("fl"), 62}, 1},
					},
					[]any{alSym("plen"), alSym("i64"), []any{alSym("and"), alSym("fl"), 4294967295}},
					[]any{alSym("beg"), alSym("i64"), []any{alSym("+"), alSym("msg"), 24}},
					[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("beg"), alSym("plen")}},
					[]any{alSym("cst"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}},
					[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cst")}},
				},
				[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, alSym("beg")},
				[]any{alSym("store"), alSym("i64"), alSym("cp"), 8, alSym("end")},
				[]any{alSym("store"), alSym("i64"), alSym("cp"), 16, 1},
				[]any{alSym("store"), alSym("i64"), alSym("cp"), 24, alSym("is_rem")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("v"), alSym("val"), []any{alSym("call"), "rt_w2p_dec_val", alSym("cst"), 0}},
						[]any{alSym("cp2"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cst")}},
						[]any{alSym("ok"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp2"), 16}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("ok"), 0},
							[]any{alSym("!="), alSym("is_rem"), 0},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), alSym("cp2"), 0},
								[]any{alSym("load"), alSym("i64"), alSym("cp2"), 8},
							},
						},
						[]any{alSym("set!"), alSym("ok"), 0},
					},
					[]any{
						alSym("ret"),
						[]any{alSym("if"), []any{alSym("!="), alSym("ok"), 0}, alSym("v"), []any{nil}},
						alSym("ok"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_xheap_copy",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("msg"), alSym("i64"), []any{alSym("call"), "rt_wire_encode", alSym("v"), 0}}},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("out"), alSym("val")}, []any{alSym("ok"), alSym("i64")}},
					[]any{alSym("call"), "rt_wire_decode", alSym("msg")},
					[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("msg")},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ok"), 0},
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_msg_err"}},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_zero_qwords",
			[]any{[]any{alSym("base"), alSym("i64")}, []any{alSym("nbytes"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("p"), alSym("i64"), alSym("base")},
					[]any{alSym("e"), alSym("i64"), []any{alSym("+"), alSym("base"), alSym("nbytes")}},
				},
				[]any{
					alSym("impl"),
					[]any{
						alSym("x86-64"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("z"),
									[]any{alSym("vec"), alSym("i64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("i64"), 2}},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("u<"), alSym("p"), alSym("e")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}}},
									[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("pp"), 0, alSym("z")},
									[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("pp"), 16, alSym("z")},
									[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("pp"), 32, alSym("z")},
									[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("pp"), 48, alSym("z")},
								},
								[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 64}},
							},
						},
					},
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("z"),
									[]any{alSym("vec"), alSym("i64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("i64"), 2}},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("u<"), alSym("p"), alSym("e")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}}},
									[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("pp"), 0, alSym("z")},
									[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("pp"), 16, alSym("z")},
									[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("pp"), 32, alSym("z")},
									[]any{alSym("vstore"), []any{alSym("vec"), alSym("i64"), 2}, alSym("pp"), 48, alSym("z")},
								},
								[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 64}},
							},
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("while"),
							[]any{alSym("u<"), alSym("p"), alSym("e")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}}},
								[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 0},
								[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, 0},
								[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, 0},
								[]any{alSym("store"), alSym("i64"), alSym("pp"), 24, 0},
								[]any{alSym("store"), alSym("i64"), alSym("pp"), 32, 0},
								[]any{alSym("store"), alSym("i64"), alSym("pp"), 40, 0},
								[]any{alSym("store"), alSym("i64"), alSym("pp"), 48, 0},
								[]any{alSym("store"), alSym("i64"), alSym("pp"), 56, 0},
							},
							[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 64}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_fields",
			[]any{[]any{alSym("obj"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("hdr"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
					},
					[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
					[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
					[]any{alSym("fs"), alSym("i64"), 0},
					[]any{alSym("fe"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 8},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("fs"), 8},
						[]any{alSym("set!"), alSym("fe"), 24},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("sub"), 24},
							[]any{alSym("=="), alSym("sub"), 40},
							[]any{alSym("=="), alSym("sub"), 120},
							[]any{alSym("=="), alSym("sub"), 152},
							[]any{alSym("=="), alSym("sub"), 176},
							[]any{alSym("=="), alSym("sub"), 200},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("fs"), 8},
							[]any{alSym("set!"), alSym("fe"), 16},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 32},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("fs"), 32},
								[]any{alSym("set!"), alSym("fe"), alSym("totb")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 104},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("fs"), 16},
									[]any{
										alSym("set!"),
										alSym("fe"),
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
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sub"), 168},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("fs"), 16},
										[]any{alSym("set!"), alSym("fe"), 24},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sub"), 232},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("fs"), 16},
											[]any{alSym("set!"), alSym("fe"), alSym("totb")},
										},
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("fe"), alSym("totb")},
					[]any{alSym("set!"), alSym("fe"), alSym("totb")},
				},
				[]any{alSym("ret"), alSym("fs"), alSym("fe")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_blk_cls",
			[]any{[]any{alSym("bytes"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("bytes"), 65536}, []any{alSym("ret"), 0}},
			[]any{alSym("if"), []any{alSym("=="), alSym("bytes"), 262144}, []any{alSym("ret"), 1}},
			[]any{alSym("if"), []any{alSym("=="), alSym("bytes"), 1048576}, []any{alSym("ret"), 2}},
			[]any{alSym("if"), []any{alSym("=="), alSym("bytes"), 4194304}, []any{alSym("ret"), 3}},
			[]any{alSym("if"), []any{alSym("=="), alSym("bytes"), 16777216}, []any{alSym("ret"), 4}},
			[]any{alSym("ret"), -1},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_blk_get",
			[]any{[]any{alSym("bytes"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cls"), alSym("i64"), []any{alSym("call"), "rt_w2p_xf_blk_cls", alSym("bytes")}}},
				[]any{alSym("if"), []any{alSym("<"), alSym("cls"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "rt_xf_blk_lock"}},
						[]any{alSym("lkp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("lk")}},
						[]any{alSym("off"), alSym("i64"), []any{alSym("shl"), alSym("cls"), 3}},
						[]any{
							alSym("hd_a"),
							alSym("ptr"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), []any{alSym("sym-addr"), "rt_xf_blk_head"}, alSym("off")},
							},
						},
						[]any{
							alSym("cnt_a"),
							alSym("ptr"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), []any{alSym("sym-addr"), "rt_xf_blk_cnt"}, alSym("off")},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("xchg"), alSym("i64"), alSym("lkp"), 0, 1}, 0},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("b"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("hd_a"), 0}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("b"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("hd_a"),
									0,
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("b")}, 0},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("cnt_a"),
									0,
									[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("cnt_a"), 0}, 1},
								},
							},
						},
						[]any{alSym("store-rel"), alSym("i64"), alSym("lkp"), 0, 0},
						[]any{alSym("ret"), alSym("b")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_blk_release",
			[]any{[]any{alSym("m"), alSym("i64")}, []any{alSym("bytes"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cls"), alSym("i64"), []any{alSym("call"), "rt_w2p_xf_blk_cls", alSym("bytes")}}},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("cls"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("cap"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("cls"), 0},
									32,
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("cls"), 3},
										8,
										[]any{alSym("if"), []any{alSym("=="), alSym("cls"), 4}, 4, 16},
									},
								},
							},
							[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "rt_xf_blk_lock"}},
							[]any{alSym("lkp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("lk")}},
							[]any{alSym("off"), alSym("i64"), []any{alSym("shl"), alSym("cls"), 3}},
							[]any{
								alSym("hd_a"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), []any{alSym("sym-addr"), "rt_xf_blk_head"}, alSym("off")},
								},
							},
							[]any{
								alSym("cnt_a"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), []any{alSym("sym-addr"), "rt_xf_blk_cnt"}, alSym("off")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("xchg"), alSym("i64"), alSym("lkp"), 0, 1}, 0},
							[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("cnt"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cnt_a"), 0}}},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("cnt"), alSym("cap")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("m")},
										0,
										[]any{alSym("load"), alSym("i64"), alSym("hd_a"), 0},
									},
									[]any{alSym("store"), alSym("i64"), alSym("hd_a"), 0, alSym("m")},
									[]any{alSym("store"), alSym("i64"), alSym("cnt_a"), 0, []any{alSym("+"), alSym("cnt"), 1}},
									[]any{alSym("store-rel"), alSym("i64"), alSym("lkp"), 0, 0},
									[]any{alSym("ret")},
								},
							},
						},
						[]any{alSym("store-rel"), alSym("i64"), alSym("lkp"), 0, 0},
					},
				},
			},
			[]any{alSym("sys-void"), alSym("munmap"), alSym("m"), alSym("bytes")},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_reserve",
			[]any{[]any{alSym("st"), alSym("i64")}, []any{alSym("need"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("used"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 16},
					},
					[]any{alSym("total"), alSym("i64"), []any{alSym("+"), alSym("used"), alSym("need")}},
					[]any{
						alSym("cap"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 8},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u<"), alSym("total"), alSym("used")},
						[]any{alSym("u>"), alSym("total"), 536870912},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48, 3},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<="), []any{alSym("+"), alSym("total"), 48}, alSym("cap")},
					[]any{alSym("ret"), 1},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("ncap0"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("+"), alSym("total"), 4143}, -4096},
						},
						[]any{
							alSym("grown"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("u<"), alSym("cap"), 16777216},
								[]any{alSym("shl"), alSym("cap"), 2},
								[]any{alSym("shl"), alSym("cap"), 1},
							},
						},
						[]any{
							alSym("ncap1"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("u>"), alSym("grown"), 65536}, alSym("grown"), 65536},
						},
						[]any{
							alSym("ncap2"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("u>"), alSym("ncap1"), 536875008}, 536875008, alSym("ncap1")},
						},
						[]any{
							alSym("ncap"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("u>"), alSym("ncap2"), alSym("ncap0")},
								alSym("ncap2"),
								alSym("ncap0"),
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<="), alSym("ncap"), 16777216},
						[]any{
							alSym("if"),
							[]any{alSym("u<="), alSym("ncap"), 65536},
							[]any{alSym("set!"), alSym("ncap"), 65536},
							[]any{
								alSym("if"),
								[]any{alSym("u<="), alSym("ncap"), 262144},
								[]any{alSym("set!"), alSym("ncap"), 262144},
								[]any{
									alSym("if"),
									[]any{alSym("u<="), alSym("ncap"), 1048576},
									[]any{alSym("set!"), alSym("ncap"), 1048576},
									[]any{
										alSym("if"),
										[]any{alSym("u<="), alSym("ncap"), 4194304},
										[]any{alSym("set!"), alSym("ncap"), 4194304},
										[]any{alSym("set!"), alSym("ncap"), 16777216},
									},
								},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("nb0"), alSym("i64"), []any{alSym("call"), "rt_w2p_xf_blk_get", alSym("ncap")}},
							[]any{
								alSym("nb"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("nb0"), 0},
									alSym("nb0"),
									[]any{alSym("sys"), alSym("mmap"), 0, alSym("ncap"), 3, 34, -1, 0},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("nb"), 0}, []any{alSym("u>"), alSym("nb"), -4096}},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48, 2},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("nb")},
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0},
							},
							[]any{alSym("+"), alSym("used"), 48},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 56},
								0,
							},
							[]any{
								alSym("call-void"),
								"rt_w2p_xf_blk_release",
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0},
								alSym("cap"),
							},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0, alSym("nb")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 8, alSym("ncap")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 56, 1},
						[]any{alSym("ret"), 1},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_htgrow",
			[]any{[]any{alSym("st"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("stp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st")}},
					[]any{alSym("ht"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("stp"), 24}},
					[]any{alSym("cap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("stp"), 32}},
					[]any{
						alSym("old_vals"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ht"), []any{alSym("shl"), alSym("cap"), 3}}},
					},
					[]any{alSym("old_keys"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ht")}},
					[]any{alSym("ncap"), alSym("i64"), 0},
					[]any{alSym("nt"), alSym("i64"), 0},
					[]any{alSym("nt_mmap"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("cap"), 32},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("ncap"), 512},
						[]any{alSym("set!"), alSym("nt"), []any{alSym("load"), alSym("i64"), alSym("stp"), 104}},
						[]any{alSym("call-void"), "rt_w2p_zero_qwords", alSym("nt"), 4096},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("ncap0"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("u>"), []any{alSym("shl"), alSym("cap"), 2}, 4096},
									[]any{alSym("shl"), alSym("cap"), 2},
									4096,
								},
							},
							[]any{alSym("nbytes"), alSym("i64"), []any{alSym("shl"), alSym("ncap0"), 4}},
							[]any{alSym("kbytes"), alSym("i64"), []any{alSym("shl"), alSym("ncap0"), 3}},
							[]any{alSym("nt0"), alSym("i64"), []any{alSym("call"), "rt_w2p_xf_blk_get", alSym("nbytes")}},
							[]any{
								alSym("nt1"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("nt0"), 0},
									alSym("nt0"),
									[]any{alSym("sys"), alSym("mmap"), 0, alSym("nbytes"), 3, 34, -1, 0},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("nt1"), 0}, []any{alSym("u>"), alSym("nt1"), -4096}},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48, 2},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("nt0"), 0},
							[]any{alSym("call-void"), "rt_w2p_zero_qwords", alSym("nt1"), alSym("kbytes")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("poff"), alSym("i64"), 0}},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("poff"), alSym("kbytes")},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("nt1"), alSym("poff")}},
										0,
										0,
									},
									[]any{alSym("set!"), alSym("poff"), []any{alSym("+"), alSym("poff"), 4096}},
								},
							},
						},
						[]any{alSym("set!"), alSym("ncap"), alSym("ncap0")},
						[]any{alSym("set!"), alSym("nt"), alSym("nt1")},
						[]any{alSym("set!"), alSym("nt_mmap"), 1},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("mask"), alSym("i64"), []any{alSym("-"), alSym("ncap"), 1}},
						[]any{alSym("new_keys"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("nt")}},
						[]any{
							alSym("new_vals"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("nt"), []any{alSym("shl"), alSym("ncap"), 3}}},
						},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("cap")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("k"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i64"), alSym("old_keys"), alSym("i"), 8, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("k"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("j"),
											alSym("i64"),
											[]any{
												alSym("and"),
												[]any{
													alSym("shr"),
													[]any{alSym("*"), []any{alSym("shr"), alSym("k"), 3}, -7046029254386353131},
													32,
												},
												alSym("mask"),
											},
										},
									},
									[]any{
										alSym("while"),
										[]any{alSym("!="), []any{alSym("loadx"), alSym("i64"), alSym("new_keys"), alSym("j"), 8, 0}, 0},
										[]any{
											alSym("set!"),
											alSym("j"),
											[]any{alSym("and"), []any{alSym("+"), alSym("j"), 1}, alSym("mask")},
										},
									},
									[]any{alSym("storex"), alSym("i64"), alSym("new_keys"), alSym("j"), 8, 0, alSym("k")},
									[]any{
										alSym("storex"),
										alSym("i64"),
										alSym("new_vals"),
										alSym("j"),
										8,
										0,
										[]any{alSym("loadx"), alSym("i64"), alSym("old_vals"), alSym("i"), 8, 0},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 64},
						0,
					},
					[]any{
						alSym("call-void"),
						"rt_w2p_xf_blk_release",
						alSym("ht"),
						[]any{alSym("shl"), alSym("cap"), 4},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("stp2"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st")}}},
					[]any{alSym("store"), alSym("i64"), alSym("stp2"), 24, alSym("nt")},
					[]any{alSym("store"), alSym("i64"), alSym("stp2"), 32, alSym("ncap")},
					[]any{alSym("store"), alSym("i64"), alSym("stp2"), 64, alSym("nt_mmap")},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_addref",
			[]any{[]any{alSym("st"), alSym("i64")}, []any{alSym("r"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 88},
					},
					[]any{
						alSym("cap"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 80},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("n"), alSym("cap")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("ncap"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("u>"), []any{alSym("shl"), alSym("cap"), 1}, 512},
									[]any{alSym("shl"), alSym("cap"), 1},
									512,
								},
							},
							[]any{
								alSym("nr"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("mmap"), 0, []any{alSym("shl"), alSym("ncap"), 3}, 3, 34, -1, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("nr"), 0}, []any{alSym("u>"), alSym("nr"), -4096}},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48, 2},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("nr")},
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 72},
							},
							[]any{alSym("shl"), alSym("n"), 3},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 96},
								0,
							},
							[]any{
								alSym("sys-void"),
								alSym("munmap"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 72},
								[]any{alSym("shl"), alSym("cap"), 3},
							},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 72, alSym("nr")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 80, alSym("ncap")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 96, 1},
					},
				},
				[]any{
					alSym("storex"),
					alSym("i64"),
					[]any{
						alSym("i64->ptr"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 72},
					},
					alSym("n"),
					8,
					0,
					alSym("r"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("st")},
					88,
					[]any{alSym("+"), alSym("n"), 1},
				},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_release_refs",
			[]any{[]any{alSym("refs"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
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
						alSym("let*"),
						[]any{
							[]any{
								alSym("e"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("refs")}, alSym("i"), 8, 0},
							},
							[]any{alSym("k"), alSym("i64"), []any{alSym("and"), alSym("e"), 7}},
							[]any{alSym("p"), alSym("i64"), []any{alSym("-"), alSym("e"), alSym("k")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("k"), 1},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 8, -1},
									1,
								},
								[]any{
									alSym("sys-void"),
									alSym("munmap"),
									alSym("p"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("k"), 2},
								[]any{alSym("call-void"), "rt_w2p_fut_release_blk", alSym("p")},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_val_slow",
			[]any{[]any{alSym("st"), alSym("i64")}, []any{alSym("w"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("tg"), 0},
						[]any{alSym("=="), alSym("tg"), 7},
						[]any{alSym("=="), alSym("tg"), 3},
					},
					[]any{alSym("ret"), alSym("w")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("w"), alSym("tg")}},
						[]any{
							alSym("hdr"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
						},
						[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
						[]any{
							alSym("is_sbin"),
							alSym("b1"),
							[]any{alSym("and"), []any{alSym("=="), alSym("tg"), 2}, []any{alSym("=="), alSym("sub"), 144}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 40},
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48, 1},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("not"), alSym("is_sbin")},
							[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1799}, 0},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48, 4},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("stp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st")}},
								[]any{alSym("ht"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("stp"), 24}},
								[]any{alSym("cap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("stp"), 32}},
								[]any{alSym("keys"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ht")}},
								[]any{
									alSym("vals"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ht"), []any{alSym("shl"), alSym("cap"), 3}}},
								},
								[]any{alSym("mask"), alSym("i64"), []any{alSym("-"), alSym("cap"), 1}},
								[]any{
									alSym("j"),
									alSym("i64"),
									[]any{
										alSym("and"),
										[]any{
											alSym("shr"),
											[]any{alSym("*"), []any{alSym("shr"), alSym("obj"), 3}, -7046029254386353131},
											32,
										},
										alSym("mask"),
									},
								},
								[]any{
									alSym("k"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0},
								},
							},
							[]any{
								alSym("while"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("k"), 0},
									[]any{alSym("!="), alSym("k"), alSym("obj")},
								},
								[]any{
									alSym("set!"),
									alSym("j"),
									[]any{alSym("and"), []any{alSym("+"), alSym("j"), 1}, alSym("mask")},
								},
								[]any{
									alSym("set!"),
									alSym("k"),
									[]any{alSym("loadx"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("k"), alSym("obj")},
								[]any{alSym("ret"), []any{alSym("loadx"), alSym("i64"), alSym("vals"), alSym("j"), 8, 0}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									alSym("is_sbin"),
									[]any{
										alSym("u<="),
										[]any{
											alSym("shl"),
											[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("stp"), 40}, 1},
											1,
										},
										alSym("cap"),
									},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{
												alSym("call"),
												"rt_w2p_xf_addref",
												alSym("st"),
												[]any{alSym("or"), []any{alSym("-"), alSym("obj"), 16}, 1},
											},
											0,
										},
										[]any{alSym("ret"), 0},
									},
									[]any{
										alSym("xadd"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("obj"), 16}},
										8,
										1,
									},
									[]any{alSym("storex"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0, alSym("obj")},
									[]any{alSym("storex"), alSym("i64"), alSym("vals"), alSym("j"), 8, 0, alSym("w")},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("st")},
										40,
										[]any{
											alSym("+"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 40},
											1,
										},
									},
									[]any{alSym("ret"), alSym("w")},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("u<="),
									[]any{
										alSym("shl"),
										[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("stp"), 40}, 1},
										1,
									},
									alSym("cap"),
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}}},
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("totb"), 16},
										[]any{
											alSym("progn"),
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48, 4},
											[]any{alSym("ret"), 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("call"), "rt_w2p_xf_reserve", alSym("st"), alSym("totb")}, 0},
										[]any{alSym("ret"), 0},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("stp2"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st")}},
											[]any{alSym("off"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("stp2"), 16}},
											[]any{
												alSym("ref"),
												alSym("i64"),
												[]any{alSym("or"), []any{alSym("or"), alSym("off"), alSym("tg")}, -9223372036854775808},
											},
										},
										[]any{
											alSym("memcpy"),
											[]any{
												alSym("i64->ptr"),
												[]any{
													alSym("+"),
													[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("stp2"), 0}, 48},
													alSym("off"),
												},
											},
											[]any{alSym("i64->ptr"), alSym("obj")},
											alSym("totb"),
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("stp2"),
											16,
											[]any{alSym("+"), alSym("off"), alSym("totb")},
										},
										[]any{alSym("storex"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0, alSym("obj")},
										[]any{alSym("storex"), alSym("i64"), alSym("vals"), alSym("j"), 8, 0, alSym("ref")},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("stp2"),
											40,
											[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("stp2"), 40}, 1},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("sub"), 176},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("pend"),
														alSym("i64"),
														[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("!="), alSym("pend"), 0},
														[]any{alSym("!="), alSym("pend"), 1},
														[]any{alSym("!="), alSym("pend"), 2},
													},
													[]any{
														alSym("progn"),
														[]any{
															alSym("if"),
															[]any{
																alSym("=="),
																[]any{alSym("call"), "rt_w2p_xf_addref", alSym("st"), []any{alSym("or"), alSym("pend"), 2}},
																0,
															},
															[]any{alSym("ret"), 0},
														},
														[]any{
															alSym("store-rel"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pend"), 64}},
															0,
															1,
														},
														[]any{
															alSym("xadd"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pend"), 56}},
															0,
															1,
														},
													},
												},
											},
										},
										[]any{alSym("ret"), alSym("ref")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("call"), "rt_w2p_xf_htgrow", alSym("st")}, 0},
								[]any{alSym("ret"), 0},
							},
						},
					},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_val",
			[]any{[]any{alSym("st"), alSym("i64")}, []any{alSym("w"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 0},
					[]any{alSym("=="), []any{alSym("and"), alSym("w"), 3}, 3},
				},
				[]any{alSym("ret"), alSym("w")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("obj"), alSym("i64"), []any{alSym("and"), alSym("w"), -8}},
					[]any{
						alSym("hdr"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
					},
					[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("sub"), 40},
						[]any{alSym("=="), alSym("sub"), 144},
						[]any{alSym("=="), alSym("sub"), 176},
						[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1799}, 0},
					},
					[]any{alSym("tailcall"), "rt_w2p_xf_val_slow", alSym("st"), alSym("w")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("stp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st")}},
						[]any{
							alSym("keys"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("load"), alSym("i64"), alSym("stp"), 24}},
						},
						[]any{alSym("cap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("stp"), 32}},
						[]any{alSym("mask"), alSym("i64"), []any{alSym("-"), alSym("cap"), 1}},
						[]any{
							alSym("j"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{
									alSym("shr"),
									[]any{alSym("*"), []any{alSym("shr"), alSym("obj"), 3}, -7046029254386353131},
									32,
								},
								alSym("mask"),
							},
						},
						[]any{
							alSym("k"),
							alSym("i64"),
							[]any{alSym("loadx"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0},
						},
					},
					[]any{
						alSym("while"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("k"), 0},
							[]any{alSym("!="), alSym("k"), alSym("obj")},
						},
						[]any{
							alSym("set!"),
							alSym("j"),
							[]any{alSym("and"), []any{alSym("+"), alSym("j"), 1}, alSym("mask")},
						},
						[]any{
							alSym("set!"),
							alSym("k"),
							[]any{alSym("loadx"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("k"), alSym("obj")},
						[]any{
							alSym("ret"),
							[]any{
								alSym("loadx"),
								alSym("i64"),
								alSym("keys"),
								[]any{alSym("+"), alSym("j"), alSym("cap")},
								8,
								0,
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("cnt"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("stp"), 40}},
							[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
							[]any{alSym("used"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("stp"), 16}},
							[]any{alSym("bcap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("stp"), 8}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("u>="), alSym("cnt"), []any{alSym("shr"), alSym("cap"), 1}},
								[]any{alSym("u<"), alSym("totb"), 16},
								[]any{alSym("u>"), alSym("totb"), 64},
								[]any{
									alSym("u>"),
									[]any{alSym("+"), []any{alSym("+"), alSym("used"), alSym("totb")}, 48},
									alSym("bcap"),
								},
							},
							[]any{alSym("tailcall"), "rt_w2p_xf_val_slow", alSym("st"), alSym("w")},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("dst"),
									alSym("ptr"),
									[]any{
										alSym("i64->ptr"),
										[]any{
											alSym("+"),
											[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("stp"), 0}, 48},
											alSym("used"),
										},
									},
								},
								[]any{alSym("src"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("obj")}},
								[]any{
									alSym("ref"),
									alSym("i64"),
									[]any{
										alSym("or"),
										[]any{alSym("or"), alSym("used"), []any{alSym("and"), alSym("w"), 7}},
										-9223372036854775808,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("totb"), 24},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dst"),
										0,
										[]any{alSym("load"), alSym("i64"), alSym("src"), 0},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dst"),
										8,
										[]any{alSym("load"), alSym("i64"), alSym("src"), 8},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("dst"),
										16,
										[]any{alSym("load"), alSym("i64"), alSym("src"), 16},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("off"), alSym("i64"), 0}},
									[]any{
										alSym("while"),
										[]any{alSym("u<"), alSym("off"), alSym("totb")},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("dst"),
											alSym("off"),
											[]any{alSym("load"), alSym("i64"), alSym("src"), alSym("off")},
										},
										[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("stp"),
								16,
								[]any{alSym("+"), alSym("used"), alSym("totb")},
							},
							[]any{alSym("storex"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0, alSym("obj")},
							[]any{
								alSym("storex"),
								alSym("i64"),
								alSym("keys"),
								[]any{alSym("+"), alSym("j"), alSym("cap")},
								8,
								0,
								alSym("ref"),
							},
							[]any{alSym("store"), alSym("i64"), alSym("stp"), 40, []any{alSym("+"), alSym("cnt"), 1}},
							[]any{alSym("ret"), alSym("ref")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_pack_loop",
			[]any{[]any{alSym("st"), alSym("i64")}, []any{alSym("scan_in"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("stp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st")}},
					[]any{
						alSym("buf_base"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("stp"), 0}, 48},
					},
					[]any{alSym("used"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("stp"), 16}},
					[]any{
						alSym("keys"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("load"), alSym("i64"), alSym("stp"), 24}},
					},
					[]any{alSym("cap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("stp"), 32}},
					[]any{alSym("cnt"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("stp"), 40}},
					[]any{alSym("mask"), alSym("i64"), []any{alSym("-"), alSym("cap"), 1}},
					[]any{alSym("scan"), alSym("i64"), alSym("scan_in")},
				},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("scan"), alSym("used")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("obj_p"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("buf_base"), alSym("scan")}},
							},
							[]any{alSym("hdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("obj_p"), 0}},
							[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
							[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
							[]any{alSym("fs"), alSym("i64"), 0},
							[]any{alSym("fe"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 8},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("fs"), 8},
								[]any{alSym("set!"), alSym("fe"), 24},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 16},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
									[]any{alSym("continue")},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sub"), 104},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("fs"), 16},
										[]any{
											alSym("set!"),
											alSym("fe"),
											[]any{
												alSym("+"),
												16,
												[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("obj_p"), 8}, 3},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sub"), 232},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("fs"), 16},
											[]any{alSym("set!"), alSym("fe"), alSym("totb")},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("sub"), 168},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("fs"), 16},
												[]any{alSym("set!"), alSym("fe"), 24},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("sub"), 32},
												[]any{
													alSym("progn"),
													[]any{alSym("set!"), alSym("fs"), 32},
													[]any{alSym("set!"), alSym("fe"), alSym("totb")},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("or"),
														[]any{alSym("=="), alSym("sub"), 24},
														[]any{alSym("=="), alSym("sub"), 40},
														[]any{alSym("=="), alSym("sub"), 120},
														[]any{alSym("=="), alSym("sub"), 152},
														[]any{alSym("=="), alSym("sub"), 176},
														[]any{alSym("=="), alSym("sub"), 200},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("set!"), alSym("fs"), 8},
														[]any{alSym("set!"), alSym("fe"), 16},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
														[]any{alSym("continue")},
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
							[]any{alSym("u>"), alSym("fe"), alSym("totb")},
							[]any{alSym("set!"), alSym("fe"), alSym("totb")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("f"), alSym("i64"), alSym("fs")}},
							[]any{
								alSym("while"),
								[]any{alSym("u<"), alSym("f"), alSym("fe")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("fw"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("obj_p"), alSym("f")}}},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym(">"), alSym("fw"), 0},
											[]any{alSym("!="), []any{alSym("and"), alSym("fw"), 7}, 0},
											[]any{alSym("!="), []any{alSym("and"), alSym("fw"), 3}, 3},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{alSym("cobj"), alSym("i64"), []any{alSym("and"), alSym("fw"), -8}},
												[]any{
													alSym("chdr"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cobj")}, 0},
												},
												[]any{alSym("csub"), alSym("i64"), []any{alSym("and"), alSym("chdr"), 248}},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("=="), alSym("csub"), 40},
													[]any{alSym("=="), alSym("csub"), 144},
													[]any{alSym("=="), alSym("csub"), 176},
													[]any{alSym("!="), []any{alSym("and"), alSym("chdr"), 1799}, 0},
												},
												[]any{
													alSym("progn"),
													[]any{alSym("store"), alSym("i64"), alSym("stp"), 16, alSym("used")},
													[]any{alSym("store"), alSym("i64"), alSym("stp"), 40, alSym("cnt")},
													[]any{alSym("ret"), alSym("scan")},
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("j"),
														alSym("i64"),
														[]any{
															alSym("and"),
															[]any{
																alSym("shr"),
																[]any{alSym("*"), []any{alSym("shr"), alSym("cobj"), 3}, -7046029254386353131},
																32,
															},
															alSym("mask"),
														},
													},
													[]any{alSym("k"), alSym("i64"), 0},
												},
												[]any{
													alSym("set!"),
													alSym("k"),
													[]any{alSym("loadx"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0},
												},
												[]any{
													alSym("while"),
													[]any{
														alSym("and"),
														[]any{alSym("!="), alSym("k"), 0},
														[]any{alSym("!="), alSym("k"), alSym("cobj")},
													},
													[]any{
														alSym("set!"),
														alSym("j"),
														[]any{alSym("and"), []any{alSym("+"), alSym("j"), 1}, alSym("mask")},
													},
													[]any{
														alSym("set!"),
														alSym("k"),
														[]any{alSym("loadx"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("k"), alSym("cobj")},
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("obj_p"),
														alSym("f"),
														[]any{
															alSym("loadx"),
															alSym("i64"),
															alSym("keys"),
															[]any{alSym("+"), alSym("j"), alSym("cap")},
															8,
															0,
														},
													},
													[]any{
														alSym("let"),
														[]any{[]any{alSym("ctotb"), alSym("i64"), []any{alSym("shr"), alSym("chdr"), 8}}},
														[]any{
															alSym("if"),
															[]any{
																alSym("or"),
																[]any{alSym("u>="), alSym("cnt"), []any{alSym("shr"), alSym("cap"), 1}},
																[]any{alSym("u<"), alSym("ctotb"), 16},
																[]any{alSym("u>"), alSym("ctotb"), 64},
																[]any{
																	alSym("u>"),
																	[]any{alSym("+"), []any{alSym("+"), alSym("used"), alSym("ctotb")}, 48},
																	[]any{alSym("load"), alSym("i64"), alSym("stp"), 8},
																},
															},
															[]any{
																alSym("progn"),
																[]any{alSym("store"), alSym("i64"), alSym("stp"), 16, alSym("used")},
																[]any{alSym("store"), alSym("i64"), alSym("stp"), 40, alSym("cnt")},
																[]any{alSym("ret"), alSym("scan")},
															},
														},
														[]any{
															alSym("let*"),
															[]any{
																[]any{
																	alSym("dst"),
																	alSym("ptr"),
																	[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("buf_base"), alSym("used")}},
																},
																[]any{alSym("src"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cobj")}},
																[]any{
																	alSym("ref"),
																	alSym("i64"),
																	[]any{
																		alSym("or"),
																		[]any{alSym("or"), alSym("used"), []any{alSym("and"), alSym("fw"), 7}},
																		-9223372036854775808,
																	},
																},
															},
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("ctotb"), 24},
																[]any{
																	alSym("progn"),
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		alSym("dst"),
																		0,
																		[]any{alSym("load"), alSym("i64"), alSym("src"), 0},
																	},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		alSym("dst"),
																		8,
																		[]any{alSym("load"), alSym("i64"), alSym("src"), 8},
																	},
																	[]any{
																		alSym("store"),
																		alSym("i64"),
																		alSym("dst"),
																		16,
																		[]any{alSym("load"), alSym("i64"), alSym("src"), 16},
																	},
																},
																[]any{
																	alSym("let"),
																	[]any{[]any{alSym("off"), alSym("i64"), 0}},
																	[]any{
																		alSym("while"),
																		[]any{alSym("u<"), alSym("off"), alSym("ctotb")},
																		[]any{
																			alSym("store"),
																			alSym("i64"),
																			alSym("dst"),
																			alSym("off"),
																			[]any{alSym("load"), alSym("i64"), alSym("src"), alSym("off")},
																		},
																		[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), 8}},
																	},
																},
															},
															[]any{alSym("storex"), alSym("i64"), alSym("keys"), alSym("j"), 8, 0, alSym("cobj")},
															[]any{
																alSym("storex"),
																alSym("i64"),
																alSym("keys"),
																[]any{alSym("+"), alSym("j"), alSym("cap")},
																8,
																0,
																alSym("ref"),
															},
															[]any{alSym("store"), alSym("i64"), alSym("obj_p"), alSym("f"), alSym("ref")},
															[]any{alSym("set!"), alSym("used"), []any{alSym("+"), alSym("used"), alSym("ctotb")}},
															[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
														},
													},
												},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("f"), []any{alSym("+"), alSym("f"), 8}},
							},
						},
						[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
					},
				},
				[]any{alSym("store"), alSym("i64"), alSym("stp"), 16, alSym("used")},
				[]any{alSym("store"), alSym("i64"), alSym("stp"), 40, alSym("cnt")},
				[]any{alSym("ret"), alSym("scan")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_smsg_alloc",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("sc"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_scratch"}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sc"), 0},
					[]any{alSym("tailcall"), "rt_w2p_msg_alloc", 232},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("slk"), alSym("i64"), []any{alSym("+"), alSym("sc"), 2128}},
						[]any{alSym("slkp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("slk")}},
						[]any{
							alSym("shd_a"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc"), 2136}},
						},
						[]any{
							alSym("stot_a"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc"), 2144}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("xchg"), alSym("i64"), alSym("slkp"), 0, 1}, 0},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("slk")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("shd_a"), 0}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("n"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("shd_a"),
									0,
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n")}, 0},
								},
								[]any{alSym("store-rel"), alSym("i64"), alSym("slkp"), 0, 0},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n")}, 0, 0},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n")}, 8, 256},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n")}, 16, 0},
								[]any{alSym("ret"), alSym("n")},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("tot"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("stot_a"), 0}}},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("tot"), 4096},
							[]any{
								alSym("progn"),
								[]any{alSym("store-rel"), alSym("i64"), alSym("slkp"), 0, 0},
								[]any{alSym("tailcall"), "rt_w2p_msg_alloc", 232},
							},
						},
						[]any{alSym("store"), alSym("i64"), alSym("stot_a"), 0, []any{alSym("+"), alSym("tot"), 64}},
						[]any{alSym("store-rel"), alSym("i64"), alSym("slkp"), 0, 0},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("bm"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 16384, 3, 34, -1, 0}}},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("bm"), 0}, []any{alSym("u>"), alSym("bm"), -4096}},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("xchg"), alSym("i64"), alSym("slkp"), 0, 1}, 0},
									[]any{alSym("call-void"), "rt_spin_lock", alSym("slk")},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("stot_a"),
									0,
									[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("stot_a"), 0}, 64},
								},
								[]any{alSym("store-rel"), alSym("i64"), alSym("slkp"), 0, 0},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("k"), alSym("i64"), 1}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), 63},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bm"), []any{alSym("shl"), alSym("k"), 8}}},
									0,
									[]any{alSym("+"), alSym("bm"), []any{alSym("shl"), []any{alSym("+"), alSym("k"), 1}, 8}},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("xchg"), alSym("i64"), alSym("slkp"), 0, 1}, 0},
							[]any{alSym("call-void"), "rt_spin_lock", alSym("slk")},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bm"), 16128}},
							0,
							[]any{alSym("load"), alSym("i64"), alSym("shd_a"), 0},
						},
						[]any{alSym("store"), alSym("i64"), alSym("shd_a"), 0, []any{alSym("+"), alSym("bm"), 256}},
						[]any{alSym("store-rel"), alSym("i64"), alSym("slkp"), 0, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bm")}, 0, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bm")}, 8, 256},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bm")}, 16, 0},
						[]any{alSym("ret"), alSym("bm")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xfer_pack_opt",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("allow_small"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("vw"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("vtg"), alSym("i64"), []any{alSym("and"), alSym("vw"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("vtg"), 0},
						[]any{alSym("=="), []any{alSym("and"), alSym("vtg"), 3}, 3},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("msg0"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("allow_small"), 0},
									[]any{alSym("call"), "rt_w2p_smsg_alloc"},
									[]any{alSym("call"), "rt_w2p_msg_alloc", 24},
								},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("msg0"), 0}, []any{alSym("ret"), 0, 2}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("msg0")}}},
							[]any{alSym("store"), alSym("i64"), alSym("mp"), 16, 24},
							[]any{alSym("store"), alSym("i64"), alSym("mp"), 24, alSym("vw")},
							[]any{alSym("store"), alSym("i64"), alSym("mp"), 32, 0},
							[]any{alSym("store"), alSym("i64"), alSym("mp"), 40, 0},
							[]any{alSym("ret"), alSym("msg0"), 0},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("vobj"), alSym("i64"), []any{alSym("-"), alSym("vw"), alSym("vtg")}},
						[]any{
							alSym("vhdr"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vobj")}, 0},
						},
						[]any{alSym("vsub"), alSym("i64"), []any{alSym("and"), alSym("vhdr"), 248}},
						[]any{alSym("vtotb"), alSym("i64"), []any{alSym("shr"), alSym("vhdr"), 8}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), []any{alSym("and"), alSym("vhdr"), 1799}, 0},
							[]any{alSym("u>="), alSym("vtotb"), 16},
							[]any{alSym("u<="), alSym("vtotb"), 4048},
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("vsub"), 16},
								[]any{alSym("=="), alSym("vsub"), 72},
								[]any{alSym("=="), alSym("vsub"), 216},
								[]any{alSym("=="), alSym("vsub"), 48},
								[]any{alSym("=="), alSym("vsub"), 56},
								[]any{alSym("=="), alSym("vsub"), 88},
								[]any{alSym("=="), alSym("vsub"), 136},
								[]any{alSym("=="), alSym("vsub"), 184},
								[]any{alSym("=="), alSym("vsub"), 248},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("msg1"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("allow_small"), 0},
											[]any{alSym("u<="), alSym("vtotb"), 208},
										},
										[]any{alSym("call"), "rt_w2p_smsg_alloc"},
										[]any{alSym("call"), "rt_w2p_msg_alloc", []any{alSym("+"), 24, alSym("vtotb")}},
									},
								},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("msg1"), 0}, []any{alSym("ret"), 0, 2}},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("msg1")}}},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("msg1"), 48}},
									[]any{alSym("i64->ptr"), alSym("vobj")},
									alSym("vtotb"),
								},
								[]any{alSym("store"), alSym("i64"), alSym("mp"), 16, []any{alSym("+"), 24, alSym("vtotb")}},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("mp"),
									24,
									[]any{alSym("or"), alSym("vtg"), -9223372036854775808},
								},
								[]any{alSym("store"), alSym("i64"), alSym("mp"), 32, alSym("vtotb")},
								[]any{alSym("store"), alSym("i64"), alSym("mp"), 40, 0},
								[]any{alSym("ret"), alSym("msg1"), 0},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("vtg"), 5},
							[]any{alSym("=="), alSym("vsub"), 104},
							[]any{alSym("=="), []any{alSym("and"), alSym("vhdr"), 1799}, 0},
							[]any{alSym("u>="), alSym("vtotb"), 16},
							[]any{alSym("u<="), alSym("vtotb"), 4048},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("vlen"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vobj")}, 8},
								},
								[]any{alSym("fe"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("vlen"), 3}}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u<="), alSym("fe"), alSym("vtotb")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("f"), alSym("i64"), 16}, []any{alSym("all_imm"), alSym("i64"), 1}},
									[]any{
										alSym("while"),
										[]any{alSym("u<"), alSym("f"), alSym("fe")},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("el"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vobj")}, alSym("f")},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("not"),
													[]any{
														alSym("or"),
														[]any{alSym("=="), []any{alSym("and"), alSym("el"), 7}, 0},
														[]any{
															alSym("and"),
															[]any{alSym(">="), alSym("el"), 0},
															[]any{alSym("=="), []any{alSym("and"), alSym("el"), 3}, 3},
														},
													},
												},
												[]any{alSym("progn"), []any{alSym("set!"), alSym("all_imm"), 0}, []any{alSym("break")}},
											},
										},
										[]any{alSym("set!"), alSym("f"), []any{alSym("+"), alSym("f"), 8}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("all_imm"), 0},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("msg2"),
													alSym("i64"),
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("!="), alSym("allow_small"), 0},
															[]any{alSym("u<="), alSym("vtotb"), 208},
														},
														[]any{alSym("call"), "rt_w2p_smsg_alloc"},
														[]any{alSym("call"), "rt_w2p_msg_alloc", []any{alSym("+"), 24, alSym("vtotb")}},
													},
												},
											},
											[]any{alSym("if"), []any{alSym("=="), alSym("msg2"), 0}, []any{alSym("ret"), 0, 2}},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("msg2")}}},
												[]any{
													alSym("memcpy"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("msg2"), 48}},
													[]any{alSym("i64->ptr"), alSym("vobj")},
													alSym("vtotb"),
												},
												[]any{alSym("store"), alSym("i64"), alSym("mp"), 16, []any{alSym("+"), 24, alSym("vtotb")}},
												[]any{
													alSym("store"),
													alSym("i64"),
													alSym("mp"),
													24,
													[]any{alSym("or"), alSym("vtg"), -9223372036854775808},
												},
												[]any{alSym("store"), alSym("i64"), alSym("mp"), 32, alSym("vtotb")},
												[]any{alSym("store"), alSym("i64"), alSym("mp"), 40, 0},
												[]any{alSym("ret"), alSym("msg2"), 0},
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
				alSym("let*"),
				[]any{
					[]any{alSym("st"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 112}}},
					[]any{alSym("sbuf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}},
					[]any{alSym("sht0"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 512}}},
					[]any{alSym("sht1"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8192}}},
					[]any{alSym("sref"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 256}}},
					[]any{alSym("stp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("st")}},
					[]any{alSym("root"), alSym("i64"), 0},
					[]any{alSym("scan"), alSym("i64"), 0},
				},
				[]any{alSym("store"), alSym("i64"), alSym("stp"), 0, alSym("sbuf")},
				[]any{alSym("store"), alSym("i64"), alSym("stp"), 8, 4096},
				[]any{alSym("store"), alSym("i64"), alSym("stp"), 16, 0},
				[]any{alSym("store"), alSym("i64"), alSym("stp"), 24, alSym("sht0")},
				[]any{alSym("store"), alSym("i64"), alSym("stp"), 32, 32},
				[]any{alSym("store"), alSym("i64"), alSym("stp"), 40, 0},
				[]any{alSym("store"), alSym("i64"), alSym("stp"), 48, 0},
				[]any{alSym("store"), alSym("i64"), alSym("stp"), 56, 0},
				[]any{alSym("store"), alSym("i64"), alSym("stp"), 64, 0},
				[]any{alSym("store"), alSym("i64"), alSym("stp"), 72, alSym("sref")},
				[]any{alSym("store"), alSym("i64"), alSym("stp"), 80, 32},
				[]any{alSym("store"), alSym("i64"), alSym("stp"), 88, 0},
				[]any{alSym("store"), alSym("i64"), alSym("stp"), 96, 0},
				[]any{alSym("store"), alSym("i64"), alSym("stp"), 104, alSym("sht1")},
				[]any{alSym("call-void"), "rt_w2p_zero_qwords", alSym("sht0"), 256},
				[]any{
					alSym("set!"),
					alSym("root"),
					[]any{alSym("call"), "rt_w2p_xf_val", alSym("st"), []any{alSym("val->i64"), alSym("v")}},
				},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{
							alSym("=="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48},
							0,
						},
						[]any{
							alSym("u<"),
							alSym("scan"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 16},
						},
					},
					[]any{
						alSym("set!"),
						alSym("scan"),
						[]any{alSym("call"), "rt_w2p_xf_pack_loop", alSym("st"), alSym("scan")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48},
								0,
							},
							[]any{
								alSym("u<"),
								alSym("scan"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 16},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("obj_p"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{
											alSym("+"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0},
											48,
										},
										alSym("scan"),
									},
								},
								[]any{
									alSym("totb"),
									alSym("i64"),
									[]any{
										alSym("shr"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj_p")}, 0},
										8,
									},
								},
							},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("fs"), alSym("i64")}, []any{alSym("fe"), alSym("i64")}},
								[]any{alSym("call"), "rt_w2p_xf_fields", alSym("obj_p")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("f"), alSym("i64"), alSym("fs")}},
									[]any{
										alSym("while"),
										[]any{
											alSym("and"),
											[]any{
												alSym("=="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48},
												0,
											},
											[]any{alSym("u<"), alSym("f"), alSym("fe")},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("fa"),
													alSym("i64"),
													[]any{
														alSym("+"),
														[]any{
															alSym("+"),
															[]any{
																alSym("+"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0},
																48,
															},
															alSym("scan"),
														},
														alSym("f"),
													},
												},
												[]any{
													alSym("fw"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fa")}, 0},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym(">"), alSym("fw"), 0},
													[]any{alSym("!="), []any{alSym("and"), alSym("fw"), 7}, 0},
													[]any{alSym("!="), []any{alSym("and"), alSym("fw"), 3}, 3},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("nw"),
															alSym("i64"),
															[]any{alSym("call"), "rt_w2p_xf_val", alSym("st"), alSym("fw")},
														},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{
															alSym("i64->ptr"),
															[]any{
																alSym("+"),
																[]any{
																	alSym("+"),
																	[]any{
																		alSym("+"),
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0},
																		48,
																	},
																	alSym("scan"),
																},
																alSym("f"),
															},
														},
														0,
														alSym("nw"),
													},
												},
											},
										},
										[]any{alSym("set!"), alSym("f"), []any{alSym("+"), alSym("f"), 8}},
									},
								},
							},
							[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{
							alSym("=="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48},
							0,
						},
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 56},
							0,
						},
					},
					[]any{
						alSym("call"),
						"rt_w2p_xf_reserve",
						alSym("st"),
						[]any{
							alSym("shl"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 88},
							3,
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("status"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 48},
						},
						[]any{
							alSym("used"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 16},
						},
						[]any{
							alSym("nref"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 88},
						},
						[]any{
							alSym("plen"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("+"), 24, alSym("used")}, []any{alSym("shl"), alSym("nref"), 3}},
						},
						[]any{
							alSym("need"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("+"), alSym("plen"), 4119}, -4096},
						},
						[]any{alSym("msg"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("status"), 0},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 56},
								0,
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("cap"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 8},
								},
							},
							[]any{
								alSym("set!"),
								alSym("msg"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 56, 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("keep"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("arch-id")}, 1},
											[]any{alSym("and"), []any{alSym("+"), alSym("need"), 16383}, -16384},
											alSym("need"),
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("<"), []any{alSym("call"), "rt_w2p_xf_blk_cls", alSym("cap")}, 0},
										[]any{alSym(">="), []any{alSym("-"), alSym("cap"), alSym("keep")}, 65536},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("sys-void"),
											alSym("munmap"),
											[]any{alSym("+"), alSym("msg"), alSym("keep")},
											[]any{alSym("-"), alSym("cap"), alSym("keep")},
										},
										[]any{alSym("set!"), alSym("cap"), alSym("keep")},
									},
								},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 0, 0},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 8, alSym("cap")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("status"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("set!"),
									alSym("msg"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("allow_small"), 0},
											[]any{alSym("u<="), alSym("plen"), 232},
										},
										[]any{alSym("call"), "rt_w2p_smsg_alloc"},
										[]any{alSym("call"), "rt_w2p_msg_alloc", alSym("plen")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("msg"), 0},
									[]any{alSym("set!"), alSym("status"), 2},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("need"), 4096},
											[]any{
												alSym("progn"),
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 0, 0},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 8, alSym("need")},
											},
										},
										[]any{
											alSym("memcpy"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("msg"), 48}},
											[]any{
												alSym("i64->ptr"),
												[]any{
													alSym("+"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0},
													48,
												},
											},
											alSym("used"),
										},
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("status"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("msg")},
								16,
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("nref"), 0},
									[]any{alSym("or"), alSym("plen"), 288230376151711744},
									alSym("plen"),
								},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 24, alSym("root")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 32, alSym("used")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 40, alSym("nref")},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("nref"), 0},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("msg"), 48}, alSym("used")}},
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 72},
									},
									[]any{alSym("shl"), alSym("nref"), 3},
								},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_w2p_xf_release_refs",
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 72},
							alSym("nref"),
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 56},
							0,
						},
						[]any{
							alSym("call-void"),
							"rt_w2p_xf_blk_release",
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0},
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 64},
							0,
						},
						[]any{
							alSym("call-void"),
							"rt_w2p_xf_blk_release",
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 24},
							[]any{
								alSym("shl"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 32},
								4,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 96},
							0,
						},
						[]any{
							alSym("sys-void"),
							alSym("munmap"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 72},
							[]any{
								alSym("shl"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 80},
								3,
							},
						},
					},
					[]any{alSym("ret"), alSym("msg"), alSym("status")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xfer_pack",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w2p_xfer_pack_opt", alSym("v"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xfer_fail_msg",
			[]any{[]any{alSym("status"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("status"), 3},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_w2p_msg_xfer_big"}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("status"), 1},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_w2p_msg_xfer_cell"}},
			},
			[]any{alSym("ret"), []any{alSym("data"), "rt_d_w2p_msg_xfer_bad"}},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xfer_raise",
			[]any{[]any{alSym("status"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("status"), 2},
				[]any{alSym("call-void"), "rt_gc_oom"},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("m"), alSym("val"), []any{alSym("call"), "rt_w2p_xfer_fail_msg", alSym("status")}}},
				[]any{alSym("tailcall"), "rt_fatal_str", alSym("m")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xf_reloc_range",
			[]any{[]any{alSym("dst"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("p"), alSym("i64"), alSym("dst")},
					[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("dst"), alSym("n")}},
					[]any{alSym("bias"), alSym("i64"), []any{alSym("xor"), alSym("dst"), -9223372036854775808}},
					[]any{alSym("has_fut"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("p"), alSym("end")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
							[]any{alSym("hdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 0}},
							[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
							[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 8},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("w0"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 8}},
									[]any{alSym("w1"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 16}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("<"), alSym("w0"), 0},
										[]any{alSym("!="), []any{alSym("and"), alSym("w0"), 7}, 0},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("pp"),
										8,
										[]any{alSym("+"), alSym("w0"), alSym("bias")},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("<"), alSym("w1"), 0},
										[]any{alSym("!="), []any{alSym("and"), alSym("w1"), 7}, 0},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("pp"),
										16,
										[]any{alSym("+"), alSym("w1"), alSym("bias")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("sub"), 16},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sub"), 104},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("fe0"),
												alSym("i64"),
												[]any{
													alSym("+"),
													16,
													[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("pp"), 8}, 3},
												},
											},
											[]any{
												alSym("fe"),
												alSym("i64"),
												[]any{alSym("if"), []any{alSym("u>"), alSym("fe0"), alSym("totb")}, alSym("totb"), alSym("fe0")},
											},
											[]any{alSym("f"), alSym("i64"), 16},
										},
										[]any{
											alSym("while"),
											[]any{alSym("u<"), alSym("f"), alSym("fe")},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), alSym("f")}}},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("<"), alSym("w"), 0},
														[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("pp"),
														alSym("f"),
														[]any{alSym("+"), alSym("w"), alSym("bias")},
													},
												},
											},
											[]any{alSym("set!"), alSym("f"), []any{alSym("+"), alSym("f"), 8}},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sub"), 232},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("f"), alSym("i64"), 16}},
											[]any{
												alSym("while"),
												[]any{alSym("u<"), alSym("f"), alSym("totb")},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), alSym("f")}}},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("<"), alSym("w"), 0},
															[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															alSym("pp"),
															alSym("f"),
															[]any{alSym("+"), alSym("w"), alSym("bias")},
														},
													},
												},
												[]any{alSym("set!"), alSym("f"), []any{alSym("+"), alSym("f"), 8}},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("sub"), 168},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 16}}},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("<"), alSym("w"), 0},
														[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														alSym("pp"),
														16,
														[]any{alSym("+"), alSym("w"), alSym("bias")},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("sub"), 32},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("f"), alSym("i64"), 32}},
													[]any{
														alSym("while"),
														[]any{alSym("u<"), alSym("f"), alSym("totb")},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), alSym("f")}}},
															[]any{
																alSym("if"),
																[]any{
																	alSym("and"),
																	[]any{alSym("<"), alSym("w"), 0},
																	[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
																},
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	alSym("pp"),
																	alSym("f"),
																	[]any{alSym("+"), alSym("w"), alSym("bias")},
																},
															},
														},
														[]any{alSym("set!"), alSym("f"), []any{alSym("+"), alSym("f"), 8}},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("or"),
														[]any{alSym("=="), alSym("sub"), 24},
														[]any{alSym("=="), alSym("sub"), 40},
														[]any{alSym("=="), alSym("sub"), 120},
														[]any{alSym("=="), alSym("sub"), 152},
														[]any{alSym("=="), alSym("sub"), 176},
														[]any{alSym("=="), alSym("sub"), 200},
													},
													[]any{
														alSym("progn"),
														[]any{
															alSym("let"),
															[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 8}}},
															[]any{
																alSym("if"),
																[]any{
																	alSym("and"),
																	[]any{alSym("<"), alSym("w"), 0},
																	[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
																},
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	alSym("pp"),
																	8,
																	[]any{alSym("+"), alSym("w"), alSym("bias")},
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("sub"), 176},
															[]any{
																alSym("let"),
																[]any{[]any{alSym("pend"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 16}}},
																[]any{
																	alSym("if"),
																	[]any{
																		alSym("and"),
																		[]any{alSym("!="), alSym("pend"), 0},
																		[]any{alSym("!="), alSym("pend"), 1},
																		[]any{alSym("!="), alSym("pend"), 2},
																	},
																	[]any{alSym("set!"), alSym("has_fut"), 1},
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
						[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), alSym("totb")}},
					},
				},
				[]any{alSym("ret"), alSym("has_fut")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_xfer_unpack",
			[]any{[]any{alSym("msg"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("msg"), 0},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), []any{nil}}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("msg")}},
					[]any{alSym("root"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("mp"), 24}},
					[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("mp"), 32}},
					[]any{alSym("nref"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("mp"), 40}},
					[]any{
						alSym("dst"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("n"), 0},
							0,
							[]any{alSym("call"), "rt_alloc", alSym("n")},
						},
					},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("nref")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("e"),
								alSym("i64"),
								[]any{
									alSym("loadx"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("msg"), 48}, alSym("n")}},
									alSym("i"),
									8,
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("e"), 7}, 1},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("call"), "rt_w2p_sbin_register", []any{alSym("-"), alSym("e"), 1}},
									0,
								},
								[]any{alSym("call-void"), "rt_gc_oom"},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 0},
					[]any{alSym("ret"), []any{alSym("i64->val"), alSym("root")}},
				},
				[]any{
					alSym("memcpy"),
					[]any{alSym("i64->ptr"), alSym("dst")},
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("msg"), 48}},
					alSym("n"),
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("call"), "rt_w2p_xf_reloc_range", alSym("dst"), alSym("n")}, 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("p"), alSym("i64"), alSym("dst")},
							[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("dst"), alSym("n")}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u<"), alSym("p"), alSym("end")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("hdr"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("and"), alSym("hdr"), 248}, 176},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("pend"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 16},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("pend"), 0},
												[]any{alSym("!="), alSym("pend"), 1},
												[]any{alSym("!="), alSym("pend"), 2},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("call"), "rt_w1s_fut_weak_reg", alSym("p"), alSym("pend"), 0}, 0},
												[]any{alSym("call-void"), "rt_gc_oom"},
												[]any{
													alSym("xadd"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pend"), 56}},
													0,
													1,
												},
											},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("p"),
									[]any{alSym("+"), alSym("p"), []any{alSym("shr"), alSym("hdr"), 8}},
								},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("<"), alSym("root"), 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("root"), 7}, 0},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("i64->val"),
							[]any{alSym("+"), alSym("root"), []any{alSym("xor"), alSym("dst"), -9223372036854775808}},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), alSym("root")}},
			},
		},
	}
}

// Alien-S let* bindings for t = w & 0x7f.. and out = the i64 variable w with every ASCII A-Z byte lane folded to
// a-z: the lane test ((t + 0x3f..) ^ (t + 0x25..)) & ~(w | 0x7f..) is branch-free and exact for all 256 byte
// values (lanes >= 0x80 never fold), matching rt_w2p_copy_lower and rt_d_w2p_lc256.
func xaAirRtW2pLcBinds(w any, tv any, out any) any {
	return []any{
		[]any{tv, alSym("i64"), []any{alSym("and"), w, 9187201950435737471}},
		[]any{
			out,
			alSym("i64"),
			[]any{
				alSym("or"),
				w,
				[]any{
					alSym("shr"),
					[]any{
						alSym("and"),
						[]any{
							alSym("xor"),
							[]any{alSym("+"), tv, 4557430888798830399},
							[]any{alSym("+"), tv, 2676586395008836901},
						},
						[]any{alSym("xor"), []any{alSym("or"), w, 9187201950435737471}, -1},
					},
					2,
				},
			},
		},
	}
}

// Alien-S let* bindings of the 2..4-byte class word lw: without fold, raw little-endian bytes (using a masked i32
// load for k=3 when str-safe guarantees an Alien string with NUL terminator); with fold, SWAR-lowercased in place.
func xaAirRtW2pClsBinds(fold any, strSafe any, k any) any {
	rawExpr := func() any {
		if (k == 2) {
			return []any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("bp"), 0}}
		} else if (k == 3) {
			if alTruthy(strSafe) {
				return []any{
					alSym("and"),
					[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("bp"), 0}},
					16777215,
				}
			} else {
				return []any{
					alSym("or"),
					[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("bp"), 0}},
					[]any{
						alSym("shl"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("bp"), 2}},
						16,
					},
				}
			}
		} else {
			return []any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("bp"), 0}}
		}
	}()
	if alTruthy(fold) {
		return alCons([]any{alSym("w"), alSym("i64"), rawExpr}, xaAirRtW2pLcBinds(alSym("w"), alSym("t1"), alSym("lw")))
	} else {
		return []any{[]any{alSym("lw"), alSym("i64"), rawExpr}}
	}
}

// Alien-S statements probing the symbol table with hash h bound by the enclosing let*: load the bucket head (plain
// indexed load on x86-64, whose loads already have acquire order; load-acq elsewhere), walk the chain checking the
// exact name predicate `match` directly (no redundant [cur+16]==h compare for <=16B classes). Probe the head
// before entering the chain loop, so a first-hit lookup falls through instead of jumping into a loop header.
func xaAirRtW2pSymProbe(match any, miss any) any {
	probe := []any{
		alSym("let"),
		[]any{
			[]any{
				alSym("nvp"),
				alSym("ptr"),
				[]any{
					alSym("i64->ptr"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
				},
			},
		},
		[]any{
			alSym("if"),
			match,
			[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("+"), alSym("cur"), 3}}},
		},
	}
	next := []any{
		alSym("set!"),
		alSym("cur"),
		[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
	}
	return []any{
		[]any{
			alSym("impl"),
			[]any{
				alSym("x86-64"),
				[]any{
					alSym("set!"),
					alSym("cur"),
					[]any{
						alSym("loadx"),
						alSym("i64"),
						[]any{
							alSym("i64->ptr"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
								0,
							},
						},
						[]any{alSym("and"), alSym("h"), 16383},
						8,
						0,
					},
				},
			},
			[]any{
				alSym("portable"),
				[]any{
					alSym("set!"),
					alSym("cur"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{
							alSym("i64->ptr"),
							[]any{
								alSym("+"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
									0,
								},
								[]any{alSym("shl"), []any{alSym("and"), alSym("h"), 16383}, 3},
							},
						},
						0,
					},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("!="), alSym("cur"), 0},
			[]any{
				alSym("progn"),
				probe,
				next,
				[]any{alSym("while"), []any{alSym("!="), alSym("cur"), 0}, probe, next},
			},
		},
		miss,
	}
}

// Miss statement of a class lookup: the case-folding lookups (fold) insert through rt_intern_buf_miss with length nlen;
// the raw lookups retry the name in their folding twin `twin` (rt_w2p_intern_fold or rt_w2p_intern_long_fold).
func xaAirRtW2pClsMiss(fold any, nlen any, twin any) any {
	if alTruthy(fold) {
		return []any{
			alSym("tailcall"),
			"rt_intern_buf_miss",
			[]any{alSym("ptr->i64"), alSym("bp")},
			nlen,
			[]any{alSym("and"), alSym("h"), 16383},
			alSym("h"),
		}
	} else {
		return []any{alSym("tailcall"), twin, []any{alSym("ptr->i64"), alSym("bp")}, alSym("n")}
	}
}

// One 1-imul keyed bijective lookup for 0..4B classes (where input fits in 32 bits and multiplier y is independent
// of input bytes, so m = (x_expr ^ seed) * (y_expr | 1), h = m ^ (m >> 32) achieves full SAC avalanche across all
// bucket/HAMT bits without 128-bit mul/umulh), then probes the bucket for `match` or runs `miss`.
func xaAirRtW2pSymLookupShort(binds any, xExpr any, yExpr any, match any, miss any) any {
	return alCons(alSym("let*"), alCons(xaAirRtW2pAppend(
		binds,
		[]any{
			[]any{
				alSym("seed"),
				alSym("i64"),
				[]any{
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_hash_seed"}},
					0,
				},
			},
			[]any{
				alSym("hm"),
				alSym("i64"),
				[]any{alSym("*"), []any{alSym("xor"), xExpr, alSym("seed")}, []any{alSym("or"), yExpr, 1}},
			},
			[]any{
				alSym("h"),
				alSym("i64"),
				[]any{alSym("xor"), alSym("hm"), []any{alSym("shr"), alSym("hm"), 32}},
			},
			[]any{alSym("cur"), alSym("i64"), 0},
		},
	), xaAirRtW2pSymProbe(match, miss)))
}

// One 128-bit wymix lookup for 5..16B names (64-bit packed inputs needing full 128-bit product mixing):
// m = wymix(lw ^ seed, y), h = m ^ (m >> 32), then probes the bucket for `match` or runs `miss`.
func xaAirRtW2pSymLookup(binds any, y any, match any, miss any) any {
	return alCons(alSym("let*"), alCons(xaAirRtW2pAppend(
		binds,
		[]any{
			[]any{
				alSym("seed"),
				alSym("i64"),
				[]any{
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_hash_seed"}},
					0,
				},
			},
			[]any{alSym("x"), alSym("i64"), []any{alSym("xor"), alSym("lw"), alSym("seed")}},
			[]any{alSym("y"), alSym("i64"), y},
			[]any{
				alSym("hm"),
				alSym("i64"),
				[]any{
					alSym("xor"),
					[]any{alSym("*"), alSym("x"), alSym("y")},
					[]any{alSym("umulh"), alSym("x"), alSym("y")},
				},
			},
			[]any{
				alSym("h"),
				alSym("i64"),
				[]any{alSym("xor"), alSym("hm"), []any{alSym("shr"), alSym("hm"), 32}},
			},
			[]any{alSym("cur"), alSym("i64"), 0},
		},
	), xaAirRtW2pSymProbe(match, miss)))
}

// Match test of the 1..4-byte classes: the stored name has length nlen and its word `sword` equals lw.
func xaAirRtW2pSymMatch(nlen any, sword any) any {
	return []any{
		alSym("and"),
		[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("nvp"), 6}, nlen},
		[]any{alSym("=="), sword, alSym("lw")},
	}
}

// Alien-S dispatch over length classes 0..7 for bp and n < 8 (when long-opt is non-nil, n >= 8 branches to long-opt).
// 0..4B hashes lw with 1-imul keyed mix; 5..7B packs the overlapping u32 halves into 64-bit lw and hashes with
// 128-bit wymix(lw ^ seed, seed + K + n) for unbiased SAC across all bits; fold=t SWAR-lowercases first.
func xaAirRtW2pInternShortClasses(fold any, strSafe any, longOpt any) any {
	cls47 := []any{
		alSym("if"),
		[]any{alSym("=="), alSym("n"), 4},
		xaAirRtW2pSymLookupShort(
			xaAirRtW2pClsBinds(fold, strSafe, 4),
			alSym("lw"),
			[]any{alSym("+"), alSym("seed"), 2135587865},
			xaAirRtW2pSymMatch(
				4,
				[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("nvp"), 14}},
			),
			xaAirRtW2pClsMiss(fold, 4, "rt_w2p_intern_fold"),
		),
		xaAirRtW2pSymLookup(
			func() any {
				if alTruthy(fold) {
					return alCons([]any{
						alSym("w0"),
						alSym("i64"),
						[]any{
							alSym("or"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("bp"), 0}},
							[]any{
								alSym("shl"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i32"), []any{alSym("ptr+"), alSym("bp"), alSym("n")}, -4},
								},
								32,
							},
						},
					}, xaAirRtW2pLcBinds(alSym("w0"), alSym("t1"), alSym("lw")))
				} else {
					return []any{
						[]any{
							alSym("lw"),
							alSym("i64"),
							[]any{
								alSym("or"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("bp"), 0}},
								[]any{
									alSym("shl"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("ptr+"), alSym("bp"), alSym("n")}, -4},
									},
									32,
								},
							},
						},
					}
				}
			}(),
			[]any{alSym("+"), []any{alSym("+"), alSym("seed"), alSym("n")}, 2135587861},
			[]any{
				alSym("and"),
				[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("nvp"), 6}, alSym("n")},
				[]any{
					alSym("=="),
					[]any{
						alSym("or"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("nvp"), 14}},
						[]any{
							alSym("shl"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i32"), []any{alSym("ptr+"), alSym("nvp"), alSym("n")}, 10},
							},
							32,
						},
					},
					alSym("lw"),
				},
			},
			xaAirRtW2pClsMiss(fold, alSym("n"), "rt_w2p_intern_fold"),
		),
	}
	return []any{
		alSym("if"),
		[]any{alSym("u<"), alSym("n"), 4},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("n"), 3},
			xaAirRtW2pSymLookupShort(
				xaAirRtW2pClsBinds(fold, strSafe, 3),
				alSym("lw"),
				[]any{alSym("+"), alSym("seed"), 2135587864},
				xaAirRtW2pSymMatch(
					3,
					[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("nvp"), 14}},
				),
				xaAirRtW2pClsMiss(fold, 3, "rt_w2p_intern_fold"),
			),
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("n"), 2},
				xaAirRtW2pSymLookupShort(
					xaAirRtW2pClsBinds(fold, strSafe, 2),
					alSym("lw"),
					[]any{alSym("+"), alSym("seed"), 2135587863},
					xaAirRtW2pSymMatch(
						2,
						[]any{
							alSym("and"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("nvp"), 14}},
							65535,
						},
					),
					xaAirRtW2pClsMiss(fold, 2, "rt_w2p_intern_fold"),
				),
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 0},
					[]any{alSym("tailcall"), "rt_w2p_intern_empty", []any{alSym("ptr->i64"), alSym("bp")}},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("lw"),
								alSym("i64"),
								func() any {
									if alTruthy(fold) {
										return []any{
											alSym("zext"),
											alSym("i64"),
											[]any{
												alSym("loadx"),
												alSym("i8"),
												[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_lc256"}}},
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("bp"), 0}},
												1,
												0,
											},
										}
									} else {
										return []any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("bp"), 0}}
									}
								}(),
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("lw"), 116},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("tv"), alSym("i64"), []any{alSym("val->i64"), []any{alSym("true")}}}},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym("!="), alSym("tv"), 0}, []any{alSym("!="), alSym("tv"), 7}},
									[]any{alSym("ret"), []any{alSym("i64->val"), alSym("tv")}},
								},
							},
						},
						xaAirRtW2pSymLookupShort(
							nil,
							alSym("lw"),
							[]any{alSym("+"), alSym("seed"), 2135587862},
							xaAirRtW2pSymMatch(
								1,
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("nvp"), 14}},
							),
							xaAirRtW2pClsMiss(fold, 1, "rt_w2p_intern_fold"),
						),
					},
				},
			},
		},
		func() any { if (longOpt == nil) { return cls47 }; return []any{alSym("if"), []any{alSym("u>="), alSym("n"), 8}, longOpt, cls47} }(),
	}
}

// rt_w2p_intern_ptr_core (fold nil), the lock-free bucket-table lookup behind arbitrary-buffer interning, and its
// case-folding twin rt_w2p_intern_fold (fold t): n >= 8 routes to rt_intern_buf_long / rt_w2p_intern_long_fold.
func xaAirRtW2pInternPtrRoutine(fold any) any {
	return []any{
		alSym("routine"),
		func() any { if alTruthy(fold) { return "rt_w2p_intern_fold" }; return "rt_w2p_intern_ptr_core" }(),
		[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("buf")}}},
			xaAirRtW2pInternShortClasses(
				fold,
				nil,
				[]any{
					alSym("tailcall"),
					func() any { if alTruthy(fold) { return "rt_w2p_intern_long_fold" }; return "rt_intern_buf_long" }(),
					[]any{alSym("ptr->i64"), alSym("bp")},
					alSym("n"),
				},
			),
		},
	}
}

// rt_w2p_intern_str_short: frameless n < 8 bucket-table lookup for known Alien string buffers (miss path of
// rt_str_range_to_sym); omits n >= 8 and uses a masked 32-bit load for n == 3 (in-bounds via NUL terminator).
func xaAirRtW2pInternStrShortRoutine() any {
	return []any{
		alSym("routine"),
		"rt_w2p_intern_str_short",
		[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("buf")}}},
			xaAirRtW2pInternShortClasses(nil, true, nil),
		},
	}
}

// rt_str_range_to_sym, the fused (sym (slice s i j)) entry (overrides W1): frameless tag/bounds checks, then
// epoch-guarded 1..7B cache probe (TC+81920, 1024x16B) and direct tailcall to rt_intern_buf_long for 8..512B.
// That path probes the 8..16B cache (TC+98304, 512x32B); both 16 KiB tables are touched only on cache use.
func xaAirRtW2pSrsymRoutine() any {
	return []any{
		alSym("routine"),
		"rt_str_range_to_sym",
		[]any{
			[]any{alSym("s"), alSym("val")},
			[]any{alSym("i"), alSym("val")},
			[]any{alSym("j"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("p"), alSym("i64"), []any{alSym("+"), []any{alSym("val->i64"), alSym("s")}, 14}},
				[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("i")}},
				[]any{alSym("wj"), alSym("i64"), []any{alSym("val->i64"), alSym("j")}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{alSym("or"), alSym("p"), []any{alSym("or"), alSym("wi"), alSym("wj")}},
						7,
					},
					0,
				},
				[]any{
					alSym("tailcall"),
					"rt_w2p_srsym_slow",
					[]any{alSym("i64->val"), []any{alSym("-"), alSym("p"), 14}},
					[]any{alSym("i64->val"), alSym("wi")},
					[]any{alSym("i64->val"), alSym("wj")},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("slen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, -8},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u>"), alSym("wi"), alSym("wj")},
						[]any{alSym("u>"), alSym("wj"), []any{alSym("shl"), alSym("slen"), 3}},
					},
					[]any{
						alSym("tailcall"),
						"rt_w2p_srsym_slow",
						[]any{alSym("i64->val"), []any{alSym("-"), alSym("p"), 14}},
						[]any{alSym("i64->val"), alSym("wi")},
						[]any{alSym("i64->val"), alSym("wj")},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("sar"), []any{alSym("-"), alSym("wj"), alSym("wi")}, 3},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("buf"), alSym("i64"), []any{alSym("+"), alSym("p"), alSym("si")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u<"), []any{alSym("-"), alSym("n"), 1}, 7},
								[]any{alSym("u<="), []any{alSym("+"), alSym("si"), 8}, alSym("slen")},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("raw"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("buf")}, 0},
									},
									[]any{
										alSym("mask"),
										alSym("i64"),
										[]any{
											alSym("loadx"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_mask8"}}},
											alSym("n"),
											8,
											0,
										},
									},
									[]any{
										alSym("key"),
										alSym("i64"),
										[]any{
											alSym("or"),
											[]any{alSym("and"), alSym("raw"), alSym("mask")},
											[]any{alSym("shl"), alSym("n"), 56},
										},
									},
									[]any{
										alSym("off"),
										alSym("i64"),
										[]any{
											alSym("and"),
											[]any{alSym("shr"), []any{alSym("*"), alSym("key"), -7046029254386353131}, 50},
											16368,
										},
									},
									[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
									[]any{
										alSym("ep"),
										alSym("i64"),
										[]any{
											alSym("+"),
											[]any{
												alSym("+"),
												[]any{alSym("tc-load"), alSym("gc-minor-cnt")},
												[]any{alSym("tc-load"), alSym("gc-major-cnt")},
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
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73712}},
											0,
										},
										alSym("ep"),
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("ent"),
												alSym("ptr"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("tc"), 81920}, alSym("off")}},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("ent"), 0}, alSym("key")},
											[]any{alSym("ret"), []any{alSym("load"), alSym("val"), alSym("ent"), 8}},
										},
									},
								},
								[]any{
									alSym("tailcall"),
									"rt_w2p_sym_c1_miss",
									alSym("buf"),
									alSym("n"),
									alSym("key"),
									alSym("off"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("n"), 8},
							[]any{alSym("tailcall"), "rt_w2p_intern_str_short", alSym("buf"), alSym("n")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("n"), 512},
							[]any{
								alSym("tailcall"),
								"rt_w2p_srsym_slow",
								[]any{alSym("i64->val"), []any{alSym("-"), alSym("p"), 14}},
								[]any{alSym("i64->val"), alSym("wi")},
								[]any{alSym("i64->val"), alSym("wj")},
							},
						},
						[]any{alSym("tailcall"), "rt_intern_buf_long", alSym("buf"), alSym("n")},
					},
				},
			},
		},
	}
}

// rt_w2p_intern_long_core (fold nil) and its case-folding twin rt_w2p_intern_long_fold (fold t), the 8..16-byte
// bucket-table lookups (n >= 17: rt_w2p_intern_xlong, resp. its twin): qwords lw = q[0], b = q[n-8] hash as m =
// wymix(lw ^ seed, b ^ (seed + K + n)), h = m ^ (m >> 32); the twin inserts on a miss, the raw lookup retries folded.
func xaAirRtW2pInternLongRoutine(fold any) any {
	return []any{
		alSym("routine"),
		func() any { if alTruthy(fold) { return "rt_w2p_intern_long_fold" }; return "rt_w2p_intern_long_core" }(),
		[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("buf")}}},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("n"), 16},
				[]any{
					alSym("tailcall"),
					func() any { if alTruthy(fold) { return "rt_w2p_intern_xlong_fold" }; return "rt_w2p_intern_xlong" }(),
					[]any{alSym("ptr->i64"), alSym("bp")},
					alSym("n"),
				},
			},
			xaAirRtW2pSymLookup(
				func() any {
					if alTruthy(fold) {
						return alCons([]any{alSym("wa"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 0}}, xaAirRtW2pAppend(
							xaAirRtW2pLcBinds(alSym("wa"), alSym("ta"), alSym("lw")),
							alCons([]any{
								alSym("wb"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("ptr+"), alSym("bp"), alSym("n")}, -8},
							}, xaAirRtW2pLcBinds(alSym("wb"), alSym("tb"), alSym("b"))),
						))
					} else {
						return []any{
							[]any{alSym("lw"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 0}},
							[]any{
								alSym("b"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("ptr+"), alSym("bp"), alSym("n")}, -8},
							},
						}
					}
				}(),
				[]any{
					alSym("xor"),
					alSym("b"),
					[]any{alSym("+"), []any{alSym("+"), alSym("seed"), alSym("n")}, 2135587861},
				},
				[]any{
					alSym("and"),
					[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("nvp"), 6}, alSym("n")},
					[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("nvp"), 14}, alSym("lw")},
					[]any{
						alSym("=="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("ptr+"), alSym("nvp"), alSym("n")}, 6},
						alSym("b"),
					},
				},
				xaAirRtW2pClsMiss(fold, alSym("n"), "rt_w2p_intern_long_fold"),
			),
		},
	}
}

// Final let* bindings of the n >= 17-byte hash, from the last two qwords la and lb and the absorbed acc.
func xaAirRtW2pSymHashTail() any {
	return []any{
		[]any{alSym("xa"), alSym("i64"), []any{alSym("xor"), alSym("la"), alSym("seed")}},
		[]any{alSym("yb"), alSym("i64"), []any{alSym("xor"), alSym("lb"), alSym("acc")}},
		[]any{
			alSym("hm"),
			alSym("i64"),
			[]any{
				alSym("xor"),
				[]any{alSym("*"), alSym("xa"), alSym("yb")},
				[]any{alSym("umulh"), alSym("xa"), alSym("yb")},
			},
		},
		[]any{
			alSym("h"),
			alSym("i64"),
			[]any{alSym("xor"), alSym("hm"), []any{alSym("shr"), alSym("hm"), 32}},
		},
	}
}

// Alien-S let* binding h, the keyed wymix hash of the n >= 17-byte name at buf, around `body`: acc = seed + K + n
// absorbs each prefix qword before the last 16 bytes via keyed 128-bit wymix(acc, q ^ seed), then finishes with
// 128-bit keyed wymix(q[n-16] ^ seed, q[n-8] ^ acc), h = m ^ (m >> 32).
func xaAirRtW2pSymHashLet(fold any, body any) any {
	return []any{
		alSym("let*"),
		[]any{
			[]any{
				alSym("seed"),
				alSym("i64"),
				[]any{
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_hash_seed"}},
					0,
				},
			},
			[]any{
				alSym("acc"),
				alSym("i64"),
				[]any{alSym("+"), []any{alSym("+"), alSym("seed"), alSym("n")}, 2135587861},
			},
			[]any{alSym("p"), alSym("i64"), alSym("buf")},
			[]any{
				alSym("e"),
				alSym("i64"),
				[]any{alSym("+"), alSym("buf"), []any{alSym("-"), alSym("n"), 16}},
			},
		},
		[]any{
			alSym("while"),
			[]any{alSym("u<"), alSym("p"), alSym("e")},
			[]any{
				alSym("let*"),
				func() any {
					if alTruthy(fold) {
						return alCons([]any{
							alSym("w"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
						}, xaAirRtW2pAppend(
							xaAirRtW2pLcBinds(alSym("w"), alSym("t1"), alSym("lw")),
							[]any{[]any{alSym("x"), alSym("i64"), []any{alSym("xor"), alSym("lw"), alSym("seed")}}},
						))
					} else {
						return []any{
							[]any{
								alSym("x"),
								alSym("i64"),
								[]any{
									alSym("xor"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
									alSym("seed"),
								},
							},
						}
					}
				}(),
				[]any{
					alSym("set!"),
					alSym("acc"),
					[]any{
						alSym("xor"),
						[]any{alSym("*"), alSym("acc"), alSym("x")},
						[]any{alSym("umulh"), alSym("acc"), alSym("x")},
					},
				},
				[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 8}},
			},
		},
		alCons(alSym("let*"), alCons(func() any {
			if alTruthy(fold) {
				return alCons([]any{
					alSym("wa"),
					alSym("i64"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("e")}, 0},
				}, xaAirRtW2pAppend(
					xaAirRtW2pLcBinds(alSym("wa"), alSym("ta"), alSym("la")),
					alCons([]any{
						alSym("wb"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("e")}, 8},
					}, xaAirRtW2pAppend(
						xaAirRtW2pLcBinds(alSym("wb"), alSym("tb"), alSym("lb")),
						xaAirRtW2pSymHashTail(),
					)),
				))
			} else {
				return alCons([]any{
					alSym("la"),
					alSym("i64"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("e")}, 0},
				}, alCons([]any{
					alSym("lb"),
					alSym("i64"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("e")}, 8},
				}, xaAirRtW2pSymHashTail()))
			}
		}(), body)),
	}
}

// rt_w2p_sym_hash, the case-folding n >= 17-byte name hash (rt_w2p_intern_xlong_fold and the cold string->symbol path).
func xaAirRtW2pSymHashRoutine() any {
	return []any{
		alSym("routine"),
		"rt_w2p_sym_hash",
		[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard")},
		xaAirRtW2pSymHashLet(true, []any{[]any{alSym("ret"), alSym("h")}}),
	}
}

// rt_w2p_intern_xlong, the frameless n >= 17 lookup: zero-loop 3-qword fast path for 17..24B (q0, q[n-16], q[n-8]
// loaded once and compared directly in registers), and general loop for n >= 25B; misses retry folded.
func xaAirRtW2pInternXlongRoutine() any {
	return []any{
		alSym("routine"),
		"rt_w2p_intern_xlong",
		[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("if"),
			[]any{alSym("u>"), alSym("n"), 1024},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("tailcall"), "rt_w2p_sb_sym_cap"},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("u<="), alSym("n"), 24},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("buf")}},
					[]any{
						alSym("seed"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_hash_seed"}},
							0,
						},
					},
					[]any{alSym("q0"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 0}},
					[]any{
						alSym("e"),
						alSym("ptr"),
						[]any{alSym("ptr+"), alSym("bp"), []any{alSym("-"), alSym("n"), 16}},
					},
					[]any{alSym("la"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("e"), 0}},
					[]any{alSym("lb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("e"), 8}},
					[]any{
						alSym("acc0"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("+"), alSym("seed"), alSym("n")}, 2135587861},
					},
					[]any{alSym("x0"), alSym("i64"), []any{alSym("xor"), alSym("q0"), alSym("seed")}},
					[]any{
						alSym("acc"),
						alSym("i64"),
						[]any{
							alSym("xor"),
							[]any{alSym("*"), alSym("acc0"), alSym("x0")},
							[]any{alSym("umulh"), alSym("acc0"), alSym("x0")},
						},
					},
					[]any{alSym("xa"), alSym("i64"), []any{alSym("xor"), alSym("la"), alSym("seed")}},
					[]any{alSym("yb"), alSym("i64"), []any{alSym("xor"), alSym("lb"), alSym("acc")}},
					[]any{
						alSym("hm"),
						alSym("i64"),
						[]any{
							alSym("xor"),
							[]any{alSym("*"), alSym("xa"), alSym("yb")},
							[]any{alSym("umulh"), alSym("xa"), alSym("yb")},
						},
					},
					[]any{
						alSym("h"),
						alSym("i64"),
						[]any{alSym("xor"), alSym("hm"), []any{alSym("shr"), alSym("hm"), 32}},
					},
					[]any{alSym("cur"), alSym("i64"), 0},
				},
				[]any{
					alSym("impl"),
					[]any{
						alSym("x86-64"),
						[]any{
							alSym("set!"),
							alSym("cur"),
							[]any{
								alSym("loadx"),
								alSym("i64"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
										0,
									},
								},
								[]any{alSym("and"), alSym("h"), 16383},
								8,
								0,
							},
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("set!"),
							alSym("cur"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
											0,
										},
										[]any{alSym("shl"), []any{alSym("and"), alSym("h"), 16383}, 3},
									},
								},
								0,
							},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("cur"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("nvp"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("nvp"), 6}, alSym("n")},
								[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("nvp"), 14}, alSym("q0")},
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("ptr+"), alSym("nvp"), alSym("n")}, -2},
									alSym("la"),
								},
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("ptr+"), alSym("nvp"), alSym("n")}, 6},
									alSym("lb"),
								},
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("+"), alSym("cur"), 3}}},
						},
					},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
					},
				},
				[]any{
					alSym("tailcall"),
					"rt_w2p_intern_xlong_fold",
					[]any{alSym("ptr->i64"), alSym("bp")},
					alSym("n"),
				},
			},
			xaAirRtW2pSymHashLet(
				nil,
				[]any{
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("buf")}},
							[]any{alSym("cur"), alSym("i64"), 0},
						},
						[]any{
							alSym("impl"),
							[]any{
								alSym("x86-64"),
								[]any{
									alSym("set!"),
									alSym("cur"),
									[]any{
										alSym("loadx"),
										alSym("i64"),
										[]any{
											alSym("i64->ptr"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
												0,
											},
										},
										[]any{alSym("and"), alSym("h"), 16383},
										8,
										0,
									},
								},
							},
							[]any{
								alSym("portable"),
								[]any{
									alSym("set!"),
									alSym("cur"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{
											alSym("i64->ptr"),
											[]any{
												alSym("+"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
													0,
												},
												[]any{alSym("shl"), []any{alSym("and"), alSym("h"), 16383}, 3},
											},
										},
										0,
									},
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
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
									alSym("h"),
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("nvp"),
											alSym("ptr"),
											[]any{
												alSym("i64->ptr"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("nvp"), 6}, alSym("n")},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("ptr+"), alSym("nvp"), alSym("n")}, -2},
													alSym("la"),
												},
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("ptr+"), alSym("nvp"), alSym("n")}, 6},
													alSym("lb"),
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{alSym("j"), alSym("i64"), 0},
													[]any{alSym("jn"), alSym("i64"), []any{alSym("shr"), []any{alSym("-"), alSym("n"), 9}, 3}},
												},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("j"), alSym("jn")},
													[]any{
														alSym("if"),
														[]any{
															alSym("!="),
															[]any{alSym("loadx"), alSym("i64"), alSym("bp"), alSym("j"), 8, 0},
															[]any{alSym("loadx"), alSym("i64"), alSym("nvp"), alSym("j"), 8, 14},
														},
														[]any{
															alSym("tailcall"),
															"rt_w2p_intern_xlong_fold",
															[]any{alSym("ptr->i64"), alSym("bp")},
															alSym("n"),
														},
													},
													[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
												},
												[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("+"), alSym("cur"), 3}}},
											},
											[]any{
												alSym("tailcall"),
												"rt_w2p_intern_xlong_fold",
												[]any{alSym("ptr->i64"), alSym("bp")},
												alSym("n"),
											},
										},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("cur"),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_w2p_intern_xlong_fold",
							[]any{alSym("ptr->i64"), alSym("bp")},
							alSym("n"),
						},
					},
				},
			),
		},
	}
}

// Case-folding n >= 17 lookup (rt_w2p_intern_xlong's retry): hashes via rt_w2p_sym_hash, then compares each
// qword SWAR-lowercased so mixed-case long symbols hit directly without deferring to rt_w2p_intern_ci.
func xaAirRtW2pInternXlongFoldRoutine() any {
	return []any{
		alSym("routine"),
		"rt_w2p_intern_xlong_fold",
		[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("h"),
					alSym("i64"),
					[]any{alSym("call"), "rt_w2p_sym_hash", alSym("buf"), alSym("n")},
				},
				[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("buf")}},
				[]any{alSym("cur"), alSym("i64"), 0},
			},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{
							alSym("loadx"),
							alSym("i64"),
							[]any{
								alSym("i64->ptr"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
									0,
								},
							},
							[]any{alSym("and"), alSym("h"), 16383},
							8,
							0,
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{
								alSym("i64->ptr"),
								[]any{
									alSym("+"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
										0,
									},
									[]any{alSym("shl"), []any{alSym("and"), alSym("h"), 16383}, 3},
								},
							},
							0,
						},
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
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
						alSym("h"),
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("nvp"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("nvp"), 6}, alSym("n")},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("j"), alSym("i64"), 0},
									[]any{alSym("jn"), alSym("i64"), []any{alSym("shr"), []any{alSym("-"), alSym("n"), 1}, 3}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("j"), alSym("jn")},
									[]any{
										alSym("let*"),
										alCons([]any{
											alSym("w"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i64"), alSym("bp"), alSym("j"), 8, 0},
										}, xaAirRtW2pLcBinds(alSym("w"), alSym("t1"), alSym("lw"))),
										[]any{
											alSym("if"),
											[]any{
												alSym("!="),
												alSym("lw"),
												[]any{alSym("loadx"), alSym("i64"), alSym("nvp"), alSym("j"), 8, 14},
											},
											[]any{
												alSym("tailcall"),
												"rt_w2p_intern_ci",
												[]any{alSym("ptr->i64"), alSym("bp")},
												alSym("n"),
												alSym("h"),
											},
										},
									},
									[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
								},
								[]any{
									alSym("let*"),
									alCons([]any{
										alSym("wt"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("ptr+"), alSym("bp"), alSym("n")}, -8},
									}, xaAirRtW2pLcBinds(alSym("wt"), alSym("tt"), alSym("lwt"))),
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											alSym("lwt"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("ptr+"), alSym("nvp"), alSym("n")}, 6},
										},
										[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("+"), alSym("cur"), 3}}},
									},
									[]any{
										alSym("tailcall"),
										"rt_w2p_intern_ci",
										[]any{alSym("ptr->i64"), alSym("bp")},
										alSym("n"),
										alSym("h"),
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("set!"),
					alSym("cur"),
					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
				},
			},
			[]any{
				alSym("tailcall"),
				"rt_intern_buf_miss",
				[]any{alSym("ptr->i64"), alSym("bp")},
				alSym("n"),
				[]any{alSym("and"), alSym("h"), 16383},
				alSym("h"),
			},
		},
	}
}

// Returns the symbol interning fast paths: rt_intern_buf_ptr, rt_w2p_intern_str_short, rt_intern_buf_long,
// rt_w2p_intern_xlong with case-folding twins, rt_w2p_intern_empty, rt_intern_buf, string->symbol, and
// the fused (sym (slice ...)) entry rt_str_range_to_sym with its slow path.
func xaAirRtW2pSymRoutines() any {
	return alCons(xaAirRtW2pSymHashRoutine(), xaAirRtW2pAppend(
		[]any{
			[]any{
				alSym("routine"),
				"rt_w2p_intern_ci",
				[]any{
					[]any{alSym("buf"), alSym("i64")},
					[]any{alSym("n"), alSym("i64")},
					[]any{alSym("h"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("found"),
							alSym("val"),
							[]any{
								alSym("call"),
								"rt_w2p_sym_find_bucket",
								[]any{alSym("and"), alSym("h"), 16383},
								alSym("buf"),
								alSym("n"),
								alSym("h"),
								1,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("val->i64"), alSym("found")}, 7},
						[]any{alSym("ret"), alSym("found")},
					},
					[]any{
						alSym("tailcall"),
						"rt_intern_buf_miss",
						alSym("buf"),
						alSym("n"),
						[]any{alSym("and"), alSym("h"), 16383},
						alSym("h"),
					},
				},
			},
			xaAirRtW2pInternXlongFoldRoutine(),
		},
		alCons([]any{
			alSym("routine"),
			"rt_w2p_intern_empty",
			[]any{[]any{alSym("buf"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("buf")}},
					[]any{alSym("lw"), alSym("i64"), 0},
				},
				xaAirRtW2pSymLookupShort(
					nil,
					alSym("lw"),
					[]any{alSym("+"), alSym("seed"), 2135587861},
					[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("nvp"), 6}, 0},
					xaAirRtW2pClsMiss(true, 0, nil),
				),
			},
		}, alCons(xaAirRtW2pInternXlongRoutine(), alCons(xaAirRtW2pInternLongRoutine(true), alCons(xaAirRtW2pInternLongRoutine(nil), alCons(xaAirRtW2pInternStrShortRoutine(), alCons(xaAirRtW2pInternPtrRoutine(true), alCons(xaAirRtW2pInternPtrRoutine(nil), alCons(xaAirRtW2pSrsymRoutine(), []any{
			[]any{
				alSym("routine"),
				"rt_w2p_sym_c1_miss",
				[]any{
					[]any{alSym("buf"), alSym("i64")},
					[]any{alSym("n"), alSym("i64")},
					[]any{alSym("key"), alSym("i64")},
					[]any{alSym("off"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("res"),
							alSym("val"),
							[]any{alSym("call"), "rt_w2p_intern_str_short", alSym("buf"), alSym("n")},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("res")}, 7}, 3},
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 1},
							[]any{
								alSym("!="),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_const_frozen"}},
									0,
								},
								0,
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
								[]any{
									alSym("ep"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{
											alSym("+"),
											[]any{alSym("tc-load"), alSym("gc-minor-cnt")},
											[]any{alSym("tc-load"), alSym("gc-major-cnt")},
										},
										1,
									},
								},
								[]any{
									alSym("cur_ep"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73712}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("cur_ep"), alSym("ep")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("cur_ep"), 0},
										[]any{
											alSym("memset"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 81920}},
											[]any{alSym("trunc"), alSym("i8"), 0},
											16384,
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73712}},
										0,
										alSym("ep"),
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ent"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("tc"), 81920}, alSym("off")}},
									},
								},
								[]any{alSym("store"), alSym("i64"), alSym("ent"), 0, alSym("key")},
								[]any{alSym("store"), alSym("val"), alSym("ent"), 8, alSym("res")},
							},
						},
					},
					[]any{alSym("ret"), alSym("res")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w2p_sym_c1_ptr_miss",
				[]any{
					[]any{alSym("buf"), alSym("i64")},
					[]any{alSym("n"), alSym("i64")},
					[]any{alSym("key"), alSym("i64")},
					[]any{alSym("off"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("res"),
							alSym("val"),
							[]any{alSym("call"), "rt_w2p_intern_ptr_core", alSym("buf"), alSym("n")},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("res")}, 7}, 3},
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 1},
							[]any{
								alSym("!="),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_const_frozen"}},
									0,
								},
								0,
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
								[]any{
									alSym("ep"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{
											alSym("+"),
											[]any{alSym("tc-load"), alSym("gc-minor-cnt")},
											[]any{alSym("tc-load"), alSym("gc-major-cnt")},
										},
										1,
									},
								},
								[]any{
									alSym("cur_ep"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73712}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("cur_ep"), alSym("ep")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("cur_ep"), 0},
										[]any{
											alSym("memset"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 81920}},
											[]any{alSym("trunc"), alSym("i8"), 0},
											16384,
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73712}},
										0,
										alSym("ep"),
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ent"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("tc"), 81920}, alSym("off")}},
									},
								},
								[]any{alSym("store"), alSym("i64"), alSym("ent"), 0, alSym("key")},
								[]any{alSym("store"), alSym("val"), alSym("ent"), 8, alSym("res")},
							},
						},
					},
					[]any{alSym("ret"), alSym("res")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w2p_sym_c2_miss",
				[]any{
					[]any{alSym("buf"), alSym("i64")},
					[]any{alSym("n"), alSym("i64")},
					[]any{alSym("q0"), alSym("i64")},
					[]any{alSym("q1"), alSym("i64")},
					[]any{alSym("off"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("res"),
							alSym("val"),
							[]any{alSym("call"), "rt_w2p_intern_long_core", alSym("buf"), alSym("n")},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("res")}, 7}, 3},
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 1},
							[]any{
								alSym("!="),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_const_frozen"}},
									0,
								},
								0,
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
								[]any{
									alSym("ep"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{
											alSym("+"),
											[]any{alSym("tc-load"), alSym("gc-minor-cnt")},
											[]any{alSym("tc-load"), alSym("gc-major-cnt")},
										},
										1,
									},
								},
								[]any{
									alSym("cur_ep"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73720}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("cur_ep"), alSym("ep")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("cur_ep"), 0},
										[]any{
											alSym("memset"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 98304}},
											[]any{alSym("trunc"), alSym("i8"), 0},
											16384,
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73720}},
										0,
										alSym("ep"),
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ent"),
										alSym("i64"),
										[]any{alSym("+"), []any{alSym("+"), alSym("tc"), 98304}, alSym("off")},
									},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 0, alSym("q0")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 8, alSym("q1")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 16, alSym("n")},
								[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("ent")}, 24, alSym("res")},
							},
						},
					},
					[]any{alSym("ret"), alSym("res")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_intern_buf_long",
				[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("n"), 16},
					[]any{alSym("tailcall"), "rt_w2p_intern_xlong", alSym("buf"), alSym("n")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("buf")}},
						[]any{alSym("q0"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 0}},
						[]any{
							alSym("q1"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("ptr+"), alSym("bp"), alSym("n")}, -8},
						},
						[]any{
							alSym("off"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{
									alSym("shr"),
									[]any{
										alSym("*"),
										[]any{
											alSym("xor"),
											[]any{alSym("xor"), alSym("q0"), []any{alSym("shl"), alSym("q1"), 5}},
											alSym("n"),
										},
										-7046029254386353131,
									},
									50,
								},
								16352,
							},
						},
						[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
						[]any{
							alSym("ep"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{
									alSym("+"),
									[]any{alSym("tc-load"), alSym("gc-minor-cnt")},
									[]any{alSym("tc-load"), alSym("gc-major-cnt")},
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
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73720}},
								0,
							},
							alSym("ep"),
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("ent"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("+"), alSym("tc"), 98304}, alSym("off")},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 16},
										alSym("n"),
									},
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 0},
										alSym("q0"),
									},
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 8},
										alSym("q1"),
									},
								},
								[]any{
									alSym("ret"),
									[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("ent")}, 24},
								},
							},
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w2p_sym_c2_miss",
						alSym("buf"),
						alSym("n"),
						alSym("q0"),
						alSym("q1"),
						alSym("off"),
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_intern_buf_ptr",
				[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{alSym("u>="), alSym("n"), 8},
					[]any{alSym("tailcall"), "rt_intern_buf_long", alSym("buf"), alSym("n")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 0},
					[]any{alSym("tailcall"), "rt_w2p_intern_empty", alSym("buf")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("buf")}},
						[]any{alSym("raw"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("n"), 4},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("n"), 3},
							[]any{
								alSym("set!"),
								alSym("raw"),
								[]any{
									alSym("or"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("bp"), 0}},
									[]any{
										alSym("shl"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("bp"), 2}},
										16,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("n"), 2},
								[]any{
									alSym("set!"),
									alSym("raw"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("bp"), 0}},
								},
								[]any{
									alSym("set!"),
									alSym("raw"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("bp"), 0}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("n"), 4},
							[]any{
								alSym("set!"),
								alSym("raw"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("bp"), 0}},
							},
							[]any{
								alSym("set!"),
								alSym("raw"),
								[]any{
									alSym("or"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("bp"), 0}},
									[]any{
										alSym("shl"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("ptr+"), alSym("bp"), alSym("n")}, -4},
										},
										[]any{alSym("shl"), []any{alSym("-"), alSym("n"), 4}, 3},
									},
								},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("key"),
								alSym("i64"),
								[]any{alSym("or"), alSym("raw"), []any{alSym("shl"), alSym("n"), 56}},
							},
							[]any{
								alSym("off"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{alSym("shr"), []any{alSym("*"), alSym("key"), -7046029254386353131}, 50},
									16368,
								},
							},
							[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
							[]any{
								alSym("ep"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{
										alSym("+"),
										[]any{alSym("tc-load"), alSym("gc-minor-cnt")},
										[]any{alSym("tc-load"), alSym("gc-major-cnt")},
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
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 73712}},
									0,
								},
								alSym("ep"),
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ent"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("tc"), 81920}, alSym("off")}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("ent"), 0}, alSym("key")},
									[]any{alSym("ret"), []any{alSym("load"), alSym("val"), alSym("ent"), 8}},
								},
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_w2p_sym_c1_ptr_miss",
							alSym("buf"),
							alSym("n"),
							alSym("key"),
							alSym("off"),
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_intern_buf",
				[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("tailcall"), "rt_intern_buf_ptr", alSym("buf"), alSym("n")},
			},
			[]any{
				alSym("routine"),
				"rt_b_string_to_symbol",
				[]any{[]any{alSym("s"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
						[]any{alSym("tailcall"), "rt_w2p_s2sym_bad"},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("slen"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 6},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), alSym("slen"), 8},
							[]any{alSym("tailcall"), "rt_intern_buf_ptr", []any{alSym("+"), alSym("ws"), 14}, alSym("slen")},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("u<="), alSym("slen"), 512},
								[]any{
									alSym("!="),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_multicore_active"}},
										0,
									},
									0,
								},
								[]any{alSym(">"), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
							},
							[]any{
								alSym("tailcall"),
								"rt_intern_buf_long",
								[]any{alSym("+"), alSym("ws"), 14},
								alSym("slen"),
							},
						},
						[]any{alSym("tailcall"), "rt_w2p_s2sym_cold", alSym("s"), alSym("slen")},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w2p_s2sym_bad",
				nil,
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("call-void"), "rt_err_not_str"},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("routine"),
				"rt_w2p_sb_sym_cap",
				nil,
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
				[]any{alSym("call-void"), "rt_sandbox_mem_err"},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("routine"),
				"rt_w2p_s2sym_cold",
				[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("slen"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("slen"), 1024},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("tailcall"), "rt_w2p_sb_sym_cap"},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("h"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_w2p_sym_hash",
								[]any{alSym("+"), []any{alSym("val->i64"), alSym("s")}, 14},
								alSym("slen"),
							},
						},
						[]any{alSym("bkt"), alSym("i64"), []any{alSym("and"), alSym("h"), 16383}},
						[]any{
							alSym("found"),
							alSym("val"),
							[]any{
								alSym("call"),
								"rt_w2p_sym_find_bucket",
								alSym("bkt"),
								[]any{alSym("+"), []any{alSym("val->i64"), alSym("s")}, 14},
								alSym("slen"),
								alSym("h"),
								1,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("val->i64"), alSym("found")}, 7},
						[]any{alSym("ret"), alSym("found")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("nm"), alSym("val"), []any{alSym("call"), "rt_b_string_downcase", alSym("s")}},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 32}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
							[]any{
								alSym("slot_a"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
										0,
									},
									[]any{alSym("shl"), alSym("bkt"), 3},
								},
							},
							[]any{
								alSym("head"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot_a")}, 0},
							},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 8216},
						[]any{alSym("store"), alSym("val"), alSym("pp"), 8, alSym("nm")},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, alSym("h")},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 24, alSym("head")},
						[]any{
							alSym("call-void"),
							"rt_rem_slot",
							[]any{alSym("+"), alSym("p"), 8},
							[]any{alSym("val->i64"), alSym("nm")},
						},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("slot_a")},
							0,
							alSym("p"),
						},
						[]any{
							alSym("tc-store"),
							alSym("weak-sym-dirty"),
							[]any{alSym("or"), []any{alSym("tc-load"), alSym("weak-sym-dirty")}, 1},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 3}}},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w2p_srsym_slow",
				[]any{
					[]any{alSym("s"), alSym("val")},
					[]any{alSym("i"), alSym("val")},
					[]any{alSym("j"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("i")}},
						[]any{alSym("wj"), alSym("i64"), []any{alSym("val->i64"), alSym("j")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
							[]any{alSym("!="), []any{alSym("and"), alSym("wj"), 7}, 0},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
							[]any{alSym("sj"), alSym("i64"), []any{alSym("sar"), alSym("wj"), 3}},
							[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
							[]any{alSym("ts"), alSym("i64"), []any{alSym("and"), alSym("ws"), 7}},
							[]any{alSym("slen"), alSym("i64"), 0},
							[]any{alSym("is_slice"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("ts"), 2},
							[]any{
								alSym("set!"),
								alSym("slen"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
									8,
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("ts"), 5},
									[]any{
										alSym("=="),
										[]any{
											alSym("and"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
												0,
											},
											248,
										},
										200,
									},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("set!"),
										alSym("slen"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
											24,
										},
									},
									[]any{alSym("set!"), alSym("is_slice"), 1},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_err_not_str"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("si"), 0},
								[]any{alSym(">"), alSym("si"), alSym("sj")},
								[]any{alSym(">"), alSym("sj"), alSym("slen")},
							},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("rlen"), alSym("i64"), []any{alSym("-"), alSym("sj"), alSym("si")}}},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("rlen"), 512},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("src"), alSym("i64"), 0}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("is_slice"), 0},
										[]any{
											alSym("set!"),
											alSym("src"),
											[]any{
												alSym("+"),
												[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}, 16},
												alSym("si"),
											},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("sp"),
													alSym("ptr"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 5}},
												},
												[]any{alSym("bstr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
												[]any{alSym("off"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
											},
											[]any{
												alSym("set!"),
												alSym("src"),
												[]any{
													alSym("+"),
													[]any{
														alSym("+"),
														[]any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2},
														[]any{alSym("+"), 16, alSym("off")},
													},
													alSym("si"),
												},
											},
										},
									},
									[]any{alSym("tailcall"), "rt_intern_buf_ptr", alSym("src"), alSym("rlen")},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("tmp"),
											alSym("val"),
											[]any{alSym("call"), "rt_str_range_to_str", alSym("s"), alSym("i"), alSym("j")},
										},
									},
									[]any{alSym("tailcall"), "rt_b_string_to_symbol", alSym("tmp")},
								},
							},
						},
					},
				},
			},
		})))))))),
	))
}

// Returns Wave 2 Parallel work-stealing thread pool, task/future execution with catch barriers,
// parallel combinators (pmap, pmap-vec, pfold, par-run), and future/force routines.
func xaAirRtW2pPoolRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_in_jit_call_p",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("node"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 400}},
							0,
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("node"), 0},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), 33554352}},
								0,
							},
							2,
						},
						[]any{alSym("ret"), 1},
					},
					[]any{
						alSym("set!"),
						alSym("node"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), 33554424}},
							0,
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_run_fresh_arena",
			[]any{[]any{alSym("th"), alSym("val")}, []any{alSym("direct"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("d"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-depth")}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("d"), 0},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("direct"), 0},
							[]any{alSym("call"), "rt_w2p_call_clo_barrier", alSym("th"), 0, 0},
							[]any{alSym("call-rt"), "rt_b_xa_try", alSym("th")},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
						[]any{
							alSym("cd"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("u>"), alSym("d"), 64}, 64, alSym("d")},
						},
						[]any{alSym("nb"), alSym("i64"), []any{alSym("shl"), alSym("cd"), 5}},
						[]any{alSym("sbuf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 2048}}},
						[]any{alSym("abase"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
						[]any{
							alSym("ep0"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{alSym("tc-load"), alSym("gc-minor-cnt")},
								[]any{alSym("tc-load"), alSym("gc-major-cnt")},
							},
						},
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("sbuf")},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63424}},
						alSym("nb"),
					},
					[]any{alSym("tc-store"), alSym("arena-depth"), 0},
					[]any{alSym("tc-store"), alSym("arena-base"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("res"),
								alSym("val"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("direct"), 0},
									[]any{alSym("call"), "rt_w2p_call_clo_barrier", alSym("th"), 0, 0},
									[]any{alSym("call-rt"), "rt_b_xa_try", alSym("th")},
								},
							},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63424}},
							[]any{alSym("i64->ptr"), alSym("sbuf")},
							alSym("nb"),
						},
						[]any{alSym("tc-store"), alSym("arena-depth"), alSym("cd")},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("+"),
									[]any{alSym("tc-load"), alSym("gc-minor-cnt")},
									[]any{alSym("tc-load"), alSym("gc-major-cnt")},
								},
								alSym("ep0"),
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
									[]any{alSym("i"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("cd")},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), []any{alSym("+"), alSym("tc"), 63424}, []any{alSym("shl"), alSym("i"), 5}},
										},
										0,
										alSym("ns"),
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{alSym("tc-store"), alSym("arena-base"), alSym("ns")},
							},
							[]any{alSym("tc-store"), alSym("arena-base"), alSym("abase")},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("top"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), alSym("tc"), 63424},
										[]any{alSym("shl"), []any{alSym("-"), alSym("cd"), 1}, 5},
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("top")},
								16,
								[]any{
									alSym("or"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("top")}, 16},
									1,
								},
							},
						},
						[]any{alSym("ret"), alSym("res")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_try_fresh_arena",
			[]any{[]any{alSym("th"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_w2p_run_fresh_arena", alSym("th"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_task_fresh_arena",
			[]any{[]any{alSym("th"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 0},
				[]any{alSym("tailcall"), "rt_w2p_run_fresh_arena", alSym("th"), 1},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("res"),
						alSym("val"),
						[]any{alSym("call"), "rt_w2p_run_fresh_arena", alSym("th"), 0},
					},
					[]any{
						alSym("rp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("res")}, 5}},
					},
					[]any{alSym("tag"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 16}},
					[]any{alSym("payload"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 24}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("call"), "rt_w2p_is_ok_sym", alSym("tag")}, 0},
					[]any{alSym("ret"), alSym("payload")},
				},
				[]any{alSym("call-void"), "rt_fatal_str", alSym("payload")},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_task_vec_entry",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("self"), alSym("val"), []any{alSym("clo-self")}},
					[]any{
						alSym("sp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("self")}, 4}},
					},
					[]any{alSym("fn"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 40}},
					[]any{alSym("av"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 48}},
				},
				[]any{alSym("ret"), []any{alSym("call-rt"), "rt_call_clo_vec", alSym("fn"), alSym("av")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_task_fresh_p",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}}},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("sb"), 0}, []any{alSym("=="), alSym("sb"), 3}},
						1,
						0,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_call_clo_task",
			[]any{
				[]any{alSym("clo"), alSym("val")},
				[]any{alSym("argc"), alSym("i64")},
				[]any{alSym("argv_i"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("=="), alSym("argc"), 0},
					[]any{alSym("!="), []any{alSym("call"), "rt_w2p_task_fresh_p"}, 0},
				},
				[]any{alSym("tailcall"), "rt_w2p_task_fresh_arena", alSym("clo")},
			},
			[]any{
				alSym("tailcall"),
				"rt_w2p_call_clo_barrier",
				alSym("clo"),
				alSym("argc"),
				alSym("argv_i"),
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_call_clo_barrier",
			[]any{
				[]any{alSym("clo"), alSym("val")},
				[]any{alSym("argc"), alSym("i64")},
				[]any{alSym("argv_i"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("saved_ct"), alSym("i64"), []any{alSym("tc-load"), alSym("catch-top")}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("saved_ct"), 0},
					[]any{
						alSym("ret"),
						[]any{alSym("call-rt"), "rt_call_clo", alSym("clo"), alSym("argc"), alSym("argv_i")},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
						[]any{alSym("rec"), alSym("i64"), []any{alSym("+"), alSym("saved_ct"), 32}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("rec"), []any{alSym("+"), alSym("tc"), 63392}},
						[]any{alSym("set!"), alSym("rec"), []any{alSym("+"), alSym("tc"), 66624}},
						[]any{
							alSym("if"),
							[]any{alSym("u>="), alSym("rec"), []any{alSym("+"), alSym("tc"), 69632}},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_catch_depth"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("rp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("rec")}}},
						[]any{alSym("store"), alSym("i64"), alSym("rp"), 0, alSym("saved_ct")},
						[]any{alSym("store"), alSym("i64"), alSym("rp"), 8, []any{alSym("fp-get")}},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("rp"),
							16,
							[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
						},
						[]any{alSym("store"), alSym("i64"), alSym("rp"), 24, []any{alSym("sym-addr"), "rt_bad_ret"}},
						[]any{alSym("tc-store"), alSym("catch-top"), alSym("rec")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("res"),
									alSym("val"),
									[]any{alSym("call-rt"), "rt_call_clo", alSym("clo"), alSym("argc"), alSym("argv_i")},
								},
							},
							[]any{alSym("tc-store"), alSym("catch-top"), alSym("saved_ct")},
							[]any{alSym("ret"), alSym("res")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_call_clo_task_vec",
			[]any{[]any{alSym("clo"), alSym("val")}, []any{alSym("args_vec"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("call"), "rt_w2p_task_fresh_p"}, 0},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("th"),
							alSym("val"),
							[]any{
								alSym("call"),
								"rt_alloc_clo",
								[]any{alSym("sym-addr"), "rt_w2p_task_vec_entry"},
								0,
								2,
								[]any{nil},
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("th")}, 4}},
						40,
						alSym("clo"),
					},
					[]any{
						alSym("store"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("th")}, 4}},
						48,
						alSym("args_vec"),
					},
					[]any{alSym("tailcall"), "rt_w2p_task_fresh_arena", alSym("th")},
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("saved_ct"), alSym("i64"), []any{alSym("tc-load"), alSym("catch-top")}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("saved_ct"), 0},
					[]any{alSym("ret"), []any{alSym("call-rt"), "rt_call_clo_vec", alSym("clo"), alSym("args_vec")}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
						[]any{alSym("rec"), alSym("i64"), []any{alSym("+"), alSym("saved_ct"), 32}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("rec"), []any{alSym("+"), alSym("tc"), 63392}},
						[]any{alSym("set!"), alSym("rec"), []any{alSym("+"), alSym("tc"), 66624}},
						[]any{
							alSym("if"),
							[]any{alSym("u>="), alSym("rec"), []any{alSym("+"), alSym("tc"), 69632}},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_catch_depth"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("rp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("rec")}}},
						[]any{alSym("store"), alSym("i64"), alSym("rp"), 0, alSym("saved_ct")},
						[]any{alSym("store"), alSym("i64"), alSym("rp"), 8, []any{alSym("fp-get")}},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("rp"),
							16,
							[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
						},
						[]any{alSym("store"), alSym("i64"), alSym("rp"), 24, []any{alSym("sym-addr"), "rt_bad_ret"}},
						[]any{alSym("tc-store"), alSym("catch-top"), alSym("rec")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("res"),
									alSym("val"),
									[]any{alSym("call-rt"), "rt_call_clo_vec", alSym("clo"), alSym("args_vec")},
								},
							},
							[]any{alSym("tc-store"), alSym("catch-top"), alSym("saved_ct")},
							[]any{alSym("ret"), alSym("res")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_apply1_entry",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("self"), alSym("val"), []any{alSym("clo-self")}},
					[]any{
						alSym("sp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("self")}, 4}},
					},
					[]any{alSym("fn"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 40}},
					[]any{alSym("arg"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 48}},
				},
				[]any{alSym("ret"), []any{alSym("call-clo"), alSym("fn"), alSym("arg")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_actor_reclaim_heap",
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
						[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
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
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("!="), alSym("rb"), 0}, []any{alSym(">"), alSym("rc"), 0}},
						[]any{alSym("sys-void"), alSym("munmap"), alSym("rb"), []any{alSym("shl"), alSym("rc"), 3}},
					},
					[]any{alSym("tc-store"), alSym("remset-buf"), 0},
					[]any{alSym("tc-store"), alSym("remset-count"), 0},
					[]any{alSym("tc-store"), alSym("remset-cap"), 0},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("ns"), 0},
							[]any{alSym("u>"), alSym("ne"), alSym("ns")},
							[]any{alSym("u>"), []any{alSym("-"), alSym("ne"), alSym("ns")}, 65536},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("nend"), alSym("i64"), []any{alSym("+"), alSym("ns"), 65536}}},
							[]any{
								alSym("sys-void"),
								alSym("munmap"),
								alSym("nend"),
								[]any{alSym("-"), alSym("ne"), alSym("nend")},
							},
							[]any{alSym("tc-store"), alSym("nursery-end"), alSym("nend")},
							[]any{alSym("tc-store"), alSym("nursery-size"), 65536},
							[]any{alSym("hl-set"), alSym("nend")},
						},
					},
					[]any{alSym("tc-store"), alSym("semi-size"), 65536},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_actor_catch",
			[]any{[]any{alSym("msg"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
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
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 264}},
							0,
						},
					},
					[]any{
						alSym("sv"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("act"), 0},
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 96},
							0,
						},
					},
					[]any{alSym("cur_msg"), alSym("val"), alSym("msg")},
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
					[]any{alSym("=="), alSym("sv"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_err_pfx"}},
						[]any{alSym("call-void"), "rt_write_cstr", 2, alSym("cur_msg")},
						[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_nl"}},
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
				[]any{
					alSym("while"),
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
					[]any{alSym("call-void"), "rt_sb_unlock_locks", alSym("cur_msg")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("sb_ptr"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69632}},
									0,
								},
							},
							[]any{
								alSym("is_n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb_ptr")}, 2376},
							},
							[]any{alSym("in_sblim"), alSym("i64"), []any{alSym("tc-load"), alSym("sb-stack-limit")}},
							[]any{
								alSym("out_sblim"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sb_ptr")}, 216},
							},
							[]any{alSym("mw"), alSym("i64"), []any{alSym("val->i64"), alSym("cur_msg")}},
							[]any{alSym("mobj"), alSym("i64"), []any{alSym("and"), alSym("mw"), -8}},
							[]any{alSym("ns0"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
							[]any{alSym("ne0"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
							[]any{alSym("os0"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
							[]any{alSym("oe0"), alSym("i64"), []any{alSym("tc-load"), alSym("old-end")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("in_sblim"), 0},
								[]any{alSym("!="), alSym("in_sblim"), alSym("out_sblim")},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("tc-store"), alSym("sb-stack-limit"), 0},
								[]any{
									alSym("sys-void"),
									alSym("munmap"),
									[]any{alSym("-"), alSym("in_sblim"), 131072},
									16777216,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("ns0"), 0},
									[]any{alSym("u>="), alSym("mobj"), alSym("ns0")},
									[]any{alSym("u<"), alSym("mobj"), alSym("ne0")},
								},
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("os0"), 0},
									[]any{alSym("u>="), alSym("mobj"), alSym("os0")},
									[]any{alSym("u<"), alSym("mobj"), alSym("oe0")},
								},
							},
							[]any{alSym("set!"), alSym("cur_msg"), []any{alSym("data"), "rt_d_msg_user"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("is_n"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("j0"),
										alSym("i64"),
										[]any{
											alSym("load-acq"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_job"}},
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("j0"), 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("jn"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("j0")}, 8},
											},
											[]any{
												alSym("nw"),
												alSym("i64"),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
													0,
												},
											},
											[]any{
												alSym("done_p"),
												alSym("ptr"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_done"}},
											},
										},
										[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("j0")}, 16, alSym("jn")},
										[]any{
											alSym("while"),
											[]any{alSym("=="), 1, 1},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("d"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("done_p"), 0}}},
												[]any{alSym("if"), []any{alSym("u>="), alSym("d"), alSym("nw")}, []any{alSym("break")}},
												[]any{
													alSym("sys-void"),
													alSym("futex"),
													[]any{alSym("sym-addr"), "rt_pool_l0_done"},
													128,
													alSym("d"),
													0,
													0,
													0,
												},
											},
										},
										[]any{
											alSym("store-rel"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_job"}},
											0,
											0,
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("out_a"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("j0")}, 40},
												},
												[]any{
													alSym("mbytes"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("j0")}, 48},
												},
												[]any{alSym("k"), alSym("i64"), 0},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("out_a"), 0},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("k"), alSym("jn")},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("e"),
																alSym("i64"),
																[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("out_a")}, alSym("k"), 8, 0},
															},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("or"),
																[]any{alSym("=="), []any{alSym("and"), alSym("e"), 7}, 1},
																[]any{alSym("=="), []any{alSym("and"), alSym("e"), 7}, 3},
															},
															[]any{alSym("call-void"), "rt_w2p_msg_free", []any{alSym("and"), alSym("e"), -8}},
														},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("mbytes"), 0},
												[]any{alSym("sys-void"), alSym("munmap"), alSym("j0"), alSym("mbytes")},
											},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("j1"),
										alSym("i64"),
										[]any{
											alSym("xchg"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_job"}},
											0,
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("j1"), 0},
									[]any{
										alSym("xchg"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("j1")},
										16,
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("j1")}, 8},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("=="), 1, 1},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("h"),
												alSym("i64"),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_helpers"}},
													0,
												},
											},
										},
										[]any{alSym("if"), []any{alSym("=="), alSym("h"), 0}, []any{alSym("break")}},
										[]any{
											alSym("sys-void"),
											alSym("futex"),
											[]any{alSym("sym-addr"), "rt_pool_l1_helpers"},
											128,
											alSym("h"),
											0,
											0,
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("j1"), 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("jn1"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("j1")}, 8},
											},
											[]any{
												alSym("out_a"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("j1")}, 40},
											},
											[]any{alSym("k"), alSym("i64"), 0},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("out_a"), 0},
											[]any{
												alSym("while"),
												[]any{alSym("<"), alSym("k"), alSym("jn1")},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("e"),
															alSym("i64"),
															[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("out_a")}, alSym("k"), 8, 0},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("or"),
															[]any{alSym("=="), []any{alSym("and"), alSym("e"), 7}, 1},
															[]any{alSym("=="), []any{alSym("and"), alSym("e"), 7}, 3},
														},
														[]any{alSym("call-void"), "rt_w2p_msg_free", []any{alSym("and"), alSym("e"), -8}},
													},
												},
												[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
											},
										},
									},
								},
							},
						},
						[]any{alSym("call-void"), "rt_w2p_pool_exit_steal", alSym("sb_ptr")},
					},
				},
				[]any{alSym("call-void"), "rt_sb_unlock_locks", alSym("cur_msg")},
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
				[]any{alSym("call-void"), "rt_w2p_actor_reclaim_heap", alSym("tc")},
				[]any{alSym("call-void"), "rt_sb_longjmp", []any{nil}},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_apply_list_entry",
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
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 264}},
							0,
						},
					},
					[]any{alSym("sv"), alSym("ptr"), []any{alSym("alloca"), 48}},
				},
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
					[]any{alSym("i64->ptr"), alSym("act")},
					96,
					[]any{alSym("ptr->i64"), alSym("sv")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 63392}},
					0,
					[]any{alSym("sym-addr"), "rt_w2p_actor_catch"},
				},
				[]any{alSym("tc-store"), alSym("sandbox"), 0},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("fn"),
							alSym("val"),
							[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("act")}, 80},
						},
						[]any{
							alSym("amsg"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 88},
						},
					},
					[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("act")}, 80, []any{nil}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("args"), alSym("val"), []any{nil}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("amsg"), 0},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("dec"), alSym("val")}, []any{alSym("ok"), alSym("i64")}},
								[]any{alSym("call"), "rt_wire_decode", alSym("amsg")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 88, 0},
								[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("amsg")},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("ok"), 0},
									[]any{alSym("set!"), alSym("args"), alSym("dec")},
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
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("tc1"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
									[]any{
										alSym("act1"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 264}},
											0,
										},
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
									alSym("if"),
									[]any{alSym("!="), alSym("act1"), 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act1")}, 96, 0},
								},
								[]any{alSym("call-void"), "rt_w2p_actor_reclaim_heap", alSym("tc1")},
							},
							[]any{alSym("ret"), []any{nil}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pmap_chunk_entry",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("self"), alSym("val"), []any{alSym("clo-self")}},
					[]any{
						alSym("sp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("self")}, 4}},
					},
					[]any{alSym("fn"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 40}},
					[]any{alSym("v"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 48}},
					[]any{
						alSym("lo"),
						alSym("i64"),
						[]any{
							alSym("sar"),
							[]any{alSym("val->i64"), []any{alSym("load"), alSym("val"), alSym("sp"), 56}},
							3,
						},
					},
					[]any{
						alSym("hi"),
						alSym("i64"),
						[]any{
							alSym("sar"),
							[]any{alSym("val->i64"), []any{alSym("load"), alSym("val"), alSym("sp"), 64}},
							3,
						},
					},
					[]any{alSym("cnt"), alSym("i64"), []any{alSym("-"), alSym("hi"), alSym("lo")}},
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("cnt")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("cnt")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("el"),
								alSym("val"),
								[]any{
									alSym("loadx"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
									[]any{alSym("+"), alSym("lo"), alSym("i")},
									8,
									16,
								},
							},
							[]any{alSym("res"), alSym("val"), []any{alSym("call-clo"), alSym("fn"), alSym("el")}},
							[]any{alSym("oobj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5}},
							[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
							[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u>="), alSym("oobj"), alSym("ns")},
								[]any{alSym("u<"), alSym("oobj"), alSym("ne")},
							},
							[]any{
								alSym("storex"),
								alSym("val"),
								[]any{alSym("i64->ptr"), alSym("oobj")},
								alSym("i"),
								8,
								16,
								alSym("res"),
							},
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{alSym("+"), alSym("oobj"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("i"), 3}}},
								[]any{alSym("val->i64"), alSym("res")},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_coll_elem",
			[]any{[]any{alSym("coll"), alSym("val")}, []any{alSym("idx"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("coll")}},
					[]any{
						alSym("sub"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
					},
					[]any{alSym("iv"), alSym("val"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("idx"), 3}}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 104},
					[]any{
						alSym("ret"),
						[]any{
							alSym("loadx"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
							alSym("idx"),
							8,
							16,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 136},
					[]any{alSym("ret"), []any{alSym("call"), "rt_b_i64_vec_ref", alSym("coll"), alSym("iv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 56},
					[]any{alSym("ret"), []any{alSym("call"), "rt_b_f64_vec_ref", alSym("coll"), alSym("iv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 88},
					[]any{alSym("ret"), []any{alSym("call"), "rt_b_f32_vec_ref", alSym("coll"), alSym("iv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 184},
					[]any{alSym("ret"), []any{alSym("call"), "rt_b_i32_vec_ref", alSym("coll"), alSym("iv")}},
				},
				[]any{alSym("ret"), []any{alSym("call"), "rt_b_u8_vec_ref", alSym("coll"), alSym("iv")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pfold_chunk_entry",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("self"), alSym("val"), []any{alSym("clo-self")}},
					[]any{
						alSym("sp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("self")}, 4}},
					},
					[]any{alSym("map_fn"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 40}},
					[]any{alSym("comb"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 48}},
					[]any{alSym("acc"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 56}},
					[]any{alSym("xs"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 64}},
					[]any{
						alSym("lo"),
						alSym("i64"),
						[]any{
							alSym("sar"),
							[]any{alSym("val->i64"), []any{alSym("load"), alSym("val"), alSym("sp"), 72}},
							3,
						},
					},
					[]any{
						alSym("hi"),
						alSym("i64"),
						[]any{
							alSym("sar"),
							[]any{alSym("val->i64"), []any{alSym("load"), alSym("val"), alSym("sp"), 80}},
							3,
						},
					},
					[]any{
						alSym("sub"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("xs")}, 5}},
								0,
							},
							248,
						},
					},
					[]any{alSym("i"), alSym("i64"), alSym("lo")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("sub"), 104},
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("comb")}, 4}},
								8,
							},
							[]any{alSym("sym-addr"), "rt_b_add"},
						},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("hi")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("el"),
										alSym("val"),
										[]any{
											alSym("loadx"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("xs")}, 5}},
											alSym("i"),
											8,
											16,
										},
									},
									[]any{alSym("mv"), alSym("val"), []any{alSym("call-clo"), alSym("map_fn"), alSym("el")}},
									[]any{alSym("aw"), alSym("i64"), []any{alSym("val->i64"), alSym("acc")}},
									[]any{alSym("mw"), alSym("i64"), []any{alSym("val->i64"), alSym("mv")}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("and"), []any{alSym("or"), alSym("aw"), alSym("mw")}, 7}, 0},
									[]any{
										alSym("let-mv"),
										[]any{[]any{alSym("sw"), alSym("i64")}, []any{alSym("ov"), alSym("b1")}},
										[]any{alSym("add-ovf"), alSym("aw"), alSym("mw")},
										[]any{
											alSym("if"),
											alSym("ov"),
											[]any{
												alSym("set!"),
												alSym("acc"),
												[]any{alSym("call-clo"), alSym("comb"), alSym("acc"), alSym("mv")},
											},
											[]any{alSym("set!"), alSym("acc"), []any{alSym("i64->val"), alSym("sw")}},
										},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("call-clo"), alSym("comb"), alSym("acc"), alSym("mv")},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("ret"), alSym("acc")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 104},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("hi")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("el"),
									alSym("val"),
									[]any{
										alSym("loadx"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("xs")}, 5}},
										alSym("i"),
										8,
										16,
									},
								},
								[]any{alSym("mv"), alSym("val"), []any{alSym("call-clo"), alSym("map_fn"), alSym("el")}},
							},
							[]any{
								alSym("set!"),
								alSym("acc"),
								[]any{alSym("call-clo"), alSym("comb"), alSym("acc"), alSym("mv")},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 136},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("hi")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("raw"),
										alSym("i64"),
										[]any{
											alSym("loadx"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("xs")}, 5}},
											alSym("i"),
											8,
											16,
										},
									},
									[]any{
										alSym("el"),
										alSym("val"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("sar"), []any{alSym("shl"), alSym("raw"), 3}, 3}, alSym("raw")},
											[]any{alSym("fix-word"), []any{alSym("shl"), alSym("raw"), 3}},
											[]any{alSym("call"), "rt_i64_to_val", alSym("raw")},
										},
									},
									[]any{alSym("mv"), alSym("val"), []any{alSym("call-clo"), alSym("map_fn"), alSym("el")}},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{alSym("call-clo"), alSym("comb"), alSym("acc"), alSym("mv")},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 248},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("hi")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("el"),
											alSym("val"),
											[]any{
												alSym("fix-word"),
												[]any{
													alSym("shl"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{
															alSym("load"),
															alSym("i8"),
															[]any{
																alSym("i64->ptr"),
																[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("xs")}, 5}, 16},
															},
															alSym("i"),
														},
													},
													3,
												},
											},
										},
										[]any{alSym("mv"), alSym("val"), []any{alSym("call-clo"), alSym("map_fn"), alSym("el")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("call-clo"), alSym("comb"), alSym("acc"), alSym("mv")},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 184},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("hi")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("el"),
												alSym("val"),
												[]any{
													alSym("fix-word"),
													[]any{
														alSym("shl"),
														[]any{
															alSym("sext"),
															alSym("i64"),
															[]any{
																alSym("loadx"),
																alSym("i32"),
																[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("xs")}, 5}},
																alSym("i"),
																4,
																16,
															},
														},
														3,
													},
												},
											},
											[]any{alSym("mv"), alSym("val"), []any{alSym("call-clo"), alSym("map_fn"), alSym("el")}},
										},
										[]any{
											alSym("set!"),
											alSym("acc"),
											[]any{alSym("call-clo"), alSym("comb"), alSym("acc"), alSym("mv")},
										},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("hi")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("el"),
												alSym("val"),
												[]any{alSym("call"), "rt_w2p_coll_elem", alSym("xs"), alSym("i")},
											},
											[]any{alSym("mv"), alSym("val"), []any{alSym("call-clo"), alSym("map_fn"), alSym("el")}},
										},
										[]any{
											alSym("set!"),
											alSym("acc"),
											[]any{alSym("call-clo"), alSym("comb"), alSym("acc"), alSym("mv")},
										},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
						},
					},
				},
				[]any{alSym("ret"), alSym("acc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_alloc_vec_nil",
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym(">"), alSym("n"), 33554432}},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}}},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 104},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{alSym("storex"), alSym("val"), alSym("pp"), alSym("i"), 8, 16, []any{nil}},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_count_allowed_cpus",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("fd"),
						alSym("i64"),
						[]any{
							alSym("sys"),
							alSym("openat"),
							-100,
							[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_thread_status"}},
							0,
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 4096}},
						[]any{
							alSym("nr"),
							alSym("i64"),
							[]any{alSym("sys"), alSym("read"), alSym("fd"), []any{alSym("ptr->i64"), alSym("buf")}, 4096},
						},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
					[]any{
						alSym("while"),
						[]any{alSym("<="), []any{alSym("+"), alSym("i"), 13}, alSym("nr")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("ptr+"), alSym("buf"), alSym("i")}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("p"), 0}, 7812726516167831619},
									[]any{
										alSym("=="),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), 8}},
										1684371311,
									},
									[]any{
										alSym("=="),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), 12}},
										58,
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("cnt"), alSym("i64"), 0}},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 13}},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("i"), alSym("nr")},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("c"),
													alSym("i64"),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("buf"), alSym("i")}},
												},
												[]any{alSym("lc"), alSym("i64"), []any{alSym("or"), alSym("c"), 32}},
											},
											[]any{alSym("if"), []any{alSym("=="), alSym("c"), 10}, []any{alSym("ret"), alSym("cnt")}},
											[]any{
												alSym("if"),
												[]any{alSym("and"), []any{alSym(">="), alSym("c"), 48}, []any{alSym("<="), alSym("c"), 57}},
												[]any{
													alSym("set!"),
													alSym("cnt"),
													[]any{alSym("+"), alSym("cnt"), []any{alSym("popcnt"), []any{alSym("-"), alSym("c"), 48}}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("and"), []any{alSym(">="), alSym("lc"), 97}, []any{alSym("<="), alSym("lc"), 102}},
													[]any{
														alSym("set!"),
														alSym("cnt"),
														[]any{alSym("+"), alSym("cnt"), []any{alSym("popcnt"), []any{alSym("-"), alSym("lc"), 87}}},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("!="), alSym("c"), 44},
															[]any{alSym("!="), alSym("c"), 9},
															[]any{alSym("!="), alSym("c"), 32},
														},
														[]any{alSym("ret"), 0},
													},
												},
											},
											[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
										},
									},
									[]any{alSym("ret"), 0},
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{alSym("<"), alSym("i"), alSym("nr")},
								[]any{
									alSym("!="),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("buf"), alSym("i")}},
									10,
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_count_online_cpus",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("fd"),
						alSym("i64"),
						[]any{
							alSym("sys"),
							alSym("openat"),
							-100,
							[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_cpu_online"}},
							0,
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), 4}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 128}},
						[]any{
							alSym("nr"),
							alSym("i64"),
							[]any{alSym("sys"), alSym("read"), alSym("fd"), []any{alSym("ptr->i64"), alSym("buf")}, 127},
						},
					},
					[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
					[]any{alSym("if"), []any{alSym("<="), alSym("nr"), 0}, []any{alSym("ret"), 4}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("cnt"), alSym("i64"), 0}, []any{alSym("i"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("nr")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c"),
										alSym("i64"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("buf"), alSym("i")}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym(">="), alSym("c"), 48}, []any{alSym("<="), alSym("c"), 57}},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("a"), alSym("i64"), 0}},
										[]any{
											alSym("while"),
											[]any{
												alSym("and"),
												[]any{alSym("<"), alSym("i"), alSym("nr")},
												[]any{
													alSym(">="),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("buf"), alSym("i")}},
													48,
												},
												[]any{
													alSym("<="),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("buf"), alSym("i")}},
													57,
												},
											},
											[]any{
												alSym("set!"),
												alSym("a"),
												[]any{
													alSym("+"),
													[]any{alSym("*"), alSym("a"), 10},
													[]any{
														alSym("-"),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("buf"), alSym("i")}},
														48,
													},
												},
											},
											[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("<"), alSym("i"), alSym("nr")},
												[]any{
													alSym("=="),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("buf"), alSym("i")}},
													45,
												},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("b"), alSym("i64"), 0}},
												[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
												[]any{
													alSym("while"),
													[]any{
														alSym("and"),
														[]any{alSym("<"), alSym("i"), alSym("nr")},
														[]any{
															alSym(">="),
															[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("buf"), alSym("i")}},
															48,
														},
														[]any{
															alSym("<="),
															[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("buf"), alSym("i")}},
															57,
														},
													},
													[]any{
														alSym("set!"),
														alSym("b"),
														[]any{
															alSym("+"),
															[]any{alSym("*"), alSym("b"), 10},
															[]any{
																alSym("-"),
																[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("buf"), alSym("i")}},
																48,
															},
														},
													},
													[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
												},
												[]any{
													alSym("if"),
													[]any{alSym(">="), alSym("b"), alSym("a")},
													[]any{
														alSym("set!"),
														alSym("cnt"),
														[]any{alSym("+"), alSym("cnt"), []any{alSym("+"), []any{alSym("-"), alSym("b"), alSym("a")}, 1}},
													},
												},
											},
											[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
										},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("if"), []any{alSym(">"), alSym("cnt"), 0}, alSym("cnt"), 4}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_worker_count",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ncpu"), alSym("i64"), []any{alSym("call"), "rt_w2p_count_allowed_cpus"}}},
				[]any{
					alSym("if"),
					[]any{alSym("<="), alSym("ncpu"), 0},
					[]any{alSym("set!"), alSym("ncpu"), []any{alSym("call"), "rt_w2p_count_online_cpus"}},
				},
				[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_pool_cap_of", alSym("ncpu")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_nursery_sz",
			nil,
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("semi"), alSym("i64"), []any{alSym("call"), "rt_w2p_semi_sz"}},
					[]any{
						alSym("wsz"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("u>"), alSym("semi"), 16777216}, 16777216, alSym("semi")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("semi"), 16777216},
					[]any{alSym("ret"), alSym("wsz"), 34},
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
						[]any{alSym("!="), []any{alSym("call"), "rt_w1s_rlim_inf", 9}, 0},
						[]any{alSym("!="), []any{alSym("call"), "rt_w1s_rlim_inf", 2}, 0},
					},
					[]any{alSym("ret"), alSym("wsz"), 16418},
				},
				[]any{alSym("ret"), alSym("wsz"), 34},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_alloc_scratch",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sc"), alSym("i64"), []any{alSym("call"), "rt_perm_alloc", 2160}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("sc"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("ssz0"), alSym("i64")}, []any{alSym("mfl0"), alSym("i64")}},
					[]any{alSym("call"), "rt_w2p_pool_nursery_sz"},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ssz"), alSym("i64"), alSym("ssz0")},
							[]any{alSym("mfl"), alSym("i64"), alSym("mfl0")},
							[]any{
								alSym("ns"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("mmap"), 0, alSym("ssz"), 3, alSym("mfl"), -1, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
								[]any{alSym("!="), alSym("mfl"), 34},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("ssz"), 16777216},
								[]any{alSym("set!"), alSym("mfl"), 34},
								[]any{
									alSym("set!"),
									alSym("ns"),
									[]any{alSym("sys"), alSym("mmap"), 0, alSym("ssz"), 3, 34, -1, 0},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("mfl"), 16418},
							[]any{alSym("call-void"), "rt_w1s_thp_hint", alSym("ns"), alSym("ssz"), 0},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("os"), alSym("i64"), 0}, []any{alSym("oe"), alSym("i64"), 0}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("mfl"), 16418},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("osz"), alSym("i64"), []any{alSym("shl"), alSym("ssz"), 1}},
										[]any{
											alSym("om"),
											alSym("i64"),
											[]any{alSym("sys"), alSym("mmap"), 0, alSym("osz"), 3, 16418, -1, 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym(">"), alSym("om"), 0}, []any{alSym("u<="), alSym("om"), -4096}},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("os"), alSym("om")},
											[]any{alSym("set!"), alSym("oe"), []any{alSym("+"), alSym("om"), alSym("osz")}},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sc")}}},
								[]any{alSym("store"), alSym("i64"), alSym("sp"), 0, alSym("ns")},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("sp"),
									8,
									[]any{alSym("+"), alSym("ns"), alSym("ssz")},
								},
								[]any{alSym("store"), alSym("i64"), alSym("sp"), 16, alSym("ssz")},
								[]any{alSym("store"), alSym("i64"), alSym("sp"), 24, alSym("os")},
								[]any{alSym("store"), alSym("i64"), alSym("sp"), 32, alSym("oe")},
								[]any{alSym("store"), alSym("i64"), alSym("sp"), 40, alSym("os")},
								[]any{alSym("store"), alSym("i64"), alSym("sp"), 48, 0},
								[]any{alSym("store"), alSym("i64"), alSym("sp"), 56, 0},
								[]any{alSym("store"), alSym("i64"), alSym("sp"), 64, alSym("ssz")},
								[]any{alSym("store"), alSym("i64"), alSym("sp"), 72, []any{alSym("+"), alSym("sc"), 80}},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc"), 2128}},
									0,
									0,
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc"), 2136}},
									0,
									0,
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc"), 2144}},
									0,
									0,
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc"), 2152}},
									0,
									0,
								},
								[]any{alSym("ret"), alSym("sc")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_reset_scratch",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{
						alSym("sc"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69648}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("sc"), 0}, 0},
					[]any{alSym("call-void"), "rt_w2p_sbin_release_all", 0},
					[]any{
						alSym("progn"),
						[]any{alSym("store"), alSym("i64"), alSym("sc"), 56, 0},
						[]any{alSym("store"), alSym("i64"), alSym("sc"), 64, 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("sc"), 72}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_fut_weak_release_all", alSym("tc"), 0},
						[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", alSym("tc")},
					},
				},
				[]any{alSym("store"), alSym("i64"), alSym("sc"), 104, 0},
				[]any{alSym("store"), alSym("i64"), alSym("sc"), 112, 0},
				[]any{alSym("store"), alSym("i64"), alSym("sc"), 120, 0},
				[]any{alSym("store"), alSym("i64"), alSym("sc"), 128, 0},
				[]any{alSym("store"), alSym("i64"), alSym("sc"), 136, 0},
				[]any{alSym("store"), alSym("i64"), alSym("sc"), 144, 0},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
					[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
				},
				[]any{alSym("hp-set"), alSym("ns")},
				[]any{alSym("hl-set"), alSym("ne")},
				[]any{alSym("tc-store"), alSym("old-bump"), alSym("os")},
				[]any{alSym("tc-store"), alSym("remset-count"), 0},
				[]any{alSym("tc-store"), alSym("arena-depth"), 0},
				[]any{alSym("tc-store"), alSym("arena-base"), 0},
				[]any{alSym("tc-store"), alSym("mv-count"), 0},
				[]any{alSym("tc-store"), alSym("mv-marker"), 0},
				[]any{alSym("tc-store"), alSym("catch-top"), 0},
				[]any{alSym("tc-store"), alSym("mv-roots"), 0, []any{nil}},
				[]any{alSym("tc-store"), alSym("mv-roots"), 1, []any{nil}},
				[]any{alSym("tc-store"), alSym("mv-roots"), 2, []any{nil}},
				[]any{alSym("tc-store"), alSym("mv-roots"), 3, []any{nil}},
				[]any{alSym("tc-store"), alSym("root-stash"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_enter_steal",
			[]any{[]any{alSym("save_buf"), alSym("i64")}, []any{alSym("is_nest"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("sc"), alSym("i64"), 0},
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("is_nest"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sc0"),
								alSym("i64"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_scratch"}},
									0,
								},
							},
						},
						[]any{alSym("set!"), alSym("sc"), alSym("sc0")},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sc"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("sc"), []any{alSym("call"), "rt_w2p_pool_alloc_scratch"}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sc"), 0},
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
								},
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_scratch"}},
									0,
									alSym("sc"),
								},
							},
						},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("set!"),
							alSym("sc"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69640}},
								0,
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sc"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("sc"), []any{alSym("call"), "rt_w2p_pool_alloc_scratch"}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sc"), 0},
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69640}},
									0,
									alSym("sc"),
								},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sb"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("save_buf")}}},
					[]any{alSym("store"), alSym("i64"), alSym("sb"), 0, []any{alSym("hp-get")}},
					[]any{alSym("store"), alSym("i64"), alSym("sb"), 8, []any{alSym("hl-get")}},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						16,
						[]any{alSym("tc-load"), alSym("nursery-start")},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						24,
						[]any{alSym("tc-load"), alSym("nursery-end")},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						32,
						[]any{alSym("tc-load"), alSym("nursery-size")},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						40,
						[]any{alSym("tc-load"), alSym("old-start")},
					},
					[]any{alSym("store"), alSym("i64"), alSym("sb"), 48, []any{alSym("tc-load"), alSym("old-end")}},
					[]any{alSym("store"), alSym("i64"), alSym("sb"), 56, []any{alSym("tc-load"), alSym("old-bump")}},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						64,
						[]any{alSym("tc-load"), alSym("old-alt-start")},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						72,
						[]any{alSym("tc-load"), alSym("old-alt-end")},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						80,
						[]any{alSym("tc-load"), alSym("semi-size")},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						88,
						[]any{alSym("tc-load"), alSym("remset-buf")},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						96,
						[]any{alSym("tc-load"), alSym("remset-count")},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						104,
						[]any{alSym("tc-load"), alSym("remset-cap")},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						112,
						[]any{alSym("tc-load"), alSym("arena-base")},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						120,
						[]any{alSym("tc-load"), alSym("arena-depth")},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						128,
						[]any{alSym("tc-load"), alSym("non-main")},
					},
					[]any{
						alSym("store"),
						alSym("val"),
						alSym("sb"),
						136,
						[]any{alSym("tc-load"), alSym("mv-roots"), 0},
					},
					[]any{
						alSym("store"),
						alSym("val"),
						alSym("sb"),
						144,
						[]any{alSym("tc-load"), alSym("mv-roots"), 1},
					},
					[]any{
						alSym("store"),
						alSym("val"),
						alSym("sb"),
						152,
						[]any{alSym("tc-load"), alSym("mv-roots"), 2},
					},
					[]any{
						alSym("store"),
						alSym("val"),
						alSym("sb"),
						160,
						[]any{alSym("tc-load"), alSym("mv-roots"), 3},
					},
					[]any{
						alSym("store"),
						alSym("val"),
						alSym("sb"),
						168,
						[]any{alSym("tc-load"), alSym("root-stash")},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						176,
						[]any{alSym("tc-load"), alSym("catch-top")},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						184,
						[]any{alSym("tc-load"), alSym("mv-count")},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						192,
						[]any{alSym("tc-load"), alSym("mv-marker")},
					},
					[]any{alSym("store"), alSym("i64"), alSym("sb"), 200, alSym("sc")},
					[]any{alSym("store"), alSym("i64"), alSym("sb"), 208, []any{alSym("tc-load"), alSym("sandbox")}},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						216,
						[]any{alSym("tc-load"), alSym("sb-stack-limit")},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						224,
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69632}},
							0,
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						232,
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 432}},
							0,
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						240,
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69648}},
							0,
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						248,
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69696}},
							0,
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						2304,
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69704}},
							0,
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						2312,
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69712}},
							0,
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						2320,
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
							0,
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						2328,
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69752}},
							0,
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						2336,
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69760}},
							0,
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						2344,
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69768}},
							0,
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						2352,
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69776}},
							0,
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						2360,
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69784}},
							0,
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("sb"),
						2368,
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69792}},
							0,
						},
					},
					[]any{alSym("store"), alSym("i64"), alSym("sb"), 2376, alSym("is_nest")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ad"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-depth")}}},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("ad"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("cad"),
										alSym("i64"),
										[]any{alSym("if"), []any{alSym(">"), alSym("ad"), 64}, 64, alSym("ad")},
									},
								},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("save_buf"), 256}},
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63424}},
									[]any{alSym("shl"), alSym("cad"), 5},
								},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("scp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sc")}}},
						[]any{alSym("hp-set"), []any{alSym("load"), alSym("i64"), alSym("scp"), 0}},
						[]any{alSym("hl-set"), []any{alSym("load"), alSym("i64"), alSym("scp"), 8}},
						[]any{
							alSym("tc-store"),
							alSym("nursery-start"),
							[]any{alSym("load"), alSym("i64"), alSym("scp"), 0},
						},
						[]any{
							alSym("tc-store"),
							alSym("nursery-end"),
							[]any{alSym("load"), alSym("i64"), alSym("scp"), 8},
						},
						[]any{
							alSym("tc-store"),
							alSym("nursery-size"),
							[]any{alSym("load"), alSym("i64"), alSym("scp"), 16},
						},
						[]any{
							alSym("tc-store"),
							alSym("old-start"),
							[]any{alSym("load"), alSym("i64"), alSym("scp"), 24},
						},
						[]any{alSym("tc-store"), alSym("old-end"), []any{alSym("load"), alSym("i64"), alSym("scp"), 32}},
						[]any{
							alSym("tc-store"),
							alSym("old-bump"),
							[]any{alSym("load"), alSym("i64"), alSym("scp"), 40},
						},
						[]any{alSym("tc-store"), alSym("old-alt-start"), 0},
						[]any{alSym("tc-store"), alSym("old-alt-end"), 0},
						[]any{
							alSym("tc-store"),
							alSym("remset-buf"),
							[]any{alSym("load"), alSym("i64"), alSym("scp"), 48},
						},
						[]any{alSym("tc-store"), alSym("remset-count"), 0},
						[]any{
							alSym("tc-store"),
							alSym("remset-cap"),
							[]any{alSym("load"), alSym("i64"), alSym("scp"), 56},
						},
						[]any{
							alSym("tc-store"),
							alSym("semi-size"),
							[]any{alSym("load"), alSym("i64"), alSym("scp"), 64},
						},
						[]any{alSym("tc-store"), alSym("arena-base"), 0},
						[]any{alSym("tc-store"), alSym("arena-depth"), 0},
						[]any{alSym("tc-store"), alSym("non-main"), 2},
						[]any{alSym("tc-store"), alSym("sandbox"), 0},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69632}},
							0,
							alSym("save_buf"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 432}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69648}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69696}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69704}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69712}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69752}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69760}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69768}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69776}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69784}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69792}},
							0,
							0,
						},
						[]any{alSym("tc-store"), alSym("catch-top"), 0},
						[]any{alSym("tc-store"), alSym("mv-count"), 0},
						[]any{alSym("tc-store"), alSym("mv-marker"), 0},
						[]any{alSym("tc-store"), alSym("mv-roots"), 0, []any{nil}},
						[]any{alSym("tc-store"), alSym("mv-roots"), 1, []any{nil}},
						[]any{alSym("tc-store"), alSym("mv-roots"), 2, []any{nil}},
						[]any{alSym("tc-store"), alSym("mv-roots"), 3, []any{nil}},
						[]any{alSym("tc-store"), alSym("root-stash"), []any{nil}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_exit_steal",
			[]any{[]any{alSym("save_buf"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("sb"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("save_buf")}},
					[]any{alSym("sc"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sb"), 200}},
					[]any{alSym("scp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sc")}},
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
				},
				[]any{
					alSym("if"),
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
					[]any{alSym("call-void"), "rt_w2p_sbin_release_all", 1},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69704}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69712}},
							0,
							0,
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
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
							0,
						},
						0,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_fut_weak_release_all", alSym("tc"), 0},
						[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", alSym("tc")},
						[]any{alSym("call-void"), "rt_w1s_fut_weak_unmap_tab", alSym("tc")},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scp"),
					0,
					[]any{alSym("tc-load"), alSym("nursery-start")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scp"),
					8,
					[]any{alSym("tc-load"), alSym("nursery-end")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scp"),
					16,
					[]any{alSym("tc-load"), alSym("nursery-size")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scp"),
					24,
					[]any{alSym("tc-load"), alSym("old-start")},
				},
				[]any{alSym("store"), alSym("i64"), alSym("scp"), 32, []any{alSym("tc-load"), alSym("old-end")}},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scp"),
					40,
					[]any{alSym("tc-load"), alSym("old-start")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scp"),
					48,
					[]any{alSym("tc-load"), alSym("remset-buf")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scp"),
					56,
					[]any{alSym("tc-load"), alSym("remset-cap")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("scp"),
					64,
					[]any{alSym("tc-load"), alSym("semi-size")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("sa"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-start")}},
						[]any{alSym("se"), alSym("i64"), []any{alSym("tc-load"), alSym("old-alt-end")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("sa"), 0},
							[]any{alSym("u>"), alSym("se"), alSym("sa")},
							[]any{alSym("!="), alSym("sa"), []any{alSym("tc-load"), alSym("nursery-start")}},
							[]any{alSym("!="), alSym("sa"), []any{alSym("tc-load"), alSym("old-start")}},
						},
						[]any{
							alSym("sys-void"),
							alSym("munmap"),
							alSym("sa"),
							[]any{alSym("-"), alSym("se"), alSym("sa")},
						},
					},
				},
				[]any{alSym("hp-set"), []any{alSym("load"), alSym("i64"), alSym("sb"), 0}},
				[]any{alSym("hl-set"), []any{alSym("load"), alSym("i64"), alSym("sb"), 8}},
				[]any{
					alSym("tc-store"),
					alSym("nursery-start"),
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 16},
				},
				[]any{
					alSym("tc-store"),
					alSym("nursery-end"),
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 24},
				},
				[]any{
					alSym("tc-store"),
					alSym("nursery-size"),
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 32},
				},
				[]any{
					alSym("tc-store"),
					alSym("old-start"),
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 40},
				},
				[]any{alSym("tc-store"), alSym("old-end"), []any{alSym("load"), alSym("i64"), alSym("sb"), 48}},
				[]any{alSym("tc-store"), alSym("old-bump"), []any{alSym("load"), alSym("i64"), alSym("sb"), 56}},
				[]any{
					alSym("tc-store"),
					alSym("old-alt-start"),
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 64},
				},
				[]any{
					alSym("tc-store"),
					alSym("old-alt-end"),
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 72},
				},
				[]any{
					alSym("tc-store"),
					alSym("semi-size"),
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 80},
				},
				[]any{
					alSym("tc-store"),
					alSym("remset-buf"),
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 88},
				},
				[]any{
					alSym("tc-store"),
					alSym("remset-count"),
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 96},
				},
				[]any{
					alSym("tc-store"),
					alSym("remset-cap"),
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 104},
				},
				[]any{
					alSym("tc-store"),
					alSym("arena-base"),
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 112},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ad"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sb"), 120}}},
					[]any{alSym("tc-store"), alSym("arena-depth"), alSym("ad")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("ad"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("cad"),
									alSym("i64"),
									[]any{alSym("if"), []any{alSym(">"), alSym("ad"), 64}, 64, alSym("ad")},
								},
							},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63424}},
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("save_buf"), 256}},
								[]any{alSym("shl"), alSym("cad"), 5},
							},
						},
					},
				},
				[]any{
					alSym("tc-store"),
					alSym("non-main"),
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 128},
				},
				[]any{
					alSym("tc-store"),
					alSym("mv-roots"),
					0,
					[]any{alSym("load"), alSym("val"), alSym("sb"), 136},
				},
				[]any{
					alSym("tc-store"),
					alSym("mv-roots"),
					1,
					[]any{alSym("load"), alSym("val"), alSym("sb"), 144},
				},
				[]any{
					alSym("tc-store"),
					alSym("mv-roots"),
					2,
					[]any{alSym("load"), alSym("val"), alSym("sb"), 152},
				},
				[]any{
					alSym("tc-store"),
					alSym("mv-roots"),
					3,
					[]any{alSym("load"), alSym("val"), alSym("sb"), 160},
				},
				[]any{
					alSym("tc-store"),
					alSym("root-stash"),
					[]any{alSym("load"), alSym("val"), alSym("sb"), 168},
				},
				[]any{
					alSym("tc-store"),
					alSym("catch-top"),
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 176},
				},
				[]any{
					alSym("tc-store"),
					alSym("mv-count"),
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 184},
				},
				[]any{
					alSym("tc-store"),
					alSym("mv-marker"),
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 192},
				},
				[]any{alSym("tc-store"), alSym("sandbox"), []any{alSym("load"), alSym("i64"), alSym("sb"), 208}},
				[]any{
					alSym("tc-store"),
					alSym("sb-stack-limit"),
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 216},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69632}},
					0,
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 224},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 432}},
					0,
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 232},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69648}},
					0,
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 240},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69696}},
					0,
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 248},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69704}},
					0,
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 2304},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69712}},
					0,
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 2312},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69720}},
					0,
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 2320},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69752}},
					0,
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 2328},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69760}},
					0,
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 2336},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69768}},
					0,
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 2344},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69776}},
					0,
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 2352},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69784}},
					0,
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 2360},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69792}},
					0,
					[]any{alSym("load"), alSym("i64"), alSym("sb"), 2368},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_enc_out",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 0},
						[]any{alSym("=="), alSym("w"), 7},
					},
					[]any{alSym("ret"), alSym("w")},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("m"), alSym("i64")}, []any{alSym("st"), alSym("i64")}},
					[]any{alSym("call"), "rt_w2p_xfer_pack", alSym("v")},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("m"), 0},
						[]any{alSym("call-void"), "rt_w2p_xfer_raise", alSym("st")},
					},
					[]any{alSym("ret"), []any{alSym("or"), alSym("m"), 1}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_dec_out",
			[]any{[]any{alSym("enc"), alSym("i64")}, []any{alSym("keep"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), []any{alSym("and"), alSym("enc"), 7}, 0},
					[]any{alSym("=="), alSym("enc"), 7},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), alSym("enc")}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("msg"), alSym("i64"), []any{alSym("and"), alSym("enc"), -8}},
					[]any{alSym("v"), alSym("val"), []any{alSym("call"), "rt_w2p_xfer_unpack", alSym("msg")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("keep"), 0},
					[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("msg")},
				},
				[]any{alSym("ret"), alSym("v")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_check_traps",
			[]any{
				[]any{alSym("out_arr"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("free_job"), alSym("i64")},
				[]any{alSym("job"), alSym("i64")},
				[]any{alSym("lock_addr"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{
				alSym("let"),
				[]any{[]any{alSym("i"), alSym("i64"), 0}, []any{alSym("found"), alSym("i64"), -1}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("e"),
								alSym("i64"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), alSym("out_arr"), []any{alSym("shl"), alSym("i"), 3}},
									},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("e"), 7}, 3},
							[]any{alSym("progn"), []any{alSym("set!"), alSym("found"), alSym("i")}, []any{alSym("break")}},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("found"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("err_enc"),
							alSym("i64"),
							[]any{
								alSym("loadx"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("out_arr")},
								alSym("found"),
								8,
								0,
							},
						},
						[]any{alSym("j"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("j"), alSym("n")},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("j"), alSym("found")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("e"),
										alSym("i64"),
										[]any{
											alSym("loadx"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("out_arr")},
											alSym("j"),
											8,
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("=="), []any{alSym("and"), alSym("e"), 7}, 1},
										[]any{alSym("=="), []any{alSym("and"), alSym("e"), 7}, 3},
									},
									[]any{alSym("call-void"), "rt_w2p_msg_free", []any{alSym("and"), alSym("e"), -8}},
								},
							},
						},
						[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("free_job"), 0},
						[]any{
							alSym("sys-void"),
							alSym("munmap"),
							alSym("job"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("lock_addr"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 12},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("lock_addr")},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("one"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
							[]any{alSym("tcr"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("one")}, 0, alSym("err_enc")},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tcr"), 69656}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tcr"), 69664}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tcr"), 69672}},
							0,
							alSym("one"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tcr"), 69680}},
							0,
							1,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tcr"), 69688}},
							0,
							0,
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("err_msg"),
								alSym("val"),
								[]any{alSym("call"), "rt_w2p_pool_dec_out", alSym("err_enc"), 0},
							},
							[]any{alSym("_clr"), alSym("i64"), []any{alSym("call"), "rt_w2p_pool_rec_clear"}},
							[]any{
								alSym("emsg"),
								alSym("val"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("err_msg")}, 7}, 2},
									alSym("err_msg"),
									[]any{alSym("call"), "rt_b_format_sexp", alSym("err_msg")},
								},
							},
							[]any{alSym("av"), alSym("ptr"), []any{alSym("alloca"), 8}},
						},
						[]any{alSym("store"), alSym("val"), alSym("av"), 0, alSym("emsg")},
						[]any{alSym("call-void"), "rt_b_error", 1, alSym("av")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_rec_clear",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69656}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69664}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69672}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69680}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69688}},
					0,
					0,
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_prep_job",
			[]any{
				[]any{alSym("kind"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("lock_to_unlk"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("j"), alSym("i64"), 0},
					[]any{alSym("in_a"), alSym("i64"), 0},
					[]any{alSym("out_a"), alSym("i64"), 0},
					[]any{alSym("mbytes"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<="), alSym("n"), 126},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("j"), []any{alSym("sym-addr"), "rt_pool_l0_inline_job"}},
						[]any{alSym("set!"), alSym("in_a"), []any{alSym("+"), alSym("j"), 64}},
						[]any{alSym("set!"), alSym("out_a"), []any{alSym("+"), alSym("j"), 1088}},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), alSym("n"), 1048576},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("lock_to_unlk"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("lock_to_unlk")},
									},
								},
								[]any{alSym("call-void"), "rt_prim_oob"},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{
							alSym("set!"),
							alSym("mbytes"),
							[]any{alSym("and"), []any{alSym("+"), []any{alSym("shl"), alSym("n"), 4}, 4159}, -4096},
						},
						[]any{
							alSym("set!"),
							alSym("j"),
							[]any{alSym("sys"), alSym("mmap"), 0, alSym("mbytes"), 3, 34, -1, 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("j"), 0}, []any{alSym("u>"), alSym("j"), -4096}},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("lock_to_unlk"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("lock_to_unlk")},
									},
								},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{alSym("set!"), alSym("in_a"), []any{alSym("+"), alSym("j"), 64}},
						[]any{
							alSym("set!"),
							alSym("out_a"),
							[]any{alSym("+"), alSym("in_a"), []any{alSym("shl"), alSym("n"), 3}},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("jp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("j")}}},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 0, alSym("kind")},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 8, alSym("n")},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 16, 0},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 24, 0},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 32, alSym("in_a")},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 40, alSym("out_a")},
					[]any{alSym("store"), alSym("i64"), alSym("jp"), 48, alSym("mbytes")},
					[]any{alSym("store"), alSym("val"), alSym("jp"), 56, []any{nil}},
					[]any{
						alSym("memset"),
						[]any{alSym("i64->ptr"), alSym("out_a")},
						[]any{alSym("trunc"), alSym("i8"), 0},
						[]any{alSym("shl"), alSym("n"), 3},
					},
					[]any{alSym("ret"), alSym("j")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_enc_entry",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("self"), alSym("val"), []any{alSym("clo-self")}},
					[]any{
						alSym("sp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("self")}, 4}},
					},
					[]any{alSym("payload"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 40}},
					[]any{
						alSym("is_err"),
						alSym("i64"),
						[]any{
							alSym("sar"),
							[]any{alSym("val->i64"), []any{alSym("load"), alSym("val"), alSym("sp"), 48}},
							3,
						},
					},
					[]any{alSym("enc_box"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 56}},
					[]any{alSym("enc"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("is_err"), 0},
					[]any{
						alSym("set!"),
						alSym("enc"),
						[]any{alSym("call"), "rt_w2p_pool_enc_out", alSym("payload")},
					},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("e"), alSym("i64")}, []any{alSym("eok"), alSym("i64")}},
						[]any{alSym("call"), "rt_w2p_pool_try_enc", alSym("payload"), 1},
						[]any{alSym("set!"), alSym("enc"), alSym("e")},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("enc_box")}, 5}},
					16,
					alSym("enc"),
				},
				[]any{alSym("ret"), []any{alSym("true")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_is_ok_sym",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 3},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("sn"),
							alSym("val"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 3}},
								8,
							},
						},
						[]any{alSym("sw"), alSym("i64"), []any{alSym("val->i64"), alSym("sn")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 2},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("sw"), 2}}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("sp"), 8}, 2},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("select"),
								[]any{
									alSym("=="),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("sp"), 16}},
									27503,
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
			"rt_w2p_pool_try_enc_opt",
			[]any{
				[]any{alSym("payload"), alSym("val")},
				[]any{alSym("is_err"), alSym("i64")},
				[]any{alSym("allow_small"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("is_err"), 0},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("pw"), alSym("i64"), []any{alSym("val->i64"), alSym("payload")}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), []any{alSym("and"), alSym("pw"), 7}, 0},
							[]any{alSym("=="), alSym("pw"), 7},
						},
						[]any{alSym("ret"), alSym("pw"), 1},
					},
				},
			},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("msg"), alSym("i64")}, []any{alSym("st"), alSym("i64")}},
				[]any{alSym("call"), "rt_w2p_xfer_pack_opt", alSym("payload"), alSym("allow_small")},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("msg"), 0},
					[]any{
						alSym("ret"),
						[]any{
							alSym("or"),
							alSym("msg"),
							[]any{alSym("if"), []any{alSym("=="), alSym("is_err"), 0}, 1, 3},
						},
						1,
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("st"), 2}, []any{alSym("ret"), 3, 0}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("why"), alSym("val"), []any{alSym("call"), "rt_w2p_xfer_fail_msg", alSym("st")}}},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("fmsg"), alSym("i64")}, []any{alSym("fst"), alSym("i64")}},
						[]any{alSym("call"), "rt_w2p_xfer_pack_opt", alSym("why"), alSym("allow_small")},
						[]any{alSym("ret"), []any{alSym("or"), alSym("fmsg"), 3}, 0},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_try_enc",
			[]any{[]any{alSym("payload"), alSym("val")}, []any{alSym("is_err"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("tailcall"), "rt_w2p_pool_try_enc_opt", alSym("payload"), alSym("is_err"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_pool_exec_task",
			[]any{[]any{alSym("job"), alSym("i64")}, []any{alSym("idx"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("jp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("job")}},
					[]any{alSym("kind"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("jp"), 0}},
					[]any{alSym("in_a"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("jp"), 32}},
					[]any{alSym("wclo"), alSym("val"), []any{nil}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("kind"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("fn"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("jp"), 56}},
							[]any{
								alSym("el"),
								alSym("val"),
								[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("in_a")}, alSym("idx"), 8, 0},
							},
						},
						[]any{
							alSym("set!"),
							alSym("wclo"),
							[]any{
								alSym("call"),
								"rt_alloc_clo",
								[]any{alSym("sym-addr"), "rt_w2p_apply1_entry"},
								0,
								2,
								[]any{nil},
							},
						},
						[]any{
							alSym("store"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
							40,
							alSym("fn"),
						},
						[]any{
							alSym("store"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
							48,
							alSym("el"),
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("kind"), 1},
						[]any{
							alSym("set!"),
							alSym("wclo"),
							[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("in_a")}, alSym("idx"), 8, 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("kind"), 3},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("bounds"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("in_a")}, alSym("idx"), 8, 0},
									},
									[]any{alSym("lo"), alSym("i64"), []any{alSym("shr"), alSym("bounds"), 32}},
									[]any{alSym("hi"), alSym("i64"), []any{alSym("and"), alSym("bounds"), 4294967295}},
									[]any{alSym("fn"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("jp"), 56}},
									[]any{alSym("vv"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("jp"), 24}},
								},
								[]any{
									alSym("set!"),
									alSym("wclo"),
									[]any{
										alSym("call"),
										"rt_alloc_clo",
										[]any{alSym("sym-addr"), "rt_w2p_pmap_chunk_entry"},
										0,
										4,
										[]any{nil},
									},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
									40,
									alSym("fn"),
								},
								[]any{
									alSym("store"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
									48,
									alSym("vv"),
								},
								[]any{
									alSym("store"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
									56,
									[]any{alSym("fix-word"), []any{alSym("shl"), alSym("lo"), 3}},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
									64,
									[]any{alSym("fix-word"), []any{alSym("shl"), alSym("hi"), 3}},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("bounds"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("in_a")}, alSym("idx"), 8, 0},
									},
									[]any{alSym("lo"), alSym("i64"), []any{alSym("shr"), alSym("bounds"), 32}},
									[]any{alSym("hi"), alSym("i64"), []any{alSym("and"), alSym("bounds"), 4294967295}},
									[]any{alSym("mfn"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("jp"), 56}},
									[]any{
										alSym("ctxp"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("load"), alSym("i64"), alSym("jp"), 24}},
									},
									[]any{alSym("xs"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("ctxp"), 0}},
									[]any{alSym("comb"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("ctxp"), 8}},
									[]any{alSym("init_v"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("ctxp"), 16}},
								},
								[]any{
									alSym("set!"),
									alSym("wclo"),
									[]any{
										alSym("call"),
										"rt_alloc_clo",
										[]any{alSym("sym-addr"), "rt_w2p_pfold_chunk_entry"},
										0,
										6,
										[]any{nil},
									},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
									40,
									alSym("mfn"),
								},
								[]any{
									alSym("store"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
									48,
									alSym("comb"),
								},
								[]any{
									alSym("store"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
									56,
									alSym("init_v"),
								},
								[]any{
									alSym("store"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
									64,
									alSym("xs"),
								},
								[]any{
									alSym("store"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
									72,
									[]any{alSym("fix-word"), []any{alSym("shl"), alSym("lo"), 3}},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
									80,
									[]any{alSym("fix-word"), []any{alSym("shl"), alSym("hi"), 3}},
								},
							},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("res"), alSym("val"), []any{alSym("call-rt"), "rt_b_xa_try", alSym("wclo")}},
						[]any{
							alSym("rp"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("res")}, 5}},
						},
						[]any{alSym("tag"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 16}},
						[]any{alSym("payload"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 24}},
						[]any{
							alSym("is_err"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("call"), "rt_w2p_is_ok_sym", alSym("tag")}, 0},
								0,
								1,
							},
						},
						[]any{alSym("pw"), alSym("i64"), []any{alSym("val->i64"), alSym("payload")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("is_err"), 0},
							[]any{
								alSym("or"),
								[]any{alSym("=="), []any{alSym("and"), alSym("pw"), 7}, 0},
								[]any{alSym("=="), alSym("pw"), 7},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("out_a"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
								},
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), alSym("out_a"), []any{alSym("shl"), alSym("idx"), 3}},
								},
								0,
								alSym("pw"),
							},
							[]any{alSym("call-void"), "rt_w2p_pool_reset_scratch"},
						},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("enc"), alSym("i64")}, []any{alSym("eok"), alSym("i64")}},
							[]any{alSym("call"), "rt_w2p_pool_try_enc_opt", alSym("payload"), alSym("is_err"), 1},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("out_a"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
									},
								},
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), alSym("out_a"), []any{alSym("shl"), alSym("idx"), 3}},
									},
									0,
									alSym("enc"),
								},
							},
							[]any{alSym("call-void"), "rt_w2p_pool_reset_scratch"},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_fut_release_blk",
			[]any{[]any{alSym("blk"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("<="), alSym("blk"), 2}, []any{alSym("ret")}},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("old"),
						alSym("i64"),
						[]any{
							alSym("xadd"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("blk"), 56}},
							0,
							-1,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("old"), 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("enc"),
								alSym("i64"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("blk"), 40}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), []any{alSym("and"), alSym("enc"), 7}, 0},
								[]any{alSym("!="), alSym("enc"), 7},
							},
							[]any{alSym("call-void"), "rt_w2p_msg_free", []any{alSym("and"), alSym("enc"), -8}},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 8, 4096},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 16, 0},
						[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("blk")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_fut_build_clo",
			[]any{[]any{alSym("blk"), alSym("i64")}, []any{alSym("clear_env_first"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("blk")}},
					[]any{
						alSym("env_msg"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("clear_env_first"), 0},
							[]any{alSym("xchg"), alSym("i64"), alSym("bp"), 32, 0},
							[]any{alSym("load"), alSym("i64"), alSym("bp"), 32},
						},
					},
					[]any{alSym("env_lst"), alSym("val"), []any{nil}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("env_msg"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ev"), alSym("val"), []any{alSym("call"), "rt_w2p_xfer_unpack", alSym("env_msg")}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("clear_env_first"), 0},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 32, 0},
						},
						[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("env_msg")},
						[]any{alSym("set!"), alSym("env_lst"), alSym("ev")},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("bp2"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("blk")}},
						[]any{alSym("fn_p"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("bp2"), 8}},
						[]any{alSym("ar"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("bp2"), 16}},
						[]any{alSym("nenv"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("bp2"), 24}},
						[]any{
							alSym("sv"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("env_lst")}, 7}, 1},
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("env_lst")}, 1}},
									8,
								},
								[]any{nil},
							},
						},
						[]any{
							alSym("clo"),
							alSym("val"),
							[]any{alSym("call"), "rt_alloc_clo", alSym("fn_p"), alSym("ar"), alSym("nenv"), alSym("sv")},
						},
						[]any{
							alSym("cur"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("env_lst")}, 7}, 1},
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("env_lst")}, 1}},
									16,
								},
								[]any{nil},
							},
						},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("nenv")},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ev"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
											8,
										},
									},
									[]any{
										alSym("nx"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
											16,
										},
									},
								},
								[]any{
									alSym("call-void"),
									"rt_rem_slot",
									[]any{
										alSym("+"),
										[]any{alSym("-"), []any{alSym("val->i64"), alSym("clo")}, 4},
										[]any{alSym("+"), 40, []any{alSym("*"), alSym("i"), 8}},
									},
									[]any{alSym("val->i64"), alSym("ev")},
								},
								[]any{alSym("set!"), alSym("cur"), alSym("nx")},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret"), alSym("clo")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_fut_run_entry",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("self"), alSym("val"), []any{alSym("clo-self")}},
					[]any{
						alSym("blk"),
						alSym("i64"),
						[]any{
							alSym("val->i64"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("self")}, 4}},
								40,
							},
						},
					},
					[]any{alSym("clo"), alSym("val"), []any{alSym("call"), "rt_w2p_fut_build_clo", alSym("blk"), 0}},
				},
				[]any{alSym("ret"), []any{alSym("call-rt"), "rt_call_clo", alSym("clo"), 0, 0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pool_exec_future",
			[]any{[]any{alSym("blk"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("wclo"),
						alSym("val"),
						[]any{
							alSym("call"),
							"rt_alloc_clo",
							[]any{alSym("sym-addr"), "rt_w2p_fut_run_entry"},
							0,
							1,
							[]any{nil},
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("val"),
					[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wclo")}, 4}},
					40,
					[]any{alSym("i64->val"), alSym("blk")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("res"), alSym("val"), []any{alSym("call"), "rt_w2p_try_fresh_arena", alSym("wclo")}},
						[]any{
							alSym("left"),
							alSym("i64"),
							[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 32, 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("left"), 0},
						[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("left")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("rp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("res")}, 5}},
							},
							[]any{alSym("tag"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 16}},
							[]any{alSym("payload"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 24}},
							[]any{
								alSym("is_err"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("call"), "rt_w2p_is_ok_sym", alSym("tag")}, 0},
									0,
									1,
								},
							},
						},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("enc"), alSym("i64")}, []any{alSym("eok"), alSym("i64")}},
							[]any{alSym("call"), "rt_w2p_pool_try_enc", alSym("payload"), alSym("is_err")},
							[]any{
								alSym("if"),
								[]any{alSym("and"), []any{alSym("=="), alSym("is_err"), 0}, []any{alSym("!="), alSym("eok"), 0}},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store-rel"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("blk")},
										40,
										alSym("enc"),
									},
									[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0, 2},
									[]any{alSym("sys-void"), alSym("futex"), alSym("blk"), 129, 2147483647, 0, 0, 0},
									[]any{alSym("call-void"), "rt_w2p_fut_release_blk", alSym("blk")},
									[]any{alSym("ret"), alSym("payload")},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store-rel"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("blk")},
										40,
										alSym("enc"),
									},
									[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0, 3},
									[]any{alSym("sys-void"), alSym("futex"), alSym("blk"), 129, 2147483647, 0, 0, 0},
									[]any{alSym("call-void"), "rt_w2p_fut_release_blk", alSym("blk")},
									[]any{alSym("ret"), alSym("payload")},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_exec_future_inline_try",
			[]any{[]any{alSym("blk"), alSym("i64")}, []any{alSym("prev_blk"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("clo"), alSym("val"), []any{alSym("call"), "rt_w2p_fut_build_clo", alSym("blk"), 0}},
					[]any{
						alSym("payload"),
						alSym("val"),
						[]any{alSym("call"), "rt_call_clo_task", alSym("clo"), 0, 0},
					},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("enc"), alSym("i64")}, []any{alSym("eok"), alSym("i64")}},
					[]any{alSym("call"), "rt_w2p_pool_try_enc", alSym("payload"), 0},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69696}},
						0,
						alSym("prev_blk"),
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 72, 0},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("eok"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("blk")},
								40,
								alSym("enc"),
							},
							[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0, 2},
							[]any{alSym("sys-void"), alSym("futex"), alSym("blk"), 129, 2147483647, 0, 0, 0},
							[]any{alSym("call-void"), "rt_w2p_fut_release_blk", alSym("blk")},
							[]any{alSym("ret"), alSym("payload")},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("blk")},
								40,
								alSym("enc"),
							},
							[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0, 3},
							[]any{alSym("sys-void"), alSym("futex"), alSym("blk"), 129, 2147483647, 0, 0, 0},
							[]any{alSym("call-void"), "rt_w2p_fut_release_blk", alSym("blk")},
							[]any{alSym("ret"), alSym("payload")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pool_worker_entry",
			[]any{[]any{alSym("arg"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("l0_gen_seen"), alSym("i64"), 0},
					[]any{
						alSym("trim_gen"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("!="), []any{alSym("tc-load"), alSym("old-start")}, 0}, 0, -1},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("impl"),
						[]any{alSym("static"), []any{alSym("progn")}},
						[]any{
							alSym("linux"),
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
										0,
									},
									0,
								},
								[]any{alSym("break")},
							},
						},
						[]any{
							alSym("android"),
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
										0,
									},
									0,
								},
								[]any{alSym("break")},
							},
						},
						[]any{
							alSym("apple"),
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
										0,
									},
									0,
								},
								[]any{alSym("break")},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("l0_gen"),
								alSym("i64"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_gen"}},
									0,
								},
							},
							[]any{alSym("did_work"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("l0_gen"), alSym("l0_gen_seen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("j0"),
										alSym("i64"),
										[]any{
											alSym("load-acq"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_job"}},
											0,
										},
									},
								},
								[]any{alSym("set!"), alSym("l0_gen_seen"), alSym("l0_gen")},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("j0"), 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("jn"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("j0")}, 8},
											},
										},
										[]any{
											alSym("while"),
											[]any{alSym("=="), 1, 1},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("idx"),
														alSym("i64"),
														[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("j0")}, 16, 1},
													},
												},
												[]any{alSym("if"), []any{alSym("u>="), alSym("idx"), alSym("jn")}, []any{alSym("break")}},
												[]any{alSym("call-void"), "rt_pool_exec_task", alSym("j0"), alSym("idx")},
												[]any{alSym("set!"), alSym("did_work"), 1},
											},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("done_p"),
													alSym("ptr"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_done"}},
												},
												[]any{alSym("prev"), alSym("i64"), []any{alSym("xadd"), alSym("i64"), alSym("done_p"), 0, 1}},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("u>="),
													[]any{alSym("+"), alSym("prev"), 1},
													[]any{
														alSym("load-acq"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
														0,
													},
												},
												[]any{
													alSym("sys-void"),
													alSym("futex"),
													[]any{alSym("sym-addr"), "rt_pool_l0_done"},
													129,
													2147483647,
													0,
													0,
													0,
												},
											},
										},
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("j1"),
									alSym("i64"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_job"}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("j1"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("xadd"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_helpers"}},
										0,
										1,
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("j1b"),
												alSym("i64"),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_job"}},
													0,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("j1b"), 0},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("jn1"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("j1b")}, 8},
													},
												},
												[]any{
													alSym("while"),
													[]any{alSym("=="), 1, 1},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("idx"),
																alSym("i64"),
																[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("j1b")}, 16, 1},
															},
														},
														[]any{alSym("if"), []any{alSym("u>="), alSym("idx"), alSym("jn1")}, []any{alSym("break")}},
														[]any{alSym("call-void"), "rt_pool_exec_task", alSym("j1b"), alSym("idx")},
														[]any{alSym("set!"), alSym("did_work"), 1},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("p1"),
																	alSym("i64"),
																	[]any{
																		alSym("xadd"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_done"}},
																		0,
																		1,
																	},
																},
															},
															[]any{
																alSym("if"),
																[]any{alSym("u>="), []any{alSym("+"), alSym("p1"), 1}, alSym("jn1")},
																[]any{
																	alSym("sys-void"),
																	alSym("futex"),
																	[]any{alSym("sym-addr"), "rt_pool_l1_done"},
																	129,
																	2147483647,
																	0,
																	0,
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
										alSym("let"),
										[]any{
											[]any{
												alSym("hp"),
												alSym("i64"),
												[]any{
													alSym("xadd"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_helpers"}},
													0,
													-1,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("hp"), 1},
											[]any{
												alSym("sys-void"),
												alSym("futex"),
												[]any{alSym("sym-addr"), "rt_pool_l1_helpers"},
												129,
												2147483647,
												0,
												0,
												0,
											},
										},
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("ring"),
									alSym("i64"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_ring"}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("ring"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("hd"),
											alSym("i64"),
											[]any{
												alSym("load-acq"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_head"}},
												0,
											},
										},
										[]any{
											alSym("tl"),
											alSym("i64"),
											[]any{
												alSym("load-acq"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_tail"}},
												0,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("hd"), alSym("tl")},
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("flk"), alSym("i64"), []any{alSym("sym-addr"), "rt_pool_fut_lock"}},
												[]any{alSym("blk"), alSym("i64"), 0},
											},
											[]any{alSym("call-void"), "rt_spin_lock", alSym("flk")},
											[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 32},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("hd2"),
														alSym("i64"),
														[]any{
															alSym("load"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_head"}},
															0,
														},
													},
													[]any{
														alSym("tl2"),
														alSym("i64"),
														[]any{
															alSym("load"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_tail"}},
															0,
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("hd2"), alSym("tl2")},
													[]any{
														alSym("progn"),
														[]any{
															alSym("set!"),
															alSym("blk"),
															[]any{
																alSym("loadx"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), alSym("ring")},
																[]any{alSym("and"), alSym("hd2"), 255},
																8,
																0,
															},
														},
														[]any{
															alSym("store-rel"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_head"}},
															0,
															[]any{alSym("+"), alSym("hd2"), 1},
														},
													},
												},
											},
											[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 32},
											[]any{alSym("call-void"), "rt_spin_unlock", alSym("flk")},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("blk"), 0},
												[]any{
													alSym("let-mv"),
													[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
													[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0, 0, 1},
													[]any{
														alSym("if"),
														alSym("ok"),
														[]any{
															alSym("progn"),
															[]any{alSym("call"), "rt_pool_exec_future", alSym("blk")},
															[]any{alSym("call-void"), "rt_w2p_pool_reset_scratch"},
															[]any{alSym("set!"), alSym("did_work"), 1},
														},
														[]any{alSym("call-void"), "rt_w2p_fut_release_blk", alSym("blk")},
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
							[]any{alSym("=="), alSym("did_work"), 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("sp"), alSym("i64"), 0}, []any{alSym("got_w"), alSym("i64"), 0}},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("sp"), 256},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{
												alSym("load-acq"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_gen"}},
												0,
											},
											alSym("l0_gen_seen"),
										},
										[]any{alSym("progn"), []any{alSym("set!"), alSym("got_w"), 1}, []any{alSym("break")}},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{
												alSym("load-acq"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_job"}},
												0,
											},
											0,
										},
										[]any{alSym("progn"), []any{alSym("set!"), alSym("got_w"), 1}, []any{alSym("break")}},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("r2"),
												alSym("i64"),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_ring"}},
													0,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("r2"), 0},
												[]any{
													alSym("!="),
													[]any{
														alSym("load-acq"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_head"}},
														0,
													},
													[]any{
														alSym("load-acq"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_tail"}},
														0,
													},
												},
											},
											[]any{alSym("progn"), []any{alSym("set!"), alSym("got_w"), 1}, []any{alSym("break")}},
										},
									},
									[]any{alSym("spin-hint")},
									[]any{alSym("set!"), alSym("sp"), []any{alSym("+"), alSym("sp"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("got_w"), 0},
									[]any{
										alSym("set!"),
										alSym("trim_gen"),
										[]any{alSym("call"), "rt_w2p_pool_park_trim", alSym("trim_gen"), alSym("l0_gen_seen")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("got_w"), 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("ws2"),
												alSym("i64"),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_wake_seq"}},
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
													[]any{
														alSym("load-acq"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_gen"}},
														0,
													},
													alSym("l0_gen_seen"),
												},
												[]any{
													alSym("=="),
													[]any{
														alSym("load-acq"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_job"}},
														0,
													},
													0,
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("r3"),
														alSym("i64"),
														[]any{
															alSym("load-acq"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_ring"}},
															0,
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("or"),
														[]any{alSym("=="), alSym("r3"), 0},
														[]any{
															alSym("=="),
															[]any{
																alSym("load-acq"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_head"}},
																0,
															},
															[]any{
																alSym("load-acq"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_tail"}},
																0,
															},
														},
													},
													[]any{
														alSym("impl"),
														[]any{
															alSym("static"),
															[]any{
																alSym("sys-void"),
																alSym("futex"),
																[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
																128,
																alSym("ws2"),
																0,
																0,
																0,
															},
														},
														[]any{
															alSym("linux"),
															[]any{
																alSym("if"),
																[]any{
																	alSym("=="),
																	[]any{
																		alSym("load-acq"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
																		0,
																	},
																	0,
																},
																[]any{
																	alSym("sys-void"),
																	alSym("futex"),
																	[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
																	128,
																	alSym("ws2"),
																	0,
																	0,
																	0,
																},
															},
														},
														[]any{
															alSym("android"),
															[]any{
																alSym("if"),
																[]any{
																	alSym("=="),
																	[]any{
																		alSym("load-acq"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
																		0,
																	},
																	0,
																},
																[]any{
																	alSym("sys-void"),
																	alSym("futex"),
																	[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
																	128,
																	alSym("ws2"),
																	0,
																	0,
																	0,
																},
															},
														},
														[]any{
															alSym("apple"),
															[]any{
																alSym("if"),
																[]any{
																	alSym("=="),
																	[]any{
																		alSym("load-acq"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
																		0,
																	},
																	0,
																},
																[]any{
																	alSym("sys-void"),
																	alSym("futex"),
																	[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
																	128,
																	alSym("ws2"),
																	0,
																	0,
																	0,
																},
															},
														},
														[]any{
															alSym("portable"),
															[]any{
																alSym("sys-void"),
																alSym("futex"),
																[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
																128,
																alSym("ws2"),
																0,
																0,
																0,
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
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_init_abort",
			[]any{[]any{alSym("spawned"), alSym("i64")}, []any{alSym("plk"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("store-rel"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
				0,
				alSym("spawned"),
			},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("spawned"), 0},
				[]any{
					alSym("store-rel"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
					0,
					[]any{alSym("or"), 1, []any{alSym("shl"), alSym("spawned"), 8}},
				},
			},
			[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
		},
		[]any{
			alSym("routine"),
			"rt_pool_ensure_init",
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
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
						0,
					},
					0,
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("plk"), alSym("i64"), []any{alSym("sym-addr"), "rt_pool_lock"}}},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("plk")},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
							0,
						},
						0,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("wsz0"), alSym("i64")}, []any{alSym("mfl0"), alSym("i64")}},
					[]any{alSym("call"), "rt_w2p_pool_nursery_sz"},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("cap"), alSym("i64"), []any{alSym("call"), "rt_w2p_pool_worker_count"}},
							[]any{
								alSym("nw"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym(">"), alSym("cap"), 7}, 7, alSym("cap")},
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
							[]any{alSym("descs"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 280}}},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
							0,
							alSym("nw"),
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("nw")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("blk"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 2228224, 3, 34, -1, 0}}},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("<="), alSym("blk"), 0}, []any{alSym("u>"), alSym("blk"), -4096}},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("k"), alSym("i64"), 0}},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("k"), alSym("i")},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("dp"),
														alSym("ptr"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("k"), 40}}},
													},
													[]any{alSym("kb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 0}},
													[]any{alSym("kn"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 8}},
													[]any{alSym("kw"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 16}},
													[]any{alSym("ko"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 24}},
													[]any{alSym("ke"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 32}},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("!="), alSym("ko"), 0},
														[]any{alSym("u>"), alSym("ke"), alSym("ko")},
													},
													[]any{
														alSym("sys-void"),
														alSym("munmap"),
														alSym("ko"),
														[]any{alSym("-"), alSym("ke"), alSym("ko")},
													},
												},
												[]any{alSym("sys-void"), alSym("munmap"), alSym("kn"), alSym("kw")},
												[]any{alSym("sys-void"), alSym("munmap"), alSym("kb"), 2228224},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
										},
										[]any{alSym("call-void"), "rt_w2p_pool_init_abort", 0, alSym("plk")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), []any{alSym("sys"), alSym("mprotect"), alSym("blk"), 4096, 0}, 0},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("k"), alSym("i64"), 0}},
										[]any{alSym("sys-void"), alSym("munmap"), alSym("blk"), 2228224},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("k"), alSym("i")},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("dp"),
														alSym("ptr"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("k"), 40}}},
													},
													[]any{alSym("kb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 0}},
													[]any{alSym("kn"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 8}},
													[]any{alSym("kw"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 16}},
													[]any{alSym("ko"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 24}},
													[]any{alSym("ke"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 32}},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("!="), alSym("ko"), 0},
														[]any{alSym("u>"), alSym("ke"), alSym("ko")},
													},
													[]any{
														alSym("sys-void"),
														alSym("munmap"),
														alSym("ko"),
														[]any{alSym("-"), alSym("ke"), alSym("ko")},
													},
												},
												[]any{alSym("sys-void"), alSym("munmap"), alSym("kn"), alSym("kw")},
												[]any{alSym("sys-void"), alSym("munmap"), alSym("kb"), 2228224},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
										},
										[]any{alSym("call-void"), "rt_w2p_pool_init_abort", 0, alSym("plk")},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("wsz"), alSym("i64"), alSym("wsz0")},
										[]any{alSym("mfl"), alSym("i64"), alSym("mfl0")},
										[]any{
											alSym("ns"),
											alSym("i64"),
											[]any{alSym("sys"), alSym("mmap"), 0, alSym("wsz"), 3, alSym("mfl"), -1, 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
											[]any{alSym("!="), alSym("mfl"), 34},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("wsz"), 16777216},
											[]any{alSym("set!"), alSym("mfl"), 34},
											[]any{
												alSym("set!"),
												alSym("ns"),
												[]any{alSym("sys"), alSym("mmap"), 0, alSym("wsz"), 3, 34, -1, 0},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("k"), alSym("i64"), 0}},
											[]any{alSym("sys-void"), alSym("munmap"), alSym("blk"), 2228224},
											[]any{
												alSym("while"),
												[]any{alSym("<"), alSym("k"), alSym("i")},
												[]any{
													alSym("let*"),
													[]any{
														[]any{
															alSym("dp"),
															alSym("ptr"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("k"), 40}}},
														},
														[]any{alSym("kb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 0}},
														[]any{alSym("kn"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 8}},
														[]any{alSym("kw"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 16}},
														[]any{alSym("ko"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 24}},
														[]any{alSym("ke"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 32}},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("!="), alSym("ko"), 0},
															[]any{alSym("u>"), alSym("ke"), alSym("ko")},
														},
														[]any{
															alSym("sys-void"),
															alSym("munmap"),
															alSym("ko"),
															[]any{alSym("-"), alSym("ke"), alSym("ko")},
														},
													},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("kn"), alSym("kw")},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("kb"), 2228224},
												},
												[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
											},
											[]any{alSym("call-void"), "rt_w2p_pool_init_abort", 0, alSym("plk")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("mfl"), 16418},
										[]any{alSym("call-void"), "rt_w1s_thp_hint", alSym("ns"), alSym("wsz"), 0},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("os"), alSym("i64"), 0}, []any{alSym("oe"), alSym("i64"), 0}},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("mfl"), 16418},
											[]any{
												alSym("let*"),
												[]any{
													[]any{alSym("osz"), alSym("i64"), []any{alSym("shl"), alSym("wsz"), 1}},
													[]any{
														alSym("om"),
														alSym("i64"),
														[]any{alSym("sys"), alSym("mmap"), 0, alSym("osz"), 3, 16418, -1, 0},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("and"), []any{alSym(">"), alSym("om"), 0}, []any{alSym("u<="), alSym("om"), -4096}},
													[]any{
														alSym("progn"),
														[]any{alSym("set!"), alSym("os"), alSym("om")},
														[]any{alSym("set!"), alSym("oe"), []any{alSym("+"), alSym("om"), alSym("osz")}},
													},
												},
											},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{alSym("lid"), alSym("i64"), []any{alSym("call"), "rt_w2p_alloc_local_id"}},
												[]any{alSym("tc"), alSym("i64"), []any{alSym("+"), alSym("blk"), 2097152}},
												[]any{alSym("tp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("tc")}},
												[]any{
													alSym("dp"),
													alSym("ptr"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("i"), 40}}},
												},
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
													[]any{alSym("and"), alSym("lid"), 4294967295},
												},
											},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 16, alSym("ns")},
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("tp"),
												24,
												[]any{alSym("+"), alSym("ns"), alSym("wsz")},
											},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 32, alSym("wsz")},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 40, alSym("os")},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 48, alSym("oe")},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 56, alSym("os")},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 64, 0},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 72, 0},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 80, alSym("wsz")},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 120, 0},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 136, 0},
											[]any{alSym("store"), alSym("val"), alSym("tp"), 232, []any{nil}},
											[]any{alSym("store"), alSym("val"), alSym("tp"), 240, []any{nil}},
											[]any{alSym("store"), alSym("val"), alSym("tp"), 248, []any{nil}},
											[]any{alSym("store"), alSym("val"), alSym("tp"), 256, []any{nil}},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 272, 2},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 504, []any{alSym("+"), alSym("blk"), 131072}},
											[]any{alSym("store"), alSym("val"), alSym("tp"), 65480, []any{nil}},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 69648, 0},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("blk")},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 8, alSym("ns")},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 16, alSym("wsz")},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 24, alSym("os")},
											[]any{alSym("store"), alSym("i64"), alSym("dp"), 32, alSym("oe")},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("set!"), alSym("i"), 0},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("nw")},
							[]any{
								alSym("impl"),
								[]any{
									alSym("apple"),
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("dp"),
												alSym("ptr"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("i"), 40}}},
											},
											[]any{alSym("blk"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 0}},
											[]any{alSym("tc"), alSym("i64"), []any{alSym("+"), alSym("blk"), 2097152}},
											[]any{alSym("hout"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
											[]any{
												alSym("tid"),
												alSym("i64"),
												[]any{
													alSym("call"),
													"rt_pal_thread_spawn_tc_lib",
													[]any{alSym("sym-addr"), "rt_pool_worker_entry"},
													0,
													alSym("tc"),
													alSym("hout"),
													0,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym(">="), alSym("tid"), 0},
												[]any{
													alSym("!="),
													[]any{
														alSym("load-acq"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
														0,
													},
													0,
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("ep"),
														alSym("ptr"),
														[]any{
															alSym("i64->ptr"),
															[]any{
																alSym("+"),
																[]any{alSym("sym-addr"), "rt_lib_pool_thr"},
																[]any{alSym("shl"), alSym("i"), 4},
															},
														},
													},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													alSym("ep"),
													0,
													[]any{
														alSym("or"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hout")}, 0},
														[]any{alSym("shl"), 1, 63},
													},
												},
												[]any{alSym("store"), alSym("i64"), alSym("ep"), 8, alSym("tc")},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("tid"), 0},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("k"), alSym("i64"), alSym("i")}},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("k"), alSym("nw")},
													[]any{
														alSym("let*"),
														[]any{
															[]any{
																alSym("dp2"),
																alSym("ptr"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("k"), 40}}},
															},
															[]any{alSym("kb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp2"), 0}},
															[]any{alSym("kn"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp2"), 8}},
															[]any{alSym("kw"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp2"), 16}},
															[]any{alSym("ko"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp2"), 24}},
															[]any{alSym("ke"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp2"), 32}},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{alSym("!="), alSym("ko"), 0},
																[]any{alSym("u>"), alSym("ke"), alSym("ko")},
															},
															[]any{
																alSym("sys-void"),
																alSym("munmap"),
																alSym("ko"),
																[]any{alSym("-"), alSym("ke"), alSym("ko")},
															},
														},
														[]any{alSym("sys-void"), alSym("munmap"), alSym("kn"), alSym("kw")},
														[]any{alSym("sys-void"), alSym("munmap"), alSym("kb"), 2228224},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
												},
												[]any{alSym("call-void"), "rt_w2p_pool_init_abort", alSym("i"), alSym("plk")},
											},
										},
									},
								},
								[]any{
									alSym("android"),
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("dp"),
												alSym("ptr"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("i"), 40}}},
											},
											[]any{alSym("blk"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 0}},
											[]any{alSym("tc"), alSym("i64"), []any{alSym("+"), alSym("blk"), 2097152}},
											[]any{alSym("hout"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
											[]any{
												alSym("tid"),
												alSym("i64"),
												[]any{
													alSym("call"),
													"rt_pal_thread_spawn_tc",
													[]any{alSym("sym-addr"), "rt_pool_worker_entry"},
													0,
													alSym("tc"),
													alSym("hout"),
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">="), alSym("tid"), 0},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("ep"),
														alSym("ptr"),
														[]any{
															alSym("i64->ptr"),
															[]any{
																alSym("+"),
																[]any{alSym("sym-addr"), "rt_lib_pool_thr"},
																[]any{alSym("shl"), alSym("i"), 4},
															},
														},
													},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													alSym("ep"),
													0,
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hout")}, 0},
												},
												[]any{alSym("store"), alSym("i64"), alSym("ep"), 8, alSym("tc")},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("tid"), 0},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("k"), alSym("i64"), alSym("i")}},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("k"), alSym("nw")},
													[]any{
														alSym("let*"),
														[]any{
															[]any{
																alSym("dp2"),
																alSym("ptr"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("k"), 40}}},
															},
															[]any{alSym("kb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp2"), 0}},
															[]any{alSym("kn"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp2"), 8}},
															[]any{alSym("kw"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp2"), 16}},
															[]any{alSym("ko"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp2"), 24}},
															[]any{alSym("ke"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp2"), 32}},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{alSym("!="), alSym("ko"), 0},
																[]any{alSym("u>"), alSym("ke"), alSym("ko")},
															},
															[]any{
																alSym("sys-void"),
																alSym("munmap"),
																alSym("ko"),
																[]any{alSym("-"), alSym("ke"), alSym("ko")},
															},
														},
														[]any{alSym("sys-void"), alSym("munmap"), alSym("kn"), alSym("kw")},
														[]any{alSym("sys-void"), alSym("munmap"), alSym("kb"), 2228224},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
												},
												[]any{
													alSym("store-rel"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
													0,
													alSym("i"),
												},
												[]any{
													alSym("store-rel"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
													0,
													[]any{alSym("or"), 1, []any{alSym("shl"), alSym("i"), 8}},
												},
												[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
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
												alSym("dp"),
												alSym("ptr"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("i"), 40}}},
											},
											[]any{alSym("blk"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp"), 0}},
											[]any{alSym("tc"), alSym("i64"), []any{alSym("+"), alSym("blk"), 2097152}},
											[]any{
												alSym("tid"),
												alSym("i64"),
												[]any{
													alSym("call"),
													"rt_pal_spawn_thread",
													[]any{alSym("sym-addr"), "rt_pool_worker_entry"},
													0,
													alSym("blk"),
													2097152,
													alSym("tc"),
													0,
												},
											},
										},
										[]any{
											alSym("impl"),
											[]any{alSym("static"), []any{alSym("progn")}},
											[]any{
												alSym("linux"),
												[]any{
													alSym("if"),
													[]any{alSym("u<="), alSym("tid"), -4096},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("ep"),
																alSym("ptr"),
																[]any{
																	alSym("i64->ptr"),
																	[]any{
																		alSym("+"),
																		[]any{alSym("sym-addr"), "rt_lib_pool_thr"},
																		[]any{alSym("shl"), alSym("i"), 4},
																	},
																},
															},
														},
														[]any{alSym("store"), alSym("i64"), alSym("ep"), 0, alSym("tid")},
														[]any{alSym("store"), alSym("i64"), alSym("ep"), 8, alSym("tc")},
													},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("u>"), alSym("tid"), -4096},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("k"), alSym("i64"), alSym("i")}},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("k"), alSym("nw")},
													[]any{
														alSym("let*"),
														[]any{
															[]any{
																alSym("dp2"),
																alSym("ptr"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("k"), 40}}},
															},
															[]any{alSym("kb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp2"), 0}},
															[]any{alSym("kn"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp2"), 8}},
															[]any{alSym("kw"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp2"), 16}},
															[]any{alSym("ko"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp2"), 24}},
															[]any{alSym("ke"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("dp2"), 32}},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{alSym("!="), alSym("ko"), 0},
																[]any{alSym("u>"), alSym("ke"), alSym("ko")},
															},
															[]any{
																alSym("sys-void"),
																alSym("munmap"),
																alSym("ko"),
																[]any{alSym("-"), alSym("ke"), alSym("ko")},
															},
														},
														[]any{alSym("sys-void"), alSym("munmap"), alSym("kn"), alSym("kw")},
														[]any{alSym("sys-void"), alSym("munmap"), alSym("kb"), 2228224},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
												},
												[]any{alSym("call-void"), "rt_w2p_pool_init_abort", alSym("i"), alSym("plk")},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
							0,
							[]any{
								alSym("or"),
								1,
								[]any{
									alSym("shl"),
									[]any{alSym("if"), []any{alSym("=="), alSym("mfl0"), 16418}, alSym("cap"), alSym("nw")},
									8,
								},
							},
						},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_run_l0",
			[]any{[]any{alSym("job"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("save_buf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 2560}}},
					[]any{
						alSym("jn"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 8},
					},
				},
				[]any{alSym("call-void"), "rt_w2p_pool_enter_steal", alSym("save_buf"), 0},
				[]any{
					alSym("store-rel"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_done"}},
					0,
					0,
				},
				[]any{
					alSym("store-rel"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_job"}},
					0,
					alSym("job"),
				},
				[]any{
					alSym("xadd"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_gen"}},
					0,
					1,
				},
				[]any{
					alSym("xadd"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_wake_seq"}},
					0,
					1,
				},
				[]any{
					alSym("sys-void"),
					alSym("futex"),
					[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
					129,
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
						0,
					},
					0,
					0,
					0,
				},
				[]any{alSym("call-void"), "rt_w2p_pool_grow", []any{alSym("-"), alSym("jn"), 1}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("idx"),
								alSym("i64"),
								[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 16, 1},
							},
						},
						[]any{alSym("if"), []any{alSym("u>="), alSym("idx"), alSym("jn")}, []any{alSym("break")}},
						[]any{alSym("call-void"), "rt_pool_exec_task", alSym("job"), alSym("idx")},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("nw"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
								0,
							},
						},
						[]any{
							alSym("done_p"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_done"}},
						},
						[]any{alSym("sp"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("sp"), 1024},
						[]any{
							alSym("if"),
							[]any{alSym("u>="), []any{alSym("load-acq"), alSym("i64"), alSym("done_p"), 0}, alSym("nw")},
							[]any{alSym("break")},
						},
						[]any{alSym("spin-hint")},
						[]any{alSym("set!"), alSym("sp"), []any{alSym("+"), alSym("sp"), 1}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("d"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("done_p"), 0}}},
							[]any{alSym("if"), []any{alSym("u>="), alSym("d"), alSym("nw")}, []any{alSym("break")}},
							[]any{
								alSym("sys-void"),
								alSym("futex"),
								[]any{alSym("sym-addr"), "rt_pool_l0_done"},
								128,
								alSym("d"),
								0,
								0,
								0,
							},
						},
					},
				},
				[]any{
					alSym("store-rel"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_job"}},
					0,
					0,
				},
				[]any{alSym("call-void"), "rt_w2p_pool_exit_steal", alSym("save_buf")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_pmap",
			[]any{[]any{alSym("fn"), alSym("val")}, []any{alSym("xs"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_sb_cap_err"},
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
				[]any{alSym("=="), []any{alSym("val->i64"), alSym("xs")}, 7},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur"), alSym("val"), alSym("xs")}, []any{alSym("cnt"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
							16,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("cnt"), 1},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("el"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("xs")}, 1}},
									8,
								},
							},
							[]any{alSym("av"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 1}},
						},
						[]any{
							alSym("call-void"),
							"rt_rem_slot",
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av")}, 5}, 16},
							[]any{alSym("val->i64"), alSym("el")},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("r"),
									alSym("val"),
									[]any{alSym("call"), "rt_call_clo_task_vec", alSym("fn"), alSym("av")},
								},
							},
							[]any{alSym("ret"), []any{alSym("call"), "rt_b_cons", alSym("r"), []any{nil}}},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("use_pool"), alSym("i64"), 0},
						[]any{alSym("l0lk"), alSym("i64"), []any{alSym("sym-addr"), "rt_pool_l0_lock"}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 2},
							[]any{alSym("=="), []any{alSym("call"), "rt_w2p_in_jit_call_p"}, 0},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
							[]any{alSym("call-void"), "rt_pool_ensure_init"},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
								[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("l0lk")}, 0, 0, 1},
								[]any{
									alSym("if"),
									alSym("ok"),
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 4},
										[]any{alSym("set!"), alSym("use_pool"), 1},
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("use_pool"), 0},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("job"),
									alSym("i64"),
									[]any{alSym("call"), "rt_w2p_pool_prep_job", 0, alSym("cnt"), alSym("l0lk")},
								},
								[]any{
									alSym("in_a"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32},
								},
								[]any{alSym("c2"), alSym("val"), alSym("xs")},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("job")}, 56, alSym("fn")},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("cnt")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("hd"),
											alSym("val"),
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
												8,
											},
										},
										[]any{
											alSym("tl"),
											alSym("val"),
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
												16,
											},
										},
									},
									[]any{
										alSym("storex"),
										alSym("val"),
										[]any{alSym("i64->ptr"), alSym("in_a")},
										alSym("i"),
										8,
										0,
										alSym("hd"),
									},
									[]any{alSym("set!"), alSym("c2"), alSym("tl")},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
							[]any{alSym("call-void"), "rt_w2p_pool_run_l0", alSym("job")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("out_a"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
									},
									[]any{
										alSym("mbytes"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48},
									},
									[]any{alSym("local_out"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 1008}}},
									[]any{alSym("res_arr"), alSym("i64"), alSym("out_a")},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("mbytes"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("memcpy"),
											[]any{alSym("i64->ptr"), alSym("local_out")},
											[]any{alSym("i64->ptr"), alSym("out_a")},
											[]any{alSym("shl"), alSym("cnt"), 3},
										},
										[]any{alSym("set!"), alSym("res_arr"), alSym("local_out")},
									},
								},
								[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("l0lk")},
								[]any{
									alSym("call-void"),
									"rt_w2p_pool_check_traps",
									alSym("res_arr"),
									alSym("cnt"),
									[]any{alSym("if"), []any{alSym("!="), alSym("mbytes"), 0}, 1, 0},
									alSym("job"),
									0,
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("tc0"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69656}},
										0,
										[]any{alSym("if"), []any{alSym("!="), alSym("mbytes"), 0}, alSym("job"), 0},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69664}},
										0,
										alSym("mbytes"),
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69672}},
										0,
										alSym("res_arr"),
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69680}},
										0,
										alSym("cnt"),
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69688}},
										0,
										0,
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("acc"), alSym("val"), []any{nil}},
										[]any{alSym("k"), alSym("i64"), []any{alSym("-"), alSym("cnt"), 1}},
									},
									[]any{
										alSym("while"),
										[]any{alSym(">="), alSym("k"), 0},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("enc"),
													alSym("i64"),
													[]any{
														alSym("loadx"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("res_arr")},
														alSym("k"),
														8,
														0,
													},
												},
												[]any{alSym("dv"), alSym("val"), []any{alSym("call"), "rt_w2p_pool_dec_out", alSym("enc"), 0}},
											},
											[]any{
												alSym("storex"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("res_arr")},
												alSym("k"),
												8,
												0,
												0,
											},
											[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_b_cons", alSym("dv"), alSym("acc")}},
										},
										[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("mbytes"), 0},
										[]any{alSym("sys-void"), alSym("munmap"), alSym("job"), alSym("mbytes")},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("tc1"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69656}},
											0,
											0,
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69664}},
											0,
											0,
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69672}},
											0,
											0,
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69680}},
											0,
											0,
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69688}},
											0,
											0,
										},
									},
									[]any{alSym("ret"), alSym("acc")},
								},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("racc"), alSym("val"), []any{nil}},
							[]any{alSym("c3"), alSym("val"), alSym("xs")},
							[]any{alSym("av"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 1}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("c3")}, 7}, 1},
							[]any{alSym("call-void"), "rt_w1s_sb_tick"},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("hd"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c3")}, 1}},
											8,
										},
									},
									[]any{
										alSym("tl"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c3")}, 1}},
											16,
										},
									},
								},
								[]any{alSym("set!"), alSym("c3"), alSym("tl")},
								[]any{
									alSym("call-void"),
									"rt_rem_slot",
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av")}, 5}, 16},
									[]any{alSym("val->i64"), alSym("hd")},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rv"),
											alSym("val"),
											[]any{alSym("call"), "rt_call_clo_task_vec", alSym("fn"), alSym("av")},
										},
									},
									[]any{
										alSym("set!"),
										alSym("racc"),
										[]any{alSym("call"), "rt_b_cons", alSym("rv"), alSym("racc")},
									},
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("call"), "rt_b_reverse", alSym("racc")}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_pmap_vec",
			[]any{[]any{alSym("fn"), alSym("val")}, []any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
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
				alSym("let"),
				[]any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
									0,
								},
								248,
							},
							104,
						},
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("n"), 0},
						[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 0}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("use_pool"), alSym("i64"), 0},
							[]any{alSym("l0lk"), alSym("i64"), []any{alSym("sym-addr"), "rt_pool_l0_lock"}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 2},
								[]any{alSym(">="), alSym("n"), 4},
								[]any{alSym("=="), []any{alSym("call"), "rt_w2p_in_jit_call_p"}, 0},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
								[]any{alSym("call-void"), "rt_pool_ensure_init"},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
									[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("l0lk")}, 0, 0, 1},
									[]any{
										alSym("if"),
										alSym("ok"),
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 4},
											[]any{alSym("set!"), alSym("use_pool"), 1},
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("use_pool"), 0},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("n"), 126},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("job"),
											alSym("i64"),
											[]any{alSym("call"), "rt_w2p_pool_prep_job", 0, alSym("n"), alSym("l0lk")},
										},
										[]any{
											alSym("in_a"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32},
										},
										[]any{alSym("i"), alSym("i64"), 0},
									},
									[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("job")}, 56, alSym("fn")},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("i"), alSym("n")},
										[]any{
											alSym("storex"),
											alSym("val"),
											[]any{alSym("i64->ptr"), alSym("in_a")},
											alSym("i"),
											8,
											0,
											[]any{
												alSym("loadx"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
												alSym("i"),
												8,
												16,
											},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
									[]any{alSym("call-void"), "rt_w2p_pool_run_l0", alSym("job")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("out_a"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
											},
											[]any{alSym("local_out"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 1008}}},
										},
										[]any{
											alSym("memcpy"),
											[]any{alSym("i64->ptr"), alSym("local_out")},
											[]any{alSym("i64->ptr"), alSym("out_a")},
											[]any{alSym("shl"), alSym("n"), 3},
										},
										[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("l0lk")},
										[]any{alSym("call-void"), "rt_w2p_pool_check_traps", alSym("local_out"), alSym("n"), 0, 0, 0},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("tc0"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69656}},
												0,
												0,
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69664}},
												0,
												0,
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69672}},
												0,
												alSym("local_out"),
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69680}},
												0,
												alSym("n"),
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69688}},
												0,
												0,
											},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
												[]any{alSym("k"), alSym("i64"), 0},
											},
											[]any{
												alSym("while"),
												[]any{alSym("<"), alSym("k"), alSym("n")},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("dv"),
															alSym("val"),
															[]any{
																alSym("call"),
																"rt_w2p_pool_dec_out",
																[]any{
																	alSym("loadx"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), alSym("local_out")},
																	alSym("k"),
																	8,
																	0,
																},
																0,
															},
														},
													},
													[]any{
														alSym("storex"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("local_out")},
														alSym("k"),
														8,
														0,
														0,
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69688}},
														0,
														[]any{alSym("+"), alSym("k"), 1},
													},
													[]any{
														alSym("call-void"),
														"rt_rem_slot",
														[]any{
															alSym("+"),
															[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
															[]any{alSym("+"), 16, []any{alSym("*"), alSym("k"), 8}},
														},
														[]any{alSym("val->i64"), alSym("dv")},
													},
												},
												[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("tc1"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69672}},
													0,
													0,
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69680}},
													0,
													0,
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69688}},
													0,
													0,
												},
											},
											[]any{alSym("ret"), alSym("out")},
										},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("nw"), alSym("i64"), []any{alSym("call"), "rt_w2p_pool_chunk_workers"}},
										[]any{alSym("nchunks"), alSym("i64"), []any{alSym("shl"), []any{alSym("+"), alSym("nw"), 1}, 1}},
										[]any{
											alSym("job"),
											alSym("i64"),
											[]any{alSym("call"), "rt_w2p_pool_prep_job", 3, alSym("nchunks"), alSym("l0lk")},
										},
										[]any{
											alSym("in_a"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32},
										},
										[]any{alSym("c"), alSym("i64"), 0},
										[]any{alSym("prev"), alSym("i64"), 0},
									},
									[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("job")}, 56, alSym("fn")},
									[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("job")}, 24, alSym("v")},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("c"), alSym("nchunks")},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("hi"),
													alSym("i64"),
													[]any{
														alSym("udiv"),
														[]any{alSym("*"), []any{alSym("+"), alSym("c"), 1}, alSym("n")},
														alSym("nchunks"),
													},
												},
											},
											[]any{
												alSym("storex"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("in_a")},
												alSym("c"),
												8,
												0,
												[]any{alSym("or"), []any{alSym("shl"), alSym("prev"), 32}, alSym("hi")},
											},
											[]any{alSym("set!"), alSym("prev"), alSym("hi")},
										},
										[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
									},
									[]any{alSym("call-void"), "rt_w2p_pool_run_l0", alSym("job")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("out_a"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
											},
											[]any{alSym("local_out"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 256}}},
										},
										[]any{
											alSym("memcpy"),
											[]any{alSym("i64->ptr"), alSym("local_out")},
											[]any{alSym("i64->ptr"), alSym("out_a")},
											[]any{alSym("shl"), alSym("nchunks"), 3},
										},
										[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("l0lk")},
										[]any{
											alSym("call-void"),
											"rt_w2p_pool_check_traps",
											alSym("local_out"),
											alSym("nchunks"),
											0,
											0,
											0,
										},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("tc0"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69656}},
												0,
												0,
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69664}},
												0,
												0,
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69672}},
												0,
												alSym("local_out"),
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69680}},
												0,
												alSym("nchunks"),
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69688}},
												0,
												0,
											},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
												[]any{alSym("wp"), alSym("i64"), 0},
												[]any{alSym("ci"), alSym("i64"), 0},
											},
											[]any{
												alSym("while"),
												[]any{alSym("<"), alSym("ci"), alSym("nchunks")},
												[]any{
													alSym("let*"),
													[]any{
														[]any{
															alSym("subv"),
															alSym("val"),
															[]any{
																alSym("call"),
																"rt_w2p_pool_dec_out",
																[]any{
																	alSym("loadx"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), alSym("local_out")},
																	alSym("ci"),
																	8,
																	0,
																},
																0,
															},
														},
														[]any{
															alSym("sn"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("subv")}, 5}},
																8,
															},
														},
														[]any{alSym("si"), alSym("i64"), 0},
													},
													[]any{
														alSym("storex"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("local_out")},
														alSym("ci"),
														8,
														0,
														0,
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69688}},
														0,
														[]any{alSym("+"), alSym("ci"), 1},
													},
													[]any{
														alSym("while"),
														[]any{alSym("<"), alSym("si"), alSym("sn")},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("el"),
																	alSym("val"),
																	[]any{
																		alSym("loadx"),
																		alSym("val"),
																		[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("subv")}, 5}},
																		alSym("si"),
																		8,
																		16,
																	},
																},
															},
															[]any{
																alSym("call-void"),
																"rt_rem_slot",
																[]any{
																	alSym("+"),
																	[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
																	[]any{alSym("+"), 16, []any{alSym("*"), alSym("wp"), 8}},
																},
																[]any{alSym("val->i64"), alSym("el")},
															},
														},
														[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 1}},
														[]any{alSym("set!"), alSym("si"), []any{alSym("+"), alSym("si"), 1}},
													},
												},
												[]any{alSym("set!"), alSym("ci"), []any{alSym("+"), alSym("ci"), 1}},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("tc1"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69672}},
													0,
													0,
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69680}},
													0,
													0,
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69688}},
													0,
													0,
												},
											},
											[]any{alSym("ret"), alSym("out")},
										},
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
								[]any{alSym("i"), alSym("i64"), 0},
								[]any{alSym("av"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 1}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("n")},
								[]any{alSym("call-void"), "rt_w1s_sb_tick"},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("el"),
											alSym("val"),
											[]any{
												alSym("loadx"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
												alSym("i"),
												8,
												16,
											},
										},
									},
									[]any{
										alSym("call-void"),
										"rt_rem_slot",
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av")}, 5}, 16},
										[]any{alSym("val->i64"), alSym("el")},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("rv"),
												alSym("val"),
												[]any{alSym("call"), "rt_call_clo_task_vec", alSym("fn"), alSym("av")},
											},
										},
										[]any{
											alSym("call-void"),
											"rt_rem_slot",
											[]any{
												alSym("+"),
												[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
												[]any{alSym("+"), 16, []any{alSym("*"), alSym("i"), 8}},
											},
											[]any{alSym("val->i64"), alSym("rv")},
										},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{alSym("ret"), alSym("out")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_pfold",
			[]any{
				[]any{alSym("map_fn"), alSym("val")},
				[]any{alSym("combine"), alSym("val")},
				[]any{alSym("init"), alSym("val")},
				[]any{alSym("xs"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("map_fn")}, 7}, 4},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("combine")}, 7}, 4},
				},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_notfn"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("val->i64"), alSym("xs")}, 7},
				[]any{alSym("ret"), alSym("init")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("is_list"), alSym("i64"), 0},
					[]any{alSym("n"), alSym("i64"), 0},
					[]any{alSym("wx"), alSym("i64"), []any{alSym("val->i64"), alSym("xs")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("and"), alSym("wx"), 7}, 1},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("cur"), alSym("val"), alSym("xs")}},
						[]any{alSym("set!"), alSym("is_list"), 1},
						[]any{
							alSym("while"),
							[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
							},
							[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
							[]any{
								alSym("set!"),
								alSym("cur"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
									16,
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), alSym("wx"), 7}, 5},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("sub"),
									alSym("i64"),
									[]any{
										alSym("and"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wx"), 5}},
											0,
										},
										248,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("sub"), 104},
									[]any{alSym("=="), alSym("sub"), 136},
									[]any{alSym("=="), alSym("sub"), 56},
									[]any{alSym("=="), alSym("sub"), 88},
									[]any{alSym("=="), alSym("sub"), 184},
									[]any{alSym("=="), alSym("sub"), 248},
								},
								[]any{
									alSym("set!"),
									alSym("n"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wx"), 5}},
										8,
									},
								},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret"), []any{nil}}},
							},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret"), []any{nil}}},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("n"), 0}, []any{alSym("ret"), alSym("init")}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("k0"), alSym("i64"), []any{alSym("shr"), alSym("n"), 5}},
						[]any{
							alSym("nchunks"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("k0"), 1},
								1,
								[]any{alSym("if"), []any{alSym(">"), alSym("k0"), 4096}, 4096, alSym("k0")},
							},
						},
						[]any{alSym("use_pool"), alSym("i64"), 0},
						[]any{alSym("l0lk"), alSym("i64"), []any{alSym("sym-addr"), "rt_pool_l0_lock"}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 2},
							[]any{alSym(">="), alSym("nchunks"), 2},
							[]any{alSym("=="), []any{alSym("call"), "rt_w2p_in_jit_call_p"}, 0},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
							[]any{alSym("call-void"), "rt_pool_ensure_init"},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
								[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("l0lk")}, 0, 0, 1},
								[]any{
									alSym("if"),
									alSym("ok"),
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 4},
										[]any{alSym("set!"), alSym("use_pool"), 1},
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("use_pool"), 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("coll"), alSym("val"), alSym("xs")}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("is_list"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("v"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
										[]any{alSym("c2"), alSym("val"), alSym("xs")},
										[]any{alSym("i"), alSym("i64"), 0},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("i"), alSym("n")},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("hd"),
													alSym("val"),
													[]any{
														alSym("load"),
														alSym("val"),
														[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
														8,
													},
												},
												[]any{
													alSym("tl"),
													alSym("val"),
													[]any{
														alSym("load"),
														alSym("val"),
														[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
														16,
													},
												},
											},
											[]any{
												alSym("storex"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
												alSym("i"),
												8,
												16,
												alSym("hd"),
											},
											[]any{alSym("set!"), alSym("c2"), alSym("tl")},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
									[]any{alSym("set!"), alSym("coll"), alSym("v")},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("ctx"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 24}}},
									[]any{
										alSym("job"),
										alSym("i64"),
										[]any{alSym("call"), "rt_w2p_pool_prep_job", 4, alSym("nchunks"), alSym("l0lk")},
									},
									[]any{
										alSym("in_a"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32},
									},
									[]any{alSym("c"), alSym("i64"), 0},
									[]any{alSym("prev"), alSym("i64"), 0},
								},
								[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("ctx")}, 0, alSym("coll")},
								[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("ctx")}, 8, alSym("combine")},
								[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("ctx")}, 16, alSym("init")},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 24, alSym("ctx")},
								[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("job")}, 56, alSym("map_fn")},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("c"), alSym("nchunks")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("hi"),
												alSym("i64"),
												[]any{
													alSym("udiv"),
													[]any{alSym("*"), []any{alSym("+"), alSym("c"), 1}, alSym("n")},
													alSym("nchunks"),
												},
											},
										},
										[]any{
											alSym("storex"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("in_a")},
											alSym("c"),
											8,
											0,
											[]any{alSym("or"), []any{alSym("shl"), alSym("prev"), 32}, alSym("hi")},
										},
										[]any{alSym("set!"), alSym("prev"), alSym("hi")},
									},
									[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
								},
								[]any{alSym("call-void"), "rt_w2p_pool_run_l0", alSym("job")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("out_a"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
										},
										[]any{
											alSym("mbytes"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48},
										},
										[]any{alSym("local_out"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 1008}}},
										[]any{alSym("res_arr"), alSym("i64"), alSym("out_a")},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("mbytes"), 0},
										[]any{
											alSym("progn"),
											[]any{
												alSym("memcpy"),
												[]any{alSym("i64->ptr"), alSym("local_out")},
												[]any{alSym("i64->ptr"), alSym("out_a")},
												[]any{alSym("shl"), alSym("nchunks"), 3},
											},
											[]any{alSym("set!"), alSym("res_arr"), alSym("local_out")},
										},
									},
									[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("l0lk")},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("tc0"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69656}},
											0,
											[]any{alSym("if"), []any{alSym("!="), alSym("mbytes"), 0}, alSym("job"), 0},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69664}},
											0,
											alSym("mbytes"),
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69672}},
											0,
											alSym("res_arr"),
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69680}},
											0,
											alSym("nchunks"),
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69688}},
											0,
											0,
										},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("cvec"),
												alSym("val"),
												[]any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("nchunks")},
											},
											[]any{alSym("ci"), alSym("i64"), 0},
											[]any{alSym("errj"), alSym("i64"), -1},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("ci"), alSym("nchunks")},
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{
														alSym("and"),
														[]any{
															alSym("load-acq"),
															alSym("i64"),
															[]any{
																alSym("i64->ptr"),
																[]any{alSym("+"), alSym("res_arr"), []any{alSym("shl"), alSym("ci"), 3}},
															},
															0,
														},
														7,
													},
													3,
												},
												[]any{alSym("progn"), []any{alSym("set!"), alSym("errj"), alSym("ci")}, []any{alSym("break")}},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("dv"),
														alSym("val"),
														[]any{
															alSym("call"),
															"rt_w2p_pool_dec_out",
															[]any{
																alSym("loadx"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), alSym("res_arr")},
																alSym("ci"),
																8,
																0,
															},
															0,
														},
													},
												},
												[]any{
													alSym("storex"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("res_arr")},
													alSym("ci"),
													8,
													0,
													0,
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69688}},
													0,
													[]any{alSym("+"), alSym("ci"), 1},
												},
												[]any{
													alSym("call-void"),
													"rt_rem_slot",
													[]any{
														alSym("+"),
														[]any{alSym("-"), []any{alSym("val->i64"), alSym("cvec")}, 5},
														[]any{alSym("+"), 16, []any{alSym("*"), alSym("ci"), 8}},
													},
													[]any{alSym("val->i64"), alSym("dv")},
												},
											},
											[]any{alSym("set!"), alSym("ci"), []any{alSym("+"), alSym("ci"), 1}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("errj"), 0},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("mbytes"), 0},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("job"), alSym("mbytes")},
												},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("tc1"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69656}},
														0,
														0,
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69664}},
														0,
														0,
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69672}},
														0,
														0,
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69680}},
														0,
														0,
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69688}},
														0,
														0,
													},
												},
											},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("acc"),
													alSym("val"),
													[]any{
														alSym("load"),
														alSym("val"),
														[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cvec")}, 5}},
														16,
													},
												},
												[]any{alSym("av2"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 2}},
												[]any{alSym("k"), alSym("i64"), 1},
												[]any{
													alSym("kend"),
													alSym("i64"),
													[]any{alSym("if"), []any{alSym("<"), alSym("errj"), 0}, alSym("nchunks"), alSym("errj")},
												},
											},
											[]any{
												alSym("while"),
												[]any{alSym("<"), alSym("k"), alSym("kend")},
												[]any{
													alSym("call-void"),
													"rt_rem_slot",
													[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av2")}, 5}, 16},
													[]any{alSym("val->i64"), alSym("acc")},
												},
												[]any{
													alSym("call-void"),
													"rt_rem_slot",
													[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av2")}, 5}, 24},
													[]any{
														alSym("val->i64"),
														[]any{
															alSym("loadx"),
															alSym("val"),
															[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cvec")}, 5}},
															alSym("k"),
															8,
															16,
														},
													},
												},
												[]any{
													alSym("set!"),
													alSym("acc"),
													[]any{alSym("call"), "rt_call_clo_task_vec", alSym("combine"), alSym("av2")},
												},
												[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
											},
											[]any{
												alSym("if"),
												[]any{alSym(">="), alSym("errj"), 0},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("tc2"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc2"), 69656}},
														0,
														0,
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc2"), 69664}},
														0,
														0,
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc2"), 69672}},
														0,
														0,
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc2"), 69680}},
														0,
														0,
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc2"), 69688}},
														0,
														0,
													},
													[]any{
														alSym("call-void"),
														"rt_w2p_pool_check_traps",
														alSym("res_arr"),
														alSym("nchunks"),
														[]any{alSym("if"), []any{alSym("!="), alSym("mbytes"), 0}, 1, 0},
														alSym("job"),
														0,
													},
												},
											},
											[]any{alSym("ret"), alSym("acc")},
										},
									},
								},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("c"), alSym("i64"), 0},
							[]any{alSym("idx"), alSym("i64"), 0},
							[]any{alSym("cur"), alSym("val"), alSym("xs")},
							[]any{alSym("total"), alSym("val"), alSym("init")},
							[]any{alSym("av1"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 1}},
							[]any{alSym("av2"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 2}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("c"), alSym("nchunks")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("hi"),
										alSym("i64"),
										[]any{
											alSym("udiv"),
											[]any{alSym("*"), []any{alSym("+"), alSym("c"), 1}, alSym("n")},
											alSym("nchunks"),
										},
									},
									[]any{alSym("cacc"), alSym("val"), alSym("init")},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("idx"), alSym("hi")},
									[]any{alSym("call-void"), "rt_w1s_sb_tick"},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("el"), alSym("val"), []any{nil}}},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("is_list"), 0},
											[]any{
												alSym("progn"),
												[]any{
													alSym("set!"),
													alSym("el"),
													[]any{
														alSym("load"),
														alSym("val"),
														[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
														8,
													},
												},
												[]any{
													alSym("set!"),
													alSym("cur"),
													[]any{
														alSym("load"),
														alSym("val"),
														[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
														16,
													},
												},
											},
											[]any{
												alSym("set!"),
												alSym("el"),
												[]any{alSym("call"), "rt_w2p_coll_elem", alSym("xs"), alSym("idx")},
											},
										},
										[]any{
											alSym("call-void"),
											"rt_rem_slot",
											[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av1")}, 5}, 16},
											[]any{alSym("val->i64"), alSym("el")},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("mv"),
													alSym("val"),
													[]any{alSym("call"), "rt_call_clo_task_vec", alSym("map_fn"), alSym("av1")},
												},
											},
											[]any{
												alSym("call-void"),
												"rt_rem_slot",
												[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av2")}, 5}, 16},
												[]any{alSym("val->i64"), alSym("cacc")},
											},
											[]any{
												alSym("call-void"),
												"rt_rem_slot",
												[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av2")}, 5}, 24},
												[]any{alSym("val->i64"), alSym("mv")},
											},
											[]any{
												alSym("set!"),
												alSym("cacc"),
												[]any{alSym("call"), "rt_call_clo_task_vec", alSym("combine"), alSym("av2")},
											},
										},
									},
									[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("c"), 0},
									[]any{alSym("set!"), alSym("total"), alSym("cacc")},
									[]any{
										alSym("progn"),
										[]any{
											alSym("call-void"),
											"rt_rem_slot",
											[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av2")}, 5}, 16},
											[]any{alSym("val->i64"), alSym("total")},
										},
										[]any{
											alSym("call-void"),
											"rt_rem_slot",
											[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av2")}, 5}, 24},
											[]any{alSym("val->i64"), alSym("cacc")},
										},
										[]any{
											alSym("set!"),
											alSym("total"),
											[]any{alSym("call"), "rt_call_clo_task_vec", alSym("combine"), alSym("av2")},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
						},
						[]any{alSym("ret"), alSym("total")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_par_run",
			[]any{[]any{alSym("thunks"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wt"), alSym("i64"), []any{alSym("val->i64"), alSym("thunks")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wt"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wt"), 5}},
									0,
								},
								248,
							},
							104,
						},
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wt"), 5}},
								8,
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
									alSym("th"),
									alSym("val"),
									[]any{
										alSym("loadx"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunks")}, 5}},
										alSym("i"),
										8,
										16,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("th")}, 7}, 4},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_err_notfn"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("n"), 0},
						[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 0}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym(">"), alSym("n"), 1},
							[]any{alSym("=="), []any{alSym("call"), "rt_w2p_in_jit_call_p"}, 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 2},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("l0lk"), alSym("i64"), []any{alSym("sym-addr"), "rt_pool_l0_lock"}}},
								[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
								[]any{alSym("call-void"), "rt_pool_ensure_init"},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
									[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("l0lk")}, 0, 0, 1},
									[]any{
										alSym("if"),
										alSym("ok"),
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 4},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("job"),
														alSym("i64"),
														[]any{alSym("call"), "rt_w2p_pool_prep_job", 1, alSym("n"), alSym("l0lk")},
													},
													[]any{
														alSym("in_a"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32},
													},
													[]any{alSym("k"), alSym("i64"), 0},
												},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("k"), alSym("n")},
													[]any{
														alSym("storex"),
														alSym("val"),
														[]any{alSym("i64->ptr"), alSym("in_a")},
														alSym("k"),
														8,
														0,
														[]any{
															alSym("loadx"),
															alSym("val"),
															[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunks")}, 5}},
															alSym("k"),
															8,
															16,
														},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
												},
												[]any{alSym("call-void"), "rt_w2p_pool_run_l0", alSym("job")},
												[]any{
													alSym("let*"),
													[]any{
														[]any{
															alSym("out_a"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
														},
														[]any{
															alSym("mbytes"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48},
														},
														[]any{alSym("local_out"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 1008}}},
														[]any{alSym("res_arr"), alSym("i64"), alSym("out_a")},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("mbytes"), 0},
														[]any{
															alSym("progn"),
															[]any{
																alSym("memcpy"),
																[]any{alSym("i64->ptr"), alSym("local_out")},
																[]any{alSym("i64->ptr"), alSym("out_a")},
																[]any{alSym("shl"), alSym("n"), 3},
															},
															[]any{alSym("set!"), alSym("res_arr"), alSym("local_out")},
														},
													},
													[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
													[]any{alSym("call-void"), "rt_spin_unlock", alSym("l0lk")},
													[]any{
														alSym("call-void"),
														"rt_w2p_pool_check_traps",
														alSym("res_arr"),
														alSym("n"),
														[]any{alSym("if"), []any{alSym("!="), alSym("mbytes"), 0}, 1, 0},
														alSym("job"),
														0,
													},
													[]any{
														alSym("let"),
														[]any{[]any{alSym("tc0"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69656}},
															0,
															[]any{alSym("if"), []any{alSym("!="), alSym("mbytes"), 0}, alSym("job"), 0},
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69664}},
															0,
															alSym("mbytes"),
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69672}},
															0,
															alSym("res_arr"),
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69680}},
															0,
															alSym("n"),
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69688}},
															0,
															0,
														},
													},
													[]any{
														alSym("let"),
														[]any{
															[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
															[]any{alSym("m"), alSym("i64"), 0},
														},
														[]any{
															alSym("while"),
															[]any{alSym("<"), alSym("m"), alSym("n")},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("dv"),
																		alSym("val"),
																		[]any{
																			alSym("call"),
																			"rt_w2p_pool_dec_out",
																			[]any{
																				alSym("loadx"),
																				alSym("i64"),
																				[]any{alSym("i64->ptr"), alSym("res_arr")},
																				alSym("m"),
																				8,
																				0,
																			},
																			0,
																		},
																	},
																},
																[]any{
																	alSym("storex"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), alSym("res_arr")},
																	alSym("m"),
																	8,
																	0,
																	0,
																},
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69688}},
																	0,
																	[]any{alSym("+"), alSym("m"), 1},
																},
																[]any{
																	alSym("call-void"),
																	"rt_rem_slot",
																	[]any{
																		alSym("+"),
																		[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
																		[]any{alSym("+"), 16, []any{alSym("*"), alSym("m"), 8}},
																	},
																	[]any{alSym("val->i64"), alSym("dv")},
																},
															},
															[]any{alSym("set!"), alSym("m"), []any{alSym("+"), alSym("m"), 1}},
														},
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("mbytes"), 0},
															[]any{alSym("sys-void"), alSym("munmap"), alSym("job"), alSym("mbytes")},
														},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("tc1"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69656}},
																0,
																0,
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69664}},
																0,
																0,
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69672}},
																0,
																0,
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69680}},
																0,
																0,
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69688}},
																0,
																0,
															},
														},
														[]any{alSym("ret"), alSym("out")},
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
									[]any{
										alSym("=="),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69632}},
											0,
										},
										0,
									},
									[]any{alSym("<="), alSym("n"), 16},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("l1lk"), alSym("i64"), []any{alSym("sym-addr"), "rt_pool_l1_lock"}}},
									[]any{
										alSym("let-mv"),
										[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
										[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("l1lk")}, 0, 0, 1},
										[]any{
											alSym("if"),
											alSym("ok"),
											[]any{
												alSym("progn"),
												[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 8},
												[]any{
													alSym("let*"),
													[]any{
														[]any{alSym("j1"), alSym("i64"), []any{alSym("sym-addr"), "rt_pool_l1_inline_job"}},
														[]any{alSym("j1p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("j1")}},
														[]any{alSym("in_a"), alSym("i64"), []any{alSym("+"), alSym("j1"), 64}},
														[]any{alSym("out_a"), alSym("i64"), []any{alSym("+"), alSym("j1"), 192}},
														[]any{alSym("save_buf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 2560}}},
														[]any{alSym("local_out"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
														[]any{alSym("k"), alSym("i64"), 0},
													},
													[]any{alSym("store"), alSym("i64"), alSym("j1p"), 0, 1},
													[]any{alSym("store"), alSym("i64"), alSym("j1p"), 8, alSym("n")},
													[]any{alSym("store"), alSym("i64"), alSym("j1p"), 16, 0},
													[]any{alSym("store"), alSym("i64"), alSym("j1p"), 24, 0},
													[]any{alSym("store"), alSym("i64"), alSym("j1p"), 32, alSym("in_a")},
													[]any{alSym("store"), alSym("i64"), alSym("j1p"), 40, alSym("out_a")},
													[]any{alSym("store"), alSym("i64"), alSym("j1p"), 48, 0},
													[]any{alSym("store"), alSym("val"), alSym("j1p"), 56, []any{nil}},
													[]any{
														alSym("memset"),
														[]any{alSym("i64->ptr"), alSym("out_a")},
														[]any{alSym("trunc"), alSym("i8"), 0},
														[]any{alSym("shl"), alSym("n"), 3},
													},
													[]any{
														alSym("while"),
														[]any{alSym("<"), alSym("k"), alSym("n")},
														[]any{
															alSym("storex"),
															alSym("val"),
															[]any{alSym("i64->ptr"), alSym("in_a")},
															alSym("k"),
															8,
															0,
															[]any{
																alSym("loadx"),
																alSym("val"),
																[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunks")}, 5}},
																alSym("k"),
																8,
																16,
															},
														},
														[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
													},
													[]any{alSym("call-void"), "rt_w2p_pool_enter_steal", alSym("save_buf"), 1},
													[]any{
														alSym("store-rel"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_done"}},
														0,
														0,
													},
													[]any{
														alSym("store-rel"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_job"}},
														0,
														alSym("j1"),
													},
													[]any{
														alSym("xadd"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_wake_seq"}},
														0,
														1,
													},
													[]any{
														alSym("sys-void"),
														alSym("futex"),
														[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
														129,
														[]any{
															alSym("load-acq"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
															0,
														},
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
																[]any{
																	alSym("idx"),
																	alSym("i64"),
																	[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("j1")}, 16, 1},
																},
															},
															[]any{alSym("if"), []any{alSym("u>="), alSym("idx"), alSym("n")}, []any{alSym("break")}},
															[]any{alSym("call-void"), "rt_pool_exec_task", alSym("j1"), alSym("idx")},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("p1"),
																		alSym("i64"),
																		[]any{
																			alSym("xadd"),
																			alSym("i64"),
																			[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_done"}},
																			0,
																			1,
																		},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("u>="), []any{alSym("+"), alSym("p1"), 1}, alSym("n")},
																	[]any{
																		alSym("sys-void"),
																		alSym("futex"),
																		[]any{alSym("sym-addr"), "rt_pool_l1_done"},
																		129,
																		2147483647,
																		0,
																		0,
																		0,
																	},
																},
															},
														},
													},
													[]any{
														alSym("while"),
														[]any{alSym("=="), 1, 1},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("d"),
																	alSym("i64"),
																	[]any{
																		alSym("load-acq"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_done"}},
																		0,
																	},
																},
															},
															[]any{alSym("if"), []any{alSym("u>="), alSym("d"), alSym("n")}, []any{alSym("break")}},
															[]any{
																alSym("sys-void"),
																alSym("futex"),
																[]any{alSym("sym-addr"), "rt_pool_l1_done"},
																128,
																alSym("d"),
																0,
																0,
																0,
															},
														},
													},
													[]any{
														alSym("xchg"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_job"}},
														0,
														0,
													},
													[]any{
														alSym("while"),
														[]any{alSym("=="), 1, 1},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("h"),
																	alSym("i64"),
																	[]any{
																		alSym("load-acq"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_helpers"}},
																		0,
																	},
																},
															},
															[]any{alSym("if"), []any{alSym("=="), alSym("h"), 0}, []any{alSym("break")}},
															[]any{
																alSym("sys-void"),
																alSym("futex"),
																[]any{alSym("sym-addr"), "rt_pool_l1_helpers"},
																128,
																alSym("h"),
																0,
																0,
																0,
															},
														},
													},
													[]any{alSym("call-void"), "rt_w2p_pool_exit_steal", alSym("save_buf")},
													[]any{
														alSym("memcpy"),
														[]any{alSym("i64->ptr"), alSym("local_out")},
														[]any{alSym("i64->ptr"), alSym("out_a")},
														[]any{alSym("shl"), alSym("n"), 3},
													},
													[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 8},
													[]any{alSym("call-void"), "rt_spin_unlock", alSym("l1lk")},
													[]any{alSym("call-void"), "rt_w2p_pool_check_traps", alSym("local_out"), alSym("n"), 0, 0, 0},
													[]any{
														alSym("let"),
														[]any{[]any{alSym("tc0"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69656}},
															0,
															0,
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69664}},
															0,
															0,
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69672}},
															0,
															alSym("local_out"),
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69680}},
															0,
															alSym("n"),
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69688}},
															0,
															0,
														},
													},
													[]any{
														alSym("let"),
														[]any{
															[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
															[]any{alSym("m"), alSym("i64"), 0},
														},
														[]any{
															alSym("while"),
															[]any{alSym("<"), alSym("m"), alSym("n")},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("dv"),
																		alSym("val"),
																		[]any{
																			alSym("call"),
																			"rt_w2p_pool_dec_out",
																			[]any{
																				alSym("loadx"),
																				alSym("i64"),
																				[]any{alSym("i64->ptr"), alSym("local_out")},
																				alSym("m"),
																				8,
																				0,
																			},
																			0,
																		},
																	},
																},
																[]any{
																	alSym("storex"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), alSym("local_out")},
																	alSym("m"),
																	8,
																	0,
																	0,
																},
																[]any{
																	alSym("store"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69688}},
																	0,
																	[]any{alSym("+"), alSym("m"), 1},
																},
																[]any{
																	alSym("call-void"),
																	"rt_rem_slot",
																	[]any{
																		alSym("+"),
																		[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
																		[]any{alSym("+"), 16, []any{alSym("*"), alSym("m"), 8}},
																	},
																	[]any{alSym("val->i64"), alSym("dv")},
																},
															},
															[]any{alSym("set!"), alSym("m"), []any{alSym("+"), alSym("m"), 1}},
														},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("tc1"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69672}},
																0,
																0,
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69680}},
																0,
																0,
															},
															[]any{
																alSym("store"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69688}},
																0,
																0,
															},
														},
														[]any{alSym("ret"), alSym("out")},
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
						alSym("let"),
						[]any{
							[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
							[]any{alSym("k"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("n")},
							[]any{alSym("call-void"), "rt_w1s_sb_tick"},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("th"),
										alSym("val"),
										[]any{
											alSym("loadx"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunks")}, 5}},
											alSym("k"),
											8,
											16,
										},
									},
									[]any{alSym("rv"), alSym("val"), []any{alSym("call"), "rt_call_clo_task", alSym("th"), 0, 0}},
								},
								[]any{
									alSym("call-void"),
									"rt_rem_slot",
									[]any{
										alSym("+"),
										[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
										[]any{alSym("+"), 16, []any{alSym("*"), alSym("k"), 8}},
									},
									[]any{alSym("val->i64"), alSym("rv")},
								},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_future",
			[]any{[]any{alSym("thunk"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("thunk")}, 7}, 4},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_notfn"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("!="), []any{alSym("call"), "rt_w2p_in_jit_call_p"}, 0},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("fp"), alSym("i64"), []any{alSym("call"), "rt_alloc", 24}}},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0, 6320},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 16, 1},
					[]any{
						alSym("call-void"),
						"rt_rem_slot",
						[]any{alSym("+"), alSym("fp"), 8},
						[]any{alSym("val->i64"), alSym("thunk")},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("fp"), 5}}},
				},
			},
			[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
			[]any{alSym("call-void"), "rt_pool_ensure_init"},
			[]any{
				alSym("impl"),
				[]any{
					alSym("android"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
								0,
							},
							0,
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("fp"), alSym("i64"), []any{alSym("call"), "rt_alloc", 24}}},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0, 6320},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 16, 1},
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{alSym("+"), alSym("fp"), 8},
								[]any{alSym("val->i64"), alSym("thunk")},
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("fp"), 5}}},
						},
					},
				},
				[]any{alSym("portable")},
			},
			[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", []any{alSym("tc-load"), alSym("base")}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("fp0"), alSym("i64"), []any{alSym("call"), "rt_alloc", 24}},
					[]any{
						alSym("fval"),
						alSym("val"),
						[]any{alSym("i64->val"), []any{alSym("or"), alSym("fp0"), 5}},
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp0")}, 0, 6320},
				[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("fp0")}, 8, []any{nil}},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp0")}, 16, 1},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("cp"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunk")}, 4}},
						},
						[]any{alSym("fn_p"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 8}},
						[]any{alSym("ar"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 16}},
						[]any{alSym("nenv"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 24}},
						[]any{alSym("sv"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 32}},
						[]any{alSym("env_msg"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym(">"), alSym("nenv"), 0},
							[]any{alSym("!="), []any{alSym("val->i64"), alSym("sv")}, 7},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("acc"), alSym("val"), []any{nil}},
								[]any{alSym("i"), alSym("i64"), []any{alSym("-"), alSym("nenv"), 1}},
							},
							[]any{
								alSym("while"),
								[]any{alSym(">="), alSym("i"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("ev"),
											alSym("val"),
											[]any{
												alSym("loadx"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunk")}, 4}},
												alSym("i"),
												8,
												40,
											},
										},
									},
									[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_b_cons", alSym("ev"), alSym("acc")}},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("-"), alSym("i"), 1}},
							},
							[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_b_cons", alSym("sv"), alSym("acc")}},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("em"), alSym("i64")}, []any{alSym("es"), alSym("i64")}},
								[]any{alSym("call"), "rt_w2p_xfer_pack", alSym("acc")},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("em"), 0},
									[]any{alSym("call-void"), "rt_w2p_xfer_raise", alSym("es")},
								},
								[]any{alSym("set!"), alSym("env_msg"), alSym("em")},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("blk"), alSym("i64"), []any{alSym("call"), "rt_w2p_msg_alloc", 0}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("blk"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("env_msg"), 0},
									[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("env_msg")},
								},
								[]any{alSym("call-void"), "rt_gc_oom"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("blk")}}},
							[]any{alSym("store"), alSym("i64"), alSym("bp"), 0, 0},
							[]any{alSym("store"), alSym("i64"), alSym("bp"), 8, alSym("fn_p")},
							[]any{alSym("store"), alSym("i64"), alSym("bp"), 16, alSym("ar")},
							[]any{alSym("store"), alSym("i64"), alSym("bp"), 24, alSym("nenv")},
							[]any{alSym("store"), alSym("i64"), alSym("bp"), 32, alSym("env_msg")},
							[]any{alSym("store"), alSym("i64"), alSym("bp"), 40, 0},
							[]any{alSym("store"), alSym("i64"), alSym("bp"), 48, []any{alSym("tc-load"), alSym("base")}},
							[]any{alSym("store"), alSym("i64"), alSym("bp"), 56, 2},
							[]any{alSym("store"), alSym("i64"), alSym("bp"), 64, 0},
							[]any{alSym("store"), alSym("i64"), alSym("bp"), 72, 0},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("wreg"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_w1s_fut_weak_reg",
										[]any{alSym("-"), []any{alSym("val->i64"), alSym("fval")}, 5},
										alSym("blk"),
										0,
									},
								},
								[]any{alSym("flk"), alSym("i64"), []any{alSym("sym-addr"), "rt_pool_fut_lock"}},
								[]any{alSym("pushed"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("wreg"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_spin_lock", alSym("flk")},
									[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 32},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("ring"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_ring"}},
													0,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("ring"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("ring"), []any{alSym("call"), "rt_perm_alloc", 2048}},
												[]any{
													alSym("store-rel"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_ring"}},
													0,
													alSym("ring"),
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("ring"), 0},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("hd"),
														alSym("i64"),
														[]any{
															alSym("load"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_head"}},
															0,
														},
													},
													[]any{
														alSym("tl"),
														alSym("i64"),
														[]any{
															alSym("load"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_tail"}},
															0,
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("<"), []any{alSym("-"), alSym("tl"), alSym("hd")}, 256},
													[]any{
														alSym("progn"),
														[]any{
															alSym("storex"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("ring")},
															[]any{alSym("and"), alSym("tl"), 255},
															8,
															0,
															alSym("blk"),
														},
														[]any{
															alSym("store-rel"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_tail"}},
															0,
															[]any{alSym("+"), alSym("tl"), 1},
														},
														[]any{alSym("set!"), alSym("pushed"), 1},
													},
												},
											},
										},
									},
									[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 32},
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("flk")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("pushed"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store-rel"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("fval")}, 5}},
										16,
										alSym("blk"),
									},
									[]any{
										alSym("xadd"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_wake_seq"}},
										0,
										1,
									},
									[]any{
										alSym("sys-void"),
										alSym("futex"),
										[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
										129,
										1,
										0,
										0,
										0,
									},
									[]any{alSym("ret"), alSym("fval")},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("wreg"), 0},
										[]any{alSym("call-void"), "rt_w1s_fut_weak_unreg", alSym("blk")},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 8, 4096},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 16, 0},
									[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("blk")},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("env_msg"), 0},
										[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("env_msg")},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("fp"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("fval")}, 5}}},
										[]any{
											alSym("call-void"),
											"rt_rem_slot",
											[]any{alSym("+"), alSym("fp"), 8},
											[]any{alSym("val->i64"), alSym("thunk")},
										},
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 16, 1},
										[]any{alSym("ret"), alSym("fval")},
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
			"rt_b_futurep",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("ret"), []any{nil}},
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
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
						176,
					},
					[]any{alSym("ret"), []any{alSym("true")}},
				},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_fut_can_cache",
			[]any{[]any{alSym("fobj"), alSym("i64")}, []any{alSym("blk"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
					[]any{alSym("ret"), 0},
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
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("blk"), 0},
						[]any{
							alSym("or"),
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 48},
								alSym("tc"),
							},
							[]any{
								alSym("!="),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("blk"), 64}},
									0,
								},
								0,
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
						[]any{alSym("oe"), alSym("i64"), []any{alSym("tc-load"), alSym("old-end")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("ns"), 0},
								[]any{alSym("u>="), alSym("fobj"), alSym("ns")},
								[]any{alSym("u<"), alSym("fobj"), alSym("ne")},
							},
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("os"), 0},
								[]any{alSym("u>="), alSym("fobj"), alSym("os")},
								[]any{alSym("u<"), alSym("fobj"), alSym("oe")},
							},
						},
						[]any{alSym("ret"), 1},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_fut_cache_and_free",
			[]any{
				[]any{alSym("fut"), alSym("val")},
				[]any{alSym("res"), alSym("val")},
				[]any{alSym("blk"), alSym("i64")},
				[]any{alSym("is_err"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("fobj0"),
						alSym("i64"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("fut")}, 5},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{alSym("call"), "rt_w2p_fut_can_cache", alSym("fobj0"), alSym("blk")},
						0,
					},
					[]any{alSym("ret"), alSym("res")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("flk"), alSym("i64"), []any{alSym("sym-addr"), "rt_pool_fut_lock"}},
						[]any{alSym("freed"), alSym("i64"), 0},
					},
					[]any{alSym("call-void"), "rt_spin_lock", alSym("flk")},
					[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 32},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("fobj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("fut")}, 5}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{
									alSym("=="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fobj")}, 16},
									alSym("blk"),
								},
								[]any{
									alSym("=="),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("blk"), 64}},
										0,
									},
									0,
								},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("call-void"),
									"rt_rem_slot",
									[]any{alSym("+"), alSym("fobj"), 8},
									[]any{alSym("val->i64"), alSym("res")},
								},
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("fobj")},
									16,
									[]any{alSym("if"), []any{alSym("=="), alSym("is_err"), 0}, 0, 2},
								},
								[]any{alSym("set!"), alSym("freed"), 1},
							},
						},
					},
					[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 32},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("flk")},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("freed"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1s_fut_weak_unreg", alSym("blk")},
							[]any{alSym("call-void"), "rt_w2p_fut_release_blk", alSym("blk")},
						},
					},
					[]any{alSym("ret"), alSym("res")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_force",
			[]any{[]any{alSym("fut"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", []any{alSym("tc-load"), alSym("base")}},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("fut")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
							176,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_not_fut"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("st"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								16,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("st"), 0},
						[]any{
							alSym("ret"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("st"), 2},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("av"), alSym("ptr"), []any{alSym("alloca"), 8}}},
							[]any{
								alSym("store"),
								alSym("val"),
								alSym("av"),
								0,
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									8,
								},
							},
							[]any{alSym("call-void"), "rt_b_error", 1, alSym("av")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("st"), 1},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("th"),
									alSym("val"),
									[]any{
										alSym("load"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
										8,
									},
								},
								[]any{alSym("rv"), alSym("val"), []any{alSym("call"), "rt_call_clo_task", alSym("th"), 0, 0}},
								[]any{
									alSym("fobj0"),
									alSym("i64"),
									[]any{alSym("-"), []any{alSym("val->i64"), alSym("fut")}, 5},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("call"), "rt_w2p_fut_can_cache", alSym("fobj0"), 0}, 0},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("flk"), alSym("i64"), []any{alSym("sym-addr"), "rt_pool_fut_lock"}}},
									[]any{alSym("call-void"), "rt_spin_lock", alSym("flk")},
									[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 32},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("fobj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("fut")}, 5}}},
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fobj")}, 16},
												1,
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("call-void"),
													"rt_rem_slot",
													[]any{alSym("+"), alSym("fobj"), 8},
													[]any{alSym("val->i64"), alSym("rv")},
												},
												[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fobj")}, 16, 0},
											},
										},
									},
									[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 32},
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("flk")},
								},
							},
							[]any{alSym("ret"), alSym("rv")},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("blk"), alSym("i64"), alSym("st")},
							[]any{
								alSym("bst"),
								alSym("i64"),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("bst"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_sb_fut"}},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
									[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0, 0, 1},
									[]any{
										alSym("if"),
										alSym("ok"),
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("saved_sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
												[]any{alSym("rv"), alSym("val"), []any{nil}},
											},
											[]any{
												alSym("xadd"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("blk"), 56}},
												0,
												1,
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("saved_sb"), 3},
												[]any{
													alSym("let*"),
													[]any{
														[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
														[]any{
															alSym("prev_blk"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i64"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69696}},
																0,
															},
														},
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("blk")},
														72,
														alSym("prev_blk"),
													},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69696}},
														0,
														alSym("blk"),
													},
													[]any{
														alSym("set!"),
														alSym("rv"),
														[]any{alSym("call"), "rt_w2p_exec_future_inline_try", alSym("blk"), alSym("prev_blk")},
													},
												},
												[]any{
													alSym("progn"),
													[]any{alSym("tc-store"), alSym("sandbox"), 0},
													[]any{alSym("set!"), alSym("rv"), []any{alSym("call"), "rt_pool_exec_future", alSym("blk")}},
													[]any{alSym("tc-store"), alSym("sandbox"), alSym("saved_sb")},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0},
													3,
												},
												[]any{
													alSym("let*"),
													[]any{
														[]any{
															alSym("err_v"),
															alSym("val"),
															[]any{
																alSym("call"),
																"rt_w2p_pool_dec_out",
																[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 40},
																1,
															},
														},
														[]any{
															alSym("emsg"),
															alSym("val"),
															[]any{
																alSym("if"),
																[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("err_v")}, 7}, 2},
																alSym("err_v"),
																[]any{alSym("call"), "rt_b_format_sexp", alSym("err_v")},
															},
														},
													},
													[]any{alSym("call"), "rt_w2p_fut_cache_and_free", alSym("fut"), alSym("emsg"), alSym("blk"), 1},
													[]any{
														alSym("let"),
														[]any{[]any{alSym("av"), alSym("ptr"), []any{alSym("alloca"), 8}}},
														[]any{alSym("store"), alSym("val"), alSym("av"), 0, alSym("emsg")},
														[]any{alSym("call-void"), "rt_b_error", 1, alSym("av")},
														[]any{alSym("ret"), []any{nil}},
													},
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("dv"),
														alSym("val"),
														[]any{
															alSym("call"),
															"rt_w2p_pool_dec_out",
															[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 40},
															1,
														},
													},
												},
												[]any{
													alSym("tailcall"),
													"rt_w2p_fut_cache_and_free",
													alSym("fut"),
													alSym("dv"),
													alSym("blk"),
													0,
												},
											},
										},
									},
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("set!"),
								alSym("bst"),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("=="), alSym("bst"), 2}, []any{alSym("=="), alSym("bst"), 3}},
								[]any{alSym("break")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_sb_fut"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{alSym("sys-void"), alSym("futex"), alSym("blk"), 128, alSym("bst"), 0, 0, 0},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("enc"),
									alSym("i64"),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 40},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("bst"), 2},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("dv"), alSym("val"), []any{alSym("call"), "rt_w2p_pool_dec_out", alSym("enc"), 1}}},
									[]any{
										alSym("tailcall"),
										"rt_w2p_fut_cache_and_free",
										alSym("fut"),
										alSym("dv"),
										alSym("blk"),
										0,
									},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("err_msg"),
										alSym("val"),
										[]any{alSym("call"), "rt_w2p_pool_dec_out", alSym("enc"), 1},
									},
									[]any{
										alSym("emsg"),
										alSym("val"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("err_msg")}, 7}, 2},
											alSym("err_msg"),
											[]any{alSym("call"), "rt_b_format_sexp", alSym("err_msg")},
										},
									},
								},
								[]any{alSym("call"), "rt_w2p_fut_cache_and_free", alSym("fut"), alSym("emsg"), alSym("blk"), 1},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("av"), alSym("ptr"), []any{alSym("alloca"), 8}}},
									[]any{alSym("store"), alSym("val"), alSym("av"), 0, alSym("emsg")},
									[]any{alSym("call-void"), "rt_b_error", 1, alSym("av")},
									[]any{alSym("ret"), []any{nil}},
								},
							},
						},
					},
				},
			},
		},
	}
}

// Returns Wave 2 Parallel actor PID/mailbox/stash primitives, cell-free capture freezing,
// spawn/send/recv/recv-timeout, and actor exit monitor notification routines.
func xaAirRtW2pActorRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_mon_alloc",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "rt_mon_fl_lock"}},
					[]any{
						alSym("fl"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_mon_freelist"}},
					},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("fl"), 0}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("n"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("fl"),
								0,
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n")}, 8},
							},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
							[]any{alSym("ret"), alSym("n")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
				[]any{alSym("ret"), []any{alSym("call"), "rt_perm_alloc", 16}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_mon_free",
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("n"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "rt_mon_fl_lock"}},
					[]any{
						alSym("fl"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_mon_freelist"}},
					},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("n")},
					8,
					[]any{alSym("load"), alSym("i64"), alSym("fl"), 0},
				},
				[]any{alSym("store"), alSym("i64"), alSym("fl"), 0, alSym("n")},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_actor_ensure_self",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{
						alSym("cur_act"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 264}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("cur_act"), 0},
					[]any{alSym("ret"), alSym("cur_act")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("tk"), alSym("i64"), []any{alSym("tc-load"), alSym("thread-kind")}},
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
						[]any{alSym("lid"), alSym("i64"), 0},
					},
					[]any{alSym("set!"), alSym("lid"), []any{alSym("and"), alSym("tk"), 4294967295}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("lid"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("lid"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 0},
									[]any{alSym("call"), "rt_w2p_alloc_local_id"},
									1,
								},
							},
							[]any{
								alSym("tc-store"),
								alSym("thread-kind"),
								[]any{alSym("or"), []any{alSym("shl"), alSym("nid"), 32}, alSym("lid")},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("act"), alSym("i64"), []any{alSym("call"), "rt_perm_alloc", 120}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("act"), 0},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), 0}},
						},
						[]any{
							alSym("memset"),
							[]any{alSym("i64->ptr"), alSym("act")},
							[]any{alSym("trunc"), alSym("i8"), 0},
							120,
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 0, alSym("lid")},
						[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40, 1},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("alk"), alSym("i64"), []any{alSym("sym-addr"), "rt_actor_lock"}},
								[]any{alSym("bkt"), alSym("i64"), []any{alSym("and"), alSym("lid"), 1023}},
								[]any{
									alSym("slot"),
									alSym("ptr"),
									[]any{
										alSym("i64->ptr"),
										[]any{
											alSym("+"),
											[]any{alSym("sym-addr"), "rt_actor_buckets"},
											[]any{alSym("shl"), alSym("bkt"), 3},
										},
									},
								},
							},
							[]any{alSym("call-void"), "rt_spin_lock", alSym("alk")},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("act")},
								8,
								[]any{alSym("load"), alSym("i64"), alSym("slot"), 0},
							},
							[]any{alSym("store-rel"), alSym("i64"), alSym("slot"), 0, alSym("act")},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("alk")},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 264}},
							0,
							alSym("act"),
						},
						[]any{alSym("ret"), alSym("act")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_actor_lookup",
			[]any{[]any{alSym("local_id"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lid"), alSym("i64"), []any{alSym("and"), alSym("local_id"), 4294967295}},
					[]any{alSym("cur"), alSym("i64"), 0},
				},
				[]any{
					alSym("impl"),
					[]any{
						alSym("x86-64"),
						[]any{
							alSym("set!"),
							alSym("cur"),
							[]any{
								alSym("loadx"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_actor_buckets"}},
								[]any{alSym("and"), alSym("lid"), 1023},
								8,
								0,
							},
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("set!"),
							alSym("cur"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("sym-addr"), "rt_actor_buckets"},
										[]any{alSym("shl"), []any{alSym("and"), alSym("lid"), 1023}, 3},
									},
								},
								0,
							},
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
							alSym("lid"),
						},
						[]any{alSym("ret"), alSym("cur")},
					},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_actor_unlink",
			[]any{[]any{alSym("act"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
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
					[]any{alSym("alk"), alSym("i64"), []any{alSym("sym-addr"), "rt_actor_lock"}},
					[]any{alSym("bkt"), alSym("i64"), []any{alSym("and"), alSym("lid"), 1023}},
					[]any{
						alSym("slot"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{
								alSym("+"),
								[]any{alSym("sym-addr"), "rt_actor_buckets"},
								[]any{alSym("shl"), alSym("bkt"), 3},
							},
						},
					},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("alk")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("cur"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("slot"), 0}},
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
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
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
										[]any{alSym("store-rel"), alSym("i64"), alSym("slot"), 0, alSym("nxt")},
										[]any{
											alSym("store-rel"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("prev")},
											8,
											alSym("nxt"),
										},
									},
									[]any{alSym("break")},
								},
							},
							[]any{alSym("set!"), alSym("prev"), alSym("cur")},
							[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("alk")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_actor_push_msg",
			[]any{[]any{alSym("act"), alSym("i64")}, []any{alSym("msg"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ap"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("act")}},
					[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("msg")}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("hd"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("ap"), 16}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("hd"), 1},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("msg")},
								[]any{alSym("ret")},
							},
						},
						[]any{alSym("store"), alSym("i64"), alSym("mp"), 0, alSym("hd")},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
							[]any{alSym("cas"), alSym("i64"), alSym("ap"), 16, alSym("hd"), alSym("msg")},
							[]any{alSym("if"), alSym("ok"), []any{alSym("break")}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{alSym("and"), []any{alSym("xadd"), alSym("i64"), alSym("ap"), 32, 2}, 1},
						0,
					},
					[]any{alSym("sys-void"), alSym("futex"), []any{alSym("+"), alSym("act"), 32}, 129, 1, 0, 0, 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_actor_send_if_alive",
			[]any{[]any{alSym("act"), alSym("i64")}, []any{alSym("msg"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ap"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("act")}},
					[]any{alSym("mp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("msg")}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("hd"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("ap"), 16}}},
						[]any{alSym("if"), []any{alSym("=="), alSym("hd"), 1}, []any{alSym("ret"), 0}},
						[]any{alSym("store"), alSym("i64"), alSym("mp"), 0, alSym("hd")},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
							[]any{alSym("cas"), alSym("i64"), alSym("ap"), 16, alSym("hd"), alSym("msg")},
							[]any{alSym("if"), alSym("ok"), []any{alSym("break")}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{alSym("and"), []any{alSym("xadd"), alSym("i64"), alSym("ap"), 32, 2}, 1},
						0,
					},
					[]any{alSym("sys-void"), alSym("futex"), []any{alSym("+"), alSym("act"), 32}, 129, 1, 0, 0, 0},
				},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_actor_drain_lifo",
			[]any{[]any{alSym("act"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("ap"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("act")}},
					[]any{alSym("cur"), alSym("i64"), []any{alSym("xchg"), alSym("i64"), alSym("ap"), 16, 0}},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("cur"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("rev"), alSym("i64"), 0}},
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
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0, alSym("rev")},
							[]any{alSym("set!"), alSym("rev"), alSym("cur")},
							[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
						},
					},
					[]any{alSym("store"), alSym("i64"), alSym("ap"), 24, alSym("rev")},
					[]any{alSym("ret"), alSym("rev")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_cap_copy_one",
			[]any{
				[]any{alSym("vw"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("hp"), alSym("i64")},
				[]any{alSym("os"), alSym("i64")},
				[]any{alSym("ob"), alSym("i64")},
				[]any{alSym("n_used"), alSym("i64")},
				[]any{alSym("memo_base"), alSym("i64")},
				[]any{alSym("bump_slot"), alSym("i64")},
				[]any{alSym("dst_tc"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("vw"), 7}}},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 0}, []any{alSym("=="), alSym("vw"), 7}},
					[]any{alSym("ret"), alSym("vw")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("vw"), alSym("tg")}},
						[]any{alSym("midx"), alSym("i64"), -1},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("ns"), 0},
							[]any{alSym("u>="), alSym("obj"), alSym("ns")},
							[]any{alSym("u<"), alSym("obj"), alSym("hp")},
						},
						[]any{
							alSym("set!"),
							alSym("midx"),
							[]any{alSym("shr"), []any{alSym("-"), alSym("obj"), alSym("ns")}, 3},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("os"), 0},
								[]any{alSym("u>="), alSym("obj"), alSym("os")},
								[]any{alSym("u<"), alSym("obj"), alSym("ob")},
							},
							[]any{
								alSym("set!"),
								alSym("midx"),
								[]any{
									alSym("+"),
									[]any{alSym("shr"), alSym("n_used"), 3},
									[]any{alSym("shr"), []any{alSym("-"), alSym("obj"), alSym("os")}, 3},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("midx"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("tg"), 5},
									[]any{
										alSym("=="),
										[]any{
											alSym("and"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
											248,
										},
										40,
									},
								},
								[]any{alSym("ret"), -1},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("tg"), 2},
									[]any{
										alSym("=="),
										[]any{
											alSym("and"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
											248,
										},
										144,
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{
											alSym("call"),
											"rt_w2p_sbin_register_tc",
											alSym("dst_tc"),
											[]any{alSym("-"), alSym("obj"), 16},
										},
										0,
									},
									[]any{alSym("ret"), -1},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("tg"), 5},
									[]any{
										alSym("=="),
										[]any{
											alSym("and"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
											248,
										},
										176,
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("pend"),
											alSym("i64"),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("pend"), 0},
											[]any{alSym("!="), alSym("pend"), 1},
											[]any{alSym("!="), alSym("pend"), 2},
										},
										[]any{
											alSym("store-rel"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pend"), 64}},
											0,
											1,
										},
									},
								},
							},
							[]any{alSym("ret"), alSym("vw")},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("mp"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), alSym("memo_base"), []any{alSym("shl"), alSym("midx"), 3}},
								},
							},
							[]any{alSym("cached"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("mp"), 0}},
						},
						[]any{alSym("if"), []any{alSym("!="), alSym("cached"), 0}, []any{alSym("ret"), alSym("cached")}},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("hdr"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
								},
								[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
								[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("and"), []any{alSym("=="), alSym("tg"), 5}, []any{alSym("=="), alSym("sub"), 40}},
								[]any{alSym("ret"), -1},
							},
							[]any{
								alSym("if"),
								[]any{alSym("and"), []any{alSym("=="), alSym("tg"), 5}, []any{alSym("=="), alSym("sub"), 176}},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("pend"),
											alSym("i64"),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("pend"), 0},
											[]any{alSym("!="), alSym("pend"), 1},
											[]any{alSym("!="), alSym("pend"), 2},
										},
										[]any{
											alSym("store-rel"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pend"), 64}},
											0,
											1,
										},
									},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("bump_slot")}},
									[]any{alSym("dst"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 0}},
									[]any{alSym("nv"), alSym("i64"), []any{alSym("or"), alSym("dst"), alSym("tg")}},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("bp"),
									0,
									[]any{alSym("+"), alSym("dst"), alSym("totb")},
								},
								[]any{alSym("store"), alSym("i64"), alSym("mp"), 0, alSym("nv")},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), alSym("dst")},
									[]any{alSym("i64->ptr"), alSym("obj")},
									alSym("totb"),
								},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym("=="), alSym("tg"), 5}, []any{alSym("=="), alSym("sub"), 176}},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("pend2"),
												alSym("i64"),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dst")}, 16},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("pend2"), 0},
												[]any{alSym("!="), alSym("pend2"), 1},
												[]any{alSym("!="), alSym("pend2"), 2},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{alSym("call"), "rt_w1s_fut_weak_reg_tc", alSym("dst_tc"), alSym("dst"), alSym("pend2"), 0},
													0,
												},
												[]any{alSym("ret"), -1},
												[]any{
													alSym("xadd"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pend2"), 56}},
													0,
													1,
												},
											},
										},
									},
								},
								[]any{alSym("ret"), alSym("nv")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_copy_capture",
			[]any{[]any{alSym("clo"), alSym("val")}, []any{alSym("dst_tc"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val"), alSym("i64"), alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("cw"), alSym("i64"), []any{alSym("val->i64"), alSym("clo")}},
					[]any{alSym("cobj"), alSym("i64"), []any{alSym("-"), alSym("cw"), 4}},
					[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("hp"), alSym("i64"), []any{alSym("hp-get")}},
					[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
					[]any{alSym("ob"), alSym("i64"), []any{alSym("tc-load"), alSym("old-bump")}},
					[]any{
						alSym("in_n"),
						alSym("b1"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("ns"), 0},
							[]any{alSym("u>="), alSym("cobj"), alSym("ns")},
							[]any{alSym("u<"), alSym("cobj"), alSym("hp")},
						},
					},
					[]any{
						alSym("in_o"),
						alSym("b1"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("os"), 0},
							[]any{alSym("u>="), alSym("cobj"), alSym("os")},
							[]any{alSym("u<"), alSym("cobj"), alSym("ob")},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("not"), []any{alSym("or"), alSym("in_n"), alSym("in_o")}},
					[]any{alSym("ret"), alSym("clo"), 0, 0, 0},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("n_used"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("ns"), 0},
									[]any{alSym("u>"), alSym("hp"), alSym("ns")},
								},
								[]any{alSym("and"), []any{alSym("+"), []any{alSym("-"), alSym("hp"), alSym("ns")}, 7}, -8},
								0,
							},
						},
						[]any{
							alSym("o_used"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("os"), 0},
									[]any{alSym("u>"), alSym("ob"), alSym("os")},
								},
								[]any{alSym("and"), []any{alSym("+"), []any{alSym("-"), alSym("ob"), alSym("os")}, 7}, -8},
								0,
							},
						},
						[]any{
							alSym("cap_sz0"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{alSym("+"), []any{alSym("+"), alSym("n_used"), alSym("o_used")}, 4095},
								-4096,
							},
						},
						[]any{
							alSym("cap_sz"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("u<"), alSym("cap_sz0"), 4096}, 4096, alSym("cap_sz0")},
						},
						[]any{alSym("tot_map"), alSym("i64"), []any{alSym("shl"), alSym("cap_sz"), 1}},
						[]any{
							alSym("m"),
							alSym("i64"),
							[]any{alSym("sys"), alSym("mmap"), 0, alSym("tot_map"), 3, 34, -1, 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
						[]any{alSym("ret"), []any{nil}, -1, 0, 0},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("memo_base"), alSym("i64"), []any{alSym("+"), alSym("m"), alSym("cap_sz")}},
							[]any{alSym("bump_slot"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bump_slot")}, 0, alSym("m")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("ncw"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_w2p_cap_copy_one",
										alSym("cw"),
										alSym("ns"),
										alSym("hp"),
										alSym("os"),
										alSym("ob"),
										alSym("n_used"),
										alSym("memo_base"),
										alSym("bump_slot"),
										alSym("dst_tc"),
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("ncw"), -1},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("munmap"), alSym("m"), alSym("tot_map")},
									[]any{alSym("ret"), []any{nil}, -1, 0, 0},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("scan"), alSym("i64"), alSym("m")}},
								[]any{
									alSym("while"),
									[]any{
										alSym("u<"),
										alSym("scan"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bump_slot")}, 0},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("hdr"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scan")}, 0},
											},
											[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
											[]any{alSym("totb"), alSym("i64"), []any{alSym("shr"), alSym("hdr"), 8}},
											[]any{alSym("sbeg"), alSym("i64"), 0},
											[]any{alSym("send"), alSym("i64"), 0},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("sub"), 8},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("sbeg"), []any{alSym("+"), alSym("scan"), 8}},
												[]any{alSym("set!"), alSym("send"), []any{alSym("+"), alSym("scan"), 24}},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("=="), alSym("sub"), 24},
													[]any{alSym("=="), alSym("sub"), 120},
													[]any{alSym("=="), alSym("sub"), 152},
													[]any{alSym("=="), alSym("sub"), 176},
													[]any{alSym("=="), alSym("sub"), 200},
												},
												[]any{
													alSym("progn"),
													[]any{alSym("set!"), alSym("sbeg"), []any{alSym("+"), alSym("scan"), 8}},
													[]any{alSym("set!"), alSym("send"), []any{alSym("+"), alSym("scan"), 16}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("sub"), 168},
													[]any{
														alSym("progn"),
														[]any{alSym("set!"), alSym("sbeg"), []any{alSym("+"), alSym("scan"), 16}},
														[]any{alSym("set!"), alSym("send"), []any{alSym("+"), alSym("scan"), 24}},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("sub"), 32},
														[]any{
															alSym("progn"),
															[]any{alSym("set!"), alSym("sbeg"), []any{alSym("+"), alSym("scan"), 32}},
															[]any{alSym("set!"), alSym("send"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
														},
														[]any{
															alSym("if"),
															[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 104}, []any{alSym("=="), alSym("sub"), 232}},
															[]any{
																alSym("progn"),
																[]any{alSym("set!"), alSym("sbeg"), []any{alSym("+"), alSym("scan"), 16}},
																[]any{alSym("set!"), alSym("send"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
															},
														},
													},
												},
											},
										},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("p"), alSym("i64"), alSym("sbeg")}},
											[]any{
												alSym("while"),
												[]any{alSym("u<"), alSym("p"), alSym("send")},
												[]any{
													alSym("let*"),
													[]any{
														[]any{
															alSym("ov"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
														},
														[]any{
															alSym("nv"),
															alSym("i64"),
															[]any{
																alSym("call"),
																"rt_w2p_cap_copy_one",
																alSym("ov"),
																alSym("ns"),
																alSym("hp"),
																alSym("os"),
																alSym("ob"),
																alSym("n_used"),
																alSym("memo_base"),
																alSym("bump_slot"),
																alSym("dst_tc"),
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("nv"), -1},
														[]any{
															alSym("progn"),
															[]any{alSym("sys-void"), alSym("munmap"), alSym("m"), alSym("tot_map")},
															[]any{alSym("ret"), []any{nil}, -1, 0, 0},
														},
													},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0, alSym("nv")},
												},
												[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 8}},
											},
										},
										[]any{alSym("set!"), alSym("scan"), []any{alSym("+"), alSym("scan"), alSym("totb")}},
									},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("final_bump"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bump_slot")}, 0},
									},
									[]any{
										alSym("keep_end"),
										alSym("i64"),
										[]any{alSym("and"), []any{alSym("+"), alSym("final_bump"), 4095}, -4096},
									},
									[]any{alSym("unmap_beg"), alSym("i64"), alSym("keep_end")},
									[]any{
										alSym("unmap_sz"),
										alSym("i64"),
										[]any{alSym("-"), []any{alSym("+"), alSym("m"), alSym("tot_map")}, alSym("unmap_beg")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("unmap_sz"), 0},
									[]any{alSym("sys-void"), alSym("munmap"), alSym("unmap_beg"), alSym("unmap_sz")},
								},
								[]any{
									alSym("ret"),
									[]any{alSym("i64->val"), alSym("ncw")},
									alSym("m"),
									alSym("final_bump"),
									alSym("keep_end"),
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_make_pid",
			[]any{[]any{alSym("node"), alSym("val")}, []any{alSym("local"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("node")}},
					[]any{alSym("wl"), alSym("i64"), []any{alSym("val->i64"), alSym("local")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wl"), 7}, 0},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_pid_rng"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("ni"), alSym("i64"), []any{alSym("sar"), alSym("wn"), 3}},
						[]any{alSym("li"), alSym("i64"), []any{alSym("sar"), alSym("wl"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("ni"), 0},
							[]any{alSym("u>"), alSym("ni"), 4294967295},
							[]any{alSym("<"), alSym("li"), 0},
							[]any{alSym("u>"), alSym("li"), 4294967295},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_pid_rng"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("raw"),
								alSym("i64"),
								[]any{
									alSym("or"),
									[]any{alSym("shl"), alSym("ni"), 32},
									[]any{alSym("and"), alSym("li"), 4294967295},
								},
							},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 16}},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0, 4168},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 8, alSym("raw")},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_pidp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("ret"), []any{nil}},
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
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
						72,
					},
					[]any{alSym("ret"), []any{alSym("true")}},
				},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_self",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 32},
			[]any{alSym("call"), "rt_w2p_actor_ensure_self"},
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
						[]any{alSym("and"), []any{alSym("tc-load"), alSym("thread-kind")}, 4294967295},
					},
					[]any{
						alSym("raw"),
						alSym("i64"),
						[]any{alSym("or"), []any{alSym("shl"), alSym("nid"), 32}, alSym("lid")},
					},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 16}},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0, 4168},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 8, alSym("raw")},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_actor_exit_cleanup",
			[]any{[]any{alSym("act"), alSym("i64")}, []any{alSym("err_flag"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("call-void"), "rt_w2p_actor_unlink", alSym("act")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("mlk"), alSym("i64"), []any{alSym("+"), alSym("act"), 48}},
					[]any{alSym("mons"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("mlk")},
				[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40, 0},
				[]any{
					alSym("set!"),
					alSym("mons"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 56},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 56, 0},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("pend_amsg"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 88},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("pend_amsg"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 88, 0},
							[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("pend_amsg")},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("fcur"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 24},
						},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 24, 0},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("fcur"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("nxt"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fcur")}, 0},
								},
							},
							[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("fcur")},
							[]any{alSym("set!"), alSym("fcur"), alSym("nxt")},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("lcur"),
							alSym("i64"),
							[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 1},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("and"), []any{alSym("!="), alSym("lcur"), 0}, []any{alSym("!="), alSym("lcur"), 1}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("nxt"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lcur")}, 0},
								},
							},
							[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("lcur")},
							[]any{alSym("set!"), alSym("lcur"), alSym("nxt")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_w2p_sbin_release_all", 1},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
					[]any{alSym("call-void"), "rt_w1s_fut_weak_release_all", alSym("tc"), 0},
					[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", alSym("tc")},
					[]any{alSym("call-void"), "rt_w1s_fut_weak_unmap_tab", alSym("tc")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("mons"), 0},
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
							[]any{alSym("mc"), alSym("i64"), alSym("mons")},
						},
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
									alSym("let"),
									[]any{[]any{alSym("wact"), alSym("i64"), []any{alSym("call"), "rt_w2p_actor_lookup", alSym("wid")}}},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("wact"), 0},
											[]any{
												alSym("!="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wact")}, 40},
												0,
											},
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
														[]any{alSym("plen"), alSym("i64"), 33},
													},
													[]any{alSym("store"), alSym("i8"), alSym("p"), 0, []any{alSym("trunc"), alSym("i8"), 5}},
													[]any{alSym("store"), alSym("i8"), alSym("p"), 1, []any{alSym("trunc"), alSym("i8"), 4}},
													[]any{alSym("store"), alSym("i32"), alSym("p"), 2, []any{alSym("trunc"), alSym("i32"), 4}},
													[]any{alSym("store"), alSym("i8"), alSym("p"), 6, []any{alSym("trunc"), alSym("i8"), 100}},
													[]any{alSym("store"), alSym("i8"), alSym("p"), 7, []any{alSym("trunc"), alSym("i8"), 111}},
													[]any{alSym("store"), alSym("i8"), alSym("p"), 8, []any{alSym("trunc"), alSym("i8"), 119}},
													[]any{alSym("store"), alSym("i8"), alSym("p"), 9, []any{alSym("trunc"), alSym("i8"), 110}},
													[]any{alSym("store"), alSym("i8"), alSym("p"), 10, []any{alSym("trunc"), alSym("i8"), 5}},
													[]any{alSym("store"), alSym("i8"), alSym("p"), 11, []any{alSym("trunc"), alSym("i8"), 8}},
													[]any{alSym("store"), alSym("i64"), alSym("p"), 12, alSym("raw_pid")},
													[]any{alSym("store"), alSym("i8"), alSym("p"), 20, []any{alSym("trunc"), alSym("i8"), 5}},
													[]any{alSym("store"), alSym("i8"), alSym("p"), 21, []any{alSym("trunc"), alSym("i8"), 4}},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("err_flag"), 0},
														[]any{
															alSym("progn"),
															[]any{alSym("store"), alSym("i32"), alSym("p"), 22, []any{alSym("trunc"), alSym("i32"), 6}},
															[]any{alSym("store"), alSym("i8"), alSym("p"), 26, []any{alSym("trunc"), alSym("i8"), 110}},
															[]any{alSym("store"), alSym("i8"), alSym("p"), 27, []any{alSym("trunc"), alSym("i8"), 111}},
															[]any{alSym("store"), alSym("i8"), alSym("p"), 28, []any{alSym("trunc"), alSym("i8"), 114}},
															[]any{alSym("store"), alSym("i8"), alSym("p"), 29, []any{alSym("trunc"), alSym("i8"), 109}},
															[]any{alSym("store"), alSym("i8"), alSym("p"), 30, []any{alSym("trunc"), alSym("i8"), 97}},
															[]any{alSym("store"), alSym("i8"), alSym("p"), 31, []any{alSym("trunc"), alSym("i8"), 108}},
															[]any{alSym("store"), alSym("i8"), alSym("p"), 32, []any{alSym("trunc"), alSym("i8"), 0}},
															[]any{alSym("set!"), alSym("plen"), 33},
														},
														[]any{
															alSym("progn"),
															[]any{alSym("store"), alSym("i32"), alSym("p"), 22, []any{alSym("trunc"), alSym("i32"), 5}},
															[]any{alSym("store"), alSym("i8"), alSym("p"), 26, []any{alSym("trunc"), alSym("i8"), 101}},
															[]any{alSym("store"), alSym("i8"), alSym("p"), 27, []any{alSym("trunc"), alSym("i8"), 114}},
															[]any{alSym("store"), alSym("i8"), alSym("p"), 28, []any{alSym("trunc"), alSym("i8"), 114}},
															[]any{alSym("store"), alSym("i8"), alSym("p"), 29, []any{alSym("trunc"), alSym("i8"), 111}},
															[]any{alSym("store"), alSym("i8"), alSym("p"), 30, []any{alSym("trunc"), alSym("i8"), 114}},
															[]any{alSym("store"), alSym("i8"), alSym("p"), 31, []any{alSym("trunc"), alSym("i8"), 0}},
															[]any{alSym("set!"), alSym("plen"), 32},
														},
													},
													[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("enc")}, 16, alSym("plen")},
													[]any{
														alSym("if"),
														[]any{
															alSym("=="),
															[]any{alSym("call"), "rt_w2p_actor_send_if_alive", alSym("wact"), alSym("enc")},
															0,
														},
														[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("enc")},
													},
												},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("mc"), alSym("nxt")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_actor_child_entry",
			[]any{[]any{alSym("act"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 264}},
					0,
					alSym("act"),
				},
				[]any{
					alSym("impl"),
					[]any{alSym("static"), []any{alSym("progn")}},
					[]any{alSym("linux"), []any{alSym("call-void"), "rt_lib_thr_key_set", alSym("tc")}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("wclo"),
							alSym("val"),
							[]any{
								alSym("call"),
								"rt_alloc_clo",
								[]any{alSym("sym-addr"), "rt_w2p_apply_list_entry"},
								0,
								0,
								[]any{nil},
							},
						},
						[]any{alSym("res"), alSym("val"), []any{alSym("call-rt"), "rt_b_xa_try", alSym("wclo")}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 63392}},
						0,
						0,
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 96, 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("tag"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("res")}, 5}},
									16,
								},
							},
							[]any{
								alSym("is_err"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("call"), "rt_w2p_is_ok_sym", alSym("tag")}, 0},
									0,
									1,
								},
							},
							[]any{alSym("tc1"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 69632}},
									0,
								},
								0,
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
									alSym("if"),
									[]any{alSym("and"), []any{alSym("!="), alSym("ns"), 0}, []any{alSym(">"), alSym("nsz"), 0}},
									[]any{alSym("sys-void"), alSym("munmap"), alSym("ns"), alSym("nsz")},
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
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym("!="), alSym("rb"), 0}, []any{alSym(">"), alSym("rc"), 0}},
									[]any{alSym("sys-void"), alSym("munmap"), alSym("rb"), []any{alSym("shl"), alSym("rc"), 3}},
								},
							},
						},
						[]any{alSym("call-void"), "rt_w2p_actor_exit_cleanup", alSym("act"), alSym("is_err")},
					},
				},
			},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("progn")}},
				[]any{
					alSym("linux"),
					[]any{alSym("call-void"), "rt_ffi_cleanup_unwind", 0},
					[]any{alSym("call-void"), "rt_lib_thr_key_clear", []any{alSym("tc-load"), alSym("base")}},
				},
				[]any{alSym("apple"), []any{alSym("call-void"), "rt_ffi_cleanup_unwind", 0}},
				[]any{alSym("android"), []any{alSym("call-void"), "rt_ffi_cleanup_unwind", 0}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("sb"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 64},
					},
					[]any{
						alSym("ssz"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 72},
					},
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{alSym("tid"), alSym("i64"), []any{alSym("call"), "rt_pal_thread_handle"}},
				},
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
			alSym("routine"),
			"rt_b_spawn",
			[]any{[]any{alSym("fn"), alSym("val")}, []any{alSym("args"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("call"), "rt_w2p_in_jit_call_p"}, 0},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_jit_spawn"}},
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
				alSym("let"),
				[]any{[]any{alSym("cur"), alSym("i64"), []any{alSym("val->i64"), alSym("args")}}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), alSym("cur"), 7}, 1},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{
							alSym("val->i64"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}},
								16,
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("cur"), 7},
					[]any{
						alSym("progn"),
						[]any{
							alSym("call-void"),
							"rt_err_expects",
							[]any{alSym("data"), "rt_d_w2p_spawn_list"},
							alSym("cur"),
						},
						[]any{alSym("ret"), []any{nil}},
					},
				},
			},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("progn")}},
				[]any{alSym("linux"), []any{alSym("call-void"), "rt_lib_stop_check"}},
				[]any{alSym("apple"), []any{alSym("call-void"), "rt_lib_stop_check"}},
				[]any{alSym("android"), []any{alSym("call-void"), "rt_lib_stop_check"}},
			},
			[]any{alSym("call-void"), "rt_w2p_reap_dead_threads"},
			[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
			[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w2p_sym_ok"}},
			[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w2p_sym_err"}},
			[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w2p_sym_down"}},
			[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w2p_sym_normal"}},
			[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w2p_sym_error"}},
			[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w2p_sym_noproc"}},
			[]any{alSym("call"), "rt_w2p_actor_ensure_self"},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("amsg"), alSym("i64"), []any{alSym("call"), "rt_wire_encode", alSym("args"), 256}}},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("lid"), alSym("i64"), []any{alSym("call"), "rt_w2p_alloc_local_id"}},
						[]any{alSym("act"), alSym("i64"), []any{alSym("call"), "rt_perm_alloc_try", 120}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("act"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("amsg")},
							[]any{alSym("call-void"), "rt_gc_oom"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("impl"),
						[]any{
							alSym("apple"),
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("semi"), alSym("i64"), []any{alSym("call"), "rt_w2p_semi_sz"}},
									[]any{
										alSym("nsz"),
										alSym("i64"),
										[]any{alSym("if"), []any{alSym("u>"), alSym("semi"), 2097152}, 2097152, alSym("semi")},
									},
									[]any{
										alSym("tc"),
										alSym("i64"),
										[]any{alSym("call"), "rt_w2p_alloc_thread_tc", alSym("lid"), 1, alSym("nsz"), 0, 0, 0, 0},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("tc"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("amsg")},
										[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("let-mv"),
									[]any{
										[]any{alSym("c_fn"), alSym("val")},
										[]any{alSym("cap_b"), alSym("i64")},
										[]any{alSym("cap_bump"), alSym("i64")},
										[]any{alSym("cap_e"), alSym("i64")},
									},
									[]any{alSym("call"), "rt_w2p_copy_capture", alSym("fn"), alSym("tc")},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("cap_b"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_w2p_sbin_release_all_tc", alSym("tc"), 1},
											[]any{alSym("call-void"), "rt_w1s_fut_weak_release_all", alSym("tc"), 0},
											[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", alSym("tc")},
											[]any{alSym("call-void"), "rt_w1s_fut_weak_unmap_tab", alSym("tc")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("ns0"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 16},
													},
													[]any{
														alSym("rb0"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 120},
													},
													[]any{
														alSym("rc0"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 136},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("ns0"), 0},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("ns0"), alSym("nsz")},
												},
												[]any{
													alSym("if"),
													[]any{alSym("and"), []any{alSym("!="), alSym("rb0"), 0}, []any{alSym(">"), alSym("rc0"), 0}},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("rb0"), []any{alSym("shl"), alSym("rc0"), 3}},
												},
											},
											[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
											[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("amsg")},
											[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_msg_err"}},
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
										alSym("let"),
										[]any{[]any{alSym("ap"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("act")}}},
										[]any{alSym("memset"), alSym("ap"), []any{alSym("trunc"), alSym("i8"), 0}, 120},
										[]any{alSym("store"), alSym("i64"), alSym("ap"), 0, alSym("lid")},
										[]any{alSym("store-rel"), alSym("i64"), alSym("ap"), 40, 1},
										[]any{alSym("store"), alSym("i64"), alSym("ap"), 64, 0},
										[]any{alSym("store"), alSym("i64"), alSym("ap"), 72, 0},
										[]any{alSym("store"), alSym("val"), alSym("ap"), 80, alSym("c_fn")},
										[]any{alSym("store"), alSym("i64"), alSym("ap"), 88, alSym("amsg")},
										[]any{alSym("store"), alSym("i64"), alSym("ap"), 96, alSym("cap_b")},
										[]any{alSym("store"), alSym("i64"), alSym("ap"), 104, alSym("cap_bump")},
										[]any{alSym("store"), alSym("i64"), alSym("ap"), 112, alSym("cap_e")},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("alk"), alSym("i64"), []any{alSym("sym-addr"), "rt_actor_lock"}},
											[]any{alSym("bkt"), alSym("i64"), []any{alSym("and"), alSym("lid"), 1023}},
											[]any{
												alSym("slot"),
												alSym("ptr"),
												[]any{
													alSym("i64->ptr"),
													[]any{
														alSym("+"),
														[]any{alSym("sym-addr"), "rt_actor_buckets"},
														[]any{alSym("shl"), alSym("bkt"), 3},
													},
												},
											},
										},
										[]any{alSym("call-void"), "rt_spin_lock", alSym("alk")},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("act")},
											8,
											[]any{alSym("load"), alSym("i64"), alSym("slot"), 0},
										},
										[]any{alSym("store-rel"), alSym("i64"), alSym("slot"), 0, alSym("act")},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("alk")},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("tid"),
												alSym("i64"),
												[]any{
													alSym("call"),
													"rt_pal_thread_spawn_tc_lib",
													[]any{alSym("sym-addr"), "rt_w2p_actor_child_entry"},
													alSym("act"),
													alSym("tc"),
													[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
													1,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("tid"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("call-void"), "rt_w2p_actor_unlink", alSym("act")},
												[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40, 0},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("lcur"),
															alSym("i64"),
															[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 1},
														},
													},
													[]any{
														alSym("while"),
														[]any{alSym("and"), []any{alSym("!="), alSym("lcur"), 0}, []any{alSym("!="), alSym("lcur"), 1}},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("nxt"),
																	alSym("i64"),
																	[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lcur")}, 0},
																},
															},
															[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("lcur")},
															[]any{alSym("set!"), alSym("lcur"), alSym("nxt")},
														},
													},
												},
												[]any{alSym("call-void"), "rt_w2p_sbin_release_all_tc", alSym("tc"), 1},
												[]any{alSym("call-void"), "rt_w1s_fut_weak_release_all", alSym("tc"), 0},
												[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", alSym("tc")},
												[]any{alSym("call-void"), "rt_w1s_fut_weak_unmap_tab", alSym("tc")},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("ns0"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 16},
														},
														[]any{
															alSym("rb0"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 120},
														},
														[]any{
															alSym("rc0"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 136},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("ns0"), 0},
														[]any{alSym("sys-void"), alSym("munmap"), alSym("ns0"), alSym("nsz")},
													},
													[]any{
														alSym("if"),
														[]any{alSym("and"), []any{alSym("!="), alSym("rb0"), 0}, []any{alSym(">"), alSym("rc0"), 0}},
														[]any{alSym("sys-void"), alSym("munmap"), alSym("rb0"), []any{alSym("shl"), alSym("rc0"), 3}},
													},
												},
												[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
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
												[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("amsg")},
												[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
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
													alSym("raw"),
													alSym("i64"),
													[]any{
														alSym("or"),
														[]any{alSym("shl"), alSym("nid"), 32},
														[]any{alSym("and"), alSym("lid"), 4294967295},
													},
												},
												[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 16}},
											},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0, 4168},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 8, alSym("raw")},
											[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
										},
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
										[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("amsg")},
										[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), []any{alSym("sys"), alSym("mprotect"), alSym("stk"), 4096, 0}, 0},
									[]any{
										alSym("progn"),
										[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 2097152},
										[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("amsg")},
										[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("semi"), alSym("i64"), []any{alSym("call"), "rt_w2p_semi_sz"}},
										[]any{
											alSym("nsz"),
											alSym("i64"),
											[]any{alSym("if"), []any{alSym("u>"), alSym("semi"), 2097152}, 2097152, alSym("semi")},
										},
										[]any{
											alSym("tc"),
											alSym("i64"),
											[]any{
												alSym("call"),
												"rt_w2p_alloc_thread_tc",
												alSym("lid"),
												1,
												alSym("nsz"),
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
											[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("amsg")},
											[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{
										alSym("let-mv"),
										[]any{
											[]any{alSym("c_fn"), alSym("val")},
											[]any{alSym("cap_b"), alSym("i64")},
											[]any{alSym("cap_bump"), alSym("i64")},
											[]any{alSym("cap_e"), alSym("i64")},
										},
										[]any{alSym("call"), "rt_w2p_copy_capture", alSym("fn"), alSym("tc")},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("cap_b"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("call-void"), "rt_w2p_sbin_release_all_tc", alSym("tc"), 1},
												[]any{alSym("call-void"), "rt_w1s_fut_weak_release_all", alSym("tc"), 0},
												[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", alSym("tc")},
												[]any{alSym("call-void"), "rt_w1s_fut_weak_unmap_tab", alSym("tc")},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("ns0"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 16},
														},
														[]any{
															alSym("rb0"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 120},
														},
														[]any{
															alSym("rc0"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 136},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("ns0"), 0},
														[]any{alSym("sys-void"), alSym("munmap"), alSym("ns0"), alSym("nsz")},
													},
													[]any{
														alSym("if"),
														[]any{alSym("and"), []any{alSym("!="), alSym("rb0"), 0}, []any{alSym(">"), alSym("rc0"), 0}},
														[]any{alSym("sys-void"), alSym("munmap"), alSym("rb0"), []any{alSym("shl"), alSym("rc0"), 3}},
													},
												},
												[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
												[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 2097152},
												[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("amsg")},
												[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_msg_err"}},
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
											alSym("let"),
											[]any{[]any{alSym("ap"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("act")}}},
											[]any{alSym("memset"), alSym("ap"), []any{alSym("trunc"), alSym("i8"), 0}, 120},
											[]any{alSym("store"), alSym("i64"), alSym("ap"), 0, alSym("lid")},
											[]any{alSym("store-rel"), alSym("i64"), alSym("ap"), 40, 1},
											[]any{alSym("store"), alSym("i64"), alSym("ap"), 64, alSym("stk")},
											[]any{alSym("store"), alSym("i64"), alSym("ap"), 72, 2097152},
											[]any{alSym("store"), alSym("val"), alSym("ap"), 80, alSym("c_fn")},
											[]any{alSym("store"), alSym("i64"), alSym("ap"), 88, alSym("amsg")},
											[]any{alSym("store"), alSym("i64"), alSym("ap"), 96, alSym("cap_b")},
											[]any{alSym("store"), alSym("i64"), alSym("ap"), 104, alSym("cap_bump")},
											[]any{alSym("store"), alSym("i64"), alSym("ap"), 112, alSym("cap_e")},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{alSym("alk"), alSym("i64"), []any{alSym("sym-addr"), "rt_actor_lock"}},
												[]any{alSym("bkt"), alSym("i64"), []any{alSym("and"), alSym("lid"), 1023}},
												[]any{
													alSym("slot"),
													alSym("ptr"),
													[]any{
														alSym("i64->ptr"),
														[]any{
															alSym("+"),
															[]any{alSym("sym-addr"), "rt_actor_buckets"},
															[]any{alSym("shl"), alSym("bkt"), 3},
														},
													},
												},
											},
											[]any{alSym("call-void"), "rt_spin_lock", alSym("alk")},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("act")},
												8,
												[]any{alSym("load"), alSym("i64"), alSym("slot"), 0},
											},
											[]any{alSym("store-rel"), alSym("i64"), alSym("slot"), 0, alSym("act")},
											[]any{alSym("call-void"), "rt_spin_unlock", alSym("alk")},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("tid"),
													alSym("i64"),
													[]any{
														alSym("call"),
														"rt_pal_spawn_thread",
														[]any{alSym("sym-addr"), "rt_w2p_actor_child_entry"},
														alSym("act"),
														alSym("stk"),
														2097152,
														alSym("tc"),
														1,
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("u>"), alSym("tid"), -4096},
												[]any{
													alSym("progn"),
													[]any{alSym("call-void"), "rt_w2p_actor_unlink", alSym("act")},
													[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40, 0},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("lcur"),
																alSym("i64"),
																[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 1},
															},
														},
														[]any{
															alSym("while"),
															[]any{alSym("and"), []any{alSym("!="), alSym("lcur"), 0}, []any{alSym("!="), alSym("lcur"), 1}},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("nxt"),
																		alSym("i64"),
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lcur")}, 0},
																	},
																},
																[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("lcur")},
																[]any{alSym("set!"), alSym("lcur"), alSym("nxt")},
															},
														},
													},
													[]any{alSym("call-void"), "rt_w2p_sbin_release_all_tc", alSym("tc"), 1},
													[]any{alSym("call-void"), "rt_w1s_fut_weak_release_all", alSym("tc"), 0},
													[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", alSym("tc")},
													[]any{alSym("call-void"), "rt_w1s_fut_weak_unmap_tab", alSym("tc")},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("ns0"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 16},
															},
															[]any{
																alSym("rb0"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 120},
															},
															[]any{
																alSym("rc0"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 136},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("ns0"), 0},
															[]any{alSym("sys-void"), alSym("munmap"), alSym("ns0"), alSym("nsz")},
														},
														[]any{
															alSym("if"),
															[]any{alSym("and"), []any{alSym("!="), alSym("rb0"), 0}, []any{alSym(">"), alSym("rc0"), 0}},
															[]any{alSym("sys-void"), alSym("munmap"), alSym("rb0"), []any{alSym("shl"), alSym("rc0"), 3}},
														},
													},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
													[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 2097152},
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
													[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("amsg")},
													[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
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
														alSym("raw"),
														alSym("i64"),
														[]any{
															alSym("or"),
															[]any{alSym("shl"), alSym("nid"), 32},
															[]any{alSym("and"), alSym("lid"), 4294967295},
														},
													},
													[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 16}},
												},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0, 4168},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 8, alSym("raw")},
												[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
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
			"rt_w2p_sb_cap_err_val",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("call-void"), "rt_sb_cap_err"},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_err_type_val",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("call-void"), "rt_err_type"},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_send_remote",
			[]any{
				[]any{alSym("raw_pid"), alSym("i64")},
				[]any{alSym("dst_node"), alSym("i64")},
				[]any{alSym("msg"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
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
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_net_err"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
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
						[]any{alSym("hdr"), alSym("ptr"), []any{alSym("alloca"), 16}},
						[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("now"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("enc")},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_net_err"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("dl"), alSym("i64"), []any{alSym("+"), alSym("now"), 999999999}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("call"), "rt_w2p_tcp_lock_until", []any{alSym("+"), alSym("peer"), 16}, alSym("dl")},
								0,
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("enc")},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_net_err"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("fd"),
									alSym("i64"),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("fd"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_spin_unlock", []any{alSym("+"), alSym("peer"), 16}},
									[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("enc")},
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_net_err"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("hdr"),
								0,
								[]any{alSym("trunc"), alSym("i32"), alSym("plen")},
							},
							[]any{alSym("store"), alSym("i64"), alSym("hdr"), 4, alSym("raw_pid")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("ok1"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_w2p_tcp_write_until",
											alSym("fd"),
											[]any{alSym("ptr->i64"), alSym("hdr")},
											12,
											alSym("dl"),
										},
									},
									[]any{
										alSym("ok2"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("ok1"), 0},
											[]any{
												alSym("call"),
												"rt_w2p_tcp_write_until",
												alSym("fd"),
												[]any{alSym("+"), alSym("enc"), 24},
												alSym("plen"),
												alSym("dl"),
											},
											-1,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("ok2"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 8, -1},
										[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
										[]any{alSym("call-void"), "rt_spin_unlock", []any{alSym("+"), alSym("peer"), 16}},
										[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("enc")},
										[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_net_err"}},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{alSym("call-void"), "rt_spin_unlock", []any{alSym("+"), alSym("peer"), 16}},
								[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("enc")},
								[]any{alSym("ret"), alSym("msg")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_send",
			[]any{[]any{alSym("pid"), alSym("val")}, []any{alSym("msg"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("tc-load"), alSym("caps-mask")}, 32}, 0},
				},
				[]any{alSym("tailcall"), "rt_w2p_sb_cap_err_val"},
			},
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
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_not_pid"}},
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
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 264}},
								0,
							},
							0,
						},
						[]any{alSym("call"), "rt_w2p_actor_ensure_self"},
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
								"rt_w2p_send_remote",
								alSym("raw_pid"),
								alSym("dst_node"),
								alSym("msg"),
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("mw"), alSym("i64"), []any{alSym("val->i64"), alSym("msg")}},
								[]any{alSym("is_fx"), alSym("b1"), []any{alSym("=="), []any{alSym("and"), alSym("mw"), 7}, 0}},
								[]any{alSym("is_nil"), alSym("b1"), []any{alSym("=="), alSym("mw"), 7}},
								[]any{
									alSym("is_t"),
									alSym("b1"),
									[]any{alSym("=="), alSym("mw"), []any{alSym("val->i64"), []any{alSym("true")}}},
								},
								[]any{alSym("enc"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), alSym("is_fx"), alSym("is_nil"), alSym("is_t")},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("enc"), []any{alSym("call"), "rt_w2p_msg_alloc", 0}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("enc"), 0},
										[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), []any{nil}}},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("enc")},
										16,
										[]any{
											alSym("if"),
											alSym("is_t"),
											[]any{alSym("or"), []any{alSym("shl"), 1, 59}, 1},
											[]any{alSym("shl"), 1, 59},
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("enc")},
										24,
										[]any{alSym("if"), alSym("is_t"), 0, alSym("mw")},
									},
								},
								[]any{alSym("set!"), alSym("enc"), []any{alSym("call"), "rt_wire_encode", alSym("msg"), 256}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("act"),
										alSym("i64"),
										[]any{alSym("call"), "rt_w2p_actor_lookup", alSym("dst_local")},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("=="), alSym("act"), 0},
										[]any{
											alSym("=="),
											[]any{alSym("call"), "rt_w2p_actor_send_if_alive", alSym("act"), alSym("enc")},
											0,
										},
									},
									[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("enc")},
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
			"rt_w2p_recv_mbox_impl",
			[]any{[]any{alSym("dl_ns"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val"), alSym("i64")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tc0"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 69720}},
							0,
						},
						0,
					},
					[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", alSym("tc0")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("act"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc0"), 264}},
								0,
							},
						},
						[]any{alSym("ts_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("act"), 0},
						[]any{alSym("set!"), alSym("act"), []any{alSym("call"), "rt_w2p_actor_ensure_self"}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("ap"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("act")}},
								[]any{alSym("m"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ap"), 24}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("m"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("load-acq"), alSym("i64"), alSym("ap"), 16}, 0},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("raw"), alSym("i64"), []any{alSym("xchg"), alSym("i64"), alSym("ap"), 16, 0}}},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("raw"), 0},
												[]any{
													alSym("if"),
													[]any{
														alSym("=="),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("raw")}, 0},
														0,
													},
													[]any{alSym("set!"), alSym("m"), alSym("raw")},
													[]any{
														alSym("let"),
														[]any{[]any{alSym("rev"), alSym("i64"), 0}, []any{alSym("c"), alSym("i64"), alSym("raw")}},
														[]any{
															alSym("while"),
															[]any{alSym("!="), alSym("c"), 0},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("nx"),
																		alSym("i64"),
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 0},
																	},
																},
																[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 0, alSym("rev")},
																[]any{alSym("set!"), alSym("rev"), alSym("c")},
																[]any{alSym("set!"), alSym("c"), alSym("nx")},
															},
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															alSym("ap"),
															24,
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rev")}, 0},
														},
														[]any{alSym("set!"), alSym("m"), alSym("rev")},
													},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("m"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("if"), []any{alSym("=="), alSym("dl_ns"), 0}, []any{alSym("ret"), []any{nil}, 0}},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("s1"),
														alSym("i64"),
														[]any{alSym("+"), []any{alSym("xadd"), alSym("i64"), alSym("ap"), 32, 1}, 1},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), []any{alSym("load-acq"), alSym("i64"), alSym("ap"), 16}, 0},
													[]any{
														alSym("progn"),
														[]any{alSym("xadd"), alSym("i64"), alSym("ap"), 32, -1},
														[]any{alSym("continue")},
													},
												},
												[]any{
													alSym("impl"),
													[]any{alSym("static"), []any{alSym("progn")}},
													[]any{
														alSym("linux"),
														[]any{
															alSym("if"),
															[]any{
																alSym("!="),
																[]any{
																	alSym("load-acq"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
																	0,
																},
																0,
															},
															[]any{
																alSym("progn"),
																[]any{alSym("xadd"), alSym("i64"), alSym("ap"), 32, -1},
																[]any{alSym("call-void"), "rt_lib_stop_check"},
																[]any{alSym("ret"), []any{nil}, 0},
															},
														},
													},
													[]any{
														alSym("apple"),
														[]any{
															alSym("if"),
															[]any{
																alSym("!="),
																[]any{
																	alSym("load-acq"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
																	0,
																},
																0,
															},
															[]any{
																alSym("progn"),
																[]any{alSym("xadd"), alSym("i64"), alSym("ap"), 32, -1},
																[]any{alSym("call-void"), "rt_lib_stop_check"},
																[]any{alSym("ret"), []any{nil}, 0},
															},
														},
													},
													[]any{
														alSym("android"),
														[]any{
															alSym("if"),
															[]any{
																alSym("!="),
																[]any{
																	alSym("load-acq"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
																	0,
																},
																0,
															},
															[]any{
																alSym("progn"),
																[]any{alSym("xadd"), alSym("i64"), alSym("ap"), 32, -1},
																[]any{alSym("call-void"), "rt_lib_stop_check"},
																[]any{alSym("ret"), []any{nil}, 0},
															},
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym(">"), alSym("dl_ns"), 0},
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
															[]any{
																alSym("progn"),
																[]any{alSym("xadd"), alSym("i64"), alSym("ap"), 32, -1},
																[]any{alSym("ret"), []any{nil}, 0},
															},
														},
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
																[]any{alSym("+"), alSym("act"), 32},
																128,
																[]any{alSym("and"), alSym("s1"), 4294967295},
																alSym("ts_i"),
																0,
																0,
															},
														},
													},
													[]any{
														alSym("sys-void"),
														alSym("futex"),
														[]any{alSym("+"), alSym("act"), 32},
														128,
														[]any{alSym("and"), alSym("s1"), 4294967295},
														0,
														0,
														0,
													},
												},
												[]any{alSym("xadd"), alSym("i64"), alSym("ap"), 32, -1},
											},
											[]any{alSym("continue")},
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("ap"),
									24,
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 0},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("fl"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 16},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("fl"), []any{alSym("shl"), 1, 59}}, 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("imm"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 24},
											},
										},
										[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("m")},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 1}, 0},
											[]any{alSym("ret"), []any{alSym("true")}, 1},
											[]any{alSym("ret"), []any{alSym("i64->val"), alSym("imm")}, 1},
										},
									},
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
			"rt_b_recv",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("tc-load"), alSym("caps-mask")}, 32}, 0},
				},
				[]any{alSym("tailcall"), "rt_w2p_sb_cap_err_val"},
			},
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
				alSym("let-mv"),
				[]any{[]any{alSym("mv"), alSym("val")}, []any{alSym("ok"), alSym("i64")}},
				[]any{alSym("call"), "rt_w2p_recv_mbox_impl", -1},
				[]any{alSym("ret"), alSym("mv")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_recv_timeout",
			[]any{[]any{alSym("ms"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("tc-load"), alSym("caps-mask")}, 32}, 0},
				},
				[]any{alSym("tailcall"), "rt_w2p_sb_cap_err_val"},
			},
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
										[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w2p_sym_ok"}},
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
						[]any{alSym("dl"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("m"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("mc"),
									alSym("i64"),
									[]any{alSym("if"), []any{alSym(">"), alSym("m"), 4611686018427}, 4611686018427, alSym("m")},
								},
								[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("now"), 0},
								[]any{
									alSym("set!"),
									alSym("dl"),
									[]any{alSym("+"), alSym("now"), []any{alSym("*"), alSym("mc"), 1000000}},
								},
							},
						},
					},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("mv"), alSym("val")}, []any{alSym("ok"), alSym("i64")}},
						[]any{alSym("call"), "rt_w2p_recv_mbox_impl", alSym("dl")},
						[]any{alSym("if"), []any{alSym("=="), alSym("ok"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("mv_keep"), alSym("val"), alSym("mv")},
								[]any{
									alSym("ok_s"),
									alSym("val"),
									[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w2p_sym_ok"}},
								},
							},
							[]any{alSym("ret"), []any{alSym("call"), "rt_b_cons", alSym("ok_s"), alSym("mv_keep")}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_recv_stash_take",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("tc-load"), alSym("caps-mask")}, 32}, 0},
				},
				[]any{alSym("tailcall"), "rt_w2p_sb_cap_err_val"},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("st"), alSym("val"), []any{alSym("tc-load"), alSym("root-stash")}}},
				[]any{alSym("tc-store"), alSym("root-stash"), []any{nil}},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("val->i64"), alSym("st")}, 0},
						[]any{nil},
						alSym("st"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_recv_stash_put",
			[]any{[]any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("tc-load"), alSym("caps-mask")}, 32}, 0},
				},
				[]any{alSym("tailcall"), "rt_w2p_sb_cap_err_val"},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("val->i64"), alSym("lst")}, 7},
				[]any{
					alSym("progn"),
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("lst")}, 7}, 1},
						[]any{alSym("tailcall"), "rt_w2p_err_type_val"},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ad"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-depth")}}},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("ad"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
									[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("lst")}, 1}},
									[]any{
										alSym("a0"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 63424}},
											0,
										},
									},
									[]any{alSym("cur_hp"), alSym("i64"), []any{alSym("hp-get")}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("u>="), alSym("obj"), alSym("a0")},
										[]any{alSym("u<"), alSym("obj"), alSym("cur_hp")},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("top"),
												alSym("ptr"),
												[]any{
													alSym("i64->ptr"),
													[]any{
														alSym("+"),
														[]any{alSym("+"), alSym("tc"), 63424},
														[]any{alSym("shl"), []any{alSym("-"), alSym("ad"), 1}, 5},
													},
												},
											},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("top"),
											16,
											[]any{alSym("or"), []any{alSym("load"), alSym("i64"), alSym("top"), 16}, 1},
										},
									},
								},
							},
						},
					},
				},
			},
			[]any{alSym("tc-store"), alSym("root-stash"), alSym("lst")},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("routine"),
			"rt_b_recv_deadline",
			[]any{[]any{alSym("ms"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("tc-load"), alSym("caps-mask")}, 32}, 0},
				},
				[]any{alSym("tailcall"), "rt_w2p_sb_cap_err_val"},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wm"), alSym("i64"), []any{alSym("val->i64"), alSym("ms")}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("wm"), 7},
					[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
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
					alSym("let"),
					[]any{[]any{alSym("m"), alSym("i64"), []any{alSym("sar"), alSym("wm"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("m"), 0},
						[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("mc"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym(">"), alSym("m"), 1000000000}, 1000000000, alSym("m")},
							},
							[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("now"), 0},
							[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("dl"),
									alSym("i64"),
									[]any{alSym("+"), alSym("now"), []any{alSym("*"), alSym("mc"), 1000000}},
								},
								[]any{alSym("mx"), alSym("i64"), 1152921504606846975},
								[]any{
									alSym("clamped"),
									alSym("i64"),
									[]any{alSym("if"), []any{alSym("u>"), alSym("dl"), alSym("mx")}, alSym("mx"), alSym("dl")},
								},
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("clamped"), 3}}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_recv_mbox_raw",
			[]any{[]any{alSym("dl"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("tc-load"), alSym("caps-mask")}, 32}, 0},
				},
				[]any{alSym("tailcall"), "rt_w2p_sb_cap_err_val"},
			},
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
					[]any{alSym("call"), "rt_w2p_recv_mbox_impl", []any{alSym("sar"), alSym("wd"), 3}},
					[]any{alSym("if"), []any{alSym("=="), alSym("ok"), 0}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("mv_keep"), alSym("val"), alSym("mv")},
							[]any{
								alSym("ok_s"),
								alSym("val"),
								[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w2p_sym_ok"}},
							},
						},
						[]any{alSym("ret"), []any{alSym("call"), "rt_b_cons", alSym("ok_s"), alSym("mv_keep")}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_monitor",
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
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_not_pid"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("self_act"), alSym("i64"), []any{alSym("call"), "rt_w2p_actor_ensure_self"}},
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
							alSym("let"),
							[]any{
								[]any{
									alSym("target"),
									alSym("i64"),
									[]any{alSym("call"), "rt_w2p_actor_lookup", alSym("dst_local")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("target"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("mn"), alSym("i64"), []any{alSym("call"), "rt_w2p_mon_alloc"}},
										[]any{alSym("mlk"), alSym("i64"), []any{alSym("+"), alSym("target"), 48}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("mn"), 0},
										[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), []any{nil}}},
									},
									[]any{alSym("call-void"), "rt_spin_lock", alSym("mlk")},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 40},
											0,
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("mn")},
												0,
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("self_act")}, 0},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("mn")},
												8,
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 56},
											},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 56, alSym("mn")},
											[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
											[]any{alSym("ret"), []any{alSym("true")}},
										},
									},
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
									[]any{alSym("call-void"), "rt_w2p_mon_free", alSym("mn")},
								},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("np"),
								alSym("val"),
								[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w2p_sym_noproc"}},
							},
							[]any{
								alSym("dn"),
								alSym("val"),
								[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "rt_d_w2p_sym_down"}},
							},
							[]any{
								alSym("msg_val"),
								alSym("val"),
								[]any{
									alSym("call"),
									"rt_b_cons",
									alSym("dn"),
									[]any{
										alSym("call"),
										"rt_b_cons",
										alSym("pid"),
										[]any{alSym("call"), "rt_b_cons", alSym("np"), []any{nil}},
									},
								},
							},
							[]any{alSym("enc"), alSym("i64"), []any{alSym("call"), "rt_wire_encode", alSym("msg_val"), 0}},
						},
						[]any{alSym("call-void"), "rt_w2p_actor_push_msg", alSym("self_act"), alSym("enc")},
						[]any{alSym("ret"), []any{alSym("true")}},
					},
				},
			},
		},
	}
}

// Returns Wave 2 Parallel distributed TCP actor transport: node-listen, node-connect,
// ALIEN_NODE_COOKIE ALNODE02 HMAC-SHA256 mutual auth handshake, and framed wire dispatch.
func xaAirRtW2pTcpRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_env_get",
			[]any{[]any{alSym("key_ptr"), alSym("i64")}, []any{alSym("key_len"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("ep"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_envp"}},
							0,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("ep"), 0}, []any{alSym("ret"), 0, 0}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ent"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 0},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("ent"), 0}, []any{alSym("ret"), 0, 0}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("match"), alSym("i64"), 1}, []any{alSym("i"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("key_len")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("ce"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("ent")}, alSym("i")},
											},
										},
										[]any{
											alSym("ck"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("key_ptr")}, alSym("i")},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("=="), alSym("ce"), 0},
											[]any{alSym("!="), alSym("ce"), alSym("ck")},
										},
										[]any{alSym("progn"), []any{alSym("set!"), alSym("match"), 0}, []any{alSym("break")}},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("match"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("vptr"), alSym("i64"), []any{alSym("+"), alSym("ent"), alSym("key_len")}},
										[]any{alSym("vlen"), alSym("i64"), 0},
									},
									[]any{
										alSym("while"),
										[]any{
											alSym("!="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("vptr")}, alSym("vlen")},
											},
											0,
										},
										[]any{alSym("set!"), alSym("vlen"), []any{alSym("+"), alSym("vlen"), 1}},
									},
									[]any{alSym("ret"), alSym("vptr"), alSym("vlen")},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("ep"), []any{alSym("+"), alSym("ep"), 8}},
				},
				[]any{alSym("ret"), 0, 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_cookie_get",
			nil,
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("vp"), alSym("i64")}, []any{alSym("vl"), alSym("i64")}},
				[]any{
					alSym("call"),
					"rt_w2p_env_get",
					[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_env_cookie"}},
					18,
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("vp"), 0},
						[]any{alSym("<"), alSym("vl"), 16},
						[]any{alSym(">"), alSym("vl"), 256},
					},
					[]any{alSym("ret"), 0, 0},
				},
				[]any{alSym("ret"), alSym("vp"), alSym("vl")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_parse_ipv4",
			[]any{[]any{alSym("s_ptr"), alSym("i64")}, []any{alSym("slen"), alSym("i64")}},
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
							[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_localhost"}},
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
					[]any{alSym("if"), []any{alSym("!="), alSym("eq_p"), 0}, []any{alSym("ret"), 16777343}},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("out"), alSym("i64"), 0},
					[]any{alSym("shift"), alSym("i64"), 0},
					[]any{alSym("pos"), alSym("i64"), 0},
					[]any{alSym("oct"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("oct"), 4},
					[]any{alSym("if"), []any{alSym(">="), alSym("pos"), alSym("slen")}, []any{alSym("ret"), -1}},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("d0"),
								alSym("i64"),
								[]any{
									alSym("-"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("s_ptr")}, alSym("pos")},
									},
									48,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<"), alSym("d0"), 0}, []any{alSym(">"), alSym("d0"), 9}},
							[]any{alSym("ret"), -1},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("val_o"), alSym("i64"), alSym("d0")}},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("pos"), alSym("slen")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("d"),
											alSym("i64"),
											[]any{
												alSym("-"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("s_ptr")}, alSym("pos")},
												},
												48,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("<"), alSym("d"), 0}, []any{alSym(">"), alSym("d"), 9}},
										[]any{alSym("break")},
									},
									[]any{
										alSym("set!"),
										alSym("val_o"),
										[]any{alSym("+"), []any{alSym("*"), alSym("val_o"), 10}, alSym("d")},
									},
									[]any{alSym("if"), []any{alSym(">"), alSym("val_o"), 255}, []any{alSym("ret"), -1}},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
								},
							},
							[]any{
								alSym("set!"),
								alSym("out"),
								[]any{alSym("or"), alSym("out"), []any{alSym("shl"), alSym("val_o"), alSym("shift")}},
							},
							[]any{alSym("set!"), alSym("shift"), []any{alSym("+"), alSym("shift"), 8}},
							[]any{alSym("set!"), alSym("oct"), []any{alSym("+"), alSym("oct"), 1}},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("oct"), 4},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym(">="), alSym("pos"), alSym("slen")},
											[]any{
												alSym("!="),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("s_ptr")}, alSym("pos")},
												},
												46,
											},
										},
										[]any{alSym("ret"), -1},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
								},
							},
						},
					},
				},
				[]any{alSym("if"), []any{alSym("!="), alSym("pos"), alSym("slen")}, []any{alSym("ret"), -1}},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_bind_addr",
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
					[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_env_bind"}},
					16,
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("vp"), 0}, []any{alSym("=="), alSym("vl"), 0}},
					[]any{alSym("ret"), 16777343},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("ip"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w2p_parse_ipv4", alSym("vp"), alSym("vl")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("ip"), 0},
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_bind"}},
					},
					[]any{alSym("ret"), alSym("ip")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_hmac_sha256_raw",
			[]any{
				[]any{alSym("k_ptr"), alSym("i64")},
				[]any{alSym("k_len"), alSym("i64")},
				[]any{alSym("m_ptr"), alSym("i64")},
				[]any{alSym("m_len"), alSym("i64")},
				[]any{alSym("out32"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("tailcall"),
				"rt_hmac_sha256_raw",
				alSym("k_ptr"),
				alSym("k_len"),
				alSym("m_ptr"),
				alSym("m_len"),
				alSym("out32"),
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_mac",
			[]any{
				[]any{alSym("lbl8_ptr"), alSym("i64")},
				[]any{alSym("n1_ptr"), alSym("i64")},
				[]any{alSym("n2_ptr"), alSym("i64")},
				[]any{alSym("out32"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("ck_p"), alSym("i64")}, []any{alSym("ck_l"), alSym("i64")}},
				[]any{alSym("call"), "rt_w2p_cookie_get"},
				[]any{alSym("if"), []any{alSym("=="), alSym("ck_p"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 72}}},
					[]any{alSym("memcpy"), alSym("buf"), []any{alSym("i64->ptr"), alSym("lbl8_ptr")}, 8},
					[]any{
						alSym("memcpy"),
						[]any{alSym("ptr+"), alSym("buf"), 8},
						[]any{alSym("i64->ptr"), alSym("n1_ptr")},
						32,
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("ptr+"), alSym("buf"), 40},
						[]any{alSym("i64->ptr"), alSym("n2_ptr")},
						32,
					},
					[]any{
						alSym("call-void"),
						"rt_w2p_hmac_sha256_raw",
						alSym("ck_p"),
						alSym("ck_l"),
						[]any{alSym("ptr->i64"), alSym("buf")},
						72,
						alSym("out32"),
					},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_ct_eq",
			[]any{
				[]any{alSym("a"), alSym("i64")},
				[]any{alSym("b"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("acc"), alSym("i64"), 0}, []any{alSym("i"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("set!"),
						alSym("acc"),
						[]any{
							alSym("or"),
							alSym("acc"),
							[]any{
								alSym("xor"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("a")}, alSym("i")},
								},
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("b")}, alSym("i")},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), []any{alSym("if"), []any{alSym("=="), alSym("acc"), 0}, 1, 0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_hs_reg",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("slots"), alSym("i64"), []any{alSym("sym-addr"), "rt_hs_slots"}},
					[]any{alSym("v"), alSym("i64"), []any{alSym("+"), alSym("fd"), 1}},
					[]any{alSym("e_bit"), alSym("i64"), []any{alSym("shl"), 1, 40}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("i"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), 32},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("sp"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("slots"), []any{alSym("shl"), alSym("i"), 3}}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}, 0},
									[]any{
										alSym("let-mv"),
										[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
										[]any{alSym("cas"), alSym("i64"), alSym("sp"), 0, 0, alSym("v")},
										[]any{alSym("if"), alSym("ok"), []any{alSym("ret"), 1}},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("start"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("xadd"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_hs_next"}},
										0,
										1,
									},
									31,
								},
							},
							[]any{alSym("d"), alSym("i64"), 0},
							[]any{alSym("ev_done"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("d"), 32},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("idx"),
										alSym("i64"),
										[]any{alSym("and"), []any{alSym("+"), alSym("start"), alSym("d")}, 31},
									},
									[]any{
										alSym("sp"),
										alSym("ptr"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), alSym("slots"), []any{alSym("shl"), alSym("idx"), 3}},
										},
									},
									[]any{alSym("cur"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("cur"), 0},
										[]any{alSym("u<"), alSym("cur"), alSym("e_bit")},
									},
									[]any{
										alSym("let-mv"),
										[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
										[]any{
											alSym("cas"),
											alSym("i64"),
											alSym("sp"),
											0,
											alSym("cur"),
											[]any{alSym("or"), alSym("cur"), alSym("e_bit")},
										},
										[]any{
											alSym("if"),
											alSym("ok"),
											[]any{
												alSym("progn"),
												[]any{alSym("sys-void"), alSym("shutdown"), []any{alSym("-"), alSym("cur"), 1}, 2},
												[]any{
													alSym("store-rel"),
													alSym("i64"),
													alSym("sp"),
													0,
													[]any{alSym("or"), alSym("cur"), []any{alSym("shl"), 1, 41}},
												},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("wt"), alSym("i64"), 0}},
													[]any{
														alSym("while"),
														[]any{
															alSym("and"),
															[]any{alSym("<"), alSym("wt"), 100000},
															[]any{alSym("!="), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}, 0},
														},
														[]any{alSym("sys-void"), alSym("sched_yield")},
														[]any{alSym("set!"), alSym("wt"), []any{alSym("+"), alSym("wt"), 1}},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}, 0},
													[]any{
														alSym("let-mv"),
														[]any{[]any{alSym("o2"), alSym("i64")}, []any{alSym("ok2"), alSym("b1")}},
														[]any{alSym("cas"), alSym("i64"), alSym("sp"), 0, 0, alSym("v")},
														[]any{alSym("if"), alSym("ok2"), []any{alSym("ret"), 1}},
													},
												},
												[]any{alSym("set!"), alSym("ev_done"), 1},
												[]any{alSym("break")},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("+"), alSym("d"), 1}},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("ev_done"), 0}, []any{alSym("ret"), 0}},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_hs_rel",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("slots"), alSym("i64"), []any{alSym("sym-addr"), "rt_hs_slots"}},
					[]any{alSym("v"), alSym("i64"), []any{alSym("+"), alSym("fd"), 1}},
					[]any{alSym("e_bit"), alSym("i64"), []any{alSym("shl"), 1, 40}},
					[]any{alSym("d_bit"), alSym("i64"), []any{alSym("shl"), 1, 41}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), 32},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("sp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("slots"), []any{alSym("shl"), alSym("i"), 3}}},
							},
							[]any{alSym("cur"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("cur"), alSym("v")},
								[]any{alSym("=="), alSym("cur"), []any{alSym("or"), alSym("v"), alSym("e_bit")}},
								[]any{alSym("=="), alSym("cur"), []any{alSym("or"), alSym("v"), alSym("d_bit")}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("=="), 1, 1},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("cur"), alSym("v")},
									[]any{
										alSym("let-mv"),
										[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
										[]any{alSym("cas"), alSym("i64"), alSym("sp"), 0, alSym("v"), 0},
										[]any{alSym("if"), alSym("ok"), []any{alSym("ret"), 1}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("cur"), alSym("e_bit")}, 0},
									[]any{alSym("progn"), []any{alSym("sys-void"), alSym("sched_yield")}, []any{alSym("continue")}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("cur"), alSym("d_bit")}, 0},
									[]any{
										alSym("progn"),
										[]any{alSym("store-rel"), alSym("i64"), alSym("sp"), 0, 0},
										[]any{alSym("ret"), 0},
									},
								},
								[]any{alSym("ret"), 0},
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
			"rt_w2p_cpend_claim",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tbl"), alSym("i64"), []any{alSym("sym-addr"), "rt_conn_pend"}},
					[]any{
						alSym("s0"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{
								alSym("xadd"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cpend_next"}},
								0,
								1,
							},
							255,
						},
					},
					[]any{
						alSym("idx"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("=="), alSym("s0"), 0}, 1, alSym("s0")},
					},
					[]any{alSym("d"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("d"), 255},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("sp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tbl"), []any{alSym("shl"), alSym("idx"), 3}}},
							},
							[]any{alSym("cur"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("shr"), alSym("cur"), 62}, 1}, 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("ng"),
										alSym("i64"),
										[]any{alSym("and"), []any{alSym("+"), []any{alSym("shr"), alSym("cur"), 48}, 1}, 8191},
									},
									[]any{
										alSym("nv"),
										alSym("i64"),
										[]any{alSym("or"), []any{alSym("shl"), alSym("ng"), 48}, []any{alSym("shl"), 1, 62}},
									},
								},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
									[]any{alSym("cas"), alSym("i64"), alSym("sp"), 0, alSym("cur"), alSym("nv")},
									[]any{
										alSym("if"),
										alSym("ok"),
										[]any{alSym("ret"), []any{alSym("or"), []any{alSym("shl"), alSym("ng"), 8}, alSym("idx")}},
									},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 1}},
					[]any{alSym("if"), []any{alSym(">="), alSym("idx"), 256}, []any{alSym("set!"), alSym("idx"), 1}},
					[]any{alSym("set!"), alSym("d"), []any{alSym("+"), alSym("d"), 1}},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_read_exact",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("off"), alSym("i64"), 0},
					[]any{alSym("pfd"), alSym("ptr"), []any{alSym("alloca"), 8}},
					[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("apfd"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
					[]any{alSym("ats"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("off"), alSym("n")},
					[]any{
						alSym("impl"),
						[]any{alSym("static"), []any{alSym("progn")}},
						[]any{
							alSym("linux"),
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
										0,
									},
									0,
								},
								[]any{alSym("ret"), 0},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("pfd"),
								0,
								[]any{alSym("trunc"), alSym("i32"), alSym("fd")},
							},
							[]any{alSym("store"), alSym("i16"), alSym("pfd"), 4, []any{alSym("trunc"), alSym("i16"), 1}},
							[]any{alSym("store"), alSym("i16"), alSym("pfd"), 6, []any{alSym("trunc"), alSym("i16"), 0}},
							[]any{alSym("store"), alSym("i64"), alSym("ts"), 0, 0},
							[]any{alSym("store"), alSym("i64"), alSym("ts"), 8, 100000000},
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
									[]any{alSym("or"), []any{alSym("=="), alSym("prc"), 0}, []any{alSym("=="), alSym("prc"), -4}},
									[]any{alSym("continue")},
								},
							},
						},
						[]any{
							alSym("android"),
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
										0,
									},
									0,
								},
								[]any{alSym("ret"), 0},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("pfd"),
								0,
								[]any{alSym("trunc"), alSym("i32"), alSym("fd")},
							},
							[]any{alSym("store"), alSym("i16"), alSym("pfd"), 4, []any{alSym("trunc"), alSym("i16"), 1}},
							[]any{alSym("store"), alSym("i16"), alSym("pfd"), 6, []any{alSym("trunc"), alSym("i16"), 0}},
							[]any{alSym("store"), alSym("i64"), alSym("ts"), 0, 0},
							[]any{alSym("store"), alSym("i64"), alSym("ts"), 8, 100000000},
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
									[]any{alSym("or"), []any{alSym("=="), alSym("prc"), 0}, []any{alSym("=="), alSym("prc"), -4}},
									[]any{alSym("continue")},
								},
							},
						},
						[]any{
							alSym("apple"),
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
										0,
									},
									0,
								},
								[]any{alSym("ret"), 0},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("apfd")},
								0,
								[]any{alSym("trunc"), alSym("i32"), alSym("fd")},
							},
							[]any{
								alSym("store"),
								alSym("i16"),
								[]any{alSym("i64->ptr"), alSym("apfd")},
								4,
								[]any{alSym("trunc"), alSym("i16"), 1},
							},
							[]any{
								alSym("store"),
								alSym("i16"),
								[]any{alSym("i64->ptr"), alSym("apfd")},
								6,
								[]any{alSym("trunc"), alSym("i16"), 0},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ats")}, 0, 0},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ats")}, 8, 100000000},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("prc"),
										alSym("i64"),
										[]any{alSym("sys"), alSym("ppoll"), alSym("apfd"), 1, alSym("ats"), 0, 8},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("=="), alSym("prc"), 0}, []any{alSym("=="), alSym("prc"), -4}},
									[]any{alSym("continue")},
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
								[]any{
									alSym("sys"),
									alSym("read"),
									alSym("fd"),
									[]any{alSym("+"), alSym("buf"), alSym("off")},
									[]any{alSym("-"), alSym("n"), alSym("off")},
								},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
						[]any{alSym("if"), []any{alSym("<="), alSym("rc"), 0}, []any{alSym("ret"), 0}},
						[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
					},
				},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_tcp_write_until",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("cnt"), alSym("i64")},
				[]any{alSym("dl_ns"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("off"), alSym("i64"), 0},
					[]any{alSym("pfd"), alSym("ptr"), []any{alSym("alloca"), 8}},
					[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("off"), alSym("cnt")},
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
									[]any{alSym("-"), alSym("cnt"), alSym("off")},
									16448,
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
								[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
								[]any{alSym("continue")},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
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
								[]any{alSym("ret"), -1},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("dl_ns"), alSym("now")}}},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("ts"),
									0,
									[]any{alSym("udiv"), alSym("rem"), 1000000000},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("ts"),
									8,
									[]any{alSym("urem"), alSym("rem"), 1000000000},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									alSym("pfd"),
									0,
									[]any{alSym("trunc"), alSym("i32"), alSym("fd")},
								},
								[]any{alSym("store"), alSym("i16"), alSym("pfd"), 4, []any{alSym("trunc"), alSym("i16"), 4}},
								[]any{alSym("store"), alSym("i16"), alSym("pfd"), 6, []any{alSym("trunc"), alSym("i16"), 0}},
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
									[]any{alSym("if"), []any{alSym("=="), alSym("prc"), -4}, []any{alSym("continue")}},
									[]any{alSym("if"), []any{alSym("<="), alSym("prc"), 0}, []any{alSym("ret"), -1}},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("rev"),
												alSym("i64"),
												[]any{
													alSym("and"),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("pfd"), 6}},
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
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_tcp_lock_until",
			[]any{[]any{alSym("lock_ptr"), alSym("i64")}, []any{alSym("dl_ns"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("lock_ptr")}},
					[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("load-acq"), alSym("i64"), alSym("lp"), 0}, 0},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
							[]any{alSym("cas"), alSym("i64"), alSym("lp"), 0, 0, 1},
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
						[]any{alSym("store"), alSym("i64"), alSym("ts"), 0, 0},
						[]any{alSym("store"), alSym("i64"), alSym("ts"), 8, 100000},
						[]any{alSym("sys-void"), alSym("nanosleep"), []any{alSym("ptr->i64"), alSym("ts")}, 0},
					},
				},
				[]any{alSym("ret"), -1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_nsec_server_hs",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tv"), alSym("ptr"), []any{alSym("alloca"), 16}}},
				[]any{alSym("store"), alSym("i64"), alSym("tv"), 0, 5},
				[]any{alSym("store"), alSym("i64"), alSym("tv"), 8, 0},
				[]any{
					alSym("if"),
					[]any{
						alSym("<"),
						[]any{
							alSym("sys"),
							alSym("setsockopt"),
							alSym("fd"),
							1,
							20,
							[]any{alSym("ptr->i64"), alSym("tv")},
							16,
						},
						0,
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("ck_p"), alSym("i64")}, []any{alSym("ck_l"), alSym("i64")}},
					[]any{alSym("call"), "rt_w2p_cookie_get"},
					[]any{alSym("if"), []any{alSym("=="), alSym("ck_p"), 0}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("sbuf"), alSym("ptr"), []any{alSym("alloca"), 40}},
						[]any{
							alSym("ns_p"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("sbuf")}, 8},
						},
						[]any{alSym("cbuf"), alSym("ptr"), []any{alSym("alloca"), 64}},
						[]any{alSym("nc_p"), alSym("i64"), []any{alSym("ptr->i64"), alSym("cbuf")}},
						[]any{alSym("cmac_p"), alSym("i64"), []any{alSym("+"), alSym("nc_p"), 32}},
						[]any{alSym("exp_p"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}},
						[]any{alSym("smac_p"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}},
					},
					[]any{
						alSym("memcpy"),
						alSym("sbuf"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_nsec_magic"}}},
						8,
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("sys"), alSym("getrandom"), alSym("ns_p"), 32, 0}, 32},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wn1"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
						[]any{alSym("if"), []any{alSym("<"), alSym("wn1"), 0}, []any{alSym("ret"), 0}},
						[]any{
							alSym("if"),
							[]any{
								alSym("<"),
								[]any{
									alSym("call"),
									"rt_w2p_tcp_write_until",
									alSym("fd"),
									[]any{alSym("ptr->i64"), alSym("sbuf")},
									40,
									[]any{alSym("+"), alSym("wn1"), 5000000000},
								},
								0,
							},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("rrc"), alSym("i64"), -4}},
						[]any{
							alSym("while"),
							[]any{alSym("=="), alSym("rrc"), -4},
							[]any{
								alSym("set!"),
								alSym("rrc"),
								[]any{alSym("sys"), alSym("recvfrom"), alSym("fd"), alSym("nc_p"), 64, 256, 0, 0},
							},
						},
						[]any{alSym("if"), []any{alSym("!="), alSym("rrc"), 64}, []any{alSym("ret"), 0}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("call"),
								"rt_w2p_mac",
								[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_nsec_lbl_c"}},
								alSym("ns_p"),
								alSym("nc_p"),
								alSym("exp_p"),
							},
							0,
						},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("call"), "rt_w2p_ct_eq", alSym("exp_p"), alSym("cmac_p"), 32}, 0},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("call"),
								"rt_w2p_mac",
								[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_nsec_lbl_s"}},
								alSym("nc_p"),
								alSym("ns_p"),
								alSym("smac_p"),
							},
							0,
						},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("call"), "rt_w2p_hs_rel", alSym("fd")}, 0},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("cnt_p"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_tcp_conn_cnt"}},
							},
							[]any{alSym("prev"), alSym("i64"), []any{alSym("xadd"), alSym("i64"), alSym("cnt_p"), 0, 1}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>="), alSym("prev"), 128},
							[]any{
								alSym("progn"),
								[]any{alSym("xadd"), alSym("i64"), alSym("cnt_p"), 0, -1},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("wn_c"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
									[]any{
										alSym("if"),
										[]any{alSym(">="), alSym("wn_c"), 0},
										[]any{
											alSym("call"),
											"rt_w2p_tcp_write_until",
											alSym("fd"),
											[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_nsec_magic"}},
											8,
											[]any{alSym("+"), alSym("wn_c"), 5000000000},
										},
									},
								},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("wn2"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<"), alSym("wn2"), 0},
									[]any{
										alSym("<"),
										[]any{
											alSym("call"),
											"rt_w2p_tcp_write_until",
											alSym("fd"),
											alSym("smac_p"),
											32,
											[]any{alSym("+"), alSym("wn2"), 5000000000},
										},
										0,
									},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("xadd"), alSym("i64"), alSym("cnt_p"), 0, -1},
									[]any{alSym("ret"), 0},
								},
							},
						},
						[]any{alSym("store"), alSym("i64"), alSym("tv"), 0, 30},
						[]any{alSym("store"), alSym("i64"), alSym("tv"), 8, 0},
						[]any{
							alSym("if"),
							[]any{
								alSym("<"),
								[]any{
									alSym("sys"),
									alSym("setsockopt"),
									alSym("fd"),
									1,
									20,
									[]any{alSym("ptr->i64"), alSym("tv")},
									16,
								},
								0,
							},
							[]any{
								alSym("progn"),
								[]any{alSym("xadd"), alSym("i64"), alSym("cnt_p"), 0, -1},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{alSym("ret"), 1},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_nsec_client_hs",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tv"), alSym("ptr"), []any{alSym("alloca"), 16}}},
				[]any{alSym("store"), alSym("i64"), alSym("tv"), 0, 5},
				[]any{alSym("store"), alSym("i64"), alSym("tv"), 8, 0},
				[]any{
					alSym("if"),
					[]any{
						alSym("<"),
						[]any{
							alSym("sys"),
							alSym("setsockopt"),
							alSym("fd"),
							1,
							20,
							[]any{alSym("ptr->i64"), alSym("tv")},
							16,
						},
						0,
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("ck_p"), alSym("i64")}, []any{alSym("ck_l"), alSym("i64")}},
					[]any{alSym("call"), "rt_w2p_cookie_get"},
					[]any{alSym("if"), []any{alSym("=="), alSym("ck_p"), 0}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("sbuf"), alSym("ptr"), []any{alSym("alloca"), 40}},
						[]any{
							alSym("ns_p"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("sbuf")}, 8},
						},
						[]any{alSym("cbuf"), alSym("ptr"), []any{alSym("alloca"), 64}},
						[]any{alSym("nc_p"), alSym("i64"), []any{alSym("ptr->i64"), alSym("cbuf")}},
						[]any{alSym("cmac_p"), alSym("i64"), []any{alSym("+"), alSym("nc_p"), 32}},
						[]any{alSym("smac_rx"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}},
						[]any{alSym("smac_exp"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 32}}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("r1"), alSym("i64"), -4}},
						[]any{
							alSym("while"),
							[]any{alSym("=="), alSym("r1"), -4},
							[]any{
								alSym("set!"),
								alSym("r1"),
								[]any{
									alSym("sys"),
									alSym("recvfrom"),
									alSym("fd"),
									[]any{alSym("ptr->i64"), alSym("sbuf")},
									40,
									256,
									0,
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("r1"), 40},
							[]any{
								alSym("progn"),
								[]any{alSym("if"), []any{alSym("=="), alSym("r1"), 0}, []any{alSym("ret"), 2}},
								[]any{alSym("if"), []any{alSym(">"), alSym("r1"), 0}, []any{alSym("ret"), 4}},
								[]any{alSym("if"), []any{alSym("=="), alSym("r1"), -11}, []any{alSym("ret"), 3}},
								[]any{alSym("ret"), 5},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), alSym("sbuf"), 0},
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_nsec_magic"}}},
								0,
							},
						},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("sys"), alSym("getrandom"), alSym("nc_p"), 32, 0}, 32},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("call"),
								"rt_w2p_mac",
								[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_nsec_lbl_c"}},
								alSym("ns_p"),
								alSym("nc_p"),
								alSym("cmac_p"),
							},
							0,
						},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wn3"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
						[]any{alSym("if"), []any{alSym("<"), alSym("wn3"), 0}, []any{alSym("ret"), 0}},
						[]any{
							alSym("if"),
							[]any{
								alSym("<"),
								[]any{
									alSym("call"),
									"rt_w2p_tcp_write_until",
									alSym("fd"),
									alSym("nc_p"),
									64,
									[]any{alSym("+"), alSym("wn3"), 5000000000},
								},
								0,
							},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("r2"), alSym("i64"), -4}},
						[]any{
							alSym("while"),
							[]any{alSym("=="), alSym("r2"), -4},
							[]any{
								alSym("set!"),
								alSym("r2"),
								[]any{alSym("sys"), alSym("recvfrom"), alSym("fd"), alSym("smac_rx"), 32, 256, 0, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("r2"), 32},
							[]any{alSym("ret"), []any{alSym("if"), []any{alSym(">"), alSym("r2"), 0}, 2, 0}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("call"),
								"rt_w2p_mac",
								[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_nsec_lbl_s"}},
								alSym("nc_p"),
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
					[]any{alSym("store"), alSym("i64"), alSym("tv"), 0, 0},
					[]any{alSym("store"), alSym("i64"), alSym("tv"), 8, 0},
					[]any{
						alSym("if"),
						[]any{
							alSym("<"),
							[]any{
								alSym("sys"),
								alSym("setsockopt"),
								alSym("fd"),
								1,
								20,
								[]any{alSym("ptr->i64"), alSym("tv")},
								16,
							},
							0,
						},
						[]any{alSym("ret"), 0},
					},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_peer_lookup",
			[]any{[]any{alSym("nid"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("plk"), alSym("i64"), []any{alSym("sym-addr"), "rt_peer_lock"}},
					[]any{alSym("bkt"), alSym("i64"), []any{alSym("and"), alSym("nid"), 255}},
					[]any{
						alSym("bkts"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_peer_buckets"}},
					},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("plk")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("cur"),
							alSym("i64"),
							[]any{alSym("loadx"), alSym("i64"), alSym("bkts"), alSym("bkt"), 8, 0},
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
								alSym("nid"),
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
								[]any{alSym("ret"), alSym("cur")},
							},
						},
						[]any{
							alSym("set!"),
							alSym("cur"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
						},
					},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_validate_wire",
			[]any{
				[]any{alSym("cur"), alSym("i64")},
				[]any{alSym("end"), alSym("i64")},
				[]any{alSym("depth"), alSym("i64")},
				[]any{alSym("sym_bgt_ptr"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym(">="), alSym("depth"), 256},
					[]any{alSym("u>="), alSym("cur"), alSym("end")},
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sym_bgt_ptr")}},
					[]any{
						alSym("nb"),
						alSym("i64"),
						[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("bp"), 8}, 1},
					},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("nb"), 0}, []any{alSym("ret"), 0}},
				[]any{alSym("store"), alSym("i64"), alSym("bp"), 8, alSym("nb")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("op"),
						alSym("i64"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
						},
					},
				},
				[]any{alSym("set!"), alSym("cur"), []any{alSym("+"), alSym("cur"), 1}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("op"), 1},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 8}, alSym("end")},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("xv"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("sar"), []any{alSym("shl"), alSym("xv"), 3}, 3}, alSym("xv")},
								[]any{alSym("ret"), 0},
							},
							[]any{alSym("ret"), []any{alSym("+"), alSym("cur"), 8}},
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("op"), 0}, []any{alSym("ret"), alSym("cur")}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("op"), 5},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("c"), alSym("i64"), alSym("cur")},
							[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sym_bgt_ptr")}},
							[]any{alSym("d1"), alSym("i64"), []any{alSym("+"), alSym("depth"), 1}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("handled"), alSym("i64"), 0}},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("<"), alSym("d1"), 256},
										[]any{alSym("u<"), alSym("c"), alSym("end")},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("eop"),
												alSym("i64"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("c")}, 0},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("eop"), 0},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("nb1"),
														alSym("i64"),
														[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("bp"), 8}, 1},
													},
												},
												[]any{alSym("if"), []any{alSym("<"), alSym("nb1"), 0}, []any{alSym("ret"), 0}},
												[]any{alSym("store"), alSym("i64"), alSym("bp"), 8, alSym("nb1")},
												[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
												[]any{alSym("set!"), alSym("handled"), 1},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("=="), alSym("eop"), 1},
													[]any{alSym("u<="), []any{alSym("+"), alSym("c"), 9}, alSym("end")},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("nb1"),
															alSym("i64"),
															[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("bp"), 8}, 1},
														},
														[]any{
															alSym("xv"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 1},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("or"),
															[]any{alSym("<"), alSym("nb1"), 0},
															[]any{alSym("!="), []any{alSym("sar"), []any{alSym("shl"), alSym("xv"), 3}, 3}, alSym("xv")},
														},
														[]any{alSym("ret"), 0},
													},
													[]any{alSym("store"), alSym("i64"), alSym("bp"), 8, alSym("nb1")},
													[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 9}},
													[]any{alSym("set!"), alSym("handled"), 1},
												},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("handled"), 0},
									[]any{
										alSym("set!"),
										alSym("c"),
										[]any{
											alSym("call"),
											"rt_w2p_validate_wire",
											alSym("c"),
											alSym("end"),
											alSym("d1"),
											alSym("sym_bgt_ptr"),
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("c"), 0},
									[]any{alSym("u>="), alSym("c"), alSym("end")},
								},
								[]any{alSym("ret"), 0},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("c")}, 0},
									},
									5,
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("nb2"),
											alSym("i64"),
											[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("bp"), 8}, 1},
										},
									},
									[]any{alSym("if"), []any{alSym("<"), alSym("nb2"), 0}, []any{alSym("ret"), 0}},
									[]any{alSym("store"), alSym("i64"), alSym("bp"), 8, alSym("nb2")},
									[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("<"), alSym("d1"), 256},
										[]any{
											alSym("=="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("c")}, 0},
											},
											0,
										},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("nb3"),
												alSym("i64"),
												[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("bp"), 8}, 1},
											},
										},
										[]any{alSym("if"), []any{alSym("<"), alSym("nb3"), 0}, []any{alSym("ret"), 0}},
										[]any{alSym("store"), alSym("i64"), alSym("bp"), 8, alSym("nb3")},
										[]any{alSym("ret"), []any{alSym("+"), alSym("c"), 1}},
									},
									[]any{
										alSym("ret"),
										[]any{
											alSym("call"),
											"rt_w2p_validate_wire",
											alSym("c"),
											alSym("end"),
											alSym("d1"),
											alSym("sym_bgt_ptr"),
										},
									},
								},
							},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("op"), 3},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
								},
								[]any{alSym("p0"), alSym("i64"), []any{alSym("+"), alSym("cur"), 4}},
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{alSym("u>"), alSym("n"), []any{alSym("-"), alSym("end"), alSym("p0")}},
									0,
									[]any{alSym("+"), alSym("p0"), alSym("n")},
								},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("op"), 4},
					[]any{
						alSym("progn"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("bgt"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sym_bgt_ptr")}, 0},
								},
							},
							[]any{alSym("if"), []any{alSym("<="), alSym("bgt"), 0}, []any{alSym("ret"), 0}},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("sym_bgt_ptr")},
								0,
								[]any{alSym("-"), alSym("bgt"), 1},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
								},
								[]any{alSym("p0"), alSym("i64"), []any{alSym("+"), alSym("cur"), 4}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("u>"), alSym("n"), 4096},
									[]any{alSym("u>"), alSym("n"), []any{alSym("-"), alSym("end"), alSym("p0")}},
								},
								[]any{alSym("ret"), 0},
							},
							[]any{alSym("ret"), []any{alSym("+"), alSym("p0"), alSym("n")}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("op"), 6}, []any{alSym("=="), alSym("op"), 7}},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("cnt0"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
								},
								[]any{alSym("p0"), alSym("i64"), []any{alSym("+"), alSym("cur"), 4}},
								[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("end"), alSym("p0")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("op"), 7},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("mb"),
											alSym("i64"),
											[]any{
												alSym("-"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sym_bgt_ptr")}, 16},
												alSym("cnt0"),
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("<"), alSym("mb"), 0},
											[]any{alSym("u>"), alSym("cnt0"), []any{alSym("shr"), alSym("rem"), 1}},
										},
										[]any{alSym("ret"), 0},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("sym_bgt_ptr")},
										16,
										alSym("mb"),
									},
									[]any{alSym("set!"), alSym("cnt0"), []any{alSym("shl"), alSym("cnt0"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u>"), alSym("cnt0"), alSym("rem")},
										[]any{
											alSym("u>"),
											alSym("cnt0"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sym_bgt_ptr")}, 8},
										},
									},
									[]any{alSym("ret"), 0},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("c"), alSym("i64"), alSym("p0")}, []any{alSym("i"), alSym("i64"), 0}},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("cnt0")},
									[]any{
										alSym("set!"),
										alSym("c"),
										[]any{
											alSym("call"),
											"rt_w2p_validate_wire",
											alSym("c"),
											alSym("end"),
											[]any{alSym("+"), alSym("depth"), 1},
											alSym("sym_bgt_ptr"),
										},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("c"), 0}, []any{alSym("ret"), 0}},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{alSym("ret"), alSym("c")},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("op"), 8}, []any{alSym("=="), alSym("op"), 11}},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 8}, alSym("end")},
							0,
							[]any{alSym("+"), alSym("cur"), 8},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("op"), 2},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 12}, alSym("end")},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("sg"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
								},
								[]any{
									alSym("nl"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
									},
								},
								[]any{alSym("p0"), alSym("i64"), []any{alSym("+"), alSym("cur"), 12}},
								[]any{alSym("lb"), alSym("i64"), []any{alSym("shl"), alSym("nl"), 2}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("and"), []any{alSym("!="), alSym("sg"), 1}, []any{alSym("!="), alSym("sg"), -1}},
									[]any{alSym("=="), alSym("nl"), 0},
									[]any{alSym("u>"), alSym("nl"), 65536},
									[]any{alSym("u>"), alSym("lb"), []any{alSym("-"), alSym("end"), alSym("p0")}},
								},
								[]any{alSym("ret"), 0},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{
										alSym("loadx"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), alSym("p0")},
										[]any{alSym("-"), alSym("nl"), 1},
										4,
										0,
									},
									0,
								},
								[]any{alSym("ret"), 0},
							},
							[]any{alSym("ret"), []any{alSym("+"), alSym("p0"), alSym("lb")}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("op"), 12},
						[]any{alSym("=="), alSym("op"), 21},
						[]any{alSym("=="), alSym("op"), 15},
						[]any{alSym("=="), alSym("op"), 16},
						[]any{alSym("=="), alSym("op"), 17},
						[]any{alSym("=="), alSym("op"), 18},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("cnt"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
								},
								[]any{alSym("p0"), alSym("i64"), []any{alSym("+"), alSym("cur"), 4}},
								[]any{
									alSym("eb"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("=="), alSym("op"), 12}, []any{alSym("=="), alSym("op"), 21}},
										8,
										[]any{
											alSym("if"),
											[]any{alSym("or"), []any{alSym("=="), alSym("op"), 16}, []any{alSym("=="), alSym("op"), 17}},
											4,
											1,
										},
									},
								},
								[]any{
									alSym("maxc"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("=="), alSym("op"), 12}, []any{alSym("=="), alSym("op"), 21}},
										33554430,
										[]any{
											alSym("if"),
											[]any{alSym("or"), []any{alSym("=="), alSym("op"), 16}, []any{alSym("=="), alSym("op"), 17}},
											134217724,
											[]any{alSym("if"), []any{alSym("=="), alSym("op"), 15}, 67108864, 268435456},
										},
									},
								},
								[]any{alSym("db"), alSym("i64"), []any{alSym("*"), alSym("cnt"), alSym("eb")}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("u>"), alSym("cnt"), alSym("maxc")},
									[]any{alSym("u>"), alSym("db"), []any{alSym("-"), alSym("end"), alSym("p0")}},
								},
								[]any{alSym("ret"), 0},
							},
							[]any{alSym("ret"), []any{alSym("+"), alSym("p0"), alSym("db")}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("op"), 13}, []any{alSym("=="), alSym("op"), 14}},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), 4}, alSym("end")},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("nf"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
								},
							},
							[]any{alSym("if"), []any{alSym("u>"), alSym("nf"), 33554432}, []any{alSym("ret"), 0}},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_w2p_validate_wire",
											[]any{alSym("+"), alSym("cur"), 4},
											alSym("end"),
											[]any{alSym("+"), alSym("depth"), 1},
											alSym("sym_bgt_ptr"),
										},
									},
									[]any{alSym("db"), alSym("i64"), []any{alSym("shl"), alSym("nf"), 3}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("=="), alSym("c"), 0},
										[]any{alSym("u>"), alSym("db"), []any{alSym("-"), alSym("end"), alSym("c")}},
									},
									[]any{alSym("ret"), 0},
								},
								[]any{alSym("ret"), []any{alSym("+"), alSym("c"), alSym("db")}},
							},
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_tcl_reserve",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("tok"), alSym("i64")},
				[]any{alSym("plen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("ab"),
						alSym("i64"),
						[]any{alSym("and"), []any{alSym("+"), alSym("plen"), 4119}, -4096},
					},
					[]any{alSym("idx"), alSym("i64"), []any{alSym("and"), alSym("tok"), 255}},
					[]any{alSym("gen"), alSym("i64"), []any{alSym("shr"), alSym("tok"), 8}},
					[]any{
						alSym("cslot"),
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
					[]any{
						alSym("gptr"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_remote_pend"}},
					},
					[]any{alSym("bms"), alSym("i64"), 1},
					[]any{alSym("waited"), alSym("i64"), 0},
					[]any{alSym("t0"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}},
					[]any{alSym("pfd"), alSym("ptr"), []any{alSym("alloca"), 8}},
					[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("avail"), alSym("ptr"), []any{alSym("alloca"), 8}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("c_ok"), alSym("i64"), 0}, []any{alSym("after_c"), alSym("i64"), 0}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("idx"), 0},
							[]any{alSym("set!"), alSym("c_ok"), 1},
							[]any{
								alSym("while"),
								[]any{alSym("=="), 1, 1},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("cur"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("cslot"), 0}},
										[]any{
											alSym("cgen"),
											alSym("i64"),
											[]any{alSym("and"), []any{alSym("shr"), alSym("cur"), 48}, 8191},
										},
										[]any{alSym("cnt"), alSym("i64"), []any{alSym("and"), alSym("cur"), 1099511627775}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("cgen"), alSym("gen")},
										[]any{alSym("progn"), []any{alSym("set!"), alSym("c_ok"), 1}, []any{alSym("break")}},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("cnt"), 0},
											[]any{alSym("u>"), []any{alSym("+"), alSym("cnt"), alSym("ab")}, 16777216},
										},
										[]any{alSym("break")},
									},
									[]any{
										alSym("let-mv"),
										[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
										[]any{
											alSym("cas"),
											alSym("i64"),
											alSym("cslot"),
											0,
											alSym("cur"),
											[]any{alSym("+"), alSym("cur"), alSym("ab")},
										},
										[]any{
											alSym("if"),
											alSym("ok"),
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("c_ok"), 1},
												[]any{alSym("set!"), alSym("after_c"), []any{alSym("+"), alSym("cnt"), alSym("ab")}},
												[]any{alSym("break")},
											},
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("c_ok"), 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("gp"),
										alSym("i64"),
										[]any{alSym("xadd"), alSym("i64"), alSym("gptr"), 0, alSym("ab")},
									},
									[]any{alSym("gtot"), alSym("i64"), []any{alSym("+"), alSym("gp"), alSym("ab")}},
									[]any{
										alSym("cap"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("idx"), 0},
												[]any{alSym("u<="), alSym("after_c"), 262144},
											},
											301989888,
											268435456,
										},
									},
								},
								[]any{alSym("if"), []any{alSym("u<="), alSym("gtot"), alSym("cap")}, []any{alSym("ret"), 1}},
								[]any{alSym("xadd"), alSym("i64"), alSym("gptr"), 0, []any{alSym("-"), 0, alSym("ab")}},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("idx"), 0},
									[]any{
										alSym("while"),
										[]any{alSym("=="), 1, 1},
										[]any{
											alSym("let*"),
											[]any{
												[]any{alSym("cur"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("cslot"), 0}},
												[]any{
													alSym("cgen"),
													alSym("i64"),
													[]any{alSym("and"), []any{alSym("shr"), alSym("cur"), 48}, 8191},
												},
												[]any{alSym("cnt"), alSym("i64"), []any{alSym("and"), alSym("cur"), 1099511627775}},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("!="), alSym("cgen"), alSym("gen")},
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
													alSym("cslot"),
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
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_w1s_now_ns"}}},
							[]any{
								alSym("if"),
								[]any{alSym("and"), []any{alSym(">="), alSym("t0"), 0}, []any{alSym(">="), alSym("now"), 0}},
								[]any{
									alSym("if"),
									[]any{alSym(">="), []any{alSym("-"), alSym("now"), alSym("t0")}, 30000000000},
									[]any{alSym("ret"), 0},
								},
								[]any{alSym("if"), []any{alSym(">="), alSym("waited"), 30000}, []any{alSym("ret"), 0}},
							},
						},
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("pfd"),
							0,
							[]any{alSym("trunc"), alSym("i32"), alSym("fd")},
						},
						[]any{
							alSym("impl"),
							[]any{
								alSym("apple"),
								[]any{alSym("store"), alSym("i16"), alSym("pfd"), 4, []any{alSym("trunc"), alSym("i16"), 0}},
							},
							[]any{
								alSym("portable"),
								[]any{alSym("store"), alSym("i16"), alSym("pfd"), 4, []any{alSym("trunc"), alSym("i16"), 8192}},
							},
						},
						[]any{alSym("store"), alSym("i16"), alSym("pfd"), 6, []any{alSym("trunc"), alSym("i16"), 0}},
						[]any{alSym("store"), alSym("i64"), alSym("ts"), 0, 0},
						[]any{alSym("store"), alSym("i64"), alSym("ts"), 8, []any{alSym("*"), alSym("bms"), 1000000}},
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
							[]any{alSym("if"), []any{alSym("=="), alSym("prc"), -4}, []any{alSym("continue")}},
							[]any{alSym("if"), []any{alSym("<"), alSym("prc"), 0}, []any{alSym("ret"), 0}},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("prc"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rev"),
											alSym("i64"),
											[]any{
												alSym("and"),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("pfd"), 6}},
												65535,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("rev"), 56}, 0},
										[]any{alSym("ret"), 0},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("rev"), 8192}, 0},
										[]any{
											alSym("progn"),
											[]any{alSym("store"), alSym("i64"), alSym("avail"), 0, 0},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("irc"),
														alSym("i64"),
														[]any{
															alSym("sys"),
															alSym("ioctl"),
															alSym("fd"),
															21531,
															[]any{alSym("ptr->i64"), alSym("avail")},
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym(">="), alSym("irc"), 0},
														[]any{
															alSym("u<"),
															[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("avail"), 0}},
															alSym("plen"),
														},
													},
													[]any{alSym("ret"), 0},
												},
											},
											[]any{alSym("store"), alSym("i64"), alSym("ts"), 0, 0},
											[]any{alSym("store"), alSym("i64"), alSym("ts"), 8, []any{alSym("*"), alSym("bms"), 1000000}},
											[]any{alSym("sys-void"), alSym("nanosleep"), []any{alSym("ptr->i64"), alSym("ts")}, 0},
										},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("waited"), []any{alSym("+"), alSym("waited"), alSym("bms")}},
						[]any{alSym("set!"), alSym("bms"), []any{alSym("shl"), alSym("bms"), 1}},
						[]any{alSym("if"), []any{alSym(">"), alSym("bms"), 50}, []any{alSym("set!"), alSym("bms"), 50}},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_tcp_conn_loop",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("cnt_a_i"), alSym("i64"), []any{alSym("sym-addr"), "rt_tcp_conn_cnt"}},
					[]any{alSym("hs_ok"), alSym("i64"), 0},
					[]any{alSym("tok"), alSym("i64"), 0},
					[]any{alSym("claimed"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("u<"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cnt_a_i")}, 0},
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
						[]any{alSym("set!"), alSym("tok"), []any{alSym("call"), "rt_w2p_cpend_claim"}},
						[]any{alSym("set!"), alSym("claimed"), 1},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("hdr_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
								[]any{alSym("bgt_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 24}}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("=="), 1, 1},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("call"), "rt_w2p_read_exact", alSym("fd"), alSym("hdr_i"), 12},
										0,
									},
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
												alSym("let"),
												[]any{
													[]any{
														alSym("ab"),
														alSym("i64"),
														[]any{alSym("and"), []any{alSym("+"), alSym("plen"), 4119}, -4096},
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
													[]any{
														[]any{
															alSym("act"),
															alSym("i64"),
															[]any{alSym("call"), "rt_w2p_actor_lookup", alSym("dst_local")},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("or"),
															[]any{alSym("=="), alSym("act"), 0},
															[]any{
																alSym("=="),
																[]any{alSym("call"), "rt_w2p_actor_send_if_alive", alSym("act"), alSym("msg")},
																0,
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
					[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cnt_a_i")}, 0, -1},
				},
				[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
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
						[]any{alSym("tid"), alSym("i64"), []any{alSym("call"), "rt_pal_thread_handle"}},
					},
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
		[]any{
			alSym("routine"),
			"rt_w2p_tcp_accept_loop",
			[]any{[]any{alSym("lfd"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("one_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4}}},
					[]any{alSym("ts_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
					[]any{alSym("pfd"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
					[]any{alSym("pts"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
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
					alSym("impl"),
					[]any{alSym("apple"), []any{alSym("call-void"), "rt_pal_fcntl_nonblock", alSym("lfd"), 1}},
					[]any{alSym("portable"), []any{alSym("progn")}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{alSym("call-void"), "rt_w2p_reap_dead_threads"},
					[]any{
						alSym("impl"),
						[]any{
							alSym("apple"),
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
										0,
									},
									0,
								},
								[]any{alSym("break")},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("pfd")},
								0,
								[]any{alSym("trunc"), alSym("i32"), alSym("lfd")},
							},
							[]any{
								alSym("store"),
								alSym("i16"),
								[]any{alSym("i64->ptr"), alSym("pfd")},
								4,
								[]any{alSym("trunc"), alSym("i16"), 1},
							},
							[]any{
								alSym("store"),
								alSym("i16"),
								[]any{alSym("i64->ptr"), alSym("pfd")},
								6,
								[]any{alSym("trunc"), alSym("i16"), 0},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pts")}, 0, 0},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pts")}, 8, 100000000},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("prc"),
										alSym("i64"),
										[]any{alSym("sys"), alSym("ppoll"), alSym("pfd"), 1, alSym("pts"), 0, 8},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("=="), alSym("prc"), 0}, []any{alSym("=="), alSym("prc"), -4}},
									[]any{alSym("continue")},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
										0,
									},
									0,
								},
								[]any{alSym("break")},
							},
						},
						[]any{alSym("portable"), []any{alSym("progn")}},
					},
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
							alSym("impl"),
							[]any{
								alSym("apple"),
								[]any{alSym("if"), []any{alSym("=="), alSym("cfd"), -11}, []any{alSym("continue")}},
							},
							[]any{alSym("portable"), []any{alSym("progn")}},
						},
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
										alSym("let"),
										[]any{
											[]any{
												alSym("tid"),
												alSym("i64"),
												[]any{
													alSym("call"),
													"rt_pal_thread_spawn_tc_lib",
													[]any{alSym("sym-addr"), "rt_w2p_tcp_conn_loop"},
													alSym("cfd"),
													alSym("tc"),
													[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
													1,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("tid"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
												[]any{alSym("call"), "rt_w2p_hs_rel", alSym("cfd")},
												[]any{alSym("sys-void"), alSym("close"), alSym("cfd")},
											},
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
														"rt_pal_spawn_thread",
														[]any{alSym("sym-addr"), "rt_w2p_tcp_conn_loop"},
														alSym("cfd"),
														alSym("stk"),
														2097152,
														alSym("tc"),
														1,
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("u>"), alSym("tid"), -4096},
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
				[]any{
					alSym("let"),
					[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
					[]any{
						alSym("call-void"),
						"rt_w2p_dead_push",
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 584},
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 592},
						alSym("tc"),
						[]any{alSym("call"), "rt_pal_thread_handle"},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_node_listen",
			[]any{[]any{alSym("node_id"), alSym("val")}, []any{alSym("port"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
					[]any{alSym("ret"), []any{nil}},
				},
			},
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
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_id0"}},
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
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_cookie"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("baddr"), alSym("i64"), []any{alSym("call"), "rt_w2p_bind_addr"}}},
						[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
						[]any{alSym("call"), "rt_w2p_actor_ensure_self"},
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
							alSym("pi"),
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("lid"),
									alSym("i64"),
									[]any{alSym("and"), []any{alSym("tc-load"), alSym("thread-kind")}, 4294967295},
								},
							},
							[]any{
								alSym("tc-store"),
								alSym("thread-kind"),
								[]any{alSym("or"), []any{alSym("shl"), alSym("ni"), 32}, alSym("lid")},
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
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_net_err"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("one"), alSym("ptr"), []any{alSym("alloca"), 4}},
									[]any{alSym("sa"), alSym("ptr"), []any{alSym("alloca"), 16}},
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
										[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_net_err"}},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), []any{alSym("sys"), alSym("listen"), alSym("fd"), 64}, 0},
									[]any{
										alSym("progn"),
										[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
										[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_net_err"}},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_fd"}},
									0,
									alSym("fd"),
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
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("tc"), 0},
												[]any{
													alSym("progn"),
													[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
													[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
													[]any{alSym("ret"), []any{nil}},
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
															"rt_pal_thread_spawn_tc_lib",
															[]any{alSym("sym-addr"), "rt_w2p_tcp_accept_loop"},
															alSym("fd"),
															alSym("tc"),
															[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
															1,
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("<"), alSym("tid"), 0},
													[]any{
														alSym("progn"),
														[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
														[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
														[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
														[]any{alSym("ret"), []any{nil}},
													},
												},
											},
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
													[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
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
														[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
														[]any{alSym("ret"), []any{nil}},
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
																"rt_pal_spawn_thread",
																[]any{alSym("sym-addr"), "rt_w2p_tcp_accept_loop"},
																alSym("fd"),
																alSym("stk"),
																2097152,
																alSym("tc"),
																1,
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("u>"), alSym("tid"), -4096},
														[]any{
															alSym("progn"),
															[]any{alSym("sys-void"), alSym("munmap"), alSym("tc"), 131072},
															[]any{alSym("sys-void"), alSym("munmap"), alSym("stk"), 2097152},
															[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
															[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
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
		[]any{
			alSym("routine"),
			"rt_b_node_connect",
			[]any{
				[]any{alSym("node_id"), alSym("val")},
				[]any{alSym("host"), alSym("val")},
				[]any{alSym("port"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
					[]any{alSym("ret"), []any{nil}},
				},
			},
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
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_id0"}},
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
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_cookie"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
					[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
					[]any{alSym("call"), "rt_w2p_actor_ensure_self"},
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
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_net_err"}},
								[]any{alSym("ret"), []any{nil}},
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
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_net_err"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("one"), alSym("ptr"), []any{alSym("alloca"), 4}},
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
									alSym("while"),
									[]any{alSym("=="), 1, 1},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("crc"),
												alSym("i64"),
												[]any{alSym("sys"), alSym("connect"), alSym("fd"), []any{alSym("ptr->i64"), alSym("sa")}, 16},
											},
										},
										[]any{alSym("if"), []any{alSym("=="), alSym("crc"), -4}, []any{alSym("continue")}},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("crc"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
												[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_net_err"}},
												[]any{alSym("ret"), []any{nil}},
											},
										},
										[]any{alSym("break")},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("hrc"), alSym("i64"), []any{alSym("call"), "rt_w2p_nsec_client_hs", alSym("fd")}}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("hrc"), 1},
										[]any{
											alSym("progn"),
											[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("emsg"), alSym("val"), []any{alSym("data"), "rt_d_w2p_msg_auth"}}},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("hrc"), 2},
													[]any{alSym("set!"), alSym("emsg"), []any{alSym("data"), "rt_d_w2p_msg_nc_cap"}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("hrc"), 3},
													[]any{alSym("set!"), alSym("emsg"), []any{alSym("data"), "rt_d_w2p_msg_nc_to"}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("hrc"), 4},
													[]any{alSym("set!"), alSym("emsg"), []any{alSym("data"), "rt_d_w2p_msg_nc_sh"}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("hrc"), 5},
													[]any{alSym("set!"), alSym("emsg"), []any{alSym("data"), "rt_d_w2p_msg_nc_rst"}},
												},
												[]any{alSym("call-void"), "rt_fatal_str", alSym("emsg")},
											},
											[]any{alSym("ret"), []any{nil}},
										},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("plk"), alSym("i64"), []any{alSym("sym-addr"), "rt_peer_lock"}},
										[]any{alSym("bkt"), alSym("i64"), []any{alSym("and"), alSym("ni"), 255}},
										[]any{alSym("bkts_i"), alSym("i64"), []any{alSym("sym-addr"), "rt_peer_buckets"}},
										[]any{alSym("new_p"), alSym("i64"), 0},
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
											[]any{
												alSym("progn"),
												[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 64},
												[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
												[]any{alSym("call-void"), "rt_spin_lock", []any{alSym("+"), alSym("cur"), 16}},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("old_fd"),
															alSym("i64"),
															[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
														},
													},
													[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8, alSym("fd")},
													[]any{
														alSym("if"),
														[]any{alSym(">="), alSym("old_fd"), 0},
														[]any{alSym("sys-void"), alSym("close"), alSym("old_fd")},
													},
												},
												[]any{alSym("call-void"), "rt_spin_unlock", []any{alSym("+"), alSym("cur"), 16}},
												[]any{alSym("ret"), []any{alSym("true")}},
											},
										},
										[]any{alSym("set!"), alSym("new_p"), []any{alSym("call"), "rt_perm_alloc_try", 32}},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("new_p"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 64},
												[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
												[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
												[]any{alSym("call-void"), "rt_gc_oom"},
												[]any{alSym("ret"), []any{nil}},
											},
										},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("np"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("new_p")}}},
											[]any{alSym("store"), alSym("i64"), alSym("np"), 0, alSym("ni")},
											[]any{alSym("store-rel"), alSym("i64"), alSym("np"), 8, alSym("fd")},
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
											[]any{
												alSym("storex"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("bkts_i")},
												alSym("bkt"),
												8,
												0,
												alSym("new_p"),
											},
										},
										[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 64},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
										[]any{alSym("ret"), []any{alSym("true")}},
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

// Returns the pool sizing helpers: the worker cap, the pmap-vec chunking width, growth of a running pool toward a
// job's task count, and the park-time heap trim of idle workers.
func xaAirRtW2pPoolGrowRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_pool_cap_of",
			[]any{[]any{alSym("ncpu"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("lim"), alSym("i64"), 7}},
				[]any{
					alSym("impl"),
					[]any{alSym("static"), []any{alSym("set!"), alSym("lim"), 15}},
					[]any{alSym("portable"), []any{alSym("progn")}},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("ncpu"), 1},
						1,
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("ncpu"), alSym("lim")},
							alSym("lim"),
							[]any{alSym("-"), alSym("ncpu"), 1},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_chunk_workers",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("cap"),
						alSym("i64"),
						[]any{
							alSym("shr"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
								0,
							},
							8,
						},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("cap"), 15},
						15,
						[]any{alSym("if"), []any{alSym("<"), alSym("cap"), 1}, 1, alSym("cap")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_grow",
			[]any{[]any{alSym("want"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("iv"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
							0,
						},
					},
					[]any{alSym("cap"), alSym("i64"), []any{alSym("shr"), alSym("iv"), 8}},
					[]any{
						alSym("tgt"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("<"), alSym("want"), alSym("cap")}, alSym("want"), alSym("cap")},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("<="),
						alSym("tgt"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
							0,
						},
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("plk"), alSym("i64"), []any{alSym("sym-addr"), "rt_pool_lock"}}},
					[]any{alSym("call-void"), "rt_spin_lock", alSym("plk")},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("wsz0"), alSym("i64")}, []any{alSym("mfl0"), alSym("i64")}},
						[]any{alSym("call"), "rt_w2p_pool_nursery_sz"},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("nw"),
									alSym("i64"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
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
								[]any{alSym("failed"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("nw"), alSym("tgt")},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("blk"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 2228224, 3, 34, -1, 0}},
										[]any{alSym("ns"), alSym("i64"), 0},
										[]any{alSym("wsz"), alSym("i64"), alSym("wsz0")},
										[]any{alSym("mfl"), alSym("i64"), alSym("mfl0")},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("<="), alSym("blk"), 0}, []any{alSym("u>"), alSym("blk"), -4096}},
										[]any{alSym("progn"), []any{alSym("set!"), alSym("failed"), 1}, []any{alSym("break")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<"), []any{alSym("sys"), alSym("mprotect"), alSym("blk"), 4096, 0}, 0},
										[]any{
											alSym("progn"),
											[]any{alSym("sys-void"), alSym("munmap"), alSym("blk"), 2228224},
											[]any{alSym("set!"), alSym("failed"), 1},
											[]any{alSym("break")},
										},
									},
									[]any{
										alSym("set!"),
										alSym("ns"),
										[]any{alSym("sys"), alSym("mmap"), 0, alSym("wsz"), 3, alSym("mfl"), -1, 0},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
											[]any{alSym("!="), alSym("mfl"), 34},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("set!"), alSym("wsz"), 16777216},
											[]any{alSym("set!"), alSym("mfl"), 34},
											[]any{
												alSym("set!"),
												alSym("ns"),
												[]any{alSym("sys"), alSym("mmap"), 0, alSym("wsz"), 3, 34, -1, 0},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
										[]any{
											alSym("progn"),
											[]any{alSym("sys-void"), alSym("munmap"), alSym("blk"), 2228224},
											[]any{alSym("set!"), alSym("failed"), 1},
											[]any{alSym("break")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("mfl"), 16418},
										[]any{alSym("call-void"), "rt_w1s_thp_hint", alSym("ns"), alSym("wsz"), 0},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("os"), alSym("i64"), 0}, []any{alSym("oe"), alSym("i64"), 0}},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("mfl"), 16418},
											[]any{
												alSym("let*"),
												[]any{
													[]any{alSym("osz"), alSym("i64"), []any{alSym("shl"), alSym("wsz"), 1}},
													[]any{
														alSym("om"),
														alSym("i64"),
														[]any{alSym("sys"), alSym("mmap"), 0, alSym("osz"), 3, 16418, -1, 0},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("and"), []any{alSym(">"), alSym("om"), 0}, []any{alSym("u<="), alSym("om"), -4096}},
													[]any{
														alSym("progn"),
														[]any{alSym("set!"), alSym("os"), alSym("om")},
														[]any{alSym("set!"), alSym("oe"), []any{alSym("+"), alSym("om"), alSym("osz")}},
													},
												},
											},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{alSym("lid"), alSym("i64"), []any{alSym("call"), "rt_w2p_alloc_local_id"}},
												[]any{alSym("tc"), alSym("i64"), []any{alSym("+"), alSym("blk"), 2097152}},
												[]any{alSym("tp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("tc")}},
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
													[]any{alSym("and"), alSym("lid"), 4294967295},
												},
											},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 16, alSym("ns")},
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("tp"),
												24,
												[]any{alSym("+"), alSym("ns"), alSym("wsz")},
											},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 32, alSym("wsz")},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 40, alSym("os")},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 48, alSym("oe")},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 56, alSym("os")},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 64, 0},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 72, 0},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 80, alSym("wsz")},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 120, 0},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 136, 0},
											[]any{alSym("store"), alSym("val"), alSym("tp"), 232, []any{nil}},
											[]any{alSym("store"), alSym("val"), alSym("tp"), 240, []any{nil}},
											[]any{alSym("store"), alSym("val"), alSym("tp"), 248, []any{nil}},
											[]any{alSym("store"), alSym("val"), alSym("tp"), 256, []any{nil}},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 272, 2},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 504, []any{alSym("+"), alSym("blk"), 131072}},
											[]any{alSym("store"), alSym("val"), alSym("tp"), 65480, []any{nil}},
											[]any{alSym("store"), alSym("i64"), alSym("tp"), 69648, 0},
											[]any{
												alSym("store-rel"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
												0,
												[]any{alSym("+"), alSym("nw"), 1},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("tid"), alSym("i64"), 0}},
												[]any{
													alSym("impl"),
													[]any{
														alSym("apple"),
														[]any{
															alSym("let*"),
															[]any{
																[]any{alSym("hout"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
																[]any{
																	alSym("rc"),
																	alSym("i64"),
																	[]any{
																		alSym("call"),
																		"rt_pal_thread_spawn_tc_lib",
																		[]any{alSym("sym-addr"), "rt_pool_worker_entry"},
																		0,
																		alSym("tc"),
																		alSym("hout"),
																		0,
																	},
																},
															},
															[]any{
																alSym("set!"),
																alSym("tid"),
																[]any{
																	alSym("if"),
																	[]any{alSym("<"), alSym("rc"), 0},
																	alSym("rc"),
																	[]any{
																		alSym("if"),
																		[]any{
																			alSym("=="),
																			[]any{
																				alSym("load-acq"),
																				alSym("i64"),
																				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
																				0,
																			},
																			0,
																		},
																		0,
																		[]any{
																			alSym("or"),
																			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hout")}, 0},
																			[]any{alSym("shl"), 1, 63},
																		},
																	},
																},
															},
														},
													},
													[]any{
														alSym("portable"),
														[]any{
															alSym("set!"),
															alSym("tid"),
															[]any{
																alSym("call"),
																"rt_pal_spawn_thread",
																[]any{alSym("sym-addr"), "rt_pool_worker_entry"},
																0,
																alSym("blk"),
																2097152,
																alSym("tc"),
																0,
															},
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("u>"), alSym("tid"), -4096},
													[]any{
														alSym("progn"),
														[]any{
															alSym("store-rel"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
															0,
															alSym("nw"),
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
														[]any{alSym("sys-void"), alSym("munmap"), alSym("ns"), alSym("wsz")},
														[]any{alSym("sys-void"), alSym("munmap"), alSym("blk"), 2228224},
														[]any{alSym("set!"), alSym("failed"), 1},
														[]any{alSym("break")},
													},
												},
												[]any{
													alSym("impl"),
													[]any{alSym("static"), []any{alSym("progn")}},
													[]any{
														alSym("linux"),
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("ep"),
																	alSym("ptr"),
																	[]any{
																		alSym("i64->ptr"),
																		[]any{
																			alSym("+"),
																			[]any{alSym("sym-addr"), "rt_lib_pool_thr"},
																			[]any{alSym("shl"), alSym("nw"), 4},
																		},
																	},
																},
															},
															[]any{alSym("store"), alSym("i64"), alSym("ep"), 0, alSym("tid")},
															[]any{alSym("store"), alSym("i64"), alSym("ep"), 8, alSym("tc")},
														},
													},
													[]any{
														alSym("apple"),
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("tid"), 0},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("ep"),
																		alSym("ptr"),
																		[]any{
																			alSym("i64->ptr"),
																			[]any{
																				alSym("+"),
																				[]any{alSym("sym-addr"), "rt_lib_pool_thr"},
																				[]any{alSym("shl"), alSym("nw"), 4},
																			},
																		},
																	},
																},
																[]any{alSym("store"), alSym("i64"), alSym("ep"), 0, alSym("tid")},
																[]any{alSym("store"), alSym("i64"), alSym("ep"), 8, alSym("tc")},
															},
														},
													},
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("nw"), []any{alSym("+"), alSym("nw"), 1}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("failed"), 0},
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
									0,
									[]any{alSym("or"), 1, []any{alSym("shl"), alSym("nw"), 8}},
								},
							},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_park_trim",
			[]any{[]any{alSym("trim_gen"), alSym("i64")}, []any{alSym("gen"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("progn")}},
				[]any{alSym("portable"), []any{alSym("ret"), -1}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<"), alSym("trim_gen"), 0},
					[]any{alSym("=="), alSym("trim_gen"), alSym("gen")},
				},
				[]any{alSym("ret"), alSym("trim_gen")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_opt_sbworker"}},
						0,
					},
					0,
				},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
					[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
					[]any{alSym("oe"), alSym("i64"), []any{alSym("tc-load"), alSym("old-end")}},
					[]any{
						alSym("ks"),
						alSym("i64"),
						[]any{alSym("and"), []any{alSym("+"), alSym("ns"), 3145727}, -2097152},
					},
					[]any{
						alSym("nlen"),
						alSym("i64"),
						[]any{alSym("and"), []any{alSym("-"), alSym("ne"), alSym("ks")}, -4096},
					},
					[]any{
						alSym("olen"),
						alSym("i64"),
						[]any{alSym("and"), []any{alSym("-"), alSym("oe"), alSym("os")}, -4096},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("ns"), 0}, []any{alSym("ret"), -1}},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("u>"), alSym("ne"), alSym("ks")},
						[]any{alSym(">"), alSym("nlen"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("sys"), alSym("madvise"), alSym("ks"), alSym("nlen"), 4}, 0},
						[]any{alSym("ret"), -1},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("os"), 0},
						[]any{alSym("u>"), alSym("oe"), alSym("os")},
						[]any{alSym(">"), alSym("olen"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("sys"), alSym("madvise"), alSym("os"), alSym("olen"), 4}, 0},
						[]any{alSym("ret"), -1},
					},
				},
				[]any{alSym("ret"), alSym("gen")},
			},
		},
	}
}

// Public export concatenating all Wave 2 Parallel Alien-S v2 routine groups for AIR runtime assembly.
func xaAirRtW2pRoutines() any {
	return xaAirRtW2pConcat(
		[]any{
			xaAirRtW2pLockCodecRoutines(),
			xaAirRtW2pSymRoutines(),
			xaAirRtW2pPoolRoutines(),
			xaAirRtW2pActorRoutines(),
			xaAirRtW2pTcpRoutines(),
			xaAirRtW2pPoolGrowRoutines(),
		},
	)
}

