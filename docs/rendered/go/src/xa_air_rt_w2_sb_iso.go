// [Alien pure view (go) | 24 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }

// Compact Wave 2 sandbox guard routines (part 1).
// local
func xaAirRtW2sGuardG1() any {
	return []any{[]any{alSym("routine"), "rt_sb_unlock_locks", []any{[]any{alSym("msg"), alSym("val")}}, alSym("->"), nil, []any{alSym("attrs"), alSym("noguard")}, []any{
		alSym("$x8"),
		[]any{
			alSym("tc"),
			[]any{alSym("tc-load"), alSym("base")},
			alSym("locks"),
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 432}},
				0,
			},
		},
		[]any{
			alSym("$x12"),
			alSym("locks"),
			[]any{
				alSym("progn"),
				[]any{
					alSym("$x12"),
					[]any{alSym("and"), alSym("locks"), 1},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_lock"}},
						0,
						0,
					},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("and"), alSym("locks"), 2},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_lock"}},
						0,
						0,
					},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("and"), alSym("locks"), 4},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_lock"}},
						0,
						0,
					},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("and"), alSym("locks"), 8},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_lock"}},
						0,
						0,
					},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("and"), alSym("locks"), 16},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_ux_fd_lock"}},
						0,
						0,
					},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("and"), alSym("locks"), 32},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_lock"}},
						0,
						0,
					},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("and"), alSym("locks"), 64},
					[]any{
						alSym("store-rel"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_peer_lock"}},
						0,
						0,
					},
				},
			},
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
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 440}},
			0,
			0,
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 448}},
			0,
			0,
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 456}},
			0,
			0,
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 464}},
			0,
			0,
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 472}},
			0,
			0,
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 496}},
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
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63400}},
			0,
			0,
		},
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65528}},
			0,
			0,
		},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("jht"),
				[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69728}, 0},
				alSym("jhsz"),
				[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69736}, 0},
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69728}},
				0,
				0,
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69736}},
				0,
				0,
			},
			[]any{
				alSym("store"),
				alSym("val"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69744}},
				0,
				[]any{nil},
			},
			[]any{
				alSym("$x12"),
				alSym("jht"),
				[]any{alSym("sys-void"), alSym("munmap"), alSym("jht"), alSym("jhsz")},
			},
		},
		[]any{alSym("tc-store"), alSym("is-major"), 0},
		[]any{alSym("tc-store"), alSym("mv-count"), 0},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("mv"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 232}}}},
			[]any{alSym("store"), alSym("val"), alSym("mv"), 0, []any{nil}},
			[]any{alSym("store"), alSym("val"), alSym("mv"), 8, []any{nil}},
			[]any{alSym("store"), alSym("val"), alSym("mv"), 16, []any{nil}},
			[]any{alSym("store"), alSym("val"), alSym("mv"), 24, []any{nil}},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 3},
			[]any{
				alSym("$x9"),
				[]any{alSym("stop_node"), []any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 63408}, 0}},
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
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("node"), 0},
								[]any{alSym("=="), alSym("node"), alSym("stop_node")},
							},
							[]any{alSym("break")},
						},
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
								1,
							},
							[]any{alSym("break")},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 280}},
							0,
							[]any{alSym("$x6"), []any{alSym("+"), alSym("node"), 33554360}, 0},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 288}},
							0,
							[]any{alSym("$x6"), []any{alSym("+"), alSym("node"), 33554368}, 0},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 296}},
							0,
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), 33554376}},
								0,
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 304}},
							0,
							[]any{alSym("$x6"), []any{alSym("+"), alSym("node"), 33554384}, 0},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 480}},
							0,
							[]any{alSym("$x6"), []any{alSym("+"), alSym("node"), 33554392}, 0},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 488}},
							0,
							[]any{alSym("$x6"), []any{alSym("+"), alSym("node"), 33554400}, 0},
						},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("nxt"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), 33554424}},
									0,
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
								0,
								alSym("nxt"),
							},
							[]any{alSym("sys-void"), alSym("munmap"), alSym("node"), 33554432},
						},
					},
				},
			},
		},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("maddr"),
				[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 88}, 0},
				alSym("msz"),
				[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 312}, 0},
			},
			[]any{
				alSym("$x12"),
				alSym("maddr"),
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
					[]any{alSym("sys-void"), alSym("munmap"), alSym("maddr"), alSym("msz")},
				},
			},
		},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("ebuf"),
				[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 65504}, 0},
				alSym("esz"),
				[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 65512}, 0},
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65504}},
				0,
				0,
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65512}},
				0,
				0,
			},
			[]any{
				alSym("$x12"),
				alSym("ebuf"),
				[]any{alSym("sys-void"), alSym("munmap"), alSym("ebuf"), alSym("esz")},
			},
		},
		[]any{
			alSym("$x9"),
			[]any{alSym("fdp1"), []any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 65520}, 0}},
			[]any{
				alSym("$x12"),
				alSym("fdp1"),
				[]any{
					alSym("progn"),
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
						0,
						0,
					},
					[]any{alSym("sys-void"), alSym("close"), []any{alSym("-"), alSym("fdp1"), 1}},
				},
			},
		},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("pjob"),
				[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69656}, 0},
				alSym("pmbytes"),
				[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69664}, 0},
				alSym("pout"),
				[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69672}, 0},
				alSym("pcnt"),
				[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69680}, 0},
				alSym("pidx"),
				[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69688}, 0},
			},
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
			[]any{
				alSym("$x12"),
				alSym("pout"),
				[]any{
					alSym("$x9"),
					[]any{alSym("i"), alSym("pidx")},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("pcnt")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("e"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pout")}, alSym("i"), 8, 0},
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
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("!="), alSym("pjob"), 0},
					[]any{alSym("!="), alSym("pmbytes"), 0},
				},
				[]any{alSym("sys-void"), alSym("munmap"), alSym("pjob"), alSym("pmbytes")},
			},
		},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("fblk"),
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
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69696}},
				0,
				0,
			},
			[]any{
				alSym("while"),
				[]any{alSym("!="), alSym("fblk"), 0},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("nxt_fblk"),
						[]any{alSym("$x6"), alSym("fblk"), 72},
						alSym("fenv"),
						[]any{alSym("$x6"), alSym("fblk"), 32},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fblk")}, 72, 0},
					[]any{
						alSym("$x12"),
						alSym("fenv"),
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fblk")}, 32, 0},
							[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("fenv")},
						},
					},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("fenc"), alSym("i64")}, []any{alSym("fok"), alSym("i64")}},
						[]any{alSym("call"), "rt_w2p_pool_try_enc", alSym("msg"), 1},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("fblk")},
							40,
							alSym("fenc"),
						},
					},
					[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fblk")}, 0, 3},
					[]any{alSym("sys-void"), alSym("futex"), alSym("fblk"), 129, 2147483647, 0, 0, 0},
					[]any{alSym("call-void"), "rt_w2p_fut_release_blk", alSym("fblk")},
					[]any{alSym("set!"), alSym("fblk"), alSym("nxt_fblk")},
				},
			},
		},
	}}}
}

// Compact Wave 2 sandbox guard routines (part 2).
// local
func xaAirRtW2sGuardG2() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2s_unwind_try_jit",
			[]any{[]any{alSym("msg_in"), alSym("val")}},
			alSym("val"),
			[]any{alSym("call-void"), "rt_w2s_jev_memo_end"},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("tc"),
						[]any{alSym("tc-load"), alSym("base")},
						alSym("stop_node"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 3},
							[]any{alSym("$x6"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 63408}, 0},
							0,
						},
					},
					[]any{alSym("msg"), alSym("val"), alSym("msg_in")},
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
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("node"), 0},
								[]any{alSym("=="), alSym("node"), alSym("stop_node")},
							},
							[]any{alSym("break")},
						},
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
								1,
							},
							[]any{alSym("break")},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 280}},
							0,
							[]any{alSym("$x6"), []any{alSym("+"), alSym("node"), 33554360}, 0},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 288}},
							0,
							[]any{alSym("$x6"), []any{alSym("+"), alSym("node"), 33554368}, 0},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 296}},
							0,
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), 33554376}},
								0,
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 304}},
							0,
							[]any{alSym("$x6"), []any{alSym("+"), alSym("node"), 33554384}, 0},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 480}},
							0,
							[]any{alSym("$x6"), []any{alSym("+"), alSym("node"), 33554392}, 0},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 488}},
							0,
							[]any{alSym("$x6"), []any{alSym("+"), alSym("node"), 33554400}, 0},
						},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("nxt"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), 33554424}},
									0,
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
								0,
								alSym("nxt"),
							},
						},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("maddr"),
								[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 88}, 0},
								alSym("msz"),
								[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 312}, 0},
							},
							[]any{
								alSym("$x12"),
								alSym("maddr"),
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
									[]any{alSym("sys-void"), alSym("munmap"), alSym("maddr"), alSym("msz")},
								},
							},
						},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("ebuf"),
								[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 65504}, 0},
								alSym("esz"),
								[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 65512}, 0},
							},
							[]any{
								alSym("$x12"),
								alSym("ebuf"),
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65504}},
										0,
										0,
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65512}},
										0,
										0,
									},
									[]any{alSym("sys-void"), alSym("munmap"), alSym("ebuf"), alSym("esz")},
								},
							},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("fdp1"), []any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 65520}, 0}},
							[]any{
								alSym("$x12"),
								alSym("fdp1"),
								[]any{
									alSym("progn"),
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
										0,
										0,
									},
									[]any{alSym("sys-void"), alSym("close"), []any{alSym("-"), alSym("fdp1"), 1}},
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
							0,
							alSym("node"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
							0,
							33554432,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 448}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 472}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65528}},
							0,
							0,
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("stash0"), alSym("val"), []any{alSym("tc-load"), alSym("root-stash")}}},
							[]any{alSym("tc-store"), alSym("root-stash"), []any{nil}},
							[]any{
								alSym("$x15"),
								[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("msg")}, 7}, 4},
								alSym("msg"),
								[]any{alSym("data"), "rt_d_w2s_msg_clo_jit"},
							},
							[]any{
								alSym("set!"),
								alSym("msg"),
								[]any{
									alSym("call"),
									"rt_jit_evacuate_val",
									alSym("msg"),
									alSym("node"),
									[]any{alSym("+"), alSym("node"), 33554432},
								},
							},
							[]any{
								alSym("$x9"),
								[]any{alSym("sw"), []any{alSym("val->i64"), alSym("stash0")}},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("sw"), 7},
									[]any{
										alSym("$x13"),
										[]any{alSym("and"), alSym("sw"), 7},
										[]any{alSym("tc-store"), alSym("root-stash"), alSym("stash0")},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 4},
											[]any{
												alSym("tc-store"),
												alSym("root-stash"),
												[]any{
													alSym("call"),
													"rt_jit_evacuate_val",
													alSym("stash0"),
													alSym("node"),
													[]any{alSym("+"), alSym("node"), 33554432},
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
						[]any{alSym("sys-void"), alSym("munmap"), alSym("node"), 33554432},
					},
				},
				[]any{alSym("ret"), alSym("msg")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fatal_str",
			[]any{[]any{alSym("msg"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_restore_heap_regs"},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}}},
				[]any{
					alSym("$x12"),
					alSym("sb"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("tc"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("tc-load"), alSym("base")}},
							},
						},
						[]any{alSym("tc-store"), alSym("stack-limit"), 0},
						[]any{
							alSym("$x11"),
							[]any{alSym("=="), alSym("sb"), 2},
							[]any{alSym("store"), alSym("i64"), alSym("tc"), 416, []any{alSym("hp-get")}},
							[]any{
								alSym("$x9"),
								[]any{alSym("orig_hl"), []any{alSym("load"), alSym("i64"), alSym("tc"), 368}},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("orig_hl"), 0},
									[]any{alSym("hl-set"), alSym("orig_hl")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sb"), 3},
							[]any{
								alSym("$x9"),
								[]any{alSym("node"), []any{alSym("val->i64"), []any{alSym("tc-load"), alSym("jit-chain")}}},
								[]any{
									alSym("$x15"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("node"), 0},
										[]any{alSym("!="), alSym("node"), []any{alSym("load"), alSym("i64"), alSym("tc"), 63408}},
									},
									alSym("msg"),
									[]any{alSym("call"), "rt_w2s_unwind_try_jit", alSym("msg")},
								},
							},
						},
						[]any{alSym("call-void"), "rt_sb_unlock_locks", alSym("msg")},
						[]any{alSym("call-void"), "rt_sb_longjmp", alSym("msg")},
						[]any{alSym("ret")},
					},
				},
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("act_catch"), []any{alSym("$x6"), []any{alSym("tc-load"), alSym("base")}, 63392}},
				[]any{alSym("call-void"), "rt_w2s_jev_memo_end"},
				[]any{
					alSym("$x12"),
					alSym("act_catch"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("av"), alSym("ptr"), []any{alSym("alloca"), 8}}},
						[]any{alSym("store"), alSym("val"), alSym("av"), 0, alSym("msg")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("_ign"),
									alSym("val"),
									[]any{
										alSym("call-rt"),
										"rt_jit_invoke_tramp",
										alSym("act_catch"),
										1,
										[]any{alSym("ptr->i64"), alSym("av")},
										0,
										0,
										0,
										0,
									},
								},
							},
							[]any{alSym("sys-void"), alSym("exit_group"), 1},
							[]any{alSym("ret")},
						},
					},
				},
			},
			[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_err_pfx"}},
			[]any{alSym("call-void"), "rt_write_cstr", 2, alSym("msg")},
			[]any{alSym("call-void"), "rt_fatal_nl", alSym("msg")},
			[]any{alSym("call-void"), "rt_print_backtrace"},
			[]any{alSym("sys-void"), alSym("exit_group"), 1},
			[]any{alSym("ret")},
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
				[]any{[]any{alSym("av"), alSym("i64"), []any{alSym("ptr->i64"), alSym("argv")}}},
				[]any{alSym("call-void"), "rt_restore_heap_regs"},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}}},
					[]any{
						alSym("$x16"),
						[]any{alSym("=="), alSym("sb"), 0},
						"rt_w2s_error_uncaught",
						alSym("argc"),
						[]any{alSym("i64->ptr"), alSym("av")},
					},
					[]any{
						alSym("$x16"),
						[]any{alSym("<="), alSym("argc"), 0},
						"rt_fatal_str",
						[]any{alSym("data"), "rt_d_msg_error"},
					},
					[]any{
						alSym("$x16"),
						[]any{alSym(">"), alSym("argc"), 1},
						"rt_w2s_error_join_fatal",
						alSym("argc"),
						[]any{alSym("i64->ptr"), alSym("av")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("msg"),
								alSym("val"),
								[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 0},
							},
							[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), []any{alSym("val->i64"), alSym("msg")}, 7}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("tg"), 2},
							[]any{alSym("tailcall"), "rt_fatal_str", alSym("msg")},
						},
						[]any{
							alSym("$x16"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("sb"), 2},
								[]any{alSym("!="), alSym("tg"), 0},
								[]any{alSym("!="), alSym("tg"), 3},
								[]any{alSym("!="), alSym("tg"), 7},
							},
							"rt_fatal_str",
							[]any{alSym("data"), "rt_d_w2s_msg_sb_err"},
						},
						[]any{alSym("tailcall"), "rt_w2s_error_format", alSym("msg")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_error_format",
			[]any{[]any{alSym("msg"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("msg")}}},
				[]any{alSym("tailcall"), "rt_fatal_str", alSym("s")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_error_join_fatal",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("s"),
						alSym("val"),
						[]any{alSym("call"), "rt_w2s_error_join", alSym("argc"), alSym("argv")},
					},
				},
				[]any{alSym("tailcall"), "rt_fatal_str", alSym("s")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_error_join",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x14"),
				[]any{alSym("<="), alSym("argc"), 0},
				[]any{alSym("data"), "rt_d_msg_error"},
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("av"), []any{alSym("ptr->i64"), alSym("argv")}, alSym("i"), 0},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("argc")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("tg"),
								[]any{
									alSym("and"),
									[]any{
										alSym("val->i64"),
										[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, alSym("i"), 8, 0},
									},
									7,
								},
							},
							[]any{
								alSym("$x14"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("tg"), 0},
									[]any{alSym("!="), alSym("tg"), 2},
									[]any{alSym("!="), alSym("tg"), 3},
									[]any{alSym("!="), alSym("tg"), 7},
								},
								[]any{alSym("data"), "rt_d_w2s_msg_sb_err"},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("acc"),
							alSym("val"),
							[]any{
								alSym("call"),
								"rt_w2s_error_part",
								[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 0},
							},
						},
						[]any{alSym("j"), alSym("i64"), 1},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("j"), alSym("argc")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("sp"),
									alSym("val"),
									[]any{alSym("call"), "rt_str_append2", alSym("acc"), []any{alSym("data"), "rt_d_sp"}},
								},
								[]any{
									alSym("part"),
									alSym("val"),
									[]any{
										alSym("call"),
										"rt_w2s_error_part",
										[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, alSym("j"), 8, 0},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("acc"),
								[]any{alSym("call"), "rt_str_append2", alSym("sp"), alSym("part")},
							},
						},
						[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
					},
					[]any{alSym("ret"), alSym("acc")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_error_part",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("x")}, 7}, 2},
				[]any{alSym("ret"), alSym("x")},
			},
			[]any{alSym("tailcall"), "rt_b_format_sexp", alSym("x")},
		},
	}
}

