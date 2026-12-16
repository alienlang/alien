// [Alien pure view (go) | 39 fns, 0 structs | 3 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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

// Build an Alien-S condition expression testing whether C env var `dlbl` equals single ASCII char `ch`.
// local
func xaAirRtW1dZcEnvCh(pv any, ch any) any {
	return []any{
		alSym("and"),
		[]any{alSym("!="), pv, 0},
		[]any{
			alSym("=="),
			[]any{
				alSym("zext"),
				alSym("i64"),
				[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), pv}, 0},
			},
			ch,
		},
		[]any{
			alSym("=="),
			[]any{
				alSym("zext"),
				alSym("i64"),
				[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), pv}, 1},
			},
			0,
		},
	}
}

// Build an Alien-S `getenv` pointer expression for data label `dlbl` (string payload at +14).
// local
func xaAirRtW1dZcGetenv(dlbl any) any {
	return []any{
		alSym("call-ext-raw"),
		"getenv",
		0,
		[]any{alSym("+"), []any{alSym("val->i64"), []any{alSym("data"), dlbl}}, 14},
	}
}

// Lazy thread-safe no-TC hardware capability probes for AEAD (`rt_w1d_aead_hw_flags`) and SHA (`rt_w1d_sha256_hw_flag`).
// local
func xaAirRtW1dZcHwProbes() any {
	envNoAead := xaAirRtW1dZcGetenv("rt_d_aead_no_hw")
	envNoSha := xaAirRtW1dZcGetenv("rt_d_pal_no_sha_ni")
	envA64S2 := xaAirRtW1dZcGetenv("rt_d_a64_sha2")
	shaOffBinds := []any{
		[]any{alSym("p_ns"), alSym("i64"), envNoSha},
		[]any{alSym("p_s2"), alSym("i64"), envA64S2},
		[]any{
			alSym("off1"),
			alSym("i64"),
			[]any{alSym("if"), xaAirRtW1dZcEnvCh(alSym("p_ns"), 49), 1, 0},
		},
		[]any{
			alSym("off2"),
			alSym("i64"),
			[]any{alSym("if"), xaAirRtW1dZcEnvCh(alSym("p_s2"), 48), 1, 0},
		},
	}
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_aead_hw_flags",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("p"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_aead_hw_flags"}}},
					},
					[]any{alSym("f"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("p"), 0}},
				},
				[]any{alSym("if"), []any{alSym("!="), alSym("f"), 0}, []any{alSym("ret"), alSym("f")}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("v"), alSym("i64"), 1}},
					[]any{
						alSym("impl"),
						[]any{alSym("wasm32"), []any{alSym("set!"), alSym("v"), 1}},
						[]any{alSym("windows"), []any{alSym("set!"), alSym("v"), 1}},
						[]any{
							alSym("x86-64-none"),
							[]any{alSym("set!"), alSym("v"), []any{alSym("call"), "rt_aead_hw_probe", 0}},
						},
						[]any{alSym("freestanding"), []any{alSym("set!"), alSym("v"), 1}},
						[]any{
							alSym("static"),
							[]any{alSym("set!"), alSym("v"), []any{alSym("call"), "rt_aead_hw_probe", 0}},
						},
						[]any{
							alSym("apple"),
							[]any{
								alSym("let"),
								[]any{[]any{alSym("p_no"), alSym("i64"), envNoAead}},
								[]any{
									alSym("if"),
									xaAirRtW1dZcEnvCh(alSym("p_no"), 49),
									[]any{alSym("set!"), alSym("v"), 1},
									[]any{
										alSym("set!"),
										alSym("v"),
										[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 67, 1},
									},
								},
							},
						},
						[]any{
							alSym("aarch64"),
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("envp"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_envp"}},
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("envp"), 0},
									[]any{alSym("set!"), alSym("v"), []any{alSym("call"), "rt_aead_hw_probe", 0}},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("p_no"), alSym("i64"), envNoAead}},
										[]any{
											alSym("if"),
											xaAirRtW1dZcEnvCh(alSym("p_no"), 49),
											[]any{alSym("set!"), alSym("v"), 1},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("hw"), alSym("i64"), []any{alSym("call-ext-raw"), "getauxval", 0, 16}}},
												[]any{
													alSym("set!"),
													alSym("v"),
													[]any{
														alSym("call"),
														"rt_aead_hw_probe",
														[]any{alSym("or"), []any{alSym("shl"), alSym("hw"), 1}, 1},
													},
												},
											},
										},
									},
								},
							},
						},
						[]any{
							alSym("x86-64"),
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("envp"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_envp"}},
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("envp"), 0},
									[]any{alSym("set!"), alSym("v"), []any{alSym("call"), "rt_aead_hw_probe", 0}},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("p_no"), alSym("i64"), envNoAead},
											[]any{
												alSym("c0"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("p_no"), 0},
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p_no")}, 0},
													},
													0,
												},
											},
											[]any{
												alSym("c1"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{alSym("and"), []any{alSym(">="), alSym("c0"), 49}, []any{alSym("<="), alSym("c0"), 52}},
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p_no")}, 1},
													},
													1,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("and"), []any{alSym("=="), alSym("c0"), 49}, []any{alSym("=="), alSym("c1"), 0}},
											[]any{alSym("set!"), alSym("v"), 1},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("hw"), alSym("i64"), []any{alSym("call"), "rt_aead_hw_probe", 0}}},
												[]any{
													alSym("if"),
													[]any{alSym("and"), []any{alSym("=="), alSym("c0"), 50}, []any{alSym("=="), alSym("c1"), 0}},
													[]any{alSym("set!"), alSym("v"), []any{alSym("and"), alSym("hw"), -217}},
													[]any{
														alSym("if"),
														[]any{alSym("and"), []any{alSym("=="), alSym("c0"), 51}, []any{alSym("=="), alSym("c1"), 0}},
														[]any{alSym("set!"), alSym("v"), []any{alSym("and"), alSym("hw"), -193}},
														[]any{
															alSym("if"),
															[]any{alSym("and"), []any{alSym("=="), alSym("c0"), 52}, []any{alSym("=="), alSym("c1"), 0}},
															[]any{alSym("set!"), alSym("v"), []any{alSym("and"), alSym("hw"), -129}},
															[]any{alSym("set!"), alSym("v"), alSym("hw")},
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
							alSym("portable"),
							[]any{alSym("set!"), alSym("v"), []any{alSym("call"), "rt_aead_hw_probe", 0}},
						},
					},
					[]any{alSym("store-rel"), alSym("i64"), alSym("p"), 0, alSym("v")},
					[]any{alSym("ret"), alSym("v")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sha256_hw_flag",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("static"),
					[]any{
						alSym("ret"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_sha_ni"}},
							0,
						},
					},
				},
				[]any{alSym("wasm32"), []any{alSym("ret"), 0}},
				[]any{alSym("windows"), []any{alSym("ret"), 0}},
				[]any{alSym("freestanding"), []any{alSym("ret"), 0}},
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("pp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sha_hw_probed"}}},
							},
							[]any{
								alSym("sp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_sha_ni"}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("load-acq"), alSym("i64"), alSym("pp"), 0}, 0},
							[]any{alSym("ret"), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}},
						},
						[]any{
							alSym("let*"),
							xaAppendFast(
								shaOffBinds,
								[]any{
									[]any{
										alSym("v"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("or"), []any{alSym("!="), alSym("off1"), 0}, []any{alSym("!="), alSym("off2"), 0}},
											0,
											1,
										},
									},
								},
							),
							[]any{alSym("store-rel"), alSym("i64"), alSym("sp"), 0, alSym("v")},
							[]any{alSym("store-rel"), alSym("i64"), alSym("pp"), 0, 1},
							[]any{alSym("ret"), alSym("v")},
						},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("pp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sha_hw_probed"}}},
							},
							[]any{
								alSym("sp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_sha_ni"}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("load-acq"), alSym("i64"), alSym("pp"), 0}, 0},
							[]any{alSym("ret"), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("envp"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_envp"}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("envp"), 0},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("cur"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("sp"), 0}}},
									[]any{alSym("store-rel"), alSym("i64"), alSym("pp"), 0, 1},
									[]any{alSym("ret"), alSym("cur")},
								},
							},
							[]any{
								alSym("let*"),
								xaAppendFast(shaOffBinds, []any{[]any{alSym("v"), alSym("i64"), 0}}),
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym("=="), alSym("off1"), 0}, []any{alSym("=="), alSym("off2"), 0}},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("hw"), alSym("i64"), []any{alSym("call-ext-raw"), "getauxval", 0, 16}}},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), alSym("hw"), 64}, 0},
											[]any{
												alSym("set!"),
												alSym("v"),
												[]any{alSym("if"), []any{alSym("!="), []any{alSym("and"), alSym("hw"), 32}, 0}, 1, 2},
											},
										},
									},
								},
								[]any{alSym("store-rel"), alSym("i64"), alSym("sp"), 0, alSym("v")},
								[]any{alSym("store-rel"), alSym("i64"), alSym("pp"), 0, 1},
								[]any{alSym("ret"), alSym("v")},
							},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_sha_ni"}},
							0,
						},
					},
				},
			},
		},
	}
}

// Apple arm64 AEAD HW leaf stubs: mandatory ARMv8.0-Crypto AES/PMULL/NEON leaves use `a64-aead-hw` replacement.
func xaAirRtW1dAeadAppleStubs() any {
	return xaAirRtW1dAeadStubsFor(alSym("apple"))
}

// Build `rt_zc_aead_check_seal` (`open-p = nil`) or `rt_zc_aead_check_open` (`open-p = t`), reading `args[0..95]` once.
// local
func xaAirRtW1dZcAeadCheckOne(openP any) any {
	binds := xaAppendFast(
		[]any{
			[]any{alSym("kp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 0}},
			[]any{alSym("klen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 8}},
			[]any{alSym("np"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 16}},
			[]any{alSym("nlen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 24}},
			[]any{alSym("ap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 32}},
			[]any{alSym("alen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 40}},
			[]any{alSym("sp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 48}},
			[]any{alSym("slen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 56}},
		},
		func() any {
			if alTruthy(openP) {
				return []any{
					[]any{alSym("tp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 64}},
					[]any{alSym("tlen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 72}},
					[]any{alSym("dp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 80}},
					[]any{alSym("dcap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 88}},
				}
			} else {
				return []any{
					[]any{alSym("dp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 64}},
					[]any{alSym("dcap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 72}},
					[]any{alSym("tp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 80}},
					[]any{alSym("tlen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 88}},
				}
			}
		}(),
	)
	ovls := xaAppendFast(
		[]any{
			[]any{
				alSym("!="),
				[]any{alSym("call"), "rt_zc_overlaps", alSym("dp"), alSym("slen"), alSym("kp"), alSym("klen")},
				0,
			},
			[]any{
				alSym("!="),
				[]any{alSym("call"), "rt_zc_overlaps", alSym("dp"), alSym("slen"), alSym("np"), 12},
				0,
			},
			[]any{
				alSym("!="),
				[]any{alSym("call"), "rt_zc_overlaps", alSym("dp"), alSym("slen"), alSym("ap"), alSym("alen")},
				0,
			},
			[]any{
				alSym("!="),
				[]any{alSym("call"), "rt_zc_overlaps", alSym("dp"), alSym("slen"), alSym("tp"), 16},
				0,
			},
		},
		func() any {
			if alTruthy(openP) {
				return nil
			} else {
				return []any{
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_overlaps", alSym("tp"), 16, alSym("sp"), alSym("slen")},
						0,
					},
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_overlaps", alSym("tp"), 16, alSym("kp"), alSym("klen")},
						0,
					},
					[]any{alSym("!="), []any{alSym("call"), "rt_zc_overlaps", alSym("tp"), 16, alSym("np"), 12}, 0},
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_overlaps", alSym("tp"), 16, alSym("ap"), alSym("alen")},
						0,
					},
				}
			}
		}(),
	)
	return []any{
		alSym("routine"),
		func() any { if alTruthy(openP) { return "rt_zc_aead_check_open" }; return "rt_zc_aead_check_seal" }(),
		[]any{
			[]any{alSym("args"), alSym("ptr")},
			[]any{alSym("req_klen"), alSym("i64")},
			[]any{alSym("ctx"), alSym("ptr")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
		[]any{
			alSym("if"),
			[]any{alSym("=="), []any{alSym("ptr->i64"), alSym("args")}, 0},
			[]any{alSym("ret"), -1},
		},
		[]any{
			alSym("let*"),
			binds,
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), alSym("klen"), alSym("req_klen")},
					[]any{alSym("!="), alSym("nlen"), 12},
					[]any{alSym("!="), alSym("tlen"), 16},
				},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("call"), "rt_zc_span_bad", alSym("kp"), alSym("klen"), 32, 1}, 0},
					[]any{alSym("!="), []any{alSym("call"), "rt_zc_span_bad", alSym("np"), alSym("nlen"), 12, 1}, 0},
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_span_bad", alSym("ap"), alSym("alen"), 1073741824, 0},
						0,
					},
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_span_bad", alSym("sp"), alSym("slen"), 1073741824, 0},
						0,
					},
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_span_bad", alSym("dp"), alSym("dcap"), 1073741824, 0},
						0,
					},
					[]any{alSym("<"), alSym("dcap"), alSym("slen")},
					[]any{alSym("!="), []any{alSym("call"), "rt_zc_span_bad", alSym("tp"), alSym("tlen"), 16, 1}, 0},
				},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_zc_partial_overlaps",
						alSym("dp"),
						alSym("slen"),
						alSym("sp"),
						alSym("slen"),
					},
					0,
				},
				[]any{alSym("ret"), -1},
			},
			[]any{alSym("if"), alCons(alSym("or"), ovls), []any{alSym("ret"), -1}},
			[]any{alSym("store"), alSym("i64"), alSym("ctx"), 0, alSym("kp")},
			[]any{alSym("store"), alSym("i64"), alSym("ctx"), 8, alSym("np")},
			[]any{alSym("store"), alSym("i64"), alSym("ctx"), 16, alSym("ap")},
			[]any{alSym("store"), alSym("i64"), alSym("ctx"), 24, alSym("alen")},
			[]any{alSym("store"), alSym("i64"), alSym("ctx"), 32, alSym("sp")},
			[]any{alSym("store"), alSym("i64"), alSym("ctx"), 40, alSym("slen")},
			[]any{alSym("store"), alSym("i64"), alSym("ctx"), 48, alSym("dp")},
			[]any{alSym("store"), alSym("i64"), alSym("ctx"), 56, alSym("tp")},
			[]any{alSym("ret"), 0},
		},
	}
}

// Validation, TBI-normalized overlap, and DSE-immune zeroing helpers for borrowed-buffer zero-copy crypto kernels.
// local
func xaAirRtW1dZcHelpers() any {
	return xaAppendFast(
		[]any{
			[]any{
				alSym("routine"),
				"rt_zc_span_bad",
				[]any{[]any{alSym("$x7"), alSym("p"), alSym("n"), alSym("max_n"), alSym("req_nonnull")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
				[]any{
					alSym("$x14"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("n"), 0},
						[]any{alSym(">"), alSym("n"), alSym("max_n")},
					},
					1,
				},
				[]any{
					alSym("impl"),
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("$x9"),
							[]any{alSym("pn"), []any{alSym("and"), alSym("p"), 72057594037927935}},
							[]any{
								alSym("$x14"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("pn"), 0},
									[]any{
										alSym("or"),
										[]any{alSym("!="), alSym("req_nonnull"), 0},
										[]any{alSym(">"), alSym("n"), 0},
									},
								},
								1,
							},
							[]any{
								alSym("$x14"),
								[]any{
									alSym("and"),
									[]any{alSym(">"), alSym("n"), 0},
									[]any{
										alSym("or"),
										[]any{alSym("u<"), []any{alSym("+"), alSym("pn"), alSym("n")}, alSym("pn")},
										[]any{alSym("u>"), []any{alSym("+"), alSym("pn"), alSym("n")}, 72057594037927935},
									},
								},
								1,
							},
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("$x14"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("p"), 0},
								[]any{
									alSym("or"),
									[]any{alSym("!="), alSym("req_nonnull"), 0},
									[]any{alSym(">"), alSym("n"), 0},
								},
							},
							1,
						},
						[]any{
							alSym("$x14"),
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("n"), 0},
								[]any{alSym("u<"), []any{alSym("+"), alSym("p"), alSym("n")}, alSym("p")},
							},
							1,
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_zc_overlaps",
				[]any{[]any{alSym("$x7"), alSym("a"), alSym("alen"), alSym("b"), alSym("blen")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
				[]any{
					alSym("impl"),
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("$x9"),
							[]any{
								alSym("an"),
								[]any{alSym("and"), alSym("a"), 72057594037927935},
								alSym("bn"),
								[]any{alSym("and"), alSym("b"), 72057594037927935},
							},
							[]any{
								alSym("$x14"),
								[]any{
									alSym("and"),
									[]any{alSym(">"), alSym("alen"), 0},
									[]any{alSym(">"), alSym("blen"), 0},
									[]any{alSym("u<"), alSym("an"), []any{alSym("+"), alSym("bn"), alSym("blen")}},
									[]any{alSym("u<"), alSym("bn"), []any{alSym("+"), alSym("an"), alSym("alen")}},
								},
								1,
							},
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("$x14"),
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("alen"), 0},
								[]any{alSym(">"), alSym("blen"), 0},
								[]any{alSym("u<"), alSym("a"), []any{alSym("+"), alSym("b"), alSym("blen")}},
								[]any{alSym("u<"), alSym("b"), []any{alSym("+"), alSym("a"), alSym("alen")}},
							},
							1,
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_zc_partial_overlaps",
				[]any{[]any{alSym("$x7"), alSym("a"), alSym("alen"), alSym("b"), alSym("blen")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
				[]any{
					alSym("impl"),
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("$x9"),
							[]any{
								alSym("an"),
								[]any{alSym("and"), alSym("a"), 72057594037927935},
								alSym("bn"),
								[]any{alSym("and"), alSym("b"), 72057594037927935},
							},
							[]any{
								alSym("$x14"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("an"), alSym("bn")},
									[]any{alSym(">"), alSym("alen"), 0},
									[]any{alSym(">"), alSym("blen"), 0},
									[]any{alSym("u<"), alSym("an"), []any{alSym("+"), alSym("bn"), alSym("blen")}},
									[]any{alSym("u<"), alSym("bn"), []any{alSym("+"), alSym("an"), alSym("alen")}},
								},
								1,
							},
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("$x14"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("a"), alSym("b")},
								[]any{alSym(">"), alSym("alen"), 0},
								[]any{alSym(">"), alSym("blen"), 0},
								[]any{alSym("u<"), alSym("a"), []any{alSym("+"), alSym("b"), alSym("blen")}},
								[]any{alSym("u<"), alSym("b"), []any{alSym("+"), alSym("a"), alSym("alen")}},
							},
							1,
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_zc_zero_bytes",
				[]any{[]any{alSym("$x7"), alSym("p"), alSym("n")}},
				alSym("->"),
				nil,
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc"), alSym("noinline")},
				[]any{alSym("if"), []any{alSym("<="), alSym("n"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("impl"),
					[]any{
						alSym("aarch64"),
						[]any{alSym("$x13"), []any{alSym("and"), alSym("p"), 72057594037927935}, []any{alSym("ret")}},
					},
					[]any{alSym("portable"), []any{alSym("$x13"), alSym("p"), []any{alSym("ret")}}},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("i"), 0},
					[]any{
						alSym("while"),
						[]any{
							alSym("and"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{alSym("!="), []any{alSym("and"), []any{alSym("+"), alSym("p"), alSym("i")}, 7}, 0},
						},
						[]any{
							alSym("store-rel"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), alSym("i")}},
							0,
							[]any{alSym("trunc"), alSym("i8"), 0},
						},
						[]any{alSym("$x23"), alSym("i"), 1},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("n")},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), alSym("i")}},
							0,
							0,
						},
						[]any{alSym("$x23"), alSym("i"), 8},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("store-rel"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), alSym("i")}},
							0,
							[]any{alSym("trunc"), alSym("i8"), 0},
						},
						[]any{alSym("$x23"), alSym("i"), 1},
					},
				},
				[]any{alSym("fence")},
			},
		},
		[]any{xaAirRtW1dZcAeadCheckOne(nil), xaAirRtW1dZcAeadCheckOne(true)},
	)
}

// Build `rt_zc_aes_gcm_open_k` (`nc = nil`) or `rt_zc_aes_gcm_open_noclobb_k` (`nc = t`) from one AST template.
// local
func xaAirRtW1dZcGcmOpenKOne(nm any, nc any) any {
	return []any{
		alSym("routine"),
		nm,
		[]any{
			[]any{alSym("args"), alSym("ptr")},
			[]any{alSym("klen"), alSym("i64")},
			[]any{alSym("nr"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 112}}},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{alSym("call"), "rt_zc_aead_check_open", alSym("args"), alSym("klen"), alSym("ctx")},
					0,
				},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("slen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 40}},
					[]any{alSym("dp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 48}},
					[]any{alSym("fl"), alSym("i64"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("ctx"),
					64,
					func() any { if alTruthy(nc) { return 2 }; return 1 }(),
				},
				[]any{alSym("store"), alSym("i64"), alSym("ctx"), 72, alSym("fl")},
				[]any{alSym("store"), alSym("i64"), alSym("ctx"), 80, 12},
				[]any{alSym("store"), alSym("i64"), alSym("ctx"), 88, 0},
				[]any{alSym("store"), alSym("i64"), alSym("ctx"), 96, 0},
				[]any{alSym("store"), alSym("i64"), alSym("ctx"), 104, 0},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 2}, 0},
					func() any {
						if alTruthy(nc) {
							return []any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ok"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("nr"), 14},
											[]any{alSym("call"), "rt_aead_aes256_gcm_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
											[]any{alSym("call"), "rt_aead_aes128_gcm_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
										},
									},
								},
								[]any{
									alSym("ret"),
									[]any{alSym("select"), []any{alSym("=="), alSym("ok"), 1}, alSym("slen"), -2},
								},
							}
						} else {
							return []any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ok"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("nr"), 14},
											[]any{alSym("call"), "rt_aead_aes256_gcm_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
											[]any{alSym("call"), "rt_aead_aes128_gcm_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
										},
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("ok"), 1}, []any{alSym("ret"), alSym("slen")}},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("slen"), 0},
									[]any{alSym("call-void"), "rt_zc_zero_bytes", alSym("dp"), alSym("slen")},
								},
								[]any{alSym("ret"), -2},
							}
						}
					}(),
					[]any{
						alSym("ret"),
						[]any{
							alSym("select"),
							[]any{alSym("=="), []any{alSym("call"), "rt_w1d_aes_gcm_sw", alSym("ctx"), alSym("nr")}, 1},
							alSym("slen"),
							-2,
						},
					},
				},
			},
		},
	}
}

// Build `rt_zc_chacha20_poly1305_open_ctx` (`nc = nil`) or `rt_zc_chacha20_poly1305_open_noclobb_ctx` (`nc = t`).
// local
func xaAirRtW1dZcCcOpenOne(nm any, nc any) any {
	return []any{
		alSym("routine"),
		nm,
		[]any{[]any{alSym("args"), alSym("ptr")}},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 88}}},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{alSym("call"), "rt_zc_aead_check_open", alSym("args"), 32, alSym("ctx")},
					0,
				},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("slen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 40}},
					[]any{alSym("dp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 48}},
					[]any{alSym("fl"), alSym("i64"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 68}, 0},
					func() any {
						if alTruthy(nc) {
							return []any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), alSym("ctx"), 80, alSym("fl")},
								[]any{
									alSym("ret"),
									[]any{
										alSym("select"),
										[]any{alSym("=="), []any{alSym("call"), "rt_zc_cc_aead_hw", alSym("ctx"), 1}, 1},
										alSym("slen"),
										-2,
									},
								},
							}
						} else {
							return []any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), alSym("ctx"), 80, alSym("fl")},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("call"), "rt_zc_cc_aead_hw", alSym("ctx"), 1}, 1},
									[]any{alSym("ret"), alSym("slen")},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("slen"), 0},
									[]any{alSym("call-void"), "rt_zc_zero_bytes", alSym("dp"), alSym("slen")},
								},
								[]any{alSym("ret"), -2},
							}
						}
					}(),
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("rc"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_zc_cc_open_sw_inner",
								alSym("ctx"),
								alSym("slen"),
								alSym("dp"),
								func() any { if alTruthy(nc) { return 1 }; return 0 }(),
							},
						},
					},
					[]any{alSym("call-void"), "rt_w1d_aes_scrub_stack"},
					[]any{alSym("ret"), alSym("rc")},
				},
			},
		},
	}
}

