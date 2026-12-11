// [Alien pure view (go) | 133 fns, 0 structs | 0 effectful]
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
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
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

// Compact Wasm32 no-op Linux/multicore GC hook overrides plus 2-gen weak-symbol sweeper (`rt_w1s_gc_sweep_syms_2gen`).
// Preserves the portable 2-generation GC (`rt_gc_run`, `rt_alloc_slow`, `rt_gc_grow_for`, `rt_old_alloc`, `rt_rem_slot`)
// so peak linear memory, large-live-heap churn, and `alien_wasm_gc_stress` match native 2-gen GC.
// local
func xaBeWasmDietGcHooks(usesSyms any, rtSet any) any {
	h0 := []any{
		func() any {
			if alTruthy(usesSyms) {
				return []any{
					alSym("routine"),
					"rt_w1s_gc_sweep_syms_2gen",
					[]any{
						[]any{alSym("tc"), alSym("i64")},
						[]any{alSym("ns"), alSym("i64")},
						[]any{alSym("ne"), alSym("i64")},
						[]any{alSym("os"), alSym("i64")},
						[]any{alSym("oe"), alSym("i64")},
						[]any{alSym("is_maj"), alSym("i64")},
					},
					alSym("->"),
					nil,
					[]any{alSym("attrs"), alSym("noguard")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("dirty"), alSym("i64"), []any{alSym("tc-load"), alSym("weak-sym-dirty")}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("is_maj"), 0},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("dirty"), 1}, 0},
								[]any{alSym("ret")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("dirty"), 3}, 0},
								[]any{alSym("ret")},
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
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("bkts"), 0}, []any{alSym("ret")}},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("nsz"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("ns"), 0},
												[]any{alSym("u>"), alSym("ne"), alSym("ns")},
											},
											[]any{alSym("-"), alSym("ne"), alSym("ns")},
											0,
										},
									},
									[]any{
										alSym("osz"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("is_maj"), 0},
												[]any{alSym("!="), alSym("os"), 0},
												[]any{alSym("u>"), alSym("oe"), alSym("os")},
											},
											[]any{alSym("-"), alSym("oe"), alSym("os")},
											0,
										},
									},
									[]any{alSym("bp"), alSym("i64"), alSym("bkts")},
									[]any{alSym("bend"), alSym("i64"), []any{alSym("+"), alSym("bkts"), 131072}},
									[]any{alSym("any_surv"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("u<"), alSym("bp"), alSym("bend")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("cur"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bp")}, 0},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("cur"), 0},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("pa"), alSym("i64"), alSym("bp")}},
												[]any{
													alSym("while"),
													[]any{alSym("!="), alSym("cur"), 0},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("nxt"),
																alSym("i64"),
																[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
															},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("or"),
																[]any{alSym("u<"), []any{alSym("-"), alSym("cur"), alSym("ns")}, alSym("nsz")},
																[]any{alSym("u<"), []any{alSym("-"), alSym("cur"), alSym("os")}, alSym("osz")},
															},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("hdr"),
																		alSym("i64"),
																		[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 1}, 0},
																	[]any{
																		alSym("let"),
																		[]any{[]any{alSym("mv"), alSym("i64"), []any{alSym("-"), alSym("hdr"), 1}}},
																		[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa")}, 0, alSym("mv")},
																		[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mv")}, 24, alSym("nxt")},
																		[]any{alSym("set!"), alSym("pa"), []any{alSym("+"), alSym("mv"), 24}},
																		[]any{alSym("set!"), alSym("any_surv"), 1},
																	},
																	[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa")}, 0, alSym("nxt")},
																},
															},
															[]any{alSym("set!"), alSym("pa"), []any{alSym("+"), alSym("cur"), 24}},
														},
														[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
													},
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("bp"), []any{alSym("+"), alSym("bp"), 8}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("is_maj"), 0},
									[]any{
										alSym("tc-store"),
										alSym("weak-sym-dirty"),
										[]any{alSym("if"), []any{alSym("!="), alSym("any_surv"), 0}, 2, 0},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("tc-load"), alSym("old-start")}, 0},
										[]any{
											alSym("tc-store"),
											alSym("weak-sym-dirty"),
											[]any{alSym("if"), []any{alSym("!="), alSym("any_surv"), 0}, 1, 0},
										},
										[]any{
											alSym("tc-store"),
											alSym("weak-sym-dirty"),
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("!="), alSym("any_surv"), 0},
													[]any{alSym("!="), []any{alSym("and"), alSym("dirty"), 2}, 0},
												},
												2,
												0,
											},
										},
									},
								},
							},
						},
					},
				}
			} else {
				return []any{
					alSym("routine"),
					"rt_w1s_gc_sweep_syms_2gen",
					[]any{
						[]any{alSym("tc"), alSym("i64")},
						[]any{alSym("ns"), alSym("i64")},
						[]any{alSym("ne"), alSym("i64")},
						[]any{alSym("os"), alSym("i64")},
						[]any{alSym("oe"), alSym("i64")},
						[]any{alSym("is_maj"), alSym("i64")},
					},
					alSym("->"),
					nil,
					[]any{alSym("attrs"), alSym("noguard")},
					[]any{alSym("ret")},
				}
			}
		}(),
		[]any{
			alSym("routine"),
			"rt_w1s_fut_weak_sweep",
			[]any{
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("ne"), alSym("i64")},
				[]any{alSym("os"), alSym("i64")},
				[]any{alSym("oe"), alSym("i64")},
				[]any{alSym("is_maj"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_sbin_sweep",
			[]any{[]any{alSym("tc"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_ring_ok",
			[]any{[]any{alSym("ns"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_ring_leave",
			[]any{[]any{alSym("os"), alSym("i64")}, []any{alSym("oe"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_ring_cap",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_thp_hint",
			[]any{
				[]any{alSym("base"), alSym("i64")},
				[]any{alSym("sz"), alSym("i64")},
				[]any{alSym("skip"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_thp_hint_heap",
			[]any{[]any{alSym("base"), alSym("i64")}, []any{alSym("sz"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_w1s_env_old_va_cap",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), -1},
		},
	}
	if (!(alGet(rtSet, "rt_w1s_gc_scan_major_loop") == nil)) {
		return alCons([]any{
			alSym("routine"),
			"rt_w1s_gc_scan_major_loop_sbin",
			[]any{
				[]any{alSym("scan_s"), alSym("i64")},
				[]any{alSym("to_p_in"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
				[]any{alSym("nsz"), alSym("i64")},
				[]any{alSym("os"), alSym("i64")},
				[]any{alSym("osz"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("tailcall"),
				"rt_w1s_gc_scan_major_loop",
				alSym("scan_s"),
				alSym("to_p_in"),
				alSym("ns"),
				alSym("nsz"),
				alSym("os"),
				alSym("osz"),
			},
		}, h0)
	} else {
		return h0
	}
}

// Compact single-threaded Wasm32 symbol interner core routines (hash, hit probe, arena-safe old-gen alloc, `rt_intern_buf*`).
// local
func xaBeWasmDietSymCore() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_wasm_sym_hash",
			[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("h"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_hash_seed"}},
							0,
						},
					},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("c0"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("i")},
								},
							},
							[]any{
								alSym("c"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym(">="), alSym("c0"), 65}, []any{alSym("<="), alSym("c0"), 90}},
									[]any{alSym("+"), alSym("c0"), 32},
									alSym("c0"),
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("h"),
							[]any{alSym("*"), []any{alSym("xor"), alSym("h"), alSym("c")}, 1099511628211},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), []any{alSym("xor"), alSym("h"), []any{alSym("shr"), alSym("h"), 33}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_intern_hit",
			[]any{
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("h"), alSym("i64")},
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
							alSym("load"),
							alSym("i64"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), alSym("bkts"), []any{alSym("shl"), []any{alSym("and"), alSym("h"), 16383}, 3}},
							},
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
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
							alSym("h"),
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("nm"),
									alSym("i64"),
									[]any{
										alSym("-"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
										2,
									},
								},
								[]any{
									alSym("nlen"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nm")}, 8},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("nlen"), alSym("n")},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("k"), alSym("i64"), 0}, []any{alSym("eqp"), alSym("i64"), 1}},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("k"), alSym("n")},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("c0"),
													alSym("i64"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("k")},
													},
												},
												[]any{
													alSym("c"),
													alSym("i64"),
													[]any{
														alSym("if"),
														[]any{alSym("and"), []any{alSym(">="), alSym("c0"), 65}, []any{alSym("<="), alSym("c0"), 90}},
														[]any{alSym("+"), alSym("c0"), 32},
														alSym("c0"),
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("!="),
													alSym("c"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{
															alSym("load"),
															alSym("i8"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("nm"), 16}},
															alSym("k"),
														},
													},
												},
												[]any{alSym("progn"), []any{alSym("set!"), alSym("eqp"), 0}, []any{alSym("break")}},
											},
										},
										[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("eqp"), 0},
										[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 3}}},
									},
								},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
					},
				},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_intern_str_wasm",
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
				[]any{alSym("tailcall"), "rt_str_alloc", alSym("n")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("sz"),
						alSym("i64"),
						[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), alSym("n"), 16}, 7}, -8},
					},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_old_alloc", alSym("sz")}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("sz"), 8}, 16},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 2}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_intern_link_wasm",
			[]any{[]any{alSym("nm"), alSym("val")}, []any{alSym("h"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("in_ar"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0}, 1, 0},
					},
					[]any{
						alSym("p"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("in_ar"), 0},
							[]any{alSym("call"), "rt_old_alloc", 32},
							[]any{alSym("call"), "rt_alloc", 32},
						},
					},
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
							[]any{alSym("shl"), []any{alSym("and"), alSym("h"), 16383}, 3},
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
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot_a")}, 0, alSym("p")},
				[]any{
					alSym("tc-store"),
					alSym("weak-sym-dirty"),
					[]any{
						alSym("or"),
						[]any{alSym("tc-load"), alSym("weak-sym-dirty")},
						[]any{alSym("if"), []any{alSym("!="), alSym("in_ar"), 0}, 2, 1},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 3}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_intern_buf_ptr",
			[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("h"),
						alSym("i64"),
						[]any{alSym("call"), "rt_wasm_sym_hash", alSym("buf"), alSym("n")},
					},
					[]any{
						alSym("hit"),
						alSym("val"),
						[]any{alSym("call"), "rt_wasm_intern_hit", alSym("buf"), alSym("n"), alSym("h")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("val->i64"), alSym("hit")}, 7},
					[]any{alSym("ret"), alSym("hit")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 0},
					[]any{
						alSym("tailcall"),
						"rt_intern_link_wasm",
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_val_empty_str"}},
							0,
						},
						alSym("h"),
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<="), alSym("n"), 512},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("tmp"), alSym("ptr"), []any{alSym("alloca"), 512}},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("c0"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("i")},
										},
									},
									[]any{
										alSym("c"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("and"), []any{alSym(">="), alSym("c0"), 65}, []any{alSym("<="), alSym("c0"), 90}},
											[]any{alSym("+"), alSym("c0"), 32},
											alSym("c0"),
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("tmp"),
									alSym("i"),
									[]any{alSym("trunc"), alSym("i8"), alSym("c")},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("nm"), alSym("val"), []any{alSym("call"), "rt_intern_str_wasm", alSym("n")}}},
							[]any{
								alSym("memcpy"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nm")}, 2}, 16},
								},
								alSym("tmp"),
								alSym("n"),
							},
							[]any{alSym("tailcall"), "rt_intern_link_wasm", alSym("nm"), alSym("h")},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("nm"), alSym("val"), []any{alSym("call"), "rt_intern_str_wasm", alSym("n")}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("c0"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("buf")}, alSym("i")},
									},
								},
								[]any{
									alSym("c"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym(">="), alSym("c0"), 65}, []any{alSym("<="), alSym("c0"), 90}},
										[]any{alSym("+"), alSym("c0"), 32},
										alSym("c0"),
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nm")}, 2}, 16},
								},
								alSym("i"),
								[]any{alSym("trunc"), alSym("i8"), alSym("c")},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("tailcall"), "rt_intern_link_wasm", alSym("nm"), alSym("h")},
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
	}
}

// Compact single-threaded Wasm32 symbol string/range entrypoints and startup blob initializers.
// local
func xaBeWasmDietSymRoutines(hasCstrNum any) any {
	tail := []any{
		[]any{
			alSym("routine"),
			"rt_b_string_to_symbol",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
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
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("slen"), 512},
						[]any{
							alSym("tailcall"),
							"rt_intern_buf_ptr",
							[]any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16},
							alSym("slen"),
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
									"rt_wasm_sym_hash",
									[]any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16},
									alSym("slen"),
								},
							},
							[]any{
								alSym("hit"),
								alSym("val"),
								[]any{
									alSym("call"),
									"rt_wasm_intern_hit",
									[]any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16},
									alSym("slen"),
									alSym("h"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("val->i64"), alSym("hit")}, 7},
							[]any{alSym("ret"), alSym("hit")},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("nm"), alSym("val"), []any{alSym("call"), "rt_intern_str_wasm", alSym("slen")}},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("src"),
										alSym("i64"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}, 16},
									},
									[]any{
										alSym("dst"),
										alSym("i64"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nm")}, 2}, 16},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("slen")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("c0"),
												alSym("i64"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("src")}, alSym("i")},
												},
											},
											[]any{
												alSym("c"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{alSym("and"), []any{alSym(">="), alSym("c0"), 65}, []any{alSym("<="), alSym("c0"), 90}},
													[]any{alSym("+"), alSym("c0"), 32},
													alSym("c0"),
												},
											},
										},
										[]any{
											alSym("store"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), alSym("dst")},
											alSym("i"),
											[]any{alSym("trunc"), alSym("i8"), alSym("c")},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
								},
							},
							[]any{alSym("tailcall"), "rt_intern_link_wasm", alSym("nm"), alSym("h")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_range_to_sym",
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
						[]any{alSym("bstr"), alSym("val"), alSym("s")},
						[]any{alSym("off"), alSym("i64"), 0},
						[]any{alSym("slen"), alSym("i64"), 0},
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
								alSym("let"),
								[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}}}},
								[]any{alSym("set!"), alSym("bstr"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
								[]any{alSym("set!"), alSym("off"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
								[]any{alSym("set!"), alSym("slen"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}},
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
								alSym("tailcall"),
								"rt_intern_buf_ptr",
								[]any{
									alSym("+"),
									[]any{
										alSym("+"),
										[]any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2},
										[]any{alSym("+"), 16, alSym("off")},
									},
									alSym("si"),
								},
								alSym("rlen"),
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("tmp"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("rlen")}}},
							[]any{
								alSym("memcpy"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("tmp")}, 2}, 16},
								},
								[]any{
									alSym("i64->ptr"),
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
								alSym("rlen"),
							},
							[]any{alSym("tailcall"), "rt_b_string_to_symbol", alSym("tmp")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_init_syms_wasm",
			[]any{
				[]any{alSym("slots"), alSym("i64")},
				[]any{alSym("cnt"), alSym("i64")},
				[]any{alSym("blob"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{
				alSym("let"),
				[]any{[]any{alSym("i"), alSym("i64"), 0}, []any{alSym("p"), alSym("i64"), alSym("blob")}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("cnt")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 0},
								},
							},
							[]any{
								alSym("sv"),
								alSym("val"),
								[]any{alSym("call"), "rt_intern_buf_ptr", []any{alSym("+"), alSym("p"), 4}, alSym("n")},
							},
						},
						[]any{
							alSym("store"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("slots"), []any{alSym("shl"), alSym("i"), 3}}},
							0,
							alSym("sv"),
						},
						[]any{
							alSym("set!"),
							alSym("p"),
							[]any{alSym("+"), []any{alSym("+"), alSym("p"), 4}, alSym("n")},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
			},
		},
	}
	return xaAppendFast(
		xaBeWasmDietSymCore(),
		func() any {
			if alTruthy(hasCstrNum) {
				return alCons([]any{
					alSym("routine"),
					"rt_init_bigs_wasm",
					[]any{
						[]any{alSym("slots"), alSym("i64")},
						[]any{alSym("cnt"), alSym("i64")},
						[]any{alSym("blob"), alSym("i64")},
					},
					alSym("->"),
					nil,
					[]any{
						alSym("let"),
						[]any{[]any{alSym("i"), alSym("i64"), 0}, []any{alSym("p"), alSym("i64"), alSym("blob")}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("cnt")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("n"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 0},
										},
									},
									[]any{
										alSym("bv"),
										alSym("val"),
										[]any{alSym("call"), "rt_cstr_to_num", []any{alSym("+"), alSym("p"), 4}, alSym("n")},
									},
								},
								[]any{
									alSym("store"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("slots"), []any{alSym("shl"), alSym("i"), 3}}},
									0,
									alSym("bv"),
								},
								[]any{
									alSym("set!"),
									alSym("p"),
									[]any{alSym("+"), []any{alSym("+"), alSym("p"), 4}, alSym("n")},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
					},
				}, tail)
			} else {
				return tail
			}
		}(),
	)
}

// Compact Wasm32 `rt_init_main_tc` routine: skips `rt_sym_buckets`/`rt_intern_buf` when `uses-syms` is nil
// and skips unused nursery mmap when `uses-heap` is nil.
// local
func xaBeWasmDietInitTcRoutine(usesSyms any, usesHeap any) any {
	return []any{
		alSym("routine"),
		"rt_init_main_tc",
		[]any{
			[]any{alSym("argc"), alSym("i64")},
			[]any{alSym("argv"), alSym("i64")},
			[]any{alSym("nursery_bytes"), alSym("i64")},
		},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		func() any {
			if alTruthy(usesHeap) {
				return []any{
					alSym("let"),
					[]any{
						[]any{
							alSym("nur"),
							alSym("i64"),
							[]any{alSym("call"), "rt_pal_mmap_anon_raw", alSym("nursery_bytes")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<="), alSym("nur"), 0}, []any{alSym("u>"), alSym("nur"), -4096}},
						[]any{alSym("call-void"), "rt_pal_exit", 1},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_semi_size"}},
						0,
						alSym("nursery_bytes"),
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("nur"), alSym("nursery_bytes")}}},
						[]any{alSym("tc-store"), alSym("nursery-start"), alSym("nur")},
						[]any{alSym("tc-store"), alSym("nursery-end"), alSym("end")},
						[]any{alSym("tc-store"), alSym("nursery-size"), alSym("nursery_bytes")},
						[]any{alSym("tc-store"), alSym("semi-size"), alSym("nursery_bytes")},
						[]any{alSym("tc-store"), alSym("ffi-saved-hp"), alSym("nur")},
						[]any{alSym("tc-store"), alSym("ffi-saved-hl"), alSym("end")},
						[]any{alSym("hp-set"), alSym("nur")},
						[]any{alSym("hl-set"), alSym("end")},
					},
				}
			} else {
				return []any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_semi_size"}},
					0,
					alSym("nursery_bytes"),
				}
			}
		}(),
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_hash_seed"}},
			0,
			-7046029254386353131,
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_val_empty_str"}},
			0,
			[]any{alSym("+"), []any{alSym("sym-addr"), "rt_str_empty"}, 2},
		},
		func() any {
			if alTruthy(usesSyms) {
				return []any{
					alSym("progn"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("tab"), alSym("i64"), []any{alSym("call"), "rt_pal_mmap_anon_raw", 135168}}},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("tab"), 0}, []any{alSym("u>"), alSym("tab"), -4096}},
							[]any{alSym("call-void"), "rt_pal_exit", 1},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
							0,
							alSym("tab"),
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("tv"),
								alSym("val"),
								[]any{
									alSym("call"),
									"rt_intern_buf_ptr",
									[]any{alSym("+"), []any{alSym("sym-addr"), "rt_wasm_static_str_t"}, 16},
									1,
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_val_t"}},
							0,
							alSym("tv"),
						},
					},
				}
			} else {
				return []any{
					alSym("progn"),
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_wasm_static_sym_t"}},
						8,
						[]any{alSym("+"), []any{alSym("sym-addr"), "rt_wasm_static_str_t"}, 2},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_val_t"}},
						0,
						[]any{alSym("+"), []any{alSym("sym-addr"), "rt_wasm_static_sym_t"}, 3},
					},
				}
			}
		}(),
		[]any{alSym("tc-store"), alSym("ffi-saved-hp"), []any{alSym("hp-get")}},
		[]any{alSym("tc-store"), alSym("ffi-saved-hl"), []any{alSym("hl-get")}},
		[]any{alSym("tc-store"), alSym("ffi-tramp-prev"), 1},
	}
}

// Compact `rt_b_number_to_string` (dropping the 2.4 KiB `rt_d_w1n_i100_strs` table and pruning `rt_w1n_fmt_big` when
// `has-big` is false), plus a compact loop `rt_w1n_fmt_u64` under `--wasm-compact` (dropping ~4.4 KiB of unrolled helpers).
// local
func xaBeWasmDietFmtNumRoutines(hasBig any, compactP any) any {
	n2s := []any{
		alSym("routine"),
		"rt_b_number_to_string",
		[]any{[]any{alSym("n"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("n")}}},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 0},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("mask"), alSym("i64"), []any{alSym("sar"), alSym("w"), 63}},
						[]any{alSym("x"), alSym("i64"), []any{alSym("sar"), alSym("w"), 3}},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1n_fmt_u64",
						[]any{alSym("-"), []any{alSym("xor"), alSym("x"), alSym("mask")}, alSym("mask")},
						[]any{alSym("and"), alSym("mask"), 1},
					},
				},
			},
			func() any {
				if alTruthy(hasBig) {
					return []any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 6},
						[]any{alSym("tailcall"), "rt_w1n_fmt_big", alSym("n")},
					}
				} else {
					return []any{alSym("set!"), alSym("w"), alSym("w")}
				}
			}(),
			[]any{alSym("call-void"), "rt_err_not_num"},
			[]any{alSym("ret"), []any{nil}},
		},
	}
	if (!alTruthy(compactP)) {
		return []any{n2s}
	} else {
		return []any{
			n2s,
			[]any{
				alSym("routine"),
				"rt_w1n_fmt_u64",
				[]any{[]any{alSym("u"), alSym("i64")}, []any{alSym("neg"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("tmp"), alSym("i64"), alSym("u")},
						[]any{alSym("nd"), alSym("i64"), []any{alSym("if"), []any{alSym("!="), alSym("neg"), 0}, 2, 1}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("u>="), alSym("tmp"), 10},
						[]any{alSym("set!"), alSym("nd"), []any{alSym("+"), alSym("nd"), 1}},
						[]any{alSym("set!"), alSym("tmp"), []any{alSym("udiv"), alSym("tmp"), 10}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("nd")}},
							[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
							[]any{alSym("rem"), alSym("i64"), alSym("u")},
							[]any{alSym("idx"), alSym("i64"), []any{alSym("-"), alSym("nd"), 1}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("u>="), alSym("rem"), 10},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
								alSym("idx"),
								[]any{
									alSym("trunc"),
									alSym("i8"),
									[]any{alSym("+"), []any{alSym("urem"), alSym("rem"), 10}, 48},
								},
							},
							[]any{alSym("set!"), alSym("rem"), []any{alSym("udiv"), alSym("rem"), 10}},
							[]any{alSym("set!"), alSym("idx"), []any{alSym("-"), alSym("idx"), 1}},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
							alSym("idx"),
							[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), alSym("rem"), 48}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("neg"), 0},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
								0,
								[]any{alSym("trunc"), alSym("i8"), 45},
							},
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		}
	}
}

// Compact Wasm32 `rt_w1d_strbuf_push_i64` and `rt_fbip_strbuf_push_i64` (replaces 4 KiB unrolled SWAR8).
// local
func xaBeWasmDietStrbufI64Routines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_strbuf_push_i64",
			[]any{
				[]any{alSym("sb"), alSym("val")},
				[]any{alSym("value"), alSym("val")},
				[]any{alSym("unique"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("x"), alSym("i64"), []any{alSym("call"), "rt_w1d_val_to_i64", alSym("value")}},
					[]any{alSym("neg"), alSym("i64"), []any{alSym("if"), []any{alSym("<"), alSym("x"), 0}, 1, 0}},
					[]any{
						alSym("u"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("x"), 0},
							[]any{alSym("-"), 0, alSym("x")},
							alSym("x"),
						},
					},
					[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 24}},
					[]any{alSym("idx"), alSym("i64"), 24},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("u"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("idx"), 23},
						[]any{alSym("store"), alSym("i8"), alSym("buf"), 23, []any{alSym("trunc"), alSym("i8"), 48}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("u"), 0},
						[]any{alSym("set!"), alSym("idx"), []any{alSym("-"), alSym("idx"), 1}},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("buf"),
							alSym("idx"),
							[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), []any{alSym("urem"), alSym("u"), 10}, 48}},
						},
						[]any{alSym("set!"), alSym("u"), []any{alSym("udiv"), alSym("u"), 10}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("neg"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("idx"), []any{alSym("-"), alSym("idx"), 1}},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("buf"),
							alSym("idx"),
							[]any{alSym("trunc"), alSym("i8"), 45},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("cnt"), alSym("i64"), []any{alSym("-"), 24, alSym("idx")}}},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("out"), alSym("val")}, []any{alSym("n"), alSym("i64")}},
						[]any{alSym("call"), "rt_w1d_strbuf_reserve", alSym("sb"), alSym("cnt"), alSym("unique")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("p"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("out")}},
								},
							},
							[]any{
								alSym("memcpy"),
								[]any{alSym("ptr+"), alSym("p"), []any{alSym("+"), alSym("n"), 19}},
								[]any{alSym("ptr+"), alSym("buf"), alSym("idx")},
								alSym("cnt"),
							},
							[]any{alSym("store"), alSym("i64"), alSym("p"), 3, []any{alSym("+"), alSym("n"), alSym("cnt")}},
							[]any{alSym("ret"), alSym("out")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_strbuf_push_i64",
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_w1d_strbuf_push_i64", alSym("sb"), alSym("x"), 1},
		},
	}
}

// Compact Wasm32 `rt_crc32c_sw` building its 4x256 slice-by-4 Castagnoli table lazily in BSS (0 B in `.data`, full speed).
// local
func xaBeWasmDietCrc32cRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_crc32c_sw",
			[]any{
				[]any{alSym("seed"), alSym("i64")},
				[]any{alSym("base"), alSym("i64")},
				[]any{alSym("len"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tab"), alSym("i64"), []any{alSym("sym-addr"), "rt_wasm_crc32c_tab"}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_wasm_crc32c_init"}},
							0,
						},
						0,
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("i"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), 256},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("c"), alSym("i64"), alSym("i")}, []any{alSym("k"), alSym("i64"), 0}},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), 8},
									[]any{
										alSym("set!"),
										alSym("c"),
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), alSym("c"), 1}, 0},
											[]any{alSym("xor"), []any{alSym("shr"), alSym("c"), 1}, 2197175160},
											[]any{alSym("shr"), alSym("c"), 1},
										},
									},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), alSym("tab")},
									[]any{alSym("shl"), alSym("i"), 2},
									[]any{alSym("trunc"), alSym("i32"), alSym("c")},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("set!"), alSym("i"), 0},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), 256},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("c0"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), alSym("tab")},
												[]any{alSym("shl"), alSym("i"), 2},
											},
										},
									},
									[]any{
										alSym("c1"),
										alSym("i64"),
										[]any{
											alSym("xor"),
											[]any{alSym("shr"), alSym("c0"), 8},
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), alSym("tab")},
													[]any{alSym("shl"), []any{alSym("and"), alSym("c0"), 255}, 2},
												},
											},
										},
									},
									[]any{
										alSym("c2"),
										alSym("i64"),
										[]any{
											alSym("xor"),
											[]any{alSym("shr"), alSym("c1"), 8},
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), alSym("tab")},
													[]any{alSym("shl"), []any{alSym("and"), alSym("c1"), 255}, 2},
												},
											},
										},
									},
									[]any{
										alSym("c3"),
										alSym("i64"),
										[]any{
											alSym("xor"),
											[]any{alSym("shr"), alSym("c2"), 8},
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), alSym("tab")},
													[]any{alSym("shl"), []any{alSym("and"), alSym("c2"), 255}, 2},
												},
											},
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 1024}},
									[]any{alSym("shl"), alSym("i"), 2},
									[]any{alSym("trunc"), alSym("i32"), alSym("c1")},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 2048}},
									[]any{alSym("shl"), alSym("i"), 2},
									[]any{alSym("trunc"), alSym("i32"), alSym("c2")},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 3072}},
									[]any{alSym("shl"), alSym("i"), 2},
									[]any{alSym("trunc"), alSym("i32"), alSym("c3")},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_wasm_crc32c_init"}},
							0,
							1,
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("crc"),
							alSym("i64"),
							[]any{alSym("xor"), []any{alSym("and"), alSym("seed"), 4294967295}, 4294967295},
						},
						[]any{alSym("pos"), alSym("i64"), 0},
						[]any{alSym("lim4"), alSym("i64"), []any{alSym("-"), alSym("len"), 3}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("pos"), alSym("lim4")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("w"),
									alSym("i64"),
									[]any{
										alSym("xor"),
										alSym("crc"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("base")}, alSym("pos")},
										},
									},
								},
								[]any{
									alSym("t3"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 3072}},
											[]any{alSym("shl"), []any{alSym("and"), alSym("w"), 255}, 2},
										},
									},
								},
								[]any{
									alSym("t2"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 2048}},
											[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 8}, 255}, 2},
										},
									},
								},
								[]any{
									alSym("t1"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 1024}},
											[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 16}, 255}, 2},
										},
									},
								},
								[]any{
									alSym("t0"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), alSym("tab")},
											[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 24}, 255}, 2},
										},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("crc"),
								[]any{
									alSym("xor"),
									[]any{alSym("xor"), alSym("t3"), alSym("t2")},
									[]any{alSym("xor"), alSym("t1"), alSym("t0")},
								},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 4}},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("pos"), alSym("len")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("b"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("base")}, alSym("pos")},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("crc"),
								[]any{
									alSym("xor"),
									[]any{alSym("shr"), alSym("crc"), 8},
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), alSym("tab")},
											[]any{alSym("shl"), []any{alSym("and"), []any{alSym("xor"), alSym("crc"), alSym("b")}, 255}, 2},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
						},
					},
					[]any{
						alSym("ret"),
						[]any{alSym("xor"), []any{alSym("and"), alSym("crc"), 4294967295}, 4294967295},
					},
				},
			},
		},
	}
}

// Compact Wasm32 `rt_b_error` formatting multi-argument user errors without native actor/JIT sandbox hooks,
// plus `rt_wasm_error_str` for specialized single-string `(error msg)` sites without pulling `rt_b_format_sexp`.
// local
func xaBeWasmDietErrorRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_wasm_error_str",
			[]any{[]any{alSym("msg"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_restore_heap_regs"},
			[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_err_pfx"}},
			[]any{alSym("call-void"), "rt_write_cstr", 2, alSym("msg")},
			[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_nl"}},
			[]any{alSym("sys-void"), alSym("exit_group"), 1},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_chk_tag2",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("v")}, 7}, 2},
				[]any{alSym("call-void"), "rt_err_type"},
			},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_chk_pair",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("v")}, 7}, 1},
				[]any{alSym("call-void"), "rt_err_pair"},
			},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_chk_sub",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("sub"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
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
							alSym("sub"),
						},
					},
					[]any{alSym("call-void"), "rt_err_type"},
				},
			},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_vref0",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("p"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("p"), 0}, 248},
						104,
					},
					[]any{alSym("ret"), []any{alSym("load"), alSym("val"), alSym("p"), 16}},
					[]any{alSym("ret"), []any{alSym("load"), alSym("val"), alSym("p"), 8}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_vref1",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_b_vec_ref", alSym("v"), []any{alSym("i64->val"), 8}},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_match_adt2",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("vlen"), alSym("val")},
				[]any{alSym("t0"), alSym("i64")},
				[]any{alSym("t1"), alSym("i64")},
				[]any{alSym("ma"), alSym("val")},
				[]any{alSym("mf"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("lf"), alSym("i64"), []any{alSym("val->i64"), alSym("vlen")}}},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("lf"), 8},
					[]any{alSym("call-void"), "rt_wasm_error_str", alSym("mf")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("tg"),
							alSym("i64"),
							[]any{alSym("val->i64"), []any{alSym("call"), "rt_wasm_vref0", alSym("v")}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), alSym("t0")},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("lf"), 16},
								[]any{alSym("call-void"), "rt_wasm_error_str", alSym("ma")},
							},
							[]any{alSym("ret"), 1},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), alSym("t1")},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("lf"), 16},
								[]any{alSym("call-void"), "rt_wasm_error_str", alSym("ma")},
							},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{alSym("call-void"), "rt_wasm_error_str", alSym("mf")},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_chk_i64",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("v")}, 7}, 0},
				[]any{alSym("call-void"), "rt_err_i64_val", alSym("v")},
			},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_chk_int",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("v")}, 7}, 0},
				[]any{alSym("call-void"), "rt_err_not_num"},
			},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_chk_tag_msg",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("tg"), alSym("i64")},
				[]any{alSym("msg"), alSym("val")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("v")}, 7}, alSym("tg")},
				[]any{alSym("call-void"), "rt_wasm_error_str", alSym("msg")},
			},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_chk_struct",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("len_fx"), alSym("i64")},
				[]any{alSym("sym"), alSym("val")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 5},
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
							104,
						},
						[]any{
							alSym("=="),
							[]any{
								alSym("shl"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									8,
								},
								3,
							},
							alSym("len_fx"),
						},
						[]any{
							alSym("=="),
							[]any{
								alSym("val->i64"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									16,
								},
							},
							[]any{alSym("val->i64"), alSym("sym")},
						},
					},
					[]any{alSym("ret")},
				},
				[]any{alSym("call-void"), "rt_wasm_error_str", []any{alSym("data"), "rt_d_msg_type"}},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_chk_adt",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("lo_w"), alSym("i64")},
				[]any{alSym("hi_w"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 5},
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
							104,
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("lfx"),
								alSym("i64"),
								[]any{
									alSym("shl"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
										8,
									},
									3,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("lfx"), 8},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("t0"),
										alSym("i64"),
										[]any{
											alSym("val->i64"),
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
												16,
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), []any{alSym("and"), alSym("t0"), 7}, 0},
										[]any{alSym(">="), alSym("t0"), alSym("lo_w")},
										[]any{alSym("<"), alSym("t0"), alSym("hi_w")},
									},
									[]any{alSym("ret"), alSym("lfx")},
								},
							},
						},
					},
				},
				[]any{alSym("call-void"), "rt_wasm_error_str", []any{alSym("data"), "rt_d_msg_type"}},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_f64_from_num",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 0},
					[]any{
						alSym("tailcall"),
						"rt_f64_box",
						[]any{alSym("i64->f64"), []any{alSym("sar"), alSym("w"), 3}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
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
								216,
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_not_num"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{alSym("ret"), alSym("x")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 6},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("f"), alSym("f64"), []any{alSym("call"), "rt_f64_unbox", alSym("x")}}},
						[]any{alSym("tailcall"), "rt_f64_box", alSym("f")},
					},
				},
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_error",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("av"), alSym("i64"), []any{alSym("ptr->i64"), alSym("argv")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_restore_heap_regs"},
				[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_err_pfx"}},
				[]any{
					alSym("if"),
					[]any{alSym("<="), alSym("argc"), 0},
					[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_msg_error"}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("argc")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("i"), 0},
						[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_sp"}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("a"),
								alSym("val"),
								[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, alSym("i"), 8, 0},
							},
							[]any{
								alSym("s"),
								alSym("val"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("a")}, 7}, 2},
									alSym("a"),
									[]any{alSym("call"), "rt_b_format_sexp", alSym("a")},
								},
							},
						},
						[]any{alSym("call-void"), "rt_write_cstr", 2, alSym("s")},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_nl"}},
				[]any{alSym("sys-void"), alSym("exit_group"), 1},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_err_vsz",
			[]any{[]any{alSym("mx"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_restore_heap_regs"},
			[]any{
				alSym("if"),
				[]any{
					alSym("not"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("mx"), 33554432},
						[]any{alSym("=="), alSym("mx"), 134217724},
						[]any{alSym("=="), alSym("mx"), 268435456},
					},
				},
				[]any{alSym("tailcall"), "rt_prim_oob"},
			},
			[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_err_pfx"}},
			[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_ef_vsz1"}},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("idx"), alSym("i64"), 16},
					[]any{alSym("u"), alSym("i64"), alSym("mx")},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("u"), 0},
					[]any{alSym("set!"), alSym("idx"), []any{alSym("-"), alSym("idx"), 1}},
					[]any{
						alSym("store"),
						alSym("i8"),
						alSym("buf"),
						alSym("idx"),
						[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), []any{alSym("urem"), alSym("u"), 10}, 48}},
					},
					[]any{alSym("set!"), alSym("u"), []any{alSym("udiv"), alSym("u"), 10}},
				},
				[]any{
					alSym("call-void"),
					"rt_write_all",
					2,
					[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("buf")}, alSym("idx")},
					[]any{alSym("-"), 16, alSym("idx")},
				},
			},
			[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_ef_vsz2"}},
			[]any{alSym("sys-void"), alSym("exit_group"), 1},
			[]any{alSym("ret")},
		},
	}
}

