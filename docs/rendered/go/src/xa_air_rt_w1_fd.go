// [Alien pure view (go) | 27 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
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
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alApply(fn any, args any) any { _ = args; return fn }

// Returns static data forms: the fd I/O error message and the 4 KiB CRC32C slicing table.
func xaAirRtW1fData() any {
	return []any{
		[]any{alSym("data"), "rt_d_w1f_bad_u8v", "string", "fd-*: expected u8-vec"},
		[]any{alSym("data"), "rt_d_w1f_crc32c_tab", "raw", xaAirRtW1fCrcTableBytes()},
	}
}

// Translate portable Alien open-flags bitmask to Linux kernel flags, always OR-ing O_CLOEXEC.
// Portable: 0=RDONLY 1=WRONLY 2=RDWR 4=CREAT 8=EXCL 16=TRUNC 32=APPEND 64=NOFOLLOW.
func xaAirRtW1fOpenFlagsRoutine() any {
	return []any{
		alSym("routine"),
		"rt_w1f_flags",
		[]any{[]any{alSym("af"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("mode"), alSym("i64"), []any{alSym("and"), alSym("af"), 3}},
				[]any{alSym("kf"), alSym("i64"), alSym("mode")},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("af"), 4}, 0},
				[]any{alSym("set!"), alSym("kf"), []any{alSym("or"), alSym("kf"), 64}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("af"), 8}, 0},
				[]any{alSym("set!"), alSym("kf"), []any{alSym("or"), alSym("kf"), 128}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("af"), 16}, 0},
				[]any{alSym("set!"), alSym("kf"), []any{alSym("or"), alSym("kf"), 512}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("af"), 32}, 0},
				[]any{alSym("set!"), alSym("kf"), []any{alSym("or"), alSym("kf"), 1024}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("af"), 64}, 0},
				[]any{
					alSym("set!"),
					alSym("kf"),
					[]any{
						alSym("or"),
						alSym("kf"),
						[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, 131072, 32768},
					},
				},
			},
			[]any{
				alSym("ret"),
				[]any{
					alSym("or"),
					alSym("kf"),
					[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, 524288, 524288},
				},
			},
		},
	}
}

// Returns the fd-open builtin routine: opens a file by path with portable flags, returns fd or -errno.
func xaAirRtW1fFdOpenRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_fd_open",
		[]any{
			[]any{alSym("path"), alSym("val")},
			[]any{alSym("flags"), alSym("val")},
			[]any{alSym("mode"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
		[]any{
			alSym("if"),
			[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("path")}, 7}, 2},
			[]any{
				alSym("progn"),
				[]any{alSym("call-void"), "rt_err_not_str"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("flags")}, 7}, 0},
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("mode")}, 7}, 0},
			},
			[]any{
				alSym("progn"),
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("af"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("flags")}, 3},
				},
				[]any{
					alSym("am"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("mode")}, 3},
				},
				[]any{alSym("kf"), alSym("i64"), []any{alSym("call"), "rt_w1f_flags", alSym("af")}},
				[]any{
					alSym("cpath"),
					alSym("i64"),
					[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
				},
				[]any{alSym("rc"), alSym("i64"), -4},
			},
			[]any{
				alSym("while"),
				[]any{alSym("=="), alSym("rc"), -4},
				[]any{
					alSym("set!"),
					alSym("rc"),
					[]any{alSym("sys"), alSym("openat"), -100, alSym("cpath"), alSym("kf"), alSym("am")},
				},
			},
			[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
		},
	}
}

// Returns fd-close routine: closes an open fd, returns 0 or -errno.
func xaAirRtW1fFdCloseRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_fd_close",
		[]any{[]any{alSym("fd_v"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
		[]any{
			alSym("if"),
			[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
			[]any{
				alSym("progn"),
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("fd"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("fd_v")}, 3},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("fd"), 2147483647},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("rc"), alSym("i64"), []any{alSym("sys"), alSym("close"), alSym("fd")}}},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
			},
		},
	}
}

