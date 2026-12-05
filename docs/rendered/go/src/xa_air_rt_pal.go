// [Alien pure view (go) | 19 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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
	default:
		return alEq(a, b)
	}
}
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
	default:
		return 0
	}
}
func alSub(s any, i, j int64) any {
	switch x := s.(type) {
	case string:
		return x[i:j]
	case []any:
		return x[i:j]
	default:
		return nil
	}
}
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Return the canonical PAL open-flag bit for the named flag (for cross-target translation).
func xaPalOpenFlagBit(name any) any {
	if alEqual(name, "rdonly") {
		return 0
	} else if alEqual(name, "wronly") {
		return 1
	} else if alEqual(name, "rdwr") {
		return 2
	} else if alEqual(name, "creat") {
		return 4
	} else if alEqual(name, "trunc") {
		return 8
	} else if alEqual(name, "append") {
		return 16
	} else if alEqual(name, "nonblock") {
		return 32
	} else if alEqual(name, "cloexec") {
		return 64
	} else if alEqual(name, "nofollow") {
		return 128
	} else if alEqual(name, "directory") {
		return 256
	} else if alEqual(name, "excl") {
		return 512
	} else {
		return -1
	}
}

// Build a list of n zero bytes tail-recursively for static zero-initialized AIR data buffers.
func xaAirRtPalZeros(n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaAirRtPalZeros((n - 1), alCons(0, acc))
	}
}

// Tail-recursively flatten a list of routine lists into one list in declaration order.
func xaAirRtPalConcatRev(groups any, acc any) any {
	if (groups == nil) {
		return acc
	} else {
		return xaAirRtPalConcatRev(alTail(groups), xaRevPrepend(alHead(groups), acc))
	}
}

// Flatten PAL routine groups preserving declaration order.
func xaAirRtPalConcat(groups any) any {
	return reverse(xaAirRtPalConcatRev(groups, nil))
}

// Return static AIR data declarations for tracked perm slabs, --lib lifecycle and library-thread state, the Darwin
// futex table, and FFI errors. Static zero-libc ELF builds never reference (or emit) the non-string PAL globals.
func xaAirRtPalData() any {
	return []any{
		[]any{alSym("data"), "rt_perm_chunk_head", "raw", 0},
		[]any{alSym("data"), "rt_lib_lifecycle_lock", "raw", 0},
		[]any{alSym("data"), "rt_lib_init_state", "raw", 0},
		[]any{alSym("data"), "rt_lib_err_active", "raw", 0},
		[]any{alSym("data"), "rt_lib_init_owner", "raw", 0},
		[]any{alSym("data"), "rt_lib_tc_count", "raw", 0},
		[]any{alSym("data"), "rt_lib_tc_key", "raw", 0},
		[]any{alSym("data"), "rt_lib_thr_live", "raw", 0},
		[]any{alSym("data"), "rt_lib_stopping", "raw", 0},
		[]any{alSym("data"), "rt_pool_stop", "raw", 0},
		[]any{alSym("data"), "rt_lib_orphan_msgs", "raw", 0},
		[]any{alSym("data"), "rt_has_fsgsbase", "raw", 0},
		[]any{alSym("data"), "rt_lib_pool_thr", "bytes", xaAirRtPalZeros(128, nil)},
		[]any{alSym("data"), "rt_lib_init_errbuf", "bytes", xaAirRtPalZeros(256, nil)},
		[]any{alSym("data"), "rt_pal_futex_table", "bytes", xaAirRtPalZeros(8192, nil)},
		[]any{alSym("data"), "rt_d_sym_t", "string", "t"},
		[]any{alSym("data"), "rt_d_ffi_generic_err", "string", "Alien runtime error"},
		[]any{alSym("data"), "rt_d_ffi_null_ptr", "string", "FFI: null pointer\n"},
		[]any{alSym("data"), "rt_d_ffi_int_ovf", "string", "FFI: integer out of range\n"},
		[]any{alSym("data"), "rt_d_ffi_cstr_nul", "string", "FFI: string contains interior NUL byte\n"},
		[]any{alSym("data"), "rt_d_ffi_cstr_term", "string", "FFI: unterminated C string\n"},
		[]any{alSym("data"), "rt_d_ffi_oob", "string", "FFI: length or capacity out of bounds\n"},
		[]any{alSym("data"), "rt_d_ffi_not_u8v_or_str", "string", "FFI: expected u8-vec or str\n"},
		[]any{alSym("data"), "rt_d_ffi_ptr_ovf", "string", "FFI: pointer arithmetic overflow\n"},
		[]any{alSym("data"), "rt_d_lib_init_fail", "string", "alien_lib_init: initialization failed"},
		[]any{
			alSym("data"),
			"rt_d_lib_init_reent",
			"string",
			"alien_lib_init: re-entrant call during library initialization",
		},
		[]any{alSym("data"), "rt_d_lib_attach_fail", "string", "alien_lib: thread TC attach failed"},
		[]any{alSym("data"), "rt_d_lib_stopping_msg", "string", "alien_lib: library is shutting down"},
		[]any{alSym("data"), "rt_d_lib_shutdown_msg", "string", "alien_lib: library has been shut down"},
	}
}

// Collect every C symbol named by a call-ext form inside one PAL form tree (explicit worklist, zero recursion).
// Untyped forms carry the symbol at index 1, the `-ty` variants at index 2 after the return type.
func xaAirRtPalExtNamesLoop(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		f := alHead(stk)
		rest := alTail(stk)
		if (pairp(f) && symbolp(alHead(f))) {
			hd := alStr(alHead(f))
			extP := ((alLen(hd) >= 8) && alEqual(alSub(hd, 0, 8), "call-ext") && pairp(alTail(f)))
			nm := func() any {
				if (!alTruthy(extP)) {
					return nil
				} else if stringp(nth(1, f)) {
					return nth(1, f)
				} else if (pairp(alTail(alTail(f))) && stringp(nth(2, f))) {
					return nth(2, f)
				} else {
					return nil
				}
			}()
			acc2 := func() any { if (stringp(nm) && (xaAirRtPalStrInP(nm, acc) == nil)) { return alCons(nm, acc) }; return acc }()
			return xaAirRtPalExtNamesLoop(xaRevPrepend(alTail(f), rest), acc2)
		} else if pairp(f) {
			return xaAirRtPalExtNamesLoop(xaRevPrepend(f, rest), acc)
		} else {
			return xaAirRtPalExtNamesLoop(rest, acc)
		}
	}
}

// Test whether string s occurs in the string list xs.
func xaAirRtPalStrInP(s any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(s, alHead(xs)) {
		return true
	} else {
		return xaAirRtPalStrInP(s, alTail(xs))
	}
}

// Return the deduplicated libc/libSystem symbols the runtime itself imports (every PAL call-ext target): the
// complete set of legitimate non-user external references of a relocatable object, also reserved from export-c.
func xaAirRtPalImportNames() any {
	return xaAirRtPalExtNamesLoop(xaAirRtPalRoutines(), nil)
}

// Return PAL flag translation, 4-class error normalization, and memory management routines.
func xaAirRtPalCoreRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_pal_init_fsgsbase",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
				[]any{
					alSym("x86-64-linux"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("hw2"), alSym("i64"), []any{alSym("call-ext-raw"), "getauxval", 0, 26}}},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_fsgsbase"}},
							0,
							[]any{alSym("if"), []any{alSym("!="), []any{alSym("and"), alSym("hw2"), 2}, 0}, 1, 0},
						},
						[]any{alSym("ret")},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_map_open_flags",
			[]any{[]any{alSym("pal_flags"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("out"), alSym("i64"), []any{alSym("and"), alSym("pal_flags"), 3}}},
				[]any{
					alSym("impl"),
					[]any{
						alSym("apple"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 4}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 512}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 8}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 1024}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 16}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 8}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 32}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 4}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 64}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 16777216}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 128}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 256}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 256}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 1048576}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 512}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 2048}},
						},
					},
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 4}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 64}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 8}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 512}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 16}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 1024}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 32}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 2048}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 64}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 524288}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 128}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 32768}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 256}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 16384}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 512}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 128}},
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 4}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 64}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 8}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 512}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 16}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 1024}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 32}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 2048}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 64}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 524288}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 128}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 131072}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 256}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 65536}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("pal_flags"), 512}, 0},
							[]any{alSym("set!"), alSym("out"), []any{alSym("or"), alSym("out"), 128}},
						},
					},
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_map_os_errno",
			[]any{[]any{alSym("e"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{alSym("if"), []any{alSym("<="), alSym("e"), 0}, []any{alSym("ret"), 22}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 11}, []any{alSym("ret"), 35}},
					[]any{alSym("if"), []any{alSym("<"), alSym("e"), 35}, []any{alSym("ret"), alSym("e")}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 35}, []any{alSym("ret"), 11}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 36}, []any{alSym("ret"), 115}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 37}, []any{alSym("ret"), 114}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 38}, []any{alSym("ret"), 88}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 39}, []any{alSym("ret"), 89}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 40}, []any{alSym("ret"), 90}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 41}, []any{alSym("ret"), 91}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 42}, []any{alSym("ret"), 92}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 43}, []any{alSym("ret"), 93}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 44}, []any{alSym("ret"), 94}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 45}, []any{alSym("ret"), 95}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 47}, []any{alSym("ret"), 97}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 48}, []any{alSym("ret"), 98}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 49}, []any{alSym("ret"), 99}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 50}, []any{alSym("ret"), 100}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 51}, []any{alSym("ret"), 101}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 52}, []any{alSym("ret"), 102}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 53}, []any{alSym("ret"), 103}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 54}, []any{alSym("ret"), 104}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 55}, []any{alSym("ret"), 105}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 56}, []any{alSym("ret"), 106}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 57}, []any{alSym("ret"), 107}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 58}, []any{alSym("ret"), 108}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 59}, []any{alSym("ret"), 109}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 60}, []any{alSym("ret"), 110}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 61}, []any{alSym("ret"), 111}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 62}, []any{alSym("ret"), 40}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 63}, []any{alSym("ret"), 36}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 64}, []any{alSym("ret"), 112}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 65}, []any{alSym("ret"), 113}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 66}, []any{alSym("ret"), 39}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 69}, []any{alSym("ret"), 122}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 70}, []any{alSym("ret"), 116}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 77}, []any{alSym("ret"), 37}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 78}, []any{alSym("ret"), 38}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 84}, []any{alSym("ret"), 75}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 89}, []any{alSym("ret"), 125}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 90}, []any{alSym("ret"), 43}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 91}, []any{alSym("ret"), 42}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 92}, []any{alSym("ret"), 84}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 94}, []any{alSym("ret"), 74}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 96}, []any{alSym("ret"), 61}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 100}, []any{alSym("ret"), 71}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 101}, []any{alSym("ret"), 62}},
					[]any{alSym("if"), []any{alSym("=="), alSym("e"), 102}, []any{alSym("ret"), 95}},
					[]any{alSym("ret"), 5},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("if"), []any{alSym("<="), alSym("e"), 0}, 22, alSym("e")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_neg_errno",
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
						[]any{[]any{alSym("ep"), alSym("i64"), []any{alSym("call-ext-raw"), "__error", 0}}},
						[]any{alSym("if"), []any{alSym("=="), alSym("ep"), 0}, []any{alSym("ret"), -22}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("e"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("ep")}, 0},
									},
								},
							},
							[]any{
								alSym("ret"),
								[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("e")}},
							},
						},
					},
				},
				[]any{
					alSym("android"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ep"), alSym("i64"), []any{alSym("call-ext-raw"), "__errno", 0}}},
						[]any{alSym("if"), []any{alSym("=="), alSym("ep"), 0}, []any{alSym("ret"), -22}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("e"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("ep")}, 0},
									},
								},
							},
							[]any{
								alSym("ret"),
								[]any{alSym("-"), 0, []any{alSym("if"), []any{alSym("<="), alSym("e"), 0}, 22, alSym("e")}},
							},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), -22}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_neg_errno_raw",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ep"), alSym("i64"), []any{alSym("call-ext-raw"), "__error", 0}}},
						[]any{alSym("if"), []any{alSym("=="), alSym("ep"), 0}, []any{alSym("ret"), -22}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("e"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("ep")}, 0},
									},
								},
							},
							[]any{
								alSym("ret"),
								[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("e")}},
							},
						},
					},
				},
				[]any{
					alSym("android"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ep"), alSym("i64"), []any{alSym("call-ext-raw"), "__errno", 0}}},
						[]any{alSym("if"), []any{alSym("=="), alSym("ep"), 0}, []any{alSym("ret"), -22}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("e"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("ep")}, 0},
									},
								},
							},
							[]any{
								alSym("ret"),
								[]any{alSym("-"), 0, []any{alSym("if"), []any{alSym("<="), alSym("e"), 0}, 22, alSym("e")}},
							},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), -22}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_mmap_anon",
			[]any{[]any{alSym("sz"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("m"),
								alSym("i64"),
								[]any{alSym("call-ext-raw"), "mmap", 0, 0, alSym("sz"), 3, 4098, -1, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("m"), -1},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), alSym("m")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("m"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("mmap"), 0, alSym("sz"), 3, 34, -1, 0},
							},
						},
						[]any{alSym("ret"), alSym("m")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_mmap_anon_raw",
			[]any{[]any{alSym("sz"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("m"),
								alSym("i64"),
								[]any{alSym("call-ext-raw"), "mmap", 0, 0, alSym("sz"), 3, 4098, -1, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("m"), -1},
							[]any{alSym("tailcall"), "rt_pal_neg_errno_raw"},
						},
						[]any{alSym("ret"), alSym("m")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("m"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("mmap"), 0, alSym("sz"), 3, 34, -1, 0},
							},
						},
						[]any{alSym("ret"), alSym("m")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_munmap",
			[]any{[]any{alSym("addr"), alSym("i64")}, []any{alSym("sz"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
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
										[]any{alSym("call-ext-raw"), "munmap", 0, alSym("addr"), alSym("sz")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("munmap"), alSym("addr"), alSym("sz")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_munmap_raw",
			[]any{[]any{alSym("addr"), alSym("i64")}, []any{alSym("sz"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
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
										[]any{alSym("call-ext-raw"), "munmap", 0, alSym("addr"), alSym("sz")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno_raw"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("munmap"), alSym("addr"), alSym("sz")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_mprotect",
			[]any{
				[]any{alSym("addr"), alSym("i64")},
				[]any{alSym("sz"), alSym("i64")},
				[]any{alSym("prot"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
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
										[]any{alSym("call-ext-raw"), "mprotect", 0, alSym("addr"), alSym("sz"), alSym("prot")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{alSym("sys"), alSym("mprotect"), alSym("addr"), alSym("sz"), alSym("prot")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_madvise",
			[]any{
				[]any{alSym("addr"), alSym("i64")},
				[]any{alSym("sz"), alSym("i64")},
				[]any{alSym("advice"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("apple"), []any{alSym("ret"), 0}},
				[]any{alSym("windows"), []any{alSym("ret"), 0}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{alSym("sys"), alSym("madvise"), alSym("addr"), alSym("sz"), alSym("advice")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_mmap_file_ro",
			[]any{[]any{alSym("fd"), alSym("i64")}, []any{alSym("sz"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("m"),
								alSym("i64"),
								[]any{alSym("call-ext-raw"), "mmap", 0, 0, alSym("sz"), 1, 2, alSym("fd"), 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("m"), -1},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), alSym("m")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("mmap"), 0, alSym("sz"), 1, 2, alSym("fd"), 0}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_jit_wx",
			[]any{[]any{alSym("write_p"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("darwin"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("prot_on"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("!="), alSym("write_p"), 0}, 0, 1},
							},
						},
						[]any{alSym("call-ext-raw-void"), "pthread_jit_write_protect_np", 0, alSym("prot_on")},
					},
				},
				[]any{alSym("ios"), []any{alSym("ret")}},
				[]any{alSym("ios-sim"), []any{alSym("ret")}},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_jit_alloc",
			[]any{[]any{alSym("sz"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("darwin"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("m"),
								alSym("i64"),
								[]any{alSym("call-ext-raw"), "mmap", 0, 0, alSym("sz"), 7, 6146, -1, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("m"), -1},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), alSym("m")},
					},
				},
				[]any{alSym("ios"), []any{alSym("ret"), -38}},
				[]any{alSym("ios-sim"), []any{alSym("ret"), -38}},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("mmap"), 0, alSym("sz"), 7, 34, -1, 0}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_jit_write_protect",
			[]any{[]any{alSym("write_p"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("darwin"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("prot_on"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("!="), alSym("write_p"), 0}, 0, 1},
							},
						},
						[]any{alSym("call-ext-raw-void"), "pthread_jit_write_protect_np", 0, alSym("prot_on")},
					},
				},
				[]any{alSym("ios"), []any{alSym("ret")}},
				[]any{alSym("ios-sim"), []any{alSym("ret")}},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_jit_icache_invalidate",
			[]any{[]any{alSym("addr"), alSym("i64")}, []any{alSym("sz"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("darwin"),
					[]any{alSym("call-ext-raw-void"), "sys_icache_invalidate", 0, alSym("addr"), alSym("sz")},
				},
				[]any{alSym("ios"), []any{alSym("ret")}},
				[]any{alSym("ios-sim"), []any{alSym("ret")}},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
	}
}

// Return PAL file, filesystem, time, RNG, and process routines.
func xaAirRtPalFsRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_pal_open",
			[]any{
				[]any{alSym("path"), alSym("i64")},
				[]any{alSym("pal_flags"), alSym("i64")},
				[]any{alSym("mode"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("os_fl"),
						alSym("i64"),
						[]any{alSym("call"), "rt_pal_map_open_flags", alSym("pal_flags")},
					},
				},
				[]any{
					alSym("impl"),
					[]any{
						alSym("apple"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("fd"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{alSym("call-ext-raw"), "open", 2, alSym("path"), alSym("os_fl"), alSym("mode")},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("fd"), 0},
								[]any{alSym("tailcall"), "rt_pal_neg_errno"},
							},
							[]any{alSym("ret"), alSym("fd")},
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("ret"),
							[]any{alSym("sys"), alSym("openat"), -100, alSym("path"), alSym("os_fl"), alSym("mode")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_close",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("trunc"), alSym("i32"), []any{alSym("call-ext-raw"), "close", 0, alSym("fd")}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), []any{alSym("sys"), alSym("close"), alSym("fd")}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_read",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{alSym("call-ext-raw"), "read", 0, alSym("fd"), alSym("buf"), alSym("n")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), alSym("rc")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("read"), alSym("fd"), alSym("buf"), alSym("n")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_write",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{alSym("call-ext-raw"), "write", 0, alSym("fd"), alSym("buf"), alSym("n")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), alSym("rc")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("write"), alSym("fd"), alSym("buf"), alSym("n")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_stat",
			[]any{
				[]any{alSym("path"), alSym("i64")},
				[]any{alSym("nofollow"), alSym("i64")},
				[]any{alSym("out_i"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("sb_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 160}}},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("nofollow"), 0},
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{alSym("call-ext-raw"), "lstat", 0, alSym("path"), alSym("sb_i")},
										},
									},
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{alSym("call-ext-raw"), "stat", 0, alSym("path"), alSym("sb_i")},
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("sbp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sb_i")}},
								[]any{alSym("out"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("out_i")}},
								[]any{
									alSym("sdev"),
									alSym("i64"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("sbp"), 0}},
								},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("out"),
								0,
								[]any{alSym("zext"), alSym("i32"), []any{alSym("load"), alSym("i16"), alSym("sbp"), 4}},
							},
							[]any{alSym("store"), alSym("i32"), alSym("out"), 4, []any{alSym("trunc"), alSym("i32"), 0}},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								8,
								[]any{alSym("load"), alSym("i64"), alSym("sbp"), 96},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								16,
								[]any{alSym("load"), alSym("i64"), alSym("sbp"), 48},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								24,
								[]any{alSym("load"), alSym("i64"), alSym("sbp"), 56},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								32,
								[]any{alSym("load"), alSym("i64"), alSym("sbp"), 8},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								40,
								[]any{
									alSym("or"),
									[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("sdev"), 24}, 255}, 32},
									[]any{alSym("and"), alSym("sdev"), 16777215},
								},
							},
							[]any{alSym("ret"), 0},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("tmp"), alSym("ptr"), []any{alSym("alloca"), 48}},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w1s_stat_path", alSym("path"), alSym("nofollow"), alSym("tmp")},
							},
						},
						[]any{alSym("if"), []any{alSym("!="), alSym("rc"), 0}, []any{alSym("ret"), alSym("rc")}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("out"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("out_i")}}},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("out"),
								0,
								[]any{alSym("trunc"), alSym("i32"), []any{alSym("load"), alSym("i64"), alSym("tmp"), 0}},
							},
							[]any{alSym("store"), alSym("i32"), alSym("out"), 4, []any{alSym("trunc"), alSym("i32"), 0}},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								8,
								[]any{alSym("load"), alSym("i64"), alSym("tmp"), 8},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								16,
								[]any{alSym("load"), alSym("i64"), alSym("tmp"), 16},
							},
							[]any{alSym("store"), alSym("i64"), alSym("out"), 24, 0},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								32,
								[]any{alSym("load"), alSym("i64"), alSym("tmp"), 24},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								40,
								[]any{alSym("load"), alSym("i64"), alSym("tmp"), 32},
							},
							[]any{alSym("ret"), 0},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_fstat",
			[]any{[]any{alSym("fd"), alSym("i64")}, []any{alSym("out_i"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("sb_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 160}}},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{alSym("call-ext-raw"), "fstat", 0, alSym("fd"), alSym("sb_i")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("sbp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sb_i")}},
								[]any{alSym("out"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("out_i")}},
								[]any{
									alSym("sdev"),
									alSym("i64"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("sbp"), 0}},
								},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("out"),
								0,
								[]any{alSym("zext"), alSym("i32"), []any{alSym("load"), alSym("i16"), alSym("sbp"), 4}},
							},
							[]any{alSym("store"), alSym("i32"), alSym("out"), 4, []any{alSym("trunc"), alSym("i32"), 0}},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								8,
								[]any{alSym("load"), alSym("i64"), alSym("sbp"), 96},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								16,
								[]any{alSym("load"), alSym("i64"), alSym("sbp"), 48},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								24,
								[]any{alSym("load"), alSym("i64"), alSym("sbp"), 56},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								32,
								[]any{alSym("load"), alSym("i64"), alSym("sbp"), 8},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								40,
								[]any{
									alSym("or"),
									[]any{alSym("shl"), []any{alSym("and"), []any{alSym("shr"), alSym("sdev"), 24}, 255}, 32},
									[]any{alSym("and"), alSym("sdev"), 16777215},
								},
							},
							[]any{alSym("ret"), 0},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("tmp"), alSym("ptr"), []any{alSym("alloca"), 48}},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w1s_stat_fd", alSym("fd"), alSym("tmp")},
							},
						},
						[]any{alSym("if"), []any{alSym("!="), alSym("rc"), 0}, []any{alSym("ret"), alSym("rc")}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("out"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("out_i")}}},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("out"),
								0,
								[]any{alSym("trunc"), alSym("i32"), []any{alSym("load"), alSym("i64"), alSym("tmp"), 0}},
							},
							[]any{alSym("store"), alSym("i32"), alSym("out"), 4, []any{alSym("trunc"), alSym("i32"), 0}},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								8,
								[]any{alSym("load"), alSym("i64"), alSym("tmp"), 8},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								16,
								[]any{alSym("load"), alSym("i64"), alSym("tmp"), 16},
							},
							[]any{alSym("store"), alSym("i64"), alSym("out"), 24, 0},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								32,
								[]any{alSym("load"), alSym("i64"), alSym("tmp"), 24},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								40,
								[]any{alSym("load"), alSym("i64"), alSym("tmp"), 32},
							},
							[]any{alSym("ret"), 0},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_mkdir",
			[]any{[]any{alSym("path"), alSym("i64")}, []any{alSym("mode"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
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
										[]any{alSym("call-ext-raw"), "mkdir", 0, alSym("path"), alSym("mode")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("mkdirat"), -100, alSym("path"), alSym("mode")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_unlink",
			[]any{[]any{alSym("path"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("trunc"), alSym("i32"), []any{alSym("call-ext-raw"), "unlink", 0, alSym("path")}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("unlinkat"), -100, alSym("path"), 0}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_rename",
			[]any{[]any{alSym("src"), alSym("i64")}, []any{alSym("dst"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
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
										[]any{alSym("call-ext-raw"), "rename", 0, alSym("src"), alSym("dst")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{alSym("sys"), alSym("renameat"), -100, alSym("src"), -100, alSym("dst")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_readlink",
			[]any{
				[]any{alSym("path"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("buflen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{alSym("call-ext-raw"), "readlink", 0, alSym("path"), alSym("buf"), alSym("buflen")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), alSym("rc")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{alSym("sys"), alSym("readlinkat"), -100, alSym("path"), alSym("buf"), alSym("buflen")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_getcwd",
			[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("buflen"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("p"),
								alSym("i64"),
								[]any{alSym("call-ext-raw"), "getcwd", 0, alSym("buf"), alSym("buflen")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("p"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("n"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{
									alSym("and"),
									[]any{alSym("<"), alSym("n"), alSym("buflen")},
									[]any{
										alSym("!="),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i8"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("buf"), alSym("n")}},
												0,
											},
										},
										0,
									},
								},
								[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
							},
							[]any{alSym("ret"), []any{alSym("+"), alSym("n"), 1}},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("getcwd"), alSym("buf"), alSym("buflen")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_chmod",
			[]any{[]any{alSym("path"), alSym("i64")}, []any{alSym("mode"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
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
										[]any{alSym("call-ext-raw"), "chmod", 0, alSym("path"), alSym("mode")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{alSym("sys"), alSym("fchmodat"), -100, alSym("path"), alSym("mode"), 0},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_fcntl_nonblock",
			[]any{[]any{alSym("fd"), alSym("i64")}, []any{alSym("on"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("fl"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("trunc"), alSym("i32"), []any{alSym("call-ext-raw"), "fcntl", 2, alSym("fd"), 3}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("fl"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("nfl"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("on"), 0},
										[]any{alSym("or"), alSym("fl"), 4},
										[]any{alSym("and"), alSym("fl"), -5},
									},
								},
								[]any{
									alSym("rc"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{alSym("call-ext-raw"), "fcntl", 2, alSym("fd"), 4, alSym("nfl")},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("rc"), 0},
								[]any{alSym("tailcall"), "rt_pal_neg_errno"},
							},
							[]any{alSym("ret"), 0},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("fl"), alSym("i64"), []any{alSym("sys"), alSym("fcntl"), alSym("fd"), 3, 0}}},
						[]any{alSym("if"), []any{alSym("<"), alSym("fl"), 0}, []any{alSym("ret"), alSym("fl")}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("nfl"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("on"), 0},
										[]any{alSym("or"), alSym("fl"), 2048},
										[]any{alSym("and"), alSym("fl"), -2049},
									},
								},
							},
							[]any{alSym("ret"), []any{alSym("sys"), alSym("fcntl"), alSym("fd"), 4, alSym("nfl")}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_fcntl_cloexec",
			[]any{[]any{alSym("fd"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("trunc"), alSym("i32"), []any{alSym("call-ext-raw"), "fcntl", 2, alSym("fd"), 2, 1}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("fcntl"), alSym("fd"), 2, 1}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_clock_ns",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ts_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{alSym("call-ext-raw"), "clock_gettime", 0, 6, alSym("ts_i")},
									},
								},
							},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("rc"), 0}, []any{alSym("ret"), 0}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("ts"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ts_i")}}},
							[]any{
								alSym("ret"),
								[]any{
									alSym("+"),
									[]any{alSym("*"), []any{alSym("load"), alSym("i64"), alSym("ts"), 0}, 1000000000},
									[]any{alSym("load"), alSym("i64"), alSym("ts"), 8},
								},
							},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}},
							[]any{
								alSym("_rc"),
								alSym("i64"),
								[]any{alSym("sys"), alSym("clock_gettime"), 1, []any{alSym("ptr->i64"), alSym("ts")}},
							},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("+"),
								[]any{alSym("*"), []any{alSym("load"), alSym("i64"), alSym("ts"), 0}, 1000000000},
								[]any{alSym("load"), alSym("i64"), alSym("ts"), 8},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_nanosleep",
			[]any{[]any{alSym("ns"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("ret"), 0}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("ts_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
					[]any{alSym("ts"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ts_i")}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("ts"),
					0,
					[]any{alSym("sdiv"), alSym("ns"), 1000000000},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("ts"),
					8,
					[]any{alSym("srem"), alSym("ns"), 1000000000},
				},
				[]any{
					alSym("impl"),
					[]any{
						alSym("apple"),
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
											[]any{alSym("call-ext-raw"), "nanosleep", 0, alSym("ts_i"), 0},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("rc"), 0},
								[]any{alSym("tailcall"), "rt_pal_neg_errno"},
							},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("portable"),
						[]any{alSym("ret"), []any{alSym("sys"), alSym("nanosleep"), alSym("ts_i"), 0}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_getrandom",
			[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{alSym("call-ext-raw-void"), "arc4random_buf", 0, alSym("buf"), alSym("n")},
					[]any{alSym("ret"), alSym("n")},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("getrandom"), alSym("buf"), alSym("n"), 0}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_exit",
			[]any{[]any{alSym("code"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("apple"), []any{alSym("call-ext-raw-void"), "_exit", 0, alSym("code")}},
				[]any{alSym("portable"), []any{alSym("sys-void"), alSym("exit_group"), alSym("code")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_pipe",
			[]any{[]any{alSym("fds_ptr"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("trunc"), alSym("i32"), []any{alSym("call-ext-raw"), "pipe", 0, alSym("fds_ptr")}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("rfd"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("fds_ptr")}, 0},
									},
								},
								[]any{
									alSym("wfd"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("fds_ptr")}, 4},
									},
								},
							},
							[]any{alSym("call-void"), "rt_pal_fcntl_cloexec", alSym("rfd")},
							[]any{alSym("call-void"), "rt_pal_fcntl_cloexec", alSym("wfd")},
							[]any{alSym("ret"), 0},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("pipe2"), alSym("fds_ptr"), 524288}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_self_exe",
			[]any{[]any{alSym("buf"), alSym("i64")}, []any{alSym("buflen"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("darwin"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sz_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}}},
						[]any{
							alSym("store"),
							alSym("i32"),
							[]any{alSym("i64->ptr"), alSym("sz_i")},
							0,
							[]any{alSym("trunc"), alSym("i32"), alSym("buflen")},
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
											[]any{alSym("call-ext-raw"), "_NSGetExecutablePath", 0, alSym("buf"), alSym("sz_i")},
										},
									},
								},
							},
							[]any{alSym("if"), []any{alSym("!="), alSym("rc"), 0}, []any{alSym("ret"), -34}},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("n"), alSym("i64"), 0}},
								[]any{
									alSym("while"),
									[]any{
										alSym("and"),
										[]any{alSym("<"), alSym("n"), alSym("buflen")},
										[]any{
											alSym("!="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i8"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("buf"), alSym("n")}},
													0,
												},
											},
											0,
										},
									},
									[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
								},
								[]any{alSym("ret"), alSym("n")},
							},
						},
					},
				},
				[]any{alSym("ios"), []any{alSym("ret"), -38}},
				[]any{alSym("ios-sim"), []any{alSym("ret"), -38}},
				[]any{alSym("portable"), []any{alSym("ret"), -38}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_dir_list",
			[]any{[]any{alSym("path_cstr"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("dirp"),
								alSym("i64"),
								[]any{alSym("call-ext-raw"), "opendir", 0, alSym("path_cstr")},
							},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("dirp"), 0}, []any{alSym("ret"), []any{nil}}},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("buf"), alSym("i64"), []any{alSym("sys"), alSym("mmap"), 0, 65536, 3, 34, -1, 0}},
								[]any{alSym("cap"), alSym("i64"), 65536},
								[]any{alSym("used"), alSym("i64"), 0},
								[]any{alSym("oom"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<="), alSym("buf"), 0}, []any{alSym("u>"), alSym("buf"), -4096}},
								[]any{
									alSym("progn"),
									[]any{alSym("call-ext-raw-void"), "closedir", 0, alSym("dirp")},
									[]any{alSym("call-void"), "rt_gc_oom"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("=="), 1, 1},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("ent"), alSym("i64"), []any{alSym("call-ext-raw"), "readdir", 0, alSym("dirp")}}},
									[]any{alSym("if"), []any{alSym("=="), alSym("ent"), 0}, []any{alSym("break")}},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("namlen"),
												alSym("i64"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("ent")}, 18},
												},
											},
											[]any{alSym("name_p"), alSym("i64"), []any{alSym("+"), alSym("ent"), 21}},
											[]any{alSym("skip"), alSym("i64"), 0},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("namlen"), 1},
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("name_p")}, 0},
													},
													46,
												},
												[]any{alSym("set!"), alSym("skip"), 1},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("namlen"), 2},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{
														alSym("=="),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("name_p")}, 0},
														},
														46,
													},
													[]any{
														alSym("=="),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("name_p")}, 1},
														},
														46,
													},
												},
												[]any{alSym("set!"), alSym("skip"), 1},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("skip"), 0},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{
														alSym("u>"),
														[]any{alSym("+"), []any{alSym("+"), alSym("used"), alSym("namlen")}, 2},
														alSym("cap"),
													},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("nb"),
																alSym("i64"),
																[]any{alSym("sys"), alSym("mmap"), 0, []any{alSym("shl"), alSym("cap"), 1}, 3, 34, -1, 0},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("or"), []any{alSym("<="), alSym("nb"), 0}, []any{alSym("u>"), alSym("nb"), -4096}},
															[]any{alSym("progn"), []any{alSym("set!"), alSym("oom"), 1}, []any{alSym("break")}},
														},
														[]any{
															alSym("memcpy"),
															[]any{alSym("i64->ptr"), alSym("nb")},
															[]any{alSym("i64->ptr"), alSym("buf")},
															alSym("used"),
														},
														[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("cap")},
														[]any{alSym("set!"), alSym("buf"), alSym("nb")},
														[]any{alSym("set!"), alSym("cap"), []any{alSym("shl"), alSym("cap"), 1}},
													},
												},
												[]any{
													alSym("store"),
													alSym("i16"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("buf"), alSym("used")}},
													0,
													[]any{alSym("trunc"), alSym("i16"), alSym("namlen")},
												},
												[]any{
													alSym("if"),
													[]any{alSym(">"), alSym("namlen"), 0},
													[]any{
														alSym("memcpy"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("buf"), alSym("used")}, 2}},
														[]any{alSym("i64->ptr"), alSym("name_p")},
														alSym("namlen"),
													},
												},
												[]any{
													alSym("set!"),
													alSym("used"),
													[]any{alSym("+"), []any{alSym("+"), alSym("used"), alSym("namlen")}, 2},
												},
											},
										},
									},
								},
							},
							[]any{alSym("call-ext-raw-void"), "closedir", 0, alSym("dirp")},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("oom"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("cap")},
									[]any{alSym("call-void"), "rt_gc_oom"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
									[]any{alSym("acc"), alSym("val"), []any{nil}},
									[]any{alSym("off"), alSym("i64"), 0},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 88}},
									0,
									alSym("buf"),
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 312}},
									0,
									alSym("cap"),
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("off"), alSym("used")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("nl"),
												alSym("i64"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{
														alSym("load"),
														alSym("i16"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("buf"), alSym("off")}},
														0,
													},
												},
											},
											[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("nl")}},
											[]any{
												alSym("dst"),
												alSym("i64"),
												[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}, 16},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("nl"), 0},
											[]any{
												alSym("memcpy"),
												[]any{alSym("i64->ptr"), alSym("dst")},
												[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("buf"), alSym("off")}, 2}},
												alSym("nl"),
											},
										},
										[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_b_cons", alSym("s"), alSym("acc")}},
										[]any{
											alSym("set!"),
											alSym("off"),
											[]any{alSym("+"), []any{alSym("+"), alSym("off"), alSym("nl")}, 2},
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
								[]any{alSym("sys-void"), alSym("munmap"), alSym("buf"), alSym("cap")},
								[]any{alSym("ret"), alSym("acc")},
							},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), []any{nil}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_posix_spawn",
			[]any{
				[]any{alSym("pid_out"), alSym("i64")},
				[]any{alSym("path"), alSym("i64")},
				[]any{alSym("file_actions"), alSym("i64")},
				[]any{alSym("attrp"), alSym("i64")},
				[]any{alSym("argv"), alSym("i64")},
				[]any{alSym("envp"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("darwin"),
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
										[]any{
											alSym("call-ext-raw"),
											"posix_spawn",
											0,
											alSym("pid_out"),
											alSym("path"),
											alSym("file_actions"),
											alSym("attrp"),
											alSym("argv"),
											alSym("envp"),
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("rc"), 0},
							[]any{
								alSym("ret"),
								[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("rc")}},
							},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{alSym("ios"), []any{alSym("ret"), -38}},
				[]any{alSym("ios-sim"), []any{alSym("ret"), -38}},
				[]any{alSym("portable"), []any{alSym("ret"), -38}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_spawn_exec",
			[]any{
				[]any{alSym("path"), alSym("i64")},
				[]any{alSym("argv"), alSym("i64")},
				[]any{alSym("envp"), alSym("i64")},
				[]any{alSym("in_fd"), alSym("i64")},
				[]any{alSym("out_fd"), alSym("i64")},
				[]any{alSym("err_fd"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("darwin"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("attr_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
							[]any{alSym("fa_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
							[]any{alSym("sigset_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
							[]any{alSym("pid_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
							[]any{
								alSym("rc1"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{alSym("call-ext-raw"), "posix_spawnattr_init", 0, alSym("attr_i")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("rc1"), 0},
							[]any{
								alSym("ret"),
								[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("rc1")}},
							},
						},
						[]any{alSym("call-ext-raw-void"), "posix_spawnattr_setflags", 0, alSym("attr_i"), 16388},
						[]any{
							alSym("store"),
							alSym("i32"),
							[]any{alSym("i64->ptr"), alSym("sigset_i")},
							0,
							[]any{alSym("trunc"), alSym("i32"), 16781312},
						},
						[]any{
							alSym("call-ext-raw-void"),
							"posix_spawnattr_setsigdefault",
							0,
							alSym("attr_i"),
							alSym("sigset_i"),
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("rc2"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{alSym("call-ext-raw"), "posix_spawn_file_actions_init", 0, alSym("fa_i")},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("rc2"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-ext-raw-void"), "posix_spawnattr_destroy", 0, alSym("attr_i")},
									[]any{
										alSym("ret"),
										[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("rc2")}},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">="), alSym("in_fd"), 0},
									[]any{alSym("!="), alSym("in_fd"), 0},
								},
								[]any{
									alSym("call-ext-raw-void"),
									"posix_spawn_file_actions_adddup2",
									0,
									alSym("fa_i"),
									alSym("in_fd"),
									0,
								},
								[]any{alSym("call-ext-raw-void"), "posix_spawn_file_actions_addinherit_np", 0, alSym("fa_i"), 0},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">="), alSym("out_fd"), 0},
									[]any{alSym("!="), alSym("out_fd"), 1},
								},
								[]any{
									alSym("call-ext-raw-void"),
									"posix_spawn_file_actions_adddup2",
									0,
									alSym("fa_i"),
									alSym("out_fd"),
									1,
								},
								[]any{alSym("call-ext-raw-void"), "posix_spawn_file_actions_addinherit_np", 0, alSym("fa_i"), 1},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">="), alSym("err_fd"), 0},
									[]any{alSym("!="), alSym("err_fd"), 2},
								},
								[]any{
									alSym("call-ext-raw-void"),
									"posix_spawn_file_actions_adddup2",
									0,
									alSym("fa_i"),
									alSym("err_fd"),
									2,
								},
								[]any{alSym("call-ext-raw-void"), "posix_spawn_file_actions_addinherit_np", 0, alSym("fa_i"), 2},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("pid_i")},
								0,
								[]any{alSym("trunc"), alSym("i32"), 0},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("rc3"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{
													alSym("call-ext-raw"),
													"posix_spawn",
													0,
													alSym("pid_i"),
													alSym("path"),
													alSym("fa_i"),
													alSym("attr_i"),
													alSym("argv"),
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("envp"), 0},
														alSym("envp"),
														[]any{
															alSym("load"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("call-ext-raw"), "_NSGetEnviron", 0}},
															0,
														},
													},
												},
											},
										},
									},
								},
								[]any{alSym("call-ext-raw-void"), "posix_spawn_file_actions_destroy", 0, alSym("fa_i")},
								[]any{alSym("call-ext-raw-void"), "posix_spawnattr_destroy", 0, alSym("attr_i")},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("rc3"), 0},
									[]any{
										alSym("ret"),
										[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("rc3")}},
									},
								},
								[]any{
									alSym("ret"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("pid_i")}, 0},
									},
								},
							},
						},
					},
				},
				[]any{alSym("ios"), []any{alSym("ret"), -38}},
				[]any{alSym("ios-sim"), []any{alSym("ret"), -38}},
				[]any{alSym("portable"), []any{alSym("ret"), -38}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_spawn_exec_search",
			[]any{
				[]any{alSym("cmd"), alSym("i64")},
				[]any{alSym("argv"), alSym("i64")},
				[]any{alSym("envp"), alSym("i64")},
				[]any{alSym("in_fd"), alSym("i64")},
				[]any{alSym("out_fd"), alSym("i64")},
				[]any{alSym("err_fd"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("darwin"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("clen"), alSym("i64"), 0},
							[]any{alSym("has_slash"), alSym("i64"), 0},
							[]any{alSym("pid"), alSym("i64"), -2},
							[]any{alSym("k"), alSym("i64"), 0},
							[]any{alSym("pbuf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 512}}},
							[]any{alSym("st_buf"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 160}}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("clen"), 4096},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("cmd")}, alSym("clen")},
										},
									},
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("c"), 0}, []any{alSym("break")}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("c"), 47},
									[]any{alSym("set!"), alSym("has_slash"), 1},
								},
							},
							[]any{alSym("set!"), alSym("clen"), []any{alSym("+"), alSym("clen"), 1}},
						},
						[]any{alSym("if"), []any{alSym("=="), alSym("clen"), 0}, []any{alSym("ret"), -2}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("has_slash"), 0},
							[]any{
								alSym("tailcall"),
								"rt_pal_spawn_exec",
								alSym("cmd"),
								alSym("argv"),
								alSym("envp"),
								alSym("in_fd"),
								alSym("out_fd"),
								alSym("err_fd"),
							},
						},
						[]any{alSym("if"), []any{alSym(">="), alSym("clen"), 480}, []any{alSym("ret"), -36}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), 3},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("pv"),
										alSym("val"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("k"), 0},
											[]any{alSym("data"), "rt_d_w1s_usrbin"},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("k"), 1},
												[]any{alSym("data"), "rt_d_w1s_bin"},
												[]any{alSym("data"), "rt_d_w1s_usrlocbin"},
											},
										},
									},
									[]any{alSym("po"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pv")}, 2}},
									[]any{
										alSym("pl"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("po")}, 8},
									},
								},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), alSym("pbuf")},
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("po"), 16}},
									alSym("pl"),
								},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("pbuf"), alSym("pl")}},
									[]any{alSym("i64->ptr"), alSym("cmd")},
									[]any{alSym("+"), alSym("clen"), 1},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("call-ext-raw"), "stat", 0, alSym("pbuf"), alSym("st_buf")},
											},
										},
										0,
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("set!"),
											alSym("pid"),
											[]any{
												alSym("call"),
												"rt_pal_spawn_exec",
												alSym("pbuf"),
												alSym("argv"),
												alSym("envp"),
												alSym("in_fd"),
												alSym("out_fd"),
												alSym("err_fd"),
											},
										},
										[]any{alSym("break")},
									},
								},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
						[]any{alSym("ret"), alSym("pid")},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), -38}},
			},
		},
	}
}