// Compact Wave 2 sandbox guard routines (part 3).
// local
func xaAirRtW2sGuardG3() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2s_error_uncaught",
			[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("$x9"),
				[]any{alSym("act_catch"), []any{alSym("$x6"), []any{alSym("tc-load"), alSym("base")}, 63392}},
				[]any{alSym("call-void"), "rt_w2s_jev_memo_end"},
				[]any{
					alSym("$x12"),
					alSym("act_catch"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("msg"),
								alSym("val"),
								[]any{alSym("call"), "rt_w2s_error_join", alSym("argc"), alSym("argv")},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("av"), alSym("ptr"), []any{alSym("alloca"), 8}}},
							[]any{alSym("store"), alSym("val"), alSym("av"), 0, alSym("msg")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("_ign"),
										alSym("val"),
										[]any{
											alSym("call-rt"),
											"rt_jit_invoke_tramp",
											alSym("act_catch"),
											1,
											[]any{alSym("ptr->i64"), alSym("av")},
											0,
											0,
											0,
											0,
										},
									},
								},
								[]any{alSym("sys-void"), alSym("exit_group"), 1},
								[]any{alSym("ret")},
							},
						},
					},
				},
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("av_i"), []any{alSym("ptr->i64"), alSym("argv")}, alSym("i"), 0},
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
						alSym("let"),
						[]any{
							[]any{
								alSym("arg"),
								alSym("val"),
								[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av_i")}, alSym("i"), 8, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("arg")}, 7}, 2},
							[]any{alSym("call-void"), "rt_write_cstr", 2, alSym("arg")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("arg")}}},
								[]any{alSym("call-void"), "rt_write_cstr", 2, alSym("s")},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("call-void"), "rt_write_cstr", 2, []any{alSym("data"), "rt_d_nl"}},
				[]any{alSym("call-void"), "rt_print_backtrace"},
				[]any{alSym("sys-void"), alSym("exit_group"), 1},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_sb_stack_err",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("$x16"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				"rt_fatal_str",
				[]any{alSym("data"), "rt_d_w2s_msg_sb_stack"},
			},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_stk_ovf"}},
		},
		[]any{
			alSym("routine"),
			"rt_sandbox_stack_err",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_sb_stack"}},
		},
		[]any{
			alSym("routine"),
			"rt_sandbox_fuel_err",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_sb_fuel"}},
		},
		[]any{
			alSym("routine"),
			"rt_sandbox_mem_err",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 424}},
					0,
					1,
				},
			},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_sb_mem"}},
		},
		[]any{
			alSym("routine"),
			"rt_sandbox_tick",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("tc"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("tc-load"), alSym("base")}},
						},
						[]any{
							alSym("f"),
							alSym("i64"),
							[]any{alSym("-"), []any{alSym("load"), alSym("i64"), alSym("tc"), 328}, 1},
						},
					},
					[]any{alSym("store"), alSym("i64"), alSym("tc"), 328, alSym("f")},
					[]any{alSym("$x16"), []any{alSym("<"), alSym("f"), 0}, "rt_sandbox_fuel_err"},
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("slim"), alSym("i64"), []any{alSym("tc-load"), alSym("stack-limit")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("slim"), 0},
						[]any{alSym("u<="), []any{alSym("fp-get")}, alSym("slim")},
					},
					[]any{alSym("call-void"), "rt_sb_stack_err"},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_sb_chk_cap",
			[]any{[]any{alSym("need"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("need"), 0},
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("tc-load"), alSym("caps-mask")}, alSym("need")},
							alSym("need"),
						},
					},
					[]any{alSym("call-void"), "rt_sb_cap_err"},
				},
			},
		},
	}
}

// Compact Wave 2 sandbox guard routines (part 4).
// local
func xaAirRtW2sGuardG4() any {
	return []any{[]any{alSym("routine"), "rt_alloc_slow", []any{[]any{alSym("nbytes"), alSym("i64")}}, alSym("i64"), []any{
		alSym("if"),
		[]any{alSym("u>"), alSym("nbytes"), 536870912},
		[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), 0}},
	}, []any{
		alSym("impl"),
		[]any{
			alSym("apple"),
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("call"), "rt_pal_darwin_reuse_nur"}, 0},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), 0}},
			},
		},
	}, []any{
		alSym("$x8"),
		[]any{
			alSym("sz"),
			[]any{
				alSym("if"),
				[]any{alSym("<="), alSym("nbytes"), 0},
				8,
				[]any{alSym("and"), []any{alSym("+"), alSym("nbytes"), 7}, -8},
			},
			alSym("tc"),
			[]any{alSym("tc-load"), alSym("base")},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc_p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("tc")}},
					[]any{
						alSym("$x2"),
						alSym("cur_hp"),
						[]any{alSym("hp-get")},
						alSym("sbhp"),
						[]any{alSym("load"), alSym("i64"), alSym("tc_p"), 408},
						alSym("used"),
						[]any{alSym("-"), alSym("cur_hp"), alSym("sbhp")},
						alSym("mlft"),
						[]any{alSym("load"), alSym("i64"), alSym("tc_p"), 336},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("used"), alSym("mlft")},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_sandbox_mem_err"}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("rem"), []any{alSym("-"), alSym("mlft"), alSym("used")}},
					[]any{
						alSym("if"),
						[]any{alSym("u>"), alSym("sz"), alSym("rem")},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_sandbox_mem_err"}, []any{alSym("ret"), 0}},
					},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("nrem"),
							[]any{alSym("-"), alSym("rem"), alSym("sz")},
							alSym("orig_hl"),
							[]any{alSym("load"), alSym("i64"), alSym("tc_p"), 368},
							alSym("avail"),
							[]any{alSym("-"), alSym("orig_hl"), alSym("cur_hp")},
						},
						[]any{alSym("store"), alSym("i64"), alSym("tc_p"), 336, alSym("nrem")},
						[]any{
							alSym("if"),
							[]any{alSym("u<="), alSym("sz"), alSym("avail")},
							[]any{
								alSym("$x9"),
								[]any{alSym("nhp"), []any{alSym("+"), alSym("cur_hp"), alSym("sz")}},
								[]any{alSym("hp-set"), alSym("nhp")},
								[]any{alSym("$x3"), alSym("tc_p"), 408, alSym("nhp"), 416, alSym("nhp")},
								[]any{
									alSym("hl-set"),
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("nrem"), []any{alSym("-"), alSym("avail"), alSym("sz")}},
										[]any{alSym("+"), alSym("nhp"), alSym("nrem")},
										alSym("orig_hl"),
									},
								},
								[]any{alSym("ret"), alSym("cur_hp")},
							},
						},
						[]any{alSym("hl-set"), alSym("orig_hl")},
					},
				},
			},
		},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("c0"),
				[]any{alSym("hp-get")},
				alSym("l0"),
				[]any{alSym("hl-get")},
				alSym("n0"),
				[]any{alSym("+"), alSym("c0"), alSym("sz")},
			},
			[]any{
				alSym("$x11"),
				[]any{
					alSym("and"),
					[]any{
						alSym("not"),
						[]any{
							alSym("and"),
							[]any{alSym("u>="), alSym("n0"), alSym("c0")},
							[]any{alSym("u<="), alSym("n0"), alSym("l0")},
						},
					},
					[]any{
						alSym("or"),
						[]any{alSym("u<"), alSym("n0"), alSym("c0")},
						[]any{alSym("=="), []any{alSym("call"), "rt_w1s_arena_grow", alSym("n0")}, 0},
					},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("call"), "rt_w2s_large_old_p", alSym("sz")},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("sbm"),
							[]any{alSym("tc-load"), alSym("sandbox")},
							alSym("ac"),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122992}},
									0,
								},
								1048575,
							},
							alSym("nsz0"),
							[]any{alSym("tc-load"), alSym("nursery-size")},
							alSym("adep"),
							[]any{alSym("tc-load"), alSym("arena-depth")},
							alSym("ac_lim"),
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("adep"), 0},
								[]any{alSym("-"), alSym("ac"), []any{alSym("shr"), alSym("ac"), 2}},
								[]any{alSym("shr"), alSym("ac"), 1},
							},
						},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("and"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122888}},
										0,
									},
									0,
								},
								[]any{alSym("!="), alSym("ac"), 0},
								[]any{alSym("u<"), alSym("nsz0"), alSym("ac")},
								[]any{alSym("u<="), alSym("sz"), 131072},
								[]any{alSym("u<="), alSym("sz"), alSym("ac_lim")},
								[]any{
									alSym("=="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122904}},
										0,
									},
									0,
								},
								[]any{alSym("or"), []any{alSym("=="), alSym("sbm"), 0}, []any{alSym("=="), alSym("sbm"), 3}},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 123000}},
								0,
								alSym("sz"),
							},
							[]any{alSym("call-void"), "rt_gc_entry"},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 123000}},
								0,
								0,
							},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("cg"),
									[]any{alSym("hp-get")},
									alSym("lg"),
									[]any{alSym("hl-get")},
									alSym("ng"),
									[]any{alSym("+"), alSym("cg"), alSym("sz")},
									alSym("nsz1"),
									[]any{alSym("tc-load"), alSym("nursery-size")},
									alSym("nlim"),
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("adep"), 0},
										[]any{alSym("-"), alSym("nsz1"), []any{alSym("shr"), alSym("nsz1"), 2}},
										[]any{alSym("shr"), alSym("nsz1"), 1},
									},
								},
								[]any{
									alSym("$x11"),
									[]any{
										alSym("and"),
										[]any{alSym("u>="), alSym("ng"), alSym("cg")},
										[]any{alSym("u<="), alSym("ng"), alSym("lg")},
										[]any{alSym("u<="), alSym("sz"), alSym("nlim")},
									},
									[]any{alSym("hp-set"), alSym("ng")},
									[]any{alSym("ret"), alSym("cg")},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sbm"), 2},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("tc")},
								408,
								[]any{alSym("hp-get")},
							},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("lp"), []any{alSym("call"), "rt_w2s_alloc_old_large", alSym("sz")}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sbm"), 2},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("tc_p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("tc")}},
										[]any{
											alSym("$x2"),
											alSym("lhp"),
											[]any{alSym("hp-get")},
											alSym("lhl0"),
											[]any{alSym("load"), alSym("i64"), alSym("tc_p"), 368},
											alSym("lhl"),
											[]any{alSym("$x13"), alSym("lhl0"), []any{alSym("hl-get")}, alSym("lhl0")},
											alSym("lmlft"),
											[]any{alSym("load"), alSym("i64"), alSym("tc_p"), 336},
											alSym("lavail"),
											[]any{
												alSym("if"),
												[]any{alSym("u>="), alSym("lhl"), alSym("lhp")},
												[]any{alSym("-"), alSym("lhl"), alSym("lhp")},
												0,
											},
										},
									},
									[]any{alSym("$x3"), alSym("tc_p"), 368, alSym("lhl"), 408, alSym("lhp"), 416, alSym("lhp")},
									[]any{
										alSym("hl-set"),
										[]any{
											alSym("if"),
											[]any{alSym("u<"), alSym("lmlft"), alSym("lavail")},
											[]any{alSym("+"), alSym("lhp"), alSym("lmlft")},
											alSym("lhl"),
										},
									},
								},
							},
							[]any{alSym("ret"), alSym("lp")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_gc_entry"},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("c1"),
						[]any{alSym("hp-get")},
						alSym("l1"),
						[]any{alSym("hl-get")},
						alSym("n1"),
						[]any{alSym("+"), alSym("c1"), alSym("sz")},
					},
					[]any{
						alSym("$x11"),
						[]any{
							alSym("and"),
							[]any{
								alSym("not"),
								[]any{
									alSym("and"),
									[]any{alSym("u>="), alSym("n1"), alSym("c1")},
									[]any{alSym("u<="), alSym("n1"), alSym("l1")},
								},
							},
							[]any{alSym("=="), []any{alSym("call"), "rt_w1s_nursery_lift", alSym("n1")}, 0},
						},
						[]any{alSym("call-void"), "rt_gc_grow_for", alSym("sz")},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("c2"),
								[]any{alSym("hp-get")},
								alSym("l2"),
								[]any{alSym("hl-get")},
								alSym("n2"),
								[]any{alSym("+"), alSym("c2"), alSym("sz")},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("not"),
									[]any{
										alSym("and"),
										[]any{alSym("u>="), alSym("n2"), alSym("c2")},
										[]any{alSym("u<="), alSym("n2"), alSym("l2")},
									},
								},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), 0}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("p"),
				[]any{alSym("hp-get")},
				alSym("np"),
				[]any{alSym("+"), alSym("p"), alSym("sz")},
			},
			[]any{alSym("hp-set"), alSym("np")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("tc_p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("tc")}},
						[]any{
							alSym("$x2"),
							alSym("nhl"),
							[]any{alSym("hl-get")},
							alSym("mlft2"),
							[]any{alSym("load"), alSym("i64"), alSym("tc_p"), 336},
							alSym("avail2"),
							[]any{alSym("-"), alSym("nhl"), alSym("np")},
						},
					},
					[]any{alSym("$x3"), alSym("tc_p"), 368, alSym("nhl"), 408, alSym("np"), 416, alSym("np")},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("mlft2"), alSym("avail2")},
						[]any{alSym("hl-set"), []any{alSym("+"), alSym("np"), alSym("mlft2")}},
					},
				},
			},
			[]any{alSym("ret"), alSym("p")},
		},
	}}, []any{
		alSym("routine"),
		"rt_w2s_large_old_p",
		[]any{[]any{alSym("sz"), alSym("i64")}},
		alSym("i64"),
		[]any{
			alSym("let"),
			[]any{[]any{alSym("nsz"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-size")}}},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), alSym("nsz"), 0},
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("nursery-start")}, 0},
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("tc"),
					[]any{alSym("tc-load"), alSym("base")},
					alSym("lim"),
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym(">"), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
							[]any{
								alSym("!="),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122888}},
									0,
								},
								0,
							},
						},
						[]any{alSym("-"), alSym("nsz"), []any{alSym("shr"), alSym("nsz"), 2}},
						[]any{alSym("shr"), alSym("nsz"), 1},
					},
				},
				[]any{alSym("if"), []any{alSym("u<="), alSym("sz"), alSym("lim")}, []any{alSym("ret"), 0}},
			},
			[]any{
				alSym("ret"),
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u<"), alSym("nsz"), 4194304},
						[]any{alSym("u>"), alSym("sz"), []any{alSym("shl"), alSym("nsz"), 2}},
					},
					1,
					0,
				},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w2s_alloc_old_large",
		[]any{[]any{alSym("sz"), alSym("i64")}},
		alSym("i64"),
		[]any{
			alSym("let"),
			[]any{[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_old_alloc", alSym("sz")}}},
			[]any{alSym("if"), []any{alSym("=="), alSym("p"), 0}, []any{alSym("ret"), 0}},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("non-main")}, 2},
				[]any{
					alSym("memset"),
					[]any{alSym("i64->ptr"), alSym("p")},
					[]any{alSym("trunc"), alSym("i8"), 0},
					alSym("sz"),
				},
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), alSym("p")},
				0,
				[]any{alSym("or"), []any{alSym("shl"), alSym("sz"), 8}, 16},
			},
			[]any{alSym("call-void"), "rt_w2s_rem_push_obj", alSym("p")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ad"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-depth")}}},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("ad"), 0},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("ent"),
							[]any{
								alSym("+"),
								[]any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 63424},
								[]any{alSym("shl"), []any{alSym("-"), alSym("ad"), 1}, 5},
							},
							alSym("fl"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ent")}, 16},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("ent")},
							16,
							[]any{alSym("or"), alSym("fl"), 2},
						},
					},
				},
			},
			[]any{alSym("ret"), alSym("p")},
		},
	}, []any{
		alSym("routine"),
		"rt_w2s_rem_push_obj",
		[]any{[]any{alSym("obj"), alSym("i64")}},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("$x9"),
			[]any{
				alSym("cnt"),
				[]any{alSym("tc-load"), alSym("remset-count")},
				alSym("cap"),
				[]any{alSym("tc-load"), alSym("remset-cap")},
				alSym("buf"),
				[]any{alSym("tc-load"), alSym("remset-buf")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), alSym("buf"), 0},
					[]any{alSym(">="), alSym("cnt"), alSym("cap")},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("ncap"),
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("cap"), 0},
							512,
							[]any{alSym("shl"), alSym("cap"), 1},
						},
						alSym("nbytes"),
						[]any{alSym("shl"), alSym("ncap"), 3},
						alSym("m"),
						[]any{alSym("sys"), alSym("mmap"), 0, alSym("nbytes"), 3, 34, -1, 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("!="), alSym("buf"), 0}, []any{alSym(">"), alSym("cnt"), 0}},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("m")},
							[]any{alSym("i64->ptr"), alSym("buf")},
							[]any{alSym("shl"), alSym("cnt"), 3},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("!="), alSym("buf"), 0}, []any{alSym(">"), alSym("cap"), 0}},
						[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), []any{alSym("shl"), alSym("cap"), 3}},
					},
					[]any{alSym("set!"), alSym("buf"), alSym("m")},
					[]any{alSym("tc-store"), alSym("remset-buf"), alSym("m")},
					[]any{alSym("tc-store"), alSym("remset-cap"), alSym("ncap")},
				},
			},
			[]any{
				alSym("storex"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), alSym("buf")},
				alSym("cnt"),
				8,
				0,
				[]any{alSym("or"), alSym("obj"), 1},
			},
			[]any{alSym("tc-store"), alSym("remset-count"), []any{alSym("+"), alSym("cnt"), 1}},
		},
	}}
}