// Subtype-pruned `rt_err_i64_msg` omitting unconstructible subtype error strings from closed-world `.data`.
// local
func xaBeWasmDietErrI64Routine(caps any) any {
	nop := []any{alSym("set!"), alSym("sub"), alSym("sub")}
	aBig := func() any {
		if alTruthy(alGet(caps, "has-big")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 6},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ovf"}},
			}
		} else {
			return []any{alSym("set!"), alSym("tg"), alSym("tg")}
		}
	}()
	aSym := func() any {
		if alTruthy(alGet(caps, "uses-syms")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 3},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_sym"}},
			}
		} else {
			return []any{alSym("set!"), alSym("tg"), alSym("tg")}
		}
	}()
	aVec := func() any {
		if alTruthy(alGet(caps, "has-vec")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 104},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_vec"}},
			}
		} else {
			return nop
		}
	}()
	aF32v := func() any {
		if alTruthy(alGet(caps, "has-f32v")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 88},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_f32v"}},
			}
		} else {
			return nop
		}
	}()
	aI64v := func() any {
		if alTruthy(alGet(caps, "has-i64v")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 136},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_i64v"}},
			}
		} else {
			return nop
		}
	}()
	aMap := func() any {
		if alTruthy(alGet(caps, "has-map")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 168},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_map"}},
			}
		} else {
			return nop
		}
	}()
	aI32v := func() any {
		if alTruthy(alGet(caps, "has-i32v")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 184},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_i32v"}},
			}
		} else {
			return nop
		}
	}()
	aSlc := func() any {
		if alTruthy(alGet(caps, "has-slice")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 200},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_slice"}},
			}
		} else {
			return nop
		}
	}()
	aF64 := func() any {
		if alTruthy(alGet(caps, "has-f64")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 216},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_f64"}},
			}
		} else {
			return nop
		}
	}()
	aU8v := func() any {
		if alTruthy(alGet(caps, "has-u8v")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 248},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_u8v"}},
			}
		} else {
			return nop
		}
	}()
	aF64v := func() any {
		if alTruthy(alGet(caps, "has-f64v")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 56},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_f64v"}},
			}
		} else {
			return nop
		}
	}()
	aPid := func() any {
		if alTruthy(alGet(caps, "has-pid")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 72},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_pid"}},
			}
		} else {
			return nop
		}
	}()
	aSt := func() any {
		if (alTruthy(alGet(caps, "has-f64s")) || alTruthy(alGet(caps, "has-i64s"))) {
			return []any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 120}, []any{alSym("=="), alSym("sub"), 152}},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_struct"}},
			}
		} else {
			return nop
		}
	}()
	return []any{
		alSym("routine"),
		"rt_err_i64_msg",
		[]any{[]any{alSym("w"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}}},
			aBig,
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 0},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_int"}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 1},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_pair"}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 2},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_str"}},
			},
			aSym,
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 4},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_fn"}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 5},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("w"), 4096},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_obj"}},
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
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
										0,
									},
									248,
								},
							},
						},
						aVec,
						aF32v,
						aI64v,
						aMap,
						aI32v,
						aSlc,
						aF64,
						aU8v,
						aF64v,
						aPid,
						aSt,
						[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_obj"}},
					},
				},
			},
			[]any{alSym("ret"), []any{alSym("data"), "rt_d_msg_i64ty_nil"}},
		},
	}
}

// Compact Wasm32 `rt_w1d_has_nan` (returns 0 when no float subtypes exist; DAG/cycle-safe compact scan otherwise).
// local
func xaBeWasmDietHasNanRoutines(hasFlt any) any {
	if (!alTruthy(hasFlt)) {
		return []any{
			[]any{
				alSym("routine"),
				"rt_w1d_has_nan",
				[]any{[]any{alSym("root_w"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_eq_self_fast",
				[]any{[]any{alSym("w"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{alSym("ret"), 1},
			},
		}
	} else {
		return []any{
			[]any{
				alSym("routine"),
				"rt_wasm_nan_vis",
				[]any{[]any{alSym("w"), alSym("i64")}, []any{alSym("st"), alSym("ptr")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("vp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 0}},
						[]any{alSym("vc"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 8}},
						[]any{alSym("vl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 16}},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), []any{alSym("+"), alSym("vl"), alSym("vl")}, alSym("vc")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("nc"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("vc"), 64},
										512,
										[]any{alSym("shl"), alSym("vc"), 1},
									},
								},
								[]any{
									alSym("nv"),
									alSym("i64"),
									[]any{alSym("sys"), alSym("mmap"), 0, []any{alSym("shl"), alSym("nc"), 3}, 3, 34, -1, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<="), alSym("nv"), 0}, []any{alSym("u>"), alSym("nv"), -4096}},
								[]any{alSym("ret"), -1},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("j"), alSym("i64"), 0},
									[]any{alSym("nm"), alSym("i64"), []any{alSym("-"), alSym("nc"), 1}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("j"), alSym("vc")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("k"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vp")}, alSym("j"), 8, 0},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("k"), 0},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("sl"),
														alSym("i64"),
														[]any{
															alSym("and"),
															[]any{alSym("*"), []any{alSym("shr"), alSym("k"), 3}, -7046029254386353131},
															alSym("nm"),
														},
													},
												},
												[]any{
													alSym("while"),
													[]any{
														alSym("!="),
														[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nv")}, alSym("sl"), 8, 0},
														0,
													},
													[]any{
														alSym("set!"),
														alSym("sl"),
														[]any{alSym("and"), []any{alSym("+"), alSym("sl"), 1}, alSym("nm")},
													},
												},
												[]any{
													alSym("storex"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("nv")},
													alSym("sl"),
													8,
													0,
													alSym("k"),
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("vc"), 64},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("vp"), []any{alSym("shl"), alSym("vc"), 3}},
							},
							[]any{alSym("set!"), alSym("vp"), alSym("nv")},
							[]any{alSym("set!"), alSym("vc"), alSym("nc")},
							[]any{alSym("store"), alSym("i64"), alSym("st"), 0, alSym("vp")},
							[]any{alSym("store"), alSym("i64"), alSym("st"), 8, alSym("vc")},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("msk"), alSym("i64"), []any{alSym("-"), alSym("vc"), 1}},
							[]any{
								alSym("sl"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{alSym("*"), []any{alSym("shr"), alSym("w"), 3}, -7046029254386353131},
									alSym("msk"),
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
										alSym("e"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("vp")}, alSym("sl"), 8, 0},
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("e"), alSym("w")}, []any{alSym("ret"), 1}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("e"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("storex"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("vp")},
											alSym("sl"),
											8,
											0,
											alSym("w"),
										},
										[]any{alSym("store"), alSym("i64"), alSym("st"), 16, []any{alSym("+"), alSym("vl"), 1}},
										[]any{alSym("ret"), 0},
									},
								},
								[]any{
									alSym("set!"),
									alSym("sl"),
									[]any{alSym("and"), []any{alSym("+"), alSym("sl"), 1}, alSym("msk")},
								},
							},
						},
						[]any{alSym("ret"), 0},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_wasm_nan_push",
				[]any{[]any{alSym("w"), alSym("i64")}, []any{alSym("st"), alSym("ptr")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}}},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("!="), alSym("tg"), 1}, []any{alSym("!="), alSym("tg"), 5}},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("sp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 24}},
							[]any{alSym("sc"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 32}},
							[]any{alSym("sl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 40}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("sl"), alSym("sc")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("nc"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("sc"), 64},
											512,
											[]any{alSym("shl"), alSym("sc"), 1},
										},
									},
									[]any{
										alSym("ns"),
										alSym("i64"),
										[]any{alSym("sys"), alSym("mmap"), 0, []any{alSym("shl"), alSym("nc"), 3}, 3, 34, -1, 0},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
									[]any{alSym("ret"), 1},
								},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), alSym("ns")},
									[]any{alSym("i64->ptr"), alSym("sp")},
									[]any{alSym("shl"), alSym("sl"), 3},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("sc"), 64},
									[]any{alSym("sys-void"), alSym("munmap"), alSym("sp"), []any{alSym("shl"), alSym("sc"), 3}},
								},
								[]any{alSym("set!"), alSym("sp"), alSym("ns")},
								[]any{alSym("set!"), alSym("sc"), alSym("nc")},
								[]any{alSym("store"), alSym("i64"), alSym("st"), 24, alSym("sp")},
								[]any{alSym("store"), alSym("i64"), alSym("st"), 32, alSym("sc")},
							},
						},
						[]any{
							alSym("storex"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("sp")},
							alSym("sl"),
							8,
							0,
							alSym("w"),
						},
						[]any{alSym("store"), alSym("i64"), alSym("st"), 40, []any{alSym("+"), alSym("sl"), 1}},
						[]any{alSym("ret"), 0},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_has_nan",
				[]any{[]any{alSym("root_w"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("tg0"), alSym("i64"), []any{alSym("and"), alSym("root_w"), 7}}},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("!="), alSym("tg0"), 1}, []any{alSym("!="), alSym("tg0"), 5}},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("vbuf"), alSym("ptr"), []any{alSym("alloca"), 512}},
							[]any{alSym("sbuf"), alSym("ptr"), []any{alSym("alloca"), 512}},
							[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 48}},
							[]any{alSym("res"), alSym("i64"), 0},
						},
						[]any{alSym("memset"), alSym("vbuf"), []any{alSym("trunc"), alSym("i8"), 0}, 512},
						[]any{alSym("store"), alSym("i64"), alSym("st"), 0, []any{alSym("ptr->i64"), alSym("vbuf")}},
						[]any{alSym("store"), alSym("i64"), alSym("st"), 8, 64},
						[]any{alSym("store"), alSym("i64"), alSym("st"), 16, 0},
						[]any{alSym("store"), alSym("i64"), alSym("st"), 24, []any{alSym("ptr->i64"), alSym("sbuf")}},
						[]any{alSym("store"), alSym("i64"), alSym("st"), 32, 64},
						[]any{alSym("store"), alSym("i64"), alSym("st"), 40, 1},
						[]any{alSym("store"), alSym("i64"), alSym("sbuf"), 0, alSym("root_w")},
						[]any{
							alSym("while"),
							[]any{alSym(">"), []any{alSym("load"), alSym("i64"), alSym("st"), 40}, 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("sl"),
										alSym("i64"),
										[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("st"), 40}, 1},
									},
									[]any{
										alSym("cur"),
										alSym("i64"),
										[]any{
											alSym("loadx"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("load"), alSym("i64"), alSym("st"), 24}},
											alSym("sl"),
											8,
											0,
										},
									},
									[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("cur"), 7}},
								},
								[]any{alSym("store"), alSym("i64"), alSym("st"), 40, alSym("sl")},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("tg"), 1},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("vr"),
												alSym("i64"),
												[]any{alSym("call"), "rt_wasm_nan_vis", alSym("cur"), alSym("st")},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("vr"), 0},
											[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 4}, []any{alSym("break")}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("vr"), 0},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}}}},
												[]any{
													alSym("if"),
													[]any{
														alSym("or"),
														[]any{
															alSym("!="),
															[]any{
																alSym("call"),
																"rt_wasm_nan_push",
																[]any{alSym("load"), alSym("i64"), alSym("pp"), 16},
																alSym("st"),
															},
															0,
														},
														[]any{
															alSym("!="),
															[]any{
																alSym("call"),
																"rt_wasm_nan_push",
																[]any{alSym("load"), alSym("i64"), alSym("pp"), 8},
																alSym("st"),
															},
															0,
														},
													},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 4}, []any{alSym("break")}},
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
												[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 5}}},
												[]any{alSym("hdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}},
												[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("sub"), 216},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("fv"), alSym("f64"), []any{alSym("load"), alSym("f64"), alSym("op"), 8}}},
													[]any{
														alSym("if"),
														[]any{alSym("not"), []any{alSym("f-ord"), alSym("fv"), alSym("fv")}},
														[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 1}, []any{alSym("break")}},
													},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("or"),
														[]any{alSym("=="), alSym("sub"), 56},
														[]any{alSym("=="), alSym("sub"), 88},
														[]any{alSym("=="), alSym("sub"), 120},
													},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("vr"),
																alSym("i64"),
																[]any{alSym("call"), "rt_wasm_nan_vis", alSym("cur"), alSym("st")},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("<"), alSym("vr"), 0},
															[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 4}, []any{alSym("break")}},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("vr"), 0},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("n"),
																		alSym("i64"),
																		[]any{
																			alSym("if"),
																			[]any{alSym("=="), alSym("sub"), 120},
																			[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 16}, 3},
																			[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																		},
																	},
																	[]any{alSym("k"), alSym("i64"), 0},
																},
																[]any{
																	alSym("if"),
																	[]any{
																		alSym("and"),
																		[]any{alSym("=="), alSym("sub"), 120},
																		[]any{
																			alSym("!="),
																			[]any{
																				alSym("call"),
																				"rt_wasm_nan_push",
																				[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																				alSym("st"),
																			},
																			0,
																		},
																	},
																	[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 4}, []any{alSym("break")}},
																},
																[]any{
																	alSym("while"),
																	[]any{alSym("<"), alSym("k"), alSym("n")},
																	[]any{
																		alSym("let"),
																		[]any{
																			[]any{
																				alSym("fv"),
																				alSym("f64"),
																				[]any{
																					alSym("if"),
																					[]any{alSym("=="), alSym("sub"), 88},
																					[]any{alSym("f32->f64"), []any{alSym("loadx"), alSym("f32"), alSym("op"), alSym("k"), 4, 16}},
																					[]any{alSym("loadx"), alSym("f64"), alSym("op"), alSym("k"), 8, 16},
																				},
																			},
																		},
																		[]any{
																			alSym("if"),
																			[]any{alSym("not"), []any{alSym("f-ord"), alSym("fv"), alSym("fv")}},
																			[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 1}, []any{alSym("break")}},
																		},
																	},
																	[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
																},
																[]any{alSym("if"), []any{alSym("!="), alSym("res"), 0}, []any{alSym("break")}},
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("sub"), 168},
														[]any{
															alSym("let"),
															[]any{[]any{alSym("rh"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 16}}},
															[]any{
																alSym("if"),
																[]any{
																	alSym("and"),
																	[]any{alSym(">"), []any{alSym("load"), alSym("i64"), alSym("op"), 8}, 0},
																	[]any{alSym("!="), alSym("rh"), 7},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("!="), []any{alSym("call"), "rt_wasm_nan_push", alSym("rh"), alSym("st")}, 0},
																	[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 4}, []any{alSym("break")}},
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 104}, []any{alSym("=="), alSym("sub"), 232}},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("vr"),
																		alSym("i64"),
																		[]any{alSym("call"), "rt_wasm_nan_vis", alSym("cur"), alSym("st")},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("<"), alSym("vr"), 0},
																	[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 4}, []any{alSym("break")}},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("=="), alSym("vr"), 0},
																	[]any{
																		alSym("let"),
																		[]any{
																			[]any{
																				alSym("n"),
																				alSym("i64"),
																				[]any{
																					alSym("if"),
																					[]any{alSym("=="), alSym("sub"), 104},
																					[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
																					[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 16}, 3},
																				},
																			},
																			[]any{alSym("k"), alSym("i64"), 0},
																		},
																		[]any{
																			alSym("while"),
																			[]any{alSym("<"), alSym("k"), alSym("n")},
																			[]any{
																				alSym("if"),
																				[]any{
																					alSym("!="),
																					[]any{
																						alSym("call"),
																						"rt_wasm_nan_push",
																						[]any{alSym("loadx"), alSym("i64"), alSym("op"), alSym("k"), 8, 16},
																						alSym("st"),
																					},
																					0,
																				},
																				[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 4}, []any{alSym("break")}},
																			},
																			[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
																		},
																		[]any{alSym("if"), []any{alSym("!="), alSym("res"), 0}, []any{alSym("break")}},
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
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("st"), 8}, 64},
							[]any{
								alSym("sys-void"),
								alSym("munmap"),
								[]any{alSym("load"), alSym("i64"), alSym("st"), 0},
								[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("st"), 8}, 3},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("st"), 32}, 64},
							[]any{
								alSym("sys-void"),
								alSym("munmap"),
								[]any{alSym("load"), alSym("i64"), alSym("st"), 24},
								[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("st"), 32}, 3},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("res"), 4},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), 0}},
						},
						[]any{alSym("ret"), alSym("res")},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_eq_self_fast",
				[]any{[]any{alSym("w"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}}},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("!="), alSym("tg"), 1}, []any{alSym("!="), alSym("tg"), 5}},
						[]any{alSym("ret"), 1},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("call"), "rt_w1d_has_nan", alSym("w")}, 0},
							1,
							0,
						},
					},
				},
			},
		}
	}
}

// Subtype-pruned `rt_b_put` omitting unreachable typed-vector / map arms proven unconstructible in `caps`.
// local
func xaBeWasmDietPutRoutine(caps any, rtSet any) any {
	a0 := func() any {
		if (alTruthy(alGet(caps, "has-u8v")) && (!(alGet(rtSet, "rt_b_u8_vec_set") == nil))) {
			return []any{
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 248},
					[]any{alSym("tailcall"), "rt_b_u8_vec_set", alSym("col"), alSym("k"), alSym("v")},
				},
			}
		} else {
			return nil
		}
	}()
	a1 := func() any {
		if (alTruthy(alGet(caps, "has-i32v")) && (!(alGet(rtSet, "rt_b_i32_vec_set") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 184},
				[]any{alSym("tailcall"), "rt_b_i32_vec_set", alSym("col"), alSym("k"), alSym("v")},
			}, a0)
		} else {
			return a0
		}
	}()
	a2 := func() any {
		if (alTruthy(alGet(caps, "has-f32v")) && (!(alGet(rtSet, "rt_b_f32_vec_set") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 88},
				[]any{alSym("tailcall"), "rt_b_f32_vec_set", alSym("col"), alSym("k"), alSym("v")},
			}, a1)
		} else {
			return a1
		}
	}()
	a3 := func() any {
		if (alTruthy(alGet(caps, "has-f64v")) && (!(alGet(rtSet, "rt_b_f64_vec_set") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 56},
				[]any{alSym("tailcall"), "rt_b_f64_vec_set", alSym("col"), alSym("k"), alSym("v")},
			}, a2)
		} else {
			return a2
		}
	}()
	a4 := func() any {
		if (alTruthy(alGet(caps, "has-i64v")) && (!(alGet(rtSet, "rt_b_i64_vec_set") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 136},
				[]any{alSym("tailcall"), "rt_b_i64_vec_set", alSym("col"), alSym("k"), alSym("v")},
			}, a3)
		} else {
			return a3
		}
	}()
	a5 := func() any {
		if ((alTruthy(alGet(caps, "has-vec")) ||
				alTruthy(alGet(caps, "has-f64s")) ||
				alTruthy(alGet(caps, "has-i64s"))) &&
			(!(alGet(rtSet, "rt_b_vec_set") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), alSym("sub"), 104},
					[]any{alSym("=="), alSym("sub"), 120},
					[]any{alSym("=="), alSym("sub"), 152},
				},
				[]any{alSym("tailcall"), "rt_b_vec_set", alSym("col"), alSym("k"), alSym("v")},
			}, a4)
		} else {
			return a4
		}
	}()
	a6 := func() any {
		if (alTruthy(alGet(caps, "has-map")) && (!(alGet(rtSet, "rt_w1d_map_put_unchecked") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 168},
				[]any{alSym("tailcall"), "rt_w1d_map_put_unchecked", alSym("col"), alSym("k"), alSym("v")},
			}, a5)
		} else {
			return a5
		}
	}()
	return []any{
		alSym("routine"),
		"rt_b_put",
		[]any{
			[]any{alSym("col"), alSym("val")},
			[]any{alSym("k"), alSym("val")},
			[]any{alSym("v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("col")}},
				[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
			},
			func() any {
				if (a6 == nil) {
					return []any{alSym("set!"), alSym("tg"), alSym("tg")}
				} else {
					return []any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 5},
						alCons(alSym("let"), alCons([]any{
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
						}, a6)),
					}
				}
			}(),
			[]any{
				alSym("tailcall"),
				"rt_w1d_err_expects_val",
				[]any{alSym("data"), "rt_d_ef_put"},
				alSym("w"),
			},
		},
	}
}

// Subtype-pruned `rt_b_at` omitting unreachable typed-vector / slice / raw-struct arms proven unconstructible in `caps`.
// local
func xaBeWasmDietAtRoutine(caps any, rtSet any) any {
	a0 := func() any {
		if (alTruthy(alGet(caps, "has-u8v")) && (!(alGet(rtSet, "rt_b_u8_vec_ref") == nil))) {
			return []any{
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 248},
					[]any{alSym("tailcall"), "rt_b_u8_vec_ref", alSym("col"), alSym("idx")},
				},
			}
		} else {
			return nil
		}
	}()
	a1 := func() any {
		if (alTruthy(alGet(caps, "has-i32v")) && (!(alGet(rtSet, "rt_b_i32_vec_ref") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 184},
				[]any{alSym("tailcall"), "rt_b_i32_vec_ref", alSym("col"), alSym("idx")},
			}, a0)
		} else {
			return a0
		}
	}()
	a2 := func() any {
		if (alTruthy(alGet(caps, "has-f32v")) && (!(alGet(rtSet, "rt_b_f32_vec_ref") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 88},
				[]any{alSym("tailcall"), "rt_b_f32_vec_ref", alSym("col"), alSym("idx")},
			}, a1)
		} else {
			return a1
		}
	}()
	a3 := func() any {
		if (alTruthy(alGet(caps, "has-f64v")) && (!(alGet(rtSet, "rt_b_f64_vec_ref") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 56},
				[]any{alSym("tailcall"), "rt_b_f64_vec_ref", alSym("col"), alSym("idx")},
			}, a2)
		} else {
			return a2
		}
	}()
	a4 := func() any {
		if (alTruthy(alGet(caps, "has-i64v")) && (!(alGet(rtSet, "rt_b_i64_vec_ref") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 136},
				[]any{alSym("tailcall"), "rt_b_i64_vec_ref", alSym("col"), alSym("idx")},
			}, a3)
		} else {
			return a3
		}
	}()
	a5 := func() any {
		if (alTruthy(alGet(caps, "has-slice")) && (!(alGet(rtSet, "rt_b_slice_ref") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 200},
				[]any{alSym("tailcall"), "rt_b_slice_ref", alSym("col"), alSym("idx")},
			}, a4)
		} else {
			return a4
		}
	}()
	a6 := func() any {
		if (alTruthy(alGet(caps, "has-i64s")) && (!(alGet(rtSet, "rt_w1d_raws_at") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 152},
				[]any{alSym("tailcall"), "rt_w1d_raws_at", alSym("col"), alSym("idx"), 1},
			}, a5)
		} else {
			return a5
		}
	}()
	a7 := func() any {
		if (alTruthy(alGet(caps, "has-f64s")) && (!(alGet(rtSet, "rt_w1d_raws_at") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 120},
				[]any{alSym("tailcall"), "rt_w1d_raws_at", alSym("col"), alSym("idx"), 0},
			}, a6)
		} else {
			return a6
		}
	}()
	a8 := func() any {
		if (alTruthy(alGet(caps, "has-vec")) && (!(alGet(rtSet, "rt_b_vec_ref") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 104},
				[]any{alSym("tailcall"), "rt_b_vec_ref", alSym("col"), alSym("idx")},
			}, a7)
		} else {
			return a7
		}
	}()
	return []any{
		alSym("routine"),
		"rt_b_at",
		[]any{[]any{alSym("col"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("col")}},
				[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 2},
				[]any{alSym("tailcall"), "rt_b_char_code_at", alSym("col"), alSym("idx")},
			},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 1}, []any{alSym("=="), alSym("w"), 7}},
				[]any{alSym("tailcall"), "rt_b_nth", alSym("idx"), alSym("col")},
			},
			func() any {
				if (a8 == nil) {
					return []any{alSym("set!"), alSym("tg"), alSym("tg")}
				} else {
					return []any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 5},
						alCons(alSym("let"), alCons([]any{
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
						}, a8)),
					}
				}
			}(),
			[]any{
				alSym("tailcall"),
				"rt_w1d_err_expects_val",
				[]any{alSym("data"), "rt_d_ef_at"},
				alSym("w"),
			},
		},
	}
}

// Subtype-pruned `rt_b_str` omitting `rt_b_f64_to_str` and `rt_b_slice_to_string` when unconstructible.
// local
func xaBeWasmDietStrRoutine(caps any, rtSet any) any {
	a0 := func() any {
		if (alTruthy(alGet(caps, "has-f64")) && (!(alGet(rtSet, "rt_b_f64_to_str") == nil))) {
			return []any{
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sub"), 216},
					[]any{alSym("tailcall"), "rt_b_f64_to_str", alSym("x")},
				},
			}
		} else {
			return nil
		}
	}()
	a1 := func() any {
		if (alTruthy(alGet(caps, "has-slice")) && (!(alGet(rtSet, "rt_b_slice_to_string") == nil))) {
			return alCons([]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 200},
				[]any{alSym("tailcall"), "rt_b_slice_to_string", alSym("x")},
			}, a0)
		} else {
			return a0
		}
	}()
	return []any{
		alSym("routine"),
		"rt_b_str",
		[]any{[]any{alSym("x"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
				[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
			},
			[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 2}, []any{alSym("ret"), alSym("x")}},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 0}, []any{alSym("=="), alSym("tg"), 6}},
				[]any{alSym("tailcall"), "rt_b_number_to_string", alSym("x")},
			},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 3}, []any{alSym("=="), alSym("w"), 7}},
				[]any{alSym("tailcall"), "rt_b_symbol_to_string", alSym("x")},
			},
			func() any {
				if (a1 == nil) {
					return []any{alSym("set!"), alSym("tg"), alSym("tg")}
				} else {
					return []any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 5},
						alCons(alSym("let"), alCons([]any{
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
						}, a1)),
					}
				}
			}(),
			[]any{alSym("tailcall"), "rt_b_format_sexp", alSym("x")},
		},
	}
}

// Subtype-pruned `rt_w1d_fmt_inner` omitting unreachable float, symbol, slice, typed-vec, map, pid, and vec arms.
// local
func xaBeWasmDietFmtInnerRoutine(caps any, rtSet any) any {
	noop := []any{alSym("set!"), alSym("sub"), alSym("sub")}
	f64Arm := func() any {
		if (alTruthy(alGet(caps, "has-f64")) && (!(alGet(rtSet, "rt_b_f64_to_str") == nil))) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 216},
				[]any{alSym("ret"), []any{alSym("call-rt"), "rt_b_f64_to_str", alSym("x")}},
			}
		} else {
			return noop
		}
	}()
	symArm := func() any {
		if alTruthy(alGet(caps, "uses-syms")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 3},
				[]any{alSym("tailcall"), "rt_w1d_fmt_sym", alSym("x")},
			}
		} else {
			return []any{alSym("set!"), alSym("tg"), alSym("tg")}
		}
	}()
	slcArm := func() any {
		if alTruthy(alGet(caps, "has-slice")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 200},
				[]any{alSym("tailcall"), "rt_w1d_quote_bytes", alSym("x"), 1},
			}
		} else {
			return noop
		}
	}()
	mapArm := func() any {
		if alTruthy(alGet(caps, "has-map")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 168},
				[]any{
					alSym("tailcall"),
					"rt_w1d_fmt_tag_len",
					[]any{alSym("data"), "rt_d_fmt_map_pfx"},
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
				},
			}
		} else {
			return noop
		}
	}()
	i64vArm := func() any {
		if alTruthy(alGet(caps, "has-i64v")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 136},
				[]any{
					alSym("tailcall"),
					"rt_w1d_fmt_tag_len",
					[]any{alSym("data"), "rt_d_fmt_i64v_pfx"},
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
				},
			}
		} else {
			return noop
		}
	}()
	f64vArm := func() any {
		if alTruthy(alGet(caps, "has-f64v")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 56},
				[]any{
					alSym("tailcall"),
					"rt_w1d_fmt_tag_len",
					[]any{alSym("data"), "rt_d_fmt_f64v_pfx"},
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
				},
			}
		} else {
			return noop
		}
	}()
	f32vArm := func() any {
		if alTruthy(alGet(caps, "has-f32v")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 88},
				[]any{
					alSym("tailcall"),
					"rt_w1d_fmt_tag_len",
					[]any{alSym("data"), "rt_d_fmt_f32v_pfx"},
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
				},
			}
		} else {
			return noop
		}
	}()
	i32vArm := func() any {
		if alTruthy(alGet(caps, "has-i32v")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 184},
				[]any{
					alSym("tailcall"),
					"rt_w1d_fmt_tag_len",
					[]any{alSym("data"), "rt_d_fmt_i32v_pfx"},
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
				},
			}
		} else {
			return noop
		}
	}()
	u8vArm := func() any {
		if alTruthy(alGet(caps, "has-u8v")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 248},
				[]any{
					alSym("tailcall"),
					"rt_w1d_fmt_tag_len",
					[]any{alSym("data"), "rt_d_fmt_u8v_pfx"},
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
				},
			}
		} else {
			return noop
		}
	}()
	pidArm := func() any {
		if alTruthy(alGet(caps, "has-pid")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 72},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("pv"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
						},
						[]any{
							alSym("ns"),
							alSym("val"),
							[]any{alSym("call"), "rt_w1d_u64_to_str", []any{alSym("shr"), alSym("pv"), 32}},
						},
						[]any{
							alSym("ls"),
							alSym("val"),
							[]any{alSym("call"), "rt_w1d_u64_to_str", []any{alSym("and"), alSym("pv"), 4294967295}},
						},
						[]any{
							alSym("s1"),
							alSym("val"),
							[]any{alSym("call"), "rt_str_append2", []any{alSym("data"), "rt_d_fmt_pid_pfx"}, alSym("ns")},
						},
						[]any{
							alSym("s2"),
							alSym("val"),
							[]any{alSym("call"), "rt_str_append2", alSym("s1"), []any{alSym("data"), "rt_d_fmt_dotch"}},
						},
						[]any{
							alSym("s3"),
							alSym("val"),
							[]any{alSym("call"), "rt_str_append2", alSym("s2"), alSym("ls")},
						},
					},
					[]any{alSym("tailcall"), "rt_str_append2", alSym("s3"), []any{alSym("data"), "rt_d_fmt_gt"}},
				},
			}
		} else {
			return noop
		}
	}()
	ebArm := func() any {
		if alTruthy(alGet(caps, "has-ext-bytes")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 64},
				[]any{
					alSym("tailcall"),
					"rt_w1d_fmt_tag_len",
					[]any{alSym("data"), "rt_d_fmt_eb_pfx"},
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 24},
				},
			}
		} else {
			return noop
		}
	}()
	vecArm := func() any {
		if alTruthy(alGet(caps, "has-vec")) {
			return []any{
				alSym("if"),
				[]any{alSym("=="), alSym("sub"), 104},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
						},
						[]any{
							alSym("rchunks"),
							alSym("val"),
							[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_vec_open"}, []any{nil}},
						},
						[]any{alSym("tot"), alSym("i64"), 2},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("i"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("set!"),
									alSym("rchunks"),
									[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_sp"}, alSym("rchunks")},
								},
								[]any{alSym("set!"), alSym("tot"), []any{alSym("+"), alSym("tot"), 1}},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("el"),
									alSym("val"),
									[]any{
										alSym("loadx"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("x")}, 5}},
										alSym("i"),
										8,
										16,
									},
								},
								[]any{alSym("es"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("el")}},
							},
							[]any{
								alSym("set!"),
								alSym("rchunks"),
								[]any{alSym("call"), "rt_b_cons", alSym("es"), alSym("rchunks")},
							},
							[]any{
								alSym("set!"),
								alSym("tot"),
								[]any{
									alSym("+"),
									alSym("tot"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("es")}, 2}},
										8,
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{
						alSym("set!"),
						alSym("rchunks"),
						[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_rparen"}, alSym("rchunks")},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1d_join_rev_chunks",
						alSym("rchunks"),
						[]any{alSym("+"), alSym("tot"), 1},
					},
				},
			}
		} else {
			return noop
		}
	}()
	rawsArm := func() any {
		if ((alTruthy(alGet(caps, "has-f64s")) || alTruthy(alGet(caps, "has-i64s"))) &&
			(!(alGet(rtSet, "rt_w1d_i64_to_val") == nil))) {
			return []any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 120}, []any{alSym("=="), alSym("sub"), 152}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 8}, 3},
						},
						[]any{
							alSym("rchunks"),
							alSym("val"),
							[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_vec_open"}, []any{nil}},
						},
						[]any{alSym("tot"), alSym("i64"), 2},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("i"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("set!"),
									alSym("rchunks"),
									[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_sp"}, alSym("rchunks")},
								},
								[]any{alSym("set!"), alSym("tot"), []any{alSym("+"), alSym("tot"), 1}},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("oc"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("x")}, 5}},
								[]any{
									alSym("el"),
									alSym("val"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("i"), 0},
										[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("oc")}, 8},
										func() any {
											if (alTruthy(alGet(caps, "has-f64s")) && (!(alGet(rtSet, "rt_f64_box") == nil))) {
												return []any{
													alSym("if"),
													[]any{alSym("=="), alSym("sub"), 120},
													[]any{
														alSym("call"),
														"rt_f64_box",
														[]any{alSym("loadx"), alSym("f64"), []any{alSym("i64->ptr"), alSym("oc")}, alSym("i"), 8, 8},
													},
													[]any{
														alSym("call"),
														"rt_w1d_i64_to_val",
														[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oc")}, alSym("i"), 8, 8},
													},
												}
											} else {
												return []any{
													alSym("call"),
													"rt_w1d_i64_to_val",
													[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oc")}, alSym("i"), 8, 8},
												}
											}
										}(),
									},
								},
								[]any{alSym("es"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("el")}},
							},
							[]any{
								alSym("set!"),
								alSym("rchunks"),
								[]any{alSym("call"), "rt_b_cons", alSym("es"), alSym("rchunks")},
							},
							[]any{
								alSym("set!"),
								alSym("tot"),
								[]any{
									alSym("+"),
									alSym("tot"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("es")}, 2}},
										8,
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{
						alSym("set!"),
						alSym("rchunks"),
						[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_rparen"}, alSym("rchunks")},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1d_join_rev_chunks",
						alSym("rchunks"),
						[]any{alSym("+"), alSym("tot"), 1},
					},
				},
			}
		} else {
			return noop
		}
	}()
	return []any{
		alSym("routine"),
		"rt_w1d_fmt_inner",
		[]any{[]any{alSym("x"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
				[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("w"), 7},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_nil"}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("w"), []any{alSym("val->i64"), []any{alSym("true")}}},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_t"}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 0}, []any{alSym("=="), alSym("tg"), 6}},
				[]any{alSym("tailcall"), "rt_b_number_to_string", alSym("x")},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 2},
				[]any{alSym("tailcall"), "rt_w1d_quote_bytes", alSym("x"), 0},
			},
			symArm,
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 4},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_clo_str"}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 1},
				[]any{alSym("tailcall"), "rt_w1d_fmt_list", alSym("x")},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 5},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("op_i"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}},
						[]any{
							alSym("hdr"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 0},
						},
						[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
					},
					f64Arm,
					slcArm,
					mapArm,
					i64vArm,
					f64vArm,
					f32vArm,
					i32vArm,
					u8vArm,
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 176},
						[]any{alSym("ret"), []any{alSym("data"), "rt_d_fmt_fut"}},
					},
					ebArm,
					pidArm,
					vecArm,
					rawsArm,
				},
			},
			[]any{alSym("ret"), []any{alSym("data"), "rt_d_obj_str"}},
		},
	}
}

