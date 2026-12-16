// [Alien pure view (go) | 34 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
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
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alList(xs ...any) []any { return xs }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }

// Emit configuration parsing, simulator RNG, and TC cleanup routines.
// local
func xaAcrRtCoreEnvAndTcCleanup() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_parse_env_u64",
			[]any{
				[]any{
					alSym("$x7"),
					alSym("key_ptr"),
					alSym("key_len"),
					alSym("def_val"),
					alSym("min_val"),
					alSym("max_val"),
				},
			},
			alSym("i64"),
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("vp"), alSym("i64")}, []any{alSym("vl"), alSym("i64")}},
				[]any{alSym("call"), "rt_w2p_env_get", alSym("key_ptr"), alSym("key_len")},
				[]any{
					alSym("$x14"),
					[]any{alSym("or"), []any{alSym("=="), alSym("vp"), 0}, []any{alSym("<="), alSym("vl"), 0}},
					alSym("def_val"),
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("acc"), 0, alSym("i"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("vl")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("c"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("vp")}, alSym("i")},
								},
							},
							[]any{
								alSym("$x14"),
								[]any{alSym("or"), []any{alSym("<"), alSym("c"), 48}, []any{alSym(">"), alSym("c"), 57}},
								alSym("def_val"),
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
										alSym("$x15"),
										[]any{alSym(">"), alSym("acc"), alSym("max_val")},
										alSym("acc"),
										alSym("max_val"),
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("$x14"), []any{alSym("<"), alSym("acc"), alSym("min_val")}, alSym("min_val")},
					[]any{alSym("$x14"), []any{alSym(">"), alSym("acc"), alSym("max_val")}, alSym("max_val")},
					[]any{alSym("ret"), alSym("acc")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_parse_sim_seed",
			nil,
			alSym("i64"),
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
					alSym("$x9"),
					[]any{alSym("acc"), 0, alSym("i"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("vl")},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("c"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("vp")}, alSym("i")},
								},
								alSym("digit"),
								[]any{alSym("-"), alSym("c"), 48},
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
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("rp"),
					[]any{alSym("sym-addr"), "acr_sim_rng"},
					alSym("x0"),
					[]any{alSym("@l"), alSym("rp"), 0},
					alSym("x1"),
					[]any{alSym("xor"), alSym("x0"), []any{alSym("shr"), alSym("x0"), 12}},
					alSym("x2"),
					[]any{alSym("xor"), alSym("x1"), []any{alSym("shl"), alSym("x1"), 25}},
					alSym("x3"),
					[]any{alSym("xor"), alSym("x2"), []any{alSym("shr"), alSym("x2"), 27}},
				},
				[]any{alSym("@s"), alSym("rp"), 0, alSym("x3")},
				[]any{alSym("ret"), []any{alSym("*"), alSym("x3"), 2685821657736338717}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_scrub_qwords",
			[]any{[]any{alSym("$x7"), alSym("p"), alSym("n")}},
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
						alSym("$x12"),
						[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, alSym("i"), 8, 0},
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
			[]any{alSym("call-void"), "rt_acr_scrub_qwords", []any{alSym("+"), alSym("tc"), 69968}, 4},
			[]any{alSym("call-void"), "rt_acr_scrub_qwords", []any{alSym("+"), alSym("tc"), 72704}, 126},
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
				alSym("$x9"),
				[]any{alSym("cur"), []any{alSym("@l"), []any{alSym("+"), alSym("tc"), 70064}, 0}},
				[]any{
					alSym("$x12"),
					alSym("cur"),
					[]any{
						alSym("progn"),
						[]any{alSym("@s"), []any{alSym("+"), alSym("tc"), 70064}, 0, 0},
						[]any{alSym("@s"), []any{alSym("+"), alSym("tc"), 74224}, 0, 0},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("cur"), 0},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("nxt"),
									[]any{alSym("@l"), alSym("cur"), 0},
									alSym("sz"),
									[]any{alSym("@l"), alSym("cur"), 8},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sz"), 1},
									[]any{
										alSym("progn"),
										[]any{alSym("@s"), alSym("cur"), 16, 0},
										[]any{alSym("@s"), alSym("cur"), 24, 0},
										[]any{alSym("@s"), alSym("cur"), 32, 0},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u>="), alSym("sz"), 4096},
										[]any{alSym("sys-void"), alSym("munmap"), alSym("cur"), alSym("sz")},
									},
								},
								[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
							},
						},
					},
				},
			},
			[]any{
				alSym("$x12"),
				[]any{alSym("@l"), []any{alSym("+"), alSym("tc"), 70080}, 0},
				[]any{alSym("@s"), []any{alSym("+"), alSym("tc"), 70080}, 0, 0},
			},
			[]any{
				alSym("$x12"),
				[]any{alSym("@l"), []any{alSym("+"), alSym("tc"), 73816}, 0},
				[]any{alSym("@s"), []any{alSym("+"), alSym("tc"), 73816}, 0, 0},
			},
			[]any{
				alSym("$x12"),
				[]any{alSym("@l"), []any{alSym("+"), alSym("tc"), 73824}, 0},
				[]any{alSym("@s"), []any{alSym("+"), alSym("tc"), 73824}, 0, 0},
			},
		},
	}
}

// Emit the cold-slot ledger and actor-region allocator.
// local
func xaAcrRtCoreSlabAlloc() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_slab_cold_push_locked",
			[]any{[]any{alSym("stk"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("cp"),
					[]any{alSym("sym-addr"), "acr_slab_cold_pages"},
					alSym("pg"),
					[]any{alSym("@l"), alSym("cp"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("pg"), 0},
						[]any{alSym(">="), []any{alSym("@l"), alSym("pg"), 8}, 510},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("np"), []any{alSym("sys"), alSym("mmap"), 0, 4096, 3, 34, -1, 0}},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("np"), 0}, []any{alSym("u>"), alSym("np"), -4096}},
							[]any{alSym("ret")},
						},
						[]any{alSym("@s"), alSym("np"), 0, alSym("pg")},
						[]any{alSym("@s"), alSym("np"), 8, 0},
						[]any{alSym("@s"), alSym("cp"), 0, alSym("np")},
						[]any{alSym("set!"), alSym("pg"), alSym("np")},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("cnt"), []any{alSym("@l"), alSym("pg"), 8}},
					[]any{
						alSym("storex"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("pg")},
						alSym("cnt"),
						8,
						16,
						alSym("stk"),
					},
					[]any{alSym("@s"), alSym("pg"), 8, []any{alSym("+"), alSym("cnt"), 1}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_slab_cold_pop_locked",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("cp"),
					[]any{alSym("sym-addr"), "acr_slab_cold_pages"},
					alSym("pg"),
					[]any{alSym("@l"), alSym("cp"), 0},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("pg"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("$x9"),
					[]any{alSym("cnt"), []any{alSym("@l"), alSym("pg"), 8}},
					[]any{
						alSym("$x11"),
						[]any{alSym("<="), alSym("cnt"), 0},
						[]any{alSym("@s"), alSym("cp"), 0, []any{alSym("@l"), alSym("pg"), 0}},
						[]any{alSym("sys-void"), alSym("munmap"), alSym("pg"), 4096},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("ni"),
							[]any{alSym("-"), alSym("cnt"), 1},
							alSym("stk"),
							[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pg")}, alSym("ni"), 8, 16},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("ni"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("@s"), alSym("cp"), 0, []any{alSym("@l"), alSym("pg"), 0}},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("pg"), 4096},
							},
							[]any{alSym("@s"), alSym("pg"), 8, alSym("ni")},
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
				alSym("$x8"),
				[]any{
					alSym("ssz"),
					[]any{alSym("@gla"), "acr_stack_bytes"},
					alSym("nsz"),
					[]any{alSym("@gla"), "acr_nursery_bytes"},
					alSym("slab"),
					[]any{alSym("@gla"), "acr_slab_enabled"},
				},
				[]any{
					alSym("$x13"),
					alSym("slab"),
					[]any{
						alSym("$x8"),
						[]any{
							alSym("slot_sz"),
							[]any{
								alSym("$x40"),
								alSym("ssz"),
								[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 147456, 135168},
								alSym("nsz"),
							},
							alSym("m"),
							[]any{alSym("sys"), alSym("mmap"), 0, alSym("slot_sz"), 3, 34, -1, 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
							[]any{alSym("ret"), 0, 0, 0, 0},
						},
						[]any{
							alSym("$x11"),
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
							[]any{alSym("sys-void"), alSym("munmap"), alSym("m"), alSym("slot_sz")},
							[]any{alSym("ret"), 0, 0, 0, 0},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("tc"),
								[]any{alSym("+"), alSym("m"), alSym("ssz")},
								alSym("ns"),
								[]any{alSym("+"), alSym("tc"), 123008},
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
					alSym("$x8"),
					[]any{
						alSym("slot_sz"),
						[]any{
							alSym("$x40"),
							alSym("ssz"),
							alSym("nsz"),
							[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 12288},
						},
						alSym("lk"),
						[]any{alSym("sym-addr"), "acr_slab_lock"},
						alSym("fp"),
						[]any{alSym("sym-addr"), "acr_slab_free"},
						alSym("stk"),
						0,
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("mw"),
							[]any{alSym("@l"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122896}, 0},
							alSym("mslot"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("mw"), 0},
								[]any{alSym("+"), []any{alSym("@l"), alSym("mw"), 48}, 124064},
								0,
							},
						},
						[]any{
							alSym("$x12"),
							alSym("mslot"),
							[]any{
								alSym("$x9"),
								[]any{
									alSym("b"),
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
								[]any{
									alSym("$x12"),
									alSym("b"),
									[]any{
										alSym("$x9"),
										[]any{alSym("ns"), []any{alSym("+"), alSym("b"), 896}},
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
					[]any{alSym("call-void"), "rt_acr_pool_lock", alSym("lk")},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("b"),
							[]any{
								alSym("call"),
								"rt_acr_glob_pop",
								alSym("fp"),
								[]any{alSym("sym-addr"), "acr_slab_batches"},
								112,
								120,
							},
						},
						[]any{
							alSym("$x12"),
							alSym("b"),
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_acr_slab_warm_add_locked", -1},
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
								[]any{
									alSym("$x9"),
									[]any{alSym("ns"), []any{alSym("+"), alSym("b"), 896}},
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
						alSym("$x9"),
						[]any{alSym("cstk"), []any{alSym("call"), "rt_acr_slab_cold_pop_locked"}},
						[]any{
							alSym("$x12"),
							alSym("cstk"),
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
								[]any{
									alSym("$x9"),
									[]any{alSym("ns"), []any{alSym("$x40"), alSym("cstk"), alSym("ssz"), 3456}},
									[]any{alSym("ret"), alSym("cstk"), 0, alSym("ns"), []any{alSym("+"), alSym("ns"), alSym("nsz")}},
								},
							},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("chunk_sz"), []any{alSym("*"), alSym("slot_sz"), 256}},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("cur"),
									[]any{alSym("@gl"), "acr_slab_cur"},
									alSym("end"),
									[]any{alSym("@gl"), "acr_slab_end"},
								},
								[]any{
									alSym("$x11"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("cur"), 0},
										[]any{alSym("u<="), []any{alSym("+"), alSym("cur"), alSym("slot_sz")}, alSym("end")},
									},
									[]any{alSym("set!"), alSym("stk"), alSym("cur")},
									[]any{alSym("@gs"), "acr_slab_cur", []any{alSym("+"), alSym("cur"), alSym("slot_sz")}},
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
									[]any{alSym("break")},
								},
								[]any{
									alSym("$x13"),
									[]any{alSym("@gl"), "acr_slab_growing"},
									[]any{
										alSym("progn"),
										[]any{alSym("@gsr"), "acr_slab_growing", 1},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
										[]any{
											alSym("$x9"),
											[]any{alSym("m"), []any{alSym("sys"), alSym("mmap"), 0, alSym("chunk_sz"), 3, 34, -1, 0}},
											[]any{alSym("call-void"), "rt_acr_pool_lock", alSym("lk")},
											[]any{alSym("@gsr"), "acr_slab_growing", 0},
											[]any{
												alSym("$x11"),
												[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
												[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
												[]any{alSym("ret"), 0, 0, 0, 0},
											},
											[]any{
												alSym("impl"),
												[]any{
													alSym("acr-lib"),
													[]any{alSym("call-void"), "rt_acr_lib_track", alSym("m"), alSym("chunk_sz")},
												},
											},
											[]any{alSym("@gs"), "acr_slab_end", []any{alSym("+"), alSym("m"), alSym("chunk_sz")}},
											[]any{alSym("@gs"), "acr_slab_cur", []any{alSym("+"), alSym("m"), alSym("slot_sz")}},
											[]any{alSym("set!"), alSym("stk"), alSym("m")},
											[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
											[]any{alSym("break")},
										},
									},
								},
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
								[]any{
									alSym("$x9"),
									[]any{alSym("spn"), 0},
									[]any{
										alSym("while"),
										[]any{alSym("!="), []any{alSym("@gla"), "acr_slab_growing"}, 0},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("spn"), 64},
											[]any{alSym("progn"), []any{alSym("spin-hint")}, []any{alSym("$x23"), alSym("spn"), 1}},
											[]any{
												alSym("progn"),
												[]any{alSym("sys-void"), alSym("sched_yield")},
												[]any{alSym("set!"), alSym("spn"), 0},
											},
										},
									},
								},
								[]any{alSym("call-void"), "rt_acr_pool_lock", alSym("lk")},
							},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("ns"), []any{alSym("+"), []any{alSym("+"), alSym("stk"), alSym("ssz")}, 3456}},
						[]any{alSym("ret"), alSym("stk"), 0, alSym("ns"), []any{alSym("+"), alSym("ns"), alSym("nsz")}},
					},
				},
			},
		},
	}
}

// Emit slot release and bounded slab reclamation on yield.
// local
func xaAcrRtCoreSlabRelease() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_free_actor_region",
			[]any{[]any{alSym("$x7"), alSym("stk"), alSym("tc"), alSym("ns"), alSym("rb"), alSym("ssz")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("stk"), 0}, []any{alSym("<="), alSym("ssz"), 0}},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("nsz"),
					[]any{alSym("@gla"), "acr_nursery_bytes"},
					alSym("slab"),
					[]any{alSym("@gla"), "acr_slab_enabled"},
					alSym("b"),
					[]any{alSym("+"), []any{alSym("+"), alSym("stk"), alSym("ssz")}, 2560},
					alSym("cns"),
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("slab"), 0},
						[]any{alSym("+"), alSym("tc"), 123008},
						[]any{alSym("+"), alSym("b"), 896},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("ns"), 0},
						[]any{alSym("!="), alSym("ns"), alSym("cns")},
					},
					[]any{alSym("call-void"), "rt_acr_nur_free", alSym("ns"), alSym("nsz")},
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
					alSym("$x12"),
					alSym("slab"),
					[]any{
						alSym("$x8"),
						[]any{
							alSym("lk"),
							[]any{alSym("sym-addr"), "acr_slab_lock"},
							alSym("fp"),
							[]any{alSym("sym-addr"), "acr_slab_free"},
							alSym("mw"),
							[]any{alSym("@l"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122896}, 0},
							alSym("mslot"),
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("mw"), 0},
								[]any{alSym("+"), []any{alSym("@l"), alSym("mw"), 48}, 124064},
								0,
							},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("!="), alSym("mslot"), 0},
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
						[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
						[]any{alSym("@s"), alSym("b"), 112, []any{alSym("@l"), alSym("fp"), 0}},
						[]any{alSym("@s"), alSym("fp"), 0, alSym("b")},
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
							alSym("$x40"),
							alSym("ssz"),
							[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 147456, 135168},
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
				[]any{
					alSym("xadd"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_act"}},
					0,
					1,
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_slab_detach_excess",
			[]any{[]any{alSym("$x7"), alSym("gb"), alSym("fp"), alSym("keep")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("bp"), alSym("gb"), alSym("sp"), alSym("fp"), alSym("room"), alSym("keep")},
				[]any{
					alSym("while"),
					[]any{alSym(">="), alSym("room"), 32},
					[]any{
						alSym("$x9"),
						[]any{alSym("b"), []any{alSym("@l"), alSym("bp"), 0}},
						[]any{alSym("if"), []any{alSym("=="), alSym("b"), 0}, []any{alSym("break")}},
						[]any{alSym("set!"), alSym("bp"), []any{alSym("+"), alSym("b"), 120}},
						[]any{alSym("$x24"), alSym("room"), 32},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("b"), []any{alSym("@l"), alSym("bp"), 0}},
					[]any{
						alSym("$x11"),
						[]any{alSym("!="), alSym("b"), 0},
						[]any{alSym("@s"), alSym("bp"), 0, []any{alSym("@l"), alSym("b"), 120}},
						[]any{alSym("call-void"), "rt_acr_slab_warm_add_locked", -32},
						[]any{alSym("ret"), alSym("b")},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("room"), 0},
					[]any{
						alSym("$x9"),
						[]any{alSym("s"), []any{alSym("@l"), alSym("sp"), 0}},
						[]any{alSym("if"), []any{alSym("=="), alSym("s"), 0}, []any{alSym("ret"), 0}},
						[]any{alSym("set!"), alSym("sp"), []any{alSym("+"), alSym("s"), 112}},
						[]any{alSym("$x24"), alSym("room"), 1},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("s"), []any{alSym("@l"), alSym("sp"), 0}},
					[]any{
						alSym("$x12"),
						alSym("s"),
						[]any{
							alSym("$x9"),
							[]any{alSym("last"), alSym("s"), alSym("k"), 1},
							[]any{
								alSym("while"),
								[]any{
									alSym("and"),
									[]any{alSym("<"), alSym("k"), 32},
									[]any{alSym("!="), []any{alSym("@l"), alSym("last"), 112}, 0},
								},
								[]any{alSym("set!"), alSym("last"), []any{alSym("@l"), alSym("last"), 112}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
							},
							[]any{alSym("@s"), alSym("sp"), 0, []any{alSym("@l"), alSym("last"), 112}},
							[]any{alSym("@s"), alSym("last"), 112, 0},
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
			[]any{[]any{alSym("$x7"), alSym("w"), alSym("wseq_s"), alSym("dl"), alSym("epfd")}},
			alSym("i64"),
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("@la"), alSym("w"), 32}, alSym("wseq_s")},
				[]any{alSym("ret"), 1},
			},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("dl"), 0},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_acr_now_ns"}}},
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
				alSym("impl"),
				[]any{alSym("acr-no-reactor"), []any{alSym("progn")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("epfd"), 0},
						[]any{
							alSym("if"),
							[]any{alSym(">"), []any{alSym("call"), "rt_w1s_ppoll_fd", alSym("epfd"), 1, 0}, 0},
							[]any{alSym("ret"), 1},
						},
					},
				},
			},
			[]any{alSym("ret"), 0},
		},
	}
}

// Set the idle reclaimer's optional epoll fd; no shard state exists in the actor-only variant.
// local
func xaAcrRtCoreIdleEpfd() any {
	return []any{
		alSym("impl"),
		[]any{alSym("acr-no-reactor"), []any{alSym("progn")}},
		[]any{
			alSym("portable"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("shs"), alSym("i64"), []any{alSym("@gla"), "acr_reactor_wshards"}},
					[]any{alSym("wid"), alSym("i64"), []any{alSym("@l"), alSym("w"), 72}},
					[]any{
						alSym("sh"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("shs"), 0},
								[]any{alSym(">="), alSym("wid"), 0},
								[]any{alSym("<"), alSym("wid"), []any{alSym("@gla"), "acr_reactor_nwshards"}},
							},
							[]any{alSym("+"), alSym("shs"), []any{alSym("shl"), alSym("wid"), 7}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("sh"), 0},
						[]any{alSym(">"), []any{alSym("@la"), alSym("sh"), 32}, 0},
					},
					[]any{alSym("set!"), alSym("epfd"), []any{alSym("@l"), alSym("sh"), 8}},
				},
			},
		},
	}
}

