// [Alien pure view (go) | 66 fns, 0 structs | 0 effectful]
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

// Update cmod :data slot (index 16) cleanly without forward macro xa-cmod-upd
func xaBeA64CmodSetData(mod any, dacc any) any {
	v := alTail(alTail(alTail(mod)))
	return xaCmodWithV(mod, alPut(v, 13, dacc))
}

// Clear hot/cold code accumulators on `cmod` while keeping interned symbols, strings, quotes, and data.
func xaBeA64CmodResetCode(mod any) any {
	return alCons(nil, alCons(nil, alTail(alTail(mod))))
}

// Convert x86 assembler data ops (0, 46..51) or AArch64 forms into AArch64 data forms
func xaBeA64X86dataToA64Loop(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		f := alHead(xs)
		op := func() any { if pairp(f) { return alHead(f) }; return nil }()
		nf := func() any {
			if numberp(op) {
				__xar_case_k := op
				switch __xar_case_k {
				case 0:
					return []any{alSym("lbl"), nth(1, f)}
				case 46:
					return []any{alSym("u64"), nth(1, f)}
				case 47:
					return []any{alSym("addr"), nth(1, f)}
				case 48:
					return []any{alSym("bytes"), nth(1, f)}
				case 49:
					return []any{alSym("zeros"), nth(1, f)}
				case 50:
					return []any{alSym("align8")}
				case 51:
					return []any{alSym("align16")}
				default:
					panic(alCat("Unsupported x86 data opcode for A64: ", alStr(op)))
				}
			} else {
				return f
			}
		}()
		return xaBeA64X86dataToA64Loop(alTail(xs), alCons(nf, acc))
	}
}

// Build static AArch64 data forms for an Alien heap-formatted string object (header + len + bytes + 8B pad).
func xaBeA64RtStrData(lbl any, s any) any {
	n := alLen(s)
	aligned := xaBeA64AlignUp((17 + n), 8)
	hdr := (16 + (aligned * 256))
	pad := (aligned - (16 + n))
	return []any{
		[]any{alSym("lbl"), lbl},
		[]any{alSym("u64"), hdr},
		[]any{alSym("u64"), n},
		[]any{alSym("bytes"), s},
		[]any{alSym("zeros"), pad},
	}
}

// Build static AArch64 data forms for an 8B-aligned NUL-terminated C string.
func xaBeA64RtCstrData(lbl any, s any) any {
	n := alLen(s)
	pad := alWrap((xaBeA64AlignUp((n + 1), 8) - n))
	return []any{[]any{alSym("lbl"), lbl}, []any{alSym("bytes"), s}, []any{alSym("zeros"), pad}}
}

// Build static AArch64 data forms for a tightly packed NUL-terminated C string (1-byte aligned).
func xaBeA64RtPackedCstrData(lbl any, s any) any {
	return []any{[]any{alSym("lbl"), lbl}, []any{alSym("bytes"), s}, []any{alSym("zeros"), 1}}
}

// Emit static 40-byte builtin closure structs (header 10272, fn addr, arity, 0 env, nil) for referenced builtins.
func xaBeA64RtBcloDataLoop(refs any, bcloTbl any, seen any, acc any) any {
	if (refs == nil) {
		return reverse(acc)
	} else {
		clbl := alHead(refs)
		if alHas(seen, clbl) {
			return xaBeA64RtBcloDataLoop(alTail(refs), bcloTbl, seen, acc)
		} else {
			info := alGet(bcloTbl, clbl)
			if (info == nil) {
				return xaBeA64RtBcloDataLoop(alTail(refs), bcloTbl, alPut(seen, clbl, true), acc)
			} else {
				flbl := nth(0, info)
				arity := nth(1, info)
				acc1 := func() any {
					__th_1 := acc
					__th_2 := alCons([]any{alSym("align8")}, __th_1)
					__th_3 := alCons([]any{alSym("lbl"), clbl}, __th_2)
					__th_4 := alCons([]any{alSym("u64"), 10272}, __th_3)
					__th_5 := alCons([]any{alSym("addr"), flbl}, __th_4)
					__th_6 := alCons([]any{alSym("u64"), arity}, __th_5)
					__th_7 := alCons([]any{alSym("u64"), 0}, __th_6)
					return alCons([]any{alSym("u64"), 7}, __th_7)
				}()
				return xaBeA64RtBcloDataLoop(alTail(refs), bcloTbl, alPut(seen, clbl, true), acc1)
			}
		}
	}
}

// Emit static runtime error messages, CLI flag strings, and benchmark/GC-stats formatting labels.
// local
func xaBeA64ParseCstrs(s any, i int64, n int64, acc any) any {
	if (i >= n) {
		return acc
	} else {
		bar := stringFind(s, "|", i)
		end := func() any { if (bar < 0) { return n }; return bar }()
		tb := stringFind(s, "\t", i)
		return xaBeA64ParseCstrs(
			s,
			alWrap((end + 1)),
			n,
			xaRevPrepend(xaBeA64RtPackedCstrData(alSub(s, i, tb), alSub(s, alWrap((tb + 1)), end)), acc),
		)
	}
}

func xaBeA64RtDataStrs() any {
	acc0 := xaAirRtPalConcatRev(
		[]any{
			xaBeA64RtStrData("a64_d_msg_bad_try", "xa-try expects a 0-arg function\n"),
			xaBeA64RtStrData("a64_d_msg_sb_try", "xa-try is not available inside a sandbox"),
			xaBeA64RtStrData("a64_d_msg_bad_ret", "return-val outside catch-return\n"),
		},
		nil,
	)
	s := "a64_fl_sbworker\t--sandbox-worker|a64_fl_gcsize\t--gc-size|a64_fl_gcthresh\t--gc-thresh|a64_fl_call\t--call|a64_fl_arg\t--arg|a64_fl_intarg\t--int-arg|a64_fl_args\t--args|a64_fl_filearg\t--file-arg|a64_fl_filearg2\t--file-arg2|a64_fl_alnfilearg\t--aln-file-arg|a64_fl_alnmanifest\t--aln-manifest|a64_fl_out\t--out|a64_fl_outelf\t--out-elf|a64_fl_outelfhex\t--out-elf-hex|a64_fl_jitaln\t--jit-aln|a64_fl_bench\t--bench|a64_fl_gcstats\t--gc-stats|a64_fl_raw\t--raw|a64_fl_fmtprog\t--format-program|a64_fl_profile\t--profile|a64_fl_profjson\t--profile-json|a64_fl_compd\t--compile-daemon|a64_fl_rinit\t--repl-init|a64_fl_rstep\t--repl-step|a64_fl_rreply\t--repl-reply|a64_fl_tsep\t--turn-sep|a64_fl_sfile\t--script-file|a64_fl_dashdash\t--|a64_cstr_xa_cli_main\txa-cli-main|a64_msg_bench_pfx\tBENCH_MS=|a64_msg_gccoll_pfx\tGC_COLLECTIONS=|a64_msg_gc_minor\t MINOR=|a64_msg_gc_major\t MAJOR=|a64_msg_gc_alloc\t ALLOC_BYTES=|a64_msg_gc_live\t LIVE_BYTES=|a64_msg_gc_wswept\t WEAK_SWEPT=|a64_msg_gc_tpeak\t TRUE_PEAK_LIVE=|a64_msg_gc_plos\t PEAK_LOS=|a64_msg_gc_apeak\t ARENA_PEAK=|a64_msg_dot\t.|a64_msg_nl\t\n|a64_msg_bad_call\tUnknown --call function\n|a64_msg_init_oom\tOut of memory: cannot map the GC heap (try a smaller --gc-size)\n|a64_msg_bad_cli\tInvalid CLI option\n|"
	return reverse(xaBeA64ParseCstrs(s, 0, alLen(s), acc0))
}

// Pack a list of 32-bit unsigned words into little-endian raw bytes (tail-recursive helper).
// local
func xaBeA64U32ListBytesLoop(ws any, acc any) any {
	if (ws == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xaBeA64U32ListBytesLoop(alTail(ws), alCons(bytesU32(alHead(ws)), acc))
	}
}

// Return the 256-byte packed SHA-256 K64 round constant table in little-endian u32 order for ARMv8 SHA2.
// local
func xaBeA64Sha256K64Bytes() any {
	return xaBeA64U32ListBytesLoop(
		[]any{
			1116352408,
			1899447441,
			3049323471,
			3921009573,
			961987163,
			1508970993,
			2453635748,
			2870763221,
			3624381080,
			310598401,
			607225278,
			1426881987,
			1925078388,
			2162078206,
			2614888103,
			3248222580,
			3835390401,
			4022224774,
			264347078,
			604807628,
			770255983,
			1249150122,
			1555081692,
			1996064986,
			2554220882,
			2821834349,
			2952996808,
			3210313671,
			3336571891,
			3584528711,
			113926993,
			338241895,
			666307205,
			773529912,
			1294757372,
			1396182291,
			1695183700,
			1986661051,
			2177026350,
			2456956037,
			2730485921,
			2820302411,
			3259730800,
			3345764771,
			3516065817,
			3600352804,
			4094571909,
			275423344,
			430227734,
			506948616,
			659060556,
			883997877,
			958139571,
			1322822218,
			1537002063,
			1747873779,
			1955562222,
			2024104815,
			2227730452,
			2361852424,
			2428436474,
			2756734187,
			3204031479,
			3329325298,
		},
		nil,
	)
}

// Return true when `tgt-desc` and `minos` statically guarantee optional ARMv8.0 / mandatory ARMv8.1 CRC32
// (macOS, iOS simulator, or iOS with `--minos >= 16`; iOS `< 16` includes A7/A8/A9 which lack CRC32).
// local
func xaBeA64StaticCrc32P(tgtDesc any, minos any) any {
	if (tgtDesc == nil) {
		return nil
	} else {
		os := xaTgtOs(tgtDesc)
		if (alEqual(os, "darwin") || alEqual(os, "ios-sim")) {
			return true
		} else if alEqual(os, "ios") {
			return (xaBeA64MinosMajor(minos) >= 16)
		} else {
			return nil
		}
	}
}

// Emit AArch64 hardware feature flags, optional SHA-256 K64 table, and CPU-override env prefixes.
// local
func xaBeA64RtDataHwTailOpts(tgtDesc any, minos any, shaniP any) any {
	appleP := alAnd((!(tgtDesc == nil)), func() any { return xaTgtAppleP(tgtDesc) })
	crc32P := xaBeA64StaticCrc32P(tgtDesc, minos)
	return xaAppendFast(
		[]any{
			[]any{alSym("lbl"), "rt_has_avx2_fma"},
			[]any{alSym("u64"), 1},
			[]any{alSym("lbl"), "rt_bss_str_cache"},
			[]any{alSym("u64"), 0},
			[]any{alSym("lbl"), "rt_has_sha_ni"},
			[]any{alSym("u64"), func() any { if alTruthy(appleP) { return 1 }; return 0 }()},
			[]any{alSym("lbl"), "rt_has_sse42"},
			[]any{
				alSym("u64"),
				func() any {
					if alTruthy(crc32P) {
						return 1
					} else if ((!(tgtDesc == nil)) && alTruthy(xaTgtLinuxKernelP(tgtDesc))) {
						return 0
					} else {
						return 2
					}
				}(),
			},
		},
		xaAppendFast(
			func() any {
				if alTruthy(shaniP) {
					return []any{
						[]any{alSym("align16")},
						[]any{alSym("lbl"), "a64_sha256_k64"},
						[]any{alSym("bytes"), xaBeA64Sha256K64Bytes()},
					}
				} else {
					return nil
				}
			}(),
			xaAppendFast(
				xaBeA64RtPackedCstrData("a64_env_crc32", "ALIEN_A64_CRC32="),
				xaAppendFast(
					xaBeA64RtPackedCstrData("a64_env_sha2", "ALIEN_A64_SHA2="),
					xaBeA64RtPackedCstrData("a64_env_noshani", "ALIEN_NO_SHA_NI="),
				),
			),
		),
	)
}

// Emit AArch64 hardware feature flags, SHA-256 K64 table, and Linux/Android CPU-override env prefixes for
// `tgt-desc` and `minos` (`rt_has_sha_ni=1` on Apple arm64; `rt_has_sse42=1` only when static CRC32 is guaranteed).
// local
func xaBeA64RtDataHwTail(tgtDesc any, minos any) any {
	return xaBeA64RtDataHwTailOpts(tgtDesc, minos, true)
}

// Emit core RW runtime data layout parameterized by `tgt-desc` and `minos` for static Apple HW feature baselines.
func xaBeA64RtDataGlobalsBaseTgt(tgtDesc any, minos any) any {
	return xaAppendFast(xaBeA64RtDataGlobalsBaseCore(), xaBeA64RtDataHwTail(tgtDesc, minos))
}

// Emit the core RW runtime data layout: GC-scanned static root slots (`rt_static_roots_start..end`),
// symbol/actor/peer/unix-fd tables, thread-pool state, and CLI option globals.
// local
func xaBeA64ParseUint(s any, i int64, end int64, acc int64) any {
	if (i >= end) {
		return acc
	} else {
		return xaBeA64ParseUint(
			s,
			alWrap((i + 1)),
			end,
			alWrap((alWrap((acc * 10)) + alWrap((alAt(s, i) - 48)))),
		)
	}
}

// local
func xaBeA64ParseRtData(s any, i int64, n int64, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		sp := stringFind(s, " ", i)
		end := func() any { if (sp < 0) { return n }; return sp }()
		if ((alWrap((end - i)) == 1) && (alAt(s, i) == 65)) {
			return xaBeA64ParseRtData(s, alWrap((end + 1)), n, alCons([]any{alSym("align8")}, acc))
		} else {
			co := stringFind(s, ":", i)
			nm := alSub(s, i, co)
			if ((alWrap((co - i)) == 1) && (alAt(s, i) == 66)) {
				return xaBeA64ParseRtData(
					s,
					alWrap((end + 1)),
					n,
					alCons([]any{alSym("bytes"), alSub(s, alWrap((co + 1)), end)}, acc),
				)
			} else if ((alWrap((co - i)) == 1) && (alAt(s, i) == 85)) {
				return xaBeA64ParseRtData(
					s,
					alWrap((end + 1)),
					n,
					alCons([]any{alSym("u64"), xaBeA64ParseUint(s, alWrap((co + 1)), end, 0)}, acc),
				)
			} else if ((alWrap((co - i)) == 1) && (alAt(s, i) == 90)) {
				return xaBeA64ParseRtData(
					s,
					alWrap((end + 1)),
					n,
					alCons([]any{alSym("zeros"), xaBeA64ParseUint(s, alWrap((co + 1)), end, 0)}, acc),
				)
			} else {
				tag := alAt(s, alWrap((co + 1)))
				acc1 := alCons([]any{alSym("lbl"), nm}, acc)
				if (tag == 48) {
					return xaBeA64ParseRtData(s, alWrap((end + 1)), n, alCons([]any{alSym("u64"), 0}, acc1))
				} else if (tag == 108) {
					return xaBeA64ParseRtData(s, alWrap((end + 1)), n, acc1)
				} else if (tag == 117) {
					return xaBeA64ParseRtData(
						s,
						alWrap((end + 1)),
						n,
						alCons([]any{alSym("u64"), xaBeA64ParseUint(s, alWrap((co + 2)), end, 0)}, acc1),
					)
				} else if (tag == 109) {
					return xaBeA64ParseRtData(
						s,
						alWrap((end + 1)),
						n,
						alCons([]any{alSym("u64"), alWrap((0 - xaBeA64ParseUint(s, alWrap((co + 2)), end, 0)))}, acc1),
					)
				} else {
					return xaBeA64ParseRtData(
						s,
						alWrap((end + 1)),
						n,
						alCons([]any{alSym("zeros"), xaBeA64ParseUint(s, alWrap((co + 2)), end, 0)}, acc1),
					)
				}
			}
		}
	}
}