// Build one zero-float stub routine `(a val) (b val) -> val` raising `rt_err_not_num`.
// local
func xaBeWasmDietNoF64One(nm any) any {
	return []any{
		alSym("routine"),
		nm,
		[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{alSym("call-void"), "rt_err_not_num"},
		[]any{alSym("ret"), []any{nil}},
	}
}

// Zero-float stubs for `rt_b_f64_{add,sub,mul,div}` when `has-f64` is provably false.
// local
func xaBeWasmDietNoF64Arith(rtSet any) any {
	r0 := func() any { if (!(alGet(rtSet, "rt_b_f64_div") == nil)) { return []any{xaBeWasmDietNoF64One("rt_b_f64_div")} }; return nil }()
	r1 := func() any { if (!(alGet(rtSet, "rt_b_f64_mul") == nil)) { return alCons(xaBeWasmDietNoF64One("rt_b_f64_mul"), r0) }; return r0 }()
	r2 := func() any { if (!(alGet(rtSet, "rt_b_f64_sub") == nil)) { return alCons(xaBeWasmDietNoF64One("rt_b_f64_sub"), r1) }; return r1 }()
	if (!(alGet(rtSet, "rt_b_f64_add") == nil)) {
		return alCons(xaBeWasmDietNoF64One("rt_b_f64_add"), r2)
	} else {
		return r2
	}
}

// Compact HAMT map entrypoints delegating to the generic `rt_w1d_map_put_slow` / `rt_w1d_map_find_slow` routines,
// dropping ~16 KiB of duplicated 2-level unrolled native-x64 HAMT specializations while keeping exact semantics.
// local
func xaBeWasmDietHamtRoutines(rtSet any) any {
	hasErr := (!(alGet(rtSet, "rt_w1d_err_not_map_val") == nil))
	p0 := func() any {
		if (alTruthy(hasErr) && (!(alGet(rtSet, "rt_w1d_map_put_slow") == nil))) {
			return []any{
				[]any{
					alSym("routine"),
					"rt_w1d_map_put_unchecked",
					[]any{
						[]any{alSym("m"), alSym("val")},
						[]any{alSym("k"), alSym("val")},
						[]any{alSym("v"), alSym("val")},
					},
					alSym("->"),
					[]any{alSym("val")},
					[]any{alSym("attrs"), alSym("noguard")},
					[]any{alSym("tailcall"), "rt_w1d_map_put_slow", alSym("m"), alSym("k"), alSym("v")},
				},
				[]any{
					alSym("routine"),
					"rt_b_map_put",
					[]any{
						[]any{alSym("m"), alSym("val")},
						[]any{alSym("k"), alSym("val")},
						[]any{alSym("v"), alSym("val")},
					},
					alSym("->"),
					[]any{alSym("val")},
					[]any{alSym("attrs"), alSym("noguard")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("m")}}},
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
									168,
								},
							},
							[]any{alSym("tailcall"), "rt_w1d_err_not_map_val"},
						},
						[]any{alSym("tailcall"), "rt_w1d_map_put_slow", alSym("m"), alSym("k"), alSym("v")},
					},
				},
				[]any{
					alSym("routine"),
					"rt_fbip_map_put",
					[]any{
						[]any{alSym("m"), alSym("val")},
						[]any{alSym("k"), alSym("val")},
						[]any{alSym("v"), alSym("val")},
					},
					alSym("->"),
					[]any{alSym("val")},
					[]any{alSym("attrs"), alSym("noguard")},
					[]any{alSym("tailcall"), "rt_b_map_put", alSym("m"), alSym("k"), alSym("v")},
				},
			}
		} else {
			return nil
		}
	}()
	g0 := func() any {
		if (alTruthy(hasErr) && (!(alGet(rtSet, "rt_w1d_map_find_slow") == nil))) {
			return []any{
				[]any{
					alSym("routine"),
					"rt_b_map_get_raw",
					[]any{[]any{alSym("m"), alSym("val")}, []any{alSym("k"), alSym("val")}},
					alSym("->"),
					[]any{alSym("val")},
					[]any{alSym("attrs"), alSym("noguard")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("r"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("m")}},
									11,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("val->i64"), alSym("r")}, 7},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{alSym("tailcall"), "rt_w1d_map_find_slow", alSym("r"), alSym("k"), 1},
					},
				},
				[]any{
					alSym("routine"),
					"rt_b_map_has_raw",
					[]any{[]any{alSym("m"), alSym("val")}, []any{alSym("k"), alSym("val")}},
					alSym("->"),
					[]any{alSym("val")},
					[]any{alSym("attrs"), alSym("noguard")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("r"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("m")}},
									11,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("val->i64"), alSym("r")}, 7},
							[]any{alSym("ret"), []any{nil}},
						},
						[]any{alSym("tailcall"), "rt_w1d_map_find_slow", alSym("r"), alSym("k"), 2},
					},
				},
				[]any{
					alSym("routine"),
					"rt_b_map_get",
					[]any{[]any{alSym("m"), alSym("val")}, []any{alSym("k"), alSym("val")}},
					alSym("->"),
					[]any{alSym("val")},
					[]any{alSym("attrs"), alSym("noguard")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("m")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
								[]any{
									alSym("!="),
									[]any{
										alSym("and"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, -5},
										248,
									},
									168,
								},
							},
							[]any{alSym("tailcall"), "rt_w1d_err_not_map_val"},
						},
						[]any{alSym("tailcall"), "rt_b_map_get_raw", alSym("m"), alSym("k")},
					},
				},
				[]any{
					alSym("routine"),
					"rt_b_map_has",
					[]any{[]any{alSym("m"), alSym("val")}, []any{alSym("k"), alSym("val")}},
					alSym("->"),
					[]any{alSym("val")},
					[]any{alSym("attrs"), alSym("noguard")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("m")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
								[]any{
									alSym("!="),
									[]any{
										alSym("and"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, -5},
										248,
									},
									168,
								},
							},
							[]any{alSym("tailcall"), "rt_w1d_err_not_map_val"},
						},
						[]any{alSym("tailcall"), "rt_b_map_has_raw", alSym("m"), alSym("k")},
					},
				},
			}
		} else {
			return nil
		}
	}()
	return xaAppendFast(p0, g0)
}

// Subtype-pruned `rt_w1d_key_cmp_atom` omitting unconstructible vector/slice/float/symbol arms and avoiding `rt_b_str`
// on rank-10 atoms when `has-pid` is false (`#<fn>` < `#<future>` < `#<obj>` matches `rt_b_str` order exactly).
// All arm templates live in one quoted list (>= 128 cells) so they pack into the lazy static quote DAG (zero init-prefix cost).
// local
func xaBeWasmDietKeyCmpAtomRoutine(caps any) any {
	tpl := []any{
		[]any{alSym("set!"), alSym("ra"), alSym("ra")},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("ra"), 1},
			[]any{
				alSym("tailcall"),
				"rt_w1d_cmp_f64",
				[]any{
					alSym("load"),
					alSym("f64"),
					[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}},
					8,
				},
				[]any{
					alSym("load"),
					alSym("f64"),
					[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}},
					8,
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("ra"), 3},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("sa"), alSym("val"), []any{alSym("call"), "rt_b_symbol_to_string", alSym("a")}},
					[]any{alSym("sb"), alSym("val"), []any{alSym("call"), "rt_b_symbol_to_string", alSym("b")}},
				},
				[]any{alSym("tailcall"), "rt_w1d_cmp_str", alSym("sa"), alSym("sb")},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("ra"), 8},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("oa"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}},
					},
					[]any{
						alSym("ob"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}},
					},
					[]any{alSym("sa"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("oa"), 8}},
					[]any{alSym("sb"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("ob"), 8}},
				},
				[]any{
					alSym("tailcall"),
					"rt_w1d_cmp_bytes",
					[]any{
						alSym("+"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("sa")}, 2},
						[]any{alSym("+"), 16, []any{alSym("load"), alSym("i64"), alSym("oa"), 16}},
					},
					[]any{alSym("load"), alSym("i64"), alSym("oa"), 24},
					[]any{
						alSym("+"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("sb")}, 2},
						[]any{alSym("+"), 16, []any{alSym("load"), alSym("i64"), alSym("ob"), 16}},
					},
					[]any{alSym("load"), alSym("i64"), alSym("ob"), 24},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("ra"), 9},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("oa"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}},
					},
					[]any{
						alSym("ob"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}},
					},
					[]any{alSym("la"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("oa"), 8}},
					[]any{alSym("lb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ob"), 8}},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("la"), alSym("lb")}, []any{alSym("ret"), -1}},
				[]any{alSym("if"), []any{alSym(">"), alSym("la"), alSym("lb")}, []any{alSym("ret"), 1}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("i"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("la")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("va"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i64"), alSym("oa"), alSym("i"), 8, 16},
								},
								[]any{
									alSym("vb"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i64"), alSym("ob"), alSym("i"), 8, 16},
								},
							},
							[]any{alSym("if"), []any{alSym("<"), alSym("va"), alSym("vb")}, []any{alSym("ret"), -1}},
							[]any{alSym("if"), []any{alSym(">"), alSym("va"), alSym("vb")}, []any{alSym("ret"), 1}},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("ra"), 11},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("oa"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}},
					},
					[]any{
						alSym("ob"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}},
					},
					[]any{alSym("la"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("oa"), 8}},
					[]any{alSym("lb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ob"), 8}},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("la"), alSym("lb")}, []any{alSym("ret"), -1}},
				[]any{alSym("if"), []any{alSym(">"), alSym("la"), alSym("lb")}, []any{alSym("ret"), 1}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("i"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("la")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("cf"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_w1d_cmp_f64",
										[]any{alSym("loadx"), alSym("f64"), alSym("oa"), alSym("i"), 8, 16},
										[]any{alSym("loadx"), alSym("f64"), alSym("ob"), alSym("i"), 8, 16},
									},
								},
							},
							[]any{alSym("if"), []any{alSym("!="), alSym("cf"), 0}, []any{alSym("ret"), alSym("cf")}},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("ra"), 12},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("oa"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}},
					},
					[]any{
						alSym("ob"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}},
					},
					[]any{alSym("la"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("oa"), 8}},
					[]any{alSym("lb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ob"), 8}},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("la"), alSym("lb")}, []any{alSym("ret"), -1}},
				[]any{alSym("if"), []any{alSym(">"), alSym("la"), alSym("lb")}, []any{alSym("ret"), 1}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("i"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("la")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("cf"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_w1d_cmp_f64",
										[]any{alSym("f32->f64"), []any{alSym("loadx"), alSym("f32"), alSym("oa"), alSym("i"), 4, 16}},
										[]any{alSym("f32->f64"), []any{alSym("loadx"), alSym("f32"), alSym("ob"), alSym("i"), 4, 16}},
									},
								},
							},
							[]any{alSym("if"), []any{alSym("!="), alSym("cf"), 0}, []any{alSym("ret"), alSym("cf")}},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("ra"), 13},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("oa"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}},
					},
					[]any{
						alSym("ob"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}},
					},
					[]any{alSym("la"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("oa"), 8}},
					[]any{alSym("lb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ob"), 8}},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("la"), alSym("lb")}, []any{alSym("ret"), -1}},
				[]any{alSym("if"), []any{alSym(">"), alSym("la"), alSym("lb")}, []any{alSym("ret"), 1}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("i"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("la")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("va"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i32"), alSym("oa"), alSym("i"), 4, 16},
									},
								},
								[]any{
									alSym("vb"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i32"), alSym("ob"), alSym("i"), 4, 16},
									},
								},
							},
							[]any{alSym("if"), []any{alSym("<"), alSym("va"), alSym("vb")}, []any{alSym("ret"), -1}},
							[]any{alSym("if"), []any{alSym(">"), alSym("va"), alSym("vb")}, []any{alSym("ret"), 1}},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("ra"), 14},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("oa"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}},
					},
					[]any{
						alSym("ob"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}},
					},
					[]any{alSym("la"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("oa"), 8}},
					[]any{alSym("lb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ob"), 8}},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("la"), alSym("lb")}, []any{alSym("ret"), -1}},
				[]any{alSym("if"), []any{alSym(">"), alSym("la"), alSym("lb")}, []any{alSym("ret"), 1}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("i"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("la")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("va"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i8"), alSym("oa"), alSym("i"), 1, 16},
									},
								},
								[]any{
									alSym("vb"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i8"), alSym("ob"), alSym("i"), 1, 16},
									},
								},
							},
							[]any{alSym("if"), []any{alSym("<"), alSym("va"), alSym("vb")}, []any{alSym("ret"), -1}},
							[]any{alSym("if"), []any{alSym(">"), alSym("va"), alSym("vb")}, []any{alSym("ret"), 1}},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("sa"), alSym("val"), []any{alSym("call"), "rt_b_str", alSym("a")}},
				[]any{alSym("sb"), alSym("val"), []any{alSym("call"), "rt_b_str", alSym("b")}},
			},
			[]any{alSym("tailcall"), "rt_w1d_cmp_str", alSym("sa"), alSym("sb")},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
				[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				[]any{alSym("ta"), alSym("i64"), []any{alSym("and"), alSym("wa"), 7}},
				[]any{alSym("tb"), alSym("i64"), []any{alSym("and"), alSym("wb"), 7}},
				[]any{
					alSym("ka"),
					alSym("i64"),
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ta"), 4},
						0,
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("ta"), 5},
								[]any{
									alSym("=="),
									[]any{
										alSym("and"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
											0,
										},
										248,
									},
									176,
								},
							},
							1,
							2,
						},
					},
				},
				[]any{
					alSym("kb"),
					alSym("i64"),
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tb"), 4},
						0,
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("tb"), 5},
								[]any{
									alSym("=="),
									[]any{
										alSym("and"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
											0,
										},
										248,
									},
									176,
								},
							},
							1,
							2,
						},
					},
				},
			},
			[]any{
				alSym("ret"),
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("ka"), alSym("kb")},
					-1,
					[]any{alSym("if"), []any{alSym(">"), alSym("ka"), alSym("kb")}, 1, 0},
				},
			},
		},
		[]any{
			[]any{alSym("a"), alSym("val")},
			[]any{alSym("b"), alSym("val")},
			[]any{alSym("ra"), alSym("i64")},
		},
		[]any{alSym("i64")},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("ra"), 0},
			[]any{alSym("tailcall"), "rt_w1d_cmp_num", alSym("a"), alSym("b")},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("ra"), 2},
			[]any{alSym("tailcall"), "rt_w1d_cmp_str", alSym("a"), alSym("b")},
		},
		[]any{alSym("if"), []any{alSym("=="), alSym("ra"), 4}, []any{alSym("ret"), 0}},
	}
	noop := nth(0, tpl)
	return []any{
		alSym("routine"),
		"rt_w1d_key_cmp_atom",
		nth(11, tpl),
		alSym("->"),
		nth(12, tpl),
		nth(13, tpl),
		func() any { if alTruthy(alGet(caps, "has-f64")) { return nth(1, tpl) }; return noop }(),
		nth(14, tpl),
		func() any { if alTruthy(alGet(caps, "uses-syms")) { return nth(2, tpl) }; return noop }(),
		nth(15, tpl),
		func() any { if alTruthy(alGet(caps, "has-slice")) { return nth(3, tpl) }; return noop }(),
		func() any { if alTruthy(alGet(caps, "has-i64v")) { return nth(4, tpl) }; return noop }(),
		func() any { if alTruthy(alGet(caps, "has-f64v")) { return nth(5, tpl) }; return noop }(),
		func() any { if alTruthy(alGet(caps, "has-f32v")) { return nth(6, tpl) }; return noop }(),
		func() any { if alTruthy(alGet(caps, "has-i32v")) { return nth(7, tpl) }; return noop }(),
		func() any { if alTruthy(alGet(caps, "has-u8v")) { return nth(8, tpl) }; return noop }(),
		func() any { if alTruthy(alGet(caps, "has-pid")) { return nth(9, tpl) }; return nth(10, tpl) }(),
	}
}

// Compact Wasm32 f32 dot/sum kernels without software FMA or dead AVX2 tiled branches.
// Exact IEEE-754 parity: f32->f64(a)*f32->f64(b) has at most 48 significand bits (exact in f64), so fadd(fmul) == fma.
// local
func xaBeWasmDietF32DotRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_f32_red_chunk",
			[]any{
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("b"), alSym("val")},
				[]any{alSym("start"), alSym("i64")},
				[]any{alSym("m"), alSym("i64")},
				[]any{alSym("has_avx"), alSym("i64")},
				[]any{alSym("dot"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("pa"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{
								alSym("+"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}, 16},
								[]any{alSym("shl"), alSym("start"), 2},
							},
						},
					},
					[]any{
						alSym("pb"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{
								alSym("+"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}, 16},
								[]any{alSym("shl"), alSym("start"), 2},
							},
						},
					},
					[]any{alSym("k"), alSym("i64"), 0},
					[]any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("dot"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), alSym("m")},
						[]any{
							alSym("set!"),
							alSym("acc"),
							[]any{
								alSym("fadd"),
								alSym("acc"),
								[]any{
									alSym("fmul"),
									[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
									[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pb"), 0}},
								},
							},
						},
						[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 4}},
						[]any{alSym("set!"), alSym("pb"), []any{alSym("ptr+"), alSym("pb"), 4}},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), alSym("m")},
						[]any{
							alSym("set!"),
							alSym("acc"),
							[]any{
								alSym("fadd"),
								alSym("acc"),
								[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
							},
						},
						[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 4}},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
				},
				[]any{alSym("ret"), alSym("acc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_dot32_sc",
			[]any{
				[]any{alSym("qp"), alSym("i64")},
				[]any{alSym("rp"), alSym("i64")},
				[]any{alSym("dim"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("acc"), alSym("ptr"), []any{alSym("alloca"), 128}},
					[]any{alSym("pq"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("qp")}},
					[]any{alSym("pr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("rp")}},
					[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("dim"), -16}},
					[]any{alSym("j"), alSym("i64"), 0},
					[]any{alSym("k"), alSym("i64"), 0},
					[]any{alSym("d"), alSym("f64"), []any{alSym("f"), 0.0}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("j"), 16},
					[]any{alSym("storex"), alSym("f64"), alSym("acc"), alSym("j"), 8, 0, []any{alSym("f"), 0.0}},
					[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("k"), alSym("lim16")},
					[]any{alSym("set!"), alSym("j"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("j"), 16},
						[]any{
							alSym("storex"),
							alSym("f64"),
							alSym("acc"),
							alSym("j"),
							8,
							0,
							[]any{
								alSym("f32->f64"),
								[]any{
									alSym("f64->f32"),
									[]any{
										alSym("fadd"),
										[]any{
											alSym("fmul"),
											[]any{alSym("f32->f64"), []any{alSym("loadx"), alSym("f32"), alSym("pq"), alSym("j"), 4, 0}},
											[]any{alSym("f32->f64"), []any{alSym("loadx"), alSym("f32"), alSym("pr"), alSym("j"), 4, 0}},
										},
										[]any{alSym("loadx"), alSym("f64"), alSym("acc"), alSym("j"), 8, 0},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
					},
					[]any{alSym("set!"), alSym("pq"), []any{alSym("ptr+"), alSym("pq"), 64}},
					[]any{alSym("set!"), alSym("pr"), []any{alSym("ptr+"), alSym("pr"), 64}},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("dim")},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("j"), 0},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("j"), 8},
							[]any{
								alSym("storex"),
								alSym("f64"),
								alSym("acc"),
								alSym("j"),
								8,
								0,
								[]any{
									alSym("f32->f64"),
									[]any{
										alSym("f64->f32"),
										[]any{
											alSym("fadd"),
											[]any{
												alSym("fmul"),
												[]any{alSym("f32->f64"), []any{alSym("loadx"), alSym("f32"), alSym("pq"), alSym("j"), 4, 0}},
												[]any{alSym("f32->f64"), []any{alSym("loadx"), alSym("f32"), alSym("pr"), alSym("j"), 4, 0}},
											},
											[]any{alSym("loadx"), alSym("f64"), alSym("acc"), alSym("j"), 8, 0},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
						},
						[]any{alSym("set!"), alSym("pq"), []any{alSym("ptr+"), alSym("pq"), 32}},
						[]any{alSym("set!"), alSym("pr"), []any{alSym("ptr+"), alSym("pr"), 32}},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
					},
				},
				[]any{alSym("set!"), alSym("j"), 0},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("j"), 8},
					[]any{
						alSym("storex"),
						alSym("f64"),
						alSym("acc"),
						alSym("j"),
						8,
						0,
						[]any{
							alSym("f32->f64"),
							[]any{
								alSym("f64->f32"),
								[]any{
									alSym("fadd"),
									[]any{alSym("loadx"), alSym("f64"), alSym("acc"), alSym("j"), 8, 0},
									[]any{alSym("loadx"), alSym("f64"), alSym("acc"), alSym("j"), 8, 64},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
				},
				[]any{
					alSym("set!"),
					alSym("d"),
					[]any{
						alSym("fadd"),
						[]any{
							alSym("fadd"),
							[]any{
								alSym("fadd"),
								[]any{alSym("load"), alSym("f64"), alSym("acc"), 0},
								[]any{alSym("load"), alSym("f64"), alSym("acc"), 32},
							},
							[]any{
								alSym("fadd"),
								[]any{alSym("load"), alSym("f64"), alSym("acc"), 16},
								[]any{alSym("load"), alSym("f64"), alSym("acc"), 48},
							},
						},
						[]any{
							alSym("fadd"),
							[]any{
								alSym("fadd"),
								[]any{alSym("load"), alSym("f64"), alSym("acc"), 8},
								[]any{alSym("load"), alSym("f64"), alSym("acc"), 40},
							},
							[]any{
								alSym("fadd"),
								[]any{alSym("load"), alSym("f64"), alSym("acc"), 24},
								[]any{alSym("load"), alSym("f64"), alSym("acc"), 56},
							},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("k"), alSym("dim")},
					[]any{
						alSym("set!"),
						alSym("d"),
						[]any{
							alSym("fadd"),
							alSym("d"),
							[]any{
								alSym("fmul"),
								[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pq"), 0}},
								[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pr"), 0}},
							},
						},
					},
					[]any{alSym("set!"), alSym("pq"), []any{alSym("ptr+"), alSym("pq"), 4}},
					[]any{alSym("set!"), alSym("pr"), []any{alSym("ptr+"), alSym("pr"), 4}},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
				},
				[]any{alSym("ret"), alSym("d")},
			},
		},
	}
}

// Compact Wasm32 64-round SHA-256 block compression loop (replaces 3.4 KiB 8x-unrolled x86-64 scalar block).
// local
func xaBeWasmDietCompactSha256Routine() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_sha256_block_scalar",
			[]any{[]any{alSym("st"), alSym("ptr")}, []any{alSym("blk"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("wbuf"), alSym("ptr"), []any{alSym("alloca"), 256}},
					[]any{
						alSym("kp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sha_k64"}}},
					},
					[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("blk")}},
					[]any{alSym("m32"), alSym("i64"), 4294967295},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), 16},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("w"),
								alSym("i64"),
								[]any{
									alSym("shr"),
									[]any{
										alSym("bswap64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("bp"), alSym("i"), 4, 0},
										},
									},
									32,
								},
							},
						},
						[]any{
							alSym("storex"),
							alSym("i32"),
							alSym("wbuf"),
							alSym("i"),
							4,
							0,
							[]any{alSym("trunc"), alSym("i32"), alSym("w")},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), 64},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("w15"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("wbuf"), []any{alSym("-"), alSym("i"), 15}, 4, 0},
								},
							},
							[]any{
								alSym("w2"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i32"), alSym("wbuf"), []any{alSym("-"), alSym("i"), 2}, 4, 0},
								},
							},
							[]any{
								alSym("s0"),
								alSym("i64"),
								[]any{
									alSym("xor"),
									[]any{
										alSym("xor"),
										[]any{
											alSym("or"),
											[]any{alSym("shr"), alSym("w15"), 7},
											[]any{alSym("and"), []any{alSym("shl"), alSym("w15"), 25}, alSym("m32")},
										},
										[]any{
											alSym("or"),
											[]any{alSym("shr"), alSym("w15"), 18},
											[]any{alSym("and"), []any{alSym("shl"), alSym("w15"), 14}, alSym("m32")},
										},
									},
									[]any{alSym("shr"), alSym("w15"), 3},
								},
							},
							[]any{
								alSym("s1"),
								alSym("i64"),
								[]any{
									alSym("xor"),
									[]any{
										alSym("xor"),
										[]any{
											alSym("or"),
											[]any{alSym("shr"), alSym("w2"), 17},
											[]any{alSym("and"), []any{alSym("shl"), alSym("w2"), 15}, alSym("m32")},
										},
										[]any{
											alSym("or"),
											[]any{alSym("shr"), alSym("w2"), 19},
											[]any{alSym("and"), []any{alSym("shl"), alSym("w2"), 13}, alSym("m32")},
										},
									},
									[]any{alSym("shr"), alSym("w2"), 10},
								},
							},
							[]any{
								alSym("wi"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{
										alSym("+"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("wbuf"), []any{alSym("-"), alSym("i"), 16}, 4, 0},
										},
										alSym("s0"),
									},
									[]any{
										alSym("+"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("wbuf"), []any{alSym("-"), alSym("i"), 7}, 4, 0},
										},
										alSym("s1"),
									},
								},
							},
						},
						[]any{
							alSym("storex"),
							alSym("i32"),
							alSym("wbuf"),
							alSym("i"),
							4,
							0,
							[]any{alSym("trunc"), alSym("i32"), alSym("wi")},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("a"),
							alSym("i64"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 0}},
						},
						[]any{
							alSym("b"),
							alSym("i64"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 4}},
						},
						[]any{
							alSym("c"),
							alSym("i64"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 8}},
						},
						[]any{
							alSym("d"),
							alSym("i64"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 12}},
						},
						[]any{
							alSym("e"),
							alSym("i64"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 16}},
						},
						[]any{
							alSym("f"),
							alSym("i64"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 20}},
						},
						[]any{
							alSym("g"),
							alSym("i64"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 24}},
						},
						[]any{
							alSym("h"),
							alSym("i64"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 28}},
						},
					},
					[]any{alSym("set!"), alSym("i"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), 64},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("s1"),
									alSym("i64"),
									[]any{
										alSym("xor"),
										[]any{
											alSym("xor"),
											[]any{
												alSym("or"),
												[]any{alSym("shr"), alSym("e"), 6},
												[]any{alSym("and"), []any{alSym("shl"), alSym("e"), 26}, alSym("m32")},
											},
											[]any{
												alSym("or"),
												[]any{alSym("shr"), alSym("e"), 11},
												[]any{alSym("and"), []any{alSym("shl"), alSym("e"), 21}, alSym("m32")},
											},
										},
										[]any{
											alSym("or"),
											[]any{alSym("shr"), alSym("e"), 25},
											[]any{alSym("and"), []any{alSym("shl"), alSym("e"), 7}, alSym("m32")},
										},
									},
								},
								[]any{
									alSym("ch"),
									alSym("i64"),
									[]any{
										alSym("xor"),
										[]any{alSym("and"), alSym("e"), alSym("f")},
										[]any{alSym("and"), []any{alSym("xor"), alSym("e"), alSym("m32")}, alSym("g")},
									},
								},
								[]any{
									alSym("t1"),
									alSym("i64"),
									[]any{
										alSym("and"),
										[]any{
											alSym("+"),
											[]any{alSym("+"), []any{alSym("+"), alSym("h"), alSym("s1")}, alSym("ch")},
											[]any{
												alSym("+"),
												[]any{alSym("loadx"), alSym("i64"), alSym("kp"), alSym("i"), 8, 0},
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("loadx"), alSym("i32"), alSym("wbuf"), alSym("i"), 4, 0},
												},
											},
										},
										alSym("m32"),
									},
								},
								[]any{
									alSym("s0"),
									alSym("i64"),
									[]any{
										alSym("xor"),
										[]any{
											alSym("xor"),
											[]any{
												alSym("or"),
												[]any{alSym("shr"), alSym("a"), 2},
												[]any{alSym("and"), []any{alSym("shl"), alSym("a"), 30}, alSym("m32")},
											},
											[]any{
												alSym("or"),
												[]any{alSym("shr"), alSym("a"), 13},
												[]any{alSym("and"), []any{alSym("shl"), alSym("a"), 19}, alSym("m32")},
											},
										},
										[]any{
											alSym("or"),
											[]any{alSym("shr"), alSym("a"), 22},
											[]any{alSym("and"), []any{alSym("shl"), alSym("a"), 10}, alSym("m32")},
										},
									},
								},
								[]any{
									alSym("maj"),
									alSym("i64"),
									[]any{
										alSym("xor"),
										[]any{
											alSym("xor"),
											[]any{alSym("and"), alSym("a"), alSym("b")},
											[]any{alSym("and"), alSym("a"), alSym("c")},
										},
										[]any{alSym("and"), alSym("b"), alSym("c")},
									},
								},
								[]any{
									alSym("t2"),
									alSym("i64"),
									[]any{alSym("and"), []any{alSym("+"), alSym("s0"), alSym("maj")}, alSym("m32")},
								},
							},
							[]any{alSym("set!"), alSym("h"), alSym("g")},
							[]any{alSym("set!"), alSym("g"), alSym("f")},
							[]any{alSym("set!"), alSym("f"), alSym("e")},
							[]any{
								alSym("set!"),
								alSym("e"),
								[]any{alSym("and"), []any{alSym("+"), alSym("d"), alSym("t1")}, alSym("m32")},
							},
							[]any{alSym("set!"), alSym("d"), alSym("c")},
							[]any{alSym("set!"), alSym("c"), alSym("b")},
							[]any{alSym("set!"), alSym("b"), alSym("a")},
							[]any{
								alSym("set!"),
								alSym("a"),
								[]any{alSym("and"), []any{alSym("+"), alSym("t1"), alSym("t2")}, alSym("m32")},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("st"),
						0,
						[]any{
							alSym("trunc"),
							alSym("i32"),
							[]any{
								alSym("+"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 0}},
								alSym("a"),
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("st"),
						4,
						[]any{
							alSym("trunc"),
							alSym("i32"),
							[]any{
								alSym("+"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 4}},
								alSym("b"),
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("st"),
						8,
						[]any{
							alSym("trunc"),
							alSym("i32"),
							[]any{
								alSym("+"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 8}},
								alSym("c"),
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("st"),
						12,
						[]any{
							alSym("trunc"),
							alSym("i32"),
							[]any{
								alSym("+"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 12}},
								alSym("d"),
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("st"),
						16,
						[]any{
							alSym("trunc"),
							alSym("i32"),
							[]any{
								alSym("+"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 16}},
								alSym("e"),
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("st"),
						20,
						[]any{
							alSym("trunc"),
							alSym("i32"),
							[]any{
								alSym("+"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 20}},
								alSym("f"),
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("st"),
						24,
						[]any{
							alSym("trunc"),
							alSym("i32"),
							[]any{
								alSym("+"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 24}},
								alSym("g"),
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("st"),
						28,
						[]any{
							alSym("trunc"),
							alSym("i32"),
							[]any{
								alSym("+"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 28}},
								alSym("h"),
							},
						},
					},
				},
				[]any{alSym("ret")},
			},
		},
	}
}

// Compact Wasm32 `rt_w1d_heap_down_max` and `rt_b_bytes_concat` under `--wasm-compact`.
// local
func xaBeWasmDietCompactHeapRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_wasm_pair_lt",
			[]any{
				[]any{alSym("k1"), alSym("f64")},
				[]any{alSym("p1"), alSym("f64")},
				[]any{alSym("k2"), alSym("f64")},
				[]any{alSym("p2"), alSym("f64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("f<"), alSym("k1"), alSym("k2")}, []any{alSym("ret"), 1}},
			[]any{alSym("if"), []any{alSym("f<"), alSym("k2"), alSym("k1")}, []any{alSym("ret"), 0}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("a"),
						alSym("i64"),
						[]any{
							alSym("select"),
							[]any{alSym("f-ord"), alSym("k1"), alSym("k1")},
							[]any{alSym("f64->bits"), alSym("k1")},
							9223372036854775807,
						},
					},
					[]any{
						alSym("b"),
						alSym("i64"),
						[]any{
							alSym("select"),
							[]any{alSym("f-ord"), alSym("k2"), alSym("k2")},
							[]any{alSym("f64->bits"), alSym("k2")},
							9223372036854775807,
						},
					},
				},
				[]any{
					alSym("set!"),
					alSym("a"),
					[]any{alSym("xor"), alSym("a"), []any{alSym("shr"), []any{alSym("sar"), alSym("a"), 63}, 1}},
				},
				[]any{
					alSym("set!"),
					alSym("b"),
					[]any{alSym("xor"), alSym("b"), []any{alSym("shr"), []any{alSym("sar"), alSym("b"), 63}, 1}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("a"), alSym("b")},
					[]any{alSym("ret"), []any{alSym("select"), []any{alSym("<"), alSym("a"), alSym("b")}, 1, 0}},
				},
				[]any{
					alSym("set!"),
					alSym("a"),
					[]any{
						alSym("select"),
						[]any{alSym("f-ord"), alSym("p1"), alSym("p1")},
						[]any{alSym("f64->bits"), alSym("p1")},
						9223372036854775807,
					},
				},
				[]any{
					alSym("set!"),
					alSym("b"),
					[]any{
						alSym("select"),
						[]any{alSym("f-ord"), alSym("p2"), alSym("p2")},
						[]any{alSym("f64->bits"), alSym("p2")},
						9223372036854775807,
					},
				},
				[]any{
					alSym("set!"),
					alSym("a"),
					[]any{alSym("xor"), alSym("a"), []any{alSym("shr"), []any{alSym("sar"), alSym("a"), 63}, 1}},
				},
				[]any{
					alSym("set!"),
					alSym("b"),
					[]any{alSym("xor"), alSym("b"), []any{alSym("shr"), []any{alSym("sar"), alSym("b"), 63}, 1}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("a"), alSym("b")},
					[]any{alSym("ret"), []any{alSym("select"), []any{alSym("<"), alSym("a"), alSym("b")}, 1, 0}},
				},
				[]any{alSym("set!"), alSym("a"), []any{alSym("f64->bits"), alSym("k1")}},
				[]any{alSym("set!"), alSym("b"), []any{alSym("f64->bits"), alSym("k2")}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("a"), alSym("b")},
					[]any{alSym("ret"), []any{alSym("select"), []any{alSym("<"), alSym("a"), alSym("b")}, 1, 0}},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("select"),
						[]any{
							alSym("<"),
							[]any{alSym("f64->bits"), alSym("p1")},
							[]any{alSym("f64->bits"), alSym("p2")},
						},
						1,
						0,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_heap_down_max",
			[]any{
				[]any{alSym("h"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("i"), alSym("i64")},
				[]any{alSym("key"), alSym("f64")},
				[]any{alSym("pay"), alSym("f64")},
				[]any{alSym("e"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("pe"),
						alSym("i64"),
						[]any{alSym("+"), alSym("h"), []any{alSym("shl"), alSym("n"), 4}},
					},
					[]any{alSym("dh"), alSym("i64"), []any{alSym("-"), 16, alSym("h")}},
					[]any{
						alSym("pj"),
						alSym("i64"),
						[]any{alSym("+"), alSym("h"), []any{alSym("shl"), alSym("i"), 4}},
					},
					[]any{
						alSym("pl"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("+"), alSym("pj"), alSym("pj")}, alSym("dh")},
					},
					[]any{alSym("x"), alSym("f64"), alSym("key")},
					[]any{alSym("y"), alSym("f64"), alSym("pay")},
					[]any{alSym("left"), alSym("i64"), alSym("e")},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">="), alSym("left"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("u<"), alSym("pl"), alSym("pe")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("pc"), alSym("i64"), alSym("pl")}},
							[]any{
								alSym("if"),
								[]any{alSym("u<"), []any{alSym("+"), alSym("pl"), 16}, alSym("pe")},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("call"),
											"rt_wasm_pair_lt",
											[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pl")}, 0},
											[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pl")}, 8},
											[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pl")}, 16},
											[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pl")}, 24},
										},
										0,
									},
									[]any{alSym("set!"), alSym("pc"), []any{alSym("+"), alSym("pl"), 16}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ck"),
										alSym("f64"),
										[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pc")}, 0},
									},
									[]any{
										alSym("cp"),
										alSym("f64"),
										[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pc")}, 8},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{alSym("call"), "rt_wasm_pair_lt", alSym("x"), alSym("y"), alSym("ck"), alSym("cp")},
										0,
									},
									[]any{
										alSym("progn"),
										[]any{alSym("store"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pj")}, 0, alSym("ck")},
										[]any{alSym("store"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pj")}, 8, alSym("cp")},
										[]any{alSym("set!"), alSym("pj"), alSym("pc")},
										[]any{
											alSym("set!"),
											alSym("pl"),
											[]any{alSym("+"), []any{alSym("+"), alSym("pc"), alSym("pc")}, alSym("dh")},
										},
									},
									[]any{alSym("set!"), alSym("pl"), alSym("pe")},
								},
							},
						},
					},
					[]any{alSym("store"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pj")}, 0, alSym("x")},
					[]any{alSym("store"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pj")}, 8, alSym("y")},
					[]any{alSym("set!"), alSym("left"), []any{alSym("-"), alSym("left"), 1}},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("left"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("pe"), []any{alSym("-"), alSym("pe"), 16}},
							[]any{alSym("set!"), alSym("pj"), []any{alSym("-"), 16, alSym("dh")}},
							[]any{
								alSym("set!"),
								alSym("x"),
								[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pe")}, 0},
							},
							[]any{
								alSym("set!"),
								alSym("y"),
								[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pe")}, 8},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								[]any{alSym("i64->ptr"), alSym("pe")},
								0,
								[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pj")}, 0},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								[]any{alSym("i64->ptr"), alSym("pe")},
								8,
								[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pj")}, 8},
							},
							[]any{alSym("set!"), alSym("pl"), []any{alSym("+"), alSym("pj"), 16}},
						},
					},
				},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_concat",
			[]any{[]any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("cur"), alSym("i64"), []any{alSym("val->i64"), alSym("lst")}},
					[]any{alSym("tot"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("cur"), 7},
					[]any{
						alSym("ret"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_val_empty_str"}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("cur"), 7}, 1},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}},
							16,
						},
						7,
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hd"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}},
									8,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("hd"), 7}, 2},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_not_str"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), alSym("hd")}},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("cur"), 7},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("cur"), 7}, 1},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hd"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}},
									8,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("hd"), 7}, 2},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_not_str"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("set!"),
							alSym("tot"),
							[]any{
								alSym("+"),
								alSym("tot"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("hd"), 2}},
									8,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("tot"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_str_big_val"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}},
							16,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tot"), 0},
					[]any{
						alSym("ret"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_val_empty_str"}},
							0,
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("tot")}},
						[]any{
							alSym("dp"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
						},
						[]any{alSym("c2"), alSym("i64"), []any{alSym("val->i64"), alSym("lst")}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("c2"), 7},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("hd"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("c2"), 1}},
										8,
									},
								},
								[]any{
									alSym("sl"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("hd"), 2}},
										8,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("sl"), 0},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), alSym("dp")},
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("-"), alSym("hd"), 2}, 16}},
									alSym("sl"),
								},
							},
							[]any{alSym("set!"), alSym("dp"), []any{alSym("+"), alSym("dp"), alSym("sl")}},
							[]any{
								alSym("set!"),
								alSym("c2"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("c2"), 1}},
									16,
								},
							},
						},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
	}
}