// Return PAL threading, stack bounds, Darwin 64-bucket futex parking table, and socket routines.
func xaAirRtPalSyncNetRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_pal_thread_spawn",
			[]any{
				[]any{alSym("fn_ptr"), alSym("i64")},
				[]any{alSym("arg"), alSym("i64")},
				[]any{alSym("out_tid"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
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
										[]any{
											alSym("call-ext-raw"),
											"pthread_create",
											0,
											alSym("out_tid"),
											0,
											alSym("fn_ptr"),
											alSym("arg"),
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("rc"), 0},
							[]any{
								alSym("ret"),
								[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("rc")}},
							},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{alSym("call"), "rt_clone_thread", alSym("fn_ptr"), alSym("arg"), alSym("out_tid"), 0},
							},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("rc"), 0}, []any{alSym("ret"), alSym("rc")}},
						[]any{alSym("ret"), 0},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_spawn_thread",
			[]any{
				[]any{alSym("entry"), alSym("i64")},
				[]any{alSym("arg"), alSym("i64")},
				[]any{alSym("sbase"), alSym("i64")},
				[]any{alSym("ssz"), alSym("i64")},
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("counted"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("static"),
					[]any{
						alSym("tailcall"),
						"rt_clone_thread",
						alSym("entry"),
						alSym("arg"),
						[]any{alSym("+"), alSym("sbase"), []any{alSym("-"), alSym("ssz"), 16}},
						alSym("tc"),
					},
				},
				[]any{
					alSym("linux"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("desc"),
								alSym("i64"),
								[]any{alSym("+"), alSym("sbase"), []any{alSym("-"), alSym("ssz"), 64}},
							},
							[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("desc")}},
							[]any{alSym("attr_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
							[]any{alSym("hout_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
						},
						[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("entry")},
						[]any{alSym("store"), alSym("i64"), alSym("dp"), 8, alSym("arg")},
						[]any{alSym("store"), alSym("i64"), alSym("dp"), 16, alSym("tc")},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("dp"),
							24,
							[]any{alSym("tc-load"), alSym("ffi-host-gs")},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hout_i")}, 0, 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("arc"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{alSym("call-ext-raw"), "pthread_attr_init", 0, alSym("attr_i")},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("arc"), 0},
								[]any{
									alSym("ret"),
									[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("arc")}},
								},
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
											[]any{
												alSym("call-ext-raw"),
												"pthread_attr_setstack",
												0,
												alSym("attr_i"),
												[]any{alSym("+"), alSym("sbase"), 4096},
												[]any{alSym("-"), alSym("ssz"), 4160},
											},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("src"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-ext-raw-void"), "pthread_attr_destroy", 0, alSym("attr_i")},
									[]any{
										alSym("ret"),
										[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("src")}},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("counted"), 0},
							[]any{
								alSym("xadd"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_thr_live"}},
								0,
								1,
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("crc"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{
												alSym("call-ext-raw"),
												"pthread_create",
												0,
												alSym("hout_i"),
												alSym("attr_i"),
												[]any{alSym("sym-addr"), "rt_thr_pthread_start"},
												alSym("desc"),
											},
										},
									},
								},
							},
							[]any{alSym("call-ext-raw-void"), "pthread_attr_destroy", 0, alSym("attr_i")},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("crc"), 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("counted"), 0},
										[]any{
											alSym("xadd"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_thr_live"}},
											0,
											-1,
										},
									},
									[]any{
										alSym("ret"),
										[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("crc")}},
									},
								},
							},
							[]any{
								alSym("ret"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hout_i")}, 0},
							},
						},
					},
				},
				[]any{
					alSym("android"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("hout_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
							[]any{
								alSym("lib_p"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("counted"), 0},
										[]any{
											alSym("!="),
											[]any{
												alSym("load-acq"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
												0,
											},
											0,
										},
									},
									1,
									0,
								},
							},
							[]any{alSym("rc"), alSym("i64"), 0},
						},
						[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hout_i")}, 0, 0},
						[]any{
							alSym("set!"),
							alSym("rc"),
							[]any{
								alSym("call"),
								"rt_pal_thread_spawn_tc_opts",
								alSym("entry"),
								alSym("arg"),
								alSym("tc"),
								alSym("hout_i"),
								alSym("lib_p"),
								alSym("lib_p"),
							},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("rc"), 0}, []any{alSym("ret"), alSym("rc")}},
						[]any{
							alSym("ret"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("hout_i")}, 0},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("tailcall"),
						"rt_clone_thread",
						alSym("entry"),
						alSym("arg"),
						[]any{alSym("+"), alSym("sbase"), []any{alSym("-"), alSym("ssz"), 16}},
						alSym("tc"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_thread_handle",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret"), []any{alSym("sys"), alSym("gettid")}}},
				[]any{alSym("linux"), []any{alSym("ret"), []any{alSym("call-ext-raw"), "pthread_self", 0}}},
				[]any{
					alSym("apple"),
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
							0,
						},
						[]any{
							alSym("ret"),
							[]any{alSym("or"), []any{alSym("call-ext-raw"), "pthread_self", 0}, []any{alSym("shl"), 1, 63}},
						},
					},
					[]any{alSym("ret"), 0},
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
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
								0,
							},
							0,
						},
						[]any{
							alSym("ret"),
							[]any{alSym("or"), []any{alSym("call-ext-raw"), "pthread_self", 0}, []any{alSym("shl"), 1, 63}},
						},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{alSym("portable"), []any{alSym("ret"), []any{alSym("sys"), alSym("gettid")}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_thread_tryjoin",
			[]any{[]any{alSym("h"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret"), 0}},
				[]any{
					alSym("linux"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("sext"),
								alSym("i64"),
								[]any{
									alSym("trunc"),
									alSym("i32"),
									[]any{alSym("call-ext-raw"), "pthread_tryjoin_np", 0, alSym("h"), 0},
								},
							},
							0,
						},
						[]any{alSym("ret"), 1},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{alSym("portable"), []any{alSym("ret"), 0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_thread_join",
			[]any{[]any{alSym("h"), alSym("i64")}},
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
						[]any{alSym("!="), alSym("h"), 0},
						[]any{alSym("call-ext-raw-void"), "pthread_join", 0, alSym("h"), 0},
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("android"),
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("h"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("call-ext-raw-void"),
								"pthread_join",
								0,
								[]any{alSym("and"), alSym("h"), 9223372036854775807},
								0,
							},
							[]any{alSym("ret")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("h"), 0},
						[]any{alSym("call-ext-raw-void"), "pthread_join", 0, alSym("h"), 0},
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("apple"),
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("h"), 0},
						[]any{
							alSym("call-ext-raw-void"),
							"pthread_join",
							0,
							[]any{alSym("and"), alSym("h"), 9223372036854775807},
							0,
						},
					},
					[]any{alSym("ret")},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_pthread_trampoline_prep",
			[]any{[]any{alSym("pkt"), alSym("i64")}, []any{alSym("out_buf"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pkt")}},
							[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("out_buf")}},
							[]any{alSym("entry_fn"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 0}},
							[]any{alSym("arg"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 8}},
							[]any{alSym("tc"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 16}},
						},
						[]any{alSym("call-ext-raw-void"), "free", 0, alSym("pkt")},
						[]any{alSym("store"), alSym("i64"), alSym("op"), 0, alSym("entry_fn")},
						[]any{alSym("store"), alSym("i64"), alSym("op"), 8, alSym("arg")},
						[]any{alSym("store"), alSym("i64"), alSym("op"), 16, alSym("tc")},
						[]any{alSym("store"), alSym("i64"), alSym("op"), 24, 0},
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
								[]any{alSym("call-ext-raw-void"), "pthread_setspecific", 0, alSym("key"), alSym("tc")},
								[]any{alSym("store"), alSym("i64"), alSym("op"), 24, 1},
							},
						},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("android"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pkt")}},
							[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("out_buf")}},
							[]any{alSym("entry_fn"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 0}},
							[]any{alSym("arg"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 8}},
							[]any{alSym("tc"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pp"), 16}},
						},
						[]any{alSym("call-ext-raw-void"), "free", 0, alSym("pkt")},
						[]any{alSym("store"), alSym("i64"), alSym("op"), 0, alSym("entry_fn")},
						[]any{alSym("store"), alSym("i64"), alSym("op"), 8, alSym("arg")},
						[]any{alSym("store"), alSym("i64"), alSym("op"), 16, alSym("tc")},
						[]any{alSym("store"), alSym("i64"), alSym("op"), 24, 0},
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
								[]any{alSym("call-ext-raw-void"), "pthread_setspecific", 0, alSym("key"), alSym("tc")},
								[]any{alSym("store"), alSym("i64"), alSym("op"), 24, 1},
							},
						},
						[]any{alSym("ret")},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_pthread_trampoline_fini",
			[]any{[]any{alSym("tls_bound"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("tls_bound"), 0},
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
							[]any{alSym("call-ext-raw-void"), "pthread_setspecific", 0, alSym("key"), 0},
						},
					},
					[]any{alSym("ret")},
				},
				[]any{
					alSym("android"),
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("tls_bound"), 0},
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
							[]any{alSym("call-ext-raw-void"), "pthread_setspecific", 0, alSym("key"), 0},
						},
					},
					[]any{alSym("ret")},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_pthread_trampoline",
			[]any{[]any{alSym("pkt"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("apple"), []any{alSym("call-ext-raw-void"), "abort", 0}, []any{alSym("ret"), 0}},
				[]any{alSym("android"), []any{alSym("call-ext-raw-void"), "abort", 0}, []any{alSym("ret"), 0}},
				[]any{alSym("portable"), []any{alSym("ret"), 0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_thread_spawn_tc_opts",
			[]any{
				[]any{alSym("entry_fn"), alSym("i64")},
				[]any{alSym("arg"), alSym("i64")},
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("out_tid"), alSym("i64")},
				[]any{alSym("joinable"), alSym("i64")},
				[]any{alSym("counted"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{
								alSym("=="),
								alSym("entry_fn"),
								[]any{alSym("sym-addr"), "rt_pal_pthread_trampoline_prep"},
							},
							[]any{
								alSym("=="),
								alSym("entry_fn"),
								[]any{alSym("sym-addr"), "rt_pal_pthread_trampoline_fini"},
							},
						},
						[]any{alSym("ret"), -22},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("pkt"), alSym("i64"), []any{alSym("call-ext-raw"), "malloc", 0, 32}}},
						[]any{alSym("if"), []any{alSym("=="), alSym("pkt"), 0}, []any{alSym("ret"), -12}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pkt")}}},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, alSym("entry_fn")},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("arg")},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, alSym("tc")},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 24, 0},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("attr_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 64}}},
								[]any{
									alSym("rc1"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{alSym("call-ext-raw"), "pthread_attr_init", 0, alSym("attr_i")},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("rc1"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-ext-raw-void"), "free", 0, alSym("pkt")},
									[]any{
										alSym("ret"),
										[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("rc1")}},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("joinable"), 0},
								[]any{alSym("call-ext-raw-void"), "pthread_attr_setdetachstate", 0, alSym("attr_i"), 2},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("rc2"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("call-ext-raw"), "pthread_attr_setstacksize", 0, alSym("attr_i"), 8388608},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("rc2"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-ext-raw-void"), "pthread_attr_destroy", 0, alSym("attr_i")},
										[]any{alSym("call-ext-raw-void"), "free", 0, alSym("pkt")},
										[]any{
											alSym("ret"),
											[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("rc2")}},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("counted"), 0},
									[]any{
										alSym("xadd"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_thr_live"}},
										0,
										1,
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rc3"),
											alSym("i64"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{
													alSym("trunc"),
													alSym("i32"),
													[]any{
														alSym("call-ext-raw"),
														"pthread_create",
														0,
														alSym("out_tid"),
														alSym("attr_i"),
														[]any{alSym("sym-addr"), "rt_pal_pthread_trampoline"},
														alSym("pkt"),
													},
												},
											},
										},
									},
									[]any{alSym("call-ext-raw-void"), "pthread_attr_destroy", 0, alSym("attr_i")},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("rc3"), 0},
										[]any{
											alSym("progn"),
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("counted"), 0},
												[]any{
													alSym("xadd"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_thr_live"}},
													0,
													-1,
												},
											},
											[]any{alSym("call-ext-raw-void"), "free", 0, alSym("pkt")},
											[]any{
												alSym("ret"),
												[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("rc3")}},
											},
										},
									},
									[]any{alSym("ret"), 0},
								},
							},
						},
					},
				},
				[]any{
					alSym("android"),
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{
								alSym("=="),
								alSym("entry_fn"),
								[]any{alSym("sym-addr"), "rt_pal_pthread_trampoline_prep"},
							},
							[]any{
								alSym("=="),
								alSym("entry_fn"),
								[]any{alSym("sym-addr"), "rt_pal_pthread_trampoline_fini"},
							},
						},
						[]any{alSym("ret"), -22},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("pkt"), alSym("i64"), []any{alSym("call-ext-raw"), "malloc", 0, 32}}},
						[]any{alSym("if"), []any{alSym("=="), alSym("pkt"), 0}, []any{alSym("ret"), -12}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pkt")}}},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, alSym("entry_fn")},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("arg")},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, alSym("tc")},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 24, 0},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("attr_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 64}}},
								[]any{
									alSym("rc1"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{alSym("call-ext-raw"), "pthread_attr_init", 0, alSym("attr_i")},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("rc1"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-ext-raw-void"), "free", 0, alSym("pkt")},
									[]any{
										alSym("ret"),
										[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("rc1")}},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("joinable"), 0},
									[]any{alSym("!="), alSym("entry_fn"), []any{alSym("sym-addr"), "rt_pool_worker_entry"}},
								},
								[]any{alSym("call-ext-raw-void"), "pthread_attr_setdetachstate", 0, alSym("attr_i"), 1},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("rc2"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("call-ext-raw"), "pthread_attr_setstacksize", 0, alSym("attr_i"), 8388608},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("rc2"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-ext-raw-void"), "pthread_attr_destroy", 0, alSym("attr_i")},
										[]any{alSym("call-ext-raw-void"), "free", 0, alSym("pkt")},
										[]any{
											alSym("ret"),
											[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("rc2")}},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("counted"), 0},
									[]any{
										alSym("xadd"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_thr_live"}},
										0,
										1,
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rc3"),
											alSym("i64"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{
													alSym("trunc"),
													alSym("i32"),
													[]any{
														alSym("call-ext-raw"),
														"pthread_create",
														0,
														alSym("out_tid"),
														alSym("attr_i"),
														[]any{alSym("sym-addr"), "rt_pal_pthread_trampoline"},
														alSym("pkt"),
													},
												},
											},
										},
									},
									[]any{alSym("call-ext-raw-void"), "pthread_attr_destroy", 0, alSym("attr_i")},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("rc3"), 0},
										[]any{
											alSym("progn"),
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("counted"), 0},
												[]any{
													alSym("xadd"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_thr_live"}},
													0,
													-1,
												},
											},
											[]any{alSym("call-ext-raw-void"), "free", 0, alSym("pkt")},
											[]any{
												alSym("ret"),
												[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("rc3")}},
											},
										},
									},
									[]any{alSym("ret"), 0},
								},
							},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), -38}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_thread_spawn_tc",
			[]any{
				[]any{alSym("entry_fn"), alSym("i64")},
				[]any{alSym("arg"), alSym("i64")},
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("out_tid"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("tailcall"),
				"rt_pal_thread_spawn_tc_opts",
				alSym("entry_fn"),
				alSym("arg"),
				alSym("tc"),
				alSym("out_tid"),
				0,
				0,
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_thread_spawn_tc_lib",
			[]any{
				[]any{alSym("entry_fn"), alSym("i64")},
				[]any{alSym("arg"), alSym("i64")},
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("out_tid"), alSym("i64")},
				[]any{alSym("counted"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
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
							0,
						},
						[]any{
							alSym("tailcall"),
							"rt_pal_thread_spawn_tc_opts",
							alSym("entry_fn"),
							alSym("arg"),
							alSym("tc"),
							alSym("out_tid"),
							1,
							alSym("counted"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_pal_thread_spawn_tc_opts",
						alSym("entry_fn"),
						alSym("arg"),
						alSym("tc"),
						alSym("out_tid"),
						0,
						0,
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), -38}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_tid",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("tid_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
							[]any{
								alSym("_rc"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{alSym("call-ext-raw"), "pthread_threadid_np", 0, 0, alSym("tid_i")},
									},
								},
							},
						},
						[]any{
							alSym("ret"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tid_i")}, 0},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), []any{alSym("sys"), alSym("gettid")}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_stack_limit",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("self"), alSym("i64"), []any{alSym("call-ext-raw"), "pthread_self", 0}},
							[]any{
								alSym("top"),
								alSym("i64"),
								[]any{alSym("call-ext-raw"), "pthread_get_stackaddr_np", 0, alSym("self")},
							},
							[]any{
								alSym("sz"),
								alSym("i64"),
								[]any{alSym("call-ext-raw"), "pthread_get_stacksize_np", 0, alSym("self")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u>"), alSym("top"), alSym("sz")},
								[]any{alSym("u>"), alSym("sz"), 131072},
							},
							[]any{alSym("ret"), []any{alSym("+"), []any{alSym("-"), alSym("top"), alSym("sz")}, 65536}},
						},
						[]any{alSym("ret"), []any{alSym("-"), []any{alSym("fp-get")}, 524288}},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("lim"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_main_stk_limit"}},
									0,
								},
							},
						},
						[]any{alSym("if"), []any{alSym("!="), alSym("lim"), 0}, []any{alSym("ret"), alSym("lim")}},
						[]any{alSym("ret"), []any{alSym("-"), []any{alSym("fp-get")}, 6291456}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_stack_limit_raw",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("static"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("lim"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_main_stk_limit"}},
									0,
								},
							},
						},
						[]any{alSym("if"), []any{alSym("!="), alSym("lim"), 0}, []any{alSym("ret"), alSym("lim")}},
						[]any{alSym("ret"), []any{alSym("-"), []any{alSym("fp-get")}, 524288}},
					},
				},
				[]any{
					alSym("apple"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("self"), alSym("i64"), []any{alSym("call-ext-raw"), "pthread_self", 0}},
							[]any{
								alSym("top"),
								alSym("i64"),
								[]any{alSym("call-ext-raw"), "pthread_get_stackaddr_np", 0, alSym("self")},
							},
							[]any{
								alSym("sz"),
								alSym("i64"),
								[]any{alSym("call-ext-raw"), "pthread_get_stacksize_np", 0, alSym("self")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u>"), alSym("top"), alSym("sz")},
								[]any{alSym("u>"), alSym("sz"), 131072},
							},
							[]any{alSym("ret"), []any{alSym("+"), []any{alSym("-"), alSym("top"), alSym("sz")}, 65536}},
						},
						[]any{alSym("ret"), []any{alSym("-"), []any{alSym("fp-get")}, 524288}},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("attr_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 64}}},
							[]any{alSym("addr_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
							[]any{alSym("sz_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}},
							[]any{alSym("self"), alSym("i64"), []any{alSym("call-ext-raw"), "pthread_self", 0}},
							[]any{
								alSym("rc1"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{alSym("call-ext-raw"), "pthread_getattr_np", 0, alSym("self"), alSym("attr_i")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("rc1"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("rc2"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{
													alSym("call-ext-raw"),
													"pthread_attr_getstack",
													0,
													alSym("attr_i"),
													alSym("addr_i"),
													alSym("sz_i"),
												},
											},
										},
									},
								},
								[]any{alSym("call-ext-raw-void"), "pthread_attr_destroy", 0, alSym("attr_i")},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("rc2"), 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("base"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("addr_i")}, 0},
											},
											[]any{
												alSym("sz"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sz_i")}, 0},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("!="), alSym("base"), 0},
												[]any{alSym("u>"), alSym("sz"), 131072},
											},
											[]any{alSym("ret"), []any{alSym("+"), alSym("base"), 65536}},
										},
									},
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("-"), []any{alSym("fp-get")}, 524288}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sched_yield",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("apple"), []any{alSym("call-ext-raw-void"), "sched_yield", 0}},
				[]any{alSym("portable"), []any{alSym("sys-void"), alSym("sched_yield")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_futex_table_init",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("base"), alSym("i64"), []any{alSym("sym-addr"), "rt_pal_futex_table"}},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), 64},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("b"),
										alSym("i64"),
										[]any{alSym("+"), alSym("base"), []any{alSym("shl"), alSym("i"), 7}},
									},
									[]any{
										alSym("rc1"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("call-ext-raw"), "pthread_mutex_init", 0, alSym("b"), 0},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("rc1"), 0},
									[]any{
										alSym("progn"),
										[]any{
											alSym("let"),
											[]any{[]any{alSym("j"), alSym("i64"), []any{alSym("-"), alSym("i"), 1}}},
											[]any{
												alSym("while"),
												[]any{alSym(">="), alSym("j"), 0},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("bj"),
															alSym("i64"),
															[]any{alSym("+"), alSym("base"), []any{alSym("shl"), alSym("j"), 7}},
														},
													},
													[]any{alSym("call-ext-raw-void"), "pthread_cond_destroy", 0, []any{alSym("+"), alSym("bj"), 64}},
													[]any{alSym("call-ext-raw-void"), "pthread_mutex_destroy", 0, alSym("bj")},
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bj"), 112}},
														0,
														0,
													},
												},
												[]any{alSym("set!"), alSym("j"), []any{alSym("-"), alSym("j"), 1}},
											},
										},
										[]any{
											alSym("ret"),
											[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("rc1")}},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rc2"),
											alSym("i64"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{
													alSym("trunc"),
													alSym("i32"),
													[]any{alSym("call-ext-raw"), "pthread_cond_init", 0, []any{alSym("+"), alSym("b"), 64}, 0},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("rc2"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("call-ext-raw-void"), "pthread_mutex_destroy", 0, alSym("b")},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("j"), alSym("i64"), []any{alSym("-"), alSym("i"), 1}}},
												[]any{
													alSym("while"),
													[]any{alSym(">="), alSym("j"), 0},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("bj"),
																alSym("i64"),
																[]any{alSym("+"), alSym("base"), []any{alSym("shl"), alSym("j"), 7}},
															},
														},
														[]any{alSym("call-ext-raw-void"), "pthread_cond_destroy", 0, []any{alSym("+"), alSym("bj"), 64}},
														[]any{alSym("call-ext-raw-void"), "pthread_mutex_destroy", 0, alSym("bj")},
														[]any{
															alSym("store"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("bj"), 112}},
															0,
															0,
														},
													},
													[]any{alSym("set!"), alSym("j"), []any{alSym("-"), alSym("j"), 1}},
												},
											},
											[]any{
												alSym("ret"),
												[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("rc2")}},
											},
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("b"), 112}},
									0,
									1,
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), 0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_futex_table_destroy",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("base"), alSym("i64"), []any{alSym("sym-addr"), "rt_pal_futex_table"}},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), 64},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("b"),
										alSym("i64"),
										[]any{alSym("+"), alSym("base"), []any{alSym("shl"), alSym("i"), 7}},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("b"), 112}},
											0,
										},
										0,
									},
									[]any{
										alSym("progn"),
										[]any{alSym("call-ext-raw-void"), "pthread_cond_destroy", 0, []any{alSym("+"), alSym("b"), 64}},
										[]any{alSym("call-ext-raw-void"), "pthread_mutex_destroy", 0, alSym("b")},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("b"), 112}},
											0,
											0,
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_futex_wait",
			[]any{
				[]any{alSym("addr"), alSym("i64")},
				[]any{alSym("expected"), alSym("i64")},
				[]any{alSym("timeout_ns"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("idx"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("shr"), alSym("addr"), 3}, 63},
							},
							[]any{
								alSym("b"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("sym-addr"), "rt_pal_futex_table"},
									[]any{alSym("shl"), alSym("idx"), 7},
								},
							},
							[]any{
								alSym("rc_lk"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{alSym("call-ext-raw"), "pthread_mutex_lock", 0, alSym("b")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("rc_lk"), 0},
							[]any{
								alSym("ret"),
								[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("rc_lk")}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("cur"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load-acq"), alSym("i32"), []any{alSym("i64->ptr"), alSym("addr")}, 0},
									},
								},
								[]any{
									alSym("exp32"),
									alSym("i64"),
									[]any{alSym("sext"), alSym("i64"), []any{alSym("trunc"), alSym("i32"), alSym("expected")}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("cur"), alSym("exp32")},
								[]any{
									alSym("progn"),
									[]any{alSym("call-ext-raw-void"), "pthread_mutex_unlock", 0, alSym("b")},
									[]any{alSym("ret"), -11},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("timeout_ns"), -1},
							[]any{
								alSym("progn"),
								[]any{alSym("call-ext-raw-void"), "pthread_mutex_unlock", 0, alSym("b")},
								[]any{alSym("ret"), -22},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("rc_w"), alSym("i64"), 0}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("timeout_ns"), -1},
								[]any{
									alSym("set!"),
									alSym("rc_w"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{
												alSym("call-ext-raw"),
												"pthread_cond_wait",
												0,
												[]any{alSym("+"), alSym("b"), 64},
												alSym("b"),
											},
										},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("ts_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
										[]any{alSym("ts"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ts_i")}},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("ts"),
										0,
										[]any{alSym("sdiv"), alSym("timeout_ns"), 1000000000},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("ts"),
										8,
										[]any{alSym("srem"), alSym("timeout_ns"), 1000000000},
									},
									[]any{
										alSym("set!"),
										alSym("rc_w"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{
													alSym("call-ext-raw"),
													"pthread_cond_timedwait_relative_np",
													0,
													[]any{alSym("+"), alSym("b"), 64},
													alSym("b"),
													alSym("ts_i"),
												},
											},
										},
									},
								},
							},
							[]any{alSym("call-ext-raw-void"), "pthread_mutex_unlock", 0, alSym("b")},
							[]any{alSym("if"), []any{alSym("=="), alSym("rc_w"), 0}, []any{alSym("ret"), 0}},
							[]any{
								alSym("ret"),
								[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("rc_w")}},
							},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("if"), []any{alSym("<"), alSym("timeout_ns"), -1}, []any{alSym("ret"), -22}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("timeout_ns"), -1},
						[]any{
							alSym("ret"),
							[]any{alSym("sys"), alSym("futex"), alSym("addr"), 128, alSym("expected"), 0, 0, 0},
						},
						[]any{
							alSym("let*"),
							[]any{[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}}},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("ts"),
								0,
								[]any{alSym("sdiv"), alSym("timeout_ns"), 1000000000},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("ts"),
								8,
								[]any{alSym("srem"), alSym("timeout_ns"), 1000000000},
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("sys"),
									alSym("futex"),
									alSym("addr"),
									128,
									alSym("expected"),
									[]any{alSym("ptr->i64"), alSym("ts")},
									0,
									0,
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_futex_wake",
			[]any{[]any{alSym("addr"), alSym("i64")}, []any{alSym("count"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("idx"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("shr"), alSym("addr"), 3}, 63},
							},
							[]any{
								alSym("b"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("sym-addr"), "rt_pal_futex_table"},
									[]any{alSym("shl"), alSym("idx"), 7},
								},
							},
							[]any{
								alSym("rc_lk"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{alSym("call-ext-raw"), "pthread_mutex_lock", 0, alSym("b")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("rc_lk"), 0},
							[]any{
								alSym("ret"),
								[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("rc_lk")}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("rc_w"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{alSym("call-ext-raw"), "pthread_cond_broadcast", 0, []any{alSym("+"), alSym("b"), 64}},
										},
									},
								},
							},
							[]any{alSym("call-ext-raw-void"), "pthread_mutex_unlock", 0, alSym("b")},
							[]any{alSym("if"), []any{alSym("=="), alSym("rc_w"), 0}, []any{alSym("ret"), 0}},
							[]any{
								alSym("ret"),
								[]any{alSym("-"), 0, []any{alSym("call"), "rt_pal_map_os_errno", alSym("rc_w")}},
							},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{alSym("sys"), alSym("futex"), alSym("addr"), 129, alSym("count"), 0, 0, 0},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sockaddr_to_darwin",
			[]any{
				[]any{alSym("src"), alSym("i64")},
				[]any{alSym("slen"), alSym("i64")},
				[]any{alSym("dst"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("=="), alSym("src"), 0},
					[]any{alSym("<"), alSym("slen"), 2},
					[]any{alSym(">"), alSym("slen"), 128},
				},
				[]any{alSym("ret"), alSym("src")},
			},
			[]any{
				alSym("memcpy"),
				[]any{alSym("i64->ptr"), alSym("dst")},
				[]any{alSym("i64->ptr"), alSym("src")},
				alSym("slen"),
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("b0"),
						alSym("i64"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("dst")}, 0},
						},
					},
					[]any{
						alSym("b1"),
						alSym("i64"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("dst")}, 1},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("b1"), 0},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("b0"), 1}, []any{alSym("=="), alSym("b0"), 2}},
						[]any{
							alSym("progn"),
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("dst")},
								0,
								[]any{
									alSym("trunc"),
									alSym("i8"),
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym("=="), alSym("b0"), 1}, []any{alSym(">"), alSym("slen"), 106}},
										106,
										alSym("slen"),
									},
								},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("dst")},
								1,
								[]any{alSym("trunc"), alSym("i8"), alSym("b0")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("b0"), 10},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("dst")},
									0,
									[]any{alSym("trunc"), alSym("i8"), alSym("slen")},
								},
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("dst")},
									1,
									[]any{alSym("trunc"), alSym("i8"), 30},
								},
							},
						},
					},
				},
			},
			[]any{alSym("ret"), alSym("dst")},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sun_path_too_long",
			[]any{[]any{alSym("sa"), alSym("i64")}, []any{alSym("slen"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("sa"), 0}, []any{alSym("<"), alSym("slen"), 3}},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("zext"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i16"), []any{alSym("i64->ptr"), alSym("sa")}, 0},
					},
					1,
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("n"), alSym("i64"), 0},
					[]any{alSym("lim"), alSym("i64"), []any{alSym("-"), alSym("slen"), 2}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("n"), alSym("lim")},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sa"), 2}},
									alSym("n"),
								},
							},
							0,
						},
						[]any{alSym("break")},
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
				},
				[]any{alSym("ret"), []any{alSym("if"), []any{alSym(">"), alSym("n"), 103}, 1, 0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sockaddr_len_darwin",
			[]any{[]any{alSym("sa"), alSym("i64")}, []any{alSym("slen"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("=="), alSym("sa"), 0}, []any{alSym("<"), alSym("slen"), 2}},
				[]any{alSym("ret"), alSym("slen")},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{
						alSym("=="),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sa")}, 1},
						},
						1,
					},
					[]any{alSym(">"), alSym("slen"), 106},
				},
				[]any{alSym("ret"), 106},
			},
			[]any{alSym("ret"), alSym("slen")},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sockaddr_from_darwin",
			[]any{[]any{alSym("addr"), alSym("i64")}, []any{alSym("addrlen_ptr"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{alSym("if"), []any{alSym("=="), alSym("addr"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("!="), alSym("addrlen_ptr"), 0},
					[]any{
						alSym("<"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("addrlen_ptr")}, 0},
						},
						2,
					},
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("fam"),
						alSym("i64"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("addr")}, 1},
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("fam"), 30}, []any{alSym("set!"), alSym("fam"), 10}},
				[]any{
					alSym("store"),
					alSym("i16"),
					[]any{alSym("i64->ptr"), alSym("addr")},
					0,
					[]any{alSym("trunc"), alSym("i16"), alSym("fam")},
				},
			},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_pal_socket",
			[]any{
				[]any{alSym("domain"), alSym("i64")},
				[]any{alSym("stype"), alSym("i64")},
				[]any{alSym("proto"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("ddom"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("=="), alSym("domain"), 10}, 30, alSym("domain")},
							},
							[]any{alSym("base_ty"), alSym("i64"), []any{alSym("and"), alSym("stype"), 255}},
							[]any{
								alSym("want_nb"),
								alSym("b1"),
								[]any{alSym("!="), []any{alSym("and"), alSym("stype"), 2048}, 0},
							},
							[]any{
								alSym("want_ce"),
								alSym("b1"),
								[]any{alSym("!="), []any{alSym("and"), alSym("stype"), 524288}, 0},
							},
							[]any{
								alSym("fd"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{alSym("call-ext-raw"), "socket", 0, alSym("ddom"), alSym("base_ty"), alSym("proto")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("fd"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("one_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 8}}}},
							[]any{
								alSym("store"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("one_i")},
								0,
								[]any{alSym("trunc"), alSym("i32"), 1},
							},
							[]any{alSym("call-ext-raw-void"), "setsockopt", 0, alSym("fd"), 65535, 4130, alSym("one_i"), 4},
						},
						[]any{
							alSym("if"),
							alSym("want_ce"),
							[]any{alSym("call-void"), "rt_pal_fcntl_cloexec", alSym("fd")},
						},
						[]any{
							alSym("if"),
							alSym("want_nb"),
							[]any{alSym("call-void"), "rt_pal_fcntl_nonblock", alSym("fd"), 1},
						},
						[]any{alSym("ret"), alSym("fd")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{alSym("sys"), alSym("socket"), alSym("domain"), alSym("stype"), alSym("proto")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_bind",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("addr"), alSym("i64")},
				[]any{alSym("addrlen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("call"), "rt_pal_sun_path_too_long", alSym("addr"), alSym("addrlen")},
							0,
						},
						[]any{alSym("ret"), -36},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("sa_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
							[]any{
								alSym("p"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_pal_sockaddr_to_darwin",
									alSym("addr"),
									alSym("addrlen"),
									alSym("sa_i"),
								},
							},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{
											alSym("call-ext-raw"),
											"bind",
											0,
											alSym("fd"),
											alSym("p"),
											[]any{alSym("call"), "rt_pal_sockaddr_len_darwin", alSym("p"), alSym("addrlen")},
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{alSym("sys"), alSym("bind"), alSym("fd"), alSym("addr"), alSym("addrlen")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_listen",
			[]any{[]any{alSym("fd"), alSym("i64")}, []any{alSym("backlog"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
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
										[]any{alSym("call-ext-raw"), "listen", 0, alSym("fd"), alSym("backlog")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("listen"), alSym("fd"), alSym("backlog")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_accept",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("addr"), alSym("i64")},
				[]any{alSym("addrlen_ptr"), alSym("i64")},
				[]any{alSym("flags"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cfd"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{alSym("call-ext-raw"), "accept", 0, alSym("fd"), alSym("addr"), alSym("addrlen_ptr")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("cfd"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("call-void"), "rt_pal_sockaddr_from_darwin", alSym("addr"), alSym("addrlen_ptr")},
						[]any{alSym("call-void"), "rt_pal_fcntl_cloexec", alSym("cfd")},
						[]any{
							alSym("call-void"),
							"rt_pal_fcntl_nonblock",
							alSym("cfd"),
							[]any{alSym("if"), []any{alSym("!="), []any{alSym("and"), alSym("flags"), 2048}, 0}, 1, 0},
						},
						[]any{alSym("ret"), alSym("cfd")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{
							alSym("sys"),
							alSym("accept4"),
							alSym("fd"),
							alSym("addr"),
							alSym("addrlen_ptr"),
							alSym("flags"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_connect",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("addr"), alSym("i64")},
				[]any{alSym("addrlen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("call"), "rt_pal_sun_path_too_long", alSym("addr"), alSym("addrlen")},
							0,
						},
						[]any{alSym("ret"), -36},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("sa_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
							[]any{
								alSym("p"),
								alSym("i64"),
								[]any{
									alSym("call"),
									"rt_pal_sockaddr_to_darwin",
									alSym("addr"),
									alSym("addrlen"),
									alSym("sa_i"),
								},
							},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{
											alSym("call-ext-raw"),
											"connect",
											0,
											alSym("fd"),
											alSym("p"),
											[]any{alSym("call"), "rt_pal_sockaddr_len_darwin", alSym("p"), alSym("addrlen")},
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{alSym("sys"), alSym("connect"), alSym("fd"), alSym("addr"), alSym("addrlen")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sendto",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("flags"), alSym("i64")},
				[]any{alSym("addr"), alSym("i64")},
				[]any{alSym("addrlen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("call"), "rt_pal_sun_path_too_long", alSym("addr"), alSym("addrlen")},
							0,
						},
						[]any{alSym("ret"), -36},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("sa_i"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 128}}},
							[]any{
								alSym("p"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("addr"), 0},
									[]any{
										alSym("call"),
										"rt_pal_sockaddr_to_darwin",
										alSym("addr"),
										alSym("addrlen"),
										alSym("sa_i"),
									},
									0,
								},
							},
							[]any{alSym("dfl0"), alSym("i64"), []any{alSym("and"), alSym("flags"), -16449}},
							[]any{
								alSym("dfl"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("flags"), 64}, 0},
									[]any{alSym("or"), alSym("dfl0"), 128},
									alSym("dfl0"),
								},
							},
							[]any{
								alSym("dlen"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("p"), 0},
									[]any{alSym("call"), "rt_pal_sockaddr_len_darwin", alSym("p"), alSym("addrlen")},
									0,
								},
							},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("call-ext-raw"),
									"sendto",
									0,
									alSym("fd"),
									alSym("buf"),
									alSym("n"),
									alSym("dfl"),
									alSym("p"),
									alSym("dlen"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), alSym("rc")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{
							alSym("sys"),
							alSym("sendto"),
							alSym("fd"),
							alSym("buf"),
							alSym("n"),
							alSym("flags"),
							alSym("addr"),
							alSym("addrlen"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sendmsg",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("mh"), alSym("i64")},
				[]any{alSym("flags"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("dfl0"), alSym("i64"), []any{alSym("and"), alSym("flags"), -16449}},
							[]any{
								alSym("dfl"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("flags"), 64}, 0},
									[]any{alSym("or"), alSym("dfl0"), 128},
									alSym("dfl0"),
								},
							},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{alSym("call-ext-raw"), "sendmsg", 0, alSym("fd"), alSym("mh"), alSym("dfl")},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), alSym("rc")},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), -38}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_recvfrom",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("flags"), alSym("i64")},
				[]any{alSym("addr"), alSym("i64")},
				[]any{alSym("addrlen_ptr"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("dfl0"), alSym("i64"), []any{alSym("and"), alSym("flags"), -65}},
							[]any{
								alSym("dfl"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("flags"), 64}, 0},
									[]any{alSym("or"), alSym("dfl0"), 128},
									alSym("dfl0"),
								},
							},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("call-ext-raw"),
									"recvfrom",
									0,
									alSym("fd"),
									alSym("buf"),
									alSym("n"),
									alSym("dfl"),
									alSym("addr"),
									alSym("addrlen_ptr"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("call-void"), "rt_pal_sockaddr_from_darwin", alSym("addr"), alSym("addrlen_ptr")},
						[]any{alSym("ret"), alSym("rc")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{
							alSym("sys"),
							alSym("recvfrom"),
							alSym("fd"),
							alSym("buf"),
							alSym("n"),
							alSym("flags"),
							alSym("addr"),
							alSym("addrlen_ptr"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_darwin_so_opt",
			[]any{[]any{alSym("optname"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{alSym("if"), []any{alSym("=="), alSym("optname"), 1}, []any{alSym("ret"), 1}},
			[]any{alSym("if"), []any{alSym("=="), alSym("optname"), 2}, []any{alSym("ret"), 4}},
			[]any{alSym("if"), []any{alSym("=="), alSym("optname"), 3}, []any{alSym("ret"), 4104}},
			[]any{alSym("if"), []any{alSym("=="), alSym("optname"), 4}, []any{alSym("ret"), 4103}},
			[]any{alSym("if"), []any{alSym("=="), alSym("optname"), 5}, []any{alSym("ret"), 16}},
			[]any{alSym("if"), []any{alSym("=="), alSym("optname"), 6}, []any{alSym("ret"), 32}},
			[]any{alSym("if"), []any{alSym("=="), alSym("optname"), 7}, []any{alSym("ret"), 4097}},
			[]any{alSym("if"), []any{alSym("=="), alSym("optname"), 8}, []any{alSym("ret"), 4098}},
			[]any{alSym("if"), []any{alSym("=="), alSym("optname"), 9}, []any{alSym("ret"), 8}},
			[]any{alSym("if"), []any{alSym("=="), alSym("optname"), 10}, []any{alSym("ret"), 256}},
			[]any{alSym("if"), []any{alSym("=="), alSym("optname"), 13}, []any{alSym("ret"), 4224}},
			[]any{alSym("if"), []any{alSym("=="), alSym("optname"), 15}, []any{alSym("ret"), 512}},
			[]any{alSym("if"), []any{alSym("=="), alSym("optname"), 18}, []any{alSym("ret"), 4100}},
			[]any{alSym("if"), []any{alSym("=="), alSym("optname"), 19}, []any{alSym("ret"), 4099}},
			[]any{alSym("if"), []any{alSym("=="), alSym("optname"), 20}, []any{alSym("ret"), 4102}},
			[]any{alSym("if"), []any{alSym("=="), alSym("optname"), 21}, []any{alSym("ret"), 4101}},
			[]any{alSym("ret"), -1},
		},
		[]any{
			alSym("routine"),
			"rt_pal_setsockopt",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("level"), alSym("i64")},
				[]any{alSym("optname"), alSym("i64")},
				[]any{alSym("optval"), alSym("i64")},
				[]any{alSym("optlen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("dlvl"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("=="), alSym("level"), 1}, 65535, alSym("level")},
							},
							[]any{
								alSym("dopt"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("level"), 1},
									[]any{alSym("call"), "rt_pal_darwin_so_opt", alSym("optname")},
									alSym("optname"),
								},
							},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("dopt"), 0}, []any{alSym("ret"), -92}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("level"), 41},
								[]any{alSym("=="), alSym("optname"), 26},
							},
							[]any{alSym("set!"), alSym("dopt"), 27},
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
											[]any{
												alSym("call-ext-raw"),
												"setsockopt",
												0,
												alSym("fd"),
												alSym("dlvl"),
												alSym("dopt"),
												alSym("optval"),
												alSym("optlen"),
											},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("rc"), 0},
								[]any{alSym("tailcall"), "rt_pal_neg_errno"},
							},
							[]any{alSym("ret"), 0},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{
							alSym("sys"),
							alSym("setsockopt"),
							alSym("fd"),
							alSym("level"),
							alSym("optname"),
							alSym("optval"),
							alSym("optlen"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_getsockopt",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("level"), alSym("i64")},
				[]any{alSym("optname"), alSym("i64")},
				[]any{alSym("optval"), alSym("i64")},
				[]any{alSym("optlen_ptr"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("dlvl"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("=="), alSym("level"), 1}, 65535, alSym("level")},
							},
							[]any{
								alSym("dopt"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("level"), 1},
									[]any{alSym("call"), "rt_pal_darwin_so_opt", alSym("optname")},
									alSym("optname"),
								},
							},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("dopt"), 0}, []any{alSym("ret"), -92}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("level"), 41},
								[]any{alSym("=="), alSym("optname"), 26},
							},
							[]any{alSym("set!"), alSym("dopt"), 27},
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
											[]any{
												alSym("call-ext-raw"),
												"getsockopt",
												0,
												alSym("fd"),
												alSym("dlvl"),
												alSym("dopt"),
												alSym("optval"),
												alSym("optlen_ptr"),
											},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("rc"), 0},
								[]any{alSym("tailcall"), "rt_pal_neg_errno"},
							},
							[]any{alSym("ret"), 0},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{
							alSym("sys"),
							alSym("getsockopt"),
							alSym("fd"),
							alSym("level"),
							alSym("optname"),
							alSym("optval"),
							alSym("optlen_ptr"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_getsockname",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("addr"), alSym("i64")},
				[]any{alSym("addrlen_ptr"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret"), -38}},
				[]any{
					alSym("apple"),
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
										[]any{alSym("call-ext-raw"), "getsockname", 0, alSym("fd"), alSym("addr"), alSym("addrlen_ptr")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("call-void"), "rt_pal_sockaddr_from_darwin", alSym("addr"), alSym("addrlen_ptr")},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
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
										[]any{alSym("call-ext-raw"), "getsockname", 0, alSym("fd"), alSym("addr"), alSym("addrlen_ptr")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), 0},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_shutdown",
			[]any{[]any{alSym("fd"), alSym("i64")}, []any{alSym("how"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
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
										[]any{alSym("call-ext-raw"), "shutdown", 0, alSym("fd"), alSym("how")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("shutdown"), alSym("fd"), alSym("how")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_poll",
			[]any{
				[]any{alSym("fds"), alSym("i64")},
				[]any{alSym("nfds"), alSym("i64")},
				[]any{alSym("timeout_ms"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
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
										[]any{alSym("call-ext-raw"), "poll", 0, alSym("fds"), alSym("nfds"), alSym("timeout_ms")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), alSym("rc")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("timeout_ms"), 0},
						[]any{alSym("ret"), []any{alSym("sys"), alSym("ppoll"), alSym("fds"), alSym("nfds"), 0, 0, 8}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}}},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("ts"),
								0,
								[]any{alSym("sdiv"), alSym("timeout_ms"), 1000},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("ts"),
								8,
								[]any{alSym("*"), []any{alSym("srem"), alSym("timeout_ms"), 1000}, 1000000},
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("sys"),
									alSym("ppoll"),
									alSym("fds"),
									alSym("nfds"),
									[]any{alSym("ptr->i64"), alSym("ts")},
									0,
									8,
								},
							},
						},
					},
				},
			},
		},
	}
}

// Return Apple syscall compatibility bridges used when legacy Linux (sys ...) forms lower on Darwin/iOS.
func xaAirRtPalCompatRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_pal_sys_mmap",
			[]any{
				[]any{alSym("addr"), alSym("i64")},
				[]any{alSym("sz"), alSym("i64")},
				[]any{alSym("prot"), alSym("i64")},
				[]any{alSym("flags"), alSym("i64")},
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("off"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("dfl"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("!="), []any{alSym("and"), alSym("flags"), 1}, 0}, 1, 2},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("flags"), 16}, 0},
							[]any{alSym("set!"), alSym("dfl"), []any{alSym("or"), alSym("dfl"), 16}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("flags"), 32}, 0},
							[]any{alSym("set!"), alSym("dfl"), []any{alSym("or"), alSym("dfl"), 4096}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("m"),
									alSym("i64"),
									[]any{
										alSym("call-ext-raw"),
										"mmap",
										0,
										alSym("addr"),
										alSym("sz"),
										alSym("prot"),
										alSym("dfl"),
										alSym("fd"),
										alSym("off"),
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("m"), -1},
								[]any{alSym("tailcall"), "rt_pal_neg_errno"},
							},
							[]any{alSym("ret"), alSym("m")},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{
							alSym("sys"),
							alSym("mmap"),
							alSym("addr"),
							alSym("sz"),
							alSym("prot"),
							alSym("flags"),
							alSym("fd"),
							alSym("off"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_openat",
			[]any{
				[]any{alSym("dirfd"), alSym("i64")},
				[]any{alSym("path"), alSym("i64")},
				[]any{alSym("lfl"), alSym("i64")},
				[]any{alSym("mode"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("pfl"), alSym("i64"), []any{alSym("and"), alSym("lfl"), 3}}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("lfl"), 64}, 0},
							[]any{alSym("set!"), alSym("pfl"), []any{alSym("or"), alSym("pfl"), 4}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("lfl"), 128}, 0},
							[]any{alSym("set!"), alSym("pfl"), []any{alSym("or"), alSym("pfl"), 512}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("lfl"), 512}, 0},
							[]any{alSym("set!"), alSym("pfl"), []any{alSym("or"), alSym("pfl"), 8}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("lfl"), 1024}, 0},
							[]any{alSym("set!"), alSym("pfl"), []any{alSym("or"), alSym("pfl"), 16}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("lfl"), 2048}, 0},
							[]any{alSym("set!"), alSym("pfl"), []any{alSym("or"), alSym("pfl"), 32}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("lfl"), 524288}, 0},
							[]any{alSym("set!"), alSym("pfl"), []any{alSym("or"), alSym("pfl"), 64}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("lfl"), 32768}, 0},
							[]any{alSym("set!"), alSym("pfl"), []any{alSym("or"), alSym("pfl"), 128}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("lfl"), 16384}, 0},
							[]any{alSym("set!"), alSym("pfl"), []any{alSym("or"), alSym("pfl"), 256}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("dfd"),
									alSym("i64"),
									[]any{alSym("if"), []any{alSym("=="), alSym("dirfd"), -100}, -2, alSym("dirfd")},
								},
								[]any{alSym("os_fl"), alSym("i64"), []any{alSym("call"), "rt_pal_map_open_flags", alSym("pfl")}},
								[]any{
									alSym("fd"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{
												alSym("call-ext-raw"),
												"openat",
												3,
												alSym("dfd"),
												alSym("path"),
												alSym("os_fl"),
												alSym("mode"),
											},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("fd"), 0},
								[]any{alSym("tailcall"), "rt_pal_neg_errno"},
							},
							[]any{alSym("ret"), alSym("fd")},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{alSym("sys"), alSym("openat"), alSym("dirfd"), alSym("path"), alSym("lfl"), alSym("mode")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_getrandom",
			[]any{
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("flags"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_pal_getrandom", alSym("buf"), alSym("n")},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_clock_gettime",
			[]any{[]any{alSym("clk"), alSym("i64")}, []any{alSym("ts_i"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("dclk"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("=="), alSym("clk"), 1}, 6, alSym("clk")},
							},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{alSym("call-ext-raw"), "clock_gettime", 0, alSym("dclk"), alSym("ts_i")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("clock_gettime"), alSym("clk"), alSym("ts_i")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_nanosleep",
			[]any{[]any{alSym("req"), alSym("i64")}, []any{alSym("rem"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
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
										[]any{alSym("call-ext-raw"), "nanosleep", 0, alSym("req"), alSym("rem")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("nanosleep"), alSym("req"), alSym("rem")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_futex",
			[]any{
				[]any{alSym("addr"), alSym("i64")},
				[]any{alSym("op"), alSym("i64")},
				[]any{alSym("val"), alSym("i64")},
				[]any{alSym("ts_i"), alSym("i64")},
				[]any{alSym("u2"), alSym("i64")},
				[]any{alSym("v3"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cmd"), alSym("i64"), []any{alSym("and"), alSym("op"), 127}}},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("cmd"), 0}, []any{alSym("=="), alSym("cmd"), 9}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ts_i"), 0},
						[]any{alSym("tailcall"), "rt_pal_futex_wait", alSym("addr"), alSym("val"), -1},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("tp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ts_i")}},
								[]any{alSym("sec"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("tp"), 0}},
								[]any{alSym("nsec"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("tp"), 8}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<"), alSym("sec"), 0},
									[]any{alSym("<"), alSym("nsec"), 0},
									[]any{alSym(">="), alSym("nsec"), 1000000000},
								},
								[]any{alSym("ret"), -22},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ns"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym(">"), alSym("sec"), 9223372036},
												[]any{
													alSym("and"),
													[]any{alSym("=="), alSym("sec"), 9223372036},
													[]any{alSym(">"), alSym("nsec"), 854775807},
												},
											},
											9223372036854775807,
											[]any{alSym("+"), []any{alSym("*"), alSym("sec"), 1000000000}, alSym("nsec")},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("cmd"), 9},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("now_ts"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 16}}},
											[]any{
												alSym("crc"),
												alSym("i64"),
												[]any{
													alSym("call"),
													"rt_pal_sys_clock_gettime",
													[]any{alSym("if"), []any{alSym("!="), []any{alSym("and"), alSym("op"), 256}, 0}, 0, 1},
													alSym("now_ts"),
												},
											},
										},
										[]any{alSym("if"), []any{alSym("<"), alSym("crc"), 0}, []any{alSym("ret"), alSym("crc")}},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("now"),
													alSym("i64"),
													[]any{
														alSym("+"),
														[]any{
															alSym("*"),
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("now_ts")}, 0},
															1000000000,
														},
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("now_ts")}, 8},
													},
												},
											},
											[]any{
												alSym("set!"),
												alSym("ns"),
												[]any{
													alSym("if"),
													[]any{alSym(">"), alSym("ns"), alSym("now")},
													[]any{alSym("-"), alSym("ns"), alSym("now")},
													0,
												},
											},
										},
									},
								},
								[]any{alSym("tailcall"), "rt_pal_futex_wait", alSym("addr"), alSym("val"), alSym("ns")},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("cmd"), 1}, []any{alSym("=="), alSym("cmd"), 10}},
					[]any{alSym("tailcall"), "rt_pal_futex_wake", alSym("addr"), alSym("val")},
				},
				[]any{alSym("ret"), -38},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_fcntl",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("cmd"), alSym("i64")},
				[]any{alSym("arg"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("dcmd"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("cmd"), 1030},
									67,
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("=="), alSym("cmd"), 0}, []any{alSym("=="), alSym("cmd"), 1}},
										alSym("cmd"),
										-1,
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("dcmd"), 0},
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
												[]any{alSym("call-ext-raw"), "fcntl", 2, alSym("fd"), alSym("dcmd"), alSym("arg")},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("rc"), 0},
									[]any{alSym("tailcall"), "rt_pal_neg_errno"},
								},
								[]any{alSym("ret"), alSym("rc")},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("cmd"), 2},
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
											[]any{alSym("call-ext-raw"), "fcntl", 2, alSym("fd"), 2, []any{alSym("and"), alSym("arg"), 1}},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("rc"), 0},
								[]any{alSym("tailcall"), "rt_pal_neg_errno"},
							},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("cmd"), 3}, []any{alSym("=="), alSym("cmd"), 4}},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("fl"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("trunc"), alSym("i32"), []any{alSym("call-ext-raw"), "fcntl", 2, alSym("fd"), 3}},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("fl"), 0},
								[]any{alSym("tailcall"), "rt_pal_neg_errno"},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("cmd"), 3},
								[]any{
									alSym("ret"),
									[]any{
										alSym("or"),
										[]any{alSym("and"), alSym("fl"), 3},
										[]any{
											alSym("or"),
											[]any{alSym("if"), []any{alSym("!="), []any{alSym("and"), alSym("fl"), 4}, 0}, 2048, 0},
											[]any{alSym("if"), []any{alSym("!="), []any{alSym("and"), alSym("fl"), 8}, 0}, 1024, 0},
										},
									},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("nfl"),
										alSym("i64"),
										[]any{
											alSym("or"),
											[]any{alSym("and"), alSym("fl"), -13},
											[]any{
												alSym("or"),
												[]any{alSym("if"), []any{alSym("!="), []any{alSym("and"), alSym("arg"), 2048}, 0}, 4, 0},
												[]any{alSym("if"), []any{alSym("!="), []any{alSym("and"), alSym("arg"), 1024}, 0}, 8, 0},
											},
										},
									},
									[]any{
										alSym("rc"),
										alSym("i64"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("call-ext-raw"), "fcntl", 2, alSym("fd"), 4, alSym("nfl")},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("rc"), 0},
									[]any{alSym("tailcall"), "rt_pal_neg_errno"},
								},
								[]any{alSym("ret"), 0},
							},
						},
					},
					[]any{alSym("ret"), -22},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{alSym("sys"), alSym("fcntl"), alSym("fd"), alSym("cmd"), alSym("arg")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_accept4",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("addr"), alSym("i64")},
				[]any{alSym("addrlen"), alSym("i64")},
				[]any{alSym("flags"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("tailcall"),
				"rt_pal_accept",
				alSym("fd"),
				alSym("addr"),
				alSym("addrlen"),
				alSym("flags"),
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_ppoll",
			[]any{
				[]any{alSym("fds"), alSym("i64")},
				[]any{alSym("nfds"), alSym("i64")},
				[]any{alSym("ts_i"), alSym("i64")},
				[]any{alSym("sm"), alSym("i64")},
				[]any{alSym("ssz"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("ts_i"), 0},
				[]any{alSym("tailcall"), "rt_pal_poll", alSym("fds"), alSym("nfds"), -1},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("tp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ts_i")}},
						[]any{
							alSym("ms"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{alSym("*"), []any{alSym("load"), alSym("i64"), alSym("tp"), 0}, 1000},
								[]any{alSym("sdiv"), []any{alSym("load"), alSym("i64"), alSym("tp"), 8}, 1000000},
							},
						},
					},
					[]any{alSym("tailcall"), "rt_pal_poll", alSym("fds"), alSym("nfds"), alSym("ms")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_pipe2",
			[]any{[]any{alSym("fds"), alSym("i64")}, []any{alSym("flags"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{alSym("trunc"), alSym("i32"), []any{alSym("call-ext-raw"), "pipe", 0, alSym("fds")}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("rfd"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("fds")}, 0},
									},
								},
								[]any{
									alSym("wfd"),
									alSym("i64"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("fds")}, 4},
									},
								},
								[]any{alSym("err"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("flags"), 524288}, 0},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("err"), []any{alSym("call"), "rt_pal_fcntl_cloexec", alSym("rfd")}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("err"), 0},
										[]any{alSym("set!"), alSym("err"), []any{alSym("call"), "rt_pal_fcntl_cloexec", alSym("wfd")}},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("err"), 0},
									[]any{alSym("!="), []any{alSym("and"), alSym("flags"), 2048}, 0},
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("set!"),
										alSym("err"),
										[]any{alSym("call"), "rt_pal_fcntl_nonblock", alSym("rfd"), 1},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("err"), 0},
										[]any{
											alSym("set!"),
											alSym("err"),
											[]any{alSym("call"), "rt_pal_fcntl_nonblock", alSym("wfd"), 1},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("err"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_pal_close", alSym("rfd")},
									[]any{alSym("call-void"), "rt_pal_close", alSym("wfd")},
									[]any{alSym("ret"), alSym("err")},
								},
							},
							[]any{alSym("ret"), 0},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("pipe2"), alSym("fds"), alSym("flags")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_mkdirat",
			[]any{
				[]any{alSym("dirfd"), alSym("i64")},
				[]any{alSym("path"), alSym("i64")},
				[]any{alSym("mode"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_pal_mkdir", alSym("path"), alSym("mode")},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_unlinkat",
			[]any{
				[]any{alSym("dirfd"), alSym("i64")},
				[]any{alSym("path"), alSym("i64")},
				[]any{alSym("flags"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("dfd"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("=="), alSym("dirfd"), -100}, -2, alSym("dirfd")},
							},
							[]any{
								alSym("dfl"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("!="), []any{alSym("and"), alSym("flags"), 512}, 0}, 128, 0},
							},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{alSym("call-ext-raw"), "unlinkat", 0, alSym("dfd"), alSym("path"), alSym("dfl")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{alSym("sys"), alSym("unlinkat"), alSym("dirfd"), alSym("path"), alSym("flags")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_renameat",
			[]any{
				[]any{alSym("d1"), alSym("i64")},
				[]any{alSym("src"), alSym("i64")},
				[]any{alSym("d2"), alSym("i64")},
				[]any{alSym("dst"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_pal_rename", alSym("src"), alSym("dst")},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_readlinkat",
			[]any{
				[]any{alSym("dirfd"), alSym("i64")},
				[]any{alSym("path"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("buflen"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_pal_readlink", alSym("path"), alSym("buf"), alSym("buflen")},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_fchmod",
			[]any{[]any{alSym("fd"), alSym("i64")}, []any{alSym("mode"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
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
										[]any{alSym("call-ext-raw"), "fchmod", 0, alSym("fd"), alSym("mode")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("fchmod"), alSym("fd"), alSym("mode")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_fchmodat",
			[]any{
				[]any{alSym("dirfd"), alSym("i64")},
				[]any{alSym("path"), alSym("i64")},
				[]any{alSym("mode"), alSym("i64")},
				[]any{alSym("flags"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_pal_chmod", alSym("path"), alSym("mode")},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_wait4",
			[]any{
				[]any{alSym("pid"), alSym("i64")},
				[]any{alSym("st_ptr"), alSym("i64")},
				[]any{alSym("opts"), alSym("i64")},
				[]any{alSym("ru"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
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
										[]any{alSym("call-ext-raw"), "waitpid", 0, alSym("pid"), alSym("st_ptr"), alSym("opts")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym(">"), alSym("rc"), 0}, []any{alSym("!="), alSym("st_ptr"), 0}},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("ws"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i32"), []any{alSym("i64->ptr"), alSym("st_ptr")}, 0},
										},
									},
									[]any{alSym("lo"), alSym("i64"), []any{alSym("and"), alSym("ws"), 127}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("lo"), 127},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("ls"),
												alSym("i64"),
												[]any{
													alSym("call"),
													"rt_pal_unmap_sig",
													[]any{alSym("and"), []any{alSym("shr"), alSym("ws"), 8}, 255},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("ls"), 0},
											[]any{
												alSym("store"),
												alSym("i32"),
												[]any{alSym("i64->ptr"), alSym("st_ptr")},
												0,
												[]any{
													alSym("trunc"),
													alSym("i32"),
													[]any{
														alSym("or"),
														[]any{alSym("and"), alSym("ws"), -65281},
														[]any{alSym("shl"), alSym("ls"), 8},
													},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("lo"), 0},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("ls"), alSym("i64"), []any{alSym("call"), "rt_pal_unmap_sig", alSym("lo")}}},
											[]any{
												alSym("if"),
												[]any{alSym(">"), alSym("ls"), 0},
												[]any{
													alSym("store"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), alSym("st_ptr")},
													0,
													[]any{
														alSym("trunc"),
														alSym("i32"),
														[]any{alSym("or"), []any{alSym("and"), alSym("ws"), -128}, alSym("ls")},
													},
												},
											},
										},
									},
								},
							},
						},
						[]any{alSym("ret"), alSym("rc")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{alSym("sys"), alSym("wait4"), alSym("pid"), alSym("st_ptr"), alSym("opts"), alSym("ru")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_waitid_exited_nowait",
			[]any{[]any{alSym("pid"), alSym("i64")}, []any{alSym("si"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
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
										[]any{alSym("call-ext-raw"), "waitid", 0, 1, alSym("pid"), alSym("si"), 36},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), -38}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_waitid_exited_nowait_nohang",
			[]any{[]any{alSym("pid"), alSym("i64")}, []any{alSym("si"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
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
										[]any{alSym("call-ext-raw"), "waitid", 0, 1, alSym("pid"), alSym("si"), 37},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), -38}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_kill",
			[]any{[]any{alSym("pid"), alSym("i64")}, []any{alSym("sig"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("dsig"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sig"), 0},
									0,
									[]any{alSym("call"), "rt_pal_map_sig", alSym("sig")},
								},
							},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("dsig"), 0}, []any{alSym("ret"), -22}},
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
											[]any{alSym("call-ext-raw"), "kill", 0, alSym("pid"), alSym("dsig")},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("rc"), 0},
								[]any{alSym("tailcall"), "rt_pal_neg_errno"},
							},
							[]any{alSym("ret"), 0},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("kill"), alSym("pid"), alSym("sig")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_dup3",
			[]any{
				[]any{alSym("oldfd"), alSym("i64")},
				[]any{alSym("newfd"), alSym("i64")},
				[]any{alSym("flags"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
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
										[]any{alSym("call-ext-raw"), "dup2", 0, alSym("oldfd"), alSym("newfd")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), alSym("rc")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{alSym("sys"), alSym("dup3"), alSym("oldfd"), alSym("newfd"), alSym("flags")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_ioctl",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("req"), alSym("i64")},
				[]any{alSym("arg"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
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
										[]any{alSym("call-ext-raw"), "ioctl", 2, alSym("fd"), alSym("req"), alSym("arg")},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{alSym("ret"), alSym("rc")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{alSym("sys"), alSym("ioctl"), alSym("fd"), alSym("req"), alSym("arg")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_enosys0",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), -38},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_enosys1",
			[]any{[]any{alSym("a0"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), -38},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_enosys2",
			[]any{[]any{alSym("a0"), alSym("i64")}, []any{alSym("a1"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), -38},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_enosys3",
			[]any{
				[]any{alSym("a0"), alSym("i64")},
				[]any{alSym("a1"), alSym("i64")},
				[]any{alSym("a2"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), -38},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_enosys4",
			[]any{
				[]any{alSym("a0"), alSym("i64")},
				[]any{alSym("a1"), alSym("i64")},
				[]any{alSym("a2"), alSym("i64")},
				[]any{alSym("a3"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), -38},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_enosys5",
			[]any{
				[]any{alSym("a0"), alSym("i64")},
				[]any{alSym("a1"), alSym("i64")},
				[]any{alSym("a2"), alSym("i64")},
				[]any{alSym("a3"), alSym("i64")},
				[]any{alSym("a4"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), -38},
		},
		[]any{
			alSym("routine"),
			"rt_pal_map_rlimit_res",
			[]any{[]any{alSym("res"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("res"), 0}, []any{alSym("ret"), 0}},
			[]any{alSym("if"), []any{alSym("=="), alSym("res"), 1}, []any{alSym("ret"), 1}},
			[]any{alSym("if"), []any{alSym("=="), alSym("res"), 2}, []any{alSym("ret"), 2}},
			[]any{alSym("if"), []any{alSym("=="), alSym("res"), 3}, []any{alSym("ret"), 3}},
			[]any{alSym("if"), []any{alSym("=="), alSym("res"), 4}, []any{alSym("ret"), 4}},
			[]any{alSym("if"), []any{alSym("=="), alSym("res"), 5}, []any{alSym("ret"), 5}},
			[]any{alSym("if"), []any{alSym("=="), alSym("res"), 6}, []any{alSym("ret"), 7}},
			[]any{alSym("if"), []any{alSym("=="), alSym("res"), 7}, []any{alSym("ret"), 8}},
			[]any{alSym("if"), []any{alSym("=="), alSym("res"), 8}, []any{alSym("ret"), 6}},
			[]any{alSym("if"), []any{alSym("=="), alSym("res"), 9}, []any{alSym("ret"), 5}},
			[]any{alSym("ret"), -1},
		},
		[]any{
			alSym("routine"),
			"rt_pal_map_sig",
			[]any{[]any{alSym("sig"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("<"), alSym("sig"), 1}, []any{alSym(">"), alSym("sig"), 31}},
				[]any{alSym("ret"), -1},
			},
			[]any{alSym("if"), []any{alSym("=="), alSym("sig"), 7}, []any{alSym("ret"), 10}},
			[]any{alSym("if"), []any{alSym("=="), alSym("sig"), 10}, []any{alSym("ret"), 30}},
			[]any{alSym("if"), []any{alSym("=="), alSym("sig"), 12}, []any{alSym("ret"), 31}},
			[]any{alSym("if"), []any{alSym("=="), alSym("sig"), 16}, []any{alSym("ret"), -1}},
			[]any{alSym("if"), []any{alSym("=="), alSym("sig"), 17}, []any{alSym("ret"), 20}},
			[]any{alSym("if"), []any{alSym("=="), alSym("sig"), 18}, []any{alSym("ret"), 19}},
			[]any{alSym("if"), []any{alSym("=="), alSym("sig"), 19}, []any{alSym("ret"), 17}},
			[]any{alSym("if"), []any{alSym("=="), alSym("sig"), 20}, []any{alSym("ret"), 18}},
			[]any{alSym("if"), []any{alSym("=="), alSym("sig"), 23}, []any{alSym("ret"), 16}},
			[]any{alSym("if"), []any{alSym("=="), alSym("sig"), 29}, []any{alSym("ret"), 23}},
			[]any{alSym("if"), []any{alSym("=="), alSym("sig"), 30}, []any{alSym("ret"), -1}},
			[]any{alSym("if"), []any{alSym("=="), alSym("sig"), 31}, []any{alSym("ret"), 12}},
			[]any{alSym("ret"), alSym("sig")},
		},
		[]any{
			alSym("routine"),
			"rt_pal_unmap_sig",
			[]any{[]any{alSym("dsig"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("<"), alSym("dsig"), 1}, []any{alSym(">"), alSym("dsig"), 31}},
				[]any{alSym("ret"), -1},
			},
			[]any{alSym("if"), []any{alSym("=="), alSym("dsig"), 7}, []any{alSym("ret"), -1}},
			[]any{alSym("if"), []any{alSym("=="), alSym("dsig"), 10}, []any{alSym("ret"), 7}},
			[]any{alSym("if"), []any{alSym("=="), alSym("dsig"), 12}, []any{alSym("ret"), 31}},
			[]any{alSym("if"), []any{alSym("=="), alSym("dsig"), 16}, []any{alSym("ret"), 23}},
			[]any{alSym("if"), []any{alSym("=="), alSym("dsig"), 17}, []any{alSym("ret"), 19}},
			[]any{alSym("if"), []any{alSym("=="), alSym("dsig"), 18}, []any{alSym("ret"), 20}},
			[]any{alSym("if"), []any{alSym("=="), alSym("dsig"), 19}, []any{alSym("ret"), 18}},
			[]any{alSym("if"), []any{alSym("=="), alSym("dsig"), 20}, []any{alSym("ret"), 17}},
			[]any{alSym("if"), []any{alSym("=="), alSym("dsig"), 23}, []any{alSym("ret"), 29}},
			[]any{alSym("if"), []any{alSym("=="), alSym("dsig"), 29}, []any{alSym("ret"), -1}},
			[]any{alSym("if"), []any{alSym("=="), alSym("dsig"), 30}, []any{alSym("ret"), 10}},
			[]any{alSym("if"), []any{alSym("=="), alSym("dsig"), 31}, []any{alSym("ret"), 12}},
			[]any{alSym("ret"), alSym("dsig")},
		},
		[]any{
			alSym("routine"),
			"rt_pal_xlate_sigmask",
			[]any{[]any{alSym("m"), alSym("i64")}, []any{alSym("dir"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("out"), alSym("i64"), 0}, []any{alSym("n"), alSym("i64"), 1}},
				[]any{
					alSym("while"),
					[]any{alSym("<="), alSym("n"), 31},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), alSym("m"), []any{alSym("shl"), 1, []any{alSym("-"), alSym("n"), 1}}},
							0,
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("t2"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("dir"), 0},
										[]any{alSym("call"), "rt_pal_map_sig", alSym("n")},
										[]any{alSym("call"), "rt_pal_unmap_sig", alSym("n")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("t2"), 0},
								[]any{
									alSym("set!"),
									alSym("out"),
									[]any{alSym("or"), alSym("out"), []any{alSym("shl"), 1, []any{alSym("-"), alSym("t2"), 1}}},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_sigaction",
			[]any{
				[]any{alSym("sig"), alSym("i64")},
				[]any{alSym("act"), alSym("i64")},
				[]any{alSym("oldact"), alSym("i64")},
				[]any{alSym("sigsetsize"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("dsig"), alSym("i64"), []any{alSym("call"), "rt_pal_map_sig", alSym("sig")}}},
						[]any{alSym("if"), []any{alSym("<"), alSym("dsig"), 0}, []any{alSym("ret"), -22}},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("dact_i"), alSym("i64"), 0},
								[]any{alSym("dold_i"), alSym("i64"), 0},
								[]any{alSym("dact_buf"), alSym("ptr"), []any{alSym("alloca"), 16}},
								[]any{alSym("dold_buf"), alSym("ptr"), []any{alSym("alloca"), 16}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("act"), 0},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("ap"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("act")}},
										[]any{alSym("h"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ap"), 0}},
										[]any{alSym("lf"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ap"), 8}},
										[]any{alSym("lm"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ap"), 24}},
										[]any{alSym("df"), alSym("i64"), 0},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("lf"), 1}, 0},
										[]any{alSym("set!"), alSym("df"), []any{alSym("or"), alSym("df"), 8}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("lf"), 2}, 0},
										[]any{alSym("set!"), alSym("df"), []any{alSym("or"), alSym("df"), 32}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("lf"), 4}, 0},
										[]any{alSym("set!"), alSym("df"), []any{alSym("or"), alSym("df"), 64}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("lf"), 134217728}, 0},
										[]any{alSym("set!"), alSym("df"), []any{alSym("or"), alSym("df"), 1}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("lf"), 268435456}, 0},
										[]any{alSym("set!"), alSym("df"), []any{alSym("or"), alSym("df"), 2}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("lf"), 2147483648}, 0},
										[]any{alSym("set!"), alSym("df"), []any{alSym("or"), alSym("df"), 4}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("lf"), 1073741824}, 0},
										[]any{alSym("set!"), alSym("df"), []any{alSym("or"), alSym("df"), 16}},
									},
									[]any{alSym("store"), alSym("i64"), alSym("dact_buf"), 0, alSym("h")},
									[]any{
										alSym("store"),
										alSym("i32"),
										alSym("dact_buf"),
										8,
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{alSym("call"), "rt_pal_xlate_sigmask", alSym("lm"), 0},
										},
									},
									[]any{
										alSym("store"),
										alSym("i32"),
										alSym("dact_buf"),
										12,
										[]any{alSym("trunc"), alSym("i32"), alSym("df")},
									},
									[]any{alSym("set!"), alSym("dact_i"), []any{alSym("ptr->i64"), alSym("dact_buf")}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("oldact"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("memset"), alSym("dold_buf"), []any{alSym("trunc"), alSym("i8"), 0}, 16},
									[]any{alSym("set!"), alSym("dold_i"), []any{alSym("ptr->i64"), alSym("dold_buf")}},
								},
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
												[]any{alSym("call-ext-raw"), "sigaction", 0, alSym("dsig"), alSym("dact_i"), alSym("dold_i")},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("rc"), 0},
									[]any{alSym("tailcall"), "rt_pal_neg_errno"},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("oldact"), 0},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("oldact")}},
											[]any{
												alSym("df"),
												alSym("i64"),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("dold_buf"), 12}},
											},
											[]any{alSym("lf"), alSym("i64"), 0},
										},
										[]any{alSym("memset"), alSym("op"), []any{alSym("trunc"), alSym("i8"), 0}, 32},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("op"),
											0,
											[]any{alSym("load"), alSym("i64"), alSym("dold_buf"), 0},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), alSym("df"), 8}, 0},
											[]any{alSym("set!"), alSym("lf"), []any{alSym("or"), alSym("lf"), 1}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), alSym("df"), 32}, 0},
											[]any{alSym("set!"), alSym("lf"), []any{alSym("or"), alSym("lf"), 2}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), alSym("df"), 64}, 0},
											[]any{alSym("set!"), alSym("lf"), []any{alSym("or"), alSym("lf"), 4}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), alSym("df"), 1}, 0},
											[]any{alSym("set!"), alSym("lf"), []any{alSym("or"), alSym("lf"), 134217728}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), alSym("df"), 2}, 0},
											[]any{alSym("set!"), alSym("lf"), []any{alSym("or"), alSym("lf"), 268435456}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), alSym("df"), 4}, 0},
											[]any{alSym("set!"), alSym("lf"), []any{alSym("or"), alSym("lf"), 2147483648}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("and"), alSym("df"), 16}, 0},
											[]any{alSym("set!"), alSym("lf"), []any{alSym("or"), alSym("lf"), 1073741824}},
										},
										[]any{alSym("store"), alSym("i64"), alSym("op"), 8, alSym("lf")},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("op"),
											24,
											[]any{
												alSym("call"),
												"rt_pal_xlate_sigmask",
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("dold_buf"), 8}},
												1,
											},
										},
									},
								},
								[]any{alSym("ret"), 0},
							},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{
							alSym("sys"),
							alSym("rt_sigaction"),
							alSym("sig"),
							alSym("act"),
							alSym("oldact"),
							alSym("sigsetsize"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_getrlimit",
			[]any{[]any{alSym("res"), alSym("i64")}, []any{alSym("rlim"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("dres"), alSym("i64"), []any{alSym("call"), "rt_pal_map_rlimit_res", alSym("res")}}},
						[]any{alSym("if"), []any{alSym("<"), alSym("dres"), 0}, []any{alSym("ret"), -22}},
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
											[]any{alSym("call-ext-raw"), "getrlimit", 0, alSym("dres"), alSym("rlim")},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("rc"), 0},
								[]any{alSym("tailcall"), "rt_pal_neg_errno"},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("rp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("rlim")}},
									[]any{alSym("cur"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("rp"), 0}},
									[]any{alSym("mx"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("rp"), 8}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("cur"), 9223372036854775807},
									[]any{alSym("store"), alSym("i64"), alSym("rp"), 0, -1},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("mx"), 9223372036854775807},
									[]any{alSym("store"), alSym("i64"), alSym("rp"), 8, -1},
								},
							},
							[]any{alSym("ret"), 0},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("getrlimit"), alSym("res"), alSym("rlim")}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_prlimit64",
			[]any{
				[]any{alSym("pid"), alSym("i64")},
				[]any{alSym("res"), alSym("i64")},
				[]any{alSym("newlim"), alSym("i64")},
				[]any{alSym("oldlim"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{alSym("if"), []any{alSym("!="), alSym("pid"), 0}, []any{alSym("ret"), -38}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("dres"), alSym("i64"), []any{alSym("call"), "rt_pal_map_rlimit_res", alSym("res")}}},
						[]any{alSym("if"), []any{alSym("<"), alSym("dres"), 0}, []any{alSym("ret"), -22}},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("oldlim"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("rc1"),
										alSym("i64"),
										[]any{alSym("call"), "rt_pal_sys_getrlimit", alSym("res"), alSym("oldlim")},
									},
								},
								[]any{alSym("if"), []any{alSym("<"), alSym("rc1"), 0}, []any{alSym("ret"), alSym("rc1")}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("newlim"), 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("np"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("newlim")}},
									[]any{alSym("dnew"), alSym("ptr"), []any{alSym("alloca"), 16}},
									[]any{alSym("cur"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("np"), 0}},
									[]any{alSym("mx"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("np"), 8}},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("dnew"),
									0,
									[]any{alSym("if"), []any{alSym("=="), alSym("cur"), -1}, 9223372036854775807, alSym("cur")},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("dnew"),
									8,
									[]any{alSym("if"), []any{alSym("=="), alSym("mx"), -1}, 9223372036854775807, alSym("mx")},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rc2"),
											alSym("i64"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{
													alSym("trunc"),
													alSym("i32"),
													[]any{
														alSym("call-ext-raw"),
														"setrlimit",
														0,
														alSym("dres"),
														[]any{alSym("ptr->i64"), alSym("dnew")},
													},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("rc2"), 0},
										[]any{alSym("tailcall"), "rt_pal_neg_errno"},
									},
								},
							},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{
							alSym("sys"),
							alSym("prlimit64"),
							alSym("pid"),
							alSym("res"),
							alSym("newlim"),
							alSym("oldlim"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_fstatat",
			[]any{
				[]any{alSym("dirfd"), alSym("i64")},
				[]any{alSym("path"), alSym("i64")},
				[]any{alSym("out_buf"), alSym("i64")},
				[]any{alSym("flags"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("ddirfd"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("=="), alSym("dirfd"), -100}, -2, alSym("dirfd")},
							},
							[]any{
								alSym("dflags"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("!="), []any{alSym("and"), alSym("flags"), 256}, 0}, 32, 0},
							},
							[]any{alSym("sb"), alSym("ptr"), []any{alSym("alloca"), 160}},
							[]any{alSym("sb_i"), alSym("i64"), []any{alSym("ptr->i64"), alSym("sb")}},
							[]any{
								alSym("use_fstat"),
								alSym("b1"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), []any{alSym("and"), alSym("flags"), 4096}, 0},
									[]any{
										alSym("or"),
										[]any{alSym("=="), alSym("path"), 0},
										[]any{
											alSym("=="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("path")}, 0},
											},
											0,
										},
									},
								},
							},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("if"),
									alSym("use_fstat"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{alSym("call-ext-raw"), "fstat", 0, alSym("ddirfd"), alSym("sb_i")},
										},
									},
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{
												alSym("call-ext-raw"),
												"fstatat",
												0,
												alSym("ddirfd"),
												alSym("path"),
												alSym("sb_i"),
												alSym("dflags"),
											},
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("out"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("out_buf")}}},
							[]any{alSym("memset"), alSym("out"), []any{alSym("trunc"), alSym("i8"), 0}, 128},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								0,
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("sb"), 0}},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								8,
								[]any{alSym("load"), alSym("i64"), alSym("sb"), 8},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("out"),
								16,
								[]any{alSym("zext"), alSym("i32"), []any{alSym("load"), alSym("i16"), alSym("sb"), 4}},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("out"),
								20,
								[]any{alSym("zext"), alSym("i32"), []any{alSym("load"), alSym("i16"), alSym("sb"), 6}},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("out"),
								24,
								[]any{alSym("load"), alSym("i32"), alSym("sb"), 16},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("out"),
								28,
								[]any{alSym("load"), alSym("i32"), alSym("sb"), 20},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								48,
								[]any{alSym("load"), alSym("i64"), alSym("sb"), 96},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								72,
								[]any{alSym("load"), alSym("i64"), alSym("sb"), 32},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								80,
								[]any{alSym("load"), alSym("i64"), alSym("sb"), 40},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								88,
								[]any{alSym("load"), alSym("i64"), alSym("sb"), 48},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								96,
								[]any{alSym("load"), alSym("i64"), alSym("sb"), 56},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								104,
								[]any{alSym("load"), alSym("i64"), alSym("sb"), 64},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								112,
								[]any{alSym("load"), alSym("i64"), alSym("sb"), 72},
							},
							[]any{alSym("ret"), 0},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{
							alSym("sys"),
							alSym("newfstatat"),
							alSym("dirfd"),
							alSym("path"),
							alSym("out_buf"),
							alSym("flags"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_sys_statx",
			[]any{
				[]any{alSym("dirfd"), alSym("i64")},
				[]any{alSym("path"), alSym("i64")},
				[]any{alSym("flags"), alSym("i64")},
				[]any{alSym("mask"), alSym("i64")},
				[]any{alSym("out_buf"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("apple"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("ddirfd"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("=="), alSym("dirfd"), -100}, -2, alSym("dirfd")},
							},
							[]any{
								alSym("dflags"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("!="), []any{alSym("and"), alSym("flags"), 256}, 0}, 32, 0},
							},
							[]any{alSym("sb"), alSym("ptr"), []any{alSym("alloca"), 160}},
							[]any{alSym("sb_i"), alSym("i64"), []any{alSym("ptr->i64"), alSym("sb")}},
							[]any{
								alSym("use_fstat"),
								alSym("b1"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), []any{alSym("and"), alSym("flags"), 4096}, 0},
									[]any{
										alSym("or"),
										[]any{alSym("=="), alSym("path"), 0},
										[]any{
											alSym("=="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("path")}, 0},
											},
											0,
										},
									},
								},
							},
							[]any{
								alSym("rc"),
								alSym("i64"),
								[]any{
									alSym("if"),
									alSym("use_fstat"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{alSym("call-ext-raw"), "fstat", 0, alSym("ddirfd"), alSym("sb_i")},
										},
									},
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{
											alSym("trunc"),
											alSym("i32"),
											[]any{
												alSym("call-ext-raw"),
												"fstatat",
												0,
												alSym("ddirfd"),
												alSym("path"),
												alSym("sb_i"),
												alSym("dflags"),
											},
										},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("rc"), 0},
							[]any{alSym("tailcall"), "rt_pal_neg_errno"},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("out"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("out_buf")}},
								[]any{
									alSym("sdev"),
									alSym("i64"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("sb"), 0}},
								},
							},
							[]any{alSym("memset"), alSym("out"), []any{alSym("trunc"), alSym("i8"), 0}, 256},
							[]any{alSym("store"), alSym("i32"), alSym("out"), 0, []any{alSym("trunc"), alSym("i32"), 2047}},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("out"),
								16,
								[]any{alSym("zext"), alSym("i32"), []any{alSym("load"), alSym("i16"), alSym("sb"), 6}},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("out"),
								20,
								[]any{alSym("load"), alSym("i32"), alSym("sb"), 16},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("out"),
								24,
								[]any{alSym("load"), alSym("i32"), alSym("sb"), 20},
							},
							[]any{
								alSym("store"),
								alSym("i16"),
								alSym("out"),
								28,
								[]any{alSym("load"), alSym("i16"), alSym("sb"), 4},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								32,
								[]any{alSym("load"), alSym("i64"), alSym("sb"), 8},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								40,
								[]any{alSym("load"), alSym("i64"), alSym("sb"), 96},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								64,
								[]any{alSym("load"), alSym("i64"), alSym("sb"), 32},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("out"),
								72,
								[]any{alSym("trunc"), alSym("i32"), []any{alSym("load"), alSym("i64"), alSym("sb"), 40}},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								80,
								[]any{alSym("load"), alSym("i64"), alSym("sb"), 80},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("out"),
								88,
								[]any{alSym("trunc"), alSym("i32"), []any{alSym("load"), alSym("i64"), alSym("sb"), 88}},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								96,
								[]any{alSym("load"), alSym("i64"), alSym("sb"), 64},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("out"),
								104,
								[]any{alSym("trunc"), alSym("i32"), []any{alSym("load"), alSym("i64"), alSym("sb"), 72}},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("out"),
								112,
								[]any{alSym("load"), alSym("i64"), alSym("sb"), 48},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("out"),
								120,
								[]any{alSym("trunc"), alSym("i32"), []any{alSym("load"), alSym("i64"), alSym("sb"), 56}},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("out"),
								136,
								[]any{
									alSym("trunc"),
									alSym("i32"),
									[]any{alSym("and"), []any{alSym("shr"), alSym("sdev"), 24}, 255},
								},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("out"),
								140,
								[]any{alSym("trunc"), alSym("i32"), []any{alSym("and"), alSym("sdev"), 16777215}},
							},
							[]any{alSym("ret"), 0},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{
							alSym("sys"),
							alSym("statx"),
							alSym("dirfd"),
							alSym("path"),
							alSym("flags"),
							alSym("mask"),
							alSym("out_buf"),
						},
					},
				},
			},
		},
	}
}

