// [Alien pure view (go) | 32 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }
func alList(xs ...any) []any { return xs }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }

// Emit worker-local pooling and initial actor context setup.
// local
func xaAcrRtSchedInitTc() any {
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
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63392}},
							0,
						},
						0,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63392}},
						0,
						0,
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
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 184}},
					0,
					0,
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
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122992}},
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
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 123000}},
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
	}
}

// Build locked mailbox admission, inline publication, and enqueue forms.
// local
func xaAcrRtSchedDeliveryMailbox() any {
	return []any{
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
								[]any{alSym("set!"), alSym("msg"), []any{alSym("call"), "rt_acr_msg_alloc"}},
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
									[]any{alSym("set!"), alSym("msg"), []any{alSym("call"), "rt_acr_msg_alloc"}},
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
	}
}

// Build the worker-locked wake and handoff retry loop.
// local
func xaAcrRtSchedDeliveryWakeLoop() any {
	return []any{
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
									[]any{
										alSym("or"),
										[]any{alSym("=="), alSym("timed"), 0},
										[]any{
											alSym("and"),
											[]any{
												alSym("=="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
												0,
											},
											[]any{
												alSym("=="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 8},
												0,
											},
										},
									},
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
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("w"), alSym("cur_w")},
											[]any{alSym("!="), alSym("cur_act"), 0},
											[]any{alSym("!="), alSym("cur_w"), 0},
											[]any{alSym("=="), alSym("timed"), 0},
											[]any{
												alSym("<"),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 152},
												64,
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
												[]any{
													alSym(">="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur_w")}, 152},
													64,
												},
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
	}
}

// Assemble the mailbox delivery routine without introducing runtime calls.
// local
func xaAcrRtSchedDelivery() any {
	return alQuasiquote(alList(alList(alSym("routine"), "rt_acr_deliver_msg", alList(alList(alSym("act"), alSym("i64")), alList(alSym("payload"), alSym("i64")), alList(alSym("immediate"), alSym("i64"))), alSym("->"), alList(alSym("i64")), alList(alSym("attrs"), alSym("noguard")), alList(alSym("let"), alList(alList(alSym("mlk"), alSym("i64"), alList(alSym("+"), alSym("act"), 64)), alList(alSym("notify"), alSym("i64"), 0), alList(alSym("can_direct"), alSym("i64"), 0)), alList(alSym("if"), alList(alSym("!="), alList(alSym("xchg"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mlk")), 0, 1), 0), alList(alSym("call-void"), "rt_spin_lock", alSym("mlk"))), alList(alSym("if"), alList(alSym("=="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 88), 0), alList(alSym("progn"), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mlk")), 0, 0), alList(alSym("ret"), 0))), alList(alSym("if"), alList(alSym("<"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 8), 0), alList(alSym("progn"), alList(alSym("if"), alList(alSym("or"), alList(alSym("!="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_mlane_head")), 0), 0), alList(alSym("!="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_mlane_ovf")), 0), 0)), alList(alSym("if"), alList(alSym("<"), alList(alSym("call"), "rt_acr_mlane_spill_locked", alSym("act")), 0), alList(alSym("progn"), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mlk")), 0, 0), alList(alSym("ret"), -2)))), alUnquote(xaAcrRtSchedDeliveryMailbox()), alList(alSym("if"), alList(alSym("!="), alSym("notify"), 0), alList(alSym("xadd"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 152, 1)), alList(alSym("call-void"), "rt_spin_unlock", alSym("mlk")), alList(alSym("if"), alList(alSym("and"), alList(alSym("!="), alSym("notify"), 0), alList(alSym("!="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 120), 0)), alList(alSym("sys-void"), alSym("futex"), alList(alSym("+"), alSym("act"), 152), 129, 1, 0, 0, 0)), alList(alSym("ret"), 1))), alUnquote(xaAcrRtSchedDeliveryMailbox()), alList(alSym("if"), alList(alSym("!="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 16), 4), alList(alSym("progn"), alList(alSym("call-void"), "rt_spin_unlock", alSym("mlk")), alList(alSym("ret"), 1))), alList(alSym("let*"), alList(alList(alSym("widx"), alSym("i64"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 8)), alList(alSym("warr"), alSym("i64"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_workers_ptr")), 0)), alList(alSym("cur_tc"), alSym("i64"), alList(alSym("tc-load"), alSym("base"))), alList(alSym("cur_act"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("+"), alSym("cur_tc"), 122888)), 0)), alList(alSym("cur_w"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("+"), alSym("cur_tc"), 122896)), 0)), alList(alSym("w"), alSym("i64"), 0), alList(alSym("need_wake"), alSym("i64"), 0), alList(alSym("wake_peer"), alSym("i64"), 0), alList(alSym("wake_idle"), alSym("i64"), 0), alList(alSym("handoff"), alSym("i64"), 0)), alList(alSym("if"), alList(alSym("and"), alList(alSym("!="), alSym("cur_act"), 0), alList(alSym("!="), alSym("cur_w"), 0), alList(alSym("=="), alSym("widx"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("cur_w")), 72)), alList(alSym("=="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 144), 0), alList(alSym("!="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 128), -2), alList(alSym("=="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("cur_w")), 80), 0), alList(alSym("=="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alSym("cur_w")), 8), 0), alList(alSym("=="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_sim_seed")), 0), 0)), alList(alSym("progn"), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 16, 0), alList(alSym("if"), alList(alSym("!="), alSym("can_direct"), 0), alList(alSym("let"), alList(alList(alSym("btc"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 32))), alList(alSym("if"), alList(alSym("and"), alList(alSym("!="), alSym("btc"), 0), alList(alSym("!="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 24), 0), alList(alSym("=="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 248), 0), alList(alSym("=="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("+"), alSym("btc"), 122960)), 0), 0)), alList(alSym("progn"), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("+"), alSym("btc"), 122960)), 0, alList(alSym("xor"), alSym("payload"), 3)), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 200, 0), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 168, 0))))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 128, 0), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 56, 0), alList(alSym("let"), alList(alList(alSym("old_rn"), alSym("i64"), alList(alSym("xchg"), alSym("i64"), alList(alSym("i64->ptr"), alSym("cur_w")), 80, alSym("act")))), alList(alSym("if"), alList(alSym("!="), alSym("old_rn"), 0), alList(alSym("progn"), alList(alSym("call-void"), "rt_spin_lock", alSym("cur_w")), alList(alSym("call-void"), "rt_acr_runq_push_locked", alSym("cur_w"), alSym("old_rn")), alList(alSym("call-void"), "rt_spin_unlock", alSym("cur_w"))))), alList(alSym("let"), alList(alList(alSym("wake_i"), alSym("i64"), alList(alSym("if"), alList(alSym("and"), alList(alSym("=="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_idle_nappers")), 0), 0), alList(alSym("!="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_idle_sleepers")), 0), 0)), 1, 0))), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mlk")), 0, 0), alList(alSym("if"), alList(alSym("!="), alSym("wake_i"), 0), alList(alSym("call-void"), "rt_acr_signal_sleeping_peer", alSym("cur_w"))), alList(alSym("ret"), 1)))), alUnquote(xaAcrRtSchedDeliveryWakeLoop()), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alSym("mlk")), 0, 0), alList(alSym("if"), alList(alSym("!="), alSym("need_wake"), 0), alList(alSym("call-void"), "rt_acr_signal_worker", alSym("w"), alSym("need_wake"))), alList(alSym("if"), alList(alSym("or"), alList(alSym("!="), alSym("wake_peer"), 0), alList(alSym("and"), alList(alSym("=="), alSym("handoff"), 0), alList(alSym("=="), alSym("need_wake"), 0))), alList(alSym("call-void"), "rt_acr_wake_sleeping_peer", alSym("w"))), alList(alSym("if"), alList(alSym("!="), alSym("wake_idle"), 0), alList(alSym("call-void"), "rt_acr_signal_sleeping_peer", alSym("w"))), alList(alSym("ret"), 1))))))
}

// Emit receiver handoff and local monitor delivery routines.
// local
func xaAcrRtSchedHandoff() any {
	return []any{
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
									[]any{[]any{alSym("enc"), alSym("i64"), []any{alSym("call"), "rt_acr_msg_alloc"}}},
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
												[]any{alSym("call-void"), "rt_acr_msg_free", alSym("enc")},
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
	}
}

// Emit off-stack actor cleanup and descriptor retirement.
// local
func xaAcrRtSchedReap() any {
	return []any{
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
								[]any{alSym("call-void"), "rt_acr_msg_free", alSym("cur")},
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
					alSym("impl"),
					[]any{alSym("acr-no-node"), []any{alSym("progn")}},
					[]any{
						alSym("portable"),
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
	}
}

// Emit the allocation failure path for an actor without a slab slot.
// local
func xaAcrRtSchedSlotOom() any {
	return []any{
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
							[]any{
								alSym("ob"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 56},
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
									alSym("os_split"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 184}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("os_split"), 0},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 184}},
									0,
									0,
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
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 40, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 48, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 56, 0},
					},
				},
				[]any{alSym("call-void"), "rt_acr_reap_actor", alSym("w"), alSym("act"), 1},
			},
		},
	}
}

// Build timer polling and worker-local actor selection.
// local
func xaAcrRtSchedWorkerSelect() any {
	return []any{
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
			[]any{alSym("streak"), alSym("i64"), 0},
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
				alSym("progn"),
				[]any{
					alSym("set!"),
					alSym("streak"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 120},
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
			alSym("impl"),
			[]any{alSym("acr-no-reactor"), []any{alSym("progn")}},
			[]any{
				alSym("portable"),
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("act"), 0},
						[]any{alSym("=="), alSym("sim"), 0},
						[]any{
							alSym("or"),
							[]any{alSym("=="), []any{alSym("and"), alSym("tk"), 7}, 0},
							[]any{alSym(">="), alSym("streak"), 8},
						},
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
		},
	}
}

// Build the idle recheck and sleep path.
// local
func xaAcrRtSchedWorkerIdle() any {
	return []any{
		alSym("if"),
		[]any{alSym("=="), alSym("act"), 0},
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("wseq_s"),
					alSym("i64"),
					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 32},
				},
				[]any{alSym("smode"), alSym("i64"), 1},
			},
			[]any{
				alSym("impl"),
				[]any{alSym("acr-no-reactor"), []any{alSym("progn")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("sim"), 0},
							[]any{alSym("!="), []any{alSym("call"), "rt_acr_reactor_shard_has_waiters", alSym("w")}, 0},
						},
						[]any{alSym("set!"), alSym("smode"), 2},
					},
				},
			},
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
					alSym("impl"),
					[]any{alSym("acr-no-reactor"), []any{alSym("progn")}},
					[]any{
						alSym("portable"),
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
						alSym("impl"),
						[]any{alSym("acr-no-reactor"), []any{alSym("progn")}},
						[]any{
							alSym("portable"),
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
								alSym("impl"),
								[]any{alSym("acr-no-reactor"), []any{alSym("progn")}},
								[]any{
									alSym("portable"),
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("pdl"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pdl_i")}, 0},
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
									},
								},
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
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("short"), 0},
											[]any{alSym("=="), alSym("watch"), 0},
										},
										[]any{
											alSym("call-void"),
											"rt_acr_cap_reclaim_idle",
											alSym("w"),
											alSym("wseq_s"),
											alSym("min_dl"),
										},
									},
									[]any{
										alSym("call-void"),
										"rt_acr_slab_reclaim_idle",
										alSym("w"),
										alSym("wseq_s"),
										alSym("min_dl"),
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("td"), alSym("i64"), []any{alSym("call"), "rt_acr_msg_trim_due"}}},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym(">"), alSym("td"), 0},
												[]any{
													alSym("or"),
													[]any{alSym("=="), alSym("min_dl"), 0},
													[]any{alSym("<"), alSym("td"), alSym("min_dl")},
												},
											},
											[]any{alSym("set!"), alSym("min_dl"), alSym("td")},
										},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("tdo"), alSym("i64"), []any{alSym("call"), "rt_acr_old_trim_due"}}},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym(">"), alSym("tdo"), 0},
												[]any{
													alSym("or"),
													[]any{alSym("=="), alSym("min_dl"), 0},
													[]any{alSym("<"), alSym("tdo"), alSym("min_dl")},
												},
											},
											[]any{alSym("set!"), alSym("min_dl"), alSym("tdo")},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("ran"), 0},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("smode"), 2},
								[]any{
									alSym("impl"),
									[]any{alSym("acr-no-reactor"), []any{alSym("progn")}},
									[]any{
										alSym("portable"),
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
	}
}

// Build the context switch and post-switch yield handling.
// local
func xaAcrRtSchedWorkerDispatch() any {
	return []any{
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
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("wake_p"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
							[]any{alSym("call-void"), "rt_acr_wake_sleeping_peer", alSym("w")},
						},
						[]any{alSym("set!"), alSym("w_locked"), 1},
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
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ready"),
										alSym("i64"),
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
											1,
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym(">"), alSym("park_dl"), -2},
										[]any{alSym("<="), alSym("park_dl"), 0},
										[]any{alSym("=="), alSym("ready"), 0},
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 144},
											0,
										},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, 0},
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
									},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("ready"), 0},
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
									},
								},
							},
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
								[]any{[]any{alSym("wake_p"), alSym("i64"), 0}},
								[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 144},
										0,
									},
									[]any{alSym("call-void"), "rt_acr_timer_remove_locked", alSym("w"), alSym("act")},
								},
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
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("wake_p"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
										[]any{alSym("call-void"), "rt_acr_wake_sleeping_peer", alSym("w")},
									},
									[]any{alSym("set!"), alSym("w_locked"), 1},
								},
							},
							[]any{alSym("sys-void"), alSym("exit_group"), 125},
						},
					},
				},
			},
		},
	}
}