// Returns fd-size routine: fstat on open fd to get st_size, returns size or -errno.
func xaAirRtW1fFdSizeRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_fd_size",
		[]any{[]any{alSym("fd_v"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("call-void"), "rt_w1s_chk_cap", 2},
		[]any{
			alSym("if"),
			[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
			[]any{
				alSym("progn"),
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("fd"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("fd_v")}, 3},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("fd"), 2147483647},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 48}},
					[]any{
						alSym("rc"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1s_stat_fd", alSym("fd"), alSym("st")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("rc"), 0},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("fsize"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 8}}},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("fsize"), 3}}},
				},
			},
		},
	}
}

// Returns fd-pread routine: positional read of up to len bytes, returns string.
func xaAirRtW1fFdPreadRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_fd_pread",
		[]any{
			[]any{alSym("fd_v"), alSym("val")},
			[]any{alSym("len_v"), alSym("val")},
			[]any{alSym("off_v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("call-void"), "rt_w1s_chk_cap", 2},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("len_v")}, 7}, 0},
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("off_v")}, 7}, 0},
			},
			[]any{
				alSym("progn"),
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("fd"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("fd_v")}, 3},
				},
				[]any{
					alSym("rlen"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("len_v")}, 3},
				},
				[]any{
					alSym("off"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("off_v")}, 3},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<"), alSym("off"), 0},
					[]any{alSym("u>"), alSym("fd"), 2147483647},
				},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_w1s_io_err"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), alSym("rlen"), 0},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_w1s_io_err"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("rlen"), 0},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("rlen"), 67108864},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_w1s_io_err"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("rlen")}},
					[]any{
						alSym("buf"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
					},
					[]any{alSym("done"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("done"), alSym("rlen")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("sys"),
									alSym("pread64"),
									alSym("fd"),
									[]any{alSym("+"), alSym("buf"), alSym("done")},
									[]any{alSym("-"), alSym("rlen"), alSym("done")},
									[]any{alSym("+"), alSym("off"), alSym("done")},
								},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w1s_io_err"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("break")}},
						[]any{alSym("set!"), alSym("done"), []any{alSym("+"), alSym("done"), alSym("rc")}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}}},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oo")}, 8, alSym("done")},
					[]any{
						alSym("store"),
						alSym("i8"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
						alSym("done"),
						[]any{alSym("trunc"), alSym("i8"), 0},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
	}
}

// Returns fd-pwrite routine: positional write of string data, returns bytes written or -errno.
func xaAirRtW1fFdPwriteRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_fd_pwrite",
		[]any{
			[]any{alSym("fd_v"), alSym("val")},
			[]any{alSym("data_v"), alSym("val")},
			[]any{alSym("off_v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
		[]any{
			alSym("if"),
			[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("data_v")}, 7}, 2},
			[]any{
				alSym("progn"),
				[]any{alSym("call-void"), "rt_err_not_str"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("off_v")}, 7}, 0},
			},
			[]any{
				alSym("progn"),
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("fd"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("fd_v")}, 3},
				},
				[]any{
					alSym("off"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("off_v")}, 3},
				},
				[]any{
					alSym("co"),
					alSym("i64"),
					[]any{alSym("-"), []any{alSym("val->i64"), alSym("data_v")}, 2},
				},
				[]any{
					alSym("slen"),
					alSym("i64"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("co")}, 8},
				},
				[]any{alSym("buf"), alSym("i64"), []any{alSym("+"), alSym("co"), 16}},
				[]any{alSym("done"), alSym("i64"), 0},
			},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("fd"), 2147483647},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("done"), alSym("slen")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("rc"),
							alSym("i64"),
							[]any{
								alSym("sys"),
								alSym("pwrite64"),
								alSym("fd"),
								[]any{alSym("+"), alSym("buf"), alSym("done")},
								[]any{alSym("-"), alSym("slen"), alSym("done")},
								[]any{alSym("+"), alSym("off"), alSym("done")},
							},
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("rc"), 0},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("break")}},
					[]any{alSym("set!"), alSym("done"), []any{alSym("+"), alSym("done"), alSym("rc")}},
				},
			},
			[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("done"), 3}}},
		},
	}
}