// Compact Wave 2 sandbox JEV routines (part 1).
// local
func xaAirRtW2sJevG1() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2s_jev_charge",
			[]any{[]any{alSym("nbytes"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("tc"),
					[]any{alSym("tc-load"), alSym("base")},
					alSym("left"),
					[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 65528}, 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("left"), 0},
					[]any{
						alSym("if"),
						[]any{alSym("u>="), alSym("nbytes"), alSym("left")},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w2s_jev_memo_end"},
							[]any{alSym("call-void"), "rt_sandbox_mem_err"},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65528}},
							0,
							[]any{alSym("-"), alSym("left"), alSym("nbytes")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_jev_depth_inc",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("tc"),
					[]any{alSym("tc-load"), alSym("base")},
					alSym("d"),
					[]any{alSym("+"), []any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 448}, 0}, 1},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("u>"), alSym("d"), 256},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 448}},
						0,
						0,
					},
					[]any{alSym("call-void"), "rt_w2s_jev_memo_end"},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_depth"}},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 448}},
					0,
					alSym("d"),
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_jev_depth_dec",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("tc"),
					[]any{alSym("tc-load"), alSym("base")},
					alSym("d"),
					[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 448}, 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("d"), 0},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 448}},
						0,
						[]any{alSym("-"), alSym("d"), 1},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_jev_memo_end",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("tc"),
					[]any{alSym("tc-load"), alSym("base")},
					alSym("ht"),
					[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69728}, 0},
					alSym("hbytes"),
					[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69736}, 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 448}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69728}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69736}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("val"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69744}},
					0,
					[]any{nil},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("ht"), 0},
					[]any{alSym("sys-void"), alSym("munmap"), alSym("ht"), alSym("hbytes")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_jev_memo_sync",
			[]any{[]any{alSym("ht"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("ep"),
					[]any{
						alSym("+"),
						[]any{alSym("tc-load"), alSym("gc-minor-cnt")},
						[]any{alSym("tc-load"), alSym("gc-major-cnt")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ep"), []any{alSym("$x6"), alSym("ht"), 32}},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("$x2"),
							alSym("tc"),
							[]any{alSym("tc-load"), alSym("base")},
							alSym("cap"),
							[]any{alSym("$x6"), alSym("ht"), 0},
							alSym("vlen"),
							[]any{alSym("$x6"), alSym("ht"), 16},
							alSym("slots"),
							[]any{alSym("+"), alSym("ht"), 48},
							alSym("mask"),
							[]any{alSym("-"), alSym("cap"), 1},
						},
						[]any{
							alSym("vv"),
							alSym("val"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69744}},
								0,
							},
						},
						[]any{
							alSym("$x2"),
							alSym("vv_p"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("vv")}, 5},
							alSym("i"),
							0,
						},
					},
					[]any{
						alSym("memset"),
						[]any{alSym("i64->ptr"), alSym("slots")},
						0,
						[]any{alSym("shl"), alSym("cap"), 4},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("vlen")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("orig"),
									alSym("val"),
									[]any{
										alSym("loadx"),
										alSym("val"),
										[]any{alSym("i64->ptr"), alSym("vv_p")},
										[]any{alSym("shl"), alSym("i"), 1},
										8,
										16,
									},
								},
								[]any{
									alSym("$x2"),
									alSym("ek"),
									[]any{alSym("val->i64"), alSym("orig")},
									alSym("k"),
									[]any{alSym("shr"), alSym("ek"), 3},
									alSym("j"),
									[]any{
										alSym("and"),
										[]any{
											alSym("*"),
											[]any{alSym("xor"), alSym("k"), []any{alSym("shr"), alSym("k"), 30}},
											-7046029254386353131,
										},
										alSym("mask"),
									},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("!="), []any{alSym("$x6"), alSym("slots"), []any{alSym("shl"), alSym("j"), 4}}, 0},
								[]any{
									alSym("set!"),
									alSym("j"),
									[]any{alSym("and"), []any{alSym("+"), alSym("j"), 1}, alSym("mask")},
								},
							},
							[]any{
								alSym("$x9"),
								[]any{alSym("off"), []any{alSym("shl"), alSym("j"), 4}},
								[]any{
									alSym("$x3"),
									[]any{alSym("i64->ptr"), alSym("slots")},
									alSym("off"),
									alSym("ek"),
									[]any{alSym("+"), alSym("off"), 8},
									[]any{alSym("+"), alSym("i"), 1},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ht")}, 32, alSym("ep")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_jev_memo_get",
			[]any{[]any{alSym("src_val"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("tc"),
					[]any{alSym("tc-load"), alSym("base")},
					alSym("ht"),
					[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69728}, 0},
				},
				[]any{alSym("$x13"), alSym("ht"), []any{alSym("ret"), []any{nil}, 0}},
				[]any{alSym("call-void"), "rt_w2s_jev_memo_sync", alSym("ht")},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("key"),
						[]any{alSym("val->i64"), alSym("src_val")},
						alSym("cap"),
						[]any{alSym("$x6"), alSym("ht"), 0},
						alSym("mask"),
						[]any{alSym("-"), alSym("cap"), 1},
						alSym("k"),
						[]any{alSym("shr"), alSym("key"), 3},
						alSym("idx"),
						[]any{
							alSym("and"),
							[]any{
								alSym("*"),
								[]any{alSym("xor"), alSym("k"), []any{alSym("shr"), alSym("k"), 30}},
								-7046029254386353131,
							},
							alSym("mask"),
						},
						alSym("slots"),
						[]any{alSym("+"), alSym("ht"), 48},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("off"),
								[]any{alSym("shl"), alSym("idx"), 4},
								alSym("ek"),
								[]any{alSym("$x6"), alSym("slots"), alSym("off")},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("ek"), 0}, []any{alSym("ret"), []any{nil}, 0}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("ek"), alSym("key")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("sidx"),
											alSym("i64"),
											[]any{alSym("-"), []any{alSym("$x6"), alSym("slots"), []any{alSym("+"), alSym("off"), 8}}, 1},
										},
										[]any{
											alSym("vv"),
											alSym("val"),
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69744}},
												0,
											},
										},
									},
									[]any{
										alSym("ret"),
										[]any{
											alSym("loadx"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("vv")}, 5}},
											[]any{alSym("+"), []any{alSym("shl"), alSym("sidx"), 1}, 1},
											8,
											16,
										},
										1,
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("idx"),
								[]any{alSym("and"), []any{alSym("+"), alSym("idx"), 1}, alSym("mask")},
							},
						},
					},
					[]any{alSym("ret"), []any{nil}, 0},
				},
			},
		},
	}
}

// Compact Wave 2 sandbox JEV routines (part 2).
// local
func xaAirRtW2sJevG2() any {
	return []any{[]any{alSym("routine"), "rt_w2s_jev_memo_put", []any{[]any{alSym("src_val"), alSym("val")}, []any{alSym("ev_val"), alSym("val")}}, alSym("->"), nil, []any{alSym("$x8"), []any{
		alSym("tc"),
		[]any{alSym("tc-load"), alSym("base")},
		alSym("ht"),
		[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69728}, 0},
	}, []any{
		alSym("$x13"),
		alSym("ht"),
		[]any{
			alSym("let"),
			[]any{[]any{alSym("m"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 4096, 3, 34, -1, 0}}},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
				[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret")}},
			},
			[]any{
				alSym("$x3"),
				[]any{alSym("i64->ptr"), alSym("m")},
				0,
				128,
				8,
				0,
				16,
				0,
				24,
				64,
				32,
				[]any{
					alSym("+"),
					[]any{alSym("tc-load"), alSym("gc-minor-cnt")},
					[]any{alSym("tc-load"), alSym("gc-major-cnt")},
				},
				40,
				0,
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69728}},
				0,
				alSym("m"),
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69736}},
				0,
				4096,
			},
			[]any{alSym("set!"), alSym("ht"), alSym("m")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("vp"), alSym("i64"), []any{alSym("call"), "rt_alloc", 1040}},
					[]any{alSym("vpp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("vp")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{alSym("$x3"), alSym("vpp"), 0, []any{alSym("$x28"), 1040, 8, 104}, 8, 128},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), 128},
					[]any{alSym("storex"), alSym("val"), alSym("vpp"), alSym("i"), 8, 16, []any{nil}},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{
					alSym("store"),
					alSym("val"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69744}},
					0,
					[]any{alSym("i64->val"), []any{alSym("or"), alSym("vp"), 5}},
				},
			},
		},
	}, []any{
		alSym("$x9"),
		[]any{
			alSym("cap"),
			[]any{alSym("$x6"), alSym("ht"), 0},
			alSym("cnt"),
			[]any{alSym("$x6"), alSym("ht"), 8},
			alSym("vlen"),
			[]any{alSym("$x6"), alSym("ht"), 16},
			alSym("vcap"),
			[]any{alSym("$x6"), alSym("ht"), 24},
		},
		[]any{
			alSym("if"),
			[]any{alSym(">="), alSym("vlen"), alSym("vcap")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("nvcap"),
						[]any{alSym("shl"), alSym("vcap"), 1},
						alSym("nlen"),
						[]any{alSym("shl"), alSym("nvcap"), 1},
						alSym("ntot"),
						[]any{alSym("+"), 16, []any{alSym("shl"), alSym("nvcap"), 4}},
						alSym("nvp"),
						[]any{alSym("call"), "rt_alloc", alSym("ntot")},
					},
					[]any{alSym("nvpp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("nvp")}},
					[]any{
						alSym("old_vv"),
						alSym("val"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69744}},
							0,
						},
					},
					[]any{
						alSym("$x2"),
						alSym("old_p"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("old_vv")}, 5},
						alSym("copy_cnt"),
						[]any{alSym("shl"), alSym("vlen"), 1},
						alSym("i"),
						0,
					},
				},
				[]any{
					alSym("$x3"),
					alSym("nvpp"),
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("ntot"), 8}, 104},
					8,
					alSym("nlen"),
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("nlen")},
					[]any{alSym("storex"), alSym("val"), alSym("nvpp"), alSym("i"), 8, 16, []any{nil}},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("set!"), alSym("i"), 0},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("copy_cnt")},
					[]any{
						alSym("call-void"),
						"rt_rem_slot",
						[]any{alSym("+"), alSym("nvp"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("i"), 3}}},
						[]any{
							alSym("val->i64"),
							[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("old_p")}, alSym("i"), 8, 16},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{
					alSym("store"),
					alSym("val"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69744}},
					0,
					[]any{alSym("i64->val"), []any{alSym("or"), alSym("nvp"), 5}},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ht")}, 24, alSym("nvcap")},
			},
		},
		[]any{alSym("call-void"), "rt_w2s_jev_memo_sync", alSym("ht")},
		[]any{
			alSym("if"),
			[]any{alSym(">="), []any{alSym("shl"), alSym("cnt"), 1}, alSym("cap")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("old_bytes"),
					[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69736}, 0},
					alSym("new_bytes"),
					[]any{alSym("shl"), alSym("old_bytes"), 1},
					alSym("new_cap"),
					[]any{alSym("shl"), alSym("cap"), 1},
					alSym("nmask"),
					[]any{alSym("-"), alSym("new_cap"), 1},
					alSym("nht"),
					[]any{alSym("sys"), alSym("mmap"), 0, alSym("new_bytes"), 3, 34, -1, 0},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("or"), []any{alSym("<="), alSym("nht"), 0}, []any{alSym("u>"), alSym("nht"), -4096}},
					[]any{alSym("call-void"), "rt_w2s_jev_memo_end"},
					[]any{alSym("call-void"), "rt_gc_oom"},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("$x3"),
					[]any{alSym("i64->ptr"), alSym("nht")},
					0,
					alSym("new_cap"),
					8,
					alSym("cnt"),
					16,
					alSym("vlen"),
					24,
					[]any{alSym("$x6"), alSym("ht"), 24},
					32,
					[]any{alSym("$x6"), alSym("ht"), 32},
					40,
					0,
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("oslots"),
						[]any{alSym("+"), alSym("ht"), 48},
						alSym("nslots"),
						[]any{alSym("+"), alSym("nht"), 48},
						alSym("i"),
						0,
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("cap")},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("off"),
								[]any{alSym("shl"), alSym("i"), 4},
								alSym("ek"),
								[]any{alSym("$x6"), alSym("oslots"), alSym("off")},
							},
							[]any{
								alSym("$x12"),
								alSym("ek"),
								[]any{
									alSym("$x8"),
									[]any{
										alSym("ev"),
										[]any{alSym("$x6"), alSym("oslots"), []any{alSym("+"), alSym("off"), 8}},
										alSym("k"),
										[]any{alSym("shr"), alSym("ek"), 3},
										alSym("j"),
										[]any{
											alSym("and"),
											[]any{
												alSym("*"),
												[]any{alSym("xor"), alSym("k"), []any{alSym("shr"), alSym("k"), 30}},
												-7046029254386353131,
											},
											alSym("nmask"),
										},
									},
									[]any{
										alSym("while"),
										[]any{alSym("!="), []any{alSym("$x6"), alSym("nslots"), []any{alSym("shl"), alSym("j"), 4}}, 0},
										[]any{
											alSym("set!"),
											alSym("j"),
											[]any{alSym("and"), []any{alSym("+"), alSym("j"), 1}, alSym("nmask")},
										},
									},
									[]any{
										alSym("$x9"),
										[]any{alSym("noff"), []any{alSym("shl"), alSym("j"), 4}},
										[]any{
											alSym("$x3"),
											[]any{alSym("i64->ptr"), alSym("nslots")},
											alSym("noff"),
											alSym("ek"),
											[]any{alSym("+"), alSym("noff"), 8},
											alSym("ev"),
										},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("sys-void"), alSym("munmap"), alSym("ht"), alSym("old_bytes")},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69728}},
					0,
					alSym("nht"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69736}},
					0,
					alSym("new_bytes"),
				},
				[]any{alSym("$x10"), alSym("ht"), alSym("nht"), alSym("cap"), alSym("new_cap")},
			},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("$x2"),
					alSym("sk"),
					[]any{alSym("val->i64"), alSym("src_val")},
					alSym("mask"),
					[]any{alSym("-"), alSym("cap"), 1},
					alSym("k"),
					[]any{alSym("shr"), alSym("sk"), 3},
					alSym("idx"),
					[]any{
						alSym("and"),
						[]any{
							alSym("*"),
							[]any{alSym("xor"), alSym("k"), []any{alSym("shr"), alSym("k"), 30}},
							-7046029254386353131,
						},
						alSym("mask"),
					},
					alSym("slots"),
					[]any{alSym("+"), alSym("ht"), 48},
				},
				[]any{
					alSym("vv"),
					alSym("val"),
					[]any{
						alSym("load"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69744}},
						0,
					},
				},
				[]any{alSym("vp"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("vv")}, 5}},
			},
			[]any{
				alSym("while"),
				[]any{alSym("=="), 1, 1},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("off"),
						[]any{alSym("shl"), alSym("idx"), 4},
						alSym("ek"),
						[]any{alSym("$x6"), alSym("slots"), alSym("off")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ek"), alSym("sk")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("sidx"),
									alSym("i64"),
									[]any{alSym("-"), []any{alSym("$x6"), alSym("slots"), []any{alSym("+"), alSym("off"), 8}}, 1},
								},
							},
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{alSym("+"), alSym("vp"), []any{alSym("+"), 24, []any{alSym("shl"), alSym("sidx"), 4}}},
								[]any{alSym("val->i64"), alSym("ev_val")},
							},
							[]any{alSym("ret")},
						},
					},
					[]any{
						alSym("$x13"),
						alSym("ek"),
						[]any{
							alSym("progn"),
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{alSym("+"), alSym("vp"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("vlen"), 4}}},
								alSym("sk"),
							},
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{alSym("+"), alSym("vp"), []any{alSym("+"), 24, []any{alSym("shl"), alSym("vlen"), 4}}},
								[]any{alSym("val->i64"), alSym("ev_val")},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("ht")},
								16,
								[]any{alSym("+"), alSym("vlen"), 1},
							},
							[]any{
								alSym("$x3"),
								[]any{alSym("i64->ptr"), alSym("slots")},
								alSym("off"),
								alSym("sk"),
								[]any{alSym("+"), alSym("off"), 8},
								[]any{alSym("+"), alSym("vlen"), 1},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("ht")},
								8,
								[]any{alSym("+"), alSym("cnt"), 1},
							},
							[]any{alSym("ret")},
						},
					},
					[]any{
						alSym("set!"),
						alSym("idx"),
						[]any{alSym("and"), []any{alSym("+"), alSym("idx"), 1}, alSym("mask")},
					},
				},
			},
		},
	}}}, []any{
		alSym("routine"),
		"rt_w2s_jev_rawbox",
		[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("$x7"), alSym("lo"), alSym("hi")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("w"),
				[]any{alSym("val->i64"), alSym("v")},
				alSym("tg"),
				[]any{alSym("and"), alSym("w"), 7},
				alSym("obj"),
				[]any{alSym("-"), alSym("w"), alSym("tg")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("u<"), alSym("obj"), alSym("lo")},
					[]any{alSym("u>="), alSym("obj"), alSym("hi")},
				},
				[]any{alSym("ret"), alSym("v")},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("hdr"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
					alSym("totb"),
					[]any{alSym("shr"), alSym("hdr"), 8},
				},
				[]any{alSym("call-void"), "rt_w2s_jev_charge", alSym("totb")},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("dst"),
						[]any{alSym("call"), "rt_alloc", alSym("totb")},
						alSym("src"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, alSym("tg")},
					},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("dst")},
						[]any{alSym("i64->ptr"), alSym("src")},
						alSym("totb"),
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("res"),
								alSym("val"),
								[]any{alSym("i64->val"), []any{alSym("or"), alSym("dst"), alSym("tg")}},
							},
						},
						[]any{alSym("call-void"), "rt_w2s_jev_memo_put", alSym("v"), alSym("res")},
						[]any{alSym("ret"), alSym("res")},
					},
				},
			},
		},
	}, []any{
		alSym("routine"),
		"rt_w2s_jev_tagbox1",
		[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("$x7"), alSym("lo"), alSym("hi")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("call-void"), "rt_w2s_jev_depth_inc"},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("w0"),
				[]any{alSym("val->i64"), alSym("v")},
				alSym("obj0"),
				[]any{alSym("-"), alSym("w0"), 5},
				alSym("in_jit"),
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("u>="), alSym("obj0"), alSym("lo")},
						[]any{alSym("u<"), alSym("obj0"), alSym("hi")},
					},
					1,
					0,
				},
			},
			[]any{
				alSym("$x12"),
				alSym("in_jit"),
				[]any{
					alSym("$x8"),
					[]any{
						alSym("hdr0"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj0")}, 0},
						alSym("totb"),
						[]any{alSym("shr"), alSym("hdr0"), 8},
					},
					[]any{alSym("call-void"), "rt_w2s_jev_charge", alSym("totb")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("dst"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("dv"), alSym("val"), []any{alSym("i64->val"), []any{alSym("or"), alSym("dst"), 5}}},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("dst")},
							[]any{alSym("i64->ptr"), alSym("obj0")},
							alSym("totb"),
						},
						[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("dst")}, 8, []any{nil}},
						[]any{alSym("call-void"), "rt_w2s_jev_memo_put", alSym("v"), alSym("dv")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("f0"),
									alSym("val"),
									[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("obj0")}, 8},
								},
								[]any{
									alSym("f1"),
									alSym("val"),
									[]any{alSym("call"), "rt_w2s_jev_rec", alSym("f0"), alSym("lo"), alSym("hi")},
								},
							},
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dv")}, 5}, 8},
								[]any{alSym("val->i64"), alSym("f1")},
							},
							[]any{alSym("call-void"), "rt_w2s_jev_depth_dec"},
							[]any{alSym("ret"), alSym("dv")},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("f0"),
						alSym("val"),
						[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("obj0")}, 8},
					},
					[]any{
						alSym("f1"),
						alSym("val"),
						[]any{alSym("call"), "rt_w2s_jev_rec", alSym("f0"), alSym("lo"), alSym("hi")},
					},
					[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("=="),
						[]any{alSym("val->i64"), alSym("f1")},
						[]any{
							alSym("val->i64"),
							[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
						},
					},
					[]any{alSym("call-void"), "rt_w2s_jev_memo_put", alSym("v"), alSym("v")},
					[]any{alSym("call-void"), "rt_w2s_jev_depth_dec"},
					[]any{alSym("ret"), alSym("v")},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("totb"),
						[]any{
							alSym("shr"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
							8,
						},
					},
					[]any{alSym("call-void"), "rt_w2s_jev_charge", alSym("totb")},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("dst"),
							[]any{alSym("call"), "rt_alloc", alSym("totb")},
							alSym("src"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("dst")},
							[]any{alSym("i64->ptr"), alSym("src")},
							alSym("totb"),
						},
						[]any{
							alSym("call-void"),
							"rt_rem_slot",
							[]any{alSym("+"), alSym("dst"), 8},
							[]any{alSym("val->i64"), alSym("f1")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("res"), alSym("val"), []any{alSym("i64->val"), []any{alSym("or"), alSym("dst"), 5}}}},
							[]any{alSym("call-void"), "rt_w2s_jev_memo_put", alSym("v"), alSym("res")},
							[]any{alSym("call-void"), "rt_w2s_jev_depth_dec"},
							[]any{alSym("ret"), alSym("res")},
						},
					},
				},
			},
		},
	}}
}

