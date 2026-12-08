// [Alien pure view (go) | 12 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }

// Return static AIR (data ...) forms for supervision exit symbols and error diagnostics.
func xaAcrLinksDataForms() any {
	return []any{
		[]any{alSym("data"), "acr_d_sym_exit", "string", "exit"},
		[]any{alSym("data"), "acr_d_sym_kill", "string", "kill"},
		[]any{alSym("data"), "acr_d_msg_noproc", "string", "link: target process does not exist\n"},
		[]any{alSym("data"), "acr_d_msg_killed", "string", "actor exited by signal\n"},
	}
}

// Collect the locked link-list operations that manage peer pins and in-flight nodes.
// local
func xaAcrLinksLinkNodes() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_otp_link_has_locked",
			[]any{[]any{alSym("act"), alSym("i64")}, []any{alSym("peer"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("cur"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 176},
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
							alSym("peer"),
						},
						[]any{alSym("ret"), 1},
					},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_otp_link_remove_locked",
			[]any{[]any{alSym("act"), alSym("i64")}, []any{alSym("peer"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("cur"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 176},
					},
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
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
								alSym("peer"),
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("prev"), 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 176, alSym("nxt")},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 8, alSym("nxt")},
								},
								[]any{alSym("call-void"), "rt_w2p_mon_free", alSym("cur")},
								[]any{alSym("call-void"), "rt_acr_desc_release", alSym("peer")},
								[]any{alSym("ret"), 1},
							},
						},
						[]any{alSym("set!"), alSym("prev"), alSym("cur")},
						[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_otp_link_remove_lid_locked",
			[]any{[]any{alSym("act"), alSym("i64")}, []any{alSym("lid"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("cur"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 176},
					},
					[]any{alSym("prev"), alSym("i64"), 0},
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
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
							},
							[]any{
								alSym("praw"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
							},
							[]any{alSym("peer"), alSym("i64"), []any{alSym("and"), alSym("praw"), -2}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("peer"), 0},
								[]any{
									alSym("=="),
									[]any{
										alSym("and"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 0},
										4294967295,
									},
									alSym("lid"),
								},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("praw"), 1}, 0},
									[]any{alSym("ret"), 2},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("prev"), 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 176, alSym("nxt")},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 8, alSym("nxt")},
								},
								[]any{alSym("call-void"), "rt_w2p_mon_free", alSym("cur")},
								[]any{alSym("call-void"), "rt_acr_desc_release", alSym("peer")},
								[]any{alSym("ret"), 1},
							},
						},
						[]any{alSym("set!"), alSym("prev"), alSym("cur")},
						[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_otp_link_mark_locked",
			[]any{[]any{alSym("act"), alSym("i64")}, []any{alSym("peer"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("cur"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 176},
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
							alSym("peer"),
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("cur")},
								0,
								[]any{alSym("or"), alSym("peer"), 1},
							},
							[]any{alSym("ret"), 1},
						},
					},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_otp_link_unmark_locked",
			[]any{[]any{alSym("act"), alSym("i64")}, []any{alSym("peer"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("cur"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 176},
					},
					[]any{alSym("prev"), alSym("i64"), 0},
					[]any{alSym("tag"), alSym("i64"), []any{alSym("or"), alSym("peer"), 1}},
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
							[]any{
								alSym("=="),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
								alSym("tag"),
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("prev"), 0},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("act")}, 176, alSym("nxt")},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 8, alSym("nxt")},
								},
								[]any{alSym("call-void"), "rt_w2p_mon_free", alSym("cur")},
								[]any{alSym("call-void"), "rt_acr_desc_release", alSym("peer")},
								[]any{alSym("ret"), 1},
							},
						},
						[]any{alSym("set!"), alSym("prev"), alSym("cur")},
						[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
	}
}

// Collect helpers to force a local exit or deliver a detached exit message.
// local
func xaAcrLinksExitDelivery() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_otp_force_exit",
			[]any{[]any{alSym("target"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("widx"),
						alSym("i64"),
						[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 8},
					},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("widx"), 0}, []any{alSym("ret")}},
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
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("warr"), 0}, []any{alSym("ret")}},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("mlk"), alSym("i64"), []any{alSym("+"), alSym("target"), 64}},
							[]any{alSym("w"), alSym("i64"), 0},
							[]any{alSym("need_wake"), alSym("i64"), 0},
							[]any{alSym("pushed"), alSym("i64"), 0},
							[]any{alSym("marked"), alSym("i64"), 0},
						},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("mlk")},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 88},
								0,
							},
							[]any{
								alSym("progn"),
								[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 192, 2},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("tc"),
											alSym("i64"),
											[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 32},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("tc"), 0},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("job"),
													alSym("i64"),
													[]any{
														alSym("load-acq"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 122984}},
														0,
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("job"), 0},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("child_pid"),
															alSym("i64"),
															[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 120},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym(">"), alSym("child_pid"), 1},
														[]any{alSym("sys-void"), alSym("kill"), alSym("child_pid"), 9},
													},
												},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("marked"), 1},
								[]any{
									alSym("set!"),
									alSym("widx"),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 8},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("widx"), 0},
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
													[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 8},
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
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 16},
															4,
														},
														[]any{
															alSym("let-mv"),
															[]any{[]any{alSym("_old_fe"), alSym("i64")}, []any{alSym("fe_ok"), alSym("b1")}},
															[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 16, 4, 0},
															[]any{
																alSym("if"),
																alSym("fe_ok"),
																[]any{
																	alSym("progn"),
																	[]any{alSym("call-void"), "rt_acr_timer_remove_locked", alSym("w"), alSym("target")},
																	[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 128, 0},
																	[]any{alSym("call-void"), "rt_acr_runq_push_locked", alSym("w"), alSym("target")},
																	[]any{alSym("set!"), alSym("pushed"), 1},
																	[]any{
																		alSym("set!"),
																		alSym("need_wake"),
																		[]any{alSym("call"), "rt_acr_claim_worker_wake_ex", alSym("w")},
																	},
																},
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
								},
							},
						},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("need_wake"), 0},
							[]any{alSym("call-void"), "rt_acr_signal_worker", alSym("w"), alSym("need_wake")},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("pushed"), 0},
								[]any{alSym("call-void"), "rt_acr_wake_sleeping_peer", alSym("w")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("marked"), 0},
							[]any{alSym("call-void"), "rt_acr_reactor_cancel_actor", alSym("target")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_otp_deliver_exit_sym",
			[]any{
				[]any{alSym("dst_act"), alSym("i64")},
				[]any{alSym("raw_pid"), alSym("i64")},
				[]any{alSym("kind"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("enc"), alSym("i64"), []any{alSym("call"), "rt_w2p_msg_alloc", 0}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("enc"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("enc"), 24}}},
						[]any{alSym("plen"), alSym("i64"), 33},
					},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 0, []any{alSym("trunc"), alSym("i8"), 5}},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 1, []any{alSym("trunc"), alSym("i8"), 4}},
					[]any{alSym("store"), alSym("i32"), alSym("p"), 2, []any{alSym("trunc"), alSym("i32"), 4}},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 6, []any{alSym("trunc"), alSym("i8"), 101}},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 7, []any{alSym("trunc"), alSym("i8"), 120}},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 8, []any{alSym("trunc"), alSym("i8"), 105}},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 9, []any{alSym("trunc"), alSym("i8"), 116}},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 10, []any{alSym("trunc"), alSym("i8"), 5}},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 11, []any{alSym("trunc"), alSym("i8"), 8}},
					[]any{alSym("store"), alSym("i64"), alSym("p"), 12, alSym("raw_pid")},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 20, []any{alSym("trunc"), alSym("i8"), 5}},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 21, []any{alSym("trunc"), alSym("i8"), 4}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("kind"), 0},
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
							alSym("if"),
							[]any{alSym("=="), alSym("kind"), 3},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i32"), alSym("p"), 22, []any{alSym("trunc"), alSym("i32"), 6}},
								[]any{alSym("store"), alSym("i8"), alSym("p"), 26, []any{alSym("trunc"), alSym("i8"), 110}},
								[]any{alSym("store"), alSym("i8"), alSym("p"), 27, []any{alSym("trunc"), alSym("i8"), 111}},
								[]any{alSym("store"), alSym("i8"), alSym("p"), 28, []any{alSym("trunc"), alSym("i8"), 112}},
								[]any{alSym("store"), alSym("i8"), alSym("p"), 29, []any{alSym("trunc"), alSym("i8"), 114}},
								[]any{alSym("store"), alSym("i8"), alSym("p"), 30, []any{alSym("trunc"), alSym("i8"), 111}},
								[]any{alSym("store"), alSym("i8"), alSym("p"), 31, []any{alSym("trunc"), alSym("i8"), 99}},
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
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("enc")}, 16, alSym("plen")},
					[]any{
						alSym("if"),
						[]any{
							alSym("<="),
							[]any{alSym("call"), "rt_acr_deliver_msg", alSym("dst_act"), alSym("enc"), 0},
							0,
						},
						[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("enc")},
					},
				},
			},
		},
	}
}

