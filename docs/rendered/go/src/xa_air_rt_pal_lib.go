// [Alien pure view (go) | 12 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }

// Provide the C ABI version, lifecycle lock, error buffer, and slab cleanup.
// local
func xaAirRtPalLibLifecycleState() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_lib_abi_version",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{alSym("ret"), 1},
		},
		[]any{
			alSym("routine"),
			"rt_lib_lock_acquire",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("lp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_lifecycle_lock"}},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
								[]any{alSym("cas"), alSym("i64"), alSym("lp"), 0, 0, 1},
								[]any{alSym("if"), alSym("ok"), []any{alSym("break")}},
							},
							[]any{alSym("spin-hint")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_lib_lock_release",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_lifecycle_lock"}},
						0,
						0,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_lib_set_init_err",
			[]any{[]any{alSym("src_i"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("dst"), alSym("i64"), []any{alSym("sym-addr"), "rt_lib_init_errbuf"}},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("src_i"), 0},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), 255},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("b"),
											alSym("i8"),
											[]any{
												alSym("load"),
												alSym("i8"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("src_i"), alSym("i")}},
												0,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("zext"), alSym("i64"), alSym("b")}, 0},
										[]any{alSym("break")},
									},
									[]any{
										alSym("store"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dst"), alSym("i")}},
										0,
										alSym("b"),
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dst"), alSym("i")}},
							0,
							[]any{alSym("trunc"), alSym("i8"), 0},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_lib_free_perm_slabs",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cur"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_chunk_head"}},
									0,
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
								[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("cur"), alSym("sz")},
								[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_chunk_head"}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_ptr"}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_end"}},
							0,
							0,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_lib_free_scratch",
			[]any{[]any{alSym("sc"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{alSym("if"), []any{alSym("=="), alSym("sc"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("ns"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sc")}, 0},
					},
					[]any{
						alSym("nsz"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sc")}, 16},
					},
					[]any{
						alSym("os"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sc")}, 24},
					},
					[]any{
						alSym("oe"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sc")}, 32},
					},
					[]any{
						alSym("rb"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sc")}, 48},
					},
					[]any{
						alSym("rcap"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sc")}, 56},
					},
					[]any{
						alSym("nc"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sc"), 2152}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("and"), []any{alSym("!="), alSym("ns"), 0}, []any{alSym(">"), alSym("nsz"), 0}},
					[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("ns"), alSym("nsz")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("os"), 0},
						[]any{alSym("u>"), alSym("oe"), alSym("os")},
					},
					[]any{
						alSym("call-void"),
						"rt_pal_munmap_raw",
						alSym("os"),
						[]any{alSym("-"), alSym("oe"), alSym("os")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("and"), []any{alSym("!="), alSym("rb"), 0}, []any{alSym(">"), alSym("rcap"), 0}},
					[]any{
						alSym("call-void"),
						"rt_pal_munmap_raw",
						alSym("rb"),
						[]any{alSym("shl"), alSym("rcap"), 3},
					},
				},
				[]any{alSym("call-void"), "rt_w2p_poa_drop", []any{alSym("+"), alSym("sc"), 2672}},
				[]any{alSym("if"), []any{alSym("u>"), alSym("nc"), 64}, []any{alSym("set!"), alSym("nc"), 64}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ci"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("ci"), alSym("nc")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("slot"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("+"), alSym("sc"), 2160}, []any{alSym("shl"), alSym("ci"), 3}},
								},
								[]any{
									alSym("ch"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("ch"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0, 0},
									[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("ch"), 16384},
								},
							},
						},
						[]any{alSym("set!"), alSym("ci"), []any{alSym("+"), alSym("ci"), 1}},
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sc")}, 0, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sc")}, 8, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sc")}, 24, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sc")}, 32, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sc")}, 48, 0},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sc")}, 56, 0},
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
			},
		},
	}
}

// Release orphan messages and detach actors during lifecycle transitions.
// local
func xaAirRtPalLibMessagesAndActors() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_lib_release_msgs",
			[]any{[]any{alSym("head"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("cur"), alSym("i64"), alSym("head")},
							[]any{
								alSym("oh"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_orphan_msgs"}},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("and"), []any{alSym("!="), alSym("cur"), 0}, []any{alSym("!="), alSym("cur"), 1}},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("nxt"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
									},
									[]any{
										alSym("fl"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
									},
									[]any{
										alSym("ab"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("fl"), 3746994889972252672}, 0},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("done"), alSym("i64"), 0}},
										[]any{
											alSym("while"),
											[]any{alSym("=="), alSym("done"), 0},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("old"), alSym("i64"), []any{alSym("load-acq"), alSym("i64"), alSym("oh"), 0}}},
												[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0, alSym("old")},
												[]any{
													alSym("let-mv"),
													[]any{[]any{alSym("o2"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
													[]any{alSym("cas"), alSym("i64"), alSym("oh"), 0, alSym("old"), alSym("cur")},
													[]any{alSym("if"), alSym("ok"), []any{alSym("set!"), alSym("done"), 1}},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("ab"), 0},
										[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("cur"), alSym("ab")},
									},
								},
								[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
							},
						},
					},
					[]any{alSym("ret")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_lib_drain_orphans",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("oh"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_orphan_msgs"}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("load-acq"), alSym("i64"), alSym("oh"), 0}, 0},
							[]any{alSym("ret")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("cur"), alSym("i64"), []any{alSym("xchg"), alSym("i64"), alSym("oh"), 0, 0}}},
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
									[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("cur")},
									[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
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
			"rt_lib_free_orphans_raw",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cur"),
								alSym("i64"),
								[]any{
									alSym("xchg"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_orphan_msgs"}},
									0,
									0,
								},
							},
							[]any{
								alSym("nsz"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 4096},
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
									[]any{
										alSym("ab"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("ab"), alSym("nsz")},
									[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("cur"), alSym("ab")},
								},
								[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
							},
						},
					},
					[]any{alSym("ret")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_lib_actor_detach",
			[]any{[]any{alSym("act"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
				[]any{
					alSym("portable"),
					[]any{alSym("if"), []any{alSym("=="), alSym("act"), 0}, []any{alSym("ret")}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ap"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("act")}},
							[]any{
								alSym("lid"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("ap"), 0}, 4294967295},
							},
							[]any{
								alSym("alp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_actor_lock"}},
							},
							[]any{
								alSym("slot"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("sym-addr"), "rt_actor_buckets"},
										[]any{alSym("shl"), []any{alSym("and"), alSym("lid"), 1023}, 3},
									},
								},
							},
							[]any{alSym("mlp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("act"), 48}}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("!="), []any{alSym("xchg"), alSym("i64"), alSym("alp"), 0, 1}, 0},
							[]any{alSym("spin-hint")},
						},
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
						[]any{alSym("store-rel"), alSym("i64"), alSym("alp"), 0, 0},
						[]any{
							alSym("while"),
							[]any{alSym("!="), []any{alSym("xchg"), alSym("i64"), alSym("mlp"), 0, 1}, 0},
							[]any{alSym("spin-hint")},
						},
						[]any{alSym("store-rel"), alSym("i64"), alSym("ap"), 40, 0},
						[]any{alSym("store-rel"), alSym("i64"), alSym("mlp"), 0, 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("stash"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ap"), 24}}},
							[]any{alSym("store"), alSym("i64"), alSym("ap"), 24, 0},
							[]any{alSym("call-void"), "rt_lib_release_msgs", alSym("stash")},
						},
						[]any{
							alSym("call-void"),
							"rt_lib_release_msgs",
							[]any{alSym("xchg"), alSym("i64"), alSym("ap"), 16, 1},
						},
					},
					[]any{alSym("ret")},
				},
			},
		},
	}
}

