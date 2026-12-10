// [Alien pure view (go) | 61 fns, 0 structs | 0 effectful]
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

// Returns static data forms: fd/adler error messages, 4 KiB CRC32C table, 1 KiB wasm32 IEEE CRC-32 table,
// 8 KiB native slicing-by-8 IEEE CRC-32 table, and the lazy media HW capability flag word.
func xaAirRtW1fData() any {
	return []any{
		[]any{alSym("data"), "rt_d_w1f_bad_u8v", "string", "fd-*: expected u8-vec"},
		[]any{
			alSym("data"),
			"rt_d_w1f_bad_adler_state",
			"string",
			"adler32-*: non-canonical state (expected a, b in 0..65520)",
		},
		[]any{
			alSym("data"),
			"rt_d_w1f_bad_adler_len",
			"string",
			"adler32-combine: len2 must be non-negative",
		},
		[]any{alSym("data"), "rt_d_w1f_media_hw_flags", "raw", []any{0, 0, 0, 0, 0, 0, 0, 0}},
		[]any{alSym("data"), "rt_d_w1f_crc32c_tab", "raw", xaAirRtW1fCrcTableBytes()},
		[]any{alSym("data"), "rt_d_w1f_crc32_ieee_t0", "raw", xaAirRtW1fCrcIeeeT0Bytes()},
		[]any{alSym("data"), "rt_d_w1f_crc32_ieee_s8", "raw", xaAirRtW1fCrcIeeeS8Bytes()},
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

// Fold 8 reflected IEEE 802.3 CRC-32 (polynomial 0xEDB88320) shift steps into c, for build-time tables.
func xaAirRtW1fCrcIeeeSteps(c any, k any) any {
	if (k >= 8) {
		return c
	} else {
		return xaAirRtW1fCrcIeeeSteps(
			func() any { if ((c & 1) == 1) { return (alShr(c, 1) ^ 3988292384) }; return alShr(c, 1) }(),
			alWrap((k + 1)),
		)
	}
}

// Build the 256-entry base IEEE CRC-32 table T0 (byte -> CRC) as a list, accumulating in reverse.
func xaAirRtW1fCrcIeeeT0(i any, acc any) any {
	if (i >= 256) {
		return reverse(acc)
	} else {
		return xaAirRtW1fCrcIeeeT0(alWrap((i + 1)), alCons(xaAirRtW1fCrcIeeeSteps(i, 0), acc))
	}
}

// Return the compact 1 KiB IEEE CRC-32 table T0 (256 LE u32s) for wasm32 so web/WASI bundles stay lean.
func xaAirRtW1fCrcIeeeT0Bytes() any {
	return reverse(xaAirRtW1fCrcLeBytes(xaAirRtW1fCrcIeeeT0(0, nil), nil))
}

// Return the 8 KiB slicing-by-8 IEEE CRC-32 table (T0..T7, 256 LE u32 each) for the native portable fallback.
func xaAirRtW1fCrcIeeeS8Bytes() any {
	t0 := xaAirRtW1fCrcIeeeT0(0, nil)
	t0v := alApply(vec, t0)
	t1 := xaAirRtW1fCrcNext(t0, t0v, nil)
	t2 := xaAirRtW1fCrcNext(t1, t0v, nil)
	t3 := xaAirRtW1fCrcNext(t2, t0v, nil)
	t4 := xaAirRtW1fCrcNext(t3, t0v, nil)
	t5 := xaAirRtW1fCrcNext(t4, t0v, nil)
	t6 := xaAirRtW1fCrcNext(t5, t0v, nil)
	t7 := xaAirRtW1fCrcNext(t6, t0v, nil)
	__th_1 := nil
	__th_2 := xaAirRtW1fCrcLeBytes(t0, __th_1)
	__th_3 := xaAirRtW1fCrcLeBytes(t1, __th_2)
	__th_4 := xaAirRtW1fCrcLeBytes(t2, __th_3)
	__th_5 := xaAirRtW1fCrcLeBytes(t3, __th_4)
	__th_6 := xaAirRtW1fCrcLeBytes(t4, __th_5)
	__th_7 := xaAirRtW1fCrcLeBytes(t5, __th_6)
	__th_8 := xaAirRtW1fCrcLeBytes(t6, __th_7)
	__th_9 := xaAirRtW1fCrcLeBytes(t7, __th_8)
	return reverse(__th_9)
}

// Hardware leaf stubs for IEEE CRC-32 and Adler-32: replaced by hand-assembled PCLMULQDQ / AVX2 / SSSE3 leaves on
// x86-64 SysV (`x64-hw-leaf`) and PMULL / NEON leaves on AArch64 (`a64-media-hw`); portable stubs elsewhere.
func xaAirRtW1fMediaHwProbeRoutine() any {
	return []any{
		alSym("routine"),
		"rt_media_hw_probe",
		[]any{[]any{alSym("envp"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{
			alSym("attrs"),
			alSym("noguard"),
			alSym("noinline"),
			alSym("x64-hw-leaf"),
			alSym("a64-media-hw"),
		},
		[]any{alSym("ret"), 1},
	}
}

// Hardware IEEE CRC-32 leaf stub (len >= 64, len % 16 == 0): PCLMULQDQ on x86-64 SysV, PMULL on AArch64.
func xaAirRtW1fCrc32IeeeHwRoutine() any {
	return []any{
		alSym("routine"),
		"rt_crc32_ieee_hw",
		[]any{
			[]any{alSym("seed"), alSym("i64")},
			[]any{alSym("base"), alSym("i64")},
			[]any{alSym("len"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{
			alSym("attrs"),
			alSym("noguard"),
			alSym("noinline"),
			alSym("x64-hw-leaf"),
			alSym("a64-media-hw"),
		},
		[]any{alSym("ret"), 0},
	}
}

// Hardware Adler-32 leaf stub (len % 32 == 0 for AVX2 mode 2; len % 16 == 0 for SSSE3/NEON mode 1).
func xaAirRtW1fAdler32HwRoutine() any {
	return []any{
		alSym("routine"),
		"rt_adler32_hw",
		[]any{
			[]any{alSym("state"), alSym("i64")},
			[]any{alSym("base"), alSym("i64")},
			[]any{alSym("len"), alSym("i64")},
			[]any{alSym("mode"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{
			alSym("attrs"),
			alSym("noguard"),
			alSym("noinline"),
			alSym("x64-hw-leaf"),
			alSym("a64-media-hw"),
		},
		[]any{alSym("ret"), 0},
	}
}

// Lazy cached media checksum hardware feature flags: bit 0 = probed, bit 1 = PCLMULQDQ/PMULL IEEE CRC-32,
// bit 2 = AVX2/NEON Adler-32, bit 3 = SSSE3 Adler-32. Honors ALIEN_NO_HW_MEDIA=1.
func xaAirRtW1fMediaHwFlagsRoutine() any {
	return []any{
		alSym("routine"),
		"rt_w1f_media_hw_flags",
		nil,
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("impl"),
			[]any{alSym("wasm32"), []any{alSym("ret"), 1}},
			[]any{alSym("windows"), []any{alSym("ret"), 1}},
			[]any{
				alSym("apple"),
				[]any{alSym("ret"), []any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 7, 1}},
			},
			[]any{
				alSym("portable"),
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("p"),
							alSym("ptr"),
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1f_media_hw_flags"}},
							},
						},
						[]any{alSym("f"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("p"), 0}},
					},
					[]any{alSym("if"), []any{alSym("!="), alSym("f"), 0}, []any{alSym("ret"), alSym("f")}},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("v"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_media_hw_probe",
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_cli_envp"}},
										0,
									},
								},
							},
						},
						[]any{alSym("store"), alSym("i64"), alSym("p"), 0, alSym("v")},
						[]any{alSym("ret"), alSym("v")},
					},
				},
			},
		},
	}
}

// Portable IEEE 802.3 CRC-32 over raw bytes: compact 1 KiB T0 table on wasm32 (4-byte unrolled Sarwate loop),
// 8 KiB slicing-by-8 table on native targets, followed by a byte tail loop.
func xaAirRtW1fCrc32IeeeSwRoutine() any {
	return []any{
		alSym("routine"),
		"rt_crc32_ieee_sw",
		[]any{
			[]any{alSym("seed"), alSym("i64")},
			[]any{alSym("base"), alSym("i64")},
			[]any{alSym("len"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("impl"),
			[]any{
				alSym("wasm32"),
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
							[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1f_crc32_ieee_t0"}},
						},
						[]any{alSym("p"), alSym("i64"), alSym("base")},
						[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("base"), alSym("len")}},
						[]any{alSym("lim4"), alSym("i64"), []any{alSym("-"), alSym("end"), 3}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("p"), alSym("lim4")},
						[]any{
							alSym("set!"),
							alSym("crc"),
							[]any{
								alSym("xor"),
								alSym("crc"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("p")}, 0},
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
										[]any{alSym("shl"), []any{alSym("and"), alSym("crc"), 255}, 2},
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
										[]any{alSym("shl"), []any{alSym("and"), alSym("crc"), 255}, 2},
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
										[]any{alSym("shl"), []any{alSym("and"), alSym("crc"), 255}, 2},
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
										[]any{alSym("shl"), []any{alSym("and"), alSym("crc"), 255}, 2},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 4}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("p"), alSym("end")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("b"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p")}, 0},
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
							[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 1}},
						},
					},
					[]any{
						alSym("ret"),
						[]any{alSym("xor"), []any{alSym("and"), alSym("crc"), 4294967295}, 4294967295},
					},
				},
			},
			[]any{
				alSym("portable"),
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("crc"),
							alSym("i64"),
							[]any{alSym("xor"), []any{alSym("and"), alSym("seed"), 4294967295}, 4294967295},
						},
						[]any{
							alSym("tbase"),
							alSym("i64"),
							[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w1f_crc32_ieee_s8"}},
						},
						[]any{alSym("p"), alSym("i64"), alSym("base")},
						[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("base"), alSym("len")}},
						[]any{alSym("lim8"), alSym("i64"), []any{alSym("-"), alSym("end"), 7}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("p"), alSym("lim8")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("w"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 0},
								},
								[]any{
									alSym("lo"),
									alSym("i64"),
									[]any{alSym("xor"), alSym("crc"), []any{alSym("and"), alSym("w"), 4294967295}},
								},
								[]any{alSym("hi"), alSym("i64"), []any{alSym("shr"), alSym("w"), 32}},
								[]any{
									alSym("c7"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{
												alSym("i64->ptr"),
												[]any{alSym("+"), alSym("tbase"), []any{alSym("shl"), []any{alSym("and"), alSym("lo"), 255}, 2}},
											},
											7168,
										},
									},
								},
								[]any{
									alSym("c6"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{
												alSym("i64->ptr"),
												[]any{
													alSym("+"),
													alSym("tbase"),
													[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("lo"), 8}, 255}, 2},
												},
											},
											6144,
										},
									},
								},
								[]any{
									alSym("c5"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{
												alSym("i64->ptr"),
												[]any{
													alSym("+"),
													alSym("tbase"),
													[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("lo"), 16}, 255}, 2},
												},
											},
											5120,
										},
									},
								},
								[]any{
									alSym("c4"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{
												alSym("i64->ptr"),
												[]any{
													alSym("+"),
													alSym("tbase"),
													[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("lo"), 24}, 255}, 2},
												},
											},
											4096,
										},
									},
								},
								[]any{
									alSym("c3"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{
												alSym("i64->ptr"),
												[]any{alSym("+"), alSym("tbase"), []any{alSym("shl"), []any{alSym("and"), alSym("hi"), 255}, 2}},
											},
											3072,
										},
									},
								},
								[]any{
									alSym("c2"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{
												alSym("i64->ptr"),
												[]any{
													alSym("+"),
													alSym("tbase"),
													[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("hi"), 8}, 255}, 2},
												},
											},
											2048,
										},
									},
								},
								[]any{
									alSym("c1"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{
												alSym("i64->ptr"),
												[]any{
													alSym("+"),
													alSym("tbase"),
													[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("hi"), 16}, 255}, 2},
												},
											},
											1024,
										},
									},
								},
								[]any{
									alSym("c0"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i32"),
											[]any{
												alSym("i64->ptr"),
												[]any{
													alSym("+"),
													alSym("tbase"),
													[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("hi"), 24}, 255}, 2},
												},
											},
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
									[]any{
										alSym("xor"),
										[]any{alSym("xor"), alSym("c7"), alSym("c6")},
										[]any{alSym("xor"), alSym("c5"), alSym("c4")},
									},
									[]any{
										alSym("xor"),
										[]any{alSym("xor"), alSym("c3"), alSym("c2")},
										[]any{alSym("xor"), alSym("c1"), alSym("c0")},
									},
								},
							},
							[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 8}},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("p"), alSym("end")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("b"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p")}, 0},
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
											[]any{
												alSym("i64->ptr"),
												[]any{
													alSym("+"),
													alSym("tbase"),
													[]any{alSym("shl"), []any{alSym("and"), []any{alSym("xor"), alSym("crc"), alSym("b")}, 255}, 2},
												},
											},
											0,
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 1}},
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