// Collect local link, unlink, liveness and trap-exit entry points.
// local
func xaAcrLinksLinkApi() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_link",
			[]any{[]any{alSym("target_pid_val"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 32},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("target_pid_val")}}},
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
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_not_pid"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("self_act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}},
						[]any{
							alSym("raw_pid"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("-"), []any{alSym("val->i64"), alSym("target_pid_val")}, 5},
								},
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
									[]any{alSym("call"), "rt_acr_tbl_lookup", alSym("dst_local")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("target"), alSym("self_act")},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_acr_desc_release", alSym("target")},
									[]any{alSym("ret"), []any{alSym("true")}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("target"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("n1"), alSym("i64"), []any{alSym("call"), "rt_w2p_mon_alloc"}},
										[]any{alSym("n2"), alSym("i64"), []any{alSym("call"), "rt_w2p_mon_alloc"}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("=="), alSym("n1"), 0}, []any{alSym("=="), alSym("n2"), 0}},
										[]any{
											alSym("progn"),
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("n1"), 0},
												[]any{alSym("call-void"), "rt_w2p_mon_free", alSym("n1")},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("n2"), 0},
												[]any{alSym("call-void"), "rt_w2p_mon_free", alSym("n2")},
											},
											[]any{alSym("call-void"), "rt_acr_desc_release", alSym("target")},
											[]any{alSym("call-void"), "rt_gc_oom"},
											[]any{alSym("ret"), []any{nil}},
										},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("lo"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{alSym("u<"), alSym("self_act"), alSym("target")},
													alSym("self_act"),
													alSym("target"),
												},
											},
											[]any{
												alSym("hi"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{alSym("u<"), alSym("self_act"), alSym("target")},
													alSym("target"),
													alSym("self_act"),
												},
											},
											[]any{alSym("lo_lk"), alSym("i64"), []any{alSym("+"), alSym("lo"), 64}},
											[]any{alSym("hi_lk"), alSym("i64"), []any{alSym("+"), alSym("hi"), 64}},
											[]any{alSym("linked"), alSym("i64"), 0},
										},
										[]any{alSym("call-void"), "rt_spin_lock", alSym("lo_lk")},
										[]any{alSym("call-void"), "rt_spin_lock", alSym("hi_lk")},
										[]any{
											alSym("if"),
											[]any{
												alSym("!="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 88},
												0,
											},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("linked"), 1},
												[]any{
													alSym("if"),
													[]any{
														alSym("=="),
														[]any{alSym("call"), "rt_acr_otp_link_has_locked", alSym("self_act"), alSym("target")},
														0,
													},
													[]any{
														alSym("progn"),
														[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("self_act")}, 208, 1},
														[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 208, 1},
														[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n1")}, 0, alSym("target")},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("n1")},
															8,
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("self_act")}, 176},
														},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("self_act")},
															176,
															alSym("n1"),
														},
														[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n2")}, 0, alSym("self_act")},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("n2")},
															8,
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 176},
														},
														[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 176, alSym("n2")},
														[]any{alSym("set!"), alSym("n1"), 0},
														[]any{alSym("set!"), alSym("n2"), 0},
													},
												},
											},
										},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("hi_lk")},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("lo_lk")},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("n1"), 0},
											[]any{alSym("call-void"), "rt_w2p_mon_free", alSym("n1")},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("n2"), 0},
											[]any{alSym("call-void"), "rt_w2p_mon_free", alSym("n2")},
										},
										[]any{alSym("call-void"), "rt_acr_desc_release", alSym("target")},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("linked"), 0},
											[]any{alSym("ret"), []any{alSym("true")}},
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
							[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("self_act")}, 184},
							0,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_acr_otp_deliver_exit_sym", alSym("self_act"), alSym("raw_pid"), 3},
							[]any{alSym("ret"), []any{alSym("true")}},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_noproc"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_unlink",
			[]any{[]any{alSym("target_pid_val"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 32},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("target_pid_val")}}},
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
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_not_pid"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("self_act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}},
						[]any{
							alSym("raw_pid"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("-"), []any{alSym("val->i64"), alSym("target_pid_val")}, 5},
								},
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
									[]any{alSym("call"), "rt_acr_tbl_lookup", alSym("dst_local")},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("target"), 0},
									[]any{alSym("!="), alSym("target"), alSym("self_act")},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("lo"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym("u<"), alSym("self_act"), alSym("target")},
												alSym("self_act"),
												alSym("target"),
											},
										},
										[]any{
											alSym("hi"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym("u<"), alSym("self_act"), alSym("target")},
												alSym("target"),
												alSym("self_act"),
											},
										},
										[]any{alSym("lo_lk"), alSym("i64"), []any{alSym("+"), alSym("lo"), 64}},
										[]any{alSym("hi_lk"), alSym("i64"), []any{alSym("+"), alSym("hi"), 64}},
									},
									[]any{alSym("call-void"), "rt_spin_lock", alSym("lo_lk")},
									[]any{alSym("call-void"), "rt_spin_lock", alSym("hi_lk")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("_r1"),
												alSym("i64"),
												[]any{alSym("call"), "rt_acr_otp_link_remove_locked", alSym("self_act"), alSym("target")},
											},
											[]any{
												alSym("_r2"),
												alSym("i64"),
												[]any{alSym("call"), "rt_acr_otp_link_remove_locked", alSym("target"), alSym("self_act")},
											},
										},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("hi_lk")},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("lo_lk")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("target"), 0},
								[]any{alSym("call-void"), "rt_acr_desc_release", alSym("target")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("target"), alSym("self_act")},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("mlk"), alSym("i64"), []any{alSym("+"), alSym("self_act"), 64}},
										[]any{alSym("st"), alSym("i64"), 0},
									},
									[]any{
										alSym("while"),
										[]any{alSym("=="), 1, 1},
										[]any{alSym("call-void"), "rt_spin_lock", alSym("mlk")},
										[]any{
											alSym("set!"),
											alSym("st"),
											[]any{alSym("call"), "rt_acr_otp_link_remove_lid_locked", alSym("self_act"), alSym("dst_local")},
										},
										[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
										[]any{alSym("if"), []any{alSym("!="), alSym("st"), 2}, []any{alSym("break")}},
										[]any{alSym("sys-void"), alSym("sched_yield")},
									},
								},
							},
						},
					},
					[]any{alSym("ret"), []any{alSym("true")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_pid_alive",
			[]any{[]any{alSym("target_pid_val"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 32},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("target_pid_val")}}},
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
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_not_pid"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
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
						[]any{alSym("ret"), []any{alSym("true")}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("lf"),
								alSym("i64"),
								[]any{alSym("call"), "rt_acr_tbl_alive_lf", alSym("dst_local")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("lf"), 0},
							[]any{
								alSym("ret"),
								[]any{alSym("if"), []any{alSym("!="), alSym("lf"), 0}, []any{alSym("true")}, []any{nil}},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("target"),
								alSym("i64"),
								[]any{alSym("call"), "rt_acr_tbl_lookup", alSym("dst_local")},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("target"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("live"),
									alSym("i64"),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 88},
								},
							},
							[]any{alSym("call-void"), "rt_acr_desc_release", alSym("target")},
							[]any{
								alSym("ret"),
								[]any{alSym("if"), []any{alSym("!="), alSym("live"), 0}, []any{alSym("true")}, []any{nil}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_trap_exit",
			[]any{[]any{alSym("flag_val"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("self_act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}},
					[]any{
						alSym("new_f"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("val->i64"), alSym("flag_val")}, 7}, 0, 1},
					},
					[]any{alSym("mlk"), alSym("i64"), []any{alSym("+"), alSym("self_act"), 64}},
					[]any{alSym("prev"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("mlk")},
				[]any{
					alSym("set!"),
					alSym("prev"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("self_act")}, 184},
				},
				[]any{
					alSym("store-rel"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("self_act")},
					184,
					alSym("new_f"),
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
				[]any{
					alSym("ret"),
					[]any{alSym("if"), []any{alSym("!="), alSym("prev"), 0}, []any{alSym("true")}, []any{nil}},
				},
			},
		},
	}
}

// Collect the explicit exit-signal entry point and the reaper propagation hook.
// local
func xaAcrLinksExitPropagation() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_exit_signal",
			[]any{[]any{alSym("target_pid_val"), alSym("val")}, []any{alSym("reason_val"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 32},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("target_pid_val")}}},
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
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_not_pid"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("pid_keep"), alSym("val"), alSym("target_pid_val")},
						[]any{alSym("reason_keep"), alSym("val"), alSym("reason_val")},
						[]any{
							alSym("kill_sym"),
							alSym("val"),
							[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "acr_d_sym_kill"}},
						},
						[]any{
							alSym("norm_sym"),
							alSym("val"),
							[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "acr_d_sym_normal"}},
						},
						[]any{
							alSym("is_kill"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("val->i64"), alSym("reason_keep")},
									[]any{alSym("val->i64"), alSym("kill_sym")},
								},
								1,
								0,
							},
						},
						[]any{
							alSym("is_norm"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("val->i64"), alSym("reason_keep")},
									[]any{alSym("val->i64"), alSym("norm_sym")},
								},
								1,
								0,
							},
						},
						[]any{
							alSym("raw_pid"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pid_keep")}, 5}},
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
						alSym("let"),
						[]any{[]any{alSym("self_act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("!="), alSym("dst_node"), alSym("my_node")},
								[]any{alSym("!="), alSym("dst_node"), 0},
							},
							[]any{alSym("ret"), []any{alSym("true")}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("target"),
									alSym("i64"),
									[]any{alSym("call"), "rt_acr_tbl_lookup", alSym("dst_local")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("target"), 0},
								[]any{alSym("ret"), []any{alSym("true")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("is_kill"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("target"), alSym("self_act")},
											[]any{
												alSym(">="),
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 8},
												0,
											},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_acr_desc_release", alSym("target")},
											[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_killed"}},
											[]any{alSym("ret"), []any{alSym("true")}},
										},
									},
									[]any{alSym("call-void"), "rt_acr_otp_force_exit", alSym("target")},
									[]any{alSym("call-void"), "rt_acr_desc_release", alSym("target")},
									[]any{alSym("ret"), []any{alSym("true")}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("trap"),
										alSym("i64"),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 184},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("trap"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("is_norm"), 0},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{alSym("=="), alSym("target"), alSym("self_act")},
														[]any{
															alSym(">="),
															[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 8},
															0,
														},
													},
													[]any{
														alSym("progn"),
														[]any{alSym("call-void"), "rt_acr_desc_release", alSym("target")},
														[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_killed"}},
														[]any{alSym("ret"), []any{alSym("true")}},
													},
												},
												[]any{alSym("call-void"), "rt_acr_otp_force_exit", alSym("target")},
											},
										},
										[]any{alSym("call-void"), "rt_acr_desc_release", alSym("target")},
										[]any{alSym("ret"), []any{alSym("true")}},
									},
								},
							},
							[]any{alSym("call-void"), "rt_acr_desc_release", alSym("target")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("sender_pid"), alSym("val"), []any{alSym("call"), "rt_acr_self"}},
									[]any{
										alSym("exit_sym"),
										alSym("val"),
										[]any{alSym("call"), "rt_b_string_to_symbol", []any{alSym("data"), "acr_d_sym_exit"}},
									},
									[]any{
										alSym("tail1"),
										alSym("val"),
										[]any{alSym("call"), "rt_b_cons", alSym("reason_keep"), []any{nil}},
									},
									[]any{
										alSym("tail2"),
										alSym("val"),
										[]any{alSym("call"), "rt_b_cons", alSym("sender_pid"), alSym("tail1")},
									},
									[]any{
										alSym("msg_val"),
										alSym("val"),
										[]any{alSym("call"), "rt_b_cons", alSym("exit_sym"), alSym("tail2")},
									},
									[]any{alSym("enc"), alSym("i64"), []any{alSym("call"), "rt_wire_encode", alSym("msg_val"), 256}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("enc"), 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{alSym("dst"), alSym("i64"), []any{alSym("call"), "rt_acr_tbl_lookup", alSym("dst_local")}},
											[]any{alSym("delivered"), alSym("i64"), 0},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("dst"), 0},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{
														alSym("!="),
														[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dst")}, 184},
														0,
													},
													[]any{
														alSym("set!"),
														alSym("delivered"),
														[]any{alSym("call"), "rt_acr_deliver_msg", alSym("dst"), alSym("enc"), 0},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("is_norm"), 0},
														[]any{
															alSym("if"),
															[]any{
																alSym("and"),
																[]any{alSym("=="), alSym("dst"), alSym("self_act")},
																[]any{
																	alSym(">="),
																	[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dst")}, 8},
																	0,
																},
															},
															[]any{
																alSym("progn"),
																[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("enc")},
																[]any{alSym("set!"), alSym("enc"), 0},
																[]any{alSym("call-void"), "rt_acr_desc_release", alSym("dst")},
																[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "acr_d_msg_killed"}},
																[]any{alSym("ret"), []any{alSym("true")}},
															},
															[]any{alSym("call-void"), "rt_acr_otp_force_exit", alSym("dst")},
														},
													},
												},
												[]any{alSym("call-void"), "rt_acr_desc_release", alSym("dst")},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("enc"), 0},
												[]any{alSym("<="), alSym("delivered"), 0},
											},
											[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("enc")},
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
		[]any{
			alSym("routine"),
			"rt_acr_propagate_links",
			[]any{[]any{alSym("dying_act"), alSym("i64")}, []any{alSym("is_err"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("mlk"), alSym("i64"), []any{alSym("+"), alSym("dying_act"), 64}},
					[]any{alSym("links"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("mlk")},
				[]any{
					alSym("set!"),
					alSym("links"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dying_act")}, 176},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dying_act")}, 176, 0},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
				[]any{alSym("if"), []any{alSym("=="), alSym("links"), 0}, []any{alSym("ret")}},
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
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dying_act")}, 0},
								4294967295,
							},
						},
						[]any{
							alSym("raw_pid"),
							alSym("i64"),
							[]any{alSym("or"), []any{alSym("shl"), alSym("nid"), 32}, alSym("lid")},
						},
						[]any{alSym("cur"), alSym("i64"), alSym("links")},
					},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("cur"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("peer"),
									alSym("i64"),
									[]any{
										alSym("and"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
										-2,
									},
								},
								[]any{
									alSym("nxt"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
								},
							},
							[]any{alSym("call-void"), "rt_w2p_mon_free", alSym("cur")},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("peer"), 0},
									[]any{alSym("!="), alSym("peer"), alSym("dying_act")},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("plk"), alSym("i64"), []any{alSym("+"), alSym("peer"), 64}},
										[]any{alSym("marked"), alSym("i64"), 0},
										[]any{alSym("palive"), alSym("i64"), 0},
										[]any{alSym("ptrap"), alSym("i64"), 0},
									},
									[]any{alSym("call-void"), "rt_spin_lock", alSym("plk")},
									[]any{
										alSym("set!"),
										alSym("marked"),
										[]any{alSym("call"), "rt_acr_otp_link_mark_locked", alSym("peer"), alSym("dying_act")},
									},
									[]any{
										alSym("set!"),
										alSym("palive"),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 88},
									},
									[]any{
										alSym("set!"),
										alSym("ptrap"),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("peer")}, 184},
									},
									[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("!="), alSym("marked"), 0},
											[]any{alSym("!="), alSym("palive"), 0},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("ptrap"), 0},
											[]any{
												alSym("call-void"),
												"rt_acr_otp_deliver_exit_sym",
												alSym("peer"),
												alSym("raw_pid"),
												[]any{alSym("if"), []any{alSym("=="), alSym("is_err"), 0}, 0, 1},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("is_err"), 0},
												[]any{alSym("call-void"), "rt_acr_otp_force_exit", alSym("peer")},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("marked"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("call-void"), "rt_spin_lock", alSym("plk")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("_r"),
														alSym("i64"),
														[]any{alSym("call"), "rt_acr_otp_link_unmark_locked", alSym("peer"), alSym("dying_act")},
													},
												},
												[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
											},
										},
									},
								},
							},
							[]any{alSym("call-void"), "rt_acr_desc_release", alSym("peer")},
							[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
						},
					},
				},
			},
		},
	}
}