// Allocate, initialize, and destroy library thread contexts.
// local
func xaAirRtPalLibThreadContexts() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_lib_tc_free",
			[]any{[]any{alSym("tc"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{alSym("if"), []any{alSym("=="), alSym("tc"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 70048}},
						0,
					},
					0,
				},
				[]any{
					alSym("progn"),
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 70048}},
						0,
						0,
					},
					[]any{alSym("call-void"), "rt_lib_err_active_add", -1},
				},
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
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 264}},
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
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 40},
							0,
						},
					},
					[]any{alSym("call-void"), "rt_lib_actor_detach", alSym("act")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 264}},
					0,
					0,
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
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 70064}},
							0,
						},
					},
				},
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
							[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("cur"), alSym("sz")},
						},
						[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
					},
				},
			},
			[]any{alSym("call-void"), "rt_w2p_sbin_release_all_tc", alSym("tc"), 1},
			[]any{alSym("call-void"), "rt_w1s_fut_weak_release_all", alSym("tc"), 1},
			[]any{
				alSym("call-void"),
				"rt_lib_free_scratch",
				[]any{
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69640}},
					0,
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("rb"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 120}},
							0,
						},
					},
					[]any{
						alSym("rcap"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 136}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("and"), []any{alSym("!="), alSym("rb"), 0}, []any{alSym(">"), alSym("rcap"), 0}},
					[]any{
						alSym("call-void"),
						"rt_pal_munmap_raw",
						alSym("rb"),
						[]any{alSym("shl"), alSym("rcap"), 3},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("os"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 40}},
							0,
						},
					},
					[]any{
						alSym("oe"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 48}},
							0,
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
						alSym("call-void"),
						"rt_pal_munmap_raw",
						alSym("os"),
						[]any{alSym("-"), alSym("oe"), alSym("os")},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("as"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 64}},
							0,
						},
					},
					[]any{
						alSym("ae"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 72}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("as"), 0},
						[]any{alSym("u>"), alSym("ae"), alSym("as")},
					},
					[]any{
						alSym("call-void"),
						"rt_pal_munmap_raw",
						alSym("as"),
						[]any{alSym("-"), alSym("ae"), alSym("as")},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("ns"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 16}},
							0,
						},
					},
					[]any{
						alSym("ne"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 24}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("ns"), 0},
						[]any{alSym("u>"), alSym("ne"), alSym("ns")},
					},
					[]any{
						alSym("call-void"),
						"rt_pal_munmap_raw",
						alSym("ns"),
						[]any{alSym("-"), alSym("ne"), alSym("ns")},
					},
				},
			},
			[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("tc"), 131072},
		},
		[]any{
			alSym("routine"),
			"rt_lib_tc_destroy",
			[]any{[]any{alSym("tc"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
				[]any{
					alSym("portable"),
					[]any{alSym("if"), []any{alSym("=="), alSym("tc"), 0}, []any{alSym("ret")}},
					[]any{alSym("call-void"), "rt_lib_tc_free", alSym("tc")},
					[]any{alSym("call-void"), "rt_lib_lock_acquire"},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("cp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_tc_count"}},
							},
							[]any{alSym("c"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("c"), 0},
							[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, []any{alSym("-"), alSym("c"), 1}},
						},
					},
					[]any{alSym("call-void"), "rt_lib_lock_release"},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_lib_alloc_tc_raw",
			[]any{[]any{alSym("non_main"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("call"), "rt_pal_mmap_anon_raw", 131072}}},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<="), alSym("tc"), 0}, []any{alSym("u>"), alSym("tc"), -4096}},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("nur"), alSym("i64"), []any{alSym("call"), "rt_pal_mmap_anon_raw", 4194304}}},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<="), alSym("nur"), 0}, []any{alSym("u>"), alSym("nur"), -4096}},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("tc"), 131072},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tc")}, 0, alSym("tc")},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 16}},
						0,
						alSym("nur"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 24}},
						0,
						[]any{alSym("+"), alSym("nur"), 4194304},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 32}},
						0,
						4194304,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 80}},
						0,
						4194304,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 272}},
						0,
						alSym("non_main"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 320}},
						0,
						3,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 70016}},
						0,
						alSym("nur"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 70024}},
						0,
						[]any{alSym("+"), alSym("nur"), 4194304},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("slim"), alSym("i64"), []any{alSym("call"), "rt_pal_stack_limit_raw"}}},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 504}},
							0,
							alSym("slim"),
						},
					},
					[]any{alSym("ret"), alSym("tc")},
				},
			},
		},
		[]any{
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
			[]any{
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
					alSym("store-rel"),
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
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_argc"}},
					0,
					alSym("argc"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_argv"}},
					0,
					alSym("argv"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_hash_seed"}},
					0,
					-7046029254386353131,
				},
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
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_val_empty_str"}},
					0,
					[]any{alSym("+"), []any{alSym("sym-addr"), "rt_str_empty"}, 2},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("tv"),
							alSym("val"),
							[]any{
								alSym("call"),
								"rt_intern_buf",
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sym_t"}}, 2},
									16,
								},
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
				[]any{alSym("tc-store"), alSym("ffi-saved-hp"), []any{alSym("hp-get")}},
				[]any{alSym("tc-store"), alSym("ffi-saved-hl"), []any{alSym("hl-get")}},
				[]any{alSym("tc-store"), alSym("ffi-tramp-prev"), 1},
			},
		},
	}
}