// local
func xaBeA64ParseRtDataStr(s any) any {
	return xaBeA64ParseRtData(s, 0, alLen(s), nil)
}

// local
func xaBeA64RtDataGlobalsBaseCore() any {
	return xaBeA64ParseRtDataStr("A a64_static_roots_start:l rt_static_roots_start:l rt_val_t:u7 rt_user_cli_list:u7 rt_cli_call_args:u7 rt_ffi_state_root:u7 rt_static_roots_end:l rt_cli_argc:0 rt_cli_argv:0 rt_cli_envp:0 rt_main_stk_limit:0 rt_nur_rsv_base:0 rt_nur_rsv_end:0 rt_arena_epoch_gen:0 rt_const_frozen:0 rt_perm_lock:0 rt_perm_ptr:0 rt_perm_end:0 rt_sym_lock:0 rt_sym_buckets:0 rt_hash_seed:0 rt_semi_size:u33554432 rt_multicore_active:0 rt_weak_swept:0 rt_node_id:0 rt_next_local_id:u2 rt_ffi_handle_next_gen:0 rt_actor_lock:0 rt_actor_buckets:z8192 rt_mon_fl_lock:0 rt_mon_freelist:0 rt_msg_slab_lock:0 rt_msg_slab_head:0 rt_msg_slab_cnt:0 rt_xf_blk_lock:0 rt_xf_blk_head:z40 rt_xf_blk_cnt:z40 rt_dead_thr_lock:0 rt_dead_thr_head:0 rt_pool_lock:0 rt_pool_inited:0 rt_pool_nworkers:0 rt_pool_wake_seq:0 rt_pool_l0_lock:0 rt_pool_l0_job:0 rt_pool_l0_gen:0 rt_pool_l0_done:0 rt_pool_l0_scratch:0 rt_pool_l0_inline_job:z2112 rt_pool_l1_lock:0 rt_pool_l1_job:0 rt_pool_l1_done:0 rt_pool_l1_helpers:0 rt_pool_l1_inline_job:z320 rt_pool_fut_lock:0 rt_pool_fut_ring:0 rt_pool_fut_head:0 rt_pool_fut_tail:0 rt_peer_lock:0 rt_peer_buckets:z2048 rt_listen_fd:m1 rt_ext_bytes_default_reg:l B:TYBTXE2R U:549755813889 U:0 U:1 U:1 U:536870912 U:0 Z:24 U:1 Z:40 rt_ext_bytes_reg_ptr:0 rt_ext_bytes_state:0 rt_mut_bytes_gen:0 rt_listen_port:0 rt_tcp_conn_cnt:0 rt_remote_pend:0 rt_cpend_next:0 rt_conn_pend:z2048 rt_hs_next:0 rt_hs_slots:z256 rt_ux_fd_lock:0 rt_ux_fd_generation:0 rt_unix_fd_tab:z32768 rt_shm_generation:0 rt_shm_tab:z2048 rt_proc_lock:0 rt_proc_generation:0 rt_rl_stdin_poison:0 rt_media_hw_flags:0 rt_proc_tab:z2048 rt_mmap_tab:z8208 rt_uring_tab:z8208 rt_slab_pool:z544 rt_opt_sbworker:0 a64_opt_call_cstr:0 a64_opt_out_cstr:0 a64_opt_outelf_cstr:0 a64_opt_outelfhex_cstr:0 a64_opt_jit_cstr:0 a64_opt_bench:0 a64_opt_gcstats:0 a64_opt_raw:0 a64_opt_fmtprog:0 a64_opt_profile:0 a64_opt_profjson:0 a64_opt_compd:0 a64_opt_rinit:0 a64_opt_rstep:0 a64_opt_rreply:0 a64_opt_tsep:0 a64_opt_sfile:0 a64_bench_t0:z16 a64_bench_t1:z16 ")
}

// Emit NUL-terminated C string names for every exported symbol in `rt_jit_symtab`.
func xaBeA64RtJsymStrsLoop(syms any, idx any, acc any) any {
	if (syms == nil) {
		return acc
	} else {
		cstr := xaBeA64RtCstrData(alCat(".La_jsym_", alStr(idx)), alHead(syms))
		return xaBeA64RtJsymStrsLoop(alTail(syms), alWrap((idx + 1)), xaRevPrepend(cstr, acc))
	}
}

// Emit `(name-ptr, symbol-addr)` pairs terminated by `(0, 0)` for the in-process AArch64 JIT symbol table.
func xaBeA64RtJsymEntsLoop(syms any, idx any, acc any) any {
	if (syms == nil) {
		return reverse(alCons([]any{alSym("u64"), 0}, alCons([]any{alSym("u64"), 0}, acc)))
	} else {
		clbl := alCat(".La_jsym_", alStr(idx))
		return xaBeA64RtJsymEntsLoop(
			alTail(syms),
			alWrap((idx + 1)),
			alCons([]any{alSym("addr"), alHead(syms)}, alCons([]any{alSym("addr"), clbl}, acc)),
		)
	}
}

// Build the complete `rt_jit_symtab` data section prefixed with the `__xa_arch_a64` architecture sentinel.
func xaBeA64RtJitSymtabData(syms any) any {
	s0 := xaRevPrepend(xaBeA64RtCstrData(".La_jsym_arch", "__xa_arch_a64"), nil)
	s1 := reverse(xaBeA64RtJsymStrsLoop(syms, 0, s0))
	hdr := []any{
		[]any{alSym("align8")},
		[]any{alSym("lbl"), "rt_jit_symtab"},
		[]any{alSym("addr"), ".La_jsym_arch"},
		[]any{alSym("u64"), 1},
	}
	ents := xaBeA64RtJsymEntsLoop(syms, 0, nil)
	return xaAppendFast(s1, xaAppendFast(hdr, ents))
}

// Assemble all static runtime `.data` forms (core strings, empty string, globals, builtin closures, and JIT symtab)
// with `tgt-desc` and `minos` selecting static Apple HW feature baselines.
func xaBeA64RtDataForOptsTgt(bcloRefs any, jitSyms any, tgtDesc any, minos any) any {
	bcloData := func() any { if (bcloRefs == nil) { return nil }; return xaBeA64RtBcloDataLoop(bcloRefs, xaAirRtBcloTable(), map[any]any{}, nil) }()
	symtabData := func() any {
		if (jitSyms == nil) {
			return []any{
				[]any{alSym("align8")},
				[]any{alSym("lbl"), "rt_jit_symtab"},
				[]any{alSym("u64"), 0},
				[]any{alSym("u64"), 0},
			}
		} else {
			return xaBeA64RtJitSymtabData(jitSyms)
		}
	}()
	return xaAppendFast(
		[]any{
			[]any{alSym("align8")},
			[]any{alSym("lbl"), "a64_str_t_raw"},
			[]any{alSym("bytes"), "t"},
			[]any{alSym("zeros"), 7},
			[]any{alSym("lbl"), "a64_str_ok_raw"},
			[]any{alSym("bytes"), "ok"},
			[]any{alSym("zeros"), 6},
			[]any{alSym("lbl"), "a64_str_err_raw"},
			[]any{alSym("bytes"), "err"},
			[]any{alSym("zeros"), 5},
			[]any{alSym("lbl"), "rt_str_empty"},
			[]any{alSym("u64"), 6160},
			[]any{alSym("u64"), 0},
			[]any{alSym("u64"), 0},
			[]any{alSym("lbl"), "rt_val_empty_str"},
			[]any{alSym("u64"), 7},
		},
		xaAppendFast(
			xaBeA64RtDataStrs(),
			xaAppendFast(xaBeA64RtDataGlobalsBaseTgt(tgtDesc, minos), xaAppendFast(bcloData, symtabData)),
		),
	)
}

// Assemble all static runtime `.data` forms with default Linux/Android conservative HW flags.
func xaBeA64RtDataForOpts(bcloRefs any, jitSyms any) any {
	return xaBeA64RtDataForOptsTgt(bcloRefs, jitSyms, nil, nil)
}

// Emit the PAL-only `.data` globals (tracked perm slabs, --lib lifecycle and library-thread state, pool worker
// handle table, init error buffer) for relocatable AArch64 objects; the 8 KiB futex parking table only on Apple
// targets. Static zero-libc ELF binaries never reference any of them.
func xaBeA64RtDataPal(appleP any) any {
	return xaAppendFast(
		[]any{
			[]any{alSym("align8")},
			[]any{alSym("lbl"), "rt_perm_chunk_head"},
			[]any{alSym("u64"), 0},
			[]any{alSym("lbl"), "rt_lib_lifecycle_lock"},
			[]any{alSym("u64"), 0},
			[]any{alSym("lbl"), "rt_lib_init_state"},
			[]any{alSym("u64"), 0},
			[]any{alSym("lbl"), "rt_lib_err_active"},
			[]any{alSym("u64"), 0},
			[]any{alSym("lbl"), "rt_lib_init_owner"},
			[]any{alSym("u64"), 0},
			[]any{alSym("lbl"), "rt_lib_tc_count"},
			[]any{alSym("u64"), 0},
			[]any{alSym("lbl"), "rt_lib_tc_key"},
			[]any{alSym("u64"), 0},
			[]any{alSym("lbl"), "rt_lib_thr_live"},
			[]any{alSym("u64"), 0},
			[]any{alSym("lbl"), "rt_lib_stopping"},
			[]any{alSym("u64"), 0},
			[]any{alSym("lbl"), "rt_pool_stop"},
			[]any{alSym("u64"), 0},
			[]any{alSym("lbl"), "rt_lib_orphan_msgs"},
			[]any{alSym("u64"), 0},
			[]any{alSym("lbl"), "rt_has_fsgsbase"},
			[]any{alSym("u64"), 0},
			[]any{alSym("lbl"), "rt_lib_pool_thr"},
			[]any{alSym("zeros"), 128},
			[]any{alSym("lbl"), "rt_lib_init_errbuf"},
			[]any{alSym("zeros"), 256},
		},
		func() any {
			if alTruthy(appleP) {
				return []any{
					[]any{alSym("align16")},
					[]any{alSym("lbl"), "rt_pal_futex_table"},
					[]any{alSym("zeros"), 8192},
				}
			} else {
				return nil
			}
		}(),
	)
}

// Assemble static runtime `.data` forms for a given builtin closure set without JIT symbols.
func xaBeA64RtDataFor(bcloRefs any) any {
	return xaBeA64RtDataForOpts(bcloRefs, nil)
}

// Emit the Linux AArch64 `_start` entrypoint and raw CLI helpers: parses `--gc-size`/`--sandbox-worker`,
// mmaps TC (`x28`/TPIDR_EL0) and 4 MiB nursery, runs `xa_init_program`, and dispatches `xa-cli-main` or `--call`/`--jit-aln`/`--bench`/`--gc-stats`.
func xaBeA64TrampStartIr() any {
	return xaBeA64TrampStartIrOpts(nil)
}

// Emit `_start` and the CLI dispatcher for AArch64 Linux ELFs (`cli-main-p` drops generic CLI, `dd-p` keeps `--` scan).
func xaBeA64TrampStartIrOptsDd(cliMainP any, ddP any) any {
	return xaAppendFast(
		xaBeA64TrampStartIrP1(),
		xaAppendFast(
			xaBeA64TrampStartIrP2(),
			xaAppendFast(
				xaBeA64TrampStartIrP3Opts(cliMainP, ddP),
				func() any {
					if alTruthy(cliMainP) {
						return xaBeA64TrampStartExitIr()
					} else {
						return xaAppendFast(
							xaBeA64TrampStartCliScanIr(),
							xaAppendFast(
								xaBeA64TrampStartIrP4(),
								xaAppendFast(
									xaBeA64TrampStartIrP5(),
									xaAppendFast(
										xaBeA64TrampStartIrP6(),
										xaAppendFast(
											xaBeA64TrampStartIrP7(),
											xaAppendFast(xaBeA64TrampStartIrP8(), xaBeA64TrampStartIrP9()),
										),
									),
								),
							),
						)
					}
				}(),
			),
		),
	)
}

// Omit generic dispatch when the export table is known to contain the custom CLI entry.
func xaBeA64TrampStartIrOpts(cliMainP any) any {
	return xaBeA64TrampStartIrOptsDd(cliMainP, true)
}