// Collect connection lifecycle and outgoing remote-monitor bookkeeping routines.
// local
func xaAcrLinksRemoteMonitorNodes() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_conn_alloc",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_conn_fl_lock"}},
					[]any{alSym("fl"), alSym("i64"), []any{alSym("sym-addr"), "acr_conn_fl_head"}},
					[]any{alSym("n"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("set!"),
					alSym("n"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fl")}, 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("n"), 0},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("fl")},
						0,
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n")}, 0},
					},
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 0},
					[]any{alSym("set!"), alSym("n"), []any{alSym("call"), "rt_perm_alloc_try", 48}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("n"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("np"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("n")}}},
						[]any{alSym("store"), alSym("i64"), alSym("np"), 0, 0},
						[]any{alSym("store-rel"), alSym("i64"), alSym("np"), 8, -1},
						[]any{alSym("store-rel"), alSym("i64"), alSym("np"), 16, 1},
						[]any{alSym("store"), alSym("i64"), alSym("np"), 24, -1},
						[]any{alSym("store"), alSym("i64"), alSym("np"), 32, 0},
						[]any{alSym("store"), alSym("i64"), alSym("np"), 40, 0},
					},
				},
				[]any{alSym("ret"), alSym("n")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_conn_release",
			[]any{[]any{alSym("conn"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("conn"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("prev"),
						alSym("i64"),
						[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("conn")}, 16, -1},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("prev"), 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_conn_fl_lock"}},
							[]any{alSym("fl"), alSym("i64"), []any{alSym("sym-addr"), "acr_conn_fl_head"}},
						},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("conn")},
							0,
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fl")}, 0},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fl")}, 0, alSym("conn")},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_conn_close",
			[]any{[]any{alSym("conn"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("conn"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("old_fd"), alSym("i64"), -1}},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("conn")},
				[]any{
					alSym("set!"),
					alSym("old_fd"),
					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("conn")}, 8},
				},
				[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("conn")}, 8, -1},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("conn")},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("old_fd"), 0},
					[]any{alSym("sys-void"), alSym("close"), alSym("old_fd")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_rmon_alloc",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_rmon_fl_lock"}},
					[]any{alSym("fl"), alSym("i64"), []any{alSym("sym-addr"), "acr_rmon_fl_head"}},
					[]any{alSym("n"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("set!"),
					alSym("n"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fl")}, 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("n"), 0},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("fl")},
						0,
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n")}, 0},
					},
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 0},
					[]any{alSym("set!"), alSym("n"), []any{alSym("call"), "rt_perm_alloc_try", 64}},
				},
				[]any{alSym("ret"), alSym("n")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_rmon_free",
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("n"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_rmon_fl_lock"}},
					[]any{alSym("fl"), alSym("i64"), []any{alSym("sym-addr"), "acr_rmon_fl_head"}},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("n")},
					0,
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fl")}, 0},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fl")}, 0, alSym("n")},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_rmon_add",
			[]any{
				[]any{alSym("ref"), alSym("i64")},
				[]any{alSym("watcher_node"), alSym("i64")},
				[]any{alSym("watcher_lid"), alSym("i64")},
				[]any{alSym("remote_pid"), alSym("i64")},
				[]any{alSym("target_node"), alSym("i64")},
				[]any{alSym("conn_gen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_acr_rmon_alloc"}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("n"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_rmon_lock"}},
						[]any{alSym("hd"), alSym("i64"), []any{alSym("sym-addr"), "acr_rmon_head"}},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n")}, 8, alSym("ref")},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("n")},
						16,
						alSym("watcher_lid"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("n")},
						24,
						alSym("remote_pid"),
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("n")},
						32,
						alSym("target_node"),
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n")}, 40, alSym("conn_gen")},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("n")},
						48,
						alSym("watcher_node"),
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n")}, 56, 0},
					[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("n")},
						0,
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0},
					},
					[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0, alSym("n")},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_rmon_take_node",
			[]any{[]any{alSym("ref"), alSym("i64")}, []any{alSym("req_owner"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_rmon_lock"}},
					[]any{alSym("hd"), alSym("i64"), []any{alSym("sym-addr"), "acr_rmon_head"}},
					[]any{alSym("node"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("cur"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0},
						},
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
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
										alSym("ref"),
									},
									[]any{
										alSym("or"),
										[]any{alSym("=="), alSym("req_owner"), 0},
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
											alSym("req_owner"),
										},
									},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("prev"), 0},
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0, alSym("nxt")},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 0, alSym("nxt")},
									},
									[]any{alSym("set!"), alSym("node"), alSym("cur")},
									[]any{alSym("break")},
								},
							},
							[]any{alSym("set!"), alSym("prev"), alSym("cur")},
							[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
				[]any{alSym("ret"), alSym("node")},
			},
		},
	}
}