// Build one `rt_alloc_vecK_wasm` routine form for `k` slots (`params` = `(a b ...)`).
// local
func xaBeWasmDietMkAllocVecRt(k any, params any) any {
	sz := alWrap((16 + alWrap((8 * k))))
	hdr := (alWrap(alShl(sz, 8)) | 104)
	pds := xaBeWasmDietValParams(params, nil)
	sts := xaBeWasmDietVecStores(params, 16, nil)
	return []any{
		alSym("routine"),
		alCat("rt_alloc_vec", alCat(alStr(k), "_wasm")),
		pds,
		alSym("->"),
		[]any{alSym("val")},
		alCons(alSym("let*"), alCons([]any{
			[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", sz}},
			[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
		}, alCons([]any{alSym("store"), alSym("i64"), alSym("pp"), 0, hdr}, alCons([]any{alSym("store"), alSym("i64"), alSym("pp"), 8, k}, xaAppendFast(
			sts,
			[]any{[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}}},
		))))),
	}
}

// Wrap parameter symbol list `ps` into `((p val) ...)` declarations.
// local
func xaBeWasmDietValParams(ps any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		return xaBeWasmDietValParams(alTail(ps), alCons([]any{alHead(ps), alSym("val")}, acc))
	}
}

// Emit `(store val pp off p)` forms for each symbol in `ps`.
// local
func xaBeWasmDietVecStores(ps any, off any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		return xaBeWasmDietVecStores(
			alTail(ps),
			alWrap((off + 8)),
			alCons([]any{alSym("store"), alSym("val"), alSym("pp"), off, alHead(ps)}, acc),
		)
	}
}

// Build deduplicated `rt_tvec_set_<tag>_wasm` + `rt_b_<tag>_vec_set` + `rt_fbip_<tag>_vec_set` routines.
// local
func xaBeWasmDietMkTvecSet(tag any, sub any, errFn any, convTy any, convFn any, stTy any, stride any, stExpr any) any {
	wnm := alCat("rt_tvec_set_", alCat(tag, "_wasm"))
	return []any{
		[]any{
			alSym("routine"),
			wnm,
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
				[]any{alSym("uniq"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}},
				},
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
							sub,
						},
					},
					[]any{alSym("tailcall"), errFn, alSym("w")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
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
						alSym("if"),
						[]any{alSym("<"), alSym("i"), 0},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("n")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>="), alSym("i"), alSym("n")},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("cv"), convTy, []any{alSym("call"), convFn, alSym("val_v")}},
							[]any{
								alSym("c"),
								alSym("val"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("uniq"), 0},
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
										[]any{
											alSym("!="),
											[]any{
												alSym("call"),
												"rt_w1d_vec_writable",
												[]any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5},
											},
											0,
										},
									},
									alSym("v"),
									[]any{alSym("call"), "rt_tvec_copy_wasm", alSym("v")},
								},
							},
						},
						[]any{
							alSym("storex"),
							stTy,
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c")}, 5}},
							alSym("i"),
							stride,
							16,
							stExpr,
						},
						[]any{alSym("ret"), alSym("c")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			alCat("rt_b_", alCat(tag, "_vec_set")),
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), wnm, alSym("v"), alSym("idx"), alSym("val_v"), 0},
		},
		[]any{
			alSym("routine"),
			alCat("rt_fbip_", alCat(tag, "_vec_set")),
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), wnm, alSym("v"), alSym("idx"), alSym("val_v"), 1},
		},
	}
}

// Compact Wasm32 fixed-size vec allocators and deduplicated `rt_b_*` / `rt_fbip_*` typed-vector setters under `--wasm-compact`.
// local
func xaBeWasmDietCompactVecRoutines() any {
	return xaAppendFast(
		[]any{
			xaBeWasmDietMkAllocVecRt(1, []any{alSym("a")}),
			xaBeWasmDietMkAllocVecRt(2, []any{alSym("a"), alSym("b")}),
			xaBeWasmDietMkAllocVecRt(3, []any{alSym("a"), alSym("b"), alSym("c")}),
			xaBeWasmDietMkAllocVecRt(4, []any{alSym("a"), alSym("b"), alSym("c"), alSym("d")}),
			xaBeWasmDietMkAllocVecRt(5, []any{alSym("a"), alSym("b"), alSym("c"), alSym("d"), alSym("e")}),
			xaBeWasmDietMkAllocVecRt(
				6,
				[]any{alSym("a"), alSym("b"), alSym("c"), alSym("d"), alSym("e"), alSym("f")},
			),
			xaBeWasmDietMkAllocVecRt(
				7,
				[]any{alSym("a"), alSym("b"), alSym("c"), alSym("d"), alSym("e"), alSym("f"), alSym("g")},
			),
			xaBeWasmDietMkAllocVecRt(
				8,
				[]any{
					alSym("a"),
					alSym("b"),
					alSym("c"),
					alSym("d"),
					alSym("e"),
					alSym("f"),
					alSym("g"),
					alSym("h"),
				},
			),
			[]any{
				alSym("routine"),
				"rt_tvec_copy_wasm",
				[]any{[]any{alSym("v"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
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
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
									0,
								},
								8,
							},
						},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("p")},
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
						alSym("totb"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("p")},
						0,
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
							-5,
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
		xaAppendFast(
			xaBeWasmDietMkTvecSet(
				"f32",
				88,
				"rt_w1d_err_not_f32v_val",
				alSym("i32"),
				"rt_w1d_val_to_f32_bits",
				alSym("i32"),
				4,
				alSym("cv"),
			),
			xaAppendFast(
				xaBeWasmDietMkTvecSet(
					"i32",
					184,
					"rt_w1d_err_not_i32v_val",
					alSym("i64"),
					"rt_w1d_val_to_i32",
					alSym("i32"),
					4,
					[]any{alSym("trunc"), alSym("i32"), alSym("cv")},
				),
				xaBeWasmDietMkTvecSet(
					"u8",
					248,
					"rt_w1d_err_not_u8v_val",
					alSym("i64"),
					"rt_w1d_val_to_u8",
					alSym("i8"),
					1,
					[]any{alSym("trunc"), alSym("i8"), alSym("cv")},
				),
			),
		),
	)
}

// Compact deduplicated FBIP beam and vector-batch entrypoints (in-place when unique, copy otherwise without pulling `rt_b_*`).
// local
func xaBeWasmDietCompactFbipBeamRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_fbip_f64_beam_reset",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("beam_v"), alSym("val")},
				[]any{alSym("k_v"), alSym("val")},
				[]any{alSym("a_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{
						alSym("call"),
						"rt_w1d_beam_reset_chk",
						alSym("s"),
						alSym("beam_v"),
						alSym("k_v"),
						alSym("a_v"),
					},
					0,
				},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("c"),
						alSym("val"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("call"), "rt_w1d_f64v_inplace", alSym("s")}, 0},
							alSym("s"),
							[]any{alSym("call"), "rt_w1d_f64v_copy", alSym("s")},
						},
					},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_beam_reset_run",
					[]any{alSym("val->i64"), alSym("c")},
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("beam_v")}, 3},
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("k_v")}, 3},
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("a_v")}, 3},
				},
				[]any{alSym("ret"), alSym("c")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_f64_beam_merge",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("ko_v"), alSym("val")},
				[]any{alSym("ids"), alSym("val")},
				[]any{alSym("io_v"), alSym("val")},
				[]any{alSym("cnt_v"), alSym("val")},
				[]any{alSym("beam_v"), alSym("val")},
				[]any{alSym("skip"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{
						alSym("call"),
						"rt_w1d_beam_merge_chk",
						alSym("s"),
						alSym("ko_v"),
						alSym("ids"),
						alSym("io_v"),
						alSym("cnt_v"),
						alSym("beam_v"),
						alSym("skip"),
					},
					0,
				},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("c"),
						alSym("val"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("call"), "rt_w1d_f64v_inplace", alSym("s")}, 0},
							alSym("s"),
							[]any{alSym("call"), "rt_w1d_f64v_copy", alSym("s")},
						},
					},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_beam_merge_run",
					[]any{alSym("val->i64"), alSym("c")},
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("ko_v")}, 3},
					[]any{alSym("val->i64"), alSym("ids")},
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("io_v")}, 3},
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("cnt_v")}, 3},
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("beam_v")}, 3},
					[]any{alSym("val->i64"), alSym("skip")},
				},
				[]any{alSym("ret"), alSym("c")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_f64_beam_sort",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("beam_v"), alSym("val")},
				[]any{alSym("m_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("call"), "rt_w1d_beam_chk", alSym("s"), alSym("beam_v")}, 0},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("m_v")}, 7}, 0},
					[]any{alSym("<"), []any{alSym("val->i64"), alSym("m_v")}, 0},
				},
				[]any{alSym("tailcall"), "rt_prim_oob_val"},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("c"),
						alSym("val"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("call"), "rt_w1d_f64v_inplace", alSym("s")}, 0},
							alSym("s"),
							[]any{alSym("call"), "rt_w1d_f64v_copy", alSym("s")},
						},
					},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_beam_sort_run",
					[]any{alSym("val->i64"), alSym("c")},
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("beam_v")}, 3},
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("m_v")}, 3},
				},
				[]any{alSym("ret"), alSym("c")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_f32_beam_step",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("b_v"), alSym("val")},
				[]any{alSym("q"), alSym("val")},
				[]any{alSym("fl"), alSym("val")},
				[]any{alSym("rs_v"), alSym("val")},
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("off_v"), alSym("val")},
				[]any{alSym("cnt_v"), alSym("val")},
				[]any{alSym("skip"), alSym("val")},
				[]any{alSym("sl_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("lim"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_w1d_beam_step_chk",
							alSym("s"),
							alSym("b_v"),
							alSym("q"),
							alSym("fl"),
							alSym("rs_v"),
							alSym("v"),
							alSym("off_v"),
							alSym("cnt_v"),
							alSym("skip"),
							alSym("sl_v"),
						},
					},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("lim"), 0}, []any{alSym("ret"), []any{nil}}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("c"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("call"), "rt_w1d_f64v_inplace", alSym("s")}, 0},
								alSym("s"),
								[]any{alSym("call"), "rt_w1d_f64v_copy", alSym("s")},
							},
						},
					},
					[]any{
						alSym("call-void"),
						"rt_w1d_beam_step_run",
						[]any{alSym("val->i64"), alSym("c")},
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("b_v")}, 3},
						[]any{alSym("val->i64"), alSym("q")},
						[]any{alSym("val->i64"), alSym("fl")},
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("rs_v")}, 3},
						[]any{alSym("val->i64"), alSym("v")},
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("off_v")}, 3},
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("cnt_v")}, 3},
						[]any{alSym("val->i64"), alSym("skip")},
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("sl_v")}, 3},
					},
					[]any{alSym("ret"), alSym("c")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_f32_beam_search",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("b_v"), alSym("val")},
				[]any{alSym("q"), alSym("val")},
				[]any{alSym("fl"), alSym("val")},
				[]any{alSym("rs_v"), alSym("val")},
				[]any{alSym("g"), alSym("val")},
				[]any{alSym("gb_v"), alSym("val")},
				[]any{alSym("gs_v"), alSym("val")},
				[]any{alSym("skip"), alSym("val")},
				[]any{alSym("sl_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("lim"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_w1d_beam_search_chk",
							alSym("s"),
							alSym("b_v"),
							alSym("q"),
							alSym("fl"),
							alSym("rs_v"),
							alSym("g"),
							alSym("gb_v"),
							alSym("gs_v"),
							alSym("skip"),
							alSym("sl_v"),
						},
					},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("lim"), 0}, []any{alSym("ret"), []any{nil}}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("c"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("call"), "rt_w1d_f64v_inplace", alSym("s")}, 0},
								alSym("s"),
								[]any{alSym("call"), "rt_w1d_f64v_copy", alSym("s")},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("call"),
								"rt_w1d_beam_search_run",
								[]any{alSym("val->i64"), alSym("c")},
								[]any{alSym("sar"), []any{alSym("val->i64"), alSym("b_v")}, 3},
								[]any{alSym("val->i64"), alSym("q")},
								[]any{alSym("val->i64"), alSym("fl")},
								[]any{alSym("sar"), []any{alSym("val->i64"), alSym("rs_v")}, 3},
								[]any{alSym("val->i64"), alSym("g")},
								[]any{alSym("sar"), []any{alSym("val->i64"), alSym("gb_v")}, 3},
								[]any{alSym("sar"), []any{alSym("val->i64"), alSym("gs_v")}, 3},
								[]any{alSym("val->i64"), alSym("skip")},
								[]any{alSym("sar"), []any{alSym("val->i64"), alSym("sl_v")}, 3},
								alSym("lim"),
							},
							0,
						},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{alSym("ret"), alSym("c")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_f32_vec_dot_batch",
			[]any{
				[]any{alSym("q"), alSym("val")},
				[]any{alSym("fl"), alSym("val")},
				[]any{alSym("dim_v"), alSym("val")},
				[]any{alSym("rs_v"), alSym("val")},
				[]any{alSym("ids"), alSym("val")},
				[]any{alSym("off_v"), alSym("val")},
				[]any{alSym("cnt_v"), alSym("val")},
				[]any{alSym("out"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{
						alSym("call"),
						"rt_w1d_f32_dots_chk",
						alSym("q"),
						alSym("fl"),
						alSym("dim_v"),
						alSym("rs_v"),
						alSym("cnt_v"),
						alSym("out"),
					},
					0,
				},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{
						alSym("call"),
						"rt_w1d_f32_dot_ids_chk",
						alSym("fl"),
						alSym("dim_v"),
						alSym("rs_v"),
						alSym("ids"),
						alSym("off_v"),
						alSym("cnt_v"),
					},
					0,
				},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("c"),
						alSym("val"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("call"), "rt_w1d_f64v_inplace", alSym("out")}, 0},
							alSym("out"),
							[]any{alSym("call"), "rt_w1d_f64v_copy", alSym("out")},
						},
					},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_f32_dots",
					[]any{alSym("+"), []any{alSym("val->i64"), alSym("q")}, 11},
					[]any{alSym("+"), []any{alSym("val->i64"), alSym("fl")}, 11},
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("dim_v")}, 3},
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("rs_v")}, 3},
					[]any{
						alSym("+"),
						[]any{alSym("+"), []any{alSym("val->i64"), alSym("ids")}, 11},
						[]any{alSym("shl"), []any{alSym("sar"), []any{alSym("val->i64"), alSym("off_v")}, 3}, 2},
					},
					0,
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("cnt_v")}, 3},
					[]any{alSym("+"), []any{alSym("val->i64"), alSym("c")}, 11},
				},
				[]any{alSym("ret"), alSym("c")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_f32_vec_rng_select",
			[]any{
				[]any{alSym("g"), alSym("val")},
				[]any{alSym("ob_v"), alSym("val")},
				[]any{alSym("mt_v"), alSym("val")},
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("b_v"), alSym("val")},
				[]any{alSym("qadd"), alSym("val")},
				[]any{alSym("fl"), alSym("val")},
				[]any{alSym("dim_v"), alSym("val")},
				[]any{alSym("rs_v"), alSym("val")},
				[]any{alSym("mc_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{
						alSym("call"),
						"rt_w1d_rng_chk",
						alSym("g"),
						alSym("ob_v"),
						alSym("mt_v"),
						alSym("s"),
						alSym("b_v"),
						alSym("qadd"),
						alSym("fl"),
						alSym("dim_v"),
						alSym("rs_v"),
						alSym("mc_v"),
					},
					0,
				},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("c"),
						alSym("val"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{
									alSym("!="),
									[]any{
										alSym("call"),
										"rt_w1d_vec_writable",
										[]any{alSym("-"), []any{alSym("val->i64"), alSym("g")}, 5},
									},
									0,
								},
							},
							alSym("g"),
							[]any{alSym("call"), "rt_tvec_copy_wasm", alSym("g")},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{
							alSym("call"),
							"rt_w1d_rng_run",
							[]any{alSym("val->i64"), alSym("c")},
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("ob_v")}, 3},
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("mt_v")}, 3},
							[]any{alSym("val->i64"), alSym("s")},
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("b_v")}, 3},
							[]any{
								alSym("load"),
								alSym("f64"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("qadd")}},
								3,
							},
							[]any{alSym("val->i64"), alSym("fl")},
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("dim_v")}, 3},
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("rs_v")}, 3},
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("mc_v")}, 3},
						},
						0,
					},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{alSym("ret"), alSym("c")},
			},
		},
	}
}

// Assemble all compact Wasm32 runtime overrides for raw-level overlay (pruned by closed-world `caps`).
// local
func xaBeWasmRtDietOverridesFor(caps any, rtSet any, compactP any) any {
	usesSyms := (!(alGet(caps, "uses-syms") == nil))
	usesHeap := (!(alGet(caps, "uses-heap") == nil))
	hasBig := (!(alGet(caps, "has-big") == nil))
	hasFlt := ((!(alGet(caps, "has-f64") == nil)) ||
		(!(alGet(caps, "has-f64v") == nil)) ||
		(!(alGet(caps, "has-f32v") == nil)) ||
		(!(alGet(caps, "has-f64s") == nil)))
	r0 := alCons([]any{
		alSym("routine"),
		"rt_restore_heap_regs",
		nil,
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{alSym("ret")},
	}, alCons(xaBeWasmDietInitTcRoutine(usesSyms, usesHeap), xaAppendFast(
		xaBeWasmDietGcHooks(usesSyms, rtSet),
		xaAppendFast(
			xaBeWasmDietHamtRoutines(rtSet),
			xaAppendFast(xaBeWasmDietF32DotRoutines(), xaBeWasmDietSymRoutines(true)),
		),
	)))
	r0b := func() any {
		if alTruthy(compactP) {
			return xaAppendFast(
				xaBeWasmDietCompactSha256Routine(),
				xaAppendFast(
					xaBeWasmDietCompactHeapRoutines(),
					xaAppendFast(
						xaBeWasmDietCompactVecRoutines(),
						xaAppendFast(xaBeWasmDietCompactFbipBeamRoutines(), r0),
					),
				),
			)
		} else {
			return r0
		}
	}()
	r1 := func() any { if alTruthy(hasFlt) { return r0b }; return xaAppendFast(xaBeWasmDietNoF64Arith(rtSet), r0b) }()
	r2 := alCons([]any{
		alSym("routine"),
		"rt_f64_parse_fast_raw",
		[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("slen"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{alSym("tailcall"), "rt_w1n_f64_parse_general", alSym("s"), alSym("slen")},
	}, r1)
	r3 := xaAppendFast(
		xaBeWasmDietFmtNumRoutines(hasBig, compactP),
		xaAppendFast(
			xaBeWasmDietStrbufI64Routines(),
			xaAppendFast(
				xaBeWasmDietCrc32cRoutines(),
				xaAppendFast(xaBeWasmDietErrorRoutines(), xaAppendFast(xaBeWasmDietHasNanRoutines(hasFlt), r2)),
			),
		),
	)
	return alCons(xaBeWasmDietPutRoutine(caps, rtSet), alCons(xaBeWasmDietAtRoutine(caps, rtSet), alCons(xaBeWasmDietStrRoutine(caps, rtSet), alCons(xaBeWasmDietFmtInnerRoutine(caps, rtSet), alCons(xaBeWasmDietErrI64Routine(caps), alCons(xaBeWasmDietKeyCmpAtomRoutine(caps), r3))))))
}

// True when `nm` is a generic arithmetic/formatting dispatcher whose `rt_f64_box` edge only runs if an f64 already exists.
// local
func xaBeWasmGenericF64HubP(nm any) any {
	return xaBeWasmStrCase(
		nm,
		"rt_add2"(
			"rt_sub2",
			"rt_mul2",
			"rt_div2",
			"rt_mod2",
			"rt_w1n_add_slow",
			"rt_w1n_sub_slow",
			"rt_w1n_mul_slow",
			"rt_b_f64_add",
			"rt_b_f64_sub",
			"rt_b_f64_mul",
			"rt_b_f64_div",
			"rt_w1n_f64_add_slow",
			"rt_w1n_f64_sub_slow",
			"rt_w1n_f64_mul_slow",
			"rt_w1n_f64_div_slow",
			"rt_w1d_raws_at",
			"rt_w1d_fmt_inner",
			"rt_f64_box",
			"rt_w1d_f64_box",
			"rt_ffi_box_f64",
			"rt_b_f64_vec_ref",
			"rt_b_f32_vec_ref",
			"rt_vec_ref_raw",
		)(true),
		else_(nil),
	)
}

// True when any non-hub surviving raw routine in `ks` calls `rt_f64_box` or `rt_w1d_f64_box`.
// local
func xaBeWasmRawHasF64ProdP(ks any, bodyM any, td any, bcloTbl any) any {
	if (ks == nil) {
		return nil
	} else {
		nm := alHead(ks)
		bh := func() any { if alTruthy(xaBeWasmGenericF64HubP(nm)) { return nil }; return xaSbGet(nm, bodyM) }()
		refs := func() any { if (bh == nil) { return nil }; return xaAirRtRawScanBody(alTail(bh), td, bcloTbl, nil) }()
		if (alTruthy(xaAirVInListP("rt_f64_box", refs)) || alTruthy(xaAirVInListP("rt_w1d_f64_box", refs))) {
			return true
		} else {
			return xaBeWasmRawHasF64ProdP(alTail(ks), bodyM, td, bcloTbl)
		}
	}
}

// True when any routine name in `names` is retained in shaken runtime set `rt-set`.
// local
func xaBeWasmRtAnyP(names any, rtSet any) any {
	if (names == nil) {
		return nil
	} else if (!(alGet(rtSet, alHead(names)) == nil)) {
		return true
	} else {
		return xaBeWasmRtAnyP(alTail(names), rtSet)
	}
}

// Set capability key `k` in `m` when already set or any runtime producer in `prods` survived in `rt-set`.
// local
func xaBeWasmCapOrRt(m any, k any, prods any, rtSet any) any {
	if ((!(alGet(m, k) == nil)) || alTruthy(xaBeWasmRtAnyP(prods, rtSet))) {
		return alPut(m, k, true)
	} else {
		return m
	}
}

// Refine closed-world capability flags from raw shaken `visited` + `body-m` before lowering, ensuring
// runtime-constructed BigInts, typed vectors, slices, pids, symbols, arenas, heap, and floats are never missed.
// local
func xaBeWasmRefineCapsRaw(caps0 any, visited any, bodyM any, td any, bcloTbl any) any {
	c1 := xaBeWasmCapOrRt(
		caps0,
		"has-big",
		[]any{
			"rt_alloc_big",
			"rt_w1n_alloc_big_raw",
			"rt_i64_to_val",
			"rt_u64_to_val",
			"rt_w1d_i64_to_val",
			"rt_big_norm",
			"rt_cstr_to_num",
		},
		visited,
	)
	c2 := xaBeWasmCapOrRt(
		c1,
		"has-u8v",
		[]any{
			"rt_b_u8_vec_make",
			"rt_b_u8_vec_from_list",
			"rt_w1d_u8_vec_make_slow",
			"rt_b_f64_vec_mask_filter",
			"rt_b_i32_vec_mask_range",
			"rt_b_sys_fd_read_bytes",
			"rt_ffi_read_bytes",
		},
		visited,
	)
	c3 := xaBeWasmCapOrRt(
		c2,
		"has-i32v",
		[]any{
			"rt_b_i32_vec_make",
			"rt_b_i32_vec_from_list",
			"rt_w1d_i32_vec_make_slow",
			"rt_b_f64_vec_filter_sel",
			"rt_b_i32_vec_filter_range",
			"rt_b_i32_vec_filter_sel",
			"rt_b_i32_vec_pack_cond",
			"rt_b_i32_vec_add",
		},
		visited,
	)
	c4 := xaBeWasmCapOrRt(
		c3,
		"has-i64v",
		[]any{
			"rt_b_i64_vec_make",
			"rt_b_i64_vec_from_list",
			"rt_w1d_i64_vec_make_slow",
			"rt_b_i32_vec_hist",
			"rt_b_i64_vec_radix_part8",
			"rt_ffi_read_i64_vec",
		},
		visited,
	)
	c5 := xaBeWasmCapOrRt(
		c4,
		"has-f32v",
		[]any{
			"rt_b_f32_vec_make",
			"rt_b_f32_vec_from_list",
			"rt_w1d_f32_vec_make_slow",
			"rt_b_f32_vec_add",
			"rt_b_f32_vec_scale",
		},
		visited,
	)
	c6 := xaBeWasmCapOrRt(
		c5,
		"has-f64v",
		[]any{
			"rt_b_f64_vec_make",
			"rt_b_f64_vec_from_list",
			"rt_w1d_f64_vec_make_slow",
			"rt_b_i64_vec_hash_sum",
			"rt_b_i64_vec_radix_part8",
			"rt_ffi_read_f64_vec",
			"rt_b_fd_mmap_read_f64_vec",
		},
		visited,
	)
	c7 := xaBeWasmCapOrRt(c6, "has-slice", []any{"rt_b_slice", "rt_w1d_slice_alloc_slow"}, visited)
	c7b := xaBeWasmCapOrRt(c7, "has-pid", []any{"rt_b_spawn", "rt_b_self", "rt_b_make_pid"}, visited)
	c8 := xaBeWasmCapOrRt(
		c7b,
		"uses-syms",
		[]any{
			"rt_intern_buf",
			"rt_intern_buf_ptr",
			"rt_b_string_to_symbol",
			"rt_str_range_to_sym",
			"rt_init_syms_wasm",
		},
		visited,
	)
	c9 := xaBeWasmCapOrRt(
		c8,
		"uses-arena",
		[]any{"rt_arena_enter", "rt_arena_exit", "rt_arena_exit_mv", "rt_w2p_wasm_arena_unwind"},
		visited,
	)
	c10 := xaBeWasmCapOrRt(
		c9,
		"uses-heap",
		[]any{
			"rt_alloc",
			"rt_alloc_slow",
			"rt_str_alloc",
			"rt_old_alloc",
			"rt_gc_run",
			"rt_b_cons",
			"rt_b_vec",
			"rt_b_map_from_pairs",
			"rt_intern_buf_ptr",
		},
		visited,
	)
	c11 := func() any { if alTruthy(alGet(c10, "uses-syms")) { return alPut(c10, "uses-heap", true) }; return c10 }()
	hasF64 := alOr(
		(!(alGet(c11, "has-f64") == nil)),
		func() any {
			return alOr(
				(!(alGet(c11, "has-f64v") == nil)),
				func() any {
					return alOr(
						(!(alGet(c11, "has-f32v") == nil)),
						func() any {
							return alAnd(
								((!(alGet(visited, "rt_f64_box") == nil)) || (!(alGet(visited, "rt_w1d_f64_box") == nil))),
								func() any {
									return xaBeWasmRawHasF64ProdP(mapKeys(visited), bodyM, td, bcloTbl)
								},
							)
						},
					)
				},
			)
		},
	)
	if alTruthy(hasF64) {
		return alPut(c11, "has-f64", true)
	} else {
		return c11
	}
}

// Overlay Alien-S routine forms `forms` onto `(list body-m alias-m sigs lbl-m form-m ovr-set)`.
// local
func xaBeWasmOverlayForms(forms any, st any, markOvr any) any {
	if (forms == nil) {
		return st
	} else {
		f := alHead(forms)
		if (pairp(f) && alEqual(xaAirRtKwStr(alHead(f)), "routine")) {
			hdr := xaAirRtParseRoutineHdr(f)
			nm := nth(0, hdr)
			ps := nth(1, hdr)
			rs := nth(2, hdr)
			ats := nth(3, hdr)
			bd := nth(4, hdr)
			ar := func() any { if alTruthy(xaAirRtVariadicRtP(nm)) { return -1 }; return xaListLen(ps) }()
			return xaBeWasmOverlayForms(
				alTail(forms),
				[]any{
					xaSbPut(nm, bd, nth(0, st)),
					xaAirRtShakeRegAttrAliases(ats, nm, xaSbPut(nm, nm, nth(1, st))),
					xaSbPut(nm, rs, nth(2, st)),
					xaAirRtRegEntryAliases(ats, ar, xaSbPut(nm, []any{nm, nil, ar}, nth(3, st))),
					alPut(nth(4, st), nm, f),
					func() any { if alTruthy(markOvr) { return alPut(nth(5, st), nm, true) }; return nth(5, st) }(),
				},
				markOvr,
			)
		} else {
			return xaBeWasmOverlayForms(alTail(forms), st, markOvr)
		}
	}
}

// Collect exact Wasm32 runtime roots from user AIR operands `ops` (`const-p` true only for `h.const`).
// local
func xaBeWasmRootOps(ops any, dm any, constP any, acc any) any {
	if (ops == nil) {
		return acc
	} else {
		op := alHead(ops)
		tg := xaAirVOpTag(op)
		a1 := xaAirVOpArg1(op)
		acc1 := func() any {
			if (alTruthy(constP) && alEq(tg, alSym("imm-sym")) && (!(alEqual(stringDowncase(alStr(a1)), "t")))) {
				return alCons("rt_init_syms_wasm", alCons("rt_intern_buf_ptr", acc))
			} else if (alTruthy(constP) &&
				alEq(tg, alSym("imm-i")) &&
				numberp(a1) &&
				(!f64p(a1)) &&
				(!alTruthy(xaBeA64FixnumFits(a1)))) {
				return alCons("rt_init_bigs_wasm", alCons("rt_cstr_to_num", acc))
			} else if alEq(tg, alSym("imm-data")) {
				e := func() any { if (dm == nil) { return nil }; return alGet(dm, a1) }()
				kd := func() any { if (e == nil) { return "" }; return nth(0, e) }()
				if alEqual(kd, "symbol") {
					return alCons("rt_init_syms_wasm", alCons("rt_intern_buf_ptr", acc))
				} else if alEqual(kd, "bigint") {
					return alCons("rt_init_bigs_wasm", alCons("rt_cstr_to_num", acc))
				} else if (alEqual(kd, "pair") || alEqual(kd, "vec") || alEqual(kd, "map")) {
					return alCons("rt_b_cons", alCons("rt_b_vec", alCons("rt_w2p_alloc_vec_nil", alCons("rt_rem_slot", alCons("rt_b_map_from_pairs", alCons("rt_init_syms_wasm", alCons("rt_intern_buf_ptr", acc)))))))
				} else {
					return acc
				}
			} else {
				return acc
			}
		}()
		return xaBeWasmRootOps(alTail(ops), dm, constP, acc1)
	}
}

// Collect exact Wasm32 runtime roots from user AIR instructions `i..n-1` onto `acc`.
// local
func xaBeWasmRootInsts(insts any, i any, n any, dm any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		a0 := xaBeWasmRootOps(args, dm, alEqual(op, "h.const"), acc)
		a1 := func() any {
			if (alEqual(op, "call") || alEqual(op, "call.u") || alEqual(op, "call.rt")) {
				cn := xaAirVCalleeName(args)
				if (stringp(cn) && alTruthy(stringEqAt(cn, 0, "rt_"))) {
					return alCons(cn, a0)
				} else {
					return a0
				}
			} else if alEqual(op, "l.sym.addr") {
				sn := alStr(xaAirVOpArg1(alHead(args)))
				if alTruthy(stringEqAt(sn, 0, "rt_")) {
					return alCons(sn, a0)
				} else {
					return a0
				}
			} else if alEqual(op, "l.alloc") {
				return alCons("rt_cons_slow", alCons("rt_alloc_slow", alCons("rt_alloc", alCons("rt_gc_run", a0))))
			} else if alEqual(op, "l.alloc.fill") {
				return alCons("rt_alloc_slow", alCons("rt_alloc", alCons("rt_gc_run", alCons("rt_wasm_alloc_fill", alCons("rt_rem_slot", a0)))))
			} else if alEqual(op, "l.store.wb") {
				return alCons("rt_rem_slot", a0)
			} else if alEqual(op, "h.clo.new") {
				if (xaListLen(args) > 1) {
					return alCons("rt_alloc_clo", alCons("rt_alloc_slow", alCons("rt_gc_run", alCons("rt_err_arity_clo", a0))))
				} else {
					return alCons("rt_err_arity_clo", a0)
				}
			} else if (alEqual(op, "call.clo") || alEqual(op, "h.mv.call")) {
				return alCons("rt_err_notfn", alCons("rt_err_arity_clo", a0))
			} else if (alEqual(op, "l.sdiv") ||
				alEqual(op, "l.udiv") ||
				alEqual(op, "l.srem") ||
				alEqual(op, "l.urem")) {
				return alCons("rt_div_zero", a0)
			} else if (alEqual(op, "h.arena.enter") || alEqual(op, "h.arena.exit")) {
				return alCons("rt_arena_enter", alCons("rt_arena_exit", alCons("rt_arena_exit_mv", alCons("rt_arena_unwind_to_depth", alCons("rt_w2p_wasm_arena_unwind", a0)))))
			} else if alEqual(op, "l.bswap") {
				return alCons("rt_wasm_bswap64", a0)
			} else if alEqual(op, "l.mulh") {
				return alCons("rt_wasm_mulh", a0)
			} else if alEqual(op, "l.umulh") {
				return alCons("rt_wasm_umulh", a0)
			} else if alEqual(op, "l.sys") {
				return alCons(alCat("rt_wasm_sys_", alStr(xaAirVOpArg1(alHead(args)))), a0)
			} else if (alEqual(op, "l.fma") || alEqual(op, "v.fma")) {
				return alCons("rt_fma_soft_f64", alCons("rt_fma_soft_f32", a0))
			} else if (alEqual(op, "l.fmsub") || alEqual(op, "v.fmsub")) {
				return alCons("rt_fmsub_soft_f64", alCons("rt_fmsub_soft_f32", a0))
			} else if (alEqual(op, "l.f16.widen") || alEqual(op, "v.f16.widen")) {
				return alCons("rt_f16_to_f32", a0)
			} else if (alEqual(op, "l.f16.narrow") || alEqual(op, "v.f16.narrow")) {
				return alCons("rt_f32_to_f16", a0)
			} else {
				return a0
			}
		}()
		return xaBeWasmRootInsts(insts, alWrap((i + 1)), n, dm, a1)
	}
}

// Collect exact Wasm32 runtime roots across blocks `bi..nb-1` of a user function (including `unreachable` -> `rt_err_type`).
// local
func xaBeWasmRootBlks(blks any, bi any, nb any, dm any, acc any) any {
	if (bi >= nb) {
		return acc
	} else {
		b := xaAirVBlkAt(blks, bi)
		insts := xaAirBlkInsts(b)
		a0 := xaBeWasmRootInsts(insts, 0, xaAirVNinsts(insts), dm, acc)
		tm := xaAirBlkTerm(b)
		top := func() any { if (tm == nil) { return "" }; return alStr(xaAirTermOp(tm)) }()
		targs := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
		a1 := xaBeWasmRootOps(targs, dm, nil, a0)
		rg := func() any { if ((!(tm == nil)) && (!(xaBeWasmRetguard(xaAirTermAttrs(tm)) == nil))) { return alCons("rt_wasm_retguard", alCons("rt_err_i64_val", alCons("rt_err_type", a1))) }; return a1 }()
		a2 := func() any {
			if (alEqual(top, "tailcall") || alEqual(top, "tailcall.u") || alEqual(top, "tailcall.rt")) {
				cn := xaAirVCalleeName(targs)
				if (stringp(cn) && alTruthy(stringEqAt(cn, 0, "rt_"))) {
					return alCons(cn, rg)
				} else {
					return rg
				}
			} else if alEqual(top, "tailcall.clo") {
				return alCons("rt_err_notfn", alCons("rt_err_arity_clo", rg))
			} else if alEqual(top, "trap") {
				k := alStr(xaAirVOpArg1(alHead(targs)))
				return alCons(func() any {
					if alEqual(k, "user") {
						return "rt_b_error"
					} else if alEqual(k, "user_str") {
						return "rt_wasm_error_str"
					} else {
						return xaAirRtTrapLabel(k)
					}
				}(), rg)
			} else if alEqual(top, "unreachable") {
				return alCons("rt_err_type", rg)
			} else {
				return rg
			}
		}()
		return xaBeWasmRootBlks(blks, alWrap((bi + 1)), nb, dm, a2)
	}
}

// Collect exact Wasm32 runtime roots across all user functions `fns`.
// local
func xaBeWasmRootFns(fns any, dm any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		blks := xaAirFnBlocks(alHead(fns))
		return xaBeWasmRootFns(alTail(fns), dm, xaBeWasmRootBlks(blks, 0, xaAirVNblks(blks), dm, acc))
	}
}