// Build a 1-arg `((args ptr)) -> (i64)` tailcall wrapper `(tailcall tgt args a b)`.
// local
func xaAirRtW1dZcTcArgs(nm any, tgt any, a any, b any) any {
	return []any{
		alSym("routine"),
		nm,
		[]any{[]any{alSym("args"), alSym("ptr")}},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
		[]any{alSym("tailcall"), tgt, alSym("args"), a, b},
	}
}

// Build a 1-arg `((ctxp i64)) -> (i64)` wipe wrapper `(tailcall "rt_zc_ctx_wipe_k" ctxp csz)`.
// local
func xaAirRtW1dZcTcWipe(nm any, csz any) any {
	return []any{
		alSym("routine"),
		nm,
		[]any{[]any{alSym("ctxp"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
		[]any{alSym("tailcall"), "rt_zc_ctx_wipe_k", alSym("ctxp"), csz},
	}
}

// Build a 6-arg one-shot AES-128/256-ECB block wrapper enforcing `klen == want_klen` with zero TC arg spills.
// local
func xaAirRtW1dZcEcbBlkOne(nm any, wantKlen any) any {
	return []any{
		alSym("routine"),
		nm,
		[]any{
			[]any{alSym("kp"), alSym("i64")},
			[]any{alSym("klen"), alSym("i64")},
			[]any{alSym("ip"), alSym("i64")},
			[]any{alSym("ilen"), alSym("i64")},
			[]any{alSym("op"), alSym("i64")},
			[]any{alSym("ocap"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
		[]any{alSym("if"), []any{alSym("!="), alSym("klen"), wantKlen}, []any{alSym("ret"), -1}},
		[]any{
			alSym("tailcall"),
			"rt_zc_aes_ecb_block_k",
			alSym("kp"),
			wantKlen,
			alSym("ip"),
			alSym("ilen"),
			alSym("op"),
			alSym("ocap"),
		},
	}
}

// Borrowed-buffer zero-copy AES-128/256-GCM, ChaCha20-Poly1305, SHA-256, HMAC-SHA256, and one-shot AES-ECB kernels.
// local
func xaAirRtW1dZcKernels() any {
	return xaAppendFast([]any{
		[]any{
			alSym("routine"),
			"rt_zc_aes_gcm_seal_k",
			[]any{[]any{alSym("args"), alSym("ptr")}, []any{alSym("$x7"), alSym("klen"), alSym("nr")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 112}}},
				[]any{
					alSym("$x14"),
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_aead_check_seal", alSym("args"), alSym("klen"), alSym("ctx")},
						0,
					},
					-1,
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("slen"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 40}},
					[]any{alSym("$x3"), alSym("ctx"), 64, 0, 80, 12, 88, 0, 96, 0, 104, 0},
					[]any{
						alSym("ret"),
						[]any{
							alSym("select"),
							[]any{
								alSym("=="),
								[]any{alSym("call"), "rt_w1d_aes_gcm_dispatch", alSym("ctx"), alSym("nr")},
								1,
							},
							alSym("slen"),
							-1,
						},
					},
				},
			},
		},
		xaAirRtW1dZcGcmOpenKOne("rt_zc_aes_gcm_open_k", nil),
		xaAirRtW1dZcGcmOpenKOne("rt_zc_aes_gcm_open_noclobb_k", true),
		xaAirRtW1dZcTcArgs("rt_zc_aes128_gcm_seal_ctx", "rt_zc_aes_gcm_seal_k", 16, 10),
		xaAirRtW1dZcTcArgs("rt_zc_aes128_gcm_open_ctx", "rt_zc_aes_gcm_open_k", 16, 10),
		xaAirRtW1dZcTcArgs("rt_zc_aes128_gcm_open_noclobb_ctx", "rt_zc_aes_gcm_open_noclobb_k", 16, 10),
		xaAirRtW1dZcTcArgs("rt_zc_aes256_gcm_seal_ctx", "rt_zc_aes_gcm_seal_k", 32, 14),
		xaAirRtW1dZcTcArgs("rt_zc_aes256_gcm_open_ctx", "rt_zc_aes_gcm_open_k", 32, 14),
		xaAirRtW1dZcTcArgs("rt_zc_aes256_gcm_open_noclobb_ctx", "rt_zc_aes_gcm_open_noclobb_k", 32, 14),
		[]any{
			alSym("routine"),
			"rt_zc_cc_aead_hw",
			[]any{[]any{alSym("ctx"), alSym("ptr")}, []any{alSym("isdec"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{alSym("$x3"), alSym("ctx"), 64, alSym("isdec"), 72, 0},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("fl"),
					[]any{alSym("load"), alSym("i64"), alSym("ctx"), 80},
					alSym("ilen"),
					[]any{alSym("load"), alSym("i64"), alSym("ctx"), 40},
					alSym("rc"),
					-1,
				},
				[]any{
					alSym("$x15"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 16}, 0},
						[]any{alSym(">"), alSym("ilen"), 512},
					},
					alSym("rc"),
					[]any{alSym("call"), "rt_aead_chacha20_avx512", []any{alSym("ptr->i64"), alSym("ctx")}},
				},
				[]any{
					alSym("$x15"),
					[]any{alSym("<"), alSym("rc"), 0},
					alSym("rc"),
					[]any{alSym("call"), "rt_aead_chacha20_avx2", []any{alSym("ptr->i64"), alSym("ctx")}},
				},
				[]any{alSym("ret"), alSym("rc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_zc_cc_seal_sw_inner",
			[]any{[]any{alSym("ctx"), alSym("ptr")}, []any{alSym("slen"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc"), alSym("noinline")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("otk"), alSym("ptr"), []any{alSym("alloca"), 64}},
					[]any{
						alSym("$x2"),
						alSym("kp"),
						[]any{alSym("load"), alSym("i64"), alSym("ctx"), 0},
						alSym("np"),
						[]any{alSym("load"), alSym("i64"), alSym("ctx"), 8},
						alSym("dp"),
						[]any{alSym("load"), alSym("i64"), alSym("ctx"), 48},
					},
				},
				[]any{alSym("call-void"), "rt_w1d_chacha20_block_sw", alSym("kp"), alSym("np"), 0, alSym("otk")},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("slen"), 0},
					[]any{
						alSym("call-void"),
						"rt_w1d_chacha20_xor_sw",
						alSym("kp"),
						alSym("np"),
						1,
						[]any{alSym("load"), alSym("i64"), alSym("ctx"), 32},
						alSym("slen"),
						alSym("dp"),
					},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_poly1305_aead",
					alSym("otk"),
					[]any{alSym("load"), alSym("i64"), alSym("ctx"), 16},
					[]any{alSym("load"), alSym("i64"), alSym("ctx"), 24},
					alSym("dp"),
					alSym("slen"),
					[]any{alSym("load"), alSym("i64"), alSym("ctx"), 56},
				},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("otk"), 64},
				[]any{alSym("ret"), alSym("slen")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_zc_cc_open_sw_inner",
			[]any{
				[]any{alSym("ctx"), alSym("ptr")},
				[]any{alSym("$x7"), alSym("slen"), alSym("dp"), alSym("nc")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc"), alSym("noinline")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("otk"), alSym("ptr"), []any{alSym("alloca"), 64}},
					[]any{alSym("ctag"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{
						alSym("$x2"),
						alSym("kp"),
						[]any{alSym("load"), alSym("i64"), alSym("ctx"), 0},
						alSym("np"),
						[]any{alSym("load"), alSym("i64"), alSym("ctx"), 8},
						alSym("sp"),
						[]any{alSym("load"), alSym("i64"), alSym("ctx"), 32},
					},
				},
				[]any{alSym("call-void"), "rt_w1d_chacha20_block_sw", alSym("kp"), alSym("np"), 0, alSym("otk")},
				[]any{
					alSym("call-void"),
					"rt_w1d_poly1305_aead",
					alSym("otk"),
					[]any{alSym("load"), alSym("i64"), alSym("ctx"), 16},
					[]any{alSym("load"), alSym("i64"), alSym("ctx"), 24},
					alSym("sp"),
					alSym("slen"),
					[]any{alSym("ptr->i64"), alSym("ctag")},
				},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("otk"), 64},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("ok"),
						[]any{
							alSym("call"),
							"rt_w1d_aead_tag_eq",
							[]any{alSym("ptr->i64"), alSym("ctag")},
							[]any{alSym("load"), alSym("i64"), alSym("ctx"), 56},
						},
						alSym("mode"),
						[]any{
							alSym("$x12"),
							alSym("nc"),
							[]any{alSym("-"), 1, []any{alSym("shl"), alSym("ok"), 1}},
							[]any{alSym("-"), 0, alSym("ok")},
						},
					},
					[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("ctag"), 16},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("slen"), 0},
						[]any{
							alSym("call-void"),
							"rt_w1d_chacha20_xor_open_sw",
							alSym("kp"),
							alSym("np"),
							alSym("sp"),
							alSym("slen"),
							alSym("dp"),
							alSym("mode"),
						},
					},
					[]any{
						alSym("ret"),
						[]any{alSym("select"), []any{alSym("=="), alSym("ok"), 1}, alSym("slen"), -2},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_zc_chacha20_poly1305_seal_ctx",
			[]any{[]any{alSym("args"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 88}}},
				[]any{
					alSym("$x14"),
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_aead_check_seal", alSym("args"), 32, alSym("ctx")},
						0,
					},
					-1,
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("slen"),
						[]any{alSym("load"), alSym("i64"), alSym("ctx"), 40},
						alSym("fl"),
						[]any{alSym("call"), "rt_w1d_aead_hw_flags"},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 68}, 0},
						[]any{alSym("store"), alSym("i64"), alSym("ctx"), 80, alSym("fl")},
						[]any{
							alSym("ret"),
							[]any{
								alSym("select"),
								[]any{alSym("=="), []any{alSym("call"), "rt_zc_cc_aead_hw", alSym("ctx"), 0}, 1},
								alSym("slen"),
								-1,
							},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("rc"), []any{alSym("call"), "rt_zc_cc_seal_sw_inner", alSym("ctx"), alSym("slen")}},
						[]any{alSym("call-void"), "rt_w1d_aes_scrub_stack"},
						[]any{alSym("ret"), alSym("rc")},
					},
				},
			},
		},
		xaAirRtW1dZcCcOpenOne("rt_zc_chacha20_poly1305_open_ctx", nil),
		xaAirRtW1dZcCcOpenOne("rt_zc_chacha20_poly1305_open_noclobb_ctx", true),
		[]any{
			alSym("routine"),
			"rt_zc_sha256_raw",
			[]any{[]any{alSym("$x7"), alSym("mp"), alSym("mlen"), alSym("op"), alSym("ocap")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("$x14"),
				[]any{
					alSym("or"),
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_span_bad", alSym("mp"), alSym("mlen"), 1073741824, 0},
						0,
					},
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_span_bad", alSym("op"), alSym("ocap"), 1073741824, 1},
						0,
					},
					[]any{alSym("<"), alSym("ocap"), 32},
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_partial_overlaps", alSym("op"), 32, alSym("mp"), alSym("mlen")},
						0,
					},
				},
				-1,
			},
			[]any{alSym("call-void"), "rt_sha256_raw", alSym("mp"), alSym("mlen"), alSym("op")},
			[]any{alSym("ret"), 32},
		},
		[]any{
			alSym("routine"),
			"rt_zc_hmac_sha256_raw",
			[]any{
				[]any{
					alSym("$x7"),
					alSym("kp"),
					alSym("klen"),
					alSym("mp"),
					alSym("mlen"),
					alSym("op"),
					alSym("ocap"),
				},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("$x14"),
				[]any{
					alSym("or"),
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_span_bad", alSym("kp"), alSym("klen"), 1073741824, 0},
						0,
					},
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_span_bad", alSym("mp"), alSym("mlen"), 1073741824, 0},
						0,
					},
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_span_bad", alSym("op"), alSym("ocap"), 1073741824, 1},
						0,
					},
					[]any{alSym("<"), alSym("ocap"), 32},
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_partial_overlaps", alSym("op"), 32, alSym("mp"), alSym("mlen")},
						0,
					},
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_overlaps", alSym("op"), 32, alSym("kp"), alSym("klen")},
						0,
					},
				},
				-1,
			},
			[]any{
				alSym("call-void"),
				"rt_hmac_sha256_raw",
				alSym("kp"),
				alSym("klen"),
				alSym("mp"),
				alSym("mlen"),
				alSym("op"),
			},
			[]any{alSym("ret"), 32},
		},
		[]any{
			alSym("routine"),
			"rt_zc_hmac_sha256_trunc_raw",
			[]any{
				[]any{
					alSym("$x7"),
					alSym("kp"),
					alSym("klen"),
					alSym("mp"),
					alSym("mlen"),
					alSym("op"),
					alSym("olen"),
				},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("$x14"),
				[]any{
					alSym("or"),
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_span_bad", alSym("kp"), alSym("klen"), 1073741824, 0},
						0,
					},
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_span_bad", alSym("mp"), alSym("mlen"), 1073741824, 0},
						0,
					},
					[]any{alSym("<"), alSym("olen"), 1},
					[]any{alSym(">"), alSym("olen"), 32},
					[]any{alSym("!="), []any{alSym("call"), "rt_zc_span_bad", alSym("op"), alSym("olen"), 32, 1}, 0},
					[]any{
						alSym("!="),
						[]any{
							alSym("call"),
							"rt_zc_partial_overlaps",
							alSym("op"),
							alSym("olen"),
							alSym("mp"),
							alSym("mlen"),
						},
						0,
					},
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_overlaps", alSym("op"), alSym("olen"), alSym("kp"), alSym("klen")},
						0,
					},
				},
				-1,
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("olen"), 32},
				[]any{
					alSym("call-void"),
					"rt_hmac_sha256_raw",
					alSym("kp"),
					alSym("klen"),
					alSym("mp"),
					alSym("mlen"),
					alSym("op"),
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("tmp"), alSym("ptr"), []any{alSym("alloca"), 32}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("call-void"),
						"rt_hmac_sha256_raw",
						alSym("kp"),
						alSym("klen"),
						alSym("mp"),
						alSym("mlen"),
						[]any{alSym("ptr->i64"), alSym("tmp")},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("olen")},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("op"), alSym("i")}},
							0,
							[]any{alSym("load"), alSym("i8"), alSym("tmp"), []any{alSym("and"), alSym("i"), 31}},
						},
						[]any{alSym("$x23"), alSym("i"), 1},
					},
					[]any{alSym("store-rel"), alSym("i64"), alSym("tmp"), 0, 0},
					[]any{alSym("store-rel"), alSym("i64"), alSym("tmp"), 8, 0},
					[]any{alSym("store-rel"), alSym("i64"), alSym("tmp"), 16, 0},
					[]any{alSym("store-rel"), alSym("i64"), alSym("tmp"), 24, 0},
					[]any{alSym("fence")},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("call"), "rt_w1d_sha256_hw_flag"}, 0},
				[]any{alSym("call-void"), "rt_w1d_aes_scrub_stack"},
			},
			[]any{alSym("ret"), alSym("olen")},
		},
		[]any{
			alSym("routine"),
			"rt_zc_aes_ecb_block_k",
			[]any{
				[]any{
					alSym("$x7"),
					alSym("kp"),
					alSym("klen"),
					alSym("ip"),
					alSym("ilen"),
					alSym("op"),
					alSym("ocap"),
				},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("$x14"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), alSym("ilen"), 16},
					[]any{alSym("<"), alSym("ocap"), 16},
					[]any{alSym(">"), alSym("ocap"), 1073741824},
					[]any{alSym("!="), []any{alSym("call"), "rt_zc_span_bad", alSym("kp"), alSym("klen"), 32, 1}, 0},
					[]any{alSym("!="), []any{alSym("call"), "rt_zc_span_bad", alSym("ip"), 16, 16, 1}, 0},
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_span_bad", alSym("op"), alSym("ocap"), 1073741824, 1},
						0,
					},
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_partial_overlaps", alSym("op"), 16, alSym("ip"), 16},
						0,
					},
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_overlaps", alSym("op"), 16, alSym("kp"), alSym("klen")},
						0,
					},
				},
				-1,
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("fl"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}},
				[]any{
					alSym("$x12"),
					[]any{alSym("and"), alSym("fl"), 2},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ectx"), alSym("ptr"), []any{alSym("alloca"), 40}}},
						[]any{
							alSym("$x3"),
							alSym("ectx"),
							0,
							alSym("kp"),
							8,
							alSym("ip"),
							16,
							alSym("op"),
							24,
							0,
							32,
							0,
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("klen"), 16},
							[]any{alSym("call"), "rt_aead_aes128_ecb_hw", []any{alSym("ptr->i64"), alSym("ectx")}},
							[]any{alSym("call"), "rt_aead_aes256_ecb_hw", []any{alSym("ptr->i64"), alSym("ectx")}},
						},
						[]any{alSym("ret"), 16},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("rk"), alSym("ptr"), []any{alSym("alloca"), 240}}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("klen"), 16},
						[]any{alSym("call-void"), "rt_w1d_aes128_expand_sw", alSym("kp"), alSym("rk")},
						[]any{alSym("call-void"), "rt_w1d_aes256_expand_sw", alSym("kp"), alSym("rk")},
					},
					[]any{
						alSym("call-void"),
						"rt_w1d_aes_enc_sw",
						alSym("rk"),
						[]any{alSym("if"), []any{alSym("=="), alSym("klen"), 16}, 10, 14},
						alSym("ip"),
						alSym("op"),
					},
					[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("rk"), 240},
					[]any{alSym("call-void"), "rt_w1d_aes_scrub_stack"},
					[]any{alSym("ret"), 16},
				},
			},
		},
	}, []any{
		xaAirRtW1dZcEcbBlkOne("rt_zc_aes128_ecb_block_raw", 16),
		xaAirRtW1dZcEcbBlkOne("rt_zc_aes256_ecb_block_raw", 32),
	})
}