// IEEE CRC-32 dispatcher over raw bytes: hardware PCLMULQDQ / PMULL leaf for >= 64 B spans (processing a
// multiple of 16 bytes) plus portable tail, or portable slicing-by-8 / wasm32 table directly.
func xaAirRtW1fCrc32IeeeRawRoutine() any {
	return []any{
		alSym("routine"),
		"rt_crc32_ieee_raw",
		[]any{
			[]any{alSym("seed"), alSym("i64")},
			[]any{alSym("base"), alSym("i64")},
			[]any{alSym("len"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("impl"),
			[]any{
				alSym("wasm32"),
				[]any{alSym("tailcall"), "rt_crc32_ieee_sw", alSym("seed"), alSym("base"), alSym("len")},
			},
			[]any{
				alSym("windows"),
				[]any{alSym("tailcall"), "rt_crc32_ieee_sw", alSym("seed"), alSym("base"), alSym("len")},
			},
			[]any{
				alSym("portable"),
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("len"), 64},
					[]any{alSym("tailcall"), "rt_crc32_ieee_sw", alSym("seed"), alSym("base"), alSym("len")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("f"), alSym("i64"), []any{alSym("call"), "rt_w1f_media_hw_flags"}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("f"), 2}, 0},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("n16"), alSym("i64"), []any{alSym("and"), alSym("len"), -16}},
								[]any{
									alSym("crc"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_crc32_ieee_hw",
										[]any{alSym("and"), alSym("seed"), 4294967295},
										alSym("base"),
										alSym("n16"),
									},
								},
								[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("len"), alSym("n16")}},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("rem"), 0}, []any{alSym("ret"), alSym("crc")}},
							[]any{
								alSym("tailcall"),
								"rt_crc32_ieee_sw",
								alSym("crc"),
								[]any{alSym("+"), alSym("base"), alSym("n16")},
								alSym("rem"),
							},
						},
					},
					[]any{alSym("tailcall"), "rt_crc32_ieee_sw", alSym("seed"), alSym("base"), alSym("len")},
				},
			},
		},
	}
}