// Return FFI value marshaling, cleanup unwind, error buffer, and foreign-memory builtins (§3.2). Every builtin that
// reads, writes, copies, allocates or frees foreign memory (and the raw-pointer sys-fd-*-ptr ones) starts with the
// Tier-1 gate (sandbox == 2 tail-calls rt_ffi_sb_cap_val): a host closure handed to a sandbox reaches these entries
// past every static check. So do the c-str marshalers (rt_ffi_val_to_cstr_buf, rt_ffi_cstr_to_val), behind the gate
// air-lower emits ahead of every extern-c call and ffi-callback address. ffi-ptr-add, ffi-null-ptr, ffi-ptr-null?
// and the scalar marshalers only compute, compare or convert integers and floats.
func xaAirRtPalFfiRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_ffi_sb_cap_val",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_sb_cap_err"},
			[]any{alSym("ret"), []any{nil}},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_sb_cap_i64",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("call-void"), "rt_sb_cap_err"},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_trap_msg",
			[]any{[]any{alSym("msg"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_fatal_str", alSym("msg")},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_i64_to_val",
			[]any{[]any{alSym("x"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_i64_to_val", alSym("x")},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_u64_to_val",
			[]any{[]any{alSym("x"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_u64_to_val", alSym("x")},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_val_to_i64",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_val_to_raw_i64", alSym("v")},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_val_to_u64",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("sar"), alSym("w"), 3}}},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("n"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_int_ovf"}},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{alSym("ret"), alSym("n")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("tg"), 6},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_num"}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("w"), 6}},
						[]any{
							alSym("sign"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
						},
						[]any{
							alSym("nl"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("sign"), 0}, []any{alSym("u>"), alSym("nl"), 2}},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_int_ovf"}},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("u"), alSym("i64"), 0}},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("nl"), 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("lp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), 24}}}},
								[]any{
									alSym("set!"),
									alSym("u"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("lp"), 0}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("nl"), 2},
									[]any{
										alSym("set!"),
										alSym("u"),
										[]any{
											alSym("or"),
											alSym("u"),
											[]any{
												alSym("shl"),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("lp"), 4}},
												32,
											},
										},
									},
								},
							},
						},
						[]any{alSym("ret"), alSym("u")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_val_to_i32",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("x"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("x"), -2147483648},
						[]any{alSym(">"), alSym("x"), 2147483647},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_int_ovf"}},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{alSym("ret"), alSym("x")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_val_to_u32",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("x"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("x"), 4294967295},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_int_ovf"}},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{alSym("ret"), alSym("x")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_val_to_f64",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_f64_unbox", alSym("v")},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_val_to_f32",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("f32")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("d"), alSym("f64"), []any{alSym("call"), "rt_f64_unbox", alSym("v")}}},
				[]any{alSym("ret"), []any{alSym("f64->f32"), alSym("d")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_val_to_bool",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("val->i64"), alSym("v")}, 7},
				[]any{alSym("ret"), 0},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_box_f64",
			[]any{[]any{alSym("x"), alSym("f64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_f64_box", alSym("x")},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_bool_to_val",
			[]any{[]any{alSym("b"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("b"), 0},
				[]any{alSym("ret"), []any{nil}},
				[]any{
					alSym("ret"),
					[]any{
						alSym("load"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_val_t"}},
						0,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_cstr_to_val",
			[]any{[]any{alSym("p"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("tailcall"), "rt_ffi_sb_cap_val"},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("p"), 0},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
					[]any{alSym("ret"), []any{nil}},
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("n"), alSym("i64"), 0}, []any{alSym("found"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("n"), 16777216},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), alSym("n")}},
									0,
								},
							},
							0,
						},
						[]any{alSym("progn"), []any{alSym("set!"), alSym("found"), 1}, []any{alSym("break")}},
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("found"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_cstr_term"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("n")}},
						[]any{
							alSym("dst"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}, 16},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 0},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("dst")},
							[]any{alSym("i64->ptr"), alSym("p")},
							alSym("n"),
						},
					},
					[]any{alSym("ret"), alSym("s")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_val_to_cstr_buf",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("tailcall"), "rt_ffi_sb_cap_i64"},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 2},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_str"}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("w"), 2}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
						},
						[]any{alSym("src"), alSym("i64"), []any{alSym("+"), alSym("obj"), 16}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>"), alSym("slen"), 268435456},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("u<="), []any{alSym("+"), alSym("i"), 8}, alSym("slen")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("x"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("src"), alSym("i")}},
										0,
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
											alSym("and"),
											[]any{alSym("-"), alSym("x"), 72340172838076673},
											[]any{alSym("xor"), alSym("x"), -1},
										},
										-9187201950435737472,
									},
									0,
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_cstr_nul"}},
									[]any{alSym("ret"), 0},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("src"), alSym("i")}},
										0,
									},
								},
								0,
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_cstr_nul"}},
								[]any{alSym("ret"), 0},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u<"), alSym("slen"), 1024},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
								[]any{
									alSym("top"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 70080}},
										0,
									},
								},
								[]any{
									alSym("need"),
									alSym("i64"),
									[]any{alSym("and"), []any{alSym("+"), alSym("slen"), 32}, -16},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">="), alSym("top"), 0},
									[]any{alSym("u<="), []any{alSym("+"), alSym("top"), alSym("need")}, 2048},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("node"),
											alSym("i64"),
											[]any{alSym("+"), []any{alSym("+"), alSym("tc"), 70144}, alSym("top")},
										},
									},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("node")},
										0,
										[]any{alSym("tc-load"), alSym("ffi-cleanup-top")},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("node")}, 8, 0},
									[]any{alSym("tc-store"), alSym("ffi-cleanup-top"), alSym("node")},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 70080}},
										0,
										[]any{alSym("+"), alSym("top"), alSym("need")},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("slen"), 0},
										[]any{
											alSym("memcpy"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("node"), 16}},
											[]any{alSym("i64->ptr"), alSym("src")},
											alSym("slen"),
										},
									},
									[]any{
										alSym("store"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("node"), 16}, alSym("slen")}},
										0,
										[]any{alSym("trunc"), alSym("i8"), 0},
									},
									[]any{alSym("ret"), []any{alSym("+"), alSym("node"), 16}},
								},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("tot"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), alSym("slen"), 17}, 4095}, -4096},
							},
							[]any{alSym("m"), alSym("i64"), []any{alSym("call"), "rt_pal_mmap_anon", alSym("tot")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), 0}},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("prev"), alSym("i64"), []any{alSym("tc-load"), alSym("ffi-cleanup-top")}}},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 0, alSym("prev")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("m")}, 8, alSym("tot")},
							[]any{alSym("tc-store"), alSym("ffi-cleanup-top"), alSym("m")},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("slen"), 0},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("m"), 16}},
								[]any{alSym("i64->ptr"), alSym("src")},
								alSym("slen"),
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("m"), 16}, alSym("slen")}},
							0,
							[]any{alSym("trunc"), alSym("i8"), 0},
						},
						[]any{alSym("ret"), []any{alSym("+"), alSym("m"), 16}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_cleanup_free_node",
			[]any{[]any{alSym("node"), alSym("i64")}, []any{alSym("sz"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sz"), 0},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 70080}},
						0,
						[]any{alSym("-"), alSym("node"), []any{alSym("+"), alSym("tc"), 70144}},
					},
					[]any{alSym("ret")},
				},
			},
			[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("node"), alSym("sz")},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_cleanup_pop_one",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur"), alSym("i64"), []any{alSym("tc-load"), alSym("ffi-cleanup-top")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("cur"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("prev"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
							},
							[]any{
								alSym("sz"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
							},
						},
						[]any{alSym("tc-store"), alSym("ffi-cleanup-top"), alSym("prev")},
						[]any{alSym("call-void"), "rt_ffi_cleanup_free_node", alSym("cur"), alSym("sz")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_cleanup_unwind",
			[]any{[]any{alSym("target_top"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur"), alSym("i64"), []any{alSym("tc-load"), alSym("ffi-cleanup-top")}}},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("cur"), 0},
						[]any{alSym("!="), alSym("cur"), alSym("target_top")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("prev"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
							},
							[]any{
								alSym("sz"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
							},
						},
						[]any{alSym("tc-store"), alSym("ffi-cleanup-top"), alSym("prev")},
						[]any{alSym("call-void"), "rt_ffi_cleanup_free_node", alSym("cur"), alSym("sz")},
						[]any{alSym("set!"), alSym("cur"), alSym("prev")},
					},
				},
				[]any{alSym("tc-store"), alSym("ffi-cleanup-top"), alSym("target_top")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_lib_err_active_add",
			[]any{[]any{alSym("delta"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{
				alSym("impl"),
				[]any{alSym("static"), []any{alSym("ret")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("xadd"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_err_active"}},
						0,
						alSym("delta"),
					},
					[]any{alSym("ret")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_set_last_err",
			[]any{[]any{alSym("msg_ptr"), alSym("i64")}, []any{alSym("msg_len"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{alSym("dst"), alSym("i64"), []any{alSym("+"), alSym("tc"), 65536}},
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("msg_len"), 0},
							0,
							[]any{alSym("if"), []any{alSym(">"), alSym("msg_len"), 1023}, 1023, alSym("msg_len")},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("and"), []any{alSym("!="), alSym("msg_ptr"), 0}, []any{alSym(">"), alSym("n"), 0}},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("dst")},
						[]any{alSym("i64->ptr"), alSym("msg_ptr")},
						alSym("n"),
					},
				},
				[]any{
					alSym("store"),
					alSym("i8"),
					[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("dst"), alSym("n")}},
					0,
					[]any{alSym("trunc"), alSym("i8"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("ffi-last-err")}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("tc-store"), alSym("ffi-last-err"), 1},
						[]any{alSym("call-void"), "rt_lib_err_active_add", 1},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_clear_last_err",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("tc-load"), alSym("ffi-last-err")}, 0},
				[]any{
					alSym("progn"),
					[]any{alSym("tc-store"), alSym("ffi-last-err"), 0},
					[]any{alSym("call-void"), "rt_lib_err_active_add", -1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_set_last_err_val",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 2},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("w"), 2}},
							[]any{
								alSym("slen"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_ffi_set_last_err",
							[]any{alSym("+"), alSym("obj"), 16},
							alSym("slen"),
						},
						[]any{alSym("ret")},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("fb"),
							alSym("i64"),
							[]any{alSym("-"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_ffi_generic_err"}}, 2},
						},
						[]any{
							alSym("fblen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fb")}, 8},
						},
					},
					[]any{
						alSym("call-void"),
						"rt_ffi_set_last_err",
						[]any{alSym("+"), alSym("fb"), 16},
						alSym("fblen"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_ptr_add_raw",
			[]any{[]any{alSym("p"), alSym("i64")}, []any{alSym("off"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("p"), 0},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
					[]any{alSym("ret"), 0},
				},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("res"), alSym("i64"), []any{alSym("+"), alSym("p"), alSym("off")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym(">="), alSym("off"), 0},
						[]any{alSym("u<"), alSym("res"), alSym("p")},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_ptr_ovf"}},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("<"), alSym("off"), 0},
						[]any{alSym("u>"), alSym("res"), alSym("p")},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_ptr_ovf"}},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{alSym("ret"), alSym("res")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_ptr_add",
			[]any{[]any{alSym("pv"), alSym("val")}, []any{alSym("offv"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("pv")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("offv")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("or"), alSym("wp"), alSym("wo")}, 7}, 0},
						[]any{alSym(">"), alSym("wp"), 0},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sum"), alSym("i64"), []any{alSym("+"), alSym("wp"), alSym("wo")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">="), alSym("sum"), 0},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("wo"), 0},
									[]any{alSym(">="), alSym("sum"), alSym("wp")},
									[]any{alSym("<="), alSym("sum"), alSym("wp")},
								},
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), alSym("sum")}},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("off"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("offv")}},
					[]any{
						alSym("res"),
						alSym("i64"),
						[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), alSym("off")},
					},
				},
				[]any{alSym("tailcall"), "rt_ffi_u64_to_val", alSym("res")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_read_bytes",
			[]any{[]any{alSym("pv"), alSym("val")}, []any{alSym("nv"), alSym("val")}},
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
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("nv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("p"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 268435456}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("n"), 0},
					[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), alSym("n")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("totb"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("n")}, 7}, -8},
						},
						[]any{alSym("raw"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("raw")}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 248},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("raw"), 16}},
								[]any{alSym("i64->ptr"), alSym("p")},
								alSym("n"),
							},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("raw"), 5}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_write_bytes",
			[]any{
				[]any{alSym("pv"), alSym("val")},
				[]any{alSym("capv"), alSym("val")},
				[]any{alSym("b"), alSym("val")},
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
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("cap"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("capv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("p"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
						[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 5},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}},
								[]any{
									alSym("hdr"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 248}, 248},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_not_u8v_or_str"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("n"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("<"), alSym("cap"), 0},
										[]any{alSym("u>"), alSym("n"), alSym("cap")},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
										[]any{alSym("ret"), []any{nil}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("n"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), alSym("n")},
										[]any{
											alSym("memcpy"),
											[]any{alSym("i64->ptr"), alSym("p")},
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), 16}},
											alSym("n"),
										},
									},
								},
								[]any{alSym("tailcall"), "rt_ffi_i64_to_val", alSym("n")},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("tg"), 2},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_not_u8v_or_str"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("w"), 2}},
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("cap"), 0},
								[]any{alSym("u>"), alSym("n"), alSym("cap")},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("n"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), alSym("n")},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), alSym("p")},
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), 16}},
									alSym("n"),
								},
							},
						},
						[]any{alSym("tailcall"), "rt_ffi_i64_to_val", alSym("n")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_read_str",
			[]any{[]any{alSym("pv"), alSym("val")}, []any{alSym("nv"), alSym("val")}},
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
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("nv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("p"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 268435456}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("n"), 0},
					[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), alSym("n")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("n")}},
						[]any{
							alSym("dst"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}, 16},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 0},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("dst")},
							[]any{alSym("i64->ptr"), alSym("p")},
							alSym("n"),
						},
					},
					[]any{alSym("ret"), alSym("s")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_read_cstr",
			[]any{[]any{alSym("pv"), alSym("val")}, []any{alSym("maxv"), alSym("val")}},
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
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("max_n"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("maxv")}},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("p"), 0}, []any{alSym("ret"), []any{nil}}},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("max_n"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("lim"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym(">"), alSym("max_n"), 16777216}, 16777216, alSym("max_n")},
						},
						[]any{alSym("n"), alSym("i64"), 0},
						[]any{alSym("found"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("n"), alSym("lim")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("addr"), alSym("i64"), []any{alSym("+"), alSym("p"), alSym("n")}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">"), alSym("n"), 0},
									[]any{alSym("u<"), alSym("addr"), alSym("p")},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_ptr_ovf"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("addr")}, 0},
									},
									0,
								},
								[]any{alSym("progn"), []any{alSym("set!"), alSym("found"), 1}, []any{alSym("break")}},
							},
						},
						[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("found"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_cstr_term"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("n")}},
							[]any{
								alSym("dst"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}, 16},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("n"), 0},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), alSym("dst")},
								[]any{alSym("i64->ptr"), alSym("p")},
								alSym("n"),
							},
						},
						[]any{alSym("ret"), alSym("s")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_read_i64",
			[]any{[]any{alSym("pv"), alSym("val")}, []any{alSym("offv"), alSym("val")}},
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
				[]any{
					[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("pv")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("offv")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("or"), alSym("wp"), alSym("wo")}, 7}, 0},
						[]any{alSym(">"), alSym("wp"), 0},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sum"), alSym("i64"), []any{alSym("+"), alSym("wp"), alSym("wo")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("sum"), 0},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("wo"), 0},
									[]any{alSym(">="), alSym("sum"), alSym("wp")},
									[]any{alSym("<="), alSym("sum"), alSym("wp")},
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("x"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sar"), alSym("sum"), 3}},
											0,
										},
									},
									[]any{alSym("s"), alSym("i64"), []any{alSym("shl"), alSym("x"), 3}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("sar"), alSym("s"), 3}, alSym("x")},
									[]any{alSym("ret"), []any{alSym("i64->val"), alSym("s")}},
								},
								[]any{alSym("tailcall"), "rt_i64_to_val", alSym("x")},
							},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("off"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("offv")}},
					[]any{
						alSym("addr"),
						alSym("i64"),
						[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), alSym("off")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("addr"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("x"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("addr")}, 0},
						},
					},
					[]any{alSym("tailcall"), "rt_ffi_i64_to_val", alSym("x")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_write_i64",
			[]any{
				[]any{alSym("pv"), alSym("val")},
				[]any{alSym("offv"), alSym("val")},
				[]any{alSym("v"), alSym("val")},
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
				alSym("let"),
				[]any{
					[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("pv")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("offv")}},
					[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{alSym("or"), []any{alSym("or"), alSym("wp"), alSym("wo")}, alSym("wv")},
								7,
							},
							0,
						},
						[]any{alSym(">"), alSym("wp"), 0},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sum"), alSym("i64"), []any{alSym("+"), alSym("wp"), alSym("wo")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("sum"), 0},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("wo"), 0},
									[]any{alSym(">="), alSym("sum"), alSym("wp")},
									[]any{alSym("<="), alSym("sum"), alSym("wp")},
								},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sar"), alSym("sum"), 3}},
									0,
									[]any{alSym("sar"), alSym("wv"), 3},
								},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("off"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("offv")}},
					[]any{
						alSym("addr"),
						alSym("i64"),
						[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), alSym("off")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("addr"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("x"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("v")}}},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("addr")}, 0, alSym("x")},
					[]any{alSym("ret"), []any{nil}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_read_f64",
			[]any{[]any{alSym("pv"), alSym("val")}, []any{alSym("offv"), alSym("val")}},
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
				[]any{
					[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("pv")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("offv")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("or"), alSym("wp"), alSym("wo")}, 7}, 0},
						[]any{alSym(">"), alSym("wp"), 0},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sum"), alSym("i64"), []any{alSym("+"), alSym("wp"), alSym("wo")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("sum"), 0},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("wo"), 0},
									[]any{alSym(">="), alSym("sum"), alSym("wp")},
									[]any{alSym("<="), alSym("sum"), alSym("wp")},
								},
							},
							[]any{
								alSym("tailcall"),
								"rt_f64_box",
								[]any{
									alSym("load"),
									alSym("f64"),
									[]any{alSym("i64->ptr"), []any{alSym("sar"), alSym("sum"), 3}},
									0,
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("off"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("offv")}},
					[]any{
						alSym("addr"),
						alSym("i64"),
						[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), alSym("off")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("addr"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("x"),
							alSym("f64"),
							[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("addr")}, 0},
						},
					},
					[]any{alSym("tailcall"), "rt_f64_box", alSym("x")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_write_f64",
			[]any{
				[]any{alSym("pv"), alSym("val")},
				[]any{alSym("offv"), alSym("val")},
				[]any{alSym("v"), alSym("val")},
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
				alSym("let"),
				[]any{
					[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("pv")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("offv")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("or"), alSym("wp"), alSym("wo")}, 7}, 0},
						[]any{alSym(">"), alSym("wp"), 0},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sum"), alSym("i64"), []any{alSym("+"), alSym("wp"), alSym("wo")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("sum"), 0},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("wo"), 0},
									[]any{alSym(">="), alSym("sum"), alSym("wp")},
									[]any{alSym("<="), alSym("sum"), alSym("wp")},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("x"), alSym("f64"), []any{alSym("call"), "rt_f64_unbox", alSym("v")}}},
								[]any{
									alSym("store"),
									alSym("f64"),
									[]any{alSym("i64->ptr"), []any{alSym("sar"), alSym("sum"), 3}},
									0,
									alSym("x"),
								},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("off"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("offv")}},
					[]any{
						alSym("addr"),
						alSym("i64"),
						[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), alSym("off")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("addr"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("x"), alSym("f64"), []any{alSym("call"), "rt_f64_unbox", alSym("v")}}},
					[]any{alSym("store"), alSym("f64"), []any{alSym("i64->ptr"), alSym("addr")}, 0, alSym("x")},
					[]any{alSym("ret"), []any{nil}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_read_u8",
			[]any{[]any{alSym("pv"), alSym("val")}, []any{alSym("offv"), alSym("val")}},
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
				[]any{
					[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("pv")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("offv")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("or"), alSym("wp"), alSym("wo")}, 7}, 0},
						[]any{alSym(">"), alSym("wp"), 0},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sum"), alSym("i64"), []any{alSym("+"), alSym("wp"), alSym("wo")}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("sum"), 0},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("wo"), 0},
									[]any{alSym(">="), alSym("sum"), alSym("wp")},
									[]any{alSym("<="), alSym("sum"), alSym("wp")},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("b"),
										alSym("i8"),
										[]any{
											alSym("load"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), []any{alSym("sar"), alSym("sum"), 3}},
											0,
										},
									},
								},
								[]any{
									alSym("ret"),
									[]any{alSym("i64->val"), []any{alSym("shl"), []any{alSym("zext"), alSym("i64"), alSym("b")}, 3}},
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("off"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("offv")}},
					[]any{
						alSym("addr"),
						alSym("i64"),
						[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), alSym("off")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("addr"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("b"),
							alSym("i8"),
							[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("addr")}, 0},
						},
					},
					[]any{
						alSym("ret"),
						[]any{alSym("i64->val"), []any{alSym("shl"), []any{alSym("zext"), alSym("i64"), alSym("b")}, 3}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_write_u8",
			[]any{
				[]any{alSym("pv"), alSym("val")},
				[]any{alSym("offv"), alSym("val")},
				[]any{alSym("bv"), alSym("val")},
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
				alSym("let"),
				[]any{
					[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("pv")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("offv")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("bv")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{alSym("or"), []any{alSym("or"), alSym("wp"), alSym("wo")}, alSym("wb")},
								7,
							},
							0,
						},
						[]any{alSym(">"), alSym("wp"), 0},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("sum"), alSym("i64"), []any{alSym("+"), alSym("wp"), alSym("wo")}},
							[]any{alSym("bi"), alSym("i64"), []any{alSym("sar"), alSym("wb"), 3}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{
									alSym("and"),
									[]any{alSym(">"), alSym("sum"), 0},
									[]any{
										alSym("if"),
										[]any{alSym(">="), alSym("wo"), 0},
										[]any{alSym(">="), alSym("sum"), alSym("wp")},
										[]any{alSym("<="), alSym("sum"), alSym("wp")},
									},
								},
								[]any{alSym("and"), []any{alSym(">="), alSym("bi"), 0}, []any{alSym("<="), alSym("bi"), 255}},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), []any{alSym("sar"), alSym("sum"), 3}},
									0,
									[]any{alSym("trunc"), alSym("i8"), alSym("bi")},
								},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("off"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("offv")}},
					[]any{
						alSym("addr"),
						alSym("i64"),
						[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), alSym("off")},
					},
					[]any{alSym("bi"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("bv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("addr"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("bi"), 0}, []any{alSym(">"), alSym("bi"), 255}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_int_ovf"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("store"),
					alSym("i8"),
					[]any{alSym("i64->ptr"), alSym("addr")},
					0,
					[]any{alSym("trunc"), alSym("i8"), alSym("bi")},
				},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_memcpy",
			[]any{
				[]any{alSym("dstv"), alSym("val")},
				[]any{alSym("srcv"), alSym("val")},
				[]any{alSym("nv"), alSym("val")},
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
				alSym("let"),
				[]any{
					[]any{alSym("wd"), alSym("i64"), []any{alSym("val->i64"), alSym("dstv")}},
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("srcv")}},
					[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("nv")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{alSym("or"), []any{alSym("or"), alSym("wd"), alSym("ws")}, alSym("wn")},
								7,
							},
							0,
						},
						[]any{
							alSym("and"),
							[]any{alSym(">"), alSym("wd"), 0},
							[]any{alSym("and"), []any{alSym(">"), alSym("ws"), 0}, []any{alSym(">="), alSym("wn"), 0}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("d"), alSym("i64"), []any{alSym("sar"), alSym("wd"), 3}},
							[]any{alSym("s"), alSym("i64"), []any{alSym("sar"), alSym("ws"), 3}},
							[]any{alSym("n"), alSym("i64"), []any{alSym("sar"), alSym("wn"), 3}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u<="), alSym("n"), 268435456},
								[]any{
									alSym("and"),
									[]any{alSym("u>="), []any{alSym("+"), alSym("d"), alSym("n")}, alSym("d")},
									[]any{alSym("u>="), []any{alSym("+"), alSym("s"), alSym("n")}, alSym("s")},
								},
							},
							[]any{alSym("tailcall"), "rt_ffi_memcpy_raw", alSym("d"), alSym("s"), alSym("n")},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("d"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("dstv")}},
					[]any{alSym("s"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("srcv")}},
					[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("nv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("d"), 0}, []any{alSym("=="), alSym("s"), 0}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 268435456}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("n"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("d"), alSym("n")},
						[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("s"), alSym("n")},
					},
				},
				[]any{alSym("tailcall"), "rt_ffi_memcpy_raw", alSym("d"), alSym("s"), alSym("n")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_memset",
			[]any{
				[]any{alSym("dstv"), alSym("val")},
				[]any{alSym("bv"), alSym("val")},
				[]any{alSym("nv"), alSym("val")},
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
					[]any{alSym("d"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("dstv")}},
					[]any{alSym("bi"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("bv")}},
					[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("nv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("d"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("bi"), 0}, []any{alSym(">"), alSym("bi"), 255}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_int_ovf"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 268435456}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("n"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("d"), alSym("n")},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("i"), alSym("i64"), 0},
								[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("d")}},
								[]any{alSym("bb"), alSym("i8"), []any{alSym("trunc"), alSym("i8"), alSym("bi")}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("n")},
								[]any{alSym("store"), alSym("i8"), alSym("dp"), alSym("i"), alSym("bb")},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
					},
				},
				[]any{alSym("tailcall"), "rt_ffi_i64_to_val", alSym("n")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_read_f64_vec",
			[]any{[]any{alSym("pv"), alSym("val")}, []any{alSym("nv"), alSym("val")}},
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
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("nv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("p"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 33554432}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("n"), 0},
					[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), []any{alSym("shl"), alSym("n"), 3}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 3}}},
						[]any{alSym("raw"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("raw")}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 0},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("raw"), 16}},
							[]any{alSym("i64->ptr"), alSym("p")},
							[]any{alSym("shl"), alSym("n"), 3},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("raw"), 5}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_read_f64_vec_into",
			[]any{
				[]any{alSym("dstv"), alSym("val")},
				[]any{alSym("pv"), alSym("val")},
				[]any{alSym("nv"), alSym("val")},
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
				alSym("let"),
				[]any{[]any{alSym("wd"), alSym("i64"), []any{alSym("val->i64"), alSym("dstv")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wd"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_f64v_val", alSym("wd")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("wd"), 5}},
						[]any{
							alSym("hdr"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 248}, 56},
						[]any{alSym("tailcall"), "rt_w1d_err_not_f64v_val", alSym("wd")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("nchk"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("nv")}},
							[]any{
								alSym("dlen0"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("nchk"), 0},
								[]any{alSym("!="), alSym("nchk"), alSym("dlen0")},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
					[]any{alSym("tailcall"), "rt_ffi_read_f64_vec", alSym("pv"), alSym("nv")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_ffi_read_f64_vec_into",
			[]any{
				[]any{alSym("dstv"), alSym("val")},
				[]any{alSym("pv"), alSym("val")},
				[]any{alSym("nv"), alSym("val")},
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
				alSym("let"),
				[]any{[]any{alSym("wd"), alSym("i64"), []any{alSym("val->i64"), alSym("dstv")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wd"), 7}, 5},
					[]any{alSym("tailcall"), "rt_w1d_err_not_f64v_val", alSym("wd")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("wd"), 5}},
						[]any{
							alSym("hdr"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 248}, 56},
						[]any{alSym("tailcall"), "rt_w1d_err_not_f64v_val", alSym("wd")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("nchk"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("nv")}},
							[]any{
								alSym("dlen0"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wd"), 5}},
									8,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("nchk"), 0},
								[]any{alSym("!="), alSym("nchk"), alSym("dlen0")},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
							[]any{alSym("ab"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
							[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
							[]any{
								alSym("lo"),
								alSym("i64"),
								[]any{alSym("select"), []any{alSym("u<"), alSym("ns"), alSym("ab")}, alSym("ab"), alSym("ns")},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{
									alSym("or"),
									[]any{alSym("u<"), alSym("ov"), alSym("lo")},
									[]any{alSym("u>="), alSym("ov"), alSym("ne")},
								},
								[]any{
									alSym("or"),
									[]any{alSym("!="), alSym("ab"), 0},
									[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
									[]any{
										alSym("and"),
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 0},
										[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 3},
									},
									[]any{alSym("u<"), alSym("ov"), []any{alSym("tc-load"), alSym("old-start")}},
									[]any{alSym("u>="), alSym("ov"), []any{alSym("tc-load"), alSym("old-bump")}},
								},
							},
							[]any{alSym("tailcall"), "rt_ffi_read_f64_vec", alSym("pv"), alSym("nv")},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
							[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("nv")}},
							[]any{
								alSym("dlen"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("p"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("n"), 0},
								[]any{alSym("!="), alSym("n"), alSym("dlen")},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("n"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), []any{alSym("shl"), alSym("n"), 3}},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ov"), 16}},
									[]any{alSym("i64->ptr"), alSym("p")},
									[]any{alSym("shl"), alSym("n"), 3},
								},
							},
						},
						[]any{alSym("ret"), alSym("dstv")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_write_f64_vec",
			[]any{
				[]any{alSym("pv"), alSym("val")},
				[]any{alSym("capv"), alSym("val")},
				[]any{alSym("v"), alSym("val")},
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
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("cap"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("capv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("p"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
						[]any{alSym("tailcall"), "rt_w1d_err_not_f64v_val", alSym("w")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}},
							[]any{
								alSym("hdr"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 248}, 56},
							[]any{alSym("tailcall"), "rt_w1d_err_not_f64v_val", alSym("w")},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<"), alSym("cap"), 0},
									[]any{alSym("u>"), alSym("n"), alSym("cap")},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("n"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), []any{alSym("shl"), alSym("n"), 3}},
									[]any{
										alSym("memcpy"),
										[]any{alSym("i64->ptr"), alSym("p")},
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ov"), 16}},
										[]any{alSym("shl"), alSym("n"), 3},
									},
								},
							},
							[]any{alSym("tailcall"), "rt_ffi_i64_to_val", alSym("n")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_read_i64_vec",
			[]any{[]any{alSym("pv"), alSym("val")}, []any{alSym("nv"), alSym("val")}},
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
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("nv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("p"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 33554432}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("n"), 0},
					[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), []any{alSym("shl"), alSym("n"), 3}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 3}}},
						[]any{alSym("raw"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("raw")}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 136},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 0},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("raw"), 16}},
							[]any{alSym("i64->ptr"), alSym("p")},
							[]any{alSym("shl"), alSym("n"), 3},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("raw"), 5}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_write_i64_vec",
			[]any{
				[]any{alSym("pv"), alSym("val")},
				[]any{alSym("capv"), alSym("val")},
				[]any{alSym("v"), alSym("val")},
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
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("cap"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("capv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("p"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
						[]any{alSym("tailcall"), "rt_w1d_err_not_i64v_val", alSym("w")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}},
							[]any{
								alSym("hdr"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 248}, 136},
							[]any{alSym("tailcall"), "rt_w1d_err_not_i64v_val", alSym("w")},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("n"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<"), alSym("cap"), 0},
									[]any{alSym("u>"), alSym("n"), alSym("cap")},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("n"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), []any{alSym("shl"), alSym("n"), 3}},
									[]any{
										alSym("memcpy"),
										[]any{alSym("i64->ptr"), alSym("p")},
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ov"), 16}},
										[]any{alSym("shl"), alSym("n"), 3},
									},
								},
							},
							[]any{alSym("tailcall"), "rt_ffi_i64_to_val", alSym("n")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_f64_dot_avx",
			[]any{
				[]any{alSym("pa"), alSym("ptr")},
				[]any{alSym("pb"), alSym("ptr")},
				[]any{alSym("m"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("y0"),
								[]any{alSym("vec"), alSym("f64"), 4},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
							},
							[]any{
								alSym("y1"),
								[]any{alSym("vec"), alSym("f64"), 4},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
							},
							[]any{
								alSym("y2"),
								[]any{alSym("vec"), alSym("f64"), 4},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
							},
							[]any{
								alSym("y3"),
								[]any{alSym("vec"), alSym("f64"), 4},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
							},
							[]any{alSym("ca"), alSym("ptr"), alSym("pa")},
							[]any{alSym("cb"), alSym("ptr"), alSym("pb")},
							[]any{alSym("k"), alSym("i64"), 0},
							[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("m"), -16}},
							[]any{alSym("lim32"), alSym("i64"), []any{alSym("and"), alSym("m"), -32}},
							[]any{alSym("res"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("lim32")},
							[]any{
								alSym("set!"),
								alSym("y0"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 0},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 0},
									alSym("y0"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("y1"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 32},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 32},
									alSym("y1"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("y2"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 64},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 64},
									alSym("y2"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("y3"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 96},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 96},
									alSym("y3"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("y0"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 128},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 128},
									alSym("y0"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("y1"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 160},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 160},
									alSym("y1"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("y2"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 192},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 192},
									alSym("y2"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("y3"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 224},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 224},
									alSym("y3"),
								},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 256}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 256}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 32}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("k"), alSym("lim16")},
							[]any{
								alSym("progn"),
								[]any{
									alSym("set!"),
									alSym("y0"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 0},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 0},
										alSym("y0"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("y1"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 32},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 32},
										alSym("y1"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("y2"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 64},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 64},
										alSym("y2"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("y3"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 96},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 96},
										alSym("y3"),
									},
								},
								[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 128}},
								[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 128}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
							},
						},
						[]any{alSym("set!"), alSym("y0"), []any{alSym("vadd"), alSym("y0"), alSym("y1")}},
						[]any{alSym("set!"), alSym("y2"), []any{alSym("vadd"), alSym("y2"), alSym("y3")}},
						[]any{alSym("set!"), alSym("y0"), []any{alSym("vadd"), alSym("y0"), alSym("y2")}},
						[]any{
							alSym("while"),
							[]any{alSym("<="), []any{alSym("+"), alSym("k"), 4}, alSym("m")},
							[]any{
								alSym("set!"),
								alSym("y0"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 0},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 0},
									alSym("y0"),
								},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 32}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 32}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("hi"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vget"), []any{alSym("vec"), alSym("f64"), 2}, alSym("y0"), 1},
								},
								[]any{
									alSym("lo"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vget"), []any{alSym("vec"), alSym("f64"), 2}, alSym("y0"), 0},
								},
							},
							[]any{alSym("vzeroupper")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("x"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vadd"), alSym("lo"), alSym("hi")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
									[]any{
										alSym("progn"),
										[]any{
											alSym("set!"),
											alSym("x"),
											[]any{
												alSym("vadd"),
												alSym("x"),
												[]any{
													alSym("vmul"),
													[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
													[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
												},
											},
										},
										[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 16}},
										[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 16}},
										[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 2}},
									},
								},
								[]any{
									alSym("set!"),
									alSym("res"),
									[]any{
										alSym("fadd"),
										[]any{alSym("vget"), alSym("f64"), alSym("x"), 0},
										[]any{alSym("vget"), alSym("f64"), alSym("x"), 1},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("k"), alSym("m")},
									[]any{
										alSym("set!"),
										alSym("res"),
										[]any{
											alSym("fadd"),
											alSym("res"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
											},
										},
									},
								},
							},
						},
						[]any{alSym("ret"), alSym("res")},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("a0"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("b0"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("a1"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("b1"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("a2"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("b2"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("a3"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("b3"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{alSym("ca"), alSym("ptr"), alSym("pa")},
							[]any{alSym("cb"), alSym("ptr"), alSym("pb")},
							[]any{alSym("k"), alSym("i64"), 0},
							[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("m"), -16}},
							[]any{alSym("res"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("lim16")},
							[]any{
								alSym("set!"),
								alSym("a0"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
									alSym("a0"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("b0"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 16},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 16},
									alSym("b0"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("a1"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 32},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 32},
									alSym("a1"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("b1"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 48},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 48},
									alSym("b1"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("a2"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 64},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 64},
									alSym("a2"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("b2"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 80},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 80},
									alSym("b2"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("a3"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 96},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 96},
									alSym("a3"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("b3"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 112},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 112},
									alSym("b3"),
								},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 128}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 128}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
						},
						[]any{alSym("set!"), alSym("a0"), []any{alSym("vadd"), alSym("a0"), alSym("a1")}},
						[]any{alSym("set!"), alSym("b0"), []any{alSym("vadd"), alSym("b0"), alSym("b1")}},
						[]any{alSym("set!"), alSym("a2"), []any{alSym("vadd"), alSym("a2"), alSym("a3")}},
						[]any{alSym("set!"), alSym("b2"), []any{alSym("vadd"), alSym("b2"), alSym("b3")}},
						[]any{alSym("set!"), alSym("a0"), []any{alSym("vadd"), alSym("a0"), alSym("a2")}},
						[]any{alSym("set!"), alSym("b0"), []any{alSym("vadd"), alSym("b0"), alSym("b2")}},
						[]any{
							alSym("while"),
							[]any{alSym("<="), []any{alSym("+"), alSym("k"), 4}, alSym("m")},
							[]any{
								alSym("set!"),
								alSym("a0"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
									alSym("a0"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("b0"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 16},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 16},
									alSym("b0"),
								},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 32}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 32}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("x"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vadd"), alSym("a0"), alSym("b0")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("set!"),
										alSym("x"),
										[]any{
											alSym("vadd"),
											alSym("x"),
											[]any{
												alSym("vmul"),
												[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
											},
										},
									},
									[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 16}},
									[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 16}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 2}},
								},
							},
							[]any{
								alSym("set!"),
								alSym("res"),
								[]any{
									alSym("fadd"),
									[]any{alSym("vget"), alSym("f64"), alSym("x"), 0},
									[]any{alSym("vget"), alSym("f64"), alSym("x"), 1},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("k"), alSym("m")},
								[]any{
									alSym("set!"),
									alSym("res"),
									[]any{
										alSym("fadd"),
										alSym("res"),
										[]any{
											alSym("fmul"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
										},
									},
								},
							},
						},
						[]any{alSym("ret"), alSym("res")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("ca"), alSym("ptr"), alSym("pa")},
							[]any{alSym("cb"), alSym("ptr"), alSym("pb")},
							[]any{alSym("k"), alSym("i64"), 0},
							[]any{alSym("res"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("m")},
							[]any{
								alSym("set!"),
								alSym("res"),
								[]any{
									alSym("fadd"),
									alSym("res"),
									[]any{
										alSym("fmul"),
										[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
										[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
									},
								},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 8}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 8}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
						[]any{alSym("ret"), alSym("res")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_f64_dot_sse",
			[]any{
				[]any{alSym("pa"), alSym("ptr")},
				[]any{alSym("pb"), alSym("ptr")},
				[]any{alSym("m"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("x0"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("x1"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("x2"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("x3"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{alSym("ca"), alSym("ptr"), alSym("pa")},
							[]any{alSym("cb"), alSym("ptr"), alSym("pb")},
							[]any{alSym("k"), alSym("i64"), 0},
							[]any{alSym("lim8"), alSym("i64"), []any{alSym("and"), alSym("m"), -8}},
							[]any{alSym("res"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("lim8")},
							[]any{
								alSym("set!"),
								alSym("x0"),
								[]any{
									alSym("vadd"),
									alSym("x0"),
									[]any{
										alSym("vmul"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("x1"),
								[]any{
									alSym("vadd"),
									alSym("x1"),
									[]any{
										alSym("vmul"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 16},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 16},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("x2"),
								[]any{
									alSym("vadd"),
									alSym("x2"),
									[]any{
										alSym("vmul"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 32},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 32},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("x3"),
								[]any{
									alSym("vadd"),
									alSym("x3"),
									[]any{
										alSym("vmul"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 48},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 48},
									},
								},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 64}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 64}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
						},
						[]any{alSym("set!"), alSym("x0"), []any{alSym("vadd"), alSym("x0"), alSym("x1")}},
						[]any{alSym("set!"), alSym("x2"), []any{alSym("vadd"), alSym("x2"), alSym("x3")}},
						[]any{alSym("set!"), alSym("x0"), []any{alSym("vadd"), alSym("x0"), alSym("x2")}},
						[]any{
							alSym("while"),
							[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
							[]any{
								alSym("set!"),
								alSym("x0"),
								[]any{
									alSym("vadd"),
									alSym("x0"),
									[]any{
										alSym("vmul"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
									},
								},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 16}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 16}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 2}},
						},
						[]any{
							alSym("set!"),
							alSym("res"),
							[]any{
								alSym("fadd"),
								[]any{alSym("vget"), alSym("f64"), alSym("x0"), 0},
								[]any{alSym("vget"), alSym("f64"), alSym("x0"), 1},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("k"), alSym("m")},
							[]any{
								alSym("set!"),
								alSym("res"),
								[]any{
									alSym("fadd"),
									alSym("res"),
									[]any{
										alSym("fmul"),
										[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
										[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
									},
								},
							},
						},
						[]any{alSym("ret"), alSym("res")},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("a0"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("b0"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("a1"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("b1"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("a2"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("b2"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("a3"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("b3"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{alSym("ca"), alSym("ptr"), alSym("pa")},
							[]any{alSym("cb"), alSym("ptr"), alSym("pb")},
							[]any{alSym("k"), alSym("i64"), 0},
							[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("m"), -16}},
							[]any{alSym("res"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("lim16")},
							[]any{
								alSym("set!"),
								alSym("a0"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
									alSym("a0"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("b0"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 16},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 16},
									alSym("b0"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("a1"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 32},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 32},
									alSym("a1"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("b1"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 48},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 48},
									alSym("b1"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("a2"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 64},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 64},
									alSym("a2"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("b2"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 80},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 80},
									alSym("b2"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("a3"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 96},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 96},
									alSym("a3"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("b3"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 112},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 112},
									alSym("b3"),
								},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 128}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 128}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
						},
						[]any{alSym("set!"), alSym("a0"), []any{alSym("vadd"), alSym("a0"), alSym("a1")}},
						[]any{alSym("set!"), alSym("b0"), []any{alSym("vadd"), alSym("b0"), alSym("b1")}},
						[]any{alSym("set!"), alSym("a2"), []any{alSym("vadd"), alSym("a2"), alSym("a3")}},
						[]any{alSym("set!"), alSym("b2"), []any{alSym("vadd"), alSym("b2"), alSym("b3")}},
						[]any{alSym("set!"), alSym("a0"), []any{alSym("vadd"), alSym("a0"), alSym("a2")}},
						[]any{alSym("set!"), alSym("b0"), []any{alSym("vadd"), alSym("b0"), alSym("b2")}},
						[]any{
							alSym("while"),
							[]any{alSym("<="), []any{alSym("+"), alSym("k"), 4}, alSym("m")},
							[]any{
								alSym("set!"),
								alSym("a0"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
									alSym("a0"),
								},
							},
							[]any{
								alSym("set!"),
								alSym("b0"),
								[]any{
									alSym("vfma"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 16},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 16},
									alSym("b0"),
								},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 32}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 32}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("x"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vadd"), alSym("a0"), alSym("b0")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("set!"),
										alSym("x"),
										[]any{
											alSym("vadd"),
											alSym("x"),
											[]any{
												alSym("vmul"),
												[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
											},
										},
									},
									[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 16}},
									[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 16}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 2}},
								},
							},
							[]any{
								alSym("set!"),
								alSym("res"),
								[]any{
									alSym("fadd"),
									[]any{alSym("vget"), alSym("f64"), alSym("x"), 0},
									[]any{alSym("vget"), alSym("f64"), alSym("x"), 1},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("k"), alSym("m")},
								[]any{
									alSym("set!"),
									alSym("res"),
									[]any{
										alSym("fadd"),
										alSym("res"),
										[]any{
											alSym("fmul"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
										},
									},
								},
							},
						},
						[]any{alSym("ret"), alSym("res")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("ca"), alSym("ptr"), alSym("pa")},
							[]any{alSym("cb"), alSym("ptr"), alSym("pb")},
							[]any{alSym("k"), alSym("i64"), 0},
							[]any{alSym("res"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("m")},
							[]any{
								alSym("set!"),
								alSym("res"),
								[]any{
									alSym("fadd"),
									alSym("res"),
									[]any{
										alSym("fmul"),
										[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
										[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
									},
								},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 8}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 8}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
						[]any{alSym("ret"), alSym("res")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_f64_dot_norm_avx",
			[]any{
				[]any{alSym("pa"), alSym("ptr")},
				[]any{alSym("pb"), alSym("ptr")},
				[]any{alSym("m"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("f64"), alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64-pc-windows-msvc"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("dres"),
								alSym("f64"),
								[]any{alSym("call"), "rt_pal_f64_dot_avx", alSym("pa"), alSym("pb"), alSym("m")},
							},
							[]any{
								alSym("nres"),
								alSym("f64"),
								[]any{alSym("call"), "rt_pal_f64_dot_avx", alSym("pb"), alSym("pb"), alSym("m")},
							},
						},
						[]any{alSym("ret"), alSym("dres"), alSym("nres")},
					},
				},
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("d0"),
								[]any{alSym("vec"), alSym("f64"), 4},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
							},
							[]any{
								alSym("d1"),
								[]any{alSym("vec"), alSym("f64"), 4},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
							},
							[]any{
								alSym("d2"),
								[]any{alSym("vec"), alSym("f64"), 4},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
							},
							[]any{
								alSym("d3"),
								[]any{alSym("vec"), alSym("f64"), 4},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
							},
							[]any{
								alSym("n0"),
								[]any{alSym("vec"), alSym("f64"), 4},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
							},
							[]any{
								alSym("n1"),
								[]any{alSym("vec"), alSym("f64"), 4},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
							},
							[]any{
								alSym("n2"),
								[]any{alSym("vec"), alSym("f64"), 4},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
							},
							[]any{
								alSym("n3"),
								[]any{alSym("vec"), alSym("f64"), 4},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
							},
							[]any{alSym("ca"), alSym("ptr"), alSym("pa")},
							[]any{alSym("cb"), alSym("ptr"), alSym("pb")},
							[]any{alSym("k"), alSym("i64"), 0},
							[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("m"), -16}},
							[]any{alSym("dres"), alSym("f64"), []any{alSym("f"), 0.0}},
							[]any{alSym("nres"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("lim16")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("vb0"),
										[]any{alSym("vec"), alSym("f64"), 4},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 0},
									},
								},
								[]any{
									alSym("set!"),
									alSym("d0"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 0},
										alSym("vb0"),
										alSym("d0"),
									},
								},
								[]any{alSym("set!"), alSym("n0"), []any{alSym("vfma"), alSym("vb0"), alSym("vb0"), alSym("n0")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("vb1"),
										[]any{alSym("vec"), alSym("f64"), 4},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 32},
									},
								},
								[]any{
									alSym("set!"),
									alSym("d1"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 32},
										alSym("vb1"),
										alSym("d1"),
									},
								},
								[]any{alSym("set!"), alSym("n1"), []any{alSym("vfma"), alSym("vb1"), alSym("vb1"), alSym("n1")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("vb2"),
										[]any{alSym("vec"), alSym("f64"), 4},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 64},
									},
								},
								[]any{
									alSym("set!"),
									alSym("d2"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 64},
										alSym("vb2"),
										alSym("d2"),
									},
								},
								[]any{alSym("set!"), alSym("n2"), []any{alSym("vfma"), alSym("vb2"), alSym("vb2"), alSym("n2")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("vb3"),
										[]any{alSym("vec"), alSym("f64"), 4},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 96},
									},
								},
								[]any{
									alSym("set!"),
									alSym("d3"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 96},
										alSym("vb3"),
										alSym("d3"),
									},
								},
								[]any{alSym("set!"), alSym("n3"), []any{alSym("vfma"), alSym("vb3"), alSym("vb3"), alSym("n3")}},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 128}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 128}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
						},
						[]any{alSym("set!"), alSym("d0"), []any{alSym("vadd"), alSym("d0"), alSym("d1")}},
						[]any{alSym("set!"), alSym("d2"), []any{alSym("vadd"), alSym("d2"), alSym("d3")}},
						[]any{alSym("set!"), alSym("d0"), []any{alSym("vadd"), alSym("d0"), alSym("d2")}},
						[]any{alSym("set!"), alSym("n0"), []any{alSym("vadd"), alSym("n0"), alSym("n1")}},
						[]any{alSym("set!"), alSym("n2"), []any{alSym("vadd"), alSym("n2"), alSym("n3")}},
						[]any{alSym("set!"), alSym("n0"), []any{alSym("vadd"), alSym("n0"), alSym("n2")}},
						[]any{
							alSym("while"),
							[]any{alSym("<="), []any{alSym("+"), alSym("k"), 4}, alSym("m")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("vb"),
										[]any{alSym("vec"), alSym("f64"), 4},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 0},
									},
								},
								[]any{
									alSym("set!"),
									alSym("d0"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 0},
										alSym("vb"),
										alSym("d0"),
									},
								},
								[]any{alSym("set!"), alSym("n0"), []any{alSym("vfma"), alSym("vb"), alSym("vb"), alSym("n0")}},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 32}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 32}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("dhi"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vget"), []any{alSym("vec"), alSym("f64"), 2}, alSym("d0"), 1},
								},
								[]any{
									alSym("dlo"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vget"), []any{alSym("vec"), alSym("f64"), 2}, alSym("d0"), 0},
								},
								[]any{
									alSym("nhi"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vget"), []any{alSym("vec"), alSym("f64"), 2}, alSym("n0"), 1},
								},
								[]any{
									alSym("nlo"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vget"), []any{alSym("vec"), alSym("f64"), 2}, alSym("n0"), 0},
								},
							},
							[]any{alSym("vzeroupper")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("dx"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vadd"), alSym("dlo"), alSym("dhi")},
									},
									[]any{
										alSym("nx"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vadd"), alSym("nlo"), alSym("nhi")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("vb"),
												[]any{alSym("vec"), alSym("f64"), 2},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
											},
										},
										[]any{
											alSym("set!"),
											alSym("dx"),
											[]any{
												alSym("vadd"),
												alSym("dx"),
												[]any{
													alSym("vmul"),
													[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
													alSym("vb"),
												},
											},
										},
										[]any{
											alSym("set!"),
											alSym("nx"),
											[]any{alSym("vadd"), alSym("nx"), []any{alSym("vmul"), alSym("vb"), alSym("vb")}},
										},
										[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 16}},
										[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 16}},
										[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 2}},
									},
								},
								[]any{
									alSym("set!"),
									alSym("dres"),
									[]any{
										alSym("fadd"),
										[]any{alSym("vget"), alSym("f64"), alSym("dx"), 0},
										[]any{alSym("vget"), alSym("f64"), alSym("dx"), 1},
									},
								},
								[]any{
									alSym("set!"),
									alSym("nres"),
									[]any{
										alSym("fadd"),
										[]any{alSym("vget"), alSym("f64"), alSym("nx"), 0},
										[]any{alSym("vget"), alSym("f64"), alSym("nx"), 1},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("k"), alSym("m")},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("sb"), alSym("f64"), []any{alSym("load"), alSym("f64"), alSym("cb"), 0}}},
										[]any{
											alSym("set!"),
											alSym("dres"),
											[]any{
												alSym("fadd"),
												alSym("dres"),
												[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("ca"), 0}, alSym("sb")},
											},
										},
										[]any{
											alSym("set!"),
											alSym("nres"),
											[]any{alSym("fadd"), alSym("nres"), []any{alSym("fmul"), alSym("sb"), alSym("sb")}},
										},
									},
								},
							},
						},
						[]any{alSym("ret"), alSym("dres"), alSym("nres")},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("d0"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("d1"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("d2"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("d3"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("n0"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("n1"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("n2"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("n3"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{alSym("ca"), alSym("ptr"), alSym("pa")},
							[]any{alSym("cb"), alSym("ptr"), alSym("pb")},
							[]any{alSym("k"), alSym("i64"), 0},
							[]any{alSym("lim8"), alSym("i64"), []any{alSym("and"), alSym("m"), -8}},
							[]any{alSym("dres"), alSym("f64"), []any{alSym("f"), 0.0}},
							[]any{alSym("nres"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("lim8")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("vb0"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
									},
								},
								[]any{
									alSym("set!"),
									alSym("d0"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
										alSym("vb0"),
										alSym("d0"),
									},
								},
								[]any{alSym("set!"), alSym("n0"), []any{alSym("vfma"), alSym("vb0"), alSym("vb0"), alSym("n0")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("vb1"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 16},
									},
								},
								[]any{
									alSym("set!"),
									alSym("d1"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 16},
										alSym("vb1"),
										alSym("d1"),
									},
								},
								[]any{alSym("set!"), alSym("n1"), []any{alSym("vfma"), alSym("vb1"), alSym("vb1"), alSym("n1")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("vb2"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 32},
									},
								},
								[]any{
									alSym("set!"),
									alSym("d2"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 32},
										alSym("vb2"),
										alSym("d2"),
									},
								},
								[]any{alSym("set!"), alSym("n2"), []any{alSym("vfma"), alSym("vb2"), alSym("vb2"), alSym("n2")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("vb3"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 48},
									},
								},
								[]any{
									alSym("set!"),
									alSym("d3"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 48},
										alSym("vb3"),
										alSym("d3"),
									},
								},
								[]any{alSym("set!"), alSym("n3"), []any{alSym("vfma"), alSym("vb3"), alSym("vb3"), alSym("n3")}},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 64}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 64}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
						},
						[]any{alSym("set!"), alSym("d0"), []any{alSym("vadd"), alSym("d0"), alSym("d1")}},
						[]any{alSym("set!"), alSym("d2"), []any{alSym("vadd"), alSym("d2"), alSym("d3")}},
						[]any{alSym("set!"), alSym("d0"), []any{alSym("vadd"), alSym("d0"), alSym("d2")}},
						[]any{alSym("set!"), alSym("n0"), []any{alSym("vadd"), alSym("n0"), alSym("n1")}},
						[]any{alSym("set!"), alSym("n2"), []any{alSym("vadd"), alSym("n2"), alSym("n3")}},
						[]any{alSym("set!"), alSym("n0"), []any{alSym("vadd"), alSym("n0"), alSym("n2")}},
						[]any{
							alSym("while"),
							[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("vb"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
									},
								},
								[]any{
									alSym("set!"),
									alSym("d0"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
										alSym("vb"),
										alSym("d0"),
									},
								},
								[]any{alSym("set!"), alSym("n0"), []any{alSym("vfma"), alSym("vb"), alSym("vb"), alSym("n0")}},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 16}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 16}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 2}},
						},
						[]any{
							alSym("set!"),
							alSym("dres"),
							[]any{
								alSym("fadd"),
								[]any{alSym("vget"), alSym("f64"), alSym("d0"), 0},
								[]any{alSym("vget"), alSym("f64"), alSym("d0"), 1},
							},
						},
						[]any{
							alSym("set!"),
							alSym("nres"),
							[]any{
								alSym("fadd"),
								[]any{alSym("vget"), alSym("f64"), alSym("n0"), 0},
								[]any{alSym("vget"), alSym("f64"), alSym("n0"), 1},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("k"), alSym("m")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("sb"), alSym("f64"), []any{alSym("load"), alSym("f64"), alSym("cb"), 0}}},
								[]any{
									alSym("set!"),
									alSym("dres"),
									[]any{
										alSym("fadd"),
										alSym("dres"),
										[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("ca"), 0}, alSym("sb")},
									},
								},
								[]any{
									alSym("set!"),
									alSym("nres"),
									[]any{alSym("fadd"), alSym("nres"), []any{alSym("fmul"), alSym("sb"), alSym("sb")}},
								},
							},
						},
						[]any{alSym("ret"), alSym("dres"), alSym("nres")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("ca"), alSym("ptr"), alSym("pa")},
							[]any{alSym("cb"), alSym("ptr"), alSym("pb")},
							[]any{alSym("k"), alSym("i64"), 0},
							[]any{alSym("dres"), alSym("f64"), []any{alSym("f"), 0.0}},
							[]any{alSym("nres"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("m")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("sb"), alSym("f64"), []any{alSym("load"), alSym("f64"), alSym("cb"), 0}}},
								[]any{
									alSym("set!"),
									alSym("dres"),
									[]any{
										alSym("fadd"),
										alSym("dres"),
										[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("ca"), 0}, alSym("sb")},
									},
								},
								[]any{
									alSym("set!"),
									alSym("nres"),
									[]any{alSym("fadd"), alSym("nres"), []any{alSym("fmul"), alSym("sb"), alSym("sb")}},
								},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 8}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 8}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
						[]any{alSym("ret"), alSym("dres"), alSym("nres")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_f64_dot_norm_sse",
			[]any{
				[]any{alSym("pa"), alSym("ptr")},
				[]any{alSym("pb"), alSym("ptr")},
				[]any{alSym("m"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("f64"), alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("d0"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("d1"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("n0"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("n1"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{alSym("ca"), alSym("ptr"), alSym("pa")},
							[]any{alSym("cb"), alSym("ptr"), alSym("pb")},
							[]any{alSym("k"), alSym("i64"), 0},
							[]any{alSym("lim4"), alSym("i64"), []any{alSym("and"), alSym("m"), -4}},
							[]any{alSym("dres"), alSym("f64"), []any{alSym("f"), 0.0}},
							[]any{alSym("nres"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("lim4")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("vb0"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
									},
								},
								[]any{
									alSym("set!"),
									alSym("d0"),
									[]any{
										alSym("vadd"),
										alSym("d0"),
										[]any{
											alSym("vmul"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
											alSym("vb0"),
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("n0"),
									[]any{alSym("vadd"), alSym("n0"), []any{alSym("vmul"), alSym("vb0"), alSym("vb0")}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("vb1"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 16},
									},
								},
								[]any{
									alSym("set!"),
									alSym("d1"),
									[]any{
										alSym("vadd"),
										alSym("d1"),
										[]any{
											alSym("vmul"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 16},
											alSym("vb1"),
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("n1"),
									[]any{alSym("vadd"), alSym("n1"), []any{alSym("vmul"), alSym("vb1"), alSym("vb1")}},
								},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 32}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 32}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
						},
						[]any{alSym("set!"), alSym("d0"), []any{alSym("vadd"), alSym("d0"), alSym("d1")}},
						[]any{alSym("set!"), alSym("n0"), []any{alSym("vadd"), alSym("n0"), alSym("n1")}},
						[]any{
							alSym("if"),
							[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("vb"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
									},
								},
								[]any{
									alSym("set!"),
									alSym("d0"),
									[]any{
										alSym("vadd"),
										alSym("d0"),
										[]any{
											alSym("vmul"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
											alSym("vb"),
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("n0"),
									[]any{alSym("vadd"), alSym("n0"), []any{alSym("vmul"), alSym("vb"), alSym("vb")}},
								},
								[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 16}},
								[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 16}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 2}},
							},
						},
						[]any{
							alSym("set!"),
							alSym("dres"),
							[]any{
								alSym("fadd"),
								[]any{alSym("vget"), alSym("f64"), alSym("d0"), 0},
								[]any{alSym("vget"), alSym("f64"), alSym("d0"), 1},
							},
						},
						[]any{
							alSym("set!"),
							alSym("nres"),
							[]any{
								alSym("fadd"),
								[]any{alSym("vget"), alSym("f64"), alSym("n0"), 0},
								[]any{alSym("vget"), alSym("f64"), alSym("n0"), 1},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("k"), alSym("m")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("sb"), alSym("f64"), []any{alSym("load"), alSym("f64"), alSym("cb"), 0}}},
								[]any{
									alSym("set!"),
									alSym("dres"),
									[]any{
										alSym("fadd"),
										alSym("dres"),
										[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("ca"), 0}, alSym("sb")},
									},
								},
								[]any{
									alSym("set!"),
									alSym("nres"),
									[]any{alSym("fadd"), alSym("nres"), []any{alSym("fmul"), alSym("sb"), alSym("sb")}},
								},
							},
						},
						[]any{alSym("ret"), alSym("dres"), alSym("nres")},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("d0"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("d1"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("d2"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("d3"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("n0"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("n1"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("n2"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{
								alSym("n3"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
							},
							[]any{alSym("ca"), alSym("ptr"), alSym("pa")},
							[]any{alSym("cb"), alSym("ptr"), alSym("pb")},
							[]any{alSym("k"), alSym("i64"), 0},
							[]any{alSym("lim8"), alSym("i64"), []any{alSym("and"), alSym("m"), -8}},
							[]any{alSym("dres"), alSym("f64"), []any{alSym("f"), 0.0}},
							[]any{alSym("nres"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("lim8")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("vb0"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
									},
								},
								[]any{
									alSym("set!"),
									alSym("d0"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
										alSym("vb0"),
										alSym("d0"),
									},
								},
								[]any{alSym("set!"), alSym("n0"), []any{alSym("vfma"), alSym("vb0"), alSym("vb0"), alSym("n0")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("vb1"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 16},
									},
								},
								[]any{
									alSym("set!"),
									alSym("d1"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 16},
										alSym("vb1"),
										alSym("d1"),
									},
								},
								[]any{alSym("set!"), alSym("n1"), []any{alSym("vfma"), alSym("vb1"), alSym("vb1"), alSym("n1")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("vb2"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 32},
									},
								},
								[]any{
									alSym("set!"),
									alSym("d2"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 32},
										alSym("vb2"),
										alSym("d2"),
									},
								},
								[]any{alSym("set!"), alSym("n2"), []any{alSym("vfma"), alSym("vb2"), alSym("vb2"), alSym("n2")}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("vb3"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 48},
									},
								},
								[]any{
									alSym("set!"),
									alSym("d3"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 48},
										alSym("vb3"),
										alSym("d3"),
									},
								},
								[]any{alSym("set!"), alSym("n3"), []any{alSym("vfma"), alSym("vb3"), alSym("vb3"), alSym("n3")}},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 64}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 64}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
						},
						[]any{alSym("set!"), alSym("d0"), []any{alSym("vadd"), alSym("d0"), alSym("d1")}},
						[]any{alSym("set!"), alSym("d2"), []any{alSym("vadd"), alSym("d2"), alSym("d3")}},
						[]any{alSym("set!"), alSym("d0"), []any{alSym("vadd"), alSym("d0"), alSym("d2")}},
						[]any{alSym("set!"), alSym("n0"), []any{alSym("vadd"), alSym("n0"), alSym("n1")}},
						[]any{alSym("set!"), alSym("n2"), []any{alSym("vadd"), alSym("n2"), alSym("n3")}},
						[]any{alSym("set!"), alSym("n0"), []any{alSym("vadd"), alSym("n0"), alSym("n2")}},
						[]any{
							alSym("while"),
							[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("vb"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
									},
								},
								[]any{
									alSym("set!"),
									alSym("d0"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
										alSym("vb"),
										alSym("d0"),
									},
								},
								[]any{alSym("set!"), alSym("n0"), []any{alSym("vfma"), alSym("vb"), alSym("vb"), alSym("n0")}},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 16}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 16}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 2}},
						},
						[]any{
							alSym("set!"),
							alSym("dres"),
							[]any{
								alSym("fadd"),
								[]any{alSym("vget"), alSym("f64"), alSym("d0"), 0},
								[]any{alSym("vget"), alSym("f64"), alSym("d0"), 1},
							},
						},
						[]any{
							alSym("set!"),
							alSym("nres"),
							[]any{
								alSym("fadd"),
								[]any{alSym("vget"), alSym("f64"), alSym("n0"), 0},
								[]any{alSym("vget"), alSym("f64"), alSym("n0"), 1},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("k"), alSym("m")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("sb"), alSym("f64"), []any{alSym("load"), alSym("f64"), alSym("cb"), 0}}},
								[]any{
									alSym("set!"),
									alSym("dres"),
									[]any{
										alSym("fadd"),
										alSym("dres"),
										[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("ca"), 0}, alSym("sb")},
									},
								},
								[]any{
									alSym("set!"),
									alSym("nres"),
									[]any{alSym("fadd"), alSym("nres"), []any{alSym("fmul"), alSym("sb"), alSym("sb")}},
								},
							},
						},
						[]any{alSym("ret"), alSym("dres"), alSym("nres")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("ca"), alSym("ptr"), alSym("pa")},
							[]any{alSym("cb"), alSym("ptr"), alSym("pb")},
							[]any{alSym("k"), alSym("i64"), 0},
							[]any{alSym("dres"), alSym("f64"), []any{alSym("f"), 0.0}},
							[]any{alSym("nres"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("m")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("sb"), alSym("f64"), []any{alSym("load"), alSym("f64"), alSym("cb"), 0}}},
								[]any{
									alSym("set!"),
									alSym("dres"),
									[]any{
										alSym("fadd"),
										alSym("dres"),
										[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("ca"), 0}, alSym("sb")},
									},
								},
								[]any{
									alSym("set!"),
									alSym("nres"),
									[]any{alSym("fadd"), alSym("nres"), []any{alSym("fmul"), alSym("sb"), alSym("sb")}},
								},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 8}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 8}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
						[]any{alSym("ret"), alSym("dres"), alSym("nres")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_pal_f64_box2",
			[]any{[]any{alSym("x"), alSym("f64")}, []any{alSym("y"), alSym("f64")}},
			alSym("->"),
			[]any{alSym("val"), alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("cur"), alSym("i64"), []any{alSym("hp-get")}},
					[]any{alSym("nxt"), alSym("i64"), []any{alSym("+"), alSym("cur"), 32}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<="), alSym("nxt"), []any{alSym("hl-get")}},
					[]any{
						alSym("progn"),
						[]any{alSym("hp-set"), alSym("nxt")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cur")}}},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 4312},
							[]any{alSym("store"), alSym("f64"), alSym("pp"), 8, alSym("x")},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, 4312},
							[]any{alSym("store"), alSym("f64"), alSym("pp"), 24, alSym("y")},
							[]any{
								alSym("ret"),
								[]any{alSym("i64->val"), []any{alSym("or"), alSym("cur"), 5}},
								[]any{alSym("i64->val"), []any{alSym("or"), []any{alSym("+"), alSym("cur"), 16}, 5}},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("xb"), alSym("i64"), []any{alSym("f64->bits"), alSym("x")}},
							[]any{alSym("yb"), alSym("i64"), []any{alSym("f64->bits"), alSym("y")}},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 32}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 4312},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("xb")},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, 4312},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 24, alSym("yb")},
						[]any{
							alSym("ret"),
							[]any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}},
							[]any{alSym("i64->val"), []any{alSym("or"), []any{alSym("+"), alSym("p"), 16}, 5}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_f64_dot_ptr",
			[]any{
				[]any{alSym("ap"), alSym("val")},
				[]any{alSym("bp"), alSym("val")},
				[]any{alSym("nv"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 0},
				[]any{alSym("call-void"), "rt_w1s_chk_cap", 512},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("ap")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("bp")}},
					[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("nv")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{alSym("or"), alSym("wa"), []any{alSym("or"), alSym("wb"), alSym("wn")}},
								7,
							},
							0,
						},
						[]any{alSym(">="), []any{alSym("or"), alSym("wa"), alSym("wb")}, 0},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("sar"), alSym("wn"), 3}}},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 268435456}},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("n"), 0},
							[]any{alSym("tailcall"), "rt_f64_box", []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("a"), alSym("i64"), []any{alSym("sar"), alSym("wa"), 3}},
								[]any{alSym("b"), alSym("i64"), []any{alSym("sar"), alSym("wb"), 3}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("=="), alSym("a"), 0}, []any{alSym("=="), alSym("b"), 0}},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">="), alSym("n"), 4},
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
								[]any{
									alSym("tailcall"),
									"rt_f64_box",
									[]any{
										alSym("call"),
										"rt_pal_f64_dot_avx",
										[]any{alSym("i64->ptr"), alSym("a")},
										[]any{alSym("i64->ptr"), alSym("b")},
										alSym("n"),
									},
								},
								[]any{
									alSym("tailcall"),
									"rt_f64_box",
									[]any{
										alSym("call"),
										"rt_pal_f64_dot_sse",
										[]any{alSym("i64->ptr"), alSym("a")},
										[]any{alSym("i64->ptr"), alSym("b")},
										alSym("n"),
									},
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("a"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("ap")}},
					[]any{alSym("b"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("bp")}},
					[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("nv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 268435456}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 0},
					[]any{alSym("tailcall"), "rt_f64_box", []any{alSym("f"), 0.0}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("a"), 0}, []any{alSym("=="), alSym("b"), 0}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym(">="), alSym("n"), 4},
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
					[]any{
						alSym("tailcall"),
						"rt_f64_box",
						[]any{
							alSym("call"),
							"rt_pal_f64_dot_avx",
							[]any{alSym("i64->ptr"), alSym("a")},
							[]any{alSym("i64->ptr"), alSym("b")},
							alSym("n"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_f64_box",
						[]any{
							alSym("call"),
							"rt_pal_f64_dot_sse",
							[]any{alSym("i64->ptr"), alSym("a")},
							[]any{alSym("i64->ptr"), alSym("b")},
							alSym("n"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_f64_dot_norm_ptr",
			[]any{
				[]any{alSym("ap"), alSym("val")},
				[]any{alSym("bp"), alSym("val")},
				[]any{alSym("nv"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val"), alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 0},
				[]any{alSym("call-void"), "rt_w1s_chk_cap", 512},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("ap")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("bp")}},
					[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("nv")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{alSym("or"), alSym("wa"), []any{alSym("or"), alSym("wb"), alSym("wn")}},
								7,
							},
							0,
						},
						[]any{alSym(">="), []any{alSym("or"), alSym("wa"), alSym("wb")}, 0},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("sar"), alSym("wn"), 3}}},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 268435456}},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
								[]any{alSym("ret"), []any{nil}, []any{nil}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("n"), 0},
							[]any{alSym("tailcall"), "rt_pal_f64_box2", []any{alSym("f"), 0.0}, []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("a"), alSym("i64"), []any{alSym("sar"), alSym("wa"), 3}},
								[]any{alSym("b"), alSym("i64"), []any{alSym("sar"), alSym("wb"), 3}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("=="), alSym("a"), 0}, []any{alSym("=="), alSym("b"), 0}},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
									[]any{alSym("ret"), []any{nil}, []any{nil}},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">="), alSym("n"), 4},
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
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("d"), alSym("f64")}, []any{alSym("n2"), alSym("f64")}},
									[]any{
										alSym("call"),
										"rt_pal_f64_dot_norm_avx",
										[]any{alSym("i64->ptr"), alSym("a")},
										[]any{alSym("i64->ptr"), alSym("b")},
										alSym("n"),
									},
									[]any{alSym("tailcall"), "rt_pal_f64_box2", alSym("d"), alSym("n2")},
								},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("d"), alSym("f64")}, []any{alSym("n2"), alSym("f64")}},
									[]any{
										alSym("call"),
										"rt_pal_f64_dot_norm_sse",
										[]any{alSym("i64->ptr"), alSym("a")},
										[]any{alSym("i64->ptr"), alSym("b")},
										alSym("n"),
									},
									[]any{alSym("tailcall"), "rt_pal_f64_box2", alSym("d"), alSym("n2")},
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("a"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("ap")}},
					[]any{alSym("b"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("bp")}},
					[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("nv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 268435456}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
						[]any{alSym("ret"), []any{nil}, []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 0},
					[]any{alSym("tailcall"), "rt_pal_f64_box2", []any{alSym("f"), 0.0}, []any{alSym("f"), 0.0}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("a"), 0}, []any{alSym("=="), alSym("b"), 0}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}, []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym(">="), alSym("n"), 4},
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
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("d"), alSym("f64")}, []any{alSym("n2"), alSym("f64")}},
						[]any{
							alSym("call"),
							"rt_pal_f64_dot_norm_avx",
							[]any{alSym("i64->ptr"), alSym("a")},
							[]any{alSym("i64->ptr"), alSym("b")},
							alSym("n"),
						},
						[]any{alSym("tailcall"), "rt_pal_f64_box2", alSym("d"), alSym("n2")},
					},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("d"), alSym("f64")}, []any{alSym("n2"), alSym("f64")}},
						[]any{
							alSym("call"),
							"rt_pal_f64_dot_norm_sse",
							[]any{alSym("i64->ptr"), alSym("a")},
							[]any{alSym("i64->ptr"), alSym("b")},
							alSym("n"),
						},
						[]any{alSym("tailcall"), "rt_pal_f64_box2", alSym("d"), alSym("n2")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_alloc_buf",
			[]any{[]any{alSym("nv"), alSym("val")}},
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
				[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("nv")}}},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<="), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 268435456}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("sz"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("+"), alSym("n"), 4095}, -4096},
						},
						[]any{alSym("m"), alSym("i64"), []any{alSym("call"), "rt_pal_mmap_anon", alSym("sz")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{alSym("tailcall"), "rt_ffi_u64_to_val", alSym("m")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_free_buf",
			[]any{[]any{alSym("pv"), alSym("val")}, []any{alSym("nv"), alSym("val")}},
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
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("nv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("p"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<="), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 268435456}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("sz"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("+"), alSym("n"), 4095}, -4096},
						},
					},
					[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), alSym("sz")},
					[]any{alSym("call"), "rt_pal_munmap", alSym("p"), alSym("sz")},
					[]any{alSym("ret"), []any{nil}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sys_fd_read_ptr",
			[]any{
				[]any{alSym("fdv"), alSym("val")},
				[]any{alSym("pv"), alSym("val")},
				[]any{alSym("nv"), alSym("val")},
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
					[]any{alSym("fd"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("fdv")}},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("nv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("p"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 268435456}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("fd"), 0},
						[]any{alSym(">"), alSym("fd"), 2147483647},
					},
					[]any{alSym("tailcall"), "rt_ffi_i64_to_val", -9},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 0},
					[]any{alSym("tailcall"), "rt_ffi_i64_to_val", 0},
				},
				[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), alSym("n")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("r"), alSym("i64"), -4}},
					[]any{
						alSym("while"),
						[]any{alSym("=="), alSym("r"), -4},
						[]any{
							alSym("set!"),
							alSym("r"),
							[]any{alSym("call"), "rt_pal_read", alSym("fd"), alSym("p"), alSym("n")},
						},
					},
					[]any{alSym("tailcall"), "rt_ffi_i64_to_val", alSym("r")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sys_fd_read_exact_ptr",
			[]any{
				[]any{alSym("fdv"), alSym("val")},
				[]any{alSym("pv"), alSym("val")},
				[]any{alSym("nv"), alSym("val")},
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
					[]any{alSym("fd"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("fdv")}},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("nv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("p"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 268435456}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("fd"), 0},
						[]any{alSym(">"), alSym("fd"), 2147483647},
					},
					[]any{alSym("tailcall"), "rt_ffi_i64_to_val", -9},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 0},
					[]any{alSym("tailcall"), "rt_ffi_i64_to_val", 0},
				},
				[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), alSym("n")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("got"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("got"), alSym("n")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("r"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_pal_read",
										alSym("fd"),
										[]any{alSym("+"), alSym("p"), alSym("got")},
										[]any{alSym("-"), alSym("n"), alSym("got")},
									},
								},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("r"), -4}, []any{alSym("continue")}},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("r"), 0},
								[]any{alSym("tailcall"), "rt_ffi_i64_to_val", alSym("r")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("r"), 0},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("got"), 0},
									[]any{alSym("tailcall"), "rt_ffi_i64_to_val", 0},
									[]any{alSym("tailcall"), "rt_ffi_i64_to_val", -1},
								},
							},
							[]any{alSym("set!"), alSym("got"), []any{alSym("+"), alSym("got"), alSym("r")}},
						},
					},
					[]any{alSym("tailcall"), "rt_ffi_i64_to_val", alSym("got")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sys_fd_write_ptr",
			[]any{
				[]any{alSym("fdv"), alSym("val")},
				[]any{alSym("pv"), alSym("val")},
				[]any{alSym("nv"), alSym("val")},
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
					[]any{alSym("fd"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("fdv")}},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("nv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("p"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 268435456}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("<"), alSym("fd"), 0},
						[]any{alSym(">"), alSym("fd"), 2147483647},
					},
					[]any{alSym("tailcall"), "rt_ffi_i64_to_val", -9},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("n"), 0},
					[]any{alSym("tailcall"), "rt_ffi_i64_to_val", 0},
				},
				[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), alSym("n")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sent"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("sent"), alSym("n")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("w"),
									alSym("i64"),
									[]any{
										alSym("call"),
										"rt_pal_write",
										alSym("fd"),
										[]any{alSym("+"), alSym("p"), alSym("sent")},
										[]any{alSym("-"), alSym("n"), alSym("sent")},
									},
								},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("w"), -4}, []any{alSym("continue")}},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("w"), 0},
								[]any{alSym("tailcall"), "rt_ffi_i64_to_val", alSym("w")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("w"), 0},
								[]any{alSym("tailcall"), "rt_ffi_i64_to_val", -5},
							},
							[]any{alSym("set!"), alSym("sent"), []any{alSym("+"), alSym("sent"), alSym("w")}},
						},
					},
					[]any{alSym("tailcall"), "rt_ffi_i64_to_val", alSym("sent")},
				},
			},
		},
	}
}

