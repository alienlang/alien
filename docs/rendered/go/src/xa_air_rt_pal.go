// [Alien pure view (go) | 40 fns, 0 structs | 0 effectful]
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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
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

// Extract k little-endian bytes from an unsigned 64-bit integer for static table emission.
// local
func xaAirRtPalU64Bytes(v any, k any, acc any) any {
	if (k <= 0) {
		return reverse(acc)
	} else {
		q := alDiv(v, 256)
		return xaAirRtPalU64Bytes(q, (k - 1), alCons((v - (q * 256)), acc))
	}
}

// Flatten a list of 64-bit unsigned words into contiguous little-endian raw bytes.
// local
func xaAirRtPalU64sBytes(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		bs := xaAirRtPalU64Bytes(alHead(xs), 8, nil)
		return xaAirRtPalU64sBytes(alTail(xs), xaRevPrepend(bs, acc))
	}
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
		[]any{
			alSym("data"),
			"rt_d_ffi_state_thread",
			"string",
			"FFI: ffi-state-get/set requires main thread\n",
		},
		[]any{alSym("data"), "rt_d_ffi_bmi2_flags", "raw", []any{0, 0, 0, 0, 0, 0, 0, 0}},
		[]any{
			alSym("data"),
			"rt_d_pow10_16",
			"raw",
			xaAirRtPalU64sBytes(
				[]any{
					4607182418800017408,
					4621819117588971520,
					4636737291354636288,
					4652007308841189376,
					4666723172467343360,
					4681608360884174848,
					4696837146684686336,
					4711630319722168320,
					4726483295884279808,
					4741671816366391296,
					4756540486875873280,
					4771362005757984768,
					4786511204640096256,
					4801453603149578240,
					4816244402031689728,
					4831355200913801216,
				},
				nil,
			),
		},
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

// Probe FSGSBASE and translate PAL open flags to native flag bits.
// local
func xaAirRtPalCoreOpenFlags() any {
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
	}
}

// Normalize host errno values for guarded and raw callers.
// local
func xaAirRtPalCoreErrno() any {
	return []any{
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
	}
}

