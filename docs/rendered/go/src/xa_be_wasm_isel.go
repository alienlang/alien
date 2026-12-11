// [Alien pure view (go) | 232 fns, 0 structs | 0 effectful]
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
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}

// Local index of an SSA value in the current function (error when unknown).
func xaBeWasmLoc(name any, fx any) any {
	i := alGet(alGet(fx, "loc"), name)
	if (i == nil) {
		panic(alCat("xa-be-wasm: unknown SSA value ", alStr(name), " in ", alStr(alGet(fx, "name"))))
	} else {
		return i
	}
}

// Tagged word of SSA value name when it is a rematerialized constant (xa-be-wasm-kconst-map), else nil.
func xaBeWasmKconstOf(name any, fx any) any {
	km := alGet(fx, "kconst")
	if (km == nil) {
		return nil
	} else {
		return alGet(km, name)
	}
}

// Wasm valtype of an SSA value's local.
func xaBeWasmLvt(name any, fx any) any {
	v := alGet(alGet(fx, "lvt"), name)
	if (v == nil) {
		return 126
	} else {
		return v
	}
}

// Convert the value on the wasm stack from valtype `from` to valtype `to` (bit-preserving moves).
func xaBeWasmConv(from any, to any, acc any) any {
	if (from == to) {
		return acc
	} else if ((from == 127) && (to == 126)) {
		return alCons(173, acc)
	} else if ((from == 126) && (to == 127)) {
		return alCons(167, acc)
	} else if ((from == 126) && (to == 124)) {
		return alCons(191, acc)
	} else if ((from == 124) && (to == 126)) {
		return alCons(189, acc)
	} else if ((from == 126) && (to == 125)) {
		return alCons(190, alCons(167, acc))
	} else if ((from == 125) && (to == 126)) {
		return alCons(172, alCons(188, acc))
	} else if ((from == 127) && (to == 125)) {
		return alCons(190, acc)
	} else if ((from == 125) && (to == 127)) {
		return alCons(188, acc)
	} else if ((from == 124) && (to == 125)) {
		return alCons(182, acc)
	} else if ((from == 125) && (to == 124)) {
		return alCons(187, acc)
	} else if ((from == 127) && (to == 124)) {
		return alCons(191, alCons(173, acc))
	} else if ((from == 124) && (to == 127)) {
		return alCons(167, alCons(189, acc))
	} else {
		panic(alCat("xa-be-wasm: unsupported value conversion ", alStr(from), " -> ", alStr(to)))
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

// Push a boxed f64 constant (static 16-byte box object, tag 5) as an i64 val, deduplicated by raw bits.
func xaBeWasmStaticF64Box(bits any, mc any, acc any) any {
	fmap := alGet(mc, "f64-lbls")
	hit := func() any { if (fmap == nil) { return nil }; return alGet(fmap, bits) }()
	if (!(hit == nil)) {
		return alCons(xaBeWasmAddr64(hit, 5, acc), mc)
	} else {
		lp := xaBeWasmNewLbl("xbw_df64_", mc)
		lbl := alHead(lp)
		mc1 := func() any {
			__th_1 := alTail(lp)
			__th_2 := xaBeWasmEmitData([]any{50}, __th_1)
			__th_3 := xaBeWasmEmitData([]any{0, lbl}, __th_2)
			__th_4 := xaBeWasmEmitData([]any{46, 4312}, __th_3)
			return xaBeWasmEmitData([]any{46, bits}, __th_4)
		}()
		mc2 := func() any { if (fmap == nil) { return mc1 }; return alPut(mc1, "f64-lbls", alPut(fmap, bits, lbl)) }()
		return alCons(xaBeWasmAddr64(lbl, 5, acc), mc2)
	}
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
		pr := xaCmodInternBig(alStr(n), alGet(mc, "cmod"))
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
func xaBeWasmDataConst(lbl any, boxed any, fx any, mc any, acc any) any {
	dm := alGet(fx, "dm")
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
			} else if (stringp(payload) || pairp(payload) || vecp(payload)) {
				rmap := alGet(mc, "raw-lbls")
				rkey := func() any { if (rmap == nil) { return nil }; return alCat(func() any { if alTruthy(alGet(fx, "rt-p")) { return "r:" }; return "u:" }(), alStr(lbl)) }()
				hit := func() any { if (rkey == nil) { return nil }; return alGet(rmap, rkey) }()
				if (!(hit == nil)) {
					if alEqual(alHead(hit), payload) {
						return alCons(xaBeWasmAddr64(alTail(hit), 0, acc), mc)
					} else {
						panic(alCat("xa-be-wasm: conflicting raw data payload for label ", rkey))
					}
				} else {
					lp := xaBeWasmNewLbl("xbw_dr_", mc)
					l2 := alHead(lp)
					mc1 := alTail(lp)
					mc2 := func() any {
						if stringp(payload) {
							return alPut(mc1, "cmod", xaBeA64EmitRawStrData(l2, payload, alGet(mc1, "cmod")))
						} else {
							m1 := func() any {
								__th_1 := mc1
								__th_2 := xaBeWasmEmitData([]any{50}, __th_1)
								return xaBeWasmEmitData([]any{0, l2}, __th_2)
							}()
							cm := xaBeA64EmitByteListData(xaBeA64VecToList(payload), alGet(m1, "cmod"))
							return alPut(m1, "cmod", cm)
						}
					}()
					mc3 := func() any { if (rkey == nil) { return mc2 }; return alPut(mc2, "raw-lbls", alPut(rmap, rkey, alCons(payload, l2))) }()
					return alCons(xaBeWasmAddr64(l2, 0, acc), mc3)
				}
			} else {
				return alCons(xaObjWasmI64Const(0, acc), mc)
			}
		} else if alEqual(kind, "symbol") {
			return xaBeWasmSymConst(alStr(payload), mc, acc)
		} else if alEqual(kind, "bigint") {
			dec := func() any { if stringp(payload) { return payload }; return alStr(payload) }()
			pr := xaCmodInternBig(dec, alGet(mc, "cmod"))
			cm := alTail(pr)
			return alCons(xaBeWasmLoadCell(xaObjSym("xbig_", alHead(pr), cm), acc), alPut(mc, "cmod", cm))
		} else if alEqual(kind, "f64") {
			bits := xaBeWasmFbits(func() any { if f64p(payload) { return alStr(payload) }; return alStr(payload) }())
			if alTruthy(boxed) {
				return xaBeWasmStaticF64Box(bits, mc, acc)
			} else {
				return alCons(xaObjWasmI64Const(bits, acc), mc)
			}
		} else if (alEqual(kind, "u8-vec") || alEqual(kind, "i32-vec") || alEqual(kind, "i64-vec")) {
			return xaBeWasmTvecConst(kind, payload, mc, acc)
		} else if (alEqual(kind, "pair") || alEqual(kind, "vec") || alEqual(kind, "map")) {
			pr := xaBeA64DataQuote(kind, lbl, payload, alGet(mc, "cmod"))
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
func xaBeWasmOp(op any, want any, boxed any, fx any, mc any, acc any) any {
	tag := xaAirVOpTag(op)
	a1 := xaAirVOpArg1(op)
	if alEq(tag, alSym("var")) {
		tr := xaBeWasmTreeOf(a1, fx)
		if (!(tr == nil)) {
			return xaBeWasmEmitTree(tr, want, fx, mc, acc)
		} else {
			kw := xaBeWasmKconstOf(a1, fx)
			if (!(kw == nil)) {
				return alCons(xaBeWasmConv(126, want, xaObjWasmI64Const(kw, acc)), mc)
			} else {
				srm := alGet(fx, "slot-res")
				sk := func() any { if (srm == nil) { return nil }; return alGet(srm, a1) }()
				if (!(sk == nil)) {
					return alCons(xaBeWasmConv(
						126,
						want,
						xaObjWasmMem(41, 3, alWrap((8 * sk)), xaObjWasmLocalGet(alGet(fx, "tsb"), acc)),
					), mc)
				} else {
					return alCons(xaBeWasmConv(xaBeWasmLvt(a1, fx), want, xaObjWasmLocalGet(xaBeWasmLoc(a1, fx), acc)), mc)
				}
			}
		}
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
		r := xaBeWasmDataConst(a1, boxed, fx, mc, acc)
		return alCons(xaBeWasmConv(126, want, alHead(r)), alTail(r))
	} else {
		panic(alCat("xa-be-wasm: unsupported operand ", alStr(op)))
	}
}

// Push a list of operands converted to the given valtype list (raw immediates).
func xaBeWasmOps(ops any, wants any, fx any, mc any, acc any) any {
	if (ops == nil) {
		return alCons(acc, mc)
	} else if (wants == nil) {
		panic(alCat("xa-be-wasm: too many call arguments in ", alStr(alGet(fx, "name"))))
	} else {
		r := xaBeWasmOp(alHead(ops), alHead(wants), nil, fx, mc, acc)
		return xaBeWasmOps(alTail(ops), alTail(wants), fx, alTail(r), alHead(r))
	}
}

// Store the i64/f64/... value on the stack (valtype `from`) into SSA destination `name` (or its shadow slot when slot-resident).
func xaBeWasmSet(name any, from any, fx any, acc any) any {
	srm := alGet(fx, "slot-res")
	sk := func() any { if (srm == nil) { return nil }; return alGet(srm, name) }()
	if (!(sk == nil)) {
		ta := alGet(fx, "ta")
		__th_1 := xaBeWasmConv(from, 126, acc)
		__th_2 := xaObjWasmLocalSet(ta, __th_1)
		__th_3 := xaObjWasmLocalGet(alGet(fx, "tsb"), __th_2)
		__th_4 := xaObjWasmLocalGet(ta, __th_3)
		return xaObjWasmMem(55, 3, alWrap((8 * sk)), __th_4)
	} else {
		return xaObjWasmLocalSet(xaBeWasmLoc(name, fx), xaBeWasmConv(from, xaBeWasmLvt(name, fx), acc))
	}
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

// Name of the outlined bounds-check helper for access width nb, or nil.
func xaBeWasmChkStub(nb any) any {
	if (nb == 1) {
		return "__wasm_chk1"
	} else if (nb == 2) {
		return "__wasm_chk2"
	} else if (nb == 4) {
		return "__wasm_chk4"
	} else if (nb == 8) {
		return "__wasm_chk8"
	} else if (nb == 16) {
		return "__wasm_chk16"
	} else {
		return nil
	}
}

// Turn the i64 address on the stack into a bounds-checked i32 address for an access of nb bytes. Calls the low-index
// outlined `__wasm_chkN` helper when present, falling back to inline checking for custom widths or unit fixtures.
func xaBeWasmChkAddr(nb any, fx any, mc any, acc any) any {
	snm := xaBeWasmChkStub(nb)
	info := func() any { if (snm == nil) { return nil }; return xaBeWasmFnInfo(snm, mc) }()
	if (!(info == nil)) {
		return xaObjWasmCall(nth(0, info), acc)
	} else {
		ta := alGet(fx, "ta")
		lim := xaBeWasmGLim(nb)
		__th_1 := acc
		__th_2 := xaObjWasmLocalTee(ta, __th_1)
		__th_3 := xaObjWasmI64Const(4096, __th_2)
		__th_4 := xaObjWasmOp(125, __th_3)
		__th_5 := xaBeWasmChkLimit(nb, lim, __th_4)
		__th_6 := xaBeWasmOobBr(__th_5)
		__th_7 := xaObjWasmLocalGet(ta, __th_6)
		return xaObjWasmOp(167, __th_7)
	}
}

// Biased form of xa-be-wasm-chk-addr: the i64 on the stack is already addr - 4096, and the checked i32 it leaves
// is that biased value, so the access adds 4096 back through its memarg offset (xa-be-wasm-moff).
func xaBeWasmChkAddrB(nb any, fx any, mc any, acc any) any {
	ta := alGet(fx, "ta")
	__th_1 := acc
	__th_2 := xaObjWasmLocalTee(ta, __th_1)
	__th_3 := xaBeWasmChkLimit(nb, xaBeWasmGLim(nb), __th_2)
	__th_4 := xaBeWasmOobBr(__th_3)
	__th_5 := xaObjWasmLocalGet(ta, __th_4)
	return xaObjWasmOp(167, __th_5)
}

// Does a load or store with offset operand off use the biased address form? Only a nonzero immediate offset folds
// the -4096 bias into its own constant for free; the access then carries memarg offset 4096.
func xaBeWasmBiasP(off any) any {
	return (alEq(xaAirVOpTag(off), alSym("imm-i")) && (!(xaAirVOpArg1(off) == 0)))
}

// Memarg offset of a load or store addressed by xa-be-wasm-addr-b / xa-be-wasm-addrx-b with offset operand off.
func xaBeWasmMoff(off any) any {
	if alTruthy(xaBeWasmBiasP(off)) {
		return 4096
	} else {
		return 0
	}
}

// Compare addr - 4096 (on the stack) against the nb-byte access limit, from global lim when present.
func xaBeWasmChkLimit(nb any, lim any, acc any) any {
	if (lim == nil) {
		return xaBeWasmChkSpan(nb, xaObjWasmGlobalGet(xaBeWasmGMemlim(), acc))
	} else {
		return xaObjWasmOp(86, xaObjWasmGlobalGet(lim, acc))
	}
}

// Branch to the function's shared memory-fault trap block (rt_wasm_oob_trap) when the i32 on the stack is nonzero:
// a `(tbr)` placeholder that xa-obj-wasm-pp-body turns into `br_if` once the body's nesting depth is known.
func xaBeWasmOobBr(acc any) any {
	return alCons([]any{alSym("tbr")}, acc)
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
func xaBeWasmChkRange(n any, fx any, mc any, acc any) any {
	__th_1 := acc
	__th_2 := xaObjWasmLocalGet(alGet(fx, "ta"), __th_1)
	__th_3 := xaObjWasmI64Const(4096, __th_2)
	__th_4 := xaObjWasmOp(125, __th_3)
	__th_5 := xaObjWasmLocalGet(n, __th_4)
	__th_6 := xaObjWasmOp(124, __th_5)
	__th_7 := xaObjWasmGlobalGet(xaBeWasmGMemlim(), __th_6)
	__th_8 := xaObjWasmOp(86, __th_7)
	return xaBeWasmOobBr(__th_8)
}

// Push the i32 address base + off (both operands, off typically immediate), checked for an nb-byte access.
func xaBeWasmAddr(base any, off any, nb any, fx any, mc any, acc any) any {
	r0 := xaBeWasmOp(base, 126, nil, fx, mc, acc)
	r1 := func() any {
		if (alEq(xaAirVOpTag(off), alSym("imm-i")) && (xaAirVOpArg1(off) == 0)) {
			return r0
		} else {
			r := xaBeWasmOp(off, 126, nil, fx, alTail(r0), alHead(r0))
			return alCons(alCons(124, alHead(r)), alTail(r))
		}
	}()
	return alCons(xaBeWasmChkAddr(nb, fx, alTail(r1), alHead(r1)), alTail(r1))
}

// Fold 1..4096 into a SIMD memarg: a passing biased check proves base did not wrap and fits wasm32.
func xaBeWasmVmemAddr(base any, off any, fx any, mc any, acc any) any {
	k := func() any { if alEq(xaAirVOpTag(off), alSym("imm-i")) { return xaAirVOpArg1(off) }; return 0 }()
	info := xaBeWasmFnInfo("__wasm_chk16_off", mc)
	if ((!(info == nil)) && (1 <= k) && (k <= 4096)) {
		r := xaBeWasmOp(base, 126, nil, fx, mc, acc)
		return []any{xaObjWasmCall(nth(0, info), xaObjWasmI64Const((4096 - k), alHead(r))), alTail(r), k}
	} else {
		r := xaBeWasmAddr(base, off, 16, fx, mc, acc)
		return []any{alHead(r), alTail(r), 0}
	}
}

// Load/store addressing: like xa-be-wasm-addr, but a nonzero immediate offset k is pushed as k - 4096 and checked
// biased (xa-be-wasm-chk-addr-b), saving the separate bias subtraction; pair with memarg offset xa-be-wasm-moff.
func xaBeWasmAddrB(base any, off any, nb any, fx any, mc any, acc any) any {
	if alTruthy(xaBeWasmBiasP(off)) {
		r0 := xaBeWasmOp(base, 126, nil, fx, mc, acc)
		return alCons(xaBeWasmChkAddrB(
			nb,
			fx,
			alTail(r0),
			alCons(124, xaObjWasmI64Const((xaAirVOpArg1(off) - 4096), alHead(r0))),
		), alTail(r0))
	} else {
		return xaBeWasmAddr(base, off, nb, fx, mc, acc)
	}
}

// Indexed form of xa-be-wasm-addr-b: base + idx*scale + off (a zero immediate offset adds nothing).
func xaBeWasmAddrxB(base any, idx any, scale any, off any, nb any, fx any, mc any, acc any) any {
	r0 := xaBeWasmOp(base, 126, nil, fx, mc, acc)
	r1 := xaBeWasmOp(idx, 126, nil, fx, alTail(r0), alHead(r0))
	r2 := xaBeWasmOp(scale, 126, nil, fx, alTail(r1), alHead(r1))
	a2 := alCons(124, alCons(126, alHead(r2)))
	if alTruthy(xaBeWasmBiasP(off)) {
		return alCons(xaBeWasmChkAddrB(
			nb,
			fx,
			alTail(r2),
			alCons(124, xaObjWasmI64Const((xaAirVOpArg1(off) - 4096), a2)),
		), alTail(r2))
	} else if alEq(xaAirVOpTag(off), alSym("imm-i")) {
		return alCons(xaBeWasmChkAddr(nb, fx, alTail(r2), a2), alTail(r2))
	} else {
		r3 := xaBeWasmOp(off, 126, nil, fx, alTail(r2), a2)
		return alCons(xaBeWasmChkAddr(nb, fx, alTail(r3), alCons(124, alHead(r3))), alTail(r3))
	}
}

// Push the i32 address base + idx*scale + off, checked for an nb-byte access (skips `* 1` and `+ 0`).
func xaBeWasmAddrx(base any, idx any, scale any, off any, nb any, fx any, mc any, acc any) any {
	r0 := xaBeWasmOp(base, 126, nil, fx, mc, acc)
	r1 := xaBeWasmOp(idx, 126, nil, fx, alTail(r0), alHead(r0))
	sk := func() any { if alEq(xaAirVOpTag(scale), alSym("imm-i")) { return xaAirVOpArg1(scale) }; return 0 }()
	r2 := func() any {
		if (sk == 1) {
			return r1
		} else if (sk == 2) {
			return alCons(alCons(134, xaObjWasmI64Const(1, alHead(r1))), alTail(r1))
		} else if (sk == 4) {
			return alCons(alCons(134, xaObjWasmI64Const(2, alHead(r1))), alTail(r1))
		} else if (sk == 8) {
			return alCons(alCons(134, xaObjWasmI64Const(3, alHead(r1))), alTail(r1))
		} else {
			rs := xaBeWasmOp(scale, 126, nil, fx, alTail(r1), alHead(r1))
			return alCons(alCons(126, alHead(rs)), alTail(rs))
		}
	}()
	a2 := alCons(124, alHead(r2))
	r3 := func() any {
		if (alEq(xaAirVOpTag(off), alSym("imm-i")) && (xaAirVOpArg1(off) == 0)) {
			return alCons(a2, alTail(r2))
		} else {
			ro := xaBeWasmOp(off, 126, nil, fx, alTail(r2), a2)
			return alCons(alCons(124, alHead(ro)), alTail(ro))
		}
	}()
	return alCons(xaBeWasmChkAddr(nb, fx, alTail(r3), alHead(r3)), alTail(r3))
}

// Emit a typed load from the i32 address on the stack, leaving the value in its natural valtype.
func xaBeWasmLoadTy(ty any, acc any) any {
	return xaBeWasmLoadTyO(ty, 0, acc)
}

// xa-be-wasm-load-ty with static memarg offset mo.
func xaBeWasmLoadTyO(ty any, mo any, acc any) any {
	if alEqual(ty, "f64") {
		return xaObjWasmMem(43, 3, mo, acc)
	} else if alEqual(ty, "f32") {
		return xaObjWasmMem(42, 2, mo, acc)
	} else if alEqual(ty, "i32") {
		return xaObjWasmMem(52, 2, mo, acc)
	} else if alEqual(ty, "i16") {
		return xaObjWasmMem(50, 1, mo, acc)
	} else if alEqual(ty, "i8") {
		return xaObjWasmMem(48, 0, mo, acc)
	} else if alEqual(ty, "b1") {
		__th_1 := acc
		__th_2 := xaObjWasmMem(45, 0, mo, __th_1)
		__th_3 := xaObjWasmI32Const(0, __th_2)
		return xaObjWasmOp(71, __th_3)
	} else if alEqual(ty, "vec") {
		return xaObjWasmUleb(mo, xaObjWasmUleb(4, xaObjWasmUleb(0, alCons(253, acc))))
	} else {
		return xaObjWasmMem(41, 3, mo, acc)
	}
}

// Emit a typed store of (i32 address, value) on the stack.
func xaBeWasmStoreTy(ty any, acc any) any {
	return xaBeWasmStoreTyO(ty, 0, acc)
}

// xa-be-wasm-store-ty with static memarg offset mo.
func xaBeWasmStoreTyO(ty any, mo any, acc any) any {
	if alEqual(ty, "f64") {
		return xaObjWasmMem(57, 3, mo, acc)
	} else if alEqual(ty, "f32") {
		return xaObjWasmMem(56, 2, mo, acc)
	} else if alEqual(ty, "i32") {
		return xaObjWasmMem(62, 2, mo, acc)
	} else if alEqual(ty, "i16") {
		return xaObjWasmMem(61, 1, mo, acc)
	} else if alEqual(ty, "i8") {
		return xaObjWasmMem(60, 0, mo, acc)
	} else if alEqual(ty, "b1") {
		return xaObjWasmMem(58, 0, mo, acc)
	} else if alEqual(ty, "vec") {
		return xaObjWasmUleb(mo, xaObjWasmUleb(4, xaObjWasmUleb(11, alCons(253, acc))))
	} else {
		return xaObjWasmMem(55, 3, mo, acc)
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

// Spill the given val names to their shadow slots (skipping slot-resident vals, already written on definition).
func xaBeWasmSpill(names any, fx any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		nm := alHead(names)
		srm := alGet(fx, "slot-res")
		if ((!(srm == nil)) && (!(alGet(srm, nm) == nil))) {
			return xaBeWasmSpill(alTail(names), fx, acc)
		} else {
			k := alGet(alGet(fx, "slots"), nm)
			return xaBeWasmSpill(
				alTail(names),
				fx,
				func() any {
					__th_1 := acc
					__th_2 := xaObjWasmLocalGet(alGet(fx, "tsb"), __th_1)
					__th_3 := xaObjWasmLocalGet(xaBeWasmLoc(nm, fx), __th_2)
					return xaObjWasmMem(55, 3, alWrap((8 * k)), __th_3)
				}(),
			)
		}
	}
}

// Reload the given val names from their shadow slots (skipping slot-resident vals, always read directly from their slot).
func xaBeWasmReload(names any, fx any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		nm := alHead(names)
		srm := alGet(fx, "slot-res")
		if ((!(srm == nil)) && (!(alGet(srm, nm) == nil))) {
			return xaBeWasmReload(alTail(names), fx, acc)
		} else {
			k := alGet(alGet(fx, "slots"), nm)
			return xaBeWasmReload(
				alTail(names),
				fx,
				func() any {
					__th_1 := acc
					__th_2 := xaObjWasmLocalGet(alGet(fx, "tsb"), __th_1)
					__th_3 := xaObjWasmMem(41, 3, alWrap((8 * k)), __th_2)
					return xaObjWasmLocalSet(xaBeWasmLoc(nm, fx), __th_3)
				}(),
			)
		}
	}
}

// True when at least one name in `names` is NOT slot-resident (needs local spill/reload around a safepoint).
func xaBeWasmAnyLocalValP(names any, fx any) any {
	srm := alGet(fx, "slot-res")
	return xaBeWasmAnyLocalValLoop(names, srm)
}

// Tail-recursive check of xa-be-wasm-any-local-val-p.
func xaBeWasmAnyLocalValLoop(names any, srm any) any {
	if (names == nil) {
		return nil
	} else if ((srm == nil) || (alGet(srm, alHead(names)) == nil)) {
		return true
	} else {
		return xaBeWasmAnyLocalValLoop(alTail(names), srm)
	}
}

// Val names live across the safepoint at (bi, ii).
func xaBeWasmAcross(bi any, ii any, fx any) any {
	return alGet(alGet(fx, "across"), alWrap((alWrap((bi * 100000)) + ii)))
}

// The names of xs to spill at safepoint (bi, ii): those whose slot does not already hold their current local value
// on every path there (xa-be-wasm-ssync-skip), in order.
func xaBeWasmUnsynced(bi any, ii any, xs any, fx any) any {
	sk := alGet(alGet(fx, "ssync"), alWrap((alWrap((bi * 100000)) + ii)))
	if (sk == nil) {
		return xs
	} else {
		return xaBeWasmSsyncDrop(xs, sk, nil)
	}
}

// Names of xs that set map sk does not hold, in order.
func xaBeWasmSsyncDrop(xs any, sk any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (alGet(sk, alHead(xs)) == nil) {
		return xaBeWasmSsyncDrop(alTail(xs), sk, alCons(alHead(xs), acc))
	} else {
		return xaBeWasmSsyncDrop(alTail(xs), sk, acc)
	}
}

// Store each operand (as an i64 word) into consecutive stage slots starting at frame slot K.
func xaBeWasmStage(args any, j any, fx any, mc any, acc any) any {
	if (args == nil) {
		return alCons(acc, mc)
	} else {
		a0 := xaObjWasmLocalGet(alGet(fx, "tsb"), acc)
		r := xaBeWasmOp(alHead(args), 126, nil, fx, mc, a0)
		a1 := xaObjWasmMem(55, 3, alWrap((8 * alWrap((alGet(fx, "K") + j)))), alHead(r))
		return xaBeWasmStage(alTail(args), alWrap((j + 1)), fx, alTail(r), a1)
	}
}

// Push the i32 argv pointer of the stage area.
func xaBeWasmArgv32(fx any, acc any) any {
	__th_1 := acc
	__th_2 := xaObjWasmLocalGet(alGet(fx, "tsb"), __th_1)
	__th_3 := xaObjWasmI32Const(alWrap((8 * alGet(fx, "K"))), __th_2)
	return xaObjWasmOp(106, __th_3)
}

// Clear expired stage roots after their consumer returns, without disturbing the primary result.
func xaBeWasmClearStage(n any, fx any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		__th_1 := acc
		__th_2 := xaBeWasmArgv32(fx, __th_1)
		__th_3 := xaObjWasmI32Const(0, __th_2)
		__th_4 := xaObjWasmI32Const(alWrap((n * 8)), __th_3)
		return xaObjWasmMemoryFill(__th_4)
	}
}

// Store received results: primary (valtype pvt, or none) into dst 0, extras from $mv globals.
func xaBeWasmRecv(dsts any, pvt any, fixedN any, fx any, acc any) any {
	if (dsts == nil) {
		if (pvt == nil) {
			return acc
		} else {
			return xaObjWasmDrop(acc)
		}
	} else {
		a0 := func() any { if (pvt == nil) { return xaBeWasmSet(xaAirVDstName(alHead(dsts)), 126, fx, xaObjWasmI64Const(7, acc)) }; return xaBeWasmSet(xaAirVDstName(alHead(dsts)), pvt, fx, acc) }()
		return xaBeWasmRecvExtra(alTail(dsts), 1, fixedN, fx, a0)
	}
}

// Receive extra results k.. from $mv_k (guarded by $mvn unless the callee has a fixed result count > k).
func xaBeWasmRecvExtra(dsts any, k any, fixedN any, fx any, acc any) any {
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
		return xaBeWasmRecvExtra(alTail(dsts), alWrap((k + 1)), fixedN, fx, xaBeWasmSet(nm, 126, fx, a1))
	}
}

// Require explicit, fixed-arity returns; tail forwarding still uses the legacy result ABI.
func xaBeWasmNativeRetsP(blks any, i any, n any) any {
	if (i >= xaAirVNblks(blks)) {
		return true
	} else {
		tm := xaAirBlkTerm(xaAirVBlkAt(blks, i))
		op := alStr(xaAirTermOp(tm))
		return alAnd(
			func() any {
				if alEqual(op, "ret") {
					return (n == xaListLen(xaAirTermArgs(tm)))
				} else {
					return (alEqual(op, "br") ||
						alEqual(op, "jump") ||
						alEqual(op, "switch") ||
						alEqual(op, "trap") ||
						alEqual(op, "unreachable"))
				}
			}(),
			func() any {
				return xaBeWasmNativeRetsP(blks, alWrap((i + 1)), n)
			},
		)
	}
}

// Plan stack pops in reverse order; also collect destinations that need nil padding.
func xaBeWasmNativePops(vts any, ds any, acc any) any {
	if (vts == nil) {
		return alCons(acc, ds)
	} else {
		return xaBeWasmNativePops(
			alTail(vts),
			func() any { if (ds == nil) { return nil }; return alTail(ds) }(),
			alCons([]any{
				alHead(vts),
				func() any { if (ds == nil) { return nil }; return xaAirVDstName(alHead(ds)) }(),
			}, acc),
		)
	}
}

// Consume native results before any safepoint, rooting tagged results exactly as for single-result calls.
func xaBeWasmNativeRecv(pops any, fx any, acc any) any {
	if (pops == nil) {
		return acc
	} else {
		p := alHead(pops)
		return xaBeWasmNativeRecv(
			alTail(pops),
			fx,
			func() any { if (nth(1, p) == nil) { return xaObjWasmDrop(acc) }; return xaBeWasmSet(nth(1, p), alHead(p), fx, acc) }(),
		)
	}
}

// Pad missing fixed results without reading or mutating the legacy multiple-value state.
func xaBeWasmNativePad(ds any, k any, fx any, acc any) any {
	if ((ds == nil) || (k > 7)) {
		return acc
	} else {
		return xaBeWasmNativePad(
			alTail(ds),
			alWrap((k + 1)),
			fx,
			xaBeWasmSet(xaAirVDstName(alHead(ds)), 126, fx, xaObjWasmI64Const(7, acc)),
		)
	}
}

// Stash typed extra results into the legacy globals, leaving the primary result on the stack.
func xaBeWasmNativeToMv(vts any, k any, acc any) any {
	if (k <= 0) {
		return acc
	} else {
		return xaBeWasmNativeToMv(
			alTail(vts),
			alWrap((k - 1)),
			xaObjWasmGlobalSet(xaBeWasmGMv(k), xaBeWasmConv(alHead(vts), 126, acc)),
		)
	}
}

// Bridge native results at legacy tail calls, closure thunks, and generated entry points.
func xaBeWasmCallLegacy(info any, acc any) any {
	if (!(alTruthy(nth(4, info)))) {
		return acc
	} else {
		vts := xaBeWasmInfoRvts(info)
		n := xaListLen(vts)
		__th_1 := acc
		__th_2 := xaBeWasmNativeToMv(reverse(vts), alWrap((n - 1)), __th_1)
		__th_3 := xaObjWasmI32Const(n, __th_2)
		return xaObjWasmGlobalSet(xaBeWasmGMvn(), __th_3)
	}
}

// Actual Wasm result vector of a callable, including all fixed native results when enabled.
func xaBeWasmInfoRvts(info any) any {
	if alTruthy(nth(4, info)) {
		return xaBeWasmTysToVts(nth(2, info), nil)
	} else {
		return xaBeWasmResVts(nth(2, info))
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
func xaBeWasmEmitCallCore(nm any, cargs any, fx any, mc any, acc any) any {
	info := xaBeWasmFnInfo(nm, mc)
	if (info == nil) {
		panic(alCat("unsupported on wasm32: call to unknown function ", alStr(nm)))
	} else if alTruthy(xaBeWasmVariadicP(nm, mc)) {
		r := xaBeWasmStage(cargs, 0, fx, mc, acc)
		a1 := func() any {
			__th_1 := alHead(r)
			__th_2 := xaObjWasmI64Const(xaListLen(cargs), __th_1)
			__th_3 := xaBeWasmArgv32(fx, __th_2)
			__th_4 := xaObjWasmOp(173, __th_3)
			return xaObjWasmCall(nth(0, info), __th_4)
		}()
		return []any{xaBeWasmClearStage(xaListLen(cargs), fx, a1), alTail(r), xaBeWasmInfoRvt(info), info}
	} else {
		pv := xaBeWasmInfoPvts(info)
		_ = func() any { if (!(xaListLen(pv) == xaListLen(cargs))) { return func() any { panic(alCat("xa-be-wasm: arity mismatch calling ", alCat(alStr(nm), alCat(" from ", alStr(alGet(fx, "name")))))) }() }; return true }()
		r := xaBeWasmOps(cargs, pv, fx, mc, acc)
		return []any{xaObjWasmCall(nth(0, info), alHead(r)), alTail(r), xaBeWasmInfoRvt(info), info}
	}
}

// Lower call / call.u / call.rt: inline hot writable/nursery probes when eligible, else spill, call, receive, reload.
func xaBeWasmEmitCall(ins any, bi any, ii any, fx any, mc any, acc any) any {
	inl := xaBeWasmEmitCallInline(ins, bi, fx, mc, acc)
	if (!(inl == nil)) {
		return inl
	} else {
		args := xaAirInstArgs(ins)
		nm := xaAirVCalleeName(args)
		sp := xaBeWasmSafepointP(ins, alGet(mc, "nogc"))
		xs := func() any { if alTruthy(sp) { return xaBeWasmAcross(bi, ii, fx) }; return nil }()
		a0 := xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx, acc)
		cr := xaBeWasmEmitCallCore(nm, alTail(args), fx, mc, a0)
		info := nth(3, cr)
		ds := xaAirInstDsts(ins)
		a1 := func() any {
			if alTruthy(nth(4, info)) {
				p := xaBeWasmNativePops(xaBeWasmInfoRvts(info), ds, nil)
				return xaBeWasmNativePad(
					alTail(p),
					xaBeWasmInfoNres(info),
					fx,
					xaBeWasmNativeRecv(alHead(p), fx, nth(0, cr)),
				)
			} else {
				return xaBeWasmRecv(ds, nth(2, cr), xaBeWasmInfoNres(info), fx, nth(0, cr))
			}
		}()
		return alCons(xaBeWasmReload(xs, fx, a1), nth(1, cr))
	}
}

// Push the closure-call operands (env, argv, argc, table index) for closure operand `clo` with staged args.
func xaBeWasmCloCallee(clo any, argc any, tailP any, fx any, mc any, acc any) any {
	r := xaBeWasmOp(clo, 126, nil, fx, mc, acc)
	ta := alGet(fx, "ta")
	a1 := xaBeWasmAsm(
		alHead(r),
		ltee(ta),
		i64(7),
		op(131),
		i64(4),
		op(82),
		if_(64),
		call(nth(0, xaBeWasmFnInfo("rt_err_notfn", mc))),
		unreach(),
		end(),
		lget(ta),
		xaBeWasmCloArgv(tailP, fx),
		i32(argc),
		xaBeWasmLoadCloIndex(ta, fx, mc),
	)
	return alCons(a1, alTail(r))
}

// Tail calls use a dedicated handoff buffer; ordinary calls retain their counted shadow frame.
func xaBeWasmCloArgv(tailP any, fx any, acc any) any {
	if alTruthy(tailP) {
		return xaBeWasmAddr32("rt_wasm_tail_argv", 0, acc)
	} else {
		return xaBeWasmArgv32(fx, acc)
	}
}

// Lower call.clo / h.mv.call through the uniform closure signature.
func xaBeWasmEmitCallClo(ins any, bi any, ii any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	cargs := alTail(args)
	xs := xaBeWasmAcross(bi, ii, fx)
	a0 := xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx, acc)
	r1 := xaBeWasmStage(cargs, 0, fx, mc, a0)
	r2 := xaBeWasmCloCallee(alHead(args), xaListLen(cargs), nil, fx, alTail(r1), alHead(r1))
	a3 := xaObjWasmCallIndirect(xaBeWasmCloType(), alHead(r2))
	a4 := xaBeWasmRecv(xaAirInstDsts(ins), 126, nil, fx, xaBeWasmClearStage(xaListLen(cargs), fx, a3))
	return alCons(xaBeWasmReload(xs, fx, a4), alTail(r2))
}

// Lower l.alloc: outlined bump fast path via `__wasm_alloc_hdr` (empty live-set) or `__wasm_try_alloc`, storing hdr.
func xaBeWasmEmitAlloc(ins any, bi any, ii any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	opN := nth(0, args)
	opH := nth(1, args)
	xs := xaBeWasmAcross(bi, ii, fx)
	ta := alGet(fx, "ta")
	tb := alGet(fx, "tb")
	immP := xaBeWasmAllocImmP(opN)
	tryInfo := xaBeWasmFnInfo("__wasm_try_alloc", mc)
	hdrInfo := xaBeWasmFnInfo("__wasm_alloc_hdr", mc)
	slowIdx := nth(0, xaBeWasmFnInfo("rt_alloc_slow", mc))
	if (alTruthy(immP) &&
		alEq(xaAirVOpTag(opH), alSym("imm-i")) &&
		(!(alTruthy(xaBeWasmAnyLocalValP(xs, fx)))) &&
		(!(hdrInfo == nil))) {
		sz := xaBeWasmAlign(xaAirVOpArg1(opN), 8)
		r1 := xaBeWasmOp(opH, 126, nil, fx, mc, xaObjWasmI64Const(sz, acc))
		return alCons(xaBeWasmSet(
			xaAirVDstName(alHead(xaAirInstDsts(ins))),
			126,
			fx,
			xaObjWasmCall(nth(0, hdrInfo), alHead(r1)),
		), alTail(r1))
	} else {
		r0 := func() any {
			if alTruthy(immP) {
				sz := xaBeWasmAlign(xaAirVOpArg1(opN), 8)
				if (!(tryInfo == nil)) {
					return alCons(xaBeWasmAsm(
						acc,
						i64(sz),
						call(nth(0, tryInfo)),
						ltee(tb),
						op(80),
						if_(64),
						xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx),
						i64(sz),
						call(slowIdx),
						lset(tb),
						xaBeWasmReload(xs, fx),
						end(),
						lget(tb),
					), mc)
				} else {
					return alCons(xaBeWasmAsm(
						acc,
						gget(xaBeWasmGHp()),
						i64(sz),
						op(124),
						ltee(ta),
						gget(xaBeWasmGHl()),
						op(88),
						gget(xaBeWasmGGcStress()),
						op(69),
						op(113),
						if_(126),
						gget(xaBeWasmGHp()),
						lget(ta),
						gset(xaBeWasmGHp()),
						else_(),
						xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx),
						i64(sz),
						call(slowIdx),
						xaBeWasmReload(xs, fx),
						end(),
					), mc)
				}
			} else {
				a1 := xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx, acc)
				r := xaBeWasmOp(opN, 126, nil, fx, mc, a1)
				return alCons(xaBeWasmReload(xs, fx, xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_alloc", mc)), alHead(r))), alTail(r))
			}
		}()
		a2 := xaBeWasmAsm(alHead(r0), ltee(tb), op(167))
		r3 := xaBeWasmOp(opH, 126, nil, fx, alTail(r0), a2)
		a4 := xaBeWasmAsm(alHead(r3), mem(55, 3, 0), lget(tb))
		return alCons(xaBeWasmSet(xaAirVDstName(alHead(xaAirInstDsts(ins))), 126, fx, a4), alTail(r3))
	}
}

// Lower l.alloc.fill N HDR v: allocate through rt_alloc, store the header, then fill and barrier via rt_wasm_alloc_fill.
func xaBeWasmEmitAllocFill(ins any, bi any, ii any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	opN := nth(0, args)
	opH := nth(1, args)
	opV := nth(2, args)
	xs := xaBeWasmAcross(bi, ii, fx)
	tb := alGet(fx, "tb")
	vfill := alAnd(
		alEq(xaAirVOpTag(opV), alSym("var")),
		func() any {
			return xaBeWasmValP(xaAirVOpArg1(opV), alGet(fx, "lvtbl"))
		},
	)
	wbs := func() any { if (alEq(xaAirVOpTag(opH), alSym("imm-i")) && (alMod(xaAirVOpArg1(opH), 256) == 104)) { return 16 }; return 8 }()
	a1 := xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx, acc)
	r1 := xaBeWasmOp(opN, 126, nil, fx, mc, a1)
	a2 := func() any {
		__th_1 := alHead(r1)
		__th_2 := xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_alloc", mc)), __th_1)
		__th_3 := xaBeWasmReload(xs, fx, __th_2)
		__th_4 := xaObjWasmLocalTee(tb, __th_3)
		return xaObjWasmOp(167, __th_4)
	}()
	r2 := xaBeWasmOp(opH, 126, nil, fx, alTail(r1), a2)
	a3 := xaObjWasmLocalGet(tb, xaObjWasmMem(55, 3, 0, alHead(r2)))
	r3 := xaBeWasmOp(opN, 126, nil, fx, alTail(r2), a3)
	r4 := xaBeWasmOp(opV, 126, vfill, fx, alTail(r3), alHead(r3))
	a5 := func() any {
		__th_1 := alHead(r4)
		__th_2 := xaObjWasmI64Const(wbs, __th_1)
		__th_3 := xaObjWasmI64Const(func() any { if alTruthy(vfill) { return 1 }; return 0 }(), __th_2)
		__th_4 := xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_wasm_alloc_fill", alTail(r4))), __th_3)
		return xaObjWasmLocalGet(tb, __th_4)
	}()
	return alCons(xaBeWasmSet(xaAirVDstName(alHead(xaAirInstDsts(ins))), 126, fx, a5), alTail(r4))
}

// Lower h.clo.new: static closure for capture-free functions, else rt_alloc_clo + capture stores with barriers.
func xaBeWasmEmitCloNew(ins any, bi any, ii any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	fname := xaAirVCalleeName(args)
	envs := alTail(args)
	dname := xaAirVDstName(alHead(xaAirInstDsts(ins)))
	if (envs == nil) {
		clbl := xaBeA64CloLbl(fname, alGet(fx, "flm"))
		if (clbl == nil) {
			panic(alCat("unsupported on wasm32: unknown builtin closure ", alStr(fname)))
		} else {
			return alCons(xaBeWasmSet(dname, 126, fx, xaBeWasmAddr64(clbl, 4, acc)), mc)
		}
	} else {
		nenv := xaListLen(envs)
		h := alGet(alGet(fx, "flm"), fname)
		arity := func() any { if (h == nil) { return 0 }; return nth(2, h) }()
		tnm := func() any { if ((!(xaBeWasmFnInfo(fname, mc) == nil)) || (h == nil)) { return fname }; return xaBeWasmCodeLblName(nth(0, h), mc) }()
		tfnm := func() any { if (tnm == nil) { return fname }; return tnm }()
		xs := xaBeWasmAcross(bi, ii, fx)
		tb := alGet(fx, "tb")
		a1 := func() any {
			__th_1 := acc
			__th_2 := xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx, __th_1)
			__th_3 := alCons([]any{alSym("tslot"), tfnm}, __th_2)
			__th_4 := xaObjWasmI64Const(arity, __th_3)
			__th_5 := xaObjWasmI64Const(nenv, __th_4)
			__th_6 := xaObjWasmI64Const(7, __th_5)
			__th_7 := xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_alloc_clo", mc)), __th_6)
			__th_8 := xaBeWasmReload(xs, fx, __th_7)
			return xaObjWasmLocalSet(tb, __th_8)
		}()
		r := xaBeWasmCloFill(envs, 0, fx, mc, a1)
		return alCons(xaBeWasmSet(dname, 126, fx, xaObjWasmLocalGet(tb, alHead(r))), alTail(r))
	}
}