// Build the adaptive post-run spin of an idle worker (W=1 too: native main is its own thread).
// local
func xaAcrRtSchedWorkerSpin() any {
	return []any{
		alSym("if"),
		[]any{
			alSym("and"),
			[]any{alSym("=="), alSym("act"), 0},
			[]any{alSym("!="), alSym("ran"), 0},
			[]any{alSym("=="), alSym("sim"), 0},
		},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("spin_ok"), alSym("i64"), 1}},
			[]any{
				alSym("impl"),
				[]any{alSym("acr-no-reactor"), []any{alSym("progn")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("call"), "rt_acr_reactor_shard_has_waiters", alSym("w")}, 0},
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pdl_i")}, 0},
								0,
							},
						},
						[]any{alSym("set!"), alSym("spin_ok"), 0},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), alSym("spin_ok"), 0},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("sp"), alSym("i64"), 0},
						[]any{alSym("spa"), alSym("i64"), []any{alSym("sym-addr"), "acr_idle_spinner"}},
					},
					[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("spa")}, 0, alSym("w")},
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
								[]any{
									alSym("!="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("spa")}, 0},
									alSym("w"),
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
						alSym("let-mv"),
						[]any{[]any{alSym("_sp_old"), alSym("i64")}, []any{alSym("_sp_ok"), alSym("b1")}},
						[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("spa")}, 0, alSym("w"), 0},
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
			},
		},
	}
}

// Assemble the worker loop with the original lexical scopes.
// local
func xaAcrRtSchedWorkerLoop() any {
	return alQuasiquote(alList(alList(alSym("routine"), "rt_acr_worker_entry", alList(alList(alSym("w"), alSym("i64"))), alSym("->"), nil, alList(alSym("attrs"), alSym("noguard")), alList(alSym("let"), alList(alList(alSym("tc"), alSym("i64"), alList(alSym("tc-load"), alSym("base"))), alList(alSym("ts_i"), alSym("i64"), alList(alSym("ptr->i64"), alList(alSym("alloca"), 16))), alList(alSym("oa_i"), alSym("i64"), 0), alList(alSym("pdl_i"), alSym("i64"), 0), alList(alSym("probing"), alSym("i64"), 0), alList(alSym("ran"), alSym("i64"), 0), alList(alSym("w_locked"), alSym("i64"), 0)), alList(alSym("impl"), alList(alSym("acr-no-reactor"), alList(alSym("progn"))), alList(alSym("portable"), alList(alSym("set!"), alSym("oa_i"), alList(alSym("ptr->i64"), alList(alSym("alloca"), 8))), alList(alSym("set!"), alSym("pdl_i"), alList(alSym("ptr->i64"), alList(alSym("alloca"), 8))))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("w")), 48, alSym("tc")), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("+"), alSym("tc"), 122888)), 0, 0), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("+"), alSym("tc"), 122896)), 0, alSym("w")), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alSym("w")), 64, 1), alList(alSym("sys-void"), alSym("futex"), alList(alSym("+"), alSym("w"), 64), 129, 2147483647, 0, 0, 0), alList(alSym("while"), alList(alSym("=="), 1, 1), alList(alSym("let"), alList(alList(alSym("act"), alSym("i64"), 0), alList(alSym("min_dl"), alSym("i64"), 0), alList(alSym("pushed_timer"), alSym("i64"), 0), alList(alSym("wake_peer_t"), alSym("i64"), 0), alList(alSym("sim"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("w")), 184))), alList(alSym("if"), alList(alSym("=="), alSym("w_locked"), 0), alList(alSym("call-void"), "rt_spin_lock", alSym("w")), alList(alSym("set!"), alSym("w_locked"), 0)), alUnquote(xaAcrRtSchedWorkerSelect()), alUnquote(xaAcrRtSchedWorkerPoll()), alList(alSym("if"), alList(alSym("=="), alSym("act"), 0), alList(alSym("set!"), alSym("act"), alList(alSym("call"), "rt_acr_try_steal", alSym("w")))), alUnquote(xaAcrRtSchedWorkerSpin()), alUnquote(xaAcrRtSchedWorkerIdle()), alList(alSym("set!"), alSym("ran"), 1), alList(alSym("if"), alList(alSym("!="), alSym("probing"), 0), alList(alSym("progn"), alList(alSym("set!"), alSym("probing"), 0), alList(alSym("if"), alList(alSym("and"), alList(alSym("=="), alList(alSym("xadd"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_idle_nappers")), 0, -1), 1), alList(alSym("!="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_idle_sleepers")), 0), 0), alList(alSym("!="), alList(alSym("call"), "rt_acr_peer_runnext_locked", alSym("w")), 0)), alList(alSym("call-void"), "rt_acr_signal_sleeping_peer", alSym("w"))))), alList(alSym("if"), alList(alSym("and"), alList(alSym("=="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 32), 0), alList(alSym("=="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 40), 0), alList(alSym("!="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 24), 0), alList(alSym("!="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 248), 0)), alList(alSym("if"), alList(alSym("=="), alList(alSym("call"), "rt_acr_stk_attach", alSym("act")), 0), alList(alSym("progn"), alList(alSym("call-void"), "rt_acr_reap_actor", alSym("w"), alSym("act"), 1), alList(alSym("continue"))))), alList(alSym("if"), alList(alSym("=="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 32), 0), alList(alSym("let*"), alList(alList(alSym("started"), alSym("i64"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 24)), alList(alSym("ntc"), alSym("i64"), alList(alSym("if"), alList(alSym("=="), alSym("started"), 0), alList(alSym("call"), "rt_acr_tc_fresh"), alList(alSym("if"), alList(alSym("=="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_sim_tc_oom")), 0), 0), alList(alSym("call"), "rt_acr_tc_alloc"), 0)))), alList(alSym("if"), alList(alSym("=="), alSym("ntc"), 0), alList(alSym("progn"), alList(alSym("set!"), alSym("ntc"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("w")), 48)), 124104)), alList(alSym("call-void"), "rt_acr_clear_tc", alSym("ntc")), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("ntc")), 0, alSym("ntc")), alList(alSym("store"), alSym("val"), alList(alSym("i64->ptr"), alSym("ntc")), 65480, alList(nil)), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 192, 2))), alList(alSym("if"), alList(alSym("!="), alSym("started"), 0), alList(alSym("progn"), alList(alSym("call-void"), "rt_acr_tc_snapshot", alSym("ntc"), alList(alSym("+"), alList(alSym("+"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 40), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 48)), 2560), 1), alList(alSym("let"), alList(alList(alSym("pol"), alSym("i64"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_nursery_max")), 0))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("+"), alSym("ntc"), 122992)), 0, alList(alSym("if"), alList(alSym("<"), alSym("pol"), 0), alList(alSym("-"), 0, alSym("pol")), alSym("pol")))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("+"), alSym("ntc"), 123000)), 0, 0))), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 32, alSym("ntc")))), alList(alSym("if"), alList(alSym("and"), alList(alSym("=="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 24), 0), alList(alSym("=="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 40), 0)), alList(alSym("let-mv"), alList(alList(alSym("fstk"), alSym("i64")), alList(alSym("_ftc"), alSym("i64")), alList(alSym("_fns"), alSym("i64")), alList(alSym("_frb"), alSym("i64"))), alList(alSym("call"), "rt_acr_alloc_actor_region"), alList(alSym("if"), alList(alSym("=="), alSym("fstk"), 0), alList(alSym("progn"), alList(alSym("call-void"), "rt_acr_slot_oom", alSym("w"), alSym("act")), alList(alSym("continue")))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 40, alSym("fstk")))), alList(alSym("if"), alList(alSym("=="), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 24), 0), alList(alSym("let*"), alList(alList(alSym("lns"), alSym("i64"), alList(alSym("+"), alList(alSym("+"), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 40), alList(alSym("load"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 48)), 3456)), alList(alSym("srsp"), alSym("i64"), alList(alSym("call"), "rt_acr_init_tc", alSym("act"), alSym("w"), alSym("lns"), alList(alSym("+"), alSym("lns"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_nursery_bytes")), 0))))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("act")), 24, alSym("srsp")))), alUnquote(xaAcrRtSchedWorkerDispatch())))))))
}

// Emit simulator release and scheduler I/O parking/wake paths.
// local
func xaAcrRtSchedIoAndSim() any {
	return []any{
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
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 216},
							0,
						},
						0,
						[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 216, 0},
					},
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
								alSym("streak"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 120},
							},
							[]any{alSym("handed"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 184},
									0,
								},
								[]any{alSym("<"), alSym("streak"), 15},
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 144},
									0,
								},
								[]any{
									alSym("!="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
									0,
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_spin_lock", alSym("w")},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 216},
										0,
									},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
										[]any{alSym("continue")},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("next"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("next"), 0},
											[]any{alSym("!="), alSym("next"), alSym("act")},
											[]any{
												alSym("!="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("next")}, 24},
												0,
											},
											[]any{
												alSym("!="),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("next")}, 32},
												0,
											},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("nxt"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("next")}, 56},
												},
												[]any{
													alSym("ntc"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("next")}, 32},
												},
											},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("next")}, 56, 0},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 8, alSym("nxt")},
											[]any{alSym("call-void"), "rt_acr_runq_dec_locked", alSym("w"), 1},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("nxt"), 0},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 16, 0},
											},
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
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 122896}},
												0,
												alSym("w"),
											},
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
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ntc"), 122880}},
												0,
												[]any{
													alSym("if"),
													[]any{
														alSym("=="),
														[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("next")}, 192},
														2,
													},
													0,
													[]any{
														alSym("load-acq"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_slice_budget"}},
														0,
													},
												},
											},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 88, alSym("next")},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("w")},
												96,
												[]any{alSym("-"), alSym("w"), 64},
											},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("w")},
												120,
												[]any{alSym("+"), alSym("streak"), 1},
											},
											[]any{alSym("set!"), alSym("handed"), 1},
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
										},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("w")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("handed"), 0},
							[]any{
								alSym("let"),
								[]any{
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
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128},
								0,
							},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 128, 0},
								[]any{alSym("break")},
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
	}
}

// Emit cross-thread I/O wake helper.
// local
func xaAcrRtSchedIoWake() any {
	return []any{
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
	}
}

// Emit hardware and kernel probes used during initialization.
// local
func xaAcrRtSchedPlatformProbes() any {
	return []any{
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
				[]any{alSym("android"), []any{alSym("tailcall"), "rt_acr_auxv_pagesz"}},
				[]any{
					alSym("portable"),
					[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, []any{alSym("ret"), 4096}},
					[]any{alSym("tailcall"), "rt_acr_auxv_pagesz"},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_auxv_pagesz",
			nil,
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
								[]any{alSym("ent"), alSym("ptr"), []any{alSym("alloca"), 16}},
								[]any{alSym("got"), alSym("i64"), 0},
								[]any{alSym("pg"), alSym("i64"), 65536},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("got"), 16},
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
												[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("ent")}, alSym("got")},
												[]any{alSym("-"), 16, alSym("got")},
											},
										},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("nr"), -4}, []any{alSym("continue")}},
									[]any{alSym("if"), []any{alSym("<="), alSym("nr"), 0}, []any{alSym("break")}},
									[]any{alSym("set!"), alSym("got"), []any{alSym("+"), alSym("got"), alSym("nr")}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("got"), 16},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("at"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ent"), 0}}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("at"), 6},
												[]any{alSym("set!"), alSym("pg"), []any{alSym("load"), alSym("i64"), alSym("ent"), 8}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("and"), []any{alSym("!="), alSym("at"), 0}, []any{alSym("!="), alSym("at"), 6}},
												[]any{alSym("set!"), alSym("got"), 0},
											},
										},
									},
								},
							},
							[]any{alSym("sys-void"), alSym("close"), alSym("afd")},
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
	}
}

// Build allocation and platform-specific worker launch, including lib teardown tracking.
// local
func xaAcrRtSchedStartupWorkers() any {
	return []any{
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
	}
}