// Returns fd-write-append routine: appends data via write(2) on O_APPEND fd, returns bytes or -errno.
func xaAirRtW1fFdWriteAppendRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_fd_write_append",
		[]any{[]any{alSym("fd_v"), alSym("val")}, []any{alSym("data_v"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
		[]any{
			alSym("if"),
			[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("data_v")}, 7}, 2},
			[]any{
				alSym("progn"),
				[]any{alSym("call-void"), "rt_err_not_str"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
			[]any{
				alSym("progn"),
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("fd"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("fd_v")}, 3},
				},
				[]any{
					alSym("co"),
					alSym("i64"),
					[]any{alSym("-"), []any{alSym("val->i64"), alSym("data_v")}, 2},
				},
				[]any{
					alSym("slen"),
					alSym("i64"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("co")}, 8},
				},
				[]any{alSym("buf"), alSym("i64"), []any{alSym("+"), alSym("co"), 16}},
				[]any{alSym("done"), alSym("i64"), 0},
			},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("fd"), 2147483647},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("done"), alSym("slen")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("rc"),
							alSym("i64"),
							[]any{
								alSym("sys"),
								alSym("write"),
								alSym("fd"),
								[]any{alSym("+"), alSym("buf"), alSym("done")},
								[]any{alSym("-"), alSym("slen"), alSym("done")},
							},
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("rc"), 0},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("break")}},
					[]any{alSym("set!"), alSym("done"), []any{alSym("+"), alSym("done"), alSym("rc")}},
				},
			},
			[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("done"), 3}}},
		},
	}
}

// Returns fd-pread-u8 routine: positional read into a fresh u8-vec.
func xaAirRtW1fFdPreadU8Routine() any {
	return []any{
		alSym("routine"),
		"rt_b_fd_pread_u8",
		[]any{
			[]any{alSym("fd_v"), alSym("val")},
			[]any{alSym("len_v"), alSym("val")},
			[]any{alSym("off_v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("call-void"), "rt_w1s_chk_cap", 2},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("len_v")}, 7}, 0},
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("off_v")}, 7}, 0},
			},
			[]any{
				alSym("progn"),
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("fd"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("fd_v")}, 3},
				},
				[]any{
					alSym("rlen"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("len_v")}, 3},
				},
				[]any{
					alSym("off"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("off_v")}, 3},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<"), alSym("off"), 0},
					[]any{alSym("<"), alSym("rlen"), 0},
					[]any{alSym("u>"), alSym("fd"), 2147483647},
				},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_w1s_io_err"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("rlen"), 0},
				[]any{
					alSym("ret"),
					[]any{
						alSym("call"),
						"rt_b_u8_vec_make",
						[]any{alSym("fix-word"), 0},
						[]any{alSym("fix-word"), 0},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("rlen"), 67108864},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_w1s_io_err"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("u8v"),
						alSym("val"),
						[]any{
							alSym("call"),
							"rt_b_u8_vec_make",
							[]any{alSym("fix-word"), []any{alSym("shl"), alSym("rlen"), 3}},
							[]any{alSym("fix-word"), 0},
						},
					},
					[]any{
						alSym("base"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("u8v")}, 5}, 16},
					},
					[]any{alSym("done"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("done"), alSym("rlen")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("sys"),
									alSym("pread64"),
									alSym("fd"),
									[]any{alSym("+"), alSym("base"), alSym("done")},
									[]any{alSym("-"), alSym("rlen"), alSym("done")},
									[]any{alSym("+"), alSym("off"), alSym("done")},
								},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_w1s_io_err"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("break")}},
						[]any{alSym("set!"), alSym("done"), []any{alSym("+"), alSym("done"), alSym("rc")}},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("u8v")}, 5}},
					8,
					alSym("done"),
				},
				[]any{alSym("ret"), alSym("u8v")},
			},
		},
	}
}