// Compact Wave 2 sandbox JEV routines (part 3).
// local
func xaAirRtW2sJevG3() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2s_jev_map",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("$x7"), alSym("lo"), alSym("hi")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w2s_jev_depth_inc"},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("obj0"),
					[]any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5},
					alSym("in_jit"),
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("u>="), alSym("obj0"), alSym("lo")},
							[]any{alSym("u<"), alSym("obj0"), alSym("hi")},
						},
						1,
						0,
					},
				},
				[]any{
					alSym("$x12"),
					alSym("in_jit"),
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w2s_jev_charge", 24},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("dst"), alSym("i64"), []any{alSym("call"), "rt_alloc", 24}},
								[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dst")}},
								[]any{alSym("dv"), alSym("val"), []any{alSym("i64->val"), []any{alSym("or"), alSym("dst"), 5}}},
							},
							[]any{
								alSym("$x3"),
								alSym("dp"),
								0,
								6312,
								8,
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj0")}, 8},
							},
							[]any{alSym("store"), alSym("val"), alSym("dp"), 16, []any{nil}},
							[]any{alSym("call-void"), "rt_w2s_jev_memo_put", alSym("v"), alSym("dv")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("r0"),
										alSym("val"),
										[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("obj0")}, 16},
									},
									[]any{
										alSym("r1"),
										alSym("val"),
										[]any{alSym("call"), "rt_w2s_jev_rec", alSym("r0"), alSym("lo"), alSym("hi")},
									},
								},
								[]any{
									alSym("call-void"),
									"rt_rem_slot",
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dv")}, 5}, 16},
									[]any{alSym("val->i64"), alSym("r1")},
								},
								[]any{alSym("call-void"), "rt_w2s_jev_depth_dec"},
								[]any{alSym("ret"), alSym("dv")},
							},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("r0"),
							alSym("val"),
							[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("obj0")}, 16},
						},
						[]any{
							alSym("r1"),
							alSym("val"),
							[]any{alSym("call"), "rt_w2s_jev_rec", alSym("r0"), alSym("lo"), alSym("hi")},
						},
						[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
					},
					[]any{
						alSym("$x11"),
						[]any{
							alSym("=="),
							[]any{alSym("val->i64"), alSym("r1")},
							[]any{
								alSym("val->i64"),
								[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
							},
						},
						[]any{alSym("call-void"), "rt_w2s_jev_memo_put", alSym("v"), alSym("v")},
						[]any{alSym("call-void"), "rt_w2s_jev_depth_dec"},
						[]any{alSym("ret"), alSym("v")},
					},
					[]any{alSym("call-void"), "rt_w2s_jev_charge", 24},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("$x2"),
								alSym("dst"),
								[]any{alSym("call"), "rt_alloc", 24},
								alSym("src"),
								[]any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5},
							},
							[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dst")}},
						},
						[]any{alSym("$x3"), alSym("dp"), 0, 6312, 8, []any{alSym("$x6"), alSym("src"), 8}},
						[]any{
							alSym("call-void"),
							"rt_rem_slot",
							[]any{alSym("+"), alSym("dst"), 16},
							[]any{alSym("val->i64"), alSym("r1")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("res"), alSym("val"), []any{alSym("i64->val"), []any{alSym("or"), alSym("dst"), 5}}}},
							[]any{alSym("call-void"), "rt_w2s_jev_memo_put", alSym("v"), alSym("res")},
							[]any{alSym("call-void"), "rt_w2s_jev_depth_dec"},
							[]any{alSym("ret"), alSym("res")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_jev_hnode",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("$x7"), alSym("lo"), alSym("hi")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w2s_jev_depth_inc"},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("obj0"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5},
						alSym("hdr0"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj0")}, 0},
						alSym("totb"),
						[]any{alSym("shr"), alSym("hdr0"), 8},
						alSym("nslots"),
						[]any{alSym("shr"), []any{alSym("-"), alSym("totb"), 16}, 3},
						alSym("in_jit"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u>="), alSym("obj0"), alSym("lo")},
								[]any{alSym("u<"), alSym("obj0"), alSym("hi")},
							},
							1,
							0,
						},
					},
					[]any{alSym("dv"), alSym("val"), alSym("v")},
					[]any{alSym("$x2"), alSym("cloned"), 0, alSym("k"), 0},
				},
				[]any{
					alSym("$x12"),
					alSym("in_jit"),
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w2s_jev_charge", alSym("totb")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("$x2"),
									alSym("dst"),
									[]any{alSym("call"), "rt_alloc", alSym("totb")},
									alSym("obj"),
									[]any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5},
								},
								[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dst")}},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{
								alSym("$x3"),
								alSym("dp"),
								0,
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
								8,
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("nslots")},
								[]any{alSym("storex"), alSym("val"), alSym("dp"), alSym("i"), 8, 16, []any{nil}},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{
								alSym("$x10"),
								alSym("dv"),
								[]any{alSym("i64->val"), []any{alSym("or"), alSym("dst"), 5}},
								alSym("cloned"),
								1,
							},
							[]any{alSym("call-void"), "rt_w2s_jev_memo_put", alSym("v"), alSym("dv")},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("k"), alSym("nslots")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("src_i"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
							[]any{
								alSym("ov"),
								alSym("val"),
								[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("src_i")}, alSym("k"), 8, 16},
							},
							[]any{
								alSym("nv"),
								alSym("val"),
								[]any{alSym("call"), "rt_w2s_jev_rec", alSym("ov"), alSym("lo"), alSym("hi")},
							},
						},
						[]any{
							alSym("$x13"),
							alSym("cloned"),
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ov2"),
										alSym("val"),
										[]any{
											alSym("loadx"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
											alSym("k"),
											8,
											16,
										},
									},
								},
								[]any{
									alSym("$x11"),
									[]any{
										alSym("!="),
										[]any{alSym("val->i64"), alSym("nv")},
										[]any{alSym("val->i64"), alSym("ov2")},
									},
									[]any{alSym("call-void"), "rt_w2s_jev_charge", alSym("totb")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("$x2"),
												alSym("dst"),
												[]any{alSym("call"), "rt_alloc", alSym("totb")},
												alSym("src2"),
												[]any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5},
											},
											[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dst")}},
											[]any{alSym("j"), alSym("i64"), 0},
										},
										[]any{
											alSym("$x3"),
											alSym("dp"),
											0,
											[]any{alSym("$x6"), alSym("src2"), 0},
											8,
											[]any{alSym("$x6"), alSym("src2"), 8},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("j"), alSym("nslots")},
											[]any{alSym("storex"), alSym("val"), alSym("dp"), alSym("j"), 8, 16, []any{nil}},
											[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
										},
										[]any{
											alSym("$x10"),
											alSym("dv"),
											[]any{alSym("i64->val"), []any{alSym("or"), alSym("dst"), 5}},
											alSym("cloned"),
											1,
											alSym("j"),
											0,
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("j"), alSym("k")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("el_j"),
														alSym("val"),
														[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("src2")}, alSym("j"), 8, 16},
													},
													[]any{alSym("dst_j"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dv")}, 5}},
												},
												[]any{
													alSym("call-void"),
													"rt_rem_slot",
													[]any{alSym("+"), alSym("dst_j"), 16, []any{alSym("*"), alSym("j"), 8}},
													[]any{alSym("val->i64"), alSym("el_j")},
												},
											},
											[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
										},
									},
								},
							},
						},
						[]any{
							alSym("$x12"),
							alSym("cloned"),
							[]any{
								alSym("$x9"),
								[]any{alSym("dst_i"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dv")}, 5}},
								[]any{
									alSym("call-void"),
									"rt_rem_slot",
									[]any{alSym("+"), alSym("dst_i"), 16, []any{alSym("*"), alSym("k"), 8}},
									[]any{alSym("val->i64"), alSym("nv")},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
				},
				[]any{
					alSym("$x13"),
					alSym("in_jit"),
					[]any{alSym("call-void"), "rt_w2s_jev_memo_put", alSym("v"), alSym("dv")},
				},
				[]any{alSym("call-void"), "rt_w2s_jev_depth_dec"},
				[]any{alSym("ret"), alSym("dv")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_jev_vec",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("$x7"), alSym("lo"), alSym("hi")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w2s_jev_depth_inc"},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("obj0"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5},
						alSym("n"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj0")}, 8},
						alSym("totb"),
						[]any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}},
						alSym("in_jit"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u>="), alSym("obj0"), alSym("lo")},
								[]any{alSym("u<"), alSym("obj0"), alSym("hi")},
							},
							1,
							0,
						},
					},
					[]any{alSym("dv"), alSym("val"), alSym("v")},
					[]any{alSym("$x2"), alSym("cloned"), 0, alSym("k"), 0},
				},
				[]any{
					alSym("$x12"),
					alSym("in_jit"),
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w2s_jev_charge", alSym("totb")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("dst"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
								[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dst")}},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{
								alSym("$x3"),
								alSym("dp"),
								0,
								[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 104},
								8,
								alSym("n"),
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("n")},
								[]any{alSym("storex"), alSym("val"), alSym("dp"), alSym("i"), 8, 16, []any{nil}},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{
								alSym("$x10"),
								alSym("dv"),
								[]any{alSym("i64->val"), []any{alSym("or"), alSym("dst"), 5}},
								alSym("cloned"),
								1,
							},
							[]any{alSym("call-void"), "rt_w2s_jev_memo_put", alSym("v"), alSym("dv")},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("k"), alSym("n")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("src_i"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
							[]any{
								alSym("ov"),
								alSym("val"),
								[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("src_i")}, alSym("k"), 8, 16},
							},
							[]any{
								alSym("nv"),
								alSym("val"),
								[]any{alSym("call"), "rt_w2s_jev_rec", alSym("ov"), alSym("lo"), alSym("hi")},
							},
						},
						[]any{
							alSym("$x13"),
							alSym("cloned"),
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ov2"),
										alSym("val"),
										[]any{
											alSym("loadx"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
											alSym("k"),
											8,
											16,
										},
									},
								},
								[]any{
									alSym("$x11"),
									[]any{
										alSym("!="),
										[]any{alSym("val->i64"), alSym("nv")},
										[]any{alSym("val->i64"), alSym("ov2")},
									},
									[]any{alSym("call-void"), "rt_w2s_jev_charge", alSym("totb")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("$x2"),
												alSym("dst"),
												[]any{alSym("call"), "rt_alloc", alSym("totb")},
												alSym("src2"),
												[]any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5},
											},
											[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dst")}},
											[]any{alSym("j"), alSym("i64"), 0},
										},
										[]any{
											alSym("$x3"),
											alSym("dp"),
											0,
											[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 104},
											8,
											alSym("n"),
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("j"), alSym("n")},
											[]any{alSym("storex"), alSym("val"), alSym("dp"), alSym("j"), 8, 16, []any{nil}},
											[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
										},
										[]any{
											alSym("$x10"),
											alSym("dv"),
											[]any{alSym("i64->val"), []any{alSym("or"), alSym("dst"), 5}},
											alSym("cloned"),
											1,
											alSym("j"),
											0,
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("j"), alSym("k")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("el_j"),
														alSym("val"),
														[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("src2")}, alSym("j"), 8, 16},
													},
													[]any{alSym("dst_j"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dv")}, 5}},
												},
												[]any{
													alSym("call-void"),
													"rt_rem_slot",
													[]any{alSym("+"), alSym("dst_j"), 16, []any{alSym("*"), alSym("j"), 8}},
													[]any{alSym("val->i64"), alSym("el_j")},
												},
											},
											[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
										},
									},
								},
							},
						},
						[]any{
							alSym("$x12"),
							alSym("cloned"),
							[]any{
								alSym("$x9"),
								[]any{alSym("dst_i"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dv")}, 5}},
								[]any{
									alSym("call-void"),
									"rt_rem_slot",
									[]any{alSym("+"), alSym("dst_i"), 16, []any{alSym("*"), alSym("k"), 8}},
									[]any{alSym("val->i64"), alSym("nv")},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
				},
				[]any{
					alSym("$x13"),
					alSym("in_jit"),
					[]any{alSym("call-void"), "rt_w2s_jev_memo_put", alSym("v"), alSym("dv")},
				},
				[]any{alSym("call-void"), "rt_w2s_jev_depth_dec"},
				[]any{alSym("ret"), alSym("dv")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_jev_pair_mark_clean",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("clean_cnt"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("p"), alSym("val"), alSym("v")}, []any{alSym("i"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("clean_cnt")},
					[]any{alSym("call-void"), "rt_w2s_jev_memo_put", alSym("p"), alSym("p")},
					[]any{
						alSym("set!"),
						alSym("p"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("p")}, 1}},
							16,
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
			},
			[]any{alSym("call-void"), "rt_w2s_jev_depth_dec"},
			[]any{alSym("ret"), alSym("v")},
		},
	}
}