// Collect the encoding and authenticated delivery routines for remote DOWN messages.
// local
func xaAcrLinksRemoteMonitorDelivery() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_deliver_rmon_down",
			[]any{
				[]any{alSym("dst_act"), alSym("i64")},
				[]any{alSym("ref"), alSym("i64")},
				[]any{alSym("remote_pid"), alSym("i64")},
				[]any{alSym("reason_code"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("enc"), alSym("i64"), []any{alSym("call"), "rt_w2p_msg_alloc", 0}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("enc"), 0}, []any{alSym("ret")}},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("p"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("enc"), 24}}},
						[]any{alSym("plen"), alSym("i64"), 44},
					},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 0, []any{alSym("trunc"), alSym("i8"), 5}},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 1, []any{alSym("trunc"), alSym("i8"), 4}},
					[]any{alSym("store"), alSym("i32"), alSym("p"), 2, []any{alSym("trunc"), alSym("i32"), 5}},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 6, []any{alSym("trunc"), alSym("i8"), 58}},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 7, []any{alSym("trunc"), alSym("i8"), 100}},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 8, []any{alSym("trunc"), alSym("i8"), 111}},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 9, []any{alSym("trunc"), alSym("i8"), 119}},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 10, []any{alSym("trunc"), alSym("i8"), 110}},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 11, []any{alSym("trunc"), alSym("i8"), 5}},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 12, []any{alSym("trunc"), alSym("i8"), 1}},
					[]any{alSym("store"), alSym("i64"), alSym("p"), 13, alSym("ref")},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 21, []any{alSym("trunc"), alSym("i8"), 5}},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 22, []any{alSym("trunc"), alSym("i8"), 8}},
					[]any{alSym("store"), alSym("i64"), alSym("p"), 23, alSym("remote_pid")},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 31, []any{alSym("trunc"), alSym("i8"), 5}},
					[]any{alSym("store"), alSym("i8"), alSym("p"), 32, []any{alSym("trunc"), alSym("i8"), 4}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("reason_code"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i32"), alSym("p"), 33, []any{alSym("trunc"), alSym("i32"), 6}},
							[]any{alSym("store"), alSym("i8"), alSym("p"), 37, []any{alSym("trunc"), alSym("i8"), 110}},
							[]any{alSym("store"), alSym("i8"), alSym("p"), 38, []any{alSym("trunc"), alSym("i8"), 111}},
							[]any{alSym("store"), alSym("i8"), alSym("p"), 39, []any{alSym("trunc"), alSym("i8"), 114}},
							[]any{alSym("store"), alSym("i8"), alSym("p"), 40, []any{alSym("trunc"), alSym("i8"), 109}},
							[]any{alSym("store"), alSym("i8"), alSym("p"), 41, []any{alSym("trunc"), alSym("i8"), 97}},
							[]any{alSym("store"), alSym("i8"), alSym("p"), 42, []any{alSym("trunc"), alSym("i8"), 108}},
							[]any{alSym("store"), alSym("i8"), alSym("p"), 43, []any{alSym("trunc"), alSym("i8"), 0}},
							[]any{alSym("set!"), alSym("plen"), 44},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("reason_code"), 1},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i32"), alSym("p"), 33, []any{alSym("trunc"), alSym("i32"), 5}},
								[]any{alSym("store"), alSym("i8"), alSym("p"), 37, []any{alSym("trunc"), alSym("i8"), 101}},
								[]any{alSym("store"), alSym("i8"), alSym("p"), 38, []any{alSym("trunc"), alSym("i8"), 114}},
								[]any{alSym("store"), alSym("i8"), alSym("p"), 39, []any{alSym("trunc"), alSym("i8"), 114}},
								[]any{alSym("store"), alSym("i8"), alSym("p"), 40, []any{alSym("trunc"), alSym("i8"), 111}},
								[]any{alSym("store"), alSym("i8"), alSym("p"), 41, []any{alSym("trunc"), alSym("i8"), 114}},
								[]any{alSym("store"), alSym("i8"), alSym("p"), 42, []any{alSym("trunc"), alSym("i8"), 0}},
								[]any{alSym("set!"), alSym("plen"), 43},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("reason_code"), 2},
								[]any{
									alSym("progn"),
									[]any{alSym("store"), alSym("i32"), alSym("p"), 33, []any{alSym("trunc"), alSym("i32"), 6}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 37, []any{alSym("trunc"), alSym("i8"), 110}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 38, []any{alSym("trunc"), alSym("i8"), 111}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 39, []any{alSym("trunc"), alSym("i8"), 112}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 40, []any{alSym("trunc"), alSym("i8"), 114}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 41, []any{alSym("trunc"), alSym("i8"), 111}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 42, []any{alSym("trunc"), alSym("i8"), 99}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 43, []any{alSym("trunc"), alSym("i8"), 0}},
									[]any{alSym("set!"), alSym("plen"), 44},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("store"), alSym("i32"), alSym("p"), 33, []any{alSym("trunc"), alSym("i32"), 13}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 37, []any{alSym("trunc"), alSym("i8"), 58}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 38, []any{alSym("trunc"), alSym("i8"), 110}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 39, []any{alSym("trunc"), alSym("i8"), 111}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 40, []any{alSym("trunc"), alSym("i8"), 99}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 41, []any{alSym("trunc"), alSym("i8"), 111}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 42, []any{alSym("trunc"), alSym("i8"), 110}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 43, []any{alSym("trunc"), alSym("i8"), 110}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 44, []any{alSym("trunc"), alSym("i8"), 101}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 45, []any{alSym("trunc"), alSym("i8"), 99}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 46, []any{alSym("trunc"), alSym("i8"), 116}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 47, []any{alSym("trunc"), alSym("i8"), 105}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 48, []any{alSym("trunc"), alSym("i8"), 111}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 49, []any{alSym("trunc"), alSym("i8"), 110}},
									[]any{alSym("store"), alSym("i8"), alSym("p"), 50, []any{alSym("trunc"), alSym("i8"), 0}},
									[]any{alSym("set!"), alSym("plen"), 51},
								},
							},
						},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("enc")}, 16, alSym("plen")},
					[]any{
						alSym("if"),
						[]any{
							alSym("<="),
							[]any{alSym("call"), "rt_acr_deliver_msg", alSym("dst_act"), alSym("enc"), 0},
							0,
						},
						[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("enc")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_rmon_handle_down",
			[]any{
				[]any{alSym("peer_node"), alSym("i64")},
				[]any{alSym("conn_gen"), alSym("i64")},
				[]any{alSym("ref"), alSym("i64")},
				[]any{alSym("remote_pid"), alSym("i64")},
				[]any{alSym("reason_code"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<"), alSym("reason_code"), 0},
					[]any{alSym(">"), alSym("reason_code"), 3},
					[]any{alSym("!="), []any{alSym("shr"), alSym("remote_pid"), 32}, alSym("peer_node")},
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_rmon_lock"}},
					[]any{alSym("hd"), alSym("i64"), []any{alSym("sym-addr"), "acr_rmon_head"}},
					[]any{alSym("wl"), alSym("i64"), 0},
					[]any{alSym("node"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("cur"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0},
						},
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
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
								},
								[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("cp"), 8}, alSym("ref")},
									[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("cp"), 24}, alSym("remote_pid")},
									[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("cp"), 32}, alSym("peer_node")},
									[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("cp"), 40}, alSym("conn_gen")},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("prev"), 0},
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0, alSym("nxt")},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 0, alSym("nxt")},
									},
									[]any{alSym("set!"), alSym("wl"), []any{alSym("load"), alSym("i64"), alSym("cp"), 16}},
									[]any{alSym("set!"), alSym("node"), alSym("cur")},
									[]any{alSym("break")},
								},
							},
							[]any{alSym("set!"), alSym("prev"), alSym("cur")},
							[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("node"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_acr_rmon_free", alSym("node")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("wact"), alSym("i64"), []any{alSym("call"), "rt_acr_tbl_lookup", alSym("wl")}}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("wact"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("call-void"),
										"rt_acr_deliver_rmon_down",
										alSym("wact"),
										alSym("ref"),
										alSym("remote_pid"),
										alSym("reason_code"),
									},
									[]any{alSym("call-void"), "rt_acr_desc_release", alSym("wact")},
								},
							},
						},
					},
				},
			},
		},
	}
}