// Pure IEEE 802.3 CRC-32 builtin for u8-vec: (crc32-ieee-u8-vec seed buf off len) -> i64.
func xaAirRtW1fCrc32IeeeU8VecRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_crc32_ieee_u8_vec",
		[]any{
			[]any{alSym("seed_v"), alSym("val")},
			[]any{alSym("buf_v"), alSym("val")},
			[]any{alSym("off_v"), alSym("val")},
			[]any{alSym("len_v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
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
						alSym("if"),
						[]any{alSym("=="), alSym("blen"), 0},
						[]any{
							alSym("ret"),
							[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("and"), alSym("seed"), 4294967295}, 3}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), alSym("blen"), 6}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("base"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), alSym("buf_v")}, 5},
									16,
									alSym("off"),
								},
							},
							[]any{
								alSym("crc"),
								alSym("i64"),
								[]any{alSym("call"), "rt_crc32_ieee_raw", alSym("seed"), alSym("base"), alSym("blen")},
							},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("crc"), 3}}},
					},
				},
			},
		},
	}
}

// Pure IEEE 802.3 CRC-32 builtin for str: (crc32-ieee-str seed s off len) -> i64.
func xaAirRtW1fCrc32IeeeStrRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_crc32_ieee_str",
		[]any{
			[]any{alSym("seed_v"), alSym("val")},
			[]any{alSym("s_v"), alSym("val")},
			[]any{alSym("off_v"), alSym("val")},
			[]any{alSym("len_v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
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
					alSym("if"),
					[]any{alSym("=="), alSym("blen"), 0},
					[]any{
						alSym("ret"),
						[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("and"), alSym("seed"), 4294967295}, 3}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), 1, []any{alSym("shr"), alSym("blen"), 6}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("base"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{alSym("-"), []any{alSym("val->i64"), alSym("s_v")}, 2},
								16,
								alSym("off"),
							},
						},
						[]any{
							alSym("crc"),
							alSym("i64"),
							[]any{alSym("call"), "rt_crc32_ieee_raw", alSym("seed"), alSym("base"), alSym("blen")},
						},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("crc"), 3}}},
				},
			},
		},
	}
}

// Portable RFC 1950 Adler-32 over raw bytes with NMAX=5552 deferred modulo and 16-byte unrolled inner loop.
func xaAirRtW1fAdler32SwRoutine() any {
	return []any{
		alSym("routine"),
		"rt_adler32_sw",
		[]any{
			[]any{alSym("state"), alSym("i64")},
			[]any{alSym("base"), alSym("i64")},
			[]any{alSym("len"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("a"), alSym("i64"), []any{alSym("and"), alSym("state"), 65535}},
				[]any{alSym("b"), alSym("i64"), []any{alSym("shr"), alSym("state"), 16}},
				[]any{alSym("p"), alSym("i64"), alSym("base")},
				[]any{alSym("rem"), alSym("i64"), alSym("len")},
			},
			[]any{
				alSym("while"),
				[]any{alSym(">"), alSym("rem"), 0},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("k"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym("<"), alSym("rem"), 5552}, alSym("rem"), 5552},
						},
					},
					[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), alSym("k")}},
					[]any{
						alSym("while"),
						[]any{alSym(">="), alSym("k"), 16},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("q"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}}},
							[]any{
								alSym("set!"),
								alSym("a"),
								[]any{
									alSym("+"),
									alSym("a"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("q"), 0}},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), alSym("a")}},
							[]any{
								alSym("set!"),
								alSym("a"),
								[]any{
									alSym("+"),
									alSym("a"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("q"), 1}},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), alSym("a")}},
							[]any{
								alSym("set!"),
								alSym("a"),
								[]any{
									alSym("+"),
									alSym("a"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("q"), 2}},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), alSym("a")}},
							[]any{
								alSym("set!"),
								alSym("a"),
								[]any{
									alSym("+"),
									alSym("a"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("q"), 3}},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), alSym("a")}},
							[]any{
								alSym("set!"),
								alSym("a"),
								[]any{
									alSym("+"),
									alSym("a"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("q"), 4}},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), alSym("a")}},
							[]any{
								alSym("set!"),
								alSym("a"),
								[]any{
									alSym("+"),
									alSym("a"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("q"), 5}},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), alSym("a")}},
							[]any{
								alSym("set!"),
								alSym("a"),
								[]any{
									alSym("+"),
									alSym("a"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("q"), 6}},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), alSym("a")}},
							[]any{
								alSym("set!"),
								alSym("a"),
								[]any{
									alSym("+"),
									alSym("a"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("q"), 7}},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), alSym("a")}},
							[]any{
								alSym("set!"),
								alSym("a"),
								[]any{
									alSym("+"),
									alSym("a"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("q"), 8}},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), alSym("a")}},
							[]any{
								alSym("set!"),
								alSym("a"),
								[]any{
									alSym("+"),
									alSym("a"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("q"), 9}},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), alSym("a")}},
							[]any{
								alSym("set!"),
								alSym("a"),
								[]any{
									alSym("+"),
									alSym("a"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("q"), 10}},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), alSym("a")}},
							[]any{
								alSym("set!"),
								alSym("a"),
								[]any{
									alSym("+"),
									alSym("a"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("q"), 11}},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), alSym("a")}},
							[]any{
								alSym("set!"),
								alSym("a"),
								[]any{
									alSym("+"),
									alSym("a"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("q"), 12}},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), alSym("a")}},
							[]any{
								alSym("set!"),
								alSym("a"),
								[]any{
									alSym("+"),
									alSym("a"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("q"), 13}},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), alSym("a")}},
							[]any{
								alSym("set!"),
								alSym("a"),
								[]any{
									alSym("+"),
									alSym("a"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("q"), 14}},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), alSym("a")}},
							[]any{
								alSym("set!"),
								alSym("a"),
								[]any{
									alSym("+"),
									alSym("a"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("q"), 15}},
								},
							},
							[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), alSym("a")}},
						},
						[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 16}},
						[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 16}},
					},
					[]any{
						alSym("while"),
						[]any{alSym(">"), alSym("k"), 0},
						[]any{
							alSym("set!"),
							alSym("a"),
							[]any{
								alSym("+"),
								alSym("a"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("p")}, 0},
								},
							},
						},
						[]any{alSym("set!"), alSym("b"), []any{alSym("+"), alSym("b"), alSym("a")}},
						[]any{alSym("set!"), alSym("p"), []any{alSym("+"), alSym("p"), 1}},
						[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
					},
					[]any{alSym("set!"), alSym("a"), []any{alSym("urem"), alSym("a"), 65521}},
					[]any{alSym("set!"), alSym("b"), []any{alSym("urem"), alSym("b"), 65521}},
				},
			},
			[]any{alSym("ret"), []any{alSym("or"), []any{alSym("shl"), alSym("b"), 16}, alSym("a")}},
		},
	}
}