// Compact Wave 2 sandbox JEV routines (part 4).
// local
func xaAirRtW2sJevG4() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w2s_jev_pair_copy_prefix",
		[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("clean_cnt"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("val"), alSym("val")},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("head_res"), alSym("val"), []any{nil}},
				[]any{alSym("prev"), alSym("val"), []any{nil}},
				[]any{alSym("p"), alSym("val"), alSym("v")},
				[]any{alSym("i"), alSym("i64"), 0},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("i"), alSym("clean_cnt")},
				[]any{alSym("call-void"), "rt_w2s_jev_charge", 24},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("hd"),
							alSym("val"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("p")}, 1}},
								8,
							},
						},
						[]any{alSym("nc"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("hd"), []any{nil}}},
					},
					[]any{alSym("call-void"), "rt_w2s_jev_memo_put", alSym("p"), alSym("nc")},
					[]any{
						alSym("set!"),
						alSym("p"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("p")}, 1}},
							16,
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("val->i64"), alSym("prev")}, 7},
						[]any{alSym("set!"), alSym("head_res"), alSym("nc")},
						[]any{
							alSym("call-void"),
							"rt_rem_slot",
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("prev")}, 1}, 16},
							[]any{alSym("val->i64"), alSym("nc")},
						},
					},
					[]any{alSym("set!"), alSym("prev"), alSym("nc")},
				},
				[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
			},
			[]any{alSym("ret"), alSym("head_res"), alSym("prev")},
		},
	}, []any{
		alSym("routine"),
		"rt_w2s_jev_pair_finish_prefix",
		[]any{
			[]any{alSym("v"), alSym("val")},
			[]any{alSym("clean_cnt"), alSym("i64")},
			[]any{alSym("tail"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("head_res"), alSym("val"), []any{nil}},
				[]any{alSym("prev"), alSym("val"), []any{nil}},
			},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("hp"), alSym("val")}, []any{alSym("pv"), alSym("val")}},
				[]any{alSym("call"), "rt_w2s_jev_pair_copy_prefix", alSym("v"), alSym("clean_cnt")},
				[]any{alSym("$x10"), alSym("head_res"), alSym("hp"), alSym("prev"), alSym("pv")},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("val->i64"), alSym("prev")}, 7},
				[]any{alSym("set!"), alSym("head_res"), alSym("tail")},
				[]any{
					alSym("call-void"),
					"rt_rem_slot",
					[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("prev")}, 1}, 16},
					[]any{alSym("val->i64"), alSym("tail")},
				},
			},
			[]any{alSym("call-void"), "rt_w2s_jev_depth_dec"},
			[]any{alSym("ret"), alSym("head_res")},
		},
	}, []any{
		alSym("routine"),
		"rt_w2s_jev_pair",
		[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("$x7"), alSym("lo"), alSym("hi")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("call-void"), "rt_w2s_jev_depth_inc"},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("cur"), alSym("val"), alSym("v")},
				[]any{alSym("$x2"), alSym("clean_cnt"), 0, alSym("dirty_has_eh"), 0},
				[]any{alSym("first_eh"), alSym("val"), []any{nil}},
			},
			[]any{
				alSym("while"),
				[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
				[]any{
					alSym("$x9"),
					[]any{alSym("obj"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("u>="), alSym("obj"), alSym("lo")},
							[]any{alSym("u<"), alSym("obj"), alSym("hi")},
						},
						[]any{alSym("break")},
					},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("cached"), alSym("val")}, []any{alSym("hit"), alSym("i64")}},
						[]any{alSym("call"), "rt_w2s_jev_memo_get", alSym("cur")},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("hit"), 0},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("val->i64"), alSym("cached")},
									[]any{alSym("val->i64"), alSym("cur")},
								},
								[]any{alSym("tailcall"), "rt_w2s_jev_pair_mark_clean", alSym("v"), alSym("clean_cnt")},
								[]any{
									alSym("tailcall"),
									"rt_w2s_jev_pair_finish_prefix",
									alSym("v"),
									alSym("clean_cnt"),
									alSym("cached"),
								},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("hd"),
								alSym("val"),
								[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
							},
							[]any{
								alSym("eh"),
								alSym("val"),
								[]any{alSym("call"), "rt_w2s_jev_rec", alSym("hd"), alSym("lo"), alSym("hi")},
							},
							[]any{
								alSym("hd2"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
									8,
								},
							},
						},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("!="),
								[]any{alSym("val->i64"), alSym("eh")},
								[]any{alSym("val->i64"), alSym("hd2")},
							},
							[]any{alSym("$x10"), alSym("first_eh"), alSym("eh"), alSym("dirty_has_eh"), 1},
							[]any{alSym("break")},
						},
						[]any{alSym("$x23"), alSym("clean_cnt"), 1},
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
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("acc"),
							alSym("val"),
							[]any{alSym("call"), "rt_w2s_jev_rec", alSym("cur"), alSym("lo"), alSym("hi")},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{alSym("val->i64"), alSym("acc")},
							[]any{alSym("val->i64"), alSym("cur")},
						},
						[]any{alSym("tailcall"), "rt_w2s_jev_pair_mark_clean", alSym("v"), alSym("clean_cnt")},
						[]any{
							alSym("tailcall"),
							"rt_w2s_jev_pair_finish_prefix",
							alSym("v"),
							alSym("clean_cnt"),
							alSym("acc"),
						},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("head_res"), alSym("val"), []any{nil}},
					[]any{alSym("prev"), alSym("val"), []any{nil}},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("hp"), alSym("val")}, []any{alSym("pv"), alSym("val")}},
					[]any{alSym("call"), "rt_w2s_jev_pair_copy_prefix", alSym("v"), alSym("clean_cnt")},
					[]any{alSym("$x10"), alSym("head_res"), alSym("hp"), alSym("prev"), alSym("pv")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("dirty_has_eh"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w2s_jev_charge", 24},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("nc"),
									alSym("val"),
									[]any{alSym("call"), "rt_b_cons", alSym("first_eh"), []any{nil}},
								},
							},
							[]any{alSym("call-void"), "rt_w2s_jev_memo_put", alSym("cur"), alSym("nc")},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("val->i64"), alSym("prev")}, 7},
								[]any{alSym("set!"), alSym("head_res"), alSym("nc")},
								[]any{
									alSym("call-void"),
									"rt_rem_slot",
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("prev")}, 1}, 16},
									[]any{alSym("val->i64"), alSym("nc")},
								},
							},
							[]any{
								alSym("$x10"),
								alSym("prev"),
								alSym("nc"),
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
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("cached"), alSym("val")}, []any{alSym("hit"), alSym("i64")}},
						[]any{alSym("call"), "rt_w2s_jev_memo_get", alSym("cur")},
						[]any{
							alSym("$x11"),
							[]any{alSym("!="), alSym("hit"), 0},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("val->i64"), alSym("prev")}, 7},
								[]any{alSym("set!"), alSym("head_res"), alSym("cached")},
								[]any{
									alSym("call-void"),
									"rt_rem_slot",
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("prev")}, 1}, 16},
									[]any{alSym("val->i64"), alSym("cached")},
								},
							},
							[]any{alSym("call-void"), "rt_w2s_jev_depth_dec"},
							[]any{alSym("ret"), alSym("head_res")},
						},
					},
					[]any{alSym("call-void"), "rt_w2s_jev_charge", 24},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("nc"), alSym("val"), []any{alSym("call"), "rt_b_cons", []any{nil}, []any{nil}}}},
						[]any{alSym("call-void"), "rt_w2s_jev_memo_put", alSym("cur"), alSym("nc")},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("val->i64"), alSym("prev")}, 7},
							[]any{alSym("set!"), alSym("head_res"), alSym("nc")},
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("prev")}, 1}, 16},
								[]any{alSym("val->i64"), alSym("nc")},
							},
						},
						[]any{alSym("set!"), alSym("prev"), alSym("nc")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("hd"),
									alSym("val"),
									[]any{
										alSym("load"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
										8,
									},
								},
								[]any{
									alSym("eh"),
									alSym("val"),
									[]any{alSym("call"), "rt_w2s_jev_rec", alSym("hd"), alSym("lo"), alSym("hi")},
								},
							},
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nc")}, 1}, 8},
								[]any{alSym("val->i64"), alSym("eh")},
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
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("acc"),
							alSym("val"),
							[]any{alSym("call"), "rt_w2s_jev_rec", alSym("cur"), alSym("lo"), alSym("hi")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("val->i64"), alSym("prev")}, 7},
						[]any{alSym("set!"), alSym("head_res"), alSym("acc")},
						[]any{
							alSym("call-void"),
							"rt_rem_slot",
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("prev")}, 1}, 16},
							[]any{alSym("val->i64"), alSym("acc")},
						},
					},
					[]any{alSym("call-void"), "rt_w2s_jev_depth_dec"},
					[]any{alSym("ret"), alSym("head_res")},
				},
			},
		},
	}}
}

// Compact Wave 2 sandbox JEV routines (part 5).
// local
func xaAirRtW2sJevG5() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2s_jev_rec",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("$x7"), alSym("lo"), alSym("hi")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("v")},
					alSym("tg"),
					[]any{alSym("and"), alSym("w"), 7},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 0}, []any{alSym("=="), alSym("w"), 7}},
					[]any{alSym("ret"), alSym("v")},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("tc"),
						[]any{alSym("tc-load"), alSym("base")},
						alSym("bud"),
						[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 472}, 0},
					},
					[]any{
						alSym("$x12"),
						alSym("bud"),
						[]any{
							alSym("$x9"),
							[]any{alSym("nb"), []any{alSym("-"), alSym("bud"), 1}},
							[]any{
								alSym("$x11"),
								[]any{alSym("<="), alSym("nb"), 0},
								[]any{alSym("call-void"), "rt_w2s_jev_memo_end"},
								[]any{alSym("call-void"), "rt_sandbox_mem_err"},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 472}},
								0,
								alSym("nb"),
							},
						},
					},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("=="), alSym("tg"), 4},
					[]any{alSym("call-void"), "rt_w2s_jev_memo_end"},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_clo_jit"}},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("obj"),
						[]any{alSym("-"), alSym("w"), alSym("tg")},
						alSym("in_jit"),
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u>="), alSym("obj"), alSym("lo")},
								[]any{alSym("u<"), alSym("obj"), alSym("hi")},
							},
							1,
							0,
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 3},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("sv"),
									alSym("val"),
									[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
								},
								[]any{alSym("so"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("sv")}, 2}},
							},
							[]any{
								alSym("$x11"),
								[]any{
									alSym("or"),
									[]any{alSym("!="), alSym("in_jit"), 0},
									[]any{
										alSym("and"),
										[]any{alSym("u>="), alSym("so"), alSym("lo")},
										[]any{alSym("u<"), alSym("so"), alSym("hi")},
									},
								},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("cached"), alSym("val")}, []any{alSym("hit"), alSym("i64")}},
									[]any{alSym("call"), "rt_w2s_jev_memo_get", alSym("v")},
									[]any{alSym("if"), []any{alSym("!="), alSym("hit"), 0}, []any{alSym("ret"), alSym("cached")}},
								},
								[]any{
									alSym("$x8"),
									[]any{
										alSym("slen"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("so")}, 8},
										alSym("chgb"),
										[]any{alSym("+"), 32, []any{alSym("and"), []any{alSym("+"), alSym("slen"), 24}, -8}},
									},
									[]any{alSym("call-void"), "rt_w2s_jev_charge", alSym("chgb")},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("res"), alSym("val"), []any{alSym("call"), "rt_b_string_to_symbol", alSym("sv")}}},
										[]any{alSym("call-void"), "rt_w2s_jev_memo_put", alSym("v"), alSym("res")},
										[]any{alSym("ret"), alSym("res")},
									},
								},
							},
							[]any{alSym("ret"), alSym("v")},
						},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("=="), alSym("tg"), 6},
						[]any{alSym("$x13"), alSym("in_jit"), []any{alSym("ret"), alSym("v")}},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("cached"), alSym("val")}, []any{alSym("hit"), alSym("i64")}},
							[]any{alSym("call"), "rt_w2s_jev_memo_get", alSym("v")},
							[]any{alSym("if"), []any{alSym("!="), alSym("hit"), 0}, []any{alSym("ret"), alSym("cached")}},
						},
						[]any{alSym("tailcall"), "rt_w2s_jev_rawbox", alSym("v"), alSym("lo"), alSym("hi")},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("=="), alSym("tg"), 2},
						[]any{alSym("$x13"), alSym("in_jit"), []any{alSym("ret"), alSym("v")}},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("cached"), alSym("val")}, []any{alSym("hit"), alSym("i64")}},
							[]any{alSym("call"), "rt_w2s_jev_memo_get", alSym("v")},
							[]any{alSym("if"), []any{alSym("!="), alSym("hit"), 0}, []any{alSym("ret"), alSym("cached")}},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("slen"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
								alSym("chgb"),
								[]any{alSym("and"), []any{alSym("+"), alSym("slen"), 24}, -8},
							},
							[]any{alSym("call-void"), "rt_w2s_jev_charge", alSym("chgb")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("res"),
										alSym("val"),
										[]any{alSym("call"), "rt_w2s_str_from_buf", []any{alSym("+"), alSym("obj"), 16}, alSym("slen")},
									},
								},
								[]any{alSym("call-void"), "rt_w2s_jev_memo_put", alSym("v"), alSym("res")},
								[]any{alSym("ret"), alSym("res")},
							},
						},
					},
					[]any{
						alSym("$x11"),
						[]any{alSym("=="), alSym("tg"), 1},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("cached"), alSym("val")}, []any{alSym("hit"), alSym("i64")}},
							[]any{alSym("call"), "rt_w2s_jev_memo_get", alSym("v")},
							[]any{alSym("if"), []any{alSym("!="), alSym("hit"), 0}, []any{alSym("ret"), alSym("cached")}},
						},
						[]any{alSym("tailcall"), "rt_w2s_jev_pair", alSym("v"), alSym("lo"), alSym("hi")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 5},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("sub"),
								[]any{
									alSym("and"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
									248,
								},
							},
							[]any{
								alSym("$x11"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("sub"), 56},
									[]any{alSym("=="), alSym("sub"), 72},
									[]any{alSym("=="), alSym("sub"), 88},
									[]any{alSym("=="), alSym("sub"), 136},
									[]any{alSym("=="), alSym("sub"), 184},
									[]any{alSym("=="), alSym("sub"), 208},
									[]any{alSym("=="), alSym("sub"), 216},
									[]any{alSym("=="), alSym("sub"), 248},
								},
								[]any{alSym("$x13"), alSym("in_jit"), []any{alSym("ret"), alSym("v")}},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("cached"), alSym("val")}, []any{alSym("hit"), alSym("i64")}},
									[]any{alSym("call"), "rt_w2s_jev_memo_get", alSym("v")},
									[]any{alSym("if"), []any{alSym("!="), alSym("hit"), 0}, []any{alSym("ret"), alSym("cached")}},
								},
								[]any{alSym("tailcall"), "rt_w2s_jev_rawbox", alSym("v"), alSym("lo"), alSym("hi")},
							},
							[]any{
								alSym("$x11"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("sub"), 104},
									[]any{alSym("=="), alSym("sub"), 232},
									[]any{alSym("=="), alSym("sub"), 168},
									[]any{alSym("=="), alSym("sub"), 40},
									[]any{alSym("=="), alSym("sub"), 64},
									[]any{alSym("=="), alSym("sub"), 120},
									[]any{alSym("=="), alSym("sub"), 152},
									[]any{alSym("=="), alSym("sub"), 176},
									[]any{alSym("=="), alSym("sub"), 200},
								},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("cached"), alSym("val")}, []any{alSym("hit"), alSym("i64")}},
									[]any{alSym("call"), "rt_w2s_jev_memo_get", alSym("v")},
									[]any{alSym("if"), []any{alSym("!="), alSym("hit"), 0}, []any{alSym("ret"), alSym("cached")}},
								},
								[]any{
									alSym("$x16"),
									[]any{alSym("=="), alSym("sub"), 104},
									"rt_w2s_jev_vec",
									alSym("v"),
									alSym("lo"),
									alSym("hi"),
								},
								[]any{
									alSym("$x16"),
									[]any{alSym("=="), alSym("sub"), 232},
									"rt_w2s_jev_hnode",
									alSym("v"),
									alSym("lo"),
									alSym("hi"),
								},
								[]any{
									alSym("$x16"),
									[]any{alSym("=="), alSym("sub"), 168},
									"rt_w2s_jev_map",
									alSym("v"),
									alSym("lo"),
									alSym("hi"),
								},
								[]any{alSym("tailcall"), "rt_w2s_jev_tagbox1", alSym("v"), alSym("lo"), alSym("hi")},
							},
						},
					},
					[]any{alSym("ret"), alSym("v")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_jit_evacuate_val",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("$x7"), alSym("lo"), alSym("hi")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{alSym("call"), "rt_ext_bytes_prescan_no_host_chk", []any{alSym("val->i64"), alSym("v")}},
					0,
				},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("v")},
					alSym("tg"),
					[]any{alSym("and"), alSym("w"), 7},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 0}, []any{alSym("=="), alSym("w"), 7}},
					[]any{alSym("ret"), alSym("v")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("res"),
							alSym("val"),
							[]any{alSym("call"), "rt_w2s_jev_rec", alSym("v"), alSym("lo"), alSym("hi")},
						},
					},
					[]any{alSym("call-void"), "rt_w2s_jev_memo_end"},
					[]any{alSym("ret"), alSym("res")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_cleanup_jit_chain",
			[]any{[]any{alSym("stop_node"), alSym("i64")}, []any{alSym("kept_in"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{alSym("kept"), alSym("val"), alSym("kept_in")},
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
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("node"), 0},
								[]any{alSym("=="), alSym("node"), alSym("stop_node")},
							},
							[]any{alSym("break")},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 448}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 472}},
							0,
							0,
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65528}},
							0,
							0,
						},
						[]any{
							alSym("set!"),
							alSym("kept"),
							[]any{
								alSym("call"),
								"rt_jit_evacuate_val",
								alSym("kept"),
								alSym("node"),
								[]any{alSym("+"), alSym("node"), 33554432},
							},
						},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("nxt"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), 33554424}},
									0,
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
								0,
								alSym("nxt"),
							},
							[]any{alSym("sys-void"), alSym("munmap"), alSym("node"), 33554432},
						},
					},
				},
				[]any{alSym("ret"), alSym("kept")},
			},
		},
	}
}