// Build `rt_b_bytes_chacha20_block` (`xor-p = nil`) or `rt_b_bytes_chacha20_xor` (`xor-p = t`) onto header `hdr`.
// local
func xaAirRtW1dZcCcBOne(hdr any, xorP any) any {
	body := func() any {
		if alTruthy(xorP) {
			return []any{
				alSym("let"),
				[]any{
					[]any{alSym("ctr"), alSym("i64"), []any{alSym("sar"), alSym("wc"), 3}},
					[]any{
						alSym("dlen"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wd"), 2}},
							8,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("ctr"), 0},
						[]any{alSym(">"), alSym("ctr"), 4294967295},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_cc_bad_ctr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym(">"), alSym("dlen"), 0},
						[]any{
							alSym(">"),
							[]any{
								alSym("+"),
								alSym("ctr"),
								[]any{alSym("+"), []any{alSym("shr"), []any{alSym("-"), alSym("dlen"), 1}, 6}, 1},
							},
							4294967296,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_cc_ctr_ovf"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), 1, []any{alSym("shr"), alSym("dlen"), 4}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("dlen"), 0},
					[]any{alSym("ret"), []any{alSym("call"), "rt_str_alloc", 0}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc_any", alSym("dlen")}},
						[]any{
							alSym("kp"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2}, 16},
						},
						[]any{
							alSym("np"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nonce")}, 2}, 16},
						},
						[]any{
							alSym("dp"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("data")}, 2}, 16},
						},
						[]any{
							alSym("op"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
						},
						[]any{alSym("fl"), alSym("i64"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 102}, 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 56}}},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 0, alSym("kp")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 8, alSym("np")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 16, alSym("ctr")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 24, alSym("dp")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 32, alSym("dlen")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 40, alSym("op")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 48, alSym("fl")},
							[]any{alSym("call"), "rt_aead_chacha20_xor_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("call-void"),
								"rt_w1d_chacha20_xor_sw",
								alSym("kp"),
								alSym("np"),
								alSym("ctr"),
								alSym("dp"),
								alSym("dlen"),
								alSym("op"),
							},
							[]any{alSym("call-void"), "rt_w1d_aes_scrub_stack"},
						},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			}
		} else {
			return []any{
				alSym("let"),
				[]any{[]any{alSym("ctr"), alSym("i64"), []any{alSym("sar"), alSym("wc"), 3}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("ctr"), 0},
						[]any{alSym(">"), alSym("ctr"), 4294967295},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_cc_bad_ctr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("call-void"), "rt_w1d_sb_charge", 4},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 64}},
						[]any{
							alSym("kp"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2}, 16},
						},
						[]any{
							alSym("np"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nonce")}, 2}, 16},
						},
						[]any{
							alSym("op"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
						},
						[]any{alSym("fl"), alSym("i64"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}},
					},
					[]any{
						alSym("call-void"),
						"rt_w1d_chacha20_block_hw",
						alSym("kp"),
						alSym("np"),
						alSym("ctr"),
						alSym("op"),
						alSym("fl"),
					},
					[]any{alSym("ret"), alSym("out")},
				},
			}
		}
	}()
	return xaAppendFast(
		hdr,
		[]any{
			func() any {
				if alTruthy(xorP) {
					return []any{
						[]any{alSym("key"), alSym("val")},
						[]any{alSym("ctrv"), alSym("val")},
						[]any{alSym("nonce"), alSym("val")},
						[]any{alSym("data"), alSym("val")},
					}
				} else {
					return []any{
						[]any{alSym("key"), alSym("val")},
						[]any{alSym("ctrv"), alSym("val")},
						[]any{alSym("nonce"), alSym("val")},
					}
				}
			}(),
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				func() any {
					if alTruthy(xorP) {
						return []any{
							[]any{alSym("wk"), alSym("i64"), []any{alSym("val->i64"), alSym("key")}},
							[]any{alSym("wc"), alSym("i64"), []any{alSym("val->i64"), alSym("ctrv")}},
							[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("nonce")}},
							[]any{alSym("wd"), alSym("i64"), []any{alSym("val->i64"), alSym("data")}},
						}
					} else {
						return []any{
							[]any{alSym("wk"), alSym("i64"), []any{alSym("val->i64"), alSym("key")}},
							[]any{alSym("wc"), alSym("i64"), []any{alSym("val->i64"), alSym("ctrv")}},
							[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("nonce")}},
						}
					}
				}(),
				func() any {
					if alTruthy(xorP) {
						return []any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 2},
								[]any{
									alSym("or"),
									[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 2},
									[]any{alSym("!="), []any{alSym("and"), alSym("wd"), 7}, 2},
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_not_str"},
								[]any{alSym("ret"), []any{nil}},
							},
						}
					} else {
						return []any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 2},
								[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 2},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_not_str"},
								[]any{alSym("ret"), []any{nil}},
							},
						}
					}
				}(),
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("and"), alSym("wc"), 7}, 6},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_cc_bad_ctr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wc"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wk"), 2}},
							8,
						},
						32,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_cc_bad_key"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wn"), 2}},
							8,
						},
						12,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_cc_bad_nonce"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				body,
			},
		},
	)
}

// Standalone SIMD ChaCha20 1-block dispatcher and pure `bytes-chacha20-{block,xor}` builtins.
// local
func xaAirRtW1dZcCcBuiltins() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_chacha20_block_hw",
			[]any{[]any{alSym("$x7"), alSym("kp"), alSym("np"), alSym("ctr"), alSym("outp"), alSym("fl")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("$x12"),
				[]any{alSym("and"), alSym("fl"), 102},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 40}}},
					[]any{
						alSym("$x3"),
						alSym("ctx"),
						0,
						alSym("kp"),
						8,
						alSym("np"),
						16,
						alSym("ctr"),
						24,
						alSym("outp"),
						32,
						alSym("fl"),
					},
					[]any{alSym("call"), "rt_aead_chacha20_block_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
					[]any{alSym("ret")},
				},
			},
			[]any{
				alSym("call-void"),
				"rt_w1d_chacha20_block_sw",
				alSym("kp"),
				alSym("np"),
				alSym("ctr"),
				[]any{alSym("i64->ptr"), alSym("outp")},
			},
			[]any{alSym("call-void"), "rt_w1d_aes_scrub_stack"},
		},
		xaAirRtW1dZcCcBOne([]any{alSym("routine"), "rt_b_bytes_chacha20_block"}, nil),
		xaAirRtW1dZcCcBOne([]any{alSym("routine"), "rt_b_bytes_chacha20_xor"}, true),
	}
}

// Zero-copy TC-free ChaCha20 block, QUIC HP mask, and multi-block XOR kernels (TBI/56-bit wrap & overlap safe).
// local
func xaAirRtW1dZcCcStreamKernels() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_zc_chacha20_block_raw",
			[]any{[]any{alSym("args"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{alSym("$x14"), []any{alSym("=="), []any{alSym("ptr->i64"), alSym("args")}, 0}, -1},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("kp"),
					[]any{alSym("load"), alSym("i64"), alSym("args"), 0},
					alSym("klen"),
					[]any{alSym("load"), alSym("i64"), alSym("args"), 8},
					alSym("ctr"),
					[]any{alSym("load"), alSym("i64"), alSym("args"), 16},
					alSym("np"),
					[]any{alSym("load"), alSym("i64"), alSym("args"), 24},
					alSym("nlen"),
					[]any{alSym("load"), alSym("i64"), alSym("args"), 32},
					alSym("op"),
					[]any{alSym("load"), alSym("i64"), alSym("args"), 40},
					alSym("ocap"),
					[]any{alSym("load"), alSym("i64"), alSym("args"), 48},
				},
				[]any{
					alSym("$x14"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), alSym("klen"), 32},
						[]any{alSym("!="), alSym("nlen"), 12},
						[]any{alSym("<"), alSym("ctr"), 0},
						[]any{alSym(">"), alSym("ctr"), 4294967295},
						[]any{alSym("<"), alSym("ocap"), 64},
						[]any{alSym("!="), []any{alSym("call"), "rt_zc_span_bad", alSym("kp"), 32, 32, 1}, 0},
						[]any{alSym("!="), []any{alSym("call"), "rt_zc_span_bad", alSym("np"), 12, 12, 1}, 0},
						[]any{
							alSym("!="),
							[]any{alSym("call"), "rt_zc_span_bad", alSym("op"), alSym("ocap"), 1073741824, 1},
							0,
						},
						[]any{alSym("!="), []any{alSym("call"), "rt_zc_overlaps", alSym("op"), 64, alSym("kp"), 32}, 0},
						[]any{alSym("!="), []any{alSym("call"), "rt_zc_overlaps", alSym("op"), 64, alSym("np"), 12}, 0},
					},
					-1,
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("fl"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}},
					[]any{
						alSym("$x12"),
						[]any{alSym("and"), alSym("fl"), 102},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 40}}},
							[]any{
								alSym("$x3"),
								alSym("ctx"),
								0,
								alSym("kp"),
								8,
								alSym("np"),
								16,
								alSym("ctr"),
								24,
								alSym("op"),
								32,
								alSym("fl"),
							},
							[]any{alSym("call"), "rt_aead_chacha20_block_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("call-void"),
								"rt_w1d_chacha20_block_sw",
								alSym("kp"),
								alSym("np"),
								alSym("ctr"),
								[]any{alSym("i64->ptr"), alSym("op")},
							},
							[]any{alSym("call-void"), "rt_w1d_aes_scrub_stack"},
						},
					},
					[]any{alSym("ret"), 64},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_zc_chacha20_hp_mask_raw",
			[]any{
				[]any{
					alSym("$x7"),
					alSym("kp"),
					alSym("klen"),
					alSym("sp"),
					alSym("slen"),
					alSym("mp"),
					alSym("mcap"),
				},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("$x14"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), alSym("klen"), 32},
					[]any{alSym("!="), alSym("slen"), 16},
					[]any{alSym("<"), alSym("mcap"), 5},
					[]any{alSym("!="), []any{alSym("call"), "rt_zc_span_bad", alSym("kp"), 32, 32, 1}, 0},
					[]any{alSym("!="), []any{alSym("call"), "rt_zc_span_bad", alSym("sp"), 16, 16, 1}, 0},
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_span_bad", alSym("mp"), alSym("mcap"), 1073741824, 1},
						0,
					},
					[]any{alSym("!="), []any{alSym("call"), "rt_zc_overlaps", alSym("mp"), 5, alSym("kp"), 32}, 0},
					[]any{alSym("!="), []any{alSym("call"), "rt_zc_overlaps", alSym("mp"), 5, alSym("sp"), 16}, 0},
				},
				-1,
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("ctr"),
						alSym("i64"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
						},
					},
					[]any{alSym("blk"), alSym("ptr"), []any{alSym("alloca"), 64}},
					[]any{alSym("fl"), alSym("i64"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("and"), alSym("fl"), 102},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 40}}},
						[]any{
							alSym("$x3"),
							alSym("ctx"),
							0,
							alSym("kp"),
							8,
							[]any{alSym("+"), alSym("sp"), 4},
							16,
							alSym("ctr"),
							24,
							[]any{alSym("ptr->i64"), alSym("blk")},
							32,
							alSym("fl"),
						},
						[]any{alSym("call"), "rt_aead_chacha20_block_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("call-void"),
							"rt_w1d_chacha20_block_sw",
							alSym("kp"),
							[]any{alSym("+"), alSym("sp"), 4},
							alSym("ctr"),
							alSym("blk"),
						},
						[]any{alSym("call-void"), "rt_w1d_aes_scrub_stack"},
					},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					[]any{alSym("i64->ptr"), alSym("mp")},
					0,
					[]any{alSym("load"), alSym("i32"), alSym("blk"), 0},
				},
				[]any{
					alSym("store"),
					alSym("i8"),
					[]any{alSym("i64->ptr"), alSym("mp")},
					4,
					[]any{alSym("load"), alSym("i8"), alSym("blk"), 4},
				},
				[]any{alSym("store-rel"), alSym("i64"), alSym("blk"), 0, 0},
				[]any{alSym("store-rel"), alSym("i64"), alSym("blk"), 8, 0},
				[]any{alSym("store-rel"), alSym("i64"), alSym("blk"), 16, 0},
				[]any{alSym("store-rel"), alSym("i64"), alSym("blk"), 24, 0},
				[]any{alSym("store-rel"), alSym("i64"), alSym("blk"), 32, 0},
				[]any{alSym("store-rel"), alSym("i64"), alSym("blk"), 40, 0},
				[]any{alSym("store-rel"), alSym("i64"), alSym("blk"), 48, 0},
				[]any{alSym("store-rel"), alSym("i64"), alSym("blk"), 56, 0},
				[]any{alSym("fence")},
				[]any{alSym("ret"), 5},
			},
		},
		[]any{
			alSym("routine"),
			"rt_zc_chacha20_xor_raw",
			[]any{[]any{alSym("args"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{alSym("$x14"), []any{alSym("=="), []any{alSym("ptr->i64"), alSym("args")}, 0}, -1},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("kp"),
					[]any{alSym("load"), alSym("i64"), alSym("args"), 0},
					alSym("klen"),
					[]any{alSym("load"), alSym("i64"), alSym("args"), 8},
					alSym("ctr"),
					[]any{alSym("load"), alSym("i64"), alSym("args"), 16},
					alSym("np"),
					[]any{alSym("load"), alSym("i64"), alSym("args"), 24},
					alSym("nlen"),
					[]any{alSym("load"), alSym("i64"), alSym("args"), 32},
					alSym("sp"),
					[]any{alSym("load"), alSym("i64"), alSym("args"), 40},
					alSym("slen"),
					[]any{alSym("load"), alSym("i64"), alSym("args"), 48},
					alSym("dp"),
					[]any{alSym("load"), alSym("i64"), alSym("args"), 56},
					alSym("dcap"),
					[]any{alSym("load"), alSym("i64"), alSym("args"), 64},
				},
				[]any{
					alSym("$x14"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), alSym("klen"), 32},
						[]any{alSym("!="), alSym("nlen"), 12},
						[]any{alSym("<"), alSym("ctr"), 0},
						[]any{alSym(">"), alSym("ctr"), 4294967295},
						[]any{alSym("<"), alSym("dcap"), alSym("slen")},
						[]any{alSym("!="), []any{alSym("call"), "rt_zc_span_bad", alSym("kp"), 32, 32, 1}, 0},
						[]any{alSym("!="), []any{alSym("call"), "rt_zc_span_bad", alSym("np"), 12, 12, 1}, 0},
						[]any{
							alSym("!="),
							[]any{alSym("call"), "rt_zc_span_bad", alSym("sp"), alSym("slen"), 1073741824, 0},
							0,
						},
						[]any{
							alSym("!="),
							[]any{alSym("call"), "rt_zc_span_bad", alSym("dp"), alSym("dcap"), 1073741824, 0},
							0,
						},
					},
					-1,
				},
				[]any{alSym("$x14"), []any{alSym("=="), alSym("slen"), 0}, 0},
				[]any{
					alSym("$x14"),
					[]any{
						alSym(">"),
						[]any{
							alSym("+"),
							alSym("ctr"),
							[]any{alSym("+"), []any{alSym("shr"), []any{alSym("-"), alSym("slen"), 1}, 6}, 1},
						},
						4294967296,
					},
					-1,
				},
				[]any{
					alSym("$x14"),
					[]any{
						alSym("or"),
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_zc_partial_overlaps",
								alSym("dp"),
								alSym("slen"),
								alSym("sp"),
								alSym("slen"),
							},
							0,
						},
						[]any{
							alSym("!="),
							[]any{alSym("call"), "rt_zc_overlaps", alSym("dp"), alSym("slen"), alSym("kp"), 32},
							0,
						},
						[]any{
							alSym("!="),
							[]any{alSym("call"), "rt_zc_overlaps", alSym("dp"), alSym("slen"), alSym("np"), 12},
							0,
						},
					},
					-1,
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("fl"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}},
					[]any{
						alSym("$x12"),
						[]any{alSym("and"), alSym("fl"), 102},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 56}}},
							[]any{
								alSym("$x3"),
								alSym("ctx"),
								0,
								alSym("kp"),
								8,
								alSym("np"),
								16,
								alSym("ctr"),
								24,
								alSym("sp"),
								32,
								alSym("slen"),
								40,
								alSym("dp"),
								48,
								alSym("fl"),
							},
							[]any{alSym("call"), "rt_aead_chacha20_xor_hw", []any{alSym("ptr->i64"), alSym("ctx")}},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("call-void"),
								"rt_w1d_chacha20_xor_sw",
								alSym("kp"),
								alSym("np"),
								alSym("ctr"),
								alSym("sp"),
								alSym("slen"),
								alSym("dp"),
							},
							[]any{alSym("call-void"), "rt_w1d_aes_scrub_stack"},
						},
					},
					[]any{alSym("ret"), alSym("slen")},
				},
			},
		},
	}
}