// Assemble scheduler initialization, including joinable library workers.
// local
func xaAcrRtSchedStartup() any {
	return alQuasiquote(alList(alList(alSym("routine"), "rt_acr_ensure_sched", nil, alSym("->"), nil, alList(alSym("if"), alList(alSym("!="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_inited")), 0), 0), alList(alSym("ret"))), alList(alSym("call-void"), "rt_w2p_enter_multicore"), alList(alSym("call"), "rt_b_string_to_symbol", alList(alSym("data"), "acr_d_sym_ok")), alList(alSym("call"), "rt_b_string_to_symbol", alList(alSym("data"), "acr_d_sym_err")), alList(alSym("call"), "rt_b_string_to_symbol", alList(alSym("data"), "acr_d_sym_down")), alList(alSym("call"), "rt_b_string_to_symbol", alList(alSym("data"), "acr_d_sym_normal")), alList(alSym("call"), "rt_b_string_to_symbol", alList(alSym("data"), "acr_d_sym_error")), alList(alSym("call"), "rt_b_string_to_symbol", alList(alSym("data"), "acr_d_sym_noproc")), alList(alSym("call"), "rt_b_string_to_symbol", alList(alSym("data"), "acr_d_sym_exit")), alList(alSym("call"), "rt_b_string_to_symbol", alList(alSym("data"), "acr_d_sym_kill")), alList(alSym("call"), "rt_acr_tbl_ensure"), alList(alSym("call"), "rt_acr_ensure_main"), alList(alSym("let"), alList(alList(alSym("slk"), alSym("i64"), alList(alSym("sym-addr"), "acr_sched_lock"))), alList(alSym("call-void"), "rt_spin_lock", alSym("slk")), alList(alSym("if"), alList(alSym("!="), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_inited")), 0), 0), alList(alSym("progn"), alList(alSym("call-void"), "rt_spin_unlock", alSym("slk")), alList(alSym("ret")))), alList(alSym("let"), alList(alList(alSym("tfd"), alSym("i64"), alList(alSym("sys"), alSym("fcntl"), 0, 1030, 512))), alList(alSym("if"), alList(alSym(">="), alSym("tfd"), 0), alList(alSym("sys-void"), alSym("close"), alSym("tfd")))), alList(alSym("let*"), alList(alList(alSym("ncpu"), alSym("i64"), alList(alSym("call"), "rt_w2p_count_online_cpus")), alList(alSym("def_w"), alSym("i64"), alList(alSym("if"), alList(alSym("<="), alSym("ncpu"), 0), 1, alList(alSym("if"), alList(alSym(">"), alSym("ncpu"), 4), 4, alSym("ncpu")))), alList(alSym("sim_seed"), alSym("i64"), alList(alSym("call"), "rt_acr_parse_sim_seed")), alList(alSym("nw_env"), alSym("i64"), alList(alSym("call"), "rt_acr_parse_env_u64", alList(alSym("val->i64"), alList(alSym("data"), "acr_d_env_workers")), 18, alSym("def_w"), 1, 64)), alList(alSym("nw"), alSym("i64"), alList(alSym("if"), alList(alSym("!="), alSym("sim_seed"), 0), 1, alSym("nw_env"))), alList(alSym("nur_budget"), alSym("i64"), alList(alSym("if"), alList(alSym("<"), alSym("nw"), 8), 33554432, alList(alSym("*"), alSym("nw"), 4194304))), alList(alSym("budget"), alSym("i64"), alList(alSym("call"), "rt_acr_parse_env_u64", alList(alSym("val->i64"), alList(alSym("data"), "acr_d_env_budget")), 17, 2000, 1, 100000000)), alList(alSym("stk_kb"), alSym("i64"), alList(alSym("call"), "rt_acr_parse_env_u64", alList(alSym("val->i64"), alList(alSym("data"), "acr_d_env_stack_kb")), 19, 256, 64, 2048)), alList(alSym("mframe"), alSym("i64"), alList(alSym("load-acq"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_max_frame")), 0)), alList(alSym("guard_bytes"), alSym("i64"), alList(alSym("if"), alList(alSym("=="), alList(alSym("arch-id")), 1), alList(alSym("+"), 278528, alList(alSym("and"), alList(alSym("+"), alSym("mframe"), 16383), -16384)), alList(alSym("+"), 266240, alList(alSym("and"), alList(alSym("+"), alSym("mframe"), 4095), -4096)))), alList(alSym("stk_bytes"), alSym("i64"), alList(alSym("+"), alList(alSym("if"), alList(alSym("=="), alList(alSym("arch-id")), 1), alList(alSym("and"), alList(alSym("+"), alList(alSym("*"), alSym("stk_kb"), 1024), 16383), -16384), alList(alSym("and"), alList(alSym("+"), alList(alSym("*"), alSym("stk_kb"), 1024), 4095), -4096)), alSym("guard_bytes"))), alList(alSym("max_live"), alSym("i64"), alList(alSym("call"), "rt_acr_parse_env_u64", alList(alSym("val->i64"), alList(alSym("data"), "acr_d_env_max_live")), 19, 100000, 1, 1000000)), alList(alSym("max_mbox"), alSym("i64"), alList(alSym("call"), "rt_acr_parse_env_u64", alList(alSym("val->i64"), alList(alSym("data"), "acr_d_env_max_mbox")), 19, 1000000, 1, 100000000)), alList(alSym("pool_cap"), alSym("i64"), alList(alSym("call"), "rt_acr_parse_env_u64", alList(alSym("val->i64"), alList(alSym("data"), "acr_d_env_pool_cap")), 19, 256, 0, 256)), alList(alSym("steal_env"), alSym("i64"), alList(alSym("call"), "rt_acr_parse_env_u64", alList(alSym("val->i64"), alList(alSym("data"), "acr_d_env_work_steal")), 21, 1, 0, 1)), alList(alSym("steal_en"), alSym("i64"), alList(alSym("if"), alList(alSym("!="), alSym("sim_seed"), 0), 0, alSym("steal_env"))), alList(alSym("guard_pg"), alSym("i64"), alList(alSym("call"), "rt_acr_parse_env_u64", alList(alSym("val->i64"), alList(alSym("data"), "acr_d_env_guard_pages")), 22, 0, 0, 1)), alList(alSym("slab_en"), alSym("i64"), alList(alSym("if"), alList(alSym("!="), alSym("guard_pg"), 0), 0, alList(alSym("call"), "rt_acr_parse_env_u64", alList(alSym("val->i64"), alList(alSym("data"), "acr_d_env_slab")), 15, 1, 0, 1))), alList(alSym("nur_kb"), alSym("i64"), alList(alSym("call"), "rt_acr_parse_env_u64", alList(alSym("val->i64"), alList(alSym("data"), "acr_d_env_nursery_kb")), 21, 16, 16, 256)), alList(alSym("nur_bytes"), alSym("i64"), alList(alSym("if"), alList(alSym("=="), alList(alSym("arch-id")), 1), alList(alSym("and"), alList(alSym("+"), alList(alSym("*"), alSym("nur_kb"), 1024), 16383), -16384), alList(alSym("and"), alList(alSym("+"), alList(alSym("*"), alSym("nur_kb"), 1024), 4095), -4096))), alList(alSym("tc_cache"), alSym("i64"), alList(alSym("call"), "rt_acr_parse_env_u64", alList(alSym("val->i64"), alList(alSym("data"), "acr_d_env_tc_cache")), 19, 1024, 0, 1000000)), alList(alSym("msg_cap_def"), alSym("i64"), alList(alSym("if"), alList(alSym("=="), alList(alSym("arch-id")), 1), 1024, 4096)), alList(alSym("msg_cap"), alSym("i64"), alList(alSym("call"), "rt_acr_parse_env_u64", alList(alSym("val->i64"), alList(alSym("data"), "acr_d_env_msg_pool_cap")), 23, alSym("msg_cap_def"), 0, 65536)), alList(alSym("old_cap"), alSym("i64"), alList(alSym("call"), "rt_acr_parse_env_u64", alList(alSym("val->i64"), alList(alSym("data"), "acr_d_env_old_pool_cap")), 23, 67108864, 0, 1073741824)), alList(alSym("fsgs_env"), alSym("i64"), alList(alSym("call"), "rt_acr_parse_env_u64", alList(alSym("val->i64"), alList(alSym("data"), "acr_d_env_fsgsbase")), 19, 1, 0, 1)), alList(alSym("use_fsgs"), alSym("i64"), alList(alSym("if"), alList(alSym("!="), alSym("fsgs_env"), 0), alList(alSym("call"), "rt_acr_probe_fsgsbase"), 0))), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_use_fsgsbase")), 0, alSym("use_fsgs")), alList(alSym("call"), "rt_acr_pagesz"), alList(alSym("call-void"), "rt_acr_vdso_init"), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_sim_seed")), 0, alSym("sim_seed")), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_sim_rng")), 0, alSym("sim_seed")), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_sim_started")), 0, 0), alList(alSym("if"), alList(alSym("!="), alSym("sim_seed"), 0), alList(alSym("let"), alList(alList(alSym("fail_reattach"), alSym("i64"), alList(alSym("call"), "rt_acr_parse_env_u64", alList(alSym("val->i64"), alList(alSym("data"), "acr_d_env_sim_tc_oom")), 21, 0, 0, 1))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_sim_tc_oom")), 0, alSym("fail_reattach")))), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_slab_enabled")), 0, alSym("slab_en")), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_nursery_bytes")), 0, alSym("nur_bytes")), alList(alSym("let*"), alList(alList(alSym("raw_nur"), alSym("i64"), alList(alSym("call"), "rt_acr_parse_env_u64", alList(alSym("val->i64"), alList(alSym("data"), "acr_d_env_nursery_max")), 22, -1, 0, 262144)), alList(alSym("max_nur"), alSym("i64"), alList(alSym("if"), alList(alSym("<"), alSym("raw_nur"), 0), 262144, alSym("raw_nur"))), alList(alSym("main_nur"), alSym("i64"), alList(alSym("tc-load"), alSym("nursery-size"))), alList(alSym("cap"), alSym("i64"), alList(alSym("if"), alList(alSym("and"), alList(alSym(">"), alSym("main_nur"), 0), alList(alSym("<"), alSym("main_nur"), alSym("max_nur"))), alSym("main_nur"), alSym("max_nur"))), alList(alSym("aligned"), alSym("i64"), alList(alSym("and"), alSym("cap"), -16384))), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_nursery_max")), 0, alList(alSym("if"), alList(alSym("=="), alSym("slab_en"), 0), 0, alList(alSym("if"), alList(alSym("<"), alSym("raw_nur"), 0), alList(alSym("-"), 0, alSym("aligned")), alSym("aligned"))))), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_tc_cache")), 0, alSym("tc_cache")), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_msg_cap")), 0, alList(alSym("+"), alSym("msg_cap"), 1)), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_old_pool_cap")), 0, alList(alSym("+"), alSym("old_cap"), 1)), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_pool_cap")), 0, alSym("pool_cap")), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_steal_enabled")), 0, alSym("steal_en")), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_nworkers")), 0, alSym("nw")), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_nur_budget")), 0, alSym("nur_budget")), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_slice_budget")), 0, alSym("budget")), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_stack_bytes")), 0, alSym("stk_bytes")), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_guard_bytes")), 0, alSym("guard_bytes")), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_max_live")), 0, alSym("max_live")), alList(alSym("store-rel"), alSym("i64"), alList(alSym("i64->ptr"), alList(alSym("sym-addr"), "acr_max_mbox")), 0, alSym("max_mbox")), alUnquote(xaAcrRtSchedStartupWorkers()))))))
}

// Emit heap reclamation and actor exception handling.
// local
func xaAcrRtSchedActorCatch() any {
	return []any{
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
						alSym("let"),
						[]any{
							[]any{
								alSym("os_split"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 184}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("os_split"), 0},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 184}},
								0,
								0,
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
									-1,
								},
							},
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
	}
}

// Emit green-actor entry and apply-list dispatch.
// local
func xaAcrRtSchedActorStart() any {
	return []any{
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
					[]any{alSym("ab"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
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
										alSym("let"),
										[]any{
											[]any{alSym("v1"), alSym("val"), []any{nil}},
											[]any{alSym("n"), alSym("i64"), []any{alSym("if"), []any{alSym("=="), alSym("argc"), 1}, 1, 2}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("n"), 2},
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
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fn")}, 7}, 4},
												[]any{
													alSym("=="),
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("fn")}, 4}},
														16,
													},
													alSym("n"),
												},
											},
											[]any{
												alSym("progn"),
												[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("ab")}, 0, alSym("v0")},
												[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("ab")}, 8, alSym("v1")},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("_r"),
															alSym("val"),
															[]any{alSym("call-rt"), "rt_call_clo", alSym("fn"), alSym("n"), alSym("ab")},
														},
													},
													[]any{alSym("ret"), []any{nil}},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("n"), 1},
											[]any{alSym("set!"), alSym("args"), []any{alSym("call"), "rt_b_cons", alSym("v0"), []any{nil}}},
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
	}
}