// Compact Wave 2 sandbox core routines (part 1).
// local
func xaAirRtW2sSbG1() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_sb_parse_cap_tok",
			[]any{[]any{alSym("$x7"), alSym("buf"), alSym("n")}},
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("buf")}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 2},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("c0"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), 0}},
							alSym("c1"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), 1}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("=="), alSym("c0"), 105}, []any{alSym("=="), alSym("c1"), 111}},
							[]any{alSym("ret"), 1},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("=="), alSym("c0"), 102}, []any{alSym("=="), alSym("c1"), 115}},
							[]any{alSym("ret"), 6},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 3},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("c0"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), 0}},
							alSym("c1"),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), 1}},
							alSym("c2"),
							[]any{alSym("$x5"), alSym("p"), 2},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("c0"), 110},
								[]any{alSym("=="), alSym("c1"), 101},
								[]any{alSym("=="), alSym("c2"), 116},
							},
							[]any{alSym("ret"), 8},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("c0"), 106},
								[]any{alSym("=="), alSym("c1"), 105},
								[]any{alSym("=="), alSym("c2"), 116},
							},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("c0"), 102},
								[]any{alSym("=="), alSym("c1"), 102},
								[]any{alSym("=="), alSym("c2"), 105},
							},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("c0"), 116},
								[]any{alSym("=="), alSym("c1"), 114},
								[]any{alSym("=="), alSym("c2"), 121},
							},
							[]any{alSym("ret"), 128},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("c0"), 100},
								[]any{alSym("=="), alSym("c1"), 121},
								[]any{alSym("=="), alSym("c2"), 110},
							},
							[]any{alSym("ret"), 256},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 4},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), 0}},
								101,
							},
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), 1}},
								120,
							},
							[]any{alSym("=="), []any{alSym("$x5"), alSym("p"), 2}, 101},
							[]any{alSym("=="), []any{alSym("$x5"), alSym("p"), 3}, 99},
						},
						[]any{alSym("ret"), 16},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("=="), alSym("n"), 5},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), 0}},
								102,
							},
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), 1}},
								115,
							},
							[]any{alSym("=="), []any{alSym("$x5"), alSym("p"), 2}, 45},
							[]any{alSym("=="), []any{alSym("$x5"), alSym("p"), 3}, 114},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("c4"), []any{alSym("$x5"), alSym("p"), 4}},
							[]any{alSym("if"), []any{alSym("=="), alSym("c4"), 111}, []any{alSym("ret"), 2}},
							[]any{alSym("if"), []any{alSym("=="), alSym("c4"), 119}, []any{alSym("ret"), 6}},
						},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 6},
					[]any{
						alSym("$x14"),
						[]any{
							alSym("and"),
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), 0}},
								97,
							},
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), 1}},
								99,
							},
							[]any{alSym("=="), []any{alSym("$x5"), alSym("p"), 2}, 116},
							[]any{alSym("=="), []any{alSym("$x5"), alSym("p"), 3}, 111},
							[]any{alSym("=="), []any{alSym("$x5"), alSym("p"), 4}, 114},
							[]any{alSym("=="), []any{alSym("$x5"), alSym("p"), 5}, 115},
						},
						32,
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_sb_is_all_str",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("i64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
					[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("obj")}},
					[]any{alSym("slen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 8}},
				},
				[]any{
					alSym("$x14"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("slen"), 1},
						[]any{alSym("=="), []any{alSym("$x5"), alSym("sp"), 16}, 42},
					},
					191,
				},
				[]any{
					alSym("$x14"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("slen"), 3},
						[]any{alSym("=="), []any{alSym("$x5"), alSym("sp"), 16}, 97},
						[]any{alSym("=="), []any{alSym("$x5"), alSym("sp"), 17}, 108},
						[]any{alSym("=="), []any{alSym("$x5"), alSym("sp"), 18}, 108},
					},
					191,
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2s_sb_parse_str_csv",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("obj"),
					[]any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2},
					alSym("slen"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
					alSym("base_p"),
					[]any{alSym("+"), alSym("obj"), 16},
					alSym("i"),
					0,
					alSym("mask"),
					0,
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("slen")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("start"), alSym("i64"), alSym("i")}},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{alSym("<"), alSym("i"), alSym("slen")},
								[]any{
									alSym("!="),
									[]any{alSym("$x5"), []any{alSym("i64->ptr"), alSym("base_p")}, alSym("i")},
									44,
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{
							alSym("set!"),
							alSym("mask"),
							[]any{
								alSym("or"),
								alSym("mask"),
								[]any{
									alSym("call"),
									"rt_sb_parse_cap_tok",
									[]any{alSym("+"), alSym("base_p"), alSym("start")},
									[]any{alSym("-"), alSym("i"), alSym("start")},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), alSym("mask")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_sb_parse_caps",
			[]any{[]any{alSym("caps"), alSym("val")}},
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("w"),
					[]any{alSym("val->i64"), alSym("caps")},
					alSym("tg"),
					[]any{alSym("and"), alSym("w"), 7},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("w"), 7}, []any{alSym("ret"), 0}},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 2}, []any{alSym("=="), alSym("tg"), 3}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("sv"),
								alSym("val"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("tg"), 2},
									alSym("caps"),
									[]any{
										alSym("load"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 3}},
										8,
									},
								},
							},
							[]any{alSym("allm"), alSym("i64"), []any{alSym("call"), "rt_w2s_sb_is_all_str", alSym("sv")}},
						},
						[]any{alSym("$x12"), alSym("allm"), []any{alSym("ret"), alSym("allm")}},
						[]any{alSym("tailcall"), "rt_w2s_sb_parse_str_csv", alSym("sv")},
					},
				},
				[]any{alSym("if"), []any{alSym("!="), alSym("tg"), 1}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("hd"),
							alSym("val"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 1}},
								8,
							},
						},
						[]any{
							alSym("tl"),
							alSym("val"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 1}},
								16,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("val->i64"), alSym("tl")}, 7},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("hw"),
								[]any{alSym("val->i64"), alSym("hd")},
								alSym("htg"),
								[]any{alSym("and"), alSym("hw"), 7},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("=="), alSym("htg"), 2}, []any{alSym("=="), alSym("htg"), 3}},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("sv"),
											alSym("val"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("htg"), 2},
												alSym("hd"),
												[]any{
													alSym("load"),
													alSym("val"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("hw"), 3}},
													8,
												},
											},
										},
										[]any{alSym("allm"), alSym("i64"), []any{alSym("call"), "rt_w2s_sb_is_all_str", alSym("sv")}},
									},
									[]any{alSym("$x12"), alSym("allm"), []any{alSym("ret"), alSym("allm")}},
									[]any{
										alSym("ret"),
										[]any{
											alSym("call"),
											"rt_sb_parse_cap_tok",
											[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("sv")}, 2}, 16},
											[]any{alSym("$x6"), []any{alSym("-"), []any{alSym("val->i64"), alSym("sv")}, 2}, 8},
										},
									},
								},
							},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("cur"), alSym("val"), alSym("caps")}, []any{alSym("mask"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("el"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
											8,
										},
									},
									[]any{
										alSym("$x2"),
										alSym("ew"),
										[]any{alSym("val->i64"), alSym("el")},
										alSym("etg"),
										[]any{alSym("and"), alSym("ew"), 7},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("=="), alSym("etg"), 2}, []any{alSym("=="), alSym("etg"), 3}},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("sv"),
												alSym("val"),
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("etg"), 2},
													alSym("el"),
													[]any{
														alSym("load"),
														alSym("val"),
														[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ew"), 3}},
														8,
													},
												},
											},
										},
										[]any{
											alSym("set!"),
											alSym("mask"),
											[]any{
												alSym("or"),
												alSym("mask"),
												[]any{
													alSym("call"),
													"rt_sb_parse_cap_tok",
													[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("sv")}, 2}, 16},
													[]any{alSym("$x6"), []any{alSym("-"), []any{alSym("val->i64"), alSym("sv")}, 2}, 8},
												},
											},
										},
									},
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
						[]any{alSym("ret"), alSym("mask")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_aot_jit_call",
			[]any{
				[]any{alSym("forms"), alSym("val")},
				[]any{alSym("fn_name"), alSym("val")},
				[]any{alSym("args"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x11"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_sb_jitcall"}},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fn_name")}, 7}, 2},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_not_str"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{alSym("call-void"), "rt_w2s_check_no_nul", alSym("fn_name")},
			[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_nojit"}},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("routine"),
			"rt_aot_jit_cli_exec",
			[]any{
				[]any{alSym("forms"), alSym("val")},
				[]any{alSym("fn_name"), alSym("i64")},
				[]any{alSym("args"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_nojit"}},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("routine"),
			"rt_aot_jit_unwind",
			[]any{[]any{alSym("msg"), alSym("val")}},
			alSym("val"),
			[]any{alSym("ret"), alSym("msg")},
		},
	}
}

// Compact Wave 2 sandbox core routines (part 2).
// local
func xaAirRtW2sSbG2() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_sb_unlock_locks_nopar",
			[]any{[]any{alSym("msg"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("tc"),
					[]any{alSym("tc-load"), alSym("base")},
					alSym("locks"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 432}},
						0,
					},
				},
				[]any{
					alSym("$x12"),
					alSym("locks"),
					[]any{
						alSym("progn"),
						[]any{
							alSym("$x12"),
							[]any{alSym("and"), alSym("locks"), 1},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_perm_lock"}},
								0,
								0,
							},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("and"), alSym("locks"), 2},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_sym_lock"}},
								0,
								0,
							},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("and"), alSym("locks"), 4},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_lock"}},
								0,
								0,
							},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("and"), alSym("locks"), 8},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_lock"}},
								0,
								0,
							},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("and"), alSym("locks"), 16},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_ux_fd_lock"}},
								0,
								0,
							},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("and"), alSym("locks"), 32},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_lock"}},
								0,
								0,
							},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("and"), alSym("locks"), 64},
							[]any{
								alSym("store-rel"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_peer_lock"}},
								0,
								0,
							},
						},
					},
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
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 440}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 448}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 456}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 464}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 472}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 496}},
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
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 63400}},
					0,
					0,
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65528}},
					0,
					0,
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("jht"),
						[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69728}, 0},
						alSym("jhsz"),
						[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69736}, 0},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69728}},
						0,
						0,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69736}},
						0,
						0,
					},
					[]any{
						alSym("store"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69744}},
						0,
						[]any{nil},
					},
					[]any{
						alSym("$x12"),
						alSym("jht"),
						[]any{alSym("sys-void"), alSym("munmap"), alSym("jht"), alSym("jhsz")},
					},
				},
				[]any{alSym("tc-store"), alSym("is-major"), 0},
				[]any{alSym("tc-store"), alSym("mv-count"), 0},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("mv"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 232}}}},
					[]any{alSym("store"), alSym("val"), alSym("mv"), 0, []any{nil}},
					[]any{alSym("store"), alSym("val"), alSym("mv"), 8, []any{nil}},
					[]any{alSym("store"), alSym("val"), alSym("mv"), 16, []any{nil}},
					[]any{alSym("store"), alSym("val"), alSym("mv"), 24, []any{nil}},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("maddr"),
						[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 88}, 0},
						alSym("msz"),
						[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 312}, 0},
					},
					[]any{
						alSym("$x12"),
						alSym("maddr"),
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
							[]any{alSym("sys-void"), alSym("munmap"), alSym("maddr"), alSym("msz")},
						},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("ebuf"),
						[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 65504}, 0},
						alSym("esz"),
						[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 65512}, 0},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65504}},
						0,
						0,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65512}},
						0,
						0,
					},
					[]any{
						alSym("$x12"),
						alSym("ebuf"),
						[]any{alSym("sys-void"), alSym("munmap"), alSym("ebuf"), alSym("esz")},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("fdp1"), []any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 65520}, 0}},
					[]any{
						alSym("$x12"),
						alSym("fdp1"),
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
								0,
								0,
							},
							[]any{alSym("sys-void"), alSym("close"), []any{alSym("-"), alSym("fdp1"), 1}},
						},
					},
				},
			},
		},
	}
}

// Compact Wave 2 sandbox core routines (part 3).
// local
func xaAirRtW2sSbG3() any {
	return []any{[]any{alSym("routine"), "rt_b_xa_jit_call", []any{
		[]any{alSym("forms"), alSym("val")},
		[]any{alSym("fn_name"), alSym("val")},
		[]any{alSym("args"), alSym("val")},
	}, alSym("->"), []any{alSym("val")}, []any{
		alSym("$x11"),
		[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
		[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_sb_jitcall"}},
		[]any{alSym("ret"), []any{nil}},
	}, []any{
		alSym("if"),
		[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fn_name")}, 7}, 2},
		[]any{
			alSym("progn"),
			[]any{alSym("call-void"), "rt_err_not_str"},
			[]any{alSym("ret"), []any{nil}},
		},
	}, []any{alSym("call-void"), "rt_w2s_check_no_nul", alSym("fn_name")}, []any{alSym("let"), []any{
		[]any{
			alSym("comp_clo"),
			alSym("val"),
			[]any{
				alSym("call"),
				"rt_w2s_host_export_cached",
				8,
				[]any{
					alSym("+"),
					[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_jit_comp"}}, 2},
					16,
				},
			},
		},
	}, []any{
		alSym("$x11"),
		[]any{alSym("=="), []any{alSym("val->i64"), alSym("comp_clo")}, 0},
		[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_nojit"}},
		[]any{alSym("ret"), []any{nil}},
	}, []any{alSym("$x8"), []any{
		alSym("tc"),
		[]any{alSym("tc-load"), alSym("base")},
		alSym("sb0"),
		[]any{alSym("tc-load"), alSym("sandbox")},
		alSym("saved_jrs"),
		[]any{
			alSym("load"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 280}},
			0,
		},
		alSym("saved_jre"),
		[]any{
			alSym("load"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 288}},
			0,
		},
		alSym("saved_exp"),
		[]any{
			alSym("load"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 296}},
			0,
		},
		alSym("saved_ini"),
		[]any{
			alSym("load"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 304}},
			0,
		},
		alSym("saved_480"),
		[]any{
			alSym("load"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 480}},
			0,
		},
		alSym("saved_488"),
		[]any{
			alSym("load"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 488}},
			0,
		},
		alSym("saved_chain"),
		[]any{
			alSym("load"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
			0,
		},
		alSym("jit_buf"),
		[]any{alSym("call"), "rt_w2s_jit_acquire"},
	}, []any{
		alSym("$x11"),
		[]any{alSym("<="), alSym("jit_buf"), 0},
		[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_jit_oom"}},
		[]any{alSym("ret"), []any{nil}},
	}, []any{
		alSym("store"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554352}},
		0,
		[]any{alSym("if"), []any{alSym("=="), alSym("sb0"), 3}, 1, 0},
	}, []any{
		alSym("store"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554360}},
		0,
		alSym("saved_jrs"),
	}, []any{
		alSym("store"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554368}},
		0,
		alSym("saved_jre"),
	}, []any{
		alSym("store"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554376}},
		0,
		alSym("saved_exp"),
	}, []any{
		alSym("store"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554384}},
		0,
		alSym("saved_ini"),
	}, []any{
		alSym("store"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554392}},
		0,
		alSym("saved_480"),
	}, []any{
		alSym("store"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554400}},
		0,
		alSym("saved_488"),
	}, []any{
		alSym("store"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554408}},
		0,
		0,
	}, []any{
		alSym("store"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554416}},
		0,
		0,
	}, []any{
		alSym("store"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554424}},
		0,
		alSym("saved_chain"),
	}, []any{
		alSym("store"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
		0,
		alSym("jit_buf"),
	}, []any{
		alSym("let*"),
		[]any{
			[]any{alSym("symalist"), alSym("val"), []any{alSym("call"), "rt_build_jit_symalist"}},
			[]any{
				alSym("cargs"),
				alSym("val"),
				[]any{
					alSym("call"),
					"rt_b_cons",
					alSym("forms"),
					[]any{
						alSym("call"),
						"rt_b_cons",
						alSym("symalist"),
						[]any{
							alSym("call"),
							"rt_b_cons",
							[]any{alSym("i64->val"), []any{alSym("shl"), alSym("jit_buf"), 3}},
							[]any{nil},
						},
					},
				},
			},
			[]any{
				alSym("pkg"),
				alSym("val"),
				[]any{alSym("call"), "rt_apply_list", alSym("comp_clo"), alSym("cargs")},
			},
		},
		[]any{
			alSym("let-mv"),
			[]any{
				[]any{alSym("init_fn"), alSym("i64")},
				[]any{alSym("jit_exp"), alSym("i64")},
				[]any{alSym("r_start"), alSym("i64")},
				[]any{alSym("r_end"), alSym("i64")},
			},
			[]any{alSym("call"), "rt_w2s_install_jit", alSym("jit_buf"), alSym("pkg")},
			[]any{
				alSym("$x13"),
				alSym("init_fn"),
				[]any{
					alSym("progn"),
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
						0,
						alSym("saved_chain"),
					},
					[]any{alSym("call-void"), "rt_w2s_jit_release", alSym("jit_buf")},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_jit_oom"}},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("saved_ct"),
					[]any{alSym("tc-load"), alSym("catch-top")},
					alSym("saved_224"),
					[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 224}, 0},
				},
				[]any{
					alSym("$x12"),
					alSym("saved_ct"),
					[]any{
						alSym("$x9"),
						[]any{alSym("rec"), []any{alSym("+"), alSym("saved_ct"), 32}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("rec"), []any{alSym("+"), alSym("tc"), 63392}},
							[]any{alSym("set!"), alSym("rec"), []any{alSym("+"), alSym("tc"), 66624}},
							[]any{
								alSym("$x11"),
								[]any{alSym("u>="), alSym("rec"), []any{alSym("+"), alSym("tc"), 69632}},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
									0,
									alSym("saved_chain"),
								},
								[]any{alSym("call-void"), "rt_w2s_jit_release", alSym("jit_buf")},
								[]any{alSym("call-void"), "rt_err_catch_depth"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("rp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("rec")}}},
							[]any{
								alSym("$x3"),
								alSym("rp"),
								0,
								alSym("saved_ct"),
								8,
								[]any{alSym("fp-get")},
								16,
								[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
								24,
								[]any{alSym("sym-addr"), "rt_bad_ret"},
							},
							[]any{alSym("tc-store"), alSym("catch-top"), alSym("rec")},
						},
					},
				},
				[]any{
					alSym("$x13"),
					alSym("saved_480"),
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 480}},
							0,
							alSym("saved_jrs"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 488}},
							0,
							alSym("saved_jre"),
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 280}},
					0,
					alSym("r_start"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 288}},
					0,
					alSym("r_end"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 296}},
					0,
					alSym("jit_exp"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 304}},
					0,
					alSym("init_fn"),
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("_init_ign"),
							alSym("val"),
							[]any{alSym("call-rt"), "rt_jit_invoke_tramp", alSym("init_fn"), 0, 0, 0, 0, 0, 0},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("fn_clo"),
								alSym("val"),
								[]any{
									alSym("call"),
									"rt_find_export",
									alSym("jit_exp"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("fn_name")}, 2}, 16},
								},
							},
						},
						[]any{
							alSym("$x13"),
							[]any{alSym("val->i64"), alSym("fn_clo")},
							[]any{
								alSym("progn"),
								[]any{alSym("tc-store"), alSym("catch-top"), alSym("saved_ct")},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 224}},
									0,
									alSym("saved_224"),
								},
								[]any{alSym("tc-store"), alSym("mv-count"), 0},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 280}},
									0,
									alSym("saved_jrs"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 288}},
									0,
									alSym("saved_jre"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 296}},
									0,
									alSym("saved_exp"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 304}},
									0,
									alSym("saved_ini"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 480}},
									0,
									alSym("saved_480"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 488}},
									0,
									alSym("saved_488"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
									0,
									alSym("saved_chain"),
								},
								[]any{alSym("call-void"), "rt_w2s_jit_release", alSym("jit_buf")},
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_notfound"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("raw_res"),
									alSym("val"),
									[]any{alSym("call"), "rt_apply_list", alSym("fn_clo"), alSym("args")},
								},
							},
							[]any{alSym("tc-store"), alSym("catch-top"), alSym("saved_ct")},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 224}},
								0,
								alSym("saved_224"),
							},
							[]any{alSym("tc-store"), alSym("mv-count"), 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("ev_res"),
										alSym("val"),
										[]any{
											alSym("call"),
											"rt_jit_evacuate_val",
											alSym("raw_res"),
											alSym("jit_buf"),
											[]any{alSym("+"), alSym("jit_buf"), 33554432},
										},
									},
									[]any{alSym("stash0"), alSym("val"), []any{alSym("tc-load"), alSym("root-stash")}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("val->i64"), alSym("stash0")}, 7},
									[]any{
										alSym("tc-store"),
										alSym("root-stash"),
										[]any{
											alSym("call"),
											"rt_jit_evacuate_val",
											alSym("stash0"),
											alSym("jit_buf"),
											[]any{alSym("+"), alSym("jit_buf"), 33554432},
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 280}},
									0,
									alSym("saved_jrs"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 288}},
									0,
									alSym("saved_jre"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 296}},
									0,
									alSym("saved_exp"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 304}},
									0,
									alSym("saved_ini"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 480}},
									0,
									alSym("saved_480"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 488}},
									0,
									alSym("saved_488"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
									0,
									alSym("saved_chain"),
								},
								[]any{alSym("call-void"), "rt_w2s_jit_release", alSym("jit_buf")},
								[]any{alSym("ret"), alSym("ev_res")},
							},
						},
					},
				},
			},
		},
	}}}}, []any{
		alSym("routine"),
		"rt_w2s_jit_cli_cleanup",
		nil,
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("tc"),
				[]any{alSym("tc-load"), alSym("base")},
				alSym("node"),
				[]any{
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
					0,
				},
			},
			[]any{
				alSym("$x11"),
				[]any{
					alSym("and"),
					[]any{alSym("!="), alSym("node"), 0},
					[]any{
						alSym("=="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), 33554352}},
							0,
						},
						2,
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 280}},
					0,
					[]any{alSym("$x6"), []any{alSym("+"), alSym("node"), 33554360}, 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 288}},
					0,
					[]any{alSym("$x6"), []any{alSym("+"), alSym("node"), 33554368}, 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 296}},
					0,
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), 33554376}},
						0,
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 304}},
					0,
					[]any{alSym("$x6"), []any{alSym("+"), alSym("node"), 33554384}, 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 480}},
					0,
					[]any{alSym("$x6"), []any{alSym("+"), alSym("node"), 33554392}, 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 488}},
					0,
					[]any{alSym("$x6"), []any{alSym("+"), alSym("node"), 33554400}, 0},
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("nxt"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), 33554424}},
							0,
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
						0,
						alSym("nxt"),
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
						[]any{alSym("sys-void"), alSym("munmap"), alSym("node"), 33554432},
					},
				},
			},
		},
	}}
}