// Part 1 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: Helper: a64_cstr_eq(x0=s1, x1=s2) -> x0=1|0.
// local
func xaBeA64TrampStartIrP1() any {
	return xaStdParseLisp("(lbl\"a64_cstr_eq\")(movz 2 0 0)(lbl\".La_ceq_lp\")(ldr-rb 3 0 2 0)(ldr-rb 4 1 2 0)(cmp-r 3 4)(bcond\"ne\"\".La_ceq_no\")(add-i 2 2 1)(cbnz 3\".La_ceq_lp\")(movz 0 1 0)(ret)(lbl\".La_ceq_no\")(movz 0 0 0)(ret)(lbl\"a64_write_cstr_raw\")(movn 2 0 0)(lbl\".La_wcr_lp\")(add-i 2 2 1)(ldr-rb 3 1 2 0)(cbnz 3\".La_wcr_lp\")(movz 8 64 0)(svc 0)(ret)(lbl\"a64_write_u64\")(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-i 31 31 48)(str-x 0 31 0)(mov-rr 3 29)(movz 4 10 0)(movz 5 0 0)(lbl\".La_wu_lp\")(udiv 6 1 4)(msub 7 6 4 1)(add-i 7 7 48)(sub-i 3 3 1)(str-b 7 3 0)(add-i 5 5 1)(mov-rr 1 6)(cbnz 1\".La_wu_lp\")(lbl\".La_wu_pad\")(cmp-r 5 2)(bcond\"ge\"\".La_wu_wr\")(movz 7 48 0)(sub-i 3 3 1)(str-b 7 3 0)(add-i 5 5 1)(b\".La_wu_pad\")(lbl\".La_wu_wr\")(ldr-x 0 31 0)(mov-rr 1 3)(mov-rr 2 5)(movz 8 64 0)(svc 0)(mov-rr 31 29)(ldp-post 29 30 31 2)(ret)(lbl\"a64_gc_kv\")(mov-rr 21 30)(movz 0 2 0)(bl\"a64_write_cstr_raw\")(movz 0 2 0)(mov-rr 1 19)(movz 2 1 0)(mov-rr 30 21)(b\"a64_write_u64\")(lbl\"_start\")(ldr-x 19 31 0)(add-i 20 31 8)(adr-lbl 16\"rt_cli_argc\")(str-x 19 16 0)(adr-lbl 16\"rt_cli_argv\")(str-x 20 16 0)(add-i 0 19 1)(add-r-lsl 0 20 0 3)(adr-lbl 16\"rt_cli_envp\")(str-x 0 16 0)(bl\"a64_detect_cpu_features\")(movz 21 64 1)(movz 23 0 0)(movz 22 1 0)(lbl\".La_m4a_arg_lp\")(cmp-r 22 19)(bcond\"ge\"\".La_m4a_arg_dn\")(add-r-lsl 9 20 22 3)(ldr-x 9 9 0)(cmp-i 9 0)(bcond\"eq\"\".La_m4a_arg_dn\")(ldr-b 0 9 0)(cmp-i 0 45)(bcond\"ne\"\".La_m4a_arg_nx\")(ldr-b 0 9 1)(cmp-i 0 45)(bcond\"eq\"\".La_m4a_arg_dd\")(cmp-i 0 115)(bcond\"ne\"\".La_m4a_arg_nx\")(ldr-b 0 9 2)(cmp-i 0 0)(bcond\"eq\"\".La_m4a_arg_sz\")(b\".La_m4a_arg_nx\")(lbl\".La_m4a_arg_dd\")(ldr-b 0 9 2)(cmp-i 0 0)(bcond\"eq\"\".La_m4a_arg_dn\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_sbworker\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_m4a_chk_gcsz\")(movz 16 1 0)(adr-lbl 17\"rt_opt_sbworker\")(str-x 16 17 0)(b\".La_m4a_arg_nx\")(lbl\".La_m4a_chk_gcsz\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_gcsize\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_m4a_arg_sz\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_gcthresh\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_m4a_arg_sz\")(b\".La_m4a_arg_nx\")(lbl\".La_m4a_arg_sz\")(add-i 22 22 1)(cmp-r 22 19)(bcond\"ge\"\".La_m4a_arg_dn\")(add-r-lsl 9 20 22 3)")
}

// Part 2 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), continuing into: Allocate 131072B TC via mmap (syscall 222 on Linux AArch64).
// local
func xaBeA64TrampStartIrP2() any {
	return xaStdParseLisp("(ldr-x 9 9 0)(cmp-i 9 0)(bcond\"eq\"\".La_m4a_arg_dn\")(movz 0 0 0)(movz 1 0 0)(movz 3 10 0)(movz 4 16384 1)(lbl\".La_m4a_num_lp\")(add-r 16 9 1)(ldr-b 2 16 0)(cmp-i 2 48)(bcond\"lt\"\".La_m4a_num_dn\")(cmp-i 2 57)(bcond\"gt\"\".La_m4a_num_dn\")(cmp-i 1 18)(bcond\"lt\"\".La_m4a_num_dig\")(mov-rr 0 4)(b\".La_m4a_num_nx\")(lbl\".La_m4a_num_dig\")(sub-i 2 2 48)(mul 0 0 3)(add-r 0 0 2)(cmp-r 0 4)(bcond\"le\"\".La_m4a_num_nx\")(mov-rr 0 4)(lbl\".La_m4a_num_nx\")(add-i 1 1 1)(b\".La_m4a_num_lp\")(lbl\".La_m4a_num_dn\")(cmp-i 1 0)(bcond\"eq\"\".La_m4a_arg_nx\")(movz 3 1 1)(cmp-r 0 3)(bcond\"cs\"\".La_m4a_num_ok\")(mov-rr 0 3)(lbl\".La_m4a_num_ok\")(add-i 0 0 4095)(and-bm 21 0 52 51)(movz 23 1 0)(lbl\".La_m4a_arg_nx\")(add-i 22 22 1)(b\".La_m4a_arg_lp\")(lbl\".La_m4a_arg_dn\")(movz 0 0 0)(movz 1 2 1)(movz 2 3 0)(movz 3 34 0)(movn 4 0 0)(movz 5 0 0)(movz 8 222 0)(svc 0)(cmp-i 0 0)(bcond\"le\"\".La_m4a_oom\")(mov-rr 28 0)(str-x 28 28 0)(msr-tpidr 28)(add-i12 16 28 15)(movz 17 7 0)(str-x 17 16 4040)(mov-rr 0 21)(bl\"rt_w1s_init_heap\")(cmp-i 0 0)(bcond\"le\"\".La_m4a_oom\")(add-r 1 0 21)(str-x 0 28 16)(str-x 1 28 24)(str-x 21 28 32)(mov-rr 27 0)(mov-rr 26 1)(cmp-i 23 0)(bcond\"eq\"\".La_m4a_semi_ok\")(adr-lbl 16\"rt_semi_size\")(str-x 21 16 0)(lbl\".La_m4a_semi_ok\")(mov-rr 0 31)(sub-i12 0 0 1536)(str-x 0 28 504)(adr-lbl 0\"rt_str_empty\")(add-i 0 0 2)(adr-lbl 16\"rt_val_empty_str\")(str-x 0 16 0)(movz 29 0 0)(movz 30 0 0)(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-i 31 31 48)(movz 16 4 0)(stur-x 16 29 -8)(movz 16 7 0)(stur-x 16 29 -16)(stur-x 16 29 -24)(stur-x 16 29 -32)(stur-x 16 29 -40)(movz 19 7 0)(movz 20 7 0)(movz 21 7 0)(movz 22 7 0)")
}

// Initialize telemetry, the top-level program and argv, then look up the custom CLI entry.
// local
func xaBeA64TrampStartIrP3Opts(cliMainP any, ddP any) any {
	return xaAppendFast(
		[]any{
			[]any{alSym("bl"), "rt_sigaction_ign_pipe"},
			[]any{alSym("bl"), "rt_init_main_stk"},
			[]any{alSym("bl"), "rt_cli_env_telemetry"},
			[]any{alSym("tbz"), 0, 0, ".La_env_nogc"},
			[]any{alSym("movz"), 16, 1, 0},
			[]any{alSym("adr-lbl"), 17, "a64_opt_gcstats"},
			[]any{alSym("str-x"), 16, 17, 0},
			[]any{alSym("lbl"), ".La_env_nogc"},
			[]any{alSym("tbz"), 0, 1, ".La_env_noprof"},
			[]any{alSym("movz"), 16, 1, 0},
			[]any{alSym("adr-lbl"), 17, "a64_opt_profile"},
			[]any{alSym("str-x"), 16, 17, 0},
			[]any{alSym("adr-lbl"), 17, "a64_opt_profjson"},
			[]any{alSym("str-x"), 16, 17, 0},
			[]any{alSym("lbl"), ".La_env_noprof"},
			[]any{alSym("adr-lbl"), 0, "a64_str_t_raw"},
			[]any{alSym("movz"), 1, 1, 0},
			[]any{alSym("bl"), "rt_intern_buf"},
			[]any{alSym("adr-lbl"), 16, "rt_val_t"},
			[]any{alSym("str-x"), 0, 16, 0},
		},
		xaAppendFast(
			func() any {
				if alTruthy(ddP) {
					return []any{
						[]any{alSym("movz"), 23, 1, 0},
						[]any{alSym("adr-lbl"), 16, "rt_cli_argc"},
						[]any{alSym("ldr-x"), 24, 16, 0},
						[]any{alSym("adr-lbl"), 16, "rt_cli_argv"},
						[]any{alSym("ldr-x"), 25, 16, 0},
						[]any{alSym("lbl"), ".La_cli_dd_find"},
						[]any{alSym("cmp-r"), 23, 24},
						[]any{alSym("bcond"), "ge", ".La_cli_dd_done"},
						[]any{alSym("add-r-lsl"), 16, 25, 23, 3},
						[]any{alSym("ldr-x"), 0, 16, 0},
						[]any{alSym("cmp-i"), 0, 0},
						[]any{alSym("bcond"), "eq", ".La_cli_dd_done"},
						[]any{alSym("adr-lbl"), 1, "a64_fl_dashdash"},
						[]any{alSym("bl"), "a64_cstr_eq"},
						[]any{alSym("cmp-i"), 0, 0},
						[]any{alSym("bcond"), "ne", ".La_cli_dd_found"},
						[]any{alSym("add-i"), 23, 23, 1},
						[]any{alSym("b"), ".La_cli_dd_find"},
						[]any{alSym("lbl"), ".La_cli_dd_found"},
						[]any{alSym("add-i"), 23, 23, 1},
						[]any{alSym("sub-i"), 24, 24, 1},
						[]any{alSym("lbl"), ".La_cli_dd_build"},
						[]any{alSym("cmp-r"), 24, 23},
						[]any{alSym("bcond"), "lt", ".La_cli_dd_done"},
						[]any{alSym("add-r-lsl"), 16, 25, 24, 3},
						[]any{alSym("ldr-x"), 0, 16, 0},
						[]any{alSym("bl"), "rt_w1s_str_from_cstr"},
						[]any{alSym("adr-lbl"), 16, "rt_user_cli_list"},
						[]any{alSym("ldr-x"), 1, 16, 0},
						[]any{alSym("bl"), "rt_b_cons"},
						[]any{alSym("adr-lbl"), 16, "rt_user_cli_list"},
						[]any{alSym("str-x"), 0, 16, 0},
						[]any{alSym("sub-i"), 24, 24, 1},
						[]any{alSym("b"), ".La_cli_dd_build"},
						[]any{alSym("lbl"), ".La_cli_dd_done"},
					}
				} else {
					return nil
				}
			}(),
			[]any{
				[]any{alSym("bl"), "xa_init_program"},
				[]any{alSym("bl"), "rt_freeze_const_globals"},
				[]any{alSym("adr-lbl"), 16, "rt_opt_sbworker"},
				[]any{alSym("ldr-x"), 16, 16, 0},
				[]any{alSym("cmp-i"), 16, 0},
				[]any{alSym("bcond"), "eq", ".La_cli_sbw_done"},
				[]any{alSym("bl"), "rt_sandbox_worker_main"},
				[]any{alSym("b"), ".La_cli_exit0"},
				[]any{alSym("lbl"), ".La_cli_sbw_done"},
				[]any{alSym("adr-lbl"), 0, "xa_exports_table"},
				[]any{alSym("adr-lbl"), 1, "a64_cstr_xa_cli_main"},
				[]any{alSym("bl"), "rt_find_export"},
				[]any{alSym("cmp-i"), 0, 0},
				[]any{
					alSym("bcond"),
					"eq",
					func() any { if alTruthy(cliMainP) { return ".La_cli_exit0" }; return ".La_cli_nocli" }(),
				},
				[]any{alSym("movz"), 1, 0, 0},
				[]any{alSym("mov-rr"), 2, 31},
				[]any{alSym("bl"), "rt_call_clo"},
				[]any{alSym("mov-rr"), 25, 0},
				[]any{alSym("b"), ".La_cli_after_call"},
			},
		),
	)
}

// Without a custom CLI, validate and scan the native runtime options.
// local
func xaBeA64TrampStartCliScanIr() any {
	return xaStdParseLisp("(lbl\".La_cli_nocli\")(bl\"rt_cli_validate_flags\")(movz 23 1 0)(adr-lbl 16\"rt_cli_argc\")(ldr-x 24 16 0)(adr-lbl 16\"rt_cli_argv\")(ldr-x 25 16 0)(lbl\".La_cli_fl_lp\")(cmp-r 23 24)(bcond\"ge\"\".La_cli_fl_dn\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_fl_dn\")(adr-lbl 1\"a64_fl_dashdash\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_cli_fl_dn\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_gcstats\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_gcsz\")(movz 16 1 0)(adr-lbl 17\"a64_opt_gcstats\")(str-x 16 17 0)(b\".La_cli_fl_nx\")")
}

// Part 4 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: --gc-size / --gc-thresh / -s (skip value).
// local
func xaBeA64TrampStartIrP4() any {
	return xaStdParseLisp("(lbl\".La_cli_chk_gcsz\")(add-r-lsl 16 25 23 3)(ldr-x 9 16 0)(ldr-b 0 9 0)(cmp-i 0 45)(bcond\"ne\"\".La_cli_chk_raw\")(ldr-b 0 9 1)(cmp-i 0 115)(bcond\"ne\"\".La_cli_chk_gcsz2\")(ldr-b 0 9 2)(cmp-i 0 0)(bcond\"eq\"\".La_cli_skip_val\")(b\".La_cli_chk_raw\")(lbl\".La_cli_chk_gcsz2\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_gcsize\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_cli_skip_val\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_gcthresh\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_raw\")(lbl\".La_cli_skip_val\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_raw\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_raw\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_call\")(movz 16 1 0)(adr-lbl 17\"a64_opt_raw\")(str-x 16 17 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_call\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_call\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_arg\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_call_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_arg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_arg\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_iarg\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_w1s_str_from_cstr\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_iarg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_intarg\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_args\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_w1s_str_from_cstr\")(bl\"rt_b_string_to_number\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")")
}

// Part 5 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: --args.
// local
func xaBeA64TrampStartIrP5() any {
	return xaStdParseLisp("(lbl\".La_cli_chk_args\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_args\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_bench\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_w1s_str_from_cstr\")(bl\"rt_b_parse_lisp\")(bl\"rt_cli_args_list\")(stur-x 0 29 -32)(lbl\".La_cli_args_lp\")(ldur-x 0 29 -32)(and-bm 16 0 0 2)(cmp-i 16 1)(bcond\"ne\"\".La_cli_fl_nx\")(bl\"rt_b_car\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(ldur-x 0 29 -32)(bl\"rt_b_cdr\")(stur-x 0 29 -32)(b\".La_cli_args_lp\")(lbl\".La_cli_chk_bench\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_bench\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_filearg\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 9 16 0)(movz 0 0 0)(movz 1 0 0)(movz 3 10 0)(lbl\".La_cli_bn_lp\")(add-r 16 9 1)(ldr-b 2 16 0)(cmp-i 2 0)(bcond\"eq\"\".La_cli_bn_dn\")(sub-i 2 2 48)(cmp-i 2 9)(bcond\"hi\"\".La_cli_bad\")(mul 0 0 3)(add-r 0 0 2)(add-i 1 1 1)(cmp-i 1 18)(bcond\"hi\"\".La_cli_bad\")(b\".La_cli_bn_lp\")(lbl\".La_cli_bn_dn\")(cmp-i 1 0)(bcond\"eq\"\".La_cli_bad\")(adr-lbl 16\"a64_opt_bench\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_filearg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_filearg\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_cli_do_filearg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_filearg2\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_alnfilearg\")(lbl\".La_cli_do_filearg\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_cli_file_arg\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_alnfilearg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_alnfilearg\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_alnmanifest\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_cli_aln_file_arg\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")")
}