// Emit the idle slab reclamation path.
// local
func xaAcrRtCoreSlabIdle() any {
	return alQuasiquote(alList(alList(alSym("routine"), "rt_acr_slab_reclaim_idle", alList(alList(alSym("w"), alSym("i64")), alList(alSym("wseq_s"), alSym("i64")), alList(alSym("dl"), alSym("i64"))), alSym("->"), nil, alList(alSym("attrs"), alSym("noguard")), alList(alSym("if"), alList(alSym("=="), alList(alSym("@gla"), "acr_slab_enabled"), 0), alList(alSym("progn"), alList(alSym("call-void"), "rt_acr_msg_pool_trim_idle", alSym("w"), alSym("wseq_s"), alSym("dl"), -1), alList(alSym("call-void"), "rt_acr_old_pool_trim_idle", alSym("w"), alSym("wseq_s"), alSym("dl"), -1), alList(alSym("ret")))), alList(alSym("let*"), alList(alList(alSym("ssz"), alSym("i64"), alList(alSym("@gla"), "acr_stack_bytes")), alList(alSym("nsz"), alSym("i64"), alList(alSym("@gla"), "acr_nursery_bytes")), alList(alSym("slot_sz"), alSym("i64"), alList(alSym("+"), alList(alSym("+"), alSym("ssz"), alSym("nsz")), alList(alSym("if"), alList(alSym("=="), alList(alSym("arch-id")), 1), 16384, 12288))), alList(alSym("pcap"), alSym("i64"), alList(alSym("@gla"), "acr_pool_cap")), alList(alSym("nw_r"), alSym("i64"), alList(alSym("@gla"), "acr_nworkers")), alList(alSym("keep"), alSym("i64"), alList(alSym("if"), alList(alSym("<="), alSym("pcap"), 16), 0, alList(alSym("if"), alList(alSym(">"), alSym("nw_r"), 16), alList(alSym("shl"), alSym("nw_r"), 2), 64))), alList(alSym("warm"), alSym("i64"), alList(alSym("sym-addr"), "acr_slab_warm_count")), alList(alSym("lk"), alSym("i64"), alList(alSym("sym-addr"), "acr_slab_lock")), alList(alSym("gb"), alSym("i64"), alList(alSym("sym-addr"), "acr_slab_batches")), alList(alSym("fp"), alSym("i64"), alList(alSym("sym-addr"), "acr_slab_free")), alList(alSym("sp_buf"), alSym("i64"), alList(alSym("ptr->i64"), alList(alSym("alloca"), 256))), alList(alSym("epfd"), alSym("i64"), -1), alList(alSym("trim_ok"), alSym("i64"), 0)), alUnquote(xaAcrRtCoreIdleEpfd()), alList(alSym("if"), alList(alSym("<="), alSym("pcap"), 16), alList(alSym("let"), alList(alList(alSym("mslot"), alSym("i64"), alList(alSym("+"), alList(alSym("@l"), alSym("w"), 48), 124064))), alList(alSym("while"), alList(alSym("and"), alList(alSym(">"), alList(alSym("@l"), alSym("mslot"), 8), alSym("pcap")), alList(alSym("=="), alList(alSym("call"), "rt_acr_slab_reclaim_yield", alSym("w"), alSym("wseq_s"), alSym("dl"), alSym("epfd")), 0)), alList(alSym("let*"), alList(alList(alSym("b"), alSym("i64"), alList(alSym("@l"), alSym("mslot"), 0)), alList(alSym("nxt"), alSym("i64"), alList(alSym("@l"), alSym("b"), 112)), alList(alSym("s0"), alSym("i64"), alList(alSym("-"), alList(alSym("-"), alSym("b"), alSym("ssz")), 2560))), alList(alSym("@s"), alSym("mslot"), 0, alSym("nxt")), alList(alSym("@s"), alSym("mslot"), 8, alList(alSym("-"), alList(alSym("@l"), alSym("mslot"), 8), 1)), alList(alSym("call-void"), "rt_acr_madvise_inward", alSym("s0"), alList(alSym("+"), alSym("s0"), alSym("slot_sz"))), alList(alSym("call-void"), "rt_spin_lock", alSym("lk")), alList(alSym("call-void"), "rt_acr_slab_cold_push_locked", alSym("s0")), alList(alSym("call-void"), "rt_spin_unlock", alSym("lk")))))), alList(alSym("if"), alList(alSym("or"), alList(alSym(">"), alList(alSym("@la"), alSym("warm"), 0), alSym("keep")), alList(alSym("!="), alList(alSym("@gla"), "acr_tcp_batches"), 0)), alList(alSym("set!"), alSym("trim_ok"), alList(alSym("call"), "rt_acr_slab_trim_ready"))), alList(alSym("while"), alList(alSym("and"), alList(alSym("!="), alSym("trim_ok"), 0), alList(alSym(">"), alList(alSym("@la"), alSym("warm"), 0), alSym("keep")), alList(alSym("=="), alList(alSym("call"), "rt_acr_slab_reclaim_yield", alSym("w"), alSym("wseq_s"), alSym("dl"), alSym("epfd")), 0)), alList(alSym("let"), alList(alList(alSym("batch"), alSym("i64"), 0), alList(alSym("cnt"), alSym("i64"), 0)), alList(alSym("call-void"), "rt_spin_lock", alSym("lk")), alList(alSym("if"), alList(alSym("and"), alList(alSym("=="), alList(alSym("@la"), alSym("w"), 32), alSym("wseq_s")), alList(alSym(">"), alList(alSym("@l"), alSym("warm"), 0), alSym("keep"))), alList(alSym("set!"), alSym("batch"), alList(alSym("call"), "rt_acr_slab_detach_excess", alSym("gb"), alSym("fp"), alSym("keep")))), alList(alSym("call-void"), "rt_spin_unlock", alSym("lk")), alList(alSym("if"), alList(alSym("=="), alSym("batch"), 0), alList(alSym("break"))), alList(alSym("let"), alList(alList(alSym("cur"), alSym("i64"), alSym("batch"))), alList(alSym("while"), alList(alSym("!="), alSym("cur"), 0), alList(alSym("let"), alList(alList(alSym("nxt"), alSym("i64"), alList(alSym("@l"), alSym("cur"), 112)), alList(alSym("s0"), alSym("i64"), alList(alSym("-"), alList(alSym("-"), alSym("cur"), alSym("ssz")), 2560))), alList(alSym("call-void"), "rt_acr_madvise_inward", alSym("s0"), alList(alSym("+"), alSym("s0"), alSym("slot_sz"))), alList(alSym("if"), alList(alSym("<"), alSym("cnt"), 32), alList(alSym("progn"), alList(alSym("storex"), alSym("i64"), alList(alSym("i64->ptr"), alSym("sp_buf")), alSym("cnt"), 8, 0, alSym("s0")), alList(alSym("set!"), alSym("cnt"), alList(alSym("+"), alSym("cnt"), 1))), alList(alSym("progn"), alList(alSym("call-void"), "rt_spin_lock", alSym("lk")), alList(alSym("call-void"), "rt_acr_slab_cold_push_locked", alSym("s0")), alList(alSym("call-void"), "rt_spin_unlock", alSym("lk")))), alList(alSym("set!"), alSym("cur"), alSym("nxt"))))), alList(alSym("if"), alList(alSym(">"), alSym("cnt"), 0), alList(alSym("progn"), alList(alSym("call-void"), "rt_spin_lock", alSym("lk")), alList(alSym("let"), alList(alList(alSym("j"), alSym("i64"), 0)), alList(alSym("while"), alList(alSym("<"), alSym("j"), alSym("cnt")), alList(alSym("call-void"), "rt_acr_slab_cold_push_locked", alList(alSym("loadx"), alSym("i64"), alList(alSym("i64->ptr"), alSym("sp_buf")), alSym("j"), 8, 0)), alList(alSym("set!"), alSym("j"), alList(alSym("+"), alSym("j"), 1)))), alList(alSym("call-void"), "rt_spin_unlock", alSym("lk")))))), alList(alSym("let"), alList(alList(alSym("tlk"), alSym("i64"), alList(alSym("sym-addr"), "acr_tcp_lock")), alList(alSym("tgb"), alSym("i64"), alList(alSym("sym-addr"), "acr_tcp_batches")), alList(alSym("keep_b"), alSym("i64"), alList(alSym("if"), alList(alSym("<="), alSym("pcap"), 16), 0, alList(alSym("if"), alList(alSym(">"), alSym("nw_r"), 16), alList(alSym("shr"), alList(alSym("+"), alSym("nw_r"), 15), 4), 2)))), alList(alSym("while"), alList(alSym("and"), alList(alSym("!="), alSym("trim_ok"), 0), alList(alSym("!="), alList(alSym("@la"), alSym("tgb"), 0), 0), alList(alSym("=="), alList(alSym("call"), "rt_acr_slab_reclaim_yield", alSym("w"), alSym("wseq_s"), alSym("dl"), alSym("epfd")), 0)), alList(alSym("let"), alList(alList(alSym("tb"), alSym("i64"), 0)), alList(alSym("call-void"), "rt_spin_lock", alSym("tlk")), alList(alSym("if"), alList(alSym("=="), alList(alSym("@la"), alSym("w"), 32), alSym("wseq_s")), alList(alSym("let"), alList(alList(alSym("prev"), alSym("i64"), 0), alList(alSym("cur"), alSym("i64"), alList(alSym("@l"), alSym("tgb"), 0)), alList(alSym("seen"), alSym("i64"), 0)), alList(alSym("while"), alList(alSym("and"), alList(alSym("!="), alSym("cur"), 0), alList(alSym("<"), alSym("seen"), alSym("keep_b"))), alList(alSym("set!"), alSym("prev"), alSym("cur")), alList(alSym("set!"), alSym("cur"), alList(alSym("@l"), alList(alSym("+"), alSym("cur"), 122952), 0)), alList(alSym("set!"), alSym("seen"), alList(alSym("+"), alSym("seen"), 1))), alList(alSym("if"), alList(alSym("and"), alList(alSym("!="), alSym("cur"), 0), alList(alSym("=="), alList(alSym("@l"), alList(alSym("+"), alSym("cur"), 122992), 0), 0)), alList(alSym("let"), alList(alList(alSym("nxt"), alSym("i64"), alList(alSym("@l"), alList(alSym("+"), alSym("cur"), 122952), 0))), alList(alSym("if"), alList(alSym("=="), alSym("prev"), 0), alList(alSym("@s"), alSym("tgb"), 0, alSym("nxt")), alList(alSym("@s"), alList(alSym("+"), alSym("prev"), 122952), 0, alSym("nxt"))), alList(alSym("@s"), alList(alSym("+"), alSym("cur"), 122952), 0, 0), alList(alSym("set!"), alSym("tb"), alSym("cur")))))), alList(alSym("call-void"), "rt_spin_unlock", alSym("tlk")), alList(alSym("if"), alList(alSym("=="), alSym("tb"), 0), alList(alSym("break"))), alList(alSym("let"), alList(alList(alSym("c"), alSym("i64"), alSym("tb"))), alList(alSym("while"), alList(alSym("!="), alSym("c"), 0), alList(alSym("let"), alList(alList(alSym("nx"), alSym("i64"), alList(alSym("@l"), alList(alSym("+"), alSym("c"), 122944), 0))), alList(alSym("call-void"), "rt_acr_tc_drop_cold_pages", alSym("c")), alList(alSym("set!"), alSym("c"), alSym("nx"))))), alList(alSym("@s"), alList(alSym("+"), alSym("tb"), 122992), 0, 1), alList(alSym("call-void"), "rt_spin_lock", alSym("tlk")), alList(alSym("let"), alList(alList(alSym("tail"), alSym("i64"), alList(alSym("@l"), alSym("tgb"), 0))), alList(alSym("if"), alList(alSym("=="), alSym("tail"), 0), alList(alSym("@s"), alSym("tgb"), 0, alSym("tb")), alList(alSym("progn"), alList(alSym("while"), alList(alSym("!="), alList(alSym("@l"), alList(alSym("+"), alSym("tail"), 122952), 0), 0), alList(alSym("set!"), alSym("tail"), alList(alSym("@l"), alList(alSym("+"), alSym("tail"), 122952), 0))), alList(alSym("@s"), alList(alSym("+"), alSym("tail"), 122952), 0, alSym("tb"))))), alList(alSym("call-void"), "rt_spin_unlock", alSym("tlk"))))), alList(alSym("if"), alList(alSym("!="), alSym("trim_ok"), 0), alList(alSym("if"), alList(alSym("and"), alList(alSym("<="), alList(alSym("@la"), alSym("warm"), 0), alSym("keep")), alList(alSym("=="), alList(alSym("call"), "rt_acr_slab_reclaim_yield", alSym("w"), alSym("wseq_s"), alSym("dl"), alSym("epfd")), 0)), alList(alSym("@gsr"), "acr_slab_trim_ns", 0))), alList(alSym("call-void"), "rt_acr_msg_pool_trim_idle", alSym("w"), alSym("wseq_s"), alSym("dl"), alSym("epfd")), alList(alSym("call-void"), "rt_acr_old_pool_trim_idle", alSym("w"), alSym("wseq_s"), alSym("dl"), alSym("epfd")), alList(alSym("call-void"), "rt_acr_nur_pool_trim_idle", alSym("w"), alSym("wseq_s"), alSym("dl"), alSym("epfd"))))))
}

// Emit batch and TC acquisition plus cold-page advice.
// local
func xaAcrRtCoreTcPoolGet() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_glob_pop",
			[]any{[]any{alSym("$x7"), alSym("fp"), alSym("gbatch"), alSym("link"), alSym("blink")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("h"), []any{alSym("@l"), alSym("fp"), 0}},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), alSym("h"), 0},
					[]any{
						alSym("@s"),
						alSym("fp"),
						0,
						[]any{alSym("@l"), []any{alSym("+"), alSym("h"), alSym("link")}, 0},
					},
					[]any{alSym("ret"), alSym("h")},
				},
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("b"), []any{alSym("@l"), alSym("gbatch"), 0}},
				[]any{alSym("if"), []any{alSym("=="), alSym("b"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("@s"),
					alSym("gbatch"),
					0,
					[]any{alSym("@l"), []any{alSym("+"), alSym("b"), alSym("blink")}, 0},
				},
				[]any{
					alSym("@s"),
					alSym("fp"),
					0,
					[]any{alSym("@l"), []any{alSym("+"), alSym("b"), alSym("link")}, 0},
				},
				[]any{alSym("ret"), alSym("b")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tc_bump",
			[]any{[]any{alSym("cp"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("while"),
				[]any{alSym("=="), 0, 0},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("cur"),
						[]any{alSym("@la"), alSym("cp"), 0},
						alSym("slot"),
						[]any{alSym("and"), alSym("cur"), 63},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("cur"), 0}, []any{alSym("=="), alSym("slot"), 32}},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("_old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
						[]any{
							alSym("cas"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("cp")},
							0,
							alSym("cur"),
							[]any{alSym("+"), alSym("cur"), 1},
						},
						[]any{
							alSym("$x14"),
							alSym("ok"),
							[]any{
								alSym("+"),
								[]any{alSym("-"), alSym("cur"), alSym("slot")},
								[]any{alSym("*"), alSym("slot"), 135168},
							},
						},
					},
				},
			},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tc_get_ex",
			nil,
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("lk"),
					[]any{alSym("sym-addr"), "acr_tcp_lock"},
					alSym("fp"),
					[]any{alSym("sym-addr"), "acr_tcp_free"},
					alSym("batches"),
					[]any{alSym("sym-addr"), "acr_tcp_batches"},
					alSym("cp"),
					[]any{alSym("sym-addr"), "acr_tcp_cur"},
					alSym("mw"),
					[]any{alSym("@l"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122896}, 0},
					alSym("mslot"),
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("mw"), 0},
						[]any{alSym("+"), []any{alSym("@l"), alSym("mw"), 48}, 124088},
						0,
					},
				},
				[]any{
					alSym("$x12"),
					alSym("mslot"),
					[]any{
						alSym("$x9"),
						[]any{
							alSym("tc"),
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
						[]any{alSym("if"), []any{alSym("!="), alSym("tc"), 0}, []any{alSym("ret"), alSym("tc"), 0}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("@la"), alSym("fp"), 0}, 0},
						[]any{alSym("=="), []any{alSym("@la"), alSym("batches"), 0}, 0},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("tc"), []any{alSym("call"), "rt_acr_tc_bump", alSym("cp")}},
						[]any{alSym("if"), []any{alSym("!="), alSym("tc"), 0}, []any{alSym("ret"), alSym("tc"), 1}},
					},
				},
				[]any{alSym("call-void"), "rt_acr_pool_lock", alSym("lk")},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("tc"),
						[]any{alSym("call"), "rt_acr_glob_pop", alSym("fp"), alSym("batches"), 122944, 122952},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("!="), alSym("tc"), 0},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
						[]any{alSym("ret"), alSym("tc"), 0},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("$x9"),
						[]any{alSym("tc"), []any{alSym("call"), "rt_acr_tc_bump", alSym("cp")}},
						[]any{
							alSym("$x11"),
							[]any{alSym("!="), alSym("tc"), 0},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
							[]any{alSym("ret"), alSym("tc"), 1},
						},
					},
					[]any{
						alSym("$x13"),
						[]any{alSym("@gl"), "acr_tcp_growing"},
						[]any{
							alSym("progn"),
							[]any{alSym("@gsr"), "acr_tcp_growing", 1},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
							[]any{
								alSym("$x9"),
								[]any{alSym("m"), []any{alSym("sys"), alSym("mmap"), 0, 4325376, 3, 34, -1, 0}},
								[]any{alSym("call-void"), "rt_acr_pool_lock", alSym("lk")},
								[]any{alSym("@gsr"), "acr_tcp_growing", 0},
								[]any{
									alSym("$x11"),
									[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
									[]any{alSym("ret"), 0, 0},
								},
								[]any{
									alSym("impl"),
									[]any{
										alSym("acr-lib"),
										[]any{
											alSym("call-void"),
											"rt_acr_lib_track",
											alSym("m"),
											[]any{alSym("or"), 4325376, []any{alSym("shl"), 1, 62}},
										},
									},
								},
								[]any{alSym("@sr"), alSym("cp"), 0, []any{alSym("+"), alSym("m"), 1}},
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
								[]any{alSym("ret"), alSym("m"), 1},
							},
						},
					},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
					[]any{
						alSym("$x9"),
						[]any{alSym("spn"), 0},
						[]any{
							alSym("while"),
							[]any{alSym("!="), []any{alSym("@gla"), "acr_tcp_growing"}, 0},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("spn"), 64},
								[]any{alSym("progn"), []any{alSym("spin-hint")}, []any{alSym("$x23"), alSym("spn"), 1}},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("sched_yield")},
									[]any{alSym("set!"), alSym("spn"), 0},
								},
							},
						},
					},
					[]any{alSym("call-void"), "rt_acr_pool_lock", alSym("lk")},
				},
				[]any{alSym("ret"), 0, 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tc_get",
			nil,
			alSym("i64"),
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("tc"), alSym("i64")}, []any{alSym("_fresh"), alSym("i64")}},
				[]any{alSym("call"), "rt_acr_tc_get_ex"},
				[]any{alSym("ret"), alSym("tc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_madvise_pages",
			[]any{[]any{alSym("$x7"), alSym("lo"), alSym("hi"), alSym("pg")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("a"),
					[]any{
						alSym("and"),
						[]any{alSym("+"), alSym("lo"), []any{alSym("-"), alSym("pg"), 1}},
						[]any{alSym("-"), 0, alSym("pg")},
					},
					alSym("b"),
					[]any{alSym("and"), alSym("hi"), []any{alSym("-"), 0, alSym("pg")}},
				},
				[]any{alSym("if"), []any{alSym("u>="), alSym("a"), alSym("b")}, []any{alSym("ret"), 0}},
				[]any{
					alSym("ret"),
					[]any{alSym("call"), "rt_acr_madvise", alSym("a"), []any{alSym("-"), alSym("b"), alSym("a")}, 4},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_pagesz",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("pg"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_pgsz"}},
						0,
					},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("=="), alSym("pg"), 0},
					[]any{alSym("set!"), alSym("pg"), []any{alSym("call"), "rt_acr_probe_pagesz"}},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tc_pgsz"}},
						0,
						[]any{alSym("if"), []any{alSym("=="), alSym("pg"), 0}, -1, alSym("pg")},
					},
				},
				[]any{alSym("ret"), []any{alSym("if"), []any{alSym("<"), alSym("pg"), 0}, 0, alSym("pg")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_madvise_inward",
			[]any{[]any{alSym("$x7"), alSym("lo"), alSym("hi")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("pg"), 0},
				[]any{
					alSym("impl"),
					[]any{alSym("apple"), []any{alSym("set!"), alSym("pg"), 16384}},
					[]any{
						alSym("portable"),
						[]any{alSym("set!"), alSym("pg"), []any{alSym("call"), "rt_acr_pagesz"}},
					},
				},
				[]any{
					alSym("ret"),
					[]any{alSym("call"), "rt_acr_madvise_pages", alSym("lo"), alSym("hi"), alSym("pg")},
				},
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
				alSym("$x9"),
				[]any{
					alSym("pg"),
					0,
					alSym("room"),
					[]any{
						alSym("if"),
						[]any{
							alSym("u<"),
							[]any{alSym("@l"), []any{alSym("+"), alSym("tc"), 69936}, 0},
							[]any{alSym("@l"), []any{alSym("+"), alSym("tc"), 69944}, 0},
						},
						1,
						0,
					},
				},
				[]any{
					alSym("impl"),
					[]any{alSym("apple"), []any{alSym("set!"), alSym("pg"), 16384}},
					[]any{
						alSym("portable"),
						[]any{alSym("set!"), alSym("pg"), []any{alSym("call"), "rt_acr_pagesz"}},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("pg"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("$x12"),
					alSym("room"),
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
							[]any{alSym("+"), alSym("tc"), 73760},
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
	}
}

// Emit TC pooling, acquisition policy, and state snapshots.
// local
func xaAcrRtCoreTcPoolState() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_tc_put",
			[]any{[]any{alSym("tc"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("lk"),
					[]any{alSym("sym-addr"), "acr_tcp_lock"},
					alSym("fp"),
					[]any{alSym("sym-addr"), "acr_tcp_free"},
					alSym("mw"),
					[]any{alSym("@l"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122896}, 0},
					alSym("mslot"),
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("mw"), 0},
						[]any{alSym("+"), []any{alSym("@l"), alSym("mw"), 48}, 124088},
						0,
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("mslot"), 0},
						[]any{alSym(">="), []any{alSym("@gl"), "acr_tc_cache"}, 64},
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
				[]any{alSym("@s"), []any{alSym("+"), alSym("tc"), 122992}, 0, 0},
				[]any{alSym("@s"), []any{alSym("+"), alSym("tc"), 123000}, 0, 0},
				[]any{
					alSym("$x12"),
					[]any{alSym("@l"), []any{alSym("+"), alSym("tc"), 73816}, 0},
					[]any{alSym("@s"), []any{alSym("+"), alSym("tc"), 73816}, 0, 0},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("@l"), []any{alSym("+"), alSym("tc"), 73824}, 0},
					[]any{alSym("@s"), []any{alSym("+"), alSym("tc"), 73824}, 0, 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<="), []any{alSym("@gla"), "acr_pool_cap"}, 16},
					[]any{alSym("call-void"), "rt_acr_tc_drop_cold_pages", alSym("tc")},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), alSym("mslot"), 0},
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
				[]any{alSym("call-void"), "rt_acr_pool_lock", alSym("lk")},
				[]any{
					alSym("@s"),
					[]any{alSym("+"), alSym("tc"), 122944},
					0,
					[]any{alSym("@l"), alSym("fp"), 0},
				},
				[]any{alSym("@s"), alSym("fp"), 0, alSym("tc")},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tc_fresh",
			nil,
			alSym("i64"),
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("tc"), alSym("i64")}, []any{alSym("fresh"), alSym("i64")}},
				[]any{alSym("call"), "rt_acr_tc_alloc_ex"},
				[]any{alSym("if"), []any{alSym("=="), alSym("tc"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("fresh"), 0},
					[]any{alSym("call-void"), "rt_acr_clear_tc", alSym("tc")},
				},
				[]any{alSym("@s"), alSym("tc"), 0, alSym("tc")},
				[]any{alSym("ret"), alSym("tc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tc_alloc_ex",
			nil,
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("tc"), alSym("i64")}, []any{alSym("fresh"), alSym("i64")}},
				[]any{alSym("call"), "rt_acr_tc_get_ex"},
				[]any{
					alSym("$x12"),
					alSym("tc"),
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("fresh"), 0},
							[]any{alSym("@s"), []any{alSym("+"), alSym("tc"), 122992}, 0, 0},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("mslot"), []any{alSym("call"), "rt_acr_mag_slot", 124088}},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("mslot"), 0},
									[]any{alSym(">="), []any{alSym("@gl"), "acr_tc_cache"}, 64},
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
				},
				[]any{alSym("ret"), alSym("tc"), alSym("fresh")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tc_alloc",
			nil,
			alSym("i64"),
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("tc"), alSym("i64")}, []any{alSym("_fresh"), alSym("i64")}},
				[]any{alSym("call"), "rt_acr_tc_alloc_ex"},
				[]any{alSym("ret"), alSym("tc")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_fn_needs_tc",
			[]any{[]any{alSym("fn"), alSym("val")}},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("obj"),
					[]any{alSym("-"), []any{alSym("val->i64"), alSym("fn")}, 4},
					alSym("ns"),
					[]any{alSym("tc-load"), alSym("nursery-start")},
					alSym("hp"),
					[]any{alSym("hp-get")},
					alSym("os"),
					[]any{alSym("tc-load"), alSym("old-start")},
					alSym("ob"),
					[]any{alSym("tc-load"), alSym("old-bump")},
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
			alSym("i64"),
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
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 73696}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 73704}, 0},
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
			[]any{[]any{alSym("$x7"), alSym("tc"), alSym("b"), alSym("restore")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x13"),
				alSym("restore"),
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
					[]any{alSym("@s"), alSym("tc"), 0, alSym("tc")},
				},
			},
		},
	}
}