// Compact Wave 2 sandbox core routines (part 4).
// local
func xaAirRtW2sSbG4() any {
	return []any{[]any{alSym("routine"), "rt_w2s_jit_cli_exec", []any{
		[]any{alSym("forms"), alSym("val")},
		[]any{alSym("call_name_cstr"), alSym("i64")},
		[]any{alSym("call_args"), alSym("val")},
	}, alSym("->"), []any{alSym("val")}, []any{
		alSym("let"),
		[]any{
			[]any{
				alSym("comp_clo"),
				alSym("val"),
				[]any{
					alSym("call"),
					"rt_w2s_host_export_cached",
					8,
					[]any{
						alSym("+"),
						[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_jit_comp"}}, 2},
						16,
					},
				},
			},
			[]any{alSym("dem_clo"), alSym("val"), []any{alSym("i64->val"), 0}},
		},
		[]any{
			alSym("$x11"),
			[]any{alSym("=="), []any{alSym("val->i64"), alSym("comp_clo")}, 0},
			[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_nojit"}},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("$x12"),
			alSym("call_name_cstr"),
			[]any{
				alSym("set!"),
				alSym("dem_clo"),
				[]any{
					alSym("call"),
					"rt_find_export",
					[]any{alSym("sym-addr"), "xa_exports_table"},
					[]any{
						alSym("+"),
						[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_jit_dem"}}, 2},
						16,
					},
				},
			},
		},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("tc"),
				[]any{alSym("tc-load"), alSym("base")},
				alSym("saved_jrs"),
				[]any{
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 280}},
					0,
				},
				alSym("saved_jre"),
				[]any{
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 288}},
					0,
				},
				alSym("saved_exp"),
				[]any{
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 296}},
					0,
				},
				alSym("saved_ini"),
				[]any{
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 304}},
					0,
				},
				alSym("saved_480"),
				[]any{
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 480}},
					0,
				},
				alSym("saved_488"),
				[]any{
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 488}},
					0,
				},
				alSym("saved_chain"),
				[]any{
					alSym("load"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
					0,
				},
				alSym("jit_buf"),
				[]any{alSym("call"), "rt_w2s_jit_mmap"},
			},
			[]any{
				alSym("$x11"),
				[]any{alSym("<="), alSym("jit_buf"), 0},
				[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_jit_oom"}},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554352}},
				0,
				2,
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554360}},
				0,
				alSym("saved_jrs"),
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554368}},
				0,
				alSym("saved_jre"),
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554376}},
				0,
				alSym("saved_exp"),
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554384}},
				0,
				alSym("saved_ini"),
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554392}},
				0,
				alSym("saved_480"),
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554400}},
				0,
				alSym("saved_488"),
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554408}},
				0,
				0,
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554416}},
				0,
				0,
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554424}},
				0,
				alSym("saved_chain"),
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
				0,
				alSym("jit_buf"),
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("symalist"), alSym("val"), []any{alSym("call"), "rt_build_jit_symalist"}},
					[]any{alSym("pkg"), alSym("val"), []any{nil}},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("val->i64"), alSym("dem_clo")},
					[]any{
						alSym("set!"),
						alSym("pkg"),
						[]any{
							alSym("call"),
							"rt_apply_list",
							alSym("dem_clo"),
							[]any{
								alSym("call"),
								"rt_b_cons",
								alSym("forms"),
								[]any{
									alSym("call"),
									"rt_b_cons",
									alSym("symalist"),
									[]any{
										alSym("call"),
										"rt_b_cons",
										[]any{alSym("i64->val"), []any{alSym("shl"), alSym("jit_buf"), 3}},
										[]any{
											alSym("call"),
											"rt_b_cons",
											[]any{alSym("call"), "rt_w1s_str_from_cstr", alSym("call_name_cstr")},
											[]any{nil},
										},
									},
								},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("pkg"),
						[]any{
							alSym("call"),
							"rt_apply_list",
							alSym("comp_clo"),
							[]any{
								alSym("call"),
								"rt_b_cons",
								alSym("forms"),
								[]any{
									alSym("call"),
									"rt_b_cons",
									alSym("symalist"),
									[]any{
										alSym("call"),
										"rt_b_cons",
										[]any{alSym("i64->val"), []any{alSym("shl"), alSym("jit_buf"), 3}},
										[]any{nil},
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("let-mv"),
					[]any{
						[]any{alSym("init_fn"), alSym("i64")},
						[]any{alSym("jit_exp"), alSym("i64")},
						[]any{alSym("r_start"), alSym("i64")},
						[]any{alSym("r_end"), alSym("i64")},
					},
					[]any{alSym("call"), "rt_w2s_install_jit", alSym("jit_buf"), alSym("pkg")},
					[]any{
						alSym("$x13"),
						alSym("init_fn"),
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
								0,
								alSym("saved_chain"),
							},
							[]any{alSym("sys-void"), alSym("munmap"), alSym("jit_buf"), 33554432},
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_jit_oom"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("$x13"),
						alSym("saved_480"),
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 480}},
								0,
								alSym("saved_jrs"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 488}},
								0,
								alSym("saved_jre"),
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 280}},
						0,
						alSym("r_start"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 288}},
						0,
						alSym("r_end"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 296}},
						0,
						alSym("jit_exp"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 304}},
						0,
						alSym("init_fn"),
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("_init_ign"),
								alSym("val"),
								[]any{alSym("call-rt"), "rt_jit_invoke_tramp", alSym("init_fn"), 0, 0, 0, 0, 0, 0},
							},
						},
						[]any{alSym("call-void"), "rt_w2s_cli_freeze", 1},
						[]any{
							alSym("$x13"),
							alSym("call_name_cstr"),
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w2s_jit_cli_cleanup"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("fn_clo"),
									alSym("val"),
									[]any{alSym("call"), "rt_find_export", alSym("jit_exp"), alSym("call_name_cstr")},
								},
							},
							[]any{
								alSym("$x13"),
								[]any{alSym("val->i64"), alSym("fn_clo")},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w2s_jit_cli_cleanup"},
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_notfound"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("raw_res"),
										alSym("val"),
										[]any{alSym("call"), "rt_apply_list", alSym("fn_clo"), alSym("call_args")},
									},
								},
								[]any{alSym("ret"), alSym("raw_res")},
							},
						},
					},
				},
			},
		},
	}}, []any{
		alSym("routine"),
		"rt_w2s_capture_sb_stats",
		[]any{[]any{alSym("stats_ptr"), alSym("i64")}},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("stats_ptr")}},
				[]any{
					alSym("$x2"),
					alSym("now"),
					[]any{alSym("call"), "rt_w2s_now_ns"},
					alSym("t0"),
					[]any{alSym("load"), alSym("i64"), alSym("sp"), 0},
					alSym("ns_el"),
					[]any{alSym("-"), alSym("now"), alSym("t0")},
				},
			},
			[]any{alSym("$x15"), []any{alSym("<"), alSym("ns_el"), 0}, alSym("ns_el"), 0},
			[]any{alSym("store"), alSym("i64"), alSym("sp"), 40, alSym("ns_el")},
			[]any{
				alSym("$x13"),
				[]any{alSym("load"), alSym("i64"), alSym("sp"), 8},
				[]any{
					alSym("progn"),
					[]any{alSym("$x3"), alSym("sp"), 24, 0, 32, 0, 16, 1},
					[]any{alSym("ret")},
				},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("tc"),
					[]any{alSym("tc-load"), alSym("base")},
					alSym("max_s"),
					[]any{alSym("load"), alSym("i64"), alSym("sp"), 56},
					alSym("rem_s"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
						0,
					},
					alSym("st_used"),
					[]any{alSym("-"), alSym("max_s"), alSym("rem_s")},
				},
				[]any{alSym("$x15"), []any{alSym("<"), alSym("st_used"), 0}, alSym("st_used"), 0},
				[]any{
					alSym("$x15"),
					[]any{alSym(">"), alSym("st_used"), alSym("max_s")},
					alSym("st_used"),
					alSym("max_s"),
				},
				[]any{alSym("store"), alSym("i64"), alSym("sp"), 24, alSym("st_used")},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("mem_b"),
						[]any{alSym("load"), alSym("i64"), alSym("sp"), 64},
						alSym("oom_f"),
						[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 424}, 0},
					},
					[]any{
						alSym("$x12"),
						alSym("oom_f"),
						[]any{alSym("store"), alSym("i64"), alSym("sp"), 32, alSym("mem_b")},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("hwm"),
								[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 416}, 0},
								alSym("sbhp"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
									0,
								},
								alSym("rem_m"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
									0,
								},
								alSym("cur_used"),
								[]any{
									alSym("if"),
									[]any{alSym("u>"), alSym("hwm"), alSym("sbhp")},
									[]any{alSym("-"), alSym("hwm"), alSym("sbhp")},
									0,
								},
								alSym("m_used"),
								[]any{alSym("-"), alSym("mem_b"), []any{alSym("-"), alSym("rem_m"), alSym("cur_used")}},
							},
							[]any{alSym("$x15"), []any{alSym("<"), alSym("m_used"), 0}, alSym("m_used"), 0},
							[]any{
								alSym("$x15"),
								[]any{alSym(">"), alSym("m_used"), alSym("mem_b")},
								alSym("m_used"),
								alSym("mem_b"),
							},
							[]any{alSym("store"), alSym("i64"), alSym("sp"), 32, alSym("m_used")},
						},
					},
				},
				[]any{alSym("store"), alSym("i64"), alSym("sp"), 16, 1},
			},
		},
	}}
}

// Compact Wave 2 sandbox core routines (part 5).
// local
func xaAirRtW2sSbG5() any {
	return []any{[]any{alSym("routine"), "rt_w2s_sb_runner", []any{[]any{alSym("req"), alSym("val")}, []any{alSym("stats_ptr"), alSym("i64")}}, alSym("->"), []any{alSym("val")}, []any{alSym("let*"), []any{
		[]any{
			alSym("rp"),
			alSym("ptr"),
			[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("req")}, 5}},
		},
		[]any{alSym("forms"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 16}},
		[]any{alSym("fn_name"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 24}},
		[]any{alSym("fn_args"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 32}},
		[]any{alSym("caps"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 40}},
		[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("stats_ptr")}},
		[]any{
			alSym("$x2"),
			alSym("want_stats"),
			[]any{alSym("load"), alSym("i64"), alSym("sp"), 48},
			alSym("max_steps"),
			[]any{alSym("load"), alSym("i64"), alSym("sp"), 56},
			alSym("mem_bytes"),
			[]any{alSym("load"), alSym("i64"), alSym("sp"), 64},
			alSym("caps_mask"),
			[]any{alSym("load"), alSym("i64"), alSym("sp"), 72},
			alSym("tc"),
			[]any{alSym("tc-load"), alSym("base")},
			alSym("saved_chain"),
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
				0,
			},
		},
	}, []any{
		alSym("$x12"),
		alSym("want_stats"),
		[]any{
			alSym("store"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), alSym("stats_ptr")},
			0,
			[]any{alSym("call"), "rt_w2s_now_ns"},
		},
	}, []any{alSym("$x9"), []any{alSym("jit_buf"), []any{alSym("call"), "rt_w2s_jit_mmap"}}, []any{
		alSym("$x11"),
		[]any{alSym("<="), alSym("jit_buf"), 0},
		[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_jit_oom"}},
		[]any{alSym("ret"), []any{nil}},
	}, []any{
		alSym("store"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554376}},
		0,
		[]any{
			alSym("load"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 296}},
			0,
		},
	}, []any{
		alSym("store"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554408}},
		0,
		0,
	}, []any{
		alSym("store"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554416}},
		0,
		0,
	}, []any{
		alSym("store"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("jit_buf"), 33554424}},
		0,
		alSym("saved_chain"),
	}, []any{
		alSym("store"),
		alSym("i64"),
		[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
		0,
		alSym("jit_buf"),
	}, []any{
		alSym("let*"),
		[]any{
			[]any{alSym("symalist"), alSym("val"), []any{alSym("call"), "rt_build_jit_symalist"}},
			[]any{
				alSym("cargs"),
				alSym("val"),
				[]any{
					alSym("call"),
					"rt_b_cons",
					alSym("forms"),
					[]any{
						alSym("call"),
						"rt_b_cons",
						alSym("symalist"),
						[]any{
							alSym("call"),
							"rt_b_cons",
							[]any{alSym("i64->val"), []any{alSym("shl"), alSym("jit_buf"), 3}},
							[]any{alSym("call"), "rt_b_cons", alSym("caps"), []any{nil}},
						},
					},
				},
			},
			[]any{
				alSym("comp_clo"),
				alSym("val"),
				[]any{
					alSym("call"),
					"rt_w2s_host_export_cached",
					16,
					[]any{
						alSym("+"),
						[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_jit_sb"}}, 2},
						16,
					},
				},
			},
		},
		[]any{
			alSym("$x11"),
			[]any{alSym("=="), []any{alSym("val->i64"), alSym("comp_clo")}, 0},
			[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_nojit"}},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("pkg"),
					alSym("val"),
					[]any{alSym("call"), "rt_apply_list", alSym("comp_clo"), alSym("cargs")},
				},
			},
			[]any{
				alSym("let-mv"),
				[]any{
					[]any{alSym("init_fn"), alSym("i64")},
					[]any{alSym("jit_exp"), alSym("i64")},
					[]any{alSym("r_start"), alSym("i64")},
					[]any{alSym("r_end"), alSym("i64")},
				},
				[]any{alSym("call"), "rt_w2s_install_jit", alSym("jit_buf"), alSym("pkg")},
				[]any{
					alSym("$x13"),
					alSym("init_fn"),
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_jit_oom"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("$x13"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 480}},
						0,
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 480}},
							0,
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 280}},
								0,
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 488}},
							0,
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 288}},
								0,
							},
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 280}},
					0,
					alSym("r_start"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 288}},
					0,
					alSym("r_end"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 296}},
					0,
					alSym("jit_exp"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 304}},
					0,
					alSym("init_fn"),
				},
				[]any{
					alSym("$x9"),
					[]any{
						alSym("cur_hp"),
						[]any{alSym("hp-get")},
						alSym("cur_hl"),
						[]any{alSym("call"), "rt_w1s_nursery_unsoft"},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
						0,
						alSym("max_steps"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
						0,
						alSym("mem_bytes"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 368}},
						0,
						alSym("cur_hl"),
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
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 424}},
						0,
						0,
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 496}},
						0,
						alSym("caps_mask"),
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("mem_bytes"), []any{alSym("-"), alSym("cur_hl"), alSym("cur_hp")}},
						[]any{alSym("hl-set"), []any{alSym("+"), alSym("cur_hp"), alSym("mem_bytes")}},
					},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("stats_ptr")}, 8, 1},
				[]any{
					alSym("$x12"),
					alSym("want_stats"),
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("stats_ptr")},
						0,
						[]any{alSym("call"), "rt_w2s_now_ns"},
					},
				},
				[]any{alSym("tc-store"), alSym("sandbox"), 2},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("_init_ign"),
							alSym("val"),
							[]any{alSym("call-rt"), "rt_jit_invoke_tramp", alSym("init_fn"), 0, 0, 0, 0, 0, 0},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("fn_clo"),
								alSym("val"),
								[]any{
									alSym("call"),
									"rt_find_export",
									alSym("jit_exp"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("fn_name")}, 2}, 16},
								},
							},
						},
						[]any{
							alSym("$x13"),
							[]any{alSym("val->i64"), alSym("fn_clo")},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_notfound"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("raw_res"),
									alSym("val"),
									[]any{alSym("call"), "rt_apply_list", alSym("fn_clo"), alSym("fn_args")},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 416}},
								0,
								[]any{alSym("hp-get")},
							},
							[]any{
								alSym("hl-set"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 368}},
									0,
								},
							},
							[]any{alSym("tc-store"), alSym("caps-mask"), 0},
							[]any{alSym("tc-store"), alSym("sandbox"), 1},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("stats_ptr")}, 16, 0},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 448}},
								0,
								0,
							},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("bud0"),
									[]any{alSym("shr"), alSym("mem_bytes"), 3},
									alSym("bud1"),
									[]any{alSym("if"), []any{alSym("u<"), alSym("bud0"), 65536}, 65536, alSym("bud0")},
									alSym("bud2"),
									[]any{alSym("if"), []any{alSym("u>"), alSym("bud1"), 4194304}, 4194304, alSym("bud1")},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 472}},
									0,
									alSym("bud2"),
								},
							},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("cap_b"),
									[]any{
										alSym("if"),
										[]any{alSym("u<"), alSym("mem_bytes"), 16777216},
										alSym("mem_bytes"),
										16777216,
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65528}},
									0,
									[]any{alSym("+"), alSym("cap_b"), 1},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ev_res"),
										alSym("val"),
										[]any{
											alSym("call"),
											"rt_jit_evacuate_val",
											alSym("raw_res"),
											alSym("jit_buf"),
											[]any{alSym("+"), alSym("jit_buf"), 33554432},
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 472}},
									0,
									0,
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65528}},
									0,
									0,
								},
								[]any{
									alSym("$x12"),
									alSym("want_stats"),
									[]any{alSym("call-void"), "rt_w2s_capture_sb_stats", alSym("stats_ptr")},
								},
								[]any{alSym("ret"), alSym("ev_res")},
							},
						},
					},
				},
			},
		},
	}}}}, []any{
		alSym("routine"),
		"rt_w2s_sb_early_err",
		[]any{[]any{alSym("msg"), alSym("val")}, []any{alSym("$x7"), alSym("want_stats"), alSym("t0")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("esym"),
					alSym("val"),
					[]any{
						alSym("call"),
						"rt_intern_buf",
						[]any{
							alSym("+"),
							[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2s_err"}}, 2},
							16,
						},
						3,
					},
				},
			},
			[]any{
				alSym("$x13"),
				alSym("want_stats"),
				[]any{alSym("tailcall"), "rt_w2s_iso_mk_pair", alSym("esym"), alSym("msg")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("$x2"),
						alSym("el0"),
						[]any{alSym("-"), []any{alSym("call"), "rt_w2s_now_ns"}, alSym("t0")},
						alSym("el"),
						[]any{alSym("if"), []any{alSym("<"), alSym("el0"), 0}, 0, alSym("el0")},
					},
					[]any{alSym("nv"), alSym("val"), []any{alSym("call-rt"), "rt_u64_to_val", alSym("el")}},
					[]any{alSym("vp"), alSym("i64"), []any{alSym("call"), "rt_alloc", 56}},
					[]any{alSym("vpp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("vp")}},
				},
				[]any{alSym("$x3"), alSym("vpp"), 0, 14440, 8, 5},
				[]any{alSym("storex"), alSym("val"), alSym("vpp"), 0, 8, 16, alSym("esym")},
				[]any{alSym("storex"), alSym("val"), alSym("vpp"), 1, 8, 16, alSym("msg")},
				[]any{alSym("storex"), alSym("val"), alSym("vpp"), 2, 8, 16, []any{alSym("i64->val"), 0}},
				[]any{alSym("storex"), alSym("val"), alSym("vpp"), 3, 8, 16, []any{alSym("i64->val"), 0}},
				[]any{alSym("storex"), alSym("val"), alSym("vpp"), 4, 8, 16, alSym("nv")},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("vp"), 5}}},
			},
		},
	}}
}