// Store closure captures at tagged offset 36+8i through `rt_rem_slot` (which stores and records 2-gen/arena barriers).
func xaBeWasmCloFill(envs any, i any, fx any, mc any, acc any) any {
	if (envs == nil) {
		return alCons(acc, mc)
	} else {
		tb := alGet(fx, "tb")
		off := alWrap((36 + alWrap((8 * i))))
		a0 := func() any {
			__th_1 := acc
			__th_2 := xaObjWasmLocalGet(tb, __th_1)
			__th_3 := xaObjWasmI64Const(off, __th_2)
			return xaObjWasmOp(124, __th_3)
		}()
		r := xaBeWasmOp(alHead(envs), 126, nil, fx, mc, a0)
		a2 := xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_rem_slot", mc)), alHead(r))
		return xaBeWasmCloFill(alTail(envs), alWrap((i + 1)), fx, alTail(r), a2)
	}
}

// Push both operands of a binary op converted to valtype vt.
func xaBeWasmOp2(args any, vt any, fx any, mc any, acc any) any {
	r0 := xaBeWasmOp(nth(0, args), vt, nil, fx, mc, acc)
	return xaBeWasmOp(nth(1, args), vt, nil, fx, alTail(r0), alHead(r0))
}

// Lower a two-operand integer ALU op (delegates to `xa-be-wasm-push-alu` for `& 0xffffffff` and `+/- 0` peepholes).
func xaBeWasmAlu(ins any, op64 any, op32 any, fx any, mc any, acc any) any {
	dn := xaAirVDstName(alHead(xaAirInstDsts(ins)))
	r := xaBeWasmPushAlu(ins, op64, op32, fx, mc, acc)
	return alCons(xaBeWasmSet(dn, nth(2, r), fx, nth(0, r)), nth(1, r))
}

// Operand valtype used for an integer compare (i32 when an operand is a b1 value).
func xaBeWasmCmpVt(args any, fx any) any {
	a := nth(0, args)
	b := nth(1, args)
	if ((alEq(xaAirVOpTag(a), alSym("var")) && (xaBeWasmLvt(xaAirVOpArg1(a), fx) == 127)) ||
		(alEq(xaAirVOpTag(b), alSym("var")) && (xaBeWasmLvt(xaAirVOpArg1(b), fx) == 127))) {
		return 127
	} else {
		return 126
	}
}

// Lower an integer compare producing b1 (uses `xa-be-wasm-push-cmp` for 1-byte `i64.eqz`/`i32.eqz`).
func xaBeWasmCmp(ins any, op64 any, op32 any, fx any, mc any, acc any) any {
	r := xaBeWasmPushCmp(alStr(xaAirInstOp(ins)), xaAirInstArgs(ins), nil, fx, mc, acc)
	dn := xaAirVDstName(alHead(xaAirInstDsts(ins)))
	return alCons(xaBeWasmSet(dn, 127, fx, alHead(r)), alTail(r))
}

// Lower l.shl/l.shr/l.sar with the AArch64 kit's narrow-type semantics (pre-extend for right shifts, re-wrap).
func xaBeWasmShift(ins any, kind any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	d := alHead(xaAirInstDsts(ins))
	dt := xaBeWasmTyname(xaAirVDstType(d))
	r0 := xaBeWasmOp(nth(0, args), 126, nil, fx, mc, acc)
	zm := xaBeWasmZmask(dt)
	a1 := func() any {
		if (alEqual(kind, "shr") && (!(zm == nil))) {
			return alCons(131, xaObjWasmI64Const(zm, alHead(r0)))
		} else {
			return alHead(r0)
		}
	}()
	r1 := xaBeWasmOp(nth(1, args), 126, nil, fx, alTail(r0), a1)
	opc := func() any {
		if alEqual(kind, "shl") {
			return 134
		} else if alEqual(kind, "shr") {
			return 136
		} else {
			return 135
		}
	}()
	return alCons(xaBeWasmSet(xaAirVDstName(d), 126, fx, xaBeWasmWrap(dt, alCons(opc, alHead(r1)))), alTail(r1))
}

// Detect signed overflow by shifting the wrapped product back, avoiding division for positive powers of two.
func xaBeWasmMulPow2Ovf(ins any, k any, fx any, mc any, acc any) any {
	r := xaBeWasmOp(alHead(xaAirInstArgs(ins)), 126, nil, fx, mc, acc)
	ds := xaAirInstDsts(ins)
	x := alGet(fx, "ta")
	p := alGet(fx, "tc")
	a := xaBeWasmAsm(alHead(r), ltee(x), i64(k), op(134), ltee(p), i64(k), op(135), lget(x), op(82))
	a1 := func() any { if (alTail(ds) == nil) { return xaObjWasmDrop(a) }; return xaBeWasmSet(xaAirVDstName(nth(1, ds)), 127, fx, a) }()
	return alCons(xaBeWasmSet(xaAirVDstName(alHead(ds)), 126, fx, xaObjWasmLocalGet(p, a1)), alTail(r))
}

// Avoid the generic multiply/divide overflow check for hot fixnum boxing and other constant shifts.
func xaBeWasmMulOvf(ins any, fx any, mc any, acc any) any {
	b := nth(1, xaAirInstArgs(ins))
	k := func() any { if alEq(xaAirVOpTag(b), alSym("imm-i")) { return xaAirOptU64Pow2Exp(xaAirVOpArg1(b)) }; return -1 }()
	if ((k > 0) && (k < 63)) {
		return xaBeWasmMulPow2Ovf(ins, k, fx, mc, acc)
	} else {
		return xaBeWasmOvf(ins, "mul", fx, mc, acc)
	}
}