// Adler-32 dispatcher over raw bytes: AVX2 32B/iter or SSSE3 16B/iter on x86-64 SysV, NEON 16B/iter on AArch64,
// and portable 16-unrolled NMAX=5552 loop for tails and other targets.
func xaAirRtW1fAdler32RawRoutine() any {
	return []any{
		alSym("routine"),
		"rt_adler32_raw",
		[]any{
			[]any{alSym("state"), alSym("i64")},
			[]any{alSym("base"), alSym("i64")},
			[]any{alSym("len"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("impl"),
			[]any{
				alSym("wasm32"),
				[]any{alSym("tailcall"), "rt_adler32_sw", alSym("state"), alSym("base"), alSym("len")},
			},
			[]any{
				alSym("windows"),
				[]any{alSym("tailcall"), "rt_adler32_sw", alSym("state"), alSym("base"), alSym("len")},
			},
			[]any{
				alSym("aarch64"),
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("len"), 16},
					[]any{alSym("tailcall"), "rt_adler32_sw", alSym("state"), alSym("base"), alSym("len")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("f"), alSym("i64"), []any{alSym("call"), "rt_w1f_media_hw_flags"}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("f"), 4}, 0},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("n16"), alSym("i64"), []any{alSym("and"), alSym("len"), -16}},
								[]any{
									alSym("st"),
									alSym("i64"),
									[]any{alSym("call"), "rt_adler32_hw", alSym("state"), alSym("base"), alSym("n16"), 1},
								},
								[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("len"), alSym("n16")}},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("rem"), 0}, []any{alSym("ret"), alSym("st")}},
							[]any{
								alSym("tailcall"),
								"rt_adler32_sw",
								alSym("st"),
								[]any{alSym("+"), alSym("base"), alSym("n16")},
								alSym("rem"),
							},
						},
					},
					[]any{alSym("tailcall"), "rt_adler32_sw", alSym("state"), alSym("base"), alSym("len")},
				},
			},
			[]any{
				alSym("portable"),
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("len"), 16},
					[]any{alSym("tailcall"), "rt_adler32_sw", alSym("state"), alSym("base"), alSym("len")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("f"), alSym("i64"), []any{alSym("call"), "rt_w1f_media_hw_flags"}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), []any{alSym("and"), alSym("f"), 4}, 0},
							[]any{alSym(">="), alSym("len"), 32},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("n32"), alSym("i64"), []any{alSym("and"), alSym("len"), -32}},
								[]any{
									alSym("st"),
									alSym("i64"),
									[]any{alSym("call"), "rt_adler32_hw", alSym("state"), alSym("base"), alSym("n32"), 2},
								},
								[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("len"), alSym("n32")}},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("rem"), 0}, []any{alSym("ret"), alSym("st")}},
							[]any{
								alSym("tailcall"),
								"rt_adler32_sw",
								alSym("st"),
								[]any{alSym("+"), alSym("base"), alSym("n32")},
								alSym("rem"),
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("f"), 8}, 0},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("n16"), alSym("i64"), []any{alSym("and"), alSym("len"), -16}},
								[]any{
									alSym("st"),
									alSym("i64"),
									[]any{alSym("call"), "rt_adler32_hw", alSym("state"), alSym("base"), alSym("n16"), 1},
								},
								[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("len"), alSym("n16")}},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("rem"), 0}, []any{alSym("ret"), alSym("st")}},
							[]any{
								alSym("tailcall"),
								"rt_adler32_sw",
								alSym("st"),
								[]any{alSym("+"), alSym("base"), alSym("n16")},
								alSym("rem"),
							},
						},
					},
					[]any{alSym("tailcall"), "rt_adler32_sw", alSym("state"), alSym("base"), alSym("len")},
				},
			},
		},
	}
}

// Pure RFC 1950 Adler-32 update builtin for str and u8-vec slices: (adler32-update adler s off len) -> i64.
// Validates canonical state (a, b in 0..65520, no stray high bits) and bounds even when len == 0.
func xaAirRtW1fAdler32UpdateRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_adler32_update",
		[]any{
			[]any{alSym("adler_v"), alSym("val")},
			[]any{alSym("s_v"), alSym("val")},
			[]any{alSym("off_v"), alSym("val")},
			[]any{alSym("len_v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("sw"), alSym("i64"), []any{alSym("val->i64"), alSym("s_v")}},
				[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("sw"), 7}},
				[]any{alSym("slen"), alSym("i64"), 0},
				[]any{alSym("poff"), alSym("i64"), 14},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("tg"), 2},
				[]any{
					alSym("set!"),
					alSym("slen"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("sw"), 2}},
						8,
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
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("sw"), 5}},
									0,
								},
								248,
							},
							248,
						},
					},
					[]any{
						alSym("progn"),
						[]any{
							alSym("set!"),
							alSym("slen"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("sw"), 5}},
								8,
							},
						},
						[]any{alSym("set!"), alSym("poff"), 11},
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret"), []any{nil}}},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("adler_v")}, 7}, 0},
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
						alSym("state"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("adler_v")}, 3},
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
						[]any{alSym("u>"), alSym("state"), 4294967295},
						[]any{alSym(">="), []any{alSym("and"), alSym("state"), 65535}, 65521},
						[]any{alSym(">="), []any{alSym("shr"), alSym("state"), 16}, 65521},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1f_bad_adler_state"}},
						[]any{alSym("ret"), []any{nil}},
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
				[]any{alSym("if"), []any{alSym("=="), alSym("blen"), 0}, []any{alSym("ret"), alSym("adler_v")}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), 1, []any{alSym("shr"), alSym("blen"), 6}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("base"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{alSym("+"), []any{alSym("val->i64"), alSym("s_v")}, alSym("poff")},
								alSym("off"),
							},
						},
						[]any{
							alSym("res"),
							alSym("i64"),
							[]any{alSym("call"), "rt_adler32_raw", alSym("state"), alSym("base"), alSym("blen")},
						},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("res"), 3}}},
				},
			},
		},
	}
}