// Emit allocation and recycling for compact parked-actor blocks.
// local
func xaAcrRtCoreCompactBlocks() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_cblk_alloc",
			[]any{[]any{alSym("cls"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("lk"),
					[]any{alSym("sym-addr"), "acr_cblk_lock"},
					alSym("fp"),
					[]any{
						alSym("+"),
						[]any{alSym("sym-addr"), "acr_cblk_free"},
						[]any{alSym("shl"), alSym("cls"), 3},
					},
					alSym("gb"),
					[]any{
						alSym("+"),
						[]any{alSym("sym-addr"), "acr_cblk_batches"},
						[]any{alSym("shl"), alSym("cls"), 3},
					},
					alSym("bsz"),
					[]any{alSym("shl"), []any{alSym("+"), alSym("cls"), 1}, 6},
					alSym("mw"),
					[]any{alSym("@l"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122896}, 0},
					alSym("stc"),
					[]any{alSym("if"), []any{alSym("!="), alSym("mw"), 0}, []any{alSym("@l"), alSym("mw"), 48}, 0},
					alSym("mslot"),
					[]any{
						alSym("$x12"),
						alSym("stc"),
						[]any{alSym("+"), alSym("stc"), []any{alSym("+"), 124128, []any{alSym("shl"), alSym("cls"), 4}}},
						0,
					},
				},
				[]any{
					alSym("$x12"),
					alSym("mslot"),
					[]any{
						alSym("$x9"),
						[]any{
							alSym("mb"),
							[]any{alSym("call"), "rt_acr_mag_pop", alSym("mslot"), 0, 8, alSym("lk"), alSym("gb")},
						},
						[]any{alSym("$x14"), []any{alSym("!="), alSym("mb"), 0}, alSym("mb")},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("cls"), 31},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("ub"),
									[]any{
										alSym("call"),
										"rt_acr_mag_pop",
										[]any{alSym("+"), alSym("mslot"), 16},
										0,
										8,
										alSym("lk"),
										[]any{alSym("+"), alSym("gb"), 8},
									},
								},
								[]any{alSym("$x12"), alSym("ub"), []any{alSym("ret"), alSym("ub")}},
							},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("bp"),
								[]any{alSym("+"), alSym("stc"), 124640},
								alSym("p"),
								[]any{alSym("@l"), alSym("bp"), 0},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("p"), 0},
									[]any{
										alSym("u>"),
										[]any{alSym("+"), alSym("p"), alSym("bsz")},
										[]any{alSym("@l"), alSym("bp"), 8},
									},
								},
								[]any{
									alSym("$x9"),
									[]any{alSym("m"), []any{alSym("sys"), alSym("mmap"), 0, 262144, 3, 32802, -1, 0}},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
										[]any{alSym("ret"), 0},
									},
									[]any{alSym("set!"), alSym("p"), alSym("m")},
									[]any{
										alSym("impl"),
										[]any{alSym("acr-lib"), []any{alSym("call-void"), "rt_acr_lib_track", alSym("m"), 262144}},
									},
									[]any{alSym("@s"), alSym("bp"), 8, []any{alSym("+"), alSym("m"), 262144}},
								},
							},
							[]any{alSym("@s"), alSym("bp"), 0, []any{alSym("+"), alSym("p"), alSym("bsz")}},
							[]any{alSym("ret"), alSym("p")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_acr_pool_lock", alSym("lk")},
				[]any{
					alSym("$x9"),
					[]any{alSym("gbk"), []any{alSym("call"), "rt_acr_glob_pop", alSym("fp"), alSym("gb"), 0, 8}},
					[]any{
						alSym("$x12"),
						alSym("gbk"),
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
							[]any{alSym("ret"), alSym("gbk")},
						},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("p"),
						[]any{alSym("@gl"), "acr_cblk_ptr"},
						alSym("e"),
						[]any{alSym("@gl"), "acr_cblk_end"},
						alSym("drop_m"),
						0,
					},
					[]any{
						alSym("$x11"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("p"), 0},
							[]any{alSym("u>"), []any{alSym("+"), alSym("p"), alSym("bsz")}, alSym("e")},
						},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
						[]any{
							alSym("$x9"),
							[]any{alSym("m"), []any{alSym("sys"), alSym("mmap"), 0, 1048576, 3, 34, -1, 0}},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
								[]any{alSym("ret"), 0},
							},
							[]any{alSym("call-void"), "rt_acr_pool_lock", alSym("lk")},
							[]any{
								alSym("$x10"),
								alSym("p"),
								[]any{alSym("@gl"), "acr_cblk_ptr"},
								alSym("e"),
								[]any{alSym("@gl"), "acr_cblk_end"},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("p"), 0},
									[]any{alSym("u<="), []any{alSym("+"), alSym("p"), alSym("bsz")}, alSym("e")},
								},
								[]any{alSym("set!"), alSym("drop_m"), alSym("m")},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("p"), alSym("m")},
									[]any{
										alSym("impl"),
										[]any{alSym("acr-lib"), []any{alSym("call-void"), "rt_acr_lib_track", alSym("m"), 1048576}},
									},
									[]any{alSym("@gs"), "acr_cblk_end", []any{alSym("+"), alSym("m"), 1048576}},
								},
							},
						},
					},
					[]any{alSym("@gs"), "acr_cblk_ptr", []any{alSym("+"), alSym("p"), alSym("bsz")}},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("drop_m"), 0},
						[]any{alSym("sys-void"), alSym("munmap"), alSym("drop_m"), 1048576},
					},
					[]any{alSym("ret"), alSym("p")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_cblk_pop_free",
			[]any{[]any{alSym("cls"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("lk"),
					[]any{alSym("sym-addr"), "acr_cblk_lock"},
					alSym("fp"),
					[]any{
						alSym("+"),
						[]any{alSym("sym-addr"), "acr_cblk_free"},
						[]any{alSym("shl"), alSym("cls"), 3},
					},
					alSym("gb"),
					[]any{
						alSym("+"),
						[]any{alSym("sym-addr"), "acr_cblk_batches"},
						[]any{alSym("shl"), alSym("cls"), 3},
					},
					alSym("mslot"),
					[]any{
						alSym("call"),
						"rt_acr_mag_slot",
						[]any{alSym("+"), 124128, []any{alSym("shl"), alSym("cls"), 4}},
					},
				},
				[]any{
					alSym("$x12"),
					alSym("mslot"),
					[]any{
						alSym("$x9"),
						[]any{
							alSym("mb"),
							[]any{alSym("call"), "rt_acr_mag_pop", alSym("mslot"), 0, 8, alSym("lk"), alSym("gb")},
						},
						[]any{alSym("$x14"), []any{alSym("!="), alSym("mb"), 0}, alSym("mb")},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("@la"), alSym("fp"), 0}, 0},
						[]any{alSym("=="), []any{alSym("@la"), alSym("gb"), 0}, 0},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("$x9"),
					[]any{alSym("gbk"), []any{alSym("call"), "rt_acr_glob_pop", alSym("fp"), alSym("gb"), 0, 8}},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
					[]any{alSym("ret"), alSym("gbk")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_cblk_shrink",
			[]any{[]any{alSym("$x7"), alSym("act"), alSym("b"), alSym("ncls"), alSym("used_bytes")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("cls"),
					[]any{alSym("@l"), alSym("b"), 0},
					alSym("bp"),
					[]any{alSym("call"), "rt_acr_mag_slot", 124640},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("bp"), 0},
						[]any{alSym("<"), alSym("ncls"), 0},
						[]any{alSym(">="), alSym("ncls"), alSym("cls")},
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("newest"),
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("@l"), alSym("bp"), 0},
								[]any{alSym("+"), alSym("b"), []any{alSym("shl"), []any{alSym("+"), alSym("cls"), 1}, 6}},
							},
							1,
							0,
						},
						alSym("mslot"),
						[]any{
							alSym("call"),
							"rt_acr_mag_slot",
							[]any{alSym("+"), 124128, []any{alSym("shl"), alSym("ncls"), 4}},
						},
						alSym("has_free"),
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("mslot"), 0},
									[]any{alSym("!="), []any{alSym("@l"), alSym("mslot"), 0}, 0},
								},
								[]any{
									alSym("!="),
									[]any{
										alSym("@la"),
										[]any{
											alSym("+"),
											[]any{alSym("sym-addr"), "acr_cblk_batches"},
											[]any{alSym("shl"), alSym("ncls"), 3},
										},
										0,
									},
									0,
								},
								[]any{
									alSym("!="),
									[]any{
										alSym("@la"),
										[]any{
											alSym("+"),
											[]any{alSym("sym-addr"), "acr_cblk_free"},
											[]any{alSym("shl"), alSym("ncls"), 3},
										},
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
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("has_free"), 0},
							[]any{alSym("=="), []any{alSym("@l"), alSym("b"), 16}, 0},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("nb"), []any{alSym("call"), "rt_acr_cblk_pop_free", alSym("ncls")}},
							[]any{
								alSym("$x12"),
								alSym("nb"),
								[]any{
									alSym("progn"),
									[]any{
										alSym("memcpy"),
										[]any{alSym("i64->ptr"), alSym("nb")},
										[]any{alSym("i64->ptr"), alSym("b")},
										alSym("used_bytes"),
									},
									[]any{alSym("@s"), alSym("nb"), 0, alSym("ncls")},
									[]any{alSym("@s"), alSym("act"), 248, alSym("nb")},
									[]any{
										alSym("$x12"),
										alSym("newest"),
										[]any{alSym("@s"), alSym("bp"), 0, alSym("b")},
										[]any{alSym("call-void"), "rt_acr_cblk_free", alSym("b")},
									},
									[]any{alSym("ret")},
								},
							},
						},
					},
					[]any{
						alSym("$x12"),
						alSym("newest"),
						[]any{
							alSym("progn"),
							[]any{
								alSym("@s"),
								alSym("bp"),
								0,
								[]any{alSym("+"), alSym("b"), []any{alSym("shl"), []any{alSym("+"), alSym("ncls"), 1}, 6}},
							},
							[]any{alSym("@s"), alSym("b"), 0, alSym("ncls")},
						},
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
				alSym("$x8"),
				[]any{
					alSym("cls"),
					[]any{alSym("@l"), alSym("b"), 0},
					alSym("lk"),
					[]any{alSym("sym-addr"), "acr_cblk_lock"},
					alSym("fp"),
					[]any{
						alSym("+"),
						[]any{alSym("sym-addr"), "acr_cblk_free"},
						[]any{alSym("shl"), alSym("cls"), 3},
					},
					alSym("mw"),
					[]any{alSym("@l"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122896}, 0},
					alSym("mslot"),
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("mw"), 0},
						[]any{
							alSym("+"),
							[]any{alSym("@l"), alSym("mw"), 48},
							[]any{alSym("+"), 124128, []any{alSym("shl"), alSym("cls"), 4}},
						},
						0,
					},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), alSym("mslot"), 0},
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
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{alSym("@s"), alSym("b"), 0, []any{alSym("@l"), alSym("fp"), 0}},
				[]any{alSym("@s"), alSym("fp"), 0, alSym("b")},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
			},
		},
	}
}

// Emit the per-worker message-node magazine: a lock-free [head, count] list at sched TC+127600 that refills from
// and spills to acr_msg_batches in B-node batches (B = 32 x 4 KiB on x86-64, 8 x 16 KiB on AArch64), so steady fanout
// takes acr_msg_lock once per B nodes. A magazine keeps at most 2B nodes (256 KiB) warm per worker and is never trimmed;
// the global pool counts only nodes on acr_msg_head and acr_msg_batches (acr_msg_cnt = |head| + B * |batches|).
// local
func xaAcrRtCoreMsgMag() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_msg_mag",
			[]any{[]any{alSym("cap"), alSym("i64")}},
			alSym("i64"),
			[]any{alSym("if"), []any{alSym("<"), alSym("cap"), 512}, []any{alSym("ret"), 0}},
			[]any{alSym("tailcall"), "rt_acr_mag_slot", 127600},
		},
		[]any{
			alSym("routine"),
			"rt_acr_msg_node_init",
			[]any{[]any{alSym("$x7"), alSym("n"), alSym("nsz")}},
			alSym("i64"),
			[]any{alSym("@s"), alSym("n"), 0, 0},
			[]any{alSym("@s"), alSym("n"), 8, alSym("nsz")},
			[]any{alSym("@s"), alSym("n"), 16, 0},
			[]any{alSym("ret"), alSym("n")},
		},
		[]any{
			alSym("routine"),
			"rt_acr_msg_refill",
			[]any{[]any{alSym("$x7"), alSym("ms"), alSym("nsz")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("lk"),
					[]any{alSym("sym-addr"), "acr_msg_lock"},
					alSym("hd"),
					[]any{alSym("sym-addr"), "acr_msg_head"},
					alSym("gb"),
					[]any{alSym("sym-addr"), "acr_msg_batches"},
					alSym("ca"),
					[]any{alSym("sym-addr"), "acr_msg_cnt"},
					alSym("ga"),
					[]any{alSym("sym-addr"), "acr_msg_gact"},
					alSym("bsz"),
					[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 8, 32},
					alSym("fst"),
					0,
					alSym("n"),
					0,
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("@la"), alSym("gb"), 0}, 0},
						[]any{alSym("=="), []any{alSym("@la"), alSym("hd"), 0}, 0},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{alSym("@spin"), alSym("lk")},
				[]any{alSym("set!"), alSym("fst"), []any{alSym("@l"), alSym("gb"), 0}},
				[]any{
					alSym("$x12"),
					alSym("fst"),
					[]any{
						alSym("progn"),
						[]any{alSym("@s"), alSym("gb"), 0, []any{alSym("@l"), alSym("fst"), 8}},
						[]any{alSym("set!"), alSym("n"), alSym("bsz")},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("cur"), []any{alSym("@l"), alSym("hd"), 0}, alSym("lst"), 0},
						[]any{alSym("set!"), alSym("fst"), alSym("cur")},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("cur"), 0},
								[]any{alSym("<"), alSym("n"), alSym("bsz")},
							},
							[]any{
								alSym("$x10"),
								alSym("lst"),
								alSym("cur"),
								alSym("cur"),
								[]any{alSym("@l"), alSym("cur"), 0},
							},
							[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
						},
						[]any{alSym("$x12"), alSym("lst"), []any{alSym("@s"), alSym("lst"), 0, 0}},
						[]any{alSym("@s"), alSym("hd"), 0, alSym("cur")},
					},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), alSym("n"), 0},
					[]any{
						alSym("@s"),
						alSym("ca"),
						0,
						[]any{alSym("-"), []any{alSym("@l"), alSym("ca"), 0}, alSym("n")},
					},
					[]any{alSym("@s"), alSym("ga"), 0, []any{alSym("+"), []any{alSym("@l"), alSym("ga"), 0}, 1}},
				},
				[]any{alSym("@unspin"), alSym("lk")},
				[]any{alSym("if"), []any{alSym("=="), alSym("n"), 0}, []any{alSym("ret"), 0}},
				[]any{alSym("@s"), alSym("ms"), 0, []any{alSym("@l"), alSym("fst"), 0}},
				[]any{alSym("@s"), alSym("ms"), 8, []any{alSym("-"), alSym("n"), 1}},
				[]any{alSym("tailcall"), "rt_acr_msg_node_init", alSym("fst"), alSym("nsz")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_msg_spill",
			[]any{[]any{alSym("$x7"), alSym("ms"), alSym("cap"), alSym("nsz")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("b"),
					[]any{alSym("@l"), alSym("ms"), 0},
					alSym("lst"),
					[]any{alSym("@l"), alSym("ms"), 0},
					alSym("bsz"),
					[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 8, 32},
					alSym("i"),
					1,
					alSym("lk"),
					[]any{alSym("sym-addr"), "acr_msg_lock"},
					alSym("ca"),
					[]any{alSym("sym-addr"), "acr_msg_cnt"},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("bsz")},
					[]any{alSym("set!"), alSym("lst"), []any{alSym("@l"), alSym("lst"), 0}},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("@s"), alSym("ms"), 0, []any{alSym("@l"), alSym("lst"), 0}},
				[]any{
					alSym("@s"),
					alSym("ms"),
					8,
					[]any{alSym("-"), []any{alSym("@l"), alSym("ms"), 8}, alSym("bsz")},
				},
				[]any{alSym("@s"), alSym("lst"), 0, 0},
				[]any{alSym("@spin"), alSym("lk")},
				[]any{
					alSym("$x9"),
					[]any{alSym("cnt"), []any{alSym("@l"), alSym("ca"), 0}},
					[]any{
						alSym("if"),
						[]any{alSym("<="), []any{alSym("+"), alSym("cnt"), alSym("bsz")}, alSym("cap")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("gb"),
								[]any{alSym("sym-addr"), "acr_msg_batches"},
								alSym("ga"),
								[]any{alSym("sym-addr"), "acr_msg_gact"},
							},
							[]any{alSym("@s"), alSym("b"), 8, []any{alSym("@l"), alSym("gb"), 0}},
							[]any{alSym("@s"), alSym("gb"), 0, alSym("b")},
							[]any{alSym("@s"), alSym("ca"), 0, []any{alSym("+"), alSym("cnt"), alSym("bsz")}},
							[]any{alSym("@s"), alSym("ga"), 0, []any{alSym("+"), []any{alSym("@l"), alSym("ga"), 0}, 1}},
							[]any{alSym("@unspin"), alSym("lk")},
							[]any{alSym("ret")},
						},
					},
				},
				[]any{alSym("@unspin"), alSym("lk")},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("b"), 0},
					[]any{
						alSym("$x9"),
						[]any{alSym("nx"), []any{alSym("@l"), alSym("b"), 0}},
						[]any{alSym("sys-void"), alSym("munmap"), alSym("b"), alSym("nsz")},
						[]any{alSym("set!"), alSym("b"), alSym("nx")},
					},
				},
			},
		},
	}
}

// Emit ACR-dedicated message-node pool (page-size-aware 16 MiB default cap, overridable via
// ALIEN_ACR_MSG_POOL_CAP) and wire encoder so high-fanout non-immediate bursts reuse nodes without
// 256-node munmap TLB shootdowns or touching stock w2_par.
// local
func xaAcrRtCoreMsgPool() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_msg_alloc",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("nsz"),
					[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 4096},
					alSym("raw_cap"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_msg_cap"}},
						0,
					},
					alSym("cap"),
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("raw_cap"), 0},
						[]any{alSym("-"), alSym("raw_cap"), 1},
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 1024, 4096},
					},
					alSym("ms"),
					[]any{alSym("call"), "rt_acr_msg_mag", alSym("cap")},
				},
				[]any{
					alSym("$x12"),
					alSym("ms"),
					[]any{
						alSym("$x9"),
						[]any{alSym("h"), []any{alSym("$x6"), alSym("ms"), 0}},
						[]any{
							alSym("$x12"),
							alSym("h"),
							[]any{
								alSym("progn"),
								[]any{
									alSym("$x3"),
									[]any{alSym("i64->ptr"), alSym("ms")},
									0,
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("h")}, 0},
									8,
									[]any{
										alSym("-"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ms")}, 8},
										1,
									},
								},
								[]any{alSym("tailcall"), "rt_acr_msg_node_init", alSym("h"), alSym("nsz")},
							},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("r"), []any{alSym("call"), "rt_acr_msg_refill", alSym("ms"), alSym("nsz")}},
							[]any{alSym("if"), []any{alSym("!="), alSym("r"), 0}, []any{alSym("ret"), alSym("r")}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{
								alSym("!="),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_msg_head"}},
									0,
								},
								0,
							},
							[]any{
								alSym("!="),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_msg_batches"}},
									0,
								},
								0,
							},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("lk"), []any{alSym("sym-addr"), "acr_msg_lock"}, alSym("n"), 0},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 1},
									0,
								},
								[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
							},
							[]any{
								alSym("set!"),
								alSym("n"),
								[]any{
									alSym("call"),
									"rt_acr_glob_pop",
									[]any{alSym("sym-addr"), "acr_msg_head"},
									[]any{alSym("sym-addr"), "acr_msg_batches"},
									0,
									8,
								},
							},
							[]any{
								alSym("$x12"),
								alSym("n"),
								[]any{
									alSym("$x9"),
									[]any{
										alSym("ca"),
										[]any{alSym("sym-addr"), "acr_msg_cnt"},
										alSym("ga"),
										[]any{alSym("sym-addr"), "acr_msg_gact"},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("ca")},
										0,
										[]any{alSym("-"), []any{alSym("$x6"), alSym("ca"), 0}, 1},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("ga")},
										0,
										[]any{alSym("+"), []any{alSym("$x6"), alSym("ga"), 0}, 1},
									},
								},
							},
							[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 0},
							[]any{
								alSym("$x16"),
								[]any{alSym("!="), alSym("n"), 0},
								"rt_acr_msg_node_init",
								alSym("n"),
								alSym("nsz"),
							},
						},
					},
				},
				[]any{alSym("tailcall"), "rt_acr_msg_alloc_fresh", alSym("ms"), alSym("cap"), alSym("nsz")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_msg_alloc_fresh",
			[]any{[]any{alSym("$x7"), alSym("ms"), alSym("cap"), alSym("nsz")}},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("nsh"),
					[]any{alSym("if"), []any{alSym("=="), alSym("nsz"), 16384}, 14, 12},
					alSym("nper"),
					[]any{alSym("shr"), 65536, alSym("nsh")},
					alSym("bm"),
					[]any{alSym("sys"), alSym("mmap"), 0, 65536, 3, 34, -1, 0},
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("or"), []any{alSym("<="), alSym("bm"), 0}, []any{alSym("u>"), alSym("bm"), -4096}},
					"rt_w2p_msg_alloc",
					0,
				},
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
					alSym("$x12"),
					alSym("ms"),
					[]any{
						alSym("progn"),
						[]any{
							alSym("$x3"),
							[]any{alSym("i64->ptr"), alSym("ms")},
							0,
							[]any{alSym("+"), alSym("bm"), alSym("nsz")},
							8,
							[]any{alSym("-"), alSym("nper"), 1},
						},
						[]any{alSym("tailcall"), "rt_acr_msg_node_init", alSym("bm"), alSym("nsz")},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("lk"),
						[]any{alSym("sym-addr"), "acr_msg_lock"},
						alSym("hd"),
						[]any{alSym("sym-addr"), "acr_msg_head"},
						alSym("ca"),
						[]any{alSym("sym-addr"), "acr_msg_cnt"},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 1},
							0,
						},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("cnt"), []any{alSym("$x6"), alSym("ca"), 0}},
						[]any{
							alSym("if"),
							[]any{
								alSym("<"),
								[]any{alSym("+"), alSym("cnt"), []any{alSym("-"), alSym("nper"), 1}},
								alSym("cap"),
							},
							[]any{
								alSym("$x9"),
								[]any{alSym("ga"), []any{alSym("sym-addr"), "acr_msg_gact"}},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bm"), []any{alSym("-"), 65536, alSym("nsz")}}},
									0,
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("hd")},
									0,
									[]any{alSym("+"), alSym("bm"), alSym("nsz")},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("ca")},
									0,
									[]any{alSym("+"), alSym("cnt"), []any{alSym("-"), alSym("nper"), 1}},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("ga")},
									0,
									[]any{alSym("+"), []any{alSym("$x6"), alSym("ga"), 0}, 1},
								},
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 0},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 0},
								[]any{
									alSym("sys-void"),
									alSym("munmap"),
									[]any{alSym("+"), alSym("bm"), alSym("nsz")},
									[]any{alSym("-"), 65536, alSym("nsz")},
								},
							},
						},
					},
				},
				[]any{alSym("tailcall"), "rt_acr_msg_node_init", alSym("bm"), alSym("nsz")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_msg_free",
			[]any{[]any{alSym("msg"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("msg"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("fl"),
					[]any{alSym("$x6"), alSym("msg"), 16},
					alSym("ab"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 8},
					alSym("nsz"),
					[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 4096},
					alSym("raw_cap"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_msg_cap"}},
						0,
					},
					alSym("cap"),
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("raw_cap"), 0},
						[]any{alSym("-"), alSym("raw_cap"), 1},
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 1024, 4096},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("and"), alSym("fl"), 3746994889972252672}, 0},
						[]any{alSym("=="), alSym("ab"), alSym("nsz")},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("ms"), []any{alSym("call"), "rt_acr_msg_mag", alSym("cap")}},
						[]any{
							alSym("$x12"),
							alSym("ms"),
							[]any{
								alSym("$x9"),
								[]any{
									alSym("c"),
									[]any{
										alSym("+"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ms")}, 8},
										1,
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("msg")},
									0,
									[]any{alSym("$x6"), alSym("ms"), 0},
								},
								[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("ms")}, 0, alSym("msg"), 8, alSym("c")},
								[]any{
									alSym("if"),
									[]any{
										alSym("<"),
										alSym("c"),
										[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16, 64},
									},
									[]any{alSym("ret")},
								},
								[]any{alSym("tailcall"), "rt_acr_msg_spill", alSym("ms"), alSym("cap"), alSym("nsz")},
							},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("lk"),
								[]any{alSym("sym-addr"), "acr_msg_lock"},
								alSym("hd"),
								[]any{alSym("sym-addr"), "acr_msg_head"},
								alSym("ca"),
								[]any{alSym("sym-addr"), "acr_msg_cnt"},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 1},
									0,
								},
								[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
							},
							[]any{
								alSym("$x9"),
								[]any{alSym("cnt"), []any{alSym("$x6"), alSym("ca"), 0}},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("cnt"), alSym("cap")},
									[]any{
										alSym("$x9"),
										[]any{alSym("ga"), []any{alSym("sym-addr"), "acr_msg_gact"}},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("msg")},
											0,
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0},
										},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0, alSym("msg")},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("ca")},
											0,
											[]any{alSym("+"), alSym("cnt"), 1},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("ga")},
											0,
											[]any{alSym("+"), []any{alSym("$x6"), alSym("ga"), 0}, 1},
										},
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 0},
										[]any{alSym("ret")},
									},
								},
							},
							[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 0},
						},
					},
				},
				[]any{alSym("tailcall"), "rt_w2p_msg_free", alSym("msg")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_wire_encode",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("is_remote"), alSym("i64")}},
			alSym("i64"),
			[]any{alSym("call-void"), "rt_ext_bytes_prescan_no_host", []any{alSym("val->i64"), alSym("v")}},
			[]any{
				alSym("$x9"),
				[]any{alSym("msg"), []any{alSym("call"), "rt_acr_msg_alloc"}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("msg"), 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("est"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 56}}},
						[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
					},
					[]any{
						alSym("$x3"),
						alSym("ep"),
						0,
						alSym("msg"),
						8,
						0,
						16,
						[]any{
							alSym("-"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 8},
							24,
						},
						24,
						[]any{alSym("and"), alSym("is_remote"), 255},
						32,
						1,
						40,
						0,
						48,
						[]any{alSym("shr"), alSym("is_remote"), 8},
					},
					[]any{alSym("call-void"), "rt_w2p_enc_val", alSym("est"), alSym("v"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ep2"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("est")}},
							[]any{
								alSym("$x2"),
								alSym("fmsg"),
								[]any{alSym("load"), alSym("i64"), alSym("ep2"), 0},
								alSym("used"),
								[]any{alSym("load"), alSym("i64"), alSym("ep2"), 8},
								alSym("ek"),
								[]any{alSym("load"), alSym("i64"), alSym("ep2"), 40},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("fmsg"), 0},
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
								[]any{alSym("ret"), alSym("fmsg")},
							},
						},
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
										[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_unser"}},
									},
								},
							},
						},
						[]any{alSym("ret"), 0},
					},
				},
			},
		},
	}
}