// Initialize shared globals and roll back partial library initialization.
// local
func xaAirRtPalLibInitAndRollback() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_lib_init_globals_on_tc",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_hash_seed"}},
				0,
				-7046029254386353131,
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tab"), alSym("i64"), []any{alSym("call"), "rt_pal_mmap_anon_raw", 135168}}},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<="), alSym("tab"), 0}, []any{alSym("u>"), alSym("tab"), -4096}},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret")}},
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
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_val_empty_str"}},
				0,
				[]any{alSym("+"), []any{alSym("sym-addr"), "rt_str_empty"}, 2},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("tv"),
						alSym("val"),
						[]any{
							alSym("call"),
							"rt_intern_buf",
							[]any{
								alSym("+"),
								[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sym_t"}}, 2},
								16,
							},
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
			[]any{alSym("call-void"), "xa_init_program"},
			[]any{alSym("call-void"), "rt_freeze_const_globals"},
		},
		[]any{
			alSym("routine"),
			"rt_lib_release_globals",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sb"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("sb"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_buckets"}},
									0,
									0,
								},
								[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("sb"), 135168},
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_ffi_state_root"}},
						0,
						7,
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_const_frozen"}},
						0,
						0,
					},
					[]any{alSym("call-void"), "rt_lib_free_orphans_raw"},
					[]any{alSym("call-void"), "rt_lib_free_perm_slabs"},
					[]any{alSym("call-void"), "rt_pal_futex_table_destroy"},
					[]any{alSym("ret")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_lib_init_rollback",
			[]any{[]any{alSym("itc"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret"), -1}},
				[]any{alSym("acr-lib"), []any{alSym("tailcall"), "rt_acr_lib_init_rollback", alSym("itc")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("src"), alSym("i64"), []any{alSym("call"), "rt_lib_stop_threads"}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("itc"), 0},
							[]any{alSym("call-void"), "rt_lib_tc_free", alSym("itc")},
						},
						[]any{alSym("if"), []any{alSym("!="), alSym("src"), 0}, []any{alSym("ret"), -3}},
						[]any{alSym("call-void"), "rt_lib_release_globals"},
						[]any{alSym("ret"), -1},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_lib_do_init",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret"), -1}},
				[]any{
					alSym("portable"),
					[]any{alSym("call-void"), "rt_pal_init_fsgsbase"},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("frc"), alSym("i64"), []any{alSym("call"), "rt_pal_futex_table_init"}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("frc"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("call-void"),
									"rt_lib_set_init_err",
									[]any{
										alSym("+"),
										[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lib_init_fail"}}, 2},
										16,
									},
								},
								[]any{alSym("ret"), -1},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("itc"), alSym("i64"), []any{alSym("call"), "rt_lib_alloc_tc_raw", 1}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("itc"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_pal_futex_table_destroy"},
								[]any{
									alSym("call-void"),
									"rt_lib_set_init_err",
									[]any{
										alSym("+"),
										[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lib_init_fail"}}, 2},
										16,
									},
								},
								[]any{alSym("ret"), -1},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("irc"), alSym("i64"), []any{alSym("call"), "rt_lib_run_init_on_tc", alSym("itc")}}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("irc"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i8"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("itc"), 65536}},
													0,
												},
											},
											0,
										},
										[]any{alSym("call-void"), "rt_lib_set_init_err", []any{alSym("+"), alSym("itc"), 65536}},
										[]any{
											alSym("call-void"),
											"rt_lib_set_init_err",
											[]any{
												alSym("+"),
												[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lib_init_fail"}}, 2},
												16,
											},
										},
									},
									[]any{alSym("ret"), []any{alSym("call"), "rt_lib_init_rollback", alSym("itc")}},
								},
							},
						},
						[]any{alSym("call-void"), "rt_lib_tc_free", alSym("itc")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("krc"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{
											alSym("call-ext-raw"),
											"pthread_key_create",
											0,
											[]any{alSym("sym-addr"), "rt_lib_tc_key"},
											[]any{alSym("sym-addr"), "rt_lib_tc_destroy"},
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("krc"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("call-void"),
									"rt_lib_set_init_err",
									[]any{
										alSym("+"),
										[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lib_init_fail"}}, 2},
										16,
									},
								},
								[]any{alSym("ret"), []any{alSym("call"), "rt_lib_init_rollback", 0}},
							},
						},
					},
					[]any{alSym("ret"), 0},
				},
			},
		},
	}
}

