// [Alien pure view (go) | 18 fns, 0 structs | 3 effectful]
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
				[]any{
					[]any{alSym("p"), alSym("i64")},
					[]any{alSym("n"), alSym("i64")},
					[]any{alSym("max_n"), alSym("i64")},
					[]any{alSym("req_nonnull"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("n"), 0},
						[]any{alSym(">"), alSym("n"), alSym("max_n")},
					},
					[]any{alSym("ret"), 1},
				},
				[]any{
					alSym("impl"),
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("let"),
							[]any{[]any{alSym("pn"), alSym("i64"), []any{alSym("and"), alSym("p"), 72057594037927935}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("pn"), 0},
									[]any{
										alSym("or"),
										[]any{alSym("!="), alSym("req_nonnull"), 0},
										[]any{alSym(">"), alSym("n"), 0},
									},
								},
								[]any{alSym("ret"), 1},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">"), alSym("n"), 0},
									[]any{
										alSym("or"),
										[]any{alSym("u<"), []any{alSym("+"), alSym("pn"), alSym("n")}, alSym("pn")},
										[]any{alSym("u>"), []any{alSym("+"), alSym("pn"), alSym("n")}, 72057594037927935},
									},
								},
								[]any{alSym("ret"), 1},
							},
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("p"), 0},
								[]any{
									alSym("or"),
									[]any{alSym("!="), alSym("req_nonnull"), 0},
									[]any{alSym(">"), alSym("n"), 0},
								},
							},
							[]any{alSym("ret"), 1},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("n"), 0},
								[]any{alSym("u<"), []any{alSym("+"), alSym("p"), alSym("n")}, alSym("p")},
							},
							[]any{alSym("ret"), 1},
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_zc_overlaps",
				[]any{
					[]any{alSym("a"), alSym("i64")},
					[]any{alSym("alen"), alSym("i64")},
					[]any{alSym("b"), alSym("i64")},
					[]any{alSym("blen"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
				[]any{
					alSym("impl"),
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("an"), alSym("i64"), []any{alSym("and"), alSym("a"), 72057594037927935}},
								[]any{alSym("bn"), alSym("i64"), []any{alSym("and"), alSym("b"), 72057594037927935}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">"), alSym("alen"), 0},
									[]any{alSym(">"), alSym("blen"), 0},
									[]any{alSym("u<"), alSym("an"), []any{alSym("+"), alSym("bn"), alSym("blen")}},
									[]any{alSym("u<"), alSym("bn"), []any{alSym("+"), alSym("an"), alSym("alen")}},
								},
								[]any{alSym("ret"), 1},
							},
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("alen"), 0},
								[]any{alSym(">"), alSym("blen"), 0},
								[]any{alSym("u<"), alSym("a"), []any{alSym("+"), alSym("b"), alSym("blen")}},
								[]any{alSym("u<"), alSym("b"), []any{alSym("+"), alSym("a"), alSym("alen")}},
							},
							[]any{alSym("ret"), 1},
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_zc_partial_overlaps",
				[]any{
					[]any{alSym("a"), alSym("i64")},
					[]any{alSym("alen"), alSym("i64")},
					[]any{alSym("b"), alSym("i64")},
					[]any{alSym("blen"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
				[]any{
					alSym("impl"),
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("an"), alSym("i64"), []any{alSym("and"), alSym("a"), 72057594037927935}},
								[]any{alSym("bn"), alSym("i64"), []any{alSym("and"), alSym("b"), 72057594037927935}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("an"), alSym("bn")},
									[]any{alSym(">"), alSym("alen"), 0},
									[]any{alSym(">"), alSym("blen"), 0},
									[]any{alSym("u<"), alSym("an"), []any{alSym("+"), alSym("bn"), alSym("blen")}},
									[]any{alSym("u<"), alSym("bn"), []any{alSym("+"), alSym("an"), alSym("alen")}},
								},
								[]any{alSym("ret"), 1},
							},
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("a"), alSym("b")},
								[]any{alSym(">"), alSym("alen"), 0},
								[]any{alSym(">"), alSym("blen"), 0},
								[]any{alSym("u<"), alSym("a"), []any{alSym("+"), alSym("b"), alSym("blen")}},
								[]any{alSym("u<"), alSym("b"), []any{alSym("+"), alSym("a"), alSym("alen")}},
							},
							[]any{alSym("ret"), 1},
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("routine"),
				"rt_zc_zero_bytes",
				[]any{[]any{alSym("p"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
				alSym("->"),
				nil,
				[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc"), alSym("noinline")},
				[]any{alSym("if"), []any{alSym("<="), alSym("n"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("impl"),
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("p"), 72057594037927935}, 0},
							[]any{alSym("ret")},
						},
					},
					[]any{
						alSym("portable"),
						[]any{alSym("if"), []any{alSym("=="), alSym("p"), 0}, []any{alSym("ret")}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("i"), alSym("i64"), 0}},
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
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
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
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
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
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("fence")},
			},
		},
		[]any{xaAirRtW1dZcAeadCheckOne(nil), xaAirRtW1dZcAeadCheckOne(true)},
	)
}