// Collect generation-scoped remote-monitor cleanup and incoming watcher allocation.
// local
func xaAcrLinksRemoteMonitorCleanup() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_rmon_flush_node_gen",
			[]any{[]any{alSym("peer_node"), alSym("i64")}, []any{alSym("conn_gen"), alSym("i64")}},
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
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_rmon_head"}},
						0,
					},
					0,
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_rmon_lock"}},
					[]any{alSym("hd"), alSym("i64"), []any{alSym("sym-addr"), "acr_rmon_head"}},
					[]any{alSym("detached"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("cur"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0},
						},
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
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 32},
										alSym("peer_node"),
									},
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 40},
										alSym("conn_gen"),
									},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("prev"), 0},
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0, alSym("nxt")},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 0, alSym("nxt")},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("cur")},
										0,
										alSym("detached"),
									},
									[]any{alSym("set!"), alSym("detached"), alSym("cur")},
								},
								[]any{alSym("set!"), alSym("prev"), alSym("cur")},
							},
							[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("c"), alSym("i64"), alSym("detached")}},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("c"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("nxt"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 0},
								},
								[]any{
									alSym("ref"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 8},
								},
								[]any{
									alSym("wl"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 16},
								},
								[]any{
									alSym("rp"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 24},
								},
							},
							[]any{alSym("call-void"), "rt_acr_rmon_free", alSym("c")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("wact"), alSym("i64"), []any{alSym("call"), "rt_acr_tbl_lookup", alSym("wl")}}},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("wact"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("call-void"),
											"rt_acr_deliver_rmon_down",
											alSym("wact"),
											alSym("ref"),
											alSym("rp"),
											3,
										},
										[]any{alSym("call-void"), "rt_acr_desc_release", alSym("wact")},
									},
								},
							},
							[]any{alSym("set!"), alSym("c"), alSym("nxt")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_rmon_purge_watcher",
			[]any{[]any{alSym("watcher_lid"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_rmon_lock"}},
					[]any{alSym("hd"), alSym("i64"), []any{alSym("sym-addr"), "acr_rmon_head"}},
					[]any{alSym("detached"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("cur"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0},
						},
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
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 16},
									alSym("watcher_lid"),
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("prev"), 0},
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hd")}, 0, alSym("nxt")},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 0, alSym("nxt")},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("cur")},
										0,
										alSym("detached"),
									},
									[]any{alSym("set!"), alSym("detached"), alSym("cur")},
								},
								[]any{alSym("set!"), alSym("prev"), alSym("cur")},
							},
							[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("c"), alSym("i64"), alSym("detached")}},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("c"), 0},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("c")}},
								[]any{alSym("nxt"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 0}},
								[]any{alSym("ref"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 8}},
								[]any{alSym("rp"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 24}},
								[]any{alSym("tn"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 32}},
								[]any{alSym("cgen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 40}},
								[]any{alSym("wn"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 48}},
							},
							[]any{alSym("call-void"), "rt_acr_rmon_free", alSym("c")},
							[]any{
								alSym("call-void"),
								"rt_acr_node_send_demon_async",
								alSym("rp"),
								alSym("tn"),
								alSym("wn"),
								alSym("watcher_lid"),
								alSym("ref"),
								alSym("cgen"),
							},
							[]any{alSym("set!"), alSym("c"), alSym("nxt")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_rwatch_alloc",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_rwatch_fl_lock"}},
					[]any{alSym("fl"), alSym("i64"), []any{alSym("sym-addr"), "acr_rwatch_fl_head"}},
					[]any{alSym("n"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("set!"),
					alSym("n"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fl")}, 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("n"), 0},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("fl")},
						0,
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("n")}, 0},
					},
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 0},
					[]any{alSym("set!"), alSym("n"), []any{alSym("call"), "rt_perm_alloc_try", 64}},
				},
				[]any{alSym("ret"), alSym("n")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_rwatch_free",
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("n"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("lk"), alSym("i64"), []any{alSym("sym-addr"), "acr_rwatch_fl_lock"}},
					[]any{alSym("fl"), alSym("i64"), []any{alSym("sym-addr"), "acr_rwatch_fl_head"}},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("lk")},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("n")},
					0,
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fl")}, 0},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fl")}, 0, alSym("n")},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("lk")},
			},
		},
	}
}