// Serialize initialization and attach caller threads to the library runtime.
// local
func xaAirRtPalLibInitAndAttach() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_lib_ensure_init",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret"), -1}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("spins"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{alSym("call-void"), "rt_lib_lock_acquire"},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("st"),
										alSym("i64"),
										[]any{
											alSym("load-acq"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("st"), 1},
									[]any{alSym("progn"), []any{alSym("call-void"), "rt_lib_lock_release"}, []any{alSym("ret"), 0}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("st"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_owner"}},
											0,
											[]any{alSym("call-ext-raw"), "pthread_self", 0},
										},
										[]any{
											alSym("store-rel"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
											0,
											2,
										},
										[]any{alSym("call-void"), "rt_lib_lock_release"},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("rc"), alSym("i64"), []any{alSym("call"), "rt_lib_do_init"}}},
											[]any{alSym("call-void"), "rt_lib_lock_acquire"},
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_owner"}},
												0,
												0,
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("rc"), 0},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store-rel"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_const_frozen"}},
														0,
														1,
													},
													[]any{
														alSym("store-rel"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_multicore_active"}},
														0,
														1,
													},
													[]any{
														alSym("store"),
														alSym("i8"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_errbuf"}},
														0,
														[]any{alSym("trunc"), alSym("i8"), 0},
													},
													[]any{
														alSym("store-rel"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
														0,
														1,
													},
												},
												[]any{
													alSym("store-rel"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
													0,
													alSym("rc"),
												},
											},
											[]any{alSym("call-void"), "rt_lib_lock_release"},
											[]any{alSym("ret"), []any{alSym("if"), []any{alSym("=="), alSym("rc"), 0}, 0, -1}},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("st"), 2},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_owner"}},
													0,
												},
												[]any{alSym("call-ext-raw"), "pthread_self", 0},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("call-void"),
													"rt_lib_set_init_err",
													[]any{
														alSym("+"),
														[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lib_init_reent"}}, 2},
														16,
													},
												},
												[]any{alSym("call-void"), "rt_lib_lock_release"},
												[]any{alSym("ret"), -1},
											},
										},
										[]any{alSym("call-void"), "rt_lib_lock_release"},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("spins"), 64},
											[]any{alSym("spin-hint")},
											[]any{alSym("call-void"), "rt_pal_sched_yield_raw"},
										},
										[]any{alSym("set!"), alSym("spins"), []any{alSym("+"), alSym("spins"), 1}},
										[]any{alSym("continue")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("=="), alSym("st"), -2}, []any{alSym("=="), alSym("st"), 3}},
									[]any{
										alSym("call-void"),
										"rt_lib_set_init_err",
										[]any{
											alSym("+"),
											[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lib_shutdown_msg"}}, 2},
											16,
										},
									},
								},
								[]any{alSym("call-void"), "rt_lib_lock_release"},
								[]any{alSym("ret"), -1},
							},
						},
						[]any{alSym("ret"), -1},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_lib_init",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{alSym("tailcall"), "rt_lib_ensure_init"},
		},
		[]any{
			alSym("routine"),
			"rt_lib_attach_tc",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret"), 0}},
				[]any{
					alSym("portable"),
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
							1,
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("key"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_tc_key"}},
										0,
									},
								},
								[]any{
									alSym("tc"),
									alSym("i64"),
									[]any{alSym("call-ext-raw"), "pthread_getspecific", 0, alSym("key")},
								},
							},
							[]any{alSym("if"), []any{alSym("!="), alSym("tc"), 0}, []any{alSym("ret"), alSym("tc")}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("call"), "rt_lib_ensure_init"}, 0},
						[]any{alSym("ret"), 0},
					},
					[]any{alSym("call-void"), "rt_lib_lock_acquire"},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
								0,
							},
							1,
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("call-void"),
								"rt_lib_set_init_err",
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lib_stopping_msg"}}, 2},
									16,
								},
							},
							[]any{alSym("call-void"), "rt_lib_lock_release"},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("key"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_tc_key"}},
									0,
								},
							},
							[]any{
								alSym("tc0"),
								alSym("i64"),
								[]any{alSym("call-ext-raw"), "pthread_getspecific", 0, alSym("key")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("tc0"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_lib_lock_release"},
								[]any{alSym("ret"), alSym("tc0")},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("call"), "rt_lib_alloc_tc_raw", 1}}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("tc"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("call-void"),
										"rt_lib_set_init_err",
										[]any{
											alSym("+"),
											[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lib_attach_fail"}}, 2},
											16,
										},
									},
									[]any{alSym("call-void"), "rt_lib_lock_release"},
									[]any{alSym("ret"), 0},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("src"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("call-ext-raw"), "pthread_setspecific", 0, alSym("key"), alSym("tc")},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("src"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_lib_tc_free", alSym("tc")},
										[]any{
											alSym("call-void"),
											"rt_lib_set_init_err",
											[]any{
												alSym("+"),
												[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lib_attach_fail"}}, 2},
												16,
											},
										},
										[]any{alSym("call-void"), "rt_lib_lock_release"},
										[]any{alSym("ret"), 0},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("cp"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_tc_count"}},
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("cp"),
									0,
									[]any{alSym("+"), []any{alSym("load"), alSym("i64"), alSym("cp"), 0}, 1},
								},
							},
							[]any{alSym("call-void"), "rt_lib_lock_release"},
							[]any{alSym("ret"), alSym("tc")},
						},
					},
				},
			},
		},
	}
}

// Detach thread contexts and maintain thread stop bookkeeping.
// local
func xaAirRtPalLibDetachAndStopCheck() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_lib_thread_detach",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret"), 0}},
				[]any{
					alSym("portable"),
					[]any{alSym("call-void"), "rt_lib_lock_acquire"},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
								0,
							},
							1,
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_lib_lock_release"}, []any{alSym("ret"), 0}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("key"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_tc_key"}},
									0,
								},
							},
							[]any{
								alSym("tc"),
								alSym("i64"),
								[]any{alSym("call-ext-raw"), "pthread_getspecific", 0, alSym("key")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("tc"), 0},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_lib_lock_release"}, []any{alSym("ret"), 0}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 70040}},
										0,
									},
									0,
								},
								[]any{
									alSym("!="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 70072}},
										0,
									},
									0,
								},
							},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_lib_lock_release"}, []any{alSym("ret"), -1}},
						},
						[]any{
							alSym("let"),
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
											[]any{alSym("call-ext-raw"), "pthread_setspecific", 0, alSym("key"), 0},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("rc"), 0},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_lib_lock_release"}, []any{alSym("ret"), -1}},
							},
						},
						[]any{alSym("call-void"), "rt_lib_lock_release"},
						[]any{alSym("call-void"), "rt_lib_tc_free", alSym("tc")},
						[]any{alSym("call-void"), "rt_lib_lock_acquire"},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("cp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_tc_count"}},
								},
								[]any{alSym("c"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 0}},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("c"), 0},
								[]any{alSym("store"), alSym("i64"), alSym("cp"), 0, []any{alSym("-"), alSym("c"), 1}},
							},
						},
						[]any{alSym("call-void"), "rt_lib_lock_release"},
						[]any{alSym("ret"), 0},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sched_yield_raw",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("apple"), []any{alSym("call-ext-raw-void"), "sched_yield", 0}},
				[]any{alSym("portable"), []any{alSym("sys-void"), alSym("sched_yield")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_lib_thr_key_set",
			[]any{[]any{alSym("tc"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
				[]any{
					alSym("linux"),
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 70072}},
						0,
						1,
					},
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
							1,
						},
						[]any{
							alSym("call-ext-raw-void"),
							"pthread_setspecific",
							0,
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_tc_key"}},
								0,
							},
							alSym("tc"),
						},
					},
					[]any{alSym("ret")},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_lib_thr_key_clear",
			[]any{[]any{alSym("tc"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
				[]any{
					alSym("linux"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("st"),
								alSym("i64"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("st"), 1}, []any{alSym("=="), alSym("st"), 3}},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("key"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_tc_key"}},
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("call-ext-raw"), "pthread_getspecific", 0, alSym("key")},
										alSym("tc"),
									},
									[]any{alSym("call-ext-raw-void"), "pthread_setspecific", 0, alSym("key"), 0},
								},
							},
						},
					},
					[]any{alSym("ret")},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_lib_stop_check",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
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
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_lib_stopping_msg"}},
					},
					[]any{alSym("ret")},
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
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_lib_stopping_msg"}},
					},
					[]any{alSym("ret")},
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
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_lib_stopping_msg"}},
					},
					[]any{alSym("ret")},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
	}
}