// True when `s` is a built-in Wasm32 backend intrinsic or unconditionally emitted Wasm static data cell (safe on the
// zero-portable fast path without overlaying `xa-be-wasm-rt-diet-overrides-for`).
// local
func xaBeWasmFastBuiltinP(s any) any {
	return (alEqual(s, "rt_wasm_memory_size") ||
		alEqual(s, "rt_wasm_memory_grow") ||
		alEqual(s, "rt_wasm_host_write") ||
		alEqual(s, "rt_wasm_host_read") ||
		alEqual(s, "rt_wasm_host_exit") ||
		alEqual(s, "rt_wasm_clock_ns") ||
		alEqual(s, "rt_wasm_wall_ns") ||
		alEqual(s, "rt_wasm_stack_trap") ||
		alEqual(s, "rt_wasm_oob_trap") ||
		alEqual(s, "rt_wasm_sync_memlim") ||
		alEqual(s, "rt_wasm_host_return") ||
		alEqual(s, "rt_wasm_reset_state") ||
		alEqual(s, "rt_wasm_restore_state") ||
		alEqual(s, "rt_wasm_image_end") ||
		alEqual(s, "rt_wasm_mmap_base") ||
		alEqual(s, "rt_wasm_mm_brk") ||
		alEqual(s, "rt_wasm_mm_free") ||
		alEqual(s, "rt_wasm_ffi_base") ||
		alEqual(s, "rt_wasm_ffi_extent") ||
		alEqual(s, "rt_wasm_ffi_free_head") ||
		alEqual(s, "rt_wasm_ffi_limit") ||
		alEqual(s, "rt_wasm_msg_oob") ||
		alEqual(s, "rt_wasm_msg_stk") ||
		alEqual(s, "rt_wasm_sp_nl") ||
		alEqual(s, "rt_wasm_tail_argv") ||
		alEqual(s, "rt_wasm_scratch_cells") ||
		alEqual(s, "rt_wasm_static_str_t") ||
		alEqual(s, "rt_wasm_static_sym_t") ||
		alEqual(s, "rt_semi_size") ||
		alEqual(s, "rt_hash_seed") ||
		alEqual(s, "rt_val_empty_str") ||
		alEqual(s, "rt_str_empty") ||
		alEqual(s, "rt_val_t") ||
		alEqual(s, "rt_main_stk_limit"))
}

// True when every symbol in `ks` is either in `own-alias` or a built-in Wasm32 intrinsic/static data cell.
// local
func xaBeWasmAllFastOkP(ks any, ownAlias any) any {
	if (ks == nil) {
		return true
	} else {
		s := alHead(ks)
		if (alTruthy(xaSbHasP(s, ownAlias)) || alTruthy(xaBeWasmFastBuiltinP(s))) {
			return xaBeWasmAllFastOkP(alTail(ks), ownAlias)
		} else {
			return nil
		}
	}
}

// Filter routine forms in `forms` to those visited in `vis` and matching `want-ovr` membership in `ovr-set`.
// local
func xaBeWasmPickForms(forms any, vis any, ovrSet any, wantOvr any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if (pairp(f) && alEqual(xaAirRtKwStr(alHead(f)), "routine")) {
			nm := xaAirRtRoutineName(f)
			keep := ((!(alGet(vis, nm) == nil)) && alEq((!(alGet(ovrSet, nm) == nil)), wantOvr))
			return xaBeWasmPickForms(
				alTail(forms),
				vis,
				ovrSet,
				wantOvr,
				func() any { if alTruthy(keep) { return alCons(f, acc) }; return acc }(),
			)
		} else {
			return xaBeWasmPickForms(alTail(forms), vis, ovrSet, wantOvr, acc)
		}
	}
}

// Collect visited own/override forms from `form-m` in deterministic order `names` (deduplicated via `seen`).
// local
func xaBeWasmPickOwn(names any, vis any, formM any, seen any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		nm := alHead(names)
		if ((alGet(vis, nm) == nil) || (!(alGet(seen, nm) == nil))) {
			return xaBeWasmPickOwn(alTail(names), vis, formM, seen, acc)
		} else {
			f := alGet(formM, nm)
			return xaBeWasmPickOwn(
				alTail(names),
				vis,
				formM,
				alPut(seen, nm, true),
				func() any { if (f == nil) { return acc }; return alCons(f, acc) }(),
			)
		}
	}
}

// True when every key in `ks` is mapped to a non-nil value in `m2`.
// local
func xaBeWasmMapKeysInP(ks any, m2 any) any {
	if (ks == nil) {
		return true
	} else if (alGet(m2, alHead(ks)) == nil) {
		return nil
	} else {
		return xaBeWasmMapKeysInP(alTail(ks), m2)
	}
}

// True when maps `m1` and `m2` contain the exact same key set (used for monotonic fixpoint convergence).
// local
func xaBeWasmMapEqP(m1 any, m2 any) any {
	return alAnd((alLen(m1) == alLen(m2)), func() any { return xaBeWasmMapKeysInP(mapKeys(m1), m2) })
}

// Compute exact raw-shaking roots for one fixpoint iteration given base `roots`, current `caps`, and previous `vis`.
// local
func xaBeWasmRtIterRoots(roots any, caps any, vis any) any {
	w0 := func() any { if alTruthy(alGet(caps, "uses-heap")) { return xaAppendFast([]any{"rt_gc_run", "rt_alloc_slow", "rt_rem_slot", "rt_wasm_alloc_fill"}, roots) }; return roots }()
	w1 := func() any { if alTruthy(alGet(caps, "uses-arena")) { return xaAppendFast([]any{"rt_arena_unwind_to_depth", "rt_w2p_wasm_arena_unwind"}, w0) }; return w0 }()
	w2 := func() any { if alTruthy(alGet(caps, "uses-syms")) { return alCons("rt_init_syms_wasm", alCons("rt_intern_buf_ptr", w1)) }; return w1 }()
	w3 := func() any { if alTruthy(alGet(caps, "has-big")) { return alCons("rt_init_bigs_wasm", alCons("rt_cstr_to_num", w2)) }; return w2 }()
	w4 := func() any { if ((!(vis == nil)) && alTruthy(alGet(vis, "rt_call_clo"))) { return alCons("rt_err_notfn", w3) }; return w3 }()
	if ((!(vis == nil)) && alTruthy(alGet(vis, "rt_call_clo_vec"))) {
		return alCons("rt_err_notfn", alCons("rt_err_not_vec", alCons("rt_prim_oob", w4)))
	} else {
		return w4
	}
}

// True when S-expr `x` is a kind-64 / code-22 test `(== sub 64)`, `(== kind 64)`, or `(== code 22)`.
// local
func xaBeWasmEbTestP(x any) any {
	return (pairp(x) &&
		alEq(alHead(x), alSym("==")) &&
		pairp(alTail(x)) &&
		pairp(alTail(alTail(x))) &&
		(alTail(alTail(alTail(x))) == nil) &&
		(((alEq(nth(1, x), alSym("sub")) || alEq(nth(1, x), alSym("kind"))) && alEqual(nth(2, x), 64)) ||
			(alEq(nth(1, x), alSym("code")) && alEqual(nth(2, x), 22))))
}

// Strip kind-64 / code-22 arms and revert GC bitmasks in one Alien-S expression when `has-ext-bytes` is false.
// Uses explicit continuation stack so Stage-0 compliance holds (zero non-tail direct self-recursion).
// local
func xaBeWasmStripEbExpr(expr any) any {
	return xaBeWasmStripEbStep(expr, nil)
}

// Continuation trampoline for `xa-be-wasm-strip-eb-expr`.
// local
func xaBeWasmStripEbStep(x any, k any) any {
	if alEqual(x, 38306088) {
		return xaBeWasmStripEbCont(38305832, k)
	} else if alEqual(x, 577282360) {
		return xaBeWasmStripEbCont(577282104, k)
	} else if alEqual(x, 577282362) {
		return xaBeWasmStripEbCont(577282106, k)
	} else if (!pairp(x)) {
		return xaBeWasmStripEbCont(x, k)
	} else if (alEq(alHead(x), alSym("if")) &&
		pairp(alTail(x)) &&
		alTruthy(xaBeWasmEbTestP(nth(1, x))) &&
		(alTail(alTail(alTail(x))) == nil)) {
		return xaBeWasmStripEbCont([]any{alSym("progn")}, k)
	} else {
		return xaBeWasmStripEbList(x, nil, alEq(alHead(x), alSym("or")), k)
	}
}

// Strip elements of list `xs`, dropping `(== sub 64)` from `(or ...)` forms.
// local
func xaBeWasmStripEbList(xs any, acc any, orP any, k any) any {
	if (xs == nil) {
		return xaBeWasmStripEbCont(reverse(acc), k)
	} else if (alTruthy(orP) && alTruthy(xaBeWasmEbTestP(alHead(xs)))) {
		return xaBeWasmStripEbList(alTail(xs), acc, orP, k)
	} else {
		return xaBeWasmStripEbStep(alHead(xs), alCons([]any{acc, alTail(xs), orP}, k))
	}
}

// Apply one continuation frame of `xa-be-wasm-strip-eb-step`.
// local
func xaBeWasmStripEbCont(v any, k any) any {
	if (k == nil) {
		return v
	} else {
		fr := alHead(k)
		return xaBeWasmStripEbList(nth(1, fr), alCons(v, nth(0, fr)), nth(2, fr), alTail(k))
	}
}