// Collect the operations that attach, remove and purge incoming watchers.
// local
func xaAcrLinksRemoteWatcherRegistry() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_rwatch_attach",
			[]any{
				[]any{alSym("target_lid"), alSym("i64")},
				[]any{alSym("remote_pid"), alSym("i64")},
				[]any{alSym("watcher_node"), alSym("i64")},
				[]any{alSym("watcher_lid"), alSym("i64")},
				[]any{alSym("ref"), alSym("i64")},
				[]any{alSym("conn"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("conn"), 0}, []any{alSym("ret"), -1}},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("target"),
						alSym("i64"),
						[]any{alSym("call"), "rt_acr_tbl_lookup", alSym("target_lid")},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("target"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("rn"), alSym("i64"), []any{alSym("call"), "rt_acr_rwatch_alloc"}}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("rn"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_acr_desc_release", alSym("target")},
							[]any{alSym("ret"), -1},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("mlk"), alSym("i64"), []any{alSym("+"), alSym("target"), 64}},
							[]any{alSym("status"), alSym("i64"), 0},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("rn")},
							8,
							alSym("target_lid"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("rn")},
							16,
							alSym("remote_pid"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("rn")},
							24,
							alSym("watcher_node"),
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("rn")},
							32,
							alSym("watcher_lid"),
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rn")}, 40, alSym("ref")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rn")}, 48, alSym("conn")},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rn")}, 56, 0},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("mlk")},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("target")}, 88},
								0,
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("rlk"), alSym("i64"), []any{alSym("sym-addr"), "acr_rwatch_lock"}},
									[]any{alSym("rhd"), alSym("i64"), []any{alSym("sym-addr"), "acr_rwatch_head"}},
									[]any{alSym("dup"), alSym("i64"), 0},
								},
								[]any{alSym("call-void"), "rt_spin_lock", alSym("rlk")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("cur"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rhd")}, 0},
										},
									},
									[]any{
										alSym("while"),
										[]any{alSym("!="), alSym("cur"), 0},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}}},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("cp"), 24}, alSym("watcher_node")},
													[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("cp"), 32}, alSym("watcher_lid")},
													[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("cp"), 40}, alSym("ref")},
												},
												[]any{alSym("progn"), []any{alSym("set!"), alSym("dup"), 1}, []any{alSym("break")}},
											},
										},
										[]any{
											alSym("set!"),
											alSym("cur"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("dup"), 0},
									[]any{alSym("set!"), alSym("status"), 2},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("gcnt"),
												alSym("i64"),
												[]any{
													alSym("load-acq"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_rwatch_cnt"}},
													0,
												},
											},
											[]any{
												alSym("ccnt"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("conn")}, 32},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym(">="), alSym("ccnt"), 4096},
												[]any{alSym(">="), alSym("gcnt"), 16384},
											},
											[]any{alSym("set!"), alSym("status"), -1},
											[]any{
												alSym("progn"),
												[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("conn")}, 16, 1},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("conn")},
													32,
													[]any{alSym("+"), alSym("ccnt"), 1},
												},
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("rn")},
													0,
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rhd")}, 0},
												},
												[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rhd")}, 0, alSym("rn")},
												[]any{
													alSym("xadd"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_rwatch_cnt"}},
													0,
													1,
												},
												[]any{alSym("set!"), alSym("status"), 1},
											},
										},
									},
								},
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("rlk")},
							},
						},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("mlk")},
						[]any{alSym("call-void"), "rt_acr_desc_release", alSym("target")},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("status"), 1},
							[]any{alSym("call-void"), "rt_acr_rwatch_free", alSym("rn")},
						},
						[]any{alSym("ret"), alSym("status")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_rwatch_remove",
			[]any{
				[]any{alSym("conn"), alSym("i64")},
				[]any{alSym("target_lid"), alSym("i64")},
				[]any{alSym("watcher_node"), alSym("i64")},
				[]any{alSym("watcher_lid"), alSym("i64")},
				[]any{alSym("ref"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), alSym("conn"), 0},
					[]any{
						alSym("=="),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_rwatch_cnt"}},
							0,
						},
						0,
					},
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("rlk"), alSym("i64"), []any{alSym("sym-addr"), "acr_rwatch_lock"}},
					[]any{alSym("rhd"), alSym("i64"), []any{alSym("sym-addr"), "acr_rwatch_head"}},
					[]any{alSym("found"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("rlk")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("cur"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rhd")}, 0},
						},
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
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
								},
								[]any{alSym("cp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("cp"), 48}, alSym("conn")},
									[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("cp"), 8}, alSym("target_lid")},
									[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("cp"), 24}, alSym("watcher_node")},
									[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("cp"), 32}, alSym("watcher_lid")},
									[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("cp"), 40}, alSym("ref")},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("prev"), 0},
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rhd")}, 0, alSym("nxt")},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 0, alSym("nxt")},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("conn")},
										32,
										[]any{
											alSym("-"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("conn")}, 32},
											1,
										},
									},
									[]any{
										alSym("xadd"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_rwatch_cnt"}},
										0,
										-1,
									},
									[]any{alSym("set!"), alSym("found"), alSym("cur")},
									[]any{alSym("break")},
								},
							},
							[]any{alSym("set!"), alSym("prev"), alSym("cur")},
							[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("rlk")},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("found"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_acr_rwatch_free", alSym("found")},
						[]any{alSym("call-void"), "rt_acr_conn_release", alSym("conn")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_rwatch_purge_conn",
			[]any{[]any{alSym("conn"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), alSym("conn"), 0},
					[]any{
						alSym("=="),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_rwatch_cnt"}},
							0,
						},
						0,
					},
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("rlk"), alSym("i64"), []any{alSym("sym-addr"), "acr_rwatch_lock"}},
					[]any{alSym("rhd"), alSym("i64"), []any{alSym("sym-addr"), "acr_rwatch_head"}},
					[]any{alSym("detached"), alSym("i64"), 0},
					[]any{alSym("removed"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("rlk")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("cur"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rhd")}, 0},
						},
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
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 48},
									alSym("conn"),
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("prev"), 0},
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rhd")}, 0, alSym("nxt")},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 0, alSym("nxt")},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("cur")},
										0,
										alSym("detached"),
									},
									[]any{alSym("set!"), alSym("detached"), alSym("cur")},
									[]any{alSym("set!"), alSym("removed"), []any{alSym("+"), alSym("removed"), 1}},
								},
								[]any{alSym("set!"), alSym("prev"), alSym("cur")},
							},
							[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("removed"), 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("conn")},
							32,
							[]any{
								alSym("-"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("conn")}, 32},
								alSym("removed"),
							},
						},
						[]any{
							alSym("xadd"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_rwatch_cnt"}},
							0,
							[]any{alSym("-"), 0, alSym("removed")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("rlk")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("c"), alSym("i64"), alSym("detached")}},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("c"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("nxt"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 0},
								},
							},
							[]any{alSym("call-void"), "rt_acr_rwatch_free", alSym("c")},
							[]any{alSym("call-void"), "rt_acr_conn_release", alSym("conn")},
							[]any{alSym("set!"), alSym("c"), alSym("nxt")},
						},
					},
				},
			},
		},
	}
}