// Wake actors and evict pending handshakes during shutdown.
// local
func xaAirRtPalLibWakeAndEvict() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_lib_wake_actors",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
				[]any{
					alSym("linux"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("alp"), alSym("i64"), []any{alSym("sym-addr"), "rt_actor_lock"}},
							[]any{alSym("bkts"), alSym("i64"), []any{alSym("sym-addr"), "rt_actor_buckets"}},
							[]any{alSym("b"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{
								alSym("!="),
								[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("alp")}, 0, 1},
								0,
							},
							[]any{alSym("spin-hint")},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("b"), 1024},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("cur"),
										alSym("i64"),
										[]any{
											alSym("load-acq"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bkts"), []any{alSym("shl"), alSym("b"), 3}}},
											0,
										},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("!="), alSym("cur"), 0},
									[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 32, 2},
									[]any{
										alSym("sys-void"),
										alSym("futex"),
										[]any{alSym("+"), alSym("cur"), 32},
										129,
										2147483647,
										0,
										0,
										0,
									},
									[]any{
										alSym("set!"),
										alSym("cur"),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
									},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), 1}},
						},
						[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("alp")}, 0, 0},
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("android"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("alp"), alSym("i64"), []any{alSym("sym-addr"), "rt_actor_lock"}},
							[]any{alSym("bkts"), alSym("i64"), []any{alSym("sym-addr"), "rt_actor_buckets"}},
							[]any{alSym("b"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{
								alSym("!="),
								[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("alp")}, 0, 1},
								0,
							},
							[]any{alSym("spin-hint")},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("b"), 1024},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("cur"),
										alSym("i64"),
										[]any{
											alSym("load-acq"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bkts"), []any{alSym("shl"), alSym("b"), 3}}},
											0,
										},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("!="), alSym("cur"), 0},
									[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 32, 2},
									[]any{
										alSym("sys-void"),
										alSym("futex"),
										[]any{alSym("+"), alSym("cur"), 32},
										129,
										2147483647,
										0,
										0,
										0,
									},
									[]any{
										alSym("set!"),
										alSym("cur"),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
									},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), 1}},
						},
						[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("alp")}, 0, 0},
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("alp"), alSym("i64"), []any{alSym("sym-addr"), "rt_actor_lock"}},
							[]any{alSym("bkts"), alSym("i64"), []any{alSym("sym-addr"), "rt_actor_buckets"}},
							[]any{alSym("b"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{
								alSym("!="),
								[]any{alSym("xchg"), alSym("i64"), []any{alSym("i64->ptr"), alSym("alp")}, 0, 1},
								0,
							},
							[]any{alSym("spin-hint")},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("b"), 1024},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("cur"),
										alSym("i64"),
										[]any{
											alSym("load-acq"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bkts"), []any{alSym("shl"), alSym("b"), 3}}},
											0,
										},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("!="), alSym("cur"), 0},
									[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 32, 2},
									[]any{alSym("call-void"), "rt_pal_futex_wake", []any{alSym("+"), alSym("cur"), 32}, 2147483647},
									[]any{
										alSym("set!"),
										alSym("cur"),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
									},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), 1}},
						},
						[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("alp")}, 0, 0},
					},
					[]any{alSym("ret")},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_lib_evict_handshakes",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
				[]any{
					alSym("linux"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("slots"), alSym("i64"), []any{alSym("sym-addr"), "rt_hs_slots"}},
							[]any{alSym("e_bit"), alSym("i64"), []any{alSym("shl"), 1, 40}},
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
										alSym("i64"),
										[]any{alSym("+"), alSym("slots"), []any{alSym("shl"), alSym("i"), 3}},
									},
									[]any{
										alSym("cur"),
										alSym("i64"),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
									},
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
											[]any{alSym("i64->ptr"), alSym("sp")},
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
													[]any{alSym("i64->ptr"), alSym("sp")},
													0,
													[]any{alSym("or"), alSym("cur"), []any{alSym("shl"), 1, 41}},
												},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("android"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("slots"), alSym("i64"), []any{alSym("sym-addr"), "rt_hs_slots"}},
							[]any{alSym("e_bit"), alSym("i64"), []any{alSym("shl"), 1, 40}},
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
										alSym("i64"),
										[]any{alSym("+"), alSym("slots"), []any{alSym("shl"), alSym("i"), 3}},
									},
									[]any{
										alSym("cur"),
										alSym("i64"),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
									},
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
											[]any{alSym("i64->ptr"), alSym("sp")},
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
													[]any{alSym("i64->ptr"), alSym("sp")},
													0,
													[]any{alSym("or"), alSym("cur"), []any{alSym("shl"), 1, 41}},
												},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("slots"), alSym("i64"), []any{alSym("sym-addr"), "rt_hs_slots"}},
							[]any{alSym("e_bit"), alSym("i64"), []any{alSym("shl"), 1, 40}},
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
										alSym("i64"),
										[]any{alSym("+"), alSym("slots"), []any{alSym("shl"), alSym("i"), 3}},
									},
									[]any{
										alSym("cur"),
										alSym("i64"),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sp")}, 0},
									},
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
											[]any{alSym("i64->ptr"), alSym("sp")},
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
													[]any{alSym("i64->ptr"), alSym("sp")},
													0,
													[]any{alSym("or"), alSym("cur"), []any{alSym("shl"), 1, 41}},
												},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret")},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
	}
}