// Part 6 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: --aln-manifest.
// local
func xaBeA64TrampStartIrP6() any {
	return xaStdParseLisp("(lbl\".La_cli_chk_alnmanifest\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_alnmanifest\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_out\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_cli_aln_manifest\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_out\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_out\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_outelf\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_out_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_outelf\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_outelf\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_outelfhex\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_outelf_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_outelfhex\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_outelfhex\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_jitaln\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_outelfhex_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_jitaln\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_jitaln\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_prof\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_jit_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_prof\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_profile\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_profj\")(movz 16 1 0)(adr-lbl 17\"a64_opt_profile\")(str-x 16 17 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_profj\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_profjson\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_fmtprog\")(movz 16 1 0)(adr-lbl 17\"a64_opt_profile\")(str-x 16 17 0)(adr-lbl 17\"a64_opt_profjson\")(str-x 16 17 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_fmtprog\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_fmtprog\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_compd\")(movz 16 1 0)(adr-lbl 17\"a64_opt_fmtprog\")(str-x 16 17 0)(b\".La_cli_fl_nx\")")
}

// Part 7 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: --compile-daemon.
// local
func xaBeA64TrampStartIrP7() any {
	return xaStdParseLisp("(lbl\".La_cli_chk_compd\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_compd\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_rinit\")(movz 16 1 0)(adr-lbl 17\"a64_opt_compd\")(str-x 16 17 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_rinit\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_rinit\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_rstep\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_rinit\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_rstep\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_rstep\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_rreply\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_rstep\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_rreply\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_rreply\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_tsep\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_rreply\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_tsep\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_tsep\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_sfile\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_tsep\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_sfile\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_sfile\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_fl_nx\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_sfile\")(str-x 0 16 0)(lbl\".La_cli_fl_nx\")(add-i 23 23 1)(b\".La_cli_fl_lp\")(lbl\".La_cli_fl_dn\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 0 16 0)(bl\"rt_b_reverse\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(movz 25 7 0)(adr-lbl 16\"a64_opt_compd\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_dorepl\")(bl\"rt_cli_run_comp_daemon\")(b\".La_cli_after_call\")")
}

// Part 8 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: Dispatch --repl-init if specified.
// local
func xaBeA64TrampStartIrP8() any {
	return xaStdParseLisp("(lbl\".La_cli_chk_dorepl\")(adr-lbl 16\"a64_opt_rinit\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_dojit\")(adr-lbl 16\"a64_opt_rstep\")(ldr-x 1 16 0)(adr-lbl 16\"a64_opt_rreply\")(ldr-x 2 16 0)(adr-lbl 16\"a64_opt_tsep\")(ldr-x 3 16 0)(adr-lbl 16\"a64_opt_sfile\")(ldr-x 4 16 0)(adr-lbl 16\"a64_opt_raw\")(ldr-x 5 16 0)(bl\"rt_cli_run_repl\")(b\".La_cli_after_call\")(lbl\".La_cli_chk_dojit\")(adr-lbl 16\"a64_opt_jit_cstr\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_docall\")(bl\"rt_cli_aln_file_arg\")(adr-lbl 16\"a64_opt_call_cstr\")(ldr-x 1 16 0)(adr-lbl 16\"rt_cli_call_args\")(ldr-x 2 16 0)(bl\"rt_w2s_jit_cli_exec\")(stur-x 0 29 -24)(adr-lbl 16\"a64_opt_call_cstr\")(ldr-x 1 16 0)(cmp-i 1 0)(bcond\"eq\"\".La_cli_after_call\")(b\".La_cli_print_res\")(lbl\".La_cli_chk_docall\")(adr-lbl 16\"a64_opt_call_cstr\")(ldr-x 1 16 0)(cmp-i 1 0)(bcond\"eq\"\".La_cli_after_call\")(adr-lbl 0\"xa_exports_table\")(bl\"rt_find_export\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_bad_call\")(stur-x 0 29 -16)(adr-lbl 16\"a64_opt_bench\")(ldr-x 23 16 0)(cmp-i 23 0)(bcond\"gt\"\".La_cli_have_it\")(movz 23 1 0)(lbl\".La_cli_have_it\")(mov-rr 24 23)(adr-lbl 16\"a64_opt_bench\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"le\"\".La_cli_blp\")(movz 0 1 0)(adr-lbl 1\"a64_bench_t0\")(movz 8 113 0)(svc 0)(lbl\".La_cli_blp\")(ldur-x 0 29 -16)(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_apply_list\")(stur-x 0 29 -24)(sub-i 23 23 1)(cmp-i 23 0)(bcond\"gt\"\".La_cli_blp\")(adr-lbl 16\"a64_opt_bench\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"le\"\".La_cli_print_res\")(movz 0 1 0)(adr-lbl 1\"a64_bench_t1\")(movz 8 113 0)(svc 0)(adr-lbl 16\"a64_bench_t0\")(adr-lbl 17\"a64_bench_t1\")(ldr-x 0 17 0)(ldr-x 1 16 0)(sub-r 0 0 1)(movz 2 51712 0)(movk 2 15258 1)(mul 0 0 2)(ldr-x 1 17 8)(ldr-x 2 16 8)(sub-r 1 1 2)(add-r 0 0 1)(movz 2 1000 0)(mul 1 24 2)(udiv 0 0 1)(udiv 23 0 2)(msub 24 23 2 0)(movz 0 2 0)(adr-lbl 1\"a64_msg_bench_pfx\")(bl\"a64_write_cstr_raw\")(movz 0 2 0)(mov-rr 1 23)(movz 2 1 0)(bl\"a64_write_u64\")(movz 0 2 0)(adr-lbl 1\"a64_msg_dot\")(bl\"a64_write_cstr_raw\")(movz 0 2 0)(mov-rr 1 24)(movz 2 3 0)(bl\"a64_write_u64\")(movz 0 2 0)(adr-lbl 1\"a64_msg_nl\")(bl\"a64_write_cstr_raw\")")
}

// Emit/print the generic call result, clean up any JIT buffer, then emit the common epilogue.
// local
func xaBeA64TrampStartIrP9() any {
	return xaAppendFast(xaBeA64TrampStartResultIr(), xaBeA64TrampStartExitIr())
}

// Emit the generic dispatcher's result and release any CLI-owned JIT buffer.
// local
func xaBeA64TrampStartResultIr() any {
	return xaStdParseLisp("(lbl\".La_cli_print_res\")(ldur-x 0 29 -24)(adr-lbl 16\"a64_opt_fmtprog\")(ldr-x 1 16 0)(cmp-i 1 0)(bcond\"eq\"\".La_cli_use_raw\")(movz 1 2 0)(b\".La_cli_raw_ok\")(lbl\".La_cli_use_raw\")(adr-lbl 16\"a64_opt_raw\")(ldr-x 1 16 0)(lbl\".La_cli_raw_ok\")(adr-lbl 16\"a64_opt_out_cstr\")(ldr-x 2 16 0)(adr-lbl 16\"a64_opt_outelf_cstr\")(ldr-x 3 16 0)(adr-lbl 16\"a64_opt_outelfhex_cstr\")(ldr-x 4 16 0)(bl\"rt_cli_emit_result\")(bl\"rt_w2s_jit_cli_cleanup\")")
}

// Share profile/GC reports, process exit, and startup failure handling across CLI layouts.
// local
func xaBeA64TrampStartExitIr() any {
	return xaStdParseLisp("(lbl\".La_cli_after_call\")(adr-lbl 16\"a64_opt_profile\")(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_profjson\")(ldr-x 1 16 0)(orr-r 16 0 1)(cmp-i 16 0)(bcond\"eq\"\".La_cli_chk_gcst\")(mov-rr 0 1)(bl\"rt_print_profile\")(lbl\".La_cli_chk_gcst\")(adr-lbl 16\"a64_opt_gcstats\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_exit_ret\")(ldr-x 19 28 144)(ldr-x 2 28 152)(add-r 19 19 2)(adr-lbl 1\"a64_msg_gccoll_pfx\")(bl\"a64_gc_kv\")(ldr-x 19 28 144)(adr-lbl 1\"a64_msg_gc_minor\")(bl\"a64_gc_kv\")(ldr-x 19 28 152)(adr-lbl 1\"a64_msg_gc_major\")(bl\"a64_gc_kv\")(ldr-x 19 28 160)(ldr-x 2 28 16)(sub-r 3 27 2)(add-r 19 19 3)(adr-lbl 1\"a64_msg_gc_alloc\")(bl\"a64_gc_kv\")(ldr-x 19 28 168)(adr-lbl 1\"a64_msg_gc_live\")(bl\"a64_gc_kv\")(adr-lbl 16\"rt_weak_swept\")(ldr-x 19 16 0)(adr-lbl 1\"a64_msg_gc_wswept\")(bl\"a64_gc_kv\")(movz 20 4432 0)(movk 20 1 1)(add-r 20 28 20)(ldr-x 19 20 0)(adr-lbl 1\"a64_msg_gc_tpeak\")(bl\"a64_gc_kv\")(ldr-x 19 20 8)(adr-lbl 1\"a64_msg_gc_plos\")(bl\"a64_gc_kv\")(ldr-x 19 20 16)(adr-lbl 1\"a64_msg_gc_apeak\")(bl\"a64_gc_kv\")(movz 0 2 0)(adr-lbl 1\"a64_msg_nl\")(bl\"a64_write_cstr_raw\")(lbl\".La_cli_exit_ret\")(and-bm 16 25 0 2)(cmp-i 16 0)(bcond\"ne\"\".La_cli_exit0\")(movz 16 3 0)(asrv 0 25 16)(movz 8 94 0)(svc 0)(lbl\".La_cli_exit0\")(movz 0 0 0)(movz 8 94 0)(svc 0)(lbl\".La_cli_bad_call\")(movz 0 2 0)(adr-lbl 1\"a64_msg_bad_call\")(bl\"a64_write_cstr_raw\")(movz 0 1 0)(movz 8 94 0)(svc 0)(lbl\".La_cli_bad\")(movz 0 2 0)(adr-lbl 1\"a64_msg_bad_cli\")(bl\"a64_write_cstr_raw\")(movz 0 2 0)(movz 8 94 0)(svc 0)(lbl\".La_m4a_oom\")(movz 0 2 0)(adr-lbl 1\"a64_msg_init_oom\")(bl\"a64_write_cstr_raw\")(movz 0 1 0)(movz 8 94 0)(svc 0)")
}

// Emit hand-written AArch64 low-level runtime trampolines: `rt_gc_entry`, `rt_call_clo`,
// `rt_call_clo_vec` (fixed tail-jump + variadic counted frame), and `rt_clone_thread` (Linux clone syscall 220).
func xaBeA64TrampCoreIr() any {
	return xaAppendFast(
		xaBeA64TrampCoreIrP1(),
		xaAppendFast(
			xaBeA64TrampCoreIrP2(),
			xaAppendFast(
				xaBeA64TrampCoreIrP3(),
				xaAppendFast(xaBeA64TrampCoreIrP4(), xaBeA64TrampCoreIrP5()),
			),
		),
	)
}

// Part 1 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), starting at: GC entrypoint (counted N=4 frame saving x19..x22).
// local
func xaBeA64TrampCoreIrP1() any {
	return []any{
		[]any{alSym("lbl"), "rt_gc_entry"},
		[]any{alSym("stp-pre"), 29, 30, 31, -2},
		[]any{alSym("mov-rr"), 29, 31},
		[]any{alSym("sub-i"), 31, 31, 48},
		[]any{alSym("movz"), 16, 4, 0},
		[]any{alSym("stp-off"), 19, 16, 29, -2},
		[]any{alSym("stp-off"), 21, 20, 29, -4},
		[]any{alSym("stur-x"), 22, 29, -40},
		[]any{alSym("bl"), "rt_gc_run"},
		[]any{alSym("ldp-off"), 20, 19, 29, -3},
		[]any{alSym("ldp-off"), 22, 21, 29, -5},
		[]any{alSym("mov-rr"), 31, 29},
		[]any{alSym("ldp-post"), 29, 30, 31, 2},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_call_clo"},
		[]any{alSym("and-bm"), 16, 0, 0, 2},
		[]any{alSym("cmp-i"), 16, 4},
		[]any{alSym("bcond"), "ne", "rt_err_notfn"},
		[]any{alSym("ldur-x"), 10, 0, 4},
		[]any{alSym("ldur-x"), 11, 0, 12},
		[]any{alSym("cmn-i"), 11, 1},
		[]any{alSym("bcond"), "ne", ".La_cclo_fixed"},
		[]any{alSym("mov-rr"), 9, 0},
		[]any{alSym("mov-rr"), 0, 1},
		[]any{alSym("mov-rr"), 1, 2},
		[]any{alSym("br"), 10},
		[]any{alSym("lbl"), ".La_cclo_fixed"},
		[]any{alSym("cmp-r"), 1, 11},
		[]any{alSym("bcond"), "ne", "rt_err_arity_clo"},
		[]any{alSym("mov-rr"), 9, 0},
		[]any{alSym("cmp-i"), 1, 8},
		[]any{alSym("bcond"), "le", ".La_cclo_regs"},
		[]any{alSym("sub-i"), 12, 1, 8},
		[]any{alSym("cmp-i"), 12, 1024},
		[]any{alSym("bcond"), "hi", "rt_err_arity"},
		[]any{alSym("str-x"), 12, 28, 200},
		[]any{alSym("add-i"), 13, 28, 512},
		[]any{alSym("add-i"), 14, 2, 64},
		[]any{alSym("movz"), 15, 0, 0},
		[]any{alSym("lbl"), ".La_cclo_xloop"},
		[]any{alSym("cmp-r"), 15, 12},
		[]any{alSym("bcond"), "cs", ".La_cclo_regs"},
		[]any{alSym("add-r-lsl"), 16, 14, 15, 3},
		[]any{alSym("ldr-x"), 17, 16, 0},
		[]any{alSym("add-r-lsl"), 16, 13, 15, 3},
		[]any{alSym("str-x"), 17, 16, 0},
		[]any{alSym("add-i"), 15, 15, 1},
		[]any{alSym("b"), ".La_cclo_xloop"},
		[]any{alSym("lbl"), ".La_cclo_regs"},
		[]any{alSym("mov-rr"), 12, 2},
		[]any{alSym("mov-rr"), 13, 1},
		[]any{alSym("cmp-i"), 13, 1},
		[]any{alSym("bcond"), "lt", ".La_cclo_go"},
		[]any{alSym("ldr-x"), 0, 12, 0},
		[]any{alSym("cmp-i"), 13, 2},
		[]any{alSym("bcond"), "lt", ".La_cclo_go"},
		[]any{alSym("ldr-x"), 1, 12, 8},
		[]any{alSym("cmp-i"), 13, 3},
		[]any{alSym("bcond"), "lt", ".La_cclo_go"},
		[]any{alSym("ldr-x"), 2, 12, 16},
		[]any{alSym("cmp-i"), 13, 4},
		[]any{alSym("bcond"), "lt", ".La_cclo_go"},
		[]any{alSym("ldr-x"), 3, 12, 24},
		[]any{alSym("cmp-i"), 13, 5},
		[]any{alSym("bcond"), "lt", ".La_cclo_go"},
		[]any{alSym("ldr-x"), 4, 12, 32},
		[]any{alSym("cmp-i"), 13, 6},
		[]any{alSym("bcond"), "lt", ".La_cclo_go"},
		[]any{alSym("ldr-x"), 5, 12, 40},
		[]any{alSym("cmp-i"), 13, 7},
		[]any{alSym("bcond"), "lt", ".La_cclo_go"},
		[]any{alSym("ldr-x"), 6, 12, 48},
		[]any{alSym("cmp-i"), 13, 8},
		[]any{alSym("bcond"), "lt", ".La_cclo_go"},
		[]any{alSym("ldr-x"), 7, 12, 56},
		[]any{alSym("lbl"), ".La_cclo_go"},
		[]any{alSym("br"), 10},
		[]any{alSym("lbl"), "rt_tail_guard"},
		[]any{alSym("adr-lbl"), 12, "rt_tail_guard_ret"},
		[]any{alSym("cmp-r"), 30, 12},
		[]any{alSym("bcond"), "ne", ".La_tg_push_new"},
		[]any{alSym("cbz"), 11, ".La_tg_go"},
		[]any{alSym("cmp-i"), 11, 1},
		[]any{alSym("bcond"), "ne", ".La_tg_upd_b"},
		[]any{alSym("ldur-x"), 14, 29, -16},
		[]any{alSym("movz"), 15, 65532, 0},
		[]any{alSym("movk"), 15, 255, 1},
		[]any{alSym("and-r"), 13, 14, 15},
		[]any{alSym("ubfm"), 13, 13, 39, 38},
		[]any{alSym("ubfm"), 14, 14, 24, 63},
		[]any{alSym("ubfm"), 14, 14, 40, 39},
		[]any{alSym("orr-r"), 14, 14, 13},
		[]any{alSym("movz"), 15, 256, 1},
		[]any{alSym("orr-r"), 14, 14, 15},
		[]any{alSym("stur-x"), 14, 29, -16},
		[]any{alSym("b"), ".La_tg_go"},
		[]any{alSym("lbl"), ".La_tg_upd_b"},
	}
}