// Emit ACR message-node pool shutdown drain (no-TC, for --acr --lib) and the hysteresis-gated idle trimmer.
// local
func xaAcrRtCoreMsgPoolMaint() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_msg_pool_drain",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("nsz"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 4096},
					},
					[]any{
						alSym("lp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_msg_lock"}},
					},
					[]any{
						alSym("$x2"),
						alSym("hd"),
						[]any{alSym("sym-addr"), "acr_msg_head"},
						alSym("gb"),
						[]any{alSym("sym-addr"), "acr_msg_batches"},
						alSym("cur"),
						0,
						alSym("bat"),
						0,
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), []any{alSym("xchg"), alSym("i64"), alSym("lp"), 0, 1}, 0},
					[]any{
						alSym("while"),
						[]any{alSym("!="), []any{alSym("load-acq"), alSym("i64"), alSym("lp"), 0}, 0},
						[]any{alSym("spin-hint")},
					},
				},
				[]any{
					alSym("$x10"),
					alSym("cur"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0},
					alSym("bat"),
					[]any{alSym("$x6"), alSym("gb"), 0},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("gb")}, 0, 0},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_msg_cnt"}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_msg_gact"}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_msg_trim_act"}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_msg_trim_ns"}},
					0,
					0,
				},
				[]any{alSym("store-rel"), alSym("i64"), alSym("lp"), 0, 0},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("bat"), 0},
					[]any{
						alSym("$x9"),
						[]any{alSym("nb"), []any{alSym("$x6"), alSym("bat"), 8}},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("bat"), 0},
							[]any{
								alSym("$x9"),
								[]any{alSym("nx"), []any{alSym("$x6"), alSym("bat"), 0}},
								[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("bat"), alSym("nsz")},
								[]any{alSym("set!"), alSym("bat"), alSym("nx")},
							},
						},
						[]any{alSym("set!"), alSym("bat"), alSym("nb")},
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
						[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("cur"), alSym("nsz")},
						[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
					},
				},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_msg_trim_ready",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("act"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_msg_gact"}},
						0,
					},
					alSym("now"),
					[]any{alSym("call"), "rt_acr_now_ns"},
					alSym("ts"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_msg_trim_ns"}},
						0,
					},
				},
				[]any{alSym("if"), []any{alSym("<="), alSym("now"), 0}, []any{alSym("ret"), 1}},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("ts"), 0},
						[]any{
							alSym("!="),
							alSym("act"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_msg_trim_act"}},
								0,
							},
						},
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_msg_trim_act"}},
						0,
						alSym("act"),
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_msg_trim_ns"}},
						0,
						alSym("now"),
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{alSym(">="), []any{alSym("-"), alSym("now"), alSym("ts")}, 250000000},
						1,
						0,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_msg_trim_due",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("keep"),
					[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 64, 256},
					alSym("ts"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_msg_trim_ns"}},
						0,
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("ts"), 0},
						[]any{
							alSym("<="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_msg_cnt"}},
								0,
							},
							alSym("keep"),
						},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_acr_now_ns"}},
						[]any{alSym("due"), alSym("i64"), []any{alSym("+"), alSym("ts"), 251000000}},
					},
					[]any{alSym("if"), []any{alSym("<="), alSym("now"), 0}, []any{alSym("ret"), 0}},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("due"), alSym("now")},
							alSym("due"),
							[]any{alSym("+"), alSym("now"), 10000000},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_msg_trim_detach",
			[]any{[]any{alSym("keep"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("lk"),
					[]any{alSym("sym-addr"), "acr_msg_lock"},
					alSym("hd"),
					[]any{alSym("sym-addr"), "acr_msg_head"},
					alSym("gb"),
					[]any{alSym("sym-addr"), "acr_msg_batches"},
					alSym("ca"),
					[]any{alSym("sym-addr"), "acr_msg_cnt"},
					alSym("batch"),
					0,
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 1},
						0,
					},
					[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("cnt"),
						[]any{alSym("$x6"), alSym("ca"), 0},
						alSym("b"),
						[]any{alSym("$x6"), alSym("gb"), 0},
					},
					[]any{
						alSym("$x11"),
						[]any{
							alSym("and"),
							[]any{alSym(">"), alSym("cnt"), alSym("keep")},
							[]any{alSym("!="), alSym("b"), 0},
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0},
								0,
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("gb")},
							0,
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("b")}, 8},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("ca")},
							0,
							[]any{
								alSym("-"),
								alSym("cnt"),
								[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 8, 32},
							},
						},
						[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 0},
						[]any{alSym("ret"), alSym("b")},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("cur"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0},
							alSym("n"),
							0,
						},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("cnt"), alSym("keep")},
								[]any{alSym("!="), alSym("cur"), 0},
								[]any{alSym("<"), alSym("n"), 64},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("nxt"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0, alSym("batch")},
								[]any{alSym("$x10"), alSym("batch"), alSym("cur"), alSym("cur"), alSym("nxt")},
								[]any{alSym("set!"), alSym("cnt"), []any{alSym("-"), alSym("cnt"), 1}},
								[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
							},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0, alSym("cur")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ca")}, 0, alSym("cnt")},
					},
				},
				[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 0},
				[]any{alSym("ret"), alSym("batch")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_msg_pool_trim_idle",
			[]any{[]any{alSym("$x7"), alSym("w"), alSym("wseq_s"), alSym("dl"), alSym("epfd")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("nsz"),
					[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 4096},
					alSym("keep"),
					[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 64, 256},
					alSym("ca"),
					[]any{alSym("sym-addr"), "acr_msg_cnt"},
					alSym("done"),
					0,
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("<="),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ca")}, 0},
						alSym("keep"),
					},
					[]any{alSym("ret")},
				},
				[]any{alSym("$x13"), []any{alSym("call"), "rt_acr_msg_trim_ready"}, []any{alSym("ret")}},
				[]any{
					alSym("while"),
					[]any{
						alSym(">"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ca")}, 0},
						alSym("keep"),
					},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("=="), alSym("w"), 0}, []any{alSym(">="), alSym("done"), 256}},
						[]any{alSym("ret")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("w"), 0},
							[]any{
								alSym("!="),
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
						[]any{alSym("ret")},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("batch"), []any{alSym("call"), "rt_acr_msg_trim_detach", alSym("keep")}},
						[]any{alSym("$x13"), alSym("batch"), []any{alSym("ret")}},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("batch"), 0},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("nxt"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("batch")}, 0},
								},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("batch"), alSym("nsz")},
								[]any{alSym("set!"), alSym("batch"), alSym("nxt")},
								[]any{alSym("$x23"), alSym("done"), 1},
							},
						},
					},
				},
			},
		},
	}
}

// Emit the sparse TC encoding used for parked actors.
// local
func xaAcrRtCoreSparseSnapshot() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_nz_range",
			[]any{[]any{alSym("$x7"), alSym("p"), alSym("n")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("i"), 0, alSym("c"), 0},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("$x12"),
						[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, alSym("i"), 8, 0},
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
			alSym("i64"),
			[]any{
				alSym("ret"),
				[]any{
					alSym("$x40"),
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
					[]any{alSym("call"), "rt_acr_nz_range", []any{alSym("+"), alSym("tc"), 69632}, 21},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_spk_pack",
			[]any{
				[]any{
					alSym("$x7"),
					alSym("p"),
					alSym("n"),
					alSym("bm"),
					alSym("bit0"),
					alSym("d"),
					alSym("lim"),
				},
			},
			alSym("i64"),
			[]any{alSym("if"), []any{alSym("=="), alSym("d"), 0}, []any{alSym("ret"), 0}},
			[]any{
				alSym("$x9"),
				[]any{alSym("i"), 0, alSym("q"), alSym("d")},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("v"),
							[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, alSym("i"), 8, 0},
						},
						[]any{
							alSym("$x12"),
							alSym("v"),
							[]any{
								alSym("$x8"),
								[]any{
									alSym("bit"),
									[]any{alSym("+"), alSym("bit0"), alSym("i")},
									alSym("wp"),
									[]any{alSym("+"), alSym("bm"), []any{alSym("shl"), []any{alSym("shr"), alSym("bit"), 6}, 3}},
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
										alSym("$x20"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wp")}, 0},
										1,
										[]any{alSym("and"), alSym("bit"), 63},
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
			[]any{[]any{alSym("$x7"), alSym("p"), alSym("n"), alSym("bm"), alSym("bit0"), alSym("q0")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("i"), 0, alSym("q"), alSym("q0")},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("bit"),
							[]any{alSym("+"), alSym("bit0"), alSym("i")},
							alSym("sh"),
							[]any{alSym("and"), alSym("bit"), 63},
							alSym("room"),
							[]any{alSym("-"), 64, alSym("sh")},
							alSym("take"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), []any{alSym("-"), alSym("n"), alSym("i")}, alSym("room")},
								[]any{alSym("-"), alSym("n"), alSym("i")},
								alSym("room"),
							},
							alSym("wv0"),
							[]any{
								alSym("shr"),
								[]any{
									alSym("$x6"),
									[]any{alSym("+"), alSym("bm"), []any{alSym("shl"), []any{alSym("shr"), alSym("bit"), 6}, 3}},
									0,
								},
								alSym("sh"),
							},
							alSym("wv"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("take"), 64},
								[]any{alSym("and"), alSym("wv0"), []any{alSym("-"), []any{alSym("shl"), 1, alSym("take")}, 1}},
								alSym("wv0"),
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("wv"), 0},
							[]any{
								alSym("storex"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("p")},
								[]any{alSym("+"), alSym("i"), []any{alSym("ctz"), alSym("wv")}},
								8,
								0,
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("q")}, 0},
							},
							[]any{alSym("set!"), alSym("q"), []any{alSym("+"), alSym("q"), 8}},
							[]any{
								alSym("set!"),
								alSym("wv"),
								[]any{alSym("and"), alSym("wv"), []any{alSym("-"), alSym("wv"), 1}},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("take")}},
					},
				},
				[]any{alSym("ret"), alSym("q")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_snap_sparse",
			[]any{[]any{alSym("$x7"), alSym("tc"), alSym("s"), alSym("restore"), alSym("lim")}},
			alSym("i64"),
			[]any{
				alSym("$x13"),
				alSym("restore"),
				[]any{
					alSym("progn"),
					[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("s")}, 0, 0, 8, 0},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("d0"),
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
							alSym("d1"),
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
							alSym("d2"),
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
							alSym("d3"),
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
				alSym("$x8"),
				[]any{
					alSym("q0"),
					[]any{
						alSym("call"),
						"rt_acr_spk_unpack",
						[]any{alSym("+"), alSym("tc"), 122880},
						14,
						alSym("s"),
						0,
						[]any{alSym("+"), alSym("s"), 16},
					},
					alSym("q1"),
					[]any{
						alSym("call"),
						"rt_acr_spk_unpack",
						[]any{alSym("+"), alSym("tc"), 8},
						63,
						alSym("s"),
						14,
						alSym("q0"),
					},
					alSym("q2"),
					[]any{
						alSym("call"),
						"rt_acr_spk_unpack",
						[]any{alSym("+"), alSym("tc"), 63392},
						4,
						alSym("s"),
						77,
						alSym("q1"),
					},
					alSym("q3"),
					[]any{
						alSym("call"),
						"rt_acr_spk_unpack",
						[]any{alSym("+"), alSym("tc"), 65472},
						8,
						alSym("s"),
						81,
						alSym("q2"),
					},
					alSym("q4"),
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
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 0, alSym("tc")},
				[]any{alSym("ret"), alSym("q4")},
			},
		},
	}
}

// Emit stack detachment and restoration routines.
// local
func xaAcrRtCoreStackImage() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_stk_detach",
			[]any{[]any{alSym("$x7"), alSym("act"), alSym("atc"), alSym("blk")}},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("stk"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40},
					alSym("top"),
					[]any{
						alSym("+"),
						[]any{
							alSym("+"),
							alSym("stk"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 48},
						},
						2560,
					},
					alSym("srsp"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 24},
					alSym("used"),
					[]any{alSym("-"), alSym("top"), alSym("srsp")},
					alSym("prev"),
					alSym("srsp"),
					alSym("fp"),
					[]any{
						alSym("$x6"),
						[]any{
							alSym("+"),
							alSym("srsp"),
							[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, 40, 0},
						},
						0,
					},
					alSym("sv"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("atc"), 122920}},
						0,
					},
					alSym("cap"),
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
				[]any{
					alSym("$x14"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("$x6"), alSym("blk"), 24}, 0},
						[]any{alSym("!="), []any{alSym("$x6"), alSym("atc"), 128}, 0},
					},
					0,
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
					[]any{
						alSym("$x10"),
						alSym("prev"),
						alSym("fp"),
						alSym("fp"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0},
					},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("soff"),
						[]any{
							alSym("+"),
							64,
							[]any{alSym("and"), []any{alSym("+"), []any{alSym("$x6"), alSym("blk"), 16}, 15}, -16},
						},
						alSym("hkey"),
						[]any{alSym("and"), []any{alSym("$x6"), alSym("blk"), 56}, 1099511627775},
						alSym("hinted"),
						[]any{alSym("shr"), []any{alSym("$x6"), alSym("blk"), 56}, 40},
						alSym("dend"),
						[]any{
							alSym("call"),
							"rt_acr_dimg_store",
							alSym("act"),
							alSym("atc"),
							alSym("blk"),
							alSym("soff"),
							alSym("srsp"),
							alSym("used"),
							alSym("top"),
							[]any{alSym("+"), alSym("blk"), alSym("cap")},
						},
						alSym("send"),
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("!="), alSym("dend"), 0},
								[]any{
									alSym("u>"),
									[]any{alSym("$x40"), 96, []any{alSym("$x6"), alSym("blk"), 16}, alSym("used")},
									alSym("cap"),
								},
							},
							0,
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
					[]any{
						alSym("$x13"),
						alSym("dend"),
						[]any{alSym("call-void"), "rt_acr_dimg_learn", alSym("hkey"), -1},
					},
					[]any{
						alSym("$x12"),
						alSym("dend"),
						[]any{
							alSym("progn"),
							[]any{
								alSym("$x3"),
								[]any{alSym("i64->ptr"), alSym("blk")},
								32,
								alSym("used"),
								40,
								alSym("top"),
								48,
								alSym("soff"),
								56,
								0,
								24,
								1,
							},
							[]any{
								alSym("$x13"),
								alSym("hinted"),
								[]any{
									alSym("call-void"),
									"rt_acr_cblk_shrink",
									alSym("act"),
									alSym("blk"),
									[]any{alSym("shr"), []any{alSym("+"), []any{alSym("-"), alSym("dend"), alSym("blk")}, 31}, 6},
									[]any{alSym("-"), alSym("dend"), alSym("blk")},
								},
							},
							[]any{alSym("ret"), 1},
						},
					},
					[]any{alSym("$x13"), alSym("send"), []any{alSym("ret"), 0}},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("stoff"),
							[]any{alSym("and"), []any{alSym("+"), []any{alSym("-"), alSym("send"), alSym("blk")}, 15}, -16},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("blk"), alSym("stoff")}},
							[]any{alSym("i64->ptr"), alSym("srsp")},
							alSym("used"),
						},
						[]any{
							alSym("$x3"),
							[]any{alSym("i64->ptr"), alSym("blk")},
							32,
							alSym("used"),
							40,
							alSym("top"),
							48,
							alSym("soff"),
							56,
							alSym("stoff"),
							24,
							1,
						},
						[]any{
							alSym("call-void"),
							"rt_acr_cblk_shrink",
							alSym("act"),
							alSym("blk"),
							[]any{alSym("shr"), []any{alSym("-"), []any{alSym("+"), alSym("stoff"), alSym("used")}, 1}, 6},
							[]any{alSym("+"), alSym("stoff"), alSym("used")},
						},
						[]any{alSym("ret"), 1},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_snap_word",
			[]any{[]any{alSym("$x7"), alSym("s"), alSym("idx")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("i"), 0, alSym("q"), []any{alSym("+"), alSym("s"), 16}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("idx")},
					[]any{
						alSym("$x12"),
						[]any{
							alSym("and"),
							[]any{
								alSym("$x6"),
								[]any{alSym("+"), alSym("s"), []any{alSym("shl"), []any{alSym("shr"), alSym("i"), 6}, 3}},
								0,
							},
							[]any{alSym("shl"), 1, []any{alSym("and"), alSym("i"), 63}},
						},
						[]any{alSym("set!"), alSym("q"), []any{alSym("+"), alSym("q"), 8}},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{
					alSym("$x13"),
					[]any{
						alSym("and"),
						[]any{
							alSym("$x6"),
							[]any{alSym("+"), alSym("s"), []any{alSym("shl"), []any{alSym("shr"), alSym("idx"), 6}, 3}},
							0,
						},
						[]any{alSym("shl"), 1, []any{alSym("and"), alSym("idx"), 63}},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{alSym("ret"), []any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("q")}, 0}},
			},
		},
	}
}

// Emit the release and the re-attach of a stack-detached parked image.
// local
func xaAcrRtCoreStackAttach() any {
	return []any{[]any{
		alSym("routine"),
		"rt_acr_stk_drop",
		[]any{[]any{alSym("act"), alSym("i64")}},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("blk"),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 248},
				alSym("os"),
				[]any{alSym("call"), "rt_acr_dimg_word", alSym("act"), alSym("blk"), 18},
				alSym("oe"),
				[]any{alSym("call"), "rt_acr_dimg_word", alSym("act"), alSym("blk"), 19},
				alSym("ob"),
				[]any{alSym("call"), "rt_acr_dimg_word", alSym("act"), alSym("blk"), 20},
				alSym("os_split"),
				[]any{alSym("call"), "rt_acr_dimg_word", alSym("act"), alSym("blk"), 36},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("!="), alSym("os"), 0},
					[]any{alSym("u>"), alSym("oe"), alSym("os")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("os_split"), 0},
					[]any{
						alSym("sys-void"),
						alSym("munmap"),
						alSym("os"),
						[]any{alSym("-"), alSym("oe"), alSym("os")},
					},
					[]any{
						alSym("call-void"),
						"rt_acr_old_free",
						alSym("os"),
						[]any{alSym("-"), alSym("oe"), alSym("os")},
						[]any{
							alSym("if"),
							[]any{alSym("u>="), alSym("ob"), alSym("os")},
							[]any{alSym("-"), alSym("ob"), alSym("os")},
							[]any{alSym("-"), alSym("oe"), alSym("os")},
						},
					},
				},
			},
			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 248, 0},
			[]any{alSym("call-void"), "rt_acr_cblk_free", alSym("blk")},
		},
	}, []any{alSym("routine"), "rt_acr_stk_attach", []any{[]any{alSym("act"), alSym("i64")}}, alSym("i64"), []any{
		alSym("$x8"),
		[]any{
			alSym("blk"),
			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 248},
			alSym("bend"),
			[]any{
				alSym("+"),
				alSym("blk"),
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
			alSym("tp"),
			[]any{alSym("+"), alSym("blk"), 64},
			alSym("tch"),
			0,
			alSym("ntc"),
			0,
			alSym("nfresh"),
			0,
		},
		[]any{
			alSym("while"),
			[]any{alSym("u<"), alSym("tp"), alSym("bend")},
			[]any{
				alSym("set!"),
				alSym("tch"),
				[]any{
					alSym("xor"),
					alSym("tch"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tp")}, 0},
				},
			},
			[]any{alSym("$x23"), alSym("tp"), 64},
		},
		[]any{alSym("if"), []any{alSym("=="), alSym("tch"), 1}, []any{alSym("spin-hint")}},
		[]any{
			alSym("$x13"),
			[]any{alSym("$x6"), []any{alSym("sym-addr"), "acr_sim_tc_oom"}, 0},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("tc0"), alSym("i64")}, []any{alSym("fr0"), alSym("i64")}},
				[]any{alSym("call"), "rt_acr_tc_alloc_ex"},
				[]any{alSym("$x10"), alSym("ntc"), alSym("tc0"), alSym("nfresh"), alSym("fr0")},
			},
		},
		[]any{
			alSym("$x13"),
			alSym("ntc"),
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
				alSym("$x11"),
				[]any{alSym("=="), alSym("stk"), 0},
				[]any{alSym("call-void"), "rt_acr_tc_put", alSym("ntc")},
				[]any{alSym("call-void"), "rt_acr_stk_drop", alSym("act")},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("ssz"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 48},
					alSym("top"),
					[]any{alSym("+"), []any{alSym("+"), alSym("stk"), alSym("ssz")}, 2560},
					alSym("used"),
					[]any{alSym("$x6"), alSym("blk"), 32},
					alSym("otop"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 40},
					alSym("ostk"),
					[]any{alSym("-"), []any{alSym("-"), alSym("otop"), 2560}, alSym("ssz")},
					alSym("delta"),
					[]any{alSym("-"), alSym("top"), alSym("otop")},
					alSym("srsp"),
					[]any{
						alSym("+"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 24},
						alSym("delta"),
					},
					alSym("nsz"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nursery_bytes"}},
						0,
					},
					alSym("x64"),
					[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, 1, 0},
					alSym("slot"),
					[]any{alSym("+"), alSym("srsp"), []any{alSym("if"), []any{alSym("!="), alSym("x64"), 0}, 40, 0}},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("$x6"), alSym("blk"), 8},
					[]any{
						alSym("call-void"),
						"rt_acr_dimg_restore",
						alSym("act"),
						alSym("blk"),
						alSym("ntc"),
						alSym("top"),
						alSym("nfresh"),
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("$x13"),
							alSym("nfresh"),
							[]any{alSym("call-void"), "rt_acr_clear_tc", alSym("ntc")},
						},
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
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("blk"), []any{alSym("$x6"), alSym("blk"), 56}}},
							alSym("used"),
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("ofp"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0},
						},
						[]any{alSym("$x13"), alSym("ofp"), []any{alSym("break")}},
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
					alSym("$x9"),
					[]any{
						alSym("sv"),
						[]any{alSym("$x6"), []any{alSym("+"), alSym("ntc"), 122920}, 0},
						alSym("mvm"),
						[]any{alSym("$x6"), []any{alSym("+"), alSym("ntc"), 224}, 0},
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
					alSym("$x9"),
					[]any{
						alSym("hd"),
						[]any{
							alSym("call"),
							"rt_acr_park_heap_direct",
							alSym("ntc"),
							alSym("blk"),
							alSym("srsp"),
							alSym("ns"),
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
						[]any{
							alSym("+"),
							alSym("ns"),
							[]any{alSym("$x12"), alSym("hd"), []any{alSym("$x6"), alSym("blk"), 16}, 0},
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
								[]any{alSym("if"), []any{alSym("!="), alSym("x64"), 0}, 16, 72},
							},
						},
						0,
						[]any{alSym("+"), alSym("ns"), alSym("nsz")},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 24, 0},
					[]any{
						alSym("$x11"),
						[]any{alSym("!="), alSym("hd"), 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 248, 0},
						[]any{alSym("call-void"), "rt_acr_cblk_free", alSym("blk")},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("pol"),
							alSym("i64"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nursery_max"}},
								0,
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 122992}},
						0,
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("pol"), 0},
							[]any{alSym("-"), 0, alSym("pol")},
							alSym("pol"),
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 123000}},
					0,
					0,
				},
				[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("act")}, 24, alSym("srsp"), 40, alSym("stk")},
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
	}}}
}