// Emit actor termination and deferred preemption.
// local
func xaAcrRtSchedActorExit() any {
	return []any{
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
							[]any{alSym("call-void"), "rt_acr_msg_free", alSym("pbatch")},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 63392}},
								0,
							},
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 63392}},
							0,
							0,
						},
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
							[]any{alSym("ob"), alSym("i64"), []any{alSym("tc-load"), alSym("old-bump")}},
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
										[]any{
											alSym("progn"),
											[]any{alSym("sys-void"), alSym("munmap"), alSym("ns"), alSym("nsz")},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("slab1"), 0},
												[]any{
													alSym("xadd"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_nur_grown"}},
													0,
													[]any{alSym("-"), 0, alSym("nsz")},
												},
											},
										},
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
							alSym("let"),
							[]any{
								[]any{
									alSym("os_split"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 184}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("os_split"), 0},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc1"), 184}},
									0,
									0,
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

// Emit Linux ELF64 vDSO auxv reader and symbol resolver.
// local
func xaAcrRtSchedVdsoElf() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_auxv_ehdr",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("apple"), []any{alSym("ret"), 0}},
				[]any{alSym("android"), []any{alSym("ret"), 0}},
				[]any{
					alSym("portable"),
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
								[]any{alSym("ent"), alSym("ptr"), []any{alSym("alloca"), 16}},
								[]any{alSym("got"), alSym("i64"), 0},
								[]any{alSym("ehdr"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("got"), 16},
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
												[]any{alSym("+"), []any{alSym("ptr->i64"), alSym("ent")}, alSym("got")},
												[]any{alSym("-"), 16, alSym("got")},
											},
										},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("nr"), -4}, []any{alSym("continue")}},
									[]any{alSym("if"), []any{alSym("<="), alSym("nr"), 0}, []any{alSym("break")}},
									[]any{alSym("set!"), alSym("got"), []any{alSym("+"), alSym("got"), alSym("nr")}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("got"), 16},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("at"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ent"), 0}}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("at"), 33},
												[]any{alSym("set!"), alSym("ehdr"), []any{alSym("load"), alSym("i64"), alSym("ent"), 8}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("and"), []any{alSym("!="), alSym("at"), 0}, []any{alSym("!="), alSym("at"), 33}},
												[]any{alSym("set!"), alSym("got"), 0},
											},
										},
									},
								},
							},
							[]any{alSym("sys-void"), alSym("close"), alSym("afd")},
							[]any{alSym("ret"), alSym("ehdr")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_vdso_cstr_eq",
			[]any{[]any{alSym("a"), alSym("i64")}, []any{alSym("b"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("i"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), 64},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ca"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("a")}, alSym("i")},
								},
							},
							[]any{
								alSym("cb"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("b")}, alSym("i")},
								},
							},
						},
						[]any{alSym("if"), []any{alSym("!="), alSym("ca"), alSym("cb")}, []any{alSym("ret"), 0}},
						[]any{alSym("if"), []any{alSym("=="), alSym("ca"), 0}, []any{alSym("ret"), 1}},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_vdso_gnu_nsyms",
			[]any{[]any{alSym("gh"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("gp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("gh")}},
					[]any{
						alSym("nb"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("gp"), 0}},
							4294967295,
						},
					},
					[]any{
						alSym("symoff"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("gp"), 4}},
							4294967295,
						},
					},
					[]any{
						alSym("bsz"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("gp"), 8}},
							4294967295,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("nb"), 0},
						[]any{alSym(">"), alSym("nb"), 4096},
						[]any{alSym(">"), alSym("bsz"), 4096},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("buckets"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("+"), alSym("gh"), 16}, []any{alSym("shl"), alSym("bsz"), 3}},
						},
						[]any{alSym("max_s"), alSym("i64"), 0},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("nb")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("b"),
									alSym("i64"),
									[]any{
										alSym("and"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), alSym("buckets")},
												[]any{alSym("shl"), alSym("i"), 2},
											},
										},
										4294967295,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("b"), alSym("max_s")},
								[]any{alSym("set!"), alSym("max_s"), alSym("b")},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("max_s"), alSym("symoff")},
						[]any{alSym("ret"), alSym("symoff")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("chains"),
								alSym("i64"),
								[]any{alSym("+"), alSym("buckets"), []any{alSym("shl"), alSym("nb"), 2}},
							},
							[]any{alSym("cur"), alSym("i64"), alSym("max_s")},
							[]any{alSym("guard"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("guard"), 1024},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("cv"),
										alSym("i64"),
										[]any{
											alSym("and"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), alSym("chains")},
													[]any{alSym("shl"), []any{alSym("-"), alSym("cur"), alSym("symoff")}, 2},
												},
											},
											4294967295,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("cv"), 1}, 0},
									[]any{alSym("ret"), []any{alSym("+"), alSym("cur"), 1}},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("+"), alSym("cur"), 1}},
								[]any{alSym("set!"), alSym("guard"), []any{alSym("+"), alSym("guard"), 1}},
							},
						},
						[]any{alSym("ret"), 0},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_vdso_lookup",
			[]any{[]any{alSym("base"), alSym("i64")}, []any{alSym("target"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("base"), 0}, []any{alSym("ret"), 0}},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("base")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("bp"), 0}},
							4294967295,
						},
						1179403647,
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{
							alSym("!="),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("bp"), 4}},
							2,
						},
						[]any{
							alSym("!="),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("bp"), 5}},
							1,
						},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("phoff"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 32}},
						[]any{
							alSym("phent"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("bp"), 54}},
								65535,
							},
						},
						[]any{
							alSym("phnum"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("bp"), 56}},
								65535,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("phoff"), 0},
							[]any{alSym("<"), alSym("phent"), 56},
							[]any{alSym("=="), alSym("phnum"), 0},
							[]any{alSym(">"), alSym("phnum"), 64},
						},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("load_bias"), alSym("i64"), 0},
							[]any{alSym("has_load"), alSym("i64"), 0},
							[]any{alSym("dyn_va"), alSym("i64"), 0},
							[]any{alSym("has_dyn"), alSym("i64"), 0},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("phnum")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("ph"),
										alSym("ptr"),
										[]any{
											alSym("i64->ptr"),
											[]any{
												alSym("+"),
												[]any{alSym("+"), alSym("base"), alSym("phoff")},
												[]any{alSym("*"), alSym("i"), alSym("phent")},
											},
										},
									},
									[]any{
										alSym("pt"),
										alSym("i64"),
										[]any{
											alSym("and"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("ph"), 0}},
											4294967295,
										},
									},
									[]any{alSym("po"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ph"), 8}},
									[]any{alSym("pva"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ph"), 16}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), alSym("pt"), 1},
										[]any{alSym("=="), alSym("has_load"), 0},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("set!"),
											alSym("load_bias"),
											[]any{alSym("-"), []any{alSym("+"), alSym("base"), alSym("po")}, alSym("pva")},
										},
										[]any{alSym("set!"), alSym("has_load"), 1},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("pt"), 2},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("dyn_va"), alSym("pva")},
										[]any{alSym("set!"), alSym("has_dyn"), 1},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("has_load"), 0},
								[]any{alSym("=="), alSym("has_dyn"), 0},
							},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("dyn"), alSym("i64"), []any{alSym("+"), alSym("load_bias"), alSym("dyn_va")}},
								[]any{alSym("strtab"), alSym("i64"), 0},
								[]any{alSym("symtab"), alSym("i64"), 0},
								[]any{alSym("sysv_h"), alSym("i64"), 0},
								[]any{alSym("gnu_h"), alSym("i64"), 0},
								[]any{alSym("di"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("di"), 256},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("tag"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dyn"), []any{alSym("shl"), alSym("di"), 4}}},
												0,
											},
										},
										[]any{
											alSym("dv"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dyn"), []any{alSym("shl"), alSym("di"), 4}}},
												8,
											},
										},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("tag"), 0}, []any{alSym("break")}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("tag"), 5},
										[]any{alSym("set!"), alSym("strtab"), []any{alSym("+"), alSym("load_bias"), alSym("dv")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("tag"), 6},
										[]any{alSym("set!"), alSym("symtab"), []any{alSym("+"), alSym("load_bias"), alSym("dv")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("tag"), 4},
										[]any{alSym("set!"), alSym("sysv_h"), []any{alSym("+"), alSym("load_bias"), alSym("dv")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("tag"), 1879047925},
										[]any{alSym("set!"), alSym("gnu_h"), []any{alSym("+"), alSym("load_bias"), alSym("dv")}},
									},
								},
								[]any{alSym("set!"), alSym("di"), []any{alSym("+"), alSym("di"), 1}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("strtab"), 0},
									[]any{alSym("=="), alSym("symtab"), 0},
								},
								[]any{alSym("ret"), 0},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("nsyms"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("sysv_h"), 0},
											[]any{
												alSym("and"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("sysv_h")}, 4},
												},
												4294967295,
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("gnu_h"), 0},
												[]any{alSym("call"), "rt_acr_vdso_gnu_nsyms", alSym("gnu_h")},
												0,
											},
										},
									},
									[]any{alSym("si"), alSym("i64"), 1},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("<="), alSym("nsyms"), 1},
										[]any{alSym(">"), alSym("nsyms"), 1024},
									},
									[]any{alSym("ret"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("si"), alSym("nsyms")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("sp"),
												alSym("ptr"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("symtab"), []any{alSym("*"), alSym("si"), 24}}},
											},
											[]any{
												alSym("sname"),
												alSym("i64"),
												[]any{
													alSym("and"),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("sp"), 0}},
													4294967295,
												},
											},
											[]any{
												alSym("sinfo"),
												alSym("i64"),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), 4}},
											},
											[]any{
												alSym("shndx"),
												alSym("i64"),
												[]any{
													alSym("and"),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("sp"), 6}},
													65535,
												},
											},
											[]any{alSym("sval"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 8}},
											[]any{alSym("stype"), alSym("i64"), []any{alSym("and"), alSym("sinfo"), 15}},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("shndx"), 0},
												[]any{alSym("!="), alSym("sval"), 0},
												[]any{alSym("or"), []any{alSym("=="), alSym("stype"), 2}, []any{alSym("=="), alSym("stype"), 0}},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("!="),
													[]any{
														alSym("call"),
														"rt_acr_vdso_cstr_eq",
														[]any{alSym("+"), alSym("strtab"), alSym("sname")},
														alSym("target"),
													},
													0,
												},
												[]any{alSym("ret"), []any{alSym("+"), alSym("load_bias"), alSym("sval")}},
											},
										},
									},
									[]any{alSym("set!"), alSym("si"), []any{alSym("+"), alSym("si"), 1}},
								},
								[]any{alSym("ret"), 0},
							},
						},
					},
				},
			},
		},
	}
}

// Emit Linux vDSO clock_gettime initialization and fast monotonic nanosecond reader.
// local
func xaAcrRtSchedVdsoClock() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_vdso_init",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("apple"), []any{alSym("ret")}},
				[]any{alSym("android"), []any{alSym("ret")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("call"),
								"rt_acr_parse_env_u64",
								[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_no_vdso"}},
								18,
								0,
								0,
								1,
							},
							0,
						},
						[]any{alSym("ret")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ehdr"), alSym("i64"), []any{alSym("call"), "rt_acr_auxv_ehdr"}}},
						[]any{alSym("if"), []any{alSym("=="), alSym("ehdr"), 0}, []any{alSym("ret")}},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("tname"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("arch-id")}, 1},
										[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_vdso_sym_a64"}},
										[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_vdso_sym_x64"}},
									},
								},
								[]any{
									alSym("fn"),
									alSym("i64"),
									[]any{alSym("call"), "rt_acr_vdso_lookup", alSym("ehdr"), alSym("tname")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("fn"), 0},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("clo"), alSym("i64"), []any{alSym("sym-addr"), "acr_vdso_clock_clo"}}},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("clo")}, 0, 8224},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("clo")}, 16, 2},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("clo")}, 24, 0},
									[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("clo")}, 8, alSym("fn")},
									[]any{
										alSym("store-rel"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_vdso_clock_fn"}},
										0,
										alSym("fn"),
									},
								},
							},
						},
					},
					[]any{alSym("ret")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_now_ns",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("apple"), []any{alSym("tailcall"), "rt_w1s_now_ns"}},
				[]any{alSym("android"), []any{alSym("tailcall"), "rt_w1s_now_ns"}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("fn"),
								alSym("i64"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_vdso_clock_fn"}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("fn"), 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("ts_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
									[]any{
										alSym("rc"),
										alSym("i64"),
										[]any{
											alSym("val->i64"),
											[]any{
												alSym("call-clo"),
												[]any{alSym("i64->val"), []any{alSym("or"), []any{alSym("sym-addr"), "acr_vdso_clock_clo"}, 4}},
												[]any{alSym("i64->val"), 1},
												[]any{alSym("i64->val"), alSym("ts_i")},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("and"), alSym("rc"), 4294967295}, 0},
									[]any{
										alSym("ret"),
										[]any{
											alSym("+"),
											[]any{
												alSym("*"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts_i")}, 0},
												1000000000,
											},
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts_i")}, 8},
										},
									},
								},
							},
						},
						[]any{alSym("tailcall"), "rt_w1s_now_ns"},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_sys_time_ns",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 1},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("now"), alSym("i64"), []any{alSym("call"), "rt_acr_now_ns"}}},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("now"), 0},
					[]any{alSym("ret"), []any{alSym("fix-word"), 0}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("sar"), []any{alSym("shl"), alSym("now"), 3}, 3}, alSym("now")},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("now"), 3}}},
				},
				[]any{alSym("ret"), []any{alSym("call-rt"), "rt_u64_to_val", alSym("now")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_wall_sec",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ts_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}}},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts_i")}, 0, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts_i")}, 8, 0},
						[]any{
							alSym("if"),
							[]any{alSym("<"), []any{alSym("sys"), alSym("clock_gettime"), 0, alSym("ts_i")}, 0},
							[]any{alSym("ret"), -1},
						},
						[]any{
							alSym("ret"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts_i")}, 0},
						},
					},
				},
				[]any{
					alSym("android"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ts_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}}},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts_i")}, 0, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts_i")}, 8, 0},
						[]any{
							alSym("if"),
							[]any{alSym("<"), []any{alSym("sys"), alSym("clock_gettime"), 0, alSym("ts_i")}, 0},
							[]any{alSym("ret"), -1},
						},
						[]any{
							alSym("ret"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts_i")}, 0},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("fn"),
								alSym("i64"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_vdso_clock_fn"}},
									0,
								},
							},
							[]any{alSym("ts_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts_i")}, 0, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts_i")}, 8, 0},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("fn"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("rc"),
										alSym("i64"),
										[]any{
											alSym("val->i64"),
											[]any{
												alSym("call-clo"),
												[]any{alSym("i64->val"), []any{alSym("or"), []any{alSym("sym-addr"), "acr_vdso_clock_clo"}, 4}},
												[]any{alSym("i64->val"), 0},
												[]any{alSym("i64->val"), alSym("ts_i")},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("and"), alSym("rc"), 4294967295}, 0},
									[]any{
										alSym("ret"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts_i")}, 0},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), []any{alSym("sys"), alSym("clock_gettime"), 0, alSym("ts_i")}, 0},
							[]any{alSym("ret"), -1},
						},
						[]any{
							alSym("ret"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts_i")}, 0},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_sys_wall_seconds",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 1},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sec"), alSym("i64"), []any{alSym("call"), "rt_acr_wall_sec"}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym(">="), alSym("sec"), 0},
						[]any{alSym("=="), []any{alSym("sar"), []any{alSym("shl"), alSym("sec"), 3}, 3}, alSym("sec")},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("sec"), 3}}},
				},
				[]any{alSym("ret"), []any{alSym("fix-word"), -8}},
			},
		},
	}
}