// Returns fd-pwrite-u8 routine: writes len bytes from u8-vec at buf-off to file at file-off.
func xaAirRtW1fFdPwriteU8Routine() any {
	return []any{
		alSym("routine"),
		"rt_b_fd_pwrite_u8",
		[]any{
			[]any{alSym("fd_v"), alSym("val")},
			[]any{alSym("buf_v"), alSym("val")},
			[]any{alSym("boff_v"), alSym("val")},
			[]any{alSym("blen_v"), alSym("val")},
			[]any{alSym("foff_v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("bw"), alSym("i64"), []any{alSym("val->i64"), alSym("buf_v")}}},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("bw"), 7}, 5},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1f_bad_u8v"}},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("boff_v")}, 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("blen_v")}, 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("foff_v")}, 7}, 0},
				},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("vp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("bw"), 5}}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("vp"), 0}, 248},
						248,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1f_bad_u8v"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("vlen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("vp"), 8}},
						[]any{
							alSym("fd"),
							alSym("i64"),
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("fd_v")}, 3},
						},
						[]any{
							alSym("boff"),
							alSym("i64"),
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("boff_v")}, 3},
						},
						[]any{
							alSym("blen"),
							alSym("i64"),
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("blen_v")}, 3},
						},
						[]any{
							alSym("foff"),
							alSym("i64"),
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("foff_v")}, 3},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("boff"), 0},
							[]any{alSym("<"), alSym("blen"), 0},
							[]any{alSym("u>"), []any{alSym("+"), alSym("boff"), alSym("blen")}, alSym("vlen")},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>"), alSym("fd"), 2147483647},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("base"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("-"), alSym("bw"), 5}, 16, alSym("boff")},
							},
							[]any{alSym("done"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("done"), alSym("blen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("rc"),
										alSym("i64"),
										[]any{
											alSym("sys"),
											alSym("pwrite64"),
											alSym("fd"),
											[]any{alSym("+"), alSym("base"), alSym("done")},
											[]any{alSym("-"), alSym("blen"), alSym("done")},
											[]any{alSym("+"), alSym("foff"), alSym("done")},
										},
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("rc"), 0},
									[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("rc"), 0}, []any{alSym("break")}},
								[]any{alSym("set!"), alSym("done"), []any{alSym("+"), alSym("done"), alSym("rc")}},
							},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("done"), 3}}},
					},
				},
			},
		},
	}
}

// Returns fd-fdatasync routine: fdatasync syscall with EINTR retry, returns 0 or -errno.
func xaAirRtW1fFdFdatasyncRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_fd_fdatasync",
		[]any{[]any{alSym("fd_v"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
		[]any{
			alSym("if"),
			[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
			[]any{
				alSym("progn"),
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("fd"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("fd_v")}, 3},
				},
				[]any{alSym("rc"), alSym("i64"), -4},
			},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("fd"), 2147483647},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
			},
			[]any{
				alSym("while"),
				[]any{alSym("=="), alSym("rc"), -4},
				[]any{alSym("set!"), alSym("rc"), []any{alSym("sys"), alSym("fdatasync"), alSym("fd")}},
			},
			[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
		},
	}
}

// Returns fd-ftruncate routine: ftruncate syscall, returns 0 or -errno.
func xaAirRtW1fFdFtruncateRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_fd_ftruncate",
		[]any{[]any{alSym("fd_v"), alSym("val")}, []any{alSym("sz_v"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("sz_v")}, 7}, 0},
			},
			[]any{
				alSym("progn"),
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("fd"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("fd_v")}, 3},
				},
				[]any{
					alSym("sz"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("sz_v")}, 3},
				},
				[]any{alSym("rc"), alSym("i64"), -4},
			},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("fd"), 2147483647},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
			},
			[]any{
				alSym("while"),
				[]any{alSym("=="), alSym("rc"), -4},
				[]any{
					alSym("set!"),
					alSym("rc"),
					[]any{alSym("sys"), alSym("ftruncate"), alSym("fd"), alSym("sz")},
				},
			},
			[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
		},
	}
}