// Emit inline and compact spawn-argument handling.
// local
func xaAcrRtCoreSpawnArgs() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_sarg_try_inline",
			[]any{[]any{alSym("args"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x9"),
				[]any{alSym("aw"), []any{alSym("val->i64"), alSym("args")}},
				[]any{alSym("if"), []any{alSym("=="), alSym("aw"), 7}, []any{alSym("ret"), 0, 0, 0}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("aw"), 7}, 1},
					[]any{alSym("ret"), -1, 0, 0},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("true_w"),
						[]any{alSym("val->i64"), []any{alSym("true")}},
						alSym("a0"),
						[]any{alSym("$x6"), []any{alSym("-"), alSym("aw"), 1}, 8},
						alSym("tl1"),
						[]any{alSym("$x6"), []any{alSym("-"), alSym("aw"), 1}, 16},
						alSym("w0"),
						0,
						alSym("p0"),
						0,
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
								[]any{alSym("=="), []any{alSym("$x42"), alSym("a0")}, 72},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("$x10"),
									alSym("w0"),
									[]any{alSym("$x6"), []any{alSym("-"), alSym("a0"), 5}, 8},
									alSym("p0"),
									4,
								},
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
						alSym("$x9"),
						[]any{alSym("tl2"), []any{alSym("$x6"), []any{alSym("-"), alSym("tl1"), 1}, 16}},
						[]any{alSym("if"), []any{alSym("!="), alSym("tl2"), 7}, []any{alSym("ret"), -1, 0, 0}},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("a1"),
								[]any{alSym("$x6"), []any{alSym("-"), alSym("tl1"), 1}, 8},
								alSym("w1"),
								0,
								alSym("p1"),
								0,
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
										[]any{alSym("=="), []any{alSym("$x42"), alSym("a1")}, 72},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("$x10"),
											alSym("w1"),
											[]any{alSym("$x6"), []any{alSym("-"), alSym("a1"), 5}, 8},
											alSym("p1"),
											8,
										},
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
			alSym("i64"),
			[]any{alSym("if"), []any{alSym("u<="), alSym("m"), 15}, []any{alSym("ret"), alSym("m")}},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("fl"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 16},
					alSym("plen"),
					[]any{alSym("and"), alSym("fl"), 4294967295},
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
					alSym("$x9"),
					[]any{
						alSym("lk"),
						[]any{alSym("sym-addr"), "acr_sarg_lock"},
						alSym("fp"),
						[]any{alSym("sym-addr"), "acr_sarg_free"},
						alSym("slot"),
						[]any{alSym("call"), "rt_acr_mag_slot", 124048},
						alSym("c"),
						0,
					},
					[]any{
						alSym("$x15"),
						[]any{alSym("!="), alSym("slot"), 0},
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
					[]any{
						alSym("$x13"),
						alSym("c"),
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_acr_pool_lock", alSym("lk")},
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
								alSym("let"),
								[]any{[]any{alSym("drop_m"), alSym("i64"), 0}},
								[]any{
									alSym("$x13"),
									alSym("c"),
									[]any{
										alSym("$x9"),
										[]any{
											alSym("p"),
											[]any{alSym("$x6"), []any{alSym("sym-addr"), "acr_sarg_ptr"}, 0},
											alSym("e"),
											[]any{alSym("$x6"), []any{alSym("sym-addr"), "acr_sarg_end"}, 0},
										},
										[]any{
											alSym("$x11"),
											[]any{
												alSym("or"),
												[]any{alSym("=="), alSym("p"), 0},
												[]any{alSym("u>"), []any{alSym("+"), alSym("p"), 256}, alSym("e")},
											},
											[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
											[]any{
												alSym("$x9"),
												[]any{alSym("nm"), []any{alSym("sys"), alSym("mmap"), 0, 1048576, 3, 34, -1, 0}},
												[]any{
													alSym("if"),
													[]any{alSym("or"), []any{alSym("<="), alSym("nm"), 0}, []any{alSym("u>"), alSym("nm"), -4096}},
													[]any{alSym("ret"), alSym("m")},
												},
												[]any{alSym("call-void"), "rt_acr_pool_lock", alSym("lk")},
												[]any{
													alSym("$x10"),
													alSym("p"),
													[]any{alSym("$x6"), []any{alSym("sym-addr"), "acr_sarg_ptr"}, 0},
													alSym("e"),
													[]any{alSym("$x6"), []any{alSym("sym-addr"), "acr_sarg_end"}, 0},
												},
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("!="), alSym("p"), 0},
														[]any{alSym("u<="), []any{alSym("+"), alSym("p"), 256}, alSym("e")},
													},
													[]any{alSym("set!"), alSym("drop_m"), alSym("nm")},
													[]any{
														alSym("progn"),
														[]any{alSym("set!"), alSym("p"), alSym("nm")},
														[]any{
															alSym("impl"),
															[]any{alSym("acr-lib"), []any{alSym("call-void"), "rt_acr_lib_track", alSym("nm"), 1048576}},
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_sarg_end"}},
															0,
															[]any{alSym("+"), alSym("nm"), 1048576},
														},
													},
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
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("drop_m"), 0},
									[]any{alSym("sys-void"), alSym("munmap"), alSym("drop_m"), 1048576},
								},
							},
						},
					},
					[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("c")}, 0, 0, 8, 256, 16, alSym("fl")},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("c"), 24}},
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("m"), 24}},
						alSym("plen"),
					},
					[]any{alSym("call-void"), "rt_acr_msg_free", alSym("m")},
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
				alSym("$x16"),
				[]any{alSym("!="), []any{alSym("$x6"), alSym("m"), 8}, 256},
				"rt_acr_msg_free",
				alSym("m"),
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("lk"),
					[]any{alSym("sym-addr"), "acr_sarg_lock"},
					alSym("fp"),
					[]any{alSym("sym-addr"), "acr_sarg_free"},
					alSym("slot"),
					[]any{alSym("call"), "rt_acr_mag_slot", 124048},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), alSym("slot"), 0},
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
	}
}

// Emit slab magazines and descriptor allocation and recycling.
// local
func xaAcrRtCoreDescriptors() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_mag_slot",
			[]any{[]any{alSym("off"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("w"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122896}},
						0,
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
				[]any{
					alSym("$x7"),
					alSym("slot"),
					alSym("link"),
					alSym("blink"),
					alSym("glock"),
					alSym("gbatch"),
				},
			},
			alSym("i64"),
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
					alSym("$x12"),
					alSym("h"),
					[]any{
						alSym("progn"),
						[]any{
							alSym("$x3"),
							[]any{alSym("i64->ptr"), alSym("slot")},
							0,
							[]any{alSym("$x6"), []any{alSym("+"), alSym("h"), alSym("link")}, 0},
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
				alSym("$x13"),
				[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("gbatch")}, 0},
				[]any{alSym("ret"), 0},
			},
			[]any{alSym("call-void"), "rt_acr_pool_lock", alSym("glock")},
			[]any{
				alSym("$x9"),
				[]any{alSym("b"), []any{alSym("$x6"), alSym("gbatch"), 0}},
				[]any{
					alSym("$x12"),
					alSym("b"),
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("gbatch")},
							0,
							[]any{alSym("$x6"), []any{alSym("+"), alSym("b"), alSym("blink")}, 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("gbatch"), []any{alSym("sym-addr"), "acr_slab_batches"}},
							[]any{alSym("call-void"), "rt_acr_slab_warm_add_locked", -32},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("gbatch"), []any{alSym("sym-addr"), "acr_tcp_batches"}},
								[]any{
									alSym("xadd"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_act"}},
									0,
									1,
								},
							},
						},
					},
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("glock")},
				[]any{alSym("if"), []any{alSym("=="), alSym("b"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("$x3"),
					[]any{alSym("i64->ptr"), alSym("slot")},
					0,
					[]any{alSym("$x6"), []any{alSym("+"), alSym("b"), alSym("link")}, 0},
					8,
					31,
				},
				[]any{alSym("ret"), alSym("b")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_mag_push",
			[]any{
				[]any{
					alSym("$x7"),
					alSym("slot"),
					alSym("node"),
					alSym("link"),
					alSym("blink"),
					alSym("glock"),
					alSym("gbatch"),
				},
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
				alSym("$x9"),
				[]any{
					alSym("c"),
					[]any{
						alSym("+"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 8},
						1,
					},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("<"), alSym("c"), 64},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 8, alSym("c")},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("last"), alSym("node"), alSym("i"), 1},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), 32},
						[]any{
							alSym("set!"),
							alSym("last"),
							[]any{alSym("$x6"), []any{alSym("+"), alSym("last"), alSym("link")}, 0},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("$x3"),
						[]any{alSym("i64->ptr"), alSym("slot")},
						0,
						[]any{alSym("$x6"), []any{alSym("+"), alSym("last"), alSym("link")}, 0},
						8,
						32,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("last"), alSym("link")}},
						0,
						0,
					},
					[]any{alSym("call-void"), "rt_acr_pool_lock", alSym("glock")},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), alSym("blink")}},
						0,
						[]any{alSym("$x6"), alSym("gbatch"), 0},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("gbatch")}, 0, alSym("node")},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("gbatch"), []any{alSym("sym-addr"), "acr_slab_batches"}},
						[]any{alSym("call-void"), "rt_acr_slab_warm_add_locked", 32},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("gbatch"), []any{alSym("sym-addr"), "acr_tcp_batches"}},
							[]any{
								alSym("xadd"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slab_act"}},
								0,
								1,
							},
						},
					},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("glock")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_desc_alloc",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("lk"),
					[]any{alSym("sym-addr"), "acr_desc_lock"},
					alSym("pp"),
					[]any{alSym("sym-addr"), "acr_desc_ptr"},
					alSym("pe"),
					[]any{alSym("sym-addr"), "acr_desc_end"},
					alSym("fp"),
					[]any{alSym("sym-addr"), "acr_desc_free"},
					alSym("mw"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122896}},
						0,
					},
					alSym("slot"),
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("mw"), 0},
						[]any{
							alSym("+"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mw")}, 48},
							124032,
						},
						0,
					},
				},
				[]any{
					alSym("$x12"),
					alSym("slot"),
					[]any{
						alSym("$x9"),
						[]any{
							alSym("mp"),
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
						[]any{
							alSym("$x12"),
							alSym("mp"),
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_acr_clear_desc", alSym("mp")},
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mp")}, 208, 1},
								[]any{alSym("ret"), alSym("mp")},
							},
						},
					},
				},
				[]any{alSym("call-void"), "rt_acr_pool_lock", alSym("lk")},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("free"),
						[]any{
							alSym("call"),
							"rt_acr_glob_pop",
							alSym("fp"),
							[]any{alSym("sym-addr"), "acr_desc_batches"},
							160,
							168,
						},
					},
					[]any{
						alSym("$x12"),
						alSym("free"),
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
							[]any{alSym("call-void"), "rt_acr_clear_desc", alSym("free")},
							[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("free")}, 208, 1},
							[]any{alSym("ret"), alSym("free")},
						},
					},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("p"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pp")}, 0},
						alSym("e"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pe")}, 0},
						alSym("want"),
						[]any{alSym("if"), []any{alSym("!="), alSym("slot"), 0}, 8192, 256},
						alSym("drop_m"),
						0,
					},
					[]any{
						alSym("$x11"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("p"), 0},
							[]any{alSym("u>"), []any{alSym("+"), alSym("p"), alSym("want")}, alSym("e")},
						},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
						[]any{
							alSym("$x9"),
							[]any{alSym("m"), []any{alSym("sys"), alSym("mmap"), 0, 1048576, 3, 34, -1, 0}},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
								[]any{alSym("ret"), 0},
							},
							[]any{alSym("call-void"), "rt_acr_pool_lock", alSym("lk")},
							[]any{
								alSym("$x10"),
								alSym("p"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pp")}, 0},
								alSym("e"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pe")}, 0},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("p"), 0},
									[]any{alSym("u<="), []any{alSym("+"), alSym("p"), alSym("want")}, alSym("e")},
								},
								[]any{alSym("set!"), alSym("drop_m"), alSym("m")},
								[]any{
									alSym("progn"),
									[]any{alSym("$x10"), alSym("p"), alSym("m"), alSym("e"), []any{alSym("+"), alSym("m"), 1048576}},
									[]any{
										alSym("impl"),
										[]any{alSym("acr-lib"), []any{alSym("call-void"), "rt_acr_lib_track", alSym("m"), 1048576}},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pe")}, 0, alSym("e")},
								},
							},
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
						[]any{alSym("!="), alSym("drop_m"), 0},
						[]any{alSym("sys-void"), alSym("munmap"), alSym("drop_m"), 1048576},
					},
					[]any{
						alSym("$x12"),
						alSym("slot"),
						[]any{
							alSym("let"),
							[]any{[]any{alSym("i"), alSym("i64"), 1}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), 32},
								[]any{
									alSym("$x9"),
									[]any{alSym("d"), []any{alSym("+"), alSym("p"), []any{alSym("*"), alSym("i"), 256}}},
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
								alSym("$x3"),
								[]any{alSym("i64->ptr"), alSym("slot")},
								0,
								[]any{alSym("+"), alSym("p"), 256},
								8,
								31,
							},
						},
					},
					[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 208, 1},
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
				alSym("$x8"),
				[]any{
					alSym("lk"),
					[]any{alSym("sym-addr"), "acr_desc_lock"},
					alSym("fp"),
					[]any{alSym("sym-addr"), "acr_desc_free"},
					alSym("mw"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122896}},
						0,
					},
					alSym("slot"),
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("mw"), 0},
						[]any{
							alSym("+"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mw")}, 48},
							124032,
						},
						0,
					},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), alSym("slot"), 0},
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
	}
}

// Emit sharded actor-table operations and reference acquisition.
// local
func xaAcrRtCoreActorTable() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_tbl_ensure",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("tp"),
					[]any{alSym("sym-addr"), "acr_tbl_ptr"},
					alSym("tbl"),
					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tp")}, 0},
				},
				[]any{alSym("if"), []any{alSym("!="), alSym("tbl"), 0}, []any{alSym("ret"), alSym("tbl")}},
				[]any{
					alSym("$x9"),
					[]any{alSym("lk"), []any{alSym("sym-addr"), "acr_tbl_lock"}},
					[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
					[]any{
						alSym("set!"),
						alSym("tbl"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tp")}, 0},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("!="), alSym("tbl"), 0},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
						[]any{alSym("ret"), alSym("tbl")},
					},
					[]any{
						alSym("$x9"),
						[]any{alSym("m"), []any{alSym("sys"), alSym("mmap"), 0, 2113536, 3, 34, -1, 0}},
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
				alSym("$x9"),
				[]any{alSym("tbl"), []any{alSym("call"), "rt_acr_tbl_ensure"}},
				[]any{alSym("if"), []any{alSym("=="), alSym("tbl"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("lid"),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 0},
							4294967295,
						},
						alSym("bkt"),
						[]any{alSym("and"), alSym("lid"), 262143},
						alSym("lk"),
						[]any{
							alSym("$x40"),
							alSym("tbl"),
							2097152,
							[]any{alSym("shl"), []any{alSym("and"), alSym("bkt"), 255}, 6},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 1},
							0,
						},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("act")},
						160,
						[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tbl")}, alSym("bkt"), 8, 0},
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tbl"), []any{alSym("shl"), alSym("bkt"), 3}}},
						0,
						alSym("act"),
					},
					[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tbl_lookup",
			[]any{[]any{alSym("local_id"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("local_id"), 1},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("main"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_main_act"}},
							0,
						},
					},
					[]any{
						alSym("$x12"),
						alSym("main"),
						[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("main")}, 208, 1},
					},
					[]any{alSym("ret"), alSym("main")},
				},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("tbl"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tbl_ptr"}},
						0,
					},
					alSym("lid"),
					[]any{alSym("and"), alSym("local_id"), 4294967295},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("tbl"), 0}, []any{alSym("=="), alSym("lid"), 0}},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("bkt"),
						[]any{alSym("and"), alSym("lid"), 262143},
						alSym("lk"),
						[]any{
							alSym("$x40"),
							alSym("tbl"),
							2097152,
							[]any{alSym("shl"), []any{alSym("and"), alSym("bkt"), 255}, 6},
						},
						alSym("sqp"),
						[]any{alSym("+"), alSym("lk"), 8},
						alSym("hdp"),
						[]any{alSym("+"), alSym("tbl"), []any{alSym("shl"), alSym("bkt"), 3}},
						alSym("tries"),
						0,
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("tries"), 4},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("s1"),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sqp")}, 0},
								alSym("cur"),
								0,
								alSym("steps"),
								0,
							},
							[]any{
								alSym("$x13"),
								[]any{alSym("and"), alSym("s1"), 1},
								[]any{
									alSym("progn"),
									[]any{
										alSym("set!"),
										alSym("cur"),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hdp")}, 0},
									},
									[]any{
										alSym("while"),
										[]any{alSym("and"), []any{alSym("!="), alSym("cur"), 0}, []any{alSym("<"), alSym("steps"), 64}},
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
												alSym("lid"),
											},
											[]any{
												alSym("$x9"),
												[]any{
													alSym("r"),
													[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 208},
												},
												[]any{
													alSym("while"),
													[]any{alSym(">"), alSym("r"), 0},
													[]any{
														alSym("let-mv"),
														[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
														[]any{
															alSym("cas"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("cur")},
															208,
															alSym("r"),
															[]any{alSym("+"), alSym("r"), 1},
														},
														[]any{
															alSym("if"),
															alSym("ok"),
															[]any{
																alSym("progn"),
																[]any{
																	alSym("if"),
																	[]any{alSym("=="), []any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0}, alSym("lid")},
																	[]any{alSym("ret"), alSym("cur")},
																},
																[]any{alSym("call-void"), "rt_acr_desc_release", alSym("cur")},
																[]any{alSym("set!"), alSym("r"), 0},
															},
															[]any{alSym("set!"), alSym("r"), alSym("old")},
														},
													},
												},
												[]any{alSym("ret"), 0},
											},
										},
										[]any{
											alSym("set!"),
											alSym("cur"),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 160},
										},
										[]any{alSym("set!"), alSym("steps"), []any{alSym("+"), alSym("steps"), 1}},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("cur"), 0},
											[]any{
												alSym("=="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sqp")}, 0},
												alSym("s1"),
											},
										},
										[]any{alSym("ret"), 0},
									},
								},
								[]any{alSym("spin-hint")},
							},
							[]any{alSym("set!"), alSym("tries"), []any{alSym("+"), alSym("tries"), 1}},
						},
					},
					[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("cur"),
							[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tbl")}, alSym("bkt"), 8, 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("cur"), 0},
							[]any{
								alSym("$x11"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									alSym("lid"),
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 88},
										2,
									},
									[]any{alSym("spin-hint")},
								},
								[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 208, 1},
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
								[]any{alSym("ret"), alSym("cur")},
							},
							[]any{alSym("set!"), alSym("cur"), []any{alSym("$x6"), alSym("cur"), 160}},
						},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
						[]any{alSym("ret"), 0},
					},
				},
			},
		},
	}
}

// Emit lock-free actor liveness and stripe-unlinked removal routines.
// local
func xaAcrRtCoreActorTableUnlink() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_tbl_alive_lf",
			[]any{[]any{alSym("local_id"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("lid"), []any{alSym("and"), alSym("local_id"), 4294967295}},
				[]any{alSym("if"), []any{alSym("=="), alSym("lid"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("lid"), 1},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("main"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_main_act"}},
								0,
							},
						},
						[]any{alSym("$x13"), alSym("main"), []any{alSym("ret"), 0}},
						[]any{
							alSym("ret"),
							[]any{
								alSym("$x12"),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("main")}, 88},
								1,
								0,
							},
						},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("tbl"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tbl_ptr"}},
							0,
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("tbl"), 0}, []any{alSym("ret"), 0}},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("bkt"),
							[]any{alSym("and"), alSym("lid"), 262143},
							alSym("sqp"),
							[]any{
								alSym("$x40"),
								[]any{alSym("+"), alSym("tbl"), 2097152},
								[]any{alSym("shl"), []any{alSym("and"), alSym("bkt"), 255}, 6},
								8,
							},
							alSym("hdp"),
							[]any{alSym("+"), alSym("tbl"), []any{alSym("shl"), alSym("bkt"), 3}},
							alSym("tries"),
							0,
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("tries"), 4},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("s1"),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sqp")}, 0},
									alSym("cur"),
									0,
									alSym("steps"),
									0,
								},
								[]any{
									alSym("$x13"),
									[]any{alSym("and"), alSym("s1"), 1},
									[]any{
										alSym("progn"),
										[]any{
											alSym("set!"),
											alSym("cur"),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hdp")}, 0},
										},
										[]any{
											alSym("while"),
											[]any{alSym("and"), []any{alSym("!="), alSym("cur"), 0}, []any{alSym("<"), alSym("steps"), 64}},
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
													alSym("lid"),
												},
												[]any{
													alSym("$x9"),
													[]any{
														alSym("live"),
														[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 88},
													},
													[]any{
														alSym("ret"),
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{alSym("!="), alSym("live"), 0},
																[]any{
																	alSym("=="),
																	[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
																	alSym("lid"),
																},
															},
															1,
															0,
														},
													},
												},
											},
											[]any{
												alSym("set!"),
												alSym("cur"),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 160},
											},
											[]any{alSym("set!"), alSym("steps"), []any{alSym("+"), alSym("steps"), 1}},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("=="), alSym("cur"), 0},
												[]any{
													alSym("=="),
													[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sqp")}, 0},
													alSym("s1"),
												},
											},
											[]any{alSym("ret"), 0},
										},
									},
									[]any{alSym("spin-hint")},
								},
								[]any{alSym("set!"), alSym("tries"), []any{alSym("+"), alSym("tries"), 1}},
							},
						},
						[]any{alSym("ret"), -1},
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
				alSym("$x9"),
				[]any{
					alSym("tbl"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tbl_ptr"}},
						0,
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tbl"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("lid"),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 0},
							4294967295,
						},
						alSym("bkt"),
						[]any{alSym("and"), alSym("lid"), 262143},
						alSym("lk"),
						[]any{
							alSym("$x40"),
							alSym("tbl"),
							2097152,
							[]any{alSym("shl"), []any{alSym("and"), alSym("bkt"), 255}, 6},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 1},
							0,
						},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("cur"),
							[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tbl")}, alSym("bkt"), 8, 0},
							alSym("prev"),
							0,
						},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("cur"), 0},
							[]any{
								alSym("$x9"),
								[]any{alSym("nxt"), []any{alSym("$x6"), alSym("cur"), 160}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("cur"), alSym("act")},
									[]any{
										alSym("$x9"),
										[]any{alSym("sq"), []any{alSym("$x6"), alSym("lk"), 8}},
										[]any{
											alSym("store-rel"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("lk")},
											8,
											[]any{alSym("+"), alSym("sq"), 1},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("prev"), 0},
											[]any{
												alSym("store-rel"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tbl"), []any{alSym("shl"), alSym("bkt"), 3}}},
												0,
												alSym("nxt"),
											},
											[]any{
												alSym("store-rel"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("prev")},
												160,
												alSym("nxt"),
											},
										},
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 160, 0},
										[]any{
											alSym("store-rel"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("lk")},
											8,
											[]any{alSym("+"), alSym("sq"), 2},
										},
										[]any{alSym("break")},
									},
								},
								[]any{alSym("$x10"), alSym("prev"), alSym("cur"), alSym("cur"), alSym("nxt")},
							},
						},
					},
					[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 0},
				},
			},
		},
	}
}

// Emit runqueue push and timer-heap bookkeeping.
// local
func xaAcrRtCoreTimerHeap() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_runq_push_locked",
			[]any{[]any{alSym("$x7"), alSym("w"), alSym("act")}},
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
					alSym("$x9"),
					[]any{alSym("tl"), []any{alSym("load"), alSym("i64"), alSym("wp"), 16}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tl"), 0},
						[]any{alSym("progn"), []any{alSym("$x3"), alSym("wp"), 8, alSym("act"), 16, alSym("act")}},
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
			[]any{[]any{alSym("$x7"), alSym("h"), alSym("i"), alSym("dl"), alSym("act")}},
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
						alSym("$x8"),
						[]any{
							alSym("p"),
							[]any{alSym("shr"), []any{alSym("-"), alSym("j"), 1}, 1},
							alSym("pdl"),
							[]any{alSym("loadx"), alSym("i64"), alSym("hp"), []any{alSym("shl"), alSym("p"), 1}, 8, 16},
						},
						[]any{alSym("if"), []any{alSym("<="), alSym("pdl"), alSym("dl")}, []any{alSym("break")}},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("pact"),
								[]any{alSym("loadx"), alSym("i64"), alSym("hp"), []any{alSym("shl"), alSym("p"), 1}, 8, 24},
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
			[]any{[]any{alSym("$x7"), alSym("h"), alSym("i"), alSym("dl"), alSym("act")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("hp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("h")}},
					[]any{
						alSym("$x2"),
						alSym("n"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("h")}, 0},
						alSym("j"),
						alSym("i"),
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("$x9"),
						[]any{alSym("c"), []any{alSym("+"), []any{alSym("shl"), alSym("j"), 1}, 1}},
						[]any{alSym("if"), []any{alSym(">="), alSym("c"), alSym("n")}, []any{alSym("break")}},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("cdl"),
								[]any{alSym("loadx"), alSym("i64"), alSym("hp"), []any{alSym("shl"), alSym("c"), 1}, 8, 16},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), []any{alSym("+"), alSym("c"), 1}, alSym("n")},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("c2dl"),
										[]any{
											alSym("loadx"),
											alSym("i64"),
											alSym("hp"),
											[]any{alSym("shl"), []any{alSym("+"), alSym("c"), 1}, 1},
											8,
											16,
										},
									},
									[]any{
										alSym("$x11"),
										[]any{alSym("<"), alSym("c2dl"), alSym("cdl")},
										[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
										[]any{alSym("set!"), alSym("cdl"), alSym("c2dl")},
									},
								},
							},
							[]any{alSym("if"), []any{alSym(">="), alSym("cdl"), alSym("dl")}, []any{alSym("break")}},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("cact"),
									[]any{alSym("loadx"), alSym("i64"), alSym("hp"), []any{alSym("shl"), alSym("c"), 1}, 8, 24},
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
			[]any{[]any{alSym("$x7"), alSym("h"), alSym("i")}},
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
						alSym("$x9"),
						[]any{
							alSym("ldl"),
							[]any{alSym("loadx"), alSym("i64"), alSym("hp"), []any{alSym("shl"), alSym("last"), 1}, 8, 16},
							alSym("lact"),
							[]any{alSym("loadx"), alSym("i64"), alSym("hp"), []any{alSym("shl"), alSym("last"), 1}, 8, 24},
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
			[]any{[]any{alSym("$x7"), alSym("w"), alSym("act"), alSym("dl")}},
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("h"), []any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 24}},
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
						alSym("$x8"),
						[]any{
							alSym("ocap"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("h"), 0},
								0,
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("h")}, 8},
							},
							alSym("obytes"),
							[]any{alSym("+"), []any{alSym("shl"), alSym("ocap"), 4}, 16},
							alSym("nbytes"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("h"), 0},
								4096,
								[]any{alSym("shl"), alSym("obytes"), 1},
							},
							alSym("m"),
							[]any{alSym("sys"), alSym("mmap"), 0, alSym("nbytes"), 3, 34, -1, 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("!="), alSym("h"), 0},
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
					alSym("$x9"),
					[]any{alSym("n"), []any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("h")}, 0}},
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
			[]any{[]any{alSym("$x7"), alSym("w"), alSym("act"), alSym("dl")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("h"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 24},
					alSym("i"),
					[]any{alSym("$x6"), alSym("act"), 136},
					alSym("old"),
					[]any{
						alSym("loadx"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("h")},
						[]any{alSym("shl"), alSym("i"), 1},
						8,
						16,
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
			[]any{[]any{alSym("$x7"), alSym("w"), alSym("act")}},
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
				alSym("$x8"),
				[]any{
					alSym("h"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 24},
					alSym("i"),
					[]any{alSym("$x6"), alSym("act"), 136},
				},
				[]any{
					alSym("$x11"),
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
					[]any{alSym("sys-void"), alSym("exit_group"), 125},
					[]any{alSym("ret")},
				},
				[]any{alSym("call-void"), "rt_acr_theap_delete", alSym("h"), alSym("i")},
				[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("act")}, 144, 0, 136, 0},
				[]any{alSym("call-void"), "rt_acr_desc_release", alSym("act")},
			},
		},
	}
}