// Emit the GC-free restore of a stack-detached actor's pid/pair-only parked heap (a copy plus a linear root rebase).
// local
func xaAcrRtSchedParkDirect() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_rebase_range",
			[]any{
				[]any{alSym("s"), alSym("i64")},
				[]any{alSym("e"), alSym("i64")},
				[]any{alSym("hb"), alSym("i64")},
				[]any{alSym("hlen"), alSym("i64")},
				[]any{alSym("delta"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("p"), alSym("i64"), alSym("s")}},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("p"), alSym("e")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("v"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u<"), []any{alSym("-"), alSym("v"), alSym("hb")}, alSym("hlen")},
								[]any{alSym("u<"), []any{alSym("-"), []any{alSym("and"), alSym("v"), 7}, 1}, 6},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("p")},
								0,
								[]any{alSym("+"), alSym("v"), alSym("delta")},
							},
						},
					},
					[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 8}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_count_range",
			[]any{
				[]any{alSym("s"), alSym("i64")},
				[]any{alSym("e"), alSym("i64")},
				[]any{alSym("hb"), alSym("i64")},
				[]any{alSym("hlen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("p"), alSym("i64"), alSym("s")}, []any{alSym("n"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("p"), alSym("e")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("v"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u<"), []any{alSym("-"), alSym("v"), alSym("hb")}, alSym("hlen")},
								[]any{alSym("u<"), []any{alSym("-"), []any{alSym("and"), alSym("v"), 7}, 1}, 6},
							},
							[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
						},
					},
					[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 8}},
				},
				[]any{alSym("ret"), alSym("n")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_rebase_pairs",
			[]any{
				[]any{alSym("q"), alSym("i64")},
				[]any{alSym("e"), alSym("i64")},
				[]any{alSym("hb"), alSym("i64")},
				[]any{alSym("hlen"), alSym("i64")},
				[]any{alSym("delta"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("while"),
				[]any{alSym("u<"), alSym("q"), alSym("e")},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("q")}, 0},
						6152,
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("a"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("q")}, 8},
							},
							[]any{
								alSym("d"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("q")}, 16},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u<"), []any{alSym("-"), alSym("a"), alSym("hb")}, alSym("hlen")},
								[]any{alSym("u<"), []any{alSym("-"), []any{alSym("and"), alSym("a"), 7}, 1}, 6},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("q")},
								8,
								[]any{alSym("+"), alSym("a"), alSym("delta")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u<"), []any{alSym("-"), alSym("d"), alSym("hb")}, alSym("hlen")},
								[]any{alSym("u<"), []any{alSym("-"), []any{alSym("and"), alSym("d"), 7}, 1}, 6},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("q")},
								16,
								[]any{alSym("+"), alSym("d"), alSym("delta")},
							},
						},
						[]any{alSym("set!"), alSym("q"), []any{alSym("+"), alSym("q"), 24}},
					},
					[]any{alSym("set!"), alSym("q"), []any{alSym("+"), alSym("q"), 16}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_park_heap_direct",
			[]any{
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("blk"), alSym("i64")},
				[]any{alSym("srsp"), alSym("i64")},
				[]any{alSym("ns"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("hlen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 16},
					},
					[]any{alSym("hb"), alSym("i64"), []any{alSym("+"), alSym("blk"), 64}},
					[]any{alSym("pairs"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<="), alSym("hlen"), 0},
						[]any{alSym(">"), alSym("hlen"), 1024},
						[]any{alSym("!="), []any{alSym("and"), alSym("hlen"), 7}, 0},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("p"), alSym("i64"), alSym("hb")}},
					[]any{
						alSym("while"),
						[]any{alSym("u<"), alSym("p"), []any{alSym("+"), alSym("hb"), alSym("hlen")}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("h"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("h"), 4168},
								[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 16}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("h"), 6152},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 24}},
										[]any{alSym("set!"), alSym("pairs"), 1},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{
												alSym("!="),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_wake_stats"}},
													0,
												},
												1,
											},
											[]any{alSym("call-void"), "rt_acr_wake_stat_fb"},
										},
										[]any{alSym("ret"), 0},
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("p"), []any{alSym("+"), alSym("hb"), alSym("hlen")}},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("tp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("tc")}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 40}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 64}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 72}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 96}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 104}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 112}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 128}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 200}, 0},
							[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("tp"), 272}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 280}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 320}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 400}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 480}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 65496}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 69648}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 69720}, 0},
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("tp"), 70056}, 0},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("memcpy"),
					[]any{alSym("i64->ptr"), alSym("ns")},
					[]any{alSym("i64->ptr"), alSym("hb")},
					alSym("hlen"),
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("delta"), alSym("i64"), []any{alSym("-"), alSym("ns"), alSym("hb")}},
						[]any{
							alSym("x64"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, 1, 0},
						},
						[]any{
							alSym("rs"),
							alSym("i64"),
							[]any{alSym("+"), alSym("srsp"), []any{alSym("if"), []any{alSym("!="), alSym("x64"), 0}, 0, 16}},
						},
						[]any{
							alSym("fp"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), alSym("srsp"), []any{alSym("if"), []any{alSym("!="), alSym("x64"), 0}, 40, 0}},
								},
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
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_wake_stats"}},
								0,
							},
							1,
						},
						[]any{
							alSym("call-void"),
							"rt_acr_wake_stat_ok",
							alSym("tc"),
							alSym("srsp"),
							alSym("hb"),
							alSym("hlen"),
							alSym("pairs"),
						},
					},
					[]any{
						alSym("call-void"),
						"rt_acr_rebase_range",
						alSym("rs"),
						[]any{alSym("+"), alSym("rs"), []any{alSym("if"), []any{alSym("!="), alSym("x64"), 0}, 16, 32}},
						alSym("hb"),
						alSym("hlen"),
						alSym("delta"),
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("x64"), 0},
						[]any{
							alSym("call-void"),
							"rt_acr_rebase_range",
							[]any{alSym("+"), alSym("srsp"), 32},
							[]any{alSym("+"), alSym("srsp"), 40},
							alSym("hb"),
							alSym("hlen"),
							alSym("delta"),
						},
					},
					[]any{
						alSym("while"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("fp"), 0},
							[]any{alSym("=="), []any{alSym("and"), alSym("fp"), 7}, 0},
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
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("fp"), 8}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("and"), []any{alSym(">"), alSym("n"), 0}, []any{alSym("<"), alSym("n"), 65536}},
								[]any{
									alSym("call-void"),
									"rt_acr_rebase_range",
									[]any{alSym("-"), alSym("fp"), []any{alSym("shl"), []any{alSym("+"), alSym("n"), 1}, 3}},
									[]any{alSym("-"), alSym("fp"), 8},
									alSym("hb"),
									alSym("hlen"),
									alSym("delta"),
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("fp"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0},
						},
					},
					[]any{
						alSym("call-void"),
						"rt_acr_rebase_range",
						[]any{alSym("+"), alSym("tc"), 232},
						[]any{alSym("+"), alSym("tc"), 264},
						alSym("hb"),
						alSym("hlen"),
						alSym("delta"),
					},
					[]any{
						alSym("call-void"),
						"rt_acr_rebase_range",
						[]any{alSym("+"), alSym("tc"), 65480},
						[]any{alSym("+"), alSym("tc"), 65488},
						alSym("hb"),
						alSym("hlen"),
						alSym("delta"),
					},
					[]any{
						alSym("call-void"),
						"rt_acr_rebase_range",
						[]any{alSym("+"), alSym("tc"), 69744},
						[]any{alSym("+"), alSym("tc"), 69800},
						alSym("hb"),
						alSym("hlen"),
						alSym("delta"),
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("pairs"), 0},
						[]any{
							alSym("call-void"),
							"rt_acr_rebase_pairs",
							alSym("ns"),
							[]any{alSym("+"), alSym("ns"), alSym("hlen")},
							alSym("hb"),
							alSym("hlen"),
							alSym("delta"),
						},
					},
					[]any{
						alSym("memset"),
						[]any{alSym("i64->ptr"), alSym("hb")},
						[]any{alSym("trunc"), alSym("i8"), 0},
						alSym("hlen"),
					},
					[]any{alSym("ret"), 1},
				},
			},
		},
	}
}

// Emit the lock-free fan-in lane of native main's mailbox: green senders on workers push single immediate words onto
// a Treiber stack instead of contending for main's mailbox lock. Every locked delivery to main first spills the lane
// into the queue (so a sender's lane words stay ahead of its later locked messages), and main takes the lane under
// its lock only once the queue is empty, so the lane always holds the youngest messages. The head word packs the
// newest node with the lane depth in bits 48..63; nodes are 16 bytes (+0 next, +8 word) from worker magazines
// (sched TC+127696) refilled from the shared free stack acr_mlane_free.
// local
func xaAcrRtSchedMlane() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_mlane_node",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("slot"), alSym("i64"), []any{alSym("call"), "rt_acr_mag_slot", 127696}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("slot"), 0}, []any{alSym("ret"), 0}},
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
						[]any{alSym("=="), alSym("h"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("h"),
								[]any{
									alSym("xchg"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_mlane_free"}},
									0,
									0,
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("h"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("m"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 65536, 3, 34, -1, 0}},
										[]any{alSym("i"), alSym("i64"), 1},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
										[]any{alSym("ret"), 0},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("i"), 4096},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("m"), []any{alSym("shl"), alSym("i"), 4}}},
											0,
											[]any{
												alSym("if"),
												[]any{alSym("<"), alSym("i"), 4095},
												[]any{alSym("+"), alSym("m"), []any{alSym("shl"), []any{alSym("+"), alSym("i"), 1}, 4}},
												0,
											},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("m")},
										0,
										[]any{alSym("+"), alSym("m"), 16},
									},
									[]any{alSym("set!"), alSym("h"), alSym("m")},
								},
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("slot")},
						0,
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("h")}, 0},
					},
					[]any{alSym("ret"), alSym("h")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_mlane_free_chain",
			[]any{[]any{alSym("first"), alSym("i64")}, []any{alSym("last"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("fp"), alSym("i64"), []any{alSym("sym-addr"), "acr_mlane_free"}},
					[]any{alSym("done"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), alSym("done"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("old"),
								alSym("i64"),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0},
							},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("last")}, 0, alSym("old")},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("_seen"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
							[]any{
								alSym("cas"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("fp")},
								0,
								alSym("old"),
								alSym("first"),
							},
							[]any{alSym("if"), alSym("ok"), []any{alSym("set!"), alSym("done"), 1}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_mlane_push",
			[]any{[]any{alSym("act"), alSym("i64")}, []any{alSym("word"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("impl"), []any{alSym("acr-lib"), []any{alSym("ret"), 0}}},
			[]any{
				alSym("if"),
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
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let*"),
				[]any{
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
					[]any{alSym("hp"), alSym("i64"), []any{alSym("sym-addr"), "acr_mlane_head"}},
					[]any{
						alSym("h"),
						alSym("i64"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hp")}, 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("mcap"), 65536},
						[]any{
							alSym(">="),
							[]any{
								alSym("+"),
								[]any{
									alSym("+"),
									[]any{
										alSym("+"),
										[]any{alSym("shr"), alSym("h"), 48},
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 168},
									},
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 224},
								},
								8192,
							},
							alSym("mcap"),
						},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), []any{alSym("shr"), alSym("h"), 48}, 64},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("mlk"), alSym("i64"), []any{alSym("+"), alSym("act"), 64}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mlk")}, 0, 1},
								0,
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("sr"),
										alSym("i64"),
										[]any{alSym("call"), "rt_acr_mlane_spill_locked", alSym("act")},
									},
								},
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mlk")}, 0, 0},
								[]any{alSym("if"), []any{alSym("<"), alSym("sr"), 0}, []any{alSym("ret"), 0}},
								[]any{
									alSym("set!"),
									alSym("h"),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hp")}, 0},
								},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), []any{alSym("shr"), alSym("h"), 48}, 4096},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_acr_mlane_node"}},
						[]any{alSym("done"), alSym("i64"), 0},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("n"), 0}, []any{alSym("ret"), 0}},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n")}, 8, alSym("word")},
					[]any{
						alSym("while"),
						[]any{alSym("=="), alSym("done"), 0},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("n")},
							0,
							[]any{alSym("and"), alSym("h"), 281474976710655},
						},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("seen"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
							[]any{
								alSym("cas"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("hp")},
								0,
								alSym("h"),
								[]any{
									alSym("or"),
									alSym("n"),
									[]any{alSym("shl"), []any{alSym("+"), []any{alSym("shr"), alSym("h"), 48}, 1}, 48},
								},
							},
							[]any{
								alSym("if"),
								alSym("ok"),
								[]any{alSym("set!"), alSym("done"), 1},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("h"), alSym("seen")},
									[]any{
										alSym("if"),
										[]any{alSym(">="), []any{alSym("shr"), alSym("h"), 48}, 4096},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("slot"), alSym("i64"), []any{alSym("call"), "rt_acr_mag_slot", 127696}}},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("n")},
												0,
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0},
											},
											[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0, alSym("n")},
											[]any{alSym("ret"), 0},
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
							[]any{alSym("=="), alSym("h"), 0},
							[]any{
								alSym("!="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 120},
								0,
							},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 152, 1},
							[]any{alSym("sys-void"), alSym("futex"), []any{alSym("+"), alSym("act"), 152}, 129, 1, 0, 0, 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_wake_stats"}},
								0,
							},
							1,
						},
						[]any{alSym("call-void"), "rt_acr_wake_stat_k", 6},
					},
					[]any{alSym("ret"), 1},
				},
			},
		},
	}
}