// Build one boxed `!ffi` 12-arg AEAD fallback wrapper by attaching body for `(ctx-nm, open-p)` onto header `hdr`.
// local
func xaAirRtW1dZcFfiAeadOne(hdr any, ctxNm any, openP any) any {
	ps := func() any {
		if alTruthy(openP) {
			return []any{
				[]any{alSym("kp"), alSym("val")},
				[]any{alSym("kl"), alSym("val")},
				[]any{alSym("np"), alSym("val")},
				[]any{alSym("nl"), alSym("val")},
				[]any{alSym("ap"), alSym("val")},
				[]any{alSym("al"), alSym("val")},
				[]any{alSym("sp"), alSym("val")},
				[]any{alSym("sl"), alSym("val")},
				[]any{alSym("tp"), alSym("val")},
				[]any{alSym("tl"), alSym("val")},
				[]any{alSym("dp"), alSym("val")},
				[]any{alSym("dc"), alSym("val")},
			}
		} else {
			return []any{
				[]any{alSym("kp"), alSym("val")},
				[]any{alSym("kl"), alSym("val")},
				[]any{alSym("np"), alSym("val")},
				[]any{alSym("nl"), alSym("val")},
				[]any{alSym("ap"), alSym("val")},
				[]any{alSym("al"), alSym("val")},
				[]any{alSym("sp"), alSym("val")},
				[]any{alSym("sl"), alSym("val")},
				[]any{alSym("dp"), alSym("val")},
				[]any{alSym("dc"), alSym("val")},
				[]any{alSym("tp"), alSym("val")},
				[]any{alSym("tl"), alSym("val")},
			}
		}
	}()
	p64 := func() any {
		if alTruthy(openP) {
			return []any{
				alSym("=="),
				[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 64, alSym("tp"), alSym("tl")},
				0,
			}
		} else {
			return []any{
				alSym("=="),
				[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 64, alSym("dp"), alSym("dc")},
				0,
			}
		}
	}()
	p80 := func() any {
		if alTruthy(openP) {
			return []any{
				alSym("=="),
				[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 80, alSym("dp"), alSym("dc")},
				0,
			}
		} else {
			return []any{
				alSym("=="),
				[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 80, alSym("tp"), alSym("tl")},
				0,
			}
		}
	}()
	return xaAppendFast(
		hdr,
		[]any{
			ps,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("tailcall"), "rt_ffi_sb_cap_val"},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("args"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 96}}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{
							alSym("=="),
							[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 0, alSym("kp"), alSym("kl")},
							0,
						},
						[]any{
							alSym("=="),
							[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 16, alSym("np"), alSym("nl")},
							0,
						},
						[]any{
							alSym("=="),
							[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 32, alSym("ap"), alSym("al")},
							0,
						},
						[]any{
							alSym("=="),
							[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 48, alSym("sp"), alSym("sl")},
							0,
						},
						p64,
						p80,
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -1, 3}}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("rc"),
							alSym("i64"),
							[]any{alSym("call"), ctxNm, []any{alSym("i64->ptr"), alSym("args")}},
						},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
				},
			},
		},
	)
}

// Boxed `!ffi` fallback helpers and all 11 one-shot zero-copy wrappers (Tier-1 sandbox enforcement + Wasm32 [4096, top] bounds).
// local
func xaAirRtW1dZcFfiWrappers() any {
	return xaAppendFast(
		[]any{
			[]any{
				alSym("routine"),
				"rt_ffi_zc_wasm_span_ok",
				[]any{[]any{alSym("$x7"), alSym("p"), alSym("n")}},
				alSym("i64"),
				[]any{
					alSym("impl"),
					[]any{
						alSym("wasm32"),
						[]any{
							alSym("$x14"),
							[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym(">"), alSym("n"), 1073741824}},
							0,
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("top"), []any{alSym("shl"), []any{alSym("call"), "rt_wasm_memory_size"}, 16}},
							[]any{
								alSym("$x14"),
								[]any{alSym("=="), alSym("n"), 0},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("=="), alSym("p"), 0},
										[]any{
											alSym("and"),
											[]any{alSym("u>="), alSym("p"), 4096},
											[]any{alSym("u<="), alSym("p"), alSym("top")},
										},
									},
									1,
									0,
								},
							},
							[]any{
								alSym("$x14"),
								[]any{
									alSym("or"),
									[]any{alSym("u<"), alSym("p"), 4096},
									[]any{alSym("u>"), alSym("p"), alSym("top")},
									[]any{alSym("u>"), alSym("n"), []any{alSym("-"), alSym("top"), alSym("p")}},
								},
								0,
							},
							[]any{alSym("ret"), 1},
						},
					},
					[]any{alSym("portable"), []any{alSym("ret"), 1}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_ffi_zc_pack2",
				[]any{
					[]any{alSym("$x7"), alSym("args"), alSym("off")},
					[]any{alSym("pv"), alSym("val")},
					[]any{alSym("nv"), alSym("val")},
				},
				alSym("i64"),
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("$x2"),
							alSym("p"),
							[]any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")},
							alSym("n"),
							[]any{alSym("call"), "rt_ffi_val_to_i64", alSym("nv")},
						},
						[]any{alSym("ap"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("args")}},
					},
					[]any{
						alSym("$x3"),
						alSym("ap"),
						alSym("off"),
						alSym("p"),
						[]any{alSym("+"), alSym("off"), 8},
						alSym("n"),
					},
					[]any{alSym("tailcall"), "rt_ffi_zc_wasm_span_ok", alSym("p"), alSym("n")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_ffi_zc_sha256",
				[]any{
					[]any{alSym("mp"), alSym("val")},
					[]any{alSym("ml"), alSym("val")},
					[]any{alSym("op"), alSym("val")},
					[]any{alSym("oc"), alSym("val")},
				},
				alSym("val"),
				[]any{
					alSym("$x16"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					"rt_ffi_sb_cap_val",
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("m"),
						[]any{alSym("call"), "rt_ffi_val_to_u64", alSym("mp")},
						alSym("mn"),
						[]any{alSym("call"), "rt_ffi_val_to_i64", alSym("ml")},
						alSym("o"),
						[]any{alSym("call"), "rt_ffi_val_to_u64", alSym("op")},
						alSym("on"),
						[]any{alSym("call"), "rt_ffi_val_to_i64", alSym("oc")},
					},
					[]any{
						alSym("impl"),
						[]any{
							alSym("wasm32"),
							[]any{
								alSym("$x14"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("m"), alSym("mn")}, 0},
									[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("o"), alSym("on")}, 0},
								},
								[]any{alSym("fix-word"), []any{alSym("shl"), -1, 3}},
							},
						},
						[]any{alSym("portable"), []any{alSym("progn")}},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{
								alSym("shl"),
								[]any{alSym("call"), "rt_zc_sha256_raw", alSym("m"), alSym("mn"), alSym("o"), alSym("on")},
								3,
							},
						},
					},
				},
			},
		},
		[]any{
			xaAirRtW1dZcFfi6argOne("rt_ffi_zc_hmac_sha256", "rt_zc_hmac_sha256_raw"),
			xaAirRtW1dZcFfi6argOne("rt_ffi_zc_chacha20_hp_mask", "rt_zc_chacha20_hp_mask_raw"),
			[]any{
				alSym("routine"),
				"rt_ffi_zc_chacha20_block",
				[]any{
					[]any{alSym("kp"), alSym("val")},
					[]any{alSym("kl"), alSym("val")},
					[]any{alSym("ctrv"), alSym("val")},
					[]any{alSym("np"), alSym("val")},
					[]any{alSym("nl"), alSym("val")},
					[]any{alSym("op"), alSym("val")},
					[]any{alSym("oc"), alSym("val")},
				},
				alSym("val"),
				[]any{
					alSym("$x16"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					"rt_ffi_sb_cap_val",
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("args"),
						[]any{alSym("ptr->i64"), []any{alSym("alloca"), 56}},
						alSym("ctr"),
						[]any{alSym("call"), "rt_ffi_val_to_i64", alSym("ctrv")},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("args")}, 16, alSym("ctr")},
					[]any{
						alSym("$x14"),
						[]any{
							alSym("or"),
							[]any{
								alSym("=="),
								[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 0, alSym("kp"), alSym("kl")},
								0,
							},
							[]any{
								alSym("=="),
								[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 24, alSym("np"), alSym("nl")},
								0,
							},
							[]any{
								alSym("=="),
								[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 40, alSym("op"), alSym("oc")},
								0,
							},
						},
						[]any{alSym("fix-word"), []any{alSym("shl"), -1, 3}},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{
								alSym("shl"),
								[]any{alSym("call"), "rt_zc_chacha20_block_raw", []any{alSym("i64->ptr"), alSym("args")}},
								3,
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_ffi_zc_chacha20_xor",
				[]any{
					[]any{alSym("kp"), alSym("val")},
					[]any{alSym("kl"), alSym("val")},
					[]any{alSym("ctrv"), alSym("val")},
					[]any{alSym("np"), alSym("val")},
					[]any{alSym("nl"), alSym("val")},
					[]any{alSym("sp"), alSym("val")},
					[]any{alSym("sl"), alSym("val")},
					[]any{alSym("dp"), alSym("val")},
					[]any{alSym("dc"), alSym("val")},
				},
				alSym("val"),
				[]any{
					alSym("$x16"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					"rt_ffi_sb_cap_val",
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("args"),
						[]any{alSym("ptr->i64"), []any{alSym("alloca"), 72}},
						alSym("ctr"),
						[]any{alSym("call"), "rt_ffi_val_to_i64", alSym("ctrv")},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("args")}, 16, alSym("ctr")},
					[]any{
						alSym("$x14"),
						[]any{
							alSym("or"),
							[]any{
								alSym("=="),
								[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 0, alSym("kp"), alSym("kl")},
								0,
							},
							[]any{
								alSym("=="),
								[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 24, alSym("np"), alSym("nl")},
								0,
							},
							[]any{
								alSym("=="),
								[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 40, alSym("sp"), alSym("sl")},
								0,
							},
							[]any{
								alSym("=="),
								[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 56, alSym("dp"), alSym("dc")},
								0,
							},
						},
						[]any{alSym("fix-word"), []any{alSym("shl"), -1, 3}},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{
								alSym("shl"),
								[]any{alSym("call"), "rt_zc_chacha20_xor_raw", []any{alSym("i64->ptr"), alSym("args")}},
								3,
							},
						},
					},
				},
			},
			xaAirRtW1dZcFfiAeadOne(
				[]any{alSym("routine"), "rt_ffi_zc_aes128_gcm_seal"},
				"rt_zc_aes128_gcm_seal_ctx",
				nil,
			),
			xaAirRtW1dZcFfiAeadOne(
				[]any{alSym("routine"), "rt_ffi_zc_aes128_gcm_open"},
				"rt_zc_aes128_gcm_open_ctx",
				true,
			),
			xaAirRtW1dZcFfiAeadOne(
				[]any{alSym("routine"), "rt_ffi_zc_aes128_gcm_open_noclobb"},
				"rt_zc_aes128_gcm_open_noclobb_ctx",
				true,
			),
			xaAirRtW1dZcFfiAeadOne(
				[]any{alSym("routine"), "rt_ffi_zc_aes256_gcm_seal"},
				"rt_zc_aes256_gcm_seal_ctx",
				nil,
			),
			xaAirRtW1dZcFfiAeadOne(
				[]any{alSym("routine"), "rt_ffi_zc_aes256_gcm_open"},
				"rt_zc_aes256_gcm_open_ctx",
				true,
			),
			xaAirRtW1dZcFfiAeadOne(
				[]any{alSym("routine"), "rt_ffi_zc_aes256_gcm_open_noclobb"},
				"rt_zc_aes256_gcm_open_noclobb_ctx",
				true,
			),
			xaAirRtW1dZcFfiAeadOne(
				[]any{alSym("routine"), "rt_ffi_zc_chacha20_poly1305_seal"},
				"rt_zc_chacha20_poly1305_seal_ctx",
				nil,
			),
			xaAirRtW1dZcFfiAeadOne(
				[]any{alSym("routine"), "rt_ffi_zc_chacha20_poly1305_open"},
				"rt_zc_chacha20_poly1305_open_ctx",
				true,
			),
			xaAirRtW1dZcFfiAeadOne(
				[]any{alSym("routine"), "rt_ffi_zc_chacha20_poly1305_open_noclobb"},
				"rt_zc_chacha20_poly1305_open_noclobb_ctx",
				true,
			),
		},
	)
}

// Pre-expanded caller-owned AES-128 & AES-256 ECB context kernels (zero heap alloc, zero locks, zero TC).
// Header layout [0..63]: magic=0x414C4E4354583130 (+0), alg_id (+8: 1=ECB128,2=ECB256,3=GCM128,4=GCM256),
// hw_flags (+16), mode_tag (+24: 1=HW, 2=SW), reserved (+32..63); expanded schedule starts at +64.
// local
func xaAirRtW1dZcEcbCtxKernels() any {
	return xaStdParseLisp("(routine \"rt_zc_aes_ecb_ctx_init_k\" (($x7 ctxp kp klen want_klen alg ctx_sz)) -> (i64) (attrs noguard no-tc) ($x14 (or (!= klen want_klen) (!= (and ctxp 7) 0) (!= (call \"rt_zc_span_bad\" ctxp ctx_sz ctx_sz 1) 0) (!= (call \"rt_zc_span_bad\" kp klen 32 1) 0) (!= (call \"rt_zc_overlaps\" ctxp ctx_sz kp klen) 0)) -1) (call-void \"rt_zc_zero_bytes\" ctxp ctx_sz) (let ((fl i64 (call \"rt_w1d_aead_hw_flags\")) (cp ptr (i64->ptr ctxp)) (mode_tag i64 2)) ($x12 (and fl 2) (let ((ectx ptr (alloca 40))) ($x3 ectx 0 kp 8 0 16 0 24 ctxp 32 3) (if (== alg 1) (call \"rt_aead_aes128_ecb_hw\" (ptr->i64 ectx)) (call \"rt_aead_aes256_ecb_hw\" (ptr->i64 ectx))) (set! mode_tag 1)) (progn (if (== alg 1) (call-void \"rt_w1d_aes128_expand_sw\" kp (ptr+ cp 64)) (call-void \"rt_w1d_aes256_expand_sw\" kp (ptr+ cp 64))) (call-void \"rt_w1d_aes_scrub_stack\"))) ($x3 cp 8 alg 16 fl 24 mode_tag) (store-rel i64 cp 0 4705288259029381424) (fence) (ret 0))) (routine \"rt_zc_aes_ecb_ctx_enc_k\" (($x7 ctxp ip ilen op ocap mode)) -> (i64) (attrs noguard no-tc) ($x8 (alg (shr mode 8) want_out (and mode 255) ctx_sz (if (== alg 1) 256 320) tbi -1) (impl (aarch64 (set! tbi 72057594037927935)) (portable (progn))) ($x9 (cn (and ctxp tbi) in (and ip tbi) on (and op tbi)) ($x14 (or (!= ilen 16) (< ocap want_out) (> ocap 1073741824) (== cn 0) (!= (and cn 7) 0) (== in 0) (== on 0) (u< (+ in 16) in) (u> (+ in 16) tbi) (u< (+ on ocap) on) (u> (+ on ocap) tbi) (u< (+ cn ctx_sz) cn) (u> (+ cn ctx_sz) tbi) (and (!= on in) (u< on (+ in 16)) (u< in (+ on want_out))) (and (u< on (+ cn ctx_sz)) (u< cn (+ on want_out)))) -1)) (let* (($x2 f0 (load-acq i64 (i64->ptr (val->i64 (data \"rt_d_aead_hw_flags\"))) 0) fl ($x12 f0 f0 (call \"rt_w1d_aead_hw_flags\"))) (cp ptr (i64->ptr ctxp)) (want_mode i64 ($x12 (and fl 2) 1 2))) ($x14 (or (!= (load i64 cp 0) 4705288259029381424) (!= (load i64 cp 8) alg) (!= (load i64 cp 16) fl) (!= (load i64 cp 24) want_mode)) -1) ($x12 (and fl 2) (let ((ectx ptr (alloca 40))) ($x3 ectx 0 0 8 ip 16 op 24 ctxp 32 (if (== want_out 5) 6 2)) (if (== alg 1) (call \"rt_aead_aes128_ecb_hw\" (ptr->i64 ectx)) (call \"rt_aead_aes256_ecb_hw\" (ptr->i64 ectx))) (ret want_out))) (if (== want_out 16) (progn (call-void \"rt_w1d_aes_enc_sw\" (ptr+ cp 64) (if (== alg 1) 10 14) ip op) (call-void \"rt_w1d_aes_scrub_stack\") (ret 16)) (let ((tmp ptr (alloca 16))) (call-void \"rt_w1d_aes_enc_sw\" (ptr+ cp 64) (if (== alg 1) 10 14) ip (ptr->i64 tmp)) (call-void \"rt_w1d_aes_scrub_stack\") (store i32 (i64->ptr op) 0 (load i32 tmp 0)) (store i8 (i64->ptr op) 4 (load i8 tmp 4)) (call-void \"rt_w1d_aead_zero_buf\" tmp 16) (ret 5)))))) (routine \"rt_zc_ctx_wipe_k\" (($x7 ctxp ctx_sz)) -> (i64) (attrs noguard no-tc) ($x14 (or (!= (and ctxp 7) 0) (!= (call \"rt_zc_span_bad\" ctxp ctx_sz ctx_sz 1) 0)) -1) (call-void \"rt_zc_zero_bytes\" ctxp ctx_sz) (ret 0)) (routine \"rt_zc_aes128_ecb_ctx_init\" (($x7 ctxp kp klen)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_init_k\" ctxp kp klen 16 1 256)) (routine \"rt_zc_aes128_ecb_ctx_encrypt_block\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 272)) (routine \"rt_zc_aes128_ecb_ctx_hp_mask\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 261)) (routine \"rt_zc_aes128_ecb_ctx_wipe\" ((ctxp i64)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_ctx_wipe_k\" ctxp 256)) (routine \"rt_zc_aes256_ecb_ctx_init\" (($x7 ctxp kp klen)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_init_k\" ctxp kp klen 32 2 320)) (routine \"rt_zc_aes256_ecb_ctx_encrypt_block\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 528)) (routine \"rt_zc_aes256_ecb_ctx_hp_mask\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 517)) (routine \"rt_zc_aes256_ecb_ctx_wipe\" ((ctxp i64)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_ctx_wipe_k\" ctxp 320))")
}