// Collect the reaper notification and outgoing demonitor routines.
// local
func xaAcrLinksRemoteWatchExit() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_acr_rwatch_on_exit",
			[]any{[]any{alSym("target_lid"), alSym("i64")}, []any{alSym("is_err"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("rlk"), alSym("i64"), []any{alSym("sym-addr"), "acr_rwatch_lock"}},
					[]any{alSym("rhd"), alSym("i64"), []any{alSym("sym-addr"), "acr_rwatch_head"}},
					[]any{alSym("detached"), alSym("i64"), 0},
					[]any{alSym("removed"), alSym("i64"), 0},
				},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("rlk")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("cur"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rhd")}, 0},
						},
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
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
									alSym("target_lid"),
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("cn"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 48},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("prev"), 0},
										[]any{alSym("store-rel"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rhd")}, 0, alSym("nxt")},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 0, alSym("nxt")},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("cn"), 0},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("cn")},
											32,
											[]any{
												alSym("-"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cn")}, 32},
												1,
											},
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("cur")},
										0,
										alSym("detached"),
									},
									[]any{alSym("set!"), alSym("detached"), alSym("cur")},
									[]any{alSym("set!"), alSym("removed"), []any{alSym("+"), alSym("removed"), 1}},
								},
								[]any{alSym("set!"), alSym("prev"), alSym("cur")},
							},
							[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("removed"), 0},
					[]any{
						alSym("xadd"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "acr_rwatch_cnt"}},
						0,
						[]any{alSym("-"), 0, alSym("removed")},
					},
				},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("rlk")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("c"), alSym("i64"), alSym("detached")},
						[]any{
							alSym("rc"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("=="), alSym("is_err"), 0}, 0, 1},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("!="), alSym("c"), 0},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("nxt"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 0},
								},
								[]any{
									alSym("rpid"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 16},
								},
								[]any{
									alSym("wl"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 32},
								},
								[]any{
									alSym("ref"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 40},
								},
								[]any{
									alSym("conn"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("c")}, 48},
								},
							},
							[]any{alSym("call-void"), "rt_acr_rwatch_free", alSym("c")},
							[]any{
								alSym("call-void"),
								"rt_acr_node_send_down_async",
								alSym("conn"),
								alSym("rpid"),
								alSym("wl"),
								alSym("ref"),
								alSym("rc"),
							},
							[]any{alSym("set!"), alSym("c"), alSym("nxt")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_acr_demonitor",
			[]any{[]any{alSym("ref_val"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 32},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("ref_val")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
					[]any{alSym("ret"), []any{alSym("true")}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ref"), alSym("i64"), []any{alSym("sar"), alSym("w"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("ref"), 0},
						[]any{alSym("ret"), []any{alSym("true")}},
					},
					[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("self_act"), alSym("i64"), []any{alSym("call"), "rt_acr_current_actor"}},
							[]any{
								alSym("my_lid"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("self_act")}, 0},
									4294967295,
								},
							},
							[]any{
								alSym("node"),
								alSym("i64"),
								[]any{alSym("call"), "rt_acr_rmon_take_node", alSym("ref"), alSym("my_lid")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("node"), 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("np"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("node")}},
									[]any{alSym("rpid"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("np"), 24}},
									[]any{alSym("tn"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("np"), 32}},
									[]any{alSym("cgen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("np"), 40}},
									[]any{alSym("wn"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("np"), 48}},
								},
								[]any{alSym("call-void"), "rt_acr_rmon_free", alSym("node")},
								[]any{
									alSym("call-void"),
									"rt_acr_node_send_demon_async",
									alSym("rpid"),
									alSym("tn"),
									alSym("wn"),
									alSym("my_lid"),
									alSym("ref"),
									alSym("cgen"),
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("true")}},
					},
				},
			},
		},
	}
}