// Pure RFC 1950 Adler-32 combine builtin: (adler32-combine adler1 adler2 len2) -> i64.
// Requires canonical adler1/adler2 (a, b in 0..65520) and non-negative fixnum len2 (no 0xffffffff sentinel).
func xaAirRtW1fAdler32CombineRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_adler32_combine",
		[]any{
			[]any{alSym("a1_v"), alSym("val")},
			[]any{alSym("a2_v"), alSym("val")},
			[]any{alSym("len2_v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("a1_v")}, 7}, 0},
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("a2_v")}, 7}, 0},
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("len2_v")}, 7}, 0},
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
					alSym("s1"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("a1_v")}, 3},
				},
				[]any{
					alSym("s2"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("a2_v")}, 3},
				},
				[]any{
					alSym("len2"),
					alSym("i64"),
					[]any{alSym("sar"), []any{alSym("val->i64"), alSym("len2_v")}, 3},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("u>"), alSym("s1"), 4294967295},
					[]any{alSym(">="), []any{alSym("and"), alSym("s1"), 65535}, 65521},
					[]any{alSym(">="), []any{alSym("shr"), alSym("s1"), 16}, 65521},
					[]any{alSym("u>"), alSym("s2"), 4294967295},
					[]any{alSym(">="), []any{alSym("and"), alSym("s2"), 65535}, 65521},
					[]any{alSym(">="), []any{alSym("shr"), alSym("s2"), 16}, 65521},
				},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1f_bad_adler_state"}},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), alSym("len2"), 0},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1f_bad_adler_len"}},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("rem"), alSym("i64"), []any{alSym("urem"), alSym("len2"), 65521}},
					[]any{alSym("a1"), alSym("i64"), []any{alSym("and"), alSym("s1"), 65535}},
					[]any{
						alSym("sum2"),
						alSym("i64"),
						[]any{alSym("urem"), []any{alSym("*"), alSym("rem"), alSym("a1")}, 65521},
					},
					[]any{
						alSym("sum1"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("+"), alSym("a1"), []any{alSym("and"), alSym("s2"), 65535}},
							65520,
						},
					},
				},
				[]any{
					alSym("set!"),
					alSym("sum2"),
					[]any{
						alSym("-"),
						[]any{
							alSym("+"),
							[]any{
								alSym("+"),
								[]any{alSym("+"), alSym("sum2"), []any{alSym("shr"), alSym("s1"), 16}},
								[]any{alSym("shr"), alSym("s2"), 16},
							},
							65521,
						},
						alSym("rem"),
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("sum1"), 131042},
					[]any{alSym("set!"), alSym("sum1"), []any{alSym("-"), alSym("sum1"), 131042}},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("sum1"), 65521},
					[]any{alSym("set!"), alSym("sum1"), []any{alSym("-"), alSym("sum1"), 65521}},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("sum2"), 131042},
					[]any{alSym("set!"), alSym("sum2"), []any{alSym("-"), alSym("sum2"), 131042}},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("sum2"), 65521},
					[]any{alSym("set!"), alSym("sum2"), []any{alSym("-"), alSym("sum2"), 65521}},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("fix-word"),
						[]any{
							alSym("shl"),
							[]any{alSym("or"), []any{alSym("shl"), alSym("sum2"), 16}, alSym("sum1")},
							3,
						},
					},
				},
			},
		},
	}
}

// Pure little-endian unsigned 16-bit load from a u8-vec: (u8-vec-u16-at v off) -> i64.
func xaAirRtW1fU8VecU16AtRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_u8_vec_u16_at",
		[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("off"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
				[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, -5},
						248,
					},
					248,
				},
				[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wo"), 7}, 0},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("o"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 3},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>"), alSym("o"), alSym("n")},
							[]any{alSym("u>"), 2, []any{alSym("-"), alSym("n"), alSym("o")}},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{
								alSym("shl"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i16"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("o")}},
										11,
									},
								},
								3,
							},
						},
					},
				},
			},
		},
	}
}

// Pure little-endian unsigned 32-bit load from a u8-vec: (u8-vec-u32-at v off) -> i64.
func xaAirRtW1fU8VecU32AtRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_u8_vec_u32_at",
		[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("off"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
				[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, -5},
						248,
					},
					248,
				},
				[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wo"), 7}, 0},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("o"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 3},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>"), alSym("o"), alSym("n")},
							[]any{alSym("u>"), 4, []any{alSym("-"), alSym("n"), alSym("o")}},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{
								alSym("shl"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("o")}},
										11,
									},
								},
								3,
							},
						},
					},
				},
			},
		},
	}
}

// Pure little-endian unsigned 56-bit load from a u8-vec: exact 4+2+1 composition so byte off+7 is never read.
func xaAirRtW1fU8VecU56AtRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_u8_vec_u56_at",
		[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("off"), alSym("val")}},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
				[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, -5},
						248,
					},
					248,
				},
				[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wo"), 7}, 0},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("o"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 3},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>"), alSym("o"), alSym("n")},
							[]any{alSym("u>"), 7, []any{alSym("-"), alSym("n"), alSym("o")}},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("p"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("w"), alSym("o")}},
							},
							[]any{
								alSym("lo"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), 11}},
							},
							[]any{
								alSym("mid"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("p"), 15}},
							},
							[]any{
								alSym("hi"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p"), 17}},
							},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("fix-word"),
								[]any{
									alSym("shl"),
									[]any{
										alSym("or"),
										[]any{alSym("or"), alSym("lo"), []any{alSym("shl"), alSym("mid"), 32}},
										[]any{alSym("shl"), alSym("hi"), 48},
									},
									3,
								},
							},
						},
					},
				},
			},
		},
	}
}

// Checked little-endian word store (width 2, 4, or 7) into a u8-vec; validates receiver, bounds, and fixnum val
// before any copy or write. Width 7 uses exact 4+2+1 stores so byte off+7 is never touched.
func xaAirRtW1fU8SetWordRoutine() any {
	return []any{
		alSym("routine"),
		"rt_w1f_u8_set_word",
		[]any{
			[]any{alSym("v"), alSym("val")},
			[]any{alSym("off"), alSym("val")},
			[]any{alSym("val_v"), alSym("val")},
			[]any{alSym("width"), alSym("i64")},
			[]any{alSym("affine"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
				[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, -5},
						248,
					},
					248,
				},
				[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("w")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wo"), 7}, 0},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("o"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("w")}, 3},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>"), alSym("o"), alSym("n")},
							[]any{alSym("u>"), alSym("width"), []any{alSym("-"), alSym("n"), alSym("o")}},
						},
						[]any{alSym("tailcall"), "rt_prim_oob_val"},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("val_v")}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 0},
							[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("raw"), alSym("i64"), []any{alSym("sar"), alSym("wv"), 3}},
								[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
								[]any{alSym("obj"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("affine"), 0},
									[]any{alSym("!="), alSym("sb"), 2},
									[]any{
										alSym("=="),
										[]any{
											alSym("call"),
											"rt_w1d_vec_writable",
											[]any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5},
										},
										1,
									},
								},
								[]any{alSym("set!"), alSym("obj"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("total"), alSym("i64"), []any{alSym("and"), []any{alSym("+"), alSym("n"), 23}, -8}}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sb"), 2},
										[]any{
											alSym("call-void"),
											"rt_w1d_sb_charge",
											[]any{alSym("+"), 1, []any{alSym("shr"), alSym("total"), 6}},
										},
									},
									[]any{alSym("set!"), alSym("obj"), []any{alSym("call"), "rt_alloc", alSym("total")}},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("src"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}}},
										[]any{
											alSym("memcpy"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), 8}},
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("src"), 8}},
											[]any{alSym("-"), alSym("total"), 8},
										},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("obj")},
											0,
											[]any{
												alSym("and"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("src")}, 0},
												-5,
											},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("dp"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("obj"), 16}, alSym("o")}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("width"), 2},
									[]any{
										alSym("store"),
										alSym("i16"),
										alSym("dp"),
										0,
										[]any{alSym("trunc"), alSym("i16"), alSym("raw")},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("width"), 4},
										[]any{
											alSym("store"),
											alSym("i32"),
											alSym("dp"),
											0,
											[]any{alSym("trunc"), alSym("i32"), alSym("raw")},
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i32"),
												alSym("dp"),
												0,
												[]any{alSym("trunc"), alSym("i32"), alSym("raw")},
											},
											[]any{
												alSym("store"),
												alSym("i16"),
												alSym("dp"),
												4,
												[]any{alSym("trunc"), alSym("i16"), []any{alSym("shr"), alSym("raw"), 32}},
											},
											[]any{
												alSym("store"),
												alSym("i8"),
												alSym("dp"),
												6,
												[]any{alSym("trunc"), alSym("i8"), []any{alSym("shr"), alSym("raw"), 48}},
											},
										},
									},
								},
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("obj"), 5}}},
						},
					},
				},
			},
		},
	}
}