// Shared fd-fallocate body: Linux fallocate(fd, mode, off, len) with EINTR retry, returning 0 or -errno (-EBADF for
// an fd outside 0..2^31-1, -EINVAL for off < 0 or len <= 0, -ENOSYS on the Apple/Windows PAL).
func xaAirRtW1fFallocateRoutine() any {
	return []any{
		alSym("routine"),
		"rt_w1f_fallocate",
		[]any{
			[]any{alSym("fd_v"), alSym("val")},
			[]any{alSym("off_v"), alSym("val")},
			[]any{alSym("len_v"), alSym("val")},
			[]any{alSym("mode"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("off_v")}, 7}, 0},
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("len_v")}, 7}, 0},
			},
			[]any{
				alSym("progn"),
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("fd"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("fd_v")}, 3},
				},
				[]any{
					alSym("off"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("off_v")}, 3},
				},
				[]any{
					alSym("n"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("len_v")}, 3},
				},
				[]any{alSym("rc"), alSym("i64"), -4},
			},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("fd"), 2147483647},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("<"), alSym("off"), 0}, []any{alSym("<="), alSym("n"), 0}},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -22, 3}}},
			},
			[]any{
				alSym("while"),
				[]any{alSym("=="), alSym("rc"), -4},
				[]any{
					alSym("set!"),
					alSym("rc"),
					[]any{alSym("sys"), alSym("fallocate"), alSym("fd"), alSym("mode"), alSym("off"), alSym("n")},
				},
			},
			[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
		},
	}
}

// Returns fd-fallocate routine: mode 0 reserves the range and zero-extends the file size past it.
func xaAirRtW1fFdFallocateRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_fd_fallocate",
		[]any{
			[]any{alSym("fd_v"), alSym("val")},
			[]any{alSym("off_v"), alSym("val")},
			[]any{alSym("len_v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("tailcall"), "rt_w1f_fallocate", alSym("fd_v"), alSym("off_v"), alSym("len_v"), 0},
	}
}

// Returns fd-fallocate-keep-size routine: FALLOC_FL_KEEP_SIZE (1) reserves blocks without moving EOF.
func xaAirRtW1fFdFallocateKeepRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_fd_fallocate_keep_size",
		[]any{
			[]any{alSym("fd_v"), alSym("val")},
			[]any{alSym("off_v"), alSym("val")},
			[]any{alSym("len_v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("tailcall"), "rt_w1f_fallocate", alSym("fd_v"), alSym("off_v"), alSym("len_v"), 1},
	}
}

// Returns fd-fsync-dir routine: opens dir O_RDONLY|O_DIRECTORY|O_CLOEXEC, fsync, close.
func xaAirRtW1fFdFsyncDirRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_fd_fsync_dir",
		[]any{[]any{alSym("path"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
		[]any{
			alSym("if"),
			[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("path")}, 7}, 2},
			[]any{
				alSym("progn"),
				[]any{alSym("call-void"), "rt_err_not_str"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{alSym("call-void"), "rt_w1s_str_check_no_nul", alSym("path")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("cpath"),
					alSym("i64"),
					[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("path")}, 2}, 16},
				},
				[]any{
					alSym("oflags"),
					alSym("i64"),
					[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 0}, 589824, 540672},
				},
				[]any{alSym("fd"), alSym("i64"), -4},
			},
			[]any{
				alSym("while"),
				[]any{alSym("=="), alSym("fd"), -4},
				[]any{
					alSym("set!"),
					alSym("fd"),
					[]any{alSym("sys"), alSym("openat"), -100, alSym("cpath"), alSym("oflags"), 0},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), alSym("fd"), 0},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("fd"), 3}}},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("rc"), alSym("i64"), -4}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), alSym("rc"), -4},
					[]any{alSym("set!"), alSym("rc"), []any{alSym("sys"), alSym("fsync"), alSym("fd")}},
				},
				[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
			},
		},
	}
}