// Pre-expanded caller-owned AES-128 & AES-256 GCM context SW executor and unified argument validator (zero TC).
// local
func xaAirRtW1dZcGcmCtxHelpers() any {
	return xaStdParseLisp("(routine \"rt_zc_aes_gcm_sw_pre\" ((ctxp i64) (gctx ptr) (nr i64)) -> (i64) (attrs noguard no-tc) (let* ((cp ptr (i64->ptr ctxp)) (ok i64 (call \"rt_w1d_aes_gcm_sw_core\" (ptr+ cp 384) (ptr+ cp 320) gctx nr))) (call-void \"rt_w1d_aes_scrub_stack\") (ret ok))) (routine \"rt_zc_gcm_ctx_check\" ((args ptr) ($x7 alg fl) (gctx ptr) (is_open i64)) -> (i64) (attrs noguard no-tc) ($x14 (== (ptr->i64 args) 0) -1) ($x8 (ctxp (load i64 args 0) np (load i64 args 8) nlen (load i64 args 16) ap (load i64 args 24) alen (load i64 args 32) sp (load i64 args 40) slen (load i64 args 48) w7 (load i64 args 56) w8 (load i64 args 64) w9 (load i64 args 72) w10 (load i64 args 80) dp ($x12 is_open w9 w7) dcap ($x12 is_open w10 w8) tp ($x12 is_open w7 w9) tcap ($x12 is_open w8 w10) tbi -1) ($x12 is_open ($x14 (!= tcap 16) -1) ($x14 (or (< tcap 16) (> tcap 1073741824)) -1)) (impl (aarch64 (set! tbi 72057594037927935)) (portable (progn))) ($x9 (cn (and ctxp tbi) nn (and np tbi) an (and ap tbi) sn (and sp tbi) dn (and dp tbi) tn (and tp tbi)) ($x14 (or (== cn 0) (!= (and cn 7) 0) (u< (+ cn 2048) cn) (u> (+ cn 2048) tbi) (!= nlen 12) (< alen 0) (> alen 1073741824) (< slen 0) (> slen 1073741824) (< dcap slen) (> dcap 1073741824) (== nn 0) (== tn 0) (and (== an 0) (> alen 0)) (and (== sn 0) (> slen 0)) (and (== dn 0) (> dcap 0)) (u< (+ nn 12) nn) (u> (+ nn 12) tbi) (u< (+ tn tcap) tn) (u> (+ tn tcap) tbi) (and (> alen 0) (or (u< (+ an alen) an) (u> (+ an alen) tbi))) (and (> slen 0) (or (u< (+ sn slen) sn) (u> (+ sn slen) tbi))) (and (> dcap 0) (or (u< (+ dn dcap) dn) (u> (+ dn dcap) tbi)))) -1) (let ((cp ptr (i64->ptr ctxp)) (want_mode i64 ($x12 (and fl 2) 1 2))) ($x14 (or (!= (load i64 cp 0) 4705288259029381424) (!= (load i64 cp 8) alg) (!= (load i64 cp 16) fl) (!= (load i64 cp 24) want_mode)) -1)) ($x14 (and (> slen 0) (or (and (!= dn sn) (u< dn (+ sn slen)) (u< sn (+ dn slen))) (and (u< dn (+ cn 2048)) (u< cn (+ dn slen))) (and (u< dn (+ nn 12)) (u< nn (+ dn slen))) (and (> alen 0) (u< dn (+ an alen)) (u< an (+ dn slen))) (and (u< dn (+ tn 16)) (u< tn (+ dn slen))))) -1) ($x14 (and (== is_open 0) (or (and (u< tn (+ cn 2048)) (u< cn (+ tn 16))) (and (> slen 0) (u< tn (+ sn slen)) (u< sn (+ tn 16))) (and (u< tn (+ nn 12)) (u< nn (+ tn 16))) (and (> alen 0) (u< tn (+ an alen)) (u< an (+ tn 16))))) -1)) ($x3 gctx 0 0 8 np 16 ap 24 alen 32 sp 40 slen 48 dp 56 tp 64 is_open 72 fl 80 12 88 ctxp 96 2 104 0) (ret 0)))")
}

// Build `rt_zc_aes_gcm_ctx_open_k` (`nc = nil`) or `rt_zc_aes_gcm_ctx_open_noclobb_k` (`nc = t`) from one AST template.
// local
func xaAirRtW1dZcGcmCtxOpenKOne(nm any, nc any) any {
	return []any{
		alSym("routine"),
		nm,
		[]any{
			[]any{alSym("args"), alSym("ptr")},
			[]any{alSym("alg"), alSym("i64")},
			[]any{alSym("nr"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("f0"),
					alSym("i64"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_aead_hw_flags"}}},
						0,
					},
				},
				[]any{
					alSym("fl"),
					alSym("i64"),
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("f0"), 0},
						alSym("f0"),
						[]any{alSym("call"), "rt_w1d_aead_hw_flags"},
					},
				},
				[]any{alSym("gctx"), alSym("ptr"), []any{alSym("alloca"), 112}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("call"),
						"rt_zc_gcm_ctx_check",
						alSym("args"),
						alSym("alg"),
						alSym("fl"),
						alSym("gctx"),
						func() any { if alTruthy(nc) { return 2 }; return 1 }(),
					},
					0,
				},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("slen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("gctx"), 40}},
					[]any{alSym("dp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("gctx"), 48}},
					[]any{alSym("ok"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 2}, 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("impl"),
							[]any{
								alSym("x86-64"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("slen"), 256},
									[]any{
										alSym("set!"),
										alSym("ok"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("nr"), 10},
											[]any{alSym("call"), "rt_aead_aes128_gcm_fast_hw", []any{alSym("ptr->i64"), alSym("gctx")}},
											[]any{alSym("call"), "rt_aead_aes256_gcm_fast_hw", []any{alSym("ptr->i64"), alSym("gctx")}},
										},
									},
									[]any{
										alSym("set!"),
										alSym("ok"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("nr"), 10},
											[]any{alSym("call"), "rt_aead_aes128_gcm_hw", []any{alSym("ptr->i64"), alSym("gctx")}},
											[]any{alSym("call"), "rt_aead_aes256_gcm_hw", []any{alSym("ptr->i64"), alSym("gctx")}},
										},
									},
								},
							},
							[]any{
								alSym("portable"),
								[]any{
									alSym("set!"),
									alSym("ok"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("nr"), 10},
										[]any{alSym("call"), "rt_aead_aes128_gcm_hw", []any{alSym("ptr->i64"), alSym("gctx")}},
										[]any{alSym("call"), "rt_aead_aes256_gcm_hw", []any{alSym("ptr->i64"), alSym("gctx")}},
									},
								},
							},
						},
						func() any {
							if alTruthy(nc) {
								return []any{
									alSym("ret"),
									[]any{alSym("select"), []any{alSym("=="), alSym("ok"), 1}, alSym("slen"), -2},
								}
							} else {
								return []any{
									alSym("progn"),
									[]any{alSym("if"), []any{alSym("=="), alSym("ok"), 1}, []any{alSym("ret"), alSym("slen")}},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("slen"), 0},
										[]any{alSym("call-void"), "rt_zc_zero_bytes", alSym("dp"), alSym("slen")},
									},
									[]any{alSym("ret"), -2},
								}
							}
						}(),
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("set!"),
							alSym("ok"),
							[]any{
								alSym("call"),
								"rt_zc_aes_gcm_sw_pre",
								[]any{alSym("load"), alSym("i64"), alSym("gctx"), 88},
								alSym("gctx"),
								alSym("nr"),
							},
						},
						[]any{
							alSym("ret"),
							[]any{alSym("select"), []any{alSym("=="), alSym("ok"), 1}, alSym("slen"), -2},
						},
					},
				},
			},
		},
	}
}

// Pre-expanded caller-owned AES-128 & AES-256 GCM context init/seal/open/wipe entry kernels.
// local
func xaAirRtW1dZcGcmCtxKernels() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_zc_aes_gcm_ctx_init_k",
			[]any{
				[]any{
					alSym("$x7"),
					alSym("ctxp"),
					alSym("kp"),
					alSym("klen"),
					alSym("want_klen"),
					alSym("alg"),
					alSym("nr"),
				},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("$x14"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), alSym("klen"), alSym("want_klen")},
					[]any{alSym("!="), []any{alSym("and"), alSym("ctxp"), 7}, 0},
					[]any{alSym("!="), []any{alSym("call"), "rt_zc_span_bad", alSym("ctxp"), 2048, 2048, 1}, 0},
					[]any{alSym("!="), []any{alSym("call"), "rt_zc_span_bad", alSym("kp"), alSym("klen"), 32, 1}, 0},
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_overlaps", alSym("ctxp"), 2048, alSym("kp"), alSym("klen")},
						0,
					},
				},
				-1,
			},
			[]any{alSym("call-void"), "rt_zc_zero_bytes", alSym("ctxp"), 2048},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("fl"), alSym("i64"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}},
					[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ctxp")}},
					[]any{alSym("mode_tag"), alSym("i64"), 2},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("and"), alSym("fl"), 2},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("gctx"), alSym("ptr"), []any{alSym("alloca"), 112}}},
						[]any{
							alSym("$x3"),
							alSym("gctx"),
							0,
							alSym("kp"),
							8,
							0,
							16,
							0,
							24,
							0,
							32,
							0,
							40,
							0,
							48,
							0,
							56,
							0,
							64,
							0,
							72,
							alSym("fl"),
							80,
							12,
							88,
							alSym("ctxp"),
							96,
							3,
							104,
							0,
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("nr"), 14},
							[]any{alSym("call"), "rt_aead_aes256_gcm_hw", []any{alSym("ptr->i64"), alSym("gctx")}},
							[]any{alSym("call"), "rt_aead_aes128_gcm_hw", []any{alSym("ptr->i64"), alSym("gctx")}},
						},
						[]any{alSym("set!"), alSym("mode_tag"), 1},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("pl"), alSym("ptr"), []any{alSym("alloca"), 64}},
							[]any{alSym("hraw"), alSym("ptr"), []any{alSym("alloca"), 16}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("nr"), 14},
							[]any{
								alSym("call-void"),
								"rt_w1d_aes256_expand_sw",
								alSym("kp"),
								[]any{alSym("ptr+"), alSym("cp"), 64},
							},
							[]any{
								alSym("call-void"),
								"rt_w1d_aes128_expand_sw",
								alSym("kp"),
								[]any{alSym("ptr+"), alSym("cp"), 64},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_aes_pack_rk",
							[]any{alSym("ptr+"), alSym("cp"), 64},
							alSym("nr"),
							[]any{alSym("ptr+"), alSym("cp"), 384},
						},
						[]any{alSym("$x3"), alSym("hraw"), 0, 0, 8, 0},
						[]any{
							alSym("call-void"),
							"rt_w1d_aes_pack1",
							[]any{alSym("ptr->i64"), alSym("hraw")},
							alSym("pl"),
							0,
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_aes_enc_planes",
							[]any{alSym("ptr+"), alSym("cp"), 384},
							alSym("nr"),
							alSym("pl"),
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_aes_unpack1",
							alSym("pl"),
							0,
							[]any{alSym("ptr->i64"), alSym("hraw")},
						},
						[]any{
							alSym("$x3"),
							alSym("cp"),
							320,
							[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("hraw"), 0}},
							328,
							[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("hraw"), 8}},
						},
						[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("pl"), 64},
						[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("hraw"), 16},
						[]any{alSym("call-void"), "rt_w1d_aes_scrub_stack"},
					},
				},
				[]any{alSym("$x3"), alSym("cp"), 8, alSym("alg"), 16, alSym("fl"), 24, alSym("mode_tag")},
				[]any{alSym("store-rel"), alSym("i64"), alSym("cp"), 0, 4705288259029381424},
				[]any{alSym("fence")},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_zc_aes_gcm_ctx_seal_k",
			[]any{[]any{alSym("args"), alSym("ptr")}, []any{alSym("$x7"), alSym("alg"), alSym("nr")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("f0"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_aead_hw_flags"}}},
							0,
						},
						alSym("fl"),
						[]any{alSym("$x12"), alSym("f0"), alSym("f0"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}},
					},
					[]any{alSym("gctx"), alSym("ptr"), []any{alSym("alloca"), 112}},
				},
				[]any{
					alSym("$x14"),
					[]any{
						alSym("!="),
						[]any{
							alSym("call"),
							"rt_zc_gcm_ctx_check",
							alSym("args"),
							alSym("alg"),
							alSym("fl"),
							alSym("gctx"),
							0,
						},
						0,
					},
					-1,
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("slen"), []any{alSym("load"), alSym("i64"), alSym("gctx"), 40}, alSym("ok"), 0},
					[]any{
						alSym("$x12"),
						[]any{alSym("and"), alSym("fl"), 2},
						[]any{
							alSym("impl"),
							[]any{
								alSym("x86-64"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("slen"), 256},
									[]any{
										alSym("set!"),
										alSym("ok"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("nr"), 10},
											[]any{alSym("call"), "rt_aead_aes128_gcm_fast_hw", []any{alSym("ptr->i64"), alSym("gctx")}},
											[]any{alSym("call"), "rt_aead_aes256_gcm_fast_hw", []any{alSym("ptr->i64"), alSym("gctx")}},
										},
									},
									[]any{
										alSym("set!"),
										alSym("ok"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("nr"), 10},
											[]any{alSym("call"), "rt_aead_aes128_gcm_hw", []any{alSym("ptr->i64"), alSym("gctx")}},
											[]any{alSym("call"), "rt_aead_aes256_gcm_hw", []any{alSym("ptr->i64"), alSym("gctx")}},
										},
									},
								},
							},
							[]any{
								alSym("portable"),
								[]any{
									alSym("set!"),
									alSym("ok"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("nr"), 10},
										[]any{alSym("call"), "rt_aead_aes128_gcm_hw", []any{alSym("ptr->i64"), alSym("gctx")}},
										[]any{alSym("call"), "rt_aead_aes256_gcm_hw", []any{alSym("ptr->i64"), alSym("gctx")}},
									},
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("ok"),
							[]any{
								alSym("call"),
								"rt_zc_aes_gcm_sw_pre",
								[]any{alSym("load"), alSym("i64"), alSym("gctx"), 88},
								alSym("gctx"),
								alSym("nr"),
							},
						},
					},
					[]any{
						alSym("ret"),
						[]any{alSym("select"), []any{alSym("=="), alSym("ok"), 1}, alSym("slen"), -1},
					},
				},
			},
		},
		xaAirRtW1dZcGcmCtxOpenKOne("rt_zc_aes_gcm_ctx_open_k", nil),
		xaAirRtW1dZcGcmCtxOpenKOne("rt_zc_aes_gcm_ctx_open_noclobb_k", true),
		[]any{
			alSym("routine"),
			"rt_zc_aes128_gcm_ctx_init",
			[]any{[]any{alSym("$x7"), alSym("ctxp"), alSym("kp"), alSym("klen")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("tailcall"),
				"rt_zc_aes_gcm_ctx_init_k",
				alSym("ctxp"),
				alSym("kp"),
				alSym("klen"),
				16,
				3,
				10,
			},
		},
		xaAirRtW1dZcTcArgs("rt_zc_aes128_gcm_ctx_seal_ctx", "rt_zc_aes_gcm_ctx_seal_k", 3, 10),
		xaAirRtW1dZcTcArgs("rt_zc_aes128_gcm_ctx_open_ctx", "rt_zc_aes_gcm_ctx_open_k", 3, 10),
		xaAirRtW1dZcTcArgs(
			"rt_zc_aes128_gcm_ctx_open_noclobb_ctx",
			"rt_zc_aes_gcm_ctx_open_noclobb_k",
			3,
			10,
		),
		xaAirRtW1dZcTcWipe("rt_zc_aes128_gcm_ctx_wipe", 2048),
		[]any{
			alSym("routine"),
			"rt_zc_aes256_gcm_ctx_init",
			[]any{[]any{alSym("$x7"), alSym("ctxp"), alSym("kp"), alSym("klen")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("tailcall"),
				"rt_zc_aes_gcm_ctx_init_k",
				alSym("ctxp"),
				alSym("kp"),
				alSym("klen"),
				32,
				4,
				14,
			},
		},
		xaAirRtW1dZcTcArgs("rt_zc_aes256_gcm_ctx_seal_ctx", "rt_zc_aes_gcm_ctx_seal_k", 4, 14),
		xaAirRtW1dZcTcArgs("rt_zc_aes256_gcm_ctx_open_ctx", "rt_zc_aes_gcm_ctx_open_k", 4, 14),
		xaAirRtW1dZcTcArgs(
			"rt_zc_aes256_gcm_ctx_open_noclobb_ctx",
			"rt_zc_aes_gcm_ctx_open_noclobb_k",
			4,
			14,
		),
		xaAirRtW1dZcTcWipe("rt_zc_aes256_gcm_ctx_wipe", 2048),
	}
}