// Return linearizable --lib lifecycle routines (rt_lib_lifecycle_lock, init, attach, detach, shutdown, last_error).
func xaAirRtPalLibRoutines() any {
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
					[]any{[]any{alSym("tab"), alSym("i64"), []any{alSym("call"), "rt_pal_mmap_anon_raw", 131072}}},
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
				[]any{[]any{alSym("tab"), alSym("i64"), []any{alSym("call"), "rt_pal_mmap_anon_raw", 131072}}},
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
								[]any{alSym("call-void"), "rt_pal_munmap_raw", alSym("sb"), 131072},
							},
						},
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

// Return the Apple AArch64 machine-level pthread start routine rt_pal_pthread_trampoline (C ABI, x0 = start
// packet) as AArch64 ASM IR: saves x19..x30, unpacks the packet through rt_pal_pthread_trampoline_prep, sets
// x28 = tc, x27 = [tc+16] (hp), x26 = [tc+24] (hl), x19..x22 = nil and a hard-terminated counted frame
// ([x29] = 0, [x29-8] = 0 slots), calls entry(arg), clears the --lib TLS binding, then publishes [tc+192] = 1
// (store-release, last: a reaper or shutdown that sees it may free the TC and delete rt_lib_tc_key) and returns NULL.
// Appended to Apple and Android objects only (never writes TPIDR_EL0, so Bionic's thread pointer stays intact).
func xaAirRtPalA64PthreadTrampIr() any {
	return []any{
		[]any{alSym("lbl"), "rt_pal_pthread_trampoline"},
		[]any{alSym("stp-pre"), 29, 30, 31, -2},
		[]any{alSym("mov-rr"), 29, 31},
		[]any{alSym("stp-pre"), 19, 20, 31, -2},
		[]any{alSym("stp-pre"), 21, 22, 31, -2},
		[]any{alSym("stp-pre"), 23, 24, 31, -2},
		[]any{alSym("stp-pre"), 25, 26, 31, -2},
		[]any{alSym("stp-pre"), 27, 28, 31, -2},
		[]any{alSym("sub-i"), 31, 31, 48},
		[]any{alSym("add-i"), 1, 31, 0},
		[]any{alSym("bl"), "rt_pal_pthread_trampoline_prep"},
		[]any{alSym("ldr-x"), 9, 31, 0},
		[]any{alSym("ldr-x"), 0, 31, 8},
		[]any{alSym("ldr-x"), 28, 31, 16},
		[]any{alSym("str-x"), 28, 28, 0},
		[]any{alSym("ldr-x"), 27, 28, 16},
		[]any{alSym("ldr-x"), 26, 28, 24},
		[]any{alSym("movz"), 19, 7, 0},
		[]any{alSym("movz"), 20, 7, 0},
		[]any{alSym("movz"), 21, 7, 0},
		[]any{alSym("movz"), 22, 7, 0},
		[]any{alSym("add-i"), 29, 31, 40},
		[]any{alSym("str-x"), 31, 29, 0},
		[]any{alSym("stur-x"), 31, 29, -8},
		[]any{alSym("blr"), 9},
		[]any{alSym("ldr-x"), 0, 31, 24},
		[]any{alSym("bl"), "rt_pal_pthread_trampoline_fini"},
		[]any{alSym("ldr-x"), 16, 31, 16},
		[]any{alSym("add-i"), 16, 16, 192},
		[]any{alSym("movz"), 17, 1, 0},
		[]any{alSym("stlr-x"), 17, 16},
		[]any{alSym("add-i"), 31, 31, 48},
		[]any{alSym("ldp-post"), 27, 28, 31, 2},
		[]any{alSym("ldp-post"), 25, 26, 31, 2},
		[]any{alSym("ldp-post"), 23, 24, 31, 2},
		[]any{alSym("ldp-post"), 21, 22, 31, 2},
		[]any{alSym("ldp-post"), 19, 20, 31, 2},
		[]any{alSym("ldp-post"), 29, 30, 31, 2},
		[]any{alSym("movz"), 0, 0, 0},
		[]any{alSym("ret")},
	}
}