// Shared copy-first entry for (u8-vec-set-u16 v off val).
func xaAirRtW1fU8VecSetU16Routine() any {
	return []any{
		alSym("routine"),
		"rt_b_u8_vec_set_u16",
		[]any{
			[]any{alSym("v"), alSym("val")},
			[]any{alSym("off"), alSym("val")},
			[]any{alSym("x"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{alSym("tailcall"), "rt_w1f_u8_set_word", alSym("v"), alSym("off"), alSym("x"), 2, 0},
	}
}

// Affine in-place FBIP entry for (u8-vec-set-u16 v off val).
func xaAirRtW1fFbipU8VecSetU16Routine() any {
	return []any{
		alSym("routine"),
		"rt_fbip_u8_vec_set_u16",
		[]any{
			[]any{alSym("v"), alSym("val")},
			[]any{alSym("off"), alSym("val")},
			[]any{alSym("x"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{alSym("tailcall"), "rt_w1f_u8_set_word", alSym("v"), alSym("off"), alSym("x"), 2, 1},
	}
}

// Shared copy-first entry for (u8-vec-set-u32 v off val).
func xaAirRtW1fU8VecSetU32Routine() any {
	return []any{
		alSym("routine"),
		"rt_b_u8_vec_set_u32",
		[]any{
			[]any{alSym("v"), alSym("val")},
			[]any{alSym("off"), alSym("val")},
			[]any{alSym("x"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{alSym("tailcall"), "rt_w1f_u8_set_word", alSym("v"), alSym("off"), alSym("x"), 4, 0},
	}
}

// Affine in-place FBIP entry for (u8-vec-set-u32 v off val).
func xaAirRtW1fFbipU8VecSetU32Routine() any {
	return []any{
		alSym("routine"),
		"rt_fbip_u8_vec_set_u32",
		[]any{
			[]any{alSym("v"), alSym("val")},
			[]any{alSym("off"), alSym("val")},
			[]any{alSym("x"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{alSym("tailcall"), "rt_w1f_u8_set_word", alSym("v"), alSym("off"), alSym("x"), 4, 1},
	}
}

// Shared copy-first entry for (u8-vec-set-u56 v off val).
func xaAirRtW1fU8VecSetU56Routine() any {
	return []any{
		alSym("routine"),
		"rt_b_u8_vec_set_u56",
		[]any{
			[]any{alSym("v"), alSym("val")},
			[]any{alSym("off"), alSym("val")},
			[]any{alSym("x"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{alSym("tailcall"), "rt_w1f_u8_set_word", alSym("v"), alSym("off"), alSym("x"), 7, 0},
	}
}

// Affine in-place FBIP entry for (u8-vec-set-u56 v off val).
func xaAirRtW1fFbipU8VecSetU56Routine() any {
	return []any{
		alSym("routine"),
		"rt_fbip_u8_vec_set_u56",
		[]any{
			[]any{alSym("v"), alSym("val")},
			[]any{alSym("off"), alSym("val")},
			[]any{alSym("x"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{alSym("tailcall"), "rt_w1f_u8_set_word", alSym("v"), alSym("off"), alSym("x"), 7, 1},
	}
}

// Fast 128-byte-unrolled AVX2 non-overlapping byte copy for `u8-vec-copy` when `cnt >= 128` on AVX2 x86-64 hosts.
func xaAirRtW1fU8CopyAvxRoutine() any {
	return []any{
		alSym("routine"),
		"rt_w1f_u8_copy_avx",
		[]any{
			[]any{alSym("d"), alSym("i64")},
			[]any{alSym("s"), alSym("i64")},
			[]any{alSym("n"), alSym("i64")},
		},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard"), alSym("noinline")},
		[]any{
			alSym("impl"),
			[]any{
				alSym("x86-64"),
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("d")}},
						[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("s")}},
						[]any{alSym("rem"), alSym("i64"), alSym("n")},
					},
					[]any{
						alSym("while"),
						[]any{alSym("u>="), alSym("rem"), 128},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("v0"),
									[]any{alSym("vec"), alSym("i32"), 8},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 8}, alSym("sp"), 0},
								},
								[]any{
									alSym("v1"),
									[]any{alSym("vec"), alSym("i32"), 8},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 8}, alSym("sp"), 32},
								},
								[]any{
									alSym("v2"),
									[]any{alSym("vec"), alSym("i32"), 8},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 8}, alSym("sp"), 64},
								},
								[]any{
									alSym("v3"),
									[]any{alSym("vec"), alSym("i32"), 8},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 8}, alSym("sp"), 96},
								},
							},
							[]any{alSym("vstore"), []any{alSym("vec"), alSym("i32"), 8}, alSym("dp"), 0, alSym("v0")},
							[]any{alSym("vstore"), []any{alSym("vec"), alSym("i32"), 8}, alSym("dp"), 32, alSym("v1")},
							[]any{alSym("vstore"), []any{alSym("vec"), alSym("i32"), 8}, alSym("dp"), 64, alSym("v2")},
							[]any{alSym("vstore"), []any{alSym("vec"), alSym("i32"), 8}, alSym("dp"), 96, alSym("v3")},
						},
						[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 128}},
						[]any{alSym("set!"), alSym("sp"), []any{alSym("ptr+"), alSym("sp"), 128}},
						[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), 128}},
					},
					[]any{alSym("vzeroupper")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("rem"), 0},
						[]any{alSym("memcpy"), alSym("dp"), alSym("sp"), alSym("rem")},
					},
				},
			},
			[]any{
				alSym("portable"),
				[]any{
					alSym("memcpy"),
					[]any{alSym("i64->ptr"), alSym("d")},
					[]any{alSym("i64->ptr"), alSym("s")},
					alSym("n"),
				},
			},
		},
	}
}