// Return the ACR supervision and remote-monitor runtime routines in manifest order.
func xaAcrLinksRoutines() any {
	return xaAppendFast(
		xaAcrLinksLinkNodes(),
		xaAppendFast(
			xaAcrLinksExitDelivery(),
			xaAppendFast(
				xaAcrLinksLinkApi(),
				xaAppendFast(
					xaAcrLinksExitPropagation(),
					xaAppendFast(
						xaAcrLinksRemoteMonitorNodes(),
						xaAppendFast(
							xaAcrLinksRemoteMonitorDelivery(),
							xaAppendFast(
								xaAcrLinksRemoteMonitorCleanup(),
								xaAppendFast(xaAcrLinksRemoteWatcherRegistry(), xaAcrLinksRemoteWatchExit()),
							),
						),
					),
				),
			),
		),
	)
}

// Return the exact signature allowlist matching every (routine ...) in xa-acr-links-routines.
func xaAcrLinksExpectedSigs() any {
	return []any{
		[]any{"rt_acr_otp_link_has_locked", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_otp_link_remove_locked", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_otp_link_remove_lid_locked", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_otp_link_mark_locked", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_otp_link_unmark_locked", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_otp_force_exit", []any{"i64"}, nil},
		[]any{"rt_acr_otp_deliver_exit_sym", []any{"i64", "i64", "i64"}, nil},
		[]any{"rt_acr_link", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_unlink", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_pid_alive", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_trap_exit", []any{"val"}, []any{"val"}},
		[]any{"rt_acr_exit_signal", []any{"val", "val"}, []any{"val"}},
		[]any{"rt_acr_propagate_links", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_conn_alloc", nil, []any{"i64"}},
		[]any{"rt_acr_conn_release", []any{"i64"}, nil},
		[]any{"rt_acr_conn_close", []any{"i64"}, nil},
		[]any{"rt_acr_rmon_alloc", nil, []any{"i64"}},
		[]any{"rt_acr_rmon_free", []any{"i64"}, nil},
		[]any{"rt_acr_rmon_add", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_rmon_take_node", []any{"i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_deliver_rmon_down", []any{"i64", "i64", "i64", "i64"}, nil},
		[]any{"rt_acr_rmon_handle_down", []any{"i64", "i64", "i64", "i64", "i64"}, nil},
		[]any{"rt_acr_rmon_flush_node_gen", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_rmon_purge_watcher", []any{"i64"}, nil},
		[]any{"rt_acr_rwatch_alloc", nil, []any{"i64"}},
		[]any{"rt_acr_rwatch_free", []any{"i64"}, nil},
		[]any{"rt_acr_rwatch_attach", []any{"i64", "i64", "i64", "i64", "i64", "i64"}, []any{"i64"}},
		[]any{"rt_acr_rwatch_remove", []any{"i64", "i64", "i64", "i64", "i64"}, nil},
		[]any{"rt_acr_rwatch_purge_conn", []any{"i64"}, nil},
		[]any{"rt_acr_rwatch_on_exit", []any{"i64", "i64"}, nil},
		[]any{"rt_acr_demonitor", []any{"val"}, []any{"val"}},
	}
}