// Provide PAL mappings, page advice, protection, and JIT memory primitives.
// local
func xaAirRtPalCoreMemory() any {
	return []any{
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
			"rt_pal_mlock",
			[]any{[]any{alSym("addr"), alSym("i64")}, []any{alSym("sz"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("apple"), []any{alSym("ret"), -38}},
				[]any{alSym("windows"), []any{alSym("ret"), -38}},
				[]any{
					alSym("portable"),
					[]any{alSym("ret"), []any{alSym("sys"), alSym("mlock"), alSym("addr"), alSym("sz")}},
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

// Return PAL flag translation, 4-class error normalization, and memory management routines.
func xaAirRtPalCoreRoutines() any {
	__th_1 := xaAirRtPalCoreMemory()
	__th_2 := xaAppendFast(xaAirRtPalCoreErrno(), __th_1)
	return xaAppendFast(xaAirRtPalCoreOpenFlags(), __th_2)
}

// Provide fd I/O and normalize path and fd stat results.
// local
func xaAirRtPalFsFileIo() any {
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
	}
}

// Wrap path operations and descriptor flag changes in the PAL ABI.
// local
func xaAirRtPalFsPathsAndFlags() any {
	return []any{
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
	}
}

// Provide clocks, RNG, exit, pipes, and executable path lookup.
// local
func xaAirRtPalFsProcessBasics() any {
	return []any{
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
	}
}

// Enumerate directory entries through the native filesystem ABI.
// local
func xaAirRtPalFsDirectoryList() any {
	return []any{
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
	}
}

// Provide process spawning and PATH-based executable lookup.
// local
func xaAirRtPalFsSpawn() any {
	return []any{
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

// Return PAL file, filesystem, time, RNG, and process routines.
func xaAirRtPalFsRoutines() any {
	__th_1 := xaAirRtPalFsSpawn()
	__th_2 := xaAppendFast(xaAirRtPalFsDirectoryList(), __th_1)
	__th_3 := xaAppendFast(xaAirRtPalFsProcessBasics(), __th_2)
	__th_4 := xaAppendFast(xaAirRtPalFsPathsAndFlags(), __th_3)
	return xaAppendFast(xaAirRtPalFsFileIo(), __th_4)
}

// Provide basic thread creation, handle lookup, and joins.
// local
func xaAirRtPalSyncNetThreads() any {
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
	}
}

// Provide pthread trampoline setup, teardown, and the fail-closed fallback.
// local
func xaAirRtPalSyncNetTrampoline() any {
	return []any{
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
	}
}

// Start runtime threads with a thread context and optional join handle.
// local
func xaAirRtPalSyncNetSpawnTc() any {
	return []any{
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
	}
}

// Expose thread identity, stack bounds, and scheduler yield.
// local
func xaAirRtPalSyncNetStackAndYield() any {
	return []any{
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
	}
}

// Provide futex setup, teardown, wait, and wake across native ABIs.
// local
func xaAirRtPalSyncNetFutex() any {
	return []any{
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
	}
}

// Translate socket address buffers between the PAL and Darwin layouts.
// local
func xaAirRtPalSyncNetSockaddr() any {
	return []any{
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
	}
}

// Provide socket creation and connection setup on each native ABI.
// local
func xaAirRtPalSyncNetConnections() any {
	return []any{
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
	}
}

// Provide socket message I/O and map Darwin socket option numbers.
// local
func xaAirRtPalSyncNetMessages() any {
	return []any{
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
	}
}

// Provide socket option access, name queries, shutdown, and polling.
// local
func xaAirRtPalSyncNetOptionsAndPoll() any {
	return []any{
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

// Return PAL threading, stack bounds, Darwin 64-bucket futex parking table, and socket routines.
func xaAirRtPalSyncNetRoutines() any {
	__th_1 := xaAirRtPalSyncNetOptionsAndPoll()
	__th_2 := xaAppendFast(xaAirRtPalSyncNetMessages(), __th_1)
	__th_3 := xaAppendFast(xaAirRtPalSyncNetConnections(), __th_2)
	__th_4 := xaAppendFast(xaAirRtPalSyncNetSockaddr(), __th_3)
	__th_5 := xaAppendFast(xaAirRtPalSyncNetFutex(), __th_4)
	__th_6 := xaAppendFast(xaAirRtPalSyncNetStackAndYield(), __th_5)
	__th_7 := xaAppendFast(xaAirRtPalSyncNetSpawnTc(), __th_6)
	__th_8 := xaAppendFast(xaAirRtPalSyncNetTrampoline(), __th_7)
	return xaAppendFast(xaAirRtPalSyncNetThreads(), __th_8)
}

// Bridge Linux memory, open, RNG, clock, and futex calls to native APIs.
// local
func xaAirRtPalCompatMemoryAndTime() any {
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
	}
}

// Bridge legacy fd, polling, and path operations to native APIs.
// local
func xaAirRtPalCompatFdAndPaths() any {
	return []any{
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
	}
}

// Bridge wait, signal delivery, and descriptor calls; supply ENOSYS stubs.
// local
func xaAirRtPalCompatProcess() any {
	return []any{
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
			"rt_pal_sys_enosys6",
			[]any{
				[]any{alSym("a0"), alSym("i64")},
				[]any{alSym("a1"), alSym("i64")},
				[]any{alSym("a2"), alSym("i64")},
				[]any{alSym("a3"), alSym("i64")},
				[]any{alSym("a4"), alSym("i64")},
				[]any{alSym("a5"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), -38},
		},
	}
}

// Translate resource IDs, signals, masks, and sigaction layouts.
// local
func xaAirRtPalCompatSignalLayout() any {
	return []any{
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
	}
}

// Bridge resource limit queries and Linux stat layouts to native APIs.
// local
func xaAirRtPalCompatLimitsAndStat() any {
	return []any{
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

// Return Apple syscall compatibility bridges used when legacy Linux (sys ...) forms lower on Darwin/iOS.
func xaAirRtPalCompatRoutines() any {
	__th_1 := xaAirRtPalCompatLimitsAndStat()
	__th_2 := xaAppendFast(xaAirRtPalCompatSignalLayout(), __th_1)
	__th_3 := xaAppendFast(xaAirRtPalCompatProcess(), __th_2)
	__th_4 := xaAppendFast(xaAirRtPalCompatFdAndPaths(), __th_3)
	return xaAppendFast(xaAirRtPalCompatMemoryAndTime(), __th_4)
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