// Emit the locked spill of native main's fan-in lane into its queue and main's own lane batch.
// local
func xaAcrRtSchedMlaneDrain() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_mbox_append_imm_locked",
			[]any{[]any{alSym("act"), alSym("i64")}, []any{alSym("w"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("tl"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 80},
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
							alSym("w"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("tl")},
							32,
							[]any{alSym("+"), alSym("wi"), 1},
						},
						[]any{alSym("ret"), 1},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("msg"), alSym("i64"), []any{alSym("call"), "rt_acr_msg_alloc"}}},
					[]any{alSym("if"), []any{alSym("=="), alSym("msg"), 0}, []any{alSym("ret"), 0}},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 0, 0},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("msg")},
						16,
						[]any{alSym("shl"), 1, 59},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 24, 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 32, 1},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 40, alSym("w")},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tl"), 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 72, alSym("msg")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tl")}, 0, alSym("msg")},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 80, alSym("msg")},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_mlane_append_chain",
			[]any{[]any{alSym("act"), alSym("i64")}, []any{alSym("first"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("p"), alSym("i64"), alSym("first")},
					[]any{alSym("last"), alSym("i64"), 0},
					[]any{alSym("k"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("p"), 0},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("call"),
								"rt_acr_mbox_append_imm_locked",
								alSym("act"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 8},
							},
							0,
						},
						[]any{alSym("break")},
					},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					[]any{alSym("set!"), alSym("last"), alSym("p")},
					[]any{
						alSym("set!"),
						alSym("p"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("act")},
					168,
					[]any{
						alSym("+"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 168},
						alSym("k"),
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("last"), 0},
					[]any{alSym("call-void"), "rt_acr_mlane_free_chain", alSym("first"), alSym("last")},
				},
				[]any{alSym("ret"), alSym("p")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_mlane_reverse",
			[]any{[]any{alSym("c"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("prev"), alSym("i64"), 0},
					[]any{alSym("p"), alSym("i64"), []any{alSym("and"), alSym("c"), 281474976710655}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("p"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("nx"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
							},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0, alSym("prev")},
						[]any{alSym("set!"), alSym("prev"), alSym("p")},
						[]any{alSym("set!"), alSym("p"), alSym("nx")},
					},
				},
				[]any{alSym("ret"), alSym("prev")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_mlane_spill_locked",
			[]any{[]any{alSym("act"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("ovp"), alSym("i64"), []any{alSym("sym-addr"), "acr_mlane_ovf"}},
					[]any{
						alSym("mlen0"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 168},
					},
					[]any{
						alSym("r"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_mlane_append_chain",
							alSym("act"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ovp")}, 0},
						},
					},
				},
				[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ovp")}, 0, alSym("r")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("r"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("c"),
								alSym("i64"),
								[]any{
									alSym("xchg"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_mlane_head"}},
									0,
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("c"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("r2"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_acr_mlane_append_chain",
											alSym("act"),
											[]any{alSym("call"), "rt_acr_mlane_reverse", alSym("c")},
										},
									},
								},
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ovp")}, 0, alSym("r2")},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("mlen0"), 0},
						[]any{
							alSym("or"),
							[]any{
								alSym("!="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 168},
								0,
							},
							[]any{
								alSym("!="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ovp")}, 0},
								0,
							},
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 152, 1},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 120},
								0,
							},
							[]any{alSym("sys-void"), alSym("futex"), []any{alSym("+"), alSym("act"), 152}, 129, 1, 0, 0, 0},
						},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ovp")}, 0},
							0,
						},
						-2,
						0,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_mlane_take_locked",
			[]any{[]any{alSym("act"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("ovp"), alSym("i64"), []any{alSym("sym-addr"), "acr_mlane_ovf"}},
					[]any{
						alSym("f"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ovp")}, 0},
					},
					[]any{alSym("cnt"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("f"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("hp"), alSym("i64"), []any{alSym("sym-addr"), "acr_mlane_head"}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hp")}, 0},
								0,
							},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("c"),
									alSym("i64"),
									[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hp")}, 0, 0},
								},
							},
							[]any{alSym("set!"), alSym("cnt"), []any{alSym("shr"), alSym("c"), 48}},
							[]any{alSym("set!"), alSym("f"), []any{alSym("call"), "rt_acr_mlane_reverse", alSym("c")}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("p"), alSym("i64"), alSym("f")}},
						[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ovp")}, 0, 0},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("p"), 0},
							[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
							[]any{
								alSym("set!"),
								alSym("p"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
							},
						},
					},
				},
				[]any{
					alSym("store-rel"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("act")},
					224,
					alSym("cnt"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_mlane_pfirst"}},
					0,
					alSym("f"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_mlane_pcur"}},
					0,
					alSym("f"),
				},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_mlane_pop",
			[]any{[]any{alSym("act"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("cp"), alSym("i64"), []any{alSym("sym-addr"), "acr_mlane_pcur"}},
					[]any{
						alSym("c"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cp")}, 0},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("c"), 0}, []any{alSym("ret"), 0, 0}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("w"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 8},
						},
						[]any{
							alSym("nx"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 0},
						},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cp")}, 0, alSym("nx")},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("nx"), 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("fp"), alSym("i64"), []any{alSym("sym-addr"), "acr_mlane_pfirst"}}},
							[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 224, 0},
							[]any{
								alSym("call-void"),
								"rt_acr_mlane_free_chain",
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0},
								alSym("c"),
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fp")}, 0, 0},
						},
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
					[]any{alSym("ret"), alSym("w"), 1},
				},
			},
		},
	}
}

// Emit the template-delta codec of stack-detached parked images: actors parked at one code point share almost every
// TC and stack word, so a block keeps only the words that differ from a per-worker template of the same shape.
// local
func xaAcrRtSchedDimg() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_stpl_alloc",
			[]any{[]any{alSym("sz"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_stpl_lock"}},
					[]any{alSym("r"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("p"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_stpl_ptr"}},
								0,
							},
						},
						[]any{
							alSym("e"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_stpl_end"}},
								0,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("p"), 0},
							[]any{alSym("u>"), []any{alSym("+"), alSym("p"), alSym("sz")}, alSym("e")},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("<"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_stpl_bytes"}},
									0,
								},
								4194304,
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("m"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 65536, 3, 34, -1, 0}}},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym(">"), alSym("m"), 0}, []any{alSym("u<="), alSym("m"), -4096}},
									[]any{
										alSym("progn"),
										[]any{
											alSym("impl"),
											[]any{alSym("acr-lib"), []any{alSym("call-void"), "rt_acr_lib_track", alSym("m"), 65536}},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_stpl_bytes"}},
											0,
											[]any{
												alSym("+"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_stpl_bytes"}},
													0,
												},
												65536,
											},
										},
										[]any{alSym("set!"), alSym("p"), alSym("m")},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_stpl_end"}},
											0,
											[]any{alSym("+"), alSym("m"), 65536},
										},
									},
									[]any{alSym("set!"), alSym("p"), 0},
								},
							},
							[]any{alSym("set!"), alSym("p"), 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("p"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_stpl_ptr"}},
								0,
								[]any{alSym("+"), alSym("p"), alSym("sz")},
							},
							[]any{alSym("set!"), alSym("r"), alSym("p")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
				[]any{alSym("ret"), alSym("r")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_stpl_fill",
			[]any{
				[]any{true, alSym("i64")},
				[]any{alSym("p"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("bit0"), alSym("i64")},
				[]any{alSym("otop"), alSym("i64")},
				[]any{alSym("act"), alSym("i64")},
			},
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
							[]any{alSym("idx"), alSym("i64"), []any{alSym("+"), alSym("bit0"), alSym("i")}},
							[]any{
								alSym("wo"),
								alSym("i64"),
								[]any{alSym("+"), true, []any{alSym("shl"), []any{alSym("shr"), alSym("idx"), 6}, 3}},
							},
							[]any{alSym("bit"), alSym("i64"), []any{alSym("shl"), 1, []any{alSym("and"), alSym("idx"), 63}}},
							[]any{
								alSym("v"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, alSym("i"), 8, 0},
							},
							[]any{alSym("dt"), alSym("i64"), []any{alSym("-"), alSym("v"), alSym("otop")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u<"), []any{alSym("+"), alSym("dt"), 1048576}, 2097152},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("wo")},
									32,
									[]any{
										alSym("or"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wo")}, 32},
										alSym("bit"),
									},
								},
								[]any{
									alSym("storex"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), true},
									alSym("idx"),
									8,
									176,
									alSym("dt"),
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u<"), []any{alSym("-"), alSym("v"), alSym("act")}, 256},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("wo")},
										80,
										[]any{
											alSym("or"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wo")}, 80},
											alSym("bit"),
										},
									},
									[]any{
										alSym("storex"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), true},
										alSym("idx"),
										8,
										176,
										[]any{alSym("-"), alSym("v"), alSym("act")},
									},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("v"), 0},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("wo")},
											128,
											[]any{
												alSym("or"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wo")}, 128},
												alSym("bit"),
											},
										},
									},
									[]any{
										alSym("storex"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), true},
										alSym("idx"),
										8,
										176,
										alSym("v"),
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
			alSym("routine"),
			"rt_acr_stpl_new",
			[]any{
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("srsp"), alSym("i64")},
				[]any{alSym("used"), alSym("i64")},
				[]any{alSym("otop"), alSym("i64")},
				[]any{alSym("act"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("nw"), alSym("i64"), []any{alSym("+"), 110, []any{alSym("shr"), alSym("used"), 3}}},
					[]any{
						true,
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_stpl_alloc",
							[]any{alSym("+"), 176, []any{alSym("shl"), alSym("nw"), 3}},
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), true, 0}, []any{alSym("ret"), 0}},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), true}, 0, alSym("used")},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), true}, 8, alSym("nw")},
				[]any{
					alSym("call-void"),
					"rt_acr_stpl_fill",
					true,
					[]any{alSym("+"), alSym("tc"), 122880},
					14,
					0,
					alSym("otop"),
					alSym("act"),
				},
				[]any{
					alSym("call-void"),
					"rt_acr_stpl_fill",
					true,
					[]any{alSym("+"), alSym("tc"), 8},
					63,
					14,
					alSym("otop"),
					alSym("act"),
				},
				[]any{
					alSym("call-void"),
					"rt_acr_stpl_fill",
					true,
					[]any{alSym("+"), alSym("tc"), 63392},
					4,
					77,
					alSym("otop"),
					alSym("act"),
				},
				[]any{
					alSym("call-void"),
					"rt_acr_stpl_fill",
					true,
					[]any{alSym("+"), alSym("tc"), 65472},
					8,
					81,
					alSym("otop"),
					alSym("act"),
				},
				[]any{
					alSym("call-void"),
					"rt_acr_stpl_fill",
					true,
					[]any{alSym("+"), alSym("tc"), 69632},
					21,
					89,
					alSym("otop"),
					alSym("act"),
				},
				[]any{
					alSym("call-void"),
					"rt_acr_stpl_fill",
					true,
					alSym("srsp"),
					[]any{alSym("shr"), alSym("used"), 3},
					110,
					alSym("otop"),
					alSym("act"),
				},
				[]any{alSym("ret"), true},
			},
		},
	}
}