// Checked overlap-safe memmove copy between u8-vecs: (u8-vec-copy dst dst-off src src-off count) -> u8-vec.
// Empty span or self-identity offset returns dst; affine writable dst updates in place via rt_w1d_u8_move/memcpy.
func xaAirRtW1fU8CopyRoutine() any {
	return []any{
		alSym("routine"),
		"rt_w1f_u8_copy",
		[]any{
			[]any{alSym("dst"), alSym("val")},
			[]any{alSym("doff_v"), alSym("val")},
			[]any{alSym("src"), alSym("val")},
			[]any{alSym("soff_v"), alSym("val")},
			[]any{alSym("cnt_v"), alSym("val")},
			[]any{alSym("affine"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("dw"), alSym("i64"), []any{alSym("val->i64"), alSym("dst")}},
				[]any{alSym("sw"), alSym("i64"), []any{alSym("val->i64"), alSym("src")}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("dw"), 7}, 5},
				[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("dw")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dw")}, -5},
						248,
					},
					248,
				},
				[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("dw")},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 5},
				[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("sw")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sw")}, -5},
						248,
					},
					248,
				},
				[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("sw")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{
							alSym("or"),
							[]any{alSym("val->i64"), alSym("doff_v")},
							[]any{
								alSym("or"),
								[]any{alSym("val->i64"), alSym("soff_v")},
								[]any{alSym("val->i64"), alSym("cnt_v")},
							},
						},
						7,
					},
					0,
				},
				[]any{alSym("tailcall"), "rt_prim_oob_val"},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("doff"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("doff_v")}, 3},
					},
					[]any{
						alSym("soff"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("soff_v")}, 3},
					},
					[]any{
						alSym("cnt"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("cnt_v")}, 3},
					},
					[]any{
						alSym("dlen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dw")}, 3},
					},
					[]any{
						alSym("slen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sw")}, 3},
					},
					[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u>"), alSym("doff"), alSym("dlen")},
						[]any{alSym("u>"), alSym("soff"), alSym("slen")},
						[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("dlen"), alSym("doff")}},
						[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("slen"), alSym("soff")}},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("cnt"), 0}, []any{alSym("ret"), alSym("dst")}},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("dw"), alSym("sw")},
						[]any{alSym("=="), alSym("doff"), alSym("soff")},
					},
					[]any{alSym("ret"), alSym("dst")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("affine"), 0},
						[]any{alSym("!="), alSym("sb"), 2},
						[]any{
							alSym("=="),
							[]any{
								alSym("call"),
								"rt_w1d_vec_writable",
								[]any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5},
							},
							1,
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("dp"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("+"), []any{alSym("val->i64"), alSym("dst")}, 11}, alSym("doff")},
							},
							[]any{
								alSym("sp"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("+"), []any{alSym("val->i64"), alSym("src")}, 11}, alSym("soff")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("val->i64"), alSym("dst")},
								[]any{alSym("val->i64"), alSym("src")},
							},
							[]any{alSym("call-void"), "rt_w1d_u8_move", alSym("dp"), alSym("sp"), alSym("cnt")},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("u>="), alSym("cnt"), 128},
									[]any{
										alSym("!="),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
											0,
										},
										0,
									},
								},
								[]any{alSym("call-void"), "rt_w1f_u8_copy_avx", alSym("dp"), alSym("sp"), alSym("cnt")},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), alSym("dp")},
									[]any{alSym("i64->ptr"), alSym("sp")},
									alSym("cnt"),
								},
							},
						},
						[]any{alSym("ret"), alSym("dst")},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("total"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("+"), alSym("dlen"), 23}, -8},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sb"), 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{
								alSym("+"),
								1,
								[]any{alSym("+"), []any{alSym("shr"), alSym("total"), 6}, []any{alSym("shr"), alSym("cnt"), 6}},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("obj"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("total")}},
							[]any{alSym("dsrc"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5}},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), 8}},
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dsrc"), 8}},
							[]any{alSym("-"), alSym("total"), 8},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("obj")},
							0,
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dsrc")}, 0},
								-5,
							},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("obj"), 16}, alSym("doff")}},
							[]any{
								alSym("i64->ptr"),
								[]any{alSym("+"), []any{alSym("+"), []any{alSym("val->i64"), alSym("src")}, 11}, alSym("soff")},
							},
							alSym("cnt"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("obj"), 5}}},
					},
				},
			},
		},
	}
}

// Shared copy-first entry for (u8-vec-copy dst dst-off src src-off count).
func xaAirRtW1fU8VecCopyRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_u8_vec_copy",
		[]any{
			[]any{alSym("dst"), alSym("val")},
			[]any{alSym("doff"), alSym("val")},
			[]any{alSym("src"), alSym("val")},
			[]any{alSym("soff"), alSym("val")},
			[]any{alSym("cnt"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("tailcall"),
			"rt_w1f_u8_copy",
			alSym("dst"),
			alSym("doff"),
			alSym("src"),
			alSym("soff"),
			alSym("cnt"),
			0,
		},
	}
}

// Affine in-place FBIP entry for (u8-vec-copy dst dst-off src src-off count).
func xaAirRtW1fFbipU8VecCopyRoutine() any {
	return []any{
		alSym("routine"),
		"rt_fbip_u8_vec_copy",
		[]any{
			[]any{alSym("dst"), alSym("val")},
			[]any{alSym("doff"), alSym("val")},
			[]any{alSym("src"), alSym("val")},
			[]any{alSym("soff"), alSym("val")},
			[]any{alSym("cnt"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("tailcall"),
			"rt_w1f_u8_copy",
			alSym("dst"),
			alSym("doff"),
			alSym("src"),
			alSym("soff"),
			alSym("cnt"),
			1,
		},
	}
}

// Checked byte-span fill on a u8-vec: (u8-vec-fill dst off count byte) -> u8-vec.
// Validates receiver, bounds, and fixnum byte before empty-span return, copy, or memset.
func xaAirRtW1fU8FillRoutine() any {
	return []any{
		alSym("routine"),
		"rt_w1f_u8_fill",
		[]any{
			[]any{alSym("dst"), alSym("val")},
			[]any{alSym("off_v"), alSym("val")},
			[]any{alSym("cnt_v"), alSym("val")},
			[]any{alSym("byte_v"), alSym("val")},
			[]any{alSym("affine"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("dw"), alSym("i64"), []any{alSym("val->i64"), alSym("dst")}}},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("dw"), 7}, 5},
				[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("dw")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dw")}, -5},
						248,
					},
					248,
				},
				[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("dw")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{
							alSym("or"),
							[]any{alSym("val->i64"), alSym("off_v")},
							[]any{alSym("val->i64"), alSym("cnt_v")},
						},
						7,
					},
					0,
				},
				[]any{alSym("tailcall"), "rt_prim_oob_val"},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("off"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("off_v")}, 3},
					},
					[]any{
						alSym("cnt"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("cnt_v")}, 3},
					},
					[]any{
						alSym("dlen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dw")}, 3},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u>"), alSym("off"), alSym("dlen")},
						[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("dlen"), alSym("off")}},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("byte_v")}, 7}, 0},
					[]any{alSym("tailcall"), "rt_w1d_err_not_num_val"},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("cnt"), 0}, []any{alSym("ret"), alSym("dst")}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("bv"),
							alSym("i8"),
							[]any{
								alSym("trunc"),
								alSym("i8"),
								[]any{alSym("sar"), []any{alSym("val->i64"), alSym("byte_v")}, 3},
							},
						},
						[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
						[]any{alSym("obj"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("affine"), 0},
							[]any{alSym("!="), alSym("sb"), 2},
							[]any{
								alSym("=="),
								[]any{
									alSym("call"),
									"rt_w1d_vec_writable",
									[]any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5},
								},
								1,
							},
						},
						[]any{alSym("set!"), alSym("obj"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("total"),
									alSym("i64"),
									[]any{alSym("and"), []any{alSym("+"), alSym("dlen"), 23}, -8},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sb"), 2},
								[]any{
									alSym("call-void"),
									"rt_w1d_sb_charge",
									[]any{
										alSym("+"),
										1,
										[]any{alSym("+"), []any{alSym("shr"), alSym("total"), 6}, []any{alSym("shr"), alSym("cnt"), 6}},
									},
								},
							},
							[]any{alSym("set!"), alSym("obj"), []any{alSym("call"), "rt_alloc", alSym("total")}},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("dsrc"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5}}},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), 8}},
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dsrc"), 8}},
									[]any{alSym("-"), alSym("total"), 8},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("obj")},
									0,
									[]any{
										alSym("and"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("dsrc")}, 0},
										-5,
									},
								},
							},
						},
					},
					[]any{
						alSym("memset"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("obj"), 16}, alSym("off")}},
						alSym("bv"),
						alSym("cnt"),
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("obj"), 5}}},
				},
			},
		},
	}
}