// Collect routine forms matching `nms` from `forms` into a name -> form map for zero-bloat Wasm32 pruning.
// local
func xaBeWasmEbCollectForms(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		return xaBeWasmEbCollectForms(
			alTail(forms),
			func() any {
				if (pairp(f) &&
					alEqual(xaAirRtKwStr(alHead(f)), "routine") &&
					pairp(alTail(f)) &&
					stringp(nth(1, f)) &&
					alTruthy(xaBeWasmHasStrP(
						[]any{
							"rt_type_name",
							"rt_w1d_hash_d",
							"rt_wasm_retguard",
							"rt_gc_scan_obj",
							"rt_w1s_gc_scan_major_loop",
							"rt_w1s_gc_scan_minor_loop",
							"rt_w1s_arena_evac_val",
							"rt_w1s_evac_slots",
							"rt_w1s_remset_ptr_obj_p",
							"rt_w1s_gc_scan_obj_2gen",
							"rt_w1s_gc_scan_obj_minor",
						},
						nth(1, f),
					))) {
					return alPut(acc, nth(1, f), f)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Produce stripped Wasm32 overrides for shared routines containing kind-64 / code-22 arms when `has-ext-bytes` is nil.
// local
func xaBeWasmEbZeroBloatOverrides(caps any, ebFmap any, stBase any) any {
	if alTruthy(alGet(caps, "has-ext-bytes")) {
		return nil
	} else {
		return xaBeWasmEbZbLoop(
			[]any{
				"rt_type_name",
				"rt_w1d_hash_d",
				"rt_wasm_retguard",
				"rt_gc_scan_obj",
				"rt_w1s_gc_scan_major_loop",
				"rt_w1s_gc_scan_minor_loop",
				"rt_w1s_arena_evac_val",
				"rt_w1s_evac_slots",
				"rt_w1s_remset_ptr_obj_p",
				"rt_w1s_gc_scan_obj_2gen",
				"rt_w1s_gc_scan_obj_minor",
			},
			ebFmap,
			nth(4, stBase),
			nil,
		)
	}
}

// Lookup and strip each named routine in `nms` from `ovrmap` (preferred) or `base-fmap`, prepending to `acc`.
// local
func xaBeWasmEbZbLoop(nms any, baseFmap any, ovrmap any, acc any) any {
	if (nms == nil) {
		return acc
	} else {
		nm := alHead(nms)
		f0 := alGet(ovrmap, nm)
		f := func() any { if (f0 == nil) { return alGet(baseFmap, nm) }; return f0 }()
		return xaBeWasmEbZbLoop(
			alTail(nms),
			baseFmap,
			ovrmap,
			func() any { if (f == nil) { return acc }; return alCons(xaBeWasmStripEbExpr(f), acc) }(),
		)
	}
}

// Run monotonic capability-refinement and raw runtime shaking to a genuine fixpoint (fails closed if `rem` exhausts).
// local
func xaBeWasmRtFixpoint(rem any, caps any, vis any, st0 any, rtFullSet any, ownBase any, baseRoots any, td any, bcloTbl any, compactP any, ebFmap any) any {
	ovrs0 := xaAppendFast(
		ownBase,
		xaAppendFast(
			xaBeWasmRtOverrideRoutines(),
			xaBeWasmRtDietOverridesFor(caps, rtFullSet, compactP),
		),
	)
	stPre := xaBeWasmOverlayForms(ovrs0, st0, true)
	zb := xaBeWasmEbZeroBloatOverrides(caps, ebFmap, stPre)
	st := func() any { if (zb == nil) { return stPre }; return xaBeWasmOverlayForms(zb, stPre, true) }()
	w := xaBeWasmRtIterRoots(baseRoots, caps, vis)
	visNext := xaAirRtRawWorklistIndexed(w, map[any]any{}, nth(1, st), nth(0, st), td, bcloTbl, nil)
	capsNext := xaBeWasmRefineCapsRaw(caps, visNext, nth(0, st), td, bcloTbl)
	if ((!(vis == nil)) &&
		alTruthy(xaBeWasmMapEqP(caps, capsNext)) &&
		alTruthy(xaBeWasmMapEqP(vis, visNext))) {
		return []any{capsNext, visNext, st}
	} else if (rem <= 1) {
		panic("xa-be-wasm: runtime capability/shaking fixpoint did not converge")
	} else {
		return xaBeWasmRtFixpoint(
			alWrap((rem - 1)),
			capsNext,
			visNext,
			st0,
			rtFullSet,
			ownBase,
			baseRoots,
			td,
			bcloTbl,
			compactP,
			ebFmap,
		)
	}
}

// True when string `s` appears in string list `xs` (Stage-0 tail-recursive).
// local
func xaBeWasmHasStrP(xs any, s any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), s) {
		return true
	} else {
		return xaBeWasmHasStrP(alTail(xs), s)
	}
}

// Build Wasm32 runtime functions and data in a single pre-lowering pass with a zero-portable fast path.
// Returns `(list rfns own-fns rt-dm rt-lbl-map rt-mod-data caps bclo-refs1)`.
func xaBeWasmBuildRt(td any, lmod any, cmod any, dm any, bcloFlbls any, bcloRefs0 any, exps any, exts any, caps0 any) any {
	bcloTbl := xaAirRtBcloTable()
	r0 := xaBeWasmRootFns(
		xaAirModFuncs(lmod),
		dm,
		xaAppendFast(bcloFlbls, []any{"rt_init_main_tc", "rt_wasm_ffi_alloc", "rt_wasm_ffi_free"}),
	)
	r1 := func() any { if pairp(bcloFlbls) { return alCons("rt_err_arity_clo", r0) }; return r0 }()
	r2 := func() any {
		if pairp(exps) {
			return xaAppendFast(
				[]any{
					"rt_ffi_i64_to_val",
					"rt_ffi_u64_to_val",
					"rt_ffi_bool_to_val",
					"rt_ffi_box_f64",
					"rt_ffi_cstr_to_val",
					"rt_ffi_val_to_i64",
					"rt_ffi_val_to_u64",
					"rt_ffi_val_to_i32",
					"rt_ffi_val_to_u32",
					"rt_ffi_val_to_bool",
					"rt_ffi_val_to_f64",
					"rt_ffi_val_to_f32",
					"rt_ffi_cleanup_unwind",
				},
				r1,
			)
		} else {
			return r1
		}
	}()
	r3a := func() any { if (pairp(exts) || alTruthy(alGet(caps0, "uses-ffi-cleanup"))) { return alCons("rt_ffi_cleanup_unwind", r2) }; return r2 }()
	r3 := func() any {
		if (alTruthy(xaBeWasmHasStrP(r0, "rt_ffi_handle_take")) ||
			alTruthy(xaBeWasmHasStrP(r0, "rt_ffi_handle_new"))) {
			return alCons("rt_ffi_handle_poison_busy", r3a)
		} else {
			return r3a
		}
	}()
	r4 := func() any {
		if alTruthy(alGet(caps0, "uses-arena")) {
			return xaAppendFast(
				[]any{
					"rt_arena_unwind_to_depth",
					"rt_w2p_wasm_arena_unwind",
					"rt_arena_enter",
					"rt_arena_exit",
					"rt_arena_exit_mv",
				},
				r3,
			)
		} else {
			return r3
		}
	}()
	r5 := func() any { if alTruthy(alGet(caps0, "uses-syms")) { return alCons("rt_init_syms_wasm", alCons("rt_intern_buf_ptr", r4)) }; return r4 }()
	r6 := func() any { if alTruthy(alGet(caps0, "has-big")) { return alCons("rt_init_bigs_wasm", alCons("rt_cstr_to_num", r5)) }; return r5 }()
	ownBase := xaAppendFast(
		xaBeWasmRtSysRoutines(),
		xaAppendFast(xaBeWasmRtHelperRoutines(), xaBeWasmRtFfiRoutines()),
	)
	fastTry := ((alGet(caps0, "uses-heap") == nil) &&
		(alGet(caps0, "uses-syms") == nil) &&
		(alGet(caps0, "uses-arena") == nil) &&
		(alGet(caps0, "uses-ffi-cleanup") == nil) &&
		(exps == nil) &&
		(exts == nil) &&
		(bcloFlbls == nil))
	fastForms := func() any {
		if alTruthy(fastTry) {
			return alCons(xaBeWasmDietInitTcRoutine(nil, nil), alCons([]any{
				alSym("routine"),
				"rt_restore_heap_regs",
				nil,
				alSym("->"),
				nil,
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{alSym("ret")},
			}, alCons([]any{
				alSym("routine"),
				"rt_sb_stack_err",
				nil,
				alSym("->"),
				nil,
				[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
				[]any{alSym("call-void"), "rt_wasm_stack_trap"},
				[]any{alSym("ret")},
			}, ownBase)))
		} else {
			return nil
		}
	}()
	fst := func() any {
		if alTruthy(fastTry) {
			return xaBeWasmOverlayForms(
				fastForms,
				[]any{
					map[any]any{},
					map[any]any{},
					xaBeWasmIntrinsicSigs(xaAirRtDefaultSigs()),
					map[any]any{},
					map[any]any{},
					map[any]any{},
				},
				true,
			)
		} else {
			return nil
		}
	}()
	fvis := func() any { if alTruthy(fastTry) { return xaAirRtRawWorklistIndexed(r6, map[any]any{}, nth(1, fst), nth(0, fst), td, bcloTbl, nil) }; return nil }()
	if (alTruthy(fastTry) && alTruthy(xaBeWasmAllFastOkP(mapKeys(fvis), nth(1, fst)))) {
		ofrms := xaBeWasmPickOwn(mapKeys(nth(5, fst)), fvis, nth(4, fst), map[any]any{}, nil)
		ofns := xaAirRtLowerRoutines(ofrms, td, nth(2, fst))
		return []any{nil, ofns, map[any]any{}, map[any]any{}, nil, caps0, bcloRefs0}
	} else {
		return xaBeWasmBuildRtGeneral(td, cmod, r6, ownBase, bcloRefs0, bcloTbl, caps0)
	}
}

// General single-pass Wasm32 runtime builder when at least one portable runtime routine is reachable.
// local
func xaBeWasmBuildRtGeneral(td any, cmod any, roots any, ownBase any, bcloRefs0 any, bcloTbl any, caps0 any) any {
	wo := nth(8, td)
	compactP := ((!(wo == nil)) && (!(alGet(wo, "compact") == nil)))
	forms := xaAirRtFullMergedFormsFor(td)
	maps := xaAirRtRawBuildMapsAndLbls(
		forms,
		map[any]any{},
		map[any]any{},
		xaBeWasmIntrinsicSigs(xaAirRtDefaultSigs()),
		nil,
		map[any]any{},
	)
	st0 := []any{nth(0, maps), nth(1, maps), nth(2, maps), nth(4, maps), map[any]any{}, map[any]any{}}
	rtFullSet := nth(0, maps)
	sysRoots := []any{
		"rt_sb_stack_err",
		"rt_wasm_sys_mmap",
		"rt_wasm_sys_munmap",
		"rt_wasm_sys_write",
		"rt_wasm_sys_read",
		"rt_wasm_sys_exit_group",
		"rt_wasm_sys_exit",
		"rt_wasm_sys_clock_gettime",
		"rt_wasm_bswap64",
		"rt_wasm_umulh",
		"rt_wasm_mulh",
	}
	baseRoots := xaAppendFast(sysRoots, roots)
	ebFmap := xaBeWasmEbCollectForms(forms, map[any]any{})
	fp := xaBeWasmRtFixpoint(
		16,
		caps0,
		nil,
		st0,
		rtFullSet,
		ownBase,
		baseRoots,
		td,
		bcloTbl,
		compactP,
		ebFmap,
	)
	caps := nth(0, fp)
	vis := nth(1, fp)
	st := nth(2, fp)
	dr := xaAirRtSplitModItems(forms, nil, nil)
	rtModData := xaAirRtRawLiveData(alHead(dr), vis, nil)
	rfnsRaw := xaBeWasmPickForms(alTail(dr), vis, nth(5, st), nil, nil)
	ownRaw := xaBeWasmPickOwn(mapKeys(nth(5, st)), vis, nth(4, st), map[any]any{}, nil)
	rfns := xaAirRtLowerRoutines(rfnsRaw, td, nth(2, st))
	ownFns := xaAirRtLowerRoutines(ownRaw, td, nth(2, st))
	rtMod := xaAirMkMod("xa_rt_full", rtModData, xaAppendFast(rfns, ownFns), []any{"privileged"})
	bcloRefs1 := xaAirM4bMergeBclos(bcloRefs0, xaAirRtCollectBcloRefs(rtMod, cmod))
	rtDm := xaAirBuildDataMapLoop(rtModData, map[any]any{})
	rtLblMap := xaAirRtAddTrampLbls(nth(3, st))
	return []any{rfns, ownFns, rtDm, rtLblMap, rtModData, caps, bcloRefs1}
}

// Return the first missing runtime dependency name for stub `nm` in `mc`, or nil when all required helpers exist.
func xaBeWasmStubMissingDep(nm any, mc any) any {
	return xaBeWasmStrCase(
		nm,
		"rt_gc_entry"(func() any { if (xaBeWasmFnInfo("rt_gc_run", mc) == nil) { return "rt_gc_run" }; return nil }()),
		"rt_call_clo"(func() any { if (xaBeWasmFnInfo("rt_err_notfn", mc) == nil) { return "rt_err_notfn" }; return nil }()),
		"rt_call_clo_vec"(
			func() any {
				if (xaBeWasmFnInfo("rt_err_notfn", mc) == nil) {
					return "rt_err_notfn"
				} else if (xaBeWasmFnInfo("rt_err_not_vec", mc) == nil) {
					return "rt_err_not_vec"
				} else if (xaBeWasmFnInfo("rt_prim_oob", mc) == nil) {
					return "rt_prim_oob"
				} else {
					return nil
				}
			}(),
		),
		"__wasm_alloc_hdr"(func() any { if (xaBeWasmFnInfo("rt_alloc_slow", mc) == nil) { return "rt_alloc_slow" }; return nil }()),
		("__wasm_sdiv"("__wasm_udiv", "__wasm_srem", "__wasm_urem"))(func() any { if (xaBeWasmFnInfo("rt_div_zero", mc) == nil) { return "rt_div_zero" }; return nil }()),
		else_(nil),
	)
}

// Fail closed at build time if any reachable stub in `live-seen` is missing a required runtime dependency.
func xaBeWasmVerifyLiveStubs(specs any, liveSeen any, mc any) any {
	if (specs == nil) {
		return true
	} else {
		nm := nth(0, alHead(specs))
		idx := xaBeWasmFidx(nm, mc)
		dep := func() any { if (alGet(liveSeen, idx) == nil) { return nil }; return xaBeWasmStubMissingDep(nm, mc) }()
		if (!(dep == nil)) {
			panic(alCat("xa-be-wasm: reachable stub ", nm, " missing required runtime helper ", dep))
		} else {
			return xaBeWasmVerifyLiveStubs(alTail(specs), liveSeen, mc)
		}
	}
}

// True when runtime builtin `nm` always returns a tagged string (tag 2).
// local
func xaBeWasmStrRtP(nm any) any {
	return xaBeWasmStrCase(
		nm,
		"rt_b_str"(
			"rt_str_append2",
			"rt_b_string_append",
			"rt_b_string_join",
			"rt_b_substring",
			"rt_b_string_downcase",
			"rt_b_symbol_to_string",
			"rt_b_number_to_string",
			"rt_b_format_sexp",
			"rt_b_f64_to_str",
			"rt_b_slice_to_string",
			"rt_b_strbuf_to_str",
			"rt_b_bytes_concat",
			"rt_b_read_file",
			"rt_b_mmap_file",
			"rt_wasm_print_str_fd",
		)(true),
		else_(nil),
	)
}

// True when `fn` mentions any `rt_b_print`, `rt_b_print_err`, `rt_b_str`, or single-arg `trap user`.
// local
func xaBeWasmFnHasPsP(blks any, bi any, nb any) any {
	if (bi >= nb) {
		return nil
	} else {
		b := xaAirVBlkAt(blks, bi)
		tm := xaAirBlkTerm(b)
		top := func() any { if (tm == nil) { return "" }; return alStr(xaAirTermOp(tm)) }()
		targs := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
		tn := func() any { if alEqual(top, "tailcall.rt") { return xaAirVCalleeName(targs) }; return nil }()
		isUerr := (alEqual(top, "trap") &&
			(xaListLen(targs) == 2) &&
			alEqual(alStr(xaAirVOpArg1(alHead(targs))), "user"))
		if (alEqual(tn, "rt_b_print") ||
			alEqual(tn, "rt_b_print_err") ||
			alEqual(tn, "rt_b_str") ||
			alTruthy(isUerr) ||
			alTruthy(xaBeWasmInstsHasPsP(xaAirBlkInsts(b), 0, xaAirVNinsts(xaAirBlkInsts(b))))) {
			return true
		} else {
			return xaBeWasmFnHasPsP(blks, alWrap((bi + 1)), nb)
		}
	}
}

// Helper for `xa-be-wasm-fn-has-ps-p` over block instructions `i..n-1`.
// local
func xaBeWasmInstsHasPsP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		ins := xaAirVInstAt(insts, i)
		cn := func() any { if alEqual(alStr(xaAirInstOp(ins)), "call.rt") { return xaAirVCalleeName(xaAirInstArgs(ins)) }; return nil }()
		if (alEqual(cn, "rt_b_print") || alEqual(cn, "rt_b_print_err") || alEqual(cn, "rt_b_str")) {
			return true
		} else {
			return xaBeWasmInstsHasPsP(insts, alWrap((i + 1)), n)
		}
	}
}

// Collect direct string-typed and fixnum-typed SSA defs across instructions `i..n-1` into `(cons sm fm)`.
// local
func xaBeWasmSfInsts(insts any, i any, n any, dm any, sm any, fm any) any {
	if (i >= n) {
		return alCons(sm, fm)
	} else {
		ins := xaAirVInstAt(insts, i)
		ds := xaAirInstDsts(ins)
		if ((ds == nil) || pairp(alTail(ds))) {
			return xaBeWasmSfInsts(insts, alWrap((i + 1)), n, dm, sm, fm)
		} else {
			dn := xaAirVDstName(alHead(ds))
			op := alStr(xaAirInstOp(ins))
			args := xaAirInstArgs(ins)
			fk := xaAirH2lExtractFactKind(xaAirInstFacts(ins))
			isS := alOr(
				alEqual(fk, "string"),
				func() any {
					return alOr(
						alAnd(
							alEqual(op, "h.const"),
							func() any {
								return alAnd(
									pairp(args),
									func() any {
										return alOr(
											alEq(xaAirVOpTag(alHead(args)), alSym("imm-str")),
											func() any {
												return alAnd(
													alEq(xaAirVOpTag(alHead(args)), alSym("imm-data")),
													func() any {
														return func() any {
															e := func() any { if (dm == nil) { return nil }; return alGet(dm, xaAirVOpArg1(alHead(args))) }()
															return (pairp(e) && alEqual(nth(0, e), "string"))
														}()
													},
												)
											},
										)
									},
								)
							},
						),
						func() any {
							return alOr(
								(alEqual(op, "l.tag") &&
									pairp(alTail(args)) &&
									alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i")) &&
									alEqual(xaAirVOpArg1(nth(1, args)), 2)),
								func() any {
									return alAnd(alEqual(op, "call.rt"), func() any { return xaBeWasmStrRtP(xaAirVCalleeName(args)) })
								},
							)
						},
					)
				},
			)
			isF := alOr(
				alEqual(fk, "fix"),
				func() any {
					return alOr(
						alEqual(op, "l.fix.word"),
						func() any {
							return alAnd(
								alEqual(op, "h.const"),
								func() any {
									return alAnd(
										pairp(args),
										func() any {
											return alAnd(
												alEq(xaAirVOpTag(alHead(args)), alSym("imm-i")),
												func() any {
													return alAnd(
														numberp(xaAirVOpArg1(alHead(args))),
														func() any {
															return alAnd(
																(!f64p(xaAirVOpArg1(alHead(args)))),
																func() any {
																	return xaBeA64FixnumFits(xaAirVOpArg1(alHead(args)))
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
			return xaBeWasmSfInsts(
				insts,
				alWrap((i + 1)),
				n,
				dm,
				func() any { if alTruthy(isS) { return alPut(sm, dn, true) }; return sm }(),
				func() any { if alTruthy(isF) { return alPut(fm, dn, true) }; return fm }(),
			)
		}
	}
}

// Collect `(blk-ref name args)` nodes from an operand worklist `stk` onto `acc` (100% tail-recursive).
// local
func xaBeWasmCollectBrefs(stk any, acc any) any {
	if (!pairp(stk)) {
		return acc
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (!pairp(x)) {
			return xaBeWasmCollectBrefs(rem, acc)
		} else if alEq(alHead(x), alSym("blk-ref")) {
			return xaBeWasmCollectBrefs(rem, alCons(x, acc))
		} else if alEq(alHead(x), alSym("var")) {
			return xaBeWasmCollectBrefs(rem, acc)
		} else if symbolp(alHead(x)) {
			return xaBeWasmCollectBrefs(alCons(alTail(x), rem), acc)
		} else {
			return xaBeWasmCollectBrefs(alCons(alHead(x), alCons(alTail(x), rem)), acc)
		}
	}
}

// Collect `(blk-ref ...)` nodes from block instructions `i..n-1` (covers `h.catch.enter` handler edges).
// local
func xaBeWasmInstBrefs(insts any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		ins := xaAirVInstAt(insts, i)
		return xaBeWasmInstBrefs(insts, alWrap((i + 1)), n, xaBeWasmCollectBrefs(xaAirInstArgs(ins), acc))
	}
}

// Collect direct `(sm fm)` facts and per-block outgoing `(blk-ref ...)` edges (instructions + terminators).
// local
func xaBeWasmSfBlks(blks any, bi any, nb any, dm any, sm any, fm any, bmap any, rawEdges any) any {
	if (bi >= nb) {
		return []any{sm, fm, bmap, rawEdges}
	} else {
		b := xaAirVBlkAt(blks, bi)
		bn := xaAirBlkName(b)
		insts := xaAirBlkInsts(b)
		ni := xaAirVNinsts(insts)
		sf := xaBeWasmSfInsts(insts, 0, ni, dm, sm, fm)
		tm := xaAirBlkTerm(b)
		eb0 := xaBeWasmInstBrefs(insts, 0, ni, nil)
		ebs := func() any { if (tm == nil) { return eb0 }; return xaBeWasmCollectBrefs(xaAirTermArgs(tm), eb0) }()
		return xaBeWasmSfBlks(
			blks,
			alWrap((bi + 1)),
			nb,
			dm,
			alHead(sf),
			alTail(sf),
			alPut(bmap, bn, b),
			alPut(rawEdges, bn, ebs),
		)
	}
}

// Prepend target block names of block-refs `brs` onto worklist `wl`.
// local
func xaBeWasmPushBrefTgts(brs any, wl any) any {
	if (brs == nil) {
		return wl
	} else {
		return xaBeWasmPushBrefTgts(alTail(brs), alCons(nth(1, alHead(brs)), wl))
	}
}

// Compute the exact set of block names reachable from entry worklist `wl` over `raw-edges`.
// local
func xaBeWasmCfgReach(wl any, reach any, rawEdges any) any {
	if (wl == nil) {
		return reach
	} else if (!(alGet(reach, alHead(wl)) == nil)) {
		return xaBeWasmCfgReach(alTail(wl), reach, rawEdges)
	} else {
		bn := alHead(wl)
		return xaBeWasmCfgReach(
			xaBeWasmPushBrefTgts(alGet(rawEdges, bn), alTail(wl)),
			alPut(reach, bn, true),
			rawEdges,
		)
	}
}

// Record reachable outgoing edges `brs` from `src-bn` into `(list in-cnt rpreds rincs)` (counting multiplicity).
// local
func xaBeWasmAddReachEdges(brs any, srcBn any, inCnt any, rpreds any, rincs any) any {
	if (brs == nil) {
		return []any{inCnt, rpreds, rincs}
	} else {
		br := alHead(brs)
		tn := nth(1, br)
		as := nth(2, br)
		c := alGet(inCnt, tn)
		return xaBeWasmAddReachEdges(
			alTail(brs),
			srcBn,
			alPut(inCnt, tn, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
			alPut(rpreds, tn, alCons(srcBn, alGet(rpreds, tn))),
			func() any { if (as == nil) { return rincs }; return alPut(rincs, tn, alCons(alCons(srcBn, as), alGet(rincs, tn))) }(),
		)
	}
}

// Build `(list in-cnt rpreds rincs)` restricted to edges leaving reachable blocks in `reach`.
// local
func xaBeWasmBuildReachCfg(blks any, bi any, nb any, reach any, rawEdges any, inCnt any, rpreds any, rincs any) any {
	if (bi >= nb) {
		return []any{inCnt, rpreds, rincs}
	} else {
		bn := xaAirBlkName(xaAirVBlkAt(blks, bi))
		if (alGet(reach, bn) == nil) {
			return xaBeWasmBuildReachCfg(blks, alWrap((bi + 1)), nb, reach, rawEdges, inCnt, rpreds, rincs)
		} else {
			st := xaBeWasmAddReachEdges(alGet(rawEdges, bn), bn, inCnt, rpreds, rincs)
			return xaBeWasmBuildReachCfg(
				blks,
				alWrap((bi + 1)),
				nb,
				reach,
				rawEdges,
				nth(0, st),
				nth(1, st),
				nth(2, st),
			)
		}
	}
}

// Scan block instructions for `(l.eq (l.and (l.val.bits v) 7) 2)` tag-2 guard on `cond-nm`; return `v` or nil.
// local
func xaBeWasmBlkTag2Var(insts any, i any, n any, condNm any, bm any, am any, em any) any {
	if (i >= n) {
		return alGet(em, condNm)
	} else {
		ins := xaAirVInstAt(insts, i)
		ds := xaAirInstDsts(ins)
		dn := func() any { if (pairp(ds) && (alTail(ds) == nil)) { return xaAirVDstName(alHead(ds)) }; return nil }()
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		bm1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.val.bits") &&
				pairp(args) &&
				alEq(xaAirVOpTag(alHead(args)), alSym("var"))) {
				return alPut(bm, dn, xaAirVOpArg1(alHead(args)))
			} else {
				return bm
			}
		}()
		am1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.and") &&
				pairp(alTail(args)) &&
				alEq(xaAirVOpTag(alHead(args)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(1, args)), 7) &&
				alTruthy(alGet(bm1, xaAirVOpArg1(alHead(args))))) {
				return alPut(am, dn, alGet(bm1, xaAirVOpArg1(alHead(args))))
			} else {
				return am
			}
		}()
		em1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.eq") &&
				pairp(alTail(args)) &&
				alEq(xaAirVOpTag(alHead(args)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(1, args)), 2) &&
				alTruthy(alGet(am1, xaAirVOpArg1(alHead(args))))) {
				return alPut(em, dn, alGet(am1, xaAirVOpArg1(alHead(args))))
			} else {
				return em
			}
		}()
		return xaBeWasmBlkTag2Var(insts, alWrap((i + 1)), n, condNm, bm1, am1, em1)
	}
}

// Attach tag-2 guard var `gv` strictly to single-predecessor true-branch targets (`in-cnt[tn] == 1`, `tn != entry`,
// `tn != g`, `tn != fn-blk`), never to the guard block `g` itself or any block before it.
// local
func xaBeWasmSeedGuards(blks any, bi any, nb any, entry any, reach any, inCnt any, sg any) any {
	if (bi >= nb) {
		return sg
	} else {
		b := xaAirVBlkAt(blks, bi)
		bn := xaAirBlkName(b)
		if (alGet(reach, bn) == nil) {
			return xaBeWasmSeedGuards(blks, alWrap((bi + 1)), nb, entry, reach, inCnt, sg)
		} else {
			tm := xaAirBlkTerm(b)
			top := func() any { if (tm == nil) { return "" }; return alStr(xaAirTermOp(tm)) }()
			targs := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
			sg1 := func() any {
				if (alEqual(top, "br") &&
					(xaListLen(targs) >= 3) &&
					alEq(xaAirVOpTag(alHead(targs)), alSym("var")) &&
					alEq(alHead(nth(1, targs)), alSym("blk-ref")) &&
					alEq(alHead(nth(2, targs)), alSym("blk-ref"))) {
					tn := nth(1, nth(1, targs))
					fn := nth(1, nth(2, targs))
					ic := func() any {
						v := alGet(inCnt, tn)
						if (v == nil) {
							return 0
						} else {
							return v
						}
					}()
					if ((!(alEqual(tn, entry))) && (!(alEqual(tn, bn))) && (!(alEqual(tn, fn))) && (ic == 1)) {
						gv := xaBeWasmBlkTag2Var(
							xaAirBlkInsts(b),
							0,
							xaAirVNinsts(xaAirBlkInsts(b)),
							xaAirVOpArg1(alHead(targs)),
							map[any]any{},
							map[any]any{},
							map[any]any{},
						)
						if (gv == nil) {
							return sg
						} else {
							return alPut(sg, tn, gv)
						}
					} else {
						return sg
					}
				} else {
					return sg
				}
			}()
			return xaBeWasmSeedGuards(blks, alWrap((bi + 1)), nb, entry, reach, inCnt, sg1)
		}
	}
}

// Intersect key sets of map `m1` (keys `ks`) and map `m2` into `acc`.
// local
func xaBeWasmMapInter(ks any, m2 any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		return xaBeWasmMapInter(
			alTail(ks),
			m2,
			func() any { if (alGet(m2, k) == nil) { return acc }; return alPut(acc, k, true) }(),
		)
	}
}

// Intersect predecessor guard maps across `preds` in `eff` (missing entry = `'top`).
// local
func xaBeWasmPredInter(preds any, eff any, acc any) any {
	if (preds == nil) {
		return acc
	} else {
		pv := alGet(eff, alHead(preds))
		if (pv == nil) {
			return xaBeWasmPredInter(alTail(preds), eff, acc)
		} else if alEq(acc, alSym("top")) {
			return xaBeWasmPredInter(alTail(preds), eff, pv)
		} else {
			return xaBeWasmPredInter(alTail(preds), eff, xaBeWasmMapInter(mapKeys(acc), pv, map[any]any{}))
		}
	}
}

// One forward must-analysis pass computing per-block guard-proven string vars `eff` (intersection of preds union seed).
// local
func xaBeWasmEffPass(blks any, bi any, nb any, entry any, reach any, rpreds any, sg any, eff any, changed any) any {
	if (bi >= nb) {
		return alCons(eff, changed)
	} else {
		bn := xaAirBlkName(xaAirVBlkAt(blks, bi))
		if (alEqual(bn, entry) || (alGet(reach, bn) == nil)) {
			return xaBeWasmEffPass(blks, alWrap((bi + 1)), nb, entry, reach, rpreds, sg, eff, changed)
		} else {
			inter := xaBeWasmPredInter(alGet(rpreds, bn), eff, alSym("top"))
			if alEq(inter, alSym("top")) {
				return xaBeWasmEffPass(blks, alWrap((bi + 1)), nb, entry, reach, rpreds, sg, eff, changed)
			} else {
				gv := alGet(sg, bn)
				nxt := func() any { if (gv == nil) { return inter }; return alPut(inter, gv, true) }()
				old := alGet(eff, bn)
				diff := ((old == nil) || (!(alTruthy(xaBeWasmMapEqP(old, nxt)))))
				return xaBeWasmEffPass(
					blks,
					alWrap((bi + 1)),
					nb,
					entry,
					reach,
					rpreds,
					sg,
					func() any { if alTruthy(diff) { return alPut(eff, bn, nxt) }; return eff }(),
					alOr(changed, func() any { return diff }),
				)
			}
		}
	}
}

// Iterate forward must-analysis to fixed point, returning `eff` mapping each reachable block to its guarded string vars.
// local
func xaBeWasmEffLoop(blks any, nb any, entry any, reach any, rpreds any, sg any, eff any) any {
	pr := xaBeWasmEffPass(blks, 0, nb, entry, reach, rpreds, sg, eff, nil)
	if alTruthy(alTail(pr)) {
		return xaBeWasmEffLoop(blks, nb, entry, reach, rpreds, sg, alHead(pr))
	} else {
		return alHead(pr)
	}
}

// Compute flow-sensitive per-block guarded string-var maps `eff` (empty map when no tag-2 guards exist).
// local
func xaBeWasmComputeEff(blks any, nb any, entry any, reach any, rpreds any, sg any) any {
	if (alLen(sg) == 0) {
		return map[any]any{}
	} else {
		return xaBeWasmEffLoop(blks, nb, entry, reach, rpreds, sg, alPut(map[any]any{}, entry, map[any]any{}))
	}
}

// Look up guard-proven string map for block `bn` (nil when absent or unreachable).
// local
func xaBeWasmBlkGm(bn any, eff any) any {
	v := alGet(eff, bn)
	if mapp(v) {
		return v
	} else {
		return nil
	}
}

// True when SSA var `v` is proven a string either unconditionally (`sm`) or on entry to the current block (`gm`).
// local
func xaBeWasmIsStrVarP(v any, sm any, gm any) any {
	return ((!(alGet(sm, v) == nil)) || ((!(gm == nil)) && (!(alGet(gm, v) == nil))))
}

// True when every reachable incoming `(pred . args)` edge in `iedges` passes a string-proven var at index `k`.
// local
func xaBeWasmAllIncStrP(iedges any, k any, sm any, eff any) any {
	if (iedges == nil) {
		return true
	} else if alTruthy(func() any {
		ie := alHead(iedges)
		op := nth(k, alTail(ie))
		return alAnd(
			pairp(op),
			func() any {
				return alAnd(
					alEq(xaAirVOpTag(op), alSym("var")),
					func() any {
						return xaBeWasmIsStrVarP(xaAirVOpArg1(op), sm, xaBeWasmBlkGm(alHead(ie), eff))
					},
				)
			},
		)
	}()) {
		return xaBeWasmAllIncStrP(alTail(iedges), k, sm, eff)
	} else {
		return nil
	}
}

// Check block parameters `ps` from index `k` against reachable incoming `iedges` and add all-string params to `sm`.
// local
func xaBeWasmBparamLoop(ps any, k any, iedges any, sm any, eff any) any {
	if (ps == nil) {
		return sm
	} else {
		pn := xaAirVParamName(alHead(ps))
		return xaBeWasmBparamLoop(
			alTail(ps),
			alWrap((k + 1)),
			iedges,
			func() any { if ((alGet(sm, pn) == nil) && alTruthy(xaBeWasmAllIncStrP(iedges, k, sm, eff))) { return alPut(sm, pn, true) }; return sm }(),
			eff,
		)
	}
}

// One pass marking block parameters of reachable non-entry, non-handler blocks whose every incoming edge carries a proven string.
// local
func xaBeWasmBparamPass(blks any, bi any, nb any, reach any, inCnt any, rincs any, eff any, sm any) any {
	if (bi >= nb) {
		return sm
	} else {
		b := xaAirVBlkAt(blks, bi)
		bn := xaAirBlkName(b)
		ps := xaAirBlkParams(b)
		ic := alGet(inCnt, bn)
		iedges := func() any {
			if ((bi == 0) ||
				(ps == nil) ||
				(alGet(reach, bn) == nil) ||
				(ic == nil) ||
				alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(b), "handler"))) {
				return nil
			} else {
				es := alGet(rincs, bn)
				if ((!(es == nil)) && (xaListLen(es) == ic)) {
					return es
				} else {
					return nil
				}
			}
		}()
		return xaBeWasmBparamPass(
			blks,
			alWrap((bi + 1)),
			nb,
			reach,
			inCnt,
			rincs,
			eff,
			func() any { if (iedges == nil) { return sm }; return xaBeWasmBparamLoop(ps, 0, iedges, sm, eff) }(),
		)
	}
}

// Propagate string-proven block parameters across reachable blocks to fixed point.
// local
func xaBeWasmBparamStrs(blks any, nb any, reach any, inCnt any, rincs any, eff any, sm any) any {
	sm1 := xaBeWasmBparamPass(blks, 0, nb, reach, inCnt, rincs, eff, sm)
	if (alLen(sm1) > alLen(sm)) {
		return xaBeWasmBparamStrs(blks, nb, reach, inCnt, rincs, eff, sm1)
	} else {
		return sm1
	}
}

// True when every operand in `ops` is a var proven string in `(sm, gm)`.
// local
func xaBeWasmAllStrOpsP(ops any, sm any, gm any) any {
	if (ops == nil) {
		return true
	} else if (alEq(xaAirVOpTag(alHead(ops)), alSym("var")) &&
		alTruthy(xaBeWasmIsStrVarP(xaAirVOpArg1(alHead(ops)), sm, gm))) {
		return xaBeWasmAllStrOpsP(alTail(ops), sm, gm)
	} else {
		return nil
	}
}

// Emit prefix `rt_wasm_print_str_sp` calls for `ops[0..len-2]` onto reversed `acc`, returning `(cons last-op acc)`.
// local
func xaBeWasmEmitPrintSpPfx(fd any, ops any, src any, attrs any, acc any) any {
	if (alTail(ops) == nil) {
		return alCons(alHead(ops), acc)
	} else {
		return xaBeWasmEmitPrintSpPfx(
			fd,
			alTail(ops),
			src,
			attrs,
			alCons(xaAirMkInst(
				nil,
				"call.rt",
				[]any{[]any{alSym("imm-sym"), "rt_wasm_print_str_sp"}, []any{alSym("imm-i"), fd}, alHead(ops)},
				nil,
				src,
				attrs,
			), acc),
		)
	}
}

// Detect a tag-0 fixnum guard `((l.and (l.val.bits x) 7) == 0)` or `(!= 0)` in block `insts` for `cond-nm`.
// Returns `(cons var eq-p)` (`eq-p` true when `cond-nm` true implies fixnum, false when `cond-nm` false implies fixnum).
// local
func xaBeWasmBlkTag0Var(insts any, i any, n any, condNm any, bm any, am any, em any) any {
	if (i >= n) {
		return alGet(em, condNm)
	} else {
		ins := xaAirVInstAt(insts, i)
		ds := xaAirInstDsts(ins)
		dn := func() any { if (pairp(ds) && (alTail(ds) == nil)) { return xaAirVDstName(alHead(ds)) }; return nil }()
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		bm1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.val.bits") &&
				pairp(args) &&
				alEq(xaAirVOpTag(alHead(args)), alSym("var"))) {
				return alPut(bm, dn, xaAirVOpArg1(alHead(args)))
			} else {
				return bm
			}
		}()
		am1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.and") &&
				pairp(alTail(args)) &&
				alEq(xaAirVOpTag(alHead(args)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(1, args)), 7) &&
				alTruthy(alGet(bm1, xaAirVOpArg1(alHead(args))))) {
				return alPut(am, dn, alGet(bm1, xaAirVOpArg1(alHead(args))))
			} else {
				return am
			}
		}()
		em1 := func() any {
			if (alTruthy(dn) &&
				(alEqual(op, "l.eq") || alEqual(op, "l.ne")) &&
				pairp(alTail(args)) &&
				alEq(xaAirVOpTag(alHead(args)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(1, args)), 0) &&
				alTruthy(alGet(am1, xaAirVOpArg1(alHead(args))))) {
				return alPut(em, dn, alCons(alGet(am1, xaAirVOpArg1(alHead(args))), alEqual(op, "l.eq")))
			} else {
				return em
			}
		}()
		return xaBeWasmBlkTag0Var(insts, alWrap((i + 1)), n, condNm, bm1, am1, em1)
	}
}

// Attach tag-0 fixnum guard vars strictly to single-predecessor guarded targets (`in-cnt[t] == 1`).
// local
func xaBeWasmSeedFixGuards(blks any, bi any, nb any, entry any, reach any, inCnt any, fg any) any {
	if (bi >= nb) {
		return fg
	} else {
		b := xaAirVBlkAt(blks, bi)
		bn := xaAirBlkName(b)
		if (alGet(reach, bn) == nil) {
			return xaBeWasmSeedFixGuards(blks, alWrap((bi + 1)), nb, entry, reach, inCnt, fg)
		} else {
			tm := xaAirBlkTerm(b)
			top := func() any { if (tm == nil) { return "" }; return alStr(xaAirTermOp(tm)) }()
			targs := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
			fg1 := func() any {
				if (alEqual(top, "br") &&
					(xaListLen(targs) >= 3) &&
					alEq(xaAirVOpTag(alHead(targs)), alSym("var")) &&
					alEq(alHead(nth(1, targs)), alSym("blk-ref")) &&
					alEq(alHead(nth(2, targs)), alSym("blk-ref"))) {
					gv := xaBeWasmBlkTag0Var(
						xaAirBlkInsts(b),
						0,
						xaAirVNinsts(xaAirBlkInsts(b)),
						xaAirVOpArg1(alHead(targs)),
						map[any]any{},
						map[any]any{},
						map[any]any{},
					)
					if (gv == nil) {
						return fg
					} else {
						tgt := nth(1, func() any { if alTruthy(alTail(gv)) { return nth(1, targs) }; return nth(2, targs) }())
						oth := nth(1, func() any { if alTruthy(alTail(gv)) { return nth(2, targs) }; return nth(1, targs) }())
						ic := func() any {
							v := alGet(inCnt, tgt)
							if (v == nil) {
								return 0
							} else {
								return v
							}
						}()
						if ((!(alEqual(tgt, entry))) && (!(alEqual(tgt, bn))) && (!(alEqual(tgt, oth))) && (ic == 1)) {
							return alPut(fg, tgt, alHead(gv))
						} else {
							return fg
						}
					}
				} else {
					return fg
				}
			}()
			return xaBeWasmSeedFixGuards(blks, alWrap((bi + 1)), nb, entry, reach, inCnt, fg1)
		}
	}
}

// Rewrite string-proven `rt_b_print`/`rt_b_print_err` and string/fixnum `rt_b_str` calls in block instructions `i..n-1`.
// local
func xaBeWasmSpecInsts(insts any, i any, n any, sm any, gm any, fm any, fgm any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		nm := func() any { if alEqual(op, "call.rt") { return xaAirVCalleeName(args) }; return nil }()
		cargs := func() any { if (nm == nil) { return nil }; return alTail(args) }()
		src := xaAirInstSrc(ins)
		at := xaAirInstAttrs(ins)
		if (alEqual(nm, "rt_b_str") &&
			(xaListLen(cargs) == 1) &&
			alTruthy(xaBeWasmAllStrOpsP(cargs, sm, gm))) {
			return xaBeWasmSpecInsts(
				insts,
				alWrap((i + 1)),
				n,
				sm,
				gm,
				fm,
				fgm,
				alCons(xaAirMkInst(xaAirInstDsts(ins), "h.refine", cargs, xaAirInstFacts(ins), src, at), acc),
			)
		} else if (alEqual(nm, "rt_b_str") &&
			(xaListLen(cargs) == 1) &&
			alEq(xaAirVOpTag(alHead(cargs)), alSym("var")) &&
			(alTruthy(alGet(fm, xaAirVOpArg1(alHead(cargs)))) ||
				((!(fgm == nil)) && alTruthy(alGet(fgm, xaAirVOpArg1(alHead(cargs))))))) {
			return xaBeWasmSpecInsts(
				insts,
				alWrap((i + 1)),
				n,
				sm,
				gm,
				fm,
				fgm,
				alCons(xaAirMkInst(
					xaAirInstDsts(ins),
					"call.rt",
					alCons([]any{alSym("imm-sym"), "rt_b_number_to_string"}, cargs),
					xaAirInstFacts(ins),
					src,
					at,
				), acc),
			)
		} else if ((alEqual(nm, "rt_b_print") || alEqual(nm, "rt_b_print_err")) &&
			alTruthy(xaBeWasmAllStrOpsP(cargs, sm, gm))) {
			fd := func() any { if alEqual(nm, "rt_b_print") { return 1 }; return 2 }()
			if (cargs == nil) {
				return xaBeWasmSpecInsts(
					insts,
					alWrap((i + 1)),
					n,
					sm,
					gm,
					fm,
					fgm,
					alCons(xaAirMkInst(
						xaAirInstDsts(ins),
						"call.rt",
						[]any{[]any{alSym("imm-sym"), "rt_wasm_print_nl_fd"}, []any{alSym("imm-i"), fd}},
						xaAirInstFacts(ins),
						src,
						at,
					), acc),
				)
			} else {
				pr := xaBeWasmEmitPrintSpPfx(fd, cargs, src, at, acc)
				return xaBeWasmSpecInsts(
					insts,
					alWrap((i + 1)),
					n,
					sm,
					gm,
					fm,
					fgm,
					alCons(xaAirMkInst(
						xaAirInstDsts(ins),
						"call.rt",
						[]any{[]any{alSym("imm-sym"), "rt_wasm_print_str_fd"}, []any{alSym("imm-i"), fd}, alHead(pr)},
						xaAirInstFacts(ins),
						src,
						at,
					), alTail(pr)),
				)
			}
		} else {
			return xaBeWasmSpecInsts(insts, alWrap((i + 1)), n, sm, gm, fm, fgm, alCons(ins, acc))
		}
	}
}

// Rewrite all blocks of one function for flow-sensitive string-print and string/fixnum-`str` specialization.
// local
func xaBeWasmSpecBlks(blks any, bi any, nb any, reach any, eff any, feff any, sm any, fm any, acc any) any {
	if (bi >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		b := xaAirVBlkAt(blks, bi)
		bn := xaAirBlkName(b)
		gm := func() any { if (alGet(reach, bn) == nil) { return nil }; return xaBeWasmBlkGm(bn, eff) }()
		fgm := func() any { if (alGet(reach, bn) == nil) { return nil }; return xaBeWasmBlkGm(bn, feff) }()
		insts := xaAirBlkInsts(b)
		irev := xaBeWasmSpecInsts(insts, 0, xaAirVNinsts(insts), sm, gm, fm, fgm, nil)
		tm := xaAirBlkTerm(b)
		top := func() any { if (tm == nil) { return "" }; return alStr(xaAirTermOp(tm)) }()
		targs := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
		tnm := func() any { if alEqual(top, "tailcall.rt") { return xaAirVCalleeName(targs) }; return nil }()
		tcargs := func() any { if (tnm == nil) { return nil }; return alTail(targs) }()
		tat := func() any { if (tm == nil) { return nil }; return xaAirTermAttrs(tm) }()
		tsrc := func() any { if (tm == nil) { return nil }; return xaAirTermSrc(tm) }()
		pair := func() any {
			if (alEqual(top, "trap") &&
				(xaListLen(targs) == 2) &&
				alEqual(alStr(xaAirVOpArg1(alHead(targs))), "user") &&
				alTruthy(xaBeWasmAllStrOpsP(alTail(targs), sm, gm))) {
				return alCons(irev, xaAirMkTerm("trap", []any{[]any{alSym("imm-sym"), "user_str"}, nth(1, targs)}, tsrc, tat))
			} else if (alEqual(tnm, "rt_b_str") &&
				(xaListLen(tcargs) == 1) &&
				alEq(xaAirVOpTag(alHead(tcargs)), alSym("var")) &&
				(alTruthy(alGet(fm, xaAirVOpArg1(alHead(tcargs)))) ||
					((!(fgm == nil)) && alTruthy(alGet(fgm, xaAirVOpArg1(alHead(tcargs))))))) {
				return alCons(irev, xaAirMkTerm(
					"tailcall.rt",
					alCons([]any{alSym("imm-sym"), "rt_b_number_to_string"}, tcargs),
					tsrc,
					tat,
				))
			} else if ((alEqual(tnm, "rt_b_print") || alEqual(tnm, "rt_b_print_err")) &&
				alTruthy(xaBeWasmAllStrOpsP(tcargs, sm, gm))) {
				fd := func() any { if alEqual(tnm, "rt_b_print") { return 1 }; return 2 }()
				if (tcargs == nil) {
					return alCons(irev, xaAirMkTerm(
						"tailcall.rt",
						[]any{[]any{alSym("imm-sym"), "rt_wasm_print_nl_fd"}, []any{alSym("imm-i"), fd}},
						tsrc,
						tat,
					))
				} else {
					pr := xaBeWasmEmitPrintSpPfx(fd, tcargs, tsrc, nil, irev)
					return alCons(alTail(pr), xaAirMkTerm(
						"tailcall.rt",
						[]any{[]any{alSym("imm-sym"), "rt_wasm_print_str_fd"}, []any{alSym("imm-i"), fd}, alHead(pr)},
						tsrc,
						tat,
					))
				}
			} else {
				return alCons(irev, tm)
			}
		}()
		return xaBeWasmSpecBlks(
			blks,
			alWrap((bi + 1)),
			nb,
			reach,
			eff,
			feff,
			sm,
			fm,
			alCons(xaAirMkBlk(
				xaAirBlkId(b),
				bn,
				xaAirBlkParams(b),
				xaAirListToVec(reverse(alHead(pair))),
				alTail(pair),
				xaAirBlkAttrs(b),
			), acc),
		)
	}
}

// Seed `sm` and `fm` from proven closed-world parameter facts (`(kind string)` and `"fix"`) on `ps`.
// local
func xaBeWasmSfSeedParams(ps any, sm any, fm any) any {
	if (ps == nil) {
		return alCons(sm, fm)
	} else {
		p := alHead(ps)
		pn := xaAirVParamName(p)
		fs := xaAirVParamFacts(p)
		kf := xaAirVGetFact(fs, "kind")
		isS := (pairp(kf) && alEqual(alStr(alTail(kf)), "string"))
		isF := xaAirVHasFactP(fs, "fix")
		return xaBeWasmSfSeedParams(
			alTail(ps),
			func() any { if alTruthy(isS) { return alPut(sm, pn, true) }; return sm }(),
			func() any { if alTruthy(isF) { return alPut(fm, pn, true) }; return fm }(),
		)
	}
}

// Apply flow-sensitive string-print and string/fixnum-`str` specialization across function list `fns`.
// local
func xaBeWasmSpecPrintFns(fns any, dm any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		fn := alHead(fns)
		blks := xaAirFnBlocks(fn)
		nb := xaAirVNblks(blks)
		return xaBeWasmSpecPrintFns(
			alTail(fns),
			dm,
			alCons(func() any {
				if ((nb <= 0) || (!(alTruthy(xaBeWasmFnHasPsP(blks, 0, nb))))) {
					return fn
				} else {
					entry := xaAirBlkName(xaAirVBlkAt(blks, 0))
					p0 := xaBeWasmSfSeedParams(xaAirFnParams(fn), map[any]any{}, map[any]any{})
					p1 := xaBeWasmSfSeedParams(xaAirBlkParams(xaAirVBlkAt(blks, 0)), alHead(p0), alTail(p0))
					st := xaBeWasmSfBlks(blks, 0, nb, dm, alHead(p1), alTail(p1), map[any]any{}, map[any]any{})
					reach := xaBeWasmCfgReach([]any{entry}, map[any]any{}, nth(3, st))
					rcfg := xaBeWasmBuildReachCfg(
						blks,
						0,
						nb,
						reach,
						nth(3, st),
						map[any]any{},
						map[any]any{},
						map[any]any{},
					)
					sg := xaBeWasmSeedGuards(blks, 0, nb, entry, reach, nth(0, rcfg), map[any]any{})
					eff := xaBeWasmComputeEff(blks, nb, entry, reach, nth(1, rcfg), sg)
					fg := xaBeWasmSeedFixGuards(blks, 0, nb, entry, reach, nth(0, rcfg), map[any]any{})
					feff := xaBeWasmComputeEff(blks, nb, entry, reach, nth(1, rcfg), fg)
					sm := xaBeWasmBparamStrs(blks, nb, reach, nth(0, rcfg), nth(2, rcfg), eff, nth(0, st))
					return xaAirMkFn(
						xaAirFnName(fn),
						xaAirFnParams(fn),
						xaAirFnRets(fn),
						xaAirFnEffects(fn),
						xaAirFnCaps(fn),
						xaBeWasmSpecBlks(blks, 0, nb, reach, eff, feff, sm, nth(1, st), nil),
						xaAirFnValtbl(fn),
						xaAirFnValord(fn),
						xaAirFnBlkidx(fn),
						xaAirFnAttrs(fn),
					)
				}
			}(), acc),
		)
	}
}

// Specialize statically-proven all-string `rt_b_print`/`rt_b_print_err` and fixnum `rt_b_str` calls in user `lmod`.
func xaBeWasmSpecPrintMod(lmod any, dm any) any {
	return xaAirMkMod(
		xaAirModName(lmod),
		xaAirModData(lmod),
		xaBeWasmSpecPrintFns(xaAirModFuncs(lmod), dm, nil),
		xaAirModAttrs(lmod),
	)
}

// True when `fn` mentions any `rt_b_f64` direct call or tail call.
// local
func xaBeWasmFnHasF64P(blks any, bi any, nb any) any {
	if (bi >= nb) {
		return nil
	} else {
		b := xaAirVBlkAt(blks, bi)
		tm := xaAirBlkTerm(b)
		tn := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "tailcall.rt")) { return xaAirVCalleeName(xaAirTermArgs(tm)) }; return nil }()
		if (alEqual(tn, "rt_b_f64") ||
			alTruthy(xaBeWasmInstsHasF64P(xaAirBlkInsts(b), 0, xaAirVNinsts(xaAirBlkInsts(b))))) {
			return true
		} else {
			return xaBeWasmFnHasF64P(blks, alWrap((bi + 1)), nb)
		}
	}
}

// Helper for `xa-be-wasm-fn-has-f64-p` over block instructions `i..n-1`.
// local
func xaBeWasmInstsHasF64P(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		ins := xaAirVInstAt(insts, i)
		cn := func() any { if alEqual(alStr(xaAirInstOp(ins)), "call.rt") { return xaAirVCalleeName(xaAirInstArgs(ins)) }; return nil }()
		if alEqual(cn, "rt_b_f64") {
			return true
		} else {
			return xaBeWasmInstsHasF64P(insts, alWrap((i + 1)), n)
		}
	}
}

// True when a normalized or raw type descriptor denotes a non-string numeric type (`i64`/`int`/`f64`/`num`).
// local
func xaBeWasmNumTyP(t0 any) any {
	if alEqual(t0, 1) {
		return true
	} else if stringp(t0) {
		return xaStrIn(stringDowncase(t0), "i64", "int", "integer", "f64", "float", "num", "fix", "fixnum")
	} else if (symbolp(t0) && (!(t0 == nil))) {
		return xaStrIn(
			stringDowncase(alStr(t0)),
			"i64",
			"int",
			"integer",
			"f64",
			"float",
			"num",
			"fix",
			"fixnum",
		)
	} else {
		return nil
	}
}