// Return the x86-64 Android (tc-r15) machine-level pthread start routine rt_pal_pthread_trampoline (SysV C ABI, rdi =
// start packet) as x86-64 IR: saves rbx/rbp/r12..r15, unpacks the packet through rt_pal_pthread_trampoline_prep,
// sets r15 = tc ([tc] = tc), r12 = [tc+16] (hp), r13 = [tc+24] (hl), rbx/r14 = nil and a terminated counted frame
// ([rbp] = 0, [rbp-8] = 0 slots), calls entry(arg), clears the --lib TLS binding, then publishes [tc+192] = 1
// (a plain x86-64 store is a release store; last, since a reaper or shutdown that sees it may free the TC and delete
// rt_lib_tc_key), restores the callee-saved registers and returns NULL. Never touches %gs, FSGSBASE or arch_prctl (Bionic owns the thread's TLS).
func xaAirRtPalX64PthreadTrampIr() any {
	return []any{
		[]any{0, "rt_pal_pthread_trampoline"},
		[]any{18, 3},
		[]any{18, 5},
		[]any{18, 12},
		[]any{18, 13},
		[]any{18, 14},
		[]any{18, 15},
		[]any{12, 4, 40},
		[]any{1, 6, 4},
		[]any{9, "rt_pal_pthread_trampoline_prep"},
		[]any{2, 15, 4, 16},
		[]any{3, 15, 0, 15},
		[]any{2, 12, 15, 16},
		[]any{2, 13, 15, 24},
		[]any{4, 3, 7},
		[]any{4, 14, 7},
		[]any{2, 0, 4, 0},
		[]any{2, 7, 4, 8},
		[]any{20, 0},
		[]any{1, 5, 4},
		[]any{20, 0},
		[]any{59, 0},
		[]any{11, 4, 16},
		[]any{2, 7, 4, 24},
		[]any{9, "rt_pal_pthread_trampoline_fini"},
		[]any{2, 10, 4, 16},
		[]any{4, 11, 1},
		[]any{3, 10, 192, 11},
		[]any{11, 4, 40},
		[]any{19, 15},
		[]any{19, 14},
		[]any{19, 13},
		[]any{19, 12},
		[]any{19, 5},
		[]any{19, 3},
		[]any{163, 0, 0},
		[]any{21},
	}
}