// Reap actors and release message slab and transfer block storage.
// local
func xaAirRtPalLibReapAndFree() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_lib_reap_all",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
				[]any{
					alSym("linux"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("lk"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_dead_thr_lock"}},
							},
							[]any{
								alSym("hd"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_dead_thr_head"}},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("!="), []any{alSym("xchg"), alSym("i64"), alSym("lk"), 0, 1}, 0},
							[]any{alSym("spin-hint")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("cur"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("hd"), 0}}},
							[]any{alSym("store"), alSym("i64"), alSym("hd"), 0, 0},
							[]any{alSym("store-rel"), alSym("i64"), alSym("lk"), 0, 0},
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
										[]any{
											alSym("h"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
										},
									},
									[]any{alSym("call-void"), "rt_pal_thread_join", alSym("h")},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("tc"), 0},
										[]any{alSym("call-void"), "rt_lib_tc_free", alSym("tc")},
									},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym("!="), alSym("sb"), 0}, []any{alSym(">"), alSym("ssz"), 0}},
										[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("sb"), alSym("ssz")},
									},
									[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
								},
							},
						},
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("lk"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_dead_thr_lock"}},
							},
							[]any{
								alSym("hd"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_dead_thr_head"}},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("!="), []any{alSym("xchg"), alSym("i64"), alSym("lk"), 0, 1}, 0},
							[]any{alSym("spin-hint")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("cur"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("hd"), 0}}},
							[]any{alSym("store"), alSym("i64"), alSym("hd"), 0, 0},
							[]any{alSym("store-rel"), alSym("i64"), alSym("lk"), 0, 0},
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
										[]any{
											alSym("h"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
										},
									},
									[]any{alSym("call-void"), "rt_pal_thread_join", alSym("h")},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym(">="), alSym("h"), 0}, []any{alSym("!="), alSym("tc"), 0}},
										[]any{
											alSym("while"),
											[]any{
												alSym("=="),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 192}},
													0,
												},
												0,
											},
											[]any{alSym("call-void"), "rt_pal_sched_yield_raw"},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("tc"), 0},
										[]any{alSym("call-void"), "rt_lib_tc_free", alSym("tc")},
									},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym("!="), alSym("sb"), 0}, []any{alSym(">"), alSym("ssz"), 0}},
										[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("sb"), alSym("ssz")},
									},
									[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
								},
							},
						},
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("android"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("lk"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_dead_thr_lock"}},
							},
							[]any{
								alSym("hd"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_dead_thr_head"}},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("!="), []any{alSym("xchg"), alSym("i64"), alSym("lk"), 0, 1}, 0},
							[]any{alSym("spin-hint")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("cur"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("hd"), 0}}},
							[]any{alSym("store"), alSym("i64"), alSym("hd"), 0, 0},
							[]any{alSym("store-rel"), alSym("i64"), alSym("lk"), 0, 0},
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
										[]any{
											alSym("h"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 24},
										},
									},
									[]any{alSym("call-void"), "rt_pal_thread_join", alSym("h")},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym(">="), alSym("h"), 0}, []any{alSym("!="), alSym("tc"), 0}},
										[]any{
											alSym("while"),
											[]any{
												alSym("=="),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 192}},
													0,
												},
												0,
											},
											[]any{alSym("call-void"), "rt_pal_sched_yield_raw"},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("tc"), 0},
										[]any{alSym("call-void"), "rt_lib_tc_free", alSym("tc")},
									},
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym("!="), alSym("sb"), 0}, []any{alSym(">"), alSym("ssz"), 0}},
										[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("sb"), alSym("ssz")},
									},
									[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
								},
							},
						},
					},
					[]any{alSym("ret")},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_lib_free_msg_slabs",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("hd"), alSym("i64"), []any{alSym("sym-addr"), "rt_msg_slab_head"}},
					[]any{
						alSym("nsz"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 4096},
					},
					[]any{alSym("cur"), alSym("i64"), 0},
				},
				[]any{
					alSym("set!"),
					alSym("cur"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0, 0},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_msg_slab_cnt"}},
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
			"rt_lib_free_xf_blks",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cls"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("cls"), 5},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("hd"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("sym-addr"), "rt_xf_blk_head"},
									[]any{alSym("shl"), alSym("cls"), 3},
								},
							},
							[]any{
								alSym("bytes"),
								alSym("i64"),
								[]any{alSym("shl"), 65536, []any{alSym("shl"), alSym("cls"), 1}},
							},
							[]any{
								alSym("cur"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0},
							},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0, 0},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{
								alSym("i64->ptr"),
								[]any{
									alSym("+"),
									[]any{alSym("sym-addr"), "rt_xf_blk_cnt"},
									[]any{alSym("shl"), alSym("cls"), 3},
								},
							},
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
								},
								[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("cur"), alSym("bytes")},
								[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
							},
						},
					},
					[]any{alSym("set!"), alSym("cls"), []any{alSym("+"), alSym("cls"), 1}},
				},
				[]any{alSym("ret")},
			},
		},
	}
}