// Returns fd-flock routine: flock syscall with portable op mapping, EINTR retry, returns 0 or -errno.
// Portable ops: 1=LOCK_SH 2=LOCK_EX 4=LOCK_NB 8=LOCK_UN.
func xaAirRtW1fFdFlockRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_fd_flock",
		[]any{[]any{alSym("fd_v"), alSym("val")}, []any{alSym("op_v"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("call-void"), "rt_w1s_chk_cap", 4},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fd_v")}, 7}, 0},
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("op_v")}, 7}, 0},
			},
			[]any{
				alSym("progn"),
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("fd"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("fd_v")}, 3},
				},
				[]any{
					alSym("op"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("op_v")}, 3},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("fd"), 2147483647},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -9, 3}}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), alSym("op"), 0},
					[]any{alSym("!="), []any{alSym("and"), alSym("op"), -16}, 0},
				},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), -22, 3}}},
			},
			[]any{
				alSym("let*"),
				[]any{[]any{alSym("kop"), alSym("i64"), 0}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("op"), 1}, 0},
					[]any{alSym("set!"), alSym("kop"), []any{alSym("or"), alSym("kop"), 1}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("op"), 2}, 0},
					[]any{alSym("set!"), alSym("kop"), []any{alSym("or"), alSym("kop"), 2}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("op"), 4}, 0},
					[]any{alSym("set!"), alSym("kop"), []any{alSym("or"), alSym("kop"), 4}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("op"), 8}, 0},
					[]any{alSym("set!"), alSym("kop"), []any{alSym("or"), alSym("kop"), 8}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("rc"), alSym("i64"), -4}},
					[]any{
						alSym("while"),
						[]any{alSym("=="), alSym("rc"), -4},
						[]any{
							alSym("set!"),
							alSym("rc"),
							[]any{alSym("sys"), alSym("flock"), alSym("fd"), alSym("kop")},
						},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("rc"), 3}}},
				},
			},
		},
	}
}

// Fold 8 reflected CRC32C (polynomial 0x82F63B78) shift steps into c, for the build-time slicing table.
func xaAirRtW1fCrcSteps(c any, k any) any {
	if (k >= 8) {
		return c
	} else {
		return xaAirRtW1fCrcSteps(
			func() any { if ((c & 1) == 1) { return (alShr(c, 1) ^ 2197175160) }; return alShr(c, 1) }(),
			alWrap((k + 1)),
		)
	}
}

// Build the 256-entry base CRC32C table T0 (byte -> CRC) as a list, accumulating in reverse.
func xaAirRtW1fCrcT0(i any, acc any) any {
	if (i >= 256) {
		return reverse(acc)
	} else {
		return xaAirRtW1fCrcT0(alWrap((i + 1)), alCons(xaAirRtW1fCrcSteps(i, 0), acc))
	}
}

// Derive the next slicing table Tk[i] = (Tk-1[i] >> 8) ^ T0[Tk-1[i] & 255] from the previous table list.
func xaAirRtW1fCrcNext(prev any, t0v any, acc any) any {
	if (prev == nil) {
		return reverse(acc)
	} else {
		x := alHead(prev)
		return xaAirRtW1fCrcNext(alTail(prev), t0v, alCons((alShr(x, 8) ^ alAt(t0v, (x & 255))), acc))
	}
}

// Append the little-endian bytes of each u32 in ws onto acc (reversed), for the raw slicing-table data.
func xaAirRtW1fCrcLeBytes(ws any, acc any) any {
	if (ws == nil) {
		return acc
	} else {
		w := alHead(ws)
		return xaAirRtW1fCrcLeBytes(
			alTail(ws),
			alCons((alShr(w, 24) & 255), alCons((alShr(w, 16) & 255), alCons((alShr(w, 8) & 255), alCons((w & 255), acc)))),
		)
	}
}

