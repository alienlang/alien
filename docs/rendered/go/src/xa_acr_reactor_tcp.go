// [Alien pure view (go) | 1 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }

// Return Alien-S v2 routines for owned-handle TCP reads: the worker scratch-region lookup, the stack-buffer entry for
// threads with no ACR worker, and the shared receive loop.
func xaAcrReactorTcpReadRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_tcp_rbuf",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("slot"), alSym("i64"), []any{alSym("sym-addr"), "acr_tcp_rbufs"}},
					[]any{
						alSym("pages"),
						alSym("i64"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0},
					},
					[]any{
						alSym("cw"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 122896}},
							0,
						},
					},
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
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("cw"), 0},
						[]any{alSym("u<"), alSym("cw"), alSym("warr")},
						[]any{alSym("u>="), []any{alSym("-"), alSym("cw"), alSym("warr")}, 12288},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("pages"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("m"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("mmap"), 0, 12451840, 3, 16418, -1, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
							[]any{alSym("ret"), 0},
						},
						[]any{alSym("call"), "rt_acr_madvise", alSym("m"), 12451840, 15},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("seen"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
							[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("slot")}, 0, 0, alSym("m")},
							[]any{
								alSym("if"),
								alSym("ok"),
								[]any{alSym("set!"), alSym("pages"), alSym("m")},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("munmap"), alSym("m"), 12451840},
									[]any{alSym("set!"), alSym("pages"), alSym("seen")},
								},
							},
						},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("+"),
						alSym("pages"),
						[]any{alSym("shl"), []any{alSym("shr"), []any{alSym("-"), alSym("cw"), alSym("warr")}, 6}, 16},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_read_stk",
			[]any{
				[]any{alSym("fd_val"), alSym("val")},
				[]any{alSym("max_bytes_val"), alSym("val")},
				[]any{alSym("timeout_ms_val"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sbuf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 4096}}}},
				[]any{
					alSym("ret"),
					[]any{
						alSym("call"),
						"rt_acr_tcp_read_core",
						alSym("fd_val"),
						alSym("max_bytes_val"),
						alSym("timeout_ms_val"),
						alSym("sbuf"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_tcp_read_core",
			[]any{
				[]any{alSym("fd_val"), alSym("val")},
				[]any{alSym("max_bytes_val"), alSym("val")},
				[]any{alSym("timeout_ms_val"), alSym("val")},
				[]any{alSym("sbuf"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 8},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("fw"), alSym("i64"), []any{alSym("val->i64"), alSym("fd_val")}},
					[]any{alSym("mw"), alSym("i64"), []any{alSym("val->i64"), alSym("max_bytes_val")}},
					[]any{alSym("tw"), alSym("i64"), []any{alSym("val->i64"), alSym("timeout_ms_val")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("fw"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("mw"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("tw"), 7}, 0},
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
						[]any{alSym("max_b"), alSym("i64"), []any{alSym("sar"), alSym("mw"), 3}},
						[]any{alSym("tmo_ms"), alSym("i64"), []any{alSym("sar"), alSym("tw"), 3}},
						[]any{alSym("th"), alSym("i64"), []any{alSym("sar"), alSym("fw"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("max_b"), 0},
							[]any{alSym(">"), alSym("max_b"), 16777216},
						},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("fd"), alSym("i64"), []any{alSym("call"), "rt_acr_tcp_fd_get", alSym("th")}}},
						[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("max_b"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("th")},
								[]any{alSym("ret"), []any{alSym("data"), "acr_d_reactor_empty"}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("u"),
									alSym("val"),
									[]any{
										alSym("call"),
										"rt_acr_upb_read",
										alSym("th"),
										alSym("fd"),
										alSym("max_b"),
										alSym("tmo_ms"),
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("val->i64"), alSym("u")}, 0},
								[]any{alSym("ret"), alSym("u")},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("buf"), alSym("i64"), 0},
								[]any{alSym("mcap"), alSym("i64"), 0},
								[]any{alSym("deadline"), alSym("i64"), -1},
								[]any{alSym("rc"), alSym("i64"), -1},
								[]any{
									alSym("tslot"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{
											alSym("load-acq"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_tcp_fd_tbl"}},
											0,
										},
										[]any{alSym("shl"), []any{alSym("and"), alSym("th"), 4095}, 6},
									},
								},
								[]any{alSym("epp"), alSym("i64"), []any{alSym("call"), "rt_acr_reactor_fdep_ptr", alSym("fd")}},
								[]any{
									alSym("dtok"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tslot")}, 24},
											1,
										},
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tslot")}, 16},
										0,
									},
								},
								[]any{
									alSym("wtok"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("dtok"), 0},
											[]any{alSym("!="), alSym("epp"), 0},
											[]any{alSym("!="), alSym("tmo_ms"), 0},
										},
										alSym("dtok"),
										0,
									},
								},
								[]any{alSym("dlp"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
								[]any{alSym("rel_used"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("dtok"), 0},
								[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tslot")}, 16, 0},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("<="),
									alSym("max_b"),
									[]any{alSym("if"), []any{alSym("=="), alSym("sbuf"), 0}, 65536, 4096},
								},
								[]any{alSym("set!"), alSym("buf"), alSym("sbuf")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("cap"),
											alSym("i64"),
											[]any{alSym("and"), []any{alSym("+"), alSym("max_b"), 4095}, -4096},
										},
										[]any{
											alSym("m"),
											alSym("i64"),
											[]any{alSym("sys"), alSym("mmap"), 0, alSym("cap"), 3, 34, -1, 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("th")},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{alSym("set!"), alSym("buf"), alSym("m")},
									[]any{alSym("set!"), alSym("mcap"), alSym("cap")},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("=="), 1, 1},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), alSym("sbuf"), 0},
										[]any{alSym("=="), alSym("mcap"), 0},
										[]any{alSym("=="), alSym("wtok"), 0},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("buf"), []any{alSym("call"), "rt_acr_tcp_rbuf"}},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("buf"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("th")},
												[]any{alSym("ret"), []any{nil}},
											},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("e0"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("epp"), 0},
												0,
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load-acq"), alSym("i32"), []any{alSym("i64->ptr"), alSym("epp")}, 0},
												},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("rc"),
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("wtok"), 0},
											-11,
											[]any{alSym("sys"), alSym("recvfrom"), alSym("fd"), alSym("buf"), alSym("max_b"), 64, 0, 0},
										},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("rc"), -11},
										[]any{
											alSym("progn"),
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym(">"), alSym("rc"), 0},
													[]any{alSym("<"), alSym("rc"), alSym("max_b")},
													[]any{alSym("!="), alSym("epp"), 0},
													[]any{alSym("<"), alSym("e0"), 2147483648},
													[]any{
														alSym("=="),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tslot")}, 24},
														1,
													},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("tslot")},
													16,
													[]any{alSym("+"), alSym("e0"), 1},
												},
											},
											[]any{alSym("break")},
										},
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("tmo_ms"), 0}, []any{alSym("break")}},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("wdl"), alSym("i64"), -1},
										[]any{alSym("tk"), alSym("i64"), alSym("wtok")},
										[]any{alSym("relp"), alSym("i64"), 0},
									},
									[]any{alSym("set!"), alSym("wtok"), 0},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("tmo_ms"), 0},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("rel_used"), 0},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("rel_used"), 1},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("dlp")},
													0,
													[]any{
														alSym("*"),
														[]any{alSym("if"), []any{alSym(">"), alSym("tmo_ms"), 86400000}, 86400000, alSym("tmo_ms")},
														1000000,
													},
												},
												[]any{alSym("set!"), alSym("relp"), alSym("dlp")},
											},
											[]any{
												alSym("let-mv"),
												[]any{[]any{alSym("d2"), alSym("i64")}, []any{alSym("w2"), alSym("i64")}},
												[]any{alSym("call"), "rt_acr_net_wait_dl", alSym("deadline"), alSym("tmo_ms")},
												[]any{alSym("set!"), alSym("deadline"), alSym("d2")},
												[]any{alSym("set!"), alSym("wdl"), alSym("w2")},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym(">"), alSym("tmo_ms"), 0},
											[]any{alSym("=="), alSym("relp"), 0},
											[]any{alSym("<"), alSym("wdl"), 0},
										},
										[]any{alSym("break")},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("wr"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("relp"), 0},
													[]any{
														alSym("call"),
														"rt_acr_reactor_wait_fd_rel",
														alSym("fd"),
														1,
														alSym("relp"),
														[]any{alSym("+"), alSym("th"), 1},
														alSym("tk"),
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("tk"), 0},
														[]any{
															alSym("call"),
															"rt_acr_reactor_wait_fd_dl",
															alSym("fd"),
															1,
															alSym("wdl"),
															[]any{alSym("+"), alSym("th"), 1},
														},
														[]any{
															alSym("call"),
															"rt_acr_reactor_wait_fd_tok",
															alSym("fd"),
															1,
															alSym("wdl"),
															[]any{alSym("+"), alSym("th"), 1},
															alSym("tk"),
														},
													},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("relp"), 0},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("d"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dlp")}, 0},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym(">"), alSym("d"), 0},
													[]any{alSym("set!"), alSym("deadline"), alSym("d")},
												},
											},
										},
										[]any{alSym("if"), []any{alSym("<="), alSym("wr"), 0}, []any{alSym("break")}},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("rc"), 0},
									[]any{
										alSym("!="),
										[]any{
											alSym("and"),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tslot")}, 8},
											131072,
										},
										0,
									},
								},
								[]any{alSym("set!"), alSym("rc"), -1},
							},
							[]any{alSym("call-void"), "rt_acr_tcp_fd_put", alSym("th")},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("rc"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("mcap"), 0},
										[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("mcap")},
									},
									[]any{
										alSym("ret"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("rc"), 0},
											[]any{alSym("data"), "acr_d_reactor_empty"},
											[]any{nil},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("out"),
										alSym("val"),
										[]any{alSym("call"), "rt_w1s_str_from_buf", alSym("buf"), alSym("rc")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("mcap"), 0},
									[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("mcap")},
								},
								[]any{alSym("ret"), alSym("out")},
							},
						},
					},
				},
			},
		},
	}
}