// Emit runqueue accounting and ready-actor selection.
// local
func xaAcrRtCoreRunqueuePop() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_runq_dec_locked",
			[]any{[]any{alSym("$x7"), alSym("w"), alSym("n")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("l"),
					[]any{
						alSym("-"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 152},
						alSym("n"),
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 152, alSym("l")},
				[]any{
					alSym("$x13"),
					alSym("l"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("stc"),
								alSym("i64"),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 48},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("stc"), 0},
								[]any{
									alSym("and"),
									[]any{
										alSym("<="),
										[]any{
											alSym("load-acq"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("stc"), 128064}},
											0,
										},
										[]any{
											alSym("load-acq"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("stc"), 127936}},
											0,
										},
									},
									[]any{
										alSym("=="),
										[]any{
											alSym("load-acq"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("stc"), 130304}},
											0,
										},
										0,
									},
								},
							},
							[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 160, 1},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_pop_ready",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("i64"),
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
					alSym("$x13"),
					alSym("sim"),
					[]any{
						alSym("$x9"),
						[]any{alSym("act"), []any{alSym("load"), alSym("i64"), alSym("wp"), 80}},
						[]any{
							alSym("$x12"),
							alSym("act"),
							[]any{alSym("store"), alSym("i64"), alSym("wp"), 80, 0},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("act"), []any{alSym("load"), alSym("i64"), alSym("wp"), 8}},
								[]any{
									alSym("$x12"),
									alSym("act"),
									[]any{
										alSym("$x9"),
										[]any{
											alSym("nxt"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 56},
										},
										[]any{
											alSym("$x3"),
											alSym("wp"),
											8,
											alSym("nxt"),
											152,
											[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("wp"), 152}, 1},
										},
										[]any{
											alSym("$x13"),
											[]any{alSym("load"), alSym("i64"), alSym("wp"), 152},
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
							alSym("$x11"),
							[]any{alSym("!="), alSym("act"), 0},
							[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("act")}, 56, 0, 16, 1},
						},
						[]any{alSym("ret"), alSym("act")},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("rn"), []any{alSym("load"), alSym("i64"), alSym("wp"), 80}},
					[]any{
						alSym("$x12"),
						alSym("rn"),
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i64"), alSym("wp"), 80, 0},
							[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("w"), alSym("rn")},
						},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("head"), []any{alSym("load"), alSym("i64"), alSym("wp"), 8}},
					[]any{alSym("$x13"), alSym("head"), []any{alSym("ret"), 0}},
					[]any{
						alSym("$x9"),
						[]any{alSym("qlen"), 0, alSym("cur"), alSym("head")},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("cur"), 0},
							[]any{alSym("$x23"), alSym("qlen"), 1},
							[]any{alSym("set!"), alSym("cur"), []any{alSym("$x6"), alSym("cur"), 56}},
						},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("pick"),
								[]any{alSym("urem"), []any{alSym("call"), "rt_acr_sim_rand"}, alSym("qlen")},
								alSym("prev"),
								0,
							},
							[]any{alSym("set!"), alSym("cur"), alSym("head")},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("pick"), 0},
								[]any{
									alSym("$x10"),
									alSym("prev"),
									alSym("cur"),
									alSym("cur"),
									[]any{alSym("$x6"), alSym("cur"), 56},
								},
								[]any{alSym("$x24"), alSym("pick"), 1},
							},
							[]any{
								alSym("$x9"),
								[]any{alSym("nxt"), []any{alSym("$x6"), alSym("cur"), 56}},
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
									alSym("$x13"),
									[]any{alSym("load"), alSym("i64"), alSym("wp"), 152},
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
								[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("cur")}, 56, 0, 16, 1},
								[]any{alSym("ret"), alSym("cur")},
							},
						},
					},
				},
			},
		},
	}
}

// Emit idle peer wakeups and runnext probes.
// local
func xaAcrRtCorePeerWake() any {
	return alQuasiquote(alList(alList(alSym("routine"), "rt_acr_wake_sleeping_peer", alList(alList(alSym("skip_w"), alSym("i64"))), alSym("->"), nil, alList(alSym("attrs"), alSym("noguard")), alList(alSym("if"), alList(alSym("=="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_steal_enabled")), 0), 0), alList(alSym("ret"))), alList(alSym("let"), alList(alList(alSym("cl_q"), alSym("i64"), 0), alList(alSym("stc_q"), alSym("i64"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("skip_w")), 48))), alUnquote(xaAcrClLenSetForm(alSym("skip_w"), alSym("cl_q"))), alList(alSym("let"), alList(alList(alSym("ql"), alSym("i64"), alList(alSym("+"), alList(alSym("+"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("skip_w")), 152), alSym("cl_q")), alList(alSym("if"), alList(alSym("and"), alList(alSym("!="), alSym("stc_q"), 0), alList(alSym("!="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("+"), alSym("stc_q"), 130304)), 0), 0)), 1, 0)))), alList(alSym("if"), alList(alSym("<="), alSym("ql"), 0), alList(alSym("ret"))), alList(alSym("if"), alList(alSym("and"), alList(alSym("!="), alSym("ql"), 2), alList(alSym("or"), alList(alSym("<"), alSym("ql"), 256), alList(alSym("!="), alList(alSym("and"), alSym("ql"), 255), 0))), alList(alSym("progn"), alList(alSym("fence")), alList(alSym("if"), alList(alSym("=="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_idle_sleepers")), 0), 0), alList(alSym("ret"))))))), alList(alSym("tailcall"), "rt_acr_signal_sleeping_peer", alSym("skip_w"))), alList(alSym("routine"), "rt_acr_wake_sleeping_peer_io", alList(alList(alSym("w"), alSym("i64"))), alSym("->"), nil, alList(alSym("attrs"), alSym("noguard")), alList(alSym("if"), alList(alSym("=="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_steal_enabled")), 0), 0), alList(alSym("ret"))), alList(alSym("let"), alList(alList(alSym("cl_q"), alSym("i64"), 0)), alUnquote(xaAcrClLenSetForm(alSym("w"), alSym("cl_q"))), alList(alSym("let"), alList(alList(alSym("ql"), alSym("i64"), alList(alSym("+"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("w")), 152), alSym("cl_q")))), alList(alSym("if"), alList(alSym("<="), alSym("ql"), 0), alList(alSym("ret"))), alList(alSym("fence")), alList(alSym("if"), alList(alSym("and"), alList(alSym("=="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_idle_nappers")), 0), 0), alList(alSym("!="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_idle_sleepers")), 0), 0)), alList(alSym("tailcall"), "rt_acr_signal_sleeping_peer", alSym("w"))), alList(alSym("if"), alList(alSym("<="), alSym("ql"), 1), alList(alSym("ret"))), alList(alSym("let"), alList(alList(alSym("ep"), alSym("i64"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("w")), 160)), alList(alSym("slot"), alSym("i64"), alList(alSym("+"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("w")), 48), 124120))), alList(alSym("if"), alList(alSym("!="), alSym("ep"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("slot")), 0)), alList(alSym("progn"), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("slot")), 0, alSym("ep")), alList(alSym("ret"))))), alList(alSym("if"), alList(alSym("or"), alList(alSym("=="), alSym("ql"), 2), alList(alSym("and"), alList(alSym(">="), alSym("ql"), 256), alList(alSym("=="), alList(alSym("and"), alSym("ql"), 255), 0))), alList(alSym("tailcall"), "rt_acr_signal_sleeping_peer", alSym("w")))))), alList(alSym("routine"), "rt_acr_peer_runnext_locked", alList(alList(alSym("w"), alSym("i64"))), alSym("->"), alList(alSym("i64")), alList(alSym("attrs"), alSym("noguard")), alList(alSym("let"), alList(alList(alSym("nw"), alSym("i64"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_nworkers")), 0)), alList(alSym("warr"), alSym("i64"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_workers_ptr")), 0)), alList(alSym("k"), alSym("i64"), 0)), alList(alSym("if"), alList(alSym("or"), alList(alSym("<="), alSym("nw"), 1), alList(alSym("=="), alSym("warr"), 0)), alList(alSym("ret"), 0)), alList(alSym("fence")), alList(alSym("while"), alList(alSym("<"), alSym("k"), alSym("nw")), alList(alSym("let*"), alList(alList(alSym("peer"), alSym("i64"), alList(alSym("+"), alSym("warr"), alList(alSym("*"), alSym("k"), 192))), alList(alSym("stc"), alSym("i64"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("peer")), 48))), alList(alSym("if"), alList(alSym("and"), alList(alSym("!="), alSym("peer"), alSym("w")), alList(alSym("or"), alList(alSym("!="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("peer")), 80), 0), alList(alSym("!="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("peer")), 152), 0), alList(alSym("and"), alList(alSym("!="), alSym("stc"), 0), alList(alSym("or"), alList(alSym("<"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("+"), alSym("stc"), 127936)), 0), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("+"), alSym("stc"), 128000)), 0)), alList(alSym("!="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("+"), alSym("stc"), 130304)), 0), 0))))), alList(alSym("ret"), 1))), alList(alSym("set!"), alSym("k"), alList(alSym("+"), alSym("k"), 1))), alList(alSym("ret"), 0))), alList(alSym("routine"), "rt_acr_rn_tag", alList(alList(alSym("w"), alSym("i64"))), alSym("->"), alList(alSym("i64")), alList(alSym("attrs"), alSym("noguard")), alList(alSym("ret"), alList(alSym("or"), alList(alSym("shl"), alList(alSym("+"), alList(alSym("shl"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("w")), 144), 7), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("w")), 120)), 1), 1)))))
}

// Emit the cross-worker stealing path (lock-free Chase-Lev steal first, then overflow FIFO & runnext rescue).
// local
func xaAcrRtCoreSteal() any {
	return alQuasiquote(alList(alList(alSym("routine"), "rt_acr_try_steal", alList(alList(alSym("w"), alSym("i64")), alList(alSym("full"), alSym("i64"))), alSym("->"), alList(alSym("i64")), alList(alSym("attrs"), alSym("noguard")), alList(alSym("if"), alList(alSym("=="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_steal_enabled")), 0), 0), alList(alSym("ret"), 0)), alList(alSym("let"), alList(alList(alSym("nw_s"), alSym("i64"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_nworkers")), 0))), alList(alSym("if"), alList(alSym("<="), alSym("nw_s"), 1), alList(alSym("ret"), 0)), alList(alSym("let*"), alList(alList(alSym("wid"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("w")), 72)), alList(alSym("warr_s"), alSym("i64"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_workers_ptr")), 0)), alList(alSym("stc"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("w")), 48)), alList(alSym("bounded"), alSym("i64"), alList(alSym("if"), alList(alSym("and"), alList(alSym("=="), alSym("full"), 0), alList(alSym(">"), alSym("nw_s"), 17)), 1, 0)), alList(alSym("max_k"), alSym("i64"), alList(alSym("if"), alList(alSym("!="), alSym("bounded"), 0), 16, alList(alSym("-"), alSym("nw_s"), 1))), alList(alSym("cur_c"), alSym("i64"), alList(alSym("if"), alList(alSym("!="), alSym("bounded"), 0), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("+"), alSym("stc"), 123008)), 0), 0)), alList(alSym("vid"), alSym("i64"), alList(alSym("if"), alList(alSym("and"), alList(alSym("!="), alSym("bounded"), 0), alList(alSym(">"), alSym("cur_c"), 0), alList(alSym("<="), alSym("cur_c"), alSym("nw_s"))), alList(alSym("-"), alSym("cur_c"), 1), alList(alSym("+"), alSym("wid"), 1))), alList(alSym("seen"), alSym("i64"), 0), alList(alSym("k"), alSym("i64"), 0)), alList(alSym("if"), alList(alSym("=="), alSym("warr_s"), 0), alList(alSym("ret"), 0)), alList(alSym("if"), alList(alSym(">="), alSym("vid"), alSym("nw_s")), alList(alSym("set!"), alSym("vid"), 0)), alList(alSym("if"), alList(alSym("!="), alSym("bounded"), 0), alList(alSym("let"), alList(alList(alSym("nc"), alSym("i64"), alList(alSym("+"), alSym("vid"), 16))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("+"), alSym("stc"), 123008)), 0, alList(alSym("+"), alList(alSym("if"), alList(alSym(">="), alSym("nc"), alSym("nw_s")), alList(alSym("-"), alSym("nc"), alSym("nw_s")), alSym("nc")), 1)))), alList(alSym("while"), alList(alSym("<"), alSym("k"), alSym("max_k")), alList(alSym("if"), alList(alSym(">="), alSym("vid"), alSym("nw_s")), alList(alSym("set!"), alSym("vid"), 0)), alList(alSym("if"), alList(alSym("=="), alSym("vid"), alSym("wid")), alList(alSym("progn"), alList(alSym("set!"), alSym("vid"), alList(alSym("+"), alSym("vid"), 1)), alList(alSym("if"), alList(alSym(">="), alSym("vid"), alSym("nw_s")), alList(alSym("set!"), alSym("vid"), 0)))), alList(alSym("let*"), alList(alList(alSym("victim"), alSym("i64"), alList(alSym("+"), alSym("warr_s"), alList(alSym("*"), alSym("vid"), 192))), alList(alSym("v_stc"), alSym("i64"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("victim")), 48)), alList(alSym("v_cl0"), alSym("i64"), alList(alSym("if"), alList(alSym("!="), alSym("v_stc"), 0), alList(alSym("-"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("+"), alSym("v_stc"), 128000)), 0), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("+"), alSym("v_stc"), 127936)), 0)), 0)), alList(alSym("v_cl"), alSym("i64"), alList(alSym("if"), alList(alSym(">"), alSym("v_cl0"), 0), alSym("v_cl0"), 0)), alList(alSym("v_inb"), alSym("i64"), alList(alSym("if"), alList(alSym("and"), alList(alSym("!="), alSym("v_stc"), 0), alList(alSym("!="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("+"), alSym("v_stc"), 130304)), 0), 0)), 1, 0)), alList(alSym("vlen"), alSym("i64"), alList(alSym("+"), alList(alSym("+"), alSym("v_cl"), alSym("v_inb")), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("victim")), 152))), alList(alSym("vrn_h"), alSym("i64"), alList(alSym("if"), alList(alSym(">"), alSym("vlen"), 0), 0, alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("victim")), 80))), alList(alSym("snap"), alSym("i64"), alList(alSym("+"), alList(alSym("+"), alSym("stc"), 114688), alList(alSym("shl"), alList(alSym("and"), alSym("vid"), 255), 4))), alList(alSym("go"), alSym("i64"), alList(alSym("if"), alList(alSym(">="), alSym("vlen"), 256), 1, 0))), alList(alSym("if"), alList(alSym(">"), alSym("vlen"), 0), alList(alSym("set!"), alSym("seen"), alList(alSym("or"), alSym("seen"), 1))), alList(alSym("if"), alList(alSym("=="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("victim")), 176), 0), alList(alSym("set!"), alSym("seen"), alList(alSym("or"), alSym("seen"), 2))), alList(alSym("if"), alList(alSym("and"), alList(alSym("or"), alList(alSym(">"), alSym("vlen"), 0), alList(alSym("!="), alSym("vrn_h"), 0)), alList(alSym("=="), alSym("go"), 0)), alList(alSym("let"), alList(alList(alSym("tag"), alSym("i64"), alList(alSym("if"), alList(alSym(">"), alSym("vlen"), 0), alList(alSym("shl"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("victim")), 160), 1), alList(alSym("call"), "rt_acr_rn_tag", alSym("victim"))))), alList(alSym("if"), alList(alSym("!="), alSym("tag"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("snap")), 0)), alList(alSym("progn"), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("snap")), 0, alSym("tag")), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("snap")), 8, 0), alList(alSym("if"), alList(alSym("!="), alSym("vrn_h"), 0), alList(alSym("set!"), alSym("seen"), alList(alSym("or"), alSym("seen"), 2)))), alList(alSym("let"), alList(alList(alSym("now"), alSym("i64"), alList(alSym("call"), "rt_acr_clock_now", alSym("stc"))), alList(alSym("t0"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("snap")), 8))), alList(alSym("set!"), alSym("seen"), alList(alSym("or"), alSym("seen"), 1)), alList(alSym("if"), alList(alSym("=="), alSym("t0"), 0), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("snap")), 8, alList(alSym("if"), alList(alSym("=="), alSym("now"), 0), 1, alSym("now"))), alList(alSym("if"), alList(alSym("or"), alList(alSym("<"), alSym("now"), alSym("t0")), alList(alSym(">="), alList(alSym("-"), alSym("now"), alSym("t0")), 200000)), alList(alSym("set!"), alSym("go"), 1))))))), alList(alSym("if"), alList(alSym("and"), alList(alSym("!="), alSym("go"), 0), alList(alSym(">"), alSym("v_cl"), 0), alList(alSym("!="), alSym("v_stc"), 0)), alUnquote(xaAcrClStealVictimForm(
		alSym("w"),
		alSym("wid"),
		alSym("victim"),
		alSym("v_stc"),
		alSym("v_cl"),
		alSym("snap"),
	))), alList(alSym("if"), alList(alSym("and"), alList(alSym("!="), alSym("go"), 0), alList(alSym("!="), alSym("v_inb"), 0), alList(alSym("!="), alSym("v_stc"), 0)), alList(alSym("let"), alList(alList(alSym("isa"), alSym("i64"), alList(alSym("call"), "rt_acr_inbox_steal", alSym("w"), alSym("wid"), alSym("victim"), alSym("v_stc"), alSym("snap")))), alList(alSym("if"), alList(alSym("!="), alSym("isa"), 0), alList(alSym("ret"), alSym("isa"))))), alList(alSym("if"), alList(alSym("and"), alList(alSym("!="), alSym("go"), 0), alList(alSym("or"), alList(alSym("!="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("victim")), 8), 0), alList(alSym("!="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("victim")), 80), 0)), alList(alSym("=="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("victim")), 0), 0)), alList(alSym("let-mv"), alList(alList(alSym("old_lk"), alSym("i64")), alList(alSym("got_lk"), alSym("b1"))), alList(alSym("cas"), alSym("i64"), alList(alSym("i64->ptr"), alSym("victim")), 0, 0, 1), alList(alSym("if"), alSym("got_lk"), alList(alSym("let*"), alList(alList(alSym("cur"), alSym("i64"), 0), alList(alSym("prev"), alSym("i64"), 0), alList(alSym("want"), alSym("i64"), alList(alSym("shr"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("victim")), 152), 1)), alList(alSym("lim"), alSym("i64"), alList(alSym("if"), alList(alSym("<"), alSym("want"), 1), 1, alList(alSym("if"), alList(alSym(">"), alSym("want"), 32), 32, alSym("want")))), alList(alSym("got"), alSym("i64"), 0), alList(alSym("scanned"), alSym("i64"), 0), alList(alSym("first"), alSym("i64"), 0), alList(alSym("last"), alSym("i64"), 0)), alList(alSym("set!"), alSym("cur"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("victim")), 8)), alList(alSym("while"), alList(alSym("and"), alList(alSym("!="), alSym("cur"), 0), alList(alSym("<"), alSym("got"), alSym("lim")), alList(alSym("<"), alSym("scanned"), 64)), alList(alSym("let"), alList(alList(alSym("vnxt"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("cur")), 56))), alList(alSym("set!"), alSym("scanned"), alList(alSym("+"), alSym("scanned"), 1)), alList(alSym("if"), alList(alSym("and"), alList(alSym("=="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("cur")), 16), 0), alList(alSym("=="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("cur")), 144), 0)), alList(alSym("progn"), alList(alSym("if"), alList(alSym("=="), alSym("prev"), 0), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("victim")), 8, alSym("vnxt")), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("prev")), 56, alSym("vnxt"))), alList(alSym("if"), alList(alSym("=="), alSym("vnxt"), 0), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("victim")), 16, alSym("prev"))), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alSym("cur")), 8, alSym("wid")), alList(alSym("if"), alList(alSym("=="), alSym("first"), 0), alList(alSym("set!"), alSym("first"), alSym("cur")), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("last")), 56, alSym("cur"))), alList(alSym("set!"), alSym("last"), alSym("cur")), alList(alSym("set!"), alSym("got"), alList(alSym("+"), alSym("got"), 1))), alList(alSym("set!"), alSym("prev"), alSym("cur"))), alList(alSym("set!"), alSym("cur"), alSym("vnxt")))), alList(alSym("if"), alList(alSym(">"), alSym("got"), 0), alList(alSym("progn"), alList(alSym("call-void"), "rt_acr_runq_dec_locked", alSym("victim"), alSym("got")), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("victim")), 56, alList(alSym("-"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("victim")), 56), alSym("got"))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("last")), 56, 0), alList(alSym("call-void"), "rt_spin_unlock", alSym("victim")), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("snap")), 8, 0), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("first")), 16, 1), alList(alSym("let"), alList(alList(alSym("rest"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("first")), 56)), alList(alSym("ldp"), alSym("i64"), alList(alSym("+"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("w")), 48), 127576))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("first")), 56, 0), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("ldp")), 0, alList(alSym("+"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("ldp")), 0), alSym("got"))), alList(alSym("if"), alList(alSym("!="), alSym("rest"), 0), alList(alSym("progn"), alList(alSym("while"), alList(alSym("!="), alSym("rest"), 0), alList(alSym("let"), alList(alList(alSym("rn"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("rest")), 56))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("rest")), 56, 0), alUnquote(xaAcrClPushPubForm(alSym("w"), alSym("rest"), nil)), alList(alSym("set!"), alSym("rest"), alSym("rn")))), alList(alSym("call-void"), "rt_acr_wake_sleeping_peer", alSym("w"))))), alList(alSym("ret"), alSym("first"))), alList(alSym("let"), alList(alList(alSym("vrn"), alSym("i64"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("victim")), 80))), alList(alSym("if"), alList(alSym("and"), alList(alSym("!="), alSym("vrn"), 0), alList(alSym("=="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("vrn")), 16), 0), alList(alSym("=="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("vrn")), 144), 0), alList(alSym("=="), alList(alSym("call"), "rt_acr_rn_tag", alSym("victim")), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("snap")), 0))), alList(alSym("let-mv"), alList(alList(alSym("_old_rn"), alSym("i64")), alList(alSym("rn_ok"), alSym("b1"))), alList(alSym("cas"), alSym("i64"), alList(alSym("i64->ptr"), alSym("victim")), 80, alSym("vrn"), 0), alList(alSym("if"), alSym("rn_ok"), alList(alSym("progn"), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alSym("vrn")), 8, alSym("wid")), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("vrn")), 56, 0), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("vrn")), 16, 1), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("victim")), 56, alList(alSym("-"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("victim")), 56), 1)), alList(alSym("call-void"), "rt_spin_unlock", alSym("victim")), alList(alSym("let"), alList(alList(alSym("ldp"), alSym("i64"), alList(alSym("+"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("w")), 48), 127576))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("ldp")), 0, alList(alSym("+"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("ldp")), 0), 1))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("snap")), 8, 0), alList(alSym("ret"), alSym("vrn"))), alList(alSym("call-void"), "rt_spin_unlock", alSym("victim")))), alList(alSym("call-void"), "rt_spin_unlock", alSym("victim")))))))))), alList(alSym("set!"), alSym("vid"), alList(alSym("+"), alSym("vid"), 1)), alList(alSym("set!"), alSym("k"), alList(alSym("+"), alSym("k"), 1))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("w")), 168, alSym("seen")), alList(alSym("ret"), 0))))))
}