// Return the 4 KiB slicing-by-4 CRC32C table (T0..T3, 256 LE u32 each) as a raw byte list for the portable loop.
func xaAirRtW1fCrcTableBytes() any {
	t0 := xaAirRtW1fCrcT0(0, nil)
	t0v := alApply(vec, t0)
	t1 := xaAirRtW1fCrcNext(t0, t0v, nil)
	t2 := xaAirRtW1fCrcNext(t1, t0v, nil)
	t3 := xaAirRtW1fCrcNext(t2, t0v, nil)
	return reverse(
		xaAirRtW1fCrcLeBytes(
			t3,
			xaAirRtW1fCrcLeBytes(t2, xaAirRtW1fCrcLeBytes(t1, xaAirRtW1fCrcLeBytes(t0, nil))),
		),
	)
}

// Portable CRC32C over raw bytes, chaining a finished CRC like dbt/crc32c-update: slicing-by-4 over the
// `rt_d_w1f_crc32c_tab` table, then a byte loop. The fallback on AArch64 and on x86-64 without SSE4.2.
func xaAirRtW1fCrc32cSwRoutine() any {
	return []any{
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
			alSym("let*"),
			[]any{
				[]any{
					alSym("crc"),
					alSym("i64"),
					[]any{alSym("xor"), []any{alSym("and"), alSym("seed"), 4294967295}, 4294967295},
				},
				[]any{
					alSym("tab"),
					alSym("i64"),
					[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1f_crc32c_tab"}},
				},
				[]any{alSym("pos"), alSym("i64"), 0},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 4}, alSym("len")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("x"),
							alSym("i64"),
							[]any{
								alSym("xor"),
								alSym("crc"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("base"), alSym("pos")}},
										0,
									},
								},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("crc"),
						[]any{
							alSym("xor"),
							[]any{
								alSym("xor"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 3072}},
										[]any{alSym("shl"), []any{alSym("and"), alSym("x"), 255}, 2},
									},
								},
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 2048}},
										[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("x"), 8}, 255}, 2},
									},
								},
							},
							[]any{
								alSym("xor"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tab"), 1024}},
										[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("x"), 16}, 255}, 2},
									},
								},
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), alSym("tab")},
										[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("x"), 24}, 255}, 2},
									},
								},
							},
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
								[]any{
									alSym("load"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("base"), alSym("pos")}},
									0,
								},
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
	}
}

// CRC32C dispatcher over raw bytes: the SSE4.2 `rt_crc32c_hw` leaf when `rt_has_sse42` is 1, else the portable
// `rt_crc32c_sw` loop (bit-identical, neither allocates). A flag still 0 (no static-ELF startup probe) is settled
// first by the leaf's probe mode; the AArch64 stub returns its first argument, 0, so it keeps the portable loop.
func xaAirRtW1fCrc32cRawRoutine() any {
	return []any{
		alSym("routine"),
		"rt_crc32c_raw",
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
			[]any{
				[]any{
					alSym("f"),
					alSym("i64"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_sse42"}},
						0,
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("f"), 0},
				[]any{alSym("set!"), alSym("f"), []any{alSym("call"), "rt_crc32c_hw", 0, 0, -1}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("f"), 1},
				[]any{
					alSym("tailcall"),
					"rt_crc32c_hw",
					[]any{alSym("and"), alSym("seed"), 4294967295},
					alSym("base"),
					alSym("len"),
				},
			},
			[]any{alSym("tailcall"), "rt_crc32c_sw", alSym("seed"), alSym("base"), alSym("len")},
		},
	}
}