// Emit the per-word delta pack and unpack of a parked image against a template.
// local
func xaAcrRtSchedDimgCodec() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_dimg_pack",
			[]any{
				[]any{alSym("p"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("bm"), alSym("i64")},
				[]any{alSym("bit0"), alSym("i64")},
				[]any{alSym("d"), alSym("i64")},
				[]any{alSym("lim"), alSym("i64")},
				[]any{true, alSym("i64")},
				[]any{alSym("otop"), alSym("i64")},
				[]any{alSym("act"), alSym("i64")},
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
						alSym("let*"),
						[]any{
							[]any{alSym("idx"), alSym("i64"), []any{alSym("+"), alSym("bit0"), alSym("i")}},
							[]any{alSym("sh"), alSym("i64"), []any{alSym("and"), alSym("idx"), 63}},
							[]any{alSym("room"), alSym("i64"), []any{alSym("-"), 64, alSym("sh")}},
							[]any{
								alSym("take"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), []any{alSym("-"), alSym("n"), alSym("i")}, alSym("room")},
									[]any{alSym("-"), alSym("n"), alSym("i")},
									alSym("room"),
								},
							},
							[]any{
								alSym("msk"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("take"), 64},
									[]any{alSym("-"), []any{alSym("shl"), 1, alSym("take")}, 1},
									-1,
								},
							},
							[]any{
								alSym("wo"),
								alSym("i64"),
								[]any{alSym("+"), true, []any{alSym("shl"), []any{alSym("shr"), alSym("idx"), 6}, 3}},
							},
							[]any{
								alSym("rtw"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("shr"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wo")}, 32},
										alSym("sh"),
									},
									alSym("msk"),
								},
							},
							[]any{
								alSym("raw"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("shr"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wo")}, 80},
										alSym("sh"),
									},
									alSym("msk"),
								},
							},
							[]any{alSym("mm"), alSym("i64"), 0},
							[]any{alSym("k"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("take")},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("loadx"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("p")},
										[]any{alSym("+"), alSym("i"), alSym("k")},
										8,
										0,
									},
									[]any{
										alSym("loadx"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), true},
										[]any{alSym("+"), alSym("idx"), alSym("k")},
										8,
										176,
									},
								},
								[]any{
									alSym("set!"),
									alSym("mm"),
									[]any{alSym("or"), alSym("mm"), []any{alSym("shl"), 1, alSym("k")}},
								},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
						[]any{
							alSym("set!"),
							alSym("mm"),
							[]any{
								alSym("call"),
								"rt_acr_dimg_relchk",
								alSym("mm"),
								alSym("rtw"),
								alSym("p"),
								alSym("i"),
								true,
								alSym("idx"),
								alSym("otop"),
							},
						},
						[]any{
							alSym("set!"),
							alSym("mm"),
							[]any{
								alSym("call"),
								"rt_acr_dimg_relchk",
								alSym("mm"),
								alSym("raw"),
								alSym("p"),
								alSym("i"),
								true,
								alSym("idx"),
								alSym("act"),
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("mm"), 0},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), alSym("bm"), []any{alSym("shl"), []any{alSym("shr"), alSym("idx"), 6}, 3}},
								},
								0,
								[]any{
									alSym("or"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), alSym("bm"), []any{alSym("shl"), []any{alSym("shr"), alSym("idx"), 6}, 3}},
										},
										0,
									},
									[]any{alSym("shl"), alSym("mm"), alSym("sh")},
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("mm"), 0},
							[]any{
								alSym("if"),
								[]any{alSym("u>"), []any{alSym("+"), alSym("q"), 8}, alSym("lim")},
								[]any{alSym("ret"), 0},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("q")},
								0,
								[]any{
									alSym("loadx"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("p")},
									[]any{alSym("+"), alSym("i"), []any{alSym("ctz"), alSym("mm")}},
									8,
									0,
								},
							},
							[]any{alSym("set!"), alSym("q"), []any{alSym("+"), alSym("q"), 8}},
							[]any{
								alSym("set!"),
								alSym("mm"),
								[]any{alSym("and"), alSym("mm"), []any{alSym("-"), alSym("mm"), 1}},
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
			"rt_acr_dimg_relchk",
			[]any{
				[]any{alSym("mm"), alSym("i64")},
				[]any{alSym("rw"), alSym("i64")},
				[]any{alSym("p"), alSym("i64")},
				[]any{alSym("i"), alSym("i64")},
				[]any{true, alSym("i64")},
				[]any{alSym("idx"), alSym("i64")},
				[]any{alSym("base"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("m"), alSym("i64"), alSym("mm")},
					[]any{alSym("r"), alSym("i64"), alSym("rw")},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("r"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("k"), alSym("i64"), []any{alSym("ctz"), alSym("r")}},
							[]any{alSym("b"), alSym("i64"), []any{alSym("shl"), 1, alSym("k")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{
									alSym("loadx"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("p")},
									[]any{alSym("+"), alSym("i"), alSym("k")},
									8,
									0,
								},
								[]any{
									alSym("+"),
									[]any{
										alSym("loadx"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), true},
										[]any{alSym("+"), alSym("idx"), alSym("k")},
										8,
										176,
									},
									alSym("base"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("m"),
								[]any{alSym("and"), alSym("m"), []any{alSym("xor"), alSym("b"), -1}},
							},
							[]any{alSym("set!"), alSym("m"), []any{alSym("or"), alSym("m"), alSym("b")}},
						},
						[]any{
							alSym("set!"),
							alSym("r"),
							[]any{alSym("and"), alSym("r"), []any{alSym("-"), alSym("r"), 1}},
						},
					},
				},
				[]any{alSym("ret"), alSym("m")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_dimg_unpack",
			[]any{
				[]any{alSym("p"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("bm"), alSym("i64")},
				[]any{alSym("bit0"), alSym("i64")},
				[]any{alSym("q0"), alSym("i64")},
				[]any{true, alSym("i64")},
				[]any{alSym("otop"), alSym("i64")},
				[]any{alSym("act"), alSym("i64")},
				[]any{alSym("skipz"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("i"), alSym("i64"), 0}, []any{alSym("q"), alSym("i64"), alSym("q0")}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("skipz"), 0},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("p")},
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), []any{alSym("+"), true, 176}, []any{alSym("shl"), alSym("bit0"), 3}},
						},
						[]any{alSym("shl"), alSym("n"), 3},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("idx"), alSym("i64"), []any{alSym("+"), alSym("bit0"), alSym("i")}},
							[]any{alSym("sh"), alSym("i64"), []any{alSym("and"), alSym("idx"), 63}},
							[]any{alSym("room"), alSym("i64"), []any{alSym("-"), 64, alSym("sh")}},
							[]any{
								alSym("take"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), []any{alSym("-"), alSym("n"), alSym("i")}, alSym("room")},
									[]any{alSym("-"), alSym("n"), alSym("i")},
									alSym("room"),
								},
							},
							[]any{
								alSym("msk"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("take"), 64},
									[]any{alSym("-"), []any{alSym("shl"), 1, alSym("take")}, 1},
									-1,
								},
							},
							[]any{
								alSym("wo"),
								alSym("i64"),
								[]any{alSym("+"), true, []any{alSym("shl"), []any{alSym("shr"), alSym("idx"), 6}, 3}},
							},
							[]any{
								alSym("rtw"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("shr"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wo")}, 32},
										alSym("sh"),
									},
									alSym("msk"),
								},
							},
							[]any{
								alSym("raw"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("shr"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wo")}, 80},
										alSym("sh"),
									},
									alSym("msk"),
								},
							},
							[]any{
								alSym("bw"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("shr"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{
												alSym("i64->ptr"),
												[]any{alSym("+"), alSym("bm"), []any{alSym("shl"), []any{alSym("shr"), alSym("idx"), 6}, 3}},
											},
											0,
										},
										alSym("sh"),
									},
									alSym("msk"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("skipz"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("nzw"),
										alSym("i64"),
										[]any{
											alSym("and"),
											[]any{
												alSym("shr"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wo")}, 128},
												alSym("sh"),
											},
											alSym("msk"),
										},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("!="), alSym("nzw"), 0},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("k"), alSym("i64"), []any{alSym("ctz"), alSym("nzw")}}},
										[]any{
											alSym("storex"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("p")},
											[]any{alSym("+"), alSym("i"), alSym("k")},
											8,
											0,
											[]any{
												alSym("loadx"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), true},
												[]any{alSym("+"), alSym("idx"), alSym("k")},
												8,
												176,
											},
										},
										[]any{
											alSym("set!"),
											alSym("nzw"),
											[]any{alSym("and"), alSym("nzw"), []any{alSym("-"), alSym("nzw"), 1}},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("rw"), alSym("i64"), []any{alSym("or"), alSym("rtw"), alSym("raw")}}},
									[]any{
										alSym("while"),
										[]any{alSym("!="), alSym("rw"), 0},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("k"), alSym("i64"), []any{alSym("ctz"), alSym("rw")}}},
											[]any{
												alSym("storex"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("p")},
												[]any{alSym("+"), alSym("i"), alSym("k")},
												8,
												0,
												[]any{
													alSym("loadx"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), true},
													[]any{alSym("+"), alSym("idx"), alSym("k")},
													8,
													176,
												},
											},
											[]any{
												alSym("set!"),
												alSym("rw"),
												[]any{alSym("and"), alSym("rw"), []any{alSym("-"), alSym("rw"), 1}},
											},
										},
									},
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("rtw"), 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("k"), alSym("i64"), []any{alSym("ctz"), alSym("rtw")}}},
								[]any{
									alSym("storex"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("p")},
									[]any{alSym("+"), alSym("i"), alSym("k")},
									8,
									0,
									[]any{
										alSym("+"),
										[]any{
											alSym("loadx"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("p")},
											[]any{alSym("+"), alSym("i"), alSym("k")},
											8,
											0,
										},
										alSym("otop"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("rtw"),
									[]any{alSym("and"), alSym("rtw"), []any{alSym("-"), alSym("rtw"), 1}},
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("raw"), 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("k"), alSym("i64"), []any{alSym("ctz"), alSym("raw")}}},
								[]any{
									alSym("storex"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("p")},
									[]any{alSym("+"), alSym("i"), alSym("k")},
									8,
									0,
									[]any{
										alSym("+"),
										[]any{
											alSym("loadx"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("p")},
											[]any{alSym("+"), alSym("i"), alSym("k")},
											8,
											0,
										},
										alSym("act"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("raw"),
									[]any{alSym("and"), alSym("raw"), []any{alSym("-"), alSym("raw"), 1}},
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("!="), alSym("bw"), 0},
							[]any{
								alSym("storex"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("p")},
								[]any{alSym("+"), alSym("i"), []any{alSym("ctz"), alSym("bw")}},
								8,
								0,
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("q")}, 0},
							},
							[]any{alSym("set!"), alSym("q"), []any{alSym("+"), alSym("q"), 8}},
							[]any{
								alSym("set!"),
								alSym("bw"),
								[]any{alSym("and"), alSym("bw"), []any{alSym("-"), alSym("bw"), 1}},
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
			"rt_acr_dimg_try",
			[]any{
				[]any{true, alSym("i64")},
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("srsp"), alSym("i64")},
				[]any{alSym("used"), alSym("i64")},
				[]any{alSym("bm"), alSym("i64")},
				[]any{alSym("nbw"), alSym("i64")},
				[]any{alSym("lim"), alSym("i64")},
				[]any{alSym("otop"), alSym("i64")},
				[]any{alSym("act"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("memset"),
				[]any{alSym("i64->ptr"), alSym("bm")},
				[]any{alSym("trunc"), alSym("i8"), 0},
				[]any{alSym("shl"), alSym("nbw"), 3},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("q0"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_dimg_pack",
							[]any{alSym("+"), alSym("tc"), 122880},
							14,
							alSym("bm"),
							0,
							[]any{alSym("+"), alSym("bm"), []any{alSym("shl"), alSym("nbw"), 3}},
							alSym("lim"),
							true,
							alSym("otop"),
							alSym("act"),
						},
					},
					[]any{
						alSym("q1"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_dimg_pack",
							[]any{alSym("+"), alSym("tc"), 8},
							63,
							alSym("bm"),
							14,
							alSym("q0"),
							alSym("lim"),
							true,
							alSym("otop"),
							alSym("act"),
						},
					},
					[]any{
						alSym("q2"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_dimg_pack",
							[]any{alSym("+"), alSym("tc"), 63392},
							4,
							alSym("bm"),
							77,
							alSym("q1"),
							alSym("lim"),
							true,
							alSym("otop"),
							alSym("act"),
						},
					},
					[]any{
						alSym("q3"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_dimg_pack",
							[]any{alSym("+"), alSym("tc"), 65472},
							8,
							alSym("bm"),
							81,
							alSym("q2"),
							alSym("lim"),
							true,
							alSym("otop"),
							alSym("act"),
						},
					},
					[]any{
						alSym("q4"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_dimg_pack",
							[]any{alSym("+"), alSym("tc"), 69632},
							21,
							alSym("bm"),
							89,
							alSym("q3"),
							alSym("lim"),
							true,
							alSym("otop"),
							alSym("act"),
						},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("call"),
						"rt_acr_dimg_pack",
						alSym("srsp"),
						[]any{alSym("shr"), alSym("used"), 3},
						alSym("bm"),
						110,
						alSym("q4"),
						alSym("lim"),
						true,
						alSym("otop"),
						alSym("act"),
					},
				},
			},
		},
	}
}

// Emit the per-worker template choice of a detaching image and the shared block-class hints.
// local
func xaAcrRtSchedDimgStore() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_dimg_store",
			[]any{
				[]any{alSym("act"), alSym("i64")},
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("blk"), alSym("i64")},
				[]any{alSym("off"), alSym("i64")},
				[]any{alSym("srsp"), alSym("i64")},
				[]any{alSym("used"), alSym("i64")},
				[]any{alSym("otop"), alSym("i64")},
				[]any{alSym("lim"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 8, 0},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("nw"), alSym("i64"), []any{alSym("+"), 110, []any{alSym("shr"), alSym("used"), 3}}},
					[]any{alSym("nbw"), alSym("i64"), []any{alSym("shr"), []any{alSym("+"), alSym("nw"), 63}, 6}},
					[]any{alSym("bm"), alSym("i64"), []any{alSym("+"), alSym("blk"), alSym("off")}},
					[]any{alSym("slots"), alSym("i64"), []any{alSym("call"), "rt_acr_mag_slot", 127616}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("slots"), 0},
						[]any{alSym(">"), alSym("nw"), 384},
						[]any{
							alSym("u>"),
							[]any{alSym("+"), alSym("bm"), []any{alSym("shl"), alSym("nbw"), 3}},
							alSym("lim"),
						},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("q"),
							alSym("i64"),
							[]any{
								alSym("call"),
								"rt_acr_dimg_scan",
								alSym("slots"),
								alSym("tc"),
								alSym("srsp"),
								alSym("used"),
								alSym("bm"),
								alSym("nbw"),
								alSym("lim"),
								alSym("otop"),
								alSym("act"),
								1,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("q"), 0},
							[]any{
								alSym("=="),
								[]any{
									alSym("shr"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 56},
									40,
								},
								0,
							},
						},
						[]any{
							alSym("call-void"),
							"rt_acr_dimg_learn",
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 56},
								1099511627775,
							},
							[]any{alSym("shr"), []any{alSym("+"), []any{alSym("-"), alSym("q"), alSym("blk")}, 31}, 6},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("q"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("nt"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_acr_stpl_new",
										alSym("tc"),
										alSym("srsp"),
										alSym("used"),
										alSym("otop"),
										alSym("act"),
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("nt"), 0},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("k"), alSym("i64"), []any{alSym("call"), "rt_acr_dimg_free_slot", alSym("slots")}}},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("slots"), []any{alSym("shl"), alSym("k"), 3}}},
										0,
										alSym("nt"),
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("slots"), []any{alSym("shl"), alSym("k"), 3}}},
										112,
										0,
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slots")}, 72, alSym("k")},
									[]any{
										alSym("set!"),
										alSym("q"),
										[]any{
											alSym("call"),
											"rt_acr_dimg_try",
											alSym("nt"),
											alSym("tc"),
											alSym("srsp"),
											alSym("used"),
											alSym("bm"),
											alSym("nbw"),
											alSym("lim"),
											alSym("otop"),
											alSym("act"),
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("q"),
									[]any{
										alSym("call"),
										"rt_acr_dimg_scan",
										alSym("slots"),
										alSym("tc"),
										alSym("srsp"),
										alSym("used"),
										alSym("bm"),
										alSym("nbw"),
										alSym("lim"),
										alSym("otop"),
										alSym("act"),
										0,
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("q"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("blk")},
								8,
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{
										alSym("i64->ptr"),
										[]any{
											alSym("+"),
											alSym("slots"),
											[]any{
												alSym("shl"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slots")}, 72},
												3,
											},
										},
									},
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
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_wake_stats"}},
										0,
									},
									1,
								},
								[]any{alSym("call-void"), "rt_acr_wake_stat_k", 4},
							},
						},
					},
					[]any{alSym("ret"), alSym("q")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_dimg_scan",
			[]any{
				[]any{alSym("slots"), alSym("i64")},
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("srsp"), alSym("i64")},
				[]any{alSym("used"), alSym("i64")},
				[]any{alSym("bm"), alSym("i64")},
				[]any{alSym("nbw"), alSym("i64")},
				[]any{alSym("lim"), alSym("i64")},
				[]any{alSym("otop"), alSym("i64")},
				[]any{alSym("act"), alSym("i64")},
				[]any{alSym("strict"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("mru"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slots")}, 72},
							7,
						},
					},
					[]any{
						alSym("q0"),
						alSym("i64"),
						[]any{alSym("+"), alSym("bm"), []any{alSym("shl"), alSym("nbw"), 3}},
					},
					[]any{alSym("s"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("s"), 8},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("k"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("+"), alSym("mru"), alSym("s")}, 7},
							},
							[]any{
								alSym("sp"),
								alSym("i64"),
								[]any{alSym("+"), alSym("slots"), []any{alSym("shl"), alSym("k"), 3}},
							},
							[]any{
								true,
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), true, 0},
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), true}, 0},
									alSym("used"),
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("base"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 112},
									},
									[]any{
										alSym("nw8"),
										alSym("i64"),
										[]any{alSym("shr"), []any{alSym("+"), 110, []any{alSym("shr"), alSym("used"), 3}}, 3},
									},
									[]any{
										alSym("allow"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("base"), 0},
												[]any{alSym(">"), []any{alSym("+"), alSym("base"), 15}, alSym("nw8")},
											},
											[]any{alSym("+"), alSym("base"), 15},
											[]any{
												alSym("shl"),
												alSym("nw8"),
												[]any{alSym("if"), []any{alSym("=="), alSym("base"), 0}, 1, 0},
											},
										},
									},
									[]any{
										alSym("cap"),
										alSym("i64"),
										[]any{alSym("+"), alSym("q0"), []any{alSym("shl"), alSym("allow"), 3}},
									},
									[]any{
										alSym("q"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_acr_dimg_try",
											true,
											alSym("tc"),
											alSym("srsp"),
											alSym("used"),
											alSym("bm"),
											alSym("nbw"),
											[]any{
												alSym("if"),
												[]any{
													alSym("or"),
													[]any{alSym("=="), alSym("strict"), 0},
													[]any{alSym("u<"), alSym("lim"), alSym("cap")},
												},
												alSym("lim"),
												alSym("cap"),
											},
											alSym("otop"),
											alSym("act"),
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("q"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("base"), 0},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("sp")},
												112,
												[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("-"), alSym("q"), alSym("q0")}, 3}},
											},
										},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slots")}, 72, alSym("k")},
										[]any{alSym("ret"), alSym("q")},
									},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("s"), []any{alSym("+"), alSym("s"), 1}},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_dimg_hint",
			[]any{[]any{alSym("key"), alSym("i64")}, []any{alSym("cls"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("ep"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("sym-addr"), "acr_dimg_hints"},
							[]any{
								alSym("shl"),
								[]any{alSym("shr"), []any{alSym("*"), alSym("key"), -7046029254386353131}, 58},
								3,
							},
						},
					},
					[]any{
						alSym("e"),
						alSym("i64"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 0},
					},
					[]any{alSym("hc"), alSym("i64"), []any{alSym("-"), []any{alSym("and"), alSym("e"), 255}, 1}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("shr"), alSym("e"), 8}, alSym("key")},
						[]any{alSym(">="), alSym("hc"), 0},
						[]any{alSym("<"), alSym("hc"), alSym("cls")},
					},
					[]any{alSym("ret"), alSym("hc")},
				},
				[]any{alSym("ret"), alSym("cls")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_dimg_learn",
			[]any{[]any{alSym("key"), alSym("i64")}, []any{alSym("cls"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("ep"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("sym-addr"), "acr_dimg_hints"},
							[]any{
								alSym("shl"),
								[]any{alSym("shr"), []any{alSym("*"), alSym("key"), -7046029254386353131}, 58},
								3,
							},
						},
					},
					[]any{
						alSym("e"),
						alSym("i64"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 0},
					},
					[]any{alSym("old"), alSym("i64"), []any{alSym("-"), []any{alSym("and"), alSym("e"), 255}, 1}},
					[]any{
						alSym("nc"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), []any{alSym("shr"), alSym("e"), 8}, alSym("key")},
								[]any{alSym(">="), alSym("cls"), 0},
								[]any{alSym(">"), alSym("old"), alSym("cls")},
							},
							alSym("old"),
							alSym("cls"),
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						alSym("e"),
						[]any{alSym("or"), []any{alSym("shl"), alSym("key"), 8}, []any{alSym("+"), alSym("nc"), 1}},
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("ep")},
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("key"), 8}, []any{alSym("+"), alSym("nc"), 1}},
					},
				},
			},
		},
	}
}