// Emit worker wake claims and local I/O notification.
// local
func xaAcrRtCoreIoWake() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_claim_worker_wake_ex",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("wp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("w")}},
					[]any{alSym("sf"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("wp"), 176}},
				},
				[]any{alSym("$x13"), alSym("sf"), []any{alSym("ret"), 0}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sf"), 1},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("_old"), alSym("i64")}, []any{alSym("claimed"), alSym("b1")}},
						[]any{alSym("cas"), alSym("i64"), alSym("wp"), 176, 1, 0},
						[]any{
							alSym("$x11"),
							alSym("claimed"),
							[]any{alSym("xadd"), alSym("i64"), alSym("wp"), 32, 1},
							[]any{alSym("ret"), 1},
						},
					},
				},
				[]any{
					alSym("impl"),
					[]any{alSym("acr-no-reactor"), []any{alSym("progn")}},
					[]any{
						alSym("portable"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sf"), 2},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("_old2"), alSym("i64")}, []any{alSym("claimed2"), alSym("b1")}},
								[]any{alSym("cas"), alSym("i64"), alSym("wp"), 176, 2, 0},
								[]any{
									alSym("$x11"),
									alSym("claimed2"),
									[]any{alSym("xadd"), alSym("i64"), alSym("wp"), 32, 1},
									[]any{alSym("ret"), 2},
								},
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
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("k"), []any{alSym("call"), "rt_acr_claim_worker_wake_ex", alSym("w")}},
				[]any{alSym("ret"), []any{alSym("if"), []any{alSym("!="), alSym("k"), 0}, 1, 0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_reactor_shard_has_waiters",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("i64"),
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
					alSym("$x9"),
					[]any{
						alSym("wid"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72},
						alSym("nsh"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_nwshards"}},
							0,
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
						alSym("$x9"),
						[]any{alSym("sh"), []any{alSym("+"), alSym("shs"), []any{alSym("shl"), alSym("wid"), 7}}},
						[]any{
							alSym("if"),
							[]any{
								alSym(">"),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 32},
								0,
							},
							[]any{alSym("ret"), 1},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 48},
								0,
							},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 0, 1},
								0,
							},
							[]any{alSym("call-void"), "rt_spin_lock", alSym("sh")},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("r"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 48},
								alSym("act"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("r"), 0},
										[]any{
											alSym("or"),
											[]any{
												alSym("!="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 232},
												0,
											},
											[]any{
												alSym("!="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 392},
												0,
											},
											[]any{
												alSym("!="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("r")}, 216},
												0,
											},
										},
									},
									1,
									0,
								},
							},
							[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sh")}, 0, 0},
							[]any{alSym("ret"), alSym("act")},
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
					alSym("$x9"),
					[]any{
						alSym("wid"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72},
						alSym("nsh"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_reactor_nwshards"}},
							0,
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
						alSym("$x9"),
						[]any{
							alSym("evfd"),
							[]any{alSym("$x6"), []any{alSym("+"), alSym("shs"), []any{alSym("shl"), alSym("wid"), 7}}, 16},
							alSym("one"),
							[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
						},
						[]any{
							alSym("$x11"),
							[]any{alSym(">="), alSym("evfd"), 0},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("one")}, 0, 1},
							[]any{
								alSym("$x9"),
								[]any{alSym("rc"), []any{alSym("sys"), alSym("write"), alSym("evfd"), alSym("one"), 8}},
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
		[]any{
			alSym("routine"),
			"rt_acr_signal_worker",
			[]any{[]any{alSym("$x7"), alSym("w"), alSym("kind")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("kind"), 1},
				[]any{alSym("sys-void"), alSym("futex"), []any{alSym("+"), alSym("w"), 32}, 129, 1, 0, 0, 0},
				[]any{
					alSym("impl"),
					[]any{alSym("acr-no-reactor"), []any{alSym("progn")}},
					[]any{
						alSym("portable"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("kind"), 2},
							[]any{alSym("call-void"), "rt_acr_reactor_kick_worker", alSym("w")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_wake_local_io",
			[]any{[]any{alSym("$x7"), alSym("w"), alSym("wid"), alSym("act"), alSym("waiter"), alSym("take")}},
			alSym("i64"),
			[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
			[]any{
				alSym("$x11"),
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
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
				[]any{alSym("ret"), 0},
			},
			[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("waiter")}, 56, 1},
			[]any{
				alSym("$x3"),
				[]any{alSym("i64->ptr"), alSym("act")},
				128,
				1,
				16,
				[]any{alSym("$x12"), alSym("take"), 1, 0},
			},
			[]any{
				alSym("$x13"),
				alSym("take"),
				[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("w"), alSym("act")},
			},
			[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
			[]any{alSym("ret"), []any{alSym("$x12"), alSym("take"), 2, 1}},
		},
	}
}

// Emit batched I/O wakeup and handoff bookkeeping.
// local
func xaAcrRtCoreIoWakeBatch() any {
	return []any{[]any{alSym("routine"), "rt_acr_wake_batch_on_worker", []any{[]any{alSym("$x7"), alSym("w"), alSym("wlist"), alSym("take_first")}}, alSym("i64"), []any{
		alSym("$x9"),
		[]any{
			alSym("warr"),
			[]any{
				alSym("load-acq"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_workers_ptr"}},
				0,
			},
			alSym("wid"),
			[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 72},
			alSym("self_act"),
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122888}},
				0,
			},
			alSym("first_act"),
			0,
			alSym("pushed_w"),
			0,
			alSym("cur"),
			alSym("wlist"),
			alSym("rest_head"),
			0,
			alSym("rest_tail"),
			0,
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("!="),
				[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0, 1},
				0,
			},
			[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
		},
		[]any{
			alSym("$x9"),
			[]any{alSym("bh"), 0, alSym("bt"), 0, alSym("bc"), 0},
			[]any{
				alSym("while"),
				[]any{alSym("!="), alSym("cur"), 0},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("nxt"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
						alSym("act"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 40},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("act"), 0},
							[]any{alSym("=="), alSym("act"), alSym("self_act")},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 216, 1},
							[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 56, 1},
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
								alSym("$x9"),
								[]any{
									alSym("take"),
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
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 56, 1},
								[]any{alSym("$x3"), []any{alSym("i64->ptr"), alSym("act")}, 128, 1, 16, alSym("take")},
								[]any{
									alSym("$x12"),
									alSym("take"),
									[]any{alSym("set!"), alSym("first_act"), alSym("act")},
									[]any{
										alSym("progn"),
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 56, 0},
										[]any{
											alSym("$x13"),
											alSym("bt"),
											[]any{alSym("set!"), alSym("bh"), alSym("act")},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bt")}, 56, alSym("act")},
										},
										[]any{alSym("set!"), alSym("bt"), alSym("act")},
										[]any{alSym("$x23"), alSym("bc"), 1},
									},
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0, 0},
								[]any{
									alSym("$x13"),
									alSym("rest_tail"),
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
					},
					[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("bc"), 0},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("w")}},
						[]any{
							alSym("tl"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 16},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("wp"),
						152,
						[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("wp"), 152}, alSym("bc")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tl"), 0},
						[]any{alSym("store"), alSym("i64"), alSym("wp"), 8, alSym("bh")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tl")}, 56, alSym("bh")},
					},
					[]any{alSym("store"), alSym("i64"), alSym("wp"), 16, alSym("bt")},
					[]any{alSym("set!"), alSym("pushed_w"), 1},
				},
			},
		},
		[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 0, 0},
		[]any{alSym("set!"), alSym("cur"), alSym("rest_head")},
		[]any{
			alSym("while"),
			[]any{alSym("!="), alSym("cur"), 0},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("nxt"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
					alSym("act"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 40},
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
						alSym("$x9"),
						[]any{
							alSym("local"),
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
						[]any{
							alSym("$x12"),
							alSym("local"),
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("local"), 2},
									[]any{alSym("$x10"), alSym("first_act"), alSym("act"), alSym("pushed_w"), 1},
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
					alSym("$x12"),
					alSym("act"),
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
									alSym("$x9"),
									[]any{alSym("ow"), 0, alSym("taken"), 0, alSym("need_wake"), 0, alSym("wake_peer"), 0},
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
														alSym("$x11"),
														[]any{
															alSym("=="),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16},
															5,
														},
														[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, 0},
														[]any{
															alSym("$x11"),
															[]any{alSym("and"), []any{alSym("!="), alSym("ow"), alSym("w")}, []any{alSym("=="), []any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 144}, 0}},
															[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 8, alSym("wid")},
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ow")}, 56, []any{alSym("-"), []any{alSym("$x6"), alSym("ow"), 56}, 1}},
															[]any{alSym("call-void"), "rt_spin_unlock", alSym("ow")},
															[]any{alSym("set!"), alSym("ow"), alSym("w")},
															[]any{alSym("call-void"), "rt_spin_lock", alSym("ow")},
															[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 56, []any{alSym("+"), []any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 56}, 1}},
														},
														[]any{
															alSym("if"),
															[]any{alSym("and"), []any{alSym("=="), alSym("ow"), alSym("w")}, []any{alSym("!="), alSym("take_first"), 0}, []any{alSym("=="), alSym("first_act"), 0}},
															[]any{alSym("progn"), []any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 1}, []any{alSym("$x10"), alSym("first_act"), alSym("act"), alSym("taken"), 1}},
															[]any{alSym("progn"), []any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 16, 0}, []any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("ow"), alSym("act")}, []any{alSym("if"), []any{alSym("=="), alSym("ow"), alSym("w")}, []any{alSym("set!"), alSym("pushed_w"), 1}, []any{alSym("progn"), []any{alSym("$x10"), alSym("wake_peer"), 1, alSym("need_wake"), []any{alSym("call"), "rt_acr_claim_worker_wake_ex", alSym("ow")}}, []any{alSym("$x15"), []any{alSym("and"), []any{alSym("!="), alSym("need_wake"), 0}, []any{alSym("=="), []any{alSym("$x6"), alSym("ow"), 8}, []any{alSym("$x6"), alSym("ow"), 16}}}, alSym("wake_peer"), 0}}}},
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
			alSym("$x12"),
			alSym("pushed_w"),
			[]any{alSym("call-void"), "rt_acr_wake_sleeping_peer_io", alSym("w")},
		},
		[]any{alSym("ret"), alSym("first_act")},
	}}}
}

// Emit pooled 4 KiB (16 KiB AArch64) closure-capture block allocation and bounded release.
// local
func xaAcrRtCoreCapPool() any {
	return alQuasiquote(alList(alList(alSym("routine"), "rt_acr_cap_pgz", nil, alSym("->"), alList(alSym("i64")), alList(alSym("attrs"), alSym("noguard")), alList(alSym("ret"), alList(alSym("if"), alList(alSym("=="), alList(alSym("arch-id")), 1), 16384, 4096))), alList(alSym("routine"), "rt_acr_cap_alloc", nil, alSym("->"), alList(alSym("i64")), alList(alSym("attrs"), alSym("noguard")), alList(alSym("let"), alList(alList(alSym("mslot"), alSym("i64"), alList(alSym("call"), "rt_acr_mag_slot", 127520))), alList(alSym("if"), alList(alSym("!="), alSym("mslot"), 0), alList(alSym("let"), alList(alList(alSym("hd"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mslot")), 0))), alList(alSym("if"), alList(alSym("!="), alSym("hd"), 0), alList(alSym("progn"), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mslot")), 0, alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("hd")), 0)), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mslot")), 8, alList(alSym("-"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mslot")), 8), 1)), alList(alSym("ret"), alSym("hd"))))))), alList(alSym("let"), alList(alList(alSym("lk"), alSym("i64"), alList(alSym("sym-addr"), "acr_cap_lock")), alList(alSym("fp"), alSym("i64"), alList(alSym("sym-addr"), "acr_cap_free")), alList(alSym("cp"), alSym("i64"), alList(alSym("sym-addr"), "acr_cap_cnt"))), alList(alSym("call-void"), "rt_spin_lock", alSym("lk")), alList(alSym("let"), alList(alList(alSym("hd"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("fp")), 0))), alList(alSym("if"), alList(alSym("!="), alSym("hd"), 0), alList(alSym("progn"), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("fp")), 0, alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("hd")), 0)), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("cp")), 0, alList(alSym("-"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("cp")), 0), 1)), alList(alSym("xadd"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_cap_act")), 0, 1), alList(alSym("call-void"), "rt_spin_unlock", alSym("lk")), alList(alSym("ret"), alSym("hd"))))), alList(alSym("call-void"), "rt_spin_unlock", alSym("lk"))), alList(alSym("let*"), alList(alList(alSym("pgz"), alSym("i64"), alList(alSym("call"), "rt_acr_cap_pgz")), alList(alSym("m"), alSym("i64"), alList(alSym("sys"), alSym("mmap"), 0, alSym("pgz"), 3, 34, -1, 0))), alList(alSym("if"), alList(alSym("or"), alList(alSym("<="), alSym("m"), 0), alList(alSym("u>"), alSym("m"), -4096)), alList(alSym("ret"), 0)), alList(alSym("ret"), alSym("m")))), alList(alSym("routine"), "rt_acr_cap_release", alList(alList(alSym("base"), alSym("i64")), alList(alSym("sz"), alSym("i64"))), alSym("->"), nil, alList(alSym("attrs"), alSym("noguard")), alList(alSym("if"), alList(alSym("or"), alList(alSym("=="), alSym("base"), 0), alList(alSym("<="), alSym("sz"), 0)), alList(alSym("ret"))), alList(alSym("let"), alList(alList(alSym("pgz"), alSym("i64"), alList(alSym("call"), "rt_acr_cap_pgz")), alList(alSym("pcap"), alSym("i64"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_pool_cap")), 0))), alList(alSym("if"), alList(alSym("and"), alList(alSym("=="), alSym("sz"), alSym("pgz")), alList(alSym(">"), alSym("pcap"), 0)), alList(alSym("progn"), alList(alSym("let"), alList(alList(alSym("mslot"), alSym("i64"), alList(alSym("call"), "rt_acr_mag_slot", 127520)), alList(alSym("wcap"), alSym("i64"), alList(alSym("if"), alList(alSym("<"), alSym("pcap"), 16), alSym("pcap"), 16))), alList(alSym("if"), alList(alSym("!="), alSym("mslot"), 0), alList(alSym("let"), alList(alList(alSym("cnt"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mslot")), 8))), alList(alSym("if"), alList(alSym("<"), alSym("cnt"), alSym("wcap")), alList(alSym("progn"), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("base")), 0, alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mslot")), 0)), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mslot")), 0, alSym("base")), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mslot")), 8, alList(alSym("+"), alSym("cnt"), 1)), alList(alSym("if"), alList(alSym("=="), alSym("cnt"), 4), alList(alSym("xadd"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_cap_act")), 0, 1)), alList(alSym("ret"))))))), alList(alSym("let*"), alList(alList(alSym("lk"), alSym("i64"), alList(alSym("sym-addr"), "acr_cap_lock")), alList(alSym("fp"), alSym("i64"), alList(alSym("sym-addr"), "acr_cap_free")), alList(alSym("cp"), alSym("i64"), alList(alSym("sym-addr"), "acr_cap_cnt")), alList(alSym("nw_c"), alSym("i64"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_nworkers")), 0)), alList(alSym("gmax"), alSym("i64"), alList(alSym("if"), alList(alSym(">"), alSym("nw_c"), 16), alList(alSym("shl"), alSym("nw_c"), 4), 256)), alList(alSym("gcap"), alSym("i64"), alList(alSym("if"), alList(alSym("<"), alSym("pcap"), 16), alSym("pcap"), alSym("gmax")))), alList(alSym("call-void"), "rt_spin_lock", alSym("lk")), alList(alSym("let"), alList(alList(alSym("gcnt"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("cp")), 0))), alList(alSym("if"), alList(alSym("<"), alSym("gcnt"), alSym("gcap")), alList(alSym("progn"), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("base")), 0, alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("fp")), 0)), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("fp")), 0, alSym("base")), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("cp")), 0, alList(alSym("+"), alSym("gcnt"), 1)), alList(alSym("xadd"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_cap_act")), 0, 1), alList(alSym("call-void"), "rt_spin_unlock", alSym("lk")), alList(alSym("ret"))))), alList(alSym("call-void"), "rt_spin_unlock", alSym("lk")))))), alList(alSym("sys-void"), alSym("munmap"), alSym("base"), alSym("sz")), alList(alSym("ret"))), alList(alSym("routine"), "rt_acr_cap_reclaim_idle", alList(alList(alSym("w"), alSym("i64")), alList(alSym("wseq_s"), alSym("i64")), alList(alSym("dl"), alSym("i64"))), alSym("->"), nil, alList(alSym("attrs"), alSym("noguard")), alList(alSym("let*"), alList(alList(alSym("pcap"), alSym("i64"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_pool_cap")), 0)), alList(alSym("keep"), alSym("i64"), alList(alSym("if"), alList(alSym("<="), alSym("pcap"), 16), 0, 4)), alList(alSym("pgz"), alSym("i64"), alList(alSym("call"), "rt_acr_cap_pgz")), alList(alSym("epfd"), alSym("i64"), -1), alList(alSym("mslot"), alSym("i64"), alList(alSym("+"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("w")), 48), 127520))), alUnquote(xaAcrRtCoreIdleEpfd()), alList(alSym("if"), alList(alSym("and"), alList(alSym(">"), alSym("keep"), 0), alList(alSym("<="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mslot")), 8), alSym("keep")), alList(alSym("<="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_cap_cnt")), 0), alSym("keep"))), alList(alSym("ret"))), alList(alSym("if"), alList(alSym("and"), alList(alSym(">"), alSym("keep"), 0), alList(alSym("=="), alList(alSym("call"), "rt_acr_cap_trim_ready"), 0)), alList(alSym("ret"))), alList(alSym("while"), alList(alSym("and"), alList(alSym(">"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mslot")), 8), alSym("keep")), alList(alSym("!="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mslot")), 0), 0), alList(alSym("=="), alList(alSym("call"), "rt_acr_slab_reclaim_yield", alSym("w"), alSym("wseq_s"), alSym("dl"), alSym("epfd")), 0)), alList(alSym("let*"), alList(alList(alSym("hd"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mslot")), 0)), alList(alSym("nx"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("hd")), 0))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mslot")), 0, alSym("nx")), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mslot")), 8, alList(alSym("-"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mslot")), 8), 1)), alList(alSym("sys-void"), alSym("munmap"), alSym("hd"), alSym("pgz")))), alList(alSym("let"), alList(alList(alSym("cp"), alSym("i64"), alList(alSym("sym-addr"), "acr_cap_cnt")), alList(alSym("fp"), alSym("i64"), alList(alSym("sym-addr"), "acr_cap_free")), alList(alSym("lk"), alSym("i64"), alList(alSym("sym-addr"), "acr_cap_lock"))), alList(alSym("while"), alList(alSym("and"), alList(alSym(">"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("cp")), 0), alSym("keep")), alList(alSym("=="), alList(alSym("call"), "rt_acr_slab_reclaim_yield", alSym("w"), alSym("wseq_s"), alSym("dl"), alSym("epfd")), 0)), alList(alSym("let"), alList(alList(alSym("batch"), alSym("i64"), 0)), alList(alSym("call-void"), "rt_spin_lock", alSym("lk")), alList(alSym("let"), alList(alList(alSym("gcnt"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("cp")), 0))), alList(alSym("if"), alList(alSym("and"), alList(alSym("=="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("w")), 32), alSym("wseq_s")), alList(alSym(">"), alSym("gcnt"), alSym("keep"))), alList(alSym("let"), alList(alList(alSym("want"), alSym("i64"), alList(alSym("-"), alSym("gcnt"), alSym("keep"))), alList(alSym("n"), alSym("i64"), 0)), alList(alSym("if"), alList(alSym(">"), alSym("want"), 16), alList(alSym("set!"), alSym("want"), 16)), alList(alSym("while"), alList(alSym("<"), alSym("n"), alSym("want")), alList(alSym("let"), alList(alList(alSym("hd"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("fp")), 0))), alList(alSym("if"), alList(alSym("=="), alSym("hd"), 0), alList(alSym("break"))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("fp")), 0, alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("hd")), 0)), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("hd")), 0, alSym("batch")), alList(alSym("set!"), alSym("batch"), alSym("hd")), alList(alSym("set!"), alSym("n"), alList(alSym("+"), alSym("n"), 1)))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("cp")), 0, alList(alSym("-"), alSym("gcnt"), alSym("n")))))), alList(alSym("call-void"), "rt_spin_unlock", alSym("lk")), alList(alSym("if"), alList(alSym("=="), alSym("batch"), 0), alList(alSym("break"))), alList(alSym("while"), alList(alSym("!="), alSym("batch"), 0), alList(alSym("let"), alList(alList(alSym("nx"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("batch")), 0))), alList(alSym("sys-void"), alSym("munmap"), alSym("batch"), alSym("pgz")), alList(alSym("set!"), alSym("batch"), alSym("nx"))))))), alList(alSym("ret"))))))
}

// Emit zero-mmap small closure-capture copying with fallback to rt_w2p_copy_capture.
// local
func xaAcrRtCoreCapCopy() any {
	return []any{[]any{
		alSym("routine"),
		"rt_acr_cap_copy_one_small",
		[]any{
			[]any{
				alSym("$x7"),
				alSym("vw"),
				alSym("ns"),
				alSym("hp"),
				alSym("os"),
				alSym("ob"),
				alSym("tab"),
				alSym("cnt_slot"),
				alSym("bump_slot"),
				alSym("end_lim"),
				alSym("dst_tc"),
			},
		},
		alSym("i64"),
		[]any{
			alSym("let"),
			[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("vw"), 7}}},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 0}, []any{alSym("=="), alSym("vw"), 7}},
				[]any{alSym("ret"), alSym("vw")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("vw"), alSym("tg")}},
					[]any{
						alSym("in_src"),
						alSym("b1"),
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
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("not"), alSym("in_src")},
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
							[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 2}, []any{alSym("=="), alSym("tg"), 5}},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("hdr"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 4}, 0},
										[]any{alSym("=="), []any{alSym("and"), alSym("hdr"), 248}, 144},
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
										[]any{alSym("ret"), -3},
									},
								},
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
					alSym("$x9"),
					[]any{
						alSym("idx"),
						[]any{
							alSym("and"),
							[]any{alSym("xor"), []any{alSym("shr"), alSym("obj"), 3}, []any{alSym("shr"), alSym("obj"), 10}},
							63,
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("k"),
								[]any{alSym("$x6"), []any{alSym("+"), alSym("tab"), []any{alSym("shl"), alSym("idx"), 4}}, 0},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("k"), 0}, []any{alSym("break")}},
							[]any{
								alSym("$x14"),
								[]any{alSym("=="), alSym("k"), alSym("obj")},
								[]any{alSym("$x6"), []any{alSym("+"), alSym("tab"), []any{alSym("shl"), alSym("idx"), 4}}, 8},
							},
							[]any{alSym("set!"), alSym("idx"), []any{alSym("and"), []any{alSym("+"), alSym("idx"), 1}, 63}},
						},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("cnt"),
							[]any{alSym("$x6"), alSym("cnt_slot"), 0},
							alSym("hdr"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
							alSym("sub"),
							[]any{alSym("and"), alSym("hdr"), 248},
							alSym("totb"),
							[]any{alSym("shr"), alSym("hdr"), 8},
							alSym("dst"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bump_slot")}, 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("=="), alSym("tg"), 5}, []any{alSym("=="), alSym("sub"), 40}},
							[]any{alSym("ret"), -1},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym(">="), alSym("cnt"), 48},
								[]any{alSym("u>"), []any{alSym("+"), alSym("dst"), alSym("totb")}, alSym("end_lim")},
							},
							[]any{alSym("ret"), -2},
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
							alSym("$x9"),
							[]any{alSym("nv"), []any{alSym("or"), alSym("dst"), alSym("tg")}},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("bump_slot")},
								0,
								[]any{alSym("+"), alSym("dst"), alSym("totb")},
							},
							[]any{
								alSym("$x3"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), []any{alSym("shl"), alSym("idx"), 4}}},
								0,
								alSym("obj"),
								8,
								alSym("nv"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("cnt_slot")},
								0,
								[]any{alSym("+"), alSym("cnt"), 1},
							},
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
											[]any{alSym("ret"), -3},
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
	}, []any{
		alSym("routine"),
		"rt_acr_copy_capture",
		[]any{[]any{alSym("clo"), alSym("val")}, []any{alSym("dst_tc"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("val"), alSym("i64"), alSym("i64"), alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("$x2"),
					alSym("cw"),
					[]any{alSym("val->i64"), alSym("clo")},
					alSym("cobj"),
					[]any{alSym("-"), alSym("cw"), 4},
					alSym("ns"),
					[]any{alSym("tc-load"), alSym("nursery-start")},
					alSym("hp"),
					[]any{alSym("hp-get")},
					alSym("os"),
					[]any{alSym("tc-load"), alSym("old-start")},
					alSym("ob"),
					[]any{alSym("tc-load"), alSym("old-bump")},
				},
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
				alSym("$x8"),
				[]any{
					alSym("pgz"),
					[]any{alSym("call"), "rt_acr_cap_pgz"},
					alSym("blk"),
					[]any{alSym("call"), "rt_acr_cap_alloc"},
				},
				[]any{
					alSym("$x16"),
					[]any{alSym("=="), alSym("blk"), 0},
					"rt_w2p_copy_capture",
					alSym("clo"),
					alSym("dst_tc"),
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("tab"),
						[]any{alSym("ptr->i64"), []any{alSym("alloca"), 1024}},
						alSym("cnt_slot"),
						[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
						alSym("bump_slot"),
						[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
						alSym("end_lim"),
						[]any{alSym("+"), alSym("blk"), alSym("pgz")},
						alSym("zi"),
						0,
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("zi"), 1024},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), alSym("zi")}},
							0,
							0,
						},
						[]any{alSym("$x23"), alSym("zi"), 16},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cnt_slot")}, 0, 0},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("bump_slot")},
						0,
						alSym("blk"),
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("ncw"),
							[]any{
								alSym("call"),
								"rt_acr_cap_copy_one_small",
								alSym("cw"),
								alSym("ns"),
								alSym("hp"),
								alSym("os"),
								alSym("ob"),
								alSym("tab"),
								alSym("cnt_slot"),
								alSym("bump_slot"),
								alSym("end_lim"),
								alSym("dst_tc"),
							},
							alSym("ovf"),
							0,
						},
						[]any{
							alSym("$x11"),
							[]any{alSym("or"), []any{alSym("=="), alSym("ncw"), -1}, []any{alSym("=="), alSym("ncw"), -3}},
							[]any{alSym("call-void"), "rt_acr_cap_release", alSym("blk"), alSym("pgz")},
							[]any{alSym("ret"), []any{nil}, alSym("ncw"), 0, 0},
						},
						[]any{alSym("$x15"), []any{alSym("=="), alSym("ncw"), -2}, alSym("ovf"), 1},
						[]any{
							alSym("$x9"),
							[]any{alSym("scan"), alSym("blk")},
							[]any{
								alSym("while"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("ovf"), 0},
									[]any{
										alSym("u<"),
										alSym("scan"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bump_slot")}, 0},
									},
								},
								[]any{
									alSym("$x8"),
									[]any{
										alSym("hdr"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("scan")}, 0},
										alSym("sub"),
										[]any{alSym("and"), alSym("hdr"), 248},
										alSym("totb"),
										[]any{alSym("shr"), alSym("hdr"), 8},
										alSym("sbeg"),
										0,
										alSym("send"),
										0,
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
												[]any{alSym("=="), alSym("sub"), 64},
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
												alSym("$x8"),
												[]any{
													alSym("ov"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
													alSym("nv"),
													[]any{
														alSym("call"),
														"rt_acr_cap_copy_one_small",
														alSym("ov"),
														alSym("ns"),
														alSym("hp"),
														alSym("os"),
														alSym("ob"),
														alSym("tab"),
														alSym("cnt_slot"),
														alSym("bump_slot"),
														alSym("end_lim"),
														alSym("dst_tc"),
													},
												},
												[]any{
													alSym("$x11"),
													[]any{alSym("or"), []any{alSym("=="), alSym("nv"), -1}, []any{alSym("=="), alSym("nv"), -3}},
													[]any{alSym("call-void"), "rt_acr_cap_release", alSym("blk"), alSym("pgz")},
													[]any{alSym("ret"), []any{nil}, alSym("nv"), 0, 0},
												},
												[]any{
													alSym("$x11"),
													[]any{alSym("=="), alSym("nv"), -2},
													[]any{alSym("set!"), alSym("ovf"), 1},
													[]any{alSym("break")},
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
							alSym("$x12"),
							alSym("ovf"),
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w2p_sbin_release_all_tc", alSym("dst_tc"), 1},
								[]any{alSym("call-void"), "rt_w1s_fut_weak_release_all", alSym("dst_tc"), 0},
								[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", alSym("dst_tc")},
								[]any{alSym("call-void"), "rt_w1s_fut_weak_unmap_tab", alSym("dst_tc")},
								[]any{alSym("call-void"), "rt_acr_cap_release", alSym("blk"), alSym("pgz")},
								[]any{alSym("tailcall"), "rt_w2p_copy_capture", alSym("clo"), alSym("dst_tc")},
							},
						},
						[]any{
							alSym("ret"),
							[]any{alSym("i64->val"), alSym("ncw")},
							alSym("blk"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bump_slot")}, 0},
							alSym("end_lim"),
						},
					},
				},
			},
		},
	}}
}