// Pure CRC32C builtin for u8-vec: (crc32c-u8-vec seed buf off len) -> i64.
func xaAirRtW1fCrc32cU8VecRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_crc32c_u8_vec",
		[]any{
			[]any{alSym("seed_v"), alSym("val")},
			[]any{alSym("buf_v"), alSym("val")},
			[]any{alSym("off_v"), alSym("val")},
			[]any{alSym("len_v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("bw"), alSym("i64"), []any{alSym("val->i64"), alSym("buf_v")}}},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("bw"), 7}, 5},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1f_bad_u8v"}},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("seed_v")}, 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("off_v")}, 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("len_v")}, 7}, 0},
				},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("vp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("bw"), 5}}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("vp"), 0}, 248},
						248,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1f_bad_u8v"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("vlen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("vp"), 8}},
						[]any{
							alSym("seed"),
							alSym("i64"),
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("seed_v")}, 3},
						},
						[]any{
							alSym("off"),
							alSym("i64"),
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("off_v")}, 3},
						},
						[]any{
							alSym("blen"),
							alSym("i64"),
							[]any{alSym("sar"), []any{alSym("val->i64"), alSym("len_v")}, 3},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("off"), 0},
							[]any{alSym("<"), alSym("blen"), 0},
							[]any{alSym("u>"), []any{alSym("+"), alSym("off"), alSym("blen")}, alSym("vlen")},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("base"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("-"), alSym("bw"), 5}, 16, alSym("off")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("blen"), 0},
							[]any{
								alSym("ret"),
								[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("and"), alSym("seed"), 4294967295}, 3}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("crc"),
									alSym("i64"),
									[]any{alSym("call"), "rt_crc32c_raw", alSym("seed"), alSym("base"), alSym("blen")},
								},
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("crc"), 3}}},
						},
					},
				},
			},
		},
	}
}

// Pure CRC32C builtin for str: (crc32c-str seed s off len) -> i64.
func xaAirRtW1fCrc32cStrRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_crc32c_str",
		[]any{
			[]any{alSym("seed_v"), alSym("val")},
			[]any{alSym("s_v"), alSym("val")},
			[]any{alSym("off_v"), alSym("val")},
			[]any{alSym("len_v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("sw"), alSym("i64"), []any{alSym("val->i64"), alSym("s_v")}}},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 2},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_not_str"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("seed_v")}, 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("off_v")}, 7}, 0},
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("len_v")}, 7}, 0},
				},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_not_num"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("sw"), 2}}},
					[]any{alSym("slen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 8}},
					[]any{
						alSym("seed"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("seed_v")}, 3},
					},
					[]any{
						alSym("off"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("off_v")}, 3},
					},
					[]any{
						alSym("blen"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("len_v")}, 3},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("off"), 0},
						[]any{alSym("<"), alSym("blen"), 0},
						[]any{alSym("u>"), []any{alSym("+"), alSym("off"), alSym("blen")}, alSym("slen")},
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("base"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), alSym("sw"), 2}, 16, alSym("off")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("blen"), 0},
						[]any{
							alSym("ret"),
							[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("and"), alSym("seed"), 4294967295}, 3}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("crc"),
								alSym("i64"),
								[]any{alSym("call"), "rt_crc32c_raw", alSym("seed"), alSym("base"), alSym("blen")},
							},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("crc"), 3}}},
					},
				},
			},
		},
	}
}

// Assembles all fd I/O and CRC32C routines into one flat list for the runtime linker.
func xaAirRtW1fRoutines() any {
	return []any{
		xaAirRtW1fOpenFlagsRoutine(),
		xaAirRtW1fFdOpenRoutine(),
		xaAirRtW1fFdCloseRoutine(),
		xaAirRtW1fFdSizeRoutine(),
		xaAirRtW1fFdPreadRoutine(),
		xaAirRtW1fFdPwriteRoutine(),
		xaAirRtW1fFdWriteAppendRoutine(),
		xaAirRtW1fFdPreadU8Routine(),
		xaAirRtW1fFdPwriteU8Routine(),
		xaAirRtW1fFdFdatasyncRoutine(),
		xaAirRtW1fFdFtruncateRoutine(),
		xaAirRtW1fFdFsyncDirRoutine(),
		xaAirRtW1fFdFlockRoutine(),
		xaAirRtW1fFallocateRoutine(),
		xaAirRtW1fFdFallocateRoutine(),
		xaAirRtW1fFdFallocateKeepRoutine(),
		xaAirRtW1fCrc32cSwRoutine(),
		xaAirRtW1fCrc32cRawRoutine(),
		xaAirRtW1fCrc32cU8VecRoutine(),
		xaAirRtW1fCrc32cStrRoutine(),
	}
}