// Compact Wave 2 sandbox core routines (part 6).
// local
func xaAirRtW2sSbG6() any {
	return []any{[]any{alSym("routine"), "rt_w2s_sb_common", []any{
		[]any{alSym("argc"), alSym("i64")},
		[]any{alSym("argv"), alSym("ptr")},
		[]any{alSym("want_stats"), alSym("i64")},
	}, alSym("->"), []any{alSym("val")}, []any{
		alSym("$x11"),
		[]any{alSym("!="), alSym("argc"), 6},
		[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_sb_arity"}},
		[]any{alSym("ret"), []any{nil}},
	}, []any{
		alSym("$x11"),
		[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 0},
		[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_sb_nested"}},
		[]any{alSym("ret"), []any{nil}},
	}, []any{alSym("let*"), []any{
		[]any{
			alSym("$x2"),
			alSym("av"),
			[]any{alSym("ptr->i64"), alSym("argv")},
			alSym("t0"),
			[]any{alSym("$x12"), alSym("want_stats"), []any{alSym("call"), "rt_w2s_now_ns"}, 0},
		},
		[]any{
			alSym("forms"),
			alSym("val"),
			[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 0, 8, 0},
		},
		[]any{
			alSym("fn_name"),
			alSym("val"),
			[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 1, 8, 0},
		},
		[]any{
			alSym("fn_args"),
			alSym("val"),
			[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 2, 8, 0},
		},
		[]any{
			alSym("caps"),
			alSym("val"),
			[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 3, 8, 0},
		},
		[]any{
			alSym("mem_v"),
			alSym("val"),
			[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 4, 8, 0},
		},
		[]any{
			alSym("steps_v"),
			alSym("val"),
			[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("av")}, 5, 8, 0},
		},
		[]any{
			alSym("$x2"),
			alSym("mw"),
			[]any{alSym("val->i64"), alSym("mem_v")},
			alSym("sw"),
			[]any{alSym("val->i64"), alSym("steps_v")},
		},
	}, []any{
		alSym("$x14"),
		[]any{alSym("!="), []any{alSym("and"), alSym("mw"), 7}, 0},
		[]any{
			alSym("call"),
			"rt_w2s_sb_early_err",
			[]any{alSym("data"), "rt_d_msg_not_num"},
			alSym("want_stats"),
			alSym("t0"),
		},
	}, []any{
		alSym("$x14"),
		[]any{alSym("<="), alSym("mw"), 0},
		[]any{
			alSym("call"),
			"rt_w2s_sb_early_err",
			[]any{alSym("data"), "rt_d_w2s_msg_sb_lim"},
			alSym("want_stats"),
			alSym("t0"),
		},
	}, []any{
		alSym("$x14"),
		[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 0},
		[]any{
			alSym("call"),
			"rt_w2s_sb_early_err",
			[]any{alSym("data"), "rt_d_msg_not_num"},
			alSym("want_stats"),
			alSym("t0"),
		},
	}, []any{
		alSym("$x14"),
		[]any{alSym("<="), alSym("sw"), 0},
		[]any{
			alSym("call"),
			"rt_w2s_sb_early_err",
			[]any{alSym("data"), "rt_d_w2s_msg_sb_lim"},
			alSym("want_stats"),
			alSym("t0"),
		},
	}, []any{
		alSym("$x14"),
		[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fn_name")}, 7}, 2},
		[]any{
			alSym("call"),
			"rt_w2s_sb_early_err",
			[]any{alSym("data"), "rt_d_msg_not_str"},
			alSym("want_stats"),
			alSym("t0"),
		},
	}, []any{
		alSym("$x12"),
		[]any{alSym("call"), "rt_w2s_str_has_nul", alSym("fn_name")},
		[]any{
			alSym("ret"),
			[]any{
				alSym("call"),
				"rt_w2s_sb_early_err",
				[]any{alSym("data"), "rt_d_w1s_io"},
				alSym("want_stats"),
				alSym("t0"),
			},
		},
	}, []any{
		alSym("$x9"),
		[]any{
			alSym("mem_b0"),
			[]any{alSym("sar"), alSym("mw"), 3},
			alSym("steps0"),
			[]any{alSym("sar"), alSym("sw"), 3},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("$x2"),
					alSym("mem_bytes"),
					[]any{alSym("if"), []any{alSym(">"), alSym("mem_b0"), 67108864}, 67108864, alSym("mem_b0")},
					alSym("max_steps"),
					[]any{alSym("if"), []any{alSym(">"), alSym("steps0"), 1000000000}, 1000000000, alSym("steps0")},
					alSym("caps_mask"),
					[]any{alSym("call"), "rt_sb_parse_caps", alSym("caps")},
					alSym("tc"),
					[]any{alSym("tc-load"), alSym("base")},
					alSym("saved_jrs"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 280}},
						0,
					},
					alSym("saved_jre"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 288}},
						0,
					},
					alSym("saved_exp"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 296}},
						0,
					},
					alSym("saved_ini"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 304}},
						0,
					},
					alSym("saved_480"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 480}},
						0,
					},
					alSym("saved_488"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 488}},
						0,
					},
					alSym("saved_chain"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
						0,
					},
				},
				[]any{alSym("saved_stash"), alSym("val"), []any{alSym("tc-load"), alSym("root-stash")}},
				[]any{
					alSym("$x2"),
					alSym("stats_i"),
					[]any{alSym("ptr->i64"), []any{alSym("alloca"), 96}},
					alSym("sb_stk"),
					[]any{alSym("sys"), alSym("mmap"), 0, 16777216, 3, 16418, -1, 0},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<="), alSym("sb_stk"), 0},
					[]any{alSym("u>"), alSym("sb_stk"), -4096},
				},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_jit_oom"}},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("$x11"),
				[]any{alSym("<"), []any{alSym("sys"), alSym("mprotect"), alSym("sb_stk"), 65536, 0}, 0},
				[]any{alSym("sys-void"), alSym("munmap"), alSym("sb_stk"), 16777216},
				[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2s_msg_jit_oom"}},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{alSym("tc-store"), alSym("root-stash"), []any{nil}},
			[]any{alSym("tc-store"), alSym("sb-stack-limit"), []any{alSym("+"), alSym("sb_stk"), 131072}},
			[]any{alSym("memset"), []any{alSym("i64->ptr"), alSym("stats_i")}, 0, 96},
			[]any{
				alSym("$x3"),
				[]any{alSym("i64->ptr"), alSym("stats_i")},
				48,
				alSym("want_stats"),
				56,
				alSym("max_steps"),
				64,
				alSym("mem_bytes"),
				72,
				alSym("caps_mask"),
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("req_p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 48}},
					[]any{alSym("req_pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("req_p")}},
				},
				[]any{alSym("$x3"), alSym("req_pp"), 0, 12392, 8, 4},
				[]any{alSym("storex"), alSym("val"), alSym("req_pp"), 0, 8, 16, alSym("forms")},
				[]any{alSym("storex"), alSym("val"), alSym("req_pp"), 1, 8, 16, alSym("fn_name")},
				[]any{alSym("storex"), alSym("val"), alSym("req_pp"), 2, 8, 16, alSym("fn_args")},
				[]any{alSym("storex"), alSym("val"), alSym("req_pp"), 3, 8, 16, alSym("caps")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("req"),
							alSym("val"),
							[]any{alSym("i64->val"), []any{alSym("or"), alSym("req_p"), 5}},
						},
						[]any{alSym("rav"), alSym("ptr"), []any{alSym("alloca"), 16}},
					},
					[]any{alSym("store"), alSym("val"), alSym("rav"), 0, alSym("req")},
					[]any{alSym("store"), alSym("i64"), alSym("rav"), 8, alSym("stats_i")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("res_pair"),
								alSym("val"),
								[]any{
									alSym("call-rt"),
									"rt_jit_invoke_tramp",
									[]any{alSym("sym-addr"), "rt_w2s_sb_runner"},
									2,
									[]any{alSym("ptr->i64"), alSym("rav")},
									1,
									alSym("max_steps"),
									alSym("mem_bytes"),
									alSym("caps_mask"),
								},
							},
						},
						[]any{alSym("tc-store"), alSym("sb-stack-limit"), 0},
						[]any{alSym("sys-void"), alSym("munmap"), alSym("sb_stk"), 16777216},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("want_stats"), 0},
								[]any{alSym("=="), []any{alSym("$x6"), alSym("stats_i"), 16}, 0},
							},
							[]any{alSym("call-void"), "rt_w2s_capture_sb_stats", alSym("stats_i")},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("rp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("res_pair")}, 5}},
								},
								[]any{alSym("tag_s"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 16}},
								[]any{alSym("payload"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("rp"), 24}},
								[]any{
									alSym("ev_pl"),
									alSym("val"),
									[]any{alSym("call"), "rt_w2s_cleanup_jit_chain", alSym("saved_chain"), alSym("payload")},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 280}},
								0,
								alSym("saved_jrs"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 288}},
								0,
								alSym("saved_jre"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 296}},
								0,
								alSym("saved_exp"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 304}},
								0,
								alSym("saved_ini"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 480}},
								0,
								alSym("saved_480"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 488}},
								0,
								alSym("saved_488"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 400}},
								0,
								alSym("saved_chain"),
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 424}},
								0,
								0,
							},
							[]any{alSym("tc-store"), alSym("root-stash"), alSym("saved_stash")},
							[]any{
								alSym("$x13"),
								alSym("want_stats"),
								[]any{alSym("tailcall"), "rt_w2s_iso_mk_pair", alSym("tag_s"), alSym("ev_pl")},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("sv"),
										alSym("val"),
										[]any{alSym("call-rt"), "rt_u64_to_val", []any{alSym("$x6"), alSym("stats_i"), 24}},
									},
									[]any{
										alSym("mv"),
										alSym("val"),
										[]any{alSym("call-rt"), "rt_u64_to_val", []any{alSym("$x6"), alSym("stats_i"), 32}},
									},
									[]any{
										alSym("nv"),
										alSym("val"),
										[]any{alSym("call-rt"), "rt_u64_to_val", []any{alSym("$x6"), alSym("stats_i"), 40}},
									},
									[]any{alSym("vp"), alSym("i64"), []any{alSym("call"), "rt_alloc", 56}},
									[]any{alSym("vpp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("vp")}},
								},
								[]any{alSym("$x3"), alSym("vpp"), 0, 14440, 8, 5},
								[]any{alSym("storex"), alSym("val"), alSym("vpp"), 0, 8, 16, alSym("tag_s")},
								[]any{alSym("storex"), alSym("val"), alSym("vpp"), 1, 8, 16, alSym("ev_pl")},
								[]any{alSym("storex"), alSym("val"), alSym("vpp"), 2, 8, 16, alSym("sv")},
								[]any{alSym("storex"), alSym("val"), alSym("vpp"), 3, 8, 16, alSym("mv")},
								[]any{alSym("storex"), alSym("val"), alSym("vpp"), 4, 8, 16, alSym("nv")},
								[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("vp"), 5}}},
							},
						},
					},
				},
			},
		},
	}}}, []any{
		alSym("routine"),
		"rt_b_xa_jit_sandbox",
		[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("tailcall"), "rt_w2s_sb_common", alSym("argc"), alSym("argv"), 0},
	}, []any{
		alSym("routine"),
		"rt_b_xa_jit_sandbox_stats",
		[]any{[]any{alSym("argc"), alSym("i64")}, []any{alSym("argv"), alSym("ptr")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("tailcall"), "rt_w2s_sb_common", alSym("argc"), alSym("argv"), 1},
	}}
}

// Raw compact guard routine group for w2_sb_iso.
// local
func xaAirRtW2sGuardRaw() any {
	return append(
		xaAirRtW2sGuardG1(),
		append(xaAirRtW2sGuardG2(), append(xaAirRtW2sGuardG3(), xaAirRtW2sGuardG4())),
	)
}

// Raw compact JEV routine group for w2_sb_iso.
// local
func xaAirRtW2sJevRaw() any {
	return append(
		xaAirRtW2sJevG1(),
		append(
			xaAirRtW2sJevG2(),
			append(xaAirRtW2sJevG3(), append(xaAirRtW2sJevG4(), xaAirRtW2sJevG5())),
		),
	)
}

// Raw compact sandbox core routine group for w2_sb_iso.
// local
func xaAirRtW2sSbRaw() any {
	return append(
		xaAirRtW2sSbG1(),
		append(
			xaAirRtW2sSbG2(),
			append(xaAirRtW2sSbG3(), append(xaAirRtW2sSbG4(), append(xaAirRtW2sSbG5(), xaAirRtW2sSbG6()))),
		),
	)
}

// Public export returning Wave 2 sandbox guard Alien-S v2 routines (eagerly expanded).
func xaAirRtW2sGuardRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtW2sGuardRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Lazy guard routines expanded on demand only when reachable.
func xaAirRtW2sGuardRoutinesLazy() any {
	return xaAirRtW1nLazyList(xaAirRtW2sGuardRaw(), alSym("w2p"), nil, nil)
}

// Public export returning Wave 2 sandbox JEV Alien-S v2 routines (eagerly expanded).
func xaAirRtW2sJevRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtW2sJevRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Lazy JEV routines expanded on demand only when reachable.
func xaAirRtW2sJevRoutinesLazy() any {
	return xaAirRtW1nLazyList(xaAirRtW2sJevRaw(), alSym("w2p"), nil, nil)
}

// Public export returning Wave 2 sandbox core Alien-S v2 routines (eagerly expanded).
func xaAirRtW2sSbRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtW2sSbRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Lazy sandbox core routines expanded on demand only when reachable.
func xaAirRtW2sSbRoutinesLazy() any {
	return xaAirRtW1nLazyList(xaAirRtW2sSbRaw(), alSym("w2p"), nil, nil)
}

