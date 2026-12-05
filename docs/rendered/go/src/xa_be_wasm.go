// [Alien pure view (go) | 316 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }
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
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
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
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m map[any]any, k any) any { return m[k] }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alBigInt(s string) any { return s } // arbitrary-precision Alien integer

// Thread-context base address (TC slots of docs/AIR.md Appendix B, 128 KiB).
func xaBeWasmTcBase() any {
	return 4096
}

// Lowest address of the shadow root stack (1 MiB, grows down from xa-be-wasm-shadow-hi).
func xaBeWasmShadowLo() any {
	return 135168
}

// One-past-highest shadow stack address (initial $ssp).
func xaBeWasmShadowHi() any {
	return 1183744
}

// Output capture buffer used by wasm32-unknown-unknown writes (1 MiB).
func xaBeWasmOutbuf() any {
	return 1183744
}

// Output capture buffer capacity in bytes.
func xaBeWasmOutbufCap() any {
	return 1048576
}

// NUL-terminated last-error buffer returned by `alien_last_error` (4 KiB).
func xaBeWasmLasterr() any {
	return 2232320
}

// Scratch cells for capture length, exit code, WASI ciovec, errno scratch and the clock result.
func xaBeWasmScratch() any {
	return 2236416
}

// Base address of the static data image (runtime + user data).
func xaBeWasmDataBase() any {
	return 2240512
}

// Initial extent of the non-moving host FFI exchange arena, placed right after static data.
func xaBeWasmFfiSize() any {
	return 4194304
}

// Maximum linear memory pages (256 MiB ceiling).
func xaBeWasmMaxPages() any {
	return 4096
}

// Global index of the heap pointer ($hp).
func xaBeWasmGHp() any {
	return 0
}

// Global index of the heap limit ($hl).
func xaBeWasmGHl() any {
	return 1
}

// Global index of the current shadow frame pointer ($fp, 0 = none).
func xaBeWasmGFp() any {
	return 2
}

// Global index of the shadow stack pointer ($ssp, lowest used byte).
func xaBeWasmGSsp() any {
	return 3
}

// Global index of the current closure ($clo, read by l.clo.self).
func xaBeWasmGClo() any {
	return 4
}

// Global index of the dynamic result count ($mvn, i32).
func xaBeWasmGMvn() any {
	return 5
}

// Global index of extra result register k (1..7).
func xaBeWasmGMv(k any) any {
	return alWrap((5 + k))
}

// Global index of the memory limit minus the 4 KiB guard ($memlim4k, i64).
func xaBeWasmGMemlim() any {
	return 13
}

// Global index of the runtime-initialized flag ($inited, i32).
func xaBeWasmGInited() any {
	return 14
}

// Global index of the FFI arena bump pointer ($ffibrk, i64).
func xaBeWasmGFfibrk() any {
	return 15
}

// Global index of the FFI arena end ($ffiend, i64).
func xaBeWasmGFfiend() any {
	return 16
}

// Global index of the allocation stress flag (i32, off by default).
func xaBeWasmGGcStress() any {
	return 17
}

// Global index of the number of collections requested by the stress flag.
func xaBeWasmGGcStressCount() any {
	return 18
}

// Global index of the in-wasm flag ($act, i32): set while an export-c wrapper or the entry point runs wasm code and
// cleared around host import calls, so a host entry that still finds it set knows an uncatchable trap killed the
// previous activation.
func xaBeWasmGAct() any {
	return 19
}

// Global index of the innermost suspended host import record ($imp_rec, i64 shadow-stack address, 0 = none).
func xaBeWasmGImpRec() any {
	return 20
}

// Lowest shadow-stack address ordinary functions may allocate down to; the 64 KiB red zone below it is reserved for
// noguard runtime routines (the fatal-error path) so reporting an overflow never needs more stack.
func xaBeWasmShadowSoft() any {
	return alWrap((xaBeWasmShadowLo() + 65536))
}

// Absolute address of the with-arena depth TC slot (TC[65496]).
func xaBeWasmTcArenaDepth() any {
	return alWrap((xaBeWasmTcBase() + 65496))
}

// Absolute address of the FFI cleanup list head TC slot (TC[70064], ffi-cleanup-top).
func xaBeWasmTcFfiTop() any {
	return alWrap((xaBeWasmTcBase() + 70064))
}

// Absolute address of the c-str scratch arena top offset (TC[70080]).
func xaBeWasmTcCstrTop() any {
	return alWrap((xaBeWasmTcBase() + 70080))
}

// Bytes of a host import record on the shadow stack: {prev record, $fp, arena depth, FFI cleanup head, c-str scratch
// top, $act} at offsets 0..40.
func xaBeWasmHostRecSize() any {
	return 48
}

// Static message reported by rt_wasm_oob_trap (formatted like rt_fatal_str output).
func xaBeWasmMsgOob() any {
	return "LispError: Memory access out of bounds\n"
}

// Static message reported by rt_wasm_stack_trap when the shadow stack floor is reached.
func xaBeWasmMsgStk() any {
	return "LispError: Stack overflow\n"
}

// Type index of the uniform closure signature (env i64, argv i32, argc i32) -> i64.
func xaBeWasmCloType() any {
	return 0
}

// Type index of the empty () -> () signature (exception tags).
func xaBeWasmVoidType() any {
	return 1
}

// Exception tag index used to unwind the wasm stack on process exit (unknown-unknown and lib modes).
func xaBeWasmExitTag() any {
	return 0
}

// Exception tag index used by catch-return / xa-try non-local exits.
func xaBeWasmNlxTag() any {
	return 1
}

// Round up to a multiple of a power-of-two alignment.
func xaBeWasmAlign(n any, a any) any {
	return (alDiv((n + (a - 1)), a) * a)
}

// Thread-last friendly map update (`(->> m (xa-be-wasm-mput k v))` == `(put m k v)`).
func xaBeWasmMput(k any, v any, m any) any {
	return alPut(m, k, v)
}

// Fetch a string-keyed entry from a persistent map context, or nil.
func xaBeWasmMg(m any, k any) any {
	return alGet(m, k)
}

// Concatenate three strings.
func xaBeWasmCat3(a any, b any, c any) any {
	return alCat(a, alCat(b, c))
}

// Prepend every element of a forward list onto a reversed accumulator.
func xaBeWasmRevcat(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaBeWasmRevcat(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Append a reversed-accumulator fragment (newest first) onto another reversed accumulator.
func xaBeWasmAccAppend(fragRev any, acc any) any {
	return xaBeWasmRevcat(reverse(fragRev), acc)
}

// Map an AIR type to its wasm valtype byte (126 i64 for val/int/ptr, 127 i32 for b1, 124 f64, 125 f32, 123 v128).
func xaBeWasmVt(ty any) any {
	s := func() any {
		if stringp(ty) {
			return ty
		} else if symbolp(ty) {
			return alStr(ty)
		} else if pairp(ty) {
			return "vec"
		} else {
			return "val"
		}
	}()
	if alEqual(s, "f64") {
		return 124
	} else if alEqual(s, "f32") {
		return 125
	} else if alEqual(s, "b1") {
		return 127
	} else if alEqual(s, "vec") {
		return 123
	} else {
		return 126
	}
}

// Normalize an AIR type to a plain string name ("vec" for SIMD vector types).
func xaBeWasmTyname(ty any) any {
	if stringp(ty) {
		return ty
	} else if symbolp(ty) {
		return alStr(ty)
	} else if pairp(ty) {
		return "vec"
	} else {
		return "val"
	}
}

// Map an AIR result-type list to the wasm result list (first result only; extras travel in $mv globals).
func xaBeWasmResVts(rets any) any {
	if (rets == nil) {
		return nil
	} else {
		return []any{xaBeWasmVt(alHead(rets))}
	}
}

// Map an AIR parameter list ((name type facts) ...) to wasm valtypes.
func xaBeWasmParamVts(params any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		return xaBeWasmParamVts(alTail(params), alCons(xaBeWasmVt(xaAirVParamType(alHead(params))), acc))
	}
}

// Return a list of n copies of x.
func xaBeWasmRepeat(x any, n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaBeWasmRepeat(x, alWrap((n - 1)), alCons(x, acc))
	}
}

// Push an address placeholder for data label `lbl` + `addend` as an `i64.const` (resolved after data layout).
func xaBeWasmAddr64(lbl any, addend any, acc any) any {
	return alCons([]any{alSym("a64"), lbl, addend}, acc)
}

// Push an address placeholder for data label `lbl` + `addend` as an `i32.const`.
func xaBeWasmAddr32(lbl any, addend any, acc any) any {
	return alCons([]any{alSym("a32"), lbl, addend}, acc)
}

// Expand a reversed body accumulator with address placeholders into a forward byte list using `amap`.
func xaBeWasmResolveBody(rev any, amap any, out any) any {
	if (rev == nil) {
		return out
	} else {
		x := alHead(rev)
		if pairp(x) {
			lbl := nth(1, x)
			a := alGet(amap, lbl)
			_ = func() any { if (a == nil) { return func() any { panic(alCat("xa-be-wasm: unresolved data label ", alStr(lbl))) }() }; return true }()
			v := (a + nth(2, x))
			bs := func() any { if alEq(alHead(x), alSym("a64")) { return xaObjWasmI64Const(v, nil) }; return xaObjWasmI32Const(v, nil) }()
			return xaBeWasmResolveBody(alTail(rev), amap, xaBeWasmRevcat(bs, out))
		} else {
			return xaBeWasmResolveBody(alTail(rev), amap, alCons(x, out))
		}
	}
}

// Return types of the hand-written wasm intrinsics called from Alien-S routines (added to the lowering sigs).
func xaBeWasmIntrinsicSigs(m any) any {
	__th_1 := m
	__th_2 := xaSbPut("rt_wasm_memory_size", []any{"i64"}, __th_1)
	__th_3 := xaSbPut("rt_wasm_memory_grow", []any{"i64"}, __th_2)
	__th_4 := xaSbPut("rt_wasm_host_write", []any{"i64"}, __th_3)
	__th_5 := xaSbPut("rt_wasm_host_read", []any{"i64"}, __th_4)
	__th_6 := xaSbPut("rt_wasm_host_exit", nil, __th_5)
	return xaSbPut("rt_wasm_clock_ns", []any{"i64"}, __th_6)
}

// Wasm emulation of the Linux syscalls the portable runtime issues, plus fail-closed reporting helpers.
func xaBeWasmRtSysRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_wasm_sys_mmap",
			[]any{
				[]any{alSym("addr"), alSym("i64")},
				[]any{alSym("len"), alSym("i64")},
				[]any{alSym("prot"), alSym("i64")},
				[]any{alSym("flags"), alSym("i64")},
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("off"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("!="), alSym("fd"), -1}, []any{alSym("ret"), -19}},
			[]any{alSym("if"), []any{alSym("<="), alSym("len"), 0}, []any{alSym("ret"), -22}},
			[]any{alSym("if"), []any{alSym("u>"), alSym("len"), 1073741824}, []any{alSym("ret"), -12}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("sz"),
						alSym("i64"),
						[]any{alSym("and"), []any{alSym("+"), alSym("len"), 4095}, -4096},
					},
					[]any{alSym("prev"), alSym("i64"), []any{alSym("sym-addr"), "rt_wasm_mm_free"}},
					[]any{
						alSym("cur"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 0},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("cur"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("csz"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
							},
							[]any{
								alSym("nxt"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>="), alSym("csz"), alSym("sz")},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("u>"), alSym("csz"), alSym("sz")},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("rem"), alSym("i64"), []any{alSym("+"), alSym("cur"), alSym("sz")}}},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rem")}, 0, alSym("nxt")},
										[]any{
											alSym("store"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("rem")},
											8,
											[]any{alSym("-"), alSym("csz"), alSym("sz")},
										},
										[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 0, alSym("rem")},
									},
									[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 0, alSym("nxt")},
								},
								[]any{alSym("memset"), []any{alSym("i64->ptr"), alSym("cur")}, 0, alSym("sz")},
								[]any{alSym("ret"), alSym("cur")},
							},
						},
						[]any{alSym("set!"), alSym("prev"), alSym("cur")},
						[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("brk"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_wasm_mm_brk"}},
								0,
							},
						},
						[]any{
							alSym("top"),
							alSym("i64"),
							[]any{alSym("shl"), []any{alSym("call"), "rt_wasm_memory_size"}, 16},
						},
						[]any{alSym("need"), alSym("i64"), []any{alSym("+"), alSym("brk"), alSym("sz")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>"), alSym("need"), alSym("top")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("pages"),
									alSym("i64"),
									[]any{
										alSym("shr"),
										[]any{alSym("-"), []any{alSym("+"), alSym("need"), 65535}, alSym("top")},
										16,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), []any{alSym("call"), "rt_wasm_memory_grow", alSym("pages")}, 0},
								[]any{alSym("ret"), -12},
							},
						},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_wasm_mm_brk"}},
						0,
						alSym("need"),
					},
					[]any{alSym("ret"), alSym("brk")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_sys_munmap",
			[]any{[]any{alSym("addr"), alSym("i64")}, []any{alSym("len"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("or"),
					[]any{alSym("<="), alSym("len"), 0},
					[]any{alSym("!="), []any{alSym("and"), alSym("addr"), 4095}, 0},
				},
				[]any{alSym("ret"), -22},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("sz"),
						alSym("i64"),
						[]any{alSym("and"), []any{alSym("+"), alSym("len"), 4095}, -4096},
					},
					[]any{alSym("head"), alSym("i64"), []any{alSym("sym-addr"), "rt_wasm_mm_free"}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("addr")},
					0,
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("head")}, 0},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("addr")}, 8, alSym("sz")},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("head")}, 0, alSym("addr")},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_sys_write",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("ret"), -22}},
			[]any{alSym("tailcall"), "rt_wasm_host_write", alSym("fd"), alSym("buf"), alSym("n")},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_sys_read",
			[]any{
				[]any{alSym("fd"), alSym("i64")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("<"), alSym("n"), 0}, []any{alSym("ret"), -22}},
			[]any{alSym("tailcall"), "rt_wasm_host_read", alSym("fd"), alSym("buf"), alSym("n")},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_sys_exit_group",
			[]any{[]any{alSym("code"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("call-void"), "rt_wasm_host_exit", alSym("code")},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_sys_exit",
			[]any{[]any{alSym("code"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("call-void"), "rt_wasm_host_exit", alSym("code")},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_sys_clock_gettime",
			[]any{[]any{alSym("clk"), alSym("i64")}, []any{alSym("ts"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ns"), alSym("i64"), []any{alSym("call"), "rt_wasm_clock_ns", alSym("clk")}}},
				[]any{alSym("if"), []any{alSym("<"), alSym("ns"), 0}, []any{alSym("ret"), alSym("ns")}},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("ts")},
					0,
					[]any{alSym("udiv"), alSym("ns"), 1000000000},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("ts")},
					8,
					[]any{alSym("urem"), alSym("ns"), 1000000000},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_retguard",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("code"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
					[]any{
						alSym("kd"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("tg"), 5},
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
							-1,
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("code"), 0}, []any{alSym("ret"), alSym("v")}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 1},
					[]any{
						alSym("progn"),
						[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 0}, []any{alSym("ret"), alSym("v")}},
						[]any{alSym("call-void"), "rt_err_i64_val", alSym("w")},
						[]any{alSym("ret"), alSym("v")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 2},
					[]any{alSym("if"), []any{alSym("=="), alSym("kd"), 216}, []any{alSym("ret"), alSym("v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 3},
					[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 2}, []any{alSym("ret"), alSym("v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 4},
					[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 3}, []any{alSym("ret"), alSym("v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 5},
					[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 1}, []any{alSym("ret"), alSym("v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 6},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("w"), 7}, []any{alSym("=="), alSym("tg"), 1}},
						[]any{alSym("ret"), alSym("v")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 7},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("kd"), 104},
							[]any{alSym("=="), alSym("kd"), 120},
							[]any{alSym("=="), alSym("kd"), 152},
						},
						[]any{alSym("ret"), alSym("v")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 8},
					[]any{alSym("if"), []any{alSym("=="), alSym("kd"), 168}, []any{alSym("ret"), alSym("v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 9},
					[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 4}, []any{alSym("ret"), alSym("v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 10},
					[]any{alSym("if"), []any{alSym("=="), alSym("kd"), 200}, []any{alSym("ret"), alSym("v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 11},
					[]any{alSym("if"), []any{alSym("=="), alSym("kd"), 72}, []any{alSym("ret"), alSym("v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 12},
					[]any{alSym("if"), []any{alSym("=="), alSym("kd"), 136}, []any{alSym("ret"), alSym("v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 13},
					[]any{alSym("if"), []any{alSym("=="), alSym("kd"), 56}, []any{alSym("ret"), alSym("v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 14},
					[]any{alSym("if"), []any{alSym("=="), alSym("kd"), 88}, []any{alSym("ret"), alSym("v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 15},
					[]any{alSym("if"), []any{alSym("=="), alSym("kd"), 184}, []any{alSym("ret"), alSym("v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 16},
					[]any{alSym("if"), []any{alSym("=="), alSym("kd"), 248}, []any{alSym("ret"), alSym("v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 17},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("tg"), 0},
							[]any{alSym("=="), alSym("tg"), 6},
							[]any{alSym("=="), alSym("kd"), 216},
						},
						[]any{alSym("ret"), alSym("v")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 18},
					[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 6}, []any{alSym("ret"), alSym("v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 19},
					[]any{alSym("if"), []any{alSym("=="), alSym("kd"), 176}, []any{alSym("ret"), alSym("v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 20},
					[]any{alSym("if"), []any{alSym("=="), alSym("kd"), 120}, []any{alSym("ret"), alSym("v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("code"), 21},
					[]any{alSym("if"), []any{alSym("=="), alSym("kd"), 152}, []any{alSym("ret"), alSym("v")}},
				},
				[]any{alSym("call-void"), "rt_err_type"},
				[]any{alSym("ret"), alSym("v")},
			},
		},
	}
}

// Wasm replacements for portable runtime routines whose portable bodies need host libc or native stacks.
func xaBeWasmRtOverrideRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_pal_stack_limit_raw",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{alSym("ret"), 266240},
		},
		[]any{
			alSym("routine"),
			"rt_pal_stack_limit",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), 266240},
		},
		[]any{
			alSym("routine"),
			"rt_b_sys_time_ns",
			nil,
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w1s_chk_cap", 1},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ns"), alSym("i64"), []any{alSym("call"), "rt_wasm_clock_ns", 1}}},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("ns"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_w1s_io_err"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("sar"), []any{alSym("shl"), alSym("ns"), 3}, 3}, alSym("ns")},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("ns"), 3}}},
				},
				[]any{alSym("tailcall"), "rt_u64_to_val", alSym("ns")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_print_backtrace",
			nil,
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("routine"),
			"rt_pal_init_fsgsbase",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_sigaction_ign_pipe",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("ret")},
		},
		[]any{
			alSym("routine"),
			"rt_init_main_stk",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_main_stk_limit"}},
				0,
				266240,
			},
			[]any{alSym("tc-store"), alSym("stack-limit"), 266240},
			[]any{alSym("ret")},
		},
	}
}

// Collect every SSA variable name referenced by a parsed operand (vars, block refs, switch arms) onto acc.
func xaBeWasmOpVars(op any, acc any) any {
	if (!pairp(op)) {
		return acc
	} else if alEq(alHead(op), alSym("var")) {
		return alCons(nth(1, op), acc)
	} else if alEq(alHead(op), alSym("blk-ref")) {
		return xaBeWasmOpsVars(nth(2, op), acc)
	} else if symbolp(alHead(op)) {
		return xaBeWasmOpsVars(alTail(op), acc)
	} else {
		return xaBeWasmOpsVars(op, acc)
	}
}

// Collect SSA variable names referenced by a list of operands.
func xaBeWasmOpsVars(ops any, acc any) any {
	if (!pairp(ops)) {
		return acc
	} else {
		return xaBeWasmOpsVars(alTail(ops), xaBeWasmOpVars(alHead(ops), acc))
	}
}

// Collect block-ref target names reachable from an operand tree onto acc.
func xaBeWasmOpBrefs(op any, acc any) any {
	if (!pairp(op)) {
		return acc
	} else if alEq(alHead(op), alSym("blk-ref")) {
		return alCons(nth(1, op), acc)
	} else if alEq(alHead(op), alSym("var")) {
		return acc
	} else if symbolp(alHead(op)) {
		return xaBeWasmOpsBrefs(alTail(op), acc)
	} else {
		return xaBeWasmOpsBrefs(op, acc)
	}
}

// Collect block-ref target names from a list of operands.
func xaBeWasmOpsBrefs(ops any, acc any) any {
	if (!pairp(ops)) {
		return acc
	} else {
		return xaBeWasmOpsBrefs(alTail(ops), xaBeWasmOpBrefs(alHead(ops), acc))
	}
}

// Return the successor block names of a terminator (empty for ret/tailcall/trap/unreachable).
func xaBeWasmTermSuccs(tm any) any {
	if (tm == nil) {
		return nil
	} else {
		return reverse(xaBeWasmOpsBrefs(xaAirTermArgs(tm), nil))
	}
}

// Return the AIR type string of a value name from the function value table (defaults to "val").
func xaBeWasmVty(name any, valtbl any) any {
	e := func() any { if (valtbl == nil) { return nil }; return alGet(valtbl, name) }()
	if (e == nil) {
		return "val"
	} else {
		return xaBeWasmTyname(nth(1, e))
	}
}

// Test whether a value name is GC-traced (AIR type val).
func xaBeWasmValP(name any, valtbl any) any {
	return alEqual(xaBeWasmVty(name, valtbl), "val")
}

// Runtime routines proven not to collect (wasm intrinsics, sys emulation, and the AArch64 kit's nogc list).
func xaBeWasmRtNogcP(nm any) any {
	return alOr(
		((alLen(nm) >= 8) &&
			alEqual(alSub(nm, 0, 8), "rt_wasm_") &&
			(!(alEqual(nm, "rt_wasm_retguard")))),
		func() any {
			return alOr(alEqual(nm, "rt_rem_slot"), func() any { return xaBeA64RtNogcP(nm) })
		},
	)
}

// Classify whether an instruction is a GC safepoint (may allocate or move objects).
func xaBeWasmSafepointP(ins any) any {
	op := alStr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	if (alEqual(op, "call") ||
		alEqual(op, "call.u") ||
		alEqual(op, "call.clo") ||
		alEqual(op, "h.mv.call") ||
		alEqual(op, "call.ext") ||
		alEqual(op, "l.alloc") ||
		alEqual(op, "l.alloc.fill") ||
		alEqual(op, "h.arena.enter") ||
		alEqual(op, "h.arena.exit")) {
		return true
	} else if alEqual(op, "h.clo.new") {
		return (xaListLen(args) > 1)
	} else if alEqual(op, "call.rt") {
		nm := xaAirVCalleeName(args)
		return (!(stringp(nm) && alTruthy(xaBeWasmRtNogcP(nm))))
	} else {
		return nil
	}
}

// Val operands that must survive (be reloaded after) a safepoint because the op consumes them after allocating.
func xaBeWasmPostUses(ins any, valtbl any) any {
	op := alStr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	if alEqual(op, "h.clo.new") {
		return xaBeWasmFilterVals(xaBeWasmOpsVars(alTail(args), nil), valtbl, nil)
	} else if alEqual(op, "l.alloc.fill") {
		return xaBeWasmFilterVals(xaBeWasmOpsVars(alTail(alTail(args)), nil), valtbl, nil)
	} else {
		return nil
	}
}

// Keep only val-typed names from a list.
func xaBeWasmFilterVals(names any, valtbl any, acc any) any {
	if (names == nil) {
		return acc
	} else if alTruthy(xaBeWasmValP(alHead(names), valtbl)) {
		return xaBeWasmFilterVals(alTail(names), valtbl, alCons(alHead(names), acc))
	} else {
		return xaBeWasmFilterVals(alTail(names), valtbl, acc)
	}
}

// Add a list of names to a set map.
func xaBeWasmSetAddList(names any, m any) any {
	if (names == nil) {
		return m
	} else {
		return xaBeWasmSetAddList(alTail(names), alPut(m, alHead(names), true))
	}
}

// Remove a list of names from a set map.
func xaBeWasmSetDelList(names any, m any) any {
	if (names == nil) {
		return m
	} else {
		return xaBeWasmSetDelList(alTail(names), alDel(m, alHead(names)))
	}
}

// Union of set maps b into a.
func xaBeWasmSetUnion(a any, b any) any {
	return xaBeWasmSetAddList(mapKeys(b), a)
}

// Names of an instruction's destinations.
func xaBeWasmDstNames(dsts any, acc any) any {
	if (dsts == nil) {
		return reverse(acc)
	} else {
		return xaBeWasmDstNames(alTail(dsts), alCons(xaAirVDstName(alHead(dsts)), acc))
	}
}

// Names of a block's parameters.
func xaBeWasmParamNames(ps any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		return xaBeWasmParamNames(alTail(ps), alCons(xaAirVParamName(alHead(ps)), acc))
	}
}

// Compute (gen . kill) val sets of one block (gen = upward-exposed val uses).
func xaBeWasmBlkGenkill(blk any, valtbl any) any {
	insts := xaAirBlkInsts(blk)
	kill0 := xaBeWasmSetAddList(xaBeWasmParamNames(xaAirBlkParams(blk), nil), map[any]any{})
	r := xaBeWasmGenkillLoop(insts, 0, xaAirVNinsts(insts), valtbl, map[any]any{}, kill0)
	tm := xaAirBlkTerm(blk)
	tuses := func() any { if (tm == nil) { return nil }; return xaBeWasmFilterVals(xaBeWasmOpsVars(xaAirTermArgs(tm), nil), valtbl, nil) }()
	gen := xaBeWasmGenAdd(tuses, alTail(r), alHead(r))
	return alCons(gen, alTail(r))
}

// Add uses not yet killed to gen.
func xaBeWasmGenAdd(uses any, kill any, gen any) any {
	if (uses == nil) {
		return gen
	} else if (!(alGet(kill, alHead(uses)) == nil)) {
		return xaBeWasmGenAdd(alTail(uses), kill, gen)
	} else {
		return xaBeWasmGenAdd(alTail(uses), kill, alPut(gen, alHead(uses), true))
	}
}

// Walk a block's instructions forward accumulating (gen . kill).
func xaBeWasmGenkillLoop(insts any, i any, n any, valtbl any, gen any, kill any) any {
	if (i >= n) {
		return alCons(gen, kill)
	} else {
		ins := xaAirVInstAt(insts, i)
		uses := xaBeWasmFilterVals(xaBeWasmOpsVars(xaAirInstArgs(ins), nil), valtbl, nil)
		gen1 := xaBeWasmGenAdd(uses, kill, gen)
		kill1 := xaBeWasmSetAddList(xaBeWasmDstNames(xaAirInstDsts(ins), nil), kill)
		return xaBeWasmGenkillLoop(insts, alWrap((i + 1)), n, valtbl, gen1, kill1)
	}
}

// Build per-block vectors: names, succ index lists, gen and kill sets.
func xaBeWasmCfgInfo(blks any, valtbl any) any {
	n := xaAirVNblks(blks)
	bidx := xaBeWasmBidxLoop(blks, 0, n, map[any]any{})
	return []any{n, bidx, xaBeWasmBlkInfos(blks, 0, n, bidx, valtbl, map[any]any{})}
}

// Map block names to dispatcher indices.
func xaBeWasmBidxLoop(blks any, i any, n any, m any) any {
	if (i >= n) {
		return m
	} else {
		return xaBeWasmBidxLoop(blks, alWrap((i + 1)), n, alPut(m, xaAirBlkName(xaAirVBlkAt(blks, i)), i))
	}
}

// Per-block (succ-indices gen kill) records as an index-keyed map.
func xaBeWasmBlkInfos(blks any, i any, n any, bidx any, valtbl any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		b := xaAirVBlkAt(blks, i)
		succs := xaBeWasmNamesToIdx(xaBeWasmTermSuccs(xaAirBlkTerm(b)), bidx, nil)
		gk := xaBeWasmBlkGenkill(b, valtbl)
		return xaBeWasmBlkInfos(
			blks,
			alWrap((i + 1)),
			n,
			bidx,
			valtbl,
			alPut(acc, i, []any{succs, alHead(gk), alTail(gk)}),
		)
	}
}

// Translate block names to indices.
func xaBeWasmNamesToIdx(names any, bidx any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		i := alGet(bidx, alHead(names))
		if (i == nil) {
			panic(alCat("xa-be-wasm: unknown block target ", alStr(alHead(names))))
		} else {
			return xaBeWasmNamesToIdx(alTail(names), bidx, alCons(i, acc))
		}
	}
}

// Fetch the live-in set of block i (empty map when not yet computed).
func xaBeWasmSetOf(livein any, i any) any {
	s := alGet(livein, i)
	if (s == nil) {
		return map[any]any{}
	} else {
		return s
	}
}

// Live-out of block i = union of successor live-ins.
func xaBeWasmLiveOut(succs any, livein any, acc any) any {
	if (succs == nil) {
		return acc
	} else {
		return xaBeWasmLiveOut(
			alTail(succs),
			livein,
			xaBeWasmSetUnion(acc, xaBeWasmSetOf(livein, alHead(succs))),
		)
	}
}

// One backward sweep of live-in recomputation; returns (changed-p . livein-vec).
func xaBeWasmLiveSweep(infos any, livein any, i any, changed any) any {
	if (i < 0) {
		return alCons(changed, livein)
	} else {
		inf := alGet(infos, i)
		out := xaBeWasmLiveOut(nth(0, inf), livein, map[any]any{})
		in := xaBeWasmSetUnion(nth(1, inf), xaBeWasmSetDelList(mapKeys(nth(2, inf)), out))
		old := xaBeWasmSetOf(livein, i)
		same := (alLen(mapKeys(in)) == alLen(mapKeys(old)))
		if alTruthy(same) {
			return xaBeWasmLiveSweep(infos, livein, alWrap((i - 1)), changed)
		} else {
			return xaBeWasmLiveSweep(infos, alPut(livein, i, in), alWrap((i - 1)), true)
		}
	}
}

// Iterate live-in sweeps to a fixed point (sets only grow, so equal sizes mean equal sets).
func xaBeWasmLiveFix(infos any, livein any, n any) any {
	r := xaBeWasmLiveSweep(infos, livein, alWrap((n - 1)), nil)
	if alTruthy(alHead(r)) {
		return xaBeWasmLiveFix(infos, alTail(r), n)
	} else {
		return alTail(r)
	}
}

// Backward walk over one block recording, for each safepoint instruction, the val names live across it.
func xaBeWasmAcrossBlk(insts any, i any, live any, valtbl any, bi any, acc any) any {
	if (i < 0) {
		return acc
	} else {
		ins := xaAirVInstAt(insts, i)
		dn := xaBeWasmDstNames(xaAirInstDsts(ins), nil)
		after := xaBeWasmSetDelList(dn, live)
		acc1 := func() any {
			if alTruthy(xaBeWasmSafepointP(ins)) {
				xs := xaBeWasmSetAddList(xaBeWasmPostUses(ins, valtbl), after)
				return alPut(acc, alWrap((alWrap((bi * 100000)) + i)), mapKeys(xs))
			} else {
				return acc
			}
		}()
		uses := xaBeWasmFilterVals(xaBeWasmOpsVars(xaAirInstArgs(ins), nil), valtbl, nil)
		before := xaBeWasmSetAddList(uses, after)
		return xaBeWasmAcrossBlk(insts, alWrap((i - 1)), before, valtbl, bi, acc1)
	}
}

// Compute the across map (key bi*100000+ii -> val names) over all blocks.
func xaBeWasmAcrossAll(blks any, infos any, livein any, i any, n any, valtbl any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		b := xaAirVBlkAt(blks, i)
		inf := alGet(infos, i)
		out := xaBeWasmLiveOut(nth(0, inf), livein, map[any]any{})
		tm := xaAirBlkTerm(b)
		tuses := func() any { if (tm == nil) { return nil }; return xaBeWasmFilterVals(xaBeWasmOpsVars(xaAirTermArgs(tm), nil), valtbl, nil) }()
		live := xaBeWasmSetAddList(tuses, out)
		insts := xaAirBlkInsts(b)
		return xaBeWasmAcrossAll(
			blks,
			infos,
			livein,
			alWrap((i + 1)),
			n,
			valtbl,
			xaBeWasmAcrossBlk(insts, alWrap((xaAirVNinsts(insts) - 1)), live, valtbl, i, acc),
		)
	}
}

// Assign one shadow slot per val name appearing in any across set, returning (slot-map . K).
func xaBeWasmAssignSlots(keys any, across any, m any, k any) any {
	if (keys == nil) {
		return alCons(m, k)
	} else {
		r := xaBeWasmAssignNames(alGet(across, alHead(keys)), m, k)
		return xaBeWasmAssignSlots(alTail(keys), across, alHead(r), alTail(r))
	}
}

// Assign slots to fresh names.
func xaBeWasmAssignNames(names any, m any, k any) any {
	if (names == nil) {
		return alCons(m, k)
	} else if (!(alGet(m, alHead(names)) == nil)) {
		return xaBeWasmAssignNames(alTail(names), m, k)
	} else {
		return xaBeWasmAssignNames(alTail(names), alPut(m, alHead(names), k), alWrap((k + 1)))
	}
}

// Local index of an SSA value in the current function (error when unknown).
func xaBeWasmLoc(name any, fx_2 any) any {
	i := alGet(alGet(fx_2, "loc"), name)
	if (i == nil) {
		panic(alCat("xa-be-wasm: unknown SSA value ", alStr(name), " in ", alStr(alGet(fx_2, "name"))))
	} else {
		return i
	}
}

// Wasm valtype of an SSA value's local.
func xaBeWasmLvt(name any, fx_2 any) any {
	v := alGet(alGet(fx_2, "lvt"), name)
	if (v == nil) {
		return 126
	} else {
		return v
	}
}

// Convert the value on the wasm stack from valtype `from` to valtype `to` (bit-preserving moves).
func xaBeWasmConv(from any, to_2 any, acc any) any {
	if (from == to_2) {
		return acc
	} else if ((from == 127) && (to_2 == 126)) {
		return alCons(173, acc)
	} else if ((from == 126) && (to_2 == 127)) {
		return alCons(167, acc)
	} else if ((from == 126) && (to_2 == 124)) {
		return alCons(191, acc)
	} else if ((from == 124) && (to_2 == 126)) {
		return alCons(189, acc)
	} else if ((from == 126) && (to_2 == 125)) {
		return alCons(190, alCons(167, acc))
	} else if ((from == 125) && (to_2 == 126)) {
		return alCons(172, alCons(188, acc))
	} else if ((from == 127) && (to_2 == 125)) {
		return alCons(190, acc)
	} else if ((from == 125) && (to_2 == 127)) {
		return alCons(188, acc)
	} else if ((from == 124) && (to_2 == 125)) {
		return alCons(182, acc)
	} else if ((from == 125) && (to_2 == 124)) {
		return alCons(187, acc)
	} else if ((from == 127) && (to_2 == 124)) {
		return alCons(191, alCons(173, acc))
	} else if ((from == 124) && (to_2 == 127)) {
		return alCons(167, alCons(189, acc))
	} else {
		panic(alCat("xa-be-wasm: unsupported value conversion ", alStr(from), " -> ", alStr(to_2)))
	}
}

// Load an 8-byte cell at a data label (`i32.const addr; i64.load`).
func xaBeWasmLoadCell(lbl any, acc any) any {
	return xaObjWasmMem(41, 3, 0, xaBeWasmAddr32(lbl, 0, acc))
}

// Decode an imm-f payload string into its IEEE-754 64-bit pattern.
func xaBeWasmFbits(a1 any) any {
	sp := xaBeA64FloatSpecialBits(a1)
	if (!(sp == nil)) {
		return sp
	} else if alTruthy(xaAirHexImmP(a1)) {
		return xaBeA64ParseHexI64(a1)
	} else {
		return xaBeA64F64ToBits(f64(a1))
	}
}

// Allocate a fresh data label with prefix through the cmod id counter, returning (lbl . mc).
func xaBeWasmNewLbl(pfx any, mc any) any {
	lp := xaCmodNextId(alGet(mc, "cmod"))
	cm := alTail(lp)
	return alCons(xaObjSym(pfx, alHead(lp), cm), alPut(mc, "cmod", cm))
}

// Append one data IR record to the cmod data section held in mc.
func xaBeWasmEmitData(rec any, mc any) any {
	return alPut(mc, "cmod", xaCmodEmitData(rec, alGet(mc, "cmod")))
}

// Push a boxed f64 constant (static 16-byte box object, tag 5) as an i64 val.
func xaBeWasmStaticF64Box(bits any, mc any, acc any) any {
	lp := xaBeWasmNewLbl("xbw_df64_", mc)
	lbl := alHead(lp)
	mc1 := func() any {
		__th_1 := alTail(lp)
		__th_2 := xaBeWasmEmitData([]any{50}, __th_1)
		__th_3 := xaBeWasmEmitData([]any{0, lbl}, __th_2)
		__th_4 := xaBeWasmEmitData([]any{46, 4312}, __th_3)
		return xaBeWasmEmitData([]any{46, bits}, __th_4)
	}()
	return alCons(xaBeWasmAddr64(lbl, 5, acc), mc1)
}

// Push a static string object pointer (tag 2), using the empty-string singleton for "".
func xaBeWasmStrConst(s any, mc any, acc any) any {
	if (alLen(s) == 0) {
		return alCons(xaBeWasmLoadCell("rt_val_empty_str", acc), mc)
	} else {
		pr := xaCmodInternStr(s, alGet(mc, "cmod"))
		cm := alTail(pr)
		lbl := xaObjSym("xstr_", alHead(pr), cm)
		return alCons(xaBeWasmAddr64(lbl, 2, acc), alPut(mc, "cmod", cm))
	}
}

// Push an interned symbol value (loaded from its startup-initialized xsym_ slot, or rt_val_t for t).
func xaBeWasmSymConst(s any, mc any, acc any) any {
	low := stringDowncase(s)
	if alEqual(low, "t") {
		return alCons(xaBeWasmLoadCell("rt_val_t", acc), mc)
	} else {
		pr := xaCmodInternSym(low, alGet(mc, "cmod"))
		cm := alTail(pr)
		lbl := xaObjSym("xsym_", alHead(pr), cm)
		return alCons(xaBeWasmLoadCell(lbl, acc), alPut(mc, "cmod", cm))
	}
}

// Push an integer as a tagged val: inline fixnum or a startup-parsed BigInt slot.
func xaBeWasmIntVal(n any, mc any, acc any) any {
	if alTruthy(xaBeA64FixnumFits(n)) {
		return alCons(xaObjWasmI64Const((n * 8), acc), mc)
	} else {
		pr := xaCmodInternBig(numberToString(n), alGet(mc, "cmod"))
		cm := alTail(pr)
		lbl := xaObjSym("xbig_", alHead(pr), cm)
		return alCons(xaBeWasmLoadCell(lbl, acc), alPut(mc, "cmod", cm))
	}
}

// Push a static typed-vector object (u8/i32/i64) built from payload as a tagged val.
func xaBeWasmTvecConst(kind any, payload any, mc any, acc any) any {
	lp := xaBeWasmNewLbl("xbw_dtv_", mc)
	lbl := alHead(lp)
	xs := func() any { if (payload == nil) { return nil }; return xaBeA64VecToList(payload) }()
	n := xaListLen(xs)
	knum := func() any {
		if alEqual(kind, "u8-vec") {
			return 248
		} else if alEqual(kind, "i32-vec") {
			return 184
		} else {
			return 136
		}
	}()
	eb := func() any {
		if alEqual(kind, "u8-vec") {
			return 1
		} else if alEqual(kind, "i32-vec") {
			return 4
		} else {
			return 8
		}
	}()
	aligned := xaBeA64AlignUp((16 + (n * eb)), 8)
	hdr := (knum + (aligned * 256))
	mc1 := func() any {
		__th_1 := alTail(lp)
		__th_2 := xaBeWasmEmitData([]any{50}, __th_1)
		__th_3 := xaBeWasmEmitData([]any{0, lbl}, __th_2)
		__th_4 := xaBeWasmEmitData([]any{46, hdr}, __th_3)
		return xaBeWasmEmitData([]any{46, n}, __th_4)
	}()
	cm := alGet(mc1, "cmod")
	cm2 := func() any {
		if alEqual(kind, "u8-vec") {
			return xaBeA64EmitByteListData(xs, cm)
		} else if alEqual(kind, "i32-vec") {
			return xaBeA64EmitI32ListData(xs, cm)
		} else {
			return xaBeA64EmitI64ListData(xs, cm)
		}
	}()
	return alCons(xaBeWasmAddr64(lbl, 5, acc), alPut(mc1, "cmod", cm2))
}

// Push the value of a (data LABEL) operand according to its data-map kind (port of the AArch64 kit's rules).
func xaBeWasmDataConst(lbl any, boxed any, fx_2 any, mc any, acc any) any {
	dm := alGet(fx_2, "dm")
	entry := func() any { if (dm == nil) { return nil }; return alGet(dm, lbl) }()
	if (entry == nil) {
		panic(alCat("unsupported on wasm32: unresolved AIR data label ", alStr(lbl)))
	} else {
		kind := nth(0, entry)
		payload := nth(1, entry)
		if alEqual(kind, "string") {
			return xaBeWasmStrConst(payload, mc, acc)
		} else if alEqual(kind, "bytes") {
			if stringp(payload) {
				return xaBeWasmStrConst(payload, mc, acc)
			} else {
				return xaBeWasmStrConst(xaBeWasmBytesToStr(xaBeA64VecToList(payload), nil), mc, acc)
			}
		} else if alEqual(kind, "raw") {
			if numberp(payload) {
				return alCons(xaObjWasmI64Const(payload, acc), mc)
			} else if stringp(payload) {
				lp := xaBeWasmNewLbl("xbw_dr_", mc)
				l2 := alHead(lp)
				mc1 := alTail(lp)
				cm := xaBeA64EmitRawStrData(l2, payload, alGet(mc1, "cmod"))
				return alCons(xaBeWasmAddr64(l2, 0, acc), alPut(mc1, "cmod", cm))
			} else if (pairp(payload) || vecp(payload)) {
				lp := xaBeWasmNewLbl("xbw_dr_", mc)
				l2 := alHead(lp)
				mc1 := func() any {
					__th_1 := alTail(lp)
					__th_2 := xaBeWasmEmitData([]any{50}, __th_1)
					return xaBeWasmEmitData([]any{0, l2}, __th_2)
				}()
				cm := xaBeA64EmitByteListData(xaBeA64VecToList(payload), alGet(mc1, "cmod"))
				return alCons(xaBeWasmAddr64(l2, 0, acc), alPut(mc1, "cmod", cm))
			} else {
				return alCons(xaObjWasmI64Const(0, acc), mc)
			}
		} else if alEqual(kind, "symbol") {
			return xaBeWasmSymConst(alStr(payload), mc, acc)
		} else if alEqual(kind, "bigint") {
			dec := func() any { if stringp(payload) { return payload }; return numberToString(payload) }()
			pr := xaCmodInternBig(dec, alGet(mc, "cmod"))
			cm := alTail(pr)
			return alCons(xaBeWasmLoadCell(xaObjSym("xbig_", alHead(pr), cm), acc), alPut(mc, "cmod", cm))
		} else if alEqual(kind, "f64") {
			bits := xaBeWasmFbits(func() any { if f64p(payload) { return f64ToStr(payload) }; return alStr(payload) }())
			if alTruthy(boxed) {
				return xaBeWasmStaticF64Box(bits, mc, acc)
			} else {
				return alCons(xaObjWasmI64Const(bits, acc), mc)
			}
		} else if (alEqual(kind, "u8-vec") || alEqual(kind, "i32-vec") || alEqual(kind, "i64-vec")) {
			return xaBeWasmTvecConst(kind, payload, mc, acc)
		} else if (alEqual(kind, "pair") || alEqual(kind, "vec") || alEqual(kind, "map")) {
			qv := xaBeA64NormQval(payload)
			pr := xaCmodAddQuote(qv, alGet(mc, "cmod"))
			cm := alTail(pr)
			return alCons(xaBeWasmLoadCell(xaObjSym("xq_", alHead(pr), cm), acc), alPut(mc, "cmod", cm))
		} else {
			return alCons(xaObjWasmI64Const(7, acc), mc)
		}
	}
}

// Convert a list of byte integers into a byte string.
func xaBeWasmBytesToStr(xs any, acc any) any {
	if (xs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xaBeWasmBytesToStr(alTail(xs), alCons(bytesByte(alHead(xs)), acc))
	}
}

// Push operand `op` converted to valtype `want` (126/127/124/125/123); `boxed` selects val immediates
// (fixnum ints, boxed floats) as for h.const. Returns (acc . mc).
func xaBeWasmOp(op any, want any, boxed any, fx_2 any, mc any, acc any) any {
	tag := xaAirVOpTag(op)
	a1 := xaAirVOpArg1(op)
	if alEq(tag, alSym("var")) {
		return alCons(xaBeWasmConv(xaBeWasmLvt(a1, fx_2), want, xaObjWasmLocalGet(xaBeWasmLoc(a1, fx_2), acc)), mc)
	} else if alEq(tag, alSym("imm-i")) {
		if alTruthy(boxed) {
			r := xaBeWasmIntVal(a1, mc, acc)
			return alCons(xaBeWasmConv(126, want, alHead(r)), alTail(r))
		} else if (want == 127) {
			return alCons(xaObjWasmI32Const(a1, acc), mc)
		} else if (want == 124) {
			return alCons(xaObjWasmF64ConstBits(xaBeA64F64ToBits(f64(a1)), acc), mc)
		} else if (want == 125) {
			return alCons(alCons(182, xaObjWasmF64ConstBits(xaBeA64F64ToBits(f64(a1)), acc)), mc)
		} else {
			return alCons(xaObjWasmI64Const(a1, acc), mc)
		}
	} else if alEq(tag, alSym("imm-f")) {
		bits := xaBeWasmFbits(a1)
		if alTruthy(boxed) {
			r := xaBeWasmStaticF64Box(bits, mc, acc)
			return alCons(xaBeWasmConv(126, want, alHead(r)), alTail(r))
		} else if (want == 124) {
			return alCons(xaObjWasmF64ConstBits(bits, acc), mc)
		} else if (want == 125) {
			return alCons(alCons(182, xaObjWasmF64ConstBits(bits, acc)), mc)
		} else if (want == 127) {
			return alCons(xaObjWasmI32Const(alMod(bits, 4294967296), acc), mc)
		} else {
			return alCons(xaObjWasmI64Const(bits, acc), mc)
		}
	} else if alEq(tag, alSym("imm-nil")) {
		return alCons(xaBeWasmConv(126, want, xaObjWasmI64Const(7, acc)), mc)
	} else if alEq(tag, alSym("imm-t")) {
		return alCons(xaBeWasmConv(126, want, xaBeWasmLoadCell("rt_val_t", acc)), mc)
	} else if alEq(tag, alSym("imm-sym")) {
		r := xaBeWasmSymConst(alStr(a1), mc, acc)
		return alCons(xaBeWasmConv(126, want, alHead(r)), alTail(r))
	} else if alEq(tag, alSym("imm-str")) {
		r := xaBeWasmStrConst(a1, mc, acc)
		return alCons(xaBeWasmConv(126, want, alHead(r)), alTail(r))
	} else if alEq(tag, alSym("imm-data")) {
		r := xaBeWasmDataConst(a1, boxed, fx_2, mc, acc)
		return alCons(xaBeWasmConv(126, want, alHead(r)), alTail(r))
	} else {
		panic(alCat("xa-be-wasm: unsupported operand ", alStr(op)))
	}
}

// Push a list of operands converted to the given valtype list (raw immediates).
func xaBeWasmOps(ops any, wants any, fx_2 any, mc any, acc any) any {
	if (ops == nil) {
		return alCons(acc, mc)
	} else if (wants == nil) {
		panic(alCat("xa-be-wasm: too many call arguments in ", alStr(alGet(fx_2, "name"))))
	} else {
		r := xaBeWasmOp(alHead(ops), alHead(wants), nil, fx_2, mc, acc)
		return xaBeWasmOps(alTail(ops), alTail(wants), fx_2, alTail(r), alHead(r))
	}
}

// Store the i64/f64/... value on the stack (valtype `from`) into SSA destination `name`.
func xaBeWasmSet(name any, from any, fx_2 any, acc any) any {
	return xaObjWasmLocalSet(xaBeWasmLoc(name, fx_2), xaBeWasmConv(from, xaBeWasmLvt(name, fx_2), acc))
}

// Sign-extend the i64 on the stack to the canonical form of a narrow integer type (no-op for 64-bit types).
func xaBeWasmWrap(ty any, acc any) any {
	if alEqual(ty, "i8") {
		return alCons(194, acc)
	} else if alEqual(ty, "i16") {
		return alCons(195, acc)
	} else if alEqual(ty, "i32") {
		return alCons(196, acc)
	} else {
		return acc
	}
}

// Byte mask for zero-extending a narrow source type (nil for 64-bit types).
func xaBeWasmZmask(ty any) any {
	if alEqual(ty, "i8") {
		return 255
	} else if alEqual(ty, "i16") {
		return 65535
	} else if alEqual(ty, "i32") {
		return 4294967295
	} else {
		return nil
	}
}

// Byte span of one load or store of AIR memory type ty (i8/b1 1, i16 2, i32/f32 4, vec 16, else 8).
func xaBeWasmMemWidth(ty any) any {
	if (alEqual(ty, "i8") || alEqual(ty, "b1")) {
		return 1
	} else if alEqual(ty, "i16") {
		return 2
	} else if (alEqual(ty, "i32") || alEqual(ty, "f32")) {
		return 4
	} else if alEqual(ty, "vec") {
		return 16
	} else {
		return 8
	}
}

// Turn the i64 address on the stack into a bounds-checked i32 address for an access of nb bytes (its width plus any
// static memarg offset). An address below 4 KiB, or one whose last byte lies past memory, raises the recoverable
// memory-fault error (rt_wasm_oob_trap leaves through the exit tag) instead of an uncatchable wasm trap, so export-c
// wrappers still unwind their shadow frames, arenas and FFI buffers. The test is (addr - 4096) >u ($memlim4k - nb);
// $memlim4k is always far above nb, so the right side cannot wrap.
func xaBeWasmChkAddr(nb any, fx_2 any, mc any, acc any) any {
	ta := alGet(fx_2, "ta")
	__th_1 := acc
	__th_2 := xaObjWasmLocalTee(ta, __th_1)
	__th_3 := xaObjWasmI64Const(4096, __th_2)
	__th_4 := xaObjWasmOp(125, __th_3)
	__th_5 := xaObjWasmGlobalGet(xaBeWasmGMemlim(), __th_4)
	__th_6 := xaBeWasmChkSpan(nb, __th_5)
	__th_7 := xaObjWasmIf(64, __th_6)
	__th_8 := xaObjWasmCall(xaBeWasmFidx("rt_wasm_oob_trap", mc), __th_7)
	__th_9 := xaObjWasmUnreachable(__th_8)
	__th_10 := xaObjWasmEnd(__th_9)
	__th_11 := xaObjWasmLocalGet(ta, __th_10)
	return xaObjWasmOp(167, __th_11)
}

// Finish the bounds compare of xa-be-wasm-chk-addr ($memlim4k is on the stack above addr - 4096): a one-byte access
// traps on (addr - 4096) >=u $memlim4k, a wider one on (addr - 4096) >u ($memlim4k - nb).
func xaBeWasmChkSpan(nb any, acc any) any {
	if (nb <= 1) {
		return xaObjWasmOp(90, acc)
	} else {
		__th_1 := acc
		__th_2 := xaObjWasmI64Const(nb, __th_1)
		__th_3 := xaObjWasmOp(125, __th_2)
		return xaObjWasmOp(86, __th_3)
	}
}

// Raise the memory-fault error unless [ta, ta + n) stays inside linear memory, given that xa-be-wasm-chk-addr has just
// accepted ta and the i64 local n holds a count already known to be <= $memlim4k (so the sum cannot wrap).
func xaBeWasmChkRange(n any, fx_2 any, mc any, acc any) any {
	__th_1 := acc
	__th_2 := xaObjWasmLocalGet(alGet(fx_2, "ta"), __th_1)
	__th_3 := xaObjWasmI64Const(4096, __th_2)
	__th_4 := xaObjWasmOp(125, __th_3)
	__th_5 := xaObjWasmLocalGet(n, __th_4)
	__th_6 := xaObjWasmOp(124, __th_5)
	__th_7 := xaObjWasmGlobalGet(xaBeWasmGMemlim(), __th_6)
	__th_8 := xaObjWasmOp(86, __th_7)
	__th_9 := xaObjWasmIf(64, __th_8)
	__th_10 := xaObjWasmCall(xaBeWasmFidx("rt_wasm_oob_trap", mc), __th_9)
	__th_11 := xaObjWasmUnreachable(__th_10)
	return xaObjWasmEnd(__th_11)
}

// Push the i32 address base + off (both operands, off typically immediate), checked for an nb-byte access.
func xaBeWasmAddr(base any, off any, nb any, fx_2 any, mc any, acc any) any {
	r0 := xaBeWasmOp(base, 126, nil, fx_2, mc, acc)
	r1 := func() any {
		if (alEq(xaAirVOpTag(off), alSym("imm-i")) && (xaAirVOpArg1(off) == 0)) {
			return r0
		} else {
			r := xaBeWasmOp(off, 126, nil, fx_2, alTail(r0), alHead(r0))
			return alCons(alCons(124, alHead(r)), alTail(r))
		}
	}()
	return alCons(xaBeWasmChkAddr(nb, fx_2, alTail(r1), alHead(r1)), alTail(r1))
}

// Push the i32 address base + idx*scale + off, checked for an nb-byte access.
func xaBeWasmAddrx(base any, idx any, scale any, off any, nb any, fx_2 any, mc any, acc any) any {
	r0 := xaBeWasmOp(base, 126, nil, fx_2, mc, acc)
	r1 := xaBeWasmOp(idx, 126, nil, fx_2, alTail(r0), alHead(r0))
	r2 := xaBeWasmOp(scale, 126, nil, fx_2, alTail(r1), alHead(r1))
	a2 := alCons(124, alCons(126, alHead(r2)))
	r3 := xaBeWasmOp(off, 126, nil, fx_2, alTail(r2), a2)
	return alCons(xaBeWasmChkAddr(nb, fx_2, alTail(r3), alCons(124, alHead(r3))), alTail(r3))
}

// Emit a typed load from the i32 address on the stack, leaving the value in its natural valtype.
func xaBeWasmLoadTy(ty any, acc any) any {
	if alEqual(ty, "f64") {
		return xaObjWasmMem(43, 3, 0, acc)
	} else if alEqual(ty, "f32") {
		return xaObjWasmMem(42, 2, 0, acc)
	} else if alEqual(ty, "i32") {
		return xaObjWasmMem(52, 2, 0, acc)
	} else if alEqual(ty, "i16") {
		return xaObjWasmMem(50, 1, 0, acc)
	} else if alEqual(ty, "i8") {
		return xaObjWasmMem(48, 0, 0, acc)
	} else if alEqual(ty, "b1") {
		__th_1 := acc
		__th_2 := xaObjWasmMem(45, 0, 0, __th_1)
		__th_3 := xaObjWasmI32Const(0, __th_2)
		return xaObjWasmOp(71, __th_3)
	} else if alEqual(ty, "vec") {
		return xaObjWasmUleb(0, xaObjWasmUleb(4, xaObjWasmUleb(0, alCons(253, acc))))
	} else {
		return xaObjWasmMem(41, 3, 0, acc)
	}
}

// Emit a typed store of (i32 address, value) on the stack.
func xaBeWasmStoreTy(ty any, acc any) any {
	if alEqual(ty, "f64") {
		return xaObjWasmMem(57, 3, 0, acc)
	} else if alEqual(ty, "f32") {
		return xaObjWasmMem(56, 2, 0, acc)
	} else if alEqual(ty, "i32") {
		return xaObjWasmMem(62, 2, 0, acc)
	} else if alEqual(ty, "i16") {
		return xaObjWasmMem(61, 1, 0, acc)
	} else if alEqual(ty, "i8") {
		return xaObjWasmMem(60, 0, 0, acc)
	} else if alEqual(ty, "b1") {
		return xaObjWasmMem(58, 0, 0, acc)
	} else if alEqual(ty, "vec") {
		return xaObjWasmUleb(0, xaObjWasmUleb(4, xaObjWasmUleb(11, alCons(253, acc))))
	} else {
		return xaObjWasmMem(55, 3, 0, acc)
	}
}

// Valtype produced by xa-be-wasm-load-ty for an AIR memory type.
func xaBeWasmMemVt(ty any) any {
	if alEqual(ty, "f64") {
		return 124
	} else if alEqual(ty, "f32") {
		return 125
	} else if alEqual(ty, "b1") {
		return 127
	} else if alEqual(ty, "vec") {
		return 123
	} else {
		return 126
	}
}

// Extract the AIR type name of an (imm-type T) first operand, or nil.
func xaBeWasmImmType(args any) any {
	if (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type"))) {
		return xaBeWasmTyname(xaAirVOpArg1(alHead(args)))
	} else {
		return nil
	}
}

// Look up a callable function's record (idx param-air-types ret-air-types var-results-p) by AIR name.
func xaBeWasmFnInfo(name any, mc any) any {
	return alGet(alGet(mc, "fns"), name)
}

// Allocate (or reuse) the table slot of the closure thunk for function `name`, returning (slot . mc).
func xaBeWasmThunkSlot(name any, mc any) any {
	hit := alGet(alGet(mc, "thunks"), name)
	if (!(hit == nil)) {
		return alCons(hit, mc)
	} else if (xaBeWasmFnInfo(name, mc) == nil) {
		panic(alCat("xa-be-wasm: address of unknown function ", alStr(name)))
	} else {
		k := alWrap((alGet(mc, "nthunk") + 1))
		return alCons(k, func() any {
			__th_1 := mc
			__th_2 := xaBeWasmMput("nthunk", k, __th_1)
			__th_3 := xaBeWasmMput("thunks", alPut(alGet(mc, "thunks"), name, k), __th_2)
			return xaBeWasmMput("thunk-ord", alCons(name, alGet(mc, "thunk-ord")), __th_3)
		}())
	}
}

// Resolve a code label (xfn_N / runtime routine label) to its AIR function name, or nil for data labels.
func xaBeWasmCodeLblName(lbl any, mc any) any {
	nm := alGet(alGet(mc, "lbl2name"), lbl)
	if (!(nm == nil)) {
		return nm
	} else if (!(xaBeWasmFnInfo(lbl, mc) == nil)) {
		return lbl
	} else {
		return nil
	}
}

// Spill the given val names to their shadow slots.
func xaBeWasmSpill(names any, fx_2 any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		k := alGet(alGet(fx_2, "slots"), alHead(names))
		return xaBeWasmSpill(
			alTail(names),
			fx_2,
			func() any {
				__th_1 := acc
				__th_2 := xaObjWasmLocalGet(alGet(fx_2, "tsb"), __th_1)
				__th_3 := xaObjWasmLocalGet(xaBeWasmLoc(alHead(names), fx_2), __th_2)
				return xaObjWasmMem(55, 3, alWrap((8 * k)), __th_3)
			}(),
		)
	}
}

// Reload the given val names from their shadow slots (the GC may have moved them).
func xaBeWasmReload(names any, fx_2 any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		k := alGet(alGet(fx_2, "slots"), alHead(names))
		return xaBeWasmReload(
			alTail(names),
			fx_2,
			func() any {
				__th_1 := acc
				__th_2 := xaObjWasmLocalGet(alGet(fx_2, "tsb"), __th_1)
				__th_3 := xaObjWasmMem(41, 3, alWrap((8 * k)), __th_2)
				__th_4 := xaObjWasmLocalSet(xaBeWasmLoc(alHead(names), fx_2), __th_3)
				__th_5 := xaObjWasmLocalGet(alGet(fx_2, "tsb"), __th_4)
				__th_6 := xaObjWasmI64Const(0, __th_5)
				return xaObjWasmMem(55, 3, alWrap((8 * k)), __th_6)
			}(),
		)
	}
}

// Val names live across the safepoint at (bi, ii).
func xaBeWasmAcross(bi any, ii any, fx_2 any) any {
	return alGet(alGet(fx_2, "across"), alWrap((alWrap((bi * 100000)) + ii)))
}

// Store each operand (as an i64 word) into consecutive stage slots starting at frame slot K.
func xaBeWasmStage(args any, j any, fx_2 any, mc any, acc any) any {
	if (args == nil) {
		return alCons(acc, mc)
	} else {
		a0 := xaObjWasmLocalGet(alGet(fx_2, "tsb"), acc)
		r := xaBeWasmOp(alHead(args), 126, nil, fx_2, mc, a0)
		a1 := xaObjWasmMem(55, 3, alWrap((8 * alWrap((alGet(fx_2, "K") + j)))), alHead(r))
		return xaBeWasmStage(alTail(args), alWrap((j + 1)), fx_2, alTail(r), a1)
	}
}

// Push the i32 argv pointer of the stage area.
func xaBeWasmArgv32(fx_2 any, acc any) any {
	__th_1 := acc
	__th_2 := xaObjWasmLocalGet(alGet(fx_2, "tsb"), __th_1)
	__th_3 := xaObjWasmI32Const(alWrap((8 * alGet(fx_2, "K"))), __th_2)
	return xaObjWasmOp(106, __th_3)
}

// Clear expired stage roots after their consumer returns, without disturbing the primary result.
func xaBeWasmClearStage(n any, fx_2 any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		__th_1 := acc
		__th_2 := xaBeWasmArgv32(fx_2, __th_1)
		__th_3 := xaObjWasmI32Const(0, __th_2)
		__th_4 := xaObjWasmI32Const(alWrap((n * 8)), __th_3)
		return xaObjWasmMemoryFill(__th_4)
	}
}

// Store received results: primary (valtype pvt, or none) into dst 0, extras from $mv globals.
func xaBeWasmRecv(dsts any, pvt any, fixedN any, fx_2 any, acc any) any {
	if (dsts == nil) {
		if (pvt == nil) {
			return acc
		} else {
			return xaObjWasmDrop(acc)
		}
	} else {
		a0 := func() any { if (pvt == nil) { return xaBeWasmSet(xaAirVDstName(alHead(dsts)), 126, fx_2, xaObjWasmI64Const(7, acc)) }; return xaBeWasmSet(xaAirVDstName(alHead(dsts)), pvt, fx_2, acc) }()
		return xaBeWasmRecvExtra(alTail(dsts), 1, fixedN, fx_2, a0)
	}
}

// Receive extra results k.. from $mv_k (guarded by $mvn unless the callee has a fixed result count > k).
func xaBeWasmRecvExtra(dsts any, k any, fixedN any, fx_2 any, acc any) any {
	if ((dsts == nil) || (k > 7)) {
		return acc
	} else {
		nm := xaAirVDstName(alHead(dsts))
		a1 := func() any {
			if ((!(fixedN == nil)) && (fixedN > k)) {
				return xaObjWasmGlobalGet(xaBeWasmGMv(k), acc)
			} else {
				__th_1 := acc
				__th_2 := xaObjWasmGlobalGet(xaBeWasmGMvn(), __th_1)
				__th_3 := xaObjWasmI32Const(k, __th_2)
				__th_4 := xaObjWasmOp(74, __th_3)
				__th_5 := xaObjWasmIf(126, __th_4)
				__th_6 := xaObjWasmGlobalGet(xaBeWasmGMv(k), __th_5)
				__th_7 := xaObjWasmElse(__th_6)
				__th_8 := xaObjWasmI64Const(7, __th_7)
				return xaObjWasmEnd(__th_8)
			}
		}()
		return xaBeWasmRecvExtra(alTail(dsts), alWrap((k + 1)), fixedN, fx_2, xaBeWasmSet(nm, 126, fx_2, a1))
	}
}

// Wasm param valtypes of a callable record.
func xaBeWasmInfoPvts(info any) any {
	return xaBeWasmTysToVts(nth(1, info), nil)
}

// Map a list of AIR types to valtypes.
func xaBeWasmTysToVts(tys any, acc any) any {
	if (tys == nil) {
		return reverse(acc)
	} else {
		return xaBeWasmTysToVts(alTail(tys), alCons(xaBeWasmVt(alHead(tys)), acc))
	}
}

// Wasm primary result valtype of a callable record (nil when void).
func xaBeWasmInfoRvt(info any) any {
	rs := nth(2, info)
	if (rs == nil) {
		return nil
	} else {
		return xaBeWasmVt(alHead(rs))
	}
}

// Fixed result count of a callable record (nil when var-results).
func xaBeWasmInfoNres(info any) any {
	if alTruthy(nth(3, info)) {
		return nil
	} else {
		return xaListLen(nth(2, info))
	}
}

// Is runtime routine `nm` called with the variadic (argc, argv) ABI?
func xaBeWasmVariadicP(nm any, mc any) any {
	info := xaBeWasmFnInfo(nm, mc)
	return alAnd(
		(!(info == nil)),
		func() any {
			return alAnd(xaBeA64RtVariadicP(nm), func() any { return (xaListLen(nth(1, info)) == 2) })
		},
	)
}

// Emit a non-tail call to callable `nm` with operands `cargs` (variadic runtime ABI staged in frame slots).
// Leaves the primary result on the stack; returns (acc mc pvt info).
func xaBeWasmEmitCallCore(nm any, cargs any, fx_2 any, mc any, acc any) any {
	info := xaBeWasmFnInfo(nm, mc)
	if (info == nil) {
		panic(alCat("unsupported on wasm32: call to unknown function ", alStr(nm)))
	} else if alTruthy(xaBeWasmVariadicP(nm, mc)) {
		r := xaBeWasmStage(cargs, 0, fx_2, mc, acc)
		a1 := func() any {
			__th_1 := alHead(r)
			__th_2 := xaObjWasmI64Const(xaListLen(cargs), __th_1)
			__th_3 := xaBeWasmArgv32(fx_2, __th_2)
			__th_4 := xaObjWasmOp(173, __th_3)
			return xaObjWasmCall(nth(0, info), __th_4)
		}()
		return []any{xaBeWasmClearStage(xaListLen(cargs), fx_2, a1), alTail(r), xaBeWasmInfoRvt(info), info}
	} else {
		pv := xaBeWasmInfoPvts(info)
		_ = func() any { if (!(xaListLen(pv) == xaListLen(cargs))) { return func() any { panic(alCat("xa-be-wasm: arity mismatch calling ", alCat(alStr(nm), alCat(" from ", alStr(alGet(fx_2, "name")))))) }() }; return true }()
		r := xaBeWasmOps(cargs, pv, fx_2, mc, acc)
		return []any{xaObjWasmCall(nth(0, info), alHead(r)), alTail(r), xaBeWasmInfoRvt(info), info}
	}
}

// Lower call / call.u / call.rt: spill live vals, call, receive results, reload.
func xaBeWasmEmitCall(ins any, bi any, ii any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	nm := xaAirVCalleeName(args)
	sp := xaBeWasmSafepointP(ins)
	xs := func() any { if alTruthy(sp) { return xaBeWasmAcross(bi, ii, fx_2) }; return nil }()
	a0 := xaBeWasmSpill(xs, fx_2, acc)
	cr := xaBeWasmEmitCallCore(nm, alTail(args), fx_2, mc, a0)
	a1 := xaBeWasmRecv(xaAirInstDsts(ins), nth(2, cr), xaBeWasmInfoNres(nth(3, cr)), fx_2, nth(0, cr))
	return alCons(xaBeWasmReload(xs, fx_2, a1), nth(1, cr))
}

// Push the closure-call operands (env, argv, argc, table index) for closure operand `clo` with staged args.
func xaBeWasmCloCallee(clo any, argc any, tailP any, fx_2 any, mc any, acc any) any {
	r := xaBeWasmOp(clo, 126, nil, fx_2, mc, acc)
	ta := alGet(fx_2, "ta")
	a1 := func() any {
		__th_1 := alHead(r)
		__th_2 := xaObjWasmLocalTee(ta, __th_1)
		__th_3 := xaObjWasmI64Const(7, __th_2)
		__th_4 := xaObjWasmOp(131, __th_3)
		__th_5 := xaObjWasmI64Const(4, __th_4)
		__th_6 := xaObjWasmOp(82, __th_5)
		__th_7 := xaObjWasmIf(64, __th_6)
		__th_8 := xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_err_notfn", mc)), __th_7)
		__th_9 := xaObjWasmUnreachable(__th_8)
		__th_10 := xaObjWasmEnd(__th_9)
		__th_11 := xaObjWasmLocalGet(ta, __th_10)
		__th_12 := xaBeWasmCloArgv(tailP, fx_2, __th_11)
		__th_13 := xaObjWasmI32Const(argc, __th_12)
		__th_14 := xaObjWasmLocalGet(ta, __th_13)
		__th_15 := xaObjWasmI64Const(-8, __th_14)
		__th_16 := xaObjWasmOp(131, __th_15)
		__th_17 := xaBeWasmChkAddr(16, fx_2, mc, __th_16)
		__th_18 := xaObjWasmMem(41, 3, 8, __th_17)
		return xaObjWasmOp(167, __th_18)
	}()
	return alCons(a1, alTail(r))
}

// Tail calls use a dedicated handoff buffer; ordinary calls retain their counted shadow frame.
func xaBeWasmCloArgv(tailP any, fx_2 any, acc any) any {
	if alTruthy(tailP) {
		return xaBeWasmAddr32("rt_wasm_tail_argv", 0, acc)
	} else {
		return xaBeWasmArgv32(fx_2, acc)
	}
}

// Lower call.clo / h.mv.call through the uniform closure signature.
func xaBeWasmEmitCallClo(ins any, bi any, ii any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	cargs := alTail(args)
	xs := xaBeWasmAcross(bi, ii, fx_2)
	a0 := xaBeWasmSpill(xs, fx_2, acc)
	r1 := xaBeWasmStage(cargs, 0, fx_2, mc, a0)
	r2 := xaBeWasmCloCallee(alHead(args), xaListLen(cargs), nil, fx_2, alTail(r1), alHead(r1))
	a3 := xaObjWasmCallIndirect(xaBeWasmCloType(), alHead(r2))
	a4 := xaBeWasmRecv(xaAirInstDsts(ins), 126, nil, fx_2, xaBeWasmClearStage(xaListLen(cargs), fx_2, a3))
	return alCons(xaBeWasmReload(xs, fx_2, a4), alTail(r2))
}

// Lower l.alloc: inline bump fast path for constant sizes, rt_alloc otherwise; stores the header.
func xaBeWasmEmitAlloc(ins any, bi any, ii any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	opN := nth(0, args)
	opH := nth(1, args)
	xs := xaBeWasmAcross(bi, ii, fx_2)
	ta := alGet(fx_2, "ta")
	tb := alGet(fx_2, "tb")
	immP := (alEq(xaAirVOpTag(opN), alSym("imm-i")) &&
		(xaAirVOpArg1(opN) > 0) &&
		(xaAirVOpArg1(opN) <= 536870912))
	slowIdx := nth(0, xaBeWasmFnInfo("rt_alloc_slow", mc))
	r0 := func() any {
		if alTruthy(immP) {
			sz := xaBeWasmAlign(xaAirVOpArg1(opN), 8)
			return alCons(func() any {
				__th_1 := acc
				__th_2 := xaObjWasmGlobalGet(xaBeWasmGHp(), __th_1)
				__th_3 := xaObjWasmI64Const(sz, __th_2)
				__th_4 := xaObjWasmOp(124, __th_3)
				__th_5 := xaObjWasmLocalTee(ta, __th_4)
				__th_6 := xaObjWasmGlobalGet(xaBeWasmGHl(), __th_5)
				__th_7 := xaObjWasmOp(88, __th_6)
				__th_8 := xaObjWasmGlobalGet(xaBeWasmGGcStress(), __th_7)
				__th_9 := xaObjWasmOp(69, __th_8)
				__th_10 := xaObjWasmOp(113, __th_9)
				__th_11 := xaObjWasmIf(126, __th_10)
				__th_12 := xaObjWasmGlobalGet(xaBeWasmGHp(), __th_11)
				__th_13 := xaObjWasmLocalGet(ta, __th_12)
				__th_14 := xaObjWasmGlobalSet(xaBeWasmGHp(), __th_13)
				__th_15 := xaObjWasmElse(__th_14)
				__th_16 := xaBeWasmSpill(xs, fx_2, __th_15)
				__th_17 := xaObjWasmI64Const(sz, __th_16)
				__th_18 := xaObjWasmCall(slowIdx, __th_17)
				__th_19 := xaBeWasmReload(xs, fx_2, __th_18)
				return xaObjWasmEnd(__th_19)
			}(), mc)
		} else {
			a1 := xaBeWasmSpill(xs, fx_2, acc)
			r := xaBeWasmOp(opN, 126, nil, fx_2, mc, a1)
			return alCons(xaBeWasmReload(xs, fx_2, xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_alloc", mc)), alHead(r))), alTail(r))
		}
	}()
	a2 := func() any {
		__th_1 := alHead(r0)
		__th_2 := xaObjWasmLocalTee(tb, __th_1)
		return xaObjWasmOp(167, __th_2)
	}()
	r3 := xaBeWasmOp(opH, 126, nil, fx_2, alTail(r0), a2)
	a4 := func() any {
		__th_1 := alHead(r3)
		__th_2 := xaObjWasmMem(55, 3, 0, __th_1)
		return xaObjWasmLocalGet(tb, __th_2)
	}()
	return alCons(xaBeWasmSet(xaAirVDstName(alHead(xaAirInstDsts(ins))), 126, fx_2, a4), alTail(r3))
}

// Lower l.alloc.fill N HDR v: allocate through rt_alloc, store the header, then fill and barrier via rt_wasm_alloc_fill.
func xaBeWasmEmitAllocFill(ins any, bi any, ii any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	opN := nth(0, args)
	opH := nth(1, args)
	opV := nth(2, args)
	xs := xaBeWasmAcross(bi, ii, fx_2)
	tb := alGet(fx_2, "tb")
	vfill := alAnd(
		alEq(xaAirVOpTag(opV), alSym("var")),
		func() any {
			return xaBeWasmValP(xaAirVOpArg1(opV), alGet(fx_2, "valtbl"))
		},
	)
	wbs := func() any { if (alEq(xaAirVOpTag(opH), alSym("imm-i")) && (alMod(xaAirVOpArg1(opH), 256) == 104)) { return 16 }; return 8 }()
	a1 := xaBeWasmSpill(xs, fx_2, acc)
	r1 := xaBeWasmOp(opN, 126, nil, fx_2, mc, a1)
	a2 := func() any {
		__th_1 := alHead(r1)
		__th_2 := xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_alloc", mc)), __th_1)
		__th_3 := xaBeWasmReload(xs, fx_2, __th_2)
		__th_4 := xaObjWasmLocalTee(tb, __th_3)
		return xaObjWasmOp(167, __th_4)
	}()
	r2 := xaBeWasmOp(opH, 126, nil, fx_2, alTail(r1), a2)
	a3 := xaObjWasmLocalGet(tb, xaObjWasmMem(55, 3, 0, alHead(r2)))
	r3 := xaBeWasmOp(opN, 126, nil, fx_2, alTail(r2), a3)
	r4 := xaBeWasmOp(opV, 126, vfill, fx_2, alTail(r3), alHead(r3))
	a5 := func() any {
		__th_1 := alHead(r4)
		__th_2 := xaObjWasmI64Const(wbs, __th_1)
		__th_3 := xaObjWasmI64Const(func() any { if alTruthy(vfill) { return 1 }; return 0 }(), __th_2)
		__th_4 := xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_wasm_alloc_fill", alTail(r4))), __th_3)
		return xaObjWasmLocalGet(tb, __th_4)
	}()
	return alCons(xaBeWasmSet(xaAirVDstName(alHead(xaAirInstDsts(ins))), 126, fx_2, a5), alTail(r4))
}

// Lower h.clo.new: static closure for capture-free functions, else rt_alloc_clo + capture stores with barriers.
func xaBeWasmEmitCloNew(ins any, bi any, ii any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	fname := xaAirVCalleeName(args)
	envs := alTail(args)
	dname := xaAirVDstName(alHead(xaAirInstDsts(ins)))
	if (envs == nil) {
		clbl := xaBeA64CloLbl(fname, alGet(fx_2, "flm"))
		if (clbl == nil) {
			panic(alCat("unsupported on wasm32: unknown builtin closure ", alStr(fname)))
		} else {
			return alCons(xaBeWasmSet(dname, 126, fx_2, xaBeWasmAddr64(clbl, 4, acc)), mc)
		}
	} else {
		nenv := xaListLen(envs)
		h := alGet(alGet(fx_2, "flm"), fname)
		arity := func() any { if (h == nil) { return 0 }; return nth(2, h) }()
		tnm := func() any { if ((!(xaBeWasmFnInfo(fname, mc) == nil)) || (h == nil)) { return fname }; return xaBeWasmCodeLblName(nth(0, h), mc) }()
		sr := xaBeWasmThunkSlot(func() any { if (tnm == nil) { return fname }; return tnm }(), mc)
		xs := xaBeWasmAcross(bi, ii, fx_2)
		tb := alGet(fx_2, "tb")
		a1 := func() any {
			__th_1 := acc
			__th_2 := xaBeWasmSpill(xs, fx_2, __th_1)
			__th_3 := xaObjWasmI64Const(alHead(sr), __th_2)
			__th_4 := xaObjWasmI64Const(arity, __th_3)
			__th_5 := xaObjWasmI64Const(nenv, __th_4)
			__th_6 := xaObjWasmI64Const(7, __th_5)
			__th_7 := xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_alloc_clo", mc)), __th_6)
			__th_8 := xaBeWasmReload(xs, fx_2, __th_7)
			return xaObjWasmLocalSet(tb, __th_8)
		}()
		r := xaBeWasmCloFill(envs, 0, fx_2, alTail(sr), a1)
		return alCons(xaBeWasmSet(dname, 126, fx_2, xaObjWasmLocalGet(tb, alHead(r))), alTail(r))
	}
}

// Store closure captures at tagged offset 36+8i through the rt_rem_slot barrier.
func xaBeWasmCloFill(envs any, i any, fx_2 any, mc any, acc any) any {
	if (envs == nil) {
		return alCons(acc, mc)
	} else {
		tb := alGet(fx_2, "tb")
		a0 := func() any {
			__th_1 := acc
			__th_2 := xaObjWasmLocalGet(tb, __th_1)
			return xaObjWasmOp(167, __th_2)
		}()
		r := xaBeWasmOp(alHead(envs), 126, nil, fx_2, mc, a0)
		a1 := func() any {
			__th_1 := alHead(r)
			__th_2 := xaObjWasmMem(55, 3, alWrap((36 + alWrap((8 * i)))), __th_1)
			__th_3 := xaObjWasmLocalGet(tb, __th_2)
			__th_4 := xaObjWasmI64Const(alWrap((36 + alWrap((8 * i)))), __th_3)
			return xaObjWasmOp(124, __th_4)
		}()
		r2 := xaBeWasmOp(alHead(envs), 126, nil, fx_2, alTail(r), a1)
		a2 := xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_rem_slot", mc)), alHead(r2))
		return xaBeWasmCloFill(alTail(envs), alWrap((i + 1)), fx_2, alTail(r2), a2)
	}
}

// Push both operands of a binary op converted to valtype vt.
func xaBeWasmOp2(args any, vt any, fx_2 any, mc any, acc any) any {
	r0 := xaBeWasmOp(nth(0, args), vt, nil, fx_2, mc, acc)
	return xaBeWasmOp(nth(1, args), vt, nil, fx_2, alTail(r0), alHead(r0))
}

// Lower a two-operand integer ALU op (i64 opcode, or i32 opcode when the destination is b1), wrapping narrow types.
func xaBeWasmAlu(ins any, op64 any, op32 any, fx_2 any, mc any, acc any) any {
	d := alHead(xaAirInstDsts(ins))
	dn := xaAirVDstName(d)
	dt := xaBeWasmTyname(xaAirVDstType(d))
	b1p := alEqual(dt, "b1")
	r := xaBeWasmOp2(
		xaAirInstArgs(ins),
		func() any { if alTruthy(b1p) { return 127 }; return 126 }(),
		fx_2,
		mc,
		acc,
	)
	if alTruthy(b1p) {
		return alCons(xaBeWasmSet(dn, 127, fx_2, alCons(op32, alHead(r))), alTail(r))
	} else {
		return alCons(xaBeWasmSet(dn, 126, fx_2, xaBeWasmWrap(dt, alCons(op64, alHead(r)))), alTail(r))
	}
}

// Operand valtype used for an integer compare (i32 when an operand is a b1 value).
func xaBeWasmCmpVt(args any, fx_2 any) any {
	a := nth(0, args)
	b := nth(1, args)
	if ((alEq(xaAirVOpTag(a), alSym("var")) && (xaBeWasmLvt(xaAirVOpArg1(a), fx_2) == 127)) ||
		(alEq(xaAirVOpTag(b), alSym("var")) && (xaBeWasmLvt(xaAirVOpArg1(b), fx_2) == 127))) {
		return 127
	} else {
		return 126
	}
}

// Lower an integer compare producing b1.
func xaBeWasmCmp(ins any, op64 any, op32 any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	vt := xaBeWasmCmpVt(args, fx_2)
	r := xaBeWasmOp2(args, vt, fx_2, mc, acc)
	dn := xaAirVDstName(alHead(xaAirInstDsts(ins)))
	return alCons(xaBeWasmSet(
		dn,
		127,
		fx_2,
		alCons(func() any { if (vt == 127) { return op32 }; return op64 }(), alHead(r)),
	), alTail(r))
}

// Lower l.shl/l.shr/l.sar with the AArch64 kit's narrow-type semantics (pre-extend for right shifts, re-wrap).
func xaBeWasmShift(ins any, kind any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	d := alHead(xaAirInstDsts(ins))
	dt := xaBeWasmTyname(xaAirVDstType(d))
	r0 := xaBeWasmOp(nth(0, args), 126, nil, fx_2, mc, acc)
	zm := xaBeWasmZmask(dt)
	a1 := func() any {
		if (alEqual(kind, "shr") && (!(zm == nil))) {
			return alCons(131, xaObjWasmI64Const(zm, alHead(r0)))
		} else {
			return alHead(r0)
		}
	}()
	r1 := xaBeWasmOp(nth(1, args), 126, nil, fx_2, alTail(r0), a1)
	opc := func() any {
		if alEqual(kind, "shl") {
			return 134
		} else if alEqual(kind, "shr") {
			return 136
		} else {
			return 135
		}
	}()
	return alCons(xaBeWasmSet(xaAirVDstName(d), 126, fx_2, xaBeWasmWrap(dt, alCons(opc, alHead(r1)))), alTail(r1))
}

// Lower overflow-checked and carry ops producing (result, flag).
func xaBeWasmOvf(ins any, kind any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	rn := xaAirVDstName(nth(0, dsts))
	fn0 := func() any { if (xaListLen(dsts) >= 2) { return xaAirVDstName(nth(1, dsts)) }; return nil }()
	ta := alGet(fx_2, "ta")
	tb := alGet(fx_2, "tb")
	tc := alGet(fx_2, "tc")
	r0 := xaBeWasmOp(nth(0, args), 126, nil, fx_2, mc, acc)
	a0 := xaObjWasmLocalSet(ta, alHead(r0))
	r1 := xaBeWasmOp(nth(1, args), 126, nil, fx_2, alTail(r0), a0)
	a1 := xaObjWasmLocalSet(tb, alHead(r1))
	a2 := func() any {
		if alEqual(kind, "add") {
			__th_1 := a1
			__th_2 := xaObjWasmLocalGet(ta, __th_1)
			__th_3 := xaObjWasmLocalGet(tb, __th_2)
			__th_4 := xaObjWasmOp(124, __th_3)
			__th_5 := xaObjWasmLocalTee(tc, __th_4)
			__th_6 := xaObjWasmLocalGet(ta, __th_5)
			__th_7 := xaObjWasmOp(133, __th_6)
			__th_8 := xaObjWasmLocalGet(tc, __th_7)
			__th_9 := xaObjWasmLocalGet(tb, __th_8)
			__th_10 := xaObjWasmOp(133, __th_9)
			__th_11 := xaObjWasmOp(131, __th_10)
			__th_12 := xaObjWasmI64Const(0, __th_11)
			return xaObjWasmOp(83, __th_12)
		} else if alEqual(kind, "sub") {
			__th_1 := a1
			__th_2 := xaObjWasmLocalGet(ta, __th_1)
			__th_3 := xaObjWasmLocalGet(tb, __th_2)
			__th_4 := xaObjWasmOp(125, __th_3)
			__th_5 := xaObjWasmLocalSet(tc, __th_4)
			__th_6 := xaObjWasmLocalGet(ta, __th_5)
			__th_7 := xaObjWasmLocalGet(tb, __th_6)
			__th_8 := xaObjWasmOp(133, __th_7)
			__th_9 := xaObjWasmLocalGet(ta, __th_8)
			__th_10 := xaObjWasmLocalGet(tc, __th_9)
			__th_11 := xaObjWasmOp(133, __th_10)
			__th_12 := xaObjWasmOp(131, __th_11)
			__th_13 := xaObjWasmI64Const(0, __th_12)
			return xaObjWasmOp(83, __th_13)
		} else if alEqual(kind, "addc") {
			__th_1 := a1
			__th_2 := xaObjWasmLocalGet(ta, __th_1)
			__th_3 := xaObjWasmLocalGet(tb, __th_2)
			__th_4 := xaObjWasmOp(124, __th_3)
			__th_5 := xaObjWasmLocalTee(tc, __th_4)
			__th_6 := xaObjWasmLocalGet(ta, __th_5)
			return xaObjWasmOp(84, __th_6)
		} else if alEqual(kind, "subc") {
			__th_1 := a1
			__th_2 := xaObjWasmLocalGet(ta, __th_1)
			__th_3 := xaObjWasmLocalGet(tb, __th_2)
			__th_4 := xaObjWasmOp(125, __th_3)
			__th_5 := xaObjWasmLocalSet(tc, __th_4)
			__th_6 := xaObjWasmLocalGet(ta, __th_5)
			__th_7 := xaObjWasmLocalGet(tb, __th_6)
			return xaObjWasmOp(84, __th_7)
		} else {
			__th_1 := a1
			__th_2 := xaObjWasmLocalGet(ta, __th_1)
			__th_3 := xaObjWasmLocalGet(tb, __th_2)
			__th_4 := xaObjWasmOp(126, __th_3)
			__th_5 := xaObjWasmLocalSet(tc, __th_4)
			__th_6 := xaObjWasmLocalGet(ta, __th_5)
			__th_7 := xaObjWasmOp(80, __th_6)
			__th_8 := xaObjWasmIf(127, __th_7)
			__th_9 := xaObjWasmI32Const(0, __th_8)
			__th_10 := xaObjWasmElse(__th_9)
			__th_11 := xaObjWasmLocalGet(ta, __th_10)
			__th_12 := xaObjWasmI64Const(-1, __th_11)
			__th_13 := xaObjWasmOp(81, __th_12)
			__th_14 := xaObjWasmIf(127, __th_13)
			__th_15 := xaObjWasmLocalGet(tb, __th_14)
			__th_16 := xaObjWasmI64Const(-9223372036854775808, __th_15)
			__th_17 := xaObjWasmOp(81, __th_16)
			__th_18 := xaObjWasmElse(__th_17)
			__th_19 := xaObjWasmLocalGet(tc, __th_18)
			__th_20 := xaObjWasmLocalGet(ta, __th_19)
			__th_21 := xaObjWasmOp(127, __th_20)
			__th_22 := xaObjWasmLocalGet(tb, __th_21)
			__th_23 := xaObjWasmOp(82, __th_22)
			__th_24 := xaObjWasmEnd(__th_23)
			return xaObjWasmEnd(__th_24)
		}
	}()
	a3 := func() any { if (fn0 == nil) { return xaObjWasmDrop(a2) }; return xaBeWasmSet(fn0, 127, fx_2, a2) }()
	a4 := xaBeWasmSet(rn, 126, fx_2, xaObjWasmLocalGet(tc, a3))
	return alCons(a4, alTail(r1))
}

// Lower l.sdiv/l.udiv/l.srem/l.urem with div0 trap and MIN/-1 -> MIN (rem 0) semantics.
func xaBeWasmDivrem(ins any, kind any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	d := alHead(xaAirInstDsts(ins))
	dt := xaBeWasmTyname(xaAirVDstType(d))
	zm := xaBeWasmZmask(dt)
	unsigned := (alEqual(kind, "udiv") || alEqual(kind, "urem"))
	ta := alGet(fx_2, "ta")
	tb := alGet(fx_2, "tb")
	r0 := xaBeWasmOp(nth(0, args), 126, nil, fx_2, mc, acc)
	a0 := xaObjWasmLocalSet(
		ta,
		func() any { if (alTruthy(unsigned) && alTruthy(zm)) { return alCons(131, xaObjWasmI64Const(zm, alHead(r0))) }; return alHead(r0) }(),
	)
	r1 := xaBeWasmOp(nth(1, args), 126, nil, fx_2, alTail(r0), a0)
	a1 := xaObjWasmLocalSet(
		tb,
		func() any { if (alTruthy(unsigned) && alTruthy(zm)) { return alCons(131, xaObjWasmI64Const(zm, alHead(r1))) }; return alHead(r1) }(),
	)
	a2 := func() any {
		__th_1 := a1
		__th_2 := xaObjWasmLocalGet(tb, __th_1)
		__th_3 := xaObjWasmOp(80, __th_2)
		__th_4 := xaObjWasmIf(64, __th_3)
		__th_5 := xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_div_zero", mc)), __th_4)
		__th_6 := xaObjWasmUnreachable(__th_5)
		return xaObjWasmEnd(__th_6)
	}()
	a3 := func() any {
		if alEqual(kind, "udiv") {
			__th_1 := a2
			__th_2 := xaObjWasmLocalGet(ta, __th_1)
			__th_3 := xaObjWasmLocalGet(tb, __th_2)
			return xaObjWasmOp(128, __th_3)
		} else if alEqual(kind, "urem") {
			__th_1 := a2
			__th_2 := xaObjWasmLocalGet(ta, __th_1)
			__th_3 := xaObjWasmLocalGet(tb, __th_2)
			return xaObjWasmOp(130, __th_3)
		} else {
			__th_1 := a2
			__th_2 := xaObjWasmLocalGet(tb, __th_1)
			__th_3 := xaObjWasmI64Const(-1, __th_2)
			__th_4 := xaObjWasmOp(81, __th_3)
			__th_5 := xaObjWasmIf(126, __th_4)
			__th_6 := xaObjWasmI64Const(0, __th_5)
			__th_7 := xaObjWasmLocalGet(ta, __th_6)
			__th_8 := xaObjWasmOp(125, __th_7)
			__th_9 := xaBeWasmSdivM1Fix(kind, __th_8)
			__th_10 := xaObjWasmElse(__th_9)
			__th_11 := xaObjWasmLocalGet(ta, __th_10)
			__th_12 := xaObjWasmLocalGet(tb, __th_11)
			__th_13 := xaObjWasmOp(func() any { if alEqual(kind, "sdiv") { return 127 }; return 129 }(), __th_12)
			return xaObjWasmEnd(__th_13)
		}
	}()
	return alCons(xaBeWasmSet(xaAirVDstName(d), 126, fx_2, xaBeWasmWrap(dt, a3)), alTail(r1))
}

// For srem by -1 the result is 0: replace the negation result with 0 (sdiv keeps 0 - a, wrapping MIN).
func xaBeWasmSdivM1Fix(kind any, acc any) any {
	if alEqual(kind, "srem") {
		return xaObjWasmI64Const(0, xaObjWasmDrop(acc))
	} else {
		return acc
	}
}

// Lower a float binary op on f64 or f32 by destination type.
func xaBeWasmFbin(ins any, o64 any, o32 any, fx_2 any, mc any, acc any) any {
	d := alHead(xaAirInstDsts(ins))
	f32p := alEqual(xaBeWasmTyname(xaAirVDstType(d)), "f32")
	vt := func() any { if alTruthy(f32p) { return 125 }; return 124 }()
	r := xaBeWasmOp2(xaAirInstArgs(ins), vt, fx_2, mc, acc)
	return alCons(xaBeWasmSet(
		xaAirVDstName(d),
		vt,
		fx_2,
		alCons(func() any { if alTruthy(f32p) { return o32 }; return o64 }(), alHead(r)),
	), alTail(r))
}

// Lower l.fcmp (pred a b) producing b1, covering ordered and unordered IEEE predicates.
func xaBeWasmFcmp(ins any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	hasPred := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym")))
	p0 := func() any { if alTruthy(hasPred) { return stringDowncase(xaAirVOpArg1(alHead(args))) }; return "eq" }()
	pred := func() any {
		if alEqual(p0, "==") {
			return "eq"
		} else if alEqual(p0, "!=") {
			return "une"
		} else if alEqual(p0, "<") {
			return "olt"
		} else if alEqual(p0, "<=") {
			return "ole"
		} else if alEqual(p0, ">") {
			return "ogt"
		} else if alEqual(p0, ">=") {
			return "oge"
		} else {
			return p0
		}
	}()
	rem := func() any { if alTruthy(hasPred) { return alTail(args) }; return args }()
	f32p := (alEqual(xaBeWasmOpty(nth(0, rem), fx_2), "f32") ||
		alEqual(xaBeWasmOpty(nth(1, rem), fx_2), "f32"))
	vt := func() any { if alTruthy(f32p) { return 125 }; return 124 }()
	tf := func() any { if alTruthy(f32p) { return alGet(fx_2, "tg") }; return alGet(fx_2, "tf") }()
	tf2 := func() any { if alTruthy(f32p) { return alGet(fx_2, "tg2") }; return alGet(fx_2, "tf2") }()
	r0 := xaBeWasmOp(nth(0, rem), vt, nil, fx_2, mc, acc)
	a0 := xaObjWasmLocalSet(tf, alHead(r0))
	r1 := xaBeWasmOp(nth(1, rem), vt, nil, fx_2, alTail(r0), a0)
	a1 := xaObjWasmLocalSet(tf2, alHead(r1))
	o := func() any { if alTruthy(f32p) { return -6 }; return 0 }()
	ab := xaObjWasmLocalGet(tf2, xaObjWasmLocalGet(tf, nil))
	a2 := func() any {
		if (alEqual(pred, "eq") || alEqual(pred, "oeq")) {
			return xaBeWasmAccAppend(alCons((97 + o), ab), a1)
		} else if (alEqual(pred, "ne") || alEqual(pred, "une")) {
			return xaBeWasmAccAppend(alCons((98 + o), ab), a1)
		} else if (alEqual(pred, "lt") || alEqual(pred, "olt")) {
			return xaBeWasmAccAppend(alCons((99 + o), ab), a1)
		} else if (alEqual(pred, "gt") || alEqual(pred, "ogt")) {
			return xaBeWasmAccAppend(alCons((100 + o), ab), a1)
		} else if (alEqual(pred, "le") || alEqual(pred, "ole")) {
			return xaBeWasmAccAppend(alCons((101 + o), ab), a1)
		} else if (alEqual(pred, "ge") || alEqual(pred, "oge")) {
			return xaBeWasmAccAppend(alCons((102 + o), ab), a1)
		} else if alEqual(pred, "ult") {
			return xaBeWasmAccAppend(alCons(69, alCons((102 + o), ab)), a1)
		} else if alEqual(pred, "ule") {
			return xaBeWasmAccAppend(alCons(69, alCons((100 + o), ab)), a1)
		} else if alEqual(pred, "ugt") {
			return xaBeWasmAccAppend(alCons(69, alCons((101 + o), ab)), a1)
		} else if alEqual(pred, "uge") {
			return xaBeWasmAccAppend(alCons(69, alCons((99 + o), ab)), a1)
		} else if (alEqual(pred, "ord") || alEqual(pred, "uno") || alEqual(pred, "ueq") || alEqual(pred, "one")) {
			ord := func() any {
				__th_1 := nil
				__th_2 := xaObjWasmLocalGet(tf, __th_1)
				__th_3 := xaObjWasmLocalGet(tf, __th_2)
				__th_4 := alCons((97 + o), __th_3)
				__th_5 := xaObjWasmLocalGet(tf2, __th_4)
				__th_6 := xaObjWasmLocalGet(tf2, __th_5)
				__th_7 := alCons((97 + o), __th_6)
				return alCons(113, __th_7)
			}()
			one := func() any {
				__th_1 := nil
				__th_2 := xaObjWasmLocalGet(tf, __th_1)
				__th_3 := xaObjWasmLocalGet(tf2, __th_2)
				__th_4 := alCons((99 + o), __th_3)
				__th_5 := xaObjWasmLocalGet(tf, __th_4)
				__th_6 := xaObjWasmLocalGet(tf2, __th_5)
				__th_7 := alCons((100 + o), __th_6)
				return alCons(114, __th_7)
			}()
			if alEqual(pred, "ord") {
				return xaBeWasmAccAppend(ord, a1)
			} else if alEqual(pred, "uno") {
				return xaBeWasmAccAppend(alCons(69, ord), a1)
			} else if alEqual(pred, "one") {
				return xaBeWasmAccAppend(one, a1)
			} else {
				return xaBeWasmAccAppend(alCons(69, one), a1)
			}
		} else {
			panic(alCat("unsupported on wasm32: fcmp predicate ", pred))
		}
	}()
	return alCons(xaBeWasmSet(xaAirVDstName(alHead(xaAirInstDsts(ins))), 127, fx_2, a2), alTail(r1))
}

// AIR type name of an operand (vars from the value table, immediates by tag).
func xaBeWasmOpty(op any, fx_2 any) any {
	if alEq(xaAirVOpTag(op), alSym("var")) {
		return xaBeWasmVty(xaAirVOpArg1(op), alGet(fx_2, "valtbl"))
	} else {
		return xaBeWasmTyname(xaAirVOpType(op, nil))
	}
}

// Lower a unary op that calls a one-argument wasm runtime helper with i64 operand and result.
func xaBeWasmUnaryCall(ins any, helper any, fx_2 any, mc any, acc any) any {
	r := xaBeWasmOp(alHead(xaAirInstArgs(ins)), 126, nil, fx_2, mc, acc)
	d := alHead(xaAirInstDsts(ins))
	return alCons(xaBeWasmSet(
		xaAirVDstName(d),
		126,
		fx_2,
		xaObjWasmCall(nth(0, xaBeWasmFnInfo(helper, mc)), alHead(r)),
	), alTail(r))
}

// Lower a plain move-like op (val.bits, ptr<->i64, refine, fix.word with tag0) into the destination.
func xaBeWasmMove(ins any, fx_2 any, mc any, acc any) any {
	d := alHead(xaAirInstDsts(ins))
	dn := xaAirVDstName(d)
	vt := xaBeWasmLvt(dn, fx_2)
	r := xaBeWasmOp(alHead(xaAirInstArgs(ins)), vt, nil, fx_2, mc, acc)
	return alCons(xaBeWasmSet(dn, vt, fx_2, alHead(r)), alTail(r))
}

// Lower l.load family: (type T) base off.
func xaBeWasmEmitLoad(ins any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	rest := func() any { if (ty == nil) { return args }; return alTail(args) }()
	d := alHead(xaAirInstDsts(ins))
	mty := func() any { if (ty == nil) { return xaBeWasmTyname(xaAirVDstType(d)) }; return ty }()
	r := xaBeWasmAddr(
		nth(0, rest),
		func() any { if pairp(alTail(rest)) { return nth(1, rest) }; return []any{alSym("imm-i"), 0} }(),
		xaBeWasmMemWidth(mty),
		fx_2,
		mc,
		acc,
	)
	return alCons(xaBeWasmSet(xaAirVDstName(d), xaBeWasmMemVt(mty), fx_2, xaBeWasmLoadTy(mty, alHead(r))), alTail(r))
}

// Lower l.store family: (type T) base off val.
func xaBeWasmEmitStore(ins any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	rest := func() any { if (ty == nil) { return args }; return alTail(args) }()
	vop := nth(2, rest)
	mty := func() any { if (ty == nil) { return xaBeWasmOpty(vop, fx_2) }; return ty }()
	r0 := xaBeWasmAddr(nth(0, rest), nth(1, rest), xaBeWasmMemWidth(mty), fx_2, mc, acc)
	r1 := xaBeWasmOp(vop, xaBeWasmMemVt(mty), nil, fx_2, alTail(r0), alHead(r0))
	return alCons(xaBeWasmStoreTy(mty, alHead(r1)), alTail(r1))
}

// Lower l.loadx: (type T) base idx scale off.
func xaBeWasmEmitLoadx(ins any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	rest := func() any { if (ty == nil) { return args }; return alTail(args) }()
	d := alHead(xaAirInstDsts(ins))
	mty := func() any { if (ty == nil) { return xaBeWasmTyname(xaAirVDstType(d)) }; return ty }()
	off := func() any { if (xaListLen(rest) >= 4) { return nth(3, rest) }; return []any{alSym("imm-i"), 0} }()
	r := xaBeWasmAddrx(
		nth(0, rest),
		nth(1, rest),
		nth(2, rest),
		off,
		xaBeWasmMemWidth(mty),
		fx_2,
		mc,
		acc,
	)
	return alCons(xaBeWasmSet(xaAirVDstName(d), xaBeWasmMemVt(mty), fx_2, xaBeWasmLoadTy(mty, alHead(r))), alTail(r))
}

// Lower l.storex: (type T) base idx scale off val.
func xaBeWasmEmitStorex(ins any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	rest := func() any { if (ty == nil) { return args }; return alTail(args) }()
	n := xaListLen(rest)
	vop := nth(alWrap((n - 1)), rest)
	off := func() any { if (n >= 5) { return nth(3, rest) }; return []any{alSym("imm-i"), 0} }()
	mty := func() any { if (ty == nil) { return xaBeWasmOpty(vop, fx_2) }; return ty }()
	r0 := xaBeWasmAddrx(
		nth(0, rest),
		nth(1, rest),
		nth(2, rest),
		off,
		xaBeWasmMemWidth(mty),
		fx_2,
		mc,
		acc,
	)
	r1 := xaBeWasmOp(vop, xaBeWasmMemVt(mty), nil, fx_2, alTail(r0), alHead(r0))
	return alCons(xaBeWasmStoreTy(mty, alHead(r1)), alTail(r1))
}

// Lower l.store.wb obj off v: plain store followed by the rt_rem_slot generational/arena barrier.
func xaBeWasmEmitStoreWb(ins any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	obj := nth(0, args)
	off := nth(1, args)
	v := nth(2, args)
	r0 := xaBeWasmAddr(obj, off, 8, fx_2, mc, acc)
	r1 := xaBeWasmOp(v, 126, nil, fx_2, alTail(r0), alHead(r0))
	a2 := xaObjWasmMem(55, 3, 0, alHead(r1))
	r3 := xaBeWasmOp(obj, 126, nil, fx_2, alTail(r1), a2)
	r4 := xaBeWasmOp(off, 126, nil, fx_2, alTail(r3), alHead(r3))
	r5 := xaBeWasmOp(v, 126, nil, fx_2, alTail(r4), alCons(124, alHead(r4)))
	return alCons(xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_rem_slot", mc)), alHead(r5)), alTail(r5))
}

// Push the i32 address of a TC slot (+ optional index*8, bounds-checked when dynamic).
func xaBeWasmTcAddr(sname any, idx any, fx_2 any, mc any, acc any) any {
	sinfo := xaAirTcSlotInfo(sname)
	_ = func() any { if (sinfo == nil) { return func() any { panic(alCat("unsupported on wasm32: unknown TC slot ", alStr(sname))) }() }; return true }()
	off := (xaBeWasmTcBase() + nth(0, sinfo))
	if (idx == nil) {
		return alCons(xaObjWasmI32Const(off, acc), mc)
	} else if alEq(xaAirVOpTag(idx), alSym("imm-i")) {
		return alCons(xaObjWasmI32Const((off + (8 * xaAirVOpArg1(idx))), acc), mc)
	} else {
		r := xaBeWasmOp(idx, 126, nil, fx_2, mc, xaObjWasmI64Const(off, acc))
		return alCons(xaBeWasmChkAddr(8, fx_2, alTail(r), alCons(124, alCons(134, xaObjWasmI64Const(3, alHead(r))))), alTail(r))
	}
}

// Lower l.tc.load: [(type T)] slot [idx].
func xaBeWasmEmitTcLoad(ins any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	rem := func() any { if (ty == nil) { return args }; return alTail(args) }()
	d := alHead(xaAirInstDsts(ins))
	mty := func() any { if alTruthy(xaAirVFloatTypeP(xaAirVDstType(d))) { return "f64" }; return "i64" }()
	r := xaBeWasmTcAddr(
		xaAirVTcSlotName(alHead(rem)),
		func() any { if pairp(alTail(rem)) { return nth(1, rem) }; return nil }(),
		fx_2,
		mc,
		acc,
	)
	return alCons(xaBeWasmSet(xaAirVDstName(d), xaBeWasmMemVt(mty), fx_2, xaBeWasmLoadTy(mty, alHead(r))), alTail(r))
}

// Lower l.tc.store: [(type T)] slot [idx] value.
func xaBeWasmEmitTcStore(ins any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	rem := func() any { if (ty == nil) { return args }; return alTail(args) }()
	n := xaListLen(rem)
	mty0 := func() any { if (ty == nil) { return "i64" }; return ty }()
	mty := func() any { if alEqual(mty0, "f64") { return "f64" }; return "i64" }()
	r0 := xaBeWasmTcAddr(
		xaAirVTcSlotName(alHead(rem)),
		func() any { if (n == 3) { return nth(1, rem) }; return nil }(),
		fx_2,
		mc,
		acc,
	)
	r1 := xaBeWasmOp(nth(alWrap((n - 1)), rem), xaBeWasmMemVt(mty), nil, fx_2, alTail(r0), alHead(r0))
	return alCons(xaBeWasmStoreTy(mty, alHead(r1)), alTail(r1))
}

// Lower l.memcpy dst src n / l.memset dst byte n: a non-positive count is a no-op (as on x86-64 and AArch64), and a
// positive count or range outside linear memory raises the recoverable memory fault before memory.copy/fill can trap.
func xaBeWasmEmitMemBulk(ins any, copyP any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	tc := alGet(fx_2, "tc")
	r0 := xaBeWasmOp(nth(2, args), 126, nil, fx_2, mc, acc)
	a0 := func() any {
		__th_1 := alHead(r0)
		__th_2 := xaObjWasmLocalTee(tc, __th_1)
		__th_3 := xaObjWasmI64Const(0, __th_2)
		__th_4 := xaObjWasmOp(85, __th_3)
		__th_5 := xaObjWasmIf(64, __th_4)
		__th_6 := xaObjWasmLocalGet(tc, __th_5)
		__th_7 := xaObjWasmGlobalGet(xaBeWasmGMemlim(), __th_6)
		__th_8 := xaObjWasmOp(86, __th_7)
		__th_9 := xaObjWasmIf(64, __th_8)
		__th_10 := xaObjWasmCall(xaBeWasmFidx("rt_wasm_oob_trap", mc), __th_9)
		__th_11 := xaObjWasmUnreachable(__th_10)
		return xaObjWasmEnd(__th_11)
	}()
	r1 := xaBeWasmOp(nth(0, args), 126, nil, fx_2, alTail(r0), a0)
	a1 := xaBeWasmChkRange(tc, fx_2, alTail(r1), xaBeWasmChkAddr(1, fx_2, alTail(r1), alHead(r1)))
	r2 := func() any {
		if alTruthy(copyP) {
			r := xaBeWasmOp(nth(1, args), 126, nil, fx_2, alTail(r1), a1)
			return alCons(xaBeWasmChkRange(tc, fx_2, alTail(r), xaBeWasmChkAddr(1, fx_2, alTail(r), alHead(r))), alTail(r))
		} else {
			return xaBeWasmOp(nth(1, args), 127, nil, fx_2, alTail(r1), a1)
		}
	}()
	a3 := func() any {
		__th_1 := alHead(r2)
		__th_2 := xaObjWasmLocalGet(tc, __th_1)
		return xaObjWasmOp(167, __th_2)
	}()
	a4 := func() any { if alTruthy(copyP) { return xaObjWasmMemoryCopy(a3) }; return xaObjWasmMemoryFill(a3) }()
	return alCons(xaObjWasmEnd(a4), alTail(r2))
}

// Lower l.cas / l.xadd / l.xchg as plain read-modify-write (wasm32 modules are single-threaded).
func xaBeWasmEmitAtomic(ins any, kind any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	rem := func() any { if (ty == nil) { return args }; return alTail(args) }()
	dsts := xaAirInstDsts(ins)
	mty := func() any { if (ty == nil) { return xaBeWasmTyname(xaAirVDstType(alHead(dsts))) }; return ty }()
	mvt := xaBeWasmMemVt(mty)
	ta := alGet(fx_2, "ta")
	ti := alGet(fx_2, "ti")
	tb := alGet(fx_2, "tb")
	r0 := xaBeWasmAddr(nth(0, rem), nth(1, rem), xaBeWasmMemWidth(mty), fx_2, mc, acc)
	a0 := xaObjWasmLocalSet(ti, alHead(r0))
	oldA := xaBeWasmLoadTy(mty, xaObjWasmLocalGet(ti, a0))
	a1 := xaObjWasmLocalSet(tb, xaBeWasmConv(mvt, 126, oldA))
	if alEqual(kind, "cas") {
		r1 := xaBeWasmOp(nth(2, rem), 126, nil, fx_2, alTail(r0), xaObjWasmLocalGet(tb, a1))
		a2 := func() any {
			__th_1 := xaBeWasmWrap(mty, alHead(r1))
			__th_2 := xaObjWasmOp(81, __th_1)
			__th_3 := xaObjWasmLocalTee(alGet(fx_2, "ti2"), __th_2)
			__th_4 := xaObjWasmIf(64, __th_3)
			return xaObjWasmLocalGet(ti, __th_4)
		}()
		r2 := xaBeWasmOp(nth(3, rem), mvt, nil, fx_2, alTail(r1), a2)
		a3 := func() any {
			__th_1 := alHead(r2)
			__th_2 := xaBeWasmStoreTy(mty, __th_1)
			return xaObjWasmEnd(__th_2)
		}()
		a4 := func() any { if pairp(dsts) { return xaBeWasmSet(xaAirVDstName(alHead(dsts)), 126, fx_2, xaObjWasmLocalGet(tb, a3)) }; return a3 }()
		a5 := func() any { if (xaListLen(dsts) >= 2) { return xaBeWasmSet(xaAirVDstName(nth(1, dsts)), 127, fx_2, xaObjWasmLocalGet(alGet(fx_2, "ti2"), a4)) }; return a4 }()
		return alCons(a5, alTail(r2))
	} else {
		a2 := xaObjWasmLocalGet(ti, a1)
		r1 := xaBeWasmOp(
			nth(2, rem),
			126,
			nil,
			fx_2,
			alTail(r0),
			func() any { if alEqual(kind, "xadd") { return xaObjWasmLocalGet(tb, a2) }; return a2 }(),
		)
		a3 := func() any { if alEqual(kind, "xadd") { return alCons(124, alHead(r1)) }; return alHead(r1) }()
		a4 := xaBeWasmStoreTy(mty, xaBeWasmConv(126, mvt, a3))
		a5 := func() any { if pairp(dsts) { return xaBeWasmSet(xaAirVDstName(alHead(dsts)), 126, fx_2, xaObjWasmLocalGet(tb, a4)) }; return a4 }()
		return alCons(a5, alTail(r1))
	}
}

// Syscall names emulated by `rt_wasm_sys_<name>` routines.
func xaBeWasmSysRoutineP(nm any) any {
	return (alEqual(nm, "mmap") ||
		alEqual(nm, "munmap") ||
		alEqual(nm, "write") ||
		alEqual(nm, "read") ||
		alEqual(nm, "exit_group") ||
		alEqual(nm, "exit") ||
		alEqual(nm, "clock_gettime"))
}

// Model the few portable runtime probes with defined single-instance behavior.
func xaBeWasmSysConst(nm any) any {
	if (alEqual(nm, "futex") ||
		alEqual(nm, "sched_yield") ||
		alEqual(nm, "nanosleep") ||
		alEqual(nm, "madvise") ||
		alEqual(nm, "mprotect") ||
		alEqual(nm, "rt_sigaction") ||
		alEqual(nm, "rt_sigprocmask") ||
		alEqual(nm, "sigaltstack") ||
		alEqual(nm, "close") ||
		alEqual(nm, "fsync") ||
		alEqual(nm, "membarrier") ||
		alEqual(nm, "set_robust_list") ||
		alEqual(nm, "munlock") ||
		alEqual(nm, "mlock")) {
		return 0
	} else if (alEqual(nm, "getpid") || alEqual(nm, "gettid") || alEqual(nm, "getppid")) {
		return 1
	} else if (alEqual(nm, "getuid") ||
		alEqual(nm, "geteuid") ||
		alEqual(nm, "getgid") ||
		alEqual(nm, "getegid")) {
		return 0
	} else {
		return nil
	}
}

// Format a user-facing diagnostic for an unsupported syscall on wasm32.
func xaBeWasmUnsupSysMsg(nm any, wasi any) any {
	if (alEqual(nm, "openat") ||
		alEqual(nm, "open") ||
		alEqual(nm, "statx") ||
		alEqual(nm, "newfstatat") ||
		alEqual(nm, "fstat") ||
		alEqual(nm, "stat") ||
		alEqual(nm, "lstat") ||
		alEqual(nm, "unlinkat") ||
		alEqual(nm, "unlink") ||
		alEqual(nm, "mkdirat") ||
		alEqual(nm, "mkdir") ||
		alEqual(nm, "renameat") ||
		alEqual(nm, "rename") ||
		alEqual(nm, "getdents64") ||
		alEqual(nm, "readlinkat") ||
		alEqual(nm, "getcwd") ||
		alEqual(nm, "ftruncate") ||
		alEqual(nm, "lseek")) {
		return alCat("unsupported on ", func() any { if alTruthy(wasi) { return "wasm32-wasi" }; return "wasm32" }(), ": filesystem access (", func() any {
			if alEqual(nm, "openat") {
				return "open"
			} else if alEqual(nm, "statx") {
				return "stat"
			} else {
				return nm
			}
		}(), ")")
	} else {
		return alCat("unsupported on wasm32: syscall ", nm)
	}
}

// Lower a supported syscall to emulation or a documented probe result.
func xaBeWasmEmitSys(ins any, bi any, ii any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	nm := stringDowncase(alStr(xaAirVOpArg1(alHead(args))))
	dsts := xaAirInstDsts(ins)
	rnm := alCat("rt_wasm_sys_", nm)
	if (alTruthy(xaBeWasmSysRoutineP(nm)) && (!(xaBeWasmFnInfo(rnm, mc) == nil))) {
		info := xaBeWasmFnInfo(rnm, mc)
		np := xaListLen(nth(1, info))
		cargs := xaBeWasmTakePad(alTail(args), np, nil)
		r := xaBeWasmOps(cargs, xaBeWasmInfoPvts(info), fx_2, mc, acc)
		a1 := xaObjWasmCall(nth(0, info), alHead(r))
		return alCons(func() any { if pairp(dsts) { return xaBeWasmSet(xaAirVDstName(alHead(dsts)), 126, fx_2, a1) }; return xaObjWasmDrop(a1) }(), alTail(r))
	} else {
		v := xaBeWasmSysConst(nm)
		if (v == nil) {
			panic(xaBeWasmUnsupSysMsg(nm, alGet(mc, "wasi")))
		} else {
			return alCons(func() any { if pairp(dsts) { return xaBeWasmSet(xaAirVDstName(alHead(dsts)), 126, fx_2, xaObjWasmI64Const(v, acc)) }; return acc }(), mc)
		}
	}
}

// Take exactly n operands, padding with (imm-i 0).
func xaBeWasmTakePad(xs any, n any, acc any) any {
	if (n <= 0) {
		return reverse(acc)
	} else if (xs == nil) {
		return xaBeWasmTakePad(nil, alWrap((n - 1)), alCons([]any{alSym("imm-i"), 0}, acc))
	} else {
		return xaBeWasmTakePad(alTail(xs), alWrap((n - 1)), alCons(alHead(xs), acc))
	}
}

// Store nil into every shadow slot not holding a value live across safepoint (bi, ii) (arena-exit scrub).
func xaBeWasmScrub(live any, fx_2 any, acc any) any {
	return xaBeWasmScrubLoop(
		0,
		alGet(fx_2, "N"),
		xaBeWasmSetAddList(xaBeWasmSlotIds(live, fx_2, nil), map[any]any{}),
		fx_2,
		acc,
	)
}

// Map live names to their slot indices.
func xaBeWasmSlotIds(names any, fx_2 any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		return xaBeWasmSlotIds(alTail(names), fx_2, alCons(alGet(alGet(fx_2, "slots"), alHead(names)), acc))
	}
}

// Scrub loop over slot indices.
func xaBeWasmScrubLoop(k any, n any, keep any, fx_2 any, acc any) any {
	if (k >= n) {
		return acc
	} else {
		return xaBeWasmScrubLoop(
			alWrap((k + 1)),
			n,
			keep,
			fx_2,
			func() any {
				if (!(alGet(keep, k) == nil)) {
					return acc
				} else {
					__th_1 := acc
					__th_2 := xaObjWasmLocalGet(alGet(fx_2, "tsb"), __th_1)
					__th_3 := xaObjWasmI64Const(7, __th_2)
					return xaObjWasmMem(55, 3, alWrap((8 * k)), __th_3)
				}
			}(),
		)
	}
}

// Lower h.arena.exit: scrub dead slots, then rt_arena_exit (one value) or rt_arena_exit_mv (staged values).
func xaBeWasmEmitArenaExit(ins any, bi any, ii any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	xs := xaBeWasmAcross(bi, ii, fx_2)
	a0 := xaBeWasmSpill(xs, fx_2, acc)
	if (xaListLen(dsts) <= 1) {
		r := func() any { if pairp(args) { return xaBeWasmOp(alHead(args), 126, nil, fx_2, mc, a0) }; return alCons(xaObjWasmI64Const(7, a0), mc) }()
		a1 := func() any {
			__th_1 := alHead(r)
			__th_2 := xaObjWasmLocalSet(alGet(fx_2, "ta"), __th_1)
			__th_3 := xaBeWasmScrub(xs, fx_2, __th_2)
			__th_4 := xaObjWasmLocalGet(alGet(fx_2, "ta"), __th_3)
			return xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_arena_exit", mc)), __th_4)
		}()
		a2 := func() any { if pairp(dsts) { return xaBeWasmSet(xaAirVDstName(alHead(dsts)), 126, fx_2, a1) }; return xaObjWasmDrop(a1) }()
		return alCons(xaBeWasmReload(xs, fx_2, a2), alTail(r))
	} else {
		r := xaBeWasmStage(args, 0, fx_2, mc, a0)
		keep := xaBeWasmScrubKeepStage(xs, xaListLen(args), fx_2)
		a1 := func() any {
			__th_1 := alHead(r)
			__th_2 := xaBeWasmScrubLoop(0, alGet(fx_2, "N"), keep, fx_2, __th_1)
			return xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_arena_exit_mv", mc)), __th_2)
		}()
		a2 := xaBeWasmClearStage(xaListLen(args), fx_2, xaBeWasmUnstage(dsts, 0, fx_2, a1))
		return alCons(xaBeWasmReload(xs, fx_2, a2), alTail(r))
	}
}

// Keep-set for multi-value arena exit: live slots plus the staged result slots.
func xaBeWasmScrubKeepStage(live any, n any, fx_2 any) any {
	return xaBeWasmKeepRange(
		alGet(fx_2, "K"),
		n,
		xaBeWasmSetAddList(xaBeWasmSlotIds(live, fx_2, nil), map[any]any{}),
	)
}

// Add slot indices base..base+n-1 to a keep set.
func xaBeWasmKeepRange(base any, n any, m any) any {
	if (n <= 0) {
		return m
	} else {
		return xaBeWasmKeepRange(alWrap((base + 1)), alWrap((n - 1)), alPut(m, base, true))
	}
}

// Move staged stage-slot values back into destinations.
func xaBeWasmUnstage(dsts any, j any, fx_2 any, acc any) any {
	if (dsts == nil) {
		return acc
	} else {
		return xaBeWasmUnstage(
			alTail(dsts),
			alWrap((j + 1)),
			fx_2,
			xaBeWasmSet(
				xaAirVDstName(alHead(dsts)),
				126,
				fx_2,
				func() any {
					__th_1 := acc
					__th_2 := xaObjWasmLocalGet(alGet(fx_2, "tsb"), __th_1)
					return xaObjWasmMem(41, 3, alWrap((8 * alWrap((alGet(fx_2, "K") + j)))), __th_2)
				}(),
			),
		)
	}
}

// Lower conversion/bit ops with a single operand.
func xaBeWasmEmitUnary(ins any, op any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	src := func() any { if (ty == nil) { return alHead(args) }; return nth(1, args) }()
	d := alHead(xaAirInstDsts(ins))
	dn := xaAirVDstName(d)
	dt := xaBeWasmTyname(xaAirVDstType(d))
	sty := xaBeWasmOpty(src, fx_2)
	if alEqual(op, "l.zext") {
		if alEqual(sty, "b1") {
			r := xaBeWasmOp(src, 127, nil, fx_2, mc, acc)
			return alCons(xaBeWasmSet(dn, 126, fx_2, alCons(173, alHead(r))), alTail(r))
		} else {
			r := xaBeWasmOp(src, 126, nil, fx_2, mc, acc)
			zm := xaBeWasmZmask(sty)
			return alCons(xaBeWasmSet(
				dn,
				126,
				fx_2,
				func() any { if (zm == nil) { return alHead(r) }; return alCons(131, xaObjWasmI64Const(zm, alHead(r))) }(),
			), alTail(r))
		}
	} else if alEqual(op, "l.sext") {
		if alEqual(sty, "b1") {
			r := xaBeWasmOp(src, 127, nil, fx_2, mc, xaObjWasmI64Const(0, acc))
			return alCons(xaBeWasmSet(dn, 126, fx_2, alCons(125, alCons(173, alHead(r)))), alTail(r))
		} else {
			r := xaBeWasmOp(src, 126, nil, fx_2, mc, acc)
			return alCons(xaBeWasmSet(dn, 126, fx_2, xaBeWasmWrap(dt, xaBeWasmWrap(sty, alHead(r)))), alTail(r))
		}
	} else if alEqual(op, "l.trunc") {
		if alEqual(dt, "b1") {
			r := xaBeWasmOp(src, 126, nil, fx_2, mc, acc)
			return alCons(xaBeWasmSet(dn, 127, fx_2, alCons(113, xaObjWasmI32Const(1, alCons(167, alHead(r))))), alTail(r))
		} else {
			r := xaBeWasmOp(src, 126, nil, fx_2, mc, acc)
			return alCons(xaBeWasmSet(dn, 126, fx_2, xaBeWasmWrap(dt, alHead(r))), alTail(r))
		}
	} else if alEqual(op, "l.bitcast") {
		svt := xaBeWasmVt(sty)
		dvt := xaBeWasmVt(dt)
		r := xaBeWasmOp(src, svt, nil, fx_2, mc, acc)
		a1 := func() any {
			if ((svt == 125) && (dvt == 126)) {
				return alCons(172, alCons(188, alHead(r)))
			} else if ((svt == 126) && (dvt == 125)) {
				return alCons(190, alCons(167, alHead(r)))
			} else {
				return xaBeWasmConv(svt, dvt, alHead(r))
			}
		}()
		a2 := func() any { if ((dvt == 126) && alEqual(dt, "i32") && (!(svt == 125))) { return alCons(196, a1) }; return a1 }()
		return alCons(xaBeWasmSet(dn, dvt, fx_2, a2), alTail(r))
	} else if alEqual(op, "l.not") {
		if alEqual(dt, "b1") {
			r := xaBeWasmOp(src, 127, nil, fx_2, mc, acc)
			return alCons(xaBeWasmSet(dn, 127, fx_2, alCons(69, alHead(r))), alTail(r))
		} else {
			r := xaBeWasmOp(src, 126, nil, fx_2, mc, acc)
			return alCons(xaBeWasmSet(dn, 126, fx_2, xaBeWasmWrap(dt, alCons(133, xaObjWasmI64Const(-1, alHead(r))))), alTail(r))
		}
	} else if alEqual(op, "l.neg") {
		r := xaBeWasmOp(src, 126, nil, fx_2, mc, xaObjWasmI64Const(0, acc))
		return alCons(xaBeWasmSet(dn, 126, fx_2, xaBeWasmWrap(dt, alCons(125, alHead(r)))), alTail(r))
	} else if alEqual(op, "l.clz") {
		r := xaBeWasmOp(src, 126, nil, fx_2, mc, acc)
		return alCons(xaBeWasmSet(dn, 126, fx_2, alCons(121, alHead(r))), alTail(r))
	} else if alEqual(op, "l.ctz") {
		r := xaBeWasmOp(src, 126, nil, fx_2, mc, acc)
		return alCons(xaBeWasmSet(dn, 126, fx_2, alCons(122, alHead(r))), alTail(r))
	} else if alEqual(op, "l.popcnt") {
		r := xaBeWasmOp(src, 126, nil, fx_2, mc, acc)
		zm := xaBeWasmZmask(dt)
		a1 := func() any { if (zm == nil) { return alHead(r) }; return alCons(131, xaObjWasmI64Const(zm, alHead(r))) }()
		return alCons(xaBeWasmSet(dn, 126, fx_2, alCons(123, a1)), alTail(r))
	} else if alEqual(op, "l.bswap") {
		r := xaBeWasmOp(src, 126, nil, fx_2, mc, acc)
		a1 := xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_wasm_bswap64", mc)), alHead(r))
		a2 := func() any {
			if alEqual(dt, "i8") {
				return alCons(194, alHead(r))
			} else if alEqual(dt, "i16") {
				return alCons(195, alCons(135, xaObjWasmI64Const(48, a1)))
			} else if alEqual(dt, "i32") {
				return alCons(196, alCons(135, xaObjWasmI64Const(32, a1)))
			} else {
				return a1
			}
		}()
		return alCons(xaBeWasmSet(dn, 126, fx_2, a2), alTail(r))
	} else if alEqual(op, "l.fsqrt") {
		f32p := alEqual(dt, "f32")
		r := xaBeWasmOp(
			src,
			func() any { if alTruthy(f32p) { return 125 }; return 124 }(),
			nil,
			fx_2,
			mc,
			acc,
		)
		return alCons(xaBeWasmSet(
			dn,
			func() any { if alTruthy(f32p) { return 125 }; return 124 }(),
			fx_2,
			alCons(func() any { if alTruthy(f32p) { return 145 }; return 159 }(), alHead(r)),
		), alTail(r))
	} else if alEqual(op, "l.cvt.i64.f64") {
		tf := alGet(fx_2, "tf")
		r := xaBeWasmOp(src, 124, nil, fx_2, mc, acc)
		a1 := func() any {
			__th_1 := alHead(r)
			__th_2 := xaObjWasmLocalTee(tf, __th_1)
			__th_3 := xaObjWasmLocalGet(tf, __th_2)
			__th_4 := xaObjWasmOp(97, __th_3)
			__th_5 := xaObjWasmLocalGet(tf, __th_4)
			__th_6 := xaObjWasmF64ConstBits(-4332462841530417152, __th_5)
			__th_7 := xaObjWasmOp(102, __th_6)
			__th_8 := xaObjWasmOp(113, __th_7)
			__th_9 := xaObjWasmLocalGet(tf, __th_8)
			__th_10 := xaObjWasmF64ConstBits(4890909195324358656, __th_9)
			__th_11 := xaObjWasmOp(99, __th_10)
			__th_12 := xaObjWasmOp(113, __th_11)
			__th_13 := xaObjWasmIf(126, __th_12)
			__th_14 := xaObjWasmLocalGet(tf, __th_13)
			__th_15 := xaObjWasmOp(176, __th_14)
			__th_16 := xaObjWasmElse(__th_15)
			__th_17 := xaObjWasmI64Const(-9223372036854775808, __th_16)
			return xaObjWasmEnd(__th_17)
		}()
		return alCons(xaBeWasmSet(dn, 126, fx_2, a1), alTail(r))
	} else if alEqual(op, "l.cvt.f64.i64") {
		f32p := alEqual(dt, "f32")
		r := xaBeWasmOp(src, 126, nil, fx_2, mc, acc)
		return alCons(xaBeWasmSet(
			dn,
			func() any { if alTruthy(f32p) { return 125 }; return 124 }(),
			fx_2,
			alCons(func() any { if alTruthy(f32p) { return 180 }; return 185 }(), alHead(r)),
		), alTail(r))
	} else if alEqual(op, "l.cvt.f32.f64") {
		r := xaBeWasmOp(src, 124, nil, fx_2, mc, acc)
		return alCons(xaBeWasmSet(dn, 125, fx_2, alCons(182, alHead(r))), alTail(r))
	} else if alEqual(op, "l.cvt.f64.f32") {
		r := xaBeWasmOp(src, 125, nil, fx_2, mc, acc)
		return alCons(xaBeWasmSet(dn, 124, fx_2, alCons(187, alHead(r))), alTail(r))
	} else {
		panic(alCat("unsupported on wasm32: ", op))
	}
}

// Lower l.rotr32 x k (32-bit rotate; sign-extended for i32 destinations, zero-extended otherwise).
func xaBeWasmEmitRotr32(ins any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	d := alHead(xaAirInstDsts(ins))
	r0 := xaBeWasmOp(nth(0, args), 127, nil, fx_2, mc, acc)
	r1 := xaBeWasmOp(nth(1, args), 127, nil, fx_2, alTail(r0), alHead(r0))
	a2 := alCons(func() any { if alEqual(xaBeWasmTyname(xaAirVDstType(d)), "i32") { return 172 }; return 173 }(), alCons(120, alHead(r1)))
	return alCons(xaBeWasmSet(xaAirVDstName(d), 126, fx_2, a2), alTail(r1))
}

// Lower l.select c a b with numeric wasm `select`.
func xaBeWasmEmitSelect(ins any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	d := alHead(xaAirInstDsts(ins))
	dn := xaAirVDstName(d)
	vt := xaBeWasmLvt(dn, fx_2)
	r0 := xaBeWasmOp(nth(1, args), vt, nil, fx_2, mc, acc)
	r1 := xaBeWasmOp(nth(2, args), vt, nil, fx_2, alTail(r0), alHead(r0))
	r2 := xaBeWasmOp(nth(0, args), 127, nil, fx_2, alTail(r1), alHead(r1))
	return alCons(xaBeWasmSet(dn, vt, fx_2, xaObjWasmSelect(alHead(r2))), alTail(r2))
}

// Lower l.fma a b c through the software fused multiply-add helper (f32 via exact f64 product).
func xaBeWasmEmitFma(ins any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	d := alHead(xaAirInstDsts(ins))
	f32p := alEqual(xaBeWasmTyname(xaAirVDstType(d)), "f32")
	vt := func() any { if alTruthy(f32p) { return 125 }; return 124 }()
	r0 := xaBeWasmOp(nth(0, args), vt, nil, fx_2, mc, acc)
	a0 := func() any { if alTruthy(f32p) { return alCons(187, alHead(r0)) }; return alHead(r0) }()
	r1 := xaBeWasmOp(nth(1, args), vt, nil, fx_2, alTail(r0), a0)
	a1 := func() any { if alTruthy(f32p) { return alCons(187, alHead(r1)) }; return alHead(r1) }()
	r2 := xaBeWasmOp(nth(2, args), vt, nil, fx_2, alTail(r1), a1)
	a2 := func() any { if alTruthy(f32p) { return alCons(187, alHead(r2)) }; return alHead(r2) }()
	a3 := xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_wasm_fma", mc)), a2)
	return alCons(xaBeWasmSet(
		xaAirVDstName(d),
		vt,
		fx_2,
		func() any { if alTruthy(f32p) { return alCons(182, a3) }; return a3 }(),
	), alTail(r2))
}

// Lower l.sym.addr: function symbols become closure-thunk table slots, data symbols their linear address.
func xaBeWasmEmitSymAddr(ins any, fx_2 any, mc any, acc any) any {
	lbl := alStr(xaAirVOpArg1(alHead(xaAirInstArgs(ins))))
	dn := xaAirVDstName(alHead(xaAirInstDsts(ins)))
	fnm := xaBeWasmCodeLblName(lbl, mc)
	if (fnm == nil) {
		return alCons(xaBeWasmSet(dn, 126, fx_2, xaBeWasmAddr64(lbl, 0, acc)), mc)
	} else {
		sr := xaBeWasmThunkSlot(fnm, mc)
		return alCons(xaBeWasmSet(dn, 126, fx_2, xaObjWasmI64Const(alHead(sr), acc)), alTail(sr))
	}
}

// Lower a call to the named intrinsic with no operands, storing an i64 result into the first destination.
func xaBeWasmEmitNullaryCall(ins any, nm any, pre any, fx_2 any, mc any, acc any) any {
	a1 := xaObjWasmCall(nth(0, xaBeWasmFnInfo(nm, mc)), xaBeWasmAccAppend(pre, acc))
	dsts := xaAirInstDsts(ins)
	return alCons(func() any { if pairp(dsts) { return xaBeWasmSet(xaAirVDstName(alHead(dsts)), 126, fx_2, a1) }; return xaObjWasmDrop(a1) }(), mc)
}

// Main per-instruction AIR-L -> wasm lowering dispatcher (every opcode lowered or rejected explicitly).
func xaBeWasmLowerInst(ins any, bi any, ii any, fx_2 any, mc any, acc any) any {
	op := alStr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	d0 := func() any { if pairp(dsts) { return xaAirVDstName(alHead(dsts)) }; return nil }()
	if alEqual(op, "h.const") {
		r := xaBeWasmOp(alHead(args), xaBeWasmLvt(d0, fx_2), true, fx_2, mc, acc)
		return alCons(xaBeWasmSet(d0, xaBeWasmLvt(d0, fx_2), fx_2, alHead(r)), alTail(r))
	} else if alEqual(op, "l.add") {
		return xaBeWasmAlu(ins, 124, 106, fx_2, mc, acc)
	} else if alEqual(op, "l.sub") {
		return xaBeWasmAlu(ins, 125, 107, fx_2, mc, acc)
	} else if alEqual(op, "l.mul") {
		return xaBeWasmAlu(ins, 126, 108, fx_2, mc, acc)
	} else if alEqual(op, "l.and") {
		return xaBeWasmAlu(ins, 131, 113, fx_2, mc, acc)
	} else if alEqual(op, "l.or") {
		return xaBeWasmAlu(ins, 132, 114, fx_2, mc, acc)
	} else if alEqual(op, "l.xor") {
		return xaBeWasmAlu(ins, 133, 115, fx_2, mc, acc)
	} else if alEqual(op, "l.ptr.add") {
		return xaBeWasmAlu(ins, 124, 106, fx_2, mc, acc)
	} else if alEqual(op, "l.eq") {
		return xaBeWasmCmp(ins, 81, 70, fx_2, mc, acc)
	} else if alEqual(op, "l.ne") {
		return xaBeWasmCmp(ins, 82, 71, fx_2, mc, acc)
	} else if alEqual(op, "l.lt") {
		return xaBeWasmCmp(ins, 83, 72, fx_2, mc, acc)
	} else if alEqual(op, "l.le") {
		return xaBeWasmCmp(ins, 87, 76, fx_2, mc, acc)
	} else if alEqual(op, "l.gt") {
		return xaBeWasmCmp(ins, 85, 74, fx_2, mc, acc)
	} else if alEqual(op, "l.ge") {
		return xaBeWasmCmp(ins, 89, 78, fx_2, mc, acc)
	} else if alEqual(op, "l.ult") {
		return xaBeWasmCmp(ins, 84, 73, fx_2, mc, acc)
	} else if alEqual(op, "l.ule") {
		return xaBeWasmCmp(ins, 88, 77, fx_2, mc, acc)
	} else if alEqual(op, "l.ugt") {
		return xaBeWasmCmp(ins, 86, 75, fx_2, mc, acc)
	} else if alEqual(op, "l.uge") {
		return xaBeWasmCmp(ins, 90, 79, fx_2, mc, acc)
	} else if alEqual(op, "l.shl") {
		return xaBeWasmShift(ins, "shl", fx_2, mc, acc)
	} else if alEqual(op, "l.shr") {
		return xaBeWasmShift(ins, "shr", fx_2, mc, acc)
	} else if alEqual(op, "l.sar") {
		return xaBeWasmShift(ins, "sar", fx_2, mc, acc)
	} else if alEqual(op, "l.add.ovf") {
		return xaBeWasmOvf(ins, "add", fx_2, mc, acc)
	} else if alEqual(op, "l.sub.ovf") {
		return xaBeWasmOvf(ins, "sub", fx_2, mc, acc)
	} else if alEqual(op, "l.mul.ovf") {
		return xaBeWasmOvf(ins, "mul", fx_2, mc, acc)
	} else if alEqual(op, "l.add.c") {
		return xaBeWasmOvf(ins, "addc", fx_2, mc, acc)
	} else if alEqual(op, "l.sub.c") {
		return xaBeWasmOvf(ins, "subc", fx_2, mc, acc)
	} else if alEqual(op, "l.sdiv") {
		return xaBeWasmDivrem(ins, "sdiv", fx_2, mc, acc)
	} else if alEqual(op, "l.udiv") {
		return xaBeWasmDivrem(ins, "udiv", fx_2, mc, acc)
	} else if alEqual(op, "l.srem") {
		return xaBeWasmDivrem(ins, "srem", fx_2, mc, acc)
	} else if alEqual(op, "l.urem") {
		return xaBeWasmDivrem(ins, "urem", fx_2, mc, acc)
	} else if (alEqual(op, "l.mulh") || alEqual(op, "l.umulh")) {
		r := xaBeWasmOp2(args, 126, fx_2, mc, acc)
		return alCons(xaBeWasmSet(
			d0,
			126,
			fx_2,
			xaObjWasmCall(
				nth(
					0,
					xaBeWasmFnInfo(
						func() any { if alEqual(op, "l.mulh") { return "rt_wasm_mulh" }; return "rt_wasm_umulh" }(),
						mc,
					),
				),
				alHead(r),
			),
		), alTail(r))
	} else if alEqual(op, "l.select") {
		return xaBeWasmEmitSelect(ins, fx_2, mc, acc)
	} else if (alEqual(op, "l.val.bits") ||
		alEqual(op, "l.ptr.to.i64") ||
		alEqual(op, "l.i64.to.ptr") ||
		alEqual(op, "l.val.from.i64") ||
		alEqual(op, "h.refine")) {
		return xaBeWasmMove(ins, fx_2, mc, acc)
	} else if alEqual(op, "l.fix.word") {
		if (!(xaAirVGetAttr(xaAirInstAttrs(ins), "tag0") == nil)) {
			return xaBeWasmMove(ins, fx_2, mc, acc)
		} else {
			r := xaBeWasmOp(alHead(args), 126, nil, fx_2, mc, acc)
			return alCons(xaBeWasmSet(d0, 126, fx_2, alCons(131, xaObjWasmI64Const(-8, alHead(r)))), alTail(r))
		}
	} else if alEqual(op, "l.tag") {
		r := xaBeWasmOp(alHead(args), 126, nil, fx_2, mc, acc)
		return alCons(xaBeWasmSet(
			d0,
			126,
			fx_2,
			alCons(124, xaObjWasmI64Const(xaAirVOpArg1(nth(1, args)), alHead(r))),
		), alTail(r))
	} else if alEqual(op, "l.addr") {
		r := xaBeWasmOp(alHead(args), 126, nil, fx_2, mc, acc)
		return alCons(xaBeWasmSet(d0, 126, fx_2, alCons(131, xaObjWasmI64Const(-8, alHead(r)))), alTail(r))
	} else if (alEqual(op, "l.load") ||
		alEqual(op, "l.load.imm") ||
		alEqual(op, "l.load.vol") ||
		alEqual(op, "l.load.acq") ||
		alEqual(op, "l.load.sc")) {
		return xaBeWasmEmitLoad(ins, fx_2, mc, acc)
	} else if (alEqual(op, "l.store") || alEqual(op, "l.store.rel") || alEqual(op, "l.store.sc")) {
		return xaBeWasmEmitStore(ins, fx_2, mc, acc)
	} else if alEqual(op, "l.loadx") {
		return xaBeWasmEmitLoadx(ins, fx_2, mc, acc)
	} else if alEqual(op, "l.storex") {
		return xaBeWasmEmitStorex(ins, fx_2, mc, acc)
	} else if alEqual(op, "l.store.wb") {
		return xaBeWasmEmitStoreWb(ins, fx_2, mc, acc)
	} else if alEqual(op, "l.alloc") {
		return xaBeWasmEmitAlloc(ins, bi, ii, fx_2, mc, acc)
	} else if alEqual(op, "l.alloc.fill") {
		return xaBeWasmEmitAllocFill(ins, bi, ii, fx_2, mc, acc)
	} else if alEqual(op, "l.alloca") {
		off := alGet(alGet(fx_2, "alloca"), d0)
		return alCons(xaBeWasmSet(
			d0,
			126,
			fx_2,
			func() any {
				__th_1 := acc
				__th_2 := xaObjWasmLocalGet(alGet(fx_2, "tlow"), __th_1)
				__th_3 := xaObjWasmOp(173, __th_2)
				__th_4 := xaObjWasmI64Const(off, __th_3)
				return xaObjWasmOp(124, __th_4)
			}(),
		), mc)
	} else if alEqual(op, "l.hp.get") {
		return alCons(xaBeWasmSet(d0, 126, fx_2, xaObjWasmGlobalGet(xaBeWasmGHp(), acc)), mc)
	} else if alEqual(op, "l.hl.get") {
		return alCons(xaBeWasmSet(d0, 126, fx_2, xaObjWasmGlobalGet(xaBeWasmGHl(), acc)), mc)
	} else if alEqual(op, "l.fp.get") {
		return alCons(xaBeWasmSet(d0, 126, fx_2, xaObjWasmGlobalGet(xaBeWasmGFp(), acc)), mc)
	} else if alEqual(op, "l.clo.self") {
		return alCons(xaBeWasmSet(d0, 126, fx_2, xaObjWasmGlobalGet(xaBeWasmGClo(), acc)), mc)
	} else if alEqual(op, "l.hp.set") {
		r := xaBeWasmOp(alHead(args), 126, nil, fx_2, mc, acc)
		return alCons(xaObjWasmGlobalSet(xaBeWasmGHp(), alHead(r)), alTail(r))
	} else if alEqual(op, "l.hl.set") {
		r := xaBeWasmOp(alHead(args), 126, nil, fx_2, mc, acc)
		return alCons(xaObjWasmGlobalSet(xaBeWasmGHl(), alHead(r)), alTail(r))
	} else if alEqual(op, "l.sym.addr") {
		return xaBeWasmEmitSymAddr(ins, fx_2, mc, acc)
	} else if alEqual(op, "l.tc.load") {
		return xaBeWasmEmitTcLoad(ins, fx_2, mc, acc)
	} else if alEqual(op, "l.tc.store") {
		return xaBeWasmEmitTcStore(ins, fx_2, mc, acc)
	} else if alEqual(op, "l.memcpy") {
		return xaBeWasmEmitMemBulk(ins, true, fx_2, mc, acc)
	} else if alEqual(op, "l.memset") {
		return xaBeWasmEmitMemBulk(ins, nil, fx_2, mc, acc)
	} else if alEqual(op, "l.cas") {
		return xaBeWasmEmitAtomic(ins, "cas", fx_2, mc, acc)
	} else if alEqual(op, "l.xadd") {
		return xaBeWasmEmitAtomic(ins, "xadd", fx_2, mc, acc)
	} else if alEqual(op, "l.xchg") {
		return xaBeWasmEmitAtomic(ins, "xchg", fx_2, mc, acc)
	} else if alEqual(op, "l.fadd") {
		return xaBeWasmFbin(ins, 160, 146, fx_2, mc, acc)
	} else if alEqual(op, "l.fsub") {
		return xaBeWasmFbin(ins, 161, 147, fx_2, mc, acc)
	} else if alEqual(op, "l.fmul") {
		return xaBeWasmFbin(ins, 162, 148, fx_2, mc, acc)
	} else if alEqual(op, "l.fdiv") {
		return xaBeWasmFbin(ins, 163, 149, fx_2, mc, acc)
	} else if alEqual(op, "l.fma") {
		return xaBeWasmEmitFma(ins, fx_2, mc, acc)
	} else if alEqual(op, "l.fcmp") {
		return xaBeWasmFcmp(ins, fx_2, mc, acc)
	} else if (alEqual(op, "l.zext") ||
		alEqual(op, "l.sext") ||
		alEqual(op, "l.trunc") ||
		alEqual(op, "l.bitcast") ||
		alEqual(op, "l.not") ||
		alEqual(op, "l.neg") ||
		alEqual(op, "l.clz") ||
		alEqual(op, "l.ctz") ||
		alEqual(op, "l.popcnt") ||
		alEqual(op, "l.bswap") ||
		alEqual(op, "l.fsqrt") ||
		alEqual(op, "l.cvt.i64.f64") ||
		alEqual(op, "l.cvt.f64.i64") ||
		alEqual(op, "l.cvt.f32.f64") ||
		alEqual(op, "l.cvt.f64.f32")) {
		return xaBeWasmEmitUnary(ins, op, fx_2, mc, acc)
	} else if alEqual(op, "l.rotr32") {
		return xaBeWasmEmitRotr32(ins, fx_2, mc, acc)
	} else if alEqual(op, "l.cycles") {
		return xaBeWasmEmitNullaryCall(ins, "rt_wasm_clock_ns", xaObjWasmI64Const(1, nil), fx_2, mc, acc)
	} else if alEqual(op, "l.cpu.has") {
		return alCons(xaBeWasmSet(d0, 126, fx_2, xaObjWasmI64Const(0, acc)), mc)
	} else if (alEqual(op, "l.fence") ||
		alEqual(op, "l.spin-hint") ||
		alEqual(op, "l.icache.flush") ||
		alEqual(op, "v.zeroupper")) {
		return alCons(acc, mc)
	} else if alEqual(op, "l.sys") {
		return xaBeWasmEmitSys(ins, bi, ii, fx_2, mc, acc)
	} else if (alEqual(op, "call") || alEqual(op, "call.u") || alEqual(op, "call.rt")) {
		return xaBeWasmEmitCall(ins, bi, ii, fx_2, mc, acc)
	} else if (alEqual(op, "call.clo") || alEqual(op, "h.mv.call")) {
		return xaBeWasmEmitCallClo(ins, bi, ii, fx_2, mc, acc)
	} else if (alEqual(op, "call.ext") || alEqual(op, "call.ext.raw")) {
		return xaBeWasmEmitCallExt(ins, bi, ii, fx_2, mc, acc)
	} else if alEqual(op, "h.clo.new") {
		return xaBeWasmEmitCloNew(ins, bi, ii, fx_2, mc, acc)
	} else if alEqual(op, "h.arena.enter") {
		xs := xaBeWasmAcross(bi, ii, fx_2)
		return alCons(func() any {
			__th_1 := acc
			__th_2 := xaBeWasmSpill(xs, fx_2, __th_1)
			__th_3 := xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_arena_enter", mc)), __th_2)
			return xaBeWasmReload(xs, fx_2, __th_3)
		}(), mc)
	} else if alEqual(op, "h.arena.exit") {
		return xaBeWasmEmitArenaExit(ins, bi, ii, fx_2, mc, acc)
	} else if alEqual(op, "v.load") {
		r := xaBeWasmAddr(nth(1, args), nth(2, args), 16, fx_2, mc, acc)
		return alCons(xaBeWasmSet(d0, 123, fx_2, xaBeWasmLoadTy("vec", alHead(r))), alTail(r))
	} else if alEqual(op, "v.store") {
		r0 := xaBeWasmAddr(nth(1, args), nth(2, args), 16, fx_2, mc, acc)
		r1 := xaBeWasmOp(nth(3, args), 123, nil, fx_2, alTail(r0), alHead(r0))
		return alCons(xaBeWasmStoreTy("vec", alHead(r1)), alTail(r1))
	} else {
		panic(alCat("unsupported on wasm32: AIR-L op ", op))
	}
}

// Wasm valtype of an FFI scalar type at the host boundary (i64/u64/int -> i64, f64, f32, else i32).
func xaBeWasmFfiVt(ty any) any {
	s := alStr(ty)
	if (alEqual(s, "i64") || alEqual(s, "u64") || alEqual(s, "int")) {
		return 126
	} else if alEqual(s, "f64") {
		return 124
	} else if alEqual(s, "f32") {
		return 125
	} else {
		return 127
	}
}

// Lower call.ext / call.ext.raw to a declared extern-c host import (fail closed for any other symbol). The import runs
// inside a host import record, so an export the host re-enters can roll back to this call site and the caller resumes
// on its own shadow frame and arena state even if the host caught a trap of a nested export.
func xaBeWasmEmitCallExt(ins any, bi any, ii any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	sym := alStr(xaAirVOpArg1(alHead(args)))
	imp := alGet(alGet(mc, "imports"), sym)
	if (imp == nil) {
		panic(alCat("unsupported on wasm32: call.ext ", sym, " (only declared extern-c host imports are callable)"))
	} else {
		cargs := alTail(alTail(args))
		pvts := nth(1, imp)
		xs := xaBeWasmAcross(bi, ii, fx_2)
		a0 := xaBeWasmSpill(xs, fx_2, acc)
		r := xaBeWasmExtArgs(cargs, pvts, fx_2, mc, a0)
		a1 := func() any {
			__th_1 := alHead(r)
			__th_2 := xaBeWasmHostEnter(fx_2, mc, __th_1)
			__th_3 := xaObjWasmCall(nth(0, imp), __th_2)
			return xaObjWasmCall(xaBeWasmFidx("rt_wasm_host_return", mc), __th_3)
		}()
		rvt := nth(2, imp)
		dsts := xaAirInstDsts(ins)
		a2 := func() any {
			if (dsts == nil) {
				if (rvt == nil) {
					return a1
				} else {
					return xaObjWasmDrop(a1)
				}
			} else if (rvt == nil) {
				return xaBeWasmSet(xaAirVDstName(alHead(dsts)), 126, fx_2, xaObjWasmI64Const(0, a1))
			} else if (rvt == 127) {
				return xaBeWasmSet(
					xaAirVDstName(alHead(dsts)),
					126,
					fx_2,
					alCons(func() any { if alTruthy(nth(3, imp)) { return 172 }; return 173 }(), a1),
				)
			} else {
				return xaBeWasmSet(xaAirVDstName(alHead(dsts)), rvt, fx_2, a1)
			}
		}()
		return alCons(xaBeWasmReload(xs, fx_2, a2), alTail(r))
	}
}

// Push extern-call arguments converted to their host valtypes (i64 raw words wrap to i32 where needed).
func xaBeWasmExtArgs(ops any, vts any, fx_2 any, mc any, acc any) any {
	if ((ops == nil) || (vts == nil)) {
		return alCons(acc, mc)
	} else {
		r := xaBeWasmOp(
			alHead(ops),
			func() any { if (alHead(vts) == 127) { return 126 }; return alHead(vts) }(),
			nil,
			fx_2,
			mc,
			acc,
		)
		return xaBeWasmExtArgs(
			alTail(ops),
			alTail(vts),
			fx_2,
			alTail(r),
			func() any { if (alHead(vts) == 127) { return alCons(167, alHead(r)) }; return alHead(r) }(),
		)
	}
}

// Push a host import record ({previous record, $fp, arena depth, FFI cleanup head, c-str scratch top, $act}) below
// $ssp, publish it as $imp_rec and clear the in-wasm flag for the host call; the call arguments stay on the operand
// stack. A record that would reach the 64 KiB red zone raises the recoverable Stack overflow error instead.
// rt_wasm_host_return pops the record once the import returns.
func xaBeWasmHostEnter(fx_2 any, mc any, acc any) any {
	ta := alGet(fx_2, "ta")
	__th_1 := acc
	__th_2 := xaObjWasmGlobalGet(xaBeWasmGSsp(), __th_1)
	__th_3 := xaObjWasmI64Const(xaBeWasmHostRecSize(), __th_2)
	__th_4 := xaObjWasmOp(125, __th_3)
	__th_5 := xaObjWasmLocalTee(ta, __th_4)
	__th_6 := xaObjWasmI64Const(xaBeWasmShadowSoft(), __th_5)
	__th_7 := xaObjWasmOp(83, __th_6)
	__th_8 := xaObjWasmIf(64, __th_7)
	__th_9 := xaObjWasmCall(xaBeWasmFidx("rt_sb_stack_err", mc), __th_8)
	__th_10 := xaObjWasmUnreachable(__th_9)
	__th_11 := xaObjWasmEnd(__th_10)
	__th_12 := xaObjWasmLocalGet(ta, __th_11)
	__th_13 := xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_12)
	__th_14 := xaObjWasmLocalGet(ta, __th_13)
	__th_15 := xaObjWasmOp(167, __th_14)
	__th_16 := xaObjWasmGlobalGet(xaBeWasmGImpRec(), __th_15)
	__th_17 := xaObjWasmMem(55, 3, 0, __th_16)
	__th_18 := xaObjWasmLocalGet(ta, __th_17)
	__th_19 := xaObjWasmOp(167, __th_18)
	__th_20 := xaObjWasmGlobalGet(xaBeWasmGFp(), __th_19)
	__th_21 := xaObjWasmMem(55, 3, 8, __th_20)
	__th_22 := xaObjWasmLocalGet(ta, __th_21)
	__th_23 := xaObjWasmOp(167, __th_22)
	__th_24 := xaObjWasmI32Const(xaBeWasmTcArenaDepth(), __th_23)
	__th_25 := xaObjWasmMem(41, 3, 0, __th_24)
	__th_26 := xaObjWasmMem(55, 3, 16, __th_25)
	__th_27 := xaObjWasmLocalGet(ta, __th_26)
	__th_28 := xaObjWasmOp(167, __th_27)
	__th_29 := xaObjWasmI32Const(xaBeWasmTcFfiTop(), __th_28)
	__th_30 := xaObjWasmMem(41, 3, 0, __th_29)
	__th_31 := xaObjWasmMem(55, 3, 24, __th_30)
	__th_32 := xaObjWasmLocalGet(ta, __th_31)
	__th_33 := xaObjWasmOp(167, __th_32)
	__th_34 := xaObjWasmI32Const(xaBeWasmTcCstrTop(), __th_33)
	__th_35 := xaObjWasmMem(41, 3, 0, __th_34)
	__th_36 := xaObjWasmMem(55, 3, 32, __th_35)
	__th_37 := xaObjWasmLocalGet(ta, __th_36)
	__th_38 := xaObjWasmOp(167, __th_37)
	__th_39 := xaObjWasmGlobalGet(xaBeWasmGAct(), __th_38)
	__th_40 := xaObjWasmOp(173, __th_39)
	__th_41 := xaObjWasmMem(55, 3, 40, __th_40)
	__th_42 := xaObjWasmLocalGet(ta, __th_41)
	__th_43 := xaObjWasmGlobalSet(xaBeWasmGImpRec(), __th_42)
	__th_44 := xaObjWasmI32Const(0, __th_43)
	return xaObjWasmGlobalSet(xaBeWasmGAct(), __th_44)
}

// Emit the frame epilogue (restore $fp and $ssp) when the function owns a shadow frame.
func xaBeWasmEpi(fx_2 any, acc any) any {
	if (!(alTruthy(alGet(fx_2, "framed")))) {
		return acc
	} else {
		__th_1 := acc
		__th_2 := xaObjWasmLocalGet(alGet(fx_2, "tprev"), __th_1)
		__th_3 := xaObjWasmGlobalSet(xaBeWasmGFp(), __th_2)
		__th_4 := xaObjWasmLocalGet(alGet(fx_2, "tsb"), __th_3)
		__th_5 := xaObjWasmOp(173, __th_4)
		__th_6 := xaObjWasmI64Const(alWrap((8 * alWrap((alGet(fx_2, "N") + 2)))), __th_5)
		__th_7 := xaObjWasmOp(124, __th_6)
		return xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_7)
	}
}

// Emit the frame prologue: check the shadow stack, allocate [raw area | N GC slots | N | prev-fp], zero slots, link
// $fp. Ordinary functions must stay above the 64 KiB red zone (rt_sb_stack_err raises the recoverable Stack overflow
// error); noguard runtime routines, the whole fatal-error path among them, may use the red zone down to the shadow
// floor, where rt_wasm_stack_trap reports the overflow without a frame, so reporting it never recurses. The signed
// compare keeps a frame larger than $ssp from wrapping past the check.
func xaBeWasmPro(fx_2 any, mc any, acc any) any {
	if (!(alTruthy(alGet(fx_2, "framed")))) {
		return acc
	} else {
		n := alGet(fx_2, "N")
		rb := alGet(fx_2, "R")
		ta := alGet(fx_2, "ta")
		tot := alWrap((alWrap((8 * alWrap((n + 2)))) + rb))
		ng := alGet(fx_2, "noguard")
		lim := func() any { if alTruthy(ng) { return xaBeWasmShadowLo() }; return xaBeWasmShadowSoft() }()
		err := xaBeWasmFidx(
			func() any { if alTruthy(ng) { return "rt_wasm_stack_trap" }; return "rt_sb_stack_err" }(),
			mc,
		)
		a0 := func() any {
			__th_1 := acc
			__th_2 := xaObjWasmGlobalGet(xaBeWasmGSsp(), __th_1)
			__th_3 := xaObjWasmI64Const(tot, __th_2)
			__th_4 := xaObjWasmOp(125, __th_3)
			__th_5 := xaObjWasmLocalTee(ta, __th_4)
			__th_6 := xaObjWasmI64Const(lim, __th_5)
			__th_7 := xaObjWasmOp(83, __th_6)
			__th_8 := xaObjWasmIf(64, __th_7)
			__th_9 := xaObjWasmCall(err, __th_8)
			__th_10 := xaObjWasmUnreachable(__th_9)
			__th_11 := xaObjWasmEnd(__th_10)
			__th_12 := xaObjWasmLocalGet(ta, __th_11)
			__th_13 := xaObjWasmOp(167, __th_12)
			__th_14 := xaObjWasmLocalSet(alGet(fx_2, "tlow"), __th_13)
			__th_15 := xaObjWasmLocalGet(ta, __th_14)
			__th_16 := xaObjWasmI64Const(rb, __th_15)
			__th_17 := xaObjWasmOp(124, __th_16)
			__th_18 := xaObjWasmOp(167, __th_17)
			__th_19 := xaObjWasmLocalSet(alGet(fx_2, "tsb"), __th_18)
			__th_20 := xaObjWasmGlobalGet(xaBeWasmGFp(), __th_19)
			__th_21 := xaObjWasmLocalSet(alGet(fx_2, "tprev"), __th_20)
			__th_22 := xaObjWasmLocalGet(alGet(fx_2, "tsb"), __th_21)
			__th_23 := xaObjWasmLocalGet(alGet(fx_2, "tprev"), __th_22)
			__th_24 := xaObjWasmMem(55, 3, alWrap((8 * alWrap((n + 1)))), __th_23)
			__th_25 := xaObjWasmLocalGet(alGet(fx_2, "tsb"), __th_24)
			__th_26 := xaObjWasmI64Const(n, __th_25)
			return xaObjWasmMem(55, 3, alWrap((8 * n)), __th_26)
		}()
		a1 := func() any {
			if (n > 0) {
				__th_1 := a0
				__th_2 := xaObjWasmLocalGet(alGet(fx_2, "tsb"), __th_1)
				__th_3 := xaObjWasmI32Const(0, __th_2)
				__th_4 := xaObjWasmI32Const(alWrap((8 * n)), __th_3)
				return xaObjWasmMemoryFill(__th_4)
			} else {
				return a0
			}
		}()
		__th_1 := a1
		__th_2 := xaObjWasmLocalGet(alGet(fx_2, "tsb"), __th_1)
		__th_3 := xaObjWasmOp(173, __th_2)
		__th_4 := xaObjWasmI64Const(alWrap((8 * alWrap((n + 1)))), __th_3)
		__th_5 := xaObjWasmOp(124, __th_4)
		__th_6 := xaObjWasmGlobalSet(xaBeWasmGFp(), __th_5)
		__th_7 := xaObjWasmLocalGet(ta, __th_6)
		return xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_7)
	}
}

// Assign block-parameter locals from jump arguments (stack-based parallel copy) and branch to the target.
func xaBeWasmEdge(bref any, bi any, d any, fx_2 any, mc any, acc any) any {
	name := xaAirVOpArg1(bref)
	eargs := xaAirVOpArg2(bref)
	j := alGet(alGet(fx_2, "bidx"), name)
	params := alGet(alGet(fx_2, "bparams"), j)
	r := xaBeWasmEdgePush(eargs, params, fx_2, mc, acc)
	a1 := xaBeWasmEdgePop(reverse(params), fx_2, alHead(r))
	nb := alGet(fx_2, "nb")
	return alCons(func() any {
		if ((j == alWrap((bi + 1))) && (d == 0)) {
			return a1
		} else if (j > bi) {
			return xaObjWasmBr(alWrap((alWrap((alWrap((j - bi)) - 1)) + d)), a1)
		} else {
			__th_1 := a1
			__th_2 := xaObjWasmI32Const(j, __th_1)
			__th_3 := xaObjWasmLocalSet(alGet(fx_2, "tpc"), __th_2)
			return xaObjWasmBr(alWrap((alWrap((alWrap((nb - 1)) - bi)) + d)), __th_3)
		}
	}(), alTail(r))
}

// Push edge arguments converted to the target parameters' valtypes.
func xaBeWasmEdgePush(eargs any, params any, fx_2 any, mc any, acc any) any {
	if ((eargs == nil) && (params == nil)) {
		return alCons(acc, mc)
	} else if ((eargs == nil) || (params == nil)) {
		panic(alCat("xa-be-wasm: block argument count mismatch in ", alStr(alGet(fx_2, "name"))))
	} else {
		r := xaBeWasmOp(alHead(eargs), xaBeWasmLvt(alHead(params), fx_2), nil, fx_2, mc, acc)
		return xaBeWasmEdgePush(alTail(eargs), alTail(params), fx_2, alTail(r), alHead(r))
	}
}

// Pop edge values into the target parameter locals (reverse order).
func xaBeWasmEdgePop(rparams any, fx_2 any, acc any) any {
	if (rparams == nil) {
		return acc
	} else {
		return xaBeWasmEdgePop(
			alTail(rparams),
			fx_2,
			xaObjWasmLocalSet(xaBeWasmLoc(alHead(rparams), fx_2), acc),
		)
	}
}

// Is a block ref a no-argument fallthrough to the next block?
func xaBeWasmFallP(bref any, bi any, fx_2 any) any {
	return ((xaAirVOpArg2(bref) == nil) &&
		alEqual(alGet(alGet(fx_2, "bidx"), xaAirVOpArg1(bref)), alWrap((bi + 1))))
}

// Lower `ret vals`: primary result, extra results into $mv globals, $mvn, frame pop, return.
func xaBeWasmEmitRet(vals any, fx_2 any, mc any, acc any) any {
	res := alGet(fx_2, "res")
	r0 := func() any {
		if (res == nil) {
			return alCons(acc, mc)
		} else if (vals == nil) {
			return alCons(xaBeWasmConv(126, alHead(res), xaObjWasmI64Const(7, acc)), mc)
		} else {
			return xaBeWasmOp(alHead(vals), alHead(res), nil, fx_2, mc, acc)
		}
	}()
	r1 := xaBeWasmRetExtra(
		func() any { if (vals == nil) { return nil }; return alTail(vals) }(),
		1,
		fx_2,
		alTail(r0),
		alHead(r0),
	)
	cnt := func() any { if (vals == nil) { return 1 }; return xaListLen(vals) }()
	return alCons(func() any {
		__th_1 := alHead(r1)
		__th_2 := xaObjWasmI32Const(cnt, __th_1)
		__th_3 := xaObjWasmGlobalSet(xaBeWasmGMvn(), __th_2)
		__th_4 := xaBeWasmEpi(fx_2, __th_3)
		return xaObjWasmReturn(__th_4)
	}(), alTail(r1))
}

// Store extra results into $mv_k (as raw 64-bit words).
func xaBeWasmRetExtra(vals any, k any, fx_2 any, mc any, acc any) any {
	if ((vals == nil) || (k > 7)) {
		return alCons(acc, mc)
	} else {
		vt := xaBeWasmVt(xaBeWasmOpty(alHead(vals), fx_2))
		r := xaBeWasmOp(
			alHead(vals),
			func() any { if (vt == 124) { return 124 }; return 126 }(),
			nil,
			fx_2,
			mc,
			acc,
		)
		a1 := xaObjWasmGlobalSet(
			xaBeWasmGMv(k),
			func() any { if (vt == 124) { return alCons(189, alHead(r)) }; return alHead(r) }(),
		)
		return xaBeWasmRetExtra(alTail(vals), alWrap((k + 1)), fx_2, alTail(r), a1)
	}
}

// After a non-tail call left a primary result of valtype pvt, convert it to this function's result and return.
func xaBeWasmRetAfterCall(pvt any, fx_2 any, acc any) any {
	res := alGet(fx_2, "res")
	a1 := func() any {
		if (res == nil) {
			if (pvt == nil) {
				return acc
			} else {
				return xaObjWasmDrop(acc)
			}
		} else if (pvt == nil) {
			return xaBeWasmConv(126, alHead(res), xaObjWasmI64Const(7, acc))
		} else {
			return xaBeWasmConv(pvt, alHead(res), acc)
		}
	}()
	__th_1 := a1
	__th_2 := xaBeWasmEpi(fx_2, __th_1)
	return xaObjWasmReturn(__th_2)
}

// Retguard code for a tailcall attribute list (0 = MV truncation only, nil = none).
func xaBeWasmRetguard(attrs any) any {
	return xaBeA64RetguardCode(attrs)
}

// Lower tailcall / tailcall.u: wasm `return_call` when result types match, else call + return.
func xaBeWasmEmitTailcall(tm any, fx_2 any, mc any, acc any) any {
	args := xaAirTermArgs(tm)
	nm := xaAirVCalleeName(args)
	info := xaBeWasmFnInfo(nm, mc)
	_ = func() any { if (info == nil) { return func() any { panic(alCat("unsupported on wasm32: tail call to unknown function ", alStr(nm))) }() }; return true }()
	rvt := xaBeWasmInfoRvt(info)
	res := alGet(fx_2, "res")
	same := (((res == nil) && (rvt == nil)) || (pairp(res) && (!(rvt == nil)) && (alHead(res) == rvt)))
	tg := xaBeWasmRetguard(xaAirTermAttrs(tm))
	if (alTruthy(same) && (tg == nil) && (!(alTruthy(xaBeWasmVariadicP(nm, mc))))) {
		r := xaBeWasmOps(alTail(args), xaBeWasmInfoPvts(info), fx_2, mc, acc)
		return alCons(xaObjWasmReturnCall(nth(0, info), xaBeWasmEpi(fx_2, alHead(r))), alTail(r))
	} else {
		cr := xaBeWasmEmitCallCore(nm, alTail(args), fx_2, mc, acc)
		return alCons(xaBeWasmGuardRet(tg, nth(2, cr), fx_2, nth(1, cr), nth(0, cr)), nth(1, cr))
	}
}

// Apply an optional return guard to the call result on the stack, then return it.
func xaBeWasmGuardRet(tg any, pvt any, fx_2 any, mc any, acc any) any {
	if ((tg == nil) || (pvt == nil)) {
		return xaBeWasmRetAfterCall(pvt, fx_2, acc)
	} else {
		a1 := func() any {
			if (tg == 0) {
				return acc
			} else {
				__th_1 := acc
				__th_2 := xaBeWasmConv(pvt, 126, __th_1)
				__th_3 := xaObjWasmI64Const(tg, __th_2)
				return xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_wasm_retguard", mc)), __th_3)
			}
		}()
		__th_1 := a1
		__th_2 := xaObjWasmI32Const(1, __th_1)
		__th_3 := xaObjWasmGlobalSet(xaBeWasmGMvn(), __th_2)
		return xaBeWasmRetAfterCall(func() any { if (tg == 0) { return pvt }; return 126 }(), fx_2, __th_3)
	}
}

// Stage a tail-call handoff. The thunk consumes this buffer before the next safepoint.
func xaBeWasmStageTail(args any, j any, fx_2 any, mc any, acc any) any {
	if (args == nil) {
		return alCons(acc, mc)
	} else {
		a0 := xaBeWasmAddr32("rt_wasm_tail_argv", (8 * j), acc)
		r := xaBeWasmOp(alHead(args), 126, nil, fx_2, mc, a0)
		return xaBeWasmStageTail(
			alTail(args),
			alWrap((j + 1)),
			fx_2,
			alTail(r),
			xaObjWasmMem(55, 3, 0, alHead(r)),
		)
	}
}

// Lower tailcall.clo: true `return_call_indirect` through the uniform closure ABI, or guarded call + return.
func xaBeWasmEmitTailcallClo(tm any, fx_2 any, mc any, acc any) any {
	args := xaAirTermArgs(tm)
	cargs := alTail(args)
	tg := xaBeWasmRetguard(xaAirTermAttrs(tm))
	argc := xaListLen(cargs)
	tailP := ((tg == nil) && (argc <= 1024) && alEqual(alGet(fx_2, "res"), []any{126}))
	r1 := func() any { if alTruthy(tailP) { return xaBeWasmStageTail(cargs, 0, fx_2, mc, acc) }; return xaBeWasmStage(cargs, 0, fx_2, mc, acc) }()
	r2 := xaBeWasmCloCallee(alHead(args), argc, tailP, fx_2, alTail(r1), alHead(r1))
	if alTruthy(tailP) {
		return alCons(xaObjWasmReturnCallIndirect(xaBeWasmCloType(), xaBeWasmEpi(fx_2, alHead(r2))), alTail(r2))
	} else {
		return alCons(xaBeWasmGuardRet(
			tg,
			126,
			fx_2,
			alTail(r2),
			xaObjWasmCallIndirect(xaBeWasmCloType(), alHead(r2)),
		), alTail(r2))
	}
}

// Map a trap kind to its runtime error routine.
func xaBeWasmTrapFn(kind any) any {
	return xaBeA64TrapLabel(kind)
}

// Lower a block terminator at extra structured-nesting depth d.
func xaBeWasmLowerTerm(tm any, bi any, d any, fx_2 any, mc any, acc any) any {
	op := alStr(xaAirTermOp(tm))
	args := xaAirTermArgs(tm)
	if alEqual(op, "jump") {
		return xaBeWasmEdge(alHead(args), bi, d, fx_2, mc, acc)
	} else if alEqual(op, "br") {
		r0 := xaBeWasmOp(nth(0, args), 127, nil, fx_2, mc, acc)
		bt := nth(1, args)
		bf := nth(2, args)
		if ((d == 0) && alTruthy(xaBeWasmFallP(bf, bi, fx_2))) {
			r1 := xaBeWasmEdge(bt, bi, 1, fx_2, alTail(r0), xaObjWasmIf(64, alHead(r0)))
			return alCons(xaObjWasmEnd(alHead(r1)), alTail(r1))
		} else if ((d == 0) && alTruthy(xaBeWasmFallP(bt, bi, fx_2))) {
			r1 := xaBeWasmEdge(bf, bi, 1, fx_2, alTail(r0), xaObjWasmIf(64, alCons(69, alHead(r0))))
			return alCons(xaObjWasmEnd(alHead(r1)), alTail(r1))
		} else {
			r1 := xaBeWasmEdge(bt, bi, alWrap((d + 1)), fx_2, alTail(r0), xaObjWasmIf(64, alHead(r0)))
			r2 := xaBeWasmEdge(bf, bi, alWrap((d + 1)), fx_2, alTail(r1), xaObjWasmElse(alHead(r1)))
			return alCons(xaObjWasmUnreachable(xaObjWasmEnd(alHead(r2))), alTail(r2))
		}
	} else if alEqual(op, "switch") {
		return xaBeWasmEmitSwitch(args, bi, d, fx_2, mc, acc)
	} else if alEqual(op, "ret") {
		return xaBeWasmEmitRet(args, fx_2, mc, acc)
	} else if (alEqual(op, "tailcall") || alEqual(op, "tailcall.u")) {
		return xaBeWasmEmitTailcall(tm, fx_2, mc, acc)
	} else if alEqual(op, "tailcall.rt") {
		return xaBeWasmEmitTailcall(tm, fx_2, mc, acc)
	} else if alEqual(op, "tailcall.clo") {
		return xaBeWasmEmitTailcallClo(tm, fx_2, mc, acc)
	} else if alEqual(op, "trap") {
		kind := alStr(xaAirVOpArg1(alHead(args)))
		if alEqual(kind, "user") {
			targs := alTail(args)
			r := xaBeWasmStage(targs, 0, fx_2, mc, acc)
			return alCons(func() any {
				__th_1 := alHead(r)
				__th_2 := xaObjWasmI64Const(xaListLen(targs), __th_1)
				__th_3 := xaBeWasmArgv32(fx_2, __th_2)
				__th_4 := xaObjWasmOp(173, __th_3)
				__th_5 := xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_b_error", alTail(r))), __th_4)
				return xaObjWasmUnreachable(__th_5)
			}(), alTail(r))
		} else {
			fnm := xaBeWasmTrapFn(kind)
			info := xaBeWasmFnInfo(fnm, mc)
			_ = func() any { if (info == nil) { return func() any { panic(alCat("unsupported on wasm32: trap stub ", fnm)) }() }; return true }()
			np := xaListLen(nth(1, info))
			r := xaBeWasmOps(xaBeWasmTakePad(alTail(args), np, nil), xaBeWasmInfoPvts(info), fx_2, mc, acc)
			a1 := xaObjWasmCall(nth(0, info), alHead(r))
			a2 := func() any { if (xaBeWasmInfoRvt(info) == nil) { return a1 }; return xaObjWasmDrop(a1) }()
			return alCons(xaObjWasmUnreachable(a2), alTail(r))
		}
	} else if alEqual(op, "unreachable") {
		return alCons(xaObjWasmUnreachable(xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_err_type", mc)), acc)), mc)
	} else {
		panic(alCat("unsupported on wasm32: AIR terminator ", op))
	}
}

// Lower `switch scrut arm... default` as a compare chain (fixnum keys boxed for val scrutinees).
func xaBeWasmEmitSwitch(args any, bi any, d any, fx_2 any, mc any, acc any) any {
	scrut := alHead(args)
	revRest := reverse(alTail(args))
	dflt := alHead(revRest)
	arms := reverse(alTail(revRest))
	valp := alEqual(xaBeWasmOpty(scrut, fx_2), "val")
	return xaBeWasmSwitchArms(scrut, valp, arms, dflt, bi, d, fx_2, mc, acc)
}

// Emit each switch arm test, then the default edge.
func xaBeWasmSwitchArms(scrut any, valp any, arms any, dflt any, bi any, d any, fx_2 any, mc any, acc any) any {
	if (arms == nil) {
		return xaBeWasmEdge(dflt, bi, d, fx_2, mc, acc)
	} else {
		arm := alHead(arms)
		key := xaAirVOpArg1(arm)
		bref := xaAirVOpArg2(arm)
		r0 := xaBeWasmOp(scrut, 126, nil, fx_2, mc, acc)
		r1 := func() any {
			if stringp(key) {
				return xaBeWasmSymConst(key, alTail(r0), alHead(r0))
			} else if alTruthy(valp) {
				return xaBeWasmIntVal(key, alTail(r0), alHead(r0))
			} else {
				return alCons(xaObjWasmI64Const(key, alHead(r0)), alTail(r0))
			}
		}()
		r2 := xaBeWasmEdge(
			bref,
			bi,
			alWrap((d + 1)),
			fx_2,
			alTail(r1),
			xaObjWasmIf(64, alCons(81, alHead(r1))),
		)
		return xaBeWasmSwitchArms(
			scrut,
			valp,
			alTail(arms),
			dflt,
			bi,
			d,
			fx_2,
			alTail(r2),
			xaObjWasmEnd(alHead(r2)),
		)
	}
}

// Ops the lowering dispatcher implements (used by the fail-closed pre-scan).
func xaBeWasmOpSupportedP(op any) any {
	return (alEqual(op, "h.const") ||
		alEqual(op, "h.refine") ||
		alEqual(op, "h.clo.new") ||
		alEqual(op, "h.arena.enter") ||
		alEqual(op, "h.arena.exit") ||
		alEqual(op, "h.mv.call") ||
		alEqual(op, "call") ||
		alEqual(op, "call.u") ||
		alEqual(op, "call.rt") ||
		alEqual(op, "call.clo") ||
		alEqual(op, "call.ext") ||
		alEqual(op, "call.ext.raw") ||
		alEqual(op, "v.load") ||
		alEqual(op, "v.store") ||
		alEqual(op, "v.zeroupper") ||
		((alLen(op) >= 2) &&
			alEqual(alSub(op, 0, 2), "l.") &&
			(!(xaAirOpInfo(op) == nil)) &&
			(!(alEqual(op, "l.alloca.dyn")))))
}

// Return an "unsupported on wasm32" message for the first unsupported construct of a function, or nil.
func xaBeWasmFnUnsup(fn any, mc any) any {
	blks := xaAirFnBlocks(fn)
	return xaBeWasmUnsupBlks(blks, 0, xaAirVNblks(blks), mc)
}

// Scan blocks for unsupported constructs.
func xaBeWasmUnsupBlks(blks any, i any, n any, mc any) any {
	if (i >= n) {
		return nil
	} else {
		b := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(b)
		m1 := xaBeWasmUnsupInsts(insts, 0, xaAirVNinsts(insts), mc)
		if (!(m1 == nil)) {
			return m1
		} else {
			m2 := xaBeWasmUnsupTerm(xaAirBlkTerm(b), mc)
			if (!(m2 == nil)) {
				return m2
			} else {
				return xaBeWasmUnsupBlks(blks, alWrap((i + 1)), n, mc)
			}
		}
	}
}

// Format a user-facing reason for calling a native-only runtime routine on wasm32.
func xaBeWasmUnsupRtMsg(nm any, kind any) any {
	if alEqual(nm, "rt_b_xa_try") {
		return "xa-try"
	} else {
		return alCat(kind, " to native-only routine ", alStr(nm))
	}
}

// Scan instructions for unsupported constructs.
func xaBeWasmUnsupInsts(insts any, i any, n any, mc any) any {
	if (i >= n) {
		return nil
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		m := func() any {
			if (!alTruthy(xaBeWasmOpSupportedP(op))) {
				return alCat("AIR-L op ", op)
			} else if alEqual(op, "call.ext.raw") {
				return alCat("native-only call.ext.raw ", alStr(xaAirVOpArg1(alHead(args))))
			} else if alEqual(op, "call.ext") {
				s := alStr(xaAirVOpArg1(alHead(args)))
				imp := alGet(alGet(mc, "imports"), s)
				if ((imp == nil) ||
					(!(xaAirVOpArg1(nth(1, args)) == 0)) ||
					(!(xaListLen(alTail(alTail(args))) == xaListLen(nth(1, imp))))) {
					return alCat("undeclared or mismatched host import ", s)
				} else {
					return nil
				}
			} else if (alEqual(op, "call") || alEqual(op, "call.u") || alEqual(op, "call.rt")) {
				nm := xaAirVCalleeName(args)
				if (xaBeWasmFnInfo(nm, mc) == nil) {
					return xaBeWasmUnsupRtMsg(nm, "call")
				} else {
					return nil
				}
			} else if alEqual(op, "l.sym.addr") {
				s := alStr(xaAirVOpArg1(alHead(args)))
				if ((xaBeWasmCodeLblName(s, mc) == nil) && (!(alTruthy(xaBeWasmDataLblKnownP(s, mc))))) {
					return alCat("address of native-only symbol ", s)
				} else {
					return nil
				}
			} else if (alEqual(op, "h.clo.new") && (alTail(args) == nil)) {
				if (xaBeA64CloLbl(xaAirVCalleeName(args), alGet(mc, "flm-any")) == nil) {
					return alCat("closure of ", xaAirVCalleeName(args))
				} else {
					return nil
				}
			} else {
				return nil
			}
		}()
		if (!(m == nil)) {
			return m
		} else {
			return xaBeWasmUnsupInsts(insts, alWrap((i + 1)), n, mc)
		}
	}
}

// Scan a terminator for unsupported constructs.
func xaBeWasmUnsupTerm(tm any, mc any) any {
	if (tm == nil) {
		return nil
	} else {
		op := alStr(xaAirTermOp(tm))
		args := xaAirTermArgs(tm)
		if (alEqual(op, "jump") ||
			alEqual(op, "br") ||
			alEqual(op, "switch") ||
			alEqual(op, "ret") ||
			alEqual(op, "unreachable") ||
			alEqual(op, "tailcall.clo")) {
			return nil
		} else if (alEqual(op, "tailcall") || alEqual(op, "tailcall.u") || alEqual(op, "tailcall.rt")) {
			nm := xaAirVCalleeName(args)
			if (xaBeWasmFnInfo(nm, mc) == nil) {
				return xaBeWasmUnsupRtMsg(nm, "tail call")
			} else {
				return nil
			}
		} else if alEqual(op, "trap") {
			kind := alStr(xaAirVOpArg1(alHead(args)))
			if (alEqual(kind, "user") || (!(xaBeWasmFnInfo(xaBeWasmTrapFn(kind), mc) == nil))) {
				return nil
			} else {
				return alCat("trap stub ", xaBeWasmTrapFn(kind))
			}
		} else {
			return alCat("AIR terminator ", op)
		}
	}
}

// Is `s` a data label the image will define (runtime/user data, cmod-interned labels, or wasm pseudo labels)?
func xaBeWasmDataLblKnownP(s any, mc any) any {
	return (!(alGet(alGet(mc, "data-lbls"), s) == nil))
}

// Assign wasm locals: params first, then block params and instruction destinations, returning (loc lvt next ltypes-rev).
func xaBeWasmAssignLocals(blks any, i any, n any, loc any, lvt any, next any, lts any) any {
	if (i >= n) {
		return []any{loc, lvt, next, lts}
	} else {
		b := xaAirVBlkAt(blks, i)
		r1 := func() any { if (i == 0) { return []any{loc, lvt, next, lts} }; return xaBeWasmAssignParams(xaAirBlkParams(b), loc, lvt, next, lts) }()
		insts := xaAirBlkInsts(b)
		r2 := xaBeWasmAssignDsts(
			insts,
			0,
			xaAirVNinsts(insts),
			nth(0, r1),
			nth(1, r1),
			nth(2, r1),
			nth(3, r1),
		)
		return xaBeWasmAssignLocals(blks, alWrap((i + 1)), n, nth(0, r2), nth(1, r2), nth(2, r2), nth(3, r2))
	}
}

// Assign locals to block parameters.
func xaBeWasmAssignParams(ps any, loc any, lvt any, next any, lts any) any {
	if (ps == nil) {
		return []any{loc, lvt, next, lts}
	} else {
		nm := xaAirVParamName(alHead(ps))
		vt := xaBeWasmVt(xaAirVParamType(alHead(ps)))
		if (!(alGet(loc, nm) == nil)) {
			return xaBeWasmAssignParams(alTail(ps), loc, lvt, next, lts)
		} else {
			return xaBeWasmAssignParams(
				alTail(ps),
				alPut(loc, nm, next),
				alPut(lvt, nm, vt),
				alWrap((next + 1)),
				alCons(vt, lts),
			)
		}
	}
}

// Assign locals to instruction destinations of a block.
func xaBeWasmAssignDsts(insts any, i any, n any, loc any, lvt any, next any, lts any) any {
	if (i >= n) {
		return []any{loc, lvt, next, lts}
	} else {
		r := xaBeWasmAssignDlist(xaAirInstDsts(xaAirVInstAt(insts, i)), loc, lvt, next, lts)
		return xaBeWasmAssignDsts(insts, alWrap((i + 1)), n, nth(0, r), nth(1, r), nth(2, r), nth(3, r))
	}
}

// Assign locals to one destination list.
func xaBeWasmAssignDlist(ds any, loc any, lvt any, next any, lts any) any {
	if (ds == nil) {
		return []any{loc, lvt, next, lts}
	} else {
		nm := xaAirVDstName(alHead(ds))
		vt := xaBeWasmVt(xaAirVDstType(alHead(ds)))
		if (!(alGet(loc, nm) == nil)) {
			return xaBeWasmAssignDlist(alTail(ds), loc, lvt, next, lts)
		} else {
			return xaBeWasmAssignDlist(
				alTail(ds),
				alPut(loc, nm, next),
				alPut(lvt, nm, vt),
				alWrap((next + 1)),
				alCons(vt, lts),
			)
		}
	}
}

// Seed param locals (function params, aliased by the entry block's parameter names).
func xaBeWasmSeedParams(fps any, eps any, i any, loc any, lvt any) any {
	if (fps == nil) {
		return alCons(loc, lvt)
	} else {
		vt := xaBeWasmVt(xaAirVParamType(alHead(fps)))
		l1 := alPut(loc, xaAirVParamName(alHead(fps)), i)
		v1 := alPut(lvt, xaAirVParamName(alHead(fps)), vt)
		l2 := func() any { if pairp(eps) { return alPut(l1, xaAirVParamName(alHead(eps)), i) }; return l1 }()
		v2 := func() any { if pairp(eps) { return alPut(v1, xaAirVParamName(alHead(eps)), vt) }; return v1 }()
		return xaBeWasmSeedParams(
			alTail(fps),
			func() any { if pairp(eps) { return alTail(eps) }; return nil }(),
			alWrap((i + 1)),
			l2,
			v2,
		)
	}
}

// Peak stage-slot need of one instruction.
func xaBeWasmInstStage(ins any, mc any) any {
	op := alStr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	if (alEqual(op, "call.clo") || alEqual(op, "h.mv.call")) {
		return alWrap((xaListLen(args) - 1))
	} else if (alEqual(op, "call.rt") || alEqual(op, "call") || alEqual(op, "call.u")) {
		if alTruthy(xaBeWasmVariadicP(xaAirVCalleeName(args), mc)) {
			return alWrap((xaListLen(args) - 1))
		} else {
			return 0
		}
	} else if alEqual(op, "h.arena.exit") {
		if (xaListLen(xaAirInstDsts(ins)) > 1) {
			return xaListLen(args)
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// Peak stage-slot need of a terminator.
func xaBeWasmTermStage(tm any, mc any) any {
	if (tm == nil) {
		return 0
	} else {
		op := alStr(xaAirTermOp(tm))
		args := xaAirTermArgs(tm)
		if alEqual(op, "tailcall.clo") {
			return alWrap((xaListLen(args) - 1))
		} else if (alEqual(op, "tailcall.rt") || alEqual(op, "tailcall") || alEqual(op, "tailcall.u")) {
			if alTruthy(xaBeWasmVariadicP(xaAirVCalleeName(args), mc)) {
				return alWrap((xaListLen(args) - 1))
			} else {
				return 0
			}
		} else if (alEqual(op, "trap") && alEqual(alStr(xaAirVOpArg1(alHead(args))), "user")) {
			return alWrap((xaListLen(args) - 1))
		} else {
			return 0
		}
	}
}

// Scan a function for stage need, alloca offsets (16-byte aligned), fp.get use and non-tail calls:
// (S R alloca-map fp-p calls-p).
func xaBeWasmScanFn(blks any, i any, n any, mc any, s any, r any, am any, fpp any, cp any) any {
	if (i >= n) {
		return []any{s, r, am, fpp, cp}
	} else {
		b := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(b)
		res := xaBeWasmScanInsts(insts, 0, xaAirVNinsts(insts), mc, s, r, am, fpp, cp)
		s2 := func() any {
			ts := xaBeWasmTermStage(xaAirBlkTerm(b), mc)
			if (ts > nth(0, res)) {
				return ts
			} else {
				return nth(0, res)
			}
		}()
		return xaBeWasmScanFn(
			blks,
			alWrap((i + 1)),
			n,
			mc,
			s2,
			nth(1, res),
			nth(2, res),
			nth(3, res),
			nth(4, res),
		)
	}
}

// True for the AIR ops lowered to a wasm call that keeps the caller's engine frame live while the callee runs
// (direct, runtime, closure and host import calls; tail calls are terminators and reuse the frame).
func xaBeWasmCallOpP(op any) any {
	return (alEqual(op, "call") ||
		alEqual(op, "call.u") ||
		alEqual(op, "call.rt") ||
		alEqual(op, "call.clo") ||
		alEqual(op, "h.mv.call") ||
		alEqual(op, "call.ext") ||
		alEqual(op, "call.ext.raw"))
}

// Shadow-stack bytes a function that makes calls reserves for its own engine frame: 10 bytes per wasm param or local
// plus 128, 16-aligned. V8's baseline frames measure about 8.3 bytes per local, so the 960 KiB above the red zone
// holds less recursion than V8's default 984 KiB stack, and deep Alien recursion raises the recoverable Stack overflow
// error before the engine could raise an uncatchable RangeError that skips every export-c cleanup.
func xaBeWasmNativeReserve(nvars any) any {
	return xaBeWasmAlign(alWrap((alWrap((10 * nvars)) + 128)), 16)
}

// Scan instructions of one block (see xa-be-wasm-scan-fn).
func xaBeWasmScanInsts(insts any, i any, n any, mc any, s any, r any, am any, fpp any, cp any) any {
	if (i >= n) {
		return []any{s, r, am, fpp, cp}
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		st := xaBeWasmInstStage(ins, mc)
		s1 := func() any { if (st > s) { return st }; return s }()
		allocaP := alEqual(op, "l.alloca")
		asz := func() any {
			if alTruthy(allocaP) {
				a0 := alHead(xaAirInstArgs(ins))
				return xaBeWasmAlign(
					func() any { if alEq(xaAirVOpTag(a0), alSym("imm-i")) { return xaAirVOpArg1(a0) }; return 8 }(),
					16,
				)
			} else {
				return 0
			}
		}()
		am1 := func() any { if alTruthy(allocaP) { return alPut(am, xaAirVDstName(alHead(xaAirInstDsts(ins))), r) }; return am }()
		return xaBeWasmScanInsts(
			insts,
			alWrap((i + 1)),
			n,
			mc,
			s1,
			alWrap((r + asz)),
			am1,
			alOr(fpp, func() any { return alEqual(op, "l.fp.get") }),
			alOr(cp, func() any { return xaBeWasmCallOpP(op) }),
		)
	}
}

// Does any block have a backward (or self) edge in block order?
func xaBeWasmHasBackP(infos any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaBeWasmAnyLe(nth(0, alGet(infos, i)), i)) {
		return true
	} else {
		return xaBeWasmHasBackP(infos, alWrap((i + 1)), n)
	}
}

// Is any element <= i?
func xaBeWasmAnyLe(xs any, i any) any {
	if (xs == nil) {
		return nil
	} else if (alHead(xs) <= i) {
		return true
	} else {
		return xaBeWasmAnyLe(alTail(xs), i)
	}
}

// Map block index -> parameter names (entry block uses its own parameter names, aliased to function params).
func xaBeWasmBparams(blks any, i any, n any, m any) any {
	if (i >= n) {
		return m
	} else {
		return xaBeWasmBparams(
			blks,
			alWrap((i + 1)),
			n,
			alPut(m, i, xaBeWasmParamNames(xaAirBlkParams(xaAirVBlkAt(blks, i)), nil)),
		)
	}
}

// Build the function context map (locals, liveness, slots, frame layout) for an AIR function.
func xaBeWasmMkFx(fn any, dm any, flm any, rtP any, mc any) any {
	blks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blks)
	valtbl := xaAirFnValtbl(fn)
	fps := xaAirFnParams(fn)
	np := xaListLen(fps)
	eps := func() any { if (nb > 0) { return xaAirBlkParams(xaAirVBlkAt(blks, 0)) }; return nil }()
	sp := xaBeWasmSeedParams(fps, eps, 0, map[any]any{}, map[any]any{})
	al := xaBeWasmAssignLocals(blks, 0, nb, alHead(sp), alTail(sp), np, nil)
	next := nth(2, al)
	cfg := xaBeWasmCfgInfo(blks, valtbl)
	infos := nth(2, cfg)
	livein := xaBeWasmLiveFix(infos, map[any]any{}, nb)
	across := xaBeWasmAcrossAll(blks, infos, livein, 0, nb, valtbl, map[any]any{})
	sl := xaBeWasmAssignSlots(mapKeys(across), across, map[any]any{}, 0)
	k := alTail(sl)
	scan := xaBeWasmScanFn(blks, 0, nb, mc, 0, 0, map[any]any{}, nil, nil)
	s := nth(0, scan)
	r := nth(1, scan)
	temps := []any{126, 126, 126, 124, 124, 125, 125, 127, 127, 127, 127, 127, 126}
	nat := func() any { if alTruthy(nth(4, scan)) { return xaBeWasmNativeReserve(alWrap((np + alWrap((xaListLen(temps) + xaListLen(nth(3, al))))))) }; return 0 }()
	framed := alOr(
		(alWrap((k + s)) > 0),
		func() any {
			return alOr((r > 0), func() any { return alOr(nth(3, scan), func() any { return (nat > 0) }) })
		},
	)
	rets := xaAirFnRets(fn)
	__th_1 := map[any]any{}
	__th_2 := xaBeWasmMput("name", xaAirFnName(fn), __th_1)
	__th_3 := xaBeWasmMput("valtbl", valtbl, __th_2)
	__th_4 := xaBeWasmMput("loc", nth(0, al), __th_3)
	__th_5 := xaBeWasmMput("lvt", nth(1, al), __th_4)
	__th_6 := xaBeWasmMput("ltypes", xaBeWasmRevcat(temps, nth(3, al)), __th_5)
	__th_7 := xaBeWasmMput("ta", next, __th_6)
	__th_8 := xaBeWasmMput("tb", alWrap((next + 1)), __th_7)
	__th_9 := xaBeWasmMput("tc", alWrap((next + 2)), __th_8)
	__th_10 := xaBeWasmMput("tf", alWrap((next + 3)), __th_9)
	__th_11 := xaBeWasmMput("tf2", alWrap((next + 4)), __th_10)
	__th_12 := xaBeWasmMput("tg", alWrap((next + 5)), __th_11)
	__th_13 := xaBeWasmMput("tg2", alWrap((next + 6)), __th_12)
	__th_14 := xaBeWasmMput("ti", alWrap((next + 7)), __th_13)
	__th_15 := xaBeWasmMput("ti2", alWrap((next + 8)), __th_14)
	__th_16 := xaBeWasmMput("tpc", alWrap((next + 9)), __th_15)
	__th_17 := xaBeWasmMput("tsb", alWrap((next + 10)), __th_16)
	__th_18 := xaBeWasmMput("tlow", alWrap((next + 11)), __th_17)
	__th_19 := xaBeWasmMput("tprev", alWrap((next + 12)), __th_18)
	__th_20 := xaBeWasmMput("slots", alHead(sl), __th_19)
	__th_21 := xaBeWasmMput("K", k, __th_20)
	__th_22 := xaBeWasmMput("S", s, __th_21)
	__th_23 := xaBeWasmMput("N", alWrap((k + s)), __th_22)
	__th_24 := xaBeWasmMput("R", alWrap((xaBeWasmAlign(r, 16) + nat)), __th_23)
	__th_25 := xaBeWasmMput("alloca", nth(2, scan), __th_24)
	__th_26 := xaBeWasmMput("framed", framed, __th_25)
	__th_27 := xaBeWasmMput("noguard", xaAirVHasAttrP(xaAirFnAttrs(fn), "noguard"), __th_26)
	__th_28 := xaBeWasmMput("across", across, __th_27)
	__th_29 := xaBeWasmMput("bidx", nth(1, cfg), __th_28)
	__th_30 := xaBeWasmMput("bparams", xaBeWasmBparams(blks, 0, nb, map[any]any{}), __th_29)
	__th_31 := xaBeWasmMput("nb", nb, __th_30)
	__th_32 := xaBeWasmMput("back", xaBeWasmHasBackP(infos, 0, nb), __th_31)
	__th_33 := xaBeWasmMput("res", xaBeWasmResVts(rets), __th_32)
	__th_34 := xaBeWasmMput("rets", rets, __th_33)
	__th_35 := xaBeWasmMput("dm", dm, __th_34)
	__th_36 := xaBeWasmMput("flm", flm, __th_35)
	return xaBeWasmMput("rt-p", rtP, __th_36)
}

// Emit one block's instructions and terminator.
func xaBeWasmEmitBlk(b any, bi any, fx_2 any, mc any, acc any) any {
	insts := xaAirBlkInsts(b)
	r := xaBeWasmEmitInsts(insts, 0, xaAirVNinsts(insts), bi, fx_2, mc, acc)
	tm := xaAirBlkTerm(b)
	if (tm == nil) {
		return alCons(xaObjWasmUnreachable(alHead(r)), alTail(r))
	} else {
		return xaBeWasmLowerTerm(tm, bi, 0, fx_2, alTail(r), alHead(r))
	}
}

// Emit a block's instructions in order.
func xaBeWasmEmitInsts(insts any, i any, n any, bi any, fx_2 any, mc any, acc any) any {
	if (i >= n) {
		return alCons(acc, mc)
	} else {
		r := xaBeWasmLowerInst(xaAirVInstAt(insts, i), bi, i, fx_2, mc, acc)
		return xaBeWasmEmitInsts(insts, alWrap((i + 1)), n, bi, fx_2, alTail(r), alHead(r))
	}
}

// Emit all blocks in order, closing one structured block label after each.
func xaBeWasmEmitBlks(blks any, i any, n any, fx_2 any, mc any, acc any) any {
	if (i >= n) {
		return alCons(acc, mc)
	} else {
		r := xaBeWasmEmitBlk(xaAirVBlkAt(blks, i), i, fx_2, mc, acc)
		a1 := func() any { if (i < alWrap((n - 1))) { return xaObjWasmEnd(alHead(r)) }; return alHead(r) }()
		return xaBeWasmEmitBlks(blks, alWrap((i + 1)), n, fx_2, alTail(r), a1)
	}
}

// Open k nested void blocks.
func xaBeWasmOpenBlocks(k any, acc any) any {
	if (k <= 0) {
		return acc
	} else {
		return xaBeWasmOpenBlocks(alWrap((k - 1)), xaObjWasmBlock(64, acc))
	}
}

// Ascending list 0..n-1.
func xaBeWasmIota(n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaBeWasmIota(alWrap((n - 1)), alCons(alWrap((n - 1)), acc))
	}
}

// Force a collection at the slow allocator boundary when the host enables the test mode.
func xaBeWasmAllocPro(nm any, mc any, acc any) any {
	if alEqual(nm, "rt_alloc") {
		__th_1 := acc
		__th_2 := xaObjWasmGlobalGet(xaBeWasmGGcStress(), __th_1)
		__th_3 := xaObjWasmIf(64, __th_2)
		__th_4 := xaObjWasmLocalGet(0, __th_3)
		__th_5 := xaObjWasmReturnCall(xaBeWasmFidx("rt_alloc_slow", mc), __th_4)
		return xaObjWasmEnd(__th_5)
	} else if alEqual(nm, "rt_b_cons") {
		__th_1 := acc
		__th_2 := xaObjWasmGlobalGet(xaBeWasmGGcStress(), __th_1)
		__th_3 := xaObjWasmIf(64, __th_2)
		__th_4 := xaObjWasmLocalGet(0, __th_3)
		__th_5 := xaObjWasmLocalGet(1, __th_4)
		__th_6 := xaObjWasmReturnCall(xaBeWasmFidx("rt_cons_slow", mc), __th_5)
		return xaObjWasmEnd(__th_6)
	} else if alEqual(nm, "rt_alloc_slow") {
		__th_1 := acc
		__th_2 := xaObjWasmGlobalGet(xaBeWasmGGcStress(), __th_1)
		__th_3 := xaObjWasmIf(64, __th_2)
		__th_4 := xaObjWasmCall(xaBeWasmFidx("rt_gc_entry", mc), __th_3)
		__th_5 := xaObjWasmGlobalGet(xaBeWasmGGcStressCount(), __th_4)
		__th_6 := xaObjWasmI64Const(1, __th_5)
		__th_7 := xaObjWasmOp(124, __th_6)
		__th_8 := xaObjWasmGlobalSet(xaBeWasmGGcStressCount(), __th_7)
		return xaObjWasmEnd(__th_8)
	} else {
		return acc
	}
}

// Emit the whole function body (prologue + structured CFG), returning (body-rev . mc).
func xaBeWasmEmitBody(fn any, fx_2 any, mc any) any {
	blks := xaAirFnBlocks(fn)
	nb := alGet(fx_2, "nb")
	a0 := xaBeWasmPro(fx_2, mc, xaBeWasmAllocPro(xaAirFnName(fn), mc, nil))
	back := alGet(fx_2, "back")
	if (nb == 1) {
		r := xaBeWasmEmitBlk(xaAirVBlkAt(blks, 0), 0, fx_2, mc, a0)
		return alCons(xaObjWasmUnreachable(alHead(r)), alTail(r))
	} else if alTruthy(back) {
		a1 := func() any {
			__th_1 := a0
			__th_2 := xaObjWasmLoop(64, __th_1)
			__th_3 := xaBeWasmOpenBlocks(nb, __th_2)
			__th_4 := xaObjWasmLocalGet(alGet(fx_2, "tpc"), __th_3)
			__th_5 := xaObjWasmBrTable(xaBeWasmIota(nb, nil), 0, __th_4)
			return xaObjWasmEnd(__th_5)
		}()
		r := xaBeWasmEmitBlks(blks, 0, nb, fx_2, mc, a1)
		return alCons(xaObjWasmUnreachable(xaObjWasmEnd(alHead(r))), alTail(r))
	} else {
		a1 := xaBeWasmOpenBlocks(alWrap((nb - 1)), a0)
		r := xaBeWasmEmitBlks(blks, 0, nb, fx_2, mc, a1)
		return alCons(xaObjWasmUnreachable(alHead(r)), alTail(r))
	}
}

// Compile one AIR function to (list name type-params type-results locals body-rev), threading mc.
func xaBeWasmCompileFn(fn any, dm any, flm any, rtP any, mc any) any {
	nm := xaAirFnName(fn)
	pv := xaBeWasmParamVts(xaAirFnParams(fn), nil)
	rv := xaBeWasmResVts(xaAirFnRets(fn))
	msg := xaBeWasmFnUnsup(fn, mc)
	if (!(msg == nil)) {
		panic(alCat("unsupported on wasm32: ", msg, " in ", alStr(nm)))
	} else {
		fx_2 := xaBeWasmMkFx(fn, dm, flm, rtP, mc)
		r := xaBeWasmEmitBody(fn, fx_2, mc)
		return alCons([]any{nm, pv, rv, reverse(alGet(fx_2, "ltypes")), alHead(r)}, alTail(r))
	}
}

// Compile a list of AIR functions, accumulating compiled records (reversed).
func xaBeWasmCompileFns(fns any, dm any, flm any, rtP any, mc any, acc any) any {
	if (fns == nil) {
		return alCons(acc, mc)
	} else {
		r := xaBeWasmCompileFn(alHead(fns), dm, flm, rtP, mc)
		return xaBeWasmCompileFns(alTail(fns), dm, flm, rtP, alTail(r), alCons(alHead(r), acc))
	}
}

// Arithmetic/memory helpers the lowering calls (byte swap, high multiply, software FMA, alloc fill + barrier).
func xaBeWasmRtHelperRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_wasm_bswap64",
			[]any{[]any{alSym("x"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("a"),
						alSym("i64"),
						[]any{
							alSym("or"),
							[]any{alSym("and"), []any{alSym("shr"), alSym("x"), 8}, 71777214294589695},
							[]any{alSym("shl"), []any{alSym("and"), alSym("x"), 71777214294589695}, 8},
						},
					},
					[]any{
						alSym("b"),
						alSym("i64"),
						[]any{
							alSym("or"),
							[]any{alSym("and"), []any{alSym("shr"), alSym("a"), 16}, 281470681808895},
							[]any{alSym("shl"), []any{alSym("and"), alSym("a"), 281470681808895}, 16},
						},
					},
				},
				[]any{
					alSym("ret"),
					[]any{alSym("or"), []any{alSym("shr"), alSym("b"), 32}, []any{alSym("shl"), alSym("b"), 32}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_umulh",
			[]any{[]any{alSym("a"), alSym("i64")}, []any{alSym("b"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("alo"), alSym("i64"), []any{alSym("and"), alSym("a"), 4294967295}},
					[]any{alSym("ahi"), alSym("i64"), []any{alSym("shr"), alSym("a"), 32}},
					[]any{alSym("blo"), alSym("i64"), []any{alSym("and"), alSym("b"), 4294967295}},
					[]any{alSym("bhi"), alSym("i64"), []any{alSym("shr"), alSym("b"), 32}},
					[]any{alSym("p0"), alSym("i64"), []any{alSym("*"), alSym("alo"), alSym("blo")}},
					[]any{alSym("p1"), alSym("i64"), []any{alSym("*"), alSym("alo"), alSym("bhi")}},
					[]any{alSym("p2"), alSym("i64"), []any{alSym("*"), alSym("ahi"), alSym("blo")}},
					[]any{alSym("p3"), alSym("i64"), []any{alSym("*"), alSym("ahi"), alSym("bhi")}},
					[]any{
						alSym("mid"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{
								alSym("+"),
								[]any{alSym("shr"), alSym("p0"), 32},
								[]any{alSym("and"), alSym("p1"), 4294967295},
							},
							[]any{alSym("and"), alSym("p2"), 4294967295},
						},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("+"),
						[]any{
							alSym("+"),
							[]any{alSym("+"), alSym("p3"), []any{alSym("shr"), alSym("p1"), 32}},
							[]any{alSym("shr"), alSym("p2"), 32},
						},
						[]any{alSym("shr"), alSym("mid"), 32},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_mulh",
			[]any{[]any{alSym("a"), alSym("i64")}, []any{alSym("b"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("h"), alSym("i64"), []any{alSym("call"), "rt_wasm_umulh", alSym("a"), alSym("b")}}},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("a"), 0},
					[]any{alSym("set!"), alSym("h"), []any{alSym("-"), alSym("h"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("b"), 0},
					[]any{alSym("set!"), alSym("h"), []any{alSym("-"), alSym("h"), alSym("a")}},
				},
				[]any{alSym("ret"), alSym("h")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_fma",
			[]any{
				[]any{alSym("a"), alSym("f64")},
				[]any{alSym("b"), alSym("f64")},
				[]any{alSym("c"), alSym("f64")},
			},
			alSym("->"),
			[]any{alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("f64"), []any{alSym("fmul"), alSym("a"), alSym("b")}},
					[]any{
						alSym("sa"),
						alSym("f64"),
						[]any{alSym("fmul"), alSym("a"), []any{alSym("f"), 134217729.0}},
					},
					[]any{
						alSym("ah"),
						alSym("f64"),
						[]any{alSym("fsub"), alSym("sa"), []any{alSym("fsub"), alSym("sa"), alSym("a")}},
					},
					[]any{alSym("al"), alSym("f64"), []any{alSym("fsub"), alSym("a"), alSym("ah")}},
					[]any{
						alSym("sb"),
						alSym("f64"),
						[]any{alSym("fmul"), alSym("b"), []any{alSym("f"), 134217729.0}},
					},
					[]any{
						alSym("bh"),
						alSym("f64"),
						[]any{alSym("fsub"), alSym("sb"), []any{alSym("fsub"), alSym("sb"), alSym("b")}},
					},
					[]any{alSym("bl"), alSym("f64"), []any{alSym("fsub"), alSym("b"), alSym("bh")}},
					[]any{
						alSym("e"),
						alSym("f64"),
						[]any{
							alSym("fadd"),
							[]any{
								alSym("fadd"),
								[]any{
									alSym("fadd"),
									[]any{alSym("fsub"), []any{alSym("fmul"), alSym("ah"), alSym("bh")}, alSym("p")},
									[]any{alSym("fmul"), alSym("ah"), alSym("bl")},
								},
								[]any{alSym("fmul"), alSym("al"), alSym("bh")},
							},
							[]any{alSym("fmul"), alSym("al"), alSym("bl")},
						},
					},
					[]any{alSym("s"), alSym("f64"), []any{alSym("fadd"), alSym("p"), alSym("c")}},
					[]any{alSym("bb"), alSym("f64"), []any{alSym("fsub"), alSym("s"), alSym("p")}},
					[]any{
						alSym("err"),
						alSym("f64"),
						[]any{
							alSym("fadd"),
							[]any{alSym("fsub"), alSym("p"), []any{alSym("fsub"), alSym("s"), alSym("bb")}},
							[]any{alSym("fsub"), alSym("c"), alSym("bb")},
						},
					},
					[]any{
						alSym("r"),
						alSym("f64"),
						[]any{alSym("fadd"), alSym("s"), []any{alSym("fadd"), alSym("e"), alSym("err")}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("f=="), []any{alSym("fsub"), alSym("r"), alSym("r")}, []any{alSym("f"), 0.0}},
					[]any{
						alSym("if"),
						[]any{alSym("f=="), []any{alSym("fsub"), alSym("e"), alSym("e")}, []any{alSym("f"), 0.0}},
						[]any{alSym("ret"), alSym("r")},
					},
				},
				[]any{
					alSym("ret"),
					[]any{alSym("fadd"), []any{alSym("fmul"), alSym("a"), alSym("b")}, alSym("c")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_alloc_fill",
			[]any{
				[]any{alSym("p"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("v"), alSym("i64")},
				[]any{alSym("wbs"), alSym("i64")},
				[]any{alSym("valp"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("sz"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("n"), 0},
							8,
							[]any{alSym("and"), []any{alSym("+"), alSym("n"), 7}, -8},
						},
					},
					[]any{alSym("i"), alSym("i64"), 8},
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("u<"), alSym("i"), alSym("sz")},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), alSym("i")}},
						0,
						alSym("v"),
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("valp"), 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("v"), 7}, 0},
						[]any{alSym("!="), alSym("v"), 7},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{
								alSym("u>="),
								[]any{
									alSym("-"),
									alSym("p"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 16}},
										0,
									},
								},
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 32}},
									0,
								},
							},
							[]any{
								alSym("!="),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65496}},
									0,
								},
								0,
							},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("i"), alSym("wbs")},
							[]any{
								alSym("while"),
								[]any{alSym("u<"), alSym("i"), alSym("sz")},
								[]any{alSym("call-void"), "rt_rem_slot", []any{alSym("+"), alSym("p"), alSym("i")}, alSym("v")},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
							},
						},
					},
				},
				[]any{alSym("ret")},
			},
		},
	}
}

// Names of every Alien-S override routine (they replace same-named portable runtime routines).
func xaBeWasmOverrideNames() any {
	return xaBeWasmRoutineNames(xaBeWasmRtOverrideRoutines(), map[any]any{})
}

// Collect routine names of a form list into a set.
func xaBeWasmRoutineNames(forms any, m any) any {
	if (forms == nil) {
		return m
	} else {
		return xaBeWasmRoutineNames(alTail(forms), alPut(m, xaAirRtRoutineName(alHead(forms)), true))
	}
}

// Lower all wasm-specific Alien-S routines with runtime-wide signatures.
func xaBeWasmLowerOwn(td any) any {
	own := xaAppendFast(
		xaBeWasmRtSysRoutines(),
		xaAppendFast(
			xaBeWasmRtOverrideRoutines(),
			xaAppendFast(xaBeWasmRtHelperRoutines(), xaBeWasmRtFfiRoutines()),
		),
	)
	all := xaAppendFast(xaAirRtFullMergedFormsFor(td), own)
	sigs := xaBeWasmIntrinsicSigs(xaAirRtScanModSigs(all, xaAirRtDefaultSigs()))
	return xaAirRtLowerRoutines(own, td, sigs)
}

// Index of a callable by name (error when missing).
func xaBeWasmFidx(nm any, mc any) any {
	info := xaBeWasmFnInfo(nm, mc)
	if (info == nil) {
		panic(alCat("xa-be-wasm: missing function ", nm))
	} else {
		return nth(0, info)
	}
}

// Hand-written wasm stub specs: (name air-param-types air-rets wasm-params wasm-results).
func xaBeWasmStubSpecs() any {
	return []any{
		[]any{"rt_gc_entry", nil, nil, nil, nil},
		[]any{"rt_call_clo", []any{"val", "i64", "ptr"}, []any{"val"}, []any{126, 126, 126}, []any{126}},
		[]any{"rt_call_clo_vec", []any{"val", "val"}, []any{"val"}, []any{126, 126}, []any{126}},
		[]any{"rt_sha256_blocks_shani", []any{"i64", "i64", "i64"}, nil, []any{126, 126, 126}, nil},
		[]any{"rt_wasm_memory_size", nil, []any{"i64"}, nil, []any{126}},
		[]any{"rt_wasm_memory_grow", []any{"i64"}, []any{"i64"}, []any{126}, []any{126}},
		[]any{
			"rt_wasm_host_write",
			[]any{"i64", "i64", "i64"},
			[]any{"i64"},
			[]any{126, 126, 126},
			[]any{126},
		},
		[]any{
			"rt_wasm_host_read",
			[]any{"i64", "i64", "i64"},
			[]any{"i64"},
			[]any{126, 126, 126},
			[]any{126},
		},
		[]any{"rt_wasm_host_exit", []any{"i64"}, nil, []any{126}, nil},
		[]any{"rt_wasm_clock_ns", []any{"i64"}, []any{"i64"}, []any{126}, []any{126}},
		[]any{"rt_sb_longjmp", []any{"i64"}, nil, []any{126}, nil},
		[]any{
			"rt_jit_invoke_tramp",
			[]any{"i64", "i64", "i64", "i64", "i64", "i64", "i64"},
			[]any{"val"},
			[]any{126, 126, 126, 126, 126, 126, 126},
			[]any{126},
		},
		[]any{
			"rt_clone_thread",
			[]any{"i64", "i64", "i64", "i64"},
			[]any{"i64"},
			[]any{126, 126, 126, 126},
			[]any{126},
		},
		[]any{"rt_lib_run_init_on_tc", []any{"i64"}, []any{"i64"}, []any{126}, []any{126}},
		[]any{"rt_wasm_oob_trap", nil, nil, nil, nil},
		[]any{"rt_wasm_stack_trap", nil, nil, nil, nil},
		[]any{"rt_wasm_reset_state", nil, nil, nil, nil},
		[]any{
			"rt_wasm_restore_state",
			[]any{"i64", "i64", "i64", "i64", "i64", "i64"},
			nil,
			[]any{126, 126, 126, 126, 126, 126},
			nil,
		},
		[]any{"rt_wasm_host_return", nil, nil, nil, nil},
	}
}

// Append bytes copying [src, src+n) (i64 locals) to the last-error buffer (capped at 4095, NUL-terminated).
func xaBeWasmLasterrAppend(lsrc any, ln any, lt any, acc any) any {
	scr := xaBeWasmScratch()
	__th_1 := acc
	__th_2 := xaObjWasmI32Const(4095, __th_1)
	__th_3 := xaObjWasmI32Const((scr + 24), __th_2)
	__th_4 := xaObjWasmMem(40, 2, 0, __th_3)
	__th_5 := xaObjWasmOp(107, __th_4)
	__th_6 := xaObjWasmLocalGet(ln, __th_5)
	__th_7 := xaObjWasmOp(167, __th_6)
	__th_8 := xaObjWasmLocalTee(lt, __th_7)
	__th_9 := xaObjWasmI32Const(4095, __th_8)
	__th_10 := xaObjWasmI32Const((scr + 24), __th_9)
	__th_11 := xaObjWasmMem(40, 2, 0, __th_10)
	__th_12 := xaObjWasmOp(107, __th_11)
	__th_13 := xaObjWasmLocalGet(lt, __th_12)
	__th_14 := xaObjWasmOp(73, __th_13)
	__th_15 := xaObjWasmSelect(__th_14)
	__th_16 := xaObjWasmLocalSet(lt, __th_15)
	__th_17 := xaObjWasmI32Const(xaBeWasmLasterr(), __th_16)
	__th_18 := xaObjWasmI32Const((scr + 24), __th_17)
	__th_19 := xaObjWasmMem(40, 2, 0, __th_18)
	__th_20 := xaObjWasmOp(106, __th_19)
	__th_21 := xaObjWasmLocalGet(lsrc, __th_20)
	__th_22 := xaObjWasmOp(167, __th_21)
	__th_23 := xaObjWasmLocalGet(lt, __th_22)
	__th_24 := xaObjWasmMemoryCopy(__th_23)
	__th_25 := xaObjWasmI32Const((scr + 24), __th_24)
	__th_26 := xaObjWasmI32Const((scr + 24), __th_25)
	__th_27 := xaObjWasmMem(40, 2, 0, __th_26)
	__th_28 := xaObjWasmLocalGet(lt, __th_27)
	__th_29 := xaObjWasmOp(106, __th_28)
	__th_30 := xaObjWasmLocalTee(lt, __th_29)
	__th_31 := xaObjWasmMem(54, 2, 0, __th_30)
	__th_32 := xaObjWasmI32Const(xaBeWasmLasterr(), __th_31)
	__th_33 := xaObjWasmLocalGet(lt, __th_32)
	__th_34 := xaObjWasmOp(106, __th_33)
	__th_35 := xaObjWasmI32Const(0, __th_34)
	return xaObjWasmMem(58, 0, 0, __th_35)
}

// Load the table index only after checking the untagged closure address.
func xaBeWasmLoadCloIndex(clo any, fx_2 any, mc any, acc any) any {
	__th_1 := acc
	__th_2 := xaObjWasmLocalGet(clo, __th_1)
	__th_3 := xaObjWasmI64Const(-8, __th_2)
	__th_4 := xaObjWasmOp(131, __th_3)
	__th_5 := xaBeWasmChkAddr(16, fx_2, mc, __th_4)
	__th_6 := xaObjWasmMem(41, 3, 8, __th_5)
	return xaObjWasmOp(167, __th_6)
}

// Dispatch apply's vector through a counted, non-moving copy of its argument values.
func xaBeWasmCallVectorBody(mc any) any {
	fx_2 := xaBeWasmGenFx(2, 1030)
	vec := alGet(fx_2, "ti")
	argc := alGet(fx_2, "ti2")
	return []any{
		xaBeWasmGenLocals(),
		func() any {
			__th_1 := nil
			__th_2 := xaObjWasmLocalGet(0, __th_1)
			__th_3 := xaObjWasmI64Const(7, __th_2)
			__th_4 := xaObjWasmOp(131, __th_3)
			__th_5 := xaObjWasmI64Const(4, __th_4)
			__th_6 := xaObjWasmOp(82, __th_5)
			__th_7 := xaObjWasmIf(64, __th_6)
			__th_8 := xaObjWasmCall(xaBeWasmFidx("rt_err_notfn", mc), __th_7)
			__th_9 := xaObjWasmUnreachable(__th_8)
			__th_10 := xaObjWasmEnd(__th_9)
			__th_11 := xaObjWasmLocalGet(1, __th_10)
			__th_12 := xaObjWasmI64Const(7, __th_11)
			__th_13 := xaObjWasmOp(131, __th_12)
			__th_14 := xaObjWasmI64Const(5, __th_13)
			__th_15 := xaObjWasmOp(82, __th_14)
			__th_16 := xaObjWasmIf(64, __th_15)
			__th_17 := xaObjWasmCall(xaBeWasmFidx("rt_err_not_vec", mc), __th_16)
			__th_18 := xaObjWasmUnreachable(__th_17)
			__th_19 := xaObjWasmEnd(__th_18)
			__th_20 := xaObjWasmLocalGet(1, __th_19)
			__th_21 := xaObjWasmI64Const(5, __th_20)
			__th_22 := xaObjWasmOp(125, __th_21)
			__th_23 := xaBeWasmChkAddr(16, fx_2, mc, __th_22)
			__th_24 := xaObjWasmLocalTee(vec, __th_23)
			__th_25 := xaObjWasmMem(41, 3, 0, __th_24)
			__th_26 := xaObjWasmI64Const(248, __th_25)
			__th_27 := xaObjWasmOp(131, __th_26)
			__th_28 := xaObjWasmI64Const(104, __th_27)
			__th_29 := xaObjWasmOp(82, __th_28)
			__th_30 := xaObjWasmIf(64, __th_29)
			__th_31 := xaObjWasmCall(xaBeWasmFidx("rt_err_not_vec", mc), __th_30)
			__th_32 := xaObjWasmUnreachable(__th_31)
			__th_33 := xaObjWasmEnd(__th_32)
			__th_34 := xaObjWasmLocalGet(vec, __th_33)
			__th_35 := xaObjWasmMem(41, 3, 8, __th_34)
			__th_36 := xaObjWasmLocalTee(alGet(fx_2, "tb"), __th_35)
			__th_37 := xaObjWasmI64Const(1030, __th_36)
			__th_38 := xaObjWasmOp(86, __th_37)
			__th_39 := xaObjWasmIf(64, __th_38)
			__th_40 := xaObjWasmCall(xaBeWasmFidx("rt_prim_oob", mc), __th_39)
			__th_41 := xaObjWasmUnreachable(__th_40)
			__th_42 := xaObjWasmEnd(__th_41)
			__th_43 := xaObjWasmLocalGet(alGet(fx_2, "tb"), __th_42)
			__th_44 := xaObjWasmOp(167, __th_43)
			__th_45 := xaObjWasmLocalSet(argc, __th_44)
			__th_46 := xaObjWasmLocalGet(vec, __th_45)
			__th_47 := xaObjWasmOp(173, __th_46)
			__th_48 := xaObjWasmI64Const(4080, __th_47)
			__th_49 := xaObjWasmOp(125, __th_48)
			__th_50 := xaObjWasmLocalGet(alGet(fx_2, "tb"), __th_49)
			__th_51 := xaObjWasmI64Const(3, __th_50)
			__th_52 := xaObjWasmOp(134, __th_51)
			__th_53 := xaObjWasmOp(124, __th_52)
			__th_54 := xaObjWasmGlobalGet(xaBeWasmGMemlim(), __th_53)
			__th_55 := xaObjWasmOp(86, __th_54)
			__th_56 := xaObjWasmIf(64, __th_55)
			__th_57 := xaObjWasmCall(xaBeWasmFidx("rt_wasm_oob_trap", mc), __th_56)
			__th_58 := xaObjWasmUnreachable(__th_57)
			__th_59 := xaObjWasmEnd(__th_58)
			__th_60 := xaBeWasmPro(fx_2, mc, __th_59)
			__th_61 := xaObjWasmLocalGet(alGet(fx_2, "tsb"), __th_60)
			__th_62 := xaObjWasmLocalGet(vec, __th_61)
			__th_63 := xaObjWasmI32Const(16, __th_62)
			__th_64 := xaObjWasmOp(106, __th_63)
			__th_65 := xaObjWasmLocalGet(argc, __th_64)
			__th_66 := xaObjWasmI32Const(3, __th_65)
			__th_67 := xaObjWasmOp(116, __th_66)
			__th_68 := xaObjWasmMemoryCopy(__th_67)
			__th_69 := xaObjWasmLocalGet(0, __th_68)
			__th_70 := xaObjWasmLocalGet(alGet(fx_2, "tsb"), __th_69)
			__th_71 := xaObjWasmLocalGet(argc, __th_70)
			__th_72 := xaBeWasmLoadCloIndex(0, fx_2, mc, __th_71)
			__th_73 := xaObjWasmCallIndirect(xaBeWasmCloType(), __th_72)
			return xaBeWasmEpi(fx_2, __th_73)
		}(),
	}
}

// Build the wasm body (reversed) of a handwritten runtime intrinsic; returns (locals body-rev).
func xaBeWasmStubBody(nm any, mc any) any {
	wasi := alGet(mc, "wasi")
	scr := xaBeWasmScratch()
	if alEqual(nm, "rt_gc_entry") {
		return []any{nil, xaObjWasmCall(xaBeWasmFidx("rt_gc_run", mc), nil)}
	} else if alEqual(nm, "rt_call_clo") {
		return []any{
			[]any{126},
			func() any {
				__th_1 := nil
				__th_2 := xaObjWasmLocalGet(0, __th_1)
				__th_3 := xaObjWasmI64Const(7, __th_2)
				__th_4 := xaObjWasmOp(131, __th_3)
				__th_5 := xaObjWasmI64Const(4, __th_4)
				__th_6 := xaObjWasmOp(82, __th_5)
				__th_7 := xaObjWasmIf(64, __th_6)
				__th_8 := xaObjWasmCall(xaBeWasmFidx("rt_err_notfn", mc), __th_7)
				__th_9 := xaObjWasmUnreachable(__th_8)
				__th_10 := xaObjWasmEnd(__th_9)
				__th_11 := xaObjWasmLocalGet(0, __th_10)
				__th_12 := xaObjWasmLocalGet(2, __th_11)
				__th_13 := xaObjWasmOp(167, __th_12)
				__th_14 := xaObjWasmLocalGet(1, __th_13)
				__th_15 := xaObjWasmOp(167, __th_14)
				__th_16 := xaBeWasmLoadCloIndex(0, alPut(map[any]any{}, "ta", 3), mc, __th_15)
				return xaObjWasmReturnCallIndirect(xaBeWasmCloType(), __th_16)
			}(),
		}
	} else if alEqual(nm, "rt_call_clo_vec") {
		return xaBeWasmCallVectorBody(mc)
	} else if (alEqual(nm, "rt_sha256_blocks_shani") ||
		alEqual(nm, "rt_sb_longjmp") ||
		alEqual(nm, "rt_jit_invoke_tramp") ||
		alEqual(nm, "rt_lib_run_init_on_tc")) {
		return []any{nil, xaObjWasmUnreachable(nil)}
	} else if alEqual(nm, "rt_clone_thread") {
		return []any{nil, xaObjWasmI64Const(-38, nil)}
	} else if alEqual(nm, "rt_wasm_memory_size") {
		return []any{
			[]any{126},
			func() any {
				__th_1 := nil
				__th_2 := xaObjWasmMemorySize(__th_1)
				__th_3 := xaObjWasmOp(173, __th_2)
				__th_4 := xaObjWasmLocalTee(0, __th_3)
				__th_5 := xaObjWasmI64Const(16, __th_4)
				__th_6 := xaObjWasmOp(134, __th_5)
				__th_7 := xaObjWasmI64Const(4096, __th_6)
				__th_8 := xaObjWasmOp(125, __th_7)
				__th_9 := xaObjWasmGlobalSet(xaBeWasmGMemlim(), __th_8)
				return xaObjWasmLocalGet(0, __th_9)
			}(),
		}
	} else if alEqual(nm, "rt_wasm_memory_grow") {
		return []any{
			[]any{127},
			func() any {
				__th_1 := nil
				__th_2 := xaObjWasmLocalGet(0, __th_1)
				__th_3 := xaObjWasmOp(167, __th_2)
				__th_4 := xaObjWasmMemoryGrow(__th_3)
				__th_5 := xaObjWasmLocalTee(1, __th_4)
				__th_6 := xaObjWasmI32Const(-1, __th_5)
				__th_7 := xaObjWasmOp(71, __th_6)
				__th_8 := xaObjWasmIf(64, __th_7)
				__th_9 := xaObjWasmMemorySize(__th_8)
				__th_10 := xaObjWasmOp(173, __th_9)
				__th_11 := xaObjWasmI64Const(16, __th_10)
				__th_12 := xaObjWasmOp(134, __th_11)
				__th_13 := xaObjWasmI64Const(4096, __th_12)
				__th_14 := xaObjWasmOp(125, __th_13)
				__th_15 := xaObjWasmGlobalSet(xaBeWasmGMemlim(), __th_14)
				__th_16 := xaObjWasmEnd(__th_15)
				__th_17 := xaObjWasmLocalGet(1, __th_16)
				return xaObjWasmOp(172, __th_17)
			}(),
		}
	} else if alEqual(nm, "rt_wasm_host_write") {
		pre := func() any {
			__th_1 := nil
			__th_2 := xaObjWasmLocalGet(0, __th_1)
			__th_3 := xaObjWasmI64Const(2, __th_2)
			__th_4 := xaObjWasmOp(81, __th_3)
			__th_5 := xaObjWasmIf(64, __th_4)
			__th_6 := xaBeWasmLasterrAppend(1, 2, 3, __th_5)
			return xaObjWasmEnd(__th_6)
		}()
		if alTruthy(wasi) {
			return []any{
				[]any{127},
				func() any {
					__th_1 := pre
					__th_2 := xaObjWasmI32Const((scr + 16), __th_1)
					__th_3 := xaObjWasmLocalGet(1, __th_2)
					__th_4 := xaObjWasmOp(167, __th_3)
					__th_5 := xaObjWasmMem(54, 2, 0, __th_4)
					__th_6 := xaObjWasmI32Const((scr + 20), __th_5)
					__th_7 := xaObjWasmLocalGet(2, __th_6)
					__th_8 := xaObjWasmOp(167, __th_7)
					__th_9 := xaObjWasmMem(54, 2, 0, __th_8)
					__th_10 := xaObjWasmLocalGet(0, __th_9)
					__th_11 := xaObjWasmOp(167, __th_10)
					__th_12 := xaObjWasmI32Const((scr + 16), __th_11)
					__th_13 := xaObjWasmI32Const(1, __th_12)
					__th_14 := xaObjWasmI32Const((scr + 32), __th_13)
					__th_15 := xaObjWasmCall(xaBeWasmFidx("wasi_fd_write", mc), __th_14)
					__th_16 := xaObjWasmLocalTee(3, __th_15)
					__th_17 := xaObjWasmIf(126, __th_16)
					__th_18 := xaObjWasmI64Const(0, __th_17)
					__th_19 := xaObjWasmLocalGet(3, __th_18)
					__th_20 := xaObjWasmOp(173, __th_19)
					__th_21 := xaObjWasmOp(125, __th_20)
					__th_22 := xaObjWasmElse(__th_21)
					__th_23 := xaObjWasmI32Const((scr + 32), __th_22)
					__th_24 := xaObjWasmMem(53, 2, 0, __th_23)
					return xaObjWasmEnd(__th_24)
				}(),
			}
		} else {
			return []any{
				[]any{127},
				func() any {
					__th_1 := pre
					__th_2 := xaObjWasmLocalGet(0, __th_1)
					__th_3 := xaObjWasmI64Const(1, __th_2)
					__th_4 := xaObjWasmOp(81, __th_3)
					__th_5 := xaObjWasmLocalGet(0, __th_4)
					__th_6 := xaObjWasmI64Const(2, __th_5)
					__th_7 := xaObjWasmOp(81, __th_6)
					__th_8 := xaObjWasmOp(114, __th_7)
					__th_9 := xaObjWasmOp(69, __th_8)
					__th_10 := xaObjWasmIf(64, __th_9)
					__th_11 := xaObjWasmI64Const(-9, __th_10)
					__th_12 := xaObjWasmReturn(__th_11)
					__th_13 := xaObjWasmEnd(__th_12)
					__th_14 := xaObjWasmI32Const(xaBeWasmOutbufCap(), __th_13)
					__th_15 := xaObjWasmI32Const(scr, __th_14)
					__th_16 := xaObjWasmMem(40, 2, 0, __th_15)
					__th_17 := xaObjWasmOp(107, __th_16)
					__th_18 := xaObjWasmLocalGet(2, __th_17)
					__th_19 := xaObjWasmOp(167, __th_18)
					__th_20 := xaObjWasmLocalTee(3, __th_19)
					__th_21 := xaObjWasmI32Const(xaBeWasmOutbufCap(), __th_20)
					__th_22 := xaObjWasmI32Const(scr, __th_21)
					__th_23 := xaObjWasmMem(40, 2, 0, __th_22)
					__th_24 := xaObjWasmOp(107, __th_23)
					__th_25 := xaObjWasmLocalGet(3, __th_24)
					__th_26 := xaObjWasmOp(73, __th_25)
					__th_27 := xaObjWasmSelect(__th_26)
					__th_28 := xaObjWasmLocalSet(3, __th_27)
					__th_29 := xaObjWasmI32Const(xaBeWasmOutbuf(), __th_28)
					__th_30 := xaObjWasmI32Const(scr, __th_29)
					__th_31 := xaObjWasmMem(40, 2, 0, __th_30)
					__th_32 := xaObjWasmOp(106, __th_31)
					__th_33 := xaObjWasmLocalGet(1, __th_32)
					__th_34 := xaObjWasmOp(167, __th_33)
					__th_35 := xaObjWasmLocalGet(3, __th_34)
					__th_36 := xaObjWasmMemoryCopy(__th_35)
					__th_37 := xaObjWasmI32Const(scr, __th_36)
					__th_38 := xaObjWasmI32Const(scr, __th_37)
					__th_39 := xaObjWasmMem(40, 2, 0, __th_38)
					__th_40 := xaObjWasmLocalGet(3, __th_39)
					__th_41 := xaObjWasmOp(106, __th_40)
					__th_42 := xaObjWasmMem(54, 2, 0, __th_41)
					return xaObjWasmLocalGet(2, __th_42)
				}(),
			}
		}
	} else if alEqual(nm, "rt_wasm_host_read") {
		if alTruthy(wasi) {
			return []any{
				[]any{127},
				func() any {
					__th_1 := nil
					__th_2 := xaObjWasmI32Const((scr + 16), __th_1)
					__th_3 := xaObjWasmLocalGet(1, __th_2)
					__th_4 := xaObjWasmOp(167, __th_3)
					__th_5 := xaObjWasmMem(54, 2, 0, __th_4)
					__th_6 := xaObjWasmI32Const((scr + 20), __th_5)
					__th_7 := xaObjWasmLocalGet(2, __th_6)
					__th_8 := xaObjWasmOp(167, __th_7)
					__th_9 := xaObjWasmMem(54, 2, 0, __th_8)
					__th_10 := xaObjWasmLocalGet(0, __th_9)
					__th_11 := xaObjWasmOp(167, __th_10)
					__th_12 := xaObjWasmI32Const((scr + 16), __th_11)
					__th_13 := xaObjWasmI32Const(1, __th_12)
					__th_14 := xaObjWasmI32Const((scr + 32), __th_13)
					__th_15 := xaObjWasmCall(xaBeWasmFidx("wasi_fd_read", mc), __th_14)
					__th_16 := xaObjWasmLocalTee(3, __th_15)
					__th_17 := xaObjWasmIf(126, __th_16)
					__th_18 := xaObjWasmI64Const(0, __th_17)
					__th_19 := xaObjWasmLocalGet(3, __th_18)
					__th_20 := xaObjWasmOp(173, __th_19)
					__th_21 := xaObjWasmOp(125, __th_20)
					__th_22 := xaObjWasmElse(__th_21)
					__th_23 := xaObjWasmI32Const((scr + 32), __th_22)
					__th_24 := xaObjWasmMem(53, 2, 0, __th_23)
					return xaObjWasmEnd(__th_24)
				}(),
			}
		} else {
			return []any{nil, xaObjWasmI64Const(0, nil)}
		}
	} else if alEqual(nm, "rt_wasm_host_exit") {
		if (alTruthy(wasi) && (!(alTruthy(alGet(mc, "lib-p"))))) {
			return []any{
				nil,
				func() any {
					__th_1 := nil
					__th_2 := xaObjWasmLocalGet(0, __th_1)
					__th_3 := xaObjWasmOp(167, __th_2)
					__th_4 := xaObjWasmCall(xaBeWasmFidx("wasi_proc_exit", mc), __th_3)
					return xaObjWasmUnreachable(__th_4)
				}(),
			}
		} else {
			return []any{
				nil,
				func() any {
					__th_1 := nil
					__th_2 := xaObjWasmI32Const((scr + 8), __th_1)
					__th_3 := xaObjWasmLocalGet(0, __th_2)
					__th_4 := xaObjWasmMem(55, 3, 0, __th_3)
					return xaObjWasmThrow(xaBeWasmExitTag(), __th_4)
				}(),
			}
		}
	} else if alEqual(nm, "rt_wasm_clock_ns") {
		if alTruthy(wasi) {
			return []any{
				nil,
				func() any {
					__th_1 := nil
					__th_2 := xaObjWasmLocalGet(0, __th_1)
					__th_3 := xaObjWasmI64Const(3, __th_2)
					__th_4 := xaObjWasmOp(86, __th_3)
					__th_5 := xaObjWasmIf(127, __th_4)
					__th_6 := xaObjWasmI32Const(1, __th_5)
					__th_7 := xaObjWasmElse(__th_6)
					__th_8 := xaObjWasmLocalGet(0, __th_7)
					__th_9 := xaObjWasmOp(167, __th_8)
					__th_10 := xaObjWasmEnd(__th_9)
					__th_11 := xaObjWasmI64Const(1, __th_10)
					__th_12 := xaObjWasmI32Const((scr + 48), __th_11)
					__th_13 := xaObjWasmCall(xaBeWasmFidx("wasi_clock_time_get", mc), __th_12)
					__th_14 := xaObjWasmIf(126, __th_13)
					__th_15 := xaObjWasmI64Const(-5, __th_14)
					__th_16 := xaObjWasmElse(__th_15)
					__th_17 := xaObjWasmI32Const((scr + 48), __th_16)
					__th_18 := xaObjWasmMem(41, 3, 0, __th_17)
					return xaObjWasmEnd(__th_18)
				}(),
			}
		} else {
			return []any{
				nil,
				func() any {
					__th_1 := nil
					__th_2 := xaObjWasmI32Const((scr + 48), __th_1)
					__th_3 := xaObjWasmI32Const((scr + 48), __th_2)
					__th_4 := xaObjWasmMem(41, 3, 0, __th_3)
					__th_5 := xaObjWasmI64Const(1000, __th_4)
					__th_6 := xaObjWasmOp(124, __th_5)
					__th_7 := xaObjWasmMem(55, 3, 0, __th_6)
					__th_8 := xaObjWasmI32Const((scr + 48), __th_7)
					return xaObjWasmMem(41, 3, 0, __th_8)
				}(),
			}
		}
	} else if alEqual(nm, "rt_wasm_oob_trap") {
		return []any{nil, xaBeWasmFatalStubBody("rt_wasm_msg_oob", alLen(xaBeWasmMsgOob()), mc)}
	} else if alEqual(nm, "rt_wasm_stack_trap") {
		return []any{nil, xaBeWasmFatalStubBody("rt_wasm_msg_stk", alLen(xaBeWasmMsgStk()), mc)}
	} else if alEqual(nm, "rt_wasm_reset_state") {
		return []any{[]any{127}, xaBeWasmResetStateBody(mc)}
	} else if alEqual(nm, "rt_wasm_restore_state") {
		return []any{nil, xaBeWasmRestoreStateBody(mc)}
	} else if alEqual(nm, "rt_wasm_host_return") {
		return []any{[]any{127}, xaBeWasmHostReturnBody(mc)}
	} else {
		panic(alCat("xa-be-wasm: no stub body for ", nm))
	}
}

// Report a fatal runtime error from the static message at data label lbl (n bytes) without touching the shadow stack:
// write it to stderr (also the last-error buffer of export-c callers), then leave through rt_wasm_host_exit (WASI
// proc_exit in a standalone WASI module, else the exit tag that export-c wrappers and the entry point catch).
func xaBeWasmFatalStubBody(lbl any, n any, mc any) any {
	__th_1 := nil
	__th_2 := xaObjWasmI64Const(2, __th_1)
	__th_3 := xaBeWasmAddr64(lbl, 0, __th_2)
	__th_4 := xaObjWasmI64Const(n, __th_3)
	__th_5 := xaObjWasmCall(xaBeWasmFidx("rt_wasm_host_write", mc), __th_4)
	__th_6 := xaObjWasmDrop(__th_5)
	__th_7 := xaObjWasmI64Const(1, __th_6)
	__th_8 := xaObjWasmCall(xaBeWasmFidx("rt_wasm_host_exit", mc), __th_7)
	return xaObjWasmUnreachable(__th_8)
}

// Unwind the with-arena depth to the i64 pushed by the reversed fragment tgt, calling rt_arena_unwind_to_depth only
// when it differs from TC[65496].
func xaBeWasmUnwindArenaTo(tgt any, mc any, acc any) any {
	__th_1 := acc
	__th_2 := xaObjWasmI32Const(xaBeWasmTcArenaDepth(), __th_1)
	__th_3 := xaObjWasmMem(41, 3, 0, __th_2)
	__th_4 := xaBeWasmAccAppend(tgt, __th_3)
	__th_5 := xaObjWasmOp(82, __th_4)
	__th_6 := xaObjWasmIf(64, __th_5)
	__th_7 := xaBeWasmAccAppend(tgt, __th_6)
	__th_8 := xaObjWasmI64Const(1, __th_7)
	__th_9 := xaObjWasmCall(xaBeWasmFidx("rt_arena_unwind_to_depth", mc), __th_8)
	return xaObjWasmEnd(__th_9)
}

// Release FFI cleanup buffers down to the list head pushed by the reversed fragment tgt, calling rt_ffi_cleanup_unwind
// only when it differs from TC[70064].
func xaBeWasmUnwindFfiTo(tgt any, mc any, acc any) any {
	__th_1 := acc
	__th_2 := xaObjWasmI32Const(xaBeWasmTcFfiTop(), __th_1)
	__th_3 := xaObjWasmMem(41, 3, 0, __th_2)
	__th_4 := xaBeWasmAccAppend(tgt, __th_3)
	__th_5 := xaObjWasmOp(82, __th_4)
	__th_6 := xaObjWasmIf(64, __th_5)
	__th_7 := xaBeWasmAccAppend(tgt, __th_6)
	__th_8 := xaObjWasmCall(xaBeWasmFidx("rt_ffi_cleanup_unwind", mc), __th_7)
	return xaObjWasmEnd(__th_8)
}

// Store the i64 pushed by the reversed fragment tgt as the c-str scratch arena top (TC[70080]).
func xaBeWasmSetCstrTop(tgt any, acc any) any {
	__th_1 := acc
	__th_2 := xaObjWasmI32Const(xaBeWasmTcCstrTop(), __th_1)
	__th_3 := xaBeWasmAccAppend(tgt, __th_2)
	return xaObjWasmMem(55, 3, 0, __th_3)
}

// Body of rt_wasm_restore_state(ssp fp ad fc cs ir): reinstate the activation state an export-c wrapper or the entry
// point saved on entry, releasing the arenas and FFI buffers the activation left behind.
func xaBeWasmRestoreStateBody(mc any) any {
	__th_1 := nil
	__th_2 := xaObjWasmLocalGet(0, __th_1)
	__th_3 := xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_2)
	__th_4 := xaObjWasmLocalGet(1, __th_3)
	__th_5 := xaObjWasmGlobalSet(xaBeWasmGFp(), __th_4)
	__th_6 := xaBeWasmUnwindArenaTo(xaObjWasmLocalGet(2, nil), mc, __th_5)
	__th_7 := xaBeWasmUnwindFfiTo(xaObjWasmLocalGet(3, nil), mc, __th_6)
	__th_8 := xaBeWasmSetCstrTop(xaObjWasmLocalGet(4, nil), __th_7)
	__th_9 := xaObjWasmLocalGet(5, __th_8)
	return xaObjWasmGlobalSet(xaBeWasmGImpRec(), __th_9)
}

// Body of rt_wasm_host_return: pop the host import record at $imp_rec once the import returned, restoring the caller's
// $ssp, $fp and in-wasm flag and unwinding arena or FFI state a nested export left behind if the host caught its trap
// (the import result stays on the caller's operand stack). $fp is back on the caller's live frame before the unwind
// routines run (a collection they trigger walks that chain), and the record stays reserved until its fields are read.
func xaBeWasmHostReturnBody(mc any) any {
	rec := xaObjWasmLocalGet(0, nil)
	__th_1 := nil
	__th_2 := xaObjWasmGlobalGet(xaBeWasmGImpRec(), __th_1)
	__th_3 := xaObjWasmOp(167, __th_2)
	__th_4 := xaObjWasmLocalSet(0, __th_3)
	__th_5 := xaObjWasmLocalGet(0, __th_4)
	__th_6 := xaObjWasmOp(173, __th_5)
	__th_7 := xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_6)
	__th_8 := xaObjWasmLocalGet(0, __th_7)
	__th_9 := xaObjWasmMem(41, 3, 8, __th_8)
	__th_10 := xaObjWasmGlobalSet(xaBeWasmGFp(), __th_9)
	__th_11 := xaBeWasmUnwindArenaTo(xaObjWasmMem(41, 3, 16, rec), mc, __th_10)
	__th_12 := xaBeWasmUnwindFfiTo(xaObjWasmMem(41, 3, 24, rec), mc, __th_11)
	__th_13 := xaBeWasmSetCstrTop(xaObjWasmMem(41, 3, 32, rec), __th_12)
	__th_14 := xaObjWasmLocalGet(0, __th_13)
	__th_15 := xaObjWasmMem(41, 3, 40, __th_14)
	__th_16 := xaObjWasmOp(167, __th_15)
	__th_17 := xaObjWasmGlobalSet(xaBeWasmGAct(), __th_16)
	__th_18 := xaObjWasmLocalGet(0, __th_17)
	__th_19 := xaObjWasmMem(41, 3, 0, __th_18)
	__th_20 := xaObjWasmGlobalSet(xaBeWasmGImpRec(), __th_19)
	__th_21 := xaObjWasmLocalGet(0, __th_20)
	__th_22 := xaObjWasmOp(173, __th_21)
	__th_23 := xaObjWasmI64Const(xaBeWasmHostRecSize(), __th_22)
	__th_24 := xaObjWasmOp(124, __th_23)
	return xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_24)
}

// Body of rt_wasm_reset_state, run when a host entry finds the in-wasm flag still set (an uncatchable trap killed the
// previous activation): with no suspended host import return to the idle baseline, else roll back to the innermost
// import record, whose caller may still be live. Clears the flag.
func xaBeWasmResetStateBody(mc any) any {
	rec := xaObjWasmLocalGet(0, nil)
	zero := xaObjWasmI64Const(0, nil)
	__th_1 := nil
	__th_2 := xaObjWasmGlobalGet(xaBeWasmGImpRec(), __th_1)
	__th_3 := xaObjWasmOp(80, __th_2)
	__th_4 := xaObjWasmIf(64, __th_3)
	__th_5 := xaObjWasmI64Const(xaBeWasmShadowHi(), __th_4)
	__th_6 := xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_5)
	__th_7 := xaObjWasmI64Const(0, __th_6)
	__th_8 := xaObjWasmGlobalSet(xaBeWasmGFp(), __th_7)
	__th_9 := xaBeWasmUnwindArenaTo(zero, mc, __th_8)
	__th_10 := xaBeWasmUnwindFfiTo(zero, mc, __th_9)
	__th_11 := xaBeWasmSetCstrTop(zero, __th_10)
	__th_12 := xaObjWasmElse(__th_11)
	__th_13 := xaObjWasmGlobalGet(xaBeWasmGImpRec(), __th_12)
	__th_14 := xaObjWasmOp(167, __th_13)
	__th_15 := xaObjWasmLocalSet(0, __th_14)
	__th_16 := xaObjWasmLocalGet(0, __th_15)
	__th_17 := xaObjWasmOp(173, __th_16)
	__th_18 := xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_17)
	__th_19 := xaObjWasmLocalGet(0, __th_18)
	__th_20 := xaObjWasmMem(41, 3, 8, __th_19)
	__th_21 := xaObjWasmGlobalSet(xaBeWasmGFp(), __th_20)
	__th_22 := xaBeWasmUnwindArenaTo(xaObjWasmMem(41, 3, 16, rec), mc, __th_21)
	__th_23 := xaBeWasmUnwindFfiTo(xaObjWasmMem(41, 3, 24, rec), mc, __th_22)
	__th_24 := xaBeWasmSetCstrTop(xaObjWasmMem(41, 3, 32, rec), __th_23)
	__th_25 := xaObjWasmEnd(__th_24)
	__th_26 := xaObjWasmI32Const(0, __th_25)
	return xaObjWasmGlobalSet(xaBeWasmGAct(), __th_26)
}

// Root a variadic tail handoff before calling code that can allocate or enter another closure.
func xaBeWasmThunkVar(info any, rvt any, mc any, acc any) any {
	fx_2 := xaBeWasmGenFx(3, 1024)
	__th_1 := acc
	__th_2 := xaObjWasmLocalGet(1, __th_1)
	__th_3 := xaBeWasmAddr32("rt_wasm_tail_argv", 0, __th_2)
	__th_4 := xaObjWasmOp(70, __th_3)
	__th_5 := xaObjWasmIf(func() any { if (rvt == nil) { return 64 }; return rvt }(), __th_4)
	__th_6 := xaBeWasmPro(fx_2, mc, __th_5)
	__th_7 := xaObjWasmLocalGet(alGet(fx_2, "tsb"), __th_6)
	__th_8 := xaObjWasmLocalGet(1, __th_7)
	__th_9 := xaObjWasmLocalGet(2, __th_8)
	__th_10 := xaObjWasmI32Const(3, __th_9)
	__th_11 := xaObjWasmOp(116, __th_10)
	__th_12 := xaObjWasmMemoryCopy(__th_11)
	__th_13 := xaObjWasmLocalGet(2, __th_12)
	__th_14 := xaObjWasmOp(173, __th_13)
	__th_15 := xaObjWasmLocalGet(alGet(fx_2, "tsb"), __th_14)
	__th_16 := xaObjWasmOp(173, __th_15)
	__th_17 := xaObjWasmCall(nth(0, info), __th_16)
	__th_18 := xaBeWasmEpi(fx_2, __th_17)
	__th_19 := xaObjWasmElse(__th_18)
	__th_20 := xaObjWasmLocalGet(2, __th_19)
	__th_21 := xaObjWasmOp(173, __th_20)
	__th_22 := xaObjWasmLocalGet(1, __th_21)
	__th_23 := xaObjWasmOp(173, __th_22)
	__th_24 := xaObjWasmCall(nth(0, info), __th_23)
	return xaObjWasmEnd(__th_24)
}

// Build the closure-entry thunk (env i64, argv i32, argc i32) -> i64 for callable `nm`.
func xaBeWasmThunkBody(nm any, mc any) any {
	info := xaBeWasmFnInfo(nm, mc)
	ptys := nth(1, info)
	n := xaListLen(ptys)
	rvt := xaBeWasmInfoRvt(info)
	if alTruthy(xaBeWasmVariadicP(nm, mc)) {
		a := func() any {
			__th_1 := nil
			__th_2 := xaObjWasmLocalGet(0, __th_1)
			__th_3 := xaObjWasmGlobalSet(xaBeWasmGClo(), __th_2)
			return xaBeWasmThunkVar(info, rvt, mc, __th_3)
		}()
		return xaBeWasmThunkRet(rvt, a)
	} else {
		a0 := func() any {
			__th_1 := nil
			__th_2 := xaObjWasmLocalGet(2, __th_1)
			__th_3 := xaObjWasmI32Const(n, __th_2)
			__th_4 := xaObjWasmOp(71, __th_3)
			__th_5 := xaObjWasmIf(64, __th_4)
			__th_6 := xaObjWasmLocalGet(0, __th_5)
			__th_7 := xaObjWasmLocalGet(2, __th_6)
			__th_8 := xaObjWasmOp(173, __th_7)
			__th_9 := xaObjWasmCall(xaBeWasmFidx("rt_err_arity_clo", mc), __th_8)
			__th_10 := xaObjWasmUnreachable(__th_9)
			__th_11 := xaObjWasmEnd(__th_10)
			__th_12 := xaObjWasmLocalGet(0, __th_11)
			return xaObjWasmGlobalSet(xaBeWasmGClo(), __th_12)
		}()
		a1 := xaBeWasmThunkArgs(ptys, 0, a0)
		if ((!(rvt == nil)) && (rvt == 126)) {
			return xaObjWasmReturnCall(nth(0, info), a1)
		} else {
			return xaBeWasmThunkRet(rvt, xaObjWasmCall(nth(0, info), a1))
		}
	}
}

// Load thunk arguments argv[i] converted to the callee's parameter valtypes.
func xaBeWasmThunkArgs(ptys any, i any, acc any) any {
	if (ptys == nil) {
		return acc
	} else {
		return xaBeWasmThunkArgs(
			alTail(ptys),
			alWrap((i + 1)),
			xaBeWasmConv(
				126,
				xaBeWasmVt(alHead(ptys)),
				xaObjWasmMem(41, 3, alWrap((8 * i)), xaObjWasmLocalGet(1, acc)),
			),
		)
	}
}

// Convert a thunk callee's primary result to the uniform i64 result.
func xaBeWasmThunkRet(rvt any, acc any) any {
	if (rvt == nil) {
		__th_1 := acc
		__th_2 := xaObjWasmI32Const(1, __th_1)
		__th_3 := xaObjWasmGlobalSet(xaBeWasmGMvn(), __th_2)
		return xaObjWasmI64Const(7, __th_3)
	} else {
		return xaBeWasmConv(rvt, 126, acc)
	}
}

// The exchange starts at 4 MiB and grows from the linear-memory tail shared with mmap. The 256 MiB
// instance limit includes runtime/heap, static data, and headers. Hosts must refresh views after growth.
// Allocate contiguous, non-moving FFI blocks and return 0 if no range can satisfy a request.
func xaBeWasmRtFfiRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_wasm_ffi_take",
			[]any{
				[]any{alSym("h"), alSym("i64")},
				[]any{alSym("sz"), alSym("i64")},
				[]any{alSym("avail"), alSym("i64")},
				[]any{alSym("link"), alSym("i64")},
				[]any{alSym("next"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("u>"), alSym("avail"), alSym("sz")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("rem"), alSym("i64"), []any{alSym("+"), alSym("h"), alSym("sz")}}},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rem")}, 0, alSym("next")},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("rem")},
						8,
						[]any{alSym("-"), alSym("avail"), alSym("sz")},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("link")}, 0, alSym("rem")},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("link")}, 0, alSym("next")},
			},
			[]any{
				alSym("store"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), alSym("h")},
				8,
				[]any{alSym("or"), alSym("sz"), 1},
			},
			[]any{alSym("ret"), []any{alSym("+"), alSym("h"), 16}},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_ffi_grow",
			[]any{
				[]any{alSym("sz"), alSym("i64")},
				[]any{alSym("last"), alSym("i64")},
				[]any{alSym("last-link"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("head"), alSym("i64"), []any{alSym("sym-addr"), "rt_wasm_ffi_free_head"}},
					[]any{alSym("extent-cell"), alSym("i64"), []any{alSym("sym-addr"), "rt_wasm_ffi_extent"}},
					[]any{
						alSym("extent"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("extent-cell")}, 0},
					},
					[]any{
						alSym("end"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("extent")}, 8},
					},
					[]any{alSym("mm"), alSym("i64"), []any{alSym("sym-addr"), "rt_wasm_mm_brk"}},
					[]any{
						alSym("brk"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mm")}, 0},
					},
					[]any{alSym("h"), alSym("i64"), []any{alSym("+"), alSym("brk"), 16}},
					[]any{alSym("link"), alSym("i64"), alSym("last")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("brk"), alSym("end")},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("h"), alSym("brk")},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("last"), alSym("head")},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{
										alSym("+"),
										alSym("last"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("last")}, 8},
									},
									alSym("brk"),
								},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("h"), alSym("last")},
									[]any{alSym("set!"), alSym("link"), alSym("last-link")},
								},
							},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("need"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("+"), alSym("h"), alSym("sz"), 65535}, -65536},
						},
						[]any{
							alSym("top"),
							alSym("i64"),
							[]any{alSym("shl"), []any{alSym("call"), "rt_wasm_memory_size"}, 16},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("u>"), alSym("need"), alSym("top")},
						[]any{
							alSym("if"),
							[]any{
								alSym("<"),
								[]any{
									alSym("call"),
									"rt_wasm_memory_grow",
									[]any{alSym("shr"), []any{alSym("-"), alSym("need"), alSym("top")}, 16},
								},
								0,
							},
							[]any{alSym("ret"), 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("brk"), alSym("end")},
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("brk")}, 0, alSym("extent")},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("extent-cell")},
								0,
								alSym("brk"),
							},
							[]any{alSym("set!"), alSym("extent"), alSym("brk")},
						},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("extent")}, 8, alSym("need")},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("mm")}, 0, alSym("need")},
					[]any{
						alSym("ret"),
						[]any{
							alSym("call"),
							"rt_wasm_ffi_take",
							alSym("h"),
							alSym("sz"),
							[]any{alSym("-"), alSym("need"), alSym("h")},
							alSym("link"),
							0,
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_ffi_alloc",
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("<="), alSym("n"), 0}, []any{alSym("set!"), alSym("n"), 16}},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("sz"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("and"), []any{alSym("+"), alSym("n"), 15}, -16}, 16},
					},
					[]any{alSym("prev"), alSym("i64"), []any{alSym("sym-addr"), "rt_wasm_ffi_free_head"}},
					[]any{alSym("prev-link"), alSym("i64"), alSym("prev")},
					[]any{
						alSym("cur"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 0},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("!="), alSym("cur"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("csz"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
							},
							[]any{
								alSym("nxt"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("u>="), alSym("csz"), alSym("sz")},
							[]any{
								alSym("ret"),
								[]any{
									alSym("call"),
									"rt_wasm_ffi_take",
									alSym("cur"),
									alSym("sz"),
									alSym("csz"),
									alSym("prev"),
									alSym("nxt"),
								},
							},
						},
						[]any{alSym("set!"), alSym("prev-link"), alSym("prev")},
						[]any{alSym("set!"), alSym("prev"), alSym("cur")},
						[]any{alSym("set!"), alSym("cur"), alSym("nxt")},
					},
				},
				[]any{
					alSym("ret"),
					[]any{alSym("call"), "rt_wasm_ffi_grow", alSym("sz"), alSym("prev"), alSym("prev-link")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_wasm_ffi_free",
			[]any{[]any{alSym("p"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("base"), alSym("i64"), []any{alSym("sym-addr"), "rt_wasm_ffi_base"}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u<"), alSym("p"), []any{alSym("+"), alSym("base"), 32}},
						[]any{alSym("!="), []any{alSym("and"), alSym("p"), 15}, 0},
					},
					[]any{alSym("ret")},
				},
				[]any{alSym("if"), []any{alSym("<="), alSym("n"), 0}, []any{alSym("set!"), alSym("n"), 16}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("h"), alSym("i64"), []any{alSym("-"), alSym("p"), 16}},
						[]any{
							alSym("sz"),
							alSym("i64"),
							[]any{alSym("+"), []any{alSym("and"), []any{alSym("+"), alSym("n"), 15}, -16}, 16},
						},
						[]any{alSym("end"), alSym("i64"), []any{alSym("+"), alSym("h"), alSym("sz")}},
						[]any{
							alSym("extent"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_wasm_ffi_extent"}},
								0,
							},
						},
						[]any{alSym("head"), alSym("i64"), []any{alSym("sym-addr"), "rt_wasm_ffi_free_head"}},
						[]any{alSym("prev"), alSym("i64"), alSym("head")},
						[]any{
							alSym("cur"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("head")}, 0},
						},
						[]any{alSym("left-sz"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("extent"), 0},
							[]any{alSym("u<"), alSym("h"), []any{alSym("+"), alSym("extent"), 16}},
						},
						[]any{
							alSym("set!"),
							alSym("extent"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("extent")}, 0},
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("extent"), 0}, []any{alSym("ret")}},
					[]any{
						alSym("if"),
						[]any{
							alSym("u>"),
							alSym("end"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("extent")}, 8},
						},
						[]any{alSym("ret")},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("h")}, 8},
							[]any{alSym("or"), alSym("sz"), 1},
						},
						[]any{alSym("ret")},
					},
					[]any{
						alSym("while"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("cur"), 0},
							[]any{alSym("u<"), alSym("cur"), alSym("h")},
						},
						[]any{alSym("set!"), alSym("prev"), alSym("cur")},
						[]any{
							alSym("set!"),
							alSym("cur"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("cur"), 0},
							[]any{alSym("u>"), alSym("end"), alSym("cur")},
						},
						[]any{alSym("ret")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("prev"), alSym("head")},
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("left-sz"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 8},
							},
							[]any{
								alSym("if"),
								[]any{alSym("u>"), []any{alSym("+"), alSym("prev"), alSym("left-sz")}, alSym("h")},
								[]any{alSym("ret")},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("end"), alSym("cur")},
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("sz"),
								[]any{
									alSym("+"),
									alSym("sz"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cur")}, 8},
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
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("prev"), alSym("head")},
							[]any{alSym("=="), []any{alSym("+"), alSym("prev"), alSym("left-sz")}, alSym("h")},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("h")}, 8, 0},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("prev")},
								8,
								[]any{alSym("+"), alSym("left-sz"), alSym("sz")},
							},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 0, alSym("cur")},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("h")}, 8, alSym("sz")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("h")}, 0, alSym("cur")},
							[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("prev")}, 0, alSym("h")},
						},
					},
					[]any{alSym("ret")},
				},
			},
		},
	}
}

// A minimal framed function context for generated code with np params and n GC slots.
func xaBeWasmGenFx(np any, n any) any {
	__th_1 := map[any]any{}
	__th_2 := xaBeWasmMput("name", "__wasm_gen", __th_1)
	__th_3 := xaBeWasmMput("loc", map[any]any{}, __th_2)
	__th_4 := xaBeWasmMput("lvt", map[any]any{}, __th_3)
	__th_5 := xaBeWasmMput("ta", np, __th_4)
	__th_6 := xaBeWasmMput("tb", alWrap((np + 1)), __th_5)
	__th_7 := xaBeWasmMput("tc", alWrap((np + 2)), __th_6)
	__th_8 := xaBeWasmMput("tf", alWrap((np + 3)), __th_7)
	__th_9 := xaBeWasmMput("tf2", alWrap((np + 4)), __th_8)
	__th_10 := xaBeWasmMput("tg", alWrap((np + 5)), __th_9)
	__th_11 := xaBeWasmMput("tg2", alWrap((np + 6)), __th_10)
	__th_12 := xaBeWasmMput("ti", alWrap((np + 7)), __th_11)
	__th_13 := xaBeWasmMput("ti2", alWrap((np + 8)), __th_12)
	__th_14 := xaBeWasmMput("tpc", alWrap((np + 9)), __th_13)
	__th_15 := xaBeWasmMput("tsb", alWrap((np + 10)), __th_14)
	__th_16 := xaBeWasmMput("tlow", alWrap((np + 11)), __th_15)
	__th_17 := xaBeWasmMput("tprev", alWrap((np + 12)), __th_16)
	__th_18 := xaBeWasmMput("slots", map[any]any{}, __th_17)
	__th_19 := xaBeWasmMput("K", n, __th_18)
	__th_20 := xaBeWasmMput("S", 0, __th_19)
	__th_21 := xaBeWasmMput("N", n, __th_20)
	__th_22 := xaBeWasmMput("R", 0, __th_21)
	__th_23 := xaBeWasmMput("framed", true, __th_22)
	return xaBeWasmMput("res", nil, __th_23)
}

// Local valtypes of a generated function context (the 13 standard temps).
func xaBeWasmGenLocals() any {
	return []any{126, 126, 126, 124, 124, 125, 125, 127, 127, 127, 127, 127, 126}
}

// Push frame slot k's value.
func xaBeWasmSlotGet(k any, fx_2 any, acc any) any {
	return xaObjWasmMem(41, 3, alWrap((8 * k)), xaObjWasmLocalGet(alGet(fx_2, "tsb"), acc))
}

// Store the i64 produced by `push-rev` (a reversed fragment) into frame slot k.
func xaBeWasmSlotPut(k any, pushRev any, fx_2 any, acc any) any {
	return xaObjWasmMem(
		55,
		3,
		alWrap((8 * k)),
		xaBeWasmAccAppend(pushRev, xaObjWasmLocalGet(alGet(fx_2, "tsb"), acc)),
	)
}

// Pre-intern every symbol, BigInt and string a quoted literal mentions (so startup init sees final tables).
func xaBeWasmQIntern(qv any, mc any) any {
	if (qv == nil) {
		return mc
	} else if symbolp(qv) {
		if alEqual(stringDowncase(alStr(qv)), "t") {
			return mc
		} else {
			return alPut(mc, "cmod", alTail(xaCmodInternSym(stringDowncase(alStr(qv)), alGet(mc, "cmod"))))
		}
	} else if (numberp(qv) && (!f64p(qv)) && (!alTruthy(xaBeA64FixnumFits(qv)))) {
		return alPut(mc, "cmod", alTail(xaCmodInternBig(numberToString(qv), alGet(mc, "cmod"))))
	} else if pairp(qv) {
		return xaBeWasmQInternList(qv, mc)
	} else {
		return mc
	}
}

// Pre-intern each element of a quoted list spine (and its dotted tail).
func xaBeWasmQInternList(xs any, mc any) any {
	if (xs == nil) {
		return mc
	} else if pairp(xs) {
		return xaBeWasmQInternList(alTail(xs), xaBeWasmQIntern(alHead(xs), mc))
	} else {
		return xaBeWasmQIntern(xs, mc)
	}
}

// Pre-intern all quotes of the cmod.
func xaBeWasmQInternAll(quos any, mc any) any {
	if (quos == nil) {
		return mc
	} else {
		return xaBeWasmQInternAll(alTail(quos), xaBeWasmQIntern(alTail(alHead(quos)), mc))
	}
}

// Schedule reversed list elements without consuming one shadow slot per spine node.
func xaBeWasmQPairs(elems any, d any, tasks any) any {
	if (elems == nil) {
		return tasks
	} else {
		return xaBeWasmQPairs(
			alTail(elems),
			d,
			alCons([]any{alSym("visit"), alWrap((d + 1)), alHead(elems)}, alCons([]any{alSym("pair"), d, nil}, tasks)),
		)
	}
}

// Schedule vector elements into consecutive, GC-visible shadow slots.
func xaBeWasmQVector(rev any, k any, tasks any) any {
	if (rev == nil) {
		return tasks
	} else {
		return xaBeWasmQVector(
			alTail(rev),
			alWrap((k - 1)),
			alCons([]any{alSym("visit"), k, alHead(rev)}, tasks),
		)
	}
}

// Emit an atomic quote value; compound values are handled by the worklist.
func xaBeWasmQAtom(qv any, mc any) any {
	if (qv == nil) {
		return alCons(xaObjWasmI64Const(7, nil), mc)
	} else if stringp(qv) {
		return xaBeWasmStrConst(qv, mc, nil)
	} else if symbolp(qv) {
		return xaBeWasmSymConst(alStr(qv), mc, nil)
	} else if f64p(qv) {
		return xaBeWasmStaticF64Box(xaBeA64F64ToBits(qv), mc, nil)
	} else if numberp(qv) {
		return xaBeWasmIntVal(qv, mc, nil)
	} else {
		panic(alCat("unsupported on wasm32: quoted literal ", formatSexp(qv)))
	}
}

// Construct quote objects in postorder, leaving every intermediate rooted across calls.
func xaBeWasmQWork(tasks any, fx_2 any, mc any, acc any) any {
	if (tasks == nil) {
		return alCons(acc, mc)
	} else {
		op := nth(0, alHead(tasks))
		d := nth(1, alHead(tasks))
		rest := alTail(tasks)
		qv := nth(2, alHead(tasks))
		if alEq(op, alSym("pair")) {
			call := func() any {
				__th_1 := nil
				__th_2 := xaBeWasmSlotGet(alWrap((d + 1)), fx_2, __th_1)
				__th_3 := xaBeWasmSlotGet(d, fx_2, __th_2)
				return xaObjWasmCall(xaBeWasmFidx("rt_b_cons", mc), __th_3)
			}()
			return xaBeWasmQWork(rest, fx_2, mc, xaBeWasmSlotPut(d, call, fx_2, acc))
		} else if alEq(op, alSym("map")) {
			call := xaObjWasmCall(
				xaBeWasmFidx("rt_b_map_from_pairs", mc),
				xaBeWasmSlotGet(alWrap((d + 1)), fx_2, nil),
			)
			return xaBeWasmQWork(rest, fx_2, mc, xaBeWasmSlotPut(d, call, fx_2, acc))
		} else if alEq(op, alSym("vec")) {
			call := func() any {
				__th_1 := nil
				__th_2 := xaObjWasmI64Const(qv, __th_1)
				__th_3 := xaObjWasmLocalGet(alGet(fx_2, "tsb"), __th_2)
				__th_4 := xaObjWasmI32Const(alWrap((8 * alWrap((d + 1)))), __th_3)
				__th_5 := xaObjWasmOp(106, __th_4)
				__th_6 := xaObjWasmOp(173, __th_5)
				return xaObjWasmCall(xaBeWasmFidx("rt_b_vec", mc), __th_6)
			}()
			return xaBeWasmQWork(rest, fx_2, mc, xaBeWasmSlotPut(d, call, fx_2, acc))
		} else if (d >= alGet(fx_2, "N")) {
			panic("unsupported on wasm32: quoted literal exceeds startup shadow slots")
		} else if (pairp(qv) && alEq(alHead(qv), alSym("__xa_vec_lit"))) {
			n := xaListLen(alTail(qv))
			if (alWrap((d + n)) >= alGet(fx_2, "N")) {
				panic("unsupported on wasm32: quoted vector exceeds startup shadow slots")
			} else {
				return xaBeWasmQWork(
					xaBeWasmQVector(reverse(alTail(qv)), alWrap((d + n)), alCons([]any{alSym("vec"), d, n}, rest)),
					fx_2,
					mc,
					acc,
				)
			}
		} else if (pairp(qv) && alEq(alHead(qv), alSym("__xa_map_lit"))) {
			return xaBeWasmQWork(
				alCons([]any{alSym("visit"), alWrap((d + 1)), alTail(qv)}, alCons([]any{alSym("map"), d, nil}, rest)),
				fx_2,
				mc,
				acc,
			)
		} else if pairp(qv) {
			sp := xaQpairSplit(qv, nil)
			return xaBeWasmQWork(
				alCons([]any{alSym("visit"), d, alTail(sp)}, xaBeWasmQPairs(reverse(alHead(sp)), d, rest)),
				fx_2,
				mc,
				acc,
			)
		} else {
			r := xaBeWasmQAtom(qv, mc)
			return xaBeWasmQWork(rest, fx_2, alTail(r), xaBeWasmSlotPut(d, alHead(r), fx_2, acc))
		}
	}
}

// Build a quoted value into one slot, using higher slots as rooted scratch.
func xaBeWasmQbuild(qv any, d any, fx_2 any, mc any, acc any) any {
	return xaBeWasmQWork([]any{[]any{alSym("visit"), d, qv}}, fx_2, mc, acc)
}

// Emit symbol interning for every module symbol (xsym_N = rt_intern_buf(xsymn_N, len)).
func xaBeWasmInitSyms(symord any, mc any, acc any) any {
	if (symord == nil) {
		return acc
	} else {
		ent := alHead(symord)
		cm := alGet(mc, "cmod")
		slbl := xaObjSym("xsym_", alHead(ent), cm)
		nlbl := xaObjSym("xsymn_", alHead(ent), cm)
		return xaBeWasmInitSyms(
			alTail(symord),
			mc,
			func() any {
				__th_1 := acc
				__th_2 := xaBeWasmAddr32(slbl, 0, __th_1)
				__th_3 := xaBeWasmAddr64(nlbl, 0, __th_2)
				__th_4 := xaObjWasmI64Const(alLen(alTail(ent)), __th_3)
				__th_5 := xaObjWasmCall(xaBeWasmFidx("rt_intern_buf", mc), __th_4)
				return xaObjWasmMem(55, 3, 0, __th_5)
			}(),
		)
	}
}

// Emit BigInt literal parsing (xbig_N = rt_cstr_to_num(xbign_N, len)).
func xaBeWasmInitBigs(bigord any, mc any, acc any) any {
	if (bigord == nil) {
		return acc
	} else {
		ent := alHead(bigord)
		cm := alGet(mc, "cmod")
		blbl := xaObjSym("xbig_", alHead(ent), cm)
		nlbl := xaObjSym("xbign_", alHead(ent), cm)
		return xaBeWasmInitBigs(
			alTail(bigord),
			mc,
			func() any {
				__th_1 := acc
				__th_2 := xaBeWasmAddr32(blbl, 0, __th_1)
				__th_3 := xaBeWasmAddr64(nlbl, 0, __th_2)
				__th_4 := xaObjWasmI64Const(alLen(alTail(ent)), __th_3)
				__th_5 := xaObjWasmCall(xaBeWasmFidx("rt_cstr_to_num", mc), __th_4)
				return xaObjWasmMem(55, 3, 0, __th_5)
			}(),
		)
	}
}

// Emit construction of every quoted aggregate into its xq_N slot.
func xaBeWasmInitQuotes(quos any, fx_2 any, mc any, acc any) any {
	if (quos == nil) {
		return alCons(acc, mc)
	} else {
		ent := alHead(quos)
		r := xaBeWasmQbuild(alTail(ent), 0, fx_2, mc, acc)
		lbl := xaObjSym("xq_", alHead(ent), alGet(alTail(r), "cmod"))
		a1 := func() any {
			__th_1 := alHead(r)
			__th_2 := xaBeWasmAddr32(lbl, 0, __th_1)
			__th_3 := xaBeWasmSlotGet(0, fx_2, __th_2)
			return xaObjWasmMem(55, 3, 0, __th_3)
		}()
		return xaBeWasmInitQuotes(alTail(quos), fx_2, alTail(r), a1)
	}
}

// Generate xa_init_program: symbols, BigInts, quotes, then top-level forms. Returns (record . mc).
func xaBeWasmGenInitProgram(topFn any, mc0 any) any {
	mc := xaBeWasmQInternAll(xaCmodXcmquos(alGet(mc0, "cmod")), mc0)
	cm := alGet(mc, "cmod")
	fx_2 := xaBeWasmGenFx(0, 256)
	a0 := xaBeWasmPro(fx_2, mc, nil)
	a1 := xaBeWasmInitSyms(reverse(xaCmodXcmsymord(cm)), mc, a0)
	a2 := xaBeWasmInitBigs(reverse(xaCmodXcmbigord(cm)), mc, a1)
	r3 := xaBeWasmInitQuotes(reverse(xaCmodXcmquos(cm)), fx_2, mc, a2)
	mc3 := alTail(r3)
	hasTop := ((!(xaCmodXcmtops(alGet(mc3, "cmod")) == nil)) && (!(xaBeWasmFnInfo(topFn, mc3) == nil)))
	a4 := func() any {
		if alTruthy(hasTop) {
			a := xaObjWasmCall(xaBeWasmFidx(topFn, mc3), alHead(r3))
			if (xaBeWasmInfoRvt(xaBeWasmFnInfo(topFn, mc3)) == nil) {
				return a
			} else {
				return xaObjWasmDrop(a)
			}
		} else {
			return alHead(r3)
		}
	}()
	a5 := xaBeWasmEpi(fx_2, a4)
	return alCons([]any{"xa_init_program", nil, nil, xaBeWasmGenLocals(), a5}, mc3)
}

// Generate the one-time runtime initializer (TC, shadow stack, heap via rt_init_main_tc with the --gc-size nursery
// recorded in mc, program init).
func xaBeWasmGenRtInit(mc any) any {
	tc := xaBeWasmTcBase()
	a := func() any {
		__th_1 := nil
		__th_2 := xaObjWasmGlobalGet(xaBeWasmGInited(), __th_1)
		__th_3 := xaObjWasmI32Const(2, __th_2)
		__th_4 := xaObjWasmOp(70, __th_3)
		__th_5 := xaObjWasmIf(64, __th_4)
		__th_6 := xaObjWasmReturn(__th_5)
		__th_7 := xaObjWasmEnd(__th_6)
		__th_8 := xaObjWasmGlobalGet(xaBeWasmGInited(), __th_7)
		__th_9 := xaObjWasmIf(64, __th_8)
		__th_10 := xaObjWasmThrow(xaBeWasmExitTag(), __th_9)
		__th_11 := xaObjWasmEnd(__th_10)
		__th_12 := xaObjWasmI32Const(1, __th_11)
		__th_13 := xaObjWasmGlobalSet(xaBeWasmGInited(), __th_12)
		__th_14 := xaObjWasmTry(64, __th_13)
		__th_15 := xaObjWasmI32Const(tc, __th_14)
		__th_16 := xaObjWasmI64Const(tc, __th_15)
		__th_17 := xaObjWasmMem(55, 3, 0, __th_16)
		__th_18 := xaObjWasmI32Const((tc + 504), __th_17)
		__th_19 := xaObjWasmI64Const(266240, __th_18)
		__th_20 := xaObjWasmMem(55, 3, 0, __th_19)
		__th_21 := xaBeWasmAddr32("rt_wasm_mm_brk", 0, __th_20)
		__th_22 := xaBeWasmAddr64("rt_wasm_mmap_base", 0, __th_21)
		__th_23 := xaObjWasmMem(55, 3, 0, __th_22)
		__th_24 := xaBeWasmAddr32("rt_wasm_ffi_extent", 0, __th_23)
		__th_25 := xaBeWasmAddr64("rt_wasm_ffi_base", 0, __th_24)
		__th_26 := xaObjWasmMem(55, 3, 0, __th_25)
		__th_27 := xaBeWasmAddr32("rt_wasm_ffi_base", 0, __th_26)
		__th_28 := xaBeWasmAddr64("rt_wasm_ffi_limit", 0, __th_27)
		__th_29 := xaObjWasmMem(55, 3, 8, __th_28)
		__th_30 := xaBeWasmAddr32("rt_wasm_ffi_free_head", 0, __th_29)
		__th_31 := xaBeWasmAddr64("rt_wasm_ffi_base", 16, __th_30)
		__th_32 := xaObjWasmMem(55, 3, 0, __th_31)
		__th_33 := xaBeWasmAddr32("rt_wasm_ffi_base", 16, __th_32)
		__th_34 := xaObjWasmI64Const((xaBeWasmFfiSize() - 16), __th_33)
		__th_35 := xaObjWasmMem(55, 3, 8, __th_34)
		__th_36 := xaObjWasmI64Const(xaBeWasmShadowHi(), __th_35)
		__th_37 := xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_36)
		__th_38 := xaObjWasmI64Const(0, __th_37)
		__th_39 := xaObjWasmGlobalSet(xaBeWasmGFp(), __th_38)
		__th_40 := xaObjWasmI64Const(0, __th_39)
		__th_41 := xaObjWasmI64Const(0, __th_40)
		__th_42 := xaObjWasmI64Const(xaBeWasmMg(mc, "nursery"), __th_41)
		__th_43 := xaObjWasmCall(xaBeWasmFidx("rt_init_main_tc", mc), __th_42)
		__th_44 := xaObjWasmCall(xaBeWasmFidx("xa_init_program", mc), __th_43)
		__th_45 := xaObjWasmI32Const(2, __th_44)
		__th_46 := xaObjWasmGlobalSet(xaBeWasmGInited(), __th_45)
		__th_47 := xaObjWasmCatchAll(__th_46)
		__th_48 := xaObjWasmI32Const(-1, __th_47)
		__th_49 := xaObjWasmGlobalSet(xaBeWasmGInited(), __th_48)
		__th_50 := xaObjWasmRethrow(0, __th_49)
		return xaObjWasmEnd(__th_50)
	}()
	return []any{"__wasm_rt_init", nil, nil, nil, a}
}

// Enter wasm from the host: when the in-wasm flag is still set, an uncatchable trap killed the previous activation, so
// rt_wasm_reset_state recovers its shadow stack, arenas and FFI buffers first; then mark wasm code as running.
func xaBeWasmEnter(mc any, acc any) any {
	__th_1 := acc
	__th_2 := xaObjWasmGlobalGet(xaBeWasmGAct(), __th_1)
	__th_3 := xaObjWasmIf(64, __th_2)
	__th_4 := xaObjWasmCall(xaBeWasmFidx("rt_wasm_reset_state", mc), __th_3)
	__th_5 := xaObjWasmEnd(__th_4)
	__th_6 := xaObjWasmI32Const(1, __th_5)
	return xaObjWasmGlobalSet(xaBeWasmGAct(), __th_6)
}

// Leave wasm for the host: clear the in-wasm flag.
func xaBeWasmLeave(acc any) any {
	return xaObjWasmGlobalSet(xaBeWasmGAct(), xaObjWasmI32Const(0, acc))
}

// Save the activation state into six i64 locals from sv: $ssp, $fp, the with-arena depth, the FFI cleanup list head,
// the c-str scratch top and the host import record ($imp_rec).
func xaBeWasmSaveState(sv any, acc any) any {
	__th_1 := acc
	__th_2 := xaObjWasmGlobalGet(xaBeWasmGSsp(), __th_1)
	__th_3 := xaObjWasmLocalSet(sv, __th_2)
	__th_4 := xaObjWasmGlobalGet(xaBeWasmGFp(), __th_3)
	__th_5 := xaObjWasmLocalSet(alWrap((sv + 1)), __th_4)
	__th_6 := xaObjWasmI32Const(xaBeWasmTcArenaDepth(), __th_5)
	__th_7 := xaObjWasmMem(41, 3, 0, __th_6)
	__th_8 := xaObjWasmLocalSet(alWrap((sv + 2)), __th_7)
	__th_9 := xaObjWasmI32Const(xaBeWasmTcFfiTop(), __th_8)
	__th_10 := xaObjWasmMem(41, 3, 0, __th_9)
	__th_11 := xaObjWasmLocalSet(alWrap((sv + 3)), __th_10)
	__th_12 := xaObjWasmI32Const(xaBeWasmTcCstrTop(), __th_11)
	__th_13 := xaObjWasmMem(41, 3, 0, __th_12)
	__th_14 := xaObjWasmLocalSet(alWrap((sv + 4)), __th_13)
	__th_15 := xaObjWasmGlobalGet(xaBeWasmGImpRec(), __th_14)
	return xaObjWasmLocalSet(alWrap((sv + 5)), __th_15)
}

// Restore the state xa-be-wasm-save-state stored at sv (stack-neutral, so a pending result stays on the stack).
func xaBeWasmRestoreState(sv any, mc any, acc any) any {
	__th_1 := acc
	__th_2 := xaObjWasmLocalGet(sv, __th_1)
	__th_3 := xaObjWasmLocalGet(alWrap((sv + 1)), __th_2)
	__th_4 := xaObjWasmLocalGet(alWrap((sv + 2)), __th_3)
	__th_5 := xaObjWasmLocalGet(alWrap((sv + 3)), __th_4)
	__th_6 := xaObjWasmLocalGet(alWrap((sv + 4)), __th_5)
	__th_7 := xaObjWasmLocalGet(alWrap((sv + 5)), __th_6)
	return xaObjWasmCall(xaBeWasmFidx("rt_wasm_restore_state", mc), __th_7)
}

// Wasm valtypes of the six saved-state locals of an export-c wrapper or the entry point.
func xaBeWasmStateLocals() any {
	return []any{126, 126, 126, 126, 126, 126}
}

// Generate the standalone entry: init + entry function, exit code from a fixnum result, exit-tag catch. Like an
// export-c wrapper it follows the activation protocol, so exports called later start from clean state even after
// the program exited through the exit tag, a host exception (catch_all) or an uncatchable trap.
func xaBeWasmGenMain(entry any, mc any) any {
	scr := xaBeWasmScratch()
	wasi := alGet(mc, "wasi")
	sv := func() any { if alTruthy(wasi) { return 2 }; return 1 }()
	einfo := func() any { if (entry == nil) { return nil }; return xaBeWasmFnInfo(entry, mc) }()
	_ = func() any { if (pairp(einfo) && pairp(nth(1, einfo))) { return func() any { panic(alCat("unsupported on wasm32: entry function requires arguments: ", entry)) }() }; return true }()
	callEntry := func() any {
		if (einfo == nil) {
			return xaObjWasmI64Const(7, nil)
		} else if (xaBeWasmInfoRvt(einfo) == nil) {
			return xaObjWasmI64Const(7, xaObjWasmCall(nth(0, einfo), nil))
		} else {
			return xaBeWasmConv(xaBeWasmInfoRvt(einfo), 126, xaObjWasmCall(nth(0, einfo), nil))
		}
	}()
	a0 := func() any {
		__th_1 := nil
		__th_2 := xaBeWasmEnter(mc, __th_1)
		__th_3 := xaBeWasmSaveState(sv, __th_2)
		__th_4 := xaObjWasmTry(127, __th_3)
		__th_5 := xaObjWasmCall(xaBeWasmFidx("__wasm_rt_init", mc), __th_4)
		__th_6 := xaBeWasmAccAppend(callEntry, __th_5)
		__th_7 := xaObjWasmLocalTee(0, __th_6)
		__th_8 := xaObjWasmI64Const(7, __th_7)
		__th_9 := xaObjWasmOp(131, __th_8)
		__th_10 := xaObjWasmOp(80, __th_9)
		__th_11 := xaObjWasmIf(127, __th_10)
		__th_12 := xaObjWasmLocalGet(0, __th_11)
		__th_13 := xaObjWasmI64Const(3, __th_12)
		__th_14 := xaObjWasmOp(135, __th_13)
		__th_15 := xaObjWasmOp(167, __th_14)
		__th_16 := xaObjWasmElse(__th_15)
		__th_17 := xaObjWasmI32Const(0, __th_16)
		__th_18 := xaObjWasmEnd(__th_17)
		__th_19 := xaObjWasmCatch(xaBeWasmExitTag(), __th_18)
		__th_20 := xaObjWasmI32Const((scr + 8), __th_19)
		__th_21 := xaObjWasmMem(40, 2, 0, __th_20)
		__th_22 := xaObjWasmCatchAll(__th_21)
		__th_23 := xaBeWasmRestoreState(sv, mc, __th_22)
		__th_24 := xaBeWasmLeave(__th_23)
		__th_25 := xaObjWasmRethrow(0, __th_24)
		__th_26 := xaObjWasmEnd(__th_25)
		__th_27 := xaBeWasmRestoreState(sv, mc, __th_26)
		return xaBeWasmLeave(__th_27)
	}()
	if alTruthy(wasi) {
		return []any{
			"_start",
			nil,
			nil,
			xaAppendFast([]any{126, 127}, xaBeWasmStateLocals()),
			func() any {
				__th_1 := a0
				__th_2 := xaObjWasmLocalTee(1, __th_1)
				__th_3 := xaObjWasmIf(64, __th_2)
				__th_4 := xaObjWasmLocalGet(1, __th_3)
				__th_5 := xaObjWasmCall(xaBeWasmFidx("wasi_proc_exit", mc), __th_4)
				return xaObjWasmEnd(__th_5)
			}(),
		}
	} else {
		return []any{"main", nil, []any{127}, alCons(126, xaBeWasmStateLocals()), a0}
	}
}

// Runtime routine converting an FFI parameter of type ty (wasm valtype already on stack) into a val; a bool keeps only
// its C ABI low byte (as the native movzbq / ldrb loads do), so dirty upper bits never read as true.
func xaBeWasmFfiIn(ty any, mc any, acc any) any {
	s := alStr(ty)
	if (alEqual(s, "i64") || alEqual(s, "int")) {
		return xaObjWasmCall(xaBeWasmFidx("rt_ffi_i64_to_val", mc), acc)
	} else if alEqual(s, "u64") {
		return xaObjWasmCall(xaBeWasmFidx("rt_ffi_u64_to_val", mc), acc)
	} else if alEqual(s, "i32") {
		return xaObjWasmCall(xaBeWasmFidx("rt_ffi_i64_to_val", mc), alCons(172, acc))
	} else if (alEqual(s, "u32") || alEqual(s, "c-ptr")) {
		return xaObjWasmCall(xaBeWasmFidx("rt_ffi_u64_to_val", mc), alCons(173, acc))
	} else if alEqual(s, "bool") {
		__th_1 := acc
		__th_2 := xaObjWasmI32Const(255, __th_1)
		__th_3 := alCons(113, __th_2)
		__th_4 := alCons(173, __th_3)
		return xaObjWasmCall(xaBeWasmFidx("rt_ffi_bool_to_val", mc), __th_4)
	} else if alEqual(s, "f64") {
		return xaObjWasmCall(xaBeWasmFidx("rt_ffi_box_f64", mc), acc)
	} else if alEqual(s, "f32") {
		return xaObjWasmCall(xaBeWasmFidx("rt_ffi_box_f64", mc), alCons(187, acc))
	} else if alEqual(s, "c-str") {
		return xaObjWasmCall(xaBeWasmFidx("rt_ffi_cstr_to_val", mc), alCons(173, acc))
	} else {
		panic(alCat("unsupported on wasm32: export-c parameter type ", s))
	}
}

// Convert the val on the stack to an FFI result of type ty (wasm valtype), or drop for void.
func xaBeWasmFfiOut(ty any, mc any, acc any) any {
	s := alStr(ty)
	if (alEqual(s, "i64") || alEqual(s, "int")) {
		return xaObjWasmCall(xaBeWasmFidx("rt_ffi_val_to_i64", mc), acc)
	} else if alEqual(s, "u64") {
		return xaObjWasmCall(xaBeWasmFidx("rt_ffi_val_to_u64", mc), acc)
	} else if alEqual(s, "i32") {
		return alCons(167, xaObjWasmCall(xaBeWasmFidx("rt_ffi_val_to_i32", mc), acc))
	} else if alEqual(s, "u32") {
		return alCons(167, xaObjWasmCall(xaBeWasmFidx("rt_ffi_val_to_u32", mc), acc))
	} else if alEqual(s, "c-ptr") {
		return alCons(167, xaObjWasmCall(xaBeWasmFidx("rt_ffi_val_to_u32", mc), acc))
	} else if alEqual(s, "bool") {
		return alCons(167, xaObjWasmCall(xaBeWasmFidx("rt_ffi_val_to_bool", mc), acc))
	} else if alEqual(s, "f64") {
		return xaObjWasmCall(xaBeWasmFidx("rt_ffi_val_to_f64", mc), acc)
	} else if alEqual(s, "f32") {
		return xaObjWasmCall(xaBeWasmFidx("rt_ffi_val_to_f32", mc), acc)
	} else if alEqual(s, "void") {
		return xaObjWasmDrop(acc)
	} else if alEqual(s, "c-str") {
		panic("unsupported on wasm32: export-c returning c-str (moving-heap pointers never cross wasm exports)")
	} else {
		panic(alCat("unsupported on wasm32: export-c result type ", s))
	}
}

// Zero/sentinel value of an FFI result valtype for error returns.
func xaBeWasmFfiZero(ty any, acc any) any {
	vt := xaBeWasmFfiVt(ty)
	s := alStr(ty)
	if alEqual(s, "void") {
		return acc
	} else if (vt == 126) {
		return xaObjWasmI64Const(0, acc)
	} else if (vt == 124) {
		return xaObjWasmF64ConstBits(0, acc)
	} else if (vt == 125) {
		return xaObjWasmF32ConstBits(0, acc)
	} else {
		return xaObjWasmI32Const(0, acc)
	}
}

// Convert each export parameter into a val stored in frame slot i.
func xaBeWasmExpParams(ps any, i any, fx_2 any, mc any, acc any) any {
	if (ps == nil) {
		return acc
	} else {
		return xaBeWasmExpParams(
			alTail(ps),
			alWrap((i + 1)),
			fx_2,
			mc,
			xaBeWasmSlotPut(i, xaBeWasmFfiIn(alTail(alHead(ps)), mc, xaObjWasmLocalGet(i, nil)), fx_2, acc),
		)
	}
}

// Push frame slots 0..n-1.
func xaBeWasmPushSlots(i any, n any, fx_2 any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaBeWasmPushSlots(alWrap((i + 1)), n, fx_2, xaBeWasmSlotGet(i, fx_2, acc))
	}
}

// Generate one export-c wrapper: recover from a trapped previous activation, init, marshal params into GC slots, call,
// marshal the result. Every exit (return, the exit tag of an Alien error, or a host exception through catch_all)
// restores the entry shadow stack, arena depth, FFI cleanup list and c-str scratch top, so a failed call leaks nothing.
func xaBeWasmGenExport(d any, mc any) any {
	csym := xaFfiExpCSym(d)
	afn := xaFfiExpAlienFn(d)
	ps := xaFfiExpParams(d)
	ret := xaFfiExpRet(d)
	np := xaListLen(ps)
	pvts := xaBeWasmFfiPvts(ps, nil)
	rvt := func() any { if alEqual(alStr(ret), "void") { return nil }; return xaBeWasmFfiVt(ret) }()
	info := xaBeWasmFnInfo(afn, mc)
	_ = func() any { if (info == nil) { return func() any { panic(alCat("xa-be-wasm: export-c target not found: ", alStr(afn))) }() }; return true }()
	fx_2 := xaBeWasmGenFx(np, func() any { if (np > 0) { return np }; return 1 }())
	sv := alWrap((np + 13))
	bt := func() any { if (rvt == nil) { return 64 }; return rvt }()
	call := func() any {
		a := xaObjWasmCall(nth(0, info), xaBeWasmPushSlots(0, np, fx_2, nil))
		if (xaBeWasmInfoRvt(info) == nil) {
			return xaObjWasmI64Const(7, a)
		} else {
			return xaBeWasmConv(xaBeWasmInfoRvt(info), 126, a)
		}
	}()
	a0 := func() any {
		__th_1 := nil
		__th_2 := xaBeWasmEnter(mc, __th_1)
		__th_3 := xaBeWasmSaveState(sv, __th_2)
		__th_4 := xaObjWasmTry(bt, __th_3)
		__th_5 := xaObjWasmCall(xaBeWasmFidx("__wasm_rt_init", mc), __th_4)
		__th_6 := xaObjWasmI32Const((xaBeWasmScratch() + 24), __th_5)
		__th_7 := xaObjWasmI32Const(0, __th_6)
		__th_8 := xaObjWasmMem(54, 2, 0, __th_7)
		__th_9 := xaObjWasmI32Const(xaBeWasmLasterr(), __th_8)
		__th_10 := xaObjWasmI32Const(0, __th_9)
		__th_11 := xaObjWasmMem(58, 0, 0, __th_10)
		__th_12 := xaBeWasmPro(fx_2, mc, __th_11)
		__th_13 := xaBeWasmExpParams(ps, 0, fx_2, mc, __th_12)
		__th_14 := xaBeWasmAccAppend(call, __th_13)
		__th_15 := xaBeWasmFfiOut(ret, mc, __th_14)
		__th_16 := xaObjWasmCatch(xaBeWasmExitTag(), __th_15)
		__th_17 := xaBeWasmFfiZero(ret, __th_16)
		__th_18 := xaObjWasmCatchAll(__th_17)
		__th_19 := xaBeWasmRestoreState(sv, mc, __th_18)
		__th_20 := xaBeWasmLeave(__th_19)
		__th_21 := xaObjWasmRethrow(0, __th_20)
		__th_22 := xaObjWasmEnd(__th_21)
		__th_23 := xaBeWasmRestoreState(sv, mc, __th_22)
		return xaBeWasmLeave(__th_23)
	}()
	return []any{
		csym,
		pvts,
		func() any { if (rvt == nil) { return nil }; return []any{rvt} }(),
		xaAppendFast(xaBeWasmGenLocals(), xaBeWasmStateLocals()),
		a0,
	}
}

// Wasm valtypes of FFI parameters.
func xaBeWasmFfiPvts(ps any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		return xaBeWasmFfiPvts(alTail(ps), alCons(xaBeWasmFfiVt(alTail(alHead(ps))), acc))
	}
}

// Wrap a host helper body under the activation protocol of export-c wrappers: recover a trapped previous activation,
// save the state into the six locals from sv, run the reversed fragment body (leaving a bt-typed value) inside try,
// yield the reversed fragment dflt on the exit tag, and restore the state on every exit.
func xaBeWasmHelperGuard(sv any, bt any, body any, dflt any, mc any) any {
	__th_1 := nil
	__th_2 := xaBeWasmEnter(mc, __th_1)
	__th_3 := xaBeWasmSaveState(sv, __th_2)
	__th_4 := xaObjWasmTry(bt, __th_3)
	__th_5 := xaBeWasmAccAppend(body, __th_4)
	__th_6 := xaObjWasmCatch(xaBeWasmExitTag(), __th_5)
	__th_7 := xaBeWasmAccAppend(dflt, __th_6)
	__th_8 := xaObjWasmCatchAll(__th_7)
	__th_9 := xaBeWasmRestoreState(sv, mc, __th_8)
	__th_10 := xaBeWasmLeave(__th_9)
	__th_11 := xaObjWasmRethrow(0, __th_10)
	__th_12 := xaObjWasmEnd(__th_11)
	__th_13 := xaBeWasmRestoreState(sv, mc, __th_12)
	return xaBeWasmLeave(__th_13)
}

// Generate the host helper exports (allocator, prefixed lifecycle, last error, output capture, exit code, and the
// alien_wasm_reset recovery call). The helpers that run wasm code follow the export-c activation protocol.
func xaBeWasmGenHelpers(mc any, libPfx any) any {
	scr := xaBeWasmScratch()
	init := xaBeWasmFidx("__wasm_rt_init", mc)
	pfx := func() any { if stringp(libPfx) { return libPfx }; return "" }()
	return []any{
		[]any{
			"alien_wasm_alloc",
			[]any{127},
			[]any{127},
			xaBeWasmStateLocals(),
			xaBeWasmHelperGuard(
				1,
				127,
				func() any {
					__th_1 := nil
					__th_2 := xaObjWasmCall(init, __th_1)
					__th_3 := xaObjWasmLocalGet(0, __th_2)
					__th_4 := xaObjWasmOp(173, __th_3)
					__th_5 := xaObjWasmCall(xaBeWasmFidx("rt_wasm_ffi_alloc", mc), __th_4)
					return xaObjWasmOp(167, __th_5)
				}(),
				xaObjWasmI32Const(0, nil),
				mc,
			),
		},
		[]any{
			"alien_wasm_free",
			[]any{127, 127},
			nil,
			xaBeWasmStateLocals(),
			xaBeWasmHelperGuard(
				2,
				64,
				func() any {
					__th_1 := nil
					__th_2 := xaObjWasmCall(init, __th_1)
					__th_3 := xaObjWasmLocalGet(0, __th_2)
					__th_4 := xaObjWasmOp(173, __th_3)
					__th_5 := xaObjWasmLocalGet(1, __th_4)
					__th_6 := xaObjWasmOp(173, __th_5)
					return xaObjWasmCall(xaBeWasmFidx("rt_wasm_ffi_free", mc), __th_6)
				}(),
				nil,
				mc,
			),
		},
		[]any{
			"alien_wasm_reset",
			nil,
			nil,
			nil,
			func() any {
				__th_1 := nil
				__th_2 := xaObjWasmI64Const(0, __th_1)
				__th_3 := xaObjWasmGlobalSet(xaBeWasmGImpRec(), __th_2)
				return xaObjWasmCall(xaBeWasmFidx("rt_wasm_reset_state", mc), __th_3)
			}(),
		},
		[]any{alCat(pfx, "alien_abi_version"), nil, []any{127}, nil, xaObjWasmI32Const(1, nil)},
		[]any{
			alCat(pfx, "alien_last_error"),
			nil,
			[]any{127},
			nil,
			func() any {
				__th_1 := nil
				__th_2 := xaObjWasmI32Const(xaBeWasmLasterr(), __th_1)
				__th_3 := xaObjWasmMem(45, 0, 0, __th_2)
				__th_4 := xaObjWasmIf(127, __th_3)
				__th_5 := xaObjWasmI32Const(xaBeWasmLasterr(), __th_4)
				__th_6 := xaObjWasmElse(__th_5)
				__th_7 := xaObjWasmI32Const(0, __th_6)
				return xaObjWasmEnd(__th_7)
			}(),
		},
		[]any{
			"alien_wasm_gc_stress",
			[]any{127},
			nil,
			nil,
			xaObjWasmGlobalSet(xaBeWasmGGcStress(), xaObjWasmLocalGet(0, nil)),
		},
		[]any{
			"alien_wasm_gc_stress_count",
			nil,
			[]any{126},
			nil,
			xaObjWasmGlobalGet(xaBeWasmGGcStressCount(), nil),
		},
		[]any{"alien_out_ptr", nil, []any{127}, nil, xaObjWasmI32Const(xaBeWasmOutbuf(), nil)},
		[]any{
			"alien_out_len",
			nil,
			[]any{127},
			nil,
			xaObjWasmMem(40, 2, 0, xaObjWasmI32Const(scr, nil)),
		},
		[]any{
			"alien_out_reset",
			nil,
			nil,
			nil,
			func() any {
				__th_1 := nil
				__th_2 := xaObjWasmI32Const(scr, __th_1)
				__th_3 := xaObjWasmI32Const(0, __th_2)
				return xaObjWasmMem(54, 2, 0, __th_3)
			}(),
		},
		[]any{
			"alien_exit_code",
			nil,
			[]any{127},
			nil,
			xaObjWasmMem(40, 2, 0, xaObjWasmI32Const((scr + 8), nil)),
		},
		[]any{
			alCat(pfx, "alien_lib_init"),
			nil,
			[]any{127},
			xaBeWasmStateLocals(),
			xaBeWasmHelperGuard(
				0,
				127,
				func() any {
					__th_1 := nil
					__th_2 := xaObjWasmCall(init, __th_1)
					return xaObjWasmI32Const(0, __th_2)
				}(),
				xaObjWasmI32Const(-1, nil),
				mc,
			),
		},
		[]any{alCat(pfx, "alien_lib_thread_detach"), nil, []any{127}, nil, xaObjWasmI32Const(0, nil)},
		[]any{alCat(pfx, "alien_lib_shutdown"), nil, []any{127}, nil, xaObjWasmI32Const(0, nil)},
	}
}

// Pass 1: assign addresses to every data label (quad 8, ascii len, zero-bytes n, align8/16).
func xaBeWasmDataPass1(ins any, pos any, amap any) any {
	if (ins == nil) {
		return alCons(pos, amap)
	} else {
		x := alHead(ins)
		op := alHead(x)
		if (op == 0) {
			return xaBeWasmDataPass1(alTail(ins), pos, alPut(amap, nth(1, x), pos))
		} else if ((op == 46) || (op == 47)) {
			return xaBeWasmDataPass1(alTail(ins), alWrap((pos + 8)), amap)
		} else if (op == 48) {
			return xaBeWasmDataPass1(alTail(ins), alWrap((pos + alLen(nth(1, x)))), amap)
		} else if (op == 49) {
			return xaBeWasmDataPass1(alTail(ins), alWrap((pos + nth(1, x))), amap)
		} else if (op == 50) {
			return xaBeWasmDataPass1(alTail(ins), xaBeWasmAlign(pos, 8), amap)
		} else if (op == 51) {
			return xaBeWasmDataPass1(alTail(ins), xaBeWasmAlign(pos, 16), amap)
		} else {
			panic(alCat("xa-be-wasm: unsupported data IR op ", alStr(op)))
		}
	}
}

// Pass 2: emit data bytes (reversed) resolving quad-labels to addresses or closure-thunk table slots.
func xaBeWasmDataPass2(ins any, pos any, amap any, mc any, acc any) any {
	if (ins == nil) {
		return alCons(acc, mc)
	} else {
		x := alHead(ins)
		op := alHead(x)
		if (op == 0) {
			return xaBeWasmDataPass2(alTail(ins), pos, amap, mc, acc)
		} else if (op == 46) {
			return xaBeWasmDataPass2(
				alTail(ins),
				alWrap((pos + 8)),
				amap,
				mc,
				xaObjWasmLe(alMod(nth(1, x), alBigInt("18446744073709551616")), 8, acc),
			)
		} else if (op == 47) {
			lbl := nth(1, x)
			fnm := xaBeWasmCodeLblName(lbl, mc)
			if (!(fnm == nil)) {
				sr := xaBeWasmThunkSlot(fnm, mc)
				return xaBeWasmDataPass2(
					alTail(ins),
					alWrap((pos + 8)),
					amap,
					alTail(sr),
					xaObjWasmLe(alHead(sr), 8, acc),
				)
			} else {
				a := alGet(amap, lbl)
				if (a == nil) {
					panic(alCat("xa-be-wasm: unresolved data label ", alStr(lbl)))
				} else {
					return xaBeWasmDataPass2(alTail(ins), alWrap((pos + 8)), amap, mc, xaObjWasmLe(a, 8, acc))
				}
			}
		} else if (op == 48) {
			return xaBeWasmDataPass2(
				alTail(ins),
				alWrap((pos + alLen(nth(1, x)))),
				amap,
				mc,
				xaObjWasmStrBytes(nth(1, x), 0, alLen(nth(1, x)), acc),
			)
		} else if (op == 49) {
			return xaBeWasmDataPass2(
				alTail(ins),
				alWrap((pos + nth(1, x))),
				amap,
				mc,
				xaBeWasmRepeat(0, nth(1, x), acc),
			)
		} else if (op == 50) {
			np := xaBeWasmAlign(pos, 8)
			return xaBeWasmDataPass2(alTail(ins), np, amap, mc, xaBeWasmRepeat(0, alWrap((np - pos)), acc))
		} else if (op == 51) {
			np := xaBeWasmAlign(pos, 16)
			return xaBeWasmDataPass2(alTail(ins), np, amap, mc, xaBeWasmRepeat(0, alWrap((np - pos)), acc))
		} else {
			panic(alCat("xa-be-wasm: unsupported data IR op ", alStr(op)))
		}
	}
}

// Split a forward byte list into (offset bytes) segments, skipping zero runs of 64+ bytes.
func xaBeWasmSegments(bs any, pos any, cur any, curStart any, zrun any, acc any) any {
	if (bs == nil) {
		return reverse(func() any { if (cur == nil) { return acc }; return alCons([]any{curStart, reverse(xaBeWasmDropN(cur, zrun))}, acc) }())
	} else if (alHead(bs) == 0) {
		if (cur == nil) {
			return xaBeWasmSegments(alTail(bs), alWrap((pos + 1)), nil, curStart, 0, acc)
		} else if (alWrap((zrun + 1)) >= 64) {
			return xaBeWasmSegments(
				alTail(bs),
				alWrap((pos + 1)),
				nil,
				0,
				0,
				alCons([]any{curStart, reverse(xaBeWasmDropN(cur, zrun))}, acc),
			)
		} else {
			return xaBeWasmSegments(
				alTail(bs),
				alWrap((pos + 1)),
				alCons(0, cur),
				curStart,
				alWrap((zrun + 1)),
				acc,
			)
		}
	} else {
		if (cur == nil) {
			return xaBeWasmSegments(alTail(bs), alWrap((pos + 1)), []any{alHead(bs)}, pos, 0, acc)
		} else {
			return xaBeWasmSegments(alTail(bs), alWrap((pos + 1)), alCons(alHead(bs), cur), curStart, 0, acc)
		}
	}
}

// Drop the first n elements of a list.
func xaBeWasmDropN(xs any, n any) any {
	if ((n <= 0) || (xs == nil)) {
		return xs
	} else {
		return xaBeWasmDropN(alTail(xs), alWrap((n - 1)))
	}
}

// Wasm-specific static cells appended to the data image (allocator heads, tail-call handoff buffer, and the messages of
// the frameless fatal-error stubs).
func xaBeWasmOwnData() any {
	return []any{
		[]any{50},
		[]any{0, "rt_wasm_mm_free"},
		[]any{46, 0},
		[]any{0, "rt_wasm_mm_brk"},
		[]any{46, 0},
		[]any{0, "rt_wasm_ffi_extent"},
		[]any{46, 0},
		[]any{0, "rt_wasm_ffi_free_head"},
		[]any{46, 0},
		[]any{0, "rt_wasm_tail_argv"},
		[]any{49, 8192},
		[]any{0, "rt_wasm_msg_oob"},
		[]any{48, xaBeWasmMsgOob()},
		[]any{0, "rt_wasm_msg_stk"},
		[]any{48, xaBeWasmMsgStk()},
		[]any{50},
		[]any{0, "rt_wasm_image_end"},
	}
}

// Collect the label set defined by a normalized data IR list.
func xaBeWasmDataLbls(ins any, m any) any {
	if (ins == nil) {
		return m
	} else {
		return xaBeWasmDataLbls(
			alTail(ins),
			func() any { if (alHead(alHead(ins)) == 0) { return alPut(m, nth(1, alHead(ins)), true) }; return m }(),
		)
	}
}

// Register a list of AIR functions as callables with consecutive indices, returning (mc . next-idx).
func xaBeWasmRegAir(fns any, idx any, mc any) any {
	if (fns == nil) {
		return alCons(mc, idx)
	} else {
		f := alHead(fns)
		rec := []any{
			idx,
			xaBeWasmPtypes(xaAirFnParams(f), nil),
			xaAirFnRets(f),
			(!(xaAirVHasAttrP(xaAirFnAttrs(f), "var-results") == nil)),
		}
		return xaBeWasmRegAir(
			alTail(fns),
			alWrap((idx + 1)),
			alPut(mc, "fns", alPut(alGet(mc, "fns"), xaAirFnName(f), rec)),
		)
	}
}

// AIR parameter type names of a parameter list.
func xaBeWasmPtypes(ps any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		return xaBeWasmPtypes(alTail(ps), alCons(xaBeWasmTyname(xaAirVParamType(alHead(ps))), acc))
	}
}

// Register named callables with explicit records (name air-params air-rets) at consecutive indices.
func xaBeWasmRegNamed(specs any, idx any, mc any) any {
	if (specs == nil) {
		return alCons(mc, idx)
	} else {
		s := alHead(specs)
		return xaBeWasmRegNamed(
			alTail(specs),
			alWrap((idx + 1)),
			alPut(mc, "fns", alPut(alGet(mc, "fns"), nth(0, s), []any{idx, nth(1, s), nth(2, s), nil})),
		)
	}
}

// Drop runtime functions that a wasm override replaces.
func xaBeWasmDropOverridden(fns any, names any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else if (!(alGet(names, xaAirFnName(alHead(fns))) == nil)) {
		return xaBeWasmDropOverridden(alTail(fns), names, acc)
	} else {
		return xaBeWasmDropOverridden(alTail(fns), names, alCons(alHead(fns), acc))
	}
}

// Label -> AIR name map from a fn-lbl-map (flbl and clbl both resolve to the function).
func xaBeWasmLblMap(flm any, ks any, m any) any {
	if (ks == nil) {
		return m
	} else {
		h := alGet(flm, alHead(ks))
		return xaBeWasmLblMap(
			flm,
			alTail(ks),
			func() any { if (h == nil) { return m }; return alPut(m, nth(0, h), alHead(ks)) }(),
		)
	}
}

// Add identity label entries for a runtime label map (routine name -> label).
func xaBeWasmRtLblMap(rlm any, ks any, m any) any {
	if (ks == nil) {
		return m
	} else {
		l := alGet(rlm, alHead(ks))
		return xaBeWasmRtLblMap(
			rlm,
			alTail(ks),
			func() any { if stringp(l) { return alPut(m, l, alHead(ks)) }; return m }(),
		)
	}
}

// Extern-c imports: (list import-entries imports-map) with entries (module field pvts rvts).
func xaBeWasmExtImports(exts any, idx any, ents any, m any) any {
	if (exts == nil) {
		return []any{reverse(ents), m, idx}
	} else {
		d := alHead(exts)
		sym := xaFfiExtCSym(d)
		pvts := xaBeWasmFfiPvts(xaFfiExtParams(d), nil)
		rt := xaFfiExtRet(d)
		rvt := func() any { if alEqual(alStr(rt), "void") { return nil }; return xaBeWasmFfiVt(rt) }()
		signed := (alEqual(alStr(rt), "i32") || alEqual(alStr(rt), "int"))
		if (!(alGet(m, sym) == nil)) {
			return xaBeWasmExtImports(alTail(exts), idx, ents, m)
		} else {
			return xaBeWasmExtImports(
				alTail(exts),
				alWrap((idx + 1)),
				alCons([]any{"env", sym, pvts, func() any { if (rvt == nil) { return nil }; return []any{rvt} }()}, ents),
				alPut(m, sym, []any{idx, pvts, rvt, signed}),
			)
		}
	}
}

// Intern a function type (params . results) returning (typeidx . mc).
func xaBeWasmTypeIdx(pv any, rv any, mc any) any {
	key := formatSexp(alCons(pv, rv))
	hit := alGet(alGet(mc, "types"), key)
	if (!(hit == nil)) {
		return alCons(hit, mc)
	} else {
		k := alGet(mc, "ntypes")
		return alCons(k, func() any {
			__th_1 := mc
			__th_2 := xaBeWasmMput("types", alPut(alGet(mc, "types"), key, k), __th_1)
			__th_3 := xaBeWasmMput("ntypes", alWrap((k + 1)), __th_2)
			return xaBeWasmMput("typelist", alCons([]any{pv, rv}, alGet(mc, "typelist")), __th_3)
		}())
	}
}

// Turn compiled records (name pv rv locals body-rev) into encoder funcs with resolved bodies and type indices.
func xaBeWasmFinishFuncs(recs any, amap any, mc any, acc any, names any) any {
	if (recs == nil) {
		return []any{reverse(acc), mc, reverse(names)}
	} else {
		r := alHead(recs)
		tr := xaBeWasmTypeIdx(nth(1, r), nth(2, r), mc)
		body := xaBeWasmResolveBody(nth(4, r), amap, nil)
		return xaBeWasmFinishFuncs(
			alTail(recs),
			amap,
			alTail(tr),
			alCons([]any{alHead(tr), nth(3, r), body}, acc),
			alCons(nth(0, r), names),
		)
	}
}

// Build thunk records for every allocated closure slot (slot order 1..n).
func xaBeWasmThunkRecs(ord any, mc any, acc any) any {
	if (ord == nil) {
		return acc
	} else {
		nm := alHead(ord)
		locals := func() any { if alTruthy(xaBeWasmVariadicP(nm, mc)) { return xaBeWasmGenLocals() }; return nil }()
		return xaBeWasmThunkRecs(
			alTail(ord),
			mc,
			alCons([]any{
				alCat("__thunk_", nm),
				[]any{126, 127, 127},
				[]any{126},
				locals,
				xaBeWasmThunkBody(nm, mc),
			}, acc),
		)
	}
}

// Stub records from stub specs.
func xaBeWasmStubRecs(specs any, mc any, acc any) any {
	if (specs == nil) {
		return reverse(acc)
	} else {
		s := alHead(specs)
		b := xaBeWasmStubBody(nth(0, s), mc)
		return xaBeWasmStubRecs(
			alTail(specs),
			mc,
			alCons([]any{nth(0, s), nth(3, s), nth(4, s), nth(0, b), nth(1, b)}, acc),
		)
	}
}

// Export entries for generated helper and entry records.
func xaBeWasmExportsFor(names any, idx any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		return xaBeWasmExportsFor(alTail(names), alWrap((idx + 1)), alCons([]any{alHead(names), 0, idx}, acc))
	}
}

// Record names of a record list.
func xaBeWasmRecNames(recs any, acc any) any {
	if (recs == nil) {
		return reverse(acc)
	} else {
		return xaBeWasmRecNames(alTail(recs), alCons(nth(0, alHead(recs)), acc))
	}
}

// Entry function choice (xa-cli-main, else main) among compiled user functions.
func xaBeWasmEntryName(mc any) any {
	if (!(xaBeWasmFnInfo("xa-cli-main", mc) == nil)) {
		return "xa-cli-main"
	} else if (!(xaBeWasmFnInfo("main", mc) == nil)) {
		return "main"
	} else {
		return nil
	}
}

// Specs (name air-params air-rets) of the generated functions in emission order.
func xaBeWasmGenSpecs(libP any, exps any) any {
	base := []any{[]any{"xa_init_program", nil, nil}, []any{"__wasm_rt_init", nil, nil}}
	especs := xaBeWasmExpSpecs(exps, nil)
	return xaAppendFast(
		base,
		func() any { if alTruthy(libP) { return especs }; return alCons([]any{"__wasm_main", nil, nil}, especs) }(),
	)
}

// Specs of export-c wrappers.
func xaBeWasmExpSpecs(exps any, acc any) any {
	if (exps == nil) {
		return reverse(acc)
	} else {
		return xaBeWasmExpSpecs(
			alTail(exps),
			alCons([]any{alCat("__wasm_exp_", xaFfiExpCSym(alHead(exps))), nil, nil}, acc),
		)
	}
}

// Generate export-c wrapper records.
func xaBeWasmGenExports(exps any, mc any, acc any) any {
	if (exps == nil) {
		return reverse(acc)
	} else {
		return xaBeWasmGenExports(alTail(exps), mc, alCons(xaBeWasmGenExport(alHead(exps), mc), acc))
	}
}

// Runtime `.data` forms of a wasm32 module: the portable M4b runtime data plus the PAL-only globals (perm slab head,
// library lifecycle state) that relocatable builds keep out of the static zero-libc table.
func xaBeWasmRtData(bcloRefs any) any {
	return xaAppendFast(xaAirM4bRtDataOpts(bcloRefs, nil), xaAirM4bRtDataPal())
}

// Compile a verified AIR-L module (plus the shaken portable runtime) to a binary .wasm module byte list.
func xaBeWasmCompileMod(cmod any, lmod any, topFn any, fnLblMap any, dataMap any, libP any, libPfx any, exps any, exts any, tgtDesc any, nurseryBytes any) any {
	check := xaAirVerifyModOpts(lmod, true)
	_ = func() any { if alTruthy(alHead(check)) { return true }; return func() any { panic(xaAirDrvJoinErrs(nth(1, check), "")) }() }()
	td := tgtDesc
	wasi := xaTgtWasiP(td)
	hasFfi := ((!(exps == nil)) || (!(exts == nil)))
	bcloTbl := xaAirRtBcloTable()
	bcloRefs0 := xaAirRtCollectBcloRefs(lmod, cmod)
	bcloFlbls := xaBeA64CollectBcloFlbls(bcloRefs0, bcloTbl, nil)
	extraRoots := xaAppendFast(
		xaObjRtExtraRoots(nil, hasFfi, bcloFlbls),
		[]any{
			"rt_init_main_tc",
			"rt_intern_buf",
			"rt_cstr_to_num",
			"rt_b_cons",
			"rt_b_vec",
			"rt_b_map_from_pairs",
			"rt_err_arity_clo",
			"rt_err_notfn",
			"rt_err_not_vec",
			"rt_fatal_str",
			"rt_alloc_clo",
			"rt_rem_slot",
			"rt_arena_enter",
			"rt_arena_exit",
			"rt_arena_exit_mv",
			"rt_arena_unwind_to_depth",
			"rt_ffi_cleanup_unwind",
			"rt_div_zero",
			"rt_err_type",
			"rt_b_error",
			"rt_sb_stack_err",
			"rt_gc_run",
			"rt_w1s_io_err",
			"rt_w1s_chk_cap",
			"rt_u64_to_val",
			"rt_ffi_i64_to_val",
			"rt_ffi_u64_to_val",
			"rt_ffi_val_to_i64",
			"rt_ffi_val_to_u64",
			"rt_ffi_val_to_i32",
			"rt_ffi_val_to_u32",
			"rt_ffi_box_f64",
			"rt_ffi_val_to_f64",
			"rt_ffi_val_to_f32",
			"rt_ffi_val_to_bool",
			"rt_ffi_bool_to_val",
			"rt_ffi_cstr_to_val",
		},
	)
	rtPr := xaAirRtShakenModAndLblMapOpts(td, lmod, extraRoots, nil)
	rtMod := alHead(rtPr)
	rtLblMap := alTail(rtPr)
	bcloRefs1 := xaAirM4bMergeBclos(bcloRefs0, xaAirRtCollectBcloRefs(rtMod, cmod))
	rtModData := xaAirModData(rtMod)
	rtDm := xaAirBuildDataMapLoop(rtModData, map[any]any{})
	cmod1 := xaAirPreinternDataLoop(rtModData, cmod)
	ownFns := xaBeWasmLowerOwn(td)
	ovr := xaBeWasmOverrideNames()
	ufns := xaAirModFuncs(lmod)
	rfns := xaBeWasmDropOverridden(xaAirModFuncs(rtMod), ovr, nil)
	wasiImps := func() any {
		if alTruthy(wasi) {
			return []any{
				[]any{"wasi_snapshot_preview1", "fd_write", []any{127, 127, 127, 127}, []any{127}},
				[]any{"wasi_snapshot_preview1", "fd_read", []any{127, 127, 127, 127}, []any{127}},
				[]any{"wasi_snapshot_preview1", "clock_time_get", []any{127, 126, 127}, []any{127}},
				[]any{"wasi_snapshot_preview1", "proc_exit", []any{127}, nil},
			}
		} else {
			return nil
		}
	}()
	nwi := xaListLen(wasiImps)
	ei := xaBeWasmExtImports(exts, nwi, nil, map[any]any{})
	imports := xaAppendFast(wasiImps, nth(0, ei))
	nimp := nth(2, ei)
	mc0 := func() any {
		__th_1 := map[any]any{}
		__th_2 := xaBeWasmMput("cmod", cmod1, __th_1)
		__th_3 := xaBeWasmMput("fns", map[any]any{}, __th_2)
		__th_4 := xaBeWasmMput("thunks", map[any]any{}, __th_3)
		__th_5 := xaBeWasmMput("thunk-ord", nil, __th_4)
		__th_6 := xaBeWasmMput("nthunk", 0, __th_5)
		__th_7 := xaBeWasmMput("wasi", wasi, __th_6)
		__th_8 := xaBeWasmMput("lib-p", libP, __th_7)
		__th_9 := xaBeWasmMput("imports", nth(1, ei), __th_8)
		__th_10 := xaBeWasmMput(
			"types",
			alPut(alPut(map[any]any{}, formatSexp(alCons([]any{126, 127, 127}, []any{126})), 0), formatSexp(alCons(nil, nil)), 1),
			__th_9,
		)
		__th_11 := xaBeWasmMput("ntypes", 2, __th_10)
		__th_12 := xaBeWasmMput(
			"typelist",
			[]any{[]any{nil, nil}, []any{[]any{126, 127, 127}, []any{126}}},
			__th_11,
		)
		__th_13 := xaBeWasmMput("flm-any", fnLblMap, __th_12)
		return xaBeWasmMput(
			"nursery",
			func() any { if numberp(nurseryBytes) { return nurseryBytes }; return 4194304 }(),
			__th_13,
		)
	}()
	mc0b := func() any {
		if alTruthy(wasi) {
			return alHead(xaBeWasmRegNamed(
				[]any{
					[]any{"wasi_fd_write", nil, nil},
					[]any{"wasi_fd_read", nil, nil},
					[]any{"wasi_clock_time_get", nil, nil},
					[]any{"wasi_proc_exit", nil, nil},
				},
				0,
				mc0,
			))
		} else {
			return mc0
		}
	}()
	r1 := xaBeWasmRegAir(ufns, nimp, mc0b)
	r2 := xaBeWasmRegAir(rfns, alTail(r1), alHead(r1))
	r3 := xaBeWasmRegAir(ownFns, alTail(r2), alHead(r2))
	stubSpecs := xaBeWasmStubSpecs()
	r4 := xaBeWasmRegNamed(stubSpecs, alTail(r3), alHead(r3))
	gspecs := xaBeWasmGenSpecs(libP, exps)
	r5 := xaBeWasmRegNamed(gspecs, alTail(r4), alHead(r4))
	helpersN := 14
	genBase := alTail(r4)
	thunkBase := alWrap((alTail(r5) + helpersN))
	lbl2 := xaBeWasmRtLblMap(
		rtLblMap,
		mapKeys(rtLblMap),
		xaBeWasmLblMap(
			fnLblMap,
			mapKeys(fnLblMap),
			alPut(map[any]any{}, "xa_init_program", "xa_init_program"),
		),
	)
	rtdata0 := xaNormInsts(xaBeWasmRtData(bcloRefs1))
	dlbls := xaBeWasmDataLbls(
		xaNormInsts(xaBuildUserData(cmod1)),
		xaBeWasmDataLbls(rtdata0, xaBeWasmDataLbls(xaBeWasmOwnData(), map[any]any{})),
	)
	dlbls2 := func() any {
		__th_1 := dlbls
		__th_2 := xaBeWasmMput("rt_wasm_scratch_cells", true, __th_1)
		__th_3 := xaBeWasmMput("rt_wasm_mmap_base", true, __th_2)
		__th_4 := xaBeWasmMput("rt_wasm_ffi_base", true, __th_3)
		return xaBeWasmMput("rt_wasm_ffi_limit", true, __th_4)
	}()
	mc1 := func() any {
		__th_1 := alHead(r5)
		__th_2 := xaBeWasmMput("lbl2name", lbl2, __th_1)
		return xaBeWasmMput("data-lbls", dlbls2, __th_2)
	}()
	cu := xaBeWasmCompileFns(ufns, dataMap, fnLblMap, nil, mc1, nil)
	cr := xaBeWasmCompileFns(rfns, rtDm, rtLblMap, true, alTail(cu), nil)
	co := xaBeWasmCompileFns(ownFns, rtDm, rtLblMap, true, alTail(cr), nil)
	mc2 := alTail(co)
	stubs := xaBeWasmStubRecs(stubSpecs, mc2, nil)
	gi := xaBeWasmGenInitProgram(topFn, mc2)
	mc3 := alTail(gi)
	rti := xaBeWasmGenRtInit(mc3)
	expRecs := xaBeWasmGenExports(exps, mc3, nil)
	gens := func() any { if alTruthy(libP) { return expRecs }; return alCons(xaBeWasmGenMain(xaBeWasmEntryName(mc3), mc3), expRecs) }()
	helpers := xaBeWasmGenHelpers(mc3, libPfx)
	_hn := func() any { if (xaListLen(helpers) == helpersN) { return true }; return func() any { panic(alCat("xa-be-wasm: ", alCat(alStr(xaListLen(helpers)), " host helper exports, but helpers-n reserves ", alStr(helpersN)))) }() }()
	cm3 := alGet(mc3, "cmod")
	udata := xaNormInsts(xaBuildUserData(cm3))
	rtdata := xaNormInsts(xaBeWasmRtData(bcloRefs1))
	dataAll := xaAppendFast(rtdata, xaAppendFast(udata, xaBeWasmOwnData()))
	base := xaBeWasmDataBase()
	p1 := xaBeWasmDataPass1(dataAll, base, map[any]any{})
	dataEnd := alHead(p1)
	ffiBase := xaBeWasmAlign(dataEnd, 65536)
	ffiLimit := (ffiBase + xaBeWasmFfiSize())
	mmapBase := ffiLimit
	amap := func() any {
		__th_1 := alTail(p1)
		__th_2 := xaBeWasmMput("rt_wasm_scratch_cells", xaBeWasmScratch(), __th_1)
		__th_3 := xaBeWasmMput("rt_wasm_mmap_base", mmapBase, __th_2)
		__th_4 := xaBeWasmMput("rt_wasm_ffi_base", ffiBase, __th_3)
		return xaBeWasmMput("rt_wasm_ffi_limit", ffiLimit, __th_4)
	}()
	p2 := xaBeWasmDataPass2(dataAll, base, amap, mc3, nil)
	mc4 := alTail(p2)
	segs := xaBeWasmSegments(reverse(alHead(p2)), base, nil, 0, 0, nil)
	thunks := xaBeWasmThunkRecs(alGet(mc4, "thunk-ord"), mc4, nil)
	allRecs := xaAppendFast(
		reverse(alHead(cu)),
		xaAppendFast(
			reverse(alHead(cr)),
			xaAppendFast(
				reverse(alHead(co)),
				xaAppendFast(
					stubs,
					xaAppendFast([]any{alHead(gi), rti}, xaAppendFast(gens, xaAppendFast(helpers, thunks))),
				),
			),
		),
	)
	fin := xaBeWasmFinishFuncs(allRecs, amap, mc4, nil, nil)
	mc5 := nth(1, fin)
	impR := xaBeWasmImportTypes(imports, mc5, nil)
	mc6 := alTail(impR)
	imagePages := alDiv(mmapBase, 65536)
	initPages := func() any { if (imagePages > 128) { return imagePages }; return 128 }()
	nthunk := alGet(mc6, "nthunk")
	genNames := xaBeWasmRecNames(xaAppendFast(gens, helpers), nil)
	exports := alCons([]any{"memory", 2, 0}, xaBeWasmExportsFor(genNames, alWrap((genBase + 2)), nil))
	spec := []any{
		alCons(alSym("types"), reverse(alGet(mc6, "typelist"))),
		alCons(alSym("imports"), alHead(impR)),
		alCons(alSym("funcs"), nth(0, fin)),
		alCons(alSym("table"), []any{alWrap((nthunk + 1)), alWrap((nthunk + 1))}),
		alCons(alSym("memory"), []any{initPages, xaBeWasmMaxPages()}),
		alCons(alSym("tags"), []any{xaBeWasmVoidType(), xaBeWasmVoidType()}),
		alCons(alSym("globals"), xaBeWasmGlobals(((initPages * 65536) - 4096), ffiBase, ffiLimit)),
		alCons(alSym("exports"), exports),
		alCons(alSym("start"), nil),
		alCons(alSym("elems"), func() any { if (nthunk == 0) { return nil }; return []any{[]any{1, xaBeWasmIotaFrom(thunkBase, nthunk, nil)}} }()),
		alCons(alSym("datas"), segs),
		alCons(alSym("names"), xaAppendFast(xaBeWasmImportNames(imports, nil), nth(2, fin))),
	}
	if (initPages >= xaBeWasmMaxPages()) {
		panic("xa-be-wasm: static image exceeds the 256 MiB wasm32 memory ceiling")
	} else {
		return xaObjWasmEmit(spec)
	}
}

// Encoder import entries with interned type indices.
func xaBeWasmImportTypes(imps any, mc any, acc any) any {
	if (imps == nil) {
		return alCons(reverse(acc), mc)
	} else {
		i := alHead(imps)
		tr := xaBeWasmTypeIdx(nth(2, i), nth(3, i), mc)
		return xaBeWasmImportTypes(
			alTail(imps),
			alTail(tr),
			alCons([]any{nth(0, i), nth(1, i), alHead(tr)}, acc),
		)
	}
}

// Debug names for imported functions.
func xaBeWasmImportNames(imps any, acc any) any {
	if (imps == nil) {
		return reverse(acc)
	} else {
		return xaBeWasmImportNames(alTail(imps), alCons(alCat("import:", nth(1, alHead(imps))), acc))
	}
}

// List base, base+1, ..., base+n-1.
func xaBeWasmIotaFrom(base any, n any, acc any) any {
	if (n <= 0) {
		return reverse(acc)
	} else {
		return xaBeWasmIotaFrom(alWrap((base + 1)), alWrap((n - 1)), alCons(base, acc))
	}
}

// Global declarations (indices match xa-be-wasm-g-*).
func xaBeWasmGlobals(memlim any, ffiBase any, ffiLimit any) any {
	z64 := reverse(xaObjWasmI64Const(0, nil))
	z32 := reverse(xaObjWasmI32Const(0, nil))
	return []any{
		[]any{126, true, z64},
		[]any{126, true, z64},
		[]any{126, true, z64},
		[]any{126, true, reverse(xaObjWasmI64Const(xaBeWasmShadowHi(), nil))},
		[]any{126, true, z64},
		[]any{127, true, z32},
		[]any{126, true, z64},
		[]any{126, true, z64},
		[]any{126, true, z64},
		[]any{126, true, z64},
		[]any{126, true, z64},
		[]any{126, true, z64},
		[]any{126, true, z64},
		[]any{126, true, reverse(xaObjWasmI64Const(memlim, nil))},
		[]any{127, true, z32},
		[]any{126, true, reverse(xaObjWasmI64Const(ffiBase, nil))},
		[]any{126, true, reverse(xaObjWasmI64Const(ffiLimit, nil))},
		[]any{127, true, z32},
		[]any{126, true, z64},
		[]any{127, true, z32},
		[]any{126, true, z64},
	}
}