// Part 2 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), starting at: code in 2..23: set bit `code` in mask_B.
// local
func xaBeA64TrampCoreIrP2() any {
	return xaStdParseLisp("(movz 13 1 0)(lslv 13 13 11)(ldur-x 14 29 -16)(orr-r 14 14 13)(stur-x 14 29 -16)(lbl\".La_tg_go\")(br 10)(lbl\".La_tg_push_new\")(cbz 11\".La_tg_push\")(cmp-i 11 1)(bcond\"ne\"\".La_tg_init_b\")(movz 11 256 1)(b\".La_tg_push\")(lbl\".La_tg_init_b\")(movz 13 1 0)(lslv 11 13 11)(lbl\".La_tg_push\")(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-i 31 31 16)(movz 16 0 0)(stur-x 16 29 -8)(stur-x 11 29 -16)(blr 10)(lbl\"rt_tail_guard_ret\")(ldur-x 14 29 -16)(movz 15 65532 0)(movk 15 255 1)(and-r 12 14 15)(movz 11 0 0)(lbl\".La_tg_p1_lp\")(cbz 12\".La_tg_p2\")(tbz 12 0\".La_tg_p1_sk\")(bl\"rt_tail_guard_chk\")(lbl\".La_tg_p1_sk\")(ubfm 12 12 1 63)(add-i 11 11 1)(b\".La_tg_p1_lp\")(lbl\".La_tg_p2\")(tbz 14 24\".La_tg_p3\")(movz 11 1 0)(bl\"rt_tail_guard_chk\")(lbl\".La_tg_p3\")(ubfm 12 14 25 63)(movz 11 0 0)(lbl\".La_tg_p3_lp\")(cbz 12\".La_tg_done\")(tbz 12 0\".La_tg_p3_sk\")(bl\"rt_tail_guard_chk\")(lbl\".La_tg_p3_sk\")(ubfm 12 12 1 63)(add-i 11 11 1)(b\".La_tg_p3_lp\")(lbl\".La_tg_done\")(str-x 31 28 224)(mov-rr 31 29)(ldp-post 29 30 31 2)(ret)(lbl\"rt_tail_guard_chk\")(str-x 31 28 224)(cbz 11\".La_tg_ok\")(cmp-i 11 1)(bcond\"ne\"\".La_tg_c6\")(and-bm 17 0 0 2)(cbz 17\".La_tg_ok\")(b\"rt_err_i64_val\")(lbl\".La_tg_c6\")(cmp-i 11 6)(bcond\"ne\"\".La_tg_c17\")(cmp-i 0 7)(bcond\"eq\"\".La_tg_ok\")(and-bm 17 0 0 2)(cmp-i 17 1)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_c17\")(cmp-i 11 17)(bcond\"ne\"\".La_tg_c7\")(and-bm 17 0 0 2)(cbz 17\".La_tg_ok\")(cmp-i 17 6)(bcond\"eq\"\".La_tg_ok\")(cmp-i 17 5)(bcond\"ne\"\"rt_err_type\")(ldur-x 17 0 -5)(and-bm 17 17 61 4)(cmp-i 17 216)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_c7\")(cmp-i 11 7)(bcond\"ne\"\".La_tg_tags\")(and-bm 17 0 0 2)(cmp-i 17 5)(bcond\"ne\"\"rt_err_type\")(ldur-x 17 0 -5)(and-bm 17 17 61 4)(cmp-i 17 104)(bcond\"eq\"\".La_tg_ok\")(cmp-i 17 120)(bcond\"eq\"\".La_tg_ok\")(cmp-i 17 152)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_tags\")(and-bm 17 0 0 2)(cmp-i 11 3)(bcond\"ne\"\".La_tg_t4\")(cmp-i 17 2)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_t4\")(cmp-i 11 4)(bcond\"ne\"\".La_tg_t5\")(cmp-i 17 3)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_t5\")(cmp-i 11 5)(bcond\"ne\"\".La_tg_t9\")")
}

// Part 3 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), continuing into: Vector closure trampoline: rt_call_clo_vec(x0=clo, x1=args_vec) -> x0...
// local
func xaBeA64TrampCoreIrP3() any {
	return xaStdParseLisp("(cmp-i 17 1)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_t9\")(cmp-i 11 9)(bcond\"ne\"\".La_tg_t18\")(cmp-i 17 4)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_t18\")(cmp-i 11 18)(bcond\"ne\"\".La_tg_sub\")(cmp-i 17 6)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_sub\")(cmp-i 17 5)(bcond\"ne\"\"rt_err_type\")(ldur-x 17 0 -5)(and-bm 17 17 61 4)(cmp-i 11 2)(bcond\"ne\"\".La_tg_s8\")(cmp-i 17 216)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s8\")(cmp-i 11 8)(bcond\"ne\"\".La_tg_s10\")(cmp-i 17 168)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s10\")(cmp-i 11 10)(bcond\"ne\"\".La_tg_s11\")(cmp-i 17 200)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s11\")(cmp-i 11 11)(bcond\"ne\"\".La_tg_s12\")(cmp-i 17 72)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s12\")(cmp-i 11 12)(bcond\"ne\"\".La_tg_s13\")(cmp-i 17 136)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s13\")(cmp-i 11 13)(bcond\"ne\"\".La_tg_s14\")(cmp-i 17 56)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s14\")(cmp-i 11 14)(bcond\"ne\"\".La_tg_s15\")(cmp-i 17 88)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s15\")(cmp-i 11 15)(bcond\"ne\"\".La_tg_s16\")(cmp-i 17 184)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s16\")(cmp-i 11 16)(bcond\"ne\"\".La_tg_s19\")(cmp-i 17 248)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s19\")(cmp-i 11 19)(bcond\"ne\"\".La_tg_s20\")(cmp-i 17 176)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s20\")(cmp-i 11 20)(bcond\"ne\"\".La_tg_s21\")(cmp-i 17 120)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s21\")(cmp-i 11 21)(bcond\"ne\"\".La_tg_s22\")(cmp-i 17 152)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s22\")(cmp-i 11 22)(bcond\"ne\"\".La_tg_s23\")(cmp-i 17 64)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s23\")(cmp-i 11 23)(bcond\"ne\"\"rt_err_type\")(cmp-i 17 96)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_ok\")(ret)(lbl\"rt_call_clo_vec\")(and-bm 16 0 0 2)(cmp-i 16 4)(bcond\"ne\"\"rt_err_notfn\")(and-bm 16 1 0 2)(cmp-i 16 5)(bcond\"ne\"\"rt_err_not_vec\")(ldur-x 16 1 -5)(and-bm 16 16 61 4)(cmp-i 16 104)(bcond\"ne\"\"rt_err_not_vec\")(ldur-x 10 0 4)(ldur-x 11 0 12)(ldur-x 12 1 3)(add-i 13 1 11)(cmp-i 12 1032)(bcond\"hi\"\"rt_err_arity\")(cmn-i 11 1)(bcond\"eq\"\".La_ccv_var\")")
}

// Part 4 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), starting at: Fixed-arity tail-jump path.
// local
func xaBeA64TrampCoreIrP4() any {
	return xaStdParseLisp("(cmp-r 12 11)(bcond\"ne\"\".La_ccv_arerr\")(mov-rr 9 0)(cmp-i 12 8)(bcond\"le\"\".La_ccv_regs\")(sub-i 14 12 8)(str-x 14 28 200)(add-i 15 28 512)(add-i 16 13 64)(movz 17 0 0)(lbl\".La_ccv_xlp\")(cmp-r 17 14)(bcond\"cs\"\".La_ccv_regs\")(add-r-lsl 0 16 17 3)(ldr-x 1 0 0)(add-r-lsl 0 15 17 3)(str-x 1 0 0)(add-i 17 17 1)(b\".La_ccv_xlp\")(lbl\".La_ccv_regs\")(cmp-i 12 1)(bcond\"lt\"\".La_ccv_go\")(ldr-x 0 13 0)(cmp-i 12 2)(bcond\"lt\"\".La_ccv_go\")(ldr-x 1 13 8)(cmp-i 12 3)(bcond\"lt\"\".La_ccv_go\")(ldr-x 2 13 16)(cmp-i 12 4)(bcond\"lt\"\".La_ccv_go\")(ldr-x 3 13 24)(cmp-i 12 5)(bcond\"lt\"\".La_ccv_go\")(ldr-x 4 13 32)(cmp-i 12 6)(bcond\"lt\"\".La_ccv_go\")(ldr-x 5 13 40)(cmp-i 12 7)(bcond\"lt\"\".La_ccv_go\")(ldr-x 6 13 48)(cmp-i 12 8)(bcond\"lt\"\".La_ccv_go\")(ldr-x 7 13 56)(lbl\".La_ccv_go\")(br 10)(lbl\".La_ccv_arerr\")(mov-rr 1 12)(b\"rt_err_arity_clo\")(lbl\".La_ccv_var\")(orr-bm 14 12 0 0)(add-i 15 14 1)(movz 16 3 0)(lslv 15 15 16)(ldr-x 16 28 504)(cmp-i 16 0)(bcond\"eq\"\".La_ccv_stk_ok\")(add-i 16 16 16)(add-r 16 16 15)(cmp-sp 31 16)(bcond\"ls\"\"rt_sb_stack_err\")(lbl\".La_ccv_stk_ok\")(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-ext 31 31 15)(stur-x 14 29 -8)(movz 16 7 0)(stur-x 16 29 -16)(movz 15 0 0)(lbl\".La_ccv_vlp\")(cmp-r 15 12)(bcond\"cs\"\".La_ccv_vcall\")(add-r-lsl 16 13 15 3)(ldr-x 17 16 0)(movz 16 3 0)(lslv 16 15 16)(add-ext 16 31 16)(str-x 17 16 0)(add-i 15 15 1)(b\".La_ccv_vlp\")(lbl\".La_ccv_vcall\")(mov-rr 9 0)(mov-rr 0 12)(mov-rr 1 31)(blr 10)(ldr-x 16 28 224)(cmp-r 16 29)(bcond\"ne\"\".La_ccv_nomv\")(ldr-x 16 29 0)(str-x 16 28 224)(lbl\".La_ccv_nomv\")(mov-rr 31 29)(ldp-post 29 30 31 2)(ret)(lbl\"rt_clone_thread\")(and-bm 2 2 60 59)(sub-i 9 2 32)(str-x 0 9 0)(str-x 1 9 8)(str-x 3 9 16)(str-x 31 9 24)")
}

// Part 5 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), starting at: clone(CLONE_VM|CLONE_FS|CLONE_FILES|CLONE_SIGHAND|CLONE_THREAD|CLONE_...
// local
func xaBeA64TrampCoreIrP5() any {
	return xaStdParseLisp("(movz 0 3840 0)(movk 0 5 1)(mov-rr 1 9)(movz 2 0 0)(movz 3 0 0)(movz 4 0 0)(movz 8 220 0)(svc 0)(cmp-i 0 0)(bcond\"eq\"\".La_clone_child\")(ret)(lbl\".La_clone_child\")(ldr-x 9 31 0)(ldr-x 0 31 8)(ldr-x 28 31 16)(add-i 31 31 32)(msr-tpidr 28)(str-x 28 28 0)(movz 29 0 0)(movz 19 7 0)(movz 20 7 0)(movz 21 7 0)(movz 22 7 0)(ldr-x 27 28 16)(ldr-x 26 28 24)(ldr-x 16 28 504)(cmp-i 16 0)(bcond\"ne\"\".La_clone_sg_ok\")(sub-i12 16 31 64)(str-x 16 28 504)(lbl\".La_clone_sg_ok\")(blr 9)(movz 0 0 0)(movz 8 93 0)(svc 0)")
}

// Emit AArch64 error-boundary and non-local return trampolines: `rt_b_xa_try`, `rt_try_catch`,
// `rt_bad_ret`, and `rt_unwind_return` (saving/restoring callee regs, catch barrier, and arena depth).
func xaBeA64TrampTryIr() any {
	return xaBeA64TrampTryIrOpts(nil)
}

// Emit the AArch64 try trampolines. ffi-p (relocatable objects with C FFI or --lib) also saves TC[70064]
// (ffi-cleanup-top) at try entry in the free frame slot [x29-248] and, when the try catches a trap, unwinds the
// c-str buffers marshaled inside the thunk back to that saved top (static builds keep the plain trampoline).
func xaBeA64TrampTryIrOpts(ffiP any) any {
	return xaAppendFast(
		xaBeA64TrampTryIrA(),
		xaAppendFast(
			func() any {
				if alTruthy(ffiP) {
					return []any{
						[]any{alSym("add-i12"), 16, 28, 17},
						[]any{alSym("ldr-x"), 16, 16, 432},
						[]any{alSym("stur-x"), 16, 29, -248},
					}
				} else {
					return nil
				}
			}(),
			xaAppendFast(
				xaBeA64TrampTryIrB(),
				xaAppendFast(
					func() any { if alTruthy(ffiP) { return xaBeA64TrampTryFfiUnwind() }; return nil }(),
					xaBeA64TrampTryIrC(),
				),
			),
		),
	)
}