// Collect AIR parameter names declared as `(vec T)` with numeric `T` under `--strict-types`.
// local
func xaBeWasmNumVecParamsLoop(aps any, rts any, acc any) any {
	if ((aps == nil) || (rts == nil)) {
		return acc
	} else {
		ap := xaAirVParamName(alHead(aps))
		rt := alHead(rts)
		isNv := alAnd(
			pairp(rt),
			func() any {
				return alAnd(
					pairp(alTail(rt)),
					func() any {
						return alAnd(
							(alTail(alTail(rt)) == nil),
							func() any {
								return alAnd(
									symbolp(alHead(rt)),
									func() any {
										return alAnd(
											alEqual(stringDowncase(alStr(alHead(rt))), "vec"),
											func() any {
												return xaBeWasmNumTyP(nth(1, rt))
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
		return xaBeWasmNumVecParamsLoop(
			alTail(aps),
			alTail(rts),
			func() any { if alTruthy(isNv) { return alPut(acc, ap, true) }; return acc }(),
		)
	}
}

// Return map of parameter names in `fn` statically declared `(vec <num>)` under `--strict-types`.
// local
func xaBeWasmNumVecParams(fn any, cmod any) any {
	tt := func() any { if (cmod == nil) { return nil }; return xaCmodTyptbl(cmod) }()
	st0 := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	grec := func() any { if ((!(st0 == nil)) && alTruthy(xaCmodStrictTypesP(cmod))) { return xaSbGetVal(alCat(" ?gfn:", stringDowncase(xaAirFnName(fn))), st0) }; return nil }()
	if (pairp(grec) && pairp(alHead(grec))) {
		return xaBeWasmNumVecParamsLoop(xaAirFnParams(fn), alHead(grec), map[any]any{})
	} else {
		return map[any]any{}
	}
}

// Look up ADT variant field-type list for tagged fixnum `tag-w` (`tagk = tag-w >> 3`) in `st0`, else nil.
// local
func xaBeWasmAdtFtypes(tagW any, st0 any) any {
	if ((st0 == nil) || (!((tagW & 7) == 0))) {
		return nil
	} else {
		tagk := alShr(tagW, 3)
		dstr := xaSbGetVal(alCat("datatag:", alStr(tagk)), st0)
		if (dstr == nil) {
			return nil
		} else {
			dhit := xaSbGetVal(alCat("data:", alSub(dstr, 7, alLen(dstr))), st0)
			if (dhit == nil) {
				return nil
			} else {
				idx := alWrap((tagk - alHead(dhit)))
				vmeta := nth(1, dhit)
				if ((idx >= 0) && (idx < xaListLen(vmeta))) {
					return nth(3, nth(idx, vmeta))
				} else {
					return nil
				}
			}
		}
	}
}

// Collect `(val -> src-vec)` map for `l.load (imm-type "val") src 11` (plain-vec slot 0) and `l.load (imm-type "val") src 3`
// (record slot 0; excludes `(len v)` which is `l.load (imm-type "i64") src 3`), plus `(val -> imm-i)` map.
// local
func xaBeWasmCollectTagLoadsInsts(insts any, i any, n any, lm any, km any) any {
	if (i >= n) {
		return alCons(lm, km)
	} else {
		ins := xaAirVInstAt(insts, i)
		ds := xaAirInstDsts(ins)
		if ((ds == nil) || pairp(alTail(ds))) {
			return xaBeWasmCollectTagLoadsInsts(insts, alWrap((i + 1)), n, lm, km)
		} else {
			dn := xaAirVDstName(alHead(ds))
			op := alStr(xaAirInstOp(ins))
			args := xaAirInstArgs(ins)
			lm1 := func() any {
				if (alEqual(op, "l.load") &&
					(xaListLen(args) >= 3) &&
					alEq(xaAirVOpTag(nth(0, args)), alSym("imm-type")) &&
					alEqual(xaAirVOpArg1(nth(0, args)), "val") &&
					alEq(xaAirVOpTag(nth(1, args)), alSym("var")) &&
					alEq(xaAirVOpTag(nth(2, args)), alSym("imm-i")) &&
					alTruthy(func() any {
						off := xaAirVOpArg1(nth(2, args))
						return (alEqual(off, 11) || alEqual(off, 3))
					}())) {
					return alPut(lm, dn, xaAirVOpArg1(nth(1, args)))
				} else {
					return lm
				}
			}()
			km1 := func() any {
				if (alEqual(op, "h.const") &&
					pairp(args) &&
					alEq(xaAirVOpTag(alHead(args)), alSym("imm-i")) &&
					numberp(xaAirVOpArg1(alHead(args))) &&
					(!f64p(xaAirVOpArg1(alHead(args))))) {
					return alPut(km, dn, xaAirVOpArg1(alHead(args)))
				} else {
					return km
				}
			}()
			return xaBeWasmCollectTagLoadsInsts(insts, alWrap((i + 1)), n, lm1, km1)
		}
	}
}

// Collect slot-0 load map `lm` and integer constant map `km` across all reachable blocks.
// local
func xaBeWasmCollectTagLoadsBlks(blks any, bi any, nb any, reach any, lm any, km any) any {
	if (bi >= nb) {
		return alCons(lm, km)
	} else {
		b := xaAirVBlkAt(blks, bi)
		pr := func() any { if (alGet(reach, xaAirBlkName(b)) == nil) { return alCons(lm, km) }; return xaBeWasmCollectTagLoadsInsts(xaAirBlkInsts(b), 0, xaAirVNinsts(xaAirBlkInsts(b)), lm, km) }()
		return xaBeWasmCollectTagLoadsBlks(blks, alWrap((bi + 1)), nb, reach, alHead(pr), alTail(pr))
	}
}

// Return common source var `src` if every incoming edge in `iedges` passes a slot-0 load of `src` at index `k`, else nil.
// local
func xaBeWasmCommonTagSrc(iedges any, k any, lm any, acc any) any {
	if (iedges == nil) {
		return acc
	} else {
		op := nth(k, alTail(alHead(iedges)))
		src := func() any { if (pairp(op) && alEq(xaAirVOpTag(op), alSym("var"))) { return alGet(lm, xaAirVOpArg1(op)) }; return nil }()
		if (src == nil) {
			return nil
		} else if (acc == nil) {
			return xaBeWasmCommonTagSrc(alTail(iedges), k, lm, src)
		} else if alEqual(acc, src) {
			return xaBeWasmCommonTagSrc(alTail(iedges), k, lm, acc)
		} else {
			return nil
		}
	}
}

// Extend slot-0 load map `lm` with block parameters of non-handler blocks whose every incoming edge carries a slot-0 load of the same var.
// local
func xaBeWasmBparamTagLoads(blks any, bi any, nb any, reach any, inCnt any, rincs any, lm any) any {
	if (bi >= nb) {
		return lm
	} else {
		b := xaAirVBlkAt(blks, bi)
		bn := xaAirBlkName(b)
		ps := xaAirBlkParams(b)
		ic := alGet(inCnt, bn)
		iedges := func() any {
			if ((bi == 0) ||
				(ps == nil) ||
				(alGet(reach, bn) == nil) ||
				(ic == nil) ||
				alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(b), "handler"))) {
				return nil
			} else {
				es := alGet(rincs, bn)
				if ((!(es == nil)) && (xaListLen(es) == ic)) {
					return es
				} else {
					return nil
				}
			}
		}()
		lm1 := func() any {
			if ((!(iedges == nil)) && (alTail(ps) == nil)) {
				src := xaBeWasmCommonTagSrc(iedges, 0, lm, nil)
				if (src == nil) {
					return lm
				} else {
					return alPut(lm, xaAirVParamName(alHead(ps)), src)
				}
			} else {
				return lm
			}
		}()
		return xaBeWasmBparamTagLoads(blks, alWrap((bi + 1)), nb, reach, inCnt, rincs, lm1)
	}
}

// Scan block instructions for tag-0 fixnum guard (`(l.eq (l.and (l.val.bits v) 7) 0)`) or ADT variant tag check
// (`(l.eq (l.val.bits tag_v) tag-w)` where `tag_v` is a slot-0 load of `sv` in `lm`), returning `(cons 'fix v)` or
// `(cons 'adt (cons sv ftypes))` or nil.
// local
func xaBeWasmBlkNumGuard(insts any, i any, n any, condNm any, st0 any, lm any, bm any, am any, em any) any {
	if (i >= n) {
		return alGet(em, condNm)
	} else {
		ins := xaAirVInstAt(insts, i)
		ds := xaAirInstDsts(ins)
		dn := func() any { if (pairp(ds) && (alTail(ds) == nil)) { return xaAirVDstName(alHead(ds)) }; return nil }()
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		bm1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.val.bits") &&
				pairp(args) &&
				alEq(xaAirVOpTag(alHead(args)), alSym("var"))) {
				return alPut(bm, dn, xaAirVOpArg1(alHead(args)))
			} else {
				return bm
			}
		}()
		am1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.and") &&
				pairp(alTail(args)) &&
				alEq(xaAirVOpTag(alHead(args)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(1, args)), 7) &&
				alTruthy(alGet(bm1, xaAirVOpArg1(alHead(args))))) {
				return alPut(am, dn, alGet(bm1, xaAirVOpArg1(alHead(args))))
			} else {
				return am
			}
		}()
		em1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.eq") &&
				pairp(alTail(args)) &&
				alEq(xaAirVOpTag(alHead(args)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(1, args)), 0) &&
				alTruthy(alGet(am1, xaAirVOpArg1(alHead(args))))) {
				return alPut(em, dn, alCons(alSym("fix"), alGet(am1, xaAirVOpArg1(alHead(args)))))
			} else if (alTruthy(dn) &&
				(!(st0 == nil)) &&
				alEqual(op, "l.eq") &&
				pairp(alTail(args)) &&
				alEq(xaAirVOpTag(alHead(args)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i")) &&
				alTruthy(func() any {
					bv := alGet(bm1, xaAirVOpArg1(alHead(args)))
					return ((!(bv == nil)) && (!(alGet(lm, bv) == nil)))
				}())) {
				bv := alGet(bm1, xaAirVOpArg1(alHead(args)))
				sv := alGet(lm, bv)
				fts := xaBeWasmAdtFtypes(xaAirVOpArg1(nth(1, args)), st0)
				if (fts == nil) {
					return em
				} else {
					return alPut(em, dn, alCons(alSym("adt"), alCons(sv, fts)))
				}
			} else {
				return em
			}
		}()
		return xaBeWasmBlkNumGuard(insts, alWrap((i + 1)), n, condNm, st0, lm, bm1, am1, em1)
	}
}

// Scan block instructions for a `call.rt rt_b_fx_eq/lt/gt/le/ge` whose argument `v` is proven fixnum on normal return.
// local
func xaBeWasmBlkFxcallVar(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		cn := func() any { if alEqual(op, "call.rt") { return xaAirVCalleeName(args) }; return nil }()
		if ((!(cn == nil)) &&
			alTruthy(xaStrIn(cn, "rt_b_fx_eq", "rt_b_fx_lt", "rt_b_fx_gt", "rt_b_fx_le", "rt_b_fx_ge")) &&
			(xaListLen(args) >= 2) &&
			alEq(xaAirVOpTag(nth(1, args)), alSym("var"))) {
			return xaAirVOpArg1(nth(1, args))
		} else {
			return xaBeWasmBlkFxcallVar(insts, alWrap((i + 1)), n)
		}
	}
}

// Seed single-predecessor successor `sn` with fixnum var `fxv` if not entry/self and not already guarded.
// local
func xaBeWasmSeedSuccFx(fg any, sn any, entry any, bn any, inCnt any, fxv any) any {
	if ((fxv == nil) || alEqual(sn, entry) || alEqual(sn, bn) || (!(alGet(fg, sn) == nil))) {
		return fg
	} else {
		ic := func() any {
			v := alGet(inCnt, sn)
			if (v == nil) {
				return 0
			} else {
				return v
			}
		}()
		if (ic == 1) {
			return alPut(fg, sn, fxv)
		} else {
			return fg
		}
	}
}

// Seed single-predecessor true-branch targets with tag-0 fixnum guards (`fg`) and ADT variant guards (`ag`),
// plus single-predecessor successors of blocks calling trapping `rt_b_fx_*` comparisons (never the block entry itself).
// local
func xaBeWasmSeedNumGuards(blks any, bi any, nb any, entry any, reach any, inCnt any, st0 any, lm any, fg any, ag any) any {
	if (bi >= nb) {
		return alCons(fg, ag)
	} else {
		b := xaAirVBlkAt(blks, bi)
		bn := xaAirBlkName(b)
		if (alGet(reach, bn) == nil) {
			return xaBeWasmSeedNumGuards(blks, alWrap((bi + 1)), nb, entry, reach, inCnt, st0, lm, fg, ag)
		} else {
			insts := xaAirBlkInsts(b)
			ni := xaAirVNinsts(insts)
			fxv := xaBeWasmBlkFxcallVar(insts, 0, ni)
			tm := xaAirBlkTerm(b)
			top := func() any { if (tm == nil) { return "" }; return alStr(xaAirTermOp(tm)) }()
			targs := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
			res := func() any {
				if (alEqual(top, "br") &&
					(xaListLen(targs) >= 3) &&
					alEq(xaAirVOpTag(alHead(targs)), alSym("var")) &&
					alEq(alHead(nth(1, targs)), alSym("blk-ref")) &&
					alEq(alHead(nth(2, targs)), alSym("blk-ref"))) {
					tn := nth(1, nth(1, targs))
					fn := nth(1, nth(2, targs))
					ic := func() any {
						v := alGet(inCnt, tn)
						if (v == nil) {
							return 0
						} else {
							return v
						}
					}()
					pr0 := func() any {
						if ((!(alEqual(tn, entry))) && (!(alEqual(tn, bn))) && (!(alEqual(tn, fn))) && (ic == 1)) {
							g := xaBeWasmBlkNumGuard(
								insts,
								0,
								ni,
								xaAirVOpArg1(alHead(targs)),
								st0,
								lm,
								map[any]any{},
								map[any]any{},
								map[any]any{},
							)
							if (g == nil) {
								return alCons(fg, ag)
							} else if alEq(alHead(g), alSym("fix")) {
								return alCons(alPut(fg, tn, alTail(g)), ag)
							} else {
								return alCons(fg, alPut(ag, tn, alTail(g)))
							}
						} else {
							return alCons(fg, ag)
						}
					}()
					fg1 := xaBeWasmSeedSuccFx(alHead(pr0), tn, entry, bn, inCnt, fxv)
					fg2 := xaBeWasmSeedSuccFx(fg1, fn, entry, bn, inCnt, fxv)
					return alCons(fg2, alTail(pr0))
				} else if (alEqual(top, "jmp") && pairp(targs) && alEq(alHead(alHead(targs)), alSym("blk-ref"))) {
					return alCons(xaBeWasmSeedSuccFx(fg, nth(1, alHead(targs)), entry, bn, inCnt, fxv), ag)
				} else {
					return alCons(fg, ag)
				}
			}()
			return xaBeWasmSeedNumGuards(
				blks,
				alWrap((bi + 1)),
				nb,
				entry,
				reach,
				inCnt,
				st0,
				lm,
				alHead(res),
				alTail(res),
			)
		}
	}
}

// Collect numeric-proven SSA defs in block `bn` (given `nvp`, `km`, and dominating ADT variant guard map `agm`) into `nm`.
// local
func xaBeWasmNmInsts(insts any, i any, n any, nvp any, km any, agm any, nm any) any {
	if (i >= n) {
		return alCons(nm, nvp)
	} else {
		ins := xaAirVInstAt(insts, i)
		ds := xaAirInstDsts(ins)
		if ((ds == nil) || pairp(alTail(ds))) {
			return xaBeWasmNmInsts(insts, alWrap((i + 1)), n, nvp, km, agm, nm)
		} else {
			dn := xaAirVDstName(alHead(ds))
			op := alStr(xaAirInstOp(ins))
			args := xaAirInstArgs(ins)
			nvp1 := func() any {
				if (alEqual(op, "h.refine") &&
					pairp(args) &&
					alEq(xaAirVOpTag(alHead(args)), alSym("var")) &&
					(!(alGet(nvp, xaAirVOpArg1(alHead(args))) == nil))) {
					return alPut(nvp, dn, true)
				} else {
					return nvp
				}
			}()
			fk := xaAirH2lExtractFactKind(xaAirInstFacts(ins))
			isN := alOr(
				alEqual(fk, "fix"),
				func() any {
					return alOr(
						alEqual(fk, "bigint"),
						func() any {
							return alOr(
								alEqual(fk, "f64"),
								func() any {
									return alOr(
										alEqual(op, "l.fix.word"),
										func() any {
											return alOr(
												alAnd(
													alEqual(op, "l.load"),
													func() any {
														return alAnd(
															(xaListLen(args) >= 3),
															func() any {
																return alAnd(
																	alEq(xaAirVOpTag(nth(1, args)), alSym("var")),
																	func() any {
																		return alAnd(
																			alEq(xaAirVOpTag(nth(2, args)), alSym("imm-i")),
																			func() any {
																				return func() any {
																					srcv := xaAirVOpArg1(nth(1, args))
																					off := xaAirVOpArg1(nth(2, args))
																					return alOr(
																						((!(alGet(nvp1, srcv) == nil)) && (off >= 3)),
																						func() any {
																							return alAnd(
																								(!(agm == nil)),
																								func() any {
																									return alAnd(
																										(!(alGet(agm, srcv) == nil)),
																										func() any {
																											return alAnd(
																												(off >= 19),
																												func() any {
																													return alAnd(
																														((alWrap((off - 19)) & 7) == 0),
																														func() any {
																															return func() any {
																																fts := alGet(agm, srcv)
																																k := alShr(alWrap((off - 19)), 3)
																																return alAnd(
																																	(k >= 0),
																																	func() any {
																																		return alAnd((k < xaListLen(fts)), func() any { return xaBeWasmNumTyP(nth(k, fts)) })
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
																				}()
																			},
																		)
																	},
																)
															},
														)
													},
												),
												func() any {
													return alOr(
														(alEqual(op, "l.loadx") &&
															(xaListLen(args) >= 2) &&
															alEq(xaAirVOpTag(nth(1, args)), alSym("var")) &&
															(!(alGet(nvp1, xaAirVOpArg1(nth(1, args))) == nil))),
														func() any {
															return alAnd(
																alEqual(op, "call.rt"),
																func() any {
																	return alAnd(
																		(xaListLen(args) >= 3),
																		func() any {
																			return alAnd(
																				alEqual(xaAirVCalleeName(args), "rt_b_vec_ref"),
																				func() any {
																					return alAnd(
																						alEq(xaAirVOpTag(nth(1, args)), alSym("var")),
																						func() any {
																							return func() any {
																								srcv := xaAirVOpArg1(nth(1, args))
																								return alOr(
																									(!(alGet(nvp1, srcv) == nil)),
																									func() any {
																										return alAnd(
																											(!(agm == nil)),
																											func() any {
																												return alAnd(
																													(!(alGet(agm, srcv) == nil)),
																													func() any {
																														return alAnd(
																															alEq(xaAirVOpTag(nth(2, args)), alSym("var")),
																															func() any {
																																return func() any {
																																	iv := alGet(km, xaAirVOpArg1(nth(2, args)))
																																	return alAnd(
																																		numberp(iv),
																																		func() any {
																																			return alAnd(
																																				(iv >= 1),
																																				func() any {
																																					return func() any {
																																						fts := alGet(agm, srcv)
																																						k := alWrap((iv - 1))
																																						return alAnd((k < xaListLen(fts)), func() any { return xaBeWasmNumTyP(nth(k, fts)) })
																																					}()
																																				},
																																			)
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
										},
									)
								},
							)
						},
					)
				},
			)
			return xaBeWasmNmInsts(
				insts,
				alWrap((i + 1)),
				n,
				nvp1,
				km,
				agm,
				func() any { if alTruthy(isN) { return alPut(nm, dn, true) }; return nm }(),
			)
		}
	}
}

// True when every key in `ks` maps to an `equal` value in `m1` and `m2` (value-aware map equality for ADT fact maps).
// local
func xaBeWasmAgMapValsEqP(ks any, m1 any, m2 any) any {
	if (ks == nil) {
		return true
	} else if alEqual(alGet(m1, alHead(ks)), alGet(m2, alHead(ks))) {
		return xaBeWasmAgMapValsEqP(alTail(ks), m1, m2)
	} else {
		return nil
	}
}

// True when two ADT variant maps have identical keys and equal field-type lists.
// local
func xaBeWasmAgMapEqP(m1 any, m2 any) any {
	return alAnd((alLen(m1) == alLen(m2)), func() any { return xaBeWasmAgMapValsEqP(mapKeys(m1), m1, m2) })
}

// Intersect two dominating ADT variant maps `m1` and `m2`, retaining a key ONLY when both agree on the exact field-type list.
// local
func xaBeWasmAgInter(ks any, m1 any, m2 any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		v1 := alGet(m1, k)
		v2 := alGet(m2, k)
		return xaBeWasmAgInter(
			alTail(ks),
			m1,
			m2,
			func() any { if ((!(v2 == nil)) && alEqual(v1, v2)) { return alPut(acc, k, v1) }; return acc }(),
		)
	}
}

// Intersect predecessor ADT maps across `preds` in `eff` (missing entry = `'top`).
// local
func xaBeWasmAgPredInter(preds any, eff any, acc any) any {
	if (preds == nil) {
		return acc
	} else {
		pv := alGet(eff, alHead(preds))
		if (pv == nil) {
			return xaBeWasmAgPredInter(alTail(preds), eff, acc)
		} else if alEq(acc, alSym("top")) {
			return xaBeWasmAgPredInter(alTail(preds), eff, pv)
		} else {
			return xaBeWasmAgPredInter(alTail(preds), eff, xaBeWasmAgInter(mapKeys(acc), acc, pv, map[any]any{}))
		}
	}
}

// One forward pass for per-block dominating ADT variant maps.
// local
func xaBeWasmAgPass(blks any, bi any, nb any, entry any, reach any, rpreds any, ag any, eff any, changed any) any {
	if (bi >= nb) {
		return alCons(eff, changed)
	} else {
		bn := xaAirBlkName(xaAirVBlkAt(blks, bi))
		if (alEqual(bn, entry) || (alGet(reach, bn) == nil)) {
			return xaBeWasmAgPass(blks, alWrap((bi + 1)), nb, entry, reach, rpreds, ag, eff, changed)
		} else {
			inter := xaBeWasmAgPredInter(alGet(rpreds, bn), eff, alSym("top"))
			if alEq(inter, alSym("top")) {
				return xaBeWasmAgPass(blks, alWrap((bi + 1)), nb, entry, reach, rpreds, ag, eff, changed)
			} else {
				gv := alGet(ag, bn)
				nxt := func() any { if (gv == nil) { return inter }; return alPut(inter, alHead(gv), alTail(gv)) }()
				old := alGet(eff, bn)
				diff := ((old == nil) || (!(alTruthy(xaBeWasmAgMapEqP(old, nxt)))))
				return xaBeWasmAgPass(
					blks,
					alWrap((bi + 1)),
					nb,
					entry,
					reach,
					rpreds,
					ag,
					func() any { if alTruthy(diff) { return alPut(eff, bn, nxt) }; return eff }(),
					alOr(changed, func() any { return diff }),
				)
			}
		}
	}
}

// Iterate ADT variant must-analysis to fixed point.
// local
func xaBeWasmAgLoop(blks any, nb any, entry any, reach any, rpreds any, ag any, eff any) any {
	pr := xaBeWasmAgPass(blks, 0, nb, entry, reach, rpreds, ag, eff, nil)
	if alTruthy(alTail(pr)) {
		return xaBeWasmAgLoop(blks, nb, entry, reach, rpreds, ag, alHead(pr))
	} else {
		return alHead(pr)
	}
}

// Collect numeric-proven SSA defs across all reachable blocks into `nm`.
// local
func xaBeWasmNmBlks(blks any, bi any, nb any, reach any, nvp any, km any, agEff any, nm any) any {
	if (bi >= nb) {
		return nm
	} else {
		b := xaAirVBlkAt(blks, bi)
		bn := xaAirBlkName(b)
		pr := func() any {
			if (alGet(reach, bn) == nil) {
				return alCons(nm, nvp)
			} else {
				return xaBeWasmNmInsts(
					xaAirBlkInsts(b),
					0,
					xaAirVNinsts(xaAirBlkInsts(b)),
					nvp,
					km,
					xaBeWasmBlkGm(bn, agEff),
					nm,
				)
			}
		}()
		return xaBeWasmNmBlks(blks, alWrap((bi + 1)), nb, reach, alTail(pr), km, agEff, alHead(pr))
	}
}

// Rewrite `call.rt rt_b_f64 v` -> `call.rt rt_wasm_f64_from_num v` in instructions `i..n-1` when `v` is proven numeric.
// Adds trapping `rt_b_fx_*` fixnum facts to `fgm` strictly AFTER visiting the call so earlier `(f64 x)` never sees them.
// Returns `(cons rev-insts fgm-out)`.
// local
func xaBeWasmSpecF64Insts(insts any, i any, n any, nm any, fgm any, acc any) any {
	if (i >= n) {
		return alCons(acc, fgm)
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		cn := func() any { if alEqual(op, "call.rt") { return xaAirVCalleeName(args) }; return nil }()
		cargs := func() any { if (cn == nil) { return nil }; return alTail(args) }()
		fgm1 := func() any {
			if ((!(cn == nil)) &&
				alTruthy(xaStrIn(cn, "rt_b_fx_eq", "rt_b_fx_lt", "rt_b_fx_gt", "rt_b_fx_le", "rt_b_fx_ge")) &&
				pairp(cargs) &&
				alEq(xaAirVOpTag(alHead(cargs)), alSym("var"))) {
				return alPut(func() any { if (fgm == nil) { return map[any]any{} }; return fgm }(), xaAirVOpArg1(alHead(cargs)), true)
			} else {
				return fgm
			}
		}()
		if (alEqual(cn, "rt_b_f64") &&
			(xaListLen(cargs) == 1) &&
			alEq(xaAirVOpTag(alHead(cargs)), alSym("var")) &&
			alTruthy(xaBeWasmIsStrVarP(xaAirVOpArg1(alHead(cargs)), nm, fgm))) {
			return xaBeWasmSpecF64Insts(
				insts,
				alWrap((i + 1)),
				n,
				nm,
				fgm1,
				alCons(xaAirMkInst(
					xaAirInstDsts(ins),
					"call.rt",
					alCons([]any{alSym("imm-sym"), "rt_wasm_f64_from_num"}, cargs),
					xaAirInstFacts(ins),
					xaAirInstSrc(ins),
					xaAirInstAttrs(ins),
				), acc),
			)
		} else {
			return xaBeWasmSpecF64Insts(insts, alWrap((i + 1)), n, nm, fgm1, alCons(ins, acc))
		}
	}
}

// Rewrite all blocks of one function for numeric `(f64 x)` specialization.
// local
func xaBeWasmSpecF64Blks(blks any, bi any, nb any, reach any, fgEff any, nm any, acc any) any {
	if (bi >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		b := xaAirVBlkAt(blks, bi)
		bn := xaAirBlkName(b)
		fgm := func() any { if (alGet(reach, bn) == nil) { return nil }; return xaBeWasmBlkGm(bn, fgEff) }()
		insts := xaAirBlkInsts(b)
		pr := xaBeWasmSpecF64Insts(insts, 0, xaAirVNinsts(insts), nm, fgm, nil)
		irev := alHead(pr)
		fgmOut := alTail(pr)
		tm := xaAirBlkTerm(b)
		top := func() any { if (tm == nil) { return "" }; return alStr(xaAirTermOp(tm)) }()
		targs := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
		tnm := func() any { if alEqual(top, "tailcall.rt") { return xaAirVCalleeName(targs) }; return nil }()
		tcargs := func() any { if (tnm == nil) { return nil }; return alTail(targs) }()
		tm1 := func() any {
			if (alEqual(tnm, "rt_b_f64") &&
				(xaListLen(tcargs) == 1) &&
				alEq(xaAirVOpTag(alHead(tcargs)), alSym("var")) &&
				alTruthy(xaBeWasmIsStrVarP(xaAirVOpArg1(alHead(tcargs)), nm, fgmOut))) {
				return xaAirMkTerm(
					"tailcall.rt",
					alCons([]any{alSym("imm-sym"), "rt_wasm_f64_from_num"}, tcargs),
					xaAirTermSrc(tm),
					xaAirTermAttrs(tm),
				)
			} else {
				return tm
			}
		}()
		return xaBeWasmSpecF64Blks(
			blks,
			alWrap((bi + 1)),
			nb,
			reach,
			fgEff,
			nm,
			alCons(xaAirMkBlk(
				xaAirBlkId(b),
				bn,
				xaAirBlkParams(b),
				xaAirListToVec(reverse(irev)),
				tm1,
				xaAirBlkAttrs(b),
			), acc),
		)
	}
}

// True when every reachable incoming `(pred . args)` edge passes a var in `nvp` (or `pn` itself on a back-edge).
// local
func xaBeWasmAllIncNvpP(iedges any, k any, pn any, nvp any) any {
	if (iedges == nil) {
		return true
	} else if alTruthy(func() any {
		op := nth(k, alTail(alHead(iedges)))
		return alAnd(
			pairp(op),
			func() any {
				return alAnd(
					alEq(xaAirVOpTag(op), alSym("var")),
					func() any {
						return func() any {
							vn := xaAirVOpArg1(op)
							return (alEqual(vn, pn) || (!(alGet(nvp, vn) == nil)))
						}()
					},
				)
			},
		)
	}()) {
		return xaBeWasmAllIncNvpP(alTail(iedges), k, pn, nvp)
	} else {
		return nil
	}
}

// Check block parameters `ps` from index `k` against incoming edges and add invariant `nvp` params (handles self-loops).
// local
func xaBeWasmBparamNvpLoop(ps any, k any, iedges any, nvp any) any {
	if (ps == nil) {
		return nvp
	} else {
		pn := xaAirVParamName(alHead(ps))
		return xaBeWasmBparamNvpLoop(
			alTail(ps),
			alWrap((k + 1)),
			iedges,
			func() any { if ((alGet(nvp, pn) == nil) && alTruthy(xaBeWasmAllIncNvpP(iedges, k, pn, nvp))) { return alPut(nvp, pn, true) }; return nvp }(),
		)
	}
}

// One pass propagating loop-invariant `(vec <num>)` block params across reachable non-handler blocks.
// local
func xaBeWasmBparamNvpPass(blks any, bi any, nb any, reach any, inCnt any, rincs any, nvp any) any {
	if (bi >= nb) {
		return nvp
	} else {
		b := xaAirVBlkAt(blks, bi)
		bn := xaAirBlkName(b)
		ps := xaAirBlkParams(b)
		ic := alGet(inCnt, bn)
		iedges := func() any {
			if ((bi == 0) ||
				(ps == nil) ||
				(alGet(reach, bn) == nil) ||
				(ic == nil) ||
				alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(b), "handler"))) {
				return nil
			} else {
				es := alGet(rincs, bn)
				if ((!(es == nil)) && (xaListLen(es) == ic)) {
					return es
				} else {
					return nil
				}
			}
		}()
		return xaBeWasmBparamNvpPass(
			blks,
			alWrap((bi + 1)),
			nb,
			reach,
			inCnt,
			rincs,
			func() any { if (iedges == nil) { return nvp }; return xaBeWasmBparamNvpLoop(ps, 0, iedges, nvp) }(),
		)
	}
}

// Propagate `(vec <num>)` block params to fixed point (including tail-recursive loop headers).
// local
func xaBeWasmBparamNvps(blks any, nb any, reach any, inCnt any, rincs any, nvp any) any {
	nvp1 := xaBeWasmBparamNvpPass(blks, 0, nb, reach, inCnt, rincs, nvp)
	if (alLen(nvp1) > alLen(nvp)) {
		return xaBeWasmBparamNvps(blks, nb, reach, inCnt, rincs, nvp1)
	} else {
		return nvp1
	}
}

// Apply flow-sensitive numeric `(f64 x)` specialization across function list `fns`.
// local
func xaBeWasmSpecF64Fns(fns any, cmod any, st0 any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		fn := alHead(fns)
		blks := xaAirFnBlocks(fn)
		nb := xaAirVNblks(blks)
		return xaBeWasmSpecF64Fns(
			alTail(fns),
			cmod,
			st0,
			alCons(func() any {
				if ((nb <= 0) || (!(alTruthy(xaBeWasmFnHasF64P(blks, 0, nb))))) {
					return fn
				} else {
					entry := xaAirBlkName(xaAirVBlkAt(blks, 0))
					st := xaBeWasmSfBlks(blks, 0, nb, nil, map[any]any{}, map[any]any{}, map[any]any{}, map[any]any{})
					reach := xaBeWasmCfgReach([]any{entry}, map[any]any{}, nth(3, st))
					rcfg := xaBeWasmBuildReachCfg(
						blks,
						0,
						nb,
						reach,
						nth(3, st),
						map[any]any{},
						map[any]any{},
						map[any]any{},
					)
					tl := xaBeWasmCollectTagLoadsBlks(blks, 0, nb, reach, map[any]any{}, map[any]any{})
					lm := xaBeWasmBparamTagLoads(blks, 0, nb, reach, nth(0, rcfg), nth(2, rcfg), alHead(tl))
					km := alTail(tl)
					gs := xaBeWasmSeedNumGuards(
						blks,
						0,
						nb,
						entry,
						reach,
						nth(0, rcfg),
						st0,
						lm,
						map[any]any{},
						map[any]any{},
					)
					fgEff := xaBeWasmComputeEff(blks, nb, entry, reach, nth(1, rcfg), alHead(gs))
					agEff := func() any {
						if (alLen(alTail(gs)) == 0) {
							return map[any]any{}
						} else {
							return xaBeWasmAgLoop(
								blks,
								nb,
								entry,
								reach,
								nth(1, rcfg),
								alTail(gs),
								alPut(map[any]any{}, entry, map[any]any{}),
							)
						}
					}()
					nvp0 := xaBeWasmNumVecParams(fn, cmod)
					nvp := func() any { if (alLen(nvp0) == 0) { return nvp0 }; return xaBeWasmBparamNvps(blks, nb, reach, nth(0, rcfg), nth(2, rcfg), nvp0) }()
					nm0 := xaBeWasmNmBlks(blks, 0, nb, reach, nvp, km, agEff, nth(1, st))
					nm := xaBeWasmBparamStrs(blks, nb, reach, nth(0, rcfg), nth(2, rcfg), fgEff, nm0)
					return xaAirMkFn(
						xaAirFnName(fn),
						xaAirFnParams(fn),
						xaAirFnRets(fn),
						xaAirFnEffects(fn),
						xaAirFnCaps(fn),
						xaBeWasmSpecF64Blks(blks, 0, nb, reach, fgEff, nm, nil),
						xaAirFnValtbl(fn),
						xaAirFnValord(fn),
						xaAirFnBlkidx(fn),
						xaAirFnAttrs(fn),
					)
				}
			}(), acc),
		)
	}
}

// Scan `insts[i..n-1]` collecting non-negative `h.const (i k)` defs in `icm` and `sub == 104` checks in `s104m`.
// local
func xaBeWasmDmScanInsts(insts any, i any, n any, icm any, s104m any) any {
	if (i >= n) {
		return alCons(icm, s104m)
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		dn := xaBeWasmGdDst(ins)
		a := xaAirInstArgs(ins)
		icm1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "h.const") &&
				(xaListLen(a) == 1) &&
				alEq(xaAirVOpTag(alHead(a)), alSym("imm-i")) &&
				numberp(xaAirVOpArg1(alHead(a))) &&
				(xaAirVOpArg1(alHead(a)) >= 0)) {
				return alPut(icm, dn, xaAirVOpArg1(alHead(a)))
			} else {
				return icm
			}
		}()
		s104m1 := func() any {
			if ((i >= 2) &&
				alTruthy(dn) &&
				alEqual(op, "l.eq") &&
				(xaListLen(a) == 2) &&
				alEq(xaAirVOpTag(nth(0, a)), alSym("var")) &&
				alEqual(xaAirVOpArg1(nth(1, a)), 104)) {
				p1 := xaAirVInstAt(insts, alWrap((i - 1)))
				p0 := xaAirVInstAt(insts, alWrap((i - 2)))
				a1 := xaAirInstArgs(p1)
				a0 := xaAirInstArgs(p0)
				if (alEqual(alStr(xaAirInstOp(p1)), "l.and") &&
					alEqual(xaBeWasmGdDst(p1), xaAirVOpArg1(nth(0, a))) &&
					alEqual(xaAirVOpArg1(nth(1, a1)), 248) &&
					alEqual(alStr(xaAirInstOp(p0)), "l.load") &&
					alEqual(xaBeWasmGdDst(p0), xaAirVOpArg1(nth(0, a1))) &&
					alEqual(xaAirVOpArg1(nth(0, a0)), "i64") &&
					alEq(xaAirVOpTag(nth(1, a0)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(2, a0)), -5)) {
					return alPut(s104m, dn, xaAirVOpArg1(nth(1, a0)))
				} else {
					return s104m
				}
			} else {
				return s104m
			}
		}()
		return xaBeWasmDmScanInsts(insts, alWrap((i + 1)), n, icm1, s104m1)
	}
}

// Collect `(icm . s104m)` across blocks `blks[bi..nb-1]`.
// local
func xaBeWasmDmScanBlks(blks any, bi any, nb any, icm any, s104m any) any {
	if (bi >= nb) {
		return alCons(icm, s104m)
	} else {
		is := xaAirBlkInsts(xaAirVBlkAt(blks, bi))
		r := xaBeWasmDmScanInsts(is, 0, xaAirVNinsts(is), icm, s104m)
		return xaBeWasmDmScanBlks(blks, alWrap((bi + 1)), nb, alHead(r), alTail(r))
	}
}

// Match `b_104` / `b_raw` blocks of a `vec-len` diamond for `v` -> `j`; return `t` when both arms match with no escaping defs.
// local
func xaBeWasmDmVeclenArmsP(b104 any, braw any, v any, hv any, j any, uc any) any {
	if ((b104 == nil) ||
		(braw == nil) ||
		pairp(xaAirBlkParams(b104)) ||
		pairp(xaAirBlkParams(braw)) ||
		(!(xaAirVNinsts(xaAirBlkInsts(b104)) == 3)) ||
		(!(xaAirVNinsts(xaAirBlkInsts(braw)) == 3))) {
		return nil
	} else {
		is1 := xaAirBlkInsts(b104)
		tm1 := xaAirBlkTerm(b104)
		is2 := xaAirBlkInsts(braw)
		tm2 := xaAirBlkTerm(braw)
		p0 := xaAirVInstAt(is1, 0)
		p1 := xaAirVInstAt(is1, 1)
		p2 := xaAirVInstAt(is1, 2)
		q0 := xaAirVInstAt(is2, 0)
		q1 := xaAirVInstAt(is2, 1)
		q2 := xaAirVInstAt(is2, 2)
		d0 := xaBeWasmGdDst(p0)
		d1 := xaBeWasmGdDst(p1)
		d2 := xaBeWasmGdDst(p2)
		e0 := xaBeWasmGdDst(q0)
		e1 := xaBeWasmGdDst(q1)
		e2 := xaBeWasmGdDst(q2)
		return alAnd(
			d0,
			func() any {
				return alAnd(
					d1,
					func() any {
						return alAnd(
							d2,
							func() any {
								return alAnd(
									e0,
									func() any {
										return alAnd(
											e1,
											func() any {
												return alAnd(
													e2,
													func() any {
														return (alEqual(alGet(uc, d0), 1) &&
															alEqual(alGet(uc, d1), 1) &&
															alEqual(alGet(uc, d2), 1) &&
															alEqual(alGet(uc, e0), 1) &&
															alEqual(alGet(uc, e1), 1) &&
															alEqual(alGet(uc, e2), 1) &&
															alEqual(alStr(xaAirInstOp(p0)), "l.load") &&
															alEqual(xaAirVOpArg1(nth(0, xaAirInstArgs(p0))), "i64") &&
															alEqual(xaAirVOpArg1(nth(1, xaAirInstArgs(p0))), v) &&
															alEqual(xaAirVOpArg1(nth(2, xaAirInstArgs(p0))), 3) &&
															alEqual(alStr(xaAirInstOp(p1)), "l.shl") &&
															alEqual(xaAirVOpArg1(nth(0, xaAirInstArgs(p1))), d0) &&
															alEqual(xaAirVOpArg1(nth(1, xaAirInstArgs(p1))), 3) &&
															alEqual(alStr(xaAirInstOp(p2)), "l.fix.word") &&
															alEqual(xaAirVOpArg1(alHead(xaAirInstArgs(p2))), d1) &&
															alEqual(alStr(xaAirTermOp(tm1)), "jump") &&
															alEqual(nth(1, alHead(xaAirTermArgs(tm1))), j) &&
															alEqual(xaAirVOpArg1(alHead(nth(2, alHead(xaAirTermArgs(tm1))))), d2) &&
															alEqual(alStr(xaAirInstOp(q0)), "l.shr") &&
															alEqual(xaAirVOpArg1(nth(0, xaAirInstArgs(q0))), hv) &&
															alEqual(xaAirVOpArg1(nth(1, xaAirInstArgs(q0))), 8) &&
															alEqual(alStr(xaAirInstOp(q1)), "l.sub") &&
															alEqual(xaAirVOpArg1(nth(0, xaAirInstArgs(q1))), e0) &&
															alEqual(xaAirVOpArg1(nth(1, xaAirInstArgs(q1))), 8) &&
															alEqual(alStr(xaAirInstOp(q2)), "l.fix.word") &&
															alEqual(xaAirVOpArg1(alHead(xaAirInstArgs(q2))), e1) &&
															alEqual(alStr(xaAirTermOp(tm2)), "jump") &&
															alEqual(nth(1, alHead(xaAirTermArgs(tm2))), j) &&
															alEqual(xaAirVOpArg1(alHead(nth(2, alHead(xaAirTermArgs(tm2))))), e2))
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
}

// Verify `bw -> bcap -> bst -> jump j sb` body of a `strbuf-push-{byte,u16,u32,u64}` diamond; return `bcap-nm` or nil.
// local
func xaBeWasmDmSbpushBody(bwNm any, bcNm any, sb any, j any, bmap any, uc any) any {
	bw := alGet(bmap, bwNm)
	wni := func() any { if ((bw == nil) || pairp(xaAirBlkParams(bw))) { return -1 }; return xaAirVNinsts(xaAirBlkInsts(bw)) }()
	if (((wni == 3) || (wni == 4)) &&
		alEqual(alStr(xaAirTermOp(xaAirBlkTerm(bw))), "br") &&
		alEqual(nth(1, nth(2, xaAirTermArgs(xaAirBlkTerm(bw)))), bcNm)) {
		wis := xaAirBlkInsts(bw)
		w2 := xaAirVInstAt(wis, alWrap((wni - 2)))
		bcapNm := nth(1, nth(1, xaAirTermArgs(xaAirBlkTerm(bw))))
		bc := alGet(bmap, bcapNm)
		cni := func() any { if ((bc == nil) || pairp(xaAirBlkParams(bc))) { return -1 }; return xaAirVNinsts(xaAirBlkInsts(bc)) }()
		if (alEqual(alStr(xaAirInstOp(w2)), "call.rt") &&
			alEqual(alStr(xaAirVOpArg1(alHead(xaAirInstArgs(w2)))), "rt_w1d_vec_writable") &&
			alEqual(alGet(uc, xaBeWasmGdDst(xaAirVInstAt(wis, 0))), 1) &&
			alEqual(alGet(uc, xaBeWasmGdDst(w2)), 1) &&
			alEqual(alGet(uc, xaBeWasmGdDst(xaAirVInstAt(wis, alWrap((wni - 1))))), 1) &&
			((wni == 3) || alEqual(alGet(uc, xaBeWasmGdDst(xaAirVInstAt(wis, 1))), 1)) &&
			((cni == 3) || (cni == 4)) &&
			alEqual(alStr(xaAirTermOp(xaAirBlkTerm(bc))), "br") &&
			alEqual(nth(1, nth(2, xaAirTermArgs(xaAirBlkTerm(bc)))), bcNm)) {
			cis := xaAirBlkInsts(bc)
			u0 := alGet(uc, xaBeWasmGdDst(xaAirVInstAt(cis, 0)))
			bst := alGet(bmap, nth(1, nth(1, xaAirTermArgs(xaAirBlkTerm(bc)))))
			if ((alEqual(u0, 2) || alEqual(u0, 3)) &&
				alEqual(alGet(uc, xaBeWasmGdDst(xaAirVInstAt(cis, 1))), 1) &&
				alEqual(alGet(uc, xaBeWasmGdDst(xaAirVInstAt(cis, alWrap((cni - 1))))), 1) &&
				((cni == 3) || alEqual(alGet(uc, xaBeWasmGdDst(xaAirVInstAt(cis, 2))), 1)) &&
				(!(bst == nil)) &&
				(xaAirBlkParams(bst) == nil) &&
				alEqual(alStr(xaAirTermOp(xaAirBlkTerm(bst))), "jump") &&
				alEqual(nth(1, alHead(xaAirTermArgs(xaAirBlkTerm(bst)))), j) &&
				alEqual(xaAirVOpArg1(alHead(nth(2, alHead(xaAirTermArgs(xaAirBlkTerm(bst)))))), sb)) {
				return bcapNm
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

// True when `rnm` is one of the 4 FBIP strbuf scalar push runtime helpers.
// local
func xaBeWasmDmSbpushRtP(rnm any) any {
	return (alEqual(rnm, "rt_fbip_strbuf_push_byte") ||
		alEqual(rnm, "rt_fbip_strbuf_push_u16") ||
		alEqual(rnm, "rt_fbip_strbuf_push_u32") ||
		alEqual(rnm, "rt_fbip_strbuf_push_u64"))
}

// Match direct `(l.tc.load sandbox; l.ne 2; br bw bc)` or `pwf` `(l.eq pwf 0; br pwfb bcap)` strbuf-push diamond.
// local
func xaBeWasmDmMatchSbpush(insts any, ni any, t1 any, f1 any, bmap any, uc any) any {
	rtj := xaBeWasmDmRtJump(alGet(bmap, f1))
	rnm := func() any { if (rtj == nil) { return "" }; return nth(0, rtj) }()
	if ((ni >= 2) &&
		(!(rtj == nil)) &&
		alTruthy(xaBeWasmDmSbpushRtP(rnm)) &&
		(xaListLen(nth(1, rtj)) == 2) &&
		alEq(xaAirVOpTag(alHead(nth(1, rtj))), alSym("var")) &&
		alTruthy(func() any {
			i0 := xaAirVInstAt(insts, alWrap((ni - 2)))
			i1 := xaAirVInstAt(insts, alWrap((ni - 1)))
			sv := xaBeWasmGdDst(i0)
			cv := xaBeWasmGdDst(i1)
			return alAnd(
				sv,
				func() any {
					return alAnd(
						cv,
						func() any {
							return (alEqual(alGet(uc, sv), 1) &&
								alEqual(alGet(uc, cv), 1) &&
								alEqual(alStr(xaAirInstOp(i0)), "l.tc.load") &&
								alEqual(alStr(xaAirVOpArg1(nth(1, xaAirInstArgs(i0)))), "sandbox") &&
								alEqual(alStr(xaAirInstOp(i1)), "l.ne") &&
								alEqual(xaAirVOpArg1(nth(0, xaAirInstArgs(i1))), sv) &&
								alEqual(xaAirVOpArg1(nth(1, xaAirInstArgs(i1))), 2) &&
								(!(xaBeWasmDmSbpushBody(t1, f1, xaAirVOpArg1(alHead(nth(1, rtj))), nth(2, rtj), bmap, uc) == nil)))
						},
					)
				},
			)
		}())) {
		return alCons(2, rtj)
	} else if ((ni >= 1) &&
		alTruthy(func() any {
			i0 := xaAirVInstAt(insts, alWrap((ni - 1)))
			pv := xaBeWasmGdDst(i0)
			pwfb := alGet(bmap, t1)
			return alAnd(
				pv,
				func() any {
					return (alEqual(alGet(uc, pv), 1) &&
						alEqual(alStr(xaAirInstOp(i0)), "l.eq") &&
						alEqual(xaAirVOpArg1(nth(1, xaAirInstArgs(i0))), 0) &&
						(!(pwfb == nil)) &&
						(xaAirBlkParams(pwfb) == nil) &&
						(xaAirVNinsts(xaAirBlkInsts(pwfb)) == 2) &&
						alEqual(alStr(xaAirTermOp(xaAirBlkTerm(pwfb))), "br"))
				},
			)
		}())) {
		pwfb := alGet(bmap, t1)
		pta := xaAirTermArgs(xaAirBlkTerm(pwfb))
		p0 := xaAirVInstAt(xaAirBlkInsts(pwfb), 0)
		p1 := xaAirVInstAt(xaAirBlkInsts(pwfb), 1)
		rtj2 := xaBeWasmDmRtJump(alGet(bmap, nth(1, nth(2, pta))))
		if ((!(rtj2 == nil)) &&
			alTruthy(xaBeWasmDmSbpushRtP(nth(0, rtj2))) &&
			(xaListLen(nth(1, rtj2)) == 2) &&
			alEq(xaAirVOpTag(alHead(nth(1, rtj2))), alSym("var")) &&
			alEqual(alStr(xaAirInstOp(p0)), "l.tc.load") &&
			alEqual(alStr(xaAirVOpArg1(nth(1, xaAirInstArgs(p0)))), "sandbox") &&
			alEqual(alStr(xaAirInstOp(p1)), "l.ne") &&
			alEqual(xaBeWasmDmSbpushBody(
				nth(1, nth(1, pta)),
				nth(1, nth(2, pta)),
				xaAirVOpArg1(alHead(nth(1, rtj2))),
				nth(2, rtj2),
				bmap,
				uc,
			), f1)) {
			return alCons(1, rtj2)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Match full `tag==5 -> sub==104[/120/152] -> [bounds] -> load` vs `cold rt_b_vec_ref` / `rt_b_vec_len`; return `(list rnm args j nil)` or nil.
// local
func xaBeWasmDmMatchTag5Vec(v any, bsubNm any, bcNm any, bmap any, uc any, icm any) any {
	rtj := xaBeWasmDmRtJump(alGet(bmap, bcNm))
	rnm := func() any { if (rtj == nil) { return "" }; return nth(0, rtj) }()
	ra := func() any { if (rtj == nil) { return nil }; return nth(1, rtj) }()
	j := func() any { if (rtj == nil) { return nil }; return nth(2, rtj) }()
	bsub := alGet(bmap, bsubNm)
	if ((rtj == nil) ||
		(!(nth(3, rtj) == nil)) ||
		(bsub == nil) ||
		pairp(xaAirBlkParams(bsub)) ||
		(!(xaAirVNinsts(xaAirBlkInsts(bsub)) == 3)) ||
		(!(alEqual(alStr(xaAirTermOp(xaAirBlkTerm(bsub))), "br"))) ||
		(!pairp(ra)) ||
		(!(alEqual(xaAirVOpArg1(alHead(ra)), v)))) {
		return nil
	} else {
		is := xaAirBlkInsts(bsub)
		ta := xaAirTermArgs(xaAirBlkTerm(bsub))
		i0 := xaAirVInstAt(is, 0)
		i1 := xaAirVInstAt(is, 1)
		i2 := xaAirVInstAt(is, 2)
		hv := xaBeWasmGdDst(i0)
		sv := xaBeWasmGdDst(i1)
		c1 := xaBeWasmGdDst(i2)
		a0 := xaAirInstArgs(i0)
		a1 := xaAirInstArgs(i1)
		a2 := xaAirInstArgs(i2)
		okHdr := alAnd(
			hv,
			func() any {
				return alAnd(
					sv,
					func() any {
						return alAnd(
							c1,
							func() any {
								return (alEqual(alGet(uc, c1), 1) &&
									alEqual(alStr(xaAirInstOp(i0)), "l.load") &&
									alEqual(xaAirVOpArg1(nth(0, a0)), "i64") &&
									alEqual(xaAirVOpArg1(nth(1, a0)), v) &&
									alEqual(xaAirVOpArg1(nth(2, a0)), -5) &&
									alEqual(alStr(xaAirInstOp(i1)), "l.and") &&
									alEqual(xaAirVOpArg1(nth(0, a1)), hv) &&
									alEqual(xaAirVOpArg1(nth(1, a1)), 248) &&
									alEqual(alStr(xaAirInstOp(i2)), "l.eq") &&
									alEqual(xaAirVOpArg1(nth(0, a2)), sv) &&
									alEqual(xaAirVOpArg1(nth(1, a2)), 104) &&
									alEqual(xaAirVOpArg1(nth(0, ta)), c1))
							},
						)
					},
				)
			},
		)
		t1 := func() any { if alTruthy(okHdr) { return nth(1, nth(1, ta)) }; return nil }()
		f1 := func() any { if alTruthy(okHdr) { return nth(1, nth(2, ta)) }; return nil }()
		if (!alTruthy(okHdr)) {
			return nil
		} else if (alEqual(rnm, "rt_b_vec_len") &&
			(xaListLen(ra) == 1) &&
			alEqual(alGet(uc, hv), 2) &&
			alEqual(alGet(uc, sv), 3)) {
			b120 := alGet(bmap, f1)
			if ((!(b120 == nil)) &&
				(xaAirVNinsts(xaAirBlkInsts(b120)) == 1) &&
				alEqual(alStr(xaAirTermOp(xaAirBlkTerm(b120))), "br")) {
				ta2 := xaAirTermArgs(xaAirBlkTerm(b120))
				brawNm := nth(1, nth(1, ta2))
				b152 := alGet(bmap, nth(1, nth(2, ta2)))
				if ((!(b152 == nil)) &&
					(xaAirVNinsts(xaAirBlkInsts(b152)) == 1) &&
					alEqual(alStr(xaAirTermOp(xaAirBlkTerm(b152))), "br") &&
					alEqual(nth(1, nth(1, xaAirTermArgs(xaAirBlkTerm(b152)))), brawNm) &&
					alEqual(nth(1, nth(2, xaAirTermArgs(xaAirBlkTerm(b152)))), bcNm) &&
					alTruthy(xaBeWasmDmVeclenArmsP(alGet(bmap, t1), alGet(bmap, brawNm), v, hv, j, uc))) {
					return rtj
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else if (alEqual(rnm, "rt_b_vec_ref") &&
			(xaListLen(ra) == 2) &&
			alEq(xaAirVOpTag(nth(1, ra)), alSym("var"))) {
			k := alGet(icm, xaAirVOpArg1(nth(1, ra)))
			bt := alGet(bmap, t1)
			lj0 := func() any { if (k == nil) { return nil }; return xaBeWasmDmLoadJump(bt) }()
			bdOk := alAnd(
				(!(k == nil)),
				func() any {
					return alAnd(
						(lj0 == nil),
						func() any {
							return alAnd(
								(!(bt == nil)),
								func() any {
									return alAnd(
										(xaAirBlkParams(bt) == nil),
										func() any {
											return alAnd(
												(xaAirVNinsts(xaAirBlkInsts(bt)) == 2),
												func() any {
													return alAnd(
														alEqual(alStr(xaAirTermOp(xaAirBlkTerm(bt))), "br"),
														func() any {
															return func() any {
																bta := xaAirTermArgs(xaAirBlkTerm(bt))
																lj1 := xaBeWasmDmLoadJump(alGet(bmap, nth(1, nth(1, bta))))
																eb := alGet(bmap, nth(1, nth(2, bta)))
																return ((!(lj1 == nil)) &&
																	alEqual(nth(0, lj1), v) &&
																	alEqual(nth(1, lj1), alWrap((11 + alWrap((8 * k))))) &&
																	alEqual(nth(2, lj1), j) &&
																	(!(eb == nil)) &&
																	(xaAirVNinsts(xaAirBlkInsts(eb)) == 0) &&
																	alEqual(alStr(xaAirTermOp(xaAirBlkTerm(eb))), "trap") &&
																	alEqual(alStr(xaAirVOpArg1(alHead(xaAirTermArgs(xaAirBlkTerm(eb))))), "bounds"))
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
			tOk := alOr(
				bdOk,
				func() any {
					return ((!(lj0 == nil)) &&
						alEqual(nth(0, lj0), v) &&
						alEqual(nth(1, lj0), alWrap((11 + alWrap((8 * k))))) &&
						alEqual(nth(2, lj0), j))
				},
			)
			if ((k == nil) || (!alTruthy(tOk))) {
				return nil
			} else if (alEqual(f1, bcNm) && alEqual(alGet(uc, hv), 1) && alEqual(alGet(uc, sv), 1)) {
				if (k == 1) {
					return []any{"rt_wasm_vref1", []any{alHead(ra)}, j, nil}
				} else {
					return rtj
				}
			} else if ((k == 0) && alEqual(alGet(uc, hv), 1) && alEqual(alGet(uc, sv), 3)) {
				b120 := alGet(bmap, f1)
				if ((!(b120 == nil)) &&
					(xaAirVNinsts(xaAirBlkInsts(b120)) == 1) &&
					alEqual(alStr(xaAirTermOp(xaAirBlkTerm(b120))), "br")) {
					ta2 := xaAirTermArgs(xaAirBlkTerm(b120))
					brawNm := nth(1, nth(1, ta2))
					b152 := alGet(bmap, nth(1, nth(2, ta2)))
					ljr := xaBeWasmDmLoadJump(alGet(bmap, brawNm))
					if ((!(ljr == nil)) &&
						alEqual(nth(0, ljr), v) &&
						alEqual(nth(1, ljr), 3) &&
						alEqual(nth(2, ljr), j) &&
						(!(b152 == nil)) &&
						(xaAirVNinsts(xaAirBlkInsts(b152)) == 1) &&
						alEqual(alStr(xaAirTermOp(xaAirBlkTerm(b152))), "br") &&
						alEqual(nth(1, nth(1, xaAirTermArgs(xaAirBlkTerm(b152)))), brawNm) &&
						alEqual(nth(1, nth(2, xaAirTermArgs(xaAirBlkTerm(b152)))), bcNm)) {
						return rtj
					} else {
						return nil
					}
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

// Construct rewritten block ending with `(= (rv val) (call.rt (sym rnm) args...))` and `(jump (blk-ref j (rv . extra)))`.
// local
func xaBeWasmDmMkBlk(b any, p0 any, rv any, rnm any, args any, j any, ex any, tsrc any) any {
	p1 := alCons(xaAirMkInst(
		[]any{[]any{rv, "val"}},
		"call.rt",
		alCons([]any{alSym("imm-sym"), rnm}, args),
		nil,
		tsrc,
		nil,
	), p0)
	return xaAirMkBlk(
		xaAirBlkId(b),
		xaAirBlkName(b),
		xaAirBlkParams(b),
		xaAirListToVec(reverse(p1)),
		xaAirMkTerm(
			"jump",
			[]any{[]any{alSym("blk-ref"), j, alCons([]any{alSym("var"), rv}, ex)}},
			tsrc,
			nil,
		),
		xaAirBlkAttrs(b),
	)
}

// Pass 1 of diamond outlining: collapse fast `vref`/`vref0`, full `vec-ref`/`vec-len`, and `strbuf-push-*` diamonds.
// local
func xaBeWasmDmPass1(blks any, bi any, nb any, bmap any, uc any, icm any, s104m any, vt any, nid any, acc any) any {
	if (bi >= nb) {
		return []any{xaAirListToVec(reverse(acc)), vt, nid}
	} else {
		b := xaAirVBlkAt(blks, bi)
		insts := xaAirBlkInsts(b)
		ni := xaAirVNinsts(insts)
		tm := xaAirBlkTerm(b)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "br")) { return xaAirTermArgs(tm) }; return nil }()
		brOk := ((xaListLen(ta) == 3) &&
			alEq(xaAirVOpTag(nth(0, ta)), alSym("var")) &&
			(nth(2, nth(1, ta)) == nil) &&
			(nth(2, nth(2, ta)) == nil))
		cn := func() any { if alTruthy(brOk) { return xaAirVOpArg1(nth(0, ta)) }; return nil }()
		t1 := func() any { if alTruthy(brOk) { return nth(1, nth(1, ta)) }; return nil }()
		f1 := func() any { if alTruthy(brOk) { return nth(1, nth(2, ta)) }; return nil }()
		tsrc := func() any { if (tm == nil) { return nil }; return xaAirTermSrc(tm) }()
		sbm := func() any { if alTruthy(brOk) { return xaBeWasmDmMatchSbpush(insts, ni, t1, f1, bmap, uc) }; return nil }()
		tt := func() any { if (alTruthy(brOk) && (sbm == nil)) { return xaBeWasmGdTagTail(insts, ni) }; return nil }()
		t5m := func() any { if ((!(tt == nil)) && alEqual(nth(3, tt), cn) && (nth(4, tt) == 5)) { return xaBeWasmDmMatchTag5Vec(nth(0, tt), t1, f1, bmap, uc, icm) }; return nil }()
		lj1 := func() any { if (alTruthy(brOk) && (sbm == nil) && (t5m == nil)) { return xaBeWasmDmLoadJump(alGet(bmap, t1)) }; return nil }()
		rtj := func() any { if (!(lj1 == nil)) { return xaBeWasmDmRtJump(alGet(bmap, f1)) }; return nil }()
		lj2 := func() any { if ((!(lj1 == nil)) && (rtj == nil)) { return xaBeWasmDmLoadJump(alGet(bmap, f1)) }; return nil }()
		rv := alCat("__wdm_", alStr(nid))
		if (!(sbm == nil)) {
			return xaBeWasmDmPass1(
				blks,
				alWrap((bi + 1)),
				nb,
				bmap,
				uc,
				icm,
				s104m,
				alPut(vt, rv, []any{rv, "val", nil}),
				alWrap((nid + 1)),
				alCons(xaBeWasmDmMkBlk(
					b,
					xaBeWasmGdPrefixRev(insts, 0, alWrap((ni - nth(0, sbm))), nil),
					rv,
					nth(1, sbm),
					nth(2, sbm),
					nth(3, sbm),
					nth(4, sbm),
					tsrc,
				), acc),
			)
		} else if (!(t5m == nil)) {
			p0 := xaBeWasmGdKeepTail(
				insts,
				ni,
				nth(1, tt),
				nth(2, tt),
				nth(3, tt),
				uc,
				xaBeWasmGdPrefixRev(insts, 0, alWrap((ni - 3)), nil),
			)
			return xaBeWasmDmPass1(
				blks,
				alWrap((bi + 1)),
				nb,
				bmap,
				uc,
				icm,
				s104m,
				alPut(vt, rv, []any{rv, "val", nil}),
				alWrap((nid + 1)),
				alCons(xaBeWasmDmMkBlk(b, p0, rv, nth(0, t5m), nth(1, t5m), nth(2, t5m), nil, tsrc), acc),
			)
		} else if ((!(lj1 == nil)) &&
			(!(rtj == nil)) &&
			(nth(3, rtj) == nil) &&
			alEqual(nth(0, rtj), "rt_b_vec_ref") &&
			(xaListLen(nth(1, rtj)) == 2) &&
			alEqual(xaAirVOpArg1(alHead(nth(1, rtj))), nth(0, lj1)) &&
			alEqual(nth(2, rtj), nth(2, lj1)) &&
			alEq(xaAirVOpTag(nth(1, nth(1, rtj))), alSym("var")) &&
			alTruthy(func() any {
				k := alGet(icm, xaAirVOpArg1(nth(1, nth(1, rtj))))
				return ((!(k == nil)) && (k >= 1) && alEqual(nth(1, lj1), alWrap((11 + alWrap((8 * k))))))
			}())) {
			k := alGet(icm, xaAirVOpArg1(nth(1, nth(1, rtj))))
			return xaBeWasmDmPass1(
				blks,
				alWrap((bi + 1)),
				nb,
				bmap,
				uc,
				icm,
				s104m,
				alPut(vt, rv, []any{rv, "val", nil}),
				alWrap((nid + 1)),
				alCons(xaBeWasmDmMkBlk(
					b,
					xaBeWasmGdPrefixRev(insts, 0, ni, nil),
					rv,
					func() any { if (k == 1) { return "rt_wasm_vref1" }; return "rt_b_vec_ref" }(),
					func() any { if (k == 1) { return []any{alHead(nth(1, rtj))} }; return nth(1, rtj) }(),
					nth(2, lj1),
					nil,
					tsrc,
				), acc),
			)
		} else if ((!(lj1 == nil)) &&
			(!(lj2 == nil)) &&
			alEqual(nth(0, lj1), alGet(s104m, cn)) &&
			alEqual(nth(0, lj2), nth(0, lj1)) &&
			alEqual(nth(2, lj1), nth(2, lj2)) &&
			alEqual(nth(1, lj1), 11) &&
			alEqual(nth(1, lj2), 3)) {
			return xaBeWasmDmPass1(
				blks,
				alWrap((bi + 1)),
				nb,
				bmap,
				uc,
				icm,
				s104m,
				alPut(vt, rv, []any{rv, "val", nil}),
				alWrap((nid + 1)),
				alCons(xaBeWasmDmMkBlk(
					b,
					xaBeWasmGdPrefixRev(insts, 0, ni, nil),
					rv,
					"rt_wasm_vref0",
					[]any{[]any{alSym("var"), nth(0, lj1)}},
					nth(2, lj1),
					nil,
					tsrc,
				), acc),
			)
		} else {
			return xaBeWasmDmPass1(blks, alWrap((bi + 1)), nb, bmap, uc, icm, s104m, vt, nid, alCons(b, acc))
		}
	}
}

// Pass 2 of diamond outlining: collapse known-vec `sub == 104` `vec-len` diamonds once `is104` has no remaining external uses.
// local
func xaBeWasmDmPass2(blks any, bi any, nb any, bmap any, uc any, vt any, nid any, acc any) any {
	if (bi >= nb) {
		return []any{xaAirListToVec(reverse(acc)), vt, nid}
	} else {
		b := xaAirVBlkAt(blks, bi)
		insts := xaAirBlkInsts(b)
		ni := xaAirVNinsts(insts)
		tm := xaAirBlkTerm(b)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "br")) { return xaAirTermArgs(tm) }; return nil }()
		hit := func() any {
			if ((ni >= 3) &&
				(xaListLen(ta) == 3) &&
				alEq(xaAirVOpTag(nth(0, ta)), alSym("var")) &&
				(nth(2, nth(1, ta)) == nil) &&
				(nth(2, nth(2, ta)) == nil)) {
				i0 := xaAirVInstAt(insts, alWrap((ni - 3)))
				i1 := xaAirVInstAt(insts, alWrap((ni - 2)))
				i2 := xaAirVInstAt(insts, alWrap((ni - 1)))
				hv := xaBeWasmGdDst(i0)
				sv := xaBeWasmGdDst(i1)
				c1 := xaBeWasmGdDst(i2)
				a0 := xaAirInstArgs(i0)
				a1 := xaAirInstArgs(i1)
				a2 := xaAirInstArgs(i2)
				b104 := alGet(bmap, nth(1, nth(1, ta)))
				braw := alGet(bmap, nth(1, nth(2, ta)))
				j := func() any {
					if ((!(b104 == nil)) &&
						(!(xaAirBlkTerm(b104) == nil)) &&
						alEqual(alStr(xaAirTermOp(xaAirBlkTerm(b104))), "jump")) {
						return nth(1, alHead(xaAirTermArgs(xaAirBlkTerm(b104))))
					} else {
						return nil
					}
				}()
				if (alTruthy(hv) &&
					alTruthy(sv) &&
					alTruthy(c1) &&
					alTruthy(j) &&
					alEqual(xaAirVOpArg1(nth(0, ta)), c1) &&
					alEqual(alGet(uc, hv), 2) &&
					alEqual(alGet(uc, sv), 1) &&
					alEqual(alGet(uc, c1), 1) &&
					alEqual(alStr(xaAirInstOp(i0)), "l.load") &&
					alEqual(xaAirVOpArg1(nth(0, a0)), "i64") &&
					alEq(xaAirVOpTag(nth(1, a0)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(2, a0)), -5) &&
					alEqual(alStr(xaAirInstOp(i1)), "l.and") &&
					alEqual(xaAirVOpArg1(nth(0, a1)), hv) &&
					alEqual(xaAirVOpArg1(nth(1, a1)), 248) &&
					alEqual(alStr(xaAirInstOp(i2)), "l.eq") &&
					alEqual(xaAirVOpArg1(nth(0, a2)), sv) &&
					alEqual(xaAirVOpArg1(nth(1, a2)), 104) &&
					alTruthy(xaBeWasmDmVeclenArmsP(b104, braw, xaAirVOpArg1(nth(1, a0)), hv, j, uc))) {
					return alCons(xaAirVOpArg1(nth(1, a0)), j)
				} else {
					return nil
				}
			} else {
				return nil
			}
		}()
		if (!(hit == nil)) {
			rv := alCat("__wdm_", alStr(nid))
			return xaBeWasmDmPass2(
				blks,
				alWrap((bi + 1)),
				nb,
				bmap,
				uc,
				alPut(vt, rv, []any{rv, "val", nil}),
				alWrap((nid + 1)),
				alCons(xaBeWasmDmMkBlk(
					b,
					xaBeWasmGdPrefixRev(insts, 0, alWrap((ni - 3)), nil),
					rv,
					"rt_b_vec_len",
					[]any{[]any{alSym("var"), alHead(hit)}},
					alTail(hit),
					nil,
					xaAirTermSrc(tm),
				), acc),
			)
		} else {
			return xaBeWasmDmPass2(blks, alWrap((bi + 1)), nb, bmap, uc, vt, nid, alCons(b, acc))
		}
	}
}

// Apply compact Wasm32 fast/slow diamond outlining across all functions in `fns`.
// local
func xaBeWasmDietDiamondsFns(fns any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		fn := alHead(fns)
		blks0 := xaAirFnBlocks(fn)
		nb := xaAirVNblks(blks0)
		return xaBeWasmDietDiamondsFns(
			alTail(fns),
			alCons(func() any {
				if (nb <= 1) {
					return fn
				} else {
					sc0 := xaBeWasmGdScanBlks(blks0, 0, nb, map[any]any{}, map[any]any{})
					dm0 := xaBeWasmDmScanBlks(blks0, 0, nb, map[any]any{}, map[any]any{})
					vt0 := func() any {
						v := xaAirFnValtbl(fn)
						if (v == nil) {
							return map[any]any{}
						} else {
							return v
						}
					}()
					r1 := xaBeWasmDmPass1(blks0, 0, nb, alHead(sc0), alTail(sc0), alHead(dm0), alTail(dm0), vt0, 0, nil)
					sc1 := xaBeWasmGdScanBlks(nth(0, r1), 0, nb, map[any]any{}, map[any]any{})
					r2 := xaBeWasmDmPass2(nth(0, r1), 0, nb, alHead(sc1), alTail(sc1), nth(1, r1), nth(2, r1), nil)
					return xaAirMkFn(
						xaAirFnName(fn),
						xaAirFnParams(fn),
						xaAirFnRets(fn),
						xaAirFnEffects(fn),
						xaAirFnCaps(fn),
						nth(0, r2),
						nth(1, r2),
						xaAirFnValord(fn),
						xaAirFnBlkidx(fn),
						xaAirFnAttrs(fn),
					)
				}
			}(), acc),
		)
	}
}

// Apply flow-sensitive numeric `(f64 x)` specialization (and `--wasm-compact` diamond/guard/alloc outlining) across `lmod`.
func xaBeWasmSpecF64Mod(lmod any, cmod any, td any) any {
	tt := func() any { if (cmod == nil) { return nil }; return xaCmodTyptbl(cmod) }()
	st0 := func() any { if ((!(tt == nil)) && alTruthy(xaCmodStrictTypesP(cmod))) { return alHead(alTail(tt)) }; return nil }()
	m1 := xaAirMkMod(
		xaAirModName(lmod),
		xaAirModData(lmod),
		xaBeWasmSpecF64Fns(xaAirModFuncs(lmod), cmod, st0, nil),
		xaAirModAttrs(lmod),
	)
	wo := func() any { if (td == nil) { return nil }; return nth(8, td) }()
	if ((!(wo == nil)) && (!(alGet(wo, "compact") == nil))) {
		m2 := xaAirMkMod(
			xaAirModName(m1),
			xaAirModData(m1),
			xaBeWasmDietDiamondsFns(xaAirModFuncs(m1), nil),
			xaAirModAttrs(m1),
		)
		return xaBeWasmDietGuardsMod(m2, xaAirBuildDataMapLoop(xaAirModData(m2), map[any]any{}))
	} else {
		return m1
	}
}