// Lower overflow-checked and carry ops producing (result, flag).
func xaBeWasmOvf(ins any, kind any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	rn := xaAirVDstName(nth(0, dsts))
	fn0 := func() any { if (xaListLen(dsts) >= 2) { return xaAirVDstName(nth(1, dsts)) }; return nil }()
	ta := alGet(fx, "ta")
	tb := alGet(fx, "tb")
	tc := alGet(fx, "tc")
	r0 := xaBeWasmOp(nth(0, args), 126, nil, fx, mc, acc)
	a0 := xaObjWasmLocalSet(ta, alHead(r0))
	r1 := xaBeWasmOp(nth(1, args), 126, nil, fx, alTail(r0), a0)
	a1 := xaObjWasmLocalSet(tb, alHead(r1))
	a2 := xaBeWasmStrCase(
		kind,
		"add"(
			xaBeWasmAsm(
				a1,
				lget(ta),
				lget(tb),
				op(124),
				ltee(tc),
				lget(ta),
				op(133),
				lget(tc),
				lget(tb),
				op(133),
				op(131),
				i64(0),
				op(83),
			),
		),
		"sub"(
			xaBeWasmAsm(
				a1,
				lget(ta),
				lget(tb),
				op(125),
				lset(tc),
				lget(ta),
				lget(tb),
				op(133),
				lget(ta),
				lget(tc),
				op(133),
				op(131),
				i64(0),
				op(83),
			),
		),
		"addc"(xaBeWasmAsm(a1, lget(ta), lget(tb), op(124), ltee(tc), lget(ta), op(84))),
		"subc"(xaBeWasmAsm(a1, lget(ta), lget(tb), op(125), lset(tc), lget(ta), lget(tb), op(84))),
		else_(
			xaBeWasmAsm(
				a1,
				lget(ta),
				lget(tb),
				op(126),
				lset(tc),
				lget(ta),
				op(80),
				if_(127),
				i32(0),
				else_(),
				lget(ta),
				i64(-1),
				op(81),
				if_(127),
				lget(tb),
				i64(-9223372036854775808),
				op(81),
				else_(),
				lget(tc),
				lget(ta),
				op(127),
				lget(tb),
				op(82),
				end(),
				end(),
			),
		),
	)
	a3 := func() any { if (fn0 == nil) { return xaObjWasmDrop(a2) }; return xaBeWasmSet(fn0, 127, fx, a2) }()
	a4 := xaBeWasmSet(rn, 126, fx, xaObjWasmLocalGet(tc, a3))
	return alCons(a4, alTail(r1))
}

// Lower l.sdiv/l.udiv/l.srem/l.urem via compact constant-divisor fast path or outlined stubs.
func xaBeWasmDivrem(ins any, kind any, fx any, mc any, acc any) any {
	return xaBeWasmDivremDiet(ins, kind, fx, mc, acc)
}