// On a caught trap, unwind the c-str cleanup list (TC[70064]) back to the top saved at try entry.
func xaBeA64TrampTryFfiUnwind() any {
	return []any{
		[]any{alSym("add-i12"), 16, 28, 17},
		[]any{alSym("ldr-x"), 16, 16, 432},
		[]any{alSym("ldur-x"), 0, 29, -248},
		[]any{alSym("cmp-r"), 16, 0},
		[]any{alSym("bcond"), "eq", ".La_try_noffi"},
		[]any{alSym("bl"), "rt_ffi_cleanup_unwind"},
		[]any{alSym("lbl"), ".La_try_noffi"},
	}
}

// Try trampoline segment A: rt_b_xa_try entry, frame setup, and the callee-saved register and TC state saves.
func xaBeA64TrampTryIrA() any {
	return []any{
		[]any{alSym("lbl"), "rt_b_xa_try"},
		[]any{alSym("ldr-x"), 16, 28, 320},
		[]any{alSym("cmp-i"), 16, 0},
		[]any{alSym("bcond"), "eq", ".La_try_mok"},
		[]any{alSym("cmp-i"), 16, 3},
		[]any{alSym("bcond"), "ne", ".La_try_nested_err"},
		[]any{alSym("lbl"), ".La_try_mok"},
		[]any{alSym("and-bm"), 16, 0, 0, 2},
		[]any{alSym("cmp-i"), 16, 4},
		[]any{alSym("bcond"), "ne", ".La_try_notfn"},
		[]any{alSym("ldr-x"), 16, 28, 504},
		[]any{alSym("cmp-sp"), 31, 16},
		[]any{alSym("bcond"), "ls", "rt_sb_stack_err"},
		[]any{alSym("stp-pre"), 29, 30, 31, -2},
		[]any{alSym("mov-rr"), 29, 31},
		[]any{alSym("sub-i"), 31, 31, 320},
		[]any{alSym("movz"), 16, 6, 0},
		[]any{alSym("stur-x"), 16, 29, -8},
		[]any{alSym("stur-x"), 19, 29, -16},
		[]any{alSym("stur-x"), 20, 29, -24},
		[]any{alSym("stur-x"), 21, 29, -32},
		[]any{alSym("stur-x"), 22, 29, -40},
		[]any{alSym("stur-x"), 0, 29, -48},
		[]any{alSym("movz"), 16, 7, 0},
		[]any{alSym("stur-x"), 16, 29, -56},
		[]any{alSym("stur-x"), 23, 29, -64},
		[]any{alSym("stur-x"), 24, 29, -72},
		[]any{alSym("stur-x"), 25, 29, -80},
		[]any{alSym("stur-d"), 8, 29, -88},
		[]any{alSym("stur-d"), 9, 29, -96},
		[]any{alSym("stur-d"), 10, 29, -104},
		[]any{alSym("stur-d"), 11, 29, -112},
		[]any{alSym("stur-d"), 12, 29, -120},
		[]any{alSym("stur-d"), 13, 29, -128},
		[]any{alSym("stur-d"), 14, 29, -136},
		[]any{alSym("stur-d"), 15, 29, -144},
		[]any{alSym("ldr-x"), 16, 28, 320},
		[]any{alSym("stur-x"), 16, 29, -152},
		[]any{alSym("ldr-x"), 16, 28, 344},
		[]any{alSym("stur-x"), 16, 29, -160},
		[]any{alSym("ldr-x"), 16, 28, 352},
		[]any{alSym("stur-x"), 16, 29, -168},
		[]any{alSym("ldr-x"), 16, 28, 360},
		[]any{alSym("stur-x"), 16, 29, -176},
		[]any{alSym("ldr-x"), 16, 28, 376},
		[]any{alSym("stur-x"), 16, 29, -184},
		[]any{alSym("ldr-x"), 16, 28, 384},
		[]any{alSym("stur-x"), 16, 29, -192},
		[]any{alSym("ldr-x"), 16, 28, 392},
		[]any{alSym("stur-x"), 16, 29, -200},
		[]any{alSym("ldr-x"), 16, 28, 208},
		[]any{alSym("stur-x"), 16, 29, -208},
		[]any{alSym("ldr-x"), 16, 28, 224},
		[]any{alSym("stur-x"), 16, 29, -216},
		[]any{alSym("ldr-x"), 16, 28, 504},
		[]any{alSym("stur-x"), 16, 29, -224},
		[]any{alSym("ldr-x"), 16, 28, 496},
		[]any{alSym("stur-x"), 16, 29, -240},
		[]any{alSym("add-i12"), 17, 28, 15},
		[]any{alSym("ldr-x"), 16, 17, 4056},
		[]any{alSym("stur-x"), 16, 29, -232},
	}
}

// Try trampoline segment B: catch barrier and handler install, thunk call, normal-return restore, and the
// rt_try_catch TC restore.
func xaBeA64TrampTryIrB() any {
	return xaAppendFast(xaBeA64TrampTryIrBP1(), xaBeA64TrampTryIrBP2())
}

// Part 1 of 2 of the `xa-be-a64-tramp-try-ir-b` instruction list (concatenated in order), continuing into: Install catch barrier record on [x28+208] BEFORE publishing new unwin...
// local
func xaBeA64TrampTryIrBP1() any {
	return xaStdParseLisp("(ldr-x 16 17 1960)(str-x 16 31 0)(ldr-x 16 17 4088)(str-x 16 31 8)(ldr-x 16 17 1968)(str-x 16 31 24)(add-i12 17 28 17)(ldr-x 16 17 64)(str-x 16 31 16)(ldr-x 16 17 24)(str-x 16 31 32)(ldr-x 16 17 32)(str-x 16 31 40)(ldr-x 16 17 40)(str-x 16 31 48)(ldr-x 16 17 48)(str-x 16 31 56)(ldr-x 16 17 56)(str-x 16 31 64)(ldr-x 9 28 208)(cmp-i 9 0)(bcond\"eq\"\".La_try_cb_zero\")(add-i 10 9 32)(add-i12 11 28 15)(add-i 11 11 1952)(cmp-r 10 11)(bcond\"ne\"\".La_try_cb_nj\")(add-i12 10 28 16)(add-i 10 10 1088)(b\".La_try_cb_push\")(lbl\".La_try_cb_nj\")(add-i12 11 28 17)(cmp-r 10 11)(bcond\"cs\"\"rt_err_catch_depth\")(b\".La_try_cb_push\")(lbl\".La_try_cb_zero\")(add-i12 10 28 2)(add-i 10 10 512)(lbl\".La_try_cb_push\")(str-x 9 10 0)(str-x 29 10 8)(mov-rr 16 31)(str-x 16 10 16)(adr-lbl 16\"rt_bad_ret\")(str-x 16 10 24)(str-x 10 28 208)(str-x 29 28 344)(mov-rr 16 31)(str-x 16 28 352)(adr-lbl 16\"rt_try_catch\")(str-x 16 28 360)(str-x 23 28 376)(str-x 24 28 384)(str-x 25 28 392)(add-i12 17 28 17)(str-x 31 17 24)(str-x 31 17 32)(str-x 31 17 40)(str-x 31 17 48)(str-x 31 17 56)(str-x 31 17 64)(ldr-x 16 28 400)(add-i12 17 28 15)(str-x 16 17 1968)(sub-i12 16 31 256)(mov-rr 17 31)(cmp-r 16 17)(bcond\"cc\"\".La_try_nw\")(movz 16 0 0)(lbl\".La_try_nw\")(ldr-x 17 28 504)(cmp-i 17 0)(bcond\"eq\"\".La_try_fok\")(cmp-r 16 17)(bcond\"cs\"\".La_try_fok\")(mov-rr 16 17)(lbl\".La_try_fok\")(str-x 16 28 504)(movz 16 3 0)(str-x 16 28 320)(ldur-x 0 29 -48)(movz 1 0 0)(mov-rr 2 31)(bl\"rt_call_clo\")")
}

// Part 2 of 2 of the `xa-be-a64-tramp-try-ir-b` instruction list (concatenated in order), starting at: Normal return.
// local
func xaBeA64TrampTryIrBP2() any {
	return []any{
		[]any{alSym("stur-x"), 0, 29, -48},
		[]any{alSym("ldur-x"), 16, 29, -152},
		[]any{alSym("str-x"), 16, 28, 320},
		[]any{alSym("ldur-x"), 16, 29, -160},
		[]any{alSym("str-x"), 16, 28, 344},
		[]any{alSym("ldur-x"), 16, 29, -168},
		[]any{alSym("str-x"), 16, 28, 352},
		[]any{alSym("ldur-x"), 16, 29, -176},
		[]any{alSym("str-x"), 16, 28, 360},
		[]any{alSym("ldur-x"), 16, 29, -184},
		[]any{alSym("str-x"), 16, 28, 376},
		[]any{alSym("ldur-x"), 16, 29, -192},
		[]any{alSym("str-x"), 16, 28, 384},
		[]any{alSym("ldur-x"), 16, 29, -200},
		[]any{alSym("str-x"), 16, 28, 392},
		[]any{alSym("ldur-x"), 16, 29, -208},
		[]any{alSym("str-x"), 16, 28, 208},
		[]any{alSym("ldur-x"), 16, 29, -216},
		[]any{alSym("str-x"), 16, 28, 224},
		[]any{alSym("ldur-x"), 16, 29, -224},
		[]any{alSym("str-x"), 16, 28, 504},
		[]any{alSym("ldur-x"), 16, 29, -240},
		[]any{alSym("str-x"), 16, 28, 496},
		[]any{alSym("add-i12"), 17, 28, 15},
		[]any{alSym("ldr-x"), 16, 31, 0},
		[]any{alSym("str-x"), 16, 17, 1960},
		[]any{alSym("ldr-x"), 16, 31, 8},
		[]any{alSym("str-x"), 16, 17, 4088},
		[]any{alSym("ldr-x"), 16, 31, 24},
		[]any{alSym("str-x"), 16, 17, 1968},
		[]any{alSym("add-i12"), 17, 28, 17},
		[]any{alSym("ldr-x"), 16, 31, 16},
		[]any{alSym("str-x"), 16, 17, 64},
		[]any{alSym("ldr-x"), 16, 31, 32},
		[]any{alSym("str-x"), 16, 17, 24},
		[]any{alSym("ldr-x"), 16, 31, 40},
		[]any{alSym("str-x"), 16, 17, 32},
		[]any{alSym("ldr-x"), 16, 31, 48},
		[]any{alSym("str-x"), 16, 17, 40},
		[]any{alSym("ldr-x"), 16, 31, 56},
		[]any{alSym("str-x"), 16, 17, 48},
		[]any{alSym("ldr-x"), 16, 31, 64},
		[]any{alSym("str-x"), 16, 17, 56},
		[]any{alSym("str-x"), 31, 28, 200},
		[]any{alSym("adr-lbl"), 0, "a64_str_ok_raw"},
		[]any{alSym("movz"), 1, 2, 0},
		[]any{alSym("bl"), "rt_intern_buf"},
		[]any{alSym("stur-x"), 0, 29, -56},
		[]any{alSym("b"), ".La_try_mkvec"},
		[]any{alSym("lbl"), "rt_try_catch"},
		[]any{alSym("ldr-x"), 29, 28, 344},
		[]any{alSym("ldr-x"), 16, 28, 352},
		[]any{alSym("mov-rr"), 31, 16},
		[]any{alSym("ldur-x"), 19, 29, -16},
		[]any{alSym("ldur-x"), 20, 29, -24},
		[]any{alSym("ldur-x"), 21, 29, -32},
		[]any{alSym("ldur-x"), 22, 29, -40},
		[]any{alSym("stur-x"), 0, 29, -48},
		[]any{alSym("ldur-x"), 16, 29, -152},
		[]any{alSym("str-x"), 16, 28, 320},
		[]any{alSym("ldur-x"), 16, 29, -160},
		[]any{alSym("str-x"), 16, 28, 344},
		[]any{alSym("ldur-x"), 16, 29, -168},
		[]any{alSym("str-x"), 16, 28, 352},
		[]any{alSym("ldur-x"), 16, 29, -176},
		[]any{alSym("str-x"), 16, 28, 360},
		[]any{alSym("ldur-x"), 16, 29, -184},
		[]any{alSym("str-x"), 16, 28, 376},
		[]any{alSym("ldur-x"), 16, 29, -192},
		[]any{alSym("str-x"), 16, 28, 384},
		[]any{alSym("ldur-x"), 16, 29, -200},
		[]any{alSym("str-x"), 16, 28, 392},
		[]any{alSym("ldur-x"), 16, 29, -208},
		[]any{alSym("str-x"), 16, 28, 208},
		[]any{alSym("ldur-x"), 16, 29, -216},
		[]any{alSym("str-x"), 16, 28, 224},
		[]any{alSym("ldur-x"), 16, 29, -224},
		[]any{alSym("str-x"), 16, 28, 504},
		[]any{alSym("ldur-x"), 16, 29, -240},
		[]any{alSym("str-x"), 16, 28, 496},
		[]any{alSym("add-i12"), 17, 28, 15},
		[]any{alSym("ldr-x"), 16, 31, 0},
		[]any{alSym("str-x"), 16, 17, 1960},
		[]any{alSym("ldr-x"), 16, 31, 8},
		[]any{alSym("str-x"), 16, 17, 4088},
		[]any{alSym("ldr-x"), 16, 31, 24},
		[]any{alSym("str-x"), 16, 17, 1968},
		[]any{alSym("add-i12"), 17, 28, 17},
		[]any{alSym("ldr-x"), 16, 31, 16},
		[]any{alSym("str-x"), 16, 17, 64},
		[]any{alSym("ldr-x"), 16, 31, 32},
		[]any{alSym("str-x"), 16, 17, 24},
		[]any{alSym("ldr-x"), 16, 31, 40},
		[]any{alSym("str-x"), 16, 17, 32},
		[]any{alSym("ldr-x"), 16, 31, 48},
		[]any{alSym("str-x"), 16, 17, 40},
		[]any{alSym("ldr-x"), 16, 31, 56},
		[]any{alSym("str-x"), 16, 17, 48},
		[]any{alSym("ldr-x"), 16, 31, 64},
		[]any{alSym("str-x"), 16, 17, 56},
		[]any{alSym("str-x"), 31, 28, 200},
	}
}