// Build `rt_zc_hmac_sha256_hkdf_step` (`buf-p = nil`, raw `infop i64`) or `rt_zc_hmac_sha256_hkdf_step_buf` (`buf-p = t`, stack `hbuf ptr`).
// local
func xaAirRtW1dZcHkdfStepOne(nm any, bufP any) any {
	return []any{
		alSym("routine"),
		nm,
		func() any {
			if alTruthy(bufP) {
				return []any{
					[]any{alSym("mid64"), alSym("ptr")},
					[]any{alSym("prevp"), alSym("i64")},
					[]any{alSym("hbuf"), alSym("ptr")},
					[]any{alSym("ilen"), alSym("i64")},
					[]any{alSym("ctr"), alSym("i64")},
					[]any{alSym("out32"), alSym("ptr")},
				}
			} else {
				return []any{
					[]any{alSym("mid64"), alSym("ptr")},
					[]any{alSym("prevp"), alSym("i64")},
					[]any{alSym("infop"), alSym("i64")},
					[]any{alSym("ilen"), alSym("i64")},
					[]any{alSym("ctr"), alSym("i64")},
					[]any{alSym("out32"), alSym("ptr")},
				}
			}
		}(),
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 32}},
				[]any{alSym("blk"), alSym("ptr"), []any{alSym("alloca"), 64}},
				[]any{alSym("shani"), alSym("i64"), []any{alSym("call"), "rt_w1d_sha256_hw_flag"}},
				[]any{
					alSym("tot"),
					alSym("i64"),
					[]any{
						alSym("+"),
						[]any{alSym("+"), []any{alSym("if"), []any{alSym(">"), alSym("ctr"), 1}, 32, 0}, alSym("ilen")},
						1,
					},
				},
				[]any{alSym("bfill"), alSym("i64"), 0},
				[]any{alSym("pos"), alSym("i64"), 0},
			},
			[]any{
				alSym("vstore"),
				[]any{alSym("vec"), alSym("i8"), 16},
				alSym("st"),
				0,
				[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("mid64"), 0},
			},
			[]any{
				alSym("vstore"),
				[]any{alSym("vec"), alSym("i8"), 16},
				alSym("st"),
				16,
				[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("mid64"), 16},
			},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("ctr"), 1},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("prevp")}}},
					[]any{
						alSym("vstore"),
						[]any{alSym("vec"), alSym("i8"), 16},
						alSym("blk"),
						0,
						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("pp"), 0},
					},
					[]any{
						alSym("vstore"),
						[]any{alSym("vec"), alSym("i8"), 16},
						alSym("blk"),
						16,
						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("pp"), 16},
					},
					[]any{alSym("set!"), alSym("bfill"), 32},
				},
			},
			func() any {
				if alTruthy(bufP) {
					return []any{
						alSym("while"),
						[]any{alSym("<"), alSym("pos"), alSym("ilen")},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("blk"),
							[]any{alSym("and"), alSym("bfill"), 63},
							[]any{alSym("load"), alSym("i8"), alSym("hbuf"), []any{alSym("and"), alSym("pos"), 1023}},
						},
						[]any{alSym("set!"), alSym("bfill"), []any{alSym("+"), alSym("bfill"), 1}},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("bfill"), 64},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("shani"), 0},
									[]any{
										alSym("call-void"),
										"rt_sha256_blocks_shani",
										alSym("st"),
										[]any{alSym("ptr->i64"), alSym("blk")},
										1,
									},
									[]any{
										alSym("call-void"),
										"rt_w1d_sha256_blocks_scalar",
										alSym("st"),
										[]any{alSym("ptr->i64"), alSym("blk")},
										1,
									},
								},
								[]any{alSym("set!"), alSym("bfill"), 0},
							},
						},
					}
				} else {
					return []any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym(">"), alSym("bfill"), 0}, []any{alSym(">="), alSym("ilen"), 32}},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("ip"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("infop")}},
									[]any{alSym("i"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), 32},
									[]any{
										alSym("store"),
										alSym("i8"),
										alSym("blk"),
										[]any{alSym("and"), []any{alSym("+"), 32, alSym("i")}, 63},
										[]any{alSym("load"), alSym("i8"), alSym("ip"), alSym("i")},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("shani"), 0},
									[]any{
										alSym("call-void"),
										"rt_sha256_blocks_shani",
										alSym("st"),
										[]any{alSym("ptr->i64"), alSym("blk")},
										1,
									},
									[]any{
										alSym("call-void"),
										"rt_w1d_sha256_blocks_scalar",
										alSym("st"),
										[]any{alSym("ptr->i64"), alSym("blk")},
										1,
									},
								},
								[]any{alSym("set!"), alSym("pos"), 32},
								[]any{alSym("set!"), alSym("bfill"), 0},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("rem0"), alSym("i64"), []any{alSym("-"), alSym("ilen"), alSym("pos")}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("bfill"), 0},
									[]any{alSym(">="), alSym("rem0"), 64},
									[]any{alSym("u<="), alSym("rem0"), 1073741824},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("nblks"), alSym("i64"), []any{alSym("shr"), alSym("rem0"), 6}}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("shani"), 0},
										[]any{
											alSym("call-void"),
											"rt_sha256_blocks_shani",
											alSym("st"),
											[]any{alSym("+"), alSym("infop"), alSym("pos")},
											alSym("nblks"),
										},
										[]any{
											alSym("call-void"),
											"rt_w1d_sha256_blocks_scalar",
											alSym("st"),
											[]any{alSym("+"), alSym("infop"), alSym("pos")},
											alSym("nblks"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("pos"),
										[]any{alSym("+"), alSym("pos"), []any{alSym("shl"), alSym("nblks"), 6}},
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("ilen"), alSym("pos")}},
								[]any{
									alSym("ip"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("infop"), alSym("pos")}},
								},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("rem")},
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("blk"),
									[]any{alSym("and"), []any{alSym("+"), alSym("bfill"), alSym("i")}, 63},
									[]any{alSym("load"), alSym("i8"), alSym("ip"), alSym("i")},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{alSym("set!"), alSym("bfill"), []any{alSym("+"), alSym("bfill"), alSym("rem")}},
						},
					}
				}
			}(),
			[]any{
				alSym("store"),
				alSym("i8"),
				alSym("blk"),
				[]any{alSym("and"), alSym("bfill"), 63},
				[]any{alSym("trunc"), alSym("i8"), alSym("ctr")},
			},
			[]any{alSym("set!"), alSym("bfill"), []any{alSym("+"), alSym("bfill"), 1}},
			[]any{
				alSym("call-void"),
				"rt_zc_hmac_hkdf_fin",
				alSym("st"),
				alSym("blk"),
				alSym("mid64"),
				alSym("bfill"),
				alSym("tot"),
				alSym("out32"),
			},
			[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("st"), 32},
			[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("blk"), 64},
		},
	}
}

// Shared HMAC-SHA256 ipad/opad, HKDF step finalizer, midstate, and step helpers.
// local
func xaAirRtW1dZcHkdfMidstate() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_zc_hmac_hkdf_fin",
			[]any{
				[]any{alSym("st"), alSym("ptr")},
				[]any{alSym("blk"), alSym("ptr")},
				[]any{alSym("mid64"), alSym("ptr")},
				[]any{alSym("$x7"), alSym("bfill"), alSym("tot")},
				[]any{alSym("out32"), alSym("ptr")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("$x9"),
				[]any{alSym("shani"), []any{alSym("call"), "rt_w1d_sha256_hw_flag"}},
				[]any{
					alSym("$x11"),
					[]any{alSym("=="), alSym("bfill"), 64},
					[]any{
						alSym("$x12"),
						alSym("shani"),
						[]any{
							alSym("call-void"),
							"rt_sha256_blocks_shani",
							alSym("st"),
							[]any{alSym("ptr->i64"), alSym("blk")},
							1,
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_sha256_blocks_scalar",
							alSym("st"),
							[]any{alSym("ptr->i64"), alSym("blk")},
							1,
						},
					},
					[]any{alSym("set!"), alSym("bfill"), 0},
				},
				[]any{alSym("$x4"), alSym("blk"), []any{alSym("and"), alSym("bfill"), 63}, 128},
				[]any{
					alSym("$x9"),
					[]any{alSym("z"), []any{alSym("+"), alSym("bfill"), 1}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("z"), 64},
						[]any{alSym("$x4"), alSym("blk"), []any{alSym("and"), alSym("z"), 63}, 0},
						[]any{alSym("$x23"), alSym("z"), 1},
					},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym(">="), alSym("bfill"), 56},
					[]any{
						alSym("$x12"),
						alSym("shani"),
						[]any{
							alSym("call-void"),
							"rt_sha256_blocks_shani",
							alSym("st"),
							[]any{alSym("ptr->i64"), alSym("blk")},
							1,
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_sha256_blocks_scalar",
							alSym("st"),
							[]any{alSym("ptr->i64"), alSym("blk")},
							1,
						},
					},
					[]any{alSym("$x3"), alSym("blk"), 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("blk"),
					56,
					[]any{alSym("bswap64"), []any{alSym("shl"), []any{alSym("+"), 64, alSym("tot")}, 3}},
				},
				[]any{
					alSym("$x12"),
					alSym("shani"),
					[]any{
						alSym("call-void"),
						"rt_sha256_blocks_shani",
						alSym("st"),
						[]any{alSym("ptr->i64"), alSym("blk")},
						1,
					},
					[]any{
						alSym("call-void"),
						"rt_w1d_sha256_blocks_scalar",
						alSym("st"),
						[]any{alSym("ptr->i64"), alSym("blk")},
						1,
					},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("i"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), 32},
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("blk"),
							[]any{alSym("and"), alSym("i"), 28},
							[]any{
								alSym("bswap32"),
								[]any{alSym("load"), alSym("i32"), alSym("st"), []any{alSym("and"), alSym("i"), 28}},
							},
						},
						[]any{alSym("$x23"), alSym("i"), 4},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("hcp"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_hmac_consts"}}},
						},
					},
					[]any{
						alSym("vstore"),
						[]any{alSym("vec"), alSym("i8"), 16},
						alSym("blk"),
						32,
						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("hcp"), 32},
					},
					[]any{
						alSym("vstore"),
						[]any{alSym("vec"), alSym("i8"), 16},
						alSym("blk"),
						48,
						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("hcp"), 48},
					},
				},
				[]any{
					alSym("vstore"),
					[]any{alSym("vec"), alSym("i8"), 16},
					alSym("st"),
					0,
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("mid64"), 32},
				},
				[]any{
					alSym("vstore"),
					[]any{alSym("vec"), alSym("i8"), 16},
					alSym("st"),
					16,
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("mid64"), 48},
				},
				[]any{
					alSym("$x12"),
					alSym("shani"),
					[]any{
						alSym("call-void"),
						"rt_sha256_blocks_shani",
						alSym("st"),
						[]any{alSym("ptr->i64"), alSym("blk")},
						1,
					},
					[]any{
						alSym("call-void"),
						"rt_w1d_sha256_blocks_scalar",
						alSym("st"),
						[]any{alSym("ptr->i64"), alSym("blk")},
						1,
					},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("i"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), 32},
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("out32"),
							[]any{alSym("and"), alSym("i"), 28},
							[]any{
								alSym("bswap32"),
								[]any{alSym("load"), alSym("i32"), alSym("st"), []any{alSym("and"), alSym("i"), 28}},
							},
						},
						[]any{alSym("$x23"), alSym("i"), 4},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_hmac_init_pads",
			[]any{
				[]any{alSym("$x7"), alSym("kp"), alSym("klen")},
				[]any{alSym("ipad"), alSym("ptr")},
				[]any{alSym("opad"), alSym("ptr")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("klen"), 32}, []any{alSym(">"), alSym("klen"), 64}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("src"),
							alSym("ptr"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("klen"), 32},
								[]any{alSym("i64->ptr"), alSym("kp")},
								alSym("ipad"),
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("klen"), 64},
						[]any{
							alSym("call-void"),
							"rt_sha256_raw",
							alSym("kp"),
							alSym("klen"),
							[]any{alSym("ptr->i64"), alSym("ipad")},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("$x2"),
								alSym("k0"),
								[]any{alSym("load"), alSym("i64"), alSym("src"), 0},
								alSym("k1"),
								[]any{alSym("load"), alSym("i64"), alSym("src"), 8},
								alSym("k2"),
								[]any{alSym("load"), alSym("i64"), alSym("src"), 16},
								alSym("k3"),
								[]any{alSym("load"), alSym("i64"), alSym("src"), 24},
							},
							[]any{
								alSym("hcp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_hmac_consts"}}},
							},
							[]any{
								alSym("ip16"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("hcp"), 0},
							},
							[]any{
								alSym("op16"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("hcp"), 16},
							},
						},
						[]any{
							alSym("$x3"),
							alSym("ipad"),
							0,
							[]any{alSym("xor"), alSym("k0"), 3906369333256140342},
							8,
							[]any{alSym("xor"), alSym("k1"), 3906369333256140342},
							16,
							[]any{alSym("xor"), alSym("k2"), 3906369333256140342},
							24,
							[]any{alSym("xor"), alSym("k3"), 3906369333256140342},
						},
						[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("ipad"), 32, alSym("ip16")},
						[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("ipad"), 48, alSym("ip16")},
						[]any{
							alSym("$x3"),
							alSym("opad"),
							0,
							[]any{alSym("xor"), alSym("k0"), 6655295901103053916},
							8,
							[]any{alSym("xor"), alSym("k1"), 6655295901103053916},
							16,
							[]any{alSym("xor"), alSym("k2"), 6655295901103053916},
							24,
							[]any{alSym("xor"), alSym("k3"), 6655295901103053916},
						},
						[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("opad"), 32, alSym("op16")},
						[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("opad"), 48, alSym("op16")},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("kptr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("kp")}},
						[]any{
							alSym("$x2"),
							alSym("k8"),
							[]any{alSym("and"), alSym("klen"), -8},
							alSym("i"),
							0,
							alSym("j"),
							0,
						},
					},
					[]any{alSym("$x3"), alSym("ipad"), 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0, 56, 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("k8")},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("ipad"),
							[]any{alSym("and"), alSym("i"), 56},
							[]any{alSym("load"), alSym("i64"), alSym("kptr"), alSym("i")},
						},
						[]any{alSym("$x23"), alSym("i"), 8},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("klen")},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("ipad"),
							[]any{alSym("and"), alSym("i"), 63},
							[]any{alSym("load"), alSym("i8"), alSym("kptr"), alSym("i")},
						},
						[]any{alSym("$x23"), alSym("i"), 1},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("j"), 8},
						[]any{
							alSym("$x9"),
							[]any{alSym("kw"), []any{alSym("loadx"), alSym("i64"), alSym("ipad"), alSym("j"), 8, 0}},
							[]any{
								alSym("storex"),
								alSym("i64"),
								alSym("ipad"),
								alSym("j"),
								8,
								0,
								[]any{alSym("xor"), alSym("kw"), 3906369333256140342},
							},
							[]any{
								alSym("storex"),
								alSym("i64"),
								alSym("opad"),
								alSym("j"),
								8,
								0,
								[]any{alSym("xor"), alSym("kw"), 6655295901103053916},
							},
						},
						[]any{alSym("$x23"), alSym("j"), 1},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_hmac_sha256_midstate_raw",
			[]any{[]any{alSym("$x7"), alSym("kp"), alSym("klen")}, []any{alSym("mid64"), alSym("ptr")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("scratch"), alSym("ptr"), []any{alSym("alloca"), 128}},
					[]any{alSym("opad"), alSym("ptr"), []any{alSym("ptr+"), alSym("scratch"), 64}},
					[]any{alSym("shani"), alSym("i64"), []any{alSym("call"), "rt_w1d_sha256_hw_flag"}},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_hmac_init_pads",
					alSym("kp"),
					alSym("klen"),
					alSym("scratch"),
					alSym("opad"),
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("h0p"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sha_h0"}}},
						},
						[]any{
							alSym("h0a"),
							[]any{alSym("vec"), alSym("i8"), 16},
							[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("h0p"), 0},
						},
						[]any{
							alSym("h0b"),
							[]any{alSym("vec"), alSym("i8"), 16},
							[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("h0p"), 16},
						},
						[]any{alSym("ost"), alSym("ptr"), []any{alSym("alloca"), 32}},
					},
					[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("mid64"), 0, alSym("h0a")},
					[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("mid64"), 16, alSym("h0b")},
					[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("ost"), 0, alSym("h0a")},
					[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("ost"), 16, alSym("h0b")},
					[]any{
						alSym("$x12"),
						alSym("shani"),
						[]any{
							alSym("progn"),
							[]any{
								alSym("call-void"),
								"rt_sha256_blocks_shani",
								alSym("mid64"),
								[]any{alSym("ptr->i64"), alSym("scratch")},
								1,
							},
							[]any{
								alSym("call-void"),
								"rt_sha256_blocks_shani",
								alSym("ost"),
								[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 64},
								1,
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("call-void"),
								"rt_w1d_sha256_blocks_scalar",
								alSym("mid64"),
								[]any{alSym("ptr->i64"), alSym("scratch")},
								1,
							},
							[]any{
								alSym("call-void"),
								"rt_w1d_sha256_blocks_scalar",
								alSym("ost"),
								[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("scratch")}, 64},
								1,
							},
						},
					},
					[]any{
						alSym("vstore"),
						[]any{alSym("vec"), alSym("i8"), 16},
						alSym("mid64"),
						32,
						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("ost"), 0},
					},
					[]any{
						alSym("vstore"),
						[]any{alSym("vec"), alSym("i8"), 16},
						alSym("mid64"),
						48,
						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("ost"), 16},
					},
					[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("ost"), 32},
				},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("scratch"), 128},
			},
		},
		xaAirRtW1dZcHkdfStepOne("rt_zc_hmac_sha256_hkdf_step", nil),
		xaAirRtW1dZcHkdfStepOne("rt_zc_hmac_sha256_hkdf_step_buf", true),
	}
}