// Emit template slot replacement and the restore and word lookup of a delta-coded parked image.
// local
func xaAcrRtSchedDimgRestore() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_dimg_free_slot",
			[]any{[]any{alSym("slots"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("s"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("s"), 8},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("slots"), []any{alSym("shl"), alSym("s"), 3}}},
								0,
							},
							0,
						},
						[]any{alSym("ret"), alSym("s")},
					},
					[]any{alSym("set!"), alSym("s"), []any{alSym("+"), alSym("s"), 1}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("c"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slots")}, 64},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("slots")},
						64,
						[]any{alSym("+"), alSym("c"), 1},
					},
					[]any{alSym("ret"), []any{alSym("and"), alSym("c"), 7}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_dimg_restore",
			[]any{
				[]any{alSym("act"), alSym("i64")},
				[]any{alSym("blk"), alSym("i64")},
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("top"), alSym("i64")},
				[]any{alSym("fresh"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						true,
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 8},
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
						alSym("bm"),
						alSym("i64"),
						[]any{
							alSym("+"),
							alSym("blk"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 48},
						},
					},
					[]any{
						alSym("nbw"),
						alSym("i64"),
						[]any{
							alSym("shr"),
							[]any{alSym("+"), []any{alSym("+"), 110, []any{alSym("shr"), alSym("used"), 3}}, 63},
							6,
						},
					},
					[]any{
						alSym("q0"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_dimg_unpack",
							[]any{alSym("+"), alSym("tc"), 122880},
							14,
							alSym("bm"),
							0,
							[]any{alSym("+"), alSym("bm"), []any{alSym("shl"), alSym("nbw"), 3}},
							true,
							alSym("otop"),
							alSym("act"),
							alSym("fresh"),
						},
					},
					[]any{
						alSym("q1"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_dimg_unpack",
							[]any{alSym("+"), alSym("tc"), 8},
							63,
							alSym("bm"),
							14,
							alSym("q0"),
							true,
							alSym("otop"),
							alSym("act"),
							alSym("fresh"),
						},
					},
					[]any{
						alSym("q2"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_dimg_unpack",
							[]any{alSym("+"), alSym("tc"), 63392},
							4,
							alSym("bm"),
							77,
							alSym("q1"),
							true,
							alSym("otop"),
							alSym("act"),
							alSym("fresh"),
						},
					},
					[]any{
						alSym("q3"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_dimg_unpack",
							[]any{alSym("+"), alSym("tc"), 65472},
							8,
							alSym("bm"),
							81,
							alSym("q2"),
							true,
							alSym("otop"),
							alSym("act"),
							alSym("fresh"),
						},
					},
					[]any{
						alSym("q4"),
						alSym("i64"),
						[]any{
							alSym("call"),
							"rt_acr_dimg_unpack",
							[]any{alSym("+"), alSym("tc"), 69632},
							21,
							alSym("bm"),
							89,
							alSym("q3"),
							true,
							alSym("otop"),
							alSym("act"),
							alSym("fresh"),
						},
					},
				},
				[]any{
					alSym("call"),
					"rt_acr_dimg_unpack",
					[]any{alSym("-"), alSym("top"), alSym("used")},
					[]any{alSym("shr"), alSym("used"), 3},
					alSym("bm"),
					110,
					alSym("q4"),
					true,
					alSym("otop"),
					alSym("act"),
					0,
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 0, alSym("tc")},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_wake_stats"}},
							0,
						},
						1,
					},
					[]any{alSym("call-void"), "rt_acr_wake_stat_k", 5},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_dimg_word",
			[]any{
				[]any{alSym("act"), alSym("i64")},
				[]any{alSym("blk"), alSym("i64")},
				[]any{alSym("idx"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						true,
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 8},
					},
					[]any{
						alSym("bm"),
						alSym("i64"),
						[]any{
							alSym("+"),
							alSym("blk"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 48},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), true, 0},
					[]any{alSym("ret"), []any{alSym("call"), "rt_acr_snap_word", alSym("bm"), alSym("idx")}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("q"),
							alSym("i64"),
							[]any{
								alSym("+"),
								alSym("bm"),
								[]any{
									alSym("shl"),
									[]any{
										alSym("shr"),
										[]any{alSym("+"), []any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), true}, 8}, 63},
										6,
									},
									3,
								},
							},
						},
						[]any{alSym("i"), alSym("i64"), 0},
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
											[]any{alSym("+"), alSym("bm"), []any{alSym("shl"), []any{alSym("shr"), alSym("i"), 6}, 3}},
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
						alSym("let*"),
						[]any{
							[]any{alSym("wo"), alSym("i64"), []any{alSym("shl"), []any{alSym("shr"), alSym("idx"), 6}, 3}},
							[]any{alSym("bit"), alSym("i64"), []any{alSym("shl"), 1, []any{alSym("and"), alSym("idx"), 63}}},
							[]any{
								alSym("tv"),
								alSym("i64"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), true}, alSym("idx"), 8, 176},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bm"), alSym("wo")}},
										0,
									},
									alSym("bit"),
								},
								0,
							},
							[]any{alSym("ret"), []any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("q")}, 0}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), true, alSym("wo")}},
										32,
									},
									alSym("bit"),
								},
								0,
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("+"),
									alSym("tv"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 40},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), true, alSym("wo")}},
										80,
									},
									alSym("bit"),
								},
								0,
							},
							[]any{alSym("ret"), []any{alSym("+"), alSym("tv"), alSym("act")}},
						},
						[]any{alSym("ret"), alSym("tv")},
					},
				},
			},
		},
	}
}

// Emit the opt-in ALIEN_ACR_WAKE_STATS wake-restore counters: a one-shot env probe and a counter bump that reports
// each counter's first event on stderr, so tests can prove which restore path ran; all counting runs only when on.
// local
func xaAcrRtSchedWakeStats() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_wake_stats_probe",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("st"),
						alSym("i64"),
						[]any{
							alSym("+"),
							1,
							[]any{
								alSym("call"),
								"rt_acr_parse_env_u64",
								[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_env_wake_stats"}},
								21,
								0,
								0,
								1,
							},
						},
					},
				},
				[]any{
					alSym("store-rel"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_wake_stats"}},
					0,
					alSym("st"),
				},
				[]any{alSym("ret"), alSym("st")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_wake_stat",
			[]any{[]any{alSym("k"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("old"),
						alSym("i64"),
						[]any{
							alSym("xadd"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_wake_stats"}},
							[]any{alSym("+"), 8, []any{alSym("shl"), alSym("k"), 3}},
							1,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("old"), 0},
					[]any{
						alSym("sys-void"),
						alSym("write"),
						2,
						[]any{
							alSym("+"),
							[]any{alSym("val->i64"), []any{alSym("data"), "acr_d_wake_stat_names"}},
							[]any{alSym("*"), alSym("k"), 26},
						},
						26,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_wake_stat_k",
			[]any{[]any{alSym("k"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("st"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_wake_stats"}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("st"), 0},
					[]any{alSym("set!"), alSym("st"), []any{alSym("call"), "rt_acr_wake_stats_probe"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("st"), 2},
					[]any{alSym("call-void"), "rt_acr_wake_stat", alSym("k")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_wake_stat_fb",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("st"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_wake_stats"}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("st"), 0},
					[]any{alSym("set!"), alSym("st"), []any{alSym("call"), "rt_acr_wake_stats_probe"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("st"), 2},
					[]any{alSym("call-void"), "rt_acr_wake_stat", 3},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_wake_stat_ok",
			[]any{
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("srsp"), alSym("i64")},
				[]any{alSym("hb"), alSym("i64")},
				[]any{alSym("hlen"), alSym("i64")},
				[]any{alSym("pairs"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("st"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_wake_stats"}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("st"), 0},
					[]any{alSym("set!"), alSym("st"), []any{alSym("call"), "rt_acr_wake_stats_probe"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("st"), 2},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("x64"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, 1, 0},
							},
							[]any{
								alSym("rs"),
								alSym("i64"),
								[]any{alSym("+"), alSym("srsp"), []any{alSym("if"), []any{alSym("!="), alSym("x64"), 0}, 0, 16}},
							},
							[]any{
								alSym("rr"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_acr_count_range",
									alSym("rs"),
									[]any{alSym("+"), alSym("rs"), []any{alSym("if"), []any{alSym("!="), alSym("x64"), 0}, 16, 32}},
									alSym("hb"),
									alSym("hlen"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("x64"), 0},
							[]any{
								alSym("set!"),
								alSym("rr"),
								[]any{
									alSym("+"),
									alSym("rr"),
									[]any{
										alSym("call"),
										"rt_acr_count_range",
										[]any{alSym("+"), alSym("srsp"), 32},
										[]any{alSym("+"), alSym("srsp"), 40},
										alSym("hb"),
										alSym("hlen"),
									},
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("rr"),
							[]any{
								alSym("+"),
								alSym("rr"),
								[]any{
									alSym("call"),
									"rt_acr_count_range",
									[]any{alSym("+"), alSym("tc"), 232},
									[]any{alSym("+"), alSym("tc"), 264},
									alSym("hb"),
									alSym("hlen"),
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("rr"),
							[]any{
								alSym("+"),
								alSym("rr"),
								[]any{
									alSym("call"),
									"rt_acr_count_range",
									[]any{alSym("+"), alSym("tc"), 65480},
									[]any{alSym("+"), alSym("tc"), 65488},
									alSym("hb"),
									alSym("hlen"),
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("rr"),
							[]any{
								alSym("+"),
								alSym("rr"),
								[]any{
									alSym("call"),
									"rt_acr_count_range",
									[]any{alSym("+"), alSym("tc"), 69744},
									[]any{alSym("+"), alSym("tc"), 69800},
									alSym("hb"),
									alSym("hlen"),
								},
							},
						},
						[]any{alSym("call-void"), "rt_acr_wake_stat", 0},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("pairs"), 0},
							[]any{alSym("call-void"), "rt_acr_wake_stat", 1},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("rr"), 0},
							[]any{alSym("call-void"), "rt_acr_wake_stat", 2},
						},
					},
				},
			},
		},
	}
}

// Poll local and peer shards before stealing work; closed actor-only images have no shard deadlines.
// local
func xaAcrRtSchedWorkerPoll() any {
	return []any{
		alSym("impl"),
		[]any{alSym("acr-no-reactor"), []any{alSym("progn")}},
		[]any{
			alSym("portable"),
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
		},
	}
}

// Return Alien-S v2 routines for message delivery, off-stack reaping, worker scheduling loop,
// lazy scheduler startup, green-actor entry/catch, and preemption slow path.
func xaAcrRtSchedRoutines() any {
	return alQuasiquote(alList(alUnquoteSplice(xaAcrRtSchedInitTc()), alUnquoteSplice(xaAcrRtSchedDelivery()), alUnquoteSplice(xaAcrRtSchedHandoff()), alUnquoteSplice(xaAcrRtSchedReap()), alUnquoteSplice(xaAcrRtSchedSlotOom()), alUnquoteSplice(xaAcrRtSchedWorkerLoop()), alUnquoteSplice(xaAcrRtSchedIoAndSim()), alUnquoteSplice(xaAcrRtSchedIoWake()), alUnquoteSplice(xaAcrRtSchedPlatformProbes()), alUnquoteSplice(xaAcrRtSchedVdsoElf()), alUnquoteSplice(xaAcrRtSchedVdsoClock()), alUnquoteSplice(xaAcrRtSchedStartup()), alUnquoteSplice(xaAcrRtSchedActorCatch()), alUnquoteSplice(xaAcrRtSchedActorStart()), alUnquoteSplice(xaAcrRtSchedActorExit()), alUnquoteSplice(xaAcrRtSchedParkDirect()), alUnquoteSplice(xaAcrRtSchedDimg()), alUnquoteSplice(xaAcrRtSchedDimgCodec()), alUnquoteSplice(xaAcrRtSchedDimgStore()), alUnquoteSplice(xaAcrRtSchedDimgRestore()), alUnquoteSplice(xaAcrRtSchedMlane()), alUnquoteSplice(xaAcrRtSchedMlaneDrain()), alUnquoteSplice(xaAcrRtSchedWakeStats())))
}