// Try trampoline segment C: arena unwind, result vector build, epilogue, rt_bad_ret, and rt_unwind_return.
func xaBeA64TrampTryIrC() any {
	return []any{
		[]any{alSym("add-i12"), 16, 28, 15},
		[]any{alSym("ldr-x"), 16, 16, 4056},
		[]any{alSym("ldur-x"), 17, 29, -232},
		[]any{alSym("cmp-r"), 16, 17},
		[]any{alSym("bcond"), "ls", ".La_try_noar"},
		[]any{alSym("mov-rr"), 0, 29},
		[]any{alSym("movz"), 1, 0, 0},
		[]any{alSym("bl"), "rt_arena_unwind_to"},
		[]any{alSym("lbl"), ".La_try_noar"},
		[]any{alSym("adr-lbl"), 0, "a64_str_err_raw"},
		[]any{alSym("movz"), 1, 3, 0},
		[]any{alSym("bl"), "rt_intern_buf"},
		[]any{alSym("stur-x"), 0, 29, -56},
		[]any{alSym("lbl"), ".La_try_mkvec"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("sub-i"), 1, 29, 56},
		[]any{alSym("bl"), "rt_b_vec"},
		[]any{alSym("ldp-off"), 20, 19, 29, -3},
		[]any{alSym("ldp-off"), 22, 21, 29, -5},
		[]any{alSym("ldur-x"), 23, 29, -64},
		[]any{alSym("ldp-off"), 25, 24, 29, -10},
		[]any{alSym("ldp-d-off"), 9, 8, 29, -12},
		[]any{alSym("ldp-d-off"), 11, 10, 29, -14},
		[]any{alSym("ldp-d-off"), 13, 12, 29, -16},
		[]any{alSym("ldp-d-off"), 15, 14, 29, -18},
		[]any{alSym("mov-rr"), 31, 29},
		[]any{alSym("ldp-post"), 29, 30, 31, 2},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), ".La_try_notfn"},
		[]any{alSym("adr-lbl"), 0, "a64_d_msg_bad_try"},
		[]any{alSym("add-i"), 0, 0, 2},
		[]any{alSym("b"), "rt_fatal_str"},
		[]any{alSym("lbl"), ".La_try_nested_err"},
		[]any{alSym("adr-lbl"), 0, "a64_d_msg_sb_try"},
		[]any{alSym("add-i"), 0, 0, 2},
		[]any{alSym("b"), "rt_fatal_str"},
		[]any{alSym("lbl"), "rt_bad_ret"},
		[]any{alSym("adr-lbl"), 0, "a64_d_msg_bad_ret"},
		[]any{alSym("add-i"), 0, 0, 2},
		[]any{alSym("b"), "rt_fatal_str"},
		[]any{alSym("lbl"), "rt_unwind_return"},
		[]any{alSym("ldr-x"), 9, 28, 208},
		[]any{alSym("cmp-i"), 9, 0},
		[]any{alSym("bcond"), "eq", "rt_bad_ret"},
		[]any{alSym("add-i12"), 16, 28, 15},
		[]any{alSym("ldr-x"), 16, 16, 4056},
		[]any{alSym("cmp-i"), 16, 0},
		[]any{alSym("bcond"), "eq", ".La_ur_noarena"},
		[]any{alSym("stp-pre"), 0, 9, 31, -2},
		[]any{alSym("ldr-x"), 0, 9, 8},
		[]any{alSym("mov-rr"), 1, 9},
		[]any{alSym("bl"), "rt_arena_unwind_to"},
		[]any{alSym("ldp-post"), 0, 9, 31, 2},
		[]any{alSym("lbl"), ".La_ur_noarena"},
		[]any{alSym("ldr-x"), 10, 9, 0},
		[]any{alSym("str-x"), 10, 28, 208},
		[]any{alSym("ldr-x"), 29, 9, 8},
		[]any{alSym("ldr-x"), 16, 9, 16},
		[]any{alSym("mov-rr"), 31, 16},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("ldr-x"), 16, 9, 24},
		[]any{alSym("br"), 16},
	}
}

// Compact non-JIT AArch64 `rt_sb_longjmp` + raw-mode `rt_jit_invoke_tramp` (omits 1.6 KB sandbox JIT handler).
func xaBeA64TrampSbRawIr(sbljP any, shaniP any, crc32cP any, cpuDetP any) any {
	return xaAppendFast(
		func() any {
			if alTruthy(sbljP) {
				return []any{
					[]any{alSym("lbl"), "rt_jit_invoke_tramp"},
					[]any{alSym("cbnz"), 3, ".La_jit_raw_deny"},
					[]any{alSym("mov-rr"), 10, 0},
					[]any{alSym("movz"), 16, 0, 0},
					[]any{alSym("str-x"), 16, 28, 200},
					[]any{alSym("cmp-i"), 1, 8},
					[]any{alSym("bcond"), "gt", "rt_err_arity"},
					[]any{alSym("b"), ".La_cclo_regs"},
					[]any{alSym("lbl"), ".La_jit_raw_deny"},
					[]any{alSym("movz"), 0, 7, 0},
					[]any{alSym("ret")},
					[]any{alSym("lbl"), "rt_sb_longjmp"},
					[]any{alSym("ldr-x"), 29, 28, 344},
					[]any{alSym("ldr-x"), 16, 28, 352},
					[]any{alSym("mov-rr"), 31, 16},
					[]any{alSym("ldr-x"), 23, 28, 376},
					[]any{alSym("ldr-x"), 24, 28, 384},
					[]any{alSym("ldr-x"), 25, 28, 392},
					[]any{alSym("ldr-x"), 16, 28, 360},
					[]any{alSym("br"), 16},
				}
			} else {
				return nil
			}
		}(),
		xaAppendFast(
			func() any { if alTruthy(shaniP) { return xaBeA64TrampSha256HwIr() }; return nil }(),
			xaAppendFast(
				func() any { if alTruthy(crc32cP) { return xaBeA64TrampCrc32cHwIr() }; return nil }(),
				func() any { if alTruthy(cpuDetP) { return xaBeA64TrampCpuDetectIr() }; return nil }(),
			),
		),
	)
}

// Emit AArch64 JIT/sandbox invocation and unwind trampolines plus optional hardware SHA-256, CRC32C, and CPU detect.
func xaBeA64TrampSbIrOptsCpu(shaniP any, crc32cP any, cpuDetP any) any {
	return xaAppendFast(
		xaBeA64TrampSbIrP1(),
		xaAppendFast(
			xaBeA64TrampSbIrP2(),
			xaAppendFast(
				xaBeA64TrampSbIrP3(),
				xaAppendFast(
					xaBeA64TrampSbIrP4(),
					xaAppendFast(
						func() any { if alTruthy(shaniP) { return xaBeA64TrampSha256HwIr() }; return nil }(),
						xaAppendFast(
							func() any { if alTruthy(crc32cP) { return xaBeA64TrampCrc32cHwIr() }; return nil }(),
							func() any { if alTruthy(cpuDetP) { return xaBeA64TrampCpuDetectIr() }; return nil }(),
						),
					),
				),
			),
		),
	)
}

// Emit AArch64 JIT/sandbox invocation and unwind trampolines plus optional hardware SHA-256 and CRC32C leaves.
func xaBeA64TrampSbIrOpts(shaniP any, crc32cP any) any {
	return xaBeA64TrampSbIrOptsCpu(shaniP, crc32cP, true)
}

// Part 1 of 4 of the `xa-be-a64-tramp-sb-ir` instruction list (concatenated in order), starting at: rt_jit_invoke_tramp(x0=entry, x1=argc, x2=argv_i, x3=sb_mode, x4=fuel...
// local
func xaBeA64TrampSbIrP1() any {
	return xaStdParseLisp("(lbl\"rt_jit_invoke_tramp\")(cmp-i 3 0)(bcond\"ne\"\".La_jit_sb\")(mov-rr 9 0)(mov-rr 13 1)(mov-rr 12 2)(cmp-i 13 8)(bcond\"le\"\".La_jit0_regs\")(sub-i 14 13 8)(cmp-i 14 1024)(bcond\"hi\"\"rt_err_arity\")(str-x 14 28 200)(add-i 15 28 512)(add-i 16 12 64)(movz 17 0 0)(lbl\".La_jit0_xlp\")(cmp-r 17 14)(bcond\"cs\"\".La_jit0_regs\")(add-r-lsl 0 16 17 3)(ldr-x 1 0 0)(add-r-lsl 0 15 17 3)(str-x 1 0 0)(add-i 17 17 1)(b\".La_jit0_xlp\")(lbl\".La_jit0_regs\")(cmp-i 13 1)(bcond\"lt\"\".La_jit0_go\")(ldr-x 0 12 0)(cmp-i 13 2)(bcond\"lt\"\".La_jit0_go\")(ldr-x 1 12 8)(cmp-i 13 3)(bcond\"lt\"\".La_jit0_go\")(ldr-x 2 12 16)(cmp-i 13 4)(bcond\"lt\"\".La_jit0_go\")(ldr-x 3 12 24)(cmp-i 13 5)(bcond\"lt\"\".La_jit0_go\")(ldr-x 4 12 32)(cmp-i 13 6)(bcond\"lt\"\".La_jit0_go\")(ldr-x 5 12 40)(cmp-i 13 7)(bcond\"lt\"\".La_jit0_go\")(ldr-x 6 12 48)(cmp-i 13 8)(bcond\"lt\"\".La_jit0_go\")(ldr-x 7 12 56)(lbl\".La_jit0_go\")(br 9)(lbl\".La_jit_sb\")(ldr-x 16 28 504)(cmp-sp 31 16)(bcond\"ls\"\"rt_sb_stack_err\")(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-i 31 31 336)(movz 16 6 0)(stp-off 19 16 29 -2)(stp-off 21 20 29 -4)(movz 16 7 0)(stp-off 16 22 29 -6)(stp-off 23 16 29 -8)(stp-off 25 24 29 -10)(stp-d-off 9 8 29 -12)(stp-d-off 11 10 29 -14)(stp-d-off 13 12 29 -16)(stp-d-off 15 14 29 -18)(ldr-x 16 28 320)(stur-x 16 29 -152)(ldr-x 16 28 344)(stur-x 16 29 -160)(ldr-x 16 28 352)(stur-x 16 29 -168)(ldr-x 16 28 360)(stur-x 16 29 -176)(ldr-x 16 28 376)(stur-x 16 29 -184)(ldr-x 16 28 384)(stur-x 16 29 -192)(ldr-x 16 28 392)(stur-x 16 29 -200)(ldr-x 16 28 208)(stur-x 16 29 -208)(ldr-x 16 28 224)(stur-x 16 29 -216)(ldr-x 16 28 496)(stur-x 16 29 -224)(ldr-x 16 28 504)(stur-x 16 29 -232)(add-i12 16 28 15)(ldr-x 16 16 4056)(stur-x 16 29 -240)(ldr-x 16 28 368)(stur-x 16 29 -248)(str-x 0 31 0)(str-x 1 31 8)(str-x 2 31 16)(str-x 3 31 24)(ldr-x 16 28 408)(str-x 16 31 32)(ldr-x 16 28 416)(str-x 16 31 40)(ldr-x 16 28 424)(str-x 16 31 48)(str-x 4 31 56)(str-x 5 31 64)(str-x 6 31 72)")
}

// Part 2 of 4 of the `xa-be-a64-tramp-sb-ir` instruction list (concatenated in order), starting at: Push catch barrier on [x28+208] (continues into overflow segment TC+6...
// local
func xaBeA64TrampSbIrP2() any {
	return xaStdParseLisp("(ldr-x 9 28 208)(cmp-i 9 0)(bcond\"eq\"\".La_jit_cb_zero\")(add-i 10 9 32)(add-i12 11 28 15)(add-i 11 11 1952)(cmp-r 10 11)(bcond\"ne\"\".La_jit_cb_nj\")(add-i12 10 28 16)(add-i 10 10 1088)(b\".La_jit_cb_push\")(lbl\".La_jit_cb_nj\")(add-i12 11 28 17)(cmp-r 10 11)(bcond\"cs\"\"rt_err_catch_depth\")(b\".La_jit_cb_push\")(lbl\".La_jit_cb_zero\")(add-i12 10 28 2)(add-i 10 10 512)(lbl\".La_jit_cb_push\")(str-x 9 10 0)(str-x 29 10 8)(mov-rr 16 31)(str-x 16 10 16)(adr-lbl 16\"rt_bad_ret\")(str-x 16 10 24)(str-x 10 28 208)(str-x 29 28 344)(mov-rr 16 31)(str-x 16 28 352)(adr-lbl 16\"rt_sb_catch_a64\")(str-x 16 28 360)(str-x 23 28 376)(str-x 24 28 384)(str-x 25 28 392)(ldr-x 16 31 56)(str-x 16 28 328)(ldr-x 16 31 64)(str-x 16 28 336)(ldr-x 16 31 72)(str-x 16 28 496)(ldr-x 16 31 24)(str-x 16 28 320)(cmp-i 16 2)(bcond\"ne\"\".La_jit_no_m2\")(str-x 27 28 408)(str-x 26 28 368)(str-x 31 28 416)(str-x 31 28 424)(ldr-x 16 31 64)(add-r 17 27 16)(cmp-r 17 27)(bcond\"cc\"\".La_jit_no_m2\")(cmp-r 17 26)(bcond\"cs\"\".La_jit_no_m2\")(mov-rr 26 17)(lbl\".La_jit_no_m2\")(ldr-x 9 31 0)(ldr-x 13 31 8)(ldr-x 12 31 16)(add-i12 16 28 15)(ldr-x 16 16 4032)(cmp-i 16 0)(bcond\"eq\"\".La_jit_nosbstk\")(str-x 16 28 504)(movz 17 65520 0)(movk 17 253 1)(add-r 16 16 17)(mov-rr 31 16)(b\".La_jit_stk_ok\")(lbl\".La_jit_nosbstk\")(mov-rr 16 31)(sub-i12 16 16 256)(cmp-sp 31 16)(bcond\"hi\"\".La_jit_nw\")(movz 16 0 0)(lbl\".La_jit_nw\")(ldr-x 17 28 504)(cmp-i 17 0)(bcond\"eq\"\".La_jit_set_sg\")(cmp-r 16 17)(bcond\"ls\"\".La_jit_stk_ok\")(lbl\".La_jit_set_sg\")(str-x 16 28 504)(lbl\".La_jit_stk_ok\")")
}