// Fused short-message 1-block HMAC helper for zero-copy HKDF-SHA256 (`ilen <= 54`).
// local
func xaAirRtW1dZcHkdf1blk() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_zc_hmac_sha256_1blk_raw",
			[]any{[]any{alSym("$x7"), alSym("kp"), alSym("klen"), alSym("infop"), alSym("ilen"), alSym("out32")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("scratch"), alSym("ptr"), []any{alSym("alloca"), 288}},
					[]any{alSym("ipad"), alSym("ptr"), []any{alSym("ptr+"), alSym("scratch"), 32}},
					[]any{alSym("mblk"), alSym("ptr"), []any{alSym("ptr+"), alSym("scratch"), 96}},
					[]any{alSym("opad"), alSym("ptr"), []any{alSym("ptr+"), alSym("scratch"), 160}},
					[]any{alSym("shani"), alSym("i64"), []any{alSym("call"), "rt_w1d_sha256_hw_flag"}},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_hmac_init_pads",
					alSym("kp"),
					alSym("klen"),
					alSym("ipad"),
					alSym("opad"),
				},
				[]any{alSym("$x3"), alSym("mblk"), 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("ip"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("infop")}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("ilen")},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("mblk"),
							[]any{alSym("and"), alSym("i"), 63},
							[]any{alSym("load"), alSym("i8"), alSym("ip"), []any{alSym("and"), alSym("i"), 63}},
						},
						[]any{alSym("$x23"), alSym("i"), 1},
					},
				},
				[]any{alSym("$x4"), alSym("mblk"), []any{alSym("and"), alSym("ilen"), 63}, 1},
				[]any{
					alSym("$x4"),
					alSym("mblk"),
					[]any{alSym("and"), []any{alSym("+"), alSym("ilen"), 1}, 63},
					128,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("mblk"),
					56,
					[]any{alSym("bswap64"), []any{alSym("shl"), []any{alSym("+"), 65, alSym("ilen")}, 3}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("h0p"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sha_h0"}}},
						},
						[]any{
							alSym("h0a"),
							[]any{alSym("vec"), alSym("i8"), 16},
							[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("h0p"), 0},
						},
						[]any{
							alSym("h0b"),
							[]any{alSym("vec"), alSym("i8"), 16},
							[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("h0p"), 16},
						},
						[]any{
							alSym("hcp"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_hmac_consts"}}},
						},
					},
					[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("scratch"), 0, alSym("h0a")},
					[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("scratch"), 16, alSym("h0b")},
					[]any{
						alSym("$x12"),
						alSym("shani"),
						[]any{
							alSym("call-void"),
							"rt_sha256_blocks_shani",
							alSym("scratch"),
							[]any{alSym("ptr->i64"), alSym("ipad")},
							2,
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_sha256_blocks_scalar",
							alSym("scratch"),
							[]any{alSym("ptr->i64"), alSym("ipad")},
							2,
						},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("i"), 0},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), 32},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("scratch"),
								[]any{alSym("+"), 224, []any{alSym("and"), alSym("i"), 28}},
								[]any{
									alSym("bswap32"),
									[]any{alSym("load"), alSym("i32"), alSym("scratch"), []any{alSym("and"), alSym("i"), 28}},
								},
							},
							[]any{alSym("$x23"), alSym("i"), 4},
						},
					},
					[]any{
						alSym("vstore"),
						[]any{alSym("vec"), alSym("i8"), 16},
						alSym("scratch"),
						256,
						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("hcp"), 32},
					},
					[]any{
						alSym("vstore"),
						[]any{alSym("vec"), alSym("i8"), 16},
						alSym("scratch"),
						272,
						[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("hcp"), 48},
					},
					[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("scratch"), 0, alSym("h0a")},
					[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("scratch"), 16, alSym("h0b")},
					[]any{
						alSym("$x12"),
						alSym("shani"),
						[]any{
							alSym("call-void"),
							"rt_sha256_blocks_shani",
							alSym("scratch"),
							[]any{alSym("ptr->i64"), alSym("opad")},
							2,
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_sha256_blocks_scalar",
							alSym("scratch"),
							[]any{alSym("ptr->i64"), alSym("opad")},
							2,
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("out32")}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), 32},
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("dp"),
							[]any{alSym("and"), alSym("i"), 28},
							[]any{
								alSym("bswap32"),
								[]any{alSym("load"), alSym("i32"), alSym("scratch"), []any{alSym("and"), alSym("i"), 28}},
							},
						},
						[]any{alSym("$x23"), alSym("i"), 4},
					},
				},
				[]any{alSym("call-void"), "rt_w1d_aead_zero_buf", alSym("scratch"), 288},
			},
		},
	}
}

// Public no-TC HKDF-SHA256 Extract, Expand, and RFC 8446 §7.1 TLS 1.3 HKDF-Expand-Label kernels.
// local
func xaAirRtW1dZcHkdfKernels() any {
	return xaStdParseLisp("(routine \"rt_zc_hkdf_copy_blk\" ((tprev ptr) ($x7 op pos olen)) -> (i64) (attrs noguard no-tc) ($x9 (rem (- olen pos)) (if (>= rem 32) (let ((dp ptr (i64->ptr (+ op pos)))) ($x3 dp 0 (load i64 tprev 0) 8 (load i64 tprev 8) 16 (load i64 tprev 16) 24 (load i64 tprev 24)) (ret (+ pos 32))) ($x9 (k 0) (while (< k rem) (store i8 (i64->ptr (+ op (+ pos k))) 0 (load i8 tprev (and k 31))) ($x23 k 1)) (ret olen))))) (routine \"rt_zc_hkdf_sha256_extract_raw\" (($x7 sp slen ip ilen op ocap)) -> (i64) (attrs noguard no-tc) ($x14 (or (!= (call \"rt_zc_span_bad\" sp slen 1073741824 0) 0) (!= (call \"rt_zc_span_bad\" ip ilen 1073741824 0) 0) (!= (call \"rt_zc_span_bad\" op ocap 1073741824 1) 0) (< ocap 32) (!= (call \"rt_zc_overlaps\" op 32 sp slen) 0) (!= (call \"rt_zc_overlaps\" op 32 ip ilen) 0)) -1) (if (== slen 0) (let ((z32 ptr (alloca 32))) ($x3 z32 0 0 8 0 16 0 24 0) (call-void \"rt_hmac_sha256_raw\" (ptr->i64 z32) 32 ip ilen op)) (call-void \"rt_hmac_sha256_raw\" sp slen ip ilen op)) (if (== (call \"rt_w1d_sha256_hw_flag\") 0) (call-void \"rt_w1d_aes_scrub_stack\")) (ret 32)) (routine \"rt_zc_hkdf_sha256_expand_raw\" (($x7 prkp plen infop ilen op olen)) -> (i64) (attrs noguard no-tc) ($x14 (or (< plen 32) (!= (call \"rt_zc_span_bad\" prkp plen 1073741824 1) 0) (!= (call \"rt_zc_span_bad\" infop ilen 1073741824 0) 0) (!= (call \"rt_zc_span_bad\" op olen 8160 0) 0) (!= (call \"rt_zc_overlaps\" op olen prkp plen) 0) (!= (call \"rt_zc_overlaps\" op olen infop ilen) 0)) -1) ($x14 (== olen 0) 0) (if (and (<= olen 32) (<= ilen 54)) (if (== olen 32) (call-void \"rt_zc_hmac_sha256_1blk_raw\" prkp plen infop ilen op) (let ((t1 ptr (alloca 32))) (call-void \"rt_zc_hmac_sha256_1blk_raw\" prkp plen infop ilen (ptr->i64 t1)) (call \"rt_zc_hkdf_copy_blk\" t1 op 0 olen) (call-void \"rt_w1d_aead_zero_buf\" t1 32))) (let ((mid64 ptr (alloca 64)) (tprev ptr (alloca 32)) ($x2 pos 0 ctr 1)) (call-void \"rt_w1d_hmac_sha256_midstate_raw\" prkp plen mid64) (while (< pos olen) (call-void \"rt_zc_hmac_sha256_hkdf_step\" mid64 (ptr->i64 tprev) infop ilen ctr tprev) (set! pos (call \"rt_zc_hkdf_copy_blk\" tprev op pos olen)) ($x23 ctr 1)) (call-void \"rt_w1d_aead_zero_buf\" tprev 32) (call-void \"rt_w1d_aead_zero_buf\" mid64 64))) (if (== (call \"rt_w1d_sha256_hw_flag\") 0) (call-void \"rt_w1d_aes_scrub_stack\")) (ret olen)) (routine \"rt_zc_hkdf_sha256_expand_label_raw\" ((args ptr)) -> (i64) (attrs noguard no-tc) ($x14 (== (ptr->i64 args) 0) -1) ($x8 (sp (load i64 args 0) slen (load i64 args 8) lp (load i64 args 16) llen (load i64 args 24) cp (load i64 args 32) clen (load i64 args 40) op (load i64 args 48) olen (load i64 args 56)) ($x14 (or (< slen 32) (< llen 1) (!= (call \"rt_zc_span_bad\" sp slen 1073741824 1) 0) (!= (call \"rt_zc_span_bad\" lp llen 249 1) 0) (!= (call \"rt_zc_span_bad\" cp clen 255 0) 0) (!= (call \"rt_zc_span_bad\" op olen 8160 0) 0) (!= (call \"rt_zc_overlaps\" op olen sp slen) 0) (!= (call \"rt_zc_overlaps\" op olen lp llen) 0) (!= (call \"rt_zc_overlaps\" op olen cp clen) 0)) -1) ($x14 (== olen 0) 0) (let ((info_len i64 (+ (+ 10 llen) clen)) (hbuf ptr (alloca 1024)) ($x2 i 0 j 0)) ($x4 hbuf 0 (and (shr olen 8) 255)) ($x4 hbuf 1 (and olen 255)) ($x4 hbuf 2 (+ 6 llen)) ($x4 hbuf 3 116) ($x4 hbuf 4 108) ($x4 hbuf 5 115) ($x4 hbuf 6 49) ($x4 hbuf 7 51) ($x4 hbuf 8 32) (while (< i llen) (store i8 hbuf (and (+ 9 i) 1023) (load i8 (i64->ptr lp) i)) ($x23 i 1)) ($x4 hbuf (and (+ 9 llen) 1023) clen) (while (< j clen) (store i8 hbuf (and (+ (+ 10 llen) j) 1023) (load i8 (i64->ptr cp) j)) ($x23 j 1)) (if (and (<= olen 32) (<= info_len 54)) (progn (if (== olen 32) (call-void \"rt_zc_hmac_sha256_1blk_raw\" sp slen (ptr->i64 hbuf) info_len op) (let ((t1 ptr (alloca 32))) (call-void \"rt_zc_hmac_sha256_1blk_raw\" sp slen (ptr->i64 hbuf) info_len (ptr->i64 t1)) (call \"rt_zc_hkdf_copy_blk\" t1 op 0 olen) (call-void \"rt_w1d_aead_zero_buf\" t1 32))) (call-void \"rt_w1d_aead_zero_buf\" hbuf 64)) (let ((mid64 ptr (alloca 64)) (tprev ptr (alloca 32)) ($x2 pos 0 ctr 1)) (call-void \"rt_w1d_hmac_sha256_midstate_raw\" sp slen mid64) (while (< pos olen) (call-void \"rt_zc_hmac_sha256_hkdf_step_buf\" mid64 (ptr->i64 tprev) hbuf info_len ctr tprev) (set! pos (call \"rt_zc_hkdf_copy_blk\" tprev op pos olen)) ($x23 ctr 1)) (call-void \"rt_w1d_aead_zero_buf\" tprev 32) (call-void \"rt_w1d_aead_zero_buf\" mid64 64) (call-void \"rt_w1d_aead_zero_buf\" hbuf (if (<= info_len 64) 64 528)))) (if (== (call \"rt_w1d_sha256_hw_flag\") 0) (call-void \"rt_w1d_aes_scrub_stack\")) (ret olen))))")
}

// Compact AST builders for boxed `!ffi` zero-copy context and 6-arg wrappers (Wasm32-only span check saves x64 tmpl).
// local
func xaAirRtW1dZcFfiCtxInitOne(nm any, rnm any, csz any) any {
	return []any{
		alSym("routine"),
		nm,
		[]any{
			[]any{alSym("cv"), alSym("val")},
			[]any{alSym("kv"), alSym("val")},
			[]any{alSym("kl"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("if"),
			[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
			[]any{alSym("tailcall"), "rt_ffi_sb_cap_val"},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("c"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("cv")}},
				[]any{alSym("k"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("kv")}},
				[]any{alSym("kn"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("kl")}},
			},
			[]any{
				alSym("impl"),
				[]any{
					alSym("wasm32"),
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("c"), csz}, 0},
							[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("k"), alSym("kn")}, 0},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -1, 3}}},
					},
				},
				[]any{alSym("portable"), []any{alSym("progn")}},
			},
			[]any{
				alSym("ret"),
				[]any{
					alSym("fix-word"),
					[]any{alSym("shl"), []any{alSym("call"), rnm, alSym("c"), alSym("k"), alSym("kn")}, 3},
				},
			},
		},
	}
}

// Build a 1-arg boxed `!ffi` context wipe wrapper (`csz` = 256/320/2048).
// local
func xaAirRtW1dZcFfiCtxWipeOne(nm any, rnm any, csz any) any {
	return []any{
		alSym("routine"),
		nm,
		[]any{[]any{alSym("cv"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("if"),
			[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
			[]any{alSym("tailcall"), "rt_ffi_sb_cap_val"},
		},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("c"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("cv")}}},
			[]any{
				alSym("impl"),
				[]any{
					alSym("wasm32"),
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("c"), csz}, 0},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -1, 3}}},
					},
				},
				[]any{alSym("portable"), []any{alSym("progn")}},
			},
			[]any{
				alSym("ret"),
				[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("call"), rnm, alSym("c")}, 3}},
			},
		},
	}
}

// Build a 5-arg boxed `!ffi` ECB context encrypt/hp-mask wrapper (`csz` = 256/320).
// local
func xaAirRtW1dZcFfiCtxEcbOne(nm any, rnm any, csz any) any {
	return []any{
		alSym("routine"),
		nm,
		[]any{
			[]any{alSym("cv"), alSym("val")},
			[]any{alSym("iv"), alSym("val")},
			[]any{alSym("il"), alSym("val")},
			[]any{alSym("ov"), alSym("val")},
			[]any{alSym("oc"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("if"),
			[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
			[]any{alSym("tailcall"), "rt_ffi_sb_cap_val"},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("c"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("cv")}},
				[]any{alSym("ip"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("iv")}},
				[]any{alSym("in"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("il")}},
				[]any{alSym("op"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("ov")}},
				[]any{alSym("on"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("oc")}},
			},
			[]any{
				alSym("impl"),
				[]any{
					alSym("wasm32"),
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("c"), csz}, 0},
							[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("ip"), alSym("in")}, 0},
							[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("op"), alSym("on")}, 0},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -1, 3}}},
					},
				},
				[]any{alSym("portable"), []any{alSym("progn")}},
			},
			[]any{
				alSym("ret"),
				[]any{
					alSym("fix-word"),
					[]any{
						alSym("shl"),
						[]any{alSym("call"), rnm, alSym("c"), alSym("ip"), alSym("in"), alSym("op"), alSym("on")},
						3,
					},
				},
			},
		},
	}
}

// Build an 11-arg boxed `!ffi` GCM context seal/open/open-noclobb wrapper.
// local
func xaAirRtW1dZcFfiCtxGcmOne(nm any, rnm any, openP any) any {
	ps := func() any {
		if alTruthy(openP) {
			return []any{
				[]any{alSym("cv"), alSym("val")},
				[]any{alSym("np"), alSym("val")},
				[]any{alSym("nl"), alSym("val")},
				[]any{alSym("ap"), alSym("val")},
				[]any{alSym("al"), alSym("val")},
				[]any{alSym("sp"), alSym("val")},
				[]any{alSym("sl"), alSym("val")},
				[]any{alSym("tp"), alSym("val")},
				[]any{alSym("tl"), alSym("val")},
				[]any{alSym("dp"), alSym("val")},
				[]any{alSym("dc"), alSym("val")},
			}
		} else {
			return []any{
				[]any{alSym("cv"), alSym("val")},
				[]any{alSym("np"), alSym("val")},
				[]any{alSym("nl"), alSym("val")},
				[]any{alSym("ap"), alSym("val")},
				[]any{alSym("al"), alSym("val")},
				[]any{alSym("sp"), alSym("val")},
				[]any{alSym("sl"), alSym("val")},
				[]any{alSym("dp"), alSym("val")},
				[]any{alSym("dc"), alSym("val")},
				[]any{alSym("tp"), alSym("val")},
				[]any{alSym("tc"), alSym("val")},
			}
		}
	}()
	p56 := func() any {
		if alTruthy(openP) {
			return []any{
				alSym("=="),
				[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 56, alSym("tp"), alSym("tl")},
				0,
			}
		} else {
			return []any{
				alSym("=="),
				[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 56, alSym("dp"), alSym("dc")},
				0,
			}
		}
	}()
	p72 := func() any {
		if alTruthy(openP) {
			return []any{
				alSym("=="),
				[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 72, alSym("dp"), alSym("dc")},
				0,
			}
		} else {
			return []any{
				alSym("=="),
				[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 72, alSym("tp"), alSym("tc")},
				0,
			}
		}
	}()
	return []any{
		alSym("routine"),
		nm,
		ps,
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("if"),
			[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
			[]any{alSym("tailcall"), "rt_ffi_sb_cap_val"},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("args"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 96}}},
				[]any{alSym("c"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("cv")}},
				[]any{alSym("p0"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("args")}},
			},
			[]any{alSym("store"), alSym("i64"), alSym("p0"), 0, alSym("c")},
			[]any{alSym("store"), alSym("i64"), alSym("p0"), 88, 0},
			[]any{
				alSym("impl"),
				[]any{
					alSym("wasm32"),
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("c"), 2048}, 0},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -1, 3}}},
					},
				},
				[]any{alSym("portable"), []any{alSym("progn")}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{
						alSym("=="),
						[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 8, alSym("np"), alSym("nl")},
						0,
					},
					[]any{
						alSym("=="),
						[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 24, alSym("ap"), alSym("al")},
						0,
					},
					[]any{
						alSym("=="),
						[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 40, alSym("sp"), alSym("sl")},
						0,
					},
					p56,
					p72,
				},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -1, 3}}},
			},
			[]any{
				alSym("ret"),
				[]any{
					alSym("fix-word"),
					[]any{alSym("shl"), []any{alSym("call"), rnm, []any{alSym("i64->ptr"), alSym("args")}}, 3},
				},
			},
		},
	}
}

// Build a 6-arg `(ptr, len) x 3` boxed `!ffi` wrapper (HMAC, HMAC-trunc, ChaCha HP, AES-ECB block, HKDF extract/expand).
// local
func xaAirRtW1dZcFfi6argOne(nm any, rnm any) any {
	return []any{
		alSym("routine"),
		nm,
		[]any{
			[]any{alSym("a0"), alSym("val")},
			[]any{alSym("l0"), alSym("val")},
			[]any{alSym("a1"), alSym("val")},
			[]any{alSym("l1"), alSym("val")},
			[]any{alSym("a2"), alSym("val")},
			[]any{alSym("l2"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("if"),
			[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
			[]any{alSym("tailcall"), "rt_ffi_sb_cap_val"},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("p0"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("a0")}},
				[]any{alSym("n0"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("l0")}},
				[]any{alSym("p1"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("a1")}},
				[]any{alSym("n1"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("l1")}},
				[]any{alSym("p2"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("a2")}},
				[]any{alSym("n2"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("l2")}},
			},
			[]any{
				alSym("impl"),
				[]any{
					alSym("wasm32"),
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("p0"), alSym("n0")}, 0},
							[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("p1"), alSym("n1")}, 0},
							[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("p2"), alSym("n2")}, 0},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -1, 3}}},
					},
				},
				[]any{alSym("portable"), []any{alSym("progn")}},
			},
			[]any{
				alSym("ret"),
				[]any{
					alSym("fix-word"),
					[]any{
						alSym("shl"),
						[]any{
							alSym("call"),
							rnm,
							alSym("p0"),
							alSym("n0"),
							alSym("p1"),
							alSym("n1"),
							alSym("p2"),
							alSym("n2"),
						},
						3,
					},
				},
			},
		},
	}
}