// Stop and drain library pool workers before teardown.
// local
func xaAirRtPalLibStopPool() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_lib_stop_pool",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
				[]any{
					alSym("linux"),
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
								[]any{alSym("tab"), alSym("i64"), []any{alSym("sym-addr"), "rt_lib_pool_thr"}},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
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
								2147483647,
								0,
								0,
								0,
							},
							[]any{alSym("if"), []any{alSym(">"), alSym("nw"), 8}, []any{alSym("set!"), alSym("nw"), 8}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("nw")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("ep"),
											alSym("i64"),
											[]any{alSym("+"), alSym("tab"), []any{alSym("shl"), alSym("i"), 4}},
										},
										[]any{
											alSym("h"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 0},
										},
										[]any{
											alSym("tc"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 8},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("h"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_pal_thread_join", alSym("h")},
											[]any{alSym("call-void"), "rt_lib_tc_free", alSym("tc")},
											[]any{alSym("call-void"), "rt_pal_munmap_raw", []any{alSym("-"), alSym("tc"), 2097152}, 2097152},
										},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 0, 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 8, 0},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
								0,
								0,
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
								0,
								0,
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
								0,
								0,
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sc"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_scratch"}},
									0,
								},
							},
						},
						[]any{alSym("call-void"), "rt_lib_free_scratch", alSym("sc")},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_scratch"}},
							0,
							0,
						},
					},
					[]any{alSym("call-void"), "rt_lib_free_msg_slabs"},
					[]any{alSym("call-void"), "rt_lib_free_xf_blks"},
					[]any{alSym("ret")},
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
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
								0,
							},
							0,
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
								[]any{alSym("tab"), alSym("i64"), []any{alSym("sym-addr"), "rt_lib_pool_thr"}},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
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
								alSym("call-void"),
								"rt_pal_futex_wake",
								[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
								2147483647,
							},
							[]any{alSym("if"), []any{alSym(">"), alSym("nw"), 8}, []any{alSym("set!"), alSym("nw"), 8}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("nw")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("ep"),
											alSym("i64"),
											[]any{alSym("+"), alSym("tab"), []any{alSym("shl"), alSym("i"), 4}},
										},
										[]any{
											alSym("h"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 0},
										},
										[]any{
											alSym("tc"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 8},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("h"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_pal_thread_join", alSym("h")},
											[]any{alSym("call-void"), "rt_lib_tc_free", alSym("tc")},
											[]any{alSym("call-void"), "rt_pal_munmap_raw", []any{alSym("-"), alSym("tc"), 2097152}, 2097152},
										},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 0, 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 8, 0},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
								0,
								0,
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
								0,
								0,
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
								0,
								0,
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sc"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_scratch"}},
									0,
								},
							},
						},
						[]any{alSym("call-void"), "rt_lib_free_scratch", alSym("sc")},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_scratch"}},
							0,
							0,
						},
					},
					[]any{alSym("call-void"), "rt_lib_free_msg_slabs"},
					[]any{alSym("call-void"), "rt_lib_free_xf_blks"},
					[]any{alSym("ret")},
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
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
								0,
							},
							0,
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
								[]any{alSym("tab"), alSym("i64"), []any{alSym("sym-addr"), "rt_lib_pool_thr"}},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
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
								2147483647,
								0,
								0,
								0,
							},
							[]any{alSym("if"), []any{alSym(">"), alSym("nw"), 8}, []any{alSym("set!"), alSym("nw"), 8}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("nw")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("ep"),
											alSym("i64"),
											[]any{alSym("+"), alSym("tab"), []any{alSym("shl"), alSym("i"), 4}},
										},
										[]any{
											alSym("h"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 0},
										},
										[]any{
											alSym("tc"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 8},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("h"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_pal_thread_join", alSym("h")},
											[]any{alSym("call-void"), "rt_lib_tc_free", alSym("tc")},
											[]any{alSym("call-void"), "rt_pal_munmap_raw", []any{alSym("-"), alSym("tc"), 2097152}, 2097152},
										},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 0, 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ep")}, 8, 0},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
								0,
								0,
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
								0,
								0,
							},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
								0,
								0,
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sc"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_scratch"}},
									0,
								},
							},
						},
						[]any{alSym("call-void"), "rt_lib_free_scratch", alSym("sc")},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_scratch"}},
							0,
							0,
						},
					},
					[]any{alSym("call-void"), "rt_lib_free_msg_slabs"},
					[]any{alSym("call-void"), "rt_lib_free_xf_blks"},
					[]any{alSym("ret")},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
	}
}

// Stop and join library actor threads before teardown.
// local
func xaAirRtPalLibStopThreads() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_lib_stop_threads",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret"), 0}},
				[]any{
					alSym("linux"),
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
						0,
						1,
					},
					[]any{alSym("call-void"), "rt_lib_wake_actors"},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("lfd"),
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
							[]any{alSym(">="), alSym("lfd"), 0},
							[]any{alSym("sys-void"), alSym("shutdown"), alSym("lfd"), 2},
						},
					},
					[]any{alSym("call-void"), "rt_lib_evict_handshakes"},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("waited"), alSym("i64"), 0},
							[]any{alSym("ts"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts")}, 0, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts")}, 8, 1000000},
						[]any{
							alSym("while"),
							[]any{
								alSym("!="),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_thr_live"}},
									0,
								},
								0,
							},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("waited"), 5000},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store-rel"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
										0,
										0,
									},
									[]any{alSym("ret"), -1},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("waited"), 63}, 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_lib_wake_actors"},
									[]any{alSym("call-void"), "rt_lib_evict_handshakes"},
								},
							},
							[]any{alSym("sys-void"), alSym("nanosleep"), alSym("ts"), 0},
							[]any{alSym("set!"), alSym("waited"), []any{alSym("+"), alSym("waited"), 1}},
						},
					},
					[]any{alSym("call-void"), "rt_lib_reap_all"},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("lfd2"),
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
							[]any{alSym(">="), alSym("lfd2"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_fd"}},
									0,
									-1,
								},
								[]any{alSym("sys-void"), alSym("close"), alSym("lfd2")},
							},
						},
					},
					[]any{alSym("call-void"), "rt_lib_stop_pool"},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
						0,
						0,
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("apple"),
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
						0,
						1,
					},
					[]any{alSym("call-void"), "rt_lib_wake_actors"},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("lfd"),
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
							[]any{alSym(">="), alSym("lfd"), 0},
							[]any{alSym("sys-void"), alSym("shutdown"), alSym("lfd"), 2},
						},
					},
					[]any{alSym("call-void"), "rt_lib_evict_handshakes"},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("waited"), alSym("i64"), 0},
							[]any{alSym("ts"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts")}, 0, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts")}, 8, 1000000},
						[]any{
							alSym("while"),
							[]any{
								alSym("!="),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_thr_live"}},
									0,
								},
								0,
							},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("waited"), 5000},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store-rel"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
										0,
										0,
									},
									[]any{alSym("ret"), -1},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("waited"), 63}, 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_lib_wake_actors"},
									[]any{alSym("call-void"), "rt_lib_evict_handshakes"},
								},
							},
							[]any{alSym("sys-void"), alSym("nanosleep"), alSym("ts"), 0},
							[]any{alSym("set!"), alSym("waited"), []any{alSym("+"), alSym("waited"), 1}},
						},
					},
					[]any{alSym("call-void"), "rt_lib_reap_all"},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("lfd2"),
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
							[]any{alSym(">="), alSym("lfd2"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_fd"}},
									0,
									-1,
								},
								[]any{alSym("sys-void"), alSym("close"), alSym("lfd2")},
							},
						},
					},
					[]any{alSym("call-void"), "rt_lib_stop_pool"},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
						0,
						0,
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("android"),
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
						0,
						1,
					},
					[]any{alSym("call-void"), "rt_lib_wake_actors"},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("lfd"),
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
							[]any{alSym(">="), alSym("lfd"), 0},
							[]any{alSym("sys-void"), alSym("shutdown"), alSym("lfd"), 2},
						},
					},
					[]any{alSym("call-void"), "rt_lib_evict_handshakes"},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("waited"), alSym("i64"), 0},
							[]any{alSym("ts"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts")}, 0, 0},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ts")}, 8, 1000000},
						[]any{
							alSym("while"),
							[]any{
								alSym("!="),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_thr_live"}},
									0,
								},
								0,
							},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("waited"), 5000},
								[]any{
									alSym("progn"),
									[]any{
										alSym("store-rel"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
										0,
										0,
									},
									[]any{alSym("ret"), -1},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("waited"), 63}, 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_lib_wake_actors"},
									[]any{alSym("call-void"), "rt_lib_evict_handshakes"},
								},
							},
							[]any{alSym("sys-void"), alSym("nanosleep"), alSym("ts"), 0},
							[]any{alSym("set!"), alSym("waited"), []any{alSym("+"), alSym("waited"), 1}},
						},
					},
					[]any{alSym("call-void"), "rt_lib_reap_all"},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("lfd2"),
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
							[]any{alSym(">="), alSym("lfd2"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_listen_fd"}},
									0,
									-1,
								},
								[]any{alSym("sys-void"), alSym("close"), alSym("lfd2")},
							},
						},
					},
					[]any{alSym("call-void"), "rt_lib_stop_pool"},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_stopping"}},
						0,
						0,
					},
					[]any{alSym("ret"), 0},
				},
				[]any{alSym("portable"), []any{alSym("ret"), 0}},
			},
		},
	}
}