// Borrowed-buffer zero-copy AES-128/256-GCM, ChaCha20-Poly1305, SHA-256, and HMAC-SHA256 kernels (zero GC/TC/alloc).
// local
func xaAirRtW1dZcKernels() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_zc_aes_gcm_seal_k",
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
						[]any{alSym("call"), "rt_zc_aead_check_seal", alSym("args"), alSym("klen"), alSym("ctx")},
						0,
					},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("slen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 40}}},
					[]any{alSym("store"), alSym("i64"), alSym("ctx"), 64, 0},
					[]any{alSym("store"), alSym("i64"), alSym("ctx"), 80, 12},
					[]any{alSym("store"), alSym("i64"), alSym("ctx"), 88, 0},
					[]any{alSym("store"), alSym("i64"), alSym("ctx"), 96, 0},
					[]any{alSym("store"), alSym("i64"), alSym("ctx"), 104, 0},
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
		[]any{
			alSym("routine"),
			"rt_zc_aes_gcm_open_k",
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
					[]any{alSym("store"), alSym("i64"), alSym("ctx"), 64, 1},
					[]any{alSym("store"), alSym("i64"), alSym("ctx"), 72, alSym("fl")},
					[]any{alSym("store"), alSym("i64"), alSym("ctx"), 80, 12},
					[]any{alSym("store"), alSym("i64"), alSym("ctx"), 88, 0},
					[]any{alSym("store"), alSym("i64"), alSym("ctx"), 96, 0},
					[]any{alSym("store"), alSym("i64"), alSym("ctx"), 104, 0},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 2}, 0},
						[]any{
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
						},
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
		},
		[]any{
			alSym("routine"),
			"rt_zc_aes128_gcm_seal_ctx",
			[]any{[]any{alSym("args"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{alSym("tailcall"), "rt_zc_aes_gcm_seal_k", alSym("args"), 16, 10},
		},
		[]any{
			alSym("routine"),
			"rt_zc_aes128_gcm_open_ctx",
			[]any{[]any{alSym("args"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{alSym("tailcall"), "rt_zc_aes_gcm_open_k", alSym("args"), 16, 10},
		},
		[]any{
			alSym("routine"),
			"rt_zc_aes256_gcm_seal_ctx",
			[]any{[]any{alSym("args"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{alSym("tailcall"), "rt_zc_aes_gcm_seal_k", alSym("args"), 32, 14},
		},
		[]any{
			alSym("routine"),
			"rt_zc_aes256_gcm_open_ctx",
			[]any{[]any{alSym("args"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{alSym("tailcall"), "rt_zc_aes_gcm_open_k", alSym("args"), 32, 14},
		},
		[]any{
			alSym("routine"),
			"rt_zc_cc_aead_hw",
			[]any{[]any{alSym("ctx"), alSym("ptr")}, []any{alSym("isdec"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{alSym("store"), alSym("i64"), alSym("ctx"), 64, alSym("isdec")},
			[]any{alSym("store"), alSym("i64"), alSym("ctx"), 72, 0},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("fl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 80}},
					[]any{alSym("ilen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 40}},
					[]any{alSym("rc"), alSym("i64"), -1},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 16}, 0},
						[]any{alSym(">"), alSym("ilen"), 512},
					},
					[]any{
						alSym("set!"),
						alSym("rc"),
						[]any{alSym("call"), "rt_aead_chacha20_avx512", []any{alSym("ptr->i64"), alSym("ctx")}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("rc"), 0},
					[]any{
						alSym("set!"),
						alSym("rc"),
						[]any{alSym("call"), "rt_aead_chacha20_avx2", []any{alSym("ptr->i64"), alSym("ctx")}},
					},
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
					[]any{alSym("kp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 0}},
					[]any{alSym("np"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 8}},
					[]any{alSym("dp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 48}},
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
				[]any{alSym("slen"), alSym("i64")},
				[]any{alSym("dp"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc"), alSym("noinline")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("otk"), alSym("ptr"), []any{alSym("alloca"), 64}},
					[]any{alSym("ctag"), alSym("ptr"), []any{alSym("alloca"), 16}},
					[]any{alSym("kp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 0}},
					[]any{alSym("np"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 8}},
					[]any{alSym("sp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 32}},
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
					alSym("let*"),
					[]any{
						[]any{
							alSym("ok"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_w1d_aead_tag_eq",
								[]any{alSym("ptr->i64"), alSym("ctag")},
								[]any{alSym("load"), alSym("i64"), alSym("ctx"), 56},
							},
						},
						[]any{alSym("mask"), alSym("i64"), []any{alSym("-"), 0, alSym("ok")}},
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
							alSym("mask"),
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
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{alSym("call"), "rt_zc_aead_check_seal", alSym("args"), 32, alSym("ctx")},
						0,
					},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("slen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ctx"), 40}},
						[]any{alSym("fl"), alSym("i64"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 68}, 0},
						[]any{
							alSym("progn"),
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
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{alSym("call"), "rt_zc_cc_seal_sw_inner", alSym("ctx"), alSym("slen")},
							},
						},
						[]any{alSym("call-void"), "rt_w1d_aes_scrub_stack"},
						[]any{alSym("ret"), alSym("rc")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_zc_chacha20_poly1305_open_ctx",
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
						[]any{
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
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{alSym("call"), "rt_zc_cc_open_sw_inner", alSym("ctx"), alSym("slen"), alSym("dp")},
							},
						},
						[]any{alSym("call-void"), "rt_w1d_aes_scrub_stack"},
						[]any{alSym("ret"), alSym("rc")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_zc_sha256_raw",
			[]any{
				[]any{alSym("mp"), alSym("i64")},
				[]any{alSym("mlen"), alSym("i64")},
				[]any{alSym("op"), alSym("i64")},
				[]any{alSym("ocap"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("if"),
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
				[]any{alSym("ret"), -1},
			},
			[]any{alSym("call-void"), "rt_sha256_raw", alSym("mp"), alSym("mlen"), alSym("op")},
			[]any{alSym("ret"), 32},
		},
		[]any{
			alSym("routine"),
			"rt_zc_hmac_sha256_raw",
			[]any{
				[]any{alSym("kp"), alSym("i64")},
				[]any{alSym("klen"), alSym("i64")},
				[]any{alSym("mp"), alSym("i64")},
				[]any{alSym("mlen"), alSym("i64")},
				[]any{alSym("op"), alSym("i64")},
				[]any{alSym("ocap"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("if"),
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
				[]any{alSym("ret"), -1},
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
	}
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
			[]any{
				[]any{alSym("kp"), alSym("i64")},
				[]any{alSym("np"), alSym("i64")},
				[]any{alSym("ctr"), alSym("i64")},
				[]any{alSym("outp"), alSym("i64")},
				[]any{alSym("fl"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 102}, 0},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 40}}},
					[]any{alSym("store"), alSym("i64"), alSym("ctx"), 0, alSym("kp")},
					[]any{alSym("store"), alSym("i64"), alSym("ctx"), 8, alSym("np")},
					[]any{alSym("store"), alSym("i64"), alSym("ctx"), 16, alSym("ctr")},
					[]any{alSym("store"), alSym("i64"), alSym("ctx"), 24, alSym("outp")},
					[]any{alSym("store"), alSym("i64"), alSym("ctx"), 32, alSym("fl")},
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
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("ptr->i64"), alSym("args")}, 0},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("kp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 0}},
					[]any{alSym("klen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 8}},
					[]any{alSym("ctr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 16}},
					[]any{alSym("np"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 24}},
					[]any{alSym("nlen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 32}},
					[]any{alSym("op"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 40}},
					[]any{alSym("ocap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 48}},
				},
				[]any{
					alSym("if"),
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
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("fl"), alSym("i64"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 102}, 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 40}}},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 0, alSym("kp")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 8, alSym("np")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 16, alSym("ctr")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 24, alSym("op")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 32, alSym("fl")},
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
				[]any{alSym("kp"), alSym("i64")},
				[]any{alSym("klen"), alSym("i64")},
				[]any{alSym("sp"), alSym("i64")},
				[]any{alSym("slen"), alSym("i64")},
				[]any{alSym("mp"), alSym("i64")},
				[]any{alSym("mcap"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("if"),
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
				[]any{alSym("ret"), -1},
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
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 102}, 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 40}}},
						[]any{alSym("store"), alSym("i64"), alSym("ctx"), 0, alSym("kp")},
						[]any{alSym("store"), alSym("i64"), alSym("ctx"), 8, []any{alSym("+"), alSym("sp"), 4}},
						[]any{alSym("store"), alSym("i64"), alSym("ctx"), 16, alSym("ctr")},
						[]any{alSym("store"), alSym("i64"), alSym("ctx"), 24, []any{alSym("ptr->i64"), alSym("blk")}},
						[]any{alSym("store"), alSym("i64"), alSym("ctx"), 32, alSym("fl")},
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
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("ptr->i64"), alSym("args")}, 0},
				[]any{alSym("ret"), -1},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("kp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 0}},
					[]any{alSym("klen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 8}},
					[]any{alSym("ctr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 16}},
					[]any{alSym("np"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 24}},
					[]any{alSym("nlen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 32}},
					[]any{alSym("sp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 40}},
					[]any{alSym("slen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 48}},
					[]any{alSym("dp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 56}},
					[]any{alSym("dcap"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("args"), 64}},
				},
				[]any{
					alSym("if"),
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
					[]any{alSym("ret"), -1},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("slen"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("if"),
					[]any{
						alSym(">"),
						[]any{
							alSym("+"),
							alSym("ctr"),
							[]any{alSym("+"), []any{alSym("shr"), []any{alSym("-"), alSym("slen"), 1}, 6}, 1},
						},
						4294967296,
					},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("if"),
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
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("fl"), alSym("i64"), []any{alSym("call"), "rt_w1d_aead_hw_flags"}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 102}, 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("ctx"), alSym("ptr"), []any{alSym("alloca"), 56}}},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 0, alSym("kp")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 8, alSym("np")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 16, alSym("ctr")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 24, alSym("sp")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 32, alSym("slen")},
							[]any{alSym("store"), alSym("i64"), alSym("ctx"), 40, alSym("dp")},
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

// Boxed `!ffi` fallback helpers and all 11 zero-copy wrappers (Tier-1 sandbox enforcement + Wasm32 [4096, top] bounds).
// local
func xaAirRtW1dZcFfiWrappers() any {
	return xaAppendFast(
		[]any{
			[]any{
				alSym("routine"),
				"rt_ffi_zc_wasm_span_ok",
				[]any{[]any{alSym("p"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("impl"),
					[]any{
						alSym("wasm32"),
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym(">"), alSym("n"), 1073741824}},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("top"),
									alSym("i64"),
									[]any{alSym("shl"), []any{alSym("call"), "rt_wasm_memory_size"}, 16},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("n"), 0},
								[]any{
									alSym("ret"),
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
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("u<"), alSym("p"), 4096},
									[]any{alSym("u>"), alSym("p"), alSym("top")},
									[]any{alSym("u>"), alSym("n"), []any{alSym("-"), alSym("top"), alSym("p")}},
								},
								[]any{alSym("ret"), 0},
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
					[]any{alSym("args"), alSym("i64")},
					[]any{alSym("off"), alSym("i64")},
					[]any{alSym("pv"), alSym("val")},
					[]any{alSym("nv"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
						[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("nv")}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("args")},
						alSym("off"),
						alSym("p"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("args")},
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
						[]any{alSym("m"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("mp")}},
						[]any{alSym("mn"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("ml")}},
						[]any{alSym("o"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("op")}},
						[]any{alSym("on"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("oc")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("m"), alSym("mn")}, 0},
							[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("o"), alSym("on")}, 0},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -1, 3}}},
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
			[]any{
				alSym("routine"),
				"rt_ffi_zc_hmac_sha256",
				[]any{
					[]any{alSym("kp"), alSym("val")},
					[]any{alSym("kl"), alSym("val")},
					[]any{alSym("mp"), alSym("val")},
					[]any{alSym("ml"), alSym("val")},
					[]any{alSym("op"), alSym("val")},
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
						[]any{alSym("k"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("kp")}},
						[]any{alSym("kn"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("kl")}},
						[]any{alSym("m"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("mp")}},
						[]any{alSym("mn"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("ml")}},
						[]any{alSym("o"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("op")}},
						[]any{alSym("on"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("oc")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("k"), alSym("kn")}, 0},
							[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("m"), alSym("mn")}, 0},
							[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("o"), alSym("on")}, 0},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -1, 3}}},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{
								alSym("shl"),
								[]any{
									alSym("call"),
									"rt_zc_hmac_sha256_raw",
									alSym("k"),
									alSym("kn"),
									alSym("m"),
									alSym("mn"),
									alSym("o"),
									alSym("on"),
								},
								3,
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_ffi_zc_chacha20_hp_mask",
				[]any{
					[]any{alSym("kp"), alSym("val")},
					[]any{alSym("kl"), alSym("val")},
					[]any{alSym("sp"), alSym("val")},
					[]any{alSym("sl"), alSym("val")},
					[]any{alSym("mp"), alSym("val")},
					[]any{alSym("mc"), alSym("val")},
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
						[]any{alSym("k"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("kp")}},
						[]any{alSym("kn"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("kl")}},
						[]any{alSym("s"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("sp")}},
						[]any{alSym("sn"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("sl")}},
						[]any{alSym("m"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("mp")}},
						[]any{alSym("mn"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("mc")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("k"), alSym("kn")}, 0},
							[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("s"), alSym("sn")}, 0},
							[]any{alSym("=="), []any{alSym("call"), "rt_ffi_zc_wasm_span_ok", alSym("m"), alSym("mn")}, 0},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -1, 3}}},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{
								alSym("shl"),
								[]any{
									alSym("call"),
									"rt_zc_chacha20_hp_mask_raw",
									alSym("k"),
									alSym("kn"),
									alSym("s"),
									alSym("sn"),
									alSym("m"),
									alSym("mn"),
								},
								3,
							},
						},
					},
				},
			},
		},
		[]any{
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
						[]any{alSym("args"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 56}}},
						[]any{alSym("ctr"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("ctrv")}},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("args")}, 16, alSym("ctr")},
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
								[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 24, alSym("np"), alSym("nl")},
								0,
							},
							[]any{
								alSym("=="),
								[]any{alSym("call"), "rt_ffi_zc_pack2", alSym("args"), 40, alSym("op"), alSym("oc")},
								0,
							},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -1, 3}}},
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
						[]any{alSym("args"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 72}}},
						[]any{alSym("ctr"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("ctrv")}},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("args")}, 16, alSym("ctr")},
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
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -1, 3}}},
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
				[]any{alSym("routine"), "rt_ffi_zc_chacha20_poly1305_seal"},
				"rt_zc_chacha20_poly1305_seal_ctx",
				nil,
			),
			xaAirRtW1dZcFfiAeadOne(
				[]any{alSym("routine"), "rt_ffi_zc_chacha20_poly1305_open"},
				"rt_zc_chacha20_poly1305_open_ctx",
				true,
			),
		},
	)
}

// Exported Wave 1 Data zero-copy borrowed-buffer crypto and lazy HW probe routines.
func xaAirRtW1dZcCryptoRoutines() any {
	return xaAirRtW1dConcat(
		[]any{
			xaAirRtW1dZcHwProbes(),
			xaAirRtW1dZcHelpers(),
			xaAirRtW1dZcKernels(),
			xaAirRtW1dZcCcBuiltins(),
			xaAirRtW1dZcCcStreamKernels(),
			xaAirRtW1dZcFfiWrappers(),
		},
	)
}

// Runtime symbols rooted and exported by the zero-copy crypto verification `.o` / MIR dump CLIs.
// local
func xaAirRtW1dZcTestRoots() any {
	return []any{
		"rt_zc_aes128_gcm_seal_ctx",
		"rt_zc_aes128_gcm_open_ctx",
		"rt_zc_aes256_gcm_seal_ctx",
		"rt_zc_aes256_gcm_open_ctx",
		"rt_zc_chacha20_poly1305_seal_ctx",
		"rt_zc_chacha20_poly1305_open_ctx",
		"rt_zc_sha256_raw",
		"rt_zc_hmac_sha256_raw",
		"rt_zc_chacha20_block_raw",
		"rt_zc_chacha20_hp_mask_raw",
		"rt_zc_chacha20_xor_raw",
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
						"rt_aead_aes128_gcm_hw",
						"rt_aead_aes256_gcm_hw",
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