// Boxed !ffi fallback wrappers for pre-expanded AES-128/256 ECB & GCM ctx, HKDF-SHA256, HMAC-trunc, and one-shot ECB.
// local
func xaAirRtW1dZcFfiCtxHkdfWrappers() any {
	return []any{
		xaAirRtW1dZcFfi6argOne("rt_ffi_zc_hmac_sha256_trunc", "rt_zc_hmac_sha256_trunc_raw"),
		xaAirRtW1dZcFfi6argOne("rt_ffi_zc_aes128_ecb_block", "rt_zc_aes128_ecb_block_raw"),
		xaAirRtW1dZcFfi6argOne("rt_ffi_zc_aes256_ecb_block", "rt_zc_aes256_ecb_block_raw"),
		xaAirRtW1dZcFfiCtxInitOne("rt_ffi_zc_aes128_ecb_ctx_init", "rt_zc_aes128_ecb_ctx_init", 256),
		xaAirRtW1dZcFfiCtxEcbOne(
			"rt_ffi_zc_aes128_ecb_ctx_encrypt_block",
			"rt_zc_aes128_ecb_ctx_encrypt_block",
			256,
		),
		xaAirRtW1dZcFfiCtxEcbOne(
			"rt_ffi_zc_aes128_ecb_ctx_hp_mask",
			"rt_zc_aes128_ecb_ctx_hp_mask",
			256,
		),
		xaAirRtW1dZcFfiCtxWipeOne("rt_ffi_zc_aes128_ecb_ctx_wipe", "rt_zc_aes128_ecb_ctx_wipe", 256),
		xaAirRtW1dZcFfiCtxInitOne("rt_ffi_zc_aes256_ecb_ctx_init", "rt_zc_aes256_ecb_ctx_init", 320),
		xaAirRtW1dZcFfiCtxEcbOne(
			"rt_ffi_zc_aes256_ecb_ctx_encrypt_block",
			"rt_zc_aes256_ecb_ctx_encrypt_block",
			320,
		),
		xaAirRtW1dZcFfiCtxEcbOne(
			"rt_ffi_zc_aes256_ecb_ctx_hp_mask",
			"rt_zc_aes256_ecb_ctx_hp_mask",
			320,
		),
		xaAirRtW1dZcFfiCtxWipeOne("rt_ffi_zc_aes256_ecb_ctx_wipe", "rt_zc_aes256_ecb_ctx_wipe", 320),
		xaAirRtW1dZcFfiCtxInitOne("rt_ffi_zc_aes128_gcm_ctx_init", "rt_zc_aes128_gcm_ctx_init", 2048),
		xaAirRtW1dZcFfiCtxGcmOne("rt_ffi_zc_aes128_gcm_ctx_seal", "rt_zc_aes128_gcm_ctx_seal_ctx", nil),
		xaAirRtW1dZcFfiCtxGcmOne("rt_ffi_zc_aes128_gcm_ctx_open", "rt_zc_aes128_gcm_ctx_open_ctx", true),
		xaAirRtW1dZcFfiCtxGcmOne(
			"rt_ffi_zc_aes128_gcm_ctx_open_noclobb",
			"rt_zc_aes128_gcm_ctx_open_noclobb_ctx",
			true,
		),
		xaAirRtW1dZcFfiCtxWipeOne("rt_ffi_zc_aes128_gcm_ctx_wipe", "rt_zc_aes128_gcm_ctx_wipe", 2048),
		xaAirRtW1dZcFfiCtxInitOne("rt_ffi_zc_aes256_gcm_ctx_init", "rt_zc_aes256_gcm_ctx_init", 2048),
		xaAirRtW1dZcFfiCtxGcmOne("rt_ffi_zc_aes256_gcm_ctx_seal", "rt_zc_aes256_gcm_ctx_seal_ctx", nil),
		xaAirRtW1dZcFfiCtxGcmOne("rt_ffi_zc_aes256_gcm_ctx_open", "rt_zc_aes256_gcm_ctx_open_ctx", true),
		xaAirRtW1dZcFfiCtxGcmOne(
			"rt_ffi_zc_aes256_gcm_ctx_open_noclobb",
			"rt_zc_aes256_gcm_ctx_open_noclobb_ctx",
			true,
		),
		xaAirRtW1dZcFfiCtxWipeOne("rt_ffi_zc_aes256_gcm_ctx_wipe", "rt_zc_aes256_gcm_ctx_wipe", 2048),
		xaAirRtW1dZcFfi6argOne("rt_ffi_zc_hkdf_sha256_extract", "rt_zc_hkdf_sha256_extract_raw"),
		xaAirRtW1dZcFfi6argOne("rt_ffi_zc_hkdf_sha256_expand", "rt_zc_hkdf_sha256_expand_raw"),
		[]any{
			alSym("routine"),
			"rt_ffi_zc_hkdf_sha256_expand_label",
			[]any{
				[]any{alSym("sp"), alSym("val")},
				[]any{alSym("sl"), alSym("val")},
				[]any{alSym("lp"), alSym("val")},
				[]any{alSym("ll"), alSym("val")},
				[]any{alSym("cp"), alSym("val")},
				[]any{alSym("cl"), alSym("val")},
				[]any{alSym("op"), alSym("val")},
				[]any{alSym("ol"), alSym("val")},
			},
			alSym("val"),
			[]any{
				alSym("$x16"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				"rt_ffi_sb_cap_val",
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("args"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 64}}},
				[]any{
					alSym("$x14"),
					[]any{
						alSym("or"),
						[]any{
							alSym("=="),
							[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 0, alSym("sp"), alSym("sl")},
							0,
						},
						[]any{
							alSym("=="),
							[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 16, alSym("lp"), alSym("ll")},
							0,
						},
						[]any{
							alSym("=="),
							[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 32, alSym("cp"), alSym("cl")},
							0,
						},
						[]any{
							alSym("=="),
							[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 48, alSym("op"), alSym("ol")},
							0,
						},
					},
					[]any{alSym("fix-word"), []any{alSym("shl"), -1, 3}},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("fix-word"),
						[]any{
							alSym("shl"),
							[]any{
								alSym("call"),
								"rt_zc_hkdf_sha256_expand_label_raw",
								[]any{alSym("i64->ptr"), alSym("args")},
							},
							3,
						},
					},
				},
			},
		},
	}
}

// Unexpanded compact Wave 1 Data zero-copy borrowed-buffer crypto and lazy HW probe routines.
// local
func xaAirRtW1dZcCryptoRaw() any {
	return xaAirRtW1dConcat(
		[]any{
			xaAirRtW1dZcHwProbes(),
			xaAirRtW1dZcHelpers(),
			xaAirRtW1dZcKernels(),
			xaAirRtW1dZcCcBuiltins(),
			xaAirRtW1dZcCcStreamKernels(),
			xaAirRtW1dZcEcbCtxKernels(),
			xaAirRtW1dZcGcmCtxHelpers(),
			xaAirRtW1dZcGcmCtxKernels(),
			xaAirRtW1dZcHkdfMidstate(),
			xaAirRtW1dZcHkdf1blk(),
			xaAirRtW1dZcHkdfKernels(),
			xaAirRtW1dZcFfiWrappers(),
			xaAirRtW1dZcFfiCtxHkdfWrappers(),
		},
	)
}

// Exported Wave 1 Data zero-copy borrowed-buffer crypto and lazy HW probe routines (eagerly expanded).
func xaAirRtW1dZcCryptoRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtW1dZcCryptoRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Lazy Wave 1 Data zero-copy borrowed-buffer crypto routines (expanded on demand when reachable).
func xaAirRtW1dZcCryptoRoutinesLazy() any {
	return xaAirRtW1nLazyList(xaAirRtW1dZcCryptoRaw(), alSym("w2p"), nil, nil)
}

// Runtime symbols rooted and exported by the zero-copy crypto verification `.o` / MIR dump CLIs.
// local
func xaAirRtW1dZcTestRoots() any {
	return []any{
		"rt_zc_aes128_gcm_seal_ctx",
		"rt_zc_aes128_gcm_open_ctx",
		"rt_zc_aes128_gcm_open_noclobb_ctx",
		"rt_zc_aes256_gcm_seal_ctx",
		"rt_zc_aes256_gcm_open_ctx",
		"rt_zc_aes256_gcm_open_noclobb_ctx",
		"rt_zc_chacha20_poly1305_seal_ctx",
		"rt_zc_chacha20_poly1305_open_ctx",
		"rt_zc_chacha20_poly1305_open_noclobb_ctx",
		"rt_zc_sha256_raw",
		"rt_zc_hmac_sha256_raw",
		"rt_zc_hmac_sha256_trunc_raw",
		"rt_zc_aes128_ecb_block_raw",
		"rt_zc_aes256_ecb_block_raw",
		"rt_zc_chacha20_block_raw",
		"rt_zc_chacha20_hp_mask_raw",
		"rt_zc_chacha20_xor_raw",
		"rt_zc_aes128_ecb_ctx_init",
		"rt_zc_aes128_ecb_ctx_encrypt_block",
		"rt_zc_aes128_ecb_ctx_hp_mask",
		"rt_zc_aes128_ecb_ctx_wipe",
		"rt_zc_aes256_ecb_ctx_init",
		"rt_zc_aes256_ecb_ctx_encrypt_block",
		"rt_zc_aes256_ecb_ctx_hp_mask",
		"rt_zc_aes256_ecb_ctx_wipe",
		"rt_zc_aes128_gcm_ctx_init",
		"rt_zc_aes128_gcm_ctx_seal_ctx",
		"rt_zc_aes128_gcm_ctx_open_ctx",
		"rt_zc_aes128_gcm_ctx_open_noclobb_ctx",
		"rt_zc_aes128_gcm_ctx_wipe",
		"rt_zc_aes256_gcm_ctx_init",
		"rt_zc_aes256_gcm_ctx_seal_ctx",
		"rt_zc_aes256_gcm_ctx_open_ctx",
		"rt_zc_aes256_gcm_ctx_open_noclobb_ctx",
		"rt_zc_aes256_gcm_ctx_wipe",
		"rt_zc_hkdf_sha256_extract_raw",
		"rt_zc_hkdf_sha256_expand_raw",
		"rt_zc_hkdf_sha256_expand_label_raw",
		"rt_zc_zero_bytes",
		"rt_w1d_aead_hw_flags",
		"rt_w1d_sha256_hw_flag",
		"rt_w1d_aead_tag_eq",
	}
}

// Filter out HW leaf stub functions from `fns` so CT dumps keep HW leaves external for audited leaf summaries.
// local
func xaAirRtW1dZcFilterStubs(fns any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		afn := alHead(fns)
		nm := alStr(xaAirFnName(afn))
		stub := alOr(
			xaAirVHasAttrP(xaAirFnAttrs(afn), "a64-aead-hw"),
			func() any {
				return (!(member(
					nm,
					[]any{
						"rt_aead_hw_probe",
						"rt_aead_aes128_ecb_hw",
						"rt_aead_aes256_ecb_hw",
						"rt_aead_aes128_gcm_hw",
						"rt_aead_aes256_gcm_hw",
						"rt_aead_aes128_gcm_fast_hw",
						"rt_aead_aes256_gcm_fast_hw",
						"rt_aead_chacha20_avx2",
						"rt_aead_chacha20_avx512",
						"rt_aead_chacha20_block_hw",
						"rt_aead_chacha20_xor_hw",
						"rt_sha256_blocks_shani",
					},
				) == nil))
			},
		)
		return xaAirRtW1dZcFilterStubs(
			alTail(fns),
			func() any { if alTruthy(stub) { return acc }; return alCons(afn, acc) }(),
		)
	}
}

// Parse CLI args, shake `rt_zc_*` call tree (optionally filtering HW stubs), optimize, and preintern data.
// local
// !caps: (!io !fs-rw)
func xaAirRtW1dZcPrep(dropStubsP any) any {
	args := xaObjCliAfterDd(sysArgv())
	tname := alHead(args)
	o2P := alEqual(alHead(alTail(args)), "-O2")
	outPath := nth(2, args)
	td := xaTgtLookup(tname)
	_tchk := func() any { if (td == nil) { return func() any { panic(alCat("zc-cli: unknown target ", tname)) }() }; return true }()
	forms := xaAirRtFullMergedFormsFor(td)
	maps := xaAirRtRawBuildMapsAndLbls(
		forms,
		map[any]any{},
		map[any]any{},
		xaAirRtDefaultSigs(),
		nil,
		map[any]any{},
	)
	lmap := xaAirRtAddTrampLbls(nth(4, maps))
	vis := xaAirRtRawWorklistIndexed(
		xaAirRtW1dZcTestRoots(),
		map[any]any{},
		nth(1, maps),
		nth(0, maps),
		td,
		xaAirRtBcloTable(),
		nil,
	)
	dr := xaAirRtSplitModItems(xaAirRtRawFilterForms(forms, vis, nil), nil, nil)
	fns0 := xaAirLFixEffectsOpts(xaAirRtLowerRoutines(alTail(dr), td, nth(2, maps)), true)
	fns1 := func() any { if alTruthy(dropStubsP) { return xaAirRtW1dZcFilterStubs(fns0, nil) }; return fns0 }()
	lmod0 := xaAirMkMod("xa_rt_zc_test", xaAirRtRawLiveData(alHead(dr), vis, nil), fns1, []any{"privileged"})
	lmodr := func() any { if alTruthy(o2P) { return xaAirOptLMod(lmod0) }; return xaAirOk(lmod0) }()
	lmod := func() any { if alTruthy(xaAirErrP(lmodr)) { return func() any { panic(alCat("zc-cli opt: ", alStr(alTail(lmodr)))) }() }; return alTail(lmodr) }()
	cmod0 := func() any { if alTruthy(o2P) { return xaCmodSetO2(xaCmodNew(), []any{true, nil, nil, nil}) }; return xaCmodNew() }()
	return []any{td, o2P, outPath, lmod, lmap, xaAirPreinternDataLoop(xaAirModData(lmod), cmod0)}
}

// Compiler CLI entry (`--call xa-air-rt-w1d-zc-emit-test-obj-cli -- <target> <-O1|-O2> <out.o>`) for runtime tests.
// !caps: (!io !fs-rw)
func xaAirRtW1dZcEmitTestObjCli() any {
	pr := xaAirRtW1dZcPrep(nil)
	td := nth(0, pr)
	o2P := nth(1, pr)
	outPath := nth(2, pr)
	lmod := nth(3, pr)
	lmap := nth(4, pr)
	cmod1 := nth(5, pr)
	if alTruthy(xaTgtX64P(td)) {
		cr := xaBeX64CompileModFullOpts(lmod, lmap, cmod1, (!alTruthy(o2P)), true, true, true)
		_chk := func() any { if alTruthy(xaAirErrP(cr)) { return func() any { panic(alCat("zc-emit-x64: ", alStr(alTail(cr)))) }() }; return true }()
		hw := xaAppendFast(
			xaRtAeadX64Ir(),
			xaAppendFast(reverse(xaAirM4bTrampShaniOnlyIr(nil)), reverse(xaRtX64DetectSse41Onto(nil))),
		)
		code := xaNormInsts(xaAppendFast(hw, xaObjFlattenIrsRev(alHead(alTail(cr)), nil)))
		rtd := reverse(
			xaAsm(
				xaRtDataQ("rt_has_sse41", 0, xaRtDataQ("rt_has_sha_ni", 0, xaRtDataQ("rt_cli_envp", 0, nil))),
				align16(),
				label("m4b_shani_shuf"),
				xaRtActEmitU32sOnto([]any{66051, 67438087, 134810123, 202182159}),
				align16(),
				label("m4b_shani_k32"),
				xaRtActEmitU32sOnto(xaRtActShaKList()),
				align8(),
			),
		)
		dat := xaNormInsts(xaAppendFast(rtd, xaBuildUserData(alHead(alTail(alTail(cr))))))
		gdefs := alCons("rt_x64_detect_sha_ni", alCons("rt_has_sha_ni", xaAirRtW1dZcTestRoots()))
		defs := xaObjX64CollectDefs(dat, xaObjX64CollectDefs(code, map[any]any{}))
		xaObjWriteFile(
			outPath,
			xaObjElfEmit(
				xaEmitX64ObjBundle(
					code,
					dat,
					0,
					gdefs,
					xaObjX64CollectExts(code, defs, map[any]any{}, nil),
					[]any{alCons(alSym("target"), td)},
				),
			),
		)
	} else {
		cr := xaBeA64CompileModFullOpts(lmod, lmap, cmod1, (!alTruthy(o2P)), true, true, true)
		_chk := func() any { if alTruthy(xaAirErrP(cr)) { return func() any { panic(alCat("zc-emit-a64: ", alStr(alTail(cr)))) }() }; return true }()
		code := xaAppendFast(
			xaBeA64TrampSbRawIr(nil, true, nil, nil),
			xaObjFlattenIrsRev(alHead(alTail(cr)), nil),
		)
		udata := xaBeA64X86dataToA64Loop(xaBuildUserData(alHead(alTail(alTail(cr)))), nil)
		refs := xaObjA64CollectRefLbls(udata, xaObjA64CollectRefLbls(code, map[any]any{}))
		dat := xaAppendFast(
			xaObjA64ShakeRtDataLoop(xaBeA64RtDataGlobalsBaseTgt(td, nil), refs, nil, nil, nil, nil),
			udata,
		)
		bundle := xaBeA64EmitObjBundle(
			code,
			dat,
			0,
			alCons("rt_has_sha_ni", xaAirRtW1dZcTestRoots()),
			nil,
			td,
			[]any{alCons(alSym("lib-p"), true)},
		)
		xaObjWriteFile(
			outPath,
			func() any { if alTruthy(xaTgtAppleP(td)) { return xaObjMachoEmit(bundle) }; return xaObjElfEmit(bundle) }(),
		)
	}
	return 0
}

// Compiler CLI entry (`--call xa-air-rt-w1d-zc-dump-mir-cli -- <target> <-O1|-O2> <out.airdump>`) for `--ct-rt`.
// !caps: (!io !fs-rw !try)
func xaAirRtW1dZcDumpMirCli() any {
	pr := xaAirRtW1dZcPrep(true)
	td := nth(0, pr)
	o2P := nth(1, pr)
	outPath := nth(2, pr)
	lmod := nth(3, pr)
	lmap := nth(4, pr)
	cmod1 := nth(5, pr)
	vres := xaAirVerifyModOpts(lmod, true)
	_vchk := func() any { if (nth(0, vres) == nil) { return func() any { panic(alCat("zc-dump verify: ", alStr(nth(1, vres)))) }() }; return true }()
	dm := xaBeX64BuildDataMapLoop(xaAirModData(lmod), map[any]any{})
	lfuncs := xaAirModFuncs(lmod)
	x64P := xaTgtX64P(td)
	root := func() any { if alTruthy(x64P) { return xaBeX64MirDumpRoot() }; return xaBeA64MirDumpRoot() }()
	mstr := func() any {
		if alTruthy(x64P) {
			if alTruthy(o2P) {
				return "\"rt-zc-o2\""
			} else {
				return "\"rt-zc-o1\""
			}
		} else if alTruthy(o2P) {
			return "\"rt-zc-a64-o2\""
		} else {
			return "\"rt-zc-a64-o1\""
		}
	}()
	smir := func() any {
		if alTruthy(x64P) {
			return xaDumpAirMirFnsLoop(lfuncs, lmap, dm, cmod1, nil, nil, alCons("(\n", nil))
		} else {
			return xaDumpAirA64FnsLoop(
				lfuncs,
				lmap,
				dm,
				cmod1,
				xaAirRaTargetA64(),
				map[any]any{},
				nil,
				alCons("(\n", nil),
			)
		}
	}()
	xaDumpAirA64Write(
		outPath,
		[]any{xaCat5("(", root, " ", mstr, "\nnil\n"), xaAirPrintMod(lmod), "\n", smir, ")\n"},
	)
	return 0
}