// Shared copy-first entry for (u8-vec-fill dst off count byte).
func xaAirRtW1fU8VecFillRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_u8_vec_fill",
		[]any{
			[]any{alSym("dst"), alSym("val")},
			[]any{alSym("off"), alSym("val")},
			[]any{alSym("cnt"), alSym("val")},
			[]any{alSym("b"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("tailcall"),
			"rt_w1f_u8_fill",
			alSym("dst"),
			alSym("off"),
			alSym("cnt"),
			alSym("b"),
			0,
		},
	}
}

// Affine in-place FBIP entry for (u8-vec-fill dst off count byte).
func xaAirRtW1fFbipU8VecFillRoutine() any {
	return []any{
		alSym("routine"),
		"rt_fbip_u8_vec_fill",
		[]any{
			[]any{alSym("dst"), alSym("val")},
			[]any{alSym("off"), alSym("val")},
			[]any{alSym("cnt"), alSym("val")},
			[]any{alSym("b"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("tailcall"),
			"rt_w1f_u8_fill",
			alSym("dst"),
			alSym("off"),
			alSym("cnt"),
			alSym("b"),
			1,
		},
	}
}

// Checked byte-range equality between two u8-vecs: (u8-vec-eq-range a a-off b b-off count) -> bool.
// Validates both u8-vec receivers and unsigned bounds, charges Tier-1 sandbox fuel, and tailcalls the SIMD comparator.
func xaAirRtW1fU8VecEqRangeRoutine() any {
	return []any{
		alSym("routine"),
		"rt_b_u8_vec_eq_range",
		[]any{
			[]any{alSym("a"), alSym("val")},
			[]any{alSym("aoff_v"), alSym("val")},
			[]any{alSym("b"), alSym("val")},
			[]any{alSym("boff_v"), alSym("val")},
			[]any{alSym("cnt_v"), alSym("val")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("aw"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
				[]any{alSym("bw"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("aw"), 7}, 5},
				[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("aw")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("aw")}, -5},
						248,
					},
					248,
				},
				[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("aw")},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("bw"), 7}, 5},
				[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("bw")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bw")}, -5},
						248,
					},
					248,
				},
				[]any{alSym("tailcall"), "rt_w1d_err_not_u8v_val", alSym("bw")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("and"),
						[]any{
							alSym("or"),
							[]any{alSym("val->i64"), alSym("aoff_v")},
							[]any{
								alSym("or"),
								[]any{alSym("val->i64"), alSym("boff_v")},
								[]any{alSym("val->i64"), alSym("cnt_v")},
							},
						},
						7,
					},
					0,
				},
				[]any{alSym("tailcall"), "rt_prim_oob_val"},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("aoff"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("aoff_v")}, 3},
					},
					[]any{
						alSym("boff"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("boff_v")}, 3},
					},
					[]any{
						alSym("cnt"),
						alSym("i64"),
						[]any{alSym("sar"), []any{alSym("val->i64"), alSym("cnt_v")}, 3},
					},
					[]any{
						alSym("alen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("aw")}, 3},
					},
					[]any{
						alSym("blen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bw")}, 3},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u>"), alSym("aoff"), alSym("alen")},
						[]any{alSym("u>"), alSym("boff"), alSym("blen")},
						[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("alen"), alSym("aoff")}},
						[]any{alSym("u>"), alSym("cnt"), []any{alSym("-"), alSym("blen"), alSym("boff")}},
					},
					[]any{alSym("tailcall"), "rt_prim_oob_val"},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), 1, []any{alSym("shr"), alSym("cnt"), 6}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("cnt"), 0},
					[]any{alSym("ret"), []any{alSym("true")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), alSym("aw"), alSym("bw")},
						[]any{alSym("=="), alSym("aoff"), alSym("boff")},
					},
					[]any{alSym("ret"), []any{alSym("true")}},
				},
				[]any{
					alSym("tailcall"),
					"rt_w1d_eq_bytes_val",
					[]any{alSym("+"), []any{alSym("+"), alSym("aw"), 11}, alSym("aoff")},
					alSym("cnt"),
					[]any{alSym("+"), []any{alSym("+"), alSym("bw"), 11}, alSym("boff")},
					alSym("cnt"),
				},
			},
		},
	}
}

// Assembles all fd I/O, CRC32C, IEEE CRC-32, Adler-32, and u8-vec word/copy/fill routines into one flat list.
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
		xaAirRtW1fMediaHwProbeRoutine(),
		xaAirRtW1fCrc32IeeeHwRoutine(),
		xaAirRtW1fAdler32HwRoutine(),
		xaAirRtW1fMediaHwFlagsRoutine(),
		xaAirRtW1fCrc32IeeeSwRoutine(),
		xaAirRtW1fCrc32IeeeRawRoutine(),
		xaAirRtW1fCrc32IeeeU8VecRoutine(),
		xaAirRtW1fCrc32IeeeStrRoutine(),
		xaAirRtW1fAdler32SwRoutine(),
		xaAirRtW1fAdler32RawRoutine(),
		xaAirRtW1fAdler32UpdateRoutine(),
		xaAirRtW1fAdler32CombineRoutine(),
		xaAirRtW1fU8VecU16AtRoutine(),
		xaAirRtW1fU8VecU32AtRoutine(),
		xaAirRtW1fU8VecU56AtRoutine(),
		xaAirRtW1fU8SetWordRoutine(),
		xaAirRtW1fU8VecSetU16Routine(),
		xaAirRtW1fFbipU8VecSetU16Routine(),
		xaAirRtW1fU8VecSetU32Routine(),
		xaAirRtW1fFbipU8VecSetU32Routine(),
		xaAirRtW1fU8VecSetU56Routine(),
		xaAirRtW1fFbipU8VecSetU56Routine(),
		xaAirRtW1fU8CopyAvxRoutine(),
		xaAirRtW1fU8CopyRoutine(),
		xaAirRtW1fU8VecCopyRoutine(),
		xaAirRtW1fFbipU8VecCopyRoutine(),
		xaAirRtW1fU8FillRoutine(),
		xaAirRtW1fU8VecFillRoutine(),
		xaAirRtW1fFbipU8VecFillRoutine(),
		xaAirRtW1fU8VecEqRangeRoutine(),
	}
}