// Inline fallback for l.sdiv/l.udiv/l.srem/l.urem when outlined stubs are absent (unit fixtures).
func xaBeWasmDivremFallback(ins any, kind any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	d := alHead(xaAirInstDsts(ins))
	dt := xaBeWasmTyname(xaAirVDstType(d))
	zm := xaBeWasmZmask(dt)
	unsigned := (alEqual(kind, "udiv") || alEqual(kind, "urem"))
	ta := alGet(fx, "ta")
	tb := alGet(fx, "tb")
	r0 := xaBeWasmOp(nth(0, args), 126, nil, fx, mc, acc)
	a0 := xaObjWasmLocalSet(ta, xaBeWasmDivremNorm(unsigned, dt, zm, alHead(r0)))
	r1 := xaBeWasmOp(nth(1, args), 126, nil, fx, alTail(r0), a0)
	a1 := xaObjWasmLocalSet(tb, xaBeWasmDivremNorm(unsigned, dt, zm, alHead(r1)))
	a2 := xaBeWasmAsm(
		a1,
		lget(tb),
		op(80),
		if_(64),
		call(nth(0, xaBeWasmFnInfo("rt_div_zero", mc))),
		unreach(),
		end(),
	)
	a3 := xaBeWasmStrCase(
		kind,
		"udiv"(xaBeWasmAsm(a2, lget(ta), lget(tb), op(128))),
		"urem"(xaBeWasmAsm(a2, lget(ta), lget(tb), op(130))),
		else_(
			xaBeWasmAsm(
				a2,
				lget(tb),
				i64(-1),
				op(81),
				if_(126),
				i64(0),
				lget(ta),
				op(125),
				xaBeWasmSdivM1Fix(kind),
				else_(),
				lget(ta),
				lget(tb),
				op(func() any { if alEqual(kind, "sdiv") { return 127 }; return 129 }()),
				end(),
			),
		),
	)
	return alCons(xaBeWasmSet(xaAirVDstName(d), 126, fx, xaBeWasmWrap(dt, a3)), alTail(r1))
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
func xaBeWasmFbin(ins any, o64 any, o32 any, fx any, mc any, acc any) any {
	d := alHead(xaAirInstDsts(ins))
	f32p := alEqual(xaBeWasmTyname(xaAirVDstType(d)), "f32")
	vt := func() any { if alTruthy(f32p) { return 125 }; return 124 }()
	r := xaBeWasmOp2(xaAirInstArgs(ins), vt, fx, mc, acc)
	return alCons(xaBeWasmSet(
		xaAirVDstName(d),
		vt,
		fx,
		alCons(func() any { if alTruthy(f32p) { return o32 }; return o64 }(), alHead(r)),
	), alTail(r))
}

// Lower l.fmin / l.fmax (exact `(a < b) ? a : b` / `(a > b) ? a : b`) as `select a b (f64.lt|f64.gt a b)`: the
// ordered compare is false on NaN, so NaN and equal (signed-zero) operands pick `b` as on x86-64 and AArch64 (never
// the NaN-propagating, zero-ordering `f64.min` / `f64.max`).
func xaBeWasmFminmax(ins any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	d := alHead(xaAirInstDsts(ins))
	tf := alGet(fx, "tf")
	tf2 := alGet(fx, "tf2")
	r0 := xaBeWasmOp(nth(0, args), 124, nil, fx, mc, acc)
	a0 := xaObjWasmLocalSet(tf, alHead(r0))
	r1 := xaBeWasmOp(nth(1, args), 124, nil, fx, alTail(r0), a0)
	a1 := xaObjWasmLocalSet(tf2, alHead(r1))
	ab := xaObjWasmLocalGet(tf2, xaObjWasmLocalGet(tf, a1))
	cmp := alCons(func() any { if alEqual(alStr(xaAirInstOp(ins)), "l.fmin") { return 99 }; return 100 }(), xaObjWasmLocalGet(tf2, xaObjWasmLocalGet(tf, ab)))
	return alCons(xaBeWasmSet(xaAirVDstName(d), 124, fx, xaObjWasmSelect(cmp)), alTail(r1))
}

// Lower l.fcmp (pred a b) producing b1 (delegates to stack-direct `xa-be-wasm-fcmp-diet`).
func xaBeWasmFcmp(ins any, fx any, mc any, acc any) any {
	return xaBeWasmFcmpDiet(ins, fx, mc, acc)
}

// AIR type name of an operand (vars from the value table, immediates by tag).
func xaBeWasmOpty(op any, fx any) any {
	if alEq(xaAirVOpTag(op), alSym("var")) {
		return xaBeWasmVty(xaAirVOpArg1(op), alGet(fx, "valtbl"))
	} else {
		return xaBeWasmTyname(xaAirVOpType(op, nil))
	}
}

// Lower a plain move-like op (val.bits, ptr<->i64, refine, fix.word with tag0) into the destination.
func xaBeWasmMove(ins any, fx any, mc any, acc any) any {
	d := alHead(xaAirInstDsts(ins))
	dn := xaAirVDstName(d)
	vt := xaBeWasmLvt(dn, fx)
	r := xaBeWasmOp(alHead(xaAirInstArgs(ins)), vt, nil, fx, mc, acc)
	return alCons(xaBeWasmSet(dn, vt, fx, alHead(r)), alTail(r))
}

// Name of the specialized 1-arg 64-bit load helper for constant offset `k`, or nil.
func xaBeWasmLd64OffStub(k any) any {
	if (k == 0) {
		return "__wasm_ld64"
	} else if (k == -5) {
		return "__wasm_ld64_m5"
	} else if (k == 3) {
		return "__wasm_ld64_3"
	} else if (k == 6) {
		return "__wasm_ld64_6"
	} else if (k == 7) {
		return "__wasm_ld64_7"
	} else if (k == 8) {
		return "__wasm_ld64_8"
	} else if (k == 11) {
		return "__wasm_ld64_11"
	} else if (k == 14) {
		return "__wasm_ld64_14"
	} else if (k == 15) {
		return "__wasm_ld64_15"
	} else if (k == 16) {
		return "__wasm_ld64_16"
	} else if (k == 19) {
		return "__wasm_ld64_19"
	} else if (k == 24) {
		return "__wasm_ld64_24"
	} else if (k == 27) {
		return "__wasm_ld64_27"
	} else {
		return nil
	}
}

// Name of the specialized 2-arg 64-bit store helper for constant offset `k`, or nil.
func xaBeWasmSt64OffStub(k any) any {
	if (k == 0) {
		return "__wasm_st64"
	} else if (k == 8) {
		return "__wasm_st64_8"
	} else if (k == 16) {
		return "__wasm_st64_16"
	} else if (k == 24) {
		return "__wasm_st64_24"
	} else if (k == 32) {
		return "__wasm_st64_32"
	} else {
		return nil
	}
}

// Lower l.load family: (type T) base off. Outlines 64-bit and i8 loads to low-index helpers.
func xaBeWasmEmitLoad(ins any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	rest := func() any { if (ty == nil) { return args }; return alTail(args) }()
	d := alHead(xaAirInstDsts(ins))
	mty := func() any { if (ty == nil) { return xaBeWasmTyname(xaAirVDstType(d)) }; return ty }()
	off := func() any { if pairp(alTail(rest)) { return nth(1, rest) }; return []any{alSym("imm-i"), 0} }()
	ldInfo := xaBeWasmFnInfo("__wasm_ld64_o", mc)
	ld8Info := xaBeWasmFnInfo("__wasm_ld8_o", mc)
	chkP := (!(xaBeWasmFnInfo("__wasm_chk8", mc) == nil))
	if ((!(ldInfo == nil)) && (xaBeWasmMemVt(mty) == 126) && (xaBeWasmMemWidth(mty) == 8)) {
		spec := func() any { if alEq(xaAirVOpTag(off), alSym("imm-i")) { return xaBeWasmLd64OffStub(xaAirVOpArg1(off)) }; return nil }()
		r0 := xaBeWasmOp(nth(0, rest), 126, nil, fx, mc, acc)
		if (!(spec == nil)) {
			return alCons(xaBeWasmSet(
				xaAirVDstName(d),
				126,
				fx,
				xaObjWasmCall(xaBeWasmFidx(spec, alTail(r0)), alHead(r0)),
			), alTail(r0))
		} else {
			r1 := xaBeWasmOp(off, 126, nil, fx, alTail(r0), alHead(r0))
			return alCons(xaBeWasmSet(xaAirVDstName(d), 126, fx, xaObjWasmCall(nth(0, ldInfo), alHead(r1))), alTail(r1))
		}
	} else if ((!(ld8Info == nil)) && alEqual(mty, "i8")) {
		r0 := xaBeWasmOp(nth(0, rest), 126, nil, fx, mc, acc)
		if (alEq(xaAirVOpTag(off), alSym("imm-i")) && (xaAirVOpArg1(off) == 0)) {
			return alCons(xaBeWasmSet(
				xaAirVDstName(d),
				126,
				fx,
				xaObjWasmCall(xaBeWasmFidx("__wasm_ld8", alTail(r0)), alHead(r0)),
			), alTail(r0))
		} else {
			r1 := xaBeWasmOp(off, 126, nil, fx, alTail(r0), alHead(r0))
			return alCons(xaBeWasmSet(xaAirVDstName(d), 126, fx, xaObjWasmCall(nth(0, ld8Info), alHead(r1))), alTail(r1))
		}
	} else if ((!(xaBeWasmFnInfo("__wasm_ld32_o", mc) == nil)) && alEqual(mty, "i32")) {
		r0 := xaBeWasmOp(nth(0, rest), 126, nil, fx, mc, acc)
		if (alEq(xaAirVOpTag(off), alSym("imm-i")) && (xaAirVOpArg1(off) == 0)) {
			return alCons(xaBeWasmSet(
				xaAirVDstName(d),
				126,
				fx,
				xaObjWasmCall(xaBeWasmFidx("__wasm_ld32", alTail(r0)), alHead(r0)),
			), alTail(r0))
		} else {
			r1 := xaBeWasmOp(off, 126, nil, fx, alTail(r0), alHead(r0))
			return alCons(xaBeWasmSet(
				xaAirVDstName(d),
				126,
				fx,
				xaObjWasmCall(xaBeWasmFidx("__wasm_ld32_o", alTail(r1)), alHead(r1)),
			), alTail(r1))
		}
	} else if alTruthy(chkP) {
		r := xaBeWasmAddr(nth(0, rest), off, xaBeWasmMemWidth(mty), fx, mc, acc)
		return alCons(xaBeWasmSet(xaAirVDstName(d), xaBeWasmMemVt(mty), fx, xaBeWasmLoadTy(mty, alHead(r))), alTail(r))
	} else {
		r := xaBeWasmAddrB(nth(0, rest), off, xaBeWasmMemWidth(mty), fx, mc, acc)
		return alCons(xaBeWasmSet(
			xaAirVDstName(d),
			xaBeWasmMemVt(mty),
			fx,
			xaBeWasmLoadTyO(mty, xaBeWasmMoff(off), alHead(r)),
		), alTail(r))
	}
}

// Lower l.store family: (type T) base off val. Outlines 64-bit and i8 stores to low-index helpers.
func xaBeWasmEmitStore(ins any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	rest := func() any { if (ty == nil) { return args }; return alTail(args) }()
	off := nth(1, rest)
	vop := nth(2, rest)
	mty := func() any { if (ty == nil) { return xaBeWasmOpty(vop, fx) }; return ty }()
	stInfo := xaBeWasmFnInfo("__wasm_st64_o", mc)
	st8Info := xaBeWasmFnInfo("__wasm_st8_o", mc)
	chkP := (!(xaBeWasmFnInfo("__wasm_chk8", mc) == nil))
	if ((!(stInfo == nil)) && (xaBeWasmMemVt(mty) == 126) && (xaBeWasmMemWidth(mty) == 8)) {
		spec := func() any { if alEq(xaAirVOpTag(off), alSym("imm-i")) { return xaBeWasmSt64OffStub(xaAirVOpArg1(off)) }; return nil }()
		r0 := xaBeWasmOp(nth(0, rest), 126, nil, fx, mc, acc)
		if (!(spec == nil)) {
			r1 := xaBeWasmOp(vop, 126, nil, fx, alTail(r0), alHead(r0))
			return alCons(xaObjWasmCall(xaBeWasmFidx(spec, alTail(r1)), alHead(r1)), alTail(r1))
		} else {
			r1 := xaBeWasmOp(off, 126, nil, fx, alTail(r0), alHead(r0))
			r2 := xaBeWasmOp(vop, 126, nil, fx, alTail(r1), alHead(r1))
			return alCons(xaObjWasmCall(nth(0, stInfo), alHead(r2)), alTail(r2))
		}
	} else if ((!(st8Info == nil)) && alEqual(mty, "i8")) {
		r0 := xaBeWasmOp(nth(0, rest), 126, nil, fx, mc, acc)
		if (alEq(xaAirVOpTag(off), alSym("imm-i")) && (xaAirVOpArg1(off) == 0)) {
			r1 := xaBeWasmOp(vop, 126, nil, fx, alTail(r0), alHead(r0))
			return alCons(xaObjWasmCall(xaBeWasmFidx("__wasm_st8", alTail(r1)), alHead(r1)), alTail(r1))
		} else {
			r1 := xaBeWasmOp(off, 126, nil, fx, alTail(r0), alHead(r0))
			r2 := xaBeWasmOp(vop, 126, nil, fx, alTail(r1), alHead(r1))
			return alCons(xaObjWasmCall(nth(0, st8Info), alHead(r2)), alTail(r2))
		}
	} else if ((!(xaBeWasmFnInfo("__wasm_st32_o", mc) == nil)) && alEqual(mty, "i32")) {
		r0 := xaBeWasmOp(nth(0, rest), 126, nil, fx, mc, acc)
		if (alEq(xaAirVOpTag(off), alSym("imm-i")) && (xaAirVOpArg1(off) == 0)) {
			r1 := xaBeWasmOp(vop, 126, nil, fx, alTail(r0), alHead(r0))
			return alCons(xaObjWasmCall(xaBeWasmFidx("__wasm_st32", alTail(r1)), alHead(r1)), alTail(r1))
		} else {
			r1 := xaBeWasmOp(off, 126, nil, fx, alTail(r0), alHead(r0))
			r2 := xaBeWasmOp(vop, 126, nil, fx, alTail(r1), alHead(r1))
			return alCons(xaObjWasmCall(xaBeWasmFidx("__wasm_st32_o", alTail(r2)), alHead(r2)), alTail(r2))
		}
	} else if alTruthy(chkP) {
		r0 := xaBeWasmAddr(nth(0, rest), off, xaBeWasmMemWidth(mty), fx, mc, acc)
		r1 := xaBeWasmOp(vop, xaBeWasmMemVt(mty), nil, fx, alTail(r0), alHead(r0))
		return alCons(xaBeWasmStoreTy(mty, alHead(r1)), alTail(r1))
	} else {
		r0 := xaBeWasmAddrB(nth(0, rest), off, xaBeWasmMemWidth(mty), fx, mc, acc)
		r1 := xaBeWasmOp(vop, xaBeWasmMemVt(mty), nil, fx, alTail(r0), alHead(r0))
		return alCons(xaBeWasmStoreTyO(mty, xaBeWasmMoff(off), alHead(r1)), alTail(r1))
	}
}

// Lower l.loadx: (type T) base idx scale off (delegates to outlined `x8`/`x4` stubs when available).
func xaBeWasmEmitLoadx(ins any, fx any, mc any, acc any) any {
	return xaBeWasmEmitLoadxDiet(ins, fx, mc, acc)
}

// Lower l.storex: (type T) base idx scale off val (delegates to outlined `x8`/`x4` stubs when available).
func xaBeWasmEmitStorex(ins any, fx any, mc any, acc any) any {
	return xaBeWasmEmitStorexDiet(ins, fx, mc, acc)
}

// Lower l.store.wb obj off v: single `rt_rem_slot` call (performs the store and records 2-gen/arena barriers).
func xaBeWasmEmitStoreWb(ins any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	obj := nth(0, args)
	off := nth(1, args)
	v := nth(2, args)
	r0 := xaBeWasmOp(obj, 126, nil, fx, mc, acc)
	r1 := func() any {
		if (alEq(xaAirVOpTag(off), alSym("imm-i")) && (xaAirVOpArg1(off) == 0)) {
			return r0
		} else {
			ro := xaBeWasmOp(off, 126, nil, fx, alTail(r0), alHead(r0))
			return alCons(alCons(124, alHead(ro)), alTail(ro))
		}
	}()
	r2 := xaBeWasmOp(v, 126, nil, fx, alTail(r1), alHead(r1))
	return alCons(xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_rem_slot", alTail(r2))), alHead(r2)), alTail(r2))
}

// Push the i32 address of a TC slot (+ optional index*8, bounds-checked when dynamic).
func xaBeWasmTcAddr(sname any, idx any, fx any, mc any, acc any) any {
	sinfo := xaAirTcSlotInfo(sname)
	_ = func() any { if (sinfo == nil) { return func() any { panic(alCat("unsupported on wasm32: unknown TC slot ", alStr(sname))) }() }; return true }()
	off := (xaBeWasmTcBase() + nth(0, sinfo))
	if (idx == nil) {
		return alCons(xaObjWasmI32Const(off, acc), mc)
	} else if alEq(xaAirVOpTag(idx), alSym("imm-i")) {
		return alCons(xaObjWasmI32Const((off + (8 * xaAirVOpArg1(idx))), acc), mc)
	} else {
		r := xaBeWasmOp(idx, 126, nil, fx, mc, xaObjWasmI64Const(off, acc))
		return alCons(xaBeWasmChkAddr(8, fx, alTail(r), alCons(124, alCons(134, xaObjWasmI64Const(3, alHead(r))))), alTail(r))
	}
}

// Lower l.tc.load: [(type T)] slot [idx] (folds fixed `base` = 4096 and Wasm32 `sandbox` = 0).
func xaBeWasmEmitTcLoad(ins any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	rem := func() any { if (ty == nil) { return args }; return alTail(args) }()
	d := alHead(xaAirInstDsts(ins))
	sn := xaAirVTcSlotName(alHead(rem))
	hasIdx := pairp(alTail(rem))
	mty := func() any { if alTruthy(xaAirVFloatTypeP(xaAirVDstType(d))) { return "f64" }; return "i64" }()
	if ((!alTruthy(hasIdx)) && alEqual(sn, "base")) {
		return alCons(xaBeWasmSet(xaAirVDstName(d), 126, fx, xaObjWasmI64Const(xaBeWasmTcBase(), acc)), mc)
	} else if ((!alTruthy(hasIdx)) && alEqual(sn, "sandbox")) {
		return alCons(xaBeWasmSet(xaAirVDstName(d), 126, fx, xaObjWasmI64Const(0, acc)), mc)
	} else {
		r := xaBeWasmTcAddr(
			sn,
			func() any { if alTruthy(hasIdx) { return nth(1, rem) }; return nil }(),
			fx,
			mc,
			acc,
		)
		return alCons(xaBeWasmSet(xaAirVDstName(d), xaBeWasmMemVt(mty), fx, xaBeWasmLoadTy(mty, alHead(r))), alTail(r))
	}
}

// Lower l.tc.store: [(type T)] slot [idx] value.
func xaBeWasmEmitTcStore(ins any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	rem := func() any { if (ty == nil) { return args }; return alTail(args) }()
	n := xaListLen(rem)
	mty0 := func() any { if (ty == nil) { return "i64" }; return ty }()
	mty := func() any { if alEqual(mty0, "f64") { return "f64" }; return "i64" }()
	r0 := xaBeWasmTcAddr(
		xaAirVTcSlotName(alHead(rem)),
		func() any { if (n == 3) { return nth(1, rem) }; return nil }(),
		fx,
		mc,
		acc,
	)
	r1 := xaBeWasmOp(nth(alWrap((n - 1)), rem), xaBeWasmMemVt(mty), nil, fx, alTail(r0), alHead(r0))
	return alCons(xaBeWasmStoreTy(mty, alHead(r1)), alTail(r1))
}

// Lower l.memcpy dst src n / l.memset dst byte n: calls outlined `__wasm_memcpy`/`__wasm_memset` when present.
func xaBeWasmEmitMemBulk(ins any, copyP any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	sinfo := xaBeWasmFnInfo(
		func() any { if alTruthy(copyP) { return "__wasm_memcpy" }; return "__wasm_memset" }(),
		mc,
	)
	if (!(sinfo == nil)) {
		r0 := xaBeWasmOp(nth(0, args), 126, nil, fx, mc, acc)
		r1 := xaBeWasmOp(
			nth(1, args),
			func() any { if alTruthy(copyP) { return 126 }; return 127 }(),
			nil,
			fx,
			alTail(r0),
			alHead(r0),
		)
		r2 := xaBeWasmOp(nth(2, args), 126, nil, fx, alTail(r1), alHead(r1))
		return alCons(xaObjWasmCall(nth(0, sinfo), alHead(r2)), alTail(r2))
	} else {
		tc := alGet(fx, "tc")
		r0 := xaBeWasmOp(nth(2, args), 126, nil, fx, mc, acc)
		a0 := xaBeWasmAsm(
			alHead(r0),
			ltee(tc),
			i64(0),
			op(85),
			if_(64),
			lget(tc),
			gget(xaBeWasmGMemlim()),
			op(86),
			xaBeWasmOobBr(),
		)
		r1 := xaBeWasmOp(nth(0, args), 126, nil, fx, alTail(r0), a0)
		a1 := xaBeWasmChkRange(
			tc,
			fx,
			alTail(r1),
			xaBeWasmChkAddr(1, fx, alTail(r1), xaObjWasmLocalTee(alGet(fx, "ta"), alHead(r1))),
		)
		r2 := func() any {
			if alTruthy(copyP) {
				r := xaBeWasmOp(nth(1, args), 126, nil, fx, alTail(r1), a1)
				return alCons(xaBeWasmChkRange(
					tc,
					fx,
					alTail(r),
					xaBeWasmChkAddr(1, fx, alTail(r), xaObjWasmLocalTee(alGet(fx, "ta"), alHead(r))),
				), alTail(r))
			} else {
				return xaBeWasmOp(nth(1, args), 127, nil, fx, alTail(r1), a1)
			}
		}()
		a3 := xaBeWasmAsm(alHead(r2), lget(tc), op(167))
		a4 := func() any { if alTruthy(copyP) { return xaObjWasmMemoryCopy(a3) }; return xaObjWasmMemoryFill(a3) }()
		return alCons(xaObjWasmEnd(a4), alTail(r2))
	}
}

// Lower l.cas / l.xadd / l.xchg as plain read-modify-write (wasm32 modules are single-threaded).
func xaBeWasmEmitAtomic(ins any, kind any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	rem := func() any { if (ty == nil) { return args }; return alTail(args) }()
	dsts := xaAirInstDsts(ins)
	mty := func() any { if (ty == nil) { return xaBeWasmTyname(xaAirVDstType(alHead(dsts))) }; return ty }()
	mvt := xaBeWasmMemVt(mty)
	ta := alGet(fx, "ta")
	ti := alGet(fx, "ti")
	tb := alGet(fx, "tb")
	r0 := xaBeWasmAddr(nth(0, rem), nth(1, rem), xaBeWasmMemWidth(mty), fx, mc, acc)
	a0 := xaObjWasmLocalSet(ti, alHead(r0))
	oldA := xaBeWasmLoadTy(mty, xaObjWasmLocalGet(ti, a0))
	a1 := xaObjWasmLocalSet(tb, xaBeWasmConv(mvt, 126, oldA))
	if alEqual(kind, "cas") {
		r1 := xaBeWasmOp(nth(2, rem), 126, nil, fx, alTail(r0), xaObjWasmLocalGet(tb, a1))
		a2 := func() any {
			__th_1 := xaBeWasmWrap(mty, alHead(r1))
			__th_2 := xaObjWasmOp(81, __th_1)
			__th_3 := xaObjWasmLocalTee(alGet(fx, "ti2"), __th_2)
			__th_4 := xaObjWasmIf(64, __th_3)
			return xaObjWasmLocalGet(ti, __th_4)
		}()
		r2 := xaBeWasmOp(nth(3, rem), mvt, nil, fx, alTail(r1), a2)
		a3 := func() any {
			__th_1 := alHead(r2)
			__th_2 := xaBeWasmStoreTy(mty, __th_1)
			return xaObjWasmEnd(__th_2)
		}()
		a4 := func() any { if pairp(dsts) { return xaBeWasmSet(xaAirVDstName(alHead(dsts)), 126, fx, xaObjWasmLocalGet(tb, a3)) }; return a3 }()
		a5 := func() any { if (xaListLen(dsts) >= 2) { return xaBeWasmSet(xaAirVDstName(nth(1, dsts)), 127, fx, xaObjWasmLocalGet(alGet(fx, "ti2"), a4)) }; return a4 }()
		return alCons(a5, alTail(r2))
	} else {
		a2 := xaObjWasmLocalGet(ti, a1)
		r1 := xaBeWasmOp(
			nth(2, rem),
			126,
			nil,
			fx,
			alTail(r0),
			func() any { if alEqual(kind, "xadd") { return xaObjWasmLocalGet(tb, a2) }; return a2 }(),
		)
		a3 := func() any { if alEqual(kind, "xadd") { return alCons(124, alHead(r1)) }; return alHead(r1) }()
		a4 := xaBeWasmStoreTy(mty, xaBeWasmConv(126, mvt, a3))
		a5 := func() any { if pairp(dsts) { return xaBeWasmSet(xaAirVDstName(alHead(dsts)), 126, fx, xaObjWasmLocalGet(tb, a4)) }; return a4 }()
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
	return xaBeWasmStrCase(
		nm,
		"futex"(
			"sched_yield",
			"nanosleep",
			"madvise",
			"mprotect",
			"rt_sigaction",
			"rt_sigprocmask",
			"sigaltstack",
			"close",
			"fsync",
			"membarrier",
			"set_robust_list",
			"munlock",
			"mlock",
			"getuid",
			"geteuid",
			"getgid",
			"getegid",
		)(0),
		("getpid"("gettid", "getppid"))(1),
		else_(nil),
	)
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
		alEqual(nm, "fallocate") ||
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
func xaBeWasmEmitSys(ins any, bi any, ii any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	nm := stringDowncase(alStr(xaAirVOpArg1(alHead(args))))
	dsts := xaAirInstDsts(ins)
	rnm := alCat("rt_wasm_sys_", nm)
	if (alTruthy(xaBeWasmSysRoutineP(nm)) && (!(xaBeWasmFnInfo(rnm, mc) == nil))) {
		info := xaBeWasmFnInfo(rnm, mc)
		np := xaListLen(nth(1, info))
		cargs := xaBeWasmTakePad(alTail(args), np, nil)
		r := xaBeWasmOps(cargs, xaBeWasmInfoPvts(info), fx, mc, acc)
		a1 := xaObjWasmCall(nth(0, info), alHead(r))
		return alCons(func() any { if pairp(dsts) { return xaBeWasmSet(xaAirVDstName(alHead(dsts)), 126, fx, a1) }; return xaObjWasmDrop(a1) }(), alTail(r))
	} else {
		v := xaBeWasmSysConst(nm)
		if (v == nil) {
			panic(xaBeWasmUnsupSysMsg(nm, alGet(mc, "wasi")))
		} else {
			return alCons(func() any { if pairp(dsts) { return xaBeWasmSet(xaAirVDstName(alHead(dsts)), 126, fx, xaObjWasmI64Const(v, acc)) }; return acc }(), mc)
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
func xaBeWasmScrub(live any, fx any, acc any) any {
	return xaBeWasmScrubLoop(
		0,
		alGet(fx, "N"),
		xaBeWasmSetAddList(xaBeWasmSlotIds(live, fx, nil), map[any]any{}),
		fx,
		acc,
	)
}

// Map live names to their slot indices.
func xaBeWasmSlotIds(names any, fx any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		return xaBeWasmSlotIds(alTail(names), fx, alCons(alGet(alGet(fx, "slots"), alHead(names)), acc))
	}
}

// Scrub loop over slot indices.
func xaBeWasmScrubLoop(k any, n any, keep any, fx any, acc any) any {
	if (k >= n) {
		return acc
	} else {
		return xaBeWasmScrubLoop(
			alWrap((k + 1)),
			n,
			keep,
			fx,
			func() any {
				if (!(alGet(keep, k) == nil)) {
					return acc
				} else {
					__th_1 := acc
					__th_2 := xaObjWasmLocalGet(alGet(fx, "tsb"), __th_1)
					__th_3 := xaObjWasmI64Const(7, __th_2)
					return xaObjWasmMem(55, 3, alWrap((8 * k)), __th_3)
				}
			}(),
		)
	}
}

// Lower h.arena.exit: scrub dead slots, then rt_arena_exit (one value) or rt_arena_exit_mv (staged values).
func xaBeWasmEmitArenaExit(ins any, bi any, ii any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	xs := xaBeWasmAcross(bi, ii, fx)
	a0 := xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx, acc)
	if (xaListLen(dsts) <= 1) {
		r := func() any { if pairp(args) { return xaBeWasmOp(alHead(args), 126, nil, fx, mc, a0) }; return alCons(xaObjWasmI64Const(7, a0), mc) }()
		a1 := func() any {
			__th_1 := alHead(r)
			__th_2 := xaObjWasmLocalSet(alGet(fx, "ta"), __th_1)
			__th_3 := xaBeWasmScrub(xs, fx, __th_2)
			__th_4 := xaObjWasmLocalGet(alGet(fx, "ta"), __th_3)
			return xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_arena_exit", mc)), __th_4)
		}()
		a2 := func() any { if pairp(dsts) { return xaBeWasmSet(xaAirVDstName(alHead(dsts)), 126, fx, a1) }; return xaObjWasmDrop(a1) }()
		return alCons(xaBeWasmReload(xs, fx, a2), alTail(r))
	} else {
		r := xaBeWasmStage(args, 0, fx, mc, a0)
		keep := xaBeWasmScrubKeepStage(xs, xaListLen(args), fx)
		a1 := func() any {
			__th_1 := alHead(r)
			__th_2 := xaBeWasmScrubLoop(0, alGet(fx, "N"), keep, fx, __th_1)
			return xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_arena_exit_mv", mc)), __th_2)
		}()
		a2 := xaBeWasmClearStage(xaListLen(args), fx, xaBeWasmUnstage(dsts, 0, fx, a1))
		return alCons(xaBeWasmReload(xs, fx, a2), alTail(r))
	}
}

// Keep-set for multi-value arena exit: live slots plus the staged result slots.
func xaBeWasmScrubKeepStage(live any, n any, fx any) any {
	return xaBeWasmKeepRange(
		alGet(fx, "K"),
		n,
		xaBeWasmSetAddList(xaBeWasmSlotIds(live, fx, nil), map[any]any{}),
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
func xaBeWasmUnstage(dsts any, j any, fx any, acc any) any {
	if (dsts == nil) {
		return acc
	} else {
		return xaBeWasmUnstage(
			alTail(dsts),
			alWrap((j + 1)),
			fx,
			xaBeWasmSet(
				xaAirVDstName(alHead(dsts)),
				126,
				fx,
				func() any {
					__th_1 := acc
					__th_2 := xaObjWasmLocalGet(alGet(fx, "tsb"), __th_1)
					return xaObjWasmMem(41, 3, alWrap((8 * alWrap((alGet(fx, "K") + j)))), __th_2)
				}(),
			),
		)
	}
}

// Lower conversion/bit ops with a single operand.
func xaBeWasmEmitUnary(ins any, op any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	src := func() any { if (ty == nil) { return alHead(args) }; return nth(1, args) }()
	d := alHead(xaAirInstDsts(ins))
	dn := xaAirVDstName(d)
	dt := xaBeWasmTyname(xaAirVDstType(d))
	sty := xaBeWasmOpty(src, fx)
	return xaBeWasmStrCase(
		op,
		"l.zext"(
			func() any {
				if alEqual(sty, "b1") {
					r := xaBeWasmOp(src, 127, nil, fx, mc, acc)
					return alCons(xaBeWasmSet(dn, 126, fx, alCons(173, alHead(r))), alTail(r))
				} else {
					r := xaBeWasmOp(src, 126, nil, fx, mc, acc)
					zm := xaBeWasmZmask(sty)
					return alCons(xaBeWasmSet(
						dn,
						126,
						fx,
						func() any {
							if (zm == nil) {
								return alHead(r)
							} else if (zm == 4294967295) {
								return alCons(173, alCons(167, alHead(r)))
							} else {
								return alCons(131, xaObjWasmI64Const(zm, alHead(r)))
							}
						}(),
					), alTail(r))
				}
			}(),
		),
		"l.sext"(
			func() any {
				if alEqual(sty, "b1") {
					r := xaBeWasmOp(src, 127, nil, fx, mc, xaObjWasmI64Const(0, acc))
					return alCons(xaBeWasmSet(dn, 126, fx, alCons(125, alCons(173, alHead(r)))), alTail(r))
				} else {
					r := xaBeWasmOp(src, 126, nil, fx, mc, acc)
					return alCons(xaBeWasmSet(dn, 126, fx, xaBeWasmWrap(dt, xaBeWasmWrap(sty, alHead(r)))), alTail(r))
				}
			}(),
		),
		"l.trunc"(
			func() any {
				if alEqual(dt, "b1") {
					r := xaBeWasmOp(src, 126, nil, fx, mc, acc)
					return alCons(xaBeWasmSet(dn, 127, fx, alCons(113, xaObjWasmI32Const(1, alCons(167, alHead(r))))), alTail(r))
				} else {
					r := xaBeWasmOp(src, 126, nil, fx, mc, acc)
					return alCons(xaBeWasmSet(dn, 126, fx, xaBeWasmWrap(dt, alHead(r))), alTail(r))
				}
			}(),
		),
		"l.bitcast"(
			func() any {
				svt := xaBeWasmVt(sty)
				dvt := xaBeWasmVt(dt)
				if (alEq(xaAirVOpTag(src), alSym("imm-i")) && (dvt == 124)) {
					return alCons(xaBeWasmSet(dn, 124, fx, xaObjWasmF64ConstBits(xaAirVOpArg1(src), acc)), mc)
				} else if (alEq(xaAirVOpTag(src), alSym("imm-i")) && (dvt == 125)) {
					return alCons(xaBeWasmSet(dn, 125, fx, xaObjWasmF32ConstBits(xaAirVOpArg1(src), acc)), mc)
				} else {
					r := xaBeWasmOp(src, svt, nil, fx, mc, acc)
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
					return alCons(xaBeWasmSet(dn, dvt, fx, a2), alTail(r))
				}
			}(),
		),
		"l.not"(
			func() any {
				if alEqual(dt, "b1") {
					r := xaBeWasmOp(src, 127, nil, fx, mc, acc)
					return alCons(xaBeWasmSet(dn, 127, fx, alCons(69, alHead(r))), alTail(r))
				} else {
					r := xaBeWasmOp(src, 126, nil, fx, mc, acc)
					return alCons(xaBeWasmSet(dn, 126, fx, xaBeWasmWrap(dt, alCons(133, xaObjWasmI64Const(-1, alHead(r))))), alTail(r))
				}
			}(),
		),
		"l.neg"(
			func() any {
				r := xaBeWasmOp(src, 126, nil, fx, mc, xaObjWasmI64Const(0, acc))
				return alCons(xaBeWasmSet(dn, 126, fx, xaBeWasmWrap(dt, alCons(125, alHead(r)))), alTail(r))
			}(),
		),
		"l.clz"(
			func() any {
				r := xaBeWasmOp(src, 126, nil, fx, mc, acc)
				return alCons(xaBeWasmSet(dn, 126, fx, alCons(121, alHead(r))), alTail(r))
			}(),
		),
		"l.ctz"(
			func() any {
				r := xaBeWasmOp(src, 126, nil, fx, mc, acc)
				return alCons(xaBeWasmSet(dn, 126, fx, alCons(122, alHead(r))), alTail(r))
			}(),
		),
		"l.popcnt"(
			func() any {
				r := xaBeWasmOp(src, 126, nil, fx, mc, acc)
				zm := xaBeWasmZmask(dt)
				a1 := func() any { if (zm == nil) { return alHead(r) }; return alCons(131, xaObjWasmI64Const(zm, alHead(r))) }()
				return alCons(xaBeWasmSet(dn, 126, fx, alCons(123, a1)), alTail(r))
			}(),
		),
		"l.bswap"(
			func() any {
				r := xaBeWasmOp(src, 126, nil, fx, mc, acc)
				a1 := xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_wasm_bswap64", mc)), alHead(r))
				a2 := xaBeWasmStrCase(
					dt,
					"i8"(alCons(194, alHead(r))),
					"i16"(alCons(195, alCons(135, xaObjWasmI64Const(48, a1)))),
					"i32"(alCons(196, alCons(135, xaObjWasmI64Const(32, a1)))),
					else_(a1),
				)
				return alCons(xaBeWasmSet(dn, 126, fx, a2), alTail(r))
			}(),
		),
		"l.fsqrt"(
			func() any {
				f32p := alEqual(dt, "f32")
				r := xaBeWasmOp(src, func() any { if alTruthy(f32p) { return 125 }; return 124 }(), nil, fx, mc, acc)
				return alCons(xaBeWasmSet(
					dn,
					func() any { if alTruthy(f32p) { return 125 }; return 124 }(),
					fx,
					alCons(func() any { if alTruthy(f32p) { return 145 }; return 159 }(), alHead(r)),
				), alTail(r))
			}(),
		),
		"l.cvt.i64.f64"(
			func() any {
				sinfo := xaBeWasmFnInfo("__wasm_f64_to_i64", mc)
				r := xaBeWasmOp(src, 124, nil, fx, mc, acc)
				if (!(sinfo == nil)) {
					return alCons(xaBeWasmSet(dn, 126, fx, xaObjWasmCall(nth(0, sinfo), alHead(r))), alTail(r))
				} else {
					tf := alGet(fx, "tf")
					a1 := xaBeWasmAsm(
						alHead(r),
						ltee(tf),
						lget(tf),
						op(97),
						lget(tf),
						f64b(-4332462841530417152),
						op(102),
						op(113),
						lget(tf),
						f64b(4890909195324358656),
						op(99),
						op(113),
						if_(126),
						lget(tf),
						op(176),
						else_(),
						i64(-9223372036854775808),
						end(),
					)
					return alCons(xaBeWasmSet(dn, 126, fx, a1), alTail(r))
				}
			}(),
		),
		"l.cvt.f64.i64"(
			func() any {
				f32p := alEqual(dt, "f32")
				r := xaBeWasmOp(src, 126, nil, fx, mc, acc)
				return alCons(xaBeWasmSet(
					dn,
					func() any { if alTruthy(f32p) { return 125 }; return 124 }(),
					fx,
					alCons(func() any { if alTruthy(f32p) { return 180 }; return 185 }(), alHead(r)),
				), alTail(r))
			}(),
		),
		"l.cvt.f32.f64"(
			func() any {
				r := xaBeWasmOp(src, 124, nil, fx, mc, acc)
				return alCons(xaBeWasmSet(dn, 125, fx, alCons(182, alHead(r))), alTail(r))
			}(),
		),
		"l.cvt.f64.f32"(
			func() any {
				r := xaBeWasmOp(src, 125, nil, fx, mc, acc)
				return alCons(xaBeWasmSet(dn, 124, fx, alCons(187, alHead(r))), alTail(r))
			}(),
		),
		else_(func() any { panic(alCat("unsupported on wasm32: ", op)) }()),
	)
}

// Lower l.rotr32 x k (32-bit rotate; sign-extended for i32 destinations, zero-extended otherwise).
func xaBeWasmEmitRotr32(ins any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	d := alHead(xaAirInstDsts(ins))
	r0 := xaBeWasmOp(nth(0, args), 127, nil, fx, mc, acc)
	r1 := xaBeWasmOp(nth(1, args), 127, nil, fx, alTail(r0), alHead(r0))
	a2 := alCons(func() any { if alEqual(xaBeWasmTyname(xaAirVDstType(d)), "i32") { return 172 }; return 173 }(), alCons(120, alHead(r1)))
	return alCons(xaBeWasmSet(xaAirVDstName(d), 126, fx, a2), alTail(r1))
}

// Lower l.select c a b with numeric wasm `select`.
func xaBeWasmEmitSelect(ins any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	d := alHead(xaAirInstDsts(ins))
	dn := xaAirVDstName(d)
	vt := xaBeWasmLvt(dn, fx)
	r0 := xaBeWasmOp(nth(1, args), vt, nil, fx, mc, acc)
	r1 := xaBeWasmOp(nth(2, args), vt, nil, fx, alTail(r0), alHead(r0))
	r2 := xaBeWasmOp(nth(0, args), 127, nil, fx, alTail(r1), alHead(r1))
	return alCons(xaBeWasmSet(dn, vt, fx, xaObjWasmSelect(alHead(r2))), alTail(r2))
}

// Lower l.sym.addr: function symbols become closure-thunk table slots, data symbols their linear address.
func xaBeWasmEmitSymAddr(ins any, fx any, mc any, acc any) any {
	lbl := alStr(xaAirVOpArg1(alHead(xaAirInstArgs(ins))))
	dn := xaAirVDstName(alHead(xaAirInstDsts(ins)))
	fnm := xaBeWasmCodeLblName(lbl, mc)
	if (fnm == nil) {
		return alCons(xaBeWasmSet(dn, 126, fx, xaBeWasmAddr64(lbl, 0, acc)), mc)
	} else {
		return alCons(xaBeWasmSet(dn, 126, fx, alCons([]any{alSym("tslot"), fnm}, acc)), mc)
	}
}

// Lower a call to the named intrinsic with no operands, storing an i64 result into the first destination.
func xaBeWasmEmitNullaryCall(ins any, nm any, pre any, fx any, mc any, acc any) any {
	a1 := xaObjWasmCall(nth(0, xaBeWasmFnInfo(nm, mc)), xaBeWasmAccAppend(pre, acc))
	dsts := xaAirInstDsts(ins)
	return alCons(func() any { if pairp(dsts) { return xaBeWasmSet(xaAirVDstName(alHead(dsts)), 126, fx, a1) }; return xaObjWasmDrop(a1) }(), mc)
}

// Main per-instruction AIR-L -> wasm lowering dispatcher (every opcode lowered or rejected explicitly).
func xaBeWasmLowerInst(ins any, bi any, ii any, fx any, mc any, acc any) any {
	op := alStr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	d0 := func() any { if pairp(dsts) { return xaAirVDstName(alHead(dsts)) }; return nil }()
	return xaBeWasmStrCase(
		op,
		"h.const"(
			func() any {
				if (!(xaBeWasmKconstOf(d0, fx) == nil)) {
					return alCons(acc, mc)
				} else {
					r := xaBeWasmOp(alHead(args), xaBeWasmLvt(d0, fx), true, fx, mc, acc)
					return alCons(xaBeWasmSet(d0, xaBeWasmLvt(d0, fx), fx, alHead(r)), alTail(r))
				}
			}(),
		),
		"l.add"("l.ptr.add")(xaBeWasmAlu(ins, 124, 106, fx, mc, acc)),
		"l.sub"(xaBeWasmAlu(ins, 125, 107, fx, mc, acc)),
		"l.mul"(xaBeWasmAlu(ins, 126, 108, fx, mc, acc)),
		"l.and"(xaBeWasmAlu(ins, 131, 113, fx, mc, acc)),
		"l.or"(xaBeWasmAlu(ins, 132, 114, fx, mc, acc)),
		"l.xor"(xaBeWasmAlu(ins, 133, 115, fx, mc, acc)),
		"l.eq"(xaBeWasmCmp(ins, 81, 70, fx, mc, acc)),
		"l.ne"(xaBeWasmCmp(ins, 82, 71, fx, mc, acc)),
		"l.lt"(xaBeWasmCmp(ins, 83, 72, fx, mc, acc)),
		"l.le"(xaBeWasmCmp(ins, 87, 76, fx, mc, acc)),
		"l.gt"(xaBeWasmCmp(ins, 85, 74, fx, mc, acc)),
		"l.ge"(xaBeWasmCmp(ins, 89, 78, fx, mc, acc)),
		"l.ult"(xaBeWasmCmp(ins, 84, 73, fx, mc, acc)),
		"l.ule"(xaBeWasmCmp(ins, 88, 77, fx, mc, acc)),
		"l.ugt"(xaBeWasmCmp(ins, 86, 75, fx, mc, acc)),
		"l.uge"(xaBeWasmCmp(ins, 90, 79, fx, mc, acc)),
		"l.shl"(xaBeWasmShift(ins, "shl", fx, mc, acc)),
		"l.shr"(xaBeWasmShift(ins, "shr", fx, mc, acc)),
		"l.sar"(xaBeWasmShift(ins, "sar", fx, mc, acc)),
		"l.add.ovf"(xaBeWasmOvf(ins, "add", fx, mc, acc)),
		"l.sub.ovf"(xaBeWasmOvf(ins, "sub", fx, mc, acc)),
		"l.mul.ovf"(xaBeWasmMulOvf(ins, fx, mc, acc)),
		"l.add.c"(xaBeWasmOvf(ins, "addc", fx, mc, acc)),
		"l.sub.c"(xaBeWasmOvf(ins, "subc", fx, mc, acc)),
		"l.sdiv"(xaBeWasmDivrem(ins, "sdiv", fx, mc, acc)),
		"l.udiv"(xaBeWasmDivrem(ins, "udiv", fx, mc, acc)),
		"l.srem"(xaBeWasmDivrem(ins, "srem", fx, mc, acc)),
		"l.urem"(xaBeWasmDivrem(ins, "urem", fx, mc, acc)),
		"l.mulh"("l.umulh")(
			func() any {
				r := xaBeWasmOp2(args, 126, fx, mc, acc)
				return alCons(xaBeWasmSet(
					d0,
					126,
					fx,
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
			}(),
		),
		"l.select"(xaBeWasmEmitSelect(ins, fx, mc, acc)),
		("l.val.bits"("l.ptr.to.i64", "l.i64.to.ptr", "l.val.from.i64", "h.refine"))(xaBeWasmMove(ins, fx, mc, acc)),
		"l.fix.word"(
			func() any {
				if (!(xaAirVGetAttr(xaAirInstAttrs(ins), "tag0") == nil)) {
					return xaBeWasmMove(ins, fx, mc, acc)
				} else {
					r := xaBeWasmOp(alHead(args), 126, nil, fx, mc, acc)
					return alCons(xaBeWasmSet(d0, 126, fx, alCons(131, xaObjWasmI64Const(-8, alHead(r)))), alTail(r))
				}
			}(),
		),
		"l.tag"(
			func() any {
				r := xaBeWasmOp(alHead(args), 126, nil, fx, mc, acc)
				return alCons(xaBeWasmSet(d0, 126, fx, alCons(124, xaObjWasmI64Const(xaAirVOpArg1(nth(1, args)), alHead(r)))), alTail(r))
			}(),
		),
		"l.addr"(
			func() any {
				r := xaBeWasmOp(alHead(args), 126, nil, fx, mc, acc)
				return alCons(xaBeWasmSet(d0, 126, fx, alCons(131, xaObjWasmI64Const(-8, alHead(r)))), alTail(r))
			}(),
		),
		("l.load"("l.load.imm", "l.load.acq", "l.load.sc"))(xaBeWasmEmitLoadOpt(ins, bi, ii, fx, mc, acc)),
		("l.store"("l.store.rel", "l.store.sc"))(xaBeWasmEmitStoreOpt(ins, bi, ii, fx, mc, acc)),
		"l.loadx"(xaBeWasmEmitLoadxOpt(ins, bi, ii, fx, mc, acc)),
		"l.storex"(xaBeWasmEmitStorexOpt(ins, bi, ii, fx, mc, acc)),
		"l.store.wb"(xaBeWasmEmitStoreWb(ins, fx, mc, acc)),
		"l.alloc"(xaBeWasmEmitAlloc(ins, bi, ii, fx, mc, acc)),
		"l.alloc.fill"(xaBeWasmEmitAllocFill(ins, bi, ii, fx, mc, acc)),
		"l.alloca"(
			func() any {
				off := alGet(alGet(fx, "alloca"), d0)
				return alCons(xaBeWasmSet(
					d0,
					126,
					fx,
					func() any { if (off == 0) { return xaBeWasmAsm(acc, lget(alGet(fx, "tlow")), op(173)) }; return xaBeWasmAsm(acc, lget(alGet(fx, "tlow")), op(173), i64(off), op(124)) }(),
				), mc)
			}(),
		),
		"l.hp.get"(alCons(xaBeWasmSet(d0, 126, fx, xaObjWasmGlobalGet(xaBeWasmGHp(), acc)), mc)),
		"l.hl.get"(alCons(xaBeWasmSet(d0, 126, fx, xaObjWasmGlobalGet(xaBeWasmGHl(), acc)), mc)),
		"l.fp.get"(alCons(xaBeWasmSet(d0, 126, fx, xaObjWasmGlobalGet(xaBeWasmGFp(), acc)), mc)),
		"l.clo.self"(alCons(xaBeWasmSet(d0, 126, fx, xaObjWasmGlobalGet(xaBeWasmGClo(), acc)), mc)),
		"l.hp.set"(
			func() any {
				r := xaBeWasmOp(alHead(args), 126, nil, fx, mc, acc)
				return alCons(xaObjWasmGlobalSet(xaBeWasmGHp(), alHead(r)), alTail(r))
			}(),
		),
		"l.hl.set"(
			func() any {
				r := xaBeWasmOp(alHead(args), 126, nil, fx, mc, acc)
				return alCons(xaObjWasmGlobalSet(xaBeWasmGHl(), alHead(r)), alTail(r))
			}(),
		),
		"l.sym.addr"(xaBeWasmEmitSymAddr(ins, fx, mc, acc)),
		"l.tc.load"(xaBeWasmEmitTcLoad(ins, fx, mc, acc)),
		"l.tc.store"(xaBeWasmEmitTcStore(ins, fx, mc, acc)),
		"l.memcpy"(xaBeWasmEmitMemBulk(ins, true, fx, mc, acc)),
		"l.memset"(xaBeWasmEmitMemBulk(ins, nil, fx, mc, acc)),
		"l.cas"(xaBeWasmEmitAtomic(ins, "cas", fx, mc, acc)),
		"l.xadd"(xaBeWasmEmitAtomic(ins, "xadd", fx, mc, acc)),
		"l.xchg"(xaBeWasmEmitAtomic(ins, "xchg", fx, mc, acc)),
		"l.fadd"(xaBeWasmFbin(ins, 160, 146, fx, mc, acc)),
		"l.fsub"(xaBeWasmFbin(ins, 161, 147, fx, mc, acc)),
		"l.fmul"(xaBeWasmFbin(ins, 162, 148, fx, mc, acc)),
		"l.fdiv"(xaBeWasmFbin(ins, 163, 149, fx, mc, acc)),
		"l.fma"(xaBeWasmEmitFma(ins, nil, fx, mc, acc)),
		"l.fmsub"(xaBeWasmEmitFma(ins, true, fx, mc, acc)),
		"l.f16.widen"(xaBeWasmEmitF16(ins, true, fx, mc, acc)),
		"l.f16.narrow"(xaBeWasmEmitF16(ins, nil, fx, mc, acc)),
		"l.fcmp"(xaBeWasmFcmp(ins, fx, mc, acc)),
		"l.fmin"("l.fmax")(xaBeWasmFminmax(ins, fx, mc, acc)),
		"l.zext"(
			"l.sext",
			"l.trunc",
			"l.bitcast",
			"l.not",
			"l.neg",
			"l.clz",
			"l.ctz",
			"l.popcnt",
			"l.bswap",
			"l.fsqrt",
			"l.cvt.i64.f64",
			"l.cvt.f64.i64",
			"l.cvt.f32.f64",
			"l.cvt.f64.f32",
		)(xaBeWasmEmitUnary(ins, op, fx, mc, acc)),
		"l.rotr32"(xaBeWasmEmitRotr32(ins, fx, mc, acc)),
		"l.cycles"(xaBeWasmEmitNullaryCall(ins, "rt_wasm_clock_ns", xaObjWasmI64Const(1, nil), fx, mc, acc)),
		"l.cpu.has"(alCons(xaBeWasmSet(d0, 126, fx, xaObjWasmI64Const(0, acc)), mc)),
		"l.fence"(func() any { if alTruthy(xaAirVIoFenceOrd(args, xaAirInstAttrs(ins))) { return func() any { panic("unsupported on wasm32: native hardware I/O fence") }() }; return alCons(acc, mc) }()),
		("l.spin-hint"("l.icache.flush", "v.zeroupper"))(alCons(acc, mc)),
		"l.sys"(xaBeWasmEmitSys(ins, bi, ii, fx, mc, acc)),
		("call"("call.u", "call.rt"))(xaBeWasmEmitCall(ins, bi, ii, fx, mc, acc)),
		"call.clo"("h.mv.call")(xaBeWasmEmitCallClo(ins, bi, ii, fx, mc, acc)),
		"call.ext"("call.ext.raw")(xaBeWasmEmitCallExt(ins, bi, ii, fx, mc, acc)),
		"h.clo.new"(xaBeWasmEmitCloNew(ins, bi, ii, fx, mc, acc)),
		"h.arena.enter"(
			func() any {
				xs := xaBeWasmAcross(bi, ii, fx)
				return alCons(xaBeWasmAsm(
					acc,
					xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx),
					call(nth(0, xaBeWasmFnInfo("rt_arena_enter", mc))),
					xaBeWasmReload(xs, fx),
				), mc)
			}(),
		),
		"h.arena.exit"(xaBeWasmEmitArenaExit(ins, bi, ii, fx, mc, acc)),
		"v.add"(
			"v.sub",
			"v.mul",
			"v.div",
			"v.min",
			"v.max",
			"v.and",
			"v.or",
			"v.xor",
			"v.cmpeq",
			"v.cmpgt",
		)(xaBeWasmEmitVbin(ins, op, fx, mc, acc)),
		"v.sqrt"(xaBeWasmEmitVsqrt(ins, fx, mc, acc)),
		"v.fma"(xaBeWasmEmitVfma(ins, fx, mc, acc)),
		"v.f16.widen"(xaBeWasmEmitVf16(ins, true, fx, mc, acc)),
		"v.f16.narrow"(xaBeWasmEmitVf16(ins, nil, fx, mc, acc)),
		"v.sdot"(xaBeWasmEmitVsdot(ins, fx, mc, acc)),
		"v.broadcast"(xaBeWasmEmitVbcast(ins, fx, mc, acc)),
		"v.extract"(xaBeWasmEmitVextract(ins, fx, mc, acc)),
		"v.movemask"(xaBeWasmEmitVmovemask(ins, fx, mc, acc)),
		"v.widen"(xaBeWasmEmitVwiden(ins, fx, mc, acc)),
		"v.reduce"(xaBeWasmEmitVreduce(ins, fx, mc, acc)),
		"v.load"(
			func() any {
				_vi := xaBeWasmVinfo(xaAirVDstType(alHead(dsts)))
				r := xaBeWasmVmemAddr(nth(1, args), nth(2, args), fx, mc, acc)
				return alCons(xaBeWasmSet(d0, 123, fx, xaBeWasmLoadTyO("vec", nth(2, r), alHead(r))), nth(1, r))
			}(),
		),
		"v.store"(
			func() any {
				_vi := xaBeWasmVinfo(xaBeWasmVopTy(nth(3, args), fx))
				r0 := xaBeWasmVmemAddr(nth(1, args), nth(2, args), fx, mc, acc)
				r1 := xaBeWasmOp(nth(3, args), 123, nil, fx, nth(1, r0), alHead(r0))
				return alCons(xaBeWasmStoreTyO("vec", nth(2, r0), alHead(r1)), alTail(r1))
			}(),
		),
		else_(func() any { panic(alCat("unsupported on wasm32: AIR-L op ", op)) }()),
	)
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
func xaBeWasmEmitCallExt(ins any, bi any, ii any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	sym := alStr(xaAirVOpArg1(alHead(args)))
	imp := alGet(alGet(mc, "imports"), sym)
	if (imp == nil) {
		panic(alCat("unsupported on wasm32: call.ext ", sym, " (only declared extern-c host imports are callable)"))
	} else {
		cargs := alTail(alTail(args))
		pvts := nth(1, imp)
		xs := xaBeWasmAcross(bi, ii, fx)
		a0 := xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx, acc)
		r := xaBeWasmExtArgs(cargs, pvts, fx, mc, a0)
		a1 := func() any {
			__th_1 := alHead(r)
			__th_2 := xaBeWasmHostEnter(fx, mc, __th_1)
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
				return xaBeWasmSet(xaAirVDstName(alHead(dsts)), 126, fx, xaObjWasmI64Const(0, a1))
			} else if (rvt == 127) {
				return xaBeWasmSet(
					xaAirVDstName(alHead(dsts)),
					126,
					fx,
					alCons(func() any { if alTruthy(nth(3, imp)) { return 172 }; return 173 }(), a1),
				)
			} else {
				return xaBeWasmSet(xaAirVDstName(alHead(dsts)), rvt, fx, a1)
			}
		}()
		return alCons(xaBeWasmReload(xs, fx, a2), alTail(r))
	}
}

// Push extern-call arguments converted to their host valtypes (i64 raw words wrap to i32 where needed).
func xaBeWasmExtArgs(ops any, vts any, fx any, mc any, acc any) any {
	if ((ops == nil) || (vts == nil)) {
		return alCons(acc, mc)
	} else {
		r := xaBeWasmOp(
			alHead(ops),
			func() any { if (alHead(vts) == 127) { return 126 }; return alHead(vts) }(),
			nil,
			fx,
			mc,
			acc,
		)
		return xaBeWasmExtArgs(
			alTail(ops),
			alTail(vts),
			fx,
			alTail(r),
			func() any { if (alHead(vts) == 127) { return alCons(167, alHead(r)) }; return alHead(r) }(),
		)
	}
}

// Push a host import record ({previous record, $fp, arena depth, FFI cleanup head, c-str scratch top, $act}) below
// $ssp, publish it as $imp_rec and clear the in-wasm flag for the host call; the call arguments stay on the operand
// stack. A record that would reach the 64 KiB red zone raises the recoverable Stack overflow error instead.
// rt_wasm_host_return pops the record once the import returns.
func xaBeWasmHostEnter(fx any, mc any, acc any) any {
	ta := alGet(fx, "ta")
	return xaBeWasmAsm(
		acc,
		gget(xaBeWasmGSsp()),
		i64(xaBeWasmHostRecSize()),
		op(125),
		ltee(ta),
		i64(xaBeWasmShadowSoft()),
		op(83),
		trapIf("rt_sb_stack_err", mc),
		lget(ta),
		gset(xaBeWasmGSsp()),
		lget(ta),
		op(167),
		gget(xaBeWasmGImpRec()),
		mem(55, 3, 0),
		lget(ta),
		op(167),
		gget(xaBeWasmGFp()),
		mem(55, 3, 8),
		lget(ta),
		op(167),
		i32(xaBeWasmTcArenaDepth()),
		mem(41, 3, 0),
		mem(55, 3, 16),
		lget(ta),
		op(167),
		i32(xaBeWasmTcFfiTop()),
		mem(41, 3, 0),
		mem(55, 3, 24),
		lget(ta),
		op(167),
		i32(xaBeWasmTcCstrTop()),
		mem(41, 3, 0),
		mem(55, 3, 32),
		lget(ta),
		op(167),
		gget(xaBeWasmGAct()),
		op(173),
		mem(55, 3, 40),
		lget(ta),
		gset(xaBeWasmGImpRec()),
		i32(0),
		gset(xaBeWasmGAct()),
	)
}

// True when outlined shadow-frame prologue/epilogue helpers may be emitted strictly as a matched pair.
// Disabled for functions with catch/try handlers (`has-hnd`) so `$fp`/`tprev` always use local-based restoration.
func xaBeWasmOutlinedFrameP(fx any, mc any) any {
	ng := alGet(fx, "noguard")
	return ((!(alTruthy(alGet(fx, "has-hnd")))) &&
		(!(xaBeWasmFnInfo("__wasm_epi", mc) == nil)) &&
		(!(xaBeWasmFnInfo("__wasm_epi1", mc) == nil)) &&
		(!(xaBeWasmFnInfo(
			func() any { if alTruthy(ng) { return "__wasm_pro_ng" }; return "__wasm_pro" }(),
			mc,
		) == nil)) &&
		(!(xaBeWasmFnInfo(
			func() any { if alTruthy(ng) { return "__wasm_pro0_ng" }; return "__wasm_pro0" }(),
			mc,
		) == nil)))
}

// Emit the frame epilogue (restore $fp and $ssp from [$fp] and $fp + 8 via `__wasm_epi`, paired with `__wasm_pro*`).
func xaBeWasmEpi(fx any, mc any, acc any) any {
	if (!(alTruthy(alGet(fx, "framed")))) {
		return acc
	} else if alTruthy(xaBeWasmOutlinedFrameP(fx, mc)) {
		return xaObjWasmCall(nth(0, xaBeWasmFnInfo("__wasm_epi", mc)), acc)
	} else {
		return xaBeWasmAsm(
			acc,
			lget(alGet(fx, "tprev")),
			gset(xaBeWasmGFp()),
			lget(alGet(fx, "tsb")),
			op(173),
			i64(alWrap((8 * alWrap((alGet(fx, "N") + 2))))),
			op(124),
			gset(xaBeWasmGSsp()),
		)
	}
}

// Emit the frame prologue via outlined `__wasm_pro0` (strictly N=0, R=0, tot=16) or `__wasm_pro`, paired with epilogue.
func xaBeWasmPro(fx any, mc any, acc any) any {
	if (!(alTruthy(alGet(fx, "framed")))) {
		return acc
	} else {
		n := alGet(fx, "N")
		rb := alGet(fx, "R")
		tot := alWrap((alWrap((8 * alWrap((n + 2)))) + rb))
		ng := alGet(fx, "noguard")
		outP := xaBeWasmOutlinedFrameP(fx, mc)
		if (alTruthy(outP) && (n == 0) && (rb == 0)) {
			_chk := func() any { if (tot == 16) { return true }; return func() any { panic("xa-be-wasm: __wasm_pro0 requires tot == 16") }() }()
			return xaObjWasmCall(
				nth(
					0,
					xaBeWasmFnInfo(
						func() any { if alTruthy(ng) { return "__wasm_pro0_ng" }; return "__wasm_pro0" }(),
						mc,
					),
				),
				acc,
			)
		} else if (alTruthy(outP) &&
			(n == 0) &&
			(alLen(alGet(fx, "alloca")) == 0) &&
			(!(xaBeWasmFnInfo(
				func() any { if alTruthy(ng) { return "__wasm_pro_nat_ng" }; return "__wasm_pro_nat" }(),
				mc,
			) == nil))) {
			return xaBeWasmAsm(
				acc,
				i32(tot),
				call(
					nth(
						0,
						xaBeWasmFnInfo(
							func() any { if alTruthy(ng) { return "__wasm_pro_nat_ng" }; return "__wasm_pro_nat" }(),
							mc,
						),
					),
				),
			)
		} else if alTruthy(outP) {
			pinfo := xaBeWasmFnInfo(
				func() any { if alTruthy(ng) { return "__wasm_pro_ng" }; return "__wasm_pro" }(),
				mc,
			)
			a0 := xaBeWasmAsm(acc, i32(tot), i32(rb), i32(n), call(nth(0, pinfo)))
			if ((rb > 0) && (alLen(alGet(fx, "alloca")) > 0)) {
				return xaBeWasmAsm(a0, ltee(alGet(fx, "tsb")), i32(rb), op(107), lset(alGet(fx, "tlow")))
			} else {
				return xaObjWasmLocalSet(alGet(fx, "tsb"), a0)
			}
		} else {
			ta := alGet(fx, "ta")
			lim := func() any { if alTruthy(ng) { return xaBeWasmShadowLo() }; return xaBeWasmShadowSoft() }()
			err := xaBeWasmFidx(
				func() any { if alTruthy(ng) { return "rt_wasm_stack_trap" }; return "rt_sb_stack_err" }(),
				mc,
			)
			a0 := xaBeWasmAsm(
				acc,
				gget(xaBeWasmGSsp()),
				i64(tot),
				op(125),
				ltee(ta),
				i64(lim),
				op(83),
				if_(64),
				call(err),
				unreach(),
				end(),
				lget(ta),
				op(167),
				lset(alGet(fx, "tlow")),
				lget(ta),
				i64(rb),
				op(124),
				op(167),
				lset(alGet(fx, "tsb")),
				gget(xaBeWasmGFp()),
				lset(alGet(fx, "tprev")),
				lget(alGet(fx, "tsb")),
				lget(alGet(fx, "tprev")),
				mem(55, 3, alWrap((8 * alWrap((n + 1))))),
				lget(alGet(fx, "tsb")),
				i64(n),
				mem(55, 3, alWrap((8 * n))),
			)
			a1 := func() any { if (n > 0) { return xaBeWasmAsm(a0, lget(alGet(fx, "tsb")), i32(0), i32(alWrap((8 * n))), mfill()) }; return a0 }()
			__th_1 := a1
			__th_2 := xaObjWasmLocalGet(alGet(fx, "tsb"), __th_1)
			__th_3 := xaObjWasmOp(173, __th_2)
			__th_4 := xaObjWasmI64Const(alWrap((8 * alWrap((n + 1)))), __th_3)
			__th_5 := xaObjWasmOp(124, __th_4)
			__th_6 := xaObjWasmGlobalSet(xaBeWasmGFp(), __th_5)
			__th_7 := xaObjWasmLocalGet(ta, __th_6)
			return xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_7)
		}
	}
}

// Index of an edge target in the emitted block order.
func xaBeWasmEdgeIdx(bref any, fx any) any {
	return alGet(alGet(fx, "bidx"), xaAirVOpArg1(bref))
}

// Number of structured labels already closed upon entering b.
func xaBeWasmLabelLevel(fx any, b any) any {
	return alGet(alGet(fx, "label-levels"), b)
}

// Translate a forward edge into its Wasm label depth, using `lstack` under structured CFG or failing closed.
func xaBeWasmFwdDepth(bi any, j any, d any, fx any) any {
	ls := alGet(fx, "lstack")
	if (!(ls == nil)) {
		return xaBeWasmScfgDepth(alSym("blk"), j, d, ls)
	} else {
		level := xaBeWasmLabelLevel(fx, j)
		if (level <= xaBeWasmLabelLevel(fx, alWrap((j - 1)))) {
			panic("xa-be-wasm: missing forward branch label")
		} else {
			return alWrap((alWrap((alWrap((level - xaBeWasmLabelLevel(fx, bi))) - 1)) + d))
		}
	}
}

// Emit just the parallel copy of an edge. The stack holds all arguments before any destination is written.
func xaBeWasmEdgeCopy(bref any, j any, fx any, mc any, acc any) any {
	params := alGet(alGet(fx, "bparams"), j)
	r := xaBeWasmEdgePush(xaAirVOpArg2(bref), params, fx, mc, acc)
	return alCons(xaBeWasmEdgePop(reverse(params), fx, alHead(r)), alTail(r))
}

// Assign block-parameter locals and branch, omitting the jump on a top-level fallthrough.
func xaBeWasmEdge(bref any, bi any, d any, fx any, mc any, acc any) any {
	j := xaBeWasmEdgeIdx(bref, fx)
	r := xaBeWasmEdgeCopy(bref, j, fx, mc, acc)
	a1 := alHead(r)
	return alCons(func() any {
		if ((j == alWrap((bi + 1))) && (d == 0)) {
			return a1
		} else if (j > bi) {
			return xaObjWasmBr(xaBeWasmFwdDepth(bi, j, d, fx), a1)
		} else {
			return xaBeWasmBackEdge(bi, j, d, fx, a1)
		}
	}(), alTail(r))
}

// Jump back to the enclosing Wasm loop directly under structured CFG, or via `$tpc` dispatch for irreducible CFGs.
func xaBeWasmBackEdge(bi any, j any, d any, fx any, acc any) any {
	ls := alGet(fx, "lstack")
	if (!(ls == nil)) {
		return xaObjWasmBr(xaBeWasmScfgDepth(alSym("loop"), j, d, ls), acc)
	} else {
		route := alGet(fx, "dispatch")
		a1 := func() any { if (route == nil) { return acc }; return xaObjWasmLocalSet(alGet(fx, "tpc"), xaObjWasmI32Const(alGet(route, j), acc)) }()
		depth := alWrap((alGet(fx, "nlabels") - xaBeWasmLabelLevel(fx, bi)))
		return xaObjWasmBr(alWrap((depth + d)), a1)
	}
}

// Push edge arguments converted to the target parameters' valtypes.
func xaBeWasmEdgePush(eargs any, params any, fx any, mc any, acc any) any {
	if ((eargs == nil) && (params == nil)) {
		return alCons(acc, mc)
	} else if ((eargs == nil) || (params == nil)) {
		panic(alCat("xa-be-wasm: block argument count mismatch in ", alStr(alGet(fx, "name"))))
	} else {
		r := xaBeWasmOp(alHead(eargs), xaBeWasmLvt(alHead(params), fx), nil, fx, mc, acc)
		return xaBeWasmEdgePush(alTail(eargs), alTail(params), fx, alTail(r), alHead(r))
	}
}

// Pop edge values into the target parameter locals or shadow slots (reverse order).
func xaBeWasmEdgePop(rparams any, fx any, acc any) any {
	if (rparams == nil) {
		return acc
	} else {
		nm := alHead(rparams)
		srm := alGet(fx, "slot-res")
		sk := func() any { if (srm == nil) { return nil }; return alGet(srm, nm) }()
		if (!(sk == nil)) {
			ta := alGet(fx, "ta")
			return xaBeWasmEdgePop(
				alTail(rparams),
				fx,
				func() any {
					__th_1 := acc
					__th_2 := xaObjWasmLocalSet(ta, __th_1)
					__th_3 := xaObjWasmLocalGet(alGet(fx, "tsb"), __th_2)
					__th_4 := xaObjWasmLocalGet(ta, __th_3)
					return xaObjWasmMem(55, 3, alWrap((8 * sk)), __th_4)
				}(),
			)
		} else {
			return xaBeWasmEdgePop(alTail(rparams), fx, xaObjWasmLocalSet(xaBeWasmLoc(nm, fx), acc))
		}
	}
}

// A no-argument forward non-fallthrough edge (or structured back-edge) can branch on i32 directly via `br_if`.
func xaBeWasmBrifP(bref any, bi any, fx any) any {
	j := xaBeWasmEdgeIdx(bref, fx)
	return ((xaAirVOpArg2(bref) == nil) &&
		((j > alWrap((bi + 1))) || ((!(alGet(fx, "lstack") == nil)) && (j <= bi))))
}

// Emit `br_if` to the compact label of a no-argument forward edge or structured loop header.
func xaBeWasmBrif(bref any, bi any, d any, fx any, acc any) any {
	j := xaBeWasmEdgeIdx(bref, fx)
	if (j <= bi) {
		return xaObjWasmBrIf(xaBeWasmScfgDepth(alSym("loop"), j, d, alGet(fx, "lstack")), acc)
	} else {
		return xaObjWasmBrIf(xaBeWasmFwdDepth(bi, j, d, fx), acc)
	}
}

// An edge to the next emitted block can fall through after assigning its arguments.
func xaBeWasmFallP(bref any, bi any, fx any) any {
	return (xaBeWasmEdgeIdx(bref, fx) == alWrap((bi + 1)))
}

// Emit a conditional arm, treating the immediate successor as fallthrough out of the `if`.
func xaBeWasmBrArm(bref any, bi any, d any, fx any, mc any, acc any) any {
	if alTruthy(xaBeWasmFallP(bref, bi, fx)) {
		return xaBeWasmEdgeCopy(bref, alWrap((bi + 1)), fx, mc, acc)
	} else {
		return xaBeWasmEdge(bref, bi, d, fx, mc, acc)
	}
}

// Emit a top-level conditional terminator, folding negated treed comparisons directly into inverted opcodes.
func xaBeWasmEmitBr(args any, bi any, fx any, mc any, acc any) any {
	c0 := nth(0, args)
	bt := nth(1, args)
	bf := nth(2, args)
	tf := xaBeWasmFallP(bt, bi, fx)
	ff := xaBeWasmFallP(bf, bi, fx)
	if alTruthy(xaBeWasmBrifP(bt, bi, fx)) {
		r0 := xaBeWasmPushBrCond(c0, nil, fx, mc, acc)
		return xaBeWasmEdge(bf, bi, 0, fx, alTail(r0), xaBeWasmBrif(bt, bi, 0, fx, alHead(r0)))
	} else if alTruthy(xaBeWasmBrifP(bf, bi, fx)) {
		r0 := xaBeWasmPushBrCond(c0, true, fx, mc, acc)
		return xaBeWasmEdge(bt, bi, 0, fx, alTail(r0), xaBeWasmBrif(bf, bi, 0, fx, alHead(r0)))
	} else if (alTruthy(ff) && (xaAirVOpArg2(bf) == nil)) {
		r0 := xaBeWasmPushBrCond(c0, nil, fx, mc, acc)
		r1 := xaBeWasmBrArm(bt, bi, 1, fx, alTail(r0), xaObjWasmIf(64, alHead(r0)))
		return alCons(xaObjWasmEnd(alHead(r1)), alTail(r1))
	} else if (alTruthy(tf) && (xaAirVOpArg2(bt) == nil)) {
		r0 := xaBeWasmPushBrCond(c0, true, fx, mc, acc)
		r1 := xaBeWasmBrArm(bf, bi, 1, fx, alTail(r0), xaObjWasmIf(64, alHead(r0)))
		return alCons(xaObjWasmEnd(alHead(r1)), alTail(r1))
	} else {
		r0 := xaBeWasmPushBrCond(c0, nil, fx, mc, acc)
		r1 := xaBeWasmBrArm(bt, bi, 1, fx, alTail(r0), xaObjWasmIf(64, alHead(r0)))
		r2 := xaBeWasmBrArm(bf, bi, 1, fx, alTail(r1), xaObjWasmElse(alHead(r1)))
		a1 := xaObjWasmEnd(alHead(r2))
		return alCons(func() any { if (alTruthy(tf) || alTruthy(ff)) { return a1 }; return xaObjWasmUnreachable(a1) }(), alTail(r2))
	}
}

// Lower `ret vals`: primary result, extra results into $mv globals, $mvn, frame pop, return.
func xaBeWasmEmitRet(vals any, fx any, mc any, acc any) any {
	res := alGet(fx, "res")
	r0 := func() any {
		if (res == nil) {
			return alCons(acc, mc)
		} else if (vals == nil) {
			return alCons(xaBeWasmConv(126, alHead(res), xaObjWasmI64Const(7, acc)), mc)
		} else {
			return xaBeWasmOp(alHead(vals), alHead(res), nil, fx, mc, acc)
		}
	}()
	r1 := xaBeWasmRetExtra(
		func() any { if (vals == nil) { return nil }; return alTail(vals) }(),
		1,
		fx,
		alTail(r0),
		alHead(r0),
	)
	cnt := func() any { if (vals == nil) { return 1 }; return xaListLen(vals) }()
	skipMvn := ((cnt == 1) && ((res == nil) || (alHead(res) == 124) || (alHead(res) == 125)))
	e1 := func() any {
		if (alTruthy(alGet(fx, "framed")) &&
			(cnt == 1) &&
			(!alTruthy(skipMvn)) &&
			alTruthy(xaBeWasmOutlinedFrameP(fx, alTail(r1)))) {
			return xaBeWasmFnInfo("__wasm_epi1", alTail(r1))
		} else {
			return nil
		}
	}()
	if (!(e1 == nil)) {
		return alCons(xaObjWasmReturn(xaObjWasmCall(nth(0, e1), alHead(r1))), alTail(r1))
	} else if alTruthy(skipMvn) {
		return alCons(xaObjWasmReturn(xaBeWasmEpi(fx, alTail(r1), alHead(r1))), alTail(r1))
	} else {
		return alCons(func() any {
			__th_1 := alHead(r1)
			__th_2 := xaObjWasmI32Const(cnt, __th_1)
			__th_3 := xaObjWasmGlobalSet(xaBeWasmGMvn(), __th_2)
			__th_4 := xaBeWasmEpi(fx, alTail(r1), __th_3)
			return xaObjWasmReturn(__th_4)
		}(), alTail(r1))
	}
}

// Store extra results into $mv_k (as raw 64-bit words).
func xaBeWasmRetExtra(vals any, k any, fx any, mc any, acc any) any {
	if ((vals == nil) || (k > 7)) {
		return alCons(acc, mc)
	} else {
		vt := xaBeWasmVt(xaBeWasmOpty(alHead(vals), fx))
		r := xaBeWasmOp(
			alHead(vals),
			func() any { if (vt == 124) { return 124 }; return 126 }(),
			nil,
			fx,
			mc,
			acc,
		)
		a1 := xaObjWasmGlobalSet(
			xaBeWasmGMv(k),
			func() any { if (vt == 124) { return alCons(189, alHead(r)) }; return alHead(r) }(),
		)
		return xaBeWasmRetExtra(alTail(vals), alWrap((k + 1)), fx, alTail(r), a1)
	}
}

// After a non-tail call left a primary result of valtype pvt, convert it to this function's result and return.
func xaBeWasmRetAfterCall(pvt any, fx any, mc any, acc any) any {
	res := alGet(fx, "res")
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
	__th_2 := xaBeWasmEpi(fx, mc, __th_1)
	return xaObjWasmReturn(__th_2)
}

// Retguard code for a tailcall attribute list (0 = MV truncation only, nil = none).
func xaBeWasmRetguard(attrs any) any {
	return xaBeA64RetguardCode(attrs)
}

// Tail call f: `return_call`, or `call` + `return` under --wasm-no-tail-call (hosts without the tail-call proposal).
func xaBeWasmRcall(f any, mc any, acc any) any {
	if alTruthy(xaBeWasmO(mc, "no-tail-call")) {
		return xaObjWasmReturn(xaObjWasmCall(f, acc))
	} else {
		return xaObjWasmReturnCall(f, acc)
	}
}

// Tail call through the closure table at type ty: `return_call_indirect`, or `call_indirect` + `return`.
func xaBeWasmRicall(ty any, mc any, acc any) any {
	if alTruthy(xaBeWasmO(mc, "no-tail-call")) {
		return xaObjWasmReturn(xaObjWasmCallIndirect(ty, acc))
	} else {
		return xaObjWasmReturnCallIndirect(ty, acc)
	}
}

// Lower tailcall / tailcall.u: wasm `return_call` (call + return under --wasm-no-tail-call) when result types
// match, else call + return.
func xaBeWasmEmitTailcall(tm any, fx any, mc any, acc any) any {
	args := xaAirTermArgs(tm)
	nm := xaAirVCalleeName(args)
	info := xaBeWasmFnInfo(nm, mc)
	_ = func() any { if (info == nil) { return func() any { panic(alCat("unsupported on wasm32: tail call to unknown function ", alStr(nm))) }() }; return true }()
	res := alGet(fx, "res")
	same := alEqual(res, xaBeWasmInfoRvts(info))
	tg := xaBeWasmRetguard(xaAirTermAttrs(tm))
	if (alTruthy(same) && (tg == nil) && (!(alTruthy(xaBeWasmVariadicP(nm, mc))))) {
		r := xaBeWasmOps(alTail(args), xaBeWasmInfoPvts(info), fx, mc, acc)
		return alCons(xaBeWasmRcall(nth(0, info), alTail(r), xaBeWasmEpi(fx, alTail(r), alHead(r))), alTail(r))
	} else {
		cr := xaBeWasmEmitCallCore(nm, alTail(args), fx, mc, acc)
		return alCons(xaBeWasmGuardRet(tg, nth(2, cr), fx, nth(1, cr), xaBeWasmCallLegacy(info, nth(0, cr))), nth(1, cr))
	}
}

// Apply an optional return guard to the call result on the stack, then return it.
func xaBeWasmGuardRet(tg any, pvt any, fx any, mc any, acc any) any {
	if ((tg == nil) || (pvt == nil)) {
		return xaBeWasmRetAfterCall(pvt, fx, mc, acc)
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
		return xaBeWasmRetAfterCall(func() any { if (tg == 0) { return pvt }; return 126 }(), fx, mc, __th_3)
	}
}

// Stage a tail-call handoff. The thunk consumes this buffer before the next safepoint.
func xaBeWasmStageTail(args any, j any, fx any, mc any, acc any) any {
	if (args == nil) {
		return alCons(acc, mc)
	} else {
		a0 := xaBeWasmAddr32("rt_wasm_tail_argv", (8 * j), acc)
		r := xaBeWasmOp(alHead(args), 126, nil, fx, mc, a0)
		return xaBeWasmStageTail(
			alTail(args),
			alWrap((j + 1)),
			fx,
			alTail(r),
			xaObjWasmMem(55, 3, 0, alHead(r)),
		)
	}
}

// Lower tailcall.clo: true `return_call_indirect` through the uniform closure ABI, or guarded call + return.
func xaBeWasmEmitTailcallClo(tm any, fx any, mc any, acc any) any {
	args := xaAirTermArgs(tm)
	cargs := alTail(args)
	tg := xaBeWasmRetguard(xaAirTermAttrs(tm))
	argc := xaListLen(cargs)
	tailP := ((tg == nil) && (argc <= 1024) && alEqual(alGet(fx, "res"), []any{126}))
	r1 := func() any { if alTruthy(tailP) { return xaBeWasmStageTail(cargs, 0, fx, mc, acc) }; return xaBeWasmStage(cargs, 0, fx, mc, acc) }()
	r2 := xaBeWasmCloCallee(alHead(args), argc, tailP, fx, alTail(r1), alHead(r1))
	if alTruthy(tailP) {
		return alCons(xaBeWasmRicall(xaBeWasmCloType(), alTail(r2), xaBeWasmEpi(fx, alTail(r2), alHead(r2))), alTail(r2))
	} else {
		return alCons(xaBeWasmGuardRet(tg, 126, fx, alTail(r2), xaObjWasmCallIndirect(xaBeWasmCloType(), alHead(r2))), alTail(r2))
	}
}

// Map a trap kind to its runtime error routine.
func xaBeWasmTrapFn(kind any) any {
	if alEqual(kind, "user_str") {
		return "rt_wasm_error_str"
	} else {
		return xaBeA64TrapLabel(kind)
	}
}

// Lower a block's terminator at the outer level of its structured body.
func xaBeWasmLowerTerm(tm any, bi any, fx any, mc any, acc any) any {
	op := alStr(xaAirTermOp(tm))
	args := xaAirTermArgs(tm)
	if alEqual(op, "jump") {
		return xaBeWasmEdge(alHead(args), bi, 0, fx, mc, acc)
	} else if alEqual(op, "br") {
		return xaBeWasmEmitBr(args, bi, fx, mc, acc)
	} else if alEqual(op, "switch") {
		return xaBeWasmEmitSwitch(args, bi, 0, fx, mc, acc)
	} else if alEqual(op, "ret") {
		res := alGet(fx, "res")
		if (!pairp(alTail(res))) {
			return xaBeWasmEmitRet(args, fx, mc, acc)
		} else {
			r := xaBeWasmOps(args, res, fx, mc, acc)
			return alCons(xaObjWasmReturn(xaBeWasmEpi(fx, alTail(r), alHead(r))), alTail(r))
		}
	} else if (alEqual(op, "tailcall") || alEqual(op, "tailcall.u")) {
		return xaBeWasmEmitTailcall(tm, fx, mc, acc)
	} else if alEqual(op, "tailcall.rt") {
		return xaBeWasmEmitTailcall(tm, fx, mc, acc)
	} else if alEqual(op, "tailcall.clo") {
		return xaBeWasmEmitTailcallClo(tm, fx, mc, acc)
	} else if alEqual(op, "trap") {
		kind := alStr(xaAirVOpArg1(alHead(args)))
		if alEqual(kind, "user") {
			targs := alTail(args)
			r := xaBeWasmStage(targs, 0, fx, mc, acc)
			return alCons(func() any {
				__th_1 := alHead(r)
				__th_2 := xaObjWasmI64Const(xaListLen(targs), __th_1)
				__th_3 := xaBeWasmArgv32(fx, __th_2)
				__th_4 := xaObjWasmOp(173, __th_3)
				__th_5 := xaObjWasmCall(nth(0, xaBeWasmFnInfo("rt_b_error", alTail(r))), __th_4)
				return xaObjWasmUnreachable(__th_5)
			}(), alTail(r))
		} else {
			fnm := xaBeWasmTrapFn(kind)
			info := xaBeWasmFnInfo(fnm, mc)
			_ = func() any { if (info == nil) { return func() any { panic(alCat("unsupported on wasm32: trap stub ", fnm)) }() }; return true }()
			np := xaListLen(nth(1, info))
			r := xaBeWasmOps(xaBeWasmTakePad(alTail(args), np, nil), xaBeWasmInfoPvts(info), fx, mc, acc)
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
func xaBeWasmEmitSwitch(args any, bi any, d any, fx any, mc any, acc any) any {
	scrut := alHead(args)
	revRest := reverse(alTail(args))
	dflt := alHead(revRest)
	arms := reverse(alTail(revRest))
	valp := alEqual(xaBeWasmOpty(scrut, fx), "val")
	return xaBeWasmSwitchArms(scrut, valp, arms, dflt, bi, d, fx, mc, acc)
}

// Emit each switch arm test, then the default edge.
func xaBeWasmSwitchArms(scrut any, valp any, arms any, dflt any, bi any, d any, fx any, mc any, acc any) any {
	if (arms == nil) {
		return xaBeWasmEdge(dflt, bi, d, fx, mc, acc)
	} else {
		arm := alHead(arms)
		key := xaAirVOpArg1(arm)
		bref := xaAirVOpArg2(arm)
		r0 := xaBeWasmOp(scrut, 126, nil, fx, mc, acc)
		r1 := func() any {
			if stringp(key) {
				return xaBeWasmSymConst(key, alTail(r0), alHead(r0))
			} else if alTruthy(valp) {
				return xaBeWasmIntVal(key, alTail(r0), alHead(r0))
			} else {
				return alCons(xaObjWasmI64Const(key, alHead(r0)), alTail(r0))
			}
		}()
		r2 := xaBeWasmEdge(bref, bi, alWrap((d + 1)), fx, alTail(r1), xaObjWasmIf(64, alCons(81, alHead(r1))))
		return xaBeWasmSwitchArms(
			scrut,
			valp,
			alTail(arms),
			dflt,
			bi,
			d,
			fx,
			alTail(r2),
			xaObjWasmEnd(alHead(r2)),
		)
	}
}

// Ops the lowering dispatcher implements (used by the fail-closed pre-scan).
func xaBeWasmOpSupportedP(op any) any {
	return alOr(
		alEqual(op, "h.const"),
		func() any {
			return alOr(
				alEqual(op, "h.refine"),
				func() any {
					return alOr(
						alEqual(op, "h.clo.new"),
						func() any {
							return alOr(
								alEqual(op, "h.arena.enter"),
								func() any {
									return alOr(
										alEqual(op, "h.arena.exit"),
										func() any {
											return alOr(
												alEqual(op, "h.mv.call"),
												func() any {
													return alOr(
														alEqual(op, "call"),
														func() any {
															return alOr(
																alEqual(op, "call.u"),
																func() any {
																	return alOr(
																		alEqual(op, "call.rt"),
																		func() any {
																			return alOr(
																				alEqual(op, "call.clo"),
																				func() any {
																					return alOr(
																						alEqual(op, "call.ext"),
																						func() any {
																							return alOr(
																								alEqual(op, "call.ext.raw"),
																								func() any {
																									return alOr(
																										alEqual(op, "v.load"),
																										func() any {
																											return alOr(
																												alEqual(op, "v.store"),
																												func() any {
																													return alOr(
																														alEqual(op, "v.zeroupper"),
																														func() any {
																															return alOr(
																																xaBeWasmSimdOpP(op),
																																func() any {
																																	return ((alLen(op) >= 2) &&
																																		alEqual(alSub(op, 0, 2), "l.") &&
																																		(!(xaAirOpInfo(op) == nil)) &&
																																		(!(alEqual(op, "l.alloca.dyn"))) &&
																																		(!(alEqual(op, "l.load.vol"))) &&
																																		(!(alEqual(op, "l.store.vol"))) &&
																																		(!(alEqual(op, "l.isa"))))
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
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
			} else if (alTruthy(xaBeWasmVopP(op)) &&
				(!(alEqual(op, "v.zeroupper"))) &&
				alTruthy(xaBeWasmO(mc, "no-simd"))) {
				return alCat("SIMD op ", op, " under --wasm-no-simd")
			} else if (alTruthy(xaBeWasmVopP(op)) && alTruthy(xaBeWasmVWideP(op, args, xaAirInstDsts(ins)))) {
				return alCat(op, " of a vector that is not 128 bits wide")
			} else if (alEqual(op, "l.fence") && alTruthy(xaAirVIoFenceOrd(args, xaAirInstAttrs(ins)))) {
				return "native hardware I/O fence"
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

// Mark forward targets that need a label and backward targets that need a dispatcher case, excluding entry.
func xaBeWasmLabelTargets(succs any, i any, minJ any, marks any, back any) any {
	if (succs == nil) {
		return alCons(marks, back)
	} else {
		j := alHead(succs)
		if (j <= i) {
			return xaBeWasmLabelTargets(
				alTail(succs),
				i,
				minJ,
				func() any { if (j == 0) { return marks }; return alPut(marks, j, true) }(),
				alPut(back, j, true),
			)
		} else if (j >= minJ) {
			return xaBeWasmLabelTargets(alTail(succs), i, minJ, alPut(marks, j, true), back)
		} else {
			return xaBeWasmLabelTargets(alTail(succs), i, minJ, marks, back)
		}
	}
}

// Ignore normal fallthroughs and native 2-block loop bodies. An immediate successor of a switch can still be the target of a nested arm.
func xaBeWasmLabelMarks(blks any, infos any, nlb any, i any, n any, layout any) any {
	if (i >= n) {
		return layout
	} else if (!(alGet(nlb, i) == nil)) {
		return xaBeWasmLabelMarks(blks, infos, nlb, alWrap((i + 1)), n, layout)
	} else {
		tm := xaAirBlkTerm(xaAirVBlkAt(blks, i))
		minJ := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "switch")) { return alWrap((i + 1)) }; return alWrap((i + 2)) }()
		return xaBeWasmLabelMarks(
			blks,
			infos,
			nlb,
			alWrap((i + 1)),
			n,
			xaBeWasmLabelTargets(nth(0, alGet(infos, i)), i, minJ, alHead(layout), alTail(layout)),
		)
	}
}

// Map each block to the prefix count of used labels through its entry.
func xaBeWasmLabelLevels(marks any, i any, n any, level any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		level1 := func() any { if (alGet(marks, i) == nil) { return level }; return alWrap((level + 1)) }()
		return xaBeWasmLabelLevels(marks, alWrap((i + 1)), n, level1, alPut(acc, i, level1))
	}
}

// Assign compact PCs to actual backward targets. The extra innermost block gives entry label depth 0.
func xaBeWasmDispatchPlan(back any, levels any, i any, n any, pc any, routes any, depths any) any {
	if (i >= n) {
		return alCons(routes, reverse(depths))
	} else if ((i == 0) || (!(alGet(back, i) == nil))) {
		return xaBeWasmDispatchPlan(
			back,
			levels,
			alWrap((i + 1)),
			n,
			alWrap((pc + 1)),
			alPut(routes, i, pc),
			alCons(alGet(levels, i), depths),
		)
	} else {
		return xaBeWasmDispatchPlan(back, levels, alWrap((i + 1)), n, pc, routes, depths)
	}
}

// True when any instruction in block `insts` is a catch/try handler op requiring local-based frame epilogues.
func xaBeWasmInstsHasHndP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		op := alStr(xaAirInstOp(xaAirVInstAt(insts, i)))
		if (alEqual(op, "h.catch.enter") ||
			alEqual(op, "h.catch.exit") ||
			alEqual(op, "l.catch.enter") ||
			alEqual(op, "h.try") ||
			alEqual(op, "l.try")) {
			return true
		} else {
			return xaBeWasmInstsHasHndP(insts, alWrap((i + 1)), n)
		}
	}
}

// True when any block in `blks` is a catch handler or contains a catch/try handler instruction.
func xaBeWasmFnHasHndP(blks any, bi any, nb any) any {
	if (bi >= nb) {
		return nil
	} else {
		blk := xaAirVBlkAt(blks, bi)
		insts := xaAirBlkInsts(blk)
		if (alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
			alTruthy(xaBeWasmInstsHasHndP(insts, 0, xaAirVNinsts(insts)))) {
			return true
		} else {
			return xaBeWasmFnHasHndP(blks, alWrap((bi + 1)), nb)
		}
	}
}

// Build the function context map (locals, liveness, slots, frame layout, structured CFG, bounds plan) for an AIR fn.
func xaBeWasmMkFx(fn any, dm any, flm any, rtP any, mc any) any {
	blks0 := xaAirFnBlocks(fn)
	nb0 := xaAirVNblks(blks0)
	hasHnd := xaBeWasmFnHasHndP(blks0, 0, nb0)
	scfg := xaBeWasmScfgPlan(blks0, nb0, hasHnd)
	blks := func() any { if (scfg == nil) { return blks0 }; return nth(0, scfg) }()
	nb := xaAirVNblks(blks)
	valtbl := xaAirFnValtbl(fn)
	fps := xaAirFnParams(fn)
	np := xaListLen(fps)
	eps := func() any { if (nb > 0) { return xaAirBlkParams(xaAirVBlkAt(blks, 0)) }; return nil }()
	sp := xaBeWasmSeedParams(fps, eps, 0, map[any]any{}, map[any]any{})
	al := xaBeWasmAssignLocals(blks, 0, nb, alHead(sp), alTail(sp), np, nil)
	next := nth(2, al)
	uses := xaBeWasmKconstUses(blks, 0, nb, map[any]any{})
	kcs := xaBeWasmKconstMap(blks, nb, nth(1, al), dm)
	kc := alHead(kcs)
	lvtbl := func() any { if (alLen(alTail(kcs)) == 0) { return valtbl }; return xaBeWasmKconstValtbl(mapKeys(alTail(kcs)), valtbl) }()
	cfg := xaBeWasmCfgInfo(blks, lvtbl)
	infos := nth(2, cfg)
	nloops := func() any { if (scfg == nil) { return xaBeWasmNloops(blks, infos, nth(1, cfg), nb) }; return alCons(map[any]any{}, map[any]any{}) }()
	layout := func() any { if (scfg == nil) { return xaBeWasmLabelMarks(blks, infos, alTail(nloops), 0, nb, alCons(map[any]any{}, map[any]any{})) }; return alCons(nth(2, scfg), map[any]any{}) }()
	levels := func() any { if (scfg == nil) { return xaBeWasmLabelLevels(alHead(layout), 0, nb, 0, map[any]any{}) }; return map[any]any{} }()
	back := alTail(layout)
	entryOnly := ((!(scfg == nil)) ||
		alEq(alLen(back), func() any { if (alGet(back, 0) == nil) { return 0 }; return 1 }()))
	dispatch := func() any { if alTruthy(entryOnly) { return nil }; return xaBeWasmDispatchPlan(back, levels, 0, nb, 0, map[any]any{}, nil) }()
	livein := xaBeWasmLiveFix(infos, map[any]any{}, nb)
	across := xaBeWasmAcrossAll(blks, infos, livein, 0, nb, lvtbl, alGet(mc, "nogc"), map[any]any{})
	sl := xaBeWasmAssignSlots(mapKeys(across), across, map[any]any{}, 0)
	srm := xaBeWasmSlotResMap(alHead(sl), across, uses, blks)
	vpair := xaBeWasmVpairPlan(blks, nb, nth(1, al), valtbl, uses, srm, alHead(sl))
	mchk := xaBeWasmMchkPlan(blks, infos, nb, scfg, alGet(mc, "nogc"), valtbl)
	ilb := func() any { if (scfg == nil) { return nil }; return nth(4, scfg) }()
	useTlim8 := ((!(alTruthy(xaBeWasmO(mc, "compact")))) &&
		(!alTruthy(rtP)) &&
		(!(ilb == nil)) &&
		(alLen(ilb) > 0))
	bparams := xaBeWasmBparams(blks, 0, nb, map[any]any{})
	k := alTail(sl)
	scan := xaBeWasmScanFn(blks, 0, nb, mc, 0, 0, map[any]any{}, nil, nil)
	s := nth(0, scan)
	r := nth(1, scan)
	hasV128 := alOr(xaBeWasmHasV128LocalP(nth(3, al)), func() any { return xaBeWasmFnHasSdotP(blks, 0, nb) })
	temps := func() any { if alTruthy(hasV128) { return []any{126, 126, 126, 124, 124, 125, 125, 127, 127, 127, 127, 127, 126, 126, 123, 123} }; return []any{126, 126, 126, 124, 124, 125, 125, 127, 127, 127, 127, 127, 126, 126} }()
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
	__th_4 := xaBeWasmMput("kconst", kc, __th_3)
	__th_5 := xaBeWasmMput("tree", xaBeWasmBuildTrees(blks, nb, kc, srm, alHead(sl)), __th_4)
	__th_6 := xaBeWasmMput("vpair-pos", alHead(vpair), __th_5)
	__th_7 := xaBeWasmMput("dead-add16", alTail(vpair), __th_6)
	__th_8 := xaBeWasmMput("nloop-hdr", alHead(nloops), __th_7)
	__th_9 := xaBeWasmMput("nloop-body", alTail(nloops), __th_8)
	__th_10 := xaBeWasmMput("scfg", scfg, __th_9)
	__th_11 := xaBeWasmMput("in-loop-blks", ilb, __th_10)
	__th_12 := xaBeWasmMput("use-tlim8", useTlim8, __th_11)
	__th_13 := xaBeWasmMput("mchk-skip", alHead(mchk), __th_12)
	__th_14 := xaBeWasmMput("mchk-span", alTail(mchk), __th_13)
	__th_15 := xaBeWasmMput("lvtbl", lvtbl, __th_14)
	__th_16 := xaBeWasmMput("loc", nth(0, al), __th_15)
	__th_17 := xaBeWasmMput("lvt", nth(1, al), __th_16)
	__th_18 := xaBeWasmMput("ltypes", xaBeWasmRevcat(temps, nth(3, al)), __th_17)
	__th_19 := xaBeWasmMput("ta", next, __th_18)
	__th_20 := xaBeWasmMput("tb", alWrap((next + 1)), __th_19)
	__th_21 := xaBeWasmMput("tc", alWrap((next + 2)), __th_20)
	__th_22 := xaBeWasmMput("tf", alWrap((next + 3)), __th_21)
	__th_23 := xaBeWasmMput("tf2", alWrap((next + 4)), __th_22)
	__th_24 := xaBeWasmMput("tg", alWrap((next + 5)), __th_23)
	__th_25 := xaBeWasmMput("tg2", alWrap((next + 6)), __th_24)
	__th_26 := xaBeWasmMput("ti", alWrap((next + 7)), __th_25)
	__th_27 := xaBeWasmMput("ti2", alWrap((next + 8)), __th_26)
	__th_28 := xaBeWasmMput("tpc", alWrap((next + 9)), __th_27)
	__th_29 := xaBeWasmMput("tsb", alWrap((next + 10)), __th_28)
	__th_30 := xaBeWasmMput("tlow", alWrap((next + 11)), __th_29)
	__th_31 := xaBeWasmMput("tprev", alWrap((next + 12)), __th_30)
	__th_32 := xaBeWasmMput("tlim8", alWrap((next + 13)), __th_31)
	__th_33 := xaBeWasmMput(
		"tv0",
		func() any { if alTruthy(hasV128) { return alWrap((next + 14)) }; return nil }(),
		__th_32,
	)
	__th_34 := xaBeWasmMput(
		"tv1",
		func() any { if alTruthy(hasV128) { return alWrap((next + 15)) }; return nil }(),
		__th_33,
	)
	__th_35 := xaBeWasmMput("slots", alHead(sl), __th_34)
	__th_36 := xaBeWasmMput("slot-res", srm, __th_35)
	__th_37 := xaBeWasmMput("K", k, __th_36)
	__th_38 := xaBeWasmMput("S", s, __th_37)
	__th_39 := xaBeWasmMput("N", alWrap((k + s)), __th_38)
	__th_40 := xaBeWasmMput("R", alWrap((xaBeWasmAlign(r, 16) + nat)), __th_39)
	__th_41 := xaBeWasmMput("alloca", nth(2, scan), __th_40)
	__th_42 := xaBeWasmMput("framed", framed, __th_41)
	__th_43 := xaBeWasmMput("has-hnd", hasHnd, __th_42)
	__th_44 := xaBeWasmMput("noguard", xaAirVHasAttrP(xaAirFnAttrs(fn), "noguard"), __th_43)
	__th_45 := xaBeWasmMput("across", across, __th_44)
	__th_46 := xaBeWasmMput("ssync", xaBeWasmSsyncSkip(blks, infos, nb, across, bparams), __th_45)
	__th_47 := xaBeWasmMput("bidx", nth(1, cfg), __th_46)
	__th_48 := xaBeWasmMput("bparams", bparams, __th_47)
	__th_49 := xaBeWasmMput("nb", nb, __th_48)
	__th_50 := xaBeWasmMput("back", (alLen(back) > 0), __th_49)
	__th_51 := xaBeWasmMput("dispatch", alHead(dispatch), __th_50)
	__th_52 := xaBeWasmMput("dispatch-depths", alTail(dispatch), __th_51)
	__th_53 := xaBeWasmMput("label-levels", levels, __th_52)
	__th_54 := xaBeWasmMput("nlabels", alLen(alHead(layout)), __th_53)
	__th_55 := xaBeWasmMput(
		"res",
		func() any {
			info := func() any { if (alGet(mc, "fns") == nil) { return nil }; return xaBeWasmFnInfo(xaAirFnName(fn), mc) }()
			if (info == nil) {
				return xaBeWasmResVts(rets)
			} else {
				return xaBeWasmInfoRvts(info)
			}
		}(),
		__th_54,
	)
	__th_56 := xaBeWasmMput("rets", rets, __th_55)
	__th_57 := xaBeWasmMput("dm", dm, __th_56)
	__th_58 := xaBeWasmMput("flm", flm, __th_57)
	return xaBeWasmMput("rt-p", rtP, __th_58)
}

// Emit one block's instructions and terminator, wrapping native 2-block loops in a direct Wasm `loop ... br 0 ... end`.
func xaBeWasmEmitBlk(b any, bi any, fx any, mc any, acc any) any {
	hdr := alGet(alGet(fx, "nloop-hdr"), bi)
	bodyH := alGet(alGet(fx, "nloop-body"), bi)
	a0 := func() any { if (hdr == nil) { return acc }; return xaObjWasmLoop(64, acc) }()
	insts := xaAirBlkInsts(b)
	r := xaBeWasmEmitInsts(insts, 0, xaAirVNinsts(insts), bi, fx, mc, a0)
	tm := xaAirBlkTerm(b)
	r1 := func() any {
		if (tm == nil) {
			return alCons(xaObjWasmUnreachable(alHead(r)), alTail(r))
		} else if (!(hdr == nil)) {
			return xaBeWasmEmitNloopBr(tm, bi, fx, alTail(r), alHead(r))
		} else if (!(bodyH == nil)) {
			return xaBeWasmEmitNloopBack(tm, bodyH, fx, alTail(r), alHead(r))
		} else {
			return xaBeWasmLowerTerm(tm, bi, fx, alTail(r), alHead(r))
		}
	}()
	if (bodyH == nil) {
		return r1
	} else {
		return alCons(xaObjWasmEnd(alHead(r1)), alTail(r1))
	}
}

// Emit a block's instructions in order (skipping treed or fused-add16 defs, and fusing paired 2x128-bit vector accesses).
func xaBeWasmEmitInsts(insts any, i any, n any, bi any, fx any, mc any, acc any) any {
	if (i >= n) {
		return alCons(acc, mc)
	} else {
		ins := xaAirVInstAt(insts, i)
		ds := xaAirInstDsts(ins)
		dn := func() any { if (pairp(ds) && (alTail(ds) == nil)) { return xaAirVDstName(alHead(ds)) }; return nil }()
		if ((!(dn == nil)) &&
			((!(xaBeWasmTreeOf(dn, fx) == nil)) || (!(alGet(alGet(fx, "dead-add16"), dn) == nil)))) {
			return xaBeWasmEmitInsts(insts, alWrap((i + 1)), n, bi, fx, mc, acc)
		} else if (!(alGet(alGet(fx, "vpair-pos"), alWrap((alWrap((bi * 4294967296)) + i))) == nil)) {
			r := xaBeWasmEmitVpair(ins, xaAirVInstAt(insts, alWrap((i + 1))), fx, mc, acc)
			return xaBeWasmEmitInsts(insts, alWrap((i + 2)), n, bi, fx, alTail(r), alHead(r))
		} else {
			src := xaAirInstSrc(ins)
			acc0 := func() any { if ((!(src == nil)) && (!(xaBeWasmO(mc, "dbg") == nil))) { return alCons([]any{alSym("dbg"), src}, acc) }; return acc }()
			r := xaBeWasmLowerInst(ins, bi, i, fx, mc, acc0)
			a1 := func() any { if (alTruthy(alGet(fx, "use-tlim8")) && alTruthy(xaBeWasmMayGrowP(ins, alGet(alTail(r), "nogc")))) { return xaObjWasmLocalSet(alGet(fx, "tlim8"), xaObjWasmGlobalGet(xaBeWasmGLim(8), alHead(r))) }; return alHead(r) }()
			return xaBeWasmEmitInsts(insts, alWrap((i + 1)), n, bi, fx, alTail(r), a1)
		}
	}
}

// Emit all blocks in order, closing a Wasm label only when the next block has one.
func xaBeWasmEmitBlks(blks any, i any, n any, fx any, mc any, acc any) any {
	if (i >= n) {
		return alCons(acc, mc)
	} else {
		r := xaBeWasmEmitBlk(xaAirVBlkAt(blks, i), i, fx, mc, acc)
		close_2 := ((i < alWrap((n - 1))) && (xaBeWasmLabelLevel(fx, i) < xaBeWasmLabelLevel(fx, alWrap((i + 1)))))
		a1 := func() any { if alTruthy(close_2) { return xaObjWasmEnd(alHead(r)) }; return alHead(r) }()
		return xaBeWasmEmitBlks(blks, alWrap((i + 1)), n, fx, alTail(r), a1)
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

// Force a collection at the slow allocator boundary when the host enables the test mode.
func xaBeWasmAllocPro(nm any, mc any, acc any) any {
	if alEqual(nm, "rt_alloc") {
		__th_1 := acc
		__th_2 := xaObjWasmGlobalGet(xaBeWasmGGcStress(), __th_1)
		__th_3 := xaObjWasmIf(64, __th_2)
		__th_4 := xaObjWasmLocalGet(0, __th_3)
		__th_5 := xaBeWasmRcall(xaBeWasmFidx("rt_alloc_slow", mc), mc, __th_4)
		return xaObjWasmEnd(__th_5)
	} else if alEqual(nm, "rt_b_cons") {
		__th_1 := acc
		__th_2 := xaObjWasmGlobalGet(xaBeWasmGGcStress(), __th_1)
		__th_3 := xaObjWasmIf(64, __th_2)
		__th_4 := xaObjWasmLocalGet(0, __th_3)
		__th_5 := xaObjWasmLocalGet(1, __th_4)
		__th_6 := xaBeWasmRcall(xaBeWasmFidx("rt_cons_slow", mc), mc, __th_5)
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

// Enter the loop's first block or the block selected by a previously taken backward edge.
func xaBeWasmEmitDispatch(fx any, acc any) any {
	depths := alGet(fx, "dispatch-depths")
	if (depths == nil) {
		return acc
	} else {
		__th_1 := acc
		__th_2 := xaObjWasmBlock(64, __th_1)
		__th_3 := xaObjWasmLocalGet(alGet(fx, "tpc"), __th_2)
		__th_4 := xaObjWasmBrTable(depths, 0, __th_3)
		return xaObjWasmEnd(__th_4)
	}
}

// Spill entry parameters that are slot-resident into their shadow slots once after the frame prologue.
func xaBeWasmInitSlotParamsLoop(fps any, eps any, i any, srm any, tsb any, acc any) any {
	if (fps == nil) {
		return acc
	} else {
		fnm := xaAirVParamName(alHead(fps))
		enm := func() any { if pairp(eps) { return xaAirVParamName(alHead(eps)) }; return nil }()
		k1 := alGet(srm, fnm)
		k2 := func() any { if ((!(enm == nil)) && (!(alEqual(enm, fnm)))) { return alGet(srm, enm) }; return nil }()
		a1 := func() any {
			if (k1 == nil) {
				return acc
			} else {
				__th_1 := acc
				__th_2 := xaObjWasmLocalGet(tsb, __th_1)
				__th_3 := xaObjWasmLocalGet(i, __th_2)
				return xaObjWasmMem(55, 3, alWrap((8 * k1)), __th_3)
			}
		}()
		a2 := func() any {
			if (k2 == nil) {
				return a1
			} else {
				__th_1 := a1
				__th_2 := xaObjWasmLocalGet(tsb, __th_1)
				__th_3 := xaObjWasmLocalGet(i, __th_2)
				return xaObjWasmMem(55, 3, alWrap((8 * k2)), __th_3)
			}
		}()
		return xaBeWasmInitSlotParamsLoop(
			alTail(fps),
			func() any { if pairp(eps) { return alTail(eps) }; return nil }(),
			alWrap((i + 1)),
			srm,
			tsb,
			a2,
		)
	}
}

// Spill any slot-resident entry parameters into their shadow slots before entering the CFG loop.
func xaBeWasmInitSlotParams(fn any, fx any, acc any) any {
	srm := alGet(fx, "slot-res")
	if ((srm == nil) || (alLen(srm) == 0)) {
		return acc
	} else {
		blks := xaAirFnBlocks(fn)
		eps := func() any { if (xaAirVNblks(blks) > 0) { return xaAirBlkParams(xaAirVBlkAt(blks, 0)) }; return nil }()
		return xaBeWasmInitSlotParamsLoop(xaAirFnParams(fn), eps, 0, srm, alGet(fx, "tsb"), acc)
	}
}

// Emit the whole function body (prologue + structured reducible CFG or fallback dispatcher), returning (body-rev . mc).
func xaBeWasmEmitBody(fn any, fx any, mc any) any {
	if (!(alGet(fx, "scfg") == nil)) {
		return xaBeWasmScfgEmitBody(fn, fx, mc)
	} else {
		blks := xaAirFnBlocks(fn)
		a0 := xaBeWasmInitSlotParams(fn, fx, xaBeWasmPro(fx, mc, xaBeWasmAllocPro(xaAirFnName(fn), mc, nil)))
		back := alGet(fx, "back")
		a1 := xaBeWasmOpenBlocks(
			alGet(fx, "nlabels"),
			func() any { if alTruthy(back) { return xaObjWasmLoop(64, a0) }; return a0 }(),
		)
		r := xaBeWasmEmitBlks(blks, 0, alGet(fx, "nb"), fx, mc, xaBeWasmEmitDispatch(fx, a1))
		a2 := func() any { if alTruthy(back) { return xaObjWasmEnd(alHead(r)) }; return alHead(r) }()
		return alCons(xaObjWasmUnreachable(a2), alTail(r))
	}
}

// Compile one AIR function to (list name type-params type-results locals body-rev), threading mc. Dual-width AVX2
// selects legalize to 2x128-bit SIMD128 loops (failing closed to xa-air-opt-lv-avx2-strip-fn on unsupported shapes);
// under --wasm-no-simd they strip to 128-bit, scalarize 128-bit copies, and reject any remaining v128 value.
func xaBeWasmCompileFn(fn00 any, dm any, flm any, rtP any, mc any) any {
	ns := xaBeWasmO(mc, "no-simd")
	leaf := func() any { if alTruthy(rtP) { return xaBeWasmMediaLeafRec(xaAirFnName(fn00), ns) }; return nil }()
	if (!(leaf == nil)) {
		return alCons(leaf, mc)
	} else {
		fn0 := func() any { if alTruthy(ns) { return xaAirOptLvAvx2StripFn(fn00) }; return xaBeWasmW256Fn(fn00, mc) }()
		fn1 := func() any { if alTruthy(ns) { return xaBeWasmNosimdFn(fn0) }; return fn0 }()
		fn := xaBeWasmPruneFn(fn1)
		nm := xaAirFnName(fn)
		pv := xaBeWasmParamVts(xaAirFnParams(fn), nil)
		msg := xaBeWasmFnUnsup(fn, mc)
		if (!(msg == nil)) {
			panic(alCat("unsupported on wasm32: ", msg, " in ", alStr(nm)))
		} else {
			fx := xaBeWasmMkFx(fn, dm, flm, rtP, mc)
			_ = func() any {
				if (alTruthy(ns) &&
					(alTruthy(xaAirVInListP(123, pv)) ||
						alTruthy(xaAirVInListP(123, alGet(fx, "res"))) ||
						alTruthy(xaAirVInListP(123, alGet(fx, "ltypes"))))) {
					panic(alCat("unsupported on wasm32 with --wasm-no-simd: v128 value in ", alStr(nm)))
				} else {
					return true
				}
			}()
			r := xaBeWasmEmitBody(fn, fx, mc)
			mc1 := xaObjWasmRecDbgVmap(alTail(r), rtP, nm, fn, fx, pv)
			return alCons([]any{nm, pv, alGet(fx, "res"), reverse(alGet(fx, "ltypes")), alHead(r)}, mc1)
		}
	}
}

// Add one reference to each of names in the count map m.
func xaBeWasmNsBump(names any, m any) any {
	if (names == nil) {
		return m
	} else {
		c := alGet(m, alHead(names))
		return xaBeWasmNsBump(
			alTail(names),
			alPut(m, alHead(names), func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
		)
	}
}

// --wasm-no-simd use counts of a block's instructions, threading (all references, v.store value references, names
// defined by 128-bit v.load).
func xaBeWasmNsCountInsts(insts any, i any, n any, c any) any {
	if (i >= n) {
		return c
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		d := alHead(xaAirInstDsts(ins))
		v := func() any { if alEqual(op, "v.store") { return nth(3, args) }; return nil }()
		return xaBeWasmNsCountInsts(
			insts,
			alWrap((i + 1)),
			n,
			[]any{
				xaBeWasmNsBump(xaBeWasmOpsVars(args, nil), nth(0, c)),
				func() any { if alEq(xaAirVOpTag(v), alSym("var")) { return xaBeWasmNsBump([]any{nth(1, v)}, nth(1, c)) }; return nth(1, c) }(),
				func() any { if (alEqual(op, "v.load") && alTruthy(xaBeWasmV128TyP(xaAirVDstType(d)))) { return alPut(nth(2, c), xaAirVDstName(d), true) }; return nth(2, c) }(),
			},
		)
	}
}

// Use counts of all blocks, terminator operands included.
func xaBeWasmNsCount(blks any, i any, n any, c any) any {
	if (i >= n) {
		return c
	} else {
		b := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(b)
		c1 := xaBeWasmNsCountInsts(insts, 0, xaAirVNinsts(insts), c)
		tm := xaAirBlkTerm(b)
		return xaBeWasmNsCount(
			blks,
			alWrap((i + 1)),
			n,
			func() any { if (tm == nil) { return c1 }; return alCons(xaBeWasmNsBump(xaBeWasmOpsVars(xaAirTermArgs(tm), nil), alHead(c1)), alTail(c1)) }(),
		)
	}
}

// Whether 128-bit value nm is scalarized: a v.load result whose every reference is a v.store value.
func xaBeWasmNsP(nm any, c any) any {
	return alAnd(
		(!(nm == nil)),
		func() any {
			return alAnd(
				alGet(nth(2, c), nm),
				func() any {
					return alEqual(alGet(nth(0, c), nm), alGet(nth(1, c), nm))
				},
			)
		},
	)
}

// Rewrite a scalarized v.load (v.store) into two i64 l.load (l.store) at off and off + 8, adding the offset in a
// fresh i64 when it is not an immediate. Returns (insts-rev . valtbl).
func xaBeWasmNsSplit(ins any, nm any, bi any, i any, vt any, acc any) any {
	args := xaAirInstArgs(ins)
	ld := alEqual(alStr(xaAirInstOp(ins)), "v.load")
	off := nth(2, args)
	imm := alEq(xaAirVOpTag(off), alSym("imm-i"))
	tmp := alCat(alStr(nm), alCat("%o", alCat(alStr(bi), alCat("_", alStr(i)))))
	off8 := func() any { if alTruthy(imm) { return []any{alSym("imm-i"), (nth(1, off) + 8)} }; return []any{alSym("var"), tmp} }()
	pre := func() any {
		if alTruthy(imm) {
			return acc
		} else {
			return alCons(xaAirMkInst(
				[]any{[]any{tmp, "i64"}},
				"l.add",
				[]any{off, []any{alSym("imm-i"), 8}},
				nil,
				nil,
				nil,
			), acc)
		}
	}()
	lo := alCat(alStr(nm), "%lo")
	hi := alCat(alStr(nm), "%hi")
	ty := []any{alSym("imm-type"), "i64"}
	base := nth(1, args)
	vt0 := func() any { if alTruthy(imm) { return vt }; return xaBeWasmMput(tmp, []any{tmp, "i64", nil}, vt) }()
	vt1 := func() any {
		__th_1 := vt0
		__th_2 := xaBeWasmMput(lo, []any{lo, "i64", nil}, __th_1)
		return xaBeWasmMput(hi, []any{hi, "i64", nil}, __th_2)
	}()
	return alCons(func() any { if alTruthy(ld) { return alCons(xaAirMkInst([]any{[]any{hi, "i64"}}, "l.load", []any{ty, base, off8}, nil, nil, nil), alCons(xaAirMkInst([]any{[]any{lo, "i64"}}, "l.load", []any{ty, base, off}, nil, nil, nil), pre)) }; return alCons(xaAirMkInst(nil, "l.store", []any{ty, base, off8, []any{alSym("var"), hi}}, nil, nil, nil), alCons(xaAirMkInst(nil, "l.store", []any{ty, base, off, []any{alSym("var"), lo}}, nil, nil, nil), pre)) }(), vt1)
}

// Scalarize one block's instructions. Returns (insts-rev . valtbl).
func xaBeWasmNsInsts(insts any, i any, n any, bi any, c any, vt any, acc any) any {
	if (i >= n) {
		return alCons(acc, vt)
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		v := nth(3, xaAirInstArgs(ins))
		nm := func() any {
			if alEqual(op, "v.load") {
				return xaAirVDstName(alHead(xaAirInstDsts(ins)))
			} else if (alEqual(op, "v.store") && alEq(xaAirVOpTag(v), alSym("var"))) {
				return nth(1, v)
			} else {
				return nil
			}
		}()
		r := func() any { if alTruthy(xaBeWasmNsP(nm, c)) { return xaBeWasmNsSplit(ins, nm, bi, i, vt, acc) }; return alCons(alCons(ins, acc), vt) }()
		return xaBeWasmNsInsts(insts, alWrap((i + 1)), n, bi, c, alTail(r), alHead(r))
	}
}

// Scalarize every block. Returns (blocks-rev . valtbl).
func xaBeWasmNsBlks(blks any, i any, n any, c any, vt any, acc any) any {
	if (i >= n) {
		return alCons(acc, vt)
	} else {
		b := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(b)
		r := xaBeWasmNsInsts(insts, 0, xaAirVNinsts(insts), i, c, vt, nil)
		b1 := xaAirMkBlk(
			xaAirBlkId(b),
			xaAirBlkName(b),
			xaAirBlkParams(b),
			xaAirListToVec(reverse(alHead(r))),
			xaAirBlkTerm(b),
			xaAirBlkAttrs(b),
		)
		return xaBeWasmNsBlks(blks, alWrap((i + 1)), n, c, alTail(r), alCons(b1, acc))
	}
}

// --wasm-no-simd: lower the 128-bit copies of the runtime (a v.load feeding only v.stores, as in the GC's object
// moves) to scalar i64 loads and stores; any other vector code is left for the fail-closed pre-scan.
func xaBeWasmNosimdFn(fn any) any {
	blks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blks)
	c := xaBeWasmNsCount(blks, 0, nb, []any{map[any]any{}, map[any]any{}, map[any]any{}})
	if (alLen(nth(2, c)) == 0) {
		return fn
	} else {
		r := xaBeWasmNsBlks(
			blks,
			0,
			nb,
			c,
			func() any {
				vt := xaAirFnValtbl(fn)
				if (vt == nil) {
					return map[any]any{}
				} else {
					return vt
				}
			}(),
			nil,
		)
		return xaAirMkFn(
			xaAirFnName(fn),
			xaAirFnParams(fn),
			xaAirFnRets(fn),
			xaAirFnEffects(fn),
			xaAirFnCaps(fn),
			xaAirListToVec(reverse(alHead(r))),
			alTail(r),
			xaAirFnValord(fn),
			xaAirFnBlkidx(fn),
			xaAirFnAttrs(fn),
		)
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

// (ety lanes lane-bytes bytes) of a 16-byte AIR vector type, failing closed on any other type or width: wasm32
// SIMD128 has only 128-bit vectors (256-bit AIR vectors are x86-64 AVX only).
func xaBeWasmVinfo(vty any) any {
	if (pairp(vty) && alEq(alHead(vty), alSym("vec")) && (nth(3, xaBeA64VecInfo(vty)) == 16)) {
		return xaBeA64VecInfo(vty)
	} else {
		panic(alCat("unsupported on wasm32: ", alCat(formatSexp(vty), " is not a 128-bit vector type")))
	}
}

// Declared AIR type of operand op (a vector variable's (vec T N) type).
func xaBeWasmVopTy(op any, fx any) any {
	return xaAirVOpType(op, alGet(fx, "valtbl"))
}

// Whether a lane element type is f32 or f64.
func xaBeWasmVflP(ety any) any {
	return (alEqual(ety, "f32") || alEqual(ety, "f64"))
}

// SIMD128 sub-opcode of a lane-wise binary AIR op on element type ety, or nil where the op needs an expansion
// (float and i64 min/max, i8 multiply). Integer compares and min/max are signed.
func xaBeWasmVbinCode(op any, ety any) any {
	k := func() any {
		if alEqual(ety, "i8") {
			return 0
		} else if alEqual(ety, "i16") {
			return 1
		} else if alEqual(ety, "i32") {
			return 2
		} else if alEqual(ety, "i64") {
			return 3
		} else if alEqual(ety, "f32") {
			return 4
		} else {
			return 5
		}
	}()
	return xaBeWasmStrCase(
		op,
		"v.add"(nth(k, []any{110, 142, 174, 206, 228, 240})),
		"v.sub"(nth(k, []any{113, 145, 177, 209, 229, 241})),
		"v.mul"(nth(k, []any{nil, 149, 181, 213, 230, 242})),
		"v.div"(nth(k, []any{nil, nil, nil, nil, 231, 243})),
		"v.cmpeq"(nth(k, []any{35, 45, 55, 214, 65, 71})),
		"v.cmpgt"(nth(k, []any{39, 49, 59, 217, 68, 74})),
		"v.min"(nth(k, []any{118, 150, 182, nil, nil, nil})),
		"v.max"(nth(k, []any{120, 152, 184, nil, nil, nil})),
		"v.and"(78),
		"v.or"(80),
		"v.xor"(81),
		else_(nil),
	)
}

// Push vector operands x then y and apply SIMD128 sub-opcode code. Returns (acc . mc).
func xaBeWasmVpush2(x any, y any, code any, fx any, mc any, acc any) any {
	r0 := xaBeWasmOp(x, 123, nil, fx, mc, acc)
	r1 := xaBeWasmOp(y, 123, nil, fx, alTail(r0), alHead(r0))
	return alCons(xaObjWasmSimd(code, alHead(r1)), alTail(r1))
}

// pmin/pmax sub-opcode for f32/f64 lanes, applied to (b, a): pmin(b, a) = (a < b) ? a : b and pmax(b, a) =
// (a > b) ? a : b, exactly AIR float v.min/v.max (b on NaN or equal lanes, like minps/maxps with a as destination).
func xaBeWasmVfmmCode(minP any, ety any) any {
	if alEqual(ety, "f32") {
		if alTruthy(minP) {
			return 234
		} else {
			return 235
		}
	} else if alTruthy(minP) {
		return 246
	} else {
		return 247
	}
}

// i64x2 signed min/max: v128.bitselect(a, b, i64x2.gt_s(b, a)) for min, bitselect(a, b, gt_s(a, b)) for max.
func xaBeWasmEmitVI64mm(minP any, a any, b any, fx any, mc any, acc any) any {
	r0 := xaBeWasmOp(a, 123, nil, fx, mc, acc)
	r1 := xaBeWasmOp(b, 123, nil, fx, alTail(r0), alHead(r0))
	r2 := func() any { if alTruthy(minP) { return xaBeWasmVpush2(b, a, 217, fx, alTail(r1), alHead(r1)) }; return xaBeWasmVpush2(a, b, 217, fx, alTail(r1), alHead(r1)) }()
	return alCons(xaObjWasmSimd(82, alHead(r2)), alTail(r2))
}

// i8x16 wrapping multiply: the even (low) bytes of the i16x8.extmul_low/high_i8x16_s products, by one shuffle.
func xaBeWasmEmitVI8mul(a any, b any, fx any, mc any, acc any) any {
	r0 := xaBeWasmVpush2(a, b, 156, fx, mc, acc)
	r1 := xaBeWasmVpush2(a, b, 157, fx, alTail(r0), alHead(r0))
	return alCons(xaObjWasmSimdBytes(
		13,
		[]any{0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30},
		alHead(r1),
	), alTail(r1))
}

// Push a lane-wise binary v.* op (add sub mul div min max and or xor cmpeq cmpgt) onto the Wasm stack, keeping
// the exact AIR operand order of every float op so NaN payload selection matches the scalar -O1 code.
func xaBeWasmPushVbin(ins any, op any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	a := nth(0, args)
	b := nth(1, args)
	ety := nth(0, xaBeWasmVinfo(xaBeWasmVopTy(a, fx)))
	code := xaBeWasmVbinCode(op, ety)
	mm := (alEqual(op, "v.min") || alEqual(op, "v.max"))
	if (!(code == nil)) {
		return xaBeWasmVpush2(a, b, code, fx, mc, acc)
	} else if (alTruthy(mm) && alTruthy(xaBeWasmVflP(ety))) {
		return xaBeWasmVpush2(b, a, xaBeWasmVfmmCode(alEqual(op, "v.min"), ety), fx, mc, acc)
	} else if (alTruthy(mm) && alEqual(ety, "i64")) {
		return xaBeWasmEmitVI64mm(alEqual(op, "v.min"), a, b, fx, mc, acc)
	} else if (alEqual(op, "v.mul") && alEqual(ety, "i8")) {
		return xaBeWasmEmitVI8mul(a, b, fx, mc, acc)
	} else {
		panic(alCat("unsupported on wasm32: ", alCat(op, alCat(" on ", ety))))
	}
}

// Lower a lane-wise binary v.* op into its v128 destination.
func xaBeWasmEmitVbin(ins any, op any, fx any, mc any, acc any) any {
	d0 := xaAirVDstName(alHead(xaAirInstDsts(ins)))
	r := xaBeWasmPushVbin(ins, op, fx, mc, acc)
	return alCons(xaBeWasmSet(d0, 123, fx, alHead(r)), alTail(r))
}

// Push `v.sqrt` of `(vec f32 4)` (`f32x4.sqrt`, 227) or `(vec f64 2)` (`f64x2.sqrt`, 239) onto the Wasm stack.
func xaBeWasmPushVsqrt(ins any, fx any, mc any, acc any) any {
	src := alHead(xaAirInstArgs(ins))
	ety := nth(0, xaBeWasmVinfo(xaBeWasmVopTy(src, fx)))
	code := func() any {
		if alEqual(ety, "f32") {
			return 227
		} else if alEqual(ety, "f64") {
			return 239
		} else {
			panic(alCat("unsupported on wasm32: v.sqrt on ", ety))
		}
	}()
	r := xaBeWasmOp(src, 123, nil, fx, mc, acc)
	return alCons(xaObjWasmSimd(code, alHead(r)), alTail(r))
}

// Lower `v.sqrt` into its v128 destination, lane-wise IEEE-754 exactly like `l.fsqrt`.
func xaBeWasmEmitVsqrt(ins any, fx any, mc any, acc any) any {
	d0 := xaAirVDstName(alHead(xaAirInstDsts(ins)))
	r := xaBeWasmPushVsqrt(ins, fx, mc, acc)
	return alCons(xaBeWasmSet(d0, 123, fx, alHead(r)), alTail(r))
}

// Push lane k of float vector op as an f64 (f32 lanes promoted exactly). Returns (acc . mc).
func xaBeWasmVlaneF64(op any, ety any, k any, fx any, mc any, acc any) any {
	r := xaBeWasmOp(op, 123, nil, fx, mc, acc)
	return alCons(func() any { if alEqual(ety, "f32") { return alCons(187, xaObjWasmSimdLane(31, k, alHead(r))) }; return xaObjWasmSimdLane(33, k, alHead(r)) }(), alTail(r))
}

// Push lane k of integer vector op as an i64, sign-extended from the lane width. Returns (acc . mc).
func xaBeWasmVlaneI64(op any, ety any, k any, fx any, mc any, acc any) any {
	r := xaBeWasmOp(op, 123, nil, fx, mc, acc)
	return alCons(xaBeWasmStrCase(
		ety,
		"i8"(alCons(172, xaObjWasmSimdLane(21, k, alHead(r)))),
		"i16"(alCons(172, xaObjWasmSimdLane(24, k, alHead(r)))),
		"i32"(alCons(172, xaObjWasmSimdLane(27, k, alHead(r)))),
		else_(xaObjWasmSimdLane(29, k, alHead(r))),
	), alTail(r))
}

// Prepend n lanes of the eb-byte little-endian two's-complement image of integer v (v128.const immediate bytes).
func xaBeWasmVconstRep(v any, eb any, n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaBeWasmVconstRep(v, eb, alWrap((n - 1)), xaObjWasmLe(v, eb, acc))
	}
}

// Lower v.broadcast: an integer immediate on integer lanes becomes v128.const (the low lane bits of the value), any
// other source a splat (i64 sources wrapped to i32 for i8/i16/i32 lanes, which keeps the low lane bits exactly).
func xaBeWasmEmitVbcast(ins any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	hasTy := alEq(xaAirVOpTag(alHead(args)), alSym("imm-type"))
	src := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
	d := alHead(xaAirInstDsts(ins))
	vi := xaBeWasmVinfo(func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return xaAirVDstType(d) }())
	ety := nth(0, vi)
	fl := xaBeWasmVflP(ety)
	r := func() any {
		if (alEq(xaAirVOpTag(src), alSym("imm-i")) && (!alTruthy(fl))) {
			return alCons(xaBeWasmVconstRep(xaAirVOpArg1(src), nth(2, vi), nth(1, vi), xaObjWasmSimd(12, acc)), mc)
		} else {
			r0 := xaBeWasmOp(
				src,
				func() any {
					if alEqual(ety, "f64") {
						return 124
					} else if alEqual(ety, "f32") {
						return 125
					} else {
						return 126
					}
				}(),
				nil,
				fx,
				mc,
				acc,
			)
			a0 := func() any { if (alTruthy(fl) || alEqual(ety, "i64")) { return alHead(r0) }; return alCons(167, alHead(r0)) }()
			return alCons(xaObjWasmSimd(
				xaBeWasmStrCase(ety, "i8"(15), "i16"(16), "i32"(17), "i64"(18), "f32"(19), else_(20)),
				a0,
			), alTail(r0))
		}
	}()
	return alCons(xaBeWasmSet(xaAirVDstName(d), 123, fx, alHead(r)), alTail(r))
}

// Lower v.extract of scalar lane k: integer lanes sign-extended into the i64 local (the canonical narrow form, as
// AArch64 SMOV), float lanes into their f32/f64 local. Vector-part extraction needs a 256-bit source and fails closed.
func xaBeWasmEmitVextract(ins any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	rem := func() any { if alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")) { return alTail(args) }; return args }()
	src := nth(0, rem)
	k := xaAirVOpArg1(nth(1, rem))
	d := alHead(xaAirInstDsts(ins))
	vi := xaBeWasmVinfo(xaBeWasmVopTy(src, fx))
	ety := nth(0, vi)
	chk := func() any { if (pairp(xaAirVDstType(d)) || (!numberp(k)) || (k < 0) || (k >= nth(1, vi))) { return func() any { panic(alCat("unsupported on wasm32: v.extract lane ", formatSexp(nth(1, rem)))) }() }; return true }()
	r := func() any { if alTruthy(xaBeWasmVflP(ety)) { return xaBeWasmOp(src, 123, nil, fx, mc, acc) }; return xaBeWasmVlaneI64(src, ety, k, fx, mc, acc) }()
	pr := func() any {
		if alEqual(ety, "f32") {
			return alCons(125, xaObjWasmSimdLane(31, k, alHead(r)))
		} else if alEqual(ety, "f64") {
			return alCons(124, xaObjWasmSimdLane(33, k, alHead(r)))
		} else {
			return alCons(126, alHead(r))
		}
	}()
	return alCons(xaBeWasmSet(xaAirVDstName(d), alHead(pr), fx, alTail(pr)), alTail(r))
}

// Lower v.movemask: the lane sign bits in lane order (bit i from lane i, like pmovmskb / movmskps) through
// i8x16/i16x8/i32x4/i64x2.bitmask, zero-extended to the i64 destination.
func xaBeWasmEmitVmovemask(ins any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	src := func() any { if alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")) { return nth(1, args) }; return alHead(args) }()
	ety := nth(0, xaBeWasmVinfo(xaBeWasmVopTy(src, fx)))
	code := func() any {
		if alEqual(ety, "i8") {
			return 100
		} else if alEqual(ety, "i16") {
			return 132
		} else if (alEqual(ety, "i32") || alEqual(ety, "f32")) {
			return 164
		} else {
			return 196
		}
	}()
	r := xaBeWasmOp(src, 123, nil, fx, mc, acc)
	return alCons(xaBeWasmSet(
		xaAirVDstName(alHead(xaAirInstDsts(ins))),
		126,
		fx,
		alCons(173, xaObjWasmSimd(code, alHead(r))),
	), alTail(r))
}

// Lower v.widen of the low lanes to double width (the verified forms): i64x2.extend_low_i32x4_s for i32 -> i64 and
// f64x2.promote_low_f32x4 for f32 -> f64.
func xaBeWasmEmitVwiden(ins any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	hasTy := alEq(xaAirVOpTag(alHead(args)), alSym("imm-type"))
	src := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
	d := alHead(xaAirInstDsts(ins))
	dety := nth(
		0,
		xaBeWasmVinfo(func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return xaAirVDstType(d) }()),
	)
	sety := nth(0, xaBeWasmVinfo(xaBeWasmVopTy(src, fx)))
	code := func() any {
		if (alEqual(dety, "i64") && alEqual(sety, "i32")) {
			return 199
		} else if (alEqual(dety, "f64") && alEqual(sety, "f32")) {
			return 95
		} else {
			panic(alCat("unsupported on wasm32: v.widen ", alCat(sety, alCat(" -> ", dety))))
		}
	}()
	r := xaBeWasmOp(src, 123, nil, fx, mc, acc)
	return alCons(xaBeWasmSet(xaAirVDstName(d), 123, fx, xaObjWasmSimd(code, alHead(r))), alTail(r))
}

// Fold integer lanes k..n-1 of src into the i64 accumulator local tb with reduction rop (min/max select the lane
// on lane < acc / lane > acc, as the AArch64 csel fold).
func xaBeWasmVredI(rop any, src any, ety any, k any, n any, fx any, mc any, acc any) any {
	if (k >= n) {
		return alCons(acc, mc)
	} else {
		tb := alGet(fx, "tb")
		tc := alGet(fx, "tc")
		r := xaBeWasmVlaneI64(src, ety, k, fx, mc, acc)
		a1 := func() any {
			if (alEqual(rop, "min") || alEqual(rop, "max")) {
				return xaBeWasmAsm(
					alHead(r),
					lset(tc),
					lget(tc),
					lget(tb),
					lget(tc),
					lget(tb),
					op(func() any { if alEqual(rop, "min") { return 83 }; return 85 }()),
					select_(),
					lset(tb),
				)
			} else {
				return xaBeWasmAsm(
					alHead(r),
					lget(tb),
					op(
						xaBeWasmStrCase(
							rop,
							"mul"(126),
							"and"(131),
							"or"(132),
							"xor"(133),
							"add"(124),
							else_(func() any { panic(alCat("unsupported on wasm32: v.reduce ", rop)) }()),
						),
					),
					lset(tb),
				)
			}
		}()
		return xaBeWasmVredI(rop, src, ety, alWrap((k + 1)), n, fx, alTail(r), a1)
	}
}

// Fold float lanes k..n-1 of src into the f64 accumulator local tf: add/mul in lane order, min/max keeping a NaN
// accumulator, else taking a NaN lane, else the ordered min/max (the AArch64 kit's fold, bit for bit).
func xaBeWasmVredF(rop any, src any, ety any, k any, n any, fx any, mc any, acc any) any {
	if (k >= n) {
		return alCons(acc, mc)
	} else {
		tf := alGet(fx, "tf")
		tf2 := alGet(fx, "tf2")
		r := xaBeWasmVlaneF64(src, ety, k, fx, mc, acc)
		a1 := func() any {
			if (alEqual(rop, "min") || alEqual(rop, "max")) {
				return xaBeWasmAsm(
					alHead(r),
					lset(tf2),
					lget(tf),
					lget(tf2),
					lget(tf),
					lget(tf),
					op(98),
					lget(tf),
					lget(tf2),
					op(func() any { if alEqual(rop, "min") { return 101 }; return 102 }()),
					op(114),
					select_(),
					lset(tf),
				)
			} else {
				return xaBeWasmAsm(
					alHead(r),
					lset(tf2),
					lget(tf),
					lget(tf2),
					op(
						xaBeWasmStrCase(
							rop,
							"mul"(162),
							"add"(160),
							else_(func() any { panic(alCat("unsupported on wasm32: v.reduce ", rop)) }()),
						),
					),
					lset(tf),
				)
			}
		}()
		return xaBeWasmVredF(rop, src, ety, alWrap((k + 1)), n, fx, alTail(r), a1)
	}
}

// Keep the reduction accumulator on the stack in lane order, including f32's wide intermediate.
func xaBeWasmVredStack(code any, src any, ety any, k any, n any, fx any, mc any, acc any) any {
	if (k >= n) {
		return alCons(acc, mc)
	} else {
		r := func() any { if alTruthy(xaBeWasmVflP(ety)) { return xaBeWasmVlaneF64(src, ety, k, fx, mc, acc) }; return xaBeWasmVlaneI64(src, ety, k, fx, mc, acc) }()
		return xaBeWasmVredStack(
			code,
			src,
			ety,
			alWrap((k + 1)),
			n,
			fx,
			alTail(r),
			func() any { if (k == 0) { return alHead(r) }; return alCons(code, alHead(r)) }(),
		)
	}
}

// Select a stack-fold instruction only where the scalar lane order and operand types stay unchanged.
func xaBeWasmVredStackOp(rop any, ety any) any {
	if alTruthy(xaBeWasmVflP(ety)) {
		return xaBeWasmStrCase(rop, "add"(160), "mul"(162), else_(nil))
	} else {
		return xaBeWasmStrCase(rop, "add"(124), "mul"(126), "and"(131), "or"(132), "xor"(133), else_(nil))
	}
}

// Lower v.reduce (add mul and or xor min max, default add) of all lanes in lane order: integer lanes in i64 then
// wrapped to the lane width, float lanes in f64 with one final rounding for f32.
func xaBeWasmEmitVreduce(ins any, fx any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	hasRop := alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym"))
	rop := func() any { if alTruthy(hasRop) { return stringDowncase(alStr(xaAirVOpArg1(alHead(args)))) }; return "add" }()
	rem := func() any { if alTruthy(hasRop) { return alTail(args) }; return args }()
	src := func() any { if alEq(xaAirVOpTag(alHead(rem)), alSym("imm-type")) { return nth(1, rem) }; return alHead(rem) }()
	vi := xaBeWasmVinfo(xaBeWasmVopTy(src, fx))
	ety := nth(0, vi)
	d0 := xaAirVDstName(alHead(xaAirInstDsts(ins)))
	code := xaBeWasmVredStackOp(rop, ety)
	if (!(code == nil)) {
		r := xaBeWasmVredStack(code, src, ety, 0, nth(1, vi), fx, mc, acc)
		a := alHead(r)
		return alCons(func() any {
			if alEqual(ety, "f32") {
				return xaBeWasmSet(d0, 125, fx, alCons(182, a))
			} else if alEqual(ety, "f64") {
				return xaBeWasmSet(d0, 124, fx, a)
			} else {
				return xaBeWasmSet(d0, 126, fx, xaBeWasmWrap(ety, a))
			}
		}(), alTail(r))
	} else if alTruthy(xaBeWasmVflP(ety)) {
		tf := alGet(fx, "tf")
		r0 := xaBeWasmVlaneF64(src, ety, 0, fx, mc, acc)
		r1 := xaBeWasmVredF(rop, src, ety, 1, nth(1, vi), fx, alTail(r0), xaObjWasmLocalSet(tf, alHead(r0)))
		a2 := xaObjWasmLocalGet(tf, alHead(r1))
		return alCons(func() any { if alEqual(ety, "f32") { return xaBeWasmSet(d0, 125, fx, alCons(182, a2)) }; return xaBeWasmSet(d0, 124, fx, a2) }(), alTail(r1))
	} else {
		tb := alGet(fx, "tb")
		r0 := xaBeWasmVlaneI64(src, ety, 0, fx, mc, acc)
		r1 := xaBeWasmVredI(rop, src, ety, 1, nth(1, vi), fx, alTail(r0), xaObjWasmLocalSet(tb, alHead(r0)))
		return alCons(xaBeWasmSet(d0, 126, fx, xaBeWasmWrap(ety, xaObjWasmLocalGet(tb, alHead(r1)))), alTail(r1))
	}
}

// SIMD128-lowered v.* ops beyond v.load / v.store / v.zeroupper (used by the fail-closed pre-scan).
func xaBeWasmSimdOpP(op any) any {
	return (alEqual(op, "v.add") ||
		alEqual(op, "v.sub") ||
		alEqual(op, "v.mul") ||
		alEqual(op, "v.min") ||
		alEqual(op, "v.max") ||
		alEqual(op, "v.and") ||
		alEqual(op, "v.or") ||
		alEqual(op, "v.xor") ||
		alEqual(op, "v.cmpeq") ||
		alEqual(op, "v.cmpgt") ||
		alEqual(op, "v.fma") ||
		alEqual(op, "v.sdot") ||
		alEqual(op, "v.broadcast") ||
		alEqual(op, "v.extract") ||
		alEqual(op, "v.movemask") ||
		alEqual(op, "v.widen") ||
		alEqual(op, "v.reduce") ||
		alEqual(op, "v.div") ||
		alEqual(op, "v.sqrt") ||
		alEqual(op, "v.f16.widen") ||
		alEqual(op, "v.f16.narrow"))
}

// Whether op is a v.* vector op (the fail-closed pre-scan width-checks every one of them).
func xaBeWasmVopP(op any) any {
	return (stringp(op) && (alLen(op) > 2) && alEqual(alSub(op, 0, 2), "v."))
}

// Whether vector type ty is a 16-byte (vec T N), the only width SIMD128 holds in one v128.
func xaBeWasmV128TyP(ty any) any {
	return (pairp(ty) && alEq(alHead(ty), alSym("vec")) && (nth(3, xaBeA64VecInfo(ty)) == 16))
}

// Whether any vector type among the dsts types is not 16 bytes wide.
func xaBeWasmVWideDstsP(dsts any) any {
	if (dsts == nil) {
		return nil
	} else if alTruthy(xaBeWasmVWideTyP(xaAirVDstType(alHead(dsts)))) {
		return true
	} else {
		return xaBeWasmVWideDstsP(alTail(dsts))
	}
}

// Whether ty is a (vec T N) type that is not 16 bytes wide (scalar types are never wide).
func xaBeWasmVWideTyP(ty any) any {
	return (pairp(ty) && alEq(alHead(ty), alSym("vec")) && (!alTruthy(xaBeWasmV128TyP(ty))))
}

// Whether v.* op names a vector type SIMD128 cannot hold: a v.load / v.store whose leading imm-type is not a 16-byte
// vector, any other v.* op whose leading imm-type or result is a vector of another width (every vector operand is
// some v.* op's result, so checking all of them covers every operand too).
func xaBeWasmVWideP(op any, args any, dsts any) any {
	a0 := func() any { if pairp(args) { return alHead(args) }; return nil }()
	ty := func() any { if alEq(xaAirVOpTag(a0), alSym("imm-type")) { return xaAirVOpArg1(a0) }; return nil }()
	if (alEqual(op, "v.load") || alEqual(op, "v.store")) {
		return (!alTruthy(xaBeWasmV128TyP(ty)))
	} else if alTruthy(xaBeWasmVWideTyP(ty)) {
		return true
	} else {
		return xaBeWasmVWideDstsP(dsts)
	}
}