// Emit the ACR old-gen slab pool's size classes (buckets: 64K, 128K, 256K, 512K, 1M, 2M), the promotion limit of a
// pooled slab, and the byte cap with its CAS reservation.
// local
func xaAcrRtCoreOldPoolSizing() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_old_bucket",
			[]any{[]any{alSym("sz"), alSym("i64")}},
			alSym("i64"),
			[]any{alSym("if"), []any{alSym("=="), alSym("sz"), 65536}, []any{alSym("ret"), 0}},
			[]any{alSym("if"), []any{alSym("=="), alSym("sz"), 131072}, []any{alSym("ret"), 1}},
			[]any{alSym("if"), []any{alSym("=="), alSym("sz"), 262144}, []any{alSym("ret"), 2}},
			[]any{alSym("if"), []any{alSym("=="), alSym("sz"), 524288}, []any{alSym("ret"), 3}},
			[]any{alSym("if"), []any{alSym("=="), alSym("sz"), 1048576}, []any{alSym("ret"), 4}},
			[]any{alSym("if"), []any{alSym("=="), alSym("sz"), 2097152}, []any{alSym("ret"), 5}},
			[]any{alSym("ret"), -1},
		},
		[]any{
			alSym("routine"),
			"rt_acr_old_soft_end",
			[]any{[]any{alSym("$x7"), alSym("tc"), alSym("os"), alSym("oe"), alSym("nsz")}},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("osz"), alSym("i64"), []any{alSym("-"), alSym("oe"), alSym("os")}}},
				[]any{
					alSym("$x14"),
					[]any{
						alSym("or"),
						[]any{alSym("u<"), alSym("osz"), 65536},
						[]any{alSym("u>"), alSym("osz"), 2097152},
						[]any{alSym("!="), []any{alSym("and"), alSym("osz"), []any{alSym("-"), alSym("osz"), 1}}, 0},
						[]any{alSym("!="), []any{alSym("$x6"), alSym("tc"), 122904}, 0},
					},
					alSym("oe"),
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("semi"),
						[]any{alSym("$x6"), alSym("tc"), 80},
						alSym("lim"),
						[]any{
							alSym("$x40"),
							alSym("os"),
							[]any{
								alSym("+"),
								[]any{alSym("if"), []any{alSym("u<"), alSym("semi"), 65536}, 65536, alSym("semi")},
								alSym("nsz"),
							},
							4096,
						},
					},
					[]any{
						alSym("ret"),
						[]any{alSym("if"), []any{alSym("u<"), alSym("lim"), alSym("oe")}, alSym("lim"), alSym("oe")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_old_pool_reserve",
			[]any{[]any{alSym("$x7"), alSym("sz"), alSym("cap")}},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("bp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_old_pool_bytes"}},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("cur"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("bp"), 0}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("cur"), 0},
								[]any{alSym("u>"), []any{alSym("+"), alSym("cur"), alSym("sz")}, alSym("cap")},
							},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("_old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
							[]any{
								alSym("cas"),
								alSym("i64"),
								alSym("bp"),
								0,
								alSym("cur"),
								[]any{alSym("+"), alSym("cur"), alSym("sz")},
							},
							[]any{alSym("if"), alSym("ok"), []any{alSym("ret"), 1}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_old_pool_cap",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("cp"),
					[]any{alSym("sym-addr"), "acr_old_pool_cap"},
					alSym("raw"),
					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cp")}, 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("raw"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ocap"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_acr_parse_env_u64",
									[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_old_pool_cap"}},
									23,
									67108864,
									0,
									1073741824,
								},
							},
						},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
							[]any{
								alSym("cas"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("cp")},
								0,
								0,
								[]any{alSym("+"), alSym("ocap"), 1},
							},
							[]any{
								alSym("set!"),
								alSym("raw"),
								[]any{alSym("if"), alSym("ok"), []any{alSym("+"), alSym("ocap"), 1}, alSym("old")},
							},
						},
					},
				},
				[]any{
					alSym("ret"),
					[]any{alSym("if"), []any{alSym(">"), alSym("raw"), 0}, []any{alSym("-"), alSym("raw"), 1}, 0},
				},
			},
		},
	}
}

// Emit byte-capped power-of-2 ACR old-gen slab pool allocation and release (zero-filled reuse, warm or page-dropped).
// local
func xaAcrRtCoreOldPool() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_old_alloc",
			[]any{[]any{alSym("sz"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("b"),
					[]any{alSym("call"), "rt_acr_old_bucket", alSym("sz")},
					alSym("cap"),
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("b"), 0},
						[]any{alSym("call"), "rt_acr_old_pool_cap"},
						0,
					},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("and"), []any{alSym(">="), alSym("b"), 0}, []any{alSym(">"), alSym("cap"), 0}},
					[]any{
						alSym("xadd"),
						alSym("i64"),
						[]any{
							alSym("i64->ptr"),
							[]any{
								alSym("+"),
								[]any{alSym("sym-addr"), "acr_old_bkt_act"},
								[]any{alSym("shl"), alSym("b"), 3},
							},
						},
						0,
						1,
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("mslot"),
							[]any{
								alSym("call"),
								"rt_acr_mag_slot",
								[]any{alSym("+"), 127792, []any{alSym("shl"), alSym("b"), 4}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("mslot"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("hd"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mslot")}, 0},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("hd"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("$x3"),
											[]any{alSym("i64->ptr"), alSym("mslot")},
											0,
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0},
											8,
											[]any{
												alSym("-"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mslot")}, 8},
												1,
											},
										},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0, 0},
										[]any{
											alSym("xadd"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_old_pool_bytes"}},
											0,
											[]any{alSym("-"), 0, alSym("sz")},
										},
										[]any{
											alSym("xadd"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_old_pool_hits"}},
											0,
											1,
										},
										[]any{alSym("ret"), alSym("hd")},
									},
								},
							},
						},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("lk"),
							[]any{alSym("sym-addr"), "acr_old_pool_lock"},
							alSym("fp"),
							[]any{
								alSym("+"),
								[]any{alSym("sym-addr"), "acr_old_pool_free"},
								[]any{alSym("shl"), alSym("b"), 3},
							},
							alSym("cp"),
							[]any{
								alSym("+"),
								[]any{alSym("sym-addr"), "acr_old_pool_cnt"},
								[]any{alSym("shl"), alSym("b"), 3},
							},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 1},
										0,
									},
									[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("hd"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0},
										},
									},
									[]any{
										alSym("$x11"),
										[]any{alSym("!="), alSym("hd"), 0},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("fp")},
											0,
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("cp")},
											0,
											[]any{
												alSym("-"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cp")}, 0},
												1,
											},
										},
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 0},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0, 0},
										[]any{
											alSym("xadd"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_old_pool_bytes"}},
											0,
											[]any{alSym("-"), 0, alSym("sz")},
										},
										[]any{
											alSym("xadd"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_old_pool_hits"}},
											0,
											1,
										},
										[]any{alSym("ret"), alSym("hd")},
									},
								},
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 0},
							},
						},
					},
					[]any{
						alSym("xadd"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_old_pool_misses"}},
						0,
						1,
					},
				},
				[]any{alSym("ret"), []any{alSym("sys"), alSym("mmap"), 0, alSym("sz"), 3, 34, -1, 0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_old_dn_zero",
			[]any{[]any{alSym("$x7"), alSym("p"), alSym("pg")}},
			alSym("i64"),
			[]any{
				alSym("impl"),
				[]any{alSym("apple"), []any{alSym("ret"), 0}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("$x8"),
						[]any{
							alSym("st"),
							[]any{alSym("sym-addr"), "acr_old_pool_dnz"},
							alSym("v"),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("st")}, 0},
						},
						[]any{
							alSym("$x14"),
							[]any{alSym("!="), alSym("v"), 0},
							[]any{alSym("if"), []any{alSym("=="), alSym("v"), 1}, 1, 0},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0, -1},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("rc"),
								[]any{
									alSym("call"),
									"rt_acr_madvise_inward",
									alSym("p"),
									[]any{alSym("+"), alSym("p"), alSym("pg")},
								},
								alSym("ok"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), alSym("rc"), 0},
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
											0,
										},
									},
									1,
									0,
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("ok"), 0},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0, 0},
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("st")},
								0,
								[]any{alSym("if"), []any{alSym("=="), alSym("ok"), 0}, 2, 1},
							},
							[]any{alSym("ret"), alSym("ok")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_old_zero",
			[]any{[]any{alSym("$x7"), alSym("p"), alSym("sz"), alSym("zlen")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("pg"), alSym("i64"), []any{alSym("call"), "rt_acr_pagesz"}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{
							alSym("u>"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_old_pool_bytes"}},
								0,
							},
							[]any{alSym("call"), "rt_acr_old_warm_cap"},
						},
						[]any{alSym(">="), alSym("pg"), 4096},
						[]any{alSym("u<"), alSym("pg"), alSym("zlen")},
						[]any{alSym("=="), []any{alSym("and"), alSym("p"), []any{alSym("-"), alSym("pg"), 1}}, 0},
						[]any{alSym("=="), []any{alSym("and"), alSym("sz"), []any{alSym("-"), alSym("pg"), 1}}, 0},
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_acr_old_dn_zero",
								[]any{alSym("+"), alSym("p"), alSym("pg")},
								alSym("pg"),
							},
							0,
						},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("memset"),
							[]any{alSym("i64->ptr"), alSym("p")},
							[]any{alSym("trunc"), alSym("i8"), 0},
							alSym("pg"),
						},
						[]any{
							alSym("$x12"),
							[]any{
								alSym("call"),
								"rt_acr_madvise_inward",
								[]any{alSym("+"), alSym("p"), alSym("pg")},
								[]any{
									alSym("+"),
									alSym("p"),
									[]any{
										alSym("and"),
										[]any{alSym("+"), alSym("zlen"), []any{alSym("-"), alSym("pg"), 1}},
										[]any{alSym("-"), 0, alSym("pg")},
									},
								},
							},
							[]any{
								alSym("memset"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), alSym("pg")}},
								[]any{alSym("trunc"), alSym("i8"), 0},
								[]any{alSym("-"), alSym("zlen"), alSym("pg")},
							},
						},
					},
					[]any{
						alSym("memset"),
						[]any{alSym("i64->ptr"), alSym("p")},
						[]any{alSym("trunc"), alSym("i8"), 0},
						alSym("zlen"),
					},
				},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_old_free",
			[]any{[]any{alSym("$x7"), alSym("p"), alSym("sz"), alSym("used")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("p"), 0}, []any{alSym("<="), alSym("sz"), 0}},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("$x16"),
				[]any{alSym("=="), alSym("sz"), []any{alSym("call"), "rt_acr_cap_pgz"}},
				"rt_acr_cap_release",
				alSym("p"),
				alSym("sz"),
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("b"),
					[]any{alSym("call"), "rt_acr_old_bucket", alSym("sz")},
					alSym("cap"),
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("b"), 0},
						[]any{alSym("call"), "rt_acr_old_pool_cap"},
						0,
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("and"), []any{alSym(">="), alSym("b"), 0}, []any{alSym(">"), alSym("cap"), 0}},
					[]any{
						alSym("$x12"),
						[]any{alSym("call"), "rt_acr_old_pool_reserve", alSym("sz"), alSym("cap")},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("zlen0"),
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("<"), alSym("used"), 0},
										[]any{alSym("u>"), alSym("used"), alSym("sz")},
									},
									alSym("sz"),
									[]any{alSym("and"), []any{alSym("+"), alSym("used"), 7}, -8},
								},
								alSym("zlen"),
								[]any{alSym("if"), []any{alSym("u>"), alSym("zlen0"), alSym("sz")}, alSym("sz"), alSym("zlen0")},
								alSym("mslot"),
								[]any{
									alSym("call"),
									"rt_acr_mag_slot",
									[]any{alSym("+"), 127792, []any{alSym("shl"), alSym("b"), 4}},
								},
								alSym("wcap"),
								[]any{alSym("if"), []any{alSym(">"), alSym("b"), 3}, 1, []any{alSym("shr"), 8, alSym("b")}},
							},
							[]any{
								alSym("$x12"),
								alSym("mslot"),
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("cnt"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mslot")}, 8},
										},
									},
									[]any{
										alSym("$x11"),
										[]any{alSym("<"), alSym("cnt"), alSym("wcap")},
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("zlen"), 0},
											[]any{
												alSym("memset"),
												[]any{alSym("i64->ptr"), alSym("p")},
												[]any{alSym("trunc"), alSym("i8"), 0},
												alSym("zlen"),
											},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("p")},
											0,
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mslot")}, 0},
										},
										[]any{
											alSym("$x3"),
											[]any{alSym("i64->ptr"), alSym("mslot")},
											0,
											alSym("p"),
											8,
											[]any{alSym("+"), alSym("cnt"), 1},
										},
										[]any{alSym("ret")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("zlen"), 0},
								[]any{alSym("call-void"), "rt_acr_old_zero", alSym("p"), alSym("sz"), alSym("zlen")},
							},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("lk"),
									[]any{alSym("sym-addr"), "acr_old_pool_lock"},
									alSym("fp"),
									[]any{
										alSym("+"),
										[]any{alSym("sym-addr"), "acr_old_pool_free"},
										[]any{alSym("shl"), alSym("b"), 3},
									},
									alSym("cp"),
									[]any{
										alSym("+"),
										[]any{alSym("sym-addr"), "acr_old_pool_cnt"},
										[]any{alSym("shl"), alSym("b"), 3},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 1},
										0,
									},
									[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("p")},
									0,
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0},
								},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0, alSym("p")},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("cp")},
									0,
									[]any{
										alSym("+"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cp")}, 0},
										1,
									},
								},
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lk")}, 0, 0},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("u>"),
									[]any{
										alSym("load-acq"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_old_pool_bytes"}},
										0,
									},
									[]any{alSym("call"), "rt_acr_old_warm_cap"},
								},
								[]any{alSym("call-void"), "rt_acr_old_pool_trim_idle", 0, 0, 0, -1},
							},
							[]any{alSym("ret")},
						},
					},
				},
			},
			[]any{alSym("sys-void"), alSym("munmap"), alSym("p"), alSym("sz")},
			[]any{alSym("ret")},
		},
	}
}

// Zip parallel key and value lists into an alist of `(key . val)` pairs for `xa-air-rt-pal-ffi-sub`.
// local
func xaAcrRtCoreZipPairs(keys any, vals any, acc any) any {
	if ((keys == nil) || (vals == nil)) {
		return acc
	} else {
		return xaAcrRtCoreZipPairs(alTail(keys), alTail(vals), alCons(alCons(alHead(keys), alHead(vals)), acc))
	}
}

// Reverse proper list `xs` onto improper or proper tail `tail` in one tail-recursive pass.
// local
func xaAcrRtCoreRevTail(xs any, tail any) any {
	if (xs == nil) {
		return tail
	} else {
		return xaAcrRtCoreRevTail(alTail(xs), alCons(alHead(xs), tail))
	}
}

// Rewrite one expanded ACR runtime shorthand form via a quoted `(op arity . tmpl)` table; wrong arity fails closed.
// local
func xaAcrRtCoreRewrite(x any) any {
	if (!pairp(x)) {
		return x
	} else {
		hit := assoc(
			alHead(x),
			[]any{
				[]any{
					alSym("@l"),
					2,
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("_a_")},
					alSym("_b_"),
				},
				[]any{
					alSym("@la"),
					2,
					alSym("load-acq"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("_a_")},
					alSym("_b_"),
				},
				[]any{
					alSym("@s"),
					3,
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("_a_")},
					alSym("_b_"),
					alSym("_c_"),
				},
				[]any{
					alSym("@sr"),
					3,
					alSym("store-rel"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("_a_")},
					alSym("_b_"),
					alSym("_c_"),
				},
				[]any{
					alSym("@gl"),
					1,
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), alSym("_a_")}},
					0,
				},
				[]any{
					alSym("@gla"),
					1,
					alSym("load-acq"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), alSym("_a_")}},
					0,
				},
				[]any{
					alSym("@gs"),
					2,
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), alSym("_a_")}},
					0,
					alSym("_b_"),
				},
				[]any{
					alSym("@gsr"),
					2,
					alSym("store-rel"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), alSym("_a_")}},
					0,
					alSym("_b_"),
				},
				[]any{
					alSym("@spin"),
					1,
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("_a_")}, 0, 1},
						0,
					},
					[]any{alSym("call-void"), "rt_spin_lock", alSym("_a_")},
				},
				[]any{
					alSym("@unspin"),
					1,
					alSym("store-rel"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("_a_")},
					0,
					0,
				},
			},
		)
		if (hit == nil) {
			return x
		} else {
			arity := alHead(alTail(hit))
			tmpl := alTail(alTail(hit))
			args := alTail(x)
			if (!(alLen(args) == arity)) {
				panic("xa-acr-rt-core-rewrite: arity mismatch")
			} else {
				return xaAirRtPalFfiSub(
					tmpl,
					xaAcrRtCoreZipPairs([]any{alSym("_a_"), alSym("_b_"), alSym("_c_")}, args, nil),
				)
			}
		}
	}
}

// Iterative explicit-stack bottom-up tree walker for `xa-acr-rt-core-expand` (proper lists and dotted pairs).
// local
func xaAcrRtCoreExpandWalk(stk any) any {
	fr := alHead(stk)
	pending := alHead(fr)
	done := alTail(fr)
	if (!pairp(pending)) {
		built := func() any { if (pending == nil) { return xaAcrRtCoreRewrite(reverse(done)) }; return xaAcrRtCoreRevTail(done, pending) }()
		if (alTail(stk) == nil) {
			return built
		} else {
			pfr := alHead(alTail(stk))
			return xaAcrRtCoreExpandWalk(alCons(alCons(alHead(pfr), alCons(built, alTail(pfr))), alTail(alTail(stk))))
		}
	} else if pairp(alHead(pending)) {
		return xaAcrRtCoreExpandWalk(alCons(alCons(alHead(pending), nil), alCons(alCons(alTail(pending), done), alTail(stk))))
	} else {
		return xaAcrRtCoreExpandWalk(alCons(alCons(alTail(pending), alCons(alHead(pending), done)), alTail(stk)))
	}
}

// Expand compact ACR pointer/atomic/spinlock shorthands across a routine list.
func xaAcrRtCoreExpand(forms any) any {
	return xaAcrRtCoreExpandWalk([]any{alCons(forms, nil)})
}

// Return Alien-S v2 routines for env config parsing, the refcounted descriptor pool,
// 65536-bucket actor hash table, runqueue helpers, and lazy main actor setup.
func xaAcrRtCoreRoutines() any {
	return xaAcrRtCoreExpand(
		xaAirRtW1nExpandList(
			alQuasiquote(alList(alUnquoteSplice(xaAcrRtCoreEnvAndTcCleanup()), alUnquoteSplice(xaAcrRtCoreSlabAlloc()), alUnquoteSplice(xaAcrRtCoreSlabRelease()), alUnquoteSplice(xaAcrRtCoreSlabIdle()), alUnquoteSplice(xaAcrRtCoreTcPoolGet()), alUnquoteSplice(xaAcrRtCoreTcPoolState()), alUnquoteSplice(xaAcrRtCoreCapPool()), alUnquoteSplice(xaAcrRtCoreCapCopy()), alUnquoteSplice(xaAcrRtCoreOldPoolSizing()), alUnquoteSplice(xaAcrRtCoreOldPool()), alUnquoteSplice(xaAcrRtOldPoolMaint()), alUnquoteSplice(xaAcrRtOldPoolDrain()), alUnquoteSplice(xaAcrRtCoreCompactBlocks()), alUnquoteSplice(xaAcrRtCoreMsgMag()), alUnquoteSplice(xaAcrRtCoreMsgPool()), alUnquoteSplice(xaAcrRtCoreMsgPoolMaint()), alUnquoteSplice(xaAcrRtCoreSparseSnapshot()), alUnquoteSplice(xaAcrRtCoreStackImage()), alUnquoteSplice(xaAcrRtCoreStackAttach()), alUnquoteSplice(xaAcrRtCoreSpawnArgs()), alUnquoteSplice(xaAcrRtCoreDescriptors()), alUnquoteSplice(xaAcrRtCoreActorTable()), alUnquoteSplice(xaAcrRtCoreActorTableUnlink()), alUnquoteSplice(xaAcrRtCoreTimerHeap()), alUnquoteSplice(xaAcrRtCoreRunqueuePop()), alUnquoteSplice(xaAcrRtCorePeerWake()), alUnquoteSplice(xaAcrRtCoreSteal()), alUnquoteSplice(xaAcrRtCoreIoWake()), alUnquoteSplice(xaAcrRtCoreIoWakeBatch()), alUnquoteSplice(xaAcrRtCoreMainActor()))),
			nil,
			xaAirRtW1nStmpl(),
			nil,
		),
	)
}