// Drop the fail-closed AIR rt_pal_pthread_trampoline from a lowered runtime function list, for object writers
// that append the machine-level trampoline (xa-air-rt-pal-a64-pthread-tramp-ir, xa-air-rt-pal-x64-pthread-tramp-ir)
// under the same label.
func xaAirRtPalDropFallbackTramp(fns any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else if alEqual(xaAirFnName(alHead(fns)), "rt_pal_pthread_trampoline") {
		return xaAirRtPalDropFallbackTramp(alTail(fns), acc)
	} else {
		return xaAirRtPalDropFallbackTramp(alTail(fns), alCons(alHead(fns), acc))
	}
}

// Zero-copy FFI scan, span-eq & short-span memcpy routines (tier-1 sandbox=2 gated, bounds/wrap checked).
func xaAirRtPalFfiScanRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_ffi_memcpy_raw",
			[]any{
				[]any{alSym("d"), alSym("i64")},
				[]any{alSym("s"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("n"), 32},
				[]any{
					alSym("progn"),
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("d")},
						[]any{alSym("i64->ptr"), alSym("s")},
						alSym("n"),
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("n"), 3}}},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<="), alSym("n"), 0},
				[]any{alSym("ret"), []any{alSym("fix-word"), 0}},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("d")}},
					[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("s")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<="), alSym("n"), 8},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("n"), 1},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("dp"),
									0,
									[]any{alSym("load"), alSym("i8"), alSym("sp"), 0},
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), 8}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("n"), 2},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i16"),
									alSym("dp"),
									0,
									[]any{alSym("load"), alSym("i16"), alSym("sp"), 0},
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), 16}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("n"), 3},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("h"), alSym("i16"), []any{alSym("load"), alSym("i16"), alSym("sp"), 0}},
									[]any{alSym("b"), alSym("i8"), []any{alSym("load"), alSym("i8"), alSym("sp"), 2}},
								},
								[]any{alSym("store"), alSym("i16"), alSym("dp"), 0, alSym("h")},
								[]any{alSym("store"), alSym("i8"), alSym("dp"), 2, alSym("b")},
								[]any{alSym("ret"), []any{alSym("fix-word"), 24}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("n"), 4},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i32"),
									alSym("dp"),
									0,
									[]any{alSym("load"), alSym("i32"), alSym("sp"), 0},
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), 32}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("a0"), alSym("i32"), []any{alSym("load"), alSym("i32"), alSym("sp"), 0}},
								[]any{
									alSym("a1"),
									alSym("i32"),
									[]any{alSym("load"), alSym("i32"), alSym("sp"), []any{alSym("-"), alSym("n"), 4}},
								},
							},
							[]any{alSym("store"), alSym("i32"), alSym("dp"), 0, alSym("a0")},
							[]any{alSym("store"), alSym("i32"), alSym("dp"), []any{alSym("-"), alSym("n"), 4}, alSym("a1")},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("n"), 3}}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<="), alSym("n"), 16},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("b0"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}},
							[]any{
								alSym("b1"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), alSym("sp"), []any{alSym("-"), alSym("n"), 8}},
							},
						},
						[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("b0")},
						[]any{alSym("store"), alSym("i64"), alSym("dp"), []any{alSym("-"), alSym("n"), 8}, alSym("b1")},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("n"), 3}}},
					},
				},
				[]any{
					alSym("impl"),
					[]any{
						alSym("x86-64"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("v0"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), 0},
								},
								[]any{
									alSym("v1"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{
										alSym("vload"),
										[]any{alSym("vec"), alSym("i8"), 16},
										alSym("sp"),
										[]any{alSym("-"), alSym("n"), 16},
									},
								},
							},
							[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("dp"), 0, alSym("v0")},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("i8"), 16},
								alSym("dp"),
								[]any{alSym("-"), alSym("n"), 16},
								alSym("v1"),
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("n"), 3}}},
						},
					},
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("v0"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), 0},
								},
								[]any{
									alSym("v1"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{
										alSym("vload"),
										[]any{alSym("vec"), alSym("i8"), 16},
										alSym("sp"),
										[]any{alSym("-"), alSym("n"), 16},
									},
								},
							},
							[]any{alSym("vstore"), []any{alSym("vec"), alSym("i8"), 16}, alSym("dp"), 0, alSym("v0")},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("i8"), 16},
								alSym("dp"),
								[]any{alSym("-"), alSym("n"), 16},
								alSym("v1"),
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("n"), 3}}},
						},
					},
					[]any{
						alSym("portable"),
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("q0"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}},
								[]any{alSym("q1"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 8}},
								[]any{
									alSym("q2"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), alSym("sp"), []any{alSym("-"), alSym("n"), 16}},
								},
								[]any{
									alSym("q3"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), alSym("sp"), []any{alSym("-"), alSym("n"), 8}},
								},
							},
							[]any{alSym("store"), alSym("i64"), alSym("dp"), 0, alSym("q0")},
							[]any{alSym("store"), alSym("i64"), alSym("dp"), 8, alSym("q1")},
							[]any{alSym("store"), alSym("i64"), alSym("dp"), []any{alSym("-"), alSym("n"), 16}, alSym("q2")},
							[]any{alSym("store"), alSym("i64"), alSym("dp"), []any{alSym("-"), alSym("n"), 8}, alSym("q3")},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("n"), 3}}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_find_json_special",
			[]any{
				[]any{alSym("pv"), alSym("val")},
				[]any{alSym("sv"), alSym("val")},
				[]any{alSym("ev"), alSym("val")},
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
				alSym("let"),
				[]any{
					[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("pv")}},
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("sv")}},
					[]any{alSym("we"), alSym("i64"), []any{alSym("val->i64"), alSym("ev")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{alSym("or"), []any{alSym("or"), alSym("wp"), alSym("ws")}, alSym("we")},
								7,
							},
							0,
						},
						[]any{alSym(">"), alSym("wp"), 0},
						[]any{alSym(">="), alSym("ws"), 0},
						[]any{alSym(">="), alSym("we"), alSym("ws")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("p"), alSym("i64"), []any{alSym("shr"), alSym("wp"), 3}},
							[]any{alSym("lo"), alSym("i64"), []any{alSym("shr"), alSym("ws"), 3}},
							[]any{alSym("hi"), alSym("i64"), []any{alSym("shr"), alSym("we"), 3}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u<="), alSym("hi"), 268435456},
								[]any{alSym("u>="), []any{alSym("+"), alSym("p"), alSym("hi")}, alSym("p")},
							},
							[]any{alSym("tailcall"), "rt_w1d_json_special", alSym("p"), alSym("lo"), alSym("hi")},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("lo"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("sv")}},
					[]any{alSym("hi"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("ev")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("p"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("lo"), 0},
							[]any{alSym("<"), alSym("hi"), alSym("lo")},
						},
						[]any{alSym("u>"), alSym("hi"), 268435456},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("hi"), 0},
					[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), alSym("hi")},
				},
				[]any{alSym("tailcall"), "rt_w1d_json_special", alSym("p"), alSym("lo"), alSym("hi")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_skip_json_ws",
			[]any{
				[]any{alSym("pv"), alSym("val")},
				[]any{alSym("sv"), alSym("val")},
				[]any{alSym("ev"), alSym("val")},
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
				alSym("let"),
				[]any{
					[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("pv")}},
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("sv")}},
					[]any{alSym("we"), alSym("i64"), []any{alSym("val->i64"), alSym("ev")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{alSym("or"), []any{alSym("or"), alSym("wp"), alSym("ws")}, alSym("we")},
								7,
							},
							0,
						},
						[]any{alSym(">"), alSym("wp"), 0},
						[]any{alSym(">="), alSym("ws"), 0},
						[]any{alSym(">="), alSym("we"), alSym("ws")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("p"), alSym("i64"), []any{alSym("shr"), alSym("wp"), 3}},
							[]any{alSym("lo"), alSym("i64"), []any{alSym("shr"), alSym("ws"), 3}},
							[]any{alSym("hi"), alSym("i64"), []any{alSym("shr"), alSym("we"), 3}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u<="), alSym("hi"), 268435456},
								[]any{alSym("u>="), []any{alSym("+"), alSym("p"), alSym("hi")}, alSym("p")},
							},
							[]any{alSym("tailcall"), "rt_w1d_skip_ws_rest", alSym("p"), alSym("lo"), alSym("hi")},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
					[]any{alSym("lo"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("sv")}},
					[]any{alSym("hi"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("ev")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("p"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("lo"), 0},
							[]any{alSym("<"), alSym("hi"), alSym("lo")},
						},
						[]any{alSym("u>"), alSym("hi"), 268435456},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("hi"), 0},
					[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), alSym("hi")},
				},
				[]any{alSym("tailcall"), "rt_w1d_skip_ws_rest", alSym("p"), alSym("lo"), alSym("hi")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_span_eq",
			[]any{
				[]any{alSym("pv"), alSym("val")},
				[]any{alSym("offv"), alSym("val")},
				[]any{alSym("litv"), alSym("val")},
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
				alSym("let"),
				[]any{[]any{alSym("wl"), alSym("i64"), []any{alSym("val->i64"), alSym("litv")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wl"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("pv")}},
						[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("offv")}},
						[]any{alSym("lobj"), alSym("i64"), []any{alSym("-"), alSym("wl"), 2}},
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("lobj")}, 8},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), []any{alSym("and"), []any{alSym("or"), alSym("wp"), alSym("wo")}, 7}, 0},
							[]any{alSym(">"), alSym("wp"), 0},
							[]any{alSym(">="), alSym("wo"), 0},
							[]any{alSym("u<="), alSym("n"), 268435456},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("p"), alSym("i64"), []any{alSym("shr"), alSym("wp"), 3}},
								[]any{alSym("off"), alSym("i64"), []any{alSym("shr"), alSym("wo"), 3}},
								[]any{alSym("addr"), alSym("i64"), []any{alSym("+"), alSym("p"), alSym("off")}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("u>="), alSym("addr"), alSym("p")},
									[]any{alSym("u>="), []any{alSym("+"), alSym("addr"), alSym("n")}, alSym("addr")},
								},
								[]any{
									alSym("tailcall"),
									"rt_w1d_eq_bytes_val",
									alSym("addr"),
									alSym("n"),
									[]any{alSym("+"), alSym("lobj"), 16},
									alSym("n"),
								},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("pv")}},
							[]any{alSym("off"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("offv")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("p"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("off"), 0},
								[]any{alSym("u>"), alSym("n"), 268435456},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("addr"),
									alSym("i64"),
									[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("p"), alSym("off")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("n"), 0},
								[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("addr"), alSym("n")},
							},
							[]any{
								alSym("tailcall"),
								"rt_w1d_eq_bytes_val",
								alSym("addr"),
								alSym("n"),
								[]any{alSym("+"), alSym("lobj"), 16},
								alSym("n"),
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_ffi_copy_at",
			[]any{
				[]any{alSym("dpv"), alSym("val")},
				[]any{alSym("dov"), alSym("val")},
				[]any{alSym("spv"), alSym("val")},
				[]any{alSym("sov"), alSym("val")},
				[]any{alSym("nv"), alSym("val")},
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
				alSym("let"),
				[]any{
					[]any{alSym("wdp"), alSym("i64"), []any{alSym("val->i64"), alSym("dpv")}},
					[]any{alSym("wdo"), alSym("i64"), []any{alSym("val->i64"), alSym("dov")}},
					[]any{alSym("wsp"), alSym("i64"), []any{alSym("val->i64"), alSym("spv")}},
					[]any{alSym("wso"), alSym("i64"), []any{alSym("val->i64"), alSym("sov")}},
					[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("nv")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{
									alSym("or"),
									[]any{
										alSym("or"),
										[]any{alSym("or"), alSym("wdp"), alSym("wdo")},
										[]any{alSym("or"), alSym("wsp"), alSym("wso")},
									},
									alSym("wn"),
								},
								7,
							},
							0,
						},
						[]any{alSym(">"), alSym("wdp"), 0},
						[]any{alSym(">"), alSym("wsp"), 0},
						[]any{alSym(">="), alSym("wn"), 0},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("dp"), alSym("i64"), []any{alSym("shr"), alSym("wdp"), 3}},
							[]any{alSym("doff"), alSym("i64"), []any{alSym("sar"), alSym("wdo"), 3}},
							[]any{alSym("sp"), alSym("i64"), []any{alSym("shr"), alSym("wsp"), 3}},
							[]any{alSym("soff"), alSym("i64"), []any{alSym("sar"), alSym("wso"), 3}},
							[]any{alSym("n"), alSym("i64"), []any{alSym("shr"), alSym("wn"), 3}},
							[]any{alSym("d"), alSym("i64"), []any{alSym("+"), alSym("dp"), alSym("doff")}},
							[]any{alSym("s"), alSym("i64"), []any{alSym("+"), alSym("sp"), alSym("soff")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("u<="), alSym("n"), 268435456},
								[]any{alSym(">"), alSym("d"), 0},
								[]any{alSym(">"), alSym("s"), 0},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("doff"), 0},
									[]any{alSym("u>="), alSym("d"), alSym("dp")},
									[]any{alSym("u<"), alSym("d"), alSym("dp")},
								},
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("soff"), 0},
									[]any{alSym("u>="), alSym("s"), alSym("sp")},
									[]any{alSym("u<"), alSym("s"), alSym("sp")},
								},
								[]any{alSym("u>="), []any{alSym("+"), alSym("d"), alSym("n")}, alSym("d")},
								[]any{alSym("u>="), []any{alSym("+"), alSym("s"), alSym("n")}, alSym("s")},
							},
							[]any{alSym("tailcall"), "rt_ffi_memcpy_raw", alSym("d"), alSym("s"), alSym("n")},
						},
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("dp"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("dpv")}},
					[]any{alSym("doff"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("dov")}},
					[]any{alSym("sp"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_u64", alSym("spv")}},
					[]any{alSym("soff"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("sov")}},
					[]any{alSym("n"), alSym("i64"), []any{alSym("call"), "rt_ffi_val_to_i64", alSym("nv")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("dp"), 0}, []any{alSym("=="), alSym("sp"), 0}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("u>"), alSym("n"), 268435456}},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_oob"}},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("d"),
							alSym("i64"),
							[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("dp"), alSym("doff")},
						},
						[]any{
							alSym("s"),
							alSym("i64"),
							[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("sp"), alSym("soff")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("d"), 0}, []any{alSym("=="), alSym("s"), 0}},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_ffi_trap_msg", []any{alSym("data"), "rt_d_ffi_null_ptr"}},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("d"), alSym("n")},
							[]any{alSym("call"), "rt_ffi_ptr_add_raw", alSym("s"), alSym("n")},
						},
					},
					[]any{alSym("tailcall"), "rt_ffi_memcpy_raw", alSym("d"), alSym("s"), alSym("n")},
				},
			},
		},
	}
}

// Return the complete list of Alien-S v2 PAL, FFI, and --lib lifecycle runtime routines.
func xaAirRtPalRoutines() any {
	return xaAirRtPalConcat(
		[]any{
			xaAirRtPalCoreRoutines(),
			xaAirRtPalFsRoutines(),
			xaAirRtPalSyncNetRoutines(),
			xaAirRtPalCompatRoutines(),
			xaAirRtPalFfiRoutines(),
			xaAirRtPalFfiScanRoutines(),
			xaAirRtPalLibRoutines(),
		},
	)
}