// Finish library shutdown and retrieve the current error string.
// local
func xaAirRtPalLibShutdownAndError() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_lib_shutdown",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret"), 0}},
				[]any{
					alSym("portable"),
					[]any{alSym("call-void"), "rt_lib_lock_acquire"},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("st"),
								alSym("i64"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("st"), -2},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_lib_lock_release"}, []any{alSym("ret"), 0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("st"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
									0,
									-2,
								},
								[]any{alSym("call-void"), "rt_lib_lock_release"},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("st"), -1},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{
											alSym("!="),
											[]any{
												alSym("load-acq"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_thr_live"}},
												0,
											},
											0,
										},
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
									},
									[]any{alSym("progn"), []any{alSym("call-void"), "rt_lib_lock_release"}, []any{alSym("ret"), -1}},
								},
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
									0,
									-2,
								},
								[]any{alSym("call-void"), "rt_lib_lock_release"},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("st"), -3},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
									0,
									4,
								},
								[]any{alSym("call-void"), "rt_lib_lock_release"},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("frc"), alSym("i64"), []any{alSym("call"), "rt_lib_stop_threads"}}},
									[]any{alSym("call-void"), "rt_lib_lock_acquire"},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("frc"), 0},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store-rel"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
												0,
												-3,
											},
											[]any{alSym("call-void"), "rt_lib_lock_release"},
											[]any{alSym("ret"), -1},
										},
									},
									[]any{
										alSym("store-rel"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
										0,
										-2,
									},
									[]any{alSym("call-void"), "rt_lib_release_globals"},
									[]any{alSym("call-void"), "rt_lib_lock_release"},
									[]any{alSym("ret"), 0},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("st"), 1},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_lib_lock_release"}, []any{alSym("ret"), -1}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_tc_count"}},
									0,
								},
								0,
							},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_lib_lock_release"}, []any{alSym("ret"), -1}},
						},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
							0,
							3,
						},
						[]any{alSym("call-void"), "rt_lib_lock_release"},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("src"), alSym("i64"), []any{alSym("call"), "rt_lib_stop_threads"}}},
						[]any{alSym("call-void"), "rt_lib_lock_acquire"},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("!="), alSym("src"), 0},
								[]any{
									alSym("!="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_tc_count"}},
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
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
									0,
									1,
								},
								[]any{alSym("call-void"), "rt_lib_lock_release"},
								[]any{alSym("ret"), -1},
							},
						},
					},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
						0,
						-2,
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("key"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_tc_key"}},
									0,
								},
							},
						},
						[]any{alSym("call-ext-raw-void"), "pthread_key_delete", 0, alSym("key")},
					},
					[]any{alSym("call-void"), "rt_lib_release_globals"},
					[]any{alSym("call-void"), "rt_lib_lock_release"},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_lib_last_error",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret"), 0}},
				[]any{
					alSym("portable"),
					[]any{alSym("call-void"), "rt_lib_lock_acquire"},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("st"),
								alSym("i64"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
									0,
								},
							},
							[]any{alSym("res"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("st"), 0},
							[]any{alSym("set!"), alSym("res"), 0},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("st"), 1},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("eb"), alSym("i64"), []any{alSym("sym-addr"), "rt_lib_init_errbuf"}}},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("eb")}, 0},
											},
											0,
										},
										[]any{alSym("set!"), alSym("res"), alSym("eb")},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("key"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_tc_key"}},
												0,
											},
										},
										[]any{
											alSym("tc"),
											alSym("i64"),
											[]any{alSym("call-ext-raw"), "pthread_getspecific", 0, alSym("key")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("tc"), 0},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("eb"), alSym("i64"), []any{alSym("sym-addr"), "rt_lib_init_errbuf"}}},
											[]any{
												alSym("if"),
												[]any{
													alSym("!="),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("eb")}, 0},
													},
													0,
												},
												[]any{alSym("set!"), alSym("res"), alSym("eb")},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("!="),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 70048}},
													0,
												},
												0,
											},
											[]any{alSym("set!"), alSym("res"), []any{alSym("+"), alSym("tc"), 65536}},
										},
									},
								},
							},
						},
						[]any{alSym("call-void"), "rt_lib_lock_release"},
						[]any{alSym("ret"), alSym("res")},
					},
				},
			},
		},
	}
}

// Return linearizable --lib lifecycle routines (rt_lib_lifecycle_lock, init, attach, detach, shutdown, last_error).
func xaAirRtPalLibRoutines() any {
	__th_1 := xaAirRtPalLibShutdownAndError()
	__th_2 := xaAppendFast(xaAirRtPalLibStopThreads(), __th_1)
	__th_3 := xaAppendFast(xaAirRtPalLibStopPool(), __th_2)
	__th_4 := xaAppendFast(xaAirRtPalLibReapAndFree(), __th_3)
	__th_5 := xaAppendFast(xaAirRtPalLibWakeAndEvict(), __th_4)
	__th_6 := xaAppendFast(xaAirRtPalLibDetachAndStopCheck(), __th_5)
	__th_7 := xaAppendFast(xaAirRtPalLibInitAndAttach(), __th_6)
	__th_8 := xaAppendFast(xaAirRtPalLibInitAndRollback(), __th_7)
	__th_9 := xaAppendFast(xaAirRtPalLibThreadContexts(), __th_8)
	__th_10 := xaAppendFast(xaAirRtPalLibMessagesAndActors(), __th_9)
	return xaAppendFast(xaAirRtPalLibLifecycleState(), __th_10)
}