// Part 3 of 4 of the `xa-be-a64-tramp-sb-ir` instruction list (concatenated in order), starting at: Unpack args from x12/x13 and invoke x9.
// local
func xaBeA64TrampSbIrP3() any {
	return xaStdParseLisp("(cmp-i 13 8)(bcond\"le\"\".La_jit_regs\")(sub-i 14 13 8)(cmp-i 14 1024)(bcond\"hi\"\"rt_err_arity\")(str-x 14 28 200)(add-i 15 28 512)(add-i 16 12 64)(movz 17 0 0)(lbl\".La_jit_xlp\")(cmp-r 17 14)(bcond\"cs\"\".La_jit_regs\")(add-r-lsl 0 16 17 3)(ldr-x 1 0 0)(add-r-lsl 0 15 17 3)(str-x 1 0 0)(add-i 17 17 1)(b\".La_jit_xlp\")(lbl\".La_jit_regs\")(cmp-i 13 1)(bcond\"lt\"\".La_jit_go\")(ldr-x 0 12 0)(cmp-i 13 2)(bcond\"lt\"\".La_jit_go\")(ldr-x 1 12 8)(cmp-i 13 3)(bcond\"lt\"\".La_jit_go\")(ldr-x 2 12 16)(cmp-i 13 4)(bcond\"lt\"\".La_jit_go\")(ldr-x 3 12 24)(cmp-i 13 5)(bcond\"lt\"\".La_jit_go\")(ldr-x 4 12 32)(cmp-i 13 6)(bcond\"lt\"\".La_jit_go\")(ldr-x 5 12 40)(cmp-i 13 7)(bcond\"lt\"\".La_jit_go\")(ldr-x 6 12 48)(cmp-i 13 8)(bcond\"lt\"\".La_jit_go\")(ldr-x 7 12 56)(lbl\".La_jit_go\")(blr 9)(ldr-x 16 28 352)(mov-rr 31 16)(stur-x 0 29 -48)(ldr-x 16 31 24)(cmp-i 16 2)(bcond\"ne\"\".La_jit_n2\")(ldr-x 16 28 368)(cmp-i 16 0)(bcond\"eq\"\".La_jit_n2\")(mov-rr 26 16)(lbl\".La_jit_n2\")(ldur-x 16 29 -152)(str-x 16 28 320)(ldur-x 16 29 -160)(str-x 16 28 344)(ldur-x 16 29 -168)(str-x 16 28 352)(ldur-x 16 29 -176)(str-x 16 28 360)(ldur-x 16 29 -184)(str-x 16 28 376)(ldur-x 16 29 -192)(str-x 16 28 384)(ldur-x 16 29 -200)(str-x 16 28 392)(ldur-x 16 29 -208)(str-x 16 28 208)(ldur-x 16 29 -216)(str-x 16 28 224)(ldur-x 16 29 -224)(str-x 16 28 496)(ldur-x 16 29 -232)(str-x 16 28 504)(ldur-x 16 29 -248)(str-x 16 28 368)(str-x 31 28 200)(add-i12 16 28 15)(ldr-x 16 16 4056)(ldur-x 17 29 -240)(cmp-r 16 17)(bcond\"ls\"\".La_jit_noar1\")(ldur-x 0 29 -240)(movz 1 0 0)(bl\"rt_arena_unwind_to_depth\")(lbl\".La_jit_noar1\")(adr-lbl 0\"a64_str_ok_raw\")(movz 1 2 0)(bl\"rt_intern_buf\")(stur-x 0 29 -56)(b\".La_jit_mkvec\")(lbl\"rt_sb_catch_a64\")")
}

// Part 4 of 4 of the `xa-be-a64-tramp-sb-ir` instruction list (concatenated in order), starting at: Reload GC-updated callee-saved roots from our counted frame BEFORE an...
// local
func xaBeA64TrampSbIrP4() any {
	return xaStdParseLisp("(ldur-x 19 29 -16)(ldur-x 20 29 -24)(ldur-x 21 29 -32)(ldur-x 22 29 -40)(stur-x 0 29 -48)(ldr-x 16 31 24)(cmp-i 16 2)(bcond\"ne\"\".La_jit_c2\")(ldr-x 16 28 368)(cmp-i 16 0)(bcond\"eq\"\".La_jit_c2\")(mov-rr 26 16)(lbl\".La_jit_c2\")(ldur-x 16 29 -152)(str-x 16 28 320)(ldur-x 16 29 -160)(str-x 16 28 344)(ldur-x 16 29 -168)(str-x 16 28 352)(ldur-x 16 29 -176)(str-x 16 28 360)(ldur-x 16 29 -184)(str-x 16 28 376)(ldur-x 16 29 -192)(str-x 16 28 384)(ldur-x 16 29 -200)(str-x 16 28 392)(ldur-x 16 29 -208)(str-x 16 28 208)(ldur-x 16 29 -216)(str-x 16 28 224)(ldur-x 16 29 -224)(str-x 16 28 496)(ldur-x 16 29 -232)(str-x 16 28 504)(ldur-x 16 29 -248)(str-x 16 28 368)(str-x 31 28 200)(add-i12 16 28 15)(ldr-x 16 16 4056)(ldur-x 17 29 -240)(cmp-r 16 17)(bcond\"ls\"\".La_jit_noar2\")(ldur-x 0 29 -240)(movz 1 0 0)(bl\"rt_arena_unwind_to_depth\")(lbl\".La_jit_noar2\")(adr-lbl 0\"a64_str_err_raw\")(movz 1 3 0)(bl\"rt_intern_buf\")(stur-x 0 29 -56)(lbl\".La_jit_mkvec\")(movz 0 2 0)(sub-i 1 29 56)(bl\"rt_b_vec\")(ldp-off 20 19 29 -3)(ldp-off 22 21 29 -5)(ldur-x 23 29 -64)(ldp-off 25 24 29 -10)(ldp-d-off 9 8 29 -12)(ldp-d-off 11 10 29 -14)(ldp-d-off 13 12 29 -16)(ldp-d-off 15 14 29 -18)(mov-rr 31 29)(ldp-post 29 30 31 2)(ret)(lbl\"rt_sb_longjmp\")(ldr-x 29 28 344)(ldr-x 16 28 352)(mov-rr 31 16)(ldr-x 23 28 376)(ldr-x 24 28 384)(ldr-x 25 28 392)(ldr-x 16 28 360)(br 16)")
}

// Emit the 16 unrolled 4-round groups (64 rounds) of ARMv8 hardware SHA-256 compression.
// local
func xaBeA64Sha256RoundsIr(g any, acc any) any {
	if (g >= 16) {
		return reverse(acc)
	} else {
		vm := alWrap((4 + (g & 3)))
		a1 := func() any {
			__th_1 := acc
			__th_2 := alCons([]any{alSym("ldr-q"), 18, 3, alWrap((g * 16))}, __th_1)
			__th_3 := alCons([]any{alSym("v-add"), alSym("s4"), 16, vm, 18}, __th_2)
			__th_4 := alCons([]any{alSym("v-mov"), 17, 0}, __th_3)
			__th_5 := alCons([]any{alSym("v-sha256h"), 0, 1, 16}, __th_4)
			return alCons([]any{alSym("v-sha256h2"), 1, 17, 16}, __th_5)
		}()
		a2 := func() any {
			if (g < 12) {
				vm1 := alWrap((4 + (alWrap((g + 1)) & 3)))
				vm2 := alWrap((4 + (alWrap((g + 2)) & 3)))
				vm3 := alWrap((4 + (alWrap((g + 3)) & 3)))
				return alCons([]any{alSym("v-sha256su1"), vm, vm2, vm3}, alCons([]any{alSym("v-sha256su0"), vm, vm1}, a1))
			} else {
				return a1
			}
		}()
		return xaBeA64Sha256RoundsIr(alWrap((g + 1)), a2)
	}
}

// Emit the frameless ARMv8 hardware SHA-256 multi-block compressor `rt_sha256_blocks_shani(x0=st, x1=blk, x2=nblocks)`;
// the state, message and scratch vector registers are zeroed before return.
// local
func xaBeA64TrampSha256HwIr() any {
	return xaAppendFast(
		[]any{
			[]any{alSym("lbl"), "rt_sha256_blocks_shani"},
			[]any{alSym("cmp-i"), 2, 0},
			[]any{alSym("bcond"), "le", ".La_sha256_done"},
			[]any{alSym("adr-lbl"), 3, "a64_sha256_k64"},
			[]any{alSym("ldr-q"), 0, 0, 0},
			[]any{alSym("ldr-q"), 1, 0, 16},
			[]any{alSym("lbl"), ".La_sha256_blk"},
			[]any{alSym("v-mov"), 2, 0},
			[]any{alSym("v-mov"), 3, 1},
			[]any{alSym("ldr-q"), 4, 1, 0},
			[]any{alSym("v-rev32"), 4, 4},
			[]any{alSym("ldr-q"), 5, 1, 16},
			[]any{alSym("v-rev32"), 5, 5},
			[]any{alSym("ldr-q"), 6, 1, 32},
			[]any{alSym("v-rev32"), 6, 6},
			[]any{alSym("ldr-q"), 7, 1, 48},
			[]any{alSym("v-rev32"), 7, 7},
			[]any{alSym("add-i"), 1, 1, 64},
		},
		xaAppendFast(
			xaBeA64Sha256RoundsIr(0, nil),
			[]any{
				[]any{alSym("v-add"), alSym("s4"), 0, 0, 2},
				[]any{alSym("v-add"), alSym("s4"), 1, 1, 3},
				[]any{alSym("subs-i"), 2, 2, 1},
				[]any{alSym("bcond"), "ne", ".La_sha256_blk"},
				[]any{alSym("str-q"), 0, 0, 0},
				[]any{alSym("str-q"), 1, 0, 16},
				[]any{alSym("v-movi0"), 0},
				[]any{alSym("v-movi0"), 1},
				[]any{alSym("v-movi0"), 2},
				[]any{alSym("v-movi0"), 3},
				[]any{alSym("v-movi0"), 4},
				[]any{alSym("v-movi0"), 5},
				[]any{alSym("v-movi0"), 6},
				[]any{alSym("v-movi0"), 7},
				[]any{alSym("v-movi0"), 16},
				[]any{alSym("v-movi0"), 17},
				[]any{alSym("v-movi0"), 18},
				[]any{alSym("lbl"), ".La_sha256_done"},
				[]any{alSym("ret")},
			},
		),
	)
}

// Emit the frameless ARMv8.0 optional / ARMv8.1 mandatory CRC32C leaf `rt_crc32c_hw(x0=seed_u32, x1=ptr, x2=len) -> x0=crc_u32`.
// local
func xaBeA64TrampCrc32cHwIr() any {
	return xaStdParseLisp("(lbl\"rt_crc32c_hw\")(tbnz 2 63\".La_crc32c_probe\")(mvn-r 0 0)(cmp-i 2 8)(bcond\"lo\"\".La_crc32c_t4\")(lbl\".La_crc32c_q\")(ldr-x 3 1 0)(crc32cx 0 0 3)(add-i 1 1 8)(sub-i 2 2 8)(cmp-i 2 8)(bcond\"hs\"\".La_crc32c_q\")(lbl\".La_crc32c_t4\")(tbz 2 2\".La_crc32c_t2\")(ldr-w 3 1 0)(crc32cw 0 0 3)(add-i 1 1 4)(lbl\".La_crc32c_t2\")(tbz 2 1\".La_crc32c_t1\")(ldr-h 3 1 0)(crc32ch 0 0 3)(add-i 1 1 2)(lbl\".La_crc32c_t1\")(tbz 2 0\".La_crc32c_done\")(ldr-b 3 1 0)(crc32cb 0 0 3)(lbl\".La_crc32c_done\")(mvn-r 0 0)(ubfm 0 0 0 31)(ret)(lbl\".La_crc32c_probe\")(adr-lbl 16\"rt_has_sse42\")(ldr-x 0 16 0)(cbnz 0\".La_crc32c_pret\")(movz 0 2 0)(str-x 0 16 0)(lbl\".La_crc32c_pret\")(ret)")
}

// Emit `a64_env_prefix_val(x0=entry, x1=prefix) -> x0` (0 for '0', 1 for '1', -1 otherwise) and
// `a64_detect_cpu_features(x0=envp)` for Linux/Android executables: probes `AT_HWCAP` CRC32/SHA2 bits and
// honors `ALIEN_A64_CRC32=0/1`, `ALIEN_A64_SHA2=0/1` (gated by `AT_HWCAP`), and `ALIEN_NO_SHA_NI=1` (always wins).
// local
func xaBeA64TrampCpuDetectIr() any {
	return xaStdParseLisp("(lbl\"a64_env_prefix_val\")(lbl\".La_epv_lp\")(ldr-b 2 1 0)(cbz 2\".La_epv_val\")(ldr-b 3 0 0)(cmp-r 3 2)(bcond\"ne\"\".La_epv_no\")(add-i 0 0 1)(add-i 1 1 1)(b\".La_epv_lp\")(lbl\".La_epv_val\")(ldr-b 2 0 0)(cbz 2\".La_epv_no\")(ldr-b 3 0 1)(cbnz 3\".La_epv_no\")(cmp-i 2 48)(bcond\"eq\"\".La_epv_z\")(cmp-i 2 49)(bcond\"eq\"\".La_epv_o\")(lbl\".La_epv_no\")(movn 0 0 0)(ret)(lbl\".La_epv_z\")(movz 0 0 0)(ret)(lbl\".La_epv_o\")(movz 0 1 0)(ret)(lbl\"a64_detect_cpu_features\")(cbz 0\".La_cpu_ret_imm\")(mov-rr 4 0)(movn 5 0 0)(movn 6 0 0)(movz 9 0 0)(mov-rr 7 30)(lbl\".La_cpu_env_lp\")(ldr-x 8 4 0)(add-i 4 4 8)(cbz 8\".La_cpu_auxv\")(mov-rr 0 8)(adr-lbl 1\"a64_env_crc32\")(bl\"a64_env_prefix_val\")(cmp-i 0 0)(bcond\"lt\"\".La_cpu_chk_sha\")(movz 5 1 0)(cbnz 0\".La_cpu_env_lp\")(movz 5 2 0)(b\".La_cpu_env_lp\")(lbl\".La_cpu_chk_sha\")(mov-rr 0 8)(adr-lbl 1\"a64_env_sha2\")(bl\"a64_env_prefix_val\")(cmp-i 0 0)(bcond\"lt\"\".La_cpu_chk_noshani\")(mov-rr 6 0)(b\".La_cpu_env_lp\")(lbl\".La_cpu_chk_noshani\")(mov-rr 0 8)(adr-lbl 1\"a64_env_noshani\")(bl\"a64_env_prefix_val\")(cmp-i 0 1)(bcond\"ne\"\".La_cpu_env_lp\")(movz 9 1 0)(b\".La_cpu_env_lp\")(lbl\".La_cpu_auxv\")(movz 8 0 0)(lbl\".La_cpu_aux_lp\")(ldr-x 0 4 0)(ldr-x 1 4 8)(add-i 4 4 16)(cbz 0\".La_cpu_apply\")(cmp-i 0 16)(bcond\"ne\"\".La_cpu_aux_lp\")(mov-rr 8 1)(b\".La_cpu_aux_lp\")(lbl\".La_cpu_apply\")(cmp-i 5 2)(bcond\"eq\"\".La_cpu_crc_st\")(movz 5 2 0)(tbz 8 7\".La_cpu_crc_st\")(movz 5 1 0)(lbl\".La_cpu_crc_st\")(adr-lbl 16\"rt_has_sse42\")(str-x 5 16 0)(cbnz 9\".La_cpu_sha_off\")(cbz 6\".La_cpu_sha_st\")(tbz 8 6\".La_cpu_sha_off\")(movz 6 2 0)(tbz 8 5\".La_cpu_sha_st\")(movz 6 1 0)(b\".La_cpu_sha_st\")(lbl\".La_cpu_sha_off\")(movz 6 0 0)(lbl\".La_cpu_sha_st\")(adr-lbl 16\"rt_has_sha_ni\")(str-x 6 16 0)(mov-rr 30 7)(lbl\".La_cpu_ret_imm\")(ret)")
}

